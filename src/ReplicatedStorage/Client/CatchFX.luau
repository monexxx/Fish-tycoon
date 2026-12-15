--!strict
-- CatchFX: effect HOOKS for the catch cinematic (owned by vfx-artist).
-- CatchCinematic calls these at the right moments; they are cheap placeholders for now.
--
-- Contract for every hook:
--   * runs on EVERY client for the pose hooks (Common/Glow/Rays/Fanfare/GoldBeam/Confetti/
--     Shockwave/Poof), only on the catcher's client for WaterSwell/Burst/MythicBanner.
--   * may return a cleanup function; the cinematic calls it when the sequence ends or is skipped.
--   * anything parented to `fish` is destroyed with the fish automatically.
--   * errors are caught (pcall) by the caller, so a bad effect never breaks the cinematic.
--   * keep it phone friendly: few parts, low particle rates, no shadows.
--
-- Keyframes: 1 Tug -> 2 Yank -> 3 Show (hold) -> 4 Stow. "show" = the showcase pose starts.
--   Splash(pos: Vector3, color: Color3)               all tiers (not mythic), Tug starts: fish thrashes at the bobber
--   Common(char: Model, fish: Model)                  tier 1-2, show
--   Glow(fish: Model, color: Color3)                  tier 2+, Yank starts (mythic: at Burst)
--   Rays(fish: Model, color: Color3)                  tier 3+, Yank starts (mythic: at Burst)
--   Fanfare(char: Model, tier: number)                tier 4+, show
--   GoldBeam(char: Model)                             tier 5+, show
--   Confetti(char: Model)                             tier 4+, show
--   WaterSwell(pos: Vector3, color: Color3, t: number) mythic, water build-up lasting t seconds
--   Burst(pos: Vector3, color: Color3)                mythic, fish breaks the surface
--   Shockwave(pos: Vector3, color: Color3)            mythic, show (pos = feet)
--   MythicBanner(name: string, weight: number)        mythic, show, catcher's screen only
--   Poof(pos: Vector3, color: Color3)                 all tiers, Stow: fish vanishes into the pocket

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UIKit = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("UIKit"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))

local CatchFX = {}

local SHINE = "rbxasset://textures/particles/sparkles_main.dds"

-- Local-only folder for loose effect parts (not replicated, ignored by raycasts).
function CatchFX.Folder(): Folder
	local f = workspace:FindFirstChild("CatchFXLocal") :: Folder?
	if not f then
		local nf = Instance.new("Folder")
		nf.Name = "CatchFXLocal"
		nf.Parent = workspace
		f = nf
	end
	return f :: Folder
end

local function anchorAt(pos: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Parent = CatchFX.Folder()
	return p
end

local function sparkles(parent: Instance, color: Color3, size: number, speed: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SHINE
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.2))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = parent
	return e
end

local function rootOf(char: Model): BasePart?
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isMe(char: Model): boolean
	return Players.LocalPlayer.Character == char
end

---------------------------------------------------------------------
-- VFX library (ReplicatedStorage.VFXLibrary, no scripts): textures + emitters/beams cloned at runtime
---------------------------------------------------------------------
local LIB = ReplicatedStorage:FindFirstChild("VFXLibrary")
local function id(n: number): string
	return "rbxassetid://" .. n
end
local TEX = {
	star = id(1084970835), -- Loose "star thing"
	rays = id(1084975295), -- Loose "light rays"
	ray = id(1053548563), -- Loose "light ray"
	flare = id(14684195806), -- Loose "flare"
	flareSoft = id(867619398),
	glow = id(4509687978), -- Loose "glow"
	burst = id(6490035152), -- Loose "burst"
	burst2 = id(9573351641), -- Loose "burst 2"
	lightRing = id(8271495905), -- Loose "light ring"
	ltRing1 = id(7150933366), -- Loose "lightning ring"
	ltRing2 = id(7150932717), -- "lightning ring 2"
	ltRing3 = id(6900421398), -- "lightning ring 3"
	vortex = id(6700005265), -- Loose "vortex"
	spinny = id(917189380), -- Loose "spinny thing"
	wave = id(1084952073), -- ring wave (Loose sparkle packs)
	shock = id(14412529554), -- Loose "Shockwave" emitter
}

