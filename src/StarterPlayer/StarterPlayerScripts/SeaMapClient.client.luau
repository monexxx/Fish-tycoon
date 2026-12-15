--!strict
-- Sea Map voyage chart. The server validates Travel requests.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig")) :: any
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic")) :: any
local Client = ReplicatedStorage:WaitForChild("Client")
local UIKit = require(Client:WaitForChild("UIKit")) :: any
local ClientState = require(Client:WaitForChild("ClientState")) :: any
local effectEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Effect") :: RemoteEvent

local C = UIKit.Colors

local screen = Instance.new("ScreenGui")
screen.Name = "SeaMapUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 5
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local rgb = Color3.fromRGB
local ink = rgb(12, 42, 69)
local foam = rgb(180, 246, 245)
local gold = rgb(255, 219, 118)
local white = Color3.new(1, 1, 1)
local center = Vector2.new(0.5, 0.5)
local offset = UDim2.fromOffset

-- Fit the entire panel, including UIKit's shadow and pop animation.
local mount = Instance.new("Frame")
mount.BackgroundTransparency = 1
mount.AnchorPoint = center
mount.Position = UDim2.fromScale(0.5, 0.5)
mount.Parent = screen
local fit = Instance.new("UIScale", mount)
local panel = UIKit.Panel(mount, "Sea Map", Vector2.new(800, 550), C.Panel)
local shadow = mount:FindFirstChild("Sea MapShadow") :: Frame?
local tip = "Tap an island to sail  •  Buy charts on your plot to clear clouds"
local hint = UIKit.Label(panel.Body, tip, {
	Position = UDim2.new(0, 0, 1, -30),
	Size = UDim2.new(1, 0, 0, 28),
	Font = UIKit.BodyFont,
	ZIndex = 12,
})

