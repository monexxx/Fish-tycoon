--!strict
-- GameUI: HUD (money, luck, backpack, next goal), the side menu tiles and every panel
-- (Backpack, Index, Shop, Style, Codes, Rebirth; the Aquarium panel opens from your tank),
-- toasts, popups and the flag status. Rods and boats are bought with buttons on your plot.
-- All actions go through ClientState.Request; the server checks everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local RodModels = require(ReplicatedStorage:WaitForChild("RodModels"))
local BobberModels = require(ReplicatedStorage:WaitForChild("BobberModels"))
local Client = ReplicatedStorage:WaitForChild("Client")
local UIKit = require(Client:WaitForChild("UIKit"))
local ClientState = require(Client:WaitForChild("ClientState"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local toastEvent = Remotes:WaitForChild("Toast") :: RemoteEvent
local rewardEvent = Remotes:WaitForChild("Reward") :: RemoteEvent
local effectEvent = Remotes:WaitForChild("Effect") :: RemoteEvent
local announceEvent = Remotes:WaitForChild("Announce") :: RemoteEvent

local player = Players.LocalPlayer
local C = UIKit.Colors

local screen = Instance.new("ScreenGui")
screen.Name = "GameUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = player:WaitForChild("PlayerGui")
UIKit.AutoScale(screen)

-- Image icon from GameConfig.Icons (Daniel's icon packs)
local function iconImage(parent: Instance, key: string, props: { [string]: any }): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "Icon"
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.Image = (GameConfig.Icons :: any)[key] or ""
	for k, v in props do
		(img :: any)[k] = v
	end
	img.Parent = parent
	return img
end

local function data(): { [string]: any }?
	return ClientState.Data
end

---------------------------------------------------------------------
-- Toasts (top centre) and reward popups
---------------------------------------------------------------------
local toastHolder = UIKit.Frame(screen, { Name = "Toasts", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 186), Size = UDim2.fromOffset(520, 200), BackgroundTransparency = 1, ZIndex = 40 })
local toastLayout = Instance.new("UIListLayout")
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Parent = toastHolder

local toastCount = 0
local names: {[string]: string} = {
	ClearDebris="Clear Debris", Kit_Deck="Deck", Kit_Stairs="Stairs", Kit_Pier="Pier",
	SellStand="Conveyor", Kit_Counter="Packing Station", BeltMotor="Belt Motor",
	BeltIce="Belt Ice", BeltAuto="Auto Feed",
}
local function conveyorText(message: string): string
	local result = message:gsub("[Ss]ell%s*[Ss]tand", "Conveyor"):gsub("%f[%a][Ss]tand%f[%A]", "Conveyor")
	if result:lower():find("customer", 1, true) then
		return if result:lower():find("bought") then "Conveyor sale!" else "Conveyor"
	end
	return result
end
local function offerName(def: any): string
	return names[def.Id] or conveyorText(def.Name)
end
local route = {"ClearDebris","Kit_Deck","Kit_Stairs","Kit_Pier","SellStand","CrewHire","CrewCrate"}
local firstLoad = false
local function nextOffer(d: any): string?
	for _,id in route do
		if not d.buttons[id] then return id end
	end
	return d.nextButton
end
local function toast(text: string, kind: string?)
	toastCount += 1
	local color = if kind == "error" then Color3.fromRGB(255, 110, 100) elseif kind == "success" then Color3.fromRGB(120, 240, 110) else Color3.fromRGB(255, 255, 255)
	local label = UIKit.Label(toastHolder, conveyorText(text), { Size = UDim2.fromOffset(520, 34), TextColor3 = color, LayoutOrder = toastCount, ZIndex = 41 })
	UIKit.Pop(label, 0.6, 0.3)
	if kind == "error" then
		UIKit.Play("Click", 0.3, 0.6)
	end
	-- keep at most 4
	local labels = {}
	for _, c in toastHolder:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(labels, c)
		end
	end
	table.sort(labels, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #labels - 4 do
		labels[i]:Destroy()
	end
	task.delay(2.8, function()
		if label.Parent then
			TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			end
			task.wait(0.32)
			label:Destroy()
		end
	end)
end
toastEvent.OnClientEvent:Connect(toast)

local function request(action: string, args: any?): boolean
	local ok, msg = ClientState.Request(action, args)
	if msg then
		toast(msg, if ok then "success" else "error")
	end
	return ok
end

---------------------------------------------------------------------
-- Left column: money, luck, menu tiles
---------------------------------------------------------------------
local left = UIKit.Frame(screen, { Name = "Left", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 10), Size = UDim2.fromOffset(196, 470), BackgroundTransparency = 1 })

local moneyPill = UIKit.Frame(left, { Name = "Money", Size = UDim2.fromOffset(196, 54), BackgroundColor3 = Color3.new(1, 1, 1) })
UIKit.Corner(moneyPill, 14)
UIKit.StrokeOn(moneyPill, 4)
UIKit.Gradient(moneyPill, Color3.fromRGB(130, 235, 110), Color3.fromRGB(40, 165, 60))
iconImage(moneyPill, "Cash", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -6, 0.5, 0), Size = UDim2.fromOffset(62, 62), ZIndex = 2 })
local moneyLabel = UIKit.Label(moneyPill, "$0", { Size = UDim2.new(1, -64, 1, -10), Position = UDim2.fromOffset(56, 5) })

local statPill = UIKit.Frame(left,{Name="Stats",Position=UDim2.fromOffset(0,62),Size=UDim2.fromOffset(196,36),BackgroundTransparency=1})
local function multiplier(name:string,icon:string,x:number,top:Color3,base:Color3,accent:Color3)
	local badge=UIKit.Frame(statPill,{Name=name,Position=UDim2.fromOffset(x,0),Size=UDim2.fromOffset(95,36),BackgroundColor3=Color3.new(1,1,1)})
	UIKit.Corner(badge,12)
	UIKit.StrokeOn(badge,3)
	UIKit.Gradient(badge,top,base)
	iconImage(badge,icon,{Position=UDim2.fromOffset(2,3),Size=UDim2.fromOffset(30,30),ZIndex=2})
	UIKit.Label(badge,name,{Position=UDim2.fromOffset(32,2),Size=UDim2.fromOffset(57,11),TextColor3=accent,Font=UIKit.BodyFont})
	return UIKit.Label(badge,"1×",{Position=UDim2.fromOffset(31,13),Size=UDim2.fromOffset(59,21)})
end
local luckValue=multiplier("LUCK","Clover",0,Color3.fromHex("19696D"),Color3.fromHex("10344E"),Color3.fromHex("9AFFCE"))
local cashValue=multiplier("CASH","Coins",101,Color3.fromHex("885621"),Color3.fromHex("472B43"),Color3.fromHex("FFE693"))

local tiles = UIKit.Frame(left, { Name = "Tiles", Position = UDim2.fromOffset(0, 107), Size = UDim2.fromOffset(196, 370), BackgroundTransparency = 1 })
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(92, 86)
grid.CellPadding = UDim2.fromOffset(10, 6)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = tiles

local panels: { [string]: UIKit.Panel } = {}
local openName: string? = nil
local refreshers: { [string]: () -> () } = {}
local onPanelState: () -> () = function() end
local badges: { [string]: TextLabel } = {}

local function closePanels()
	for _, p in panels do
		if p.Root.Visible then
			UIKit.HidePanel(p)
		end
	end
	openName = nil
	screen:SetAttribute("PanelOpen",false)
	onPanelState()
end

local function openPanel(name: string)
	local p = panels[name]
	if not p then
		return
	end
	if openName == name and p.Root.Visible then
		closePanels()
		return
	end
	closePanels()
	openName = name
	screen:SetAttribute("PanelOpen",true)
	onPanelState()
	if refreshers[name] then
		refreshers[name]()
	end
	UIKit.ShowPanel(p)
