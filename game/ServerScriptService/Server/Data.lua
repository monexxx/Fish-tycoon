--!strict
-- Data: loads, caches and saves player data.
-- * Key "User_<UserId>" in DataStore GameConfig.DataStoreName
-- * Session lock inside the record (UpdateAsync) so two servers never write the same player
-- * pcall + retries everywhere; autosave every 60 s and on shutdown
-- * In an unpublished place (PlaceId 0) or without API access the game still runs, it just doesn't save.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Economy = require(ReplicatedStorage:WaitForChild("Economy"))
local TrophyConfig = require(ReplicatedStorage:WaitForChild("TrophyConfig")) -- Angler Trophies perks (22 Dec)
local Net = require(script.Parent:WaitForChild("Net"))

local Data = {}

local LOCK_TIMEOUT = 15 * 60 -- a lock older than this is considered dead (server crash)
local AUTOSAVE_SECONDS = 60
local VERSION = 1

export type FishItem = { f: string, w: number, c: boolean?, freightPrice: number? } -- c = brought by a crew (EconomyV2: paid by the income ticker, not the belt)
export type PlayerData = {
	v: number,
	money: number,
	earned: number,
	rebirths: number,
	rods: { [string]: boolean },
	rod: string,
	-- cosmetics (kept through Rebirth)
	skins: { [string]: boolean },
	skin: string,
	bobbers: { [string]: boolean },
	bobber: string,
	emotes: { [string]: boolean },
	backpack: { FishItem },
	stall: { FishItem }, -- fish queued on the conveyor
	tanks: { [string]: { FishItem } },
	buttons: { [string]: boolean },
	waters: { [string]: boolean }, -- waters bought at the hub Travel Dock
	index: { [string]: number }, -- fish key -> heaviest kg caught
	caught: number,
	biggest: number,
	biggestKey: string,
	potion: number, -- seconds of Luck Potion left
	codes: { [string]: boolean },
	lastDaily: number,
	freight: { FishItem }, freightDone: boolean, riverCarrier: boolean, freightPaused: boolean,
	receipts: { string },
	autoFish: boolean,
	lock: any?,
}

-- Runtime-only state per player (never saved)
export type Runtime = {
	passes: { [string]: boolean },
	loaded: boolean,
	canSave: boolean,
	syncQueued: boolean,
}

local function defaultTanks(): { [string]: { FishItem } }
	local tanks: { [string]: { FishItem } } = {}
	for _, t in GameConfig.Tanks do
		tanks[t.Id] = {}
	end
	return tanks
end

local function defaultData(): PlayerData
	return {
		v = VERSION,
		money = GameConfig.StartMoney or 0,
		earned = 0,
		rebirths = 0,
		rods = { Broken = true },
		rod = "Broken",
		skins = { Default = true },
		skin = "Default",
		bobbers = { Classic = true },
		bobber = "Classic",
		emotes = {},
		backpack = {},
		stall = {},
		tanks = defaultTanks(),
		buttons = {},
		waters = {},
		index = {},
		caught = 0,
		biggest = 0,
		biggestKey = "",
		potion = 0,
		codes = {},
		lastDaily = 0,
		freight = {}, freightDone = false, riverCarrier = false, freightPaused = false,
		receipts = {},
		autoFish = false,
		flagBoost = 0, -- os.time() when the Capture the Flag money boost ends
		gtask = 1, -- index of Grandpa's current task (past the end = all done)
		bait = "", -- GameConfig.Baits id of the active bait ("" = none)
		baitEnds = 0, -- os.time() when that bait runs out
		-- EconomyV2 (22 Dec)
		econ = if GameConfig.EconomyV2 then 2 else 0, -- 2 = this save uses the V2 economy (set once by migrateV2)
		pearls = 0, -- spendable Pearls (powers)
		pearlsLife = 0, -- every Pearl ever earned: +5% cash each (spending never lowers it)
		powers = {}, -- [power id] = level
		runEarned = 0, -- cash earned since the last rebirth (Pearls formula)
		autoBuy = false, -- Auto-Buy power switched on
		lastOnline = 0, -- os.time() of the last save (Offline Cash)
		nightV = 1, -- night fishing save version (22 Dec): Night_* pads live in buttons, Night_<n> fish in index / bags
		-- Angler Trophies (22 Dec, Server.Trophies): kept through rebirth
		trophies = {}, -- [trophy id] = os.time() earned
		tstats = {}, -- trophy counters { v, buys, btn, schools, night, bestRun } (v = stats version, seeded once from old progress)
	}
