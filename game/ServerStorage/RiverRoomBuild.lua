--!strict
-- RiverRoomBuild (22 Dec): the River cabin becomes a Smokehouse + Fish Market (Economy V2 River rooms).
-- Builds the room props for the V2 River room ids (GameConfig.V2.RiverRooms) on the river plot.
-- Props: ServerStorage.RiverRoomProps (Blender, asset 127355631694719, source
-- Fish-tycoon/models/riverrooms/build_riverrooms.py). Each prop's pivot is its floor centre, front = -Z.
-- Mesh decor never collides; the invisible box "Collider" is the only solid part.
--
-- Layout (river plot OBJECT space: x right, y up, z towards the entrance path; the river is -z):
--   cabin ground floor (floor top y 1)  = FISH MARKET: counters by the back wall, fridge on the right wall,
--                                         shoppers come in the front door (z 10) from the path
--   stone room behind it (Lodge_StoneBase, floor y 1) = SMOKEHOUSE: prep tables left, 3 smoke ovens right
--   under the deck = DRYING RACKS (ground, under Lodge_Deck): small rack behind the stone room, big rack
--                    lengthways under the right wing
--   stone terrace by the river (Lodge_Terrace, ground) = FISH-FRY GRILL + hot oil + double fryer
--   deck next to the tower (Lodge_Wings, after it) = LOOKOUT bell + flag (rare-school event)
--   foot of the outside stairs (Lodge_Stairs) = per-minute River earnings sign
-- Every prop stands on the ground or on its own stone plinth, so it is fine before its lodge room is built
-- (V2 sells most rooms long before the lodge pieces).

local ServerStorage = game:GetService("ServerStorage")
local Kit = require(ServerStorage:WaitForChild("BuildKit"))

local RiverRoomBuild = {}

type LFn = (x: number, y: number, s: number) -> CFrame

local PI = math.pi
local FACE_ENTRANCE, FACE_LEFT, FACE_RIVER = PI, PI / 2, 0 -- prop front -> +z / -x / -z

-- Buy pads (x, s) on the river plot (s = -z), at ground level, beside the room they build into.
local SMOKE, RACKS = Vector2.new(-20, 10), Vector2.new(-20, 22)
local MARKET_R, MARKET_L = Vector2.new(9.5, -20), Vector2.new(-9.5, -20)
local GRILL, FRYER, LOOKOUT = Vector2.new(31, 31), Vector2.new(37.5, 30), Vector2.new(24, -2)
RiverRoomBuild.Pads = {
	River_PrepTable = SMOKE, River_Oven1 = SMOKE, River_Oven2 = SMOKE, River_Oven3 = SMOKE,
	River_Racks1 = RACKS, River_Racks2 = RACKS, River_PrepTable2 = RACKS,
	River_Counter1 = MARKET_R, River_Counter2 = MARKET_R, River_Shoppers = MARKET_R,
	River_Fridge = MARKET_L, River_PriceSign = MARKET_L, River_Labels = MARKET_L,
	River_Grill = GRILL, River_GrillOil = GRILL, River_GrillBatter = GRILL, River_GrillGold = GRILL,
	River_GrillDouble = FRYER, River_Lookout = LOOKOUT,
} :: { [string]: Vector2 }

