--!strict
-- Night (22 Dec, night worker): the shared server day / night cycle and everything night fishing does on the server.
-- * Cycle: GameConfig.Night (8 min day, 4 min night). The server owns the clock; clients only read the replicated
--   workspace attributes (NightStart = server time the cycle began, NightDay / NightLen / NightFade, IsNight) and draw
--   the lighting themselves, smoothly (NightClient). Admin "skip" just moves NightStart.
-- * Without the Lighthouse night is only a look: nothing here ever takes money or luck away.
-- * With it: glowing night fish (Fishing.NightRoll), night luck / bite speed (Fishing.NightMods), a beam hot spot
--   per plot (plot attribute NightHotSpot, world Vector3) and the night pads' income bonus, paid once a second at
--   night on top of the normal income (the EconomyV2 ticker is untouched).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Fishing = require(script.Parent:WaitForChild("Fishing"))
local Plots = require(script.Parent:WaitForChild("Plots"))
local TycoonBuilder = require(script.Parent:WaitForChild("TycoonBuilder"))
local EconomyV2 = require(script.Parent:WaitForChild("EconomyV2"))
local Admin = require(script.Parent:WaitForChild("Admin"))
local NightBuild = require(ServerStorage:WaitForChild("NightBuild"))

local CFG: any = (GameConfig :: any).Night
local Night = {}

local DAY, LEN, FADE = CFG.DaySeconds, CFG.DaySeconds + CFG.NightSeconds, CFG.FadeSeconds
local cycleStart = workspace:GetServerTimeNow()
local rng = Random.new()
local carry: { [Player]: number } = {}

local function phase(): number
	return (workspace:GetServerTimeNow() - cycleStart) % LEN
end
function Night.IsNight(): boolean
	return phase() >= DAY
end
local function publish()
	workspace:SetAttribute("NightStart", cycleStart)
	workspace:SetAttribute("NightDay", DAY)
	workspace:SetAttribute("NightLen", LEN)
	workspace:SetAttribute("NightFade", FADE)
	workspace:SetAttribute("IsNight", Night.IsNight())
end
-- jump the shared clock: "night" = night starts now, "day" = morning now, "dusk" = dusk starts now
function Night.Skip(to: string)
	local target = if to == "night" then DAY elseif to == "dusk" then DAY - FADE else 0
	cycleStart = workspace:GetServerTimeNow() - target
	publish()
end

local function owns(player: Player): (boolean, any)
	local d = Data.Get(player)
	return d ~= nil and d.buttons.Night_Lighthouse == true, d
end

-- the player's hot spot (world position) if they are fishing inside it right now
local function hotSpotRadius(d: any): number
	return CFG.HotSpot.Radius * GameConfig.NightEffect(d.buttons, "HotSpot")
end
local function inHotSpot(player: Player, d: any, target: Vector3): boolean
	local plot = Plots.GetPlot(player)
	local spot = plot and plot:GetAttribute("NightHotSpot")
	if typeof(spot) ~= "Vector3" then
		return false
	end
	local flat = Vector3.new(target.X - spot.X, 0, target.Z - spot.Z)
	return flat.Magnitude <= hotSpotRadius(d)
end

-- Fishing hooks (Server.Fishing calls these on every cast)
local function nightMods(player: Player, target: Vector3): (number, number)
	local ok, d = owns(player)
	if not ok or not Night.IsNight() then
		return 1, 1
	end
	local luck = CFG.NightLuck * GameConfig.NightEffect(d.buttons, "Luck")
	if inHotSpot(player, d, target) then
		luck *= CFG.HotSpot.Luck
	end
	return luck, GameConfig.NightEffect(d.buttons, "Speed")
