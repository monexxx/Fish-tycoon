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
	img.Image = (GameConfig.Icons :: any)[key] or (if string.find(key, "rbxassetid://", 1, true) then key else "")
	for k, v in props do
		(img :: any)[k] = v
	end
	img.Parent = parent
	return img
end

local function data(): { [string]: any }?
	return ClientState.Data
end

-- EconomyV2 (Upgrades / Pearls) icons: Blender renders, Fish-tycoon/models/pearlsui/build_pearlsui_icons.py
local V2_ICONS = {
	HudUpgrades = "rbxassetid://121095121433347", HudPearls = "rbxassetid://138379172019487", Pearl = "rbxassetid://103806089078262",
	PowerFastCrew = "rbxassetid://86493729791247", PowerLuck = "rbxassetid://137961271665365", PowerOfflineCash = "rbxassetid://95017467130236",
	PowerAutoBuy = "rbxassetid://120793298762546", PowerHeadStart = "rbxassetid://74736257141646",
	GroupCrew = "rbxassetid://122674865910589", GroupConveyor = "rbxassetid://85133376006932", GroupPacking = "rbxassetid://120181628232539",
	GroupRiverCrew = "rbxassetid://112455062123293", GroupDock = "rbxassetid://119943112388561", GroupBoost = "rbxassetid://76695535820028",
}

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
	ClearDebris="Clear Debris", Kit_Deck="Deck", Kit_Stairs="Stairs", Kit_Pier="Jetty",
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
local route = if require(game:GetService("ReplicatedStorage"):WaitForChild("GameConfig")).EconomyV2
	then {"ClearDebris","Kit_Deck","Kit_Stairs","SellStand","Kit_Pier","Dock_MainPier","CrewHire","CrewCrate"}
	else {"ClearDebris","Kit_Deck","Kit_Stairs","Kit_Pier","SellStand","CrewHire","CrewCrate"}
local firstLoad = false
local function nextOffer(d: any): string?
	if d.v2 then -- EconomyV2: the one shared pick (GameConfig.GuideNext), same as the arrow, task card and Notice Board
		local g = GameConfig.GuideNext(d)
		return g and g.Id
	end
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
-- EconomyV2: income per second under the money
-- EconomyV2: "+$349K/s • (pearl) 40" under the money (fixed text size, the row centres itself)
local incomeRow = UIKit.Frame(moneyPill, { Name = "IncomeRow", Size = UDim2.new(1, -60, 0, 17), Position = UDim2.fromOffset(56, 35), BackgroundTransparency = 1, Visible = false, ZIndex = 3 })
local incomeRowLayout = Instance.new("UIListLayout")
incomeRowLayout.FillDirection = Enum.FillDirection.Horizontal
incomeRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
incomeRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
incomeRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
incomeRowLayout.Padding = UDim.new(0, 3)
incomeRowLayout.Parent = incomeRow
local function rowText(order: number, color: Color3): TextLabel
	return UIKit.Label(incomeRow, "", { LayoutOrder = order, TextScaled = false, TextSize = 14, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), TextColor3 = color, ZIndex = 3 })
end
local incomeLabel = rowText(1, Color3.fromRGB(255, 244, 150))
incomeLabel.Name = "Income"
iconImage(incomeRow, V2_ICONS.Pearl, { LayoutOrder = 2, Size = UDim2.fromOffset(19, 19), ZIndex = 3 })
local pearlCountLabel = rowText(3, Color3.fromRGB(255, 225, 250))
pearlCountLabel.Name = "Pearls"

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
if GameConfig.EconomyV2 then
	tile(6, "Upgrades", V2_ICONS.HudUpgrades, C.Green)
	tile(7, "Pearls", V2_ICONS.HudPearls, { Color3.fromRGB(255, 170, 230), Color3.fromRGB(180, 80, 200) })
