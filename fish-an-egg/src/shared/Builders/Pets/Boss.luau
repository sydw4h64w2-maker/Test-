--!strict
-- Boss-Pets: gibt es nur im Kampf gegen den Boss im See (Config/Boss.luau), nie aus einem Ei.
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local shade, rot = Sculpt.Shade, Sculpt.Rot
local CREAM = rgb(255, 238, 206)

local Pets: { [string]: K.Build } = {}

-- Tiefenlicht: kugeliger Anglerfisch mit riesigem Unterkiefer, trägt seine Laterne vor sich her
function Pets.AbyssLantern(v, c)
	K.Ball(v, 0, 2.35, 0.5, 3.5, 3.1, 3.5, c.P)
	K.Ball(v, 0, 2.3, 1.9, 2.3, 2.1, 2.2, shade(c.P, -0.08))
	K.Ball(v, 0, 3.05, 0.35, 3.0, 2.0, 2.9, shade(c.P, 0.1))
	for index = 0, 5 do -- leuchtende Punkte in zwei Reihen
		local t = index / 5
		v:Two(0.26 - t * 0.09, 0.26 - t * 0.09, 0.26, 1.74 - t * t * 0.95, 2.6 + math.sin(t * 3) * 0.25, 0.1 + t * 2.4, c.A, true)
		v:Two(0.17, 0.17, 0.17, 1.52 - t * t * 0.8, 3.15 - t * 0.1, 0.35 + t * 2.0, c.A, true)
	end
	v:Group("Head", at(0, 2.2, -0.4))
	-- weit offenes Maul: dunkler Schlund, Oberlippe und vorgeschobener Unterkiefer
	K.Ball(v, 0, 1.75, -1.0, 2.7, 1.5, 1.6, rgb(120, 16, 74))
	K.Ball(v, 0, 1.3, -1.25, 1.35, 0.5, 1.2, rgb(255, 104, 160))
	K.Tube(v, { vec(-1.55, 1.95, -0.5), vec(-1.3, 2.75, -1.75), vec(1.3, 2.75, -1.75), vec(1.55, 1.95, -0.5) }, 9, function()
		return 0.62
	end, function()
		return shade(c.P, 0.05)
	end)
	K.Tube(v, { vec(-1.75, 1.75, -0.4), vec(-1.65, 0.45, -2.5), vec(1.65, 0.45, -2.5), vec(1.75, 1.75, -0.4) }, 11, function()
		return 0.8
	end, function()
		return c.S
	end)
	K.Ball(v, 0, 0.95, -0.6, 3.0, 1.1, 2.4, c.S)
	v.Keep = true
	for index = -3, 3 do -- lange Zähne: unten nach oben, oben nach unten
		local a = index / 3
		v:Spike(at(a * 1.35, 1.2 + a * a * 0.35, -1.92 + a * a * 0.85) * rot(-6, 0, a * -8), if index % 2 == 0 then 0.7 else 1.05, 0.34, K.Bone, K.White)
		if index % 2 == 0 then
			v:Spike(at(a * 1.1, 2.35 - a * a * 0.25, -1.62 + a * a * 0.6) * rot(180, 0, 0), 0.6, 0.28, K.Bone, K.White)
		end
	end
	v.Keep = false
	K.Eyes(v, at(0, 3.3, -1.32) * rot(14, 0, 0), 0.72, 0.8, c.A, "round")
	v:Two(0.95, 0.28, 0.5, 0.78, 3.86, -1.0, c.Dark, false, 10, 0, 14) -- Lider
	-- Angel mit Laterne
	K.Horn(v, { vec(0, 3.9, -0.1), vec(0, 5.6, 0.1), vec(0, 6.2, -1.9), vec(0, 5.2, -2.6) }, 9, 0.38, 0.17, c.Dark, shade(c.P, 0.1), c.A, true)
	v.Keep = true
	K.Ball(v, 0, 4.85, -2.65, 0.82, 0.82, 0.82, c.A, true)
	K.Ball(v, 0, 4.85, -2.65, 0.95, 0.24, 0.95, K.Gold)
	v:Put(0.4, 0.2, 0.4, 0, 5.31, -2.65, K.Gold)
	v:Spike(at(0, 4.43, -2.65) * rot(180, 0, 0), 0.35, 0.2, K.Gold, c.A, true)
	v.Keep = false
	v:Group()
	K.Ridge(v, { vec(0, 3.95, 0.4), vec(0, 4.0, 1.5), vec(0, 3.0, 2.9) }, 5, function(t)
		return 1.05 - math.abs(t - 0.3) * 0.7
	end, 0.36, c.Dark, c.A, true, 34)
	v:Group("WingR", at(1.55, 1.9, 0.6)) -- Seitenflossen
	v:Fan(at(1.5, 1.9, 0.6) * rot(0, -26, 0), 50, 128, 9, function(t)
		return 1.75 * (0.7 + 0.3 * math.sin(math.pi * t))
	end, c.P, c.S, c.Dark, c.A, 2, true)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 2.3, 2.7))
	v:Fan(at(0, 2.3, 2.6) * rot(0, -90, 0), 30, 150, 11, function(t)
		return 1.8 * (1.05 - 0.35 * math.sin(math.pi * t))
	end, c.P, c.S, c.Dark, c.A, 2, true)
	v:Group()
	K.Orbit(v, "Bubble", 2.2, 2.7, 5, 0.5, rot(12, 0, 8), function(frame, index)
		K.Ball(v, frame.X, frame.Y + index % 2 * 0.7, frame.Z, 0.26 + index % 3 * 0.1, 0.26 + index % 3 * 0.1, 0.26 + index % 3 * 0.1, c.A, true)
	end)
