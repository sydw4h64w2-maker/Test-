--!strict
-- Pets als fein gebaute Fabelwesen: Federschichten, Schuppenplatten, Stacheln, Krallen, Leuchtadern.
-- Jeder Plan ist ein Körperbau; Farben, Features und Seltenheit machen daraus die einzelnen Pets.
local Config = require(script.Parent.Parent.Config)
local Creature = require(script.Parent.Creature)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
type Pet = typeof(Config.Pets.Bunny)
type Look = { P: Color3, S: Color3, A: Color3, Dark: Color3, Light: Color3, Tier: number, Glow: boolean, F: { [string]: any } }

local PetBuilder = {}

local vec, rgb = Vector3.new, Color3.fromRGB
local shade, rot, along, noise = Sculpt.Shade, Sculpt.Rot, Sculpt.Along, Sculpt.Noise
local BONE, INK, MOUTH = rgb(255, 246, 222), rgb(18, 13, 26), rgb(150, 25, 45)

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

------------------------------------------------------------------- Bausteine

-- Grimmiges Leuchtauge auf beiden Seiten, Blick nach vorn
local function eyes(v: S, frame: CFrame, x: number, size: number, look: Look, lid: Color3)
	v.Keep = true
	for _, side in { -1, 1 } do
		local eye = frame * at(x * side, 0, 0)
		v:Box(vec(size * 1.35, size * 1.15, 0.12), eye, INK)
		v:Box(vec(size, size * 0.8, 0.14), eye * at(0, -size * 0.04, -0.03), look.A, true)
		v:Box(vec(size * 0.3, size * 0.8, 0.14), eye * at(-side * size * 0.12, -size * 0.04, -0.06), INK)
		v:Box(vec(size * 0.22, size * 0.22, 0.14), eye * at(side * size * 0.22, size * 0.16, -0.08), Color3.new(1, 1, 1), true)
	end
	v.Keep = false
	for _, side in { -1, 1 } do
		v:Box(vec(size * 1.7, size * 0.42, 0.34), frame * at(x * side, size * 0.62, -0.06) * rot(0, 0, side * 17), lid)
	end
end

-- Drei Krallen vorn an der Pfote
local function claws(v: S, x: number, z: number, width: number, color: Color3)
	for index = -1, 1 do
		v:Spike(at(x + index * width * 0.34, 0.16, z) * rot(-112, 0, 0), 0.42, 0.2, color, BONE)
	end
end

-- Edelstein in gefasstem Rahmen, Vorderseite -Z
local function gem(v: S, frame: CFrame, size: number, metal: Color3, stone: Color3)
	local diamond = frame * rot(0, 0, 45)
	v:Box(vec(size, size, 0.14), diamond, metal)
	v:Box(vec(size * 0.72, size * 0.72, 0.16), diamond * at(0, 0, -0.04), shade(metal, -0.45))
	v:Box(vec(size * 0.52, size * 0.52, 0.2), diamond * at(0, 0, -0.07), stone, true)
	v:Box(vec(size * 0.18, size * 0.18, 0.2), diamond * at(-size * 0.06, size * 0.1, -0.11), shade(stone, 0.75), true)
	for index = 0, 3 do
		v:Spike(frame * rot(0, 0, index * 90) * at(0, size * 0.62, 0), size * 0.42, size * 0.24, metal, shade(metal, 0.4))
	end
end

local function crystals(v: S, spots: { CFrame }, size: number, color: Color3)
	for index, spot in spots do
		local tall = size * (0.8 + noise(index, 5) * 0.5)
		v:Box(vec(size * 0.34, tall, size * 0.34), spot * at(0, tall / 2, 0) * rot(0, 45, 0), shade(color, 0.12))
		v:Spike(spot * at(0, tall, 0), size * 0.5, size * 0.34, shade(color, 0.35), shade(color, 0.6), true)
		v:Spike(spot * rot(24, index * 70, 18), tall * 0.75, size * 0.22, color, shade(color, 0.5), true)
	end
end

-- Schicht kleiner Fell- oder Federplättchen rund um eine Achse (Y von `frame`), Spitzen zeigen nach unten
local function ruff(v: S, frame: CFrame, radiusX: number, radiusZ: number, count: number, length: number, color: Color3, tip: Color3, flare: number, neon: boolean?)
	for index = 0, count - 1 do
		local angle = index / count * math.pi * 2
		local spot = frame * at(math.sin(angle) * radiusX, 0, -math.cos(angle) * radiusZ) * CFrame.Angles(0, -angle, 0) * rot(180 - flare, 0, 0)
		local long = length * (0.85 + noise(index, count) * 0.3)
		local width = math.max(radiusX, radiusZ) * 6.6 / count
		v:Box(vec(width, long * 0.65, 0.16), spot * at(0, long * 0.32, 0), if index % 2 == 0 then color else shade(color, -0.12))
		v:Box(vec(width * 0.62, long * 0.42, 0.14), spot * at(0, long * 0.78, 0), tip, neon and index % 2 == 0)
	end
end

-- Schwanz: Kurve aus dünner werdenden Gliedern mit Stacheln oder Fellbüscheln
local function tail(v: S, points: { Vector3 }, count: number, thick: number, thin: number, color: (index: number) -> Color3, spikes: Color3?, neon: boolean, belly: Color3?)
	v:Path(points, count, function(frame, t, index, length)
		local width = thick + (thin - thick) * t
		v:Box(vec(width, length * 1.25, width), frame, color(index))
		v:Box(vec(width * 0.7, length * 1.1, width * 1.18), frame, shade(color(index), 0.08))
		if belly then
			v:Box(vec(width * 0.6, length * 0.8, 0.12), frame * at(0, 0, -width * 0.55), belly)
		end
		if spikes and index % 2 == 1 then
			local top = frame:VectorToObjectSpace(vec(0, 1, 0))
			local out = (top - vec(0, top.Y, 0))
			local direction = if out.Magnitude > 0.05 then frame:VectorToWorldSpace(out.Unit) else vec(0, 1, 0)
			v:Spike(along(frame.Position + direction * width * 0.45, direction), width * 0.75 + 0.15, width * 0.45, spikes, shade(spikes, 0.35), neon)
		end
	end)
end

------------------------------------------------------------------- Vierbeiner

local function quadTail(v: S, look: Look)
	local style = look.F.Tail
	v:Group("Tail", at(0, 2.7, 1.7))
	if style == "Puff" then
		for index = 0, 9 do
			local a = index * 2.4
			v:Feather(at(0, 2.9, 1.7) * rot(62, 0, 0) * CFrame.Angles(0, a, 0) * rot(-(12 + index * 6), 0, 0), 1.0, 0.46, look.S, look.Light)
		end
		v:Box(vec(0.8, 0.8, 0.7), at(0, 3, 1.95) * rot(45, 0, 0), look.S)
	elseif style == "Thin" then
		tail(v, { vec(0, 2.8, 1.6), vec(0, 2.2, 3.4), vec(0.6, 4.4, 3.8), vec(0.2, 5.0, 3.1) }, 12, 0.42, 0.24, function(index)
			return if index % 3 == 0 then look.Dark else look.P
		end, nil, false)
		v:Spike(at(0.25, 4.95, 3.1) * rot(-60, 0, 0), 0.7, 0.42, look.A, shade(look.A, 0.4), look.Tier >= 2)
	else
		-- buschige Schwänze: gebogene Feder-Garben, bei Multi mehrere als Fächer
		local count = if style == "Multi" then math.min(9, 3 + look.Tier * 2) else 1
		for number = 1, count do
			local spread = if count == 1 then 0 else (number - (count + 1) / 2) / (count - 1) * 2
			local lift = 1 - math.abs(spread) * 0.45
			local points = { vec(0, 2.8, 1.6), vec(spread * 1.2, 2.9, 3.1), vec(spread * 3.0, 3.2 + lift * 1.6, 3.4), vec(spread * 3.3, 3.4 + lift * 3.2, 2.6) }
			local size = if count == 1 then 1.05 else 0.62
			v:Path(points, 7, function(frame, t, index, length)
				local width = size * (0.55 + math.sin(math.min(t * 1.15, 1) * math.pi) * 0.8)
				local flame = style == "Flame"
				local color = if t > 0.72 then look.A elseif flame then look.A:Lerp(look.S, 1 - t) else look.P:Lerp(look.S, if t > 0.5 then 0.6 else 0)
				local glow = (look.Glow or flame) and t > 0.72
				v:Box(vec(width, length * 1.2, width * 0.8), frame, color, glow)
				for side = 0, 3 do
					v:Spike(frame * rot(0, side * 90 + index * 45, 0) * at(0, 0, -width * 0.42) * rot(-38, 0, 0), width * 0.9, width * 0.42, color, if index > 4 then shade(look.A, 0.4) else look.S, glow)
				end
			end)
		end
	end
	v:Group()
end

