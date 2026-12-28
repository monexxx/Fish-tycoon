-- Cosmetic crew. Sample the whole trip from the plot clock, including after streaming in.
local RunService = game:GetService("RunService")
local plots = workspace:WaitForChild("Plots")
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, pi = Color3.fromRGB, math.pi
local navy, cream, gold = rgb(28,48,70), rgb(255,244,211), rgb(255,181,41)
local teal, red, boot = rgb(24,158,153), rgb(234,84,53), rgb(37,34,43)
local active = {}

local function smooth(x)
	x = math.clamp(x,0,1)
	return x*x*(3-2*x)
end

local function block(parent,name,size,color,offset)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name,size,color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true,false,false,false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface,p.BottomSurface = Enum.SurfaceType.Smooth,Enum.SurfaceType.Smooth
	p.CFrame = offset or CFrame.identity
	p.Parent = parent
	return p
end

-- Rigid groups use the first part as their local origin.
local function group(parent,name,size,color)
	local m = Instance.new("Model")
	m.Name = name
	m.PrimaryPart = block(m,name,size,color)
	m.Parent = parent
	return m
end

local function worker(parent,name,shirt,skin)
	local body = group(parent,name,V(1.72,1.8,.94),shirt)
	block(body,"Oilskins",V(1.76,.84,.99),navy,CF(0,-.49,0))
	block(body,"Collar",V(1.32,.19,1),cream,CF(0,.78,0))
	local head = group(parent,"Head",V(1.36,1.24,1.24),skin)
	block(head,"Beanie",V(1.43,.44,1.31),shirt,CF(0,.68,0))
	block(head,"Fold",V(1.54,.24,1.41),navy,CF(0,.47,0))
	block(head,"Patch",V(.35,.25,.06),gold,CF(0,.48,-.72))
	block(head,"Smile",V(.32,.058,.04),boot,CF(0,-.29,-.63))
	local arms, legs = {}, {}
	for _,k in {-1,1} do
		block(head,"Eye",V(.12,.2,.05),boot,CF(k*.32,.05,-.63))
		block(body,"Strap",V(.23,.89,.08),navy,CF(k*.56,.36,-.48))
		block(body,"Buckle",V(.25,.2,.1),gold,CF(k*.56,.17,-.52))
		local arm = group(parent,"Sleeve",V(.69,1.28,.78),shirt)
		block(arm,"Cuff",V(.72,.18,.81),cream,CF(0,-.52,0))
		block(arm,"Glove",V(.65,.55,.72),gold,CF(0,-.88,0))
		arms[k] = arm
		local leg = group(parent,"Trouser",V(.76,1.33,.81),navy)
		block(leg,"Boot",V(.8,.52,1.06),boot,CF(0,-.9,-.11))
		legs[k] = leg
	end
	local tip
	if name=="Deckhand" then
		local arm = arms[1]
		local grip = CF(0,-.88,0)*A(.52,0,0)
		local rod = block(arm,"Cane",V(.115,6,.115),cream,grip*CF(0,-2.6,0))
		block(arm,"Grip",V(.2,1.3,.2),boot,grip)
		block(arm,"Reel",V(.42,.42,.3),gold,grip*CF(.24,-.36,0))
		tip = Instance.new("Attachment")
		tip.Position=V(0,-3,0)
		tip.Parent=rod
	end
	return function(base,stride,bend,reach,look)
		local hips = base*CF(0,1.82-.58*bend+.09*stride^2,0)
		local chest = hips*A(-.64*bend,0,0)*CF(0,.87,0)
		body:PivotTo(chest)
		head:PivotTo(chest*CF(0,1.53,0)*A(.27*bend,look,0))
		for _,k in {-1,1} do
			local swing = k*stride
			legs[k]:PivotTo(base*CF(k*.43,1.16+.18*math.abs(swing),-.39*swing)*A(.52*swing,0,0))
			arms[k]:PivotTo(chest*CF(k*1.22,.55,0)*A(reach-.59*swing*(1-math.min(1,reach)),0,0)*CF(0,-.63,0))
		end
	end,tip
