--!strict
-- Shop: Robux gamepasses + developer products (ProcessReceipt), codes, daily chest,
-- luck potion timer, rebirth and the leaderboards.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Fishing = require(script.Parent:WaitForChild("Fishing"))
local Plots = require(script.Parent:WaitForChild("Plots"))
local Economy = require(ReplicatedStorage:WaitForChild("Economy"))
local EconomyV2 = require(script.Parent:WaitForChild("EconomyV2"))

local Shop = {}

local passByKey: { [string]: any } = {}
local passById: { [number]: any } = {}
for _, p in GameConfig.GamePasses do
	passByKey[p.Key] = p
	if p.Id ~= 0 then
		passById[p.Id] = p
	end
end
local productByKey: { [string]: any } = {}
local productById: { [number]: any } = {}
for _, p in GameConfig.DevProducts do
	productByKey[p.Key] = p
	if p.Id ~= 0 then
		productById[p.Id] = p
	end
end

-- Money scaled to how far the player has progressed (best water)
local function scaledMoney(player: Player, base: number): number
	return math.floor(base * math.pow(4, Data.BestWaterIndex(player) - 1))
end

local function applyPass(player: Player, key: string)
	local rt = Data.Runtime(player)
	if not rt then
		return
	end
	rt.passes[key] = true
	if key == "VIP" then
		player:SetAttribute("VIP", true)
		Plots.Rebuild(player) -- golden dock
	end
	Data.Changed(player)
end

-- Check gamepass ownership on join
local function checkPasses(player: Player)
	for _, p in GameConfig.GamePasses do
		if p.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, p.Id)
			end)
			if ok and owns then
				applyPass(player, p.Key)
			end
		end
	end
end

Net.Handle("BuyPass", function(player, key)
	local p = type(key) == "string" and passByKey[key] or nil
	if not p then
		return false, nil
	end
	if p.Id == 0 then
		return false, "Coming soon!"
	end
	if Data.HasPass(player, p.Key) then
		return false, "You already own this!"
	end
	MarketplaceService:PromptGamePassPurchase(player, p.Id)
	return true, nil
end)

Net.Handle("BuyProduct", function(player, key)
	local p = type(key) == "string" and productByKey[key] or nil
	if not p then
		return false, nil
	end
	if p.Id == 0 then
		return false, "Coming soon!"
	end
	MarketplaceService:PromptProductPurchase(player, p.Id)
	return true, nil
end)

