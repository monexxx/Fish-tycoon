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
for _,key in {"SellStand","BeltMotor","BeltIce","BeltAuto"} do
	builders[key]=function(m,L) require(ServerStorage.FishLine).Build(m,L,key) end
end

-- Modular shack kit (ServerStorage.HouseModels.Kit.<Id>): Blender pieces sharing one origin = the
-- footprint centre of the 40x30 shack at ground level, front (porch + pier) facing +Z of the model.
-- Every piece is cloned at the same house CFrame; builder id = "Kit_" .. Id.
-- Pieces are stored scaled 1.35x. Plot space: deck x -27..27, s -20.25..20.25, stairs s 20.25..24.6, pier x -6.75..6.75, s 20.25..87.75.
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
for i, id in TycoonBuilder.KitPieces do
	TycoonBuilder.ButtonSpots["Kit_" .. id] = uAt((i - 1) / (#TycoonBuilder.KitPieces - 1))
end
-- Dedicated lanes prevent simultaneous construction, decor and boat pads overlapping.
for i,name in {"Rug","Counter","Window1","Window2","Window3","Window4","Shelf","ShipWheel","Barrels","Railings","PierRailings","PierLights","LifeRing","Chimney","Lanterns","FishSign"} do
	TycoonBuilder.ButtonSpots["Kit_"..name] = Vector2.new(31.5, if i%2==1 then 6 else -3)
end
for i,name in {"WallFront","Door","WallBack","WallLeft","WallRight","Gable","RoofLeft","RoofRight","PorchRoof"} do
	TycoonBuilder.ButtonSpots["Kit_"..name] = Vector2.new(-31.5, if i%2==1 then 8 else -1)
end
-- Clones HouseModels.Kit.<id> to `cf`; its parts go straight into `m`.
local function placeKit(m: Model, id: string, cf: CFrame)
	-- Both facades use the exported open wall and its fitted collision.
	if id=="WallBack" then
		placeKit(m,"WallFront",cf*CFrame.new(0,0,-13.5)*INLAND)
		return
	end
	if id=="Window4" then
		-- Match both openings in the new inward-facing wall.
		for _,key in {"Window1","Window2"} do
			local trim=ServerStorage.HarborDetails:FindFirstChild(key):Clone()
			trim:PivotTo(cf*CFrame.new(0,0,-13.5))
			trim.Parent=m
			local glass=HouseKit:FindFirstChild(key):Clone()
			glass:PivotTo(cf*CFrame.new(0,0,-13.5)*INLAND)
			glass.Parent=m
		end
		return
	end
	if id=="Door" then
		local front = ServerStorage.HarborDetails.Door:Clone()
		front:PivotTo(cf*CFrame.new(0,0,-13.5))
		front.Parent=m
	end
-- Front entry uses workshop ramps.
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
	if id == "Door" then return end
	local c = src:Clone()
	if id == "Counter" then
		-- Turn the indoor counter along the east wall, clear of the stairway.
		cf = cf * CFrame.new(-17,0,-1) * CFrame.Angles(0,math.pi/2,0) * CFrame.new(9.45,0,9.55)
	end
	c:PivotTo(cf)
	if id == "WallFront" then
		-- The exported wall may use a convex hull across its opening.
		for _,p in c:GetChildren() do if p:IsA("BasePart") then p.CanCollide = false end end
		for _,side in {-1,1} do
			local guard = Instance.new("Part")
			guard.Name = "WallCollision"
			guard.Anchored = true
			guard.Transparency = 1
			guard.Size = Vector3.new(19,18.9,1.35)
			guard.CFrame = cf * CFrame.new(side*13.45,11.475,6.075)
			guard.Parent = m
		end
	elseif id == "PorchRoof" then
		local oldPosts = c:FindFirstChild("Wood")
		if oldPosts then oldPosts:Destroy() end
	end
	for _, p in c:GetChildren() do
		p.Parent = m
	end
	c:Destroy()
end
for _, id in TycoonBuilder.KitPieces do
	builders["Kit_" .. id] = function(m, L)
		-- The first wall purchase faces the island. Both exits remain open.
		local face = if id=="WallFront" then "WallBack" elseif id=="WallBack" then "WallFront" else id
		placeKit(m, face, houseCF(L))
	end
end

TycoonBuilder.ButtonSpots.Kit_Supports = Vector2.new(-31.5,-1)
TycoonBuilder.ButtonSpots.Kit_Loft = Vector2.new(-8,1)
TycoonBuilder.ButtonSpots.Kit_DryingRack = Vector2.new(10,-1)
TycoonBuilder.ButtonSpots.Kit_LoftTrim = Vector2.new(-9,-1)
builders.Kit_DryingRack = function(m,L)
	local rack = ServerStorage.HarborFishing.Rack:Clone()
	rack:PivotTo(L(0,0.15,0))
	rack.Parent = m
end
local function addLoft(m:Model,L:LFn,key:string)
	local copy = (ServerStorage.HarborLoft:FindFirstChild(key) :: Model):Clone()
	copy:PivotTo(L(0,0.15,0))
	copy.Parent = m
end
builders.Kit_Supports = function(m,L) addLoft(m,L,"Supports") end
builders.Kit_LoftTrim = function(m,L) addLoft(m,L,"Decor") end
builders.Kit_Loft = function(m,L)
	addLoft(m,L,"Floor")
	addLoft(m,L,"Walls")
	local ramp = Instance.new("Part")
	ramp.Name = "StairCollision"
	ramp.Anchored = true
	ramp.Transparency = 1
	ramp.Size = Vector3.new(math.sqrt(549)*1.35,0.2,8.1)
	ramp.CFrame = L(0,0.15+9*1.35,-12.15)*CFrame.Angles(0,0,math.atan2(15,18))*CFrame.new(0,-0.1,0)
	ramp.Parent = m
end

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
builders.SeaMap = function(m, L)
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
-- Keep side paths and buy pads clear of the expanded floor.
for key,point in TycoonBuilder.ButtonSpots do
	if key~="SellStand" and key~="ClearDebris" then
		local pt=point*TycoonBuilder.HouseScale
		TycoonBuilder.ButtonSpots[key]=Vector2.new(math.clamp(pt.X,-44,44),math.clamp(pt.Y,-40,40))
	end
end
TycoonBuilder.ButtonSpots.Kit_Deck=Vector2.new(22,-38)
TycoonBuilder.ButtonSpots.Kit_Pier=Vector2.new(30,-38)
TycoonBuilder.ButtonSpots.Kit_Stairs=Vector2.new(37,-38)
for _,offer in GameConfig.Buttons do
	if offer.Kind=="Boat" then TycoonBuilder.ButtonSpots[offer.Id]=Vector2.new(14,39)
	elseif offer.Kind=="Water" then TycoonBuilder.ButtonSpots[offer.Id]=Vector2.new(30,39) end
end
-- Walk through the actual room, with space to see what the next purchase adds.
local floorSpots = {
	Pier={-5,24}, WallFront={-12,-20}, WallLeft={-25,-10},
	WallBack={-12,1}, WallRight={24,0}, Door={0,-15},
	Gable={-10,17}, RoofLeft={-22,20}, RoofRight={20,20}, PorchRoof={8,24},
	Counter={15,-5}, Shelf={-21,-22}, ShipWheel={15,4},
	Rug={-10,-5}, Window1={-21,2}, Window2={21,15}, Window3={-26,-17},
	Window4={11,-24}, Barrels={-27,19}, Railings={30,24}, Lanterns={-15,24},
	Chimney={-28,15}, FishSign={-1,18}, Supports={-24,-3}, Loft={-13,-9},
}
local levels:{[string]:number}={}
for name,coords in floorSpots do
	local id="Kit_"..name
	TycoonBuilder.ButtonSpots[id]=Vector2.new(coords[1],coords[2])
	levels[id]=.15+2.025*TycoonBuilder.HouseScale
end
for _,offer in GameConfig.Buttons do
	if offer.Kind=="Rod" then
		TycoonBuilder.ButtonSpots[offer.Id]=Vector2.new(-30,4)
		levels[offer.Id]=levels.Kit_Door
	end
end
TycoonBuilder.ButtonSpots.Kit_LoftTrim=Vector2.new(14,-5)
TycoonBuilder.ButtonSpots.Kit_DryingRack=Vector2.new(-20,-2)
TycoonBuilder.ButtonSpots.Kit_PierRailings=Vector2.new(-4,45)
TycoonBuilder.ButtonSpots.Kit_PierLights=Vector2.new(4,54)
TycoonBuilder.ButtonSpots.Kit_LifeRing=Vector2.new(-4,61)
TycoonBuilder.ButtonSpots.Kit_Stairs=Vector2.new(10,-36)
-- Ground entry, workshop and dock use independent elevations.
local spots=TycoonBuilder.ButtonSpots
spots.ClearDebris=Vector2.new(9,-62)
spots.Kit_Deck=Vector2.new(17,-66)
local function deckButton(id:string,x:number,s:number)
	spots[id]=Vector2.new(x,s)
	levels[id]=3.795
end
deckButton("Kit_Stairs",-9,29)
deckButton("Kit_Pier",7,30)
deckButton("SellStand",39,31)
deckButton("BeltMotor",56,13)
deckButton("BeltIce",56,0)
deckButton("BeltAuto",56,26)
deckButton("Kit_Counter",57,-20)
deckButton("Kit_Shelf",-25,-27)
deckButton("Kit_ShipWheel",19,-9)
deckButton("Kit_WallRight",30,3)
deckButton("Kit_WallLeft",-32,-10)
deckButton("Kit_Window4",13,-29)
deckButton("Kit_Window3",-32,-21)
deckButton("Kit_Loft",-17,-10)
spots.Kit_DryingRack=Vector2.new(-26,-3)
for _,offer in GameConfig.Buttons do
	if offer.Kind=="Rod" then deckButton(offer.Id,-49,4)
	elseif offer.Kind=="Water" then deckButton(offer.Id,28,51)
	elseif offer.Kind=="Boat" then spots[offer.Id]=Vector2.new(5,70) end
end
for _,id in {"Kit_PierRailings","Kit_PierLights","Kit_LifeRing"} do spots[id]+=Vector2.new(0,dockShift) end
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
	local _, label = Kit.Sign(m, base * CFrame.new(0, 5.4, 0) * INLAND, 5.6, 1.5, emoji .. " " .. string.upper(def.Name))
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
function TycoonBuilder.Build(parent: Instance, buttonId: string, L: LFn, vip: boolean): Model?
	local def = GameConfig.ButtonById[buttonId]
	if def and def.Hidden then
		return nil -- hidden (not modelled yet): builds nothing
	end
	local kind = if def then def.Kind else "Piece"
	if kind == "Rod" or kind == "Water" then
		return nil -- rods go into your hotbar and onto the Rod Rack; waters are unlocked in d.waters (Sea Map)
	end
	local function dock(x:number,y:number,s:number) return L(x,y,s+dockShift) end
	local isDock=buttonId=="Kit_Pier" or buttonId=="Kit_PierLights" or buttonId=="Kit_LifeRing"
	local place=if isDock then dock else L
	local m = Instance.new("Model")
	m.Name = buttonId
	if kind == "Boat" then
		mooring(m, L, (def :: any).Boat :: string)
	elseif buttonId=="Kit_PierRailings" then
		rails(m,dock)
	else
		local fn = builders[buttonId]
		if not fn then
			warn("[TycoonBuilder] no builder for " .. buttonId)
			return nil
		end
		fn(m, place, vip)
		if string.sub(buttonId,1,4)=="Kit_" or buttonId=="BurntRuins" then
			m.WorldPivot=place(0,0.15,0)
			m:ScaleTo(if isDock then 1.5 else TycoonBuilder.HouseScale)
			if buttonId=="Kit_Pier" then
				require(ServerStorage.Marina).Build(m,dock)
				Kit.Part(m,{Name="Landing",Size=Vector3.new(20.25,1,14),CFrame=L(0,-.35,43.4),Color=C.Wood,Material=Enum.Material.WoodPlanks})
			elseif buttonId=="Kit_Deck" or buttonId=="Kit_WallLeft" or buttonId=="Kit_WallRight" then
				require(ServerStorage.WorkshopWings).Build(m,L,buttonId)
			elseif buttonId=="Kit_Counter" then
				require(ServerStorage.FishLine).Build(m,L,buttonId)
			end
			if buttonId=="Kit_Counter" or buttonId=="Kit_ShipWheel" then
				local packing=buttonId=="Kit_Counter"
				local node=Kit.Part(m,{Name="Station",Size=Vector3.one,CFrame=if packing then L(25,9,6) else L(26,9,-12),Transparency=1,CanCollide=false,CastShadow=false})
				node.CanQuery=false
				node.CanTouch=false
				if packing then prompt(node,"PackPrompt","Load Conveyor","Packing Counter",10)
				else prompt(node,"SeaMapPrompt","Open Sea Map","Chart Wheel",11) end
			end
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
	local height = if buttonId=="Kit_LoftTrim" or buttonId=="Kit_DryingRack" then 22.425 elseif buttonId=="Kit_Loft" then 2.175 else 0
	local k=TycoonBuilder.HouseScale
	if height>0 then height=0.15+(height-0.15)*k end
	local base = L(spot.X, levels[buttonId] or height, spot.Y)
	local rim = Kit.Part(m, { Name = "Rim", Shape = "Cylinder", Size = Vector3.new(0.5, 4.8, 4.8), CFrame = base * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(40, 40, 50) })
	rim.CanQuery = false
	local padColor = if not GameConfig.IsOptional(buttonId) then Color3.fromRGB(80,230,100) elseif spot.X > 0 then Color3.fromRGB(202,132,255) else Color3.fromRGB(90,190,255)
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