end
ClientState.OpenPanelRequested:Connect(openPanel)

local tileActions: { [string]: () -> () } = {}
local function tile(order: number, name: string, iconKey: string, color: { Color3 }, emoji: string?)
	local holder = UIKit.Frame(tiles, { Name = name, BackgroundTransparency = 1, LayoutOrder = order })
	local b = UIKit.Button(holder, "", color, { Size = UDim2.fromOffset(92, 64) })
	if emoji then
		UIKit.Label(b, emoji, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -20, 1, -10), ZIndex = 3 })
	else
		iconImage(b, iconKey, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -14, 1, 4), ZIndex = 3 })
	end
	UIKit.Label(holder, name, { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 64) })
	local badge = UIKit.Label(b, "!", { Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(26, 26), TextColor3 = Color3.fromRGB(255, 230, 60), ZIndex = 5, Visible = false })
	badges[name] = badge
	b.Activated:Connect(function()
		if tileActions[name] then
			tileActions[name]()
		else
			openPanel(name)
		end
	end)
end

tile(1, "Backpack", "Backpack", C.Yellow)
tile(2, "Index", "Index", C.Purple)
tile(3, "Shop", "Shop", C.Red)

tile(4, "Codes", "Codes", C.Grey)
tile(5, "Rebirth", "Rebirth", C.Purple)

-- money count-up
local shownMoney = 0
local moneyValue = Instance.new("NumberValue")
moneyValue.Changed:Connect(function(v)
	moneyLabel.Text = FishLogic.Money(math.floor(v))
end)
local function setMoney(m: number)
	if m == shownMoney then
		return
	end
	shownMoney = m
	TweenService:Create(moneyValue, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = m }):Play()
end

---------------------------------------------------------------------
-- Top: next goal hint. Bottom: backpack bar.
---------------------------------------------------------------------
local goal = UIKit.Label(screen, "", { Name = "Goal", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.new(1, -24, 0, 32), TextScaled = true, RichText = true })
local goalLimit = Instance.new("UISizeConstraint")
goalLimit.MaxSize = Vector2.new(520,32)
goalLimit.Parent = goal
local goalType = Instance.new("UITextSizeConstraint")
goalType.MaxTextSize = 21
goalType.Parent = goal
local rgb=Color3.fromRGB
local bagBar=UIKit.Frame(screen,{Name="Bag",AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-84),Size=UDim2.fromOffset(262,84),BackgroundColor3=rgb(8,46,72)})
UIKit.Corner(bagBar,28)
UIKit.StrokeOn(bagBar,4)
local fishIcon=Instance.new("ImageLabel")
fishIcon.Name="Bluegill"
fishIcon.Image="rbxassetid://136042077868437"
fishIcon.BackgroundTransparency=1
fishIcon.ScaleType=Enum.ScaleType.Fit
fishIcon.Size=UDim2.fromOffset(62,62)
fishIcon.Position=UDim2.fromOffset(46,-6)
fishIcon.Parent=bagBar
local bagLabel=UIKit.Label(bagBar,"",{Position=UDim2.fromOffset(104,8),Size=UDim2.fromOffset(94,35)})
local bubbles={}
local function refreshTrail(count:number,size:number,queued:number,hasBelt:boolean,status:string)
	local extra=if hasBelt then "Queue "..tostring(queued) elseif count>=size then "FULL" else ""
	if hasBelt and status ~= "" then
		extra = status .. "\n" .. extra
	end
	bagLabel.TextColor3=if count>=size then rgb(255,172,111) else Color3.new(1,1,1)

	bagLabel.Text=string.format("%d / %d",count,size)
	local shift=if extra=="" then 0 else -42
	fishIcon.Position=UDim2.fromOffset(46+shift,-6)
	bagLabel.Position=UDim2.fromOffset(104+shift,8)
	local note=bagBar:FindFirstChild("Status") or UIKit.Label(bagBar,"",{Name="Status",Position=UDim2.fromOffset(160,6),Size=UDim2.fromOffset(92,38),TextScaled=true})
	note.Text=extra
	note.TextColor3=if count>=size then rgb(255,156,109) else rgb(135,232,255)
	local pitch=240/math.max(1,size)
	local width=math.min(16,pitch*.68)
	for i=1,math.max(#bubbles,size) do
		local item=bubbles[i]
		if not item then
			local dot=UIKit.Frame(bagBar,{Name="Bubble"..i,AnchorPoint=Vector2.new(.5,.5),BackgroundColor3=Color3.new(1,1,1)})
			UIKit.Corner(dot,12)
			local outline=Instance.new("UIStroke")
			outline.Color=rgb(84,188,211)
			outline.Thickness=if size>10 then 1 else 2
			outline.Parent=dot
			local fill=UIKit.Gradient(dot,rgb(107,255,241),rgb(0,138,205))
			item={dot=dot,fill=fill,outline=outline}
			bubbles[i]=item
		end
		item.dot.Visible=i<=size
		item.dot.Size=UDim2.fromOffset(width,width)
		item.dot.Position=UDim2.fromOffset(11+pitch*(i-.5),60)
		item.outline.Thickness=if size>10 then 1 else 2
		item.fill.Enabled=i<=count
		item.dot.BackgroundColor3=if i<=count then Color3.new(1,1,1) else rgb(18,62,88)
	end
end

local potionLabel = UIKit.Label(screen, "", { Name = "Potion", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -174), Size = UDim2.fromOffset(300, 26), TextColor3 = Color3.fromRGB(120, 255, 140), Visible = false })
local boostLabel = UIKit.Label(screen, "", { Name = "FlagBoost", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -164), Size = UDim2.fromOffset(320, 26), TextColor3 = Color3.fromRGB(255, 220, 70), Visible = false })

-- Capture the Flag status (top right, under the player list button)
local flagPill = UIKit.Frame(screen, { Name = "FlagStatus", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(280, 38), BackgroundColor3 = Color3.fromRGB(25, 35, 70), BackgroundTransparency = 0.3 })
UIKit.Corner(flagPill, 12)
UIKit.StrokeOn(flagPill, 3)
iconImage(flagPill, "Trophy", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), Size = UDim2.fromOffset(40, 40), ZIndex = 2 })
local flagLabel = UIKit.Label(flagPill, "🚩 Flag: at the arena", { Size = UDim2.new(1, -52, 1, -10), Position = UDim2.fromOffset(44, 5), TextXAlignment = Enum.TextXAlignment.Left })
local function refreshFlag()
	local f = workspace:FindFirstChild("FlagRuntime")
	if not f then
		flagPill.Visible = false
		return
	end
	flagPill.Visible = openName == nil -- hidden while a panel is open
	local state = f:GetAttribute("State")
	local who = f:GetAttribute("Carrier")
	if state == "carried" and who == player.DisplayName then
		flagLabel.Text = "🏃 Run to YOUR plot!"
		flagLabel.TextColor3 = Color3.fromRGB(120, 255, 120)
	elseif state == "carried" then
		flagLabel.Text = "🚩 " .. tostring(who) .. " has the flag!"
		flagLabel.TextColor3 = Color3.fromRGB(255, 120, 110)
	elseif state == "dropped" then
		flagLabel.Text = "🚩 Flag dropped! Grab it!"
		flagLabel.TextColor3 = Color3.fromRGB(255, 220, 70)
	elseif state == "away" then
		flagLabel.Text = "🚩 New flag coming..."
		flagLabel.TextColor3 = Color3.new(1, 1, 1)
	else
		flagLabel.Text = "🚩 Flag in the arena: +30% $"
		flagLabel.TextColor3 = Color3.new(1, 1, 1)
	end
end
onPanelState = refreshFlag
task.spawn(function()
	local f = workspace:WaitForChild("FlagRuntime", 30)
	if f then
		f.AttributeChanged:Connect(refreshFlag)
	end
	refreshFlag()
end)

