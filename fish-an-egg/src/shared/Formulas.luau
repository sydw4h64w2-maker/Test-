--!strict
-- Reine Rechenlogik ohne Seiteneffekte. Der Server rechnet damit verbindlich,
-- der Client nur für Anzeigen (Preise, Power-Bar, Wahrscheinlichkeiten).
local Config = require(script.Parent.Config)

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
	return nil, 0
end

function Formulas.MoneyMultiplier(data: any, passes: any): number
	local level = Config.Pen[data.PenLevel]
	return level.Boost * (1 + Game.Rebirth.MoneyBonus * data.Rebirths) * (if passes.DoubleMoney then 2 else 1)
end

function Formulas.StrengthMultiplier(data: any, passes: any): number
	local rod = Formulas.Rod(data.EquippedRod)
	return (if rod then rod.Multiplier else 1)
		* (1 + Game.Rebirth.StrengthBonus * data.Rebirths)
		* (if passes.DoubleStrength then 2 else 1)
end

-- Geld pro Sekunde aller im Gehege platzierten Pets
function Formulas.Income(data: any, passes: any): number
	local sum = 0
	for _, pet in data.Pets do
		local info = Config.Pets[pet.Id]
		if pet.Slot and info then
			sum += info.Income
		end
	end
	return sum * Formulas.MoneyMultiplier(data, passes)
end

function Formulas.TrainCost(level: number): number
	return math.floor(Game.Training.BaseCost * Game.Training.CostGrowth ^ level)
end

function Formulas.TrainGain(level: number, multiplier: number): number
	return Game.Training.BaseGain * Game.Training.GainGrowth ^ level * multiplier
end

-- Wie viele Trainings (höchstens `count`) sind mit `money` drin? -> Anzahl, Kosten, Gewinn
function Formulas.TrainBatch(level: number, money: number, count: number, multiplier: number): (number, number, number)
	local done, cost, gain = 0, 0, 0
	while done < math.min(count, Game.Training.MaxPerRequest) do
		local nextCost = Formulas.TrainCost(level + done)
		if cost + nextCost > money then
			break
		end
		cost += nextCost
		gain += Formulas.TrainGain(level + done, multiplier)
		done += 1
	end
	return done, cost, gain
end

function Formulas.RebirthRequirement(rebirths: number): number
	return Game.Rebirth.BaseStrength * Game.Rebirth.StrengthGrowth ^ rebirths
end

function Formulas.PetLuck(rebirths: number): number
	return math.min(1 + Game.Rebirth.LuckBonus * rebirths, Game.Rebirth.MaxLuck)
end

----------------------------------------------------------------- Verkauf & Belohnungen

function Formulas.EggValue(eggId: string): number
	local egg = Config.Eggs[eggId]
	for _, zone in Config.Zones do
		if zone.Id == egg.Zone then
			return math.floor(zone.IncomeBase * Config.Rarities[egg.Rarity].Income * Game.Sell.EggSeconds)
		end
	end
	return 1
end

function Formulas.PetValue(petId: string): number
	return math.floor(Config.Pets[petId].Income * Game.Sell.PetSeconds)
end

function Formulas.Day(now: number): number
	return now // 86400
end

return Formulas
