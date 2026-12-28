--!strict
-- UIKit: cartoon UI building blocks (thick strokes, rounded corners, gem gradients,
-- press/release juice, sounds) following the playbook's UI rules.

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishModels = require(ReplicatedStorage:WaitForChild("FishModels"))

local UIKit = {}

UIKit.Font = Enum.Font.FredokaOne
UIKit.BodyFont = Enum.Font.GothamBold

UIKit.Colors = {
	Green = { Color3.fromRGB(120, 235, 100), Color3.fromRGB(45, 175, 60) },
	Blue = { Color3.fromRGB(100, 200, 255), Color3.fromRGB(40, 120, 230) },
	Yellow = { Color3.fromRGB(255, 225, 90), Color3.fromRGB(245, 160, 30) },
	Red = { Color3.fromRGB(255, 120, 110), Color3.fromRGB(215, 50, 60) },
	Purple = { Color3.fromRGB(200, 140, 255), Color3.fromRGB(130, 70, 220) },
	Grey = { Color3.fromRGB(190, 195, 205), Color3.fromRGB(120, 125, 140) },
	Panel = { Color3.fromRGB(110, 205, 255), Color3.fromRGB(55, 140, 235) },
	Cream = { Color3.fromRGB(255, 252, 240), Color3.fromRGB(235, 225, 205) },
}
UIKit.Stroke = Color3.fromRGB(25, 35, 70)

