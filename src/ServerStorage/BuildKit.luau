--!strict
-- BuildKit: tiny helpers for building chunky cartoon props from Parts.
-- Used by the edit-time WorldBuilder and by the runtime TycoonBuilder.

local BuildKit = {}

BuildKit.Colors = {
	Wood = Color3.fromRGB(150, 98, 58),
	WoodLight = Color3.fromRGB(190, 135, 82),
	WoodDark = Color3.fromRGB(105, 68, 42),
	RoofBlue = Color3.fromRGB(45, 85, 175),
	Sand = Color3.fromRGB(240, 214, 160),
	SandWet = Color3.fromRGB(215, 185, 130),
	Grass = Color3.fromRGB(110, 200, 75),
	GrassDark = Color3.fromRGB(80, 165, 60),
	Rock = Color3.fromRGB(150, 156, 168),
	RockDark = Color3.fromRGB(118, 124, 138),
	Dirt = Color3.fromRGB(140, 92, 56),
	Leaf = Color3.fromRGB(70, 185, 60),
	Pine = Color3.fromRGB(45, 130, 70),
	Trunk = Color3.fromRGB(150, 105, 60),
	Lantern = Color3.fromRGB(255, 205, 110),
	White = Color3.fromRGB(245, 245, 245),
	Red = Color3.fromRGB(230, 60, 55),
	Stone = Color3.fromRGB(165, 165, 172),
}

export type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Shape: string?, -- "Block" | "Ball" | "Cylinder" | "Wedge" | "CornerWedge"
	Transparency: number?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Reflectance: number?,
}

-- Creates an anchored part. Cylinders run along their X axis (Roblox default).
function BuildKit.Part(parent: Instance, props: PartProps): BasePart
	local p: BasePart
	if props.Shape == "Wedge" then
		p = Instance.new("WedgePart")
	elseif props.Shape == "CornerWedge" then
		p = Instance.new("CornerWedgePart")
	else
		local part = Instance.new("Part")
		if props.Shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		elseif props.Shape == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		end
		p = part
	end
	p.Name = props.Name or "Part"
	p.Anchored = true
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color or BuildKit.Colors.Wood
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.Reflectance = props.Reflectance or 0
	if props.CanCollide ~= nil then
		p.CanCollide = props.CanCollide
	end
	if props.CastShadow ~= nil then
		p.CastShadow = props.CastShadow
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Vertical cylinder standing on `base` (bottom centre).
function BuildKit.Column(parent: Instance, base: CFrame, height: number, diameter: number, color: Color3, material: Enum.Material?, name: string?): BasePart
	return BuildKit.Part(parent, {
		Name = name or "Column",
		Size = Vector3.new(height, diameter, diameter),
		CFrame = base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
		Shape = "Cylinder",
	})
end

-- A thin stick between two points.
function BuildKit.Beam(parent: Instance, a: Vector3, b: Vector3, thickness: number, color: Color3, material: Enum.Material?, name: string?): BasePart
	local len = (b - a).Magnitude
	return BuildKit.Part(parent, {
		Name = name or "Beam",
		Size = Vector3.new(thickness, thickness, len),
		CFrame = CFrame.lookAt((a + b) / 2, b),
		Color = color,
		Material = material,
	})
end

-- Lantern: dark frame + glowing neon core + warm light.
function BuildKit.Lantern(parent: Instance, at: CFrame, size: number?): Model
	local s = size or 1
	local m = Instance.new("Model")
	m.Name = "Lantern"
	BuildKit.Part(m, { Name = "Cap", Size = Vector3.new(1.3, 0.3, 1.3) * s, CFrame = at * CFrame.new(0, 0.95 * s, 0), Color = BuildKit.Colors.WoodDark })
	local glow = BuildKit.Part(m, { Name = "Glow", Size = Vector3.new(0.9, 1.4, 0.9) * s, CFrame = at * CFrame.new(0, 0.1 * s, 0), Color = BuildKit.Colors.Lantern, Material = Enum.Material.Neon, CastShadow = false })
	BuildKit.Part(m, { Name = "Base", Size = Vector3.new(1.2, 0.3, 1.2) * s, CFrame = at * CFrame.new(0, -0.75 * s, 0), Color = BuildKit.Colors.WoodDark })
	local light = Instance.new("PointLight")
	light.Color = BuildKit.Colors.Lantern
	light.Range = 14 * s
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = glow
	m.Parent = parent
	return m
