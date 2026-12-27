--!strict
-- Führt neue Spieler durch die Einführung. Data.Tutorial: 0 = noch nicht eingeordnet, 1 bis #Steps = laufender Schritt, -1 = fertig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
type Start = { Step: number, Casts: number, Hatched: number }

local TutorialService = {}

local DONE = -1
local Steps = Config.Tutorial.Steps
local starts: { [Profile]: Start } = {} -- Stand zu Beginn des Schritts, damit die Einführung auch später noch einmal klappt

local function isNear(profile: Profile, spot: CFrame): boolean
	local character = profile.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - spot.Position).Magnitude <= Config.Tutorial.Near
end

local CHECKS: { [string]: (Profile, Start) -> boolean } = {
	Cast = function(profile, start)
		return profile.Data.Stats.Casts > start.Casts and next(profile.Data.Eggs) ~= nil
	end,
	Place = function(profile)
		for _, egg in profile.Data.Eggs do
			if egg.Nest then
				return true
			end
		end
		return false
	end,
	Hatch = function(profile, start)
		return profile.Data.Stats.Hatched > start.Hatched
	end,
	Pen = function(profile)
		for _, pet in profile.Data.Pets do
			if pet.Slot then
				return true
			end
		end
		return false
	end,
	Train = function(profile)
		return profile.Player:GetAttribute("Training") ~= nil
	end,
	Rods = function(profile)
		return isNear(profile, Config.Map.Stands.Rods)
	end,
	Fusion = function(profile)
		return isNear(profile, Config.Map.Stands.Fusion)
	end,
}

local function set(profile: Profile, step: number)
	profile.Data.Tutorial = step
	starts[profile] = nil
	DataService.Mark(profile, "Tutorial")
end

local function advance(profile: Profile)
	local data = profile.Data
	if data.Tutorial == DONE then
		return
	end
	if data.Tutorial == 0 then
		-- wer schon gespielt hat, braucht keine Einführung
		set(profile, if data.Stats.Hatched > 0 or data.Rebirths > 0 then DONE else 1)
		return
	end
	local step = Steps[data.Tutorial]
	if not step then
		set(profile, DONE)
		return
	end
	local known = starts[profile]
	local start: Start
	if known and known.Step == data.Tutorial then
		start = known
	else
		start = { Step = data.Tutorial, Casts = data.Stats.Casts, Hatched = data.Stats.Hatched }
		starts[profile] = start
	end
	if not CHECKS[step.Id](profile, start) then
		return
	end
	if data.Tutorial < #Steps then
		set(profile, data.Tutorial + 1)
	else
		set(profile, DONE)
		EconomyService.AddMoney(profile, Config.Tutorial.Reward)
		Remotes.Notify(profile.Player, `Einführung geschafft! Du bekommst {Format.Money(Config.Tutorial.Reward)}.`, "Success")
	end
end

-- "Skip" beendet die Einführung, "Restart" dürfen nur Admins
local function request(profile: Profile, action: any): (boolean, any?)
	if action == "Skip" then
		set(profile, DONE)
		return true
	elseif action == "Restart" and profile.Passes.Admin then
		set(profile, 1)
		return true
	end
	return false, "Nicht möglich"
end

function TutorialService.Start()
	Remotes.Handle("Tutorial", 0.3, request)
	DataService.OnLoaded(function(profile)
		advance(profile)
		table.insert(profile.OnRelease, function()
			starts[profile] = nil
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(0.4)
			for _, profile in DataService.All() do
				advance(profile)
			end
		end
	end)
end

return TutorialService
