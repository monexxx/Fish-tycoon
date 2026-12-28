--!strict
-- NightClient (22 Dec, night worker): draws the shared day / night cycle on this client.
-- The server (Server.Night) owns the clock and replicates workspace attributes NightStart / NightDay / NightLen /
-- NightFade / IsNight. Here: smooth Lighting blend (no flicker: every value eases toward its target), night lights
-- (tags NightLight / NightGlow + the existing lantern pieces), the lighthouse beams + your hot spot ring, a small
-- HUD clock (own ScreenGui, sits just above the GameUI left column) and a soft chime at dusk and dawn.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Client = ReplicatedStorage:WaitForChild("Client")
local UIKit = require(Client:WaitForChild("UIKit"))
local ClientState = require(Client:WaitForChild("ClientState"))

local player = Players.LocalPlayer
local CFG: any = (GameConfig :: any).Night

---------------------------------------------------------------------
-- Clock (same maths as the server)
---------------------------------------------------------------------
local function cycle(): (number, number, number, number)
	local start = workspace:GetAttribute("NightStart") :: number?
	local day = (workspace:GetAttribute("NightDay") :: number?) or CFG.DaySeconds
	local len = (workspace:GetAttribute("NightLen") :: number?) or (CFG.DaySeconds + CFG.NightSeconds)
	local fade = (workspace:GetAttribute("NightFade") :: number?) or CFG.FadeSeconds
	local ph = if start then (workspace:GetServerTimeNow() - start) % len else 0.25 * day
	return ph, day, len, fade
end
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- 0 = full day, 1 = full night; dusk = the last `fade` s of the day, dawn = the last `fade` s of the night
local function nightness(ph: number, day: number, len: number, fade: number): number
	if ph < day - fade then return 0 end
	if ph < day then return smooth((ph - (day - fade)) / fade) end
	if ph < len - fade then return 1 end
	return 1 - smooth((ph - (len - fade)) / fade)
end
-- sun clock: day 7:00 -> 17:30, dusk -> 19:00, night 19:00 -> 4:30, dawn -> 7:00
local function clockAt(ph: number, day: number, len: number, fade: number): number
	if ph < day - fade then return 7 + 10.5 * ph / (day - fade) end
	if ph < day then return 17.5 + 1.5 * (ph - (day - fade)) / fade end
	if ph < len - fade then return (19 + 9.5 * (ph - day) / (len - fade - day)) % 24 end
	return 4.5 + 2.5 * (ph - (len - fade)) / fade
end

---------------------------------------------------------------------
-- Lighting presets: day = how the place is set up now; night = moonlit but bright enough to play (phone too)
---------------------------------------------------------------------
local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")

type Prop = { inst: Instance, name: string, day: any, night: any }
local props: { Prop } = {}
local function track(inst: Instance?, name: string, night: any)
	if not inst then return end
	local ok, day = pcall(function() return (inst :: any)[name] end)
	if ok then
		table.insert(props, { inst = inst, name = name, day = day, night = if type(night) == "function" then night(day) else night })
	end
end
local rgb = Color3.fromRGB
-- 23 Dec: indoor night ambient + exposure toned down (with the brighter lamps it washed the workshop to near-white)
track(Lighting, "Ambient", rgb(58, 60, 88))
track(Lighting, "OutdoorAmbient", rgb(120, 132, 190))
track(Lighting, "Brightness", function(d) return math.min(d, 1.8) end)
track(Lighting, "ExposureCompensation", function(d) return d end)
track(Lighting, "ColorShift_Top", rgb(70, 80, 130))
track(Lighting, "EnvironmentSpecularScale", function(d) return d * 0.6 end)
track(atmo, "Color", rgb(70, 82, 135))
track(atmo, "Decay", rgb(36, 40, 80))
track(atmo, "Glare", 0)
track(atmo, "Haze", function(d) return math.min(d, 1) end)
track(cc, "TintColor", rgb(208, 216, 255))
track(cc, "Saturation", function(d) return d - 0.06 end)
track(cc, "Brightness", function(d) return d end)
track(bloom, "Intensity", function(d) return math.max(d, 0.7) end)
track(bloom, "Threshold", function(d) return math.min(d, 1.4) end)
track(rays, "Intensity", 0)

local function lerp(a: any, b: any, t: number): any
	if typeof(a) == "number" then return a + (b - a) * t end
	if typeof(a) == "Color3" then return (a :: Color3):Lerp(b, t) end
	return if t < 0.5 then a else b
end
local function applyLighting(n: number, clock: number)
	for _, p in props do
		(p.inst :: any)[p.name] = lerp(p.day, p.night, n)
	end
	Lighting.ClockTime = clock
