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
		Id = "River", Name = "River", Emoji = "🏞️", BaseValue = 20, WaterColor = rgb(70, 165, 200), Price = 25_000, -- was 1_500 (18 Dec retune: first island ~65-70 min) LegacyGate = "RiverGate",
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
		Id = "Lake", Name = "Lake", Emoji = "⛰️", BaseValue = 80, WaterColor = rgb(50, 140, 200), Price = 100_000, -- was 8_000: River island ~90 min LegacyGate = "LakeGate",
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
		Id = "Reef", Name = "Coral Reef", Emoji = "🪸", BaseValue = 320, WaterColor = rgb(40, 210, 220), Price = 400_000, --[[was 40_000; kept above Lake. Lake+ not paced yet]] LegacyGate = "ReefGate",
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
		Id = "Amazon", Name = "Amazon", Emoji = "🌴", BaseValue = 1280, WaterColor = rgb(120, 150, 80), Price = 1_750_000, --[[x10 18 Dec, was 175_000]] LegacyGate = "AmazonGate",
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
		Id = "Ocean", Name = "Ocean", Emoji = "🌊", BaseValue = 5120, WaterColor = rgb(25, 110, 210), Price = 8_000_000, --[[x10 18 Dec, was 800_000]] LegacyGate = "OceanGate",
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
		Id = "Arctic", Name = "Arctic", Emoji = "🧊", BaseValue = 20480, WaterColor = rgb(120, 200, 235), Price = 35_000_000, --[[x10 18 Dec, was 3_500_000]] LegacyGate = "ArcticGate",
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
		Id = "DeepSea", Name = "Deep Sea", Emoji = "🌌", BaseValue = 81920, WaterColor = rgb(40, 40, 110), Price = 150_000_000, --[[x10 18 Dec, was 15_000_000]] LegacyGate = "DeepSeaGate",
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
		Id = "Lagoon", Name = "Mystic Lagoon", Emoji = "🔮", BaseValue = 330_000, WaterColor = rgb(120, 80, 220), Price = 250_000_000, --[[x10 18 Dec, was 25_000_000]] Rebirths = 1, LegacyGate = "LagoonGate",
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
		Id = "Volcano", Name = "Volcano Vents", Emoji = "🌋", BaseValue = 1_310_000, WaterColor = rgb(230, 80, 30), Price = 1_200_000_000, --[[x10 18 Dec, was 120_000_000]] Rebirths = 3, LegacyGate = "VolcanoGate",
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
		Id = "Sky", Name = "Sky Lake", Emoji = "☁️", BaseValue = 5_240_000, WaterColor = rgb(150, 210, 255), Price = 5_000_000_000, --[[x10 18 Dec, was 500_000_000]] Rebirths = 5, LegacyGate = "SkyGate",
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
		Id = "Cosmic", Name = "Cosmic Sea", Emoji = "🪐", BaseValue = 20_970_000, WaterColor = rgb(40, 20, 90), Price = 30_000_000_000, --[[x10 18 Dec, was 3_000_000_000]] Rebirths = 10, LegacyGate = "CosmicGate",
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
	SaleBonus: number?, -- multiplies the sale price of fish you catch while it's equipped
	Rebirths: number?,
}

GameConfig.Rods = {
	{ Id = "Broken", Name = "Broken Wooden Rod", Price = 0, Luck = 1, Speed = 1.0, Control = 0.26, Color = rgb(120, 85, 55), Tip = rgb(90, 60, 40) },
	{ Id = "Wooden", Name = "Wooden Rod", Price = 300, Luck = 1.35, Speed = 0.94, Control = 0.28, Color = rgb(170, 120, 70), Tip = rgb(230, 60, 50) },
	{ Id = "Bamboo", Name = "Bamboo Rod", Price = 1_500, Luck = 1.75, Speed = 0.88, Control = 0.31, Color = rgb(190, 200, 90), Tip = rgb(90, 140, 50) },
	-- Grandpa's reward for finishing the Harbor Lodge (never sold: no Rod_Tweed pad)
	{ Id = "Tweed", Name = "Tweed Rod", Price = 0, SaleBonus = 1.15, Luck = 2.1, Speed = 0.85, Control = 0.33, Color = rgb(120, 92, 60), Tip = rgb(200, 160, 60) },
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
	{ "Kit_Pier", "Starter Jetty", "A short jetty to fish from", 0, true },
	{ "Kit_Stairs", "Dock Steps", "Steps down to the beach", 0, true },
	-- 18 Dec retune: $15, then about x1.2 per step (was $16 x1.17)
	{ "Kit_WallFront", "Front Wall", "The front wall", 15, true },
	{ "Kit_WallBack", "Dock Wall", "The wall facing the fishing pier", 20, true },
	{ "Kit_WallLeft", "Left Wall", "The left wall", 20, true },
	{ "Kit_WallRight", "Right Wall", "The right wall", 25, true },
	{ "Kit_Door", "Double Doors", "Open the plaza and pier entrances", 30, true },
	{ "Kit_Window1", "Window 1", "A window", 35, true },
	{ "Kit_Window2", "Window 2", "A window", 45, true },
	{ "Kit_Window3", "Window 3", "A window", 55, true },
	{ "Kit_Window4", "Window 4", "A window", 65, true },
	{ "Kit_Gable", "Gable", "The front gable", 75, true },
	{ "Kit_RoofLeft", "Roof (left)", "The left roof", 95, true },
	{ "Kit_RoofRight", "Roof (right)", "The right roof", 110, true },
	{ "Kit_PorchRoof", "Porch Roof", "Shade for the porch", 135, false },
	{ "Kit_Chimney", "Chimney", "A stone chimney", 160, false },
	{ "Kit_Railings", "Rope Railings", "Rope railings around the deck", 195, false },
	{ "Kit_Lanterns", "Lanterns", "Cosy hanging lanterns", 230, false },
	{ "Kit_FishSign", "Fish Sign", "The blue fish sign", 275, false },
	{ "Kit_Counter", "Packing Station", "Pack fish for +20% value", 335, false },
	{ "Kit_Shelf", "Storage Shelf", "Double queue to 60", 400, false },
	{ "Kit_Rug", "Rug", "A warm rug", 480, false },
	{ "Kit_ShipWheel", "Chart Wheel", "Open Sea Map indoors", 575, false },
	{ "Kit_Barrels", "Barrels", "Barrels and crates", 690, false },
	{ "Kit_PierRailings", "Pier Railings", "Railings along the pier", 830, false },
	{ "Kit_PierLights", "Pier Lights", "Lights along the pier", 995, false },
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
-- IDs created 18 Dec on Fish Tycoon (universe 10786452591) via Open Cloud: passes 199/149/299 R$, products 49/25/99/299 R$.
GameConfig.GamePasses = {
	{ Key = "DoubleMoney", Id = 2130734750, Name = "2x Money", Desc = "Double cash from every sale and aquarium", Emoji = "💰", Icon = "Coins" },
	{ Key = "AutoFish", Id = 2129616818, Name = "Auto Fish", Desc = "Casts and reels for you", Emoji = "🤖", Icon = "Cast" },
	{ Key = "VIP", Id = 2129918875, Name = "VIP", Desc = "1.5x luck, VIP chat tag and a golden dock", Emoji = "👑", Icon = "Crown" },
}
GameConfig.VIPLuck = 1.5
GameConfig.DoubleMoneyMult = 2

-- Money packs scale with your best unlocked water: Amount * 4^(waterIndex-1)
-- 18 Dec: about 5 / 15 / 45 min of first-island income (~$250/min). Was 1_000 / 6_000 / 40_000.
GameConfig.DevProducts = {
	{ Key = "LuckPotion", Id = 3747633613, Name = "Luck Potion", Desc = "2x luck for 10 minutes", Emoji = "🧪", Icon = "Potion", PotionSeconds = 600 },
	{ Key = "MoneySmall", Id = 3747633623, Name = "Pile of Cash", Desc = "Cash scaled to your progress", Emoji = "💵", Icon = "CashPile", Money = 1_200 },
	{ Key = "MoneyMedium", Id = 3747633635, Name = "Bag of Cash", Desc = "Cash scaled to your progress", Emoji = "💰", Icon = "CashStack", Money = 3_600 },
	{ Key = "MoneyBig", Id = 3747633652, Name = "Vault of Cash", Desc = "Cash scaled to your progress", Emoji = "🏦", Icon = "CashVault", Money = 11_000, BestValue = true },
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
	Blaster = "rbxassetid://9125995935", -- water squirt (was laser 96160724494413)
}

-- Workers supply the line independently of personal collection and rod rolls.
-- 18 Dec pacing retune (Daniel: the first island should take real time). Was Cycle 12, Batch 4, LargeBatch 8.
-- Every extra conveyor line (BeltLine2-4) adds one more crew delivery of the same size. Sim: Fish-tycoon/economy/sim.luau
GameConfig.Crew = {Cycle=15, Batch=3, LargeBatch=6, ExtraCapacity=20, Reserve=10, LineCapacity=15}
GameConfig.ConveyorLines = { "BeltLine2", "BeltLine3", "BeltLine4" }
GameConfig.IndexBonus = 0.1
-- Cash on a brand-new save: enough to hire the Dock Crew straight after the free opening.
GameConfig.StartMoney = 25
-- Grandpa's first tasks: done one at a time, in order, each pays a small cash tip.
-- Kind: "Button" (own button Id), "Caught" (fish caught >= N), "Kinds" (different fish found >= N)
GameConfig.GrandpaTasks = {
	{ Text = "Clear the burnt debris", Kind = "Button", Id = "ClearDebris", N = 1, Reward = 10 },
	{ Text = "Catch your first fish", Kind = "Caught", N = 1, Reward = 15 },
	{ Text = "Build the fish conveyor", Kind = "Button", Id = "SellStand", N = 1, Reward = 20 },
	{ Text = "Catch 10 fish", Kind = "Caught", N = 10, Reward = 30 },
	{ Text = "Find 3 kinds of fish", Kind = "Kinds", N = 3, Reward = 50 },
}
-- Grandpa's reward: finishing the Harbor Lodge (all of these) gives his old rod for free.
GameConfig.LodgeReward = { Ids = { "Kit_Supports", "Kit_Loft", "Kit_DryingRack", "Kit_LoftTrim" }, Rod = "Tweed" } -- 22 Dec: reward-only rod (Bamboo/Fiberglass are sold on pads, so players already owned them)

-- Grandpa's bait stall: timed boosts (your rod glows in the bait's colour while it lasts).
-- Speed = bite time multiplier (lower = faster), Luck = luck multiplier. Buying more of the
-- same bait adds time (up to MaxSeconds); a different bait replaces the current one.
export type BaitDef = { Id: string, Name: string, Emoji: string, Price: number, Seconds: number, Speed: number, Luck: number, Color: Color3, Desc: string }
GameConfig.Baits = {
	{ Id = "Worms", Name = "Juicy Worms", Emoji = "🪱", Price = 60, Seconds = 300, Speed = 0.75, Luck = 1, Color = Color3.fromRGB(255, 140, 120), Desc = "+25% bite speed" },
	{ Id = "Shrimp", Name = "Glow Shrimp", Emoji = "🦐", Price = 300, Seconds = 300, Speed = 0.85, Luck = 1.5, Color = Color3.fromRGB(110, 230, 255), Desc = "+50% luck, +15% bite speed" },
} :: { BaitDef }
GameConfig.BaitMaxSeconds = 900
GameConfig.BaitById = {} :: { [string]: BaitDef }
for _, b in GameConfig.Baits do
	GameConfig.BaitById[b.Id] = b
