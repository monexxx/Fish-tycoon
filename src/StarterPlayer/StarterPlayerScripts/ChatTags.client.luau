--!strict
-- ChatTags: gold [VIP] prefix in chat for players with the VIP gamepass (server sets the VIP attribute).

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
	local props = Instance.new("TextChatMessageProperties")
	local source = message.TextSource
	if source then
		local player = Players:GetPlayerByUserId(source.UserId)
		if player and player:GetAttribute("VIP") == true then
			props.PrefixText = "<font color='#FFC828'>[VIP]</font> " .. message.PrefixText
		end
	end
	return props
end