end

-- Karpfenprinz: watschelt aufrecht, mit Krone, Hermelinmantel, langem Bart und Dreizack
function Pets.CarpPrince(v, c)
	K.Ball(v, 0, 1.75, 0, 2.5, 2.9, 2.3, c.P)
	K.Ball(v, 0, 1.65, -0.34, 1.85, 2.4, 1.85, CREAM)
	for row = 0, 2 do -- Bauchstreifen und Knöpfe
		K.Ball(v, 0, 1.05 + row * 0.55, -1.27 + math.abs(row - 1) * 0.05, 0.26, 0.26, 0.2, K.Gold)
	end
	for row = 0, 3 do -- Schuppen an der Seite
		for column = 0, 1 do
			v:Two(0.14, 0.46, 0.46, 1.17 - math.abs(row - 1.6) * 0.09 - column * 0.05, 0.85 + row * 0.5, -0.25 + column * 0.55 + row % 2 * 0.25, if (row + column) % 2 == 0 then c.S else shade(c.P, -0.15), false, 45)
		end
	end
	-- Mantel: hinten lang, vorn ein Hermelinkragen
	for index = -4, 4 do
		local a = index / 4 * 1.25
		local long = 2.55 - math.abs(index) * 0.1
		v:Box(vec(0.62, long, 0.2), at(math.sin(a) * 1.42, 1.72, math.cos(a) * 1.32) * rot(0, math.deg(a), 0) * rot(-9, 0, 0), if index % 2 == 0 then c.S else shade(c.S, -0.14))
		K.Ball(v, math.sin(a) * 1.6, 0.42, math.cos(a) * 1.52, 0.66, 0.4, 0.42, K.White)
	end
	for index = 0, 15 do
		local a = index / 16 * math.pi * 2
		K.Ball(v, math.sin(a) * 1.18, 2.72, math.cos(a) * 1.08, 0.62, 0.52, 0.55, K.White)
		if index % 2 == 0 then
			v:Put(0.13, 0.24, 0.13, math.sin(a) * 1.44, 2.76, math.cos(a) * 1.32, K.Ink)
		end
	end
	v.Keep = true
	v:Box(vec(0.46, 0.46, 0.3), at(0, 2.58, -1.38) * rot(0, 0, 45), K.Gold)
	v:Box(vec(0.3, 0.3, 0.36), at(0, 2.58, -1.42) * rot(0, 0, 45), c.A, true)
	v.Keep = false

	v:Group("Head", at(0, 3, 0))
	K.Ball(v, 0, 3.55, -0.05, 2.5, 1.95, 2.35, c.P)
	K.Ball(v, 0, 3.2, -1.0, 1.5, 0.95, 0.9, CREAM)
	K.Ball(v, 0, 3.14, -1.42, 0.42, 0.24, 0.3, K.Mouth) -- Karpfenmaul mit dicken Lippen
	K.Ball(v, 0, 3.32, -1.42, 0.86, 0.28, 0.36, rgb(255, 132, 112))
	K.Ball(v, 0, 2.98, -1.38, 0.74, 0.28, 0.36, rgb(246, 110, 92))
	K.Eyes(v, at(0, 3.82, -1.06) * rot(8, 0, 0), 0.66, 0.6, c.A, "round")
	for _, side in { -1, 1 } do -- vornehme Augenbrauen
		v:Box(vec(0.62, 0.17, 0.2), at(0.68 * side, 4.3, -0.98) * rot(0, 0, side * -14), c.S)
	end
	v:Two(0.2, 0.85, 0.65, 1.2, 3.45, 0.1, c.S, false, 12) -- Kiemendeckel
	v.Keep = true
	v:Mirror(function() -- lange Barteln wie ein Schnurrbart
		K.Horn(v, { vec(0.34, 3.34, -1.46), vec(1.25, 3.7, -1.9), vec(1.35, 2.6, -1.8), vec(1.5, 1.95, -1.65) }, 9, 0.2, 0.08, K.Gold, K.Gold, c.A, true)
	end)
	v.Keep = false
	v:Two(0.5, 0.22, 0.05, 0.98, 3.35, -0.98, rgb(255, 150, 130), false, 0, -35)
	-- Krone
	v.Keep = true
	for index = 0, 9 do
		local frame = at(0, 4.52, 0) * rot(-6, 0, 0) * rot(0, index * 36, 0) * at(0, 0, -0.76)
		v:Box(vec(0.52, 0.42, 0.2), frame, if index % 2 == 0 then K.Gold else shade(K.Gold, 0.15))
		if index % 2 == 0 then
			v:Spike(frame * at(0, 0.16, 0) * rot(9, 0, 0), 0.72, 0.36, K.Gold)
			K.Ball(v, (frame * at(0, 0.96, 0.1)).X, (frame * at(0, 0.96, 0.1)).Y, (frame * at(0, 0.96, 0.1)).Z, 0.24, 0.24, 0.24, c.A, true)
		else
			v:Box(vec(0.2, 0.2, 0.26), frame * at(0, 0, -0.04) * rot(0, 0, 45), c.S, true)
		end
	end
	v.Keep = false
	K.Ball(v, 0, 4.72, 0.02, 1.3, 0.8, 1.3, shade(c.S, -0.1))
	v:Group("EarR", at(1.1, 3.5, 0.2)) -- Kopfflossen
	v:Fan(at(1.05, 3.5, 0.2) * rot(0, -18, 0), 52, 122, 8, function(t)
		return 1.35 * (0.72 + 0.28 * math.sin(math.pi * t))
	end, c.P, c.S, shade(c.P, -0.2), K.Gold, 2, false)
	v:MirrorGroup("EarL")
	v:Group("Tail", at(0, 0.8, 1.2)) -- Schwanzflosse schaut unter dem Mantel hervor
	v:Fan(at(0, 0.95, 1.35) * rot(0, -90, 0), 22, 116, 10, function(t)
		return 1.9 * (1.05 - 0.32 * math.sin(math.pi * t))
	end, c.P, c.S, shade(c.P, -0.2), K.Gold, 2, false)
	-- linke Flosse in die Hüfte, rechte hält den Dreizack
	v:Group("ArmL", at(-1.15, 2.2, -0.1))
	K.Tube(v, { vec(-1.1, 2.2, -0.2), vec(-1.95, 1.9, -0.3), vec(-1.25, 1.2, -0.75) }, 4, function(t)
		return 0.52 - t * 0.08
	end, function()
		return c.P
	end)
	v:Group("ArmR", at(1.15, 2.2, -0.1))
	K.Tube(v, { vec(1.1, 2.2, -0.2), vec(1.7, 1.9, -0.6), vec(1.95, 1.95, -1.05) }, 4, function(t)
		return 0.52 - t * 0.06
	end, function()
		return c.P
	end)
	K.Ball(v, 1.98, 1.95, -1.05, 0.6, 0.55, 0.6, c.S)
	v:Box(vec(0.2, 4.1, 0.2), at(1.98, 2.1, -1.12), K.Gold)
	K.Ball(v, 1.98, 0.12, -1.12, 0.34, 0.34, 0.34, c.A, true)
	v:Box(vec(1.05, 0.2, 0.22), at(1.98, 4.1, -1.12), K.Gold)
	K.Ball(v, 1.98, 4.1, -1.12, 0.4, 0.4, 0.4, c.A, true)
	for prong = -1, 1 do
		v:Spike(at(1.98 + prong * 0.44, 4.1, -1.12), if prong == 0 then 1.25 else 0.95, 0.24, K.Gold, K.White)
	end
	v:Group()
	for _, side in { -1, 1 } do -- breite Flossenfüsse
		v:Group(if side < 0 then "LegL" else "LegR", at(0.55 * side, 0.6, 0))
		K.Ball(v, 0.58 * side, 0.45, -0.05, 0.7, 0.7, 0.7, c.P)
		for toe = -1, 1 do
			v:Box(vec(0.34, 0.2, 0.95), at(0.62 * side, 0.12, -0.2) * rot(0, toe * -24, 0) * at(0, 0, -0.35), if toe == 0 then c.S else shade(c.S, 0.14))
		end
	end
	v:Group()
