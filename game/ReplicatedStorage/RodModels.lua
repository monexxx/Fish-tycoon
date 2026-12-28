--!strict
-- RodModels: detailed fishing rods built from parts (grip, reel seat, reel, tapered blank,
-- line guides, wraps, glowing tip). Every rod has its own look; higher tiers glow and sparkle.
-- Rod space: the rod points along -Z, up is +Y, the "Handle" part sits where the hand holds it.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local RodModels = {}

export type Style = {
	grip: Color3, gripMat: Enum.Material,
	cap: Color3,
	blank: { Color3 }, blankMat: Enum.Material, reflect: number?,
	wrap: Color3, wrapNeon: boolean?,
	metal: Color3, metalMat: Enum.Material,
	spool: Color3,
	reel: string, -- "spin" | "fly" | "big"
	guides: number,
	thick: number, -- blank thickness multiplier
	line: Color3,
	bobber: Color3, bobberTop: Color3,
	tip: Color3, tipNeon: boolean,
	crooked: boolean?, tape: boolean?, nodes: boolean?,
	trident: boolean?, -- three gold prongs + crossbar at the tip
	sparkle: Color3?, light: Color3?, bubbles: boolean?,
}

local M = Enum.Material
local rgb = Color3.fromRGB

RodModels.Styles = {
	Broken = {
		grip = rgb(120, 108, 92), gripMat = M.Fabric, cap = rgb(70, 55, 45),
		blank = { rgb(122, 86, 55), rgb(112, 78, 50), rgb(100, 70, 45) }, blankMat = M.Wood,
		wrap = rgb(150, 150, 150), metal = rgb(150, 95, 60), metalMat = M.CorrodedMetal, spool = rgb(120, 110, 95),
		reel = "spin", guides = 3, thick = 1.1, line = rgb(210, 200, 180),
		bobber = rgb(220, 60, 50), bobberTop = rgb(240, 240, 230), tip = rgb(90, 60, 40), tipNeon = false,
		crooked = true, tape = true,
	},
	Wooden = {
		grip = rgb(205, 165, 110), gripMat = M.Sand, cap = rgb(60, 40, 30),
		blank = { rgb(176, 122, 70), rgb(186, 132, 78), rgb(196, 142, 86) }, blankMat = M.Wood, reflect = 0.05,
		wrap = rgb(200, 40, 40), metal = rgb(205, 165, 80), metalMat = M.Metal, spool = rgb(230, 70, 60),
		reel = "spin", guides = 4, thick = 1, line = rgb(245, 245, 245),
		bobber = rgb(230, 50, 50), bobberTop = rgb(255, 255, 255), tip = rgb(230, 60, 50), tipNeon = false,
	},
	Bamboo = {
		grip = rgb(215, 200, 140), gripMat = M.Fabric, cap = rgb(80, 110, 50),
		blank = { rgb(196, 204, 96), rgb(204, 210, 110), rgb(212, 216, 124) }, blankMat = M.Wood,
		wrap = rgb(70, 150, 60), metal = rgb(190, 150, 80), metalMat = M.Metal, spool = rgb(90, 170, 70),
		reel = "spin", guides = 4, thick = 1.05, line = rgb(240, 250, 220),
		bobber = rgb(80, 190, 70), bobberTop = rgb(255, 255, 255), tip = rgb(90, 170, 60), tipNeon = false,
		nodes = true,
	},
	Tweed = { -- Grandpa's old rod: dark varnished wood, tweed-wrapped grip, brass fittings
		grip = rgb(120, 100, 70), gripMat = M.Fabric, cap = rgb(70, 50, 35),
		blank = { rgb(110, 78, 50), rgb(120, 86, 56), rgb(130, 94, 62) }, blankMat = M.Wood, reflect = 0.08,
		wrap = rgb(150, 40, 40), metal = rgb(200, 160, 60), metalMat = M.Metal, spool = rgb(200, 160, 60),
		reel = "spin", guides = 4, thick = 1.05, line = rgb(240, 235, 215),
		bobber = rgb(200, 60, 50), bobberTop = rgb(255, 245, 225), tip = rgb(200, 160, 60), tipNeon = false,
	},
	Fiberglass = {
		grip = rgb(35, 35, 40), gripMat = M.Fabric, cap = rgb(40, 120, 255),
		blank = { rgb(245, 245, 245), rgb(240, 240, 245), rgb(235, 235, 240) }, blankMat = M.SmoothPlastic, reflect = 0.15,
		wrap = rgb(40, 140, 255), metal = rgb(200, 205, 215), metalMat = M.Metal, spool = rgb(40, 140, 255),
		reel = "spin", guides = 5, thick = 1, line = rgb(140, 220, 255),
		bobber = rgb(40, 140, 255), bobberTop = rgb(255, 255, 255), tip = rgb(40, 160, 255), tipNeon = true,
	},
	Carbon = {
		grip = rgb(30, 30, 32), gripMat = M.Fabric, cap = rgb(230, 40, 40),
		blank = { rgb(34, 34, 38), rgb(30, 30, 34), rgb(26, 26, 30) }, blankMat = M.SmoothPlastic, reflect = 0.25,
		wrap = rgb(255, 50, 50), wrapNeon = true, metal = rgb(90, 92, 100), metalMat = M.DiamondPlate, spool = rgb(230, 40, 40),
		reel = "spin", guides = 5, thick = 0.95, line = rgb(255, 120, 120),
		bobber = rgb(230, 40, 40), bobberTop = rgb(30, 30, 30), tip = rgb(255, 60, 60), tipNeon = true,
	},
	Fly = {
		grip = rgb(210, 172, 118), gripMat = M.Sand, cap = rgb(200, 160, 50),
		blank = { rgb(40, 120, 70), rgb(46, 132, 78), rgb(52, 144, 86) }, blankMat = M.SmoothPlastic, reflect = 0.2,
		wrap = rgb(255, 200, 40), wrapNeon = true, metal = rgb(230, 185, 60), metalMat = M.Metal, spool = rgb(255, 220, 80),
		reel = "fly", guides = 6, thick = 0.85, line = rgb(255, 230, 90),
		bobber = rgb(255, 200, 40), bobberTop = rgb(60, 170, 90), tip = rgb(255, 210, 60), tipNeon = true,
		sparkle = rgb(255, 220, 90),
	},
	DeepSea = {
		grip = rgb(25, 40, 80), gripMat = M.Fabric, cap = rgb(120, 230, 255),
		blank = { rgb(30, 60, 140), rgb(28, 56, 132), rgb(26, 52, 124) }, blankMat = M.SmoothPlastic, reflect = 0.3,
		wrap = rgb(110, 235, 255), wrapNeon = true, metal = rgb(220, 230, 240), metalMat = M.Metal, spool = rgb(110, 235, 255),
		reel = "big", guides = 5, thick = 1.45, line = rgb(140, 245, 255),
		bobber = rgb(110, 235, 255), bobberTop = rgb(25, 45, 110), tip = rgb(130, 240, 255), tipNeon = true,
		light = rgb(110, 235, 255), bubbles = true,
	},
	Golden = {
		grip = rgb(255, 250, 235), gripMat = M.Fabric, cap = rgb(255, 205, 50),
		blank = { rgb(255, 200, 45), rgb(255, 210, 60), rgb(255, 220, 80) }, blankMat = M.Foil, reflect = 0.2,
		wrap = rgb(255, 255, 230), wrapNeon = true, metal = rgb(255, 205, 60), metalMat = M.Foil, spool = rgb(255, 255, 240),
		reel = "big", guides = 6, thick = 1.1, line = rgb(255, 235, 130),
		bobber = rgb(255, 205, 50), bobberTop = rgb(255, 255, 255), tip = rgb(255, 245, 190), tipNeon = true,
		sparkle = rgb(255, 230, 120), light = rgb(255, 210, 90),
	},
	-- rebirth rods
	Trident = {
		grip = rgb(20, 90, 100), gripMat = M.Fabric, cap = rgb(255, 210, 80),
		blank = { rgb(30, 170, 160), rgb(40, 200, 190), rgb(90, 230, 220) }, blankMat = M.Glass, reflect = 0.3,
		wrap = rgb(255, 210, 80), wrapNeon = true, metal = rgb(255, 205, 70), metalMat = M.Foil, spool = rgb(40, 200, 190),
		reel = "big", guides = 6, thick = 1.15, line = rgb(160, 255, 240),
		bobber = rgb(40, 200, 190), bobberTop = rgb(255, 215, 80), tip = rgb(255, 225, 120), tipNeon = true,
		light = rgb(80, 230, 220), bubbles = true, sparkle = rgb(255, 230, 140),
		trident = true,
	},
	Volcanic = {
		grip = rgb(30, 25, 25), gripMat = M.Basalt, cap = rgb(255, 100, 20),
		blank = { rgb(45, 35, 32), rgb(70, 40, 30), rgb(255, 100, 20) }, blankMat = M.CrackedLava,
		wrap = rgb(255, 120, 20), wrapNeon = true, metal = rgb(80, 60, 55), metalMat = M.Basalt, spool = rgb(255, 90, 20),
		reel = "big", guides = 6, thick = 1.25, line = rgb(255, 150, 60),
		bobber = rgb(255, 90, 20), bobberTop = rgb(40, 30, 30), tip = rgb(255, 160, 40), tipNeon = true,
		light = rgb(255, 110, 30), sparkle = rgb(255, 140, 40),
	},
	Celestial = {
		grip = rgb(245, 245, 255), gripMat = M.Fabric, cap = rgb(150, 220, 255),
		blank = { rgb(235, 240, 255), rgb(200, 225, 255), rgb(150, 210, 255) }, blankMat = M.Glass, reflect = 0.4,
		wrap = rgb(150, 220, 255), wrapNeon = true, metal = rgb(255, 240, 200), metalMat = M.Foil, spool = rgb(200, 230, 255),
		reel = "fly", guides = 7, thick = 0.95, line = rgb(220, 240, 255),
		bobber = rgb(200, 230, 255), bobberTop = rgb(255, 240, 180), tip = rgb(255, 255, 255), tipNeon = true,
		light = rgb(180, 225, 255), sparkle = rgb(255, 255, 255),
	},
	Cosmic = {
		grip = rgb(20, 10, 40), gripMat = M.Fabric, cap = rgb(255, 120, 255),
		blank = { rgb(30, 15, 70), rgb(90, 40, 170), rgb(255, 120, 255) }, blankMat = M.Neon,
		wrap = rgb(255, 255, 255), wrapNeon = true, metal = rgb(140, 90, 230), metalMat = M.Foil, spool = rgb(255, 120, 255),
		reel = "big", guides = 7, thick = 1.2, line = rgb(255, 180, 255),
		bobber = rgb(120, 60, 220), bobberTop = rgb(255, 255, 255), tip = rgb(255, 255, 255), tipNeon = true,
		light = rgb(200, 120, 255), sparkle = rgb(255, 220, 255), bubbles = true,
	},
} :: { [string]: Style }

