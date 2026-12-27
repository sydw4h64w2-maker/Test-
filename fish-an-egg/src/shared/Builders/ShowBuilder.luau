--!strict
-- Kulissen der Schlupf-Bühne, je Welt vier fein gebaute Modelle: A und B (Landschaft, etwa 10 hoch, y = 0 ist der Boden),
-- Podium (Mosaik, Oberkante auf 0) und Ridge (Stück der Bergkette am Horizont). Verschmolzen werden sie von CreatureBake.
local Creature = require(script.Parent.Creature)
local K = require(script.Parent.PetParts)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
type World = { Tile: { Color3 }, Glow: Color3, Far: Color3, Peak: string, Arms: number, A: (v: S) -> (), B: (v: S) -> () }

local vec, rgb, cf = Vector3.new, Color3.fromRGB, CFrame.new
local shade, rot, noise = Sculpt.Shade, Sculpt.Rot, Sculpt.Noise
local PI = math.pi
local WHITE = rgb(255, 255, 255)

local ShowBuilder = {}

-- Achteck-Scheibe
local function oct(v: S, at: CFrame, radius: number, height: number, color: Color3, neon: boolean?)
	for step = 0, 3 do
		v:Box(vec(radius * 2, height - step * 0.004, radius * 0.83), at * CFrame.Angles(0, step * PI / 4, 0), color, neon)
	end
end

local function around(count: number, each: (at: CFrame, index: number) -> ())
	for index = 0, count - 1 do
		each(CFrame.Angles(0, index / count * 2 * PI, 0), index)
	end
end

-- Büschel am Boden: Halme oder Steine rund um den Fuss
local function foot(v: S, count: number, radius: number, color: Color3, height: number, wide: number)
	around(count, function(at, index)
		local long = height * (0.6 + noise(index, 3) * 0.8)
		v:Box(vec(wide, long, wide * 0.6), at * cf(0, long * 0.4, -radius * (0.7 + noise(index, 9) * 0.5)) * rot(-22 + noise(index, 5) * 14, noise(index, 7) * 90, 0), shade(color, noise(index, 1) * 0.3 - 0.15))
	end)
end

-- Laubwolke: runder Kern, darauf viele kleine Blätter
local function cloud(v: S, x: number, y: number, z: number, size: number, color: Color3, light: Color3, count: number)
	K.Ball(v, x, y, z, size, size * 0.72, size, color)
	for index = 1, count do
		local up = 1 - 2 * index / (count + 1)
		local side, angle = math.sqrt(1 - up * up), index * 2.4
		local spot = vec(x + math.cos(angle) * side * size * 0.52, y + up * size * 0.38, z + math.sin(angle) * side * size * 0.52)
		local leaf = size * (0.13 + noise(index, x) * 0.09)
		v:Box(vec(leaf * 1.3, leaf * 0.7, leaf), cf(spot) * rot(noise(index, 2) * 60, index * 40, noise(index, 4) * 60), if up > 0.1 then color:Lerp(light, 0.35 + noise(index, 6) * 0.65) else shade(color, -0.12))
	end
end

-- Kristall mit sechs Kanten, Verlauf und Spitze
local function crystal(v: S, at: CFrame, length: number, width: number, color: Color3, tip: Color3)
	for step = 0, 2 do
		local side = at * CFrame.Angles(0, step * PI / 3, 0)
		v:Box(vec(width, length * 0.42, width * 0.58), side * cf(0, length * 0.21, 0), shade(color, -0.25 + step * 0.07))
		v:Box(vec(width * 0.97, length * 0.34, width * 0.56), side * cf(0, length * 0.56, 0), shade(color, step * 0.08))
		v:Box(vec(width * 0.68, length * 0.14, width * 0.4), side * cf(0, length * 0.79, 0), color:Lerp(tip, 0.45))
		v:Box(vec(width * 0.36, length * 0.12, width * 0.22), side * cf(0, length * 0.91, 0), tip, true)
	end
	v:Box(vec(width * 0.12, length * 0.66, width * 0.08), at * cf(0, length * 0.4, -width * 0.5), color:Lerp(WHITE, 0.6), true)
end

local function petalFlower(v: S, at: CFrame, size: number, petals: number, color: Color3, heart: Color3)
	for ring = 0, 1 do
		for index = 0, petals - 1 do
			local turn = at * CFrame.Angles(0, (index + ring * 0.5) / petals * 2 * PI, 0)
			local reach, tone = size * (1 - ring * 0.3), shade(color, ring * 0.22 - (index % 2) * 0.08)
			local lift = 0.18 + ring * 0.35
			v:Box(vec(reach * 0.42, 0.12 * size, reach * 0.5), turn * CFrame.Angles(lift, 0, 0) * cf(0, 0.02, -reach * 0.35), shade(tone, -0.2))
			v:Box(vec(reach * 0.56, 0.1 * size, reach * 0.42), turn * CFrame.Angles(lift, 0, 0) * cf(0, 0.03, -reach * 0.68), tone)
			v:Box(vec(reach * 0.36, 0.09 * size, reach * 0.24), turn * CFrame.Angles(lift + 0.1, 0, 0) * cf(0, -reach * 0.06, -reach * 0.94), shade(tone, 0.35))
			v:Box(vec(reach * 0.05, 0.13 * size, reach * 0.6), turn * CFrame.Angles(lift, 0, 0) * cf(0, 0.04, -reach * 0.5), shade(tone, 0.5))
		end
	end
	oct(v, at * cf(0, size * 0.12, 0), size * 0.22, size * 0.2, shade(heart, -0.2))
	for index = 1, 14 do
		local reach = size * 0.055 * math.sqrt(index)
		v:Box(Vector3.one * size * 0.075, at * cf(math.cos(index * 2.4) * reach, size * 0.24, math.sin(index * 2.4) * reach), heart, true)
	end
end

local function leaf(v: S, points: { Vector3 }, width: number, color: Color3)
	v:Path(points, 7, function(at, t, _, length)
		local wide = width * math.sin(math.clamp(t * 0.9 + 0.1, 0, 1) * PI) + 0.08
		v:Box(vec(wide, length * 1.3, 0.12), at, shade(color, t * 0.25 - 0.1))
		v:Box(vec(0.09, length * 1.3, 0.2), at, shade(color, 0.4))
	end)
end

local function mushroom(v: S, x: number, z: number, height: number, cap: number, color: Color3, glow: Color3)
	K.Tube(v, { vec(x, 0, z), vec(x + 0.4, height * 0.5, z), vec(x, height, z) }, 6, function(t)
		return cap * (0.34 - t * 0.12)
	end, function(index)
		return if index % 2 == 0 then rgb(236, 224, 208) else rgb(216, 200, 190)
	end)
	local top = cf(x, height, z)
	oct(v, top * cf(0, -height * 0.2, 0), cap * 0.32, 0.14, rgb(246, 236, 222)) -- Manschette
	oct(v, top * cf(0, -0.05, 0), cap * 0.86, 0.12, glow, true)
	around(22, function(at) -- Lamellen
		v:Box(vec(0.07, 0.22, cap * 0.62), top * at * cf(0, -0.12, -cap * 0.5), rgb(240, 214, 230))
	end)
	for layer = 0, 6 do
		oct(v, top * cf(0, cap * 0.09 * (layer + 0.6), 0) * CFrame.Angles(0, layer * 0.2, 0), cap * math.sqrt(1 - (layer / 7.4) ^ 2), cap * 0.095, shade(color, layer * 0.05 - 0.12))
	end
	for index = 1, 16 do
		local share = index / 17
		local side = math.sqrt(1 - share * share * 0.8)
		local dot = cap * (0.1 + noise(index, 2) * 0.1)
		v:Box(vec(dot, dot * 0.5, dot), top * CFrame.Angles(0, index * 2.4, 0) * cf(0, cap * (0.08 + share * 0.52), -cap * side * 0.96) * CFrame.Angles(-side, 0, 0), if index % 3 == 0 then glow else rgb(255, 246, 236), index % 3 == 0)
	end
end

local WORLDS: { [string]: World } = {}

