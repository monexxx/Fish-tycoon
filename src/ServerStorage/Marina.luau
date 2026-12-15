local Marina = {}
local V, rgb, M = Vector3.new, Color3.fromRGB, Enum.Material
local up = CFrame.Angles(0,0,math.pi/2)
local wood, tar, brass = rgb(160,105,66), rgb(55,49,46), rgb(219,160,79)
local ivory, navy, line = rgb(255,239,197), rgb(32,58,71), rgb(213,176,121)
local red, teal = rgb(221,76,45), rgb(29,151,149)

function Marina.Build(m,L)
    local root = Instance.new("Model")
    root.Name = "Marina"
    local function part(name,cf,size,color,material,solid)
        local p = Instance.new("Part")
        p.Name, p.Anchored, p.Size, p.CFrame = name,true,size,cf
        p.Color,p.Material = color,material or M.SmoothPlastic
        p.CanCollide,p.CanTouch,p.CanQuery = solid==true,false,solid==true
        p.TopSurface,p.BottomSurface = Enum.SurfaceType.Smooth,Enum.SurfaceType.Smooth
        p.Parent = root
        return p
    end
    local function round(name,cf,h,d,color,mat)
        local p = part(name,cf*up,V(h,d,d),color,mat)
        p.Shape = Enum.PartType.Cylinder
        return p
    end
    local function rope(a,b,offsetA,offsetB,sag)
        local function knot(p,v,sign)
            local t = Instance.new("Attachment")
            t.CFrame = CFrame.new(v)*CFrame.Angles(0,0,sign*math.pi/2)
            t.Parent = p
            return t
        end
        local r = Instance.new("Beam")
        r.Name = "Hawser"
        r.Attachment0,r.Attachment1 = knot(a,offsetA,-1),knot(b,offsetB,1)
        r.Width0,r.Width1,r.FaceCamera = .13,.13,true
        r.CurveSize0,r.CurveSize1,r.Segments = sag,sag,10
        r.Color,r.Transparency = ColorSequence.new(line),NumberSequence.new(0)
        r.Parent = a
    end

    local function deck(x1,x2,s1,s2)
        local x,s,w,d = (x1+x2)/2,(s1+s2)/2,x2-x1,s2-s1
        local rot = w>d and CFrame.Angles(0,math.pi/2,0) or CFrame.identity
        local span,breadth = math.max(w,d),math.min(w,d)
        local cf = L(x,0,s)*rot
        part("Boardwalk",cf*CFrame.new(0,-.32,0),V(breadth,.64,span),wood,M.WoodPlanks,true)
        for _,side in {-1,1} do
            part("Stringer",cf*CFrame.new(side*(breadth/2-.23),-.78,0),V(.46,.52,span),tar,M.Wood)
        end
    end
    deck(-43,-10.125,58,63)
    deck(-28,-22,63,98)
    deck(-43,-28,78,83)
    deck(-40,-22,98,103)
    deck(10.125,44,68,76)
    deck(26,32,76,95)
    deck(26,42,95,101)

    local function pile(x,s,lit)
        local p = round("Saltwood",L(x,-2,s),8.4,1.08,tar,M.Wood)
        round("Binding",L(x,1.48,s),.42,1.16,line,M.Fabric)
        round("Cap",L(x,2.2,s),.19,1.23,navy,M.Metal)
        if lit then
            local lamp = round("Amber glass",L(x,2.83,s),1.08,.76,rgb(255,186,81),M.Neon)
            round("Hood",L(x,3.43,s),.18,1.12,navy,M.Metal)
            local light = Instance.new("PointLight")
            light.Color,light.Range,light.Brightness = lamp.Color,10,1.1
            light.Parent = lamp
        end
        return p
    end
    local function rail(a,b)
        rope(a,b,V(3.5,0,0),V(3.5,0,0),1.25)
    end
    local a,b = pile(-42.6,58.6,true),pile(-27.7,58.6)
    rail(a,b)
    rail(b,pile(-12,58.6))
    local c,d,e = pile(-22.5,63.4),pile(-22.5,81,true),pile(-22.5,102)
    rail(c,d)
    rail(d,e)
    local f,g = pile(-42.5,82.6,true),pile(-39.5,98.5)
    rail(pile(-39.5,102.5,true),e)
    local h,i,j = pile(12,68.6),pile(27,68.6,true),pile(43.5,68.6)
    rail(h,i)
    rail(i,j)
    local k,l = pile(26.4,76),pile(26.4,100.5,true)
    local mid = pile(26.4,88)
    rail(k,mid)
    rail(mid,l)
    local n,o = pile(43.5,75.5,true),pile(41.5,95.5)
    rail(l,pile(41.5,100.5,true))

    local function skiff(x,s,yaw,color,p,q,cabin)
        local cf = L(x,-4,s)*CFrame.Angles(0,yaw,0)
        local function piece(name,u,y,z,w,height,length,tint,r)
            return part(name,cf*CFrame.new(u,y,z)*CFrame.Angles(0,r or 0,0),V(w,height,length),tint)
        end
        local hull = piece("Keel",0,.06,.65,4.6,1.05,10.5,navy)
        piece("Cockpit",0,.6,.65,4.4,.16,10.4,wood)
        piece("Foredeck",0,.83,-5,2.8,1.16,2.8,color)
        piece("Transom",0,1,5.75,4.8,1.1,.35,color)
        for _,side in {-1,1} do
            piece("Hull",side*2.28,.92,1.1,.42,1.25,9.6,color)
            piece("Gunwale",side*2.28,1.58,1.1,.49,.15,9.6,ivory)
            piece("Bow",side*1.76,.94,-5.01,.57,1.24,3.04,color,side*.36)
            piece("Bow rim",side*1.76,1.58,-5.01,.59,.15,3.04,ivory,side*.36)
        end
        piece("Thwart",0,1.22,3,4.3,.24,1.1,brass)
        piece("Outboard",0,1.1,6.1,1.45,1.84,1.1,navy)
        if cabin then
            piece("Wheelhouse",0,1.57,-1,3.7,1.8,4,ivory)
            piece("Windows",0,2.98,-1,3.5,1.08,3.8,navy)
            piece("Roof",0,3.6,-1,4.25,.25,4.5,color)
            piece("Aerial",.9,5,-1,.1,3,.1,navy)
            piece("Burgee",1.58,6,-1,1.35,.72,.09,red)
        else
            piece("Thwart",0,1.22,-1.7,4.3,.24,1.1,brass)
        end
        local sign = math.cos(yaw)>0 and 1 or -1
        rope(p,hull,V(3.4,0,0),V(0,1.38,4.9*sign-.65),.9)
        rope(q,hull,V(3.4,0,0),V(0,1.38,-4.9*sign-.65),.9)
    end
    skiff(-38.6,70.5,.09,teal,a,f,false)
    skiff(-36,90.5,math.pi-.06,red,f,g,false)
    skiff(39,85.5,-.1,rgb(51,123,185),n,o,true)

    local function crate(x,s,y,r)
        local cf = L(x,y+1,s)*CFrame.Angles(0,r,0)
        part("Fish crate",cf,V(2.4,2,2),brass,M.WoodPlanks)
        for _,u in {-.8,.8} do
            part("Strap",cf*CFrame.new(u,0,0),V(.16,2.05,2.05),navy,M.Metal)
        end
    end
    crate(39,70,0,.08)
    crate(36.2,70,0,-.12)
    crate(39,70,2.03,-.15)
    crate(-35,101.4,0,.16)
    for _,v in {{-31,59.3},{-33,59.4},{34,99.6}} do
        round("Bait drum",L(v[1],1.2,v[2]),2.4,1.72,teal)
        round("Hoop",L(v[1],1.86,v[2]),.18,1.78,ivory)
        round("Lid",L(v[1],2.42,v[2]),.14,1.8,navy)
    end
    root.Parent = m
    return root
end

return Marina

