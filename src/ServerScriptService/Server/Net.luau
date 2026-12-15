--!strict
-- Net: creates every remote up front and routes the generic "Request" RemoteFunction.
-- Clients wait for ReplicatedStorage.Remotes.<Name>.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Net = {}

local EVENTS = {
	"Sync", -- S->C full player state
	"Toast", -- S->C short message
	"Reward", -- S->C money gained (for juice)
	"Fishing", -- S->C fishing state changes
	"Cast", -- C->S cast at a point
	"Reel", -- C->S reel minigame result
	"CancelCast", -- C->S reel in early
	"Announce", -- S->C server-wide rare catch
	"Effect", -- S->C play a sound/effect
	"Shoot", -- C->S blaster shot at a point
	"Shot", -- S->C draw a blaster tracer
	"ShowCatch", -- S->C everyone renders a player's catch hold-up pose (visual only)
}

local folder = ReplicatedStorage:FindFirstChild("Remotes")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
end

Net.Events = {} :: { [string]: RemoteEvent }
for _, name in EVENTS do
	local e = folder:FindFirstChild(name) :: RemoteEvent?
	if not e then
		local newEvent = Instance.new("RemoteEvent")
		newEvent.Name = name
		newEvent.Parent = folder
		e = newEvent
	end
	Net.Events[name] = e :: RemoteEvent
end

local requestFn = folder:FindFirstChild("Request") :: RemoteFunction?
if not requestFn then
	local f = Instance.new("RemoteFunction")
	f.Name = "Request"
	f.Parent = folder
	requestFn = f
end

export type Handler = (player: Player, args: any) -> (boolean, string?)
local handlers: { [string]: Handler } = {}

-- Register a handler for Request(action, args). Returns ok, message.
function Net.Handle(action: string, fn: Handler)
	handlers[action] = fn
end

-- Simple rate limit: at most 12 requests per second per player
local buckets: { [Player]: { t: number, n: number } } = {}

;(requestFn :: RemoteFunction).OnServerInvoke = function(player: Player, action: any, args: any)
	if type(action) ~= "string" then
		return { ok = false, msg = "Bad request" }
	end
	local now = os.clock()
	local b = buckets[player]
	if not b or now - b.t > 1 then
		b = { t = now, n = 0 }
		buckets[player] = b
	end
	b.n += 1
	if b.n > 12 then
		return { ok = false, msg = "Slow down!" }
	end
	local fn = handlers[action]
	if not fn then
		return { ok = false, msg = "Unknown action" }
	end
	local success, ok, msg = pcall(fn, player, args)
	if not success then
		warn("[Net] " .. action .. " failed: " .. tostring(ok))
		return { ok = false, msg = "Something went wrong" }
	end
	return { ok = ok == true, msg = msg }
end

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

function Net.Toast(player: Player, text: string, kind: string?)
	Net.Events.Toast:FireClient(player, text, kind or "info")
end

return Net

