-- EconomyV2 pacing sim (economy worker). Copy of Fish-tycoon/economy/sim_v2.luau as a module. Never runs in game.
-- Usage (Edit, execute_luau): local sim = require(game.ServerStorage.EconomySimV2:Clone()); return sim(V2, {Hours = 3})
return function(...)
local V2, opts = ...
opts = opts or {}
local globalMult = opts.GlobalMult or 1
local eager = opts.BuildEagerSeconds or 25
local horizon = (opts.Hours or 3) * 3600

local money, t, earned = opts.StartMoney or V2.StartMoney or 25, 0, 0
local unlocked, level, built = {}, {}, {}
local islandOpen = { true }
local log, samples, gaps = {}, {}, {}
local done = {}
local nextSample = 3600
local verbose = opts.Verbose ~= false

local sourceIncome
function sourceIncome(src, key)
	if not (src.Unlocked or unlocked[key]) then return 0 end
	-- Sales: sim-only $/s of real hand-sold fish; scaled by every list (SimMult overrides a level's Mult for it, e.g. rods ~1.35x real)
	local m, cash = src.Base, src.Sales or 0
	for li, list in src.Lists do
		local n = level[key .. "/" .. li] or 0
		for i = 1, n do
			local lv = list.Levels[i]
			m *= lv.Mult
			cash *= lv.SimMult or lv.Mult
		end
	end
	-- Feeds (Dock Crew): + PerLevel x (hire + levels owned) x the income of the sources it feeds (same island)
	if src.Feeds then
		local ii = tonumber(key:match("^(%d+):"))
		local isl = V2.Islands[ii]
		local n = 1
		for li in src.Lists do n += level[key .. "/" .. li] or 0 end
		local fed = 0
		for si, other in isl.Sources do
			if table.find(src.Feeds.From, other.Id) then fed += sourceIncome(other, ii .. ":" .. si) end
		end
		m += src.Feeds.PerLevel * n * fed
	end
	return m + cash
end
local function income()
	local sum = 0
	for ii, isl in V2.Islands do
		if islandOpen[ii] then
			local s = 0
			for si, src in isl.Sources do s += sourceIncome(src, ii .. ":" .. si) end
			if isl.Boost then
				for i = 1, (level[ii .. "/boost"] or 0) do s *= isl.Boost.Levels[i].Mult end
			end
			sum += s
		end
	end
	return sum * globalMult
end

local function options()
	local out = {}
	for ii, isl in V2.Islands do
		if islandOpen[ii] then
			for si, src in isl.Sources do
				local key = ii .. ":" .. si
				if not src.Unlocked and not unlocked[key] then
					if not src.Unlock.After or built[src.Unlock.After] then
						table.insert(out, { src.Unlock.Name, src.Unlock.Cost, function() unlocked[key] = true built[src.Unlock.Id] = true end, ii, false })
					end
				else
					for li, list in src.Lists do
						local lk = key .. "/" .. li
						local n = level[lk] or 0
						local lv = list.Levels[n + 1]
						if lv and (not lv.After or built[lv.After]) then
							table.insert(out, { lv.Name, lv.Cost, function() level[lk] = n + 1 built[lv.Id] = true end, ii, false })
						end
					end
				end
			end
			if isl.Boost then
				local lk = ii .. "/boost"
				local n = level[lk] or 0
				local lv = isl.Boost.Levels[n + 1]
				if lv and (not lv.After or built[lv.After]) then
					table.insert(out, { lv.Name, lv.Cost, function() level[lk] = n + 1 end, ii, false })
				end
			end
			for _, b in isl.Build or {} do
				if not built[b.Id] then
					table.insert(out, { b.Name or b.Id, b.Cost, function() built[b.Id] = true end, ii, true, b.Eager })
					if isl.BuildInOrder then break end
				end
			end
		end
	end
	return out
end

local function advance(dt)
	local inc = income()
	while nextSample <= t + dt and nextSample <= horizon do
		table.insert(samples, string.format("  %dh: money $%s, earned $%s, income $%s/s", nextSample // 3600,
			V2.Fmt(money + (nextSample - t) * inc), V2.Fmt(earned + (nextSample - t) * inc), V2.Fmt(inc)))
		nextSample += 3600
	end
	money += inc * dt
	earned += inc * dt
	t += dt
end

local lastBuy = 0
local result = { IslandDone = {} }
while t < horizon do
	local opts2 = options()
	local inc = income()
	local pick, best
	local islandLeft = {}
	for _, o in opts2 do islandLeft[o[4]] = (islandLeft[o[4]] or 0) + (if o[5] then 0 else 1) end
	for _, o in opts2 do
		local score
		if o[5] then
			score = if o[2] <= inc * (o[6] or eager) or (islandLeft[o[4]] or 0) == 0 then -1 / (1 + o[2]) else math.huge
		else
			local before = inc
			local save = { table.clone(unlocked), table.clone(level), table.clone(built) } -- After can name an unlock/level id
			o[3]()
			local gain = income() - before
			unlocked, level, built = save[1], save[2], save[3]
			score = if gain > 0 then o[2] / gain + math.max(0, o[2] - money) / math.max(inc, 1e-9) else math.huge
		end
		if not best or score < best then best, pick = score, o end
	end
	local cur = #islandOpen
	if not pick or (best == math.huge and #opts2 > 0 and false) then
		local nxt = V2.Islands[cur + 1]
		local chart = if nxt then nxt.Chart else V2.FinalChart
		if not done[cur] then
			done[cur] = true
			pick = { chart.Name, chart.Cost, function()
				if nxt then islandOpen[cur + 1] = true end
				result.IslandDone[cur] = t / 60
				table.insert(log, string.format(">>> %s done at %.1f min (bought %s)", V2.Islands[cur].Id, t / 60, chart.Name))
			end, cur, true }
		else
			advance(horizon - t)
			break
		end
	end
	local wait = math.max(0, (pick[2] - money) / math.max(inc, 1e-9))
	if t + wait > horizon then advance(horizon - t) break end
	advance(wait)
	money -= pick[2]
	pick[3]()
	local gap = t - lastBuy
	lastBuy = t
	table.insert(gaps, gap)
	if verbose or pick[1]:find("Chart") then
		table.insert(log, string.format("%6.1f min  %-26s $%-8s gap %4.0fs  -> $%s/s", t / 60, pick[1], V2.Fmt(pick[2]), gap, V2.Fmt(income())))
	end
end
local n15, maxGap15, tt, maxGap = 0, 0, 0, 0
for _, g in gaps do
	tt += g
	if g > maxGap then maxGap = g end
	if tt <= 900 then
		n15 += 1
		if g > maxGap15 then maxGap15 = g end
	end
end
table.insert(log, string.format("first 15 min: %d buys, longest gap %.0fs; longest gap overall %.0fs; total buys %d", n15, maxGap15, maxGap, #gaps))
for _, s in samples do table.insert(log, s) end
if V2.Pearls then table.insert(log, string.format("Pearls if you rebirth at the end: %d (earned $%s)", V2.Pearls(earned), V2.Fmt(earned))) end
result.Text = table.concat(log, "\n")
return result
end