end

---------------------------------------------------------------------
-- Night lights: tagged lights / glowing parts, and the lanterns that already stand on plots
---------------------------------------------------------------------
local LANTERN_PIECES = { Kit_Lanterns = true, Dock_Lanterns = true, River_Lanterns = true, Kit_PierLights = true }
local GLOW_WORDS = { "glow", "flame", "bulb", "lamp", "glass", "light", "candle" }
local extraLights: { [Instance]: boolean } = {} -- client-made lights on existing lantern pieces
local extraParts: { [BasePart]: Enum.Material } = {}
local doneModels: { [Instance]: boolean } = {}
local function scanLanterns()
	for _, folderName in { "Plots", "RiverPlots" } do
		local f = workspace:FindFirstChild(folderName)
		if not f then continue end
		for _, plot in f:GetChildren() do
			local built = plot:FindFirstChild("Built")
			if not built then continue end
			for _, m in built:GetChildren() do
				if LANTERN_PIECES[m.Name] and not doneModels[m] then
					doneModels[m] = true
					local count = 0
					for _, p in m:GetDescendants() do
						if p:IsA("BasePart") and count < 16 then
							local lname = string.lower(p.Name)
							local hit = p.Material == Enum.Material.Neon
							for _, w in GLOW_WORDS do
								if string.find(lname, w, 1, true) then hit = true end
							end
							if hit and p.Size.Magnitude < 6 then
								count += 1
								extraParts[p] = p.Material
								if not p:FindFirstChildWhichIsA("Light") then
									local l = Instance.new("PointLight")
									l.Name = "NightLanternLight"
									l.Color = rgb(255, 205, 130)
									l.Range = 14
									l.Brightness = 0
									l.Shadows = false
									l.Parent = p
									extraLights[l] = true
								end
							end
						end
					end
				end
			end
		end
	end
	for m in doneModels do
		if not m.Parent then doneModels[m] = nil end
	end
	for l in extraLights do
		if not l.Parent then extraLights[l] = nil end
	end
	for p in extraParts do
		if not p.Parent then extraParts[p] = nil end
	end
end

local lightsOn: boolean? = nil
local function applyLights(n: number)
	local on = n > 0.45
	for _, l in CollectionService:GetTagged("NightLight") do
		if l:IsA("Light") then
			l.Enabled = n > 0.05
			l.Brightness = ((l:GetAttribute("NightBrightness") :: number?) or 1) * n
		elseif l:IsA("ParticleEmitter") then
			l.Enabled = on
		end
	end
	for l in extraLights do
		(l :: PointLight).Brightness = 1.3 * n
		;(l :: PointLight).Enabled = n > 0.05
	end
	if on == lightsOn then return end
	lightsOn = on
	for _, p in CollectionService:GetTagged("NightGlow") do
		if p:IsA("BasePart") then
			local dayMat = p:GetAttribute("DayMaterial") :: string?
			p.Material = if on then Enum.Material.Neon else ((Enum.Material :: any)[dayMat or "SmoothPlastic"] or Enum.Material.SmoothPlastic)
		end
	end
	for p, mat in extraParts do
		p.Material = if on then Enum.Material.Neon else mat
	end
end

---------------------------------------------------------------------
-- Lighthouse beams (every owned lighthouse) + your hot spot ring
---------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "NightFX"
fxFolder.Parent = workspace
type Beacon = { pivot: BasePart, beams: { Beam }, spot: Beam, spotEnd: Attachment, lens: boolean }
local beacons: { [Model]: Beacon } = {}
local function makeBeam(a0: Attachment, a1: Attachment, w0: number, w1: number, color: Color3): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Width0, b.Width1 = w0, w1
	b.Color = ColorSequence.new(color)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = 1
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 1) })
	b.Parent = a0.Parent
	return b
end
local function beaconFor(m: Model): Beacon?
	local lamp = m:FindFirstChild("Lamp") :: BasePart?
	if not lamp then return nil end
	local pivot = Instance.new("Part")
	pivot.Name = "BeamPivot"
	pivot.Anchored, pivot.CanCollide, pivot.CanQuery, pivot.CanTouch = true, false, false, false
	pivot.Transparency = 1
	pivot.Size = Vector3.one
	pivot.CFrame = CFrame.new(lamp.Position)
	pivot.Parent = fxFolder
	local a0 = Instance.new("Attachment")
	a0.Parent = pivot
	local beams = {}
	for _, dir in { 1, -1 } do
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -24, -120 * dir)
		a1.Parent = pivot
		table.insert(beams, makeBeam(a0, a1, 2, 22, rgb(255, 240, 185)))
	end
	local spotEnd = Instance.new("Attachment")
	spotEnd.Parent = pivot
	local spot = makeBeam(a0, spotEnd, 1.2, 14, rgb(170, 215, 255))
	return { pivot = pivot, beams = beams, spot = spot, spotEnd = spotEnd, lens = false }
