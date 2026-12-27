--!strict
-- Tägliche Belohnung (Serie) und Spielzeit-Belohnungen (täglich zurückgesetzt, UTC).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FishingService = require(script.Parent.FishingService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local RewardService = {}

function RewardService.Grant(profile: Profile, reward: any)
	if reward.Kind == "Money" then
		EconomyService.AddMoney(profile, Formulas.RewardAmount(reward, profile.Data, profile.Passes))
	elseif reward.Kind == "Strength" then
		EconomyService.AddStrength(profile, Formulas.RewardAmount(reward, profile.Data, profile.Passes))
	elseif reward.Kind == "Egg" then
		FishingService.GiveEgg(profile, reward.Egg)
	end
end

local function refreshPlaytime(profile: Profile)
	local today = Formulas.Day(os.time())
	if profile.Data.Playtime.Day ~= today then
		profile.Data.Playtime = { Day = today, Seconds = 0, Claimed = {} }
	end
end

local function claimPlaytime(profile: Profile, index: any): (boolean, any?)
	refreshPlaytime(profile)
	local entry = if type(index) == "number" then Config.Rewards.Playtime[index] else nil
	if not entry then
		return false, "Unbekannte Belohnung"
	end
	local playtime = profile.Data.Playtime
	local key = tostring(index)
	if playtime.Claimed[key] then
		return false, "Schon abgeholt"
	end
	if playtime.Seconds < entry.Minutes * 60 then
		return false, "Noch nicht freigeschaltet"
	end
	playtime.Claimed[key] = true
	RewardService.Grant(profile, entry.Reward)
	DataService.Mark(profile, "Playtime")
	return true, entry.Reward.Label
end

local function claimDaily(profile: Profile): (boolean, any?)
	local today = Formulas.Day(os.time())
	local daily = profile.Data.Daily
	if daily.Day >= today then
		return false, "Komm morgen wieder!"
	end
	daily.Streak = if daily.Day == today - 1 then daily.Streak + 1 else 1
	daily.Day = today
	local reward = Config.Rewards.Daily[(daily.Streak - 1) % #Config.Rewards.Daily + 1]
	RewardService.Grant(profile, reward)
	DataService.Mark(profile, "Daily")
	return true, reward.Label
end

function RewardService.Start()
	Remotes.Handle("ClaimPlaytime", 0.3, claimPlaytime)
	Remotes.Handle("ClaimDaily", 0.5, claimDaily)
	DataService.OnLoaded(refreshPlaytime)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, profile in DataService.All() do
				refreshPlaytime(profile)
				profile.Data.Playtime.Seconds += 5
				DataService.Mark(profile, "Playtime")
			end
		end
	end)
end

return RewardService
