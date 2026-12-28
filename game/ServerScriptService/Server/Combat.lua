--!strict
-- Combat: the tycoon Blaster and Capture the Flag
-- (grab the flag in the middle of the island, run it to your own plot = +30% money boost).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))

local Combat = {}
local BL = GameConfig.Blaster
local FL = GameConfig.Flag

---------------------------------------------------------------------
-- Blaster
---------------------------------------------------------------------
local function part(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

-- The toy water gun modelled in Blender (ServerStorage.WaterGunTool: green body, purple tank,
-- yellow nozzle). Points along -Z; its invisible Muzzle part is where the water comes out.
local function makeBlaster(): Tool
	local template = game:GetService("ServerStorage"):FindFirstChild("WaterGunTool")
	if template and template:IsA("Tool") then
		local gun = template:Clone()
		gun.Name = "Blaster"
		gun.TextureId = "rbxassetid://98492410212531"
		gun:SetAttribute("Blaster", true)
		return gun
	end
	-- fallback: the old blocky blaster
	local tool = Instance.new("Tool")
	tool.Name = "Blaster"
	tool.TextureId = "rbxassetid://98492410212531"
	tool.CanBeDropped = false
	tool.ToolTip = "Shoot other players!"
	tool:SetAttribute("Blaster", true)
	local handle = part(tool, { Name = "Handle", Size = Vector3.new(0.5, 1.1, 0.6), Color = Color3.fromRGB(60, 60, 70) })
	local cf = handle.CFrame
	local body = part(tool, { Name = "Body", Size = Vector3.new(0.7, 0.8, 2.2), CFrame = cf * CFrame.new(0, 0.7, -0.55), Color = Color3.fromRGB(255, 140, 40) })
	local tank = part(tool, { Name = "Tank", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.3, 0.6, 0.6), CFrame = cf * CFrame.new(0, 1.25, -0.4) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(60, 140, 255) })
	local barrel = part(tool, { Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.45, 0.45), CFrame = cf * CFrame.new(0, 0.75, -2.05) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(245, 245, 245) })
	local muzzle = part(tool, { Name = "Muzzle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 0.5, 0.5), CFrame = cf * CFrame.new(0, 0.75, -2.55) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(80, 255, 120), Material = Enum.Material.Neon })
	for _, p in { body, tank, barrel, muzzle } do
		weld(handle, p)
	end
	local att = Instance.new("Attachment")
	att.Name = "MuzzleAttachment"
	att.Parent = muzzle
	-- hold it level, pointing forward
	tool.Grip = CFrame.new(0, 0.2, 0) -- handle upright in the hand, barrel forward (measured in a playtest)
	return tool
end

function Combat.SyncBlaster(player: Player)
	local d = Data.Get(player)
	local backpack = player:FindFirstChild("Backpack")
	if not d or not d.buttons.Blaster then
		for _, container in {backpack, player.Character} do
			if container then
				for _, item in container:GetChildren() do
					if item:IsA("Tool") and item:GetAttribute("Blaster") then item:Destroy() end
				end
			end
		end
		return
	end
	if not backpack or backpack:FindFirstChild("Blaster") then
		return
	end
	if player.Character and player.Character:FindFirstChild("Blaster") then
		return
	end
	makeBlaster().Parent = backpack
end

local lastShot: { [Player]: number } = {}
local lastAttacker: { [Humanoid]: { player: Player, t: number } } = {}

local shotParams = RaycastParams.new()
shotParams.FilterType = Enum.RaycastFilterType.Exclude

local function onShoot(player: Player, target: any)
	if typeof(target) ~= "Vector3" or target.X ~= target.X or target.Magnitude > 1e6 then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local tool = char and char:FindFirstChild("Blaster")
	if not char or not hum or hum.Health <= 0 or not head or not tool then
		return
	end
	local now = os.clock()
	if now - (lastShot[player] or 0) < BL.Cooldown * 0.8 then
		return
	end
	lastShot[player] = now
	local origin = head.Position
	local dir = target - origin
	if dir.Magnitude < 0.1 then
		return
	end
	dir = dir.Unit * BL.Range
	-- skip water surfaces and fishing bobbers; stop at the first real thing
	local exclude: { Instance } = { char }
	local bobbers = workspace:FindFirstChild("Bobbers")
	if bobbers then
		table.insert(exclude, bobbers)
	end
	local hit: RaycastResult? = nil
	for _ = 1, 4 do
		shotParams.FilterDescendantsInstances = exclude
		hit = workspace:Raycast(origin, dir, shotParams)
		if hit and (hit.Instance:GetAttribute("WaterId") or hit.Instance.Transparency >= 0.95) then
			table.insert(exclude, hit.Instance)
			hit = nil
		else
			break
		end
	end
	local endPos = if hit then hit.Position else origin + dir
	local hitPlayer = false
	if hit then
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		local victimHum = model and model:FindFirstChildOfClass("Humanoid")
		if victimHum and victimHum.Health > 0 and model ~= char then
			local victim = Players:GetPlayerFromCharacter(model)
			if victim then
				hitPlayer = not model:FindFirstChildOfClass("ForceField")
				lastAttacker[victimHum] = { player = player, t = now }
				victimHum:TakeDamage(BL.Damage) -- ForceField blocks this
			end
		end
	end
	Net.Events.Shot:FireAllClients(player.UserId, endPos, hitPlayer)
end

---------------------------------------------------------------------
-- Capture the Flag
---------------------------------------------------------------------
type FlagState = "home" | "carried" | "dropped" | "away"
local flagState: FlagState = "home"
local carrier: Player? = nil
local droppedAt = 0
local lastDropper: Player? = nil
local flagModel: Model? = nil
local flagRoot: BasePart? = nil
local carryWeld: Weld? = nil
local homeCf = CFrame.new(0, 6, 25)

local function setStatus(text: string)
	local folder = workspace:FindFirstChild("FlagRuntime")
	if folder then
		folder:SetAttribute("State", flagState)
		folder:SetAttribute("Carrier", if carrier then carrier.DisplayName else "")
		folder:SetAttribute("Status", text)
	end
end

local function broadcast(text: string, kind: string?)
	for _, p in Players:GetPlayers() do
		Net.Toast(p, text, kind)
	end
end

-- The flag: pole + red banner with a fish emblem, glow and a highlight so it's easy to spot.
local function buildFlag(): Model
	local m = Instance.new("Model")
	m.Name = "Flag"
	local pole = part(m, { Name = "Pole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8, 0.35, 0.35), CFrame = CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(240, 240, 240), Material = Enum.Material.Metal })
	local knob = part(m, { Name = "Knob", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), CFrame = CFrame.new(0, 4.1, 0), Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Neon })
	local cloth = part(m, { Name = "Cloth", Size = Vector3.new(0.15, 2.4, 3.4), CFrame = CFrame.new(0, 2.6, -1.85), Color = Color3.fromRGB(235, 50, 60) })
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.CanvasSize = Vector2.new(170, 120)
		gui.Parent = cloth
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Text = "🐟"
		l.TextScaled = true
		l.Font = Enum.Font.GothamBold
		l.Parent = gui
	end
	weld(pole, knob)
	weld(pole, cloth)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 90, 90)
	light.Range = 12
	light.Brightness = 2
	light.Parent = cloth
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1
	hl.OutlineColor = Color3.fromRGB(255, 230, 80)
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = m
	local tag = Instance.new("BillboardGui")
	tag.Name = "Tag"
	tag.Size = UDim2.fromOffset(140, 30)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 5.4, 0)
	tag.MaxDistance = 140
	tag.LightInfluence = 0
	tag.Parent = pole
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	tl.Font = Enum.Font.FredokaOne
	tl.TextScaled = true
	tl.TextColor3 = Color3.fromRGB(255, 230, 80)
	tl.Text = "🚩 FLAG"
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Parent = tl
	tl.Parent = tag
	m.PrimaryPart = pole
	-- the pole cylinder lies along X; make the model's pivot upright
	pole.PivotOffset = CFrame.Angles(0, 0, math.rad(-90))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == pole
		end
	end
	return m
end

local function placeFlag(cf: CFrame)
	local root = flagRoot :: BasePart
	if carryWeld then
		carryWeld:Destroy()
		carryWeld = nil
	end
	root.Anchored = true
	local fm = flagModel :: Model
	fm.Parent = workspace:FindFirstChild("FlagRuntime")
	fm:PivotTo(cf)
end

local function returnHome(text: string?)
	carrier = nil
	flagState = "home"
	placeFlag(homeCf)
	setStatus("At the arena")
	if text then
		broadcast(text)
	end
end

local function pickUp(player: Player)
	local char = player.Character
	local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso or not flagRoot then
		return
	end
	carrier = player
	flagState = "carried"
	local root = flagRoot :: BasePart
	root.Anchored = false
	-- on the back, banner sticking out behind the player
	local backOffset = CFrame.new(0, 2.2, 0.9) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(15), 0, 0)
	local fm = flagModel :: Model
	fm:PivotTo(torso.CFrame * backOffset)
	local w = Instance.new("Weld")
	w.Part0 = torso
	w.Part1 = root
	w.C0 = backOffset
	w.C1 = root.PivotOffset
	w.Parent = root
	carryWeld = w
	root:SetNetworkOwner(player)
	setStatus(player.DisplayName .. " has it!")
	broadcast("🚩 " .. player.DisplayName .. " grabbed the flag! Blast them!")
	if player:GetAttribute("PlotIndex") == nil then
		Net.Toast(player, "Claim a plot, then run the flag to it!", "error")
	else
		Net.Toast(player, "🏃 Run the flag to YOUR plot for +30% money!", "success")
	end