end

local ring: BasePart? = nil
local ringLabel: BillboardGui? = nil
local function myPlot(): Model?
	local f = workspace:FindFirstChild("Plots")
	if not f then return nil end
	for _, p in f:GetChildren() do
		if p:GetAttribute("OwnerId") == player.UserId then return p :: Model end
	end
	return nil
end
local function ensureRing(): BasePart
	if ring and ring.Parent then return ring end
	local r = Instance.new("Part")
	r.Name = "HotSpot"
	r.Shape = Enum.PartType.Cylinder
	r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch, r.CastShadow = true, false, false, false, false
	r.Material = Enum.Material.Neon
	r.Color = rgb(140, 205, 255)
	r.Transparency = 1
	r.Parent = fxFolder
	local fx = Instance.new("ParticleEmitter")
	fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	fx.Color = ColorSequence.new(rgb(190, 230, 255))
	fx.LightEmission = 1
	fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.8), NumberSequenceKeypoint.new(1, 0) })
	fx.Lifetime = NumberRange.new(1.2, 2.2)
	fx.Rate = 14
	fx.Speed = NumberRange.new(1, 3)
	fx.EmissionDirection = Enum.NormalId.Right
	fx.SpreadAngle = Vector2.new(30, 30)
	fx.Parent = r
	local bb = Instance.new("BillboardGui")
	bb.Name = "HotSpotTag"
	bb.Size = UDim2.fromOffset(170, 34)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 260
	bb.Parent = r
	UIKit.Label(bb, "🌙 HOT SPOT", { Size = UDim2.fromScale(1, 1), TextColor3 = rgb(200, 230, 255) })
	ring, ringLabel = r, bb
	return r
end

---------------------------------------------------------------------
-- HUD clock: own ScreenGui, just above the GameUI left column (clear of the boost timers and the task card)
---------------------------------------------------------------------
local screen = Instance.new("ScreenGui")
screen.Name = "NightHUD"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 2
screen.Parent = player:WaitForChild("PlayerGui")
local pill = UIKit.Frame(screen, { Name = "Clock", Size = UDim2.fromOffset(196, 30), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false })
UIKit.Corner(pill, 12)
UIKit.StrokeOn(pill, 3)
local grad = UIKit.Gradient(pill, rgb(80, 170, 230), rgb(40, 110, 190))
local clockLabel = UIKit.Label(pill, "", { Size = UDim2.new(1, -12, 1, -6), Position = UDim2.fromOffset(6, 3), TextScaled = true, RichText = true })
local gameUI = player.PlayerGui:WaitForChild("GameUI", 30)
local function placeClock()
	local left = gameUI and gameUI:FindFirstChild("Left") :: GuiObject?
	if not left or not left.Visible then
		pill.Visible = false
		return
	end
	local pos, size = left.AbsolutePosition, left.AbsoluteSize
	local w = math.max(120, size.X)
	local h = math.max(22, math.floor(w * 30 / 196))
	local inset = if gameUI and (gameUI :: ScreenGui).IgnoreGuiInset then 0 else game:GetService("GuiService"):GetGuiInset().Y
	pill.Size = UDim2.fromOffset(w, h)
	pill.Position = UDim2.fromOffset(pos.X, pos.Y + inset - h - 6)
	pill.Visible = true
