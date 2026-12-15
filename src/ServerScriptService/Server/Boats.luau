--!strict
-- Boats: drivable boats launched from a player's dock (one boat per player).
-- Physics: the hull floats with an AlignPosition that only pushes on Y, an AlignOrientation
-- keeps it upright and turns it, and a LinearVelocity (X/Z only) drives it. The server reads
-- the VehicleSeat (WASD) and stops the boat before it runs onto land.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Net = require(script.Parent:WaitForChild("Net"))

local Boats = {}

local folder = Instance.new("Folder")
folder.Name = "Boats"
folder.Parent = workspace

type BoatState = { model: Model, root: BasePart, seat: VehicleSeat, def: any, yaw: number, speed: number, waterY: number, len: number, ap: AlignPosition, ao: AlignOrientation, lv: LinearVelocity, wake: ParticleEmitter, owner: Player, t: number }
local active: { [Player]: BoatState } = {}

local rgb = Color3.fromRGB
local M = Enum.Material

---------------------------------------------------------------------
-- Water checks
---------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function waterHit(point: Vector3): RaycastResult?
	local exclude: { Instance } = { folder }
	local bob = workspace:FindFirstChild("Bobbers")
	if bob then
		table.insert(exclude, bob)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
	local r = workspace:Raycast(Vector3.new(point.X, 60, point.Z), Vector3.new(0, -100, 0), rayParams)
	if r and r.Instance:GetAttribute("WaterId") then
		return r
	end
	return nil
end
Boats.WaterHit = waterHit

---------------------------------------------------------------------
-- Building
---------------------------------------------------------------------
local function weldPart(root: BasePart, cls: string, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?, collide: boolean?): BasePart
	local p = Instance.new(cls) :: BasePart
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = root.CFrame * offset
	p.Anchored = false
	p.Massless = true
	p.CanCollide = collide ~= false
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	p.Parent = root.Parent
	return p
end

local function P(root: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?, collide: boolean?): BasePart
	return weldPart(root, "Part", name, size, offset, color, mat, collide)
end

local function W(root: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?): BasePart
	return weldPart(root, "WedgePart", name, size, offset, color, mat, true)
end

local function cyl(root: BasePart, name: string, len: number, dia: number, offset: CFrame, color: Color3, mat: Enum.Material?, collide: boolean?): BasePart
	local p = P(root, name, Vector3.new(len, dia, dia), offset, color, mat, collide)
	;(p :: Part).Shape = Enum.PartType.Cylinder
	return p
end

local function seat(root: BasePart, cls: string, name: string, offset: CFrame, color: Color3): Seat | VehicleSeat
	local s = weldPart(root, cls, name, Vector3.new(2.2, 0.5, 1.8), offset, color, M.Fabric, true) :: any
	if cls == "VehicleSeat" then
		s.HeadsUpDisplay = false
		s.MaxSpeed = 0
		s.Torque = 0
	end
	return s
end

local VERT = CFrame.Angles(0, 0, math.rad(90)) -- cylinder standing up

local builders: { [string]: (root: BasePart) -> (VehicleSeat, number, CFrame) } = {}

-- each builder fills the model around `root` (the hull) and returns the driver seat,
-- the boat length and where the wake comes out (relative to root)
-- Visual fittings never participate in contacts. Keep the existing collision
-- geometry separate so the silhouette can taper without changing handling.
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local chrome, ink = rgb(186,199,209), rgb(23,28,37)
local function trim(r: BasePart, n: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, cls: string?)
	local p = weldPart(r, cls or "Part", n, size, cf, color, mat, false)
	p.CanTouch = false
	p.CanQuery = false
	return p
end

local function bar(r: BasePart, n: string, a: Vector3, b: Vector3, width: number, height: number, color: Color3, mat: Enum.Material?)
	return trim(r,n,V(width,height,(b-a).Magnitude+0.02),CFrame.lookAt((a+b)/2,b),color,mat)
end