-- find a library emitter/beam by name (+ texture fragment), cache the template, return a clone
local libCache: { [string]: Instance | false } = {}
local function lib(folder: string, name: string, texFrag: string?): any
	local key = folder .. "/" .. name .. "/" .. (texFrag or "")
	local hit = libCache[key]
	if hit == nil then
		hit = false
		local f = LIB and LIB:FindFirstChild(folder)
		if f then
			for _, d in f:GetDescendants() do
				if d.Name == name and (d:IsA("ParticleEmitter") or d:IsA("Beam")) and (not texFrag or string.find((d :: any).Texture, texFrag, 1, true)) then
					hit = d
					break
				end
			end
		end
		libCache[key] = hit
	end
	return if hit then (hit :: Instance):Clone() else nil
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end
local FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.3), NumberSequenceKeypoint.new(1, 1) })

-- emitter from a library template (fallback: plain emitter), recoloured and configured for bursts
local function emitter(parent: Instance, template: any, props: { [string]: any }): ParticleEmitter
	local e: any = template or Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.LockedToPart = false
	e.Drag = 0
	e.Acceleration = Vector3.zero
	for k, v in props do
		e[k] = v
	end
	e.Parent = parent
	return e
end

local function burst(parent: Instance, n: number, props: { [string]: any }, template: any?): ParticleEmitter
	local e = emitter(parent, template, props)
	e:Emit(n)
	return e
end

-- flat ring particle lying on the ground/water
local function flatRing(parent: Instance, tex: string, color: Color3, s0: number, s1: number, life: number, n: number, template: any?): ParticleEmitter
	return burst(parent, n, {
		Texture = tex,
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		EmissionDirection = Enum.NormalId.Top,
		Speed = NumberRange.new(0.01),
		SpreadAngle = Vector2.zero,
		Size = seq(s0, s1),
		Transparency = FADE,
		Lifetime = NumberRange.new(life),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
		ZOffset = 0.5,
		FlipbookLayout = Enum.ParticleFlipbookLayout.None,
	}, template)
end

local function light(parent: Instance, color: Color3, range: number, bright: number, fade: number?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = bright
	l.Shadows = false
	l.Parent = parent
	if fade then
		TweenService:Create(l, TweenInfo.new(fade, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
	end
	return l
end

local function feetOf(char: Model, root: BasePart): Vector3
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hip = if hum then hum.HipHeight else 2
	return root.Position - Vector3.new(0, root.Size.Y * 0.5 + hip - 0.15, 0)
end

-- tier from the rarity colour (hooks without a tier argument scale with it)
local PALETTE = { "B0B4BE", "55D65A", "409CFF", "B05CFF", "FFC428", "FF3C50" }
local function tierOf(color: Color3): number
	local best, bd = 1, math.huge
	for i, hex in PALETTE do
		local c = Color3.fromHex(hex)
		local d = math.abs(c.R - color.R) + math.abs(c.G - color.G) + math.abs(c.B - color.B)
		if d < bd then
			best, bd = i, d
		end
	end
	return best
end

local function bright(color: Color3, k: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), k)
end

-- camera-facing billboard image (glows, rays, flares)
local function billboard(adornee: BasePart, size: number, tex: string, color: Color3, transp: number, zBack: number?): (BillboardGui, ImageLabel)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(size, 0, size, 0)
	bb.LightInfluence = 0
	bb.Brightness = 2
	bb.Adornee = adornee
	if zBack then
		bb.StudsOffsetWorldSpace = Vector3.zero
		bb.StudsOffset = Vector3.new(0, 0, -zBack)
	end
	bb.Parent = CatchFX.Folder()
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Image = tex
	img.ImageColor3 = color
	img.ImageTransparency = transp
	img.Parent = bb
	return bb, img
end

local function spin(img: GuiObject, period: number, dir: number)
	TweenService:Create(img, TweenInfo.new(period, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 * dir }):Play()
end

-- the library textures are black-backed (made for additive blending), so glows/rays/flares are
-- single long-lived particles locked to a part (LightEmission 1) instead of BillboardGuis/Decals
local function sprite(part: BasePart, tex: string, color: Color3, size: number, life: number, opts: { [string]: any }?): ParticleEmitter
	local tr = (opts and opts.Alpha) or 0.1
	local props: { [string]: any } = {
		Texture = tex,
		Color = ColorSequence.new(color),
		LightEmission = 1,
		LightInfluence = 0,
		LockedToPart = true,
		Speed = NumberRange.new(0),
		Lifetime = NumberRange.new(life),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new((opts and opts.Spin) or 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.2), NumberSequenceKeypoint.new(math.min(0.12, 0.35 / life), size), NumberSequenceKeypoint.new(1, size * ((opts and opts.End) or 1)) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(math.min(0.08, 0.2 / life), tr), NumberSequenceKeypoint.new(0.8, tr), NumberSequenceKeypoint.new(1, 1) }),
		ZOffset = (opts and opts.Z) or 0,
	}
	local e = emitter(part, nil, props)
	e.LockedToPart = true
	if opts and opts.Flat then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		e.EmissionDirection = Enum.NormalId.Top
		e.Speed = NumberRange.new(0.001)
	end
	e:Emit(1)
	return e
