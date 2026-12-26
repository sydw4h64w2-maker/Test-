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

-- Grosse Augen: Lidrand, farbige Iris, zwei Glanzpunkte
local function eyes(v: V, x: number, y: number, z: number, size: number, iris: Color3, neon: boolean)
	v:Pair(vec(size * 1.2, size * 1.6, 0.1), vec(x, y, z + 0.02), DARK)
	v:Pair(vec(size * 0.8, size * 0.62, 0.06), vec(x, y - size * 0.36, z - 0.05), iris, { Neon = neon })
	v:Pair(vec(size * 0.5, size * 0.5, 0.06), vec(x - size * 0.18, y + size * 0.4, z - 0.06), WHITE)
	v:Pair(vec(size * 0.22, size * 0.22, 0.06), vec(x + size * 0.28, y - size * 0.18, z - 0.08), WHITE)
end

-- Fellbüschel: schräg stehende kleine Voxel, gespiegelt
local function tufts(v: V, points: { Vector3 }, color: Color3, size: number)
	for index, point in points do
		v:Pair(vec(size, size * 1.7, size), point, color, { Rotation = rot(18, 0, -22 - index % 2 * 14) })
	end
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
	v:Soft(vec(2.0, 1.6, 3.0), vec(0, bodyY, 0.1), p, 0.2)
	v:Box(vec(1.6, 0.2, 2.5), vec(0, bodyY + 0.8, 0.1), shade(p, -0.14))
	v:Box(vec(1.5, 0.22, 2.4), vec(0, bodyY - 0.8, 0.1), s)
	v:Box(vec(1.4, 1.15, 0.2), vec(0, bodyY - 0.12, -1.44), s)
	v:Box(vec(1.0, 0.4, 0.2), vec(0, bodyY - 0.5, -1.52), shade(s, 0.35))
	v:Box(vec(0.6, 0.4, 0.2), vec(0, bodyY + 0.2, -1.52), shade(s, 0.35))
	tufts(v, { vec(1.0, bodyY - 0.55, -0.5), vec(1.0, bodyY - 0.6, 0.2), vec(1.0, bodyY - 0.55, 0.9) }, shade(p, -0.16), 0.26)
	for index = 0, 2 do
		v:Box(vec(0.42, 0.24, 0.42), vec(0, bodyY + 0.9, -0.6 + index * 0.75), shade(p, -0.24), { Rotation = rot(0, 45, 0) })
	end

	-- Beine
	for _, info in { { "LegFL", -0.62, -0.95 }, { "LegFR", 0.62, -0.95 }, { "LegBL", -0.62, 1.1 }, { "LegBR", 0.62, 1.1 } } :: { { any } } do
		local name, x, z = info[1], info[2], info[3]
		v:Group(name, vec(x, leg, z))
		v:Box(vec(0.58, leg - 0.2, 0.62), vec(x, 0.2 + (leg - 0.2) / 2, z), shade(p, -0.08))
		v:Box(vec(0.7, 0.36, 0.82), vec(x, 0.18, z - 0.06), s)
		v:Box(vec(0.66, 0.16, 0.7), vec(x, 0.46, z), shade(s, -0.15))
		for _, toe in { -0.2, 0, 0.2 } do
			v:Box(vec(0.13, 0.17, 0.1), vec(x + toe, 0.12, z - 0.48), shade(s, -0.4))
		end
	end
	v:Group()

	-- Mähne: drei Lagen Fellzacken rund um den Hals, dazu ein Brustlatz
	if f.Mane then
		local center = vec(0, bodyY + 0.62, -1.0)
		for layer = 0, 2 do
			local count, radius = 12 - layer * 2, 1.34 - layer * 0.2
			local color = if layer == 0 then shade(p, -0.28) elseif layer == 1 then shade(p, 0.12) else shade(s, 0.1)
			for index = 0, count - 1 do
				local turn = rot(0, 0, (index + layer % 2 * 0.5) * 360 / count)
				local spot = CFrame.new(center + vec(0, 0, 0.55 - layer * 0.5)) * turn * CFrame.new(0, radius, 0) * rot(42 - layer * 6, 0, 0)
				v:Box(vec(0.62, 1.25 - layer * 0.18, 0.4), spot.Position, color, { Rotation = spot.Rotation })
			end
		end
		for index = 0, 2 do
			local size = 1.0 - index * 0.24
			v:Box(vec(size, size, 0.3), vec(0, bodyY - 0.05 - index * 0.38, -1.62 + index * 0.08), shade(s, 0.35 - index * 0.12), { Rotation = rot(0, 0, 45) })
		end
	end

	-- Kopf
	local headY = bodyY + (if f.Tall then 1.7 else 1.15)
	local headZ = -1.75
	if f.Tall then
		v:Box(vec(0.95, 1.6, 0.95), vec(0, bodyY + 0.8, -1.2), p, { Rotation = rot(-14, 0, 0) })
	end
	v:Group("Head", vec(0, headY - 0.5, headZ + 0.6))
	v:Soft(vec(2.1, 1.75, 1.7), vec(0, headY + 0.03, headZ), p, 0.2)
	tufts(v, { vec(1.02, headY - 0.45, headZ + 0.1), vec(1.04, headY - 0.1, headZ + 0.35) }, s, 0.28)
	v:Box(vec(0.3, 0.5, 0.3), vec(0, headY + 1.0, headZ - 0.35), shade(p, -0.2), { Rotation = rot(24, 0, 0) })
	v:Box(vec(1.5, 0.2, 1.2), vec(0, headY + 0.86, headZ + 0.05), shade(p, -0.14))
	v:Box(vec(1.0, 0.68, 0.6), vec(0, headY - 0.36, headZ - 0.98), s)
	v:Box(vec(0.38, 0.24, 0.16), vec(0, headY - 0.1, headZ - 1.3), DARK)
	v:Box(vec(0.12, 0.08, 0.05), vec(-0.08, headY - 0.05, headZ - 1.39), WHITE)
	v:Box(vec(0.07, 0.2, 0.06), vec(0, headY - 0.33, headZ - 1.29), DARK)
	v:Pair(vec(0.28, 0.08, 0.06), vec(0.16, headY - 0.46, headZ - 1.29), DARK)
	v:Pair(vec(0.36, 0.2, 0.08), vec(0.76, headY - 0.2, headZ - 0.86), Color3.fromRGB(255, 150, 160):Lerp(p, 0.35))
	v:Pair(vec(0.42, 0.5, 0.16), vec(0.8, headY - 0.38, headZ - 0.76), s)
	eyes(v, 0.56, headY + 0.24, headZ - 0.87, 0.36, a, neon)
	if f.Mane then
		v:Pair(vec(0.72, 0.24, 0.16), vec(0.56, headY + 0.56, headZ - 0.94), shade(p, -0.45), { Rotation = rot(0, 0, 20) })
		v:Pair(vec(0.14, 0.26, 0.12), vec(0.3, headY - 0.74, headZ - 1.2), WHITE)
	end

	if f.Ears == "Long" then
		v:Pair(vec(0.44, 1.7, 0.34), vec(0.45, headY + 1.55, headZ + 0.1), p, { Rotation = rot(8, 0, -7) })
		v:Pair(vec(0.22, 1.25, 0.08), vec(0.45, headY + 1.5, headZ - 0.1), a, { Rotation = rot(8, 0, -7) })
	elseif f.Ears ~= "None" then
		v:Pair(vec(0.62, 0.55, 0.36), vec(0.6, headY + 1.05, headZ + 0.1), p)
		v:Pair(vec(0.36, 0.45, 0.3), vec(0.66, headY + 1.45, headZ + 0.1), shade(p, -0.2))
		v:Pair(vec(0.3, 0.42, 0.08), vec(0.6, headY + 1.05, headZ - 0.12), if neon then s else a)
	end
	if f.Marks then
		v:Box(vec(0.26, 0.5, 0.1), vec(0, headY + 0.52, headZ - 0.88), a, { Neon = neon })
		v:Pair(vec(0.34, 0.14, 0.1), vec(0.74, headY + 0.66, headZ - 0.88), a, { Neon = neon })
	end
	if f.Horn then
		-- gedrehtes Einhorn
		for index = 0, 4 do
			local size = 0.5 - index * 0.09
			v:Box(vec(size, 0.36, size), vec(0, headY + 1.05 + index * 0.32, headZ - 0.5 - index * 0.1), if index % 2 == 0 then a else shade(a, 0.6), { Neon = true, Rotation = rot(-16, index * 24, 0) })
		end
	end
	if f.Cap then
		-- Pilzhut mit Punkten
		for layer = 0, 3 do
			local width = 3 - layer * 0.62
			local color = if layer == 0 then shade(a, -0.2) else shade(a, (layer - 1) * 0.08)
			v:Box(vec(width, 0.36, width * 0.7), vec(0, headY + 1.05 + layer * 0.34, headZ + 0.1), color)
			v:Box(vec(width * 0.7, 0.36, width), vec(0, headY + 1.05 + layer * 0.34, headZ + 0.1), color)
		end
		for _, spot in { vec(0.6, 1.5, -1.1), vec(-0.75, 1.42, -1.1), vec(1.2, 1.5, 0.2), vec(-1.2, 1.5, 0.4), vec(0, 2.3, 0) } do
			v:Box(vec(0.42, 0.42, 0.42), vec(spot.X, headY + spot.Y, headZ + 0.1 + spot.Z), WHITE)
		end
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

	if f.Hump then
		for _, z in { -0.45, 0.85 } do
			v:Soft(vec(1.2, 1, 0.95), vec(0, bodyY + 1.1, z), shade(p, 0.1), 0.2)
		end
		v:Box(vec(2.2, 0.3, 0.8), vec(0, bodyY + 0.95, 0.2), a)
		v:Pair(vec(0.14, 1.1, 0.8), vec(1.08, bodyY + 0.4, 0.2), a)
		v:Pair(vec(0.16, 0.2, 0.86), vec(1.1, bodyY - 0.1, 0.2), Color3.fromRGB(255, 205, 70))
	end
	if f.Shell then
		for layer = 0, 3 do
			local width = 2.9 - layer * 0.55
			v:Box(vec(width, 0.42, width * 1.2), vec(0, bodyY + 0.3 + layer * 0.4, 0.2), if layer % 2 == 0 then a else shade(a, 0.16))
		end
		for _, spot in { vec(0, 1.75, 0.2), vec(0.75, 1.35, 0.2), vec(-0.75, 1.35, 0.2), vec(0, 1.35, 1.1), vec(0, 1.35, -0.7) } do
			v:Box(vec(0.6, 0.24, 0.6), vec(0, bodyY, 0) + spot, shade(a, 0.4), { Rotation = rot(0, 45, 0) })
		end
	end
	if f.Crystals then
		crystals(v, { vec(0.35, bodyY + 1.15, -0.4), vec(-0.35, bodyY + 1.2, 0.3), vec(0.2, bodyY + 1.05, 1.0) }, a, neon)
	end
	if f.Marks then
		for _, z in { -0.55, 0.2, 0.95 } do
			v:Pair(vec(0.1, 0.72, 0.22), vec(1.02, bodyY + 0.15, z), a, { Neon = neon, Rotation = rot(20, 0, 0) })
		end
	end