WORLDS.Meadow = {
	Tile = { rgb(108, 176, 78), rgb(236, 226, 190) }, Glow = rgb(190, 255, 110), Far = rgb(38, 108, 84), Peak = "Hill", Arms = 6,
	A = function(v)
		K.Tube(v, { vec(0, 0, 0), vec(0.9, 3, 0.2), vec(-0.5, 6, 0), vec(0, 8.6, -0.3) }, 12, function(t)
			return 0.62 - t * 0.2
		end, function(index)
			return if index % 2 == 0 then rgb(70, 156, 58) else rgb(92, 182, 70)
		end)
		leaf(v, { vec(0.2, 2, 0), vec(2, 3.6, 0), vec(3.2, 2.6, 0.2) }, 1.2, rgb(104, 200, 74))
		leaf(v, { vec(0.1, 3.6, 0), vec(-1.8, 5.2, 0), vec(-3, 4, -0.3) }, 1.1, rgb(92, 188, 70))
		petalFlower(v, cf(0, 8.7, -0.3) * rot(-24, 0, 0), 2.7, 8, rgb(255, 104, 150), rgb(255, 226, 90))
		foot(v, 16, 1.3, rgb(86, 178, 62), 1.6, 0.24)
	end,
	B = function(v)
		for index = 0, 8 do -- Farnwedel
			local side = CFrame.Angles(0, index * 0.7, 0)
			local tall = 5 + noise(index, 1) * 3.4
			leaf(v, { vec(0, 0, 0), side * vec(0, tall * 0.7, -1), side * vec(0, tall, -2.4), side * vec(0, tall * 0.78, -4) }, 0.95, if index % 2 == 0 then rgb(76, 172, 66) else rgb(120, 206, 78))
		end
		petalFlower(v, cf(1.1, 5.4, -0.6) * rot(-34, 0, -12), 1.5, 6, rgb(120, 160, 255), rgb(255, 240, 150))
		petalFlower(v, cf(-1.3, 4, -1) * rot(-40, 0, 14), 1.25, 6, rgb(255, 206, 70), rgb(255, 130, 60))
		v:Put(0.24, 5.4, 0.24, 1, 2.7, -0.4, rgb(70, 150, 58))
		v:Put(0.24, 4, 0.24, -1.2, 2, -0.8, rgb(70, 150, 58))
	end,
}

WORLDS.Sakura = {
	Tile = { rgb(236, 190, 208), rgb(252, 238, 240) }, Glow = rgb(255, 160, 215), Far = rgb(120, 56, 116), Peak = "Mount", Arms = 5,
	A = function(v)
		local bark = function(index: number)
			return if index % 2 == 0 then rgb(98, 60, 58) else rgb(122, 78, 70)
		end
		K.Tube(v, { vec(0, 0, 0), vec(1.2, 2.4, 0), vec(-1.2, 4.2, 0), vec(0.2, 6.6, 0) }, 11, function(t)
			return 1.25 - t * 0.7
		end, bark)
		K.Tube(v, { vec(-0.2, 3.8, 0), vec(-1.8, 4.6, -0.3), vec(-3, 6.4, -0.4) }, 7, function(t)
			return 0.6 - t * 0.3
		end, bark)
		K.Tube(v, { vec(0, 4.6, 0), vec(1.8, 5, 0.4), vec(2.9, 6.8, 0.5) }, 7, function(t)
			return 0.55 - t * 0.3
		end, bark)
		local deep, light = rgb(246, 140, 184), rgb(255, 226, 238)
		cloud(v, -3, 7, -0.4, 3.1, deep, light, 36)
		cloud(v, 2.9, 7.3, 0.4, 3, deep, light, 36)
		cloud(v, 0.1, 8.5, 0, 3.9, deep, light, 52)
		cloud(v, -0.4, 6.9, -1.6, 2.3, rgb(255, 164, 202), light, 24)
		foot(v, 12, 1.5, rgb(255, 176, 208), 0.5, 0.36)
	end,
	B = function(v) -- Steinlaterne
		local stone = rgb(170, 160, 176)
		oct(v, cf(0, 0.3, 0), 1.7, 0.6, shade(stone, -0.2))
		oct(v, cf(0, 0.8, 0), 1.3, 0.5, stone)
		oct(v, cf(0, 2.6, 0), 0.62, 3.4, shade(stone, 0.08))
		oct(v, cf(0, 4.4, 0), 1.5, 0.5, shade(stone, -0.08))
		oct(v, cf(0, 5.5, 0), 0.95, 1.6, rgb(255, 214, 130), true)
		around(8, function(at)
			v:Box(vec(0.2, 1.7, 0.2), at * cf(0, 5.5, -1.08), shade(stone, -0.3))
		end)
		for layer = 0, 3 do
			oct(v, cf(0, 6.5 + layer * 0.36, 0), 2.3 - layer * 0.55, 0.38, shade(rgb(150, 84, 120), layer * 0.08))
		end
		around(8, function(at)
			v:Box(vec(0.3, 0.3, 0.9), at * cf(0, 6.6, -2.25) * rot(24, 0, 0), rgb(255, 196, 90))
		end)
		v:Spike(cf(0, 7.9, 0), 1.3, 0.5, rgb(255, 196, 90), rgb(255, 236, 170))
		foot(v, 14, 1.9, rgb(255, 170, 206), 0.5, 0.34)
	end,
}

WORLDS.Desert = {
	Tile = { rgb(226, 182, 104), rgb(70, 172, 180) }, Glow = rgb(255, 220, 90), Far = rgb(170, 88, 48), Peak = "Pyramid", Arms = 8,
	A = function(v) -- Obelisk
		local sand = rgb(228, 184, 108)
		for step = 0, 2 do
			v:Put(3.4 - step * 0.6, 0.45, 3.4 - step * 0.6, 0, 0.22 + step * 0.45, 0, shade(sand, -0.22 + step * 0.08))
		end
		for layer = 0, 9 do
			local wide = 1.9 - layer * 0.075
			v:Put(wide, 0.74, wide, 0, 1.7 + layer * 0.72, 0, shade(sand, noise(layer, 1) * 0.16 - 0.08))
			if layer % 3 == 2 then
				v:Put(wide + 0.16, 0.16, wide + 0.16, 0, 1.36 + layer * 0.72, 0, rgb(255, 200, 60))
			end
			for side = 0, 3 do -- Schriftzeichen
				local face = CFrame.Angles(0, side * PI / 2, 0) * cf(0, 1.7 + layer * 0.72, -wide / 2)
				for mark = 0, 2 do
					if noise(layer * 3 + mark, side) > 0.35 then
						v:Box(vec(0.18 + noise(mark, layer) * 0.24, 0.16 + noise(layer, mark) * 0.24, 0.1), face * cf((mark - 1) * 0.46, 0, 0), rgb(50, 196, 206), layer % 2 == 0)
					end
				end
			end
		end
		for step = 0, 4 do
			v:Put(1.4 - step * 0.28, 0.3, 1.4 - step * 0.28, 0, 9 + step * 0.28, 0, rgb(255, 214, 80), step > 2)
		end
	end,
	B = function(v) -- Kaktus
		local function column(points: { Vector3 }, wide: number)
			v:Path(points, 9, function(at, t, index, length)
				local size = wide * (if t > 0.9 then 0.7 else 1)
				for rib = 0, 3 do
					v:Box(vec(size, length * 1.1, size * 0.36), at * CFrame.Angles(0, rib * PI / 4, 0), if rib % 2 == 0 then rgb(66, 150, 92) else rgb(92, 182, 108))
				end
				for spine = 0, 3 do
					v:Box(vec(0.05, 0.05, 0.3), at * CFrame.Angles(0, spine * PI / 2 + index, 0) * cf(0, 0, -size * 0.6), rgb(255, 244, 206))
				end
			end)
		end
		column({ vec(0, 0, 0), vec(0.2, 4, 0), vec(0, 8.6, 0) }, 1.7)
		column({ vec(0.6, 3, 0), vec(2.8, 2.8, 0), vec(2.6, 6.4, 0) }, 1.05)
		column({ vec(-0.6, 4.2, 0), vec(-2.7, 4.1, 0), vec(-2.4, 7.2, 0) }, 0.95)
		petalFlower(v, cf(0, 8.7, 0), 1, 6, rgb(255, 90, 140), rgb(255, 230, 110))
		petalFlower(v, cf(2.6, 6.5, 0), 0.7, 6, rgb(255, 150, 80), rgb(255, 240, 150))
		foot(v, 11, 1.6, rgb(190, 140, 84), 0.7, 0.6)
	end,
}