---------------------------------------------------------------------
-- Helpers for panels
---------------------------------------------------------------------
local function makePanel(name: string, title: string, w: number, h: number, color: { Color3 }?): UIKit.Panel
	local p = UIKit.Panel(screen, title, Vector2.new(w, h), color)
	p.Close.Activated:Connect(closePanels)
	panels[name] = p
	return p
end

local function card(parent: Instance, props: { [string]: any }): Frame
	local f = UIKit.Frame(parent, props)
	UIKit.Corner(f, 12)
	UIKit.StrokeOn(f, 3)
	UIKit.Gradient(f, C.Cream[1], C.Cream[2])
	return f
end

local function darkText(parent: Instance, text: string, props: { [string]: any }): TextLabel
	props.NoStroke = true
	if props.TextColor3 == nil then
		props.TextColor3 = Color3.fromRGB(40, 50, 80)
	end
	return UIKit.Label(parent, text, props)
end

local function setZ(root: Instance, z: number)
	if root:IsA("GuiObject") then
		root.ZIndex = z
	end
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = z + (if d.ZIndex > 1 then 1 else 0)
		end
	end
end

local function smallButton(parent: Instance, text: string, color: { Color3 }, props: { [string]: any }, onClick: () -> ()): (TextButton, TextLabel)
	local b, l = UIKit.Button(parent, text, color, props)
	b.Activated:Connect(onClick)
	return b, l
end

local function fit(l: TextLabel, maxSize: number, minSize: number?)
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize
	c.MinTextSize = minSize or 8
	c.Parent = l
end

-- dark inset area that holds a panel's content
local function insetWell(parent: Instance, props: { [string]: any }): Frame
	props.BackgroundColor3 = Color3.fromRGB(20, 30, 65)
	props.BackgroundTransparency = 0.4
	local f = UIKit.Frame(parent, props)
	UIKit.Corner(f, 12)
	UIKit.StrokeOn(f, 2)
	return f
end

local function backpackSig(list: { any }): string
	local parts = {}
	for _, it in list do
		table.insert(parts, it.f .. ":" .. string.format("%.3f", it.w))
	end
	return table.concat(parts, ",")
end

