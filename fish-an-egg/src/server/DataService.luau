--!strict
-- Spielstände: laden, automatisch speichern, Session-Lock gegen Item-Duplikation.
-- Der DataStore-Eintrag ist { Data = <Spielstand>, Lock = { Session, Time } }.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)

local Settings = Config.Game.Data

export type Profile = {
	Player: Player,
	Data: any,
	Session: string, -- eindeutig pro Besuch, dient als Schlüssel des Locks
	Passes: { [string]: any }, -- Game Passes, dazu Admin = true und Events vom Admin-Panel
	Dirty: { [string]: boolean }, -- Felder, die der Client noch nicht kennt
	Released: boolean,
	OnRelease: { () -> () },
}

local DataService = {}

local profiles: { [Player]: Profile } = {}
local loadedCallbacks: { (Profile) -> () } = {}
local store: any = nil
local memoryStore: { [string]: any } = {} -- nur in Studio ohne API-Zugriff
local useMemory = false

local function template(): any
	local start = Config.Game.Start
	return {
		Version = 1,
		Money = start.Money,
		Strength = start.Strength,
		PondLevel = 1, -- Stufe des Trainings-Teichs
		Rods = { [start.Rod] = true },
		EquippedRod = start.Rod,
		PenLevel = 1,
		HatchLevel = 1, -- Stufe des Brutplatzes
		Eggs = {}, -- [uid] = { Id, Nest?, ReadyAt? }
		Pets = {}, -- [uid] = { Id, Size?, Grade?, Slot?, Spot? = { x, z } }
		Market = {}, -- [uid] = { Id, Price }: am Eiermarkt angebotene Eier
		MarketShop = { Slot = 0, Bought = {} }, -- beim Händler gekauft, siehe MarketService
		NextUid = 1,
		Index = {}, -- [petId] = Anzahl geschlüpft
		IndexRewards = {}, -- ["Meadow3"] = true, siehe IndexService
		BossWins = 0, -- Siege seit dem letzten Boss-Pet, siehe BossService
		Rebirths = 0,
		Title = "", -- vom Admin-Panel vergeben, "" = keiner
		Daily = { Day = 0, Streak = 0 },
		Playtime = { Day = 0, Seconds = 0, Claimed = {} },
		Receipts = {}, -- [PurchaseId] = Zeitpunkt
		Stats = { Casts = 0, Hatched = 0, BestDistance = 0 },
		Quests = { Day = 0, List = {}, Egg = "", Bonus = false }, -- siehe QuestLog
		Codes = {}, -- [Code] = Zeitpunkt, an dem der eingelöste Code angelegt wurde
		Tutorial = 0, -- Schritt der Einführung, siehe TutorialService
		LastSeen = 0,
	}
end

-- Ergänzt Felder, die in einem alten Spielstand noch fehlen
local function reconcile(data: any, defaults: any)
	for key, value in defaults do
		if data[key] == nil then
			data[key] = value
		elseif type(value) == "table" and type(data[key]) == "table" and next(value) ~= nil then
			reconcile(data[key], value)
		end
	end
end