end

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
-- Grandpa's task card, top right under the tools button (clear of the goal line and event banners)
local grandpaCard = UIKit.Frame(screen, { Name = "GrandpaTask", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 156), Size = UDim2.fromOffset(250, 62), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false })
UIKit.Corner(grandpaCard, 14)
UIKit.StrokeOn(grandpaCard, 3)
UIKit.Gradient(grandpaCard, Color3.fromRGB(150, 98, 52), Color3.fromRGB(96, 60, 30))
local grandpaText = UIKit.Label(grandpaCard, "", { Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), TextScaled = true, RichText = true })
local grandpaType = Instance.new("UITextSizeConstraint")
grandpaType.MaxTextSize = 19
grandpaType.Parent = grandpaText
local grandpaShown = 0
local function refreshGrandpa(d: any)
	local i = tonumber(d.gtask) or 1
	local task = GameConfig.GrandpaTasks[i]
	grandpaCard.Visible = task ~= nil and d.plot ~= 0
	if not task then
		return
	end
	local have, need = GameConfig.GrandpaProgress(task, d)
	local progress = if need > 1 then string.format("  %d/%d", have, need) else ""
	grandpaText.Text = string.format('👴 Grandpa\'s task %d/%d\n%s%s  <font color="#FFD860">+%s</font>', i, #GameConfig.GrandpaTasks, task.Text, progress, FishLogic.Money(task.Reward))
	if i ~= grandpaShown and grandpaCard.Visible then
		local pop = grandpaShown ~= 0
		grandpaShown = i
		if pop then
			local s = UIKit.ScaleOf(grandpaCard)
			s.Scale = 0.8
			TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
end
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

-- Active boost timers (18 Dec): one stack of pills in the bottom-left corner, growing upward.
-- Other scripts (BaitGlow) put their pill in here too: PlayerGui.GameUI.BoostStack.
-- On touch screens it sits higher, clear of the thumbstick.
local boostStack = UIKit.Frame(screen, { Name = "BoostStack", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -14), Size = UDim2.fromOffset(250, 160), BackgroundTransparency = 1 })
do
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = boostStack
	local UIS = game:GetService("UserInputService")
	local function place()
		local touch = UIS.PreferredInput == Enum.PreferredInput.Touch
		-- touch: the thumbstick owns the bottom-left and the jump button the bottom-right, so the stack goes
		-- top-right under Grandpa's task card and grows downward there
		boostStack.AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(0, 1)
		boostStack.Position = if touch then UDim2.new(1, -14, 0, 400) else UDim2.new(0, 14, 1, -14) -- touch: under the goal card
		list.VerticalAlignment = if touch then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
	end
	place()
	UIS:GetPropertyChangedSignal("PreferredInput"):Connect(place)
end
local function boostPill(name: string, order: number, color: Color3): TextLabel
	local pill = UIKit.Label(boostStack, "", { Name = name, LayoutOrder = order, Size = UDim2.fromOffset(240, 34), TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, BackgroundColor3 = Color3.fromRGB(25, 35, 55), BackgroundTransparency = 0.15, Visible = false })
	UIKit.Corner(pill, 12)
	UIKit.StrokeOn(pill, 2, color).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	UIKit.Padding(pill, 7)
	return pill
