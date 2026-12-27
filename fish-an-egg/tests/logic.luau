-- Rechenlogik und Balancing:  lune run tests/logic
local Harness = require("./harness")
local Check = require("./check")
local test, equal, near = Check.test, Check.equal, Check.near

------------------------------------------------------------------- Reine Logik

local h = Harness.new({ RunService = {} })
local Config = h.Require(h.Shared.Config)
local Formulas = h.Require(h.Shared.Formulas)
local Format = h.Require(h.Shared.Format)

print("Logik")
test("Eiermarkt: Ware passt zum Spieler, Kaufen und Verkaufen bringt nie Gewinn", function()
	local seen = {}
	for _, strength in { 100, 1e5, 1e12 } do
		local data = { Strength = strength, PenLevel = 3, Rebirths = 2 }
		for slot = 5_666_000, 5_666_300 do
			local stock = Formulas.MarketStock(slot, data)
			assert(#stock >= 1, "leer")
			equal(#Formulas.MarketStock(slot, data), #stock)
			for _, item in stock do
				assert(Config.Eggs[item.Egg], item.Egg)
				local entry = Config.Market.Stock[item.Index]
				assert(item.Count >= entry.Min and item.Count <= entry.Max)
				assert(Formulas.MarketPrice(item.Egg, data, {}) > Formulas.EggValue(item.Egg) * Formulas.MoneyMultiplier(data, {}) * 2)
				seen[item.Index] = true
			end
		end
	end
	equal(#seen, #Config.Market.Stock)
end)
test("Index: jede Welt hat genug Pets für alle Belohnungen", function()
	local all = { Index = {}, IndexRewards = {} }
	for id in Config.Pets do all.Index[id] = 1 end
	for _, zone in Config.Zones do
		for _, step in Config.IndexRewards do
			assert(Formulas.IndexCount(all, zone.Id) >= step.Need, zone.Id)
			all.IndexRewards[Formulas.IndexKey(zone.Id, step.Need)] = true
		end
	end
	local boost = Formulas.IndexBoost(all)
	near(boost.Money, 3.5, 1e-9)
	near(boost.Luck, 1.5, 1e-9)
end)
test("Power-Bar läuft 0 -> 1 -> 0", function()
	near(Formulas.BarPosition(0, 2), 0, 1e-9)
	near(Formulas.BarPosition(1, 2), 1, 1e-9)
	near(Formulas.BarPosition(2, 2), 0, 1e-9)
end)
test("Timing: Mitte am besten, Faktor fällt nach aussen monoton", function()
	local factor, rating = Formulas.Timing(0.6, 0.6)
	equal(rating, "Perfect")
	equal(factor, Config.Game.Throw.PerfectFactor)
	local last = math.huge
	for step = 0, 60 do
		local value = Formulas.Timing(0.6 - step / 100, 0.6)
		assert(value <= last, "Faktor steigt nach aussen")
		assert(value >= Config.Game.Throw.MinFactor)
		last = value
	end
end)
test("Mehr Kraft wirft weiter, aber nie über den See hinaus", function()
	local last = 0
	for exponent = 0, 40 do
		local distance = Formulas.ThrowDistance(10 ^ exponent, 1)
		assert(distance >= last and distance < Config.Map.LakeLength)
		last = distance
	end
end)
test("Zonen schliessen lückenlos an", function()
	for index = 2, #Config.Zones do
		equal(Config.Zones[index].From, Config.Zones[index - 1].To)
	end
	equal(Config.Zones[#Config.Zones].To, Config.Map.LakeLength)
	equal(Formulas.ZoneAt(54.9).Id, "Meadow")
	equal(Formulas.ZoneAt(55).Id, "Sakura")
	equal(#Config.Zones, 10)
end)
test("Alle Tabellen verweisen auf vorhandene Eier/Pets, Chancen summieren zu 1", function()
	local seen = {}
	for _, zone in Config.Zones do
		for _, luck in { 1, 3, 50 } do
			local sum = 0
			for _, entry in Formulas.Chances(zone.Eggs, luck) do
				assert(Config.Eggs[entry.Id], entry.Id)
				sum += entry.Chance
			end
			near(sum, 1, 1e-9)
		end
	end
	for id, egg in Config.Eggs do
		local sum = 0
		for _, entry in Formulas.Chances(egg.Pets, 1) do
			assert(Config.Pets[entry.Id], `{id}: {entry.Id}`)
			seen[entry.Id] = true
			sum += entry.Chance
		end
		near(sum, 1, 1e-9)
	end
	for id in Config.Pets do
		assert((seen[id] ~= nil) ~= (Config.Boss.ByPet[id] ~= nil), id .. ": entweder aus einem Ei oder vom Boss")
	end
end)
test("Seltenstes Pet: exakt 1 zu 1.000.000.000", function()
	for _, entry in Formulas.Chances(Config.Eggs.CosmosEgg.Pets, 1) do
		if entry.Id == "VoidColossus" then
			equal(Format.Odds(entry.Chance), "1 zu 1.000.000.000")
		end
	end
end)
test("Zahlenformat", function()
	equal(Format.Short(0), "0")
	equal(Format.Short(2.5), "2,5")
	equal(Format.Short(999), "999")
	equal(Format.Short(1.15), "1,15")
	equal(Format.Short(100), "100")
	equal(Format.Short(12.34), "12,3")
	equal(Format.Short(1000), "1K")
	equal(Format.Short(1250), "1,25K")
	equal(Format.Short(999_999), "999,99K")
	equal(Format.Short(1e6), "1M")
	equal(Format.Short(1e9), "1B")
	equal(Format.Grouped(100), "100")
	equal(Format.Grouped(1234567), "1.234.567")
	equal(Format.Time(65), "1:05")
end)
test("Training: 20 Teiche, jeder besser als der vorige", function()
	equal(#Config.Ponds, 20)
	equal(Config.Ponds[1].Price, 0)
	local seen = {}
	for index, pond in Config.Ponds do
		assert(not seen[pond.Id] and not seen[pond.Name], pond.Name .. " gibt es doppelt")
		seen[pond.Id], seen[pond.Name] = true, true
		if index > 1 then
			local last = Config.Ponds[index - 1]
			assert(pond.Strength > last.Strength and pond.Price > last.Price, pond.Name)
		end
	end
	equal(Formulas.TrainStrength(1, Config.Rods[1].Multiplier), 20, "Angel 1 gibt 20 Kraft je Durchgang")
	near(Formulas.TrainStrength(2, 3), Config.Ponds[2].Strength * 3, 1e-9)
end)
test("Jedes Shop-Ei hat eine Karte und drei Pakete mit eigenen Schlüsseln", function()
	local keys, cards = {}, 0
	for id, egg in Config.Eggs do
		if egg.Shop then
			cards += 1
			assert(Config.Store.Shop.Eggs[id], id .. ": keine Karte im Shop")
			local packs = 0
			for _, pack in Config.Store.EggPacks do
				if pack.Egg == id then
					packs += 1
					assert(not keys[pack.Key], pack.Key .. " doppelt")
					keys[pack.Key] = true
				end
			end
			equal(packs, 3, id)
			assert(Formulas.IsPaid("Egg", id) and Formulas.IsPaid("Pet", egg.Pets[1].Id), id .. ": nicht geschützt")
			for _, zone in Config.Zones do
				for _, entry in zone.Eggs do assert(entry.Id ~= id, id .. " liegt im See") end
			end
		end
	end
	equal(cards, 2)
end)
test("Keine mickrigen Chancen: alles ist Häufig oder mindestens 1 zu 10, Grössen lohnen sich", function()
	for id, egg in Config.Eggs do
		local small = 0
		for _, entry in Formulas.Chances(egg.Pets, 1) do
			local text = Format.Odds(entry.Chance)
			if text == "Häufig" then small += 1 else assert(1 / entry.Chance >= 10, id .. " " .. text) end
		end
		equal(small, 1, id .. ": häufige Pets")
	end
	local last
	for index, size in Config.Sizes.List do
		equal(size.Order, index)
		equal(Config.Sizes.ById[size.Id], size)
		if last then
			assert(size.Scale > last.Scale and size.Income > last.Income and (size.OneIn or 0) > (last.OneIn or 0), size.Id)
			equal(Formulas.PetIncome({ Id = "Fox", Size = size.Id }), Config.Pets.Fox.Income * size.Income)
		end
		last = size
	end
	equal(Formulas.PetName({ Id = "Fox", Size = "Huge" }), "HUGE Fuchs")
	equal(Formulas.PetName({ Id = "Fox" }), "Fuchs")
	for index, level in Config.Hatchery do
		local before = Config.Hatchery[index - 1]
		assert(not before or (level.Price > before.Price and level.Nests > before.Nests and level.Speed > before.Speed), level.Id)
	end
	equal(Formulas.HatchTime("CosmosEgg", 10), 120)
end)
test("Loot-Verteilung entspricht den Chancen", function()
	local Loot = h.Require(h.Tree("src/server", "Server").Loot)
	local counts = {}
	local total = 200_000
	for index = 0, total - 1 do
		local id = Loot.Roll(Config.Eggs.MeadowEgg.Pets, 1, index / total)
		counts[id] = (counts[id] or 0) + 1
	end
	for _, entry in Formulas.Chances(Config.Eggs.MeadowEgg.Pets, 1) do
		near((counts[entry.Id] or 0) / total, entry.Chance, 2 / total, entry.Id)
	end
end)

------------------------------------------------------------------- Balancing

print("Balancing (Bot: Ø-Wurf, kauft gierig, abwechselnd 6 s am See und 6 s am Teich)")
do
	local rng = Harness.Random.new(5)
	local Loot = h.Require(h.Tree("src/server", "Server").Loot)
	local data = { Money = 50, Strength = Config.Game.Start.Strength, PondLevel = 1, EquippedRod = "Wood", PenLevel = 1, HatchLevel = 1, Rebirths = 0, Pets = {}, Eggs = {} }
	local time, rodIndex, bestZone = 0, 1, 1
	local queue, log, reached = {}, {}, {}
	while time < 20 * 3600 do
		time += 6
		data.Money += Formulas.Income(data, {}) * 6
		local distance = Formulas.ThrowDistance(data.Strength, rng:NextNumber(0.8, 1.15))
		local zone, zoneIndex = Formulas.ZoneAt(distance)
		if zoneIndex > bestZone then
			bestZone = zoneIndex
			reached[zoneIndex] = time
			table.insert(log, `{zone.Name} {Format.Time(time)}`)
		end
		local eggId = Loot.Roll(zone.Eggs, 1, rng:NextNumber())
		local level = Config.Pen[data.PenLevel]
		if time % 12 == 0 then
			-- am Teich gibt es kein Ei
		elseif #queue < Config.Hatchery[data.HatchLevel].Nests then
			table.insert(queue, { Id = eggId, Ready = time + Formulas.HatchTime(eggId, data.HatchLevel) })
		else
			data.Money += Formulas.EggValue(eggId) * Formulas.MoneyMultiplier(data, {})
		end
		for index = #queue, 1, -1 do
			if queue[index].Ready <= time then
				local petId = Loot.Roll(Config.Eggs[table.remove(queue, index).Id].Pets, 1, rng:NextNumber())
				table.insert(data.Pets, { Id = petId, Size = (Loot.Roll(Config.Sizes.List, 1, rng:NextNumber())), Slot = 1 })
				table.sort(data.Pets, function(a, b) return Formulas.PetIncome(a) > Formulas.PetIncome(b) end)
				while #data.Pets > level.Slots do
					data.Money += Formulas.PetValue(table.remove(data.Pets)) * Formulas.MoneyMultiplier(data, {})
				end
			end
		end
		local rod, pen, pond = Config.Rods[rodIndex + 1], Config.Pen[data.PenLevel + 1], Config.Ponds[data.PondLevel + 1]
		local hatch = Config.Hatchery[data.HatchLevel + 1]
		if rod and data.Money >= rod.Price then
			data.Money -= rod.Price
			rodIndex += 1
			data.EquippedRod = rod.Id
		elseif pen and data.Money >= pen.Price then
			data.Money -= pen.Price
			data.PenLevel += 1
		elseif hatch and data.Money >= hatch.Price then
			data.Money -= hatch.Price
			data.HatchLevel += 1
		elseif pond and data.Money >= pond.Price then
			data.Money -= pond.Price
			data.PondLevel += 1
		end
		-- jede zweite Runde steht der Bot am Teich statt am See
		if time % 12 == 0 then
			data.Strength += 6 / Config.Game.Training.Seconds * Formulas.TrainStrength(data.PondLevel, Formulas.StrengthMultiplier(data, {}))
		end
	end
	print("  Zonen erreicht: " .. table.concat(log, " | "))
	print(`  nach 20 h: Angel {data.EquippedRod}, Gehege {data.PenLevel}, Brutplatz {data.HatchLevel}, Teich {data.PondLevel}, Kraft {Format.Short(data.Strength)}, {Format.Money(Formulas.Income(data, {}))}/s`)
	test("Fortschritt ist weder zu schnell noch blockiert", function()
		assert(#log >= 4, "Bot bleibt stecken")
		assert(reached[2] >= 4 * 60, "zweite Welt zu früh")
		assert(not reached[10] or reached[10] >= 7 * 3600, "letzte Welt zu früh")
	end)
end

test("Zahlen eintippen", function()
	local Parse = h.Require(h.Shared.Format).Parse
	for text, value in { ["500"] = 500, ["5K"] = 5000, ["1,5m"] = 1.5e6, ["1.5M"] = 1.5e6, ["1.000"] = 1000, ["1.000.000"] = 1e6, ["2qa"] = 2e15, [" $ 3 B "] = 3e9 } do
		equal(Parse(text), value, text)
	end
	for _, text in { "", "abc", "5X", "-5", "1e5", "," } do
		equal(Parse(text), nil, text)
	end
end)

Check.finish()
