--!strict
-- FishingClient: casting input, the "!" bite alert, the reel minigame, the catch cinematic,
-- the mobile Cast button and Auto Fish. The server decides everything that matters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local FishModels = require(ReplicatedStorage:WaitForChild("FishModels"))
local Client = ReplicatedStorage:WaitForChild("Client")
local UIKit = require(Client:WaitForChild("UIKit"))
local ClientState = require(Client:WaitForChild("ClientState"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local castEvent = Remotes:WaitForChild("Cast") :: RemoteEvent
local reelEvent = Remotes:WaitForChild("Reel") :: RemoteEvent
local cancelEvent = Remotes:WaitForChild("CancelCast") :: RemoteEvent
local fishingEvent = Remotes:WaitForChild("Fishing") :: RemoteEvent
local toastEvent = Remotes:WaitForChild("Toast") :: RemoteEvent

local player = Players.LocalPlayer
local CFG = GameConfig.Fishing

-- "idle" | "casting" | "waiting" | "bite" | "reeling"
local state = "idle"
local sessionId: string? = nil
local equippedTool: Tool? = nil
local holding = false
local holdButtonDown = false

---------------------------------------------------------------------
-- UI
---------------------------------------------------------------------
local screen = Instance.new("ScreenGui")
screen.Name = "FishingUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 5
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = player:WaitForChild("PlayerGui")
UIKit.AutoScale(screen)

-- status line under the crosshair area ("Waiting for a bite...")
local status = UIKit.Label(screen, "", { Name = "Status", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromOffset(420, 36), Visible = false })

-- big "!"
local bang = UIKit.Label(screen, "!", { Name = "Bang", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(160, 200), TextColor3 = Color3.fromRGB(255, 225, 60), Visible = false })
local bangStroke = bang:FindFirstChildOfClass("UIStroke") :: UIStroke
bangStroke.Thickness = 6

-- Reel minigame (styled like the panels: shadow, blue gradient card, yellow title tab)
local reel = UIKit.Frame(screen, { Name = "Reel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.72, 0.5), Size = UDim2.fromOffset(190, 466), BackgroundTransparency = 1, Visible = false })
local reelShadow = UIKit.Frame(reel, { Name = "Shadow", Position = UDim2.fromOffset(5, 9), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 15, 35), BackgroundTransparency = 0.55 })
UIKit.Corner(reelShadow, 16)
local reelCard = UIKit.Frame(reel, { Name = "Card", Size = UDim2.fromScale(1, 1) })
UIKit.Corner(reelCard, 16)
UIKit.StrokeOn(reelCard, 3)
UIKit.Gradient(reelCard, Color3.fromRGB(28,66,100), Color3.fromRGB(17,39,65))
local reelTab = UIKit.Frame(reel, { Name = "TitleBar", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(172, 42) })
UIKit.Corner(reelTab, 14)
UIKit.StrokeOn(reelTab, 4)
UIKit.Gradient(reelTab, Color3.fromRGB(255,224,112), Color3.fromRGB(255,187,45))
local reelTitle = UIKit.Label(reelTab, "REEL IT IN!", { Size = UDim2.new(1, -14, 1, -8), Position = UDim2.fromOffset(7, 4), ZIndex = 2 })
local reelTitleLimit = Instance.new("UITextSizeConstraint")
reelTitleLimit.MaxTextSize = 26
reelTitleLimit.Parent = reelTitle

local bar = UIKit.Frame(reel, { Name = "Bar", Position = UDim2.fromOffset(34, 36), Size = UDim2.fromOffset(84, 360), BackgroundColor3 = Color3.fromRGB(30, 90, 160) })
UIKit.Corner(bar, 14)
UIKit.StrokeOn(bar, 3)
UIKit.Gradient(bar, Color3.fromRGB(81,190,255), Color3.fromRGB(18,141,229))
local zone = UIKit.Frame(bar, { Name = "Zone", Size = UDim2.new(1, -10, 0.25, 0), Position = UDim2.new(0, 5, 0.5, 0), BackgroundColor3 = Color3.fromRGB(110, 240, 110), BackgroundTransparency = 0.15 })
UIKit.Corner(zone, 10)
local zoneGlow = UIKit.StrokeOn(zone, 3, Color3.fromRGB(215, 255, 215))
-- the catch zone glows: smooth looping pulse
TweenService:Create(zoneGlow, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 6 }):Play()
local fishIcon = UIKit.Label(bar, "🐟", { Name = "Fish", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(56, 56), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 })
local meterBack = UIKit.Frame(reel, { Name = "Meter", Position = UDim2.fromOffset(134, 36), Size = UDim2.fromOffset(20, 360), BackgroundColor3 = Color3.fromRGB(18, 24, 48) })
UIKit.Corner(meterBack, 12)
UIKit.StrokeOn(meterBack, 3)
-- fill is a clipping window; the red -> yellow -> green gradient stays fixed behind it
local meterFill = UIKit.Frame(meterBack, { Name = "Fill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.3), BackgroundTransparency = 1, ClipsDescendants = true })
UIKit.Corner(meterFill, 12)
local meterGrad = UIKit.Frame(meterFill, { Name = "Grad", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 360) })
UIKit.Corner(meterGrad, 12)
local mg = Instance.new("UIGradient")
mg.Rotation = 90
mg.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 230, 90)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 225, 70)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(235, 60, 60)),
})
mg.Parent = meterGrad
local hintPill = UIKit.Frame(reel,{Name="Instructions",Size=UDim2.fromOffset(174,44),Position=UDim2.fromOffset(8,405),BackgroundColor3=Color3.fromRGB(255,250,231)})
UIKit.Corner(hintPill,15)
local reelHint = UIKit.Label(hintPill,"",{Size=UDim2.fromScale(1,1),Font=UIKit.BodyFont,TextColor3=Color3.fromRGB(17,39,65)})
local outline = reelHint:FindFirstChildOfClass("UIStroke")
if outline then outline.Enabled=false end
local reelHintLimit = Instance.new("UITextSizeConstraint")
reelHintLimit.MaxTextSize = 18
reelHintLimit.Parent = reelHint
local reelRarity = UIKit.Frame(reel, { Name = "RarityBar", Position = UDim2.fromOffset(24, 454), Size = UDim2.fromOffset(140, 7), BackgroundColor3 = Color3.fromRGB(200, 200, 210) })
UIKit.Corner(reelRarity, 4)

