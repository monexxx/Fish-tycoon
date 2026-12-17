-- Plot-space workshop. Plots lifts the roof group 18 studs when the gallery opens.
local WorkshopWings = {}
local floor = 3.795
local wood, plank, plastic, metal = Enum.Material.Wood, Enum.Material.WoodPlanks, Enum.Material.SmoothPlastic, Enum.Material.Metal
local function color(hex) return Color3.fromHex(hex) end
local oak, dark, honey = color("96623a"), color("69442a"), color("c68c54")
local blue, navy = color("2869e1"), color("1946aa")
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
			box("Crate strap",x+k*1.35,y+1.42,s,.22,2.92,3.3,iron,metal)
		end
		box("Catch tag",x,y+1.5,s-1.63,1.35,.72,.08,c,plastic)
	end
	local key=id:sub(5)
	local function solid(n,x,y,s,w,h,d,c,mat)
		return part(n,x,floor+y,s,w,h,d,c,mat or plank,true)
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
		for _,dx in {-10,0,10} do box("Mullion",x+dx,y+8,s,.45,8,1,cream) end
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
		box("Cornice",0,y+17.5,s,120,1,1.5,cream)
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
		-- Tackle bench and town order board.
		solid("Tackle bench",-46,1.6,46,16,3.2,4,dark)
		box("Worktop",-46,3.4,46,17,.4,5,honey)
		for j=-2,2 do
			local x=-46+j*3
			box("Cork grip",x,4.6,47,.4,2,.4,oak)
			box("Rod",x,9,47,.18,7,.18,iron,metal)
			box("Float",x,12.5,47,.35,.7,.35,paint[1+(j+2)%4])
			box("Reel",x,5.6,46.6,.8,.8,.7,brass,metal)
		end
		box("Orders",-35,6,-54,17,9,.6,dark)
		for j=-2,2 do box("Delivery ticket",-35+j*3,6+j%2,-53.6,2.5,4,.1,cream,plastic) end
	elseif key=="Stairs" then
		stairs(1)
		for i=1,6 do
			part("Dock landing",0,-.17,63.5+i,16,.64,1,boards[1+i%4],plank,true)
		end
	elseif side~=0 then
		flank(side,0)
	elseif key=="WallFront" or key=="WallBack" then
		facade(if key=="WallFront" then -1 else 1,0)
	elseif key:sub(1,6)=="Window" then
		local i=tonumber(key:sub(7))
		window(if i%2==1 then -34 else 34,if i<=2 then -56 else 56,0)
	elseif key=="Door" then
		for _,dir in {-1,1} do
			box("Sliding track",0,14,57*dir,34,.5,.5,iron,metal)
			for _,k in {-1,1} do
				box("Open slider",12.5*k,7,57*dir,8,13.6,.6,paint[1],plank)
				for _,y in {1,13} do box("Door band",12.5*k,y,57.4*dir,8,.5,.2,cream) end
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
		part("Standing seam roof",31*k,floor+23.8,0,63.3,1,118,blue,metal,false,tilt)
		for s=-58,58,4 do part("Seam",31*k,floor+24.32,s,63.3,.25,.23,navy,metal,false,tilt) end
		box("Fascia",62*k,17.4,0,.7,1.6,118,navy)
		if k==1 then box("Ridge cap",0,30.5,0,1.5,.65,118,navy,metal) end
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
			solid("Balustrade",24+10*k,20,0,.4,4,92,dark)
			box("Handrail",24+10*k,22,0,.7,.35,93,brass)
			solid("Stair guard",-48+6.25*k,20,-10,.45,4,36,oak)
		end
		solid("Stair guard",-48,20,-28,13,4,.45,oak)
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
		box("Crew roster",46,24,52,15,8,.5,navy)
		for j=1,5 do box("Roster row",46,20+j*1.25,51.7,11,.4,.15,cream) end
	elseif key=="DryingRack" then
		for _,x in {-36,-22} do solid("Rack post",x,21,28,.6,6,.6,dark) end
		box("Rack",-29,24,28,15,.5,.5,oak)
		for i=-3,3 do
			local fish=box("Drying catch",-29+2*i,22.2,28,1.3,3,.8,paint[1+i%4],plastic)
			fish.Shape=Enum.PartType.Ball
		end
	elseif key=="ShipWheel" then
		box("Chart panel",57,6,12,.5,10,14,navy)
		for i=1,6 do
			part("Spoke",56,floor+5,12,.6,.4,8,honey,wood,false,CFrame.Angles(i*math.pi/6,0,0))
		end
		part("Hub",55.6,floor+5,12,1.5,2,2,brass,metal,false,nil,Enum.PartType.Cylinder)
	elseif key=="Shelf" then
		for _,y in {0,4,8} do
			box("Shelf",-57,y+.3,-39,5,.6,16,dark)
			for i=-1,1 do crate(-57,y+.6,-39+5*i,paint[i+2]) end
		end
	elseif key=="Barrels" then
		for i=1,3 do crate(-57,0,20+i*4,paint[i]) end
	elseif key=="Rug" then
		box("Rug",-26,.04,-37,18,.08,10,paint[1],Enum.Material.Fabric)
	elseif key=="PorchRoof" then
		for _,k in {-1,1} do box("Awning",0,15,60*k,22,.7,8,blue,metal) end
	elseif key=="Railings" then
		for _,k in {-1,1} do
			for _,dir in {-1,1} do
				for i=0,5 do box("Post",k*(11+i*10),1.6,61*dir,.6,3.2,.6,dark) end
				box("Rail",36*k,3,61*dir,50,.4,.4,cream)
			end
		end
	elseif key=="Chimney" then
		box("Stack",-38,25,-31,5,9,5,iron,Enum.Material.Brick)
		box("Cap",-38,30,-31,6,1,6,dark)
	elseif key=="Lanterns" then
		for _,k in {-1,1} do
			for _,s in {-42,0,42} do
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

