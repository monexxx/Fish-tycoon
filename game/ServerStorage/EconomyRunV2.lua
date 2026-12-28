-- EconomyV2 pricing run (economy worker). Prices the draft tables, checks list ratios, then runs the sim.
-- Usage: return require(game.ServerStorage.EconomyRunV2:Clone())({ ...overrides })
return function(o)
	o = o or {}
	local SS = game.ServerStorage
	local V2 = o.V2 or require(SS.EconomyV2Draft:Clone())
	local forward = require(SS.EconomyPricerV2:Clone())
	local sim = require(SS.EconomySimV2:Clone())
	local GC = require(game.ReplicatedStorage.GameConfig)
	local FL = require(game.ReplicatedStorage.FishLogic:Clone())
	local function round(x)
		if x < 10 then return math.max(1, math.floor(x + .5)) end
		local e = 10 ^ math.floor(math.log10(x))
		local m = x / e
		for _, s in {1, 1.2, 1.5, 2, 2.5, 3, 4, 5, 6, 7.5, 8, 10} do if m <= s * 1.1 then return s * e end end
		return 10 * e
	end
	local pond, river = V2.Islands[1], V2.Islands[2]
	if not o.V2 then
		local skip = {Kit_Counter=true, Kit_DryingRack=true, Kit_FilletLine=true, Kit_PackLine=true, Kit_CoolerLine=true, Kit_LifeRing=true}
		for _, b in GC.Buttons do
			if b.Id:sub(1,4) == "Kit_" and not skip[b.Id] and b.Cost > 0 then table.insert(pond.Build, {Id=b.Id, Cost=b.Cost, FixedCost=b.Cost}) end
		end
		for _, b in GC.RiverButtons do if not b.Extra then table.insert(river.Build, {Id=b.Id, Name=b.Id, Cost=0}) end end
	end
	local P = {
		Payback = o.Payback or function(isl, t) if isl == 1 then return 40 + t * 0.08 else return 300 + t * 0.1 end end,
		BuildSeconds = o.BuildSeconds or 20, Eager = 25, ChartSeconds = o.ChartSeconds or 180, Round = round, Fmt = FL.Format,
		Clamp = o.Clamp == nil and {5, 15} or o.Clamp,
	}
	local out = {}
	if not o.V2 then
		table.insert(out, forward(V2, P))
	end
	local bad = {}
	for _, isl in V2.Islands do
		local lists = {}
		for _, s in isl.Sources do for _, l in s.Lists do table.insert(lists, l) end end
		if isl.Boost then table.insert(lists, isl.Boost) end
		for _, l in lists do for k = 2, #l.Levels do
			local r = l.Levels[k].Cost / l.Levels[k-1].Cost
			if r < 4.9 or r > 15.1 then table.insert(bad, string.format("%s %s x%.1f", l.Id, l.Levels[k].Id, r)) end
		end end
	end
	table.insert(out, "ratio issues: " .. table.concat(bad, "; "))
	V2.Fmt = FL.Format
	V2.Pearls = o.Pearls or function(e) return math.floor(10 * (e / 1e8) ^ (1/3)) end
	local r = sim(V2, { Hours = o.Hours or 3, Verbose = o.Verbose or false, GlobalMult = o.GlobalMult })
	table.insert(out, "--- sim (greedy payback player) ---\n" .. r.Text)
	_G.V2Priced = V2
	return table.concat(out, "\n"), V2, r
end
