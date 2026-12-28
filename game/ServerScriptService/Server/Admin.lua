--!strict
-- Admin: owner-only testing tools. Every command is checked here on the server;
-- the client only gets the IsAdmin attribute so it knows to show the panel.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Fishing = require(script.Parent:WaitForChild("Fishing"))
local Plots = require(script.Parent:WaitForChild("Plots"))
local Combat = require(script.Parent:WaitForChild("Combat"))
local EconomyV2 = require(script.Parent:WaitForChild("EconomyV2"))
local Economy = require(ReplicatedStorage:WaitForChild("Economy"))

local Admin = {}
local admins: { [Player]: boolean } = {}
local rng = Random.new()

local function computeAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if table.find(GameConfig.AdminUserIds, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return game.CreatorId ~= 0 and player.UserId == game.CreatorId
	end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		return ok and rank == 255
	end
	return false
end

function Admin.Is(player: Player): boolean
	return admins[player] == true
end

-- every rod the player can see with their rebirths, best last
local function equipBestRod(player: Player, d: any)
	local best = "Broken"
	for _, r in GameConfig.Rods do
		if d.rods[r.Id] then
			best = r.Id
		end
	end
	d.rod = best
	Fishing.GiveRod(player)
end

-- Each command returns (ok, message?). ok = false shows the message as an error.
local commands: { [string]: (player: Player, d: any, value: any) -> (boolean, string?) } = {}

commands.AddMoney = function(player, d, v)
	local n = tonumber(v)
	if not n or n ~= n then
		return false, "AddMoney needs a number"
	end
	Data.AddMoney(player, n, "Admin")
	return true, "+" .. FishLogic.Money(n)
end

commands.SetMoney = function(player, d, v)
	local n = tonumber(v)
	if not n or n ~= n then
		return false, "SetMoney needs a number"
	end
	d.money = math.max(0, n)
	Data.UpdateLeaderstats(player)
	return true, "Money set to " .. FishLogic.Money(d.money)
end

commands.SetRebirths = function(player, d, v)
	local n = tonumber(v)
	if not n or n ~= n then
		return false, "SetRebirths needs a number"
	end
	d.rebirths = math.clamp(math.floor(n), 0, 1000)
	-- going down: take away buttons and rods that need more rebirths than that
	for _, b in GameConfig.Buttons do
		if not GameConfig.ButtonAvailable(b, d.rebirths) then
			d.buttons[b.Id] = nil
		end
	end
	for _, r in GameConfig.Rods do
		if ((r :: any).Rebirths or 0) > d.rebirths then
			d.rods[r.Id] = nil
		end
	end
	for _, w in GameConfig.Waters do
		if (w.Rebirths or 0) > d.rebirths then
			d.waters[w.Id] = nil
		end
	end
	equipBestRod(player, d)
	Plots.Rebuild(player)
	Data.UpdateLeaderstats(player)
	return true, "Rebirths set to " .. d.rebirths .. " (money x" .. EconomyV2.MultText(Data.MoneyMult(player)) .. ")"
end

commands.UnlockAll = function(player, d)
	for _, b in GameConfig.Buttons do
		if GameConfig.ButtonAvailable(b, d.rebirths) then
			d.buttons[b.Id] = true
			if b.Kind == "Rod" then
				d.rods[b.Rod :: string] = true
			end
		end
	end
	-- the hub waters too (they used to be plot gates)
	for _, w in GameConfig.Waters do
		if (w.Rebirths or 0) <= d.rebirths then
			d.waters[w.Id] = true
		end
	end
	equipBestRod(player, d)
	Plots.Rebuild(player)
	return true, "Everything on your plot is built"
end

commands.ResetPlot = function(player, d)
	d.buttons = {}
	d.rods = { Broken = true }
	d.rod = "Broken"
	Fishing.GiveRod(player)
	Plots.Rebuild(player)
	return true, "Plot reset (money, rebirths and fish kept)"
end

commands.GiveRod = function(player, d, v)
	if type(v) ~= "string" or not GameConfig.RodById[v] then
		return false, "No rod called " .. tostring(v)
	end
	d.rods[v] = true
	d.rod = v
	Fishing.GiveRod(player)
	Plots.RefreshRack(player)
	return true, "Got the " .. GameConfig.RodById[v].Name
end

commands.GiveFish = function(player, d, v)
	if type(v) ~= "table" or type(v.water) ~= "string" or type(v.tier) ~= "number" then
		return false, "GiveFish needs {water = string, tier = number}"
	end
	local water = GameConfig.WaterById[v.water]
	if not water then
		return false, "No water called " .. v.water
	end
	local slots = {}
	for slot, tier in GameConfig.SlotRarity do
		if tier == v.tier then
			table.insert(slots, slot)
		end
	end
	if #slots == 0 then
		return false, "No fish of tier " .. tostring(v.tier) .. " (use 1-6)"
	end
	local slot = slots[rng:NextInteger(1, #slots)]
	if #d.backpack >= Data.BackpackSize(player) then
		table.remove(d.backpack, 1)
	end
	Fishing.AdminCatch(player, water.Id, slot, FishLogic.RollWeight(water.Fish[slot], rng))
	return true, nil
end

commands.Potion = function(player, d)
	d.potion += 600
	return true, "+10 min Luck Potion"
end

commands.FlagBoost = function(player, d)
	d.flagBoost = os.time() + GameConfig.Flag.MaxSeconds
	return true, "🚩 Flag boost on (+30% money)"
end

commands.ResetFlag = function()
	Combat.ResetFlag()
	return true, "Flag is back on its stand"
end

commands.InstantBites = function(player)
	local on = not Fishing.InstantBite[player]
	Fishing.InstantBite[player] = if on then true else nil
	return true, "Instant bites: " .. (if on then "ON" else "OFF")
end

commands.Teleport = function(player, d, v)
	if v == "Pond" or v == "Home" then
		Plots.Travel(player, "Home")
		return true, nil
	end
	local zone = type(v) == "string" and workspace:FindFirstChild("Zones") and workspace.Zones:FindFirstChild(v)
	local arrive = zone and zone:FindFirstChild("ArrivePoint") :: BasePart?
	local char = player.Character
	if not arrive or not char then
		return false, "No zone called " .. tostring(v)
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Sit = false
	end
	char:PivotTo(arrive.CFrame + Vector3.new(0, 3.5, 0))
	return true, nil
end

commands.AllCosmetics = function(player, d)
	for _, it in GameConfig.RodSkins do
		d.skins[it.Id] = true
	end
	for _, it in GameConfig.Bobbers do
		d.bobbers[it.Id] = true
	end
	return true, "Unlocked every skin and bobber"
end

commands.ClearBackpack = function(player, d)
	d.backpack = {}
	return true, "Backpack emptied"
end

-- PEARLS (EconomyV2) testing
local function pearlNumber(v: any): number?
	local n = tonumber(v)
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	return math.clamp(math.floor(n), 0, 1e15)
end

-- as if earned: adds to spendable AND lifetime Pearls (the cash bonus follows lifetime)
commands.AddPearls = function(player, d, v)
	local n = pearlNumber(v)
	if not n then
		return false, "AddPearls needs a number"
	end
	d.pearls = (tonumber(d.pearls) or 0) + n
	d.pearlsLife = (tonumber(d.pearlsLife) or 0) + n
	Data.UpdateLeaderstats(player)
	return true, string.format("+%s Pearls (%s to spend)", FishLogic.Format(n), FishLogic.Format(d.pearls))
end

-- exactly n Pearls to spend and n earned ever (powers are kept)
commands.SetPearls = function(player, d, v)
	local n = pearlNumber(v)
	if not n then
		return false, "SetPearls needs a number"
	end
	d.pearls = n
	d.pearlsLife = n
	Data.UpdateLeaderstats(player)
	return true, "Pearls set to " .. FishLogic.Format(n)
end

commands.ResetPearls = function(player, d)
	d.pearls = 0
	d.pearlsLife = 0
	d.powers = {}
	d.autoBuy = false
	Fishing.GiveRod(player) -- luck shown on the rod
	Data.UpdateLeaderstats(player)
	return true, "Pearls, lifetime Pearls and every power reset"
end

-- real V2 rebirth, skipping the River goal; tops this run's cash up so it pays at least 10 Pearls
commands.TestRebirth = function(player, d)
	if not Economy.Enabled() then
		return false, "EconomyV2 is off"
	end
	if Economy.Pearls(tonumber(d.runEarned) or 0) < 1 then
		d.runEarned = GameConfig.V2.Pearls.Unit
	end
	return EconomyV2.Rebirth(player, true)
end

-- Offline Cash test: pay out as if you had been away `v` hours (same code as on join)
commands.SimulateOffline = function(player, d, v)
	local h = tonumber(v)
	if not h or h ~= h or h <= 0 or h > 48 then
		return false, "SimulateOffline needs 0-48 hours"
	end
	local paid = EconomyV2.AdminOffline(player, math.floor(h * 3600))
	return true, if paid > 0 then "Offline payout " .. FishLogic.Money(paid) else "No Offline Cash (no power or no income)"
end

-- Other systems add admin commands here (e.g. Server.Night: NightSkip). They go through the same admin check below.
function Admin.Register(name: string, fn: (player: Player, d: any, value: any) -> (boolean, string?))
	commands[name] = fn
end

Net.Handle("Admin", function(player, args)
	if not admins[player] then
		return false, nil -- silently ignore: non-admins never see the panel
	end
	local d = Data.Get(player)
	if not d or type(args) ~= "table" or type(args.cmd) ~= "string" or not commands[args.cmd] then
		return false, "Unknown admin command"
	end
	local ok, msg = commands[args.cmd](player, d, args.value)
	Data.Changed(player)
	return ok, if msg then "🛠️ " .. msg else nil
end)

function Admin.Start()
	local function onPlayer(player: Player)
		local ok = computeAdmin(player)
		admins[player] = ok
		if ok then
			player:SetAttribute("IsAdmin", true)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		admins[player] = nil
		Fishing.InstantBite[player] = nil
	end)
end

return Admin