---------------------------------------------------------------------
-- BACKPACK
---------------------------------------------------------------------
do
	local p = makePanel("Backpack", "⚓ Tackle Box", 764, 536, C.Blue)
	local navy = Color3.fromRGB(12, 45, 80)
	local cyan = Color3.fromRGB(96, 248, 255)
	local white = Color3.new(1, 1, 1)
	local function caption(parent: Instance, title: string, pos: UDim2, size: UDim2, color: Color3, max: number)
		local label = UIKit.Label(parent, title, { Position = pos, Size = size, TextColor3 = color, ZIndex = 15 })
		fit(label, max)
		return label
	end
	local info = caption(p.Body, "", UDim2.fromOffset(0, 0), UDim2.new(0.64, 0, 0, 38), cyan, 25)
	info.TextXAlignment = Enum.TextXAlignment.Left
	local search = Instance.new("TextBox")
	search.Name = "Search"
	search.Position = UDim2.new(0.65, 0, 0, 1)
	search.Size = UDim2.new(0.35, 0, 0, 36)
	search.Text = ""
	search.PlaceholderText = "Search fish or rarity"
	search.ClearTextOnFocus = false
	search.TextColor3 = navy
	search.PlaceholderColor3 = Color3.fromRGB(55, 96, 125)
	search.BackgroundColor3 = white
	search.Font = UIKit.BodyFont
	search.TextSize = 17
	search.ClipsDescendants = true
	search.ZIndex = 13
	search.Parent = p.Body
	UIKit.Corner(search, 12)
	UIKit.StrokeOn(search, 3, navy).ApplyStrokeMode = Enum.ApplyStrokeMode.Border

	local well = UIKit.Frame(p.Body, { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -150), BackgroundColor3 = white, ZIndex = 11 })
	UIKit.Corner(well, 16)
	UIKit.StrokeOn(well, 4, navy)
	local scroller = UIKit.Scroller(well, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 12 })
	local empty = darkText(well, "", { Position = UDim2.fromScale(0.05, 0.2), Size = UDim2.fromScale(0.9, 0.6), TextWrapped = true, ZIndex = 13 })
	fit(empty, 24)
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroller
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 5)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = scroller

	local scale = screen:FindFirstChildOfClass("UIScale")
	local shadow = screen:FindFirstChild("⚓ Tackle BoxShadow")
	local function resize()
		local room = screen.AbsoluteSize / (if scale then scale.Scale else 1)
		local width = math.min(764, room.X - 62)
		local height = math.min(536, room.Y - 86)
		p.Root.Size = UDim2.fromOffset(width, height)
		if shadow and shadow:IsA("Frame") then
			shadow.Size = p.Root.Size
		end
		local columns = math.clamp(math.floor((width - 56) / 100), 3, 7)
		grid.FillDirectionMaxCells = columns
		grid.CellSize = UDim2.fromOffset(math.floor((width - 64) / columns) - 8, if height < 460 then 96 else 106)
		search.TextSize = if width < 550 then 14 else 17
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	if scale then
		scale:GetPropertyChangedSignal("Scale"):Connect(resize)
	end
	resize()

	local detail = insetWell(p.Body, { Position = UDim2.new(0, 0, 1, -91), Size = UDim2.new(1, 0, 0, 65), ZIndex = 12 })
	local name = caption(detail, "", UDim2.fromOffset(10, 3), UDim2.new(0.66, -14, 0, 29), white, 23)
	local stats = caption(detail, "", UDim2.fromOffset(10, 33), UDim2.new(0.66, -14, 0, 25), cyan, 19)
	name.TextXAlignment = Enum.TextXAlignment.Left
	stats.TextXAlignment = Enum.TextXAlignment.Left
	caption(p.Body, "⚓  Load your catch at the dock end of the right-wing conveyor", UDim2.new(0, 0, 1, -22), UDim2.new(1, 0, 0, 22), white, 16)
	local selected = 0
	local lastSig = ""
	local strokes: { [number]: UIStroke } = {}
	local colors: { [number]: Color3 } = {}

	local function freeTank(d: { [string]: any }): string?
		for _, t in GameConfig.Tanks do
			if d.buttons[t.Button] and #d.tanks[t.Id] < t.Slots then
				return t.Id
			end
		end
		return nil
	end

	local busy = false
	local actionPos = UDim2.new(0.68, 0, 0, 10)
	local actionSize = UDim2.new(0.32, -10, 0, 45)
	local unavailable = caption(detail, "No free tank slots", actionPos, actionSize, white, 17)
	local display = smallButton(detail, "Display", C.Blue, { Position = actionPos, Size = actionSize }, function()
		local d = data()
		if busy or not d or not d.backpack[selected] then return end
		local tank = freeTank(d)
		local fi = FishLogic.Info(d.backpack[selected].f)
		if not tank or not fi then return end
		busy = true
		if request("Display", { tank = tank, index = selected }) then
			toast("🐠 " .. fi.Def.Name .. " is swimming in your aquarium!", "success")
		end
		busy = false
	end)
	setZ(display, 16)

	local function choose(index: number)
		local d = data()
		if not d then return end
		if strokes[selected] then
			strokes[selected].Color = colors[selected]
			strokes[selected].Thickness = 2
		end
		selected = index
		local it = d.backpack[index]
		detail.Visible = it ~= nil
		if not it then return end
		local fi = FishLogic.Info(it.f)
		if not fi then return end
		strokes[index].Color = navy
		strokes[index].Thickness = 4
		name.Text = fi.Def.Name .. "  •  " .. fi.Rarity.Name
		stats.Text = FishLogic.FormatWeight(it.w) .. "   •   " .. FishLogic.Money(math.floor(FishLogic.BaseValue(it.f, it.w) * d.mult))
		display.Visible = freeTank(d) ~= nil
		unavailable.Visible = not display.Visible
	end

	local function refresh()
		local d = data()
		if not d then return end
		local query = string.lower(search.Text)
		local sig = backpackSig(d.backpack) .. "|" .. tostring(d.mult) .. "|" .. tostring(d.backpackSize) .. "|" .. query
		if sig == lastSig then
			choose(selected)
			return
		end
		lastSig = sig
		UIKit.Clear(scroller)
		table.clear(strokes)
		table.clear(colors)
		local total, first, highest = 0, 0, -1
		for i, it in d.backpack do
			local value = FishLogic.BaseValue(it.f, it.w)
			total += value
			local fi = FishLogic.Info(it.f)
			if not fi or not string.find(string.lower(fi.Def.Name .. " " .. fi.Rarity.Name), query, 1, true) then continue end
			if fi.Tier > highest then
				first, highest = i, fi.Tier
			end
			local tint = fi.Rarity.Color
			local tileFrame = UIKit.Frame(scroller, { Name = fi.Def.Name, LayoutOrder = -fi.Tier * 1000 + i, BackgroundColor3 = white, ZIndex = 13 })
			UIKit.Corner(tileFrame, 13)
			local stroke = UIKit.StrokeOn(tileFrame, 2, tint)
			strokes[i], colors[i] = stroke, tint
			UIKit.Gradient(tileFrame, white, white:Lerp(tint, 0.32))
			local view = UIKit.Frame(tileFrame, { BackgroundTransparency = 1, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -26), ZIndex = 14 })
			UIKit.FishView(view, fi.Def, false, { ZIndex = 14 })
			-- A trail of foam along the rim of each compartment.
			for j, diameter in { 8, 5, 3 } do
				local bubble = UIKit.Frame(tileFrame, { Position = UDim2.fromOffset(5 + j * 3, 4 + (j - 1) * 9), Size = UDim2.fromOffset(diameter, diameter), BackgroundColor3 = white, ZIndex = 15 })
				UIKit.Corner(bubble, diameter)
				UIKit.StrokeOn(bubble, 1, Color3.fromRGB(91, 199, 230))
			end
			caption(tileFrame, FishLogic.Money(math.floor(value * d.mult)), UDim2.new(0, 3, 1, -26), UDim2.new(1, -6, 0, 23), white, 19)
			local pick = Instance.new("TextButton")
			pick.Name = "SelectFish"
			pick.BackgroundTransparency = 1
			pick.Text = ""
			pick.Size = UDim2.fromScale(1, 1)
			pick.ZIndex = 17
			pick.Parent = tileFrame
			pick.Activated:Connect(function() choose(i) end)
		end
		info.Text = string.format("🐟  %d / %d   •   %s", #d.backpack, d.backpackSize, FishLogic.Money(math.floor(total * d.mult)))
		empty.Visible = first == 0
		empty.Text = if #d.backpack == 0 then "🎣  Equip your rod and tap the water to catch a fish!" else "No matches. Try another fish or rarity."
		choose(if strokes[selected] then selected else first)
	end
	refreshers.Backpack = refresh
	search:GetPropertyChangedSignal("Text"):Connect(function()
		scroller.CanvasPosition = Vector2.zero
		refresh()
	end)
end

---------------------------------------------------------------------
-- AQUARIUM
---------------------------------------------------------------------
do
	local p = makePanel("Aquarium", "Aquarium", 640, 430, C.Panel)
	local info = UIKit.Label(p.Body, "", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 4), ZIndex = 12 })
	local scroller = UIKit.Scroller(p.Body, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36), ZIndex = 12 })
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroller
	local lastSig = ""

	refreshers.Aquarium = function()
		local d = data()
		if not d then
			return
		end
		local perSec = 0
		local sigParts = {}
		for _, t in GameConfig.Tanks do
			if d.buttons[t.Button] then
				for _, it in d.tanks[t.Id] do
					perSec += FishLogic.BaseValue(it.f, it.w) * GameConfig.AquariumIncome * d.mult / GameConfig.AquariumTick
				end
			end
			table.insert(sigParts, t.Id .. tostring(d.buttons[t.Button]) .. backpackSig(d.tanks[t.Id]))
		end
		info.Text = string.format("Displayed fish earn you %s / sec", FishLogic.Money(math.floor(perSec * 10) / 10))
		local sig = table.concat(sigParts, "|")
		if sig == lastSig then
			return
		end
		lastSig = sig
		UIKit.Clear(scroller)
		for order, t in GameConfig.Tanks do
			local owned = d.buttons[t.Button] == true
			local fishList = d.tanks[t.Id]
			local rows = if owned then math.max(1, math.ceil(t.Slots / 6)) else 0
			local section = card(scroller, { LayoutOrder = order, Size = UDim2.new(1, -12, 0, 40 + rows * 96), ZIndex = 13 })
			darkText(section, string.format("%s  (%d/%d)", t.Name, #fishList, t.Slots), { Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 6), ZIndex = 14 })
			if not owned then
				darkText(section, "🔒 Build it on your plot", { Size = UDim2.new(0.5, 0, 0, 22), Position = UDim2.new(0.5, -8, 0, 8), TextXAlignment = Enum.TextXAlignment.Right, Font = UIKit.BodyFont, ZIndex = 14 })
			else
				for slot = 1, t.Slots do
					local col = (slot - 1) % 6
					local row = (slot - 1) // 6
					local cell = UIKit.Frame(section, { Size = UDim2.fromOffset(92, 88), Position = UDim2.fromOffset(8 + col * 98, 36 + row * 96), BackgroundColor3 = Color3.fromRGB(120, 200, 255), ZIndex = 14 })
					UIKit.Corner(cell, 10)
					UIKit.StrokeOn(cell, 2)
					local it = fishList[slot]
					if it then
						local fi = FishLogic.Info(it.f)
						if fi then
							local cellStroke = cell:FindFirstChildOfClass("UIStroke") :: UIStroke
							cellStroke.Color = fi.Rarity.Color
							UIKit.FishView(cell, fi.Def, false, { Size = UDim2.new(1, 0, 0, 52), ZIndex = 15 })
							UIKit.Label(cell, fi.Def.Name, { Size = UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(3, 50), TextColor3 = fi.Rarity.Color, ZIndex = 15 })
							local tankId, idx = t.Id, slot
							local b = smallButton(cell, "Take out", C.Grey, { Size = UDim2.new(1, -10, 0, 20), Position = UDim2.fromOffset(5, 66) }, function()
								request("Undisplay", { tank = tankId, index = idx })
							end)
							setZ(b, 16)
						end
					else
						UIKit.Label(cell, "Empty", { Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 33), TextTransparency = 0.3, ZIndex = 15 })
					end
				end
			end
		end
		darkText(scroller, "Tip: open your Backpack and press Display to show a fish.", { LayoutOrder = 99, Size = UDim2.new(1, -12, 0, 24), TextColor3 = Color3.new(1, 1, 1), NoStroke = false, ZIndex = 13 })
	end
end

-- Cosmetics reserved for premium shop.

---------------------------------------------------------------------
-- INDEX
---------------------------------------------------------------------
do
	local p = makePanel("Index", "Fish Index", 660, 440, C.Purple)
	local info = UIKit.Label(p.Body, "", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 4), ZIndex = 12 })
	local scroller = UIKit.Scroller(p.Body, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36), ZIndex = 12 })
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroller
	local lastSig = ""

	refreshers.Index = function()
		local d = data()
		if not d then
			return
		end
		local found, parts = 0, {}
		for key, w in d.index do
			found += 1
			table.insert(parts, key .. string.format("%.2f", w))
		end
		table.sort(parts)
		local complete = GameConfig.CompletedWaters(d.index)
		local percent = GameConfig.IndexBonus * 100
		info.Text = string.format("📖 %d/%d fish  •  %d/%d waters  •  +%.0f%% permanent rod luck", found, #GameConfig.Waters * 8, complete, #GameConfig.Waters, complete * percent)
		local sig = table.concat(parts, ",")
		if sig == lastSig then
			return
		end
		lastSig = sig
		UIKit.Clear(scroller)
		for wi, w in GameConfig.Waters do
			local collected = 0
			for slot = 1, 8 do
				if d.index[FishLogic.Key(w.Id, slot)] ~= nil then collected += 1 end
			end
			local benefit = if collected == 8 then "✅ +%.0f%% rod luck earned" else "Catch all 8 for +%.0f%% rod luck"
			local heading = string.format("%s %s  %d/8  •  ", w.Emoji, w.Name, collected) .. string.format(benefit, percent)
			if collected == #w.Fish - 1 then
				for slot, species in w.Fish do
					if not d.index[FishLogic.Key(w.Id, slot)] then
						heading ..= "  •  Last catch needed: " .. species.Name
						break
					end
				end
			end
			UIKit.Label(scroller, heading, { LayoutOrder = wi * 10, Size = UDim2.new(1, -12, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
			local rowFrame = UIKit.Frame(scroller, { LayoutOrder = wi * 10 + 1, Size = UDim2.new(1, -12, 0, 104), BackgroundTransparency = 1, ZIndex = 13 })
			local g = Instance.new("UIGridLayout")
			g.CellSize = UDim2.fromOffset(72, 100)
			g.CellPadding = UDim2.fromOffset(4, 4)
			g.SortOrder = Enum.SortOrder.LayoutOrder
			g.Parent = rowFrame
			for slot = 1, 8 do
				local key = FishLogic.Key(w.Id, slot)
				local fi = FishLogic.Info(key)
				if fi then
					local best = d.index[key]
					local cell = UIKit.Frame(rowFrame, { LayoutOrder = slot, BackgroundColor3 = if best then fi.Rarity.Color:Lerp(Color3.new(1, 1, 1), 0.55) else Color3.fromRGB(70, 80, 120), ZIndex = 14 })
					UIKit.Corner(cell, 10)
					UIKit.StrokeOn(cell, 3, fi.Rarity.Color)
					UIKit.FishView(cell, fi.Def, best == nil, { Size = UDim2.new(1, 0, 0, 54), ZIndex = 15 })
					UIKit.Label(cell, if best then fi.Def.Name else "???", { Size = UDim2.new(1, -6, 0, 18), Position = UDim2.fromOffset(3, 54), ZIndex = 15 })
					UIKit.Label(cell, if best then FishLogic.FormatWeight(best) else fi.Rarity.Name, { Size = UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(3, 76), TextColor3 = if best then Color3.new(1, 1, 1) else fi.Rarity.Color, Font = UIKit.BodyFont, ZIndex = 15 })
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- SHOP (Robux)
---------------------------------------------------------------------
do
	local p = makePanel("Shop", "Shop", 660, 440, C.Red)
	local scroller = UIKit.Scroller(p.Body, { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 1, -8), ZIndex = 12 })
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroller
	local passButtons: { [string]: { button: TextButton, label: TextLabel } } = {}

	UIKit.Label(scroller, "⭐ Gamepasses", { LayoutOrder = 1, Size = UDim2.new(1, -12, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
	for i, gp in GameConfig.GamePasses do
		local row = card(scroller, { LayoutOrder = 1 + i, Size = UDim2.new(1, -12, 0, 60), ZIndex = 13 })
		iconImage(row, (gp :: any).Icon or "", { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(5, 5), ZIndex = 14 })
		darkText(row, gp.Name, { Size = UDim2.fromOffset(300, 26), Position = UDim2.fromOffset(60, 5), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 14 })
		darkText(row, gp.Desc, { Size = UDim2.fromOffset(380, 18), Position = UDim2.fromOffset(60, 33), TextXAlignment = Enum.TextXAlignment.Left, Font = UIKit.BodyFont, ZIndex = 14 })
		local key = gp.Key
		local b, l = smallButton(row, "Buy", C.Green, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 42) }, function()
			local d = data()
			if key == "AutoFish" and d and d.passes and d.passes.AutoFish then
				request("SetAuto", not d.autoFish)
			else
				request("BuyPass", key)
			end
		end)
		setZ(b, 14)
		passButtons[gp.Key] = { button = b, label = l }
	end

	UIKit.Label(scroller, "💎 Boosts & Cash", { LayoutOrder = 20, Size = UDim2.new(1, -12, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
	for i, dp in GameConfig.DevProducts do
		local row = card(scroller, { LayoutOrder = 20 + i, Size = UDim2.new(1, -12, 0, 60), ZIndex = 13 })
		iconImage(row, (dp :: any).Icon or "", { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(5, 5), ZIndex = 14 })
		darkText(row, dp.Name, { Size = UDim2.fromOffset(300, 26), Position = UDim2.fromOffset(60, 5), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 14 })
		darkText(row, dp.Desc, { Size = UDim2.fromOffset(380, 18), Position = UDim2.fromOffset(60, 33), TextXAlignment = Enum.TextXAlignment.Left, Font = UIKit.BodyFont, ZIndex = 14 })
		if (dp :: any).BestValue then
			local badge = UIKit.Label(row, "BEST VALUE!", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -160, 0.5, 0), Size = UDim2.fromOffset(120, 26), TextColor3 = Color3.fromRGB(255, 220, 60), Rotation = -6, ZIndex = 15 })
			UIKit.Pop(badge, 0.9, 0.6)
		end
		local key = dp.Key
		local b = smallButton(row, "Buy", C.Green, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(140, 42) }, function()
			request("BuyProduct", key)
		end)
		setZ(b, 14)
	end

	refreshers.Shop = function()
		local d = data()
		if not d then
			return
		end
		for _, gp in GameConfig.GamePasses do
			local r = passButtons[gp.Key]
			local owned = d.passes and d.passes[gp.Key]
			if gp.Key == "AutoFish" and owned then
				r.label.Text = if d.autoFish then "Auto: ON" else "Auto: OFF"
				UIKit.SetButtonColor(r.button, if d.autoFish then C.Green else C.Grey)
			elseif owned then
				r.label.Text = "Owned"
				UIKit.SetButtonColor(r.button, C.Grey)
			else
				r.label.Text = if gp.Id == 0 then "Soon" else "Buy"
				UIKit.SetButtonColor(r.button, C.Green)
			end
		end
	end
end

---------------------------------------------------------------------
-- CODES
---------------------------------------------------------------------
do
	local p = makePanel("Codes", "Codes", 440, 250, C.Grey)
	UIKit.Label(p.Body, "Enter a code for free rewards!", { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 12), ZIndex = 12 })
	local boxFrame = UIKit.Frame(p.Body, { Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 52), ZIndex = 12 })
	UIKit.Corner(boxFrame, 12)
	UIKit.StrokeOn(boxFrame, 3)
	local box = Instance.new("TextBox")
	box.BackgroundTransparency = 1
	box.Size = UDim2.new(1, -20, 1, -10)
	box.Position = UDim2.fromOffset(10, 5)
	box.Font = UIKit.Font
	box.TextScaled = true
	box.PlaceholderText = "Type a code..."
	box.Text = ""
	box.TextColor3 = Color3.fromRGB(40, 50, 80)
	box.ClearTextOnFocus = false
	box.ZIndex = 13
	box.Parent = boxFrame
	local b = smallButton(p.Body, "Redeem", C.Green, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 116), Size = UDim2.fromOffset(200, 54) }, function()
		if box.Text ~= "" and request("Redeem", box.Text) then
			box.Text = ""
		end
	end)
	setZ(b, 13)