end

-- One-time switch of an old save to EconomyV2 (Daniel, 22 Dec: everyone at once, "Fresh start at $0").
-- Runs only while d.econ ~= 2 (so once). Pearls never go down. Keeps an undo copy in d.v1Backup (never overwritten).
-- Returns the Pearls the save got.
local function migrateV2(d: any): number
	local rebirths = math.max(0, math.floor(tonumber(d.rebirths) or 0))
	if type(d.v1Backup) ~= "table" then
		d.v1Backup = { money = d.money, rebirths = rebirths, earned = d.earned, buttons = table.clone(d.buttons),
			waters = table.clone(d.waters), at = os.time() }
	end
	-- Sell Lemons style: old progress becomes Pearls. Each old rebirth (+50%) = 10 Pearls (+5% each), or the Pearls
	-- a rebirth would give for everything ever earned, whichever is bigger.
	local give = math.max(rebirths * 10, Economy.Pearls(tonumber(d.earned) or 0))
	local before = tonumber(d.pearlsLife) or 0
	d.pearlsLife = math.max(before, give)
	d.pearls = math.max(tonumber(d.pearls) or 0, give)
	if (GameConfig.V2 :: any).MigrationResetsMoney then
		-- optional (off): fresh start into V2, like a rebirth. Rods, codes, index, waters and cosmetics stay.
		d.money = 0
		d.buttons = {}
		d.backpack = {}
		d.stall = {}
		d.tanks = defaultTanks()
		-- islands whose chart is part of the V2 run (River) are bought again; other old waters stay
		for _, isl in (GameConfig.V2 :: any).Islands do
			if isl.Chart then d.waters[isl.Id] = nil end
		end
	end
	-- buttons stay owned: ids V2 reuses keep working, River_Smokehouse and the Lodge stages stay as built pieces
	d.runEarned = 0
	d.econ = 2
	d.econAt = os.time() -- when this save switched (no popup: Daniel "no explaining")
	return d.pearlsLife - before
end
Data.MigrateV2 = migrateV2

-- Old shack buttons (ShackFloor...) become the matching shack kit pieces so nobody loses their house.
local function migrateButtons(buttons: any)
	if type(buttons) ~= "table" then
		return
	end
	for oldId, newIds in GameConfig.LegacyButtons do
		if buttons[oldId] then
			for _, id in newIds do
				buttons[id] = true
			end
			buttons[oldId] = nil
		end
	end
end

