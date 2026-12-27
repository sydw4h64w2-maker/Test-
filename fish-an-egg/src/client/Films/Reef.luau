--!strict
-- Riff: Sprung ins Meer, durch den Fischschwarm unter einem Wal hindurch, in der Tiefsee geht ein Auge auf, dann öffnet sich die Riesenmuschel.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local AQUA, CORAL = rgb(90, 240, 255), rgb(255, 110, 120)
local TONES = { CORAL, rgb(255, 180, 70), rgb(190, 110, 255), rgb(90, 230, 190), rgb(255, 130, 210) }

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(255, 150, 110), rgb(90, 90, 210), rgb(255, 200, 120))
	k:Fog(rgb(255, 160, 120), 160, 1400)

	-- Wasseroberfläche: ein Stück mit echten Wellenbergen, das unter der Kamera durchzieht
	local function swell(x: number, z: number): number
		return math.sin(z * 0.15 + math.sin(x * 0.05) * 1.6) * 2.2 + math.sin(x * 0.13 + z * 0.06) * 1.1
	end
	local sea = k:Model(function()
		k:Sheet(10, 13, function(i, j)
			local x, z = (i - 5) * 18, -34 + j * 12
			return vec(x, swell(x, z), z)
		end, function(_, _, center)
			return rgb(8, 96, 176):Lerp(rgb(70, 214, 226), math.clamp(center.Y / 5 + 0.45, 0, 1))
		end, { Shine = 0.1, Shadow = false })
		for _ = 1, 80 do -- Schaum auf den Kämmen
			local x, z = rnd:NextNumber(-70, 70), rnd:NextNumber(-20, 118)
			local high = swell(x, z)
			if high > 1.1 then
				k:Ball(vec(rnd:NextNumber(3, 9), 0.5, rnd:NextNumber(0.7, 1.6)), cf(x, high + 0.1, z) * turn(0, math.cos(x * 0.05) * 0.4, 0), rgb(236, 252, 255), { Neon = true, Fade = 0.15 })
			end
		end
	end)
	local deep = k:Box(vec(900, 1, 900), cf(0, -7, 40), rgb(10, 100, 180), { Shadow = false })
	local dusk = k:Model(function() -- Sonnenuntergang mit Lichtstrasse
		k:Ball(vec(70, 70, 4), cf(0, 16, 270), rgb(255, 226, 130), { Neon = true })
		k:Ball(vec(94, 94, 3), cf(0, 16, 274), rgb(255, 170, 90), { Neon = true, Fade = 0.6 })
		for index = 1, 26 do
			k:Ball(vec(rnd:NextNumber(4, 10) + index * 0.5, 0.3, 1), cf(rnd:NextNumber(-5, 5), 2.6, 44 + index * 8), rgb(255, 214, 130), { Neon = true, Fade = 0.1 })
		end
	end)
	local splash = k:Emit({ Kind = "Smoke", At = cf(0, 0, 30) * turn(PI / 2, 0, 0), Area = vec(5, 5, 1), Rate = 0, Life = { 0.5, 1 }, Speed = { 14, 34 }, Spread = 38, Pull = vec(0, -50, 0), Size = { { 0, 1.5 }, { 1, 5 } }, Fade = { { 0, 0.2 }, { 1, 1 } }, Colors = { WHITE, AQUA } })
	local splashed = false
	local shafts = {}
	for index = 1, 12 do
		shafts[index] = k:Ray(vec(0, 0, 0), vec(0, -80, 0), 3, 12, rgb(170, 240, 255), 0.2)
	end
	local bubbles = k:Emit({ Kind = "Spark", At = cf(0, -20, 0) * turn(PI / 2, 0, 0), Area = vec(6, 6, 4), Rate = 70, Life = { 0.8, 1.8 }, Speed = { 6, 16 }, Spread = 40, Size = { { 0, 0.6 }, { 1, 1.4 } }, Fade = { { 0, 0.2 }, { 1, 1 } }, Colors = { WHITE, AQUA }, On = false })
	local function light(center: Vector3, t: number)
		for index, shaft in shafts do
			local x, z = math.sin(index * 5) * 46, math.cos(index * 3) * 40 + 24
			local sway = math.sin(t * 0.6 + index) * 7
			k:Aim(shaft, center + vec(x + sway, 34, z), center + vec(x * 1.2 - 12, -40, z))
		end
	end

	-- Riffschlucht unter Wasser
	local reef = vec(0, -120, 200)
	k:Sheet(8, 20, function(i, j)
		local side = (i - 4) / 4
		return reef + vec(side * 44, -8 + math.abs(side) ^ 2.6 * 56 + Kit.Noise(i * 3, j * 2) * 7, -110 + j * 17)
	end, function(i, j)
		return rgb(66, 104, 150):Lerp(rgb(214, 190, 150), math.max(0, 1 - math.abs(i - 4.5) / 2.2)):Lerp(rgb(120, 80, 160), Kit.Noise(i, j * 3) * 0.4)
	end, { Mat = Enum.Material.Slate })
	for index = 1, 104 do -- Korallen
		local z = -100 + index * 3
		local side = if index % 2 == 0 then 1 else -1
		local x = side * rnd:NextNumber(11, 34)
		local at = cf(reef + vec(x, -6 + (math.abs(x) / 44) ^ 2.6 * 56, z)) * turn(0, index, -side * 0.4)
		local tone, kind = TONES[index % 5 + 1], index % 4
		if kind == 0 then -- Fächer
			for arm = -3, 3 do
				k:Bar((at * cf(0, 0, 0)).Position, (at * cf(arm * 1.7, 8 - math.abs(arm) * 0.8, 0)).Position, 0.7, tone)
			end
		elseif kind == 1 then -- Röhren
			for tube = 0, 4 do
				local high = 3 + tube * 1.5
				k:Rod(1.7, high, at * cf(math.cos(tube * 2.4) * 2, high / 2, math.sin(tube * 2.4) * 2), tone)
				k:Ball(vec(1.8, 0.8, 1.8), at * cf(math.cos(tube * 2.4) * 2, high, math.sin(tube * 2.4) * 2), tone:Lerp(WHITE, 0.6), { Neon = true })
			end
		elseif kind == 2 then -- Hirnkoralle
			k:Ball(vec(7, 5, 7), at, tone)
			for ring = 0, 3 do
				k:Ball(vec(7.1 - ring * 0.5, 0.5, 7.1 - ring * 0.5), at * cf(0, ring * 0.7, 0), tone:Lerp(WHITE, 0.4))
			end
		else -- Seegras
			for leaf = 0, 3 do
				k:Ball(vec(1, 14 + leaf * 2, 0.4), at * turn(math.sin(leaf * 3) * 0.2, leaf, 0.1) * cf(leaf - 1.5, 6, 0), rgb(60, 190, 120):Lerp(rgb(170, 230, 90), leaf / 4))
			end
		end
	end
	local fish = {}
	for index = 1, 46 do
		local tone = TONES[index % 3 + 1]
		fish[index] = k:Model(function()
			k:Ball(vec(0.7, 1.5, 2.6), cf(), tone)
			k:Ball(vec(0.74, 1.3, 0.5), cf(0, 0, -0.3), WHITE)
			k:Ball(vec(0.2, 1.5, 1), cf(0, 0, 1.5), tone:Lerp(WHITE, 0.4))
			k:Ball(vec(0.8, 0.4, 0.4), cf(0, 0.25, -0.9), rgb(20, 20, 30))
		end)
		k:Put(fish[index], cf(0, -600, 0))
	end
	local whale = k:Model(function()
		k:Ball(vec(22, 19, 64), cf(), rgb(50, 90, 150))
		k:Ball(vec(20, 14, 52), cf(0, -4, -4), rgb(196, 220, 240))
		for groove = -4, 4 do
			k:Ball(vec(0.7, 13.4, 42), cf(groove * 2, -5, -7), rgb(130, 160, 200))
		end
		k:Ball(vec(9, 8, 34), cf(0, 2, 38), rgb(50, 90, 150))
		for side = -1, 1, 2 do
			k:Ball(vec(20, 2, 9), cf(side * 10, 3, 56) * turn(0, side * 0.5, 0), rgb(44, 80, 140))
			k:Ball(vec(26, 2, 10), cf(side * 18, -5, -8) * turn(0, side * 0.6, side * -0.35), rgb(44, 80, 140))
			k:Ball(vec(1.6, 2, 2), cf(side * 10, -1, -20), rgb(14, 16, 26))
		end
	end)
	k:Put(whale, cf(0, -900, 0))

	-- Tiefsee: leuchtende Qualle als Lichtquelle, dann das Auge
	local abyss = vec(0, -600, 0)
	local jelly = k:Model(function()
		k:Ball(vec(46, 34, 46), cf(0, 6, 0), rgb(120, 110, 255), { Neon = true, Fade = 0.35 })
		k:Ball(vec(34, 24, 34), cf(0, 5, 0), rgb(220, 170, 255), { Neon = true, Fade = 0.1 })
		for index = 0, 13 do
			local a = index * PI / 7
			for part = 0, 4 do
				k:Ball(vec(2.4 - part * 0.3, 8, 2.4 - part * 0.3), cf(math.cos(a) * (15 - part) + math.sin(part * 1.5 + index) * 1.6, -9 - part * 6.4, math.sin(a) * (15 - part)), rgb(255, 150, 240):Lerp(rgb(110, 140, 255), part / 4), { Neon = true, Fade = 0.2 })
			end
		end
	end)
	k:Put(jelly, cf(abyss + vec(0, 12, 60)))
	local eyeAt = abyss + vec(0, 0, 260)
	k:Ball(vec(120, 96, 60), cf(eyeAt + vec(0, 0, 34)), rgb(26, 40, 66), { Mat = Enum.Material.Slate })
	for index = 1, 50 do
		local a, r = index * 2.4, 20 + index % 12 * 2.6
		k:Ball(vec(7, 5, 3), cf(eyeAt + vec(math.cos(a) * r, math.sin(a) * r * 0.8, 6 + r * 0.13)), rgb(40, 66, 100):Lerp(rgb(60, 110, 130), index % 4 / 4), { Mat = Enum.Material.Slate })
	end
	k:Ball(vec(34, 34, 20), cf(eyeAt + vec(0, 0, 4)), rgb(255, 210, 60), { Neon = true })
	k:Ball(vec(28, 28, 17), cf(eyeAt + vec(0, 0, 1.6)), rgb(255, 130, 30), { Neon = true })
	for index = 0, 23 do
		k:Bar(eyeAt + vec(math.cos(index * PI / 12) * 5, math.sin(index * PI / 12) * 5, -7.4), eyeAt + vec(math.cos(index * PI / 12) * 14, math.sin(index * PI / 12) * 14, -3.4), 0.7, rgb(255, 230, 120), { Neon = true })
	end
	local pupil = k:Ball(vec(7, 24, 6), cf(eyeAt + vec(0, 0, -6)), rgb(8, 6, 14))
	local lids = {}
	for side = -1, 1, 2 do
		lids[side] = k:Ball(vec(48, 34, 30), cf(eyeAt), rgb(34, 54, 86), { Mat = Enum.Material.Slate })
	end

	-- versunkener Tempel mit Riesenmuschel
	local temple = vec(0, -120, 700)
	k:Sheet(14, 14, function(i, j)
		return temple + vec((i - 7) * 16, Kit.Noise(i * 2, j * 2) * 3 - 3.4, (j - 5) * 16)
	end, function(i, j)
		return rgb(236, 214, 160):Lerp(rgb(150, 190, 190), Kit.Noise(i, j) * 0.6)
	end, { Mat = Enum.Material.Sand })
	for index = 0, 11 do
		local side = if index % 2 == 0 then 1 else -1
		local z = 8 + index // 2 * 14
		local broken = index % 5 == 3
		local high = if broken then 13 else 30
		local at = cf(temple + vec(side * (23 + index // 2 * 1.5), 0, z)) * turn(0, 0, if broken then 0.14 else 0)
		k:Rod(5, high, at * cf(0, high / 2, 0), rgb(200, 226, 220), { Mat = Enum.Material.Marble })
		for flute = 0, 7 do
			k:Rod(1, high, at * turn(0, flute * PI / 4, 0) * cf(0, high / 2, -2.4), rgb(230, 246, 240))
		end
		k:Box(vec(7, 2, 7), at * cf(0, high, 0), rgb(220, 240, 232))
		k:Box(vec(8, 2, 8), at * cf(0, 0.4, 0), rgb(180, 206, 204))
		for vine = 0, 3 do
			k:Ball(vec(1.4, 6, 1), at * turn(0, vine * 1.6 + index, 0) * cf(0, 3 + vine * 5, -2.9), TONES[(index + vine) % 5 + 1])
		end
	end
	for row = 0, 5 do -- Tempelgiebel hinten
		k:Box(vec(64 - row * 11, 3.4, 5), cf(temple + vec(0, 32 + row * 3.4, 88)), rgb(200, 226, 220), { Mat = Enum.Material.Marble })
	end
	for index = -3, 3 do
		k:Rod(5, 32, cf(temple + vec(index * 10, 16, 88)), rgb(190, 220, 216), { Mat = Enum.Material.Marble })
	end
	k:Ball(vec(40, 40, 3), cf(temple + vec(0, 20, 96)), rgb(150, 246, 255), { Neon = true, Fade = 0.1 })
	for index = 1, 14 do
		local a = index * 2.4
		k:Prop("Reef", if index % 3 == 0 then "B" else "A", rnd:NextNumber(0.8, 1.6), cf(temple + vec(math.sin(a) * (17 + index * 1.5), -1.4, math.abs(math.cos(a)) * 40 + 4)) * turn(0, a, 0))
	end
	local stand = temple + vec(0, 2.6, 0)
	local shells = {}
	for half = 0, 1 do
		shells[half] = k:Model(function()
			for rib = -6, 6 do
				local a = rib * 0.2
				for part = 0, 2 do
					k:Ball(vec(5.6, 2.4, 9), turn(0, a, 0) * cf(0, 1.4 * math.sin((part + 0.7) * 0.9), -4.5 - part * 4.6) * turn(0.34 * (1 - part), 0, 0), (if rib % 2 == 0 then rgb(255, 170, 200) else rgb(190, 140, 255)):Lerp(WHITE, part * 0.16))
				end
				k:Ball(vec(4.4, 1.4, 14), turn(0, a, 0) * cf(0, 0.2, -8.4), rgb(222, 150, 200))
				k:Ball(vec(1.4, 1.4, 1.4), turn(0, a, 0) * cf(0, 1.2, -17.4), AQUA, { Neon = true })
			end
		end)
	end
	local function open(share: number)
		k:Put(shells[0], cf(stand + vec(0, -1.6, 9)) * turn(0, 0, PI))
		k:Put(shells[1], cf(stand + vec(0, -0.6, 9)) * turn(share * 1.35, 0, 0))
	end
	open(0)
	local pearls = {}
	for index = 1, 26 do
		pearls[index] = k:Ball(vec(1, 1, 1) * rnd:NextNumber(0.5, 1.4), cf(0, -900, 0), if index % 2 == 0 then rgb(220, 250, 255) else rgb(255, 220, 240), { Fade = 0.35, Shine = 0.3, Shadow = false })
	end
	local function school(center: Vector3, t: number, radius: number, high: number)
		for index, one in fish do
			local a = index * 0.41 + t * 0.9
			local r = radius + index % 5 * 2.4
			k:Put(one, cf(center + vec(math.cos(a) * r, high + math.sin(index * 5 + t) * 4 + index % 4 * 2, math.sin(a) * r)) * turn(0, -a + PI + math.sin(t * 9 + index) * 0.15, 0))
		end
	end

	return {
		Glow = AQUA, Light = 0, Say = "ETWAS SCHAUT DICH AN ...", Stand = cf(stand),
		Shots = {
			{ Weight = 1.8, Step = function(p, t) -- Kopfsprung ins Meer
				k:Put(sea, cf(math.sin(t) * 1.5, math.sin(t * 1.8) * 0.5, -t * 7 % 41.9 - 21))
				local under = p > 0.42
				local y = if under then Mix(-2, -58, (p - 0.42) / 0.58) else 22 * (1 - (p / 0.42) ^ 2)
				k:Egg(cf(0, y - 2, 30) * turn(t * 3, t * 2, 0))
				if p > 0.36 and not splashed then
					splashed = true
					splash:Emit(40)
				end
				bubbles.Enabled = under
				k:Put(bubbles.Parent, cf(0, y + 2, 30) * turn(PI / 2, 0, 0))
				if under then
					deep.Transparency = 1
					k:Put(dusk, cf(0, -900, 0))
					k:Sky(rgb(16, 90, 170), rgb(100, 220, 250), rgb(30, 130, 200))
					k:Fog(rgb(24, 116, 190), 10, 130)
				end
				light(vec(0, if under then y + 6 else -90, 30), t)
				k.Shake = if under and p < 0.55 then 0.3 else 0.03
				k:Cam(vec(math.sin(p * 3) * 9, y + (if under then 10 - p * 6 else 4.5), 12 - p * 2), vec(0, y, 30), 68, if under then math.sin(p * 9) * 0.2 else 0)
			end },
			{ Weight = 1.9, Start = function()
				bubbles.Enabled = true
				k:Sky(rgb(16, 90, 170), rgb(100, 220, 250), rgb(30, 130, 200))
				k:Fog(rgb(24, 116, 190), 20, 170)
			end, Step = function(p, t) -- durch die Schlucht, der Wal zieht darüber
				local z = Mix(-92, 92, p)
				local eye = reef + vec(math.sin(p * 6) * 7, 8 + math.sin(p * 5) * 3, z)
				local egg = reef + vec(math.sin(p * 6 + 0.7) * 7, 6 + math.sin(t * 3), z + 15)
				k:Egg(cf(egg) * turn(0.3, t, math.sin(t * 2) * 0.3))
				k:Put(bubbles.Parent, cf(egg) * turn(PI / 2, 0, 0))
				school(reef + vec(0, 0, 40), t, 13, 8)
				k:Put(whale, cf(reef + vec(18 - p * 34, 42 - p * 5, 160 - p * 130)) * turn(math.sin(t) * 0.05, -0.3, 0.12))
				light(reef + vec(0, 20, z), t)
				k:Cam(eye, egg + vec(0, 4 + math.sin(p * PI) * 6, 8), 70, math.cos(p * 6) * -0.24)
			end },
			{ Weight = 1.7, Guess = true, Start = function()
				bubbles.Enabled = false
				k:Sky(rgb(6, 14, 40), rgb(4, 8, 26), rgb(16, 34, 80))
				k:Fog(rgb(6, 14, 40), 60, 330)
			end, Step = function(p, t) -- Umrisse schwimmen vor der Riesenqualle
				local pump = 1 + math.sin(t * 4) * 0.05
				k:Put(jelly, cf(abyss + vec(0, 12 + math.sin(t * 2) * 2, 60)) * turn(0, t * 0.3, math.sin(t) * 0.08 * pump))
				for index = 0, 2 do
					local a = p * 4 + index * 2 * PI / 3
					k:Ghost(if index == 1 and p > 0.45 then 0 else index + 1 + (if p > 0.6 then 2 else 0), cf(abyss + vec(math.sin(a) * 17, 5 + math.cos(a * 2) * 4, 34)) * turn(math.sin(t * 2 + index) * 0.35, math.cos(a) * 0.9, math.sin(t * 1.6 + index) * 0.4), 1.7)
				end
				k:Cam(abyss + vec(0, 3 + p * 3, 4), abyss + vec(0, 9, 50), 62, math.sin(p * 3) * 0.1)
			end },
			{ Weight = 1.9, From = 4, Say = true, Start = function()
				k:Fog(rgb(4, 10, 30), 40, 260)
			end, Step = function(p, t) -- das Auge
				local gap = Smooth(Part01(p, 0.3, 0.55)) * (1 - 0.9 * math.max(0, 1 - math.abs(p - 0.68) * 22))
				for side = -1, 1, 2 do
					k:Put(lids[side], cf(eyeAt + vec(0, side * (13 + gap * 18), -1 + gap * 7)))
				end
				local small = 7 - Part01(p, 0.72, 0.86) * 4.6
				k:Set(pupil, cf(eyeAt + vec(math.sin(t * 3) * 1.6 * (1 - p), 0, -7)), vec(small, 24, 6))
				k:Egg(cf(eyeAt + vec(4, -4, -42)) * turn(0.2, t, 0))
				k.Shake = Part01(p, 0.3, 1) * 0.22
				k:Cam(eyeAt + vec(6 - p * 6, -2 + p * 2, -58 - p * 6), eyeAt, 62 - Part01(p, 0.7, 1) * 22)
			end },
			{ Weight = 1.5, Start = function()
				k:Sky(rgb(16, 100, 170), rgb(110, 230, 250), rgb(50, 170, 210))
				k:Fog(rgb(30, 130, 190), 40, 260)
				k:Bang(1, AQUA, stand + vec(0, 3, 0), true)
			end, Step = function(p, t) -- die Muschel öffnet sich
				open(Kit.Back(Part01(p, 0.02, 0.7)))
				light(stand + vec(0, 12, 10), t)
				school(stand + vec(0, 0, 34), t, 20, 12)
				k:Pet(cf(stand) * cf(0, -1.6 * (1 - Smooth(p)), 0) * turn(0, (1 - Smooth(p)) * -6, 0))
				k.Shake = 0.3 * (1 - p) ^ 2
				k:Cam(stand + vec(22 * (1 - Smooth(p)), 12 - Smooth(p) * 8, -24 + p * 7), stand + vec(0, 3.4, 0), 60)
			end },
		},
		View = function(t)
			return -0.25 + math.sin(t * 0.3) * 0.3, 0.05
		end,
		Pose = function(t) -- schwebt im Wasser
			return cf(0, math.sin(t * 1.6) * 0.5 + 0.3, 0) * turn(math.sin(t * 1.1) * 0.08, math.sin(t * 0.8) * 0.5, math.sin(t * 1.3) * 0.08)
		end,
		Idle = function(t)
			open(1 + math.sin(t * 1.4) * 0.03)
			light(stand + vec(0, 12, 10), t)
			school(stand + vec(0, 0, 34), t, 20, 12)
			for index, pearl in pearls do
				local own = (t * 0.16 + index * 0.618) % 1
				k:Put(pearl, cf(stand + vec(math.sin(index * 7 + t) * 15, -2 + own * 26, 5 + index % 7 * 3)))
			end
		end,
	}
end