end

local function drop(reasonText: string?)
	local p = carrier
	if flagState ~= "carried" or not p then
		return
	end
	local pos = (flagRoot :: BasePart).Position
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		pos = root.Position
	end
	-- far away (another zone) or in the water: just send it home
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { flagModel :: Model, char :: any }
	local ground = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
	if not ground or ground.Instance:GetAttribute("WaterId") or (pos - homeCf.Position).Magnitude > 550 then
		returnHome("🚩 The flag went back to the arena.")
		return
	end
	carrier = nil
	lastDropper = p
	flagState = "dropped"
	droppedAt = os.clock()
	placeFlag(CFrame.new(ground.Position + Vector3.new(0, 4, 0)))
	setStatus("Dropped! Grab it!")
	if reasonText then
		broadcast(reasonText)
	end
end

local function insideOwnPlot(player: Player, pos: Vector3): boolean
	local idx = player:GetAttribute("PlotIndex")
	if not idx then
		return false
	end
	local plot = workspace:FindFirstChild("Plots") and workspace.Plots:FindFirstChild("Plot" .. tostring(idx))
	local origin = plot and plot:GetAttribute("Origin")
	if typeof(origin) ~= "CFrame" then
		return false
	end
	local half = 64
	local lp = origin:PointToObjectSpace(pos)
	return math.abs(lp.X) <= half and math.abs(lp.Z) <= half and lp.Y < 30
