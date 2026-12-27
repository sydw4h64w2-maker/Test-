--!strict
-- Codes: Admins legen sie im Panel an, Spieler lösen sie einmal ein. Sie gelten auf allen Servern (gespeichert unter "Shared_Codes").
-- Jeder Server kennt eine Kopie der Liste. Codes mit begrenzter Anzahl werden direkt im DataStore gezählt, damit es nie zu viele werden.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FishingService = require(script.Parent.FishingService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile
-- Amount: Geld, Kraft oder Anzahl. Id: Ei oder Pet. Made: Zeitpunkt, macht einen neu angelegten Code gleichen Namens wieder einlösbar.
-- Ends und Max: 0 = ohne Grenze.
export type Code = { Kind: string, Amount: number, Id: string?, Size: string?, Made: number, Ends: number, Max: number, Used: number }
type Codes = { [string]: Code }

local CodeService = {}

local KEY = "Codes"
local OFFLINE = "Das klappt gerade nicht. Versuche es gleich noch einmal!"
local MAX_AMOUNT = 1e300

local codes: Codes = {}
local lastRead = -math.huge
local pending: { [string]: number } = {} -- eingelöst, aber noch nicht in der gemeinsamen Liste gezählt
local busy: { [Profile]: boolean } = {}

-- "  milch 5 " > "MILCH5"; nil, wenn der Name nicht erlaubt ist
local function clean(text: any): string?
	if type(text) ~= "string" or #text > 60 then
		return nil
	end
	local name = text:gsub("%s", ""):upper()
	return if #name >= 3 and #name <= Config.Admin.Codes.MaxName and not name:find("[^%w]") then name else nil
end

-- eigene Kopie, damit das Mitzählen hier nie die gespeicherte Liste ändert
local function copy(all: any): Codes
	local result: Codes = {}
	for name, code in if type(all) == "table" then all else {} do
		result[name] = table.clone(code)
	end
	return result
end

local function refresh()
	lastRead = os.clock()
	local ok, saved = DataService.ReadShared(KEY)
	if ok then
		codes = copy(saved)
	end
end

-- Ändert die gemeinsame Liste. change kann mehrmals laufen, wenn zwei Server gleichzeitig schreiben; false = nichts speichern
local function edit(change: (Codes) -> boolean): boolean
	local latest: Codes = {}
	local ok = DataService.UpdateShared(KEY, function(old: any): any
		local all = copy(old)
		local changed = change(all)
		latest = all
		return if changed then all else nil
	end)
	if ok then
		codes = copy(latest)
	end
	return ok
end

local function count(items: { [string]: any }): number
	local total = 0
	for _ in items do
		total += 1
	end
	return total
end

local function describe(code: Code): string
	if code.Kind == "Money" then
		return Format.Money(code.Amount)
	elseif code.Kind == "Strength" then
		return `+{Format.Short(code.Amount)} Kraft`
	elseif code.Kind == "Egg" then
		local egg = Config.Eggs[code.Id :: string]
		return `{code.Amount}x {if egg then egg.Name else "?"}`
	end
	return if Config.Pets[code.Id :: string] then Formulas.PetName({ Id = code.Id :: string, Size = code.Size }) else "?"
end

-- Grund, warum ein Code gerade nicht geht
local function problem(profile: Profile, name: string, code: Code?): string?
	if not code then
		return "Diesen Code gibt es nicht"
	elseif profile.Data.Codes[name] == code.Made then
		return "Den Code hast du schon eingelöst"
	elseif code.Ends > 0 and os.time() >= code.Ends then
		return "Der Code ist abgelaufen"
	elseif code.Max > 0 and code.Used >= code.Max then
		return "Zu spät, der Code ist schon aufgebraucht"
	elseif code.Kind == "Egg" then
		if not Config.Eggs[code.Id :: string] then
			return "Dieses Geschenk gibt es nicht mehr"
		elseif count(profile.Data.Eggs) + code.Amount > Config.Game.Limits.MaxEggs then
			return "Dein Eier-Rucksack ist voll"
		end
	elseif code.Kind == "Pet" then
		if not Config.Pets[code.Id :: string] then
			return "Dieses Geschenk gibt es nicht mehr"
		elseif count(profile.Data.Pets) >= Config.Game.Limits.MaxPets then
			return "Du hast zu viele Pets"
		end
	end
	return nil
end

local function give(profile: Profile, code: Code)
	local data = profile.Data
	if code.Kind == "Money" then
		EconomyService.AddMoney(profile, code.Amount)
	elseif code.Kind == "Strength" then
		EconomyService.AddStrength(profile, code.Amount)
	elseif code.Kind == "Egg" then
		for _ = 1, code.Amount do
			FishingService.GiveEgg(profile, code.Id :: string)
		end
	else
		local id = code.Id :: string
		data.Pets[DataService.NewUid(profile)] = { Id = id, Size = code.Size }
		data.Index[id] = (data.Index[id] or 0) + 1
		DataService.Mark(profile, "Pets", "Index")
	end
end

local function claim(profile: Profile, name: string): (boolean, any?)
	-- vielleicht gerade erst auf einem anderen Server angelegt
	if not codes[name] and os.clock() - lastRead > 10 then
		refresh()
	end
	local code: Code? = codes[name]
	local reason = problem(profile, name, code)
	if reason then
		return false, reason
	end
	if (code :: Code).Max > 0 then
		local ok = edit(function(all)
			code = all[name]
			reason = problem(profile, name, code)
			if reason then
				return false
			end
			(code :: Code).Used += 1
			return true
		end)
		if not ok or reason then
			return false, reason or OFFLINE
		end
	else
		(code :: Code).Used += 1
		pending[name] = (pending[name] or 0) + 1
	end
	if profile.Released then
		return false, OFFLINE -- hat das Spiel inzwischen verlassen
	end
	local gift = code :: Code
	profile.Data.Codes[name] = gift.Made
	DataService.Mark(profile, "Codes")
	give(profile, gift)
	return true, { Kind = gift.Kind, Id = gift.Id, Label = describe(gift) }
end

local function redeem(profile: Profile, text: any): (boolean, any?)
	local name = clean(text)
	if not name then
		return false, "Diesen Code gibt es nicht"
	elseif busy[profile] then
		return false, "Einen Moment ..."
	end
	busy[profile] = true
	local ok, success, result = pcall(claim, profile, name)
	busy[profile] = nil
	if not ok then
		warn(`[CodeService] {name}: {success}`)
		return false, OFFLINE
	end
	return success, result
end

-- Zählt die Einlösungen dieses Servers in der gemeinsamen Liste mit
local function flush()
	if not next(pending) then
		return
	end
	local batch = pending
	pending = {}
	local ok = edit(function(all)
		for name, amount in batch do
			if all[name] then
				all[name].Used += amount
			end
		end
		return true
	end)
	if not ok then
		for name, amount in batch do
			pending[name] = (pending[name] or 0) + amount
		end
	end
end

----------------------------------------------------------------- Nur für AdminService

-- gift = { Kind, Amount?, Id?, Size? }, hours und max: 0 = ohne Grenze
function CodeService.Create(text: any, gift: any, hours: any, max: any): (boolean, any?)
	local rules = Config.Admin.Codes
	local name = clean(text)
	if not name then
		return false, `Der Code braucht 3 bis {rules.MaxName} Buchstaben oder Zahlen, ohne ä, ö, ü`
	elseif type(gift) ~= "table" then
		return false, "Wähle ein Geschenk"
	elseif not table.find(rules.Hours, hours) or not table.find(rules.Max, max) then
		return false, "Ungültige Grenze"
	end
	local amount = if type(gift.Amount) == "number" and gift.Amount == gift.Amount then math.floor(gift.Amount) else 0
	local code: Code = { Kind = gift.Kind, Amount = amount, Made = os.time(), Ends = if hours > 0 then os.time() + hours * 3600 else 0, Max = max, Used = 0 }
	if gift.Kind == "Money" or gift.Kind == "Strength" then
		if amount < 1 or amount > MAX_AMOUNT then
			return false, "Schreibe eine Zahl, zum Beispiel 500, 5K oder 1,5M"
		end
	elseif gift.Kind == "Egg" then
		if type(gift.Id) ~= "string" or not Config.Eggs[gift.Id] or amount < 1 or amount > rules.MaxEggs then
			return false, "Unbekanntes Ei"
		end
		code.Id = gift.Id
	elseif gift.Kind == "Pet" then
		local size = if type(gift.Size) == "string" then Config.Sizes.ById[gift.Size] else nil
		if type(gift.Id) ~= "string" or not Config.Pets[gift.Id] or not size then
			return false, "Unbekanntes Pet"
		end
		code.Id, code.Amount = gift.Id, 1
		code.Size = if size.Order > 1 then size.Id else nil
	else
		return false, "Unbekanntes Geschenk"
	end
	local reason: string? = nil
	local ok = edit(function(all)
		reason = if all[name] then `{name} gibt es schon, lösche ihn zuerst` elseif count(all) >= rules.MaxCodes then "Zu viele Codes, lösche zuerst alte" else nil
		if reason then
			return false
		end
		all[name] = code
		return true
	end)
	if not ok or reason then
		return false, reason or OFFLINE
	end
	return true, `Code {name}: {describe(code)}`
end

function CodeService.Remove(name: any): (boolean, any?)
	if type(name) ~= "string" then
		return false, "Unbekannter Code"
	end
	local found = false
	local ok = edit(function(all)
		found = all[name] ~= nil
		all[name] = nil
		return found
	end)
	if not ok then
		return false, OFFLINE
	end
	pending[name] = nil
	return true, `Code {name} gelöscht`
end

-- Neueste zuerst
function CodeService.List(): { any }
	local rows = {}
	for name, code in codes do
		table.insert(rows, { Name = name, Gift = describe(code), Kind = code.Kind, Id = code.Id, Made = code.Made, Ends = code.Ends, Max = code.Max, Used = code.Used })
	end
	table.sort(rows, function(a, b)
		return if a.Made ~= b.Made then a.Made > b.Made else a.Name < b.Name
	end)
	return rows
end

function CodeService.Start()
	Remotes.Handle("RedeemCode", 1, redeem)
	game:BindToClose(flush)
	task.spawn(function()
		while true do
			if next(pending) then
				flush()
			else
				refresh()
			end
			task.wait(60)
		end
	end)
end

return CodeService