-- Mobile Cast / Hold button (right side, above the jump button)
local castButton, castLabel = UIKit.Button(screen, "CAST", UIKit.Colors.Blue, { Name = "CastButton", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -40, 1, -190), Size = UDim2.fromOffset(130, 130), Visible = false })
UIKit.Corner(castButton, 65)
local castIcon = Instance.new("ImageLabel")
castIcon.Name = "Icon"
castIcon.BackgroundTransparency = 1
castIcon.Image = GameConfig.Icons.Cast
castIcon.ScaleType = Enum.ScaleType.Fit
castIcon.AnchorPoint = Vector2.new(0.5, 0)
castIcon.Position = UDim2.fromScale(0.5, 0.1)
castIcon.Size = UDim2.fromScale(0.55, 0.55)
castIcon.ZIndex = 3
castIcon.Parent = castButton
castLabel.Position = UDim2.fromScale(0.08, 0.62)
castLabel.Size = UDim2.fromScale(0.84, 0.28)

-- The catch itself is a cinematic (hold-up pose, camera per tier): see Client.CatchCinematic.
-- Effects are hooks in Client.CatchFX (vfx-artist).
local CatchCinematic = require(Client:WaitForChild("CatchCinematic"))
local AutoEmote = require(Client:WaitForChild("AutoEmote"))

