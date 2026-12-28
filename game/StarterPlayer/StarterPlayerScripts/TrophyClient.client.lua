--!strict
-- TrophyClient (22 Dec): the "Trophy earned!" popup for the Angler Trophies (server: Server.Trophies).
-- A medal banner drops in at the top centre, between the goal line and the toasts, so it never covers the
-- task cards (right) or the boost timers (bottom left). Several trophies at once queue up.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local TrophyConfig = require(ReplicatedStorage:WaitForChild("TrophyConfig"))
if not TrophyConfig.Enabled then
	return -- trophies switched off: the server makes no TrophyEarned remote
end
local UIKit = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("UIKit"))
local figures = ReplicatedStorage:WaitForChild("TrophyFigures")
local earnedEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TrophyEarned") :: RemoteEvent

local player = Players.LocalPlayer
local screen = Instance.new("ScreenGui")
screen.Name = "TrophyUI"
screen.ResetOnSpawn = false
screen.DisplayOrder = 8
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = player:WaitForChild("PlayerGui")
UIKit.AutoScale(screen)

local W, H = 380, 88
local HOME = UDim2.new(0.5, 0, 0, 46)
local AWAY = UDim2.new(0.5, 0, 0, -H - 20)

local banner = UIKit.Frame(screen, { Name = "TrophyPopup", AnchorPoint = Vector2.new(0.5, 0), Position = AWAY, Size = UDim2.fromOffset(W, H),
	BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, ClipsDescendants = false })
UIKit.Corner(banner, 18)
local stroke = UIKit.StrokeOn(banner, 3)
local grad = UIKit.Gradient(banner, Color3.fromRGB(46, 58, 92), Color3.fromRGB(22, 28, 52))
-- shine sweep (clipped inside its own holder)
local clip = UIKit.Frame(banner, { Name = "Clip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true })
UIKit.Corner(clip, 18)
local shine = UIKit.Frame(clip, { Name = "Shine", BackgroundTransparency = 0.8, Size = UDim2.new(0, 40, 2, 0), Position = UDim2.new(-0.2, 0, -0.5, 0), Rotation = 20 })
-- medal on the left, overlapping the edge
local medal = UIKit.Frame(banner, { Name = "Medal", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 44, 0.5, 0), Size = UDim2.fromOffset(84, 84), ZIndex = 3 })
UIKit.Corner(medal, 42)
UIKit.StrokeOn(medal, 4)
local medalGrad = UIKit.Gradient(medal, Color3.new(1, 1, 1), Color3.new(0.7, 0.7, 0.7))
local vp = Instance.new("ViewportFrame")
vp.BackgroundTransparency = 1
vp.Size = UDim2.fromScale(1, 1)
vp.Ambient = Color3.fromRGB(170, 170, 170)
vp.LightColor = Color3.new(1, 1, 1)
vp.LightDirection = Vector3.new(-0.4, -1, -0.8)
vp.ZIndex = 4
vp.Parent = medal
local cam = Instance.new("Camera")
cam.FieldOfView = 28
cam.Parent = vp
vp.CurrentCamera = cam
local head = UIKit.Label(banner, "", { Name = "Head", Position = UDim2.fromOffset(96, 8), Size = UDim2.new(1, -108, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
local title = UIKit.Label(banner, "", { Name = "Title", Position = UDim2.fromOffset(96, 28), Size = UDim2.new(1, -108, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
local perk = UIKit.Label(banner, "", { Name = "Perk", Position = UDim2.fromOffset(96, 60), Size = UDim2.new(1, -108, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(150, 255, 160), ZIndex = 3 })

local spinning: BasePart? = nil
local spinAngle = 0
RunService.RenderStepped:Connect(function(dt)
	local fig = spinning
	if fig and banner.Visible then
		spinAngle += dt * 1.6
		fig.CFrame = CFrame.Angles(0, spinAngle, 0) * (fig:GetAttribute("Rest") :: CFrame)
	end
end)

local function showFigure(t: TrophyConfig.Trophy)
	vp:ClearAllChildren()
	cam = Instance.new("Camera")
	cam.FieldOfView = 28
	cam.Parent = vp
	vp.CurrentCamera = cam
	local src = figures:FindFirstChild(t.Figure) :: BasePart?
	spinning = nil
	if not src then
		return
	end
	local fig = src:Clone()
	local tier = TrophyConfig.Tiers[t.Tier]
	fig.Color = tier.Color
	fig.Material = Enum.Material.Metal
	-- centre it on the origin (the source CFrame is relative to its plinth)
	fig.CFrame = src.CFrame - src.Position
	fig:SetAttribute("Rest", fig.CFrame)
	fig.Parent = vp
	spinning = fig
	spinAngle = 0
	local size = math.max(fig.Size.X, fig.Size.Y, fig.Size.Z)
	cam.CFrame = CFrame.lookAt(Vector3.new(0, size * 0.25, -size * 2.6), Vector3.zero)
end

local queue: { string } = {}
local busy = false

local function play(id: string)
	local t = TrophyConfig.ById[id]
	if not t then
		return
	end
	local tier = TrophyConfig.Tiers[t.Tier]
	head.Text = string.format("<font color=\"#%s\">%s TROPHY</font> EARNED!", tier.Color:ToHex(), string.upper(tier.Name))
	title.Text = t.Name
	perk.Text = TrophyConfig.PerkText(t) .. " forever"
	stroke.Color = tier.Dark
	medalGrad.Color = ColorSequence.new(tier.Color:Lerp(Color3.new(1, 1, 1), 0.35), tier.Dark)
	grad.Color = ColorSequence.new(Color3.fromRGB(46, 58, 92):Lerp(tier.Dark, 0.25), Color3.fromRGB(22, 28, 52))
	showFigure(t)
	banner.Position = AWAY
	banner.Visible = true
	UIKit.Play("Rare", 0.55)
	TweenService:Create(banner, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = HOME }):Play()
	UIKit.Pop(medal, 0.4, 0.5)
	task.delay(0.35, function()
		shine.Position = UDim2.new(-0.2, 0, -0.5, 0)
		TweenService:Create(shine, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Position = UDim2.new(1.1, 0, -0.5, 0) }):Play()
	end)
	task.wait(4.6)
	local out = TweenService:Create(banner, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = AWAY })
	out:Play()
	out.Completed:Wait()
	banner.Visible = false
	spinning = nil
end

local function pump()
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		while #queue > 0 do
			local id = table.remove(queue, 1) :: string
			local ok, err = pcall(play, id)
			if not ok then
				warn("[TrophyClient] " .. tostring(err))
				banner.Visible = false
			end
			task.wait(0.25)
		end
		busy = false
	end)
end

earnedEvent.OnClientEvent:Connect(function(id: any)
	if type(id) == "string" and #queue < 20 then
		table.insert(queue, id)
		pump()
	end
end)