end

-- Progress toward a Grandpa task from player data: returns have, need.
function GameConfig.GrandpaProgress(task: any, d: any): (number, number)
	if task.Kind == "Button" then
		return if d.buttons and d.buttons[task.Id] then 1 else 0, 1
	elseif task.Kind == "Caught" then
		return math.min(tonumber(d.caught) or 0, task.N), task.N
	elseif task.Kind == "Kinds" then
		local n = 0
		for _ in (d.index or {}) do
			n += 1
		end
		return math.min(n, task.N), task.N
	end
	return 0, 1
end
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
	if id:sub(1,5) == "Deco_" then return true end -- home decor pads (22 Dec): never block a tier
	return id=="CrewHire" or id=="CrewCrate" or id:sub(1,4)=="Belt" or id:sub(1,4) == "Kit_" and id ~= "Kit_Deck" and id ~= "Kit_Pier" and id ~= "Kit_Stairs"
end
for _, piece in KIT_BUTTON_DEFS do piece.Core = not GameConfig.IsOptional(piece.Id) end
-- DOCK IN STEPS (22 Dec, dock builder): the Dock_* pads are optional (never block a tier, never the rod/chart pick)
do
	local baseOptional = GameConfig.IsOptional
	function GameConfig.IsOptional(id: string): boolean
		return id:sub(1, 5) == "Dock_" or id:sub(1, 7) == "Worker_" or baseOptional(id) -- (+ station workers, 23 Dec)
	end
end
GameConfig.BusinessGoals = {"ClearDebris","Kit_Deck","Kit_Stairs","Kit_Pier","SellStand","BeltMotor","BeltIce","Kit_Counter","Rod_Wooden","Rod_Bamboo","Chart_River"}
function GameConfig.WallsReady(bought: {[string]:boolean}): boolean
	return bought.Kit_Deck and bought.Kit_WallFront and bought.Kit_WallBack and bought.Kit_WallLeft and bought.Kit_WallRight or false
end
function GameConfig.VisibleButtons(bought: {[string]: boolean}, rebirths: number): {ButtonDef}
	local out: {ButtonDef} = {}
	-- V2 (22 Dec pricing): only debris, the workshop floor and the first conveyor are free; the dock (Kit_Stairs, Kit_Pier) is bought later
	-- 22 Dec: the beach steps stay free so a new player can reach the water and the conveyor in a few steps (no 250-stud walk round)
	for _, id in (if GameConfig.EconomyV2 then {"ClearDebris","Kit_Deck","Kit_Stairs","SellStand"} else {"ClearDebris","Kit_Deck","Kit_Stairs","Kit_Pier","SellStand"}) do
		if not bought[id] then return {GameConfig.ButtonById[id]} end
	end
	local tier = GameConfig.CurrentTier(bought)
	-- EconomyV2: a V2 level (GameConfig.V2Gate ~= nil) shows when V2 says it can be bought, and never blocks a chain
	local v2 = GameConfig.EconomyV2 == true
	local function gate(id: string): boolean?
		if not v2 then return nil end
		return GameConfig.V2Gate(id, bought)
	end
	if v2 then
		local seen: {[string]: boolean} = {}
		-- one pass over a chain: V2 levels are added when buyable (and skipped otherwise); the first other piece stops it
		local function chain(ids: {string}, cond: ((string) -> boolean)?): boolean
			for _, id in ids do
				if not bought[id] then
					local g = gate(id)
					if g == nil then
						if not cond or cond(id) then
							if not seen[id] then seen[id] = true table.insert(out, GameConfig.ButtonById[id]) end
						end
						return false
					elseif g and not seen[id] then
						seen[id] = true
						table.insert(out, GameConfig.ButtonById[id])
					end
				end
			end
			return true
		end
		local choices: {ButtonDef} = {}
		for _, b in GameConfig.Buttons do
			if b.Id:sub(1,4)~="Belt" and not bought[b.Id] and b.Tier <= tier and not GameConfig.IsOptional(b.Id) and GameConfig.ButtonAvailable(b,rebirths) and gate(b.Id) ~= false then
				table.insert(choices,b)
			end
		end
		table.sort(choices,function(a,b) return a.Cost < b.Cost or (a.Cost == b.Cost and a.Id < b.Id) end)
		chain({"Kit_Pier"}) -- the dock: priced, one pad at a time (V2.Islands[1].BuildCost)
		chain({"CrewHire","CrewCrate","BeltMotor","BeltIce","BeltAuto"})
		chain(GameConfig.ConveyorLines)
		if GameConfig.WallsReady(bought) and not bought.Blaster then chain({"Blaster"}) end
		-- rods (V2 Rods list) and charts: the cheapest one that can be bought now
		local firstChoice: ButtonDef? = nil
		for _, c in choices do
			if seen[c.Id] then continue end -- the dock pads are shown by their own chain
			firstChoice = c
			-- no travel without a map: the Sea Map pad stands in for the first chart until it is built
			local pick = if c.Kind == "Water" and not bought.Deco_SeaMap then GameConfig.ButtonById.Deco_SeaMap else c
			if not seen[pick.Id] then seen[pick.Id] = true table.insert(out, pick) end
			break
		end
		for _, id in GameConfig.DecoIds do -- decor pads, each once it has a reason (GameConfig.DecoReady)
			if not bought[id] and not seen[id] and GameConfig.DecoReady(id, bought, firstChoice) then table.insert(out, GameConfig.ButtonById[id]) end
			seen[id] = true -- never through the generic V2 loop below
		end
		-- shell order (22 Dec): walls, door, the four windows (no holes left), roof, then the roof fixtures
		-- 23 Dec (build order, Daniel: "lights should not be bought before you get the second floor"): the Lanterns hang
		-- under the gallery, so they are sold right after Kit_Loft (TycoonBuilder.HangsOn hides owned ones until then)
		local complete = chain({"Kit_WallFront","Kit_WallLeft","Kit_WallBack","Kit_WallRight","Kit_Door","Kit_Window1","Kit_Window2","Kit_Window3","Kit_Window4","Kit_Gable","Kit_RoofLeft","Kit_RoofRight","Kit_PorchRoof","Kit_Chimney","Kit_FishSign"})
		if complete and GameConfig.WallsReady(bought) then
			chain({"Kit_Supports","Kit_Loft","Kit_Lanterns","Kit_DryingRack","Kit_LoftTrim","Kit_FilletLine","Kit_PackLine","Kit_CoolerLine"})
		end
		if GameConfig.WallsReady(bought) then
			local furn = {}
			-- furniture by price; the pier pieces need the dock (Kit_Pier) and the finished shell
			for _, name in {"Counter","Railings","Shelf","Rug","ShipWheel","Barrels","PierRailings","PierLights"} do
				table.insert(furn, "Kit_" .. name)
			end
			chain(furn, function(id) return (id ~= "Kit_PierRailings" and id ~= "Kit_PierLights") or (complete and bought.Kit_Pier == true and bought.Dock_MainPier == true) end) -- pier decor stands on the main pier
		end
		-- any other home V2 level that has a pad (future ids) shows as soon as it can be bought
		for _, b in GameConfig.Buttons do
			if not bought[b.Id] and not seen[b.Id] and not b.Hidden and b.Id:sub(1,4) ~= "Kit_" and gate(b.Id) == true then
				seen[b.Id] = true
				table.insert(out, b)
			end
		end
		return out
	end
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
	-- extra conveyor lines, one at a time, once the crew has its crates
	if bought.CrewCrate then
		for _, id in GameConfig.ConveyorLines do
			if not bought[id] then
				table.insert(out, GameConfig.ButtonById[id])
				break
			end
		end
	end
	if bought.CrewHire and not bought.CrewCrate then table.insert(out,GameConfig.ButtonById.CrewCrate) end
	if bought.BeltMotor and not bought.Blaster then table.insert(out, GameConfig.ButtonById.Blaster) end
	if choices[1] then
		table.insert(out, if choices[1].Kind == "Water" and not bought.Deco_SeaMap then GameConfig.ButtonById.Deco_SeaMap else choices[1])
	end
	for _, id in GameConfig.DecoIds do
		if not bought[id] and (#out == 0 or id ~= out[#out].Id) and GameConfig.DecoReady(id, bought, choices[1]) then table.insert(out, GameConfig.ButtonById[id]) end
	end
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
		-- loft chain, one pad at a time; then the upstairs processing lines (22 Dec)
		for _,id in {"Kit_Supports","Kit_Loft","Kit_DryingRack","Kit_LoftTrim","Kit_FilletLine","Kit_PackLine","Kit_CoolerLine"} do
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
				if (complete or (name ~= "Chimney" and name ~= "Lanterns" and name ~= "FishSign")) and (name ~= "Lanterns" or bought.Kit_Loft) then
					table.insert(out,GameConfig.ButtonById[id])
				end
				break
			end
		end
	end
	return out
end

-- The guide arrow. After the crew it points at the cheapest pad on the plot,
-- so the shack keeps growing instead of saving for a chart while $16 walls wait.
function GameConfig.NextButton(bought: {[string]: boolean}, rebirths: number): ButtonDef?
	local shown = GameConfig.VisibleButtons(bought,rebirths)
	local pick = shown[1]
	if pick and pick.Id ~= "CrewHire" and pick.Id ~= "CrewCrate" and pick.Cost > 0 then
		for _, b in shown do
			if b.Cost < pick.Cost then pick = b end
		end
	end
	return pick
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
		if not GameConfig.EconomyV2 then -- V2: the conveyor comes before the (now priced) dock
			bought.Kit_Stairs=true
			bought.Kit_Pier=true
		end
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
	{Id="CrewCrate",Name="Cargo Crates",Cost=250,Desc=("%d → %d fish · +%d slots"):format(GameConfig.Crew.Batch, GameConfig.Crew.LargeBatch, GameConfig.Crew.ExtraCapacity),Kind="Piece",Tier=1},
	{Id="BeltMotor",Name="Turbo Motor",Cost=60,Desc=("Feed every %gs → %gs"):format(GameConfig.Customers.Interval, GameConfig.Customers.FastInterval),Kind="Piece",Tier=1},
	{Id="BeltIce",Name="Ice Tunnel",Cost=400,Desc="+25% fresh fish value",Kind="Piece",Tier=1},
	{Id="BeltAuto",Name="Auto Loader",Cost=1600,Desc=("Load bag every %gs when on"):format(GameConfig.Customers.AutoSeconds),Kind="Piece",Tier=1},
	{Id="BeltLine2",Name="Conveyor 2",Cost=1800,Desc="A 2nd conveyor: +1 crew delivery, sells faster",Kind="Piece",Tier=1},
	{Id="BeltLine3",Name="Conveyor 3",Cost=4500,Desc="A 3rd conveyor: +1 crew delivery, sells faster",Kind="Piece",Tier=1},
	{Id="BeltLine4",Name="Conveyor 4",Cost=9000,Desc="A 4th conveyor: +1 crew delivery, sells faster",Kind="Piece",Tier=1},
	{Id="Kit_Supports", Name="Loft Beams", Cost=900, Desc="Support the next floor", Kind="Piece", Tier=1},
	{Id="Kit_Loft", Name="Floor 2 + Stairs", Cost=1300, Desc="Open the upper floor", Kind="Piece", Tier=1},
	{Id="Kit_DryingRack", Name="Drying Rack +20%", Cost=1100, Desc="Earn 20% more per shipment", Kind="Piece", Tier=1},
	{Id="Blaster",Name="Arcade Blaster",Cost=250,Desc="Adds a blaster to your hotbar until rebirth.",Kind="Piece",Tier=1},
	{Id="Kit_LoftTrim", Name="Loft Shutters", Cost=1500, Desc="Finish the loft windows", Kind="Piece", Tier=1},
	-- UPSTAIRS PROCESSING (19 Dec): conveyor lines on the loft floor. Fish ride each line to its station; every line
	-- raises what each shipment sells for (GameConfig.LoftLineBonus, applied in Customers.standRate).
	{Id="Kit_FilletLine", Name="Fillet Line +15%", Cost=2400, Desc="Upstairs conveyor to a fillet table: shipments earn 15% more", Kind="Piece", Tier=1},
	{Id="Kit_PackLine", Name="Packing Line +15%", Cost=4000, Desc="Upstairs conveyor to the packing crates: shipments earn 15% more", Kind="Piece", Tier=1},
	{Id="Kit_CoolerLine", Name="Cooler Line +20%", Cost=6500, Desc="Upstairs conveyor into an ice cooler: shipments earn 20% more", Kind="Piece", Tier=1},
} do table.insert(GameConfig.Buttons,offer :: ButtonDef) end
-- HOME DECOR PADS (22 Dec, home-build worker). Daniel: "when you buy floor, you already have these things on your
-- floor, that makes no sense." The Sea Map board, the rod bench and the notice board were free with the start /
-- Kit_Deck; now each is a pad that shows once it has a job. Optional (never blocks a tier).
-- Costs are PLACEHOLDERS until the V2 pricing adds these ids.
GameConfig.DecoIds = { "Deco_SeaMap", "Deco_RodRack", "Deco_NoticeBoard", "Deco_TrophyShelf" }
for _, offer in {
	{ Id = "Deco_SeaMap", Name = "Sea Map", Cost = 150, Desc = "🧭 Travel to the waters you unlock. +10% luck", Kind = "Piece", Tier = 1 },
	{ Id = "Deco_RodRack", Name = "Rod Counter", Cost = 400, Desc = "🎣 Shows and equips your rods. +5% luck", Kind = "Piece", Tier = 1 },
	{ Id = "Deco_NoticeBoard", Name = "Notice Board", Cost = 900, Desc = "📋 Your tasks and next goals. +5% cash", Kind = "Piece", Tier = 1 },
	-- Angler Trophies (22 Dec): the trophy shelf in the Harbor Lodge (Server.Trophies fills it; TrophyConfig has the list)
	{ Id = "Deco_TrophyShelf", Name = "Trophy Shelf", Cost = 6_000, Desc = "🏆 Shows your Angler Trophies and the next goals", Kind = "Piece", Tier = 1 },
} do table.insert(GameConfig.Buttons, offer :: ButtonDef) end
-- Decor perks (V2 only): the summed bonus of owned decor for `kind` ("Luck" | "Cash"), from
-- GameConfig.V2.Islands[*].DecoPerks. Data.Luck / Data.MoneyMult multiply by (1 + this).
function GameConfig.DecoPerk(bought: { [string]: boolean }, kind: string): number
	if not GameConfig.EconomyV2 or not bought then return 0 end
	local total = 0
	for _, isl in GameConfig.V2.Islands do
		for id, perk in (isl.DecoPerks or {}) do
			if bought[id] and type(perk[kind]) == "number" then total += perk[kind] end
		end
	end
	return total
