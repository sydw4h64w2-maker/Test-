--!strict
-- Schnee: das Ei wird zum Schneeball, eine Lawine jagt die Kamera, das Pet sprengt den gefrorenen See unter dem Nordlicht.
local Kit = require(script.Parent.Kit)

local Lighting = game:GetService("Lighting")
local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Mix = Kit.Smooth, Kit.Mix
local ICE = rgb(150, 226, 255)

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(190, 226, 255), rgb(60, 120, 220), rgb(255, 236, 220))
	k:Fog(rgb(206, 230, 252), 60, 420)

	-- Hang
	local function slope(x: number, z: number): number
		return -z * 0.46 + math.sin(z * 0.05) * 3 + (x / 22) ^ 2 * 2.4 + math.sin(x * 0.2 + z * 0.13) * 0.7
	end
	k:Sheet(10, 22, function(i, j)
		local x, z = (i - 5) * 16, -40 + j * 18.5
		return vec(x, slope(x, z), z)
	end, function(i, j)
		return WHITE:Lerp(rgb(170, 208, 246), Kit.Noise(i * 1.3, j) * 0.7)
	end, { Mat = Enum.Material.Snow })
	local function lane(z: number): number
		return math.sin(z * 0.045) * 9
	end
	for index = 1, 74 do -- verschneite Tannen
		local z = -30 + index * 4.5
		local side = if index % 2 == 0 then 1 else -1
		local x = lane(z) + side * (if z > 84 then rnd:NextNumber(24, 58) else rnd:NextNumber(9, 40)) -- unten freie Sicht auf die Lawine
		local size, at = rnd:NextNumber(0.8, 1.7), nil
		at = cf(x, slope(x, z) - 0.5, z)
		k:Rod(1.3 * size, 4 * size, at * cf(0, 1.6 * size, 0), rgb(96, 66, 52))
		for layer = 0, 3 do
			local wide = (8 - layer * 1.8) * size
			k:Ball(vec(wide, 2.6 * size, wide), at * cf(0, (3.6 + layer * 2.3) * size, 0), rgb(34, 104, 96):Lerp(rgb(60, 140, 120), layer / 4))
			k:Ball(vec(wide * 0.84, 1.7 * size, wide * 0.84), at * cf(0, (4.3 + layer * 2.3) * size, 0), rgb(240, 250, 255))
		end
	end
	for index = 0, 15 do -- Bergkette
		local a = index * PI / 8
		local at = vec(math.sin(a) * 260, -110, 120 + math.cos(a) * 260)
		local size = rnd:NextNumber(70, 130)
		for layer = 0, 5 do
			k:Rod(size * (1 - layer * 0.16), size * 0.16, cf(at + vec(0, layer * size * 0.15, 0)) * turn(0, layer, 0), rgb(110, 140, 190):Lerp(WHITE, math.max(0, layer - 1) / 4), { Mat = Enum.Material.Slate })
		end
	end
	local ball = k:Ball(vec(1, 1, 1), cf(0, 0, 0), WHITE, { Mat = Enum.Material.Snow })
	local lumps = {}
	for index = 1, 22 do
		lumps[index] = k:Ball(vec(1, 1, 1), cf(), rgb(214, 234, 255), { Mat = Enum.Material.Snow })
	end
	local powder = k:Emit({ Kind = "Smoke", At = cf(), Area = vec(4, 1, 2), Rate = 60, Life = { 0.5, 1.2 }, Speed = { 5, 14 }, Spread = 70, Size = { { 0, 2 }, { 1, 7 } }, Fade = { { 0, 0.4 }, { 1, 1 } }, Colors = { WHITE }, Glow = 0.4 })
	local slide = k:Emit({ Kind = "Smoke", At = cf(), Area = vec(120, 34, 8), Rate = 130, Life = { 1.2, 2.4 }, Speed = { 6, 20 }, Spread = 60, Size = { { 0, 9 }, { 1, 26 } }, Fade = { { 0, 0.25 }, { 0.6, 0.45 }, { 1, 1 } }, Colors = { WHITE, rgb(214, 234, 255) }, Glow = 0.3, On = false })
	local before: { Color3 }? = nil
	local wave = {}
	for index = 1, 96 do
		wave[index] = k:Ball(vec(1, 1, 1) * rnd:NextNumber(15, 25), cf(0, -500, 0), rgb(150, 200, 250):Lerp(WHITE, (index % 8 / 7) ^ 0.7), { Mat = Enum.Material.Snow, Shadow = false }) -- unten blau, oben weiss
	end
	local flung = {} -- Tannen, die die Lawine mitreisst
	for index = 1, 9 do
		flung[index] = k:Model(function()
			k:Rod(1.4, 5, cf(0, -4, 0), rgb(96, 66, 52))
			for layer = 0, 2 do
				k:Ball(vec(9 - layer * 2.4, 3.4, 9 - layer * 2.4), cf(0, layer * 2.8, 0), rgb(34, 104, 96))
				k:Ball(vec(7.6 - layer * 2, 2, 7.6 - layer * 2), cf(0, 0.9 + layer * 2.8, 0), rgb(240, 250, 255))
			end
		end)
		k:Put(flung[index], cf(0, -500, 0))
	end
	local function roll(z: number, size: number, spin: number): Vector3
		local x = lane(z)
		local at = vec(x, slope(x, z) + size * 0.45, z)
		k:Set(ball, cf(at) * turn(spin, 0, 0), vec(size, size, size))
		for index, lump in lumps do
			local bump = size * 0.34
			k:Set(lump, cf(at) * turn(spin, 0, 0) * turn(0, index * 2.4, 0) * turn(math.asin(index / 11.5 - 1), 0, 0) * cf(0, 0, -size * 0.4), vec(bump, bump, bump))
		end
		k:Put(powder.Parent, cf(at - vec(0, size * 0.4, 0)))
		return at
	end

	-- Eishöhle: Umrisse in Eisblöcken
	local cave = vec(500, 0, 0)
	k:Box(vec(120, 1, 60), cf(cave + vec(0, -0.5, 10)), rgb(120, 180, 235), { Mat = Enum.Material.Ice, Shine = 0.25 })
	k:Box(vec(120, 40, 1), cf(cave + vec(0, 16, 30)), rgb(80, 190, 255), { Neon = true })
	for index = 1, 90 do -- Zapfen
		local up = index % 2 == 0
		local x, z, long = rnd:NextNumber(-46, 46), rnd:NextNumber(4, 28), rnd:NextNumber(4, 13)
		if not up and z < 16 then
			z += 12
		end
		for part = 0, 2 do
			k:Rod((2.6 - part * 0.8) * (if up then 1 else 0.8), long * 0.36, cf(cave + vec(x, if up then 26 - long * (0.17 + part * 0.33) else long * (0.17 + part * 0.33) * 0.6, z)), ICE:Lerp(WHITE, part * 0.3), { Fade = 0.15, Shine = 0.1 })
		end
	end
	local blocks = {}
	for index = 0, 5 do
		local at = cf(cave + vec(-37.5 + index * 15, 5.5, 14)) * turn(0, math.sin(index * 4) * 0.12, math.sin(index * 7) * 0.06)
		blocks[index] = at
		k:Box(vec(11, 13, 7), at, rgb(150, 226, 255), { Fade = 0.62, Shine = 0.12, Shadow = false })
		for edge = -1, 1, 2 do
			k:Box(vec(0.4, 13, 0.4), at * cf(edge * 5.5, 0, -3.5), WHITE, { Neon = true })
			k:Box(vec(11, 0.4, 0.4), at * cf(0, edge * 6.5, -3.5), WHITE, { Neon = true })
		end
	end

	-- gefrorener See bei Nacht
	local lake = vec(0, 0, 1000)
	k:Rod(230, 1, cf(lake + vec(0, -0.6, 0)), rgb(70, 130, 200), { Mat = Enum.Material.Ice, Shine = 0.22, Shadow = false })
	for index = 0, 31 do
		local a = index * PI / 16
		local size = rnd:NextNumber(34, 60)
		k:Ball(vec(size, size * (0.5 + index % 3 * 0.2), size), cf(lake + vec(math.sin(a) * 118, -4, math.cos(a) * 118)), rgb(176, 206, 246), { Mat = Enum.Material.Snow })
		k:Prop("Snow", if index % 4 == 0 then "B" else "A", rnd:NextNumber(1.6, 2.8), cf(lake + vec(math.sin(a) * 92, -0.5, math.cos(a) * 92)) * turn(0, a, 0))
	end
	local cracks = {}
	for arm = 0, 10 do
		local a, spot = arm * 2 * PI / 11, lake + vec(0, 0.02, 0)
		for piece = 1, 7 do
			local nextA = a + rnd:NextNumber(-0.5, 0.5)
			local to = spot + vec(math.sin(nextA), 0, math.cos(nextA)) * rnd:NextNumber(3, 6)
			table.insert(cracks, { At = piece / 7, Part = k:Bar(spot, to, 0.55 - piece * 0.05, rgb(190, 246, 255), { Neon = true, Fade = 1 }) })
			spot = to
		end
	end
	local aurora = {}
	for band = 0, 2 do
		for index = 0, 39 do
			local tone = rgb(80, 255, 180):Lerp(rgb(170, 90, 255), (math.sin(index * 0.25 + band * 2) + 1) / 2)
			local lights = {}
			for layer = 0, 2 do
				lights[layer] = k:Box(vec(6, 15, 0.4), cf(), tone, { Neon = true, Fade = 0.45 + layer * 0.2, Shadow = false })
			end
			table.insert(aurora, { Band = band, Index = index, Lights = lights })
		end
	end
	local function sway(t: number)
		for _, bit in aurora do
			local x = (bit.Index - 19.5) * 5.6
			local wavy = math.sin(bit.Index * 0.28 + t * 0.7 + bit.Band * 2)
			for layer, light in bit.Lights do
				k:Set(light, cf(lake + vec(x, 52 + bit.Band * 13 + wavy * 6 + layer * 15, 135 + bit.Band * 16 + math.sin(bit.Index * 0.4 + t * 0.5) * 14)) * turn(0, math.cos(bit.Index * 0.4 + t * 0.5) * 0.5, 0), vec(6.6, 15.2, 0.4))
			end
		end
	end
	sway(0)
	local spikes = {}
	for index = 0, 29 do
		local a = index * 2 * PI / 30
		local ring = index % 2
		local front = math.max(0, -math.cos(a))
		spikes[index] = { A = a, R = 15 + ring * 6 + front * 9, Part = k:Model(function()
			local size = (11 + ring * 6 + index % 4 * 1.4) * (1 - front * 0.72) * (1 - math.max(0, math.cos(a)) * 0.62) / 4
			for part = 0, 3 do
				k:Box(vec(3 - part * 0.75, 1.05, 3 - part * 0.75) * size, cf(0, (part + 0.5) * size, 0) * turn(0, PI / 4 + part * 0.2, 0), ICE:Lerp(WHITE, part * 0.28), { Fade = 0.12, Shine = 0.2 })
			end
		end) }
	end
	local function burst(share: number)
		for _, spike in spikes do
			k:Put(spike.Part, cf(lake) * turn(0, spike.A, 0) * cf(0, -0.8 - (1 - share) * 30, spike.R) * turn(0.55, 0, 0)) -- wächst aus dem Eis
		end
	end
	burst(0)
	local floes = {}
	for index = 1, 44 do
		floes[index] = k:Box(vec(rnd:NextNumber(1, 4), 0.7, rnd:NextNumber(1, 4)), cf(0, -500, 0), ICE, { Mat = Enum.Material.Ice, Shine = 0.2, Fade = 0.1 })
	end
	local flakes = {}
	for index = 1, 70 do
		flakes[index] = k:Ball(vec(0.28, 0.28, 0.28), cf(0, -500, 0), WHITE, { Neon = true, Shadow = false })
	end
	local function night()
		k:Sky(rgb(30, 70, 130), rgb(8, 12, 44), rgb(70, 190, 190))
		k:Fog(rgb(30, 70, 130), 160, 900)
	end

	return {
		Glow = ICE, Light = 0.2, Say = "DAS EIS KNACKT ...", Stand = cf(lake),
		Shots = {
			{ Weight = 1.8, Step = function(p, t) -- aus dem Ei wird ein Schneeball
				local z = Mix(-22, 90, p ^ 1.3)
				local size = 1 + p ^ 1.6 * 13
				local at = roll(z, size, z / 2.5)
				if p < 0.72 then
					k:Egg(cf(at) * turn(z / 2.5, 0, 0) * cf(0, -2.2, 0))
				end
				k.Shake = 0.04 + p * 0.06
				k:Cam(at + vec(19 - p * 5, 9 + p * 5, -9 - p * 13), at + vec(0, 0, 5), 62, -0.1)
			end },
			{ Weight = 2.5, Start = function()
				slide.Enabled = true
				before = { Lighting.Ambient, Lighting.OutdoorAmbient }
				Lighting.Ambient, Lighting.OutdoorAmbient = rgb(205, 214, 232), rgb(205, 214, 232) -- die Schneewand steht im Schatten
			end, Step = function(p, t) -- die Lawine jagt die Kamera
				local z = Mix(104, 322, p)
				local near = Mix(88, 4, p ^ 1.25) -- so weit ist die Wand noch weg
				local wall = z - near
				local at = roll(z - Mix(26, 15, p), 14, z / 6)
				local ground = slope(0, wall)
				for index, chunk in wave do
					local row, column = index % 8 / 7, (index - 1) // 8
					local boil = math.sin(t * 6 + index * 2.1)
					local spot = vec(
						(column - 5.5) * 12 + math.sin(index * 5) * 4,
						ground + 2 + row * (44 + p * 16) + boil * 2.4,
						wall - 16 * math.sin(row * PI) + 26 * row ^ 3 -- oben kippt sie nach vorn über
					)
					k:Put(chunk, cf(spot) * turn(t * 5 + index, index, 0))
				end
				for index, tree in flung do
					local own = (t * 0.55 + index * 0.37) % 1
					k:Put(tree, cf((index - 5) * 11, ground + 6 + math.sin(own * PI) * (34 + p * 14), wall + 8 + own * 12) * turn(t * 5 + index, index, t * 4))
				end
				k:Put(slide.Parent, cf(0, ground + 20, wall + 6))
				local white = Kit.Part01(p, 0.86, 1) -- zuletzt verschluckt sie das Bild
				k:Fog(rgb(206, 230, 252):Lerp(WHITE, white), Mix(60, 0, white), Mix(420, 10, white))
				k.Shake = 0.12 + p * p * 0.75
				local x = lane(z)
				k:Cam(vec(x, slope(x, z) + 5, z), at + vec(0, 6 + p * 15, 0), 74 + p * 18, math.sin(t * 2) * 0.14)
			end },
			{ Weight = 1.8, Guess = true, Start = function()
				slide.Enabled = false
				if before then
					Lighting.Ambient, Lighting.OutdoorAmbient = before[1], before[2]
				end
				k:Fog(rgb(60, 140, 220), 30, 160)
			end, Step = function(p, t) -- Fahrt an Eisblöcken vorbei
				local x = Mix(-22, 22, Smooth(p))
				for index = 0, 5 do
					if math.abs(blocks[index].X - cave.X - x) < 22 then
						k:Ghost(if index == 4 then 0 else index + 1, blocks[index] * cf(0, -5.4, 0), 1.6)
					end
				end
				k:Cam(cave + vec(x, 6.4, -9), cave + vec(x + 5, 7, 14), 62)
			end },
			{ Weight = 1.8, From = 4, Say = true, Start = night, Step = function(p, t) -- Risse im See, der Blick kippt hoch zum Nordlicht
				sway(t)
				for _, crack in cracks do
					crack.Part.Transparency = if p * 1.2 > crack.At then 0.05 + math.abs(math.sin(t * 9 + crack.At * 6)) * 0.25 else 1
				end
				k.Shake = p * p * 0.35
				k:Cam(lake + vec(math.sin(p * 1.6) * 10, 46 - p * 36, -14 - p * 24), lake + vec(0, p * p * 16, p * 12), 62)
			end },
			{ Weight = 1.4, Start = function()
				night()
				for _, crack in cracks do
					crack.Part.Transparency = 1
				end
				k:Bang(1.2, ICE, lake + vec(0, 2, 0), true)
			end, Step = function(p, t) -- Eis bricht auf
				sway(t)
				burst(Kit.Back(math.min(1, p * 2.2)))
				for index, floe in floes do
					local a = index * 2.4
					local r = 3 + p * (22 + index % 7 * 4)
					k:Put(floe, cf(lake + vec(math.sin(a) * r, math.sin(p * PI) * (10 + index % 5 * 5) - p * 4, math.cos(a) * r)) * turn(p * 9 + index, index, p * 6))
				end
				k:Pet(cf(lake) * cf(0, -9 * (1 - Kit.Back(math.min(1, p * 1.7))), 0) * turn(0, (1 - Smooth(p)) * 7, 0))
				k.Shake = 0.5 * (1 - p) ^ 2
				k:Cam(lake + vec(-13 * (1 - p), 1.4 + p * 3, -13 - p * 3), lake + vec(0, 7 - p * 4, 0), 64 + 20 * (1 - p) ^ 2)
			end },
		},
		View = function(t)
			return 0.2 + math.sin(t * 0.35) * 0.25, -0.02
		end,
		Idle = function(t)
			burst(1)
			sway(t)
			for index, flake in flakes do
				local own = (t * 0.1 + index * 0.618) % 1
				k:Put(flake, cf(lake + vec(math.sin(index * 7 + t * 0.3) * 24, 22 - own * 23, -6 + index % 14 * 2.6)))
			end
		end,
	}
end
