--!strict
-- TrophyConfig (22 Dec, trophies worker): the Angler Trophies. Pure data + maths, shared by server and client.
-- Each trophy is earned once (server-side, Server.Trophies) and gives a small PERMANENT perk, kept through rebirth.
-- Saved in d.trophies = { [id] = os.time() earned } and d.tstats (counters the game didn't keep before).
--
-- Perk kinds (all fractions; Data / Fishing / Customers / RiverRooms read TrophyConfig.Perk):
--   Bite    bite wait shorter by this share            (Fishing onCast)
--   Luck    fishing luck x(1 + this)                    (Data.Luck)
--   Sale    hand-caught fish sell for x(1 + this)       (Customers quote)
--   Cash    all money x(1 + this)                       (Data.MoneyMult)
--   School  Lookout rare-school interval shorter        (RiverRooms)
--   Offline share of income paid for time away (max 4 h, on join; Server.Trophies)
-- CAP: money-equivalent (1+Cash)(1+Sale)/(1-Bite) <= x1.43 with every trophy, see TrophyConfig.MoneyEquivalent.

local TrophyConfig = {}
-- OFF until playtested (22 Dec stop): TrophyServer does not start, shelf pad hidden, notice note + admin section off.
TrophyConfig.Enabled = false

export type Trophy = {
	Id: string,
	Name: string,
	Tier: number, -- 1 Bronze, 2 Silver, 3 Gold
	Stat: string, -- what is counted (TrophyConfig.Have)
	Arg: string?, -- e.g. the water for "WaterAll"
	Goal: number,
	Perk: string,
	Amount: number,
	Figure: string, -- ServerStorage.TrophyShelfKit.Figures child
	Text: string, -- the goal, short ("Catch 50 fish")
}

TrophyConfig.Tiers = {
	{ Name = "Bronze", Color = Color3.fromRGB(214, 133, 66), Dark = Color3.fromRGB(120, 66, 30) },
	{ Name = "Silver", Color = Color3.fromRGB(205, 216, 228), Dark = Color3.fromRGB(110, 120, 135) },
	{ Name = "Gold", Color = Color3.fromRGB(255, 204, 64), Dark = Color3.fromRGB(170, 120, 20) },
}

TrophyConfig.PerkInfo = {
	Bite = { Label = "faster bites", Emoji = "⚡" },
	Luck = { Label = "luck", Emoji = "🍀" },
	Sale = { Label = "fish sale price", Emoji = "🐟" },
	Cash = { Label = "cash", Emoji = "💰" },
	School = { Label = "more rare schools", Emoji = "🔔" },
	Offline = { Label = "offline cash", Emoji = "🌙" },
}

-- Most each perk kind can add up to (the list below sums to exactly these).
TrophyConfig.Caps = { Bite = 0.12, Luck = 0.12, Sale = 0.12, Cash = 0.12, School = 0.25, Offline = 0.10 }
TrophyConfig.OfflineMaxHours = 4

-- Order = shelf order inside each tier row (bottom row Bronze, middle Silver, top Gold).
TrophyConfig.List = {
	-- BRONZE
	{ Id = "Catch50", Name = "First Fifty", Tier = 1, Stat = "Caught", Goal = 50, Perk = "Bite", Amount = 0.03, Figure = "Cup", Text = "Catch 50 fish" },
	{ Id = "PondAll", Name = "Pond Naturalist", Tier = 1, Stat = "WaterAll", Arg = "Pond", Goal = 8, Perk = "Luck", Amount = 0.05, Figure = "Fish", Text = "Find all 8 Pond fish" },
	{ Id = "Big5", Name = "Keeper", Tier = 1, Stat = "Biggest", Goal = 5, Perk = "Sale", Amount = 0.03, Figure = "Hook", Text = "Catch a 5 kg fish" },
	{ Id = "School1", Name = "School Spotter", Tier = 1, Stat = "Schools", Goal = 1, Perk = "School", Amount = 0.10, Figure = "Bell", Text = "Catch a fish in a rare school" },
	{ Id = "Reborn1", Name = "Second Wind", Tier = 1, Stat = "Rebirths", Goal = 1, Perk = "Cash", Amount = 0.04, Figure = "Star", Text = "Rebirth once" },
	{ Id = "Buys50", Name = "Busy Builder", Tier = 1, Stat = "Buys", Goal = 50, Perk = "Offline", Amount = 0.05, Figure = "Hammer", Text = "Buy 50 upgrades" },
	-- SILVER
	{ Id = "Catch500", Name = "Steady Reel", Tier = 2, Stat = "Caught", Goal = 500, Perk = "Bite", Amount = 0.04, Figure = "Cup", Text = "Catch 500 fish" },
	{ Id = "RiverAll", Name = "River Naturalist", Tier = 2, Stat = "WaterAll", Arg = "River", Goal = 8, Perk = "Luck", Amount = 0.07, Figure = "Fish", Text = "Find all 8 River fish" },
	{ Id = "Big15", Name = "Lunker", Tier = 2, Stat = "Biggest", Goal = 15, Perk = "Sale", Amount = 0.04, Figure = "Hook", Text = "Catch a 15 kg fish" },
	{ Id = "School10", Name = "School Chaser", Tier = 2, Stat = "Schools", Goal = 10, Perk = "School", Amount = 0.15, Figure = "Bell", Text = "Catch fish in 10 rare schools" },
	{ Id = "Night25", Name = "Night Owl", Tier = 2, Stat = "Night", Goal = 25, Perk = "Offline", Amount = 0.05, Figure = "Moon", Text = "Catch 25 night fish" },
	-- GOLD
	{ Id = "Catch2500", Name = "Golden Reel", Tier = 3, Stat = "Caught", Goal = 2500, Perk = "Bite", Amount = 0.05, Figure = "Cup", Text = "Catch 2,500 fish" },
	{ Id = "Big25", Name = "River Monster", Tier = 3, Stat = "Biggest", Goal = 25, Perk = "Sale", Amount = 0.05, Figure = "Hook", Text = "Catch a 25 kg fish" },
	{ Id = "Run10B", Name = "Big Haul", Tier = 3, Stat = "RunBest", Goal = 10_000_000_000, Perk = "Cash", Amount = 0.04, Figure = "Coins", Text = "Earn $10B in one run" },
	{ Id = "Reborn5", Name = "Old Salt", Tier = 3, Stat = "Rebirths", Goal = 5, Perk = "Cash", Amount = 0.04, Figure = "Star", Text = "Rebirth 5 times" },
} :: { Trophy }

TrophyConfig.ById = {} :: { [string]: Trophy }
for _, t in TrophyConfig.List do
	TrophyConfig.ById[t.Id] = t
end

-- How much of a trophy's stat the player has (from the save / the client snapshot: same field names).
function TrophyConfig.Have(d: any, t: Trophy): number
	local ts = if type(d.tstats) == "table" then d.tstats else {}
	if t.Stat == "Caught" then
		return tonumber(d.caught) or 0
	elseif t.Stat == "WaterAll" then
		local n = 0
		local index = if type(d.index) == "table" then d.index else {}
		for slot = 1, 8 do
			if index[(t.Arg :: string) .. "_" .. slot] then n += 1 end
		end
		return n
	elseif t.Stat == "Biggest" then
		return tonumber(d.biggest) or 0
	elseif t.Stat == "Schools" then
		return tonumber(ts.schools) or 0
	elseif t.Stat == "Night" then
		return tonumber(ts.night) or 0
	elseif t.Stat == "RunBest" then
		return math.max(tonumber(ts.bestRun) or 0, tonumber(d.runEarned) or 0)
	elseif t.Stat == "Rebirths" then
		return tonumber(d.rebirths) or 0
	elseif t.Stat == "Buys" then
		return tonumber(ts.buys) or 0
	end
	return 0
end

-- have, goal, fraction 0..1
function TrophyConfig.Progress(d: any, t: Trophy): (number, number, number)
	local have = TrophyConfig.Have(d, t)
	return have, t.Goal, math.clamp(have / t.Goal, 0, 1)
end

local function short(n: number): string
	if n >= 1000 then
		local SUF = { "", "K", "M", "B", "T", "Qa" }
		local i = 1
		while n >= 1000 and i < #SUF do
			n /= 1000
			i += 1
		end
		local s = if n >= 100 then string.format("%d", math.floor(n)) else string.gsub(string.format("%.1f", math.floor(n * 10) / 10), "%.0$", "")
		return s .. SUF[i]
	end
	return tostring(math.floor(n))
end

-- "123 / 500", "4.2 / 15 kg", "$1.2B / $10B"
function TrophyConfig.ProgressText(d: any, t: Trophy): string
	local have = TrophyConfig.Have(d, t)
	if t.Stat == "Biggest" then
		return string.format("%.1f / %d kg", math.min(have, t.Goal), t.Goal)
	elseif t.Stat == "RunBest" then
		return "$" .. short(math.min(have, t.Goal)) .. " / $" .. short(t.Goal)
	end
	return short(math.min(have, t.Goal)) .. " / " .. short(t.Goal)
end

-- "+3% faster bites"
function TrophyConfig.PerkText(t: Trophy): string
	local info = TrophyConfig.PerkInfo[t.Perk]
	return string.format("%s +%d%% %s", info.Emoji, math.floor(t.Amount * 100 + 0.5), info.Label)
end

-- Summed perk of the earned trophies (capped). `earned` = d.trophies.
function TrophyConfig.Perk(earned: any, kind: string): number
	if not TrophyConfig.Enabled or type(earned) ~= "table" then -- switched off: no perks, even for saves that earned some in tests
		return 0
	end
	local total = 0
	for id in earned do
		local t = TrophyConfig.ById[id]
		if t and t.Perk == kind then
			total += t.Amount
		end
	end
	return math.min(total, TrophyConfig.Caps[kind] or 0)
end

-- What all earned trophies are worth on money (Cash x Sale x bite throughput). Every trophy: x1.43.
function TrophyConfig.MoneyEquivalent(earned: any): number
	return (1 + TrophyConfig.Perk(earned, "Cash")) * (1 + TrophyConfig.Perk(earned, "Sale")) / (1 - TrophyConfig.Perk(earned, "Bite"))
end

-- The unearned trophy the player is closest to (highest fraction; ties: lower tier, then list order).
function TrophyConfig.NextClosest(d: any): Trophy?
	local earned = if type(d.trophies) == "table" then d.trophies else {}
	local best: Trophy? = nil
	local bestF = -1
	for _, t in TrophyConfig.List do
		if not earned[t.Id] then
			local _, _, f = TrophyConfig.Progress(d, t)
			if f > bestF + 1e-9 or (best and math.abs(f - bestF) <= 1e-9 and t.Tier < best.Tier) then
				best, bestF = t, f
			end
		end
	end
	return best
end

function TrophyConfig.Count(d: any): number
	local n = 0
	for id in (if type(d.trophies) == "table" then d.trophies else {}) do
		if TrophyConfig.ById[id] then n += 1 end
	end
	return n
end

return TrophyConfig