end
-- When a decor pad may show. `nextChoice` = the rod / chart pad open right now (if any).
function GameConfig.DecoReady(id: string, bought: { [string]: boolean }, nextChoice: ButtonDef?): boolean
	if not bought.Kit_Deck then return false end
	if id == "Deco_SeaMap" then -- just before the first chart; at once if a chart is already owned
		if nextChoice and nextChoice.Kind == "Water" then return true end
		for k, v in bought do
			if v and k:sub(1, 6) == "Chart_" then return true end
		end
		return false
	elseif id == "Deco_RodRack" then -- when the first rod upgrade is on the plot (or a rod is owned)
		if nextChoice and nextChoice.Kind == "Rod" then return true end
		for k, v in bought do
			if v and k:sub(1, 4) == "Rod_" then return true end
		end
		return false
	elseif id == "Deco_NoticeBoard" then -- hangs on the front wall
		return bought.Kit_WallFront == true
	elseif id == "Deco_TrophyShelf" then -- once the shack is the Harbor Lodge (loft built): stands against the right wall
		return false -- Angler Trophies OFF until playtested; was: bought.Kit_Loft == true and bought.Kit_WallRight == true
	end
	return false
end
-- RIVER ISLAND (18 Dec): every player has their own riverbank spot (workspace.RiverPlots.RiverPlotN, N = their home
-- plot). The log cabin is built there piece by piece. These are NOT in GameConfig.Buttons, so home tiers ignore them.
-- Pacing: about 90 min from the River chart to the Lake chart (sim: Fish-tycoon/economy/sim.luau).
GameConfig.RiverButtons = {
	{ Id = "River_Foundation", Name = "Stone Foundation", Cost = 3_000, Desc = "Lay the cabin's stone base", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_Floor", Name = "Plank Floor", Cost = 5_000, Desc = "A warm wooden floor", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_WallBack", Name = "Back Wall", Cost = 9_000, Desc = "Stack the first logs", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_WallLeft", Name = "Left Wall", Cost = 11_000, Desc = "Log wall with a window", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_WallRight", Name = "Right Wall", Cost = 13_000, Desc = "Log wall with a window", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_WallFront", Name = "Front Wall + Door", Cost = 16_000, Desc = "The red front door", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_Windows", Name = "Windows", Cost = 19_000, Desc = "Glass, shutters and flower boxes", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_Roof", Name = "Roof", Cost = 23_000, Desc = "A red shingle roof", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_Chimney", Name = "Stone Chimney", Cost = 27_000, Desc = "Keeps the cabin cosy", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_Porch", Name = "Porch", Cost = 30_000, Desc = "A porch facing the river", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_Dock", Name = "Fishing Jetty", Cost = 33_000, Desc = "Fish right from your own jetty", Kind = "Piece", Tier = 1, River = true },
	{ Id = "River_Lanterns", Name = "Lanterns", Cost = 36_000, Desc = "Light the path at night", Kind = "Piece", Tier = 1, River = true },
	-- LODGE (18 Dec): the finished cabin grows into a big river lodge on the water side. Each stage adds LodgeBonus to sales.
	{ Id = "Lodge_StoneBase", Name = "Stone Lower Floor", Cost = 30_000, Desc = "Lodge stage 1: stone room behind the cabin (+4% sales)", Kind = "Piece", Tier = 1, River = true, Lodge = true },
	{ Id = "Lodge_Deck", Name = "Wraparound Deck", Cost = 36_000, Desc = "Lodge stage 2: deck with railings (+4% sales)", Kind = "Piece", Tier = 1, River = true, Lodge = true },
	{ Id = "Lodge_Stairs", Name = "Outside Stairs", Cost = 42_000, Desc = "Lodge stage 3: stairs up to the deck (+4% sales)", Kind = "Piece", Tier = 1, River = true, Lodge = true },
	{ Id = "Lodge_GreatRoom", Name = "Glass Great Room", Cost = 52_000, Desc = "Lodge stage 4: tall A-frame glass gable (+4% sales)", Kind = "Piece", Tier = 1, River = true, Lodge = true },
	{ Id = "Lodge_Wings", Name = "Nook + Tower", Cost = 64_000, Desc = "Lodge stage 5: covered reading nook + lookout tower (+4% sales)", Kind = "Piece", Tier = 1, River = true, Lodge = true },
	{ Id = "Lodge_Terrace", Name = "Stone Terrace", Cost = 78_000, Desc = "Lodge stage 6: riverside patio with a fire pit (+4% sales)", Kind = "Piece", Tier = 1, River = true, Lodge = true },
	-- extras: show once their After piece is built
	{ Id = "River_Crew", Name = "River Crew", Cost = 8_000, Desc = "Your crew also brings River fish", Kind = "Piece", Tier = 1, River = true, Extra = true, After = "River_Floor" },
	{ Id = "River_Smokehouse", Name = "Smokehouse +25%", Cost = 25_000, Desc = "Every shipment earns 25% more", Kind = "Piece", Tier = 1, River = true, Extra = true, After = "River_Roof" },
} :: { ButtonDef }
-- SMOKEHOUSE + FISH MARKET (22 Dec, river build worker): pads for the V2 River rooms (GameConfig.V2.RiverRooms ids).
-- Prices/names/effects come from GameConfig.V2 (rewritten below); props: ServerStorage.RiverRoomBuild + RiverRoomProps.
for _, r in {
	{ "River_PrepTable", "Prep Table" }, { "River_Racks1", "Drying Racks" }, { "River_Oven1", "Smoke Oven 1" },
	{ "River_Racks2", "Big Drying Racks" }, { "River_Oven2", "Smoke Oven 2" }, { "River_PrepTable2", "Second Prep Table" },
	{ "River_Oven3", "Smoke Oven 3" }, { "River_Counter1", "Market Counter" }, { "River_Fridge", "Display Fridge" },
	{ "River_Counter2", "Market Counter 2" }, { "River_PriceSign", "Price Sign" }, { "River_Shoppers", "NPC Shoppers" },
	{ "River_Labels", "Fancy Labels" }, { "River_Grill", "Fish-Fry Grill" }, { "River_GrillOil", "Hot Oil" },
	{ "River_GrillDouble", "Double Fryer" }, { "River_GrillBatter", "Secret Batter" }, { "River_GrillGold", "Golden Fry" },
	{ "River_Lookout", "Lookout: Rare Schools" },
} do
	table.insert(GameConfig.RiverButtons, { Id = r[1], Name = r[2], Cost = 0, Desc = r[2], Kind = "Piece", Tier = 1, River = true, Extra = true } :: any)
