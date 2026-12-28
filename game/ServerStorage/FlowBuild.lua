--!strict
-- FlowBuild (23 Dec): the parts of the home fish flow (geometry: ReplicatedStorage.FlowLayout).
--  * Kit_FilletLine: bucket lift at the intake, the upstairs line along the left railing, its chute down onto
--    belt 1, and the FILLET station. Kit_PackLine / Kit_CoolerLine add their station section on that line.
--  * BeltLine2: bucket lift + gantry feeder (F1 along x 16.5, cross belt C1 over the gantry starts).
--    Each BeltLine adds the drop-in chute from C1 to its start and the chute from its end onto belt 1.
-- Visual parts never collide; invisible box "Collider"s are the only solid parts (nobody gets into a chute).
-- The lift is built by whichever piece comes first (TycoonBuilder.Build drops a second copy).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local F = require(ReplicatedStorage:WaitForChild("FlowLayout"))

local FlowBuild = {}
FlowBuild.Grey = false -- layout preview: everything plain grey

type LFn = (x: number, y: number, s: number) -> CFrame

local hex = Color3.fromHex
local INK, RUBBER, TEAL, MINT = hex("102F39"), hex("254450"), hex("078889"), hex("3EDBC0")
local GOLD, ALLOY, CREAM, STEEL = hex("FFAE34"), hex("AAC9CC"), hex("FFF2CB"), hex("3E444E")
local METAL, NEON = Enum.Material.Metal, Enum.Material.Neon
local OPEN_SIDE = 1 -- C1 runs +x; its local +X side is the -s side (toward the gantry starts)

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = if FlowBuild.Grey then Color3.fromRGB(165, 165, 170) else color
	p.Material = if FlowBuild.Grey then Enum.Material.SmoothPlastic else (mat or Enum.Material.SmoothPlastic)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function collider(parent: Instance, cf: CFrame, size: Vector3): Part
	local p = part(parent, "Collider", cf, size, Color3.new(), nil)
	p.Transparency = 1
	p.CanCollide = true
	p.CanQuery = true
	p.CastShadow = false
	return p
end

-- frame from plot point a to plot point b (local -Z = a -> b, +Y = plot up when possible)
local function frame(L: LFn, a: Vector3, b: Vector3): (CFrame, number)
	local wa, wb = L(a.X, a.Y, a.Z).Position, L(b.X, b.Y, b.Z).Position
	local up = L(0, 1, 0).Position - L(0, 0, 0).Position
	local dir = (wb - wa)
	local len = dir.Magnitude
	local ref = if math.abs(dir.Unit:Dot(up)) > 0.98 then (L(1, 0, 0).Position - L(0, 0, 0).Position) else up
	return CFrame.lookAt((wa + wb) / 2, wb, ref), len
end

