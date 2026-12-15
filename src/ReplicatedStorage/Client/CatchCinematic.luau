--!strict
-- CatchCinematic: the catch "keyframe" animation and the catcher's camera.
--   Keyframes (pose time):
--     1 Tug   (anticipation) lean back, knees bent, both hands on the rod, rod dips to the water, fish splashes
--     2 Yank  (action)       snap upright, rod whipped up over the right shoulder, fish arcs out of the water
--     3 Show  (hold)         face the camera: rod upright in the RIGHT hand, fish shown with the LEFT
--                            (small/medium: hung by the mouth at chest height; massive: across the body, both hands)
--                            Rare+: excited face (FaceControls) + "!" pop; Epic+: a little hop
--     4 Stow  (follow-through) hands drop to the waist (squash, then stretch), fish shrinks into the pocket
--   * Pose(char, info, weight, opts): every client renders it (R15 joints driven per frame through
--     .Transform: Motor6D or AnimationConstraint; no uploaded animations).
--   * PlayLocal(info, data, waterPos, realBite): the catcher's camera, bottom speech bubble, mythic cinematic.
--   * ShowRemote(player, key, weight): another player's catch (ShowCatch broadcast), no camera.
-- Visuals only: the server already decided the catch. Effects go through CatchFX hooks (vfx-artist).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local FishModels = require(ReplicatedStorage:WaitForChild("FishModels"))
local Client = ReplicatedStorage:WaitForChild("Client")
local UIKit = require(Client:WaitForChild("UIKit"))
local CatchFX = require(Client:WaitForChild("CatchFX"))

local CatchCinematic = {}

local player = Players.LocalPlayer
local UP = Vector3.new(0, 1, 0)
local shakeRng = Random.new()

local TUG = 0.5 -- default anticipation length
local YANK = 0.35
local SHOW_BLEND = 0.3
local STOW = 0.4
local SAFETY_HOLD = 2.6 -- the showcase never lasts longer than this (remote players: the whole hold)
local BUBBLE_TIME = 2.5
local MYTHIC_TUG = 2.8 -- swell 0..1.8, burst at 1.8, fish rises 1.8..2.8
local MYTHIC_BURST = 1.8
local MYTHIC_HOLD = 2.0
local MYTHIC_MAX = 6.0
local MAX_REMOTE_POSES = 4 -- phones: cap how many other players' poses render at once
local REMOTE_RANGE = 220

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function hook(name: string, ...: any): (() -> ())?
	local fn = (CatchFX :: any)[name]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, res = pcall(fn, ...)
	if not ok then
		warn("[CatchFX] " .. name .. " failed: " .. tostring(res))
		return nil
	end
	return if type(res) == "function" then res else nil
end

local function runAll(list: { () -> () })
	for _, fn in list do
		pcall(fn)
	end
	table.clear(list)
end