-- Horizontal wedges meet at the centreline, with the point toward -Z.
local function prow(r: BasePart, half: number, y: number, h: number, z: number, depth: number, color: Color3, mat: Enum.Material?)
	for _,s in {-1,1} do
		trim(r,"Foredeck",V(h,half,depth),C(s*half/2,y,z-depth/2)*A(0,0,-s*math.pi/2),color,mat,"WedgePart")
	end
end

local function helm(r: BasePart, x: number, y: number, z: number)
	local cf = C(x,y,z)*A(-0.45,0,0)
	for i=1,10 do
		local t = i*math.pi/5
		trim(r,"Grip",V(0.31,0.085,0.09),cf*A(0,0,t)*C(0,0.44,0),ink)
	end
	for i=1,3 do
		trim(r,"Spoke",V(0.08,0.43,0.06),cf*A(0,0,i*2*math.pi/3)*C(0,-0.21,0),chrome,M.Metal)
	end
	cyl(r,"Hub",0.48,0.23,cf*C(0,0,-0.16)*A(0,math.pi/2,0),ink,M.Metal,false)
end

builders.Rowboat = function(root)
	root.Size = Vector3.new(4.6, 0.8, 10)
	local wood, light, brass = rgb(91,55,39), rgb(145,94,58), rgb(216,164,77)
	root.Color = wood
	root.Material = M.WoodPlanks
	for _, side in {-1,1} do
		P(root, "Side", Vector3.new(0.4, 1.5, 10), CFrame.new(side * 2.45, 0.75, 0) * CFrame.Angles(0, 0, side * math.rad(-14)), light, M.WoodPlanks).Transparency = 1
		P(root, "Rim", Vector3.new(0.5, 0.25, 10.2), CFrame.new(side * 2.65, 1.55, 0), wood, M.Wood)
	end
	W(root, "Bow", Vector3.new(4.6, 1.5, 2.6), CFrame.new(0, 0.75, -6.25) * CFrame.Angles(0, 0, math.pi), light, M.WoodPlanks).Transparency = 1
	P(root, "Stern", Vector3.new(5, 1.6, 0.4), CFrame.new(0, 0.8, 5), light, M.WoodPlanks)
	for _,z in {-3,0.6} do
		P(root, "Bench", Vector3.new(4.6, 0.3, 1.2), CFrame.new(0, 0.95, z), wood, M.Wood)
	end
	local driver = seat(root, "VehicleSeat", "DriverSeat", CFrame.new(0, 0.9, 3.4), wood) :: VehicleSeat
	seat(root, "Seat", "Seat", CFrame.new(0, 0.9, -2.2), wood)

	for i=-3,3 do
		trim(root,"Floorboard",V(0.61,0.07,9.7),C(i*0.63,0.43,0),if i%2==0 then wood else light,M.Wood)
	end
	prow(root,2.3,0.59,1.56,-5,2.55,wood,M.Wood)
	for _,s in {-1,1} do
		for i=0,3 do
			local x,y = s*(2.33+i*0.1),0.18+i*0.38
			local tone = if i%2==0 then wood else light
			trim(root,"Clinker",V(0.32,0.39,10),C(x,y,0)*A(0,0,-s*0.24),tone,M.Wood)
			bar(root,"Stem plank",V(x,y,-4.94),V(0,y+0.21,-7.48),0.32,0.4,tone,M.Wood)
		end
		bar(root,"Bow rail",V(s*2.65,1.55,-4.98),V(0,1.77,-7.46),0.42,0.24,wood,M.Wood)
		for _,z in {-4,-1,1.9,4.4} do
			trim(root,"Rib",V(0.16,1.1,0.18),C(s*2.25,0.91,z)*A(0,0,-s*0.24),wood,M.Wood)
			cyl(root,"Rivet",0.05,0.12,C(s*2.66,1.69,z)*VERT,brass,M.Metal,false)
		end
		local at = C(s*2.98,1.84,0.5)*A(0,-s*0.12,0)*A(0.055,0,0)
		cyl(root,"Oarlock",0.5,0.24,C(s*2.84,1.76,0.55)*VERT,brass,M.Metal,false)
		cyl(root,"Ash shaft",6.2,0.15,at*A(0,math.pi/2,0),light,M.Wood,false)
		trim(root,"Paddle",V(0.14,0.56,1.65),at*C(0,0,3.55),light,M.Wood)
		trim(root,"Binding",V(0.16,0.58,0.14),at*C(0,0,3.92),wood,M.Wood)
	end
	for _,z in {-2.2,3.4} do
		trim(root,"Thwart",V(4.65,0.22,1.74),C(0,0.91,z),light,M.Wood)
	end
	for _,y in {1.48,2.16} do
		cyl(root,"Lantern brass",0.13,0.61,C(0,y,-5.7)*VERT,brass,M.Metal,false)
	end
	cyl(root,"Lantern",0.6,0.4,C(0,1.82,-5.7)*VERT,rgb(255,201,101),M.Neon,false)
	trim(root,"Transom cap",V(5.5,0.19,0.54),C(0,1.59,5),wood,M.Wood)
	cyl(root,"Bollard",0.52,0.32,C(1.86,1.87,5)*VERT,brass,M.Metal,false)
	trim(root,"Cleat",V(0.85,0.12,0.22),C(1.86,2.13,5),brass,M.Metal)
	return driver, 12, CFrame.new(0, -0.2, 5.4)