-- Entfernt Verweise auf Inhalte, die aus der Config gelöscht wurden
local function sanitize(data: any)
	for uid, egg in data.Eggs do
		if not Config.Eggs[egg.Id] then
			data.Eggs[uid] = nil
		end
	end
	for uid, offer in data.Market do
		if not Config.Eggs[offer.Id] then
			data.Market[uid] = nil
		end
	end
	for uid, pet in data.Pets do
		if not Config.Pets[pet.Id] then
			data.Pets[uid] = nil
		end
	end
	if data.Quests.Day > 0 and not Config.Eggs[data.Quests.Egg] then
		data.Quests.Day = 0 -- neu auswürfeln
	end
	for _, entry in data.Quests.List do
		if not Config.Quests.ById[entry.Id] then
			data.Quests.Day = 0
		end
	end
	data.PenLevel = math.clamp(data.PenLevel, 1, #Config.Pen)
	data.HatchLevel = math.clamp(data.HatchLevel, 1, #Config.Hatchery)
	data.PondLevel = math.clamp(data.PondLevel, 1, #Config.Ponds)
	if not Formulas.Rod(data.EquippedRod) or not data.Rods[data.EquippedRod] then
		data.EquippedRod = Config.Game.Start.Rod
	end
end

local function update(key: string, transform: any): any
	if useMemory then
		local result = transform(memoryStore[key])
		if result ~= nil then
			memoryStore[key] = result
		end
		return nil
	end
	return (store:UpdateAsync(key, transform))
end

local function keyOf(player: Player): string
	return "Player_" .. player.UserId
end

-- true = gespeichert, false = Fehler, nil = Lock verloren (ein anderer Server besitzt den Stand)
local function save(profile: Profile, release: boolean): boolean?
	local lost = false
	local ok, err = pcall(update, keyOf(profile.Player), function(old: any): any
		lost = false
		if not old or not old.Lock or old.Lock.Session ~= profile.Session then
			lost = true
			return nil
		end
		profile.Data.LastSeen = os.time()
		old.Data = profile.Data
		old.Lock = if release then nil else { Session = profile.Session, Time = os.time() }
		return old
	end)
	if not ok then
		warn(`[DataService] Speichern für {profile.Player.UserId} fehlgeschlagen: {err}`)
		return false
	end
	if lost then
		return nil
	end
	return true
end

local function load(player: Player): Profile?
	local session = HttpService:GenerateGUID(false)
	for attempt = 1, Settings.LoadAttempts do
		local data: any = nil
		local ok, err = pcall(update, keyOf(player), function(old: any): any
			data = nil
			old = old or {}
			local lock = old.Lock
			if lock and lock.Session ~= session and os.time() - lock.Time < Settings.LockTimeoutSeconds then
				return nil -- anderer Server speichert noch
			end
			old.Data = old.Data or template()
			old.Lock = { Session = session, Time = os.time() }
			data = old.Data
			return old
		end)
		if not ok then
			warn(`[DataService] Laden für {player.UserId} fehlgeschlagen (Versuch {attempt}): {err}`)
		elseif data then
			reconcile(data, template())
			sanitize(data)
			return {
				Player = player,
				Data = data,
				Session = session,
				Passes = {},
				Dirty = {},
				Released = false,
				OnRelease = {},
			}
		end
		if player.Parent == nil then
			return nil
		end
		task.wait(Settings.LoadRetrySeconds)
	end
	return nil
end

local releasing = 0 -- Abschiede, die noch speichern; so lange darf der Server nicht schliessen

-- Alle Services räumen auf (Gehege-Platz, Tausch, ein Ei an der Schnur). Ein Fehler darf das Speichern nie verhindern.
local function detach(profile: Profile)
	for _, callback in profile.OnRelease do
		local ok, err = (pcall :: any)(callback)
		if not ok then
			warn(`[DataService] Aufräumen für {profile.Player.UserId}: {err}`)
		end
	end
	profile.Released = true
	profiles[profile.Player] = nil
end

local function release(profile: Profile)
	if profile.Released then
		return
	end
	releasing += 1
	detach(profile)
	for attempt = 1, 5 do
		if save(profile, true) ~= false then
			break
		end
		task.wait(attempt)
	end
	releasing -= 1
end

local function onPlayerAdded(player: Player)
	local profile = load(player)
	if not profile then
		-- niemals mit leerem Stand spielen lassen: das würde den echten überschreiben
		player:Kick("Dein Spielstand konnte nicht geladen werden. Bitte versuche es gleich noch einmal.")
		return
	end
	profiles[player] = profile
	if player.Parent == nil then
		release(profile)
		return
	end
	for _, callback in loadedCallbacks do
		task.spawn(callback, profile)
	end
end

function DataService.Get(player: Player): Profile?
	return profiles[player]
end

function DataService.All(): { [Player]: Profile }
	return profiles
end

-- Läuft für jeden Spieler, sobald sein Stand geladen ist. Vor Start() registrieren.
function DataService.OnLoaded(callback: (Profile) -> ())
	table.insert(loadedCallbacks, callback)
end

-- Markiert Felder von Data als geändert; sie gehen gebündelt an den Client
function DataService.Mark(profile: Profile, ...: string)
	for _, field in { ... } do
		profile.Dirty[field] = true
	end
end

function DataService.NewUid(profile: Profile): string
	local id = profile.Data.NextUid
	profile.Data.NextUid = id + 1
	return "u" .. id
end

-- Setzt den Spielstand auf Anfang. Der Titel bleibt, Quittungen auch, damit kein Robux-Kauf doppelt gutgeschrieben wird.
function DataService.Reset(profile: Profile)
	local fresh = template()
	fresh.Receipts = profile.Data.Receipts
	fresh.NextUid = profile.Data.NextUid
	fresh.Title = profile.Data.Title
	for field, value in fresh do
		profile.Data[field] = value
		if field ~= "Receipts" then
			DataService.Mark(profile, field)
		end
	end
end

-- Gemeinsame Einstellungen aller Server (nicht pro Spieler). Wartet, bis der DataStore bereit ist.
function DataService.ReadShared(name: string): (boolean, any)
	while not store and not useMemory do
		task.wait(0.1)
	end
	local value = nil
	local ok, err = pcall(update, "Shared_" .. name, function(old: any): any
		value = old
		return nil -- nur lesen
	end)
	if not ok then
		warn(`[DataService] {name} lesen fehlgeschlagen: {err}`)
	end
	return ok, value
end

function DataService.WriteShared(name: string, value: any): boolean
	return DataService.UpdateShared(name, function(): any
		return value
	end)
end

-- Sicher, auch wenn mehrere Server gleichzeitig ändern. transform darf nicht warten; nil = nichts speichern
function DataService.UpdateShared(name: string, transform: (old: any) -> any): boolean
	while not store and not useMemory do
		task.wait(0.1)
	end
	local ok, err = pcall(update, "Shared_" .. name, transform)
	if not ok then
		warn(`[DataService] {name} speichern fehlgeschlagen: {err}`)
	end
	return ok
end

-- Sofort speichern (nach Robux-Käufen). true nur, wenn der Stand sicher im DataStore liegt.
function DataService.SaveNow(profile: Profile): boolean
	return not profile.Released and save(profile, false) == true
end

function DataService.Snapshot(profile: Profile): any
	local snapshot = table.clone(profile.Data)
	snapshot.Receipts = nil
	snapshot.Passes = profile.Passes
	return snapshot
end

local function flush()
	for player, profile in profiles do
		if next(profile.Dirty) then
			local changes = {}
			for field in profile.Dirty do
				changes[field] = if field == "Passes" then profile.Passes else profile.Data[field]
			end
			profile.Dirty = {}
			Net.Events.StateChanged:FireClient(player, changes)
		end
	end
end

local function connect()
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Settings.StoreName)
		if RunService:IsStudio() then
			store:GetAsync("StudioCheck") -- schlägt fehl, wenn der API-Zugriff aus ist
		end
	end)
	if not ok then
		if RunService:IsStudio() then
			useMemory = true
			warn("[DataService] Kein DataStore-Zugriff in Studio – Spielstände werden NICHT gespeichert.", err)
		else
			error(err)
		end
	end
end

function DataService.Start()
	connect()

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			release(profile)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.15)
			flush()
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Settings.AutosaveSeconds)
			for _, profile in table.clone(profiles) :: any do
				task.spawn(function()
					if profile.Released then
						return
					end
					local saved = save(profile, false)
					if saved == nil and profiles[profile.Player] == profile then
						detach(profile)
						profile.Player:Kick("Dein Spielstand wurde auf einem anderen Server geöffnet.")
					end
				end)
				task.wait(0.2) -- Anfragen verteilen
			end
		end
	end)

	game:BindToClose(function()
		for _, profile in table.clone(profiles) :: any do
			task.spawn(release, profile)
		end
		local deadline = os.clock() + 25
		while releasing > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
end

return DataService
