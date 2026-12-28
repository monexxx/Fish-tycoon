--!strict
-- NoticeBoardClient (22 Dec): writes YOUR tasks and goals on the five notes of the Notice Board
-- (Deco_NoticeBoard, built by TycoonBuilder on your home plot): Grandpa's task, the next pad (same as the
-- guide arrow / goal line), fish caught, kinds found and the rebirth goal. Updates on every sync.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local ClientState = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("ClientState"))
local TrophyConfig = require(ReplicatedStorage:WaitForChild("TrophyConfig")) -- note 3: the next closest Angler Trophy

local player = Players.LocalPlayer
local INK = Color3.fromRGB(70, 45, 25)

local function myBoard(): Model?
	local plots = workspace:FindFirstChild("Plots")
	if not plots then return nil end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("OwnerId") == player.UserId then
			local built = plot:FindFirstChild("Built")
			local board = built and built:FindFirstChild("Deco_NoticeBoard")
			return if board and board:IsA("Model") then board else nil
		end
	end
	return nil
end

local function newLabel(g: SurfaceGui, name: string, y: number, h: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -14, h, 0)
	t.Position = UDim2.new(0, 7, y, 0)
	t.TextScaled = true
	t.RichText = true
	t.TextWrapped = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = INK
	t.TextYAlignment = Enum.TextYAlignment.Top
	t.Parent = g
	return t
end

-- each note: a short title line and a body under it
local function labels(note: BasePart): (TextLabel, TextLabel)
	local gui = note:FindFirstChild("NoteGui") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "NoteGui"
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 60
		g.LightInfluence = 0.3
		g.MaxDistance = 80
		newLabel(g, "Title", 0.09, 0.14)
		newLabel(g, "Body", 0.27, 0.68)
		g.Parent = note
		gui = g
	end
	local g = gui :: SurfaceGui
	return g:FindFirstChild("Title") :: TextLabel, g:FindFirstChild("Body") :: TextLabel
end

local function count(t: any): number
	local n = 0
	for _ in (t or {}) do n += 1 end
	return n
end

local MILESTONES = { 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000 }
local function nextMilestone(have: number): number
	for _, m in MILESTONES do
		if have < m then return m end
	end
	return (math.floor(have / 100000) + 1) * 100000
end

local TITLES = { "GRANDPA", "NEXT", if TrophyConfig.Enabled then "TROPHY" else "CATCH", "INDEX", "REBIRTH" }
local function texts(d: any): { string }
	local out = {}
	-- 1: Grandpa's task (same as the task card)
	local i = tonumber(d.gtask) or 1
	local task = GameConfig.GrandpaTasks[i]
	if task then
		local have, need = GameConfig.GrandpaProgress(task, d)
		out[1] = string.format("%s\n%d/%d\n<font color=\"#2E8B3C\">+%s</font>", task.Text, have, need, FishLogic.Money(task.Reward))
	else
		out[1] = "All jobs done!"
	end
	-- 2: the next pad (same as the guide arrow and goal line)
	local nb = d.nextButton and GameConfig.ButtonById[d.nextButton]
	local up = false
	if d.v2 then nb, up = GameConfig.GuideNext(d) end -- V2: the one shared pick (arrow, top hint, task card)
	if nb then
		local ready = (tonumber(d.money) or 0) >= nb.Cost
		out[2] = string.format("%s%s\n<font color=\"%s\">%s</font>", nb.Name ~= "" and nb.Name or nb.Id, if up then "\n(Upgrades)" else "", if ready then "#2E8B3C" else "#B03A2E", FishLogic.Money(nb.Cost))
	else
		out[2] = "All built!"
	end
	-- 3: the Angler Trophy you are closest to (22 Dec; was fish caught + next milestone)
	local nt = if TrophyConfig.Enabled then TrophyConfig.NextClosest(d) else nil
	if nt then
		local tier = TrophyConfig.Tiers[nt.Tier]
		out[3] = string.format("<font color=\"#%s\">%s</font>\n%s\n%s\n<font color=\"#2E8B3C\">%s</font>", tier.Dark:ToHex(), nt.Name, nt.Text,
			TrophyConfig.ProgressText(d, nt), TrophyConfig.PerkText(nt))
	else
		local caught = tonumber(d.caught) or 0
		out[3] = string.format((if TrophyConfig.Enabled then "All trophies!\n" else "") .. "%d fish\nGoal %d", caught, nextMilestone(caught))
	end
	-- 4: kinds found (the Index)
	local kinds = count(d.index)
	out[4] = string.format("%d kinds\nfound\nGoal %d", kinds, kinds + 1)
	-- 5: rebirth goal
	if d.rebirthReady then
		out[5] = "Ready!\nTrade the\nrun for\nPearls"
	else
		local done = 0
		for _, id in GameConfig.BusinessGoals do
			if d.buttons and d.buttons[id] then done += 1 end
		end
		out[5] = string.format("Business\ngoals\n%d/%d", done, #GameConfig.BusinessGoals)
	end
	return out
end

local function refresh()
	local d = ClientState.Data
	local board = myBoard()
	if not d or not board then return end
	local lines = texts(d)
	for j = 1, 5 do
		local note = board:FindFirstChild("Note" .. j)
		if note and note:IsA("BasePart") then
			local title, body = labels(note)
			title.Text = TITLES[j]
			if body.Text ~= lines[j] then body.Text = lines[j] end
		end
	end
end

ClientState.Changed:Connect(refresh)
-- the board is (re)built by the server after a purchase or rebuild: check again now and then
while true do
	refresh()
	task.wait(1)
end
