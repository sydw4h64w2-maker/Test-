--!strict
-- Reine Rechenlogik ohne Seiteneffekte. Der Server rechnet damit verbindlich,
-- der Client nur für Anzeigen (Preise, Power-Bar, Wahrscheinlichkeiten).
local Config = require(script.Parent.Config)
local Format = require(script.Parent.Format)

local Game = Config.Game
local Formulas = {}

export type Chance = { Id: string, Chance: number }

----------------------------------------------------------------- Power-Bar

-- Zeigerposition 0 (unten) .. 1 (oben) nach `elapsed` Sekunden
function Formulas.BarPosition(elapsed: number, period: number): number
	return 0.5 - 0.5 * math.cos(2 * math.pi * elapsed / period)
end

-- Liefert Timing-Faktor und Bewertung ("Perfect" | "Great" | "Good" | "Weak")
function Formulas.Timing(position: number, center: number): (number, string)
	local bar, throw = Game.Bar, Game.Throw
	local miss = math.abs(position - center)
	if miss <= bar.PerfectHalfWidth then
		return throw.PerfectFactor, "Perfect"
	end
	local worst = math.max(center, 1 - center)
	local accuracy = 1 - (miss - bar.PerfectHalfWidth) / (worst - bar.PerfectHalfWidth)
	local factor = throw.MinFactor + (throw.MaxFactor - throw.MinFactor) * math.clamp(accuracy, 0, 1) ^ 1.5
	if miss <= bar.GreatHalfWidth then
		return factor, "Great"
	elseif miss <= bar.GoodHalfWidth then
		return factor, "Good"
	end
	return factor, "Weak"
end

----------------------------------------------------------------- Wurf

function Formulas.ThrowDistance(strength: number, timingFactor: number): number
	local throw = Game.Throw
	local reach = throw.Base + throw.PerDecade * math.log10(1 + math.max(strength, 0) / throw.StrengthUnit)
	return math.clamp(reach * timingFactor, 6, Config.Map.LakeLength - 4)
end

