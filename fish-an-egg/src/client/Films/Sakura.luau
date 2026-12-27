--!strict
-- Kirschblüten: auf dem Fluss durch einen Tunnel aus Toren, Schatten hinter Papierwänden, dann öffnen sich Türen zum Mondsee.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local RED, INK, PINK = rgb(214, 44, 48), rgb(40, 26, 38), rgb(255, 160, 205)

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(150, 70, 140), rgb(26, 18, 62), rgb(255, 150, 170))
	k:StarField(90, rgb(255, 220, 240))
	k:Fog(rgb(140, 70, 120), 50, 330)

	-- Fluss mit Ufern, Bäumen und Laternen
	local function bend(z: number): number
		return math.sin(z * 0.035) * 9
	end
	k:Box(vec(300, 0.4, 330), cf(0, -0.6, -90), rgb(50, 50, 120), { Mat = Enum.Material.Glass, Shine = 0.25, Shadow = false })
	for side = -1, 1, 2 do
		k:Sheet(22, 4, function(i, j)
			local z = -230 + i * 11.4
			return vec(bend(z) + side * (8.5 + j * 9), if j == 0 then -1.4 else 0.6 + j * 1.6 + Kit.Noise(i * 1.8, j * 2.7 + side) * 2.4, z)
		end, function(i, j)
			return rgb(74, 100, 84):Lerp(rgb(120, 96, 120), Kit.Noise(i * 2, j * 3))
		end, { Mat = Enum.Material.Grass })
	end
	for index = 0, 25 do
		local z = -222 + index * 9
		local side = if index % 2 == 0 then 1 else -1
		k:Prop("Sakura", if index % 5 == 4 then "B" else "A", rnd:NextNumber(1.1, 1.8), cf(bend(z) + side * rnd:NextNumber(13, 17), 1.6, z) * turn(0, index, 0))
	end
	local floats = {}
	for index = 1, 46 do -- schwimmende Lichter
		local z = -226 + index * 5
		floats[index] = { At = vec(bend(z) + math.sin(index * 5) * 6.8, -0.1, z), Part = k:Box(vec(0.9, 0.9, 0.9), cf(), if index % 2 == 0 then rgb(255, 190, 90) else rgb(255, 130, 120), { Neon = true }) }
		if math.abs(floats[index].At.X - bend(z)) < 2.6 then
			floats[index].At += vec(3.4, 0, 0)
		end
	end
	for index = 1, 170 do -- Mondglitzern
		local z = -230 + index * 1.45
		k:Box(vec(rnd:NextNumber(0.5, 2.6), 0.05, 0.12), cf(bend(z) + rnd:NextNumber(-8, 8), -0.36, z), rgb(255, 200, 226), { Neon = true, Fade = 0.35 })
	end
	-- Brücke
	for index = 0, 14 do
		local a = (index - 7) / 7
		k:Box(vec(2, 0.5, 5), cf(bend(-176) + a * 13, 8 - a * a * 6.4, -176) * turn(0, 0, -a * 0.62), rgb(170, 52, 52))
		for side = -1, 1, 2 do
			k:Rod(0.34, 2.4, cf(bend(-176) + a * 13, 9.4 - a * a * 6.4, -176 + side * 2.4), RED)
		end
	end
	-- Tore
	local gates = {}
	for index = 0, 15 do
		local z = -138 + index * 7.4
		local at = cf(bend(z), 0, z) * turn(0, -math.cos(z * 0.035) * 0.3, 0)
		gates[index] = z
		for side = -1, 1, 2 do
			k:Rod(1.1, 13, at * cf(side * 6.6, 5, 0) * turn(0, 0, side * 0.04), RED)
			k:Rod(1.4, 1.6, at * cf(side * 6.9, -0.4, 0), INK)
			k:Ball(vec(1.1, 1.5, 1.1), at * cf(side * 4.6, 8.4, 0), rgb(255, 206, 120), { Neon = true })
		end
		k:Box(vec(16.4, 0.9, 1.1), at * cf(0, 9.8, 0), RED)
		k:Box(vec(19, 0.8, 1.6), at * cf(0, 12, 0), RED)
		k:Box(vec(20.4, 0.7, 2), at * cf(0, 12.7, 0), INK)
		k:Box(vec(1.4, 1.6, 0.9), at * cf(0, 10.9, 0), rgb(250, 200, 80), { Neon = true })
	end
	local boat = k:Model(function() -- Seerose als Boot
		for index = 0, 9 do
			k:Ball(vec(1.9, 0.5, 3.6), turn(0, index * PI / 5, 0) * cf(0, 0.1, -2.1) * turn(-0.45, 0, 0), PINK:Lerp(WHITE, index % 2 * 0.4))
		end
		k:Rod(6.4, 0.3, cf(0, -0.3, 0), rgb(90, 170, 100))
	end)

	-- Blütensturm, folgt der Kamera
	local petals = {}
	for index = 1, 90 do
		petals[index] = k:Ball(vec(0.42, 0.08, 0.6), cf(0, -90, 0), if index % 3 == 0 then WHITE else PINK, { Shadow = false })
	end
	local function storm(center: Vector3, t: number, speed: number)
		for index, petal in petals do
			local own = (t * speed * 0.12 + index * 0.618) % 1
			local a, r = index * 2.4 + t * 0.7, 2.5 + index % 9 * 1.5
			k:Put(petal, cf(center + vec(math.cos(a) * r, math.sin(a) * r * 0.6 + 1, 34 - own * 44)) * turn(t * 3 + index, index, t * 2))
		end
	end

	-- Papierhaus
	local house = vec(400, 0, 0)
	k:Box(vec(70, 1, 130), cf(house + vec(0, -0.5, 20)), rgb(150, 110, 70), { Mat = Enum.Material.WoodPlanks })
	k:Box(vec(64, 17, 0.4), cf(house + vec(0, 8, 14)), rgb(255, 222, 168), { Neon = true })
	for index = -8, 8 do
		k:Box(vec(if index % 4 == 0 then 0.7 else 0.22, 17, 0.3), cf(house + vec(index * 3.6, 8, 4)), INK)
	end
	for index = 0, 5 do
		k:Box(vec(62, if index % 5 == 0 then 0.9 else 0.2, 0.3), cf(house + vec(0, index * 3.2, 4)), INK)
	end
	k:Box(vec(62, 5, 0.3), cf(house + vec(0, 18.4, 4)), INK)
	local doors = {}
	for index = 0, 5 do
		local z = 30 + index * 11
		for side = -1, 1, 2 do
			local tone = ({ rgb(240, 190, 80), rgb(226, 80, 100), rgb(90, 70, 150), rgb(250, 230, 214), rgb(200, 60, 80), rgb(250, 200, 90) })[index + 1]
			table.insert(doors, { Z = z, Side = side, Part = k:Model(function()
				k:Box(vec(11, 15, 0.5), cf(side * 5.5, 7.5, 0), tone)
				for edge = 0, 1 do
					k:Box(vec(11, 0.6, 0.7), cf(side * 5.5, 0.3 + edge * 14.4, 0), INK)
					k:Box(vec(0.6, 15, 0.7), cf(side * (0.3 + edge * 10.4), 7.5, 0), INK)
				end
				for bloom = 1, 5 do -- gemalter Blütenzweig
					local spot = cf(side * (1.6 + bloom * 1.6), 4 + bloom * 1.5, -0.3)
					k:Bar((spot * cf(0, 0, 0)).Position, (spot * cf(side * 1.7, 1.5, 0)).Position, 0.22, INK)
					for leaf = 0, 4 do
						k:Ball(vec(0.6, 0.9, 0.12), spot * turn(0, 0, leaf * PI / 2.5) * cf(0, 0.55, -0.05), PINK)
					end
				end
			end) })
			k:Box(vec(16, 24, 0.6), cf(house + vec(side * 27, 8, z)), rgb(110, 76, 60), { Mat = Enum.Material.WoodPlanks })
		end
		k:Box(vec(40, 6, 0.8), cf(house + vec(0, 18, z)), rgb(110, 76, 60), { Mat = Enum.Material.WoodPlanks })
	end
	local function slide(share: (z: number) -> number)
		for _, door in doors do
			k:Put(door.Part, cf(house + vec(door.Side * Smooth(share(door.Z)) * 11, 0, door.Z)))
		end
	end
	slide(function()
		return 0
	end)

	-- Mondsee
	local stand = house + vec(0, 0.4, 150)
	k:Box(vec(700, 0.4, 460), cf(stand + vec(0, -0.7, 170)), rgb(40, 34, 100), { Mat = Enum.Material.Glass, Shine = 0.3, Shadow = false })
	local moonAt = stand + vec(0, 44, 230)
	k:Ball(vec(92, 92, 5), cf(moonAt), rgb(255, 226, 226), { Neon = true })
	for index = 1, 3 do
		k:Ball(vec(92 + index * 13, 92 + index * 13, 4), cf(moonAt + vec(0, 0, index * 3)), rgb(255, 170, 200), { Neon = true, Fade = 0.62 + index * 0.1 })
	end
	for index = 1, 7 do
		k:Ball(vec(14, 11, 1), cf(moonAt + vec(math.sin(index * 5) * 28, math.cos(index * 3) * 26, -2.4)), rgb(246, 200, 212), { Neon = true })
	end
	for index = 1, 60 do -- Mondstrasse auf dem Wasser
		local z = 6 + index * 3.4
		k:Box(vec(rnd:NextNumber(3, 9) + index * 0.35, 0.05, 0.4), cf(stand + vec(rnd:NextNumber(-4, 4), -0.46, z)), rgb(255, 206, 220), { Neon = true, Fade = 0.3 })
	end
	local function pagoda(at: CFrame, size: number)
		for floor = 0, 4 do
			local wide, y = (13 - floor * 1.9) * size, floor * 6.4 * size
			k:Box(vec(wide * 0.72, 4.4 * size, wide * 0.72), at * cf(0, y + 2.2 * size, 0), rgb(120, 40, 56))
			for light = -1, 1 do
				k:Box(vec(1.1 * size, 2 * size, 0.3), at * cf(light * wide * 0.2, y + 2.2 * size, -wide * 0.36), rgb(255, 206, 110), { Neon = true })
			end
			for edge = 0, 3 do
				k:Box(vec(wide * 1.24, 0.6 * size, wide * 0.5), at * cf(0, y + 5.2 * size, 0) * turn(0, edge * PI / 2, 0) * cf(0, 0, -wide * 0.4) * turn(-0.42, 0, 0), INK)
			end
		end
		k:Rod(0.6 * size, 9 * size, at * cf(0, 35 * size, 0), rgb(250, 200, 80), { Neon = true })
	end
	for _, info in { { -62, 120, 1.5 }, { 74, 150, 1.9 } } do
		local at = cf(stand + vec(info[1], -1, info[2]))
		k:Ball(vec(60, 9, 44), at, rgb(60, 56, 76), { Mat = Enum.Material.Slate })
		pagoda(at * cf(0, 3, 0), info[3])
		for index = 0, 5 do
			k:Prop("Sakura", "A", 1.6, at * turn(0, index * 1.05, 0) * cf(0, 2.4, -19))
		end
	end
	for side = -1, 1, 2 do -- Äste rahmen das Schlussbild
		k:Prop("Sakura", "A", 2.6, cf(stand + vec(side * 30, -2, 26)) * turn(0, side, 0))
	end
	local ripples = {}
	for index = 0, 59 do
		ripples[index] = k:Box(vec(1, 0.06, 0.2), cf(0, -90, 0), rgb(255, 220, 240), { Neon = true, Fade = 0.3 })
	end
	local lights = {}
	for index = 1, 30 do -- Himmelslaternen
		lights[index] = { At = vec(rnd:NextNumber(-60, 60), rnd:NextNumber(4, 40), rnd:NextNumber(30, 120)), Part = k:Ball(vec(2, 2.8, 2), cf(0, -90, 0), rgb(255, 180, 90), { Neon = true }) }
	end
	local function ripple(t: number)
		for index, part in ripples do
			local ring = index // 20
			local own = (t * 0.45 + ring / 3) % 1
			local r = 2 + own * 15
			k:Set(part, cf(stand) * turn(0, index * PI / 10, 0) * cf(0, -0.42, -r), vec(r * 0.33, 0.06, 0.2), 0.2 + own * 0.8)
		end
		for index, light in lights do
			k:Put(light.Part, cf(stand + light.At + vec(math.sin(t * 0.6 + index) * 1.5, t * 0.8 % 30, 0)))
		end
	end

	return {
		Glow = rgb(255, 160, 214), Light = 0.15, Say = "DER WIND DREHT SICH ...", Stand = cf(stand),
		Shots = {
			{ Weight = 1.7, Step = function(p, t) -- knapp über dem Wasser
				local z = Mix(-222, -146, p)
				local egg = vec(bend(z + 13), 0.3 + math.sin(t * 3) * 0.15, z + 13)
				k:Put(boat, cf(egg) * turn(0, t, 0))
				k:Egg(cf(egg + vec(0, 0.3, 0)) * turn(math.sin(t * 3) * 0.06, t, 0))
				for index, light in floats do
					k:Put(light.Part, cf(light.At + vec(0, math.sin(t * 2 + index) * 0.12, 0)) * turn(0, index, 0))
				end
				storm(vec(bend(z), 3, z), t, 5)
				k:Cam(vec(bend(z) + 2 - p * 3, 1.3 + p * 2.6, z), egg + vec(0, 2.6, 8), 66, math.sin(p * 3) * 0.08)
			end },
			{ Weight = 1.8, Step = function(p, t) -- immer schneller durch die Tore
				local z = Mix(-146, -26, p ^ 1.7)
				local egg = vec(bend(z + 13), 2.4 + math.sin(t * 6) * 0.5, z + 13)
				k:Put(boat, cf(0, -90, 0))
				k:Egg(cf(egg) * turn(t * 3, t * 5, 0))
				storm(vec(bend(z), 4, z), t, 9 + p * 9)
				k.Shake = 0.03 + p * 0.1
				k:Cam(vec(bend(z), 4.2, z), vec(bend(z + 18), 4.6, z + 18), 70 + p * p * 30, math.sin(p * 7) * 0.3)
			end },
			{ Weight = 1.7, Guess = true, Step = function(p, t) -- Schattentheater hinter Papier
				for index = 0, 2 do
					local x = -21 + ((p * 0.9 + index / 3) % 1) * 42
					k:Ghost(if index == 1 and p > 0.4 then 0 else index + 1, cf(house + vec(x, 0.6 + math.abs(math.sin(t * 6 + index)) * 0.7, 10)) * turn(0, 0.5, 0), 1.9)
				end
				k:Cam(house + vec(-7 + p * 14, 6, -13 + p * 2), house + vec(-3 + p * 7, 6.6, 10), 58)
			end },
			{ Weight = 1.7, From = 4, Say = true, Step = function(p, t) -- eine Tür nach der anderen
				local z = Mix(17, 82, p ^ 1.3)
				slide(function(at)
					return Part01(z, at - 21, at - 5)
				end)
				storm(house + vec(0, 6, z), t, 8)
				k.Shake = 0.04
				k:Cam(house + vec(0, 6.4, z), house + vec(0, 7, z + 20), 66 + p * 14, 0)
			end },
			{ Weight = 1.5, Start = function()
				slide(function()
					return 1
				end)
				k:Fog(rgb(140, 70, 120), 120, 1500)
				k:Bang(0.8, PINK, stand + vec(0, 4, 0), true)
			end, Step = function(p, t) -- hinaus auf den See
				local s = Smooth(p)
				k:Pet(cf(stand) * cf(0, (1 - s) * 9, 0) * turn(0, (1 - s) * 9, 0))
				for index, petal in petals do -- der Blütenwirbel gibt das Pet frei
					local a, r = index * 2.4 + t * (6 - p * 4), 2 + index % 6 + p * p * 22
					k:Put(petal, cf(stand + vec(math.cos(a) * r, index / 90 * 11, math.sin(a) * r)) * turn(t * 3 + index, index, 0))
				end
				ripple(t)
				k:Cam(stand + vec(0, 3 + s * 1.5, -42 + s * 28), stand + vec(0, 5 - s * 2.4, 0), 64 - s * 4)
			end },
		},
		View = function(t)
			return -0.2 + math.sin(t * 0.35) * 0.25, 0.02
		end,
		Idle = function(t)
			ripple(t)
			storm(stand + vec(0, 4, 8), t, 2.4)
		end,
	}
end
