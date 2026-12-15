--!strict
-- AutoEmote: tiny automatic emotes the game plays on your own character (no menu, no player control).
-- Uses the default Animate script's PlayEmote (catalog wave / cheer). Short, non-blocking, never errors.

local Players = game:GetService("Players")

local AutoEmote = {}

local player = Players.LocalPlayer

function AutoEmote.Play(name: string): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animate = char and char:FindFirstChild("Animate")
	local pe = animate and animate:FindFirstChild("PlayEmote")
	if not char or not hum or hum.Health <= 0 or not pe or not pe:IsA("BindableFunction") then
		return false
	end
	local ok = pcall(function()
		(pe :: BindableFunction):Invoke(name)
	end)
	if ok then
		char:SetAttribute("AutoEmote_" .. name, ((char:GetAttribute("AutoEmote_" .. name) :: number?) or 0) + 1)
	end
	return ok
end

return AutoEmote