end

builders.Speedboat = function(root)
	root.Size = Vector3.new(5.6, 1, 12)
	local red, white, dark, carpet = rgb(190,25,40), rgb(243,239,231), rgb(47,51,59), rgb(68,71,77)
	root.Color = red
	for _, side in {-1,1} do
		P(root, "Side", Vector3.new(0.4, 1.6, 12), CFrame.new(side * 2.8, 0.8, 0), white).Transparency = 1
	end
	W(root, "Bow", Vector3.new(6, 1.6, 4.5), CFrame.new(0, 0.8, -8.25) * CFrame.Angles(0, 0, math.pi), white).Transparency = 1
	W(root, "BowDeck", Vector3.new(5.4, 0.3, 4.2), CFrame.new(0, 1.65, -8.1), red).Transparency = 1
	P(root, "Deck", Vector3.new(5.2, 0.2, 2.8), CFrame.new(0, 1.55, -4.5), red).Transparency = 1
	W(root, "Windshield", Vector3.new(5, 1.4, 1.2), CFrame.new(0, 2.3, -2.6), rgb(170, 220, 255), M.Glass).Transparency = 1
	P(root, "Dash", Vector3.new(4.6, 0.8, 1), CFrame.new(0, 1.3, -1.6), dark).Transparency = 1
	local driver = seat(root, "VehicleSeat", "DriverSeat", CFrame.new(-1, 0.85, 0.2), dark) :: VehicleSeat
	seat(root, "Seat", "Seat", CFrame.new(1.2, 0.85, 0.2), dark)
	P(root, "BackBench", Vector3.new(5, 0.5, 1.6), CFrame.new(0, 0.85, 3.6), dark).Transparency = 1
	P(root, "Engine", Vector3.new(1.6, 2, 1.4), CFrame.new(0, 1.2, 6.6), dark, M.Metal)

	prow(root,3,0.39,1.56,-6,4.5,red)
	prow(root,2.55,1.19,0.09,-6,3.83,carpet,M.Fabric)
	trim(root,"Casting deck",V(5.23,0.21,2.96),C(0,1.13,-4.52),carpet,M.Fabric)
	trim(root,"Cockpit",V(5.25,0.06,5.4),C(0,0.54,-0.33),carpet,M.Fabric)
	trim(root,"Livewell",V(5.2,0.59,3.34),C(0,0.81,4.33),carpet,M.Fabric)
	for _,s in {-1,1} do
		trim(root,"Gunwale",V(0.42,1.34,12),C(s*2.8,0.62,0),red)
		for i,y in {0.35,0.58,1.13} do
			local color = if i==3 then ink else white
			local h = if i==2 then 0.06 else 0.13
			trim(root,"Rub rail",V(0.09,h,12),C(s*3,y,0),color)
			bar(root,"Bow stripe",V(s*3,y,-6),V(0,y,-10.5),0.09,h,color)
		end
		for _,z in {-4.43,4.32} do
			trim(root,"Locker",V(2.26,0.05,2.48),C(s*1.25,if z<0 then 1.25 else 1.13,z),dark,M.Fabric)
			trim(root,"Latch",V(0.31,0.05,0.13),C(s*0.53,if z<0 then 1.29 else 1.17,z),chrome,M.Metal)
		end
		local x = 0.1+s*1.1
		trim(root,"Bucket",V(1.94,1.36,0.38),C(x,1.52,1.09)*A(0.16,0,0),ink)
		trim(root,"Insert",V(1.31,1.08,0.16),C(x,1.55,0.91)*A(0.16,0,0),dark,M.Fabric)
		for _,d in {-1,1} do
			trim(root,"Piping",V(0.09,1.1,0.13),C(x+d*0.68,1.55,0.91)*A(0.16,0,0),red)
		end
		trim(root,"Vent",V(0.06,0.32,0.8),C(s*0.81,1.41,6.6),ink)
	end
	for _,z in {-6.55,4.56} do
		cyl(root,"Pedestal",0.81,0.21,C(0,1.59,z)*VERT,chrome,M.Metal,false)
		trim(root,"Fishing pad",V(1.73,0.32,1.17),C(0,2,z),ink)
		trim(root,"Lumbar",V(1.66,0.78,0.26),C(0,2.41,z+0.51)*A(0.17,0,0),dark)
		trim(root,"Welt",V(1.75,0.07,1.19),C(0,2,z),red)
	end
	trim(root,"Console",V(2.31,1.18,1.08),C(-1,1.15,-1.79),ink)
	trim(root,"Screen",V(2.24,0.71,0.1),C(-1,2,-2.16)*A(0.6,0,0),rgb(52,79,98),M.Glass).Transparency=0.32
	helm(root,-1,1.76,-1.03)
	trim(root,"Cowling",V(1.45,0.26,1.26),C(0,2.26,6.6),ink)
	trim(root,"Engine band",V(1.64,0.16,1.44),C(0,1.78,6.6),red)
	trim(root,"Skeg",V(0.42,1.52,0.61),C(0,-0.44,6.87),ink,M.Metal)
	return driver, 16, CFrame.new(0, -0.3, 7.2)
