--!strict
-- AdminClient: the owner-only testing panel (🛠️ button or F2). Only built when the server
-- marks this player as an admin; every button is checked again on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
if not player:GetAttribute("IsAdmin") then
	player:GetAttributeChangedSignal("IsAdmin"):Wait()
end
if not player:GetAttribute("IsAdmin") then
	return
end

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Client = ReplicatedStorage:WaitForChild("Client")
local UIKit = require(Client:WaitForChild("UIKit"))
local ClientState = require(Client:WaitForChild("ClientState"))
local C = UIKit.Colors

local screen = Instance.new("ScreenGui")
screen.Name = "AdminUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 20
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = player:WaitForChild("PlayerGui")
UIKit.AutoScale(screen)

local function send(cmd: string, value: any?)
	task.spawn(function()
		local ok, msg = ClientState.Request("Admin", { cmd = cmd, value = value })
		if msg then
			local label = UIKit.Label(screen, msg, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(560, 32), TextColor3 = if ok then Color3.fromRGB(150, 255, 150) else Color3.fromRGB(255, 130, 120), ZIndex = 60 })
			task.delay(2.2, function()
				label:Destroy()
			end)
		end
	end)
end

-- open button (top right)
local openButton = UIKit.Button(screen, "🛠️", C.Grey, { Name = "AdminButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 70), Size = UDim2.fromOffset(56, 56) })

local panel = UIKit.Frame(screen, { Name = "AdminPanel", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 134), Size = UDim2.fromOffset(470, 560), BackgroundColor3 = Color3.fromRGB(25, 30, 45), BackgroundTransparency = 0.08, Visible = false, ZIndex = 50 })
UIKit.Corner(panel, 14)
UIKit.StrokeOn(panel, 3)
UIKit.Label(panel, "🛠️ ADMIN (only you see this)", { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 6), ZIndex = 51 })
local scroller = UIKit.Scroller(panel, { Position = UDim2.fromOffset(8, 42), Size = UDim2.new(1, -16, 1, -50), ZIndex = 51 })
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = scroller

local order = 0
local function section(title: string, cellW: number?): Frame
	order += 1
	UIKit.Label(scroller, title, { Size = UDim2.new(1, -10, 0, 24), LayoutOrder = order, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52 })
	order += 1
	local holder = UIKit.Frame(scroller, { Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 52 })
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(cellW or 102, 34)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = holder
	return holder
end

local function button(parent: Instance, text: string, color: any, onClick: () -> ()): (TextButton, TextLabel)
	local b, l = UIKit.Button(parent, text, color, { Name = "Admin_" .. text:gsub("[^%w]", ""), ZIndex = 53 })
	l.ZIndex = 54
	b.Activated:Connect(onClick)
	return b, l
end

local function data(): any
	return ClientState.Data
end

-- Money
local money = section("💰 Money")
for _, v in { { "+$1K", 1e3 }, { "+$1M", 1e6 }, { "+$1B", 1e9 }, { "+$1T", 1e12 } } do
	button(money, v[1], C.Green, function()
		send("AddMoney", v[2])
	end)
end
button(money, "Set $0", C.Red, function()
	send("SetMoney", 0)
end)

-- Rebirths
local reb = section("🌟 Rebirths (unlock rebirth rewards)")
for _, v in { -1, 1 } do
	button(reb, if v > 0 then "Rebirths +1" else "Rebirths -1", C.Purple, function()
		local d = data()
		send("SetRebirths", (d and d.rebirths or 0) + v)
	end)
end
for _, v in { 0, 1, 3, 5, 10 } do
	button(reb, "Set " .. v, C.Purple, function()
		send("SetRebirths", v)
	end)
end

-- Tycoon
local ty = section("🏗️ Tycoon", 150)
button(ty, "Unlock all", C.Green, function()
	send("UnlockAll")
end)
button(ty, "Reset plot", C.Red, function()
	send("ResetPlot")
end)
button(ty, "All cosmetics", C.Blue, function()
	send("AllCosmetics")
end)

-- Rods
local rods = section("🎣 Give rod", 150)
for _, r in GameConfig.Rods do
	button(rods, r.Name, C.Blue, function()
		send("GiveRod", r.Id)
	end)
end

