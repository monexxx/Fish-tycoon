--!strict
-- Fishing: rod tools, casting, bites, reel validation, catches, rod shop.
-- The server rolls the fish and checks the reel timing; the client only plays the minigame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local RodModels = require(ReplicatedStorage:WaitForChild("RodModels"))
local BobberModels = require(ReplicatedStorage:WaitForChild("BobberModels"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))

local Fishing = {}
local CFG = GameConfig.Fishing
local rng = Random.new()

type Session = {
	id: string,
	stage: string, -- "wait" | "bite"
	waterId: string,
	slot: number,
	weight: number,
	biteAt: number,
	bobber: BasePart,
	token: number,
}

local sessions: { [Player]: Session } = {}
local lastCast: { [Player]: number } = {}
local bobberFolder = Instance.new("Folder")
bobberFolder.Name = "Bobbers"
bobberFolder.Parent = workspace

---------------------------------------------------------------------
-- Rod tool
---------------------------------------------------------------------
local function makeRodTool(rodId: string, skinId: string?): Tool
	local rod = GameConfig.RodById[rodId]
	local tool = Instance.new("Tool")
	tool.Name = rod.Name
	tool.CanBeDropped = false
	tool.ToolTip = rod.Name .. " • Click to cast"
	tool.TextureId = GameConfig.Icons.Cast
	tool:SetAttribute("RodId", rodId)
	if skinId and skinId ~= "Default" then
		tool:SetAttribute("SkinId", skinId)
	end
	-- No part called "Handle": that stops Roblox's stiff "arm straight out" tool pose.
	-- We weld the rod into the hand ourselves, held low at the side and angled up,
	-- like a real angler.
	tool.RequiresHandle = false
	local grip = RodModels.BuildInto(tool, rodId, nil, skinId)
	grip.Name = "RodGrip"
	local holdWeld: Weld? = nil
	tool.Equipped:Connect(function()
		local char = tool.Parent
		local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
		if not hand then
			return
		end
		if holdWeld then
			holdWeld:Destroy()
		end
		local w = Instance.new("Weld")
		w.Name = "RodHold"
		w.Part0 = hand
		w.Part1 = grip
		-- C0: where the hand holds it (just under the palm), rod tilted 40° up and a little outwards
		w.C0 = CFrame.new(0, -0.25, -0.1) * CFrame.Angles(0, math.rad(-10), 0) * CFrame.Angles(math.rad(40), 0, 0)
		-- C1: the spot on the rod in the hand (the grip just behind the reel)
		w.C1 = CFrame.new(0, 0, -0.15)
		w.Parent = grip
		holdWeld = w
	end)
	tool.Unequipped:Connect(function()
		if holdWeld then
			holdWeld:Destroy()
			holdWeld = nil
		end
	end)
	return tool
end

-- Gives (or replaces) the player's rod tool for their equipped rod.
function Fishing.GiveRod(player: Player)
	local d = Data.Get(player)
	if not d then
		return
	end
	Fishing.Cancel(player, nil)
	local wasEquipped = false
	for _, container in { player:FindFirstChild("Backpack"), player.Character } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("RodId") then
					if t.Parent == player.Character then
						wasEquipped = true
					end
					t:Destroy()
				end
			end
		end
	end
	local tool = makeRodTool(d.rod, (d :: any).skin)
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then
		return
	end
	local avatar = player.Character
	local function clearBack()
		local old = avatar and avatar:FindFirstChild("StowedFishingRod")
		if old then old:Destroy() end
	end
	local function stow()
		if not avatar or avatar~=player.Character or tool.Parent~=backpack then return end
		local torso = (avatar:FindFirstChild("UpperTorso") or avatar:FindFirstChild("Torso")) :: BasePart?
		if not torso then return end
		clearBack()
		local model = RodModels.BuildModel(d.rod,(d :: any).skin)
		model.Name="StowedFishingRod"
		model:ScaleTo(0.82)
		local grip = model.PrimaryPart :: BasePart
		local mount = CFrame.new(-.88,-1.15,torso.Size.Z/2+.38)*CFrame.Angles(0,0,math.rad(-32))*CFrame.Angles(math.pi/2,0,0)
		model:PivotTo(torso.CFrame*mount)
		for _,part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored=false
				part.CanCollide=false
				part.CanQuery=false
				part.CanTouch=false
				part.Massless=true
			end
		end
		local joint=Instance.new("Weld")
		joint.Name="BackMount"
		joint.Part0=torso
		joint.Part1=grip
		joint.C0=mount
		joint.Parent=grip
		model.Parent=avatar
	end
	clearBack()
	tool.Equipped:Connect(clearBack)
	tool.Unequipped:Connect(function() task.defer(stow) end)
	tool.Parent = backpack
	task.defer(stow)
	if wasEquipped and player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum:EquipTool(tool)
		end
	end