end

---------------------------------------------------------------------
-- REBIRTH
---------------------------------------------------------------------
do
	local rgb = Color3.fromRGB
	local foam, gold = rgb(118, 255, 227), rgb(255, 222, 108)
	local p = makePanel("Rebirth", "Rebirth", 560, 470, { rgb(16, 135, 166), rgb(14, 38, 84) })
	local sea = UIKit.Frame(p.Body, { Size = UDim2.new(1, 0, 0, 126), ZIndex = 12 })
	UIKit.Corner(sea, 16)
	UIKit.Gradient(sea, rgb(20, 84, 132), rgb(8, 33, 72))
	UIKit.StrokeOn(sea, 2).Color = foam
	local function line(parent: Instance, title: string, y: number, height: number, tint: Color3)
		local label = UIKit.Label(parent, title, {
			Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, height),
			TextColor3 = tint, ZIndex = 13,
		})
		fit(label, height - 2)
		return label
	end
	local head = line(sea, "", 5, 23, foam)
	local sub = line(sea, "", 29, 36, gold)
	local track = UIKit.Frame(sea, { Position = UDim2.fromOffset(16, 73), Size = UDim2.new(1, -32, 0, 13), BackgroundColor3 = rgb(4, 20, 47), ZIndex = 13 })
	UIKit.Corner(track, 7)
	local fill = UIKit.Frame(track, { Size = UDim2.fromScale(0, 1), ZIndex = 14 })
	UIKit.Corner(fill, 7)
	UIKit.Gradient(fill, foam, rgb(25, 197, 230))
	local reqText = line(sea, "", 92, 26, rgb(255, 255, 255))
	line(p.Body, "MILESTONES  •  Purchases you can unlock", 131, 22, foam)
	local well = insetWell(p.Body, { Position = UDim2.fromOffset(0, 158), Size = UDim2.new(1, 0, 0, 110), ZIndex = 11 })
	local reset = if GameConfig.WaterTravel.KeepOnRebirth then "Plot, cash, rods" else "Plot, cash, rods, waters"
	line(p.Body, "Resets   •   " .. reset .. " and all fish", 273, 24, gold)
	line(p.Body, "Fish in your bag, stall and tanks are lost", 298, 22, rgb(255, 255, 255))
	line(p.Body, if GameConfig.WaterTravel.KeepOnRebirth then "Keep   •   Fish Index and unlocked waters" else "Keep   •   Fish Index", 322, 23, foam)
	local scroller = UIKit.Scroller(well, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 12 })
	local rlist = Instance.new("UIListLayout")
	rlist.Padding = UDim.new(0, 6)
	rlist.SortOrder = Enum.SortOrder.LayoutOrder
	rlist.Parent = scroller
	local b, l = smallButton(p.Body, "REBIRTH", C.Yellow, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(280, 64) }, function()
		if request("Rebirth") then
			closePanels()
		end
	end)
	setZ(b, 13)
	local lockedColor = { Color3.fromRGB(95, 105, 150), Color3.fromRGB(40, 48, 92) }
	local lastSig = ""
	refreshers.Rebirth = function()
		local d = data()
		if not d then
			return
		end
		local nextMult = 1 + (d.rebirths + 1) * GameConfig.Rebirth.MoneyBonusPerRebirth
		local ready = GameConfig.RebirthReady(d.buttons)
		local done, missing = 0, ""
		for _, id in GameConfig.BusinessGoals do
			if d.buttons[id] then
				done += 1
			elseif missing == "" then
				local def = GameConfig.ButtonById[id]
				missing = if def then offerName(def) else id
			end
		end
		local total = #GameConfig.BusinessGoals
		fill.Size = UDim2.fromScale(done / math.max(1, total), 1)
		head.Text = string.format("⚓  REBIRTH %d   •   PERMANENT MONEY BONUS", d.rebirths)
		sub.Text = string.format("Now ×%s    →    Next ×%s", tostring(1 + d.rebirths * GameConfig.Rebirth.MoneyBonusPerRebirth), tostring(nextMult))
		reqText.Text = string.format("%d/%d   •   %s", done, total, if ready then "Ready to rebirth!" else "Still needed: " .. missing)
		l.Text = if ready then "REBIRTH!" else "🔒 LOCKED"
		UIKit.SetButtonColor(b, if ready then C.Yellow else lockedColor)
		-- reward rows: what each rebirth milestone unlocks (rebirth-only buttons on your plot)
		local sig = tostring(d.rebirths)
		if sig == lastSig then
			return
		end
		lastSig = sig
		UIKit.Clear(scroller)
		local byLevel: { [number]: { string } } = {}
		local levels: { number } = {}
		for _, btn in GameConfig.Buttons do
			if btn.Rebirths then
				if not byLevel[btn.Rebirths] then
					byLevel[btn.Rebirths] = {}
					table.insert(levels, btn.Rebirths)
				end
				table.insert(byLevel[btn.Rebirths], offerName(btn))
			end
		end
		table.sort(levels)
		local upcoming = true
		for i, lv in levels do
			local got = d.rebirths >= lv
			local nextGoal = upcoming and not got
			if nextGoal then
				upcoming = false
			end
			local row = card(scroller, { LayoutOrder = i, Size = UDim2.new(1, -10, 0, 46), ZIndex = 13 })
			local rg = row:FindFirstChildOfClass("UIGradient")
			if rg then
				rg.Color = if got then ColorSequence.new(Color3.fromRGB(225, 255, 220), Color3.fromRGB(170, 235, 165)) else ColorSequence.new(Color3.fromRGB(255, 252, 240), Color3.fromRGB(235, 225, 205))
			end
			local chip = UIKit.Frame(row, { Size = UDim2.fromOffset(46, 32), Position = UDim2.fromOffset(7, 7), ZIndex = 14 })
			UIKit.Corner(chip, 10)
			UIKit.StrokeOn(chip, 2)
			local chipColor = if got then C.Green else C.Yellow
			UIKit.Gradient(chip, chipColor[1], chipColor[2])
			local chipText = UIKit.Label(chip, "R" .. tostring(lv), { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3), ZIndex = 15 })
			fit(chipText, 22)
			local names = darkText(row, table.concat(byLevel[lv], ", "), { Size = UDim2.new(1, -112, 1, -10), Position = UDim2.fromOffset(62, 5), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, ZIndex = 14 })
			fit(names, 20, 9)
			local badge = UIKit.Label(row, if got then "✓" else if nextGoal then "NEXT" else "🔒", { AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(46, 32), Position = UDim2.new(1, -4, 0.5, 0), TextColor3 = if nextGoal then gold else foam, ZIndex = 14 })
			fit(badge, if nextGoal then 16 else 26)
		end
	end