-- Shopper route (object space x, z; y is found by the humanoid). In/out lanes are 1.4 apart.
RiverRoomBuild.Shop = {
	Spawn = Vector3.new(1.0, 3, 33),
	In = { Vector3.new(0.6, 0, 22), Vector3.new(0.6, 0, 13), Vector3.new(0.6, 0, 6.5), Vector3.new(1.0, 0, -1.6) },
	Out = { Vector3.new(2.0, 0, -1.6), Vector3.new(2.0, 0, 6.5), Vector3.new(2.0, 0, 13), Vector3.new(2.0, 0, 22), Vector3.new(1.5, 0, 33) },
	-- where a shopper stops (and which piece must be owned): facing direction is towards `look`
	Stops = {
		{ need = "River_Counter1", at = Vector3.new(5.2, 0, -3.1), look = Vector3.new(5.2, 0, -6) },
		{ need = "River_Counter1", at = Vector3.new(7.8, 0, -3.1), look = Vector3.new(7.8, 0, -6) },
		{ need = "River_Counter2", at = Vector3.new(-5.2, 0, -3.1), look = Vector3.new(-5.2, 0, -6) },
		{ need = "River_Counter2", at = Vector3.new(-7.8, 0, -3.1), look = Vector3.new(-7.8, 0, -6) },
		{ need = "River_Fridge", at = Vector3.new(7.0, 0, 4.2), look = Vector3.new(10, 0, 4.2) },
	},
}

local function O(L: LFn, x: number, y: number, z: number): CFrame
	return L(x, y, -z) -- object space -> world (L takes s = -z)
end

local function part(m: Instance, props: any): BasePart
	local p = Kit.Part(m, props)
	if props.CanCollide == false then
		p.CanTouch = false
		p.CanQuery = false
	end
	return p
end

