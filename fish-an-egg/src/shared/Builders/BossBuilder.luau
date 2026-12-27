--!strict
-- Die Bosse im See, aus kleinen Würfeln gebaut. y = 0 ist die Wasseroberfläche, vorne ist -Z.
local Creature = require(script.Parent.Creature)
local K = require(script.Parent.PetParts)
local Sculpt = require(script.Parent.Sculpt)

type S = Sculpt.Sculpt

local BossBuilder = {}

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local shade, rot, noise = Sculpt.Shade, Sculpt.Rot, Sculpt.Noise
local SCALE = 3.1
local MAX_PIECES = 320

-- Füllt den Bereich mit Würfeln, wo `solid` wahr ist (nur die Oberfläche). Gleiche Farben nebeneinander werden ein Quader.
local function voxels(v: S, low: Vector3, high: Vector3, cell: number, solid: (x: number, y: number, z: number) -> boolean, paint: (x: number, y: number, z: number) -> Color3)
	local nx, ny, nz = math.ceil((high.X - low.X) / cell), math.ceil((high.Y - low.Y) / cell), math.ceil((high.Z - low.Z) / cell)
	local filled: { [number]: boolean? } = {}
	local function key(i: number, j: number, k: number): number
		return ((k + 1) * (ny + 3) + j + 1) * (nx + 3) + i + 1
	end
	local function spot(i: number, j: number, k: number): (number, number, number)
		return low.X + (i + 0.5) * cell, low.Y + (j + 0.5) * cell, low.Z + (k + 0.5) * cell
	end
	for k = 0, nz do
		for j = 0, ny do
			for i = 0, nx do
				filled[key(i, j, k)] = if solid(spot(i, j, k)) then true else nil
			end
		end
	end
	for k = 0, nz do
		for j = 0, ny do
			local start, tone = 0, nil :: Color3?
			for i = 0, nx + 1 do
				local color: Color3? = nil
				if filled[key(i, j, k)] and not (filled[key(i - 1, j, k)] and filled[key(i + 1, j, k)] and filled[key(i, j - 1, k)] and filled[key(i, j + 1, k)] and filled[key(i, j, k - 1)] and filled[key(i, j, k + 1)]) then
					color = paint(spot(i, j, k))
				end
				if color ~= tone then
					if tone then
						local _, y, z = spot(i, j, k)
						local width = (i - start) * cell
						v:Box(vec(width, cell, cell), at(low.X + start * cell + width / 2, y, z), tone)
					end
					start, tone = i, color
				end
			end
		end
	end
end

local function inside(x: number, y: number, z: number, cx: number, cy: number, cz: number, rx: number, ry: number, rz: number): boolean
	return ((x - cx) / rx) ^ 2 + ((y - cy) / ry) ^ 2 + ((z - cz) / rz) ^ 2 < 1
end

-- Grosses, wütendes Auge auf der Vorderseite, rechts und links
local function eyes(v: S, x: number, y: number, z: number, size: number, color: Color3, lid: Color3, turn: number)
	v:Mirror(function()
		local frame = at(x, y, z) * rot(0, -turn, 0)
		v:Box(vec(size * 1.25, size * 1.05, 0.5), frame * at(0, 0, 0.12), shade(lid, -0.45))
		v:Box(vec(size, size * 0.86, 0.5), frame, K.White)
		v:Box(vec(size * 0.66, size * 0.78, 0.5), frame * at(-size * 0.1, 0, -0.07), color, true)
		v:Box(vec(size * 0.26, size * 0.72, 0.5), frame * at(-size * 0.1, 0, -0.13), K.Ink)
		v:Box(vec(size * 0.2, size * 0.2, 0.5), frame * at(size * 0.14, size * 0.24, -0.17), K.White, true)
		v:Box(vec(size * 1.5, size * 0.42, 0.8), frame * at(0, size * 0.52, -0.1) * rot(0, 0, 20), lid)
		v:Box(vec(size * 1.3, size * 0.16, 0.86), frame * at(0, size * 0.36, -0.12) * rot(0, 0, 20), shade(lid, -0.35))
	end)
end

-- Flosse aus Strahlen, die an der Spitze leuchten
local function fin(v: S, frame: CFrame, from: number, to: number, length: number, inner: Color3, outer: Color3, tip: Color3)
	v:Fan(frame, from, to, 12, function(t)
		return length * (0.62 + 0.38 * math.sin(math.pi * (0.2 + t * 0.7)))
	end, inner, outer, shade(inner, -0.35), tip, 3, true)
