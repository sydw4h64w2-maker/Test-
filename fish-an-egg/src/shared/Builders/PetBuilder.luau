--!strict
-- Baut Pets aus Voxel-Körperplänen. Blickrichtung -Z, Füße auf y = 0.
-- Animierbare Gelenke: Head, Tail, WingL, WingR, LegFL, LegFR, LegBL, LegBR, ArmL, ArmR
local Config = require(script.Parent.Parent.Config)
local Voxel = require(script.Parent.Voxel)

type V = Voxel.Voxel
type Pet = typeof(Config.Pets.Bunny)

local PetBuilder = {}

local DARK = Color3.fromRGB(25, 22, 32)
local WHITE = Color3.fromRGB(255, 255, 255)
local vec = Vector3.new
local deg = math.rad

local function shade(color: Color3, amount: number): Color3
	return if amount < 0 then color:Lerp(DARK, -amount) else color:Lerp(WHITE, amount)
end

local function rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(deg(x), deg(y), deg(z))
end

local function eyes(v: V, x: number, y: number, z: number, size: number)
	v:Pair(vec(size, size * 1.3, 0.12), vec(x, y, z), DARK)
	v:Pair(vec(size * 0.45, size * 0.5, 0.06), vec(x - size * 0.15, y + size * 0.3, z - 0.07), WHITE)
end

local function wings(v: V, pivot: Vector3, reach: number, membrane: Color3, bone: Color3, tip: Color3, neon: boolean, feathered: boolean)
	for _, side in { -1, 1 } do
		v:Group(if side == -1 then "WingL" else "WingR", vec(pivot.X * side, pivot.Y, pivot.Z))
		local count = 5
		for index = 1, count do
			local fraction = index / count
			local x = (pivot.X + reach * (index - 0.5) / count) * side
			local y = pivot.Y + math.sin(fraction * math.pi * 0.75) * reach * 0.42
			local depth = if feathered then 1.2 + fraction * 1.5 else 2.7 - fraction * 1.3
			local width = reach / count + 0.04
			v:Box(vec(width, 0.34, 0.4), vec(x, y + 0.08, pivot.Z), bone)
			v:Box(vec(width, 0.16, depth), vec(x, y, pivot.Z + 0.2 + depth / 2), membrane)
			-- leuchtende Hinterkante / Federspitzen
			v:Box(vec(width * 0.72, 0.18, 0.45), vec(x, y, pivot.Z + 0.35 + depth), tip, { Neon = neon })
		end
		v:Box(vec(0.3, 0.75, 0.3), vec((pivot.X + reach) * side, pivot.Y + reach * 0.36, pivot.Z), tip, { Neon = neon })
	end
	v:Group()
end

local function crystals(v: V, positions: { Vector3 }, color: Color3, neon: boolean)
	for index, position in positions do
		local tilt = rot(12 * (index % 3 - 1), 45, 14 * (index % 2 * 2 - 1))
		v:Box(vec(0.32, 1.05, 0.32), position, color, { Neon = neon, Rotation = tilt })
		v:Box(vec(0.2, 0.55, 0.2), position + vec(0.3, -0.2, 0.15), shade(color, 0.4), { Neon = neon, Rotation = tilt })
	end
end

------------------------------------------------------------------- Vierbeiner

