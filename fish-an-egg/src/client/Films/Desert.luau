--!strict
-- Wüste: über die Dünen zur Pyramide, eine Steinkugel jagt das Ei durch den Gang, im Grab öffnet sich der Sarkophag.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local GOLD, STONE, TEAL = rgb(255, 200, 60), rgb(196, 150, 96), rgb(40, 200, 200)

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(255, 180, 100), rgb(70, 110, 200), rgb(255, 230, 160))
	k:Fog(rgb(250, 190, 120), 60, 520)

	-- Dünen und Pyramiden
	local function dune(x: number, z: number): number
		local flat = math.clamp((math.abs(x) + math.abs(z - 30) - 60) / 60, 0, 1)
		return (math.sin(x * 0.055 + math.sin(z * 0.03) * 2) * 6 + math.sin(z * 0.06 + x * 0.02) * 5) * (0.2 + flat * 0.8)
	end
	k:Sheet(20, 22, function(i, j)
		local x, z = (i - 10) * 21, -300 + j * 21
		return vec(x, dune(x, z), z)
	end, function(i, j, center)
		return rgb(236, 182, 104):Lerp(rgb(255, 216, 146), math.clamp(center.Y / 14 + 0.5, 0, 1)):Lerp(rgb(214, 150, 84), Kit.Noise(i, j) * 0.25)
	end, { Mat = Enum.Material.Sand })
	local function pyramid(at: Vector3, size: number)
		for layer = 0, 17 do
			local wide = size * (1 - layer / 18.5)
			k:Box(vec(wide, size * 0.62 / 18 + 0.1, wide), cf(at + vec(0, (layer + 0.5) * size * 0.62 / 18, 0)), rgb(226, 176, 108):Lerp(rgb(246, 206, 140), layer % 2 * 0.6), { Mat = Enum.Material.Sandstone })
		end
		k:Rod(size * 0.05, size * 0.05, cf(at + vec(0, size * 0.64, 0)), GOLD, { Neon = true })
	end
	pyramid(vec(0, -2, 96), 120)
	pyramid(vec(-150, -4, 160), 80)
	pyramid(vec(150, -4, 190), 96)
	-- Eingang mit zwei Wächtern
	for side = -1, 1, 2 do
		k:Prop("Desert", "A", 2.3, cf(side * 15, 0, 26))
		k:Box(vec(4, 15, 6), cf(side * 6.5, 7, 33), STONE, { Mat = Enum.Material.Sandstone })
		for index = 0, 4 do
			k:Prop("Desert", "B", rnd:NextNumber(0.6, 1), cf(side * (24 + index * 13), 0, -20 - index * 24) * turn(0, index, 0))
		end
	end
	k:Box(vec(18, 4, 7), cf(0, 16, 33), STONE, { Mat = Enum.Material.Sandstone })
	k:Box(vec(6, 1.2, 0.6), cf(0, 16, 29.4), GOLD, { Neon = true })
	k:Box(vec(9.2, 14.4, 0.5), cf(0, 7, 33), rgb(24, 14, 18))
	k:Ball(vec(40, 40, 3), cf(-120, 120, 280), rgb(255, 240, 190), { Neon = true })
	local gust = k:Emit({ Kind = "Smoke", At = cf(0, 3, -60) * turn(0, PI / 2, 0), Area = vec(160, 8, 60), Rate = 26, Life = { 1.5, 3 }, Speed = { 20, 38 }, Spread = 6, Size = { { 0, 5 }, { 1, 15 } }, Fade = { { 0, 1 }, { 0.3, 0.8 }, { 1, 1 } }, Colors = { rgb(255, 214, 150) }, Glow = 0.2 })
	local dust = k:Emit({ Kind = "Smoke", At = cf(), Area = vec(2, 0.5, 2), Rate = 40, Life = { 0.5, 1.1 }, Speed = { 4, 10 }, Spread = 60, Size = { { 0, 2 }, { 1, 6 } }, Fade = { { 0, 0.65 }, { 1, 1 } }, Colors = { rgb(255, 220, 160) }, Glow = 0.1 })

	-- Riesiger Sandwurm: springt aus einer Düne, im Bogen über das Ei, und taucht wieder ab
	local worm = {}
	for index = 0, 27 do
		local size = if index < 20 then 15 - math.abs(index - 6) * 0.12 else 15 - (index - 18) * 1.35
		worm[index] = k:Model(function()
			if index == 0 then
				k:Rod(16, 9, turn(PI / 2, 0, 0), rgb(196, 120, 84))
				k:Rod(18, 2.6, cf(0, 0, -4) * turn(PI / 2, 0, 0), rgb(150, 80, 70))
				k:Rod(14.4, 0.8, cf(0, 0, -5) * turn(PI / 2, 0, 0), rgb(120, 20, 40))
				k:Rod(9, 0.9, cf(0, 0, -5.2) * turn(PI / 2, 0, 0), rgb(255, 90, 30), { Neon = true })
				k:Rod(4.4, 1, cf(0, 0, -5.4) * turn(PI / 2, 0, 0), rgb(255, 220, 110), { Neon = true })
				for tooth = 0, 15 do
					k:Ball(vec(1.5, 1.7, 6.4), turn(0, 0, tooth * PI / 8) * cf(0, 7, -6.6) * turn(0.42, 0, 0), rgb(255, 246, 220))
				end
				for eye = -1, 1, 2 do
					k:Ball(vec(2.4, 2.4, 2.4), cf(eye * 5.4, 7, 0.4), rgb(120, 255, 220), { Neon = true })
				end
			else
				k:Ball(vec(size, size, 9.6), cf(), rgb(214, 144, 96):Lerp(rgb(180, 100, 80), index % 2 * 0.45))
				k:Ball(vec(size + 1.1, size + 1.1, 3), cf(), rgb(150, 82, 72))
				k:Ball(vec(1.6, 5, 2.6), cf(0, size / 2 + 0.6, 0) * turn(0.6, 0, 0), rgb(120, 60, 62))
			end
		end)
		k:Put(worm[index], cf(0, -900, 0))
	end
	local function arch(s: number): Vector3
		local rise = math.sin(math.clamp(s, 0, 1) * PI) * 62
		local under = math.max(0, -s, s - 1) * 150
		return vec(Mix(-58, 52, s), rise - 16 - under, -92 + math.sin(s * 3) * 16)
	end
	local plumes = {}
	for side = 0, 1 do
		plumes[side] = k:Emit({ Kind = "Smoke", At = cf(arch(side) + vec(0, 14, 0)) * turn(PI / 2, 0, 0), Area = vec(16, 16, 2), Rate = 0, Life = { 0.8, 1.7 }, Speed = { 16, 44 }, Spread = 42, Pull = vec(0, -30, 0), Size = { { 0, 5 }, { 1, 15 } }, Fade = { { 0, 0.15 }, { 0.6, 0.5 }, { 1, 1 } }, Colors = { rgb(255, 214, 150), rgb(224, 164, 100) }, Glow = 0.1 })
	end

	-- Gang im Inneren
	local deep = vec(0, -400, 0)
	local LONG = 120
	k:Box(vec(13, 1, LONG), cf(deep + vec(0, -0.5, LONG / 2)), rgb(150, 110, 76), { Mat = Enum.Material.Cobblestone })
	k:Box(vec(13, 1, LONG), cf(deep + vec(0, 13.4, LONG / 2)), rgb(110, 78, 58), { Mat = Enum.Material.Sandstone })
	local torches = {}
	for side = -1, 1, 2 do
		k:Box(vec(1, 14, LONG), cf(deep + vec(side * 6.9, 6.5, LONG / 2)), rgb(176, 128, 84), { Mat = Enum.Material.Sandstone })
		for index = 0, 14 do
			local z = 4 + index * 8
			k:Box(vec(1.2, 14, 1.6), cf(deep + vec(side * 6.1, 6.5, z)), rgb(206, 158, 104), { Mat = Enum.Material.Sandstone })
			for row = 0, 5 do -- Schriftzeichen
				local tone = if (index + row) % 3 == 0 then TEAL else GOLD
				k:Box(vec(0.2, 0.3 + rnd:NextNumber(0, 0.7), 0.3 + rnd:NextNumber(0, 1)), cf(deep + vec(side * 6.35, 3 + row * 1.5, z + 2.4 + (row * 1.7 + index) % 3)), tone, { Neon = true })
			end
			if index % 2 == 0 then
				local at = deep + vec(side * 5.2, 6.4, z)
				k:Bar(at + vec(side * 0.5, -1.6, 0), at, 0.4, rgb(90, 60, 40))
				local flame = k:Ball(vec(0.9, 1.6, 0.9), cf(at + vec(0, 0.8, 0)), rgb(255, 170, 50), { Neon = true, Fade = 1 })
				table.insert(torches, { Z = z, Flame = flame, Side = side, Lamp = if side == 1 and index % 4 == 0 then k:Lamp(at + vec(-3, 1, 0), rgb(255, 160, 70), 0, 26) else nil })
			end
		end
	end
	local boulder = k:Model(function()
		k:Ball(vec(11.4, 11.4, 11.4), cf(), rgb(170, 130, 92), { Mat = Enum.Material.Slate })
		for index = 1, 34 do
			k:Ball(vec(2.6, 2.6, 1) * rnd:NextNumber(0.6, 1.4), turn(0, index * 2.4, 0) * turn(math.asin(index / 17.5 - 1), 0, 0) * cf(0, 0, -5.5), rgb(136, 100, 74), { Mat = Enum.Material.Slate })
		end
	end)
	k:Put(boulder, cf(0, -900, 0))

	-- Schatzkammer
	local hall = deep + vec(0, 0, 330)
	k:Box(vec(150, 1, 150), cf(hall + vec(0, -0.5, 0)), rgb(120, 86, 62), { Mat = Enum.Material.Marble, Shine = 0.12 })
	k:Box(vec(150, 60, 2), cf(hall + vec(0, 29, 46)), rgb(150, 106, 70), { Mat = Enum.Material.Sandstone })
	for side = -1, 1, 2 do
		k:Box(vec(2, 60, 150), cf(hall + vec(side * 62, 29, 0)), rgb(140, 98, 66), { Mat = Enum.Material.Sandstone })
		for index = 0, 5 do -- Säulen
			local at = cf(hall + vec(side * (24 + index % 2 * 14), 0, 34 - index * 17))
			k:Rod(5, 34, at * cf(0, 17, 0), rgb(214, 164, 106), { Mat = Enum.Material.Sandstone })
			for band = 0, 3 do
				k:Rod(5.5, 0.9, at * cf(0, 3 + band * 8.6, 0), if band % 2 == 0 then TEAL else GOLD, { Neon = band % 2 == 1 })
			end
			k:Rod(8, 2.4, at * cf(0, 34, 0), GOLD)
			k:Rod(7, 1.6, at * cf(0, 0.8, 0), GOLD)
		end
	end
	-- goldene Wand mit Sonne: hier erscheinen die Umrisse als Wandbilder
	k:Box(vec(56, 24, 0.6), cf(hall + vec(0, 14, 44.6)), rgb(255, 190, 70), { Neon = true, Fade = 0.1 })
	k:Ball(vec(19, 19, 0.8), cf(hall + vec(0, 15, 44)), rgb(255, 232, 150), { Neon = true })
	for index = 0, 23 do
		k:Box(vec(0.7, 7, 0.5), cf(hall + vec(0, 15, 44.1)) * turn(0, 0, index * PI / 12) * cf(0, 14, 0), rgb(255, 240, 180), { Neon = true })
	end
	for side = -1, 1, 2 do
		k:Box(vec(1.4, 26, 1.6), cf(hall + vec(side * 28.6, 14, 44)), GOLD)
	end
	k:Box(vec(58, 1.4, 1.6), cf(hall + vec(0, 26.6, 44)), GOLD)
	-- Schätze
	for index = 1, 230 do
		local a, r = index * 2.4, 13 + (index % 46) * 0.34
		local pile = math.max(0, 1 - math.abs(r - 20) / 8) * (2.4 + math.sin(a * 3) * 1.6)
		if math.cos(a) > -0.1 then
			k:Rod(rnd:NextNumber(0.9, 1.5), 0.22, cf(hall + vec(math.sin(a) * r, 0.1 + pile * (index % 5 / 5), math.cos(a) * r)) * turn(rnd:NextNumber(-0.7, 0.7), 0, rnd:NextNumber(-0.7, 0.7)), if index % 4 == 0 then rgb(255, 236, 140) else GOLD, { Shine = 0.25, Neon = index % 6 == 0 })
		end
	end
	for index = 0, 9 do
		local a = index * 0.63 - 2.8
		k:Ball(vec(1.4, 1.8, 1.4), cf(hall + vec(math.sin(a) * 15, 1.4, math.cos(a) * 15)), ({ rgb(255, 60, 90), rgb(60, 220, 255), rgb(120, 255, 120) })[index % 3 + 1], { Neon = true })
	end
	-- Goldberg mit Sarkophag
	k:Ball(vec(52, 6.6, 40), cf(hall), rgb(226, 160, 44), { Mat = Enum.Material.Sand })
	for index = 1, 330 do
		local a, r = index * 2.4, math.sqrt(index / 330)
		k:Rod(rnd:NextNumber(0.9, 1.6), 0.2, cf(hall + vec(math.sin(a) * r * 25, 3.32 * math.sqrt(1 - r * r * 0.97), math.cos(a) * r * 19)) * turn(rnd:NextNumber(-0.5, 0.5), 0, rnd:NextNumber(-0.5, 0.5)), if index % 5 == 0 then rgb(255, 240, 160) else GOLD:Lerp(rgb(230, 140, 30), index % 3 * 0.3), { Shine = 0.2 })
	end
	local stand = hall + vec(0, 3, 0)
	local coffin = k:Model(function()
		k:Box(vec(6.4, 3, 4), cf(0, 1.5, 0), rgb(220, 160, 50), { Shine = 0.15 })
		for index = -3, 3 do
			k:Box(vec(0.4, 3.1, 4.2), cf(index * 0.98, 1.5, 0), if index % 2 == 0 then TEAL else rgb(30, 60, 150))
		end
	end)
	k:Put(coffin, cf(stand))
	local lid = k:Model(function()
		k:Box(vec(6.8, 0.6, 4.4), cf(), GOLD, { Shine = 0.2 })
		k:Ball(vec(5.4, 1.4, 3), cf(0, 0.4, 0), rgb(255, 214, 90), { Shine = 0.2 })
		k:Ball(vec(1.8, 1.5, 1.8), cf(-1.9, 0.9, 0), rgb(40, 90, 200))
	end)
	k:Put(lid, cf(stand + vec(0, 3.2, 0)))
	local beams = {}
	for index = 1, 12 do
		beams[index] = k:Ray(stand, stand, 0.3, 3, rgb(255, 190, 80), 0.2)
	end
	local shaft = k:Ray(hall + vec(0, 58, 0), hall, 7, 20, rgb(255, 226, 150), 0.34)
	k:Lamp(hall + vec(0, 16, -6), rgb(255, 200, 120), 3, 60)
	k:Lamp(hall + vec(0, 14, 30), rgb(255, 180, 90), 2.5, 50)
	k:Emit({ Kind = "Spark", At = cf(hall + vec(0, 12, 0)), Area = vec(60, 24, 60), Rate = 40, Life = { 2, 4 }, Speed = { 0.2, 1 }, Spread = 180, Size = { { 0, 0 }, { 0.5, 0.45 }, { 1, 0 } }, Colors = { rgb(255, 230, 150) } })

	return {
		Glow = GOLD, Say = "DAS SIEGEL BRICHT ...", Stand = cf(stand), Light = 0.1,
		Shots = {
			{ Weight = 3.3, Step = function(p, t) -- Sandsturm, der Wurm springt über das Ei
				local z = Mix(-250, 14, p ^ 1.25)
				local x = math.sin(z * 0.03) * 16 * (1 - p)
				local lead = math.min(z + 16, 31)
				local ex = math.sin(lead * 0.03) * 16 * (1 - p)
				local egg = vec(ex, dune(ex, lead) + 0.6 + math.abs(math.sin(t * 5)) * 1.2, lead)
				k:Egg(cf(egg) * turn(t * 7, 0, 0))
				k:Put(dust.Parent, cf(egg - vec(0, 0.6, 0)))
				local head = Part01(p, 0.2, 0.74) * 2.05 - 0.12
				for index, piece in worm do
					local s = head - index * 0.034
					k:Put(piece, CFrame.lookAt(arch(s), arch(s + 0.02)) * turn(0, 0, t * 0.6))
				end
				plumes[0].Rate = if head > -0.05 and head < 0.95 then 80 else 0
				plumes[1].Rate = if head > 0.93 then 80 else 0
				k:Put(gust.Parent, cf(0, 5, z + 46) * turn(0, PI / 2, 0))
				local clear = Smooth(Part01(p, 0.66, 0.92)) -- hinter dem Sturm wartet die Pyramide
				k:Fog(rgb(206, 138, 84):Lerp(rgb(250, 190, 120), clear), Mix(34, 60, clear), Mix(230, 520, clear))
				k:Sky(rgb(206, 138, 84):Lerp(rgb(255, 180, 100), clear), rgb(120, 74, 70):Lerp(rgb(70, 110, 200), clear), rgb(240, 170, 100):Lerp(rgb(255, 230, 160), clear))
				local awe = Smooth(Part01(p, 0.22, 0.36)) * (1 - Smooth(Part01(p, 0.62, 0.78)))
				k.Shake = 0.05 + awe * 0.3
				local look = (egg + vec(0, 4 * (1 - p) + 2, 8)):Lerp(arch(math.clamp(head - 0.1, 0.1, 0.85)), awe * 0.5)
				k:Cam(vec(x, math.max(dune(x, z), dune(x, z + 6)) + 3.4, z), look, 72 + awe * 20, math.sin(p * 6) * 0.2)
			end },
			{ Weight = 1.9, Start = function()
				gust.Enabled = false
				for _, piece in worm do
					k:Put(piece, cf(0, -900, 0))
				end
				plumes[0].Rate, plumes[1].Rate = 0, 0
				dust.Rate = 60
				k:Fog(rgb(50, 26, 18), 30, 190)
			end, Step = function(p, t) -- die Kamera flieht rückwärts, dahinter Ei und Steinkugel
				local z = Mix(22, LONG - 8, p ^ 1.1)
				k:Egg(cf(deep + vec(math.sin(t * 7) * 1.2, 0.3 + math.abs(math.sin(t * 9)) * 1.3, z - 11)) * turn(t * 9, 0, 0))
				k:Put(boulder, cf(deep + vec(0, 5.7, z - 25 + p * 6)) * turn(z / 5.7, 0, 0))
				k:Put(dust.Parent, cf(deep + vec(0, 0.5, z - 19)))
				for _, torch in torches do
					local lit = z + 6 > torch.Z
					torch.Flame.Transparency = if lit then 0 else 1
					torch.Flame.Size = vec(0.9, 1.5 + math.sin(t * 17 + torch.Z) * 0.35, 0.9)
					if torch.Lamp then
						torch.Lamp.Brightness = if lit then 2.6 + math.sin(t * 13) * 0.4 else 0
					end
				end
				k.Shake = 0.14 + p * 0.14
				k:Cam(deep + vec(math.sin(t * 2) * 1, 3.2, z), deep + vec(0, 4.4, z - 20), 78, math.sin(t * 3) * 0.06)
			end },
			{ Weight = 1.7, Guess = true, Start = function()
				k:Fog(rgb(70, 36, 20), 60, 260)
			end, Step = function(p, t) -- Wandbilder erwachen
				for index = 0, 2 do
					local x = (index - 1) * 17
					local who = math.floor(p * 5 + index) % 5
					k:Ghost(if p > 0.72 and index == 1 then 0 else who + 1, cf(hall + vec(x, 6.4 + math.sin(t * 4 + index) * 0.4, 41)) * turn(0, PI * 0.5 * math.max(0, 1 - (p * 5 % 1) * 5), 0), 1.9)
				end
				k:Cam(hall + vec(-10 + p * 20, 9, 6), hall + vec(0, 11.5, 44), 62)
			end },
			{ Weight = 1.8, From = 4, Say = true, Step = function(p, t) -- Licht bricht aus dem Sarkophag
				k:Put(lid, cf(stand + vec(math.sin(t * 60) * 0.1 * p, 3.2 + p * p * 0.7, 0)) * turn(0, 0, math.sin(t * 47) * 0.03 * p))
				for index, ray in beams do
					local a = index * PI / 6
					local long = math.max(0, p * 1.5 - index % 4 * 0.15) * 20
					k:Aim(ray, stand + vec(math.cos(a) * 3, 3.1, math.sin(a) * 2), stand + vec(math.cos(a) * (3 + long), 3.1 + long * 0.5, math.sin(a) * (2 + long)), long > 0.2)
				end
				k.Shake = 0.05 + p * p * 0.3
				local a = -0.9 + p * 0.7
				k:Cam(stand + vec(math.sin(a) * (22 - p * 8), 12 - p * 6, -math.cos(a) * (22 - p * 8)), stand + vec(0, 3, 0), 60 - p * 6)
			end },
			{ Weight = 1.4, Start = function()
				k:Bang(1.4, GOLD, stand + vec(0, 4, 0), true)
				for _, ray in beams do
					k:Aim(ray, stand, stand, false)
				end
				k:Put(coffin, cf(0, -900, 0))
			end, Step = function(p, t) -- der Deckel fliegt davon, das Pet steigt auf
				k:Put(lid, cf(stand + vec(p * 26, 4 + math.sin(p * 2.6) * 16, p * 14)) * turn(p * 9, 0, p * 7))
				k:Pet(cf(stand) * cf(0, math.sin(Smooth(p) * PI) * 3, 0) * turn(0, (1 - Smooth(p)) * 8, 0))
				k.Shake = 0.6 * (1 - p) ^ 2
				k:Cam(stand + vec(0, 1.5 + p * 2.5, -9 - (1 - (1 - p) ^ 3) * 6), stand + vec(0, 5.5 - p * 2.6, 0), 60 + 30 * (1 - p) ^ 2)
			end },
		},
		View = function(t)
			return math.sin(t * 0.35) * 0.5, 0.2 + math.sin(t * 0.3) * 0.04
		end,
		Idle = function(t)
			k:Put(lid, cf(0, -900, 0))
			k:Aim(shaft, hall + vec(math.sin(t * 0.4) * 4, 58, 0), hall)
		end,
	}
end
