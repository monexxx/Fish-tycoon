--!strict
-- EconomyV2 (server, live 22 Dec): the passive income ticker, Pearl rebirth, Pearl powers,
-- Upgrades-panel purchases (V2 levels that have no pad), Offline Cash and Auto-Buy.
-- Maths: ReplicatedStorage.Economy. Tables: GameConfig.V2. Plan: Fish-tycoon/economy/V2_PLAN.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Economy = require(ReplicatedStorage:WaitForChild("Economy"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Fishing = require(script.Parent:WaitForChild("Fishing"))
local Plots = require(script.Parent:WaitForChild("Plots"))
local RiverRooms = require(script.Parent:WaitForChild("RiverRooms"))

local V2: any = GameConfig.V2
local EconomyV2 = {}

local carry: { [Player]: number } = {} -- fractions of a dollar between ticks
local lastAction: { [Player]: number } = {} -- per-player cooldown for the panel remotes

-- x-multiplier text for toasts: 2 decimals while small, big-number style (1.23K, 4.5M...) once huge
local function multText(m: number): string
	if m >= 1000 then
		return FishLogic.Format(m)
	end
	return tostring(math.round(m * 100) / 100)
end
EconomyV2.MultText = multText

local function cooldown(player: Player, seconds: number): boolean
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < seconds then
		return false
	end
	lastAction[player] = now
	return true
end

-- $/s the player earns right now (sources x Pearls x passes)
function EconomyV2.IncomePerSecond(player: Player): number
	local d = Data.Get(player)
	if not d or not Economy.Enabled() then
		return 0
	end
	return Economy.PlayerIncome(d) * Data.MoneyMult(player)
end

-- Buy a V2 level/unlock that has no pad (Upgrades panel). Pads go through Plots.TryBuy.
function EconomyV2.BuyUpgrade(player: Player, id: any): (boolean, string?)
	local d = Data.Get(player)
	if not d or not Economy.Enabled() or type(id) ~= "string" or #id > 40 then
		return false, nil
	end
	local e = Economy.Find(id)
	if not e or GameConfig.ButtonById[id] then
		return false, nil -- unknown, or it has a pad on the plot
	end
	if not Plots.GetPlot(player) then
		return false, "Claim a plot first!"
	end
	if GameConfig.V2Gate(id, d.buttons) ~= true then
		return false, "Not available yet"
	end
	local cost = e.Def.Cost :: number
	if not Data.Spend(player, cost) then
		return false, string.format("Need %s more for %s", FishLogic.Money(cost - d.money), e.Def.Name)
	end
	d.buttons[id] = true
	Data.Changed(player)
	Net.Events.Effect:FireClient(player, "Purchase")
	return true, "⬆️ " .. e.Def.Name .. "!"
end

-- "Buy all cheap" (23 Dec, guide worker): the Upgrades-panel leftovers (GameConfig.GuideCheapUpgrades, worked out here
-- from the server's own data), each bought through EconomyV2.BuyUpgrade (same checks + Data.Spend), cheapest first.
function EconomyV2.BuyCheapUpgrades(player: Player): (boolean, string?)
	local d = Data.Get(player)
	if not d or not Economy.Enabled() then
		return false, nil
	end
	local ids = (GameConfig :: any).GuideCheapUpgrades({ buttons = d.buttons, money = d.money, income = EconomyV2.IncomePerSecond(player) })
	if #ids == 0 then
		return false, "No cheap upgrades right now"
	end
	local n = 0
	for _, id in ids do
		local ok = EconomyV2.BuyUpgrade(player, id)
		if not ok then break end
		n += 1
	end
	if n == 0 then
		return false, "Not enough cash"
	end
	return true, string.format("⬆️ Bought %d cheap upgrade%s!", n, if n == 1 then "" else "s")
end

function EconomyV2.BuyPower(player: Player, id: any): (boolean, string?)
	local d = Data.Get(player) :: any
	if not d or not Economy.Enabled() or type(id) ~= "string" then
		return false, nil
	end
	local p = Economy.Power(id)
	if not p then
		return false, nil
	end
	local cost = Economy.PowerCost(d, id)
	if not cost then
		return false, p.Name .. " is maxed!"
	end
	if d.pearls < cost then
		return false, string.format("Need %s more Pearls", FishLogic.Format(cost - d.pearls))
	end
	d.pearls -= cost
	d.powers[id] = Economy.PowerLevel(d, id) + 1
	if id == "AutoBuy" then
		d.autoBuy = true
	end
	if id == "Luck" then
		Fishing.GiveRod(player) -- refresh luck shown on the rod
	end
	Data.Changed(player)
	Net.Events.Effect:FireClient(player, "Purchase")
	return true, string.format("🦪 %s level %d!", p.Name, d.powers[id])
end

-- Rebirth (V2): this run's cash becomes Pearls; money and the run's businesses reset. Pearls and powers stay.
-- `force` (admin test only, from Server.Admin) skips the River goal check.
function EconomyV2.Rebirth(player: Player, force: boolean?): (boolean, string?)
	local d = Data.Get(player) :: any
	if not d then
		return false, nil
	end
	if not force and not GameConfig.RebirthReady(d.buttons) then
		return false, "Build your pier, get the Bamboo Rod and unlock River!"
	end
	local gain = Economy.Pearls(d.runEarned)
	if gain < 1 then
		return false, "Earn more cash this run to get Pearls!"
	end
	local big = Economy.IsBigGain(gain, d.pearlsLife)
	Fishing.Cancel(player, nil)
	d.pearls += gain
	d.pearlsLife += gain
	d.rebirths += 1 -- still counted: rebirth reward rods / waters are gated on it
	d.runEarned = 0
	local hs = Economy.PowerLevel(d, "HeadStart")
	d.money = math.max(V2.StartMoney or 0, if hs > 0 then Economy.Power("HeadStart").Money[hs] else 0)
	d.buttons = {}
	for _, isl in V2.Islands do
		if isl.Chart then
			d.waters[isl.Id] = nil -- V2 charts are part of the run
		end
	end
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
	carry[player] = 0
	Fishing.GiveRod(player)
	Plots.Rebuild(player)
	Plots.Travel(player, "Home")
	Data.Changed(player)
	Net.Events.Effect:FireClient(player, "Rebirth")
	return true, string.format("🌟 Rebirth! +%s Pearls%s  Cash bonus now x%s", FishLogic.Format(gain), if big then " • " .. V2.Pearls.BigGainText else "",
		multText(Economy.PearlMult(d.pearlsLife)))
end

-- Auto-Buy power: every 2 s buys the cheapest affordable V2 upgrade (pad or panel)
local function autoBuy(player: Player)
	local d = Data.Get(player) :: any
	if not d or not d.autoBuy or Economy.PowerLevel(d, "AutoBuy") < 1 or not Plots.GetPlot(player) then
		return
	end
	local best: { id: string, cost: number, pad: boolean }? = nil
	local function consider(id: string, cost: number, pad: boolean)
		if cost <= d.money and (GameConfig :: any).V2Find[id] and (not best or cost < best.cost) then
			best = { id = id, cost = cost, pad = pad }
		end
	end
	for _, b in GameConfig.VisibleButtons(d.buttons, d.rebirths) do
		consider(b.Id, b.Cost, true)
	end
	if Plots.GetRiverPlot(player) then
		for _, b in GameConfig.RiverVisible(d.buttons) do
			consider(b.Id, b.Cost, true)
		end
	end
	for _, u in Economy.PanelUpgrades(d.buttons) do
		consider(u.Id, u.Cost, false)
	end
	local pick = best :: any
	if pick then
		if pick.pad then
			Plots.TryBuy(player, pick.id)
		else
			local ok, msg = EconomyV2.BuyUpgrade(player, pick.id)
			if ok and msg then
				Net.Toast(player, "🤖 Auto-Buy: " .. msg, "success")
			end
		end
	end
end

local function onLoaded(player: Player, d: any): number
	if not Economy.Enabled() then
		return 0
	end
	-- Offline Cash power: a share of income for the time away (max MaxHours)
	local lv = Economy.PowerLevel(d, "OfflineCash")
	local last = tonumber(d.lastOnline) or 0
	if lv > 0 and last > 0 then
		local p = Economy.Power("OfflineCash")
		local secs = math.clamp(os.time() - last, 0, p.MaxHours * 3600)
		local amount = math.floor(EconomyV2.IncomePerSecond(player) * p.Per * lv * secs)
		if amount > 0 then
			Data.AddMoney(player, amount, "Offline Cash")
			Net.Toast(player, string.format("🌙 Offline Cash: +%s while you were away", FishLogic.Money(amount)), "success")
			return amount
		end
	end
	return 0
end

-- Admin test hook (Server.Admin only): run the join-time Offline Cash payout as if away `seconds`.
function EconomyV2.AdminOffline(player: Player, seconds: number): number
	local d = Data.Get(player) :: any
	if not d then
		return 0
	end
	d.lastOnline = os.time() - seconds
	return onLoaded(player, d)
end

function EconomyV2.Start()
	Net.Handle("BuyUpgrade", function(player, id)
		if not cooldown(player, 0.2) then
			return false, nil
		end
		return EconomyV2.BuyUpgrade(player, id)
	end)
	Net.Handle("BuyCheapUpgrades", function(player)
		if not cooldown(player, 1) then
			return false, nil
		end
		return EconomyV2.BuyCheapUpgrades(player)
	end)
	Net.Handle("BuyPower", function(player, id)
		if not cooldown(player, 0.3) then
			return false, nil
		end
		return EconomyV2.BuyPower(player, id)
	end)
	Net.Handle("ToggleAutoBuy", function(player)
		local d = Data.Get(player) :: any
		if not d or not cooldown(player, 0.3) then
			return false, nil
		end
		if Economy.PowerLevel(d, "AutoBuy") < 1 then
			return false, "Unlock the Auto-Buy power first!"
		end
		d.autoBuy = not d.autoBuy
		Data.Changed(player)
		return true, if d.autoBuy then "🤖 Auto-Buy ON" else "🤖 Auto-Buy OFF"
	end)
	Data.Loaded:Connect(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		carry[player] = nil
		lastAction[player] = nil
	end)
	-- the income ticker: once a second, every player with a plot earns their whole $/s
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(1)
			tick += 1
			if not Economy.Enabled() then
				continue
			end
			for _, player in Players:GetPlayers() do
				if Data.IsLoaded(player) and Plots.GetPlot(player) then
					local ok, err = pcall(function()
						-- + the Lookout's rare-school swing (x1 / x2 around its x1.25 average; 0 without the Lookout)
						local total = math.max(0, EconomyV2.IncomePerSecond(player) + RiverRooms.EventDelta(player)) + (carry[player] or 0)
						local whole = math.floor(total)
						carry[player] = total - whole
						if whole > 0 then
							Data.AddMoney(player, whole, "Income")
						end
						if tick % 2 == 0 then
							autoBuy(player)
						end
					end)
					if not ok then
						warn("[EconomyV2] " .. tostring(err))
					end
				end
			end
		end
	end)
end

return EconomyV2