local function quad(v: V, pet: Pet, neon: boolean)
	local f = pet.Features
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent
	local leg = if f.Tall then 1.7 else 1.05
	local bodyY = leg + 0.75

	-- Rumpf
	v:Box(vec(1.9, 1.5, 2.9), vec(0, bodyY, 0.1), p)
	v:Box(vec(1.6, 0.2, 2.5), vec(0, bodyY + 0.8, 0.1), shade(p, -0.14))
	v:Box(vec(1.5, 0.22, 2.4), vec(0, bodyY - 0.8, 0.1), s)
	v:Box(vec(1.4, 1.15, 0.2), vec(0, bodyY - 0.12, -1.42), s)

	-- Beine
	for _, info in { { "LegFL", -0.62, -0.95 }, { "LegFR", 0.62, -0.95 }, { "LegBL", -0.62, 1.1 }, { "LegBR", 0.62, 1.1 } } :: { { any } } do
		local name, x, z = info[1], info[2], info[3]
		v:Group(name, vec(x, leg, z))
		v:Box(vec(0.58, leg - 0.2, 0.62), vec(x, 0.2 + (leg - 0.2) / 2, z), shade(p, -0.08))
		v:Box(vec(0.68, 0.36, 0.8), vec(x, 0.18, z - 0.06), s)
	end
	v:Group()

	-- Mähne
	if f.Mane then
		v:Box(vec(2.35, 2.0, 0.7), vec(0, bodyY + 0.42, -1.1), shade(p, -0.25))
		v:Box(vec(1.7, 0.6, 0.9), vec(0, bodyY + 1.35, -0.75), shade(p, -0.25))
		v:Pair(vec(0.35, 0.8, 0.4), vec(1.2, bodyY - 0.2, -1.2), shade(p, -0.35), { Rotation = rot(0, 0, 20) })
	end

	-- Kopf
	local headY = bodyY + (if f.Tall then 1.7 else 1.15)
	local headZ = -1.75
	if f.Tall then
		v:Box(vec(0.95, 1.6, 0.95), vec(0, bodyY + 0.8, -1.2), p, { Rotation = rot(-14, 0, 0) })
	end
	v:Group("Head", vec(0, headY - 0.5, headZ + 0.6))
	v:Box(vec(1.9, 1.6, 1.55), vec(0, headY, headZ), p)
	v:Box(vec(1.5, 0.2, 1.2), vec(0, headY + 0.86, headZ + 0.05), shade(p, -0.14))
	v:Box(vec(1.0, 0.68, 0.6), vec(0, headY - 0.36, headZ - 0.98), s)
	v:Box(vec(0.36, 0.24, 0.16), vec(0, headY - 0.12, headZ - 1.3), DARK)
	v:Pair(vec(0.42, 0.5, 0.16), vec(0.8, headY - 0.38, headZ - 0.76), s)
	eyes(v, 0.56, headY + 0.2, headZ - 0.8, 0.34)

	if f.Ears == "Long" then
		v:Pair(vec(0.44, 1.7, 0.34), vec(0.45, headY + 1.55, headZ + 0.1), p, { Rotation = rot(8, 0, -7) })
		v:Pair(vec(0.22, 1.25, 0.08), vec(0.45, headY + 1.5, headZ - 0.1), a, { Rotation = rot(8, 0, -7) })
	else
		v:Pair(vec(0.62, 0.55, 0.36), vec(0.6, headY + 1.05, headZ + 0.1), p)
		v:Pair(vec(0.36, 0.45, 0.3), vec(0.66, headY + 1.45, headZ + 0.1), shade(p, -0.2))
		v:Pair(vec(0.3, 0.42, 0.08), vec(0.6, headY + 1.05, headZ - 0.12), if neon then s else a)
	end
	if f.Marks then
		v:Box(vec(0.26, 0.5, 0.1), vec(0, headY + 0.5, headZ - 0.8), a, { Neon = neon })
		v:Pair(vec(0.34, 0.14, 0.1), vec(0.72, headY - 0.14, headZ - 0.82), a, { Neon = neon })
	end
	if f.Horns then
		v:Pair(vec(0.34, 0.8, 0.34), vec(0.5, headY + 1.3, headZ - 0.35), DARK, { Rotation = rot(20, 0, -18) })
		v:Pair(vec(0.22, 0.5, 0.22), vec(0.66, headY + 1.85, headZ - 0.2), a, { Neon = neon, Rotation = rot(-10, 0, -8) })
	end
	if f.Antlers then
		v:Pair(vec(0.24, 1.5, 0.24), vec(0.65, headY + 1.6, headZ + 0.1), shade(p, -0.3), { Rotation = rot(0, 0, -24) })
		v:Pair(vec(0.2, 0.9, 0.2), vec(1.35, headY + 2.2, headZ + 0.1), a, { Neon = neon, Rotation = rot(0, 0, -50) })
		v:Pair(vec(0.2, 0.95, 0.2), vec(0.85, headY + 2.65, headZ + 0.1), a, { Neon = neon, Rotation = rot(0, 0, 8) })
		v:Pair(vec(0.2, 0.6, 0.2), vec(0.75, headY + 1.7, headZ - 0.3), a, { Neon = neon, Rotation = rot(-40, 0, 0) })
	end
	v:Group()

	-- Schwanz
	local tailBase = vec(0, bodyY + 0.3, 1.5)
	v:Group("Tail", tailBase)
	if f.Tail == "Puff" then
		v:Box(vec(0.85, 0.85, 0.7), tailBase + vec(0, 0.15, 0.3), s)
	elseif f.Tail == "Thin" then
		v:Box(vec(0.34, 0.34, 1.1), tailBase + vec(0, 0.2, 0.5), p, { Rotation = rot(-25, 0, 0) })
		v:Box(vec(0.34, 1.1, 0.34), tailBase + vec(0, 0.95, 1.0), p)
		v:Box(vec(0.4, 0.42, 0.4), tailBase + vec(0, 1.6, 1.0), a, { Neon = neon })
	elseif f.Tail == "Flame" then
		v:Box(vec(0.7, 0.7, 0.9), tailBase + vec(0, 0.2, 0.4), p)
		v:Box(vec(0.85, 1.0, 0.8), tailBase + vec(0, 0.65, 1.05), a, { Neon = true })
		v:Box(vec(0.55, 0.8, 0.55), tailBase + vec(0.1, 1.45, 1.2), shade(a, 0.3), { Neon = true })
		v:Box(vec(0.3, 0.55, 0.3), tailBase + vec(-0.05, 2.05, 1.25), shade(a, 0.6), { Neon = true })
	else
		local spread: { number } = if f.Tail == "Multi" then { -32, 0, 32 } else { 0 }
		for _, angle in spread do
			local turn = CFrame.new(tailBase) * rot(0, angle, 0)
			local function segment(size: Vector3, offset: Vector3, color: Color3, glow: boolean)
				v:Box(size, (turn * CFrame.new(offset)).Position, color, { Rotation = rot(0, angle, 0), Neon = glow })
			end
			segment(vec(0.6, 0.6, 0.8), vec(0, 0.15, 0.35), p, false)
			segment(vec(0.9, 0.9, 1.0), vec(0, 0.45, 1.05), p, false)
			segment(vec(0.72, 0.78, 0.6), vec(0, 0.8, 1.75), if neon then a else s, neon)
		end
	end
	v:Group()

	if f.Crystals then
		crystals(v, { vec(0.35, bodyY + 1.15, -0.4), vec(-0.35, bodyY + 1.2, 0.3), vec(0.2, bodyY + 1.05, 1.0) }, a, neon)
	end
	if f.Marks then
		for _, z in { -0.55, 0.2, 0.95 } do
			v:Pair(vec(0.1, 0.72, 0.22), vec(0.97, bodyY + 0.15, z), a, { Neon = neon, Rotation = rot(20, 0, 0) })
		end
	end
