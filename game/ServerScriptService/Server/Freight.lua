-- River pilot route. Cargo moves between saved lists without a second payout.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Art=require(game.ServerStorage:WaitForChild("FreightArt"))
local Data=require(script.Parent.Data)
local Net=require(script.Parent.Net)
local Plots=require(script.Parent.Plots)
local Line=require(script.Parent.Customers)
local Fish=require(RS.FishLogic)
local Config=require(RS.GameConfig)
local Freight={}
local sessions={}
local CF,V=CFrame.new,Vector3.new
local function part(parent,name,cf,size,color,solid)
 local a=Instance.new("Part")
 a.Name=name a.Anchored=true a.Size=size a.CFrame=cf a.Color=Color3.fromHex(color)
 a.CanCollide=solid or false a.CanTouch=false a.CanQuery=a.CanCollide
 a.Material=Enum.Material.WoodPlanks a.Parent=parent
 return a
end
local function cue(part,key,pitch)
 local s=Instance.new("Sound")
 s.SoundId=Config.Sounds[key] s.RollOffMaxDistance=50 s.PlaybackSpeed=pitch s.Volume=.26
 s.Parent=part s:Play() game.Debris:AddItem(s,5)
end
local function notice(p,msg)
 Net.Toast(p,msg,"success")
end
local function tag(post)
 local b=Instance.new("BillboardGui")
 b.Size=UDim2.fromOffset(228,56) b.MaxDistance=58 b.StudsOffsetWorldSpace=V(0,4,0)
 b.Name="FreightBoard" b.AlwaysOnTop=true b.Parent=post
 local t=Instance.new("TextLabel")
 t.Size=UDim2.fromScale(1,1) t.Font=Enum.Font.FredokaOne t.TextSize=16 t.TextWrapped=true
 t.TextColor3=Color3.fromRGB(182,251,255) t.BackgroundColor3=Color3.fromRGB(10,48,68)
 t.BackgroundTransparency=.12 t.Parent=b
 Instance.new("UICorner",t)
 return t
