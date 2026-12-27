--!strict
-- Pets aus dem Glücks-Ei, das es nur im Shop gibt (Config/Store.luau).
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local shade, rot, noise = Sculpt.Shade, Sculpt.Rot, Sculpt.Noise
local RAINBOW = { rgb(255, 70, 90), rgb(255, 150, 40), rgb(255, 226, 60), rgb(80, 226, 110), rgb(60, 200, 255), rgb(90, 110, 255), rgb(200, 90, 255) }
local GREEN, PALE = rgb(60, 196, 84), rgb(255, 236, 140)

local Pets: { [string]: K.Build } = {}

-- Vierblättriges Kleeblatt in der XY-Ebene von frame, vorn ist -Z
local function clover(v: any, frame: CFrame, size: number, color: Color3, neon: boolean?)
	for leaf = 0, 3 do
		local arm = frame * rot(0, 0, leaf * 90 + 45)
		for side = -1, 1, 2 do
			v:Round(vec(0.4, 0.52, 0.16) * size, arm * at(0.13 * side * size, 0.36 * size, 0) * rot(0, 0, side * -24), if side > 0 then color else shade(color, 0.12), neon)
		end
	end
	v:Round(vec(0.2, 0.2, 0.2) * size, frame, shade(color, 0.4), neon)
end

-- Glückskrabbler: Marienkäfer mit Kleeblättern statt Punkten
function Pets.LuckyBug(v, c)
	K.Ball(v, 0, 1.15, 0.35, 2.7, 1.3, 3.2, K.Ink)
	v:Mirror(function() -- Deckflügel, leicht geöffnet
		K.Ball(v, 0.72, 1.85, 0.5, 1.75, 2.0, 3.1, c.P, false, rot(0, 7, -9))
		K.Ball(v, 0.98, 2.42, 0.2, 0.8, 0.55, 1.2, shade(c.P, 0.35), false, rot(0, 7, -30))
		clover(v, at(1.02, 2.6, 1.0) * rot(62, 0, 0) * rot(0, -32, 0), 0.95, GREEN)
		clover(v, at(1.52, 1.95, 0.0) * rot(20, -84, 0), 0.85, GREEN)
		clover(v, at(1.36, 1.75, 1.45) * rot(20, -118, 0), 0.72, GREEN)
	end)
	K.Tube(v, { vec(0, 2.6, -0.75), vec(0, 3.05, 0.5), vec(0, 2.0, 2.05) }, 8, function()
		return 0.16
	end, function()
		return K.Ink
	end)
	for index = 0, 5 do -- schillernde Unterflügel
		v:Feather(at(if index % 2 == 0 then 0.35 else -0.35, 1.6, 1.4) * rot(104 + index * 4, 0, (if index % 2 == 0 then -1 else 1) * (12 + index * 6)), 1.9, 0.6, RAINBOW[index + 1], K.White, true)
	end
	v:Group("Head", at(0, 1.7, -1.2))
	K.Ball(v, 0, 1.75, -1.7, 1.95, 1.7, 1.5, rgb(48, 38, 58))
	v:Mirror(function()
		K.Ball(v, 0.72, 2.2, -1.75, 0.5, 0.42, 0.5, K.White) -- weisse Wangenflecken
		K.Ball(v, 0.72, 1.28, -2.1, 0.36, 0.24, 0.2, rgb(255, 120, 150))
		K.Horn(v, { vec(0.4, 2.45, -1.8), vec(0.75, 3.2, -2.1), vec(1.1, 3.5, -2.7) }, 6, 0.16, 0.12, K.Ink, rgb(70, 58, 84), c.A, true)
		K.Ball(v, 1.12, 3.55, -2.78, 0.42, 0.42, 0.42, c.A, true)
	end)
	v.Keep = true
	v:Mirror(function()
		K.Ball(v, 0.48, 1.78, -2.3, 0.72, 0.84, 0.36, K.White)
		K.Ball(v, 0.44, 1.74, -2.46, 0.44, 0.58, 0.22, K.Ink)
		K.Ball(v, 0.52, 1.94, -2.55, 0.18, 0.2, 0.12, K.White, true)
	end)
	K.Tube(v, { vec(-0.26, 1.22, -2.36), vec(0, 1.06, -2.42), vec(0.26, 1.22, -2.36) }, 4, function()
		return 0.1
	end, function()
		return rgb(255, 130, 150)
	end)
	v.Keep = false
	for index, z in { -0.7, 0.4, 1.4 } do
		for _, side in { -1, 1 } do
			K.BugLeg(v, `Leg{index}{if side < 0 then "L" else "R"}`, vec(1.0 * side, 0.95, z), vec(1.95 * side, 1.15, z + (index - 2) * 0.35), vec(2.15 * side, 0.08, z + (index - 2) * 0.6), 0.3, rgb(48, 38, 58), c.A, true)
		end
	end
	v:Group()