WORLDS.Candy = {
	Tile = { rgb(255, 150, 200), rgb(255, 244, 250) }, Glow = rgb(255, 120, 200), Far = rgb(196, 80, 158), Peak = "Hill", Arms = 8,
	A = function(v) -- Lutscher
		for index = 0, 15 do
			v:Box(vec(0.46, 0.44, 0.46), cf(0, 0.2 + index * 0.38, 0) * CFrame.Angles(0, index * 0.4, 0), if index % 2 == 0 then WHITE else rgb(255, 96, 150))
		end
		local heart = cf(0, 7.9, 0)
		for ring = 0, 5 do
			local radius = 0.25 + ring * 0.42
			local count = math.max(6, ring * 7)
			for index = 0, count - 1 do
				local angle = index / count
				-- die Farbe läuft als Spirale nach aussen
				local tone = ({ rgb(255, 84, 148), rgb(255, 250, 252), rgb(120, 214, 255) })[math.floor((angle * 3 + ring * 0.55) % 3) + 1]
				v:Box(vec(2 * PI * radius / count * 1.16, 0.46, 0.86 - math.max(0, ring - 3) * 0.16), heart * CFrame.Angles(0, 0, angle * 2 * PI) * cf(0, radius, 0), tone)
			end
		end
		for side = -1, 1, 2 do
			K.Ball(v, side * 0.75, 5.2, -0.3, 1.1, 0.8, 0.5, rgb(255, 206, 80), false, rot(0, 0, side * 24))
		end
		v:Put(0.5, 0.5, 0.6, 0, 5.2, -0.4, rgb(255, 160, 60))
		foot(v, 12, 1.2, rgb(150, 236, 190), 0.8, 0.4)
	end,
	B = function(v) -- Zuckerstange und Weingummi
		v:Path({ vec(0, 0, 0), vec(0, 5, 0), vec(0, 10.6, 0), vec(3.4, 9.6, 0), vec(2.8, 6, 0) }, 22, function(at, _, index, length)
			local tone = if index % 3 == 0 then rgb(236, 52, 84) elseif index % 3 == 1 then WHITE else rgb(255, 236, 242)
			for step = 0, 1 do
				v:Box(vec(0.92, length * 1.2, 0.72), at * CFrame.Angles(0, step * PI / 2, 0) * rot(0, 0, 10), tone)
			end
		end)
		for index, tone in { rgb(120, 230, 130), rgb(255, 190, 70), rgb(170, 130, 255) } do
			local angle = index * 2.1
			local x, z, size = math.cos(angle) * 1.7, math.sin(angle) * 1.5 - 0.4, 1.9 - index * 0.25
			for layer = 0, 4 do
				oct(v, cf(x, size * 0.18 * (layer + 0.5), z), size * 0.52 * math.sqrt(1 - (layer / 5.6) ^ 2), size * 0.19, shade(tone, layer * 0.07 - 0.1))
			end
			for grain = 1, 16 do
				local up = noise(grain, index)
				v:Box(Vector3.one * 0.12, cf(x, 0, z) * CFrame.Angles(0, grain * 2.4, 0) * cf(0, up * size * 0.8, -size * 0.53 * math.sqrt(1 - up * up * 0.75)), WHITE)
			end
		end
	end,
}

WORLDS.Snow = {
	Tile = { rgb(140, 190, 226), rgb(238, 248, 255) }, Glow = rgb(120, 236, 255), Far = rgb(70, 120, 170), Peak = "Mount", Arms = 6,
	A = function(v) -- Tanne
		oct(v, cf(0, 0.9, 0), 0.48, 1.8, rgb(104, 70, 60))
		for tier = 0, 6 do
			local y, radius = 1.8 + tier * 1.14, 2.75 - tier * 0.36
			oct(v, cf(0, y + 0.5, 0) * CFrame.Angles(0, tier * 0.3, 0), radius * 0.62, 1, rgb(28, 84, 92))
			local count = 15 - tier
			around(count, function(at, index)
				local long = radius * (0.92 + noise(index, tier) * 0.22)
				local branch = CFrame.Angles(0, tier * 0.4, 0) * at * cf(0, y + 0.62, 0) * rot(-24, 0, 0)
				v:Box(vec(0.62 - tier * 0.045, 0.26, long * 0.72), branch * cf(0, 0, -long * 0.36), rgb(34, 104, 106))
				v:Box(vec(0.44 - tier * 0.03, 0.2, long * 0.36), branch * cf(0, -0.03, -long * 0.82), rgb(58, 140, 132))
				v:Box(vec(0.54 - tier * 0.04, 0.16, long * 0.56), branch * cf(0, 0.18, -long * 0.42), if index % 3 == 0 then rgb(214, 234, 250) else rgb(246, 252, 255))
				if (index + tier) % 5 == 0 then
					K.Ball(v, 0, 0, 0, 0.3, 0.3, 0.3, ({ rgb(255, 210, 90), rgb(120, 240, 255), rgb(255, 120, 140) })[index % 3 + 1], true, branch * cf(0, -0.28, -long * 0.92))
				end
			end)
		end
		v:Spike(cf(0, 9.5, 0), 0.9, 0.7, rgb(240, 250, 255), rgb(240, 250, 255))
		for index = 0, 4 do
			v:Box(vec(0.24, 0.86, 0.24), cf(0, 10.6, 0) * CFrame.Angles(0, 0, index * PI / 2.5) * cf(0, 0.36, 0), rgb(255, 226, 120), true)
		end
		oct(v, cf(0, 0.12, 0), 1.7, 0.3, rgb(246, 252, 255))
	end,
	B = function(v) -- verschneiter Fels mit Eiszapfen und Laterne
		K.Ball(v, 0, 1.4, 0, 4.4, 3, 3.6, rgb(92, 116, 150))
		K.Ball(v, 1, 2.9, 0.4, 2.8, 2.4, 2.6, rgb(104, 130, 164))
		K.Ball(v, 0.9, 4, 0.4, 2.9, 0.8, 2.7, rgb(246, 252, 255))
		K.Ball(v, -1.1, 2.8, -0.2, 2.5, 0.6, 2.4, rgb(236, 246, 255))
		for index = 0, 9 do
			v:Spike(cf(-2 + index * 0.44, 2.5 + math.sin(index) * 0.3, -1.7 - math.sin(index * 0.35) * 0.3) * rot(180, 0, 0), 0.6 + noise(index, 2), 0.26, rgb(170, 226, 255), rgb(230, 250, 255))
		end
		K.Tube(v, { vec(-1.2, 2.8, 0), vec(-1.4, 6.2, 0), vec(-0.2, 7.4, 0), vec(0.4, 6.4, 0) }, 9, function()
			return 0.26
		end, function()
			return rgb(62, 66, 92)
		end)
		oct(v, cf(0.4, 5.5, 0), 0.5, 1, rgb(255, 214, 110), true)
		for index = 0, 1 do
			oct(v, cf(0.4, 4.95 + index * 1.15, 0), 0.66, 0.18, rgb(62, 66, 92))
		end
		oct(v, cf(0.4, 6.24, 0), 0.5, 0.2, rgb(246, 252, 255))
	end,
}

