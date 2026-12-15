--!strict
-- BlasterClient: aims and fires the Blaster (server checks every hit), draws laser tracers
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

-- Neon laser bolt that fades out.
local function tracer(from: Vector3, to: Vector3, color: Color3)
	local dist = (to - from).Magnitude
	if dist < 0.5 then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.new(0.18, 0.18, dist)
	p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -dist / 2)
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(0.18), { Transparency = 1, Size = Vector3.new(0.05, 0.05, dist) }):Play()
	Debris:AddItem(p, 0.25)
	-- small spark where it lands
	local spark = Instance.new("Part")
	spark.Shape = Enum.PartType.Ball
	spark.Anchored = true
	spark.CanCollide = false
	spark.CanQuery = false
	spark.CanTouch = false
	spark.Material = Enum.Material.Neon
	spark.Color = color
	spark.Size = Vector3.new(0.6, 0.6, 0.6)
	spark.Position = to
	spark.Parent = workspace
	TweenService:Create(spark, TweenInfo.new(0.2), { Transparency = 1, Size = Vector3.new(1.6, 1.6, 1.6) }):Play()
	Debris:AddItem(spark, 0.25)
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
		tracer(from, to, Color3.fromRGB(80, 255, 120))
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
		tracer(from, to, Color3.fromRGB(255, 90, 90))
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