end

------------------------------------------------------------------- Drache

local function dragon(v: V, pet: Pet, neon: boolean)
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent
	local dark = shade(p, -0.3)

	v:Soft(vec(2.4, 2.1, 3.4), vec(0, 2.35, 0.2), p, 0.24)
	v:Pair(vec(0.5, 1.1, 1.3), vec(1.12, 2.45, -0.75), shade(p, 0.12))
	v:Pair(vec(0.12, 0.4, 0.4), vec(1.4, 2.7, -0.75), a, { Neon = neon, Rotation = rot(45, 0, 0) })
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
	v:Soft(vec(1.95, 1.5, 1.85), vec(0, 4.45, -2.2), p, 0.2)
	v:Box(vec(0.7, 0.18, 1.0), vec(0, 5.24, -2.3), dark)
	v:Box(vec(0.34, 0.34, 0.2), vec(0, 4.95, -3.12), a, { Neon = neon, Rotation = rot(0, 0, 45) })
	for index = 0, 2 do
		v:Pair(vec(0.12, 0.2, 0.12), vec(0.5, 4.02, -3.0 - index * 0.32), WHITE)
		v:Box(vec(0.5 - index * 0.1, 0.3, 0.26), vec(0, 4.65, -3.05 - index * 0.34), if index % 2 == 0 then dark else p)
	end
	v:Box(vec(1.3, 0.55, 1.1), vec(0, 4.35, -3.5), p)
	v:Box(vec(1.2, 0.3, 1.0), vec(0, 3.93, -3.35), s)
	v:Pair(vec(0.18, 0.14, 0.2), vec(0.32, 4.68, -3.95), DARK)
	v:Pair(vec(0.14, 0.24, 0.14), vec(0.48, 4.08, -3.95), WHITE)
	v:Pair(vec(0.1, 0.56, 0.62), vec(0.98, 4.62, -2.62), DARK)
	v:Pair(vec(0.1, 0.42, 0.44), vec(1.02, 4.62, -2.65), a, { Neon = true })
	v:Pair(vec(0.1, 0.38, 0.13), vec(1.06, 4.62, -2.7), DARK)
	v:Pair(vec(0.08, 0.13, 0.13), vec(1.08, 4.74, -2.54), WHITE)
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
	for index = 0, 3 do
		v:Box(vec(0.2, 0.46 - index * 0.06, 0.46 - index * 0.06), vec(0, 2.9 - index * 0.35, 2.2 + index * 0.85), a, { Neon = neon, Rotation = rot(45, 0, 0) })
	end
	v:Box(vec(0.95, 0.24, 0.95), vec(0, 1.45, 5.55), a, { Neon = neon, Rotation = rot(0, 45, 0) })
	v:Group()
