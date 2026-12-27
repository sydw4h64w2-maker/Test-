--!strict
-- Glücks-Ei: eine Dominokette schleudert das Ei los, sein Flug malt eine graue Welt bunt, die Umrisse drehen sich im Riesenrad,
-- dann landet es als Sternschnuppe auf einer Insel aus Kleeblättern.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local AWAY = cf(0, -4000, 0)
local RAINBOW = { rgb(255, 60, 84), rgb(255, 146, 36), rgb(255, 226, 54), rgb(76, 226, 108), rgb(52, 196, 255), rgb(88, 106, 255), rgb(204, 84, 255) }
local GOLD, PALE, GREEN = rgb(255, 196, 50), rgb(255, 240, 160), rgb(58, 206, 92)
local STONES, TILES = 54, 34

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	local function dusk()
		k:Sky(rgb(150, 84, 190), rgb(34, 26, 96), rgb(255, 150, 170))
	end
	dusk()
	k:Fog(rgb(130, 80, 170), 110, 480)

	---------------------------------------------------------------- Spielzimmer: Dominokette und Wippe
	for plank = -4, 4 do
		k:Box(vec(21.6, 3, 300), cf(plank * 22, -1.5, 90), if plank % 2 == 0 then rgb(214, 142, 92) else rgb(200, 126, 80))
	end
	local function path(t: number): Vector3 -- Weg der Steine
		return vec(math.sin(t * PI * 2.4) * 19 * (1 - t * 0.35), 0, t * 168)
	end
	local stones = {}
	for index = 1, STONES do
		local t = (index - 1) / (STONES - 1)
		local spot, ahead = path(t), path(t + 0.01)
		local color = RAINBOW[index % 7 + 1]
		stones[index] = { At = CFrame.lookAt(spot, vec(ahead.X, 0, ahead.Z)), Model = k:Model(function()
			k:Box(vec(6, 10, 1.5), cf(0, 5, 0), color)
			k:Box(vec(5.2, 0.35, 1.7), cf(0, 5, 0), WHITE)
			for dot = 0, index % 3 + 1 do
				k:Ball(vec(1.3, 1.3, 1.8), cf(if dot % 2 == 0 then -1.3 else 1.3, 7.4 - dot // 2 * 4.6, 0), WHITE, { Neon = true })
			end
		end) }
	end
	for index = 1, 13 do -- Bauklötze, Bälle und Ringe ringsum
		local side = if index % 2 == 0 then 1 else -1
		local at = cf(side * (38 + index % 4 * 9), 0, index * 14 - 10) * turn(0, index, 0)
		local color = RAINBOW[index % 7 + 1]
		if index % 3 == 0 then
			k:Ball(vec(17, 17, 17), at * cf(0, 8.5, 0), color)
			k:Ball(vec(17.3, 4, 17.3), at * cf(0, 8.5, 0) * turn(0.5, 0, 0.3), WHITE)
		elseif index % 3 == 1 then
			for high = 0, index % 2 + 1 do
				k:Box(vec(12, 12, 12), at * cf(0, 6 + high * 12, 0) * turn(0, high * 0.5, 0), RAINBOW[(index + high * 2) % 7 + 1])
				k:Box(vec(8.4, 8.4, 12.3), at * cf(0, 6 + high * 12, 0) * turn(0, high * 0.5, 0), PALE)
			end
		else
			for ring = 0, 4 do
				k:Rod(16 - ring * 2.6, 3.4, at * cf(0, 1.7 + ring * 3.4, 0), RAINBOW[(index + ring) % 7 + 1])
			end
			k:Ball(vec(5, 5, 5), at * cf(0, 19, 0), GOLD)
		end
	end
	for index = 0, 25 do -- Lichterkette
		local t = index / 25
		local x = -80 + t * 160
		k:Ball(vec(2.6, 3.4, 2.6), cf(x, 52 - math.abs(math.sin(t * PI * 4)) * 11, 196), RAINBOW[index % 7 + 1], { Neon = true })
	end
	local lever = path(1) + vec(0, 0, 15)
	k:Rod(5, 9, cf(lever + vec(0, 2, 0)) * turn(0, 0, PI / 2), rgb(255, 90, 120))
	local plank = k:Model(function()
		k:Box(vec(8, 1.2, 30), cf(), rgb(80, 150, 255))
		k:Box(vec(8.4, 0.5, 4), cf(0, 0.6, 12), GOLD)
		k:Box(vec(8.4, 0.5, 4), cf(0, 0.6, -12), rgb(255, 90, 120))
	end)

	---------------------------------------------------------------- Graue Welt, die bunt wird
	local land = vec(0, -900, 0)
	local function hill(x: number, z: number): number
		return math.sin(x * 0.045 + 1) * 5 + math.sin(z * 0.05 + x * 0.02) * 6 + math.abs(x) ^ 1.5 * 0.022
	end
	local world = k:Model(function()
		k:Sheet(12, 13, function(i, j)
			local x, z = (i - 6) * 19, -30 + j * 23
			return land + vec(x, hill(x, z), z)
		end, function(i, j)
			return rgb(70, 196, 88):Lerp(rgb(176, 236, 92), Kit.Noise(i * 1.8, j * 1.3))
		end, { Shadow = false })
		for index = 1, 44 do -- Bäume
			local side = if index % 2 == 0 then 1 else -1
			local x, z = side * (15 + index * 7.3 % 74), index * 6.1 - 14
			local foot = land + vec(x, hill(x, z), z)
			local size = 7 + index % 4 * 1.6
			k:Rod(1.7, 8, cf(foot + vec(0, 3, 0)), rgb(140, 84, 56))
			local leaf = RAINBOW[index % 7 + 1]
			k:Ball(vec(size, size * 0.9, size), cf(foot + vec(0, 8 + size * 0.3, 0)), leaf)
			k:Ball(vec(size * 0.66, size * 0.6, size * 0.66), cf(foot + vec(size * 0.28, 9.6 + size * 0.45, -1)), Kit.Shade(leaf, -0.25))
		end
		for index = 1, 12 do -- Häuschen
			local side = if index % 2 == 0 then 1 else -1
			local x, z = side * (22 + index % 3 * 15), index * 21 + 4
			local at = cf(land + vec(x, hill(x, z), z)) * turn(0, -side * 0.7, 0)
			k:Box(vec(10, 10, 10), at * cf(0, 4, 0), Kit.Shade(RAINBOW[index % 7 + 1], -0.5))
			for step = 0, 4 do
				k:Box(vec(12.4 - step * 2.5, 1.5, 11.6), at * cf(0, 9.6 + step * 1.4, 0), RAINBOW[(index + 3) % 7 + 1])
			end
			k:Box(vec(2.6, 3, 10.4), at * cf(-2.4, 5, 0), PALE, { Neon = true })
			k:Box(vec(2.6, 5, 10.3), at * cf(2.2, 1.6, 0), rgb(150, 84, 50))
		end
		for index = 1, 60 do -- Blumen
			local x, z = math.sin(index * 5.3) * 30, index * 4.2 - 10
			k:Ball(vec(2, 1.2, 2), cf(land + vec(x, hill(x, z) + 1, z)), RAINBOW[index % 7 + 1])
		end
		for index = 1, 9 do
			k:Cloud(land + vec((index - 5) * 34, 58 + index % 3 * 13, 90 + index * 20), 22 + index % 3 * 6, WHITE, rgb(255, 190, 220))
		end
	end)
	-- jedes Teil merkt sich seine Farbe und wartet grau auf das Ei
	local paint: { { Part: BasePart, Color: Color3, Z: number } } = {}
	for _, part in world:GetDescendants() do
		if part:IsA("BasePart") then
			local color = part.Color
			table.insert(paint, { Part = part, Color = color, Z = k.Origin:PointToObjectSpace(part.CFrame.Position).Z })
			local light = color.R * 0.3 + color.G * 0.55 + color.B * 0.15
			part.Color = Color3.new(light * 0.7, light * 0.7, light * 0.76)
		end
	end
	table.sort(paint, function(a, b)
		return a.Z < b.Z
	end)
	local painted = 0

	-- Regenbogenschweif: sieben Bänder, die dem Ei folgen
	local tail: { { any } } = {}
	for band = 1, 7 do
		tail[band] = {}
		for index = 1, TILES do
			tail[band][index] = k:Box(vec(1, 0.4, 1), AWAY, RAINBOW[band], { Neon = true, Fade = 0.05 + index / TILES * 0.25 })
		end
	end
	local function trail(where: (p: number) -> Vector3, p: number, long: number, wide: number)
		for index = 1, TILES do
			local a, b = p - (index - 1) / TILES * long, p - index / TILES * long
			local from, to = where(a), where(b)
			local frame = CFrame.lookAt((from + to) / 2, from)
			local size = vec(wide, 0.4, (from - to).Magnitude * 1.08)
			for band = 1, 7 do
				k:Set(tail[band][index], if b < 0 then AWAY else frame * cf((band - 4) * wide, -0.6 + math.sin(index * 0.7 - p * 40) * 0.35, 0), size)
			end
		end
	end
	local function hideTrail()
		for _, list in tail do
			for _, item in list do
				k:Put(item, AWAY)
			end
		end
	end
	local function flight(p: number): Vector3
		local z = Mix(-6, 250, p)
		local x = math.sin(p * 9) * 13
		return land + vec(x, hill(x, z) + 17 + math.sin(p * 14) * 5, z)
	end

	---------------------------------------------------------------- Riesenrad
	local fair = vec(0, -1800, 0)
	local hub = fair + vec(0, 44, 40)
	k:Ball(vec(108, 108, 3), cf(hub + vec(0, 0, 22)), rgb(255, 214, 236), { Neon = true })
	k:Ball(vec(142, 142, 2), cf(hub + vec(0, 0, 26)), rgb(255, 120, 190), { Neon = true, Fade = 0.45 })
	k:Box(vec(260, 2, 160), cf(fair + vec(0, -1, 60)), rgb(62, 40, 104))
	local bulbs = {}
	local wheel = k:Model(function()
		for _, z in { -4.5, 4.5 } do
			k:Ring(cf(0, 0, z), 33, 1.3, 20, function(index)
				return if index % 2 == 0 then rgb(255, 244, 250) else rgb(255, 120, 170)
			end)
			k:Ring(cf(0, 0, z), 15, 0.9, 14, function()
				return GOLD
			end)
			for spoke = 0, 9 do
				local a = spoke * PI / 5
				k:Bar(vec(0, 0, z), vec(math.cos(a) * 33, math.sin(a) * 33, z), 0.8, RAINBOW[spoke % 7 + 1])
			end
		end
		for index = 0, 39 do
			local a = index * PI / 20
			bulbs[index + 1] = k:Ball(vec(1.9, 1.9, 1.9), cf(math.cos(a) * 34.6, math.sin(a) * 34.6, -5), PALE, { Neon = true })
		end
		k:Ball(vec(10, 10, 13), cf(), GOLD)
	end)
	k:Put(wheel, cf(hub))
	k:Bar(hub + vec(0, 0, 8), fair + vec(-24, 0, 50), 2.6, rgb(120, 84, 200))
	k:Bar(hub + vec(0, 0, 8), fair + vec(24, 0, 50), 2.6, rgb(120, 84, 200))
	local cabins = {}
	for index = 1, 10 do
		cabins[index] = k:Model(function()
			local color = RAINBOW[index % 7 + 1]
			k:Rod(10.4, 1.4, cf(0, -9.6, 0), color)
			k:Ring(cf(0, -7.6, 0) * turn(PI / 2, 0, 0), 5, 0.6, 10, function()
				return WHITE
			end)
			k:Rod(9.4, 1, cf(0, 0.4, 0), color)
			k:Rod(6, 1, cf(0, 1.3, 0), Kit.Shade(color, -0.3))
			for side = -1, 1, 2 do
				k:Bar(vec(side * 4.6, -9, 1.8), vec(side * 4, 0.4, 1.8), 0.5, GOLD)
			end
		end)
		k:Put(cabins[index], cf(hub))
	end
	for index = 1, 16 do -- Buden am Boden
		local side = if index % 2 == 0 then 1 else -1
		local at = cf(fair + vec(side * (34 + index % 4 * 16), 0, 20 + index * 6))
		k:Box(vec(11, 9, 9), at * cf(0, 4.5, 0), RAINBOW[index % 7 + 1])
		k:Box(vec(8, 4, 9.4), at * cf(0, 5, 0), PALE, { Neon = true })
		k:Box(vec(13, 1.8, 11), at * cf(0, 10, 0), WHITE)
	end

	---------------------------------------------------------------- Sternschnuppe und Kleeblatt-Insel
	local isle = vec(0, -3000, 0)
	local stand = isle + vec(0, 1.2, 0)
	for index = 0, 13 do -- Wolkenbank
		local a = index * 2.4
		local r = if index == 0 then 0 else 20 + index * 3.4
		k:Cloud(isle + vec(math.cos(a) * r, -13 - index * 0.8, math.sin(a) * r), 25, rgb(222, 206, 246), rgb(168, 128, 226))
	end
	local function leafs(at: CFrame, size: number, glow: boolean?)
		for leaf = 0, 3 do
			local arm = at * turn(0, leaf * PI / 2 + PI / 4, 0)
			for side = -1, 1, 2 do
				k:Ball(vec(10, 1.4, 12.6) * size, arm * cf(side * 3.2 * size, 0, -8.4 * size) * turn(0, side * 0.42, 0), if side > 0 then GREEN else Kit.Shade(GREEN, -0.14), { Shadow = false, Neon = glow })
			end
			k:Bar((arm * cf(0, 0.75 * size, -1.5 * size)).Position, (arm * cf(0, 0.55 * size, -11 * size)).Position, 0.7 * size, PALE, { Neon = true })
		end
	end
	leafs(cf(isle), 1)
	k:Ball(vec(5, 2.2, 5), cf(isle + vec(0, 0.1, 0)), PALE, { Neon = true })
	for index = 1, 9 do -- kleine Kleeblätter ringsum, hinten hoch
		local a = index / 9 * 2 * PI
		if math.sin(a) > -0.2 then
			leafs(cf(isle + vec(math.cos(a) * 31, -1 + index % 3 * 1.6, 8 + math.sin(a) * 26)) * turn(-0.7, a, 0), 0.4 + index % 3 * 0.1)
		end
	end
	local shoe = isle + vec(0, 20, 27) -- goldenes Hufeisen als Tor hinter dem Pet
	for index = 0, 20 do
		local a = -0.62 + index / 20 * (PI + 1.24)
		local spot = vec(math.cos(a) * 17, -math.sin(a) * 18 + 4, 0)
		k:Ball(vec(7.4, 7.4, 4.6), cf(shoe + spot), if index % 2 == 0 then GOLD else rgb(255, 212, 84), { Shine = 0.14 })
		if index % 3 == 1 then
			k:Ball(vec(2.4, 2.4, 1.6), cf(shoe + spot + vec(0, 0, -2.6)), RAINBOW[index // 3 + 1], { Neon = true })
		end
	end
	for band = 1, 7 do -- doppelter Regenbogen
		for index = 0, 15 do
			local a, b = index / 16 * PI, (index + 1) / 16 * PI
			local r = 88 - band * 3.6
			k:Bar(isle + vec(math.cos(a) * r, math.sin(a) * r - 12, 96), isle + vec(math.cos(b) * r, math.sin(b) * r - 12, 96), 3.9, RAINBOW[band], { Neon = true })
			if index % 2 == 0 then
				local far, d = 100 + band * 2.4, (index + 2) / 16 * PI
				k:Bar(isle + vec(math.cos(a) * far, math.sin(a) * far - 12, 110), isle + vec(math.cos(d) * far, math.sin(d) * far - 12, 110), 2.6, RAINBOW[band], { Neon = true, Fade = 0.45 })
			end
		end
	end
	local streaks = {}
	for index = 1, 46 do -- andere Sternschnuppen
		streaks[index] = k:Ball(vec(0.8, 0.8, rnd:NextNumber(9, 26)), AWAY, if index % 3 == 0 then RAINBOW[index % 7 + 1] else WHITE, { Neon = true, Fade = 0.2 })
	end
	local rockets = {}
	for index = 1, 84 do -- Feuerwerk, vier Blüten
		rockets[index] = k:Ball(vec(1.7, 1.7, 1.7), AWAY, RAINBOW[index % 7 + 1], { Neon = true })
	end
	local function fireworks(t: number)
		for index, dot in rockets do
			local flower = index % 4
			local age = (t * 0.55 + flower * 0.27) % 1
			local round = math.floor(t * 0.55 + flower * 0.27)
			local a, lift = index * 2.4, math.asin(math.clamp(index / 42 - 1, -1, 1))
			local center = isle + vec((flower - 1.5) * 42 + math.sin(round * 7 + flower) * 12, 56 + math.cos(round * 5 + flower * 2) * 12, 84)
			local r = 24 * (1 - (1 - age) ^ 3)
			local size = 2.3 * (1 - age) + 0.1
			k:Set(dot, cf(center + vec(math.cos(a) * math.cos(lift) * r, math.sin(lift) * r - age * age * 11, math.sin(a) * math.cos(lift) * r)), vec(size, size, size))
		end
	end
	local spark = k:Emit({ Kind = "Spark", At = AWAY, Rate = 0, Life = { 0.4, 1.1 }, Speed = { 3, 14 }, Spread = 180, Size = { { 0, 1.5 }, { 1, 0 } }, Colors = { WHITE, GOLD } })
	k:Lamp(isle + vec(0, 16, -12), PALE, 0.7, 50)

	-- Schweif bis zur Insel: von hoch oben im Bogen hinein
	local function dive(p: number): Vector3
		return isle + vec(math.sin(p * 5 + 1) * 34 * (1 - p), 190 * (1 - p) ^ 1.4 + 3, -30 - 330 * (1 - p) + 30 * p)
	end

	local threw = false
	return {
		Glow = rgb(255, 220, 120), Light = 0.2, Say = "DAS GLÜCK FINDET DICH!", Stand = cf(stand), Rays = true,
		Shots = {
			{ Weight = 2.4, Step = function(p, t) -- Steine kippen, der letzte löst die Wippe aus
				local front = Part01(p, 0.04, 0.8) * (STONES + 5)
				for index, stone in stones do
					local fall = Part01(front, index, index + 4.5) ^ 1.6
					k:Put(stone.Model, stone.At * cf(0, 0, -0.75) * turn(-fall * 1.17, 0, 0) * cf(0, 0, 0.75))
				end
				local hit = Kit.Back(Part01(p, 0.8, 0.88))
				k:Put(plank, cf(lever + vec(0, 5, 0)) * turn(Mix(0.3, -0.3, hit), 0, 0))
				local away = Part01(p, 0.83, 1)
				local seat = lever + vec(0, Mix(1.6, 9, hit), 12)
				if away > 0 then
					k:Egg(cf(seat + vec(0, math.sin(away * PI * 0.6) * 46, away * 74)) * turn(away * 5, away * 9, 0))
					if not threw then
						threw = true
						k:Bang(0.5, GOLD, seat)
					end
				else
					k:Egg(cf(seat) * turn(0, math.sin(t * 5) * 0.2, math.sin(t * 7) * 0.05))
				end
				local at = path(math.clamp((front - 4) / STONES, 0, 1))
				local close = Smooth(Part01(p, 0.62, 0.8))
				k.Shake = 0.05 + (if away > 0 then (1 - away) * 0.6 else 0)
				local eye = (at + vec(math.sin(p * 5) * 13 + 9, 13 + math.sin(p * 4) * 4, -19)):Lerp(lever + vec(25, 12, -8), close)
				k:Cam(eye, (at + vec(0, 4, 17)):Lerp(lever + vec(0, 9 + away * 26, 10 + away * 30), close), 66 + away * 10, math.sin(p * 6) * 0.1)
			end },
			{ Weight = 2.4, Start = function()
				k:Fog(rgb(180, 186, 200), 90, 330)
				k:Sky(rgb(196, 198, 206), rgb(112, 114, 128), rgb(214, 214, 220))
			end, Step = function(p) -- wo das Ei fliegt, kommt die Farbe zurück
				local at = flight(p)
				local reach = at.Z + 34 * Smooth(Part01(p, 0.06, 0.25)) - 8
				while painted < #paint and paint[painted + 1].Z < reach do
					painted += 1
					paint[painted].Part.Color = paint[painted].Color
				end
				local blue = Smooth(Part01(p, 0.25, 0.8))
				k:Sky(rgb(196, 198, 206):Lerp(rgb(150, 224, 255), blue), rgb(112, 114, 128):Lerp(rgb(40, 112, 240), blue), rgb(214, 214, 220):Lerp(rgb(255, 236, 190), blue))
				k:Egg(cf(at) * turn(math.sin(p * 20) * 0.3, p * 24, math.sin(p * 13) * 0.4))
				trail(flight, p, 0.42, 1)
				k.Shake = 0.05
				local back = flight(math.max(0, p - 0.02))
				k:Cam(vec(back.X * 0.5 + math.sin(p * 5) * 9, at.Y + 9 + math.sin(p * 3) * 4, at.Z - 25), at + vec(0, -1, 16), 72, math.sin(p * 9) * 0.13)
			end },
			{ Weight = 2.3, Guess = true, Start = function()
				hideTrail()
				dusk()
				k:Fog(rgb(130, 70, 170), 120, 420)
			end, Step = function(p, t) -- in den Gondeln sitzen die Umrisse
				local spin = Mix(-2.3, 0.9, p)
				k:Put(wheel, cf(hub) * turn(0, 0, spin))
				for index, bulb in bulbs do
					bulb.Color = RAINBOW[(index + math.floor(t * 9)) % 7 + 1]
				end
				for index, cabin in cabins do
					local a = spin + index * PI / 5
					local spot = hub + vec(math.cos(a) * 33, math.sin(a) * 33, 0)
					local swing = math.sin(t * 2.2 + index) * 0.1
					k:Put(cabin, cf(spot) * turn(0, 0, swing))
					if index <= 4 then
						k:Ghost(index - 1, cf(spot) * turn(0, 0, swing) * cf(0, -8.8, 0) * turn(0, math.sin(t + index) * 0.4, 0), if index % 3 == 1 then 1.7 else 1.9)
					end
				end
				k.Shake = 0.02
				local a = spin + PI / 2 -- zwischen zwei Gondeln mitfahren
				local ride = hub + vec(math.cos(a) * 31, math.sin(a) * 31 - 4, 0)
				k:Cam(ride + vec(math.sin(p * 5) * 7, 4, Mix(-24, -33, p)), ride + vec(0, 1.5, 0), 66, math.sin(p * 4) * 0.12)
			end },
			{ Weight = 1.9, Say = true, Start = function()
				k:Sky(rgb(92, 60, 190), rgb(16, 14, 70), rgb(236, 110, 200))
				k:Fog(rgb(110, 70, 190), 160, 620)
				spark.Rate = 90
			end, Step = function(p, t) -- als Sternschnuppe auf die Insel zu
				local own = p ^ 1.3 * 0.97
				local at = dive(own)
				k:Egg(cf(at) * turn(math.sin(t * 6) * 0.4, t * 9, 0))
				k:Put(spark.Parent, cf(at + vec(0, 2, 0)))
				trail(dive, own, 0.3, 0.8)
				local ahead = (dive(own + 0.03) - at).Unit
				for index, streak in streaks do
					local fly = (index * 0.317 + t * 0.9) % 1
					local side = vec(math.cos(index * 2.4), math.sin(index * 2.4), 0) * (16 + index % 7 * 7)
					local spot = at + side + ahead * Mix(120, -60, fly)
					k:Put(streak, CFrame.lookAt(spot, spot + ahead))
				end
				fireworks(t)
				k.Shake = 0.06 + p * 0.3
				k:Cam(at - ahead * 21 + vec(math.sin(p * 5) * 7, 7, 0), at + ahead * 14, 74 + p * 14, math.sin(p * 5) * 0.3)
			end },
			{ Weight = 1.8, Start = function()
				hideTrail()
				for _, streak in streaks do
					k:Put(streak, AWAY)
				end
				k:Sky(rgb(255, 176, 206), rgb(78, 88, 226), rgb(255, 236, 170))
				k:Fog(rgb(236, 160, 220), 130, 520)
				k:Put(spark.Parent, cf(stand + vec(0, 2, 0)))
				spark.Rate = 14
				spark:Emit(60)
				k:Bang(1, PALE, stand + vec(0, 3, 0), true)
			end, Step = function(p, t) -- das Pet springt aus dem Klee
				fireworks(t)
				local rise = Kit.Back(Part01(p, 0, 0.6))
				k:Pet(cf(stand + vec(0, -7 * (1 - rise) + math.sin(Part01(p, 0.1, 0.8) * PI) * 5, 0)) * turn(0, (1 - Smooth(p)) * 7, 0))
				k.Shake = 0.55 * (1 - p) ^ 2
				k:Cam(stand + vec(-26 * (1 - Smooth(p)), 15 - Smooth(p) * 11, -32 + p * 13), stand + vec(0, 4, 0), 64, (1 - Smooth(p)) * -0.13)
			end },
		},
		View = function(t)
			return math.sin(t * 0.33) * 0.3, 0.02
		end,
		Idle = function(t)
			fireworks(t)
		end,
	}
end
