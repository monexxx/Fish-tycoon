-- EconomyV2 price helper (economy worker; copy of Fish-tycoon/economy/pricer_v2.luau). Never runs in game.
-- Forward pass: every upgrade costs (income it adds) x Payback(island, seconds on island), so all upgrades pay
-- back in the same time and a player buying the cheapest one is also buying the best one.
-- Builds: Pond uses its real kit prices; other islands cost income x BuildSeconds. Charts cost income x ChartSeconds.
local function forward(V2, P)
	local unlocked, level, built, open = {}, {}, {}, { true }
	local prev = {} -- list key -> last level cost (levels cost 5-15x the one before)
	local function clampTo(lk, c)
		local p = prev[lk]
		if p and P.Clamp then return math.clamp(c, p * P.Clamp[1], p * P.Clamp[2]) end
		return c
	end
	local money, t, islandStart = V2.StartMoney, 0, { 0 }
	local log = {}
	local function srcIncome(ii, si)
		local src = V2.Islands[ii].Sources[si]
		local key = ii .. ":" .. si
		if not (src.Unlocked or unlocked[key]) then return 0 end
		local m = src.Base
		for li, list in src.Lists do
			for i = 1, (level[key .. "/" .. li] or 0) do m *= list.Levels[i].Mult end
		end
		return m
	end
	local function income()
		local s = 0
		for ii, isl in V2.Islands do
			if open[ii] then
				local x = 0
				for si in isl.Sources do x += srcIncome(ii, si) end
				if isl.Boost then
					for i = 1, (level[ii .. "/boost"] or 0) do x *= isl.Boost.Levels[i].Mult end
				end
				s += x
			end
		end
		return s
	end
	local cur = 1
	while true do
		local isl = V2.Islands[cur]
		local inc = income()
		local pb = P.Payback(cur, t - islandStart[cur])
		local cands = {}
		local function gainOf(apply, undo)
			apply()
			local g = income() - inc
			undo()
			return g
		end
		for si, src in isl.Sources do
			local key = cur .. ":" .. si
			if not src.Unlocked and not unlocked[key] then
				if not src.Unlock.After or built[src.Unlock.After] then
					local g = gainOf(function() unlocked[key] = true end, function() unlocked[key] = nil end)
					table.insert(cands, { src.Unlock, src.Unlock.FixedCost or g * pb, function() unlocked[key] = true end })
				end
			elseif src.Unlocked or unlocked[key] then
				for li, list in src.Lists do
					local lk = key .. "/" .. li
					local k = (level[lk] or 0) + 1
					local lv = list.Levels[k]
					if lv and (not lv.After or built[lv.After]) then
						local g = gainOf(function() level[lk] = k end, function() level[lk] = k - 1 end)
						table.insert(cands, { lv, lv.FixedCost or clampTo(lk, g * pb), function() level[lk] = k end, lk })
					end
				end
			end
		end
		if isl.Boost then
			local lk = cur .. "/boost"
			local k = (level[lk] or 0) + 1
			local lv = isl.Boost.Levels[k]
			if lv and (not lv.After or built[lv.After]) then
				local g = gainOf(function() level[lk] = k end, function() level[lk] = k - 1 end)
				table.insert(cands, { lv, lv.FixedCost or clampTo(lk, g * pb), function() level[lk] = k end, lk })
			end
		end
		local upgradesLeft = #cands
		for _, b in isl.Build do
			if not built[b.Id] then
				local c = b.FixedCost or inc * P.BuildSeconds
				if c <= inc * P.Eager or upgradesLeft == 0 then
					table.insert(cands, { b, c, function() built[b.Id] = true end })
				end
				if isl.BuildInOrder then break end
			end
		end
		local pick
		for _, c in cands do
			c[2] = P.Round(c[2])
			if not pick or c[2] < pick[2] then pick = c end
		end
		if not pick then
			local nxt = V2.Islands[cur + 1]
			local chart = if nxt then nxt.Chart else V2.FinalChart
			chart.Cost = P.Round(inc * P.ChartSeconds)
			local wait = math.max(0, (chart.Cost - money) / inc)
			t += wait
			money += wait * inc - chart.Cost
			table.insert(log, string.format(">>> %s done %.1f min, %s $%s, income %.0f/s", isl.Id, t / 60, chart.Name, P.Fmt(chart.Cost), inc))
			if not nxt then break end
			cur += 1
			open[cur] = true
			islandStart[cur] = t
			for _, s in V2.Islands[cur].Sources do
				if s.BaseOfPrev then s.Base = P.Round(s.BaseOfPrev * inc) end
			end
			-- building pieces on a new island: a rising price ladder starting at BuildSeconds of income
			local k = 0
			for _, b in V2.Islands[cur].Build do
				if not b.FixedCost then
					b.FixedCost = P.Round(inc * P.BuildSeconds * (V2.Islands[cur].BuildGrowth or 1.5) ^ k)
					b.Cost = b.FixedCost
					k += 1
				end
			end
		else
			local wait = math.max(0, (pick[2] - money) / inc)
			t += wait
			money += wait * inc - pick[2]
			pick[1].Cost = pick[2]
			if pick[4] then prev[pick[4]] = pick[2] end
			pick[3]()
			table.insert(log, string.format("%6.1f  %-22s $%-8s gap %4.0fs -> %s/s", t / 60, pick[1].Name or pick[1].Id, P.Fmt(pick[2]), wait, P.Fmt(income())))
		end
	end
	return table.concat(log, "\n")
