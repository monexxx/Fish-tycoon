--!strict
-- Economy: pure maths for the "crazy money" economy (GameConfig.V2). Shared by server and client.
-- Nothing here changes the game while GameConfig.EconomyV2 is false; callers must check Economy.Enabled().
-- `owned` is a player's d.buttons table (level / unlock ids are button ids).
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS:WaitForChild("GameConfig"))

local Economy = {}
local V2: any = GameConfig.V2

function Economy.Enabled(): boolean
	return GameConfig.EconomyV2 == true
end

-- product of the owned levels' Mult in one list
function Economy.ListMult(list: any, owned: { [string]: boolean }): number
	local m = 1
	for _, lv in list.Levels do
		if owned[lv.Id] then m *= lv.Mult end
	end
	return m
end

-- source id -> source (for Feeds: the Dock Crew also earns a share of the Conveyor + Packing income)
local sourceById: { [string]: any } = {}
for _, island in V2.Islands do
	for _, src in island.Sources do sourceById[src.Id] = src end
end

-- $/s of one source (0 until its Unlock is owned)
function Economy.SourceIncome(src: any, owned: { [string]: boolean }): number
	if not src.Unlocked and not owned[src.Unlock.Id] then
		return 0
	end
	if src.Needs and not owned[src.Needs] then -- e.g. Dock Fishers earn nothing until the Dock Crew is hired
		return 0
	end
	local m = src.Base
	for _, list in src.Lists do
		m *= Economy.ListMult(list, owned)
	end
	-- Feeds: + PerLevel x (hire + levels owned) x income of the fed sources, so every crew level adds a visible slice
	if src.Feeds then
		local n = 1
		for _, list in src.Lists do
			for _, lv in list.Levels do
				if owned[lv.Id] then n += 1 end
			end
		end
		local fed = 0
		for _, id in src.Feeds.From do
			local other = sourceById[id]
			if other and not other.Feeds then fed += Economy.SourceIncome(other, owned) end
		end
		m += src.Feeds.PerLevel * n * fed
	end
	return m
end

-- average $/s of one island (Boost events counted at their average)
function Economy.IslandIncome(island: any, owned: { [string]: boolean }): number
	local s = 0
	for _, src in island.Sources do
		s += Economy.SourceIncome(src, owned)
	end
	if island.Boost then
		s *= Economy.ListMult(island.Boost, owned)
	end
	return s
end

-- island is open when it has no chart or its chart is owned (d.buttons, or d.waters for waters)
function Economy.Income(owned: { [string]: boolean }, waters: { [string]: boolean }?): number
	local total = 0
	for _, island in V2.Islands do
		if not island.Chart or owned[island.Chart.Id] or (waters and waters[island.Id]) then
			total += Economy.IslandIncome(island, owned)
		end
	end
	return total
end

-- What the conveyor pays for a hand-caught fish, as a multiplier on its base value (replaces standRate under V2).
function Economy.FishSaleMult(owned: { [string]: boolean }): number
	local hand = V2.Islands[1].Sources[1]
	local m = GameConfig.Customers.PriceBonus
	for _, list in hand.Lists do
		if list.Kind == "Cash" then m *= Economy.ListMult(list, owned) end
	end
	return m
end

-- id -> level/unlock def (+ the list / source / island it belongs to)
local byId: { [string]: any } = {}
for _, island in V2.Islands do
	for _, src in island.Sources do
		if src.Unlock then byId[src.Unlock.Id] = { Def = src.Unlock, Source = src, Island = island } end
		for _, list in src.Lists do
			for i, lv in list.Levels do
				byId[lv.Id] = { Def = lv, List = list, Index = i, Source = src, Island = island }
			end
		end
	end
	if island.Boost then
		for i, lv in island.Boost.Levels do
			byId[lv.Id] = { Def = lv, List = island.Boost, Index = i, Island = island }
		end
	end
end
function Economy.Find(id: string): any
	return byId[id]
end

