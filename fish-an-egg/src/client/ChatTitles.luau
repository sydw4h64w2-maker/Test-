--!strict
-- Zeigt vergebene Titel (Admin-Panel) auch im Chat vor dem Namen: "[👑 VIP] Name: ..."
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config)

local ChatTitles = {}

-- Text vor dem Namen, nil ohne Titel. Sonderzeichen dürfen die Formatierung nicht stören.
function ChatTitles.Prefix(player: Player?): string?
	local name = player and player:GetAttribute("Title")
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local title = Config.Admin.TitleOf(name)
	local safe = name:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	return `<font color="#{title.Color:ToHex()}">[{title.Icon} {safe}]</font> `
end

function ChatTitles.Start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		local prefix = source and ChatTitles.Prefix(Players:GetPlayerByUserId(source.UserId))
		if not prefix then
			return nil
		end
		local properties = Instance.new("TextChatMessageProperties")
		properties.PrefixText = prefix .. message.PrefixText
		return properties
	end
end

return ChatTitles