WORLDS.Reef = {
	Tile = { rgb(226, 206, 160), rgb(60, 168, 196) }, Glow = rgb(90, 255, 225), Far = rgb(24, 96, 128), Peak = "Hill", Arms = 5,
	A = function(v) -- Astkoralle
		local function branch(from: Vector3, way: Vector3, length: number, width: number, depth: number, seed: number)
			local bend = vec(noise(seed, 1) - 0.5, 0.35, noise(seed, 2) - 0.5) * length * 0.7
			local to = from + way.Unit * length + bend * 0.5
			K.Tube(v, { from, from + way.Unit * length * 0.5, to }, 4, function(t)
				return width * (1 - t * 0.25)
			end, function(index)
				return rgb(255, 96, 104):Lerp(rgb(255, 170, 120), (3 - depth) * 0.3 + index * 0.05)
			end)
			if depth <= 0 then
				K.Ball(v, to.X, to.Y, to.Z, width * 1.3, width * 1.2, width * 1.3, rgb(255, 236, 200), true)
				return
			end
			for index = 0, 2 do
				local angle = seed + index * 2.1
				branch(to, way.Unit + vec(math.cos(angle) * 0.85, 0.25, math.sin(angle) * 0.6), length * 0.74, width * 0.72, depth - 1, seed * 1.7 + index)
			end
		end
		branch(vec(0, 0, 0), vec(0, 1, 0), 2.7, 1, 2, 1.3)
		branch(vec(0.7, 0, 0.3), vec(0.8, 1, 0.2), 2, 0.65, 1, 4.1)
		branch(vec(-0.7, 0, 0), vec(-0.9, 1, -0.2), 2.1, 0.65, 1, 7.7)
		foot(v, 12, 1.8, rgb(214, 190, 150), 0.7, 0.7)
	end,
	B = function(v) -- Röhrenschwämme und Fächer
		for index = 0, 5 do
			local angle, tall = index * 1.05, 3.4 + noise(index, 3) * 4.4
			local x, z = math.cos(angle) * 1.25, math.sin(angle) * 0.9
			local tone = if index % 2 == 0 then rgb(170, 110, 255) else rgb(110, 130, 255)
			K.Tube(v, { vec(x * 0.5, 0, z * 0.5), vec(x, tall * 0.5, z), vec(x * 1.5, tall, z * 1.3) }, 7, function(t)
				return 0.75 + t * 0.35
			end, function(step)
				return shade(tone, step % 2 * 0.14 - 0.05)
			end)
			oct(v, cf(x * 1.5, tall + 0.1, z * 1.3), 0.66, 0.26, shade(tone, 0.4))
			oct(v, cf(x * 1.5, tall + 0.16, z * 1.3), 0.4, 0.26, rgb(130, 255, 236), true)
		end
		v:Fan(cf(0, 0.4, 1.2), -62, 62, 26, function(t)
			return 5.6 + math.sin(t * PI) * 2.6
		end, rgb(255, 130, 90), rgb(255, 196, 110), rgb(226, 90, 80), rgb(255, 240, 190), 5, true)
		foot(v, 12, 1.9, rgb(214, 190, 150), 0.7, 0.7)
	end,
}

local function lavaRock(v: S, points: { Vector3 }, count: number, width: number)
	v:Path(points, count, function(at, t, index, length)
		local size = width * (1 - t * 0.82) + 0.12
		for side = 0, 2 do
			v:Box(vec(size, length * 1.24, size * 0.6), at * CFrame.Angles(0, side * PI / 3 + index * 0.24, 0), shade(rgb(58, 44, 54), noise(index, side) * 0.22 - 0.1))
		end
		for crack = 0, 1 do
			v:Box(vec(size * 0.16, length * 1.3, 0.16), at * CFrame.Angles(0, index * 0.55 + crack * PI, 0) * cf(0, 0, -size * 0.5), rgb(255, 96, 20):Lerp(rgb(255, 220, 90), t), true)
		end
	end)
end

WORLDS.Volcano = {
	Tile = { rgb(70, 52, 60), rgb(104, 74, 74) }, Glow = rgb(255, 120, 30), Far = rgb(92, 32, 32), Peak = "Volcano", Arms = 7,
	A = function(v) -- gebogene Klaue aus Lavagestein
		lavaRock(v, { vec(0, 0, 0), vec(-0.6, 3.6, 0.8), vec(0.4, 7.2, 1), vec(0.2, 10, -1.8) }, 15, 2.5)
		lavaRock(v, { vec(1.4, 0, 0), vec(2.3, 2.4, 0), vec(2, 5.4, -1) }, 8, 1.3)
		lavaRock(v, { vec(-1.4, 0, 0.2), vec(-2.4, 1.8, 0), vec(-2.3, 4.2, -0.9) }, 7, 1.2)
		foot(v, 13, 2, rgb(64, 48, 56), 1, 0.8)
	end,
	B = function(v) -- Basaltsäulen mit Lava dazwischen
		for index = 0, 18 do
			local reach = 0.62 * math.sqrt(index)
			local x, z = math.cos(index * 2.4) * reach, math.sin(index * 2.4) * reach
			local tall = math.max(0.8, 7.6 - reach * 2.1 + noise(index, 8) * 2.2)
			for side = 0, 2 do
				v:Box(vec(1.02, tall, 0.59), cf(x, tall / 2, z) * CFrame.Angles(0, side * PI / 3, 0), shade(rgb(72, 56, 66), noise(index, 4) * 0.2 - 0.12))
			end
			oct(v, cf(x, tall, z), 0.42, 0.1, if index % 4 == 0 then rgb(255, 150, 40) else shade(rgb(92, 72, 80), 0.1), index % 4 == 0)
		end
		oct(v, cf(0, 0.9, 0), 2.2, 1.6, rgb(255, 110, 24), true)
	end,
}

WORLDS.Mushroom = {
	Tile = { rgb(66, 74, 98), rgb(150, 110, 176) }, Glow = rgb(110, 255, 215), Far = rgb(30, 74, 84), Peak = "Hill", Arms = 5,
	A = function(v)
		mushroom(v, 0, 0, 6.6, 3.3, rgb(206, 60, 110), rgb(120, 255, 220))
		mushroom(v, 2, 0.8, 2.8, 1.3, rgb(170, 80, 226), rgb(120, 255, 220))
		foot(v, 14, 1.6, rgb(70, 130, 110), 0.9, 0.3)
	end,
	B = function(v)
		mushroom(v, -0.8, 0, 7.8, 1.9, rgb(50, 180, 190), rgb(200, 255, 240))
		mushroom(v, 1.4, 0.3, 5.4, 2, rgb(150, 74, 220), rgb(255, 170, 250))
		mushroom(v, 0.2, -1.4, 3, 1.4, rgb(50, 180, 190), rgb(200, 255, 240))
		mushroom(v, -2.2, 0.4, 3.6, 1.2, rgb(150, 74, 220), rgb(255, 170, 250))
		foot(v, 14, 2, rgb(70, 130, 110), 0.9, 0.3)
	end,
}

WORLDS.Crystal = {
	Tile = { rgb(120, 92, 190), rgb(212, 196, 255) }, Glow = rgb(214, 140, 255), Far = rgb(74, 48, 134), Peak = "Shard", Arms = 6,
	A = function(v)
		K.Ball(v, 0, 0.3, 0, 4.4, 1.7, 3.8, rgb(76, 62, 112))
		crystal(v, cf(0, 0.2, 0), 10, 1.9, rgb(150, 90, 245), rgb(246, 224, 255))
		for index = 0, 7 do
			local at = CFrame.Angles(0, index * 0.785 + 0.2, 0) * cf(0, 0.3, -0.8) * rot(-24 - noise(index, 1) * 22, 0, 0)
			crystal(v, at, 3 + noise(index, 2) * 3.6, 0.7 + noise(index, 3) * 0.5, ({ rgb(255, 110, 214), rgb(110, 130, 255), rgb(170, 100, 255) })[index % 3 + 1], rgb(255, 236, 255))
		end
	end,
	B = function(v) -- schwebender Juwel über einem Sockel
		oct(v, cf(0, 0.35, 0), 1.9, 0.7, rgb(70, 56, 106))
		oct(v, cf(0, 0.95, 0), 1.5, 0.5, rgb(104, 84, 156))
		oct(v, cf(0, 1.24, 0), 1.1, 0.12, rgb(226, 160, 255), true)
		for index = 0, 3 do
			crystal(v, CFrame.Angles(0, index * PI / 2, 0) * cf(0, 0.8, -1.6) * rot(16, 0, 0), 3.4, 0.6, rgb(120, 110, 240), rgb(230, 230, 255))
		end
		for side = 0, 1 do
			for layer = 0, 5 do
				oct(v, cf(0, 6.2 + (if side == 0 then 1 else -1.5) * (layer + 0.5) * 0.36, 0) * CFrame.Angles(0, PI / 8, 0), 1.75 * (1 - layer / 6.4), if side == 0 then 0.38 else 0.56, shade(rgb(255, 120, 222), layer * 0.09 - side * 0.14))
			end
		end
		oct(v, cf(0, 6.1, 0), 1.86, 0.12, rgb(255, 230, 255), true)
		v:Dots(cf(0, 6.1, 0) * rot(14, 0, 10), 2.7, 22, 0.2, rgb(240, 200, 255), true, 6, rgb(255, 160, 236))
	end,
}

