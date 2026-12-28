--!strict
-- TrophyServer (22 Dec): starts Server.Trophies (Angler Trophies) next to GameServer, so GameServer stays untouched.
-- Trophies.Start also picks up players whose data loaded before it ran.
if not require(game:GetService("ReplicatedStorage"):WaitForChild("TrophyConfig")).Enabled then
	return -- Angler Trophies switched off (TrophyConfig.Enabled)
end
local Server = script.Parent:WaitForChild("Server")
local Trophies = require(Server:WaitForChild("Trophies"))
Trophies.Start()

-- Studio-only test hook for automated playtests (never exists in live servers)
if game:GetService("RunService"):IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "_TrophyTestHook"
	hook.OnInvoke = function(fn: string, ...: any)
		return (Trophies :: any)[fn](...)
	end
	hook.Parent = game:GetService("ServerStorage")
end