end
GameConfig.RiverCrew = { Batch = 3 } -- River fish per crew trip (same cycle as the dock crew)
GameConfig.SmokehouseBonus = 1.25
GameConfig.LoftLineBonus = { Kit_FilletLine = 1.15, Kit_PackLine = 1.15, Kit_CoolerLine = 1.2 } -- upstairs lines (home)
GameConfig.LodgeBonus = 0.04 -- per lodge stage owned
function GameConfig.LodgeStages(bought: { [string]: boolean }): number
	local n = 0
	for _, b in GameConfig.RiverButtons do
		if (b :: any).Lodge and bought[b.Id] then
			n += 1
		end
	end
	return n
end
function GameConfig.RiverVisible(bought: { [string]: boolean }): { ButtonDef }
	local out: { ButtonDef } = {}
	if not bought.Chart_River then
		return out
	end
	for _, b in GameConfig.RiverButtons do
		if not (b :: any).Extra and not bought[b.Id] then
			table.insert(out, b)
			break
		end
	end
	for _, b in GameConfig.RiverButtons do
		local x = b :: any
		if x.Extra and not bought[b.Id] and (x.After == nil or bought[x.After]) then
			if GameConfig.EconomyV2 then
				-- V2: only V2 rooms/levels (generic: any River pad whose id is in GameConfig.V2), when V2 says they can be bought.
				-- Old extras that V2 dropped (River_Smokehouse) are no longer sold; owned ones stay built.
				if GameConfig.V2Gate(b.Id, bought) == true then
					table.insert(out, b)
				end
			else
				table.insert(out, b)
			end
		end
	end
	return out
end
function GameConfig.CabinDone(bought: { [string]: boolean }): boolean
	for _, b in GameConfig.RiverButtons do
		if not (b :: any).Lodge and not (b :: any).Extra and not bought[b.Id] then
			return false
		end
	end
	return true
end

-- DOCK IN STEPS (22 Dec, dock builder): the home dock is bought in steps. Kit_Pier is only a short starter jetty.
-- Effects/levels: GameConfig.V2 Pond source "Dock" (below). Costs here are placeholders; V2 sets the live price.
for _, offer in {
	{ Id = "Dock_MainPier", Name = "Main Pier", Cost = 60, Desc = "The wide main pier", Kind = "Piece", Tier = 1, Replaces = { "Kit_Pier" } },
	{ Id = "Dock_LeftPier", Name = "Left Pier", Cost = 250, Desc = "A side pier with fishing berths", Kind = "Piece", Tier = 1 },
	{ Id = "Dock_RightPier", Name = "Right Pier", Cost = 600, Desc = "A side pier with fishing berths", Kind = "Piece", Tier = 1 },
	{ Id = "Dock_Lanterns", Name = "Lanterns & Ropes", Cost = 1_500, Desc = "Lamps and rope rails on the piers", Kind = "Piece", Tier = 1 },
	{ Id = "Dock_Boat1", Name = "Teal Skiff", Cost = 4_000, Desc = "A deckhand fishes from it", Kind = "Piece", Tier = 1 },
	{ Id = "Dock_Boat2", Name = "Red Skiff", Cost = 9_000, Desc = "A deckhand fishes from it", Kind = "Piece", Tier = 1 },
	{ Id = "Dock_Boat3", Name = "Cabin Boat", Cost = 20_000, Desc = "A deckhand fishes from it", Kind = "Piece", Tier = 1 },
	{ Id = "Dock_Cargo", Name = "Dock Cargo", Cost = 45_000, Desc = "Fish crates and bait drums", Kind = "Piece", Tier = 1 },
} do table.insert(GameConfig.Buttons, offer :: ButtonDef) end
-- STATION WORKERS (23 Dec, Daniel: "unlock workers to fillet, slash, pack ... animated, look like their profession").
-- One worker per upstairs station (FlowLayout.Stations), hired on a pad beside it once the station is built.
-- Effects/prices: GameConfig.V2 Pond source "Packing" list "Workers" (below). The server builds only the Cutter's
-- chopping block; StarterPlayerScripts.StationWorkers renders + animates the workers client-side.
-- Cooler = false hides the Cooler Hand everywhere (Daniel named three: fillet, slash, pack).
-- Enabled = false (23 Dec): built but NOT playtested yet -> no pads, no V2 levels, nothing buyable. Turn on after a test.
GameConfig.StationWorkers = { Enabled = true, Cooler = true }
for _, offer in {
	{ Id = "Worker_Cutter", Name = "Cutter", Cost = 0, Desc = "Chops fish with a cleaver", Kind = "Piece", Tier = 1 },
	{ Id = "Worker_Filleter", Name = "Filleter", Cost = 0, Desc = "Fillets fish at the Fillet table", Kind = "Piece", Tier = 1 },
	{ Id = "Worker_Packer", Name = "Packer", Cost = 0, Desc = "Packs fish into crates", Kind = "Piece", Tier = 1 },
	{ Id = "Worker_Cooler", Name = "Cooler Hand", Cost = 0, Desc = "Shovels ice over the crates", Kind = "Piece", Tier = 1 },
} do
	if GameConfig.StationWorkers.Enabled and (offer.Id ~= "Worker_Cooler" or GameConfig.StationWorkers.Cooler) then table.insert(GameConfig.Buttons, offer :: ButtonDef) end
end

GameConfig.ButtonById = {} :: { [string]: ButtonDef }
GameConfig.ButtonIndex = {} :: { [string]: number }
for i, b in GameConfig.Buttons do
	GameConfig.ButtonById[b.Id] = b
	GameConfig.ButtonIndex[b.Id] = i
end
for _, b in GameConfig.RiverButtons do
	GameConfig.ButtonById[b.Id] = b -- lookup only (no ButtonIndex: home lists never see them)
end