WORLDS.Cosmos = {
	Tile = { rgb(52, 44, 96), rgb(116, 98, 190) }, Glow = rgb(170, 130, 255), Far = rgb(40, 24, 88), Peak = "Shard", Arms = 8,
	A = function(v) -- gedrehte Sternensäule
		for layer = 0, 17 do
			local wide = 1.7 - layer * 0.06
			v:Box(vec(wide, 0.42, wide), cf(0, 0.2 + layer * 0.4, 0) * CFrame.Angles(0, layer * 0.14, 0), shade(rgb(58, 48, 104), layer % 2 * 0.12))
			for side = 0, 3 do
				v:Box(vec(0.16, 0.44, 0.16), cf(0, 0.2 + layer * 0.4, 0) * CFrame.Angles(0, layer * 0.14 + side * PI / 2 + PI / 4, 0) * cf(0, 0, -wide * 0.68), if side % 2 == 0 then rgb(255, 130, 224) else rgb(110, 220, 255), true)
			end
		end
		for index = 0, 4 do
			local ray = cf(0, 9.2, 0) * CFrame.Angles(0, 0, index * PI / 2.5)
			v:Box(vec(1, 0.9, 0.62), ray * cf(0, 0.42, 0), rgb(255, 206, 84), true)
			v:Box(vec(0.62, 0.62, 0.5), ray * cf(0, 1.08, 0), rgb(255, 224, 120), true)
			v:Box(vec(0.3, 0.5, 0.36), ray * cf(0, 1.56, 0), rgb(255, 246, 190), true)
		end
		v:Dots(cf(0, 6.4, 0) * rot(16, 0, 12), 2.2, 24, 0.17, rgb(160, 220, 255), true, 8, rgb(255, 160, 230))
		oct(v, cf(0, 0.16, 0), 1.9, 0.34, rgb(44, 36, 84))
	end,
	B = function(v) -- Planet mit Ring über einem Krater
		around(14, function(at, index)
			v:Box(vec(1.1, 0.7 + noise(index, 1) * 0.7, 0.9), at * cf(0, 0.25, -2.1) * rot(-18, 0, 0), shade(rgb(84, 70, 128), noise(index, 2) * 0.2 - 0.1))
		end)
		oct(v, cf(0, 0.1, 0), 1.9, 0.2, rgb(150, 110, 255), true)
		for layer = 0, 10 do
			local up = (layer - 5) / 5.6
			oct(v, cf(0, 6 + up * 2.1, 0), 2.1 * math.sqrt(1 - up * up), 0.4, ({ rgb(86, 200, 255), rgb(70, 160, 246), rgb(150, 226, 255), rgb(110, 120, 240) })[layer % 4 + 1])
		end
		for ring = 0, 2 do
			local radius = 2.9 + ring * 0.42
			for index = 0, 31 do
				v:Box(vec(2 * PI * radius / 32 * 1.1, 0.1, 0.36), cf(0, 6, 0) * rot(20, 0, 14) * CFrame.Angles(0, index * PI / 16, 0) * cf(0, 0, -radius), ({ rgb(255, 170, 226), rgb(255, 226, 150), rgb(200, 150, 255) })[ring + 1], ring == 1)
			end
		end
	end,
}

-- Mosaik-Podest: drei Ringe aus Steinen, leuchtende Fugen, ein Stern in der Mitte, Edelsteine am Rand
local function podium(v: S, world: World)
	local a, b = world.Tile[1], world.Tile[2]
	for step = 0, 7 do -- sechzehneckiger Unterbau
		v:Box(vec(15.2, 0.44, 3.02), cf(0, -0.56, 0) * CFrame.Angles(0, step * PI / 8, 0), shade(a, -0.55))
		v:Box(vec(11.6, 0.3, 2.31), cf(0, -0.22, 0) * CFrame.Angles(0, step * PI / 8, 0), world.Glow, true)
	end
	for ring, info in { { 5.7, 4.55, 30 }, { 4.45, 3.3, 22 }, { 3.2, 2.2, 16 } } do
		local outer, inner, count = info[1], info[2], info[3]
		around(count, function(at, index)
			local tone = if (index + ring) % 2 == 0 then a else b
			local middle = (outer + inner) / 2
			v:Box(vec(2 * PI * middle / count * 0.95, 0.14, outer - inner - 0.05), at * cf(0, -0.07 - noise(index, ring) * 0.015, -middle), shade(tone, noise(index, ring * 3) * 0.16 - 0.08))
			if ring == 2 and index % 2 == 0 then
				v:Box(vec(0.34, 0.15, 0.34), at * cf(0, -0.05, -middle) * CFrame.Angles(0, PI / 4, 0), shade(b, 0.3))
			end
		end)
	end
	oct(v, cf(0, -0.08, 0), 2.1, 0.14, shade(a, -0.3))
	around(world.Arms, function(at, _)
		v:Box(vec(0.46, 0.14, 1.5), at * cf(0, -0.05, -0.95), b)
		v:Box(vec(0.3, 0.15, 0.3), at * cf(0, -0.045, -1.78) * CFrame.Angles(0, PI / 4, 0), world.Glow, true)
		v:Box(vec(0.13, 0.15, 1.3), at * cf(0, -0.045, -0.95), world.Glow, true)
	end)
	oct(v, cf(0, -0.06, 0), 0.5, 0.14, shade(b, 0.3))
	around(40, function(at, index) -- Randsteine
		v:Box(vec(1.12, 0.46, 0.62), at * cf(0, -0.36, -7.2), shade(a, -0.32 + index % 2 * 0.12))
		v:Box(vec(0.86, 0.1, 0.34), at * cf(0, -0.13, -7.2), shade(b, -0.1))
	end)
	around(8, function(at, _) -- Edelsteine in Fassungen
		oct(v, at * cf(0, -0.2, -7.2), 0.62, 0.5, shade(b, -0.35))
		oct(v, at * cf(0, 0.12, -7.2), 0.42, 0.26, world.Glow, true)
		oct(v, at * cf(0, 0.3, -7.2), 0.24, 0.16, shade(world.Glow, 0.5), true)
	end)
end

