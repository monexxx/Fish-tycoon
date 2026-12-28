--!strict
-- Plots: free plot claiming, tycoon buttons and pieces, aquariums, selling, travel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local FishModels = require(ReplicatedStorage:WaitForChild("FishModels"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Fishing = require(script.Parent:WaitForChild("Fishing"))
local TycoonBuilder = require(script.Parent:WaitForChild("TycoonBuilder"))
local Boats = require(script.Parent:WaitForChild("Boats"))
local RodModels = require(ReplicatedStorage:WaitForChild("RodModels"))

local Plots = {}
-- set by Customers: puts the backpack on the player's Sell Stand
Plots.StockHandler = nil :: ((Player) -> (boolean, string?))?

local plotsFolder = workspace:WaitForChild("Plots")
local OWNER_COLORS = {
	Color3.fromRGB(90, 200, 255), Color3.fromRGB(120, 255, 140), Color3.fromRGB(255, 150, 90),
	Color3.fromRGB(255, 120, 200), Color3.fromRGB(200, 140, 255), Color3.fromRGB(255, 230, 90),
}
local FREE_BORDER = Color3.fromRGB(255, 236, 180)
local FREE_TEXT = "PLOT\n<font size=\"28\">FREE - walk in to claim!</font>"

local ownerOf: { [Model]: Player } = {}
local plotOf: { [Player]: Model } = {}
local buttonDebounce: { [Player]: {[string]:number} } = {}

-- Plot-space -> world CFrame helper for a plot
local function plotL(plot: Model): TycoonBuilder.LFn
	local origin = plot:GetAttribute("Origin") :: CFrame
	return function(x: number, y: number, s: number): CFrame
		return origin * CFrame.new(x, y, -s)
	end
end

function Plots.GetPlot(player: Player): Model?
	return plotOf[player]
end

-- River island: each home plot N has its own riverbank spot workspace.RiverPlots.RiverPlotN.
local function riverPlot(player: Player): Model?
	local plot = plotOf[player]
	local folder = workspace:FindFirstChild("RiverPlots")
	if not plot or not folder then
		return nil
	end
	return folder:FindFirstChild("RiverPlot" .. tostring(plot:GetAttribute("PlotIndex"))) :: Model?
end
Plots.GetRiverPlot = riverPlot

-- Where a piece is built: its plot model and that plot's L.
local function siteFor(player: Player, buttonId: string): (Model?, TycoonBuilder.LFn?)
	local def = GameConfig.ButtonById[buttonId]
	local plot = if def and (def :: any).River then riverPlot(player) else plotOf[player]
	if not plot then
		return nil, nil
	end
	return plot, plotL(plot)
end

local function setRiverSign(rplot: Model, owner: Player?)
	for _, g in rplot:GetDescendants() do
		if g:IsA("TextLabel") and g.Parent and g.Parent.Name == "Sign" then
			g.Text = if owner then owner.DisplayName .. "'s Cabin" else "Riverbank Spot " .. tostring(rplot:GetAttribute("PlotIndex"))
		end
	end
end

-- Spawn CFrame for a player: their plot, or the hub spawn.
function Plots.HomeCFrame(player: Player): CFrame
	local plot = plotOf[player]
	if plot then
		local spot = TycoonBuilder.Spots.Spawn
		-- stand at the spawn spot, facing the sea
		return plotL(plot)(spot.X, 3.5, spot.Y)
	end
	local spawn = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("HubSpawn") :: BasePart?
	return if spawn then spawn.CFrame + Vector3.new(0, 3.5, 0) else CFrame.new(0, 10, 100)
end

local function teleport(player: Player, cf: CFrame)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root then
		return
	end
	Fishing.Cancel(player, nil)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		hum.Sit = false
		task.wait()
	end
	char:PivotTo(cf)
end

---------------------------------------------------------------------
-- Building
---------------------------------------------------------------------
-- Drops every part of a freshly built model in from above.
local moving: {[BasePart]: {tween: Tween, cf: CFrame, alpha:number}} = {}
local function popIn(model: Model)
	local i = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local final = d.CFrame
			local finalT = d.Transparency
			-- Never move a walkable surface out from under a buyer.
			if not d.CanCollide then d.CFrame = final * CFrame.new(0, 5, 0) end
			d.Transparency = 1
			local delay = math.min(i * 0.015, 0.6)
			i += 1
			local tw = TweenService:Create(d, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, delay), { CFrame = final, Transparency = finalT })
			moving[d] = {tween=tw,cf=final,alpha=finalT}
			tw.Completed:Once(function() moving[d]=nil end)
			task.delay(delay+1,function() moving[d]=nil end)
			tw:Play()
		end
	end
end

-- Fish shown in an aquarium: real model + name tag + rarity glow. Clients animate them (tag SwimFish).
local function refreshTank(player: Player, tankId: string)
	local plot = plotOf[player]
	local d = Data.Get(player)
	if not plot or not d then
		return
	end
	local tankModel: Model? = nil
	for _, m in (plot:FindFirstChild("Built") :: Folder):GetChildren() do
		if m:GetAttribute("TankId") == tankId then
			tankModel = m :: Model
		end
	end
	if not tankModel then
		return
	end
	local folder = tankModel:FindFirstChild("Fish") :: Folder
	local zone = tankModel:FindFirstChild("SwimZone") :: BasePart
	folder:ClearAllChildren()
	local maxLen = math.min(zone.Size.X, zone.Size.Z, zone.Size.Y * 2) * 0.55
	local rand = Random.new()
	d.tanks[tankId] = d.tanks[tankId] or {}
	for i, item in d.tanks[tankId] do
		local info = FishLogic.Info(item.f)
		if info then
			local len = math.clamp(info.Def.Size * 0.6, 1.1, maxLen)
			local model = FishModels.Build(info.Def, len)
			model.Name = info.Def.Name
			local offset = Vector3.new(rand:NextNumber(-0.4, 0.4) * zone.Size.X, rand:NextNumber(-0.4, 0.4) * zone.Size.Y, rand:NextNumber(-0.4, 0.4) * zone.Size.Z)
			model:PivotTo(zone.CFrame * CFrame.new(offset))
			model:SetAttribute("ZoneCF", zone.CFrame)
			model:SetAttribute("ZoneSize", zone.Size)
			model:SetAttribute("Seed", i * 17 + rand:NextInteger(1, 1000))
			local body = model.PrimaryPart :: BasePart
			-- name tag (short MaxDistance so tags never pile up)
			local tag = Instance.new("BillboardGui")
			tag.Name = "Tag"
			tag.Size = UDim2.fromOffset(150, 34)
			tag.StudsOffsetWorldSpace = Vector3.new(0, len * 0.45 + 0.6, 0)
			tag.MaxDistance = 40
			tag.AlwaysOnTop = true -- the tank roof would hide it otherwise
			tag.LightInfluence = 0
			tag.Parent = body
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.RichText = true
			label.TextColor3 = info.Rarity.Color
			label.Text = string.format("%s\n<font size=\"12\" color=\"#FFFFFF\">%s</font>", info.Def.Name, FishLogic.FormatWeight(item.w))
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 2
			stroke.Color = Color3.fromRGB(20, 20, 30)
			stroke.Parent = label
			label.Parent = tag
			if info.Tier >= 3 then
				local glow = Instance.new("PointLight")
				glow.Color = info.Rarity.Color
				glow.Range = 4 + info.Tier * 1.5
				glow.Brightness = 0.6 + info.Tier * 0.35
				glow.Parent = body
			end
			if info.Tier >= 5 then
				local sparkle = Instance.new("ParticleEmitter")
				sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				sparkle.Color = ColorSequence.new(info.Rarity.Color)
				sparkle.Size = NumberSequence.new(0.35, 0)
				sparkle.Rate = 6
				sparkle.Lifetime = NumberRange.new(0.6, 1)
				sparkle.Speed = NumberRange.new(0.5, 1.2)
				sparkle.LightEmission = 1
				sparkle.Parent = body
			end
			CollectionService:AddTag(model, "SwimFish")
			model.Parent = folder
		end
	end
end

-- Rod / Chart buttons for rods and waters the player already owns (old saves, admin, rebirth keeps
-- waters) count as bought.
local function skipOwnedRods(d: any)
	for _, b in GameConfig.Buttons do
		if not d.buttons[b.Id] and GameConfig.ButtonAvailable(b, d.rebirths) then
			if (b.Kind == "Rod" and d.rods[b.Rod]) or (b.Kind == "Water" and d.waters[b.Water :: string]) then
				d.buttons[b.Id] = true
			end
		end
	end
end

-- Puts every rod on the Rod Rack: owned rods in full colour (click to equip),
-- rods you haven't bought yet as see-through ghosts.
local function refreshRack(player: Player)
	local plot = plotOf[player]
	local d = Data.Get(player)
	if not plot or not d then
		return
	end
	local builtFolder = plot:FindFirstChild("Built") :: Folder
	-- Rod Counter (Deco_RodRack, 22 Dec): only the rods you own, standing upright on the bench
	local counter = builtFolder:FindFirstChild("Deco_RodRack")
	local counterCF = counter and counter:GetAttribute("RackCF") :: CFrame?
	if counter and counterCF then
		local old = counter:FindFirstChild("Rods")
		if old then
			old:Destroy()
		end
		local folder = Instance.new("Folder")
		folder.Name = "Rods"
		local owned = {}
		for _, rod in GameConfig.Rods do
			if d.rods[rod.Id] == true then
				table.insert(owned, rod)
			end
		end
		local step = if #owned > 1 then math.min(2.8, 14.5 / (#owned - 1)) else 0
		for i, rod in owned do
			local model = RodModels.BuildModel(rod.Id)
			local x = (i - (#owned + 1) / 2) * step
			-- tip (model -Z) up, butt resting on the worktop
			model:PivotTo(counterCF * CFrame.new(x, 1.1, 0) * CFrame.Angles(math.rad(90), 0, 0))
			local p = Instance.new("ProximityPrompt")
			p.Name = "EquipRodPrompt"
			p:SetAttribute("RodId", rod.Id)
			p.ActionText = "Equip"
			p.ObjectText = rod.Name
			p.MaxActivationDistance = 7
			p.RequiresLineOfSight = false
			p.HoldDuration = 0
			p.Enabled = d.rod ~= rod.Id
			p.Parent = model.PrimaryPart
			model.Parent = folder
		end
		folder.Parent = counter
	end
	local rack = builtFolder:FindFirstChild("RodRack")
	local base = rack and rack:GetAttribute("RackCF") :: CFrame?
	if not rack or not base then
		return
	end
	local old = rack:FindFirstChild("Rods")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Rods"
	for i, rod in GameConfig.Rods do
		if i > 1 then
			local owned = d.rods[rod.Id] == true
			local model = RodModels.BuildModel(rod.Id)
			model:PivotTo(base * CFrame.new(-5 + (i - 2) * (10 / math.max(1, #GameConfig.Rods - 2)), 2.3, -0.3) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.pi))
			if owned then
				local p = Instance.new("ProximityPrompt")
				p.Name = "EquipRodPrompt"
				p:SetAttribute("RodId", rod.Id)
				p.ActionText = "Equip"
				p.ObjectText = rod.Name
				p.MaxActivationDistance = 7
				p.RequiresLineOfSight = false
				p.HoldDuration = 0
				p.Enabled = d.rod ~= rod.Id
				p.Parent = model.PrimaryPart
			else
				for _, x in model:GetDescendants() do
					if x:IsA("BasePart") and x.Transparency < 1 then
						x.Transparency = 0.78
						x.Material = Enum.Material.SmoothPlastic
						x.Color = Color3.fromRGB(170, 180, 195)
					elseif x:IsA("Light") or x:IsA("ParticleEmitter") or x:IsA("Beam") then
						(x :: any).Enabled = false
					end
				end
			end
			model.Parent = folder
		end
	end
	folder.Parent = rack
end
Plots.RefreshRack = refreshRack

-- Grandpa's reward for finishing the Harbor Lodge: his old rod, free (once).
-- Returns true when it was given now.
local function lodgeReward(player: Player): boolean
	local d = Data.Get(player)
	local reward = GameConfig.LodgeReward
	if not d or d.rods[reward.Rod] or not GameConfig.RodById[reward.Rod] then
		return false
	end
	for _, id in reward.Ids do
		if not d.buttons[id] then
			return false
		end
	end
	d.rods[reward.Rod] = true
	d.rod = reward.Rod
	d.buttons["Rod_" .. reward.Rod] = true -- its shop pad goes away
	Fishing.GiveRod(player)
	refreshRack(player)
	Net.Toast(player, "👴 Grandpa: \"You finished the Harbor Lodge! Take my old " .. GameConfig.RodById[reward.Rod].Name .. ".\"", "success")
	Net.Events.Effect:FireClient(player, "HouseWave")
	Data.Changed(player)
	return true
end

-- Launches one of the player's boats next to its mooring on the dock.
function Plots.LaunchBoat(player: Player, boatId: any): (boolean, string?)
	local plot = plotOf[player]
	local d = Data.Get(player)
	if d and ((boatId=="Rowboat" and d.buttons.Speedboat) or (boatId~="Trawler" and d.buttons.Trawler)) then return false,"Use your upgraded boat." end
	if not plot or not d or type(boatId) ~= "string" or not GameConfig.BoatById[boatId] then
		return false, nil
	end
	if not d.buttons[boatId] then
		return false, "You don't own that boat yet!"
	end
	local spot = TycoonBuilder.BoatSpawns[boatId]
	return Boats.Launch(player, boatId, plotL(plot)(spot.X, spot.Y, spot.Z))
end

-- Puts every button that is open right now on the plot (several at once), removing the old pads.
local function placeButtons(player: Player)
	local plot = plotOf[player]
	local d = Data.Get(player)
	if not plot or not d then
		return
	end
	skipOwnedRods(d)
	local built = plot:FindFirstChild("Built") :: Folder
	local rplot = riverPlot(player)
	local rbuilt = rplot and rplot:FindFirstChild("Built") :: Folder?
	for _, folder in { built, rbuilt } do
		for _, c in folder:GetChildren() do
			if c:GetAttribute("ButtonId") then
				c:Destroy()
			end
		end
	end
	local list = table.clone(GameConfig.VisibleButtons(d.buttons, d.rebirths))
	if rbuilt then
		for _, b in GameConfig.RiverVisible(d.buttons) do
			table.insert(list, b)
		end
	end
	for _, b in list do
		local id = b.Id
		local river = (b :: any).River == true
		local _, pad = TycoonBuilder.Button(if river then rbuilt :: Folder else built, id, plotL(if river then rplot :: Model else plot))
		-- A newly revealed pad underneath a player requires stepping off and back on.
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local function onPad(part: BasePart): boolean
			local delta = part.Position - pad.Position
			return math.abs(delta.Y)<7 and Vector2.new(delta.X,delta.Z).Magnitude < 3.6
		end
		local armed = not (root and onPad(root))
		if not armed then
			task.spawn(function()
				while pad.Parent and root and root.Parent and onPad(root) do task.wait(0.1) end
				armed = true
			end)
		end
		pad.Touched:Connect(function(hit)
			if not armed or not pad.Parent or not hit.Parent then return end
			local toucher = Players:GetPlayerFromCharacter(hit.Parent)
			if toucher == player then
				Plots.TryBuy(player, id)
			end
		end)
	end
end

-- Plot sign at the entrance: "<DisplayName>'s <house stage>"
local function updateSign(player: Player)
	local plot = plotOf[player]
	local d = Data.Get(player)
	if not plot or not d then
		return
	end
	local house = GameConfig.HouseName(d.buttons)
	plot:SetAttribute("HouseName", house)
	plot:SetAttribute("Tier", GameConfig.CurrentTier(d.buttons))
	local label = plot:FindFirstChild("PlotSign") and (plot.PlotSign :: Model):FindFirstChild("OwnerText", true) :: TextLabel?
	if label then
		label.Text = string.format("%s's\n<font size=\"30\">%s</font>", player.DisplayName, string.upper(house))
	end
end

-- Pieces removed by bought upgrades (e.g. the Cabin replaces the shack pieces)
local function replacedSet(d: any): { [string]: boolean }
	local out = {}
	for _, b in GameConfig.Buttons do
		if d.buttons[b.Id] and b.Replaces and not b.Hidden then
			for _, id in b.Replaces do
				out[id] = true
			end
		end
	end
	return out
end

local function buildPiece(player: Player, buttonId: string, animate: boolean)
	if buttonId == "Blaster" then
		require(script.Parent.Combat).SyncBlaster(player)
		return
	end
	local plot, L = siteFor(player, buttonId)
	if not plot or not L then
		return
	end
	local built = plot:FindFirstChild("Built") :: Folder
	local model = TycoonBuilder.Build(built, buttonId, L, Data.HasPass(player, "VIP"))
	if model and model:IsA("Model") then
		local function lift(piece:Model)
			if not piece:GetAttribute("Raised") then
				piece:SetAttribute("Raised",true)
				-- Cancel any earlier build tween before lifting the roof, even on a rapid purchase.
				for _,part in piece:GetDescendants() do
					if part:IsA("BasePart") then
						local pending = moving[part]
						if pending then
							pending.tween:Cancel()
							part.Transparency = pending.alpha
							part.CFrame = pending.cf
							moving[part] = nil
						end
					end
				end
				piece:PivotTo(piece:GetPivot() + Vector3.new(0,18,0))
			end
		end
		for _,key in {"Kit_Gable","Kit_RoofLeft","Kit_RoofRight","Kit_Chimney","Kit_FishSign"} do
			local piece = built:FindFirstChild(key)
			if piece and piece:IsA("Model") and built:FindFirstChild("Kit_Loft") then lift(piece) end
		end
	end
	if model and animate then
		popIn(model)
	end
	local tankId = model and model:GetAttribute("TankId")
	if tankId then
		refreshTank(player, tankId :: string)
	end
	if buttonId == "RodRack" or buttonId == "Deco_RodRack" then
		refreshRack(player)
	end
	-- 23 Dec (build order): pieces that hang on this one and were built without it (TycoonBuilder.HangsOn,
	-- attribute WaitsFor) are rebuilt whole now (e.g. Kit_Lanterns owned before Kit_Loft)
	if model then
		for _, child in built:GetChildren() do
			if child ~= model and child:GetAttribute("WaitsFor") == buttonId then
				child:Destroy()
				buildPiece(player, child.Name, animate)
			end
		end
	end
end

-- Hidden ids never show (even if built earlier in a live server); the coming-soon board stands once the shack is complete.
local function syncExtras(player: Player)
	local plot = plotOf[player]
	local d = Data.Get(player)
	if not plot or not d then
		return
	end
	local built = plot:FindFirstChild("Built") :: Folder?
	if not built then
		return
	end
	for _, child in built:GetChildren() do
		local def = GameConfig.ButtonById[child.Name]
		if def and def.Hidden then
			child:Destroy()
		end
	end
	local sign = built:FindFirstChild("ComingSoon")
	if sign then sign:Destroy() end
end

-- Rebuilds everything the player owns on their plot (claim / rebirth / VIP change).
function Plots.Rebuild(player: Player)
	require(script.Parent.Combat).SyncBlaster(player)
	local plot = plotOf[player]
	local d = Data.Get(player)
	if not plot or not d then
		return
	end
	local builtFolder = plot:FindFirstChild("Built") :: Folder
	builtFolder:ClearAllChildren()
	local rplot = riverPlot(player)
	if rplot then
		(rplot:FindFirstChild("Built") :: Folder):ClearAllChildren()
		rplot:SetAttribute("OwnerId", player.UserId)
		setRiverSign(rplot, player)
	end
	Boats.Despawn(player)
	skipOwnedRods(d)
	local replaced = replacedSet(d)
	for _, id in GameConfig.StartPieces do
		if not replaced[id] then
			buildPiece(player, id, false)
		end
	end
	for _, b in GameConfig.Buttons do
		if d.buttons[b.Id] and not replaced[b.Id] then
			buildPiece(player, b.Id, false)
		end
	end
	for _, b in GameConfig.RiverButtons do
		if d.buttons[b.Id] then
			buildPiece(player, b.Id, false)
		end
	end
	updateSign(player)
	syncExtras(player)
	placeButtons(player)
end

function Plots.TryBuy(player: Player, buttonId: string)
	local d = Data.Get(player)
	if not d or not plotOf[player] then
		return
	end
	local now = os.clock()
	local times = buttonDebounce[player] or {}
	if times[buttonId] and now - times[buttonId] < 0.8 then
		return
	end
	buttonDebounce[player] = times
	skipOwnedRods(d)
	-- must be one of the buttons open on the plot right now
	local open = false
	for _, b in GameConfig.VisibleButtons(d.buttons, d.rebirths) do
		if b.Id == buttonId then
			open = true
		end
	end
	if riverPlot(player) then
		for _, b in GameConfig.RiverVisible(d.buttons) do
			if b.Id == buttonId then
				open = true
			end
		end
	end
	if not open then
		return
	end
	times[buttonId] = now
	local tierBefore = GameConfig.CurrentTier(d.buttons)
	local def = GameConfig.ButtonById[buttonId]
	if not Data.Spend(player, def.Cost) then
		Net.Toast(player, string.format("Need %s more for the %s", FishLogic.Money(def.Cost - d.money), def.Name), "error")
		return
	end
	d.buttons[buttonId] = true
	if def.Kind == "Water" then
		d.waters[def.Water :: string] = true
	end
	if def.Kind == "Rod" then
		d.rods[def.Rod :: string] = true
		d.rod = def.Rod :: string
		Fishing.GiveRod(player)
		refreshRack(player)
	end
	local rdef = def :: any
	if rdef.River and not rdef.Extra and not rdef.Lodge and GameConfig.CabinDone(d.buttons) then
		Net.Toast(player, "🏡 Your River Cabin is finished!", "success")
		Net.Events.Effect:FireClient(player, "HouseWave")
	elseif rdef.Lodge and GameConfig.LodgeStages(d.buttons) == 6 then
		Net.Toast(player, "🏡 Your River Lodge is finished!", "success")
		Net.Events.Effect:FireClient(player, "HouseWave")
	end
	if def.Replaces then
		local built = (plotOf[player] :: Model):FindFirstChild("Built") :: Folder
		for _, id in def.Replaces do
			local old = built:FindFirstChild(id)
			if old then
				old:Destroy()
			end
		end
	end
	buildPiece(player, buttonId, true)
	placeButtons(player)
	updateSign(player)
	syncExtras(player)
	Net.Events.Effect:FireClient(player, "Build", buttonId)
	if table.find(GameConfig.BusinessGoals,buttonId) and GameConfig.RebirthReady(d.buttons) then
		Net.Toast(player, if GameConfig.EconomyV2 then "🌟 Rebirth unlocked! Trade this run for Pearls." else "🌟 Rebirth unlocked! +50% money forever.", "success")
	elseif def.Kind == "Water" then
		local w = GameConfig.WaterById[def.Water :: string]
		Net.Toast(player, string.format("%s %s unlocked! Travel there from the Sea Map on your dock.", w.Emoji, w.Name), "success")
	elseif def.Kind == "Rod" then
		Net.Toast(player, "🎣 New rod: " .. def.Name .. "! It's in your hotbar" .. (if d.buttons.Deco_RodRack then " and on your Rod Counter." else "."), "success")
	elseif def.Kind == "Boat" then
		Plots.LaunchBoat(player, def.Boat)
		Net.Toast(player, "⛵ Your " .. def.Name .. " is in the water! Launch it again any time from the post on your dock.", "success")
	elseif GameConfig.CurrentTier(d.buttons) > tierBefore then
		Net.Toast(player, "🏠 Tier complete! New buttons for the " .. GameConfig.TierName(GameConfig.CurrentTier(d.buttons)) .. " are on your plot.", "success")
	else
		Net.Toast(player, "Built the " .. def.Name .. "!", "success")
	end
	if GameConfig.CurrentTier(d.buttons) > tierBefore then
		Net.Events.Effect:FireClient(player, "HouseWave") -- stage complete: the client plays a happy wave
	end
	if lodgeReward(player) then
		placeButtons(player)
	end
	Data.Changed(player)
end

---------------------------------------------------------------------
-- Claiming
---------------------------------------------------------------------
local function setPlotLook(plot: Model, owner: Player?)
	local label = plot:FindFirstChild("PlotSign") and (plot.PlotSign :: Model):FindFirstChild("OwnerText", true) :: TextLabel?
	local color = FREE_BORDER
	if owner then
		color = OWNER_COLORS[(plot:GetAttribute("PlotIndex") :: number - 1) % #OWNER_COLORS + 1]
	end
	if label then
		label.Text = if owner then string.format("%s's\n<font size=\"30\">FISHING DOCK</font>", owner.DisplayName) else FREE_TEXT
	end
	local border = plot:FindFirstChild("Border") :: Folder
	for _, p in border:GetChildren() do
		local part = p :: BasePart
		part.Color = color
	end
	local claim = plot:FindFirstChild("ClaimPoint")
	local prompt = claim and claim:FindFirstChild("ClaimPrompt") :: ProximityPrompt?
	if prompt then
		prompt.Enabled = owner == nil
	end
end

function Plots.Claim(player: Player, plot: Model): (boolean, string?)
	if not Data.IsLoaded(player) then
		return false, "Still loading your data..."
	end
	if plotOf[player] then
		return false, "You already have a plot!"
	end
	if ownerOf[plot] then
		return false, "This plot is taken."
	end
	ownerOf[plot] = player
	plotOf[player] = plot
	plot:SetAttribute("OwnerId", player.UserId)
	player:SetAttribute("PlotIndex", plot:GetAttribute("PlotIndex"))
	setPlotLook(plot, player)
	lodgeReward(player) -- old saves that finished the lodge before the reward existed
	Plots.Rebuild(player)
	local d = Data.Get(player)
	if d and not d.buttons.ClearDebris then
		Net.Toast(player, "Plot claimed! Clear the debris to start your workshop.", "success")
	else
		Net.Toast(player, "🎉 Welcome back to your dock!", "success")
	end
	Net.Events.Effect:FireClient(player, "Claimed")
	Data.Changed(player)
	return true, nil
end

function Plots.Release(player: Player)
	Boats.Despawn(player)
	local plot = plotOf[player]
	if not plot then
		return
	end
	plotOf[player] = nil
	ownerOf[plot] = nil
	local rplot = workspace:FindFirstChild("RiverPlots") and workspace.RiverPlots:FindFirstChild("RiverPlot" .. tostring(plot:GetAttribute("PlotIndex"))) :: Model?
	if rplot then
		(rplot:FindFirstChild("Built") :: Folder):ClearAllChildren()
		rplot:SetAttribute("OwnerId", 0)
		setRiverSign(rplot, nil)
	end
	local builtFolder = plot:FindFirstChild("Built") :: Folder
	builtFolder:ClearAllChildren()
	plot:SetAttribute("OwnerId", 0)
	setPlotLook(plot, nil)
end

---------------------------------------------------------------------
-- Selling and aquariums
---------------------------------------------------------------------
function Plots.SellAll(player: Player): (boolean, string?)
	local d = Data.Get(player)
	if not d then
		return false, nil
	end
	if #d.backpack == 0 then
		return false, "🎒 Your backpack is empty. Go fishing!"
	end
	local mult = Data.MoneyMult(player)
	local total = 0
	for _, item in d.backpack do
		total += FishLogic.BaseValue(item.f, item.w)
	end
	total = math.floor(total * mult)
	local count = #d.backpack
	d.backpack = {}
	Data.AddMoney(player, total, string.format("Sold %d fish", count))
	Net.Events.Effect:FireClient(player, "Sell", total)
	return true, nil
end

local function tankOwned(d: Data.PlayerData, tankId: string): GameConfig.ButtonDef?
	for _, t in GameConfig.Tanks do
		if t.Id == tankId and d.buttons[t.Button] then
			return t :: any
		end
	end
	return nil
end

local function tankSlots(tankId: string): number
	for _, t in GameConfig.Tanks do
		if t.Id == tankId then
			return t.Slots
		end
	end
	return 0
end

Net.Handle("Display", function(player, args)
	local d = Data.Get(player)
	if not d or type(args) ~= "table" then
		return false, nil
	end
	local tankId, index = args.tank, args.index
	if type(tankId) ~= "string" or type(index) ~= "number" or not tankOwned(d, tankId) then
		return false, "Build that aquarium first!"
	end
	if not plotOf[player] then
		return false, "Claim a plot first!"
	end
	local item = d.backpack[index]
	if not item then
		return false, "That fish isn't in your backpack"
	end
	d.tanks[tankId] = d.tanks[tankId] or {}
	if #d.tanks[tankId] >= tankSlots(tankId) then
		return false, "This aquarium is full!"
	end
	table.remove(d.backpack, index)
	table.insert(d.tanks[tankId], item)
	refreshTank(player, tankId)
	Data.Changed(player)
	return true, nil
end)

Net.Handle("Undisplay", function(player, args)
	local d = Data.Get(player)
	if not d or type(args) ~= "table" or type(args.tank) ~= "string" or type(args.index) ~= "number" then
		return false, nil
	end
	local list = d.tanks[args.tank]
	if not list or not list[args.index] then
		return false, nil
	end
	if #d.backpack >= Data.BackpackSize(player) then
		return false, "Your backpack is full!"
	end
	local item = table.remove(list, args.index) :: Data.FishItem
	table.insert(d.backpack, item)
	refreshTank(player, args.tank)
	Data.Changed(player)
	return true, nil
end)

-- Every few seconds each displayed fish pays a slice of its value.
local function aquariumLoop()
	while true do
		task.wait(GameConfig.AquariumTick)
		for player, _ in plotOf do
			local d = Data.Get(player)
			if d then
				local total = 0
				for tankId, list in d.tanks do
					if tankOwned(d, tankId) then
						for _, item in list do
							total += FishLogic.BaseValue(item.f, item.w) * GameConfig.AquariumIncome
						end
					end
				end
				if total > 0 then
					Data.AddMoney(player, math.max(1, total * Data.MoneyMult(player)), "Aquarium")
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- Travel
---------------------------------------------------------------------
function Plots.Travel(player: Player, waterId: string): (boolean, string?)
	if waterId == "Pond" or waterId == "Home" then
		teleport(player, Plots.HomeCFrame(player))
		return true, nil
	end
	if not GameConfig.WaterById[waterId] then
		return false, nil
	end
	if not Data.IsWaterUnlocked(player, waterId) then
		return false, "Buy the Chart: " .. GameConfig.WaterById[waterId].Name .. " on your plot first!"
	end
	-- River: land at your own riverbank spot
	local rplot = if waterId == "River" then riverPlot(player) else nil
	local rspawn = rplot and rplot:FindFirstChild("SpawnPoint") :: BasePart?
	if rspawn then
		teleport(player, rspawn.CFrame + Vector3.new(0, 3.5, 0))
		Net.Events.Effect:FireClient(player, "Travel", waterId)
		return true, nil
	end
	local zone = workspace:FindFirstChild("Zones") and workspace.Zones:FindFirstChild(waterId)
	local arrive = zone and zone:FindFirstChild("ArrivePoint") :: BasePart?
	if not arrive then
		return false, nil
	end
	teleport(player, arrive.CFrame + Vector3.new(0, 3.5, 0))
	Net.Events.Effect:FireClient(player, "Travel", waterId)
	return true, nil
end

-- Waters are bought with the "Chart" tycoon buttons (TryBuy checks rebirths via VisibleButtons and
-- takes the water's Price); travel is checked above by Data.IsWaterUnlocked.
Net.Handle("Travel", function(player, waterId)
	if type(waterId) ~= "string" then
		return false, nil
	end
	return Plots.Travel(player, waterId)
end)

---------------------------------------------------------------------
function Plots.Start()
	for _, plot in plotsFolder:GetChildren() do
		if plot:IsA("Model") then
			plot:SetAttribute("OwnerId", 0)
			local builtFolder = plot:FindFirstChild("Built") :: Folder
			builtFolder:ClearAllChildren()
			setPlotLook(plot, nil)
		end
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local name = prompt.Name
		if name == "ClaimPrompt" then
			local plot = prompt:FindFirstAncestorWhichIsA("Model")
			if plot and plot.Parent == plotsFolder then
				local ok, msg = Plots.Claim(player, plot)
				if not ok and msg then
					Net.Toast(player, msg, "error")
				end
			end
			return
		end
		if name == "SellPrompt" then
			-- plot sell stands only work for their owner; the shop counter works for everyone
			local plot = prompt:FindFirstAncestor("Built")
			if plot and plot.Parent ~= plotOf[player] then
				Net.Toast(player, "Use your own conveyor or the Fish Shop!", "error")
				return
			end
			if plot and Plots.StockHandler then
				local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local node=prompt.Parent
				local d=Data.Get(player)
				if not d or not d.buttons.SellStand or not node or not node:IsA("BasePart") or not root or not root:IsA("BasePart") or (node.Position-root.Position).Magnitude>prompt.MaxActivationDistance+3 then return end
				local ok, msg = Plots.StockHandler(player)
				if msg then
					Net.Toast(player, msg, if ok then "success" else "error")
				end
				return
			end
			local ok, msg = Plots.SellAll(player)
			if not ok and msg then
				Net.Toast(player, msg, "error")
			end
			return
		end
		if name == "HomePrompt" then
			Plots.Travel(player, "Home")
			return
		end
		-- everything below lives on a plot and only works for its owner
		local built = prompt:FindFirstAncestor("Built")
		if not built then
			return
		end
		if built.Parent ~= plotOf[player] then
			Net.Toast(player, "That belongs to another player's plot.", "error")
			return
		end
		if name == "PackPrompt" then
			local data=Data.Get(player)
			local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local point=prompt.Parent
			if not data or not data.buttons.Kit_Counter or not data.buttons.SellStand or not root or not root:IsA("BasePart") or not point or not point:IsA("BasePart") or (root.Position-point.Position).Magnitude>13 then return end
			if Plots.StockHandler then
				local ok,msg=Plots.StockHandler(player)
				if msg then Net.Toast(player,msg,if ok then "success" else "error") end
			end
			return
		end
		if name == "TravelPrompt" then
			local ok, msg = Plots.Travel(player, prompt:GetAttribute("WaterId") :: string)
			if not ok and msg then
				Net.Toast(player, msg, "error")
			end
		elseif name == "EquipRodPrompt" then
			local rodId = prompt:GetAttribute("RodId")
			local d = Data.Get(player)
			if d and type(rodId) == "string" and d.rods[rodId] and GameConfig.RodById[rodId] and d.rod ~= rodId then
				d.rod = rodId
				Fishing.GiveRod(player)
				refreshRack(player)
				Data.Changed(player)
				Net.Toast(player, "🎣 Equipped the " .. GameConfig.RodById[rodId].Name, "success")
			end
		elseif name == "LaunchPrompt" then
			local ok, msg = Plots.LaunchBoat(player, prompt:GetAttribute("BoatId"))
			if msg then
				Net.Toast(player, msg, if ok then "success" else "error")
			elseif ok then
				Net.Toast(player, "⛵ Boat launched! Sit in the driver seat to drive.", "success")
			end
		elseif name == "SeaMapPrompt" then
			-- the Chart Wheel indoors is a shortcut to YOUR Sea Map (Deco_SeaMap): it needs the map first
			local d = Data.Get(player)
			if prompt.ObjectText == "Chart Wheel" and d and not d.buttons.Deco_SeaMap then
				Net.Toast(player, "🧭 Build the Sea Map first: the Chart Wheel reads its charts.", "error")
				return
			end
			Net.Events.Effect:FireClient(player, "OpenPanel", "SeaMap")
		elseif name == "TankPrompt" then
			Net.Events.Effect:FireClient(player, "OpenPanel", "Aquarium")
		elseif name == "RebirthPrompt" then
			Net.Events.Effect:FireClient(player, "OpenPanel", "Rebirth")
		end
	end)

	-- owners respawn on their plot
	local function onCharacter(player: Player, char: Model)
		if plotOf[player] then
			local root = char:WaitForChild("HumanoidRootPart", 5)
			if root and plotOf[player] then
				task.wait()
				char:PivotTo(Plots.HomeCFrame(player))
			end
		end
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(char)
			onCharacter(player, char)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		Plots.Release(player)
		buttonDebounce[player] = nil
	end)

	task.spawn(aquariumLoop)
end

return Plots
