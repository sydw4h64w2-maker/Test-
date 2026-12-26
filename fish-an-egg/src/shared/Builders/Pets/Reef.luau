--!strict
local K = require(script.Parent.Parent.PetParts)
local Sculpt = require(script.Parent.Parent.Sculpt)

local vec, rgb = Vector3.new, Color3.fromRGB
local at, rot, shade, noise = CFrame.new, Sculpt.Rot, Sculpt.Shade, Sculpt.Noise
local WATER, FOAM = rgb(60, 160, 230), rgb(220, 248, 255)

local Pets: { [string]: K.Build } = {}

-- Krabbe: breiter Panzer, eine Schere riesig, Seestern auf dem Rücken
function Pets.Crab(v, c)
	K.Ball(v, 0, 1.5, 0, 3.8, 1.6, 2.6, c.P)
	v:Put(2.9, 0.3, 1.9, 0, 2.25, 0, shade(c.P, 0.14))
	v:Put(2.9, 0.5, 1.7, 0, 0.95, -0.1, c.S)
	for index = -3, 3 do -- Stacheln am Panzerrand
		v:Spike(at(index * 0.52, 1.75, -1.05 + math.abs(index) * 0.13) * rot(-65, 0, -index * 9), 0.45, 0.26, c.P, c.S)
	end
	for index = 0, 7 do
		v:Put(0.24, 0.1, 0.24, (noise(index, 1) - 0.5) * 2.6, 2.42, (noise(index, 2) - 0.5) * 1.5, c.S, false, 0, 45)
	end
	for ray = 0, 4 do -- Seestern
		v:Box(vec(0.3, 0.2, 0.62), at(0.7, 2.5, 0.35) * rot(0, ray * 72, 0) * at(0, 0, -0.34), c.A)
		v:Box(vec(0.12, 0.24, 0.5), at(0.7, 2.5, 0.35) * rot(0, ray * 72, 0) * at(0, 0, -0.3), shade(c.A, 0.5), true)
	end
	v:Group("Head", at(0, 2.0, -0.9))
	v:Two(0.22, 0.95, 0.22, 0.48, 2.7, -1.0, c.P, false, -8, 0, -8)
	v:Mirror(function()
		K.Ball(v, 0.56, 3.35, -1.1, 0.85, 0.9, 0.8, K.White)
	end)
	K.Eyes(v, at(0, 3.35, -1.52), 0.56, 0.44, rgb(70, 190, 220), "round")
	v:Group()
	v:Put(0.9, 0.14, 0.12, 0, 1.35, -1.36, K.Ink)
	v:Two(0.16, 0.24, 0.12, 0.2, 1.24, -1.38, K.Bone)
	for index = 0, 2 do
		for _, side in { -1, 1 } do
			local z = -0.3 + index * 0.65
			K.BugLeg(v, `Leg{if (index % 2 == 0) == (side < 0) then "FL" else "FR"}{index}{side}`, vec(side * 1.6, 1.2, z), vec(side * 2.6, 1.9, z + index * 0.3), vec(side * 3.1, 0, z + index * 0.55), 0.36, c.P, c.S)
		end
	end
	local function claw(side: number, big: number)
		v:Group(if side > 0 then "ArmR" else "ArmL", at(side * 1.5, 1.5, -0.7))
		K.Tube(v, { vec(side * 1.5, 1.5, -0.8), vec(side * 2.6, 1.7, -1.4), vec(side * 2.4, 2.6, -2.0) }, 4, function()
			return 0.5
		end, function(index)
			return if index % 2 == 0 then c.P else shade(c.P, -0.12)
		end)
		local palm = at(side * 2.35, 2.7 + big * 0.5, -2.1) * rot(-12, 0, side * -10)
		K.Ball(v, side * 2.35, 2.7 + big * 0.5, -2.1, big * 1.3, big * 1.3, big * 0.95, c.P, false, rot(-12, 0, side * -10))
		for finger = -1, 1, 2 do
			for step = 0, 4 do
				local bend = finger * (0.36 + math.sin(step / 4 * math.pi) * 0.22 - step * 0.05)
				v:Box(vec(0.46 - step * 0.07, 0.4, 0.6 - step * 0.08) * big, palm * at(bend * big, (0.6 + step * 0.32) * big, 0), if step > 2 then c.S else shade(c.P, step * 0.05))
				if step > 0 and step < 4 then
					v:Box(Vector3.one * 0.16 * big, palm * at((bend - finger * 0.24) * big, (0.6 + step * 0.32) * big, 0) * rot(0, 0, 45), K.White)
				end
			end
		end
	end
	claw(1, 1.35)
	claw(-1, 0.85)
	v:Group()
