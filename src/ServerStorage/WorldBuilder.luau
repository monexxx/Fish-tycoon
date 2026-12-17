--!strict
-- WorldBuilder (edit-time): regenerates the hub island, the 6 plots and the fishing zones.
-- Run from the command bar: require(game.ServerStorage.WorldBuilder:Clone()).BuildAll()
-- Rebuild one zone only: require(game.ServerStorage.WorldBuilder:Clone()).BuildZone("Volcano")
-- Water parts are tagged by the attribute WaterId; the server reads them for casting.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ServerStorage:WaitForChild("BuildKit"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local C = Kit.Colors
local WorldBuilder = {}

WorldBuilder.WaterY = 0 -- top of every water surface
WorldBuilder.IslandTop = 3 -- top of the sand
WorldBuilder.PlotRadius = 412 -- distance of plot centres from the island centre (>= 165 keeps 20+ studs between 80-stud plots)
WorldBuilder.PlotSize = 128
-- dry sand ends 4 studs past each plot's sea edge, wet sand 6 more: open water starts at plot s ~= 50
WorldBuilder.IslandRadius = WorldBuilder.PlotRadius + WorldBuilder.PlotSize / 2 + 4
WorldBuilder.PlotSpawnS = -69 -- owner spawn, plot space (matches TycoonBuilder.Spots.Spawn)
WorldBuilder.PierStart = WorldBuilder.IslandRadius - 15 -- hub pier runs along +Z from here, 100 studs
WorldBuilder.TowerPos = Vector3.new(56, 0, -150) -- watchtower, beside the hill behind the shop
WorldBuilder.PlotAngles = { -45, -90, -135, 45, 90, 135 } -- degrees from +Z (front)

-- Fishing zone positions (far away from the hub, each its own little world)
local ZONE_ORIGIN_X = 3000
local ZONE_SPACING = 1400

local function vcyl(parent: Instance, name: string, center: Vector3, radius: number, height: number, color: Color3, material: Enum.Material?): BasePart
	return Kit.Part(parent, {
		Name = name,
		Shape = "Cylinder",
		Size = Vector3.new(height, radius * 2, radius * 2),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
end

-- A water surface + sea floor. Players wade in it (it does not collide).
export type WaterLook = { Material: Enum.Material?, Transparency: number?, Reflectance: number?, Floor: Color3?, FloorMaterial: Enum.Material? }

local function makeWater(parent: Instance, center: Vector3, size: number, waterId: string, color: Color3, look: WaterLook?)
	local lk: WaterLook = look or {}
	local water = Kit.Part(parent, {
		Name = "Water",
		Size = Vector3.new(size, 2, size),
		CFrame = CFrame.new(center.X, WorldBuilder.WaterY - 1, center.Z), -- surface stays at WaterY
		Color = color,
		Material = lk.Material or Enum.Material.Glass,
		Transparency = lk.Transparency or 0.25,
		Reflectance = lk.Reflectance,
		CanCollide = false,
		CastShadow = false,
	})
	water.CanTouch = false
	water:SetAttribute("WaterId", waterId)
	local floor = Kit.Part(parent, {
		Name = "SeaFloor",
		Size = Vector3.new(size, 2, size),
		CFrame = CFrame.new(center.X, WorldBuilder.WaterY - 6, center.Z),
		Color = lk.Floor or color:Lerp(C.SandWet, 0.55),
		Material = lk.FloorMaterial or Enum.Material.Sand,
	})
	floor.CanQuery = false
end

function WorldBuilder.PlotCFrame(index: number): CFrame
	local a = math.rad(WorldBuilder.PlotAngles[index])
	local out = Vector3.new(math.sin(a), 0, math.cos(a))
	local center = out * WorldBuilder.PlotRadius + Vector3.new(0, WorldBuilder.IslandTop + 1, 0)
	return CFrame.lookAt(center, center + out) -- LookVector points out to sea
end

function WorldBuilder.ZoneCenter(waterIndex: number): Vector3
	return Vector3.new(ZONE_ORIGIN_X + (waterIndex - 2) * ZONE_SPACING, 0, 0)
end

---------------------------------------------------------------------
-- HUB ISLAND
---------------------------------------------------------------------
local function buildIsland(map: Folder, rng: Random)
	local island = Instance.new("Folder")
	island.Name = "Island"
	local top = WorldBuilder.IslandTop
	vcyl(island, "Sand", Vector3.new(0, top - 4, 0), WorldBuilder.IslandRadius, 8, C.Sand, Enum.Material.Sand)
	vcyl(island, "WetSand", Vector3.new(0, top - 4.6, 0), WorldBuilder.IslandRadius + 6, 6.6, C.SandWet, Enum.Material.Sand)
	vcyl(island, "Grass", Vector3.new(0, top + 0.05, 0), WorldBuilder.PlotRadius + 4, 1, C.Grass, Enum.Material.Grass)
	-- sand slab under every plot so its square corners never hang over the round shore
	local S = WorldBuilder.PlotSize
	for i = 1, #WorldBuilder.PlotAngles do
		Kit.Part(island, { Name = "PlotBeach", Size = Vector3.new(S + 12, 6, S + 12), CFrame = WorldBuilder.PlotCFrame(i) * CFrame.new(0, -4.12, 0), Color = C.Sand, Material = Enum.Material.Sand })
	end
	-- sand path from the pier to the shop
	local pathEnd = WorldBuilder.PierStart + 2
	Kit.Part(island, { Name = "Path", Size = Vector3.new(26, 1, pathEnd + 81), CFrame = CFrame.new(0, top + 0.1, (pathEnd - 81) / 2), Color = C.Sand, Material = Enum.Material.Sand })
	vcyl(island, "Plaza", Vector3.new(0, top + 0.12, 25), 30, 1, C.Sand, Enum.Material.Sand)

	-- rim of chunky rocks, leaving gaps for the pier and the plot docks
	local gaps = { 0 }
	for _, a in WorldBuilder.PlotAngles do
		table.insert(gaps, a)
	end
	local angle = 0
	while angle < 360 do
		local ok = true
		for _, g in gaps do
			local d = math.abs(((angle - g + 180) % 360) - 180)
			if d < 16 then
				ok = false
			end
		end
		if ok then
			local a = math.rad(angle)
			local r = WorldBuilder.IslandRadius + rng:NextNumber(-2, 5)
			Kit.Rock(island, CFrame.new(math.sin(a) * r, top - 1.5, math.cos(a) * r), rng:NextNumber(7, 12), rng)
		end
		angle += rng:NextNumber(7, 11)
	end

	-- rocky hill behind the shop
	for i = 1, 9 do
		local x = rng:NextNumber(-34, 34)
		local z = -150 + rng:NextNumber(-10, 8)
		Kit.Rock(island, CFrame.new(x, top + 2, z), rng:NextNumber(16, 28) * (1 - math.abs(x) / 70), rng)
	end
	Kit.Rock(island, CFrame.new(0, top + 10, -156), 30, rng)
	Kit.Rock(island, CFrame.new(-14, top + 22, -160), 20, rng)

	-- trees
	local palmSpots = { Vector3.new(-48, 0, -70), Vector3.new(46, 0, -62), Vector3.new(-30, 0, 70), Vector3.new(32, 0, 82), Vector3.new(-62, 0, 10), Vector3.new(60, 0, 20), Vector3.new(-18, 0, 140), Vector3.new(20, 0, 150), Vector3.new(0, 0, -40) }
	for i, p in palmSpots do
		if i ~= #palmSpots then
			Kit.Palm(island, CFrame.lookAt(Vector3.new(p.X, top, p.Z), Vector3.new(p.X * 2, top, p.Z * 2 + 1)), rng:NextNumber(20, 28), rng:NextNumber(0.15, 0.3))
		end
	end
	-- palm pairs on the beach between the side and corner plots (own rng so the hub layout above stays the same)
	local prng = Random.new(77)
	for _, deg in { 67.5, -67.5, 112.5, -112.5 } do
		for _, off in { -4, 4 } do
			local a = math.rad(deg + off)
			local r = WorldBuilder.IslandRadius - 12 + prng:NextNumber(-4, 4)
			local p = Vector3.new(math.sin(a) * r, top, math.cos(a) * r)
			Kit.Palm(island, CFrame.lookAt(p, Vector3.new(p.X * 2, top, p.Z * 2)), prng:NextNumber(20, 27), prng:NextNumber(0.2, 0.35))
		end
	end
	for i = 1, 7 do
		local x = -45 + i * 12 + rng:NextNumber(-3, 3)
		Kit.Pine(island, CFrame.new(x, top, -138 + rng:NextNumber(-4, 4)), rng:NextNumber(18, 26))
	end
	-- bushes on the grass
	for i = 1, 18 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(40, 100)
		local pos = Vector3.new(math.sin(a) * r, top + 0.8, math.cos(a) * r)
		if math.abs(pos.X) > 18 then
			Kit.Part(island, { Name = "Bush", Shape = "Ball", Size = Vector3.one * rng:NextNumber(3, 5), CFrame = CFrame.new(pos), Color = C.GrassDark, Material = Enum.Material.Grass })
		end
	end
	-- Walkable spokes lead straight to each property's front steps.
	local landscape=Random.new(285)
	for i,angleDeg in WorldBuilder.PlotAngles do
		local a=math.rad(angleDeg)
		local axis=Vector3.new(math.sin(a),0,math.cos(a))
		local frame=CFrame.lookAt(Vector3.new(0,top,0),Vector3.new(0,top,0)+axis)
		local start=if math.abs(angleDeg)==135 then 112 else 84
		local finish=WorldBuilder.PlotRadius-S/2
		Kit.Part(island,{Name="BeachWalk",Size=Vector3.new(16,.25,finish-start),CFrame=frame*CFrame.new(0,.47,-(start+finish)/2),Material=Enum.Material.Sand,Color=C.Sand})
		for d=135,finish-20,57 do
			for _,side in {-1,1} do
				local tree=frame*CFrame.new(side*landscape:NextNumber(18,30),0,-d+landscape:NextNumber(-7,7))
				Kit.Palm(island,tree*CFrame.Angles(0,side*1.5,0),landscape:NextNumber(17,29),.2)
				Kit.Part(island,{Name="Bush",Shape="Ball",Size=Vector3.new(8,4,6),CFrame=tree*CFrame.new(side*4,1,-1),Color=C.GrassDark,Material=Enum.Material.Grass})
			end
		end
	end
	for _,deg in {22.5,67.5,112.5,157.5,-22.5,-67.5,-112.5,-157.5,180} do
		local basis=CFrame.new(0,top,0)*CFrame.Angles(0,math.rad(deg),0)
		for k=1,3 do
			local clump=basis*CFrame.new(landscape:NextNumber(-18,18),0,-(150+72*k))
			Kit.Rock(island,clump,landscape:NextNumber(10,21),landscape)
			for side=-1,1 do
				Kit.Pine(island,clump*CFrame.new(side*10,0,-12+landscape:NextNumber(-6,6)),landscape:NextNumber(16,35))
			end
		end
	end
	island.Parent = map
end

-- Wooden fish shop house with blue roof, fish sign, lit windows and stone steps.
local function buildShop(map: Folder)
	local shop = Instance.new("Model")
	shop.Name = "FishShop"
	local top = WorldBuilder.IslandTop
	local base = CFrame.new(0, top, -100) -- front faces +Z (towards the pier)
	local W, D, H = 40, 24, 14
	local floorY = 3
	-- stone foundation + steps
	Kit.Part(shop, { Name = "Foundation", Size = Vector3.new(W + 4, floorY, D + 4), CFrame = base * CFrame.new(0, floorY / 2, 0), Color = C.Stone, Material = Enum.Material.Cobblestone })
	for i = 1, 3 do
		Kit.Part(shop, { Name = "Step", Size = Vector3.new(14, 1, 2), CFrame = base * CFrame.new(0, i - 0.5, D / 2 + 2 + (3 - i) * 2 + 1), Color = C.Stone, Material = Enum.Material.Cobblestone })
	end
	local fb = base * CFrame.new(0, floorY, 0)
	-- porch
	Kit.Part(shop, { Name = "Porch", Size = Vector3.new(W + 4, 0.6, 6), CFrame = fb * CFrame.new(0, 0.3, D / 2 + 1), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	-- walls
	Kit.Part(shop, { Name = "WallBack", Size = Vector3.new(W, H, 1), CFrame = fb * CFrame.new(0, H / 2, -D / 2), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	Kit.Part(shop, { Name = "WallLeft", Size = Vector3.new(1, H, D), CFrame = fb * CFrame.new(-W / 2, H / 2, 0), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	Kit.Part(shop, { Name = "WallRight", Size = Vector3.new(1, H, D), CFrame = fb * CFrame.new(W / 2, H / 2, 0), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	-- front wall pieces around the door and two windows
	local fz = D / 2
	Kit.Part(shop, { Name = "FrontLeft", Size = Vector3.new(15, H, 1), CFrame = fb * CFrame.new(-12.5, H / 2, fz), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	Kit.Part(shop, { Name = "FrontRight", Size = Vector3.new(15, H, 1), CFrame = fb * CFrame.new(12.5, H / 2, fz), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	Kit.Part(shop, { Name = "FrontTop", Size = Vector3.new(10, H - 9, 1), CFrame = fb * CFrame.new(0, 9 + (H - 9) / 2, fz), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	Kit.Part(shop, { Name = "Door", Size = Vector3.new(6, 9, 0.6), CFrame = fb * CFrame.new(0, 4.5, fz + 0.3), Color = C.WoodDark, Material = Enum.Material.Wood })
	for _, x in { -12.5, 12.5 } do
		Kit.Part(shop, { Name = "Window", Size = Vector3.new(6, 5, 0.4), CFrame = fb * CFrame.new(x, 6.5, fz + 0.55), Color = C.Lantern, Material = Enum.Material.Neon, CastShadow = false })
		Kit.Part(shop, { Name = "WindowFrameH", Size = Vector3.new(6.6, 0.5, 0.6), CFrame = fb * CFrame.new(x, 6.5, fz + 0.7), Color = C.WoodDark })
		Kit.Part(shop, { Name = "WindowFrameV", Size = Vector3.new(0.5, 5.6, 0.6), CFrame = fb * CFrame.new(x, 6.5, fz + 0.7), Color = C.WoodDark })
		Kit.Part(shop, { Name = "Sill", Size = Vector3.new(7.2, 0.5, 1.2), CFrame = fb * CFrame.new(x, 3.8, fz + 0.8), Color = C.WoodDark })
	end
	-- corner logs
	for _, x in { -W / 2, W / 2 } do
		for _, z in { -D / 2, D / 2 } do
			Kit.Column(shop, fb * CFrame.new(x, 0, z), H + 0.5, 2, C.WoodDark, Enum.Material.Wood, "Log")
		end
	end
	-- porch posts + lanterns
	for _, x in { -W / 2 - 1, -7, 7, W / 2 + 1 } do
		Kit.Column(shop, fb * CFrame.new(x, 0.6, D / 2 + 3.5), H - 1, 1.2, C.WoodDark, Enum.Material.Wood, "PorchPost")
	end
	Kit.Part(shop, { Name = "PorchRoof", Size = Vector3.new(W + 6, 0.8, 7), CFrame = fb * CFrame.new(0, H - 0.2, D / 2 + 3) * CFrame.Angles(math.rad(-12), 0, 0), Color = C.RoofBlue })
	for _, x in { -7, 7 } do
		Kit.Lantern(shop, fb * CFrame.new(x, H - 3, D / 2 + 3.5), 1.1)
	end
	-- big roof
	Kit.GableRoof(shop, fb * CFrame.new(0, H, 0), W + 6, D + 6, 9, C.RoofBlue)
	-- fish sign on the front gable
	local _, label = Kit.Sign(shop, fb * CFrame.new(0, H + 3.6, D / 2 + 3.3) * CFrame.Angles(0, math.pi, 0), 16, 5.5, "🐟 FISH SHOP")
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	-- counter in front of the door with the sell prompt
	local counter = Kit.Part(shop, { Name = "SellCounter", Size = Vector3.new(10, 3.4, 3), CFrame = fb * CFrame.new(-0, 1.7 + 0.6, D / 2 + 6.5), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	Kit.Part(shop, { Name = "CounterTop", Size = Vector3.new(10.6, 0.5, 3.6), CFrame = counter.CFrame * CFrame.new(0, 1.9, 0), Color = C.WoodDark })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SellPrompt"
	prompt.ActionText = "Sell All Fish"
	prompt.ObjectText = "Fish Shop"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	-- crates and barrels on the porch
	for i, x in { -17, -14.5, 15, 17.5 } do
		if i % 2 == 0 then
			Kit.Column(shop, fb * CFrame.new(x, 0.6, D / 2 + 4.5), 3.2, 2.4, C.Wood, Enum.Material.Wood, "Barrel")
		else
			Kit.Part(shop, { Name = "Crate", Size = Vector3.new(2.6, 2.6, 2.6), CFrame = fb * CFrame.new(x, 1.9, D / 2 + 4.5) * CFrame.Angles(0, 0.3, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
		end
	end
	shop.Parent = map
	local upgrade=game.ServerStorage:FindFirstChild("MarketUpgrade")
	if upgrade then require(upgrade).Apply(shop) end
end

-- Tall wooden watchtower with a lit lantern and a blue fish banner.
local function buildTower(map: Folder)
	local tower = Instance.new("Model")
	tower.Name = "Watchtower"
	local top = WorldBuilder.IslandTop
	local tp = WorldBuilder.TowerPos
	local base = CFrame.lookAt(Vector3.new(tp.X, top, tp.Z), Vector3.new(0, top, 0))
	local half = 5
	local legH = 34
	for _, x in { -half, half } do
		for _, z in { -half, half } do
			Kit.Beam(tower, (base * CFrame.new(x * 1.35, 0, z * 1.35)).Position, (base * CFrame.new(x, legH, z)).Position, 1.4, C.WoodDark, Enum.Material.Wood, "Leg")
		end
	end
	-- cross braces
	for level = 0, 2 do
		local y1, y2 = 3 + level * 10, 12 + level * 10
		for i = 0, 3 do
			local r = CFrame.Angles(0, math.rad(90 * i), 0)
			local s1 = 1.35 - (y1 / legH) * 0.35
			local s2 = 1.35 - (y2 / legH) * 0.35
			local a = (base * r * CFrame.new(-half * s1, y1, half * s1)).Position
			local b = (base * r * CFrame.new(half * s2, y2, half * s2)).Position
			Kit.Beam(tower, a, b, 0.6, C.Wood, Enum.Material.Wood, "Brace")
		end
	end
	local deck = base * CFrame.new(0, legH, 0)
	Kit.Part(tower, { Name = "Deck", Size = Vector3.new(14, 1, 14), CFrame = deck, Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	for i = 0, 3 do
		local r = CFrame.Angles(0, math.rad(90 * i), 0)
		Kit.Part(tower, { Name = "Rail", Size = Vector3.new(14, 0.6, 0.6), CFrame = deck * r * CFrame.new(0, 3, 6.7), Color = C.WoodDark })
		Kit.Part(tower, { Name = "RailLow", Size = Vector3.new(14, 0.5, 0.5), CFrame = deck * r * CFrame.new(0, 1.5, 6.7), Color = C.Wood })
		Kit.Column(tower, deck * r * CFrame.new(6.5, 0.5, 6.5), 8, 0.9, C.WoodDark, Enum.Material.Wood, "Post")
	end
	Kit.PyramidRoof(tower, deck * CFrame.new(0, 8.5, 0), 17, 7, C.RoofBlue)
	Kit.Part(tower, { Name = "RoofBase", Size = Vector3.new(16, 0.6, 16), CFrame = deck * CFrame.new(0, 8.3, 0), Color = C.WoodDark })
	Kit.Lantern(tower, deck * CFrame.new(0, 5.5, 0), 2)
	-- banner hanging on the front (facing the island centre)
	local banner = Kit.Part(tower, { Name = "Banner", Size = Vector3.new(7, 14, 0.3), CFrame = deck * CFrame.new(0, -8.5, -6.3), Color = Color3.fromRGB(40, 90, 200), Material = Enum.Material.Fabric })
	Kit.Part(tower, { Name = "BannerRod", Size = Vector3.new(8.5, 0.5, 0.5), CFrame = deck * CFrame.new(0, -1.3, -6.4), Color = C.WoodDark })
	Kit.Part(tower, { Name = "BannerTip", Shape = "Wedge", Size = Vector3.new(0.3, 3, 3.5), CFrame = deck * CFrame.new(-1.75, -17, -6.3) * CFrame.Angles(0, math.rad(90), math.rad(180)), Color = Color3.fromRGB(40, 90, 200), Material = Enum.Material.Fabric })
	Kit.Part(tower, { Name = "BannerTip", Shape = "Wedge", Size = Vector3.new(0.3, 3, 3.5), CFrame = deck * CFrame.new(1.75, -17, -6.3) * CFrame.Angles(0, math.rad(-90), math.rad(180)), Color = Color3.fromRGB(40, 90, 200), Material = Enum.Material.Fabric })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = banner
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.TextScaled = true
	t.Text = "🐟"
	t.Parent = gui
	tower.Parent = map
end

-- Long wooden pier with lantern posts, rope posts, a life ring and a rowboat.
local function buildPier(map: Folder)
	local pier = Instance.new("Model")
	pier.Name = "Pier"
	local deckY = 4.4
	local z0 = WorldBuilder.PierStart
	local z1 = z0 + 100
	local width = 14
	local len = z1 - z0
	local plankCount = math.floor(len / 2)
	for i = 0, plankCount - 1 do
		Kit.Part(pier, { Name = "Plank", Size = Vector3.new(width, 0.6, 1.8), CFrame = CFrame.new(0, deckY, z0 + 1 + i * 2), Color = i % 2 == 0 and C.WoodLight or C.Wood, Material = Enum.Material.WoodPlanks })
	end
	for _, x in { -width / 2, width / 2 } do
		Kit.Part(pier, { Name = "Beam", Size = Vector3.new(1, 1, len), CFrame = CFrame.new(x, deckY - 0.6, z0 + len / 2), Color = C.WoodDark })
		local z = z0 + 6
		while z <= z1 do
			Kit.Column(pier, CFrame.new(x, -6, z), deckY + 6 + 1.6, 1.8, C.WoodDark, Enum.Material.Wood, "Piling")
			z += 12
		end
	end
	-- lantern posts
	for _, z in { z0 + 4, z0 + 52, z1 - 2 } do
		for _, x in { -width / 2 - 0.5, width / 2 + 0.5 } do
			Kit.Column(pier, CFrame.new(x, deckY, z), 9, 0.9, C.WoodDark, Enum.Material.Wood, "LampPost")
			local armDir = x < 0 and 1 or -1
			Kit.Part(pier, { Name = "LampArm", Size = Vector3.new(2.4, 0.5, 0.5), CFrame = CFrame.new(x + armDir * 1, deckY + 8.6, z), Color = C.WoodDark })
			Kit.Lantern(pier, CFrame.new(x + armDir * 1.9, deckY + 7.3, z), 0.9)
		end
	end
	-- rope posts along the end
	for i = -2, 2 do
		Kit.Column(pier, CFrame.new(i * 3.2, deckY, z1 + 0.5), 2.6, 1.2, C.Wood, Enum.Material.Wood, "RopePost")
	end
	-- life ring (red / white segments)
	local ringCenter = CFrame.new(-width / 2 - 0.9, deckY + 3.2, z1 - 14) * CFrame.Angles(0, math.rad(90), 0)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		Kit.Part(pier, { Name = "LifeRing", Size = Vector3.new(0.9, 0.9, 1.1), CFrame = ringCenter * CFrame.Angles(0, 0, a) * CFrame.new(0, 1.3, 0), Color = (math.floor(i / 3) % 2 == 0) and C.Red or C.White, CanCollide = false })
	end
	-- "Pond" sign at the start of the pier
	Kit.Sign(pier, CFrame.new(width / 2 + 3, deckY + 5, z0 + 8) * CFrame.Angles(0, math.rad(200), 0), 9, 3.2, "🪷 POND WATERS", nil, 3)
	pier.Parent = map
end

-- Decorative rowboat (also reused by the plot's Rowboat piece builder idea)
function WorldBuilder.Rowboat(parent: Instance, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Rowboat"
	Kit.Part(m, { Name = "Hull", Size = Vector3.new(6, 1, 13), CFrame = at * CFrame.new(0, 0.2, 0), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	for _, side in { -1, 1 } do
		Kit.Part(m, { Name = "Side", Size = Vector3.new(0.6, 2.2, 13), CFrame = at * CFrame.new(side * 3, 1.2, 0) * CFrame.Angles(0, 0, side * math.rad(-12)), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
		Kit.Part(m, { Name = "Bow", Shape = "Wedge", Size = Vector3.new(0.6, 2.2, 4), CFrame = at * CFrame.new(side * 1.6, 1.2, -8.2) * CFrame.Angles(0, side * math.rad(-35), 0) * CFrame.Angles(0, 0, 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	end
	Kit.Part(m, { Name = "Back", Size = Vector3.new(6, 2.2, 0.6), CFrame = at * CFrame.new(0, 1.2, 6.5), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
	Kit.Part(m, { Name = "Bench", Size = Vector3.new(5.6, 0.5, 2), CFrame = at * CFrame.new(0, 1.6, 1), Color = C.WoodDark })
	Kit.Part(m, { Name = "Rim", Size = Vector3.new(6.6, 0.4, 0.4), CFrame = at * CFrame.new(0, 2.3, 6.5), Color = C.WoodDark })
	m.Parent = parent
	return m
end

local function buildIslets(map: Folder, rng: Random)
	local f = Instance.new("Folder")
	f.Name = "Islets"
	for i, a in { -70, -25, 28, 75, 150, -150 } do
		local r = rng:NextNumber(665, 930)
		local ang = math.rad(a)
		local c = Vector3.new(math.sin(ang) * r, 0, math.cos(ang) * r)
		local size = rng:NextNumber(28, 45)
		vcyl(f, "IsletSand", c + Vector3.new(0, 0.5, 0), size, 3, C.Sand, Enum.Material.Sand)
		for j = 1, 4 do
			local off = Vector3.new(rng:NextNumber(-0.5, 0.5) * size, 0, rng:NextNumber(-0.5, 0.5) * size)
			Kit.Rock(f, CFrame.new(c + off + Vector3.new(0, 4, 0)), rng:NextNumber(14, 26), rng)
		end
		for j = 1, 3 do
			local off = Vector3.new(rng:NextNumber(-0.4, 0.4) * size, 0, rng:NextNumber(-0.4, 0.4) * size)
			Kit.Pine(f, CFrame.new(c + off + Vector3.new(0, 8, 0)), rng:NextNumber(16, 24))
		end
	end
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
		end
	end
	f.Parent = map
end

-- Leaderboard boards and the daily chest next to the shop.
function WorldBuilder.BuildDailyChest(f: Instance)
	local chest=Instance.new("Model")
	chest.Name="DailyChest"
	local at=CFrame.lookAt(Vector3.new(-16,3.55,-66),Vector3.new(0,3.55,0))
	local brass=Color3.fromHex("FFBD46")
	local gold=Color3.fromHex("FFE292")
	local oak=Color3.fromHex("874733")
	local ink=Color3.fromHex("142E49")
	local teal=Color3.fromHex("168D9A")
	local glow=Color3.fromHex("63FFF5")
	local function piece(n,x,y,z,w,h,d,c,rot,mat)
		return Kit.Part(chest,{Name=n,Size=Vector3.new(w,h,d),CFrame=at*CFrame.new(x,y,z)*(rot or CFrame.identity),Color=c,Material=mat or Enum.Material.SmoothPlastic,CanCollide=n=="Body"})
	end
	vcyl(chest,"Plinth",at.Position+Vector3.new(0,.15,0),4.65,.35,ink,Enum.Material.Slate)
	vcyl(chest,"Trim",at.Position+Vector3.new(0,.36,0),4.45,.12,brass,Enum.Material.Metal)
	vcyl(chest,"Dais",at.Position+Vector3.new(0,.47,0),4.32,.16,teal,Enum.Material.SmoothPlastic)
	local body=piece("Body",0,2.1,0,6.6,3,4,ink)
	for i=0,3 do
		piece("Hull",0,1.14+i*.61,0,6.73,.56,4.12,if i%2==0 then oak else Color3.fromHex("A95837"),nil,Enum.Material.Wood)
	end
	piece("Foot",0,.79,0,7,.4,4.45,brass)
	piece("Rim",0,3.34,0,7,.26,4.45,brass)
	piece("Shine",0,3.54,0,6.8,.12,4.25,glow,nil,Enum.Material.Neon)
	piece("Lip",0,3.73,0,7,.25,4.45,gold)
	for _,x in {-2.62,2.62} do
		piece("Strap",x,2.1,0,.54,2.5,4.32,brass)
		for _,k in {-1,1} do
			for _,y in {1.26,2.93} do piece("Rivet",x,y,k*2.18,.24,.24,.12,gold,CFrame.Angles(0,0,.785)) end
		end
	end
	for i=-5,5 do
		local angle=i*math.pi/11
		local rot=CFrame.Angles(angle,0,0)
		local function arch(name,x,w,r,c)
			piece(name,x,3.8+r*math.cos(angle),r*math.sin(angle),w,.23,.64,c,rot)
		end
		arch("Enamel",0,6.7,2.02,if i%2==0 then teal else Color3.fromHex("157587"))
		for _,x in {-2.62,2.62} do arch("LidBand",x,.56,2.15,brass) end
	end
	for _,x in {-3.29,3.29} do
		for i=1,8 do piece("Endcap",x,3.8+i*.245-.12,0,.22,.26,2*math.sqrt(4-((i-.5)*.245)^2),teal) end
	end
	for _,k in {-1,1} do
		local rot=CFrame.Angles(0,0,math.pi/4)
		piece("Medallion",0,3.32,2.28*k,1.86,1.86,.24,brass,rot)
		piece("Socket",0,3.32,2.43*k,1.39,1.39,.16,ink,rot)
		piece("Jewel",0,3.32,2.54*k,.91,.91,.14,glow,rot,Enum.Material.Neon)
	end
	local sparks=Instance.new("Sparkles")
	sparks.SparkleColor=gold
	sparks.Parent=chest.Lip
	local prompt=Instance.new("ProximityPrompt")
	prompt.Name="DailyPrompt"
	prompt.ActionText="Claim"
	prompt.ObjectText="Daily Chest"
	prompt.MaxActivationDistance=10
	prompt.RequiresLineOfSight=false
	prompt.Parent=body
	local gui=Instance.new("BillboardGui")
	gui.Name="DailyTitle"
	gui.Size=UDim2.fromScale(11,2.15)
	gui.StudsOffsetWorldSpace=Vector3.new(0,5.55,0)
	gui.MaxDistance=65
	gui.LightInfluence=0
	gui.Parent=body
	local label=Instance.new("TextLabel")
	label.Size=UDim2.fromScale(1,1)
	label.BackgroundTransparency=1
	label.Text="DAILY CHEST"
	label.TextColor3=gold
	label.TextScaled=true
	label.Font=Enum.Font.FredokaOne
	label.Parent=gui
	local stroke=Instance.new("UIStroke")
	stroke.Color=ink
	stroke.Thickness=3
	stroke.Parent=label
	chest.Parent=f
	return chest
end

local function buildPlazaProps(map: Folder)
	local top = WorldBuilder.IslandTop
	local f = Instance.new("Folder")
	f.Name = "Plaza"
	for i, info in { { "MoneyBoard", -34, "💰 TOP EARNERS" }, { "FishBoard", 34, "🐟 BIGGEST CATCH" } } do
		local x = info[2] :: number
		local at = CFrame.lookAt(Vector3.new(x, top + 10, -62), Vector3.new(x * 0.5, top + 10, 40))
		local board = Instance.new("Model")
		board.Name = info[1] :: string
		local panel = Kit.Part(board, { Name = "Panel", Size = Vector3.new(16, 18, 1), CFrame = at, Color = C.Wood, Material = Enum.Material.WoodPlanks })
		Kit.Part(board, { Name = "Frame", Size = Vector3.new(17.2, 19.2, 0.8), CFrame = at * CFrame.new(0, 0, 0.3), Color = C.WoodDark })
		for _, s in { -1, 1 } do
			Kit.Column(board, at * CFrame.new(s * 7.5, -10 - 3, 0.6), 22, 1.4, C.WoodDark, Enum.Material.Wood, "Post")
		end
		Kit.Part(board, { Name = "Cap", Size = Vector3.new(18.5, 1.2, 2.4), CFrame = at * CFrame.new(0, 9.8, 0), Color = C.RoofBlue })
		local gui = Instance.new("SurfaceGui")
		gui.Name = "BoardGui"
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = panel
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 0.14)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 225, 120)
		title.Text = info[3] :: string
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = Color3.fromRGB(60, 35, 20)
		st.Parent = title
		title.Parent = gui
		local list = Instance.new("Frame")
		list.Name = "List"
		list.BackgroundTransparency = 1
		list.Position = UDim2.fromScale(0.05, 0.16)
		list.Size = UDim2.fromScale(0.9, 0.82)
		list.Parent = gui
		board.Parent = f
	end
	WorldBuilder.BuildDailyChest(f)
	f.Parent = map
end

---------------------------------------------------------------------
-- PLOTS (static part: ground, glowing border, sign, claim prompt)
---------------------------------------------------------------------
local function buildPlots(rng: Random)
	local old = workspace:FindFirstChild("Plots")
	if old then
		old:Destroy()
	end
	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	local S = WorldBuilder.PlotSize
	for i = 1, #WorldBuilder.PlotAngles do
		local cf = WorldBuilder.PlotCFrame(i)
		local plot = Instance.new("Model")
		plot.Name = "Plot" .. i
		plot:SetAttribute("PlotIndex", i)
		plot:SetAttribute("Origin", cf)
		plot:SetAttribute("OwnerId", 0)
		local ground = Kit.Part(plot, { Name = "Ground", Size = Vector3.new(S, 1, S), CFrame = cf * CFrame.new(0, -0.5, 0), Color = C.Dirt, Material = Enum.Material.Ground })
		Kit.Part(plot, { Name = "Edge", Size = Vector3.new(S + 2, 0.9, S + 2), CFrame = cf * CFrame.new(0, -0.6, 0), Color = C.WoodDark, Material = Enum.Material.Wood })
		local border = Instance.new("Folder")
		border.Name = "Border"
		border.Parent = plot
		for side = 0, 3 do
			local r = CFrame.Angles(0, math.rad(90 * side), 0)
			Kit.Part(border, { Name = "Glow", Size = Vector3.new(S - 1, 0.25, 0.8), CFrame = cf * r * CFrame.new(0, 0.05, S / 2 - 1.2), Color = Color3.fromRGB(255, 236, 180), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
		end
		-- sign facing the island centre (inland edge, local -Z side is out to sea, +Z is inland)
		local signAt = cf * CFrame.new(-S / 2 + 9, 6.5, S / 2 + 2.5)
		local sign, label = Kit.Sign(plot, signAt, 12, 4.2, "PLOT\n<font size=\"28\">FREE - walk in to claim!</font>", nil, 4.5)
		sign.Name = "PlotSign"
		label.Name = "OwnerText"
		-- the sign's SurfaceGui faces -Z of the board; flip it to face inland
		sign:PivotTo(signAt * CFrame.Angles(0, math.pi, 0))
		-- claim prompt in the middle
		local claim = Kit.Part(plot, { Name = "ClaimPoint", Size = Vector3.new(2, 2, 2), CFrame = cf * CFrame.new(0, 3, 61), Transparency = 1, CanCollide = false, CastShadow = false })
		claim.CanQuery = false
		claim.CanTouch = false
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ClaimPrompt"
		prompt.ActionText = "Claim Plot"
		prompt.ObjectText = "Free plot"
		prompt.MaxActivationDistance = 30
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = 0.3
		prompt.Parent = claim
		-- where the owner spawns and where tycoon buttons appear
		local spawnPart = Kit.Part(plot, { Name = "SpawnPoint", Size = Vector3.new(4, 0.2, 4), CFrame = cf * CFrame.new(0, 0.05, -WorldBuilder.PlotSpawnS), Transparency = 1, CanCollide = false })
		spawnPart.CanQuery = false
		local built = Instance.new("Folder")
		built.Name = "Built"
		built.Parent = plot
		plot.PrimaryPart = ground
		plot.Parent = plots
	end
	plots.Parent = workspace
end

---------------------------------------------------------------------
-- FISHING ZONES (one small themed island per water, far from the hub)
---------------------------------------------------------------------
local ZONE_THEME = {
	River = { Ground = C.Grass, Material = Enum.Material.Grass, Tree = "Pine", Rock = C.Rock },
	Lake = { Ground = Color3.fromRGB(120, 190, 90), Material = Enum.Material.Grass, Tree = "Pine", Rock = Color3.fromRGB(160, 160, 175), Mountains = true },
	Reef = { Ground = C.Sand, Material = Enum.Material.Sand, Tree = "Palm", Rock = Color3.fromRGB(230, 200, 170), Coral = true },
	Amazon = { Ground = Color3.fromRGB(60, 150, 55), Material = Enum.Material.Grass, Tree = "Palm", Rock = Color3.fromRGB(120, 110, 90), Jungle = true },
	Ocean = { Ground = Color3.fromRGB(225, 205, 160), Material = Enum.Material.Sand, Tree = "Palm", Rock = C.RockDark, Buoys = true },
	Arctic = { Ground = Color3.fromRGB(240, 248, 255), Material = Enum.Material.Snow, Tree = "SnowPine", Rock = Color3.fromRGB(190, 215, 235), Ice = true },
	DeepSea = { Ground = Color3.fromRGB(70, 55, 110), Material = Enum.Material.Slate, Tree = "Crystal", Rock = Color3.fromRGB(80, 70, 130), Glow = true },
	-- rebirth waters
	Lagoon = {
		Ground = Color3.fromRGB(90, 60, 150), Material = Enum.Material.Grass, Tree = "Mushroom", Rock = Color3.fromRGB(120, 95, 170),
		Shore = Color3.fromRGB(205, 175, 235), Glow = true, GlowColor = Color3.fromRGB(255, 140, 235),
	},
	Volcano = {
		Ground = Color3.fromRGB(48, 42, 42), Material = Enum.Material.Basalt, Tree = "Spire", Rock = Color3.fromRGB(42, 38, 40),
		Shore = Color3.fromRGB(30, 27, 28), ShoreMaterial = Enum.Material.Basalt,
		Water = { Material = Enum.Material.CrackedLava, Transparency = 0, Floor = Color3.fromRGB(40, 20, 15), FloorMaterial = Enum.Material.Basalt },
		WaterColor = Color3.fromRGB(255, 110, 30),
	},
	Sky = {
		Ground = Color3.fromRGB(190, 240, 195), Material = Enum.Material.Grass, Tree = "PastelPine", Rock = Color3.fromRGB(225, 228, 245),
		Shore = Color3.fromRGB(250, 250, 255), ShoreMaterial = Enum.Material.SmoothPlastic,
		Water = { Transparency = 0.3, Reflectance = 0.1, Floor = Color3.fromRGB(235, 245, 255), FloorMaterial = Enum.Material.SmoothPlastic },
	},
	Cosmic = {
		Ground = Color3.fromRGB(32, 22, 55), Material = Enum.Material.Slate, Tree = "Crystal", Rock = Color3.fromRGB(55, 45, 85),
		Shore = Color3.fromRGB(45, 32, 75), ShoreMaterial = Enum.Material.Slate, CrystalColor = Color3.fromRGB(190, 130, 255),
		Glow = true, GlowColor = Color3.fromRGB(235, 225, 255),
		Water = { Material = Enum.Material.Glass, Transparency = 0.05, Reflectance = 0.35, Floor = Color3.fromRGB(10, 5, 20), FloorMaterial = Enum.Material.Slate },
		WaterColor = Color3.fromRGB(25, 10, 50),
	},
}

-- Decoration part: anchored, no collision, ignored by raycasts (fishing casts) and touches.
local function deco(parent: Instance, props: Kit.PartProps, glow: boolean?): BasePart
	props.CanCollide = false
	if glow then
		props.CastShadow = false
	end
	local p = Kit.Part(parent, props)
	p.CanQuery = false
	p.CanTouch = false
	return p
end

-- Squashed sphere (a Block with a Sphere mesh), for clouds.
local function blob(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number?): BasePart
	local p = deco(parent, { Name = name, Size = size, CFrame = cf, Color = color, Material = Enum.Material.SmoothPlastic, Transparency = transparency }, true)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	for k, v in props do
		(pe :: any)[k] = v
	end
	pe.Parent = parent
	return pe
end

-- Theme extras for the rebirth waters (each well under 60 parts).
local ZONE_EXTRAS: { [string]: (zone: Model, center: Vector3, top: number, rng: Random) -> () } = {}

ZONE_EXTRAS.Lagoon = function(zone, center, top, rng)
	-- pink crystal clusters standing in the shallows
	for i = 1, 7 do
		local a = (i / 7) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local r = rng:NextNumber(75, 140)
		local p = center + Vector3.new(math.sin(a) * r, 0, math.cos(a) * r)
		for j = 1, 3 do
			local h = rng:NextNumber(5, 12) * (if j == 1 then 1.3 else 0.8)
			deco(zone, { Name = "PinkCrystal", Size = Vector3.new(2.2, h, 2.2), CFrame = CFrame.new(p + Vector3.new(rng:NextNumber(-3, 3), h / 2 - 2, rng:NextNumber(-3, 3))) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 3), rng:NextNumber(-0.35, 0.35)), Color = Color3.fromRGB(255, 120, 220), Material = Enum.Material.Neon, Transparency = 0.15 }, true)
		end
	end
	-- purple mist drifting over the water
	for i = 1, 4 do
		local a = (i / 4) * math.pi * 2 + 0.4
		local holder = deco(zone, { Name = "Mist", Size = Vector3.new(120, 1, 120), CFrame = CFrame.new(center + Vector3.new(math.sin(a) * 120, 1.5, math.cos(a) * 120)), Transparency = 1 }, true)
		emitter(holder, {
			Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(190, 120, 255), Color3.fromRGB(255, 160, 240)),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.75), NumberSequenceKeypoint.new(1, 1) }),
			Size = NumberSequence.new(10, 18), Lifetime = NumberRange.new(8, 12), Rate = 3, Speed = NumberRange.new(0.5, 1.5),
			RotSpeed = NumberRange.new(-10, 10), LightEmission = 0.4, SpreadAngle = Vector2.new(180, 20),
		})
	end
end

ZONE_EXTRAS.Volcano = function(zone, center, top, rng)
	-- glowing lava rocks in the lava
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(75, 150)
		local s = rng:NextNumber(5, 9)
		local rock = deco(zone, { Name = "LavaRock", Size = Vector3.new(s, s * 0.7, s * 0.9), CFrame = CFrame.new(center + Vector3.new(math.sin(a) * r, s * 0.15, math.cos(a) * r)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 3), rng:NextNumber(-0.3, 0.3)), Color = Color3.fromRGB(255, 90, 25), Material = Enum.Material.CrackedLava }, true)
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 120, 40)
		l.Range = 16
		l.Brightness = 2
		l.Parent = rock
	end
	-- smoking vents on the shore
	for i = 1, 3 do
		local a = math.rad(150 + i * 60)
		local p = center + Vector3.new(math.sin(a) * 46, top, math.cos(a) * 46)
		deco(zone, { Name = "Vent", Shape = "Cylinder", Size = Vector3.new(2.5, 6, 6), CFrame = CFrame.new(p + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(35, 30, 30), Material = Enum.Material.Basalt })
		local core = deco(zone, { Name = "VentGlow", Shape = "Cylinder", Size = Vector3.new(0.3, 3.6, 3.6), CFrame = CFrame.new(p + Vector3.new(0, 2.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon }, true)
		emitter(core, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(70, 60, 60)), Transparency = NumberSequence.new(0.4, 1), Size = NumberSequence.new(3, 9), Lifetime = NumberRange.new(4, 6), Rate = 4, Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(12, 12), EmissionDirection = Enum.NormalId.Right })
		emitter(core, { Texture = SPARKLE, Color = ColorSequence.new(Color3.fromRGB(255, 150, 40)), LightEmission = 1, Size = NumberSequence.new(0.5, 0), Lifetime = NumberRange.new(1, 2), Rate = 10, Speed = NumberRange.new(6, 12), SpreadAngle = Vector2.new(25, 25), EmissionDirection = Enum.NormalId.Right, Acceleration = Vector3.new(0, -6, 0) })
	end
	-- the volcano in the distance: stacked basalt rings with a glowing crater and smoke
	local vp = center + Vector3.new(-120, 0, -340)
	local h = 0
	for i = 1, 5 do
		local ring = 220 - i * 36
		local rh = 26
		deco(zone, { Name = "Volcano", Shape = "Cylinder", Size = Vector3.new(rh, ring, ring), CFrame = CFrame.new(vp + Vector3.new(0, h + rh / 2 - 4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(45 + i * 4, 38 + i * 3, 38 + i * 3), Material = Enum.Material.Basalt })
		h += rh - 4
	end
	local crater = deco(zone, { Name = "Crater", Shape = "Cylinder", Size = Vector3.new(1, 30, 30), CFrame = CFrame.new(vp + Vector3.new(0, h - 3.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 110, 30), Material = Enum.Material.Neon }, true)
	emitter(crater, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(60, 50, 50)), Transparency = NumberSequence.new(0.3, 1), Size = NumberSequence.new(20, 45), Lifetime = NumberRange.new(8, 12), Rate = 3, Speed = NumberRange.new(8, 14), SpreadAngle = Vector2.new(15, 15), EmissionDirection = Enum.NormalId.Right })
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 110, 30)
	glow.Range = 60
	glow.Brightness = 3
	glow.Parent = crater
end

ZONE_EXTRAS.Sky = function(zone, center, top, rng)
	local white = Color3.fromRGB(252, 252, 255)
	-- a ring of cloud under the shoreline, so the island floats on clouds
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2
		blob(zone, "ShoreCloud", Vector3.new(36, 9, 26), CFrame.new(center + Vector3.new(math.sin(a) * 66, -1.5, math.cos(a) * 66)) * CFrame.Angles(0, a, 0), white, 0.05)
	end
	-- big puffy clouds around the edges of the lake
	for i = 1, 11 do
		local a = (i / 11) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local r = rng:NextNumber(170, 280)
		local p = center + Vector3.new(math.sin(a) * r, rng:NextNumber(2, 10), math.cos(a) * r)
		local s = rng:NextNumber(26, 40)
		for j = 1, 3 do
			local off = Vector3.new((j - 2) * s * 0.55, (if j == 2 then s * 0.18 else 0), rng:NextNumber(-4, 4))
			blob(zone, "Cloud", Vector3.new(s * (if j == 2 then 1 else 0.75), s * 0.45, s * 0.6), CFrame.new(p) * CFrame.Angles(0, a + math.pi / 2, 0) * CFrame.new(off), white, 0.12)
		end
	end
	-- two floating islands in the distance
	for i, spot in { Vector3.new(-170, 55, -210), Vector3.new(210, 75, -130) } do
		local p = center + spot
		local r = 18 + i * 4
		deco(zone, { Name = "FloatIsland", Shape = "Cylinder", Size = Vector3.new(4, r * 2, r * 2), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(180, 235, 185), Material = Enum.Material.Grass })
		deco(zone, { Name = "FloatRock", Shape = "Cylinder", Size = Vector3.new(10, r * 1.6, r * 1.6), CFrame = CFrame.new(p - Vector3.new(0, 6.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(215, 205, 235), Material = Enum.Material.SmoothPlastic })
		deco(zone, { Name = "FloatRock", Shape = "Cylinder", Size = Vector3.new(10, r * 0.9, r * 0.9), CFrame = CFrame.new(p - Vector3.new(0, 15, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 190, 225), Material = Enum.Material.SmoothPlastic })
		blob(zone, "Cloud", Vector3.new(r * 2.6, 8, r * 2), CFrame.new(p - Vector3.new(0, 14, 0)), white, 0.15)
	end
end

ZONE_EXTRAS.Cosmic = function(zone, center, top, rng)
	-- twinkling stars over the water and up in the sky
	for i, y in { 6, 45 } do
		local field = deco(zone, { Name = "StarField", Size = Vector3.new(500, if i == 1 then 8 else 60, 500), CFrame = CFrame.new(center + Vector3.new(0, y, 0)), Transparency = 1 }, true)
		emitter(field, {
			Texture = SPARKLE, Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(200, 170, 255)),
			LightEmission = 1, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, if i == 1 then 0.9 else 2), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(2, 4), Rate = if i == 1 then 60 else 40, Speed = NumberRange.new(0, 0.3), SpreadAngle = Vector2.new(180, 180),
			Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
	end
	-- glowing planets floating far away above the water
	local planets = {
		{ Vector3.new(-220, 90, -300), 70, Color3.fromRGB(255, 140, 90) },
		{ Vector3.new(260, 130, -240), 46, Color3.fromRGB(110, 190, 255) },
		{ Vector3.new(40, 160, -380), 90, Color3.fromRGB(200, 120, 255) },
		{ Vector3.new(-320, 60, 120), 34, Color3.fromRGB(120, 255, 200) },
		{ Vector3.new(300, 70, 160), 28, Color3.fromRGB(255, 220, 120) },
	}
	for i, pl in planets do
		local planet = deco(zone, { Name = "Planet", Shape = "Ball", Size = Vector3.one * pl[2], CFrame = CFrame.new(center + pl[1]), Color = pl[3], Material = Enum.Material.Neon, Transparency = 0.15 }, true)
		if i == 3 then
			deco(zone, { Name = "PlanetRing", Shape = "Cylinder", Size = Vector3.new(1, pl[2] * 1.9, pl[2] * 1.9), CFrame = planet.CFrame * CFrame.Angles(0.35, 0, math.rad(90) + 0.25), Color = Color3.fromRGB(255, 210, 255), Material = Enum.Material.Neon, Transparency = 0.45 }, true)
		end
	end
end

local function buildZone(zones: Folder, waterIndex: number, rng: Random)
	local water = GameConfig.Waters[waterIndex]
	local theme = ZONE_THEME[water.Id]
	local center = WorldBuilder.ZoneCenter(waterIndex)
	local zone = Instance.new("Model")
	zone.Name = water.Id
	zone:SetAttribute("WaterId", water.Id)
	makeWater(zone, center, 900, water.Id, theme.WaterColor or water.WaterColor, theme.Water)
	local top = 3
	vcyl(zone, "Island", center + Vector3.new(0, top - 4, 0), 55, 8, theme.Ground, theme.Material)
	vcyl(zone, "Shore", center + Vector3.new(0, top - 4.6, 0), 61, 6.6, theme.Shore or C.SandWet, theme.ShoreMaterial or Enum.Material.Sand)
	-- rocks around
	for i = 1, 14 do
		local a = (i / 14) * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		if math.abs(math.sin(a)) > 0.3 or math.cos(a) < 0 then -- keep the front (+Z) open
			Kit.Rock(zone, CFrame.new(center + Vector3.new(math.sin(a) * 58, top - 1, math.cos(a) * 58)), rng:NextNumber(6, 10), rng, theme.Rock)
		end
	end
	-- trees / props
	for i = 1, 8 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(20, 45)
		local p = center + Vector3.new(math.sin(a) * r, top, math.cos(a) * r)
		if math.cos(a) > 0.6 and r < 40 then
			continue -- keep the landing area clear
		end
		if theme.Tree == "Pine" then
			Kit.Pine(zone, CFrame.new(p), rng:NextNumber(16, 26))
		elseif theme.Tree == "SnowPine" then
			Kit.Pine(zone, CFrame.new(p), rng:NextNumber(16, 26), Color3.fromRGB(70, 130, 110))
		elseif theme.Tree == "PastelPine" then
			Kit.Pine(zone, CFrame.new(p), rng:NextNumber(14, 22), if i % 2 == 0 then Color3.fromRGB(255, 190, 225) else Color3.fromRGB(200, 225, 255))
		elseif theme.Tree == "Palm" then
			Kit.Palm(zone, CFrame.lookAt(p, p + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))), rng:NextNumber(18, 28), rng:NextNumber(0.1, 0.35))
		elseif theme.Tree == "Mushroom" then
			-- glowing giant mushroom
			local h = rng:NextNumber(7, 13)
			local capColor = if i % 2 == 0 then Color3.fromRGB(255, 120, 230) else Color3.fromRGB(110, 240, 255)
			deco(zone, { Name = "MushroomStem", Shape = "Cylinder", Size = Vector3.new(h, 1.8, 1.8), CFrame = CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(240, 230, 255) })
			local cap = blob(zone, "MushroomCap", Vector3.new(h * 0.9, h * 0.35, h * 0.9), CFrame.new(p + Vector3.new(0, h, 0)), capColor)
			cap.Material = Enum.Material.Neon
			local l = Instance.new("PointLight")
			l.Color = capColor
			l.Range = 14
			l.Brightness = 1.5
			l.Parent = cap
		elseif theme.Tree == "Spire" then
			-- basalt spire with a glowing lava crack on top
			local h = rng:NextNumber(9, 16)
			Kit.Part(zone, { Name = "Spire", Size = Vector3.new(3.2, h, 3.2), CFrame = CFrame.new(p + Vector3.new(0, h / 2 - 1, 0)) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(0, 3), rng:NextNumber(-0.15, 0.15)), Color = Color3.fromRGB(38, 34, 36), Material = Enum.Material.Basalt })
			deco(zone, { Name = "SpireGlow", Size = Vector3.new(1.4, 1.6, 1.4), CFrame = CFrame.new(p + Vector3.new(0, h - 0.6, 0)) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(255, 110, 30), Material = Enum.Material.Neon }, true)
		else
			local h = rng:NextNumber(8, 16)
			Kit.Part(zone, { Name = "Crystal", Size = Vector3.new(3, h, 3), CFrame = CFrame.new(p + Vector3.new(0, h / 2 - 1, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 3), rng:NextNumber(-0.3, 0.3)), Color = theme.CrystalColor or Color3.fromRGB(150, 100, 255), Material = Enum.Material.Neon })
		end
	end
	if theme.Jungle then
		for i = 1, 10 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(25, 50)
			Kit.Part(zone, { Name = "JungleBush", Shape = "Ball", Size = Vector3.one * rng:NextNumber(6, 10), CFrame = CFrame.new(center + Vector3.new(math.sin(a) * r, top + 1, math.cos(a) * r)), Color = Color3.fromRGB(40, 120, 45), Material = Enum.Material.Grass })
		end
	end
	if theme.Coral then
		local colors = { Color3.fromRGB(255, 110, 150), Color3.fromRGB(255, 170, 60), Color3.fromRGB(170, 90, 255), Color3.fromRGB(60, 220, 200) }
		for i = 1, 26 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(70, 160)
			local p = center + Vector3.new(math.sin(a) * r, -4, math.cos(a) * r)
			local c = colors[rng:NextInteger(1, #colors)]
			for j = 1, 3 do
				local coral = Kit.Part(zone, { Name = "Coral", Shape = j == 1 and "Ball" or nil, Size = j == 1 and Vector3.one * 3 or Vector3.new(0.9, rng:NextNumber(2.5, 4), 0.9), CFrame = CFrame.new(p + Vector3.new(rng:NextNumber(-1.5, 1.5), 1, rng:NextNumber(-1.5, 1.5))) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4)), Color = c, CanCollide = false })
				coral.CanQuery = false
			end
		end
	end
	if theme.Mountains then
		for i = 1, 6 do
			local a = math.rad(-150 + i * 50)
			local p = center + Vector3.new(math.sin(a) * 330, 0, -math.abs(math.cos(a)) * 330)
			local h = rng:NextNumber(90, 150)
			local m = Kit.Part(zone, { Name = "Mountain", Shape = "Wedge", Size = Vector3.new(120, h, 80), CFrame = CFrame.new(p + Vector3.new(0, h / 2 - 4, 0)) * CFrame.Angles(0, math.rad(rng:NextNumber(-20, 20)), 0), Color = Color3.fromRGB(140, 145, 160), Material = Enum.Material.Rock })
			m.CanQuery = false
			local m2 = Kit.Part(zone, { Name = "Mountain", Shape = "Wedge", Size = Vector3.new(120, h, 80), CFrame = m.CFrame * CFrame.new(0, 0, -80) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(150, 155, 170), Material = Enum.Material.Rock })
			m2.CanQuery = false
		end
	end
	if theme.Ice then
		for i = 1, 12 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(90, 300)
			local s = rng:NextNumber(10, 26)
			local berg = Kit.Part(zone, { Name = "Iceberg", Size = Vector3.new(s, s * 0.8, s * 1.2), CFrame = CFrame.new(center + Vector3.new(math.sin(a) * r, s * 0.2, math.cos(a) * r)) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 3), rng:NextNumber(-0.2, 0.2)), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Ice })
			berg.CanQuery = false
		end
	end
	if theme.Buoys then
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			local p = center + Vector3.new(math.sin(a) * 120, 0.5, math.cos(a) * 120)
			Kit.Column(zone, CFrame.new(p), 4, 2.4, i % 2 == 0 and C.Red or C.White, nil, "Buoy")
		end
	end
	if theme.Glow then
		for i = 1, 16 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(70, 220)
			local orb = Kit.Part(zone, { Name = "GlowOrb", Shape = "Ball", Size = Vector3.one * rng:NextNumber(1.5, 3), CFrame = CFrame.new(center + Vector3.new(math.sin(a) * r, -1.5, math.cos(a) * r)), Color = theme.GlowColor or Color3.fromRGB(110, 255, 230), Material = Enum.Material.Neon, CanCollide = false })
			orb.CanQuery = false
		end
	end
	local extras = ZONE_EXTRAS[water.Id]
	if extras then
		extras(zone, center, top, rng)
	end
	-- arrival point and the portal home
	local arrive = Kit.Part(zone, { Name = "ArrivePoint", Size = Vector3.new(6, 0.2, 6), CFrame = CFrame.lookAt(center + Vector3.new(0, top + 0.1, 30), center + Vector3.new(0, top + 0.1, 200)), Transparency = 1, CanCollide = false })
	arrive.CanQuery = false
	local portalAt = CFrame.lookAt(center + Vector3.new(0, top, 0), center + Vector3.new(0, top, 100))
	Kit.Part(zone, { Name = "PortalBase", Shape = "Cylinder", Size = Vector3.new(1, 14, 14), CFrame = portalAt * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Stone, Material = Enum.Material.Cobblestone })
	for _, s in { -1, 1 } do
		Kit.Column(zone, portalAt * CFrame.new(s * 5, 1, 0), 11, 1.8, C.WoodDark, Enum.Material.Wood, "PortalPost")
	end
	Kit.Part(zone, { Name = "PortalTop", Size = Vector3.new(12.5, 1.6, 2), CFrame = portalAt * CFrame.new(0, 12.5, 0), Color = C.WoodDark, Material = Enum.Material.Wood })
	local portal = Kit.Part(zone, { Name = "HomePortal", Size = Vector3.new(8.2, 10.6, 0.6), CFrame = portalAt * CFrame.new(0, 6.4, 0), Color = Color3.fromRGB(120, 230, 255), Material = Enum.Material.Neon, Transparency = 0.25, CanCollide = false })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HomePrompt"
	prompt.ActionText = "Go Home"
	prompt.ObjectText = "Back to the island"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = portal
	Kit.Sign(zone, portalAt * CFrame.new(0, 16, 0) * CFrame.Angles(0, math.pi, 0), 14, 3.6, water.Emoji .. " " .. string.upper(water.Name), nil, 0)
	zone.Parent = zones
end

---------------------------------------------------------------------
-- ENTRY POINT
---------------------------------------------------------------------
-- Capture the Flag arena on the round plaza in the middle of the island.
-- The flag itself is spawned at runtime by the server (Combat) on the part named FlagHome.
WorldBuilder.FlagCenter = Vector3.new(0, 3.62, 25)
function WorldBuilder.BuildFlagArena(map: Instance)
	local old = map:FindFirstChild("FlagArena")
	if old then
		old:Destroy()
	end
	local arena = Instance.new("Model")
	arena.Name = "FlagArena"
	local c = WorldBuilder.FlagCenter
	local flat = function(x: number, z: number, y: number?): CFrame
		return CFrame.new(c.X + x, c.Y + (y or 0), c.Z + z)
	end
	-- floor: stone disc with red/blue neon rings
	Kit.Part(arena, { Name = "Floor", Shape = "Cylinder", Size = Vector3.new(0.3, 46, 46), CFrame = flat(0, 0, 0.15) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Stone, Material = Enum.Material.Slate })
	local ring = Kit.Part(arena, { Name = "RingOuter", Shape = "Cylinder", Size = Vector3.new(0.32, 47.5, 47.5), CFrame = flat(0, 0, 0.045) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 70, 70), Material = Enum.Material.Neon })
	ring.CanCollide = false
	Kit.Part(arena, { Name = "Inner", Shape = "Cylinder", Size = Vector3.new(0.34, 14, 14), CFrame = flat(0, 0, 0.26) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 120, 230), Material = Enum.Material.SmoothPlastic })
	-- pedestal with a gold rim; FlagHome marks where the flag stands
	Kit.Part(arena, { Name = "Pedestal", Shape = "Cylinder", Size = Vector3.new(1.4, 6, 6), CFrame = flat(0, 0, 1) * CFrame.Angles(0, 0, math.rad(90)), Color = C.Stone, Material = Enum.Material.Cobblestone })
	local rim = Kit.Part(arena, { Name = "PedestalRim", Shape = "Cylinder", Size = Vector3.new(0.3, 6.6, 6.6), CFrame = flat(0, 0, 1.6) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Neon })
	rim.CanCollide = false
	local home = Kit.Part(arena, { Name = "FlagHome", Size = Vector3.new(1, 1, 1), CFrame = flat(0, 0, 2.2), Transparency = 1 })
	home.CanCollide = false
	home.CanQuery = false
	-- cover: stone walls on the diagonals, crates on the sides (the path stays open)
	for _, deg in { 45, 135, 225, 315 } do
		local a = math.rad(deg)
		local pos = flat(math.sin(a) * 17, math.cos(a) * 17, 2.2)
		local wallCf = CFrame.lookAt(pos.Position, Vector3.new(c.X, pos.Y, c.Z))
		Kit.Part(arena, { Name = "Cover", Size = Vector3.new(8, 4.4, 2), CFrame = wallCf, Color = C.Rock, Material = Enum.Material.Slate })
		Kit.Part(arena, { Name = "CoverTop", Size = Vector3.new(8.4, 0.5, 2.4), CFrame = wallCf * CFrame.new(0, 2.4, 0), Color = Color3.fromRGB(255, 70, 70) })
	end
	for _, x in { -15, 15 } do
		for i, off in { -2.2, 2.2 } do
			Kit.Part(arena, { Name = "Crate", Size = Vector3.new(4, 4, 4), CFrame = flat(x, off, 2.15) * CFrame.Angles(0, math.rad(i * 12), 0), Color = C.WoodLight, Material = Enum.Material.WoodPlanks })
		end
		Kit.Part(arena, { Name = "Crate", Size = Vector3.new(3.4, 3.4, 3.4), CFrame = flat(x, 0, 5.85) * CFrame.Angles(0, math.rad(30), 0), Color = C.Wood, Material = Enum.Material.WoodPlanks })
	end
	-- sign facing the spawn
	local signPos = Vector3.new(c.X + 26, c.Y + 5.2, c.Z + 20)
	local sign = Kit.Sign(arena, CFrame.lookAt(signPos, Vector3.new(0, signPos.Y, 110)), 12, 5, "🚩 CAPTURE THE FLAG\n<font color=\"#7CFF8A\">Run it to your plot = +30% money!</font>", nil, 3)
	sign.Name = "FlagSign"
	arena.Parent = map
	return arena
end

-- Rebuilds a single fishing zone in workspace.Zones (keeps everything else).
function WorldBuilder.BuildZone(waterId: string, seed: number?)
	local index = GameConfig.WaterIndex[waterId]
	assert(index and index > 1, "no fishing zone for " .. tostring(waterId))
	local zones = workspace:FindFirstChild("Zones") :: Folder?
	if not zones then
		local f = Instance.new("Folder")
		f.Name = "Zones"
		f.Parent = workspace
		zones = f
	end
	local old = (zones :: Folder):FindFirstChild(waterId)
	if old then
		old:Destroy()
	end
	buildZone(zones :: Folder, index, Random.new(seed or index * 101))
end

-- Rebuilds only the hub island land, watchtower, pier, rowboat and the 6 plots.
-- Keeps the sea, shop, plaza, flag arena, islets, hub spawn and workspace.Zones untouched.
-- require(game.ServerStorage.WorldBuilder:Clone()).BuildHub()
function WorldBuilder.ExtendSea(map:Folder)
	if map:FindFirstChild("HomeSea") then return end
	local ring=Instance.new("Folder")
	ring.Name="HomeSea"
	for i=-2,1 do for j=-2,1 do
		if (i==-1 or i==0) and (j==-1 or j==0) then continue end
		for _,name in {"Water","SeaFloor"} do
			local part=(map:FindFirstChild(name) :: BasePart):Clone()
			part.Size=Vector3.new(1024,part.Size.Y,1024)
			part.Position=Vector3.new((i+.5)*1024,part.Position.Y,(j+.5)*1024)
			part.Parent=ring
		end
	end end
	ring.Parent=map
end

function WorldBuilder.BuildHub()
	local map = workspace:FindFirstChild("Map") :: Folder
	assert(map, "no workspace.Map; run BuildAll")
	for _, name in { "Island", "Watchtower", "Pier", "Rowboat", "Islets" } do
		local old = map:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	buildIsland(map, Random.new(1337)) -- same seed BuildAll gives the island
	task.wait()
	buildTower(map)
	buildPier(map)
	WorldBuilder.Rowboat(map, CFrame.new(22, 0.2, WorldBuilder.PierStart + 55) * CFrame.Angles(0, math.rad(15), 0))
	task.wait()
	buildIslets(map, Random.new(7331))
	buildPlots(Random.new(1337))
	return true
end

function WorldBuilder.BuildAll()
	local rng = Random.new(1337)
	for _, name in { "Map", "Zones" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local map = Instance.new("Folder")
	map.Name = "Map"
	makeWater(map, Vector3.zero, 2048, "Pond", GameConfig.Waters[1].WaterColor)
	WorldBuilder.ExtendSea(map)
	buildIsland(map, rng)
	task.wait()
	buildShop(map)
	buildTower(map)
	buildPier(map)
	WorldBuilder.Rowboat(map, CFrame.new(22, 0.2, WorldBuilder.PierStart + 55) * CFrame.Angles(0, math.rad(15), 0))
	buildIslets(map, rng)
	buildPlazaProps(map)
	WorldBuilder.BuildFlagArena(map)
	-- spawn on the plaza, looking at the shop
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, WorldBuilder.IslandTop + 0.2, 110), Vector3.new(0, WorldBuilder.IslandTop + 0.2, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = map
	map.Parent = workspace
	task.wait()
	buildPlots(rng)
	task.wait()
	local zones = Instance.new("Folder")
	zones.Name = "Zones"
	zones.Parent = workspace
	for i = 2, #GameConfig.Waters do
		buildZone(zones, i, rng)
		task.wait()
	end
	return true
end

return WorldBuilder

