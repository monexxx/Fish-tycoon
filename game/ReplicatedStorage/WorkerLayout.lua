--!strict
-- WorkerLayout (23 Dec, station workers): where each hired station worker stands on the upstairs line, in plot space
-- (x = right, y = up from the plot base, s = towards the sea; same as ReplicatedStorage.FlowLayout, which it reads).
-- Shared by TycoonBuilder (pads, the Cutter's chopping block, the Packer's bench), ConveyorFlow (the extra fish stop
-- at each worker) and StarterPlayerScripts.StationWorkers (the client-side NPCs + their animation).
-- Each worker stands in the strip between the station props (x <= 6.5) and the line's frame (x >= 7.8), facing the
-- belt (+x), just outside the station hood so they can reach the fish; their bench / table is behind them (-x).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local F = require(ReplicatedStorage:WaitForChild("FlowLayout")) :: any

local W = {}

W.X = 7.0 -- where the worker stands (x)
W.BenchX = 4.3 -- centre x of the Cutter's block / Packer's bench (behind the worker)
W.PadX = F.PadX -- hire pads stand beside the worker spot, on the gallery walkway side
W.Pause = 2.2 -- seconds a fish waits at a worker (< the ~2.6 s between fish on the upstairs line)
W.Floor = F.Gallery

local function stationS(id: string): number
	for _, st in F.Stations do
		if st.id == id then
			return st.s
		end
	end
	return 0
end

export type Role = { id: string, role: string, station: string, s: number, title: string, bench: string? }
W.Roles = {
	-- first on the line: chops on his own block upstream of the Fillet hood
	{ id = "Worker_Cutter", role = "Cutter", station = "Kit_FilletLine", s = stationS("Kit_FilletLine") + 9, title = "CUTTER", bench = "Block" },
	-- just downstream of the Fillet hood, at the end of the fillet table (its cutting board is behind him)
	{ id = "Worker_Filleter", role = "Filleter", station = "Kit_FilletLine", s = stationS("Kit_FilletLine") - 3.8, title = "FILLETER" },
	-- downstream of the packing crates, at his own packing bench
	{ id = "Worker_Packer", role = "Packer", station = "Kit_PackLine", s = stationS("Kit_PackLine") - 6, title = "PACKER", bench = "Bench" },
	-- at the downstream end of the ice cooler
	{ id = "Worker_Cooler", role = "Cooler", station = "Kit_CoolerLine", s = stationS("Kit_CoolerLine") - 4.2, title = "COOLER HAND" },
} :: { Role }
W.ById = {} :: { [string]: Role }
for _, r in W.Roles do
	W.ById[r.id] = r
end

-- The walk-in path when a worker is hired: from the pad, round the props, to the spot (plot x, s pairs)
function W.WalkIn(r: Role): { Vector2 }
	local back = r.s - 2.6
	return { Vector2.new(W.PadX, r.s), Vector2.new(W.PadX, back), Vector2.new(W.X, back), Vector2.new(W.X, r.s) }
end

-- ConveyorFlow: adds a fish stop (pause, station = worker id) on the upstairs belt at every hired worker.
-- `legs` = FlowLayout.LoftRoute(...) output (plot space, p.Z = s), `hired` = { [workerId] = true }. Edits in place.
function W.AddStops(legs: { any }, hired: { [string]: boolean })
	local U = F.Up
	for _, r in W.Roles do
		if not hired[r.id] then
			continue
		end
		for i = 2, #legs do
			local a, b = legs[i - 1].p :: Vector3, legs[i].p :: Vector3
			-- (the upstairs line slopes: F.UpTop(s) = rubber top at s)
			local onBelt = math.abs(a.X - U.x) < 1.5 and math.abs(b.X - U.x) < 1.5
				and math.abs(a.Y - F.UpTop(a.Z)) < 0.05 and math.abs(b.Y - F.UpTop(b.Z)) < 0.05
			if onBelt and a.Z > r.s + 0.05 and b.Z < r.s - 0.05 then
				table.insert(legs, i, { p = Vector3.new(U.x, F.UpTop(r.s), r.s), speed = legs[i].speed, kind = "belt", pause = W.Pause, station = r.id })
				break
			end
		end
	end
end

return W