end

-- Goldschwein: rundes Sparschwein mit Münznase, Flügelchen und hüpfenden Münzen
function Pets.CoinPig(v, c)
	K.Ball(v, 0, 1.95, 0.25, 2.9, 2.6, 3.1, c.P)
	K.Ball(v, 0, 1.55, -0.1, 2.3, 1.9, 2.6, shade(c.P, 0.25))
	v:Box(vec(0.32, 0.14, 1.35), at(0, 3.24, 0.35), K.Ink) -- Münzschlitz
	v:Mirror(function()
		v:Box(vec(0.2, 0.18, 1.6), at(0.26, 3.22, 0.35), K.Gold)
	end)
	v:Box(vec(0.2, 0.18, 0.2), at(0, 3.2, -0.45), K.Gold)
	clover(v, at(0, 1.6, -1.42) * rot(-14, 0, 0), 0.9, GREEN)
	v:Group("Head", at(0, 2.4, -1))
	K.Ball(v, 0, 2.75, -1.35, 2.2, 2.0, 1.8, c.P)
	v:Rod(1.15, 0.6, at(0, 2.5, -2.3) * rot(90, 0, 0), shade(K.Gold, -0.12)) -- Nase als Goldmünze
	v:Rod(0.95, 0.7, at(0, 2.5, -2.32) * rot(90, 0, 0), K.Gold)
	v.Keep = true
	v:Mirror(function()
		K.Ball(v, 0.2, 2.5, -2.68, 0.2, 0.34, 0.12, rgb(150, 84, 20))
		K.Ball(v, 0.62, 3.05, -2.05, 0.5, 0.62, 0.36, K.Ink)
		K.Ball(v, 0.68, 3.2, -2.2, 0.2, 0.22, 0.14, K.White, true)
		K.Ball(v, 0.56, 2.9, -2.2, 0.24, 0.16, 0.12, c.A, true)
		K.Ball(v, 0.92, 2.42, -1.95, 0.42, 0.28, 0.24, rgb(255, 92, 136))
	end)
	v.Keep = false
	v:Mirror(function() -- Schlappohren
		K.Tube(v, { vec(0.62, 3.5, -1.2), vec(1.15, 4.0, -1.3), vec(1.35, 3.2, -1.85) }, 6, function(t)
			return 0.34 + math.sin(t * math.pi) * 0.5
		end, function(_, t)
			return shade(c.P, -0.05 - t * 0.12)
		end)
	end)
	for index = 0, 4 do -- goldenes Krönchen
		local a = index / 5 * math.pi * 2
		v:Spike(at(math.sin(a) * 0.42, 3.72, -1.3 - math.cos(a) * 0.42), 0.6, 0.26, K.Gold, PALE, true)
	end
	K.Ruff(v, at(0, 3.72, -1.3), 0.46, 0.46, 10, 0.18, K.Gold, PALE, 0)
	K.FeatherWing(v, { vec(1.25, 2.6, 0.4), vec(1.9, 3.3, 0.6), vec(2.4, 3.3, 0.75) }, 120, 48, 1.35, { K.White, PALE, K.Gold }, c.A, false, 7)
	v:Group("Tail", at(0, 2.1, 1.7))
	K.Tube(v, { vec(0, 2.1, 1.7), vec(0.6, 2.5, 2.1), vec(-0.4, 2.9, 2.3), vec(0.3, 3.0, 2.6) }, 9, function(t)
		return 0.3 - t * 0.12
	end, function()
		return shade(c.P, -0.1)
	end)
	K.FourLegs(v, 0.85, 1.1, -0.75, 1.2, 0.85, 0.72, c.P, K.Gold, "hoof", shade(K.Gold, -0.2))
	v:Group()
	K.Orbit(v, "Coins", 4.35, 0.85, 4, 0.5, rot(8, 0, 0), function(frame, index)
		v:Rod(0.62, 0.14, at(frame.X, frame.Y + index % 2 * 0.45, frame.Z) * rot(74, index * 50, 0), if index % 2 == 0 then K.Gold else PALE, index % 2 == 1)
	end)