-- Developer product receipts. Grants once per PurchaseId (stored in the save),
-- and only says "granted" after the grant is in the player's data.
local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local d = Data.Get(player)
	if not d then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if table.find(d.receipts, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local product = productById[receipt.ProductId]
	if not product then
		warn("[Shop] Unknown product id " .. tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if product.PotionSeconds then
		d.potion += product.PotionSeconds
		Net.Toast(player, "🧪 Luck Potion active! 2x luck.", "success")
	end
	if product.Money then
		Data.AddMoney(player, scaledMoney(player, product.Money), product.Name)
	end
	table.insert(d.receipts, purchaseId)
	while #d.receipts > 50 do
		table.remove(d.receipts, 1)
	end
	Data.Changed(player)
	Net.Events.Effect:FireClient(player, "Purchase")
	local saved = Data.Save(player, false)
	if not saved then
		-- The grant is in memory with its PurchaseId, so a retry will not grant twice.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
-- Studio tests call this through the test hook (MarketplaceService.ProcessReceipt can't be read back).
Shop.ProcessReceipt = processReceipt

---------------------------------------------------------------------
-- Codes, daily chest
---------------------------------------------------------------------
Net.Handle("Redeem", function(player, code)
	local d = Data.Get(player)
	if not d or type(code) ~= "string" or #code > 30 then
		return false, "Invalid code"
	end
	local key = string.upper((string.gsub(code, "%s", "")))
	local reward = GameConfig.Codes[key]
	if not reward then
		return false, "That code doesn't exist"
	end
	if d.codes[key] then
		return false, "You already used this code"
	end
	d.codes[key] = true
	if reward.Money then
		Data.AddMoney(player, reward.Money, "Code " .. key)
	end
	if reward.PotionSeconds then
		d.potion += reward.PotionSeconds
	end
	Data.Changed(player)
	Net.Events.Effect:FireClient(player, "Purchase")
	return true, "Code redeemed!"
end)

local function openDaily(player: Player)
	local d = Data.Get(player)
	if not d then
		return
	end
	local left = d.lastDaily + GameConfig.Daily.Cooldown - os.time()
	if left > 0 then
		Net.Toast(player, string.format("🎁 Next chest in %dh %dm", left // 3600, (left % 3600) // 60), "error")
		return
	end
	d.lastDaily = os.time()
	local money = scaledMoney(player, GameConfig.Daily.Money)
	d.potion += GameConfig.Daily.PotionSeconds
	Data.AddMoney(player, money, "Daily Chest")
	Net.Toast(player, string.format("🎁 Daily Chest: %s + 5 min Luck Potion!", FishLogic.Money(money)), "success")
	Net.Events.Effect:FireClient(player, "Purchase")
end

---------------------------------------------------------------------
-- Rebirth: resets plot, money, rods and fish; keeps the index; +50% money forever
---------------------------------------------------------------------
Net.Handle("Rebirth", function(player)
	if Economy.Enabled() then
		return EconomyV2.Rebirth(player) -- V2: this run's cash becomes Pearls
	end
	local d = Data.Get(player)
	if not d then
		return false, nil
	end
	if not GameConfig.RebirthReady(d.buttons) then
		return false, "Build your pier, get the Bamboo Rod and unlock River!"
	end
	Fishing.Cancel(player, nil)
	d.rebirths += 1
	d.money = 0
	d.buttons = {}
	if not GameConfig.WaterTravel.KeepOnRebirth then
		d.waters = {}
	end
	d.rods = { Broken = true }
	d.rod = "Broken"
	d.backpack = {}
	d.stall = {}
	d.tanks = {}
	for _, tank in GameConfig.Tanks do
		d.tanks[tank.Id] = {}
	end
	Fishing.GiveRod(player)
	Plots.Rebuild(player)
	Plots.Travel(player, "Home")
	Data.Changed(player)
	Net.Events.Effect:FireClient(player, "Rebirth")
	return true, string.format("🌟 Rebirth %d! You now earn %s money.", d.rebirths, "x" .. EconomyV2.MultText(Data.MoneyMult(player)))
end)

---------------------------------------------------------------------
-- Leaderboards (OrderedDataStore; only work in a published game)
---------------------------------------------------------------------
local boards: { { store: OrderedDataStore?, model: string, field: string, format: (number) -> string } } = {}

local function setupBoards()
	local enabled = game.PlaceId ~= 0
	local moneyStore, fishStore = nil, nil
	if enabled then
		pcall(function()
			moneyStore = DataStoreService:GetOrderedDataStore(GameConfig.LeaderboardMoneyStore)
			fishStore = DataStoreService:GetOrderedDataStore(GameConfig.LeaderboardFishStore)
		end)
	end
	boards = {
		{ store = moneyStore, model = "MoneyBoard", field = "earned", format = function(v)
			return FishLogic.Money(v)
		end },
		{ store = fishStore, model = "FishBoard", field = "biggest", format = function(v)
			return FishLogic.FormatWeight(v / 100)
		end },
	}
end

local function boardList(modelName: string): Frame?
	local plaza = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Plaza")
	local board = plaza and plaza:FindFirstChild(modelName)
	local panel = board and board:FindFirstChild("Panel")
	local gui = panel and panel:FindFirstChild("BoardGui")
	return gui and gui:FindFirstChild("List") :: Frame?
end

local function drawBoard(list: Frame, rows: { { name: string, value: string } }, emptyText: string)
	list:ClearAllChildren()
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.01, 0)
	layout.Parent = list
	if #rows == 0 then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 0.2)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 248, 230)
		t.Text = emptyText
		t.Parent = list
		return
	end
	for i, row in rows do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = i % 2 == 0 and 1 or 0.85
		t.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		t.Size = UDim2.fromScale(1, 0.089)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = i == 1 and Color3.fromRGB(255, 215, 80) or Color3.fromRGB(255, 248, 230)
		t.Text = string.format("  #%d  %s  -  %s", i, row.name, row.value)
		t.LayoutOrder = i
		t.Parent = list
	end
end

local nameCache: { [number]: string } = {}
local function nameFor(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and name then name else "Player"
	nameCache[userId] = result
	return result
end

local boardsWarned = false
local function updateBoards()
	for _, b in boards do
		local list = boardList(b.model)
		if not list then
			continue
		end
		if not b.store then
			drawBoard(list, {}, "Publish the game to see the top players!")
			continue
		end
		-- write the scores of everyone in this server (never from a Studio test save)
		local testKey = game:GetService("RunService"):IsStudio() and game:GetService("ServerStorage"):GetAttribute("StudioSaveKeySuffix")
		for _, p in if testKey then {} else Players:GetPlayers() do
			local d = Data.Get(p)
			if d then
				local value = if b.field == "earned" then math.floor(d.earned) else math.floor(d.biggest * 100)
				local wok, werr = pcall(function()
					(b.store :: OrderedDataStore):SetAsync("User_" .. p.UserId, value)
				end)
				if not wok and game:GetService("RunService"):IsStudio() then
					-- DataStores unavailable in Studio (API access off): skip quietly
					if not boardsWarned then
						boardsWarned = true
						warn("[Leaderboard] DataStores unavailable in Studio, boards disabled: " .. tostring(werr))
					end
					for _, other in boards do
						other.store = nil
					end
					break
				end
			end
		end
		if not b.store then
			continue
		end
		local ok, pages = pcall(function()
			return (b.store :: OrderedDataStore):GetSortedAsync(false, GameConfig.Leaderboard.TopCount)
		end)
		if ok and pages then
			local rows = {}
			for _, entry in pages:GetCurrentPage() do
				local userId = tonumber(string.match(entry.key, "%d+")) or 0
				table.insert(rows, { name = nameFor(userId), value = b.format(entry.value) })
			end
			drawBoard(list, rows, "No scores yet - go fishing!")
		end
	end
end

---------------------------------------------------------------------
function Shop.Start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local p = passById[passId]
		if purchased and p then
			applyPass(player, p.Key)
			Net.Toast(player, "Thanks for buying " .. p.Name .. "!", "success")
			Net.Events.Effect:FireClient(player, "Purchase")
		end
	end)
	Data.Loaded:Connect(function(player)
		checkPasses(player)
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
		if prompt.Name == "DailyPrompt" then
			openDaily(player)
		end
	end)

	-- luck potion countdown (only while online)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				local d = Data.Get(p)
				if d and d.potion > 0 then
					d.potion = math.max(0, d.potion - 1)
					if d.potion == 0 then
						Net.Toast(p, "🧪 Your Luck Potion wore off.", "info")
						Data.Changed(p)
					elseif d.potion % 15 == 0 then
						Data.Changed(p)
					end
				end
			end
		end
	end)

	setupBoards()
	task.spawn(function()
		task.wait(8)
		while true do
			local ok, err = pcall(updateBoards)
			if not ok then
				warn("[Shop] leaderboard update failed: " .. tostring(err))
			end
			task.wait(GameConfig.Leaderboard.RefreshSeconds)
		end
	end)
end

return Shop