-- Fill in any fields missing from older saves, drop invalid entries.
local function reconcile(d: any): PlayerData
	local def = defaultData() :: any
	if type(d) ~= "table" then
		d = def
	end
	-- saves from before Grandpa's tasks: seasoned players skip them instead of collecting every tip at once
	if d.gtask == nil and d ~= def and (tonumber(d.caught) or 0) >= 25 then
		d.gtask = #GameConfig.GrandpaTasks + 1
	end
	local oldEcon = if d ~= def then d.econ else def.econ -- read before defaults fill it in
	for k, v in def do
		if d[k] == nil or type(d[k]) ~= type(v) then
			d[k] = v
		end
	end
	-- every tank in the config must exist (new tanks get added to old saves)
	for _, t in GameConfig.Tanks do
		if type(d.tanks[t.Id]) ~= "table" then
			d.tanks[t.Id] = {}
		end
	end
	if not GameConfig.RodById[d.rod] or not d.rods[d.rod] then
		d.rod = "Broken"
	end
	-- old saves: a bought plot gate button keeps its water (waters now live at the hub)
	for _, w in GameConfig.Waters do
		if w.LegacyGate and d.buttons[w.LegacyGate] then
			d.waters[w.Id] = true
		end
	end
	migrateButtons(d.buttons)
	GameConfig.BackfillShack(d.buttons) -- Cabin or later owned: keep the full shack, never back to ruins
	-- EconomyV2: switch old saves once, before anything reads money
	if GameConfig.EconomyV2 and oldEcon ~= 2 then
		migrateV2(d)
	end
	-- drop button ids that no longer exist (old gates etc.); V2 levels without a pad are kept
	for id in table.clone(d.buttons) do
		if type(id) ~= "string" or not (GameConfig.ButtonById[id] or (GameConfig :: any).V2Find[id]) then
			d.buttons[id] = nil
		end
	end
	d.rods.Broken = true
	d.skins.Default = true
	d.bobbers.Classic = true
	if not GameConfig.CosmeticById.Skin[d.skin] or not d.skins[d.skin] then
		d.skin = "Default"
	end
	if not GameConfig.CosmeticById.Bobber[d.bobber] or not d.bobbers[d.bobber] then
		d.bobber = "Classic"
	end
	-- drop fish whose keys no longer exist
	local function clean(list: { any }): { FishItem }
		local out = {}
		for _, item in list do
			if type(item) == "table" and FishLogic.Info(item.f) and type(item.w) == "number" then
				table.insert(out, { f = item.f, w = item.w, c = if item.c == true then true else nil, freightPrice = if type(item.freightPrice)=="number" and item.freightPrice>0 and item.freightPrice<math.huge and not item.c and item.f:match("^River_") then math.floor(item.freightPrice) else nil })
			end
		end
		return out
	end
	d.backpack = clean(d.backpack)
	d.stall = clean(d.stall)
	d.freight = clean(d.freight)
	for id, list in d.tanks do
		d.tanks[id] = clean(list)
	end
	for id, lv in table.clone(d.powers) do
		if not Economy.Power(id) or type(lv) ~= "number" then
			d.powers[id] = nil
		end
	end
	d.v = VERSION
	return d :: PlayerData
end

local store: DataStore? = nil
local storeEnabled = false
if false then -- FT temporary isolated QA
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if ok then
		store = result
		storeEnabled = true
	else
		warn("[Data] DataStore unavailable, progress will not save: " .. tostring(result))
	end
else
	warn("[Data] This place is not published yet, so progress is not saved in this test.")
end

local profiles: { [Player]: PlayerData } = {}
local runtime: { [Player]: Runtime } = {}

local loadedEvent = Instance.new("BindableEvent")
Data.Loaded = loadedEvent.Event -- fires (player, data) once data is ready

local function keyFor(player: Player): string
	-- Studio only: ServerStorage attribute StudioSaveKeySuffix = "x" plays on the test key "User_<id>_x" so playtests
	-- never touch the real save. Live servers always use the real key.
	local suffix = if RunService:IsStudio() then game:GetService("ServerStorage"):GetAttribute("StudioSaveKeySuffix") else nil
	if type(suffix) == "string" and suffix ~= "" then
		return "User_" .. tostring(player.UserId) .. "_" .. suffix
	end
	return "User_" .. tostring(player.UserId)
end
Data.KeyFor = keyFor

-- Load with session lock. Returns data and whether saving is allowed.
local function loadData(player: Player): (PlayerData, boolean)
	if not storeEnabled or not store then
		return reconcile(nil), false
	end
	local key = keyFor(player)
	for attempt = 1, 6 do
		local loaded: any = nil
		local lockedElsewhere = false
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(key, function(old: any)
				local now = os.time()
				if type(old) == "table" and type(old.lock) == "table" and old.lock.job ~= game.JobId and now - (tonumber(old.lock.t) or 0) < LOCK_TIMEOUT and attempt < 6 then
					lockedElsewhere = true
					return nil -- cancel the write, try again soon
				end
				local d = reconcile(old)
				d.lock = { job = game.JobId, t = now }
				loaded = d
				return d, { player.UserId }
			end)
		end)
		if ok and loaded then
			return loaded, true
		end
		if not ok then
			warn(string.format("[Data] Load attempt %d for %s failed: %s", attempt, player.Name, tostring(err)))
		end
		if not player.Parent then
			break
		end
		task.wait(lockedElsewhere and 5 or (1.5 * attempt))
	end
	-- Could not load: play with fresh data but never save, so the real save is not overwritten
	Net.Toast(player, "Your data could not load, progress this session won't save. Rejoin later!", "error")
	return reconcile(nil), false
