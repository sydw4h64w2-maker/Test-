--!strict
-- Kristall: eine Druse bricht auf, Flug durch ein Kaleidoskop, Spiegelsaal, Laser sprengen den Kern und die Zeit bleibt stehen.
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local VIOLET, PINK, CYAN = rgb(170, 90, 255), rgb(255, 110, 220), rgb(90, 230, 255)
local GEMS = { VIOLET, PINK, CYAN, rgb(120, 120, 255), rgb(210, 150, 255) }

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	k:Sky(rgb(34, 16, 70), rgb(8, 6, 28), rgb(90, 40, 130))
	k:StarField(60, rgb(220, 190, 255))
	k:Fog(rgb(24, 12, 54), 60, 330)

	-- sechseckiger Kristall mit Spitze, wächst entlang Y
	local function crystal(at: CFrame, wide: number, long: number, tone: Color3, look: Kit.Look?)
		local roof = wide * 0.7
		for side = 0, 2 do
			local face = at * turn(0, side * PI / 3, 0)
			local shade = if side == 2 then tone:Lerp(WHITE, 0.22) else tone
			k:Box(vec(wide, long, wide * 0.58), face * cf(0, long / 2, 0), shade, look)
			k:Box(vec(roof, roof, wide * 0.52), face * cf(0, long, 0) * turn(0, 0, PI / 4), shade:Lerp(WHITE, 0.2 + side * 0.12), look) -- geschliffene Spitze
		end
	end

	-- Druse: zwei Halbschalen aus Stein, innen voller Kristalle
	local geode = vec(0, 0, 0)
	local halves = {}
	for half = -1, 1, 2 do
		halves[half] = k:Model(function()
			for index = 1, 96 do
				local lift = math.asin(index / 48.5 - 1)
				local a = index * 2.4
				local out = vec(math.cos(a) * math.cos(lift), math.sin(lift), math.sin(a) * math.cos(lift))
				if out.X * half > -0.06 then
					local at = CFrame.lookAt(out * 24, vec(0, 0, 0))
					k:Ball(vec(12, 12, 7), at, rgb(74, 66, 92):Lerp(rgb(112, 100, 128), index % 5 / 5), { Mat = Enum.Material.Slate })
					k:Ball(vec(11, 11, 4), at * cf(0, 0, -3.4), rgb(230, 190, 255):Lerp(VIOLET, index % 3 * 0.3))
					if out.X * half > 0.1 and math.abs(out.Z) < 0.86 then
						crystal(at * cf(0, 0, -3) * turn(-PI / 2 + math.sin(index) * 0.3, 0, math.cos(index * 3) * 0.3), 2.2 + index % 3 * 0.8, 3.4 + index % 4 * 1.5, GEMS[index % 5 + 1], { Neon = index % 3 == 0, Shine = 0.2 })
					end
				end
			end
		end)
	end
	local seam = k:Ray(vec(0, -26, -25), vec(0, 26, -25), 1, 1, PINK, 0.9)
	k:Lamp(vec(0, 0, 0), PINK, 4, 60)

	-- Kaleidoskop: zwölffach gespiegelte Kristallringe
	local tunnel = vec(0, 0, 400)
	local hoops = {}
	for ring = 0, 21 do
		hoops[ring] = k:Model(function()
			local tone = GEMS[ring % 5 + 1]
			for arm = 0, 11 do
				local spoke = turn(0, 0, arm * PI / 6)
				crystal(spoke * cf(0, 17, 0) * turn(PI + (if ring % 2 == 0 then 0.35 else -0.2), 0, 0), 2.6, 6 + ring % 3 * 2.6, tone, { Neon = (arm + ring) % 3 == 0, Shine = 0.25, Fade = 0.05 })
				k:Box(vec(9.6, 1, 9.6), spoke * cf(0, 17.6, 0) * turn(0, PI / 4, 0), tone:Lerp(rgb(20, 10, 50), 0.55), { Shine = 0.35 })
			end
		end)
	end
	local function spin(t: number, power: number)
		for ring, hoop in hoops do
			local way = if ring % 2 == 0 then 1 else -1
			k:Put(hoop, cf(tunnel + vec(0, 0, ring * 9)) * turn(0, 0, t * way * 0.5 * power + ring * 0.13))
		end
	end
	spin(0, 1)

	-- Spiegelsaal
	local mirror = vec(600, 0, 0)
	k:Box(vec(200, 1, 90), cf(mirror + vec(0, -0.5, 20)), rgb(40, 20, 84), { Shine = 0.45, Mat = Enum.Material.Glass })
	for index = -5, 5 do
		local at = cf(mirror + vec(index * 13, 13, 40 - math.abs(index) * 1.6)) * turn(0, index * 0.07, 0)
		k:Box(vec(11.6, 27, 0.8), at, GEMS[(index + 5) % 5 + 1]:Lerp(rgb(236, 214, 255), 0.45), { Neon = true })
		for edge = -1, 1, 2 do
			crystal(at * cf(edge * 6.2, -13, -0.6), 1.4, 25, GEMS[(index + 6) % 5 + 1], { Shine = 0.3 })
		end
		k:Box(vec(1, 25, 0.3), at * turn(0, 0, -0.35) * cf(-2, 0, -0.5), WHITE, { Neon = true, Fade = 0.5 })
	end

	-- Kristallkern in einer schwarzen Halle
	local hall = vec(0, 0, 1000)
	k:Rod(150, 1, cf(hall + vec(0, -0.6, 0)), rgb(46, 24, 92), { Mat = Enum.Material.Glass, Shine = 0.4, Shadow = false })
	for index = 0, 47 do
		local a = index * PI / 24
		local size = rnd:NextNumber(4, 9)
		if math.cos(a) > -0.82 then
			crystal(cf(hall + vec(math.sin(a) * (40 + index % 3 * 9), -2, math.cos(a) * (40 + index % 3 * 9))) * turn(math.cos(a) * 0.35, a, -math.sin(a) * 0.35), size, rnd:NextNumber(12, 36), GEMS[index % 5 + 1], { Shine = 0.2, Neon = index % 4 == 0 })
		end
	end
	for ring = 1, 4 do -- Lichtkreise im Glasboden
		k:Ring(cf(hall + vec(0, 0.02, 0)) * turn(PI / 2, 0, 0), ring * 7, 0.22, 48, function()
			return GEMS[ring]
		end, { Neon = true, Fade = 0.3 })
	end
	local core = k:Model(function()
		crystal(cf(0, 0, 0), 7, 5, rgb(214, 170, 255), { Fade = 0.12, Shine = 0.3 })
		crystal(cf(0, 0, 0) * turn(PI, 0, 0), 7, 5, rgb(190, 130, 255), { Fade = 0.12, Shine = 0.3 })
		k:Ball(vec(4, 9, 4), cf(), WHITE, { Neon = true })
	end)
	k:Put(core, cf(hall + vec(0, 9, 0)))
	local lasers = {}
	for index = 0, 9 do
		local a = index * PI / 5 + 0.3
		lasers[index] = { From = hall + vec(math.sin(a) * 44, 3 + index % 4 * 9, math.cos(a) * 44), Ray = k:Ray(hall, hall, 0.5, 0.9, GEMS[index % 5 + 1]:Lerp(WHITE, 0.2), 0.95) }
	end
	local shards = {}
	for index = 1, 74 do
		local tone = GEMS[index % 5 + 1]
		local size = rnd:NextNumber(0.6, 2.4)
		local a, lift = index * 2.4, math.asin(rnd:NextNumber(-0.25, 0.95))
		shards[index] = { Out = vec(math.sin(a) * math.cos(lift), math.sin(lift), math.cos(a) * math.cos(lift)), Far = 9 + index % 8 * 2.6, Part = k:Model(function()
			k:Box(vec(size * 0.5, size * 1.9, size * 0.3), cf(), tone:Lerp(WHITE, 0.25), { Shine = 0.4, Fade = 0.08, Neon = index % 4 == 0 })
			k:Box(vec(size * 0.34, size * 1.2, size * 0.36), cf(size * 0.26, size * 0.2, 0) * turn(0, 0, 0.3), tone, { Shine = 0.4 })
		end) }
	end
	local function hang(share: number, t: number)
		for index, shard in shards do
			local out = shard.Out
			-- vor der Kamera bleibt es frei
			local far = shard.Far + math.max(0, -out.Z) * 12
			local spot = hall + vec(0, 6, 0) + vec(out.X * far * 1.25, math.max(-5, out.Y * far * 0.8), out.Z * far) * share
			local gap = spot - k.Eye.Position -- der Kamera weichen sie aus
			if gap.Magnitude < 11 and share > 0 then
				spot = k.Eye.Position + (if gap.Magnitude > 0.1 then gap.Unit else vec(0, 1, 0)) * 11
			end
			k:Put(shard.Part, cf(spot) * turn(index + t * 0.25, index * 2 + share * 5, t * 0.18))
		end
	end
	hang(0, 0)
	k:Lamp(hall + vec(0, 20, 14), PINK, 2.4, 60)
	k:Emit({ Kind = "Spark", At = cf(hall + vec(0, 12, 0)), Area = vec(50, 24, 50), Rate = 34, Life = { 2, 4 }, Speed = { 0.1, 0.6 }, Spread = 180, Size = { { 0, 0 }, { 0.5, 0.7 }, { 1, 0 } }, Colors = { WHITE, PINK } })
	local function dark(on: boolean)
		for _, laser in lasers do
			k:Aim(laser.Ray, hall, hall, on)
		end
	end
	dark(false)

	return {
		Glow = rgb(210, 140, 255), Light = 0.05, Say = "DER KERN WIRD INSTABIL ...", Stand = cf(hall),
		Shots = {
			{ Weight = 1.8, Step = function(p, t) -- der Stein springt auf, hinein
				local crack = Part01(p, 0, 0.3)
				local gap = Smooth(Part01(p, 0.3, 0.75)) * 26 + crack * 0.8
				for half = -1, 1, 2 do
					k:Put(halves[half], cf(geode + vec(half * gap, math.sin(t * 40) * 0.2 * crack * (1 - Part01(p, 0.3, 0.4)), 0)) * turn(0, -half * gap * 0.022, half * gap * 0.012))
				end
				k:Aim(seam, vec(0, -30, -20), vec(0, 34, -20), p < 0.6)
				k:Egg(cf(geode + vec(0, -2 + math.sin(t * 3) * 0.6, 0)) * turn(0.1, t * 2, 0))
				k.Shake = if p < 0.35 then crack * 0.35 else 0.04
				k:Cam(geode + vec(math.sin(p * 2) * 12, 10 - p * 9, -76 + p ^ 2 * 64), geode + vec(0, 1, 0), 60 + p * 8, (1 - p) * -0.12)
			end },
			{ Weight = 1.8, Step = function(p, t) -- durch das Kaleidoskop
				spin(t, 1 + p * 2)
				local z = Mix(-6, 172, p ^ 1.2)
				k:Egg(cf(tunnel + vec(0, -2, z + 16)) * turn(t * 4, 0, t * 2))
				k.Shake = 0.03 + p * 0.06
				k:Cam(tunnel + vec(0, 0, z), tunnel + vec(0, 0, z + 20), 74 + p * 26, p * p * 5)
			end },
			{ Weight = 1.7, Guess = true, Step = function(p, t) -- ein Umriss, hundertmal gespiegelt
				local turnOf = math.floor(p * 4)
				local x = p * 4 - turnOf
				local who = if turnOf == 3 then 0 else turnOf + 1
				for index = -4, 4 do
					local small = 1.9 - math.abs(index) * 0.24
					k:Ghost(who, cf(mirror + vec(index * 13, 0.4 + math.sin(t * 3 + index * 0.6) * 0.5, 30 - math.abs(index) * 1.6)) * turn(0, (1 - Smooth(x * 3)) * PI * 0.5 + math.sin(t * 2 + index * 0.4) * 0.3, 0), math.floor(small * 10 + 0.5) / 10)
				end
				k:Cam(mirror + vec(-8 + p * 16, 7, -5 + p * 3), mirror + vec(-3 + p * 6, 8.4, 36), 66)
			end },
			{ Weight = 1.9, From = 4, Say = true, Start = function()
				dark(true)
			end, Step = function(p, t) -- Laser laden den Kern auf
				local center = hall + vec(math.sin(t * 50) * p * p * 0.25, 9, 0)
				k:Put(core, cf(center) * turn(0, t * (1 + p * 9), 0))
				hang(0, t)
				for index, laser in lasers do
					local on = p * 1.35 > index / 10
					k:Aim(laser.Ray, laser.From, center, on)
				end
				k.Shake = p * p * 0.4
				local a = 2.6 - p * 2.6
				k:Cam(hall + vec(math.sin(a) * (34 - p * 14), 4 + p * 7, -math.cos(a) * (34 - p * 14)), hall + vec(0, 9, 0), 62 - p * 6)
			end },
			{ Weight = 1.7, Start = function()
				dark(false)
				k:Put(core, cf(0, -900, 0))
				k:Bang(1.4, PINK, hall + vec(0, 7, 0), true)
			end, Step = function(p, t) -- Zeitlupe: die Splitter bleiben stehen, die Kamera fährt herum
				k:Pet(cf(hall) * cf(0, 5 * (1 - Smooth(p)), 0) * turn(0, 0, 0))
				k.Shake = 0.5 * math.max(0, 1 - p * 4)
				local a = 4.4 * (1 - Smooth(p))
				k:Cam(hall + vec(math.sin(a) * 15, 5 - p, -math.cos(a) * 15), hall + vec(0, 7 - Smooth(p) * 3.4, 0), 60)
				hang(1 - (1 - math.min(1, p * 2.2)) ^ 4, t)
			end },
		},
		View = function(t)
			return -t * 0.09, 0.03
		end,
		Idle = function(t)
			hang(1, t)
		end,
	}
end
