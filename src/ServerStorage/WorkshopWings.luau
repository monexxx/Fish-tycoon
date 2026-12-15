-- Plot-space additions. Call once after scaling the kit.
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
	if side==0 and id~="Kit_Deck" then return end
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
	if side==0 then
		-- Half-open rectangles in plot coordinates. All trim replaces floor area.
		local function strip(a,b,u,v,c)
			part("Deck edging",(a+b)/2,floor-.64,(u+v)/2,b-a,1.28,v-u,c,wood,true)
		end
		local function field(a,b,u,v)
			local rows = math.ceil((v-u)/3.2)
			local pitch = (v-u)/rows
			for i=1,rows do
				local x = a
				while x<b do
					local stop = math.min(b,x+((x==a and i%2==0) and 19 or 32))
					if b-stop<8 then stop=b end
					part("Loading planks",(x+stop)/2,floor-.48,u+(i-.5)*pitch,stop-x,.96,pitch,boards[1+(i+math.floor(x/10))%4],plank,true)
					x=stop
				end
			end
		end
		for _,k in {-1,1} do
			local function span(a,b) return math.min(k*a,k*b),math.max(k*a,k*b) end
			local a,b=span(60.8,62)
			strip(a,b,-62,62,dark)
			a,b=span(48.6,60.8)
			field(a,b,-36.45,36.45)
			a,b=span(12.5,13.6)
			strip(a,b,36.45,62,oak)
			a,b=span(13.6,60.8)
			field(a,b,36.45,60.8)
			strip(a,b,60.8,62,dark)
			for _,s in {-60,-34,-10,14,38,60} do
				part("Dock footing",k*61.3,1.25,s,1.4,2.5,1.8,dark)
			end
		end
		field(-60.8,60.8,-48,-36.45)
		for _,bounds in {{-60.8,-8},{8,31},{45,60.8}} do
			local a,b=bounds[1],bounds[2]
			field(a,b,-60.8,-48)
			strip(a,b,-62,-60.8,dark)
		end
		for _,x in {0,38} do
			local width = if x==0 then 16 else 14
			for _,k in {-1,0,1} do
				local w = if k==0 then width-1.6 else .8
				part("Loading ramp",x+k*(width/2-.4),floor/2,-55,w,floor,14,
					if k==0 then honey else dark,plank,true,CFrame.Angles(0,math.pi,0),Enum.PartType.Wedge)
			end
		end
		-- Packing stations against the inland wall, away from both approaches.
		for _,x in {-26,21} do
			crate(x,0,-39,cream)
			crate(x+4,0,-39,paint[1])
			crate(x+2,2.9,-39,brass)
		end
	else
		local x = side*52
		local tilt = CFrame.Angles(0,0,-side*math.atan(.15))
		local function roof(n,dx,dy,s,w,h,d,c,mat)
			local offset = tilt:VectorToWorldSpace(Vector3.new(dx,dy,0))
			part(n,x+offset.X,21+offset.Y,s,w,h,d,c,mat,false,tilt)
		end
		roof("Blue canopy",0,0,-7.5,19.8,.65,79,blue,plastic)
		for i=-4,4 do
			roof("Raised seam",i*2.35,.38,-7.5,.17,.16,79,navy,plastic)
		end
		for _,k in {-1,1} do
			roof("Eave",k*9.67,-.39,-7.5,.46,1.36,79,navy,plastic)
			roof("Eave stripe",k*9.67,-1.16,-7.5,.42,.18,79,cream,plastic)
		end
		for _,s in {-46,-27,-8,13,31} do
			roof("Crossbeam",0,-.96,s,19.6,1.2,1.15,dark,wood)
			for _,k in {-1,1} do
				local px = x+side*k*9.4
				local top = 20-k*1.41
				box("Timber upright",px,(top-floor)/2,s,1.05,top-floor,1.05,oak)
				box("Post shoe",px,.66,s,1.42,1.32,1.42,iron,metal)
				box("Post band",px,1.4,s,1.25,.18,1.25,brass,metal)
				part("Knee brace",px-side*k*1.28,top-2.22,s,.68,4.2,.72,dark,wood,false,CFrame.Angles(0,0,side*k*.785))
			end
			part("Pendant",x,18.75,s,1.8,.48,1.8,iron,metal)
			part("Lamp",x,18.16,s,1.16,.83,1.16,cream,Enum.Material.Neon)
		end
		if side<0 then
			for _,s in {-36,-17,22} do
				for _,k in {-1,1} do
					box("Bench trestle",-58.5,1.5,s+k*5,4,3,.65,dark)
				end
				box("Stock shelf",-58.5,.72,s,4,.34,10,honey)
				box("Sales counter",-58.5,3.25,s,4.6,.5,12,oak)
				box("Brass lip",-56.16,3.25,s,.1,.23,12,brass,metal)
				for i=-1,1 do
					local t=s+i*3.1
					local c=paint[i+2]
					box("Tackle case",-58.2,1.54,t,3,1.3,2.8,c,plastic)
					box("Case lid",-58.2,2.28,t,3.1,.22,2.88,iron,plastic)
					box("Latch",-56.64,1.99,t,.14,.45,.48,cream,metal)
				end
				if s==-36 then
					for i=-2,2 do
						local t=s+i*2.15
						for _,y in {3.68,5.36} do
							part("Spool rim",-58.5,floor+y,t,.3,2,2,iron,metal,false,CFrame.Angles(0,0,math.pi/2),Enum.PartType.Cylinder)
						end
						part("Fishing line",-58.5,floor+4.52,t,1.4,1.6,1.6,paint[1+i%4],plastic,false,CFrame.Angles(0,0,math.pi/2),Enum.PartType.Cylinder)
					end
				else
					box("Rod stand",-59,3.8,s,1.6,.6,11,dark)
					for i=-2,2 do
						local t=s+i*2.2
						local c=paint[1+i%4]
						box("Cork grip",-59,5.1,t,.42,2,.42,honey)
						box("Rod blank",-59,9.1,t,.21,6,.21,iron,metal)
						box("Rod tip",-59,12.58,t,.15,.96,.15,c,plastic)
						part("Reel",-58.54,floor+5.9,t,.78,1.06,1.06,c,metal,false,nil,Enum.PartType.Cylinder)
						part("Hub",-58.06,floor+5.9,t,.2,.52,.52,brass,metal,false,nil,Enum.PartType.Cylinder)
						box("Line",-58.47,9.46,t,.05,6.1,.05,cream,plastic)
						box("Tip guide",-58.74,12.48,t,.6,.13,.14,brass,metal)
					end
				end
			end
		end
	end
	group.Parent=m
	return group
end

return WorkshopWings
