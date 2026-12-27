--!strict
-- Index-Belohnungen: wer genug Pets einer Welt entdeckt hat, holt sich einen dauerhaften Bonus ab.
-- Data.IndexRewards = { ["Meadow3"] = true }. Die Summe liegt in Passes.Index, Formulas.Boost rechnet sie ein.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local IndexService = {}

function IndexService.Refresh(profile: Profile)
	profile.Passes.Index = Formulas.IndexBoost(profile.Data)
	DataService.Mark(profile, "Passes")
end

local function claim(profile: Profile, zoneId: any, need: any): (boolean, any?)
	local zone, step = nil, nil
	for _, entry in Config.Zones do
		zone = if entry.Id == zoneId then entry else zone
	end
	for _, entry in Config.IndexRewards do
		step = if entry.Need == need then entry else step
	end
	if not zone or not step then
		return false, "Unbekannte Belohnung"
	end
	local claimed = profile.Data.IndexRewards
	local key = Formulas.IndexKey(zone.Id, step.Need)
	if claimed[key] then
		return false, "Schon abgeholt"
	elseif Formulas.IndexCount(profile.Data, zone.Id) < step.Need then
		return false, `Dafür brauchst du {step.Need} Pets aus dieser Welt`
	end
	claimed[key] = true
	DataService.Mark(profile, "IndexRewards")
	IndexService.Refresh(profile)
	return true, step.Text
end

function IndexService.Start()
	Remotes.Handle("ClaimIndex", 0.2, claim)
	DataService.OnLoaded(IndexService.Refresh)
end

return IndexService