end

local function equippedRod(player: Player): Tool?
	local char = player.Character
	if not char then
		return nil
	end
	for _, t in char:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("RodId") then
			return t
		end
	end
	return nil
end

-- Luck multiplier from the boat the player is sitting in (any seat of their own boat), or nil.
local function inOwnBoat(player: Player): number?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local boat = seat and seat:FindFirstAncestorWhichIsA("Model")
	if not boat or boat:GetAttribute("OwnerId") ~= player.UserId then
		return nil
	end
	local def = GameConfig.BoatById[boat:GetAttribute("BoatId") :: string]
	return def and def.Luck or nil
end
Fishing.InOwnBoat = inOwnBoat

---------------------------------------------------------------------
-- Sessions
---------------------------------------------------------------------
local function destroyBobber(s: Session)
	if s.bobber and s.bobber.Parent then
		s.bobber:Destroy()
	end
end

-- Ends any fishing in progress. `reason` (optional) is sent to the client.
function Fishing.Cancel(player: Player, reason: string?)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	destroyBobber(s)
	if player.Parent then
		Net.Events.Fishing:FireClient(player, "Cancelled", { id = s.id, reason = reason })
	end
end

local function makeBobber(player: Player, rodTool: Tool, at: Vector3): BasePart
	local style = RodModels.Style(rodTool:GetAttribute("RodId") :: string, rodTool:GetAttribute("SkinId") :: string?)
	local d = Data.Get(player)
	local bob = BobberModels.Build(d and (d :: any).bobber or "Classic", style.bobber, style.bobberTop)
	bob.Name = player.Name .. "_Bobber"
	local a1 = Instance.new("Attachment")
	a1.Name = "LineAttachment"
	a1.Position = Vector3.new(0, 0.4, 0)
	a1.Parent = bob
	local tipPart = rodTool:FindFirstChild("Tip")
	local a0 = tipPart and tipPart:FindFirstChild("TipAttachment") :: Attachment?
	if a0 then
		local line = Instance.new("Beam")
		line.Name = "Line"
		line.Attachment0 = a0
		line.Attachment1 = a1
		line.Width0 = 0.06
		line.Width1 = 0.06
		line.Color = ColorSequence.new(style.line)
		line.LightEmission = if style.tipNeon then 0.6 else 0
		line.FaceCamera = true
		line.CurveSize0 = -1.5
		line.Segments = 12
		line.Parent = bob
	end
	local tipPos = (tipPart :: BasePart?) and (tipPart :: BasePart).Position or at + Vector3.new(0, 6, 0)
	-- face the bobber towards the player (so the duck/skull look back at you)
	local flat = Vector3.new(tipPos.X - at.X, 0, tipPos.Z - at.Z)
	local facing = if flat.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, flat.Unit) else CFrame.new()
	bob.Parent = bobberFolder -- in the world first, so the welded decorations follow the root
	bob.CFrame = CFrame.new(tipPos) * facing
	-- arc out to the water; decorations are welded to the root so they follow
	local target = CFrame.new(at + Vector3.new(0, 0.2, 0)) * facing
	local tween = TweenService:Create(bob, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = target })
	tween:Play()
	return bob