end

------------------------------------------------------------------- Drache

local function dragon(v: V, pet: Pet, neon: boolean)
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent
	local dark = shade(p, -0.3)

	v:Box(vec(2.3, 2.0, 3.3), vec(0, 2.35, 0.2), p)
	v:Box(vec(1.7, 0.3, 2.9), vec(0, 1.28, 0.2), s)
	for index = 0, 3 do
		v:Box(vec(1.5, 0.34, 0.2), vec(0, 1.55 + index * 0.4, -1.5), if index % 2 == 0 then s else shade(s, -0.12))
	end
	-- Schuppen an den Flanken
	for _, offset in { vec(1.17, 2.9, -0.7), vec(1.17, 2.3, -0.1), vec(1.17, 2.9, 0.5), vec(1.17, 2.3, 1.1) } do
		v:Pair(vec(0.12, 0.45, 0.45), offset, dark, { Rotation = rot(45, 0, 0) })
	end

	for _, info in { { "LegFL", -0.95, -0.85 }, { "LegFR", 0.95, -0.85 }, { "LegBL", -0.95, 1.25 }, { "LegBR", 0.95, 1.25 } } :: { { any } } do
		local name, x, z = info[1], info[2], info[3]
		v:Group(name, vec(x, 1.6, z))
		v:Box(vec(0.85, 1.3, 1.0), vec(x, 1.1, z), dark)
		v:Box(vec(0.95, 0.5, 1.2), vec(x, 0.25, z - 0.12), p)
		for _, claw in { -0.3, 0, 0.3 } do
			v:Box(vec(0.18, 0.2, 0.3), vec(x + claw, 0.1, z - 0.82), s)
		end
	end
	v:Group()

	-- Hals und Kopf
	v:Box(vec(1.3, 1.5, 1.2), vec(0, 3.45, -1.45), p, { Rotation = rot(-25, 0, 0) })
	v:Group("Head", vec(0, 3.9, -1.7))
	v:Box(vec(1.8, 1.35, 1.7), vec(0, 4.45, -2.2), p)
	v:Box(vec(1.3, 0.55, 1.1), vec(0, 4.35, -3.5), p)
	v:Box(vec(1.2, 0.3, 1.0), vec(0, 3.93, -3.35), s)
	v:Pair(vec(0.18, 0.14, 0.2), vec(0.32, 4.68, -3.95), DARK)
	v:Pair(vec(0.14, 0.24, 0.14), vec(0.48, 4.08, -3.95), WHITE)
	v:Pair(vec(0.12, 0.42, 0.42), vec(0.92, 4.65, -2.65), a, { Neon = true })
	v:Pair(vec(0.14, 0.36, 0.14), vec(0.93, 4.65, -2.7), DARK)
	v:Pair(vec(0.2, 0.2, 0.8), vec(0.8, 5.0, -2.6), dark)
	v:Pair(vec(0.4, 0.4, 1.0), vec(0.6, 5.2, -1.4), s, { Rotation = rot(28, 0, 0) })
	v:Pair(vec(0.28, 0.28, 0.9), vec(0.65, 5.7, -0.65), a, { Neon = neon, Rotation = rot(38, 0, 0) })
	v:Pair(vec(0.5, 0.7, 0.14), vec(1.15, 4.3, -1.6), a, { Neon = neon, Rotation = rot(0, -30, 20) })
	if pet.Features.Crown then
		for index = 0, 4 do
			local angle = index / 5 * math.pi * 2
			v:Box(vec(0.24, 0.7, 0.24), vec(math.cos(angle) * 0.75, 6.4, -2.1 + math.sin(angle) * 0.75), a, { Neon = true })
		end
	end
	v:Group()

	-- Rückenstacheln
	for index = 0, 4 do
		local size = 0.75 - math.abs(index - 1.5) * 0.12
		v:Box(vec(0.26, size, size), vec(0, 3.45, -0.95 + index * 0.62), a, { Neon = neon, Rotation = rot(45, 0, 0) })
	end

	wings(v, vec(1.0, 3.2, -0.6), 4.2, s, dark, a, neon, false)

	-- Schwanz verjüngt sich zur Speerspitze
	v:Group("Tail", vec(0, 2.2, 1.7))
	for index = 0, 3 do
		local width = 1.35 - index * 0.27
		v:Box(vec(width, width, 0.95), vec(0, 2.15 - index * 0.22, 2.2 + index * 0.85), if index % 2 == 0 then p else dark)
	end
	v:Box(vec(0.95, 0.24, 0.95), vec(0, 1.45, 5.55), a, { Neon = neon, Rotation = rot(0, 45, 0) })
	v:Group()
