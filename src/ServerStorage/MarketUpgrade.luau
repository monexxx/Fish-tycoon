local MarketUpgrade = {}

function MarketUpgrade.Apply(shop)
	local top = assert(shop:FindFirstChild("CounterTop"), "FishShop needs CounterTop")
	local origin = top.CFrame * CFrame.new(0,top.Size.Y/2,0)
	local old = shop:FindFirstChild("HarborMarketDetails")
	if old and not old:GetAttribute("MarketUpgrade") then error("HarborMarketDetails already in use") end
	local root = Instance.new("Model")
	root.Name = "HarborMarketDetails"
	root:SetAttribute("MarketUpgrade",true)
	local group = root
	local V,C,A = Vector3.new,CFrame.new,CFrame.Angles
	local ball,drum = Enum.PartType.Ball,Enum.PartType.Cylinder
	local cream,red,navy,sea,gold,wood = "FFF1C9","ED5141","143353","118989","FFBC47","87432B"
	local function part(name,color,x,y,z,w,h,d,rot,shape,mat)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide,p.CanTouch,p.CanQuery = false,false,false
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Color = Color3.fromHex(color)
		p.Shape = shape or Enum.PartType.Block
		p.Size = V(w,h,d)
		p.CFrame = origin*C(x,y,z)*(rot or CFrame.identity)
		p.TopSurface,p.BottomSurface = Enum.SurfaceType.Smooth,Enum.SurfaceType.Smooth
		p.Parent = group
		return p
	end
	local function oval(name,color,x,y,z,w,h,d,angle)
		return part(name,color,x,y,z,w,h,d,A(0,0,angle or 0),ball)
	end
	local function link(name,color,a,b,r)
		local m = (a+b)/2
		return part(name,color,m.X,m.Y,m.Z,r,r,(a-b).Magnitude+r*.25,CFrame.lookAt(Vector3.zero,b-a))
	end
	-- Carry the full stall and both displays down to the ground.
	local function solid(name,color,x,y,z,w,h,d,mat)
		local p=part(name,color,x,y,z,w,h,d,nil,nil,mat)
		p.CanCollide,p.CanQuery=true,true
		return p
	end
	solid("Quay", "697989",0,-5.85,-.45,44,2.7,6.1,Enum.Material.Cobblestone)
	solid("PorchExtension","A4673D",0,-4.18,.05,44,.66,5.1,Enum.Material.WoodPlanks)
	part("Apron",navy,0,-4.15,2.64,44,.57,.14)
	part("Pinstripe",gold,0,-3.93,2.72,44,.11,.08)
	for _,p in shop:GetChildren() do
		if p.Name=="Step" and p:IsA("BasePart") then
			local i=math.clamp(math.round(5.5-p.Position.Y),0,2)
			p.CFrame=origin*C(0,-4.85-.75*i,3.54+i*1.88)
			p.Size=V(14,.75,1.88)
			p.Color=Color3.fromHex("8B9DAB")
			part("Nosing",cream,0,-4.52-.75*i,4.49+i*1.88,14,.1,.06)
		elseif p.Name=="Window" then
			p.Material=Enum.Material.SmoothPlastic
			p.Color=Color3.fromHex("FFD88B")
		end
	end
	for _,side in {-1,1} do
		for i=0,2 do
			local height=2.7-i*.75
			solid("Stair cheek",navy,7.36*side,-6.95+height/2,3.54+i*1.88,.72,height,1.88,Enum.Material.Slate)
			part("Cap",gold,7.36*side,-6.93+height,3.54+i*1.88,.8,.14,1.88)
		end
		for _,x in {10,15,20} do
			part("Pier brace",wood,x*side,-5.39,2.66,.68,3.02,.52,nil,nil,Enum.Material.Wood)
			part("Brass bolt",gold,x*side,-4.26,2.96,.21,.21,.1)
		end
	end
	-- Canvas sewn in alternating panels with rounded drops.
	part("Fascia",navy,0,9.17,.08,46,.86,.38)
	part("Piping",gold,0,9.6,.19,46,.12,.32)
	for i=-11,11 do
		local color = i%2==0 and red or cream
		part("Canvas",color,i*2,8.52,1.67,2,.19,3.8,A(.46,0,0),nil,Enum.Material.Fabric)
		part("Valance",color,i*2,7.48,3.33,2,.49,.18)
		oval("Scallop",color,i*2,7.26,3.33,2,.94,.18)
	end
	part("Lintel",sea,0,6.35,-5.75,39,.62,.48)
	part("LintelEdge",cream,0,6.04,-5.69,39,.13,.51)
	for _,s in {-1,1} do
		for _,x in {7*s,21*s} do
			for _,y in {-3.26,4.55} do
				part("PostCollar",sea,x,y,-3,1.54,.85,1.54)
				part("BrassBand",gold,x,y+.36,-3,1.61,.14,1.61)
			end
			link("Bracket",cream,V(x,5.28,-3),V(x,8.85,.1),.34)
		end
		for _,k in {-1,1} do
			local x = 12.5*s+4.27*k
			part("Shutter",sea,x,2.1,-5.6,1.83,5.55,.38)
			for j=-3,3 do
				part("Louver","32B4A6",x,2.1+j*.68,-5.36,1.48,.46,.17,A(-.28,0,0))
			end
		end
		part("WindowCrown",cream,12.5*s,4.95,-5.62,7.36,.41,.8)
		part("WindowBox",sea,12.5*s,-.94,-5.01,7.25,.84,1.17)
		part("BoxLip",cream,12.5*s,-.55,-4.99,7.45,.2,1.27)
		for j=-3,3 do
			local x = 12.5*s+j*.94
			oval("Leaves","389854",x,-.27,-5,.93,.87,.82,j*.5)
			oval("Bloom",j%2==0 and gold or red,x,.04,-4.7,.58,.56,.52)
		end
		part("DoorTrim",cream,s*3.22,.19,-5.65,.42,8.12,.46)
	end
	part("DoorCrown",cream,0,4.41,-5.65,6.86,.46,.46)
	part("CounterFace",navy,0,-2.16,1.54,10,3.29,.17)
	for i=-5,5 do
		part("PaintedSlat",sea,i*.89,-2.16,1.65,.83,2.74,.16)
	end
	for _,y in {-.73,-3.56} do
		part("CounterRail",cream,0,y,1.71,10.26,.27,.25)
	end
	part("CounterEdge",gold,0,-.25,1.83,10.6,.16,.1)
	local function fish(x,y,z,s,color,fin)
		oval("Catch",color,x,y,z,1.93,.77,.55)
		oval("Belly",cream,x,y-.16,z+.08,1.67,.43,.45)
		for _,k in {-1,1} do
			oval("Tail",fin,x+s*1.04,y+k*.18,z,.83,.34,.31,k*s*.59)
		end
		oval("Fin",fin,x+.16*s,y,z+.27,.55,.24,.1,.34*s)
		oval("Eye",navy,x-.59*s,y+.08,z+.23,.17,.17,.11)
	end
	fish(0,-2.1,1.97,1,gold,"FF851D")
	for _,s in {-1,1} do
		local x = s*3.46
		part("Ice", "C0EEFF",x,.24,0,3.34,.42,2.85)
		for _,k in {-1,1} do
			part("Tray",wood,x,.32,k*1.39,3.56,.64,.16)
			part("Side",wood,x+k*1.7,.32,0,.16,.64,2.7)
			part("TrayRim",gold,x,.63,k*1.39,3.57,.09,.18)
		end
		for i=-1,1 do
			fish(x-.13*s,.95-i*.14,i*.84,s,s==1 and "48BBDA" or "FF8465",s==1 and "2067A9" or "BE3740")
		end
	end
	-- Studio-generated classic R6 template keeps rebuilding synchronous and offline.
	local keeper = script.FisherR6:Clone()
	keeper.Name = "Fishmonger"
	keeper:ScaleTo(1.48)
	local floor = shop.Porch
	local feet = origin:PointToObjectSpace(floor.Position).Y + floor.Size.Y/2
	local base = origin*C(0,feet,-3.18)
	keeper:PivotTo(base*C(0,3*1.48,0)*A(0,math.pi,0))
	keeper.Parent = root
	group = keeper
	-- Outfit coordinates are in unscaled R6 studs above the porch.
	local function wear(body,name,color,x,y,z,w,h,d,rot,shape)
		local p = part(name,color,0,0,0,w*1.48,h*1.48,d*1.48,rot,shape)
		p.CFrame = base*C(x*1.48,y*1.48,z*1.48)*(rot or CFrame.identity)
		p.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0,weld.Part1 = body,p
		weld.Parent = p
		p.Anchored = false
	end
	local torso,head = keeper.Torso,keeper.Head
	wear(torso,"OilskinBib",navy,0,2.77,.53,1.76,1.5,.1)
	wear(torso,"Pocket",sea,0,2.93,.6,1,.46,.06)
	wear(torso,"PocketSeam",cream,0,3.14,.64,1,.06,.04)
	for _,side in {-1,1} do
		local arm = keeper[side==1 and "Left Arm" or "Right Arm"]
		wear(arm,"Sleeve",sea,side*1.5,3.35,0,1.01,1.3,1.02)
		wear(arm,"RolledCuff",cream,side*1.5,2.7,0,1.04,.18,1.06)
		wear(torso,"Strap",navy,side*.69,3.77,.53,.23,.5,.1)
		wear(torso,"Snap",gold,side*.69,3.51,.61,.09,.16,.16,A(0,math.pi/2,0),drum)
	end
	wear(torso,"Kerchief",red,0,3.94,0,1.32,.18,1.14)
	wear(torso,"Knot",red,0,3.83,.58,.23,.23,.16,A(0,0,.78))
	local vertical = A(0,0,math.pi/2)
	wear(head,"RainHat",gold,0,5.08,0,.49,1.43,1.43,vertical,drum)
	wear(head,"Band",navy,0,4.99,0,.13,1.46,1.46,vertical,drum)
	wear(head,"Brim",gold,0,4.89,0,.09,1.92,1.92,vertical,drum)

	-- Each wedge's tall (+Z) edge meets the ridge on either end.
	local roof = shop.Roof
	local ridge = roof.Ridge
	for _,g in roof:GetChildren() do
		if g.Name=="Gable" and g:IsA("WedgePart") then
			local z = ridge.CFrame:PointToObjectSpace(g.Position).Z
			g.CFrame = C(g.Position)*ridge.CFrame.Rotation*A(0,z>0 and math.pi or 0,0)
		end
	end
	if old then old:Destroy() end
	root.Parent = shop
	return root
end

return MarketUpgrade