end

-- Topfwichtel: bärtiger Kobold sitzt im wandernden Goldtopf, aus dem ein Regenbogen wächst
function Pets.PotImp(v, c)
	for index = 0, 6 do -- Kessel
		local t = index / 6
		local wide = 2.1 + math.sin(t * 2.5 + 0.3) * 1.25
		v:Rod(wide, 0.34, at(0, 0.62 + index * 0.3, 0), if index % 2 == 0 then c.S else shade(c.S, 0.08))
	end
	for index = 0, 15 do -- dicker Rand
		local a = index / 16 * math.pi * 2
		K.Ball(v, math.cos(a) * 1.5, 2.62, math.sin(a) * 1.5, 0.7, 0.46, 0.7, if index % 2 == 0 then shade(c.S, 0.16) else shade(c.S, 0.1))
	end
	clover(v, at(0, 1.55, -1.72), 1.35, GREEN, true)
	v:Mirror(function() -- Henkelringe
		K.Tube(v, { vec(1.6, 2.2, 0), vec(2.3, 2.2, 0), vec(2.3, 1.3, 0), vec(1.65, 1.4, 0) }, 7, function()
			return 0.24
		end, function()
			return K.Gold
		end)
	end)
	for index = 0, 23 do -- Goldberg
		local a, r = index * 2.4, 0.35 + index % 6 * 0.22
		v:Rod(0.55, 0.14, at(math.cos(a) * r, 2.72 + (1.5 - r) * 0.28 + noise(index, 2) * 0.16, math.sin(a) * r) * rot(noise(index, 1) * 60 - 30, 0, noise(index, 3) * 60 - 30), if index % 3 == 0 then PALE else K.Gold, index % 6 == 0)
	end
	K.Ball(v, 0, 3.0, 0.1, 1.5, 0.95, 1.2, GREEN) -- Weste
	v:Group("ArmL", at(-0.7, 3.1, 0)) -- Hände am Topfrand
	K.Tube(v, { vec(-0.65, 3.15, 0), vec(-1.25, 3.4, -0.6), vec(-1.0, 2.95, -1.35) }, 5, function()
		return 0.42
	end, function()
		return shade(GREEN, -0.1)
	end)
	K.Ball(v, -1.0, 2.9, -1.5, 0.52, 0.44, 0.5, c.P)
	v:MirrorGroup("ArmR")
	v:Group("Head", at(0, 3.5, 0))
	K.Ball(v, 0, 4.05, -0.15, 1.7, 1.5, 1.5, c.P)
	v.Keep = true
	for index = -4, 4 do -- feuerroter Bart
		local a = index / 4 * 1.45
		v:Spike(at(math.sin(a) * 0.78, 3.85 - math.cos(a) * 0.34, -0.2 - math.cos(a) * 0.62) * rot(176, 0, index * 9), 1.25 - math.abs(index) * 0.13, 0.46, c.A, shade(c.A, 0.35))
	end
	K.Ball(v, 0, 4.0, -1.0, 0.46, 0.4, 0.46, rgb(255, 150, 120)) -- Knollnase
	v:Mirror(function()
		K.Ball(v, 0.42, 4.25, -0.82, 0.42, 0.52, 0.3, K.White)
		K.Ball(v, 0.38, 4.24, -0.95, 0.24, 0.34, 0.18, rgb(30, 110, 50))
		K.Ball(v, 0.44, 4.34, -1.03, 0.1, 0.12, 0.08, K.White, true)
		K.Tube(v, { vec(0.16, 4.52, -0.92), vec(0.45, 4.74, -0.86), vec(0.75, 4.56, -0.7) }, 4, function()
			return 0.18
		end, function()
			return c.A
		end)
		v:Spike(at(0.82, 4.1, -0.1) * rot(0, 0, -68), 0.8, 0.42, c.P, shade(c.P, 0.2))
		K.Tube(v, { vec(0.08, 3.74, -1.05), vec(0.42, 3.62, -0.98), vec(0.66, 3.86, -0.82) }, 4, function(t) -- Schnurrbart
			return 0.28 - t * 0.14
		end, function()
			return shade(c.A, 0.15)
		end)
	end)
	v.Keep = false
	local hat = at(0, 4.72, -0.05) * rot(-7, 0, 9) -- Zylinder
	v:Rod(2.1, 0.2, hat, GREEN)
	v:Rod(1.36, 0.42, hat * at(0, 0.26, 0), K.Ink)
	v:Rod(1.38, 0.9, hat * at(0, 0.88, 0), GREEN)
	v:Rod(1.5, 0.3, hat * at(0, 1.4, 0), shade(GREEN, 0.14))
	v:Box(vec(0.55, 0.5, 0.16), hat * at(0, 0.28, -0.7), K.Gold)
	v:Box(vec(0.28, 0.24, 0.18), hat * at(0, 0.28, -0.71), K.Ink)
	v:Group("Rainbow", at(0, 2.8, 0.9))
	v.Keep = true
	for band = 0, 5 do -- Regenbogen über dem Topf
		local r = 2.75 - band * 0.2
		K.Tube(v, { vec(-r * 0.62, 2.7, 1.05), vec(-r, 2.9 + r * 1.35, 1.15), vec(r, 2.9 + r * 1.35, 1.15), vec(r * 0.98, 2.0, 1.05) }, 11, function()
			return 0.24
		end, function()
			return RAINBOW[band + 1]
		end, true)
	end
	v.Keep = false
	for _, side in { -1, 1 } do -- krumme Topffüsse mit Schnallenschuhen
		v:Group(if side < 0 then "LegL" else "LegR", at(0.72 * side, 0.8, 0))
		v:Rod(0.42, 0.6, at(0.72 * side, 0.5, 0), K.White)
		K.Ball(v, 0.72 * side, 0.24, -0.25, 0.72, 0.5, 1.15, K.Ink)
		v:Box(vec(0.36, 0.26, 0.14), at(0.72 * side, 0.42, -0.72), K.Gold)
	end
	v:Group()
