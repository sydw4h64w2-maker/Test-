--!strict
-- Zeigt Bestenlisten-Tag und Titel (Admin-Panel) auch im Chat vor dem Namen: "[💰 #1 GELD] [👑 VIP] Name: ..."
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config)

local ChatTitles = {}

-- Bester Platz auf den Bestenlisten, vom Server als "Money:1" gesetzt
local function rankTag(player: Player?): string
	local value = player and player:GetAttribute("Rank")
	if type(value) == "string" then
		local id, place = value:match("^(%a+):(%d)$")
		local medal = Config.Ranks.Medals[tonumber(place) or 0]
		for _, rank in Config.Ranks.List do
			if medal and rank.Id == id then
				return `<font color="#{medal.Color:Lerp(medal.Fade, 0.4):ToHex()}">[{rank.Icon} #{place} {rank.Tag}]</font> `
			end
		end
	end
	return ""
end

-- Text vor dem Namen, nil ohne Titel. Sonderzeichen dürfen die Formatierung nicht stören.
function ChatTitles.Prefix(player: Player?): string?
	local rank = rankTag(player)
	local name = player and player:GetAttribute("Title")
	if type(name) ~= "string" or name == "" then
		return if rank ~= "" then rank else nil
	end
	local title = Config.Admin.TitleOf(name)
	local safe = name:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	return `{rank}<font color="#{title.Color:ToHex()}">[{title.Icon} {safe}]</font> `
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
