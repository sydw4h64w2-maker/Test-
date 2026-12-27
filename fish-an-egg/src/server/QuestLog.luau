--!strict
-- Würfelt die täglichen Aufgaben aus und zählt mit. Die anderen Services melden nur, was passiert ist: QuestLog.Add(profile, "Catch", 1).
-- Data.Quests = { Day, List = { { Id, Goal, Have, Claimed? } }, Egg = Bonus-Ei, Bonus = abgeholt }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local QuestLog = {}

local random = Random.new()

local function reachOf(profile: Profile): number
	return Formulas.ThrowDistance(profile.Data.Strength, Config.Game.Throw.PerfectFactor)
end

local function distanceGoal(profile: Profile): number
	return math.max(10, math.floor(reachOf(profile) * Config.Quests.Reach / 5) * 5)
end

-- Neuer Tag: neue Aufgaben
function QuestLog.Refresh(profile: Profile)
	local data = profile.Data
	local today = Formulas.Day(os.time())
	if data.Quests.Day == today then
		return
	end
	local pool = {}
	for _, quest in Config.Quests.List do
		if data.Stats.Hatched >= (quest.MinHatched or 0) then
			table.insert(pool, quest)
		end
	end
	local list = {}
	for _ = 1, math.min(Config.Quests.PerDay, #pool) do
		local quest = table.remove(pool, random:NextInteger(1, #pool)) :: any
		local goal = if #quest.Goals > 0 then quest.Goals[random:NextInteger(1, #quest.Goals)] else distanceGoal(profile)
		table.insert(list, { Id = quest.Id, Goal = goal, Have = 0 })
	end
	data.Quests = { Day = today, List = list, Egg = Formulas.ZoneAt(reachOf(profile)).Id .. "RareEgg", Bonus = false }
	DataService.Mark(profile, "Quests")
end

-- best = true: amount ist ein Rekord (Weite) und wird nicht zusammengezählt
function QuestLog.Add(profile: Profile, event: string, amount: number, best: boolean?)
	if amount <= 0 or profile.Released then
		return
	end
	QuestLog.Refresh(profile)
	for _, entry in profile.Data.Quests.List do
		local quest = Config.Quests.ById[entry.Id]
		if quest and quest.Event == event and entry.Have < entry.Goal then
			entry.Have = math.min(if best then math.max(entry.Have, math.floor(amount)) else entry.Have + amount, entry.Goal)
			DataService.Mark(profile, "Quests")
			if entry.Have >= entry.Goal then
				Remotes.Notify(profile.Player, `Aufgabe geschafft: {Formulas.QuestText(entry)}!`, "Success")
			end
		end
	end
end

-- Nach einem Rebirth fehlt die Kraft: das Ziel muss erreichbar bleiben
function QuestLog.Ease(profile: Profile)
	for _, entry in profile.Data.Quests.List do
		if entry.Id == "Distance" and entry.Have < entry.Goal then
			entry.Goal = math.min(entry.Goal, distanceGoal(profile))
			entry.Have = math.min(entry.Have, entry.Goal)
			DataService.Mark(profile, "Quests")
		end
	end
end

return QuestLog
