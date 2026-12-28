-- Local presentation only. The server owns hiring, fish inventory and sale value.
local R = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
if not require(R:WaitForChild("GameConfig")).StationWorkers.Enabled then return end
local W = require(R:WaitForChild("WorkerLayout"))
local B = require(R:WaitForChild("BeltFish"))
local plots = workspace:WaitForChild("Plots")
local actors = {}
local CF,V,C = CFrame.new,Vector3.new,Color3.fromHex
local navy,white,orange = C("17354a"),C("fff5d8"),C("ffad3b")
local uniforms = {
 Cutter={"da5746","294957","b46d47"}, Filleter={"f5f6ea","1c9893","efb575"},
 Packer={"27938b","245689","955838"}, Cooler={"3968a6","79d6ef","de9562"}
}
local function make(plot,model,r)
 local origin=plot:GetAttribute("Origin")
 if not origin then return end
 local suit=uniforms[r.role]
 local shirt,accent,skin=C(suit[1]),C(suit[2]),C(suit[3])
 local rig=Instance.new("Model")
 rig.Name=r.title
 local parts,frames={},{}
 local function part(name,size,color,offset)
  local p=Instance.new("Part")
  p.Name=name
  p.Size=size
  p.Color=color
  p.Material=Enum.Material.SmoothPlastic
  p.Anchored=true
  p.CanCollide=false
  p.CanTouch=false
  p.CanQuery=false
  p.CastShadow=false
  p.Parent=rig
  parts[p]=offset or CF()
  return p
 end
 part("Jacket",V(1.76,1.82,.94),shirt,CF(0,2.85,0))
 part("Bib",V(1.35,1.48,.1),accent,CF(0,2.68,-.5))
 part("Pocket",V(.8,.42,.09),navy,CF(0,2.45,-.58))
 part("Name pin",V(.39,.17,.1),orange,CF(.38,3.2,-.58))
 part("Head",V(1.16,1.16,1.12),skin,CF(0,4.31,0))
 part("Smile",V(.32,.058,.06),navy,CF(0,4.04,-.56))
 local legs,arms={},{}
 for _,side in {-1,1} do
  part("Eye",V(.105,.18,.06),navy,CF(side*.22,4.37,-.56))
  part("Strap",V(.2,.52,.11),accent,CF(side*.55,3.55,-.49))
  legs[side]=part("Boot",V(.78,2,.81),navy)
  arms[side]={part("Sleeve",V(.66,.66,1),shirt),part("Cuff",V(.53,.53,1),accent),part("Glove",V(.56,.56,.58),white)}
 end
 part("Hat",V(1.32,.42,1.25),shirt,CF(0,4.88,0))
 if r.role=="Cutter" then
  part("Bandana",V(1.34,.24,1.28),shirt,CF(0,4.66,0))
  part("Knot",V(.52,.38,.43),shirt,CF(.35,4.6,.72))
 elseif r.role=="Cooler" then
  part("Wool brim",V(1.39,.25,1.31),accent,CF(0,4.7,0))
  part("Pom",V(.46,.46,.46),white,CF(0,5.25,0)).Shape=Enum.PartType.Ball
 else
  part("Peak",V(1.36,.1,.76),accent,CF(0,4.72,-.83))
 end
 local tools={}
 local function tool(name,size,color,cf) local p=part(name,size,color) tools[p]=cf return p end
 if r.role=="Cutter" or r.role=="Filleter" then
  tool("Handle",V(.15,.16,.66),navy,CF(0,0,-.22))
  tool("Blade",V(.09,r.role=="Cutter" and .51 or .14,1),C("c7e6ea"),CF(0,-.1,-.97))
 elseif r.role=="Packer" then
  tool("Tape",V(.5,.53,.53),orange,CF(0,.27,-.32)).Shape=Enum.PartType.Cylinder
  tool("Roller",V(.56,.12,.83),navy,CF(0,0,-.55))
 else
  tool("Ice scoop",V(.68,.27,.87),accent,CF(0,0,-.57))
  tool("Ice",V(.55,.28,.62),white,CF(0,.17,-.65))
 end
 local route=W.WalkIn(r)
 local age=0
 local a={rig=rig,plot=plot,role=r,origin=origin}
 local function segment(p,x,y)
  p.Size=V(p.Size.X,p.Size.Y,(x-y).Magnitude)
  frames[p]=CFrame.lookAt((x+y)*.5,y)
 end
 function a.animate(dt)
  age+=dt
  local t=math.min(age*1.25,2.9999)
  local k=math.floor(t)+1
  local at=route[k]:Lerp(route[k+1],t%1)
  local walk=age<2.4
  local cf=origin*CF(at.X,W.Floor,-at.Y)*CFrame.Angles(0,-math.pi/2,0)
  local progress=a.start and (os.clock()-a.start)/a.pause or 2
  local busy=progress<1 and not walk
  local beat=busy and math.sin(progress*math.pi*3)^2 or 0
  local lean=busy and .31+beat*.1 or 0
  local body=cf*CF(0,.04*math.sin(age*3),-lean)
  for p,offset in parts do frames[p]=body*offset end
  for _,side in {-1,1} do
   frames[legs[side]]=cf*CF(side*.44,2,0)*CFrame.Angles(walk and side*.43*math.sin(age*12) or 0,0,0)*CF(0,-1,0)
   local upper,lower,hand=table.unpack(arms[side])
   local shoulder=body:PointToWorldSpace(V(side*1.08,3.51,0))
   local dest=body:PointToWorldSpace(V(side*1.09,2.1,-.65))
   if busy then
    local h=side==1 and (r.role=="Cutter" and 1.15*(1-beat) or .27*(1-beat)) or .04
    dest=a.target+body.RightVector*(side*.46+(side==1 and r.role=="Filleter" and beat*.4 or 0))+body.UpVector*(.54+h)-body.LookVector*(side==1 and .78 or .54)
   end
   local elbow=(shoulder+dest)*.5+body.RightVector*side*.17-body.UpVector*.46
   segment(upper,shoulder,elbow)
   segment(lower,elbow,dest)
   frames[hand]=body.Rotation+dest
   if side==1 then
    for p,o in tools do frames[p]=frames[hand]*CFrame.Angles(busy and -.25 or -1,0,0)*o end
   end
  end
  for p,frame in frames do p.CFrame=frame end
 end
 a.animate(0)
 rig.Parent=model
 actors[model]=a