-- Where the bobber was when the fish bit (the mythic cinematic zooms onto it).
local lastBobberPos: Vector3? = nil
local lastBiteId: string? = nil
local function myBobberPos(): Vector3?
	local folder = workspace:FindFirstChild("Bobbers")
	local bob = folder and folder:FindFirstChild(player.Name .. "_Bobber") :: BasePart?
	return bob and bob.Position
end

local function setStatus(text: string?)
	status.Visible = text ~= nil
	status.Text = text or ""
end

---------------------------------------------------------------------
-- Casting
---------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function refreshFilter()
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local bobbers = workspace:FindFirstChild("Bobbers")
	if bobbers then
		table.insert(list, bobbers)
	end
	local boats = workspace:FindFirstChild("Boats")
	if boats then
		table.insert(list, boats)
	end
	rayParams.FilterDescendantsInstances = list
end

-- Is there open water (not land) straight below this point?
local function waterBelow(point: Vector3): boolean
	local hit = workspace:Raycast(Vector3.new(point.X, 60, point.Z), Vector3.new(0, -100, 0), rayParams)
	return hit ~= nil and hit.Instance:GetAttribute("WaterId") ~= nil
end

-- How far the closest water is in this direction (nil = no water within NearWater studs).
local function waterDistance(origin: Vector3, dir: Vector3): number?
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.01 then
		return nil
	end
	flat = flat.Unit
	for d = 0, CFG.NearWater, 1 do
		if waterBelow(origin + flat * d) then
			return d
		end
	end
	return nil
end

