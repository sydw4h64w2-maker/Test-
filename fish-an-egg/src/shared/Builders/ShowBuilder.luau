--!strict
-- Fein gebaute Kulissen für die Schlüpf-Filme (client/Films), je Welt A und B: etwa 10 hoch, y = 0 ist der Boden.
-- Verschmolzen werden sie von CreatureBake. Welten ohne Eintrag bauen ihre Kulissen direkt im Film.
local Creature = require(script.Parent.Creature)
local K = require(script.Parent.PetParts)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt
type World = { A: (v: S) -> (), B: (v: S) -> () }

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

local WORLDS: { [string]: World } = {}

WORLDS.Meadow = {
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

ShowBuilder.Kinds = { "A", "B" }
ShowBuilder.Worlds = WORLDS

function ShowBuilder.TemplateId(world: string, kind: string): string
	return `Show{world}{kind}`
end

function ShowBuilder.Sculpt(world: string, kind: string): S
	local v = Sculpt.new()
	local look = WORLDS[world]
	if kind == "A" then
		look.A(v)
	else
		look.B(v)
	end
	return v
end

-- grobe Fassung: die Landschaft steht dutzendfach da, also wenige Teile
local COARSE = 26

function ShowBuilder.Build(world: string, kind: string, scale: number): Model
	return Creature.Build(ShowBuilder.TemplateId(world, kind), function()
		return ShowBuilder.Sculpt(world, kind)
	end, scale, COARSE)
end

-- alle Vorlagen für CreatureBake
function ShowBuilder.Each(each: (world: string, kind: string) -> ())
	for world in WORLDS do
		for _, kind in ShowBuilder.Kinds do
			each(world, kind)
		end
	end
end

return ShowBuilder