end

builders.Trawler = function(root)
	root.Size = Vector3.new(9, 1.6, 18)
	local blue, white, dark = rgb(20,37,66), rgb(245,245,241), rgb(219,226,233)
	root.Transparency = 1
	for _, side in {-1,1} do
		P(root, "Hull", Vector3.new(0.6, 2.4, 18), CFrame.new(side * 4.5, 1.2, 0), blue).Transparency = 1
	end
	W(root, "Bow", Vector3.new(9.6, 2.4, 6), CFrame.new(0, 1.2, -12) * CFrame.Angles(0, 0, math.pi), blue).Transparency = 1
	P(root, "Deck", Vector3.new(8.4, 0.3, 18), CFrame.new(0, 0.95, 0), rgb(150, 110, 70), M.WoodPlanks).Transparency = 1
	P(root, "Stern", Vector3.new(9.6, 2.4, 0.6), CFrame.new(0, 1.2, 9), blue).Transparency = 1
	local cabin = CFrame.new(0, 3.6, 4.5)
	for _, side in {-1,1} do
		P(root, "CabinWall", Vector3.new(0.4, 4.6, 6), cabin * CFrame.new(side * 3, 0, 0), white).Transparency = 1
	end
	P(root, "CabinBack", Vector3.new(6.4, 4.6, 0.4), cabin * CFrame.new(0, 0, 3), white).Transparency = 1
	P(root, "CabinFront", Vector3.new(6.4, 1.6, 0.4), cabin * CFrame.new(0, -1.5, -3), white).Transparency = 1
	P(root, "CabinTop", Vector3.new(6.4, 0.2, 0.4), cabin * CFrame.new(0, 2.1, -3), white).Transparency = 1
	P(root, "Roof", Vector3.new(7, 0.5, 6.8), cabin * CFrame.new(0, 2.5, 0), blue).Transparency = 1
	local driver = seat(root, "VehicleSeat", "DriverSeat", CFrame.new(0, 1.4, 4.2), dark) :: VehicleSeat
	P(root, "Dash", Vector3.new(4, 1.2, 0.8), CFrame.new(0, 1.7, 2.2), dark).Transparency = 1
	cyl(root, "Mast", 9, 0.5, CFrame.new(0, 6.6, -3) * VERT, white, M.Metal).Transparency = 1
	for i,off in {C(-2.6,1.4,-2),C(2.6,1.4,-2),C(-2.6,1.4,-6.5),C(2.6,1.4,-6.5)} do
		seat(root, "Seat", "Seat" .. i, off, white)
	end
	for i,x in {-1.4,0.2} do
		P(root, "Crate", Vector3.new(1.4, 1, 1.2), CFrame.new(x, 1.6, -8.6 + i * 0.4) * CFrame.Angles(0, i * 0.3, 0), rgb(170, 120, 70), M.WoodPlanks).Transparency = 1
	end

	trim(root,"Teak platform",V(9.8,0.31,23.9),C(0,0.94,-2.95),rgb(158,112,81),M.WoodPlanks)
	for _,s in {-1,1} do
		local x=s*3.47
		cyl(root,"Pontoon",21.6,2.1,C(x,-0.23,-1.92)*A(0,math.pi/2,0),chrome,M.Metal,false)
		local nose = trim(root,"Float nose",V(2.08,2.08,3.8),C(x,-0.23,-12.67),chrome,M.Metal) :: Part
		nose.Shape=Enum.PartType.Ball
		for _,z in {-10,0,7} do
			cyl(root,"Collar",0.17,2.15,C(x,-0.23,z)*A(0,math.pi/2,0),white,M.Metal,false)
		end
		trim(root,"Fender",V(0.13,0.32,23.95),C(s*4.89,0.94,-2.95),white)
		for i,y in {1.82,1.26,1.56,2.21,2.61} do
			local h = if i==1 then 1.48 elseif i==5 then 0.19 else 0.093
			local w = if i==1 then 0.31 else 0.39
			local color = if i==1 then blue else white
			local a,b = V(s*4.56,y,7.86),V(s*4.56,y,-11.5)
			local c,d = V(s*3.48,y,-12.58),V(s*3.48,y,8.94)
			bar(root,"Panel",a,b,w,h,color)
			bar(root,"Forward turn",b,c,w,h,color)
			bar(root,"Aft turn",a,d,w,h,color)
			bar(root,"Bow gate",c,V(0,y,-12.58),w,h,color)
			bar(root,"Transom",d,V(0,y,8.94),w,h,color)
		end
		for _,z in {-2,-6.5} do
			trim(root,"Lounge base",V(2.93,0.46,2.24),C(s*2.83,1.33,z),white)
			trim(root,"Bolster",V(2.93,1.15,0.44),C(s*2.83,2.03,z+1)*A(0.12,0,0),white)
			trim(root,"Navy welt",V(2.96,0.13,0.49),C(s*2.83,2.31,z+1.04)*A(0.12,0,0),blue)
		end
		trim(root,"Settee",V(1.43,0.69,5.9),C(s*3.53,1.43,4.5),white)
		trim(root,"Backrest",V(0.48,1.07,5.9),C(s*4.04,2.16,4.5),white)
		local foot=V(s*3.05,1.75,4.7)
		for _,z in {-4.45,7.63} do
			bar(root,"Bimini brace",foot,V(s*3.97,6.03,z),0.14,0.14,chrome,M.Metal)
			bar(root,"Stanchion",V(s*4.22,2.53,z),V(s*3.97,6.03,z),0.12,0.12,ink,M.Metal)
		end
		bar(root,"Diagonal",V(s*4.21,2.52,-4.43),V(s*3.94,6,1.4),0.13,0.13,chrome,M.Metal)
		trim(root,"Valance",V(0.16,0.32,12.4),C(s*4,5.96,1.6),blue,M.Fabric)
		trim(root,"Edge piping",V(0.18,0.06,12.42),C(s*4,5.83,1.6),white)
	end
	for i=-2,2 do
		trim(root,"Bimini",V(1.65,0.19,12.4),C(i*1.6,6.44-i*i*0.095,1.6)*A(0,0,-i*0.118),blue,M.Fabric)
	end
	trim(root,"Aft lounge",V(5.83,1.37,0.59),C(0,1.79,7.52),white)
	trim(root,"Sunbed",V(5.68,0.64,1.54),C(0,1.41,6.54),white)
	trim(root,"Helm",V(3.84,1.66,1.43),C(0,1.91,1.84),white)
	trim(root,"Instruments",V(3.45,0.61,0.11),C(0,2.35,2.55),blue)
	trim(root,"Wind deflector",V(3.74,0.78,0.09),C(0,3.07,1.34)*A(0.45,0,0),rgb(70,102,127),M.Glass).Transparency=0.46
	helm(root,0,2.43,2.79)
	trim(root,"Captain back",V(2.25,1.48,0.33),C(0,2.06,5.12),white)
	cyl(root,"Antenna",4.55,0.1,C(0,8.62,-3)*VERT,chrome,M.Metal,false)
	cyl(root,"Beacon",0.36,0.29,C(0,11,-3)*VERT,white,M.Neon,false)
	return driver, 24, CFrame.new(0, -0.5, 9.4)
