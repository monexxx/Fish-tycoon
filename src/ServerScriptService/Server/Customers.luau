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
local FishModels = require(RS:WaitForChild("FishModels"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Plots = require(script.Parent:WaitForChild("Plots"))

local Customers = {}
local sessions = {}
local leaving = setmetatable({}, {__mode = "k"})
local started = false

local function capacity(d)
	local base = if d.buttons.Kit_Shelf then CC.ShelfSize else CC.StandSize
	return base + (if d.buttons.CrewCrate then Crew.ExtraCapacity else 0)
end

local function standRate(d)
	local b = d.buttons
	local rate = CC.PriceBonus
	if b.Kit_Loft and b.Kit_DryingRack then rate *= CC.RackMultiplier end
	if b.BeltIce then rate *= CC.IceBonus end
	if b.Kit_Counter then rate *= CC.PackBonus end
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
			suffix = if s and s.auto then "  •  Auto ON" else "  •  Auto OFF"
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
	local batch=if d.buttons.CrewCrate then Crew.LargeBatch else Crew.Batch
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
		table.insert(d.stall,{f=FishLogic.Key(water.Id,slot),w=FishLogic.RollWeight(def,rng)})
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
		local money = math.floor(FishLogic.BaseValue(item.f, item.w) * Data.MoneyMult(player) * standRate(d))
		table.remove(trips, 1)
		table.remove(d.stall, 1)
		Data.AddMoney(player, money, "Conveyor sold a fish")
		if head.fish then head.fish:Destroy() end
		Net.Events.Effect:FireClient(player, "CustomerBuy", money)
		s.count = #d.stall
		display(d, s.stand, s)
	end
	if s.auto and now >= s.feedAt then
		s.feedAt = now + CC.AutoSeconds
		if #d.backpack > 0 and #d.stall < capacity(d) then Customers.Stock(player) end
	end
	local item = d.stall[#trips + 1]
	local interval = if d.buttons.BeltMotor then CC.FastInterval else CC.Interval
	if item and now - s.lastLaunch >= interval then
		local duration = CC.Transit
		local ok, fish = pcall(animate, s, item, duration)
		if not ok then warn("[Customers] Belt visual:", fish) end
		s.lastLaunch = os.clock()
		table.insert(trips, {item = item, due = s.lastLaunch + duration, fish = ok and fish})
	end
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
