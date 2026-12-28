local z=workspace.Zones.River
local m=Instance.new("Model") m.Name="FarBankPreview" m.Parent=z
local rng=Random.new(121)
local function p(n,cf,size,color,mat)
 local a=Instance.new("Part") a.Name=n a.Size=size a.CFrame=cf a.Anchored=true a.Color=Color3.fromHex(color) a.Material=mat or Enum.Material.SmoothPlastic a.Parent=m
end
for i=0,47 do
 local theta=i*math.pi/24
 local d=387+19*math.sin(5*theta)+9*math.sin(3*theta)
 local c=CFrame.new(3000,0,0)*CFrame.Angles(0,theta,0)*CFrame.new(0,0,-d)
 local h=rng:NextNumber(11,26)
 p("Bank",c*CFrame.new(0,-2,0),Vector3.new(72,10,90),"b29a6c",Enum.Material.Sand)
 p("Hill",c*CFrame.new(0,h/2-1,-10),Vector3.new(70,h,87),"548950",Enum.Material.Grass)
 p("Ridge",c*CFrame.new(0,h*.72,-37),Vector3.new(74,h*1.65,46),"526e73",Enum.Material.Slate)
 for j=-1,1 do
  local t=c*CFrame.new(j*19,h-1,rng:NextNumber(-10,22))
  local y=rng:NextNumber(.65,1.4)
  p("Trunk",t*CFrame.new(0,6*y,0),Vector3.new(2.7,12*y,2.7),"754d39")
  for k=1,3 do
   local w=(20-4*k)*y
   p("Fir",t*CFrame.new(0,(6*k+3)*y,0)*CFrame.Angles(0,.35*k,0),Vector3.new(w,8*y,w),({"185853","20765f","41965e"})[k])
  end
  p("Rock",c*CFrame.new(j*20,2,39)*CFrame.Angles(.3,j,.23),Vector3.new(14,rng:NextNumber(6,14),11),"738788",Enum.Material.Slate)
 end
end
return #m:GetChildren()
