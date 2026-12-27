--!strict
-- Wiese: klein wie ein Käfer durchs hohe Gras, dann trägt eine Riesenranke das Ei durch die Wolken in den Sonnenaufgang.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local TOP = 170 -- Höhe der Blüte über den Wolken

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(150, 214, 250), rgb(40, 110, 220), rgb(220, 244, 255))
	k:Fog(rgb(150, 210, 190), 40, 260)

	-- Boden und riesige Halme; in der Mitte bleibt ein Pfad frei
	k:Sheet(12, 12, function(i, j)
		return vec((i - 6) * 14, Kit.Noise(i * 1.7, j * 2.1) * 2.4 - 2.2, (j - 9) * 14)
	end, function(i, j)
		return rgb(70, 140, 50):Lerp(rgb(110, 176, 62), Kit.Noise(i * 3, j * 2))
	end, { Mat = Enum.Material.Grass })
	local function trail(z: number): number
		return math.sin(z * 0.07) * 5
	end
	for index = 1, 150 do
		local z = -116 + index * 0.95
		local side = if index % 2 == 0 then 1 else -1
		local x = trail(z) + side * (2.6 + (index * 0.618 % 1) ^ 1.6 * 17)
		if math.abs(x) + math.abs(z) > 7 then
			local height, lean = rnd:NextNumber(8, 19), rnd:NextNumber(0.05, 0.16) * side
			local at = cf(x, -1.6, z) * turn(0, rnd:NextNumber(-0.8, 0.8), 0)
			local tone = rgb(60, 150, 40):Lerp(rgb(170, 220, 70), rnd:NextNumber(0, 1))
			for part = 0, 3 do
				local long = height / 4
				at *= turn(rnd:NextNumber(-0.06, 0.1), 0, -lean * (0.4 + part * 0.6))
				k:Ball(vec(1.15 - part * 0.24, long * 1.35, 0.26), at * cf(0, long / 2, 0), tone:Lerp(rgb(214, 246, 110), part * 0.14))
				at *= cf(0, long * 0.94, 0)
			end
		end
	end
	for index = 1, 15 do -- Riesenblumen
		local z = -108 + index * 7.4
		local side = if index % 2 == 0 then 1 else -1
		local x, height = trail(z) + side * rnd:NextNumber(6, 13), rnd:NextNumber(10, 17)
		k:Bar(vec(x, -2, z), vec(x - side * 1.5, height, z), 0.5, rgb(70, 150, 50))
		local head = cf(x - side * 1.5, height, z) * turn(-0.7, side * 0.5, 0)
		local tone = ({ rgb(255, 120, 170), rgb(255, 214, 70), rgb(160, 130, 255), rgb(255, 255, 255) })[index % 4 + 1]
		for petal = 0, 8 do
			k:Ball(vec(1.7, 4, 0.4), head * turn(0, 0, petal * PI / 4.5) * cf(0, 2.4, 0) * turn(-0.2, 0, 0), tone:Lerp(WHITE, petal % 2 * 0.2))
		end
		k:Ball(vec(2.2, 2.2, 1.2), head, rgb(255, 196, 40))
	end
	for index = 1, 26 do -- Tautropfen
		local z = -112 + index * 4.4
		k:Ball(vec(0.8, 0.9, 0.8), cf(trail(z) + (if index % 2 == 0 then 2.4 else -2.4), rnd:NextNumber(0.4, 5), z), rgb(214, 246, 255), { Fade = 0.35, Shine = 0.4 })
	end
	local bug = k:Model(function() -- Marienkäfer fliegt voraus
		k:Ball(vec(1.7, 1.3, 2), cf(), rgb(230, 40, 40), { Shine = 0.1 })
		k:Ball(vec(1.1, 0.9, 0.9), cf(0, 0, 1), rgb(24, 22, 30))
		for index = 0, 5 do
			k:Ball(vec(0.4, 0.4, 0.4), turn(0, index * PI / 3 + 0.4, 0) * turn(-0.7, 0, 0) * cf(0, 0, -0.78), rgb(24, 22, 30))
		end
	end)
	local wings = {}
	for side = 0, 1 do
		wings[side] = k:Ball(vec(2, 0.08, 1), cf(), rgb(235, 250, 255), { Fade = 0.45 })
	end
	k:Emit({ Kind = "Spark", At = cf(0, 6, -56), Area = vec(24, 12, 110), Rate = 34, Life = { 2, 4 }, Speed = { 0.2, 1 }, Spread = 180, Size = { { 0, 0 }, { 0.5, 0.35 }, { 1, 0 } }, Colors = { rgb(255, 250, 190) } })

	-- Ranke: windet sich nach oben, wird erst sichtbar, wenn das Ei vorbei ist
	local STEPS = 74
	local vine: { { Part: any, At: number } } = {}
	local function stalk(share: number, strand: number): Vector3
		local a = share * 15 + strand * 2 * PI / 3
		local r = 1.25 * (1 - math.max(0, share - 0.94) * 12)
		return vec(math.cos(a) * r + math.sin(share * 7) * 3 * math.sin(share * PI), share * (TOP - 1) - 2, math.sin(a) * r)
	end
	for strand = 0, 2 do
		for index = 0, STEPS - 1 do
			local a, b = stalk(index / STEPS, strand), stalk((index + 1) / STEPS, strand)
			table.insert(vine, { At = index / STEPS, Part = k:Bar(a, b + (b - a) * 0.15, 1.5, rgb(70, 160, 50):Lerp(rgb(130, 210, 70), strand * 0.4), { Fade = 1 }) })
		end
	end
	for index = 1, 34 do
		local share = index / 35
		local at = cf(stalk(share, index % 3)) * turn(0, index * 2.4, 0) * turn(0.35, 0, 0)
		table.insert(vine, { At = share, Part = k:Ball(vec(3.4, 0.35, 7), at * cf(0, 0, -4.4), rgb(80, 180, 60):Lerp(rgb(170, 230, 90), index % 3 / 3), { Fade = 1 }) })
	end
	local function grow(share: number)
		for _, bit in vine do
			bit.Part.Transparency = if bit.At <= share then 0 else 1
		end
	end

	-- Wolkenmeer, schwebende Inseln, Sonne
	for index = 1, 74 do
		local a, r = index * 2.4, 16 + index * 2.5
		local size = rnd:NextNumber(20, 34) + index * 0.12
		k:Cloud(vec(math.cos(a) * r, TOP - 25 + rnd:NextNumber(-3, 3), math.sin(a) * r), size, rgb(255, 238, 222), rgb(236, 158, 150))
	end
	local isles = {}
	for index, spot in { vec(-24, 6, 44), vec(1, 12, 58), vec(26, 5, 46), vec(-58, 26, 110), vec(64, 30, 120) } do
		local size = if index > 3 then 1.7 else 1
		isles[index] = vec(0, TOP - 8, 0) + spot
		k:Rod(15 * size, 2, cf(isles[index]) * cf(0, -1, 0), rgb(110, 190, 70), { Mat = Enum.Material.Grass })
		for layer = 0, 4 do
			k:Rod((13.5 - layer * 2.7) * size, 2.4 * size, cf(isles[index]) * cf(0, -2.8 - layer * 2.2 * size, 0) * turn(0.05 * layer, 0, 0.04), rgb(150, 110, 80):Lerp(rgb(96, 70, 66), layer / 4), { Mat = Enum.Material.Slate })
		end
		k:Prop("Meadow", if index % 2 == 0 then "A" else "B", 0.5 * size, cf(isles[index]) * cf(-5 * size, 0, 3 * size))
	end
	local sunAt = vec(0, TOP + 26, 250)
	k:Ball(vec(58, 58, 6), cf(sunAt), rgb(255, 236, 170), { Neon = true })
	for index = 1, 3 do
		k:Ball(vec(58 + index * 16, 58 + index * 16, 5), cf(sunAt + vec(0, 0, 4 * index)), rgb(255, 200, 120), { Neon = true, Fade = 0.6 + index * 0.1 })
	end
	local shafts = {}
	for index = 1, 9 do
		local a = index * 0.7 - 3.4
		shafts[index] = k:Ray(sunAt, sunAt + vec(math.sin(a) * 120, math.cos(a) * 70, -170), 8, 34, rgb(255, 226, 160), 0.16)
	end

	-- Riesenblüte
	local stand = vec(0, TOP + 1.4, 0)
	local petals = {}
	for index = 0, 15 do
		local inner = index % 2 == 1
		petals[index] = { Angle = index * PI / 8, Inner = inner, Part = k:Model(function()
			local tone = if inner then rgb(255, 150, 196) else rgb(255, 96, 160)
			k:Ball(vec(6, 13, 0.9), cf(0, 6.4, 0), tone)
			k:Ball(vec(3.6, 10, 0.9), cf(0, 6, 0.16), tone:Lerp(WHITE, 0.45))
			k:Ball(vec(0.3, 11, 0.9), cf(0, 6, 0.24), rgb(255, 230, 150), { Neon = true })
		end) }
	end
	local function bloom(open: number, t: number)
		for _, petal in petals do
			local front = math.max(0, math.cos(petal.Angle)) -- vorn hängen sie tiefer, damit nichts vor der Kamera steht
			local lean = open * ((if petal.Inner then 1.12 else 1.42) + front * (if petal.Inner then 0.85 else 0.55)) - (1 - open) * 0.24 + math.sin(t * 2 + petal.Angle * 3) * 0.02
			k:Put(petal.Part, cf(stand + vec(0, -1.6, 0)) * turn(0, petal.Angle, 0) * cf(0, 0, -2.6) * turn(-lean, 0, 0))
		end
	end
	k:Rod(9.4, 1.2, cf(stand + vec(0, -0.6, 0)), rgb(255, 200, 60))
	for index = 1, 60 do
		local a, r = index * 2.4, math.sqrt(index / 60) * 4.4
		k:Ball(vec(0.5, 0.8, 0.5), cf(stand + vec(math.cos(a) * r, 0.05, math.sin(a) * r)), if index % 3 == 0 then rgb(255, 240, 150) else rgb(240, 160, 40), { Neon = index % 3 == 0 })
	end
	for index = 0, 6 do
		k:Ball(vec(3.4, 0.4, 9), cf(stand + vec(0, -2.4, 0)) * turn(0, index * PI / 3.5 + 0.2, 0) * turn(-0.25, 0, 0) * cf(0, 0, -8), rgb(90, 190, 70))
	end
	bloom(0, 0)
	k:Emit({ Kind = "Spark", At = cf(stand + vec(0, 4, 0)), Area = vec(40, 14, 40), Rate = 30, Life = { 2, 4 }, Speed = { 0.5, 2 }, Spread = 180, Size = { { 0, 0 }, { 0.5, 0.6 }, { 1, 0 } }, Colors = { rgb(255, 240, 160), rgb(255, 160, 200) } })
	local seeds = {}
	for index = 1, 40 do
		seeds[index] = k:Ball(vec(0.5, 0.12, 0.8), cf(0, -90, 0), if index % 2 == 0 then rgb(255, 170, 205) else WHITE)
	end

	return {
		Glow = rgb(190, 255, 110), Light = 0.2, Say = "ETWAS BLÜHT AUF ...", Stand = cf(stand),
		Shots = {
			{ Weight = 1.9, Step = function(p, t) -- Käferflug durch das Gras
				local z = Mix(-106, -13, p ^ 1.25)
				local lead = z + 9
				local fly = vec(trail(lead) + math.sin(t * 5) * 0.6, 3.4 + math.sin(t * 7) * 0.5, lead)
				k:Put(bug, cf(fly) * turn(0, 0, math.sin(t * 5) * 0.4))
				for side = 0, 1 do
					local way = side * 2 - 1
					k:Put(wings[side], cf(fly + vec(0, 0.7, 0)) * turn(0, 0, way * (0.4 + math.sin(t * 70) * 0.5)) * cf(way * 1.2, 0, 0))
				end
				k:Egg(cf(0, 0, 0) * turn(0, 0, math.sin(t * 9) * 0.05))
				k.Shake = 0.03
				k:Cam(vec(trail(z), 2.6 + math.sin(p * 9) * 1, z), vec(trail(z + 14) * (1 - p), 3, math.min(z + 14, 0)), 74, math.cos(z * 0.07) * -0.22)
			end },
			{ Weight = 2.2, Start = function()
				k:Bang(0.9, rgb(170, 255, 90), vec(0, 1, 0))
				k:Put(bug, cf(0, -90, 0))
				wings[0].Transparency, wings[1].Transparency = 1, 1
			end, Step = function(p, t) -- die Ranke schiesst in den Himmel
				local share = 0.02 + p ^ 1.5 * 0.86
				grow(share)
				local at = (stalk(share, 0) + stalk(share, 1) + stalk(share, 2)) / 3
				k:Egg(cf(at) * turn(0, t * 4, math.sin(t * 11) * 0.12))
				local a = -0.4 + p * 5.2
				k:Fog(rgb(150, 210, 190):Lerp(rgb(255, 224, 200), p), Mix(40, 160, p), Mix(260, 900, p))
				k:Sky(rgb(150, 214, 250):Lerp(rgb(255, 176, 170), p), rgb(40, 110, 220):Lerp(rgb(120, 110, 235), p), rgb(220, 244, 255):Lerp(rgb(255, 226, 170), p))
				k.Shake = 0.1 * (1 - p)
				k:Cam(at + vec(math.sin(a) * 13, -6 + p * 9, -math.cos(a) * 13), at + vec(0, 3 - p * 2, 0), 70, math.sin(p * PI) * 0.35)
			end },
			{ Weight = 1.7, Guess = true, Start = function()
				grow(1)
			end, Step = function(p, t) -- Umrisse springen im Gegenlicht von Insel zu Insel
				for index = 0, 2 do
					local hop = (p * 2.4 + index) % 3
					local from, to = math.floor(hop) + 1, (math.floor(hop) + 1) % 3 + 1
					local x = Part01(hop % 1, 0.35, 1)
					k:Ghost(if index == 1 and p > 0.35 then 0 else index + 1, cf(isles[from]:Lerp(isles[to], Smooth(x)) + vec(0, math.sin(x * PI) * 9, 0)) * turn(0, 0, math.sin(x * PI) * 0.4), 1.7)
				end
				k:Cam(vec(-9 + p * 18, TOP + 1 + p * 2, 6), vec(0, TOP + 5, 58), 60)
			end },
			{ Weight = 1.9, From = 4, Say = true, Step = function(p, t) -- die Knospe pocht
				local pulse = math.max(0, math.sin(p * p * 26)) * p
				bloom(pulse * 0.16, t)
				local a = -1.4 + p * 1.5
				k.Shake = p * p * 0.2
				k:Cam(stand + vec(math.sin(a) * (27 - p * 9), 14 - p * 9, -math.cos(a) * (27 - p * 9)), stand + vec(0, 5, 0), 60 - p * 8)
			end },
			{ Weight = 1.4, Start = function()
				grow(1)
				k:Bang(1.1, rgb(255, 210, 120), stand + vec(0, 5, 0), true)
			end, Step = function(p, t) -- sie geht auf
				bloom(Kit.Back(Part01(p, 0, 0.75)), t)
				k:Pet(cf(stand) * cf(0, -2.5 * (1 - Smooth(p * 1.6)), 0) * turn(0, (1 - Smooth(p)) * -5, 0))
				k.Shake = 0.4 * (1 - p) ^ 2
				k:Cam(stand + vec(0, 22 - p * 17, -19 + p * 5), stand + vec(0, 2.5, 0), 60 + 24 * (1 - p) ^ 2)
			end },
		},
		View = function(t)
			return math.sin(t * 0.4) * 0.35, 0.1
		end,
		Idle = function(t)
			bloom(1, t)
			for index, seed in seeds do
				local own = (t * 0.22 + index * 0.137) % 1
				k:Put(seed, cf(stand + vec(-26 + own * 52, 2 + index % 9 * 1.3 + math.sin(t * 2 + index) * 1.2, 6 + 4 + index % 11 * 2)) * turn(t * 2 + index, index, t))
			end
		end,
	}
end