end

local function build(boatId: string, owner: Player): (Model, BasePart, VehicleSeat, number, CFrame)
	local m = Instance.new("Model")
	m.Name = owner.Name .. "_" .. boatId
	m:SetAttribute("OwnerId", owner.UserId)
	m:SetAttribute("BoatId", boatId)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.Material = M.SmoothPlastic
	root.CFrame = CFrame.new()
	root.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.3, 0.2)
	root.Parent = m
	local driver, len, wakeAt = builders[boatId](root)
	m.PrimaryPart = root
	return m, root, driver, len, wakeAt
end

---------------------------------------------------------------------
-- Launch / despawn
---------------------------------------------------------------------
function Boats.Despawn(player: Player)
	local st = active[player]
	if st then
		active[player] = nil
		st.model:Destroy()
	end
end

function Boats.Get(player: Player): Model?
	local st = active[player]
	return st and st.model
end

-- Spawns `boatId` for `player` at `at` (a CFrame in the water facing out to sea).
function Boats.Launch(player: Player, boatId: string, at: CFrame): (boolean, string?)
	local def = GameConfig.BoatById[boatId]
	if not def then
		return false, "Unknown boat"
	end
	local hit = waterHit(at.Position)
	if not hit then
		return false, "No water there!"
	end
	Boats.Despawn(player)
	local m, root, driver, len, wakeAt = build(boatId, player)
	local waterY = hit.Position.Y
	local floatY = waterY + root.Size.Y * 0.5 - 0.35
	local _, yaw = at:ToEulerAnglesYXZ()
	m:PivotTo(CFrame.new(at.Position.X, floatY, at.Position.Z) * CFrame.Angles(0, yaw, 0))

	local att = Instance.new("Attachment")
	att.Name = "Drive"
	att.Parent = root
	local ap = Instance.new("AlignPosition")
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att
	ap.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	ap.MaxAxesForce = Vector3.new(0, 400000, 0)
	ap.Responsiveness = 25
	ap.Position = Vector3.new(0, floatY, 0)
	ap.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = 2000000
	ao.Responsiveness = 18
	ao.CFrame = CFrame.Angles(0, yaw, 0)
	ao.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	lv.MaxAxesForce = Vector3.new(150000, 0, 150000)
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root

	local wakeAtt = Instance.new("Attachment")
	wakeAtt.Name = "Wake"
	wakeAtt.CFrame = wakeAt
	wakeAtt.Parent = root
	local wake = Instance.new("ParticleEmitter")
	wake.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wake.Color = ColorSequence.new(Color3.new(1, 1, 1))
	wake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	wake.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.5) })
	wake.Lifetime = NumberRange.new(0.8, 1.4)
	wake.Speed = NumberRange.new(1, 3)
	wake.SpreadAngle = Vector2.new(40, 10)
	wake.EmissionDirection = Enum.NormalId.Back
	wake.Rate = 0
	wake.Parent = wakeAtt

	m.Parent = folder
	root:SetNetworkOwner(nil)
	local st: BoatState = { model = m, root = root, seat = driver, def = def, yaw = yaw, speed = 0, waterY = waterY, len = len, ap = ap, ao = ao, lv = lv, wake = wake, owner = player, t = 0 }
	active[player] = st

	-- only the owner may drive; friends can use the other seats
	driver:GetPropertyChangedSignal("Occupant"):Connect(function()
		local hum = driver.Occupant
		local who = hum and Players:GetPlayerFromCharacter(hum.Parent)
		if hum and who ~= player then
			local weld = driver:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
			hum.Sit = false
			if who then
				Net.Toast(who, "Only " .. player.DisplayName .. " can drive this boat. Sit in another seat!", "error")
			end
			return
		end
		if root.Parent then
			pcall(function()
				root:SetNetworkOwner(if who then who else nil)
			end)
		end
		if who then
			Net.Toast(who, "⛵ WASD to drive. Press Space to get out. You can fish from the boat!", "info")
		end
	end)
	return true, nil
