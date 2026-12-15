--!strict
-- BobberModels: the bobber looks players can pick in the Style menu.
-- Build returns one anchored root ball (0.9 studs, centre = water line) with every
-- decoration welded to it, so moving the root moves the whole bobber.

local BobberModels = {}

local M = Enum.Material
local rgb = Color3.fromRGB

local function part(root: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or M.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = root.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	p.Parent = root
	return p
end

local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinder axis pointing up

local builders: { [string]: (root: BasePart, main: Color3, top: Color3) -> () } = {}

builders.Classic = function(root, main, top)
	root.Color = main
	part(root, "Top", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 0.35, 0), top, nil, BALL)
	part(root, "Stick", Vector3.new(0.5, 0.08, 0.08), CFrame.new(0, 0.7, 0) * UP, top, nil, CYL)
end

builders.Duck = function(root)
	root.Color = rgb(255, 215, 40)
	root.Transparency = 0
	local yellow = rgb(255, 215, 40)
	part(root, "Tail", Vector3.new(0.35, 0.35, 0.35), CFrame.new(0, 0.18, 0.42), yellow, nil, BALL)
	part(root, "Head", Vector3.new(0.58, 0.58, 0.58), CFrame.new(0, 0.5, -0.28), yellow, nil, BALL)
	part(root, "Beak", Vector3.new(0.3, 0.1, 0.26), CFrame.new(0, 0.46, -0.6), rgb(255, 130, 30))
	for _, x in { -0.17, 0.17 } do
		part(root, "Eye", Vector3.new(0.11, 0.11, 0.11), CFrame.new(x, 0.6, -0.52), rgb(20, 20, 25), nil, BALL)
	end
	for _, x in { -0.42, 0.42 } do
		part(root, "Wing", Vector3.new(0.12, 0.3, 0.5), CFrame.new(x, 0.12, 0.05), rgb(245, 195, 30), nil, BALL)
	end
end

builders.Star = function(root)
	root.Color = rgb(255, 225, 60)
	root.Material = M.Neon
	root.Size = Vector3.new(0.6, 0.6, 0.6)
	for i = 0, 4 do
		local a = math.rad(i * 72)
		part(root, "Point", Vector3.new(0.22, 0.55, 0.22), CFrame.new(0, 0.35, 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, 0.42, 0) * CFrame.Angles(0, math.rad(45), 0), rgb(255, 210, 40), M.Neon)
	end
	part(root, "Core", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 0.35, 0), rgb(255, 245, 150), M.Neon, BALL)
	local l = Instance.new("PointLight")
	l.Color = rgb(255, 220, 90)
	l.Range = 6
	l.Brightness = 1.2
	l.Parent = root
end

builders.Donut = function(root)
	root.Transparency = 1
	local n = 10
	for i = 1, n do
		local a = i / n * math.pi * 2
		local off = CFrame.new(math.cos(a) * 0.45, 0, math.sin(a) * 0.45)
		part(root, "Dough", Vector3.new(0.42, 0.42, 0.42), off, rgb(215, 160, 95), nil, BALL)
		part(root, "Icing", Vector3.new(0.38, 0.2, 0.38), off * CFrame.new(0, 0.14, 0), rgb(255, 120, 180), nil, BALL)
	end
	local sprinkle = { rgb(255, 255, 255), rgb(90, 200, 255), rgb(255, 230, 60), rgb(120, 230, 120) }
	for i = 1, 8 do
		local a = i * 0.83
		part(root, "Sprinkle", Vector3.new(0.14, 0.05, 0.05), CFrame.new(math.cos(a) * 0.45, 0.27, math.sin(a) * 0.45) * CFrame.Angles(0, a * 2, 0), sprinkle[i % 4 + 1])
	end
end

