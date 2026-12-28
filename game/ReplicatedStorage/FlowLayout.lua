--!strict
-- FlowLayout (23 Dec): ONE fish flow at home, shared by the server builder (ServerStorage.FlowBuild) and the
-- client fish (ConveyorFlow). Plot space: x = right, y = up from the plot base, s = towards the sea.
-- Fish arrive at the INTAKE (sea end of belt 1, s 44). Some ride the bucket lift up to the gantry belts 2-4 or the
-- upstairs line (Fillet -> Packing -> Cooler); every belt ends in a chute that drops its fish onto the RETURN belt
-- (hung under the gantry deck beside belt 1, over the aisle), which carries them back toward the intake and slides
-- them onto belt 1 at s 7.2: they ride belt 1 ~3.5 s with the others to the sale (outlet s -44). Visual only.

local FlowLayout = {}

FlowLayout.Floor = 3.795 -- workshop floor top
FlowLayout.Gallery = 21.795 -- loft gallery floor top

-- belt 1 (ServerStorage.FishLine SellStand): centre x 24, rubber top y 6.4, intake s 44 -> outlet s -44
FlowLayout.Belt1 = { x = 24, top = 6.4, intake = 44, outlet = -44, speed = 88 / 6 } -- GameConfig.Customers.Transit = 6

-- bucket lift at the intake, left of belt 1, in the open bay (clear of the gallery slab at s >= 46)
FlowLayout.Lift = { x = 16.5, s = 44, half = 1.3, bottom = 3.795, top = 31.2 }
FlowLayout.Hopper = Vector3.new(16.5, 9.4, 46.4) -- fish drop in here (dock side of the lift boot)

-- gantry feeder: F1 leaves the lift at y 20.4 and runs along x 16.5 to the cross belt C1 (s 19.5) over the
-- starts of belts 2-4 (gantry line belt: s -25.0 .. 17.0, rubber top y 16.87; legs reach s -27.74)
FlowLayout.FeedTop = 20.4 -- F1 rubber top
FlowLayout.C1Top = 19.8 -- C1 rubber top (a step down from F1, so fish drop over its rail)
FlowLayout.F1 = { x = 16.5, from = 42.45, to = 21.55 }
FlowLayout.C1 = { s = 19.5, from = 15.0, to = 33.6 }
FlowLayout.GantryTop = 16.87 -- rubber top of the 0.75x gantry lines
FlowLayout.GantryStart, FlowLayout.GantryEnd = 15.5, -24.3 -- fish ride s 15.5 -> -25.0
FlowLayout.GantryX = { BeltLine2 = 24.75, BeltLine3 = 18.25, BeltLine4 = 31.25 } -- = TycoonBuilder.LineX
-- Each gantry line's fish fly off its end into a chute just past the gantry legs (A, s -28.1), which runs
-- down (B, C) onto belt 1. Server fish ride belt 1's centre (x 24): each chute lands in its own lane.
-- (each chute ends just above the return belt's guides; the fish drop in at LandS)
FlowLayout.GantryChute = {
	BeltLine2 = { Vector3.new(24.75, 15.5, -29.7), Vector3.new(23.6, 15.0, -31.0), Vector3.new(18.2, 14.3, -33.8) },
	BeltLine3 = { Vector3.new(18.25, 15.5, -29.7), Vector3.new(17.4, 14.4, -30.6) },
	BeltLine4 = { Vector3.new(31.25, 15.5, -29.7), Vector3.new(30.4, 15.2, -31.0), Vector3.new(18.2, 14.2, -39.4) },
}
FlowLayout.ChuteA, FlowLayout.ChuteAS = 16.0, -28.4 -- chute start (just past the legs at s -27.74, deck end -28.2)
-- Return belt: rubber top y 12.7 (guides under the gantry beams at 13.6), x 16.95 = over the aisle left of belt 1,
-- between the gantry posts (x <= 15.5) and the PACK arch's flap (x >= 18.4). Runs +s from beyond the gantry end
-- (open above: the chutes drop in) to s 5.6; a short chute then slides the fish onto belt 1's left lane (x 22.05;
-- server fish ride the centre x 24) at s 6.8, past the PACK arch.
FlowLayout.Ret = { x = 16.95, top = 12.7, from = -41.0, to = 5.6, w = 1.8, speed = 9,
	drop = { Vector3.new(16.95, 12.45, 7.0), Vector3.new(20.4, 9.7, 7.0) }, lane = 22.05, landS = 7.2 }
FlowLayout.LandS = { BeltLine3 = -30.9, BeltLine2 = -34.0, Loft = -36.8, BeltLine4 = -39.6 }

-- upstairs line along the left railing (balustrade x 13.8..14.2, handrail top 25.97) of the floor opening, at
-- waist height: it trickles DOWN from topStart to topEnd; its chute passes through a framed gap in the balustrade
-- (WorkshopWings Loft: gap s chuteS +- 1.6, sill top y 23.8, invisible guard above the sill).
FlowLayout.Up = { x = 10.6, topStart = 24.9, topEnd = 24.5, from = 43.4, to = -35.0, chuteS = -36.6, gapHalf = 1.6, sillTop = 23.8 }
function FlowLayout.UpTop(s: number): number -- rubber top of the upstairs line at s
	local U = FlowLayout.Up
	return U.topEnd + (U.topStart - U.topEnd) * (s - U.to) / (U.from - U.to)
