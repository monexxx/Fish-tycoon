--!strict
-- ConveyorFlow (23 Dec): runs ReplicatedStorage.BeltFish on every home fish route while that plot's dock crew works.
-- Visual only (the server does the selling). Replaces the old flat sphere+wedge fish in random colours: fish are now
-- the player's real catches, the same models as belt 1, and they travel the whole flow in one piece:
-- hopper -> bucket lift -> gantry belt 2/3/4 or the upstairs line (Fillet -> Packing -> Cooler) -> chute -> belt 1.
-- Routes, in order of preference:
--   1. ReplicatedStorage.FlowLayout.GantryRoute(id) / LoftRoute(owned) in plot space (plot attribute Origin).
--   2. Any Built model with Attachments FlowPoint_1..n (attributes Speed / Kind / Pause on each point). Model
--      attributes: FlowSpawn = true to spawn fish at its first point; FlowNext = "<name of another Built model>" hands
--      its fish on to that model's path (same fish model continues). Use this for new belts without a FlowLayout route.
--   3. Legacy: a ConveyorLine model's Root.FlowStart -> Root.FlowEnd attachments.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BeltFish = require(ReplicatedStorage:WaitForChild("BeltFish"))
local FlowLayout: any = nil
do
	local m = ReplicatedStorage:FindFirstChild("FlowLayout")
	if m then
		local ok, r = pcall(require, m)
		FlowLayout = if ok then r else nil
	end
end

-- station workers (23 Dec): a hired worker adds a fish stop on the upstairs line (ReplicatedStorage.WorkerLayout)
local WorkerLayout: any = nil
do
	local m = ReplicatedStorage:FindFirstChild("WorkerLayout")
	if m then
		local ok, r = pcall(require, m)
		WorkerLayout = if ok then r else nil
	end
end

local plots = workspace:WaitForChild("Plots")
local SPAWN_EVERY = 2.6 -- seconds between fish on each route (BeltFish caps the total)
local GANTRY = { "BeltLine2", "BeltLine3", "BeltLine4" }
local rng = Random.new()

type Route = { id: number, spawn: boolean, last: number }
type PlotState = { sig: string, dirty: boolean, built: Instance, routes: { Route }, conns: { RBXScriptConnection }, nextAt: number?, cursor: number? }
-- all routes share the intake hopper + bucket lift: one fish into the lift at a time (no clumps in the buckets)
local LIFT_GAP = 0.8
local states: { [Instance]: PlotState } = {}

local function clear(st: PlotState)
	for _, r in st.routes do
		BeltFish.Remove(r.id)
	end
	table.clear(st.routes)
end

local function plotL(plot: Instance): ((number, number, number) -> CFrame)?
	local origin = plot:GetAttribute("Origin")
	if typeof(origin) ~= "CFrame" then
		return nil
	end
	return function(x: number, y: number, s: number): CFrame
		return origin * CFrame.new(x, y, -s)
	end
end

-- what is built that has fish on it (rebuild the paths when it changes)
local function signature(plot: Instance, built: Instance): string
	local parts = { tostring(plot:GetAttribute("Origin")) }
	for _, c in built:GetChildren() do
		local n = c.Name
		if table.find(GANTRY, n) or c:GetAttribute("FlowLoft") or c:GetAttribute("ConveyorLine") or c:GetAttribute("StationWorker")
			or c:FindFirstChild("FlowPoint_1", true) then
			table.insert(parts, n)
		end
	end
	table.sort(parts)
	return table.concat(parts, "|")
end