end

------------------------------------------------------------------- Phönix

local function bird(v: V, pet: Pet, neon: boolean)
	local p, s, a = pet.Primary, pet.Secondary, pet.Accent

	v:Soft(vec(1.85, 2.0, 2.2), vec(0, 2.5, 0), p, 0.24)
	tufts(v, { vec(0.92, 2.0, -0.6), vec(0.92, 1.9, 0), vec(0.92, 2.0, 0.6) }, s, 0.3)
	v:Box(vec(1.35, 1.4, 0.3), vec(0, 2.35, -1.1), s)
	-- gefiederte Brust
	for row = 0, 3 do
		for column = 0, 2 - row % 2 do
			local x = (column - (2 - row % 2) / 2) * 0.42
			v:Box(vec(0.34, 0.34, 0.12), vec(x, 1.95 + row * 0.33, -1.28), if row % 2 == 0 then a else shade(s, 0.3), { Neon = neon and row % 2 == 0, Rotation = rot(0, 0, 45) })
		end
	end
	v:Box(vec(1.3, 0.7, 1.3), vec(0, 1.35, 0.15), shade(p, -0.18))
	v:Pair(vec(0.22, 0.95, 0.22), vec(0.42, 0.6, 0.1), s)
	v:Pair(vec(0.55, 0.18, 0.75), vec(0.42, 0.09, -0.08), s)

	v:Group("Head", vec(0, 3.4, -0.4))
	v:Box(vec(1.1, 0.7, 1.0), vec(0, 3.65, -0.45), p)
	v:Soft(vec(1.6, 1.45, 1.5), vec(0, 4.5, -0.65), p, 0.2)
	tufts(v, { vec(0.8, 4.05, -0.4), vec(0.84, 4.3, -0.05) }, s, 0.26)
	v:Box(vec(0.55, 0.42, 0.75), vec(0, 4.35, -1.65), Color3.fromRGB(255, 200, 70))
	v:Box(vec(0.4, 0.3, 0.3), vec(0, 4.1, -1.88), Color3.fromRGB(235, 160, 40))
	eyes(v, 0.48, 4.68, -1.43, 0.3, a, neon)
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
	v:Soft(vec(2.2, 2.3, 1.9), vec(0, 1.5, 0), p, 0.24)
	for row = 0, 2 do
		for column = -1, 1 do
			v:Box(vec(0.42, 0.34, 0.14), vec(column * 0.52, 0.85 + row * 0.5, -0.92), if (row + column) % 2 == 0 then s else shade(s, -0.18))
		end
	end
	v:Pair(vec(0.55, 0.3, 0.7), vec(0.5, 0.15, -0.45), a)
	v:Group("Head", vec(0, 2.6, 0))
	v:Soft(vec(2.4, 1.8, 2.0), vec(0, 3.35, 0), p, 0.24)
	v:Box(vec(0.3, 0.6, 0.12), vec(0, 3.95, -1.02), shade(s, -0.1), { Rotation = rot(0, 0, 45) })
	v:Pair(vec(0.9, 0.2, 0.2), vec(0.55, 3.98, -1.05), shade(p, -0.3), { Rotation = rot(0, 0, 14) })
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
	v:Soft(vec(1.6, 1.8, 2.5), vec(0, y, 0), p, 0.22)
	v:Soft(vec(1.3, 1.4, 1.0), vec(0, y, -1.55), p, 0.16)
	for index = 0, 5 do
		v:Pair(vec(0.08, 0.3, 0.3), vec(0.81, y - 0.45 + index % 2 * 0.4, -0.75 + index * 0.32), shade(p, -0.14), { Rotation = rot(45, 0, 0) })
	end
	v:Box(vec(1.1, 1.2, 0.9), vec(0, y, 1.5), p)
	v:Box(vec(1.56, 0.7, 0.9), vec(0, y + 0.55, -0.3), s)
	v:Box(vec(1.18, 0.75, 0.7), vec(0, y + 0.3, 1.5), s)
	v:Box(vec(1.24, 0.6, 0.55), vec(0, y + 0.4, -1.6), s)
	eyes(v, 0.36, y + 0.12, -2.06, 0.32, a, neon)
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
	v:Soft(vec(3.1, 2.1, 2.0), vec(0, 3.1, 0), p, 0.24)
	v:Box(vec(1.2, 1.2, 0.12), vec(0, 3.25, -0.97), dark, { Rotation = rot(0, 0, 45) })
	v:Pair(vec(0.9, 0.3, 1.2), vec(1.35, 4.62, 0), Color3.fromRGB(110, 175, 80):Lerp(s, 0.6))
	v:Box(vec(1.6, 0.4, 1.7), vec(0, 2.05, 0), s)
	v:Box(vec(2.0, 0.9, 1.5), vec(0, 1.75, 0), dark)
	v:Pair(vec(1.0, 0.7, 1.5), vec(1.35, 4.2, 0), s, { Rotation = rot(0, 0, -10) })
	v:Box(vec(0.8, 0.8, 0.16), vec(0, 3.25, -1.03), a, { Neon = glow, Rotation = rot(0, 0, 45) })
	v:Pair(vec(0.16, 0.95, 0.12), vec(0.95, 2.9, -1.0), a, { Neon = glow, Rotation = rot(0, 0, 30) })
	v:Box(vec(0.16, 0.6, 0.12), vec(0.15, 2.4, -1.0), a, { Neon = glow })
	v:Group("Head", vec(0, 4.1, -0.2))
	v:Soft(vec(1.6, 1.3, 1.5), vec(0, 4.75, -0.35), p, 0.16)
	v:Box(vec(1.6, 0.35, 0.5), vec(0, 5.15, -0.95), dark)
	v:Pair(vec(0.36, 0.26, 0.12), vec(0.36, 4.8, -1.12), a, { Neon = true })
	v:Box(vec(1.1, 0.4, 0.4), vec(0, 4.3, -0.95), s)
	v:Group()
	for _, side in { -1, 1 } do
		v:Group(if side == -1 then "ArmL" else "ArmR", vec(1.8 * side, 3.8, 0))
		v:Box(vec(0.9, 1.5, 1.0), vec(2.0 * side, 3.1, 0), dark)
		v:Soft(vec(1.3, 1.5, 1.4), vec(2.1 * side, 1.7, -0.1), p, 0.18)
		for finger = -1, 1 do
			v:Box(vec(0.3, 0.4, 0.4), vec((2.1 + finger * 0.38) * side, 0.85, -0.4), dark)
		end
		v:Box(vec(0.3, 0.7, 1.46), vec(2.1 * side, 1.7, -0.12), a, { Neon = glow })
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