local function flat(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.01 then f.Unit else fallback
end

local function ease(p: number): number
	p = math.clamp(p, 0, 1)
	return 1 - (1 - p) ^ 3
end

local function smooth(p: number): number
	p = math.clamp(p, 0, 1)
	return p * p * (3 - 2 * p)
end

-- Real length in studs from the species size and where the weight sits in MinW..MaxW.
function CatchCinematic.Length(def: any, weight: number): number
	local size = def.Size or 2
	local lo, hi = def.MinW or 0, def.MaxW or 1
	local f = if hi > lo then math.clamp((weight - lo) / (hi - lo), 0, 1) else 0.5
	return math.clamp(size * 1.5 * (0.85 + 0.4 * f), 1, 12)
end

-- "small" / "medium" are held by the mouth in one hand; "massive" across the body.
function CatchCinematic.SizeClass(len: number): string
	return if len < 3.2 then "small" elseif len < 5 then "medium" else "massive"
end

local function makeFish(info: any, len: number): Model
	local fish = FishModels.Build(info.Def, len)
	for _, d in fish:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	local ext = fish:GetExtentsSize()
	fish:SetAttribute("Height", ext.Y)
	fish:SetAttribute("Width", ext.X)
	fish.Parent = CatchFX.Folder()
	return fish
end

---------------------------------------------------------------------
-- Keyframes: joint -> {x, y, z, ty}  (degrees, studs). Transform = T(0,ty,0) * EulerYXZ(x, y, z)
-- Shoulder x = lift the arm forward/up, y = swing it inwards (+ right arm / - left arm).
---------------------------------------------------------------------
local JOINTS = {
	Root = { "LowerTorso", "Root" },
	Waist = { "UpperTorso", "Waist" },
	RS = { "RightUpperArm", "RightShoulder" },
	LS = { "LeftUpperArm", "LeftShoulder" },
	RE = { "RightLowerArm", "RightElbow" },
	LE = { "LeftLowerArm", "LeftElbow" },
	RH = { "RightUpperLeg", "RightHip" },
	LH = { "LeftUpperLeg", "LeftHip" },
	RK = { "RightLowerLeg", "RightKnee" },
	LK = { "LeftLowerLeg", "LeftKnee" },
}
type Key = { [string]: { number } }

local REST: Key = {}
local KEY_TUG: Key = {
	Root = { 0, 0, 0, -0.35 },
	Waist = { 16, 0, 0, 0 },
	RS = { 50, 25, 0, 0 },
	LS = { 55, -32, 0, 0 },
	RE = { 35, 0, 0, 0 },
	LE = { 40, 0, 0, 0 },
	RH = { 32, 0, 0, 0 },
	LH = { 32, 0, 0, 0 },
	RK = { -58, 0, 0, 0 },
	LK = { -58, 0, 0, 0 },
}
local KEY_YANK: Key = {
	Root = { 0, 0, 0, 0.12 },
	Waist = { -6, 0, 0, 0 },
	RS = { 165, 0, 0, 0 },
	RE = { 15, 0, 0, 0 },
	LS = { 60, -10, 0, 0 },
	LE = { 35, 0, 0, 0 },
}
local KEY_STOW: Key = {
	Root = { 0, 0, 0, -0.3 },
	Waist = { -10, 0, 0, 0 },
	RS = { 15, 20, 0, 0 },
	LS = { 15, -20, 0, 0 },
	RE = { 25, 0, 0, 0 },
	LE = { 25, 0, 0, 0 },
	RH = { 15, 0, 0, 0 },
	LH = { 15, 0, 0, 0 },
	RK = { -25, 0, 0, 0 },
	LK = { -25, 0, 0, 0 },
}
local function showKey(class: string, len: number): Key
	if class == "massive" then
		return {
			Waist = { 8, 0, 0, 0 },
			RS = { 55, 15, 0, 0 },
			LS = { 55, -15, 0, 0 },
			RE = { 50, 0, 0, 0 },
			LE = { 50, 0, 0, 0 },
		}
	end
	-- left hand at chest height; longer fish are lifted higher so the tail clears the ground
	local m = math.clamp((len - 2.5) / 2.5, 0, 1)
	return {
		RS = { 18, -28, 0, 0 },
		RE = { 70, 0, 0, 0 },
		LS = { 55 + 60 * m, -15, 0, 0 },
		LE = { 45 - 20 * m, 0, 0, 0 },
	}
end

local function keyVal(k: Key, j: string): { number }
	return k[j] or { 0, 0, 0, 0 }
end

local function blendJoint(a: Key, b: Key, j: string, w: number): (number, number, number, number)
	local p, q = keyVal(a, j), keyVal(b, j)
	return p[1] + (q[1] - p[1]) * w, p[2] + (q[2] - p[2]) * w, p[3] + (q[3] - p[3]) * w, p[4] + (q[4] - p[4]) * w
end

---------------------------------------------------------------------
-- Pose (runs on every client)
---------------------------------------------------------------------
export type Pose = {
	Fish: Model,
	Length: number,
	Class: string,
	Phase: string,
	T: number,
	Done: boolean,
	Stop: (Pose) -> (),
	Release: (Pose) -> (),
}

local active: { [Model]: Pose } = {}

-- opts: tug (s), hold (safety s), water (Vector3), tugFish ((t) -> CFrame?), fxDone (bool),
--       speed ((phase) -> number), onPhase ((phase) -> ()), onDone (() -> ()), remoteTag (bool)
function CatchCinematic.Pose(char: Model, info: any, weight: number, opts: { [string]: any }?): Pose?
	local o = opts or {}
	local old = active[char]
	if old then
		old:Stop()
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	if not root or not head then
		return nil
	end
	local tier: number = info.Tier
	local color: Color3 = info.Rarity.Color
	local len = CatchCinematic.Length(info.Def, weight)
	local class = CatchCinematic.SizeClass(len)
	local fish = makeFish(info, len)
	local fishH: number = fish:GetAttribute("Height") :: number
	local fishW: number = fish:GetAttribute("Width") :: number
	local tugEnd: number = o.tug or TUG
	local yankEnd = tugEnd + YANK
	local hold: number = o.hold or SAFETY_HOLD
	local KEY_SHOW = showKey(class, len)

	local joints: { [string]: any } = {}
	for name, path in JOINTS do
		local p = char:FindFirstChild(path[1])
		local j = p and p:FindFirstChild(path[2])
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			joints[name] = j
		end
	end
	local rh = char:FindFirstChild("RightHand") :: BasePart?
	local lh = char:FindFirstChild("LeftHand") :: BasePart?

	-- the rod: we steer its hold weld locally (restored at the end)
	local rodWeld: Weld? = nil
	local rodC0: CFrame? = nil
	for _, t in char:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("RodId") then
			local grip = t:FindFirstChild("RodGrip")
			local w = grip and grip:FindFirstChild("RodHold")
			if w and w:IsA("Weld") then
				rodWeld = w
				rodC0 = w.C0
			end
		end
	end

	-- excited face (dynamic heads)
	local face = head:FindFirstChildOfClass("FaceControls")
	local FACE_PROPS = {
		JawDrop = 0.75,
		Funneler = 0.6,
		LeftEyeUpperLidRaiser = 1,
		RightEyeUpperLidRaiser = 1,
		LeftInnerBrowRaiser = 0.8,
		RightInnerBrowRaiser = 0.8,
		LeftOuterBrowRaiser = 0.8,
		RightOuterBrowRaiser = 0.8,
	}
	local faceOld: { [string]: number } = {}
	local excited = tier >= 3

	local cleanups: { () -> () } = {}
	local conns: { RBXScriptConnection } = {}
	local pose = { Fish = fish, Length = len, Class = class, Phase = "tug", T = 0, Done = false } :: any
	local stowAt: number? = nil

	local function add(c: (() -> ())?)
		if c then
			table.insert(cleanups, c)
		end
	end

	function pose.Release(_self: Pose)
		if not stowAt and not pose.Done then
			stowAt = math.max(pose.T, yankEnd)
		end
	end

	function pose.Stop(_self: Pose)
		if pose.Done then
			return
		end
		pose.Done = true
		for _, c in conns do
			c:Disconnect()
		end
		for _, j in joints do
			j.Transform = CFrame.identity
		end
		if rodWeld and rodC0 and rodWeld.Parent then
			rodWeld.C0 = rodC0
		end
		if face then
			for k, v in faceOld do
				pcall(function()
					(face :: any)[k] = v
				end)
			end
		end
		runAll(cleanups)
		fish:Destroy()
		if active[char] == pose then
			active[char] = nil
		end
		if o.onDone then
			task.spawn(o.onDone)
		end
	end
	active[char] = pose

	local look0 = flat(root.CFrame.LookVector, Vector3.new(0, 0, -1))
	local right0 = look0:Cross(UP)
	local water: Vector3 = o.water or Vector3.new(root.Position.X, root.Position.Y - 4, root.Position.Z) + look0 * 9
	local realWater = o.water ~= nil
	local yankFrom: CFrame? = nil
	local lastPhase = ""
	local poofed = false
	local fishFrozen = false

	local function phaseAt(t: number): string
		if t < tugEnd then
			return "tug"
		elseif t < yankEnd then
			return "yank"
		elseif not stowAt then
			return "show"
		end
		return "stow"
	end

	local function onEnter(phase: string)
		if phase == "tug" then
			if realWater and not o.tugFish then
				add(hook("Splash", water, color))
			end
		elseif phase == "yank" then
			if not o.fxDone then
				if tier >= 2 then
					add(hook("Glow", fish, color))
				end
				if tier >= 3 then
					add(hook("Rays", fish, color))
				end
			end
		elseif phase == "show" then
			if tier <= 2 then
				add(hook("Common", char, fish))
			end
			if tier >= 4 then
				add(hook("Fanfare", char, tier))
				add(hook("Confetti", char))
			end
			if tier >= 5 then
				add(hook("GoldBeam", char))
			end
			if tier >= 6 then
				add(hook("Shockwave", root.Position - UP * 2.9, color))
			end
			if excited then
				-- "!" pop next to the head
				local bang = Instance.new("BillboardGui")
				bang.Name = "CatchBang"
				bang.Size = UDim2.new(1.4, 0, 1.6, 0)
				bang.StudsOffset = Vector3.new(1.6, 1.3, 0)
				bang.LightInfluence = 0
				bang.Adornee = head
				bang.Parent = CatchFX.Folder()
				local l = UIKit.Label(bang, "!", { TextColor3 = Color3.fromRGB(255, 225, 60) })
				UIKit.Pop(l, 0.2, 0.3)
				Debris:AddItem(bang, 1.4)
				table.insert(cleanups, function()
					bang:Destroy()
				end)
			end
			if o.remoteTag then
				local tag = Instance.new("BillboardGui")
				tag.Name = "CatchTag"
				tag.Size = UDim2.new(6, 0, 1.3, 0)
				tag.StudsOffset = Vector3.new(0, 3.4, 0)
				tag.MaxDistance = 90
				tag.LightInfluence = 0
				tag.Adornee = head
				tag.Parent = CatchFX.Folder()
				UIKit.Label(tag, info.Def.Name, { Size = UDim2.fromScale(1, 0.6), TextColor3 = color })
				UIKit.Label(tag, string.upper(info.Rarity.Name), { Size = UDim2.fromScale(1, 0.4), Position = UDim2.fromScale(0, 0.6), TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3) })
				table.insert(cleanups, function()
					tag:Destroy()
				end)
			end
		end
		if o.onPhase then
			task.spawn(o.onPhase, phase)
		end
	end

	-- current blended keyframe value of a joint
	local function jointAt(j: string, t: number): CFrame
		local x, y, z, ty
		local phase = phaseAt(t)
		if phase == "tug" then
			x, y, z, ty = blendJoint(REST, KEY_TUG, j, smooth(t / 0.2))
			if j == "RS" or j == "LS" then
				x += math.sin(t * 30) * 2.5 -- straining
			end
		elseif phase == "yank" then
			x, y, z, ty = blendJoint(KEY_TUG, KEY_YANK, j, ease((t - tugEnd) / 0.15))
		elseif phase == "show" then
			x, y, z, ty = blendJoint(KEY_YANK, KEY_SHOW, j, smooth((t - yankEnd) / SHOW_BLEND))
			if j == "Root" and tier >= 4 then
				local hp = (t - yankEnd - 0.1) / 0.35
				if hp > 0 and hp < 1 then
					ty += math.sin(hp * math.pi) * 0.8 -- happy hop
				end
			end
		else
			local p = (t - (stowAt :: number)) / STOW
			if p < 0.5 then
				x, y, z, ty = blendJoint(KEY_SHOW, KEY_STOW, j, smooth(p / 0.5))
			else
				x, y, z, ty = blendJoint(KEY_STOW, REST, j, smooth((p - 0.5) / 0.5))
				if j == "Root" then
					ty += math.sin(math.clamp((p - 0.5) / 0.5, 0, 1) * math.pi) * 0.2 -- stretch
				end
			end
		end
		return CFrame.new(0, ty, 0) * CFrame.fromEulerAnglesYXZ(math.rad(x), math.rad(y), math.rad(z))
	end

	-- rod direction (world) for a phase
	local function rodDir(phase: string, t: number): Vector3
		if phase == "tug" then
			return (look0 + UP * (0.15 + math.sin(t * 22) * 0.12)).Unit -- dips toward the water
		elseif phase == "yank" then
			return (UP - look0 * 0.45 + right0 * 0.15).Unit -- whipped up over the right shoulder
		elseif class == "massive" then
			return (UP - look0 * 0.9 + right0 * 0.25).Unit -- tucked behind
		end
		return (UP + right0 * 0.12 - look0 * 0.05).Unit -- upright in the right hand, clear of the face
	end

	local function holdCF(t: number): CFrame
		local f, r = look0, right0
		if class == "massive" then
			local mid = if rh and lh then (rh.Position + lh.Position) * 0.5 else root.Position + UP
			-- cradled at chest height (hands on its upper flank), the face stays visible above it
			local pos = mid - UP * (fishH * 0.18) + f * (fishW * 0.5 + 0.3)
			return CFrame.lookAt(pos, pos - r) * CFrame.Angles(math.rad(6), 0, math.sin(t * 2) * 0.03)
		end
		local hand = if lh then lh.Position else root.Position + UP
		local pos = hand - UP * (len * 0.42) + f * 0.35
		return CFrame.lookAt(pos, pos + UP, r) * CFrame.Angles(0, 0, math.sin(t * 3) * 0.06)
	end

	-- joints after the Animator, before physics
	table.insert(conns, RunService.PreSimulation:Connect(function()
		if pose.Done or not char.Parent then
			return
		end
		local t = pose.T
		for name, j in joints do
			j.Transform = jointAt(name, t)
		end
		if face and excited and pose.Phase == "show" then
			for k, v in FACE_PROPS do
				pcall(function()
					if faceOld[k] == nil then
						faceOld[k] = (face :: any)[k]
					end
					(face :: any)[k] = v
				end)
			end
		end
	end))

	-- fish + rod follow the posed hands (after physics)
	table.insert(conns, RunService.PostSimulation:Connect(function(dt)
		if pose.Done then
			return
		end
		if not char.Parent or not root.Parent then
			pose:Stop()
			return
		end
		local speed = if o.speed then (o.speed :: (string) -> number)(pose.Phase) else 1
		local t = pose.T + math.min(dt, 0.05) * speed
		pose.T = t
		if not stowAt and t >= yankEnd + hold then
			stowAt = t
		end
		if stowAt and t >= (stowAt :: number) + STOW then
			pose:Stop()
			return
		end
		local phase = phaseAt(t)
		if phase ~= lastPhase then
			lastPhase = phase
			pose.Phase = phase
			if phase == "yank" then
				yankFrom = fish:GetPivot()
			end
			onEnter(phase)
		end

		-- rod
		if rodWeld and rodWeld.Parent and rh then
			if phase == "stow" then
				if rodC0 then
					rodWeld.C0 = rodC0
				end
			else
				local dir: Vector3
				if phase == "tug" then
					dir = rodDir("tug", t)
				elseif phase == "yank" then
					dir = rodDir("tug", t):Lerp(rodDir("yank", t), ease((t - tugEnd) / 0.15))
				else
					dir = rodDir("yank", t):Lerp(rodDir("show", t), smooth((t - yankEnd) / SHOW_BLEND))
				end
				local holdPoint = (rh.CFrame * CFrame.new(0, -0.25, -0.1)).Position
				rodWeld.C0 = rh.CFrame:ToObjectSpace(CFrame.lookAt(holdPoint, holdPoint + dir.Unit, right0))
			end
		end

		-- fish
		local cf: CFrame
		if phase == "tug" then
			local custom = if o.tugFish then (o.tugFish :: (number) -> CFrame?)(t) else nil
			if custom then
				cf = custom
			else
				local sink = if realWater then fishH * 0.2 else fishH + 3
				local pos = water + UP * (-sink + math.abs(math.sin(t * 12)) * 0.3)
				cf = CFrame.lookAt(pos, pos + right0) * CFrame.Angles(0, math.sin(t * 20) * 0.5, 0)
			end
		elseif phase == "yank" then
			local p = ease((t - tugEnd) / YANK)
			local goal = holdCF(t)
			local from = yankFrom or goal
			local arc = math.sin(p * math.pi)
			cf = from:Lerp(goal, p) + UP * arc * (3 + len * 0.3) + look0 * arc * 1.5
			cf *= CFrame.Angles(0, (1 - p) * math.pi * 2, 0)
		elseif phase == "show" then
			cf = holdCF(t)
		else
			local p = math.clamp((t - (stowAt :: number)) / STOW, 0, 1)
			local pocket = root.Position - UP * 0.6 - right0 * 0.7
			local from = holdCF(t)
			cf = from:Lerp(CFrame.new(pocket) * from.Rotation, p * p)
			if not fishFrozen then
				fish:ScaleTo(math.max(0.05, 1 - p * 0.95))
			end
			if p > 0.6 and not poofed then
				poofed = true
				hook("Poof", pocket, color)
				fishFrozen = true
				fish:ScaleTo(0.05)
				for _, d in fish:GetDescendants() do
					if d:IsA("BasePart") then
						d.Transparency = 1
					end
				end
			end
		end
		fish:PivotTo(cf)
	end))

	fish:PivotTo(CFrame.new(water - UP * (fishH + 3)))
	return pose :: Pose
