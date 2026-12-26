--!strict
-- Verbindet RemoteFunctions mit Handlern: Rate-Limit, geladener Spielstand, Fehlerfang.
-- Handler geben (true, Daten?) oder (false, Meldung) zurück.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Net = require(ReplicatedStorage.Shared.Net)

local Remotes = {}

local lastCall: { [Player]: { [string]: number } } = {}

function Remotes.Handle(name: string, cooldown: number, handler: (DataService.Profile, ...any) -> (boolean, any?))
	Net.Functions[name].OnServerInvoke = function(player: Player, ...: any): (boolean, any?)
		local profile = DataService.Get(player)
		if not profile then
			return false, "Dein Spielstand lädt noch ..."
		end
		local calls = lastCall[player]
		if not calls then
			calls = {}
			lastCall[player] = calls
		end
		local now = os.clock()
		if now - (calls[name] or -math.huge) < cooldown then
			return false, "Nicht so schnell!"
		end
		calls[name] = now

		local ok, success, result = pcall(handler, profile, ...)
		if not ok then
			warn(`[Remotes] {name} von {player.Name}: {success}`)
			return false, "Da ist etwas schiefgelaufen."
		end
		return success, result
	end
end

function Remotes.Notify(player: Player, text: string, kind: string?)
	Net.Events.Notify:FireClient(player, text, kind or "Info")
end

Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
end)

return Remotes