-- Rod skins (cosmetic): colour/material overrides laid over a rod's own style.
-- The rod keeps its shape (reel type, guides, thickness); only the look changes.
RodModels.Skins = {
	Candy = {
		grip = rgb(255, 255, 255), gripMat = M.SmoothPlastic, cap = rgb(255, 80, 140),
		blank = { rgb(255, 90, 150), rgb(255, 255, 255), rgb(255, 90, 150) }, blankMat = M.SmoothPlastic, reflect = 0.15,
		wrap = rgb(255, 255, 255), wrapNeon = false, metal = rgb(255, 170, 210), metalMat = M.SmoothPlastic, spool = rgb(255, 90, 150),
		line = rgb(255, 200, 225), bobber = rgb(255, 90, 150), bobberTop = rgb(255, 255, 255), tip = rgb(255, 255, 255), tipNeon = false,
	},
	Camo = {
		grip = rgb(70, 80, 50), gripMat = M.Fabric, cap = rgb(50, 45, 35),
		blank = { rgb(85, 105, 60), rgb(110, 95, 60), rgb(60, 80, 45) }, blankMat = M.Fabric,
		wrap = rgb(130, 110, 70), wrapNeon = false, metal = rgb(70, 70, 60), metalMat = M.Metal, spool = rgb(90, 110, 60),
		line = rgb(170, 190, 130), bobber = rgb(90, 120, 60), bobberTop = rgb(200, 150, 60), tip = rgb(200, 150, 60), tipNeon = false,
	},
	Ocean = {
		grip = rgb(20, 60, 120), gripMat = M.Fabric, cap = rgb(230, 250, 255),
		blank = { rgb(20, 80, 170), rgb(30, 120, 210), rgb(60, 170, 235) }, blankMat = M.Glass, reflect = 0.3,
		wrap = rgb(230, 250, 255), wrapNeon = true, metal = rgb(200, 230, 255), metalMat = M.Metal, spool = rgb(60, 170, 235),
		line = rgb(200, 240, 255), bobber = rgb(30, 120, 210), bobberTop = rgb(240, 250, 255), tip = rgb(160, 230, 255), tipNeon = true,
		bubbles = true,
	},
	Lava = {
		grip = rgb(30, 25, 25), gripMat = M.Basalt, cap = rgb(255, 120, 20),
		blank = { rgb(40, 30, 28), rgb(55, 35, 30), rgb(255, 110, 20) }, blankMat = M.CrackedLava,
		wrap = rgb(255, 130, 20), wrapNeon = true, metal = rgb(60, 50, 50), metalMat = M.Basalt, spool = rgb(255, 90, 20),
		line = rgb(255, 150, 60), bobber = rgb(255, 100, 20), bobberTop = rgb(40, 30, 30), tip = rgb(255, 140, 30), tipNeon = true,
		sparkle = rgb(255, 130, 40), light = rgb(255, 120, 40),
	},
	Frost = {
		grip = rgb(220, 240, 255), gripMat = M.Ice, cap = rgb(140, 210, 255),
		blank = { rgb(190, 230, 255), rgb(210, 240, 255), rgb(235, 250, 255) }, blankMat = M.Ice, reflect = 0.3,
		wrap = rgb(140, 220, 255), wrapNeon = true, metal = rgb(230, 245, 255), metalMat = M.Glass, spool = rgb(160, 225, 255),
		line = rgb(220, 245, 255), bobber = rgb(160, 225, 255), bobberTop = rgb(255, 255, 255), tip = rgb(200, 240, 255), tipNeon = true,
		sparkle = rgb(220, 245, 255), light = rgb(150, 220, 255),
	},
	Toxic = {
		grip = rgb(35, 35, 35), gripMat = M.Rubber, cap = rgb(130, 255, 60),
		blank = { rgb(40, 45, 40), rgb(110, 230, 50), rgb(150, 255, 70) }, blankMat = M.SmoothPlastic, reflect = 0.2,
		wrap = rgb(150, 255, 60), wrapNeon = true, metal = rgb(240, 220, 40), metalMat = M.Metal, spool = rgb(130, 255, 60),
		line = rgb(170, 255, 90), bobber = rgb(130, 255, 60), bobberTop = rgb(250, 230, 40), tip = rgb(150, 255, 70), tipNeon = true,
		light = rgb(130, 255, 60), bubbles = true,
	},
	Galaxy = {
		grip = rgb(30, 20, 60), gripMat = M.Fabric, cap = rgb(200, 120, 255),
		blank = { rgb(40, 20, 90), rgb(90, 40, 170), rgb(170, 90, 255) }, blankMat = M.Glass, reflect = 0.35,
		wrap = rgb(255, 255, 255), wrapNeon = true, metal = rgb(120, 80, 200), metalMat = M.Foil, spool = rgb(170, 90, 255),
		line = rgb(220, 180, 255), bobber = rgb(120, 60, 220), bobberTop = rgb(255, 255, 255), tip = rgb(255, 255, 255), tipNeon = true,
		sparkle = rgb(255, 255, 255), light = rgb(170, 100, 255),
	},
	Rainbow = {
		grip = rgb(255, 255, 255), gripMat = M.SmoothPlastic, cap = rgb(255, 60, 60),
		blank = { rgb(255, 70, 70), rgb(80, 220, 90), rgb(80, 140, 255) }, blankMat = M.Neon,
		wrap = rgb(255, 220, 40), wrapNeon = true, metal = rgb(190, 90, 255), metalMat = M.Foil, spool = rgb(255, 150, 40),
		line = rgb(255, 255, 255), bobber = rgb(255, 220, 40), bobberTop = rgb(190, 90, 255), tip = rgb(255, 255, 255), tipNeon = true,
		sparkle = rgb(255, 200, 255), light = rgb(255, 255, 255),
	},
} :: { [string]: { [string]: any } }

