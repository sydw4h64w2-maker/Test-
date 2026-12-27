--!strict
-- Kernschleife: Power-Bar -> Wurf -> Ei am See (Kraft gibt es am Teich, siehe PondService).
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
local QuestLog = require(script.Parent.QuestLog)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
type Round = { Id: number, Start: number, Period: number, Center: number }

local FishingService = {}

local random = Random.new()
local rounds: { [Profile]: Round } = {}
local busyUntil: { [Profile]: number } = {}
local pending: { [Profile]: string } = {} -- Ei am Haken
local nextRound = 0

local function count(map: any): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

-- Steht der Spieler am Ufer des Sees?
local function shore(profile: Profile): Vector3?
	local character = profile.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root and Config.Map.InShore(root.Position) then root.Position else nil
end

function FishingService.AtShore(profile: Profile): boolean
	return shore(profile) ~= nil
end

function FishingService.GiveEgg(profile: Profile, eggId: string): string
	local uid = DataService.NewUid(profile)
	profile.Data.Eggs[uid] = { Id = eggId }
	DataService.Mark(profile, "Eggs")
	return uid
end

local function deliver(profile: Profile)
	local eggId = pending[profile]
	if not eggId then
		return
	end
	pending[profile] = nil
	local uid = FishingService.GiveEgg(profile, eggId)
	QuestLog.Add(profile, "Catch", 1)
	if eggId:find("RareEgg$") then
		QuestLog.Add(profile, "Gold", 1)
	end
	if not profile.Released then
		Net.Events.EggCaught:FireClient(profile.Player, eggId, uid)
	end
end

local function startBar(profile: Profile): (boolean, any?)
	if Workspace:GetServerTimeNow() < (busyUntil[profile] or 0) then
		return false, "Deine Angel ist noch im Wasser"
	end
	if not shore(profile) then
		return false, "Geh näher ans Wasser"
	end
	if count(profile.Data.Eggs) >= Config.Game.Limits.MaxEggs then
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

local function stopBar(profile: Profile, roundId: any, clickTime: any): (boolean, any?)
	local round = rounds[profile]
	if not round or round.Id ~= roundId then
		return false, "Diese Runde ist vorbei"
	end
	if type(clickTime) ~= "number" or clickTime ~= clickTime then
		return false, "Ungültiger Klick"
	end
	rounds[profile] = nil
	local position = shore(profile)
	if not position then
		return false, "Geh näher ans Wasser"
	end

	-- Klickzeit darf nur im Rahmen der Latenz in der Vergangenheit liegen
	local now = Workspace:GetServerTimeNow()
	local maxDelay = math.min(profile.Player:GetNetworkPing() * 2 + 0.15, Config.Game.Bar.MaxLatency)
	local clicked = math.max(math.clamp(clickTime, now - maxDelay, now), round.Start)
	-- Passes.Perfect: Schalter "Immer goldener Wurf" im Admin-Panel
	local pointer = if profile.Passes.Perfect then round.Center else Formulas.BarPosition(clicked - round.Start, round.Period)

	local factor, rating = Formulas.Timing(pointer, round.Center)
	local data = profile.Data
	local distance = Formulas.ThrowDistance(data.Strength, factor)
	local zone = Formulas.ZoneAt(distance)
	local eggId, chance = Loot.Roll(zone.Eggs, Formulas.EggLuck(distance, rating) * Formulas.Boost(profile.Passes, "Luck"))

	local bite = random:NextNumber(Config.Game.Cast.BiteMin, Config.Game.Cast.BiteMax)
	local times = Formulas.CastTimes(distance, bite)
	busyUntil[profile] = now + times.Total
	pending[profile] = eggId
	task.delay(times.Total, deliver, profile)

	data.Stats.Casts += 1
	data.Stats.BestDistance = math.max(data.Stats.BestDistance, distance)
	DataService.Mark(profile, "Stats")
	QuestLog.Add(profile, "Distance", distance, true)
	if rating == "Perfect" then
		QuestLog.Add(profile, "Perfect", 1)
	end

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