end

local function capture(player: Player)
	local d = Data.Get(player)
	if d then
		local now = os.time()
		local cur = math.max((d :: any).flagBoost, now)
		local pd = d :: any
		pd.flagBoost = math.min(cur + FL.BoostSeconds, now + FL.MaxSeconds)
		Data.Changed(player)
	end
	Net.Events.Effect:FireClient(player, "FlagCaptured")
	broadcast("🏆 " .. player.DisplayName .. " captured the flag! +30% money for 10 min!", "success")
	carrier = nil
	flagState = "away"
	if carryWeld then
		carryWeld:Destroy()
		carryWeld = nil
	end
	local fm = flagModel :: Model
	fm.Parent = nil
	setStatus("Captured! Back soon...")
	task.delay(FL.RespawnSeconds, function()
		if flagState == "away" then
			returnHome("🚩 A new flag is up in the arena!")
		end
	end)
end

-- Admin: put the flag back on its stand right now.
function Combat.ResetFlag()
	if not flagRoot then
		return -- Capture the Flag is off
	end
	returnHome("🛠️ The flag was reset by an admin.")
end

local function flagLoop()
	if not flagRoot then
		return
	end
	if flagState == "carried" then
		local p = carrier :: Player
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p.Parent or not hum or hum.Health <= 0 or not root or not carryWeld or not carryWeld.Parent then
			drop("💥 " .. p.DisplayName .. " dropped the flag!")
			return
		end
		if (root.Position - homeCf.Position).Magnitude > 550 then
			returnHome("🚩 The flag went back to the arena.")
		elseif insideOwnPlot(p, root.Position) then
			capture(p)
		end
		return
	end
	if flagState == "dropped" and os.clock() - droppedAt > FL.DropReturnSeconds then
		returnHome("🚩 The flag went back to the arena.")
		return
	end
	if flagState == "home" or flagState == "dropped" then
		local flagPos = (flagRoot :: BasePart).Position
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Health > 0 and root and (root.Position - flagPos).Magnitude < 6 then
				local justDropped = flagState == "dropped" and p == lastDropper and os.clock() - droppedAt < 2
				if not justDropped then
					pickUp(p)
					return
				end
			end
		end
	end
