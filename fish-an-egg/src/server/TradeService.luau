--!strict
-- Tauschen zwischen zwei Spielern auf demselben Server.
-- Ablauf: Anfrage -> beide legen Sachen hinein -> beide "Bereit" -> kurze Sperre -> beide bestätigen -> Tausch.
-- Jede Änderung setzt beide zurück. Jede Zusage nennt die Fassung (Version), die der Spieler gesehen hat; veraltete zählen nicht.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
type Item = { Kind: string, Uid: string, Item: any }
type Side = { Profile: Profile, Items: { Item }, Ready: boolean }
type Session = { Sides: { Side }, Confirm: boolean, Unlock: number, Version: number }

local TradeService = {}

local info = Config.Market.Trade
local sessions: { [Profile]: Session } = {}
local requests: { [Profile]: { [Profile]: number } } = {} -- [Empfänger][Absender] = gültig bis
local lastAsk: { [Profile]: number } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function sidesOf(session: Session, profile: Profile): (Side, Side)
	if session.Sides[1].Profile == profile then
		return session.Sides[1], session.Sides[2]
	end
	return session.Sides[2], session.Sides[1]
end

-- Jeder sieht den Tausch aus seiner Sicht
local function share(session: Session)
	for _, side in session.Sides do
		local mine, theirs = sidesOf(session, side.Profile)
		if not side.Profile.Released then
			Net.Events.TradeChanged:FireClient(side.Profile.Player, {
				Partner = theirs.Profile.Player.DisplayName, PartnerId = theirs.Profile.Player.UserId,
				Mine = mine.Items, Theirs = theirs.Items, Ready = mine.Ready, TheirReady = theirs.Ready,
				Confirm = session.Confirm, Unlock = session.Unlock, Version = session.Version,
			})
		end
	end
end

local function close(session: Session, text: string, kind: string)
	for _, side in session.Sides do
		sessions[side.Profile] = nil
	end
	for _, side in session.Sides do
		if not side.Profile.Released then
			Net.Events.TradeChanged:FireClient(side.Profile.Player, nil)
			Remotes.Notify(side.Profile.Player, text, kind)
		end
	end
end

-- Zurück zum Hineinlegen; niemand hat mehr zugesagt
local function reset(session: Session)
	session.Confirm = false
	session.Version += 1
	session.Unlock = now() + info.LockSeconds
	for _, side in session.Sides do
		side.Ready = false
	end
end

-- Der Gegenstand, falls er frei im Rucksack liegt
local function owned(profile: Profile, kind: any, uid: any): any
	if type(uid) ~= "string" then
		return nil
	end
	local item = if kind == "Pet" then profile.Data.Pets[uid] elseif kind == "Egg" then profile.Data.Eggs[uid] else nil
	return if item and not item.Slot and not item.Nest then item else nil
end

local function size(map: any): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

local function perform(session: Session)
	local a, b = session.Sides[1], session.Sides[2]
	for _, side in session.Sides do
		for _, entry in side.Items do
			if owned(side.Profile, entry.Kind, entry.Uid) == nil then
				close(session, "Tausch abgebrochen: Etwas ist nicht mehr da", "Error")
				return
			end
		end
	end
	for index, side in session.Sides do
		local other = session.Sides[3 - index]
		for _, kind in { "Pet", "Egg" } do
			local limit = if kind == "Pet" then Config.Game.Limits.MaxPets else Config.Game.Limits.MaxEggs
			local count = size(if kind == "Pet" then side.Profile.Data.Pets else side.Profile.Data.Eggs)
			for _, entry in side.Items do
				count -= if entry.Kind == kind then 1 else 0
			end
			for _, entry in other.Items do
				count += if entry.Kind == kind then 1 else 0
			end
			if count > limit then
				close(session, `Tausch abgebrochen: Der Rucksack von {side.Profile.Player.DisplayName} ist zu voll`, "Error")
				return
			end
		end
	end
	-- erst alles herausnehmen, dann verteilen; dazwischen wartet nichts
	local moved: { { To: Profile, Kind: string, Item: any } } = {}
	for index, side in session.Sides do
		for _, entry in side.Items do
			local items = if entry.Kind == "Pet" then side.Profile.Data.Pets else side.Profile.Data.Eggs
			table.insert(moved, { To = session.Sides[3 - index].Profile, Kind = entry.Kind, Item = items[entry.Uid] })
			items[entry.Uid] = nil
		end
	end
	for _, move in moved do
		local items = if move.Kind == "Pet" then move.To.Data.Pets else move.To.Data.Eggs
		local item = move.Item
		items[DataService.NewUid(move.To)] = if move.Kind == "Pet" then { Id = item.Id, Size = item.Size, Grade = item.Grade } else { Id = item.Id }
	end
	DataService.Mark(a.Profile, "Pets", "Eggs")
	DataService.Mark(b.Profile, "Pets", "Eggs")
	close(session, "Tausch geschafft!", "Success")
	-- beide sofort sichern, damit nach einem Absturz nichts doppelt da ist
	task.spawn(DataService.SaveNow, a.Profile)
	task.spawn(DataService.SaveNow, b.Profile)
end