end

------------------------------------------------------------------- Phönix

local function bird(v: V, pet: Pet, neon: boolean)
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent

	v:Box(vec(1.7, 1.9, 2.1), vec(0, 2.5, 0), p)
	v:Box(vec(1.35, 1.4, 0.3), vec(0, 2.35, -1.1), s)
	v:Box(vec(1.0, 0.3, 0.12), vec(0, 2.65, -1.28), a, { Neon = neon })
	v:Box(vec(0.7, 0.3, 0.12), vec(0, 2.2, -1.28), a, { Neon = neon })
	v:Box(vec(1.3, 0.7, 1.3), vec(0, 1.35, 0.15), shade(p, -0.18))
	v:Pair(vec(0.22, 0.95, 0.22), vec(0.42, 0.6, 0.1), s)
	v:Pair(vec(0.55, 0.18, 0.75), vec(0.42, 0.09, -0.08), s)

	v:Group("Head", vec(0, 3.4, -0.4))
	v:Box(vec(1.1, 0.7, 1.0), vec(0, 3.65, -0.45), p)
	v:Box(vec(1.45, 1.3, 1.4), vec(0, 4.5, -0.65), p)
	v:Box(vec(0.55, 0.42, 0.75), vec(0, 4.35, -1.65), Color3.fromRGB(255, 200, 70))
	v:Box(vec(0.4, 0.3, 0.3), vec(0, 4.1, -1.88), Color3.fromRGB(235, 160, 40))
	eyes(v, 0.48, 4.7, -1.38, 0.3)
	for index = 0, 3 do
		local crest = vec(0, 5.35 + index * 0.18, -0.95 + index * 0.45)
		v:Box(vec(0.28, 0.95 + index * 0.12, 0.34), crest, if index % 2 == 0 then a else s, { Neon = neon and index % 2 == 0, Rotation = rot(24 + index * 9, 0, 0) })
	end
	v:Group()

	wings(v, vec(0.8, 3.0, -0.4), 4.4, p, s, a, neon, true)

	-- drei lange Schweiffedern
	v:Group("Tail", vec(0, 2.3, 1.0))
	for _, angle in { -26, 0, 26 } do
		local turn = CFrame.new(0, 2.3, 0.9) * rot(8, angle, 0)
		for index = 0, 4 do
			local color = p:Lerp(s, index / 4)
			local spot = turn * CFrame.new(0, 0, 0.5 + index * 0.75)
			v:Box(vec(0.55 - index * 0.04, 0.24, 0.8), spot.Position, color, { Rotation = rot(8, angle, 0) })
		end
		local tip = turn * CFrame.new(0, 0.05, 4.45)
		v:Box(vec(0.75, 0.3, 0.75), tip.Position, a, { Neon = neon, Rotation = rot(8, angle + 45, 0) })
	end
	v:Group()
