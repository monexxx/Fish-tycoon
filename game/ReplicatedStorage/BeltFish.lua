--!strict
-- BeltFish (23 Dec): ONE shared, client-only, purely visual fish flow for every belt / lift / chute at home.
-- Fish are the SAME detailed models belt 1 uses (FishModels.Build(def, 1.6), rolled onto their side, bottom on the
-- surface), picked from the species the local player has caught (backpack = recent catches weigh most, then the
-- Fish Index); other players' plots and empty saves fall back to common Pond fish. Nothing here pays or fires remotes.
--
-- API (client only):
--   BeltFish.Path(points, speed?, opts?) -> pathId
--       points: { CFrame | Vector3 | { p: Vector3 | CFrame, speed: number?, kind: string?, pause: number? } }
--       Each point's speed (studs/s) is used to reach it from the previous point (default = `speed`, default 6).
--       kind: "belt"/"belt1" (lies flat, nose along travel), "slide" (chute, pitches with the slope),
--             "lift" (rides straight up/down, keeps heading), "fall" (short gravity arc to the point).
--       pause: seconds the fish waits on reaching that point (e.g. a station).
--       opts: { plot: Model?, jitter: number? (side offset studs, default 0.25), name: string? }
--       With opts.plot the path only runs while that plot is owned (OwnerId ~= 0) and the player is within 150 studs.
--   BeltFish.PathFromLegs(legs, L, opts?) -> pathId   -- legs in plot space (ReplicatedStorage.FlowLayout format),
--       L(x, y, s) -> world CFrame (the plot's Origin * CFrame.new(x, y, -s)).
--   BeltFish.PathFromAttachments(model, speed?, opts?) -> pathId?  -- Attachments "FlowPoint_1..n" anywhere in the
--       model, in order; optional attributes on each: Speed (number), Kind (string), Pause (number).
--   BeltFish.Handoff(pathA, pathB?)  -- fish reaching the end of A continue on B (same model); nil clears it.
--   BeltFish.Spawn(pathId, fishKey?) -> boolean   -- false when capped / path asleep. fishKey like "Pond_3".
--   BeltFish.Remove(pathId)          -- releases its fish to the pool, clears handoffs into it
--   BeltFish.IsAwake(pathId) -> boolean
--   BeltFish.PickKey(isLocalPlot) -> string
--   BeltFish.Count() -> number
-- Station workers (23 Dec, StarterPlayerScripts.StationWorkers): a leg may carry `station` (a worker id). When a fish
-- starts its pause there, BeltFish.OnStop(plot, station, fish, pause) is called (if set). The worker may then
--   BeltFish.Hold(fish, cf?)   -- pose the fish at `cf` (surface frame: bottom of the fish, -Z = nose) instead of the
--                                path; cleared automatically when the fish moves on / goes back to the pool
--   BeltFish.Attach(fish, inst) -- weld a model / part to the fish (a crate, ice); destroyed when the fish is pooled
--   BeltFish.Info(fish) -> (token, key, cf)  -- token changes whenever the pooled fish is reused
-- Perf: pooled models (never Clone/Destroy per fish; idle models are unparented), no collide/query/touch/shadow,
-- one anchored root per fish with the rest welded to it, moved by ONE Heartbeat loop with workspace:BulkMoveTo
-- (no per-frame tables; ~1 ms for 40 fish in Studio). Caps: 40 visible fish per
-- plot and in total (16 on phones / low graphics, which also step at 30 Hz). Paths sleep (their fish go back to
-- the pool) when the plot is unowned or the player is more than 150 studs from the path.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FishModels = require(ReplicatedStorage:WaitForChild("FishModels"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))

local BeltFish = {}

local FISH_LENGTH = 1.6 -- = Customers.animate (belt 1)
local WAKE_DIST = 150
local FALLBACK = { "Pond_1", "Pond_2", "Pond_3", "Pond_4" } -- common / uncommon Pond fish
local MAX_IDLE_PER_KEY = 8
local HOP = 0.5 -- height of the little arc on "fall" legs
local LIE = CFrame.Angles(0, 0, math.pi / 2) -- rolled onto its side, like belt 1

local lowEnd = false
do
	local ok, q = pcall(function()
		return UserSettings().GameSettings.SavedQualityLevel.Value
	 end)
	lowEnd = (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) or (ok and q > 0 and q <= 3)
end
local CAP_TOTAL = if lowEnd then 16 else 40
local CAP_PLOT = CAP_TOTAL

type Leg = { p: Vector3, speed: number, kind: string, pause: number, station: string? }
type Path = {
	id: number,
	legs: { Leg },
	next: number?,
	plot: Model?,
	jitter: number,
	center: Vector3,
	radius: number,
	awake: boolean,
}
type Fish = {
	key: string,
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	path: Path,
	leg: number,
	a: Vector3, -- start of the current leg
	t: number, -- time into the current leg
	wait: number, -- pause left at the end of the leg
	heading: Vector3,
	side: number,
	yaw: number,
	plotKey: any,
	hold: CFrame?, -- station workers: pose override while at a stop
	extras: { Instance }?, -- station workers: attached crate / ice
	fired: boolean, -- OnStop already called for the current leg
	token: number,
	cf: CFrame, -- last surface frame
}

local paths: { [number]: Path } = {}
local nextId = 0
local live: { Fish } = {}
local pool: { [string]: { Fish } } = {}
local perPlot: { [any]: number } = {}
local GLOBAL = {}
local rng = Random.new()

local folder: Folder? = nil
local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "BeltFish"
	f.Parent = workspace
	folder = f
	return f
end

---------------------------------------------------------------- species
local weighted: { string } = {}
local weightedFor: any = nil
local clientState: any = nil
local function rebuildWeights(data: any)
	table.clear(weighted)
	weightedFor = data
	if type(data) ~= "table" then
		return
	end
	if type(data.backpack) == "table" then -- recent catches (newest last) weigh most
		local n = #data.backpack
		for i, item in data.backpack do
			local k = type(item) == "table" and item.f or nil
			if type(k) == "string" and FishLogic.Info(k) then
				for _ = 1, (if i > n - 10 then 4 else 2) do
					table.insert(weighted, k)
				end
			end
		end
	end
	if type(data.index) == "table" then -- everything ever caught
		for k in data.index do
			if type(k) == "string" and FishLogic.Info(k) then
				table.insert(weighted, k)
			end
		end
	end
end

-- isLocalPlot: the plot belongs to this player (only their own catches are known on this client)
function BeltFish.PickKey(isLocalPlot: boolean?): string
	if isLocalPlot then
		if clientState == nil then
			local mod = ReplicatedStorage:FindFirstChild("Client")
			mod = mod and mod:FindFirstChild("ClientState")
			local ok, cs = pcall(require, mod :: any)
			clientState = if ok and type(cs) == "table" then cs else false
		end
		local data = clientState and clientState.Data
		if data ~= weightedFor then
			rebuildWeights(data)
		end
		if #weighted > 0 then
			return weighted[rng:NextInteger(1, #weighted)]
		end
	end
	return FALLBACK[rng:NextInteger(1, #FALLBACK)]
end

---------------------------------------------------------------- pool
local function newFish(key: string): Fish?
	local info = FishLogic.Info(key)
	if not info then
		return nil
	end
	local model = FishModels.Build(info.Def, FISH_LENGTH)
	local root = model.PrimaryPart
	if not root then
		model:Destroy()
		return nil
	end
	local pivotInv = model:GetPivot():Inverse()
	local minY = math.huge
	-- one anchored root + welded, unanchored, massless parts: the loop moves ONE part per fish (about 5x cheaper
	-- than moving every part; same trick as belt 1's server fish)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
			d.Anchored = d == root
			if d.Transparency < 1 then
				local off = LIE * pivotInv * d.CFrame
				local s = d.Size
				local ext = math.abs(off.RightVector.Y) * s.X + math.abs(off.UpVector.Y) * s.Y + math.abs(off.LookVector.Y) * s.Z
				minY = math.min(minY, off.Position.Y - ext / 2)
			end
			if d ~= root then
				local w = Instance.new("WeldConstraint")
				w.Part0 = root
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	if minY == math.huge then
		minY = 0
	end
	-- bottom of the fish on the path point
	local parts: { BasePart } = { root }
	local offsets: { CFrame } = { CFrame.new(0, -minY, 0) * LIE * pivotInv * root.CFrame }
	return {
		key = key, model = model, parts = parts, offsets = offsets,
		path = (nil :: any), leg = 2, a = Vector3.zero, t = 0, wait = 0,
		heading = -Vector3.zAxis, side = 0, yaw = 0, plotKey = GLOBAL,
		hold = nil, extras = nil, fired = false, token = 0, cf = CFrame.identity,
	}
end

local function acquire(key: string): Fish?
	local list = pool[key]
	if list and #list > 0 then
		return table.remove(list)
	end
	return newFish(key)
end

local function release(f: Fish)
	perPlot[f.plotKey] = math.max(0, (perPlot[f.plotKey] or 1) - 1)
	f.hold = nil
	f.token += 1
	if f.extras then
		for _, x in f.extras do
			x:Destroy()
		end
		f.extras = nil
	end
	f.model.Parent = nil
	f.path = nil :: any
	local list = pool[f.key]
	if not list then
		list = {}
		pool[f.key] = list
	end
	if #list < MAX_IDLE_PER_KEY then
		table.insert(list, f)
	else
		f.model:Destroy()
	end
end

---------------------------------------------------------------- paths
local function toVec(p: any): Vector3
	if typeof(p) == "CFrame" then
		return p.Position
	end
	return p :: Vector3
end

function BeltFish.Path(points: { any }, speed: number?, opts: { [string]: any }?): number
	local o = opts or {}
	local base = speed or 6
	local legs: { Leg } = {}
	local sum = Vector3.zero
	for _, pt in points do
		local leg: Leg
		if type(pt) == "table" then
			leg = { p = toVec(pt.p or pt.cf), speed = pt.speed or base, kind = pt.kind or "belt", pause = pt.pause or 0, station = pt.station }
		else
			leg = { p = toVec(pt), speed = base, kind = "belt", pause = 0 }
		end
		table.insert(legs, leg)
		sum += leg.p
	end
	local center = if #legs > 0 then sum / #legs else Vector3.zero
	local radius = 0
	for _, leg in legs do
		radius = math.max(radius, (leg.p - center).Magnitude)
	end
	nextId += 1
	paths[nextId] = {
		id = nextId, legs = legs, next = nil, plot = o.plot, jitter = o.jitter or 0.25,
		center = center, radius = radius, awake = false,
	}
	return nextId
end

function BeltFish.PathFromLegs(legs: { any }, L: (number, number, number) -> CFrame, opts: { [string]: any }?): number
	local pts = table.create(#legs)
	for _, leg in legs do
		local p = leg.p :: Vector3
		table.insert(pts, {
			p = L(p.X, p.Y, p.Z).Position,
			speed = if leg.speed and leg.speed > 0 then leg.speed else nil,
			kind = if leg.kind == "spawn" then "belt" else leg.kind,
			pause = leg.pause,
			station = leg.station,
		})
	end
	return BeltFish.Path(pts, 6, opts)
end

function BeltFish.PathFromAttachments(model: Instance, speed: number?, opts: { [string]: any }?): number?
	local pts = {}
	local i = 1
	while true do
		local a = model:FindFirstChild("FlowPoint_" .. i, true)
		if not (a and a:IsA("Attachment")) then
			break
		end
		table.insert(pts, {
			p = a.WorldPosition,
			speed = a:GetAttribute("Speed"),
			kind = a:GetAttribute("Kind"),
			pause = a:GetAttribute("Pause"),
		})
		i += 1
	end
	if #pts < 2 then
		return nil
	end
	return BeltFish.Path(pts, speed, opts)
end

function BeltFish.Handoff(a: number, b: number?)
	local pa = paths[a]
	if pa then
		pa.next = b
	end
end

function BeltFish.Remove(id: number)
	local p = paths[id]
	if not p then
		return
	end
	for i = #live, 1, -1 do
		local f = live[i]
		if f.path == p then
			live[i] = live[#live]
			live[#live] = nil
			release(f)
		end
	end
	for _, other in paths do
		if other.next == id then
			other.next = nil
		end
	end
	paths[id] = nil
end

function BeltFish.IsAwake(id: number): boolean
	local p = paths[id]
	return p ~= nil and p.awake
end

function BeltFish.Count(): number
	return #live
end

local function enterLeg(f: Fish, path: Path, legIndex: number, from: Vector3)
	f.path = path
	f.leg = legIndex
	f.a = from
	f.t = 0
	f.wait = 0
	f.hold = nil
	f.fired = false
end

function BeltFish.Spawn(id: number, fishKey: string?): boolean
	local p = paths[id]
	if not p or not p.awake or #p.legs < 2 or #live >= CAP_TOTAL then
		return false
	end
	local plotKey = p.plot or GLOBAL
	if (perPlot[plotKey] or 0) >= CAP_PLOT then
		return false
	end
	local isLocal = p.plot ~= nil and p.plot:GetAttribute("OwnerId") == (Players.LocalPlayer and Players.LocalPlayer.UserId)
	local f = acquire(fishKey or BeltFish.PickKey(isLocal))
	if not f then
		return false
	end
	f.plotKey = plotKey
	perPlot[plotKey] = (perPlot[plotKey] or 0) + 1
	f.side = rng:NextNumber(-1, 1) * p.jitter
	f.yaw = math.rad(rng:NextNumber(-18, 18))
	local d = p.legs[2].p - p.legs[1].p
	local h = Vector3.new(d.X, 0, d.Z)
	f.heading = if h.Magnitude > 0.05 then h.Unit else -Vector3.zAxis
	enterLeg(f, p, 2, p.legs[1].p)
	f.model.Parent = getFolder()
	table.insert(live, f)
	return true
end

---------------------------------------------------------------- loop
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}
local YAXIS = Vector3.yAxis

-- advances one fish; returns false when it leaves the system
local function step(f: Fish, dt: number): boolean
	for _ = 1, 64 do -- (guards against a loop of zero-length legs)
		local path = f.path
		local leg = path.legs[f.leg]
		if not leg then
			local nxt = path.next and paths[path.next]
			if nxt and nxt.awake and #nxt.legs >= 1 then
				local last = path.legs[#path.legs].p
				if #nxt.legs >= 2 and (nxt.legs[1].p - last).Magnitude < 0.05 then
					enterLeg(f, nxt, 2, last)
				else
					enterLeg(f, nxt, 1, last) -- connect to the next path's first point
				end
				continue
			end
			return false
		end
		local dur = (leg.p - f.a).Magnitude / math.max(leg.speed, 0.1)
		if dur > 0 and f.t + dt < dur then
			f.t += dt
			return true
		end
		-- reached the end of this leg
		if leg.pause > 0 and f.wait < leg.pause then
			if not f.fired then -- station workers: the fish just stopped at a worker
				f.fired = true
				local hook = BeltFish.OnStop
				if leg.station and hook then
					task.spawn(hook, path.plot, leg.station, f, leg.pause)
				end
			end
			local used = math.max(0, dur - f.t)
			f.t = dur
			f.wait += dt - used
			if f.wait < leg.pause then
				return true
			end
			dt = f.wait - leg.pause
		else
			dt -= math.max(0, dur - f.t)
		end
		f.a = leg.p
		f.leg += 1
		f.t = 0
		f.wait = 0
		f.hold = nil
		f.fired = false
		dt = math.max(dt, 0)
	end
	return false
end

local function pose(f: Fish, dt: number)
	local leg = f.path.legs[f.leg]
	local a, b = f.a, leg.p
	local d = b - a
	local len = d.Magnitude
	local dur = len / math.max(leg.speed, 0.1)
	local u = if dur > 0 then math.clamp(f.t / dur, 0, 1) else 1
	local pos: Vector3
	local kind = leg.kind
	if kind == "fall" then
		local flat = a + Vector3.new(d.X, 0, d.Z) * u
		local y = if d.Y < 0 then a.Y + d.Y * u * u else a.Y + d.Y * u
		pos = Vector3.new(flat.X, y + HOP * 4 * u * (1 - u), flat.Z)
	else
		pos = a + d * u
	end
	-- heading: horizontal travel on belts; keep it through lifts and falls; pitch along chutes
	local target = f.heading
	local flatD = Vector3.new(d.X, 0, d.Z)
	if kind ~= "lift" and kind ~= "fall" and flatD.Magnitude > 0.05 then
		target = flatD.Unit
	end
	local hd = f.heading:Lerp(target, math.min(1, dt * 8))
	if hd.Magnitude < 0.01 then
		hd = target
	end
	f.heading = hd.Unit
	local fwd = f.heading
	if kind == "slide" and len > 0.05 then
		local pitchY = d.Y / len
		fwd = (f.heading * math.sqrt(math.max(0, 1 - pitchY * pitchY)) + YAXIS * pitchY).Unit
	end
	local sideV = f.heading:Cross(YAXIS) * f.side
	local yaw = if kind == "lift" or kind == "fall" then 0 else f.yaw
	local cf = CFrame.lookAt(pos + sideV, pos + sideV + fwd) * CFrame.Angles(0, yaw, 0)
	if f.hold then
		cf = f.hold
	else
		f.cf = cf
	end
	for i, part in f.parts do
		local n = #bulkParts + 1
		bulkParts[n] = part
		bulkCFs[n] = cf * f.offsets[i]
	end
end

local function focusPos(): Vector3?
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

local wakeClock = 0
local forceAt: Vector3? = nil -- tests only (BeltFish._Tick)
local function updateWake()
	local at = forceAt or focusPos()
	for _, p in paths do
		local awake = at ~= nil
		if awake and p.plot then
			local owner = p.plot:GetAttribute("OwnerId")
			awake = p.plot.Parent ~= nil and type(owner) == "number" and owner ~= 0
		end
		if awake then
			awake = math.max(0, ((at :: Vector3) - p.center).Magnitude - p.radius) <= WAKE_DIST
		end
		p.awake = awake
	end
	for i = #live, 1, -1 do -- asleep paths hand their fish back to the pool
		local f = live[i]
		if not f.path.awake or paths[f.path.id] ~= f.path then
			live[i] = live[#live]
			live[#live] = nil
			release(f)
		end
	end
end

local acc = 0
local started = false
local function tick(dt: number)
		wakeClock += dt
		if wakeClock >= 0.25 then
			wakeClock = 0
			updateWake()
		end
		if #live == 0 then
			return
		end
		acc += dt
		if lowEnd and acc < 1 / 30 then
			return
		end
		dt = math.min(acc, 0.1)
		acc = 0
		debug.profilebegin("BeltFish")
		for i = #live, 1, -1 do
			local f = live[i]
			if not step(f, dt) then
				live[i] = live[#live]
				live[#live] = nil
				release(f)
			end
		end
		for _, f in live do
			pose(f, dt)
		end
		if #bulkParts > 0 then
			workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
			table.clear(bulkParts)
			table.clear(bulkCFs)
		end
		debug.profileend()
end
local function start()
	if started or not RunService:IsClient() or not RunService:IsRunning() then -- (Edit mode: tests use _Tick)
		return
	end
	started = true
	RunService.Heartbeat:Connect(tick)
end
start()

-- tests (Edit mode, no play): BeltFish._Tick(dt, focus) steps the loop by hand with `focus` as the player position
function BeltFish._Tick(dt: number, focus: Vector3?)
	forceAt = focus
	wakeClock = 1
	tick(dt)
	forceAt = nil
end

---------------------------------------------------------------- station workers (see the header)
BeltFish.OnStop = nil :: ((plot: Model?, station: string, fish: any, pause: number) -> ())?
function BeltFish.Hold(f: any, cf: CFrame?)
	if f and f.path then
		f.hold = cf
		if cf then -- move it now too (same frame as the worker's hand)
			f.parts[1].CFrame = cf * f.offsets[1]
		end
	end
end
-- `at` (optional): put the fish at this surface frame first, so `inst` keeps its place relative to it
function BeltFish.Attach(f: any, inst: Instance, at: CFrame?)
	local root = f and f.parts and f.parts[1]
	if not (root and f.path) then
		inst:Destroy()
		return
	end
	if at then
		root.CFrame = at * f.offsets[1]
	end
	local list = if inst:IsA("BasePart") then { inst } else inst:GetDescendants()
	for _, p in list do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = p
			w.Parent = p
		end
	end
	inst.Parent = f.model
	f.extras = f.extras or {}
	table.insert(f.extras, inst)
end
function BeltFish.Info(f: any): (number, string, CFrame, number)
	return f.token, f.key, f.cf, if f.extras then #f.extras else 0
end

BeltFish.CapTotal = CAP_TOTAL
BeltFish.LowEnd = lowEnd
return BeltFish