end

-- Save with retries. `release` clears the session lock (player leaving / server closing).
function Data.Save(player: Player, release: boolean?): boolean
	local d = profiles[player]
	local rt = runtime[player]
	if not d or not rt or not rt.canSave or not store then
		return not storeEnabled -- nothing to do counts as success when saving is off
	end
	local key = keyFor(player)
	for attempt = 1, 4 do
		local stolen = false
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(key, function(old: any)
				if type(old) == "table" and type(old.lock) == "table" and old.lock.job ~= game.JobId then
					stolen = true -- another server owns this player now; don't overwrite
					return nil
				end
				d.lock = if release then nil else { job = game.JobId, t = os.time() }
				local dd = d :: any
				dd.lastOnline = os.time()
				return d, { player.UserId }
			end)
		end)
		if ok then
			if stolen then
				rt.canSave = false
				warn("[Data] Session for " .. player.Name .. " was taken by another server; stopped saving here.")
				return false
			end
			return true
		end
		warn(string.format("[Data] Save attempt %d for %s failed: %s", attempt, player.Name, tostring(err)))
		task.wait(attempt * 1.5)
	end
	return false
end

function Data.Get(player: Player): PlayerData?
	return profiles[player]
end

function Data.Runtime(player: Player): Runtime?
	return runtime[player]
end

function Data.IsLoaded(player: Player): boolean
	local rt = runtime[player]
	return rt ~= nil and rt.loaded
end

function Data.HasPass(player: Player, key: string): boolean
	local rt = runtime[player]
	return rt ~= nil and rt.passes[key] == true
end

function Data.MoneyMult(player: Player): number
	local d = profiles[player]
	if not d then
		return 1
	end
	local mult = if Economy.Enabled() then Economy.PearlMult((d :: any).pearlsLife) * (if Data.HasPass(player, "DoubleMoney") then GameConfig.DoubleMoneyMult else 1)
		else FishLogic.MoneyMult(d.rebirths, Data.HasPass(player, "DoubleMoney"))
	if (d :: any).flagBoost > os.time() then
		mult *= GameConfig.Flag.BoostMult
	end
	mult *= 1 + GameConfig.DecoPerk(d.buttons, "Cash") -- home decor perks (Notice Board)
	mult *= 1 + TrophyConfig.Perk((d :: any).trophies, "Cash") -- Angler Trophies
	return mult
end

-- Angler Trophies perk of this player for `kind` (TrophyConfig.PerkInfo: Bite, Luck, Sale, Cash, School, Offline).
function Data.TrophyPerk(player: Player, kind: string): number
	local d = profiles[player]
	return if d then TrophyConfig.Perk((d :: any).trophies, kind) else 0
end

function Data.BackpackSize(player: Player): number
	local d = profiles[player]
	if d and d.buttons.FishCooler then
		return GameConfig.Fishing.CoolerBackpack
	end
	return GameConfig.Fishing.StartBackpack
end

-- Highest unlocked water index (1 = Pond). Used to scale rewards.
function Data.BestWaterIndex(player: Player): number
	local d = profiles[player]
	local best = 1
	if d then
		for i, w in GameConfig.Waters do
			if GameConfig.WaterOpen(w, d.waters) then
				best = math.max(best, i)
			end
		end
	end
	return best
end

function Data.IsWaterUnlocked(player: Player, waterId: string): boolean
	local d = profiles[player]
	local w = GameConfig.WaterById[waterId]
	if not d or not w then
		return false
	end
	return GameConfig.WaterOpen(w, d.waters)
end

-- The bait from Grandpa's stall that is still active, or nil.
function Data.ActiveBait(player: Player): GameConfig.BaitDef?
	local d = profiles[player] :: any
	if not d or type(d.bait) ~= "string" or (tonumber(d.baitEnds) or 0) <= os.time() then
		return nil
	end
	return GameConfig.BaitById[d.bait]
