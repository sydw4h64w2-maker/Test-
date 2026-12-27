--!strict
-- Kosmos: Das Ei startet wie eine Rakete, durchbricht die Wolken und fliegt durchs All in ein Schwarzes Loch.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix, Curve = Kit.Smooth, Kit.Part01, Kit.Mix, Kit.Curve

return function(k: Kit.Kit): Kit.Film
	local glow = rgb(170, 120, 255)
	local rnd = k.Random
	k:Sky(rgb(30, 48, 110), rgb(8, 10, 34), rgb(120, 130, 220))
	k:StarField(170, rgb(170, 190, 255))
	k:Fog(rgb(14, 12, 40), 200, 1400)

	-- Startplatz auf einer kleinen Bergkuppe
	k:Sheet(9, 20, function(i, j)
		local a, r = j % 20 / 20 * 2 * PI, i * 4.6
		return vec(math.cos(a) * r, if i < 4 then -0.6 else -0.6 - (i - 3) ^ 1.7 * 1.2 + Kit.Noise(i * 2, j % 20 * 1.7) * 2.2, math.sin(a) * r)
	end, function(i, j)
		return rgb(46, 70, 92):Lerp(rgb(70, 104, 104), Kit.Noise(i * 3, j * 2))
	end, { Mat = Enum.Material.Slate })
	k:Rod(13, 1, cf(0, -0.3, 0), rgb(92, 96, 120), { Mat = Enum.Material.DiamondPlate })
	k:Rod(9.6, 0.3, cf(0, 0.25, 0), rgb(255, 176, 60), { Neon = true })
	k:Rod(9, 0.4, cf(0, 0.28, 0), rgb(56, 60, 84), { Mat = Enum.Material.Metal })
	for index = 0, 11 do
		local at = turn(0, index * PI / 6, 0)
		k:Ball(vec(0.7, 0.7, 0.7), at * cf(0, 0.5, -6), if index % 2 == 0 then rgb(255, 90, 90) else rgb(120, 220, 255), { Neon = true })
	end
	-- Startturm
	for _, x in { 5, 7.4 } do
		for _, z in { 1.2, 3.6 } do
			k:Bar(vec(x, 0, z), vec(x, 17, z), 0.36, rgb(220, 70, 70), { Mat = Enum.Material.Metal })
		end
	end
	for level = 0, 7 do
		local y = level * 2.2
		k:Bar(vec(5, y, 1.2), vec(7.4, y + 2.2, 1.2), 0.2, rgb(235, 235, 245))
		k:Bar(vec(7.4, y, 3.6), vec(5, y + 2.2, 3.6), 0.2, rgb(235, 235, 245))
		k:Bar(vec(5, y, 3.6), vec(5, y + 2.2, 1.2), 0.2, rgb(235, 235, 245))
	end
	k:Box(vec(5, 0.5, 1.4), cf(3.6, 9, 2.4), rgb(220, 70, 70))
	k:Ball(vec(1, 1, 1), cf(6.2, 17.6, 2.4), rgb(255, 60, 60), { Neon = true })

	-- Wolkendecke
	for index = 1, 70 do
		local a, r = index * 2.4, 16 + (index % 24) * 4.6
		local size = rnd:NextNumber(12, 26)
		k:Ball(vec(size, size * 0.5, size * 0.8), cf(math.cos(a) * r, 74 + index % 6 * 5, math.sin(a) * r), rgb(150, 160, 210):Lerp(WHITE, index % 4 * 0.2), { Shadow = false, Fade = 0.08 })
	end
	local streaks = {}
	for index = 1, 40 do
		streaks[index] = k:Box(vec(0.12, 9, 0.12), cf(0, -90, 0), rgb(190, 210, 255), { Neon = true, Fade = 0.45 })
	end

	-- Planeten aus feinen Scheiben, dadurch bekommen sie Streifen
	local function planet(radius: number, tones: { Color3 }, ring: { Color3 }?): any
		return k:Model(function()
			for slice = 0, 33 do
				local y = (slice + 0.5) / 34 * 2 - 1
				k:Rod(math.sqrt(1 - y * y) * radius * 2, radius * 2 / 34 + 0.05, cf(0, y * radius, 0), tones[math.floor(Kit.Noise(slice * 0.9, 3) * #tones * 0.999) + 1], { Shadow = false })
			end
			if ring then
				for index = 0, 59 do
					for band, tone in ring do
						local r = radius * (1.35 + band * 0.16)
						k:Box(vec(r * 2 * PI / 60 + 0.3, 0.12, radius * 0.13), turn(0, index * PI / 30, 0) * cf(0, 0, -r), tone, { Shadow = false, Fade = 0.12 })
					end
				end
			end
		end)
	end
	local saturn = planet(26, { rgb(255, 196, 120), rgb(240, 150, 90), rgb(255, 224, 170), rgb(214, 120, 90) }, { rgb(255, 226, 180), rgb(200, 150, 220), rgb(255, 190, 150), rgb(140, 120, 220) })
	k:Put(saturn, cf(46, 300, 150) * turn(0.42, 0, 0.3))
	local jade = planet(11, { rgb(90, 230, 220), rgb(60, 170, 220), rgb(150, 255, 220) })
	k:Put(jade, cf(-30, 296, 96) * turn(0.2, 0, -0.4))
	local moon = k:Model(function()
		k:Ball(vec(16, 16, 16), cf(), rgb(200, 200, 214), { Mat = Enum.Material.Slate })
		for index = 1, 20 do
			k:Ball(vec(3.4, 3.4, 1) * rnd:NextNumber(0.4, 1.2), turn(0, index * 2.4, 0) * turn(math.sin(index * 5) * 1.2, 0, 0) * cf(0, 0, -7.8), rgb(158, 158, 178))
		end
	end)
	k:Put(moon, cf(16, 246, 44))
	local rocks = {}
	for index = 1, 44 do
		local size = rnd:NextNumber(0.8, 4.4)
		rocks[index] = { At = cf(rnd:NextNumber(-34, 34), 292 + rnd:NextNumber(-16, 18), 110 + rnd:NextNumber(-20, 90)), Part = k:Ball(vec(size, size * 0.7, size * 0.85), cf(), rgb(120, 100, 130):Lerp(rgb(70, 60, 96), index % 4 / 3), { Mat = Enum.Material.Slate }) }
		if math.abs(rocks[index].At.X) < 6 then
			rocks[index].At *= cf(14, 0, 0)
		end
	end

	-- Sonne, davor ziehen die Umrisse vorbei
	local sunAt = vec(0, 330, 330)
	k:Ball(vec(74, 74, 74), cf(sunAt), rgb(255, 190, 70), { Neon = true })
	for index = 1, 3 do
		k:Ball(vec(74, 74, 74) * (1 + index * 0.09), cf(sunAt), rgb(255, 130 + index * 10, 50), { Neon = true, Fade = 0.66 + index * 0.09 })
	end
	k:Emit({ Kind = "Fire", At = cf(sunAt), Area = vec(66, 66, 4), Rate = 60, Life = { 1.4, 2.4 }, Speed = { 2, 9 }, Spread = 180, Size = { { 0, 5 }, { 0.4, 16 }, { 1, 2 } }, Fade = { { 0, 1 }, { 0.2, 0.6 }, { 1, 1 } }, Colors = { rgb(255, 220, 110), rgb(255, 90, 30) } })

	-- Schwarzes Loch mit glühender Scheibe
	local holeAt = vec(0, 620, 0)
	local hole = k:Model(function()
		k:Ball(vec(24, 24, 24), cf(), rgb(2, 1, 8), { Shadow = false })
		for ring = 0, 8 do
			local r = 15 + ring * 3.4
			local heat = rgb(255, 246, 220):Lerp(rgb(255, 150, 50), math.min(1, ring / 3)):Lerp(rgb(190, 60, 255), math.clamp((ring - 3) / 5, 0, 1))
			for index = 0, 47 do
				if (index * 7 + ring * 11) % 10 < 9 - ring * 0.6 then
					k:Box(vec(r * 2 * PI / 48 + 0.5, 0.24, 3.2 + Kit.Noise(index, ring) * 1.4), turn(0, (index + ring * 0.37) * PI / 24, 0) * cf(0, math.sin(index * 0.7 + ring) * 0.3, -r), heat, { Neon = true, Fade = 0.05 + ring * 0.07 })
				end
			end
		end
	end)
	local halo = k:Model(function() -- Licht, das sich um das Loch biegt
		for index = 0, 59 do
			k:Box(vec(1.5, 0.9, 0.3), turn(0, 0, index * PI / 30) * cf(0, 13.4, 0), rgb(255, 214, 150), { Neon = true })
		end
	end)

	-- Schlussbild: über einem blauen Planeten, dahinter Nebel und Ringplanet
	local stand = vec(0, 900, 0)
	local earth = k:Model(function()
		k:Ball(vec(150, 150, 150), cf(), rgb(40, 110, 220), { Shine = 0.08, Shadow = false })
		k:Ball(vec(155, 155, 155), cf(), rgb(120, 200, 255), { Fade = 0.82, Neon = true })
		for index = 1, 46 do
			local size = rnd:NextNumber(9, 30)
			local spot = turn(0, index * 2.4, 0) * turn(math.asin(index / 23.5 - 1), 0, 0)
			if index % 2 == 0 then
				k:Ball(vec(size, size * 0.7, 3), spot * cf(0, 0, -74.2), rgb(70, 170, 90):Lerp(rgb(190, 180, 110), index % 3 / 3), { Shadow = false })
			else
				k:Ball(vec(size * 1.5, size * 0.3, 2), spot * cf(0, 0, -76.6) * turn(0, 0, 0.3), WHITE, { Shadow = false, Fade = 0.15 })
			end
		end
	end)
	k:Put(earth, cf(stand + vec(-6, -86, 34)))
	local ringed = planet(16, { rgb(255, 140, 190), rgb(200, 90, 220), rgb(255, 190, 220) }, { rgb(255, 220, 250), rgb(150, 200, 255), rgb(220, 160, 255) })
	k:Put(ringed, cf(stand + vec(48, 20, 92)) * turn(0.5, 0, -0.35))
	for index, tone in { rgb(150, 60, 255), rgb(255, 70, 190), rgb(50, 130, 255), rgb(90, 40, 200) } do
		local at = stand + vec(-70 + index * 32, 14 + index % 2 * 34, 150)
		local cloud = k:Emit({ Kind = "Smoke", At = cf(at), Area = vec(60, 36, 10), Rate = 5, Life = { 7, 9 }, Speed = { 0, 1 }, Spread = 180, Size = { { 0, 34 }, { 1, 62 } }, Fade = { { 0, 1 }, { 0.25, 0.84 }, { 0.75, 0.86 }, { 1, 1 } }, Colors = { tone } })
		cloud:Emit(16)
	end
	local wave = {}
	for index = 0, 47 do
		wave[index] = k:Box(vec(1, 0.3, 0.5), cf(0, -90, 0), rgb(255, 210, 255), { Neon = true, Fade = 1 })
	end

	local flame = k:Emit({ Kind = "Fire", At = cf(0, 0.5, 0) * turn(-PI / 2, 0, 0), Area = vec(1.4, 1.4, 0.2), Rate = 70, Life = { 0.25, 0.5 }, Speed = { 14, 26 }, Spread = 10, Size = { { 0, 2.2 }, { 0.4, 1.7 }, { 1, 0.2 } }, Fade = { { 0, 0.45 }, { 1, 1 } }, Colors = { rgb(255, 210, 120), rgb(255, 80, 30) } })
	local smoke = k:Emit({ Kind = "Smoke", At = cf(0, 0.6, 0), Area = vec(8, 0.4, 8), Rate = 40, Life = { 1.2, 2.4 }, Speed = { 8, 18 }, Spread = 89, Drag = 2, Size = { { 0, 3 }, { 1, 14 } }, Fade = { { 0, 0.72 }, { 0.5, 0.82 }, { 1, 1 } }, Colors = { rgb(255, 214, 170), rgb(130, 130, 170) }, Glow = 0.2, Pull = vec(0, 3, 0) })
	local jet = k:Lamp(vec(0, 2, 0), rgb(255, 170, 80), 4, 40)

	-- Das Ei fliegt mit Feuerstrahl; way: Flugrichtung
	local function fly(at: Vector3, way: Vector3, spin: number)
		local pose = CFrame.lookAt(at, at + way, vec(0, 0, 1)) * turn(-PI / 2, 0, 0)
		k:Egg(pose * turn(0, spin, 0))
		k:Put(flame.Parent, pose * cf(0, -0.2, 0) * turn(-PI / 2, 0, 0))
		k:Put(jet.Parent, cf(at - way * 3))
	end
	local cruise = { vec(0, 196, 0), vec(0, 244, 26), vec(6, 286, 70), vec(-4, 298, 130), vec(2, 312, 196) }

	return {
		Glow = glow, Say = "ETWAS SIEHT DICH ...", Stand = cf(stand),
		Shots = {
			{ Weight = 1.3, Step = function(p, t) -- Zündung
				local rise = Part01(p, 0.7, 1) ^ 2 * 5
				fly(vec(math.sin(t * 60) * 0.07 * p, 0.7 + rise, 0), vec(0, 1, 0), 0)
				flame.Rate = 20 + p * 70
				k.Shake = p * p * 0.22
				k:Cam(vec(8.5 - p * 2, 1.3, -11 + p * 2.4), vec(0, 3 + rise * 0.8, 0), 62)
			end },
			{ Weight = 1.6, Start = function()
				smoke.Enabled = false
			end, Step = function(p, t) -- durch die Wolken
				local y = 5 + p ^ 1.6 * 190
				fly(vec(0, y, 0), vec(0, 1, 0), t * 3)
				for index, part in streaks do
					local a = index * 2.4
					k:Set(part, cf(math.cos(a) * (6 + index % 7 * 2), y - 30 + (index * 13 - t * 160) % 60, math.sin(a) * (6 + index % 7 * 2)))
				end
				k:Sky(rgb(30, 48, 110):Lerp(rgb(20, 10, 50), p), rgb(8, 10, 34):Lerp(rgb(3, 2, 12), p), rgb(120, 130, 220):Lerp(rgb(90, 40, 140), p))
				k.Shake = 0.12
				local a = -0.9 + p * 1.5
				k:Cam(vec(math.sin(a) * 9, y - 7 + p * 3, -math.cos(a) * 9), vec(0, y + 4, 0), 74, math.sin(p * PI) * 0.25)
			end },
			{ Weight = 2.4, From = 3, Start = function()
				for _, part in streaks do
					part.Transparency = 1
				end
			end, Step = function(p, t) -- Reise vorbei an Planeten
				local s = p * 0.92 + 0.04
				local at, ahead = Curve(cruise, s), Curve(cruise, s + 0.04)
				fly(at, (ahead - at).Unit, t * 2)
				for index, rock in rocks do
					k:Put(rock.Part, rock.At * turn(t * 0.6 + index, t * 0.4, 0))
				end
				k:Put(saturn, cf(46, 300, 150) * turn(0.42, t * 0.2, 0.3))
				local behind = Curve(cruise, s - 0.11)
				k.Shake = 0.03
				flame.Rate = 30
				k:Cam(behind + vec(-9 + p * 15, 3 + math.sin(p * 4) * 2, 0), at + (ahead - at).Unit * 10, 68, math.sin(p * 5) * 0.3)
			end },
			{ Weight = 1.7, Guess = true, Step = function(p, t) -- Umrisse vor der Sonne
				for index = 0, 2 do
					local share = (p * 1.25 + index * 0.34) % 1.02
					k:Ghost(if index == 2 and p > 0.4 then 0 else index + 1, cf(Mix(-26, 26, share), 324 + math.sin(t * 2 + index) * 2, 268) * turn(0, math.sin(t + index), math.sin(t * 1.4 + index) * 0.5), 2.2)
				end
				k:Cam(vec(math.sin(p * 2) * 5, 322 + p * 4, 236), vec(0, 329, 300), 58 - p * 8, 0.06)
			end },
			{ Weight = 2.4, From = 5, Say = true, Step = function(p, t) -- der Sog des Schwarzen Lochs
				local r = Mix(74, 17, p ^ 1.7)
				local a = p * 5.4
				k:Put(hole, cf(holeAt) * turn(0.22, -t * 1.6, 0))
				local spot = holeAt + vec(math.sin(a) * r, 5 * (1 - p), -math.cos(a) * r)
				k:Egg(cf(spot) * turn(t * 4, t * 3, 0))
				k:Put(flame.Parent, cf(0, -90, 0))
				local eye = holeAt + vec(math.sin(a - 0.34) * (r + 9), 15 * (1 - p) + 3, -math.cos(a - 0.34) * (r + 9))
				k:Put(halo, CFrame.lookAt(holeAt, eye))
				k:Sky(rgb(40, 14, 70), rgb(3, 2, 12), rgb(140, 40, 130))
				k.Shake = p * p * 0.5
				k:Cam(eye, holeAt:Lerp(spot, 0.35 * (1 - p)), 62 + p * p * 46, p * 1.5)
			end },
			{ Weight = 1.3, Start = function() -- Sternenknall: das Pet schwebt über einer Welt
				k:Put(flame.Parent, cf(0, -90, 0))
				k:Bang(1.6, rgb(200, 150, 255), stand + vec(0, 2.6, 0), true)
				k:Sky(rgb(52, 24, 110), rgb(8, 5, 30), rgb(150, 80, 220))
				k:Fog(rgb(30, 14, 70), 300, 2400)
			end, Step = function(p, t)
				k:Pet(cf(stand) * cf(0, (1 - Smooth(p)) * 1.6, 0) * turn((1 - Smooth(p)) * 1.2, (1 - Smooth(p)) * 5, 0))
				for index, part in wave do
					local r = 3 + (1 - (1 - p) ^ 3) * 60
					k:Set(part, cf(stand + vec(0, 2, 0)) * turn(0.35, index * PI / 24, 0) * cf(0, 0, -r), vec(r * 0.135, 0.3, 0.6 + p * 2), 0.1 + p * 0.9)
				end
				k.Shake = 0.5 * (1 - p) ^ 2
				k:Cam(stand + vec(-4 + p * 4, 9 - p * 6, -24 + p * 11), stand + vec(0, 2.4, 0), 60 + 30 * (1 - p) ^ 2, (1 - Smooth(p)) * 0.7)
			end },
		},
		View = function(t)
			return -0.25 + math.sin(t * 0.35) * 0.35, 0.12
		end,
		Pose = function(t)
			return cf(0, math.sin(t * 1.6) * 0.3, 0) * turn(math.sin(t * 0.9) * 0.1, math.sin(t * 1.1) * 0.5, math.sin(t * 1.3) * 0.12)
		end,
		Idle = function(t)
			k:Put(earth, cf(stand + vec(-6, -86, 34)) * turn(0, t * 0.04, 0))
			k:Put(ringed, cf(stand + vec(48, 20, 92)) * turn(0.5, t * 0.15, -0.35))
		end,
	}
end
