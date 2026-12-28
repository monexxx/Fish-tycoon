-- Bow -Z. Aft deck top 1.5, suggested crate center (0,2.5,4).
local Art = {}
local V,F,R,C = Vector3.new,CFrame.new,CFrame.Angles,Color3.fromHex
local navy,white,red,teal = C("17354a"),C("fff5d8"),C("ef5741"),C("168e93")
local steel,gold,glass = C("607e8a"),C("ffad3b"),C("28688a")
local oak,honey,bark = C("bd7841"),C("e8a961"),C("80452e")
local wood,light = Enum.Material.Wood,Enum.Material.Neon
local up,side = R(0,0,math.pi/2),R(0,math.pi/2,0)

local function build(name)
 local m = Instance.new("Model")
 m.Name = name
 local function put(label,color,x,y,z,frame,mat,kind)
  local p = Instance.new(kind=="wedge" and "WedgePart" or "Part")
  if kind=="round" then p.Shape = Enum.PartType.Cylinder end
  p.Name,p.Size,p.CFrame = label,V(x,y,z),frame
  p.Material,p.Color = mat or Enum.Material.SmoothPlastic,color
  p.Anchored,p.CanCollide,p.CanTouch,p.CanQuery = true,false,false,false
  p.TopSurface,p.BottomSurface = Enum.SurfaceType.Smooth,Enum.SurfaceType.Smooth
  p.Parent = m
  return p
 end
 local function beam(label,color,a,b,w,h,mat)
  put(label,color,w,h,(b-a).Magnitude,CFrame.lookAt((a+b)/2,b),mat)
 end
 local function finish()
  m.WorldPivot = F()
  return m
 end
 return put,beam,finish
end

function Art.Boat()
 local p,beam,finish = build("CargoLaunch")
 local function layer(name,color,w,y,h,mat)
  p(name,color,w,h,12,F(0,y,2.5),mat)
  p("Stem",color,.6,h,5,F(0,y,-6),mat)
  for s=-1,1,2 do
   p("Bow",color,h,w/2-.3,5,F(s*(w/4+.15),y,-6)*R(0,0,s*math.pi/2),mat,"wedge")
  end
 end
 layer("Keel",red,7,-.46,.92)
 layer("Hull",teal,7.6,.48,.96)
 layer("Stripe",white,7.7,.99,.14)
 layer("RubRail",navy,8,1.18,.24)
 layer("Deck",oak,7.6,1.38,.16,wood)
 for i=-3,3 do
  p("Plank",i%2==0 and honey or C("d99754"),.97,.08,8,F(i,1.46,4.15),wood)
 end
 p("Cabin",white,5.2,3.6,4,F(0,3.26,-2))
 p("Sill",teal,5.35,.24,4.12,F(0,2.82,-2))
 p("Visor",navy,6,.18,4.96,F(0,5.08,-2.14))
 p("Roof",red,5.84,.32,4.8,F(0,5.33,-2.14))
 for i=-1,1 do
  local f = F(i*1.62,3.97,-4.04)
  p("Windshield",navy,1.54,1.78,.11,f)
  p("Glass",glass,1.35,1.57,.08,f*F(0,0,-.08))
  p("Sky",C("81dae4"),1.35,.21,.05,f*F(0,.66,-.13))
 end
 p("Door",oak,1.65,3,.12,F(0,3,.06),wood)
 p("DoorGlass",glass,1.24,1.24,.09,F(0,3.7,.16))
 p("Handle",gold,.18,.18,.18,F(.56,2.74,.19))
 for s=-1,1,2 do
  for _,z in ipairs({-3,-1}) do
   p("Frame",navy,.12,1.77,1.73,F(s*2.62,3.97,z))
   p("Glass",glass,.08,1.56,1.52,F(s*2.7,3.97,z))
  end
  p("RunningLight",s<0 and red or C("4ae597"),.35,.25,.48,F(s*2.62,5.61,-4),light)
  for _,z in ipairs({.65,4.3,8}) do
   p("Stanchion",white,.14,.94,.14,F(s*3.59,1.93,z))
  end
  p("Rail",white,.19,.18,7.54,F(s*3.59,2.4,4.32))
  beam("BowCap",white,V(s*.3,1.55,-8.32),V(s*3.66,1.55,-3.47),.23,.22)
  for _,z in ipairs({1.6,6.65}) do
   p("Fender",navy,.85,.48,.48,F(s*3.76,1.19,z)*up,nil,"round")
  end
  p("Bollard",navy,.42,.54,.42,F(s*2.8,1.77,7.65))
 end
 p("Transom",teal,7.5,.48,.25,F(0,1.7,8.29))
 p("Stack",navy,1.32,.81,.81,F(1.64,6.14,-.96)*up,nil,"round")
 p("Collar",red,.24,.88,.88,F(1.64,6.47,-.96)*up,nil,"round")
 p("Mast",white,.16,2,.16,F(0,6.49,-2.6))
 p("Radar",navy,2,.18,.27,F(0,6.86,-2.6))
 p("Beacon",gold,.35,.42,.35,F(0,7.54,-2.6),light)
 return finish()