end

-- Meeresschildkröte: gleitet durchs Wasser, Sechseckpanzer mit kleinem Korallengarten
function Pets.SeaTurtle(v, c)
	for layer = 0, 5 do
		local r = math.sqrt(1 - (layer / 6.4) ^ 2)
		for turn = 0, 2 do
			v:Put(3.3 * r, 0.26 + turn * 0.004, 1.9 * r, 0, 2.6 + layer * 0.24, 0.3, shade(c.A, layer * 0.05 - 0.12), false, 0, turn * 60)
		end
	end
	for turn = 0, 2 do
		v:Put(3.6, 0.24 + turn * 0.004, 2.1, 0, 2.42, 0.3, c.S, false, 0, turn * 60)
		v:Put(2.8, 0.4 + turn * 0.004, 1.6, 0, 2.15, 0.3, shade(c.S, -0.12), false, 0, turn * 60)
	end
	v:Put(0.9, 0.2, 0.9, 0, 4.05, 0.3, c.P, false, 0, 45)
	for index = 0, 5 do -- Panzerplatten
		local frame = at(0, 3.35, 0.3) * rot(0, index * 60 + 30, 0) * at(0, 0.02, -1.42) * rot(-48, 0, 0)
		v:Box(vec(0.9, 0.2, 0.75), frame, c.P)
		v:Box(vec(0.55, 0.26, 0.45), frame, c.S)
	end
	K.Horn(v, { vec(-0.4, 3.9, 0.7), vec(-0.6, 4.7, 0.8), vec(-1.1, 5.2, 0.7) }, 4, 0.26, 0.2, rgb(255, 110, 130), rgb(255, 140, 150), rgb(255, 190, 180), true)
	K.Horn(v, { vec(-0.45, 4.2, 0.75), vec(0.1, 4.7, 0.9), vec(0.1, 5.4, 1.0) }, 4, 0.24, 0.18, rgb(255, 110, 130), rgb(255, 140, 150), rgb(255, 190, 180), true)
	for ray = 0, 6 do
		v:Spike(at(0.6, 4.0, 0) * rot(0, ray * 51, 0) * rot(32, 0, 0), 0.6, 0.18, rgb(190, 110, 230), rgb(255, 200, 255), true)
	end
	v:Group("Head", at(0, 2.5, -1.5))
	K.Tube(v, { vec(0, 2.4, -1.2), vec(0, 2.6, -2.1), vec(0, 3.0, -2.6) }, 3, function()
		return 0.95
	end, function()
		return c.P
	end)
	K.Ball(v, 0, 3.15, -2.95, 1.35, 1.2, 1.4, c.P)
	for index = 0, 5 do
		v:Put(0.34, 0.1, 0.34, (index % 3 - 1) * 0.36, 3.74, -3.2 + index // 3 * 0.42, c.A, false, 0, 45)
	end
	v:Put(0.8, 0.3, 0.3, 0, 2.85, -3.58, c.S)
	v:Put(0.6, 0.1, 0.32, 0, 2.72, -3.62, K.Ink)
	K.SideEyes(v, 0.64, 3.25, -3.2, 0.44, rgb(90, 220, 200))
	v:Group("WingR", at(1.4, 2.4, -0.8)) -- lange Vorderflossen
	for index = 0, 8 do
		local t = index / 8
		local spot = Sculpt.Bezier({ vec(1.3, 2.4, -0.8), vec(2.8, 2.7, -1.4), vec(3.9, 1.8, 0.2) }, t)
		v:Put(0.6, 0.24, 1.3 - t * 0.85, spot.X, spot.Y, spot.Z, if index % 2 == 0 then c.P else shade(c.P, 0.12), false, 0, -20 - t * 40)
		v:Put(0.3, 0.28, 0.3, spot.X, spot.Y, spot.Z, c.A, false, 0, 45)
	end
	v:MirrorGroup("WingL")
	v:Mirror(function()
		for index = 0, 3 do
			v:Put(0.6 - index * 0.06, 0.22, 0.75 - index * 0.12, 1.3 + index * 0.34, 2.2 - index * 0.12, 1.9 + index * 0.24, if index % 2 == 0 then c.P else shade(c.P, 0.12), false, 0, -40)
		end
	end)
	v:Group("Tail", at(0, 2.3, 2.1))
	v:Spike(at(0, 2.3, 2.0) * rot(100, 0, 0), 0.8, 0.4, c.P, c.P)
	v:Group()
	for index = 0, 6 do -- Blasen tragen sie
		local size = 0.3 + noise(index, 4) * 0.35
		v:Put(size, size, size, (noise(index, 1) - 0.5) * 3, 0.3 + index * 0.24, 0.8 + (noise(index, 3) - 0.5) * 2, FOAM, true, 45, 45)
	end
end

-- Hammerhai: jagt im Bogen, Narben und Kiemen
function Pets.HammerShark(v, c)
	local spine = { vec(0, 2.3, -2.4), vec(0, 3.2, -0.6), vec(0, 2.9, 1.8), vec(0.4, 2.6, 3.8) }
	K.Tube(v, spine, 11, function(t)
		return 1.0 + math.sin(math.min(1, t * 1.25 + 0.16) * math.pi) * 0.95 - t * 0.35
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, -0.05)
	end)
	v:Path(spine, 9, function(frame, t)
		local w = 1.0 + math.sin(math.min(1, t * 1.25 + 0.16) * math.pi) * 0.95 - t * 0.35
		v:Box(vec(w * 0.7, 0.6, 0.2), K.Along(frame.Position - vec(0, w * 0.47, 0), frame.UpVector), c.S)
		v:Both(vec(0.1, 0.45, 0.12), K.Along(vec(0, 0, 0), vec(0, 0, 1)) + vec(w * 0.5, frame.Position.Y + 0.05, frame.Position.Z), c.A, true)
	end)
	for index = 0, 4 do
		v:Two(0.12, 0.75 - index * 0.06, 0.14, 0.92, 2.8, -1.4 + index * 0.27, K.Ink, false, 18)
	end
	v:Group("Head", at(0, 2.5, -2.0))
	K.Ball(v, 0, 2.5, -2.6, 1.7, 1.2, 1.8, c.P)
	for index = -5, 5 do -- Hammer
		local bend = math.abs(index) * 0.09
		v:Put(0.52, 0.55 + (if math.abs(index) == 5 then 0.2 else 0), 1.0, index * 0.46, 2.65 - bend * 0.3, -3.5 + bend, if index % 2 == 0 then c.P else shade(c.P, 0.08))
		v:Put(0.5, 0.14, 0.9, index * 0.46, 2.34 - bend * 0.3, -3.48 + bend, c.S)
	end
	K.SideEyes(v, 2.56, 2.55, -3.05, 0.5, c.A)
	v:Put(1.2, 0.5, 1.2, 0, 2.0, -2.9, K.Mouth)
	v:Put(1.0, 0.25, 1.1, 0, 1.68, -2.75, c.S, false, 12)
	for index = -2, 2 do
		v:Spike(at(index * 0.24, 2.25, -3.52 + math.abs(index) * 0.08) * rot(180, 0, 0), 0.36, 0.2, K.White)
		v:Spike(at(index * 0.22, 1.76, -3.28 + math.abs(index) * 0.08), 0.28, 0.18, K.White)
	end
	v:Group()
	local function fin(base: CFrame, tall: number, long: number)
		for index = 0, 5 do
			local t = index / 5
			v:Box(vec(0.22, tall / 6 * 1.06, long * (1 - t * 0.78)), base * at(0, tall * (t * 0.86 + 0.06), long * t * 0.42), if index == 5 then c.S else shade(c.P, -t * 0.12))
		end
	end
	fin(at(0, 3.8, -0.1), 2.0, 1.7) -- Rückenflosse
	fin(at(0.1, 3.4, 2.4), 0.8, 0.8)
	v:Group("WingR", at(0.9, 2.4, -0.6))
	fin(at(0.8, 2.4, -0.5) * rot(0, 0, -112), 2.5, 1.4)
	v:MirrorGroup("WingL")
	v:Group("Tail", at(0.2, 2.7, 3.2))
	fin(at(0.4, 2.8, 3.8) * rot(28, 0, 0), 2.4, 1.1)
	fin(at(0.4, 2.7, 3.8) * rot(138, 0, 0), 1.5, 0.9)
	v:Group()
	for index = 0, 13 do -- Bugwelle am Boden
		local frame = at(0, 0.25, 0.4) * rot(0, index * 25.7, 0) * at(0, 0, -(1.4 + index % 2 * 0.6))
		v:Box(vec(0.8, 0.5, 0.6), frame, if index % 2 == 0 then WATER else shade(WATER, 0.2))
		v:Spike(frame * rot(-28, 0, 0), 1.2 + noise(index, 1) * 0.6, 0.42, WATER, FOAM)
	end