end

-- Another player's catch: the same keyframes and fish, no camera, small name tag over the head.
function CatchCinematic.ShowRemote(other: Player, key: string, weight: number)
	if other == player then
		return
	end
	local info = FishLogic.Info(key)
	local char = other.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not info or type(weight) ~= "number" or not char or not root then
		return
	end
	if (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > REMOTE_RANGE then
		return
	end
	local n = 0
	for _ in active do
		n += 1
	end
	if n >= MAX_REMOTE_POSES then
		return
	end
	CatchCinematic.Pose(char, info, weight, {
		tug = if info.Tier >= 6 then MYTHIC_TUG else TUG,
		hold = if info.Tier >= 6 then MYTHIC_HOLD else BUBBLE_TIME,
		remoteTag = true,
	})
end

---------------------------------------------------------------------
-- The catcher's screen: speech bubble at the bottom + floating value
---------------------------------------------------------------------
local LINES = {
	{ "Not bad for a Tuesday!", "Every legend starts small.", "A fish is a fish!" },
	{ "Ooh, that's a nice one!", "The fish are biting today!", "Into the bucket you go!" },
	{ "Now we're talking!", "Grandpa would be proud!", "Look at those scales!" },
	{ "This one's going in the bunker!", "Whoa, look at the size of it!", "My arms are shaking!" },
	{ "I've only seen these in books!", "Somebody get a camera!", "The whole island will hear about this!" },
	{ "Nobody's going to believe this!", "The sea itself gave this one up!", "Is this... even a fish?!" },
}

local function speechBubble(info: any, autoClose: number, onClose: () -> ()): () -> ()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local closed = false
	local gui: ScreenGui? = nil
	local conn: RBXScriptConnection? = nil
	local function close()
		if closed then
			return
		end
		closed = true
		if conn then
			conn:Disconnect()
		end
		if gui then
			local g = gui
			local box = g:FindFirstChild("Bubble") :: Frame?
			if box then
				local tw = TweenService:Create(UIKit.ScaleOf(box), TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 })
				tw:Play()
			end
			Debris:AddItem(g, 0.14)
		end
		task.spawn(onClose)
	end
	if not pg then
		task.delay(autoClose, close)
		return close
	end
	local color: Color3 = info.Rarity.Color
	local g = Instance.new("ScreenGui")
	g.Name = "CatchBubble"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 25
	g.Parent = pg
	gui = g
	local box = UIKit.Frame(g, { Name = "Bubble", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromScale(0.5, 0.15), BackgroundColor3 = Color3.fromRGB(255, 252, 240) })
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(300, 92)
	limit.MaxSize = Vector2.new(640, 150)
	limit.Parent = box
	UIKit.Corner(box, 28)
	UIKit.StrokeOn(box, 4, color:Lerp(Color3.fromRGB(25, 35, 70), 0.35))
	local hex = color:ToHex()
	local lines = LINES[info.Tier] or LINES[1]
	UIKit.Label(box, string.format('I caught a <font color="#%s">%s</font>!', hex, info.Def.Name), {
		Size = UDim2.fromScale(0.9, 0.42), Position = UDim2.fromScale(0.05, 0.1), TextColor3 = Color3.fromRGB(45, 50, 80), NoStroke = true,
	})
	UIKit.Label(box, lines[math.random(1, #lines)], {
		Size = UDim2.fromScale(0.9, 0.28), Position = UDim2.fromScale(0.05, 0.56), TextColor3 = Color3.fromRGB(95, 100, 130), NoStroke = true, Font = UIKit.BodyFont,
	})
	local pill = UIKit.Frame(box, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 24, 0, 0), Size = UDim2.fromScale(0.28, 0.3), BackgroundColor3 = color })
	UIKit.Corner(pill, 12)
	UIKit.StrokeOn(pill, 3)
	UIKit.Label(pill, string.upper(info.Rarity.Name), { Size = UDim2.fromScale(0.9, 0.8), Position = UDim2.fromScale(0.05, 0.1) })
	UIKit.Label(box, "▼", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.98), Size = UDim2.fromOffset(22, 16), TextColor3 = Color3.fromRGB(245, 160, 30), NoStroke = true })
	UIKit.Pop(box, 0.6, 0.3)
	conn = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			close()
		end
	end)
	task.delay(autoClose, close)
	return close