end

---------------------------------------------------------------------
function Combat.Start()
	Net.Events.Shoot.OnServerEvent:Connect(onShoot)

	local function onCharacter(player: Player, char: Model)
		-- short spawn shield so nobody gets blasted the moment they appear
		local ff = Instance.new("ForceField")
		ff.Visible = true
		ff.Parent = char
		Debris:AddItem(ff, BL.SpawnShield)
		task.defer(Combat.SyncBlaster, player)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		hum.Died:Connect(function()
			local info = lastAttacker[hum]
			lastAttacker[hum] = nil
			if info and os.clock() - info.t < 6 and info.player.Parent then
				Net.Toast(player, "💥 " .. info.player.DisplayName .. " blasted you!", "error")
				Net.Toast(info.player, "💥 You blasted " .. player.DisplayName .. "!", "success")
			end
		end)
	end
	local function onPlayer(player: Player)
		player.ChildAdded:Connect(function(child)
			if child:IsA("Backpack") then task.defer(Combat.SyncBlaster, player) end
		end)
		player.CharacterAdded:Connect(function(char)
			onCharacter(player, char)
		end)
		if player.Character then
			onCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastShot[p] = nil
		if carrier == p then
			drop(nil)
		end
	end)

	-- the flag
	if not (FL :: any).Enabled then
		-- off unless GameConfig.Flag has Enabled = true (18 Dec: Daniel turned it off).
		-- Hides the arena for this server only; the place keeps it.
		local arena = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("FlagArena")
		if arena then
			arena.Parent = game:GetService("ServerStorage")
		end
		return
	end
	local home = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("FlagArena") and workspace.Map.FlagArena:FindFirstChild("FlagHome") :: BasePart?
	if not home then
		warn("[Combat] No Map.FlagArena.FlagHome, Capture the Flag is off")
		return
	end
	homeCf = CFrame.new(home.Position + Vector3.new(0, 3.6, 0))
	local folder = Instance.new("Folder")
	folder.Name = "FlagRuntime"
	folder.Parent = workspace
	flagModel = buildFlag()
	flagRoot = (flagModel :: Model).PrimaryPart
	returnHome(nil)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			flagLoop()
		end
	end)
end

return Combat
