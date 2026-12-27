--!strict
-- Eiermarkt: Händler mit wechselnder Ware und Eier, die Spieler auf diesem Server anbieten.
-- Angebotene Eier liegen in Data.Market des Verkäufers ([uid] = { Id, Price }). So gehen sie auch bei einem Absturz nicht verloren;
-- verlässt er den Server, sind sie beim nächsten Beitritt wieder im Angebot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FishingService = require(script.Parent.FishingService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local MarketService = {}

local changed = false

local function size(map: any): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

local function hasRoom(profile: Profile): boolean
	return size(profile.Data.Eggs) < Config.Game.Limits.MaxEggs
end

-- Alle Angebote auf diesem Server
local function offers(): { any }
	local list = {}
	for player, profile in DataService.All() do
		for uid, offer in profile.Data.Market do
			table.insert(list, { Seller = player.UserId, Name = player.DisplayName, Uid = uid, Id = offer.Id, Price = offer.Price })
		end
	end
	return list
end

local actions: { [string]: (Profile, ...any) -> (boolean, any?) } = {}

function actions.List()
	return true, offers()
end

function actions.Sell(profile, uid: any, price: any)
	local data = profile.Data
	local egg = if type(uid) == "string" then data.Eggs[uid] else nil
	if not egg or egg.Nest then
		return false, "Dieses Ei hast du nicht im Rucksack"
	elseif Formulas.IsPaid("Egg", egg.Id) then
		return false, "Eier aus dem Shop kannst du hier nicht verkaufen"
	elseif type(price) ~= "number" or price ~= price or price < 1 or price > Config.Market.MaxPrice then
		return false, "Ungültiger Preis"
	elseif size(data.Market) >= Config.Market.MaxOffers then
		return false, `Höchstens {Config.Market.MaxOffers} Angebote gleichzeitig`
	end
	data.Eggs[uid] = nil
	data.Market[uid] = { Id = egg.Id, Price = math.floor(price) }
	DataService.Mark(profile, "Eggs", "Market")
	changed = true
	return true
end

function actions.Back(profile, uid: any)
	local offer = if type(uid) == "string" then profile.Data.Market[uid] else nil
	if not offer then
		return false, "Dieses Angebot gibt es nicht mehr"
	elseif not hasRoom(profile) then
		return false, "Dein Rucksack ist voll!"
	end
	profile.Data.Market[uid] = nil
	FishingService.GiveEgg(profile, offer.Id)
	DataService.Mark(profile, "Market")
	changed = true
	return true
end

-- `price` ist der Preis, den der Käufer gesehen hat
function actions.Buy(profile, sellerId: any, uid: any, price: any)
	local seller: Profile? = nil
	for player, other in DataService.All() do
		if player.UserId == sellerId then
			seller = other
		end
	end
	local offer = if seller and type(uid) == "string" then seller.Data.Market[uid] else nil
	if not seller or not offer or offer.Price ~= price then
		return false, "Dieses Angebot gibt es nicht mehr"
	elseif seller == profile then
		return false, "Das ist dein eigenes Ei"
	elseif not hasRoom(profile) then
		return false, "Dein Rucksack ist voll!"
	elseif not EconomyService.Spend(profile, offer.Price) then
		return false, "Nicht genug Geld"
	end
	seller.Data.Market[uid] = nil
	DataService.Mark(seller, "Market")
	EconomyService.AddMoney(seller, offer.Price)
	FishingService.GiveEgg(profile, offer.Id)
	Remotes.Notify(seller.Player, `{profile.Player.DisplayName} hat dein {Config.Eggs[offer.Id].Name} für {Format.Money(offer.Price)} gekauft!`, "Success")
	changed = true
	-- beide sofort sichern, damit nach einem Absturz nichts doppelt da ist
	task.spawn(DataService.SaveNow, seller)
	task.spawn(DataService.SaveNow, profile)
	return true
end

-- Ware des Händlers; `slot` = Nummer der Lieferung, die der Käufer gesehen hat
function actions.Stock(profile, slot: any, index: any, eggId: any)
	local data = profile.Data
	local current = Formulas.MarketSlot(os.time())
	if slot ~= current then
		return false, "Es gibt schon neue Ware"
	end
	if data.MarketShop.Slot ~= current then
		data.MarketShop = { Slot = current, Bought = {} }
	end
	local entry: any = nil
	for _, item in Formulas.MarketStock(current, data) do
		if item.Index == index and item.Egg == eggId then
			entry = item
		end
	end
	if not entry then
		return false, "Das gibt es gerade nicht"
	end
	local key = tostring(entry.Index)
	local bought = data.MarketShop.Bought[key] or 0
	if bought >= entry.Count then
		return false, "Ausverkauft! Bald kommt neue Ware."
	elseif not hasRoom(profile) then
		return false, "Dein Rucksack ist voll!"
	elseif not EconomyService.Spend(profile, Formulas.MarketPrice(entry.Egg, data, profile.Passes)) then
		return false, "Nicht genug Geld"
	end
	data.MarketShop.Bought[key] = bought + 1
	DataService.Mark(profile, "MarketShop")
	FishingService.GiveEgg(profile, entry.Egg)
	return true, entry.Egg
end

local function handle(profile: Profile, action: any, ...: any): (boolean, any?)
	local run = if type(action) == "string" then actions[action] else nil
	if not run then
		return false, "Unbekannte Aktion"
	end
	return run(profile, ...)
end

function MarketService.Start()
	Remotes.Handle("Market", 0.1, handle)
	DataService.OnLoaded(function(profile)
		changed = true
		table.insert(profile.OnRelease, function()
			changed = true
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if changed then
				changed = false
				Net.Events.MarketChanged:FireAllClients(offers())
			end
		end
	end)
end

return MarketService