end

-- one-shot screen flash on the catcher's screen
local function screenFlash(color: Color3, alpha: number, time: number)
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "CatchFlashFX"
	g.IgnoreGuiInset = true
	g.DisplayOrder = 28
	g.ResetOnSpawn = false
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = alpha
	f.Parent = g
	g.Parent = pg
	TweenService:Create(f, TweenInfo.new(time, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
	Debris:AddItem(g, time + 0.05)
end

local function destroyAll(list: { Instance }): () -> ()
	return function()
		for _, i in list do
			i:Destroy()
		end
	end
end

-- expanding ground ring (shared by GoldBeam / Shockwave)
local function groundRing(pos: Vector3, color: Color3, size: number): Part
	local holder = anchorAt(pos + Vector3.new(0, 0.3, 0))
	flatRing(holder, TEX.shock, color, 2, size, 0.8, 1, lib("Loose", "Shockwave"))
	flatRing(holder, TEX.lightRing, bright(color, 0.3), 1, size * 0.7, 0.6, 1)
	burst(holder, 18, {
		Texture = TEX.star,
		Color = ColorSequence.new(bright(color, 0.4)),
		LightEmission = 1,
		Size = seq(0.5, 0),
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(size * 0.6, size * 0.9),
		SpreadAngle = Vector2.new(5, 180),
		EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	}, lib("Loose", "Sparkles", "1053546634"))
	-- hm: sparkles spread sideways along the ground
	Debris:AddItem(holder, 1.2)
	return holder
end

---------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------
function CatchFX.Splash(pos: Vector3, color: Color3): (() -> ())?
	local holder = anchorAt(pos + Vector3.new(0, 0.2, 0))
	local water = Color3.fromRGB(215, 245, 255)
	burst(holder, 16, {
		Texture = SHINE,
		Color = ColorSequence.new(water),
		LightEmission = 0.6,
		Size = seq(0.45, 0.1),
		Lifetime = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(5, 10),
		SpreadAngle = Vector2.new(30, 30),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -30, 0),
	})
	flatRing(holder, TEX.wave, water, 0.5, 5, 0.6, 2, lib("Loose", "Wave", "1084952073"))
	burst(holder, 5, {
		Texture = TEX.star,
		Color = ColorSequence.new(bright(color, 0.5)),
		LightEmission = 1,
		Size = seq(0.5, 0),
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(60, 60),
		EmissionDirection = Enum.NormalId.Top,
	}, lib("Loose", "Sparkles", "1053546634"))
	Debris:AddItem(holder, 1.2)
	return function()
		holder:Destroy()
	end
end

function CatchFX.Common(char: Model, fish: Model): (() -> ())?
	local core = fish.PrimaryPart
	if not core then
		return nil
	end
	burst(core, 10, {
		Texture = TEX.star,
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		LightEmission = 1,
		Size = seq(0.45, 0),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(180, 180),
	}, lib("Loose", "Sparkles", "1053546634"))
	burst(core, 1, {
		Texture = TEX.flareSoft,
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		LightEmission = 1,
		Size = seq(1, 3),
		Transparency = seq(0.3, 1),
		Lifetime = NumberRange.new(0.35),
		Speed = NumberRange.new(0),
	}, lib("Loose", "Flare", "867619398"))
	return nil
end

function CatchFX.Glow(fish: Model, color: Color3): (() -> ())?
	local core = fish.PrimaryPart
	if not core then
		return nil
	end
	local tier = tierOf(color)
	local made: { Instance } = {}
	table.insert(made, light(core, color, 8 + tier * 1.5, 0.8 + tier * 0.2))
	local hl = Instance.new("Highlight")
	hl.FillColor = color
	hl.FillTransparency = 0.75
	hl.OutlineColor = bright(color, 0.4)
	hl.OutlineTransparency = 0.2
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = fish
	hl.Parent = fish
	table.insert(made, hl)
	local ext = fish:GetExtentsSize().Magnitude
	table.insert(made, sprite(core, TEX.glow, color, ext * (1.3 + tier * 0.12), 5, { Alpha = 0.5, Z = -ext * 0.5 }))
	local e = emitter(core, lib("Loose", "Sparkles", "1053546634"), {
		Texture = TEX.star,
		Color = ColorSequence.new(bright(color, 0.3)),
		LightEmission = 1,
		Size = seq(0.35, 0),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
	})
	e.Rate = 4 + tier * 2
	e.Enabled = true
	table.insert(made, e)
	return destroyAll(made)
end

function CatchFX.Rays(fish: Model, color: Color3): (() -> ())?
	local core = fish.PrimaryPart
	if not core then
		return nil
	end
	local tier = tierOf(color)
	local ext = fish:GetExtentsSize().Magnitude
	local size = ext * (if tier >= 5 then 2.8 elseif tier == 4 then 2.3 else 1.8)
	local made: { Instance } = {}
	local c = color
	table.insert(made, sprite(core, TEX.rays, c, size, 5, { Alpha = 0.05, Spin = 50, Z = -ext * 0.7 }))
	table.insert(made, sprite(core, TEX.ray, c, size * 0.8, 5, { Alpha = 0.25, Spin = -80, Z = -ext * 0.75 }))
	if tier >= 4 then
		table.insert(made, sprite(core, TEX.spinny, c, size * 0.55, 5, { Alpha = 0.4, Spin = 140, Z = -ext * 0.8 }))
	end
	-- sparkle burst
	burst(core, 12 + tier * 4, {
		Texture = TEX.star,
		Color = ColorSequence.new(bright(color, 0.35)),
		LightEmission = 1,
		Size = seq(0.6, 0),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(6, 12),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
	}, lib("Loose", "Circles", "1084982817"))
	return destroyAll(made)
end

-- Epic+ aura: the RNG-Aura-01 rig (floor rings + light pillars) grafted onto the player for the showcase
local function graftAura(char: Model, color: Color3, dur: number): (() -> ())?
	local root = rootOf(char)
	local auras = LIB and LIB:FindFirstChild("Auras")
	local src = auras and auras:FindFirstChild("RNG-Aura-01")
	local hrp = src and src:FindFirstChild("HumanoidRootPart")
	if not root or not hrp then
		return nil
	end
	local copy = hrp:Clone() -- clone the whole part so beam attachment refs stay inside the copy
	local moved: { Instance } = {}
	for _, a in copy:GetChildren() do
		if a:IsA("Attachment") and a.Name ~= "RootAttachment" then
			for _, d in a:GetDescendants() do
				if d:IsA("ParticleEmitter") then
					d.Color = ColorSequence.new(color)
					d.Enabled = true
				elseif d:IsA("Beam") then
					d.Color = ColorSequence.new(bright(color, 0.2))
					d.Enabled = true
				end
			end
			a.Parent = root
			table.insert(moved, a)
		end
	end
	copy:Destroy()
	local off = false
	local function stop()
		if off then
			return
		end
		off = true
		for _, a in moved do
			for _, d in a:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("Beam") then
					(d :: any).Enabled = false
				end
			end
			Debris:AddItem(a, 1)
		end
	end
	task.delay(dur, stop)
	for _, a in moved do
		Debris:AddItem(a, dur + 1.2)
	end
	return function()
		stop()
		for _, a in moved do
			a:Destroy()
		end
	end
end

function CatchFX.Fanfare(char: Model, tier: number): (() -> ())?
	local root = rootOf(char)
	if isMe(char) then
		UIKit.Play("Rare", 0.6 + tier * 0.05)
	end
	if not root then
		return nil
	end
	local color = if tier >= 6 then Color3.fromHex("FF3C50") elseif tier == 5 then Color3.fromHex("FFC428") else Color3.fromHex("B05CFF")
	local holder = anchorAt(root.Position + Vector3.new(0, 1, 0))
	burst(holder, 1, {
		Texture = TEX.burst,
		Color = ColorSequence.new(bright(color, 0.25)),
		LightEmission = 1,
		Size = seq(2, 10 + tier),
		Transparency = seq(0, 1),
		Lifetime = NumberRange.new(0.45),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(0, 360),
	})
	burst(holder, 2, {
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = seq(5, 9),
		Lifetime = NumberRange.new(0.25),
		Speed = NumberRange.new(0),
	}, lib("Loose", "Flash", "11372587580")) -- library flipbook flash
	burst(holder, 20 + tier * 4, {
		Texture = TEX.star,
		Color = ColorSequence.new(bright(color, 0.35)),
		LightEmission = 1,
		Size = seq(0.7, 0),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
	}, lib("Loose", "Sparkles", "1053546634"))
	light(holder, color, 14, 2, 0.8)
	Debris:AddItem(holder, 1.3)
	local auraOff = graftAura(char, color, 2.4)
	return function()
		holder:Destroy()
		if auraOff then
			auraOff()
		end
	end
end

function CatchFX.GoldBeam(char: Model): (() -> ())?
	local root = rootOf(char)
	if not root then
		return nil
	end
	local gold = Color3.fromHex("FFC428")
	local feet = feetOf(char, root)
	local made: { Instance } = {}
	local sky = anchorAt(feet + Vector3.new(0, 70, 0))
	local ground = anchorAt(feet + Vector3.new(0, 0.2, 0))
	table.insert(made, sky)
	table.insert(made, ground)
	local a0 = Instance.new("Attachment")
	a0.Parent = sky
	local a1 = Instance.new("Attachment")
	a1.Parent = ground
	local beams: { Beam } = {}
	local function addBeam(template: any, tex: string?, w: number, tr: number, speed: number)
		local b: any = template or Instance.new("Beam")
		if tex then
			b.Texture = tex
		end
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(bright(gold, 0.15))
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Segments = 1
		b.Width0 = w
		b.Width1 = w
		b.TextureSpeed = speed
		b.Transparency = NumberSequence.new(tr)
		b.Enabled = true
		b.Parent = sky
		table.insert(beams, b)
	end
	addBeam(lib("Auras", "Beam", "17087518099"), nil, 5, 0.1, 1.5) -- RNG-Aura-03 pillar beam
	addBeam(nil, TEX.glow, 9, 0.7, 0)
	-- falling golden sparkles inside the beam
	local fall = emitter(anchorAt(feet + Vector3.new(0, 16, 0)), lib("Loose", "Sparkles_Beam"), {
		Texture = TEX.star,
		Color = ColorSequence.new(bright(gold, 0.3)),
		LightEmission = 1,
		Size = seq(0.6, 0.2),
		Lifetime = NumberRange.new(0.8, 1.1),
		Speed = NumberRange.new(12, 18),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(8, 8),
	})
	fall.Rate = 22
	fall.Enabled = true
	table.insert(made, fall.Parent :: Instance)
	-- lens flare / glow on the player
	local head = char:FindFirstChild("Head") :: BasePart?
	if head then
		table.insert(made, sprite(head, TEX.flare, gold, 8, 1.6, { Alpha = 0.35, Spin = 40, Z = -2, End = 0.5 }))
	end
	light(ground, gold, 16, 1.5, 2.4)
	groundRing(feet, gold, 22)
	-- beam fades out over the showcase
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local p = (os.clock() - t0) / 2.4
		if p >= 1 or not sky.Parent then
			conn:Disconnect()
			fall.Enabled = false
			for _, b in beams do
				b.Enabled = false
			end
			return
		end
		local f = if p < 0.15 then 1 - p / 0.15 else math.max(0, (p - 0.6) / 0.4)
		for i, b in beams do
			b.Transparency = NumberSequence.new(math.clamp((if i == 1 then 0.2 else 0.7) + f * 0.9, 0, 1))
			if i == 1 then
				b.Width0 = 5 * (1 - f * 0.7)
				b.Width1 = b.Width0
			end
		end
	end)
	for _, i in made do
		Debris:AddItem(i, 3.2)
	end
	return function()
		conn:Disconnect()
		for _, i in made do
			i:Destroy()
		end
	end
