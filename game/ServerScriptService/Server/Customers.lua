--!nonstrict
-- The saved FIFO includes the fish in transit. Only a completed trip removes one.
local Players = game:GetService("Players")
local Prompts = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("GameConfig"))
local CC, Crew = Config.Customers, Config.Crew
local rng = Random.new()
local FishLogic = require(RS:WaitForChild("FishLogic"))
local Economy = require(RS:WaitForChild("Economy")) -- EconomyV2 (live 22 Dec)
local FishModels = require(RS:WaitForChild("FishModels"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Plots = require(script.Parent:WaitForChild("Plots"))

local Customers = {}
local sessions = {}
local leaving = setmetatable({}, {__mode = "k"})
local started = false

-- extra conveyor lines bought (Conveyor 2-4)
local function lines(d): number
	local n = 0
	for _, id in Config.ConveyorLines do
		if d.buttons[id] then
			n += 1
		end
	end
	return n
end

local function capacity(d)
	local base = if d.buttons.Kit_Shelf then CC.ShelfSize else CC.StandSize
	return base + (if d.buttons.CrewCrate then Crew.ExtraCapacity else 0) + lines(d) * Crew.LineCapacity
end

local function standRate(d)
	local b = d.buttons
	if Economy.Enabled() then -- V2: Fish Stand Prices list (+ the equipped rod's sale perk, e.g. Grandpa's Tweed Rod)
		local rod = d.rod and Config.RodById[d.rod]
		-- before the crew, the jetty/main pier help hand fishing: better fish to sell (+10% / +15%)
		local pier = if b.Dock_MainPier then 1.15 elseif b.Kit_Pier then 1.1 else 1
		return Economy.FishSaleMult(b) * (rod and rod.SaleBonus or 1) * pier
	end
	local rate = CC.PriceBonus
	if b.Kit_Loft and b.Kit_DryingRack then rate *= CC.RackMultiplier end
	if b.BeltIce then rate *= CC.IceBonus end
	if b.Kit_Counter then rate *= CC.PackBonus end
	if b.River_Smokehouse then rate *= Config.SmokehouseBonus end -- River cabin
	for id, mult in Config.LoftLineBonus do -- upstairs processing lines at home
		if b[id] then rate *= mult end
	end
	rate *= 1 + Config.LodgeBonus * Config.LodgeStages(b) -- River lodge stages
	return rate
end

local function ownedStand(player)
	if leaving[player] or player.Parent ~= Players then return end
	local d = Data.Get(player)
	local plot = Plots.GetPlot(player)
	if not d or not d.buttons.SellStand or not plot or not plot:IsDescendantOf(workspace)
		or plot:GetAttribute("OwnerId") ~= player.UserId then return end
	local built = plot:FindFirstChild("Built")
	local stand = built and built:FindFirstChild("SellStand")
	if stand then return d, plot, built, stand end
end

local function display(d, stand, s)
	local label = stand:FindFirstChild("QueueText", true)
	if label and label:IsA("TextLabel") then
		local suffix = ""
		if d.buttons.BeltAuto then
			suffix = if s and s.auto then "\nAuto ON" else "\nAuto OFF" -- second line: keeps the count big on the board
		end
		label.Text = string.format("🐟 Queue %d/%d%s", #d.stall, capacity(d), suffix)
	end
	if s and s.prompt and s.prompt.Parent then
		s.prompt.ObjectText = if s.auto then "Auto-feed ON" else "Auto-feed OFF"
		s.prompt.ActionText = if s.auto then "Turn off" else "Turn on"
	end
end

function Customers.RefreshStand(player: Player)
	local d, _, _, stand = ownedStand(player)
	if d then display(d, stand, sessions[player]) end
end

function Customers.Stock(player: Player): (boolean, string?)
	local d = ownedStand(player)
	if not d then return false, "Build your conveyor first!" end
	if #d.backpack == 0 then return false, "🎒 Your backpack is empty. Go fishing!" end
	local moved = math.min(capacity(d) - #d.stall, #d.backpack)
	if moved <= 0 then return false, "Your conveyor is full! Wait for a sale." end
	for _ = 1, moved do
		table.insert(d.stall, table.remove(d.backpack, 1))
	end
	Data.Changed(player)
	Customers.RefreshStand(player)
	Net.Events.Effect:FireClient(player, "Stocked", moved)
	return true, string.format("🐟 %d added to the conveyor! +%d%% sale price.", moved, math.round((standRate(d)-1)*100))
end

local function animate(s, item, duration)
	local info = FishLogic.Info(item.f)
	if not info then return end
	local a, b = s.intake.Position, s.outlet.Position
	local fish = FishModels.Build(info.Def, 1.6)
	local root = fish.PrimaryPart
	fish:PivotTo(CFrame.lookAt(a, b) * CFrame.Angles(0, 0, math.pi/2))
	local box, size = fish:GetBoundingBox()
	local up = box:VectorToObjectSpace(Vector3.yAxis):Abs()
	fish:PivotTo(fish:GetPivot() + Vector3.yAxis * (a.Y - box.Y + up:Dot(size)/2))
	for _, part in fish:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Anchored = part == root
			if part ~= root then
				part.Massless = true
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = root, part
				weld.Parent = part
			end
		end
	end
	local tween = TweenService:Create(root, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		CFrame = root.CFrame + (b-a),
	})
	fish.Parent = s.stand
	tween:Play()
	return fish
end

-- Call after animate's weld loop. Customers rolls the fish onto its side.
local function dressCargo(fish: Model, stage: string)
	local root = fish.PrimaryPart
	if not root or (stage ~= "Ice" and stage ~= "Pack" and stage ~= "Dry") then return end
	local old = fish:FindFirstChild("CargoVisuals")
	if old then
		if old:GetAttribute("Stage") == stage then return end
		old:Destroy()
	end

	-- Measure only the fish. Undo the roll to work in tray coordinates (+Y up).
	local box, size = fish:GetBoundingBox()
	local frame = box * CFrame.Angles(0, 0, -math.pi/2)
	local w, h, l = size.Y + .14, size.X, size.Z + .12
	local bottom = -h/2
	local group = Instance.new("Folder")
	group.Name = "CargoVisuals"
	group:SetAttribute("Stage", stage)
	local v, rgb = Vector3.new, Color3.fromRGB
	local white, aqua = rgb(245,255,255), rgb(107,222,255)
	local navy, teal, coral = rgb(17,52,79), rgb(0,153,155), rgb(255,87,63)
	local function piece(name: string, dimensions: Vector3, offset: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, dimensions, frame * offset
		p.Color, p.Material = color, Enum.Material.SmoothPlastic
		p.Anchored, p.Massless = false, true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
		p.Parent = group
		return p
	end

	if stage == "Ice" then
		local body = frame:ToObjectSpace(root.CFrame) * CFrame.Angles(0,0,-math.pi/2)
		local frost = piece("Frost", v(root.Size.Y,root.Size.X,root.Size.Z)*1.04, body, aqua)
		frost.Shape, frost.Transparency = Enum.PartType.Ball, .62
		for i = 1, 6 do
			local side = if i%2 == 0 then 1 else -1
			local base = body * CFrame.new(side*root.Size.Y*.24,root.Size.X*.35,(i-3.5)*root.Size.Z*.11)
			local r = .062 + (i%3)*.012
			for j = 0, 1 do
				local tilt = CFrame.Angles(.18*i, .63*i, side*(j-.3))
				local chip = piece("Crystal", v(r,r*(1.55-j*.5),r),
					base * CFrame.new(j*side*r,.025,0) * tilt, if j == 0 then aqua else white)
				chip.Material, chip.Transparency = Enum.Material.Ice, .2
			end
		end
	else
		local dry = stage == "Dry"
		local band = if dry then navy else teal
		local rim = math.clamp(h*.38,.10,.19)
		piece("Tray",v(w,.045,l),CFrame.new(0,bottom,0),navy)
		piece("Liner",v(w-.06,.025,l-.06),CFrame.new(0,bottom+.03,0),white)
		local z, top = l*.075, h/2+.035
		for _, sign in {-1,1} do
			local x = sign*(w-.045)/2
			piece("Lip",v(.045,rim,l),CFrame.new(x,bottom+rim/2,0),teal)
			piece("End",v(w-.09,rim,.045),CFrame.new(0,bottom+rim/2,sign*(l-.045)/2),white)
			piece("Wrap",v(.026,h+.06,.26),CFrame.new(sign*w/2,0,z),band)
		end
		piece("Sleeve",v(w+.026,.03,.26),CFrame.new(0,top,z),band)
		piece("Fold",v(w+.026,.025,.26),CFrame.new(0,bottom-.03,z),band)
		local function disc(name: string, diameter: number, rise: number, color: Color3)
			local p = piece(name,v(.022,diameter,diameter),
				CFrame.new(0,top+rise,z)*CFrame.Angles(0,0,math.pi/2),color)
			p.Shape = Enum.PartType.Cylinder
			return p
		end
		local gold = rgb(255,190,41)
		local seal = disc("Sticker",.32,.026,if dry then gold else white)
		if dry then seal.Material = Enum.Material.Metal end
		disc("Inset",.255,.046,if dry then rgb(132,63,16) else coral)
		local mark = CFrame.new(0,top+.066,z)
		if dry then
			for i = 0, 1 do
				local stamp = piece("GoldStamp",v(.139,.021,.139),mark*CFrame.Angles(0,i*math.pi/4,0),gold)
				stamp.Material = Enum.Material.Metal
			end
		else
			piece("FishEmblem",v(.145,.024,.083),mark*CFrame.new(-.022,0,0),white).Shape = Enum.PartType.Ball
			piece("Tail",v(.063,.021,.063),mark*CFrame.new(.07,0,0)*CFrame.Angles(0,math.pi/4,0),white)
		end
	end
	group.Parent = fish
end

-- Intake +44, ice +22, packing 0, finishing -22, dispatch -44.
-- Same rounded quote drives both the floating price and final credit.
local function quote(player, d, item, fraction)
	local b = d.buttons
	local stage, rate = "Fresh", CC.PriceBonus
	if fraction >= .75 and b.Kit_Loft and b.Kit_DryingRack then rate *= CC.RackMultiplier end
	if fraction >= .25 and b.BeltIce then rate *= CC.IceBonus stage = "Ice" end
	if fraction >= .5 and b.Kit_Counter then rate *= CC.PackBonus stage = "Pack" end
	if fraction >= .75 and b.Kit_Loft and b.Kit_DryingRack then stage = "Dry" end
	if Economy.Enabled() then rate = Economy.FishSaleMult(b) end -- V2: stages are looks only, the Stand list sets the price
	-- V2: crew fish are already paid by the income ticker (Dock Crew / Conveyors / Packing sources), so they ride for show
	if Economy.Enabled() and item.c then return 0, stage end
	rate *= 1 + Data.TrophyPerk(player, "Sale") -- Angler Trophies: hand-caught fish sell for more (crew fish returned 0 above)
	if d.riverCarrier then rate *= 1.1 end
	if item.freightPrice then return item.freightPrice,stage end
	return math.floor(FishLogic.BaseValue(item.f,item.w) * Data.MoneyMult(player) * rate), stage
end

local grades = {
	Fresh = {"Fresh",Color3.fromRGB(147,255,190)},
	Ice = {"Iced",Color3.fromRGB(103,229,255)},
	Pack = {"Packed",Color3.fromRGB(255,215,119)},
	Dry = {"Premium",Color3.fromRGB(255,175,63)},
}
local function showQuote(player,d,trip,now)
	local fish = trip.fish
	if not fish or not fish.Parent or not fish.PrimaryPart then return end
	local value,stage = quote(player,d,trip.item,1-(trip.due-now)/CC.Transit)
	if trip.stage == stage and trip.value == value then return end
	local label = trip.label
	if value == 0 then -- V2 crew fish: no price tag (the crew's income comes from the ticker)
		if stage~="Fresh" then dressCargo(fish,stage) end
		trip.stage,trip.value = stage,value
		return
	end
	if not label then
		local gui = Instance.new("BillboardGui")
		gui.Name = "SaleTag"
		gui.Size = UDim2.fromOffset(132,46)
		gui.StudsOffsetWorldSpace = Vector3.yAxis * 2.3
		gui.MaxDistance = 48
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1,1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(10,30,51)
		stroke.Thickness = 2
		stroke.Parent = label
		label.Parent = gui
		gui.Parent = fish.PrimaryPart
		trip.label = label
	end
	local diff = value - (trip.value or value)
	trip.stage,trip.value = stage,value
	label.TextColor3 = grades[stage][2]
	local title = if stage=="Fresh" then FishLogic.Info(trip.item.f).Def.Name else grades[stage][1]
	label.Text = "$"..tostring(value).."\n"..title..(if diff>0 then " +$"..diff else "")
	if diff>0 then
		label.Parent.StudsOffsetWorldSpace = Vector3.yAxis * 3.1
		TweenService:Create(label.Parent,TweenInfo.new(.32),{StudsOffsetWorldSpace=Vector3.yAxis*2.3}):Play()
	end
	if stage~="Fresh" then dressCargo(fish,stage) end
end

local function clearTrips(s)
	for _, trip in s.trips do
		if trip.fish then trip.fish:Destroy() end
	end
	table.clear(s.trips)
	s.lastLaunch = -math.huge
end

local function forget(player)
	local s = sessions[player]
	if s then
		clearTrips(s)
		if s.plot:GetAttribute("OwnerId")==player.UserId or s.plot:GetAttribute("OwnerId")==0 then
			s.plot:SetAttribute("CrewActive",false)
		end
	end
	sessions[player] = nil
end

local function sync(player)
	local d, plot, built, stand = ownedStand(player)
	local s = sessions[player]
	if not d then
		if s then forget(player) end
		return
	end
	if not s or s.plot ~= plot or s.data ~= d or s.rebirths ~= d.rebirths then
		if s then forget(player) end
		s = {plot = plot, data = d, rebirths = d.rebirths, trips = {}, auto = false, toggleAt = 0}
		sessions[player] = s
	end
	local changed = false
	if s.stand ~= stand or s.queue ~= d.stall
		or not s.intake or not s.intake:IsDescendantOf(stand)
		or not s.outlet or not s.outlet:IsDescendantOf(stand) then
		clearTrips(s)
		s.stand, s.queue = stand, d.stall
		s.intake = stand:FindFirstChild("Intake", true)
		s.outlet = stand:FindFirstChild("Outlet", true)
		changed = true
	end
	local unit = d.buttons.BeltAuto and built:FindFirstChild("BeltAuto") or nil
	if unit ~= s.unit or (unit and (not s.prompt or not s.prompt:IsDescendantOf(unit))) then
		s.unit = unit
		s.prompt = unit and unit:FindFirstChild("AutoPrompt", true)
		if not s.prompt or not s.prompt:IsA("ProximityPrompt") then
			s.prompt = nil
			s.auto = false
		end
		changed = true
	end
	if changed or s.limit ~= capacity(d) or s.count ~= #d.stall then
		s.limit, s.count = capacity(d), #d.stall
		display(d, stand, s)
	end
	return s
end

local function toggle(prompt, player)
	if prompt.Name ~= "AutoPrompt" or not prompt.Enabled then return end
	local s = sync(player)
	local now = os.clock()
	if not s or s.prompt ~= prompt or now < s.toggleAt then return end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then return end
	local point = prompt.Parent
	local pos
	if point:IsA("Attachment") then pos = point.WorldPosition
	elseif point:IsA("BasePart") or point:IsA("Model") then pos = point:GetPivot().Position end
	if not pos or not ((root.Position-pos).Magnitude <= math.min(13, prompt.MaxActivationDistance + 2)) then return end
	s.toggleAt = now + 0.5
	s.auto = not s.auto
	s.feedAt = now + CC.AutoSeconds
	display(s.data, s.stand, s)
end

-- Visuals share the same epoch. No client calls can create or accelerate batches.
local function crewStep(player,s,d)
	local plot = s.plot
	if not d.buttons.CrewHire or not d.buttons.Kit_Pier then
		if s.start then plot:SetAttribute("CrewActive",false) s.start=nil end
		return
	end
	local now=workspace:GetServerTimeNow()
	if not s.start then
		s.start, s.trip = now, 0
		plot:SetAttribute("CrewCycle",Crew.Cycle)
		plot:SetAttribute("CrewStart",now)
		plot:SetAttribute("CrewActive",true)
	end
	local trip=math.floor((now-s.start)/Crew.Cycle)
	if trip<=s.trip then return end
	s.trip=trip
	-- Reserve space for hand-caught fish. A full line skips deliveries.
	local batch=(if d.buttons.CrewCrate then Crew.LargeBatch else Crew.Batch) * (1 + lines(d))
	local count=math.min(batch, capacity(d)-Crew.Reserve-#d.stall)
	if count<=0 then return end
	-- Common and uncommon market stock only, one chart behind the player.
	local best=Data.BestWaterIndex(player)
	local water=Config.Waters[1]
	for i=best-1,2,-1 do
		if Data.IsWaterUnlocked(player,Config.Waters[i].Id) then water=Config.Waters[i] break end
	end
	for _=1,count do
		local slot = rng:NextInteger(1, if rng:NextNumber()<0.3 then 4 else 2)
		local def = water.Fish[slot]
		table.insert(d.stall,{f=FishLogic.Key(water.Id,slot),w=FishLogic.RollWeight(def,rng),c=if Economy.Enabled() then true else nil})
	end
	-- River Crew (River cabin): a few River fish on top of the usual delivery
	local river = Config.WaterById.River
	if d.buttons.River_Crew and river and Data.IsWaterUnlocked(player, "River") then
		local extra = math.min(Config.RiverCrew.Batch, capacity(d)-Crew.Reserve-#d.stall)
		for _=1,extra do
			local slot = rng:NextInteger(1, if rng:NextNumber()<0.3 then 4 else 2)
			table.insert(d.stall,{f=FishLogic.Key("River",slot),w=FishLogic.RollWeight(river.Fish[slot],rng),c=if Economy.Enabled() then true else nil})
		end
	end
	display(d,s.stand,s)
	Data.Changed(player)
end

local function step(player)
	local s = sync(player)
	if not s or not s.intake or not s.outlet or not s.intake:IsA("BasePart")
		or not s.outlet:IsA("BasePart") then return end
	local d, trips = s.data, s.trips
	crewStep(player,s,d)
	local now = os.clock()
	-- No yielding between ownership validation and debit/credit.
	local head = trips[1]
	if head and head.item ~= d.stall[1] then
		clearTrips(s)
	elseif head and now >= head.due then
		local item = head.item
		local money = quote(player,d,item,1)
		table.remove(trips, 1)
		table.remove(d.stall, 1)
		Data.AddMoney(player, money, "Conveyor sold a fish")
		if head.fish then head.fish:Destroy() end
		if money > 0 then Net.Events.Effect:FireClient(player, "CustomerBuy", money) end
		s.count = #d.stall
		display(d, s.stand, s)
	end
	if s.auto and now >= s.feedAt then
		s.feedAt = now + CC.AutoSeconds
		local river=Plots.GetRiverPlot(player)
		local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local abroad=river and root and (root.Position-river:GetAttribute("Origin").Position).Magnitude < 200
		if not abroad and #d.backpack > 0 and #d.stall < capacity(d) then Customers.Stock(player) end
	end
	-- The moving prefix must stay immutable. Select only from waiting stock.
	local first = #trips + 1
	local item = d.stall[first]
	local interval = (if d.buttons.BeltMotor then CC.FastInterval else CC.Interval) / (1 + lines(d))
	if item and now - s.lastLaunch >= interval then
		local best,top=first,quote(player,d,item,1)
		for j=first+1,#d.stall do
			local value=quote(player,d,d.stall[j],1)
			if value>top then best,top=j,value end
		end
		if best~=first then
			item=table.remove(d.stall,best)
			table.insert(d.stall,first,item)
		end
		local duration = CC.Transit
		local ok, fish = pcall(animate, s, item, duration)
		if not ok then warn("[Customers] Belt visual:", fish) end
		s.lastLaunch = os.clock()
		table.insert(trips, {item = item, due = s.lastLaunch + duration, fish = ok and fish})
	end
	for _, trip in trips do
		showQuote(player,d,trip,now)
	end
end

function Customers.Unload(player)
	local d=ownedStand(player)
	if not d or #d.freight==0 then return false end
	while #d.freight>0 and #d.stall<capacity(d) do
		table.insert(d.stall,table.remove(d.freight,1))
	end
	if #d.freight==0 then d.freightDone=true end
	Data.Changed(player)
	return d.freightDone and #d.freight==0
end

function Customers.Start()
	if started then return end
	started = true
	Plots.StockHandler = Customers.Stock
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = true
		forget(player)
	end)
	Prompts.PromptTriggered:Connect(toggle)
	task.spawn(function()
		while task.wait(0.1) do
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(step, player)
				if not ok then warn("[Customers]", err) end
			end
		end
	end)
end

return Customers
