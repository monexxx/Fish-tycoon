--!strict
-- ShoreFoam: makes the white surf lines around the island breathe in and out (client only, tweens, no per-frame work).
local TweenService = game:GetService("TweenService")

local folder = workspace:WaitForChild("Map"):WaitForChild("ShoreFoam", 30)
if not folder then
	return
end

local function animate(p: BasePart)
	if not p:IsA("BasePart") then
		return
	end
	local band = p:GetAttribute("Band") or 1
	local pos = p.Position
	-- phase follows the angle around the island so the surf rolls along the shore
	local phase = (math.atan2(pos.Z, pos.X) / (2 * math.pi) * 5) % 1
	local period = if band == 1 then 2.4 else 3.1
	local base = p.Size
	p.Transparency = if band == 1 then 0.35 else 0.6
	local info = TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, phase * period)
	TweenService:Create(p, info, {
		Transparency = if band == 1 then 0.8 else 0.95,
		Size = Vector3.new(base.X * (if band == 1 then 1.6 else 2.2), base.Y, base.Z),
	}):Play()
end

for _, p in folder:GetChildren() do
	animate(p :: BasePart)
end
folder.ChildAdded:Connect(function(p)
	animate(p :: BasePart)
end)
