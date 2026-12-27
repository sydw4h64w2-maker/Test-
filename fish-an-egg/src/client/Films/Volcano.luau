--!strict
-- Vulkan: Die Kamera stürzt dem Ei in den Krater hinterher, flieht vor der steigenden Lava, dann bricht der Berg aus.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local Smooth, Part01, Mix, Curve = Kit.Smooth, Kit.Part01, Kit.Mix, Kit.Curve
local HOT, LAVA, DEEP = rgb(255, 226, 110), rgb(255, 112, 22), rgb(214, 40, 10)
local RIM, FLOOR = 62, -46 -- Kraterrand und Lavasee

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(150, 50, 30), rgb(30, 12, 26), rgb(255, 130, 50))
	k:Fog(rgb(96, 34, 26), 90, 620)
	local SIDES = 22

	-- Berg: aussen Hang mit Lavarinnen, oben der Kraterrand
	local function slope(i: number, j: number): Vector3
		local a, share = j % SIDES / SIDES * 2 * PI, i / 9
		local r = 13 + share ^ 1.25 * 118
		local ridge = math.abs(math.sin(a * 3.5 + share * 1.6)) * 9 * share
		return vec(math.cos(a) * r, RIM * (1 - share) ^ 1.45 - 4 * share + ridge + Kit.Noise(i * 2.2, j % SIDES * 1.9) * 5 * math.min(1, i), math.sin(a) * r)
	end
	k:Sheet(9, SIDES, slope, function(i, j)
		return rgb(66, 48, 54):Lerp(rgb(34, 24, 32), Kit.Noise(i * 2, j * 3)):Lerp(rgb(120, 46, 30), math.max(0, 1 - i / 3) * 0.5)
	end, { Mat = Enum.Material.Basalt })
	for stream = 0, 6 do
		local last: Vector3? = nil
		for step = 0, 16 do
			local a = stream * 2 * PI / 7 + 0.35 + math.sin(step * 0.8 + stream) * 0.09
			local at = step / 16 * 7.4
			local i, j = math.floor(at), a / (2 * PI) * SIDES
			local j0 = math.floor(j)
			local spot = slope(i, j0):Lerp(slope(i, j0 + 1), j - j0):Lerp(slope(i + 1, j0):Lerp(slope(i + 1, j0 + 1), j - j0), at - i) + vec(0, 0.35, 0)
			if last then
				local wide = 3.4 - step * 0.09
				k:Box(vec(wide, 0.7, (spot - last).Magnitude + 1), CFrame.lookAt((spot + last) / 2, spot), LAVA:Lerp(HOT, step % 3 * 0.25), { Neon = true })
				k:Box(vec(wide * 1.7, 0.5, (spot - last).Magnitude + 1), CFrame.lookAt((spot + last) / 2, spot) * cf(0, -0.1, 0), DEEP, { Neon = true })
			end
			last = spot
		end
	end
	for index = 1, 26 do -- Felsen am Fuss
		local a = index * 2.4
		k:Prop("Volcano", if index % 2 == 0 then "A" else "B", rnd:NextNumber(0.9, 2.2), cf(math.cos(a) * rnd:NextNumber(92, 124), -4, math.sin(a) * rnd:NextNumber(92, 124)) * turn(0, index, 0))
	end
	for index = 0, 23 do -- Lavameer rund um den Berg
		k:Box(vec(62, 2, 190), turn(0, index * PI / 12, 0) * cf(0, -7, -196), rgb(190, 46, 12):Lerp(LAVA, index % 2 * 0.25), { Neon = true })
	end

	-- Schlund: von innen glühende Röhre, unten die Kammer
	k:Sheet(13, 18, function(i, j)
		local a, share = j % 18 / 18 * 2 * PI, i / 13
		local y = Mix(RIM + 3, FLOOR - 3, share)
		local r = (if share < 0.6 then 13 - share * 6 else 9.4 + ((share - 0.6) / 0.4) ^ 0.7 * 26) + Kit.Noise(i * 3.1, j % 18 * 2.3) * 3
		return vec(math.cos(a) * r, y, math.sin(a) * r)
	end, function(i, j)
		return rgb(52, 32, 38):Lerp(rgb(150, 46, 20), (i / 13) ^ 1.6 * 0.8 + Kit.Noise(i, j * 2) * 0.15)
	end, { Mat = Enum.Material.CrackedLava })
	for index = 1, 40 do -- glühende Adern im Schlund
		local a, y = index * 2.4, rnd:NextNumber(FLOOR + 30, RIM - 4)
		k:Box(vec(0.5, rnd:NextNumber(4, 11), 0.5), cf(math.cos(a) * 9.6, y, math.sin(a) * 9.6) * turn(rnd:NextNumber(-0.4, 0.4), 0, rnd:NextNumber(-0.4, 0.4)), if index % 3 == 0 then HOT else LAVA, { Neon = true })
	end
	local lake = k:Rod(74, 3, cf(0, FLOOR, 0), LAVA, { Neon = true })
	local foam = {} -- hellere Schlieren auf dem See
	for index = 1, 26 do
		local a, r = index * 2.4 + 1, 1 + index % 13 * 2.6
		foam[index] = { X = math.cos(a) * r, Z = math.sin(a) * r, Part = k:Ball(vec(7 + index % 4 * 2, 0.4, 2.2), cf(), if index % 3 == 0 then HOT else rgb(255, 160, 50), { Neon = true, Fade = 0.15 }) }
	end
	local crust = {}
	for index = 1, 46 do
		local a, r = index * 2.4, 3 + index % 23 * 1.4
		local size = rnd:NextNumber(2.4, 6)
		crust[index] = { X = math.cos(a) * r, Z = math.sin(a) * r, Part = k:Ball(vec(size, 0.7, size * 0.7), cf(), rgb(90, 26, 18), { Mat = Enum.Material.CrackedLava }) }
	end
	for index = 0, 5 do -- Lavafälle in der Kammer
		local a = index * PI / 3 + 0.5
		k:Box(vec(3.4, 32, 1.6), cf(math.cos(a) * 27, FLOOR + 15, math.sin(a) * 27) * turn(0, -a + PI / 2, 0), if index % 2 == 0 then LAVA else rgb(255, 160, 50), { Neon = true })
	end
	local lampDeep = k:Lamp(vec(0, FLOOR + 12, 0), rgb(255, 130, 50), 5, 60)
	local embers = k:Emit({ Kind = "Spark", At = cf(0, FLOOR + 4, 0) * turn(PI / 2, 0, 0), Area = vec(40, 40, 1), Rate = 60, Life = { 1.6, 3 }, Speed = { 8, 22 }, Spread = 16, Size = { { 0, 0.9 }, { 1, 0 } }, Colors = { HOT, LAVA } })

	-- Fontäne, Lavabomben und Aschewolke
	local fountain = k:Emit({ Kind = "Fire", At = cf(0, RIM - 6, 0) * turn(PI / 2, 0, 0), Area = vec(12, 12, 1), Rate = 0, Life = { 1.1, 1.9 }, Speed = { 46, 84 }, Spread = 13, Pull = vec(0, -46, 0), Size = { { 0, 6 }, { 0.5, 4.5 }, { 1, 1 } }, Fade = { { 0, 0.35 }, { 0.7, 0.6 }, { 1, 1 } }, Colors = { rgb(255, 170, 50), rgb(230, 40, 8) }, Glow = 0.7 })
	local spray = k:Emit({ Kind = "Spark", At = cf(0, RIM - 4, 0) * turn(PI / 2, 0, 0), Area = vec(10, 10, 1), Rate = 0, Life = { 1.2, 2.6 }, Speed = { 40, 100 }, Spread = 32, Pull = vec(0, -40, 0), Size = { { 0, 2 }, { 1, 0 } }, Colors = { HOT, LAVA } })
	local ash = k:Emit({ Kind = "Smoke", At = cf(0, RIM + 14, 0) * turn(PI / 2, 0, 0), Area = vec(26, 26, 1), Rate = 9, Life = { 5, 7 }, Speed = { 10, 22 }, Spread = 20, Size = { { 0, 14 }, { 1, 52 } }, Fade = { { 0, 0.7 }, { 0.4, 0.45 }, { 1, 1 } }, Colors = { rgb(120, 60, 50), rgb(40, 32, 40) }, Glow = 0 })
	local bombs = {}
	for index = 1, 34 do
		local size = rnd:NextNumber(1.2, 3.6)
		bombs[index] = {
			Rock = k:Ball(vec(size, size, size), cf(0, -300, 0), rgb(60, 28, 26), { Mat = Enum.Material.CrackedLava }), Fire = k:Ball(vec(size, size, size) * 1.25, cf(0, -300, 0), LAVA, { Neon = true, Fade = 0.35 }),
			Way = turn(0, index * 2.4, 0) * vec(0, 0, -rnd:NextNumber(12, 52)), Up = rnd:NextNumber(48, 82), Late = rnd:NextNumber(0, 1.7),
		}
	end
	local function throw(time: number)
		for _, bomb in bombs do
			local own = (time + bomb.Late) % 3.2
			local at = cf(vec(0, RIM, 0) + bomb.Way * own + vec(0, bomb.Up * own - 27 * own * own, 0)) * turn(own * 4, own * 3, 0)
			k:Put(bomb.Rock, at)
			k:Put(bomb.Fire, at)
		end
	end

	-- Schlussbild: das Pet steht auf einer Felsscholle auf der Lavasäule
	local stand = vec(0, RIM + 22, 0)
	local raft = k:Model(function()
		k:Sheet(3, 12, function(i, j)
			local a = j % 12 / 12 * 2 * PI
			local r = ({ 0, 4.6, 6.4, 2.6 })[i + 1] + (if i > 0 then Kit.Noise(i * 4, j % 12 * 3) * 1.2 else 0)
			return vec(math.cos(a) * r, ({ -0.15, -0.15, -1.6, -6.5 })[i + 1], math.sin(a) * r)
		end, function(i, j)
			return rgb(74, 58, 66):Lerp(rgb(40, 30, 38), Kit.Noise(i * 3, j * 2))
		end, { Mat = Enum.Material.Basalt })
		for index = 0, 9 do
			local a = index * PI / 5
			k:Ball(vec(0.6, 0.35, 2.6), turn(0, a, 0) * cf(0, -0.1, -4.6), LAVA, { Neon = true })
		end
	end)
	k:Put(raft, cf(0, -300, 0))
	local column = k:Rod(7, 1, cf(0, -300, 0), LAVA, { Neon = true, Fade = 0.1 })
	local core = k:Rod(4.4, 1, cf(0, -300, 0), HOT, { Neon = true })

	local function seethe(level: number, t: number)
		k:Put(lake, cf(0, level, 0) * turn(0, 0, PI / 2))
		for index, streak in foam do
			k:Put(streak.Part, cf(streak.X, level + 1.45, streak.Z) * turn(0, index * 1.7 + t * 0.25, 0))
		end
		for index, slab in crust do
			k:Put(slab.Part, cf(slab.X, level + 1.6 + math.sin(t * 3 + index) * 0.3, slab.Z) * turn(math.sin(t * 2 + index) * 0.12, index + t * 0.1, 0))
		end
		k:Put(lampDeep.Parent, cf(0, level + 12, 0))
		k:Put(embers.Parent, cf(0, level + 3, 0) * turn(PI / 2, 0, 0))
	end
	seethe(FLOOR, 0)
	local approach = { vec(-150, 46, -190), vec(-86, 74, -112), vec(-34, 96, -48), vec(-7, 98, -13), vec(0, 78, -1) }

	return {
		Glow = LAVA, Say = "DIE ERDE BEBT ...", Stand = cf(stand),
		Shots = {
			{ Weight = 2, Step = function(p, t) -- Anflug über den Hang, dem Ei hinterher
				local s = Smooth(p) * 0.9
				local at = Curve(approach, s + 0.1)
				k:Egg(cf(at) * turn(t * 5, t * 3, 0))
				seethe(FLOOR, t)
				k.Shake = 0.05 + p * 0.08
				k:Cam(Curve(approach, s) + vec(0, 2.5, 0), at:Lerp(vec(0, RIM, 0), 0.4 * (1 - p)), 72 - p * 6, math.sin(p * 4) * 0.28)
			end },
			{ Weight = 1.7, Step = function(p, t) -- Sturz durch den Schlund
				local y = Mix(RIM + 16, FLOOR + 26, p ^ 1.5)
				local a = p * 2.4
				k:Egg(cf(math.sin(a) * 1.5, y - 11, math.cos(a) * 1.5) * turn(t * 6, t * 2, 0))
				seethe(FLOOR, t)
				k.Shake = 0.1
				k:Cam(vec(math.sin(a + 2) * 2, y, math.cos(a + 2) * 2), vec(0, y - 24, 0), 84, p * 2.2)
			end },
			{ Weight = 1.9, Guess = true, Start = function()
				k:Bang(1, LAVA, vec(0, FLOOR + 3, 0))
			end, Step = function(p, t) -- in der Kammer tauchen Schatten aus der Lava auf
				for index = 0, 2 do
					local own = math.sin(math.clamp(p * 2.1 - index * 0.52, 0, 1) * PI)
					if own > 0.02 then
						local a = -0.7 + index * 0.7
						k:Ghost(if index == 2 then 0 else index + 1, cf(math.sin(a) * 15, FLOOR - 16 + own * 18, math.cos(a) * 15 + 2) * turn(0, 0, math.sin(t * 5) * 0.08), 3)
					end
				end
				seethe(FLOOR, t)
				k:Cam(vec(-6 + p * 12, FLOOR + 7, -20), vec(p * 4 - 2, FLOOR + 8, 8), 66, 0.05)
			end },
			{ Weight = 1.9, From = 4, Say = true, Start = function()
				k:Bang(0.8, HOT, vec(0, FLOOR + 6, 0))
				embers.Rate = 160
			end, Step = function(p, t) -- Flucht: die Lava jagt die Kamera den Schlund hinauf
				local level = Mix(FLOOR, RIM - 10, p ^ 1.35)
				seethe(level, t * 2)
				lake.Size = vec(3, Mix(70, 25, Part01(p, 0.05, 0.42)), Mix(70, 25, Part01(p, 0.05, 0.42)))
				k:Ghost(0, cf(math.sin(t * 9) * 0.4, level - 3 + math.sin(t * 5), 0) * turn(-1.2, t * 0.6, 0), 2)
				k.Shake = 0.2 + p * 0.35
				local eye = level + Mix(26, 15, p)
				k:Cam(vec(math.sin(t * 2) * 2.4, eye, math.cos(t * 2) * 2.4), vec(0, level, 0), 88, t * 0.7)
			end },
			{ Weight = 1.4, Start = function() -- Ausbruch, die Kamera wird hinausgeschleudert
				k:Bang(1.8, HOT, vec(0, RIM + 6, 0), true)
				fountain.Rate, spray.Rate = 110, 110
				embers.Enabled = false
				ash.Rate = 24
				k:Sky(rgb(200, 62, 24), rgb(44, 12, 22), rgb(255, 170, 70))
			end, Step = function(p, t)
				seethe(RIM - 9, t)
				lake.Size = vec(3, 25, 25)
				throw(p * 1.6)
				local out = 1 - (1 - p) ^ 2.6
				local lift = RIM + 4 + Smooth(Part01(p, 0.1, 0.9)) * 18
				k:Pet(cf(0, lift, 0) * turn(0, (1 - out) * 7, 0))
				k:Put(raft, cf(0, lift, 0))
				k:Set(column, cf(0, (lift - 4 + RIM - 10) / 2, 0) * turn(0, 0, PI / 2), vec(lift - RIM + 6, 7, 7))
				k:Set(core, cf(0, (lift - 4 + RIM - 10) / 2, 0) * turn(0, 0, PI / 2), vec(lift - RIM + 7, 4.4, 4.4))
				k.Shake = 0.9 * (1 - p) ^ 1.5
				k:Cam(vec(-14 * out, RIM + 12 + out * 12, -12 - out * 58), vec(0, Mix(RIM + 8, lift, out), 0), 60 + 34 * (1 - p) ^ 2, 0.4 * (1 - out))
			end },
		},
		View = function(t)
			return 0.35 + math.sin(t * 0.3) * 0.3, 0.2
		end,
		Pose = function(t)
			return cf(0, math.sin(t * 2.2) * 0.35, 0) * turn(0, math.sin(t * 1.1) * 0.4, 0)
		end,
		Idle = function(t)
			throw(1.6 + t)
			seethe(RIM - 9, t)
			k:Put(raft, cf(stand) * cf(0, math.sin(t * 2.2) * 0.35, 0))
			fountain.Rate, spray.Rate = 40, 60
			k:Put(fountain.Parent, cf(0, RIM - 6, 26) * turn(PI / 2, 0, 0)) -- hinter dem Pet, nicht davor
			k:Put(spray.Parent, cf(0, RIM - 4, 26) * turn(PI / 2, 0, 0))
		end,
	}
end