local BASE_SCALE = 1.15

function PetBuilder.Build(petId: string, scale: number?): Model
	local pet = Config.Pets[petId]
	local rarity = Config.Rarities[pet.Rarity]
	local v = Voxel.new(petId, (scale or 1) * BASE_SCALE * rarity.Scale * PLAN_SCALE[pet.Plan])
	PLANS[pet.Plan](v, pet, rarity.Neon)
	local neonColor = pet.Accent
	if rarity.Order >= 5 then
		-- Legendär und höher: kreisende Splitter; ab Mythisch Heiligenschein, Geheim mit Runenring am Boden
		local unscaled = 1 / PLAN_SCALE[pet.Plan]
		local function ring(name: string, y: number, radius: number, count: number, size: Vector3, spin: number, tilt: CFrame)
			v:Group("Orbit" .. name, vec(0, y, 0))
			v._joint:SetAttribute("Spin", spin)
			for index = 1, count do
				local spot = CFrame.new(0, y, 0) * CFrame.Angles(0, index / count * math.pi * 2, 0) * CFrame.new(0, 0, -radius) * tilt
				v:Box(size, spot.Position, if index % 2 == 0 then neonColor else shade(neonColor, 0.45), { Neon = true, Rotation = spot.Rotation })
			end
			v:Group()
		end
		ring("Shards", 2.2 * unscaled, 2.6 * unscaled, 2 + rarity.Order, vec(0.24, 0.5, 0.24) * unscaled, 0.18, rot(25, 0, 35))
		if rarity.Order >= 6 then
			ring("Halo", (if pet.Plan == "Bird" then 6.6 else 6.9), 1.05, 12, vec(0.56, 0.14, 0.2), 0.3, CFrame.new())
		end
		if rarity.Order >= 7 then
			ring("Rune", 0.12, 3.0 * unscaled, 18, vec(0.7, 0.08, 0.22) * unscaled, -0.1, CFrame.new())
			ring("RuneInner", 0.12, 2.3 * unscaled, 9, vec(0.36, 0.08, 0.36) * unscaled, 0.2, rot(0, 45, 0))
		end
	end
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