end
local potionLabel = boostPill("Potion", 1, Color3.fromRGB(120, 255, 140))
local boostLabel = boostPill("FlagBoost", 2, Color3.fromRGB(255, 220, 70))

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
refreshFlag() -- hidden until the server's flag exists (Capture the Flag can be off)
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
			if key:sub(1, 6) ~= "Night_" then found += 1 end -- night fish have their own page (below)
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
		-- NIGHT FISH page (22 Dec): its own dark card at the top, glowing cells, a NIGHT badge
		local nightList = (GameConfig :: any).NightFish
		if nightList then
			local got = 0
			for slot in nightList do
				if d.index["Night_" .. slot] ~= nil then got += 1 end
			end
			local page = UIKit.Frame(scroller, { Name = "NightPage", LayoutOrder = 1, Size = UDim2.new(1, -12, 0, 146), BackgroundColor3 = Color3.fromRGB(18, 24, 58), ZIndex = 13 })
			UIKit.Corner(page, 12)
			UIKit.StrokeOn(page, 3, Color3.fromRGB(140, 130, 255))
			local badge = UIKit.Label(page, "NIGHT", { Size = UDim2.fromOffset(64, 22), Position = UDim2.fromOffset(8, 7), BackgroundColor3 = Color3.fromRGB(125, 115, 255), BackgroundTransparency = 0, TextSize = 15, TextScaled = false, ZIndex = 15 })
			UIKit.Corner(badge, 8)
			local hint = if d.buttons and d.buttons.Night_Lighthouse then "glow at night, worth more" else "build the Lighthouse to fish them at night"
			UIKit.Label(page, string.format("🌙 Night Waters  %d/%d  •  %s", got, #nightList, hint), { Size = UDim2.new(1, -90, 0, 24), Position = UDim2.fromOffset(80, 6), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(215, 220, 255), ZIndex = 15 })
			local row = UIKit.Frame(page, { Position = UDim2.fromOffset(6, 38), Size = UDim2.new(1, -12, 0, 104), BackgroundTransparency = 1, ZIndex = 14 })
			local g = Instance.new("UIGridLayout")
			g.CellSize = UDim2.fromOffset(72, 100)
			g.CellPadding = UDim2.fromOffset(4, 4)
			g.SortOrder = Enum.SortOrder.LayoutOrder
			g.Parent = row
			for slot in nightList do
				local fi = FishLogic.Info("Night_" .. slot)
				if fi then
					local best = d.index["Night_" .. slot]
					local cell = UIKit.Frame(row, { LayoutOrder = slot, BackgroundColor3 = if best then Color3.fromRGB(40, 48, 110) else Color3.fromRGB(30, 34, 70), ZIndex = 15 })
					UIKit.Corner(cell, 10)
					UIKit.StrokeOn(cell, 3, if best then fi.Def.Accent else fi.Rarity.Color)
					UIKit.FishView(cell, fi.Def, best == nil, { Size = UDim2.new(1, 0, 0, 54), ZIndex = 16 })
					UIKit.Label(cell, if best then fi.Def.Name else "???", { Size = UDim2.new(1, -6, 0, 18), Position = UDim2.fromOffset(3, 54), TextColor3 = if best then fi.Def.Accent else Color3.new(1, 1, 1), ZIndex = 16 })
					UIKit.Label(cell, if best then FishLogic.FormatWeight(best) else fi.Rarity.Name, { Size = UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(3, 76), TextColor3 = if best then Color3.new(1, 1, 1) else fi.Rarity.Color, Font = UIKit.BodyFont, ZIndex = 16 })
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
	local v2 = GameConfig.EconomyV2 == true
	line(p.Body, if v2 then "Resets   •   Cash to $0, every business, rods, River chart" else "Resets   •   " .. reset .. " and all fish", 273, 24, gold)
	line(p.Body, "Fish in your bag, stall and tanks are lost", 298, 22, rgb(255, 255, 255))
	line(p.Body, if v2 then "Keep   •   Pearls, powers, Fish Index" elseif GameConfig.WaterTravel.KeepOnRebirth then "Keep   •   Fish Index and unlocked waters" else "Keep   •   Fish Index", 322, 23, foam)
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
	-- V2: pearl image (same art as the Pearls screen) instead of the oyster emoji
	local headPearl = iconImage(sea, V2_ICONS.Pearl, { Name = "PearlIcon", Position = UDim2.fromOffset(14, 3), Size = UDim2.fromOffset(26, 26), Visible = false, ZIndex = 14 })
	local btnPearl = iconImage(b, V2_ICONS.Pearl, { Name = "PearlIcon", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(44, 44), Visible = false, ZIndex = 15 })
	-- V2: "Big catch!" tag right of the rebirth button (its own spot inside the panel, never over the numbers)
	local lotTag = UIKit.Label(p.Body, "✨ " .. tostring(GameConfig.V2 and GameConfig.V2.Pearls.BigGainText or ""), {
		Name = "BigGainTag", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, 147, 1, -32), Size = UDim2.fromOffset(126, 30),
		TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = rgb(230, 70, 160), BackgroundTransparency = 0, Rotation = 4, Visible = false, ZIndex = 20 })
	UIKit.Corner(lotTag, 10)
	UIKit.StrokeOn(lotTag, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	fit(lotTag, 20)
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
		if d.v2 then
			-- Sell Lemons style: live Pearls for this run, current Pearls and their bonus
			local gain = tonumber(d.pearlsNext) or 0
			local life = tonumber(d.pearlsLife) or 0
			local bonus = math.round(life * GameConfig.V2.Pearls.BonusEach * 100)
			local after = math.round((life + gain) * GameConfig.V2.Pearls.BonusEach * 100)
			local big = gain >= math.max(1, life) * GameConfig.V2.Pearls.BigGainRatio
			local F = FishLogic.Format
			headPearl.Visible = true
			head.Text = string.format("%s PEARLS   •   +%s%% MONEY FOREVER", F(life), F(bonus))
			sub.Text = string.format("Rebirth now for +%s Pearls   →   +%s%%", F(gain), F(after))
			sub.TextColor3 = if big and gain > 0 then rgb(255, 150, 215) else gold
			lotTag.Visible = big and gain > 0
			ready = ready and gain >= 1
			local why = if not GameConfig.RebirthReady(d.buttons) then "Still needed: " .. missing else "Earn more cash this run"
			reqText.Text = string.format("%d/%d   •   This run: %s   •   %s", done, total, FishLogic.Money(tonumber(d.runEarned) or 0), if ready then "Ready!" else why)
			l.Text = if ready then string.format("REBIRTH  +%s", F(gain)) else "🔒 LOCKED"
			btnPearl.Visible = ready
			l.Size = if ready then UDim2.new(1, -66, 1, -10) else UDim2.new(1, -12, 1, -10)
		else
			head.Text = string.format("⚓  REBIRTH %d   •   PERMANENT MONEY BONUS", d.rebirths)
			sub.Text = string.format("Now ×%s    →    Next ×%s", tostring(1 + d.rebirths * GameConfig.Rebirth.MoneyBonusPerRebirth), tostring(nextMult))
			reqText.Text = string.format("%d/%d   •   %s", done, total, if ready then "Ready to rebirth!" else "Still needed: " .. missing)
			l.Text = if ready then "REBIRTH!" else "🔒 LOCKED"
		end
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
-- ECONOMY V2: Upgrades (levels without a pad) and Pearls / Powers
---------------------------------------------------------------------
if GameConfig.EconomyV2 then
	local rgb = Color3.fromRGB
	local foam, gold, pink = rgb(118, 255, 227), rgb(255, 222, 108), rgb(255, 170, 225)
	local function row(parent: Instance, order: number, h: number): Frame
		return card(parent, { LayoutOrder = order, Size = UDim2.new(1, -10, 0, h), ZIndex = 13 })
	end
	local function listIn(well: Frame): ScrollingFrame
		local s = UIKit.Scroller(well, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 12 })
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 6)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = s
		return s
	end

	local Economy = require(ReplicatedStorage:WaitForChild("Economy"))
	local F = FishLogic.Format
	local function img(parent: Instance, image: string, props: { [string]: any }): ImageLabel
		local i = Instance.new("ImageLabel")
		i.BackgroundTransparency = 1
		i.ScaleType = Enum.ScaleType.Fit
		i.Image = image
		for k, v in props do
			(i :: any)[k] = v
		end
		i.Parent = parent
		return i
	end
	-- a price button: [icon] amount (icon optional), label fitted so 1.25Qa never spills
	local function priceButton(parent: Instance, text: string, color: { Color3 }, icon: string?, size: Vector2, onClick: () -> ()): (TextButton, TextLabel)
		local b, l = smallButton(parent, text, color, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(size.X, size.Y) }, onClick)
		if icon then
			img(b, icon, { Name = "PriceIcon", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Size = UDim2.fromOffset(size.Y - 14, size.Y - 14), ZIndex = 3 })
			l.Position = UDim2.fromOffset(size.Y - 8, 5)
			l.Size = UDim2.new(1, -(size.Y - 2), 1, -10)
		end
		fit(l, 28, 10)
		return b, l
	end
	local function groupHeader(parent: Instance, order: number, icon: string, title: string, right: string)
		local h = UIKit.Frame(parent, { Name = "Group_" .. title, LayoutOrder = order, Size = UDim2.new(1, -10, 0, 56), BackgroundTransparency = 1, ZIndex = 13 })
		img(h, icon, { Position = UDim2.fromOffset(0, -6), Size = UDim2.fromOffset(68, 68), ZIndex = 14 })
		local t = UIKit.Label(h, title, { Position = UDim2.fromOffset(72, 11), Size = UDim2.new(1, -230, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 14 })
		fit(t, 26, 12)
		local r = UIKit.Label(h, right, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 15), Size = UDim2.fromOffset(150, 26), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = gold, ZIndex = 14 })
		fit(r, 22, 10)
	end

	-- UPGRADES: every income level without a pad, grouped by money maker, cheapest first in each group
	do
		local GROUP_ICONS: { [string]: string } = {
			Hand = (GameConfig.Icons :: any).Rods, Crew = V2_ICONS.GroupCrew, Conveyor = V2_ICONS.GroupConveyor,
			Packing = V2_ICONS.GroupPacking, Dock = V2_ICONS.GroupDock, RiverCrew = V2_ICONS.GroupRiverCrew, Boost = V2_ICONS.GroupBoost,
		}
		local KIND = { Cash = { "cash", C.Green }, Speed = { "speed", C.Blue }, Unlock = { "new", C.Purple } }
		local p = makePanel("Upgrades", "Upgrades", 600, 500, { rgb(60, 170, 90), rgb(18, 70, 50) })
		local strip = UIKit.Frame(p.Body, { Size = UDim2.new(1, 0, 0, 54), ZIndex = 12 })
		UIKit.Corner(strip, 14)
		UIKit.Gradient(strip, rgb(30, 110, 70), rgb(12, 55, 40))
		UIKit.StrokeOn(strip, 2).Color = rgb(150, 255, 170)
		iconImage(strip, "Cash", { Position = UDim2.fromOffset(6, 3), Size = UDim2.fromOffset(48, 48), ZIndex = 13 })
		local moneyText = UIKit.Label(strip, "", { Position = UDim2.fromOffset(60, 6), Size = UDim2.new(0.5, -66, 0, 42), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
		fit(moneyText, 34, 12)
		local incomeText = UIKit.Label(strip, "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.new(0.5, -20, 0, 38), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = gold, ZIndex = 13 })
		fit(incomeText, 30, 12)
		local well = insetWell(p.Body, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 1, -62), ZIndex = 11 })
		local scroller = listIn(well)
		local empty = UIKit.Label(well, "All bought! Build more on your plot for new upgrades.", { Position = UDim2.fromScale(0.05, 0.38), Size = UDim2.fromScale(0.9, 0.2), TextColor3 = foam, TextWrapped = true, ZIndex = 13, Visible = false })
		fit(empty, 26)
		-- $/s of one money maker right now (its island boost, Faster Crew and every multiplier included)
		local function sourceIncome(d: any, src: any, island: any): number
			local owned = d.buttons
			local v = Economy.SourceIncome(src, owned)
			if island.Boost then v *= Economy.ListMult(island.Boost, owned) end
			if src.Id == "Crew" or src.Id == "RiverCrew" then
				v *= 1 + Economy.PowerLevel(d, "FastCrew") * GameConfig.V2.Powers[1].Per
			end
			return v * (tonumber(d.mult) or 1)
		end
		local function incomeWith(d: any, id: string): number
			local owned = table.clone(d.buttons)
			owned[id] = true
			return Economy.PlayerIncome({ buttons = owned, waters = d.waters, powers = d.powers }) * (tonumber(d.mult) or 1)
		end
		local lastSig = ""
		refreshers.Upgrades = function()
			local d = data()
			if not d then return end
			moneyText.Text = FishLogic.Money(d.money)
			incomeText.Text = "+" .. FishLogic.Money(math.floor(tonumber(d.income) or 0)) .. "/s"
			local list = d.upgrades or {}
			empty.Visible = #list == 0
			empty.Text = if (tonumber(d.income) or 0) <= 0 then "Nothing yet! Build your fish business on your plot to unlock upgrades." else "All bought! Build more on your plot for new upgrades."
			-- leftovers (GameConfig.GuideCheapUpgrades): >= 2 -> a one-tap "Buy all cheap" row on top (server buys each via BuyUpgrade)
			local cheap, cheapTotal = (GameConfig :: any).GuideCheapUpgrades(d)
			local parts = { tostring(math.floor(tonumber(d.income) or 0)), "cheap" .. #cheap }
			for _, u in list do
				table.insert(parts, u.Id .. (if d.money >= u.Cost then "1" else "0"))
			end
			local sig = table.concat(parts, ",")
			if sig == lastSig then return end
			lastSig = sig
			UIKit.Clear(scroller)
			if #cheap >= 2 then
				local r = row(scroller, 0, 64)
				local t = darkText(r, string.format("Buy all cheap upgrades (%d)", #cheap), { Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -196, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 14 })
				fit(t, 26, 12)
				local sub = darkText(r, "Small stuff next to your income: one tap", { Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -196, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(70, 80, 110), ZIndex = 14 })
				fit(sub, 18, 9)
				local bb = priceButton(r, FishLogic.Money(cheapTotal), C.Green, nil, Vector2.new(170, 50), function()
					request("BuyCheapUpgrades")
				end)
				setZ(bb, 14)
			end
			-- bucket by money maker, in the order the islands list them
			local byGroup: { [string]: { any } } = {}
			for _, u in list do
				local e = Economy.Find(u.Id)
				local key = if e and e.Source then e.Source.Id elseif e and e.Island then "Boost:" .. e.Island.Id else "Other"
				byGroup[key] = byGroup[key] or {}
				table.insert(byGroup[key], u)
			end
			local order = 0
			local function group(key: string, title: string, icon: string, right: string)
				local items = byGroup[key]
				if not items then return end
				order += 1
				groupHeader(scroller, order, icon, title, right)
				for _, u in items do
					order += 1
					local e = Economy.Find(u.Id)
					local r = row(scroller, order, 84)
					local name = darkText(r, (u.Name:gsub("%s+[%d%.]+x$", "")), { Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -196, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 14 })
					fit(name, 26, 12)
					-- effect chip ("cash x3") + level
					local k = KIND[u.Kind] or KIND.Unlock
					local chip = UIKit.Frame(r, { Position = UDim2.fromOffset(12, 36), Size = UDim2.fromOffset(96, 22), ZIndex = 14 })
					UIKit.Corner(chip, 8)
					UIKit.Gradient(chip, k[2][1], k[2][2])
					local chipText = UIKit.Label(chip, if u.Kind == "Unlock" then "NEW" else k[1] .. " ×" .. tostring(u.Mult), { Size = UDim2.new(1, -8, 1, -2), Position = UDim2.fromOffset(4, 1), ZIndex = 15 })
					fit(chipText, 17, 9)
					local lvText = if e and e.List then string.format("Lv %d/%d  •  %s", e.Index, #e.List.Levels, e.List.Name) else u.Source
					local lv = darkText(r, lvText, { Position = UDim2.fromOffset(114, 36), Size = UDim2.new(1, -310, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(90, 100, 130), ZIndex = 14 })
					fit(lv, 17, 9)
					local before = math.floor(tonumber(d.income) or 0)
					local after = math.floor(incomeWith(d, u.Id))
					local delta = darkText(r, string.format('%s/s  →  <font color="#1E9B3C">%s/s</font>', FishLogic.Money(before), FishLogic.Money(after)), { Position = UDim2.fromOffset(12, 60), Size = UDim2.new(1, -196, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(70, 80, 110), ZIndex = 14 })
					fit(delta, 18, 9)
					local can = d.money >= u.Cost
					local b = priceButton(r, FishLogic.Money(u.Cost), if can then C.Green else C.Grey, nil, Vector2.new(170, 58), function()
						request("BuyUpgrade", u.Id)
					end)
					setZ(b, 14)
				end
			end
			for _, island in GameConfig.V2.Islands do
				for _, src in island.Sources do
					group(src.Id, src.Name, GROUP_ICONS[src.Id] or (GameConfig.Icons :: any).CashPile, "+" .. FishLogic.Money(math.floor(sourceIncome(d, src, island))) .. "/s")
				end
				if island.Boost then
					group("Boost:" .. island.Id, island.Boost.Name, GROUP_ICONS.Boost, "")
				end
			end
			group("Other", "More", (GameConfig.Icons :: any).CashPile, "")
		end
	end

	-- PEARLS: lifetime Pearls give +5% cash each; spend Pearls on powers (spending never lowers the bonus)
	do
		local POWER_ICONS: { [string]: string } = {
			FastCrew = V2_ICONS.PowerFastCrew, Luck = V2_ICONS.PowerLuck, OfflineCash = V2_ICONS.PowerOfflineCash,
			AutoBuy = V2_ICONS.PowerAutoBuy, HeadStart = V2_ICONS.PowerHeadStart,
		}
		-- what a power does at level lv (short, shown as now ➜ next)
		local function effect(pw: any, lv: number): string
			if pw.Id == "FastCrew" or pw.Id == "Luck" then return "+" .. tostring(math.round(lv * pw.Per * 100)) .. "%"
			elseif pw.Id == "OfflineCash" then return tostring(math.round(lv * pw.Per * 100)) .. "%"
			elseif pw.Id == "AutoBuy" then return if lv > 0 then "ON" else "OFF"
			elseif pw.Id == "HeadStart" then return FishLogic.Money(if lv > 0 then pw.Money[lv] else 0)
			end
			return "Lv " .. lv
		end
		local offline: any = nil
		for _, pw in GameConfig.V2.Powers do
			if pw.Id == "OfflineCash" then offline = pw end
		end
		local WHAT = { FastCrew = "crew speed", Luck = "fishing luck", OfflineCash = "of income while away (up to " .. tostring(offline and offline.MaxHours or 4) .. " h)", AutoBuy = "buys the cheapest upgrade for you", HeadStart = "cash at the start of each run" }
		local p = makePanel("Pearls", "Pearls", 600, 500, { rgb(150, 90, 210), rgb(40, 25, 95) })
		local sea = UIKit.Frame(p.Body, { Size = UDim2.new(1, 0, 0, 108), ZIndex = 12 })
		UIKit.Corner(sea, 16)
		UIKit.Gradient(sea, rgb(120, 70, 190), rgb(35, 20, 85))
		UIKit.StrokeOn(sea, 3).Color = pink
		local shine = UIKit.Frame(sea, { BackgroundTransparency = 0.85, Position = UDim2.fromOffset(6, 5), Size = UDim2.new(1, -12, 0, 40), ZIndex = 12 })
		UIKit.Corner(shine, 12)
		img(sea, V2_ICONS.HudPearls, { Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(104, 104), ZIndex = 13 })
		local big = UIKit.Label(sea, "", { Position = UDim2.fromOffset(112, 6), Size = UDim2.new(1, -124, 0, 46), TextColor3 = rgb(255, 235, 250), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
		fit(big, 42, 14)
		local bonus = UIKit.Label(sea, "", { Position = UDim2.fromOffset(112, 52), Size = UDim2.new(1, -124, 0, 28), TextColor3 = gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
		fit(bonus, 26, 10)
		local small = UIKit.Label(sea, "", { Position = UDim2.fromOffset(112, 80), Size = UDim2.new(1, -124, 0, 22), TextColor3 = foam, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 13 })
		fit(small, 19, 9)
		local well = insetWell(p.Body, { Position = UDim2.fromOffset(0, 116), Size = UDim2.new(1, 0, 1, -116), ZIndex = 11 })
		local scroller = listIn(well)
		local lastSig = ""
		refreshers.Pearls = function()
			local d = data()
			if not d then return end
			local life = tonumber(d.pearlsLife) or 0
			local have = tonumber(d.pearls) or 0
			big.Text = F(have) .. (if have == 1 then " Pearl" else " Pearls")
			bonus.Text = "+" .. F(math.round(life * GameConfig.V2.Pearls.BonusEach * 100)) .. "% cash forever"
			small.Text = string.format("%s earned ever  •  next rebirth +%s", F(life), F(tonumber(d.pearlsNext) or 0))
			local powers = d.powers or {}
			local sig = string.format("%s|%s", tostring(have), tostring(d.autoBuy))
			for _, pw in GameConfig.V2.Powers do
				sig ..= "|" .. tostring(powers[pw.Id] or 0)
			end
			if sig == lastSig then return end
			lastSig = sig
			UIKit.Clear(scroller)
			for i, pw in GameConfig.V2.Powers do
				local lv = math.clamp(math.floor(tonumber(powers[pw.Id]) or 0), 0, #pw.Costs)
				local maxLv = #pw.Costs
				local cost = pw.Costs[lv + 1]
				local r = card(scroller, { Name = pw.Id, LayoutOrder = i, Size = UDim2.new(1, -10, 0, 92), ZIndex = 13 })
				local g = r:FindFirstChildOfClass("UIGradient")
				if g then g.Color = ColorSequence.new(rgb(255, 248, 255), rgb(236, 220, 250)) end
				local st = r:FindFirstChildOfClass("UIStroke")
				if st and lv >= maxLv then st.Color = rgb(200, 140, 30) end
				local disc = UIKit.Frame(r, { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(76, 76), BackgroundColor3 = rgb(225, 200, 250), ZIndex = 14 })
				UIKit.Corner(disc, 38)
				img(disc, POWER_ICONS[pw.Id] or V2_ICONS.Pearl, { Position = UDim2.fromOffset(-4, -4), Size = UDim2.fromOffset(84, 84), ZIndex = 15 })
				local name = darkText(r, pw.Name, { Position = UDim2.fromOffset(94, 6), Size = UDim2.new(1, -380, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 14 })
				fit(name, 26, 12)
				-- level pips
				local pips = UIKit.Frame(r, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -186, 0, 14), Size = UDim2.fromOffset(100, 18), BackgroundTransparency = 1, ZIndex = 14 })
				local pl = Instance.new("UIListLayout")
				pl.FillDirection = Enum.FillDirection.Horizontal
				pl.HorizontalAlignment = Enum.HorizontalAlignment.Right
				pl.SortOrder = Enum.SortOrder.LayoutOrder
				pl.Padding = UDim.new(0, 4)
				pl.Parent = pips
				for k = 1, maxLv do
					local pip = UIKit.Frame(pips, { LayoutOrder = k, Size = UDim2.fromOffset(16, 16), BackgroundColor3 = if k <= lv then rgb(230, 90, 200) else rgb(205, 195, 225), ZIndex = 15 })
					UIKit.Corner(pip, 8)
					UIKit.StrokeOn(pip, 2)
				end
				local now, nextText = effect(pw, lv), if cost then effect(pw, lv + 1) else nil
				local line = if nextText then string.format('<b>%s</b>  →  <font color="#A23CC8"><b>%s</b></font>  %s', now, nextText, WHAT[pw.Id] or "") else string.format("<b>%s</b>  %s", now, WHAT[pw.Id] or "")
				local desc = darkText(r, line, { Position = UDim2.fromOffset(94, 42), Size = UDim2.new(1, -286, 0, 42), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextColor3 = rgb(70, 70, 110), ZIndex = 14 })
				fit(desc, 19, 9)
				local b
				if cost then
					b = priceButton(r, F(cost), if have >= cost then C.Purple else C.Grey, V2_ICONS.Pearl, Vector2.new(170, 60), function()
						request("BuyPower", pw.Id)
					end)
				elseif pw.Id == "AutoBuy" then
					b = priceButton(r, if d.autoBuy then "ON" else "OFF", if d.autoBuy then C.Green else C.Red, nil, Vector2.new(170, 60), function()
						request("ToggleAutoBuy")
					end)
				else
					b = priceButton(r, "MAX", C.Yellow, nil, Vector2.new(170, 60), function() end)
				end
				setZ(b, 14)
			end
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
	local quiet = reason == "Aquarium" or reason == "Income" or reason == "Conveyor sold a fish" or reason:match("^Sold %d+ fish") ~= nil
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
				arrow.Visible = false -- the 3D guide arrow (GoalGuide) marks the next pad now
				tag.Enabled = not pad:GetAttribute("Guided")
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
	if d.v2 then
		incomeRow.Visible = true
		incomeLabel.Text = string.format("+%s/s  • ", FishLogic.Money(math.floor(tonumber(d.income) or 0)))
		pearlCountLabel.Text = FishLogic.Format(tonumber(d.pearls) or 0)
		moneyLabel.Size = UDim2.new(1, -64, 0, 32)
		moneyLabel.Position = UDim2.fromOffset(56, 4)
		if badges.Upgrades then
			local can = false
			for _, u in d.upgrades or {} do
				if d.money >= u.Cost then can = true break end
			end
			badges.Upgrades.Visible = can
		end
		if badges.Pearls then -- a power you can buy right now
			local have, can = tonumber(d.pearls) or 0, false
			for _, pw in GameConfig.V2.Powers do
				local cost = pw.Costs[(tonumber((d.powers or {})[pw.Id]) or 0) + 1]
				if cost and have >= cost then can = true break end
			end
			badges.Pearls.Visible = can
		end
	end
	luckValue.Text=tostring(math.round(d.luck*100)/100).."×"
	cashValue.Text=(if d.mult >= 1000 then FishLogic.Format(d.mult) else tostring(math.round(d.mult*100)/100)).."×" -- Pearls can push this very high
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
	local b: any = nextId and GameConfig.ButtonById[nextId]
	local guideUp = false -- V2: the pick is an Upgrades-panel upgrade (no pad, no arrow)
	if d.v2 then
		local g, up = GameConfig.GuideNext(d)
		nextId, b, guideUp = g and g.Id, g, up
		if guideUp and badges.Upgrades then badges.Upgrades.Visible = true end
	end
	if d.plot == 0 then
		goal.Text = "Walk onto a free 128 × 128 plot to claim it"
	elseif hasBelt and nextId == "CrewHire" and b then
		local action = if d.money >= b.Cost then "Follow the green arrow • Hire Dock Crew"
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
		local action = if guideUp then (if ready then "Open Upgrades" else "Save for • Upgrades") elseif b.Id=="BeltAuto" then "Optional" elseif not ready and count == 0 then "Go fishing • Save for" elseif not ready then "Save for" elseif b.Id=="SellStand" then "Right wing" else "Follow the green arrow"
		local cost = if b.Cost==0 then "FREE" else FishLogic.Money(b.Cost)
		goal.Text = string.format('%s • %s  <font color="#%s">%s</font>',action,offerName(b),if ready then "72F6FF" else "FFD860",cost)




	else
		if d.rebirthReady and d.v2 then
			goal.Text = string.format("🌟 Open Rebirth for +%s Pearls", FishLogic.Format(tonumber(d.pearlsNext) or 0))
		elseif d.rebirthReady then
			goal.Text = "🌟 Open Rebirth for x" .. tostring(1 + (d.rebirths + 1) * GameConfig.Rebirth.MoneyBonusPerRebirth) .. " money"
		else
			goal.Text = "🏠 More coming soon"
		end
	end
	if feed ~= nil then
		goal.Text ..= if feed then " • Auto-feed ON" else " • Auto-feed OFF"
	end
	refreshGrandpa(d)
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
