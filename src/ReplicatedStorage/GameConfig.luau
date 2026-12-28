--!strict
-- GameConfig: every tunable number in [🎣] Fish Tycoon lives here.
-- Shared by server and client. Change values here, never in the scripts.

local GameConfig = {}

GameConfig.GameName = "[🎣] Fish Tycoon"
GameConfig.DataStoreName = "FishTycoon_v1"
GameConfig.LeaderboardMoneyStore = "FishTycoon_TopEarned_v1"
GameConfig.LeaderboardFishStore = "FishTycoon_BiggestFish_v1"

---------------------------------------------------------------------
-- RARITIES (index 1..6). Weight = base chance before luck.
---------------------------------------------------------------------
export type Rarity = {
	Name: string,
	Color: Color3,
	Weight: number, -- base roll weight
	ValueMult: number, -- value multiplier vs the water's base value
	FishSpeed: number, -- reel minigame: how fast the fish icon moves (bar heights / second)
	Jitter: number, -- reel minigame: seconds between fish direction changes
	Range: number, -- reel minigame: how far from the middle of the bar the fish may swim (0..0.45)
}

GameConfig.Rarities = {
	{ Name = "Common", Color = Color3.fromRGB(176, 180, 190), Weight = 60, ValueMult = 1, FishSpeed = 0.10, Jitter = 1.8, Range = 0.10 },
	{ Name = "Uncommon", Color = Color3.fromRGB(85, 214, 90), Weight = 25, ValueMult = 2.5, FishSpeed = 0.18, Jitter = 1.5, Range = 0.18 },
	{ Name = "Rare", Color = Color3.fromRGB(64, 156, 255), Weight = 10, ValueMult = 6, FishSpeed = 0.28, Jitter = 1.25, Range = 0.27 },
	{ Name = "Epic", Color = Color3.fromRGB(176, 92, 255), Weight = 3.5, ValueMult = 15, FishSpeed = 0.38, Jitter = 1.05, Range = 0.35 },
	{ Name = "Legendary", Color = Color3.fromRGB(255, 196, 40), Weight = 1.2, ValueMult = 40, FishSpeed = 0.50, Jitter = 0.9, Range = 0.41 },
	{ Name = "Mythic", Color = Color3.fromRGB(255, 60, 80), Weight = 0.3, ValueMult = 120, FishSpeed = 0.62, Jitter = 0.75, Range = 0.45 },
} :: { Rarity }

-- Luck raises the weight of rarity tier t (1..6) by luck^((t-1)/LuckCurve).
GameConfig.LuckCurve = 2.8

