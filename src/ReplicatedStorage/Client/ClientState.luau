--!strict
-- ClientState: the latest player state from the server, shared by every client script.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local syncEvent = Remotes:WaitForChild("Sync") :: RemoteEvent
local requestFn = Remotes:WaitForChild("Request") :: RemoteFunction

local ClientState = {}
ClientState.Data = nil :: { [string]: any }?

local changed = Instance.new("BindableEvent")
ClientState.Changed = changed.Event -- fires (data)

local openPanel = Instance.new("BindableEvent")
ClientState.OpenPanelRequested = openPanel.Event -- fires (panelName)
function ClientState.OpenPanel(name: string)
	openPanel:Fire(name)
end

syncEvent.OnClientEvent:Connect(function(data)
	ClientState.Data = data
	changed:Fire(data)
end)

-- Calls a server action. Returns ok, message.
function ClientState.Request(action: string, args: any?): (boolean, string?)
	local ok, result = pcall(function()
		return requestFn:InvokeServer(action, args)
	end)
	if not ok or type(result) ~= "table" then
		return false, "Connection problem, try again"
	end
	return result.ok == true, result.msg
end

return ClientState

