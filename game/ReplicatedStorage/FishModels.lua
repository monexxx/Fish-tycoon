--!strict
-- FishModels: builds detailed fish models from GameConfig colours/shapes:
-- shaded body (dark back, light belly), species patterns (stripes, spots, side line, koi patches),
-- see-through fins with a forked tail, shiny eyes, mouth, gills, whiskers, teeth and glowing dots.
-- Used for aquariums and the Sell Stand (server), catch cards and the Fish Index (client viewports).
-- Models face -Z (their LookVector), tail at +Z. PrimaryPart = "Body" at the model centre.

local FishModels = {}

local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(20, 20, 25)
local CREAM = Color3.fromRGB(255, 250, 235)
local FIN_SEE_THROUGH = 0.18

type Builder = { model: Model, root: CFrame }
type Look = { [string]: any }

-- Per-species details (by name). Anything not listed just gets the shaded body and fins.
local LOOKS: { [string]: Look } = {
	-- night fish (GameConfig.NightFish, Glow = true)
	["Glowfin Minnow"] = { shiny = true, glowDots = true, line = true },
	["Lantern Perch"] = { bars = 5, glowDots = true },
	["Moonscale Carp"] = { shiny = true, whiskers = true, glowDots = true },
	["Starry Eel"] = { glowDots = true },
	["Firefly Pike"] = { teeth = true, glowDots = true, line = true },
	["Aurora Koi"] = { patches = 5, whiskers = true, fancyTail = true, glowDots = true, shiny = true },
	-- rebirth waters
	["Glimmer Minnow"] = { shiny = true, glowDots = true },
	["Fairy Guppy"] = { fancyTail = true, shiny = true },
	["Moonscale Perch"] = { bars = 5, shiny = true },
	["Wisp Eel"] = { glowDots = true },
	["Runic Koi"] = { patches = 5, whiskers = true, fancyTail = true, glowDots = true },
	["Unicorn Ray"] = { shiny = true },
	["Prism Gar"] = { shiny = true, teeth = true, glowDots = true },
	["Lagoon Serpent"] = { glowDots = true, teeth = true },
	["Ember Tetra"] = { glowDots = true, line = true },
	["Ash Carp"] = { whiskers = true, spots = 14 },
	["Magma Puffer"] = { spiky = true, glowDots = true },
	["Obsidian Gar"] = { teeth = true, shiny = true, plates = true },
	["Lava Eel"] = { glowDots = true, teeth = true },
	["Phoenix Fish"] = { fancyTail = true, tallDorsal = true, glowDots = true, shiny = true },
	["Magma Leviathan"] = { teeth = true, glowDots = true },
	["Cloud Minnow"] = { shiny = true },
	["Breeze Trout"] = { spots = 10, line = true },
	["Feather Fin"] = { fancyTail = true, tallDorsal = true },
	["Storm Ray"] = { spots = 10 },
	["Thunder Pike"] = { bars = 8, teeth = true, glowDots = true },
	["Rainbow Marlin"] = { tallDorsal = true, finlets = true, shiny = true },
	["Sky Whale"] = { spots = 20 },
	["Aurora Dragonfish"] = { glowDots = true, teeth = true, whiskers = true },
	["Star Guppy"] = { fancyTail = true, glowDots = true, shiny = true },
	["Nebula Tetra"] = { line = true, glowDots = true },
	["Comet Eel"] = { glowDots = true },
	["Meteor Puffer"] = { spiky = true, spots = 10 },
	["Galaxy Angler"] = { glowDots = true, teeth = true },
	["Black Hole Shark"] = { teeth = true, glowDots = true },
	["Void Narwhal"] = { glowDots = true },
	["Celestial Leviathan"] = { glowDots = true, whiskers = true, teeth = true },
	Bluegill = { deep = true, bars = 6, gillSpot = true },
	Goldfish = { deep = true, fancyTail = true },
	Pumpkinseed = { deep = true, spots = 12, gillSpot = true },
	["Common Carp"] = { whiskers = true, shiny = true },
	Koi = { patches = 5, whiskers = true, fancyTail = true },
	["Largemouth Bass"] = { line = true, lineDark = true, bigMouth = true },
	["Golden Tench"] = { shiny = true },
	["Albino Catfish"] = { whiskers = true, long = true },
	["Brown Trout"] = { spots = 18 },
	Chub = { shiny = true },
	["Rainbow Trout"] = { line = true, spots = 14 },
	Grayling = { tallDorsal = true, spots = 8 },
	Zander = { bars = 7, teeth = true },
	["Northern Pike"] = { spots = 18, teeth = true },
	["Atlantic Salmon"] = { spots = 10, shiny = true },
	["Golden Trout"] = { line = true, spots = 10 },
	["Yellow Perch"] = { bars = 6 },
	Crappie = { deep = true, spots = 16 },
	Walleye = { bars = 5, teeth = true, bigEyes = true },
	["Smallmouth Bass"] = { bars = 8, bigMouth = true },
	["Lake Sturgeon"] = { whiskers = true, plates = true },
	Muskellunge = { bars = 9, teeth = true },
	["Alligator Gar"] = { spots = 14, teeth = true },
	Paddlefish = { plates = true },
	Clownfish = { bars = 3, barColor = WHITE, barWide = true },
	["Blue Tang"] = { deep = true, line = true, lineDark = true },
	Parrotfish = { shiny = true, patches = 3 },
	Lionfish = { bars = 9, spiky = true },
	Pufferfish = { spots = 16 },
	["Moorish Idol"] = { deep = true, bars = 3, barColor = BLACK, barWide = true, tallDorsal = true },
	["Mandarin Fish"] = { spots = 22, line = true },
	["Napoleon Wrasse"] = { hump = true, patches = 4 },
	Piranha = { deep = true, teeth = true, spots = 10 },
	Oscar = { deep = true, patches = 4 },
	["Peacock Bass"] = { bars = 3, eyeSpot = true },
	Arowana = { shiny = true, whiskers = true },
	["Electric Eel"] = { glowDots = true },
	["Redtail Catfish"] = { whiskers = true },
	Arapaima = { shiny = true, patches = 3 },
	Tambaqui = { deep = true },
	Mackerel = { waves = true, shiny = true },
	Sardine = { line = true, shiny = true },
	["Mahi-Mahi"] = { tallDorsal = true, hump = true, spots = 10 },
	Barracuda = { teeth = true, bars = 8 },
	["Yellowfin Tuna"] = { line = true, finlets = true, shiny = true },
	Swordfish = { shiny = true },
	["Blue Marlin"] = { tallDorsal = true, bars = 6, shiny = true },
	["Great White Shark"] = { teeth = true },
	["Arctic Char"] = { spots = 14 },
	Cod = { whiskers = true, spots = 18, line = true },
	Halibut = { spots = 12 },
	["Atlantic Wolffish"] = { bars = 8, teeth = true },
	["Beluga Sturgeon"] = { whiskers = true, plates = true },
	["Greenland Shark"] = {},
	Narwhal = { spots = 14 },
	Hatchetfish = { deep = true, glowDots = true, shiny = true, bigEyes = true },
	Viperfish = { teeth = true, glowDots = true },
	Anglerfish = { teeth = true },
	Fangtooth = { teeth = true, bigMouth = true },
	["Gulper Eel"] = { glowDots = true },
	Oarfish = { tallDorsal = true },
	Coelacanth = { spots = 16, spotColor = WHITE },
}