end

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Exclude

-- Returns the WaterId under a point, or nil if it is land / nothing.
local function waterAt(point: Vector3): string?
	local exclude: { Instance } = { bobberFolder }
	local boats = workspace:FindFirstChild("Boats")
	if boats then
		table.insert(exclude, boats)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	waterParams.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(Vector3.new(point.X, 60, point.Z), Vector3.new(0, -100, 0), waterParams)
	if result and result.Instance:GetAttribute("WaterId") then
		return result.Instance:GetAttribute("WaterId") :: string
	end
	return nil
end
Fishing.WaterAt = waterAt

local function onCast(player: Player, target: any)
	if typeof(target) ~= "Vector3" or target.X ~= target.X or target.Z ~= target.Z then
		return
	end
	local d = Data.Get(player)
	if not d then
		return
	end
	if sessions[player] then
		Fishing.Cancel(player, nil) -- clicking again reels in
		return
	end
	local now = os.clock()
	if lastCast[player] and now - lastCast[player] < CFG.CastCooldown then
		return
	end
	local rodTool = equippedRod(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not rodTool or not root or not hum or hum.Health <= 0 then
		return
	end
	if #d.backpack >= Data.BackpackSize(player) then
		Net.Toast(player, "🎒 Backpack full! Load your conveyor or visit the Fish Shop.", "error")
		return
	end
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if flat.Magnitude > CFG.CastRange + 4 or flat.Magnitude < CFG.MinCastDistance - 1 then
		Net.Toast(player, "Too far! Cast closer to the water.", "error")
		return
	end
	local waterId = waterAt(target)
	if not waterId then
		Net.Toast(player, "Cast into the water!", "error")
		return
	end
	-- you have to stand at the water's edge (or on a dock / boat) to fish
	local nearWater = false
	local dir = flat.Unit
	for dist = 0, CFG.NearWater + 2, 1 do
		if waterAt(root.Position + dir * dist) then
			nearWater = true
			break
		end
	end
	if not nearWater then
		Net.Toast(player, "🌊 Walk up to the water to fish!", "error")
		return
	end
	if not Data.IsWaterUnlocked(player, waterId) then
		Net.Toast(player, "You haven't unlocked this water yet!", "error")
		return
	end
	lastCast[player] = now
	local water = GameConfig.WaterById[waterId]
	local boat = inOwnBoat(player)
	local luck = Data.Luck(player, boat)
	-- NIGHT (Server.Night sets these hooks): night luck / bite speed, and maybe a glowing night fish ("Night_<n>")
	local nightSpeed = 1
	if Fishing.NightMods then
		local ok, nl, ns = pcall(Fishing.NightMods, player, target)
		if ok and type(nl) == "number" and type(ns) == "number" then
			luck *= nl
			nightSpeed = ns
		end
	end
	local slot = FishLogic.RollSlot(luck, rng)
	local fishWater = waterId
	if Fishing.NightRoll then
		local ok, nslot = pcall(Fishing.NightRoll, player, target, luck, rng)
		if ok and type(nslot) == "number" and FishLogic.Info(FishLogic.Key("Night", nslot)) then
			fishWater, slot = "Night", nslot
		end
	end
	local weight = FishLogic.RollWeight((FishLogic.Info(FishLogic.Key(fishWater, slot)) :: FishLogic.FishInfo).Def, rng)
	local rod = GameConfig.RodById[d.rod]
	local speed = rod.Speed * (if d.buttons.BaitBucket then CFG.BaitBucketSpeed else 1)
	local bait = Data.ActiveBait(player)
	if bait then
		speed *= bait.Speed
	end
	speed *= nightSpeed
	speed *= 1 - Data.TrophyPerk(player, "Bite") -- Angler Trophies: shorter bite wait
	local wait = (CFG.BiteMin + rng:NextNumber() * (CFG.BiteMax - CFG.BiteMin)) * speed
	if Fishing.InstantBite[player] then
		wait = 0.6 -- admin testing switch
	end
	local landing = Vector3.new(target.X, 0, target.Z) -- every water surface is at Y = 0
	local s: Session = {
		id = HttpService:GenerateGUID(false),
		stage = "wait",
		waterId = fishWater,
		slot = slot,
		weight = weight,
		biteAt = 0,
		bobber = makeBobber(player, rodTool, landing),
		token = 0,
	}
	sessions[player] = s
	Net.Events.Fishing:FireClient(player, "Cast", { id = s.id, at = landing, water = waterId, boat = boat })

	task.delay(wait, function()
		if sessions[player] ~= s then
			return
		end
		s.stage = "bite"
		s.biteAt = os.clock()
		local info = FishLogic.Info(FishLogic.Key(fishWater, slot)) :: FishLogic.FishInfo
		-- dunk the bobber
		if s.bobber.Parent then
			local down = s.bobber.CFrame * CFrame.new(0, -0.5, 0)
			TweenService:Create(s.bobber, TweenInfo.new(0.15), { CFrame = down }):Play()
		end
		local waterIndex = GameConfig.WaterIndex[waterId]
		Net.Events.Fishing:FireClient(player, "Bite", {
			id = s.id,
			tier = info.Tier,
			speed = info.Rarity.FishSpeed * (1 + (waterIndex - 1) * 0.025),
			jitter = info.Rarity.Jitter,
			control = GameConfig.RodById[d.rod].Control,
			auto = d.autoFish and Data.HasPass(player, "AutoFish"),
			at = s.bobber.Position,
		})
		-- session timeout
		task.delay(CFG.ReelMaxSeconds, function()
			if sessions[player] == s then
				Fishing.Cancel(player, "The fish got bored and swam away...")
			end
		end)
	end)
end

local function catchFish(player: Player, s: Session)
	local d = Data.Get(player)
	if not d then
		return
	end
	local key = FishLogic.Key(s.waterId, s.slot)
	local info = FishLogic.Info(key) :: FishLogic.FishInfo
	if #d.backpack >= Data.BackpackSize(player) then
		Net.Toast(player, "🎒 Backpack full! The fish slipped away.", "error")
		return
	end
	table.insert(d.backpack, { f = key, w = s.weight })
	-- Admin grants still go into the bag but cannot unlock permanent luck.
	local isNew = s.id ~= "admin" and d.index[key] == nil
	local before = if isNew then GameConfig.CompletedWaters(d.index) else 0
	if s.id ~= "admin" and (isNew or s.weight > d.index[key]) then
		d.index[key] = s.weight
	end
	d.caught += 1
	if s.weight > d.biggest then
		d.biggest = s.weight
		d.biggestKey = key
	end
	local value = math.floor(FishLogic.BaseValue(key, s.weight) * Data.MoneyMult(player))
	Net.Events.Fishing:FireClient(player, "Caught", { id = s.id, key = key, weight = s.weight, value = value, isNew = isNew })
	if isNew and GameConfig.CompletedWaters(d.index) > before then
		local water = GameConfig.WaterById[s.waterId]
		Net.Toast(player, string.format("🏆 %s 8/8! +%.0f%% permanent rod luck", water.Name, GameConfig.IndexBonus * 100), "success")
	end
	-- visual only: every other client shows the hold-up pose on this player's character
	Net.Events.ShowCatch:FireAllClients(player, key, s.weight)
	if info.Tier >= 5 then
		Net.Events.Announce:FireAllClients(player.DisplayName, key, s.weight)
	end
	if Fishing.OnCatch then -- Angler Trophies (Server.Trophies): rare-school / night counters + awards
		task.spawn(Fishing.OnCatch, player, key, s.weight, s.id == "admin")
	end
	Data.Changed(player)
end

-- Admin: hand the player a fish as if they had just caught it (plays the catch pop-up too).
Fishing.InstantBite = {} :: { [Player]: boolean }
Fishing.OnCatch = nil :: ((Player, string, number, boolean) -> ())? -- set by Server.Trophies
function Fishing.AdminCatch(player: Player, waterId: string, slot: number, weight: number)
	catchFish(player, { id = "admin", stage = "bite", waterId = waterId, slot = slot, weight = weight, biteAt = 0, bobber = nil :: any, token = 0 })
end

local function onReel(player: Player, id: any, success: any)
	local s = sessions[player]
	if not s or s.id ~= id or s.stage ~= "bite" then
		return
	end
	local elapsed = os.clock() - s.biteAt
	local d = Data.Get(player)
	local auto = d ~= nil and d.autoFish and Data.HasPass(player, "AutoFish")
	local minTime = if auto then CFG.AutoReelSeconds - 0.3 else CFG.BiteReactSeconds + CFG.ReelMinSeconds - 0.3
	if success == true and elapsed < minTime then
		-- too fast to be a real reel: treat as an escape
		success = false
	end
	sessions[player] = nil
	destroyBobber(s)
	if success == true then
		catchFish(player, s)
	else
		Net.Events.Fishing:FireClient(player, "Escaped", { id = s.id })
	end
end

---------------------------------------------------------------------
-- Rod shop (needs the Rod Rack)
---------------------------------------------------------------------
Net.Handle("BuyRod", function(player, rodId)
	local d = Data.Get(player)
	local rod = type(rodId) == "string" and GameConfig.RodById[rodId] or nil
	if not d or not rod then
		return false, "Unknown rod"
	end
	if d.rods[rod.Id] then
		return false, "You already own this rod"
	end
	if true then
		return false, "Rods are bought from the buttons on your plot now!"
	end
	if not Data.Spend(player, rod.Price) then
		return false, "Not enough money!"
	end
	d.rods[rod.Id] = true
	d.rod = rod.Id
	Fishing.GiveRod(player)
	Data.Changed(player)
	Net.Events.Effect:FireClient(player, "Purchase")
	return true, "Bought the " .. rod.Name .. "!"
end)

Net.Handle("EquipRod", function(player, rodId)
	local d = Data.Get(player)
	if not d or type(rodId) ~= "string" or not d.rods[rodId] or not GameConfig.RodById[rodId] then
		return false, "You don't own that rod"
	end
	if d.rod ~= rodId then
		d.rod = rodId
		Fishing.GiveRod(player)
		Data.Changed(player)
	end
	return true, nil
end)

Net.Handle("SetAuto", function(player, on)
	local d = Data.Get(player)
	if not d then
		return false, nil
	end
	if on == true and not Data.HasPass(player, "AutoFish") then
		return false, "You need the Auto Fish gamepass"
	end
	d.autoFish = on == true
	Data.Changed(player)
	return true, nil
end)

---------------------------------------------------------------------
function Fishing.Start()
	Net.Events.Cast.OnServerEvent:Connect(onCast)
	Net.Events.Reel.OnServerEvent:Connect(onReel)
	Net.Events.CancelCast.OnServerEvent:Connect(function(player)
		Fishing.Cancel(player, nil)
	end)

	local function hookCharacter(player: Player, char: Model)
		if Data.IsLoaded(player) then
			task.defer(Fishing.GiveRod, player)
		end
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if hum then
			hum.Died:Connect(function()
				Fishing.Cancel(player, nil)
			end)
		end
		-- unequipping the rod reels in
		char.ChildRemoved:Connect(function(child)
			if child:IsA("Tool") and child:GetAttribute("RodId") then
				Fishing.Cancel(player, nil)
			end
		end)
	end

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(char)
			hookCharacter(player, char)
		end)
		if player.Character then
			hookCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Data.Loaded:Connect(function(player)
		if player.Character then
			Fishing.GiveRod(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		Fishing.Cancel(player, nil)
		lastCast[player] = nil
	end)
end

return Fishing
