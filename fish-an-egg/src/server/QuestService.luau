--!strict
-- Tägliche Aufgaben: Belohnungen abholen und Tageswechsel. Gezählt wird in QuestLog.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local DataService = require(script.Parent.DataService)
local FishingService = require(script.Parent.FishingService)
local QuestLog = require(script.Parent.QuestLog)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)

type Profile = DataService.Profile

local QuestService = {}

-- which: Nummer der Aufgabe oder "Bonus"
local function claim(profile: Profile, which: any): (boolean, any?)
	QuestLog.Refresh(profile)
	local quests = profile.Data.Quests
	if which == "Bonus" then
		if quests.Bonus then
			return false, "Schon abgeholt"
		end
		for _, entry in quests.List do
			if entry.Have < entry.Goal then
				return false, "Schaffe zuerst alle Aufgaben"
			end
		end
		quests.Bonus = true
		DataService.Mark(profile, "Quests")
		FishingService.GiveEgg(profile, quests.Egg)
		return true, Config.Eggs[quests.Egg].Name
	end
	local entry = if type(which) == "number" then quests.List[which] else nil
	local quest = entry and Config.Quests.ById[entry.Id]
	if not entry or not quest then
		return false, "Unbekannte Aufgabe"
	elseif entry.Claimed then
		return false, "Schon abgeholt"
	elseif entry.Have < entry.Goal then
		return false, "Noch nicht geschafft"
	end
	entry.Claimed = true
	DataService.Mark(profile, "Quests")
	local label = Formulas.RewardText(quest.Reward, profile.Data, profile.Passes)
	RewardService.Grant(profile, quest.Reward)
	return true, label
end

function QuestService.Start()
	Remotes.Handle("ClaimQuest", 0.3, claim)
	DataService.OnLoaded(QuestLog.Refresh)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, profile in DataService.All() do
				QuestLog.Refresh(profile)
			end
		end
	end)
end

return QuestService
