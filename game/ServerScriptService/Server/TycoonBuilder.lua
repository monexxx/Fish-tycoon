--!strict
-- TycoonBuilder: builds each tycoon piece on a plot.
-- Plot space: x = right, y = up from the plot floor, s = towards the sea.
-- Each builder gets `L(x, y, s)` -> world CFrame (facing the sea) and returns a Model.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ServerStorage:WaitForChild("BuildKit"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local RodModels = require(ReplicatedStorage:WaitForChild("RodModels"))

local C = Kit.Colors
local TycoonBuilder = {}

export type LFn = (x: number, y: number, s: number) -> CFrame

local INLAND = CFrame.Angles(0, math.pi, 0) -- rotate a piece to face the island centre
local GOLD = Color3.fromRGB(255, 200, 50)
local WATER_LOCAL_Y = -4 -- water surface relative to the plot floor
-- Plots grew 56 -> 80 (sea edge s 28 -> 40, open water from s ~50): everything on the sea side
-- (dock, moorings, boats, sea map, charts, lighthouse) moved out by SEA. Inland layout is unchanged.
local SEA = 12
TycoonBuilder.HouseScale = 1.8
local dockShift=20

-- Where each piece goes (x, s)
TycoonBuilder.Spots = {
	Button = Vector2.new(0, -13),
	Spawn = Vector2.new(0, -69),
}

-- Buy pads: where each button's pad stands (x, s), next to the piece it builds.
-- Pads only exist while their tier is open, so pads of different tiers may share a spot.
-- Layout v5 (shack kit x1.35, centred): the house footprint is 54 x 40.5 centred on the 80 x 80 plot
-- (deck x -27..27, s -20.25..20.25; stairs s 20.25..24.6; pier x -6.75..6.75, s 20.25..87.75).
-- Buy pads walk ONE U-shaped path around it, open to the sea: front-left, left side, back, right side,
-- front-right. The 28 kit pads sit at even steps along it in build order, so the next pad is always next
-- to the last one. Pads never touch the house (>= 4.8 studs off the deck), the pier lane or the sea.
local U_WAY = {
	Vector2.new(-12, 26), Vector2.new(-31.5, 26), Vector2.new(-31.5, -28),
	Vector2.new(31.5, -28), Vector2.new(31.5, 26), Vector2.new(12, 26),
}
local function uAt(f: number): Vector2
	local total = 0
	for i = 1, #U_WAY - 1 do
		total += (U_WAY[i + 1] - U_WAY[i]).Magnitude
	end
	local d = math.clamp(f, 0, 1) * total
	for i = 1, #U_WAY - 1 do
		local seg = (U_WAY[i + 1] - U_WAY[i]).Magnitude
		if d <= seg + 1e-6 then
			local p = U_WAY[i]:Lerp(U_WAY[i + 1], d / seg)
			return Vector2.new(math.floor(p.X * 10 + 0.5) / 10, math.floor(p.Y * 10 + 0.5) / 10)
		end
		d -= seg
	end
	return U_WAY[#U_WAY]
end
local U_START, U_END = uAt(0), uAt(1)
local BACK_MID, LEFT_MID, RIGHT_MID = Vector2.new(0, -28), Vector2.new(-31.5, 0), Vector2.new(31.5, 0)
local ROD = Vector2.new(-12, 32) -- rods: beach in front of the left stairs lane

-- Buy pads: where each button's pad stands (x, s). Pads only exist while their tier is open, so pads of
-- different tiers (and extras after the core kit) may share a spot.
TycoonBuilder.ButtonSpots = ({
	-- Chart (water) buttons: beach right of the dock start, near the Sea Map board (11.5, 33).
	Chart_River = Vector2.new(19, 33), Chart_Lake = Vector2.new(19, 33), Chart_Reef = Vector2.new(19, 33),
	Chart_Amazon = Vector2.new(19, 33), Chart_Ocean = Vector2.new(25, 33),
	Chart_Arctic = Vector2.new(19, 33), Chart_DeepSea = Vector2.new(25, 33),
	Chart_Lagoon = Vector2.new(19, 39), Chart_Volcano = Vector2.new(25, 39), Chart_Sky = Vector2.new(19, 45), Chart_Cosmic = Vector2.new(25, 45),
	-- tier 0
	SellStand = Vector2.new(-13, -40), ClearDebris = Vector2.new(13, -38), Rod_Wooden = ROD,
	-- tier 1 extras (the 28 Kit_* pads are filled in below, in build order)
	BaitBucket = Vector2.new(31.5, 15), RodRack = Vector2.new(-31.5, 8), Lantern = Vector2.new(-6, -28), Rod_Bamboo = ROD,
	-- tier 2
	Cabin = BACK_MID,
	FishCooler = Vector2.new(-18, 26), SmallAquarium = Vector2.new(31.5, 2), CabinPorch = Vector2.new(-12, -28), Fence = Vector2.new(31.5, -12), Rod_Fiberglass = ROD, Rowboat = U_END,
	-- tier 3
	BeachHouse = BACK_MID,
	BigAquarium = Vector2.new(31.5, -10), SunDeck = Vector2.new(-31.5, -8), LoungeChairs = Vector2.new(-31.5, -16), StringLights = Vector2.new(-18, 26), Rod_Carbon = ROD, Rod_Fly = Vector2.new(-18, 32), Speedboat = U_END,
	-- tier 4
	Villa = BACK_MID,
	GiantAquarium = Vector2.new(-31.5, -8), InfinityPool = Vector2.new(18.9, -28), PalmGarden = Vector2.new(31.5, -20), Rod_DeepSea = ROD, Trawler = U_END,
	Rod_Trident = Vector2.new(-24, 32), CrystalAquarium = Vector2.new(31.5, -22),
	-- tier 5
	Mansion = BACK_MID, GrandDock = Vector2.new(-18, 26),
	Rod_Golden = ROD, Fountain = LEFT_MID, MansionGate = Vector2.new(12, -28), Lighthouse = Vector2.new(-11, 31),
	Rod_Volcanic = Vector2.new(-30, 32), Rod_Celestial = Vector2.new(-24, 37), Rod_Cosmic = Vector2.new(-18, 37),
} :: { [string]: Vector2 })

-- Cluster the business path on the beach, never behind the counter or off the plot.
for _,offer in GameConfig.Buttons do
	if offer.Kind == "Water" then
		TycoonBuilder.ButtonSpots[offer.Id] = Vector2.new(19,31)
	elseif offer.Kind == "Rod" then
		TycoonBuilder.ButtonSpots[offer.Id] = ROD
	elseif offer.Kind == "Boat" then
		TycoonBuilder.ButtonSpots[offer.Id] = Vector2.new(12,26)
	end
end

-- Where the Sea Map board stands, in plot space (x = right, y = up, z = s = towards the sea) and its facing.
-- ONE constant: move or turn the board by editing this line only. Near the dock start, facing the house.
TycoonBuilder.SeaMapCF = CFrame.new(21, 3.795, 52) * CFrame.Angles(0, math.pi, 0)

local function prompt(parent: Instance, name: string, action: string, object: string, dist: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = dist or 10
	p.RequiresLineOfSight = false
	p.HoldDuration = 0
	p.Parent = parent
	return p
end

-- Glass tank shared by the Small and Big aquariums.
local function tank(m: Model, base: CFrame, w: number, h: number, d: number, tankId: string)
	Kit.Part(m, { Name = "Stand", Size = Vector3.new(w + 1, 2.4, d + 1), CFrame = base * CFrame.new(0, 1.2, 0), Color = C.WoodDark, Material = Enum.Material.WoodPlanks })
	local tb = base * CFrame.new(0, 2.4, 0)
	Kit.Part(m, { Name = "Sand", Size = Vector3.new(w, 0.5, d), CFrame = tb * CFrame.new(0, 0.25, 0), Color = C.Sand, Material = Enum.Material.Sand })
	Kit.Part(m, { Name = "TankWater", Size = Vector3.new(w - 0.2, h - 0.8, d - 0.2), CFrame = tb * CFrame.new(0, 0.5 + (h - 0.8) / 2, 0), Color = Color3.fromRGB(90, 190, 255), Material = Enum.Material.Glass, Transparency = 0.75, CanCollide = false, CastShadow = false })
	Kit.Part(m, { Name = "Glass", Size = Vector3.new(w, h, d), CFrame = tb * CFrame.new(0, h / 2, 0), Color = Color3.fromRGB(200, 240, 255), Material = Enum.Material.Glass, Transparency = 0.85, CastShadow = false })
	-- frame edges
	for _, x in { -w / 2, w / 2 } do
		for _, z in { -d / 2, d / 2 } do
			Kit.Part(m, { Name = "Edge", Size = Vector3.new(0.4, h, 0.4), CFrame = tb * CFrame.new(x, h / 2, z), Color = C.WoodDark })
		end
	end
	Kit.Part(m, { Name = "Lid", Size = Vector3.new(w + 0.4, 0.4, d + 0.4), CFrame = tb * CFrame.new(0, h + 0.2, 0), Color = C.WoodDark })
	-- a couple of plants
	for i = 1, 3 do
		local px = (i - 2) * w * 0.3
		Kit.Part(m, { Name = "Weed", Size = Vector3.new(0.3, h * 0.45, 0.3), CFrame = tb * CFrame.new(px, 0.5 + h * 0.22, d * 0.3) * CFrame.Angles(0, 0, (i - 2) * 0.15), Color = Color3.fromRGB(60, 180, 80), CanCollide = false })
	end
	local zone = Kit.Part(m, { Name = "SwimZone", Size = Vector3.new(w - 1.6, h - 2, d - 1.4), CFrame = tb * CFrame.new(0, 0.6 + (h - 1.4) / 2, 0), Transparency = 1, CanCollide = false, CastShadow = false })
	zone.CanQuery = false
	zone.CanTouch = false
	local fish = Instance.new("Folder")
	fish.Name = "Fish"
	fish.Parent = m
	m:SetAttribute("TankId", tankId)
	prompt(m:FindFirstChild("Stand") :: Instance, "TankPrompt", "Manage", "Aquarium", 12)
end

local builders: { [string]: (m: Model, L: LFn, vip: boolean) -> () } = {}

-- Keep SellStand as the saved unlock key only.
for _,key in {"SellStand","BeltMotor","BeltIce","BeltAuto","CrewCrate"} do
	builders[key]=function(m,L) require(ServerStorage.FishLine).Build(m,L,key) end
end

builders.CrewHire = function() end -- client renders the crew

-- Conveyor 2-4: Blender belt lines (template ServerStorage.ConveyorLine, source Fish-tycoon/models/conveyor).
-- The client (ConveyorFlow) runs fish along them while the crew works.
-- River island cabin (18 Dec): Blender kit ServerStorage.RiverCabin (source Fish-tycoon/models/cabin). Each piece's
-- Root sits at the river plot origin; L is the river plot's L.
for _, def in GameConfig.RiverButtons do
	local id = def.Id
	builders[id] = function(m, L)
		-- V2 River rooms (Smokehouse + Fish Market, 22 Dec): props from ServerStorage.RiverRoomBuild
		local rooms = require(ServerStorage.RiverRoomBuild) :: any
		if rooms.Has(id) then
			rooms.Build(m, L, id)
			return
		end
		local kit = ServerStorage:FindFirstChild("RiverCabin")
		local src = kit and kit:FindFirstChild(id)
		if not src then
			warn("[TycoonBuilder] RiverCabin is missing " .. id)
			return
		end
		local piece = src:Clone()
		piece:PivotTo(L(0, 0, 0))
		for _, p in piece:GetChildren() do
			p.Parent = m
		end
		piece:Destroy()
		rooms.Decorate(m, L, id) -- Lodge_Stairs: River earnings sign
	end
end

-- CONVEYOR GANTRY (22 Dec): the workshop floor has no free strip (pads + furniture), so Conveyor 2-4 run on a raised
-- steel gantry over the main belt (belt x 18.5..31.5), in the open double-height bay under the loft (no gallery floor
-- over x 14..34 for |s| < 46). 0.75x lines (6.5 wide, s -27.7..17.3), deck top at plot y 14.6: clear of the PACK /
-- ice arches (top 13.5) and under the gallery level (20.8). Each line brings two portal frames whose posts stand
-- beside the main belt (x 15 / x 34.5) at s spots clear of the pads; nothing else touches the floor.
TycoonBuilder.LineX = { BeltLine2 = 24.75, BeltLine3 = 18.25, BeltLine4 = 31.25 }
local LINE_S, LINE_Y = -4, 14.6 -- line centre s; deck top (plot y)
local LINE_PORTALS = { BeltLine2 = { -24, 13 }, BeltLine3 = { -17, 8 }, BeltLine4 = { -10, 15 } }
for id, x in TycoonBuilder.LineX do
	builders[id] = function(m, L)
		local tpl = ServerStorage:FindFirstChild("ConveyorLine")
		if not tpl then
			warn("[TycoonBuilder] ServerStorage.ConveyorLine is missing")
			return
		end
		local steel = Color3.fromRGB(62, 68, 78)
		-- deck plate under this line (line spans local z -21.3..23.7 -> s LINE_S-23.7 .. LINE_S+21.3)
		Kit.Part(m, { Name = "GantryDeck", Size = Vector3.new(6.4, 0.4, 46), CFrame = L(x, LINE_Y - 0.2, LINE_S - 1.2), Color = steel, Material = Enum.Material.DiamondPlate })
		for _, s in LINE_PORTALS[id] do
			Kit.Part(m, { Name = "GantryBeam", Size = Vector3.new(20.5, 0.6, 1), CFrame = L(24.75, LINE_Y - 0.7, s), Color = steel, Material = Enum.Material.Metal })
			for _, px in { 15, 34.5 } do
				local h = LINE_Y - 0.4 - 3.795
				Kit.Part(m, { Name = "GantryPost", Size = Vector3.new(1, h, 1), CFrame = L(px, 3.795 + h / 2, s), Color = steel, Material = Enum.Material.Metal })
			end
		end
		local line = tpl:Clone() :: Model
		line:ScaleTo(0.75)
		local origin = L(x, LINE_Y, LINE_S).Position
		local dir = (L(x, LINE_Y, LINE_S + 10).Position - origin).Unit
		line:PivotTo(CFrame.lookAt(origin, origin + dir)) -- intake (local -Z) toward +s, like the main fish line
		for _, t in line:GetDescendants() do
			if t:IsA("TextLabel") then
				t.Text = string.sub(id, -1)
			end
		end
		line.Name = "Line"
		local crate = line:FindFirstChild("CV_Crate", true)
		if crate then crate:Destroy() end -- 23 Dec: the line now ends in a chute down onto belt 1 (FlowBuild)
		line.Parent = m
		m:SetAttribute("ConveyorLine", true)
		-- 23 Dec (fish flow): fed from the intake bucket lift via the gantry feeder, ends in a chute onto belt 1
		;(require(ServerStorage.FlowBuild) :: any).Gantry(m, L, id)
	end
end
-- UPSTAIRS PROCESSING LINES (19 Dec): the same Blender conveyor at 0.75x on the loft floor (top at plot y 21.8),
-- running toward the stairs (+s) into a station. ConveyorFlow runs fish on them while the crew works.
-- 23 Dec (Daniel: "they need to trickle down to the first conveyor"): ONE line along the left railing of the floor
-- opening (ReplicatedStorage.FlowLayout / ServerStorage.FlowBuild). The Fillet buy builds the bucket lift from the
-- intake, the whole line and its chute down onto belt 1 plus the FILLET station; Packing and Cooler add their stations.
TycoonBuilder.LoftLines = {
	Kit_FilletLine = { icon = "🔪" },
	Kit_PackLine = { icon = "📦" },
	Kit_CoolerLine = { icon = "🧊" },
}
-- Station props: Blender kit ServerStorage.LoftStations (asset 103422284741493, source
-- Fish-tycoon/models/loftstations). Each model's pivot is its floor centre; mesh decor is non-colliding and an
-- invisible box "Collider" is the only solid part. The part-built props below are the fallback.
local function station(m: Model, id: string, base: CFrame)
	local kit = ServerStorage:FindFirstChild("LoftStations")
	local src = kit and kit:FindFirstChild(id)
	if src and src:IsA("Model") then
		local prop = src:Clone()
		prop.Name = "Station"
		prop:PivotTo(base)
		prop.Parent = m
		return
	end
	local wood, dark = Color3.fromRGB(176, 126, 80), Color3.fromRGB(96, 64, 42)
	if id == "Kit_FilletLine" then
		Kit.Part(m, { Name = "Table", Size = Vector3.new(7, 0.6, 4), CFrame = base * CFrame.new(0, 3.2, 0), Color = wood, Material = Enum.Material.WoodPlanks })
		for _, x in { -3, 3 } do for _, z in { -1.5, 1.5 } do
			Kit.Part(m, { Name = "Leg", Size = Vector3.new(0.5, 2.9, 0.5), CFrame = base * CFrame.new(x, 1.45, z), Color = dark, CanCollide = false })
		end end
		Kit.Part(m, { Name = "Board", Size = Vector3.new(3, 0.2, 2.2), CFrame = base * CFrame.new(-1.2, 3.6, 0), Color = Color3.fromRGB(235, 225, 205), CanCollide = false })
		for i = 0, 2 do
			Kit.Part(m, { Name = "Fillet", Size = Vector3.new(0.9, 0.25, 1.8), CFrame = base * CFrame.new(1.4 + i * 1.1, 3.63, 0) * CFrame.Angles(0, 0.2 * i, 0), Color = Color3.fromRGB(250, 150, 120), CanCollide = false })
		end
		Kit.Part(m, { Name = "Blade", Size = Vector3.new(0.15, 0.1, 1.6), CFrame = base * CFrame.new(-1.6, 3.76, 0.3) * CFrame.Angles(0, 0.6, 0), Color = Color3.fromRGB(210, 220, 230), Material = Enum.Material.Metal, CanCollide = false })
	elseif id == "Kit_PackLine" then
		for i, p in { { -2, 0, 0 }, { 0.6, 0, 0.3 }, { -0.7, 2.4, 0.1 }, { 2.8, 0, -0.4 } } do
			Kit.Part(m, { Name = "Crate", Size = Vector3.new(2.4, 2.4, 2.4), CFrame = base * CFrame.new(p[1], 1.2 + p[2], p[3]) * CFrame.Angles(0, i * 0.15, 0), Color = if i % 2 == 0 then wood else Color3.fromRGB(150, 104, 64), Material = Enum.Material.WoodPlanks, CanCollide = p[2] == 0 })
		end
		Kit.Part(m, { Name = "Tape", Size = Vector3.new(0.7, 0.7, 0.3), CFrame = base * CFrame.new(-0.7, 4.85, 0.1), Color = Color3.fromRGB(230, 190, 90), CanCollide = false })
	else
		Kit.Part(m, { Name = "Cooler", Size = Vector3.new(6, 3, 3.6), CFrame = base * CFrame.new(0, 1.5, 0), Color = Color3.fromRGB(240, 248, 255) })
		Kit.Part(m, { Name = "Lid", Size = Vector3.new(6.2, 0.5, 3.8), CFrame = base * CFrame.new(0, 3.25, 0), Color = Color3.fromRGB(60, 140, 230), CanCollide = false })
		Kit.Part(m, { Name = "Ice", Size = Vector3.new(5, 0.4, 2.8), CFrame = base * CFrame.new(0, 3.6, 0), Color = Color3.fromRGB(190, 235, 255), Material = Enum.Material.Ice, Transparency = 0.2, CanCollide = false })
		local frost = Instance.new("ParticleEmitter")
		frost.Texture = "rbxasset://textures/particles/smoke_main.dds"
		frost.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
		frost.Transparency = NumberSequence.new(0.7, 1)
		frost.Size = NumberSequence.new(0.6, 1.6)
		frost.Lifetime = NumberRange.new(1.2, 2)
		frost.Rate = 6
		frost.Speed = NumberRange.new(0.6, 1.2)
		frost.Parent = m:FindFirstChild("Ice")
	end
end
for id in TycoonBuilder.LoftLines do
	builders[id] = function(m, L)
		(require(ServerStorage.FlowBuild) :: any).Loft(m, L, id, station)
		m:SetAttribute("FlowLoft", true)
	end
end
-- STATION WORKERS (23 Dec): the workers themselves are client-side (StarterPlayerScripts.StationWorkers, like the dock
-- crew); the server only builds the Cutter's chopping block and the Packer's bench (ReplicatedStorage.WorkerLayout).
-- Attribute StationWorker = role: ConveyorFlow adds a fish stop at the worker, StationWorkers renders them.
do
	local WL = require(ReplicatedStorage:WaitForChild("WorkerLayout")) :: any
	local wood, dark, honey = Color3.fromHex("96623a"), Color3.fromHex("69442a"), Color3.fromHex("c68c54")
	local function solid(m: Model, cf: CFrame, size: Vector3)
		local c = Kit.Part(m, { Name = "Collider", Size = size, CFrame = cf, Transparency = 1, CanCollide = true, CastShadow = false })
		c.CanTouch = false
	end
	for _, r in WL.Roles do
		builders[r.id] = function(m, L)
			m:SetAttribute("StationWorker", r.role)
			local y0 = WL.Floor
			local base = L(WL.BenchX, y0, r.s)
			if r.bench == "Block" then -- big end-grain chopping block on a squat base + a fish tub
				Kit.Part(m, { Name = "Block base", Size = Vector3.new(2.4, 1.2, 2.4), CFrame = base * CFrame.new(0, 0.6, 0), Color = dark, Material = Enum.Material.Wood, CanCollide = false })
				Kit.Part(m, { Name = "Chopping block", Shape = "Cylinder", Size = Vector3.new(1.9, 2.7, 2.7), CFrame = base * CFrame.new(0, 2.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = honey, Material = Enum.Material.Wood, CanCollide = false })
				Kit.Part(m, { Name = "Block top", Shape = "Cylinder", Size = Vector3.new(0.06, 2.55, 2.55), CFrame = base * CFrame.new(0, 3.02, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromHex("e2b27a"), Material = Enum.Material.WoodPlanks, CanCollide = false })
				for _, k in { -1, 1 } do
					Kit.Part(m, { Name = "Hoop", Shape = "Cylinder", Size = Vector3.new(0.16, 2.78, 2.78), CFrame = base * CFrame.new(0, 2.05 + k * 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromHex("3e444e"), Material = Enum.Material.Metal, CanCollide = false })
				end
				local tub = L(WL.BenchX - 0.6, y0, r.s + 2.3)
				Kit.Part(m, { Name = "Fish tub", Shape = "Cylinder", Size = Vector3.new(1.3, 1.6, 1.6), CFrame = tub * CFrame.new(0, 0.65, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromHex("2874a3"), Material = Enum.Material.SmoothPlastic, CanCollide = false })
				Kit.Part(m, { Name = "Tub ice", Shape = "Cylinder", Size = Vector3.new(0.1, 1.4, 1.4), CFrame = tub * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromHex("d6f3ff"), Material = Enum.Material.Ice, CanCollide = false })
				solid(m, base * CFrame.new(0, 1.5, 0), Vector3.new(2.7, 3, 2.7))
			elseif r.bench == "Bench" then -- packing bench: top at 3.0, a stack of flat crates and a tape roll
				Kit.Part(m, { Name = "Bench top", Size = Vector3.new(2.6, 0.25, 3.4), CFrame = base * CFrame.new(0, 2.88, 0), Color = honey, Material = Enum.Material.WoodPlanks, CanCollide = false })
				for _, x in { -1.1, 1.1 } do
					for _, z in { -1.5, 1.5 } do
						Kit.Part(m, { Name = "Leg", Size = Vector3.new(0.3, 2.75, 0.3), CFrame = base * CFrame.new(x, 1.375, z), Color = dark, Material = Enum.Material.Wood, CanCollide = false })
					end
				end
				Kit.Part(m, { Name = "Shelf", Size = Vector3.new(2.4, 0.15, 3.2), CFrame = base * CFrame.new(0, 0.7, 0), Color = wood, Material = Enum.Material.WoodPlanks, CanCollide = false })
				for i, p in { { -0.8, 1.13, 0 }, { 0.7, 1.13, 0.06 }, { -0.75, 1.84, -0.05 } } do -- empty crates waiting on the shelf
					Kit.Part(m, { Name = "Spare crate", Size = Vector3.new(1.9, 0.7, 1.0), CFrame = base * CFrame.new(0, p[2], p[1]) * CFrame.Angles(0, p[3], 0), Color = if i == 2 then wood else honey, Material = Enum.Material.WoodPlanks, CanCollide = false })
				end
				Kit.Part(m, { Name = "Tape roll", Shape = "Cylinder", Size = Vector3.new(0.35, 0.7, 0.7), CFrame = base * CFrame.new(-0.7, 3.2, 1.3), Color = Color3.fromHex("ffcf84"), CanCollide = false })
				solid(m, base * CFrame.new(0, 1.5, 0), Vector3.new(2.6, 3, 3.4))
			end
		end
	end
end

local HouseKit = ServerStorage:WaitForChild("HouseModels"):WaitForChild("Kit")
TycoonBuilder.HouseCF = CFrame.new(0, 0.15, 0) * INLAND -- plot-local (x, y, -s): origin at the plot centre, 0.15 above the floor (no z-fighting)
TycoonBuilder.KitPieces = { -- build order (manifest.json buildOrder)
	"Deck", "Pier", "Stairs", "WallFront", "WallBack", "WallLeft", "WallRight", "Door",
	"Window1", "Window2", "Window3", "Window4", "Gable", "RoofLeft", "RoofRight", "PorchRoof",
	"Chimney", "Railings", "Lanterns", "FishSign", "Counter", "Shelf", "Rug", "ShipWheel",
	"Barrels", "PierRailings", "PierLights", "LifeRing",
}
local function houseCF(L: LFn): CFrame
	return L(0, 0.15, 0) * INLAND -- footprint centre = plot centre; the kit is stored at 1.35x
end
-- Only the marina and ruins still use the imported kit.
local function placeKit(m: Model, id: string, cf: CFrame)
	local src = HouseKit:FindFirstChild(id) :: Model?
	if not src then
		warn("[TycoonBuilder] missing HouseModels.Kit." .. id)
		return
	end
	local details = ServerStorage.HarborDetails:FindFirstChild(id)
	if details and details:IsA("Model") then
		local extras = details:Clone()
		extras:PivotTo(cf * INLAND)
		extras.Parent = m
	end
	local copy = src:Clone()
	copy:PivotTo(cf)
	copy.Parent = m
end
for _,id in {"Pier","PierLights","LifeRing"} do
	builders["Kit_"..id] = function(m,L) placeKit(m,id,houseCF(L)) end
end
-- DOCK IN STEPS (22 Dec): the free Kit_Pier is now only a short starter jetty (ServerStorage.Marina); the wide kit
-- pier mesh is bought as Dock_MainPier (it Replaces the jetty), the rest of the marina as Dock_* pads (Marina.Build).
builders.Dock_MainPier = function(m,L) placeKit(m,"Pier",houseCF(L)) end

-- RETIRED (shack kit replaces them; GameConfig still lists the buttons until the scripter swaps them):
-- the old v1 shack pieces and the small dock + extension now build nothing. The kit Pier is the dock.
-- (their buttons are gone from GameConfig; old saves are migrated in Data. Kept as no-ops for safety.)
builders.ShackFloor = function() end
builders.ShackWalls = function() end
builders.ShackRoof = function() end
builders.DockPlanks = function() end
builders.DockExtension = function() end

builders.RodRack = function(m, L)
	local base = L(-44, 0, 8) * CFrame.Angles(0, -math.pi / 2, 0) -- left band, faces the house
	Kit.Part(m, { Name = "RackBase", Size = Vector3.new(12, 1, 2.4), CFrame = base * CFrame.new(0, 0.5, 0), Color = C.WoodDark, Material = Enum.Material.WoodPlanks })
	for _, x in { -5.6, 5.6 } do
		Kit.Part(m, { Name = "Side", Size = Vector3.new(0.6, 7, 0.6), CFrame = base * CFrame.new(x, 3.5, 0.6), Color = C.WoodDark })
	end
	Kit.Part(m, { Name = "Rail", Size = Vector3.new(11.8, 0.6, 0.8), CFrame = base * CFrame.new(0, 6, 0.6), Color = C.Wood })
	-- Plots.RefreshRack puts the rods on it (owned ones real, locked ones as ghosts)
	m:SetAttribute("RackCF", base)
	local _, label = Kit.Sign(m, base * CFrame.new(0, 11.6, 0.6), 6, 1.6, "🎣 RODS")
	for _, x in { -5.6, 5.6 } do
		Kit.Part(m, { Name = "SignPost", Size = Vector3.new(0.4, 4.6, 0.4), CFrame = base * CFrame.new(x, 9.3, 0.6), Color = C.WoodDark })
	end
	label.TextColor3 = Color3.fromRGB(150, 230, 255)
end

-- HOME DECOR PADS (22 Dec, Daniel: "when you buy floor, you already have these things on your floor").
-- These props used to come free with Kit_Deck (WorkshopWings); each is now its own pad with a job.
local DECO_FLOOR = 3.795 -- workshop floor top (WorkshopWings floor)
local deckWood, deckDark, deckHoney = Color3.fromHex("96623a"), Color3.fromHex("69442a"), Color3.fromHex("c68c54")
-- Rod Counter: the tackle bench in the back-left corner. Plots.RefreshRack stands the rods you OWN on it
-- (no ghosts); each owned rod has an Equip prompt.
builders.Deco_RodRack = function(m, L)
	local base = L(-46, DECO_FLOOR, 44.9) -- 23 Dec: s 44.9 keeps worktop/rod rail clear of the gallery post at (-40, 48)
	Kit.Part(m, { Name = "Tackle bench", Size = Vector3.new(16, 3.2, 4), CFrame = base * CFrame.new(0, 1.6, 0), Color = deckDark, Material = Enum.Material.WoodPlanks })
	Kit.Part(m, { Name = "Worktop", Size = Vector3.new(17, 0.4, 5), CFrame = base * CFrame.new(0, 3.4, 0), Color = deckHoney, Material = Enum.Material.WoodPlanks })
	for _, x in { -8, 8 } do
		Kit.Part(m, { Name = "Rail post", Size = Vector3.new(0.5, 6, 0.5), CFrame = base * CFrame.new(x, 6.6, -2), Color = deckDark, Material = Enum.Material.Wood })
	end
	Kit.Part(m, { Name = "Rod rail", Size = Vector3.new(16.5, 0.4, 0.5), CFrame = base * CFrame.new(0, 9.4, -2), Color = deckWood, Material = Enum.Material.Wood })
	m:SetAttribute("RackCF", base * CFrame.new(0, 3.6, -0.6)) -- (local -Z = towards the sea = the bench's back)
	m:SetAttribute("OwnedOnly", true)
	local _, label = Kit.Sign(m, base * CFrame.new(0, 10.5, -2.2) * CFrame.Angles(0, math.pi, 0), 6, 1.4, "🎣 MY RODS") -- 23 Dec: y 10.5 sits on the rod rail (was 0.7 above it)
	label.TextColor3 = Color3.fromRGB(150, 230, 255)
end
-- Notice Board: on the front wall's solid left panel (x -60..-44), inside. Five notes; NoticeBoardClient
-- writes the player's current tasks and goals on them (Note1..Note5, SurfaceGui on the Front face).
builders.Deco_NoticeBoard = function(m, L)
	-- 23 Dec: 13 wide at x -51.5 (-58..-45) so it clears the corner post (x -58.7) and the window sill/mullion (x -44.5)
	local base = L(-51.5, DECO_FLOOR, -55.2) -- back of the board touches the wall's inner face (s -55.5)
	Kit.Part(m, { Name = "Board", Size = Vector3.new(13, 8, 0.6), CFrame = base * CFrame.new(0, 6.6, 0), Color = deckDark, Material = Enum.Material.Wood })
	Kit.Part(m, { Name = "Frame", Size = Vector3.new(13.6, 0.5, 0.8), CFrame = base * CFrame.new(0, 10.6, -0.1), Color = deckWood, Material = Enum.Material.Wood })
	Kit.Part(m, { Name = "Frame", Size = Vector3.new(13.6, 0.5, 0.8), CFrame = base * CFrame.new(0, 2.6, -0.1), Color = deckWood, Material = Enum.Material.Wood })
	for j = 1, 5 do -- Note1 on the left as you face the board
		local note = Kit.Part(m, { Name = "Note" .. j, Size = Vector3.new(2.3, 4.6, 0.1), CFrame = base * CFrame.new(5.2 - (j - 1) * 2.6, 6.4 + (j % 2) * 0.3, -0.36) * CFrame.Angles(0, 0, math.rad((j % 3 - 1) * 2)), Color = Color3.fromHex("fff0cb"), Material = Enum.Material.SmoothPlastic, CanCollide = false })
		note.CastShadow = false
		Kit.Part(m, { Name = "Pin", Shape = "Ball", Size = Vector3.one * 0.35, CFrame = note.CFrame * CFrame.new(0, 2, -0.12), Color = Color3.fromRGB(230, 70, 60), CanCollide = false })
	end
	local _, label = Kit.Sign(m, base * CFrame.new(0, 11.8, 0), 6.5, 1.4, "📋 NOTICE BOARD") -- 23 Dec: on the board's top frame, back on the wall (was 0.2 above / 0.3 off)
	label.TextColor3 = Color3.fromRGB(255, 230, 150)
	m:SetAttribute("NoticeBoard", true)
end
-- Trophy Shelf (Angler Trophies, 22 Dec): Blender shelf (ServerStorage.TrophyShelfKit, asset 71566808236249, source
-- Fish-tycoon/models/trophyshelf) against the right wall's inner face (x 59), front-right corner of the Harbor Lodge,
-- facing into the room. Server.Trophies stands the trophies on it (ShelfCF = the shelf's floor centre, front = -Z).
builders.Deco_TrophyShelf = function(m, L)
	local kit = ServerStorage:FindFirstChild("TrophyShelfKit")
	local src = kit and kit:FindFirstChild("Shelf")
	if not src then
		warn("[TycoonBuilder] ServerStorage.TrophyShelfKit is missing")
		return
	end
	local base = L(57.35, DECO_FLOOR, -30) * CFrame.Angles(0, math.pi / 2, 0) -- back (+Z) against the wall
	local shelf = (src :: Model):Clone()
	shelf:PivotTo(base)
	shelf:ScaleTo(0.9) -- 15.8 tall: clears the loft gallery underside (plot y 20.8) by ~1.2 studs
	shelf.Parent = m
	m:SetAttribute("ShelfCF", base)
	m:SetAttribute("ShelfScale", 0.9)
end

builders.BaitBucket = function(m, L)
	local base = L(12, 0, 44)
	Kit.Column(m, base, 2.6, 2.6, Color3.fromRGB(70, 130, 210), Enum.Material.Metal, "Bucket")
	Kit.Column(m, base * CFrame.new(0, 2.3, 0), 0.4, 2.3, Color3.fromRGB(110, 75, 45), Enum.Material.Ground, "Dirt")
	for i = 1, 4 do
		local a = i * 1.6
		Kit.Part(m, { Name = "Worm", Size = Vector3.new(0.3, 0.3, 1.1), CFrame = base * CFrame.new(math.cos(a) * 0.5, 2.75, math.sin(a) * 0.5) * CFrame.Angles(0.6, a, 0), Color = Color3.fromRGB(240, 130, 150) })
	end
	Kit.Part(m, { Name = "Handle", Size = Vector3.new(2.8, 0.15, 0.15), CFrame = base * CFrame.new(0, 3.4, 0), Color = C.Stone, Material = Enum.Material.Metal })
end

builders.SmallAquarium = function(m, L)
	tank(m, L(44, 0, 2) * CFrame.Angles(0, math.pi / 2, 0), 8, 4.4, 4, "Small")
end

builders.FishCooler = function(m, L)
	local base = L(-13, 0, 44)
	Kit.Part(m, { Name = "Cooler", Size = Vector3.new(3.6, 2.4, 2.4), CFrame = base * CFrame.new(0, 1.2, 0), Color = C.White })
	Kit.Part(m, { Name = "Lid", Size = Vector3.new(3.8, 0.6, 2.6), CFrame = base * CFrame.new(0, 2.7, 0), Color = Color3.fromRGB(60, 140, 230) })
	Kit.Part(m, { Name = "Handle", Size = Vector3.new(2, 0.3, 0.4), CFrame = base * CFrame.new(0, 3.15, 0), Color = Color3.fromRGB(40, 100, 190) })
end

builders.BigAquarium = function(m, L)
	tank(m, L(44, 0, -10) * CFrame.Angles(0, math.pi / 2, 0), 12, 5.5, 5, "Big")
end

-- The Sea Map: a wooden board with a painted map (made of parts). Its prompt opens the travel list.
-- 22 Dec (Daniel): no longer a free start piece. It is the Deco_SeaMap pad (shows just before the first chart);
-- "SeaMap" stays in StartPieces for old code paths but builds nothing.
builders.SeaMap = function() end
builders.Deco_SeaMap = function(m, L)
	local cf = TycoonBuilder.SeaMapCF
	local base = L(cf.X, cf.Y, cf.Z) * cf.Rotation -- board front faces -Z of `base`
	for _, x in { -2.5, 2.5 } do
		Kit.Column(m, base * CFrame.new(x, 0, 0.3), 7, 0.7, C.WoodDark, Enum.Material.Wood, "Post")
	end
	local board = Kit.Part(m, { Name = "Board", Size = Vector3.new(5.6, 3.8, 0.4), CFrame = base * CFrame.new(0, 4.6, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	Kit.Part(m, { Name = "Frame", Size = Vector3.new(6.2, 4.4, 0.3), CFrame = base * CFrame.new(0, 4.6, 0.15), Color = C.WoodDark, Material = Enum.Material.Wood })
	-- painted map, a hair in front of the board (-Z)
	local function paint(name: string, x: number, y: number, w: number, h: number, color: Color3, layer: number, shape: string?)
		Kit.Part(m, { Name = name, Shape = shape, Size = Vector3.new(w, h, 0.08), CFrame = base * CFrame.new(x, 4.6 + y, -0.22 - layer * 0.04), Color = color, CanCollide = false, CastShadow = false })
	end
	paint("MapSea", 0, 0, 5, 3.2, Color3.fromRGB(70, 165, 225), 0)
	paint("MapWave", -1.6, 1.1, 0.9, 0.12, Color3.fromRGB(190, 230, 255), 1)
	paint("MapWave", 1.5, -1.2, 0.9, 0.12, Color3.fromRGB(190, 230, 255), 1)
	paint("IslandSand", -1.4, -0.4, 1.5, 1.1, C.Sand, 1)
	paint("IslandGrass", -1.4, -0.3, 0.9, 0.6, C.Grass, 2)
	paint("IslandSand", 0.9, 0.7, 1.2, 0.9, C.Sand, 1)
	paint("IslandGrass", 0.9, 0.75, 0.6, 0.45, C.Pine, 2)
	paint("IslandSand", 1.5, -0.5, 1.0, 0.7, C.Sand, 1)
	paint("IslandRock", 1.5, -0.45, 0.5, 0.4, C.Rock, 2)
	-- dotted route and the red X
	for i, p in { { -0.7, -0.2 }, { -0.2, 0.15 }, { 0.2, 0.35 }, { 0.5, 0.5 } } do
		paint("Route" .. i, p[1], p[2], 0.2, 0.2, Color3.fromRGB(255, 245, 210), 3, "Ball")
	end
	local xCF = base * CFrame.new(1.0, 4.6 + 0.65, -0.34)
	for _, a in { math.rad(45), math.rad(-45) } do
		Kit.Part(m, { Name = "MapX", Size = Vector3.new(0.55, 0.12, 0.06), CFrame = xCF * CFrame.Angles(0, 0, a), Color = C.Red, CanCollide = false, CastShadow = false })
	end
	local _, label = Kit.Sign(m, base * CFrame.new(0, 7.7, 0), 4.6, 1.2, "🧭 SEA MAP")
	label.TextColor3 = Color3.fromRGB(150, 230, 255)
	prompt(board, "SeaMapPrompt", "Open Sea Map", "Travel", 12)
end

-- Boats: a mooring post on the dock (with a Launch prompt); the boat itself is spawned
-- in the water next to it by the Boats module. Spots are (x, s) on the dock and (x, y, s) in the water.
TycoonBuilder.Moorings = {
	-- on the shack kit pier (x -5..5, s 20..70), inside its rope rails
	Rowboat = Vector2.new(-7, 75),
	Speedboat = Vector2.new(7, 91),
	Trawler = Vector2.new(0, 126), -- pier end (pier runs to s 87.75)
}
TycoonBuilder.BoatSpawns = { -- hulls clear the wet sand (water starts at s ~51)
	Rowboat = Vector3.new(-15.5, WATER_LOCAL_Y, 75),
	Speedboat = Vector3.new(15.5, WATER_LOCAL_Y, 91),
	Trawler = Vector3.new(0, WATER_LOCAL_Y, 146.5),
}
local levels:{[string]:number}={}
TycoonBuilder.PadLevels = levels -- pad heights (plot y); Server.Night adds its night pads here
local spots=TycoonBuilder.ButtonSpots
spots.ClearDebris=Vector2.new(10,-63)
spots.Kit_Deck=Vector2.new(17,-66)
local function deckButton(id:string,x:number,s:number)
	spots[id]=Vector2.new(x,s)
	levels[id]=3.795
end
local floorSpots = {
	Stairs={-13,28}, Pier={-25,35}, WallFront={-14,-46}, WallBack={-14,35},
	WallLeft={-36,-12}, WallRight={48,0}, Door={-14,-35},
	Window1={-34,-50}, Window2={46,-40}, Window3={-36,40}, Window4={46,40},
	Gable={-14,-25}, RoofLeft={-26,-25}, RoofRight={44,-25},
	PorchRoof={-25,-46}, Chimney={-39,-33}, Railings={52,25}, Lanterns={-25,12}, -- Chimney: under its stack (-38,-31)
	FishSign={11,-50}, Counter={12,0}, Shelf={-35,-28}, Rug={-26,-29}, -- FishSign: inside the front wall it hangs on; Rug: at the rug's edge
	ShipWheel={42,12}, Barrels={-35,30}, Supports={-26,-15}, Loft={-36,-21},
}
for name,pos in floorSpots do deckButton("Kit_"..name,pos[1],pos[2]) end
for i,id in {"Kit_LoftTrim","Kit_DryingRack"} do
	spots[id]=Vector2.new(-40+i*10,16)
	levels[id]=21.795
end
for _, st in (require(ReplicatedStorage:WaitForChild("FlowLayout")) :: any).Stations do -- beside each station on the gallery
	spots[st.id]=Vector2.new((require(ReplicatedStorage.FlowLayout) :: any).PadX, st.s)
	levels[st.id]=21.795
end
for _, r in (require(ReplicatedStorage:WaitForChild("WorkerLayout")) :: any).Roles do -- station workers: beside their spot
	spots[r.id]=Vector2.new((require(ReplicatedStorage.WorkerLayout) :: any).PadX, r.s)
	levels[r.id]=21.795
end
deckButton("SellStand",12,38)
deckButton("BeltMotor",12,32)
deckButton("BeltIce",12,22)
deckButton("BeltAuto",12,44)
deckButton("CrewHire",-14,48)
deckButton("CrewCrate",34.5,41) -- beside the crates at the belt end (x 28..31, s 43..48)
deckButton("Blaster",-30,52) -- clear of the rod counter bench (x -54..-38, s 44..48)
-- decor pads (22 Dec): beside the prop each one builds, never under it
deckButton("Deco_SeaMap",14,50) -- beside the Sea Map board (21, 52), clear of the belt end (x 18..31, s <= 45)
deckButton("Deco_RodRack",-52,39.5) -- in front of the tackle bench (x -54..-38, s 44..48); rod pads stand at (-46, 35)
deckButton("Deco_NoticeBoard",-51.3,-49) -- in front of the notice board on the front wall
deckButton("Deco_TrophyShelf",49,-30) -- in front of the trophy shelf (shelf front at x ~55.6, s -39.4..-20.6)
-- just past the gantry's front (crate) end at s -27.7, left of the main belt, clear of the belt (x 18.5) and the x 12 pad column
for _, id in {"BeltLine2", "BeltLine3", "BeltLine4"} do deckButton(id, 15.5, -31) end -- one shows at a time
-- River plot pads (river plot L): the next cabin piece by the entrance path, extras beside it
for _, def in GameConfig.RiverButtons do
	-- beside the path (x = +-3.5) so walking to the door never buys anything
	spots[def.Id] = if def.Id == "River_Crew" then Vector2.new(-19, -31) elseif def.Id == "River_Smokehouse" then Vector2.new(12, -31) else Vector2.new(-11, -31)
	levels[def.Id] = 0
end
for id, at in (require(ServerStorage.RiverRoomBuild) :: any).Pads do spots[id] = at end -- V2 River room pads, beside each room
spots.Kit_PierRailings=Vector2.new(-5,65)
spots.Kit_PierLights=Vector2.new(5,74)
spots.Kit_LifeRing=Vector2.new(-5,81)
-- Dock pads (plot x, s), on the jetty spur / main pier edges, clear of the walkway, rails, moorings and piles.
-- Pads of one V2 list show one at a time, so they share a spot.
for id,pos in {Dock_MainPier={-8.5,82},Dock_LeftPier={-6.5,80.5},Dock_RightPier={6.5,92},
	Dock_Boat1={-6.5,106},Dock_Boat2={-6.5,106},Dock_Boat3={-6.5,106},Dock_Lanterns={6.5,102},Dock_Cargo={6.5,102}} do
	spots[id]=Vector2.new(pos[1],pos[2])
	levels[id]=0.15
end
for _,offer in GameConfig.Buttons do
	if offer.Kind=="Rod" then deckButton(offer.Id,-46,35)
	elseif offer.Kind=="Water" then deckButton(offer.Id,42,26)
	elseif offer.Kind=="Boat" then spots[offer.Id]=Vector2.new(5,70) end
end
for id,point in TycoonBuilder.Moorings do TycoonBuilder.Moorings[id]=point+Vector2.new(0,dockShift) end
for id,point in TycoonBuilder.BoatSpawns do TycoonBuilder.BoatSpawns[id]=point+Vector3.new(0,0,dockShift) end
-- Interrupted railing runs leave the two side docks and boarding points open.
local function rails(m:Model,L:LFn)
	for _,run in {{-1,34,56},{-1,65,70},{-1,81,128},{1,34,66},{1,78,85},{1,97,128}} do
		local x=run[1]*9.75
		local count=math.ceil((run[3]-run[2])/10)
		local span=(run[3]-run[2])/count
		for i=0,count do
			local s=run[2]+i*span
			Kit.Column(m,L(x,0,s),3.25,.78,C.WoodDark,Enum.Material.Wood,"Bollard")
			Kit.Column(m,L(x,3.25,s),.18,.85,C.White,Enum.Material.SmoothPlastic,"Cap")
			if i>0 then
				local cord=Kit.Part(m,{Name="Hawser",Size=Vector3.new(.23,.23,span),CFrame=L(x,2.4,s-span/2),Color=Color3.fromRGB(228,202,147),Material=Enum.Material.Fabric,CanCollide=false})
				cord.CastShadow=false
			end
		end
	end
end
local function mooring(m: Model, L: LFn, boatId: string)
	local spot = TycoonBuilder.Moorings[boatId]
	local def = GameConfig.BoatById[boatId]
	local base = L(spot.X, 0, spot.Y)
	local post = Kit.Part(m, { Name = "Post", Shape = "Cylinder", Size = Vector3.new(3.4, 0.9, 0.9), CFrame = base * CFrame.new(0, 1.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = C.WoodDark, Material = Enum.Material.Wood })
	Kit.Part(m, { Name = "Cap", Shape = "Cylinder", Size = Vector3.new(0.3, 1.1, 1.1), CFrame = base * CFrame.new(0, 3.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = GOLD, Material = Enum.Material.Metal })
	Kit.Part(m, { Name = "Rope", Shape = "Cylinder", Size = Vector3.new(0.35, 1.15, 1.15), CFrame = base * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(215, 190, 140), Material = Enum.Material.Fabric })
	local emoji = if boatId == "Speedboat" then "🚤" elseif boatId == "Trawler" then "🛳️" else "🛶"
	local _, label = Kit.Sign(m, base * CFrame.new(0, 4.6, 0) * INLAND, 5.6, 1.5, emoji .. " " .. string.upper(def.Name)) -- 23 Dec: y 4.6 sits on the cap (was 0.8 above the post)
	label.TextColor3 = Color3.fromRGB(140, 220, 255)
	local p = prompt(post, "LaunchPrompt", "Launch Boat", def.Name, 10)
	p:SetAttribute("BoatId", boatId)
end

builders.CrystalAquarium = function(m, L)
	-- right side, behind the Big Aquarium; faces inland like the other tanks
	local base = L(44, 0, -25) * CFrame.Angles(0, math.pi / 2, 0)
	tank(m, base, 9, 5, 4, "Crystal")
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Edge" or p.Name == "Lid") then
			p.Color = Color3.fromRGB(190, 140, 255)
			p.Material = Enum.Material.Neon
		elseif p:IsA("BasePart") and p.Name == "Stand" then
			p.Color = Color3.fromRGB(70, 50, 120)
			p.Material = Enum.Material.Marble
		end
	end
	for i = 1, 4 do
		local a = i * math.pi / 2 + 0.4
		Kit.Part(m, { Name = "Crystal", Size = Vector3.new(0.8, 2.2 + i * 0.3, 0.8), CFrame = base * CFrame.new(math.cos(a) * 5.6, 1.2, math.sin(a) * 3.2) * CFrame.Angles(0.2, a, 0.15), Color = Color3.fromRGB(200, 160, 255), Material = Enum.Material.Glass, Transparency = 0.2 })
	end
	local _, label = Kit.Sign(m, base * CFrame.new(0, 9.4, 0), 6, 1.4, "💎 CRYSTAL TANK")
	label.TextColor3 = Color3.fromRGB(220, 190, 255)
end

builders.GiantAquarium = function(m, L)
	local base = L(-39, 0, -23)
	local r, h = 5, 17
	Kit.Column(m, base, 2, r * 2 + 2, C.Stone, Enum.Material.Cobblestone, "Base")
	local tb = base * CFrame.new(0, 2, 0)
	Kit.Column(m, tb, 0.6, r * 2, C.Sand, Enum.Material.Sand, "Sand")
	local water = Kit.Column(m, tb * CFrame.new(0, 0.6, 0), h - 1.4, r * 2 - 0.3, Color3.fromRGB(80, 170, 255), Enum.Material.Glass, "TankWater")
	water.Transparency = 0.75
	water.CanCollide = false
	water.CastShadow = false
	local glass = Kit.Column(m, tb, h, r * 2, Color3.fromRGB(210, 240, 255), Enum.Material.Glass, "Glass")
	glass.Transparency = 0.85
	glass.CastShadow = false
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		Kit.Part(m, { Name = "Rib", Size = Vector3.new(0.5, h, 0.5), CFrame = tb * CFrame.new(math.cos(a) * r, h / 2, math.sin(a) * r), Color = C.WoodDark })
	end
	-- glowing mythic crown
	local ring = Kit.Column(m, tb * CFrame.new(0, h, 0), 1, r * 2 + 0.8, Color3.fromRGB(255, 60, 90), Enum.Material.Neon, "MythicRing")
	ring.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 90, 140)
	light.Range = 22
	light.Brightness = 1.6
	light.Parent = ring
	local gradientColors = { Color3.fromRGB(255, 60, 80), Color3.fromRGB(255, 196, 40), Color3.fromRGB(85, 214, 90), Color3.fromRGB(64, 156, 255), Color3.fromRGB(176, 92, 255) }
	for i, c in gradientColors do
		local a = i / #gradientColors * math.pi * 2
		local gem = Kit.Part(m, { Name = "Gem", Shape = "Ball", Size = Vector3.one * 1.3, CFrame = tb * CFrame.new(math.cos(a) * (r + 0.4), h + 1, math.sin(a) * (r + 0.4)), Color = c, Material = Enum.Material.Neon })
		gem.CastShadow = false
	end
	Kit.Part(m, { Name = "Cap", Size = Vector3.new(4, 1.4, 4), CFrame = tb * CFrame.new(0, h + 1, 0) * CFrame.Angles(0, math.rad(45), 0), Color = C.WoodDark })
	local zone = Kit.Part(m, { Name = "SwimZone", Size = Vector3.new(r * 1.2, h - 3, r * 1.2), CFrame = tb * CFrame.new(0, h / 2, 0), Transparency = 1, CanCollide = false, CastShadow = false })
	zone.CanQuery = false
	zone.CanTouch = false
	local fish = Instance.new("Folder")
	fish.Name = "Fish"
	fish.Parent = m
	m:SetAttribute("TankId", "Giant")
	prompt(m:FindFirstChild("Base") :: Instance, "TankPrompt", "Manage", "Giant Aquarium", 14)
end

builders.Lighthouse = function(m, L)
	local base = L(-21, 0, 23 + SEA)
	local h = 30
	Kit.Column(m, base, 1.5, 11, C.Stone, Enum.Material.Cobblestone, "Base")
	local y = 1.5
	local i = 0
	while y < h do
		local d = 8 - (y / h) * 2.5
		Kit.Column(m, base * CFrame.new(0, y, 0), 4, d, i % 2 == 0 and C.White or C.Red, nil, "Stripe")
		y += 4
		i += 1
	end
	Kit.Column(m, base * CFrame.new(0, y, 0), 0.8, 8, C.WoodDark, nil, "Balcony")
	local lamp = Kit.Column(m, base * CFrame.new(0, y + 0.8, 0), 4, 4.4, Color3.fromRGB(255, 240, 170), Enum.Material.Neon, "Lamp")
	lamp.CastShadow = false
	local light = Instance.new("SpotLight")
	light.Range = 60
	light.Brightness = 4
	light.Angle = 40
	light.Face = Enum.NormalId.Back
	light.Color = Color3.fromRGB(255, 240, 180)
	light.Parent = lamp
	local glow = Instance.new("PointLight")
	glow.Range = 18
	glow.Brightness = 2
	glow.Color = Color3.fromRGB(255, 230, 150)
	glow.Parent = lamp
	Kit.PyramidRoof(m, base * CFrame.new(0, y + 4.8, 0), 6.5, 4, C.Red)
	-- high up on the tower (above the Rod Rack), turned towards the plot centre so it reads from the spawn
	local dir = Vector3.new(21, 0, 28 + SEA).Unit -- plot-space direction from the lighthouse to the centre (x, -s)
	local yaw = math.atan2(-dir.X, -dir.Z)
	local _, label = Kit.Sign(m, base * CFrame.new(dir.X * 4, 15, dir.Z * 4) * CFrame.Angles(0, yaw, 0), 7, 1.8, "🌟 REBIRTH")
	label.TextColor3 = Color3.fromRGB(255, 230, 120)
	prompt(m:FindFirstChild("Base") :: Instance, "RebirthPrompt", "Rebirth", "Lighthouse", 14)
end

---------------------------------------------------------------------
-- PLACEHOLDERS (gameplay-scripter): plain boxes at the right size and spot.
-- world-builder: replace each `builders.X = placeholder(...)` with a real builder.
-- Each box: { x, s, sizeX, sizeY, sizeZ, y? (bottom, default 0) } in plot space.
-- House pieces all sit in the back-left (right edge x = -4.5, back edge s = -25.5),
-- clear of the spawn walkway (x -3..2) and the plot sign (x -25..-13, s -30.5).
---------------------------------------------------------------------
local function placeholder(color: Color3, boxes: { { number } }): (Model, LFn, boolean) -> ()
	return function(m, L)
		local first: BasePart? = nil
		for i, b in boxes do
			local size = Vector3.new(b[3], b[4], b[5])
			local p = Kit.Part(m, { Name = if i == 1 then "Placeholder" else "Placeholder" .. i, Size = size, CFrame = L(b[1], (b[6] or 0) + b[4] / 2, b[2]), Color = color, Material = Enum.Material.SmoothPlastic })
			first = first or p
		end
		local tag = Instance.new("BillboardGui")
		tag.Name = "PlaceholderLabel"
		tag.Size = UDim2.new(8, 0, 1.4, 0)
		tag.StudsOffsetWorldSpace = Vector3.new(0, (first :: BasePart).Size.Y / 2 + 1, 0)
		tag.MaxDistance = 70
		tag.LightInfluence = 0
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0.3
		t.Text = m.Name
		t.Parent = tag
		tag.Parent = first
	end
end

local HOUSE = Color3.fromRGB(200, 170, 120)
local EXTRA = Color3.fromRGB(150, 200, 230)
-- house stages (most accurate: the world-builder models these first)
builders.BurntRuins = function(m, L)
	placeKit(m, "Ruins", houseCF(L)) -- burnt 34x20 shell on the house body footprint
end
builders.ClearDebris = function() end -- clearing just removes BurntRuins (its Replaces)
builders.Cabin = placeholder(HOUSE, { { -13, -15, 15, 10, 12 } })
builders.BeachHouse = placeholder(Color3.fromRGB(240, 220, 180), { { -14, -15.5, 18, 12, 13 } })
builders.Villa = placeholder(Color3.fromRGB(235, 235, 240), { { -15, -16, 21, 15, 15 } })
builders.Mansion = placeholder(Color3.fromRGB(250, 245, 230), { { -16, -17, 23, 20, 17 } })
-- dock: two wings beside the far end of the dock (x 6..16 each side, s 58..72)
builders.GrandDock = placeholder(C.WoodLight, { { -11.5, 64, 10, 0.5, 12 }, { 11.5, 70, 10, 0.5, 12 } })
-- extras
builders.Lantern = placeholder(Color3.fromRGB(255, 220, 120), { { -3.5, -11.8, 1, 5, 1 } })
builders.CabinPorch = placeholder(HOUSE, { { -13, -7.5, 15, 0.8, 3 } })
builders.Fence = placeholder(C.Wood, { { 39, 4, 1, 3, 24 } })
builders.SunDeck = placeholder(C.WoodLight, { { -32, -7, 14, 1, 6 } })
builders.LoungeChairs = placeholder(EXTRA, { { -32, -7, 8, 2, 3, 1 } })
builders.StringLights = placeholder(Color3.fromRGB(255, 240, 150), { { 0, 15 + SEA, 12, 0.4, 0.4, 9 } })
builders.InfinityPool = placeholder(Color3.fromRGB(80, 180, 240), { { 22, -33, 14, 1.5, 8 } })
builders.PalmGarden = placeholder(Color3.fromRGB(90, 170, 80), { { 34, -25, 8, 8, 8 } })
builders.Fountain = placeholder(EXTRA, { { -31, 5.5, 8, 4, 8 } })
builders.MansionGate = placeholder(C.Stone, { { -5, -27, 1, 10, 1 }, { 5, -27, 1, 10, 1 }, { 0, -27, 11, 1.2, 1, 10 } })

-- "More coming soon" board behind the house; shown by Plots once the shack is complete (not a button).
builders.ComingSoon = function(m, L)
	local base = L(0, 0, -27)
	Kit.Part(m, { Name = "PostL", Size = Vector3.new(0.6, 5, 0.6), CFrame = base * CFrame.new(-3.2, 2.5, 0), Color = C.WoodDark, Material = Enum.Material.Wood })
	Kit.Part(m, { Name = "PostR", Size = Vector3.new(0.6, 5, 0.6), CFrame = base * CFrame.new(3.2, 2.5, 0), Color = C.WoodDark, Material = Enum.Material.Wood })
	local board = Kit.Part(m, { Name = "Board", Size = Vector3.new(8, 3, 0.4), CFrame = base * CFrame.new(0, 4, 0), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.Parent = board
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "More coming soon!"
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = Color3.fromRGB(255, 245, 220)
		t.Parent = gui
	end
end

-- Builds the piece for `buttonId` (or a start piece such as BurntRuins) into a new Model under `parent`.
TycoonBuilder.Builders = builders -- Server.Night registers the Lighthouse + night pad pieces here
-- 23 Dec (build order worker; Daniel: "lights should not be bought before you get the second floor"): pieces (or
-- parts of them) that HANG on another piece. Built while that piece is missing (an old save, or a River room bought
-- before its lodge room) the model gets attribute WaitsFor = the support id and its builder leaves the hanging bits
-- out; Plots.buildPiece rebuilds it when the support is built. Ownership never changes.
TycoonBuilder.HangsOn = {
	Kit_Lanterns = "Kit_Loft", -- the six lanterns hang under the gallery floor
	River_PrepTable = "Lodge_StoneBase", -- its sign hangs on the stone room's back wall
	River_Oven1 = "Lodge_StoneBase", River_Oven2 = "Lodge_StoneBase", River_Oven3 = "Lodge_StoneBase", -- fish rods hang from its ceiling
	River_Shoppers = "River_Porch", -- the OPEN sign hangs under the porch roof
} :: { [string]: string }

function TycoonBuilder.Build(parent: Instance, buttonId: string, L: LFn, vip: boolean): Model?
	local def = GameConfig.ButtonById[buttonId]
	if def and def.Hidden then
		return nil -- hidden (not modelled yet): builds nothing
	end
	local kind = if def then def.Kind else "Piece"
	if kind == "Rod" or kind == "Water" or buttonId == "Blaster" then
		return nil -- rods go into your hotbar and onto the Rod Rack; waters are unlocked in d.waters (Sea Map)
	end
	local function dock(x:number,y:number,s:number) return L(x,y,s+dockShift) end
	local isDock=buttonId=="Dock_MainPier" or buttonId=="Kit_PierLights" or buttonId=="Kit_LifeRing"
	local place=if isDock then dock else L
	local m = Instance.new("Model")
	m.Name = buttonId
	local support = TycoonBuilder.HangsOn[buttonId]
	if support and not parent:FindFirstChild(support) then
		m:SetAttribute("WaitsFor", support) -- builders skip what would float (see HangsOn)
	end
	if kind == "Boat" then
		mooring(m, L, (def :: any).Boat :: string)
	elseif buttonId=="Kit_PierRailings" then
		rails(m,dock)
	elseif buttonId=="Kit_Pier" or (buttonId:sub(1,5)=="Dock_" and buttonId~="Dock_MainPier") then
		require(ServerStorage.Marina).Build(m,dock,buttonId) -- starter jetty / one dock step
	elseif buttonId:sub(1,4)=="Kit_" and not isDock and not TycoonBuilder.LoftLines[buttonId] then
		-- (loft lines are Kit_ ids but have their own builders below; WorkshopWings knows nothing of them)
		require(ServerStorage.WorkshopWings).Build(m,L,buttonId)
		if buttonId=="Kit_Counter" then
			require(ServerStorage.FishLine).Build(m,L,buttonId)
			-- 22 Dec: a real packing table beside its pad (12, 0), next to the PACK arch over the belt
			local t = L(12, 3.795, 5)
			Kit.Part(m, { Name = "Packing table", Size = Vector3.new(7, 3, 3), CFrame = t * CFrame.new(0, 1.5, 0), Color = Color3.fromHex("69442a"), Material = Enum.Material.WoodPlanks })
			Kit.Part(m, { Name = "Table top", Size = Vector3.new(7.6, 0.3, 3.6), CFrame = t * CFrame.new(0, 3.15, 0), Color = Color3.fromHex("c68c54"), Material = Enum.Material.WoodPlanks })
			for i, p in { { -2.2, 0 }, { 0.3, 0.2 }, { -1, 1.6 } } do
				Kit.Part(m, { Name = "Fish box", Size = Vector3.new(2, 1.6, 1.8), CFrame = t * CFrame.new(p[1], 4.1 + p[2], 0) * CFrame.Angles(0, i * 0.12, 0), Color = Color3.fromHex("d48b49"), Material = Enum.Material.Cardboard, CanCollide = false })
			end
			Kit.Part(m, { Name = "Tape roll", Shape = "Cylinder", Size = Vector3.new(0.5, 0.9, 0.9), CFrame = t * CFrame.new(2.6, 3.55, 0.4), Color = Color3.fromHex("ffcf84"), CanCollide = false })
		end
		if buttonId=="Kit_Counter" or buttonId=="Kit_ShipWheel" then
			local packing=buttonId=="Kit_Counter"
			local node=Kit.Part(m,{Name="Station",Size=Vector3.one,CFrame=if packing then L(17,7,0) else L(54,8,12),Transparency=1,CanCollide=false,CastShadow=false})
			node.CanQuery=false
			node.CanTouch=false
			if packing then prompt(node,"PackPrompt","Load Conveyor","Packing Counter",10)
			else prompt(node,"SeaMapPrompt","Open Sea Map","Chart Wheel",11) end
		end
	else
		local fn = builders[buttonId]
		if not fn then
			warn("[TycoonBuilder] no builder for " .. buttonId)
			return nil
		end
		fn(m, place, vip)
		-- one bucket lift / return belt per plot (Fillet line and the conveyors all bring them; the first one built stays)
		for _, shared in { "BucketLift", "ReturnBelt" } do
			local one = m:FindFirstChild(shared)
			if one then
				for _, other in parent:GetChildren() do
					if other:FindFirstChild(shared) then one:Destroy() break end
				end
			end
		end
		if isDock or buttonId=="BurntRuins" then
			m.WorldPivot=place(0,0.15,0)
			m:ScaleTo(if isDock then 1.5 else TycoonBuilder.HouseScale)
			if buttonId=="Dock_MainPier" then require(ServerStorage.Marina).Build(m,dock,buttonId) end
		end
	end
	m.Parent = parent
	return m
end

-- A floor button: a round pad + a small standing price sign, next to the piece it builds.
-- Model name "BuyButton_<id>" (attribute ButtonId); several stand on the plot at once.
function TycoonBuilder.Button(parent: Instance, buttonId: string, L: LFn): (Model, BasePart)
	local def = GameConfig.ButtonById[buttonId]
	local spot = TycoonBuilder.ButtonSpots[buttonId] or TycoonBuilder.Spots.Button
	local m = Instance.new("Model")
	m.Name = "BuyButton_" .. buttonId
	m:SetAttribute("ButtonId", buttonId)
	m:SetAttribute("Cost", def.Cost)
	m:SetAttribute("Core", not GameConfig.IsOptional(buttonId))
	local base = L(spot.X, levels[buttonId] or 0, spot.Y)
	local rim = Kit.Part(m, { Name = "Rim", Shape = "Cylinder", Size = Vector3.new(0.5, 4.8, 4.8), CFrame = base * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(40, 40, 50) })
	rim.CanQuery = false
	local padColor = if not GameConfig.IsOptional(buttonId) then Color3.fromRGB(80,230,100) elseif spot.X > 0 then Color3.fromRGB(202,132,255) else Color3.fromRGB(90,190,255)
	if (def :: any).Night then
		padColor = Color3.fromRGB(125, 115, 255) -- night pads: moonlight violet
	end
	if def.Kind == "Water" then
		padColor = GameConfig.WaterById[def.Water :: string].WaterColor:Lerp(Color3.new(1, 1, 1), 0.25)
	end
	local pad = Kit.Part(m, { Name = "Pad", Shape = "Cylinder", Size = Vector3.new(0.7, 4, 4), CFrame = base * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = padColor, Material = Enum.Material.Neon })
	pad.CastShadow = false
	-- GameUI renders the price above the pad. Physical sign boards would clip furniture.
	rim.CanCollide=false
	pad.CanCollide=false
	if def.Kind == "Rod" then
		local rod = RodModels.BuildModel(def.Rod :: string)
		rod.Name = "Preview"
		rod:PivotTo(base * CFrame.new(0.8, 2, 1.4) * CFrame.Angles(math.rad(70), 0, 0) * CFrame.Angles(0, 0, math.rad(-25)))
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = Color3.fromRGB(255, 240, 140)
		hl.Parent = rod
		rod.Parent = m
	end
	m.Parent = parent
	return m, pad
end

return TycoonBuilder
