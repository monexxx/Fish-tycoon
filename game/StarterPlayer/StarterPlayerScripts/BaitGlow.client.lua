--!strict
-- BaitGlow: while a player has bait from Grandpa's stall, their rod glows in the bait's colour
-- (sparkles + light at the tip; your own rod also gets a soft outline) and you see a timer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local me = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "BaitTimer"
gui.ResetOnSpawn = false
gui.Parent = me:WaitForChild("PlayerGui")
local label = Instance.new("TextLabel")
label.Name = "Bait"
label.LayoutOrder = 3
label.Size = UDim2.fromOffset(240, 34)
label.TextXAlignment = Enum.TextXAlignment.Left
do
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.Parent = label
end
label.BackgroundColor3 = Color3.fromRGB(25, 35, 55)
label.BackgroundTransparency = 0.25
label.TextColor3 = Color3.new(1, 1, 1)
label.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
label.TextSize = 18
label.Visible = false
label.Parent = gui
Instance.new("UICorner", label).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", label)
stroke.Thickness = 2
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
-- 18 Dec: lives in the boost timer stack (bottom-left) that GameUI makes
task.spawn(function()
	local stack = me.PlayerGui:WaitForChild("GameUI"):WaitForChild("BoostStack", 30)
	if stack then
		label.Parent = stack
	end
end)

local function activeBait(player: Player): GameConfig.BaitDef?
	local id = player:GetAttribute("BaitId")
	local ends = player:GetAttribute("BaitEnds")
	if type(id) ~= "string" or type(ends) ~= "number" or ends <= workspace:GetServerTimeNow() then
		return nil
	end
	return GameConfig.BaitById[id]
end

local function rodTool(player: Player): Tool?
	local char = player.Character
	if not char then
		return nil
	end
	for _, t in char:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("RodId") then
			return t
		end
	end
	return nil
end

local function setGlow(tool: Tool, bait: GameConfig.BaitDef?, mine: boolean)
	local tip = tool:FindFirstChild("TipAttachment", true)
	local existing = tool:FindFirstChild("BaitGlow")
	if not bait or not tip or not tip:IsA("Attachment") then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing and existing:GetAttribute("BaitId") == bait.Id then
		return
	end
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BaitGlow"
	folder:SetAttribute("BaitId", bait.Id)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "BaitSparkle"
	pe.Color = ColorSequence.new(bait.Color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.5, 0.9)
	pe.Rate = 18
	pe.Speed = NumberRange.new(0.5, 1.5)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Parent = tip
	local light = Instance.new("PointLight")
	light.Name = "BaitLight"
	light.Color = bait.Color
	light.Brightness = 2
	light.Range = 8
	light.Parent = tip
	-- remove the tip effects together with the folder
	folder.Destroying:Connect(function()
		pe:Destroy()
		light:Destroy()
	end)
	if mine then
		local hl = Instance.new("Highlight")
		hl.FillColor = bait.Color
		hl.FillTransparency = 0.6
		hl.OutlineColor = bait.Color
		hl.OutlineTransparency = 0.2
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = tool
		hl.Parent = folder
	end
	folder.Parent = tool
end

while true do
	for _, player in Players:GetPlayers() do
		local tool = rodTool(player)
		if tool then
			setGlow(tool, activeBait(player), player == me)
		end
	end
	local bait = activeBait(me)
	if bait then
		local left = math.max(0, math.floor((me:GetAttribute("BaitEnds") :: number) - workspace:GetServerTimeNow()))
		label.Text = string.format("%s %s  %d:%02d", bait.Emoji, bait.Name, left // 60, left % 60)
		stroke.Color = bait.Color
		label.Visible = true
	else
		label.Visible = false
	end
	task.wait(0.25)
end
