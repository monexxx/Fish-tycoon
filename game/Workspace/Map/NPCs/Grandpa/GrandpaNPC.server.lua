-- GrandpaNPC: idle sway, and a wave when a player walks up to him.
local Players = game:GetService("Players")
local rig = script.Parent
local hum = rig:WaitForChild("Humanoid") :: Humanoid
local root = rig:WaitForChild("HumanoidRootPart") :: BasePart
local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)

local function load(id: string, prio: Enum.AnimationPriority, looped: boolean): AnimationTrack
	local a = Instance.new("Animation")
	a.AnimationId = id
	local t = animator:LoadAnimation(a)
	t.Priority = prio
	t.Looped = looped
	return t
end

local idle = load("rbxassetid://507766388", Enum.AnimationPriority.Idle, true) -- R15 idle
local wave = load("rbxassetid://507770239", Enum.AnimationPriority.Action, false) -- R15 wave
idle:Play(0.3)

local WAVE_RANGE = 22
local lastWave: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p) lastWave[p] = nil end)

while rig.Parent do
	task.wait(0.5)
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and (hrp.Position - root.Position).Magnitude < WAVE_RANGE then
			if now - (lastWave[p] or 0) > 20 and not wave.IsPlaying then
				lastWave[p] = now
				wave:Play(0.2)
			end
		end
	end
end
