--!strict
-- Süssigkeiten: Achterbahn über den Schokosee, Umrisse in Kaugummiblasen, zuletzt explodiert eine Torte so gross wie ein Berg.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Curve = Kit.Smooth, Kit.Part01, Kit.Curve
local PINK, MINT, LEMON, CHOC, CREAM = rgb(255, 110, 180), rgb(110, 235, 205), rgb(255, 222, 90), rgb(104, 58, 38), rgb(250, 222, 206)
local SWEET = { PINK, MINT, LEMON, rgb(150, 130, 255), rgb(255, 150, 80) }

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(255, 196, 226), rgb(110, 180, 255), rgb(255, 240, 220))
	k:Fog(rgb(255, 206, 230), 120, 700)

	-- Schokosee mit Zuckerhügeln
	k:Box(vec(700, 1, 700), cf(0, -1, 0), CHOC, { Shine = 0.12, Shadow = false })
	for index = 1, 40 do
		local a, r = index * 2.4, 70 + index * 5
		local size = rnd:NextNumber(26, 60)
		k:Ball(vec(size, size * 0.8, size), cf(math.cos(a) * r, -4, math.sin(a) * r), SWEET[index % 5 + 1]:Lerp(WHITE, 0.35))
		k:Ball(vec(size * 0.72, size * 0.32, size * 0.72), cf(math.cos(a) * r, size * 0.27, math.sin(a) * r), CREAM)
	end

	-- Strecke
	local path = { vec(-20, 46, -190), vec(-14, 44, -160), vec(4, 8, -128), vec(26, 9, -96), vec(30, 34, -62), vec(4, 40, -36), vec(-28, 12, -20), vec(-38, 7, 14), vec(-14, 24, 44), vec(22, 30, 40), vec(38, 12, 66), vec(16, 8, 100), vec(0, 34, 128), vec(0, 58, 150) }
	local function rail(share: number): CFrame
		local spot = Curve(path, share)
		local ahead = Curve(path, share + 0.006) - Curve(path, share - 0.006)
		local side = Curve(path, share + 0.05) - Curve(path, share) - ahead.Unit * (Curve(path, share + 0.05) - Curve(path, share)).Magnitude
		return CFrame.lookAt(spot, spot + ahead, (vec(0, 1, 0) + vec(side.X, 0, side.Z) * 0.09).Unit) -- in den Kurven geneigt
	end
	local STEPS = 150
	for index = 0, STEPS - 1 do
		local a, b = rail(index / STEPS), rail((index + 1) / STEPS)
		for side = -1, 1, 2 do
			k:Bar((a * cf(side * 1.7, -1, 0)).Position, (b * cf(side * 1.7, -1, 0)).Position, 0.62, if index % 2 == 0 then rgb(240, 40, 70) else WHITE)
		end
		k:Box(vec(4.4, 0.3, 0.8), a * cf(0, -1.3, 0), rgb(230, 170, 110))
		if index % 9 == 0 then
			local foot = (a * cf(0, -1.4, 0)).Position
			k:Bar(vec(foot.X, -1, foot.Z), foot, 1, if index % 2 == 0 then MINT else LEMON)
		end
	end
	local cart = k:Model(function()
		k:Ball(vec(5.4, 2.6, 6.6), cf(0, 0.1, 0), rgb(240, 60, 90), { Shine = 0.08 })
		k:Ball(vec(4.2, 1.6, 5.2), cf(0, 1, 0), CREAM)
		k:Ball(vec(1.4, 1.4, 1.4), cf(0, 0.6, -3.4), LEMON, { Neon = true })
		for side = -1, 1, 2 do
			for wheel = -1, 1, 2 do
				k:Rod(1.5, 0.5, cf(side * 2.2, -0.7, wheel * 2) * turn(0, 0, PI / 2), CHOC)
			end
		end
	end)
	-- Donuts zum Durchfahren
	for index, share in { 0.16, 0.3, 0.44, 0.56, 0.68, 0.8 } do
		local at = rail(share) * cf(0, 2.4, 0)
		k:Ring(at, 8.5, 5, 16, function()
			return rgb(232, 172, 104)
		end)
		k:Ring(at * cf(0, 0, 0.9), 8.5, 4.9, 16, function()
			return SWEET[index % 5 + 1]
		end)
		for sprinkle = 1, 30 do
			k:Rod(0.34, 1.3, at * turn(0, 0, sprinkle * 0.8) * cf(0, 8.5 + math.sin(sprinkle * 5) * 1.6, 3.2) * turn(PI / 2 + sprinkle, sprinkle, 0), SWEET[sprinkle % 5 + 1]:Lerp(WHITE, 0.25))
		end
	end
	for index = 1, 26 do -- Lutscher und Zuckerstangen am Weg
		local at = rail(index / 27).Position
		local side = if index % 2 == 0 then 1 else -1
		local spot = vec(at.X + side * rnd:NextNumber(13, 22), -1, at.Z)
		if index % 3 == 0 then
			k:Prop("Candy", "A", rnd:NextNumber(1.6, 2.6), cf(spot))
		else
			local height, wide = rnd:NextNumber(16, 34), rnd:NextNumber(8, 13)
			k:Rod(1.1, height, cf(spot + vec(0, height / 2, 0)), WHITE)
			local head = cf(spot + vec(0, height, 0)) * turn(0, index, 0)
			for ring = 0, 4 do
				k:Rod(wide * (1 - ring * 0.2), 1.6 + ring * 0.3, head * turn(PI / 2, 0, 0), if ring % 2 == 0 then SWEET[index % 5 + 1] else WHITE)
			end
		end
	end

	-- Kaugummiblasen
	local bubbles = {}
	for index = 1, 26 do
		local size = if index <= 3 then 15 else rnd:NextNumber(2, 8)
		bubbles[index] = { Size = size, Ball = k:Ball(vec(size, size, size), cf(0, -200, 0), SWEET[index % 5 + 1]:Lerp(WHITE, 0.3), { Fade = 0.72, Shine = 0.15, Shadow = false }), Shine = k:Ball(vec(size * 0.2, size * 0.12, size * 0.1), cf(0, -200, 0), WHITE, { Neon = true }) }
	end
	local sky = vec(0, 100, 40)
	for index = 1, 26 do
		local a = index * 2.4
		k:Cloud(sky + vec(math.cos(a) * (20 + index * 4), -30, math.sin(a) * (20 + index * 4)), 26, rgb(255, 226, 240), rgb(255, 150, 200))
	end

	-- Riesentorte: ihre Oberfläche ist die Landschaft am Ende
	local cake = vec(0, 0, 900)
	local TOP = 62
	k:Box(vec(900, 1, 900), cf(cake + vec(0, -1, 0)), rgb(255, 170, 205), { Shadow = false })
	for tier = 0, 2 do
		local wide, y = 170 - tier * 34, tier * 21
		k:Rod(wide, 21, cf(cake + vec(0, y + 10.5, 0)), ({ rgb(240, 110, 165), rgb(150, 90, 66), rgb(240, 130, 180) })[tier + 1])
		k:Rod(wide + 2, 4, cf(cake + vec(0, y + 19.4, 0)), rgb(250, 214, 230))
		for drop = 0, 27 do -- Glasur läuft herab
			local a = drop * PI / 14
			local long = 5 + math.sin(drop * 2.7 + tier) * 3.4
			k:Ball(vec(wide * 0.12, long * 2.4, 4), cf(cake + vec(0, y + 18, 0)) * turn(0, a, 0) * cf(0, 0, -wide / 2), rgb(250, 214, 230))
		end
		for dot = 0, 35 do
			k:Ball(vec(2.6, 2.6, 2.6), cf(cake + vec(0, y + 1.6, 0)) * turn(0, dot * PI / 18, 0) * cf(0, 0, -wide / 2 - 1), SWEET[dot % 5 + 1])
		end
	end
	k:Rod(104, 1, cf(cake + vec(0, TOP + 1, 0)), rgb(236, 132, 178))
	local stand = cake + vec(0, TOP + 1.5, 0)
	local candles = {}
	for index = 0, 13 do
		local a = (index - 6.5) * 0.4 -- vorn bleibt eine Lücke für die Kamera
		local spot = stand + vec(math.sin(a) * 34, 0, math.cos(a) * 34)
		for stripe = 0, 6 do
			k:Rod(3, 2.05, cf(spot + vec(0, 1 + stripe * 2, 0)), if stripe % 2 == 0 then WHITE else SWEET[index % 5 + 1])
		end
		candles[index] = k:Ball(vec(2.2, 5, 2.2), cf(spot + vec(0, 16.6, 0)), rgb(255, 190, 60), { Neon = true, Fade = 1 })
	end
	for index = 0, 27 do -- Sahnetupfer und Kirschen am Rand
		local spot = stand + vec(math.sin(index * PI / 14) * 45, 0, math.cos(index * PI / 14) * 45)
		for layer = 0, 2 do
			k:Ball(vec(9 - layer * 2.6, 4.4, 9 - layer * 2.6), cf(spot + vec(0, 1 + layer * 2.4, 0)), CREAM)
		end
		if index % 2 == 0 then
			k:Ball(vec(5, 5, 5), cf(spot + vec(0, 8.6, 0)), rgb(230, 20, 50), { Shine = 0.2 })
		end
	end
	for index = 1, 130 do -- Streusel
		local a, r = index * 2.4, 4 + math.sqrt(index / 130) * 26
		k:Rod(0.6, 2.2, cf(stand + vec(math.cos(a) * r, 0.1, math.sin(a) * r)) * turn(PI / 2, 0, index), SWEET[index % 5 + 1])
	end
	for band = 0, 6 do -- Regenbogen
		k:Ring(cf(stand + vec(0, -10, 150)), 104 - band * 5, 5.4, 40, function()
			return Color3.fromHSV(band * 0.125, 0.55, 1)
		end, { Neon = true, Fade = 0.25, Shadow = false })
	end
	local jets = {}
	for side = -1, 1, 2 do
		jets[side] = k:Emit({ Kind = "Spark", At = cf(stand + vec(side * 22, 2, 14)) * turn(PI / 2, 0, 0), Rate = 90, Life = { 1.2, 2 }, Speed = { 26, 40 }, Spread = 10, Pull = vec(0, -30, 0), Size = { { 0, 1.8 }, { 1, 0.4 } }, Colors = { rgb(255, 240, 160), PINK }, On = false })
	end
	local rain = {}
	for index = 1, 60 do
		rain[index] = k:Rod(0.5, 1.7, cf(0, -200, 0), SWEET[index % 5 + 1])
	end

	return {
		Glow = PINK, Light = 0.05, Say = "DIE TORTE BEBT ...", Stand = cf(stand),
		Shots = {
			{ Weight = 3.4, Step = function(p, t) -- Achterbahn, die Kamera sitzt im Wagen dahinter
				local share = 0.03 + p ^ 1.35 * 0.9
				local at = rail(share + 0.034)
				k:Put(cart, at * turn(0, 0, 0))
				k:Egg(at * cf(0, 0.8, 0) * turn(math.sin(t * 13) * 0.05, 0, math.sin(t * 11) * 0.06))
				local seat = rail(share) * cf(0, 4.6, 2)
				k.Shake = 0.05
				k:Cam(seat.Position, (at * cf(0, 2.2, -4)).Position, 74 + p * 14, math.asin(math.clamp(-rail(share + 0.02).RightVector.Y, -0.6, 0.6)))
			end },
			{ Weight = 1.7, Guess = true, Step = function(p, t) -- Umrisse schweben in Kaugummiblasen vorbei
				k:Put(cart, cf(0, -200, 0))
				for index, bubble in bubbles do
					local own = (p * 0.7 + index * 0.31) % 1
					local at = if index <= 3 then sky + vec((index - 2) * 17, -2 + math.sin(t * 1.6 + index * 2) * 3, 24) else sky + vec(math.sin(index * 5) * 34, -26 + own * 60, 20 + index % 7 * 6)
					local wob = 1 + math.sin(t * 5 + index) * 0.04
					k:Set(bubble.Ball, cf(at), vec(bubble.Size * wob, bubble.Size / wob, bubble.Size))
					k:Put(bubble.Shine, cf(at + vec(-0.27, 0.3, -0.33) * bubble.Size))
					if index <= 3 then
						k:Ghost(if index == 2 and p > 0.45 then 0 else index + (if p > 0.5 then 2 else 0), cf(at - vec(0, 3.8, 0)) * turn(math.sin(t * 2 + index) * 0.3, 0, math.sin(t * 1.3 + index) * 0.4), 1.5)
					end
				end
				k:Cam(sky + vec(math.sin(p * 3) * 5, 1, -16 + p * 4), sky + vec(0, 2, 24), 60)
			end },
			{ Weight = 1.8, From = 4, Say = true, Step = function(p, t) -- Spirale um die Torte, Kerze für Kerze
				for index, flame in candles do
					local lit = p * 1.25 > index / 14
					flame.Transparency = if lit then 0 else 1
					flame.Size = vec(2.2, 5 + math.sin(t * 15 + index) * 0.9, 2.2)
				end
				local a = p * 4.2 + 1.6
				local r = 175 - p * 105
				k.Shake = 0.1 + p * p * 0.6
				k:Cam(cake + vec(math.sin(a) * r, 26 + p * 68, -math.cos(a) * r), cake + vec(0, 30 + p * 30, 0), 60)
			end },
			{ Weight = 1.4, Start = function()
				for _, flame in candles do
					flame.Transparency = 0
				end
				k:Bang(1.2, PINK, stand + vec(0, 3, 0), true)
				jets[-1].Enabled, jets[1].Enabled = true, true
			end, Step = function(p, t) -- das Pet springt aus der Sahne
				k:Pet(cf(stand) * cf(0, math.sin(math.min(1, p * 1.25) * PI) * 13 - (1 - Part01(p, 0, 0.12)) * 4, 0) * turn(math.min(1, p * 1.25) * PI * -2, 0, 0))
				k.Shake = 0.4 * (1 - p) ^ 2
				k:Cam(stand + vec(7 * (1 - p), 2 + p * 2, -24 + p * 8), stand + vec(0, 9 - Smooth(p) * 6, 0), 66)
			end },
		},
		View = function(t)
			return math.sin(t * 0.5) * 0.3, 0.06
		end,
		Pose = function(t) -- hüpft vor Freude
			return cf(0, math.abs(math.sin(t * 3.4)) * 0.7, 0) * turn(0, math.sin(t * 1.7) * 0.35, math.sin(t * 3.4) * 0.05)
		end,
		Idle = function(t)
			for index, flame in candles do
				flame.Size = vec(2.2, 5 + math.sin(t * 15 + index) * 0.9, 2.2)
			end
			for index, item in rain do
				local own = (t * 0.28 + index * 0.618) % 1
				k:Put(item, cf(stand + vec(math.sin(index * 7) * 26, 26 - own * 28, 4 + index % 12 * 2.4)) * turn(t * 3 + index, 0, t * 2))
			end
		end,
	}
end