local function shape(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3, layer: number, radius: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = center
	f.Position = offset(x, y)
	f.Size = offset(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = layer
	if radius > 0 then
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, radius)
	end
	f.Parent = parent
	return f
end

local function caption(parent: Instance, value: string, x: number, y: number, w: number, h: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = center
	label.Position = offset(x, y)
	label.Size = offset(w, h)
	label.BackgroundTransparency = 1
	label.Text = value
	label.TextColor3 = color
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.ZIndex = 8
	label.Parent = parent
	return label
end

local sea = shape(panel.Body, "Chart", 0, 0, 1, 1, white, 11, 14)
sea.AnchorPoint = Vector2.zero
sea.Size = UDim2.new(1, 0, 1, -36)
UIKit.Gradient(sea, rgb(41, 183, 197), rgb(17, 81, 137))
UIKit.StrokeOn(sea, 2)
for i = 1, 9 do
	local meridian = shape(sea, "Longitude", 0, 0, 1, 1, foam, 1, 0)
	meridian.Position = UDim2.fromScale(i / 10, 0.5)
	meridian.Size = UDim2.new(0, 1, 1, -16)
	meridian.BackgroundTransparency = 0.87
end
for i = 1, 7 do
	local line = shape(sea, "Latitude", 0, 0, 1, 1, foam, 1, 0)
	line.Position = UDim2.fromScale(0.5, i / 8)
	line.Size = UDim2.new(1, -16, 0, 1)
	line.BackgroundTransparency = 0.87
end
for i = 1, 25 do
	local wave = caption(sea, "≈", 0, 0, 24, 21, foam)
	wave.Position = UDim2.fromScale(0.05 + (i * 37 % 91) / 100, 0.06 + (i * 23 % 89) / 100)
	wave.TextTransparency = 0.52
	wave.ZIndex = 1
end
local compass = shape(sea, "Compass", 30, 36, 39, 39, ink, 2, 20)
compass.BackgroundTransparency = 0.46
local needle=shape(compass,"Needle",19,20,6,25,gold,4,3)
needle.Rotation=24
caption(compass, "N", 19, -7, 14, 14, white)

local isOpen = false

local function close()
	if isOpen then
		isOpen = false
		UIKit.HidePanel(panel)
	end
end
panel.Close.Activated:Connect(close)

local function travel(waterId: string)
	local ok, msg = ClientState.Request("Travel", waterId)
	if ok then
		close()
	elseif msg then
		hint.Text = msg
		hint.TextColor3 = Color3.fromRGB(255, 190, 170)
	end
end

-- Build each destination once. Its fog and fare change independently of layout.
local islands: {TextButton} = {}
local routes: {{Frame}} = {}
local updates: {({[string]: boolean}, number) -> ()} = {}
for i, water in GameConfig.Waters do
	local home = i == 1
	local id = if home then "Home" else water.Id
	local button = Instance.new("TextButton")
	button.Name = id
	button.AnchorPoint = center
	button.BackgroundTransparency = 1
	button.Text = ""
	button.Size = offset(154, 122)
	button.ZIndex = 5
	button.Parent = sea
	islands[i] = button

	local land = shape(button, "Island", 77, 41, 104, 49, foam, 2, 25)
	land.BackgroundTransparency = 0.48
	shape(land, "Shore", 52, 24, 92, 40, gold, 2, 20)
	shape(land, "Cove", 52, 20, 79, 33, water.WaterColor:Lerp(foam, 0.33), 3, 17)
	shape(land, "Bank", 28, 17, 26, 19, rgb(110, 211, 109), 4, 10)
	shape(land, "Bank", 77, 22, 21, 14, rgb(151, 224, 116), 4, 8)
	caption(land, if home then "🏠" elseif water.Id=="Reef" then "🐠" else water.Emoji, 52, 8, 52, 48, white)

	local fog = shape(button, "Fog", 77, 41, 106, 42, rgb(149, 183, 206), 3, 21)
	local mist = rgb(221, 235, 244)
	shape(fog, "Cloud", 26, 14, 43, 40, mist, 2, 21)
	shape(fog, "Cloud", 53, 6, 51, 51, mist, 2, 26)
	shape(fog, "Cloud", 80, 14, 42, 42, mist, 2, 21)
	shape(fog, "Cloud", 53, 24, 91, 24, mist, 2, 12)
	caption(fog, "🔒", 53, 12, 31, 31, ink)

	local sign = shape(button, "Sign", 77, 91, 152, 52, ink, 4, 13)
	local rim = Instance.new("UIStroke", sign)
	rim.Thickness = 2
	caption(sign, if home then "Home" else water.Name, 76, 15, 140, 22, white)
	local fare = caption(sign, "", 76, 38, 142, 19, gold)
	local price = FishLogic.Money(water.Price)
	local required = water.Rebirths or 0
	local last = ""
	updates[i] = function(owned, rebirths)
		local open = home or GameConfig.WaterOpen(water, owned)
		local status = if open then "SAIL" elseif required > rebirths then price .. " · Rebirth " .. required else price
		if last == status then return end
		last = status
		fog.Visible = not open
		land.Visible = open
		button.Interactable = open
		button.Selectable = open
		sign.BackgroundColor3 = if open then rgb(13, 99, 91) else ink
		rim.Color = if open then gold else rgb(119, 177, 202)
		fare.Text = status
		fare.TextColor3 = if open then rgb(167, 255, 202) else gold
		if i > 1 then
			for _, dot in routes[i] do
				dot.BackgroundColor3 = if open then gold else foam
			end
		end
	end
	button.Activated:Connect(function()
		if isOpen and button.Interactable then travel(id) end
	end)
	if i > 1 then
		local dots: {Frame} = {}
		for j = 1, 17 do
			dots[j] = shape(sea, "Wake", 0, 0, 6, 6, foam, 3, 3)
		end
		routes[i] = dots
	end
end

local columns = 0
local function resize()
	local view = screen.AbsoluteSize
	if view.X <= 0 or view.Y <= 0 then return end
	local cols = if view.X < view.Y then 3 else 4
	local rows = math.ceil(#islands / cols)
	local width, height = cols * 190 + 20, rows * 156
	local size = offset(width + 32, height + 84)
	fit.Scale = math.min(1.2, view.X / (width + 88), view.Y / (height + 162))
	if columns == cols then return end
	columns = cols
	mount.Size = size
	panel.Root.Size = size
	panel.Root.Position = UDim2.fromScale(0.5, 0.5)
	if shadow then
		shadow.Size = size
		shadow.Position = UDim2.new(0.5, 5, 0.5, 10)
	end
	local previous = Vector2.zero
	for i, button in islands do
		local row = math.floor((i - 1) / cols)
		local reverse = row % 2 == 1
		local col = (i - 1) % cols
		if reverse then col = cols - 1 - col end
		local point = Vector2.new(105 + col * 190, 58 + row * 156 + (if i % 2 == 0 then 10 else -10))
		button.Position = offset(point.X, point.Y + 20)
		if i > 1 then
			-- A quadratic arc swings outside the signs at each turn.
			local turn = (i - 1) % cols == 0
			local bend = if turn then Vector2.new(if reverse then 184 else -184, 0)
				else Vector2.new(0, if i % 2 == 0 then -54 else 42)
			for j, dot in routes[i] do
				local t = j / 18
				local p = previous:Lerp(point, t) + bend * (2 * t * (1 - t))
				dot.Position = offset(p.X, p.Y)
			end
		end
		previous = point
	end
end
screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

local function refresh()
	local data = ClientState.Data
	local owned = if data and data.waters then data.waters else {}
	local rebirths = if data and data.rebirths then data.rebirths else 0
	for _, update in updates do
		update(owned, rebirths)
	end
end

effectEvent.OnClientEvent:Connect(function(kind: string, arg: any)
	if kind == "OpenPanel" and arg == "SeaMap" then
		if isOpen then
			return
		end
		isOpen = true
		hint.Text = tip
		hint.TextColor3 = white
		refresh()
		UIKit.ShowPanel(panel)
	end
end)

ClientState.Changed:Connect(function()
	if isOpen then
		refresh()
	end
end)

UserInputService.InputBegan:Connect(function(input, _processed)
	if input.KeyCode == Enum.KeyCode.Escape then
		close()
	end
end)

