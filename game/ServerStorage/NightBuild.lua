--!strict
-- NightBuild (22 Dec, night worker): the LIGHTHOUSE and the night pad pieces on "Lighthouse Point", a stone quay
-- on the beach left of your dock (plot space x -90..-54, s 66..104; the sea starts at s ~72).
-- Player scale: 9-wide x 9-tall door, 1-stud spiral steps (21) up to an open lamp gallery, every collider a box.
-- Night lights carry the CollectionService tag "NightLight" (off by day, NightClient switches them) and glowing
-- parts the tag "NightGlow" (Neon at night). Plot space: L(x, y, s), y = 0 is the plot floor, water at y -4.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Kit = require(ServerStorage:WaitForChild("BuildKit"))

type LFn = (x: number, y: number, s: number) -> CFrame

local NightBuild = {}

local QUAY_Y = -1 -- quay top (plot y); the beach sand is at -1.1
local LH_X, LH_S = -72, 88 -- tower centre
NightBuild.Tower = Vector3.new(LH_X, QUAY_Y, LH_S)
NightBuild.LampY = QUAY_Y + 26.5

local WHITE = Color3.fromRGB(245, 243, 236)
local RED = Color3.fromRGB(205, 52, 48)
local STONE = Color3.fromRGB(128, 132, 140)
local STONE_D = Color3.fromRGB(96, 100, 110)
local WOOD = Color3.fromRGB(150, 98, 58)
local WOOD_D = Color3.fromRGB(105, 68, 42)
local LAMP = Color3.fromRGB(255, 232, 160)
local MOON = Color3.fromRGB(255, 244, 190)

-- Pads: (x, s) and height. The Lighthouse pad stands on the beach (the quay comes with the Lighthouse).
NightBuild.PadSpots = {
	Night_Lighthouse = Vector3.new(-72, -1.1, 67),
	Night_DockGlow = Vector3.new(-86, QUAY_Y, 72),
	Night_GlowBait = Vector3.new(-58, QUAY_Y, 72),
	Night_MoonSign = Vector3.new(-86, QUAY_Y, 79),
	Night_NightCrew = Vector3.new(-58, QUAY_Y, 79),
	Night_Fireflies = Vector3.new(-86, QUAY_Y, 100),
	Night_StarNet = Vector3.new(-58, QUAY_Y, 100),
	Night_BeaconLens = Vector3.new(-72, QUAY_Y, 101),
}

local function part(m: Instance, props: any): BasePart
	return Kit.Part(m, props)
end
local function nightLight(parent: Instance, color: Color3, range: number, bright: number, kind: string?): Light
	local l: Light
	if kind == "Spot" then
		local s = Instance.new("SpotLight")
		s.Angle = 70
		s.Face = Enum.NormalId.Bottom
		l = s
	else
		l = Instance.new("PointLight")
	end
	l.Color = color
	l.Range = range
	l.Brightness = bright
	l.Shadows = false
	l.Enabled = false -- NightClient turns it on at night
	l:SetAttribute("NightBrightness", bright)
	l.Parent = parent
	CollectionService:AddTag(l, "NightLight")
	return l
end
local function glow(p: BasePart): BasePart
	p:SetAttribute("DayMaterial", p.Material.Name)
	CollectionService:AddTag(p, "NightGlow")
	return p
end

-- A tall lamp post (box collider post, glowing head)
local function lampPost(m: Instance, at: CFrame, h: number, color: Color3?)
	part(m, { Name = "PostBase", Size = Vector3.new(1.4, 0.6, 1.4), CFrame = at * CFrame.new(0, 0.3, 0), Color = STONE_D, Material = Enum.Material.Slate })
	part(m, { Name = "Post", Size = Vector3.new(0.6, h, 0.6), CFrame = at * CFrame.new(0, h / 2, 0), Color = Color3.fromRGB(45, 48, 58), Material = Enum.Material.Metal })
	part(m, { Name = "Arm", Size = Vector3.new(0.3, 0.3, 1.6), CFrame = at * CFrame.new(0, h - 0.3, 0), Color = Color3.fromRGB(45, 48, 58), Material = Enum.Material.Metal, CanCollide = false })
	local head = glow(part(m, { Name = "LampGlass", Size = Vector3.new(1.1, 1.4, 1.1), CFrame = at * CFrame.new(0, h + 0.5, 0), Color = color or LAMP, Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false, CastShadow = false }))
	part(m, { Name = "LampCap", Size = Vector3.new(1.5, 0.35, 1.5), CFrame = at * CFrame.new(0, h + 1.35, 0), Color = Color3.fromRGB(45, 48, 58), Material = Enum.Material.Metal, CanCollide = false })
	nightLight(head, color or LAMP, 20, 1.6)
