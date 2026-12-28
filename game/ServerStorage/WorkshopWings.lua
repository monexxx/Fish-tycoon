-- Plot-space workshop. Plots lifts the roof group 18 studs when the gallery opens.
local WorkshopWings = {}
local floor = 3.795
local wood, plank, plastic, metal = Enum.Material.Wood, Enum.Material.WoodPlanks, Enum.Material.SmoothPlastic, Enum.Material.Metal
local function color(hex) return Color3.fromHex(hex) end
local oak, dark, honey = color("96623a"), color("69442a"), color("c68c54")
local blue, navy = color("2869e1"), color("1946aa")
local roofBlue = color("2f5fbf") -- deeper slate-blue reads better on shingles
local iron, brass, cream = color("304456"), color("f5b444"), color("fff0cb")
local paint = {color("1eb5ab"), color("ee6244"), brass, blue}
local boards = {honey,color("bd804b"),color("cf955b"),color("c48951")}

function WorkshopWings.Build(m,L,id)
	local side = if id=="Kit_WallLeft" then -1 elseif id=="Kit_WallRight" then 1 else 0

	local group = Instance.new("Model")
	group.Name = "WorkshopWings"
	local function part(name,x,y,s,w,h,d,c,mat,solid,rot,shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = solid==true
		p.CanTouch = false
		p.CanQuery = p.CanCollide
		p.Material = mat or wood
		p.Color = c
		if shape then p.Shape = shape end
		p.Size = Vector3.new(w,h,d)
		p.CFrame = L(x,y,s)*(rot or CFrame.identity)
		p.Parent = group
		return p
	end
	local function box(n,x,y,s,w,h,d,c,mat)
		return part(n,x,floor+y,s,w,h,d,c,mat)
	end
	local function crate(x,y,s,c)
		box("Slatted crate",x,y+1.4,s,3.8,2.8,3.2,oak,plank)
		for _,k in {-1,1} do
			box("Crate strap",x+k*1.35,y+1.46,s,.22,2.92,3.3,iron,metal) -- 23 Dec: bottom flush with the crate, not through the shelf/floor
		end
		box("Catch tag",x,y+1.5,s-1.63,1.35,.72,.08,c,plastic)
	end
	local key=id:sub(5)
	local function solid(n,x,y,s,w,h,d,c,mat)
		return part(n,x,floor+y,s,w,h,d,c,mat or plank,true)
	end
	-- 23 Dec (lamps worker): warm interior lamps so the workshop reads at night. 8 lights per plot max:
	-- 2 wall lamps on each side wall (Kit_WallLeft/Right), 2 under the ridge (Kit_RoofRight; they rise into the loft
	-- with the roof), 2 under the gallery (Kit_Loft). Non-solid, no shadows. The light is tagged NightLight (NightClient
	-- fades it in at night, off by day) and the glass NightGlow (neon at night).
	local function lamp(x,y,s,top) -- glass centre at floor+y, hung from floor+top
		local z=2 -- lantern scale (a 120-stud hall needs a lantern you can see)
		box("Lamp cap",x,y+.92*z,s,1.6*z,.35*z,1.6*z,iron,metal)
		box("Lamp roof",x,y+1.2*z,s,1*z,.25*z,1*z,iron,metal)
		box("Lamp base",x,y-.9*z,s,1.3*z,.3*z,1.3*z,iron,metal)
		local hang=top-(y+1.32*z)
		if hang>0 then box("Lamp chain",x,y+1.32*z+hang/2,s,.2,hang,.2,iron,metal) end
		for _,c in {{-1,-1},{-1,1},{1,-1},{1,1}} do box("Lamp frame",x+c[1]*.6*z,y,s+c[2]*.6*z,.15*z,1.5*z,.15*z,iron,metal) end
		local glass=box("Lamp glass",x,y,s,1.1*z,1.5*z,1.1*z,color("ffb45c"),Enum.Material.Neon)
		glass.CastShadow=false
		glass:SetAttribute("DayMaterial","SmoothPlastic")
		glass:AddTag("NightGlow")
		local l=Instance.new("PointLight")
		l.Name="LampLight"
		l.Color=color("ffc488")
		l.Range=24 -- 23 Dec: was 40 / 2.2, which washed the interior out to near-white at night
		l.Brightness=1.2
		l.Shadows=false
		l:SetAttribute("NightBrightness",1.2)
		l:AddTag("NightLight")
		l.Parent=glass
	end
	local function stairs(dir)
		for i=1,8 do
			local h=floor*(9-i)/8
			part("Entry tread",0,h/2,dir*(55.5+i),16,h,1,boards[1+i%4],plank,true)
		end
	end
	local function window(x,s,y)
		local glass=solid("Harbor glass",x,y+8,s,20,8,.35,paint[1],Enum.Material.Glass)
		glass.Transparency=.65
		for _,dx in {-10,0,10} do box("Mullion",x+dx,y+8,s,.45,8,1.1,cream) end -- 1.1 deep: proud of the 1-deep wall faces (no z-fight)
		for _,dy in {4,12} do box("Sill",x,y+dy,s,21,.5,1.4,cream) end
	end
	local function facade(dir,y)
		local s=56*dir
		for _,k in {-1,1} do
			for _,dx in {16,52} do solid("Wall",k*dx,y+9,s,16,18,1,oak) end
			solid("Wainscot",34*k,y+2,s,20,4,1,dark)
			solid("Lintel",34*k,y+15,s,20,6,1,oak)
			if y>0 then window(34*k,s,y) end
			box("Corner",59.5*k,y+9,s,1.6,18,1.6,dark)
		end
		if y==0 then solid("Header",0,16,s,16,4,1,dark)
		else solid("Gallery wall",0,y+9,s,16,18,1,oak) end
		box("Cornice",0,y+17.5,s,120,.9,1.5,cream) -- .9 tall: top/bottom no longer flush with wall tops/gallery
	end
	local function flank(k,y)
		local x=k*60
		solid("Skirting",x,y+2,0,1,4,111,dark)
		solid("Cladding",x,y+15,0,1,6,111,oak)
		for i=-2,2 do
			local p=solid("Clerestory",x,y+8,i*22.2,1,8,22.2,paint[1],Enum.Material.Glass)
			p.Transparency=.7
			for _,d in {-11.1,0} do box("Stud",x,y+9,i*22.2+d,1.6,18,1,dark) end
		end
	end
	if key=="Deck" then
		for i=1,35 do
			part("Floorboards",0,floor-.5,-56+(i-.5)*3.2,124,1,3.2,boards[1+i%4],plank,true)
		end
		for _,k in {-1,1} do
			for _,dir in {-1,1} do
				solid("Apron",35*k,-.5,59*dir,54,1,6,oak)
				for _,x in {10,35,61} do part("Footing",x*k,1.4,61*dir,1.5,2.8,1.5,dark) end
			end
			box("Aisle inlay",8*k,.025,0,.24,.05,110,cream)
		end
		stairs(-1)
		-- 22 Dec: the tackle bench (rods) and the order board are their own pads now:
		-- Deco_RodRack / Deco_NoticeBoard in TycoonBuilder. The floor builds only the floor.
	elseif key=="Stairs" then
		stairs(1)
		for i=1,6 do
			part("Dock landing",0,-.17,63.5+i,16,.64,1,boards[1+i%4],plank,true)
		end
	elseif side~=0 then
		flank(side,0)
		for _,s in {-22.2,22.2} do -- wall lamps on the studs, bracket into the cladding
			box("Lamp bracket",side*58.1,15.2,s,2.4,.3,.3,iron,metal)
			lamp(side*57.2,12,s,15.05)
		end
	elseif key=="WallFront" or key=="WallBack" then
		facade(if key=="WallFront" then -1 else 1,0)
	elseif key:sub(1,6)=="Window" then
		local i=tonumber(key:sub(7))
		window(if i%2==1 then -34 else 34,if i<=2 then -56 else 56,0)
	elseif key=="Door" then
		for _,dir in {-1,1} do
			-- 23 Dec (build order): track + sliders touch the facade face (s 56.5), no 0.25 gap
			box("Sliding track",0,14,56.75*dir,34,.5,.5,iron,metal)
			for _,k in {-1,1} do
				box("Open slider",12.5*k,7,56.8*dir,8,13.6,.6,paint[1],plank)
				for _,y in {1,13} do box("Door band",12.5*k,y,57.15*dir,8,.5,.2,cream) end
			end
		end
	elseif key=="Gable" then
		for _,dir in {-1,1} do
			for i=1,24 do
				box("Gable siding",0,18+(i-.5)*.5,56*dir,5*(25-i),.5,1,oak)
			end
		end
	elseif key=="RoofLeft" or key=="RoofRight" then
		local k=if key=="RoofLeft" then -1 else 1
		local tilt=CFrame.Angles(0,0,-k*math.atan(.2))
		-- 22 Dec: shingle roof (MaterialService FT_Shingles is the RoofShingles override); the metal seams are gone
		part("Shingle roof",31*k,floor+23.8,0,63.3,1,118,roofBlue,Enum.Material.RoofShingles,false,tilt)
		box("Fascia",62*k,17.4,0,.7,1.6,118,navy)
		if k==1 then
			box("Ridge cap",0,30.5,0,1.5,.65,118,navy,metal)
			for _,s in {-28,28} do lamp(0,17,s,30.4) end -- hang from the ridge (rise into the loft with the roof)
		end
	elseif key=="Supports" then
		for _,k in {-1,1} do
			for _,s in {-48,-16,16,48} do
				local x=if k<0 then -40 else 36
				solid("Gallery post",x,8.5,s,1,17,1,dark)
				box("Capital",x,16.5,s,2,1,2,brass)
			end
		end
	elseif key=="Loft" then
		local function slab(a,b,u,v)
			solid("Gallery",(a+b)/2,17.5,(u+v)/2,b-a,1,v-u,honey)
		end
		slab(-60,-54,-56,56)
		slab(-54,-42,-56,-28)
		slab(-54,-42,8,56)
		slab(-42,14,-56,56)
		slab(34,60,-56,56)
		for _,k in {-1,1} do
			slab(14,34,k*51-5,k*51+5)
			flank(k,18)
			facade(k,18)
			solid("Viewing rail",24,20,k*46,20,4,.45,dark)
			if k<0 then
				-- 23 Dec (conveyor lead): a framed gap where the upstairs line's chute passes through to the bay
				-- (ReplicatedStorage.FlowLayout.Up): low sill under the chute, brass end posts, invisible guard above
				local U=require(game:GetService("ReplicatedStorage"):WaitForChild("FlowLayout")).Up
				local g0,g1=U.chuteS-U.gapHalf,U.chuteS+U.gapHalf
				solid("Balustrade",14,20,(g0-46)/2,.4,4,g0+46,dark)
				solid("Balustrade",14,20,(g1+46)/2,.4,4,46-g1,dark)
				box("Handrail",14,22,(g0-46.5)/2,.7,.35,g0+46.5,brass)
				box("Handrail",14,22,(g1+46.5)/2,.7,.35,46.5-g1,brass)
				local sill=U.sillTop-floor-18 -- sill height above the gallery top
				solid("Chute sill",14,18+sill/2,U.chuteS,.4,sill,g1-g0,dark)
				for _,gs in {g0,g1} do box("Gap post",14,20.2,gs+(if gs<U.chuteS then -.25 else .25),.7,4.4,.5,brass) end
				local guard=solid("Collider",14,18+sill+(10-sill)/2,U.chuteS,.4,10-sill,g1-g0,dark)
				guard.Transparency=1
				guard.CastShadow=false
			else
				solid("Balustrade",24+10*k,20,0,.4,4,92,dark)
				box("Handrail",24+10*k,22,0,.7,.35,93,brass)
			end
			solid("Stair guard",-48+6.25*k,20,-10,.45,4,36,oak)
		end
		solid("Stair guard",-48,20,-28,13,4,.45,oak)
		for _,s in {-28,28} do lamp(-14,13.5,s,17) end -- hang under the gallery floor (ground floor, now the ridge lamps are upstairs)
		for i=1,24 do
			solid("Stair tread",-48,.75*i-.375,-28+(i-.5)*1.5,12,.75,1.5,boards[1+i%4])
		end
	elseif key=="LoftTrim" then
		for _,x in {-34,46} do
			for _,s in {-40,40} do
				solid("Desk",x,19.5,s,12,3,4,dark)
				box("Desktop",x,21.2,s,13,.4,5,honey)
				box("Ledger",x,21.6,s,3,.4,2,cream)
			end
		end
		box("Vault",51,22,-49,8,8,6,iron,metal)
		box("Safe dial",51,22,-45.9,3,3,.4,brass,metal)
		-- 23 Dec (build order): the roster hangs ON the loft back wall (inner face s 55.5), clear of the window (x <= 44.5)
		box("Crew roster",52,24,55.25,13,8,.5,navy)
		for j=1,5 do box("Roster row",52,20+j*1.25,54.95,10,.4,.15,cream) end
	elseif key=="DryingRack" then
		for _,x in {-36,-22} do solid("Rack post",x,21,28,.6,6,.6,dark) end
		box("Rack",-29,24,28,15,.5,.5,oak)
		for i=-3,3 do
			local fish=box("Drying catch",-29+2*i,22.2,28,1.3,3,.8,paint[1+i%4],plastic)
			fish.Shape=Enum.PartType.Ball
		end
	elseif key=="ShipWheel" then
		-- 23 Dec (build order): the chart panel was a 0.5 board 1 stud above the floor and 2 off the wall; now a cabinet
		-- on the floor against the wall studs (x 59.2), the wheel on an axle into it
		box("Chart panel",58,5.5,12,2.4,11,14,navy)
		box("Wheel axle",56.55,5,12,.6,.5,.5,iron,metal)
		for i=1,6 do
			part("Spoke",56,floor+5,12,.6,.4,8,honey,wood,false,CFrame.Angles(i*math.pi/6,0,0))
		end
		part("Hub",55.6,floor+5,12,1.5,2,2,brass,metal,false,nil,Enum.PartType.Cylinder)
	elseif key=="Shelf" then
		for _,y in {0,4,8} do
			box("Shelf",-56.7,y+.3,-39,5,.6,16,dark) -- x -56.7: back edge touches the wall studs (x -59.2) instead of passing through
			for i=-1,1 do crate(-57,y+.6,-39+5*i,paint[i+2]) end
		end
	elseif key=="Barrels" then
		for i=1,3 do crate(-57,0,20+i*4,paint[i]) end
	elseif key=="Rug" then
		box("Rug",-26,.04,-37,18,.08,10,paint[1],Enum.Material.Fabric)
	elseif key=="PorchRoof" then
		for _,k in {-1,1} do box("Awning",0,15,60*k,22,.7,8,roofBlue,Enum.Material.RoofShingles) end
	elseif key=="Railings" then
		for _,k in {-1,1} do
			for _,dir in {-1,1} do
				for i=0,5 do box("Post",k*(11+i*10),1.65,61*dir,.6,3.3,.6,dark) end -- 3.3 tall: post tops stand above the rail top
				box("Rail",36*k,3,61*dir,50,.4,.4,cream)
			end
		end
	elseif key=="Chimney" then
		box("Stack",-38,25,-31,5,9,5,iron,Enum.Material.Brick)
		box("Cap",-38,30,-31,6,1,6,dark)
	elseif key=="Lanterns" then
		-- 23 Dec (build order, Daniel: "lights should not be bought before you get the second floor"): they hang on short
		-- chains from the gallery underside (floor+17, slab x -42..14). Sold after Kit_Loft; an old save that owns them
		-- without the loft builds nothing until it has one (TycoonBuilder.HangsOn sets WaitsFor).
		if m:GetAttribute("WaitsFor") then group.Parent=m return group end
		for _,k in {-1,1} do
			for _,s in {-42,0,42} do
				box("Lantern chain",k*12,16.15,s,.2,1.7,.2,iron,metal)
				box("Shade",k*12,15,s,3,.6,3,iron,metal)
				box("Lantern",k*12,14,s,1.7,1.5,1.7,cream,Enum.Material.Neon)
			end
		end
	elseif key=="FishSign" then
		box("Sign",0,22,-57,20,6,.6,navy)
		box("Fish",0,22,-57.5,10,4,.8,paint[1]).Shape=Enum.PartType.Ball
		box("Eye",3,22.5,-58,.65,.65,.3,cream)
		part("Tail",-5.5,floor+22,-57.5,3,3,.5,brass,plastic,false,CFrame.Angles(0,0,math.pi/4))
	end
	group.Parent=m
	return group
end

return WorkshopWings