-- Closest open-water surface point around the player (admin catches have no bobber).
local function nearestWater(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	refreshFilter()
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local base = if look.Magnitude > 0.01 then math.atan2(look.X, look.Z) else 0
	for dist = 8, 80, 8 do
		for i = 0, 15 do
			-- start straight ahead, then fan out to both sides
			local k = if i % 2 == 0 then i / 2 else -(i + 1) / 2
			local a = base + k * math.pi / 8
			local p = root.Position + Vector3.new(math.sin(a), 0, math.cos(a)) * dist
			local hit = workspace:Raycast(Vector3.new(p.X, 60, p.Z), Vector3.new(0, -100, 0), rayParams)
			if hit and hit.Instance:GetAttribute("WaterId") then
				return hit.Position
			end
		end
	end
	return nil
end

local function rootPart(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Picks where to cast: the mouse if it points at water in range, else straight ahead.
local function findTarget(useMouse: boolean): Vector3?
	local root = rootPart()
	if not root then
		return nil
	end
	refreshFilter()
	local origin = root.Position
	if useMouse then
		local cam = workspace.CurrentCamera
		local mouse = UserInputService:GetMouseLocation()
		local ray = cam:ViewportPointToRay(mouse.X, mouse.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, rayParams)
		if hit and hit.Instance:GetAttribute("WaterId") then
			local flat = Vector3.new(hit.Position.X - origin.X, 0, hit.Position.Z - origin.Z)
			if flat.Magnitude <= CFG.CastRange and flat.Magnitude >= CFG.MinCastDistance then
				return hit.Position
			elseif flat.Magnitude > CFG.CastRange then
				-- clamp to max range along that direction if that spot is water
				local p = origin + flat.Unit * (CFG.CastRange - 2)
				if waterBelow(p) then
					return Vector3.new(p.X, 0, p.Z)
				end
			end
		end
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then
		return nil
	end
	look = look.Unit
	for _, dist in { 18, 13, 24, 10, 30, 8 } do
		local p = origin + look * dist
		if waterBelow(p) then
			return Vector3.new(p.X, 0, p.Z)
		end
	end
	return nil
end

local lastActivate = 0
-- First catch guidance stays local. Only highlight a real, reachable water surface.
local guide = Instance.new("Part")
guide.Name="PracticeWater"
guide.Shape=Enum.PartType.Cylinder
guide.Size=Vector3.new(0.13,8,8)
guide.Color=Color3.fromRGB(113,237,89)
guide.Material=Enum.Material.Neon
guide.Anchored=true
guide.CanCollide=false
guide.CanTouch=false
guide.CanQuery=false
guide.CastShadow=false
guide.Transparency=0.46
local guidedTarget:Vector3? = nil
local hint = UIKit.Label(screen,"",{Name="FirstCatch",Size=UDim2.fromOffset(410,30),AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.63),Visible=false})
task.spawn(function()
	while screen.Parent do
		task.wait(.35)
		local profile = ClientState.Data
		guidedTarget=nil
		guide.Parent=nil
		hint.Visible=false
		local hud = screen.Parent and screen.Parent:FindFirstChild("GameUI")
		if hud and hud:GetAttribute("PanelOpen") then continue end
		if not profile or (profile.plot or 0)==0 or state~="idle" or CatchCinematic.Busy() then continue end
		if (profile.caught or 0)>0 then
			if profile.caught==1 and #profile.backpack>0 and profile.buttons.SellStand then
				hint.Text="Load your catch at the conveyor inlet"
				hint.Visible=true
			end
			continue
		end
		if not profile.buttons.SellStand then continue end
		hint.Visible=true
		if not equippedTool then hint.Text=if UserInputService.PreferredInput==Enum.PreferredInput.KeyboardAndMouse then "Press 1 to equip your rod" else "Select your fishing rod" continue end
		local root = rootPart()
		hint.Text="Walk to the water’s edge"
		if not root then continue end
		local point = findTarget(false) or nearestWater()
		if not point or (point-root.Position).Magnitude>CFG.CastRange or not waterDistance(root.Position,point-root.Position) then continue end
		local hit=workspace:Raycast(Vector3.new(point.X,60,point.Z),Vector3.new(0,-100,0),rayParams)
		if hit and hit.Instance:GetAttribute("WaterId") then
			guidedTarget=hit.Position
			guide.CFrame=CFrame.new(hit.Position+Vector3.new(0,.15,0))*CFrame.Angles(0,0,math.pi/2)
			guide.Parent=workspace
			hint.Text="Cast into the green circle"
		end
	end
	guide:Destroy()
end)

local function tryCast(useMouse: boolean)
	if not equippedTool then
		return
	end
	local now = os.clock()
	if now - lastActivate < 0.35 then
		return
	end
	lastActivate = now
	if state == "waiting" or state == "casting" then
		cancelEvent:FireServer()
		state = "idle"
		setStatus(nil)
		return
	end
	if state ~= "idle" then
		return
	end
	local target = findTarget(useMouse) or guidedTarget
	local root = rootPart()
	if target and root and not waterDistance(root.Position, target - root.Position) then
		target = nil -- the water is there, but you are standing too far from it
	end
	if not target then
		setStatus("Walk up to the water to fish! 🌊")
		task.delay(1.6, function()
			if state == "idle" then
				setStatus(nil)
			end
		end)
		return
	end
	state = "casting"
	UIKit.Play("Click", 0.35, 0.8)
	castEvent:FireServer(target)
	-- if the server refuses (toast), fall back to idle
	task.delay(1.5, function()
		if state == "casting" then
			state = "idle"
		end
	end)
end

---------------------------------------------------------------------
-- Reel minigame
---------------------------------------------------------------------
local reelConn: RBXScriptConnection? = nil
local reelSound: Sound? = nil

local REEL_SOUND_NAME = "ReelLoop"
local function stopReel()
	-- 22 Dec: also sweep any stray reel loops (one per reel used to be able to outlive its minigame)
	for _, child in screen:GetChildren() do
		if child.Name == REEL_SOUND_NAME and child:IsA("Sound") and child ~= reelSound then
			child:Destroy()
		end
	end
	if reelConn then
		reelConn:Disconnect()
		reelConn = nil
	end
	if reelSound then
		reelSound:Destroy()
		reelSound = nil
	end
	reel.Visible = false
	holding = false
end

local function startReel(id: string, params: { [string]: any })
	stopReel() -- never stack a second minigame/sound on top of an old one
	state = "reeling"
	reel.Visible = true
	UIKit.Pop(reel, 0.7)
	local tier = params.tier :: number
	local rarity = GameConfig.Rarities[tier]
	local fishStroke = fishIcon:FindFirstChildOfClass("UIStroke") :: UIStroke
	fishStroke.Color = rarity.Color
	fishStroke.Thickness = 4
	reelRarity.BackgroundColor3 = rarity.Color
	reelHint.Text = "Hold to rise  ↑\nRelease to drop  ↓"
	local zoneSize = math.clamp(params.control :: number, 0.1, 0.6)
	local training = ClientState.Data and (ClientState.Data.caught or 0) == 0
	if training then zoneSize = math.max(zoneSize,0.31) end
	zone.Size = UDim2.new(1, -8, zoneSize, 0)
	local zonePos = 0.5 - zoneSize / 2 -- top edge of the zone measured from the bottom (0..1)
	local zoneVel = 0
	local fishPos = 0.5
	local fishTarget = 0.5
	local nextTurn = 0
	local meter = CFG.ReelStartMeter
	local speed = (params.speed :: number) * (if training then 0.75 else 1)
	local jitter = params.jitter :: number
	-- Common fish stay near the middle of the bar; rarer fish roam further
	local range = (rarity :: any).Range or 0.45
	local rand = Random.new()
	local elapsed = 0

	local s = Instance.new("Sound")
	s.Name = REEL_SOUND_NAME
	s.SoundId = GameConfig.Sounds.Reel
	s.Looped = true
	s.Volume = 0
	s.Parent = screen
	s:Play()
	reelSound = s

	reelConn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.05)
		elapsed += dt
		local isHolding = holding or holdButtonDown
		-- green zone physics
		zoneVel += (if isHolding then CFG.ReelRise else -CFG.ReelGravity) * dt
		zoneVel *= math.exp(-1.5 * dt) -- a little drag so the bar is easy to steady
		zoneVel = math.clamp(zoneVel, -CFG.ReelMaxZoneSpeed, CFG.ReelMaxZoneSpeed)
		zonePos += zoneVel * dt
		if zonePos < 0 then
			zonePos = 0
			zoneVel = math.max(zoneVel, 0) * 0.3
		elseif zonePos > 1 - zoneSize then
			zonePos = 1 - zoneSize
			zoneVel = math.min(zoneVel, 0) * 0.3
		end
		-- fish wanders between random targets
		nextTurn -= dt
		if nextTurn <= 0 then
			fishTarget = 0.5 + rand:NextNumber(-range, range)
			nextTurn = jitter * rand:NextNumber(0.5, 1.5)
		end
		local diff = fishTarget - fishPos
		fishPos += math.clamp(diff, -speed * dt, speed * dt)
		-- meter
		local inside = fishPos >= zonePos and fishPos <= zonePos + zoneSize
		meter += (if inside then CFG.ReelFillRate else -CFG.ReelDrainRate) * dt
		-- draw (UI Y grows downwards)
		zone.Position = UDim2.new(0, 4, 1 - zonePos - zoneSize, 0)
		fishIcon.Position = UDim2.fromScale(0.5, 1 - fishPos)
		fishIcon.Rotation = math.sin(elapsed * 14) * 12
		zone.BackgroundColor3 = if inside then Color3.fromRGB(113,237,89) else Color3.fromRGB(240, 200, 90)
		meterFill.Size = UDim2.fromScale(1, math.clamp(meter, 0, 1))
		s.Volume = if inside then 0.35 else 0.08
		if meter >= 1 then
			stopReel()
			state = "idle"
			reelEvent:FireServer(id, true)
		elseif meter <= 0 then
			stopReel()
			state = "idle"
			reelEvent:FireServer(id, false)
		end
	end)
