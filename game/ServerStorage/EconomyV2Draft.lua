-- scratch copy of the V2 tables used while pricing (economy worker). Final tables live in GameConfig.V2.
local function L(id, name, mult, after) return { Id = id, Name = name, Mult = mult, Cost = 0, After = after } end
local V2 = { StartMoney = 25 }
V2.Islands = {
	{ Id = "Pond", Sources = {
		{ Id = "Hand", Name = "Your Fishing", Base = 0.5, Unlocked = true, Lists = {
			{ Id = "Stand", Name = "Fish Stand Prices", Kind = "Cash", Levels = { L("V2_Stand1", "Price Board 2x", 2), L("V2_Stand2", "Chalk Specials 2x", 2), L("V2_Stand3", "Neon Fish Sign 3x", 3), L("V2_Stand4", "Celebrity Chef 4x", 4), L("V2_Stand5", "Golden Scales 7x", 7) } },
			{ Id = "Rods", Name = "Rods", Kind = "Speed", Levels = { L("Rod_Wooden", "Wooden Rod 2x", 2), L("Rod_Bamboo", "Bamboo Rod 3x", 3) } } } },
		{ Id = "Crew", Name = "Dock Crew", Base = 2, Unlock = { Id = "CrewHire", Name = "Hire Dock Crew", Cost = 25, FixedCost = 25 }, Lists = {
			{ Id = "CrewCash", Name = "Crew Cargo", Kind = "Cash", Levels = { L("CrewCrate", "Cargo Crates 2x", 2), L("V2_CrewNets", "Big Nets 3x", 3), L("V2_CrewTrawl", "Trawl Nets 4x", 4), L("V2_CrewGold", "Golden Nets 7x", 7) } },
			{ Id = "CrewSpeed", Name = "Crew Boats", Kind = "Speed", Levels = { L("V2_CrewOutboard", "Outboard Motor 2x", 2), L("V2_CrewTwin", "Twin Motors 2x", 2), L("V2_CrewJet", "Jet Boats 3x", 3), L("V2_CrewFoil", "Hydrofoils 4x", 4) } } } },
		{ Id = "Conveyor", Name = "Conveyors", Base = 25, Unlock = { Id = "BeltMotor", Name = "Turbo Motor", Cost = 0 }, Lists = {
			{ Id = "Lines", Name = "Conveyor Lines", Kind = "Cash", Levels = { L("BeltLine2", "Conveyor 2 2x", 2), L("BeltLine3", "Conveyor 3 3x", 3), L("BeltLine4", "Conveyor 4 4x", 4) } },
			{ Id = "BeltSpeed", Name = "Belt Speed", Kind = "Speed", Levels = { L("V2_BeltGrease", "Belt Grease 2x", 2), L("V2_BeltRollers", "Turbo Rollers 3x", 3), L("V2_BeltMag", "Mag-Belt 4x", 4), L("V2_BeltHyper", "Hyper Belt 7x", 7) } } } },
		{ Id = "Packing", Name = "Packing & Drying", Base = 400, Unlock = { Id = "Kit_Counter", Name = "Packing Station", Cost = 0 }, Lists = {
			{ Id = "Process", Name = "Processing", Kind = "Cash", Levels = { L("BeltIce", "Ice Tunnel 2x", 2), L("Kit_DryingRack", "Drying Rack 2x", 2, "Kit_Loft"), L("Kit_FilletLine", "Fillet Line 2x", 2, "Kit_Loft"), L("Kit_PackLine", "Packing Line 3x", 3, "Kit_Loft"), L("Kit_CoolerLine", "Cooler Line 3x", 3, "Kit_Loft") } },
			{ Id = "Loading", Name = "Loading", Kind = "Speed", Levels = { L("BeltAuto", "Auto Loader 2x", 2), L("V2_BeltAuto2", "Twin Loaders 3x", 3) } } } },
	}, Build = {} },
	{ Id = "River", Chart = { Id = "Chart_River", Name = "Chart: River", Cost = 0 }, Sources = {
		{ Id = "RiverCrew", Name = "River Crew", BaseOfPrev = 0.15, Unlock = { Id = "River_Crew", Name = "River Crew", Cost = 0 }, Lists = {
			{ Id = "RiverCrewCash", Name = "River Cargo", Kind = "Cash", Levels = { L("V2_RCrewRacks", "Canoe Racks 2x", 2), L("V2_RCrewBarge", "River Barge 3x", 3), L("V2_RCrewSteam", "Steam Barge 7x", 7) } },
			{ Id = "RiverCrewSpeed", Name = "River Boats", Kind = "Speed", Levels = { L("V2_RCrewPaddle", "Paddle Boats 2x", 2), L("V2_RCrewRapids", "Rapids Rafts 3x", 3) } } } },
		{ Id = "Smokehouse", Name = "Smokehouse", BaseOfPrev = 0.4, Unlock = { Id = "River_PrepTable", Name = "Prep Table", Cost = 0, After = "River_Floor" }, Lists = {
			{ Id = "Ovens", Name = "Smoke Ovens", Kind = "Cash", Levels = { L("River_Oven1", "Smoke Oven 1 3x", 3), L("River_Oven2", "Smoke Oven 2 3x", 3), L("River_Oven3", "Smoke Oven 3 3x", 3) } },
			{ Id = "Racks", Name = "Drying Racks", Kind = "Speed", Levels = { L("River_Racks1", "Drying Racks 2x", 2), L("River_Racks2", "Big Drying Racks 2x", 2), L("River_PrepTable2", "Second Prep Table 3x", 3) } } } },
		{ Id = "Market", Name = "Fish Market", BaseOfPrev = 1.5, Unlock = { Id = "River_Counter1", Name = "Market Counter", Cost = 0, After = "River_WallFront" }, Lists = {
			{ Id = "MarketCash", Name = "Market Prices", Kind = "Cash", Levels = { L("River_Fridge", "Display Fridge 2x", 2), L("River_PriceSign", "Price Sign 3x", 3), L("River_Labels", "Fancy Labels 4x", 4) } },
			{ Id = "MarketSpeed", Name = "Shoppers", Kind = "Speed", Levels = { L("River_Counter2", "Market Counter 2 2x", 2), L("River_Shoppers", "NPC Shoppers 3x", 3) } } } },
		{ Id = "Grill", Name = "Fish-Fry Grill", BaseOfPrev = 6, Unlock = { Id = "River_Grill", Name = "Fish-Fry Grill", Cost = 0, After = "River_Porch" }, Lists = {
			{ Id = "GrillCash", Name = "Grill Menu", Kind = "Cash", Levels = { L("River_GrillOil", "Hot Oil 2x", 2), L("River_GrillBatter", "Secret Batter 3x", 3), L("River_GrillGold", "Golden Fry 4x", 4) } },
			{ Id = "GrillSpeed", Name = "Fryers", Kind = "Speed", Levels = { L("River_GrillDouble", "Double Fryer 2x", 2) } } } },
	}, Boost = { Id = "Lookout", Name = "Lookout (rare schools)", Levels = {
		{ Id = "River_Lookout", Name = "Lookout Tower", Mult = 1.25, Cost = 0, After = "Lodge_Wings", Desc = "Rare school every 4 min: all River income x2 for 60 s (avg x1.25)" } } },
	Build = {}, BuildInOrder = true, BuildGrowth = 1.6 },
}
V2.FinalChart = { Id = "Chart_Lake", Name = "Chart: Lake", Cost = 0 }
return V2