builders.Skull = function(root)
	local bone = rgb(240, 235, 215)
	root.Color = bone
	part(root, "Cranium", Vector3.new(0.85, 0.75, 0.85), CFrame.new(0, 0.38, 0), bone, nil, BALL)
	part(root, "Jaw", Vector3.new(0.5, 0.2, 0.35), CFrame.new(0, 0.02, -0.28), bone)
	for _, x in { -0.18, 0.18 } do
		part(root, "EyeHole", Vector3.new(0.24, 0.24, 0.12), CFrame.new(x, 0.4, -0.38), rgb(20, 15, 20), nil, BALL)
		part(root, "Glow", Vector3.new(0.08, 0.08, 0.08), CFrame.new(x, 0.4, -0.44), rgb(120, 255, 120), M.Neon, BALL)
	end
	part(root, "Nose", Vector3.new(0.1, 0.12, 0.06), CFrame.new(0, 0.22, -0.42), rgb(30, 25, 30))
	for i = -1, 1 do
		part(root, "Tooth", Vector3.new(0.08, 0.1, 0.06), CFrame.new(i * 0.1, 0.07, -0.44), rgb(255, 255, 250))
	end
end

builders.Orb = function(root)
	root.Color = rgb(150, 90, 255)
	root.Material = M.Neon
	part(root, "Shell", Vector3.new(1.15, 1.15, 1.15), CFrame.new(0, 0.12, 0), rgb(200, 170, 255), M.Glass, BALL).Transparency = 0.55
	for i = 1, 3 do
		part(root, "Ring", Vector3.new(0.06, 1.35, 1.35), CFrame.new(0, 0.12, 0) * CFrame.Angles(0, math.rad(i * 60), math.rad(20)), rgb(230, 200, 255), M.Neon, CYL).Transparency = 0.3
	end
	local l = Instance.new("PointLight")
	l.Color = rgb(170, 110, 255)
	l.Range = 9
	l.Brightness = 2
	l.Parent = root
	local sp = Instance.new("ParticleEmitter")
	sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sp.Color = ColorSequence.new(rgb(210, 170, 255))
	sp.Size = NumberSequence.new(0.25, 0)
	sp.Rate = 8
	sp.Lifetime = NumberRange.new(0.5, 0.9)
	sp.Speed = NumberRange.new(0.5, 1.2)
	sp.LightEmission = 1
	sp.Parent = root
end

builders.Crown = function(root)
	local gold = rgb(255, 200, 50)
	root.Color = rgb(170, 30, 50)
	root.Material = M.Fabric
	part(root, "Band", Vector3.new(0.4, 0.95, 0.95), CFrame.new(0, 0.3, 0) * UP, gold, M.Foil, CYL)
	for i = 0, 4 do
		local a = math.rad(i * 72)
		local off = CFrame.new(math.cos(a) * 0.4, 0.62, math.sin(a) * 0.4)
		part(root, "Spike", Vector3.new(0.16, 0.35, 0.16), off * CFrame.Angles(0, -a, 0), gold, M.Foil)
		part(root, "Pearl", Vector3.new(0.14, 0.14, 0.14), off * CFrame.new(0, 0.22, 0), rgb(255, 255, 245), nil, BALL)
	end
	part(root, "Gem", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0.32, -0.48), rgb(255, 40, 80), M.Neon, BALL)
	part(root, "Gem", Vector3.new(0.16, 0.16, 0.16), CFrame.new(0, 0.32, 0.48), rgb(60, 140, 255), M.Neon, BALL)
	local sp = Instance.new("Sparkles")
	sp.SparkleColor = gold
	sp.Parent = root
end

-- `main`/`top` are the rod's bobber colours (used by Classic).
function BobberModels.Build(bobberId: string?, main: Color3, top: Color3): BasePart
	local root = Instance.new("Part")
	root.Name = "Bobber"
	root.Shape = BALL
	root.Size = Vector3.new(0.9, 0.9, 0.9)
	root.Material = M.SmoothPlastic
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	local fn = builders[bobberId or "Classic"] or builders.Classic
	fn(root, main, top)
	return root
end

return BobberModels