end

function Art.Crate()
 local p,beam,finish = build("FishCrate")
 p("Floor",bark,3,.2,3,F(0,-.9,0),wood)
 for s=-1,1,2 do
  for i=0,2 do
   local y = -.51+i*.6
   local tint = i==1 and oak or honey
   p("Slat",tint,2.58,.56,.16,F(0,y,s*1.38),wood)
   p("Slat",tint,.16,.56,2.58,F(s*1.38,y,0),wood)
  end
  for t=-1,1,2 do
   p("Corner",bark,.25,1.8,.25,F(s*1.375,.1,t*1.375),wood)
   p("Rivet",steel,.11,.11,.08,F(s*1.375,.74,t*1.46))
  end
  beam("Brace",oak,V(s*1.46,-.68,-1.2),V(s*1.46,.83,1.2),.08,.24,wood)
 end
 p("Ice",C("cef3ef"),2.6,1.26,2.6,F(0,-.17,0))
 for i=-1,1 do
  local f = F(0,.66,i*.79)*R(0,i==0 and math.pi or 0,0)
  p("Catch",i==0 and red or teal,1.6,.46,.61,f*F(.21,0,0))
  p("Tail",navy,.44,.27,.68,f*F(-.8,0,0)*R(0,.26,0))
  p("Eye",navy,.15,.06,.15,f*F(.76,.24,.1))
 end
 return finish()
end

function Art.Crane()
 local p,beam,finish = build("DockCrane")
 p("Foot",navy,4,.5,4,F(0,.25,0))
 p("Turntable",steel,.65,3.6,3.6,F(0,.825,0)*up,nil,"round")
 p("Tower",gold,1.75,9.1,1.75,F(0,5.7,0))
 p("Pivot",navy,2.3,1.6,2.4,F(0,10,0))
 p("Counterweight",steel,2.5,2.35,2.7,F(2,9.87,0))
 p("Cap",gold,3.9,.35,2.82,F(1.35,11.16,0))
 for s=-1,1,2 do
  beam("Leg",gold,V(1.55,.47,s*1.45),V(.42,5,s*.51),.45,.45)
  for i=0,1 do
   beam("Jib",gold,V(0,9.4+i*1.42,s*.69),V(-9,13+i*1.42,s*.69),.34,.36)
  end
  for i=0,5 do
   local y = 9.4+i*.6
   beam("Truss",white,V(-1.5*i,y+(i%2)*1.42,s*.69),V(-1.5*(i+1),y+.6+(1-i%2)*1.42,s*.69),.23,.23)
  end
  p("Axle",steel,.26,1,1,F(0,10,s*1.22)*side,nil,"round")
 end
 local wheel = p("Sheave",navy,1.14,1.42,1.42,F(-9,13.71,0)*side,nil,"round")
 local anchor = Instance.new("Attachment")
 anchor.Name = "CableAnchor"
 anchor.Position = V(0,-.71,0)
 anchor.Parent = wheel
 return finish()
end

return Art