local function hash(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	return h
end

local function newPart(b: Builder, name: string, size: Vector3, offset: CFrame, color: Color3, shape: string?, material: Enum.Material?): BasePart
	local p: BasePart
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
	end
	p.Name = name
	p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	p.CFrame = b.root * offset
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape == "Ball" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif shape == "Cylinder" then
		(p :: Part).Shape = Enum.PartType.Cylinder
	end
	p.Parent = b.model
	return p
end

local function fin(b: Builder, name: string, size: Vector3, offset: CFrame, color: Color3): BasePart
	local p = newPart(b, name, size, offset, color, "Wedge")
	p.Transparency = FIN_SEE_THROUGH
	return p
end

-- Wedge orientations (a WedgePart is tall at +Z and slopes down towards -Z)
local DORSAL = CFrame.Angles(0, math.pi, 0) -- tall at the front, sloping back
local HANGING = CFrame.Angles(0, 0, math.pi) * CFrame.Angles(0, math.pi, 0) -- same but hanging down

-- how much of the body's width/height is left at this point along its length
local function profile(z: number, len: number): number
	return math.sqrt(math.max(0, 1 - (2 * z / len) ^ 2))
end

-- x of the body surface at (y, z) for an ellipsoid W x H x len
local function surfaceX(W: number, H: number, len: number, y: number, z: number): number
	return W / 2 * math.sqrt(math.max(0, 1 - (2 * y / H) ^ 2 - (2 * z / len) ^ 2))
end

-- Shiny cartoon eyes: white, big pupil, little light dot.
local function eyes(b: Builder, x: number, y: number, z: number, r: number, white: boolean?)
	for _, side in { -1, 1 } do
		if white ~= false then
			newPart(b, "Eye", Vector3.new(r, r, r), CFrame.new(side * x, y, z), WHITE, "Ball")
		end
		local pr = if white == false then r * 0.8 else r * 0.64
		newPart(b, "Pupil", Vector3.new(pr, pr, pr), CFrame.new(side * (x + r * 0.26), y, z - r * 0.06), BLACK, "Ball")
		newPart(b, "Shine", Vector3.new(r * 0.24, r * 0.24, r * 0.24), CFrame.new(side * (x + r * 0.44), y + r * 0.16, z - r * 0.16), WHITE, "Ball", Enum.Material.Neon)
	end
end

-- Forked tail made of two lobes.
local function forkTail(b: Builder, z: number, height: number, length: number, thick: number, color: Color3, spread: number?)
	local a = math.rad(spread or 16)
	fin(b, "TailTop", Vector3.new(thick, height * 0.5, length), CFrame.new(0, 0, z) * CFrame.Angles(-a, 0, 0) * CFrame.new(0, height * 0.25, length * 0.5), color)
	fin(b, "TailBottom", Vector3.new(thick, height * 0.5, length), CFrame.new(0, 0, z) * CFrame.Angles(a, 0, 0) * CFrame.new(0, -height * 0.25, length * 0.5) * CFrame.Angles(0, 0, math.pi), color)
end

local function whiskers(b: Builder, x: number, y: number, z: number, len: number, thick: number, color: Color3)
	for _, side in { -1, 1 } do
		for i = 0, 1 do
			local dir = Vector3.new(side * 0.55, -0.45 - i * 0.35, 0.7).Unit
			local start = Vector3.new(side * x, y - i * thick * 2, z)
			newPart(b, "Whisker", Vector3.new(len * (1 - i * 0.3), thick, thick), CFrame.lookAt(start + dir * len * 0.5, start + dir * len) * CFrame.Angles(0, math.pi / 2, 0), color, "Cylinder")
		end
	end
end

local function teeth(b: Builder, W: number, H: number, mouthY: number, mouthZ: number)
	local t = Vector3.new(W * 0.05, H * 0.09, W * 0.05)
	for i = -2, 2 do
		local x = i * W * 0.07
		newPart(b, "Tooth", t, CFrame.new(x, mouthY + H * 0.04, mouthZ) * CFrame.Angles(0, 0, math.pi), WHITE, "Wedge")
		if i ~= 0 then
			newPart(b, "Tooth", t, CFrame.new(x, mouthY - H * 0.04, mouthZ), WHITE, "Wedge")
		end
	end
end

-- Spots / glow dots stuck on the side of an ellipsoid body.
local function sideDots(b: Builder, rng: Random, n: number, W: number, H: number, len: number, yMin: number, yMax: number, zMin: number, zMax: number, size: number, color: Color3, mat: Enum.Material?)
	for i = 1, n do
		local side = if i % 2 == 0 then 1 else -1
		local z = rng:NextNumber(zMin, zMax) * len
		local y = rng:NextNumber(yMin, yMax) * H
		local x = surfaceX(W, H, len, y, z)
		if x > W * 0.12 then
			local d = size * rng:NextNumber(0.75, 1.25)
			newPart(b, "Spot", Vector3.new(d * 0.4, d, d), CFrame.new(side * x, y, z), color, "Ball", mat)
		end
	end
end

---------------------------------------------------------------------
-- Regular fish (also Long, Bill and Angler)
---------------------------------------------------------------------
local function buildFish(b: Builder, def: any, L: number, shape: string, look: Look, rng: Random): BasePart
	local w, h = 0.33, 0.46
	if look.deep then
		w, h = 0.3, 0.62
	end
	if shape == "Long" or look.long then
		w, h = 0.22, 0.26
	elseif shape == "Bill" then
		w, h = 0.24, 0.3
	elseif shape == "Angler" then
		w, h = 0.6, 0.58
	end
	local len = L * 0.72
	local W, H = L * w, L * h
	local body: Color3 = def.Body
	local accent: Color3 = def.Accent
	local finColor = accent:Lerp(body, 0.2)

	local main = newPart(b, "Body", Vector3.new(W, H, len), CFrame.new(), body, "Ball")
	main.Reflectance = if look.shiny then 0.18 else 0.06
	-- darker back, lighter belly
	newPart(b, "Back", Vector3.new(W * 0.62, H * 0.42, len * 0.86), CFrame.new(0, H * 0.3, len * 0.02), body:Lerp(BLACK, 0.3), "Ball")
	newPart(b, "Belly", Vector3.new(W * 0.9, H * 0.52, len * 0.8), CFrame.new(0, -H * 0.24, -len * 0.04), body:Lerp(CREAM, 0.55), "Ball")
	-- tail stem
	newPart(b, "TailStem", Vector3.new(W * 0.45, H * 0.36, len * 0.36), CFrame.new(0, 0, len * 0.38), body, "Ball")
	if look.hump then
		newPart(b, "Hump", Vector3.new(W * 0.8, H * 0.5, len * 0.35), CFrame.new(0, H * 0.28, -len * 0.26), body, "Ball")
	end

	-- patterns
	if look.bars then
		local n = look.bars
		local color = look.barColor or body:Lerp(BLACK, 0.45)
		for i = 1, n do
			local z = -len * 0.26 + (i - 1) * (len * 0.6 / math.max(n - 1, 1))
			local pr = profile(z, len)
			newPart(b, "Bar", Vector3.new(W * pr * 1.05, H * pr * 0.96, len * (if look.barWide then 0.1 else 0.05)), CFrame.new(0, 0, z), color, "Ball")
		end
	end
	if look.line then
		newPart(b, "SideLine", Vector3.new(W * 1.03, H * 0.12, len * 0.84), CFrame.new(0, H * 0.02, len * 0.02), if look.lineDark then body:Lerp(BLACK, 0.6) else accent, "Ball")
	end
	if look.spots then
		sideDots(b, rng, look.spots, W, H, len, -0.08, 0.36, -0.3, 0.38, L * 0.05, look.spotColor or body:Lerp(BLACK, 0.55))
	end
	if look.patches then
		for i = 1, look.patches do
			local z = rng:NextNumber(-0.3, 0.3) * len
			local y = rng:NextNumber(0.0, 0.35) * H
			local side = if i % 2 == 0 then 1 else -1
			local x = surfaceX(W, H, len, y, z) * 0.7
			newPart(b, "Patch", Vector3.new(W * 0.45, H * 0.42, len * 0.26), CFrame.new(side * x, y, z), accent, "Ball")
		end
	end
	if look.waves then
		for i = 1, 9 do
			local z = -len * 0.25 + (i - 1) * len * 0.07
			local pr = profile(z, len)
			newPart(b, "Wave", Vector3.new(W * pr * 1.04, H * pr * 0.5, len * 0.025), CFrame.new(0, H * 0.22 * pr, z) * CFrame.Angles(math.rad(if i % 2 == 0 then 18 else -18), 0, 0), BLACK:Lerp(body, 0.35), "Ball")
		end
	end
	if look.glowDots then
		sideDots(b, rng, 16, W, H, len, -0.32, -0.18, -0.32, 0.36, L * 0.035, accent, Enum.Material.Neon)
	end
	if look.eyeSpot then
		for _, side in { -1, 1 } do
			newPart(b, "EyeSpot", Vector3.new(W * 0.12, H * 0.22, H * 0.22), CFrame.new(side * W * 0.18, 0, len * 0.47), Color3.fromRGB(255, 140, 40), "Ball")
			newPart(b, "EyeSpotDot", Vector3.new(W * 0.14, H * 0.12, H * 0.12), CFrame.new(side * W * 0.18, 0, len * 0.47), BLACK, "Ball")
		end
	end
	if look.plates then
		for i = 0, 5 do
			local z = -len * 0.28 + i * len * 0.12
			newPart(b, "Plate", Vector3.new(W * 0.14, H * 0.14, len * 0.07), CFrame.new(0, H * 0.48 * profile(z, len), z) * DORSAL, body:Lerp(CREAM, 0.45), "Wedge")
		end
	end

	-- gills
	local gz = -len * 0.18
	local gp = profile(gz, len)
	local gill = newPart(b, "Gill", Vector3.new(W * gp * 1.04, H * gp * 0.72, len * 0.022), CFrame.new(0, 0, gz), body:Lerp(BLACK, 0.45), "Ball")
	gill.Transparency = 0.3
	if look.gillSpot then
		for _, side in { -1, 1 } do
			newPart(b, "GillSpot", Vector3.new(W * 0.1, H * 0.14, len * 0.08), CFrame.new(side * surfaceX(W, H, len, H * 0.05, gz + len * 0.03), H * 0.05, gz + len * 0.03), BLACK, "Ball")
		end
	end

	-- fins (see-through)
	local tailH = H * (if look.fancyTail then 1.6 else 1.15)
	local tailLen = L * (if look.fancyTail then 0.32 else 0.24)
	forkTail(b, len * 0.5, tailH, tailLen, math.max(W * 0.06, 0.05), finColor, if look.fancyTail then 26 else 16)
	local dh = H * (if look.tallDorsal then 0.8 else 0.4)
	local dl = len * (if look.tallDorsal then 0.6 else 0.42)
	fin(b, "Dorsal", Vector3.new(math.max(W * 0.06, 0.05), dh, dl), CFrame.new(0, H * 0.4 + dh * 0.45, len * 0.02) * DORSAL, finColor)
	if look.spiky then
		for i = 0, 7 do
			local z = -len * 0.2 + i * len * 0.07
			newPart(b, "Spine", Vector3.new(L * 0.02, H * 1.1, L * 0.02), CFrame.new(0, H * 0.85, z) * CFrame.Angles(math.rad(-10 - i * 4), 0, 0), accent:Lerp(WHITE, 0.3))
		end
		for _, side in { -1, 1 } do
			for i = 0, 4 do
				newPart(b, "Spine", Vector3.new(L * 0.015, H * 0.8, L * 0.015), CFrame.new(side * W * 0.5, -H * 0.15, -len * 0.08) * CFrame.Angles(math.rad(40 + i * 12), 0, side * math.rad(50)), accent:Lerp(WHITE, 0.3))
			end
		end
	end
	fin(b, "Anal", Vector3.new(math.max(W * 0.05, 0.05), H * 0.3, len * 0.24), CFrame.new(0, -H * 0.42 - H * 0.12, len * 0.22) * HANGING, finColor)
	for _, side in { -1, 1 } do
		-- pectoral fins behind the gills, pelvic fins under the belly
		fin(b, "Pectoral", Vector3.new(L * 0.02 + 0.03, H * 0.3, len * 0.22), CFrame.new(side * W * 0.46, -H * 0.1, -len * 0.08) * CFrame.Angles(0, side * math.rad(25), side * math.rad(-35)) * DORSAL, finColor)
		fin(b, "Pelvic", Vector3.new(0.05, H * 0.22, len * 0.13), CFrame.new(side * W * 0.18, -H * 0.5, -len * 0.04) * CFrame.Angles(0, 0, side * math.rad(20)) * HANGING, finColor)
	end
	if look.finlets then
		for i = 0, 3 do
			local z = len * 0.26 + i * len * 0.055
			newPart(b, "Finlet", Vector3.new(0.05, H * 0.1, len * 0.04), CFrame.new(0, H * 0.18, z) * DORSAL, accent, "Wedge")
			newPart(b, "Finlet", Vector3.new(0.05, H * 0.1, len * 0.04), CFrame.new(0, -H * 0.18, z) * HANGING, accent, "Wedge")
		end
	end

	-- face
	local eyeZ = -len * 0.34
	local eyeY = H * 0.1
	local r = math.max(W, L * 0.2) * (if look.bigEyes then 0.46 else 0.34)
	eyes(b, surfaceX(W, H, len, eyeY, eyeZ) * 0.86, eyeY, eyeZ, r)
	local mouthY = -H * 0.06
	local mouthZ = -len * 0.48
	newPart(b, "Mouth", Vector3.new(W * (if look.bigMouth then 0.6 else 0.4), H * (if look.bigMouth then 0.18 else 0.09), len * 0.08), CFrame.new(0, mouthY, mouthZ), body:Lerp(BLACK, 0.7), "Ball")
	newPart(b, "Lip", Vector3.new(W * 0.46, H * 0.06, len * 0.07), CFrame.new(0, mouthY + H * 0.06, mouthZ + len * 0.01), body:Lerp(accent, 0.4), "Ball")
	if look.teeth then
		teeth(b, W, H, mouthY, mouthZ - len * 0.02)
	end
	if look.whiskers then
		whiskers(b, W * 0.18, mouthY, mouthZ + len * 0.03, L * 0.22, math.max(L * 0.016, 0.05), body:Lerp(BLACK, 0.3))
	end

	-- extras for the special shapes
	if shape == "Bill" then
		local bill = L * 0.36
		newPart(b, "Bill", Vector3.new(bill, L * 0.05, L * 0.05), CFrame.new(0, H * 0.02, mouthZ - bill * 0.45) * CFrame.Angles(0, math.pi / 2, 0), body:Lerp(BLACK, 0.35), "Cylinder")
		newPart(b, "BillTip", Vector3.new(bill * 0.4, L * 0.03, L * 0.03), CFrame.new(0, H * 0.02, mouthZ - bill * 1.05) * CFrame.Angles(0, math.pi / 2, 0), body:Lerp(BLACK, 0.5), "Cylinder")
	elseif shape == "Angler" then
		newPart(b, "Stalk", Vector3.new(L * 0.04, L * 0.45, L * 0.04), CFrame.new(0, H * 0.55, -len * 0.3) * CFrame.Angles(math.rad(-35), 0, 0), BLACK)
		local lure = newPart(b, "Lure", Vector3.new(L * 0.16, L * 0.16, L * 0.16), CFrame.new(0, H * 0.78, -len * 0.55), accent, "Ball", Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Range = 6
		light.Brightness = 2
		light.Parent = lure
		newPart(b, "Jaw", Vector3.new(W * 0.8, L * 0.12, L * 0.3), CFrame.new(0, -H * 0.2, -len * 0.38), BLACK, "Ball")
	end
	return main
end

---------------------------------------------------------------------
function FishModels.Build(def: any, length: number?): Model
	local L: number = length or def.Size or 2
	local model = Instance.new("Model")
	model.Name = def.Name or "Fish"
	local b: Builder = { model = model, root = CFrame.new() }
	local body: Color3 = def.Body
	local accent: Color3 = def.Accent
	local shape: string = def.Shape or "Fish"
	local look: Look = LOOKS[def.Name or ""] or {}
	local rng = Random.new(hash(def.Name or "Fish"))
	local finColor = accent:Lerp(body, 0.2)
	local main: BasePart

	if shape == "Fish" or shape == "Long" or shape == "Bill" or shape == "Angler" then
		main = buildFish(b, def, L, shape, look, rng)
	elseif shape == "Eel" then
		local segs = 7
		local segLen = L / segs
		for i = 1, segs do
			local z = -L / 2 + segLen * (i - 0.5)
			local x = math.sin(i * 0.9) * L * 0.05
			local r = L * 0.16 * (1 - (i - 1) / (segs * 1.5))
			local seg = newPart(b, if i == 1 then "Body" else "Segment", Vector3.new(r, r * 1.15, segLen * 1.4), CFrame.new(x, 0, z), body, "Ball")
			seg.Reflectance = 0.08
			newPart(b, "Belly", Vector3.new(r * 0.85, r * 0.6, segLen * 1.3), CFrame.new(x, -r * 0.3, z), body:Lerp(CREAM, 0.5), "Ball")
			if look.glowDots then
				for _, side in { -1, 1 } do
					newPart(b, "Glow", Vector3.new(r * 0.12, r * 0.2, r * 0.2), CFrame.new(x + side * r * 0.47, -r * 0.08, z), accent, "Ball", Enum.Material.Neon)
				end
			end
			if i == 1 then
				main = seg
			end
			-- ribbon fin along the back
			local f = newPart(b, "Fin", Vector3.new(0.05, r * 0.5, segLen * 1.1), CFrame.new(x, r * 0.62, z), finColor)
			f.Transparency = FIN_SEE_THROUGH
		end
		eyes(b, L * 0.055, L * 0.035, -L * 0.45, L * 0.06)
		newPart(b, "Mouth", Vector3.new(L * 0.09, L * 0.025, L * 0.04), CFrame.new(0, -L * 0.03, -L * 0.5), BLACK, "Ball")
		if look.tallDorsal then -- oarfish crest
			for i = 0, 3 do
				newPart(b, "Crest", Vector3.new(0.05, L * 0.12, L * 0.02), CFrame.new(0, L * 0.12, -L * 0.42 + i * L * 0.025) * CFrame.Angles(math.rad(-20 - i * 8), 0, 0), Color3.fromRGB(255, 60, 60))
			end
		end
	elseif shape == "Flat" then
		main = newPart(b, "Body", Vector3.new(L * 0.6, L * 0.13, L * 0.84), CFrame.new(), body, "Ball")
		local fringe = newPart(b, "Fringe", Vector3.new(L * 0.72, L * 0.05, L * 0.94), CFrame.new(0, -L * 0.01, 0), finColor, "Ball")
		fringe.Transparency = FIN_SEE_THROUGH
		newPart(b, "Belly", Vector3.new(L * 0.56, L * 0.06, L * 0.78), CFrame.new(0, -L * 0.04, 0), CREAM, "Ball")
		local rngSpots = look.spots or 0
		for i = 1, rngSpots do
			local x = rng:NextNumber(-0.22, 0.22) * L
			local z = rng:NextNumber(-0.3, 0.32) * L
			newPart(b, "Spot", Vector3.new(L * 0.06, L * 0.02, L * 0.06), CFrame.new(x, L * 0.055, z), body:Lerp(BLACK, 0.4), "Ball")
		end
		fin(b, "Tail", Vector3.new(L * 0.04, L * 0.32, L * 0.18), CFrame.new(0, 0, L * 0.47) * CFrame.Angles(0, 0, math.rad(90)), finColor)
		-- both eyes on the top side
		for _, x in { -0.06, 0.06 } do
			newPart(b, "Eye", Vector3.new(L * 0.07, L * 0.07, L * 0.07), CFrame.new(x * L, L * 0.065, -L * 0.27), WHITE, "Ball")
			newPart(b, "Pupil", Vector3.new(L * 0.045, L * 0.045, L * 0.045), CFrame.new(x * L, L * 0.09, -L * 0.275), BLACK, "Ball")
			newPart(b, "Shine", Vector3.new(L * 0.015, L * 0.015, L * 0.015), CFrame.new(x * L + L * 0.008, L * 0.11, -L * 0.285), WHITE, "Ball", Enum.Material.Neon)
		end
	elseif shape == "Round" then
		main = newPart(b, "Body", Vector3.new(L * 0.78, L * 0.78, L * 0.84), CFrame.new(), body, "Ball")
		newPart(b, "Belly", Vector3.new(L * 0.7, L * 0.5, L * 0.74), CFrame.new(0, -L * 0.17, 0), body:Lerp(CREAM, 0.6), "Ball")
		sideDots(b, rng, look.spots or 10, L * 0.78, L * 0.78, L * 0.84, -0.05, 0.38, -0.3, 0.3, L * 0.06, body:Lerp(BLACK, 0.5))
		for i = 1, 14 do
			local a = i * 2.4
			local yA = math.sin(i * 1.7) * 0.9
			local dir = Vector3.new(math.cos(a) * math.cos(yA), math.sin(yA), math.sin(a) * math.cos(yA))
			newPart(b, "Spike", Vector3.new(L * 0.04, L * 0.04, L * 0.14), CFrame.lookAt(dir * L * 0.41, dir * L), accent:Lerp(WHITE, 0.3))
		end
		forkTail(b, L * 0.4, L * 0.36, L * 0.18, 0.05, finColor, 10)
		for _, side in { -1, 1 } do
			fin(b, "Pectoral", Vector3.new(0.05, L * 0.14, L * 0.12), CFrame.new(side * L * 0.38, 0, -L * 0.02) * CFrame.Angles(0, 0, side * math.rad(-30)) * DORSAL, finColor)
		end
		eyes(b, L * 0.26, L * 0.12, -L * 0.28, L * 0.17)
		newPart(b, "Mouth", Vector3.new(L * 0.1, L * 0.08, L * 0.06), CFrame.new(0, -L * 0.04, -L * 0.42), body:Lerp(BLACK, 0.6), "Ball")
	elseif shape == "Shark" then
		local W, H, len = L * 0.3, L * 0.32, L * 0.84
		main = newPart(b, "Body", Vector3.new(W, H, len), CFrame.new(), body, "Ball")
		newPart(b, "Belly", Vector3.new(W * 0.88, H * 0.5, len * 0.84), CFrame.new(0, -H * 0.24, -len * 0.03), CREAM, "Ball")
		newPart(b, "Snout", Vector3.new(W * 0.7, H * 0.6, len * 0.3), CFrame.new(0, H * 0.04, -len * 0.4), body, "Ball")
		newPart(b, "TailStem", Vector3.new(W * 0.4, H * 0.4, len * 0.4), CFrame.new(0, H * 0.05, len * 0.4), body, "Ball")
		newPart(b, "Dorsal", Vector3.new(W * 0.1, H * 0.75, len * 0.26), CFrame.new(0, H * 0.75, -len * 0.02) * DORSAL, body, "Wedge")
		-- heterocercal tail: big top lobe
		newPart(b, "TailTop", Vector3.new(W * 0.1, H * 1.0, L * 0.24), CFrame.new(0, H * 0.25, len * 0.52) * CFrame.Angles(math.rad(-35), 0, 0) * CFrame.new(0, H * 0.4, L * 0.1), body, "Wedge")
		newPart(b, "TailBottom", Vector3.new(W * 0.1, H * 0.5, L * 0.14), CFrame.new(0, -H * 0.05, len * 0.55) * CFrame.Angles(math.rad(30), 0, 0) * CFrame.new(0, -H * 0.2, L * 0.05) * CFrame.Angles(0, 0, math.pi), body, "Wedge")
		for _, side in { -1, 1 } do
			newPart(b, "Pectoral", Vector3.new(0.05 + W * 0.05, H * 0.55, len * 0.24), CFrame.new(side * W * 0.42, -H * 0.3, -len * 0.06) * CFrame.Angles(0, side * math.rad(20), side * math.rad(-55)) * DORSAL, body, "Wedge")
			for g = 0, 3 do
				newPart(b, "GillSlit", Vector3.new(0.05, H * 0.36, len * 0.012), CFrame.new(side * W * 0.47, -H * 0.02, -len * 0.2 + g * len * 0.035), body:Lerp(BLACK, 0.55))
			end
		end
		eyes(b, W * 0.38, H * 0.14, -len * 0.36, L * 0.045, false)
		newPart(b, "Mouth", Vector3.new(W * 0.6, H * 0.12, len * 0.1), CFrame.new(0, -H * 0.3, -len * 0.4), BLACK, "Ball")
		if look.teeth then
			teeth(b, W * 1.4, H, -H * 0.3, -len * 0.45)
		end
	elseif shape == "Narwhal" then
		local W, H, len = L * 0.34, L * 0.32, L * 0.8
		main = newPart(b, "Body", Vector3.new(W, H, len), CFrame.new(), body, "Ball")
		newPart(b, "Belly", Vector3.new(W * 0.88, H * 0.5, len * 0.8), CFrame.new(0, -H * 0.24, 0), body:Lerp(CREAM, 0.6), "Ball")
		sideDots(b, rng, look.spots or 10, W, H, len, 0.05, 0.4, -0.3, 0.35, L * 0.05, body:Lerp(BLACK, 0.45))
		newPart(b, "TailStem", Vector3.new(W * 0.4, H * 0.35, len * 0.4), CFrame.new(0, 0, len * 0.4), body, "Ball")
		for _, side in { -1, 1 } do
			newPart(b, "Fluke", Vector3.new(L * 0.2, L * 0.04, L * 0.14), CFrame.new(side * L * 0.09, 0, len * 0.6) * CFrame.Angles(0, side * math.rad(-25), 0), body, "Ball")
			newPart(b, "Flipper", Vector3.new(L * 0.14, L * 0.03, L * 0.08), CFrame.new(side * W * 0.5, -H * 0.2, -len * 0.18) * CFrame.Angles(0, 0, side * math.rad(-25)), body, "Ball")
		end
		local tusk = L * 0.5
		for i = 0, 3 do
			newPart(b, "Tusk", Vector3.new(tusk * 0.27, L * 0.04 * (1 - i * 0.2), L * 0.04 * (1 - i * 0.2)), CFrame.new(0, H * 0.1, -len * 0.45 - tusk * (0.12 + i * 0.25)) * CFrame.Angles(0, math.pi / 2, i * 0.6), Color3.fromRGB(245, 240, 220), "Cylinder", Enum.Material.Marble)
		end
		eyes(b, W * 0.42, H * 0.04, -len * 0.3, L * 0.045, false)
	elseif shape == "Crab" then
		main = newPart(b, "Body", Vector3.new(L * 0.7, L * 0.28, L * 0.55), CFrame.new(), body, "Ball")
		newPart(b, "Shell", Vector3.new(L * 0.6, L * 0.2, L * 0.45), CFrame.new(0, L * 0.06, 0), body:Lerp(WHITE, 0.15), "Ball")
		sideDots(b, rng, 10, L * 0.7, L * 0.28, L * 0.55, 0.15, 0.4, -0.3, 0.3, L * 0.04, accent)
		for _, side in { -1, 1 } do
			for i = 1, 4 do
				local z = (i - 2.5) * L * 0.12
				newPart(b, "Leg", Vector3.new(L * 0.32, L * 0.05, L * 0.05), CFrame.new(side * L * 0.44, -L * 0.0, z) * CFrame.Angles(0, (i - 2.5) * side * 0.3, side * -0.35), body, "Cylinder")
				newPart(b, "LegTip", Vector3.new(L * 0.26, L * 0.04, L * 0.04), CFrame.new(side * L * 0.66, -L * 0.13, z * 1.15) * CFrame.Angles(0, (i - 2.5) * side * 0.3, side * 0.7), accent, "Cylinder")
			end
			newPart(b, "Arm", Vector3.new(L * 0.22, L * 0.06, L * 0.06), CFrame.new(side * L * 0.25, 0, -L * 0.32) * CFrame.Angles(0, side * 0.9, 0), body, "Cylinder")
			newPart(b, "Claw", Vector3.new(L * 0.16, L * 0.13, L * 0.24), CFrame.new(side * L * 0.3, L * 0.02, -L * 0.45), accent, "Ball")
			newPart(b, "Pincer", Vector3.new(L * 0.05, L * 0.05, L * 0.14), CFrame.new(side * L * 0.27, L * 0.06, -L * 0.58) * CFrame.Angles(math.rad(15), 0, 0), accent:Lerp(BLACK, 0.3), "Ball")
			newPart(b, "Stalk", Vector3.new(L * 0.025, L * 0.12, L * 0.025), CFrame.new(side * L * 0.07, L * 0.16, -L * 0.2), body)
			newPart(b, "Eye", Vector3.new(L * 0.06, L * 0.06, L * 0.06), CFrame.new(side * L * 0.07, L * 0.23, -L * 0.2), BLACK, "Ball")
			newPart(b, "Shine", Vector3.new(L * 0.02, L * 0.02, L * 0.02), CFrame.new(side * L * 0.08, L * 0.25, -L * 0.225), WHITE, "Ball", Enum.Material.Neon)
		end
	elseif shape == "Isopod" then
		local segs = 7
		for i = 1, segs do
			local z = -L * 0.42 + (i - 1) * L * 0.13
			local wScale = 1 - math.abs(i - 3.5) * 0.07
			local seg = newPart(b, if i == 1 then "Body" else "Plate", Vector3.new(L * 0.5 * wScale, L * 0.22, L * 0.18), CFrame.new(0, 0, z), if i % 2 == 0 then body else body:Lerp(accent, 0.4), "Ball")
			seg.Reflectance = 0.12
			if i == 1 then
				main = seg
			end
			for _, side in { -1, 1 } do
				newPart(b, "Leg", Vector3.new(L * 0.14, L * 0.03, L * 0.03), CFrame.new(side * L * 0.26 * wScale, -L * 0.08, z) * CFrame.Angles(0, 0, side * -0.6), accent)
			end
		end
		newPart(b, "TailFan", Vector3.new(L * 0.36, L * 0.06, L * 0.14), CFrame.new(0, 0, L * 0.48), body, "Ball")
		for _, side in { -1, 1 } do
			newPart(b, "Eye", Vector3.new(L * 0.07, L * 0.05, L * 0.05), CFrame.new(side * L * 0.15, L * 0.04, -L * 0.48), BLACK, "Ball")
			newPart(b, "Antenna", Vector3.new(L * 0.3, L * 0.02, L * 0.02), CFrame.new(side * L * 0.12, L * 0.02, -L * 0.6) * CFrame.Angles(0, math.pi / 2 + side * 0.5, 0), accent, "Cylinder")
		end
	else
		main = newPart(b, "Body", Vector3.new(L * 0.4, L * 0.5, L), CFrame.new(), body, "Ball")
	end

	local primary = model:FindFirstChild("Body") :: BasePart?
	model.PrimaryPart = primary or main
	-- NIGHT FISH (def.Glow): neon fins / dots / tail in the accent colour + a soft light, so they glow in the dark
	if def.Glow then
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and (p.Name == "Glow" or p.Name == "Fin" or p.Name == "Tail" or p.Name:find("Dorsal") or p.Name:find("Tail") or p.Name == "Line" or p.Name == "Pectoral" or p.Name == "Crest") then
				p.Material = Enum.Material.Neon
				p.Color = accent
			end
		end
		local core = (primary or main) :: BasePart
		if core then
			core.Reflectance = 0.15
			local light = Instance.new("PointLight")
			light.Name = "NightGlow"
			light.Color = accent
			light.Range = math.max(6, L * 3)
			light.Brightness = 1.4
			light.Shadows = false
			light.Parent = core
		end
		model:SetAttribute("NightGlow", true)
	end
	return model
end

-- Points a camera at a model so it fills a ViewportFrame nicely.
function FishModels.FrameCamera(camera: Camera, model: Model)
	local cf, size = model:GetBoundingBox()
	local radius = size.Magnitude * 0.5
	local dist = radius / math.tan(math.rad(camera.FieldOfView * 0.5)) * 1.05
	local dir = Vector3.new(-1, 0.35, -0.15).Unit
	camera.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
end

return FishModels