end

------------------------------------------------------------------- Eule

local function owl(v: V, pet: Pet, neon: boolean)
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent
	v:Box(vec(2.1, 2.2, 1.8), vec(0, 1.5, 0), p)
	for row = 0, 2 do
		for column = -1, 1 do
			v:Box(vec(0.42, 0.34, 0.14), vec(column * 0.52, 0.85 + row * 0.5, -0.92), if (row + column) % 2 == 0 then s else shade(s, -0.18))
		end
	end
	v:Pair(vec(0.55, 0.3, 0.7), vec(0.5, 0.15, -0.45), a)
	v:Group("Head", vec(0, 2.6, 0))
	v:Box(vec(2.3, 1.7, 1.9), vec(0, 3.35, 0), p)
	v:Pair(vec(0.98, 1.02, 0.16), vec(0.53, 3.4, -0.98), s)
	v:Pair(vec(0.66, 0.68, 0.1), vec(0.53, 3.4, -1.08), a, { Neon = neon })
	v:Pair(vec(0.36, 0.4, 0.1), vec(0.5, 3.4, -1.14), DARK)
	v:Pair(vec(0.14, 0.14, 0.06), vec(0.42, 3.52, -1.2), WHITE)
	v:Box(vec(0.34, 0.5, 0.4), vec(0, 3.0, -1.15), Color3.fromRGB(255, 190, 60))
	v:Pair(vec(0.5, 0.75, 0.4), vec(0.85, 4.4, 0), shade(p, -0.18), { Rotation = rot(0, 0, -20) })
	v:Group()
	for _, side in { -1, 1 } do
		v:Group(if side == -1 then "WingL" else "WingR", vec(1.05 * side, 2.4, 0))
		v:Box(vec(0.34, 1.7, 1.4), vec(1.22 * side, 1.6, 0.1), shade(p, -0.18))
		v:Box(vec(0.38, 0.4, 1.0), vec(1.24 * side, 0.75, 0.3), s)
	end
	v:Group("Tail", vec(0, 0.9, 0.9))
	v:Box(vec(1.2, 0.26, 1.0), vec(0, 0.75, 1.25), shade(p, -0.25), { Rotation = rot(18, 0, 0) })
	v:Group()
