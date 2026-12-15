local FishLine = {}
local steel, glow, wood = Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Wood
local ink, rubber, teal, mint = "102F39","254450","078889","3EDBC0"
local cream, gold, alloy, ice = "FFF2CB","FFAE34","AAC9CC","78EFFF"
local kraft, tape, brown = "D48B49","FFCF84","85472F"
local floor, top = 3.795, 6.4
local function yaw(a) return CFrame.Angles(0,math.rad(a),0) end
local function tilt(a) return CFrame.Angles(0,0,math.rad(a)) end

function FishLine.Build(m,L,id)
    -- x is offset from the line. Local +Z points toward dispatch.
    local function part(name,x,y,s,w,h,d,color,mat,rot,solid)
        local p = Instance.new("Part")
        p.Name = name
        p.Anchored = true
        p.CanCollide = solid == true
        p.CanTouch = false
        p.CanQuery = p.CanCollide
        p.Size = Vector3.new(w,h,d)
        p.CFrame = L(49+x,y,s)*(rot or CFrame.identity)
        p.Material = mat or Enum.Material.SmoothPlastic
        p.Color = Color3.fromHex(color)
        p.Parent = m
        return p
    end
    local function drum(name,x,y,s,w,d,c,rot,mat)
        local p = part(name,x,y,s,w,d,d,c,mat or steel,rot)
        p.Shape = Enum.PartType.Cylinder
        return p
    end
    local function lettering(p,face,str,color,name)
        local gui = Instance.new("SurfaceGui")
        gui.Face = Enum.NormalId[face]
        gui.CanvasSize = Vector2.new(180*((face=="Left" or face=="Right") and p.Size.Z or p.Size.X)/p.Size.Y,180)
        gui.LightInfluence = 0
        gui.Parent = p
        local t = Instance.new("TextLabel")
        t.Name = name or "Caption"
        t.BackgroundTransparency = 1
        t.Position = UDim2.fromScale(.04,.06)
        t.Size = UDim2.fromScale(.92,.88)
        t.Text = str
        t.TextColor3 = Color3.fromHex(color)
        t.Font = Enum.Font.GothamBlack
        t.TextScaled = true
        t.Parent = gui
    end
    local function prompt(p,name,action,obj)
        local q = Instance.new("ProximityPrompt")
        q.Name,q.ActionText,q.ObjectText = name,action,obj
        q.RequiresLineOfSight = false
        q.MaxActivationDistance = 10
        if name=="AutoPrompt" then
            q.KeyboardKeyCode = Enum.KeyCode.F
            q.GamepadKeyCode = Enum.KeyCode.ButtonY
            q.UIOffset = Vector2.new(0,-65)
        end
        q.Parent = p
    end
    local function carton(x,y,s,w)
        part("Carton",x,y+w*.36,s,w,w*.72,w*.85,kraft)
        part("Sealing tape",x,y+w*.365,s,w*.21,w*.73,w*.86,tape)
        local tag = part("Waybill",x+w*.25,y+w*.41,s+w*.435,w*.35,w*.32,.04,cream)
        lettering(tag,"Front","↑↑",ink)
    end
    local function arch(s,c,edge,title)
        for _,k in {-1,1} do
            local x = k*3.93
            part("Tower",x,7.15,s,1,6.71,2.4,c,steel,nil,true)
            part("Boot",x,4.35,s,1.3,1.11,2.7,ink,steel)
            part("Band",x,5,s,1.1,.22,2.55,edge)
            part("Inlay",x,8.48,s+1.22,.32,3.3,.09,edge,glow)
            part("Corner",k*3.15,10.05,s,1.64,.42,2,c,steel,tilt(k*43))
        end
        part("Header",0,10.98,s,9.12,1.42,2.64,c,steel)
        part("Lintel",0,10.22,s,6.8,.12,2,edge,glow)
        for _,k in {-1,1} do
            local plate = part("Station",0,10.98,s+k*1.35,6.3,1.12,.1,ink)
            lettering(plate,k==1 and "Front" or "Back",title,edge)
        end
    end

    if id=="SellStand" then
        part("Chassis",0,5.84,-6,6.66,.72,63,ink,steel,nil,true)
        part("Belt",0,6.22,-6,5.94,.36,58,rubber,nil,nil,true)
        for s=-37,25 do
            if s < -35 or s > 23 then
                drum("End roller",0,6,s,5.94,.8,alloy)
            elseif s%2==0 then
                part("Tread",0,top,s,5.86,.025,.085,ink)
            end
        end
        for _,k in {-1,1} do
            local x = k*3.24
            part("Stringer",x,6,-6,.62,1.04,63.4,teal,steel)
            part("Guide",x,6.58,-6,.48,.16,63.4,mint)
            for s=-36,24,10 do
                part("Strut",k*2.85,4.75,s,.65,1.91,.86,teal,steel)
                part("Foot",k*2.85,floor+.14,s,1.18,.28,1.54,ink,steel)
                part("Bearing",k*3.58,6,s,.15,.78,1.26,ink)
                drum("Axle",k*3.72,6,s,.2,.55,alloy)
                drum("Lock",k*3.84,6,s,.08,.28,gold)
                if k==1 then part("Tie",0,4.46,s,5.6,.24,.42,ink,steel) end
            end
            for s=-32,17,12 do
                for j=0,1 do
                    part("Chevron",k*.97,top+.018,s+j*1.14,2.29,.032,.4,j==0 and gold or cream,nil,yaw(k*32))
                end
            end
        end
        for _,name in {"Intake","Outlet"} do
            local p = part(name,0,top,name=="Intake" and 25 or -37,5.8,.05,1,ink)
            p.Transparency = 1
            if name=="Intake" then prompt(p,"SellPrompt","Load Fish","Fish Conveyor") end
        end
        -- Dockside balance and queue display
        part("Scale pan",0,6.39,21,5.76,.08,4,alloy,steel)
        for _,k in {-1,1} do
            part("Scale rim",k*2.7,6.44,21,.19,.04,3.95,gold)
        end
        part("Scale post",-4.46,5.94,21,1,4.29,1.1,teal,steel)
        drum("Scale bezel",-4.46,7.51,21,.6,2.53,gold,yaw(90))
        drum("Dial",-4.46,7.51,21.33,.1,2.2,cream,yaw(90))
        for a=-120,120,30 do
            part("Tick",-4.46-.9*math.sin(math.rad(a)),7.51+.9*math.cos(math.rad(a)),21.4,.065,.22,.05,ink,nil,tilt(a))
        end
        part("Needle",-4.26,7.81,21.46,.11,.93,.06,"EE573D",nil,tilt(-34))
        drum("Pivot",-4.46,7.51,21.51,.1,.25,ink,yaw(90))
        part("Display mast",4.08,6.4,22,.58,5.21,.68,teal,steel)
        local panel = part("Queue display",3.9,8.93,22,4,1.66,.45,ink)
        lettering(panel,"Front","QUEUE  0",mint,"QueueText")
        part("Visor",3.9,9.83,22,4.16,.19,.8,gold)
        -- Pallet and open receiving crate
        for x=-4,4,4 do part("Skid",x,4,-41.65,.78,.41,8,brown,wood) end
        for j=0,7 do part("Pallet",0,4.31,-38.15-j,10.7,.25,.89,tape,wood) end
        part("Bin",0,4.68,-40.3,6.8,.46,5,ink)
        for _,k in {-1,1} do
            part("Bin wall",k*3.29,5.83,-40.3,.28,2.45,5,teal,steel)
            part("Lip",k*3.29,7.1,-40.3,.42,.18,5.1,gold)
            for j=0,1 do carton(k*4.44,4.45,-39-j*2.2,1.8) end
        end
        part("Sill",0,5.38,-37.94,6.5,1.43,.28,teal)
        local back = part("Dispatch",0,6.42,-42.7,6.84,3.94,.36,teal,steel)
        lettering(back,"Front","SHIP OUT",cream)
        for x=-4,4,2 do carton(x,4.45,-44.26,1.92) end
    elseif id=="BeltMotor" then
        part("Motor mount",4.56,4.52,14,2.52,1.45,5.6,ink,steel,nil,true)
        drum("Drive",4.62,6.17,14,4.46,2.15,teal,yaw(90))
        for j=-3,3 do
            drum("Cooling fin",4.62,6.17,14+j*.49,.16,2.43,mint,yaw(90))
        end
        for _,k in {-1,1} do
            drum("End cap",4.62,6.17,14+k*2.08,.54,2.42,gold,yaw(90))
            drum("Vent",4.62,6.17,14+k*2.38,.1,1.88,ink,yaw(90))
            for j=-2,2 do
                part("Grille",4.62,6.17+j*.29,14+k*2.46,1.62-math.abs(j)*.16,.11,.08,alloy)
            end
        end
        part("Starter",4.62,7.44,14,1.32,.56,1.83,ink)
        part("Run light",4.62,7.79,14,1,.15,1.4,mint,glow)
    elseif id=="BeltIce" then
        arch(0,"2874A3",ice,"❄  ICE  ❄")
        for j=-3,3 do
            local h = .32+math.abs(j%3)*.21
            part("Frost",j*.85,10.15-h/2,1.12,.42,h,.36,ice,Enum.Material.Ice)
        end
        for _,k in {-1,1} do
            for j=0,2 do
                drum("Coolant",k*4.64,8.48,j*.69-.69,2.94,.52,ice,tilt(90),Enum.Material.Glass)
            end
            for _,y in {7,10} do part("Manifold",k*4.64,y,0,.79,.34,2.44,cream,steel) end
        end
    elseif id=="Kit_Counter" then
        arch(-20,kraft,cream,"↑  PACK  ↑")
        for _,k in {-1,1} do
            part("Folded flap",k*4.71,12.12,-20,2.13,.18,2.58,tape,nil,tilt(k*38))
            part("Fold",k*3.94,8.58,-18.7,.58,2.26,.08,brown)
            local tag = part("Handling",k*3.94,8.58,-18.63,.8,.93,.08,cream)
            lettering(tag,"Front","↑↑",ink)
        end
        part("Tape",0,11.74,-20,1.07,.12,2.7,tape)
        carton(0,11.81,-20,2.25)
    elseif id=="BeltAuto" then
        part("Feeder",0,4.85,27.88,6.9,2.11,4.15,teal,steel,nil,true)
        for j=0,3 do drum("Feed roller",0,6,26+j,5.9,.8,alloy) end
        for _,k in {-1,1} do
            part("Hopper",k*3.52,6.9,27.9,.42,2.96,4,teal,steel,tilt(-k*22))
            part("Safety edge",k*4.07,8.31,27.9,.48,.25,4,gold)
        end
        local switch = part("Loader control",-4.67,6.06,28.5,1.96,4.53,2,ink,steel,nil,true)
        lettering(switch,"Front","AUTO",cream)
        drum("Button",-4.67,7.36,29.57,.18,.88,gold,yaw(90))
        part("Beacon",-4.67,8.53,28.5,1.26,.45,1.25,mint,glow)
        prompt(switch,"AutoPrompt","Toggle Auto","Fish Loader")
    end
end

return FishLine
