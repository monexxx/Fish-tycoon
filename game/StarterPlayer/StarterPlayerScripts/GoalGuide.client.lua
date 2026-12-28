--!strict
-- GoalGuide (18 Dec): the current goal as a collapsible task card (steps with ticks, progress bar, next price),
-- plus a glowing trail of fish-scale chevrons on the ground from the player to that goal's buy pad once it is
-- affordable, and a bobbing marker above the pad. Goals reuse the rebirth checklist (BusinessGoals) and the
-- River cabin / lodge chains from GameConfig.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Client = ReplicatedStorage:WaitForChild("Client")
local ClientState = require(Client:WaitForChild("ClientState"))
local UIKit = require(Client:WaitForChild("UIKit"))

local player = Players.LocalPlayer
local screen = player:WaitForChild("PlayerGui"):WaitForChild("GameUI")

---------------------------------------------------------------------
-- Goals
---------------------------------------------------------------------
type Goal = { title: string, steps: { string } }

local function riverChain(lodge: boolean): { string }
	local out = {}
	for _, b in GameConfig.RiverButtons do
		local x = b :: any
		if not x.Extra and (x.Lodge == true) == lodge then
			table.insert(out, b.Id)
		end
	end
	return out
end
local GOALS: { Goal } = {
	{ title = "Start your fish business", steps = GameConfig.BusinessGoals },
	{ title = "Build your River Cabin", steps = riverChain(false) },
	{ title = "Grow it into a River Lodge", steps = riverChain(true) },
}

-- NIGHT (22 Dec): while the Lighthouse pad is open and not bought, the card and arrow show it (then the usual goals)
local NIGHT_IDS: { string } = {}
local nightFirst = (GameConfig :: any).NightButtons and (GameConfig :: any).NightButtons[1]
if nightFirst then
	table.insert(NIGHT_IDS, nightFirst.Id)
end
local NIGHT_GOAL: Goal = { title = "🌙 Light the Lighthouse", steps = NIGHT_IDS }

local function currentGoal(d): (Goal?, number, string?)
	local lh = (GameConfig :: any).NightButtons and (GameConfig :: any).NightButtons[1]
	if lh and GameConfig.EconomyV2 and not d.buttons[lh.Id] and d.buttons[lh.After] then
		return NIGHT_GOAL, 0, lh.Id
	end
	for _, g in GOALS do
		local done = 0
		local nextId: string? = nil
		for _, id in g.steps do
			if d.buttons[id] then
				done += 1
			elseif not nextId then
				nextId = id
			end
		end
		if nextId then
			return g, done, nextId
		end
	end
	return nil, 0, nil
end

local function stepName(id: string): string
	local b = GameConfig.ButtonById[id]
	return if b then b.Name else id
end

---------------------------------------------------------------------
-- Task card (right side, under Grandpa's card)
---------------------------------------------------------------------
local ROWS = 4
local card = UIKit.Frame(screen, {
	Name = "GoalCard", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 228),
	Size = UDim2.fromOffset(250, 40), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, ClipsDescendants = true,
})
UIKit.Corner(card, 14)
UIKit.StrokeOn(card, 3)
UIKit.Gradient(card, Color3.fromRGB(32, 120, 150), Color3.fromRGB(18, 62, 96))
local head = Instance.new("TextButton")
head.Name = "Head"
head.BackgroundTransparency = 1
head.Text = ""
head.Size = UDim2.new(1, 0, 0, 34)
head.Parent = card
local title = UIKit.Label(head, "", { Size = UDim2.new(1, -78, 0, 20), Position = UDim2.fromOffset(10, 7), TextXAlignment = Enum.TextXAlignment.Left })
local count = UIKit.Label(head, "", { Size = UDim2.fromOffset(36, 20), Position = UDim2.new(1, -60, 0, 7), TextColor3 = Color3.fromRGB(140, 255, 160) })
local fold = UIKit.Label(head, "-", { Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -22, 0, 8) })
local barBack = UIKit.Frame(card, { Name = "Bar", Position = UDim2.fromOffset(10, 34), Size = UDim2.new(1, -20, 0, 8), BackgroundColor3 = Color3.fromRGB(10, 30, 50) })
UIKit.Corner(barBack, 4)
local barFill = UIKit.Frame(barBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(110, 235, 120) })
UIKit.Corner(barFill, 4)
local rows: { Frame } = {}
for i = 1, ROWS do
	local r = UIKit.Frame(card, { Name = "Step" .. i, Position = UDim2.fromOffset(8, 48 + (i - 1) * 28), Size = UDim2.new(1, -16, 0, 24),
		BackgroundColor3 = Color3.fromRGB(10, 30, 50), BackgroundTransparency = 0.55 })
	UIKit.Corner(r, 8)
	UIKit.Label(r, "", { Name = "Mark", Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(4, 3) })
	UIKit.Label(r, "", { Name = "Text", Size = UDim2.new(1, -96, 0, 18), Position = UDim2.fromOffset(26, 3), TextXAlignment = Enum.TextXAlignment.Left })
	local price = UIKit.Frame(r, { Name = "Price", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -3, 0.5, 0), Size = UDim2.fromOffset(62, 18),
		BackgroundColor3 = Color3.fromRGB(60, 190, 80) })
	UIKit.Corner(price, 6)
	UIKit.Label(price, "", { Name = "Text", Size = UDim2.new(1, -6, 1, -2), Position = UDim2.fromOffset(3, 1) })
	rows[i] = r