-- Stück Bergkette, 24 breit
local function ridge(v: S, world: World)
	local far = world.Far
	for peak = 0, 4 do
		local x, tall = -9.6 + peak * 4.8, 8 + noise(peak, #world.Peak + world.Arms) * 8
		local z = noise(peak, 5) * 2
		if world.Peak == "Hill" then
			for layer = 0, 6 do
				oct(v, cf(x, tall * 0.62 * (layer + 0.5) / 7, z), 5.4 * math.sqrt(1 - (layer / 7.3) ^ 2), tall * 0.62 / 6.8, shade(far, layer * 0.035 - 0.12))
			end
		elseif world.Peak == "Pyramid" then
			for layer = 0, 10 do
				v:Put(9.4 * (1 - layer / 11.4), tall / 10.8, 9.4 * (1 - layer / 11.4), x, tall * (layer + 0.5) / 11, z, shade(far, layer % 2 * 0.06 + layer * 0.015 - 0.12), false, 0, 30 + peak * 20, 0)
			end
		elseif world.Peak == "Shard" then
			for index = 0, 2 do
				local at = cf(x + index * 1.5 - 1.5, 0, z) * rot(0, index * 30, (index - 1) * -14)
				v:Spike(at, tall * (1.15 - math.abs(index - 1) * 0.35), 2.9, shade(far, index * 0.07 - 0.1), shade(far, 0.25))
			end
		else
			local top = if world.Peak == "Volcano" then 8 else 11
			for layer = 0, top do
				local share = layer / 12
				local tone = if world.Peak == "Mount" and layer > 7 then shade(far, 0.6) elseif world.Peak == "Volcano" and layer == top then rgb(255, 120, 40) else shade(far, noise(layer, peak) * 0.1 - 0.12 + share * 0.1)
				oct(v, cf(x + (noise(layer, peak) - 0.5) * 0.5, tall * (share + 0.04), z) * CFrame.Angles(0, layer * 0.5 + peak, 0), 5.2 * (1 - share) ^ 1.15 + 0.2, tall / 11.4, tone, world.Peak == "Volcano" and layer == top)
			end
		end
	end
end

-- Bauteile der grossen Finales und Zeichen (RevealFinales, RevealOpenings), Mitte im Ursprung.
-- Size ist die Grösse, die `put` als "normal" ansieht; Coarse: Teile der groben Fassung
type Skin = { Size: Vector3, Coarse: number, Build: (v: S) -> () }
local SKINS: { [string]: { [string]: Skin } } = {}

-- Blütenblatt-Abschnitt, 3 breit: Längsrippen mit Verlauf, gewölbt, helle Ränder
local function petalPiece(low: Color3, high: Color3): (v: S) -> ()
	return function(v)
		for column = -4, 4 do
			local side = column / 4
			local depth = -0.22 * side * side
			for row = 0, 5 do
				local tone = low:Lerp(high, row / 5 * 0.75 + math.abs(side) * 0.25)
				v:Put(0.36, 0.46, 0.3, column * 0.333, -1.08 + row * 0.433, depth, shade(tone, noise(column + 5, row) * 0.14 - 0.07 + column % 2 * 0.05))
			end
		end
		v:Put(0.1, 2.6, 0.42, 0, 0, 0, shade(high, 0.35))
		for index = -1, 1, 2 do
			for row = 0, 2 do
				v:Put(0.07, 1, 0.4, index * 0.5, -0.8 + row * 0.8, -0.05, shade(high, 0.25), false, 0, 0, -index * 38)
			end
			v:Put(0.1, 2.6, 0.24, index * 1.5, 0, -0.22, shade(high, 0.5))
		end
	end
end

SKINS.Meadow = {
	Sepal = { Size = vec(3, 2.6, 0.45), Coarse = 3, Build = petalPiece(rgb(52, 130, 50), rgb(140, 220, 90)) },
	PetalA = { Size = vec(3, 2.6, 0.45), Coarse = 3, Build = petalPiece(rgb(226, 60, 130), rgb(255, 176, 206)) },
	PetalB = { Size = vec(3, 2.6, 0.45), Coarse = 3, Build = petalPiece(rgb(255, 110, 160), rgb(255, 220, 232)) },
	PetalC = { Size = vec(3, 2.6, 0.45), Coarse = 3, Build = petalPiece(rgb(255, 160, 70), rgb(255, 240, 170)) },
	Twig = { Size = vec(2.4, 1, 1), Coarse = 3, Build = function(v) -- Stück Lichtranke mit Blättern und Blüte
		K.Tube(v, { vec(-1.3, 0, 0), vec(0, 0.3, 0.2), vec(1.3, 0, 0) }, 5, function()
			return 0.34
		end, function(index)
			return if index % 2 == 0 then rgb(80, 180, 60) else rgb(110, 210, 80)
		end)
		for index = 0, 3 do
			local side = if index % 2 == 0 then 1 else -1
			leaf(v, { vec(index * 0.6 - 1, 0.1, 0), vec(index * 0.6 - 0.8, side * 0.7, 0.2), vec(index * 0.6 - 0.3, side * 1.1, 0) }, 0.42, rgb(150, 240, 96))
		end
		petalFlower(v, cf(0.5, 0.35, -0.3) * rot(-90, 0, 0), 0.6, 5, rgb(255, 150, 200), rgb(255, 240, 140))
	end },
}

SKINS.Sakura = {
	Torii = { Size = vec(10, 9, 0.7), Coarse = 14, Build = function(v)
		local red, dark = rgb(226, 58, 62), rgb(52, 34, 44)
		for side = -1, 1, 2 do
			for row = 0, 8 do
				oct(v, cf(side * (3.7 - row * 0.05), -4 + row * 0.95, 0), 0.48 - row * 0.012, 0.97, shade(red, noise(row, side) * 0.14 - 0.1))
			end
			oct(v, cf(side * 3.72, -4.2, 0), 0.66, 0.7, dark)
			oct(v, cf(side * 3.4, 2.5, 0), 0.56, 0.2, rgb(255, 200, 90))
			-- Papierlaterne
			v:Put(0.07, 0.9, 0.07, side * 2, 1.4, 0, dark)
			for row = 0, 3 do
				oct(v, cf(side * 2, 0.15 + row * 0.24, 0), ({ 0.34, 0.46, 0.46, 0.34 })[row + 1], 0.22, rgb(255, 196, 120), true)
			end
			oct(v, cf(side * 2, 1.08, 0), 0.3, 0.12, dark)
			oct(v, cf(side * 2, -0.04, 0), 0.3, 0.12, dark)
		end
		v:Put(8.8, 0.55, 0.6, 0, 2, 0, red)
		v:Put(0.9, 1.4, 0.36, 0, 2.75, 0, dark)
		v:Put(0.66, 1.1, 0.46, 0, 2.75, 0, rgb(255, 214, 110))
		for column = -7, 7 do -- geschwungenes Dach
			local lift = (column / 7) ^ 2 * 0.62
			v:Put(0.76, 0.5, 0.86, column * 0.7, 3.6 + lift, 0, shade(red, column % 2 * 0.07))
			v:Put(0.76, 0.3, 1.2, column * 0.7, 3.98 + lift, 0, dark)
			v:Put(0.76, 0.12, 1.32, column * 0.7, 4.18 + lift, 0, rgb(98, 66, 84))
		end
		for column = -6, 6 do -- Seil
			v:Put(0.62, 0.3, 0.34, column * 0.52, 1.5 - math.cos(column / 6 * PI / 2) * 0.5, -0.3, if column % 2 == 0 then rgb(250, 240, 214) else rgb(226, 208, 166), false, 0, 0, column * 4)
		end
	end },
}

SKINS.Desert = {
	Step = { Size = vec(9.4, 1.35, 9.4), Coarse = 9, Build = function(v)
		local sand = rgb(222, 176, 100)
		v:Put(9.1, 1.3, 9.1, 0, 0, 0, shade(sand, -0.45))
		for side = 0, 3 do
			local face = CFrame.Angles(0, side * PI / 2, 0)
			for row = 0, 1 do
				for index = 0, 6 do
					v:Box(vec(1.26, 0.5, 0.5), face * cf((index - 3) * 1.33 + (row - 0.5) * 0.3, -0.32 + row * 0.56, -4.45 - noise(index, row + side) * 0.07), shade(sand, noise(index + side * 7, row) * 0.26 - 0.14))
				end
			end
			v:Box(vec(9.5, 0.2, 0.36), face * cf(0, 0.58, -4.6), rgb(255, 204, 74))
			v:Box(vec(9.6, 0.14, 0.4), face * cf(0, -0.62, -4.6), shade(sand, -0.25))
			for index = -2, 2 do -- leuchtende Schriftzeichen
				local at = face * cf(index * 1.7, -0.05, -4.76)
				v:Box(vec(0.16, 0.7, 0.1), at, rgb(70, 230, 236), true)
				v:Box(vec(0.6, 0.15, 0.1), at * cf(0, if index % 2 == 0 then 0.2 else -0.15, 0), rgb(70, 230, 236), true)
				if index % 2 == 0 then
					v:Box(vec(0.34, 0.34, 0.1), at * cf(0.3, -0.2, 0) * rot(0, 0, 45), rgb(70, 230, 236), true)
				end
			end
			v:Box(vec(0.7, 0.9, 0.7), face * cf(4.5, 0.1, -4.5), rgb(255, 196, 66))
			v:Box(vec(0.4, 0.4, 0.4), face * cf(4.5, 0.72, -4.5) * rot(0, 45, 0), rgb(255, 90, 90), true)
		end
		for index = 0, 24 do -- Pflaster obenauf
			v:Put(1.75, 0.12, 1.75, (index % 5 - 2) * 1.8, 0.62, (index // 5 - 2) * 1.8, shade(sand, noise(index, 4) * 0.2 - 0.02))
		end
	end },
}

SKINS.Candy = {
	Wall = { Size = vec(6.4, 5.8, 0.4), Coarse = 10, Build = function(v)
		local pink = rgb(255, 128, 194)
		v:Put(6.4, 5.8, 0.3, 0, 0, 0, pink)
		for stripe = -5, 5 do -- Streifen
			if math.abs(stripe) > 1 then
				v:Put(0.3, 5.7, 0.36, stripe * 0.56, 0, 0, if stripe % 2 == 0 then rgb(255, 170, 214) else rgb(246, 96, 172))
			end
		end
		for index = 0, 13 do -- Sterne und Punkte
			local side = if index % 2 == 0 then 1 else -1
			local x, y = side * (1.35 + noise(index, 1) * 1.4), -2.4 + (index // 2) * 0.78
			local tone = ({ rgb(255, 244, 150), WHITE, rgb(150, 236, 255) })[index % 3 + 1]
			v:Put(0.44, 0.44, 0.46, x, y, 0, tone, false, 0, 0, index * 20)
			v:Put(0.44, 0.44, 0.46, x, y, 0, tone, false, 0, 0, index * 20 + 45)
		end
		v:Put(1.3, 5.8, 0.52, 0, 0, 0, rgb(96, 204, 246)) -- Schleifenband
		v:Put(0.9, 5.8, 0.58, 0, 0, 0, rgb(160, 236, 255))
		v:Put(0.16, 5.8, 0.62, 0, 0, 0, WHITE, true)
		for side = -1, 1, 2 do
			v:Put(0.34, 5.8, 0.56, side * 3.08, 0, 0, rgb(255, 210, 90))
			v:Put(6.4, 0.34, 0.56, 0, side * 2.74, 0, rgb(255, 210, 90))
		end
	end },
	Lid = { Size = vec(7, 1.1, 7), Coarse = 14, Build = function(v)
		v:Put(7, 0.9, 7, 0, 0.05, 0, rgb(236, 78, 158))
		v:Put(6.3, 0.2, 6.3, 0, 0.54, 0, rgb(250, 116, 184))
		for side = 0, 3 do -- Zuckerguss läuft über den Rand
			local face = CFrame.Angles(0, side * PI / 2, 0)
			for index = -5, 5 do
				local long = 0.5 + noise(index, side) * 0.7
				v:Box(vec(0.62, long, 0.24), face * cf(index * 0.63, 0.55 - long / 2, -3.56), if index % 2 == 0 then WHITE else rgb(255, 236, 246))
			end
			v:Box(vec(7.1, 0.16, 0.5), face * cf(0, 0.58, -3.36), WHITE)
		end
		for turned = 0, 1 do
			local at = CFrame.Angles(0, turned * PI / 2, 0)
			v:Box(vec(1.3, 1.1, 7.3), at * cf(0, 0.09, 0), rgb(96, 204, 246))
			v:Box(vec(0.9, 1.1, 7.36), at * cf(0, 0.13, 0), rgb(160, 236, 255))
		end
		for index = 1, 30 do -- bunte Streusel
			v:Put(0.34, 0.14, 0.14, noise(index, 1) * 5.8 - 2.9, 0.68, noise(index, 2) * 5.8 - 2.9, ({ rgb(255, 230, 90), rgb(120, 230, 255), WHITE, rgb(170, 130, 255) })[index % 4 + 1], index % 3 == 0, 0, index * 50, 0)
		end
	end },
	Bow = { Size = vec(6, 3.4, 2), Coarse = 16, Build = function(v)
		local blue = rgb(110, 216, 255)
		for side = -1, 1, 2 do
			for loop = 0, 9 do -- Schlaufen
				local a = loop / 10 * 2 * PI
				local x, y = side * (1.55 - math.cos(a) * 1.4), 0.35 + math.sin(a) * 0.85 * (0.45 + (1 - math.cos(a)) * 0.3)
				v:Put(0.9, 0.3, 1.5 - math.abs(math.cos(a)) * 0.3, x, y, 0, shade(blue, math.sin(a) * 0.3), false, 0, 0, side * math.deg(a + PI / 2))
			end
			for step = 0, 4 do -- Bänder
				v:Put(0.62, 0.62, 0.9, side * (0.5 + step * 0.42), -0.2 - step * 0.3, -0.3, shade(blue, step % 2 * 0.25 - 0.1), false, 0, 0, side * -38)
			end
		end
		K.Ball(v, 0, 0.3, 0, 1.2, 1.2, 1.5, rgb(190, 246, 255))
		v:Put(0.4, 0.4, 0.4, 0, 0.3, -0.8, WHITE, true, 0, 0, 45)
	end },
}

SKINS.Snow = {
	Arm = { Size = vec(5, 6, 1), Coarse = 12, Build = function(v) -- Mitte 2.9 über dem Drehpunkt
		local ice, pale, deep = rgb(150, 220, 255), rgb(226, 246, 255), rgb(86, 168, 236)
		local function rod(at: CFrame, length: number, width: number)
			for step = 0, 1 do
				v:Box(vec(width, length, width * 0.62), at * CFrame.Angles(0, step * PI / 2, 0) * cf(0, length / 2, 0), if step == 0 then ice else deep)
			end
			v:Box(vec(width * 0.22, length * 0.96, width * 1.2), at * cf(0, length / 2, 0), pale, true)
			v:Spike(at * cf(0, length * 0.96, 0), width * 1.7, width * 0.95, pale, WHITE, true)
		end
		rod(cf(0, -2.9, 0), 5, 0.62)
		for level, info in { { 0.9, 0.8 }, { 1.9, 1.25 }, { 2.9, 2 }, { 3.8, 1.4 }, { 4.5, 0.8 } } do
			for side = -1, 1, 2 do
				local at = cf(0, info[1] - 2.9, 0) * rot(0, 0, -side * 58)
				rod(at, info[2], 0.36 - level * 0.02)
				if info[2] > 1.1 then
					for twig = -1, 1, 2 do
						rod(at * cf(0, info[2] * 0.55, 0) * rot(0, 0, twig * 55), info[2] * 0.36, 0.2)
					end
				end
			end
		end
		for ring = 0, 1 do -- Eisplättchen am Knoten
			v:Put(1.15 - ring * 0.4, 1.15 - ring * 0.4, 0.5 + ring * 0.2, 0, 0, 0, if ring == 0 then deep else pale, ring == 1, 0, 0, 45)
		end
	end },
}

SKINS.Reef = {
	Shell = { Size = vec(9, 3, 8.4), Coarse = 26, Build = function(v) -- Oberschale, Scharnier hinten (+Z)
		for rib = -9, 9 do
			local angle = rib * 0.105
			local at = cf(0, -1.4, 4) * CFrame.Angles(0, angle, 0)
			local long = 8.1 * (1 - math.abs(rib) / 9 * 0.2)
			for step = 0, 8 do
				local t = (step + 0.5) / 9
				local wide = 0.12 + t * long * 0.108
				local arch = math.sin(math.min(1, t * 1.02) * PI * 0.93) * 2.3 * (1 - (rib / 11) ^ 2) + 0.2
				local band = if step % 3 == 2 then 0.3 else 0
				local tone = rgb(255, 104, 112):Lerp(rgb(255, 214, 170), t * 0.8):Lerp(WHITE, band)
				v:Box(vec(wide, 0.42 + (rib % 2) * 0.22, long / 9 * 1.35), at * cf(0, arch, -t * long) * CFrame.Angles(math.cos(t * PI) * 0.75, 0, 0), shade(tone, (rib % 2) * 0.12 - 0.05))
			end
			if rib % 2 == 0 then
				K.Ball(v, 0, 0, 0, 0.6, 0.5, 0.6, rgb(255, 246, 226), false, at * cf(0, 0.42, -long * 0.99))
			end
		end
		K.Ball(v, 0, -1, 3.9, 3.2, 1.1, 1.4, rgb(236, 90, 104))
		for index = 1, 9 do -- Seepocken
			local at = cf(noise(index, 1) * 4 - 2, 0.75 + noise(index, 3) * 0.3, 1.6 - noise(index, 2) * 4.4)
			oct(v, at, 0.24 + noise(index, 4) * 0.12, 0.34, rgb(214, 226, 226))
			oct(v, at * cf(0, 0.14, 0), 0.12, 0.14, rgb(90, 255, 225), true)
		end
	end },
}

SKINS.Volcano = {
	Cone = { Size = vec(11, 7.4, 11), Coarse = 60, Build = function(v)
		local rock = rgb(78, 58, 64)
		for layer = 0, 12 do
			local radius = 5.2 * (1 - layer / 13) ^ 0.8 * 0.72 + 1.5
			local y = -3.6 + layer * 0.55
			oct(v, cf(0, y, 0) * CFrame.Angles(0, layer * 0.3, 0), radius * 0.93, 0.6, shade(rock, -0.3))
			local count = math.floor(radius * 4)
			around(count, function(at, index) -- einzelne Felsbrocken
				local size = 0.7 + noise(index, layer) * 0.6
				local river = (index / count * 5 + layer * 0.05) % 1
				if river > 0.17 then
					v:Box(vec(1.55, size, 0.9), CFrame.Angles(0, layer * 0.05, 0) * at * cf(0, y, -radius + 0.1 - noise(layer, index) * 0.26) * rot(noise(index, 3) * 24 - 4, noise(index, 6) * 30 - 15, noise(index, 9) * 30 - 15), shade(rock, noise(index, layer + 5) * 0.34 - 0.2))
				end
			end)
		end
		for stream = 0, 4 do -- Lavaströme in Rinnen
			for step = 0, 12 do
				local radius = 5.2 * (1 - step / 13) ^ 0.8 * 0.72 + 1.5
				local at = CFrame.Angles(0, stream * 2 * PI / 5 + 0.1 + math.sin(step * 0.7) * 0.05, 0) * cf(0, -3.6 + step * 0.55, -radius - 0.02)
				v:Box(vec(1.05 - step * 0.03, 0.72, 0.5), at, rgb(255, 88, 18), true)
				v:Box(vec(0.44, 0.74, 0.62), at * cf(math.sin(step * 1.7) * 0.16, 0, 0), rgb(255, 206, 84), true)
			end
		end
		around(14, function(at, index) -- Kraterrand
			v:Box(vec(0.86, 0.8 + noise(index, 2) * 0.7, 0.7), at * cf(0, 3.3, -1.95) * rot(-14, 0, noise(index, 4) * 20 - 10), shade(rock, noise(index, 7) * 0.2 - 0.05))
		end)
	end },
}

SKINS.Mushroom = {
	Cap = { Size = vec(9, 4.2, 9), Coarse = 30, Build = function(v)
		local base = rgb(196, 66, 214)
		for layer = 0, 13 do
			local radius = 4.5 * math.sqrt(1 - (layer / 14.4) ^ 2)
			for piece = 0, 3 do
				v:Box(vec(radius * 2, 0.31 - piece * 0.004, radius * 0.83), cf(0, -1.7 + layer * 0.28, 0) * CFrame.Angles(0, piece * PI / 4 + layer * 0.13, 0), shade(base:Lerp(rgb(255, 110, 190), layer / 14), piece * 0.05 - 0.08))
			end
		end
		around(26, function(at, index) -- Lamellen und Randtropfen
			v:Box(vec(0.12, 0.5, 2.8), at * cf(0, -1.95, -2.7), rgb(252, 214, 240))
			v:Box(vec(0.36, 0.36 + noise(index, 1) * 0.5, 0.36), at * cf(0, -2, -4.3), rgb(130, 255, 220), true)
		end)
		for index = 1, 26 do -- Tupfen mit Rand
			local t = index / 28
			local radius = 4.52 * math.sqrt(1 - (t * 0.93) ^ 2)
			local size = 0.5 + noise(index, 3) * 0.75
			local at = CFrame.Angles(0, index * 2.4, 0) * cf(0, -1.65 + t * 3.6, -radius) * CFrame.Angles(t * 1.25, 0, 0)
			for step = 0, 1 do
				v:Box(vec(size, size, 0.26), at * CFrame.Angles(0, 0, step * PI / 4), rgb(255, 240, 250))
			end
			v:Box(vec(size * 0.5, size * 0.5, 0.36), at, rgb(170, 255, 232), true)
		end
	end },
	Stalk = { Size = vec(3, 4.6, 3), Coarse = 12, Build = function(v)
		for column = 0, 13 do
			local angle = column / 14 * 2 * PI
			for row = 0, 5 do
				local radius = 1.12 + (row / 5 - 0.5) ^ 2 * 1.1
				v:Box(vec(0.62, 0.8, 0.5), CFrame.Angles(0, angle, 0) * cf(0, -1.95 + row * 0.78, -radius), shade(rgb(236, 222, 210), noise(column, row) * 0.16 - 0.12 + column % 2 * 0.06))
			end
		end
		oct(v, cf(0, 0, 0), 1.2, 4.5, rgb(206, 190, 180))
		for layer = 0, 2 do
			oct(v, cf(0, 0.9 - layer * 0.24, 0) * CFrame.Angles(0, layer * 0.3, 0), 1.5 + layer * 0.25, 0.2, shade(rgb(250, 236, 244), -layer * 0.06))
		end
	end },
}

SKINS.Crystal = {
	Gem = { Size = vec(1.4, 4.4, 1.4), Coarse = 8, Build = function(v)
		crystal(v, cf(0, -0.5, 0), 2.7, 1.05, rgb(170, 110, 255), rgb(255, 226, 255))
		crystal(v, cf(0, -0.4, 0) * rot(180, 0, 0), 1.8, 1.05, rgb(120, 100, 240), rgb(220, 200, 255))
		for index = 0, 5 do
			v:Box(vec(0.72, 0.16, 0.16), CFrame.Angles(0, index * PI / 3, 0) * cf(0, -0.45, -0.56), rgb(255, 214, 110))
		end
	end },
	GemRose = { Size = vec(1.4, 4.4, 1.4), Coarse = 8, Build = function(v)
		crystal(v, cf(0, -0.5, 0), 2.7, 1.05, rgb(255, 104, 206), rgb(255, 236, 250))
		crystal(v, cf(0, -0.4, 0) * rot(180, 0, 0), 1.8, 1.05, rgb(206, 80, 220), rgb(255, 200, 250))
		for index = 0, 5 do
			v:Box(vec(0.72, 0.16, 0.16), CFrame.Angles(0, index * PI / 3, 0) * cf(0, -0.45, -0.56), rgb(255, 214, 110))
		end
	end },
}

local function goldPlate(gold: Color3): (v: S) -> ()
	return function(v)
		-- Kissen mit hellen Kanten und einem Glanzstreifen, damit es wie poliertes Gold aussieht
		v:Put(1.98, 1.04, 0.5, 0, 0, 0.08, shade(gold, -0.12))
		v:Put(1.84, 0.9, 0.62, 0, 0, 0, shade(gold, 0.12))
		v:Put(1.56, 0.66, 0.72, 0, 0, 0, shade(gold, 0.28))
		v:Put(1.84, 0.1, 0.74, 0, 0.42, 0, rgb(255, 236, 140), true)
		v:Put(0.1, 0.84, 0.74, -0.88, 0, 0, rgb(255, 236, 140), true)
		v:Put(0.2, 0.62, 0.78, -0.45, 0, 0, shade(gold, 0.75), false, 0, 0, -24)
		v:Put(0.08, 0.62, 0.78, -0.2, 0, 0, shade(gold, 0.75), false, 0, 0, -24)
		for side = -1, 1, 2 do
			v:Put(0.16, 0.16, 0.82, side * 0.68, -0.24, 0, shade(gold, 0.6))
		end
		v:Put(0.26, 0.26, 0.84, 0.3, 0.02, 0, rgb(255, 90, 100), true, 0, 0, 45)
	end
end

SKINS.Golden = {
	Tile = { Size = vec(1.98, 1.04, 0.7), Coarse = 3, Build = goldPlate(rgb(255, 208, 64)) },
	TileDeep = { Size = vec(1.98, 1.04, 0.7), Coarse = 3, Build = goldPlate(rgb(250, 180, 40)) },
}
ShowBuilder.Skins = SKINS

ShowBuilder.Kinds = { "A", "B", "Podium", "Ridge" }
ShowBuilder.Worlds = WORLDS

function ShowBuilder.TemplateId(world: string, kind: string): string
	return `Show{world}{kind}`
end

function ShowBuilder.Sculpt(world: string, kind: string): S
	local v = Sculpt.new()
	local look, skin = WORLDS[world], SKINS[world] and SKINS[world][kind]
	if skin then
		skin.Build(v)
	elseif kind == "Podium" then
		podium(v, look)
	elseif kind == "Ridge" then
		ridge(v, look)
	elseif kind == "A" then
		look.A(v)
	else
		look.B(v)
	end
	return v
end

-- grobe Fassung: die Landschaft steht dutzendfach da, also wenige Teile
local COARSE = { A = 26, B = 26, Podium = 150, Ridge = 40 }

function ShowBuilder.Build(world: string, kind: string, scale: number): Model
	return Creature.Build(ShowBuilder.TemplateId(world, kind), function()
		return ShowBuilder.Sculpt(world, kind)
	end, scale, COARSE[kind] or SKINS[world][kind].Coarse)
end

-- Einzelteile eines Finale-Bauteils, die sich beliebig strecken lassen
export type Bit = { Part: BasePart, At: CFrame, Size: Vector3 }
function ShowBuilder.Bits(world: string, kind: string, parent: Instance): { Bit }
	local model = ShowBuilder.Build(world, kind, 1)
	local bits: { Bit } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 1 then
			table.insert(bits, { Part = item, At = item.CFrame, Size = item.Size })
		end
	end
	for _, bit in bits do
		bit.Part:ClearAllChildren()
		bit.Part.Anchored = true
		bit.Part.Transparency = 1
		bit.Part.Parent = parent
	end
	model:Destroy()
	return bits
end

-- alle Vorlagen für CreatureBake
function ShowBuilder.Each(each: (world: string, kind: string) -> ())
	for world in WORLDS do
		for _, kind in ShowBuilder.Kinds do
			each(world, kind)
		end
	end
	for world, list in SKINS do
		for kind in list do
			each(world, kind)
		end
	end
end

return ShowBuilder