end

-- Total luck from rod, VIP, potion, bait and (optionally) the rowboat.
function Data.Luck(player: Player, inBoat: (boolean | number)?): number
	local d = profiles[player]
	if not d then
		return 1
	end
	local luck = GameConfig.RodById[d.rod].Luck * (1 + GameConfig.CompletedWaters(d.index) * GameConfig.IndexBonus)
	if Data.HasPass(player, "VIP") then
		luck *= GameConfig.VIPLuck
	end
	if d.potion > 0 then
		luck *= GameConfig.PotionLuck
	end
	local bait = Data.ActiveBait(player)
	if bait then
		luck *= bait.Luck
	end
	if Economy.Enabled() then -- Lucky Hooks power
		luck *= 1 + Economy.PowerLevel(d, "Luck") * Economy.Power("Luck").Per
	end
	luck *= 1 + GameConfig.DecoPerk(d.buttons, "Luck") -- home decor perks (Rod Counter, Sea Map)
	luck *= 1 + TrophyConfig.Perk((d :: any).trophies, "Luck") -- Angler Trophies
	if type(inBoat) == "number" then
		luck *= inBoat
	elseif inBoat then
		luck *= GameConfig.Fishing.RowboatLuck
	end
	return luck
end

-- What the client needs to draw its UI.
local function snapshot(player: Player): { [string]: any }
	local d = profiles[player] :: PlayerData
	local rt = runtime[player] :: Runtime
	local nb = GameConfig.NextButton(d.buttons, d.rebirths)
	local nextButton = nb and nb.Id
	local dailyLeft = math.max(0, d.lastDaily + GameConfig.Daily.Cooldown - os.time())
	return {
		money = d.money,
		earned = d.earned,
		rebirths = d.rebirths,
		rods = d.rods,
		rod = d.rod,
		skins = d.skins,
		skin = d.skin,
		bobbers = d.bobbers,
		bobber = d.bobber,
		emotes = d.emotes,
		backpack = d.backpack,
		backpackSize = Data.BackpackSize(player),
		tanks = d.tanks,
		buttons = d.buttons,
		nextButton = nextButton,
		waters = d.waters,
		tier = GameConfig.CurrentTier(d.buttons),
		houseName = GameConfig.HouseName(d.buttons),
		rebirthReady = GameConfig.RebirthReady(d.buttons),
		buttonsShown = #GameConfig.VisibleButtons(d.buttons, d.rebirths),
		index = d.index,
		caught = d.caught,
		biggest = d.biggest,
		biggestKey = d.biggestKey,
		potion = d.potion,
		dailyLeft = dailyLeft,
		passes = rt.passes,
		autoFish = d.autoFish,
		mult = Data.MoneyMult(player),
		luck = Data.Luck(player, false),
		bestWater = Data.BestWaterIndex(player),
		plot = player:GetAttribute("PlotIndex") or 0,
		canSave = rt.canSave,
		flagLeft = math.max(0, (d :: any).flagBoost - os.time()),
		stall = #d.stall,
		gtask = (d :: any).gtask,
		bait = if Data.ActiveBait(player) then (d :: any).bait else "",
		baitLeft = if Data.ActiveBait(player) then (d :: any).baitEnds - os.time() else 0,
		-- EconomyV2
		v2 = Economy.Enabled(),
		pearls = (d :: any).pearls,
		pearlsLife = (d :: any).pearlsLife,
		powers = (d :: any).powers,
		runEarned = (d :: any).runEarned,
		pearlsNext = Economy.Pearls((d :: any).runEarned),
		income = if Economy.Enabled() then Economy.PlayerIncome(d) * Data.MoneyMult(player) else 0,
		autoBuy = (d :: any).autoBuy,
		econ = (d :: any).econ,
		upgrades = if Economy.Enabled() then Economy.PanelUpgrades(d.buttons) else {},
		-- Angler Trophies (TrophyConfig reads these + caught / index / biggest / rebirths / runEarned above)
		trophies = (d :: any).trophies,
		tstats = (d :: any).tstats,
	}