end

-- Regenbogenpfau: riesiges Rad aus Federn in allen Farben, in jeder Feder leuchtet ein Kleeblatt
function Pets.RainbowPeacock(v, c)
	K.Ball(v, 0, 1.95, 0.1, 1.55, 1.6, 2.2, c.P)
	K.Coat(v, 0, 1.95, 0.1, 1.55, 1.6, 2.2, 4, 12, 0.36, shade(c.P, 0.05), c.S, 30, function(_, y, z)
		return z > -0.9 and y > -0.5
	end)
	K.Tube(v, { vec(0, 2.2, -0.6), vec(0, 2.6, -1.5), vec(0, 3.8, -0.75), vec(0, 4.4, -1.05) }, 10, function(t)
		return 1.05 - t * 0.42
	end, function(_, t)
		return c.P:Lerp(c.S, math.max(0, t - 0.4) * 0.8)
	end)
	v:Group("Head", at(0, 4.4, -1.05))
	K.Ball(v, 0, 4.55, -1.1, 0.95, 0.9, 1.05, c.S)
	v.Keep = true
	v:Spike(at(0, 4.45, -1.55) * rot(-98, 0, 0), 0.7, 0.36, K.Gold, PALE)
	v:Mirror(function()
		K.Ball(v, 0.38, 4.62, -1.36, 0.34, 0.4, 0.3, K.White)
		K.Ball(v, 0.42, 4.6, -1.46, 0.2, 0.28, 0.2, K.Ink)
		K.Ball(v, 0.46, 4.68, -1.55, 0.08, 0.1, 0.08, K.White, true)
		K.Ball(v, 0.42, 4.32, -1.28, 0.28, 0.18, 0.2, rgb(255, 120, 170))
	end)
	for index = -2, 2 do -- Federkrone
		local tip = at(0, 4.95, -1.0) * rot(-8, 0, index * 20)
		v:Rod(0.08, 0.75, tip * at(0, 0.36, 0), K.Gold)
		K.Ball(v, (tip * at(0, 0.82, 0)).X, (tip * at(0, 0.82, 0)).Y, (tip * at(0, 0.82, 0)).Z, 0.3, 0.36, 0.2, RAINBOW[index + 4], true)
	end
	v.Keep = false
	v:Group("Tail", at(0, 1.9, 0.9))
	for layer = 0, 2 do
		local count = 15 - layer * 3
		for index = 0, count - 1 do
			local t = index / (count - 1)
			local long = 4.5 - layer * 1.15 - math.abs(t - 0.5) * 0.7
			local frame = at(0, 2.0, 1.15 - layer * 0.2) * rot(12, 0, 102 - t * 204)
			local color = RAINBOW[math.min(7, math.floor(t * 6.99) + 1)]
			v:Rod(0.12, long * 0.9, frame * at(0, long * 0.45, 0), shade(color, -0.25))
			for barb = 0, 2 do
				for side = -1, 1, 2 do
					v:Round(vec(0.34, long * 0.28, 0.1), frame * at(0.15 * side, long * (0.34 + barb * 0.17), 0) * rot(0, 0, side * -24), if (barb + layer) % 2 == 0 then color else shade(color, 0.22))
				end
			end
			v:Round(vec(0.98, 1.2, 0.16), frame * at(0, long, 0), color)
			v:Round(vec(0.68, 0.84, 0.2), frame * at(0, long, -0.04), if layer == 1 then K.Gold else shade(color, 0.55), layer ~= 1)
			if layer == 0 then
				for leaf = 0, 3 do
					local spot = frame * at(0, long, -0.13) * rot(0, 0, leaf * 90 + 45) * at(0, 0.17, 0)
					v:Round(vec(0.27, 0.32, 0.12), spot, rgb(20, 110, 50))
				end
			else
				v:Round(vec(0.34, 0.42, 0.22), frame * at(0, long, -0.08), rgb(34, 40, 110))
			end
		end
	end
	v:Group()
	K.FeatherWing(v, { vec(0.72, 2.4, -0.1), vec(1.1, 2.5, 0.2), vec(1.35, 2.2, 0.6) }, 176, 140, 1.5, { c.S, RAINBOW[5], c.P }, K.Gold, false, 7)
	for _, side in { -1, 1 } do
		v:Group(if side < 0 then "LegL" else "LegR", at(0.42 * side, 1.3, 0))
		v:Rod(0.2, 1.2, at(0.42 * side, 0.7, 0), K.Gold)
		for toe = -1, 1 do
			v:Rod(0.16, 0.62, at(0.42 * side, 0.1, 0) * rot(0, toe * 32, 0) * at(0, 0, -0.26) * rot(90, 0, 0), K.Gold)
		end
	end
	v:Group()
