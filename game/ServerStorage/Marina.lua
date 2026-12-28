local Marina = {}
local V, rgb, M = Vector3.new, Color3.fromRGB, Enum.Material
local up = CFrame.Angles(0,0,math.pi/2)
local wood, tar, brass = rgb(160,105,66), rgb(55,49,46), rgb(219,160,79)
local ivory, navy, line = rgb(255,239,197), rgb(32,58,71), rgb(213,176,121)
local red, teal = rgb(221,76,45), rgb(29,151,149)

-- DOCK IN STEPS (22 Dec, dock builder). Marina.Build(m, L, id) builds only the part of the home dock that `id` buys:
--   Kit_Pier       starter jetty (free): short plain jetty off the stairs landing + a pad spur on its left
--   Dock_MainPier  end piles of the wide main pier (the pier deck itself is the kit mesh, placed by TycoonBuilder)
--   Dock_LeftPier / Dock_RightPier   side piers: decks + plain piles
--   Dock_Lanterns  lamps on the lit piles + rope rails between piles (both piers)
--   Dock_Boat1 / 2 / 3   teal skiff (left), red skiff (left), blue cabin boat (right) + mooring lines
--   Dock_Cargo     fish crates + bait drums
--   nil            the old full marina (everything at once; kept for reference)
-- L is TycoonBuilder's dock L (plot s + 20). Each call makes one Model named "Marina" (DockCrew looks for it).
Marina.Ids = {"Kit_Pier","Dock_MainPier","Dock_LeftPier","Dock_RightPier","Dock_Lanterns","Dock_Boat1","Dock_Boat2","Dock_Boat3","Dock_Cargo"}
function Marina.Build(m,L,id)
    local all = id == nil
    local function want(k) return all or id == k end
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
    if id == "Kit_Pier" then
        -- starter jetty: 12 wide, plot s 70..106 (dock s 50..86), flush with the stairs landing; pad spur x -11..-6
        deck(-6,6,50,86)
        deck(-11,-6,58,66)
        for _,v in {{-6.6,51},{6.6,51},{-6.6,64},{6.6,64},{-6.6,75},{6.6,75},{-6.6,85.4},{6.6,85.4},{-11.6,58.6},{-11.6,65.4}} do
            round("Saltwood",L(v[1],-2,v[2]),8.4,1.08,tar,M.Wood)
            round("Binding",L(v[1],1.48,v[2]),.42,1.16,line,M.Fabric)
            round("Cap",L(v[1],2.2,v[2]),.19,1.23,navy,M.Metal)
        end
        root.Parent = m
        return root
    end
    if want("Dock_LeftPier") then
        deck(-43,-10.125,58,63)
        deck(-28,-22,63,98)
        deck(-43,-28,78,83)
        deck(-40,-22,98,103)
    end
    if want("Dock_RightPier") then
        deck(10.125,44,68,76)
        deck(26,32,76,95)
        deck(26,42,95,101)
    end

    -- A pile is built by the piece that owns it: the pier (post), Lanterns (lamp on lit piles). Ropes from other
    -- pieces (rails, mooring lines) tie to an invisible knot at the pile so every piece stands on its own.
    local LEFT, RIGHT = "Dock_LeftPier", "Dock_RightPier"
    local function knot(x,s)
        local k = part("Knot",L(x,-2,s)*up,V(8.4,1.08,1.08),tar)
        k.Transparency = 1
        return k
    end
    local function pile(x,s,lit,owner)
        if not (all or id == owner) then
            if lit and id == "Dock_Lanterns" then
                local lamp = round("Amber glass",L(x,2.83,s),1.08,.76,rgb(255,186,81),M.Neon)
                round("Hood",L(x,3.43,s),.18,1.12,navy,M.Metal)
                local light = Instance.new("PointLight")
                light.Color,light.Range,light.Brightness = lamp.Color,10,1.1
                light.Parent = lamp
            end
            return knot(x,s)
        end
        local p = round("Saltwood",L(x,-2,s),8.4,1.08,tar,M.Wood)
        round("Binding",L(x,1.48,s),.42,1.16,line,M.Fabric)
        round("Cap",L(x,2.2,s),.19,1.23,navy,M.Metal)
        if lit and all then
            local lamp = round("Amber glass",L(x,2.83,s),1.08,.76,rgb(255,186,81),M.Neon)
            round("Hood",L(x,3.43,s),.18,1.12,navy,M.Metal)
            local light = Instance.new("PointLight")
            light.Color,light.Range,light.Brightness = lamp.Color,10,1.1
            light.Parent = lamp
        end
        return p
    end
    local lanterns = want("Dock_Lanterns")
    local function rail(a,b)
        if lanterns then rope(a,b,V(3.5,0,0),V(3.5,0,0),1.25) end
    end
    -- piles only where this piece needs them (its own posts, lamps, or rope ends)
    local boats = want("Dock_Boat1") or want("Dock_Boat2") or want("Dock_Boat3")
    local leftNeeded = all or id == LEFT or lanterns or want("Dock_Boat1") or want("Dock_Boat2")
    local rightNeeded = all or id == RIGHT or lanterns or want("Dock_Boat3")
    local a,b,c,d,e,f,g,h,i,j,k,l,mid,n,o
    if leftNeeded then
        a,b = pile(-42.6,58.6,true,LEFT),pile(-27.7,58.6,false,LEFT)
        rail(a,b)
        rail(b,pile(-12,58.6,false,LEFT))
        c,d,e = pile(-22.5,63.4,false,LEFT),pile(-22.5,81,true,LEFT),pile(-22.5,102,false,LEFT)
        rail(c,d)
        rail(d,e)
        f,g = pile(-42.5,82.6,true,LEFT),pile(-39.5,98.5,false,LEFT)
        rail(pile(-39.5,102.5,true,LEFT),e)
    end
    if rightNeeded then
        h,i,j = pile(12,68.6,false,RIGHT),pile(27,68.6,true,RIGHT),pile(43.5,68.6,false,RIGHT)
        rail(h,i)
        rail(i,j)
        k,l = pile(26.4,76,false,RIGHT),pile(26.4,100.5,true,RIGHT)
        mid = pile(26.4,88,false,RIGHT)
        rail(k,mid)
        rail(mid,l)
        n,o = pile(43.5,75.5,true,RIGHT),pile(41.5,95.5,false,RIGHT)
        rail(l,pile(41.5,100.5,true,RIGHT))
    end
    if id == "Dock_MainPier" then
        -- end posts of the wide main pier (deck mesh from TycoonBuilder ends at dock s ~132)
        pile(-10.7,131,false,"Dock_MainPier")
        pile(10.7,131,false,"Dock_MainPier")
        -- walk on a plain box, not the deck meshes (plot s 50.4..151.4, x +-10.125, top y .15)
        for _,p in m:GetDescendants() do
            if p:IsA("MeshPart") and (p.Name == "WoodLight" or p.Name == "Wood") then p.CanCollide = false end
        end
        local floor = part("PierCollider",L(0,-.35,80.9),V(20.25,1,101),wood,M.WoodPlanks,true)
        floor.Transparency = 1
    end
    -- the knots of non-owning pieces must not hide anything: keep only the ones a rope uses
    if not all and id ~= LEFT and id ~= RIGHT then
        for _,p in root:GetChildren() do
            if p.Name == "Knot" and not p:FindFirstChildWhichIsA("Attachment") and not boats then p:Destroy() end
        end
    end

    local function skiff(x,s,yaw,color,p,q,cabin)
        local cf = L(x,-4,s)*CFrame.Angles(0,yaw,0)
        local PLANKED = {Keel=true, Foredeck=true, Transom=true, Hull=true, Bow=true} -- painted wood hulls (22 Dec)
        local function piece(name,u,y,z,w,height,length,tint,r)
            return part(name,cf*CFrame.new(u,y,z)*CFrame.Angles(0,r or 0,0),V(w,height,length),tint,if PLANKED[name] then M.WoodPlanks else nil)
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
    if want("Dock_Boat1") then skiff(-38.6,70.5,.09,teal,a,f,false) end
    if want("Dock_Boat2") then skiff(-36,90.5,math.pi-.06,red,f,g,false) end
    if want("Dock_Boat3") then skiff(39,85.5,-.1,rgb(51,123,185),n,o,true) end
    if boats and not all then
        for _,p in root:GetChildren() do
            if p.Name == "Knot" and not p:FindFirstChildWhichIsA("Attachment") then p:Destroy() end
        end
    end
    if not want("Dock_Cargo") then
        root.Parent = m
        return root
    end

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