end
B.OnStop=function(plot,id,f,pause)
 if not W.ById[id] then return end
 for _,a in actors do
  if a.plot==plot and a.role.id==id then
   local _,_,frame=B.Info(f)
   a.target=frame.Position
   a.start=os.clock()
   a.pause=pause
   a.rig:SetAttribute("Cycles",(a.rig:GetAttribute("Cycles") or 0)+1)
   break
  end
 end
end
local tickTime,scan=0,1
Run.Heartbeat:Connect(function(dt)
 scan+=dt
 if scan>=.5 then
  scan=0
  for m,a in actors do
   if not m:IsDescendantOf(plots) or not a.rig.Parent then a.rig:Destroy() actors[m]=nil end
  end
  for _,plot in plots:GetChildren() do
   local built=plot:FindFirstChild("Built")
   if built then
    for _,r in W.Roles do
     local m=built:FindFirstChild(r.id)
     if m and m:GetAttribute("StationWorker") and not actors[m] then make(plot,m,r) end
    end
   end
  end
 end
 tickTime+=dt
 if tickTime<1/24 then return end
 local camera=workspace.CurrentCamera
 for _,a in actors do
  if camera and (camera.CFrame.Position-a.origin.Position).Magnitude<155 then a.animate(tickTime) end
 end
 tickTime=0
end)