-- V2 price of a button id (levels, unlocks, River pieces, charts), or nil if V2 doesn't reprice it
function Economy.Cost(id: string): number?
	local e = byId[id]
	if e then return e.Def.Cost end
	for _, island in V2.Islands do
		if island.BuildCost and island.BuildCost[id] then return island.BuildCost[id] end
	end
	return V2.ChartPrices[id]
end

-- Can this level be bought now? (previous level of its list owned, its source unlocked, its After piece built)
function Economy.CanBuy(id: string, owned: { [string]: boolean }): boolean
	local e = byId[id]
	if not e or owned[id] then return false end
	if e.Def.After and not owned[e.Def.After] then return false end
	if e.List then
		if e.Index > 1 and not owned[e.List.Levels[e.Index - 1].Id] then return false end
		if e.Source and not e.Source.Unlocked and not owned[e.Source.Unlock.Id] then return false end
	end
	return true
end

-- POWERS (bought with Pearls). d.powers = { [powerId] = level }
local powerById: { [string]: any } = {}
for _, p in V2.Powers do powerById[p.Id] = p end
function Economy.Power(id: string): any
	return powerById[id]
end
function Economy.PowerLevel(d: any, id: string): number
	local lv = type(d.powers) == "table" and tonumber(d.powers[id]) or 0
	return math.clamp(math.floor(lv or 0), 0, #(powerById[id] and powerById[id].Costs or {}))
end
-- Pearls for the next level, or nil when maxed
function Economy.PowerCost(d: any, id: string): number?
	local p = powerById[id]
	if not p then return nil end
	return p.Costs[Economy.PowerLevel(d, id) + 1]
end

-- Whole $/s of a player before the money multiplier (Pearls / passes): every open island,
-- with Faster Crew speeding up the crew sources (Dock Crew + River Crew).
function Economy.PlayerIncome(d: any): number
	local owned, waters = d.buttons, d.waters
	local total = Economy.Income(owned, waters)
	local fast = Economy.PowerLevel(d, "FastCrew")
	if fast > 0 then
		local per = powerById.FastCrew.Per
		for _, island in V2.Islands do
			if not island.Chart or owned[island.Chart.Id] or (waters and waters[island.Id]) then
				local boost = if island.Boost then Economy.ListMult(island.Boost, owned) else 1
				for _, src in island.Sources do
					if src.Id == "Crew" or src.Id == "RiverCrew" then
						total += Economy.SourceIncome(src, owned) * boost * per * fast
					end
				end
			end
		end
	end
	return total
end

-- V2 levels/unlocks that have no pad on the plot (bought from the Upgrades panel) and can be bought now.
-- Generic: once an id gets a pad (a GameConfig.ButtonById entry) it leaves this list and is bought on its pad.
function Economy.PanelUpgrades(owned: { [string]: boolean }): { any }
	local out = {}
	for id, e in byId do
		if not GameConfig.ButtonById[id] and GameConfig.V2Gate(id, owned) == true then
			table.insert(out, { Id = id, Name = e.Def.Name, Cost = e.Def.Cost, Mult = e.Def.Mult, Source = if e.Source then e.Source.Name elseif e.List then e.List.Name else "", Kind = if e.List then e.List.Kind else "Unlock" })
		end
	end
	table.sort(out, function(a, b) return a.Cost < b.Cost or (a.Cost == b.Cost and a.Id < b.Id) end)
	return out
end

-- PEARLS
function Economy.Pearls(runEarned: number): number
	local p = V2.Pearls
	return math.floor(p.Scale * (math.max(runEarned, 0) / p.Unit) ^ p.Power)
end
function Economy.PearlMult(lifetimePearls: number): number
	return 1 + math.max(lifetimePearls, 0) * V2.Pearls.BonusEach
end
-- "That's a lot!" on the rebirth button
function Economy.IsBigGain(newPearls: number, lifetimePearls: number): boolean
	return newPearls >= math.max(1, lifetimePearls) * V2.Pearls.BigGainRatio
end

return Economy