end

function CatchFX.Confetti(char: Model): (() -> ())?
	local root = rootOf(char)
	if not root then
		return nil
	end
	local holder = anchorAt(root.Position + Vector3.new(0, 4, 0))
	local cols = { "FF5A5A", "5AC8FF", "FFE65A", "7CFF6A", "FF7AE0", "B05CFF" }
	for i = 1, 2 do
		local seqKp = {}
		for j, h in cols do
			local c = Color3.fromHex(h)
			table.insert(seqKp, ColorSequenceKeypoint.new((j - 1) / (#cols - 1), c))
		end
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Color = ColorSequence.new(seqKp)
		e.LightEmission = 0.3
		e.Size = NumberSequence.new(0.22 + i * 0.04)
		e.Squash = NumberSequence.new(0.6)
		e.Lifetime = NumberRange.new(1.4, 2)
		e.Speed = NumberRange.new(14, 22)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Acceleration = Vector3.new(0, -22, 0)
		e.Drag = 1.2
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-300, 300)
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = 0
		e.Parent = holder
		e:Emit(28)
	end
	Debris:AddItem(holder, 2.2)
	return function()
		holder:Destroy()
	end
end

function CatchFX.WaterSwell(pos: Vector3, color: Color3, t: number): (() -> ())?
	local made: { Instance } = {}
	-- swirling whirlpool lying on the water: vortex + spinny decals on an invisible disc
	local disc = anchorAt(pos + Vector3.new(0, 0.15, 0))
	disc.Size = Vector3.new(2, 0.05, 2)
	table.insert(made, disc)
	-- flat spinning vortex sprites that grow over the build-up
	for i, tex in { TEX.vortex, TEX.spinny, TEX.glow } do
		local e = emitter(disc, nil, {
			Texture = tex,
			Color = ColorSequence.new(bright(color, if i == 2 then 0.2 else 0)),
			LightEmission = 1,
			LockedToPart = true,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(0.001),
			Lifetime = NumberRange.new(t + 0.15),
			RotSpeed = NumberRange.new(if i == 1 then -260 elseif i == 2 then 380 else 0),
			Size = seq(3, if i == 3 then 22 else 17),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.85, if i == 3 then 0.65 else 0.25), NumberSequenceKeypoint.new(1, 1) }),
		})
		e.LockedToPart = true
		e:Emit(1)
	end
	local glow = light(disc, color, 8, 1)
	-- rising bubbles + glow motes
	local center = anchorAt(pos)
	table.insert(made, center)
	local bubbles = emitter(center, nil, {
		Texture = SHINE,
		Color = ColorSequence.new(Color3.fromRGB(210, 245, 255)),
		LightEmission = 0.8,
		Shape = Enum.ParticleEmitterShape.Cylinder,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Size = seq(0.35, 0.1),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(4, 9),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(15, 15),
	})
	local motes = emitter(center, lib("Loose", "Dots 2"), {
		Color = ColorSequence.new(bright(color, 0.3)),
		LightEmission = 1,
		Size = seq(0.3, 0),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(3, 7),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(30, 30),
		Acceleration = Vector3.new(0, 4, 0),
	})
	-- spiralling column (library "Twirl")
	local twirl = emitter(center, lib("Loose", "Twirl"), {
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = seq(3, 6),
		Transparency = seq(0.55, 1),
		Lifetime = NumberRange.new(0.5, 0.7),
		Speed = NumberRange.new(4),
		EmissionDirection = Enum.NormalId.Top,
		RotSpeed = NumberRange.new(200, 300),
	})
	-- lightning rings crackling on the surface
	local rings: { ParticleEmitter } = {}
	for _, tex in { TEX.ltRing1, TEX.ltRing2, TEX.ltRing3 } do
		local r = flatRing(center, tex, bright(color, 0.25), 3, 9, 0.3, 0)
		table.insert(rings, r)
	end
	local t0 = os.clock()
	local angle = 0
	local nextRing = 0
	local ri = 1
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		local el = os.clock() - t0
		local p = math.clamp(el / t, 0, 1)
		if el > t + 0.3 or not disc.Parent then
			conn:Disconnect()
			return
		end
		angle += dt * (1.5 + p * 6)
		disc.CFrame = CFrame.new(pos + Vector3.new(0, 0.15 + p * 0.6, 0))
		glow.Brightness = 0.5 + p * 1.5
		glow.Range = 8 + p * 12
		bubbles.Rate = 15 + p * 45
		bubbles.Enabled = true
		motes.Rate = 8 + p * 22
		motes.Enabled = true
		twirl.Rate = if p > 0.3 then 4 + p * 6 else 0
		twirl.Enabled = p > 0.3
		center.CFrame = CFrame.new(pos + Vector3.new(0, p * 0.6, 0))
		if p > 0.25 and el >= nextRing then
			nextRing = el + (0.35 - p * 0.22)
			rings[ri]:Emit(1)
			ri = ri % #rings + 1
		end
		if p >= 1 then
			bubbles.Enabled = false
			motes.Enabled = false
			twirl.Enabled = false
		end
	end)
	for _, i in made do
		Debris:AddItem(i, t + 1.2)
	end
	return function()
		conn:Disconnect()
		for _, i in made do
			i:Destroy()
		end
	end
