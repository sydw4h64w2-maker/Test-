--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise

local Pets: { [string]: K.Build } = {}

-- Glückskatze: sitzt, winkt mit der Pfote und hält eine Goldmünze
function Pets.LuckyCat(v, c)
	K.Ball(v, 0, 1.6, 0.1, 2.5, 3.0, 2.2, c.P)
	K.Ball(v, 0, 1.5, -0.6, 1.7, 2.2, 1.0, c.S)
	v:Two(1.0, 0.55, 1.3, 0.8, 0.28, -0.75, c.S)
	for toe = -1, 1 do
		v:Two(0.12, 0.3, 0.1, 0.8 + toe * 0.26, 0.3, -1.42, c.A)
	end
	v:Put(1.9, 0.4, 1.7, 0, 3.0, -0.05, c.A) -- Halsband mit Glocke
	v:Put(0.62, 0.62, 0.5, 0, 2.75, -1.0, K.Gold, true)
	v:Put(0.7, 0.1, 0.55, 0, 2.75, -1.0, shade(K.Gold, -0.4))
	v:Group("Head", at(0, 3.1, 0))
	K.Ball(v, 0, 4.2, -0.1, 2.7, 2.1, 2.1, c.P)
	v:Put(0.9, 0.55, 0.3, 0, 3.75, -1.1, c.S)
	v:Put(0.3, 0.2, 0.2, 0, 3.98, -1.22, c.A)
	v:Two(0.3, 0.1, 0.12, 0.16, 3.6, -1.26, K.Ink, false, 0, 0, 24)
	K.Eyes(v, at(0, 4.3, -1.12), 0.62, 0.5, rgb(120, 210, 90), "round")
	v:Two(0.42, 0.2, 0.1, 0.95, 3.85, -1.0, c.A)
	v:Two(0.9, 0.06, 0.06, 1.25, 4.0, -1.05, c.Dark, false, 0, -16, 8)
	v:Two(0.9, 0.06, 0.06, 1.25, 3.8, -1.05, c.Dark, false, 0, -16, -6)
	v:Mirror(function()
		for index = 0, 3 do
			v:Put(0.95 - index * 0.24, 0.3, 0.5, 0.78 + index * 0.06, 5.1 + index * 0.27, 0, c.P)
			v:Put(0.55 - index * 0.17, 0.28, 0.12, 0.78 + index * 0.06, 5.05 + index * 0.27, -0.28, c.A)
		end
	end)
	v:Put(0.9, 0.3, 0.8, 0.5, 5.18, -0.3, rgb(240, 150, 70), false, 0, 0, -10) -- Fleck
	v:Group("ArmR", at(1.1, 2.7, -0.2)) -- winkende Pfote
	K.Tube(v, { vec(1.1, 2.6, -0.3), vec(1.9, 2.8, -0.6), vec(1.9, 4.3, -0.7) }, 4, function()
		return 0.7
	end, function()
		return c.P
	end)
	K.Ball(v, 1.9, 4.6, -0.75, 1.0, 0.9, 0.95, c.S)
	v:Put(0.36, 0.3, 0.1, 1.9, 4.55, -1.26, c.A)
	v:Group("ArmL", at(-1.1, 2.5, -0.3))
	K.Tube(v, { vec(-1.1, 2.5, -0.3), vec(-1.3, 1.9, -1.0), vec(-0.5, 1.7, -1.3) }, 4, function()
		return 0.62
	end, function()
		return c.P
	end)
	v:Group()
	K.Ball(v, -0.1, 1.35, -1.45, 1.4, 1.9, 0.35, K.Gold) -- Koban-Münze
	v:Put(0.16, 0.9, 0.1, -0.1, 1.35, -1.66, shade(K.Gold, -0.45))
	v:Put(0.6, 0.12, 0.1, -0.1, 1.6, -1.66, shade(K.Gold, -0.45))
	v:Put(0.6, 0.12, 0.1, -0.1, 1.2, -1.66, shade(K.Gold, -0.45))
	v:Group("Tail", at(0, 0.6, 1.1))
	K.Horn(v, { vec(0, 0.6, 1.0), vec(0.6, 0.5, 2.4), vec(1.8, 0.8, 2.2), vec(1.9, 2.0, 1.8) }, 8, 0.5, 0.42, c.P, c.P, rgb(240, 150, 70))
	v:Group()
end