end

---------------------------------------------------------------------
-- Announcements (someone caught a Legendary / Mythic)
---------------------------------------------------------------------
local banner = UIKit.Label(screen, "", { Name = "Announce", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 140), Size = UDim2.fromOffset(700, 40), Visible = false, ZIndex = 8 }) -- below panels (ZIndex 10+)
local bannerToken = 0
announceEvent.OnClientEvent:Connect(function(name: string, key: string, weight: number)
	local fi = FishLogic.Info(key)
	if not fi then
		return
	end
	bannerToken += 1
	local token = bannerToken
	local hex = fi.Rarity.Color:ToHex()
	banner.Text = string.format("🎣 %s caught a <font color=\"#%s\">%s %s</font> (%s)!", name, hex, string.upper(fi.Rarity.Name), fi.Def.Name, FishLogic.FormatWeight(weight))
	banner.Visible = true
	UIKit.Pop(banner, 0.5, 0.5)
	task.delay(5, function()
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end)

---------------------------------------------------------------------
-- Reward popups (+$123 floating up next to the money)
---------------------------------------------------------------------
rewardEvent.OnClientEvent:Connect(function(amount: number, reason: string)
	if amount <= 0 then
		return
	end
	local quiet = reason == "Aquarium" or reason == "Conveyor sold a fish" or reason:match("^Sold %d+ fish") ~= nil
	local pop = UIKit.Label(screen, "+" .. FishLogic.Money(math.floor(amount)) .. (if reason ~= "" and not quiet then "  " .. conveyorText(reason) else ""), {
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(if quiet then 160 else 300, if quiet then 24 else 34),
		TextColor3 = Color3.fromRGB(120, 255, 110),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 30,
	})
	local leftAbs = left.AbsolutePosition
	local scale = (screen:FindFirstChildOfClass("UIScale") :: UIScale).Scale
	local startPos = UDim2.fromOffset((leftAbs.X / scale) + 205, (leftAbs.Y / scale) + 27)
	pop.Position = startPos
	UIKit.Pop(pop, 0.5, 0.3)
	if not quiet then
		UIKit.Play("Coin", 0.45)
	end
	local tw = TweenService:Create(pop, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = startPos - UDim2.fromOffset(0, 40), TextTransparency = 1 })
	tw:Play()
	local stroke = pop:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(1.2), { Transparency = 1 }):Play()
	end
	tw.Completed:Once(function()
		pop:Destroy()
	end)
	-- bounce the money pill
	UIKit.Pop(moneyPill, 1.12, 0.25)