end
-- V2: the "Next" line under the steps = GameConfig.GuideNext (same pick as the arrow, top hint and Notice Board)
local V2 = GameConfig.EconomyV2 == true
local nextRow = UIKit.Frame(card, { Name = "NextRow", Position = UDim2.fromOffset(8, 48 + ROWS * 28), Size = UDim2.new(1, -16, 0, 24),
	BackgroundColor3 = Color3.fromRGB(40, 150, 70), BackgroundTransparency = 0.25, Visible = V2 })
UIKit.Corner(nextRow, 8)
local nextText = UIKit.Label(nextRow, "", { Name = "Text", Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(6, 3), TextXAlignment = Enum.TextXAlignment.Left })
nextText.RichText = true
local folded = false
local function size()
	card.Size = UDim2.fromOffset(250, if folded then 46 else 50 + ROWS * 28 + (if V2 then 28 else 0))
	fold.Text = if folded then "+" else "-"
end
size()
head.Activated:Connect(function()
	folded = not folded
	size()
	UIKit.Play("Click", 0.5)
end)

local targetId: string? = nil
local function refresh()
	local d = ClientState.Data
	if not d or d.plot == 0 then
		card.Visible = false
		targetId = nil
		return
	end
	local g, done, nextId = currentGoal(d)
	targetId = nextId
	local guideId: string? = nil
	if V2 and d.v2 then
		local gd, up = GameConfig.GuideNext(d)
		guideId = gd and gd.Id
		targetId = if gd and not up then gd.Id else nil -- the arrow never points at a panel upgrade
		if gd then
			local ready = (tonumber(d.money) or 0) >= gd.Cost
			nextText.Text = string.format('▶ Next: %s%s  <font color="#%s">%s</font>', gd.Name, if up then " (Upgrades)" else "",
				if ready then "8CFFA0" else "FFD860", if gd.Cost == 0 then "FREE" else FishLogic.Money(gd.Cost))
		else
			nextText.Text = "▶ Next: all built!"
		end
	end
	card.Visible = g ~= nil
	if not g or not nextId then
		return
	end
	local total = #g.steps
	title.Text = g.title
	count.Text = done .. "/" .. total
	barFill.Size = UDim2.fromScale(done / total, 1)
	-- window: the last finished step, the current one, then what comes next
	local cur = table.find(g.steps, nextId) or 1
	local first = math.clamp(cur - 1, 1, math.max(1, total - ROWS + 1))
	for i = 1, ROWS do
		local r = rows[i]
		local id = g.steps[first + i - 1]
		r.Visible = id ~= nil
		if not id then
			continue
		end
		local owned = d.buttons[id] == true
		local isNext = id == nextId
		if guideId ~= nil then isNext = id == guideId end -- V2: only the shared pick gets the ▶ (the Next line names it)
		local def = GameConfig.ButtonById[id]
		;(r:FindFirstChild("Mark") :: TextLabel).Text = if owned then "✓" elseif isNext then "▶" else "•"
		;(r:FindFirstChild("Mark") :: TextLabel).TextColor3 = if owned then Color3.fromRGB(120, 240, 130) else Color3.new(1, 1, 1)
		local text = r:FindFirstChild("Text") :: TextLabel
		text.Text = stepName(id)
		text.TextTransparency = if owned then 0.45 elseif isNext then 0 else 0.3
		r.BackgroundTransparency = if isNext then 0.2 else 0.6
		local price = r:FindFirstChild("Price") :: Frame
		price.Visible = isNext and def ~= nil
		if isNext and def then
			local ready = d.money >= def.Cost
			price.BackgroundColor3 = if ready then Color3.fromRGB(60, 190, 80) else Color3.fromRGB(230, 160, 40)
			;(price:FindFirstChild("Text") :: TextLabel).Text = if def.Cost == 0 then "FREE" else FishLogic.Money(def.Cost)
		end
	end
end
ClientState.Changed:Connect(refresh)
refresh()