local function quadHead(v: S, look: Look, y: number, z: number)
	local p, s, a = look.P, look.S, look.A
	local metal = if look.Tier >= 5 then rgb(255, 200, 70) else look.Dark
	v:Group("Head", at(0, y - 0.7, z + 0.6))
	local h = at(0, y, z)
	v:Box(vec(1.75, 1.35, 1.5), h, p)
	v:Box(vec(1.95, 0.95, 1.2), h * at(0, -0.05, 0.05), shade(p, -0.1))
	v:Box(vec(1.45, 0.3, 1.3), h * at(0, 0.72, 0.1), shade(p, 0.12))
	v:Box(vec(0.44, 0.2, 1.3), h * at(0, 0.84, 0.05), look.Dark)
	v:Box(vec(1.35, 1.0, 0.3), h * at(0, 0, 0.8), shade(p, -0.16))
	for row = 0, 2 do -- Stirnfell
		for column = -1, 1 do
			v:Spike(h * at(column * 0.42, 0.62 - row * 0.02, -0.55 + row * 0.42) * rot(66, 0, column * -16), 0.6, 0.36, shade(p, row * 0.08), look.Light)
		end
	end
	-- Schnauze je Tierart: Hase kurz mit Nagezähnen, Katze flach, Huftier lang, Raubtier mit Reisszähnen
	local hare, cat, hoof = look.F.Ears == "Long" or look.F.Cap, look.F.Tail == "Thin" and not look.F.Hump, look.F.Tall == true
	if hare or cat then
		v:Mirror(function()
			v:Box(vec(0.5, 0.42, 0.5), h * at(0.24, -0.26, -0.86), s)
			for index = 0, 1 do
				v:Box(vec(1.0, 0.06, 0.06), h * at(0.85, -0.2 - index * 0.16, -0.98) * rot(0, -18, 8 - index * 16), look.Light)
			end
		end)
		v:Box(vec(0.3, 0.2, 0.16), h * at(0, -0.02, -1.08), if hare then a else INK)
		v:Box(vec(0.62, 0.16, 0.4), h * at(0, -0.56, -0.8), if hare then s else MOUTH)
		v.Keep = true
		v:Mirror(function()
			if hare then
				v:Box(vec(0.18, 0.32, 0.12), h * at(0.1, -0.56, -1.05), BONE)
			else
				v:Spike(h * at(0.28, -0.42, -1.04) * rot(180, 0, 0), 0.36, 0.16, BONE)
			end
		end)
		v.Keep = false
		v:Box(vec(0.6, 0.2, 0.5), h * at(0, -0.7, -0.72), s)
	elseif hoof then
		for index = 0, 3 do
			local width = 1.05 - index * 0.13
			v:Box(vec(width, 0.7 - index * 0.06, 0.45), h * at(0, -0.12 - index * 0.13, -0.8 - index * 0.36), if index > 2 then s elseif index % 2 == 0 then p else shade(p, -0.08))
			v:Box(vec(width * 0.4, 0.14, 0.46), h * at(0, 0.26 - index * 0.15, -0.8 - index * 0.36), s)
		end
		v:Mirror(function()
			v:Box(vec(0.13, 0.16, 0.12), h * at(0.18, -0.42, -2.12), INK)
		end)
		v:Box(vec(0.5, 0.16, 0.7), h * at(0, -0.84, -1.6), shade(s, -0.2))
	else
		v:Box(vec(1.0, 0.5, 1.15), h * at(0, -0.16, -1.15), s)
		v:Box(vec(0.66, 0.3, 1.2), h * at(0, 0.12, -1.08) * rot(6, 0, 0), p)
		v:Box(vec(0.42, 0.26, 0.2), h * at(0, 0.02, -1.74), INK)
		v:Box(vec(0.8, 0.2, 0.95), h * at(0, -0.48, -1.1), MOUTH)
		v:Box(vec(0.86, 0.2, 1.0), h * at(0, -0.7, -1.02) * rot(-13, 0, 0), s)
		v.Keep = true
		v:Mirror(function()
			for index = 0, 2 do
				v:Spike(h * at(0.38, -0.36, -1.6 + index * 0.32) * rot(180, 0, 0), if index == 0 then 0.42 else 0.22, 0.16, BONE)
			end
			v:Spike(h * at(0.28, -0.72, -1.42), 0.28, 0.13, BONE)
		end)
		v.Keep = false
	end
	eyes(v, h * at(0, 0.18, -0.78), 0.54, if hare or cat then 0.5 else 0.42, look, look.Dark)
	-- Backenfell in drei Lagen
	v:Mirror(function()
		for index = 0, 5 do
			v:Feather(h * at(0.85, 0.2 - index * 0.17, 0.25 - index * 0.1) * rot(0, 24, -(74 + index * 13)), 0.85 - index * 0.05, 0.34, if index % 2 == 0 then s else p, look.Light)
		end
	end)
	if look.F.Ears == "Long" then
		v:Mirror(function()
			v:Path({ vec(0.5, y + 0.6, z + 0.2), vec(0.8, y + 1.7, z + 0.3), vec(1.0, y + 2.3, z + 0.7), vec(1.55, y + 2.5, z + 1.1) }, 6, function(frame, t, _, length)
				local width = 0.34 + math.sin(t * math.pi) * 0.4
				v:Box(vec(width, length * 1.2, 0.26), frame, if t > 0.8 then look.Dark else p)
				v:Box(vec(width * 0.55, length * 1.1, 0.1), frame * at(0, 0, -0.14), a, look.Tier >= 2)
			end)
		end)
	elseif look.F.Ears == "Pointy" then
		v:Mirror(function()
			local ear = h * at(0.6, 0.6, 0.15) * rot(8, 0, -14)
			for index = 0, 3 do
				local width = 0.74 - index * 0.17
				v:Box(vec(width, 0.34, 0.4 - index * 0.06), ear * at(0, 0.15 + index * 0.31, 0), if index == 3 then look.Dark else p)
				if index < 3 then
					v:Box(vec(width * 0.52, 0.32, 0.1), ear * at(0, 0.14 + index * 0.3, -0.2), a, look.Glow)
				end
			end
			v:Feather(ear * at(0.32, 0.1, 0) * rot(0, 0, -22), 0.8, 0.24, s, look.Light)
		end)
	end
	-- Stirnzeichen und Stirnkamm
	if look.Tier >= 3 or look.F.Marks then
		gem(v, h * at(0, 0.5, -0.8) * rot(-12, 0, 0), 0.4, metal, a)
	end
	for index = 0, 4 do
		v:Spike(h * at(0, 0.8, -0.35 + index * 0.32) * rot(28 + index * 9, 0, 0), 0.5 + math.sin(index * 0.8) * 0.35, 0.3, if index % 2 == 0 then a else s, shade(a, 0.4), look.Glow)
	end
	if look.F.Antlers then
		v:Mirror(function()
			local base = { vec(0.55, y + 0.6, z + 0.2), vec(1.5, y + 1.3, z + 0.8), vec(1.5, y + 3.0, z + 0.7), vec(2.4, y + 3.5, z) }
			v:Path(base, 10, function(frame, t, _, length)
				local width = 0.32 - t * 0.14
				v:Box(vec(width, length * 1.25, width), frame, shade(rgb(130, 85, 50):Lerp(s, t * 0.5), 0))
			end)
			for index = 1, 4 do
				local spot = Sculpt.Bezier(base, index * 0.23)
				v:Spike(CFrame.new(spot) * rot(-20, 0, if index % 2 == 0 then 30 else -55), 1.1 - index * 0.08, 0.24, rgb(150, 100, 60), a, true)
				v:Box(Vector3.one * 0.24, CFrame.new(spot + vec(0, 0.2, 0)) * rot(30, 45, 0), a, true)
			end
			v:Spike(CFrame.new(base[4]) * rot(-20, 0, 10), 0.7, 0.2, a, shade(a, 0.5), true)
		end)
	end
	if look.F.Horns then
		v:Mirror(function()
			v:Path({ vec(0.6, y + 0.6, z), vec(1.7, y + 0.8, z + 0.4), vec(2.0, y + 2.0, z - 0.2), vec(1.3, y + 2.6, z - 0.9) }, 9, function(frame, t, index, length)
				local width = 0.52 * (1 - t * 0.8)
				v:Box(vec(width, length * 1.2, width), frame, if t > 0.75 then a elseif index % 3 == 0 then shade(INK, 0.3) else shade(INK, 0.1), t > 0.75)
			end)
		end)
	end
	if look.F.Horn then
		for index = 0, 6 do
			local width = 0.42 - index * 0.055
			v:Box(vec(width, 0.32, width), h * at(0, 0.85, -0.5) * rot(-32, 0, 0) * at(0, index * 0.29, 0) * rot(0, index * 24, 0), if index % 2 == 0 then a else rgb(255, 235, 150), true)
		end
	end
	if look.F.Cap then
		for layer = 0, 5 do
			local r = 1.9 * math.sqrt(1 - (layer / 6.2) ^ 2)
			for _, turn in { 0, 45 } do
				v:Box(vec(r * 1.7, 0.24, r * 1.7), h * at(0, 0.85 + layer * 0.22, 0.15) * rot(-6, turn, 0), shade(a, layer * 0.05 - 0.05))
			end
		end
		for index = 0, 9 do
			local turn, down = index * 137.5, 25 + index % 3 * 22
			v:Box(vec(0.42, 0.14, 0.42), h * at(0, 0.75, 0.15) * rot(0, turn, 0) * rot(-down, 0, 0) * at(0, 1.72 - down * 0.0015, 0), BONE)
		end
		for index = 0, 15 do
			v:Box(vec(0.09, 0.12, 0.95), h * at(0, 0.7, 0.15) * rot(-6, index * 22.5, 0) * at(0, 0, -1.1), shade(a, 0.65), index % 2 == 0)
		end
	end
	v:Group()
end

