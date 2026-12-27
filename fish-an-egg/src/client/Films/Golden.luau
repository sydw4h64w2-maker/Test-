--!strict
-- Goldenes Ei: die Tresortür geht auf, Flug über Münzberge, Umrisse auf der Bühne, die Riesentruhe spuckt eine Fontäne aus Gold.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local GOLD, AMBER, PALE = rgb(255, 196, 50), rgb(226, 130, 24), rgb(255, 238, 160)
local STEEL, GEMS = rgb(96, 104, 128), { rgb(255, 60, 100), rgb(60, 210, 255), rgb(110, 255, 130), rgb(200, 100, 255) }

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(110, 58, 16), rgb(34, 14, 30), rgb(255, 180, 60))
	k:Fog(rgb(120, 66, 20), 70, 420)

	-- Tresor
	k:Box(vec(200, 120, 6), cf(0, 50, 8), rgb(46, 48, 64), { Mat = Enum.Material.DiamondPlate })
	for side = -1, 1, 2 do
		for index = 0, 5 do
			k:Box(vec(16, 16, 1.4), cf(side * (34 + index // 3 * 19), 4 + index % 3 * 19, 4.6), rgb(66, 70, 92):Lerp(STEEL, index % 2 * 0.4), { Mat = Enum.Material.Metal })
			k:Rod(3, 1, cf(side * (34 + index // 3 * 19), 4 + index % 3 * 19, 3.6) * turn(PI / 2, 0, 0), GOLD, { Shine = 0.2 })
		end
	end
	k:Box(vec(200, 1, 120), cf(0, -9.4, -50), rgb(40, 34, 48), { Mat = Enum.Material.Marble, Shine = 0.25 })
	local center = vec(0, 13, 3)
	k:Rod(41, 5, cf(center + vec(0, 0, 1.6)) * turn(PI / 2, 0, 0), rgb(255, 214, 110), { Neon = true }) -- Licht dahinter
	k:Ring(cf(center + vec(0, 0, 0.4)), 22, 5, 32, function(index)
		return if index % 4 == 0 then GOLD else STEEL
	end, { Mat = Enum.Material.Metal, Shine = 0.1 })
	local bolts = {}
	local door = k:Model(function()
		k:Rod(40, 5, turn(PI / 2, 0, 0), rgb(120, 128, 152), { Mat = Enum.Material.Metal, Shine = 0.12 })
		k:Rod(33, 5.8, turn(PI / 2, 0, 0), rgb(78, 84, 108), { Mat = Enum.Material.DiamondPlate })
		k:Rod(24, 6.4, turn(PI / 2, 0, 0), GOLD, { Shine = 0.2 })
		k:Rod(21, 6.8, turn(PI / 2, 0, 0), rgb(96, 104, 128), { Mat = Enum.Material.Metal })
		for index = 0, 23 do
			k:Ball(vec(1.6, 1.6, 1.6), turn(0, 0, index * PI / 12) * cf(0, 18.4, -2.8), GOLD, { Shine = 0.2 })
		end
	end)
	for index = 0, 11 do
		bolts[index] = k:Rod(2.6, 6, cf(), rgb(214, 220, 236), { Shine = 0.25 })
	end
	local wheel = k:Model(function()
		k:Ring(cf(0, 0, 0), 7.4, 1.5, 24, function()
			return GOLD
		end, { Shine = 0.2 })
		for spoke = 0, 4 do
			local at = turn(0, 0, spoke * 2 * PI / 5)
			k:Rod(1.1, 7.6, at * cf(0, 3.8, 0), GOLD, { Shine = 0.2 })
			k:Ball(vec(2.4, 2.4, 2.4), at * cf(0, 9.2, 0), rgb(255, 70, 80), { Neon = true })
		end
		k:Ball(vec(4, 4, 3), cf(), PALE, { Shine = 0.2 })
	end)
	local flood = {}
	for index = 1, 9 do
		flood[index] = k:Ray(center, center, 4, 16, rgb(255, 214, 110), 0.3)
	end

	-- Münzgebirge
	local land = vec(0, 0, 300)
	local function dune(x: number, z: number): number
		local valley = math.clamp((math.abs(x - math.sin(z * 0.035) * 16) - 7) / 26, 0, 1)
		return valley * (12 + math.sin(x * 0.09 + z * 0.05) * 7 + math.sin(z * 0.11) * 4)
	end
	k:Sheet(14, 24, function(i, j)
		local x, z = (i - 7) * 14, -130 + j * 13
		return land + vec(x, dune(x, z), z)
	end, function(i, j)
		return AMBER:Lerp(GOLD, Kit.Noise(i * 2, j * 1.6))
	end, { Mat = Enum.Material.Sand })
	for index = 1, 440 do
		local x, z = rnd:NextNumber(-60, 60), rnd:NextNumber(-126, 150)
		local size = rnd:NextNumber(1.6, 3.2)
		k:Rod(size, size * 0.2, cf(land + vec(x, dune(x, z) + 0.3, z)) * turn(rnd:NextNumber(-0.6, 0.6), 0, rnd:NextNumber(-0.6, 0.6)), if index % 7 == 0 then PALE else GOLD:Lerp(AMBER, index % 4 * 0.2), { Shine = 0.25, Neon = index % 9 == 0, Shadow = false })
	end
	for index = 1, 34 do
		local side = if index % 2 == 0 then 1 else -1
		local z = -124 + index * 7.6
		local x = math.sin(z * 0.035) * 16 + side * rnd:NextNumber(11, 26)
		local at = cf(land + vec(x, dune(x, z), z)) * turn(rnd:NextNumber(-0.3, 0.3), index, rnd:NextNumber(-0.4, 0.4))
		if index % 3 == 0 then -- Edelstein
			local tone = GEMS[index % 4 + 1]
			for layer = 0, 3 do
				k:Rod(6 - math.abs(layer - 1) * 1.9, 1.5, at * cf(0, 1 + layer * 1.4, 0), tone:Lerp(WHITE, layer * 0.12), { Neon = layer == 1, Shine = 0.3 })
			end
		elseif index % 3 == 1 then -- Pokal
			k:Ball(vec(6, 7, 6), at * cf(0, 7, 0), GOLD, { Shine = 0.25 })
			k:Rod(1.4, 5, at * cf(0, 2.6, 0), GOLD, { Shine = 0.25 })
			k:Rod(4, 1, at * cf(0, 0.6, 0), AMBER, { Shine = 0.25 })
			k:Rod(5.4, 0.6, at * cf(0, 9.2, 0), PALE, { Neon = true })
		else -- Barren
			for bar = 0, 5 do
				k:Box(vec(6, 1.8, 2.6), at * cf((bar % 2) * 1.2, 0.9 + bar // 2 * 1.9, (bar % 2 - 0.5) * 2.9) * turn(0, bar // 2 * 0.3, 0), if bar % 2 == 0 then GOLD else PALE, { Shine = 0.25 })
			end
		end
	end
	for index = 1, 4 do
		local z = -70 + index * 44
		local spot = land + vec(math.sin(z * 0.035) * 16 + (if index % 2 == 0 then 17 else -17), 4, z)
		k:Emit({ Kind = "Spark", At = cf(spot) * turn(PI / 2, 0, 0), Rate = 60, Life = { 1, 1.8 }, Speed = { 30, 46 }, Spread = 12, Pull = vec(0, -42, 0), Size = { { 0, 1.6 }, { 1, 0.6 } }, Colors = { PALE, GOLD } })
	end
	local rain = {}
	for index = 1, 90 do
		rain[index] = k:Rod(1.5, 0.3, cf(0, -900, 0), if index % 5 == 0 then PALE else GOLD, { Shine = 0.25, Neon = index % 6 == 0, Shadow = false })
	end

	-- Theater: Vorhang, Scheinwerfer
	local show = vec(700, 0, 0)
	k:Box(vec(110, 1, 50), cf(show + vec(0, -0.5, 14)), rgb(120, 60, 30), { Mat = Enum.Material.WoodPlanks, Shine = 0.15 })
	k:Box(vec(64, 34, 1), cf(show + vec(0, 13, 33)), rgb(240, 150, 40), { Neon = true })
	k:Ball(vec(30, 30, 1.4), cf(show + vec(0, 12, 32.4)), rgb(255, 206, 100), { Neon = true })
	local drapes = {}
	for side = -1, 1, 2 do
		drapes[side] = k:Model(function()
			for fold = 0, 9 do
				k:Rod(4.4, 36, cf(side * fold * 3.5, 16, math.sin(fold * 2) * 0.8), if fold % 2 == 0 then rgb(190, 20, 50) else rgb(230, 40, 70))
			end
			k:Box(vec(35, 1.6, 5.4), cf(side * 16, 0.4, 0), GOLD, { Shine = 0.2 })
		end)
		k:Put(drapes[side], cf(show + vec(side * 1.6, 0, 24)))
	end
	for fold = -9, 9 do
		k:Ball(vec(7, 11 - math.abs(fold % 3 - 1) * 2, 5), cf(show + vec(fold * 4.4, 27, 25)), if fold % 2 == 0 then rgb(170, 16, 44) else rgb(214, 34, 62))
		k:Ball(vec(1.5, 2.4, 1.5), cf(show + vec(fold * 4.4, 21.4, 24)), GOLD, { Neon = true })
	end
	local spots = {}
	for index = -1, 1 do
		spots[index] = k:Ray(show + vec(index * 22, 30, 4), show + vec(0, 0, 18), 1.4, 11, PALE, 0.13)
	end

	-- Schatzkammer mit Riesentruhe
	local hall = vec(0, 0, 900)
	k:Sheet(14, 14, function(i, j)
		local x, z = (i - 7) * 13, (j - 6) * 13
		return hall + vec(x, math.max(0, math.sqrt(x * x + z * z) - 24) * 0.24 + Kit.Noise(i * 2, j * 2) * 1.6 - 1.6, z)
	end, function(i, j)
		return AMBER:Lerp(GOLD, Kit.Noise(i * 2, j))
	end, { Mat = Enum.Material.Sand })
	for index = 1, 340 do
		local a, r = index * 2.4, math.sqrt(index / 340) * 62
		local size = rnd:NextNumber(1.2, 2.3)
		k:Rod(size, size * 0.2, cf(hall + vec(math.sin(a) * r, math.max(0, r - 24) * 0.24 + rnd:NextNumber(-0.5, 0.2), math.cos(a) * r)) * turn(rnd:NextNumber(-0.5, 0.5), 0, rnd:NextNumber(-0.5, 0.5)), if index % 6 == 0 then PALE else GOLD:Lerp(AMBER, index % 4 * 0.22), { Shine = 0.25, Shadow = false })
	end
	for index = 0, 17 do
		local a = index * 2.4
		local spot = hall + vec(math.sin(a) * (15 + index * 1.4), 0.6, math.abs(math.cos(a)) * 24 - 3)
		for layer = 0, 2 do
			k:Rod(3.4 - math.abs(layer - 1) * 1.3, 0.9, cf(spot + vec(0, layer * 0.8, 0)) * turn(0.2, 0, 0.2), GEMS[index % 4 + 1]:Lerp(WHITE, layer * 0.15), { Neon = layer == 1, Shine = 0.3 })
		end
	end
	local chest = hall + vec(0, 0, 26)
	local function plank(at: CFrame, size: Vector3, tone: Color3)
		k:Box(size, at, tone, { Mat = Enum.Material.WoodPlanks })
	end
	for side = -1, 1, 2 do
		plank(cf(chest + vec(side * 18, 7, 0)), vec(2, 15, 22), rgb(120, 50, 40))
		plank(cf(chest + vec(0, 7, side * 10)), vec(38, 15, 2), rgb(140, 58, 44))
		for band = -1, 1 do
			k:Box(vec(3, 15.6, 0.8), cf(chest + vec(band * 15, 7, side * 11.2)), GOLD, { Shine = 0.2 })
		end
		k:Box(vec(39, 2, 0.9), cf(chest + vec(0, 14, side * 11.2)), GOLD, { Shine = 0.2 })
	end
	k:Ball(vec(36, 9, 20), cf(chest + vec(0, 13, 0)), rgb(255, 206, 80), { Neon = true })
	k:Box(vec(6, 7, 1.4), cf(chest + vec(0, 11, -11.6)), PALE, { Shine = 0.25 })
	k:Ball(vec(2, 2.6, 1), cf(chest + vec(0, 11, -12.2)), rgb(60, 26, 20))
	local lid = k:Model(function() -- Deckel, dreht sich um die hintere Kante
		for slat = 0, 8 do
			local a = slat * PI / 8
			k:Box(vec(38, 4.4, 1.6), cf(0, math.sin(a) * 9, -11 - math.cos(a) * 11) * turn(PI / 2 + a, 0, 0) * turn(PI / 2, 0, 0), if slat % 2 == 0 then rgb(150, 62, 46) else rgb(126, 50, 40), { Mat = Enum.Material.WoodPlanks })
			for band = -1, 1 do
				k:Box(vec(3, 4.6, 2), cf(band * 15, math.sin(a) * 9.4, -11 - math.cos(a) * 11.4) * turn(PI / 2 + a, 0, 0) * turn(PI / 2, 0, 0), GOLD, { Shine = 0.2 })
			end
		end
	end)
	local function open(share: number)
		k:Put(lid, cf(chest + vec(0, 15, 11)) * turn(share * 1.75, 0, 0))
	end
	open(0)
	local beams = {}
	for index = -4, 4 do
		beams[index] = k:Ray(chest, chest, 2, 12, rgb(255, 214, 100), 0.26)
	end
	local fountain = k:Emit({ Kind = "Spark", At = cf(chest + vec(0, 14, 0)) * turn(PI / 2, 0, 0), Area = vec(20, 6, 1), Rate = 90, Life = { 1.4, 2.4 }, Speed = { 26, 44 }, Spread = 22, Pull = vec(0, -34, 0), Size = { { 0, 1.8 }, { 1, 0.6 } }, Colors = { PALE, GOLD }, On = false })
	k:Lamp(hall + vec(0, 14, -8), rgb(255, 220, 150), 2, 60)
	local function shine(t: number, share: number)
		for index, ray in beams do
			local lean = index * 0.24 + math.sin(t * 0.9 + index) * 0.08
			k:Aim(ray, chest + vec(index * 3.4, 14, 0), chest + vec(index * 3.4 + math.sin(lean) * 60 * share, 14 + math.cos(lean) * 60 * share, 0), share > 0.02)
		end
	end
	shine(0, 0)

	return {
		Glow = GOLD, Light = 0.05, Say = "GOLD ERWACHT ...", Stand = cf(hall),
		Shots = {
			{ Weight = 2, Step = function(p, t) -- Rad drehen, Riegel zurück, Tür auf, hinein
				local swing = Smooth(Part01(p, 0.48, 0.92)) * 1.9
				local at = cf(center + vec(-21, 0, -1.4)) * turn(0, swing, 0) * cf(21, 0, 0)
				k:Put(door, at)
				k:Put(wheel, at * cf(0, 0, -4.6) * turn(0, 0, Smooth(Part01(p, 0.04, 0.42)) * -9))
				local pull = Smooth(Part01(p, 0.3, 0.48)) * 4
				for index, bolt in bolts do
					k:Put(bolt, at * turn(0, 0, index * PI / 6) * cf(0, 19.6 - pull, 0) * turn(0, 0, PI / 2))
				end
				for index, ray in flood do
					local a = index * 0.7
					k:Aim(ray, center + vec(0, 0, -2), center + vec(math.cos(a) * 34, math.sin(a) * 24, -64), swing > 0.25)
				end
				k:Egg(cf(center + vec(0, -4 + math.sin(t * 3) * 0.5, -16 + p ^ 3 * 6)) * turn(0, t * 1.6, 0))
				k.Shake = if p > 0.3 and p < 0.52 then 0.16 else 0.02
				k:Cam(center + vec(16 - p * 16, -6 + p * 6, -52 + p ^ 3 * 30), center + vec(0, -1, 0), 64, (1 - p) * 0.08)
			end },
			{ Weight = 1.9, Step = function(p, t) -- tief durch das Münztal
				local z = Mix(-112, 128, p ^ 1.15)
				local function lane(at: number): Vector3
					return land + vec(math.sin(at * 0.035) * 16, 5 + math.sin(at * 0.08) * 2.4, at)
				end
				k:Egg(cf(lane(z + 17) + vec(0, math.sin(t * 4), 0)) * turn(t * 3, 0, math.sin(t * 2)))
				for index, coin in rain do
					local own = (t * 0.5 + index * 0.618) % 1
					k:Put(coin, cf(land + vec(math.sin(index * 7) * 34, 44 - own * 44, z + 8 + index % 15 * 4)) * turn(t * 6 + index, index, t * 4))
				end
				k.Shake = 0.05
				k:Cam(lane(z) + vec(0, 3, 0), lane(z + 18) + vec(0, 1.5, 0), 74, math.cos(z * 0.035) * -0.38)
			end },
			{ Weight = 1.8, Guess = true, Step = function(p, t) -- Vorhang auf
				local gap = Smooth(Part01(p, 0, 0.3)) * 24
				for side = -1, 1, 2 do
					k:Put(drapes[side], cf(show + vec(side * (1.6 + gap), 0, 24)))
				end
				local turnOf = math.floor(math.max(0, p - 0.12) * 4.5)
				local x = math.max(0, p - 0.12) * 4.5 - turnOf
				k:Ghost(if turnOf >= 3 then 0 else turnOf + 1, cf(show + vec(0, math.abs(math.sin(t * 5)) * 0.9, 17)) * turn(0, (1 - Smooth(x * 2.4)) * PI * 0.5 + math.sin(t * 2) * 0.3, 0), 2.6)
				for index, ray in spots do
					k:Aim(ray, show + vec(index * 22, 30, 4), show + vec(math.sin(t * 2 + index * 2) * 7, 0, 17))
				end
				k:Cam(show + vec(math.sin(t) * 3, 7, -17 + p * 5), show + vec(0, 9, 20), 62)
			end },
			{ Weight = 1.8, From = 4, Say = true, Step = function(p, t) -- es rumpelt in der Truhe
				local knock = math.max(0, math.sin(p * p * 30)) * p
				open(knock * 0.16)
				shine(t, knock)
				k.Shake = knock * 0.4
				k:Cam(chest + vec(-24 + p * 22, 5 + p * 5, -44 + p * 14), chest + vec(0, 10, 0), 62, -0.1 + p * 0.1)
			end },
			{ Weight = 1.5, Start = function()
				k:Bang(1.4, GOLD, chest + vec(0, 16, -6), true)
				fountain.Enabled = true
			end, Step = function(p, t) -- Deckel auf, das Pet springt heraus
				open(Kit.Back(Part01(p, 0, 0.45)))
				shine(t, 1)
				local jump = Smooth(Part01(p, 0.08, 0.8))
				k:Pet(cf(chest:Lerp(hall, jump) + vec(0, 10 * (1 - jump) + math.sin(jump * PI) * 15, 0)) * turn((1 - jump) * -2 * PI, 0, 0))
				k.Shake = if p > 0.78 and p < 0.92 then 0.3 else 0.12 * (1 - p)
				k:Cam(hall + vec(11 * (1 - p), 3 + p, -19 + p * 3), hall + vec(0, 15 - Smooth(p) * 11.6, 6 * (1 - p)), 66)
			end },
		},
		View = function(t)
			return math.sin(t * 0.4) * 0.35, 0.05
		end,
		Idle = function(t)
			shine(t, 1)
			for index, coin in rain do
				local own = (t * 0.4 + index * 0.618) % 1
				k:Put(coin, cf(hall + vec(math.sin(index * 7) * 30, 32 - own * 33, 5 + index % 13 * 2.2)) * turn(t * 5 + index, index, t * 4))
			end
		end,
	}
end