end

-- Lighthouse Point quay + the tower
local function lighthouse(m: Model, L: LFn)
	-- the quay: one solid stone block from below the sea floor to QUAY_Y, plus a kerb and a few rocks
	local x0, x1, s0, s1 = -90, -54, 66, 104
	local cx, cs = (x0 + x1) / 2, (s0 + s1) / 2
	part(m, { Name = "Quay", Size = Vector3.new(x1 - x0, 8, s1 - s0), CFrame = L(cx, QUAY_Y - 4, cs), Color = STONE, Material = Enum.Material.Slate })
	part(m, { Name = "QuayTop", Size = Vector3.new(x1 - x0 - 1, 0.2, s1 - s0 - 1), CFrame = L(cx, QUAY_Y + 0.05, cs), Color = Color3.fromRGB(150, 150, 152), Material = Enum.Material.Cobblestone, CanCollide = false })
	for _, side in { { x0 + 0.5, cs, 1, s1 - s0 }, { x1 - 0.5, cs, 1, s1 - s0 }, { cx, s1 - 0.5, x1 - x0, 1 } } do
		part(m, { Name = "Kerb", Size = Vector3.new(side[3], 1, side[4]), CFrame = L(side[1], QUAY_Y + 0.5, side[2]), Color = STONE_D, Material = Enum.Material.Slate })
	end
	local rng = Random.new(7)
	for i = 1, 9 do
		local a = (i / 9) * math.pi * 1.2 - 0.1
		local px = cx + math.cos(a) * 21
		local ps = cs + 6 + math.sin(a) * 19
		Kit.Rock(m, L(px, -4.5, ps), rng:NextNumber(3, 5.5), rng)
	end
	-- the tower: 20-sided shaft, outer radius 9, red / white bands, door facing the beach (-s)
	local base = L(LH_X, QUAY_Y, LH_S)
	local N, R, T, H = 20, 8.4, 1.2, 22
	local segW = 2 * R * math.tan(math.pi / N) + 0.35
	local BAND = H / 5
	local doorAngles = { math.pi - math.rad(18), math.pi, math.pi + math.rad(18) }
	local function isDoor(a: number): boolean
		for _, d in doorAngles do
			if math.abs(((a - d + math.pi) % (2 * math.pi)) - math.pi) < 0.01 then return true end
		end
		return false
	end
	part(m, { Name = "Plinth", Size = Vector3.new(21, 1, 21), CFrame = base * CFrame.new(0, 0.5 - 1, 0), Color = STONE_D, Material = Enum.Material.Slate, CanCollide = false })
	for i = 0, N - 1 do
		local a = i * 2 * math.pi / N
		local rot = base * CFrame.Angles(0, a, 0)
		for band = 0, 4 do
			local y0, y1 = band * BAND, math.min((band + 1) * BAND, 21) -- the parapet takes over at the gallery floor
			if isDoor(a) and y1 <= 9.05 then
				continue -- door opening: 9 tall
			end
			if isDoor(a) and y0 < 9 then
				y0 = 9
			end
			part(m, { Name = "Wall", Size = Vector3.new(segW, y1 - y0, T), CFrame = rot * CFrame.new(0, (y0 + y1) / 2, -R), Color = if band % 2 == 0 then WHITE else RED, Material = Enum.Material.SmoothPlastic })
		end
		-- parapet round the gallery (y 21 .. 24.5)
		part(m, { Name = "Parapet", Size = Vector3.new(segW, 3.5, T), CFrame = rot * CFrame.new(0, 21 + 1.75, -R), Color = Color3.fromRGB(40, 44, 54), Material = Enum.Material.Metal })
	end
	-- door frame + sign
	local door = base * CFrame.Angles(0, math.pi, 0)
	for _, sx in { -4.6, 4.6 } do
		part(m, { Name = "DoorFrame", Size = Vector3.new(0.8, 9.6, 2), CFrame = door * CFrame.new(sx, 4.8, -R - 0.2), Color = WOOD_D, Material = Enum.Material.Wood, CanCollide = false })
	end
	part(m, { Name = "DoorHead", Size = Vector3.new(10, 0.8, 2), CFrame = door * CFrame.new(0, 9.4, -R - 0.2), Color = WOOD_D, Material = Enum.Material.Wood, CanCollide = false })
	local _, label = Kit.Sign(m, door * CFrame.new(0, 11.6, -R - 0.9) * CFrame.Angles(0, math.pi, 0), 8, 1.6, "🌙 LIGHTHOUSE", Color3.fromRGB(255, 235, 150), 0)
	label.TextColor3 = Color3.fromRGB(255, 235, 150)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Post" and p.Parent and p.Parent ~= m) then
			p.CanCollide = false
		end
	end
	-- inside: a dark floor, the central column, 21 spiral steps (1 stud each, 18 deg apart, start right of the door)
	part(m, { Name = "InnerFloor", Size = Vector3.new(16, 0.2, 16), CFrame = base * CFrame.new(0, 0.1, 0), Color = WOOD_D, Material = Enum.Material.WoodPlanks, CanCollide = false })
	part(m, { Name = "Column", Shape = "Cylinder", Size = Vector3.new(21, 4, 4), CFrame = base * CFrame.new(0, 10.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = WHITE, Material = Enum.Material.Plaster })
	local a0 = math.pi + math.rad(45)
	local STEP = math.rad(18)
	for i = 1, 21 do
		local rot = base * CFrame.Angles(0, a0 + (i - 1) * STEP, 0)
		part(m, { Name = "Step" .. i, Size = Vector3.new(2.1, 1, 6), CFrame = rot * CFrame.new(0, i - 0.5, -4.9), Color = if i % 2 == 0 then WOOD else Color3.fromRGB(170, 115, 70), Material = Enum.Material.WoodPlanks })
	end
	local lamp1 = part(m, { Name = "StairLamp", Size = Vector3.new(0.8, 0.8, 0.8), CFrame = base * CFrame.new(0, 12, 0) * CFrame.new(0, 0, -2.2), Color = LAMP, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	local inner = Instance.new("PointLight")
	inner.Color, inner.Range, inner.Brightness, inner.Shadows = LAMP, 16, 1.2, false
	inner.Parent = lamp1
	-- gallery floor at y 21: radial slabs, open over steps 14..20 (the stairwell keeps 6.5+ studs of headroom)
	for k = 0, 19 do
		if k >= 13 then
			continue
		end
		local rot = base * CFrame.Angles(0, a0 + k * STEP, 0)
		part(m, { Name = "Gallery", Size = Vector3.new(2.9, 1, 7), CFrame = rot * CFrame.new(0, 20.5, -5.4), Color = Color3.fromRGB(70, 74, 84), Material = Enum.Material.DiamondPlate })
	end
	part(m, { Name = "GalleryHub", Shape = "Cylinder", Size = Vector3.new(1, 4.4, 4.4), CFrame = base * CFrame.new(0, 20.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 74, 84), Material = Enum.Material.DiamondPlate })
	-- the lamp: pedestal, glass drum, neon lamp; roof on 6 posts
	part(m, { Name = "Pedestal", Size = Vector3.new(2.4, 3, 2.4), CFrame = base * CFrame.new(0, 22.5, 0), Color = Color3.fromRGB(40, 44, 54), Material = Enum.Material.Metal })
	local lampPart = part(m, { Name = "Lamp", Shape = "Ball", Size = Vector3.new(2.6, 2.6, 2.6), CFrame = base * CFrame.new(0, 25.5, 0), Color = LAMP, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false })
	part(m, { Name = "LampGlass", Shape = "Cylinder", Size = Vector3.new(4, 4.6, 4.6), CFrame = base * CFrame.new(0, 25.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 235, 255), Material = Enum.Material.Glass, Transparency = 0.6, CanCollide = false, CastShadow = false })
	nightLight(lampPart, LAMP, 40, 2.5)
	for i = 0, 5 do
		local rot = base * CFrame.Angles(0, i * math.pi / 3 + 0.26, 0)
		part(m, { Name = "RoofPost", Size = Vector3.new(0.6, 9, 0.6), CFrame = rot * CFrame.new(0, 25.5, -7.6), Color = Color3.fromRGB(40, 44, 54), Material = Enum.Material.Metal })
	end
	part(m, { Name = "Roof", Shape = "Cylinder", Size = Vector3.new(1, 19.5, 19.5), CFrame = base * CFrame.new(0, 30.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = RED, Material = Enum.Material.SmoothPlastic })
	part(m, { Name = "RoofCone1", Shape = "Cylinder", Size = Vector3.new(1.4, 14, 14), CFrame = base * CFrame.new(0, 31.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = RED, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part(m, { Name = "RoofCone2", Shape = "Cylinder", Size = Vector3.new(1.4, 8.5, 8.5), CFrame = base * CFrame.new(0, 33.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = RED, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part(m, { Name = "RoofCone3", Shape = "Cylinder", Size = Vector3.new(1.4, 3.6, 3.6), CFrame = base * CFrame.new(0, 34.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = RED, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	part(m, { Name = "Finial", Shape = "Ball", Size = Vector3.new(1.4, 1.4, 1.4), CFrame = base * CFrame.new(0, 36, 0), Color = Color3.fromRGB(255, 205, 70), Material = Enum.Material.Metal, CanCollide = false })
	-- two quay lamps by the door
	lampPost(m, L(LH_X - 6, QUAY_Y, LH_S - 12), 7)
	lampPost(m, L(LH_X + 6, QUAY_Y, LH_S - 12), 7)
	m:SetAttribute("Lighthouse", true)
	m:SetAttribute("LampHeight", 25.5)
end

local builders: { [string]: (Model, LFn) -> () } = {}
builders.Night_Lighthouse = lighthouse

-- Shore Lamps: a row of lamp posts along the beach in front of the house (clear of the stairs + pier)
builders.Night_DockGlow = function(m, L)
	for _, x in { -50, -34, -18, 18, 34, 50 } do
		lampPost(m, L(x, -1.1, 66.5), 8, Color3.fromRGB(255, 214, 140))
	end
end

-- Glow Bait Stand: counter with glowing jars + a little awning
builders.Night_GlowBait = function(m, L)
	local at = L(-58.5, QUAY_Y, 74.5) * CFrame.Angles(0, math.pi / 2, 0)
	part(m, { Name = "Counter", Size = Vector3.new(6, 3, 2.4), CFrame = at * CFrame.new(0, 1.5, 0), Color = WOOD, Material = Enum.Material.WoodPlanks })
	part(m, { Name = "Top", Size = Vector3.new(6.4, 0.3, 2.8), CFrame = at * CFrame.new(0, 3.15, 0), Color = WOOD_D, Material = Enum.Material.Wood, CanCollide = false })
	local colors = { Color3.fromRGB(90, 255, 220), Color3.fromRGB(255, 120, 220), Color3.fromRGB(150, 255, 90), Color3.fromRGB(120, 170, 255) }
	for i, c in colors do
		local jar = glow(part(m, { Name = "Jar", Shape = "Cylinder", Size = Vector3.new(1.2, 1, 1), CFrame = at * CFrame.new(-2.4 + (i - 1) * 1.6, 3.9, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = c, Material = Enum.Material.Glass, Transparency = 0.1, CanCollide = false, CastShadow = false }))
		if i % 2 == 1 then nightLight(jar, c, 10, 1.2) end
	end
	for _, sx in { -2.9, 2.9 } do
		part(m, { Name = "AwningPost", Size = Vector3.new(0.3, 6.5, 0.3), CFrame = at * CFrame.new(sx, 3.25, -1), Color = WOOD_D, CanCollide = false })
	end
	part(m, { Name = "Awning", Size = Vector3.new(7, 0.3, 3.4), CFrame = at * CFrame.new(0, 6.6, 0) * CFrame.Angles(math.rad(-12), 0, 0), Color = Color3.fromRGB(70, 60, 160), Material = Enum.Material.Fabric, CanCollide = false })
	local _, label = Kit.Sign(m, at * CFrame.new(0, 7.6, -0.6), 6, 1.2, "GLOW BAIT", Color3.fromRGB(160, 255, 230), 0)
	label.TextColor3 = Color3.fromRGB(160, 255, 230)
end

-- Moon Sign: a big crescent moon on two posts, facing the beach
builders.Night_MoonSign = function(m, L)
	local at = L(-87, QUAY_Y, 83) * CFrame.Angles(0, math.pi, 0)
	for _, sx in { -2.5, 2.5 } do
		part(m, { Name = "Post", Size = Vector3.new(0.6, 9, 0.6), CFrame = at * CFrame.new(sx, 4.5, 0), Color = WOOD_D, Material = Enum.Material.Wood })
	end
	local moon = glow(part(m, { Name = "Moon", Shape = "Cylinder", Size = Vector3.new(0.6, 7, 7), CFrame = at * CFrame.new(0, 11, 0) * CFrame.Angles(0, math.rad(90), 0), Color = MOON, Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false }))
	part(m, { Name = "MoonCut", Shape = "Cylinder", Size = Vector3.new(0.7, 6, 6), CFrame = at * CFrame.new(1.8, 11.8, 0) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(30, 36, 70), Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false })
	nightLight(moon, MOON, 22, 1.5)
	for i = 1, 3 do
		glow(part(m, { Name = "Star", Shape = "Ball", Size = Vector3.new(0.8, 0.8, 0.8), CFrame = at * CFrame.new(2.2 + i * 0.5, 9 + i * 1.6, 0), Color = Color3.fromRGB(255, 250, 210), Material = Enum.Material.SmoothPlastic, CanCollide = false }))
	end
end

-- Night Crew Hut: a small hut with a lit window and a lamp over the door
builders.Night_NightCrew = function(m, L)
	local at = L(-59.5, QUAY_Y, 86) * CFrame.Angles(0, -math.pi / 2, 0)
	part(m, { Name = "Hut", Size = Vector3.new(7, 6, 6), CFrame = at * CFrame.new(0, 3, 0), Color = Color3.fromRGB(90, 110, 150), Material = Enum.Material.WoodPlanks })
	part(m, { Name = "Roof", Size = Vector3.new(8, 0.8, 7), CFrame = at * CFrame.new(0, 6.4, 0) * CFrame.Angles(0, 0, math.rad(6)), Color = Color3.fromRGB(50, 60, 90), Material = Enum.Material.Slate })
	local win = glow(part(m, { Name = "Window", Size = Vector3.new(2.4, 1.8, 0.2), CFrame = at * CFrame.new(-1.5, 3.6, -3.05), Color = LAMP, Material = Enum.Material.Glass, CanCollide = false }))
	nightLight(win, LAMP, 12, 1)
	part(m, { Name = "Door", Size = Vector3.new(1.8, 3.8, 0.2), CFrame = at * CFrame.new(1.8, 1.9, -3.05), Color = WOOD_D, CanCollide = false })
	Kit.Lantern(m, at * CFrame.new(1.8, 5, -3.6), 0.8)
	for _, l in m:GetDescendants() do
		if l:IsA("PointLight") and not CollectionService:HasTag(l, "NightLight") then
			l.Enabled = false
			l:SetAttribute("NightBrightness", l.Brightness)
			CollectionService:AddTag(l, "NightLight")
		end
	end
	for i = 0, 2 do
		part(m, { Name = "Crate", Size = Vector3.new(1.6, 1.6, 1.6), CFrame = at * CFrame.new(-4.4, 0.8 + (if i == 2 then 1.6 else 0), -1 + (i % 2) * 1.8), Color = WOOD, Material = Enum.Material.WoodPlanks })
	end
end

-- Firefly Garden: bushes with firefly particles
builders.Night_Fireflies = function(m, L)
	local rng = Random.new(11)
	for i = 1, 4 do
		local at = L(-87 + (i % 2) * 2.5, QUAY_Y, 90 + i * 2.2)
		local r = rng:NextNumber(2.4, 3.4)
		local bush = part(m, { Name = "Bush", Shape = "Ball", Size = Vector3.new(r, r * 0.8, r), CFrame = at * CFrame.new(0, r * 0.35, 0), Color = Color3.fromRGB(50, 120, 70), Material = Enum.Material.Grass, CanCollide = false })
		local fx = Instance.new("ParticleEmitter")
		fx.Name = "Fireflies"
		fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		fx.Color = ColorSequence.new(Color3.fromRGB(210, 255, 110))
		fx.LightEmission = 1
		fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
		fx.Lifetime = NumberRange.new(2.5, 4)
		fx.Rate = 4
		fx.Speed = NumberRange.new(0.5, 1.4)
		fx.SpreadAngle = Vector2.new(180, 180)
		fx.Enabled = false
		fx.Parent = bush
		CollectionService:AddTag(fx, "NightLight")
		if i % 2 == 0 then nightLight(bush, Color3.fromRGB(200, 255, 120), 9, 0.8) end
	end
	lampPost(m, L(-83, QUAY_Y, 102), 6, Color3.fromRGB(200, 255, 140))
end

-- Starlight Nets: a net drying frame hung with glowing floats
builders.Night_StarNet = function(m, L)
	local at = L(-57.5, QUAY_Y, 95) * CFrame.Angles(0, math.pi / 2, 0)
	for _, sx in { -3.5, 3.5 } do
		part(m, { Name = "Pole", Size = Vector3.new(0.5, 7, 0.5), CFrame = at * CFrame.new(sx, 3.5, 0), Color = WOOD_D, Material = Enum.Material.Wood })
	end
	part(m, { Name = "Bar", Size = Vector3.new(7.6, 0.4, 0.4), CFrame = at * CFrame.new(0, 6.9, 0), Color = WOOD_D, CanCollide = false })
	part(m, { Name = "Net", Size = Vector3.new(6.8, 5.5, 0.1), CFrame = at * CFrame.new(0, 4, 0), Color = Color3.fromRGB(200, 210, 230), Material = Enum.Material.Fabric, Transparency = 0.55, CanCollide = false, CastShadow = false })
	for i = 1, 7 do
		local f = glow(part(m, { Name = "Float", Shape = "Ball", Size = Vector3.new(0.6, 0.6, 0.6), CFrame = at * CFrame.new(-3 + i * 0.75, 2 + (i % 3) * 1.6, -0.15), Color = Color3.fromRGB(170, 220, 255), Material = Enum.Material.SmoothPlastic, CanCollide = false }))
		if i == 4 then nightLight(f, Color3.fromRGB(170, 220, 255), 12, 1) end
	end
end

-- Beacon Lens: a brass ring lens round the lamp (the beam and hot spot get bigger)
builders.Night_BeaconLens = function(m, L)
	local base = L(LH_X, QUAY_Y, LH_S)
	for i = 0, 11 do
		local rot = base * CFrame.Angles(0, i * math.pi / 6, 0)
		glow(part(m, { Name = "Prism", Size = Vector3.new(1.3, 3.6, 0.3), CFrame = rot * CFrame.new(0, 25.5, -2.6), Color = Color3.fromRGB(180, 230, 255), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false, CastShadow = false }))
	end
	part(m, { Name = "LensRingTop", Shape = "Cylinder", Size = Vector3.new(0.4, 6, 6), CFrame = base * CFrame.new(0, 27.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(205, 160, 70), Material = Enum.Material.Metal, CanCollide = false })
	m:SetAttribute("BeaconLens", true)
end

NightBuild.Builders = builders
return NightBuild