end

-- Qualle: leuchtende Glocke, Schleier und wehende Tentakel
function Pets.Jellyfish(v, c)
	v:Group("Head", at(0, 4.6, 0))
	K.Dome(v, at(0, 4.6, 0), 2.5, 2.1, c.P, c.A, true)
	for index = 0, 11 do -- Lappen am Rand
		local frame = at(0, 4.6, 0) * rot(0, index * 30, 0) * at(0, 0, -2.3)
		v:Box(vec(0.95, 0.7, 0.3), frame * rot(8, 0, 0), if index % 2 == 0 then c.P else c.S)
		v:Box(vec(0.55, 0.3, 0.34), frame * at(0, -0.42, 0.03), c.A, true)
		if index % 2 == 0 then
			for step = 0, 3 do
				v:Box(vec(0.16, 0.42, 0.14), at(0, 4.7, 0) * rot(0, index * 30, 0) * rot(-14 - step * 18, 0, 0) * at(0, 0, 0) * at(0, 0.1, -2.36 + step * 0.03), c.S, true)
			end
		end
	end
	for index = 0, 5 do -- Punkte auf der Glocke
		local frame = at(0, 4.6, 0) * rot(0, index * 60 + 30, 0) * at(0, 1.45, -1.72) * rot(-52, 0, 0)
		v:Box(vec(0.5, 0.5, 0.16), frame, c.A, true)
	end
	K.Eyes(v, at(0, 5.15, -2.32) * rot(-10, 0, 0), 0.7, 0.62, c.A, "round")
	v:Put(0.4, 0.14, 0.12, 0, 4.85, -2.42, K.Ink)
	v:Two(0.38, 0.22, 0.1, 1.15, 4.92, -2.18, rgb(255, 150, 190), true, 0, -24)
	v:Group("Tail", at(0, 4.4, 0))
	for arm = 0, 3 do -- gekräuselte Schleier in der Mitte
		local a = arm * 90 + 45
		local turn = at(0, 0, 0) * rot(0, a, 0)
		local points = {}
		for step = 0, 4 do
			points[step + 1] = (turn * at(0, 4.4 - step * 1.05, -0.45 - math.sin(step * 1.4) * 0.6)).Position
		end
		v:Path(points, 12, function(frame, t, index, length)
			v:Box(vec(0.85 - t * 0.5, length * 1.1, 0.22), frame * rot(0, a + (index % 2) * 50, 0), if index % 2 == 0 then c.S else shade(c.P, 0.25))
			v:Box(vec(0.18, length * 1.1, 0.3), frame * rot(0, a, 0), c.A, true)
		end)
	end
	for side = 0, 1 do
		v:Group(if side == 0 then "ArmL" else "ArmR", at(0, 4.5, 0))
		for index = 0, 5 do -- lange, dünne Tentakel
			local a = math.rad(side * 180 + index * 30 + 15)
			local out = vec(math.cos(a), 0, math.sin(a))
			K.Horn(v, { out * 2.0 + vec(0, 4.5, 0), out * 2.9 + vec(0, 3.4, 0), out * 1.2 + vec(0, 2.0, 0), out * 2.7 + vec(0, 0.9, 0), out * 2.2 + vec(0, 0.1 + index % 2 * 0.5, 0) }, 10, 0.24, 0.13, c.P, c.S, c.A, true)
		end
	end
	v:Group()
	K.Orbit(v, "Bubbles", 3.0, 3.1, 7, 0.06, rot(10, 0, 14), function(frame, index)
		local size = 0.24 + index % 3 * 0.12
		v:Box(Vector3.one * size, frame * rot(45, 0, 45), FOAM, true)
	end)
