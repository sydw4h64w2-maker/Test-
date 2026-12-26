--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise

local Pets: { [string]: K.Build } = {}

-- Kristalligel: Stacheln sind Edelsteinsplitter
function Pets.GemHedgehog(v, c)
	K.Ball(v, 0, 1.5, 0.4, 2.6, 2.4, 3.0, c.S)
	K.Ball(v, 0, 1.2, -0.3, 2.1, 1.7, 2.2, c.P)
	for ring = 0, 5 do
		for index = -3, 3 do
			local lean = 18 + ring * 21
			local side = index * (26 - ring)
			if math.abs(side) < 84 then
				local tone = if (ring + index) % 3 == 0 then c.A else shade(c.A, 0.25 * ((ring + index) % 3))
				v:Spike(at(0, 1.5, 0.35) * rot(0, 0, -side) * rot(lean - 38, 0, 0) * at(0, 0.85, 0), 1.25 + noise(ring, index) * 0.4, 0.44, tone, shade(tone, 0.6), (ring + index) % 2 == 0)
			end
		end
	end
	v:Mirror(function()
		v:Put(0.42, 0.4, 0.62, 0.7, 0.2, -0.75, c.P)
		v:Put(0.46, 0.4, 0.7, 0.75, 0.2, 1.1, c.P)
	end)
	v:Group("Head", at(0, 1.4, -1.0))
	K.Ball(v, 0, 1.5, -1.3, 1.8, 1.5, 1.3, c.P)
	v:Put(0.75, 0.6, 0.5, 0, 1.25, -2.05, c.P)
	v:Put(0.5, 0.4, 0.4, 0, 1.28, -2.4, shade(c.P, 0.3))
	v:Put(0.34, 0.3, 0.26, 0, 1.42, -2.66, K.Ink)
	K.Eyes(v, at(0, 1.72, -1.94), 0.46, 0.42, c.A, "round")
	v:Two(0.3, 0.18, 0.1, 0.72, 1.35, -1.88, rgb(255, 150, 190))
	v:Two(0.5, 0.5, 0.2, 0.72, 2.2, -1.3, c.P, false, 0, 0, 45)
	v:Two(0.26, 0.26, 0.24, 0.72, 2.2, -1.34, rgb(255, 170, 200), false, 0, 0, 45)
	v:Group()
end