end

------------------------------------------------------------------- Fisch (schwebt)

local function fish(v: V, pet: Pet, neon: boolean)
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent
	local y = 2.3
	v:Box(vec(1.5, 1.7, 2.4), vec(0, y, 0), p)
	v:Box(vec(1.2, 1.3, 0.9), vec(0, y, -1.55), p)
	v:Box(vec(1.1, 1.2, 0.9), vec(0, y, 1.5), p)
	v:Box(vec(1.56, 0.7, 0.9), vec(0, y + 0.55, -0.3), s)
	v:Box(vec(1.18, 0.75, 0.7), vec(0, y + 0.3, 1.5), s)
	v:Box(vec(1.24, 0.6, 0.55), vec(0, y + 0.4, -1.6), s)
	eyes(v, 0.36, y + 0.12, -2.02, 0.3)
	v:Box(vec(0.5, 0.16, 0.12), vec(0, y - 0.35, -2.03), shade(s, -0.3))
	v:Pair(vec(0.12, 0.12, 0.7), vec(0.55, y - 0.5, -2.1), a)
	v:Box(vec(0.2, 0.9, 1.6), vec(0, y + 1.15, 0.1), a, { Neon = neon, Rotation = rot(-10, 0, 0) })
	for _, side in { -1, 1 } do
		v:Group(if side == -1 then "WingL" else "WingR", vec(0.75 * side, y - 0.4, -0.4))
		v:Box(vec(1.1, 0.16, 0.9), vec(1.2 * side, y - 0.45, -0.2), a, { Neon = neon })
		v:Box(vec(0.6, 0.16, 0.7), vec(1.85 * side, y - 0.45, 0.15), s)
	end
	v:Group("Tail", vec(0, y, 1.9))
	v:Box(vec(0.3, 0.7, 0.8), vec(0, y, 2.2), p)
	v:Box(vec(0.2, 1.5, 0.8), vec(0, y + 0.55, 2.9), a, { Neon = neon, Rotation = rot(-28, 0, 0) })
	v:Box(vec(0.2, 1.5, 0.8), vec(0, y - 0.55, 2.9), s, { Rotation = rot(28, 0, 0) })
	v:Group()
end

------------------------------------------------------------------- Golem