local function build(plot: Model, built: Instance, st: PlotState)
	clear(st)
	local L = plotL(plot)
	local opts = { plot = plot, jitter = 0.3 }
	local covered: { [Instance]: boolean } = {}
	-- 1. FlowLayout routes
	if FlowLayout and L then
		if built:FindFirstChild("BeltLine2") and FlowLayout.GantryRoute then -- BeltLine2 brings the lift + feeder
			for _, id in GANTRY do
				local m = built:FindFirstChild(id)
				if m then
					local ok, legs = pcall(FlowLayout.GantryRoute, id)
					if ok and type(legs) == "table" and #legs >= 2 then
						table.insert(st.routes, { id = BeltFish.PathFromLegs(legs, L, opts), spawn = true, last = 0 })
						covered[m] = true
					end
				end
			end
		end
		local fillet = built:FindFirstChild("Kit_FilletLine")
		if fillet and FlowLayout.LoftRoute then -- the Fillet buy brings the lift + whole upstairs line
			local owned = {}
			for _, c in built:GetChildren() do
				if c:GetAttribute("FlowLoft") then
					owned[c.Name] = true
					covered[c] = true
				end
			end
			local ok, legs = pcall(FlowLayout.LoftRoute, owned)
			if ok and type(legs) == "table" and WorkerLayout then -- fish stops at hired station workers
				local hired = {}
				for _, c in built:GetChildren() do
					if c:GetAttribute("StationWorker") then
						hired[c.Name] = true
					end
				end
				pcall(WorkerLayout.AddStops, legs, hired)
			end
			if ok and type(legs) == "table" and #legs >= 2 then
				table.insert(st.routes, { id = BeltFish.PathFromLegs(legs, L, opts), spawn = true, last = 0 })
			end
		end
	end
	-- 2. FlowPoint_n attachments (TODO hooks for the lead: any new belt can just carry its own points)
	local byName: { [string]: number } = {}
	local pending: { [number]: string } = {}
	for _, c in built:GetChildren() do
		if not covered[c] and c:FindFirstChild("FlowPoint_1", true) then
			local id = BeltFish.PathFromAttachments(c, nil, opts)
			if id then
				byName[c.Name] = id
				local nxt = c:GetAttribute("FlowNext")
				if type(nxt) == "string" then
					pending[id] = nxt
				end
				table.insert(st.routes, { id = id, spawn = c:GetAttribute("FlowSpawn") == true, last = 0 })
				covered[c] = true
			end
		end
	end
	for id, name in pending do
		local target = byName[name]
		if target then
			BeltFish.Handoff(id, target)
		end
	end
	-- 3. legacy straight conveyor lines
	for _, c in built:GetChildren() do
		if not covered[c] and c:GetAttribute("ConveyorLine") then
			local root = c:FindFirstChild("Root", true)
			local a = root and root:FindFirstChild("FlowStart")
			local b = root and root:FindFirstChild("FlowEnd")
			if a and b and a:IsA("Attachment") and b:IsA("Attachment") then
				local id = BeltFish.Path({ a.WorldPosition, b.WorldPosition }, 5, opts)
				table.insert(st.routes, { id = id, spawn = true, last = 0 })
			end
		end
	end
end

local function forget(plot: Instance)
	local st = states[plot]
	if st then
		clear(st)
		for _, c in st.conns do
			c:Disconnect()
		end
		states[plot] = nil
	end
end
plots.ChildRemoved:Connect(forget)

while true do
	local now = os.clock()
	for _, plot in plots:GetChildren() do
		local built = plot:FindFirstChild("Built")
		if not (plot:IsA("Model") and built) then
			forget(plot)
			continue
		end
		local st = states[plot]
		if st and st.built ~= built then
			forget(plot)
			st = nil
		end
		if not st then
			local fresh: PlotState = { sig = "", dirty = true, built = built, routes = {}, conns = {} }
			local function mark()
				fresh.dirty = true
			end
			table.insert(fresh.conns, built.ChildAdded:Connect(mark))
			table.insert(fresh.conns, built.ChildRemoved:Connect(mark))
			table.insert(fresh.conns, plot:GetAttributeChangedSignal("Origin"):Connect(mark))
			states[plot] = fresh
			st = fresh
		end
		local ps = st :: PlotState
		if ps.dirty then -- (only after Built changes: the FlowPoint search is recursive)
			ps.dirty = false
			local sig = signature(plot, built)
			if sig ~= ps.sig then
				ps.sig = sig
				build(plot :: Model, built, ps)
			end
		end
		if plot:GetAttribute("CrewActive") == true and now >= (ps.nextAt or 0) then
			-- Rotate the first candidate so late routes get a turn even at the fish cap.
			for offset = 1, #ps.routes do
				local i = ((ps.cursor or 0) + offset - 1) % #ps.routes + 1
				local r = ps.routes[i]
				if r.spawn and now - r.last >= SPAWN_EVERY and BeltFish.IsAwake(r.id) then
					if not BeltFish.Spawn(r.id) then break end
					ps.cursor = i
					r.last = now + rng:NextNumber(-0.4, 0.4)
					ps.nextAt = now + math.max(LIFT_GAP, SPAWN_EVERY / #ps.routes)
					break
				end
			end
		end
	end
	task.wait(0.25)
end
