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
local Net = require(script.Parent:WaitForChild("Net"))

local Data = {}

local LOCK_TIMEOUT = 15 * 60 -- a lock older than this is considered dead (server crash)
local AUTOSAVE_SECONDS = 60
local VERSION = 1

export type FishItem = { f: string, w: number }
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
		money = 0,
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
		receipts = {},
		autoFish = false,
		flagBoost = 0, -- os.time() when the Capture the Flag money boost ends
	}
end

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
	-- drop button ids that no longer exist (old gates etc.)
	for id in table.clone(d.buttons) do
		if type(id) ~= "string" or not GameConfig.ButtonById[id] then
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
				table.insert(out, { f = item.f, w = item.w })
			end
		end
		return out
	end
	d.backpack = clean(d.backpack)
	d.stall = clean(d.stall)
	for id, list in d.tanks do
		d.tanks[id] = clean(list)
	end
	d.v = VERSION
	return d :: PlayerData
end

local store: DataStore? = nil
local storeEnabled = false
if game.PlaceId ~= 0 then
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
	return "User_" .. tostring(player.UserId)
end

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
	local mult = FishLogic.MoneyMult(d.rebirths, Data.HasPass(player, "DoubleMoney"))
	if (d :: any).flagBoost > os.time() then
		mult *= GameConfig.Flag.BoostMult
	end
	return mult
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

-- Total luck from rod, VIP, potion and (optionally) the rowboat.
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
	}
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