-- Prisma-Kolibri: steht in der Luft über einer Kristallblüte
function Pets.PrismHummingbird(v, c)
	-- Blüte unten
	K.Horn(v, { vec(0, 0, -2.4), vec(0.3, 0.8, -2.6), vec(0, 1.5, -2.5) }, 4, 0.22, 0.2, rgb(80, 180, 120), rgb(100, 210, 140), rgb(80, 180, 120))
	for petal = 0, 6 do
		v:Spike(at(0, 1.5, -2.5) * rot(0, petal * 51, 0) * rot(50, 0, 0), 1.1, 0.42, c.S, shade(c.S, 0.5), true)
	end
	v:Put(0.4, 0.4, 0.4, 0, 1.7, -2.5, c.A, true, 45, 45)
	K.Crystals(v, { at(0.4, 0, -2.2) * rot(0, 0, -20), at(-0.45, 0, -2.6) * rot(0, 0, 24) }, 0.7, c.P)
	-- Vogel
	local spine = { vec(0, 4.8, -0.9), vec(0, 4.0, 0.2), vec(0, 2.7, 0.8) }
	K.Tube(v, spine, 6, function(t)
		return 1.25 - math.abs(t - 0.3) * 0.7
	end, function()
		return c.P
	end)
	local rainbow = { c.P, c.S, c.A, rgb(120, 170, 255) }
	for row = 0, 7 do -- schillernde Brustschuppen
		for column = 0, 3 - row % 2 do
			local spot = Sculpt.Bezier(spine, row / 8)
			v:Feather(CFrame.new(spot + vec((column - (3 - row % 2) / 2) * 0.32, 0.1, -0.55)) * rot(160, 0, 0), 0.6, 0.34, rainbow[(row + column) % 4 + 1], K.White, row % 3 == 0)
		end
	end
	v:Group("Head", at(0, 4.9, -0.9))
	K.Ball(v, 0, 5.4, -1.1, 1.35, 1.3, 1.35, c.P)
	K.Horn(v, { vec(0, 5.35, -1.7), vec(0, 4.6, -2.6), vec(0, 2.7, -2.8) }, 8, 0.28, 0.12, K.Ink, K.Ink, c.A, true) -- Schnabel bis in die Blüte
	K.SideEyes(v, 0.66, 5.5, -1.3, 0.42, c.A)
	v:Put(1.0, 0.5, 0.2, 0, 4.95, -1.75, c.S, true, 24)
	for index = -1, 1 do
		v:Feather(at(0, 5.9, -0.9) * rot(40, 0, index * 20), 1.3 - math.abs(index) * 0.3, 0.3, c.S, c.A, true)
	end
	v:Group("WingR", at(0.6, 4.6, 0.1)) -- schwirrende, durchscheinende Flügel: zwei Schlagphasen
	for phase = 0, 1 do
		for index = 0, 7 do
			local t = index / 7
			v:Feather(at(0.6 + t * 0.5, 4.7 + t * 0.2, 0.2 + phase * 0.3) * rot(-10 + phase * 26, 0, -(38 + t * 70 + phase * 14)) , 3.0 - t * 1.3 - phase * 0.4, 0.42, if phase == 0 then rainbow[index % 4 + 1] else shade(rainbow[index % 4 + 1], 0.5), K.White, true)
		end
	end
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 2.8, 0.8))
	for index = -2, 2 do
		v:Feather(at(index * 0.14, 2.9, 0.8) * rot(0, 0, index * 13) * rot(158, 0, 0), 2.4 + math.abs(index) * 0.35, 0.44, rainbow[math.abs(index) + 1], c.A, true)
	end
	v:Group()
end

-- Amethyst-Widder: Spiralhörner, Wolle aus Kristalldrusen, scharrt mit dem Huf
function Pets.AmethystRam(v, c)
	K.Ball(v, 0, 2.7, 0.4, 2.5, 2.5, 3.4, c.P)
	for index = 0, 39 do -- Druse: dichtes Feld kurzer Kristalle
		local a = index * 2.39996
		local h = 1 - (index + 0.5) / 40 * 1.35
		local r = math.sqrt(math.max(0, 1 - h * h))
		local unit = vec(math.cos(a) * r, h, math.sin(a) * r)
		local spot = vec(0, 2.7, 0.4) + unit * vec(1.12, 1.12, 1.55)
		local tone = if index % 3 == 0 then c.A elseif index % 3 == 1 then c.S else c.P
		local size = 0.55 + noise(index, 1) * 0.4
		v:Box(vec(0.44, size, 0.44), K.Along(spot, unit) * rot(0, 45, 0), shade(tone, -0.05))
		v:Spike(K.Along(spot + unit * size * 0.45, unit), size * 0.8, 0.42, tone, shade(tone, 0.55), index % 3 == 0)
	end
	K.Leg(v, "LegFL", vec(-0.7, 2.2, -0.7), vec(-0.7, 0, -0.8), -0.08, 0.85, 0.42, c.Dark, c.Dark, "hoof", c.A)
	K.Leg(v, "LegBL", vec(-0.7, 2.2, 1.5), vec(-0.7, 0, 1.6), 0.2, 0.9, 0.42, c.Dark, c.Dark, "hoof", c.A)
	K.Leg(v, "LegBR", vec(0.7, 2.2, 1.5), vec(0.7, 0, 1.6), 0.2, 0.9, 0.42, c.Dark, c.Dark, "hoof", c.A)
	v:Group("LegFR", at(0.7, 2.2, -0.7)) -- erhobener Huf
	K.Tube(v, { vec(0.7, 2.2, -0.7), vec(0.75, 1.7, -1.7) }, 3, function(t)
		return 0.85 - t * 0.3
	end, function()
		return c.Dark
	end)
	K.Tube(v, { vec(0.75, 1.7, -1.7), vec(0.75, 0.8, -1.3) }, 3, function()
		return 0.42
	end, function()
		return c.Dark
	end)
	v:Put(0.55, 0.4, 0.6, 0.75, 0.6, -1.25, c.A, false, 30)
	v:Group("Head", at(0, 3.2, -1.3))
	K.Tube(v, { vec(0, 3.0, -1.1), vec(0, 3.6, -1.8) }, 2, function()
		return 1.3
	end, function()
		return c.Dark
	end)
	K.Ball(v, 0, 3.8, -2.3, 1.3, 1.4, 1.3, c.Dark)
	for index = 0, 2 do
		v:Put(1.0 - index * 0.13, 0.75 - index * 0.08, 0.42, 0, 3.4 - index * 0.17, -2.85 - index * 0.32, shade(c.Dark, 0.08 + index * 0.07), false, 14)
	end
	v:Two(0.14, 0.16, 0.1, 0.18, 3.05, -3.72, c.A, true)
	K.Eyes(v, at(0, 3.95, -2.96), 0.46, 0.34, c.A, "angry", c.P)
	v:Put(1.1, 0.6, 0.6, 0, 4.45, -2.2, c.P)
	v:Mirror(function() -- anderthalb Windungen
		for index = 0, 22 do
			local t = index / 22
			local a = t * math.pi * 3.1 + 0.6
			local r = 1.35 - t * 0.85
			local w = 0.78 - t * 0.5
			local spot = vec(0.75 + t * 1.15, 3.95 + math.sin(a) * r * 0.95, -1.9 + math.cos(a) * r * 0.95 - 0.35)
			v:Box(vec(w, w * 1.05, w), CFrame.new(spot) * CFrame.Angles(-a, 0, 0), if t > 0.86 then c.A elseif index % 2 == 0 then c.S else shade(c.S, -0.25), t > 0.86)
		end
		v:Feather(at(0.6, 3.7, -2.1) * rot(0, 20, -112), 0.9, 0.4, c.Dark, c.P)
	end)
	v:Group("Tail", at(0, 3.0, 2.0))
	v:Spike(at(0, 3.0, 2.0) * rot(70, 0, 0), 1.0, 0.5, c.P, c.A, true)
	v:Group()
