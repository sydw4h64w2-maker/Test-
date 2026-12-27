--!strict
-- Eier aus vielen kleinen Würfeln: gesprenkelte Schale, grosser Aufsatz je Welt, schwebende Ringe.
-- Goldene Eier bekommen zusätzlich Krone, zweiten Ring und einen grösseren Aufsatz.
local Config = require(script.Parent.Parent.Config)
local Creature = require(script.Parent.Creature)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
type Egg = typeof(Config.Eggs.MeadowEgg)
type Skin = (angle: number, height: number, layer: number, dice: number) -> (Color3?, boolean?)

local EggBuilder = {}

local vec, rgb = Vector3.new, Color3.fromRGB
local shade, rot, noise = Sculpt.Shade, Sculpt.Rot, Sculpt.Noise

local G = 0.16 -- Kantenlänge eines Würfels
local LAYERS = 22
local GOLD, PALE, DEEP_GOLD = rgb(255, 196, 40), rgb(255, 240, 150), rgb(205, 125, 20)

-- Radius der Schale in Würfeln auf Höhe 0-1
local function radius(height: number): number
	local offset = (height - 0.42) / (if height < 0.42 then 0.43 else 0.6)
	return 7.9 * math.sqrt(math.max(0, 1 - offset * offset))
end

-- Ein Würfel im Raster; w = Kantenlänge in Würfeln
local function cube(v: S, x: number, y: number, z: number, color: Color3, neon: boolean?, w: number?)
	v:Box(Vector3.one * G * (w or 1), CFrame.new(math.round(x) * G, math.round(y) * G, math.round(z) * G), color, neon)
end

-- Getreppter Ast, Horn oder Tentakel entlang einer Kurve (Angaben in Würfeln), wird zur Spitze dünner
local function limb(v: S, points: { Vector3 }, thick: number, thin: number, color: (t: number) -> (Color3, boolean?))
	local length = 0
	for index = 2, #points do
		length += (points[index] - points[index - 1]).Magnitude
	end
	local last = Vector3.one * 999
	local count = math.ceil(length * 1.5)
	for index = 0, count do
		local t = index / count
		local point = Sculpt.Bezier(points, t)
		local width = math.max(1, math.round(thick + (thin - thick) * t))
		local spot = vec(math.round(point.X), math.round(point.Y), math.round(point.Z))
		if (spot - last).Magnitude >= math.max(1, width * 0.45) then
			last = spot
			local tone, neon = color(t)
			cube(v, spot.X, spot.Y, spot.Z, tone, neon, width - index % 3 * 0.05)
		end
	end
end

-- Schale: je Schicht wenige grosse Quader, darauf einzelne Würfel in anderen Farben
local function shell(v: S, base: Color3, skin: Skin)
	for layer = 0, LAYERS - 1 do
		local height = (layer + 0.5) / LAYERS
		local r = radius(height)
		local n = math.floor(r)
		local color = base:Lerp(rgb(16, 12, 26), math.max(0, 0.32 - height) * 0.8)
		local seen = -1
		for row = n, 0, -1 do
			local half = math.round(math.sqrt(math.max(0, r * r - row * row)))
			if half > seen then
				seen = half
				v:Box(vec((half * 2 + 1) * G, G + row * 0.002, (row * 2 + 1) * G), CFrame.new(0, (layer + 0.5) * G, 0), color)
			end
			local rows: { number } = if row == 0 then { 0 } else { row, -row }
			for _, z in rows do
				-- Randwürfel dieser Reihe
				local inner = math.round(math.sqrt(math.max(0, r * r - (row + 1) * (row + 1))))
				local first = if row == n then 0 else math.min(half, inner + 1)
				for x = first, half do
					local columns: { number } = if x == 0 then { 0 } else { x, -x }
					for _, sx in columns do
						local angle = math.deg(math.atan2(sx, -z))
						local tone, neon = skin(angle, height, layer, noise(sx, layer, z))
						if tone then
							local out = Vector3.new(sx, 0, z).Unit * (0.035 + 0.05 * noise(z, sx, layer))
							v:Box(Vector3.one * G * 0.98, CFrame.new(sx * G + out.X, (layer + 0.5) * G, z * G + out.Z), tone, neon)
						end
					end
				end
			end
		end
	end
end

-- Spiegelbildlicher Aufsatz links und rechts
local function sides(v: S, build: () -> ())
	v:Mirror(build)
end

local function ring(v: S, name: string, y: number, size: number, tilt: CFrame, color: Color3, big: Color3, spin: number)
	local at = CFrame.new(0, y * G, 0) * tilt
	v:Group(name, at, spin)
	v:Dots(at, size * G, math.floor(size * 5), G * 0.72, color, true, math.floor(size * 5 / 4), big)
	v:Group()
end

