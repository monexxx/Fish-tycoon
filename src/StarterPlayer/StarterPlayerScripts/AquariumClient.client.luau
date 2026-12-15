--!strict
-- AquariumClient: makes displayed aquarium fish swim around their tank (client-side only,
-- so the server never has to move them). Fish far from the camera are skipped.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local ANIMATE_DISTANCE = 160

type Swimmer = {
	model: Model,
	zone: CFrame,
	size: Vector3,
	seed: number,
	last: Vector3?,
}

local swimmers: { [Model]: Swimmer } = {}

local function add(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local zone = inst:GetAttribute("ZoneCF")
	local size = inst:GetAttribute("ZoneSize")
	if typeof(zone) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return
	end
	swimmers[inst] = {
		model = inst,
		zone = zone,
		size = size,
		seed = (inst:GetAttribute("Seed") :: number?) or math.random(1, 1000),
	}
end

local function remove(inst: Instance)
	swimmers[inst :: Model] = nil
end

CollectionService:GetInstanceAddedSignal("SwimFish"):Connect(add)
CollectionService:GetInstanceRemovedSignal("SwimFish"):Connect(remove)
for _, m in CollectionService:GetTagged("SwimFish") do
	add(m)
end

-- Smooth looping path inside the tank (Lissajous curve, different for every fish).
local function pathPoint(s: Swimmer, t: number): Vector3
	local k = s.seed
	local speed = 0.18 + (k % 7) * 0.02
	local x = math.sin(t * speed * 1.0 + k) * 0.38
	local z = math.sin(t * speed * 1.37 + k * 0.7) * 0.38
	local y = math.sin(t * speed * 0.6 + k * 1.3) * 0.3
	return (s.zone * CFrame.new(x * s.size.X, y * s.size.Y, z * s.size.Z)).Position
end

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local t = os.clock()
	for model, s in swimmers do
		if not model.Parent then
			swimmers[model] = nil
		elseif (s.zone.Position - camPos).Magnitude < ANIMATE_DISTANCE then
			local p = pathPoint(s, t)
			local ahead = pathPoint(s, t + 0.25)
			local dir = ahead - p
			if dir.Magnitude > 0.001 then
				-- fish models face -Z, which is what lookAt points forward; add a little tail wiggle
				local wiggle = CFrame.Angles(0, math.sin(t * 6 + s.seed) * 0.12, 0)
				model:PivotTo(CFrame.lookAt(p, p + dir) * wiggle)
			end
		end
	end
end)