---------------------------------------------------------------------
-- Guide to the next pad (19 Dec v2): a chunky Blender arrow that bobs and spins over the pad, two pulsing
-- rings on the ground around it, a name + price label, and flat chevrons flowing from the player to the pad.
-- Green when affordable, grey-blue when not. Target: the current goal's step, else the HUD's NEXT pad.
---------------------------------------------------------------------
local READY = Color3.fromRGB(70, 235, 110)
local WAIT = Color3.fromRGB(125, 155, 195)
local Meshes = ReplicatedStorage:WaitForChild("GuideMeshes")
local holder = Instance.new("Folder")
holder.Name = "GoalTrail"
holder.Parent = workspace -- client-only parts; a billboard can't adorn a part under the Camera
local SPACING, MAXN = 3.0, 70
local chevrons: { BasePart } = {}
for i = 1, MAXN do
	local c = (Meshes:WaitForChild("GuideChevron") :: BasePart):Clone()
	c.Size = Vector3.new(2.4, 0.25, 1.85)
	chevrons[i] = c
end
local marker = Instance.new("Model")
marker.Name = "Marker"
local arrow = (Meshes:WaitForChild("GuideArrow") :: BasePart):Clone()
arrow.Size = Vector3.new(3.6, 5.4, 3.6)
arrow.Parent = marker
local light = Instance.new("PointLight")
light.Range, light.Brightness = 9, 0.6
light.Parent = arrow
local glow = Instance.new("Highlight")
glow.FillTransparency = 0.7
glow.OutlineColor = Color3.new(1, 1, 1)
glow.OutlineTransparency = 0.2
glow.DepthMode = Enum.HighlightDepthMode.Occluded
glow.Parent = marker
local rings: { BasePart } = {}
for i = 1, 2 do
	local r = (Meshes:WaitForChild("GuideRing") :: BasePart):Clone()
	r.Parent = marker
	rings[i] = r
end
local tag = Instance.new("BillboardGui")
tag.Name = "GuideTag"
tag.Size = UDim2.fromOffset(200, 64)
tag.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
tag.AlwaysOnTop = true
tag.MaxDistance = 400
tag.Adornee = arrow
tag.Parent = arrow
local tagName = UIKit.Label(tag, "", { Size = UDim2.new(1, 0, 0, 30), TextSize = 24 })
local tagPrice = UIKit.Label(tag, "", { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 32), TextSize = 22 })

local function myPad(id: string): BasePart?
	for _, folderName in { "Plots", "RiverPlots" } do
		local f = workspace:FindFirstChild(folderName)
		if not f then continue end
		for _, plot in f:GetChildren() do
			if plot:GetAttribute("OwnerId") ~= player.UserId then continue end
			local built = plot:FindFirstChild("Built")
			local m = built and built:FindFirstChild("BuyButton_" .. id)
			local pad = m and m:FindFirstChild("Pad")
			if pad and pad:IsA("BasePart") then
				return pad
			end
		end
	end
	return nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- The trail walks the real route (round walls, up and down stairs) using PathfindingService.
-- The route is recomputed in the background when the player has moved or the target changed.
local PathfindingService = game:GetService("PathfindingService")
local route: { Vector3 } = {} -- ground points from the player's feet to the pad
local routeOk = false
local routeFrom: Vector3? = nil
local routeTo: Vector3? = nil
local routeBusy = false
local function recompute(from: Vector3, to: Vector3)
	if routeBusy then return end
	routeBusy = true
	task.spawn(function()
		local path = PathfindingService:CreatePath({ AgentRadius = 1.6, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 3 })
		local ok = pcall(function() path:ComputeAsync(from, to) end)
		local pts = {}
		if ok and path.Status == Enum.PathStatus.Success then
			for _, w in path:GetWaypoints() do
				table.insert(pts, w.Position)
			end
		end
		route, routeOk = pts, #pts >= 2
		routeFrom, routeTo = from, to
		routeBusy = false
	end)
end

local pad: BasePart? = nil
local padId: string? = nil
local lastFind = 0
local phase = 0
local reduced = false
pcall(function()
	reduced = (game:GetService("UserGameSettings") :: any).ReducedMotion == true
end)
local function hideAll()
	for _, c in chevrons do c.Parent = nil end
	marker.Parent = nil
	tag.Enabled = false
end
local function setGuided(p: BasePart?)
	-- GameUI hides its own price tag on the pad the guide is marking
	if pad and pad ~= p then pad:SetAttribute("Guided", nil) end
	if p then p:SetAttribute("Guided", true) end