-- Kleine Brocken, die um das Ei kreisen
local function floaters(v: S, count: number, distance: number, colors: { Color3 }, neon: boolean?)
	local at = CFrame.new(0, 11 * G, 0)
	v:Group("Floaters", at, 0.06)
	for index = 1, count do
		local angle = index / count * math.pi * 2 + noise(index, 1)
		local r = distance * (0.92 + noise(index, 2) * 0.25)
		local x, y, z = math.sin(angle) * r, (noise(index, 3) - 0.45) * 13, math.cos(angle) * r
		local color = colors[index % #colors + 1]
		v:Box(Vector3.one * G * (1.2 + noise(index, 4) * 1.1), at * CFrame.new(x * G, y * G, z * G) * rot(index * 40, index * 65, 0), color, neon)
		v:Box(Vector3.one * G * 0.6, at * CFrame.new((x + 1.7) * G, (y + 1.2) * G, z * G), color, neon)
	end
	v:Group()
end

local function crown(v: S, y: number, size: number, band: Color3, prong: Color3)
	local at = CFrame.new(0, y * G, 0)
	v:Group("Crown", at, 0.08)
	v:Dots(at, size * G, math.floor(size * 6), G, band, true)
	for index = 0, 6 do
		local spot = at * rot(0, index / 7 * 360, 0) * CFrame.new(0, 0, -size * G)
		local tall = if index % 2 == 0 then 4 else 3
		v:Box(vec(G * 1.3, G * tall, G * 1.3), spot * CFrame.new(0, tall / 2 * G, 0), prong, true)
		v:Box(Vector3.one * G * 0.8, spot * CFrame.new(0, (tall + 0.9) * G, 0), PALE, true)
	end
	v:Group()
end

-- Flügel aus senkrechten Säulen, die nach aussen länger werden
local function wing(v: S, y: number, color: Color3, dark: Color3, tip: Color3)
	sides(v, function()
		for column = 0, 9 do
			local top = y + column * 0.95 + (if column > 7 then -1 else 0)
			local long = 3 + math.min(column, 7) * 0.95
			local x, z = 7.2 + column, 0.5 + column * 0.25
			v:Box(vec(G, long * G, G), CFrame.new(x * G, (top - long / 2) * G, z * G), if column % 2 == 0 then color else dark)
			cube(v, x, top, z, shade(color, 0.4))
			cube(v, x, top - long, z, tip, true)
		end
	end)
end

type Theme = { Skin: (Egg) -> Skin, Top: (S, Egg, boolean) -> () }
local THEMES: { [string]: Theme } = {}

-- Wiese: Rankenmuster, eingerollte Triebe, zwei grosse Blattohren, Gänseblümchen
THEMES.Meadow = {
	Skin = function(egg)
		return function(angle, height, _, dice)
			local vine = math.sin(math.rad(angle * 3) + height * 11)
			if vine > 0.82 then
				return rgb(60, 130, 45)
			elseif dice > 0.93 then
				return rgb(255, 250, 235), true
			elseif dice > 0.8 then
				return rgb(255, 205, 70)
			elseif dice < 0.24 then
				return shade(egg.Base, if dice < 0.12 then -0.22 else 0.28)
			end
			return nil
		end
	end,
	Top = function(v, _, rich)
		local stem, leaf = rgb(70, 150, 50), rgb(125, 225, 70)
		sides(v, function()
			limb(v, { vec(3, 18, 0), vec(7, 25, 1), vec(12, 24, 0), vec(11, 18, 0), vec(8, 20, 0) }, 2, 1, function(t)
				return if t > 0.9 then rgb(255, 245, 160) else stem:Lerp(leaf, t), t > 0.9
			end)
			-- Blatt, stufig aus Reihen
			for row = 0, 8 do
				local half = math.round(3.1 * math.sin(math.min(1, (row + 1) / 9.5) * math.pi))
				v:Box(vec((half * 2 + 1) * G, G, G), CFrame.new((8.2 + row * 0.55) * G, (9 + row) * G, -1.6 * G), if row % 3 == 1 then shade(leaf, -0.18) else leaf)
				cube(v, 8.2 + row * 0.55, 9 + row, -2.4, stem)
			end
		end)
		for index = 0, 4 do
			local x, z = math.sin(index * 1.257) * 3.4, math.cos(index * 1.257) * 3.4
			limb(v, { vec(x * 0.6, 20, z * 0.6), vec(x, 24, z), vec(x * 1.4, 25 + index % 2 * 2, z * 1.4) }, 1, 1, function()
				return stem
			end)
			local top = 26 + index % 2 * 2
			for _, offset in { vec(1, 0, 0), vec(-1, 0, 0), vec(0, 0, 1), vec(0, 0, -1) } do
				cube(v, x * 1.4 + offset.X, top, z * 1.4 + offset.Z, rgb(255, 250, 240))
			end
			cube(v, x * 1.4, top + 0.4, z * 1.4, GOLD, true, 1.2)
		end
		floaters(v, if rich then 9 else 6, 12.5, { rgb(150, 235, 90), rgb(255, 230, 110) }, true)
	end,
}

-- Kirschblüten: geschwungene Äste mit Blütenwolken, Blütenblätter im Kreis
THEMES.Sakura = {
	Skin = function(egg)
		return function(angle, height, _, dice)
			if math.abs(math.sin(math.rad(angle * 2.5)) * 0.09 + 0.55 - height) < 0.028 then
				return egg.Accent, true
			elseif height > 0.72 and dice > 0.35 then
				return if dice > 0.7 then egg.Accent:Lerp(egg.Base, 0.4) else rgb(255, 235, 244)
			elseif dice > 0.88 then
				return rgb(255, 250, 252)
			elseif dice < 0.22 then
				return shade(egg.Base, if dice < 0.12 then -0.16 else 0.35)
			end
			return nil
		end
	end,
	Top = function(v, egg, rich)
		local bark = rgb(95, 55, 60)
		local pinks = { rgb(255, 150, 195), rgb(255, 205, 225), egg.Accent }
		local function cloud(x: number, y: number, z: number, size: number)
			for index = 1, 12 do
				local a, b = noise(index, x) * math.pi * 2, noise(index, y) * 2 - 1
				local r = size * math.sqrt(1 - b * b)
				cube(v, x + math.sin(a) * r, y + b * size * 0.7, z + math.cos(a) * r, pinks[index % 3 + 1], index % 6 == 0, 2)
			end
		end
		sides(v, function()
			limb(v, { vec(4, 17, 0), vec(11, 19, 0), vec(8, 27, 1), vec(13, 30, 1) }, 3, 1, function(t)
				return shade(bark, t * 0.15)
			end)
			limb(v, { vec(8, 22, 0), vec(12, 22, -3), vec(14, 24, -3) }, 2, 1, function()
				return bark
			end)
			cloud(12, 30, 1, 2.6)
			cloud(14, 24, -3, 2)
			cloud(8, 26, 1, 1.7)
		end)
		for petal = 0, 4 do -- Blüte auf der Vorderseite
			local a = petal * 1.257
			cube(v, math.sin(a) * 2, 9 + math.cos(a) * 2, -8.4, rgb(255, 245, 250), false, 1.9)
		end
		cube(v, 0, 9, -8.9, GOLD, true, 1.7)
		floaters(v, if rich then 12 else 8, 13, pinks, true)
	end,
}

-- Wüste: gestreiftes Pharaonentuch, Sonnenscheibe, Türkisbänder
THEMES.Desert = {
	Skin = function(egg)
		return function(angle, height, layer, dice)
			if layer == 6 or layer == 9 then
				return if math.floor(angle / 15) % 2 == 0 then rgb(35, 165, 185) else GOLD, false
			elseif layer == 7 or layer == 8 then
				return if math.floor((angle + layer * 8) / 16) % 3 == 0 then rgb(255, 120, 40) else rgb(30, 70, 150)
			elseif dice > 0.9 then
				return egg.Accent, true
			elseif dice < 0.3 then
				return shade(egg.Base, if dice < 0.16 then -0.22 else 0.3)
			end
			return if height > 0.86 then GOLD else nil
		end
	end,
	Top = function(v, _, rich)
		local blue, gold = rgb(35, 85, 175), rgb(250, 185, 50)
		sides(v, function()
			for row = 0, 13 do -- Tuch fällt seitlich nach unten
				local out = 5.5 + math.sin(math.min(1, row / 9) * 1.57) * 4.3
				local color = if row % 2 == 0 then blue else gold
				v:Box(vec((3 + row * 0.18) * G, G, 4 * G), CFrame.new(out * G, (20 - row) * G, 1 * G), color)
			end
			cube(v, 10, 6, 1, rgb(60, 235, 235), true, 2)
			limb(v, { vec(3, 21, -2), vec(9, 25, -2), vec(5, 31, -2) }, 2, 1, function(t)
				return if t > 0.85 then rgb(80, 240, 240) else gold, t > 0.85
			end)
		end)
		limb(v, { vec(0, 20, -5), vec(0, 23, -8), vec(0, 25, -5), vec(0, 27, -8) }, 2, 2, function(t)
			return if t > 0.92 then rgb(255, 90, 50) else gold, t > 0.92
		end)
		v:Group("Sun", CFrame.new(0, 31 * G, 0) * rot(90, 0, 0), 0.06)
		local at = CFrame.new(0, 31 * G, 0) * rot(90, 0, 0)
		for index = 0, 3 do
			v:Box(vec(5.4 * G, G, 5.4 * G), at * rot(0, index * 22.5, 0), rgb(255, 150, 40), true)
		end
		for index = 0, 11 do
			v:Box(vec(G, G, (if index % 2 == 0 then 3 else 1.6) * G), at * rot(0, index * 30, 0) * CFrame.new(0, 0, -5.4 * G), rgb(255, 220, 90), true)
		end
		v:Group()
		if rich then
			ring(v, "RingB", 9, 13, rot(18, 0, -14), rgb(60, 235, 235), GOLD, -0.05)
		end
	end,
}

-- Süssigkeiten: tropfender Guss, Zuckerstangen-Hörner, Kirsche, Streusel
THEMES.Candy = {
	Skin = function(egg)
		local sprinkles = { rgb(255, 90, 130), rgb(90, 220, 255), rgb(255, 225, 80), rgb(130, 240, 130) }
		return function(angle, height, layer, dice)
			local drip = 0.52 + 0.13 * math.sin(math.rad(angle * 5)) + 0.07 * math.sin(math.rad(angle * 9 + 40))
			if height > drip then
				return if dice > 0.86 then sprinkles[layer % 4 + 1] else shade(rgb(255, 248, 240), -0.1 * dice), dice > 0.93
			elseif (math.floor(angle / 20) + math.floor(layer / 3)) % 2 == 0 then
				return shade(egg.Base, 0.35)
			end
			return if dice < 0.2 then shade(egg.Base, -0.14) else nil
		end
	end,
	Top = function(v, _, rich)
		sides(v, function()
			limb(v, { vec(4, 17, 1), vec(11, 20, 1), vec(9, 31, 1), vec(17, 30, 1), vec(15, 23, 1) }, 3, 2, function(t)
				return if math.floor(t * 14) % 2 == 0 then rgb(235, 45, 80) else rgb(255, 250, 250)
			end)
		end)
		for index = 0, 7 do
			local a = index / 8 * math.pi * 2
			cube(v, math.sin(a) * 3.4, 21, math.cos(a) * 3.4, rgb(255, 250, 245), false, 3)
			cube(v, math.sin(a + 0.4) * 1.8, 23, math.cos(a + 0.4) * 1.8, rgb(255, 215, 232), false, 2.4)
		end
		cube(v, 0, 25, 0, rgb(225, 25, 60), false, 3.4)
		cube(v, -1, 26, -1, rgb(255, 190, 200), true, 1)
		limb(v, { vec(0, 26, 0), vec(1, 30, 0), vec(4, 31, 0) }, 1, 1, function()
			return rgb(70, 170, 60)
		end)
		floaters(v, if rich then 12 else 8, 13, { rgb(90, 220, 255), rgb(255, 225, 80), rgb(255, 110, 160), rgb(130, 240, 130) }, true)
	end,
}

-- Schnee: gestaffelte Eiszacken wie ein Kragen, schwebende Schneeflocke
THEMES.Snow = {
	Skin = function(egg)
		return function(angle, height, _, dice)
			local frost = 0.6 + 0.12 * math.sin(math.rad(angle * 4)) + 0.05 * math.sin(math.rad(angle * 11))
			if height > frost then
				return shade(rgb(235, 246, 255), -0.12 * dice)
			elseif math.abs(math.sin(math.rad(angle * 3) - height * 9)) < 0.07 then
				return rgb(90, 225, 255), true
			elseif dice < 0.3 then
				return egg.Base:Lerp(egg.Accent, 0.2 + dice * 1.6)
			end
			return nil
		end
	end,
	Top = function(v, _, rich)
		local ice = { rgb(120, 205, 255), rgb(185, 235, 255), rgb(70, 150, 240) }
		for index = 0, 9 do
			local a = index / 10 * math.pi * 2
			local tall = if index % 2 == 0 then (if rich then 13 else 11) else 7
			local x, z = math.sin(a), math.cos(a)
			limb(v, { vec(x * 5, 16, z * 5), vec(x * 8.5, 18, z * 8.5), vec(x * 9, 16 + tall, z * 9) }, 3, 1, function(t)
				return if t > 0.85 then rgb(200, 250, 255) else ice[index % 3 + 1]:Lerp(ice[2], t), t > 0.85
			end)
		end
		local at = CFrame.new(0, 30 * G, 0) * rot(90, 0, 0)
		v:Group("Flake", at, 0.08)
		for index = 0, 5 do
			local arm = at * rot(0, index * 60, 0)
			v:Box(vec(G, G, 6 * G), arm * CFrame.new(0, 0, -3.5 * G), rgb(150, 235, 255), true)
			for _, side in { -1, 1 } do
				v:Box(vec(G * 0.8, G * 0.8, 2.4 * G), arm * CFrame.new(side * G, 0, -5 * G) * rot(0, side * -45, 0), rgb(235, 252, 255), true)
			end
		end
		v:Group()
		floaters(v, if rich then 10 else 7, 13, { rgb(210, 245, 255), rgb(90, 200, 255) }, true)
	end,
}

-- Riff: Korallengeweih, Flossenfächer, Luftblasen
THEMES.Reef = {
	Skin = function(egg)
		return function(angle, height, layer, dice)
			local wave = math.sin(math.rad(angle * 4)) * 0.045
			local band = (height + wave) * 7
			if band % 1 < 0.2 then
				return rgb(110, 245, 235), layer % 2 == 0
			elseif math.floor(band) % 2 == 0 then
				return if dice > 0.3 then rgb(20, 90, 185) else nil
			elseif dice > 0.9 then
				return egg.Accent, true
			end
			return if dice < 0.25 then shade(egg.Base, 0.25) else nil
		end
	end,
	Top = function(v, _, rich)
		local coral, tip = rgb(255, 95, 105), rgb(255, 205, 150)
		local function paint(t: number): (Color3, boolean?)
			return if t > 0.88 then tip else coral:Lerp(rgb(255, 150, 90), t), t > 0.88
		end
		sides(v, function()
			limb(v, { vec(3, 18, 0), vec(9, 22, 0), vec(8, 32, 0) }, 3, 1, paint)
			limb(v, { vec(7, 23, 0), vec(13, 24, 0), vec(14, 30, 0) }, 2, 1, paint)
			limb(v, { vec(8, 27, 0), vec(5, 29, 0), vec(4, 33, 0) }, 1, 1, paint)
			limb(v, { vec(12, 25, 0), vec(15, 24, -2), vec(17, 27, -2) }, 1, 1, paint)
			for index = 0, 6 do -- Flosse
				local long = 7 - math.abs(index - 3) * 0.7
				limb(v, { vec(7.4, 7 + index, 0), vec(8 + long, 4 + index * 2.1, 2) }, 1, 1, function(t)
					return if t > 0.85 then rgb(255, 225, 120) elseif index % 2 == 0 then rgb(30, 190, 210) else rgb(20, 120, 200), t > 0.85
				end)
			end
		end)
		limb(v, { vec(0, 20, 1), vec(1, 26, 2), vec(-1, 29, 1) }, 2, 1, paint)
		for arm = 0, 4 do -- Seestern
			local a = arm * 1.257
			limb(v, { vec(0, 9, -8.4), vec(math.sin(a) * 3.4, 9 + math.cos(a) * 3.4, -8.4) }, 2, 1, function()
				return rgb(255, 205, 80)
			end)
		end
		floaters(v, if rich then 12 else 8, 13, { rgb(190, 250, 255), rgb(100, 220, 255) }, true)
	end,
}

-- Vulkan: verkrustete Platten, Lavarisse, schwere Hörner, Flamme im Krater
THEMES.Volcano = {
	Skin = function(egg)
		return function(angle, height, layer, dice)
			local crack = math.sin(math.rad(angle * 3) + math.sin(height * 14) * 1.3) * math.sin(height * 13 + math.rad(angle * 2))
			if math.abs(crack) < 0.09 then
				return if dice > 0.5 then rgb(255, 95, 20) else rgb(255, 165, 35), true
			elseif height < 0.14 then
				return rgb(255, 80, 20), dice > 0.6
			elseif dice < 0.5 then
				return shade(egg.Base, if (layer + math.floor(dice * 10)) % 2 == 0 then -0.35 else 0.14)
			end
			return nil
		end
	end,
	Top = function(v, _, rich)
		local rock = rgb(62, 46, 52)
		sides(v, function()
			limb(v, { vec(5, 15, 0), vec(17, 14, 0), vec(17, 25, -1), vec(10, if rich then 34 else 31, -3) }, 5, 1, function(t)
				return if t > 0.8 then rgb(255, 170, 40) elseif math.floor(t * 16) % 4 == 3 then rgb(255, 90, 20) else shade(rock, 0.12 * (math.floor(t * 16) % 2)), t > 0.8 or math.floor(t * 16) % 4 == 3
			end)
			limb(v, { vec(6, 9, -2), vec(12, 8, -4), vec(13, 13, -5) }, 3, 1, function(t)
				return if t > 0.75 then rgb(255, 140, 30) else rock, t > 0.75
			end)
		end)
		for index = 0, 9 do
			local a = index / 10 * math.pi * 2
			cube(v, math.sin(a) * 4, 20 + index % 2, math.cos(a) * 4, shade(rock, -0.2 * (index % 2)), false, 3)
		end
		for index = 0, 12 do
			local t = index / 12
			cube(v, (noise(index, 7) - 0.5) * 5 * (1 - t), 21 + t * 8, (noise(index, 8) - 0.5) * 5 * (1 - t), rgb(255, 80, 15):Lerp(rgb(255, 225, 90), t), true, 3 - t * 2)
		end
		floaters(v, if rich then 10 else 6, 14, { rock, rgb(255, 120, 30) }, nil)
		if rich then
			ring(v, "RingB", 10, 14, rot(16, 0, 12), rgb(255, 80, 20), rgb(255, 190, 50), -0.06)
		end
	end,
}

-- Pilzwald: breiter Hut mit leuchtenden Lamellen, kleine Pilze, Sporen
THEMES.Mushroom = {
	Skin = function(egg)
		return function(angle, height, _, dice)
			if height < 0.24 + 0.09 * math.sin(math.rad(angle * 5)) then
				return if dice > 0.5 then rgb(60, 120, 80) else rgb(40, 85, 70)
			elseif dice > 0.9 then
				return egg.Accent, true
			elseif dice < 0.35 then
				return shade(egg.Base, if dice < 0.17 then -0.3 else 0.25)
			end
			return nil
		end
	end,
	Top = function(v, egg, rich)
		local red, glow = rgb(215, 40, 90), egg.Accent
		local function cap(x: number, y: number, z: number, size: number, color: Color3)
			for layer = 0, math.ceil(size * 0.75) do
				local r = size * math.sqrt(1 - (layer / (size * 0.85)) ^ 2 * 0.9)
				if r ~= r or r < 0.6 then
					break
				end
				local tone = shade(color, layer * 0.035 - 0.08)
				for _, factor in { 0.4, 0.72, 0.93 } do
					v:Box(vec(r * 2 * factor * G, G + factor * 0.01, r * 2 * math.sqrt(1 - factor * factor * 0.86) * G), CFrame.new(x * G, (y + layer) * G, z * G), tone)
				end
			end
		end
		cap(0, 17, 0, if rich then 13 else 11.5, red)
		for index = 0, 23 do -- Lamellen
			local at = CFrame.new(0, 16.3 * G, 0) * rot(0, index * 15, 0)
			v:Box(vec(0.6 * G, 0.6 * G, 4 * G), at * CFrame.new(0, 0, -8.2 * G), if index % 2 == 0 then glow else shade(red, 0.6), index % 2 == 0)
		end
		for index = 0, 13 do -- Tupfen auf dem Hut
			local a = index * 2.4
			local r = 3 + index % 4 * 2.3
			local y = 17 + math.sqrt(math.max(0, 1 - (r / 11.5) ^ 2)) * 9.2
			cube(v, math.sin(a) * r, y, math.cos(a) * r, rgb(255, 240, 235), index % 5 == 0, 2.2)
		end
		for index = 0, 3 do -- kleine Pilze am Rand
			local a = 0.5 + index * 1.7
			local x, z = math.sin(a) * 8.5, -math.cos(a) * 8.5
			v:Box(vec(1.4 * G, 4 * G, 1.4 * G), CFrame.new(x * G, 5 * G, z * G), rgb(240, 225, 215))
			cap(x, 7 + index % 2, z, 2.8, if index % 2 == 0 then rgb(40, 200, 180) else rgb(170, 80, 230))
		end
		floaters(v, if rich then 12 else 8, 14, { glow, rgb(200, 130, 255) }, true)
	end,
}

-- Kristall: ein Strauss grosser Prismen, helle Adern, schwebende Splitter
THEMES.Crystal = {
	Skin = function(egg)
		return function(angle, height, layer, dice)
			local facet = math.floor((angle + layer * 7) / 24) + math.floor(layer / 4)
			if math.abs(math.sin(math.rad(angle * 2.5) + height * 8)) < 0.05 then
				return egg.Pattern, true
			elseif facet % 3 == 0 then
				return shade(egg.Base, -0.3)
			elseif facet % 3 == 1 and dice > 0.35 then
				return shade(egg.Base, 0.28)
			end
			if dice > 0.93 then
				return rgb(255, 235, 255), true
			end
			return nil
		end
	end,
	Top = function(v, egg, rich)
		local tones = { egg.Base, egg.Pattern, egg.Accent, shade(egg.Base, -0.25) }
		for index = 0, 10 do
			local a = index * 2.4
			local lean = if index == 0 then 0 else 18 + index * 5
			local tall = (if index == 0 then 15 else 14 - index * 0.75) * (if rich then 1.15 else 1)
			local at = CFrame.new(0, 14 * G, 0) * CFrame.Angles(0, a, 0) * rot(-lean, 0, 0)
			local color = tones[index % 4 + 1]
			for _, turn in { 0, 45 } do
				v:Box(vec(2.6 * G, tall * G, 2.6 * G), at * CFrame.new(0, tall / 2 * G, 0) * rot(0, turn, 0), if turn == 0 then color else shade(color, 0.18))
				v:Box(vec(1.7 * G, 2 * G, 1.7 * G), at * CFrame.new(0, (tall + 0.7) * G, 0) * rot(0, turn, 0), shade(color, 0.45))
			end
			v:Box(vec(0.9 * G, 1.8 * G, 0.9 * G), at * CFrame.new(0, (tall + 2.3) * G, 0), shade(color, 0.7), true)
		end
		wing(v, 13, egg.Pattern, shade(egg.Pattern, -0.25), egg.Accent)
		floaters(v, if rich then 10 else 7, 13, { egg.Pattern, egg.Accent }, true)
	end,
}

-- Kosmos: Sternenhimmel, leuchtendes Auge, Planetenringe, Strahlenhörner
THEMES.Cosmos = {
	Skin = function(egg)
		return function(angle, height, _, dice)
			local swirl = math.sin(math.rad(angle * 2) + height * 10)
			local front = math.sqrt((angle / 34) ^ 2 + ((height - 0.45) / 0.17) ^ 2)
			if front < 0.42 then
				return rgb(255, 255, 255), true
			elseif front < 0.85 then
				return egg.Accent, true
			elseif front < 1.15 then
				return rgb(10, 6, 24)
			elseif dice > 0.94 then
				return rgb(255, 245, 200), true
			elseif swirl > 0.72 then
				return if dice > 0.5 then rgb(200, 70, 220) else rgb(125, 60, 230)
			elseif dice < 0.3 then
				return rgb(24, 14, 62)
			end
			return nil
		end
	end,
	Top = function(v, egg, rich)
		local purple = rgb(110, 60, 230)
		sides(v, function()
			limb(v, { vec(4, 18, 1), vec(12, 20, 1), vec(9, 29, 1), vec(14, if rich then 36 else 33, 1) }, 4, 1, function(t)
				return if t > 0.7 then egg.Accent else rgb(45, 28, 105):Lerp(purple, t * 1.3), t > 0.7
			end)
			limb(v, { vec(3, 20, 3), vec(6, 25, 5), vec(4, 30, 6) }, 2, 1, function(t)
				return if t > 0.7 then rgb(255, 130, 240) else purple, t > 0.7
			end)
			limb(v, { vec(7, 10, 0), vec(13, 11, 1), vec(15, 17, 1) }, 3, 1, function(t)
				return if t > 0.75 then egg.Accent else rgb(60, 35, 140), t > 0.75
			end)
		end)
		ring(v, "RingB", 11, 13, rot(20, 0, -18), egg.Accent, rgb(255, 130, 240), -0.05)
		v:Group("Planet", CFrame.new(0, 11 * G, 0) * rot(0, 0, 14), 0.1)
		local at = CFrame.new(0, 11 * G, 0) * rot(0, 0, 14) * CFrame.new(0, 0, -16 * G)
		for _, turn in { 0, 45 } do
			v:Box(vec(3 * G, 3 * G, 3 * G), at * rot(0, turn, 0), rgb(255, 160, 80))
		end
		v:Dots(at * rot(25, 0, 20), 3.4 * G, 16, 0.6 * G, rgb(255, 235, 170), true)
		v:Group()
		floaters(v, if rich then 12 else 8, 14, { rgb(255, 245, 200), egg.Accent }, true)
	end,
}

-- Piraten-Ei aus dem Shop: Gesicht mit Augenklappe, Schärpe, grosser Dreispitz und gekreuzte Säbel
THEMES.Pirate = {
	Skin = function(egg)
		local black = rgb(34, 28, 46)
		return function(angle, height, layer, dice)
			local wide = math.abs(angle)
			local eye = math.sqrt(((wide - 26) / 17) ^ 2 + ((height - 0.6) / 0.115) ^ 2)
			if layer == 7 or layer == 8 then -- Gürtel mit Schnalle
				if wide < 17 then
					return egg.Accent, true
				end
				return rgb(112, 62, 34)
			elseif layer < 7 then
				return if math.floor((angle + 180) / 20) % 2 == 0 then egg.Pattern else rgb(255, 250, 240)
			elseif eye < 1 then -- links schaut ein Auge, rechts sitzt die Klappe
				if angle < 0 and eye > 0.3 and eye < 0.85 then
					return rgb(255, 255, 255), true
				end
				return black
			elseif math.abs(height - 0.66 - angle * 0.0011) < 0.024 then
				return black -- Band der Klappe
			elseif wide < 30 and math.abs(height - 0.44 + wide * 0.0009) < 0.022 then
				return rgb(150, 60, 50) -- Grinsen
			elseif dice > 0.9 then
				return rgb(255, 250, 220)
			elseif dice < 0.2 then
				return rgb(240, 200, 116)
			end
			return nil
		end
	end,
	Top = function(v, egg)
		local hat, light = rgb(44, 36, 72), rgb(66, 54, 104)
		for row = -8, 8 do -- Krempe
			local half = math.floor(12 * math.sqrt(1 - (row / 8.6) ^ 2))
			v:Box(vec((half * 2 + 1) * G, 1.4 * G, G * 1.02), CFrame.new(0, 17.4 * G, row * G), hat)
		end
		for index = 0, 51 do -- hochgeklappter Rand mit drei Spitzen und Goldkante
			local a = index / 52 * math.pi * 2
			local fold = math.abs(math.cos(a * 1.5 + math.pi / 4 * 3))
			local tall = 2 + math.floor(fold * 5)
			local x, z = math.round(math.cos(a) * 12.4), math.round(math.sin(a) * 8.8)
			v:Box(vec(1.6 * G, tall * G, 1.6 * G), CFrame.new(x * G, (17 + tall / 2) * G, z * G), if index % 2 == 0 then hat else light)
			v:Box(vec(1.7 * G, G, 1.7 * G), CFrame.new(x * G, (17.4 + tall) * G, z * G), egg.Accent, index % 3 == 0)
		end
		for layer = 0, 5 do -- Kopfteil
			local r = 6.4 - layer * layer * 0.13
			for _, turn in { 0, 45 } do
				v:Box(vec(r * 1.7 * G, 1.04 * G, r * 1.4 * G), CFrame.new(0, (18.4 + layer) * G, 0) * rot(0, turn, 0), if layer == 0 then egg.Pattern elseif layer % 2 == 0 then hat else light)
			end
		end
		for _, piece in { { 5, 3, 0, 22.5 }, { 3, 2, 0, 20.2 } } do -- Totenkopf
			v:Box(vec(piece[1] * G, piece[2] * G, 1.6 * G), CFrame.new(piece[3] * G, piece[4] * G, -10 * G), rgb(255, 255, 255))
		end
		sides(v, function()
			v:Box(vec(1.2 * G, 1.3 * G, 0.5 * G), CFrame.new(1.2 * G, 22.4 * G, -10.8 * G), rgb(70, 255, 170), true)
			v:Box(vec(8 * G, 1.1 * G, 0.9 * G), CFrame.new(3 * G, 20.2 * G, -9.6 * G) * rot(0, 0, 24), rgb(240, 236, 226)) -- Knochen
			limb(v, { vec(-12, 3, 9), vec(4, 17, 11), vec(16, 32, 8) }, 3, 1, function(t) -- Säbel hinter dem Ei
				if t < 0.12 then
					return rgb(112, 62, 34)
				elseif t < 0.2 then
					return egg.Accent, true
				end
				return if t > 0.9 then rgb(255, 255, 255) else rgb(196, 208, 226), t > 0.9
			end)
			cube(v, -10, 7, 9, egg.Accent, true, 3)
		end)
		limb(v, { vec(9, 21, 3), vec(13, 29, 4), vec(20, 30, 6) }, 5, 2, function(t) -- Feder
			return egg.Pattern:Lerp(rgb(255, 160, 70), t), t > 0.75
		end)
		ring(v, "RingA", 9, 13, rot(-10, 0, 7), egg.Accent, rgb(255, 240, 150), 0.07)
		floaters(v, 9, 14, { egg.Accent, rgb(255, 236, 130), rgb(70, 255, 170) }, true)
	end,
}

-- Glücks-Ei aus dem Shop: Regenbogen windet sich um die Schale, vorn ein Kleeblatt, oben ein grosses Kleeblatt unter Regenbogen und Hufeisen
local BOW = { rgb(255, 62, 86), rgb(255, 146, 36), rgb(255, 224, 54), rgb(76, 224, 108), rgb(52, 194, 255), rgb(92, 104, 255), rgb(204, 84, 255) }
THEMES.Lucky = {
	Skin = function(egg)
		return function(angle, height, _, dice)
			local x, y = angle / 30, (height - 0.47) / 0.2
			if math.abs(x) < 1.1 and math.abs(y) < 1.1 then -- vier runde Blätter
				local leaf = math.sqrt((math.abs(x) - 0.42) ^ 2 + (math.abs(y) - 0.42) ^ 2)
				if math.abs(x) < 0.1 and math.abs(y) < 0.1 then
					return egg.Accent, true
				elseif leaf < 0.42 then
					return if dice > 0.6 then rgb(120, 240, 120) else egg.Pattern, true
				elseif leaf < 0.62 then
					return rgb(20, 104, 56)
				end
			end
			if dice > 0.985 then
				return rgb(255, 255, 255), true
			end
			local band = math.floor((height * 9 + (angle + 180) / 360 * 7) % 7) + 1
			return if dice < 0.2 then BOW[band]:Lerp(rgb(255, 255, 255), 0.18) else BOW[band]
		end
	end,
	Top = function(v, egg)
		for leaf = 0, 3 do -- stehendes Kleeblatt, Blätter als Herzen aus Würfeln
			local a = leaf * 90 + 45
			local arm = CFrame.new(0, 28 * G, 0) * rot(0, 0, a)
			for row, wide in { 1, 3, 5, 7, 7 } do
				v:Box(vec(wide * G, 1.02 * G, 2.4 * G), arm * CFrame.new(0, (row + 0.4) * G, 0), if row % 2 == 0 then egg.Pattern else shade(egg.Pattern, 0.12))
			end
			for side = -1, 1, 2 do
				v:Box(vec(2.8 * G, 1.4 * G, 2.4 * G), arm * CFrame.new(side * 1.9 * G, 6.5 * G, 0), shade(egg.Pattern, 0.25))
			end
			v:Box(vec(0.8 * G, 4 * G, 2.9 * G), arm * CFrame.new(0, 3 * G, 0), rgb(190, 255, 150), true)
		end
		cube(v, 0, 28, 0, egg.Accent, true, 3)
		limb(v, { vec(0, 20, 0), vec(1, 23, 0), vec(0, 27, 0) }, 2, 2, function()
			return rgb(40, 150, 70)
		end)
		for band = 1, 6 do -- Regenbogen hinter dem Ei
			local r = 19.4 - band * 1.15
			for index = 0, 18 do
				local a = index / 18 * math.pi
				v:Box(vec(1.2 * G, 3.6 * G * r / 19, 1.6 * G), CFrame.new(math.cos(a) * r * G, (10 + math.sin(a) * r) * G, 7 * G) * rot(0, 0, math.deg(a)), BOW[band], true)
			end
		end
		sides(v, function() -- Hufeisen aus Gold hält das Ei
			limb(v, { vec(9, 14, 0), vec(13, 5, -1), vec(6, -1, -2), vec(0, 0, -7) }, 4, 4, function(t)
				return if t < 0.12 then rgb(255, 240, 150) else egg.Accent, t < 0.12
			end)
			for index = 0, 2 do
				cube(v, 11 - index * 2, 9 - index * 3, -3, BOW[index * 2 + 1], true, 1.6)
			end
			for index = 0, 1 do -- Wolken an den Enden des Regenbogens
				v:Box(vec((7 - index * 2) * G, 3 * G, (5 - index) * G), CFrame.new((16 + index) * G, (9 + index * 2.4) * G, 7 * G), rgb(255, 255, 255))
			end
		end)
		ring(v, "RingA", 4, 14, rot(8, 0, -8), egg.Accent, rgb(255, 255, 255), 0.08)
		floaters(v, 10, 15, { BOW[1], BOW[3], BOW[5], BOW[7] }, true)
	end,
}

-- Höhe der schwebenden Krone, knapp über dem Aufsatz (in Würfeln)
local CROWN: { [string]: number } = { Meadow = 31, Sakura = 32, Desert = 39, Candy = 34, Reef = 36, Mushroom = 31, Volcano = 34 }

-- Fertige Figur bei Massstab 1; Unterkante des Eis liegt auf y = 0
function EggBuilder.Sculpt(eggId: string): S
	local egg = Config.Eggs[eggId] :: Egg
	local theme = THEMES[egg.Zone]
	local v = Sculpt.new()
	local skin = theme.Skin(egg)
	if egg.Neon then
		-- Gold ersetzt die Grundfarbe, die Verzierung der Welt bleibt zu etwa einem Drittel erhalten
		shell(v, GOLD, function(angle, height, layer, dice)
			local color, neon = skin(angle, height, layer, dice)
			if color and (neon or noise(layer, angle, 3) > 0.66) then
				return color, neon
			elseif dice > 0.9 then
				return PALE, true
			elseif dice < 0.34 then
				return if dice < 0.17 then DEEP_GOLD else rgb(255, 222, 95)
			end
			return nil
		end)
	else
		shell(v, egg.Base, skin)
	end
	theme.Top(v, egg, egg.Neon)
	if egg.Neon then
		crown(v, CROWN[egg.Zone] or 38, 5, GOLD, if egg.Zone == "Desert" then rgb(60, 235, 235) else egg.Accent)
		ring(v, "RingA", 8, 12, rot(-14, 0, 9), PALE, egg.Accent, 0.07)
	end
	return v
end

function EggBuilder.Build(eggId: string, scale: number?): Model
	local egg = Config.Eggs[eggId]
	local size = scale or 1
	local model = Creature.Build(eggId, function()
		return EggBuilder.Sculpt(eggId)
	end, size, if egg.Shop then 1_000 else 230) -- im Shop soll auch die grobe Fassung ihr Gesicht zeigen
	if egg.Neon then
		Creature.Aura(model, Vector3.new(0, 1.8, 0) * size, 3 * size, egg.Accent, 14, 11, 1.6)
	end
	return model
end

return EggBuilder