end

local function fishBox(parent)
	local box = group(parent,"Catch",V(2.2,1.12,1.61),rgb(188,119,60))
	for _,y in {-.46,.46} do
		block(box,"Rim",V(2.32,.17,1.72),gold,CF(0,y,0))
	end
	for _,k in {-1,1} do
		block(box,"Band",V(.15,1.15,1.75),navy,CF(k*.81,0,0))
	end
	block(box,"Ice",V(2.04,.12,1.49),cream,CF(0,.57,0))
	for j=-1,1 do
		local cf = CF(0,.73,j*.46)*A(0,j*.12,0)
		local tint = if j==0 then red else teal
		block(box,"Fish",V(1.35,.39,.39),tint,cf).Shape = Enum.PartType.Ball
		block(box,"Tail",V(.32,.32,.28),tint,cf*CF(-.71,0,0)*A(0,0,.78))
		block(box,"Eye",V(.12,.1,.12),navy,cf*CF(.39,.15,0))
	end
	return box
end

-- Plot coordinates use negative Z toward sea. Pass the left rail opening at s80.5.
-- DOCK IN STEPS (22 Dec): the dock is bought piece by piece, so the porter's pickup and the deckhands follow
-- what is built: left pier (Dock_LeftPier) -> its arm; else the main pier end (Dock_MainPier); else the jetty end.
local TAIL = { V(0,0,-64), V(0,3.795,-56), V(0,3.795,-50), V(24,3.795,-50) }
local ROUTES = {
	left = { start = { V(-38,0,-80.5), V(-10,0,-80.5), V(0,0,-78) }, pickup = V(-38,.59,-82.04) },
	main = { start = { V(0,0,-118), V(0,0,-78) }, pickup = V(0,.59,-120) },
	jetty = { start = { V(0,0,-98), V(0,0,-78) }, pickup = V(0,.59,-100) },
}
local function makePath(kind)
	local route = table.clone(ROUTES[kind].start)
	for _,p in TAIL do table.insert(route,p) end
	local distances = {0}
	local total = 0
	for i=2,#route do
		total += (route[i]-route[i-1]).Magnitude
		distances[i] = total
	end
	local function point(d)
		for i=2,#route do
			if d <= distances[i] then
				return route[i-1]:Lerp(route[i],math.max(0,d-distances[i-1])/(distances[i]-distances[i-1]))
			end
		end
		return route[#route]
	end
	return point,total,ROUTES[kind].pickup
end

-- which dock pieces stand on this plot ("left|1|0|1" = left pier, boats 1 and 3)
local function layoutOf(plot)
	local built = plot:FindFirstChild("Built")
	local function has(id) return built ~= nil and built:FindFirstChild(id) ~= nil end
	local kind = if has("Dock_LeftPier") then "left" elseif has("Dock_MainPier") then "main" else "jetty"
	local sig = kind
	for i=1,3 do sig ..= if has("Dock_Boat"..i) then "|1" else "|0" end
	return kind,sig
end

local function create(plot,origin,marina)
	local kind,sig = layoutOf(plot)
	local point,total,pickupAt = makePath(kind)
	local folder = Instance.new("Folder")
	folder.Name = "DockCrew"
	local porter = worker(folder,"Porter",gold,rgb(170,100,65))
	local hands = {}
	-- Skiff cockpit is .68 above the hull origin. Stay between thwarts. Only boats that are built get a deckhand.
	for i,b in {{-38.6,70.5,.09,teal},{-36,90.5,pi-.06,red},{39,85.5,-.1,gold}} do
		if string.sub(sig,2*i+#kind,2*i+#kind) ~= "1" then continue end
		local pose,tip = worker(folder,"Deckhand",b[4],if i==2 then rgb(129,76,53) else rgb(245,182,128))
		local deck = origin*CF(b[1],-3.32,-b[2]-20)*A(0,b[3],0)*CF(0,0,if i==3 then 1.76 else .4)
		hands[i] = {pose,deck*A(0,if i==3 then pi/2 else -pi/2,0)}
		local float=block(folder,"Float",V(.46,.52,.46),red,hands[i][2]*CF(1.2,-.68,-9))
		float.Shape=Enum.PartType.Ball
		local endpoint=Instance.new("Attachment")
		endpoint.Parent=float
		local line=Instance.new("Beam")
		line.Attachment0,line.Attachment1=tip,endpoint
		line.Width0,line.Width1,line.FaceCamera=.035,.035,true
		line.Parent=float
	end
	local box = fishBox(folder)
	local function animate(t)
		for i,h in hands do
			local phase = t*pi*(i+2)/6+i*2
			local dip = .5+.5*math.sin(phase)
			h[1](h[2],0,.21*dip,1.66-.26*dip,.27*math.cos(phase))
		end
		-- Start empty at intake, collect the next load, tip it at the cycle boundary.
		local back = smooth(t/.32)
		local lift = smooth((t-5.22)/.58)
		local drop = smooth((t-11.53)/.47)
		local returning = t<5
		local progress = if returning then math.clamp((t-.32)/4.68,0,1) else math.clamp((t-6.1)/5.43,0,1)
		local d = total*(if returning then 1-progress else progress)
		local dir = point(d+2)-point(d-2)
		local yaw = math.atan2(-dir.X,-dir.Z)
		if returning then
			yaw += pi
			yaw = pi+(yaw-pi)*back - pi/2*smooth((t-4.77)/.23)
		else
			yaw = -pi+(yaw+pi)*smooth((t-5.8)/.3)
			yaw -= pi/2*smooth((t-11.28)/.25)
		end
		local base = origin*CF(point(d))*A(0,yaw,0)
		local stride = math.sin(progress*30*pi)
		local bend = smooth((t-4.93)/.29)*(1-lift)
		local grip = smooth((t-4.9)/.32)
		local reach = grip*(.91+.48*lift+.5*drop)+1.89*(1-back)
		porter(base,stride,bend,reach,.09*math.sin(t*4))
		local pickup = origin*CF(pickupAt)*A(0,pi,0)
		local carry = base*CF(0,2.52+.09*stride^2+.56*drop,-1.54-.68*drop)*A(-1.22*drop,0,0)
		box:PivotTo(if lift==0 then pickup else pickup:Lerp(carry,lift))
		if not folder.Parent then folder.Parent = plot end
	end
	return {folder=folder,animate=animate,origin=origin,marina=marina,sig=sig}
end

local scan = 0
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local now = workspace:GetServerTimeNow()
	scan -= dt
	if scan<=0 then
		scan = .3
		for _,plot in plots:GetChildren() do
			local origin = plot:GetAttribute("Origin")
			if typeof(origin)~="CFrame" or plot:GetAttribute("CrewActive")~=true then continue end
			local distance = (camera.CFrame.Position-origin:PointToWorldSpace(V(0,0,-78))).Magnitude
			local crew = active[plot]
			if crew and (distance>205 or origin~=crew.origin or select(2,layoutOf(plot))~=crew.sig) then
				crew.folder:Destroy()
				active[plot] = nil
			elseif not crew and distance<190 then
				local marina = plot:FindFirstChild("Marina",true)
				if marina then active[plot] = create(plot,origin,marina) end
			end
		end
	end
	for plot,crew in active do
		local start,cycle = plot:GetAttribute("CrewStart"),plot:GetAttribute("CrewCycle") or 12
		if plot.Parent~=plots or plot:GetAttribute("CrewActive")~=true or not crew.marina:IsDescendantOf(plot)
			or typeof(start)~="number" or typeof(cycle)~="number" or cycle<=0 or now<start then
			crew.folder:Destroy()
			active[plot] = nil
		else
			crew.animate((now-start)%cycle*12/cycle)
		end
	end
end)