end

-- Stachelbombe: kugelrunde Kugelfisch-Bombe mit brennender Lunte, glühenden Rissen und frechem Grinsen
function Pets.SpikeBomb(v, c)
	local middle = vec(0, 2.25, 0)
	K.Ball(v, 0, 2.25, 0, 3.5, 3.4, 3.4, c.P)
	K.Ball(v, 0, 1.75, -0.12, 3.25, 2.55, 3.25, CREAM)
	for index = 0, 43 do -- Stacheln gleichmässig verteilt, das Gesicht bleibt frei
		local y = 1 - (index + 0.5) / 44 * 2
		local r, angle = math.sqrt(1 - y * y), index * 2.39996
		local normal = vec(math.cos(angle) * r, y, math.sin(angle) * r)
		local face = normal.Z < -0.55 and math.abs(normal.X) < 0.78 and normal.Y < 0.66
		if not face and y > -0.8 and y < 0.93 then
			local spot = Sculpt.Along(middle + normal * 1.6, normal)
			v:Spike(spot, 1.0 + index % 3 * 0.16, 0.5, if y > -0.1 then c.Dark else c.S, c.A, true)
		end
	end
	for branch = -2, 2 do -- glühende Risse von oben nach unten
		local points = {}
		for step = 0, 3 do
			local px = branch * (0.34 + step * 0.14) + (if step % 2 == 0 then 0.12 else -0.12)
			local py = 3.78 - step * 0.24 - math.abs(branch) * 0.1
			points[step + 1] = vec(px, py, -math.sqrt(math.max(0.02, 1 - (px / 1.82) ^ 2 - ((py - 2.25) / 1.77) ^ 2)) * 1.77)
		end
		for step = 1, 3 do
			K.Tube(v, { points[step], points[step + 1] }, 2, function()
				return 0.15
			end, function()
				return c.A
			end, true)
		end
	end
	v:Group("Head", at(0, 2.2, -1))
	K.Eyes(v, at(0, 2.62, -1.66) * rot(8, 0, 0), 0.68, 0.76, c.A, "angry", c.Dark)
	K.Ball(v, 0, 1.6, -1.62, 1.75, 0.82, 0.5, K.Ink) -- breites Grinsen
	v.Keep = true
	for index = -2, 2 do
		v:Put(0.3, 0.3, 0.16, index * 0.31, 1.82 + math.abs(index) * 0.03, -1.86 + math.abs(index) * 0.05, K.White)
		v:Put(0.27, 0.22, 0.16, index * 0.29, 1.42 + math.abs(index) * 0.05, -1.83 + math.abs(index) * 0.05, K.Bone)
	end
	v.Keep = false
	K.Tube(v, { vec(-0.98, 1.85, -1.5), vec(-0.7, 0.72, -2.02), vec(0.7, 0.72, -2.02), vec(0.98, 1.85, -1.5) }, 8, function()
		return 0.24
	end, function()
		return c.S
	end)
	v:Two(0.46, 0.3, 0.1, 1.24, 1.9, -1.33, rgb(255, 128, 110), false, 0, -40)
	-- Zünder mit Lunte und Flamme
	v:Group("Fuse", at(0, 3.9, 0))
	v.Keep = true
	v:Rod(1.25, 0.5, at(0, 3.98, 0.05), c.Dark)
	v:Rod(1.42, 0.2, at(0, 4.2, 0.05), K.Gold)
	v.Keep = false
	K.Tube(v, { vec(0, 4.2, 0.05), vec(0.05, 5.1, 0.1), vec(0.75, 5.0, 0.3), vec(0.8, 5.25, 0.3) }, 7, function()
		return 0.24
	end, function(index)
		return if index % 2 == 0 then rgb(236, 214, 170) else rgb(176, 140, 96)
	end)
	K.Flame(v, 0.82, 5.15, 0.3, 0.72, rgb(255, 96, 30), rgb(255, 244, 150))
	v:Group("WingR", at(1.65, 2, -0.3)) -- kleine Flossen
	v:Fan(at(1.6, 2.0, -0.35) * rot(0, -20, 0), 52, 126, 8, function(t)
		return 1.5 * (0.72 + 0.28 * math.sin(math.pi * t))
	end, c.S, c.P, c.Dark, c.A, 2, true)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 2.1, 1.7))
	v:Fan(at(0, 2.1, 1.6) * rot(0, -90, 0), 42, 138, 9, function()
		return 1.55
	end, c.S, c.P, c.Dark, c.A, 2, true)
	v:Group()
	for _, side in { -1, 1 } do -- kurze Füsse
		v:Group(if side < 0 then "LegL" else "LegR", at(0.75 * side, 0.6, 0))
		K.Ball(v, 0.75 * side, 0.32, -0.25, 0.85, 0.6, 1.15, c.S)
		for toe = -1, 1 do
			v:Put(0.2, 0.2, 0.2, 0.75 * side + toe * 0.24, 0.2, -0.82, K.Bone)
		end
	end
	v:Group()
end

return Pets