end

-- Wunschgeist: mächtiger Dschinni aus Regenbogenrauch, der aus seiner Wunderlampe wächst
function Pets.WishGenie(v, c)
	-- Lampe
	K.Ball(v, 0, 0.72, 0.4, 2.3, 1.05, 1.7, K.Gold)
	v:Rod(1.0, 0.24, at(0, 0.12, 0.4), shade(K.Gold, -0.2))
	v:Rod(0.62, 0.3, at(0, 0.32, 0.4), K.Gold)
	K.Tube(v, { vec(-0.8, 0.7, 0.4), vec(-1.7, 0.6, 0.35), vec(-1.9, 1.3, 0.3), vec(-2.5, 1.35, 0.3) }, 7, function(t)
		return 0.7 - t * 0.35
	end, function()
		return K.Gold
	end)
	K.Tube(v, { vec(1.0, 0.95, 0.4), vec(2.0, 1.5, 0.4), vec(2.1, 0.2, 0.4), vec(1.0, 0.45, 0.4) }, 8, function()
		return 0.24
	end, function()
		return shade(K.Gold, -0.12)
	end)
	for index = 0, 7 do
		local a = index / 8 * math.pi * 2
		K.Ball(v, math.cos(a) * 1.1, 0.8, 0.4 + math.sin(a) * 0.82, 0.3, 0.3, 0.3, RAINBOW[index % 7 + 1], true)
	end
	-- Rauchschweif: sieben Farben winden sich umeinander nach oben
	K.Tube(v, { vec(0, 1.1, 0.4), vec(0.1, 1.7, 0.35), vec(0, 2.3, 0.2), vec(0, 3.1, 0) }, 9, function(t)
		return 0.35 + t * 1.0
	end, function(_, t)
		return c.S:Lerp(c.P, t)
	end)
	for strand = 0, 6 do
		local points = {}
		for index = 0, 3 do
			local t = index / 3
			local a, r = strand / 7 * math.pi * 2 + t * 4.4, 0.36 + t * 0.7
			points[index + 1] = vec(math.cos(a) * r + math.sin(t * math.pi) * 0.18, 1.1 + t * 2.0, 0.4 - t * 0.35 + math.sin(a) * r)
		end
		K.Tube(v, points, 7, function(t)
			return 0.34 + t * 0.34
		end, function()
			return RAINBOW[strand + 1]
		end, true)
	end
	-- Oberkörper mit Weste und Schärpe
	K.Ball(v, 0, 3.95, 0, 2.5, 1.75, 1.45, c.P)
	v:Mirror(function()
		K.Ball(v, 0.52, 4.2, -0.5, 1.05, 0.85, 0.6, shade(c.P, 0.12))
		K.Ball(v, 0.24, 3.55, -0.62, 0.42, 0.36, 0.26, shade(c.P, 0.08))
		K.Tube(v, { vec(0.75, 4.85, -0.35), vec(1.15, 4.1, -0.75), vec(0.85, 3.2, -0.62) }, 6, function()
			return 0.42
		end, function(index)
			return if index % 3 == 2 then K.Gold else c.S
		end)
		K.Ball(v, 1.3, 4.6, 0, 1.0, 0.85, 1.0, K.Gold) -- Schulterplatten
		v:Spike(at(1.5, 4.85, 0) * rot(0, 0, -42), 0.85, 0.4, K.Gold, c.A, true)
	end)
	for index = 0, 11 do
		local a = index / 12 * math.pi * 2
		K.Ball(v, math.cos(a) * 0.98, 3.05, math.sin(a) * 0.78, 0.52, 0.4, 0.44, if index % 2 == 0 then K.Gold else c.S)
	end
	clover(v, at(0, 3.05, -0.98), 0.85, GREEN, true)
	v:Group("ArmL", at(-1.35, 4.5, 0)) -- hält einen Stern hoch
	K.Tube(v, { vec(-1.35, 4.5, 0), vec(-2.6, 4.3, -0.2), vec(-2.45, 5.5, -0.7) }, 7, function(t)
		return 0.82 - t * 0.2
	end, function()
		return c.P
	end)
	v:Rod(0.86, 0.42, at(-2.52, 5.15, -0.55) * rot(16, 0, 0), K.Gold)
	K.Ball(v, -2.45, 5.72, -0.75, 0.72, 0.62, 0.62, c.P)
	v.Keep = true
	for point = 0, 4 do -- Wunschstern
		v:Spike(at(-2.45, 6.75, -0.8) * rot(0, 0, point * 72), 0.85, 0.5, PALE, K.White, true)
	end
	K.Ball(v, -2.45, 6.75, -0.8, 0.62, 0.62, 0.42, PALE, true)
	v.Keep = false
	v:Group("ArmR", at(1.35, 4.5, 0)) -- Hand an der Hüfte
	K.Tube(v, { vec(1.35, 4.5, 0), vec(2.75, 4.3, 0.1), vec(2.3, 3.0, -0.2), vec(1.35, 3.1, -0.65) }, 8, function(t)
		return 0.82 - t * 0.2
	end, function()
		return c.P
	end)
	v:Rod(0.84, 0.42, at(1.9, 3.22, -0.42) * rot(0, 34, 84), K.Gold)
	K.Ball(v, 1.25, 3.15, -0.72, 0.66, 0.6, 0.6, c.P)
	v:Group("Head", at(0, 5, 0))
	K.Ball(v, 0, 5.6, -0.1, 1.6, 1.55, 1.5, c.P)
	v.Keep = true
	v:Mirror(function()
		K.Ball(v, 0.4, 5.72, -0.76, 0.46, 0.42, 0.28, K.White)
		K.Ball(v, 0.37, 5.7, -0.88, 0.26, 0.32, 0.16, c.A, true)
		K.Tube(v, { vec(0.14, 5.94, -0.88), vec(0.44, 6.12, -0.86), vec(0.78, 6.04, -0.62) }, 4, function()
			return 0.2
		end, function()
			return K.White
		end)
		K.Horn(v, { vec(0.08, 5.32, -0.94), vec(0.62, 5.12, -1.0), vec(1.05, 5.6, -0.8) }, 6, 0.3, 0.12, K.White, K.White, c.A, true) -- gezwirbelter Bart
		v:Spike(at(0.76, 5.65, 0) * rot(0, 0, -58), 0.7, 0.36, c.P, shade(c.P, 0.2))
		K.Ball(v, 0.98, 5.3, 0, 0.26, 0.26, 0.26, K.Gold, true)
	end)
	K.Tube(v, { vec(-0.28, 5.16, -0.84), vec(0, 5.02, -0.88), vec(0.28, 5.16, -0.84) }, 4, function()
		return 0.15
	end, function()
		return K.White
	end)
	v:Spike(at(0, 4.95, -0.68) * rot(190, 0, 0), 0.95, 0.46, K.White, c.A)
	v.Keep = false
	for index = 0, 5 do -- Turban in Regenbogenfarben
		local w = 2.0 - math.abs(index - 1.5) * 0.24
		v:Round(vec(w, 0.42, w * 0.95), at(0, 6.2 + index * 0.22, 0) * rot(-6, 0, if index % 2 == 0 then 9 else -9), if index % 2 == 0 then K.White else RAINBOW[index + 1])
	end
	K.Ball(v, 0, 6.5, -0.98, 0.5, 0.6, 0.3, K.Gold)
	K.Ball(v, 0, 6.5, -1.12, 0.3, 0.38, 0.2, c.A, true)
	for index = -1, 1 do
		v:Feather(at(0, 6.8, -0.85) * rot(-6, 0, index * 22), 1.5 - math.abs(index) * 0.3, 0.42, RAINBOW[index * 2 + 4], K.White, true)
	end
	v:Group()
	K.Orbit(v, "Wishes", 3.9, 3.0, 7, 0.22, rot(12, 0, -9), function(frame, index)
		local spot = at(frame.X, frame.Y + index % 2 * 0.5, frame.Z)
		for turn = 0, 1 do
			v:Box(vec(0.36, 0.36, 0.14), spot * rot(0, 0, turn * 45), RAINBOW[index], true)
		end
	end)
end

return Pets