end
FlowLayout.UpHead = 24.3 -- chute head floor (fish fall 0.2 off the line's end into it)
FlowLayout.Stations = { -- centre s of each station section, in line order
	{ id = "Kit_FilletLine", s = 27, name = "FILLET", icon = "🔪" },
	{ id = "Kit_PackLine", s = 7, name = "PACKING", icon = "📦" },
	{ id = "Kit_CoolerLine", s = -13, name = "COOLER", icon = "🧊" },
}
FlowLayout.StationX = 3.9 -- station props stand beside the belt, inboard
FlowLayout.PadX = -1.6 -- their buy pads, beside the props

local function v(x: number, y: number, s: number): Vector3
	return Vector3.new(x, y, s)
end

export type Leg = { p: Vector3, speed: number, kind: string, pause: number?, station: string? }

-- Points (plot space, surface the fish lies on) + speed to reach each point from the previous one.
-- kind: "belt" (lies flat, nose forward), "lift" (in a bucket), "slide" (chute), "fall" (free drop)
local function intakeAndLift(top: number): { Leg }
	local L = FlowLayout.Lift
	local h = FlowLayout.Hopper
	return {
		{ p = h, speed = 0, kind = "spawn" },
		{ p = v(L.x, 6.0, L.s + 0.6), speed = 9, kind = "fall" },
		{ p = v(L.x, top, L.s + 0.6), speed = 7, kind = "lift" },
	}
end

-- drop into the return belt at landS, ride it, drop onto belt 1, ride belt 1 to the sale
local function toBelt1(landS: number): { Leg }
	local b = FlowLayout.Belt1
	local R = FlowLayout.Ret
	return {
		{ p = v(R.x, R.top, landS), speed = 9, kind = "fall" },
		{ p = v(R.x, R.top, R.to), speed = R.speed, kind = "belt" },
		{ p = R.drop[1], speed = 5, kind = "fall" },
		{ p = R.drop[2], speed = 9, kind = "slide" },
		{ p = v(R.lane, b.top, R.landS), speed = 9, kind = "fall" },
		{ p = v(R.lane, b.top, b.outlet), speed = b.speed, kind = "belt1" },
	}
end

local function join(...: { Leg }): { Leg }
	local out = {}
	for _, t in { ... } do
		for _, leg in t do
			table.insert(out, leg)
		end
	end
	return out
end

-- route of a gantry belt (BeltLine2..4)
function FlowLayout.GantryRoute(id: string): { Leg }
	local x = FlowLayout.GantryX[id]
	local top = FlowLayout.FeedTop
	local F1, C1 = FlowLayout.F1, FlowLayout.C1
	local gt = FlowLayout.GantryTop
	local ct = FlowLayout.C1Top
	return join(intakeAndLift(top), {
		{ p = v(F1.x, top, F1.from), speed = 6, kind = "belt" },
		{ p = v(F1.x, top, F1.to), speed = 6, kind = "belt" },
		{ p = v(F1.x, ct, C1.s + 0.6), speed = 8, kind = "fall" },
		{ p = v(F1.x, ct, C1.s), speed = 6, kind = "belt" },
		{ p = v(x, ct, C1.s), speed = 6, kind = "belt" },
		{ p = v(x, ct + 0.4, C1.s - 1.75), speed = 5, kind = "slide" }, -- pushed over the rail
		{ p = v(x, ct - 0.1, C1.s - 2.6), speed = 6, kind = "slide" },
		{ p = v(x, 18.75, 16.3), speed = 8, kind = "slide" }, -- drop-in chute ends above the line's rails
		{ p = v(x, gt, FlowLayout.GantryStart), speed = 8, kind = "fall" },
		{ p = v(x, gt, FlowLayout.GantryEnd - 0.7), speed = 5, kind = "belt" },
		{ p = v(x, FlowLayout.ChuteA, FlowLayout.ChuteAS), speed = 5, kind = "fall" }, -- off the end, over the legs
	}, (function()
		local t = {}
		for i, p in FlowLayout.GantryChute[id] do
			table.insert(t, { p = p, speed = if i == 1 then 6 else 13, kind = "slide" })
		end
		return t
	end)(), toBelt1(FlowLayout.LandS[id]))
end

-- route of the upstairs line; `owned` = which station ids are built (fish pause at each)
function FlowLayout.LoftRoute(owned: { [string]: boolean }): { Leg }
	local U = FlowLayout.Up
	local L = FlowLayout.Lift
	local top = FlowLayout.UpTop
	local hy = FlowLayout.UpHead
	local legs = join(intakeAndLift(L.top - 1.4), {
		{ p = v(14.3, L.top - 1.6, L.s - 0.1), speed = 5, kind = "slide" },
		{ p = v(13.0, L.top - 2.2, L.s - 0.1), speed = 6, kind = "slide" },
		{ p = v(U.x + 0.6, top(U.from - 1.0) + 0.9, U.from - 1.0), speed = 7, kind = "slide" },
		{ p = v(U.x, top(U.from - 1.6), U.from - 1.6), speed = 6, kind = "belt" },
	})
	for _, st in FlowLayout.Stations do
		table.insert(legs, { p = v(U.x, top(st.s), st.s), speed = 5, kind = "belt", pause = if owned[st.id] then 0.9 else nil, station = st.id })
	end
	for _, leg in {
		{ p = v(U.x, U.topEnd, U.to), speed = 5, kind = "belt" },
		{ p = v(U.x + 0.4, hy, U.chuteS), speed = 6, kind = "fall" }, -- off the end into the chute head
		{ p = v(U.x + 2.35, hy - 0.05, U.chuteS), speed = 4, kind = "slide" },
		{ p = v(15.0, hy - 0.2, U.chuteS), speed = 6, kind = "slide" }, -- over the handrail
		{ p = v(16.6, 14.4, U.chuteS), speed = 14, kind = "slide" },
	} do
		table.insert(legs, leg)
	end
	return join(legs, toBelt1(FlowLayout.LandS.Loft))
end

return FlowLayout