end

-- Floating "NEW!" + sell value beside the head (local only).
local function floatingText(char: Model, data: { [string]: any }, side: number)
	local head = char:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "CatchValue"
	bb.Size = UDim2.new(4, 0, 1.6, 0)
	bb.StudsOffset = Vector3.new(side, 0.6, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 90
	bb.Adornee = head
	bb.Parent = CatchFX.Folder()
	if data.isNew then
		UIKit.Label(bb, "NEW!", { Size = UDim2.fromScale(1, 0.45), TextColor3 = Color3.fromRGB(255, 220, 60), Rotation = -6 })
	end
	UIKit.Label(bb, "+" .. FishLogic.Money(data.value or 0), { Size = UDim2.fromScale(1, 0.55), Position = UDim2.fromScale(0, 0.45), TextColor3 = Color3.fromRGB(110, 235, 110) })
	TweenService:Create(bb, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(side, 1.8, 0) }):Play()
	Debris:AddItem(bb, 2.4)
end

---------------------------------------------------------------------
-- The catcher's own sequence (camera only on this client)
---------------------------------------------------------------------
local busy = false
local stopCurrent: (() -> ())? = nil

function CatchCinematic.Busy(): boolean
	return busy
end

function CatchCinematic.StopLocal()
	if stopCurrent then
		stopCurrent()
	end