end

-- Aurora-Manta: gleitet, Schwingen aus Nordlicht-Bändern, langer Peitschenschwanz
function Pets.AuroraManta(v, c)
	K.Ball(v, 0, 3.6, 0, 1.7, 0.95, 3.4, c.P)
	v:Put(1.1, 0.3, 2.6, 0, 3.15, 0, c.Light)
	for index = 0, 6 do
		v:Put(0.36 - index * 0.03, 0.14, 0.36, 0, 4.1 - math.abs(index - 2.5) * 0.05, -1.2 + index * 0.42, c.A, true, 0, 45)
	end
	local lights = { c.P, c.S, c.A, rgb(150, 110, 255), rgb(255, 120, 220) }
	v:Group("WingR", at(0.6, 3.6, 0))
	for column = 0, 13 do -- Schwinge in Längsbändern
		local t = column / 13
		local x = 0.75 + t * 3.9
		local y = 3.6 + math.sin(t * 2.6) * 1.05 - t * 0.2
		local front, back = -1.7 + t * 1.5, 1.6 - t * 0.6 + math.sin(t * 9) * 0.12
		for part = 0, 3 do
			local a, b = front + (back - front) * part / 4, front + (back - front) * (part + 1) / 4
			local tone = lights[(part + math.floor(t * 2.4)) % 5 + 1]
			v:Put(0.34, 0.24 - t * 0.1, b - a + 0.02, x, y, (a + b) / 2, if part == 0 then shade(c.P, -0.15) else c.P:Lerp(tone, 0.25 + t * 0.65), false, 0, 0, math.deg(math.atan(math.cos(t * 2.6) * 0.62)))
		end
		v:Put(0.3, 0.16, 0.22, x, y + 0.04, back + 0.08, c.A, true)
		if column % 3 == 1 then
			v:Put(0.3, 0.3, 0.3, x, y + 0.13, (front + back) / 2, lights[column % 5 + 1], true, 0, 45)
		end
	end
	for index = 0, 4 do -- Lichtvorhang, der von der Hinterkante weht
		local x = 1.3 + index * 0.75
		local y = 3.6 + math.sin((x - 0.75) / 3.9 * 2.6) * 1.05
		K.Horn(v, { vec(x, y, 1.4 - index * 0.1), vec(x + 0.2, y - 1.2, 2.2), vec(x - 0.2, y - 0.6, 3.2), vec(x + 0.1, y - 1.8, 3.8) }, 7, 0.42, 0.16, lights[index % 5 + 1], shade(lights[index % 5 + 1], 0.25), K.White, true)
	end
	v:MirrorGroup("WingL")
	v:Group("Head", at(0, 3.6, -1.4))
	v:Put(1.5, 0.75, 0.6, 0, 3.6, -1.7, c.P)
	v:Put(1.1, 0.4, 0.2, 0, 3.45, -2.0, K.Ink)
	v:Mirror(function()
		K.Horn(v, { vec(0.75, 3.6, -1.6), vec(1.1, 3.5, -2.6), vec(0.5, 3.4, -3.0) }, 5, 0.42, 0.2, c.P, shade(c.P, 0.15), c.A, true)
	end)
	K.SideEyes(v, 0.82, 3.85, -1.65, 0.38, c.A)
	v:Group("Tail", at(0, 3.6, 1.6))
	K.Horn(v, { vec(0, 3.6, 1.5), vec(0, 3.9, 3.2), vec(0.5, 2.6, 4.4), vec(0, 3.0, 5.8) }, 14, 0.42, 0.12, c.P, shade(c.P, 0.2), c.A, true)
	v:Spike(at(0, 3.85, 2.2) * rot(40, 0, 0), 0.9, 0.36, c.P, c.A, true)
	v:Group()
	v:Group("Aurora", at(0, 1, 0), 0.1) -- Lichtsäule darunter, trägt die Figur
	for index = 0, 13 do
		local tall = 0.7 + index % 4 * 0.42
		v:Box(vec(0.4, tall, 0.16), at(0, tall / 2, 0) * rot(0, index * 25.7, 0) * at(0, 0, -1.6 - index % 2 * 0.35), lights[index % 5 + 1], true)
	end
	v:Group()