---------------------------------------------------------------------
-- WATERS: 8 fishing zones, each 8 real fish in rarity order C,C,U,U,R,E,L,M.
-- Shape picks the chunky model: Fish, Long, Eel, Flat, Round, Bill, Shark, Narwhal, Crab, Isopod, Angler
-- Size = model length in studs. MinW/MaxW = weight range in kg.
---------------------------------------------------------------------
export type FishDef = {
	Name: string,
	MinW: number,
	MaxW: number,
	Body: Color3,
	Accent: Color3,
	Shape: string,
	Size: number,
}
export type WaterDef = {
	Id: string,
	Name: string,
	Emoji: string,
	BaseValue: number, -- value of the first Common fish here (before weight/multipliers)
	WaterColor: Color3,
	Price: number, -- paid once at its "Chart" tycoon button on your plot (0 = open from the start)
	Rebirths: number?, -- rebirths needed before you can buy it
	LegacyGate: string?, -- old plot gate button id: saves that bought it keep this water
	Fish: { FishDef },
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function F(name: string, minW: number, maxW: number, body: Color3, accent: Color3, shape: string?, size: number?): FishDef
	return { Name = name, MinW = minW, MaxW = maxW, Body = body, Accent = accent, Shape = shape or "Fish", Size = size or 2 }
end

GameConfig.Waters = {
	{
		Id = "Pond", Name = "Pond", Emoji = "🪷", BaseValue = 5, WaterColor = rgb(60, 170, 230), Price = 0,
		Fish = {
			F("Bluegill", 0.1, 0.6, rgb(70, 130, 170), rgb(255, 160, 60), "Fish", 1.6),
			F("Goldfish", 0.05, 0.4, rgb(255, 140, 30), rgb(255, 220, 120), "Fish", 1.4),
			F("Pumpkinseed", 0.1, 0.5, rgb(120, 150, 80), rgb(255, 120, 40), "Fish", 1.6),
			F("Common Carp", 1, 12, rgb(180, 140, 70), rgb(120, 90, 40), "Fish", 2.6),
			F("Koi", 1, 10, rgb(250, 250, 245), rgb(235, 60, 40), "Fish", 2.4),
			F("Largemouth Bass", 0.5, 5, rgb(90, 140, 60), rgb(40, 70, 30), "Fish", 2.4),
			F("Golden Tench", 0.5, 4, rgb(255, 200, 40), rgb(230, 130, 20), "Fish", 2.2),
			F("Albino Catfish", 2, 20, rgb(255, 225, 225), rgb(255, 150, 170), "Long", 3),
		},
	},
	{
		Id = "River", Name = "River", Emoji = "🏞️", BaseValue = 20, WaterColor = rgb(70, 165, 200), Price = 1_500, LegacyGate = "RiverGate",
		Fish = {
			F("Brown Trout", 0.5, 8, rgb(150, 110, 60), rgb(200, 60, 50), "Fish", 2.2),
			F("Chub", 0.3, 4, rgb(170, 170, 150), rgb(220, 120, 80), "Fish", 2),
			F("Rainbow Trout", 0.5, 9, rgb(150, 170, 150), rgb(255, 110, 150), "Fish", 2.4),
			F("Grayling", 0.3, 3, rgb(140, 150, 170), rgb(170, 90, 200), "Fish", 2),
			F("Zander", 1, 12, rgb(150, 160, 130), rgb(60, 70, 60), "Long", 2.8),
			F("Northern Pike", 2, 20, rgb(90, 130, 70), rgb(220, 220, 150), "Long", 3.4),
			F("Atlantic Salmon", 3, 30, rgb(190, 200, 215), rgb(255, 140, 120), "Fish", 3.2),
			F("Golden Trout", 0.3, 4, rgb(255, 200, 50), rgb(255, 80, 60), "Fish", 2.2),
		},
	},
	{
		Id = "Lake", Name = "Lake", Emoji = "⛰️", BaseValue = 80, WaterColor = rgb(50, 140, 200), Price = 8_000, LegacyGate = "LakeGate",
		Fish = {
			F("Yellow Perch", 0.1, 1.5, rgb(230, 200, 60), rgb(60, 80, 40), "Fish", 1.8),
			F("Crappie", 0.2, 2, rgb(190, 200, 170), rgb(70, 80, 70), "Fish", 1.8),
			F("Walleye", 0.5, 8, rgb(200, 170, 90), rgb(240, 240, 220), "Long", 2.6),
			F("Smallmouth Bass", 0.5, 5, rgb(160, 130, 70), rgb(90, 60, 30), "Fish", 2.3),
			F("Lake Sturgeon", 10, 120, rgb(110, 110, 100), rgb(200, 190, 170), "Long", 4),
			F("Muskellunge", 5, 30, rgb(160, 170, 110), rgb(90, 100, 60), "Long", 3.6),
			F("Alligator Gar", 20, 130, rgb(110, 120, 80), rgb(60, 60, 40), "Bill", 4.4),
			F("Paddlefish", 10, 70, rgb(110, 130, 150), rgb(200, 210, 220), "Bill", 4),
		},
	},
	{
		Id = "Reef", Name = "Coral Reef", Emoji = "🪸", BaseValue = 320, WaterColor = rgb(40, 210, 220), Price = 40_000, LegacyGate = "ReefGate",
		Fish = {
			F("Clownfish", 0.05, 0.3, rgb(255, 120, 20), rgb(255, 255, 255), "Fish", 1.3),
			F("Blue Tang", 0.2, 0.6, rgb(30, 90, 230), rgb(255, 220, 40), "Fish", 1.6),
			F("Parrotfish", 1, 9, rgb(60, 200, 170), rgb(255, 110, 180), "Fish", 2.6),
			F("Lionfish", 0.3, 1.4, rgb(230, 80, 60), rgb(255, 240, 230), "Fish", 2),
			F("Pufferfish", 0.3, 3, rgb(230, 210, 130), rgb(120, 100, 60), "Round", 1.8),
			F("Moorish Idol", 0.1, 0.6, rgb(255, 230, 60), rgb(30, 30, 30), "Fish", 1.8),
			F("Mandarin Fish", 0.02, 0.1, rgb(40, 130, 255), rgb(255, 120, 30), "Fish", 1.4),
			F("Napoleon Wrasse", 20, 190, rgb(40, 160, 170), rgb(90, 220, 140), "Fish", 4.2),
		},
	},
	{
		Id = "Amazon", Name = "Amazon", Emoji = "🌴", BaseValue = 1280, WaterColor = rgb(120, 150, 80), Price = 175_000, LegacyGate = "AmazonGate",
		Fish = {
			F("Piranha", 0.3, 3, rgb(140, 150, 160), rgb(230, 50, 40), "Fish", 1.6),
			F("Oscar", 0.5, 1.6, rgb(60, 60, 60), rgb(255, 120, 30), "Fish", 1.8),
			F("Peacock Bass", 1, 12, rgb(220, 200, 60), rgb(40, 110, 60), "Fish", 2.6),
			F("Arowana", 1, 6, rgb(200, 210, 210), rgb(255, 170, 60), "Long", 3),
			F("Electric Eel", 5, 20, rgb(60, 60, 70), rgb(255, 240, 60), "Eel", 4),
			F("Redtail Catfish", 10, 50, rgb(60, 60, 70), rgb(240, 70, 40), "Long", 3.6),
			F("Arapaima", 50, 200, rgb(90, 110, 90), rgb(220, 60, 50), "Long", 4.6),
			F("Tambaqui", 5, 40, rgb(70, 70, 60), rgb(200, 180, 60), "Fish", 3.2),
		},
	},
	{
		Id = "Ocean", Name = "Ocean", Emoji = "🌊", BaseValue = 5120, WaterColor = rgb(25, 110, 210), Price = 800_000, LegacyGate = "OceanGate",
		Fish = {
			F("Mackerel", 0.3, 2, rgb(60, 120, 120), rgb(220, 230, 240), "Fish", 2),
			F("Sardine", 0.05, 0.2, rgb(150, 180, 200), rgb(70, 110, 160), "Fish", 1.3),
			F("Mahi-Mahi", 5, 35, rgb(60, 200, 120), rgb(255, 220, 40), "Fish", 3.4),
			F("Barracuda", 3, 40, rgb(170, 180, 190), rgb(60, 70, 80), "Long", 3.6),
			F("Yellowfin Tuna", 20, 180, rgb(40, 60, 120), rgb(255, 220, 40), "Fish", 3.8),
			F("Swordfish", 50, 600, rgb(60, 70, 110), rgb(200, 200, 210), "Bill", 4.6),
			F("Blue Marlin", 100, 800, rgb(30, 70, 170), rgb(120, 200, 255), "Bill", 5),
			F("Great White Shark", 500, 2000, rgb(120, 130, 145), rgb(245, 245, 245), "Shark", 5.5),
		},
	},
	{
		Id = "Arctic", Name = "Arctic", Emoji = "🧊", BaseValue = 20480, WaterColor = rgb(120, 200, 235), Price = 3_500_000, LegacyGate = "ArcticGate",
		Fish = {
			F("Arctic Char", 1, 12, rgb(120, 130, 110), rgb(255, 120, 80), "Fish", 2.4),
			F("Cod", 2, 40, rgb(170, 150, 110), rgb(230, 230, 210), "Fish", 3),
			F("Halibut", 10, 200, rgb(110, 100, 80), rgb(240, 240, 235), "Flat", 3.4),
			F("Atlantic Wolffish", 3, 20, rgb(110, 120, 140), rgb(60, 60, 80), "Long", 3.2),
			F("Snow Crab", 0.5, 1.5, rgb(240, 120, 70), rgb(255, 230, 200), "Crab", 2),
			F("Beluga Sturgeon", 100, 1000, rgb(140, 150, 160), rgb(230, 230, 235), "Long", 5),
			F("Greenland Shark", 200, 1000, rgb(90, 95, 100), rgb(60, 60, 65), "Shark", 5.2),
			F("Narwhal", 800, 1600, rgb(170, 180, 190), rgb(250, 250, 240), "Narwhal", 5.5),
		},
	},
	{
		Id = "DeepSea", Name = "Deep Sea", Emoji = "🌌", BaseValue = 81920, WaterColor = rgb(40, 40, 110), Price = 15_000_000, LegacyGate = "DeepSeaGate",
		Fish = {
			F("Hatchetfish", 0.01, 0.1, rgb(200, 210, 230), rgb(120, 220, 255), "Fish", 1.3),
			F("Viperfish", 0.05, 0.3, rgb(40, 50, 80), rgb(120, 255, 230), "Long", 2.2),
			F("Anglerfish", 1, 20, rgb(60, 50, 60), rgb(255, 250, 150), "Angler", 2.6),
			F("Fangtooth", 0.05, 0.4, rgb(70, 40, 40), rgb(255, 255, 255), "Fish", 1.6),
			F("Gulper Eel", 0.5, 3, rgb(30, 30, 40), rgb(255, 80, 160), "Eel", 3.6),
			F("Giant Isopod", 0.5, 2, rgb(200, 190, 170), rgb(150, 140, 120), "Isopod", 2.2),
			F("Oarfish", 50, 300, rgb(220, 225, 235), rgb(255, 60, 70), "Eel", 6),
			F("Coelacanth", 30, 90, rgb(50, 70, 110), rgb(230, 230, 240), "Fish", 3.8),
		},
	},
	-- REBIRTH WATERS: their Chart buttons only show up after enough rebirths
	{
		Id = "Lagoon", Name = "Mystic Lagoon", Emoji = "🔮", BaseValue = 330_000, WaterColor = rgb(120, 80, 220), Price = 25_000_000, Rebirths = 1, LegacyGate = "LagoonGate",
		Fish = {
			F("Glimmer Minnow", 0.05, 0.3, rgb(190, 170, 255), rgb(120, 255, 240), "Fish", 1.4),
			F("Fairy Guppy", 0.02, 0.2, rgb(255, 160, 230), rgb(160, 255, 255), "Fish", 1.3),
			F("Moonscale Perch", 0.2, 2, rgb(205, 215, 255), rgb(140, 120, 255), "Fish", 1.9),
			F("Wisp Eel", 0.5, 4, rgb(170, 240, 255), rgb(255, 255, 255), "Eel", 3.2),
			F("Runic Koi", 2, 14, rgb(240, 230, 255), rgb(150, 60, 255), "Fish", 2.6),
			F("Unicorn Ray", 10, 80, rgb(255, 200, 240), rgb(140, 220, 255), "Flat", 3.4),
			F("Prism Gar", 20, 120, rgb(150, 255, 230), rgb(255, 120, 220), "Bill", 4.4),
			F("Lagoon Serpent", 80, 400, rgb(80, 60, 170), rgb(120, 255, 220), "Eel", 6.5),
		},
	},
	{
		Id = "Volcano", Name = "Volcano Vents", Emoji = "🌋", BaseValue = 1_310_000, WaterColor = rgb(230, 80, 30), Price = 120_000_000, Rebirths = 3, LegacyGate = "VolcanoGate",
		Fish = {
			F("Ember Tetra", 0.02, 0.2, rgb(255, 120, 40), rgb(255, 230, 90), "Fish", 1.3),
			F("Ash Carp", 1, 10, rgb(90, 85, 85), rgb(255, 110, 40), "Fish", 2.4),
			F("Cinder Crab", 0.5, 5, rgb(60, 50, 50), rgb(255, 90, 30), "Crab", 2),
			F("Magma Puffer", 0.5, 4, rgb(255, 90, 30), rgb(60, 40, 40), "Round", 1.8),
			F("Obsidian Gar", 10, 90, rgb(30, 25, 35), rgb(255, 120, 30), "Bill", 4.2),
			F("Lava Eel", 2, 15, rgb(255, 70, 20), rgb(255, 220, 60), "Eel", 4),
			F("Phoenix Fish", 5, 40, rgb(255, 140, 30), rgb(255, 240, 120), "Fish", 3.4),
			F("Magma Leviathan", 300, 1500, rgb(60, 30, 30), rgb(255, 100, 20), "Shark", 7),
		},
	},
	{
		Id = "Sky", Name = "Sky Lake", Emoji = "☁️", BaseValue = 5_240_000, WaterColor = rgb(150, 210, 255), Price = 500_000_000, Rebirths = 5, LegacyGate = "SkyGate",
		Fish = {
			F("Cloud Minnow", 0.02, 0.2, rgb(250, 250, 255), rgb(180, 220, 255), "Fish", 1.3),
			F("Breeze Trout", 0.5, 6, rgb(200, 230, 255), rgb(255, 200, 230), "Fish", 2.2),
			F("Feather Fin", 0.3, 3, rgb(255, 245, 220), rgb(255, 180, 80), "Fish", 2),
			F("Storm Ray", 20, 150, rgb(90, 100, 130), rgb(255, 240, 90), "Flat", 3.8),
			F("Thunder Pike", 5, 40, rgb(110, 120, 170), rgb(255, 245, 120), "Long", 3.6),
			F("Rainbow Marlin", 60, 400, rgb(120, 180, 255), rgb(255, 120, 180), "Bill", 5),
			F("Sky Whale", 800, 4000, rgb(170, 200, 240), rgb(255, 255, 255), "Shark", 8),
			F("Aurora Dragonfish", 20, 200, rgb(120, 255, 200), rgb(200, 120, 255), "Eel", 6),
		},
	},
	{
		Id = "Cosmic", Name = "Cosmic Sea", Emoji = "🪐", BaseValue = 20_970_000, WaterColor = rgb(40, 20, 90), Price = 3_000_000_000, Rebirths = 10, LegacyGate = "CosmicGate",
		Fish = {
			F("Star Guppy", 0.02, 0.2, rgb(255, 240, 150), rgb(255, 255, 255), "Fish", 1.3),
			F("Nebula Tetra", 0.05, 0.4, rgb(180, 90, 255), rgb(90, 200, 255), "Fish", 1.5),
			F("Comet Eel", 1, 10, rgb(140, 220, 255), rgb(255, 255, 255), "Eel", 3.6),
			F("Meteor Puffer", 1, 8, rgb(120, 90, 80), rgb(255, 150, 50), "Round", 2),
			F("Galaxy Angler", 5, 50, rgb(40, 20, 80), rgb(255, 120, 255), "Angler", 3),
			F("Black Hole Shark", 200, 1200, rgb(15, 10, 25), rgb(170, 80, 255), "Shark", 6.5),
			F("Void Narwhal", 300, 1600, rgb(50, 30, 90), rgb(230, 220, 255), "Narwhal", 6),
			F("Celestial Leviathan", 1000, 6000, rgb(30, 40, 120), rgb(255, 230, 140), "Eel", 8),
		},
	},
} :: { WaterDef }

-- Rarity tier of each fish slot (1..8) inside a water
GameConfig.SlotRarity = { 1, 1, 2, 2, 3, 4, 5, 6 }
-- The second fish of a pair is worth a bit more than the first
GameConfig.SlotValueBonus = { 1, 1.3, 1, 1.3, 1, 1, 1, 1 }
-- A fish's weight scales its value between these two factors (lightest .. heaviest)
GameConfig.WeightValueMin = 0.7
GameConfig.WeightValueMax = 1.3
-- Weight roll curve: higher = heavy fish are rarer
GameConfig.WeightSkew = 1.8

---------------------------------------------------------------------
-- RODS. Luck = rarity weight multiplier, Speed = bite time multiplier (lower = faster),
-- Control = size of the green zone as a fraction of the reel bar.
---------------------------------------------------------------------
export type RodDef = {
	Id: string,
	Name: string,
	Price: number,
	Luck: number,
	Speed: number,
	Control: number,
	Color: Color3,
	Tip: Color3,
}

GameConfig.Rods = {
	{ Id = "Broken", Name = "Broken Wooden Rod", Price = 0, Luck = 1, Speed = 1.0, Control = 0.26, Color = rgb(120, 85, 55), Tip = rgb(90, 60, 40) },
	{ Id = "Wooden", Name = "Wooden Rod", Price = 250, Luck = 1.35, Speed = 0.94, Control = 0.28, Color = rgb(170, 120, 70), Tip = rgb(230, 60, 50) },
	{ Id = "Bamboo", Name = "Bamboo Rod", Price = 1_500, Luck = 1.75, Speed = 0.88, Control = 0.31, Color = rgb(190, 200, 90), Tip = rgb(90, 140, 50) },
	{ Id = "Fiberglass", Name = "Fiberglass Rod", Price = 8_000, Luck = 2.35, Speed = 0.82, Control = 0.34, Color = rgb(240, 240, 240), Tip = rgb(40, 140, 255) },
	{ Id = "Carbon", Name = "Carbon Rod", Price = 40_000, Luck = 3, Speed = 0.76, Control = 0.37, Color = rgb(45, 45, 50), Tip = rgb(255, 60, 60) },
	{ Id = "Fly", Name = "Fly Rod", Price = 200_000, Luck = 4, Speed = 0.7, Control = 0.40, Color = rgb(60, 150, 90), Tip = rgb(255, 200, 40) },
	{ Id = "DeepSea", Name = "Deep Sea Rod", Price = 1_000_000, Luck = 6, Speed = 0.62, Control = 0.44, Color = rgb(30, 60, 140), Tip = rgb(120, 230, 255) },
	{ Id = "Golden", Name = "Golden Rod", Price = 5_000_000, Luck = 10, Speed = 0.5, Control = 0.50, Color = rgb(255, 200, 40), Tip = rgb(255, 250, 200) },
	-- Rebirth rods (their buttons appear after enough rebirths)
	{ Id = "Trident", Name = "Sea King's Trident", Price = 7_500_000, Luck = 14, Speed = 0.46, Control = 0.53, Color = rgb(40, 200, 190), Tip = rgb(255, 220, 90), Rebirths = 1 },
	{ Id = "Volcanic", Name = "Volcanic Rod", Price = 40_000_000, Luck = 20, Speed = 0.42, Control = 0.56, Color = rgb(40, 30, 30), Tip = rgb(255, 110, 30), Rebirths = 3 },
	{ Id = "Celestial", Name = "Celestial Rod", Price = 250_000_000, Luck = 30, Speed = 0.38, Control = 0.6, Color = rgb(240, 245, 255), Tip = rgb(150, 220, 255), Rebirths = 5 },
	{ Id = "Cosmic", Name = "Cosmic Rod", Price = 1_500_000_000, Luck = 50, Speed = 0.33, Control = 0.64, Color = rgb(40, 20, 90), Tip = rgb(255, 120, 255), Rebirths = 10 },
} :: { RodDef }

---------------------------------------------------------------------
-- FISHING
---------------------------------------------------------------------
GameConfig.Fishing = {
	BiteMin = 2, -- seconds (before rod speed / bait)
	BiteMax = 8,
	CastRange = 34, -- max studs from the player to the bobber
	NearWater = 10, -- you must stand this close to the water to cast
	MinCastDistance = 6,
	CastCooldown = 0.8,
	ReelStartMeter = 0.35, -- catch meter starts here (0..1)
	ReelFillRate = 0.4, -- meter per second while the fish is in the green zone
	ReelDrainRate = 0.12, -- meter per second while it is outside
	ReelRise = 2.0, -- green zone acceleration while holding
	ReelGravity = 1.6, -- green zone acceleration while released
	ReelMaxZoneSpeed = 1.1, -- green zone top speed (bar heights / second)
	ReelMinSeconds = 1.3, -- server: a reel can't be finished faster than this (anti-exploit)
	ReelMaxSeconds = 60, -- server: the session expires after this
	BiteReactSeconds = 0.6, -- "!" shows this long before the reel game starts
	AutoReelSeconds = 3.5, -- Auto Fish gamepass: how long an auto reel takes
	BaitBucketSpeed = 0.87, -- bite time multiplier with the Bait Bucket (+15% bite speed)
	RowboatLuck = 1.25, -- luck multiplier while sitting in your rowboat
	StartBackpack = 10,
	CoolerBackpack = 25,
}

--------------------------------------------------------------------------------------------------------------------------------
-- TYCOON BUTTONS: the Shack Rebuild tycoon (pirates burned grandpa's shack).
-- Tier 0 Burnt Shack -> 1 Grandpa's Shack -> 2 Fisher's Cabin -> 3 Beach House -> 4 Modern Villa -> 5 Sea Mansion
-- Every unbought button of the current tier is on the plot at once. Core buttons (house + dock)
-- show first; the tier's extras appear once its core is built. When every (non-rebirth) button
-- of a tier is bought, the next tier opens.
-- Kind: "Piece" builds a model, "Rod" gives a rod, "Boat" builds a mooring,
-- "Water" unlocks a fishing water on your Sea Map (name, cost and text come from the water).
-- Replaces: pieces whose models are removed when this one is built (house upgrades).
---------------------------------------------------------------------
export type ButtonDef = {
	Id: string,
	Name: string,
	Cost: number,
	Desc: string,
	Kind: string, -- "Piece" | "Rod" | "Boat" | "Water"
	Water: string?, -- Kind "Water": the GameConfig.Waters id this button unlocks
	Tier: number,
	Core: boolean?, -- house / dock button: shown before the tier's extras
	Replaces: { string }?,
	Rod: string?,
	Boat: string?,
	Rebirths: number?, -- only shows up after this many rebirths (never needed to finish a tier)
	Hidden: boolean?, -- not modelled yet: no pad, never needed, builds nothing (id stays valid in old saves)
}

GameConfig.Tiers = {
	{ Tier = 0, Name = "Burnt Shack", House = nil },
	{ Tier = 1, Name = "Grandpa's Shack", House = "Kit_WallFront" },
	{ Tier = 2, Name = "Fisher's Gear", House = "Cabin" },
	{ Tier = 3, Name = "Angler's Gear", House = "BeachHouse" },
	{ Tier = 4, Name = "Pro Gear", House = "Villa" },
	{ Tier = 5, Name = "Master Gear", House = "Mansion" },
} :: { { Tier: number, Name: string, House: string? } }
GameConfig.MaxTier = 5
-- Pieces on a fresh plot before any button is bought (removed by a button's Replaces)
-- (SeaMap = the travel board by your dock; it is never replaced)
GameConfig.StartPieces = { "BurntRuins", "SeaMap" }

-- Shack kit: one button per piece (Id = TycoonBuilder builder id), in build order. { id, name, desc, cost, core }
-- Costs: $10, then x1.17 per step (whole kit ~$4.7K). Structure is Core; decor is not.
local KIT_BUTTONS: { { string | number | boolean } } = {
	{ "Kit_Deck", "Workshop Floor", "Build the processing floor", 0, true },
	{ "Kit_Pier", "Marina", "Build your fishing docks", 0, true },
	{ "Kit_Stairs", "Dock Steps", "Steps down to the beach", 0, true },
	{ "Kit_WallFront", "Front Wall", "The front wall", 16, true },
	{ "Kit_WallBack", "Dock Wall", "The wall facing the fishing pier", 19, true },
	{ "Kit_WallLeft", "Left Wall", "The left wall", 22, true },
	{ "Kit_WallRight", "Right Wall", "The right wall", 26, true },
	{ "Kit_Door", "Double Doors", "Open the plaza and pier entrances", 30, true },
	{ "Kit_Window1", "Window 1", "A window", 35, true },
	{ "Kit_Window2", "Window 2", "A window", 41, true },
	{ "Kit_Window3", "Window 3", "A window", 48, true },
	{ "Kit_Window4", "Window 4", "A window", 56, true },
	{ "Kit_Gable", "Gable", "The front gable", 66, true },
	{ "Kit_RoofLeft", "Roof (left)", "The left roof", 77, true },
	{ "Kit_RoofRight", "Roof (right)", "The right roof", 90, true },
	{ "Kit_PorchRoof", "Porch Roof", "Shade for the porch", 105, false },
	{ "Kit_Chimney", "Chimney", "A stone chimney", 125, false },
	{ "Kit_Railings", "Rope Railings", "Rope railings around the deck", 145, false },
	{ "Kit_Lanterns", "Lanterns", "Cosy hanging lanterns", 170, false },
	{ "Kit_FishSign", "Fish Sign", "The blue fish sign", 195, false },
	{ "Kit_Counter", "Packing Station", "Pack fish for +20% value", 230, false },
	{ "Kit_Shelf", "Storage Shelf", "Double queue to 60", 270, false },
	{ "Kit_Rug", "Rug", "A warm rug", 315, false },
	{ "Kit_ShipWheel", "Chart Wheel", "Open Sea Map indoors", 370, false },
	{ "Kit_Barrels", "Barrels", "Barrels and crates", 435, false },
	{ "Kit_PierRailings", "Pier Railings", "Railings along the pier", 505, false },
	{ "Kit_PierLights", "Pier Lights", "Lights along the pier", 595, false },
	{ "Kit_LifeRing", "Life Ring", "A life ring on the pier", 695, false },
}
local SHACK: { string } = {}
local KIT_BUTTON_DEFS: { any } = {}
for _, k in KIT_BUTTONS do
	-- the Cabin replaces the house pieces but the pier (and its railings / lights / life ring) stays
	if not string.find(k[1] :: string, "Pier") and k[1] ~= "Kit_LifeRing" then
		table.insert(SHACK, k[1] :: string)
	end
	table.insert(KIT_BUTTON_DEFS, { Id = k[1], Name = k[2], Cost = k[4], Desc = k[3], Kind = "Piece", Tier = 1, Core = k[5] == true })
end
-- Old saves: retired button id -> the kit pieces it now stands for (Data.reconcile applies this)
GameConfig.LegacyButtons = {
	ShackFloor = { "Kit_Deck", "Kit_Stairs" },
	ShackWalls = { "Kit_WallFront", "Kit_WallBack", "Kit_WallLeft", "Kit_WallRight", "Kit_Door", "Kit_Window1", "Kit_Window2", "Kit_Window3", "Kit_Window4" },
	ShackRoof = { "Kit_Gable", "Kit_RoofLeft", "Kit_RoofRight", "Kit_PorchRoof", "Kit_Chimney" },
	DockPlanks = { "Kit_Pier", "Kit_PierRailings" },
} :: { [string]: { string } }
GameConfig.Buttons = {
	-- Tier 0: Burnt Shack
	{ Id = "ClearDebris", Name = "Clear the Debris", Cost = 0, Desc = "Clear the burnt ruins of grandpa's shack", Kind = "Piece", Tier = 0, Core = true, Replaces = { "BurntRuins" } },
	{ Id = "SellStand", Name = "Fish Conveyor", Cost = 0, Desc = "Load fish at the pier end to sell", Kind = "Piece", Tier = 0, Core = true },
	{ Id = "Rod_Wooden", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Wooden", Tier = 0 },
	-- Tier 1: Grandpa's Shack
	{ Id = "BaitBucket", Name = "Bait Bucket", Cost = 250, Desc = "+15% bite speed", Kind = "Piece", Tier = 1 },
	{ Id = "RodRack", Name = "Rod Rack", Cost = 400, Desc = "Shows off every rod you own", Kind = "Piece", Tier = 1 },
	{ Id = "Lantern", Name = "Lantern", Cost = 700, Desc = "A cosy light by the shack", Kind = "Piece", Tier = 1 },
	{ Id = "Rod_Bamboo", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Bamboo", Tier = 1 },
	{ Id = "Chart_River", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "River", Tier = 1 },
	-- Tier 2: Fisher's Cabin
	{ Id = "Cabin", Name = "Fisher's Cabin", Cost = 6_500, Desc = "Replace the shack with a cabin", Kind = "Piece", Tier = 2, Core = true, Replaces = SHACK },
	{ Id = "FishCooler", Name = "Fish Cooler", Cost = 7_500, Desc = "Backpack holds 25 fish", Kind = "Piece", Tier = 2 },
	{ Id = "SmallAquarium", Name = "Small Aquarium", Cost = 9_000, Desc = "Show off 3 fish. Earns cash!", Kind = "Piece", Tier = 2 },
	{ Id = "CabinPorch", Name = "Cabin Porch", Cost = 11_000, Desc = "A porch for the cabin", Kind = "Piece", Tier = 2 },
	{ Id = "Fence", Name = "Fence", Cost = 13_500, Desc = "A fence around your plot", Kind = "Piece", Tier = 2 },
	{ Id = "Rod_Fiberglass", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Fiberglass", Tier = 2 },
	{ Id = "Chart_Lake", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Lake", Tier = 2 },
	{ Id = "Rowboat", Name = "Rowboat", Cost = 20_000, Desc = "Drive it! +25% luck fishing from it", Kind = "Boat", Boat = "Rowboat", Tier = 2 },
	-- Tier 3: Beach House
	{ Id = "BeachHouse", Name = "Beach House", Cost = 25_000, Desc = "Replace the cabin with a beach house", Kind = "Piece", Tier = 3, Core = true, Replaces = { "Cabin", "CabinPorch" } },
	{ Id = "BigAquarium", Name = "Big Aquarium", Cost = 32_000, Desc = "Show off 8 more fish", Kind = "Piece", Tier = 3 },
	{ Id = "SunDeck", Name = "Sun Deck", Cost = 40_000, Desc = "A deck in front of the house", Kind = "Piece", Tier = 3 },
	{ Id = "Rod_Carbon", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Carbon", Tier = 3 },
	{ Id = "LoungeChairs", Name = "Lounge Chairs", Cost = 70_000, Desc = "Relax in the sun", Kind = "Piece", Tier = 3 },
	{ Id = "StringLights", Name = "String Lights", Cost = 100_000, Desc = "Party lights over the path", Kind = "Piece", Tier = 3 },
	{ Id = "Rod_Fly", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Fly", Tier = 3 },
	{ Id = "Chart_Reef", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Reef", Tier = 3 },
	{ Id = "Speedboat", Name = "Speedboat", Cost = 300_000, Desc = "Super fast! +40% luck fishing from it", Kind = "Boat", Boat = "Speedboat", Replaces = {"Rowboat"}, Tier = 3 },
	-- Tier 4: Modern Villa
	{ Id = "Villa", Name = "Modern Villa", Cost = 380_000, Desc = "Replace the beach house with a villa", Kind = "Piece", Tier = 4, Core = true, Replaces = { "BeachHouse" } },
	{ Id = "GiantAquarium", Name = "Giant Aquarium Tower", Cost = 460_000, Desc = "Show off 20 more fish", Kind = "Piece", Tier = 4 },
	{ Id = "InfinityPool", Name = "Infinity Pool", Cost = 550_000, Desc = "A pool with a sea view", Kind = "Piece", Tier = 4 },
	{ Id = "PalmGarden", Name = "Palm Garden", Cost = 750_000, Desc = "Tropical palms", Kind = "Piece", Tier = 4 },
	{ Id = "Rod_DeepSea", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "DeepSea", Tier = 4 },
	{ Id = "Chart_Amazon", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Amazon", Tier = 4 },
	{ Id = "Chart_Ocean", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Ocean", Tier = 4 },
	{ Id = "Trawler", Name = "Fishing Trawler", Cost = 2_000_000, Desc = "Big boat for friends. +75% luck on it", Kind = "Boat", Boat = "Trawler", Replaces = {"Rowboat","Speedboat"}, Tier = 4 },
	{ Id = "Rod_Trident", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Trident", Tier = 4, Rebirths = 1 },
	{ Id = "CrystalAquarium", Name = "Crystal Aquarium", Cost = 8_000_000, Desc = "Show off 12 more fish. Earns cash!", Kind = "Piece", Tier = 4, Rebirths = 1 },
	-- Tier 5: Sea Mansion
	{ Id = "Mansion", Name = "Sea Mansion", Cost = 3_000_000, Desc = "Replace the villa with a mansion", Kind = "Piece", Tier = 5, Core = true, Replaces = { "Villa" } },
	{ Id = "GrandDock", Name = "Grand Dock", Cost = 4_000_000, Desc = "A grand dock fit for a mansion", Kind = "Piece", Tier = 5, Core = true },
	{ Id = "Rod_Golden", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Golden", Tier = 5 },
	{ Id = "Chart_Arctic", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Arctic", Tier = 5 },
	{ Id = "Chart_DeepSea", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "DeepSea", Tier = 5 },
	{ Id = "Fountain", Name = "Fountain", Cost = 9_000_000, Desc = "A splashy fountain", Kind = "Piece", Tier = 5 },
	{ Id = "MansionGate", Name = "Mansion Gate", Cost = 16_000_000, Desc = "A grand entrance gate", Kind = "Piece", Tier = 5 },
	{ Id = "Lighthouse", Name = "Lighthouse", Cost = 35_000_000, Desc = "Finish the Sea Mansion. Unlocks Rebirth!", Kind = "Piece", Tier = 5 },
	{ Id = "Rod_Volcanic", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Volcanic", Tier = 5, Rebirths = 3 },
	{ Id = "Rod_Celestial", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Celestial", Tier = 5, Rebirths = 5 },
	{ Id = "Rod_Cosmic", Name = "", Cost = 0, Desc = "", Kind = "Rod", Rod = "Cosmic", Tier = 5, Rebirths = 10 },
	{ Id = "Chart_Lagoon", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Lagoon", Tier = 5, Rebirths = 1 },
	{ Id = "Chart_Volcano", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Volcano", Tier = 5, Rebirths = 3 },
	{ Id = "Chart_Sky", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Sky", Tier = 5, Rebirths = 5 },
	{ Id = "Chart_Cosmic", Name = "", Cost = 0, Desc = "", Kind = "Water", Water = "Cosmic", Tier = 5, Rebirths = 10 },
} :: { ButtonDef }
-- the shack kit buttons go right after ClearDebris + Rod_Wooden, in build order
for i, def in KIT_BUTTON_DEFS do
	table.insert(GameConfig.Buttons, 3 + i, def :: ButtonDef)
end

-- Owner order (14 Dec): only Blender-made pieces stay. These plain-box upgrades are hidden until they are modelled.
local HIDDEN_IDS = {
	"Kit_LifeRing", -- Retired. Preserve existing purchase records.
	"Cabin", "FishCooler", "SmallAquarium", "CabinPorch", "Fence", "BeachHouse", "BigAquarium", "SunDeck", "LoungeChairs",
	"StringLights", "Villa", "GiantAquarium", "InfinityPool", "PalmGarden", "CrystalAquarium", "Mansion", "GrandDock",
	"Fountain", "MansionGate", "Lighthouse", "BaitBucket", "RodRack", "Lantern",
}
for _, hid in HIDDEN_IDS do
	for _, btn in GameConfig.Buttons do
		if btn.Id == hid then
			btn.Hidden = true
		end
	end
end
-- The shack = ClearDebris + SellStand + every Kit_* piece. Rebirth needs it; old saves past the Cabin get it for free.
GameConfig.ShackIds = { "ClearDebris", "SellStand" } :: { string }
for _, def in KIT_BUTTON_DEFS do
	table.insert(GameConfig.ShackIds, def.Id)
end

-- Aquarium tanks: which button builds them and how many fish they show
GameConfig.Tanks = {
	{ Id = "Small", Button = "SmallAquarium", Slots = 3, Name = "Small Aquarium" },
	{ Id = "Big", Button = "BigAquarium", Slots = 8, Name = "Big Aquarium" },
	{ Id = "Giant", Button = "GiantAquarium", Slots = 20, Name = "Giant Aquarium Tower" },
	{ Id = "Crystal", Button = "CrystalAquarium", Slots = 12, Name = "Crystal Aquarium" },
}
GameConfig.AquariumTick = 5 -- seconds between aquarium payouts
GameConfig.AquariumIncome = 0.012 -- each displayed fish pays this fraction of its value every tick

---------------------------------------------------------------------
-- REBIRTH
---------------------------------------------------------------------
-- ADMIN PANEL: who may use it. The game's owner (the creator, or the owner of the group
-- that owns the game) always can; add extra Roblox user ids here (e.g. a tester).
-- In Roblox Studio everyone testing gets it. The server checks this on every command.
GameConfig.AdminUserIds = {} :: { number }

GameConfig.Rebirth = {
	RequiresTier = 5, -- every (non-rebirth) button up to this tier: "Sea Mansion complete"
	MoneyBonusPerRebirth = 0.5, -- +50% money per rebirth, forever
}

-- Waters are unlocked with "Chart" tycoon buttons (price + rebirths are on each water above)
-- and used from the Sea Map board on your dock.
GameConfig.WaterTravel = {
	KeepOnRebirth = true, -- bought waters stay unlocked forever
}

---------------------------------------------------------------------
-- ROBUX. Put the real IDs here after creating them on the Creator Hub.
-- An ID of 0 shows "Coming soon" in the shop.
---------------------------------------------------------------------
GameConfig.GamePasses = {
	{ Key = "DoubleMoney", Id = 0, Name = "2x Money", Desc = "Double cash from every sale and aquarium", Emoji = "💰", Icon = "Coins" },
	{ Key = "AutoFish", Id = 0, Name = "Auto Fish", Desc = "Casts and reels for you", Emoji = "🤖", Icon = "Cast" },
	{ Key = "VIP", Id = 0, Name = "VIP", Desc = "1.5x luck, VIP chat tag and a golden dock", Emoji = "👑", Icon = "Crown" },
}
GameConfig.VIPLuck = 1.5
GameConfig.DoubleMoneyMult = 2

-- Money packs scale with your best unlocked water: Amount * 4^(waterIndex-1)
GameConfig.DevProducts = {
	{ Key = "LuckPotion", Id = 0, Name = "Luck Potion", Desc = "2x luck for 10 minutes", Emoji = "🧪", Icon = "Potion", PotionSeconds = 600 },
	{ Key = "MoneySmall", Id = 0, Name = "Pile of Cash", Desc = "Cash scaled to your progress", Emoji = "💵", Icon = "CashPile", Money = 1_000 },
	{ Key = "MoneyMedium", Id = 0, Name = "Bag of Cash", Desc = "Cash scaled to your progress", Emoji = "💰", Icon = "CashStack", Money = 6_000 },
	{ Key = "MoneyBig", Id = 0, Name = "Vault of Cash", Desc = "Cash scaled to your progress", Emoji = "🏦", Icon = "CashVault", Money = 40_000, BestValue = true },
}
GameConfig.PotionLuck = 2

---------------------------------------------------------------------
-- DAILY CHEST, CODES
---------------------------------------------------------------------
GameConfig.Daily = {
	Cooldown = 24 * 60 * 60,
	Money = 200, -- scaled by 4^(best water index - 1)
	PotionSeconds = 300,
}

-- Codes are not case sensitive. Each can be redeemed once per player.
GameConfig.Codes = {
	FISHY = { Money = 250 },
	RELEASE = { Money = 500, PotionSeconds = 300 },
	TYCOON = { Money = 1_000 },
}

---------------------------------------------------------------------
-- SOUNDS (swap IDs freely)
---------------------------------------------------------------------
GameConfig.Sounds = {
	Click = "rbxassetid://88442833509532",
	Coin = "rbxassetid://135483737426662",
	Splash = "rbxassetid://9125703162",
	Reel = "rbxassetid://9114452629",
	Rare = "rbxassetid://71491555548135",
	Build = "rbxassetid://9125702803",
	Blaster = "rbxassetid://96160724494413",
}

-- Workers supply the line independently of personal collection and rod rolls.
GameConfig.Crew = {Cycle=12, Batch=4, LargeBatch=8, ExtraCapacity=20, Reserve=10}
GameConfig.IndexBonus = 0.1
function GameConfig.CompletedWaters(index: {[string]:number}): number
	local total = 0
	for _,water in GameConfig.Waters do
		local full = true
		for slot in water.Fish do
			if not index[water.Id.."_"..slot] then full = false break end
		end
		if full then total += 1 end
	end
	return total
end
GameConfig.Customers = {
	RackMultiplier = 1.2,
	PriceBonus = 1.25, -- customers pay 25% more than the Fish Shop
	SpawnEvery = 2.5, -- seconds between customers per stand
	MaxActive = 3, -- customers walking around one plot at once
	MaxBuy = 3, -- most fish one customer buys
	WalkSpeed = 14,
	Transit = 6, Interval = 2, FastInterval = 1, IceBonus = 1.25, PackBonus = 1.2, AutoSeconds = 5,
	ShelfSize = 60,
	StandSize = 30, -- most fish a stand holds
}

---------------------------------------------------------------------
-- UI ICONS (uploaded from Daniel's icon packs)
---------------------------------------------------------------------
GameConfig.Icons = {
	Backpack = "rbxassetid://130557608048886",
	Aquarium = "rbxassetid://128921465233368",
	Rods = "rbxassetid://101139476596056",
	Index = "rbxassetid://114172040835886",
	Shop = "rbxassetid://97886956774437",
	Codes = "rbxassetid://82103725080499",
	Rebirth = "rbxassetid://81070342853941",
	Cash = "rbxassetid://139878753083432",
	Clover = "rbxassetid://74383839840627",
	Potion = "rbxassetid://88339825519012",
	Crown = "rbxassetid://100333602416003",
	Coins = "rbxassetid://115049011000708",
	Cast = "rbxassetid://108421342830111",
	CashPile = "rbxassetid://95797054381321",
	CashStack = "rbxassetid://118741349747625",
	CashVault = "rbxassetid://106752546042505",
	Trophy = "rbxassetid://81026799904211",
	Target = "rbxassetid://72890806091289",
}

---------------------------------------------------------------------
-- BLASTER (PvP)
---------------------------------------------------------------------
GameConfig.Blaster = {
	Damage = 20, -- 5 hits from full health
	Cooldown = 0.3, -- seconds between shots
	Range = 220, -- studs
	SpawnShield = 4, -- seconds of ForceField after spawning
}

---------------------------------------------------------------------
-- CAPTURE THE FLAG (plaza in the middle of the island)
---------------------------------------------------------------------
GameConfig.Flag = {
	BoostMult = 1.3, -- +30% money while the boost lasts
	BoostSeconds = 600, -- 10 minutes per capture (captures add time, up to MaxSeconds)
	MaxSeconds = 1800,
	DropReturnSeconds = 12, -- a dropped flag goes home after this
	RespawnSeconds = 8, -- after a capture the flag comes back after this
}

GameConfig.Leaderboard = {
	RefreshSeconds = 90,
	TopCount = 10,
}

---------------------------------------------------------------------
-- Lookups (built once)
---------------------------------------------------------------------
GameConfig.WaterById = {} :: { [string]: WaterDef }
GameConfig.WaterIndex = {} :: { [string]: number }
for i, w in GameConfig.Waters do
	GameConfig.WaterById[w.Id] = w
	GameConfig.WaterIndex[w.Id] = i
end

GameConfig.RodById = {} :: { [string]: RodDef }
GameConfig.RodIndex = {} :: { [string]: number }
for i, r in GameConfig.Rods do
	GameConfig.RodById[r.Id] = r
	GameConfig.RodIndex[r.Id] = i
end

---------------------------------------------------------------------
-- BOATS (bought as tycoon buttons, launched from your dock, driven with WASD)
---------------------------------------------------------------------
GameConfig.Boats = {
	{ Id = "Rowboat", Name = "Rowboat", Speed = 20, Turn = 1.5, Luck = 1.25 },
	{ Id = "Speedboat", Name = "Speedboat", Speed = 46, Turn = 1.9, Luck = 1.4 },
	{ Id = "Trawler", Name = "Fishing Trawler", Speed = 30, Turn = 1.0, Luck = 1.75 },
}
GameConfig.BoatById = {} :: { [string]: any }
for _, bt in GameConfig.Boats do
	GameConfig.BoatById[bt.Id] = bt
end

---------------------------------------------------------------------
-- COSMETICS (Style menu). Only looks, never stats. Kept through Rebirth.
-- Robux: set RobuxProduct to a Developer Product id later to sell one for Robux too.
---------------------------------------------------------------------
GameConfig.RodSkins = {
	{ Id = "Default", Name = "Original", Price = 0, Desc = "Your rod's own look" },
	{ Id = "Candy", Name = "Candy Cane", Price = 2_500, Desc = "Sweet pink and white" },
	{ Id = "Camo", Name = "Swamp Camo", Price = 6_000, Desc = "Hide from the fish" },
	{ Id = "Ocean", Name = "Ocean Wave", Price = 20_000, Desc = "Deep blue with sea foam" },
	{ Id = "Lava", Name = "Lava", Price = 75_000, Desc = "Glowing hot magma" },
	{ Id = "Frost", Name = "Frostbite", Price = 200_000, Desc = "Ice-cold and sparkly" },
	{ Id = "Toxic", Name = "Toxic Ooze", Price = 600_000, Desc = "Radioactive green glow" },
	{ Id = "Galaxy", Name = "Galaxy", Price = 2_000_000, Desc = "Stars in your hands" },
	{ Id = "Rainbow", Name = "Rainbow", Price = 12_000_000, Desc = "Every colour at once" },
}
GameConfig.Bobbers = {
	{ Id = "Classic", Name = "Classic", Price = 0, Desc = "Matches your rod" },
	{ Id = "Duck", Name = "Rubber Duck", Price = 1_000, Desc = "Quack!" },
	{ Id = "Star", Name = "Lucky Star", Price = 5_000, Desc = "A shining star" },
	{ Id = "Donut", Name = "Donut", Price = 15_000, Desc = "Pink frosting, sprinkles" },
	{ Id = "Skull", Name = "Skull", Price = 60_000, Desc = "Spooky..." },
	{ Id = "Orb", Name = "Magic Orb", Price = 300_000, Desc = "Glows in the dark" },
	{ Id = "Crown", Name = "Royal Crown", Price = 2_500_000, Desc = "For fishing royalty" },
}
GameConfig.CosmeticLists = { Skin = GameConfig.RodSkins, Bobber = GameConfig.Bobbers }
GameConfig.CosmeticById = {} :: { [string]: { [string]: any } }
for kind, list in GameConfig.CosmeticLists do
	local map = {}
	for _, it in list do
		map[it.Id] = it
	end
	GameConfig.CosmeticById[kind] = map
end

-- Rod and Water buttons take their name, price and text from the rod / water itself
for _, btn in GameConfig.Buttons do
	if btn.Kind == "Water" then
		local w = GameConfig.WaterById[btn.Water :: string]
		btn.Name = "Chart: " .. w.Name
		btn.Cost = w.Price
		btn.Desc = string.format("%s Unlock the %s on your Sea Map", w.Emoji, w.Name)
	end
	if btn.Kind == "Rod" then
		local r = GameConfig.RodById[btn.Rod :: string]
		btn.Name = r.Name
		btn.Cost = r.Price
		btn.Desc = string.format("🍀 %sx luck  ⚡ %d%% faster bites", tostring(r.Luck), math.floor((1 - r.Speed) * 100 + 0.5))
	end
	if btn.Rebirths then
		btn.Desc = "🌟 Rebirth " .. btn.Rebirths .. " reward! " .. btn.Desc
	end
end

-- Is this button part of the tycoon for a player with `rebirths` rebirths?
function GameConfig.ButtonAvailable(btn: ButtonDef, rebirths: number): boolean
	return not btn.Hidden and (btn.Rebirths or 0) <= rebirths
end

-- Are all buttons of tier `t` bought? (core only when coreOnly; rebirth buttons never count)
function GameConfig.TierDone(bought: { [string]: boolean }, t: number, coreOnly: boolean?): boolean
	for _, btn in GameConfig.Buttons do
		if btn.Tier == t and not GameConfig.IsOptional(btn.Id) and not btn.Rebirths and not btn.Hidden and (btn.Core or not coreOnly) and not bought[btn.Id] then
			return false
		end
	end
	return true
end

-- The tier being built now: the lowest tier that isn't finished (MaxTier when all are).
function GameConfig.CurrentTier(bought: { [string]: boolean }): number
	for t = 0, GameConfig.MaxTier do
		if not GameConfig.TierDone(bought, t) then
			return t
		end
	end
	return GameConfig.MaxTier
end

-- Only the foundation and fishing business advance tiers. Home upgrades stay available.
function GameConfig.IsOptional(id: string): boolean
	if id == "Blaster" then return true end
	return id=="CrewHire" or id=="CrewCrate" or id:sub(1,4)=="Belt" or id:sub(1,4) == "Kit_" and id ~= "Kit_Deck" and id ~= "Kit_Pier" and id ~= "Kit_Stairs"
end
for _, piece in KIT_BUTTON_DEFS do piece.Core = not GameConfig.IsOptional(piece.Id) end
GameConfig.BusinessGoals = {"ClearDebris","Kit_Deck","Kit_Stairs","Kit_Pier","SellStand","BeltMotor","BeltIce","Kit_Counter","Rod_Wooden","Rod_Bamboo","Chart_River"}
function GameConfig.WallsReady(bought: {[string]:boolean}): boolean
	return bought.Kit_Deck and bought.Kit_WallFront and bought.Kit_WallBack and bought.Kit_WallLeft and bought.Kit_WallRight or false
end
function GameConfig.VisibleButtons(bought: {[string]: boolean}, rebirths: number): {ButtonDef}
	local out: {ButtonDef} = {}
	for _, id in {"ClearDebris","Kit_Deck","Kit_Stairs","Kit_Pier","SellStand"} do
		if not bought[id] then return {GameConfig.ButtonById[id]} end
	end
	local tier = GameConfig.CurrentTier(bought)
	local choices: {ButtonDef} = {}
	for _, b in GameConfig.Buttons do
		if b.Id:sub(1,4)~="Belt" and not bought[b.Id] and b.Tier <= tier and not GameConfig.IsOptional(b.Id) and GameConfig.ButtonAvailable(b,rebirths) then
			table.insert(choices,b)
		end
	end
	table.sort(choices,function(a,b) return a.Cost < b.Cost or (a.Cost == b.Cost and a.Id < b.Id) end)
	if not bought.CrewHire then table.insert(out, GameConfig.ButtonById.CrewHire) end
	for _,id in {"BeltMotor","BeltIce","BeltAuto"} do
		if not bought[id] then
			if id~="BeltAuto" or bought.Kit_Counter then table.insert(out,GameConfig.ButtonById[id]) end
			break
		end
	end
	if bought.CrewHire and not bought.CrewCrate then table.insert(out,GameConfig.ButtonById.CrewCrate) end
	if bought.BeltMotor and not bought.Blaster then table.insert(out, GameConfig.ButtonById.Blaster) end
	if choices[1] then table.insert(out,choices[1]) end
	-- Each structural step needs the preceding work, including all walls before roof work.
	local shell = {"WallFront","WallLeft","WallBack","WallRight","Door","Gable","RoofLeft","RoofRight","PorchRoof"}
	local complete = true
	for _, name in shell do
		local id = "Kit_" .. name
		if not bought[id] then
			table.insert(out, GameConfig.ButtonById[id])
			complete = false
			break
		end
	end
	if complete and GameConfig.WallsReady(bought) then
		for _,id in {"Kit_Supports","Kit_Loft","Kit_DryingRack","Kit_LoftTrim"} do
			if not bought[id] then
				table.insert(out,GameConfig.ButtonById[id])
				break
			end
		end
	end
	-- Furnishings only after the floor and walls. Roof fixtures need the complete shell.
	if GameConfig.WallsReady(bought) then
		for _, name in {"Counter","Shelf","ShipWheel","Rug","Window1","Window2","Window3","Window4","Barrels","Railings","PierRailings","PierLights","Chimney","Lanterns","FishSign"} do
			local id = "Kit_" .. name
			if not bought[id] then
				if complete or (name ~= "Chimney" and name ~= "Lanterns" and name ~= "FishSign") then
					table.insert(out,GameConfig.ButtonById[id])
				end
				break
			end
		end
	end
	return out
end

function GameConfig.NextButton(bought: {[string]: boolean}, rebirths: number): ButtonDef?
	return GameConfig.VisibleButtons(bought,rebirths)[1]
end

-- Name of the house stage that stands on the plot (the sign shows it).
function GameConfig.HouseName(bought: { [string]: boolean }): string
	if bought.Kit_Loft then return "Harbor Lodge" end
	local name = GameConfig.Tiers[1].Name
	for _, t in GameConfig.Tiers do
		local hb = if t.House then GameConfig.ButtonById[t.House] else nil
		if t.House and bought[t.House] and not (hb and hb.Hidden) then
			name = t.Name
		end
	end
	return name
end

function GameConfig.TierName(t: number): string
	local row = GameConfig.Tiers[t + 1]
	return if row then row.Name else "?"
end

-- Rebirth follows fishing progress, independent of home customization.
function GameConfig.RebirthReady(bought: { [string]: boolean }): boolean
	for _, id in GameConfig.BusinessGoals do
		if not bought[id] then
			return false
		end
	end
	return true
end

-- Old saves that own the Cabin or anything later get the whole shack (never sent back to the ruins).
function GameConfig.BackfillShack(bought: { [string]: boolean })
	-- Preserve the legacy purchase and supply its now-free foundation.
	if bought.SellStand then
		bought.ClearDebris=true
		bought.Kit_Deck=true
		bought.Kit_Stairs=true
		bought.Kit_Pier=true
	end
	local later = false
	for _, btn in GameConfig.Buttons do
		if bought[btn.Id] and (btn.Id == "Cabin" or btn.Id == "BeachHouse" or btn.Id == "Villa" or btn.Id == "Mansion" or btn.Id == "GrandDock") then
			later = true
			break
		end
	end
	if later then
		for _, id in GameConfig.ShackIds do
			bought[id] = true
		end
	end
end

-- Can this player buy / use this water? (Pond and price 0 are always open)
function GameConfig.WaterOpen(w: WaterDef, owned: { [string]: boolean }): boolean
	return w.Price == 0 or owned[w.Id] == true
end

-- Kept outside the original migration list so legacy saves still build in order.
for _,offer in {
	{Id="CrewHire",Name="Hire Dock Crew",Cost=25,Desc=("%d fish delivered every %gs"):format(GameConfig.Crew.Batch, GameConfig.Crew.Cycle),Kind="Piece",Tier=1},
	{Id="CrewCrate",Name="Cargo Crates",Cost=80,Desc=("%d → %d fish · +%d slots"):format(GameConfig.Crew.Batch, GameConfig.Crew.LargeBatch, GameConfig.Crew.ExtraCapacity),Kind="Piece",Tier=1},
	{Id="BeltMotor",Name="Turbo Motor",Cost=35,Desc=("Feed every %gs → %gs"):format(GameConfig.Customers.Interval, GameConfig.Customers.FastInterval),Kind="Piece",Tier=1},
	{Id="BeltIce",Name="Ice Tunnel",Cost=115,Desc="+25% fresh fish value",Kind="Piece",Tier=1},
	{Id="BeltAuto",Name="Auto Loader",Cost=600,Desc=("Load bag every %gs when on"):format(GameConfig.Customers.AutoSeconds),Kind="Piece",Tier=1},
	{Id="Kit_Supports", Name="Loft Beams", Cost=350, Desc="Support the next floor", Kind="Piece", Tier=1},
	{Id="Kit_Loft", Name="Floor 2 + Stairs", Cost=750, Desc="Open the upper floor", Kind="Piece", Tier=1},
	{Id="Kit_DryingRack", Name="Drying Rack +20%", Cost=500, Desc="Earn 20% more per shipment", Kind="Piece", Tier=1},
	{Id="Blaster",Name="Arcade Blaster",Cost=250,Desc="Adds a blaster to your hotbar until rebirth.",Kind="Piece",Tier=1},
	{Id="Kit_LoftTrim", Name="Loft Shutters", Cost=450, Desc="Finish the loft windows", Kind="Piece", Tier=1}
} do table.insert(GameConfig.Buttons,offer :: ButtonDef) end
GameConfig.ButtonById = {} :: { [string]: ButtonDef }
GameConfig.ButtonIndex = {} :: { [string]: number }
for i, b in GameConfig.Buttons do
	GameConfig.ButtonById[b.Id] = b
	GameConfig.ButtonIndex[b.Id] = i
end

return GameConfig