end

-- data = the "Caught" payload {key, weight, value, isNew}; water = where the fish bit.
function CatchCinematic.PlayLocal(info: any, data: { [string]: any }, waterPos: Vector3?, realBite: boolean?)
	CatchCinematic.StopLocal()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not char or not root or not head then
		return
	end
	local weight: number = data.weight
	local tier: number = info.Tier
	local color: Color3 = info.Rarity.Color
	local len = CatchCinematic.Length(info.Def, weight)
	local class = CatchCinematic.SizeClass(len)
	local mythic = tier >= 6
	local legendary = tier == 5
	local cam = workspace.CurrentCamera
	local startCF = cam.CFrame
	local startFov = cam.FieldOfView
	local root0 = root.Position
	local look = flat(root.CFrame.LookVector, Vector3.new(0, 0, -1))
	local right = look:Cross(UP)
	local water: Vector3
	if waterPos then
		water = waterPos
	else
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char, CatchFX.Folder() }
		local ahead = root0 + look * 10
		local hit = workspace:Raycast(ahead + UP * 20, -UP * 60, params)
		water = if hit then hit.Position else ahead - UP * 3
	end
	local dirW = flat(water - root0, look)

	busy = true
	local finished = false
	local cleanups: { () -> () } = {}
	local conns: { RBXScriptConnection } = {}
	local pose: Pose? = nil
	local closeBubble: (() -> ())? = nil
	local T = 0
	local endAt: number? = nil
	local fov = startFov
	local swelled, bursted = false, false

	local function add(c: (() -> ())?)
		if c then
			table.insert(cleanups, c)
		end
	end

	local function finish()
		if finished then
			return
		end
		finished = true
		RunService:UnbindFromRenderStep("CatchCinematicCam")
		for _, c in conns do
			c:Disconnect()
		end
		if closeBubble then
			closeBubble()
		end
		if pose then
			pose:Stop()
		end
		runAll(cleanups)
		cam.FieldOfView = startFov
		cam.CameraType = Enum.CameraType.Custom
		busy = false
		if stopCurrent == finish then
			stopCurrent = nil
		end
	end
	stopCurrent = finish

	-- mythic: the fish stays hidden while the water swells, then rises in slow motion
	local tugFish: ((number) -> CFrame?)? = nil
	if mythic then
		tugFish = function(t: number): CFrame?
			local f = pose and pose.Fish
			local h = if f then (f:GetAttribute("Height") :: number?) or 2 else 2
			local side = cam.CFrame.RightVector
			if t < MYTHIC_BURST then
				return CFrame.new(water - UP * (h + 4))
			end
			local p = (t - MYTHIC_BURST) / (MYTHIC_TUG - MYTHIC_BURST)
			local pos = water + UP * (-h + (h * 1.1 + 2.5) * ease(p))
			return CFrame.lookAt(pos, pos + side) * CFrame.Angles(math.rad(20) * (1 - p), p * math.pi * 0.4, math.sin(t * 5) * 0.08)
		end
	end

	pose = CatchCinematic.Pose(char, info, weight, {
		tug = if mythic then MYTHIC_TUG else TUG,
		hold = if mythic then MYTHIC_HOLD + 0.2 else SAFETY_HOLD,
		water = if waterPos then water else nil, -- no real water: the pose hides the fish until the yank
		tugFish = tugFish,
		fxDone = mythic,
		speed = if legendary then function(phase: string)
			return if phase == "yank" then 0.3 else 1 -- slow-mo yank
		end else nil,
		onPhase = function(phase: string)
			if finished then
				return
			end
			if phase == "show" then
				floatingText(char, data, if class == "massive" then 4.5 else 3)
				if mythic then
					add(hook("MythicBanner", info.Def.Name, weight))
				end
				closeBubble = speechBubble(info, if mythic then MYTHIC_HOLD else BUBBLE_TIME, function()
					if pose then
						pose:Release()
					end
				end)
			end
		end,
		onDone = function()
			if not finished and not endAt then
				endAt = T
			end
		end,
	})
	if not pose then
		finish()
		return
	end
	local thePose = pose :: Pose

	if mythic then
		-- skippable by click or tap until the showcase (there a click closes the bubble)
		table.insert(conns, UserInputService.InputBegan:Connect(function(input)
			if T > 0.3 and (thePose.Phase == "tug" or thePose.Phase == "yank") and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				finish()
			end
		end))
	end

	-- shots: each returns (camera position, focus point); blending both keeps the horizon level
	local showDist = if class == "small" then 9.5 elseif class == "medium" then 11 else math.max(13, len * 1.35)
	local function frontShot(distMul: number): (Vector3, Vector3)
		local r = root.Position
		-- aim below the body so the player + fish sit above the speech bubble
		local focus = r - UP * (if class == "massive" then 0.6 else 1.1)
		local d = showDist * distMul
		return r + look * d + right * (d * 0.15) + UP * (1 + d * 0.12), focus
	end
	local function sideShot(): (Vector3, Vector3)
		local r = root.Position
		local w = Vector3.new(water.X, math.min(water.Y, r.Y), water.Z)
		local focus = r:Lerp(w, 0.35) + UP * 1.5
		local span = (Vector3.new(water.X, r.Y, water.Z) - r).Magnitude
		return focus + right * (8 + span * 0.35) + UP * 3 - look * 2, focus
	end
	local function backShot(): (Vector3, Vector3)
		local p = startCF.Position + (root.Position - root0)
		return p, p + startCF.LookVector * 10
	end

	local camPos = startCF.Position
	local camFocus = startCF.Position + startCF.LookVector * 10

	cam.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("CatchCinematicCam", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if finished then
			return
		end
		dt = math.min(dt, 0.05)
		T += dt
		if not char.Parent or not root.Parent or (mythic and T >= MYTHIC_MAX) then
			finish()
			return
		end
		local phase = thePose.Phase
		local pt = thePose.T
		local gPos: Vector3, gFocus: Vector3
		local k = 6
		local goalFov = startFov
		local shake = 0

		if endAt then
			gPos, gFocus = backShot()
			k = 10
			if T - (endAt :: number) > 0.35 then
				cam.CFrame = CFrame.lookAt(gPos, gFocus)
				finish()
				return
			end
		elseif phase == "tug" then
			if mythic then
				if pt < MYTHIC_BURST then
					-- zoom onto the water where it bit; it swells; light shake
					if not swelled then
						swelled = true
						add(hook("WaterSwell", water, color, MYTHIC_BURST))
						UIKit.Play("Rare", 0.4, 0.6)
					end
					local p = smooth(pt / MYTHIC_BURST)
					gPos, gFocus = water - dirW * (13 - 5 * p) + UP * (6 - 2.5 * p), water
					k = 4
					shake = 0.04 + 0.1 * p
				else
					-- burst, the fish rises out of the water in slow motion
					if not bursted then
						bursted = true
						add(hook("Burst", water, color))
						add(hook("Glow", thePose.Fish, color))
						add(hook("Rays", thePose.Fish, color))
					end
					local p = (pt - MYTHIC_BURST) / (MYTHIC_TUG - MYTHIC_BURST)
					gPos = water - dirW * math.max(9, len * 1.3) + UP * 2
					gFocus = thePose.Fish:GetPivot().Position
					k = 5
					shake = 0.06 * (1 - p)
				end
			else
				gPos, gFocus = sideShot()
			end
		elseif phase == "yank" then
			if mythic then
				gPos, gFocus = frontShot(1.15)
				k = 4
			else
				local p1, f1 = sideShot()
				local p2, f2 = frontShot(1.2)
				gPos, gFocus = p1:Lerp(p2, 0.5), f1:Lerp(f2, 0.5)
				k = 5
			end
			if legendary then
				goalFov = startFov - 16 -- slow-mo zoom
			end
		else
			-- showcase (and the stow)
			gPos, gFocus = frontShot(if legendary and phase == "show" then 0.85 else 1)
			if legendary and phase == "show" then
				goalFov = startFov - 8
			end
		end

		local a = 1 - math.exp(-k * dt)
		camPos = camPos:Lerp(gPos, a)
		camFocus = camFocus:Lerp(gFocus, a)
		fov += (goalFov - fov) * a
		cam.FieldOfView = fov
		local cf = CFrame.lookAt(camPos, camFocus)
		if shake > 0 then
			local r = shakeRng
			cf = cf * CFrame.new(r:NextNumber(-1, 1) * shake, r:NextNumber(-1, 1) * shake, 0) * CFrame.Angles(r:NextNumber(-1, 1) * shake * 0.05, r:NextNumber(-1, 1) * shake * 0.05, 0)
		end
		cam.CFrame = cf
	end)

	-- safety net: never leave the camera stuck
	task.delay(if mythic then MYTHIC_MAX + 1 else 8, finish)
	table.insert(conns, player.CharacterRemoving:Connect(function()
		finish()
	end))
end

return CatchCinematic

