--!strict
-- Piraten-Ei: aus der Schiffskanone geschossen, quer durch die Segel des Feindes, über die lebende Schatzkarte bis in die Goldhöhle.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local AWAY = cf(0, -2000, 0)
local GOLD, PALE, INK, RED = rgb(255, 190, 40), rgb(255, 236, 140), rgb(74, 42, 24), rgb(214, 38, 44)
local WOOD, DARK = rgb(134, 78, 44), rgb(38, 32, 50)
local WAVE = 20 * PI -- nach so vielen Studs wiederholen sich die Wellen

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(255, 150, 92), rgb(76, 52, 130), rgb(255, 214, 120))
	k:Fog(rgb(240, 140, 110), 120, 620)

	---------------------------------------------------------------- Abendmeer mit zwei Schiffen
	local sea = k:Model(function()
		k:Sheet(12, 14, function(i, j)
			local x, z = (i - 6) * 26, -60 + j * 19
			return vec(x, math.sin(z * 0.1 + math.sin(x * 0.045)) * 1.9 + math.sin(x * 0.09 + z * 0.2) * 0.8, z)
		end, function(_, _, center)
			return rgb(34, 58, 118):Lerp(rgb(255, 172, 118), math.clamp(center.Y / 5 + 0.36, 0, 1))
		end, { Shine = 0.16, Shadow = false })
	end)
	k:Ball(vec(120, 120, 6), cf(-70, 34, 282), rgb(255, 240, 190), { Neon = true })
	k:Ball(vec(168, 168, 4), cf(-70, 34, 287), rgb(255, 190, 110), { Neon = true, Fade = 0.5 })
	for index = 1, 9 do
		k:Cloud(vec(-200 + index * 46, 52 + index % 3 * 26, 210 + index % 2 * 40), 26 + index % 4 * 7, rgb(255, 214, 180), rgb(190, 92, 130))
	end

	-- Schiff entlang X; an der Seite (Z) schauen die Kanonen heraus
	local function ship(hull: Color3, cloth: Color3, stripe: Color3): any
		return k:Model(function()
			local function edge(x: number): number
				return 8 + math.abs(x / 32) ^ 2.4 * 7
			end
			k:Sheet(9, 6, function(i, j)
				local x, a = -32 + i * 64 / 9, (j - 3) / 3 * PI / 2
				local wide = 9.5 * math.max(0.06, 1 - math.abs(x / 32) ^ 3) ^ 0.6
				return vec(x, edge(x) - math.cos(a) * 13, math.sin(a) * wide)
			end, function(i, j)
				return if j > 5 or j <= 1 then stripe elseif (i + math.floor(j)) % 2 == 0 then hull else Kit.Shade(hull, -0.12)
			end)
			k:Box(vec(52, 0.8, 15), cf(0, 5.4, 0), Kit.Shade(WOOD, -0.2))
			k:Box(vec(11, 7, 14), cf(-23, 10, 0), hull)
			k:Box(vec(12, 0.9, 15.4), cf(-23, 13.8, 0), GOLD)
			for side = -1, 1, 2 do
				for index = 0, 4 do -- Kanonen und Fenster
					k:Rod(1.7, 5, cf(-14 + index * 7, 3.6, side * 9) * turn(PI / 2, 0, 0), DARK)
					k:Rod(2.2, 0.6, cf(-14 + index * 7, 3.6, side * 11.2) * turn(PI / 2, 0, 0), GOLD)
				end
				for index = 0, 1 do
					k:Box(vec(2, 2.6, 0.4), cf(-25.4 + index * 4.6, 10.4, side * 7.1), PALE, { Neon = true })
				end
			end
			k:Bar(vec(28, 11, 0), vec(45, 18, 0), 0.9, WOOD)
			for mast = 0, 2 do
				local x, tall = -16 + mast * 15, if mast == 1 then 44 else 36
				k:Rod(1.2, tall, cf(x, tall / 2 + 4, 0), WOOD)
				local plane = cf(x, 0, 0) * turn(0, 0.75, 0)
				for level = 0, 1 do
					local top, wide = tall - level * (tall - 9) * 0.5, 9 + level * 3.4
					local high = (tall - 11) * 0.46
					k:Bar((plane * cf(0.4, top, -wide - 1)).Position, (plane * cf(0.4, top, wide + 1)).Position, 0.6, WOOD)
					k:Sheet(3, 2, function(i, j)
						local u, w = i / 3 * 2 - 1, j / 2
						return (plane * cf(0.8 + (1 - u * u * 0.6) * math.sin(w * PI) * 3.6 + w * 0.8, top - w * high, u * wide * (0.86 + w * 0.14))).Position
					end, function(i)
						return if i % 2 == 0 then cloth else Kit.Shade(cloth, 0.12)
					end)
				end
			end
			k:Box(vec(8, 5, 0.3), cf(3.4, 49.5, 0), DARK) -- Flagge mit Totenkopf
			k:Ball(vec(2.4, 2.2, 0.8), cf(3.4, 50, 0), WHITE, { Neon = true })
			k:Box(vec(1.4, 0.8, 0.8), cf(3.4, 48.7, 0), WHITE, { Neon = true })
		end)
	end
	local mine = ship(WOOD, rgb(250, 240, 220), RED)
	local enemy = ship(rgb(70, 60, 92), rgb(66, 56, 88), rgb(120, 40, 60))

	-- Grosse Bordkanone, Mündung nach vorn (-Z ihres Rahmens)
	local deck = vec(0, 5.8, 0)
	local gun = k:Model(function()
		for index = 0, 3 do
			k:Rod(7.4 - index * 0.22, 2.3, cf(0, 0, 5 - index * 2.1) * turn(PI / 2, 0, 0), if index % 2 == 0 then rgb(64, 66, 84) else rgb(78, 82, 104))
		end
		for index = 0, 3 do -- vorn hohl, dort schaut das Ei heraus
			k:Ring(cf(0, 0, -2.9 - index * 1.7), 3.1, 1.8, 14, function()
				return if index % 2 == 0 then rgb(64, 66, 84) else rgb(78, 82, 104)
			end)
		end
		for _, z in { 5.6, 0, -8.8 } do
			k:Ring(cf(0, 0, z), 3.7, 0.9, 14, function()
				return GOLD
			end)
		end
		k:Ball(vec(7, 7, 6), cf(0, 0, 6), rgb(64, 66, 84))
		k:Ball(vec(2.6, 2.6, 2.6), cf(0, 0, 9.4), GOLD)
		k:Rod(5.6, 0.3, cf(0, 0, -2.5) * turn(PI / 2, 0, 0), rgb(255, 120, 30), { Neon = true })
		for side = -1, 1, 2 do -- goldene Löwenaugen am Rohr
			k:Ball(vec(1.5, 1.2, 0.8), cf(side * 1.9, 3.2, -7.4) * turn(-0.6, side * 0.5, 0), rgb(255, 90, 40), { Neon = true })
		end
	end)
	k:Put(gun, AWAY)
	local fuse = {}
	for index = 1, 9 do
		fuse[index] = k:Ball(vec(0.55, 0.55, 0.55), AWAY, rgb(236, 214, 170))
	end
	local spark = k:Emit({ Kind = "Spark", At = AWAY, Rate = 70, Life = { 0.2, 0.6 }, Speed = { 4, 13 }, Spread = 180, Size = { { 0, 0.9 }, { 1, 0 } }, Colors = { PALE, rgb(255, 110, 30) } })
	local smoke = k:Emit({ Kind = "Smoke", At = AWAY, Area = vec(6, 6, 1), Rate = 0, Life = { 0.7, 1.7 }, Speed = { 10, 46 }, Spread = 34, Size = { { 0, 3 }, { 1, 14 } }, Fade = { { 0, 0.1 }, { 1, 1 } }, Colors = { rgb(255, 224, 180), rgb(120, 100, 120) }, Drag = 2, Glow = 0.6 })
	local blaze = k:Emit({ Kind = "Fire", At = AWAY, Area = vec(4, 4, 1), Rate = 0, Life = { 0.2, 0.6 }, Speed = { 18, 60 }, Spread = 24, Size = { { 0, 6 }, { 1, 0 } }, Colors = { PALE, rgb(255, 90, 20) } })
	local function shoot(at: CFrame, amount: number)
		k:Put(smoke.Parent, at)
		k:Put(blaze.Parent, at)
		smoke:Emit(amount)
		blaze:Emit(amount)
	end
	local shells = {} -- glühende Kugeln der Seeschlacht
	for index = 1, 7 do
		shells[index] = k:Model(function()
			k:Ball(vec(2.6, 2.6, 2.6), cf(), DARK)
			k:Ball(vec(2.1, 2.1, 8), cf(0, 0, 4), rgb(255, 120, 30), { Neon = true, Fade = 0.35 })
			k:Ball(vec(1.2, 1.2, 14), cf(0, 0, 7), PALE, { Neon = true, Fade = 0.5 })
		end)
		k:Put(shells[index], AWAY)
	end
	local planks = {} -- Splitter
	for index = 1, 46 do
		planks[index] = k:Box(vec(rnd:NextNumber(0.6, 1.4), 0.4, rnd:NextNumber(2, 7)), AWAY, if index % 4 == 0 then rgb(66, 56, 88) else Kit.Shade(WOOD, rnd:NextNumber(-0.2, 0.3)))
	end

	---------------------------------------------------------------- Lebende Schatzkarte
	local map = vec(0, -700, 0)
	local function paper(x: number, z: number): number -- Falten im Pergament
		return math.sin(x * 0.07) * 1.6 + math.sin(z * 0.055 + x * 0.02) * 2.2
	end
	local function ink(x: number, z: number): Vector3
		return map + vec(x, paper(x, z) + 0.35, z)
	end
	k:Sheet(11, 10, function(i, j)
		local x, z = (i - 5.5) * 14, -34 + j * 22
		return map + vec(x, paper(x, z) + math.max(0, math.abs(x) - 60) * 0.6, z)
	end, function(i, j, center)
		return rgb(244, 214, 150):Lerp(rgb(184, 128, 74), math.clamp(Kit.Noise(i * 0.9, j * 0.8) * 0.4 + math.max(0, math.abs(center.X) - 40) * 0.02, 0, 1))
	end, { Shadow = false })
	local function draw(points: { Vector3 }, width: number, color: Color3)
		for index = 1, #points - 1 do
			k:Bar(points[index], points[index + 1], width, color)
		end
	end
	local coast = {}
	for index = 0, 30 do -- Küstenlinie
		local a = index / 30 * 2 * PI
		local r = 1 + math.sin(a * 3) * 0.09 + math.sin(a * 5 + 1) * 0.06
		table.insert(coast, ink(math.cos(a) * 47 * r, 82 + math.sin(a) * 84 * r))
	end
	draw(coast, 1, INK)
	for index = 0, 7 do -- Berge klappen aus dem Papier
		local x, z = (if index % 2 == 0 then -1 else 1) * (20 + index % 3 * 8), 34 + index * 13
		local foot = ink(x, z)
		local tone = rgb(202, 150, 92)
		k:Tri(foot + vec(-8, 0, 0), foot + vec(0, 13 + index % 3 * 3, 2), foot + vec(8, 0, 0), tone)
		k:Tri(foot + vec(-3, 8.2, -0.3), foot + vec(0, 13 + index % 3 * 3, 1.6), foot + vec(3, 8.2, -0.3), WHITE)
		draw({ foot + vec(-8, 0, -0.2), foot + vec(0, 13 + index % 3 * 3, 1.8), foot + vec(8, 0, -0.2) }, 0.7, INK)
	end
	for index = 0, 9 do -- Palmen aus Tinte
		local x, z = (if index % 2 == 0 then 1 else -1) * (13 + index % 4 * 7), 14 + index * 13
		local foot = ink(x, z)
		draw({ foot, foot + vec(0.8, 4, 0), foot + vec(0.2, 8, 0) }, 0.8, INK)
		for leaf = 0, 4 do
			local a = leaf / 5 * 2 * PI
			k:Bar(foot + vec(0.2, 8, 0), foot + vec(0.2 + math.cos(a) * 4, 6.8, math.sin(a) * 4), 0.7, rgb(72, 112, 60))
		end
	end
	local rose = ink(-30, 12) -- Kompassrose
	for index = 0, 7 do
		local a, long = index * PI / 4, if index % 2 == 0 then 11 else 6
		k:Bar(rose, rose + vec(math.cos(a) * long, 0.2, math.sin(a) * long), 1.1, if index % 2 == 0 then RED else INK)
	end
	k:Ring(cf(rose) * turn(PI / 2, 0, 0), 7, 0.6, 16, function()
		return INK
	end)
	for index = 0, 11 do -- Wellen am Rand
		local x, z = (if index % 2 == 0 then -1 else 1) * (56 + index % 3 * 5), index * 15
		draw({ ink(x - 4, z), ink(x - 2, z + 1.8), ink(x, z), ink(x + 2, z + 1.8), ink(x + 4, z) }, 0.6, rgb(60, 110, 140))
	end
	local cross = vec(0, 0, 150)
	local route = {} -- gestrichelter Weg, wird beim Flug gezeichnet
	for index = 1, 26 do
		local z = -8 + index * 5.9
		route[index] = { At = vec(math.sin(z * 0.075) * 9 * math.min(1, (150 - z) / 40), 0, z), Part = k:Box(vec(1.5, 0.7, 3.4), AWAY, RED, { Neon = true }) }
	end
	local mark = k:Model(function()
		k:Bar(vec(-8, 0, -8), vec(8, 0.4, 8), 3, rgb(255, 44, 44), { Neon = true })
		k:Bar(vec(-8, 0, 8), vec(8, 0.4, -8), 3, rgb(255, 44, 44), { Neon = true })
	end)
	k:Put(mark, cf(ink(cross.X, cross.Z) + vec(0, 0.6, 0)))
	local beam = k:Ray(ink(0, 150), ink(0, 150) + vec(0, 90, 0), 12, 26, GOLD, 0.6)

	---------------------------------------------------------------- Schacht und Goldhöhle
	local pit = vec(0, -1500, 0) -- Boden der Höhle
	local stand = pit + vec(0, 1, 0)
	k:Tube({ pit + vec(0, 300, 0), pit + vec(0, 180, 0), pit + vec(0, 66, 0) }, 9, 12, function(share, side)
		return 15 + Kit.Noise(share * 14, side * 1.7) * 5
	end, function(i, j)
		return rgb(74, 46, 52):Lerp(rgb(176, 104, 64), Kit.Noise(i * 1.9, j * 2.3))
	end, { Mat = Enum.Material.Slate })
	for index = 0, 13 do -- Fackeln im Schacht
		local a = index * 1.3
		local spot = pit + vec(math.cos(a) * 13, 285 - index * 16, math.sin(a) * 13)
		k:Bar(spot, spot + vec(-math.cos(a) * 2.4, 3, -math.sin(a) * 2.4), 0.8, WOOD)
		k:Ball(vec(2.6, 3.8, 2.6), cf(spot + vec(-math.cos(a) * 2.8, 5, -math.sin(a) * 2.8)), rgb(255, 130, 30), { Neon = true })
		k:Ball(vec(1.5, 2.3, 1.5), cf(spot + vec(-math.cos(a) * 3.2, 4.8, -math.sin(a) * 3.2)), PALE, { Neon = true })
	end
	k:Sheet(7, 16, function(i, j) -- Kuppel der Höhle
		local a, lift = j % 16 / 16 * 2 * PI, -0.32 + i * 0.235
		local r = 66 + (Kit.Noise(i * 2.3, j % 16 * 1.9) - 0.5) * 17
		return pit + vec(math.cos(a) * math.cos(lift) * r, math.sin(lift) * r, math.sin(a) * math.cos(lift) * r)
	end, function(i, j, center)
		return rgb(66, 44, 74):Lerp(rgb(206, 124, 62), math.clamp(Kit.Noise(i * 2, j * 1.4) * 0.5 + 0.45 - (center.Y - pit.Y) / 90, 0, 1))
	end, { Mat = Enum.Material.Slate })
	k:Ball(vec(124, 32, 124), cf(pit + vec(0, -15, 0)), rgb(236, 160, 28), { Mat = Enum.Material.Foil, Shine = 0.12 })
	-- Höhe des Goldbergs an einer Stelle
	local function heap(x: number, z: number): number
		return pit.Y - 15 + 16 * math.sqrt(math.max(0, 1 - (x * x + z * z) / 3844))
	end
	for index = 1, 260 do -- Münzen
		local a, r = index * 2.4, 3.2 + (index / 260) ^ 0.7 * 40
		local x, z = math.cos(a) * r, math.sin(a) * r
		k:Rod(rnd:NextNumber(1.3, 2.1), 0.3, cf(x, heap(x, z) + 0.15, z) * turn(rnd:NextNumber(-0.7, 0.7), 0, rnd:NextNumber(-0.7, 0.7)), if index % 3 == 0 then PALE else GOLD, { Shine = 0.2, Neon = index % 5 == 0, Shadow = false })
	end
	local GEMS = { rgb(60, 220, 255), rgb(255, 60, 110), rgb(90, 255, 140), rgb(190, 90, 255) }
	for index = 1, 34 do -- Edelsteine
		local a, r = index * 2.4 + 1, 6 + index * 0.95
		local x, z, size = math.cos(a) * r, math.sin(a) * r, rnd:NextNumber(0.7, 1.3)
		k:Box(vec(size, size, size), cf(x, heap(x, z) + 0.5, z) * turn(0.8, a, 0.6), GEMS[index % 4 + 1], { Neon = true })
	end
	for side = -1, 1, 2 do -- offene Truhen, Säulen und Fackeln
		local at = cf(vec(side * 17, heap(17, 17) + 1.6, 17)) * turn(0, side * 0.55, 0)
		k:Box(vec(11, 5.4, 7), at * cf(0, 1, 0), WOOD)
		k:Rod(7, 11, at * cf(0, 6.4, 4) * turn(0, 0, PI / 2), Kit.Shade(WOOD, 0.15))
		for _, x in { -5, 0, 5 } do
			k:Box(vec(1.1, 5.8, 7.4), at * cf(x, 1, 0), GOLD)
		end
		k:Ball(vec(10, 4.4, 6), at * cf(0, 3.7, -0.2), PALE, { Neon = true })
		for index = 1, 9 do
			k:Rod(1.7, 0.35, at * cf(-4 + index % 5 * 2, 4.6 + index % 2, -1.6 + index % 3 * 1.4) * turn(index, 0, index * 2), if index % 2 == 0 then GOLD else PALE, { Shine = 0.2 })
		end
		local pole = vec(side * 30, heap(30, 14) + 1, 14)
		k:Bar(pole, pole + vec(0, 17, 0), 1.4, WOOD)
		k:Ball(vec(4, 6, 4), cf(pole + vec(0, 20, 0)), rgb(255, 120, 26), { Neon = true })
		k:Ball(vec(2.2, 3.4, 2.2), cf(pole + vec(0, 19.4, -1.2)), PALE, { Neon = true })
		k:Lamp(pole + vec(0, 20, -4), rgb(255, 170, 80), 2.4, 46)
	end
	-- Riesiger Totenkopffelsen an der Rückwand
	local skull = pit + vec(0, 22, 50)
	k:Ball(vec(40, 34, 24), cf(skull), rgb(226, 204, 172), { Mat = Enum.Material.Slate })
	k:Ball(vec(25, 15, 20), cf(skull + vec(0, -15, -2)), rgb(214, 188, 152), { Mat = Enum.Material.Slate })
	local eyes = {}
	for side = -1, 1, 2 do
		k:Ball(vec(12, 12.5, 7), cf(skull + vec(side * 8.6, -1, -9.6)), DARK)
		table.insert(eyes, k:Ball(vec(5.6, 6, 4), cf(skull + vec(side * 8.4, -1.4, -12)), rgb(70, 255, 170), { Neon = true }))
	end
	k:Ball(vec(4.4, 5.6, 4), cf(skull + vec(0, -7.6, -11)), DARK)
	for tooth = -2, 2 do
		k:Ball(vec(4, 7, 4), cf(skull + vec(tooth * 4.1, -20, -10 + math.abs(tooth) * 1.2)), WHITE)
	end
	k:Ray(pit + vec(0, 66, 6), pit + vec(0, 0, 6), 26, 40, PALE, 0.4)
	k:Lamp(pit + vec(0, 18, -14), rgb(255, 214, 130), 2, 60)
	local coins = {} -- fliegende Münzen
	for index = 1, 80 do
		coins[index] = k:Rod(rnd:NextNumber(1.1, 2), 0.32, AWAY, if index % 2 == 0 then PALE else GOLD, { Neon = index % 3 == 0, Shine = 0.2, Shadow = false })
	end
	local fire = k:Emit({ Kind = "Spark", At = cf(pit + vec(0, 1, 6)) * turn(PI / 2, 0, 0), Area = vec(50, 40, 1), Rate = 0, Life = { 1.2, 2.6 }, Speed = { 3, 9 }, Spread = 20, Size = { { 0, 0.8 }, { 1, 0 } }, Colors = { PALE, GOLD } })

	local fired, hit, landed = false, false, false
	local muzzle = deck + vec(0, 6.4, 0)
	return {
		Glow = GOLD, Light = 0.25, Say = "SCHATZ GEFUNDEN!", Stand = cf(stand), Rays = true,
		Shots = {
			{ Weight = 2, Start = function()
				k:Put(enemy, cf(16, 0, 168) * turn(0, 0.15, 0))
			end, Step = function(p, t) -- das Ei plumpst ins Rohr, die Lunte brennt, Schuss
				local roll = math.sin(t * 1.3) * 0.035
				k:Put(sea, cf(0, math.sin(t * 1.2) * 0.5, -t * 5 % WAVE - WAVE / 2))
				k:Put(mine, cf(0, 0, -6) * turn(roll, 0, 0))
				local down = Smooth(Part01(p, 0.2, 0.42))
				local boom = Part01(p, 0.8, 1)
				local kick = if boom > 0 then (1 - boom) ^ 2 * 5 else 0
				local barrel = cf(muzzle - vec(0, 0, kick)) * turn(0, PI, 0) * turn(Mix(1.05, 0.12, down), 0, 0)
				k:Put(gun, barrel)
				local drop = Part01(p, 0.02, 0.2)
				if boom <= 0 then
					local inside = barrel * cf(0, -2.2, Mix(-19, -5.4, drop ^ 2))
					k:Egg(inside * turn(-0.5 * (1 - drop), (1 - drop) * 6, math.sin(t * 9) * 0.06))
				else
					k:Egg(cf(muzzle + vec(0, 1 + boom * 5, 7 + boom * 60)) * turn(0, PI, boom * 9))
				end
				local burn = Part01(p, 0.36, 0.8)
				local last = barrel * cf(0, 3.4, 5)
				for index, bead in fuse do
					local share = (index - 1) / 8
					local spot = barrel * cf(math.sin(share * 5) * 1.4, 3.6 + share * 5, 5.4 + share * 2)
					local left = share <= 1 - burn
					k:Put(bead, if left and burn < 1 then spot else AWAY)
					last = if left then spot else last
				end
				k:Put(spark.Parent, if burn > 0 and burn < 1 then last else AWAY)
				if boom > 0 and not fired then
					fired = true
					shoot(cf(muzzle + vec(0, 1, 10)) * turn(0, PI, 0), 50)
				end
				for index, shell in shells do -- Einschläge ringsum
					local fly = (p * 1.7 + index * 0.21) % 1
					local x = (index - 4) * 21
					k:Put(shell, cf(Mix(x * 0.5 + 16, x, fly), math.sin(fly * PI) * 34 + 6, Mix(160, -40, fly)) * turn(-math.cos(fly * PI) * 0.6, PI, 0))
				end
				k.Shake = 0.04 + Part01(p, 0.6, 0.8) * 0.12 + (if boom > 0 then (1 - boom) * 1.3 else 0)
				local side = Smooth(Part01(p, 0.1, 0.72))
				k:Cam(muzzle + vec(Mix(22, 3.4, side), Mix(15, 1.6, side), Mix(12, 25, side)), muzzle + vec(0, Mix(6, 1, side), Mix(4, 6, side)), Mix(62, 56, side) + boom * 26, Mix(0.12, -0.05, side))
			end },
			{ Weight = 1.7, Start = function()
				k:Put(gun, AWAY)
				k:Put(spark.Parent, AWAY)
				for _, bead in fuse do
					k:Put(bead, AWAY)
				end
				k:Put(mine, cf(0, 0, -160))
			end, Step = function(p, t) -- mitfliegen und mitten durch das feindliche Schiff
				k:Put(sea, cf(0, math.sin(t * 1.2) * 0.5, -t * 26 % WAVE - WAVE / 2))
				local z = Mix(0, 252, p ^ 0.9)
				local crash = Part01(z, 160, 252)
				local at = vec(math.sin(p * 5) * 3, 17 + math.sin(p * PI) * 9, z)
				k:Egg(cf(at) * turn(0.35 + math.sin(p * 11) * 0.3, p * 26, math.sin(p * 9) * 0.35))
				k:Put(enemy, cf(6, -crash * 10, 160) * turn(crash * 0.5, 0.12, crash * 0.35))
				if crash > 0 and not hit then
					hit = true
					shoot(cf(at) * turn(0, PI, 0), 70)
					k:Bang(0.6, rgb(255, 170, 70), at)
				end
				for index, plank in planks do
					local a, wide = index * 2.4, 6 + index % 9 * 4
					k:Put(plank, if crash > 0 then cf(vec(math.cos(a) * wide * (0.2 + crash * 1.6), 22 + math.sin(a) * wide * (0.2 + crash) + crash * 9 - crash * crash * 16, 160 + crash * (index % 7 * 17))) * turn(t * 7 + index, index, t * 5) else AWAY)
				end
				for index, shell in shells do -- Gegenfeuer zischt vorbei
					local fly = (p * 2.4 + index * 0.29) % 1
					k:Put(shell, if crash > 0.2 then AWAY else cf(at + vec(math.cos(index * 2.4) * (8 + index), math.sin(index * 2.4) * 8, Mix(110, -30, fly))) * turn(0, PI, 0))
				end
				k.Shake = 0.16 + (if crash > 0 then (1 - crash) * 1.1 else 0)
				k:Cam(at + vec(math.sin(p * 4) * 7, 4.5 - p * 3, -17 + p * 3), at + vec(0, 0.5, 14), 74 + p * 12, math.sin(p * 6) * 0.24)
			end },
			{ Weight = 2.5, Guess = true, Start = function()
				k:Put(enemy, AWAY)
				k:Put(sea, AWAY)
				for _, list in { shells, planks } do
					for _, item in list :: { any } do
						k:Put(item, AWAY)
					end
				end
				k:Sky(rgb(96, 50, 30), rgb(26, 14, 24), rgb(255, 170, 80))
				k:Fog(rgb(120, 66, 38), 60, 190)
			end, Step = function(p, t) -- der rote Weg zeichnet sich, neben ihm klappen die Umrisse hoch
				local run = Smooth(p * 0.92 + 0.02)
				local head = run * #route
				local tip = route[1].At
				for index, dash in route do
					local on = Part01(head, index - 1, index)
					local ahead = (if route[index + 1] then route[index + 1].At else cross) - dash.At
					k:Put(dash.Part, if on > 0 then CFrame.lookAt(ink(dash.At.X, dash.At.Z) + vec(0, (1 - on) * 6, 0), ink(dash.At.X, dash.At.Z) + vec(0, (1 - on) * 6, 0) + ahead) else AWAY)
					tip = if on > 0 then dash.At else tip
				end
				for index = 0, 2 do
					local spot = vec((if index % 2 == 0 then 1 else -1) * 11, 0, 46 + index * 32)
					local rise = Kit.Back(Part01(head * 5.9 - 8, spot.Z - 44, spot.Z - 24))
					if rise > 0 then
						k:Ghost(index, cf(ink(spot.X, spot.Z)) * turn((1 - rise) * 1.5, math.sin(t * 2 + index) * 0.25 + (if index % 2 == 0 then -0.3 else 0.3), 0), 1.7)
					end
				end
				k:Put(mark, cf(ink(cross.X, cross.Z) + vec(0, 0.6 + math.abs(math.sin(t * 6)) * 0.8, 0)) * turn(0, math.sin(t * 2) * 0.1, 0))
				k:Aim(beam, ink(0, 150), ink(0, 150) + vec(0, 90, 0), p > 0.4)
				k.Shake = 0.03
				local z = -30 + p * 118
				local eye = ink(math.sin(z * 0.06) * 5, z) + vec(0, 19 - math.sin(p * PI) * 6, 0)
				k:Cam(eye, ink(math.sin((z + 40) * 0.06) * 5, z + 48) + vec(0, 3, 0), 68, math.sin(p * 7) * 0.09)
			end },
			{ Weight = 1.8, Say = true, Start = function()
				k:Sky(rgb(120, 66, 30), rgb(40, 22, 30), rgb(255, 190, 90))
				k:Fog(rgb(150, 88, 34), 40, 330)
			end, Step = function(p, t) -- Sturz durch den Schacht, Münzen wirbeln entgegen
				local y = Mix(286, 26, p ^ 1.25)
				local at = pit + vec(math.sin(p * 9) * 3, y, math.cos(p * 7) * 3)
				k:Egg(cf(at) * turn(math.sin(t * 4) * 0.7 - 0.5, t * 5, math.sin(t * 5) * 0.5))
				for index, coin in coins do
					local a = index * 2.4 + t * 1.6
					local r = 6.5 + index % 6 * 1.1
					k:Put(coin, cf(pit + vec(math.cos(a) * r, y - 60 + (index * 7.3 + t * 90) % 100, math.sin(a) * r)) * turn(t * 9 + index, index, 0))
				end
				k.Shake = 0.1 + p * 0.3
				k:Cam(at + vec(math.cos(p * 5) * 4, 15 - p * 3, math.sin(p * 5) * 4), at - vec(0, 24, 0), 78 + p * 14, p * 2.6)
			end },
			{ Weight = 1.7, Start = function()
				k:Fog(rgb(150, 92, 50), 60, 240)
				k:Bang(1, GOLD, stand + vec(0, 3, 0), true)
				fire.Rate = 40
				if not landed then
					landed = true
					shoot(cf(stand + vec(0, 1, 10)) * turn(PI / 2, 0, 0), 24)
				end
			end, Step = function(p, t) -- Goldfontäne, das Pet landet auf dem Schatz
				for index, coin in coins do
					local own = math.clamp(p * 1.35 - index % 8 * 0.04, 0, 1)
					local a, far = index * 2.4, 9 + index % 10 * 3.4
					local x, z = math.cos(a) * far * own ^ 0.8, math.sin(a) * far * own ^ 0.8
					k:Put(coin, cf(x, heap(x, z) + 0.3 + math.sin(own * PI) * (15 + index % 6 * 5), z) * turn(own * 20 + index, index, own * 11))
				end
				k:Pet(cf(stand + vec(0, 9 * (1 - Kit.Back(Part01(p, 0, 0.75))), 0)) * turn(0, (1 - Smooth(p)) * -6, 0))
				k.Shake = 0.6 * (1 - p) ^ 2
				k:Cam(stand + vec(24 * (1 - Smooth(p)), 13 - Smooth(p) * 9, -30 + p * 11), stand + vec(0, 3.8, 0), 62, (1 - Smooth(p)) * 0.12)
				for _, eye in eyes do
					eye.Color = rgb(255, 120, 60):Lerp(rgb(70, 255, 170), Smooth(p))
				end
			end },
		},
		View = function(t)
			return math.sin(t * 0.34) * 0.32, 0.03
		end,
		Idle = function(t) -- Münzen regnen langsam durch den Schacht, die Augen flackern
			for index, coin in coins do
				local a, r = index * 2.4, 15 + index % 8 * 3
				if math.sin(a) > -0.1 then
					local fall = (index * 0.137 + t * 0.16) % 1
					local x, z = math.cos(a) * r, math.sin(a) * r
					k:Put(coin, cf(x, Mix(pit.Y + 52, heap(x, z) - 1, fall), z) * turn(t * 3 + index, index, t * 2))
				else -- vorn bleibt die Sicht frei
					k:Put(coin, AWAY)
				end
			end
			for _, eye in eyes do
				eye.Transparency = 0.08 + math.abs(math.sin(t * 2.2)) * 0.2
			end
		end,
	}
end