end

local builders: { [string]: (S) -> () } = {}

-- Tiefen-Schlund: riesiges Maul mit gebogenen Zähnen, darüber die leuchtende Angel
function builders.BossAbyss(v)
	local skin, dark, belly, glow = rgb(92, 58, 178), rgb(58, 34, 122), rgb(150, 112, 226), rgb(90, 255, 235)
	local light, inner, throat = shade(skin, 0.12), rgb(196, 42, 98), rgb(92, 12, 54)
	local function mouth(x: number, y: number, z: number): boolean
		return z < -0.4 and inside(x, y, z, 0, 1.35, -3.4, 3.05, 1.95, 3.1)
	end
	voxels(v, vec(-4.2, -2.1, -4.2), vec(4.2, 6.3, 5.6), 0.35, function(x, y, z)
		local body = inside(x, y, z, 0, 2.2, 0, 4, 3.7, 4) or inside(x, y, z, 0, 2, 3.2, 2.5, 2.3, 2.6)
		return body and not mouth(x, y, z) and not (y < 0.7 and z < -0.6)
	end, function(x, y, z)
		if z < -0.2 and inside(x, y, z, 0, 1.35, -3.4, 3.4, 2.3, 3.5) and (z > -2.9 or math.abs(x) < 2.6 and y < 2.9) then
			return if z > -1.4 then throat else inner
		elseif y < 0.4 then
			return belly
		end
		local spot = noise(x // 0.9, y // 0.9, z // 0.9)
		return if y > 4.6 or spot > 0.82 then dark elseif spot < 0.2 then light else skin
	end)
	-- Rand der Oberlippe mit Zähnen
	for index = -7, 7 do
		local angle = index / 7 * 1.32
		local x, z = math.sin(angle) * 3.15, -1.0 - math.cos(angle) * 2.75
		local y = 2.75 - math.abs(index) * 0.13
		v:Box(vec(0.62, 0.55, 0.7), at(x, y + 0.28, z) * rot(0, -math.deg(angle), 0), if index % 2 == 0 then dark else skin)
		v:Spike(at(x, y + 0.1, z) * rot(0, -math.deg(angle), 0) * rot(172, 0, 0), if index % 2 == 0 then 1.75 else 1.1, 0.46, K.Bone, K.White)
	end
	v:Mirror(function() -- leuchtende Punkte an der Seite und Kiemen
		for index = 0, 6 do
			local t = index / 6
			v:Put(0.34, 0.34 - t * 0.1, 0.34, 3.72 - t * t * 1.6, 3.2 - math.sin(t * 3) * 0.5, -0.8 + t * 5, glow, true)
			v:Put(0.24, 0.24, 0.24, 3.3 - t * t * 1.5, 4.3 - t * 0.9, 0 + t * 4, glow, true)
		end
		for index = 0, 2 do
			v:Put(0.24, 1.5 - index * 0.25, 0.2, 3.95 - index * 0.05, 1.6, 0.3 + index * 0.5, throat, false, 12)
		end
		v:Spike(at(2.5, 5.0, -1.2) * rot(-20, 0, -34), 1.5, 0.6, dark, glow, true)
		v:Spike(at(3.3, 4.2, 0.2) * rot(-6, 0, -52), 1.3, 0.55, dark, glow, true)
	end)
	eyes(v, 1.95, 4.15, -2.75, 1.25, rgb(255, 214, 60), dark, 28)
	K.Ridge(v, { vec(0, 5.8, -0.4), vec(0, 6.1, 1.6), vec(0, 4.2, 4.6) }, 8, function(t)
		return 2 - math.abs(t - 0.35) * 1.5
	end, 0.55, dark, glow, true, 24)

	v:Group("Jaw", at(0, 0.6, 0))
	voxels(v, vec(-4.2, -1.8, -4.9), vec(4.2, 0.75, 0.3), 0.35, function(x, y, z)
		return z < 0 and y < 0.7 and inside(x, y, z, 0, 0.7, -0.4, 3.85, 2.3, 4.25) and not inside(x, y, z, 0, 1.1, -0.6, 3.1, 1.75, 3.5)
	end, function(x, y, z)
		if inside(x, y, z, 0, 1.1, -0.6, 3.45, 2.1, 3.85) then
			return inner
		end
		return if y > 0.3 then dark elseif noise(x // 0.9, z // 0.9) > 0.75 then belly else skin
	end)
	for index = -6, 6 do
		local angle = index / 6 * 1.3
		v:Spike(at(math.sin(angle) * 3.45, 0.55, -0.5 - math.cos(angle) * 3.85) * rot(0, -math.deg(angle), 0) * rot(-10, 0, 0), if index % 2 == 0 then 1.15 else 1.8, 0.48, K.Bone, K.White)
	end
	K.Ball(v, 0, -0.35, -1.9, 2.3, 0.8, 3, rgb(255, 96, 140)) -- Zunge

	v:Group("Lure", at(0, 5.7, -1))
	K.Tube(v, { vec(0, 5.6, -0.8), vec(0, 8.8, -0.6), vec(0, 9.6, -4.4), vec(0, 7.7, -5.6) }, 13, function(t)
		return 0.62 - t * 0.34
	end, function(index)
		return if index % 3 == 0 then glow:Lerp(skin, 0.45) else dark
	end)
	K.Ball(v, 0, 7.1, -5.7, 1.5, 1.5, 1.5, glow, true)
	for index = 0, 5 do
		v:Spike(at(0, 7.1, -5.7) * rot(0, index * 60, 0) * rot(-112, 0, 0) * at(0, 0.6, 0), 0.9, 0.3, dark, glow, true)
	end

	v:Group("FinR", at(3.7, 1.8, 1))
	fin(v, at(3.6, 1.8, 1) * rot(0, -28, 0), 48, 128, 3.7, skin, belly, glow)
	v:MirrorGroup("FinL")
	v:Group("Tail", at(0, 2.2, 5.2))
	fin(v, at(0, 2.2, 5) * rot(0, -90, 0), 20, 160, 3.7, skin, belly, glow)
end

-- Karpfenkönig: bäumt sich golden aus dem Wasser auf, mit Krone, Kragen und langen Barteln
function builders.BossKing(v)
	local gold, deep, cream, red = rgb(255, 172, 34), rgb(222, 104, 18), rgb(255, 240, 206), rgb(226, 44, 62)
	local bright, gem = rgb(255, 206, 78), rgb(80, 225, 255)
	local function axis(y: number): number -- Mitte des Körpers je Höhe
		return 1.6 - math.sin(math.clamp((y + 2) / 8, 0, 1) * math.pi * 0.62) * 2.4
	end
	voxels(v, vec(-3.4, -2.1, -4.9), vec(3.4, 7.8, 4.9), 0.35, function(x, y, z)
		local t = math.clamp((y + 2) / 7.6, 0, 1)
		local r = 3 - t * 0.55
		local body = y < 5.8 and ((x / r) ^ 2 + ((z - axis(y)) / (r * 0.94)) ^ 2 < 1)
		local head = inside(x, y, z, 0, 5.5, -1.3, 2.75, 2.1, 3.1)
		return (body or head) and not inside(x, y, z, 0, 4.75, -4.3, 1.15, 0.85, 1.5)
	end, function(x, y, z)
		if inside(x, y, z, 0, 4.75, -4.3, 1.45, 1.15, 1.8) then
			return rgb(150, 24, 48)
		elseif z < axis(y) - 1.5 and y < 4.2 and math.abs(x) < 1.75 then
			return if (y // 0.7) % 2 == 0 then cream else shade(cream, -0.08) -- Bauch in Streifen
		elseif y > 4.4 then
			return if noise(x // 1.4, y // 1.4, z // 1.4) > 0.8 then red else gold
		end
		-- Schuppen: versetzte Reihen
		local row = y // 0.7
		local side = math.atan2(x, z - axis(y)) * 5 + row % 2 * 0.5
		if noise(side // 3, row // 3) > 0.8 then
			return red
		end
		return if side % 1 < 0.28 then deep elseif row % 2 == 0 then gold else bright
	end)
	for index = 0, 9 do -- dicke Lippen
		local angle = index / 10 * math.pi * 2
		v:Put(0.72, 0.62, 0.9, math.cos(angle) * 1.25, 4.75 + math.sin(angle) * 0.92, -4.15, if index % 2 == 0 then rgb(255, 128, 96) else rgb(246, 108, 84))
	end
	eyes(v, 1.75, 6.1, -3.35, 1.5, gem, deep, 30)
	v:Mirror(function()
		v:Put(0.3, 2.2, 1.5, 2.72, 5.0, -0.6, deep, false, 10) -- Kiemendeckel
		v:Put(0.34, 1.6, 0.9, 2.78, 5.0, -0.7, bright, false, 10)
	end)
	-- Königlicher Kragen mit Edelsteinen
	for index = 0, 19 do
		local frame = at(0, 3.35, axis(3.35)) * rot(0, index * 18, 0) * at(0, 0, -2.75)
		v:Box(vec(0.98, 0.95, 0.5), frame * rot(-14, 0, 0), if index % 2 == 0 then red else shade(red, -0.12))
		v:Box(vec(1.0, 0.36, 0.62), frame * at(0, 0.55, 0.02), K.White)
		v:Box(vec(1.0, 0.3, 0.62), frame * at(0, -0.55, -0.1), K.Gold)
		if index % 4 == 0 then
			v:Box(vec(0.6, 0.6, 0.6), frame * at(0, 0, -0.1) * rot(0, 0, 45), gem, true)
		end
	end
	K.Ridge(v, { vec(0, 6.6, 1.4), vec(0, 3.6, 3.2), vec(0, 0.2, 4.6) }, 9, function(t)
		return 2.3 - t * 0.9
	end, 0.7, red, bright, false, 50)

	v:Group("Lure", at(0, 7.3, -1.2)) -- Krone
	for index = 0, 11 do
		local frame = at(0, 7.6, -1.2) * rot(-6, 0, 0) * rot(0, index * 30, 0) * at(0, 0, -1.7)
		v:Box(vec(0.96, 0.8, 0.4), frame, if index % 2 == 0 then K.Gold else rgb(255, 214, 96))
		v:Box(vec(1.0, 0.24, 0.52), frame * at(0, -0.4, 0), rgb(214, 132, 20))
		if index % 2 == 0 then
			v:Spike(frame * at(0, 0.3, 0) * rot(8, 0, 0), 1.7, 0.66, K.Gold)
			v:Box(vec(0.48, 0.48, 0.48), frame * at(0, 2.0, 0.24) * rot(0, 0, 45), if index % 4 == 0 then gem else rgb(255, 70, 110), true)
		else
			v:Box(vec(0.42, 0.42, 0.5), frame * at(0, 0.02, -0.06) * rot(0, 0, 45), rgb(255, 70, 110), true)
		end
	end

	v:Group("FinR", at(2.5, 2, 0.4))
	fin(v, at(2.4, 2.1, 0.4) * rot(0, -16, 0), 52, 132, 4.2, gold, red, bright)
	v:MirrorGroup("FinL")
	v:Group("Jaw", at(0, 4.4, -4)) -- Barteln
	v:Mirror(function()
		K.Horn(v, { vec(1.1, 4.5, -4.3), vec(3.2, 5.2, -5.4), vec(4.2, 2.8, -4.8), vec(5.4, 3.6, -5) }, 11, 0.42, 0.14, gold, deep, bright, true)
		K.Horn(v, { vec(0.7, 4.0, -4.4), vec(1.4, 2.8, -5.8), vec(2.2, 1.4, -4.8), vec(3, 1.8, -5.6) }, 9, 0.36, 0.12, gold, deep, bright, true)
	end)
	v:Group("Tail", at(0, 0.2, 7.6)) -- die Schwanzflosse ragt hinten aus dem Wasser
	fin(v, at(0, -0.4, 7.4) * rot(0, -90, 0) * rot(0, 0, 0), -34, 74, 4.6, gold, red, bright)
end

-- Stachel-Titan: aufgeblasene Kugel voller Stacheln, in den Rissen glüht es
function builders.BossPuffer(v)
	local top, low, cream, glow = rgb(232, 74, 48), rgb(250, 128, 58), rgb(255, 236, 200), rgb(255, 196, 50)
	local dark = rgb(120, 28, 40)
	local middle = vec(0, 2.7, 0)
	voxels(v, vec(-4.4, -2.1, -4.4), vec(4.4, 7.2, 4.4), 0.35, function(x, y, z)
		return inside(x, y, z, 0, 2.7, 0, 4.3, 4.3, 4.2) and not inside(x, y, z, 0, 2.2, -4.4, 1.5, 0.85, 1.3)
	end, function(x, y, z)
		if inside(x, y, z, 0, 2.2, -4.4, 1.8, 1.15, 1.7) then
			return rgb(110, 14, 36)
		end
		local wave = math.sin(x * 1.7) * 0.35 + math.sin(z * 2.1) * 0.3
		if y < 1.7 + wave then
			return cream
		elseif noise(x // 1.2, y // 1.2, z // 1.2) > 0.84 then
			return dark
		end
		return if y > 4.4 + wave then top else low
	end)
	for index = 0, 95 do -- Stacheln gleichmässig auf der Kugel
		local y = 1 - (index + 0.5) / 96 * 2
		local r, angle = math.sqrt(1 - y * y), index * 2.39996
		local normal = vec(math.cos(angle) * r, y, math.sin(angle) * r)
		local face = normal.Z < -0.62 and normal.Y > -0.5 and normal.Y < 0.62 and math.abs(normal.X) < 0.72
		if not face and middle.Y + normal.Y * 4.2 > -1 then
			local color = if normal.Y > 0.3 then dark elseif normal.Y > -0.2 then top else shade(cream, -0.14)
			local spot = Sculpt.Along(middle + normal * 4.0, normal)
			v:Spike(spot, 1.5 + noise(index, 3) * 0.9, 0.62, color, glow, true)
			v:Box(vec(0.95, 0.3, 0.95), spot * at(0, 0.14, 0), shade(color, -0.2))
		end
	end
	for branch = 0, 4 do -- glühende Risse
		local x, y = (branch - 2) * 1.1, 6.2
		for step = 0, 6 do
			x += (noise(branch, step) - 0.5) * 0.9
			y -= 0.32
			local z = -math.sqrt(math.max(0, 4.28 ^ 2 - x * x - (y - 2.7) ^ 2))
			if z < -0.6 then
				v:Put(0.3, 0.42, 0.3, x, y, z, glow, true, 0, 0, (noise(step, branch) - 0.5) * 70)
			end
		end
	end
	eyes(v, 1.95, 3.95, -3.55, 1.7, rgb(120, 255, 90), dark, 26)
	v:Group("Jaw", at(0, 2.2, -3.4))
	for index = 0, 11 do -- Lippen
		local angle = index / 12 * math.pi * 2
		v:Put(0.85, 0.5, 0.9, math.cos(angle) * 1.6, 2.2 + math.sin(angle) * 0.98, -4.0, if index % 2 == 0 then rgb(255, 150, 130) else rgb(240, 126, 112))
	end
	for index = -1, 1, 2 do -- vier Schneidezähne
		v:Put(0.95, 0.75, 0.4, index * 0.5, 2.68, -4.15, K.Bone)
		v:Put(0.9, 0.62, 0.4, index * 0.48, 1.78, -4.1, shade(K.Bone, -0.06))
	end
	v:Group("Lure", at(0, 6.8, 0.4)) -- Rückenflosse
	fin(v, at(0, 6.5, 0.6) * rot(0, -90, 0), -10, 80, 3.3, low, top, glow)
	v:Group("FinR", at(4.1, 2.4, -0.6))
	fin(v, at(4.1, 2.4, -0.6) * rot(0, -24, 0), 46, 134, 3.0, low, top, glow)
	v:MirrorGroup("FinL")
	v:Group("Tail", at(0, 2.6, 4.2))
	fin(v, at(0, 2.6, 4.1) * rot(0, -90, 0), 40, 140, 3.4, low, top, glow)
end

-- Grosse Gruppen in Scheiben teilen, sonst sind sie zu viel für das Verschmelzen auf dem Server
local function slice(v: S)
	for _, group in table.clone(v.Groups) do
		local pieces = group.Pieces
		if #pieces > MAX_PIECES then
			table.sort(pieces, function(a, b)
				return a.At.Position.Y < b.At.Position.Y
			end)
			group.Pieces = table.move(pieces, 1, MAX_PIECES, 1, {})
			for first = MAX_PIECES + 1, #pieces, MAX_PIECES do
				v:Group(group.Name .. first, group.Pivot)
				table.move(pieces, first, math.min(first + MAX_PIECES - 1, #pieces), 1, v.Current.Pieces)
			end
		end
	end
end

function BossBuilder.Sculpt(id: string): Sculpt.Sculpt
	local v = Sculpt.new()
	builders[id](v)
	slice(v)
	return v:Scale(SCALE, Vector3.zero)
end

function BossBuilder.Build(id: string): Model
	return Creature.Build(id, function()
		return BossBuilder.Sculpt(id)
	end, 1, 1100)
end

return BossBuilder