end

-- Grandpa's tasks: pay the current one if it's done and move to the next (one per sync).
local function checkGrandpa(player: Player)
	local d = profiles[player] :: any
	if not d then
		return
	end
	local task = GameConfig.GrandpaTasks[d.gtask]
	if not task then
		return
	end
	local have, need = GameConfig.GrandpaProgress(task, d)
	if have >= need then
		d.gtask += 1
		Net.Toast(player, "👴 Grandpa: " .. task.Text .. " — nice work! +" .. FishLogic.Money(task.Reward), "success")
		Data.AddMoney(player, task.Reward, "Grandpa's tip") -- queues another sync, which checks the next task
	end
end

Data.MigrateButtons = migrateButtons -- (also used by tests)

-- Mark data as changed: sends one Sync to the client at the end of this frame.
function Data.Changed(player: Player)
	local rt = runtime[player]
	if not rt or not rt.loaded or rt.syncQueued then
		return
	end
	rt.syncQueued = true
	task.defer(function()
		rt.syncQueued = false
		if player.Parent and profiles[player] then
			checkGrandpa(player)
			Net.Events.Sync:FireClient(player, snapshot(player))
			Data.UpdateLeaderstats(player)
		end
	end)
end

-- Add money (already multiplied). `reason` shows as a popup on the client.
function Data.AddMoney(player: Player, amount: number, reason: string?)
	local d = profiles[player]
	if not d or amount ~= amount then
		return
	end
	amount = math.floor(amount)
	if amount == 0 then
		return
	end
	d.money = math.max(0, d.money + amount)
	if amount > 0 then
		d.earned += amount
		local dd = d :: any
		dd.runEarned += amount
		Net.Events.Reward:FireClient(player, amount, reason or "")
	end
	Data.Changed(player)
end

-- Spend money; returns false if the player can't afford it.
function Data.Spend(player: Player, amount: number): boolean
	local d = profiles[player]
	if not d or amount < 0 or d.money < amount then
		return false
	end
	d.money -= amount
	Data.Changed(player)
	return true
end

function Data.UpdateLeaderstats(player: Player)
	local d = profiles[player]
	local stats = player:FindFirstChild("leaderstats")
	if not d or not stats then
		return
	end
	local money = stats:FindFirstChild("Money") :: StringValue?
	if money then
		money.Value = FishLogic.Money(d.money)
	end
	local reb = stats:FindFirstChild("Rebirths") :: IntValue?
	if reb then
		reb.Value = d.rebirths
	end
end

local function onPlayerAdded(player: Player)
	local rt: Runtime = { passes = {}, loaded = false, canSave = false, syncQueued = false }
	runtime[player] = rt
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local money = Instance.new("StringValue")
	money.Name = "Money"
	money.Value = "$0"
	money.Parent = stats
	local reb = Instance.new("IntValue")
	reb.Name = "Rebirths"
	reb.Parent = stats
	stats.Parent = player

	local d, canSave = loadData(player)
	if not player.Parent then
		-- left while loading: release the lock we just took
		if canSave then
			profiles[player] = d
			rt.canSave = true
			Data.Save(player, true)
		end
		profiles[player] = nil
		runtime[player] = nil
		return
	end
	profiles[player] = d
	rt.canSave = canSave
	rt.loaded = true
	player:SetAttribute("DataLoaded", true)
	loadedEvent:Fire(player, d)
	Data.Changed(player)
end

local function onPlayerRemoving(player: Player)
	if profiles[player] then
		Data.Save(player, true)
	end
	profiles[player] = nil
	runtime[player] = nil
end

function Data.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	-- autosave loop
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in profiles do
				task.spawn(Data.Save, player, false)
			end
		end
	end)
	game:BindToClose(function()
		if RunService:IsStudio() and not storeEnabled then
			return
		end
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				Data.Save(player, true)
				pending -= 1
			end)
		end
		local start = os.clock()
		while pending > 0 and os.clock() - start < 25 do
			task.wait(0.2)
		end
	end)
end

return Data