end

---------------------------------------------------------------------
-- Driving
---------------------------------------------------------------------
local function step(st: BoatState, dt: number)
	st.t += dt
	local throttle = st.seat.ThrottleFloat
	local steer = st.seat.SteerFloat
	if not st.seat.Occupant then
		throttle, steer = 0, 0
	end
	local def = st.def
	local target = if throttle >= 0 then throttle * def.Speed else throttle * def.Speed * 0.4
	local accel = if math.abs(target) > math.abs(st.speed) then def.Speed * 0.6 else def.Speed * 1.2
	if st.speed < target then
		st.speed = math.min(target, st.speed + accel * dt)
	else
		st.speed = math.max(target, st.speed - accel * dt)
	end
	-- turn (a bit slower when standing still, reversed when backing up)
	local turnScale = 0.35 + 0.65 * math.min(1, math.abs(st.speed) / (def.Speed * 0.5))
	st.yaw -= steer * def.Turn * turnScale * dt * (if st.speed < -0.5 then -1 else 1)
	local heading = CFrame.Angles(0, st.yaw, 0)
	local dir = heading.LookVector
	-- stop at the shore: is there water a little ahead of the bow / behind the stern?
	if math.abs(st.speed) > 0.1 then
		local sign = if st.speed > 0 then 1 else -1
		local probe = st.root.Position + dir * sign * (st.len * 0.5 + 2 + math.abs(st.speed) * 0.15)
		if not waterHit(probe) then
			st.speed = 0
		end
	end
	st.lv.VectorVelocity = dir * st.speed
	local frac = st.speed / def.Speed
	st.ao.CFrame = heading * CFrame.Angles(math.rad(frac * 5) + math.sin(st.t * 1.7) * 0.015, 0, -steer * frac * 0.12 + math.sin(st.t * 1.3) * 0.02)
	st.ap.Position = Vector3.new(0, st.waterY + st.root.Size.Y * 0.5 - 0.35 + math.sin(st.t * 2.1) * 0.08, 0)
	st.wake.Rate = if math.abs(st.speed) > 2 then 10 + math.abs(frac) * 50 else 0
end

function Boats.Start()
	RunService.Heartbeat:Connect(function(dt)
		for player, st in active do
			if not st.model.Parent or not st.root.Parent then
				active[player] = nil
			else
				step(st, dt)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		Boats.Despawn(player)
	end)
end

return Boats