function Formulas.ZoneAt(distance: number): (typeof(Config.Zones[1]), number)
	for index, zone in Config.Zones do
		if distance < zone.To then
			return zone, index
		end
	end
	return Config.Zones[#Config.Zones], #Config.Zones
end

function Formulas.EggLuck(distance: number, rating: string): number
	local zone = Formulas.ZoneAt(distance)
	local depth = math.clamp((distance - zone.From) / (zone.To - zone.From), 0, 1)
	local luck = 1 + Game.Throw.DepthLuck * depth
	return if rating == "Perfect" then luck * Game.Throw.PerfectLuck else luck
end

function Formulas.CastTimes(distance: number, bite: number): { Windup: number, Flight: number, Bite: number, Reel: number, Total: number }
	local cast = Game.Cast
	local flight = cast.FlightBase + distance * cast.FlightPerStud
	local reel = cast.ReelBase + distance * cast.ReelPerStud
	return {
		Windup = cast.WindupTime,
		Flight = flight,
		Bite = bite,
		Reel = reel,
		Total = cast.WindupTime + flight + bite + reel,
	}
end

----------------------------------------------------------------- Zufallstabellen

-- Exakte Wahrscheinlichkeit jedes Eintrags, Summe = 1.
-- Glück vervielfacht nur OneIn-Einträge; den Rest teilen sich die Weight-Einträge.
function Formulas.Chances(entries: { { Id: string, OneIn: number?, Weight: number? } }, luck: number): { Chance }
	local fixed, weights = 0, 0
	for _, entry in entries do
		if entry.OneIn then
			fixed += luck / entry.OneIn
		else
			weights += entry.Weight or 0
		end
	end
	-- Schutz: auch mit extremem Glück bleiben 10 % für die häufigen Einträge
	local scale = if fixed > 0.9 then 0.9 / fixed else 1
	local rest = 1 - fixed * scale
	local result = {}
	for _, entry in entries do
		local chance = if entry.OneIn then luck / entry.OneIn * scale else rest * (entry.Weight or 0) / weights
		table.insert(result, { Id = entry.Id, Chance = chance })
	end
	return result
end

----------------------------------------------------------------- Fortschritt

function Formulas.Rod(id: string): (typeof(Config.Rods[1])?, number)
	for index, rod in Config.Rods do
		if rod.Id == id then
			return rod, index
		end
	end
	if id == Config.ShopRod.Id then
		return Config.ShopRod, #Config.Rods
	end
	return nil, 0
end

-- Kraft der ausgerüsteten Angel. Die Shop-Angel richtet sich nach der besten anderen, die man besitzt.
function Formulas.RodPower(data: any): number
	if data.EquippedRod ~= Config.ShopRod.Id then
		local rod = Formulas.Rod(data.EquippedRod)
		return if rod then rod.Multiplier else 1
	end
	local best = 1
	for _, rod in Config.Rods do
		best = if data.Rods[rod.Id] then math.max(best, rod.Multiplier) else best
	end
	return best * Config.ShopRod.Multiplier
end

-- Laufendes Event mal Bonus des eigenen Titels (beides Admin-Panel) mal Index- und Freunde-Bonus, sonst 1. Beides reist mit den Pässen zum Client.
function Formulas.Boost(passes: any, kind: string): number
	local event = passes and passes.Events and passes.Events[kind]
	local perk = passes and passes.Perks and passes.Perks[kind]
	local index = passes and passes.Index and passes.Index[kind]
	local friends = passes and passes.Friends and passes.Friends[kind]
	return (if event then event.Factor else 1) * (perk or 1) * (index or 1) * (friends or 1)
end

-- 1.2 -> 20
function Formulas.Percent(factor: number): number
	return math.floor((factor - 1) * 100 + 0.5)
end

-- Faktoren bei so vielen Freunden auf dem Server
function Formulas.FriendBoost(count: number): { [string]: number }
	local boost = {}
	for kind, bonus in Config.Friends.Bonus do
		boost[kind] = 1 + bonus * math.min(count, Config.Friends.Max)
	end
	return boost
end

function Formulas.IndexKey(zoneId: string, need: number): string
	return zoneId .. need
end

-- So viele verschiedene Pets einer Welt sind entdeckt
function Formulas.IndexCount(data: any, zoneId: string): number
	local count = 0
	for id in data.Index do
		local pet = Config.Pets[id]
		count += if pet and pet.Zone == zoneId then 1 else 0
	end
	return count
end

-- Summe aller abgeholten Index-Belohnungen als Faktoren
function Formulas.IndexBoost(data: any): { [string]: number }
	local boost = { Money = 1, Strength = 1, Luck = 1 }
	for _, zone in Config.Zones do
		for _, step in Config.IndexRewards do
			if data.IndexRewards[Formulas.IndexKey(zone.Id, step.Need)] then
				for kind, value in step.Bonus do
					boost[kind] += value
				end
			end
		end
	end
	return boost
end

-- Lässt sich in dieser Welt gerade etwas abholen?
function Formulas.IndexReady(data: any, zoneId: string): boolean
	local count = Formulas.IndexCount(data, zoneId)
	for _, step in Config.IndexRewards do
		if count >= step.Need and not data.IndexRewards[Formulas.IndexKey(zoneId, step.Need)] then
			return true
		end
	end
	return false
end

function Formulas.MoneyMultiplier(data: any, passes: any): number
	local level = Config.Pen[data.PenLevel]
	return level.Boost * (1 + Game.Rebirth.MoneyBonus * data.Rebirths) * (if passes.DoubleMoney then 2 else 1) * Formulas.Boost(passes, "Money")
end

function Formulas.StrengthMultiplier(data: any, passes: any): number
	return Formulas.RodPower(data)
		* (1 + Game.Rebirth.StrengthBonus * data.Rebirths)
		* (if passes.DoubleStrength then 2 else 1)
		* Formulas.Boost(passes, "Strength")
end

-- Grösse eines Pets aus dem Spielstand; ohne Eintrag ist es normal gross
function Formulas.Size(pet: any): typeof(Config.Sizes.List[1])
	return Config.Sizes.ById[pet.Size or "Normal"] or Config.Sizes.List[1]
end

-- Stufe aus dem Fusions-Reaktor; ohne Eintrag ist das Pet normal
function Formulas.Grade(pet: any): typeof(Config.Fusion.List[1])
	return Config.Fusion.ById[pet.Grade or "Normal"] or Config.Fusion.List[1]
end

-- Aussehen eines Pets: "Fox" oder "Fox:Gold" (PetBuilder, Thumb)
function Formulas.PetKey(pet: any): string
	return if pet.Grade then `{pet.Id}:{pet.Grade}` else pet.Id
end

-- Gleicher Schlüssel = gleiche Pets (Art, Stufe und Grösse)
function Formulas.PetStack(pet: any): string
	return Formulas.PetKey(pet) .. "/" .. Formulas.Size(pet).Id
end

-- Geld pro Sekunde eines Pets ({ Id, Size?, Grade? }) ohne Gehege-Bonus
function Formulas.PetIncome(pet: any): number
	return Config.Pets[pet.Id].Income * Formulas.Size(pet).Income * Formulas.Grade(pet).Income
end

-- "GOLD HUGE Fuchs"
function Formulas.PetName(pet: any): string
	local size = Formulas.Size(pet)
	local grade = Formulas.Grade(pet)
	return (if grade.Order > 1 then grade.Name .. " " else "") .. (if size.Order > 1 then size.Name .. " " else "") .. Config.Pets[pet.Id].Name
end

-- Faktor auf das ganze Gehege: jedes verschiedene Boss-Pet darin zählt einmal
function Formulas.BossBonus(data: any): number
	local found, factor = {}, 1
	for _, pet in data.Pets do
		if pet.Slot and Config.Boss.ByPet[pet.Id] and not found[pet.Id] then
			found[pet.Id] = true
			factor += Config.Boss.PetBonus
		end
	end
	return factor
end

-- Geld pro Sekunde aller im Gehege platzierten Pets
function Formulas.Income(data: any, passes: any): number
	local sum = 0
	for _, pet in data.Pets do
		local info = Config.Pets[pet.Id]
		if pet.Slot and info then
			sum += Formulas.PetIncome(pet)
		end
	end
	return sum * Formulas.BossBonus(data) * Formulas.MoneyMultiplier(data, passes)
end

-- Kraft am Teich je Durchgang (alle Game.Training.Seconds Sekunden)
function Formulas.TrainStrength(level: number, multiplier: number): number
	return Config.Ponds[level].Strength * multiplier
end

function Formulas.RebirthRequirement(rebirths: number): number
	return Game.Rebirth.BaseStrength * Game.Rebirth.StrengthGrowth ^ rebirths
end

function Formulas.PetLuck(rebirths: number, passes: any?): number
	return math.min(1 + Game.Rebirth.LuckBonus * rebirths, Game.Rebirth.MaxLuck) * Formulas.Boost(passes, "Luck")
end

-- Sekunden, die ein Ei in diesem Brutplatz braucht
function Formulas.HatchTime(eggId: string, hatchLevel: number, passes: any?): number
	return math.ceil(Config.Eggs[eggId].HatchTime / Config.Hatchery[hatchLevel].Speed / Formulas.Boost(passes, "Hatch"))
end

-- Wie gross die Show wird: die Seltenheit zählt, eine besondere Grösse hebt sie an
function Formulas.RevealTier(rarityOrder: number, sizeOrder: number): number
	return math.max(rarityOrder, sizeOrder)
end

-- Dauer der Schlupf-Animation: Klettern der Zahl, Wachsen auf die Endgrösse und alles zusammen
function Formulas.RevealTimes(chance: number, sizeOrder: number, rarityOrder: number): (number, number, number)
	local info = Game.Reveal
	local climb = math.min(info.ClimbMax, info.ClimbBase + info.ClimbPerDigit * math.max(0, math.log10(1 / chance)))
	local grow = info.PerSize * (sizeOrder - 1)
	return climb, grow, info.Film[Formulas.RevealTier(rarityOrder, sizeOrder)] + climb + grow + info.Hold
end

----------------------------------------------------------------- Verkauf & Belohnungen

function Formulas.EggValue(eggId: string): number
	local egg = Config.Eggs[eggId]
	for _, zone in Config.Zones do
		if zone.Id == egg.Zone then
			return math.floor(zone.IncomeBase * Config.Rarities[egg.Rarity].Income * Game.Sell.EggSeconds)
		end
	end
	local extra = Config.Extra[egg.Zone]
	return if extra then math.floor(extra.IncomeBase * Config.Rarities[egg.Rarity].Income * Game.Sell.EggSeconds) else 1
end

-- Für Robux gekauftes Ei oder ein Pet daraus
function Formulas.IsPaid(kind: string, id: string): boolean
	local info: any = if kind == "Egg" then Config.Eggs[id] else Config.Pets[id]
	local extra = info and Config.Extra[info.Zone]
	return extra ~= nil and extra.Paid == true
end

-- Nummer der aktuellen Lieferung am Eiermarkt
function Formulas.MarketSlot(now: number): number
	return now // Config.Market.RestockSeconds
end

-- Preis eines Eis beim Händler
function Formulas.MarketPrice(eggId: string, data: any, passes: any): number
	local factor = if eggId:find("RareEgg$") then Config.Market.GoldFactor else Config.Market.Factor
	return math.floor(Formulas.EggValue(eggId) * Formulas.MoneyMultiplier(data, passes) * factor)
end

-- Ware des Händlers in dieser Lieferung. Server und Client rechnen gleich, deshalb eigene ganzzahlige Zufallszahlen.
function Formulas.MarketStock(slot: number, data: any): { { Index: number, Egg: string, Count: number } }
	local _, reach = Formulas.ZoneAt(Formulas.ThrowDistance(data.Strength, Game.Throw.PerfectFactor))
	local seed = slot % 2_147_483_646 + 1
	local function roll(): number
		seed = seed * 16_807 % 2_147_483_647
		return seed / 2_147_483_647
	end
	for _ = 1, 3 do -- benachbarte Lieferungen sollen sich nicht ähneln
		roll()
	end
	local list = {}
	for index, entry in Config.Market.Stock do
		local chance, amount = roll(), roll()
		local zone = Config.Zones[reach + entry.Zone]
		if zone and chance < entry.Chance then
			table.insert(list, { Index = index, Egg = zone.Id .. (if entry.Gold then "RareEgg" else "Egg"), Count = entry.Min + math.floor(amount * (entry.Max - entry.Min + 1)) })
		end
	end
	return list
end

function Formulas.PetValue(pet: any): number
	return math.floor(Formulas.PetIncome(pet) * Game.Sell.PetSeconds)
end

-- Betrag einer Geld- oder Kraft-Belohnung (Config.Rewards, Config.Quests)
function Formulas.RewardAmount(reward: any, data: any, passes: any): number
	if reward.Kind == "Money" then
		return math.max(reward.Min, Formulas.Income(data, passes) * reward.Seconds)
	end
	return math.max(reward.Min, data.Strength * reward.Percent)
end

function Formulas.RewardText(reward: any, data: any, passes: any): string
	local amount = Formulas.RewardAmount(reward, data, passes)
	return if reward.Kind == "Money" then Format.Money(amount) else `+{Format.Short(amount)} Kraft`
end

-- "Angle 10 Eier" für einen Eintrag aus Data.Quests.List
function Formulas.QuestText(entry: any): string
	return (Config.Quests.ById[entry.Id].Text:gsub("{n}", tostring(entry.Goal)))
end

function Formulas.Day(now: number): number
	return now // 86400
end

return Formulas
