--!strict
-- RiverRooms (22 Dec): the live side of the River Smokehouse + Fish Market (props: ServerStorage.RiverRoomBuild).
--  * NPC shoppers: up to 6 per river plot walk path -> front door -> counter/fridge -> out, only while the
--    owner is on the River (2 with Market Counter, +2 Counter 2, +2 NPC Shoppers). Server-owned R15 rigs.
--  * Lookout rare-school event (V2 River_Lookout: Event = { Every 240, Seconds 60, Mult 2 }): every 240 s
--    all River income is x2 for 60 s. Economy counts the Lookout at its average (x1.25); EventDelta() turns
--    that into the real x1 / x2 swing for the income ticker, so the average stays exactly as planned.
--  * The per-minute River earnings sign at the foot of the lodge stairs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local PhysicsService = game:GetService("PhysicsService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Economy = require(ReplicatedStorage:WaitForChild("Economy"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Plots = require(script.Parent:WaitForChild("Plots"))
local Build = require(ServerStorage:WaitForChild("RiverRoomBuild")) :: any

local RiverRooms = {}

local V2: any = GameConfig.V2
local EVENT = (V2.RiverRooms.River_Lookout and V2.RiverRooms.River_Lookout.Event) or { Every = 240, Seconds = 60, Mult = 2 }
local BOOST = (V2.RiverRooms.River_Lookout and V2.RiverRooms.River_Lookout.Mult) or 1.25
local FIRST_EVENT_AFTER = 20 -- seconds after buying / joining before the first rare school
local ON_RIVER_RANGE = 90 -- owner within this many studs of the river plot = "on the River"
local WALK_ANIM = "rbxassetid://507777826" -- default R15 walk

---------------------------------------------------------------------
-- River income ($/s of the River island alone, Pearl/pass multiplier included)
---------------------------------------------------------------------
local function riverAverage(player: Player, d: any): number
	if not Economy.Enabled() then
		return 0
	end
	local all = Economy.PlayerIncome(d)
	local b = table.clone(d.buttons)
	b.Chart_River = nil
	local w = if d.waters then table.clone(d.waters) else {}
	w.River = nil
	local without = Economy.PlayerIncome({ buttons = b, waters = w, powers = d.powers })
	return math.max(0, all - without) * Data.MoneyMult(player)
end

---------------------------------------------------------------------
-- Lookout: rare-school event
---------------------------------------------------------------------
local nextEvent: { [Player]: number } = {}
local eventEnds: { [Player]: number } = {}

function RiverRooms.EventActive(player: Player): boolean
	local e = eventEnds[player]
	return e ~= nil and os.clock() < e
end

-- Extra $/s to add to (or take from) the averaged income this second: x1 between schools, x2 during one.
function RiverRooms.EventDelta(player: Player): number
	local d = Data.Get(player) :: any
	if not d or not d.buttons.River_Lookout or not Economy.Enabled() then
		return 0
	end
	local avg = riverAverage(player, d)
	local base = avg / BOOST
	return (if RiverRooms.EventActive(player) then base * EVENT.Mult else base) - avg
end

local function lookoutModel(player: Player): Model?
	local rplot = Plots.GetRiverPlot(player)
	local built = rplot and rplot:FindFirstChild("Built")
	return built and built:FindFirstChild("River_Lookout") :: Model?
end

local function setFlag(player: Player, up: boolean)
	local m = lookoutModel(player)
	local flag = m and m:FindFirstChild("Flag") :: BasePart?
	local foot = m and m:GetAttribute("LookoutFoot") :: CFrame?
	if not m or not flag or not foot then
		return
	end
	local cf = foot * CFrame.new(-2.1, if up then Build.FlagUp else Build.FlagDown, 0)
	TweenService:Create(flag, TweenInfo.new(2.5, Enum.EasingStyle.Quad), {
		CFrame = cf,
		Color = if up then Color3.fromRGB(255, 205, 60) else Color3.fromRGB(60, 120, 200),
	}):Play()
	flag.Material = if up then Enum.Material.Neon else Enum.Material.Fabric
	if up then
		-- ring the bell: a few swings
		local bell = m:FindFirstChild("Bell") :: Model?
		if bell then
			task.spawn(function()
				local home = bell:GetPivot()
				local top = home * CFrame.new(0, 2.4, 0)
				for i = 1, 8 do
					if not bell.Parent then return end
					local a = (if i % 2 == 0 then 1 else -1) * 0.5 * (1 - i / 10)
					bell:PivotTo(top * CFrame.Angles(0, 0, a) * CFrame.new(0, -2.4, 0))
					task.wait(0.25)
				end
				if bell.Parent then bell:PivotTo(home) end
			end)
		end
	end
end

-- A glittering school of fish swims past the jetty while the event runs (8 parts, tweened, then removed).
local function school(player: Player)
	local rplot = Plots.GetRiverPlot(player)
	local origin = rplot and rplot:GetAttribute("Origin") :: CFrame?
	if not rplot or not origin then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "RareSchool"
	local colors = { Color3.fromRGB(255, 210, 80), Color3.fromRGB(120, 230, 255), Color3.fromRGB(255, 140, 200) }
	for i = 1, 9 do
		local p = Instance.new("Part")
		p.Name = "RareFish"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(1.6, 0.7, 0.7)
		p.Material = Enum.Material.Neon
		p.Color = colors[(i % #colors) + 1]
		-- open water past the jetty end (river surface is y -3 from z -55; the jetty runs to z -70)
		local dz = -76 - (i % 3) * 2.2
		local dx = -(i * 2.3)
		p.CFrame = origin * CFrame.new(-48 + dx, -2.75, dz)
		p.Parent = folder
		TweenService:Create(p, TweenInfo.new(EVENT.Seconds, Enum.EasingStyle.Linear), { CFrame = origin * CFrame.new(70 + dx, -2.75, dz) }):Play()
	end
	folder.Parent = rplot
	task.delay(EVENT.Seconds + 1, function() folder:Destroy() end)
end

local function eventStep(player: Player, d: any, now: number)
	if not d.buttons.River_Lookout then
		nextEvent[player] = nil
		return
	end
	local ends = eventEnds[player]
	if ends and now >= ends then
		eventEnds[player] = nil
		setFlag(player, false)
		Net.Toast(player, "🐟 The rare school swam on. Next one in about " .. math.floor((EVENT.Every - EVENT.Seconds) / 60) .. " min.", "info")
	end
	if not nextEvent[player] then
		nextEvent[player] = now + FIRST_EVENT_AFTER
	end
	if now >= nextEvent[player] then
		nextEvent[player] = now + EVENT.Every * (1 - Data.TrophyPerk(player, "School")) -- Angler Trophies: rare schools come sooner
		eventEnds[player] = now + EVENT.Seconds
		setFlag(player, true)
		school(player)
		Net.Toast(player, string.format("🔔 A rare school is passing the River! All River income x%d for %d s!", EVENT.Mult, EVENT.Seconds), "success")
		Net.Events.Effect:FireClient(player, "Purchase")
	end
end

-- test hook: start the next rare school now
function RiverRooms.ForceEvent(player: Player)
	nextEvent[player] = os.clock()
end

---------------------------------------------------------------------
-- Earnings sign (foot of the lodge stairs)
---------------------------------------------------------------------
local function signStep(player: Player, d: any)
	local rplot = Plots.GetRiverPlot(player)
	local stairs = rplot and rplot:FindFirstChild("Built") and (rplot :: any).Built:FindFirstChild("Lodge_Stairs")
	local label = stairs and stairs:FindFirstChild("EarningsText", true) :: TextLabel?
	if not label then
		return
	end
	local perSec = riverAverage(player, d) + RiverRooms.EventDelta(player)
	label.Text = string.format("RIVER EARNINGS\n<font color=\"#FFFFFF\">%s / min</font>%s", FishLogic.Money(math.floor(perSec * 60)),
		if RiverRooms.EventActive(player) then "\n<font color=\"#FFD966\">🐟 RARE SCHOOL x2!</font>" else "")
end

---------------------------------------------------------------------
-- NPC shoppers
---------------------------------------------------------------------
local SHOPPER_GROUP, PLAYER_GROUP = "RiverShoppers", "Players"
local template: Model? = nil
local shoppers: { [Player]: { Model } } = {}
local lastSpawn: { [Player]: number } = {}
local taken: { [Player]: { [number]: boolean } } = {}

local SKIN = { Color3.fromRGB(255, 204, 170), Color3.fromRGB(234, 184, 146), Color3.fromRGB(196, 140, 100), Color3.fromRGB(140, 96, 66) }
local SHIRT = { Color3.fromRGB(70, 130, 200), Color3.fromRGB(200, 70, 70), Color3.fromRGB(80, 160, 90), Color3.fromRGB(230, 180, 60), Color3.fromRGB(150, 90, 190), Color3.fromRGB(240, 240, 240) }
local PANTS = { Color3.fromRGB(50, 60, 90), Color3.fromRGB(90, 70, 50), Color3.fromRGB(40, 40, 45), Color3.fromRGB(110, 110, 120) }

local function getTemplate(): Model?
	if template then
		return template
	end
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok or not rig then
		warn("[RiverRooms] could not make a shopper rig: " .. tostring(rig))
		return nil
	end
	local m = rig :: Model
	m.Name = "Shopper"
	for _, s in m:GetDescendants() do
		if s:IsA("Script") or s:IsA("LocalScript") then
			s:Destroy()
		end
	end
	local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.WalkSpeed = 9
	hum.BreakJointsOnDeath = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = SHOPPER_GROUP
			p.CanTouch = false
		end
	end
	template = m
	return m
end

local function dress(m: Model, rng: Random)
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	local shirt = SHIRT[rng:NextInteger(1, #SHIRT)]
	local pants = PANTS[rng:NextInteger(1, #PANTS)]
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			local n = p.Name
			if n == "Head" or n:find("Hand") then
				p.Color = skin
			elseif n:find("Torso") or n:find("Arm") then
				p.Color = shirt
			else
				p.Color = pants
			end
		end
	end
end

local function ownedCount(d: any): number
	local n = 0
	if d.buttons.River_Counter1 then n += 2 end
	if d.buttons.River_Counter2 then n += 2 end
	if d.buttons.River_Shoppers then n += 2 end
	return n
end

-- walk to one point (object space x, z), giving up after `limit` seconds by stepping there
local function walkTo(m: Model, hum: Humanoid, origin: CFrame, p: Vector3, limit: number): boolean
	if not m.Parent then
		return false
	end
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local target = origin * Vector3.new(p.X, 0, p.Z)
	target = Vector3.new(target.X, root.Position.Y, target.Z)
	local done = false
	local conn = hum.MoveToFinished:Connect(function() done = true end)
	hum:MoveTo(target)
	local t0 = os.clock()
	while not done and m.Parent and os.clock() - t0 < limit do
		task.wait(0.2)
	end
	conn:Disconnect()
	if not m.Parent then
		return false
	end
	if not done then
		m:SetAttribute("Stuck", (m:GetAttribute("Stuck") or 0) + 1)
		m:PivotTo(CFrame.new(target + Vector3.new(0, 0.5, 0)) * root.CFrame.Rotation)
	end
	return true
end

local function freeStop(player: Player, d: any, rng: Random): number?
	local list = {}
	for i, s in Build.Shop.Stops do
		if d.buttons[s.need] and not (taken[player] and taken[player][i]) then
			table.insert(list, i)
		end
	end
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

local function runShopper(player: Player, m: Model, origin: CFrame, rng: Random)
	local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local walk: AnimationTrack? = nil
	pcall(function()
		local a = Instance.new("Animation")
		a.AnimationId = WALK_ANIM
		walk = (animator :: Animator):LoadAnimation(a)
	end)
	local function walking(on: boolean)
		local w = walk
		if w then
			if on and not w.IsPlaying then w:Play(0.2, 1, 0.9) elseif not on and w.IsPlaying then w:Stop(0.2) end
		end
	end
	local shop = Build.Shop
	walking(true)
	for _, p in shop.In do
		if not walkTo(m, hum, origin, p, 8) then return end
	end
	-- pick a stop (counter or fridge); wait just inside if all are busy
	local d = Data.Get(player)
	local stop: number? = nil
	for _ = 1, 10 do
		if not d or not m.Parent then break end
		stop = freeStop(player, d, rng)
		if stop then break end
		walking(false)
		task.wait(1)
	end
	if stop and m.Parent then
		taken[player] = taken[player] or {}
		;(taken[player] :: any)[stop] = true
		local s = shop.Stops[stop]
		walking(true)
		walkTo(m, hum, origin, s.at, 6)
		walking(false)
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local look = origin * Vector3.new(s.look.X, 0, s.look.Z)
			m:PivotTo(CFrame.lookAt(root.Position, Vector3.new(look.X, root.Position.Y, look.Z)))
		end
		task.wait(rng:NextNumber(2.5, 4.5))
		if taken[player] then (taken[player] :: any)[stop] = nil end
		-- carries a wrapped fish out
		local hand = m:FindFirstChild("RightHand") :: BasePart?
		if hand and m.Parent then
			local pack = Instance.new("Part")
			pack.Name = "FishPack"
			pack.Size = Vector3.new(0.5, 0.5, 1.6)
			pack.Color = Color3.fromRGB(236, 226, 200)
			pack.Material = Enum.Material.Fabric
			pack.CanCollide = false
			pack.CanQuery = false
			pack.CanTouch = false
			pack.Massless = true
			pack.CFrame = hand.CFrame * CFrame.new(0, -0.3, -0.4)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = hand
			weld.Part1 = pack
			weld.Parent = pack
			pack.Parent = m
		end
	end
	walking(true)
	for _, p in shop.Out do
		if not walkTo(m, hum, origin, p, 8) then return end
	end
	m:Destroy()
end

local function spawnShopper(player: Player, rplot: Model)
	local tpl = getTemplate()
	local origin = rplot:GetAttribute("Origin") :: CFrame?
	if not tpl or not origin then
		return
	end
	local folder = rplot:FindFirstChild("Shoppers")
	if not folder then
		folder = Instance.new("Folder")
		;(folder :: Folder).Name = "Shoppers"
		;(folder :: Folder).Parent = rplot
	end
	local rng = Random.new()
	local m = tpl:Clone()
	dress(m, rng)
	local sp = Build.Shop.Spawn
	local at = origin * CFrame.new(sp.X + rng:NextNumber(-0.4, 0.4), sp.Y, sp.Z)
	m:PivotTo(CFrame.lookAt(at.Position, (origin * CFrame.new(sp.X, sp.Y, 0)).Position))
	m.Parent = folder
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		pcall(function() root:SetNetworkOwner(nil) end)
	end
	local list = shoppers[player] or {}
	shoppers[player] = list
	table.insert(list, m)
	task.spawn(function()
		local ok, err = pcall(runShopper, player, m, origin, rng)
		if not ok then
			warn("[RiverRooms] shopper: " .. tostring(err))
		end
		if m.Parent then m:Destroy() end
	end)
end

local function clearShoppers(player: Player)
	for _, m in shoppers[player] or {} do
		if m.Parent then m:Destroy() end
	end
	shoppers[player] = nil
	taken[player] = nil
end

local function onRiver(player: Player, rplot: Model): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local origin = rplot:GetAttribute("Origin") :: CFrame?
	return root ~= nil and origin ~= nil and (root.Position - origin.Position).Magnitude < ON_RIVER_RANGE
end

local function shopperStep(player: Player, d: any, now: number)
	local rplot = Plots.GetRiverPlot(player)
	local want = ownedCount(d)
	if not rplot or want == 0 or not onRiver(player, rplot) then
		if shoppers[player] then clearShoppers(player) end
		return
	end
	local list = shoppers[player] or {}
	for i = #list, 1, -1 do
		if not list[i].Parent then table.remove(list, i) end
	end
	shoppers[player] = list
	if #list < want and now - (lastSpawn[player] or 0) > 3 then
		lastSpawn[player] = now
		spawnShopper(player, rplot)
	end
end

function RiverRooms.ShopperCount(player: Player): number
	local n = 0
	for _, m in shoppers[player] or {} do
		if m.Parent then n += 1 end
	end
	return n
end

---------------------------------------------------------------------
local function setupGroups()
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(SHOPPER_GROUP) then
			PhysicsService:RegisterCollisionGroup(SHOPPER_GROUP)
		end
		if not PhysicsService:IsCollisionGroupRegistered(PLAYER_GROUP) then
			PhysicsService:RegisterCollisionGroup(PLAYER_GROUP)
		end
		-- shoppers never block players (or each other); both still stand on the world
		PhysicsService:CollisionGroupSetCollidable(SHOPPER_GROUP, SHOPPER_GROUP, false)
		PhysicsService:CollisionGroupSetCollidable(SHOPPER_GROUP, PLAYER_GROUP, false)
	end)
	local function tag(char: Model)
		for _, p in char:GetDescendants() do
			if p:IsA("BasePart") then p.CollisionGroup = PLAYER_GROUP end
		end
		char.DescendantAdded:Connect(function(p)
			if p:IsA("BasePart") then p.CollisionGroup = PLAYER_GROUP end
		end)
	end
	local function onPlayer(player: Player)
		if player.Character then tag(player.Character) end
		player.CharacterAdded:Connect(tag)
	end
	for _, p in Players:GetPlayers() do onPlayer(p) end
	Players.PlayerAdded:Connect(onPlayer)
end

function RiverRooms.Start()
	setupGroups()
	Players.PlayerRemoving:Connect(function(player)
		clearShoppers(player)
		nextEvent[player] = nil
		eventEnds[player] = nil
		lastSpawn[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local d = Data.IsLoaded(player) and Data.Get(player) :: any
				if d and Plots.GetPlot(player) then
					local ok, err = pcall(function()
						eventStep(player, d, now)
						shopperStep(player, d, now)
						signStep(player, d)
					end)
					if not ok then
						warn("[RiverRooms] " .. tostring(err))
					end
				elseif shoppers[player] then
					clearShoppers(player)
				end
			end
		end
	end)
end

return RiverRooms