end

-- Cartoon palm tree. `lean` tilts the trunk.
function BuildKit.Palm(parent: Instance, base: CFrame, height: number, lean: number?): Model
	local m = Instance.new("Model")
	m.Name = "Palm"
	local segs = 6
	local tilt = lean or 0.25
	local pos = base.Position
	local dir = (base.LookVector * math.sin(tilt) + Vector3.yAxis * math.cos(tilt)).Unit
	local segLen = height / segs
	local last = pos
	for i = 1, segs do
		local bend = dir + base.LookVector * (i / segs) * 0.25
		local nextPos = last + bend.Unit * segLen
		local d = 2.2 - i * 0.18
		BuildKit.Part(m, {
			Name = "Trunk",
			Size = Vector3.new(d, d, segLen + 0.4),
			CFrame = CFrame.lookAt((last + nextPos) / 2, nextPos),
			Color = i % 2 == 0 and BuildKit.Colors.Trunk or Color3.fromRGB(170, 122, 72),
			Material = Enum.Material.SmoothPlastic,
		})
		last = nextPos
	end
	local top = last
	BuildKit.Part(m, { Name = "Coconuts", Size = Vector3.new(1.8, 1.8, 1.8), CFrame = CFrame.new(top - Vector3.new(0, 0.6, 0)), Color = Color3.fromRGB(110, 75, 40), Shape = "Ball" })
	for i = 1, 7 do
		local a = (i / 7) * math.pi * 2
		local leafLen = height * 0.42
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local mid = top + out * leafLen * 0.45 + Vector3.new(0, 0.3, 0)
		local leafCF = CFrame.lookAt(mid, mid + out) * CFrame.Angles(math.rad(-18), 0, 0)
		BuildKit.Part(m, { Name = "Leaf", Size = Vector3.new(leafLen * 0.32, 0.35, leafLen), CFrame = leafCF, Color = i % 2 == 0 and BuildKit.Colors.Leaf or Color3.fromRGB(95, 205, 70), CanCollide = false })
		BuildKit.Part(m, { Name = "LeafTip", Size = Vector3.new(leafLen * 0.22, 0.3, leafLen * 0.45), CFrame = leafCF * CFrame.new(0, -0.6, -leafLen * 0.62) * CFrame.Angles(math.rad(-25), 0, 0), Color = BuildKit.Colors.Leaf, CanCollide = false })
	end
	m.Parent = parent
	return m
end

-- Cartoon pine: trunk + three stacked tiers.
function BuildKit.Pine(parent: Instance, base: CFrame, height: number, color: Color3?): Model
	local m = Instance.new("Model")
	m.Name = "Pine"
	local c = color or BuildKit.Colors.Pine
	BuildKit.Column(m, base, height * 0.3, height * 0.12, BuildKit.Colors.Trunk, nil, "Trunk")
	local y = height * 0.22
	for i = 1, 3 do
		local w = height * (0.62 - i * 0.14)
		local h = height * 0.3
		for r = 0, 1 do
			BuildKit.Part(m, {
				Name = "Tier",
				Size = Vector3.new(w, h, w),
				CFrame = base * CFrame.new(0, y + h / 2, 0) * CFrame.Angles(0, math.rad(45 * r), 0),
				Color = c:Lerp(Color3.new(0, 0, 0), r * 0.08),
				Shape = nil,
			})
		end
		y += h * 0.72
	end
	-- taper the tiers into pyramids with corner wedges on top
	local tip = height * 0.2
	BuildKit.Part(m, { Name = "Tip", Size = Vector3.new(tip, tip, tip), CFrame = base * CFrame.new(0, y + tip * 0.3, 0) * CFrame.Angles(0, math.rad(45), 0), Color = c })
	m.Parent = parent
	return m
end