end

function CatchFX.Burst(pos: Vector3, color: Color3): (() -> ())?
	local holder = anchorAt(pos + Vector3.new(0, 0.5, 0))
	local hot = bright(color, 0.15)
	-- core explosion of light
	burst(holder, 1, {
		Texture = TEX.burst,
		Color = ColorSequence.new(hot),
		LightEmission = 1,
		Size = seq(4, 34),
		Transparency = seq(0, 1),
		Lifetime = NumberRange.new(0.55),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(0, 360),
		ZOffset = 2,
	})
	burst(holder, 1, {
		Texture = TEX.burst2,
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		LightEmission = 1,
		Size = seq(2, 20),
		Transparency = seq(0, 1),
		Lifetime = NumberRange.new(0.35),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(0, 360),
		ZOffset = 3,
	})
	burst(holder, 2, {
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = seq(14, 22),
		Lifetime = NumberRange.new(0.3),
		Speed = NumberRange.new(0),
	}, lib("Loose", "Flash", "11372606236")) -- library flipbook flash
	-- light rays exploding outwards (library ray pack)
	burst(holder, 3, {
		Color = ColorSequence.new(hot),
		LightEmission = 1,
		Size = seq(4, 26),
		Transparency = seq(0.1, 1),
		Lifetime = NumberRange.new(0.8),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
	}, lib("Loose", "Rays", "1084975295"))
	-- sparks
	burst(holder, 40, {
		Color = ColorSequence.new(hot),
		LightEmission = 1,
		Size = seq(1.2, 0),
		Lifetime = NumberRange.new(0.3, 0.6),
		Speed = NumberRange.new(40, 70),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 5,
	}, lib("Loose", "Spark"))
	-- water column
	burst(holder, 40, {
		Texture = SHINE,
		Color = ColorSequence.new(Color3.fromRGB(215, 245, 255)),
		LightEmission = 0.6,
		Size = seq(0.9, 0.2),
		Lifetime = NumberRange.new(0.6, 1.1),
		Speed = NumberRange.new(14, 26),
		SpreadAngle = Vector2.new(25, 25),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -35, 0),
	})
	flatRing(holder, TEX.shock, color, 4, 34, 0.8, 1, lib("Loose", "Shockwave"))
	flatRing(holder, TEX.ltRing2, hot, 3, 22, 0.45, 1)
	light(holder, color, 30, 3, 0.7)
	screenFlash(Color3.new(1, 1, 1), 0.4, 0.35)
	UIKit.Play("Splash", 0.9, 0.8)
	UIKit.Play("Rare", 0.7, 0.5)
	Debris:AddItem(holder, 1.6)
	return function()
		holder:Destroy()
	end