local merged: { [string]: Style } = {}
function RodModels.Style(rodId: string, skinId: string?): Style
	local base = RodModels.Styles[rodId] or RodModels.Styles.Wooden
	local skin = skinId and RodModels.Skins[skinId]
	if not skin then
		return base
	end
	local key = rodId .. "|" .. (skinId :: string)
	if not merged[key] then
		local st = table.clone(base) :: any
		for k, v in skin do
			st[k] = v
		end
		st.crooked = false
		st.tape = false
		st.nodes = false
		merged[key] = st
	end
	return merged[key]
end

type Ctx = { parent: Instance, root: CFrame, parts: { BasePart } }

local function newPart(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = ctx.root * cf
	p.Color = color
	p.Material = mat or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Parent = ctx.parent
	table.insert(ctx.parts, p)
	return p
end

local ALONG_Z = CFrame.Angles(0, math.rad(90), 0) -- turns a cylinder's X axis onto Z

-- cylinder lying along the rod (Z), centred at (x, y, z)
local function tube(ctx: Ctx, name: string, len: number, dia: number, x: number, y: number, z: number, color: Color3, mat: Enum.Material?, tilt: CFrame?): BasePart
	return newPart(ctx, name, Vector3.new(len, dia, dia), CFrame.new(x, y, z) * (tilt or CFrame.identity) * ALONG_Z, color, mat, Enum.PartType.Cylinder)
end

-- cylinder with its axis across the rod (X), like a reel spool seen from the side
local function disc(ctx: Ctx, name: string, width: number, dia: number, x: number, y: number, z: number, color: Color3, mat: Enum.Material?): BasePart
	return newPart(ctx, name, Vector3.new(width, dia, dia), CFrame.new(x, y, z), color, mat, Enum.PartType.Cylinder)
end

local function ball(ctx: Ctx, name: string, dia: number, x: number, y: number, z: number, color: Color3, mat: Enum.Material?): BasePart
	return newPart(ctx, name, Vector3.new(dia, dia, dia), CFrame.new(x, y, z), color, mat, Enum.PartType.Ball)
end

local BLANK_START = -1.75
local TIP_Z = -8.3

-- Static ornaments share the rod's existing weld and skin pipeline.
local function ornaments(ctx: Ctx, id: string, st: Style, y: number)
	if st.trident or id == "Broken" then return end
	local v = Vector3.new
	local glow = if st.tipNeon then M.Neon else M.SmoothPlastic
	local base = st == RodModels.Styles[id]
	local function fin(name: string, at: Vector3, angle: number, length: number, height: number, color: Color3, mat: Enum.Material)
		-- Wide end at the socket, taper toward local -Z.
		newPart(ctx, name, v(0.13, height, length),
			CFrame.new(at) * CFrame.Angles(math.rad(angle), 0, 0) * CFrame.new(0, 0, -length/2),
			color, mat, Enum.PartType.Wedge)
	end
	local function jewel(at: Vector3, size: number, color: Color3)
		newPart(ctx, "Gem", v(size, size, size), CFrame.new(at) * CFrame.Angles(math.pi/4, 0, 0)
			* CFrame.Angles(0, math.pi/4, 0), color, glow)
	end
	local function badge(z: number, width: number, dia: number, rim: Color3, center: Color3)
		disc(ctx, "Bezel", width, dia, 0, y, z, rim, glow)
		disc(ctx, "Inlay", width + 0.035, dia * 0.74, 0, y, z, center, M.SmoothPlastic)
	end

	if id == "Volcanic" then
		local hot = if base then rgb(255, 222, 76) else st.tip
		local red = if base then rgb(255, 48, 6) else st.spool
		badge(-0.75, 0.73, 0.91, red, st.grip)
		disc(ctx, "Magma", 0.79, 0.42, 0, y, -0.75, hot, glow)
		-- A fan of swept flames rising from the furnace reel.
		for i = 0, 3 do
			fin("Flame", v(0, y + 0.23 - i*0.15, -1), 28 - i*20, 1.18 - i*0.13, 0.31, if i%2 == 0 then st.wrap else red, glow)
		end
		for i = 0, 2 do
			fin("LavaSeam", v(0, 0.09, -2.05 - i*1.72), 17, 0.87, 0.19, st.wrap, glow)
		end
		tube(ctx, "CrownBand", 0.23, 0.47, 0, 0, -7.73, red, glow)
		for i = -2, 2 do
			local a = math.rad(72*i)
			local socket = CFrame.new(0, 0, -7.76) * CFrame.Angles(0, 0, a)
			newPart(ctx, "CrownFlame", v(0.21, 0.28, 0.91), socket * CFrame.new(0, 0.16, 0)
				* CFrame.Angles(0.56, 0, 0) * CFrame.new(0, 0, -0.43), st.wrap, glow, Enum.PartType.Wedge)
		end
		jewel(v(0, 0, -8.34), 0.39, hot)
		fin("FlameHeart", v(0, 0, -8.38), 9, 0.72, 0.24, hot, glow)
	elseif id == "Cosmic" then
		local pink = st.spool
		local gold = if base then rgb(255, 181, 84) else st.line
		local center = CFrame.new(0, y, -0.75)
		disc(ctx, "OuterCorona", 0.72, 1.49, 0, y, -0.75, st.metal, glow)
		disc(ctx, "Accretion", 0.8, 1.34, 0, y, -0.75, pink, glow)
		disc(ctx, "PhotonRing", 0.88, 1.16, 0, y, -0.75, st.tip, glow)
		disc(ctx, "EventHorizon", 1.02, 1.01, 0, y, -0.75, rgb(0,0,0), M.Neon)
		local orbit = center * CFrame.Angles(1.13, 0, 0)
		newPart(ctx, "Orbit", v(0.24, 0.085, 2.45), orbit, gold, glow)
		for _, sign in {-1, 1} do
			local p = orbit * v(0, 0, sign*1.21)
			ball(ctx, "Moon", 0.23, p.X, p.Y, p.Z, pink, glow)
			fin("Quasar", v(0, y + sign*0.58, -0.75), if sign > 0 then 14 else 194, 1.06, 0.29, pink, glow)
		end
		for i = 1, 3 do
			jewel(v(0, 0, -1.32 - i*1.77), 0.23, if i == 2 then pink else gold)
		end
		jewel(v(0, 0, TIP_Z), 0.29, st.tip)
		fin("Starlight", v(0, 0, TIP_Z), 5, 0.8, 0.13, gold, glow)
	elseif id == "Golden" or id == "DeepSea" then
		local sun = id == "Golden"
		badge(-0.75, 0.73, 0.86, st.cap, if sun then rgb(43,27,51) else st.grip)
		disc(ctx, "Pearl", 0.8, 0.3, 0, y, -0.75, st.tip, glow)
		for i = 0, 3 do
			fin(if sun then "SunRay" else "Dorsal", v(0, y, -0.75), (if sun then 32 else 153) - i*31,
				1.13 - i*0.12, 0.22, if i%2 == 0 then st.cap else st.tip, glow)
		end
		for i = 1, 3 do
			fin("Crest", v(0, 0.08, -1.1 - i*1.6), if sun then 12 else 155, 0.69, 0.15, st.cap, glow)
		end
		if sun then jewel(v(0,0,1.36), 0.25, st.cap) end
	elseif id == "Fly" or id == "Celestial" then
		badge(0.62, 0.31, 0.68, st.wrap, st.blank[1])
		disc(ctx, "Pollen", 0.37, 0.23, 0, y, 0.62, st.tip, glow)
		for i = 0, 2 do
			for _, sign in {-1, 1} do
				fin("Wing", v(0, 0.09, if id == "Fly" then -7.86 else -1.2), sign*(23 + i*28),
					0.91 - i*0.16, 0.23, if i == 1 then st.wrap else st.metal, if i == 1 then glow else st.metalMat)
			end
		end
		jewel(v(0,0,TIP_Z), 0.24, st.tip)
	elseif st.reel == "spin" then
		badge(-0.7, 0.34, 0.5, st.wrap, st.grip)
		disc(ctx, "Pin", 0.38, 0.19, 0, y, -0.7, st.tip, glow)
		if id == "Bamboo" then
			for i = 0, 2 do
				fin("Leaf", v(0, 0.06, -2.45 - 2.47*i), 32, 0.7, 0.24, st.wrap, M.Grass)
				ball(ctx, "Bud", 0.21, 0, 0.21, -2.49 - 2.47*i, if base then rgb(255,137,162) else st.tip, M.SmoothPlastic)
			end
		elseif id == "Carbon" or id == "Fiberglass" then
			for i = 0, 3 do
				fin("Barb", v(0, 0.06, -1.85 - i*1.47), if id == "Carbon" then 151 else 19, 0.58, 0.13, st.wrap, glow)
			end
			fin("Flash", v(0, y, -0.71), if id == "Carbon" then -142 else -32, 0.76, 0.17, st.tip, glow)
		end
	end
end

-- Builds the rod parts into `parent`. Returns the Handle part (invisible grip point),
-- the Tip part (with TipAttachment for the fishing line) and every visible part.
function RodModels.BuildInto(parent: Instance, rodId: string, root: CFrame?, skinId: string?): (BasePart, BasePart, { BasePart })
	local st = RodModels.Style(rodId, skinId)
	local ctx: Ctx = { parent = parent, root = root or CFrame.new(), parts = {} }
	local k = st.thick

	local handle = newPart(ctx, "Handle", Vector3.new(0.35, 0.35, 1.8), CFrame.new(), st.grip)
	handle.Transparency = 1
	table.remove(ctx.parts, #ctx.parts)

	-- butt cap, rear grip, reel seat, fore grip
	tube(ctx, "ButtCap", 0.22, 0.44 * k, 0, 0, 1.02, st.cap, M.SmoothPlastic)
	tube(ctx, "Grip", 1.3, 0.4 * k, 0, 0, 0.26, st.grip, st.gripMat)
	for _, z in { -0.2, 0.75 } do
		tube(ctx, "GripRing", 0.06, 0.43 * k, 0, 0, z, st.wrap, if st.wrapNeon then M.Neon else M.SmoothPlastic)
	end
	tube(ctx, "ReelSeat", 0.72, 0.31 * k, 0, 0, -0.75, st.metal, st.metalMat)
	for _, z in { -0.4, -1.1 } do
		tube(ctx, "SeatNut", 0.1, 0.37 * k, 0, 0, z, st.metal, st.metalMat)
	end
	tube(ctx, "ForeGrip", 0.5, 0.34 * k, 0, 0, -1.42, st.grip, st.gripMat)
	if st.reel == "big" then
		-- fighting butt gimbal for the big game rods
		tube(ctx, "Gimbal", 0.18, 0.5 * k, 0, 0, 1.18, st.metal, st.metalMat)
	end

	-- tapered blank in 3 sections
	local len = BLANK_START - TIP_Z
	local sections = { { 0.21, 0.36 }, { 0.16, 0.33 }, { 0.11, 0.31 } }
	local z = BLANK_START
	local y = 0
	local tilt = CFrame.identity
	for i, s in sections do
		local sl = len * s[2]
		local dia = s[1] * k
		if st.crooked then
			-- old bent rod: each piece droops a little more
			tilt = CFrame.Angles(math.rad(-2.5 * i), math.rad(if i == 2 then 2 else -1.5), 0)
		end
		local mid = z - sl / 2
		local part = tube(ctx, "Blank" .. i, sl, dia, 0, y + (if st.crooked then -0.05 * (i - 1) else 0), mid, st.blank[i], st.blankMat, tilt)
		part.Reflectance = st.reflect or 0
		if st.nodes then
			for n = 1, math.floor(sl / 0.8) do
				tube(ctx, "Node", 0.07, dia + 0.05, 0, 0, z - n * 0.8, st.blank[i]:Lerp(Color3.new(0.3, 0.25, 0.1), 0.45), M.Wood)
			end
		end
		-- ferrule / wrap at every joint
		if i > 1 then
			local wrapColor = if st.tape then Color3.fromRGB(150, 150, 150) else st.wrap
			tube(ctx, "Ferrule", if st.tape then 0.32 else 0.14, dia + 0.08, 0, y + (if st.crooked then -0.05 * (i - 1) else 0), z, wrapColor, if st.tape then M.Fabric elseif st.wrapNeon then M.Neon else M.SmoothPlastic)
		end
		z -= sl
	end
	local tipY = if st.crooked then -0.22 else 0

	-- reel
	local spoolY, spoolZ = -0.62, -1.0
	if st.reel == "spin" then
		newPart(ctx, "ReelFoot", Vector3.new(0.08, 0.36, 0.34), CFrame.new(0, -0.3, -0.75), st.metal, st.metalMat)
		disc(ctx, "ReelBody", 0.3, 0.46, 0, -0.62, -0.7, st.metal, st.metalMat)
		tube(ctx, "Rotor", 0.12, 0.44, 0, spoolY, -0.9, st.metal, st.metalMat)
		tube(ctx, "Spool", 0.28, 0.38, 0, spoolY, -1.08, st.spool, M.SmoothPlastic)
		tube(ctx, "SpoolLine", 0.18, 0.4, 0, spoolY, -1.08, st.line, M.Fabric)
		tube(ctx, "SpoolLip", 0.05, 0.42, 0, spoolY, -1.23, st.metal, st.metalMat)
		-- bail wire over the spool
		newPart(ctx, "Bail", Vector3.new(0.05, 0.05, 0.5), CFrame.new(0.22, spoolY + 0.05, -1.02) * CFrame.Angles(0, 0, math.rad(30)), st.metal, M.Metal)
		newPart(ctx, "Bail", Vector3.new(0.05, 0.05, 0.5), CFrame.new(-0.22, spoolY + 0.05, -1.02) * CFrame.Angles(0, 0, math.rad(-30)), st.metal, M.Metal)
		-- crank
		newPart(ctx, "CrankArm", Vector3.new(0.22, 0.06, 0.06), CFrame.new(0.26, -0.62, -0.7), st.metal, st.metalMat)
		newPart(ctx, "CrankArm", Vector3.new(0.06, 0.34, 0.06), CFrame.new(0.37, -0.76, -0.7), st.metal, st.metalMat)
		ball(ctx, "CrankKnob", 0.17, 0.44, -0.93, -0.7, st.cap)
		spoolZ = -1.23
	elseif st.reel == "fly" then
		spoolY, spoolZ = -0.55, 0.62
		newPart(ctx, "ReelFoot", Vector3.new(0.08, 0.2, 0.3), CFrame.new(0, -0.22, 0.62), st.metal, st.metalMat)
		disc(ctx, "FlyFrame", 0.26, 0.82, 0, spoolY, 0.62, st.metal, st.metalMat)
		disc(ctx, "FlyLine", 0.2, 0.7, 0, spoolY, 0.62, st.line, M.Fabric)
		disc(ctx, "FlyFace", 0.28, 0.5, 0, spoolY, 0.62, st.spool, M.SmoothPlastic)
		for a = 0, 2 do
			local ang = math.rad(a * 120)
			ball(ctx, "Port", 0.12, 0.15, spoolY + math.cos(ang) * 0.17, 0.62 + math.sin(ang) * 0.17, st.cap)
		end
		newPart(ctx, "FlyHandle", Vector3.new(0.22, 0.09, 0.09), CFrame.new(0.24, spoolY + 0.22, 0.62), st.cap, M.SmoothPlastic)
	else -- "big": conventional trolling reel
		spoolY = -0.68
		newPart(ctx, "ReelFoot", Vector3.new(0.1, 0.36, 0.5), CFrame.new(0, -0.3, -0.75), st.metal, st.metalMat)
		disc(ctx, "SidePlate", 0.1, 0.78, -0.3, spoolY, -0.75, st.metal, st.metalMat)
		disc(ctx, "SidePlate", 0.1, 0.78, 0.3, spoolY, -0.75, st.metal, st.metalMat)
		disc(ctx, "BigSpool", 0.5, 0.64, 0, spoolY, -0.75, st.line, M.Fabric)
		for _, oy in { -0.3, 0.3 } do
			newPart(ctx, "Pillar", Vector3.new(0.6, 0.06, 0.06), CFrame.new(0, spoolY + oy, -0.75 + (if oy > 0 then -0.25 else 0.25)), st.spool, M.Neon)
		end
		disc(ctx, "Drag", 0.12, 0.3, 0.4, spoolY - 0.1, -0.6, st.spool, if st.wrapNeon then M.Neon else M.SmoothPlastic)
		newPart(ctx, "Lever", Vector3.new(0.06, 0.4, 0.08), CFrame.new(0.4, spoolY + 0.2, -0.85) * CFrame.Angles(math.rad(-30), 0, 0), st.metal, st.metalMat)
		newPart(ctx, "CrankArm", Vector3.new(0.06, 0.4, 0.08), CFrame.new(0.42, spoolY - 0.2, -0.95), st.metal, st.metalMat)
		ball(ctx, "CrankKnob", 0.22, 0.5, spoolY - 0.4, -0.95, st.cap)
		spoolZ = -1.1
	end

	ornaments(ctx, rodId, st, spoolY)

	-- line guides: rings sit on the straight line from the spool to the tip
	local n = st.guides
	for g = 1, n do
		local t = g / (n + 1)
		local gz = BLANK_START + (TIP_Z - BLANK_START) * (0.12 + 0.88 * t)
		local lineT = (spoolZ - gz) / (spoolZ - TIP_Z)
		local gy = spoolY + (tipY - spoolY) * lineT
		local blankDia = (if gz > -4.1 then 0.21 elseif gz > -6.3 then 0.16 else 0.11) * k
		local ringDia = math.max(0.15, (0.5 - 0.32 * t) * math.min(k, 1.2))
		local top = -blankDia / 2 + (if st.crooked then -0.06 * t else 0)
		local bottom = gy + ringDia / 2
		if top - bottom > 0.02 then
			newPart(ctx, "GuideFoot", Vector3.new(0.045, top - bottom, 0.05), CFrame.new(0, (top + bottom) / 2, gz), st.metal, M.Metal)
		end
		tube(ctx, "GuideRing", 0.045, ringDia, 0, gy, gz, st.metal, M.Metal)
		tube(ctx, "GuideHole", 0.06, ringDia * 0.62, 0, gy, gz, Color3.fromRGB(25, 25, 30), M.SmoothPlastic)
		-- thread wrap where the guide sits on the blank
		tube(ctx, "GuideWrap", 0.16, blankDia + 0.05, 0, if st.crooked then -0.06 * t else 0, gz, if st.tape then Color3.fromRGB(150, 150, 150) else st.wrap, if st.wrapNeon then M.Neon else M.Fabric)
	end

	-- tip top (the fishing line attaches here)
	local tip = ball(ctx, "Tip", 0.17 * math.max(k, 1), 0, tipY, TIP_Z, st.tip, if st.tipNeon then M.Neon else M.SmoothPlastic)
	if st.trident then
		-- Sea King's Trident: a gold crossbar with three spear prongs past the tip
		local gold, goldMat = st.metal, st.metalMat
		local barZ = TIP_Z + 0.12
		tube(ctx, "TridentCollar", 0.22, 0.2, 0, tipY, barZ + 0.12, gold, goldMat)
		newPart(ctx, "TridentBar", Vector3.new(1.0, 0.11, 0.14), CFrame.new(0, tipY, barZ), gold, goldMat)
		for _, sx in { -0.45, 0.45 } do
			ball(ctx, "TridentBarEnd", 0.16, sx, tipY, barZ, gold, goldMat)
		end
		for _, p in { { 0, 1.05 }, { -0.45, 0.8 }, { 0.45, 0.8 } } do
			local px, pl = p[1], p[2]
			newPart(ctx, "TridentProng", Vector3.new(0.09, 0.09, pl), CFrame.new(px, tipY, barZ - pl / 2), gold, goldMat)
			-- flat diamond spearhead (with barbs) at the end of each prong
			newPart(ctx, "TridentHead", Vector3.new(0.2, 0.06, 0.2), CFrame.new(px, tipY, barZ - pl - 0.05) * CFrame.Angles(0, math.rad(45), 0), st.tip, if st.tipNeon then M.Neon else goldMat)
		end
	end

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "TipAttachment"
	tipAtt.Parent = tip

	-- the line running along the rod from the reel to the tip
	local spoolAtt = Instance.new("Attachment")
	spoolAtt.Name = "SpoolAttachment"
	spoolAtt.Parent = handle
	spoolAtt.Position = Vector3.new(0, spoolY + (if st.reel == "fly" then -0.35 else 0.2), spoolZ)
	local rodLine = Instance.new("Beam")
	rodLine.Name = "RodLine"
	rodLine.Attachment0 = spoolAtt
	rodLine.Attachment1 = tipAtt
	rodLine.Width0 = 0.03
	rodLine.Width1 = 0.03
	rodLine.FaceCamera = true
	rodLine.Color = ColorSequence.new(st.line)
	rodLine.LightEmission = if st.tipNeon then 0.6 else 0
	rodLine.Parent = handle

	-- effects on the top rods
	if st.sparkle then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Sparkle"
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(st.sparkle)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		pe.Lifetime = NumberRange.new(0.5, 0.9)
		pe.Rate = 8
		pe.Speed = NumberRange.new(0.3, 0.8)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Parent = tip
	end
	if st.bubbles then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Bubbles"
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(Color3.fromRGB(190, 250, 255))
		pe.LightEmission = 0.6
		pe.Transparency = NumberSequence.new(0.3, 1)
		pe.Size = NumberSequence.new(0.18, 0.3)
		pe.Lifetime = NumberRange.new(0.8, 1.2)
		pe.Rate = 5
		pe.Speed = NumberRange.new(0.6, 1.2)
		pe.Acceleration = Vector3.new(0, 1.5, 0)
		pe.Parent = tip
	end
	if st.light then
		local l = Instance.new("PointLight")
		l.Color = st.light
		l.Range = 6
		l.Brightness = 1.2
		l.Parent = tip
	end

	-- weld everything to the handle
	for _, p in ctx.parts do
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
	end
	return handle, tip, ctx.parts
end

-- A loose model of the rod (for menus and the rod rack). Anchored, PrimaryPart = Handle.
function RodModels.BuildModel(rodId: string, skinId: string?): Model
	local m = Instance.new("Model")
	local rod = GameConfig.RodById[rodId]
	m.Name = if rod then rod.Name else rodId
	local handle, _, parts = RodModels.BuildInto(m, rodId, nil, skinId)
	handle.Anchored = true
	for _, p in parts do
		p.Anchored = true
	end
	m.PrimaryPart = handle
	return m
end

return RodModels
