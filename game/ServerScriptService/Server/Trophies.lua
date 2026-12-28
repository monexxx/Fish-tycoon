--!strict
-- Trophies (22 Dec, trophies worker): awards the Angler Trophies (ReplicatedStorage.TrophyConfig) server-side,
-- keeps the new counters (d.tstats), pays the Offline perk on join, and fills the trophy shelf
-- (Deco_TrophyShelf in the Harbor Lodge, model kit ServerStorage.TrophyShelfKit).
-- Started by ServerScriptService.TrophyServer. Hooks: Fishing.OnCatch (set here), Trophies.AddNight (night system).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local TrophyConfig = require(ReplicatedStorage:WaitForChild("TrophyConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Economy = require(ReplicatedStorage:WaitForChild("Economy"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Fishing = require(script.Parent:WaitForChild("Fishing"))
local Plots = require(script.Parent:WaitForChild("Plots"))
local RiverRooms = require(script.Parent:WaitForChild("RiverRooms"))
local EconomyV2 = require(script.Parent:WaitForChild("EconomyV2"))

local Trophies = {}
local STATS_VERSION = 1

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local earnedEvent = remotes:FindFirstChild("TrophyEarned") :: RemoteEvent?
if not earnedEvent then
	local e = Instance.new("RemoteEvent")
	e.Name = "TrophyEarned" -- S->C (trophyId): the client shows the popup
	e.Parent = remotes
	earnedEvent = e
end

local prepared: { [Player]: boolean } = {}
local schoolCounted: { [Player]: boolean } = {} -- this rare school already counted
local shelfSig: { [Player]: string } = {}

local function countKeys(t: any): number
	local n = 0
	for _ in (if type(t) == "table" then t else {}) do n += 1 end
	return n
end

-- New fields on old saves (Data.reconcile fills the empty tables; here: seed counters from existing progress, once).
local function prepare(player: Player, d: any)
	if type(d.trophies) ~= "table" then d.trophies = {} end
	if type(d.tstats) ~= "table" then d.tstats = {} end
	local ts = d.tstats
	if ts.v == nil then
		ts.v = STATS_VERSION
		ts.buys = countKeys(d.buttons) -- buys made before trophies existed: what this run owns now
		ts.btn = countKeys(d.buttons)
		ts.schools = tonumber(ts.schools) or 0
		ts.night = tonumber(ts.night) or 0
		ts.bestRun = math.max(tonumber(ts.bestRun) or 0, tonumber(d.runEarned) or 0)
	end
	for _, k in { "buys", "btn", "schools", "night", "bestRun" } do
		if type(ts[k]) ~= "number" then ts[k] = 0 end
	end
	-- drop ids that no longer exist
	for id in table.clone(d.trophies) do
		if not TrophyConfig.ById[id] then d.trophies[id] = nil end
	end
	prepared[player] = true
end

-- Counters the game doesn't keep elsewhere: buys (button count going up), best run.
local function tick(player: Player, d: any)
	local ts = d.tstats
	if type(d.trophies) ~= "table" or type(ts) ~= "table" or type(ts.btn) ~= "number" or type(ts.bestRun) ~= "number" or type(ts.buys) ~= "number"
		or type(ts.schools) ~= "number" or type(ts.night) ~= "number" then
		prepared[player] = nil
		prepare(player, d) -- data was replaced (reset / rebirth): fill the counters again
		ts = d.tstats
	end
	local n = countKeys(d.buttons)
	if n > ts.btn then
		ts.buys += n - ts.btn
	end
	ts.btn = n -- rebirth / reset: count again from the lower number
	local run = tonumber(d.runEarned) or 0
	if run > ts.bestRun then
		ts.bestRun = run
	end
	if not RiverRooms.EventActive(player) then
		schoolCounted[player] = nil
	end
end

local function award(player: Player, t: TrophyConfig.Trophy, source: string)
	local d = Data.Get(player) :: any
	if not d or not TrophyConfig.Enabled or type(d.trophies) ~= "table" or d.trophies[t.Id] then
		return
	end
	d.trophies[t.Id] = os.time()
	Data.Changed(player)
	;(earnedEvent :: RemoteEvent):FireClient(player, t.Id)
	if t.Perk == "Luck" or t.Perk == "Bite" then
		-- nothing to rebuild: luck / bite speed are read on every cast
	end
	print(string.format("[Trophies] %s earned %s (%s)", player.Name, t.Id, source))
end

-- Award every trophy whose goal is met.
function Trophies.Check(player: Player)
	local d = Data.Get(player) :: any
	if not d or not prepared[player] or type(d.trophies) ~= "table" then
		return
	end
	for _, t in TrophyConfig.List do
		if not d.trophies[t.Id] and TrophyConfig.Have(d, t) >= t.Goal then
			award(player, t, "goal")
		end
	end
end

-- Admin (Server.Admin "GiveTrophy"): give one trophy now, or the next closest when id is "next".
function Trophies.Grant(player: Player, id: any): (boolean, string)
	local d = Data.Get(player) :: any
	if not d or not prepared[player] then
		return false, "Data not ready"
	end
	local t = if id == "next" then TrophyConfig.NextClosest(d) elseif type(id) == "string" then TrophyConfig.ById[id] else nil
	if not t then
		return false, if id == "next" then "Every trophy is earned" else "No trophy called " .. tostring(id)
	end
	if d.trophies[t.Id] then
		return false, "Already earned: " .. t.Name
	end
	award(player, t, "admin")
	return true, "🏆 " .. t.Name .. " (" .. TrophyConfig.PerkText(t) .. ")"
end

-- Admin test helper: take every trophy away again (counters stay, so earned goals come straight back).
function Trophies.Reset(player: Player): (boolean, string)
	local d = Data.Get(player) :: any
	if not d then
		return false, "Data not ready"
	end
	d.trophies = {}
	shelfSig[player] = nil
	Data.Changed(player)
	return true, "Trophies cleared (goals already met come back in a second)"
end

-- Night system hook: count night fish caught some other way. Catches with a "Night_<n>" key count by themselves.
function Trophies.AddNight(player: Player, n: number?)
	local d = Data.Get(player) :: any
	if d and prepared[player] and type(d.tstats) == "table" and type(d.tstats.night) == "number" then
		local add = math.floor(tonumber(n) or 1)
		d.tstats.night += if add >= 1 and add <= 100 then add else 1
		Trophies.Check(player)
	end
end

-- Every hand catch (Fishing.catchFish): rare-school and night counters.
local function onCatch(player: Player, key: string, _weight: number, isAdmin: boolean)
	local d = Data.Get(player) :: any
	if not d or not prepared[player] or isAdmin or type(d.tstats) ~= "table" or type(d.trophies) ~= "table" then
		return -- the 1 s loop repairs replaced tables (tick) and awards (Check)
	end
	local ts = d.tstats
	if RiverRooms.EventActive(player) and not schoolCounted[player] then
		schoolCounted[player] = true
		ts.schools = (tonumber(ts.schools) or 0) + 1
	end
	if type(key) == "string" and key:sub(1, 6) == "Night_" then -- Server.Night glowing fish (FishLogic.Key("Night", n))
		ts.night = (tonumber(ts.night) or 0) + 1
	end
	Trophies.Check(player)
end

---------------------------------------------------------------------
-- Offline perk: share of income for the time away (max OfflineMaxHours), once per join
---------------------------------------------------------------------
local paidOffline: { [Player]: boolean } = {}
function Trophies.PayOffline(player: Player, awaySeconds: number?): number
	local d = Data.Get(player) :: any
	if not d or not Economy.Enabled() then
		return 0
	end
	local share = TrophyConfig.Perk(d.trophies, "Offline")
	local last = tonumber(d.lastOnline) or 0
	local secs = awaySeconds or (if last > 0 then os.time() - last else 0)
	secs = math.clamp(secs, 0, TrophyConfig.OfflineMaxHours * 3600)
	if share <= 0 or secs < 60 then
		return 0
	end
	local amount = math.floor(EconomyV2.IncomePerSecond(player) * share * secs)
	if amount > 0 then
		Data.AddMoney(player, amount, "Trophy offline cash")
		Net.Toast(player, string.format("🏆 Trophy offline cash: +%s while you were away", FishLogic.Money(amount)), "success")
	end
	return amount
end

---------------------------------------------------------------------
-- Shelf (Deco_TrophyShelf): earned trophies in colour, the rest as dark silhouettes with goal + progress
---------------------------------------------------------------------
local kit = ServerStorage:WaitForChild("TrophyShelfKit")
local figures = ReplicatedStorage:WaitForChild("TrophyFigures") -- shared with TrophyClient (popup picture)
local SILHOUETTE = Color3.fromRGB(22, 26, 38)
local byTier: { { TrophyConfig.Trophy } } = { {}, {}, {} }
for _, t in TrophyConfig.List do
	table.insert(byTier[t.Tier], t)
end

local function slotCF(shelfCF: CFrame, t: TrophyConfig.Trophy): CFrame
	local rows = { 1.0, 5.2, 9.4 }
	local list = byTier[t.Tier]
	local n = #list
	local i = table.find(list, t) :: number
	local spacing = math.min(3.6, 18.4 / n)
	-- viewer's left -> right is shelf +X -> -X (the shelf faces its -Z)
	return shelfCF * CFrame.new(-(i - (n + 1) / 2) * spacing, rows[t.Tier], 0)
end

local function plaqueText(gui: SurfaceGui, name: string, text: string)
	local l = gui:FindFirstChild(name) :: TextLabel?
	if l and l.Text ~= text then
		l.Text = text
	end
end

local function newLabel(parent: Instance, name: string, y: number, h: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.05, y)
	l.Size = UDim2.fromScale(0.9, h)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.RichText = true
	l.TextColor3 = color
	l.Parent = parent
	return l
end

local function buildSlot(folder: Folder, shelfCF: CFrame, scale: number, t: TrophyConfig.Trophy, earned: boolean)
	local base = slotCF(shelfCF, t)
	local tier = TrophyConfig.Tiers[t.Tier]
	local slot = Instance.new("Model")
	slot.Name = t.Id
	slot:SetAttribute("Earned", earned)
	local plinthCF = base * CFrame.new(0, 0, 0.35)
	local plinth = (kit :: any).Plinth:Clone() :: Model
	plinth:PivotTo(plinthCF)
	plinth.Parent = slot
	local src = figures:FindFirstChild(t.Figure) :: MeshPart?
	if src then
		local fig = src:Clone()
		fig.Name = "Figure"
		fig.CFrame = plinthCF * src.CFrame
		if earned then
			fig.Color = tier.Color
			fig.Material = Enum.Material.Metal
			fig.Reflectance = if t.Tier == 3 then 0.15 else 0.05
			if t.Tier == 3 then
				local sp = Instance.new("ParticleEmitter")
				sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				sp.Color = ColorSequence.new(Color3.fromRGB(255, 236, 150))
				sp.Size = NumberSequence.new(0.25, 0)
				sp.Lifetime = NumberRange.new(0.8, 1.2)
				sp.Rate = 1.5
				sp.Speed = NumberRange.new(0.2, 0.5)
				sp.LightEmission = 1
				sp.Parent = fig
			end
		else
			fig.Color = SILHOUETTE
			fig.Material = Enum.Material.SmoothPlastic
			fig.Reflectance = 0
		end
		fig.Parent = slot
	end
	-- plaque in front, leaning back a little
	local plaque = Instance.new("Part")
	plaque.Name = "Plaque"
	plaque.Size = Vector3.new(2.9, 1.3, 0.12)
	plaque.CFrame = base * CFrame.new(0, 0.62, -1.05) * CFrame.Angles(math.rad(-14), 0, 0)
	plaque.Color = if earned then Color3.fromRGB(58, 38, 24) else Color3.fromRGB(34, 30, 34)
	plaque.Material = Enum.Material.Wood
	plaque.Anchored = true
	plaque.CanCollide = false
	plaque.CanQuery = false
	plaque.CanTouch = false
	plaque.CastShadow = false
	local rim = Instance.new("UIStroke")
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PlaqueGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 90
	gui.LightInfluence = 0.15
	gui.MaxDistance = 45
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	rim.Color = if earned then tier.Color else Color3.fromRGB(90, 90, 100)
	rim.Thickness = 4
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Position = UDim2.fromOffset(4, 4)
	inner.Size = UDim2.new(1, -8, 1, -8)
	rim.Parent = inner
	inner.Parent = frame
	newLabel(gui, "Title", 0.06, 0.3, if earned then tier.Color else Color3.fromRGB(225, 225, 235))
	newLabel(gui, "Goal", 0.38, 0.24, Color3.fromRGB(255, 240, 210))
	if earned then
		newLabel(gui, "Perk", 0.66, 0.26, Color3.fromRGB(150, 255, 160))
	else
		local back = Instance.new("Frame")
		back.Name = "BarBack"
		back.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
		back.BorderSizePixel = 0
		back.Position = UDim2.fromScale(0.08, 0.68)
		back.Size = UDim2.fromScale(0.84, 0.24)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = back
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BackgroundColor3 = tier.Color
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(0, 1)
		local c2 = Instance.new("UICorner")
		c2.CornerRadius = UDim.new(0.5, 0)
		c2.Parent = fill
		fill.Parent = back
		local txt = newLabel(back, "Count", 0, 1, Color3.new(1, 1, 1))
		txt.Position = UDim2.fromScale(0.05, 0.05)
		txt.Size = UDim2.fromScale(0.9, 0.9)
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Color3.fromRGB(10, 10, 15)
		st.Parent = txt
		back.Parent = gui
	end
	gui.Parent = plaque
	plaque.Parent = slot
	if scale ~= 1 then -- the shelf is scaled about its floor centre; do the same to its trophies
		slot.WorldPivot = shelfCF
		slot:ScaleTo(scale)
	end
	slot.Parent = folder
end

local function refreshShelf(player: Player, d: any)
	local plot = Plots.GetPlot(player)
	local built = plot and plot:FindFirstChild("Built")
	local shelf = built and built:FindFirstChild("Deco_TrophyShelf")
	local shelfCF = shelf and shelf:GetAttribute("ShelfCF") :: CFrame?
	local scale = shelf and tonumber(shelf:GetAttribute("ShelfScale")) or 1
	if not shelf or not shelfCF then
		shelfSig[player] = nil
		return
	end
	local folder = shelf:FindFirstChild("Trophies") :: Folder?
	local sig = ""
	for _, t in TrophyConfig.List do
		sig ..= if d.trophies[t.Id] then "1" else "0"
	end
	if not folder or shelfSig[player] ~= sig then
		if folder then folder:Destroy() end
		local f = Instance.new("Folder")
		f.Name = "Trophies"
		for _, t in TrophyConfig.List do
			buildSlot(f, shelfCF, scale, t, d.trophies[t.Id] ~= nil)
		end
		f.Parent = shelf
		folder = f
		shelfSig[player] = sig
	end
	-- texts (cheap: only changed strings are written)
	for _, t in TrophyConfig.List do
		local slot = (folder :: Folder):FindFirstChild(t.Id)
		local plaque = slot and slot:FindFirstChild("Plaque")
		local gui = plaque and plaque:FindFirstChild("PlaqueGui") :: SurfaceGui?
		if gui then
			plaqueText(gui, "Title", t.Name)
			plaqueText(gui, "Goal", t.Text)
			if d.trophies[t.Id] then
				plaqueText(gui, "Perk", TrophyConfig.PerkText(t))
			else
				local back = gui:FindFirstChild("BarBack")
				if back then
					plaqueText(back :: any, "Count", TrophyConfig.ProgressText(d, t))
					local _, _, f = TrophyConfig.Progress(d, t)
					local fill = back:FindFirstChild("Fill") :: Frame?
					if fill and math.abs(fill.Size.X.Scale - f) > 0.001 then
						fill.Size = UDim2.fromScale(f, 1)
					end
				end
			end
		end
	end
end
Trophies.RefreshShelf = function(player: Player)
	local d = Data.Get(player)
	if d then
		shelfSig[player] = nil
		refreshShelf(player, d)
	end
end

---------------------------------------------------------------------
local function onLoaded(player: Player, d: any)
	if prepared[player] then
		return
	end
	prepare(player, d)
	if not paidOffline[player] then
		paidOffline[player] = true
		Trophies.PayOffline(player)
	end
	Trophies.Check(player)
	Data.Changed(player)
end

local started = false
function Trophies.Start()
	if started then
		return
	end
	started = true
	Fishing.OnCatch = onCatch
	-- admin panel commands (Server.Admin runs its own admin check before calling these)
	local Admin = require(script.Parent:WaitForChild("Admin")) :: any
	if Admin.Register then
		Admin.Register("GiveTrophy", function(player: Player, _d: any, value: any)
			return Trophies.Grant(player, value)
		end)
		Admin.Register("ResetTrophies", function(player: Player)
			return Trophies.Reset(player)
		end)
		Admin.Register("TrophyOffline", function(player: Player, _d: any, value: any)
			local h = tonumber(value)
			if not h or h ~= h or h <= 0 or h > 48 then
				return false, "TrophyOffline needs 0-48 hours"
			end
			local paid = Trophies.PayOffline(player, math.floor(h * 3600))
			return true, if paid > 0 then "Trophy offline payout " .. FishLogic.Money(paid) else "No trophy offline cash (no Offline trophy or no income)"
		end)
	else
		warn("[Trophies] Admin.Register missing: no admin trophy commands")
	end
	Data.Loaded:Connect(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		prepared[player] = nil
		schoolCounted[player] = nil
		shelfSig[player] = nil
		paidOffline[player] = nil
	end)
	for _, p in Players:GetPlayers() do
		local d = Data.IsLoaded(p) and Data.Get(p)
		if d then
			task.spawn(onLoaded, p, d)
		end
	end
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local d = Data.IsLoaded(player) and Data.Get(player) :: any
				if d and prepared[player] then
					local ok, err = pcall(function()
						tick(player, d)
						Trophies.Check(player)
						refreshShelf(player, d)
					end)
					if not ok then
						warn("[Trophies] " .. tostring(err))
					end
				end
			end
		end
	end)
end

return Trophies
