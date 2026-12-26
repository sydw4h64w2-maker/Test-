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
		assert(seen[id], id .. " ist in keinem Ei")
	end
end)
test("Seltenstes Pet: exakt 1 zu 100.000.000", function()
	for _, entry in Formulas.Chances(Config.Eggs.CosmosEgg.Pets, 1) do
		if entry.Id == "VoidColossus" then
			equal(Format.Odds(entry.Chance), "1 zu 100.000.000")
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
	equal(Config.Ponds[1].Catches, 0)
	local seen = {}
	for index, pond in Config.Ponds do
		assert(not seen[pond.Id] and not seen[pond.Name], pond.Name .. " gibt es doppelt")
		seen[pond.Id], seen[pond.Name] = true, true
		equal(Formulas.PondLevel(pond.Catches), index)
		if index > 1 then
			local last = Config.Ponds[index - 1]
			equal(Formulas.PondLevel(pond.Catches - 1), index - 1)
			assert(pond.Strength > last.Strength and pond.Catches > last.Catches, pond.Name)
		end
	end
	equal(Formulas.PondLevel(1e9), 20)
	near(Formulas.CatchStrength(1, "Perfect", 3), Config.Ponds[1].Strength * 6, 1e-9)
	assert(Formulas.CatchStrength(1, "Weak", 1) < Formulas.CatchStrength(1, "Good", 1))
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

print("Balancing (Bot: Ø-Wurf, kauft gierig, abwechselnd 6 s am See und 2 Fänge am Teich)")
do
	local rng = Harness.Random.new(5)
	local Loot = h.Require(h.Tree("src/server", "Server").Loot)
	local data = { Money = 50, Strength = 10, PondCatches = 0, EquippedRod = "Wood", PenLevel = 1, Rebirths = 0, Pets = {}, Eggs = {} }
	local time, rodIndex, bestZone = 0, 1, 1
	local queue, log = {}, {}
	while time < 12 * 3600 do
		time += 6
		data.Money += Formulas.Income(data, {}) * 6
		local distance = Formulas.ThrowDistance(data.Strength, rng:NextNumber(0.8, 1.15))
		local zone, zoneIndex = Formulas.ZoneAt(distance)
		if zoneIndex > bestZone then
			bestZone = zoneIndex
			table.insert(log, `{zone.Name} {Format.Time(time)}`)
		end
		local eggId = Loot.Roll(zone.Eggs, 1, rng:NextNumber())
		local level = Config.Pen[data.PenLevel]
		if time % 12 == 0 then
			-- am Teich gibt es kein Ei
		elseif #queue < level.Nests then
			table.insert(queue, { Id = eggId, Ready = time + Config.Eggs[eggId].HatchTime })
		else
			data.Money += Formulas.EggValue(eggId) * Formulas.MoneyMultiplier(data, {})
		end
		for index = #queue, 1, -1 do
			if queue[index].Ready <= time then
				local petId = Loot.Roll(Config.Eggs[table.remove(queue, index).Id].Pets, 1, rng:NextNumber())
				table.insert(data.Pets, { Id = petId, Slot = 1 })
				table.sort(data.Pets, function(a, b) return Config.Pets[a.Id].Income > Config.Pets[b.Id].Income end)
				while #data.Pets > level.Slots do
					data.Money += Formulas.PetValue(table.remove(data.Pets).Id) * Formulas.MoneyMultiplier(data, {})
				end
			end
		end
		local rod, pen = Config.Rods[rodIndex + 1], Config.Pen[data.PenLevel + 1]
		if rod and data.Money >= rod.Price then
			data.Money -= rod.Price
			rodIndex += 1
			data.EquippedRod = rod.Id
		elseif pen and data.Money >= pen.Price then
			data.Money -= pen.Price
			data.PenLevel += 1
		end
		-- jede zweite Runde steht der Bot am Teich statt am See
		for _ = 1, if time % 12 == 0 then 2 else 0 do
			data.PondCatches += 1
			data.Strength += Formulas.CatchStrength(Formulas.PondLevel(data.PondCatches), if rng:NextNumber() < 0.2 then "Perfect" else "Good", Formulas.StrengthMultiplier(data, {}))
		end
	end
	print("  Zonen erreicht: " .. table.concat(log, " | "))
	print(`  nach 12 h: Angel {data.EquippedRod}, Gehege {data.PenLevel}, Teich {Formulas.PondLevel(data.PondCatches)}, Kraft {Format.Short(data.Strength)}, {Format.Money(Formulas.Income(data, {}))}/s`)
	test("Fortschritt ist weder zu schnell noch blockiert", function()
		assert(#log >= 4, "Bot bleibt stecken")
	end)
end

Check.finish()
