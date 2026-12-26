--!strict
-- Kernschleife: Power-Bar -> Wurf -> Ei am See, Fisch und Kraft am Trainings-Teich.
-- Alle Ergebnisse entstehen hier auf dem Server.
--
-- Der Client meldet beim Klick NUR einen Zeitstempel. Zeigerposition, Bewertung,
-- Wurfweite, Zone und Ei berechnet der Server aus seinen eigenen Rundendaten.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local Loot = require(script.Parent.Loot)
local EconomyService = require(script.Parent.EconomyService)
local PondService = require(script.Parent.PondService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
type Round = { Id: number, Start: number, Period: number, Center: number }
type Catch = { Egg: string?, Strength: number, Rating: string } -- Egg = nil: Fang am Trainings-Teich

local FishingService = {}

local random = Random.new()
local rounds: { [Profile]: Round } = {}
local busyUntil: { [Profile]: number } = {}
local pending: { [Profile]: Catch } = {} -- hängt gerade am Haken
local nextRound = 0

local function count(map: any): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

-- Wo steht der Spieler: am Ufer des Sees, am eigenen Teich oder woanders?
local function spot(profile: Profile): (string?, Vector3)
	local character = profile.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and Config.Map.InShore(root.Position) then
		return "Lake", root.Position
	elseif root and PondService.IsAt(profile, root.Position) then
		return "Pond", root.Position
	end
	return nil, Vector3.zero
end

function FishingService.GiveEgg(profile: Profile, eggId: string): string
	local uid = DataService.NewUid(profile)
	profile.Data.Eggs[uid] = { Id = eggId }
	DataService.Mark(profile, "Eggs")
	return uid
end

local function deliver(profile: Profile)
	local catch = pending[profile]
	if not catch then
		return
	end
	pending[profile] = nil
	local eggId = catch.Egg
	if not eggId then
		EconomyService.AddStrength(profile, catch.Strength)
		if not profile.Released then
			Net.Events.FishCaught:FireClient(profile.Player, catch.Rating)
		end
	else
		local uid = FishingService.GiveEgg(profile, eggId)
		if not profile.Released then
			Net.Events.EggCaught:FireClient(profile.Player, eggId, uid)
		end
	end
end

local function startBar(profile: Profile): (boolean, any?)
	if Workspace:GetServerTimeNow() < (busyUntil[profile] or 0) then
		return false, "Deine Angel ist noch im Wasser"
	end
	local place = spot(profile)
	if not place then
		return false, "Geh näher ans Wasser"
	end
	if place == "Lake" and count(profile.Data.Eggs) >= Config.Game.Limits.MaxEggs then
		return false, "Dein Rucksack ist voll! Brüte Eier aus oder verkaufe sie."
	end
	nextRound += 1
	local bar = Config.Game.Bar
	local round = {
		Id = nextRound,
		Start = Workspace:GetServerTimeNow(),
		Period = bar.Period,
		Center = random:NextNumber(bar.CenterMin, bar.CenterMax),
	}
	rounds[profile] = round
	return true, round
end

-- Wurf in den eigenen Teich: kein Ei, dafür Kraft
local function train(profile: Profile, now: number, pointer: number, rating: string, position: Vector3): any
	local level = PondService.Level(profile)
	local strength = Formulas.CatchStrength(level, rating, Formulas.StrengthMultiplier(profile.Data, profile.Passes))
	local landing = PondService.Landing(profile, random:NextNumber(-2.4, 2.4), random:NextNumber(-3, 1))
	local distance = (landing - position).Magnitude
	local bite = random:NextNumber(Config.Game.Training.BiteMin, Config.Game.Training.BiteMax)
	local times = Formulas.CastTimes(distance, bite)
	busyUntil[profile] = now + times.Total
	pending[profile] = { Strength = strength, Rating = rating }
	task.delay(times.Total, deliver, profile)
	local result = {
		UserId = profile.Player.UserId, Pointer = pointer, Rating = rating, Distance = distance,
		Pond = level, Strength = strength, Bite = bite, Landing = landing,
	}
	Net.Events.CastStarted:FireAllClients(result)
	return result
end

local function stopBar(profile: Profile, roundId: any, clickTime: any): (boolean, any?)
	local round = rounds[profile]
	if not round or round.Id ~= roundId then
		return false, "Diese Runde ist vorbei"
	end
	if type(clickTime) ~= "number" or clickTime ~= clickTime then
		return false, "Ungültiger Klick"
	end
	rounds[profile] = nil
	local place, position = spot(profile)
	if not place then
		return false, "Geh näher ans Wasser"
	end

	-- Klickzeit darf nur im Rahmen der Latenz in der Vergangenheit liegen
	local now = Workspace:GetServerTimeNow()
	local maxDelay = math.min(profile.Player:GetNetworkPing() * 2 + 0.15, Config.Game.Bar.MaxLatency)
	local clicked = math.max(math.clamp(clickTime, now - maxDelay, now), round.Start)
	local pointer = Formulas.BarPosition(clicked - round.Start, round.Period)

	local factor, rating = Formulas.Timing(pointer, round.Center)
	local data = profile.Data
	if place == "Pond" then
		return true, train(profile, now, pointer, rating, position)
	end
	if count(data.Eggs) >= Config.Game.Limits.MaxEggs then
		return false, "Dein Rucksack ist voll!" -- Runde am Teich begonnen, am See geworfen
	end
	local distance = Formulas.ThrowDistance(data.Strength, factor)
	local zone = Formulas.ZoneAt(distance)
	local eggId, chance = Loot.Roll(zone.Eggs, Formulas.EggLuck(distance, rating))

	local bite = random:NextNumber(Config.Game.Cast.BiteMin, Config.Game.Cast.BiteMax)
	local times = Formulas.CastTimes(distance, bite)
	busyUntil[profile] = now + times.Total
	pending[profile] = { Egg = eggId, Strength = 0, Rating = rating }
	task.delay(times.Total, deliver, profile)

	data.Stats.Casts += 1
	data.Stats.BestDistance = math.max(data.Stats.BestDistance, distance)
	DataService.Mark(profile, "Stats")

	local lane = Config.Map.LakeHalfWidth - 5
	local result = {
		UserId = profile.Player.UserId,
		Pointer = pointer,
		Rating = rating,
		Distance = distance,
		Zone = zone.Id,
		Egg = eggId,
		Chance = chance,
		Bite = bite,
		Landing = Vector3.new(math.clamp(position.X, -lane, lane), Config.Map.WaterY, distance),
	}
	Net.Events.CastStarted:FireAllClients(result)
	return true, result
end

function FishingService.Start()
	DataService.OnLoaded(function(profile)
		table.insert(profile.OnRelease, function()
			deliver(profile) -- Verbindungsabbruch während des Einholens: Ei nicht verlieren
			rounds[profile] = nil
			busyUntil[profile] = nil
		end)
	end)
	Remotes.Handle("StartBar", 0.2, startBar)
	Remotes.Handle("StopBar", 0.1, stopBar)
end

return FishingService