-- Kitsune: sitzende Fuchsgöttin mit Maske und neun Schweifen
function Pets.Kitsune(v, c)
	K.Tube(v, { vec(0, 0.8, 0.7), vec(0, 2.0, 0.4), vec(0, 3.6, -0.3) }, 6, function(t)
		return 1.7 - t * 0.75
	end, function()
		return c.P
	end)
	for row = 0, 4 do
		K.Ruff(v, at(0, 3.7 - row * 0.45, -0.3 + row * 0.12), 0.45 + row * 0.12, 0.45 + row * 0.12, 11, 0.75, c.P, c.S, 14)
	end
	v:Mirror(function() -- schlanke Vorderläufe
		K.Tube(v, { vec(0.4, 2.4, -0.4), vec(0.42, 0.3, -0.9) }, 4, function(t)
			return 0.55 - t * 0.14
		end, function(_, t)
			return if t > 0.6 then c.A else c.P
		end)
		v:Put(0.5, 0.3, 0.7, 0.42, 0.15, -1.05, c.A)
		K.Ball(v, 0.85, 0.7, 0.5, 0.9, 1.3, 1.7, c.P)
		v:Put(0.55, 0.3, 0.9, 0.95, 0.15, -0.35, c.A)
	end)
	v:Group("Head", at(0, 3.8, -0.4))
	K.Ball(v, 0, 4.4, -0.5, 1.5, 1.25, 1.3, c.P)
	for index = 0, 2 do
		v:Put(0.7 - index * 0.18, 0.4 - index * 0.06, 0.36, 0, 4.18, -1.25 - index * 0.3, K.White)
	end
	v:Put(0.2, 0.16, 0.12, 0, 4.3, -2.05, K.Ink)
	K.Eyes(v, at(0, 4.5, -1.14), 0.38, 0.32, c.A, "slit")
	v:Two(0.5, 0.1, 0.08, 0.55, 4.76, -1.12, c.A, true, 0, 0, 24) -- Maskenzeichnung
	v:Put(0.16, 0.4, 0.08, 0, 4.86, -1.14, c.A, true)
	v:Two(0.34, 0.09, 0.08, 0.42, 4.2, -1.13, c.A, true, 0, 0, -20)
	v:Mirror(function()
		for index = 0, 5 do -- lange, schmale Ohren
			v:Put(0.5 - index * 0.075, 0.32, 0.26, 0.42 + index * 0.1, 5.0 + index * 0.29, -0.4 + index * 0.05, if index > 3 then c.A else c.P)
		end
		v:Put(0.18, 0.9, 0.1, 0.55, 5.35, -0.56, c.S, false, 0, 0, -18)
		v:Put(0.1, 1.0, 0.1, 0.95, 4.3, -0.4, c.A) -- Quasten
		v:Put(0.24, 0.34, 0.24, 0.95, 3.8, -0.4, K.Gold, true)
	end)
	v:Group("Tail", at(0, 1.0, 1.1))
	for number = 1, 9 do
		local s = (number - 5) / 4
		local points = { vec(0, 0.9, 1.0), vec(s * 1.8, 1.2, 2.2), vec(s * 3.6, 2.6 + (1 - math.abs(s)) * 2.0, 2.4), vec(s * 3.5, 4.3 + (1 - math.abs(s)) * 2.2, 1.5) }
		v:Path(points, 8, function(frame, t, _, length)
			local w = 0.3 + math.sin(math.min(1, t * 1.12) * math.pi) * 0.62
			v:Box(vec(w, length * 1.2, w * 0.7), frame, if t > 0.75 then c.A elseif t > 0.55 then c.S else c.P, t > 0.86)
			v:Box(vec(w * 0.62, length * 1.2, w), frame, if t > 0.75 then c.A elseif t > 0.55 then c.S else shade(c.P, -0.06), t > 0.86)
		end)
	end
	v:Group()
	K.Orbit(v, "Foxfire", 3.2, 3.6, 4, 0.1, rot(6, 0, 6), function(frame, index)
		K.Flame(v, frame.Position.X, frame.Position.Y - 0.4, frame.Position.Z, 0.8, if index % 2 == 0 then c.A else rgb(90, 170, 255), K.White)
	end)
end