-- Lumpy grey rock built from a few rotated blocks.
function BuildKit.Rock(parent: Instance, at: CFrame, size: number, rng: Random, color: Color3?): Model
	local m = Instance.new("Model")
	m.Name = "Rock"
	local c = color or BuildKit.Colors.Rock
	for i = 1, 3 do
		local s = size * (1 - (i - 1) * 0.22)
		local off = Vector3.new(rng:NextNumber(-0.25, 0.25) * size, (i - 1) * size * 0.25, rng:NextNumber(-0.25, 0.25) * size)
		BuildKit.Part(m, {
			Name = "Chunk",
			Size = Vector3.new(s, s * 0.75, s * 0.9),
			CFrame = at * CFrame.new(off) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3)),
			Color = c:Lerp(BuildKit.Colors.RockDark, rng:NextNumber(0, 0.5)),
			Material = Enum.Material.Slate,
		})
	end
	m.Parent = parent
	return m
end

-- Wooden sign board with a SurfaceGui on its front (-Z face of `at`).
function BuildKit.Sign(parent: Instance, at: CFrame, width: number, height: number, text: string, textColor: Color3?, postHeight: number?): (Model, TextLabel)
	local m = Instance.new("Model")
	m.Name = "Sign"
	local ph = postHeight or 0
	if ph > 0 then
		for _, side in { -1, 1 } do
			BuildKit.Part(m, { Name = "Post", Size = Vector3.new(0.6, ph + height * 0.5, 0.6), CFrame = at * CFrame.new(side * (width / 2 - 0.6), -(height / 2) - ph / 2 + height * 0.25, 0.25), Color = BuildKit.Colors.WoodDark })
		end
	end
	local board = BuildKit.Part(m, { Name = "Board", Size = Vector3.new(width, height, 0.5), CFrame = at, Color = BuildKit.Colors.Wood, Material = Enum.Material.WoodPlanks })
	BuildKit.Part(m, { Name = "Frame", Size = Vector3.new(width + 0.5, height + 0.5, 0.35), CFrame = at * CFrame.new(0, 0, 0.12), Color = BuildKit.Colors.WoodDark })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 250
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.RichText = true
	label.Text = text
	label.TextColor3 = textColor or Color3.fromRGB(255, 248, 230)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(60, 35, 20)
	stroke.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.08, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = label
	label.Parent = gui
	m.PrimaryPart = board
	m.Parent = parent
	return m, label
end

-- Gable roof over a rectangle: two sloped slabs meeting at a ridge along X.
function BuildKit.GableRoof(parent: Instance, center: CFrame, width: number, depth: number, rise: number, color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Roof"
	local half = depth / 2
	local slope = math.sqrt(half * half + rise * rise)
	local angle = math.atan2(rise, half)
	for _, side in { -1, 1 } do
		BuildKit.Part(m, {
			Name = "RoofSlab",
			Size = Vector3.new(width, 0.8, slope + 1.2),
			CFrame = center * CFrame.new(0, rise / 2, side * half / 2) * CFrame.Angles(side * angle, 0, 0),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
		})
	end
	BuildKit.Part(m, { Name = "Ridge", Size = Vector3.new(width + 0.4, 0.9, 0.9), CFrame = center * CFrame.new(0, rise + 0.2, 0), Color = color:Lerp(Color3.new(0, 0, 0), 0.25) })
	-- gable triangles
	for _, side in { -1, 1 } do
		for _, s2 in { -1, 1 } do
			BuildKit.Part(m, {
				Name = "Gable",
				Shape = "Wedge",
				Size = Vector3.new(0.6, rise, half),
				CFrame = center * CFrame.new(side * (width / 2 - 0.5), rise / 2, s2 * half / 2) * CFrame.Angles(0, s2 == 1 and 0 or math.pi, 0),
				Color = BuildKit.Colors.WoodLight,
				Material = Enum.Material.WoodPlanks,
			})
		end
	end
	m.Parent = parent
	return m
end

-- Pyramid roof (4 sloped wedges) on a square top.
function BuildKit.PyramidRoof(parent: Instance, center: CFrame, width: number, rise: number, color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Roof"
	local half = width / 2
	for i = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(90 * i), 0)
		BuildKit.Part(m, {
			Name = "RoofCorner",
			Shape = "CornerWedge",
			Size = Vector3.new(half, rise, half),
			-- a CornerWedge peaks at its local (+X, -Z) corner; turn it so the peak meets in the middle
			CFrame = center * rot * CFrame.new(half / 2, rise / 2, -half / 2) * CFrame.Angles(0, math.pi, 0),
			Color = color,
		})
	end
	m.Parent = parent
	return m
end

return BuildKit