end)

---------------------------------------------------------------------
-- Effects from the server
---------------------------------------------------------------------
effectEvent.OnClientEvent:Connect(function(kind: string, arg: any)
	if kind == "OpenPanel" and type(arg) == "string" then
		if openName ~= arg then
			openPanel(arg)
		end
	elseif kind == "Build" then
		UIKit.Play("Build", 0.6)
		-- Trace the purchase itself, including pieces above the player's camera.
		if type(arg)=="string" and (string.sub(arg,1,4)=="Kit_" or arg=="SellStand") then
			task.spawn(function()
				for _,plot in workspace.Plots:GetChildren() do
					if plot:GetAttribute("OwnerId")~=player.UserId then continue end
					local piece=plot.Built:WaitForChild(arg,2)
					if not piece then return end
					local h=Instance.new("Highlight")
					h.Name="NewBuild"
					h.Adornee=piece
					h.FillColor=Color3.fromRGB(74,236,215)
					h.FillTransparency=.68
					h.OutlineColor=Color3.fromRGB(255,235,141)
					h.Parent=piece
					TweenService:Create(h,TweenInfo.new(1.6,Enum.EasingStyle.Quad,Enum.EasingDirection.In),{FillTransparency=1,OutlineTransparency=1}):Play()
					game:GetService("Debris"):AddItem(h,1.7)
					break
				end
			end)
		end
		if arg == "Kit_Loft" or arg=="Kit_Pier" or arg=="Kit_RoofLeft" or arg=="Kit_RoofRight" or arg=="Kit_Chimney" then
			local cam = workspace.CurrentCamera
			local plots = workspace:FindFirstChild("Plots")
			if cam and plots and cam.CameraType == Enum.CameraType.Custom then
				for _,plot in plots:GetChildren() do
					if plot:GetAttribute("OwnerId") ~= player.UserId then continue end
					local origin = plot:GetAttribute("Origin") :: CFrame
					local old = cam.CFrame
					if typeof(origin) ~= "CFrame" then continue end
					local built = plot:FindFirstChild("Built")
					local piece = built and built:FindFirstChild(arg)
					local dock = arg=="Kit_Pier"
					local side = if arg=="Kit_RoofRight" then 1 else -1
					local focus = origin * (if dock then Vector3.new(0,0,-86) else Vector3.new(0,31,9))
					local span = 72
					if piece and piece:IsA("Model") and piece:FindFirstChildWhichIsA("BasePart",true) then
						local cf, bounds = piece:GetBoundingBox()
						focus = cf.Position
						span = math.max(54,bounds.Magnitude)
					elseif piece and piece:IsA("BasePart") then
						focus = piece.Position
						span = math.max(54,piece.Size.Magnitude)
					end
					local viewport = cam.ViewportSize
					local aspect = math.clamp(viewport.X/math.max(1,viewport.Y),.55,1)
					local distance = span*.78/(math.tan(math.rad(cam.FieldOfView*.5))*aspect)
					local direction = if dock then Vector3.new(-63,86,-64) else Vector3.new(68*side,51,-82)
					local offset = origin:VectorToWorldSpace(direction.Unit*distance)
					local sweep = origin:VectorToWorldSpace(Vector3.new(-.14*side,-.05,0)*distance)
					cam.CameraType = Enum.CameraType.Scriptable
					cam.CFrame = CFrame.lookAt(focus+offset,focus)
					local target = CFrame.lookAt(focus+offset+sweep,focus)






					TweenService:Create(cam,TweenInfo.new(1.7,Enum.EasingStyle.Quad),{CFrame=target}):Play()
					task.delay(1.85,function()
						if cam == workspace.CurrentCamera and cam.CameraType == Enum.CameraType.Scriptable then
							cam.CFrame = old
							cam.CameraType = Enum.CameraType.Custom
						end
					end)
					break
				end
			end
		end
		local def = GameConfig.ButtonById[arg]
		if arg == "SellStand" then
			firstLoad = true
			toast("Catch a fish, then use Load Fish at the right conveyor’s pier end.", "success")
		elseif arg == "CrewHire" then
			firstLoad = false
			toast(string.format("Crew hired! Up to %d fish every %ds.", GameConfig.Crew.Batch, GameConfig.Crew.Cycle), "success")
		elseif arg == "BeltAuto" then
			toast("Auto Feed unlocked • Turn it on when you want it", "success")
		elseif def then
			toast("🔨 Built: " .. offerName(def) .. "!", "success")

		end
	elseif kind == "Claimed" then
		UIKit.Play("Rare", 0.5)
		toast("🏝️ This plot is yours! Step on Clear Debris • FREE", "success")
	elseif kind == "Sell" or kind == "CustomerBuy" then
		UIKit.Pop(moneyPill, 1.12, 0.25)
	elseif kind == "Stocked" then
		firstLoad = false
		UIKit.Play("Build", 0.4, 1.3)
	elseif kind == "Travel" then
		local w = GameConfig.WaterById[arg]
		if w then
			toast(w.Emoji .. " Welcome to the " .. w.Name .. "!", "success")
		end
	elseif kind == "Purchase" then
		UIKit.Play("Coin", 0.6, 1.2)
	elseif kind == "Rebirth" then
		firstLoad = false
		UIKit.Play("Rare", 0.8)
	elseif kind == "FlagCaptured" then
		UIKit.Play("Rare", 0.9)
		UIKit.Pop(moneyPill, 1.25, 0.4)
	end
end)