-- Fish
local fishWater = 1
local fishHead = section("🐟 Give fish (plays the catch pop-up)", 150)
local waterLabel: TextLabel
button(fishHead, "◀ Water", C.Grey, function()
	fishWater = (fishWater - 2) % #GameConfig.Waters + 1
	waterLabel.Text = GameConfig.Waters[fishWater].Name
end)
_, waterLabel = button(fishHead, GameConfig.Waters[1].Name, C.Grey, function() end)
button(fishHead, "Water ▶", C.Grey, function()
	fishWater = fishWater % #GameConfig.Waters + 1
	waterLabel.Text = GameConfig.Waters[fishWater].Name
end)
local fish = section("Rarity", 150)
for tier, r in GameConfig.Rarities do
	local b = button(fish, r.Name, C.Grey, function()
		send("GiveFish", { water = GameConfig.Waters[fishWater].Id, tier = tier })
	end)
	b.BackgroundColor3 = r.Color
end
button(fish, "Empty backpack", C.Red, function()
	send("ClearBackpack")
end)

-- Boosts
local boosts = section("⚡ Boosts & testing", 150)
button(boosts, "Instant bites", C.Yellow, function()
	send("InstantBites")
end)
button(boosts, "Luck potion", C.Green, function()
	send("Potion")
end)
button(boosts, "Flag boost", C.Green, function()
	send("FlagBoost")
end)
button(boosts, "Reset flag", C.Red, function()
	send("ResetFlag")
end)

-- Night fishing (Server.Night): shared clock for the whole server
local night = section("🌙 Night", 150)
button(night, "Skip to night", C.Purple, function()
	send("NightSkip", "night")
end)
button(night, "Skip to day", C.Yellow, function()
	send("NightSkip", "day")
end)
button(night, "Skip to dusk", C.Grey, function()
	send("NightSkip", "dusk")
end)
button(night, "Night fish", C.Blue, function()
	send("GiveNightFish")
end)
button(night, "Only night fish", C.Grey, function()
	send("NightFishOnly")
end)

-- Pearls (EconomyV2)
if GameConfig.EconomyV2 then
	local pearls = section("🦪 Pearls & powers")
	for _, v in { { "+10", 10 }, { "+100", 100 }, { "+10K", 1e4 }, { "+1M", 1e6 } } do
		button(pearls, v[1] .. " 🦪", C.Blue, function()
			send("AddPearls", v[2])
		end)
	end
	button(pearls, "Set 1T 🦪", C.Purple, function()
		send("SetPearls", 1e12)
	end)
	local ptest = section("Pearl tests", 150)
	button(ptest, "Reset Pearls+powers", C.Red, function()
		send("ResetPearls")
	end)
	button(ptest, "Test rebirth", C.Yellow, function()
		send("TestRebirth")
	end)
	button(ptest, "Offline 1 h", C.Green, function()
		send("SimulateOffline", 1)
	end)
	button(ptest, "Offline 4 h", C.Green, function()
		send("SimulateOffline", 4)
	end)
end

-- Angler Trophies (22 Dec): commands registered by Server.Trophies through Admin.Register (same admin check)
if require(ReplicatedStorage:WaitForChild("TrophyConfig")).Enabled then
	local TrophyConfig = require(ReplicatedStorage:WaitForChild("TrophyConfig"))
	local tt = section("🏆 Give trophy", 150)
	button(tt, "Next closest", C.Yellow, function()
		send("GiveTrophy", "next")
	end)
	button(tt, "Reset trophies", C.Red, function()
		send("ResetTrophies")
	end)
	button(tt, "Trophy offline 4 h", C.Green, function()
		send("TrophyOffline", 4)
	end)
	for _, t in TrophyConfig.List do
		local b = button(tt, t.Name, C.Grey, function()
			send("GiveTrophy", t.Id)
		end)
		b.Name = "Admin_Trophy_" .. t.Id
		local g = b:FindFirstChildOfClass("UIGradient")
		if g then
			local tier = TrophyConfig.Tiers[t.Tier]
			g.Color = ColorSequence.new(tier.Color, tier.Dark)
		end
	end
end

-- Teleport
local tp = section("🌊 Teleport (ignores locks)", 150)
for _, w in GameConfig.Waters do
	button(tp, w.Emoji .. " " .. w.Name, C.Blue, function()
		send("Teleport", w.Id)
	end)
end

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		UIKit.Pop(panel, 0.7, 0.2)
	end
end
openButton.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.F2 then
		toggle()
	end
end)
