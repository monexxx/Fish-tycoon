--!strict
-- Expand from the permanent 4096-square home sea. Leave a cutout for every chart.
local Players=game:GetService("Players")
local map=workspace:WaitForChild("Map")
local folder=Instance.new("Folder")
folder.Name="OpenSea"
folder.Parent=map
local tile=1024
local active:{[string]:Folder}={}
local charts={}
for _,zone in workspace.Zones:GetChildren() do
	local w=zone:FindFirstChild("Water")
	if w and w:IsA("BasePart") then
		local lo,hi=w.Position-w.Size/2,w.Position+w.Size/2
		table.insert(charts,{lo.X,lo.Z,hi.X,hi.Z})
	end
end

local function patch(parent:Folder,x:number,z:number,r:number,b:number)
	if r<=x or b<=z then return end
	for _,c in charts do
		local a,d,e,f=math.max(c[1],x),math.max(c[2],z),math.min(c[3],r),math.min(c[4],b)
		if a<e and d<f then
			patch(parent,x,z,a,b)
			patch(parent,e,z,r,b)
			patch(parent,a,z,e,d)
			patch(parent,a,f,e,b)
			return
		end
	end
	for _,template in {map.Water,map.SeaFloor} do
		local part=template:Clone()
		part.Size=Vector3.new(r-x,part.Size.Y,b-z)
		part.Position=Vector3.new((r+x)/2,part.Position.Y,(b+z)/2)
		part.Parent=parent
	end
end
local function update()
	local wanted:{[string]:boolean}={}
	local function cover(pos:Vector3)
		local ix,iz=math.floor(pos.X/tile),math.floor(pos.Z/tile)
		for i=ix-1,ix+1 do for j=iz-1,iz+1 do
			if i>=-2 and i<2 and j>=-2 and j<2 then continue end
			local key=i.."_"..j
			wanted[key]=true
			if not active[key] then
				local cell=Instance.new("Folder")
				cell.Name=key
				patch(cell,i*tile,j*tile,(i+1)*tile,(j+1)*tile)
				cell.Parent=folder
				active[key]=cell
			end
		end end
	end
	for _,p in Players:GetPlayers() do if p.Character then cover(p.Character:GetPivot().Position) end end
	local boats=workspace:FindFirstChild("Boats")
	if boats then for _,boat in boats:GetChildren() do if boat:IsA("Model") then cover(boat:GetPivot().Position) end end end
	for key,cell in active do
		if not wanted[key] then cell:Destroy() active[key]=nil end
	end
end
while true do update() task.wait(.5) end