-- Koi: springt im Bogen aus einer Welle
function Pets.Koi(v, c)
	local spine = { vec(0, 4.6, -2.6), vec(0, 6.0, -0.8), vec(0, 5.0, 1.8), vec(0, 2.4, 2.4) }
	K.Tube(v, spine, 11, function(t)
		return 0.75 + math.sin((t * 0.85 + 0.12) * math.pi) * 1.0
	end, function(index)
		return if index == 3 or index == 4 or index == 8 then c.S else c.P
	end)
	v:Path(spine, 10, function(frame, t, index)
		local w = 0.75 + math.sin((t * 0.85 + 0.12) * math.pi) * 1.0
		for _, side in { -1, 1 } do -- Schuppen
			for row = 0, 2 do
				v:Box(vec(0.12, 0.5, 0.42), frame * at(side * w * 0.5, 0, (row - 1) * w * 0.32) * rot(45, 0, 0), if (index + row) % 3 == 0 then c.S else shade(c.P, -0.1))
			end
		end
		if index > 2 and index < 8 then
			v:Feather(frame * at(0, 0, w * 0.45) * rot(118, 0, 0) * rot(0, 90, 0), 1.3 - math.abs(index - 5) * 0.15, 0.55, c.S, c.A)
		end
	end)
	v:Group("Head", at(0, 4.7, -2.3))
	K.Ball(v, 0, 4.45, -2.8, 1.4, 1.35, 1.5, c.P, false, rot(-22, 0, 0))
	v:Put(0.9, 0.2, 0.9, 0, 5.05, -2.75, c.S, false, -22)
	v:Put(0.62, 0.5, 0.3, 0, 4.1, -3.5, c.A, false, -22)
	v:Put(0.36, 0.26, 0.32, 0, 4.1, -3.54, K.Ink, false, -22)
	K.SideEyes(v, 0.68, 4.65, -3.05, 0.4, rgb(255, 210, 80))
	v:Mirror(function()
		K.Horn(v, { vec(0.35, 4.0, -3.4), vec(0.9, 3.8, -3.9), vec(1.1, 3.0, -3.7) }, 5, 0.13, 0.1, c.S, c.S, c.A)
	end)
	v:Group("WingR", at(0.7, 4.7, -1.6))
	v:Fan(at(0.7, 4.7, -1.5) * rot(50, 0, 0), 70, 150, 8, function(t)
		return 1.9 - t * 0.5
	end, c.P, c.A, c.S, c.S, 2)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0, 2.7, 2.4))
	for index = -3, 3 do -- schleierartige Schwanzflosse
		v:Feather(at(0, 2.5, 2.4) * rot(index * 15 + 158, 0, 0) * rot(0, 90, 0), 2.6 - math.abs(index) * 0.18, 0.62, if index % 2 == 0 then c.P else c.S, c.A)
	end
	v:Group()
	local water, foam = rgb(70, 170, 235), rgb(215, 245, 255)
	for ring = 0, 1 do -- Wellenkranz
		for index = 0, 15 do
			local frame = at(0, 0.2, 0.9) * rot(0, index * 22.5 + ring * 11, 0) * at(0, 0, -(1.3 + ring * 0.9))
			v:Box(vec(0.75, 0.7 - ring * 0.3, 0.6), frame, shade(water, ring * -0.12))
			v:Spike(frame * at(0, 0.2, 0) * rot(-30 - ring * 20, 0, 0), 1.2 - ring * 0.4 + noise(index, ring) * 0.5, 0.45, water, foam)
		end
	end
	for index = 0, 6 do
		v:Put(0.24, 0.24, 0.24, (noise(index, 1) - 0.5) * 4, 1.6 + noise(index, 2) * 2, 0.5 + (noise(index, 3) - 0.5) * 3, foam, true, 30, 45)
	end
end