end

-- Kristallritter: Plattenrüstung, Umhang, Zweihänder und Schild
function Pets.CrystalKnight(v, c)
	local steel = shade(c.P, -0.1)
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		local side = info[2]
		v:Group(info[1], at(side * 0.55, 2.6, 0))
		v:Put(0.8, 1.1, 0.85, side * 0.6, 2.05, 0, c.Dark)
		v:Put(0.9, 1.2, 0.95, side * 0.65, 1.0, 0, steel)
		v:Put(0.6, 0.6, 0.4, side * 0.65, 1.6, -0.45, c.S, false, 0, 0, 45)
		v:Put(0.24, 0.24, 0.45, side * 0.65, 1.6, -0.5, c.A, true, 0, 0, 45)
		v:Put(0.95, 0.5, 1.5, side * 0.65, 0.25, -0.25, shade(steel, 0.15))
		v:Spike(at(side * 0.65, 0.25, -0.95) * rot(-95, 0, 0), 0.5, 0.5, shade(steel, 0.15), c.S)
	end
	v:Group()
	v:Put(1.9, 0.5, 1.3, 0, 2.8, 0, c.Dark)
	for index = -2, 2 do -- Tassetten
		v:Put(0.44, 1.0, 0.24, index * 0.42, 2.35, -0.68, if index % 2 == 0 then steel else c.S, false, 10)
	end
	K.Tube(v, { vec(0, 3.0, 0), vec(0, 3.8, 0), vec(0, 5.0, 0) }, 4, function(t)
		return 1.35 + t * 0.95
	end, function()
		return steel
	end)
	v:Two(0.95, 0.9, 0.4, 0.5, 4.5, -0.98, shade(steel, 0.12), false, 0, 0, 5)
	v:Put(0.62, 0.62, 0.3, 0, 4.4, -1.22, c.A, true, 0, 0, 45)
	v:Put(0.9, 0.9, 0.2, 0, 4.4, -1.18, c.S, false, 0, 0, 45)
	for index = 0, 2 do
		v:Put(1.1 - index * 0.12, 0.24, 0.3, 0, 3.75 - index * 0.28, -0.78 + index * 0.06, if index % 2 == 0 then c.S else steel)
	end
	for column = -3, 3 do -- Umhang
		for row = 0, 5 do
			v:Put(0.44, 0.85, 0.16, column * (0.34 + row * 0.05), 5.0 - row * 0.78, 1.05 + row * 0.16 + (column % 2) * 0.08, if row == 5 then c.S else shade(c.A, -0.35 + (column % 2) * 0.12), false, 11)
		end
	end
	v:Group("Head", at(0, 5.3, 0))
	v:Put(1.4, 1.5, 1.4, 0, 6.1, -0.05, steel)
	v:Put(1.15, 1.65, 1.15, 0, 6.15, -0.05, shade(steel, 0.12))
	for index = 0, 3 do -- spitz zulaufendes Visier
		v:Put(1.2 - index * 0.28, 1.0 - index * 0.1, 0.22, 0, 5.85, -0.8 - index * 0.14, shade(steel, 0.06 * index))
	end
	v.Keep = true
	v:Two(0.55, 0.16, 0.3, 0.32, 6.3, -0.95, c.A, true, 0, -24, 14)
	v.Keep = false
	for index = 0, 6 do -- Helmbusch aus Kristallsplittern
		v:Spike(at(0, 6.8 - math.max(0, index - 2) * 0.18, -0.4 + index * 0.26) * rot(index * 13 - 6, 0, 0), 1.6 - math.abs(index - 2) * 0.18, 0.4, c.S, c.A, true)
	end
	v:Two(0.3, 0.9, 0.7, 0.75, 6.3, 0, c.S, false, 0, 0, -8)
	for _, side in { -1, 1 } do
		v:Group(if side > 0 then "ArmR" else "ArmL", at(side * 1.4, 4.9, 0))
		for index = 0, 2 do -- Schulterplatten mit Kristallen
			v:Put(1.4 - index * 0.2, 0.42, 1.5 - index * 0.15, side * (1.75 + index * 0.1), 5.2 - index * 0.36, 0, if index % 2 == 0 then steel else c.S, false, 0, 0, side * -16)
		end
		K.Crystals(v, { at(side * 1.9, 5.3, -0.2) * rot(0, 0, side * -28), at(side * 1.6, 5.35, 0.35) * rot(16, 0, side * -10) }, 0.95, c.A)
		local hand = if side > 0 then vec(2.3, 3.4, -1.3) else vec(-2.4, 3.6, -1.0)
		K.Tube(v, { vec(side * 1.8, 4.8, 0), vec(side * 2.4, 3.9, 0.1), hand }, 4, function()
			return 0.75
		end, function(index)
			return if index % 2 == 0 then steel else c.Dark
		end)
		if side > 0 then -- Zweihänder, Spitze im Boden
			local sword = CFrame.new(hand) * rot(0, 0, 4)
			v:Box(vec(0.8, 0.7, 0.8), sword, c.S)
			v:Box(vec(0.26, 1.6, 0.26), sword * at(0, 0.6, 0), c.Dark)
			v:Box(vec(0.55, 0.55, 0.55), sword * at(0, 1.55, 0) * rot(45, 0, 45), c.A, true)
			v:Box(vec(2.0, 0.36, 0.5), sword * at(0, -0.4, 0), c.S)
			for index = 0, 6 do
				v:Box(vec(0.95 - index * 0.05, 0.42, 0.3), sword * at(0, -0.75 - index * 0.36, 0), if index % 2 == 0 then shade(c.A, 0.45) else shade(c.A, 0.25))
				v:Box(vec(0.28, 0.42, 0.36), sword * at(0, -0.75 - index * 0.36, 0), c.A, true)
			end
		else -- Drachenschild
			local shield = CFrame.new(hand + vec(-0.1, -0.1, -0.55)) * rot(0, 14, 0)
			for row = 0, 7 do
				local w = ({ 1.5, 2.1, 2.2, 2.15, 1.95, 1.6, 1.1, 0.5 })[row + 1]
				v:Box(vec(w + 0.24, 0.42, 0.22), shield * at(0, 1.5 - row * 0.4, 0), c.S)
				v:Box(vec(w - 0.12, 0.42, 0.32), shield * at(0, 1.5 - row * 0.4, -0.02), if row % 2 == 0 then steel else shade(steel, 0.1))
			end
			for ray = 0, 3 do
				v:Spike(shield * at(0, 0.3, -0.2) * rot(0, 0, ray * 90), if ray == 2 then 1.4 else 0.9, 0.36, c.A, K.White, true)
			end
		end
	end
	v:Group()
	K.Orbit(v, "Blades", 4.4, 3.6, 5, 0.1, rot(12, 0, -10), function(frame) -- schwebende Klingen
		v:Spike(frame * rot(0, 0, 0), 1.2, 0.36, c.A, K.White, true)
		v:Box(vec(0.6, 0.14, 0.2), frame, c.S)
		v:Box(vec(0.16, 0.5, 0.16), frame * at(0, -0.28, 0), c.Dark)
	end)