---------------------------------------------------------------------
-- ECONOMY V2 "crazy money" (22 Dec, economy worker). DATA ONLY, OFF until Daniel says so.
-- While EconomyV2 is false nothing below is read by the game: prices and income stay exactly as above.
-- Model (ReplicatedStorage.Economy has the maths; Fish-tycoon/economy/V2_PLAN.md has the plan + sim results):
--   source income ($/s) = Base x every owned level Mult in its lists (Cash = more $ per fish, Speed = more fish)
--   island income = sum of its sources x its Boost levels;  total = sum of islands x Pearl bonus x passes
-- Level Ids are button ids saved in d.buttons (existing ids reused where the thing already exists).
-- Sim: Fish-tycoon/economy/sim_v2.luau -> Pond done ~67 min, River done ~157 min (~90 min on River).
---------------------------------------------------------------------
GameConfig.EconomyV2 = true -- LIVE 22 Dec (Daniel: everyone at once, "Fresh start at $0"; Data migrates saves once, d.econ = 2)
GameConfig.V2 = {
	StartMoney = 25,
	Islands = {
		{ Id = "Pond",
			Sources = {
				-- Your own fishing. Real fish keep their real value; Stand levels multiply what the conveyor pays for them.
				-- 22 Dec pricing: Base 0 = no idle income from the start; this source only pays through caught fish (FishSaleMult).
				-- Rods are real rods (luck + bite speed); SimMult = their rough real effect on fish sold, for the sim only.
				{ Id = "Hand", Name = "Your Fishing", Base = 0, Unlocked = true, Lists = {
					{ Id = "Stand", Name = "Fish Stand Prices", Kind = "Cash", Levels = {
						{ Id = "V2_Stand1", Name = "Price Board 2x", Mult = 2, Cost = 75 },
						{ Id = "V2_Stand2", Name = "Chalk Specials 2x", Mult = 2, Cost = 300 },
						{ Id = "V2_Stand3", Name = "Neon Menu 2x", Mult = 2, Cost = 700 },
						{ Id = "V2_Stand4", Name = "Celebrity Chef 3x", Mult = 3, Cost = 10_000 },
						{ Id = "V2_Stand5", Name = "Golden Scales 4x", Mult = 4, Cost = 100_000 },
					} },
					{ Id = "Rods", Name = "Rods", Kind = "Speed", Levels = { -- the real rods (luck + bite speed), new prices
						{ Id = "Rod_Wooden", Name = "Wooden Rod", Mult = 2, SimMult = 1.35, Cost = 150 },
						{ Id = "Rod_Bamboo", Name = "Bamboo Rod", Mult = 3, SimMult = 1.3, Cost = 1_500 },
					} },
				} },
				-- Dock Crew (22 Dec, Daniel: "crew should not be this cheap and early"): after the main pier, ~min 14, a big jump
				-- (about triples income). After = Dock_MainPier, or Kit_Pier while that pad doesn't exist (fixed up at the end of this file).
				-- Feeds (22 Dec balance fix): crew boats also land fish on your conveyor + packing line, so the crew earns
				-- PerLevel x (hire + crew levels owned) x (Conveyor + Packing $/s) on top of Base x lists. Without it the crew
				-- was a pure x2/x3 chain on $20/s: a player who skipped the panel-only crew levels saw every one as +$40/s.
				{ Id = "Crew", Name = "Dock Crew", Base = 20, Feeds = { From = { "Conveyor", "Packing" }, PerLevel = 0.05 }, Unlock = { Id = "CrewHire", Name = "Hire Dock Crew", Cost = 2_000, After = "Dock_MainPier" }, Lists = {
					{ Id = "CrewCash", Name = "Crew Cargo", Kind = "Cash", Levels = {
						{ Id = "CrewCrate", Name = "Cargo Crates 2x", Mult = 2, Cost = 2_500 },
						{ Id = "V2_CrewNets", Name = "Big Nets 3x", Mult = 3, Cost = 20_000 },
						{ Id = "V2_CrewTrawl", Name = "Trawl Nets 4x", Mult = 4, Cost = 1_000_000 },
						{ Id = "V2_CrewGold", Name = "Golden Nets 7x", Mult = 7, Cost = 60_000_000 },
					} },
					{ Id = "CrewSpeed", Name = "Crew Boats", Kind = "Speed", Levels = {
						{ Id = "V2_CrewOutboard", Name = "Outboard Motor 2x", Mult = 2, Cost = 4_500 },
						{ Id = "V2_CrewTwin", Name = "Twin Motors 2x", Mult = 2, Cost = 40_000 },
						{ Id = "V2_CrewJet", Name = "Jet Boats 3x", Mult = 3, Cost = 350_000 },
						{ Id = "V2_CrewFoil", Name = "Hydrofoils 4x", Mult = 4, Cost = 20_000_000 },
					} },
				} },
				-- BeltMotor is what starts conveyor income (the first conveyor itself is free), so it is named for that.
				{ Id = "Conveyor", Name = "Conveyors", Base = 25, Unlock = { Id = "BeltMotor", Name = "Belt Motor: Start Sales", Cost = 5_000 }, Lists = {
					{ Id = "Lines", Name = "Conveyor Lines", Kind = "Cash", Levels = {
						{ Id = "BeltLine2", Name = "Conveyor 2 2x", Mult = 2, Cost = 8_000 },
						{ Id = "BeltLine3", Name = "Conveyor 3 3x", Mult = 3, Cost = 50_000 },
						{ Id = "BeltLine4", Name = "Conveyor 4 4x", Mult = 4, Cost = 750_000 },
					} },
					{ Id = "BeltSpeed", Name = "Belt Speed", Kind = "Speed", Levels = {
						{ Id = "V2_BeltGrease", Name = "Belt Grease 2x", Mult = 2, Cost = 10_000 },
						{ Id = "V2_BeltRollers", Name = "Turbo Rollers 3x", Mult = 3, Cost = 150_000 },
						{ Id = "V2_BeltMag", Name = "Mag-Belt 4x", Mult = 4, Cost = 2_500_000 },
						{ Id = "V2_BeltHyper", Name = "Hyper Belt 7x", Mult = 7, Cost = 30_000_000 },
					} },
				} },
				{ Id = "Packing", Name = "Packing & Drying", Base = 400, Unlock = { Id = "Kit_Counter", Name = "Packing Station", Cost = 100_000 }, Lists = {
					{ Id = "Process", Name = "Processing", Kind = "Cash", Levels = {
						{ Id = "BeltIce", Name = "Ice Tunnel 2x", Mult = 2, Cost = 100_000 },
						{ Id = "Kit_DryingRack", Name = "Drying Rack 2x", Mult = 2, Cost = 500_000, After = "Kit_Loft" },
						{ Id = "Kit_FilletLine", Name = "Fillet Line 2x", Mult = 2, Cost = 3_000_000, After = "Kit_Loft" },
						{ Id = "Kit_PackLine", Name = "Packing Line 3x", Mult = 3, Cost = 15_000_000, After = "Kit_Loft" },
						{ Id = "Kit_CoolerLine", Name = "Cooler Line 3x", Mult = 3, Cost = 75_000_000, After = "Kit_Loft" },
					} },
					{ Id = "Loading", Name = "Loading", Kind = "Speed", Levels = {
						{ Id = "BeltAuto", Name = "Auto Loader 2x", Mult = 2, Cost = 200_000 },
						{ Id = "V2_BeltAuto2", Name = "Twin Loaders 3x", Mult = 3, Cost = 2_000_000 },
					} },
					-- STATION WORKERS (23 Dec): one per upstairs station, each needs its station; pads beside the stations
					{ Id = "Workers", Name = "Station Workers", Kind = "Cash", Levels = {
						{ Id = "Worker_Cutter", Name = "Cutter: Packing x1.25", Mult = 1.25, Cost = 6_000_000, After = "Kit_FilletLine" },
						{ Id = "Worker_Filleter", Name = "Filleter: Packing x1.25", Mult = 1.25, Cost = 10_000_000, After = "Kit_FilletLine" },
						{ Id = "Worker_Packer", Name = "Packer: Packing x1.25", Mult = 1.25, Cost = 35_000_000, After = "Kit_PackLine" },
						{ Id = "Worker_Cooler", Name = "Cooler Hand: Packing x1.25", Mult = 1.25, Cost = 100_000_000, After = "Kit_CoolerLine" },
					} },
				} },
			},
			-- the shack kit pieces (Kit_WallFront .. Kit_LoftTrim) keep their current prices ($15 .. $1.5K)
			-- Priced home pieces (22 Dec, early-game pricing). No income of their own. Only ClearDebris, Kit_Deck (workshop floor)
			-- and SellStand (first conveyor) stay free. The Dock_* pads are the "Dock Fishers" source (priced in its table below).
			BuildCost = { Kit_Stairs = 0, Kit_Pier = 150, Deco_NoticeBoard = 100, Deco_RodRack = 175, Deco_SeaMap = 2_500_000, Deco_TrophyShelf = 6_000 },
			-- small decor perks (DATA ONLY, not wired yet): fraction bonuses for whoever builds the effect
			DecoPerks = { Deco_RodRack = { Luck = 0.05 }, Deco_SeaMap = { Luck = 0.10 }, Deco_NoticeBoard = { Cash = 0.05 } },
		},
		{ Id = "River", Chart = { Id = "Chart_River", Cost = 40_000_000 },
			Sources = {
				{ Id = "RiverCrew", Name = "River Crew", Base = 40_000, Unlock = { Id = "River_Crew", Name = "River Crew", Cost = 20_000_000 }, Lists = {
					{ Id = "RiverCrewCash", Name = "River Cargo", Kind = "Cash", Levels = {
						{ Id = "V2_RCrewRacks", Name = "Canoe Racks 2x", Mult = 2, Cost = 20_000_000 },
						{ Id = "V2_RCrewBarge", Name = "River Barge 3x", Mult = 3, Cost = 150_000_000 },
						{ Id = "V2_RCrewSteam", Name = "Steam Barge 7x", Mult = 7, Cost = 2_500_000_000 },
					} },
					{ Id = "RiverCrewSpeed", Name = "River Boats", Kind = "Speed", Levels = {
						{ Id = "V2_RCrewPaddle", Name = "Paddle Boats 2x", Mult = 2, Cost = 40_000_000 },
						{ Id = "V2_RCrewRapids", Name = "Rapids Rafts 3x", Mult = 3, Cost = 500_000_000 },
					} },
				} },
				-- SMOKEHOUSE room: prep table, smoke ovens 1-3 (3x each), drying racks
				{ Id = "Smokehouse", Name = "Smokehouse", Base = 120_000, Unlock = { Id = "River_PrepTable", Name = "Prep Table", Cost = 50_000_000, After = "River_Floor" }, Lists = {
					{ Id = "Ovens", Name = "Smoke Ovens", Kind = "Cash", Levels = {
						{ Id = "River_Oven1", Name = "Smoke Oven 1 3x", Mult = 3, Cost = 250_000_000 },
						{ Id = "River_Oven2", Name = "Smoke Oven 2 3x", Mult = 3, Cost = 2_000_000_000 },
						{ Id = "River_Oven3", Name = "Smoke Oven 3 3x", Mult = 3, Cost = 20_000_000_000 },
					} },
					{ Id = "Racks", Name = "Drying Racks", Kind = "Speed", Levels = {
						{ Id = "River_Racks1", Name = "Drying Racks 2x", Mult = 2, Cost = 60_000_000 },
						{ Id = "River_Racks2", Name = "Big Drying Racks 2x", Mult = 2, Cost = 400_000_000 },
						{ Id = "River_PrepTable2", Name = "Second Prep Table 3x", Mult = 3, Cost = 6_000_000_000 },
					} },
				} },
				-- FISH MARKET room: counters 1-2 with NPC shoppers, display fridge, price sign
				{ Id = "Market", Name = "Fish Market", Base = 400_000, Unlock = { Id = "River_Counter1", Name = "Market Counter", Cost = 250_000_000, After = "River_WallFront" }, Lists = {
					{ Id = "MarketCash", Name = "Market Prices", Kind = "Cash", Levels = {
						{ Id = "River_Fridge", Name = "Display Fridge 2x", Mult = 2, Cost = 250_000_000 },
						{ Id = "River_PriceSign", Name = "Price Sign 3x", Mult = 3, Cost = 2_000_000_000 },
						{ Id = "River_Labels", Name = "Fancy Labels 4x", Mult = 4, Cost = 30_000_000_000 },
					} },
					{ Id = "MarketSpeed", Name = "Shoppers", Kind = "Speed", Levels = {
						{ Id = "River_Counter2", Name = "Market Counter 2 2x", Mult = 2, Cost = 500_000_000 },
						{ Id = "River_Shoppers", Name = "NPC Shoppers 3x", Mult = 3, Cost = 7_500_000_000 },
					} },
				} },
				-- FISH-FRY GRILL (on the porch)
				{ Id = "Grill", Name = "Fish-Fry Grill", Base = 2_000_000, Unlock = { Id = "River_Grill", Name = "Fish-Fry Grill", Cost = 1_500_000_000, After = "River_Porch" }, Lists = {
					{ Id = "GrillCash", Name = "Grill Menu", Kind = "Cash", Levels = {
						{ Id = "River_GrillOil", Name = "Hot Oil 2x", Mult = 2, Cost = 1_500_000_000 },
						{ Id = "River_GrillBatter", Name = "Secret Batter 3x", Mult = 3, Cost = 12_000_000_000 },
						{ Id = "River_GrillGold", Name = "Golden Fry 4x", Mult = 4, Cost = 60_000_000_000 },
					} },
					{ Id = "GrillSpeed", Name = "Fryers", Kind = "Speed", Levels = {
						{ Id = "River_GrillDouble", Name = "Double Fryer 2x", Mult = 2, Cost = 3_000_000_000 },
					} },
				} },
			},
			-- LOOKOUT (in Lodge stage 5's tower): a rare school every 4 min doubles ALL River income for 60 s (avg x1.25)
			Boost = { Id = "Lookout", Name = "Lookout (rare schools)", Levels = {
				{ Id = "River_Lookout", Name = "Lookout: Rare Schools x2", Mult = 1.25, Cost = 50_000_000_000, After = "Lodge_Wings",
					Event = { Every = 240, Seconds = 60, Mult = 2 } },
			} },
			-- cabin + lodge pieces (no income; the flat Lodge +4%/stage is gone in V2). Shown one at a time, as now.
			BuildCost = { River_Foundation = 6_000_000, River_Floor = 10_000_000, River_WallBack = 15_000_000, River_WallLeft = 25_000_000,
				River_WallRight = 40_000_000, River_WallFront = 60_000_000, River_Windows = 100_000_000, River_Roof = 150_000_000,
				River_Chimney = 250_000_000, River_Porch = 400_000_000, River_Dock = 600_000_000, River_Lanterns = 1_000_000_000,
				Lodge_StoneBase = 1_500_000_000, Lodge_Deck = 2_500_000_000, Lodge_Stairs = 4_000_000_000, Lodge_GreatRoom = 7_500_000_000,
				Lodge_Wings = 10_000_000_000, Lodge_Terrace = 20_000_000_000 },
		},
	},
	-- next chart after River (Lake island not designed yet; price keeps the ~1000x-per-island ladder)
	ChartPrices = { Chart_River = 40_000_000, Chart_Lake = 40_000_000_000 },

	-- PEARLS (replace the flat +50% per rebirth). Rebirth still needs the BusinessGoals (River chart).
	-- Pearls for a run = floor(Scale * (cash earned this run / Unit) ^ Power); each Pearl ever earned = +BonusEach cash.
	-- ~$100M earned (Pond done) = 10 Pearls = x1.5 (same as today's first rebirth); ~$600B (River done) = 180 = x10.
	Pearls = { Scale = 10, Unit = 100_000_000, Power = 1 / 3, BonusEach = 0.05, BigGainRatio = 10, BigGainText = "Big catch!" },
	-- Pearl powers: bought with Pearls, kept forever (spending Pearls does NOT lower the cash bonus: it uses lifetime Pearls).
	Powers = {
		{ Id = "FastCrew", Name = "Faster Crew", Desc = "All crews +25% speed per level", Per = 0.25, Costs = { 5, 15, 40, 100, 250 } },
		{ Id = "Luck", Name = "Lucky Hooks", Desc = "+20% fishing luck per level", Per = 0.2, Costs = { 5, 12, 30, 75, 180 } },
		{ Id = "OfflineCash", Name = "Offline Cash", Desc = "Earn 10% of your income per level while away (max 4 h)", Per = 0.1, MaxHours = 4, Costs = { 10, 30, 80, 200, 500 } },
		{ Id = "AutoBuy", Name = "Auto-Buy", Desc = "Buys the cheapest upgrade for you (toggle)", Costs = { 25 } },
		{ Id = "HeadStart", Name = "Head Start", Desc = "Start each run with $1K / $100K / $10M", Money = { 1_000, 100_000, 10_000_000 }, Costs = { 8, 40, 200 } },
	},
	-- TIDES: second reset layer. STUB ONLY: not built, numbers are placeholders.
	Tides = { Enabled = false, Name = "Tide", MinLifetimePearls = 1_000, Formula = "floor(sqrt(lifetimePearls / 1000))",
		MultEach = 2, Resets = { "money", "buttons", "pearls", "powers" }, Keeps = { "index", "cosmetics", "waters", "tides" } },
} :: any
do -- station workers OFF: drop the whole list; Cooler Hand OFF: drop its level (no pad, no panel item)
	for _, src in GameConfig.V2.Islands[1].Sources do
		for li = #src.Lists, 1, -1 do
			local list = src.Lists[li]
			if list.Id == "Workers" then
				if not GameConfig.StationWorkers.Enabled then
					table.remove(src.Lists, li)
				elseif not GameConfig.StationWorkers.Cooler then
					for i = #list.Levels, 1, -1 do
						if list.Levels[i].Id == "Worker_Cooler" then table.remove(list.Levels, i) end
					end
				end
			end
		end
	end
end
-- DOCK IN STEPS (22 Dec, dock builder): "Dock Fishers" = deckhands fishing off your piers and boats.
-- Main Pier starts it (after the starter jetty Kit_Pier); piers add berths (more fish), boats add a deckhand each
-- (more fish), lanterns + cargo pay a bit more per fish.
-- FINAL PRICES (22 Dec, early-game pricing worker): Main Pier ~min 9 (it also gates the Dock Crew), side piers + lanterns
-- fill the gaps around the crew (min 10-20), boats + cargo are mid-Pond buys. Small source on purpose (~$430/s complete).
-- When Pond BuildCost prices a Dock_* id, that price wins here too (so Economy.Cost and the pad agree).
table.insert(GameConfig.V2.Islands[1].Sources, { Id = "Dock", Name = "Dock Fishers", Base = 6, Needs = "CrewHire", --[[ no deckhand income before the Dock Crew (Daniel: crew is the big moment) ]] Unlock = { Id = "Dock_MainPier", Name = "Main Pier", Cost = 600, After = "Kit_Pier" }, Lists = {
	{ Id = "DockPiers", Name = "Side Piers", Kind = "Speed", Levels = {
		{ Id = "Dock_LeftPier", Name = "Left Pier 2x", Mult = 2, Cost = 1_200 },
		{ Id = "Dock_RightPier", Name = "Right Pier 2x", Mult = 2, Cost = 3_500 },
	} },
	{ Id = "DockBoats", Name = "Dock Boats", Kind = "Speed", Levels = {
		{ Id = "Dock_Boat1", Name = "Teal Skiff 2x", Mult = 2, Cost = 15_000, After = "Dock_LeftPier" },
		{ Id = "Dock_Boat2", Name = "Red Skiff 2x", Mult = 2, Cost = 60_000, After = "Dock_LeftPier" },
		{ Id = "Dock_Boat3", Name = "Cabin Boat 2x", Mult = 2, Cost = 250_000, After = "Dock_RightPier" },
	} },
	{ Id = "DockHarbor", Name = "Harbor", Kind = "Cash", Levels = {
		{ Id = "Dock_Lanterns", Name = "Lanterns & Ropes 1.5x", Mult = 1.5, Cost = 6_000, After = "Dock_RightPier" },
		{ Id = "Dock_Cargo", Name = "Dock Cargo 1.5x", Mult = 1.5, Cost = 1_000_000, After = "Dock_RightPier" },
	} },
} })
do
	local pond = GameConfig.V2.Islands[1]
	local dock = pond.Sources[#pond.Sources]
	local priced = pond.BuildCost or {}
	if priced[dock.Unlock.Id] then dock.Unlock.Cost = priced[dock.Unlock.Id] end
	for _, list in dock.Lists do
		for _, lv in list.Levels do
			if priced[lv.Id] then lv.Cost = priced[lv.Id] end
		end
	end
end
-- Lookups for the two pending build jobs (other workers read these; costs/effects come from the tables above).
-- LoftLines: Id -> { Cost, Mult, Source }. RiverRooms: Id -> { Room, Cost, Mult, Kind, Source }.
GameConfig.V2.LoftLines = {} :: { [string]: any }
GameConfig.V2.RiverRooms = {} :: { [string]: any }
for _, isl in GameConfig.V2.Islands do
	for _, src in isl.Sources do
		if src.Unlock and isl.Id == "River" then
			GameConfig.V2.RiverRooms[src.Unlock.Id] = { Room = src.Name, Name = src.Unlock.Name, Cost = src.Unlock.Cost, Kind = "Unlock", Income = src.Base, Source = src.Id }
		end
		for _, list in src.Lists do
			for _, lv in list.Levels do
				if lv.Id == "Kit_FilletLine" or lv.Id == "Kit_PackLine" or lv.Id == "Kit_CoolerLine" then
					GameConfig.V2.LoftLines[lv.Id] = { Name = lv.Name, Cost = lv.Cost, Mult = lv.Mult, Kind = list.Kind, Source = src.Id }
				elseif isl.Id == "River" then
					GameConfig.V2.RiverRooms[lv.Id] = { Room = src.Name, Name = lv.Name, Cost = lv.Cost, Mult = lv.Mult, Kind = list.Kind, Source = src.Id }
				end
			end
		end
	end
	if isl.Boost then
		for _, lv in isl.Boost.Levels do
			GameConfig.V2.RiverRooms[lv.Id] = { Room = isl.Boost.Name, Name = lv.Name, Cost = lv.Cost, Mult = lv.Mult, Kind = "Boost", Event = lv.Event }
		end
	end
end

-- Save migration switch (go-live 22 Dec). Daniel 13:54: "Fresh start at $0" -> true.
-- true = the one-time V2 upgrade sets cash to 0 and resets the run like a rebirth (keeps owned rods, codes, index,
-- cosmetics, Robux items; old waters except V2-chart islands). false = keep cash and buttons.
GameConfig.V2.MigrationResetsMoney = true

-- V2 lookups used by VisibleButtons / RiverVisible (GameConfig can't require Economy: Economy requires GameConfig).
-- V2Find: id -> { Def, List?, Index?, Source?, Island }
GameConfig.V2Find = {} :: { [string]: any }
for _, isl in GameConfig.V2.Islands do
	for _, src in isl.Sources do
		if src.Unlock then GameConfig.V2Find[src.Unlock.Id] = { Def = src.Unlock, Source = src, Island = isl } end
		for _, list in src.Lists do
			for i, lv in list.Levels do
				GameConfig.V2Find[lv.Id] = { Def = lv, List = list, Index = i, Source = src, Island = isl }
			end
		end
	end
	if isl.Boost then
		for i, lv in isl.Boost.Levels do
			GameConfig.V2Find[lv.Id] = { Def = lv, List = isl.Boost, Index = i, Island = isl }
		end
	end
end
-- nil = not a V2 level/unlock; otherwise can it be bought right now (island open, previous level, unlock, After piece)
function GameConfig.V2Gate(id: string, owned: { [string]: boolean }): boolean?
	local e = GameConfig.V2Find[id]
	if not e then return nil end
	if owned[id] then return false end
	if e.Island.Chart and not owned[e.Island.Chart.Id] then return false end
	if e.Def.After and not owned[e.Def.After] then return false end
	if e.List then
		if e.Index > 1 and not owned[e.List.Levels[e.Index - 1].Id] then return false end
		if e.Source and not e.Source.Unlocked and not owned[e.Source.Unlock.Id] then return false end
	end
	return true
end

-- V2 live: every existing pad that V2 reprices shows the V2 price/name everywhere (pads, guide, goal line, Sea Map).
if GameConfig.EconomyV2 then
	for id, e in GameConfig.V2Find do
		local b = GameConfig.ButtonById[id] :: any
		if b then
			b.Cost = e.Def.Cost
			if b.Kind == "Rod" then
				local r = GameConfig.RodById[b.Rod]
				if r then r.Price = e.Def.Cost end
			else
				b.Name = e.Def.Name
				local src = e.Source
				b.Desc = if e.List and src then string.format("%s income x%s", src.Name, tostring(e.Def.Mult))
					elseif src then string.format("Starts %s: $%s/s", src.Name, tostring(src.Base))
					else b.Desc
			end
		end
	end
	for _, isl in GameConfig.V2.Islands do
		for id, cost in (isl.BuildCost or {}) do
			local b = GameConfig.ButtonById[id] :: any
			if b then
				b.Cost = cost
				b.Desc = string.gsub(b.Desc or "", " %(%+4%% sales%)", "")
			end
		end
	end
	-- Dock Crew waits for the main pier pad; until the dock builder's Dock_MainPier exists it waits for the Marina (Kit_Pier)
	local crewUnlock = GameConfig.V2.Islands[1].Sources[2].Unlock
	if crewUnlock.After and not GameConfig.ButtonById[crewUnlock.After] then crewUnlock.After = "Kit_Pier" end
	for id, cost in GameConfig.V2.ChartPrices do
		local b = GameConfig.ButtonById[id] :: any
		if b then
			b.Cost = cost
			local w = b.Water and GameConfig.WaterById[b.Water]
			if w then w.Price = cost end
		end
	end
end

---------------------------------------------------------------------
-- NIGHT FISHING (22 Dec, night worker). One shared server day/night cycle (Server.Night). Night is only a look
-- until you buy the LIGHTHOUSE (late Pond, after Mag-Belt): then nights bring 6 glowing night-only fish (keys
-- "Night_1".."Night_6", their own Index page), a beam hot spot on the water and the night pads below.
-- Night pads only pay AT NIGHT (they say so) and never lower income: every bonus is added on top.
-- NOT part of GameConfig.V2 on purpose: the V2 sim / harness pacing is unchanged when night is ignored.
-- Prices sit on the V2 curve (~1.5-3 min of income where each pad appears; sim: Lighthouse at ~min 40, $30-50K/s).
---------------------------------------------------------------------
GameConfig.Night = {
	DaySeconds = 480, -- 8 min day
	NightSeconds = 240, -- 4 min night
	FadeSeconds = 30, -- dusk at the end of the day, dawn at the end of the night (smooth blend)
	FishChance = 0.2, -- share of night casts (Lighthouse owned) that hook a glowing night fish
	NightLuck = 1.25, -- luck x at night with the Lighthouse
	HotSpot = { Radius = 16, Seconds = 60, FishMult = 2, Luck = 1.5 }, -- beam-marked spot: x2 night fish chance, x1.5 luck
	FishBaseValue = 40, -- night fish value base (River fish use 20, Pond 5)
}
GameConfig.NightFish = {
	{ Name = "Glowfin Minnow", MinW = 0.1, MaxW = 0.8, Body = rgb(40, 190, 210), Accent = rgb(150, 255, 235), Shape = "Fish", Size = 1.6, Tier = 2, Glow = true },
	{ Name = "Lantern Perch", MinW = 0.3, MaxW = 2.5, Body = rgb(255, 160, 60), Accent = rgb(255, 240, 140), Shape = "Fish", Size = 2, Tier = 2, Glow = true },
	{ Name = "Moonscale Carp", MinW = 1, MaxW = 14, Body = rgb(200, 215, 255), Accent = rgb(110, 170, 255), Shape = "Fish", Size = 2.6, Tier = 3, Glow = true },
	{ Name = "Starry Eel", MinW = 1, MaxW = 9, Body = rgb(60, 40, 140), Accent = rgb(255, 240, 120), Shape = "Eel", Size = 3.2, Tier = 4, Glow = true },
	{ Name = "Firefly Pike", MinW = 2, MaxW = 18, Body = rgb(60, 95, 45), Accent = rgb(205, 255, 90), Shape = "Long", Size = 3.4, Tier = 5, Glow = true },
	{ Name = "Aurora Koi", MinW = 1, MaxW = 12, Body = rgb(250, 140, 220), Accent = rgb(90, 240, 255), Shape = "Fish", Size = 2.8, Tier = 6, Glow = true },
} :: { any }
-- Pseudo water for the night fish (NOT in GameConfig.Waters: no chart, no 8/8 bonus, no Sea Map entry)
GameConfig.NightWater = { Id = "Night", Name = "Night Waters", Emoji = "🌙", BaseValue = GameConfig.Night.FishBaseValue,
	WaterColor = rgb(40, 60, 140), Price = 0, Fish = GameConfig.NightFish } :: any
-- Night pads (home island, on Lighthouse Point beside your dock). Effects only count at night:
-- Income = + share of your whole $/s, Luck / Speed = fishing x, FishChance = night fish chance x, HotSpot = hot spot size x.
GameConfig.NightButtons = {
	{ Id = "Night_Lighthouse", Name = "Lighthouse", Cost = 4_000_000, After = "V2_BeltMag", Desc = "🌙 Night fishing! 6 glowing fish + a beam hot spot. +20% income AT NIGHT", Income = 0.2 },
	{ Id = "Night_DockGlow", Name = "Shore Lamps", Cost = 6_000_000, Desc = "🌙 Lamps light your shore. +25% income AT NIGHT", Income = 0.25 },
	{ Id = "Night_GlowBait", Name = "Glow Bait Stand", Cost = 10_000_000, Desc = "🌙 AT NIGHT: +50% luck, 20% faster bites", Luck = 1.5, Speed = 0.8 },
	{ Id = "Night_MoonSign", Name = "Moon Sign", Cost = 18_000_000, Desc = "🌙 A glowing moon sign. +25% income AT NIGHT", Income = 0.25 },
	{ Id = "Night_NightCrew", Name = "Night Crew Hut", Cost = 30_000_000, Desc = "🌙 Your crew works by lamplight. +40% income AT NIGHT", Income = 0.4 },
	{ Id = "Night_Fireflies", Name = "Firefly Garden", Cost = 50_000_000, Desc = "🌙 Fireflies draw a crowd. +25% income AT NIGHT", Income = 0.25 },
	{ Id = "Night_StarNet", Name = "Starlight Nets", Cost = 80_000_000, Desc = "🌙 AT NIGHT: x1.5 glowing fish chance", FishChance = 1.5 },
	{ Id = "Night_BeaconLens", Name = "Beacon Lens", Cost = 120_000_000, Desc = "🌙 Bigger hot spot (x1.5). +25% income AT NIGHT", Income = 0.25, HotSpot = 1.5 },
} :: { any }
for _, b in GameConfig.NightButtons do
	b.Kind, b.Tier, b.Night = "Piece", 1, true
	table.insert(GameConfig.Buttons, b)
	GameConfig.ButtonById[b.Id] = b
	GameConfig.ButtonIndex[b.Id] = #GameConfig.Buttons
end
function GameConfig.IsNightId(id: string): boolean
	return id:sub(1, 6) == "Night_"
end
do -- night pads never block a tier and are never the rod / chart pick
	local baseOptional = GameConfig.IsOptional
	function GameConfig.IsOptional(id: string): boolean
		return GameConfig.IsNightId(id) or baseOptional(id)
	end
end
-- Summed night effect of the owned night pads: Income adds up, the multipliers multiply.
function GameConfig.NightEffect(bought: { [string]: boolean }, kind: string): number
	local add = kind == "Income"
	local v = if add then 0 else 1
	if not bought or not bought.Night_Lighthouse then return v end
	for _, b in GameConfig.NightButtons do
		local e = b[kind]
		if bought[b.Id] and type(e) == "number" then
			if add then v += e else v *= e end
		end
	end
	return v
end
-- Night pads open now: the Lighthouse once its After is owned; then the next two night pads in order.
function GameConfig.NightVisible(bought: { [string]: boolean }): { ButtonDef }
	local out: { ButtonDef } = {}
	if not GameConfig.EconomyV2 then return out end
	local lh = GameConfig.NightButtons[1]
	if not bought[lh.Id] then
		if bought[lh.After] then table.insert(out, lh) end
		return out
	end
	for i = 2, #GameConfig.NightButtons do
		local b = GameConfig.NightButtons[i]
		if not bought[b.Id] then
			table.insert(out, b)
			if #out >= 2 then break end
		end
	end
	return out
end
do -- the plot shows the night pads next to the normal ones
	local baseVisible = GameConfig.VisibleButtons
	function GameConfig.VisibleButtons(bought: { [string]: boolean }, rebirths: number): { ButtonDef }
		local out = baseVisible(bought, rebirths)
		for _, b in GameConfig.NightVisible(bought) do
			table.insert(out, b)
		end
		return out
	end
end

---------------------------------------------------------------------
-- GUIDE NEXT (22 Dec, guide worker). The ONE "what should I do next" pick under EconomyV2, used by the guide arrow
-- (GoalGuide), the top hint (GameUI), the task card's Next line and the Notice Board NEXT note.
-- Rule: a free / forced chain pad first. Else the pool = every pad visible on the plot + the Upgrades-panel upgrades
-- (V2 levels with no pad). "Main" items earn or progress (V2 levels, rods, business goals like the jetty, the house
-- shell); the rest is side decor (furniture, blaster, loft...). Reach = cash now + GuideWindow s of income (+ an
-- estimate of hand-caught sales). Pick: the cheapest main item within reach; else a side item within reach that costs
-- at most GuideSideShare of the cheapest main item (cheap filler while saving); else the cheapest main item (save for
-- it). The business goals are in the main pool, so e.g. the $5K Belt Motor only wins when nothing cheaper is open.
-- `d` = the client snapshot (buttons, rebirths, money, income, nextButton). Returns (def {Id, Name, Cost}, isPanelUpgrade).
-- Non-V2: d.nextButton as before.
---------------------------------------------------------------------
GameConfig.GuideFishRate = 2 -- rough $/s from selling hand-caught fish with no upgrades (x the owned Stand / rod levels)
GameConfig.GuideWindow = 75 -- seconds of income that count as "soon"
GameConfig.GuideSideShare = 0.25 -- side decor is suggested only when it costs <= this share of the next main item
GameConfig.GuideShell = { Kit_WallFront = true, Kit_WallLeft = true, Kit_WallBack = true, Kit_WallRight = true, Kit_Door = true,
	Kit_Window1 = true, Kit_Window2 = true, Kit_Window3 = true, Kit_Window4 = true, Kit_Gable = true, Kit_RoofLeft = true,
	Kit_RoofRight = true, Kit_PorchRoof = true }
-- LEFTOVERS (23 Dec, guide worker; bug: a billionaire saw "Open Upgrades • Price Board 2x $75"). An item that costs less than
-- the cut = max(GuideLeftoverSeconds of income, GuideLeftoverMoneyShare of cash) AND that you can afford right now is a
-- "leftover": never shown alone.
-- >= 2 leftover Upgrades-panel items -> one pseudo pick "Buy all cheap upgrades (N)" (Id GuideBuyCheap, Ids = the list,
-- panel pick, so the Upgrades badge lights and the panel's "Buy all cheap" button buys them server-side via BuyUpgrade).
-- Else the leftovers leave the pool and the usual rule picks the next item that matters (if every item is a leftover:
-- the priciest main item, i.e. the one that matters most). The rule is OFF while the cut is under GuideLeftoverMin, so the first ~15+ min (income < ~$170/s,
-- cash < $1M) pick exactly as before.
GameConfig.GuideLeftoverSeconds = 60
GameConfig.GuideLeftoverMoneyShare = 0.01
GameConfig.GuideLeftoverMin = 10_000
function GameConfig.GuideLeftoverCut(d: any): number
	local cut = math.max((tonumber(d.income) or 0) * GameConfig.GuideLeftoverSeconds, (tonumber(d.money) or 0) * GameConfig.GuideLeftoverMoneyShare)
	return if cut >= GameConfig.GuideLeftoverMin then cut else 0
end
-- Upgrades-panel leftovers right now (ids, cheapest first) and their total. `d` needs buttons, money, income.
function GameConfig.GuideCheapUpgrades(d: any): ({ string }, number)
	local cut = GameConfig.GuideLeftoverCut(d)
	local list: { any } = {}
	if cut <= 0 or type(d.buttons) ~= "table" then return {}, 0 end
	for id, e in GameConfig.V2Find do
		local cost = e.Def.Cost or 0
		if not GameConfig.ButtonById[id] and cost > 0 and cost < cut and cost <= (tonumber(d.money) or 0) and GameConfig.V2Gate(id, d.buttons) == true then
			table.insert(list, { id = id, cost = cost })
		end
	end
	table.sort(list, function(a, b) return a.cost < b.cost or (a.cost == b.cost and a.id < b.id) end)
	local ids, total = {}, 0
	for _, x in list do
		table.insert(ids, x.id)
		total += x.cost
	end
	return ids, total
end
function GameConfig.GuideNext(d: any): (any?, boolean)
	if type(d) ~= "table" or type(d.buttons) ~= "table" then return nil, false end
	if not GameConfig.EconomyV2 then
		return (if d.nextButton then GameConfig.ButtonById[d.nextButton] else nil), false
	end
	local owned = d.buttons
	local cands: { any } = {}
	for _, b in GameConfig.VisibleButtons(owned, tonumber(d.rebirths) or 0) do
		if b and not owned[b.Id] and not b.Hidden then
			if (b.Cost or 0) <= 0 then return b, false end -- free / forced chain pad
			table.insert(cands, { def = b, up = false })
		end
	end
	for id, e in GameConfig.V2Find do -- Upgrades-panel items (no pad on the plot)
		if not GameConfig.ButtonById[id] and GameConfig.V2Gate(id, owned) == true then
			table.insert(cands, { def = { Id = id, Name = e.Def.Name, Cost = e.Def.Cost }, up = true })
		end
	end
	if #cands == 0 then return nil, false end
	local cut = GameConfig.GuideLeftoverCut(d)
	if cut > 0 then -- leftovers: never shown alone (see GuideLeftoverCut above)
		local cheap, total = GameConfig.GuideCheapUpgrades(d)
		if #cheap >= 2 then
			return { Id = "GuideBuyCheap", Name = string.format("Buy all cheap upgrades (%d)", #cheap), Cost = total, Ids = cheap, Bundle = true }, true
		end
		local money = tonumber(d.money) or 0
		local keep, top = {}, nil
		for _, c in cands do
			local cost = c.def.Cost or 0
			if cost >= cut or cost > money then
				table.insert(keep, c)
			elseif not top or cost > (top.def.Cost or 0) then
				top = c
			end
		end
		if #keep > 0 then
			cands = keep
		elseif top then -- everything left is a leftover: the priciest main item (else the priciest item)
			local main = nil
			for _, c in cands do
				local isMain = c.up or GameConfig.V2Find[c.def.Id] ~= nil or c.def.Kind == "Rod" or GameConfig.GuideShell[c.def.Id] == true
					or table.find(GameConfig.BusinessGoals, c.def.Id) ~= nil
				if isMain and (not main or (c.def.Cost or 0) > (main.def.Cost or 0)) then main = c end
			end
			local p = main or top
			return p.def, p.up == true
		end
	end
	local fish = GameConfig.GuideFishRate
	for _, list in GameConfig.V2.Islands[1].Sources[1].Lists do -- "Your Fishing": Stand prices + rods
		for _, lv in list.Levels do
			if owned[lv.Id] then fish *= (lv.SimMult or lv.Mult or 1) end
		end
	end
	local reach = (tonumber(d.money) or 0) + ((tonumber(d.income) or 0) + fish) * GameConfig.GuideWindow
	local function earns(c: any): boolean
		return c.up or GameConfig.V2Find[c.def.Id] ~= nil or c.def.Kind == "Rod" or GameConfig.GuideShell[c.def.Id] == true
			or table.find(GameConfig.BusinessGoals, c.def.Id) ~= nil
	end
	local function better(a: any, b: any): boolean -- cheaper, then pads before panel items, then id
		if a.def.Cost ~= b.def.Cost then return a.def.Cost < b.def.Cost end
		if a.up ~= b.up then return not a.up end
		return a.def.Id < b.def.Id
	end
	local mainNext, sideNext = nil, nil -- cheapest of each kind
	for _, c in cands do
		if earns(c) then
			if not mainNext or better(c, mainNext) then mainNext = c end
		elseif not sideNext or better(c, sideNext) then
			sideNext = c
		end
	end
	local pick = mainNext or sideNext
	if mainNext and mainNext.def.Cost > reach and sideNext and sideNext.def.Cost <= reach
		and sideNext.def.Cost <= mainNext.def.Cost * GameConfig.GuideSideShare then
		pick = sideNext -- cheap filler while saving for the next main item
	end
	return pick.def, pick.up == true
end
-- V2: the business goals in the order they get bought (price / flow), so the task card never lists the $150
-- Wooden Rod after $100K steps. Same set (RebirthReady only checks membership).
if GameConfig.EconomyV2 then
	local order = { "ClearDebris", "Kit_Deck", "Kit_Stairs", "SellStand", "Kit_Pier", "Rod_Wooden", "Rod_Bamboo", "BeltMotor", "Kit_Counter", "BeltIce", "Chart_River" }
	local same = #order == #GameConfig.BusinessGoals
	for _, id in order do
		if not table.find(GameConfig.BusinessGoals, id) then same = false end
	end
	if same then -- only when the set is unchanged (another worker editing the list keeps theirs)
		table.clear(GameConfig.BusinessGoals)
		for _, id in order do table.insert(GameConfig.BusinessGoals, id) end
	end
end

GameConfig.Freight = { Slots=5, Rate=2.5, Price=250000, Cycle=12 }
return GameConfig
