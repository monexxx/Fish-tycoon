--!strict
-- FishLogic: pure helpers shared by server and client.
-- Fish keys look like "Pond_5" (water id + slot 1..8).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local FishLogic = {}

export type FishInfo = {
	Key: string,
	Water: GameConfig.WaterDef,
	WaterIndex: number,
	Slot: number,
	Def: GameConfig.FishDef,
	Tier: number,
	Rarity: GameConfig.Rarity,
}

local infoCache: { [string]: FishInfo } = {}

function FishLogic.Key(waterId: string, slot: number): string
	return waterId .. "_" .. tostring(slot)
end

-- Returns everything about a fish key, or nil if the key is invalid.
function FishLogic.Info(key: string): FishInfo?
	local cached = infoCache[key]
	if cached then
		return cached
	end
	if type(key) ~= "string" then
		return nil
	end
	local waterId, slotText = string.match(key, "^(%w+)_(%d+)$")
	if not waterId or not slotText then
		return nil
	end
	-- "Night_<n>": the glowing night fish (GameConfig.NightWater, not one of the 8 waters)
	local night = waterId == "Night"
	local water = if night then (GameConfig :: any).NightWater else GameConfig.WaterById[waterId]
	local slot = tonumber(slotText) :: number
	if not water or not water.Fish[slot] then
		return nil
	end
	local tier = if night then water.Fish[slot].Tier else GameConfig.SlotRarity[slot]
	local info: FishInfo = {
		Key = key,
		Water = water,
		WaterIndex = GameConfig.WaterIndex[waterId] or 1,
		Slot = slot,
		Def = water.Fish[slot],
		Tier = tier,
		Rarity = GameConfig.Rarities[tier],
	}
	infoCache[key] = info
	return info
end

-- Value of a fish before money multipliers (rebirth, 2x pass).
function FishLogic.BaseValue(key: string, weight: number): number
	local info = FishLogic.Info(key)
	if not info then
		return 0
	end
	local def = info.Def
	local span = math.max(def.MaxW - def.MinW, 1e-6)
	local t = math.clamp((weight - def.MinW) / span, 0, 1)
	local weightFactor = GameConfig.WeightValueMin + (GameConfig.WeightValueMax - GameConfig.WeightValueMin) * t
	local base = info.Water.BaseValue * info.Rarity.ValueMult * (if info.Water.Id == "Night" then 1 else GameConfig.SlotValueBonus[info.Slot])
	return math.max(1, math.floor(base * weightFactor + 0.5))
end

-- Money multiplier from rebirths and the 2x Money pass.
function FishLogic.MoneyMult(rebirths: number, hasDoubleMoney: boolean): number
	local mult = 1 + rebirths * GameConfig.Rebirth.MoneyBonusPerRebirth
	if hasDoubleMoney then
		mult *= GameConfig.DoubleMoneyMult
	end
	return mult
end

-- Chance (0..1) of each rarity tier with a given luck. Used for rolls and the UI.
function FishLogic.TierChances(luck: number): { number }
	local weights = {}
	local total = 0
	for tier, r in GameConfig.Rarities do
		local w = r.Weight * math.pow(math.max(luck, 1), (tier - 1) / GameConfig.LuckCurve)
		weights[tier] = w
		total += w
	end
	for tier = 1, #weights do
		weights[tier] /= total
	end
	return weights
end

-- Server: roll which fish slot (1..8) bites in a water.
function FishLogic.RollSlot(luck: number, rng: Random): number
	local chances = FishLogic.TierChances(luck)
	local roll = rng:NextNumber()
	local tier = #chances
	local acc = 0
	for t, c in chances do
		acc += c
		if roll <= acc then
			tier = t
			break
		end
	end
	-- pick one of the slots with that tier
	local slots = {}
	for slot, t in GameConfig.SlotRarity do
		if t == tier then
			table.insert(slots, slot)
		end
	end
	return slots[rng:NextInteger(1, #slots)]
end

-- Server: roll a weight (kg, 2 decimals). Heavy fish are rarer.
function FishLogic.RollWeight(def: GameConfig.FishDef, rng: Random): number
	local t = math.pow(rng:NextNumber(), GameConfig.WeightSkew)
	local w = def.MinW + (def.MaxW - def.MinW) * t
	return math.floor(w * 100 + 0.5) / 100
end

-- 1234 -> "1.23K", 5600000 -> "5.6M" ... up to Dc (1e33); 1e36 and up -> "1.23e36"
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
function FishLogic.Format(n: number): string
	if n ~= n then
		return "0"
	end
	n = math.floor(n)
	local negative = n < 0
	n = math.abs(n)
	if n < 1000 then
		return (negative and "-" or "") .. tostring(n)
	end
	if n >= 1e36 then -- past Decillion: scientific, e.g. 1.23e36
		if n == math.huge then
			return (negative and "-" or "") .. "∞"
		end
		local e = math.floor(math.log10(n))
		local m = math.floor(n / 10 ^ e * 100) / 100
		if m >= 10 then
			m, e = 1, e + 1
		end
		local mt = string.gsub(string.format("%.2f", m), "%.?0+$", "")
		return (negative and "-" or "") .. mt .. "e" .. e
	end
	local i = 1
	local v: number = n
	while v >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	local text
	if v >= 100 then
		text = string.format("%d", math.floor(v))
	elseif v >= 10 then
		text = string.format("%.1f", math.floor(v * 10) / 10)
	else
		text = string.format("%.2f", math.floor(v * 100) / 100)
	end
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "%.?0+$", "")
	end
	return (negative and "-" or "") .. text .. SUFFIXES[i]
end

function FishLogic.Money(n: number): string
	return "$" .. FishLogic.Format(n)
end

-- "0.42 kg" / "1,250 kg"
function FishLogic.FormatWeight(w: number): string
	if w >= 100 then
		return tostring(math.floor(w + 0.5)) .. " kg"
	elseif w >= 10 then
		return string.format("%.1f kg", w)
	end
	return string.format("%.2f kg", w)
end

return FishLogic
