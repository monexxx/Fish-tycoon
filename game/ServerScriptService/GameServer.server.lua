--!strict
-- GameServer: boots every server system of [🎣] Fish Tycoon in order.

local Server = script.Parent:WaitForChild("Server")

local Net = require(Server:WaitForChild("Net"))
local Data = require(Server:WaitForChild("Data"))
local Fishing = require(Server:WaitForChild("Fishing"))
local Plots = require(Server:WaitForChild("Plots"))
local Shop = require(Server:WaitForChild("Shop"))
local Combat = require(Server:WaitForChild("Combat"))
local Customers = require(Server:WaitForChild("Customers"))
local Boats = require(Server:WaitForChild("Boats"))
local Cosmetics = require(Server:WaitForChild("Cosmetics"))
local Admin = require(Server:WaitForChild("Admin"))
local Bait = require(Server:WaitForChild("Bait"))
local EconomyV2 = require(Server:WaitForChild("EconomyV2"))
local RiverRooms = require(Server:WaitForChild("RiverRooms"))
local Night = require(Server:WaitForChild("Night"))

-- Systems hook PlayerAdded first, then Data starts loading players.
Fishing.Start()
Plots.Start()
Shop.Start()
Combat.Start()
Customers.Start()
Boats.Start()
Cosmetics.Start()
Admin.Start()
Bait.Start()
EconomyV2.Start()
RiverRooms.Start()
Night.Start()
Data.Start()
require(Server:WaitForChild("Freight")).Start()

Net.Handle("Ping", function()
	return true, nil
end)

-- Studio-only test hook (used for automated playtests; does not exist in live servers)
if game:GetService("RunService"):IsStudio() then
	local modules = { Net = Net, Data = Data, Fishing = Fishing, Plots = Plots, Shop = Shop, Combat = Combat, Customers = Customers, Boats = Boats, Cosmetics = Cosmetics, Admin = Admin, Bait = Bait, EconomyV2 = EconomyV2, RiverRooms = RiverRooms, Night = Night }
	local hook = Instance.new("BindableFunction")
	hook.Name = "_StudioTestHook"
	hook.OnInvoke = function(action: string, ...: any)
		local args = { ... }
		if action == "call" then
			local m = modules[args[1]] :: any
			return m[args[2]](table.unpack(args, 3))
		elseif action == "set" then
			local d = Data.Get(args[1]) :: any
			d[args[2]] = args[3]
			Data.Changed(args[1])
			return true
		elseif action == "get" then
			return Data.Get(args[1])
		end
		return nil
	end
	hook.Parent = game:GetService("ServerStorage")
end

print("[FishTycoon] server ready")