local function quad(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	local lift = if look.F.Tall then 0.7 else 0
	local armor = if look.Tier >= 5 then rgb(255, 200, 70) elseif look.Tier >= 3 then shade(look.Dark, 0.1) else look.Dark
	local body = 2.35 + lift
	-- Rumpf: tiefe Brust, schmale Taille, runde Hüfte
	v:Path({ vec(0, body + 0.25, -1.25), vec(0, body + 0.05, -0.2), vec(0, body + 0.25, 0.8), vec(0, body + 0.05, 1.65) }, 8, function(frame, t, index, length)
		local width = 1.35 + math.cos((t - 0.22) * math.pi * 2.1) * 0.3
		v:Box(vec(width, length * 1.3, width * 1.12), frame, if index % 2 == 0 then p else shade(p, -0.1))
		v:Box(vec(width * 1.2, length * 1.25, width * 0.78), frame, if index % 2 == 0 then shade(p, -0.06) else p)
		v:Box(vec(width * 0.7, length * 0.9, 0.2), frame * at(0, 0, width * 0.55), if index % 2 == 0 then s else shade(s, -0.14))
	end)
	-- Brustfell: überlappende Lagen
	for row = 0, 3 do
		for column = 0, 3 - row % 2 do
			local x = (column - (3 - row % 2) / 2) * 0.42
			v:Feather(at(x, body + 0.85 - row * 0.36, -1.42 - row * 0.05) * rot(180 - 14, 0, x * 14), 0.72, 0.42, if row % 2 == 0 then s else shade(s, -0.12), if row == 3 then a else look.Light, row == 3 and look.Glow)
		end
	end
	-- Fell an den Flanken in dichten, nach hinten gerichteten Lagen
	v:Mirror(function()
		for row = 0, 3 do
			for column = 0, 6 do
				local z = -1.05 + column * 0.4 + row % 2 * 0.2
				local bulge = 0.8 + math.cos((column / 6 - 0.2) * math.pi * 2.1) * 0.16
				v:Feather(at(bulge - row * 0.03, body + 0.72 - row * 0.4, z) * rot(0, 0, -7) * rot(112 + row * 7, 0, 0) * rot(0, 90, 0), 0.78 + noise(row, column) * 0.22, 0.42, shade(p, (row - 1) * -0.1 + noise(column, row) * 0.1), if row == 3 then s else shade(p, 0.28))
			end
		end
		if look.F.Marks then
			for index = 0, 3 do
				v:Box(vec(0.08, 0.85, 0.15), at(1.08 - (if index > 1 then 0.1 else 0), body + 0.15, -0.95 + index * 0.6) * rot(26, 0, 0), a, true)
				v:Box(vec(0.08, 0.15, 0.42), at(1.08 - (if index > 1 then 0.1 else 0), body + 0.5, -0.65 + index * 0.6), a, true)
			end
		end
	end)
	-- Beine mit Schulterplatte, Manschette und Krallen
	for _, info in { { "LegFL", -0.78, -0.85, 1 }, { "LegFR", 0.78, -0.85, 1 }, { "LegBL", -0.74, 1.15, 0 }, { "LegBR", 0.74, 1.15, 0 } } :: { { any } } do
		local x, z, front = info[2], info[3], info[4] == 1
		local side = if x < 0 then -1 else 1
		v:Group(info[1], at(x, 1.7 + lift, z))
		v:Box(vec(0.72, 1.2, if front then 0.85 else 1.1), at(x, 1.85 + lift, z) * rot(if front then 8 else -14, 0, 0), p)
		v:Box(vec(0.84, 0.7, if front then 0.7 else 0.9), at(x, 1.95 + lift, z), shade(p, 0.1))
		v:Box(vec(0.5, 1.25 + lift, 0.52), at(x, 0.95 + lift / 2, z + (if front then 0 else 0.16)), shade(p, -0.14))
		for index = 0, 2 do -- Fell am Oberschenkel
			v:Feather(at(x + side * 0.44, 2.25 + lift, z - 0.28 + index * 0.28) * rot(168, 0, side * 7) * rot(0, 90, 0), 1.15 - math.abs(index - 1) * 0.15, 0.36, if index == 1 then shade(p, 0.16) else p, s)
		end
		ruff(v, at(x, 1.35 + lift * 0.5, z), 0.36, 0.36, 7, 0.55, s, look.Light, 20)
		v:Box(vec(0.68, 0.3, 0.68), at(x, 0.62, z), armor)
		v:Box(vec(0.72, 0.09, 0.72), at(x, 0.62, z), a, look.Tier >= 3)
		v:Box(vec(0.86, 0.4, 1.0), at(x, 0.22, z - 0.12), if look.Tier >= 3 then look.Dark else s)
		if look.F.Tall then -- Huf mit Spalt
			v:Box(vec(0.1, 0.42, 0.3), at(x, 0.22, z - 0.52), INK)
		else
			claws(v, x, z - 0.56, 0.86, look.Dark)
		end
		if look.Tier >= 3 then
			local plate = at(x + side * 0.42, 2.05 + lift, z) * rot(0, side * -90, 0)
			gem(v, plate, if front then 0.62 else 0.46, armor, a)
			v:Spike(at(x + side * 0.4, 2.35 + lift, z + 0.1) * rot(20, 0, side * -42), 0.8, 0.34, armor, a, look.Glow)
		end
	end
	v:Group()
	-- Rückenkamm
	if not look.F.Shell and not look.F.Hump then
		for index = 0, 5 do
			v:Spike(at(0, body + 0.8, -0.7 + index * 0.45) * rot(38, 0, 0), 0.45 + look.Tier * 0.09, 0.3, if look.Tier >= 3 then a else look.Dark, if look.Tier >= 3 then shade(a, 0.4) else s, look.Glow)
		end
	end
	if look.F.Hump then
		for _, z in { -0.25, 0.95 } do
			for layer = 0, 3 do
				v:Box(vec(1.4 - layer * 0.28, 0.32, 1.05 - layer * 0.2), at(0, body + 0.95 + layer * 0.28, z), if layer == 3 then look.Dark else p)
			end
		end
		-- Satteldecke mit Troddeln
		v:Box(vec(1.95, 0.14, 0.75), at(0, body + 0.86, 0.35), a)
		v:Mirror(function()
			v:Box(vec(0.12, 1.1, 0.8), at(1.08, body + 0.35, 0.35), a)
			v:Box(vec(0.14, 0.2, 0.82), at(1.1, body + 0.1, 0.35), rgb(255, 205, 80))
			for index = -1, 1 do
				v:Spike(at(1.1, body - 0.2, 0.35 + index * 0.26) * rot(180, 0, 0), 0.4, 0.2, rgb(255, 205, 80), rgb(235, 70, 60))
			end
		end)
	end
	if look.F.Shell then
		for layer = 0, 5 do
			local r = 1.95 * math.sqrt(1 - (layer / 6.4) ^ 2)
			for _, turn in { 0, 30, 60 } do
				v:Box(vec(r * 1.45, 0.25, r * 1.75), at(0, body + 0.35 + layer * 0.24, 0.2) * rot(0, turn, 0), if layer == 0 then s else shade(a, layer * 0.05 - 0.1))
			end
		end
		for index = 0, 12 do -- Schildplatten mit Stacheln
			local down = if index == 0 then 0 elseif index < 6 then 38 else 68
			local spot = at(0, body + 0.3, 0.2) * rot(0, index * 72 + (if index > 5 then 36 else 0), 0) * rot(-down, 0, 0) * at(0, 1.62 + down * 0.0035, 0)
			v:Box(vec(0.75, 0.2, 0.75), spot * rot(0, 45, 0), shade(p, -0.25))
			v:Box(vec(0.5, 0.24, 0.5), spot * rot(0, 45, 0), shade(p, 0.15))
			v:Spike(spot * at(0, 0.1, 0), 0.5, 0.28, s, BONE)
		end
	end
	if look.F.Crystals then
		local spots = {}
		for index = 0, 4 do
			table.insert(spots, at((index % 2 - 0.5) * 0.9, body + 0.75, -0.6 + index * 0.45) * rot(20 + index * 5, 0, (index % 2 - 0.5) * -50))
		end
		crystals(v, spots, 0.95, a)
	end
	-- Hals und Mähne
	local headY, headZ = 3.75 + lift * 1.7, -2.0
	v:Path({ vec(0, body + 0.35, -0.85), vec(0, headY - 0.5, headZ + 0.75) }, 3, function(frame, _, index, length)
		v:Box(vec(1.15 - index * 0.05, length * 1.4, 1.1), frame, shade(p, index % 2 * -0.1))
	end)
	if look.F.Mane then
		for layer = 0, 2 do
			local frame = at(0, headY - 0.1, headZ + 0.95 - layer * 0.2)
			local count = 15
			for index = 0, count - 1 do
				local angle = index / count * 360 + layer * 12
				local tone = if layer == 2 then s elseif layer == 1 then shade(p, -0.2) else look.Dark
				v:Feather(frame * rot(0, 0, angle) * at(0, 0.55, 0) * rot(20 - layer * 14, 0, 0), 1.75 - layer * 0.35, 0.52, tone, if layer == 0 then a else shade(tone, 0.25), layer == 0 and look.Glow)
			end
		end
	else
		ruff(v, at(0, headY - 0.75, headZ + 0.75) * rot(-28, 0, 0), 0.72, 0.68, 13, 0.95, s, look.Light, 24)
	end
	quadHead(v, look, headY, headZ)
	quadTail(v, look)
end

------------------------------------------------------------------- Drachen

-- Kopf mit aufgerissenem Maul; `frame` sitzt am Halsende und blickt nach -Z
local function dragonHead(v: S, frame: CFrame, look: Look, k: number)
	local p, s, a = look.P, look.S, look.A
	local function box(x: number, y: number, z: number, frameOffset: CFrame, color: Color3, neon: boolean?)
		v:Box(vec(x, y, z) * k, frame * CFrame.new(frameOffset.Position * k) * frameOffset.Rotation, color, neon)
	end
	local function spike(offset: CFrame, length: number, width: number, color: Color3, tip: Color3?, neon: boolean?)
		v:Spike(frame * CFrame.new(offset.Position * k) * offset.Rotation, length * k, width * k, color, tip, neon)
	end
	box(1.5, 0.95, 1.5, at(0, 0.1, 0), p)
	box(1.75, 0.6, 1.1, at(0, 0.1, 0.05), look.Dark)
	box(1.15, 0.25, 1.3, at(0, 0.62, -0.1), shade(p, 0.14))
	-- Oberkiefer mit Panzerplatten
	box(1.15, 0.5, 1.35, at(0, 0.02, -1.25), p)
	box(0.95, 0.28, 1.0, at(0, 0.3, -1.2) * rot(-6, 0, 0), look.Dark)
	box(0.55, 0.22, 0.9, at(0, 0.46, -1.0) * rot(-10, 0, 0), shade(p, 0.2))
	box(1.2, 0.36, 0.4, at(0, 0.12, -1.85), look.Dark)
	-- Rachen und Unterkiefer
	box(0.95, 0.4, 1.4, at(0, -0.36, -0.95) * rot(9, 0, 0), a, true)
	box(1.05, 0.26, 1.55, at(0, -0.66, -0.95) * rot(16, 0, 0), p)
	box(0.8, 0.2, 1.3, at(0, -0.82, -0.9) * rot(16, 0, 0), s)
	for _, side in { -1, 1 } do
		for index = 0, 4 do
			local long = if index == 1 then 0.46 else 0.26
			spike(at(side * (0.5 - (if index == 0 then 0.12 else 0)), -0.2, -1.92 + index * 0.33) * rot(180, 0, 0), long, 0.17, BONE)
			if index < 4 then
				spike(at(side * 0.42, -0.72 + (index - 3) * 0.09 + 0.18, -1.68 + index * 0.33), if index == 0 then 0.42 else 0.22, 0.15, BONE)
			end
		end
		box(0.16, 0.12, 0.2, at(side * 0.32, 0.34, -1.95), a, true)
		-- Hörner in zwei Paaren
		for index = 0, 5 do
			local width = 0.42 * (1 - index / 6.5)
			box(width, 0.42, width, at(side * (0.52 + index * 0.13), 0.65 + index * 0.24 + index * index * 0.012, 0.45 + index * 0.3 - index * index * 0.02) * rot(48 - index * 6, 0, side * -18), if index > 3 then a elseif index % 2 == 0 then look.Dark else shade(look.Dark, 0.15), index > 3)
		end
		-- Wangenstacheln
		for index = 0, 3 do
			spike(at(side * 0.78, 0.42 - index * 0.3, 0.3 + index * 0.06) * rot(74, 0, side * -(28 + index * 14)), 0.95 - index * 0.12, 0.3, if index % 2 == 0 then s else look.Dark, a, look.Glow)
		end
		box(0.6, 0.24, 0.8, at(side * 0.58, 0.56, -0.42) * rot(14, side * 10, side * 16), look.Dark)
	end
	-- Augen an den Seiten der Stirn
	v.Keep = true
	for _, side in { -1, 1 } do
		box(0.14, 0.34, 0.52, at(side * 0.78, 0.26, -0.42), INK)
		box(0.16, 0.22, 0.4, at(side * 0.8, 0.26, -0.44), a, true)
		box(0.42, 0.22, 0.12, at(side * 0.42, 0.34, -0.79) * rot(0, 0, side * 14), a, true)
	end
	v.Keep = false
	for index = 0, 3 do
		spike(at(0, 0.7, -0.45 + index * 0.35) * rot(30 + index * 12, 0, 0), 0.75 + index * 0.1, 0.32, a, shade(a, 0.45), look.Glow)
	end
end

-- Hals entlang einer Kurve: Bauchplatten vorn, Schuppen seitlich, Stacheln hinten
local function neck(v: S, points: { Vector3 }, count: number, thick: number, thin: number, look: Look)
	v:Path(points, count, function(frame, t, index, length)
		local width = thick + (thin - thick) * t
		v:Box(vec(width, length * 1.25, width * 0.95), frame, if index % 2 == 0 then look.P else shade(look.P, -0.12))
		v:Box(vec(width * 0.74, length * 0.92, 0.2), frame * at(0, 0, -width * 0.52), if index % 2 == 0 then look.S else shade(look.S, -0.16))
		v:Box(vec(width * 0.5, length * 0.3, 0.22), frame * at(0, length * 0.2, -width * 0.55), shade(look.S, 0.3))
		if look.Glow and index % 2 == 0 then
			v:Box(vec(width * 0.8, length * 0.14, 0.2), frame * at(0, -length * 0.48, -width * 0.53), look.A, true)
		end
		for _, side in { -1, 1 } do
			v:Box(vec(0.16, length * 0.95, width * 0.5), frame * at(side * width * 0.52, 0, -width * 0.05) * rot(0, 0, side * -10), look.Dark)
			v:Spike(frame * at(side * width * 0.5, 0, width * 0.25) * rot(60, 0, side * -50), width * 0.42, width * 0.26, look.Dark, look.A)
		end
		v:Spike(frame * at(0, 0, width * 0.42) * rot(65, 0, 0), width * 0.62 + 0.1, width * 0.34, look.A, shade(look.A, 0.4), look.Glow)
	end)
end

local function batWing(v: S, look: Look, shoulder: Vector3, k: number)
	v:Group("WingR", CFrame.new(shoulder))
	local wrist = shoulder + vec(2.0, 2.0, 0.5) * k
	v:Path({ shoulder, shoulder + vec(0.9, 1.7, 0.5) * k, wrist }, 5, function(frame, t, index, length)
		local width = (0.52 - t * 0.14) * k
		v:Box(vec(width, length * 1.2, width), frame, if index % 2 == 0 then look.Dark else shade(look.P, -0.1))
		v:Spike(frame * at(0, 0, -width * 0.4) * rot(-50, 0, 0), 0.4 * k, 0.22 * k, look.S, look.A)
	end)
	v:Box(Vector3.one * 0.6 * k, CFrame.new(wrist) * rot(0, 0, 45), look.Dark)
	v:Spike(CFrame.new(wrist) * rot(-10, 0, 8), 1.2 * k, 0.4 * k, look.Dark, look.A, look.Glow)
	-- Flughaut: Strahlen vom Handgelenk, Hinterkante gebogt
	v:Fan(CFrame.new(wrist) * rot(0, 12, 0), 52, 208, 20, function(t)
		return (3.5 - 0.6 * t + math.sin(t * math.pi) * 0.25) * k
	end, shade(look.S, -0.25):Lerp(look.P, 0.35), look.S, look.Dark, look.A, 5, look.Glow)
	-- Haut zwischen Arm und Körper
	for index = 0, 5 do
		local t = index / 5
		local top = shoulder:Lerp(wrist, t) + vec(0, 0.2, 0.1)
		local long = (1.4 + t * 1.5) * k
		v:Box(vec(0.44 * k, long, 0.09), CFrame.new(top - vec(0, long / 2, -0.05)), shade(look.S, -0.2 - (index % 2) * 0.08))
	end
	v:MirrorGroup("WingL")
	v:Group()
end

local function dragon(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	local heads = look.F.Heads or 1
	-- Rumpf aufrecht, breite Brust
	v:Path({ vec(0, 1.5, 1.7), vec(0, 2.1, 0.9), vec(0, 2.9, 0.1), vec(0, 3.6, -0.5) }, 6, function(frame, t, index, length)
		local width = 1.75 + math.sin(t * math.pi) * 0.65
		v:Box(vec(width, length * 1.3, width * 0.85), frame, if index % 2 == 0 then p else shade(p, -0.1))
		v:Box(vec(width * 0.8, length * 1.2, width), frame, shade(p, 0.06))
	end)
	for index = 0, 5 do -- Brustplatten
		local width = 1.5 - math.abs(index - 3) * 0.14
		v:Box(vec(width, 0.46, 0.3), at(0, 1.25 + index * 0.42, -0.7 - math.sin(index / 5 * math.pi) * 0.3) * rot(-8 + index * 5, 0, 0), if index % 2 == 0 then s else shade(s, -0.16))
		if look.Glow then
			v:Box(vec(width * 1.06, 0.08, 0.26), at(0, 1.03 + index * 0.42, -0.72 - math.sin(index / 5 * math.pi) * 0.3), a, true)
		end
	end
	v:Mirror(function() -- Schuppen in versetzten Reihen
		for row = 0, 3 do
			for column = 0, 3 do
				v:Spike(at(1.08 - row * 0.05, 2.9 - row * 0.46, -0.5 + column * 0.5 + row % 2 * 0.25) * rot(130, 0, -14), 0.62, 0.42, if (row + column) % 2 == 0 then look.Dark else shade(p, 0.12), if row == 0 then a else s)
			end
		end
	end)
	for index = 0, 4 do
		v:Spike(at(0, 3.45 - index * 0.38, 0.65 + index * 0.42) * rot(52, 0, 0), 1.0 - index * 0.08, 0.42, a, shade(a, 0.4), look.Glow)
	end
	for _, info in { { "LegFL", -1.15, -0.75, 1 }, { "LegFR", 1.15, -0.75, 1 }, { "LegBL", -1.2, 1.2, 0 }, { "LegBR", 1.2, 1.2, 0 } } :: { { any } } do
		local x, z, front = info[2], info[3], info[4] == 1
		local side = if x < 0 then -1 else 1
		v:Group(info[1], at(x, 2.1, z))
		v:Box(vec(1.0, if front then 1.4 else 1.5, if front then 1.0 else 1.6), at(x, if front then 1.95 else 1.5, z), p)
		v:Box(vec(1.12, 0.62, if front then 1.12 else 1.3), at(x + side * 0.06, 2.3, z), look.Dark)
		v:Box(vec(0.78, 1.0, 0.8), at(x, 0.85, z), shade(p, -0.12))
		v:Box(vec(0.92, 0.34, 0.94), at(x, 1.15, z), look.Dark)
		v:Box(vec(0.96, 0.1, 0.98), at(x, 1.15, z), a, look.Tier >= 5)
		v:Box(vec(1.05, 0.42, 1.25), at(x, 0.22, z - 0.18), look.Dark)
		v:Box(vec(0.8, 0.16, 0.9), at(x, 0.5, z - 0.2), p)
		claws(v, x, z - 0.72, 1.1, s)
		for index = 0, 2 do
			v:Spike(at(x + side * 0.5, 2.55 - index * 0.35, z + 0.1 + index * 0.1) * rot(18, 0, side * -(35 + index * 18)), 0.8 - index * 0.16, 0.34, if index == 1 then s else look.Dark, a, look.Glow)
		end
	end
	v:Group()
	if look.F.Crystals then
		crystals(v, { at(0.7, 3.5, 0.3) * rot(20, 0, -35), at(-0.7, 3.5, 0.3) * rot(20, 0, 35), at(0.8, 2.7, 1.2) * rot(35, 0, -40), at(-0.8, 2.7, 1.2) * rot(35, 0, 40), at(0, 3.0, 1.1) * rot(40, 0, 0) }, 1.15, a)
	end
	if look.Tier >= 6 then
		gem(v, at(0, 3.0, -1.35) * rot(-10, 0, 0), 0.8, rgb(255, 200, 70), a)
	end
	-- Hälse und Köpfe
	local ends: { Vector3 } = if heads == 1 then { vec(0, 6.0, -1.9) } elseif heads == 2 then { vec(-1.25, 5.9, -1.8), vec(1.25, 5.9, -1.8) } else { vec(0, 6.7, -1.5), vec(-2.3, 5.2, -2.1), vec(2.3, 5.2, -2.1) }
	for index, top in ends do
		local x = top.X
		neck(v, { vec(x * 0.25, 3.3, -0.4), vec(x * 0.8, 4.0, -1.9), vec(x * 0.95, top.Y - 0.9, -0.4), top + vec(0, -0.1, 0.55) }, 8, 1.3, 0.95, look)
		v:Group(if index == 1 then "Head" else `Head{index}`, CFrame.new(top + vec(0, -0.2, 0.5)))
		dragonHead(v, CFrame.new(top) * rot(-6, x * -11, x * -3), look, if heads == 3 and index > 1 then 0.86 else 1)
		if look.F.Crown and index == 1 then
			for prong = 0, 6 do
				v:Spike(CFrame.new(top + vec(0, 1.5, 0.1)) * rot(0, prong / 7 * 360, 0) * at(0, 0, -0.75) * rot(-14, 0, 0), if prong % 2 == 0 then 1.1 else 0.7, 0.3, rgb(255, 205, 80), a, true)
			end
			v:Dots(CFrame.new(top + vec(0, 1.5, 0.1)), 0.78, 20, 0.22, rgb(255, 205, 80), true)
		end
		v:Group()
	end
	batWing(v, look, vec(0.85, 3.5, 0.35), if look.Tier >= 7 then 1.12 else 1)
	-- Schwanz schwingt nach vorn herum und endet in einer Klinge
	v:Group("Tail", at(0, 1.5, 1.8))
	tail(v, { vec(0, 1.5, 1.7), vec(0, 0.6, 3.6), vec(1.6, 0.3, 4.4), vec(3.0, 0.5, 3.0), vec(2.9, 1.0, 1.6) }, 13, 1.35, 0.36, function(index)
		return if index % 2 == 0 then p else shade(p, -0.16)
	end, a, look.Glow, nil)
	for index = 0, 2 do
		v:Spike(at(2.85, 0.95, 1.8) * rot(-68, (index - 1) * 34, 0), 1.25 - math.abs(index - 1) * 0.35, 0.42, a, shade(a, 0.45), look.Glow)
	end
	v:Group()
end

------------------------------------------------------------------- Schlangendrache

local function serpent(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	-- zwei Windungen am Boden, die sich nach oben zusammenziehen
	local last = vec(0, 0, 0)
	for index = 0, 44 do
		local t = index / 44
		local angle = 2.9 + t * math.pi * 4.15
		local r = 2.95 - t * 1.75
		local width = 0.3 + math.min(1, t * 3.2) * 0.8
		local spot = vec(math.sin(angle) * r, 0.5 + t * t * 2.3 + math.sin(angle * 2) * 0.16 * (1 - t), -math.cos(angle) * r + 0.45)
		if index > 0 then
			local frame = along((spot + last) / 2, spot - last)
			local out = vec(math.sin(angle), 0, -math.cos(angle))
			local face = CFrame.lookAt((spot + last) / 2, (spot + last) / 2 + out)
			local length = (spot - last).Magnitude
			v:Box(vec(length * 1.35, width, width * 0.72), face, if index % 2 == 0 then p else shade(p, -0.14))
			v:Box(vec(length * 1.32, width * 0.72, width), face, if index % 2 == 0 then shade(p, 0.08) else shade(p, -0.08))
			v:Box(vec(length * 1.3, width * 0.24, width * 0.8), face * at(0, -width * 0.42, 0), if index % 2 == 0 then s else shade(s, -0.15))
			v:Box(vec(length * 0.7, width * 0.5, 0.16), face * at(0, width * 0.1, -width * 0.52) * rot(0, 0, 45), look.Dark)
			if index % 2 == 0 then
				v:Spike(face * at(0, width * 0.42, -width * 0.2) * rot(-28, 0, 0), 0.35 + width * 0.42, width * 0.36, a, shade(a, 0.45), look.Glow)
			end
			if index == 1 then
				for fin = 0, 4 do
					v:Spike(frame * rot(180, 0, (fin - 2) * 26), 1.3 - math.abs(fin - 2) * 0.25, 0.32, s, a, look.Glow)
				end
			end
		end
		last = spot
	end
	neck(v, { last, last:Lerp(vec(0, 3.6, 0.6), 0.6), vec(0, 3.8, -1.0), vec(0, 5.0, 0.2), vec(0, 5.9, -0.9) }, 11, 1.25, 0.95, look)
	if look.Tier >= 5 then
		gem(v, at(0, 3.5, -1.0) * rot(12, 0, 0), 0.8, rgb(255, 200, 70), a)
	end
	-- Kragen: zwei Fächer hinter dem Kopf
	v:Group("WingR", at(0.3, 4.9, 0.1))
	v:Fan(at(0.3, 4.9, 0.15) * rot(0, 16, 0), 14, 150, 18, function(t)
		return 2.7 + math.sin(t * math.pi) * 0.7
	end, look.Dark:Lerp(p, 0.5), s, look.Dark, a, 3, look.Glow)
	v:MirrorGroup("WingL")
	-- kleine schwebende Flossenarme
	v:Group("ArmR", at(0.8, 3.0, -0.4))
	v:Path({ vec(0.6, 3.0, -0.4), vec(1.5, 2.9, -0.6), vec(1.8, 2.5, -1.5) }, 4, function(frame, t, _, length)
		v:Box(vec(0.44 - t * 0.12, length * 1.25, 0.44 - t * 0.12), frame, if t > 0.6 then look.Dark else p)
	end)
	for index = -1, 1 do
		v:Spike(at(1.8 + index * 0.16, 2.45, -1.5) * rot(-118, index * -16, 0), 0.6, 0.2, s, BONE)
		v:Feather(at(1.5, 2.9, -0.5) * rot(38, 0, -70 + index * 24), 1.3, 0.38, s, a, look.Glow)
	end
	v:MirrorGroup("ArmL")
	v:Group("Head", at(0, 5.8, -0.7))
	dragonHead(v, at(0, 6.1, -1.3) * rot(-8, 0, 0), look, 1.05)
	v:Mirror(function() -- lange Bartfäden
		v:Path({ vec(0.6, 6.0, -3.0), vec(1.6, 6.4, -3.6), vec(2.4, 5.4, -3.2), vec(3.0, 5.9, -2.6) }, 9, function(frame, t, _, length)
			v:Box(vec(0.15, length * 1.2, 0.15), frame, if t > 0.6 then a else s, t > 0.6 and look.Glow)
		end)
	end)
	v:Group()
end

------------------------------------------------------------------- Vögel

local function featherWing(v: S, look: Look, shoulder: Vector3, k: number)
	local p, s, a = look.P, look.S, look.A
	v:Group("WingR", CFrame.new(shoulder))
	local arm = { shoulder, shoulder + vec(1.3, -0.1, 0.35) * k, shoulder + vec(2.0, 1.5, 0.4) * k, shoulder + vec(3.0, 2.7, 0.1) * k }
	-- drei Lagen: lange Schwungfedern hinten, zwei kürzere davor
	for layer = 0, 2 do
		local count = 15 - layer * 2
		for index = 0, count - 1 do
			local t = index / (count - 1)
			local spot = Sculpt.Bezier(arm, 0.1 + t * 0.9)
			local angle = 172 - t * 150 + layer * 3
			local long = ((if layer == 0 then 1.9 + t * 1.5 elseif layer == 1 then 1.35 + t * 0.75 else 0.85 + t * 0.3) + noise(index, layer) * 0.16) * k
			local color = if layer == 0 then shade(p, -0.32) elseif layer == 1 then p else s
			v:Feather(CFrame.new(spot + vec(0, 0, 0.22 - layer * 0.2)) * rot(0, 0, -angle) * rot(0, 14, 0), long, (0.46 - layer * 0.03) * k, if index % 2 == 0 then color else shade(color, 0.13), if layer == 0 then a else shade(color, 0.35), layer == 0 and look.Glow)
		end
	end
	v:Path(arm, 8, function(frame, t, index, length)
		local width = (0.62 - t * 0.26) * k
		v:Box(vec(width, length * 1.25, width), frame * at(0, 0, -0.18), if index % 2 == 0 then s else shade(s, -0.12))
		if index % 2 == 0 then
			v:Spike(CFrame.new(frame.Position) * rot(-34, 0, 24 - t * 40), 0.62 * k, 0.26 * k, look.Dark, a, look.Glow)
		end
	end)
	v:MirrorGroup("WingL")
	v:Group()
end

local function bird(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	local gold = if look.Tier >= 6 then rgb(255, 196, 60) else look.Dark
	-- Rumpf mit dachziegelartigen Federn
	v:Path({ vec(0, 1.5, 0.45), vec(0, 2.6, 0.15), vec(0, 3.9, -0.2) }, 5, function(frame, t, _, length)
		local width = 1.05 + math.sin(t * math.pi * 0.85) * 0.75
		v:Box(vec(width, length * 1.3, width * 0.9), frame, shade(p, -0.1))
	end)
	for row = 0, 6 do
		local y = 4.0 - row * 0.36
		local width = 0.55 + math.sin((row + 1.5) / 8.5 * math.pi) * 0.45
		ruff(v, at(0, y, -0.2 + row * 0.09), width, width * 0.92, 12, 0.62, if row < 2 then s elseif row % 2 == 0 then p else shade(p, 0.16), if row < 2 then look.Light else shade(p, 0.35), 13)
	end
	-- Amulett mit herabhängenden Splittern
	gem(v, at(0, 3.0, -1.2) * rot(4, 0, 0), 0.95, gold, a)
	gem(v, at(0, 2.05, -1.12) * rot(-6, 0, 0), 0.5, gold, a)
	v:Mirror(function()
		v:Path({ vec(0.35, 3.3, -1.16), vec(0.85, 3.5, -0.9), vec(1.0, 4.0, -0.3) }, 5, function(frame, _, index, length)
			v:Box(vec(0.15, length * 1.1, 0.15), frame, if index % 2 == 0 then shade(gold, 0.3) else gold)
		end)
		-- Beine und Fänge
		ruff(v, at(0.5, 1.7, 0.15), 0.36, 0.36, 8, 0.75, s, look.Light, 14)
		v:Box(vec(0.26, 0.9, 0.26), at(0.5, 0.65, 0.15), gold)
		v:Box(vec(0.4, 0.18, 0.4), at(0.5, 0.95, 0.15), shade(gold, 0.3))
		v:Box(vec(0.5, 0.24, 0.5), at(0.5, 0.2, 0.05), shade(gold, -0.2))
		for toe = -1, 1 do
			v:Spike(at(0.5 + toe * 0.16, 0.2, -0.1) * rot(-100, toe * -26, 0), 0.7, 0.22, gold, INK)
		end
		v:Spike(at(0.5, 0.2, 0.2) * rot(105, 0, 0), 0.45, 0.2, gold, INK)
	end)
	-- Kopf
	v:Group("Head", at(0, 4.2, -0.3))
	local h = at(0, 4.95, -0.5)
	ruff(v, at(0, 4.5, -0.35), 0.62, 0.6, 12, 0.7, s, look.Light, 24)
	v:Box(vec(1.15, 1.15, 1.15), h, p)
	v:Box(vec(1.28, 0.75, 0.95), h * at(0, 0.02, 0.05), shade(p, -0.1))
	v:Box(vec(0.95, 0.75, 0.2), h * at(0, -0.02, -0.58), s)
	eyes(v, h * at(0, 0.12, -0.68), 0.34, 0.32, look, look.Dark)
	v.Keep = true
	v:Box(vec(0.46, 0.34, 0.6), h * at(0, -0.16, -0.9), rgb(255, 205, 80))
	v:Box(vec(0.3, 0.3, 0.3), h * at(0, -0.24, -1.26), rgb(240, 160, 40))
	v:Spike(h * at(0, -0.3, -1.32) * rot(170, 0, 0), 0.34, 0.2, rgb(200, 115, 25))
	v:Box(vec(0.32, 0.12, 0.4), h * at(0, -0.44, -0.85), rgb(200, 115, 25))
	v.Keep = false
	for index = 0, 6 do -- Federkamm
		v:Feather(h * at(0, 0.45, 0.1 + index * 0.08) * rot(12 + index * 13, 0, 0) * at((index % 2 - 0.5) * 0.24, 0, 0), 1.7 - index * 0.1, 0.36, if index % 2 == 0 then p else s, a, look.Glow)
	end
	v:Mirror(function()
		for index = 0, 3 do
			v:Feather(h * at(0.56, 0.3 - index * 0.16, 0.1) * rot(48, 0, -(36 + index * 20)), 1.15 - index * 0.14, 0.3, if index % 2 == 0 then s else p, a, look.Glow)
		end
	end)
	v:Group()
	featherWing(v, look, vec(0.75, 3.6, 0.15), 1)
	-- Schweif: breiter Fächer nach unten, dahinter lange Zierfedern
	v:Group("Tail", at(0, 1.7, 0.7))
	for layer = 0, 1 do
		local count = 11 - layer * 2
		for index = 0, count - 1 do
			local t = index / (count - 1) * 2 - 1
			v:Feather(at(t * 0.3, 1.9, 0.6 - layer * 0.12) * rot(0, 0, t * 74) * rot(145 + layer * 5, 0, 0), (2.7 - layer * 0.8) - math.abs(t) * 0.45, 0.46, if layer == 0 then shade(p, if index % 2 == 0 then -0.3 else -0.14) elseif index % 2 == 0 then p else s, a, look.Glow and layer == 0)
		end
	end
	for index = -1, 1 do
		v:Path({ vec(index * 0.2, 1.8, 0.8), vec(index * 0.7, 2.0, 2.4), vec(index * 1.6, 0.6, 2.8), vec(index * 2.1, 1.3, 3.9) }, 9, function(frame, t, _, length)
			v:Box(vec(0.26 + math.sin(t * math.pi) * 0.16, length * 1.2, 0.12), frame, p:Lerp(a, t))
		end)
		gem(v, at(index * 2.1, 1.35, 3.95) * rot(-60, 0, 0), 0.62, s, a)
	end
	v:Group()
end

------------------------------------------------------------------- Eulen

local function owl(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	v:Path({ vec(0, 0.7, 0.15), vec(0, 2.0, 0.1), vec(0, 3.3, 0) }, 5, function(frame, t, _, length)
		local width = 1.6 + math.sin(t * math.pi) * 0.5
		v:Box(vec(width, length * 1.3, width * 0.85), frame, shade(p, -0.12))
	end)
	for row = 0, 7 do
		local y = 3.4 - row * 0.36
		local width = 0.86 + math.sin((row + 1) / 9 * math.pi) * 0.28
		ruff(v, at(0, y, 0.05), width, width * 0.86, 14, 0.62, if row % 2 == 0 then p else shade(p, -0.16), if row % 3 == 0 then a else shade(p, 0.3), 12, look.Tier >= 3)
	end
	for row = 0, 4 do -- helle Brust mit Pfeilmuster
		for column = 0, 3 - row % 2 do
			local x = (column - (3 - row % 2) / 2) * 0.38
			v:Feather(at(x, 3.15 - row * 0.4, -1.04 - math.sin(row / 4 * math.pi) * 0.14) * rot(180 - 6, 0, 0), 0.62, 0.38, if (row + column) % 2 == 0 then s else shade(s, -0.18), if row % 2 == 0 then a else look.Dark)
		end
	end
	if look.Tier >= 3 then
		gem(v, at(0, 3.0, -1.25), 0.62, rgb(255, 196, 60), a)
	end
	v:Mirror(function()
		v:Box(vec(0.6, 0.3, 0.7), at(0.5, 0.16, -0.5), rgb(235, 165, 50))
		claws(v, 0.5, -0.82, 0.66, rgb(235, 165, 50))
	end)
	-- Kopf: strahlenförmiger Gesichtsschleier um riesige Augen
	v:Group("Head", at(0, 3.5, 0))
	local h = at(0, 4.45, -0.1)
	v:Box(vec(2.2, 1.5, 1.6), h, p)
	v:Box(vec(2.4, 1.05, 1.3), h, shade(p, -0.12))
	v:Box(vec(1.7, 0.4, 1.4), h * at(0, 0.8, 0), shade(p, 0.12))
	for _, side in { -1, 1 } do
		local eye = h * at(side * 0.56, 0.02, -0.86)
		for index = 0, 13 do
			v:Box(vec(0.2, 0.42, 0.1), eye * rot(0, 0, index * 25.7) * at(0, 0.56, 0), if index % 2 == 0 then s else shade(s, -0.2))
		end
		v:Box(vec(0.8, 0.8, 0.14), eye, look.Dark)
		v:Box(vec(0.8, 0.8, 0.13), eye * rot(0, 0, 45), look.Dark)
		v.Keep = true
		v:Box(vec(0.6, 0.6, 0.18), eye * at(0, 0, -0.03), a, true)
		v:Box(vec(0.6, 0.6, 0.17), eye * at(0, 0, -0.03) * rot(0, 0, 45), a, true)
		v:Box(vec(0.32, 0.4, 0.2), eye * at(-side * 0.04, 0, -0.06), INK)
		v:Box(vec(0.13, 0.13, 0.2), eye * at(side * 0.14, 0.15, -0.09), Color3.new(1, 1, 1), true)
		v.Keep = false
		v:Box(vec(1.05, 0.22, 0.4), eye * at(0, 0.5, -0.05) * rot(0, 0, side * 18), look.Dark)
		for index = 0, 3 do -- Federohren
			v:Feather(h * at(side * (0.75 + index * 0.1), 0.65 - index * 0.12, -0.3 + index * 0.16) * rot(8 + index * 9, 0, side * -(14 + index * 15)), 1.35 - index * 0.2, 0.36, if index % 2 == 0 then look.Dark else p, a, look.Tier >= 3)
		end
	end
	v.Keep = true
	v:Box(vec(0.34, 0.42, 0.5), h * at(0, -0.28, -1.0), rgb(255, 195, 70))
	v:Spike(h * at(0, -0.4, -1.12) * rot(168, 0, 0), 0.44, 0.28, rgb(235, 150, 35), INK)
	v.Keep = false
	for index = 0, 4 do
		v:Spike(h * at(0, 0.95, -0.5 + index * 0.26) * rot(20 + index * 8, 0, 0), 0.5 + math.sin(index) * 0.2, 0.28, a, shade(a, 0.4), look.Tier >= 3)
	end
	v:Group()
	-- halb geöffnete Schwingen in Lagen
	v:Group("WingR", at(1.0, 3.2, 0))
	for layer = 0, 2 do
		for index = 0, 8 - layer do
			local t = index / 8
			v:Feather(at(1.0 + t * 0.9, 3.3 - t * 0.15, 0.4 - layer * 0.2) * rot(0, 0, -(172 - t * 62)), 2.5 - layer * 0.72 + t * 0.35, 0.42, if layer == 0 then look.Dark elseif layer == 1 then p else s, if layer == 0 then a else shade(p, 0.35), layer == 0 and look.Tier >= 3)
		end
	end
	v:Path({ vec(0.9, 3.4, 0), vec(1.5, 3.6, 0), vec(2.0, 3.2, 0.1) }, 4, function(frame, _, index, length)
		v:Box(vec(0.5, length * 1.3, 0.55), frame, if index % 2 == 0 then s else shade(s, -0.15))
	end)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 1.1, 0.9))
	for index = -3, 3 do
		v:Feather(at(index * 0.2, 1.4, 0.8) * rot(0, 0, index * 9) * rot(140, 0, 0), 1.7 - math.abs(index) * 0.1, 0.4, if index % 2 == 0 then look.Dark else p, a)
	end
	v:Group()
end

------------------------------------------------------------------- Fische (schweben)

local function fish(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	local y = 2.9
	local shark = look.F.Shark
	local function profile(t: number): number
		return math.max(0.3, math.sin(math.min(1, t * 1.25 + 0.22) * math.pi * (if t > 0.62 then 1 else 0.86)) * 1.0 + 0.55 * (1 - t))
	end
	for index = 0, 9 do
		local t = (index + 0.5) / 10
		local r = profile(t) * (0.72 + math.min(1, t * 3.5) * 0.28) * (if shark then 1.08 else 1.15)
		local z = -1.9 + t * 4.2
		local color = if look.F.Bands and (index == 2 or index == 6) then s elseif index % 2 == 0 then p else shade(p, -0.1)
		v:Box(vec(r * 1.3, r * 1.9, 0.46), at(0, y, z), color)
		v:Box(vec(r * 1.6, r * 1.3, 0.45), at(0, y, z), color)
		v:Box(vec(r * 1.0, r * 0.4, 0.47), at(0, y - r * 0.82, z), s)
		if index > 1 then
			v:Mirror(function() -- Schuppen
				for row = 0, 2 do
					v:Spike(at(r * 0.76, y + r * (0.55 - row * 0.5), z - 0.1) * rot(96, 0, -8), 0.5, 0.36, if (row + index) % 3 == 0 then s else shade(color, 0.14), if row == 0 and look.Tier >= 3 then a else shade(color, 0.35))
				end
			end)
		end
		if index > 1 and index < 9 then
			v:Spike(at(0, y + r * 0.85, z) * rot(38, 0, 0), 0.75 + math.sin(t * math.pi) * (if shark then 1.1 else 0.75), 0.3, if index % 2 == 0 then a else look.Dark, shade(a, 0.4), look.Tier >= 3)
		end
	end
	-- Maul
	v:Group("Head", at(0, y, -1.5))
	v:Box(vec(1.5, 0.75, 1.0), at(0, y + 0.3, -2.1), p)
	v:Box(vec(1.15, 0.45, 0.6), at(0, y + 0.34, -2.7), shade(p, -0.1))
	v:Box(vec(1.2, 0.3, 1.0), at(0, y - 0.55, -2.15) * rot(10, 0, 0), s)
	v:Box(vec(1.05, 0.4, 0.8), at(0, y - 0.22, -2.1), MOUTH)
	v.Keep = true
	if shark then
		for index = 0, 3 do
			v:Mirror(function()
				v:Spike(at(0.5 - index * 0.12, y + 0.12, -2.3 - index * 0.2) * rot(180, 0, 0), 0.32, 0.18, BONE)
				v:Spike(at(0.5 - index * 0.1, y - 0.45, -2.15 - index * 0.16), 0.24, 0.16, BONE)
			end)
		end
	end
	v:Mirror(function()
		v:Box(vec(0.12, 0.62, 0.62), at(0.78, y + 0.35, -2.05), INK)
		v:Box(vec(0.14, 0.46, 0.46), at(0.8, y + 0.35, -2.08), if look.Tier >= 2 then a else rgb(255, 210, 80), true)
		v:Box(vec(0.16, 0.26, 0.22), at(0.81, y + 0.35, -2.14), INK)
		v:Box(vec(0.18, 0.12, 0.12), at(0.81, y + 0.46, -2.22), Color3.new(1, 1, 1), true)
	end)
	v.Keep = false
	v:Mirror(function()
		v:Box(vec(0.3, 0.2, 0.8), at(0.76, y + 0.72, -2.05) * rot(16, 0, -14), look.Dark)
		if not shark then -- Barteln
			v:Path({ vec(0.5, y - 0.1, -2.9), vec(1.2, y + 0.3, -3.5), vec(1.7, y - 0.9, -3.2) }, 6, function(frame, t, _, length)
				v:Box(vec(0.13, length * 1.2, 0.13), frame, if t > 0.6 then a else s)
			end)
		end
	end)
	for index = 0, 2 do
		v:Spike(at(0, y + 0.65, -2.5 + index * 0.35) * rot(30, 0, 0), 0.6 + index * 0.15, 0.28, a, shade(a, 0.4), look.Tier >= 3)
	end
	if look.Tier >= 3 then
		gem(v, at(0, y + 0.72, -2.55) * rot(70, 0, 0), 0.42, rgb(255, 200, 70), a)
	end
	v:Group()
	-- grosse gefächerte Flossen
	v:Group("WingR", at(0.75, y - 0.2, -0.7))
	v:Fan(at(0.7, y - 0.2, -0.6) * rot(62, 0, 0), 62, 150, 12, function(t)
		return 2.6 - t * 0.9
	end, p, s, look.Dark, a, 3, look.Tier >= 3)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, y, 2.1))
	for _, up in { 1, -1 } do
		v:Fan(at(0, y, 2.0) * rot(0, -90, 0), if up == 1 then 42 else 92, if up == 1 then 88 else 142, 7, function(t)
			return if up == 1 then 3.0 - t * 1.1 else 1.9 + t * 0.9
		end, p, s, look.Dark, a, 3, look.Tier >= 3)
	end
	v:Group()
	v:Fan(at(0, y - 0.9, 0.6) * rot(0, -90, 0), 110, 165, 6, function()
		return 1.3
	end, p, s, look.Dark, a, 3, false)
end

------------------------------------------------------------------- Golems

local function golem(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	-- Rumpf aus versetzten Steinplatten mit Leuchtfugen
	v:Box(vec(1.7, 0.9, 1.3), at(0, 2.0, 0), look.Dark)
	v:Box(vec(1.35, 0.5, 1.1), at(0, 2.55, 0), a, true)
	v:Box(vec(2.3, 0.75, 1.6), at(0, 2.95, 0), p)
	v:Box(vec(3.0, 1.2, 1.9), at(0, 3.85, 0), p)
	v:Box(vec(2.6, 0.5, 2.1), at(0, 4.1, 0), shade(p, 0.12))
	for index = 0, 13 do -- vorgesetzte Brocken
		local x, y = (index % 5 - 2) * 0.6, 3.0 + (index // 5) * 0.55
		if math.abs(x) > 0.5 or y > 3.9 then
			v:Box(vec(0.55, 0.5, 0.3 + noise(index, 1) * 0.22), at(x, y, -1.0) * rot(0, 0, (noise(index, 2) - 0.5) * 12), shade(if index % 3 == 0 then s else p, (noise(index, 3) - 0.5) * 0.35))
			v:Box(vec(0.55, 0.5, 0.3), at(x, y, 0.98), shade(p, (noise(index, 4) - 0.6) * 0.35))
		end
	end
	gem(v, at(0, 3.55, -1.14), 1.05, if look.Tier >= 4 then rgb(255, 195, 65) else look.Dark, a)
	v:Mirror(function()
		for index = 0, 2 do
			v:Box(vec(0.13, 0.62, 0.12), at(0.75 + index * 0.24, 3.45 + index * 0.32, -1.17) * rot(0, 0, if index % 2 == 0 then 38 else -32), a, true)
		end
		-- Gürtelplatten und Lendentuch
		for index = 0, 2 do
			v:Box(vec(0.62, 0.85 - index * 0.1, 0.16), at(0.6 + index * 0.24, 1.65, -0.72 + index * 0.4) * rot(-10, -index * 34, 8), if index % 2 == 0 then s else shade(s, -0.2))
		end
	end)
	for index = 0, 4 do
		v:Box(vec(0.8 - index * 0.13, 0.3, 0.14), at(0, 1.85 - index * 0.28, -0.78 - index * 0.03), if index % 2 == 0 then a else s, index % 2 == 0)
	end
	-- Kopf zwischen den Schultern
	v:Group("Head", at(0, 4.5, -0.3))
	local h = at(0, 5.05, -0.5)
	v:Box(vec(1.35, 1.1, 1.2), h, p)
	v:Box(vec(1.5, 0.35, 1.3), h * at(0, 0.38, -0.06) * rot(8, 0, 0), look.Dark)
	v:Box(vec(1.1, 0.42, 0.4), h * at(0, -0.42, -0.55), s)
	v:Box(vec(0.8, 0.16, 0.42), h * at(0, -0.26, -0.58), a, true)
	v.Keep = true
	v:Mirror(function()
		v:Box(vec(0.46, 0.3, 0.12), h * at(0.36, 0.08, -0.6), INK)
		v:Box(vec(0.38, 0.17, 0.14), h * at(0.36, 0.07, -0.63) * rot(0, 0, 12), a, true)
		v:Spike(h * at(0.42, -0.3, -0.78), 0.5, 0.24, BONE)
	end)
	v.Keep = false
	for index = 0, 6 do
		local x = (index - 3) * 0.24
		v:Spike(h * at(x, 0.5, 0) * rot(-6, 0, -x * 38), 1.25 - math.abs(x) * 0.8, 0.34, if index % 2 == 1 then a else s, shade(a, 0.4), index % 2 == 1 or look.Glow)
	end
	v:Group()
	v:Group("ArmR", at(1.6, 4.2, 0))
	for layer = 0, 2 do -- Schulterplatten
		v:Box(vec(1.45 - layer * 0.2, 0.36, 1.75 - layer * 0.2), at(2.0 + layer * 0.12, 4.75 - layer * 0.36, 0) * rot(0, 0, -20 - layer * 8), if layer % 2 == 0 then s else look.Dark)
	end
	crystals(v, { at(1.7, 4.85, -0.35) * rot(-14, 0, -16), at(2.25, 4.65, 0.2) * rot(10, 0, -38), at(1.6, 4.85, 0.5) * rot(26, 0, -8) }, 1.05, a)
	v:Box(vec(0.8, 1.2, 0.85), at(2.2, 3.55, 0), shade(p, -0.18))
	v:Box(vec(0.6, 0.3, 0.65), at(2.3, 2.95, 0), a, true)
	v:Box(vec(1.25, 1.2, 1.3), at(2.4, 2.2, -0.1), p)
	v:Box(vec(1.4, 0.4, 1.45), at(2.4, 2.5, -0.1), s)
	v:Box(vec(1.42, 0.12, 1.47), at(2.4, 2.24, -0.1), a, true)
	for index = 0, 2 do
		v:Spike(at(3.0, 2.6 - index * 0.36, -0.1 + (index - 1) * 0.35) * rot(0, 0, -(58 + index * 14)), 0.75, 0.34, look.Dark, a, look.Glow)
	end
	v:Box(vec(1.1, 0.6, 1.1), at(2.4, 1.35, -0.15), look.Dark)
	for finger = -1, 1 do
		v:Box(vec(0.32, 0.6, 0.42), at(2.4 + finger * 0.37, 0.95, -0.45), p)
		v:Box(vec(0.28, 0.34, 0.36), at(2.4 + finger * 0.37, 0.62, -0.32), shade(p, -0.2))
	end
	v:MirrorGroup("ArmL")
	for _, info in { { "LegFL", -0.7 }, { "LegFR", 0.7 } } :: { { any } } do
		local x = info[2]
		v:Group(info[1], at(x, 1.7, 0))
		v:Box(vec(0.95, 0.9, 1.1), at(x, 1.25, 0), p)
		v:Box(vec(1.05, 0.14, 1.2), at(x, 0.86, 0), a, true)
		v:Box(vec(1.15, 0.55, 1.35), at(x, 0.5, -0.05), s)
		v:Box(vec(1.25, 0.3, 1.6), at(x, 0.15, -0.12), look.Dark)
		for toe = -1, 1 do
			v:Box(vec(0.34, 0.26, 0.4), at(x + toe * 0.38, 0.15, -0.98), p)
		end
	end
	v:Group()
end

------------------------------------------------------------------- Hüter: Robe, Umhang, Stab

local function keeper(v: S, look: Look)
	local p, s, a = look.P, look.S, look.A
	local gold = rgb(255, 196, 60)
	-- Robe aus Stofflagen
	for layer = 0, 4 do
		local y = 0.95 + layer * 0.52
		local r = 1.35 - layer * 0.17
		ruff(v, at(0, y + 0.45, 0), r, r * 0.85, 14, 0.95, if layer % 2 == 0 then p else shade(p, -0.2), if layer == 0 then a elseif layer % 2 == 0 then s else shade(p, 0.25), 9, layer == 0)
		v:Box(vec(r * 1.7, 0.56, r * 1.45), at(0, y, 0), look.Dark)
	end
	v:Box(vec(1.9, 1.3, 1.35), at(0, 3.75, 0), p)
	v:Box(vec(1.45, 0.34, 1.45), at(0, 3.2, 0), gold)
	-- Schärpe mit Runen
	v:Box(vec(0.95, 2.3, 0.12), at(0, 1.95, -1.12) * rot(-9, 0, 0), look.Dark)
	v:Box(vec(0.75, 2.1, 0.14), at(0, 2.0, -1.14) * rot(-9, 0, 0), s)
	for index = 0, 3 do
		v:Box(vec(0.42, 0.11, 0.16), at(0, 2.75 - index * 0.45, -1.06 - index * 0.07) * rot(0, 0, if index % 2 == 0 then 32 else -32), a, true)
	end
	gem(v, at(0, 3.75, -0.78), 0.72, gold, a)
	-- Kragen aus Dornen
	for layer = 0, 1 do
		for index = 0, 11 do
			v:Spike(at(0, 4.35 - layer * 0.12, 0) * rot(0, index * 30 + layer * 15, 0) * at(0, 0, -0.75) * rot(-(62 + layer * 26), 0, 0), 1.15 - layer * 0.2, 0.42, if layer == 0 then s else p, if layer == 0 then a else look.Light, layer == 0)
		end
	end
	v:Group("Head", at(0, 4.4, 0))
	local h = at(0, 5.1, -0.15)
	v:Box(vec(1.3, 1.25, 1.2), h, look.Dark)
	v:Box(vec(1.1, 1.05, 0.2), h * at(0, -0.02, -0.62), if look.F.Cap then BONE else shade(p, 0.45))
	v:Box(vec(1.2, 0.3, 0.24), h * at(0, 0.38, -0.66), s)
	eyes(v, h * at(0, 0.1, -0.74), 0.29, 0.31, look, look.Dark)
	v.Keep = true
	v:Box(vec(0.62, 0.2, 0.12), h * at(0, -0.36, -0.72), INK)
	for index = -1, 1 do
		v:Spike(h * at(index * 0.2, -0.28, -0.76) * rot(180, 0, 0), 0.24, 0.15, BONE)
	end
	v.Keep = false
	if look.F.Cap then -- breiter Pilzhut mit Lamellen
		for layer = 0, 6 do
			local r = 2.25 * math.sqrt(1 - (layer / 7.4) ^ 2)
			for _, turn in { 0, 30, 60 } do
				v:Box(vec(r * 1.75, 0.27, r * 1.0), h * at(0, 0.72 + layer * 0.26, 0.1) * rot(-5, turn * 2, 4), shade(s, layer * 0.04 - 0.1))
			end
		end
		for index = 0, 19 do
			v:Box(vec(0.12, 0.13, 1.1), h * at(0, 0.56, 0.1) * rot(-5, index * 18, 4) * at(0, 0, -1.4), if index % 2 == 0 then a else shade(s, 0.55), index % 2 == 0)
		end
		for index = 0, 11 do
			local down = 18 + index % 4 * 16
			v:Box(vec(0.5, 0.16, 0.5), h * at(0, 0.6, 0.1) * rot(0, index * 137.5, 0) * rot(-down, 0, 0) * at(0, 2.18, 0), if index % 3 == 0 then a else BONE, index % 3 == 0)
		end
	else -- Helm in Form eines Tempeldachs
		for tier = 0, 1 do
			local y, wide = 0.72 + tier * 0.75, 1.55 - tier * 0.4
			v:Box(vec(wide * 1.5, 0.22, wide * 1.4), h * at(0, y, 0), look.Dark)
			v:Box(vec(wide * 1.15, 0.24, wide * 1.05), h * at(0, y + 0.2, 0), s)
			v:Box(vec(wide * 0.8, 0.36, wide * 0.72), h * at(0, y + 0.45, 0), shade(p, 0.2))
			for corner = 0, 3 do
				v:Spike(h * at(0, y, 0) * rot(0, corner * 90 + 45, 0) * at(0, 0, -wide * 0.92) * rot(-52, 0, 0), 0.85, 0.32, s, gold, true)
				v:Box(vec(0.16, 0.42, 0.16), h * at(0, y - 0.3, 0) * rot(0, corner * 90 + 45, 0) * at(0, 0, -wide * 0.95), a, true)
			end
		end
		v:Spike(h * at(0, 1.9, 0), 1.1, 0.36, gold, a, true)
	end
	v:Group()
	-- weite Ärmel
	v:Group("ArmR", at(0.95, 4.1, 0))
	v:Path({ vec(0.8, 4.2, 0), vec(1.8, 3.9, -0.1), vec(2.2, 3.1, -0.7) }, 5, function(frame, t, index, length)
		local width = 0.75 + t * 0.35
		v:Box(vec(width, length * 1.25, width), frame, if index % 2 == 0 then p else shade(p, -0.15))
	end)
	for index = 0, 6 do -- herabhängender Stoff
		local t = index / 6
		local spot = vec(1.2 + t * 1.1, 3.7 - t * 0.6, -0.1 - t * 0.5)
		v:Feather(CFrame.new(spot) * rot(180, 0, -4), 1.1 + t * 0.8, 0.4, if index % 2 == 0 then shade(p, -0.25) else s, a, true)
	end
	v:Box(vec(0.5, 0.45, 0.5), at(2.25, 2.95, -0.85), if look.F.Cap then BONE else look.Dark)
	v:MirrorGroup("ArmL")
	-- linke Hand: schwebende Flamme
	for index = 0, 7 do
		v:Box(Vector3.one * (0.62 - index * 0.065), at(-2.25 + (noise(index, 1) - 0.5) * 0.3, 3.45 + index * 0.2, -0.95 + (noise(index, 2) - 0.5) * 0.3) * rot(index * 20, index * 40, 0), a:Lerp(Color3.new(1, 1, 1), index / 9), true)
	end
	-- rechte Hand: Stab mit Laterne
	v:Group("ArmR2", at(2.25, 3.0, -0.95))
	for index = 0, 10 do
		v:Box(vec(0.25, 0.56, 0.25), at(2.25 + math.sin(index * 1.3) * 0.05, 0.35 + index * 0.54, -0.98), if index % 3 == 2 then gold else rgb(95, 62, 48))
	end
	v:Path({ vec(2.25, 5.9, -0.98), vec(2.2, 7.3, -0.98), vec(3.4, 7.4, -0.98), vec(3.4, 6.5, -0.98) }, 8, function(frame, t, _, length)
		v:Box(vec(0.3 - t * 0.12, length * 1.25, 0.3 - t * 0.12), frame, if t > 0.8 then gold else rgb(95, 62, 48))
	end)
	v:Box(vec(0.55, 0.7, 0.55), at(3.38, 5.95, -0.98), a, true)
	for _, y in { 5.55, 6.35 } do
		v:Box(vec(0.78, 0.16, 0.78), at(3.38, y, -0.98), look.Dark)
	end
	for corner = 0, 3 do
		v:Box(vec(0.12, 0.8, 0.12), at(3.38, 5.95, -0.98) * rot(0, corner * 90 + 45, 0) * at(0, 0, -0.44), gold)
	end
	v:Spike(at(3.38, 5.5, -0.98) * rot(180, 0, 0), 0.55, 0.3, gold, a, true)
	v:Group()
end

------------------------------------------------------------------- Zusammenbau

local PLANS: { [string]: (S, Look) -> () } = {
	Quad = quad, Dragon = dragon, Serpent = serpent, Bird = bird, Owl = owl, Fish = fish, Golem = golem, Keeper = keeper,
}

local TARGET = 4.7 -- Grösse eines seltenen Pets in Studs, gewöhnliche sind kleiner, geheime grösser

-- Fertige Figur in Spielgrösse
function PetBuilder.Sculpt(petId: string): S
	local pet = Config.Pets[petId] :: Pet
	local rarity = Config.Rarities[pet.Rarity]
	local look: Look = {
		P = pet.Primary, S = pet.Secondary, A = pet.Accent,
		Dark = shade(pet.Primary, -0.55), Light = shade(pet.Secondary, 0.3),
		Tier = rarity.Order, Glow = rarity.Neon, F = pet.Features,
	}
	local v = Sculpt.new()
	PLANS[pet.Plan](v, look)

	local all = {}
	for _, group in v.Groups do
		table.move(group.Pieces, 1, #group.Pieces, #all + 1, all)
	end
	local low, high = Creature.Bounds(all)
	local size = high - low
	local measure = math.max(size.Y, size.X * 0.76, size.Z * 0.72)
	if rarity.Order >= 5 then
		-- Legendär: kreisende Splitter; Mythisch: Runenring am Boden; Geheim: zweiter, schräger Ring
		local middle = at(0, size.Y * 0.5, 0)
		local reach = math.max(size.X * 0.36, 2.8)
		v:Group("OrbitShards", middle, 0.14)
		for index = 1, 3 + rarity.Order do
			local angle = index / (3 + rarity.Order) * 360
			local spot = middle * rot(0, angle, 0) * at(0, math.sin(angle * 3) * 1.3, -reach) * rot(20, 0, 30)
			v:Spike(spot, 0.6, 0.34, look.A, shade(look.A, 0.6), true)
			v:Spike(spot * rot(180, 0, 0), 0.45, 0.34, look.A, shade(look.A, 0.3), true)
		end
		if rarity.Order >= 6 then
			local ground = at(0, 0.1, 0)
			v:Group("OrbitRune", ground, -0.06)
			v:Dots(ground, reach * 1.05, 48, 0.17, look.A, true, 6, shade(look.A, 0.4))
			v:Dots(ground, reach * 0.8, 24, 0.13, shade(look.A, 0.3), true)
		end
		if rarity.Order >= 7 then
			local tilted = middle * rot(18, 0, 14)
			v:Group("OrbitHalo", tilted, 0.1)
			v:Dots(tilted, reach * 1.2, 64, 0.16, shade(look.A, 0.35), true, 8, look.A)
		end
		v:Group()
	end
	return v:Scale(TARGET * rarity.Scale / measure)
end

function PetBuilder.Build(petId: string, scale: number?): Model
	local pet = Config.Pets[petId]
	local rarity = Config.Rarities[pet.Rarity]
	local model = Creature.Build(petId, function()
		return PetBuilder.Sculpt(petId)
	end, scale or 1)
	if rarity.Particles > 0 then
		local size = (scale or 1) * rarity.Scale
		Creature.Aura(model, vec(0, 2.4, 0) * size, 2.5 * size, pet.Accent, rarity.Particles, 8 + rarity.Order, 1)
	end
	return model
end

return PetBuilder