end

-- Diamant-Rex: Tyrannosaurus aus geschliffenem Edelstein
function Pets.DiamondRex(v, c)
	local spine = { vec(0, 4.9, -1.2), vec(0, 4.2, 0.3), vec(0, 4.0, 1.4) }
	K.Tube(v, spine, 5, function(t)
		return 2.2 + math.sin(t * math.pi) * 0.5
	end, function()
		return c.P
	end)
	for index = 0, 31 do -- geschliffene Facetten auf Rumpf und Flanken
		local a = index * 2.39996
		local t = noise(index, 3)
		local spot = Sculpt.Bezier(spine, t)
		local up = math.cos(a)
		if up > -0.35 then
			local unit = vec(math.sin(a), up, 0)
			local tone = if index % 4 == 0 then c.A elseif index % 4 == 1 then c.S else shade(c.P, 0.2)
			v:Box(vec(0.75, 0.24, 0.75), K.Along(spot + unit * 1.22, unit) * rot(0, 45, 0), tone, index % 4 == 0)
		end
	end
	for row = 0, 5 do
		local t = row / 5
		v:Put(1.4, 0.3, 0.5, 0, 3.1 + math.abs(t - 0.4) * 0.8 + (1 - t) * 0.5, -1.2 + t * 2.4, if row % 2 == 0 then c.S else shade(c.S, -0.12))
	end
	for _, info in { { "LegFL", -1 }, { "LegFR", 1 } } :: { { any } } do
		local side = info[2]
		v:Group(info[1], at(side * 1.0, 3.9, 1.0))
		K.Tube(v, { vec(side * 1.05, 3.9, 1.0), vec(side * 1.35, 2.3, 0.2) }, 3, function(t)
			return 1.9 - t * 0.7
		end, function()
			return shade(c.P, -0.06)
		end)
		K.Tube(v, { vec(side * 1.35, 2.3, 0.2), vec(side * 1.35, 1.1, 1.3), vec(side * 1.35, 0.4, 0.7) }, 4, function(t)
			return 1.0 - t * 0.35
		end, function()
			return c.P
		end)
		v:Put(1.1, 0.4, 1.3, side * 1.35, 0.2, 0.3, c.P)
		for toe = -1, 1 do
			v:Put(0.38, 0.36, 0.85, side * 1.35 + toe * 0.4, 0.19, -0.55, c.P, false, 0, toe * -14)
			v:Spike(at(side * 1.35 + toe * 0.52, 0.2, -0.95) * rot(-100, toe * 14, 0), 0.6, 0.32, c.S, K.White)
		end
		v:Spike(at(side * 1.75, 2.6, 0.2) * rot(-30, 0, side * -50), 0.9, 0.42, c.S, c.A, true)
		v:Group(if side > 0 then "ArmR" else "ArmL", at(side * 1.0, 4.2, -1.5)) -- winzige Ärmchen
		K.Tube(v, { vec(side * 0.95, 4.2, -1.6), vec(side * 1.25, 3.6, -1.9), vec(side * 1.05, 3.5, -2.5) }, 4, function()
			return 0.42
		end, function()
			return c.P
		end)
		v:Spike(at(side * 1.15, 3.45, -2.5) * rot(-130, 0, 0), 0.45, 0.18, K.White)
		v:Spike(at(side * 0.92, 3.45, -2.5) * rot(-130, 0, 0), 0.45, 0.18, K.White)
	end
	v:Group("Head", at(0, 5.4, -1.6))
	K.Tube(v, { vec(0, 5.0, -1.3), vec(0, 6.2, -1.7), vec(0, 6.9, -2.2) }, 4, function(t)
		return 1.9 - t * 0.3
	end, function()
		return c.P
	end)
	K.Ball(v, 0, 7.2, -2.6, 2.3, 1.9, 2.0, c.P)
	K.Jaws(v, at(0, 7.2, -3.2), 2.0, 1.75, 2.6, c.P, shade(c.P, -0.1), K.Mouth, 7, 0.5, 26)
	for index = 0, 4 do -- Kristallkamm auf der Schnauze
		v:Spike(at(0, 8.0 - index * 0.04, -3.4 - index * 0.5) * rot(20, 0, 0), 0.75 - index * 0.08, 0.42, c.S, c.A, true)
	end
	v:Two(0.7, 0.4, 1.3, 0.75, 8.05, -2.9, shade(c.P, 0.2), false, 12)
	K.Eyes(v, at(0, 7.75, -3.62), 0.88, 0.42, c.A, "angry", c.Dark)
	K.SideEyes(v, 1.13, 7.65, -2.95, 0.5, c.A, c.Dark)
	v:Mirror(function()
		K.Crystals(v, { at(0.7, 8.0, -1.9) * rot(30, 0, -26), at(0.95, 7.2, -1.5) * rot(50, 0, -62) }, 1.1, c.A)
	end)
	v:Group()
	local back = { vec(0, 6.7, -0.6), vec(0, 5.7, 0.2), vec(0, 5.1, 1.6) }
	for index = 0, 6 do -- grosse Rückenkristalle
		local t = index / 6
		local spot = Sculpt.Bezier(back, t)
		local tall = 1.3 + math.sin(t * math.pi) * 1.3
		v:Box(vec(0.62, tall, 0.62), CFrame.new(spot) * rot(28 + t * 14, 0, (index % 2 - 0.5) * 22) * at(0, tall * 0.35, 0) * rot(0, 45, 0), if index % 2 == 0 then c.S else shade(c.A, 0.3))
		v:Spike(CFrame.new(spot) * rot(28 + t * 14, 0, (index % 2 - 0.5) * 22) * at(0, tall * 0.84, 0), 0.8, 0.6, c.A, K.White, true)
	end
	v:Group("Tail", at(0, 4.1, 1.8))
	local tail = { vec(0, 4.1, 1.6), vec(0, 3.9, 3.8), vec(1.2, 2.6, 5.4), vec(0.4, 3.0, 6.8) }
	K.Tube(v, tail, 11, function(t)
		return 1.9 - t * 1.5
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, 0.12)
	end)
	K.Ridge(v, { tail[1] + vec(0, 0.9, 0.2), tail[2] + vec(0, 0.7, 0), tail[3] + vec(0, 0.4, 0), tail[4] + vec(0, 0.1, 0) }, 8, function(t)
		return 1.3 - t * 0.6
	end, 0.44, c.S, c.A, true, 36)
	v:Group()
	K.Orbit(v, "Diamonds", 3.6, 4.4, 6, 0.07, rot(8, 0, 8), function(frame, index)
		local tone = if index % 2 == 0 then c.S else c.A
		for step = 0, 3 do -- geschliffener Diamant
			local w = ({ 0.2, 0.55, 0.85, 0.6 })[step + 1]
			v:Box(vec(w, 0.24, w), frame * at(0, step * 0.23 - 0.35, 0) * rot(0, 45, 0), shade(tone, step * 0.15), true)
		end
	end)
end

return Pets