end
local function offer(p,d,automatic)
 local rows={}
 local mult=Data.MoneyMult(p)
 for i,item in d.backpack do
  if not item.c and item.f:match("^River_") and (not automatic or Fish.Info(item.f).Tier<5) then
   local v=Fish.BaseValue(item.f,item.w)*mult
   table.insert(rows,{i=i,localPrice=math.floor(v),home=math.floor(v*Config.Freight.Rate*(d.riverCarrier and 1.1 or 1)*(1+Data.TrophyPerk(p,"Sale")))})
  end
 end
 table.sort(rows,function(a,b) return a.home>b.home end)
 local here,home=0,0
 for i=1,math.min(#rows,Config.Freight.Slots) do
  here+=rows[i].localPrice home+=rows[i].home
 end
 return rows,here,home
end
local function load(p,d,s,automatic)
 if s.running or #d.freight>0 then return end
 local rows,_,value=offer(p,d,automatic)
 if #rows==0 then if not automatic then notice(p,"Catch a River fish first.") end return end
 local used={}
 for i=1,math.min(#rows,Config.Freight.Slots) do
  local row=rows[i]
  local item=d.backpack[row.i]
  item.freightPrice=row.home
  table.insert(d.freight,item)
  used[row.i]=true
 end
 for i=#d.backpack,1,-1 do if used[i] then table.remove(d.backpack,i) end end
 Data.Changed(p)
 notice(p,"Cargo loaded • "..Fish.Money(value).." at home"..(#rows>#d.freight and " • Extra fish kept in bag" or ""))
end
local function action(p,s,mode)
 local d=Data.Get(p)
 local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
 if not d or sessions[p]~=s or s.running or #d.freight>0 or not root or (root.Position-s.post.Position).Magnitude>13
 or Plots.GetPlot(p)~=s.plot or s.river:GetAttribute("OwnerId")~=p.UserId or not Data.IsWaterUnlocked(p,"River")
 or not d.buttons.SellStand or os.clock()<s.lock then return end
 s.lock=os.clock()+1
 if mode=="hire" then
  if not d.freightDone then return end
  if d.riverCarrier then
   d.freightPaused=not d.freightPaused
   s.nextAuto=os.clock()+Config.Freight.Cycle
   Data.Changed(p)
   notice(p,d.freightPaused and "River pickup paused" or "Pickup on • Legendary and Mythic stay in your bag")
   return
  end
  if not Data.Spend(p,Config.Freight.Price) then notice(p,"Need "..Fish.Money(Config.Freight.Price).." for your skipper") return end
  d.riverCarrier=true s.nextAuto=os.clock()+Config.Freight.Cycle Data.Changed(p)
  notice(p,"Skipper hired • automatic River pickups • +10% home sales")
 elseif mode=="local" then
  local rows,_,_=offer(p,d)
  local take,total={},0
  for _,row in rows do take[row.i]=true total+=row.localPrice end
  if total<=0 then return end
  for i=#d.backpack,1,-1 do if take[i] then table.remove(d.backpack,i) end end
  Data.AddMoney(p,total,"Sold "..#rows.." fish")
 else
  load(p,d,s)
  s.pilot=#d.freight>0 and p.Character or nil
 end
end
local function setup(p,plot,river)
 local group=Instance.new("Folder")
 group.Name="RiverFreight_"..p.UserId group.Parent=workspace
 local o=river:GetAttribute("Origin")
 local h=plot:GetAttribute("Origin")
 local s={group=group,plot=plot,river=river,lock=0,nextAuto=os.clock()+12}
 local function pier(origin,x,z,len)
  for i=0,len-1 do
   local cf=origin*CF(x,-.3,-z-2*i)
   part(group,"Plank",cf,V(8,.58,1.98),i%2==0 and "b97641" or "995d37",true)
   if i%5==0 then
    for _,k in {-3.6,3.6} do part(group,"Pile",cf*CF(k,-3,0),V(.6,9,.6),"543731",true) end
   end
  end
 end
 pier(o,-26,34,17)
 pier(h,53,64,16)
 local lane=part(group,"Freight path",o*CF(-26,.035,-20),V(5,.06,26),"b49262")
 lane.Material=Enum.Material.Sand
 s.post=part(group,"RiverCargo",o*CF(-23,1.9,-59),V(1.3,4,1.3),"114959",true)
 s.board=tag(s.post)
 local function button(key,mode,offset)
  local a=Instance.new("Attachment") a.Position=V(0,offset,0) a.Parent=s.post
  local q=Instance.new("ProximityPrompt")
  q.Name=mode q.KeyboardKeyCode=key q.HoldDuration=.45 q.MaxActivationDistance=10 q.RequiresLineOfSight=false
  q.Exclusivity=Enum.ProximityPromptExclusivity.OnePerButton
  q.UIOffset=Vector2.new(0,-offset*42) q.Parent=a
  q.GamepadKeyCode=mode=="local" and Enum.KeyCode.ButtonY or Enum.KeyCode.ButtonX
  q.Triggered:Connect(function(player) if player==p then action(p,s,mode) end end)
  return q
 end
 s.ship=button(Enum.KeyCode.E,"ship",0)
 s.hire=button(Enum.KeyCode.R,"hire",1.8) s.hire.GamepadKeyCode=Enum.KeyCode.ButtonB
 s.sell=button(Enum.KeyCode.F,"local",-1.8)
 s.ship.ActionText="Sail home" s.hire.ActionText="Hire skipper" s.sell.ActionText="Sell all River fish"
 s.hire.ObjectText=Fish.Money(Config.Freight.Price).." • Auto freight"
 s.boat=Art.Boat() s.boat.Parent=group
 s.start=o*CF(-35,-3.25,-58) s.boat:PivotTo(s.start)
 s.base=h*CF(55,0,-89)*CFrame.Angles(0,math.pi,0)
 s.dock=h*CF(64,-4.25,-93)*CFrame.Angles(0,math.pi,0)
 s.crane=Art.Crane() s.crane:PivotTo(s.base) s.crane.Parent=group
 part(group,"Receiving pallet",h*CF(55,0,-80),V(3.6,.2,3.6),"e19d49")
 s.cable=part(group,"Cable",s.base*CF(-9,12,0),V(.11,2,.11),"273943")
 s.home=tag(part(group,"Dispatch",h*CF(50,1.8,-84),V(.8,4,.8),"176474"))
 sessions[p]=s
 return s
end
local function sail(p,s,d)
 s.running=true
 local rider=s.pilot s.pilot=nil
 local box=Art.Crate() box.Parent=s.group
 local function tween(seconds,render)
  local t=os.clock()
  repeat
   if sessions[p]~=s then return false end
   local a=math.min(1,(os.clock()-t)/seconds)
   render(a)
   if a>=1 then return true end
   task.wait(.075)
  until false
 end
 local function voyage(cf)
  s.boat:PivotTo(cf)
  box:PivotTo(cf*CF(0,2.52,4))
  if rider and rider==p.Character and rider.Parent then
   local root=rider:FindFirstChild("HumanoidRootPart")
   local hum=rider:FindFirstChildOfClass("Humanoid")
   if root and hum and hum.Health>0 and not hum.Sit then
    root.AssemblyLinearVelocity=Vector3.zero
    rider:PivotTo(cf*CF(0,4.7,1.2))
   else rider=nil end
  end
 end
 cue(s.post,"Splash",.85)
 if not tween(2.4,function(t) voyage(s.start*CF(0,0,-42*t*t)) end) then return end
 if not tween(3.6,function(t) voyage(s.dock*CF(0,0,62*(1-t)^2)) end) then return end
 if rider and rider==p.Character and rider.Parent then rider:PivotTo(s.base*CF(2,3.6,-4)*CFrame.Angles(0,math.pi/2,0)) end
 local from=box:GetPivot().Position
 local high=(s.base*CF(-9,10,0)).Position
 cue(s.cable,"Reel",.76)
 if not tween(1.8,function(t)
  local pos=from:Lerp(high,t)
  box:PivotTo(CF(pos)*s.base.Rotation)
  local len=math.max(.15,s.base.Position.Y+12-pos.Y)
  s.cable.Size=V(.11,len,.11)
  s.cable.CFrame=s.base*CF(-9,13-len/2,0)
 end) then return end
 -- Swing inboard and lower the crate to the transfer pallet. The line
 -- takes custody only after landing, even if the player leaves mid-trip.
 if not tween(1.7,function(t)
  local cf=s.base*CFrame.Angles(0,-math.pi*t*.5,0)
  s.crane:PivotTo(cf)
  s.cable.CFrame=cf*CF(-9,12,0)
  box:PivotTo(cf*CF(-9,10,0))
 end) then return end
 local swing=s.base*CFrame.Angles(0,-math.pi*.5,0)
 if not tween(1.1,function(t)
  local len=2+8.9*t
  s.cable.Size=V(.11,len,.11)
  s.cable.CFrame=swing*CF(-9,13-len/2,0)
  box:PivotTo(swing*CF(-9,12-len,0))
 end) then return end
 local value=0
 for _,item in d.freight do value+=item.freightPrice or 0 end
 while sessions[p]==s and not Line.Unload(p) do task.wait(1) end
 if sessions[p]~=s then return end
 box:Destroy()
 cue(s.cable,"Build",.9)
 notice(p,"Unloaded • "..Fish.Money(value).." on the line"..(d.riverCarrier and "" or " • Hire a skipper at River"))
 task.wait(2)
 if sessions[p]==s then s.crane:PivotTo(s.base) s.cable.Size=V(.11,2,.11) s.cable.CFrame=s.base*CF(-9,12,0) s.boat:PivotTo(s.start) s.running=false s.nextAuto=os.clock()+Config.Freight.Cycle end
end
local function remove(p)
 local s=sessions[p]
 sessions[p]=nil
 if s then s.group:Destroy() end
end
local function step(p)
 local d=Data.Get(p)
 local plot,river=Plots.GetPlot(p),Plots.GetRiverPlot(p)
 if not d or not plot or not river or not d.buttons.SellStand or not Data.IsWaterUnlocked(p,"River") then remove(p) return end
 local s=sessions[p]
 if s and s.plot~=plot then remove(p) s=nil end
 s=s or setup(p,plot,river)
 local rows,here,home=offer(p,d)
 local busy=s.running or #d.freight>0
 s.hire.Enabled=not busy and d.freightDone
 if d.riverCarrier then
  s.hire.ActionText=d.freightPaused and "Resume pickup" or "Pause pickup"
  s.hire.ObjectText="Skipper • Keeps Legendary+"
 end
 s.ship.Enabled=not busy
 s.sell.Enabled=not busy and #rows>0
 local total=0 for _,v in rows do total+=v.localPrice end
 s.sell.ObjectText=Fish.Money(total)
 s.ship.ObjectText=#rows>0 and Fish.Money(home).." • "..math.min(#rows,Config.Freight.Slots).." fish" or "Catch a River fish"
 s.home.Text=busy and "RIVER FREIGHT\nReceiving cargo" or "RIVER FREIGHT\n"..(d.riverCarrier and (d.freightPaused and "Pickup paused" or "Skipper on duty") or "Load at the River")
 s.board.Text=busy and "RIVER FREIGHT\nShipment underway" or (#rows==0 and "RIVER FREIGHT\nCatch a fish • 2.5× at home" or "Best "..math.min(#rows,Config.Freight.Slots).." • "..Fish.Money(here).." here\n"..Fish.Money(home).." at home")
 if d.riverCarrier and not d.freightPaused and not busy and os.clock()>=s.nextAuto and #rows>0 then
  local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
  if root and (root.Position-s.post.Position).Magnitude<145 then load(p,d,s,true) s.nextAuto=os.clock()+Config.Freight.Cycle end
 end
 if #d.freight>0 and not s.running then
  task.spawn(function()
   local ok,err=pcall(sail,p,s,d)
   if not ok then warn("[Freight]",err) if sessions[p]==s then remove(p) end end
  end)
 end
end
function Freight.Start()
 Players.PlayerRemoving:Connect(remove)
 task.spawn(function()
  while task.wait(.5) do
   for _,p in Players:GetPlayers() do
    local ok,err=pcall(step,p)
    if not ok then warn("[Freight]",err) end
   end
  end
 end)
end
return Freight