end

-- Krake: Kapuzenkopf, acht Fangarme, einer hält ein Schiffsruder
function Pets.Kraken(v, c)
	v:Group("Head", at(0, 2.4, 0))
	K.Ball(v, 0, 3.4, 0, 2.9, 2.6, 2.6, c.P)
	K.Tube(v, { vec(0, 4.0, 0.2), vec(0, 6.0, 0.2), vec(0, 7.0, 1.8), vec(0, 5.8, 2.8) }, 9, function(t)
		return 2.6 - math.abs(t - 0.35) * 1.4 - t * 0.5
	end, function(index)
		return if index % 3 == 0 then shade(c.P, 0.12) else c.P
	end)
	for index = 0, 15 do -- leuchtende Flecken
		local a = noise(index, 1) * math.pi * 1.6 - math.pi * 0.8
		local y = 4.4 + noise(index, 2) * 2.0
		v:Box(vec(0.34, 0.34, 0.14), at(0, y, 0.2 + math.max(0, y - 5.4) * 0.5) * rot(0, math.deg(a), 0) * at(0, 0, -1.22) * rot(0, 0, 45), c.A, true)
	end
	v:Mirror(function() -- Kopfflossen
		for index = 0, 4 do
			v:Put(0.95 - index * 0.13, 0.5, 0.24, 1.35 + index * 0.24, 5.5 + index * 0.3, 0.8, if index % 2 == 0 then c.S else c.P, false, 0, -20, 30)
		end
		K.Ball(v, 0.95, 3.7, -0.95, 1.05, 1.0, 0.8, shade(c.P, 0.12))
	end)
	K.Eyes(v, at(0, 3.7, -1.42), 0.95, 0.66, c.A, "slit")
	v:Two(1.25, 0.3, 0.6, 0.9, 4.2, -1.3, c.Dark, false, 0, 0, 20)
	K.Horn(v, { vec(0, 3.0, -1.3), vec(0, 2.9, -1.9), vec(0, 2.3, -1.9) }, 3, 0.62, 0.3, K.Ink, K.Ink, K.Ink)
	v:Group()
	K.Ball(v, 0, 2.0, 0, 2.3, 1.4, 2.2, shade(c.P, -0.1))
	for index = 0, 7 do
		local a = math.rad(index * 45 + 22.5)
		local out, side = vec(math.sin(a), 0, -math.cos(a)), vec(math.cos(a), 0, math.sin(a)) * (if index % 2 == 0 then 1 else -1)
		local raised = index == 0 or index == 7
		local points = if raised
			then { out * 0.8 + vec(0, 1.8, 0), out * 2.8 + vec(0, 0.3, 0), out * 3.6 + vec(0, 3.0, 0), out * 2.2 + side * 0.9 + vec(0, 4.2, 0), out * 2.9 + side * 1.6 + vec(0, 5.6, 0) }
			else { out * 0.8 + vec(0, 1.8, 0), out * 2.0 + vec(0, 1.7, 0), out * 2.8 + vec(0, 0.1, 0), out * 3.8 + side * 0.6 + vec(0, 0.2, 0), out * 3.4 + side * 2.0 + vec(0, 1.8, 0) }
		v:Group(({ "ArmR", "LegBR", "LegFR", "LegFR2", "LegFL2", "LegFL", "LegBL", "ArmL" })[index + 1], CFrame.new(out * 0.8 + vec(0, 1.8, 0)))
		K.Tube(v, points, 11, function(t)
			return 0.95 - t * 0.68
		end, function(step)
			return if step % 2 == 0 then c.P else shade(c.P, 0.08)
		end)
		v:Path(points, 10, function(frame, t) -- Saugnäpfe
			local w = 0.95 - t * 0.68
			v:Box(vec(w * 0.45, w * 0.45, 0.16), frame * CFrame.new((frame:VectorToObjectSpace(if raised then -out else out)).Unit * w * 0.52), c.S)
		end)
		if index == 7 then -- Steuerrad
			local wheel = CFrame.new(points[5] + vec(0, 0.3, -0.2))
			for spoke = 0, 7 do
				local turn = wheel * rot(0, 0, spoke * 45)
				v:Box(vec(0.7, 0.24, 0.3), turn * at(0, 0.85, 0) * rot(0, 0, 0), rgb(150, 95, 55))
				v:Box(vec(0.16, 1.4, 0.16), turn * at(0, 0.7, 0), if spoke % 2 == 0 then K.Gold else rgb(110, 68, 40))
			end
			v:Box(vec(0.42, 0.42, 0.42), wheel * rot(0, 0, 45), c.A, true)
		end
	end
	v:Group()
	K.Orbit(v, "Coins", 1.0, 3.9, 8, 0.05, rot(6, 0, -6), function(frame, index)
		v:Box(vec(0.46, 0.46, 0.12), frame * rot(0, index * 50, 0), K.Gold, true)
		v:Box(vec(0.6, 0.28, 0.12), frame * rot(0, index * 50, 0), K.Gold, true)
	end)