-- Tempelwächter: Robe, Pagodenhelm, Laternenstab
function Pets.TempleKeeper(v, c)
	local gold = K.Gold
	for layer = 0, 4 do
		local y, r = 0.95 + layer * 0.52, 1.35 - layer * 0.17
		K.Ruff(v, at(0, y + 0.45, 0), r, r * 0.85, 14, 0.95, if layer % 2 == 0 then c.P else shade(c.P, -0.2), if layer == 0 then c.A elseif layer % 2 == 0 then c.S else shade(c.P, 0.25), 9, layer == 0)
		v:Put(r * 1.7, 0.56, r * 1.45, 0, y, 0, c.Dark)
	end
	v:Put(1.9, 1.3, 1.35, 0, 3.75, 0, c.P)
	v:Put(1.45, 0.34, 1.45, 0, 3.2, 0, gold)
	v:Put(0.95, 2.3, 0.12, 0, 1.95, -1.12, c.Dark, false, -9)
	v:Put(0.75, 2.1, 0.14, 0, 2.0, -1.14, c.S, false, -9)
	for index = 0, 3 do
		v:Put(0.42, 0.11, 0.16, 0, 2.75 - index * 0.45, -1.06 - index * 0.07, c.A, true, 0, 0, if index % 2 == 0 then 32 else -32)
	end
	for index = 0, 11 do
		v:Spike(at(0, 4.35, 0) * rot(0, index * 30, 0) * at(0, 0, -0.75) * rot(-62, 0, 0), 1.1, 0.42, c.S, c.A, true)
	end
	v:Group("Head", at(0, 4.4, 0))
	v:Put(1.3, 1.25, 1.2, 0, 5.1, -0.15, c.Dark)
	v:Put(1.1, 1.05, 0.2, 0, 5.08, -0.77, shade(c.P, 0.45))
	K.Eyes(v, at(0, 5.2, -0.89), 0.29, 0.31, c.A, "angry", c.Dark)
	v:Put(0.62, 0.14, 0.12, 0, 4.74, -0.88, K.Ink)
	for tier = 0, 1 do -- Tempeldach als Helm
		local y, wide = 5.82 + tier * 0.75, 1.55 - tier * 0.4
		v:Put(wide * 1.5, 0.22, wide * 1.4, 0, y, -0.15, c.Dark)
		v:Put(wide * 1.15, 0.24, wide * 1.05, 0, y + 0.2, -0.15, c.S)
		v:Put(wide * 0.8, 0.36, wide * 0.72, 0, y + 0.45, -0.15, shade(c.P, 0.2))
		for corner = 0, 3 do
			local frame = at(0, y, -0.15) * rot(0, corner * 90 + 45, 0)
			v:Spike(frame * at(0, 0, -wide * 0.92) * rot(-52, 0, 0), 0.85, 0.32, c.S, gold, true)
			v:Box(vec(0.16, 0.42, 0.16), frame * at(0, -0.3, -wide * 0.95), c.A, true)
		end
	end
	v:Spike(at(0, 7.0, -0.15), 1.1, 0.36, gold, c.A, true)
	v:Group("ArmR", at(0.95, 4.1, 0))
	K.Tube(v, { vec(0.8, 4.2, 0), vec(1.8, 3.9, -0.1), vec(2.2, 3.1, -0.7) }, 5, function(t)
		return 0.75 + t * 0.35
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, -0.15)
	end)
	for index = 0, 6 do
		local t = index / 6
		v:Feather(at(1.2 + t * 1.1, 3.7 - t * 0.6, -0.1 - t * 0.5) * rot(180, 0, -4), 1.1 + t * 0.8, 0.4, if index % 2 == 0 then shade(c.P, -0.25) else c.S, c.A, true)
	end
	v:Put(0.5, 0.45, 0.5, 2.25, 2.95, -0.85, c.Dark)
	v:MirrorGroup("ArmL")
	v:Group("ArmR")
	local wood = rgb(95, 62, 48)
	K.Horn(v, { vec(2.25, 0, -0.98), vec(2.25, 5.0, -0.98), vec(2.2, 8.2, -0.98), vec(3.4, 7.6, -0.98), vec(3.4, 6.5, -0.98) }, 18, 0.26, 0.2, wood, shade(wood, 0.12), gold)
	v:Put(0.55, 0.7, 0.55, 3.38, 5.95, -0.98, c.A, true)
	v:Put(0.8, 0.16, 0.8, 3.38, 5.55, -0.98, c.Dark)
	v:Put(0.8, 0.16, 0.8, 3.38, 6.35, -0.98, c.Dark)
	for corner = 0, 3 do
		v:Box(vec(0.12, 0.8, 0.12), at(3.38, 5.95, -0.98) * rot(0, corner * 90 + 45, 0) * at(0, 0, -0.44), gold)
	end
	v:Group()
end