end
local function mmss(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

---------------------------------------------------------------------
-- Dusk / dawn chime (Audio API: AudioPlayer -> Wire -> AudioDeviceOutput, 2D)
---------------------------------------------------------------------
local chime = Instance.new("AudioPlayer")
chime.Name = "NightChime"
chime.Asset = GameConfig.Sounds.Rare
chime.Volume = 0.35
chime.Parent = SoundService
local out = Instance.new("AudioDeviceOutput")
out.Name = "NightChimeOut"
out.Parent = SoundService
local wire = Instance.new("Wire")
wire.SourceInstance = chime
wire.TargetInstance = out
wire.Parent = chime
local function playChime(speed: number)
	chime.PlaybackSpeed = speed
	chime.TimePosition = 0
	pcall(function() chime:Play() end)
end

---------------------------------------------------------------------
-- Main loop
---------------------------------------------------------------------
local shownN: number? = nil
local shownClock: number? = nil
local wasNight: boolean? = nil
local lastScan, lastHud = 0, 0
local sweep = 0
RunService.RenderStepped:Connect(function(dt)
	local ph, day, len, fade = cycle()
	local targetN = nightness(ph, day, len, fade)
	local targetClock = clockAt(ph, day, len, fade)
	-- ease toward the target (admin skips and joins blend over ~2 s instead of snapping)
	local k = 1 - math.exp(-dt * 1.6)
	shownN = if shownN == nil then targetN else (shownN :: number) + (targetN - (shownN :: number)) * k
	if shownClock == nil then
		shownClock = targetClock
	else
		local diff = ((targetClock - (shownClock :: number) + 12) % 24) - 12
		shownClock = ((shownClock :: number) + diff * k) % 24
	end
	local n = shownN :: number
	applyLighting(n, shownClock :: number)
	applyLights(n)

	local now = os.clock()
	if now - lastScan > 2 then
		lastScan = now
		scanLanterns()
		-- lighthouses on any plot
		local f = workspace:FindFirstChild("Plots")
		if f then
			for _, plot in f:GetChildren() do
				local built = plot:FindFirstChild("Built")
				local lh = built and built:FindFirstChild("Night_Lighthouse") :: Model?
				if lh and not beacons[lh] then
					local b = beaconFor(lh)
					if b then beacons[lh] = b end
				end
				if lh and beacons[lh] then
					beacons[lh].lens = built ~= nil and built:FindFirstChild("Night_BeaconLens") ~= nil
				end
			end
		end
		for m, b in beacons do
			if not m.Parent then
				b.pivot:Destroy()
				beacons[m] = nil
			end
		end
	end

	-- beams sweep (one turn every 14 s), fade with the night
	sweep = (sweep + dt * (2 * math.pi / 14)) % (2 * math.pi)
	local beamOn = n > 0.08
	local plot = myPlot()
	local spot = plot and plot:GetAttribute("NightHotSpot") :: Vector3?
	for m, b in beacons do
		local pos = b.pivot.Position
		b.pivot.CFrame = CFrame.new(pos) * CFrame.Angles(0, sweep, 0)
		local tr = 1 - n * (if b.lens then 1 else 0.85)
		for _, beam in b.beams do
			beam.Enabled = beamOn
			beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, math.clamp(0.3 + tr, 0, 1)), NumberSequenceKeypoint.new(0.7, math.clamp(0.72 + tr * 0.3, 0, 1)), NumberSequenceKeypoint.new(1, 1) })
			beam.Width1 = if b.lens then 30 else 22
		end
		-- the steady beam marks the hot spot of the lighthouse owner's plot (only on your own lighthouse)
		local mine = plot ~= nil and m:IsDescendantOf(plot)
		if mine and typeof(spot) == "Vector3" and beamOn then
			b.spot.Enabled = true
			b.spotEnd.WorldPosition = spot
		else
			b.spot.Enabled = false
		end
	end
	-- hot spot ring on the water
	if typeof(spot) == "Vector3" and n > 0.2 then
		local r = ensureRing()
		local radius = (plot :: Model):GetAttribute("NightHotRadius") :: number? or CFG.HotSpot.Radius
		local pulse = 0.5 + 0.5 * math.sin(now * 2.4)
		r.Size = Vector3.new(0.2, radius * 2, radius * 2)
		r.CFrame = CFrame.new(spot.X, 0.15, spot.Z) * CFrame.Angles(0, 0, math.rad(90))
		r.Transparency = 0.82 - 0.1 * pulse
		if ringLabel then ringLabel.Enabled = true end
	elseif ring then
		ring.Transparency = 1
		if ringLabel then ringLabel.Enabled = false end
	end

	-- chime at dusk / dawn (server IsNight flips)
	local isNight = workspace:GetAttribute("IsNight") == true
	if wasNight ~= nil and isNight ~= wasNight then
		playChime(if isNight then 0.75 else 1.15)
	end
	wasNight = isNight

	-- HUD (4x a second)
	if now - lastHud > 0.25 then
		lastHud = now
		placeClock()
		local d = ClientState.Data
		if ph < day then
			clockLabel.Text = string.format("☀️ Day  •  night in %s", mmss(day - ph))
			grad.Color = ColorSequence.new(rgb(90, 180, 235), rgb(40, 110, 190))
		else
			local bonus = if d and d.buttons then GameConfig.NightEffect(d.buttons, "Income") else 0
			local extra = if bonus > 0 then string.format("  <font color=\"#FFE68C\">+%d%%$</font>", math.floor(bonus * 100 + 0.5)) else ""
			clockLabel.Text = string.format("🌙 Night  •  day in %s%s", mmss(len - ph), extra)
			grad.Color = ColorSequence.new(rgb(70, 70, 170), rgb(25, 30, 90))
		end
	end
end)