local function begin(a: Profile, b: Profile)
	requests[a], requests[b] = nil, nil
	local session: Session = {
		Sides = { { Profile = a, Items = {}, Ready = false }, { Profile = b, Items = {}, Ready = false } },
		Confirm = false, Unlock = 0, Version = 1,
	}
	sessions[a], sessions[b] = session, session
	share(session)
end

local function find(userId: any): Profile?
	for player, profile in DataService.All() do
		if player.UserId == userId then
			return profile
		end
	end
	return nil
end

local function pending(receiver: Profile, sender: Profile): boolean
	local list = requests[receiver]
	return list ~= nil and (list[sender] or 0) > now()
end

local actions: { [string]: (Profile, ...any) -> (boolean, any?) } = {}

function actions.Ask(profile, userId: any)
	local target = find(userId)
	if not target or target == profile then
		return false, "Dieser Spieler ist nicht mehr da"
	elseif sessions[profile] then
		return false, "Du tauschst gerade schon"
	elseif sessions[target] then
		return false, `{target.Player.DisplayName} tauscht gerade`
	elseif pending(profile, target) then
		begin(target, profile) -- beide wollten gleichzeitig
		return true
	elseif target.Player:GetAttribute("NoTrade") then
		return false, `{target.Player.DisplayName} möchte nicht tauschen`
	elseif pending(target, profile) then
		return false, "Du hast schon gefragt"
	elseif now() - (lastAsk[profile] or -math.huge) < info.AskCooldown then
		return false, "Nicht so schnell!"
	end
	lastAsk[profile] = now()
	requests[target] = requests[target] or {}
	requests[target][profile] = now() + info.AskSeconds
	Net.Events.TradeAsked:FireClient(target.Player, profile.Player.UserId, profile.Player.DisplayName, now() + info.AskSeconds)
	return true
end

function actions.Answer(profile, userId: any, yes: any)
	local sender = find(userId)
	if not sender or not pending(profile, sender) then
		return false, "Die Anfrage ist abgelaufen"
	end
	requests[profile][sender] = nil
	if yes ~= true then
		Remotes.Notify(sender.Player, `{profile.Player.DisplayName} möchte gerade nicht tauschen`, "Info")
		return true
	elseif sessions[sender] or sessions[profile] then
		return false, "Da läuft schon ein Tausch"
	end
	begin(sender, profile)
	return true
end

function actions.Allow(profile, on: any)
	profile.Player:SetAttribute("NoTrade", if on == false then true else nil)
	return true
end

function actions.Put(profile, kind: any, uid: any, on: any)
	local session = sessions[profile]
	if not session then
		return false, "Kein Tausch offen"
	end
	local mine = sidesOf(session, profile)
	local at: number? = nil
	for index, entry in mine.Items do
		if entry.Kind == kind and entry.Uid == uid then
			at = index
		end
	end
	if on == true and not at then
		local item = owned(profile, kind, uid)
		if not item then
			return false, "Das liegt nicht frei im Rucksack"
		elseif #mine.Items >= info.MaxItems then
			return false, `Höchstens {info.MaxItems} Sachen`
		elseif Formulas.IsPaid(kind, item.Id) then -- Gekauftes: nicht überall erlaubt
			for _, side in session.Sides do
				if side.Profile.Passes.NoPaidTrade then
					return false, `Bei {side.Profile.Player.DisplayName} darf man Shop-Sachen nicht tauschen`
				end
			end
		end
		table.insert(mine.Items, { Kind = kind, Uid = uid, Item = { Id = item.Id, Size = item.Size, Grade = item.Grade } })
	elseif on ~= true and at then
		table.remove(mine.Items, at)
	else
		return true
	end
	reset(session)
	share(session)
	return true
end

function actions.Ready(profile, version: any)
	local session = sessions[profile]
	if not session then
		return false, "Kein Tausch offen"
	elseif version ~= session.Version then
		return false, "Es hat sich etwas geändert, schau nochmal hin"
	elseif now() < session.Unlock then
		return false, "Einen Moment noch ..."
	end
	local mine, theirs = sidesOf(session, profile)
	if #mine.Items + #theirs.Items == 0 then
		return false, "Legt zuerst etwas hinein"
	end
	mine.Ready = true
	if theirs.Ready then
		if session.Confirm then
			perform(session)
			return true
		end
		reset(session)
		session.Confirm = true
	end
	share(session)
	return true
end

function actions.Cancel(profile)
	local session = sessions[profile]
	if session then
		close(session, `{profile.Player.DisplayName} hat den Tausch abgebrochen`, "Info")
	end
	return true
end

local function handle(profile: Profile, action: any, ...: any): (boolean, any?)
	local run = if type(action) == "string" then actions[action] else nil
	if not run then
		return false, "Unbekannte Aktion"
	end
	return run(profile, ...)
end

function TradeService.Start()
	Remotes.Handle("Trade", 0.05, handle)
	DataService.OnLoaded(function(profile)
		table.insert(profile.OnRelease, function()
			actions.Cancel(profile)
			requests[profile], lastAsk[profile] = nil, nil
			for _, list in requests do
				list[profile] = nil
			end
		end)
	end)
end

return TradeService