end

-- Leviathan: Urzeit-Seeschlange, deren Rumpf in Buckeln aus dem Strudel ragt
function Pets.Leviathan(v, c)
	local deep = shade(WATER, -0.35)
	for ring = 0, 2 do -- Strudel
		for index = 0, 17 do
			local frame = at(0, 0.2 + ring * 0.05, 0.6) * rot(0, index * 20 + ring * 8, 0) * at(0, 0, -(1.6 + ring * 1.1))
			v:Box(vec(0.9 + ring * 0.25, 0.45, 1.1), frame, if (index + ring) % 3 == 0 then FOAM elseif ring == 1 then WATER else deep)
			if ring == 2 and index % 2 == 0 then
				v:Spike(frame * rot(-36, 24, 0), 1.0 + noise(index, 3) * 0.7, 0.5, WATER, FOAM)
			end
		end
	end
	local function coil(points: { Vector3 }, count: number, from: number, to: number)
		K.Tube(v, points, count, function(t)
			return from + (to - from) * t
		end, function(index)
			return if index % 2 == 0 then c.P else shade(c.P, -0.12)
		end)
		v:Path(points, count, function(frame, t, index, length)
			local w = from + (to - from) * t
			local center = Sculpt.Bezier(points, 0.5)
			local out = frame:VectorToObjectSpace(vec(frame.Position.X - center.X, frame.Position.Y - 0.6, frame.Position.Z - center.Z))
			local flat = vec(out.X, 0, out.Z)
			if flat.Magnitude > 0.05 then
				local normal = CFrame.lookAt(Vector3.zero, flat.Unit)
				v:Box(vec(w * 0.7, length * 0.7, 0.22), frame * normal * at(0, 0, -w * 0.48), c.A, index % 3 == 0)
				v:Spike(frame * normal * at(0, 0, -w * 0.45) * rot(-68, 0, 0), w * 0.75, w * 0.32, c.Dark, c.S, true)
			end
		end)
	end
	coil({ vec(1.1, -0.2, 1.4), vec(1.5, 5.4, 1.9), vec(3.9, 5.0, 1.3), vec(4.0, -0.2, 0.6) }, 10, 1.55, 1.25)
	coil({ vec(-1.4, -0.2, 2.4), vec(-1.6, 3.8, 2.8), vec(-3.9, 3.8, 2.0), vec(-4.0, -0.2, 1.4) }, 9, 1.15, 0.9)
	v:Group("Tail", at(-3.4, 0.4, -1.0))
	K.Tube(v, { vec(-3.3, -0.1, -0.6), vec(-3.7, 1.6, -1.0), vec(-3.3, 2.8, -1.6) }, 5, function(t)
		return 0.8 - t * 0.4
	end, function()
		return c.P
	end)
	v:Fan(at(-3.3, 2.7, -1.6) * rot(0, 24, 0), -58, 58, 12, function(t)
		return 2.0 - math.sin(t * math.pi) * 0.7
	end, c.P, c.S, c.Dark, c.A, 4, true)
	v:Group()
	local neck = { vec(0, -0.2, 0.8), vec(0, 3.6, 2.4), vec(0, 6.8, 1.4), vec(0, 7.2, -1.4) }
	K.Tube(v, neck, 12, function(t)
		return 2.0 - t * 0.7
	end, function(index)
		return if index % 2 == 0 then c.P else shade(c.P, -0.12)
	end)
	v:Path(neck, 12, function(frame, t, index, length)
		local w = 2.0 - t * 0.7
		v:Box(vec(w * 0.72, length * 0.8, 0.24), frame * at(0, 0, -w * 0.48), if index % 2 == 0 then c.S else shade(c.S, -0.14))
		v:Both(vec(0.14, 0.34, 0.34), CFrame.new(vec(w * 0.51, frame.Position.Y, frame.Position.Z)) * rot(45, 0, 0), c.A, true)
	end)
	K.Ridge(v, { neck[2] + vec(0, -1.0, 0.3), neck[3] + vec(0, -0.6, 1.0), neck[4] + vec(0, 0.4, 1.2) }, 8, function(t)
		return 1.3 - t * 0.4
	end, 0.42, c.Dark, c.A, true, 52)
	v:Group("Head", at(0, 6.9, -0.9))
	K.Ball(v, 0, 7.0, -1.6, 2.1, 1.5, 1.9, c.P)
	K.Jaws(v, at(0, 6.9, -2.2), 1.75, 1.3, 2.3, c.P, c.S, c.A, 6, 0.42, 30, true)
	K.Eyes(v, at(0, 7.45, -2.4), 0.72, 0.44, c.A, "angry", c.Dark)
	v:Mirror(function()
		v:Fan(at(0.95, 6.9, -1.0) * rot(0, -34, 0), 20, 150, 12, function(t) -- Ohrflossen
			return 2.2 - math.abs(t - 0.4) * 1.3
		end, c.P, c.S, c.Dark, c.A, 4, true)
		K.Horn(v, { vec(0.6, 7.6, -1.5), vec(0.9, 8.8, -0.8), vec(0.6, 9.6, 0.2) }, 6, 0.42, 0.16, c.Dark, shade(c.Dark, 0.2), c.A, true)
		K.Horn(v, { vec(0.6, 6.3, -3.4), vec(1.5, 5.6, -3.8), vec(1.3, 4.2, -3.2) }, 7, 0.2, 0.1, c.S, c.S, c.A, true)
	end)
	K.Horn(v, { vec(0, 7.7, -1.9), vec(0, 10.2, -2.2), vec(0, 10.6, -4.6), vec(0, 9.2, -5.2) }, 8, 0.24, 0.16, c.Dark, c.Dark, c.Dark) -- Leuchtangel
	K.Ball(v, 0, 8.9, -5.2, 0.75, 0.75, 0.75, c.A, true)
	v:Group()
	K.Orbit(v, "Drops", 4.2, 4.6, 12, 0.07, rot(-8, 0, 10), function(frame, index)
		v:Spike(frame, 0.55, 0.36, WATER, FOAM, true)
		v:Box(Vector3.one * (0.2 + index % 3 * 0.1), frame * at(0, -0.2, 0) * rot(45, 0, 45), FOAM, true)
	end)
end

return Pets