-- Blütendrache: langer fernöstlicher Drache, schwebt in Schlaufen, hält eine Perle
function Pets.BlossomDragon(v, c)
	local spine = { vec(0, 5.6, -2.6), vec(1.0, 9.0, 0.6), vec(11.5, 6.0, 0.8), vec(4.5, -4.5, 0.4), vec(-13.0, -2.5, 1.0), vec(-10.5, 12.5, 2.4), vec(-1.0, 8.2, 3.4) }
	K.Tube(v, spine, 30, function(t)
		return 0.3 + math.sin(math.min(1, (1 - t) * 1.6 + 0.05) * math.pi * 0.5) * 1.0
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, 0.14)
	end)
	v:Path(spine, 30, function(frame, t, index, length)
		local w = 0.3 + math.sin(math.min(1, (1 - t) * 1.6 + 0.05) * math.pi * 0.5) * 1.0
		local up = vec(0, 1, 0)
		v:Box(vec(w * 0.7, length * 0.8, 0.14), K.Along(frame.Position - up * w * 0.48, frame.UpVector), c.S)
		v:Feather(K.Along(frame.Position + up * w * 0.4, (up + frame.UpVector * 1.1).Unit), 0.85, 0.36, if index % 2 == 0 then c.A else c.S, K.White)
	end)
	for index, t in { 0.2, 0.7 } do -- zwei Beinpaare mit Vogelkrallen
		local spot = Sculpt.Bezier(spine, t)
		for _, side in { -1, 1 } do
			v:Group((if index == 1 then { "LegFL", "LegFR" } else { "LegBL", "LegBR" })[if side < 0 then 1 else 2], CFrame.new(spot))
			local knee, foot = spot + vec(side * 0.5, -0.8, side * 0.7), spot + vec(side * 0.5, -1.4, side * 0.9 - 0.7)
			K.Tube(v, { spot, knee, foot }, 4, function(w)
				return 0.5 - w * 0.16
			end, function()
				return c.P
			end)
			for toe = -1, 1 do
				v:Spike(CFrame.new(foot) * rot(-125, toe * 24, 0), 0.6, 0.2, c.S, K.Gold)
			end
		end
	end
	v:Group("Tail", CFrame.new(Sculpt.Bezier(spine, 0.97)))
	local tip = Sculpt.Bezier(spine, 0.98)
	local flow = (tip - Sculpt.Bezier(spine, 0.9)).Unit
	for index = -3, 3 do -- Schweif wie ein Blütenfächer
		v:Feather(K.Along(tip, (flow + vec(0.1, index * 0.3, 0)).Unit), 2.6 - math.abs(index) * 0.3, 0.6, if index % 2 == 0 then c.A else c.S, K.White, true)
	end
	v:Group("Head", at(0, 5.6, -2.4))
	K.Ball(v, 0, 5.8, -3.0, 1.7, 1.4, 1.6, c.P)
	K.Jaws(v, at(0, 5.6, -3.6), 1.15, 0.95, 1.5, c.P, c.S, K.Mouth, 4, 0.22, 16)
	v:Two(0.4, 0.34, 0.4, 0.3, 6.05, -4.95, shade(c.P, 0.2))
	K.Eyes(v, at(0, 6.15, -3.75), 0.55, 0.38, rgb(255, 220, 90), "angry", c.A)
	for index = 0, 15 do -- Mähne aus Blütenblättern
		v:Feather(at(0, 5.9, -2.5) * rot(0, 0, index * 22.5) * at(0, 0.7, 0) * rot(46 - index % 2 * 14, 0, 0), 1.5, 0.5, if index % 2 == 0 then c.A else c.S, K.White)
	end
	v:Mirror(function()
		K.Horn(v, { vec(0.4, 6.4, -2.9), vec(0.9, 7.4, -2.3), vec(1.0, 8.2, -1.4) }, 6, 0.28, 0.14, rgb(150, 95, 80), rgb(125, 75, 65), c.A, true) -- Hirschgeweih
		v:Spike(at(0.75, 7.2, -2.4) * rot(-30, 0, -20), 0.8, 0.2, rgb(150, 95, 80), c.A, true)
		K.Horn(v, { vec(0.5, 5.75, -4.9), vec(1.6, 6.4, -5.6), vec(2.4, 5.0, -5.0), vec(3.2, 5.8, -4.2) }, 11, 0.16, 0.08, c.S, c.S, c.A, true)
		v:Feather(at(0.35, 5.0, -4.2) * rot(165, 0, 8), 1.1, 0.34, K.White, c.S)
	end)
	v:Group()
	K.Ball(v, 0, 3.6, -3.4, 1.3, 1.3, 1.3, c.A, true)
	v:Put(0.4, 0.4, 0.2, -0.25, 3.9, -4.0, K.White, true)
	K.Orbit(v, "Blossoms", 4.2, 4.6, 9, 0.06, rot(12, 0, 8), function(frame, index)
		for petal = 0, 4 do
			v:Box(vec(0.26, 0.4, 0.1), frame * rot(index * 30, 0, petal * 72) * at(0, 0.26, 0), if index % 2 == 0 then c.S else c.P)
		end
		v:Box(vec(0.2, 0.2, 0.14), frame * rot(index * 30, 0, 0), K.Gold, true)
	end)