---------------------------------------------------------------------
-- Refresh everything when the data changes
---------------------------------------------------------------------
-- Local affordability cues follow streamed pads, including after a rebuild.
task.spawn(function()
	local plots = workspace:WaitForChild("Plots")
	while script.Parent do
		task.wait(0.25)
		local d = data()
		if not d then continue end
		for _,plot in plots:GetChildren() do
			if plot:GetAttribute("OwnerId") ~= player.UserId then continue end
			local built = plot:FindFirstChild("Built")
			if not built then continue end
			local nextId = nextOffer(d)
			for _,model in built:GetChildren() do
				local id = model:GetAttribute("ButtonId")
				local pad = id and model:FindFirstChild("Pad")
				if not pad or not pad:IsA("BasePart") then continue end
				local def = GameConfig.ButtonById[id]
				if not def then continue end
				local tag = pad:FindFirstChild("Offer") :: BillboardGui?
				if not tag then
					tag = Instance.new("BillboardGui")
					tag.Name = "Offer"
					tag.Adornee = pad
					tag.AlwaysOnTop = true
					-- Pin the bottom center to the pad so zoom and wrapping cannot move the tip.
					tag.SizeOffset = Vector2.new(0, 0.5)
					local label = Instance.new("TextLabel")
					label.Name = "Price"
					label.BackgroundTransparency = 1
					label.Font = Enum.Font.FredokaOne
					label.Size = UDim2.new(1,0,0,72)
					label.TextSize = 17
					label.TextWrapped = true
					local stroke = Instance.new("UIStroke")
					stroke.Thickness = 2
					stroke.Parent = label
					label.Parent = tag
					local arrow = label:Clone()
					arrow.Name = "Arrow"
					arrow.Position = UDim2.fromOffset(0,72)
					arrow.Size = UDim2.new(1,0,0,32)
					arrow.TextWrapped = false
					arrow.TextSize = 28
					arrow.Text = "▼"
					arrow.Parent = tag
					tag.Parent = pad
				end
				local price = tag:FindFirstChild("Price") :: TextLabel
				local ready = d.money >= def.Cost
				local selected = id == nextId and not d.buttons[id]
				tag.MaxDistance = if selected then 185 else 52
				tag.Size = UDim2.fromOffset(168,if selected then 104 else 72)
				tag.StudsOffsetWorldSpace = Vector3.new(0,if selected then 0.65 else 1.5,0)
				local arrow = tag:FindFirstChild("Arrow") :: TextLabel
				arrow.Visible = selected
				local color = if not ready then Color3.fromRGB(255,116,100) elseif selected then Color3.fromRGB(100,246,255) else Color3.fromRGB(102,255,104)
				price.TextColor3 = color
				arrow.TextColor3 = color
				local cost = if def.Cost == 0 then "FREE" else FishLogic.Money(def.Cost)
				local hint = if id=="SellStand" then "Right workshop wing" elseif id=="BeltAuto" then "Optional • opt in" elseif id=="Kit_Counter" or id=="Kit_Shelf" or id=="Kit_ShipWheel" then conveyorText(def.Desc or "") else ""
				price.Text = offerName(def) .. "\n" .. (if selected then "NEXT • " else "") .. cost .. (if hint~="" then "\n"..hint else "")



				pad.Color = color
			end
		end
	end
end)

local function automation(d, queued)
	local plots = workspace:FindFirstChild("Plots")
	if d.plot == 0 or not plots or not d.buttons.SellStand then return "", nil end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("OwnerId") ~= player.UserId then continue end
		local built = plot:FindFirstChild("Built")
		local unit = built and built:FindFirstChild("BeltAuto")
		local prompt = unit and unit:FindFirstChild("AutoPrompt", true)
		local feed = nil
		if prompt and prompt:IsA("ProximityPrompt") then
			if prompt.ObjectText == "Auto-feed ON" then feed = true
			elseif prompt.ObjectText == "Auto-feed OFF" then feed = false end
		end
		if plot:GetAttribute("CrewActive") then
			local cc, crew = GameConfig.Customers, GameConfig.Crew
			local limit = if d.buttons.Kit_Shelf then cc.ShelfSize else cc.StandSize
			if d.buttons.CrewCrate then limit += crew.ExtraCapacity end
			return if queued >= limit - crew.Reserve then "Crew waits" else "Crew ON", feed
		end
		return if d.buttons.CrewHire then "Crew idle" else "", feed
	end
	return "", nil
end

local lastStatus, lastFeed
local function refreshHud()
	local d = data()
	if not d then
		return
	end
	setMoney(d.money)
	luckValue.Text=tostring(math.round(d.luck*100)/100).."×"
	cashValue.Text=tostring(math.round(d.mult*100)/100).."×"
	local count, size = #d.backpack, d.backpackSize
	local queued = tonumber(d.stall) or 0
	local hasBelt = d.buttons.SellStand == true
	local crew = d.buttons.CrewHire == true
	local status, feed = automation(d, queued)
	lastStatus, lastFeed = status, feed
	if queued > 0 or feed or crew then
		firstLoad = false
	end
	refreshTrail(count,size,queued,hasBelt,status)
	badges.Backpack.Visible = count >= size
	badges.Rebirth.Visible = GameConfig.RebirthReady(d.buttons)
	-- next goal
	local nextId = nextOffer(d)
	local b = nextId and GameConfig.ButtonById[nextId]
	if d.plot == 0 then
		goal.Text = "Walk onto a free 128 × 128 plot to claim it"
	elseif hasBelt and nextId == "CrewHire" and b then
		local action = if d.money >= b.Cost then "Step on ▼ Hire Dock Crew"
			elseif queued > 0 then "Selling " .. queued .. " fish"
			elseif count == 0 then "Catch a fish at the pier"
			elseif feed then "Auto-loading fish"
			else "Load Fish • Right conveyor, pier end"
		goal.Text = if d.money >= b.Cost then action .. " • " .. FishLogic.Money(b.Cost)
			else string.format("%s • Crew %s/%s", action, FishLogic.Money(d.money), FishLogic.Money(b.Cost))
	elseif hasBelt and nextId ~= "CrewHire" and nextId ~= "CrewCrate" and (firstLoad or count >= size or (count > 0 and not crew and b and d.money < b.Cost)) and not feed then
		goal.Text = if count == 0 then "Catch a fish at the pier • Then load the conveyor" else "Load the conveyor • Dock end, right workshop wing"
	elseif b then
		local ready = d.money >= b.Cost
		local action = if b.Id=="BeltAuto" then "Optional" elseif not ready then "Save for" elseif b.Id=="SellStand" then "Right wing" else "Step on ▼"
		local cost = if b.Cost==0 then "FREE" else FishLogic.Money(b.Cost)
		goal.Text = string.format('%s • %s  <font color="#%s">%s</font>',action,offerName(b),if ready then "72F6FF" else "FFD860",cost)




	else
		if d.rebirthReady then
			goal.Text = "🌟 Open Rebirth for x" .. tostring(1 + (d.rebirths + 1) * GameConfig.Rebirth.MoneyBonusPerRebirth) .. " money"
		else
			goal.Text = "🏠 More coming soon"
		end
	end
	if feed ~= nil then
		goal.Text ..= if feed then " • Auto-feed ON" else " • Auto-feed OFF"
	end
	if openName and refreshers[openName] then
		refreshers[openName]()
	end
end
ClientState.Changed:Connect(refreshHud)
if data() then
	refreshHud()
end

-- Prompt and plot attributes can replicate without a player data sync.
task.spawn(function()
	while script.Parent do
		task.wait(1)
		local d = data()
		if d and (d.buttons.CrewHire or d.buttons.BeltAuto) then
			local status, feed = automation(d, tonumber(d.stall) or 0)
			if status ~= lastStatus or feed ~= lastFeed then refreshHud() end
		end
	end
end)

-- Potion countdown (ticks locally between syncs)
task.spawn(function()
	while true do
		local d = data()
		if d and d.potion and d.potion > 0 then
			d.potion = math.max(0, d.potion - 1)
			potionLabel.Visible = true
			potionLabel.Text = string.format("🧪 2x Luck Potion  %d:%02d", d.potion // 60, d.potion % 60)
		else
			potionLabel.Visible = false
		end
		if d and d.flagLeft and d.flagLeft > 0 then
			d.flagLeft = math.max(0, d.flagLeft - 1)
			boostLabel.Visible = true
			boostLabel.Text = string.format("🚩 +30%% money  %d:%02d", d.flagLeft // 60, d.flagLeft % 60)
		else
			boostLabel.Visible = false
		end
		task.wait(1)
	end
end)

-- Keyboard shortcuts on PC (B backpack); Escape closes panels
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local map = {
		[Enum.KeyCode.B] = "Backpack",
	}
	local name = map[input.KeyCode]
	if name then
		openPanel(name)
	elseif input.KeyCode == Enum.KeyCode.Escape then
		closePanels()
	end
end)

