--!strict
-- Bait: Grandpa's bait stall. Each bait is a timed boost (bite speed / luck, see GameConfig.Baits).
-- The stall model is workspace.Map.NPCs.BaitStall; every BasePart or Attachment in it named
-- "BaitSpot_<BaitId>" gets a buy prompt. Players get the attributes BaitId / BaitEnds
-- (server time) so every client can make that player's rod glow.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local FishLogic = require(ReplicatedStorage:WaitForChild("FishLogic"))
local Net = require(script.Parent:WaitForChild("Net"))
local Data = require(script.Parent:WaitForChild("Data"))

local Bait = {}
local lastBuy: { [Player]: number } = {}

local function syncAttributes(player: Player)
	local d = Data.Get(player) :: any
	local bait = Data.ActiveBait(player)
	if bait and d then
		if player:GetAttribute("BaitId") ~= bait.Id then
			player:SetAttribute("BaitId", bait.Id)
		end
		if player:GetAttribute("BaitEnds") ~= d.baitEnds then
			player:SetAttribute("BaitEnds", d.baitEnds)
		end
	elseif player:GetAttribute("BaitId") ~= nil then
		player:SetAttribute("BaitId", nil)
		player:SetAttribute("BaitEnds", nil)
	end
end

function Bait.Buy(player: Player, baitId: string): (boolean, string?)
	local def = GameConfig.BaitById[baitId]
	local d = Data.Get(player) :: any
	if not def or not d then
		return false, nil
	end
	local now = os.clock()
	if lastBuy[player] and now - lastBuy[player] < 0.5 then
		return false, nil
	end
	lastBuy[player] = now
	local t = os.time()
	local active = Data.ActiveBait(player)
	local start = if active and active.Id == def.Id then d.baitEnds else t
	if start - t >= GameConfig.BaitMaxSeconds then
		return false, string.format("Your %s %s is already full (%d min).", def.Emoji, def.Name, GameConfig.BaitMaxSeconds // 60)
	end
	if not Data.Spend(player, def.Price) then
		return false, string.format("Need %s more for %s", FishLogic.Money(def.Price - d.money), def.Name)
	end
	d.bait = def.Id
	d.baitEnds = math.min(start + def.Seconds, t + GameConfig.BaitMaxSeconds)
	syncAttributes(player)
	Data.Changed(player)
	local msg = if active and active.Id ~= def.Id
		then string.format("%s %s on your hook (replaced %s)! %s for %d min.", def.Emoji, def.Name, active.Name, def.Desc, (d.baitEnds - t) // 60)
		else string.format("%s %s on your hook! %s for %d min.", def.Emoji, def.Name, def.Desc, (d.baitEnds - t + 59) // 60)
	return true, msg
end

local function addPrompts(stall: Instance)
	for _, spot in stall:GetDescendants() do
		local baitId = string.match(spot.Name, "^BaitSpot_(%w+)$")
		local def = baitId and GameConfig.BaitById[baitId]
		if def and (spot:IsA("BasePart") or spot:IsA("Attachment")) and not spot:FindFirstChild("BaitPrompt") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "BaitPrompt"
			prompt.ActionText = string.format("Buy %s", def.Name)
			prompt.ObjectText = string.format("%s %s · %s · %d min", def.Emoji, FishLogic.Money(def.Price), def.Desc, def.Seconds // 60)
			prompt.HoldDuration = 0.25
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("BaitId", def.Id)
			prompt.Parent = spot
		end
	end
end

function Bait.Start()
	local npcs = workspace:WaitForChild("Map"):WaitForChild("NPCs")
	local function watch(child: Instance)
		if child.Name == "BaitStall" then
			addPrompts(child)
		end
	end
	npcs.ChildAdded:Connect(watch)
	for _, child in npcs:GetChildren() do
		watch(child)
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "BaitPrompt" then
			return
		end
		local baitId = prompt:GetAttribute("BaitId")
		if type(baitId) ~= "string" then
			return
		end
		local ok, msg = Bait.Buy(player, baitId)
		if msg then
			Net.Toast(player, msg, if ok then "success" else "error")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastBuy[player] = nil
	end)
	-- keeps the glow attributes right after loading, and clears them when a bait runs out
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local was = player:GetAttribute("BaitId")
				syncAttributes(player)
				if was and not player:GetAttribute("BaitId") then
					Net.Toast(player, "Your bait ran out. Grandpa's stall has more!", "info")
					Data.Changed(player)
				end
			end
			task.wait(1)
		end
	end)
end

return Bait
