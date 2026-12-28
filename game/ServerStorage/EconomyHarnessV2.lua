-- EconomyV2 pricing harness (early-game pricing worker, 22 Dec). Tool only, never required by the game.
-- require(game.ServerStorage.EconomyHarnessV2:Clone())(OVR) runs the sim with in-memory overrides:
-- OVR.Levels[id] = {field=value} (level / unlock / source ids), OVR.PondBuild = {id=cost}, OVR.Sales = hand-sold fish $/s.
return function(OVR)
OVR = OVR or {}
local f = Instance.new("Folder")
local gcm = game.ReplicatedStorage.GameConfig:Clone() gcm.Parent = f
local em = game.ReplicatedStorage.Economy:Clone() em.Parent = f
em.Source = em.Source:gsub('require%(RS:WaitForChild%("GameConfig"%)%)', 'require(script.Parent.GameConfig)')
local GC = require(gcm)
local Econ = require(em)
local FL = require(game.ReplicatedStorage.FishLogic:Clone())
local sim = require(game.ServerStorage.EconomySimV2:Clone())
local find = {}
for _, isl in GC.V2.Islands do for _, src in isl.Sources do
	if src.Unlock then find[src.Unlock.Id] = src.Unlock end
	find[src.Id] = src
	for _, l in src.Lists do for _, lv in l.Levels do find[lv.Id] = lv end end
end end
for id, t in OVR.Levels or {} do for k, v in t do find[id][k] = v end end
local pondBuild = OVR.PondBuild or (GC.V2.Islands[1].BuildCost or {})
local function toSim()
	local V = table.clone(GC.V2)
	V.Islands = {}
	for i, isl in GC.V2.Islands do
		local c = table.clone(isl)
		c.Build = {}
		if i == 1 then
			c.Sources = table.clone(isl.Sources)
			local h = table.clone(c.Sources[1]); h.Sales = OVR.Sales or 1.5; c.Sources[1] = h
			local skip = {Kit_Counter=true, Kit_DryingRack=true, Kit_FilletLine=true, Kit_PackLine=true, Kit_CoolerLine=true, Kit_LifeRing=true}
			for _, b in GC.Buttons do
				local cost = pondBuild[b.Id] or b.Cost
				if b.Id:sub(1,4) == "Kit_" and not skip[b.Id] and cost > 0 then table.insert(c.Build, {Id=b.Id, Cost=cost, Eager=(OVR.Eager or {})[b.Id]}) end
			end
			for id, cost in pondBuild do
				if not GC.ButtonById[id] or GC.ButtonById[id].Id:sub(1,4) ~= "Kit_" then table.insert(c.Build, {Id=id, Cost=cost, Eager=(OVR.Eager or {})[id]}) end
			end
			table.sort(c.Build, function(a, b) return a.Cost < b.Cost end)
		else
			for _, b in GC.RiverButtons do if not b.Extra then table.insert(c.Build, {Id=b.Id, Cost=isl.BuildCost[b.Id]}) end end
			c.BuildInOrder = true
			c.Chart = { Id = isl.Chart.Id, Name = "Chart: River", Cost = isl.Chart.Cost }
		end
		V.Islands[i] = c
	end
	V.FinalChart = { Name = "Chart: Lake", Cost = GC.V2.ChartPrices.Chart_Lake }
	V.Fmt = FL.Format
	V.Pearls = Econ.Pearls
	return V
end
local r1 = sim(toSim(), {Hours = 3, Verbose = true})
local out = {}
for _, l in string.split(r1.Text, "\n") do
	local m = tonumber(l:match("^%s*([%d%.]+) min"))
	if (m and m <= (OVR.ShowMin or 25)) or l:find(">>>") or l:find("first 15") or l:find("h:") then table.insert(out, l) end
end
local r2 = sim(toSim(), {Hours = 3, Verbose = false, GlobalMult = Econ.PearlMult(10)})
local s2 = {}
for _, l in string.split(r2.Text, "\n") do if l:find(">>>") or l:find("first 15") then table.insert(s2, l) end end
return table.concat(out, "\n") .. "\nRUN2 (10 Pearls): " .. table.concat(s2, " | ")
end