end
if true then return forward end
return function(island, startIncome, gapAt, round)
	local unlocked, level, prevCost = {}, {}, {}
	local function srcIncome(si)
		local src = island.Sources[si]
		if not (src.Unlocked or unlocked[si]) then return 0 end
		local m = src.Base
		for li, list in src.Lists do
			for i = 1, (level[si .. "/" .. li] or 0) do m *= list.Levels[i].Mult end
		end
		return m
	end
	local function income()
		local s = 0
		for si in island.Sources do s += srcIncome(si) end
		if island.Boost then
			for i = 1, (level.boost or 0) do s *= island.Boost.Levels[i].Mult end
		end
		return s + startIncome
	end
	local n = (if island.Boost then #island.Boost.Levels else 0)
	for _, src in island.Sources do
		if not src.Unlocked then n += 1 end
		for _, list in src.Lists do n += #list.Levels end
	end
	local out = {}
	for i = 1, n do
		local inc = income()
		local target = inc * gapAt(i, n)
		local best, bestScore
		local function consider(def, lk, k, apply, undo)
			local c = def.FixedCost or target
			local p = lk and prevCost[lk]
			if p then c = math.clamp(c, p * 5, p * 15) end
			apply()
			local gain = income() - inc
			undo()
			local score = c / math.max(gain, 1e-9)
			if not bestScore or score < bestScore then
				bestScore, best = score, { def, c, apply, lk }
			end
		end
		for si, src in island.Sources do
			if not src.Unlocked and not unlocked[si] then
				consider(src.Unlock, nil, nil, function() unlocked[si] = true end, function() unlocked[si] = nil end)
			else
				for li, list in src.Lists do
					local lk = si .. "/" .. li
					local k = (level[lk] or 0) + 1
					if list.Levels[k] then
						consider(list.Levels[k], lk, k, function() level[lk] = k end, function() level[lk] = k - 1 end)
					end
				end
			end
		end
		if island.Boost then
			local k = (level.boost or 0) + 1
			if island.Boost.Levels[k] then
				consider(island.Boost.Levels[k], "boost", k, function() level.boost = k end, function() level.boost = k - 1 end)
			end
		end
		local c = round(best[2])
		best[1].Cost = c
		best[3]()
		if best[4] then prevCost[best[4]] = c end
		table.insert(out, string.format("%-18s %-26s $%-12s -> %.0f/s", best[1].Id, best[1].Name, tostring(c), income()))
	end
	return table.concat(out, "\n"), income()
end
