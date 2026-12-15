--!strict
-- Automatic emote: a happy wave when the server says a house stage is complete.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AutoEmote = require(ReplicatedStorage:WaitForChild("Client"):WaitForChild("AutoEmote"))
local effectEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Effect") :: RemoteEvent

effectEvent.OnClientEvent:Connect(function(kind: string)
	if kind == "HouseWave" then
		task.delay(0.8, function()
			AutoEmote.Play("wave")
		end)
	end
end)