local function golem(v: V, pet: Pet, neon: boolean)
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent
	local glow = neon or pet.Features.Glow == true
	local dark = shade(p, -0.25)
	v:Box(vec(3.0, 2.0, 1.9), vec(0, 3.1, 0), p)
	v:Box(vec(2.0, 0.9, 1.5), vec(0, 1.75, 0), dark)
	v:Pair(vec(1.0, 0.7, 1.5), vec(1.35, 4.2, 0), s, { Rotation = rot(0, 0, -10) })
	v:Box(vec(0.8, 0.8, 0.16), vec(0, 3.25, -0.96), a, { Neon = glow, Rotation = rot(0, 0, 45) })
	v:Pair(vec(0.16, 0.95, 0.12), vec(0.85, 2.9, -0.96), a, { Neon = glow, Rotation = rot(0, 0, 30) })
	v:Box(vec(0.16, 0.6, 0.12), vec(0.15, 2.45, -0.96), a, { Neon = glow })
	v:Group("Head", vec(0, 4.1, -0.2))
	v:Box(vec(1.5, 1.2, 1.4), vec(0, 4.75, -0.35), p)
	v:Box(vec(1.6, 0.35, 0.5), vec(0, 5.15, -0.95), dark)
	v:Pair(vec(0.36, 0.26, 0.12), vec(0.36, 4.8, -1.08), a, { Neon = true })
	v:Box(vec(1.1, 0.4, 0.4), vec(0, 4.3, -0.95), s)
	v:Group()
	for _, side in { -1, 1 } do
		v:Group(if side == -1 then "ArmL" else "ArmR", vec(1.8 * side, 3.8, 0))
		v:Box(vec(0.9, 1.5, 1.0), vec(2.0 * side, 3.1, 0), dark)
		v:Box(vec(1.2, 1.4, 1.3), vec(2.1 * side, 1.7, -0.1), p)
		v:Box(vec(0.3, 0.7, 1.34), vec(2.1 * side, 1.7, -0.12), a, { Neon = glow })
	end
	for _, info in { { "LegFL", -0.7 }, { "LegFR", 0.7 } } :: { { any } } do
		local name, x = info[1], info[2]
		v:Group(name, vec(x, 1.4, 0))
		v:Box(vec(1.0, 1.0, 1.1), vec(x, 0.85, 0), p)
		v:Box(vec(1.15, 0.4, 1.4), vec(x, 0.2, -0.1), dark)
	end
	v:Group()
	crystals(v, { vec(0.95, 4.75, 0.6), vec(-0.95, 4.8, 0.5), vec(0, 4.4, 0.9) }, a, glow)
end

local PLANS: { [string]: (V, Pet, boolean) -> () } = {
	Quad = quad, Dragon = dragon, Bird = bird, Owl = owl, Fish = fish, Golem = golem,
}

-- Körperpläne unterscheiden sich stark in der Größe; das hier gleicht sie an.
local PLAN_SCALE = { Quad = 1, Dragon = 0.72, Bird = 0.74, Owl = 0.9, Fish = 0.95, Golem = 0.78 }

function PetBuilder.Build(petId: string, scale: number?): Model
	local pet = Config.Pets[petId]
	local rarity = Config.Rarities[pet.Rarity]
	local v = Voxel.new(petId, (scale or 1) * rarity.Scale * PLAN_SCALE[pet.Plan])
	PLANS[pet.Plan](v, pet, rarity.Neon)
	if rarity.Particles > 0 then
		v:Group("Aura", vec(0, 2.6, 0))
		local aura = v:Box(vec(2.5, 2.5, 2.5), vec(0, 2.6, 0), pet.Accent, { Transparency = 1, Name = "AuraPart" })
		v:Sparkle(aura, pet.Accent, rarity.Particles)
		v:Glow(aura, pet.Accent, 8 + rarity.Order, 1)
		v:Group()
	end
	return v.Model
end

return PetBuilder