end

function CatchFX.Shockwave(pos: Vector3, color: Color3): (() -> ())?
	local ring = groundRing(pos, color, 38)
	flatRing(ring, TEX.ltRing3, bright(color, 0.3), 2, 26, 0.5, 1)
	local holder = anchorAt(pos + Vector3.new(0, 2.5, 0))
	burst(holder, 1, {
		Texture = TEX.flare,
		Color = ColorSequence.new(bright(color, 0.3)),
		LightEmission = 1,
		Size = seq(3, 14),
		Transparency = seq(0, 1),
		Lifetime = NumberRange.new(0.5),
		Speed = NumberRange.new(0),
	})
	light(holder, color, 22, 2.5, 0.8)
	Debris:AddItem(holder, 1)
	return function()
		ring:Destroy()
		holder:Destroy()
	end
end

function CatchFX.MythicBanner(name: string, weight: number): (() -> ())?
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local red = Color3.fromHex("FF3C50")
	local gui = Instance.new("ScreenGui")
	gui.Name = "MythicBannerFX"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30
	gui.ResetOnSpawn = false
	-- centre-low block: under the server Announce banner (top) and above the bottom speech bubble
	local box = Instance.new("Frame")
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(0.62, 0.15)
	box.Parent = gui
	local lim = Instance.new("UISizeConstraint")
	lim.MaxSize = Vector2.new(720, 130)
	lim.Parent = box
	-- soft red glow band behind the text (UI images cannot blend additively, so a gradient frame)
	local rays = Instance.new("Frame")
	rays.BorderSizePixel = 0
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromScale(1.15, 1.25)
	rays.BackgroundColor3 = red
	rays.BackgroundTransparency = 0.55
	rays.Parent = box
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = rays
	local rg = Instance.new("UIGradient")
	rg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
	rg.Parent = rays
	local title = UIKit.Label(box, "✨ MYTHIC ✨", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.33), Size = UDim2.fromScale(1, 0.66) })
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 110)),
		ColorSequenceKeypoint.new(0.42, Color3.fromRGB(255, 120, 60)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 230)),
		ColorSequenceKeypoint.new(0.58, Color3.fromRGB(255, 200, 70)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 60, 255)),
	})
	grad.Offset = Vector2.new(-1, 0)
	grad.Parent = title
	TweenService:Create(grad, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 0.25), { Offset = Vector2.new(1, 0) }):Play()
	local sub = UIKit.Label(box, name .. "  •  " .. FishLogic.FormatWeight(weight), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.85), Size = UDim2.fromScale(0.8, 0.3), TextColor3 = Color3.fromRGB(255, 235, 240) })
	local st = title:FindFirstChildOfClass("UIStroke")
	if st then
		st.Color = Color3.fromRGB(70, 0, 25)
	end
	gui.Parent = pg
	UIKit.Pop(title, 0.3, 0.5)
	UIKit.Pop(sub, 0.5, 0.4)
	-- fade out at the end of the showcase
	task.delay(1.75, function()
		if gui.Parent then
			for _, l in { title, sub } do
				TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
				local s = l:FindFirstChildOfClass("UIStroke")
				if s then
					TweenService:Create(s, TweenInfo.new(0.3), { Transparency = 1 }):Play()
				end
			end
			TweenService:Create(rays, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		end
	end)
	Debris:AddItem(gui, 2.2)
	return function()
		gui:Destroy()
	end
end

function CatchFX.Poof(pos: Vector3, color: Color3): (() -> ())?
	local holder = anchorAt(pos)
	burst(holder, 6, {
		Texture = TEX.glow,
		Color = ColorSequence.new(Color3.fromRGB(240, 240, 245)),
		LightEmission = 0.3,
		Size = seq(0.6, 2.2),
		Transparency = seq(0.3, 1),
		Lifetime = NumberRange.new(0.35, 0.5),
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 6,
	})
	burst(holder, 10, {
		Texture = TEX.star,
		Color = ColorSequence.new(bright(color, 0.3)),
		LightEmission = 1,
		Size = seq(0.4, 0),
		Lifetime = NumberRange.new(0.4, 0.7),
		Speed = NumberRange.new(4, 8),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
	}, lib("Loose", "Sparkles", "1053546634"))
	Debris:AddItem(holder, 1)
	return nil
end

return CatchFX