end

-- Hold input: mouse / space / gamepad anywhere, or the on-screen HOLD button
UserInputService.InputBegan:Connect(function(input, processed)
	if state ~= "reeling" then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.ButtonA then
		holding = true
	elseif (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not processed then
		holding = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.ButtonA or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		holding = false
	end
end)
castButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		if state == "reeling" then
			holdButtonDown = true
		end
	end
end)
castButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		holdButtonDown = false
	end
end)
castButton.Activated:Connect(function()
	if state ~= "reeling" then
		tryCast(false)
	end
end)

-- Jumping in the middle of the minigame shouldn't happen with Space; stop the jump while reeling
local function setJumpLock(locked: boolean)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not locked)
	end
end

---------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------
local function autoOn(): boolean
	local d = ClientState.Data
	return d ~= nil and d.autoFish == true and d.passes ~= nil and d.passes.AutoFish == true
end

fishingEvent.OnClientEvent:Connect(function(kind: string, data: { [string]: any })
	if kind == "Cast" then
		sessionId = data.id
		state = "waiting"
		setStatus(if data.boat then "🍀 Waiting for a bite... (boat luck!)" else "Waiting for a bite...")
		task.delay(0.45, function()
			if sessionId == data.id then
				UIKit.Play("Splash", 0.35, 1.2)
			end
		end)
	elseif kind == "Bite" then
		if data.id ~= sessionId then
			return
		end
		state = "bite"
		setStatus(nil)
		UIKit.Play("Splash", 0.8)
		bang.TextColor3 = if data.tier >= 4 then GameConfig.Rarities[data.tier].Color else Color3.fromRGB(255, 225, 60)
		bang.Visible = true
		UIKit.Pop(bang, 0.2, 0.4)
		lastBobberPos = (data.at :: Vector3?) or myBobberPos() or lastBobberPos
		lastBiteId = data.id
		local id = data.id :: string
		task.delay(CFG.BiteReactSeconds, function()
			bang.Visible = false
			if sessionId ~= id or state ~= "bite" then
				return
			end
			if data.auto then
				state = "reeling"
				setStatus("🤖 Auto reeling...")
				task.delay(CFG.AutoReelSeconds - CFG.BiteReactSeconds + 0.1, function()
					if sessionId == id and state == "reeling" then
						state = "idle"
						setStatus(nil)
						reelEvent:FireServer(id, true)
					end
				end)
			else
				setJumpLock(true)
				startReel(id, data)
			end
		end)
	elseif kind == "Caught" then
		setJumpLock(false)
		stopReel() -- the server can settle a reel first (timeout / auto): end the minigame + its sound
		sessionId = nil
		state = "idle"
		setStatus(nil)
		local caughtInfo = FishLogic.Info(data.key)
		if caughtInfo then
			-- a real catch zooms onto its bobber; admin catches use the water ahead
			local realBite = data.id ~= nil and data.id == lastBiteId and lastBobberPos ~= nil
			local spot = if realBite then lastBobberPos else nearestWater()
			lastBiteId = nil
			CatchCinematic.PlayLocal(caughtInfo, data, spot, realBite)
			if data.isNew and ClientState.Data then
				local water = caughtInfo.Water
				local index = ClientState.Data.index
				local found = 0
				for slot in water.Fish do
					-- The catch event can arrive before the personal index update.
					if slot == caughtInfo.Slot or index[water.Id .. "_" .. slot] then
						found += 1
					end
				end
				-- The server already sends the completion toast.
				if found < #water.Fish then
					local message = string.format("%s index %d/%d\nComplete for +%.0f%% permanent rod luck",
						water.Name, found, #water.Fish, GameConfig.IndexBonus * 100)
					local notice = UIKit.Label(screen, message, {
						Name = "IndexProgress", AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.fromScale(0.5, 0.15), Size = UDim2.new(0.8, 0, 0, 50),
						TextColor3 = Color3.fromRGB(155, 255, 202), ZIndex = 40, Active = false,
					})
					task.delay(3, function()
						notice:Destroy()
					end)
				end
			end
			if caughtInfo.Tier >= 5 then
				-- Legendary/Mythic: cheer once the cinematic has fully finished (never during it)
				task.spawn(function()
					local t0 = os.clock()
					while CatchCinematic.Busy() and os.clock() - t0 < 20 do
						task.wait(0.1)
					end
					task.wait(0.2)
					if not CatchCinematic.Busy() then
						AutoEmote.Play("cheer")
					end
				end)
			end
			if caughtInfo.Tier <= 3 then
				UIKit.Play("Coin", 0.5, 1 + caughtInfo.Tier * 0.06) -- tier 4+ sound is CatchFX.Fanfare
			end
		end
	elseif kind == "Escaped" then
		setJumpLock(false)
		stopReel() -- BUG 22 Dec: escapes never stopped the looping reel sound
		sessionId = nil
		state = "idle"
		setStatus("💨 The fish got away!")
		task.delay(1.6, function()
			if state == "idle" then
				setStatus(nil)
			end
		end)
	elseif kind == "Cancelled" then
		if data.id == sessionId then
			setJumpLock(false)
			stopReel()
			bang.Visible = false
			sessionId = nil
			state = "idle"
			setStatus(data.reason)
			if data.reason then
				task.delay(2, function()
					if state == "idle" then
						setStatus(nil)
					end
				end)
			end
		end
	end
end)

-- A refused cast comes back as a toast; drop out of "casting" right away
toastEvent.OnClientEvent:Connect(function()
	if state == "casting" then
		state = "idle"
	end
end)

---------------------------------------------------------------------
-- Rod equip tracking + mobile button
---------------------------------------------------------------------
local function updateCastButton()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	castButton.Visible = equippedTool ~= nil and (touch or state == "reeling" and touch)
	if state == "reeling" then
		castLabel.Text = "HOLD"
		UIKit.SetButtonColor(castButton, UIKit.Colors.Green)
	elseif state == "waiting" or state == "casting" or state == "bite" then
		castLabel.Text = "REEL IN"
		UIKit.SetButtonColor(castButton, UIKit.Colors.Yellow)
	else
		castLabel.Text = "CAST"
		UIKit.SetButtonColor(castButton, UIKit.Colors.Blue)
	end
end

local function hookTool(tool: Tool)
	tool.Activated:Connect(function()
		if state == "reeling" then
			return
		end
		tryCast(UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse)
	end)
end

local function onCharacter(char: Model)
	equippedTool = nil
	state = "idle"
	sessionId = nil
	stopReel()
	bang.Visible = false
	setStatus(nil)
	char.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child:GetAttribute("RodId") then
			equippedTool = child
			hookTool(child)
		end
	end)
	char.ChildRemoved:Connect(function(child)
		if child == equippedTool then
			equippedTool = nil
			if state == "reeling" then
				stopReel()
				setJumpLock(false)
			end
			state = "idle"
			setStatus(nil)
		end
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end

-- Auto Fish: cast by itself when idle with the rod out
task.spawn(function()
	while true do
		task.wait(1.2)
		if autoOn() and equippedTool and state == "idle" and not CatchCinematic.Busy() then
			local target = findTarget(false)
			if target then
				state = "casting"
				castEvent:FireServer(target)
				task.delay(1.5, function()
					if state == "casting" then
						state = "idle"
					end
				end)
			end
		end
	end
end)

RunService.Heartbeat:Connect(updateCastButton)

-- Other players' catches: render their hold-up pose and fish here (no camera).
local showCatchEvent = Remotes:WaitForChild("ShowCatch") :: RemoteEvent
showCatchEvent.OnClientEvent:Connect(function(who: Player, key: string, weight: number)
	if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
		CatchCinematic.ShowRemote(who, key, weight)
	end
end)