local function label(p: BasePart, face: Enum.NormalId, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.Parent = gui
end

-- A flat belt from a to b (plot points on the rubber top). w = rubber width.
-- (rubber 0.4 thick under the top; stringers beside it, top +0.35, mint guide on top to +0.49; rollers under
-- the ends; legs under the stringers.) openSide = 1 / -1 leaves that side's guide off (side discharge).
local function belt(m: Instance, L: LFn, a: Vector3, b: Vector3, w: number, legsTo: number?, cleats: boolean?, openSide: number?)
	local cf, len = frame(L, a, b)
	part(m, "Belt", cf * CFrame.new(0, -0.2, 0), Vector3.new(w, 0.4, len), RUBBER)
	for _, k in { -1, 1 } do
		part(m, "Stringer", cf * CFrame.new(k * (w / 2 + 0.25), -0.3, 0), Vector3.new(0.5, 1.3, len), TEAL, METAL)
		if k ~= openSide then
			part(m, "Guide", cf * CFrame.new(k * (w / 2 + 0.25), 0.42, 0), Vector3.new(0.4, 0.14, len), MINT)
		end
	end
	local step = if cleats then 1.4 else 2.2
	local n = math.floor(len / step)
	for i = 1, n - 1 do
		local z = -len / 2 + i * len / n
		if cleats then
			part(m, "Cleat", cf * CFrame.new(0, 0.08, z), Vector3.new(w - 0.1, 0.16, 0.14), INK)
		else
			part(m, "Tread", cf * CFrame.new(0, 0.01, z), Vector3.new(w - 0.1, 0.02, 0.1), INK)
		end
	end
	for _, k in { -1, 1 } do
		local r = part(m, "End roller", cf * CFrame.new(0, -0.8, k * (len / 2 - 0.45)), Vector3.new(w, 0.8, 0.8), ALLOY, METAL)
		r.Shape = Enum.PartType.Cylinder
	end
	if legsTo then
		local count = math.max(2, math.floor(len / 8) + 1)
		for i = 0, count - 1 do
			local z = -len / 2 + 1.4 + i * (len - 2.8) / (count - 1)
			for _, k in { -1, 1 } do
				-- stringer bottom at this point (lowest corner, so a sloped belt never sinks into its legs)
				local o = L(0, 0, 0):PointToObjectSpace((cf * CFrame.new(k * (w / 2 + 0.25), -0.95, z)).Position)
				local slope = math.abs((cf.LookVector:Dot(L(0, 1, 0).Position - L(0, 0, 0).Position)))
				local topY = o.Y - slope * 0.35
				local h = topY - legsTo - 0.24
				if h > 0.2 then
					part(m, "Leg", L(o.X, legsTo + 0.24 + h / 2, -o.Z), Vector3.new(0.45, h, 0.5), TEAL, METAL)
					part(m, "Foot", L(o.X, legsTo + 0.12, -o.Z), Vector3.new(0.9, 0.24, 1.1), INK, METAL)
				end
			end
		end
	end
end

-- A trough chute along plot points (each segment: floor plate under the path + two side walls), with one box
-- collider per segment that closes it over the top, so nobody can climb or fall into it.
local function chute(m: Instance, L: LFn, pts: { Vector3 }, w: number, color: Color3?, wallH: number?)
	local wh = wallH or 1.3
	for i = 1, #pts - 1 do
		local cf, len = frame(L, pts[i], pts[i + 1])
		local extra = if i < #pts - 1 then 0.25 else 0
		len += extra
		cf *= CFrame.new(0, 0, -extra / 2)
		part(m, "Chute floor", cf * CFrame.new(0, -0.15, 0), Vector3.new(w, 0.3, len), color or ALLOY, METAL)
		for _, k in { -1, 1 } do
			part(m, "Chute wall", cf * CFrame.new(k * (w / 2 + 0.1), -0.3 + wh / 2, 0), Vector3.new(0.2, wh, len), color or TEAL, METAL)
			part(m, "Chute lip", cf * CFrame.new(k * (w / 2 + 0.1), -0.25 + wh, 0), Vector3.new(0.3, 0.1, len), GOLD)
		end
		collider(m, cf * CFrame.new(0, -0.3 + (wh + 0.2) / 2, 0), Vector3.new(w + 0.5, wh + 0.2, len))
	end
end

-- (the client fish follow ReplicatedStorage.FlowLayout's routes directly: keep its legs on these surfaces)
-- Bucket lift at the intake (FlowLayout.Lift): open steel frame so the buckets and fish read from every side.
function FlowBuild.Lift(m: Model, L: LFn)
	local g = Instance.new("Model")
	g.Name = "BucketLift"
	local Lf = F.Lift
	local x, s, half = Lf.x, Lf.s, Lf.half
	local bottom, top = Lf.bottom, Lf.top
	local headY = top - 2.2
	for _, dx in { -half, half } do
		for _, ds in { -half, half } do
			part(g, "Lift post", L(x + dx, (bottom + headY) / 2, s + ds), Vector3.new(0.4, headY - bottom, 0.4), TEAL, METAL)
		end
	end
	for y = bottom + 4, headY - 1, 3.2 do -- cross braces on the two side faces
		for _, dx in { -half, half } do
			part(g, "Brace", L(x + dx, y, s), Vector3.new(0.25, 0.25, 2 * half), INK, METAL)
		end
		for _, ds in { -half, half } do
			part(g, "Brace", L(x, y, s + ds), Vector3.new(2 * half, 0.25, 0.25), INK, METAL)
		end
	end
	-- chain (two strands) and static return buckets on the back strand
	for _, ds in { -0.55, 0.55 } do
		part(g, "Chain", L(x, (bottom + 2.4 + headY) / 2, s + ds), Vector3.new(0.12, headY - bottom - 2.4, 0.12), INK, METAL)
	end
	for y = bottom + 3.4, headY - 1, 2.6 do
		part(g, "Bucket", L(x, y, s - 0.55), Vector3.new(1.5, 0.7, 0.7), GOLD, METAL)
	end
	-- boot (bottom) and head (top) housings
	part(g, "Boot", L(x, bottom + 1.2, s), Vector3.new(2 * half + 0.4, 2.4, 2 * half + 0.4), TEAL, METAL)
	local head = part(g, "Head", L(x, headY + 1.2, s), Vector3.new(2 * half + 0.4, 2.4, 2 * half + 0.4), TEAL, METAL)
	local cap = part(g, "Head cap", L(x, headY + 2.55, s), Vector3.new(2 * half + 0.7, 0.3, 2 * half + 0.7), GOLD, METAL)
	label(head, Enum.NormalId.Front, "LIFT", CREAM)
	label(head, Enum.NormalId.Back, "LIFT", CREAM)
	local lamp = part(g, "Run light", L(x, headY + 2.85, s), Vector3.new(0.8, 0.3, 0.8), MINT, NEON)
	lamp.CastShadow = false
	_ = cap
	-- hopper on the dock side of the boot: fish from the intake drop in here
	local h = F.Hopper
	part(g, "Hopper", L(x, h.Y - 1.3, s + half + 0.85), Vector3.new(2.2, 0.3, 1.5), TEAL, METAL)
	for _, k in { -1, 1 } do
		part(g, "Hopper side", L(x + k * 1.2, h.Y - 0.6, s + half + 0.85), Vector3.new(0.2, 1.4, 1.5), TEAL, METAL)
	end
	part(g, "Hopper back", L(x, h.Y - 0.6, s + half + 1.65), Vector3.new(2.6, 1.4, 0.2), TEAL, METAL)
	part(g, "Hopper post", L(x, (bottom + h.Y - 1.45) / 2, s + half + 1.4), Vector3.new(0.35, h.Y - 1.45 - bottom, 0.35), INK, METAL)
	local sign = part(g, "Intake sign", L(x, h.Y + 0.55, s + half + 1.7), Vector3.new(2.6, 0.9, 0.12), INK) -- sits on the hopper back
	label(sign, Enum.NormalId.Back, "INTAKE", MINT)
	collider(g, L(x, (bottom + top) / 2, s), Vector3.new(2 * half + 0.5, top - bottom, 2 * half + 0.5))
	collider(g, L(x, (bottom + h.Y + 0.5) / 2, s + half + 1.0), Vector3.new(2.7, h.Y + 0.5 - bottom, 2.0))
	g.Parent = m
end

-- Return belt (FlowLayout.Ret): every flow's last chute drops its fish onto it; hung under the gantry deck beside
-- belt 1, on two portal frames past the gantry end, with a short chute onto belt 1 at its end.
-- Built by every flow piece; TycoonBuilder keeps one.
function FlowBuild.Return(m: Model, L: LFn)
	local g = Instance.new("Model")
	g.Name = "ReturnBelt"
	local R = F.Ret
	local v = Vector3.new
	belt(g, L, v(R.x, R.top, R.from), v(R.x, R.top, R.to), R.w)
	local half = R.w / 2 + 0.5 -- outer face of the stringers
	local sTop = R.top + 0.35 -- stringer top
	for _, bs in { -26, -20, -13.5, -6.5, 1, 4.5 } do -- hangers up to the gantry deck (underside y 14.2; between beams)
		for _, k in { -1, 1 } do
			part(g, "Hanger", L(R.x + k * (half - 0.25), (sTop + 14.2) / 2, bs), Vector3.new(0.5, 14.2 - sTop, 0.4), STEEL, METAL)
		end
	end
	local sBot = R.top - 0.95 -- stringer bottom
	chute(g, L, R.drop, 1.8)
	for _, ps in { -40.2, -36.4 } do -- portal frames past the gantry end (clear of the conveyor pad at s -31)
		part(g, "Portal beam", L(17.0, sBot - 0.3, ps), Vector3.new(4.6, 0.6, 0.6), TEAL, METAL)
		for _, px in { 15.0, 19.0 } do
			part(g, "Portal post", L(px, (F.Floor + sBot - 0.6) / 2, ps), Vector3.new(0.6, sBot - 0.6 - F.Floor, 0.6), TEAL, METAL)
			part(g, "Foot", L(px, F.Floor + 0.12, ps), Vector3.new(1.1, 0.24, 1.1), INK, METAL)
		end
	end
	local sign = part(g, "Return sign", L(R.x, sBot - 0.55, R.to - 1.2), Vector3.new(2.6, 0.5, 0.12), INK)
	label(sign, Enum.NormalId.Front, "TO BELT 1 ↓", GOLD)
	label(sign, Enum.NormalId.Back, "TO BELT 1 ↓", GOLD)
	collider(g, L(R.x, (sBot + 14.2) / 2, (R.from + R.to) / 2), Vector3.new(R.w + 1.4, 14.2 - sBot, R.to - R.from))
	g.Parent = m
end

-- Upstairs line trunk (built with the Fillet line): lift transfer, belt along the railing (trickling down), chute
-- head at its end, chute over the handrail and down onto the return belt
local function upstairsTrunk(m: Model, L: LFn)
	local U = F.Up
	local Lf = F.Lift
	local gal = F.Gallery
	local v = Vector3.new
	local top = F.UpTop
	-- transfer chute from the lift head over the railing onto the start of the line
	-- (a spout out of the head housing's face, then the chute: clear of the lift posts at s 42.7 / 45.3)
	part(m, "Spout", L(14.75, Lf.top - 1.75, Lf.s - 0.1), Vector3.new(0.5, 0.3, 1.6), ALLOY, METAL)
	chute(m, L, { v(14.3, Lf.top - 1.6, Lf.s - 0.1), v(13.0, Lf.top - 2.2, Lf.s - 0.1), v(U.x + 0.6, top(U.from - 1.0) + 0.9, U.from - 1.0) }, 1.8)
	-- main belt along the railing, sloping gently down to its end
	belt(m, L, v(U.x, U.topStart, U.from), v(U.x, U.topEnd, U.to), 4.0, gal)
	collider(m, L(U.x, (gal + U.topStart + 0.6) / 2, (U.from + U.to) / 2), Vector3.new(5.6, U.topStart + 0.6 - gal, U.from - U.to))
	-- chute head box just past the line's end, then over the handrail and down onto the return belt
	local hs = U.chuteS
	local hc = hs - 0.3 -- head box s -38.0 .. -35.8 (the line's stringers end at -35.0)
	local headTop = F.UpHead
	part(m, "Chute head", L(U.x, headTop - 0.8, hc), Vector3.new(4.6, 1.6, 2.2), TEAL, METAL)
	part(m, "Chute head side", L(U.x - 2.2, headTop + 0.5, hc), Vector3.new(0.2, 1.0, 2.2), TEAL, METAL)
	part(m, "Chute head back", L(U.x + 0.1, headTop + 0.5, hc - 1.0), Vector3.new(4.4, 1.0, 0.2), TEAL, METAL)
	local legH = headTop - 1.6 - gal
	for _, k in { -1, 1 } do
		part(m, "Leg", L(U.x + k * 1.9, gal + legH / 2, hc), Vector3.new(0.5, legH, 0.6), TEAL, METAL)
	end
	collider(m, L(U.x, (gal + headTop + 1) / 2, hc), Vector3.new(4.8, headTop + 1 - gal, 2.4))
	chute(m, L, { v(U.x + 2.35, headTop - 0.05, hs), v(15.0, headTop - 0.2, hs), v(16.6, 14.4, hs) }, 1.9)
	-- sign on the chute head, readable from the gallery
	local sign = part(m, "Line sign", L(U.x - 0.6, headTop + 1.7, hc - 1.0), Vector3.new(3.6, 1.2, 0.15), INK)
	label(sign, Enum.NormalId.Back, "TO BELT 1 ↓", GOLD)
	label(sign, Enum.NormalId.Front, "TO BELT 1 ↓", GOLD)
end

-- One station section on the upstairs line: a hood over the belt (resting on the stringers) with its sign
local STATION_COLOR = { Kit_FilletLine = hex("EE6244"), Kit_PackLine = hex("D48B49"), Kit_CoolerLine = hex("2874A3") }
local function stationHood(m: Model, L: LFn, st: any)
	local U = F.Up
	local c = STATION_COLOR[st.id] or TEAL
	local base = F.UpTop(st.s) + 0.53 -- just above the guide tops (rubber top + 0.49; the line slopes a hair)
	for _, k in { -1, 1 } do
		part(m, "Hood side", L(U.x + k * 2.25, base + 1.6, st.s), Vector3.new(0.4, 3.2, 3.6), c, METAL)
	end
	local roof = part(m, "Hood roof", L(U.x, base + 3.4, st.s), Vector3.new(5.2, 0.4, 4.0), c, METAL)
	_ = roof
	local plate = part(m, "Hood sign", L(U.x - 2.52, base + 2.0, st.s), Vector3.new(0.12, 1.6, 3.4), INK)
	-- the plate's Left face points at the gallery (-x)
	label(plate, Enum.NormalId.Left, st.icon .. " " .. st.name, CREAM)
	local glow = part(m, "Hood light", L(U.x, base + 3.1, st.s), Vector3.new(3.2, 0.15, 0.5), CREAM, NEON)
	glow.CastShadow = false
	local light = Instance.new("PointLight")
	light.Range = 10
	light.Brightness = 0.8
	light.Color = Color3.fromRGB(255, 226, 170)
	light.Parent = glow
end

-- Upstairs pieces. `station(m, id, base)` places the station prop (TycoonBuilder's LoftStations kit).
function FlowBuild.Loft(m: Model, L: LFn, id: string, station: (Model, string, CFrame) -> ())
	if id == "Kit_FilletLine" then
		FlowBuild.Lift(m, L)
		upstairsTrunk(m, L)
		FlowBuild.Return(m, L)
	end
	for _, st in F.Stations do
		if st.id == id then
			stationHood(m, L, st)
			-- prop beside the belt on the gallery side, long side along the line, facing the belt
			station(m, id, L(F.StationX, F.Gallery, st.s) * CFrame.Angles(0, -math.pi / 2, 0))
		end
	end
end

-- Gantry pieces (belts 2-4): the line itself is TycoonBuilder's (ConveyorLine at 0.75x).
function FlowBuild.Gantry(m: Model, L: LFn, id: string)
	local v = Vector3.new
	local top, ct = F.FeedTop, F.C1Top
	local F1, C1 = F.F1, F.C1
	if id == "BeltLine2" then
		FlowBuild.Lift(m, L)
		local g = Instance.new("Model")
		g.Name = "GantryFeeder"
		belt(g, L, v(F1.x, top, F1.from), v(F1.x, top, F1.to), 3.0)
		belt(g, L, v(C1.from, ct, C1.s), v(C1.to, ct, C1.s), 3.0, nil, nil, OPEN_SIDE)
		-- hangers: the feeder hangs from the gallery slab edges (slab underside plot y 21.3)
		-- brackets bolted to the gallery slab's edge face (x 14 / x 34, slab y 20.8..21.8)
		for sp = F1.from - 2, F1.to + 2, -6 do -- on F1's left stringer (x 14.5..15, top 20.75)
			part(g, "Hanger", L(14.5, 21.24, sp), Vector3.new(0.98, 0.7, 0.6), STEEL, METAL)
		end
		for _, xx in { 14.8, 33.5 } do -- on C1's +s guide (top 20.29) at both ends
			part(g, "Hanger", L(xx, 20.945, C1.s + 1.75), Vector3.new(if xx < 20 then 1.58 else 0.98, 1.3, 0.4), STEEL, METAL)
		end
		collider(g, L(F1.x, top - 0.3, (F1.from + F1.to) / 2), Vector3.new(3.6, 1.6, F1.from - F1.to))
		collider(g, L((C1.from + C1.to) / 2, ct - 0.3, C1.s), Vector3.new(C1.to - C1.from, 1.6, 3.6))
		g.Parent = m
	end
	local x = F.GantryX[id]
	if x then
		FlowBuild.Return(m, L)
		-- a pusher on the cross belt's far side shoves this line's fish over the open edge into its drop-in chute
		local px = math.max(x, F1.x + 2.95) -- (Conveyor 3's pusher sits just past the end of F1)
		part(m, "Pusher", L(px, ct + 0.55, C1.s + 2.35), Vector3.new(1.0, 0.9, 0.7), GOLD, METAL)
		chute(m, L, { v(x, ct - 0.1, C1.s - 2.6), v(x, 18.75, 16.3) }, 1.8, nil, 0.7)
		-- fish fly off the end of the line into a chute just past its legs, which runs down onto belt 1
		local bc = F.GantryChute[id]
		local pts = { v(x, F.ChuteA, F.ChuteAS) }
		for _, p in bc do table.insert(pts, p) end
		chute(m, L, pts, 1.9)
	end
end

return FlowBuild
