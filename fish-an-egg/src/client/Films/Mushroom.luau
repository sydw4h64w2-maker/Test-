--!strict
-- Pilzwald: Sturz durch ein verdrehtes Loch, von Hut zu Hut springen, Tanz auf der Leuchtscheibe, dann platzt der Riesenpilz.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local LIME, VIOLET, PINK, CYAN = rgb(180, 255, 90), rgb(150, 80, 255), rgb(255, 90, 200), rgb(70, 240, 230)
local CAPS = { rgb(240, 60, 90), VIOLET, rgb(40, 190, 210), rgb(255, 150, 50), PINK }

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(46, 26, 92), rgb(14, 10, 44), rgb(60, 150, 140))
	k:Fog(rgb(30, 20, 70), 30, 170)

	-- Riesenpilz; liefert die Höhe des Huts
	local function shroom(at: CFrame, high: number, wide: number, tone: Color3, lit: boolean?): any
		for part = 0, 3 do
			k:Rod(wide * (0.24 - part * 0.025), high / 4 + 0.5, at * cf(math.sin(part) * wide * 0.02, high * (part + 0.5) / 4, 0), rgb(236, 222, 240):Lerp(tone, 0.18 + part * 0.05))
		end
		k:Ball(vec(wide * 0.42, high * 0.06, wide * 0.42), at * cf(0, high * 0.74, 0), rgb(250, 236, 250))
		local hat = k:Ball(vec(wide, wide * 0.5, wide), at * cf(0, high, 0), tone, if lit then { Neon = true } else nil)
		k:Ball(vec(wide * 0.94, wide * 0.16, wide * 0.94), at * cf(0, high - wide * 0.09, 0), tone:Lerp(WHITE, 0.55), { Neon = true }) -- Lamellen leuchten
		for index = 1, 11 do
			local a, tilt = index * 2.4, 0.25 + index / 11 * 0.95
			local size = wide * (0.17 - index * 0.006)
			k:Ball(vec(size, size * 0.3, size), at * cf(0, high, 0) * turn(0, a, 0) * cf(0, wide * 0.245 * math.cos(tilt), wide * 0.49 * math.sin(tilt)) * turn(math.atan(math.tan(tilt) / 2), 0, 0), WHITE:Lerp(tone, 0.15), { Neon = index % 3 == 0 or lit == true })
		end
		return hat
	end

	-- das Loch: gedrehte Röhre mit Leuchtringen und Kram, der mitfällt
	local HOLE = 210
	local hole = vec(-700, 0, 0)
	local path = { hole, hole + vec(8, -50, 6), hole + vec(-10, -105, -8), hole + vec(9, -160, 5), hole + vec(0, -HOLE, 0) }
	k:Tube(path, 20, 10, function(share, side)
		return 13 + Kit.Noise(share * 24, side * 2) * 4
	end, function(i, j)
		return rgb(130, 66, 170):Lerp(rgb(50, 160, 150), Kit.Noise(i, j * 2)):Lerp(rgb(230, 100, 200), (i + j) % 2 * 0.25)
	end, { Mat = Enum.Material.Slate })
	for index = 1, 44 do -- Pilze wachsen aus der Wand
		local share = index / 45
		local spot = Kit.Curve(path, share)
		local at = cf(spot) * turn(0, index * 2.4, 0) * cf(0, 0, -13.5) * turn(PI / 2 - 0.5, 0, 0)
		local size = rnd:NextNumber(2.4, 5)
		k:Rod(size * 0.24, size, at * cf(0, size / 2, 0), rgb(240, 226, 244))
		k:Ball(vec(size, size * 0.55, size), at * cf(0, size, 0), CAPS[index % 5 + 1], { Neon = index % 2 == 0 })
	end
	for index = 1, 15 do -- Leuchtringe
		local share = index / 16
		local spot = Kit.Curve(path, share)
		k:Ring(CFrame.lookAt(spot, Kit.Curve(path, share + 0.02), vec(0, 0, 1)), 13.6, 0.6, 20, function(piece)
			return Color3.fromHSV((index * 0.11 + piece * 0.02) % 1, 0.7, 1)
		end, { Neon = true, Shadow = false })
	end
	local junk = {}
	for index = 1, 20 do -- Uhren, Tassen, Bücher schweben im Sturz
		junk[index] = { At = index * 2.4, R = 4 + index % 4 * 1.8, Drop = index * 9.6, Part = k:Model(function()
			local kind, tone = index % 3, CAPS[index % 5 + 1]
			if kind == 0 then
				k:Rod(3.4, 0.7, turn(PI / 2, 0, 0), rgb(255, 210, 90))
				k:Rod(2.8, 0.8, turn(PI / 2, 0, 0), WHITE)
				k:Box(vec(0.25, 1.2, 0.95), cf(0, 0.5, 0), rgb(30, 20, 40))
				k:Box(vec(0.9, 0.25, 0.95), cf(0.4, 0, 0), rgb(30, 20, 40))
			elseif kind == 1 then
				k:Rod(2, 1.6, cf(), tone)
				k:Rod(3.2, 0.3, cf(0, -0.9, 0), WHITE)
				k:Rod(1.7, 0.2, cf(0, 0.8, 0), LIME, { Neon = true })
			else
				k:Box(vec(2, 0.6, 2.8), cf(), tone)
				k:Box(vec(1.8, 0.4, 2.9), cf(0.2, 0, 0), WHITE)
			end
		end) }
	end

	-- Wald: Hüte als Trittsteine
	local steps, hats, hops = {}, {}, {}
	for index = 0, 6 do
		steps[index] = vec(math.sin(index * 1.9) * 12, 16 + index * 5 + math.sin(index * 2.6) * 3, -110 + index * 25)
		local wide = 15 + index % 3 * 3
		hops[index] = k:Model(function()
			hats[index] = shroom(cf(steps[index].X, -6, steps[index].Z), steps[index].Y + 6 - wide * 0.25, wide, CAPS[index % 5 + 1])
		end)
	end
	for index = 1, 46 do
		local a = index * 2.4
		local x, z = math.sin(a) * rnd:NextNumber(26, 78), -130 + index * 5
		if math.abs(x) > 22 then
			shroom(cf(x, -6, z) * turn(0, 0, rnd:NextNumber(-0.12, 0.12)), rnd:NextNumber(14, 58), rnd:NextNumber(10, 32), CAPS[index % 5 + 1], index % 3 == 0)
		end
	end
	shroom(cf(-26, -30, 128), 128, 120, rgb(60, 90, 220), true) -- der Urvater im Hintergrund
	shroom(cf(74, -30, 150), 84, 70, rgb(200, 60, 190), true)
	local crawler = {} -- leuchtende Riesenraupe
	for index = 0, 13 do
		crawler[index] = k:Model(function()
			local tone = if index % 2 == 0 then LIME else rgb(60, 220, 160)
			k:Ball(vec(13, 13, 11), cf(), tone, { Neon = index % 2 == 0 })
			for side = -1, 1, 2 do
				k:Rod(1.4, 6, cf(side * 4, -7, 0), rgb(90, 60, 140))
			end
			if index == 0 then
				for side = -1, 1, 2 do
					k:Ball(vec(5, 6, 3), cf(-5, 2.4, side * 3) * turn(0, PI / 2, 0), WHITE, { Neon = true })
					k:Ball(vec(2.6, 3.4, 2), cf(-6.6, 2.4, side * 3) * turn(0, PI / 2, 0), rgb(20, 14, 40))
					k:Bar(vec(-1, 6, side * 2), vec(-5, 13, side * 5), 0.7, rgb(90, 60, 140))
					k:Ball(vec(2.4, 2.4, 2.4), cf(-5, 13, side * 5), PINK, { Neon = true })
				end
			end
		end)
	end
	local wave = k:Ball(vec(1, 0.4, 1), cf(0, -900, 0), WHITE, { Neon = true, Fade = 0.4 }) -- Lichtwelle beim Landen
	local pop = k:Emit({ Kind = "Spark", At = cf(), Area = vec(5, 5, 1), Rate = 0, Life = { 0.6, 1.3 }, Speed = { 8, 22 }, Spread = 70, Pull = vec(0, -14, 0), Size = { { 0, 1.5 }, { 1, 0 } }, Colors = { LIME, PINK } })
	local landed = -1
	k:Sheet(8, 11, function(i, j)
		return vec((i - 4) * 28, Kit.Noise(i * 2, j * 3) * 5 - 9, -150 + j * 25)
	end, function(i, j)
		return rgb(30, 80, 76):Lerp(rgb(70, 50, 120), Kit.Noise(i * 2, j))
	end, { Mat = Enum.Material.Grass })
	k:Emit({ Kind = "Spark", At = cf(0, 30, -30), Area = vec(70, 50, 200), Rate = 55, Life = { 3, 5 }, Speed = { 0.4, 1.6 }, Spread = 180, Size = { { 0, 0 }, { 0.5, 0.8 }, { 1, 0 } }, Colors = { LIME, CYAN } })

	-- Leuchtscheibe
	local disco = vec(700, 0, 0)
	local rings = {}
	for ring = 0, 8 do
		rings[ring] = k:Rod(76 - ring * 8, 0.6 + ring * 0.05, cf(disco + vec(0, 10, 34)) * turn(PI / 2, 0, 0), WHITE, { Neon = true, Shadow = false })
	end
	local spokes = {}
	for index = 0, 11 do
		spokes[index] = k:Ball(vec(2.6, 30, 0.8), cf(disco), WHITE, { Neon = true, Fade = 0.35 })
	end
	k:Box(vec(160, 1, 80), cf(disco + vec(0, -0.5, 10)), rgb(34, 16, 60), { Shine = 0.2 })

	-- Lichtung mit Riesenpilz
	local glade = vec(0, 0, 900)
	k:Sheet(12, 12, function(i, j)
		local x, z = (i - 6) * 18, (j - 5) * 18
		local far = math.max(0, math.sqrt(x * x + z * z) - 26)
		return glade + vec(x, far * 0.12 + Kit.Noise(i * 2, j * 2) * math.min(5, far * 0.3) - 0.4, z)
	end, function(i, j)
		return rgb(40, 110, 80):Lerp(rgb(90, 70, 150), Kit.Noise(i, j * 1.4) * 0.8)
	end, { Mat = Enum.Material.Grass })
	for index = 0, 21 do
		local a = index * 2.4
		local r = 32 + index * 2.6
		if math.cos(a) > -0.72 then
			shroom(cf(glade + vec(math.sin(a) * r, 0, math.cos(a) * r)) * turn(0, index, math.sin(index) * 0.1), 12 + index % 5 * 8, 13 + index % 4 * 6, CAPS[index % 5 + 1])
		end
	end
	for index = 1, 70 do -- kleine Leuchtpilze und Farn
		local a, r = index * 2.4, 9 + index * 0.42
		local at = cf(glade + vec(math.sin(a) * r, 0, math.cos(a) * r))
		local size = rnd:NextNumber(0.8, 2.2)
		if math.cos(a) < -0.2 and r < 38 then
			continue -- hier fährt die Kamera
		end
		if index % 3 == 0 then
			for leaf = -2, 2 do
				k:Ball(vec(0.7, 4.6, 0.2), at * turn(0, index, leaf * 0.42) * cf(0, 2, 0), rgb(70, 210, 120))
			end
		else
			k:Rod(size * 0.26, size, at * cf(0, size / 2, 0), WHITE)
			k:Ball(vec(size, size * 0.6, size), at * cf(0, size, 0), if index % 2 == 0 then CYAN else PINK, { Neon = true })
		end
	end
	local boss = k:Model(function()
		k:Ball(vec(9, 14, 9), cf(0, 6, 0), rgb(246, 230, 246))
		k:Ball(vec(26, 17, 26), cf(0, 14, 0), rgb(210, 40, 110))
		k:Ball(vec(24, 5, 24), cf(0, 9.8, 0), rgb(255, 180, 230), { Neon = true })
		for index = 1, 16 do
			local tilt = 0.2 + index / 16 * 1.05
			k:Ball(vec(4, 1.5, 4) * (1.1 - index * 0.03), cf(0, 14, 0) * turn(0, index * 2.4, 0) * cf(0, 8.5 * math.cos(tilt), 13 * math.sin(tilt)) * turn(tilt * 1.15, 0, 0), LIME, { Neon = true })
		end
	end)
	k:Put(boss, cf(glade))
	local bits = {}
	for index = 1, 46 do
		bits[index] = k:Ball(vec(1, 0.6, 1) * rnd:NextNumber(1.4, 5), cf(0, -900, 0), ({ rgb(210, 40, 110), LIME, rgb(255, 180, 230) })[index % 3 + 1], { Neon = index % 3 == 1 })
	end
	local flies = {}
	for index = 1, 40 do
		flies[index] = k:Ball(vec(0.45, 0.45, 0.45), cf(0, -900, 0), if index % 3 == 0 then CYAN else LIME, { Neon = true, Shadow = false })
	end
	local spores = k:Emit({ Kind = "Smoke", At = cf(glade + vec(0, 4, 0)), Area = vec(6, 6, 6), Rate = 0, Life = { 2, 4 }, Speed = { 6, 22 }, Spread = 180, Drag = 1.4, Size = { { 0, 3 }, { 1, 12 } }, Fade = { { 0, 0.5 }, { 1, 1 } }, Colors = { LIME, VIOLET } })

	return {
		Glow = LIME, Light = 0, Say = "DIE SPOREN GLÜHEN ...", Stand = cf(glade),
		Shots = {
			{ Weight = 1.9, Step = function(p, t) -- freier Fall, alles dreht sich
				local share = 0.02 + p ^ 1.4 * 0.84
				local eye = Kit.Curve(path, share)
				local egg = Kit.Curve(path, share + 0.075)
				k:Egg(cf(egg) * turn(t * 2, t * 3, 0))
				for _, item in junk do
					local y = eye.Y - (item.Drop * 1.2 + t * 6) % 90
					local spot = Kit.Curve(path, math.clamp(-y / HOLE, 0, 1))
					k:Put(item.Part, cf(spot.X + math.cos(item.At + t * 0.6) * item.R, y, spot.Z + math.sin(item.At + t * 0.6) * item.R) * turn(t * 2 + item.At, t, item.At))
				end
				k.Shake = 0.06
				k.Eye = CFrame.lookAt(eye, egg, vec(math.cos(p * 7), 0, math.sin(p * 7))) -- die Kamera rollt beim Fallen
				k.Fov = 78 + p * 18
			end },
			{ Weight = 2.5, Start = function()
				k:Sky(rgb(70, 40, 140), rgb(18, 12, 60), rgb(50, 210, 190))
				k:Fog(rgb(46, 44, 120), 40, 330)
			end, Step = function(p, t) -- nah dran: jeder Hut leuchtet auf, wenn das Ei landet
				local walk = p * 5.99
				local index = math.floor(walk)
				local x = walk - index
				local from, to = steps[index], steps[math.min(index + 1, 6)]
				local egg = from:Lerp(to, x) + vec(0, math.sin(x * PI) * 11, 0)
				local squash = math.max(0, 1 - x * 7) + math.max(0, x * 7 - 6)
				k:Egg(cf(egg) * turn(x * 2 * PI, 0, math.sin(t * 8) * 0.1))
				if index ~= landed then
					landed = index
					hats[index].Material = Enum.Material.Neon
					k:Put(pop.Parent, cf(from + vec(0, 1, 0)) * turn(PI / 2, 0, 0))
					pop:Emit(26)
				end
				for number, hop in hops do -- der Hut federt nach
					local since = walk - number
					k:Put(hop, cf(0, if since > 0 and since < 1.4 then -2.6 * math.exp(-since * 4) * math.cos(since * 17) else 0, 0))
				end
				k:Set(wave, cf(from + vec(0, 0.5, 0)), vec(4 + x * 44, 0.3, 4 + x * 44), 0.35 + x * 0.65)
				for number, piece in crawler do
					local way = 46 - p * 84 + number * 9.4
					k:Put(piece, cf(way, 47 + math.sin(number * 0.8 - t * 5) * 5, 52 + math.sin(number * 0.35) * 8))
				end
				local base = from:Lerp(to, Smooth(x)) + vec(0, math.sin(x * PI) * 6, 0)
				local a = math.sin(p * 5) * 0.6
				k.Shake = squash * 0.16
				k:Cam(base + vec(math.sin(a) * 15, 5.5 + p * 2, -math.cos(a) * 15), egg:Lerp(base, 0.4) + vec(0, 3.4 + p * 3, 8), 74, math.sin(p * 9) * 0.12)
			end },
			{ Weight = 1.7, Guess = true, Start = function()
				k:Sky(rgb(46, 26, 92), rgb(14, 10, 44), rgb(60, 150, 140))
				k:Fog(rgb(30, 20, 70), 30, 170)
			end, Step = function(p, t) -- Tanz vor kreisenden Farben
				for ring, part in rings do
					part.Color = Color3.fromHSV((t * 0.28 + ring * 0.11) % 1, 0.75, 1)
				end
				for index, spoke in spokes do
					k:Put(spoke, cf(disco + vec(0, 10, 32.8)) * turn(0, 0, index * PI / 6 + t * 0.9) * cf(0, 17, 0))
					spoke.Color = Color3.fromHSV((index / 12 - t * 0.3) % 1, 0.4, 1)
				end
				for index = 0, 3 do
					local beat = t * 7 + index * PI / 2
					k:Ghost(if index == 1 and p > 0.4 then 0 else index + 1, cf(disco + vec((index - 1.5) * 13, math.abs(math.sin(beat)) * 2.4, 20 + math.cos(beat) * 1.5)) * turn(0, math.sin(beat * 0.5) * 1.2, math.sin(beat) * 0.35), 1.6)
				end
				k:Cam(disco + vec(math.sin(t * 1.4) * 5, 6 + math.sin(t * 2.2) * 1.4, -12 + p * 5), disco + vec(0, 7.5, 30), 62, math.sin(t * 1.8) * 0.16)
			end },
			{ Weight = 1.8, From = 4, Say = true, Step = function(p, t) -- der Pilz bläht sich auf
				local puff = math.sin(t * (6 + p * 9)) * 0.05 * p
				k:Put(boss, cf(glade + vec(math.sin(t * 41) * p * p * 0.5, puff * 12, 0)) * turn(puff, p * 0.6, puff * 1.4))
				spores.Rate = p * 60
				k:Fog(rgb(30, 20, 70):Lerp(rgb(70, 110, 50), p * 0.6), 40, 230)
				k.Shake = p * p * 0.45
				local a = 1.2 - p * 1.5
				k:Cam(glade + vec(math.sin(a) * (34 - p * 8), 2.4, -math.cos(a) * (34 - p * 8)), glade + vec(0, 9 + p * 3, 0), 72 - p * 10, math.sin(p * 4) * 0.12)
			end },
			{ Weight = 1.4, Start = function()
				spores.Rate = 0
				k:Fog(rgb(36, 26, 84), 40, 230)
				k:Put(boss, cf(0, -900, 0))
				k:Bang(1.2, LIME, glade + vec(0, 7, 0), true)
				spores:Emit(26)
			end, Step = function(p, t) -- Platsch: Stücke fliegen, das Pet landet
				for index, bit in bits do
					local a, far = index * 2.4, 8 + index % 9 * 5
					local own = p * 1.3
					k:Put(bit, cf(glade + vec(math.sin(a) * far * own, 9 + (16 + index % 5 * 6) * own - 46 * own * own, math.cos(a) * far * own)) * turn(t * 6 + index, index, t * 4))
				end
				local fall = 1 - Kit.Back(Part01(p, 0.1, 0.75))
				k:Pet(cf(glade) * cf(0, math.max(0, fall) * 13, 0) * turn(0, fall * 7, 0))
				k.Shake = 0.5 * (1 - p) ^ 2
				k:Cam(glade + vec(-16 * (1 - Smooth(p)), 1.6 + p * 2, -22 + p * 6), glade + vec(0, 8 - p * 5, 0), 66, (1 - Smooth(p)) * 0.3)
			end },
		},
		View = function(t)
			return Mix(0.5, -0.2, Smooth(t / 5)), -0.04
		end,
		Pose = function(t) -- wippt im Takt
			local beat = math.sin(t * 5)
			return cf(0, math.abs(beat) * 0.4, 0) * turn(0, math.sin(t * 1.25) * 0.4, beat * 0.09)
		end,
		Idle = function(t)
			for _, bit in bits do
				bit.Transparency = 1
			end
			for index, fly in flies do
				local a = index * 2.4 + t * (0.2 + index % 3 * 0.12)
				local r = 7 + index % 9 * 2.6
				k:Put(fly, cf(glade + vec(math.sin(a) * r, 2 + index % 7 * 1.9 + math.sin(t * 1.7 + index) * 1.2, math.cos(a) * r)))
				fly.Transparency = 0.5 + math.sin(t * 3 + index) * 0.5
			end
		end,
	}
end
