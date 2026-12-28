--!strict
-- BlasterClient: aims and fires the Blaster water gun (server checks every hit), draws water streams
-- for everyone's shots, shows a crosshair and a hit marker.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Client = ReplicatedStorage:WaitForChild("Client")
local UIKit = require(Client:WaitForChild("UIKit"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local shootEvent = Remotes:WaitForChild("Shoot") :: RemoteEvent
local shotEvent = Remotes:WaitForChild("Shot") :: RemoteEvent

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local BL = GameConfig.Blaster
local CROSSHAIR = "rbxasset://textures/GunCursor.png"

local equipped: Tool? = nil
local lastFire = 0

-- hit marker in the middle of the screen
local screen = Instance.new("ScreenGui")
screen.Name = "BlasterUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.Parent = player:WaitForChild("PlayerGui")
local marker = UIKit.Label(screen, "✖", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(40, 40), TextColor3 = Color3.fromRGB(255, 80, 80), Visible = false })

local function muzzlePos(tool: Tool?): Vector3?
	local m = tool and tool:FindFirstChild("Muzzle") :: BasePart?
	return m and m.Position
end

-- Water: a squirt that arcs a little, a trail of droplets, and a splash where it lands.
local WATER = Color3.fromRGB(120, 210, 255)
local FOAM = Color3.fromRGB(225, 248, 255)

local function bit(shape: Enum.PartType, color: Color3, size: Vector3, cf: CFrame, transparency: number): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Glass
	p.Color = color
	p.Transparency = transparency
	p.Reflectance = 0.15
	p.Size = size
	p.CFrame = cf
	p.Parent = workspace
	return p
end

local splashEmitter: ParticleEmitter? = nil
local splashAnchor: Attachment? = nil
local function splash(at: Vector3, color: Color3)
	if not splashEmitter then
		local a = Instance.new("Attachment")
		a.Name = "WaterSplash"
		a.Parent = workspace.Terrain
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Enabled = false
		e.Lifetime = NumberRange.new(0.25, 0.45)
		e.Speed = NumberRange.new(8, 16)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Acceleration = Vector3.new(0, -50, 0)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.1) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.LightEmission = 0.3
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = a
		splashAnchor = a
		splashEmitter = e
	end
	local a = splashAnchor :: Attachment
	local e = splashEmitter :: ParticleEmitter
	a.WorldPosition = at
	e.Color = ColorSequence.new(FOAM, color)
	e:Emit(14)
	-- a flat ring of foam that spreads out
	local ring = bit(Enum.PartType.Cylinder, FOAM, Vector3.new(0.1, 0.8, 0.8), CFrame.new(at + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), 0.2)
	TweenService:Create(ring, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.1, 3.2, 3.2), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.4)
end

local function tracer(from: Vector3, to: Vector3, color: Color3)
	local dist = (to - from).Magnitude
	if dist < 0.5 then
		return
	end
	-- the stream: a few short segments along a gentle arc, so it reads as water, not a laser
	local sag = math.min(dist * 0.06, 3)
	local function at(t: number): Vector3
		return from:Lerp(to, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
	end
	local SEG = 6
	for i = 0, SEG - 1 do
		local a, b = at(i / SEG), at((i + 1) / SEG)
		local len = (b - a).Magnitude
		local w = 0.32 - i * 0.025
		local seg = bit(Enum.PartType.Block, color, Vector3.new(w, w, len + 0.15), CFrame.lookAt(a, b) * CFrame.new(0, 0, -len / 2), 0.35)
		TweenService:Create(seg, TweenInfo.new(0.16 + i * 0.02), { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) }):Play()
		Debris:AddItem(seg, 0.3)
	end
	-- droplets that fly a little further and fall
	for _ = 1, 5 do
		local t = math.random()
		local p = at(t) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.4
		local d = bit(Enum.PartType.Ball, FOAM, Vector3.one * (0.18 + math.random() * 0.14), CFrame.new(p), 0.25)
		TweenService:Create(d, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = p - Vector3.new(0, 1.8, 0), Transparency = 1 }):Play()
		Debris:AddItem(d, 0.4)
	end
	splash(to, color)
end

local function playShotSound(at: Vector3, volume: number)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = GameConfig.Sounds.Blaster
	s.Volume = volume
	s.PlaybackSpeed = 0.95 + math.random() * 0.15
	s.RollOffMaxDistance = 150
	s.Parent = a
	s:Play()
	Debris:AddItem(a, 2)
end

local function fire()
	local tool = equipped
	if not tool then
		return
	end
	local now = os.clock()
	if now - lastFire < BL.Cooldown then
		return
	end
	lastFire = now
	local target = mouse.Hit.Position
	shootEvent:FireServer(target)
	-- instant local feedback; the server's result comes back through Shot
	local from = muzzlePos(tool)
	if from then
		local dir = target - from
		local to = if dir.Magnitude > BL.Range then from + dir.Unit * BL.Range else target
		tracer(from, to, WATER)
		playShotSound(from, 0.6)
	end
end

shotEvent.OnClientEvent:Connect(function(userId: number, to: Vector3, hitPlayer: boolean)
	if userId == player.UserId then
		if hitPlayer then
			marker.Position = UDim2.fromOffset(mouse.X, mouse.Y + 36)
			marker.Visible = true
			UIKit.Pop(marker, 1.6, 0.15)
			UIKit.Play("Click", 0.6, 1.6)
			task.delay(0.2, function()
				marker.Visible = false
			end)
		end
		return
	end
	local shooter = Players:GetPlayerByUserId(userId)
	local tool = shooter and shooter.Character and shooter.Character:FindFirstChild("Blaster") :: Tool?
	local from = muzzlePos(tool)
	if from then
		tracer(from, to, Color3.fromRGB(90, 170, 255))
		playShotSound(from, 0.5)
	end
end)

local function hook(tool: Tool)
	tool.Activated:Connect(fire)
	tool.Equipped:Connect(function()
		equipped = tool
		mouse.Icon = CROSSHAIR
	end)
	tool.Unequipped:Connect(function()
		if equipped == tool then
			equipped = nil
		end
		mouse.Icon = ""
	end)
end

local hooked: { [Tool]: boolean } = {}
local function watch(container: Instance)
	local function check(child: Instance)
		if child:IsA("Tool") and child:GetAttribute("Blaster") and not hooked[child] then
			hooked[child] = true
			hook(child)
			if child.Parent == player.Character then
				equipped = child
				mouse.Icon = CROSSHAIR
			end
		end
	end
	container.ChildAdded:Connect(check)
	for _, c in container:GetChildren() do
		check(c)
	end
end

local function onCharacter(char: Model)
	equipped = nil
	mouse.Icon = ""
	watch(char)
	watch(player:WaitForChild("Backpack"))
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end