end
RunService.RenderStepped:Connect(function(dt)
	local d = ClientState.Data
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local now = os.clock()
	if now - lastFind > 0.5 then
		lastFind = now
		rayParams.FilterDescendantsInstances = { holder, char :: Instance }
		local found, foundId = nil, nil
		if d and root then
			for _, id in (if V2 and d.v2 then { targetId } else { targetId, d.nextButton }) do
				local p = if id then myPad(id) else nil
				if p and (p.Position - root.Position).Magnitude < 400 then
					found, foundId = p, id
					break
				end
			end
		end
		setGuided(found)
		pad, padId = found, foundId
	end
	local def = padId and GameConfig.ButtonById[padId]
	if not (d and root and pad and pad.Parent and def) then
		hideAll()
		return
	end
	local ready = d.money >= def.Cost
	local color = if ready then READY else WAIT
	local from, to = (root :: BasePart).Position, (pad :: BasePart).Position
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local len = flat.Magnitude
	-- arrow, rings and label
	local bob = if reduced then 0 else math.sin(now * 2.6) * 0.8
	local spin = if reduced then 0 else now * 1.2
	arrow.Color = color
	light.Color = color
	glow.FillColor = color
	local ps = (pad :: BasePart).Size
	local cyl = (pad :: any).Shape == Enum.PartType.Cylinder -- pads are cylinders lying on their X axis
	local padH = if cyl then ps.X else ps.Y
	local padR = if cyl then math.max(ps.Y, ps.Z) else math.max(ps.X, ps.Z)
	local gy = to.Y + padH / 2 + 0.06
	arrow.CFrame = CFrame.new(to.X, gy + 9.5 + bob, to.Z) * CFrame.Angles(0, spin, 0)
	for i, r in rings do
		local t = if reduced then 0.5 else ((now * 0.7 + (i - 1) * 0.5) % 1)
		local dia = padR * (1.1 + 1.3 * t)
		r.Size = Vector3.new(dia, 0.12, dia)
		r.CFrame = CFrame.new(to.X, gy, to.Z)
		r.Color = color
		r.Transparency = 0.1 + 0.85 * t
	end
	marker.Parent = holder
	tag.Enabled = true
	tagName.Text = def.Name
	tagPrice.Text = if def.Cost == 0 then "FREE" elseif ready then FishLogic.Money(def.Cost) else FishLogic.Money(def.Cost) .. "  (save up)"
	tagPrice.TextColor3 = if ready then Color3.fromRGB(150, 255, 160) else Color3.fromRGB(200, 215, 240)
	-- chevrons on the ground, flowing toward the pad along the walkable route
	if len < 6 and math.abs(to.Y - from.Y) < 4 then
		for _, c in chevrons do c.Parent = nil end
		return
	end
	local hum = (char :: Model):FindFirstChildOfClass("Humanoid")
	local feetPos = from - Vector3.new(0, (root :: BasePart).Size.Y / 2 + (if hum then hum.HipHeight else 2), 0)
	local goal = Vector3.new(to.X, gy, to.Z)
	if routeFrom == nil or (routeFrom - feetPos).Magnitude > 2.5 or (routeTo :: Vector3 - goal).Magnitude > 1 then
		recompute(feetPos, goal)
	end
	-- No route (e.g. the pad is somewhere you can't walk yet): show no trail rather than one through walls.
	if not routeOk or #route < 2 then
		for _, c in chevrons do c.Parent = nil end
		return
	end
	-- the polyline: the player's feet now, then the route's points that are still ahead of them
	local pts = { feetPos }
	local start = 2
	for k = 2, #route do
		if (route[k] - feetPos).Magnitude < 2 then start = k + 1 end
	end
	for k = start, #route do table.insert(pts, route[k]) end
	if #pts < 2 then
		for _, c in chevrons do c.Parent = nil end
		return
	end
	local cum = { 0 }
	for k = 2, #pts do cum[k] = cum[k - 1] + (pts[k] - pts[k - 1]).Magnitude end
	local total = cum[#pts]
	phase = (phase + dt * (if reduced then 0 else 5)) % SPACING
	local n = math.min(MAXN, math.max(0, math.floor((total - 4) / SPACING)))
	local seg = 2
	for i = 1, MAXN do
		local c = chevrons[i]
		if i > n then
			c.Parent = nil
			continue
		end
		local dist = 2.5 + (i - 1) * SPACING + phase
		while seg < #pts and cum[seg] < dist do seg += 1 end
		local a, b = pts[seg - 1], pts[seg]
		local segLen = cum[seg] - cum[seg - 1]
		local t = if segLen > 0 then math.clamp((dist - cum[seg - 1]) / segLen, 0, 1) else 0
		local pos = a:Lerp(b, t) + Vector3.new(0, 0.45, 0)
		local f = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local dir = if f.Magnitude > 0.05 then f.Unit elseif len > 0.05 then flat.Unit else Vector3.zAxis
		c.CFrame = CFrame.lookAt(pos, pos - dir) -- the mesh points along its +Z
		c.Color = color
		local fade = math.clamp(math.min(dist, total - dist - 2) / 5, 0, 1)
		c.Transparency = 1 - 0.9 * fade
		c.Parent = holder
	end
end)
