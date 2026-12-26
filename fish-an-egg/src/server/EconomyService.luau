--!strict
-- Geld, Kraft, Angeln, Rebirth, Verkauf und passives Einkommen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local EconomyService = {}

local MAX_VALUE = 1e300

function EconomyService.AddMoney(profile: Profile, amount: number)
	if amount <= 0 or amount ~= amount then
		return
	end
	profile.Data.Money = math.min(profile.Data.Money + amount, MAX_VALUE)
	DataService.Mark(profile, "Money")
end

function EconomyService.Spend(profile: Profile, amount: number): boolean
	if amount ~= amount or amount < 0 or profile.Data.Money < amount then
		return false
	end
	profile.Data.Money -= amount
	DataService.Mark(profile, "Money")
	return true
end

function EconomyService.AddStrength(profile: Profile, amount: number)
	profile.Data.Strength = math.min(profile.Data.Strength + amount, MAX_VALUE)
	DataService.Mark(profile, "Strength")
end

function EconomyService.Income(profile: Profile): number
	return Formulas.Income(profile.Data, profile.Passes)
end

local function train(profile: Profile, count: any): (boolean, any?)
	if type(count) ~= "number" or count ~= count or count < 1 then
		return false, "Ungültige Anzahl"
	end
	local data = profile.Data
	local multiplier = Formulas.StrengthMultiplier(data, profile.Passes)
	local done, cost, gain = Formulas.TrainBatch(data.TrainLevel, data.Money, math.floor(count), multiplier)
	if done == 0 or not EconomyService.Spend(profile, cost) then
		return false, "Nicht genug Geld"
	end
	data.TrainLevel += done
	DataService.Mark(profile, "TrainLevel")
	EconomyService.AddStrength(profile, gain)
	return true, gain
end

local function buyRod(profile: Profile, id: any): (boolean, any?)
	local rod, index = nil, 0
	if type(id) == "string" then
		rod, index = Formulas.Rod(id)
	end
	if not rod then
		return false, "Unbekannte Angel"
	end
	local data = profile.Data
	if data.Rods[rod.Id] then
		return false, "Die hast du schon"
	end
	if index > 1 and not data.Rods[Config.Rods[index - 1].Id] then
		return false, "Kaufe zuerst: " .. Config.Rods[index - 1].Name
	end
	if not EconomyService.Spend(profile, rod.Price) then
		return false, "Nicht genug Geld"
	end
	data.Rods[rod.Id] = true
	data.EquippedRod = rod.Id
	DataService.Mark(profile, "Rods", "EquippedRod")
	return true, rod.Id
end

local function equipRod(profile: Profile, id: any): (boolean, any?)
	if type(id) ~= "string" or not profile.Data.Rods[id] then
		return false, "Diese Angel gehört dir nicht"
	end
	profile.Data.EquippedRod = id
	DataService.Mark(profile, "EquippedRod")
	return true, id
end

local function rebirth(profile: Profile): (boolean, any?)
	local data, start = profile.Data, Config.Game.Start
	local required = Formulas.RebirthRequirement(data.Rebirths)
	if data.Strength < required then
		return false, `Du brauchst {Format.Short(required)} Kraft`
	end
	data.Rebirths += 1
	data.Money = start.Money
	data.Strength = start.Strength
	data.TrainLevel = 0
	data.Rods = { [start.Rod] = true }
	data.EquippedRod = start.Rod
	-- Pets, Eier, Gehege und Index bleiben erhalten
	DataService.Mark(profile, "Rebirths", "Money", "Strength", "TrainLevel", "Rods", "EquippedRod")
	return true, data.Rebirths
end

local function sellItem(profile: Profile, kind: any, uid: any): (boolean, any?)
	if type(uid) ~= "string" then
		return false, "Ungültiger Gegenstand"
	end
	local data = profile.Data
	local value = 0
	if kind == "Egg" and data.Eggs[uid] and not data.Eggs[uid].Nest then
		value = Formulas.EggValue(data.Eggs[uid].Id)
		data.Eggs[uid] = nil
		DataService.Mark(profile, "Eggs")
	elseif kind == "Pet" and data.Pets[uid] and not data.Pets[uid].Slot then
		value = Formulas.PetValue(data.Pets[uid].Id)
		data.Pets[uid] = nil
		DataService.Mark(profile, "Pets")
	else
		return false, "Nicht verkäuflich (noch platziert?)"
	end
	value *= Formulas.MoneyMultiplier(data, profile.Passes)
	EconomyService.AddMoney(profile, value)
	return true, value
end

-- Verkauft alles Nicht-Platzierte bis einschliesslich `maxRarity`
local function sellAll(profile: Profile, kind: any, maxRarity: any): (boolean, any?)
	local limit = if type(maxRarity) == "string" then Config.Rarities[maxRarity] else nil
	if not limit or (kind ~= "Egg" and kind ~= "Pet") then
		return false, "Ungültige Auswahl"
	end
	local data = profile.Data
	local total, count = 0, 0
	local items = if kind == "Egg" then data.Eggs else data.Pets
	for uid, item in items do
		local info = if kind == "Egg" then Config.Eggs[item.Id] else Config.Pets[item.Id]
		if not item.Nest and not item.Slot and Config.Rarities[info.Rarity].Order <= limit.Order then
			total += if kind == "Egg" then Formulas.EggValue(item.Id) else Formulas.PetValue(item.Id)
			count += 1
			items[uid] = nil
		end
	end
	if count == 0 then
		return false, "Nichts zu verkaufen"
	end
	total *= Formulas.MoneyMultiplier(data, profile.Passes)
	DataService.Mark(profile, if kind == "Egg" then "Eggs" else "Pets")
	EconomyService.AddMoney(profile, total)
	return true, total
end

local function setupLeaderstats(profile: Profile)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Geld", "Kraft", "Rebirths" } do
		local value = Instance.new("StringValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = profile.Player
end

local function updateLeaderstats(profile: Profile)
	local stats: any = profile.Player:FindFirstChild("leaderstats")
	if stats then
		stats.Geld.Value = Format.Money(profile.Data.Money)
		stats.Kraft.Value = Format.Short(profile.Data.Strength)
		stats.Rebirths.Value = tostring(profile.Data.Rebirths)
	end
end

local function payOffline(profile: Profile)
	local offline = Config.Game.Offline
	local away = os.time() - profile.Data.LastSeen
	if profile.Data.LastSeen == 0 or away < offline.MinSeconds then
		return
	end
	local amount = EconomyService.Income(profile) * math.min(away, offline.MaxSeconds) * offline.Rate
	if amount >= 1 then
		EconomyService.AddMoney(profile, amount)
		task.delay(4, Remotes.Notify, profile.Player, `Deine Pets haben offline {Format.Money(amount)} verdient!`, "Success")
	end
end

function EconomyService.Start()
	DataService.OnLoaded(function(profile)
		setupLeaderstats(profile)
		payOffline(profile)
	end)

	Remotes.Handle("Train", 0.08, train)
	Remotes.Handle("BuyRod", 0.2, buyRod)
	Remotes.Handle("EquipRod", 0.2, equipRod)
	Remotes.Handle("Rebirth", 1, rebirth)
	Remotes.Handle("SellItem", 0.05, sellItem)
	Remotes.Handle("SellAll", 0.5, sellAll)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			local elapsed = now - last
			last = now
			for _, profile in DataService.All() do
				EconomyService.AddMoney(profile, EconomyService.Income(profile) * elapsed)
				updateLeaderstats(profile)
			end
		end
	end)
end

return EconomyService