local function smoke(at: Instance, color: Color3, rate: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Lifetime = NumberRange.new(3, 5)
	e.Rate = rate
	e.Speed = NumberRange.new(1.5, 2.5)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(0.6, 0.8, 0)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Parent = at
end

local function glow(at: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = at
end

local function bubbles(at: Instance, color: Color3)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Bubbles"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new(0.25, 0)
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Rate = 10
	e.Speed = NumberRange.new(1, 2)
	e.SpreadAngle = Vector2.new(35, 35)
	e.LightEmission = 0.5
	e.Parent = at
end

-- Clones a prop onto the plot. A fallback crate stands in if the kit is missing (never errors).
local function prop(m: Model, name: string, cf: CFrame): Model
	local kit = ServerStorage:FindFirstChild("RiverRoomProps")
	local src = kit and kit:FindFirstChild(name)
	local p: Model
	if src and src:IsA("Model") then
		p = src:Clone()
		p:PivotTo(cf)
	else
		warn("[RiverRoomBuild] RiverRoomProps is missing " .. name)
		p = Instance.new("Model")
		part(p, { Name = "Collider", Size = Vector3.new(4, 3, 3), CFrame = cf * CFrame.new(0, 1.5, 0), Color = Kit.Colors.Wood, Material = Enum.Material.WoodPlanks })
	end
	p.Name = name
	p.Parent = m
	return p
end

-- A stone slab under a prop that stands on the stone-room floor (y 1): fills the 0.7 stud gap to the grass
-- before Lodge_StoneBase is built, and hides inside its floor afterwards.
local function plinth(m: Model, cf: CFrame, w: number, d: number)
	part(m, { Name = "Plinth", Size = Vector3.new(w, 1, d), CFrame = cf * CFrame.new(0, -0.5, 0), Color = Color3.fromRGB(128, 128, 134), Material = Enum.Material.Slate })
end

-- A sign board (Part + SurfaceGui on the front face).
local function board(m: Instance, name: string, cf: CFrame, w: number, h: number, text: string, bg: Color3, fg: Color3, material: Enum.Material?): TextLabel
	local b = part(m, { Name = name, Size = Vector3.new(w, h, 0.25), CFrame = cf, Color = bg, Material = material or Enum.Material.WoodPlanks, CanCollide = false })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.MaxDistance = 120
	gui.Parent = b
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.92, 0.88)
	t.Position = UDim2.fromScale(0.04, 0.06)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.RichText = true
	t.TextColor3 = fg
	t.Text = text
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(30, 22, 16)
	stroke.Parent = t
	t.Parent = gui
	-- wooden frame
	for _, e in { { 0, h / 2, w + 0.3, 0.3 }, { 0, -h / 2, w + 0.3, 0.3 }, { -w / 2, 0, 0.3, h }, { w / 2, 0, 0.3, h } } do
		part(m, { Name = name .. "Frame", Size = Vector3.new(e[3], e[4], 0.35), CFrame = cf * CFrame.new(e[1], e[2], 0), Color = Color3.fromRGB(92, 62, 42), Material = Enum.Material.Wood, CanCollide = false })
	end
	return t
end

-- Moves the oven's side hooks (rod + cords + smoked fish) up to hang from the ceiling in front of the oven,
-- and drops the log pile: three ovens stand 4.1 apart along the stone-room wall.
local function ovenTidy(p: Model)
	local pivot = p:GetPivot()
	local move = CFrame.new(0, 6.3, -3.8) * CFrame.Angles(0, PI / 2, 0) * CFrame.new(-2.2, 0, 0)
	for _, n in { "Oven_Dark", "Oven_Cloth", "Oven_FishSmoked" } do
		local x = p:FindFirstChild(n) :: BasePart?
		if x then
			x.CFrame = pivot * move * pivot:ToObjectSpace(x.CFrame)
		end
	end
	local logs = p:FindFirstChild("Oven_Log")
	if logs then logs:Destroy() end
end

local OVEN_Z = { River_Oven1 = -10.9, River_Oven2 = -15.0, River_Oven3 = -19.1 }

local builders: { [string]: (m: Model, L: LFn) -> () } = {}

-- SMOKEHOUSE -------------------------------------------------------------
builders.River_PrepTable = function(m, L)
	local cf = O(L, -7.5, 1, -19.7) * CFrame.Angles(0, FACE_ENTRANCE, 0)
	plinth(m, cf, 6.6, 3.4)
	prop(m, "PrepTable", cf)
	-- 23 Dec (build order): the sign hangs on the stone room's back wall; before Lodge_StoneBase there is no wall
	-- (TycoonBuilder.HangsOn sets WaitsFor; Plots rebuilds this piece when the stone room is built)
	if m:GetAttribute("WaitsFor") then return end
	board(m, "Sign", O(L, -7.5, 8.2, -21.1) * CFrame.Angles(0, PI, 0), 5, 1.4, "🔪 PREP TABLE", Color3.fromRGB(150, 98, 58), Color3.fromRGB(255, 240, 210))
end
builders.River_PrepTable2 = function(m, L)
	local cf = O(L, -7, 1, -10.5) * CFrame.Angles(0, FACE_RIVER, 0)
	plinth(m, cf, 6.6, 3.4)
	prop(m, "PrepTable", cf)
end
for id, z in OVEN_Z do
	builders[id] = function(m, L)
		local cf = O(L, 9.2, 1, z) * CFrame.Angles(0, FACE_LEFT, 0)
		plinth(m, cf, 4.6, 4.4)
		local p = prop(m, "Oven", cf)
		ovenTidy(p)
		-- 23 Dec (build order): the fish rod hangs from the stone room ceiling (1.5 above it) on two cords; before
		-- Lodge_StoneBase there is no ceiling, so no rod (WaitsFor; Plots rebuilds the oven with the stone room)
		local rod = p:FindFirstChild("Oven_Dark") :: BasePart?
		if m:GetAttribute("WaitsFor") then
			for _, n in { "Oven_Dark", "Oven_Cloth", "Oven_FishSmoked" } do
				local x = p:FindFirstChild(n)
				if x then x:Destroy() end
			end
		elseif rod then
			local rot = L(0, 0, 0).Rotation
			for _, e in { -1.4, 1.4 } do
				local at = rod.CFrame:PointToWorldSpace(Vector3.new(0, 0, e)) + rot.UpVector * 0.8
				part(m, { Name = "Rod cord", Size = Vector3.new(0.1, 1.6, 0.1), CFrame = rot + at, Color = Color3.fromRGB(60, 60, 66), Material = Enum.Material.Metal, CanCollide = false })
			end
		end
		local sa = p:FindFirstChild("SmokeAt", true)
		if sa then smoke(sa, Color3.fromRGB(150, 150, 155), 3, 3.2) end
		local fa = p:FindFirstChild("FireAt", true)
		if fa then glow(fa, Color3.fromRGB(255, 140, 60), 7, 0.5) end
	end
end
builders.River_Racks1 = function(m, L)
	prop(m, "Rack", O(L, -10, 0.45, -24.8) * CFrame.Angles(0, FACE_ENTRANCE, 0))
end
builders.River_Racks2 = function(m, L)
	-- under the deck's right wing, lengthways (keeps the lane behind the stone room open to the grill)
	prop(m, "BigRack", O(L, 15.5, 0.31, -17) * CFrame.Angles(0, -PI / 2, 0))
end

-- FISH MARKET (cabin ground floor) ---------------------------------------
local function counter(m: Model, L: LFn, x: number, n: number)
	local cf = O(L, x, 1, -5.6) * CFrame.Angles(0, FACE_ENTRANCE, 0)
	prop(m, "Counter", cf)
	board(m, "Sign", cf * CFrame.new(-0.3, 2.4, -1.42), 4.6, 0.62, "🐟 FISH MARKET " .. n, Color3.fromRGB(190, 60, 50), Color3.fromRGB(255, 245, 225), Enum.Material.SmoothPlastic)
end
builders.River_Counter1 = function(m, L) counter(m, L, 6.5, 1) end
builders.River_Counter2 = function(m, L) counter(m, L, -6.5, 2) end
builders.River_Fridge = function(m, L)
	local p = prop(m, "Fridge", O(L, 10.1, 1, 5.2) * CFrame.Angles(0, FACE_LEFT, 0))
	local g = p:FindFirstChild("Fridge_Glow")
	if g then glow(g, Color3.fromRGB(200, 240, 255), 10, 0.8) end
end
builders.River_PriceSign = function(m, L)
	board(m, "PriceBoard", O(L, 6.5, 8.0, -7.15) * CFrame.Angles(0, PI, 0), 6.4, 3.0,
		"<font color=\"#FFD966\">TODAY'S CATCH</font>\nSmoked Trout · Fried Perch\nFresh River Salmon",
		Color3.fromRGB(40, 52, 46), Color3.fromRGB(245, 245, 235), Enum.Material.Slate)
end
builders.River_Labels = function(m, L)
	local t = board(m, "Banner", O(L, 0, 11.3, -7.15) * CFrame.Angles(0, PI, 0), 12, 1.3, "★ PREMIUM RIVER FISH ★",
		Color3.fromRGB(120, 30, 40), Color3.fromRGB(255, 215, 90), Enum.Material.Fabric)
	t.TextColor3 = Color3.fromRGB(255, 215, 90)
	-- gold price tags on the fridge doors
	for i, y in { 2.6, 4.0, 5.4 } do
		local tag = part(m, { Name = "Tag", Size = Vector3.new(0.9, 0.5, 0.08), CFrame = O(L, 8.82, 1 + y, 5.2 + (i - 2) * 1.1) * CFrame.Angles(0, FACE_LEFT, 0) * CFrame.Angles(0, 0, 0.12 * (i - 2)), Color = Color3.fromRGB(255, 205, 70), Material = Enum.Material.Neon, CanCollide = false })
		tag.CastShadow = false
	end
end
builders.River_Shoppers = function(m, L)
	-- "OPEN" sign hanging under the porch roof (the shoppers themselves are run by RiverRooms)
	if m:GetAttribute("WaitsFor") then return end -- 23 Dec (build order): no porch roof yet (rebuilt with River_Porch)
	board(m, "OpenSign", O(L, 0, 9.6, 16.4), 5.2, 1.3, "🛒 OPEN · FRESH FISH", Color3.fromRGB(60, 120, 70), Color3.fromRGB(255, 250, 230))
	for _, x in { -1.8, 1.8 } do
		part(m, { Name = "Chain", Size = Vector3.new(0.12, 1.1, 0.12), CFrame = O(L, x, 10.8, 16.4), Color = Color3.fromRGB(60, 60, 66), Material = Enum.Material.Metal, CanCollide = false })
	end
end

-- FISH-FRY GRILL (stone terrace by the river) -----------------------------
local GRILL_CF = function(L: LFn) return O(L, 14.2, 0.45, -31.5) * CFrame.Angles(0, FACE_ENTRANCE, 0) end
builders.River_Grill = function(m, L)
	local p = prop(m, "Grill", GRILL_CF(L))
	local sa = p:FindFirstChild("SmokeAt", true)
	if sa then smoke(sa, Color3.fromRGB(200, 200, 200), 4, 2.6) end
	local fa = p:FindFirstChild("FireAt", true)
	if fa then glow(fa, Color3.fromRGB(255, 150, 70), 12, 1.5) end
	board(m, "Sign", GRILL_CF(L) * CFrame.new(0.6, 6.8, 1.35) * CFrame.Angles(0, PI, 0), 4.2, 1.1, "🔥 FISH FRY", Color3.fromRGB(150, 98, 58), Color3.fromRGB(255, 235, 200))
end
builders.River_GrillOil = function(m, L)
	local p = prop(m, "OilVat", O(L, 22, 0.31, -31.5) * CFrame.Angles(0, FACE_ENTRANCE, 0))
	local b = p:FindFirstChild("BubbleAt", true)
	if b then bubbles(b, Color3.fromRGB(255, 230, 160)) end
	local g = p:FindFirstChild("OilVat_Glow")
	if g then glow(g, Color3.fromRGB(255, 140, 60), 8, 1.2) end
end
builders.River_GrillDouble = function(m, L)
	local p = prop(m, "Fryer", O(L, 25.8, 0.31, -31.5) * CFrame.Angles(0, FACE_ENTRANCE, 0))
	local b = p:FindFirstChild("BubbleAt", true)
	if b then bubbles(b, Color3.fromRGB(255, 230, 160)) end
end
builders.River_GrillBatter = function(m, L)
	-- batter bowl + whisk on the grill's side board, a flour sack at its foot
	local side = GRILL_CF(L) * CFrame.new(-2.3, 3.3, 0)
	part(m, { Name = "Bowl", Shape = "Cylinder", Size = Vector3.new(0.5, 1.1, 1.1), CFrame = side * CFrame.new(0, 0.25, 0.5) * CFrame.Angles(0, 0, PI / 2), Color = Color3.fromRGB(70, 120, 190), Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part(m, { Name = "Batter", Shape = "Cylinder", Size = Vector3.new(0.06, 0.95, 0.95), CFrame = side * CFrame.new(0, 0.48, 0.5) * CFrame.Angles(0, 0, PI / 2), Color = Color3.fromRGB(245, 220, 160), CanCollide = false })
	part(m, { Name = "Whisk", Size = Vector3.new(0.12, 1.2, 0.12), CFrame = side * CFrame.new(0.2, 0.9, 0.5) * CFrame.Angles(0, 0, 0.4), Color = Color3.fromRGB(200, 200, 210), Material = Enum.Material.Metal, CanCollide = false })
	part(m, { Name = "FlourSack", Size = Vector3.new(1.4, 1.8, 1.0), CFrame = GRILL_CF(L) * CFrame.new(-3.9, 0.9, -0.6) * CFrame.Angles(0, 0.3, 0.05), Color = Color3.fromRGB(236, 226, 200), Material = Enum.Material.Fabric, CanCollide = false })
end
builders.River_GrillGold = function(m, L)
	local at = part(m, { Name = "GoldGlow", Size = Vector3.new(3.4, 0.2, 2), CFrame = GRILL_CF(L) * CFrame.new(0.6, 3.75, 0.1), Transparency = 1, CanCollide = false })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 210, 80))
	e.Size = NumberSequence.new(0.5, 0)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Rate = 8
	e.Speed = NumberRange.new(1, 2.5)
	e.LightEmission = 1
	e.Parent = at
	glow(at, Color3.fromRGB(255, 205, 80), 10, 1.4)
	board(m, "GoldSign", GRILL_CF(L) * CFrame.new(0.6, 8.1, 1.35) * CFrame.Angles(0, PI, 0), 4.2, 0.9, "✨ GOLDEN FRY ✨", Color3.fromRGB(120, 30, 40), Color3.fromRGB(255, 215, 90), Enum.Material.Fabric)
end

-- LOOKOUT (on the deck beside the tower; River_Lookout comes after Lodge_Wings) -------------------
RiverRoomBuild.FlagDown, RiverRoomBuild.FlagUp = 25.2, 31.6 -- flag centre height above the post foot
builders.River_Lookout = function(m, L)
	local foot = O(L, 11.3, 14.35, -27.0)
	local dark, metal = Color3.fromRGB(92, 62, 42), Color3.fromRGB(70, 72, 78)
	Kit.Column(m, foot, 33, 0.6, dark, Enum.Material.Wood, "Pole").CanCollide = true
	part(m, { Name = "Arm", Size = Vector3.new(2.6, 0.35, 0.35), CFrame = foot * CFrame.new(-1.3, 22.2, 0), Color = dark, Material = Enum.Material.Wood, CanCollide = false })
	local kit = ServerStorage:FindFirstChild("RiverRoomProps")
	local src = kit and kit:FindFirstChild("Bell")
	if src then
		local bell = (src :: Model):Clone()
		bell.Name = "Bell"
		bell:PivotTo(foot * CFrame.new(-2.3, 22.2 - 2.4, 0))
		bell.Parent = m
	end
	part(m, { Name = "Rope", Size = Vector3.new(0.12, 3.4, 0.12), CFrame = foot * CFrame.new(-0.6, 18.2, 0), Color = Color3.fromRGB(226, 214, 182), Material = Enum.Material.Fabric, CanCollide = false })
	Kit.Column(m, foot * CFrame.new(0, 33, 0), 0.4, 0.9, metal, Enum.Material.Metal, "Cap")
	local flag = part(m, { Name = "Flag", Size = Vector3.new(3.6, 2.2, 0.12), CFrame = foot * CFrame.new(-2.1, RiverRoomBuild.FlagDown, 0), Color = Color3.fromRGB(60, 120, 200), Material = Enum.Material.Fabric, CanCollide = false })
	flag.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.Parent = flag
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.TextScaled = true
	t.Text = "🐟"
	t.Parent = gui
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = flag
	m:SetAttribute("LookoutFoot", foot)
end

-- STAIRS: River earnings sign at the foot of the outside stairs (text kept fresh by RiverRooms)
function RiverRoomBuild.Decorate(m: Model, L: LFn, id: string)
	if id ~= "Lodge_Stairs" then
		return
	end
	local cf = O(L, 21.6, 0.31, 9.5)
	for _, x in { -2.6, 2.6 } do
		part(m, { Name = "EarnPost", Size = Vector3.new(0.5, 6.6, 0.5), CFrame = cf * CFrame.new(x, 3.3, 0), Color = Color3.fromRGB(92, 62, 42), Material = Enum.Material.Wood })
	end
	local t = board(m, "EarningsSign", cf * CFrame.new(0, 5.0, 0) * CFrame.Angles(0, PI, 0), 5.8, 3.0, "RIVER EARNINGS\n$0 / min", Color3.fromRGB(40, 52, 46), Color3.fromRGB(140, 255, 160), Enum.Material.Slate)
	t.Name = "EarningsText"
end

function RiverRoomBuild.Has(id: string): boolean
	return builders[id] ~= nil
end

function RiverRoomBuild.Build(m: Model, L: LFn, id: string)
	local fn = builders[id]
	if fn then
		fn(m, L)
	end
end

return RiverRoomBuild