end
local function nightRoll(player: Player, target: Vector3, luck: number, r: Random): number?
	local ok, d = owns(player)
	if not ok or not Night.IsNight() then
		return nil
	end
	local chance = CFG.FishChance * GameConfig.NightEffect(d.buttons, "FishChance")
	if inHotSpot(player, d, target) then
		chance *= CFG.HotSpot.FishMult
	end
	if Night.ForceFish[player] then
		chance = 1
	end
	if r:NextNumber() >= chance then
		return nil
	end
	-- which night fish: the normal rarity odds (with luck), only over the tiers night fish have
	local chances = FishLogic.TierChances(luck)
	local byTier: { [number]: { number } } = {}
	local total = 0
	for slot, f in (GameConfig :: any).NightFish do
		if not byTier[f.Tier] then
			byTier[f.Tier] = {}
			total += chances[f.Tier]
		end
		table.insert(byTier[f.Tier], slot)
	end
	local roll = r:NextNumber() * total
	for tier = 1, #chances do
		local slots = byTier[tier]
		if slots then
			roll -= chances[tier]
			if roll <= 0 then
				return slots[r:NextInteger(1, #slots)]
			end
		end
	end
	return 1
end
Night.ForceFish = {} :: { [Player]: boolean } -- admin test switch: every night cast is a night fish

-- Hot spot: a random open-water point in front of the player's plot (cast range of the shore / piers)
local function pickHotSpot(plot: Model): Vector3?
	local origin = plot:GetAttribute("Origin") :: CFrame?
	if not origin then
		return nil
	end
	for _ = 1, 24 do
		local x = rng:NextNumber(-78, 50)
		local s = rng:NextNumber(74, 112)
		local p = (origin * CFrame.new(x, -4, -s)).Position
		local pos = Vector3.new(p.X, 0, p.Z)
		if Fishing.WaterAt(pos) then
			return pos
		end
	end
	return nil
end

-- Pay the night bonus, move hot spots, publish IsNight
local lastSpot: { [Model]: number } = {}
local function tick(dt: number)
	local night = Night.IsNight()
	if workspace:GetAttribute("IsNight") ~= night then
		workspace:SetAttribute("IsNight", night)
	end
	for _, player in Players:GetPlayers() do
		local ok, d = owns(player)
		local plot = Plots.GetPlot(player)
		if not plot then
			continue
		end
		if not ok or not night then
			if plot:GetAttribute("NightHotSpot") ~= nil then
				plot:SetAttribute("NightHotSpot", nil)
				plot:SetAttribute("NightHotRadius", nil)
			end
			carry[player] = nil
			continue
		end
		-- hot spot: a new one every HotSpot.Seconds
		local now = os.clock()
		if plot:GetAttribute("NightHotSpot") == nil or now - (lastSpot[plot] or 0) >= CFG.HotSpot.Seconds then
			lastSpot[plot] = now
			local spot = pickHotSpot(plot)
			plot:SetAttribute("NightHotSpot", spot)
			plot:SetAttribute("NightHotRadius", hotSpotRadius(d))
		end
		-- income bonus (night pads): + share of the player's whole $/s, on top
		local bonus = GameConfig.NightEffect(d.buttons, "Income")
		if bonus > 0 and Data.IsLoaded(player) then
			local total = EconomyV2.IncomePerSecond(player) * bonus * dt + (carry[player] or 0)
			local whole = math.floor(total)
			carry[player] = total - whole
			if whole > 0 then
				Data.AddMoney(player, whole, "Income")
			end
		end
	end
end

-- Admin buttons (same server-side admin check as every other admin command: Server.Admin)
local function registerAdmin()
	Admin.Register("NightSkip", function(player, d, v)
		if v ~= "night" and v ~= "day" and v ~= "dusk" then
			return false, "NightSkip needs night / day / dusk"
		end
		Night.Skip(v)
		return true, if v == "night" then "🌙 Skipped to night (everyone)" elseif v == "dusk" then "🌅 Skipped to dusk" else "☀️ Skipped to day (everyone)"
	end)
	Admin.Register("NightFishOnly", function(player)
		local on = not Night.ForceFish[player]
		Night.ForceFish[player] = if on then true else nil
		return true, "Every night cast hooks a night fish: " .. (if on then "ON" else "OFF")
	end)
	Admin.Register("GiveNightFish", function(player, d, v)
		local list = (GameConfig :: any).NightFish
		local slot = tonumber(v) or rng:NextInteger(1, #list)
		if not list[slot] then
			return false, "No night fish " .. tostring(v)
		end
		if #d.backpack >= Data.BackpackSize(player) then
			table.remove(d.backpack, 1)
		end
		Fishing.AdminCatch(player, "Night", slot, FishLogic.RollWeight(list[slot], rng))
		return true, nil
	end)
end

function Night.Start()
	-- pieces + pads (TycoonBuilder reads these tables)
	for id, fn in NightBuild.Builders do
		(TycoonBuilder :: any).Builders[id] = fn
	end
	for id, p in NightBuild.PadSpots do
		TycoonBuilder.ButtonSpots[id] = Vector2.new(p.X, p.Z)
		;(TycoonBuilder :: any).PadLevels[id] = p.Y
	end
	;(Fishing :: any).NightMods = nightMods
	;(Fishing :: any).NightRoll = nightRoll
	registerAdmin()
	publish()
	Players.PlayerRemoving:Connect(function(player)
		carry[player] = nil
		Night.ForceFish[player] = nil
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			local dt = math.min(now - last, 3)
			last = now
			local ok, err = pcall(tick, dt)
			if not ok then
				warn("[Night] " .. tostring(err))
			end
		end
	end)
end

return Night