---------------------------------------------------------------------
-- Basics
---------------------------------------------------------------------
function UIKit.Corner(parent: Instance, radius: number?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
	return c
end

function UIKit.StrokeOn(parent: Instance, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 3
	s.Color = color or UIKit.Stroke
	s.ApplyStrokeMode = if parent:IsA("TextLabel") or parent:IsA("TextBox") then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UIKit.Gradient(parent: Instance, top: Color3, bottom: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = parent
	return g
end

function UIKit.Padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.Parent = parent
end

function UIKit.Frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

-- Outlined text (white with a dark contour by default).
function UIKit.Label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = UIKit.Font
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.RichText = true
	l.Text = text
	l.Size = UDim2.fromScale(1, 1)
	local stroke = true
	if props then
		for k, v in props do
			if k == "NoStroke" then
				stroke = not v
			else
				(l :: any)[k] = v
			end
		end
	end
	if stroke then
		UIKit.StrokeOn(l, 2.5)
	end
	l.Parent = parent
	return l
end

---------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------
local soundCache: { [string]: Sound } = {}
function UIKit.Play(name: string, volume: number?, pitch: number?)
	local id = (GameConfig.Sounds :: any)[name]
	if not id then
		return
	end
	local base = soundCache[name]
	if not base then
		base = Instance.new("Sound")
		base.SoundId = id
		base.Name = name
		base.Parent = SoundService
		soundCache[name] = base
	end
	local s = base:Clone()
	s.Volume = volume or 0.5
	s.PlaybackSpeed = (pitch or 1) * (0.95 + math.random() * 0.1)
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(8, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

---------------------------------------------------------------------
-- Juice
---------------------------------------------------------------------
function UIKit.ScaleOf(gui: GuiObject): UIScale
	local s = gui:FindFirstChild("JuiceScale") :: UIScale?
	if not s then
		local newScale = Instance.new("UIScale")
		newScale.Name = "JuiceScale"
		newScale.Parent = gui
		s = newScale
	end
	return s :: UIScale
end

function UIKit.Pop(gui: GuiObject, from: number?, time: number?)
	local s = UIKit.ScaleOf(gui)
	s.Scale = from or 0.6
	TweenService:Create(s, TweenInfo.new(time or 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Hover 1.06, press 0.9, Back-out release, click sound.
function UIKit.Juice(button: GuiButton)
	local s = UIKit.ScaleOf(button)
	local hovering = false
	button.MouseEnter:Connect(function()
		hovering = true
		TweenService:Create(s, TweenInfo.new(0.12), { Scale = 1.06 }):Play()
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		TweenService:Create(s, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(s, TweenInfo.new(0.07), { Scale = 0.9 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(s, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if hovering then 1.06 else 1 }):Play()
	end)
	button.Activated:Connect(function()
		UIKit.Play("Click", 0.4)
	end)
end

-- Gem-style button: two-stop gradient, thick dark stroke, rounded corners, outlined text.
function UIKit.Button(parent: Instance, text: string, color: { Color3 }, props: { [string]: any }?): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Text = ""
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(160, 56)
	if props then
		for k, v in props do
			(b :: any)[k] = v
		end
	end
	UIKit.Corner(b, 12)
	UIKit.StrokeOn(b, 3)
	UIKit.Gradient(b, color[1], color[2])
	-- glossy top highlight
	local shine = UIKit.Frame(b, { Name = "Shine", BackgroundTransparency = 0.75, Size = UDim2.new(1, -10, 0.38, 0), Position = UDim2.new(0, 5, 0, 4) })
	UIKit.Corner(shine, 8)
	local label = UIKit.Label(b, text, { Name = "Text", Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5), ZIndex = 2 })
	b.Parent = parent
	UIKit.Juice(b)
	return b, label
end

function UIKit.SetButtonColor(b: GuiObject, color: { Color3 })
	local g = b:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(color[1], color[2])
	end
end

---------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------
export type Panel = {
	Root: Frame,
	Body: Frame,
	Title: TextLabel,
	Close: TextButton,
}

-- A centred window with a title tab and a red X. Starts hidden.
function UIKit.Panel(parent: Instance, title: string, size: Vector2, color: { Color3 }?): Panel
	local c = color or UIKit.Colors.Panel
	local root = UIKit.Frame(parent, {
		Name = title .. "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(size.X, size.Y),
		Visible = false,
		ZIndex = 10,
	})
	UIKit.Corner(root, 16)
	UIKit.StrokeOn(root, 3)
	UIKit.Gradient(root, c[1], c[2])
	-- soft drop shadow: an offset dark frame behind the panel, follows visibility and scale
	local shadow = UIKit.Frame(parent, {
		Name = title .. "Shadow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 5, 0.53, 10),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = Color3.fromRGB(10, 15, 35),
		BackgroundTransparency = 0.55,
		Visible = false,
		ZIndex = 9,
	})
	UIKit.Corner(shadow, 16)
	local shScale = Instance.new("UIScale")
	shScale.Parent = shadow
	local rootScale = UIKit.ScaleOf(root)
	rootScale:GetPropertyChangedSignal("Scale"):Connect(function()
		shScale.Scale = rootScale.Scale
	end)
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		shadow.Visible = root.Visible
	end)
	local titleBar = UIKit.Frame(root, { Name = "TitleBar", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(math.min(size.X * 0.6, 300), 50), ZIndex = 12 })
	UIKit.Corner(titleBar, 14)
	UIKit.StrokeOn(titleBar, 4)
	UIKit.Gradient(titleBar, UIKit.Colors.Yellow[1], UIKit.Colors.Yellow[2])
	local titleLabel = UIKit.Label(titleBar, title, { Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), ZIndex = 13 })
	local close = UIKit.Button(root, "X", UIKit.Colors.Red, { Name = "Close", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(48, 48), ZIndex = 14 })
	for _, d in close:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 15
		end
	end
	local body = UIKit.Frame(root, { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 34), Size = UDim2.new(1, -32, 1, -48), ZIndex = 11 })
	return { Root = root, Body = body, Title = titleLabel, Close = close }
end

-- Each show/hide bumps a per-panel token, so a hide tween that finishes (or is
-- cancelled) after a quick reopen can't switch the reopened panel off.
local panelToken: { [Frame]: number } = setmetatable({}, { __mode = "k" }) :: any

function UIKit.ShowPanel(p: Panel)
	panelToken[p.Root] = (panelToken[p.Root] or 0) + 1
	p.Root.Visible = true
	local s = UIKit.ScaleOf(p.Root)
	s.Scale = 0.82
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function UIKit.HidePanel(p: Panel)
	local token = (panelToken[p.Root] or 0) + 1
	panelToken[p.Root] = token
	local s = UIKit.ScaleOf(p.Root)
	local t = TweenService:Create(s, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.85 })
	t:Play()
	t.Completed:Once(function()
		if panelToken[p.Root] == token then
			p.Root.Visible = false
		end
	end)
end

-- Scrolling grid/list container that sizes its canvas automatically.
function UIKit.Scroller(parent: Instance, props: { [string]: any }): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 8
	s.ScrollBarImageColor3 = UIKit.Stroke
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	for k, v in props do
		(s :: any)[k] = v
	end
	s.Parent = parent
	return s
end

-- Removes everything but layout objects from a container.
function UIKit.Clear(container: Instance)
	for _, c in container:GetChildren() do
		if not c:IsA("UIGridStyleLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

---------------------------------------------------------------------
-- Fish pictures (ViewportFrame with the real fish model)
---------------------------------------------------------------------
function UIKit.FishView(parent: Instance, def: any, silhouette: boolean?, props: { [string]: any }?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(200, 200, 200)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	if props then
		for k, v in props do
			(vp :: any)[k] = v
		end
	end
	if silhouette then
		vp.ImageColor3 = Color3.fromRGB(10, 15, 35)
		vp.ImageTransparency = 0.15
	end
	local model = FishModels.Build(def, 3)
	model.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	FishModels.FrameCamera(cam, model)
	vp.Parent = parent
	return vp
end

-- Responsive scale for a ScreenGui (phones get smaller UI, big screens a bit bigger).
function UIKit.AutoScale(screen: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Parent = screen
	local function update()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.62, 1.15)
	end
	update()
	local function hook()
		local cam = Workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
	end
	hook()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		hook()
		update()
	end)
end

return UIKit
