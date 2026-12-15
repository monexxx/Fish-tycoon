--!strict
-- Cosmetics: rod skins and bobbers (Style menu). Looks only, never stats.
-- Bought with cash; kept through Rebirth. Old saved `emotes` data is just ignored (emotes are automatic now).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))
local Fishing = require(script.Parent:WaitForChild("Fishing"))
local Plots = require(script.Parent:WaitForChild("Plots"))

local Cosmetics = {}

local FIELDS = {
	Skin = { owned = "skins", current = "skin" },
	Bobber = { owned = "bobbers", current = "bobber" },
} :: { [string]: { owned: string, current: string? } }

local function owns(d: any, kind: string, id: string): boolean
	local item = GameConfig.CosmeticById[kind][id]
	return item ~= nil and (item.Price == 0 or d[FIELDS[kind].owned][id] == true)
end
Cosmetics.Owns = owns

-- Re-applies a changed look right away.
local function apply(player: Player, kind: string)
	if kind == "Skin" then
		Fishing.GiveRod(player)
		Plots.RefreshRack(player)
	end
end

local function parse(args: any): (string?, string?)
	if type(args) ~= "table" or type(args.kind) ~= "string" or type(args.id) ~= "string" then
		return nil, nil
	end
	if not FIELDS[args.kind] or not GameConfig.CosmeticById[args.kind][args.id] then
		return nil, nil
	end
	return args.kind, args.id
end

Net.Handle("BuyCosmetic", function(player, args)
	return false, "Cosmetics are reserved for the Robux shop."
end)

Net.Handle("EquipCosmetic", function(player, args)
	local d = Data.Get(player) :: any
	local kind, id = parse(args)
	if not d or not kind or not id or not FIELDS[kind].current then
		return false, "Unknown item"
	end
	if not owns(d, kind, id) then
		return false, "You don't own that yet"
	end
	local cur = FIELDS[kind].current :: string
	if d[cur] ~= id then
		d[cur] = id
		apply(player, kind)
		Data.Changed(player)
	end
	return true, nil
end)

function Cosmetics.Start()
end

return Cosmetics