end

-- Himmelskranich: steht auf einem Bein, Schwingen wie ein Fächer
function Pets.CelestialCrane(v, c)
	local ink = rgb(45, 35, 60)
	K.Tube(v, { vec(0, 4.4, -0.8), vec(0, 4.2, 0.4), vec(0, 4.6, 1.8) }, 6, function(t)
		return 0.75 + math.sin((t * 0.8 + 0.15) * math.pi) * 0.75
	end, function()
		return c.S
	end)
	K.Coat(v, 0, 4.4, 0.4, 1.6, 1.5, 3.0, 6, 9, 0.75, c.S, c.P, 10)
	K.Leg(v, "LegFR", vec(0.3, 3.8, 0.3), vec(0.3, 0, 0.2), 0.1, 0.5, 0.2, ink, c.A, "bird", ink)
	v:Group("LegBL", at(-0.3, 3.8, 0.3)) -- angezogenes Bein
	K.Tube(v, { vec(-0.3, 3.7, 0.3), vec(-0.35, 2.8, -0.9) }, 3, function()
		return 0.26
	end, function()
		return ink
	end)
	K.Tube(v, { vec(-0.35, 2.8, -0.9), vec(-0.35, 1.9, 0.2) }, 3, function()
		return 0.2
	end, function()
		return c.A
	end)
	for toe = -1, 1 do
		v:Spike(at(-0.35, 1.9, 0.2) * rot(150, toe * 25, 0), 0.7, 0.16, c.A, ink)
	end
	v:Group("Head", at(0, 4.6, -0.9))
	K.Tube(v, { vec(0, 4.6, -0.7), vec(0, 5.0, -2.6), vec(0, 6.6, -0.6), vec(0, 8.0, -1.4) }, 10, function(t)
		return 0.75 - t * 0.35
	end, function(_, t)
		return if t > 0.3 and t < 0.75 then ink else c.S
	end)
	K.Ball(v, 0, 8.2, -1.6, 0.85, 0.8, 1.05, c.S)
	v:Put(0.6, 0.3, 0.8, 0, 8.6, -1.5, c.A, true)
	for index = 0, 5 do
		v:Put(0.3 - index * 0.035, 0.22 - index * 0.025, 0.36, 0, 8.1 - index * 0.02, -2.25 - index * 0.32, if index > 3 then ink else K.Gold)
	end
	K.SideEyes(v, 0.42, 8.3, -1.85, 0.26, c.A)
	for index = -1, 1 do
		v:Feather(at(0, 8.5, -1.2) * rot(62, index * 24, 0), 1.7, 0.28, c.P, c.A, true)
	end
	v:Group()
	K.FeatherWing(v, { vec(0.6, 4.9, 0.2), vec(1.4, 6.4, 0.4), vec(2.2, 7.2, 0.4) }, 155, 8, 4.0, { ink, c.P, c.S }, c.A, true, 16)
	v:Group("Tail", at(0, 4.7, 1.8))
	for index = -3, 3 do -- bodenlange Schmuckfedern
		K.Horn(v, { vec(index * 0.15, 4.8, 1.7), vec(index * 0.5, 5.0, 3.6), vec(index * 0.9, 2.8, 4.2), vec(index * 1.2, 1.6, 5.0) }, 8, 0.42, 0.2, ink, c.P, c.A, true)
	end
	v:Group()
	K.Orbit(v, "Fans", 3.0, 3.6, 5, 0.07, rot(0, 0, 10), function(frame)
		for rib = -2, 2 do -- kleine Papierfächer
			v:Feather(frame * rot(0, 0, rib * 24), 0.9, 0.34, if rib % 2 == 0 then c.S else c.P, c.A, true)
		end
	end)
end

return Pets
