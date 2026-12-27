--!strict
-- Boss: Sturmnacht auf See, die Schnur reisst in die Tiefe, der Boss greift an, springt heraus und gibt sein Pet her.
-- Welcher Boss es ist, steht in kit.Subject.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossBuilder = require(ReplicatedStorage.Shared.Builders.BossBuilder)
local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Kit)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI, WHITE = math.pi, Kit.White
local Smooth, Part01, Mix = Kit.Smooth, Kit.Part01, Kit.Mix
local AWAY = cf(0, -2000, 0)
local LENGTH = 20 * PI -- nach so vielen Studs wiederholen sich die Wellen

return function(k: Kit.Kit): Kit.Film
	local rnd = k.Random
	local info: any = Config.Boss.List[1]
	for _, entry in Config.Boss.List do
		info = if entry.Id == k.Subject then entry else info
	end
	local glow: Color3 = info.Color:Lerp(WHITE, 0.25)
	local pale = glow:Lerp(WHITE, 0.6)

	local function storm(flash: number)
		k:Sky(rgb(52, 74, 104):Lerp(WHITE, flash * 0.7), rgb(12, 16, 38):Lerp(rgb(150, 170, 255), flash * 0.6), rgb(96, 128, 164):Lerp(WHITE, flash))
	end
	storm(0)
	k:Fog(rgb(40, 58, 84), 70, 620)

	-- Meer mit hohen Wellen, das unter der Kamera durchzieht
	local function swell(x: number, z: number): number
		return math.sin(z * 0.1 + math.sin(x * 0.045) * 1.5) * 3.4 + math.sin(x * 0.11 + z * 0.2) * 1.5
	end
	local sea = k:Model(function()
		k:Sheet(14, 19, function(i, j)
			local x, z = (i - 7) * 19, -70 + j * 14
			return vec(x, swell(x, z), z)
		end, function(_, _, center)
			return rgb(8, 34, 66):Lerp(rgb(62, 142, 172), math.clamp(center.Y / 8.5 + 0.42, 0, 1))
		end, { Shine = 0.14, Shadow = false })
		for _ = 1, 130 do -- Gischt auf den Kämmen
			local x, z = rnd:NextNumber(-120, 120), rnd:NextNumber(-60, 180)
			local high = swell(x, z)
			if high > 2 then
				k:Ball(vec(rnd:NextNumber(5, 13), 0.7, rnd:NextNumber(0.8, 2)), cf(x, high + 0.1, z) * turn(0, math.cos(x * 0.045) * 0.4, 0), rgb(214, 236, 248), { Neon = true, Fade = 0.25 })
			end
		end
	end)
	local far = k:Box(vec(1400, 1, 1400), cf(0, -6.5, 100), rgb(14, 46, 78), { Shadow = false })
	local function waves(t: number)
		k:Put(sea, cf(math.sin(t * 0.7) * 2, math.sin(t * 1.3) * 0.7, -t * 13 % LENGTH - LENGTH / 2))
	end
	local clouds = k:Model(function()
		for index = 1, 26 do
			local a = index * 2.4
			k:Cloud(vec(math.cos(a) * (90 + index * 7), 74 + index % 5 * 11, 90 + math.sin(a) * (90 + index * 6)), 46 + index % 4 * 12, rgb(92, 108, 140), rgb(26, 32, 54))
		end
	end)
	local bolts = {}
	for index = 1, 3 do -- verzweigte Blitze
		bolts[index] = k:Model(function()
			local spot = vec(0, 96, 0)
			for part = 1, 9 do
				local to = spot + vec(rnd:NextNumber(-9, 9), -11.5, rnd:NextNumber(-3, 3))
				k:Bar(spot, to, 1.9 - part * 0.14, rgb(236, 240, 255), { Neon = true })
				k:Bar(spot, to, 4.4 - part * 0.3, rgb(130, 160, 255), { Neon = true, Fade = 0.7 })
				if part % 3 == 0 then
					local side = if part % 2 == 0 then 1 else -1
					k:Bar(to, to + vec(side * 15, -13, 0), 0.7, rgb(206, 220, 255), { Neon = true })
					k:Bar(to + vec(side * 15, -13, 0), to + vec(side * 19, -25, 2), 0.4, rgb(206, 220, 255), { Neon = true })
				end
				spot = to
			end
		end)
		k:Put(bolts[index], AWAY)
	end
	-- Blitz Nummer `index`, wenn p gerade kurz nach `at` ist
	local function strike(index: number, p: number, at: number, spot: Vector3): number
		local age = (p - at) / 0.11
		local on = age >= 0 and age < 1 and not (age > 0.35 and age < 0.5)
		k:Put(bolts[index], if on then cf(spot) else AWAY)
		return if on then 1 - age else 0
	end
	local drops = {}
	for index = 1, 70 do
		drops[index] = k:Rod(0.09, rnd:NextNumber(3, 6), AWAY, rgb(196, 220, 246), { Neon = true, Fade = 0.45 })
	end
	local function rain(around: Vector3, t: number, on: boolean)
		for index, drop in drops do
			local fall = (t * 2.3 + index * 0.618) % 1
			k:Put(drop, if on then cf(around + vec(math.sin(index * 12.9) * 26 - fall * 7, 24 - fall * 44, 20 + index % 11 * 4)) * turn(0, 0, PI / 2 - 0.16) else AWAY)
		end
	end

	-- Der echte Boss, sein Kiefer lässt sich öffnen
	local boss = BossBuilder.Build(info.Id)
	boss.Parent = k.Folder
	local jaws: { { Weld: Weld, Base: CFrame } } = {}
	for _, weld in boss:GetDescendants() do
		if weld:IsA("Weld") and weld.Name == "Joint" and weld.Parent and weld.Parent.Name:match("^Jaw") then
			table.insert(jaws, { Weld = weld, Base = weld.C0 })
		end
	end
	local function place(at: CFrame, open: number)
		k:Put(boss, at)
		for _, jaw in jaws do
			jaw.Weld.C0 = jaw.Base * turn(-open, 0, 0)
		end
	end
	place(AWAY, 0)

	-- Leuchtende Schnur und Strudel
	local line = {}
	for index = 1, 16 do
		line[index] = k:Rod(0.34, 1, AWAY, rgb(255, 236, 130), { Neon = true })
	end
	local function rope(from: Vector3, to: Vector3, t: number, shown: boolean)
		local last = from
		for index, part in line do
			local share = index / #line
			local spot = from:Lerp(to, share) + vec(math.sin(share * 11 + t * 40), 0, math.cos(share * 9 + t * 34)) * 0.22 * math.sin(share * PI)
			if shown then
				k:Set(part, CFrame.lookAt((last + spot) / 2, spot, vec(0, 0, 1)) * turn(0, PI / 2, 0), vec((spot - last).Magnitude * 1.05, 0.34, 0.34))
			else
				k:Put(part, AWAY)
			end
			last = spot
		end
	end
	local whirl = k:Model(function()
		for ring = 0, 6 do
			for index = 0, 13 do
				local a = index * PI / 7 + ring * 0.5
				local r = 4 + ring * 3.3
				k:Ball(vec(r * 0.56, 1 + ring * 0.12, 1.9 + ring * 0.24), turn(0, a, 0) * cf(0, ring * 0.72 - 1.2, r) * turn(0, 0.24, 0), rgb(48, 122, 158):Lerp(rgb(226, 244, 252), (index + ring) % 4 / 3), { Neon = true, Fade = 0.1 + ring * 0.05 })
			end
		end
		k:Ball(vec(9, 2, 9), cf(0, -1.6, 0), rgb(4, 10, 22))
	end)

	-- Tiefe: Felszacken am Rand, Lichtstrahlen von oben
	local abyss = vec(0, -420, 0)
	k:Sheet(8, 11, function(i, j)
		local side = (i - 4) / 4
		return abyss + vec(side * 92, -34 + math.abs(side) ^ 2.4 * 96 + Kit.Noise(i * 3, j * 2) * 15, -40 + j * 25)
	end, function(i, j)
		return rgb(18, 38, 66):Lerp(rgb(46, 84, 112), Kit.Noise(i * 2, j * 3))
	end, { Mat = Enum.Material.Slate })
	local shafts = {}
	for index = 1, 9 do
		shafts[index] = k:Ray(abyss, abyss - vec(0, 80, 0), 4, 16, rgb(110, 190, 230), 0.16)
	end
	local motes = {}
	for index = 1, 60 do
		motes[index] = k:Ball(vec(1, 1, 1) * rnd:NextNumber(0.2, 0.7), AWAY, if index % 3 == 0 then pale else rgb(170, 226, 246), { Neon = true, Fade = 0.3 })
	end

	-- Wasserwirbel, in dem die Umrisse kreisen
	local eddy = vec(0, -900, 0)
	local funnel = k:Model(function()
		k:Tube({ vec(0, 0, -30), vec(0, 0, 40), vec(0, 0, 130) }, 16, 14, function(share, side)
			return 30 - share * 17 + math.sin(side * 1.4 + share * 14) * 2.2
		end, function(i, j)
			local band = math.sin(j * 0.898 + i * 0.6)
			return rgb(8, 30, 66):Lerp(if band > 0.45 then pale else glow, math.clamp(0.25 + band * 0.42 + i / 60, 0, 1))
		end, { Neon = true, Shadow = false })
		k:Ball(vec(34, 34, 5), cf(0, 0, 128), WHITE, { Neon = true })
		for index = 1, 70 do
			local a, z = index * 2.4, index * 1.7
			k:Ball(vec(0.8, 0.8, 7), cf(math.cos(a) * (23 - z * 0.08), math.sin(a) * (23 - z * 0.08), z), WHITE, { Neon = true, Fade = 0.2 })
		end
	end)
	k:Put(funnel, cf(eddy))

	-- Felsinsel, auf der das Pet am Ende steht
	local isle = vec(0, 0, 700)
	local stand = isle + vec(0, 10.2, 0)
	k:Sheet(9, 18, function(i, j)
		local a = j % 18 / 18 * 2 * PI
		local r = i * 2.6 * (1 + (Kit.Noise(j % 18 * 1.7, 3) - 0.5) * 0.5 * math.min(1, i / 4))
		return isle + vec(math.cos(a) * r, if i < 3 then 10 else 10 - (i - 2) ^ 1.5 * 1.05 + (Kit.Noise(i * 2, j % 18 * 1.6) - 0.5) * 2.4, math.sin(a) * r)
	end, function(i, j)
		return (if i < 4 then rgb(96, 112, 124) else rgb(58, 70, 88)):Lerp(rgb(70, 128, 110), Kit.Noise(i * 3, j * 2) * 0.55)
	end, { Mat = Enum.Material.Slate })
	for index = 1, 34 do -- Brandung, Muscheln und leuchtende Algen
		local a = index * 2.4
		if index % 2 == 0 then
			k:Ball(vec(6, 2.2, 4), cf(isle + vec(math.cos(a) * 20, 0.6, math.sin(a) * 20)) * turn(0, -a, 0), rgb(226, 242, 250), { Neon = true, Fade = 0.15 })
		elseif math.sin(a) > 0.25 then -- vorn bleibt die Sicht auf das Pet frei
			local r = 6.4 + index % 5 * 1.6
			local y = 10 - math.max(0, r / 2.6 - 2) ^ 1.5 * 1.05
			for leaf = 0, 2 do
				k:Ball(vec(0.5, 1.8 + leaf * 0.5, 0.3), cf(isle + vec(math.cos(a) * r + leaf * 0.5, y + 1, math.sin(a) * r)) * turn(0.2 * leaf - 0.2, a, 0.2), glow:Lerp(rgb(120, 255, 220), leaf / 3), { Neon = true })
			end
		end
	end
	local moon = k:Model(function()
		k:Ball(vec(86, 86, 6), cf(), rgb(255, 244, 214), { Neon = true })
		k:Ball(vec(112, 112, 4), cf(0, 0, 4), glow, { Neon = true, Fade = 0.6 })
		for index = 1, 7 do
			local a, size = index * 2.4, 6 + index % 3 * 5
			k:Ball(vec(size, size, 1), cf(math.cos(a) * index * 4.6, math.sin(a) * index * 4.6, -3), rgb(234, 214, 180), { Neon = true })
		end
	end)
	k:Put(moon, AWAY)
	-- Luftblase, in der das Pet wartet
	local bubble = k:Model(function()
		k:Ball(vec(6.4, 6.4, 6.4), cf(), pale, { Neon = true, Fade = 0.66 })
		k:Ball(vec(3.6, 3.6, 3.6), cf(), WHITE, { Neon = true, Fade = 0.1 })
		k:Ball(vec(1.6, 1.1, 0.4), cf(-1.5, 1.7, -2.5) * turn(0, 0, 0.6), WHITE, { Neon = true })
		for index = 0, 9 do
			k:Ball(vec(0.8, 0.8, 0.8), turn(0, index * PI / 5, 0.5) * cf(0, 0, 4.4), glow, { Neon = true })
		end
	end)
	k:Put(bubble, AWAY)
	local spray = k:Emit({ Kind = "Smoke", At = AWAY, Area = vec(16, 16, 1), Rate = 0, Life = { 0.8, 1.6 }, Speed = { 26, 62 }, Spread = 32, Pull = vec(0, -56, 0), Size = { { 0, 3 }, { 1, 9 } }, Fade = { { 0, 0.15 }, { 1, 1 } }, Colors = { WHITE, rgb(150, 210, 240) } })
	local function burst(at: Vector3, amount: number)
		k:Put(spray.Parent, cf(at) * turn(PI / 2, 0, 0))
		spray:Emit(amount)
	end
	local drips = {} -- Tropfen, die beim Sprung mitfliegen
	for index = 1, 40 do
		drips[index] = k:Ball(vec(1, 1, 1) * rnd:NextNumber(0.5, 1.7), AWAY, if index % 2 == 0 then WHITE else rgb(130, 206, 240), { Neon = true, Fade = 0.15 })
	end

	local up, down = false, false
	return {
		Glow = glow, Light = 0, Say = "DER BOSS GIBT AUF ...", Stand = cf(stand),
		Shots = {
			{ Weight = 1.7, Step = function(p, t) -- über die Wellen zum Strudel, die Schnur reisst hinein
				waves(t)
				local flash = math.max(strike(1, p, 0.16, vec(-64, 0, 190)), strike(2, p, 0.5, vec(52, 0, 170)), strike(3, p, 0.78, vec(-14, 0, 150)))
				storm(flash)
				local pit = vec(0, 1.5, 52)
				k:Put(whirl, cf(pit) * turn(0, t * 3.4, 0))
				local eye = vec(math.sin(p * 4) * 10, 15 - p * 3 + math.sin(t * 2) * 0.8, -34 + Smooth(p) * 48)
				rope(eye + vec(7, 9, 6), pit + vec(0, -2, 0), t, true)
				rain(eye, t, true)
				k.Shake = 0.06 + flash * 0.35 + p * 0.12
				k:Cam(eye, pit + vec(0, 7 - p * 8, 0), 68, math.sin(p * 5) * 0.12)
			end },
			{ Weight = 1.8, Start = function()
				rain(vec(), 0, false)
				for _, bolt in bolts do
					k:Put(bolt, AWAY)
				end
				k:Put(clouds, AWAY)
				far.Transparency = 1
				k:Sky(rgb(5, 18, 40), rgb(24, 84, 122), rgb(10, 36, 66))
				k:Fog(rgb(12, 40, 74), 24, 210)
			end, Step = function(p, t) -- in der Tiefe: erst ein Schatten, dann das Maul
				for index, shaft in shafts do
					local x = math.sin(index * 5) * 60
					k:Aim(shaft, abyss + vec(x + math.sin(t + index) * 6, 70, 20 + index * 9), abyss + vec(x * 1.1 - 16, -30, 20 + index * 9))
				end
				for index, mote in motes do
					k:Put(mote, cf(abyss + vec(math.sin(index * 7) * 26, math.cos(index * 5) * 18 + 6, (index * 4.7 - t * 26) % 110 - 10)))
				end
				local rush = Part01(p, 0.24, 0.9) ^ 1.7
				local z = Mix(96, 2, rush)
				local open = Smooth(Part01(p, 0.4, 0.75))
				local mouth: number = info.Mouth
				local sway = math.sin(p * 9) * 16 * (1 - rush)
				place(cf(abyss + vec(sway, 4 - mouth * 1.15, z)) * turn(math.sin(t * 2) * 0.06, -sway * 0.022, math.sin(t * 2.6) * 0.1), open * 0.42)
				rope(abyss + vec(5, 46, -4), abyss + vec(sway, 2, z - 14), t, p < 0.6)
				k.Shake = 0.05 + rush * 0.75
				k:Cam(abyss + vec(math.sin(p * 2) * 4, 7 - p * 4, -22), abyss + vec(sway * 0.5, 4, 40), 64 + rush * 16, math.sin(p * 6) * 0.14)
			end },
			{ Weight = 1.7, Guess = true, Start = function()
				place(AWAY, 0)
				rope(vec(), vec(0, 1, 0), 0, false)
				k:Sky(rgb(10, 34, 70), rgb(14, 40, 80), rgb(20, 60, 110))
				k:Fog(rgb(16, 48, 90), 60, 260)
			end, Step = function(p, t) -- im Wirbel kreisen die Umrisse
				k:Put(funnel, cf(eddy) * turn(0, 0, t * 1.7))
				for index = 0, 2 do
					local a = p * 7 + index * 2 * PI / 3
					local r = 12 - Smooth(Part01(p, 0.7, 1)) * 8
					k:Ghost(index, cf(eddy + vec(math.cos(a) * r, math.sin(a) * r * 0.75 - 3, 34)) * turn(math.sin(t * 2 + index) * 0.4, math.cos(a) * 0.8, math.sin(t * 1.7 + index) * 0.5), 1.9)
				end
				k.Shake = 0.05 + p * 0.15
				k:Cam(eddy + vec(math.sin(p * 4) * 3, math.cos(p * 3) * 2, -4 + p * 7), eddy + vec(0, 0, 60), 70, p * 0.7)
			end },
			{ Weight = 2, Say = true, Start = function()
				k:Fog(rgb(48, 60, 96), 90, 700)
				far.Transparency = 0
				k:Put(far, cf(isle + vec(0, -6.5, 100)))
				k:Put(clouds, cf(isle + vec(0, 24, 60)))
				k:Put(moon, cf(isle + vec(-66, 74, 280)))
				k:Put(whirl, AWAY)
			end, Step = function(p, t) -- er schiesst aus dem Meer und lässt die Blase los
				k:Put(sea, cf(isle + vec(math.sin(t * 0.7) * 2, math.sin(t * 1.3) * 0.7, 48 - t * 13 % LENGTH - LENGTH / 2)))
				local flash = math.max(strike(1, p, 0.12, isle + vec(-70, 0, 220)), strike(2, p, 0.62, isle + vec(88, 0, 230)))
				storm(flash)
				local fly = Part01(p, 0.14, 0.78)
				local high = math.sin(fly * PI) * 62 - 34
				local spot = isle + vec(Mix(-46, 34, fly), high, 54)
				place(cf(spot) * turn(math.sin(fly * PI) * -0.3, 0.35 - fly * 0.7, Mix(0.55, -0.6, fly)), 0.34)
				if fly > 0.12 and not up then
					up = true
					burst(isle + vec(-40, 0, 52), 60)
				elseif fly > 0.9 and not down then
					down = true
					burst(isle + vec(32, 0, 52), 60)
				end
				for index, drip in drips do
					local own = math.clamp(fly * 1.5 - index % 10 * 0.05, 0, 1)
					k:Put(drip, if own > 0 and own < 1 then cf(isle + vec(Mix(-46, 34, fly) + math.sin(index * 7) * 24, math.sin(own * PI) * (22 + index % 7 * 7) - 6, 42 + math.cos(index * 5) * 12)) else AWAY)
				end
				-- die Blase fliegt im Bogen auf die Insel
				local fall = Part01(p, 0.46, 1)
				local from = isle + vec(-6, 34, 60)
				k:Put(bubble, if fall > 0 then cf(from:Lerp(stand + vec(0, 3.4, 0), Smooth(fall)) + vec(0, math.sin(fall * PI) * 13, 0)) * turn(t, t * 2, 0) else AWAY)
				rain(isle + vec(0, 22, -46), t, true)
				k.Shake = 0.08 + math.max(0, 1 - math.abs(fly - 0.12) * 9) * 0.5 + math.max(0, 1 - math.abs(fly - 0.92) * 9) * 0.5
				k:Cam(isle + vec(14 - p * 8, 15 + p * 3, -34 + p * 6), isle + vec(Mix(-14, 0, Smooth(p)), 24 - Smooth(Part01(p, 0.6, 1)) * 10, 40), 66, math.sin(p * 4) * 0.06)
			end },
			{ Weight = 1.6, Start = function()
				rain(vec(), 0, false)
				for _, item in drips do
					k:Put(item, AWAY)
				end
				for _, bolt in bolts do
					k:Put(bolt, AWAY)
				end
				k:Put(bubble, AWAY)
				k:Put(clouds, cf(isle + vec(0, 66, 90)))
				k:Sky(rgb(70, 76, 150), rgb(22, 24, 74), glow:Lerp(rgb(255, 190, 150), 0.5))
				k:Fog(rgb(92, 84, 160), 50, 230)
				burst(isle + vec(0, 0, 40), 60)
				k:Bang(1, glow, stand + vec(0, 3, 0), true)
			end, Step = function(p, t) -- die Blase platzt, hinter dem Pet taucht der Boss noch einmal auf
				k:Put(sea, cf(isle + vec(0, math.sin(t * 1.3) * 0.5, 48 - t * 5 % LENGTH - LENGTH / 2)))
				place(cf(isle + vec(40, -30 + Kit.Back(Part01(p, 0.1, 0.8)) * 33, 70)) * turn(0, 0.3, 0) * turn((1 - Smooth(p)) * -0.25, 0, 0), 0.12)
				k:Pet(cf(stand + vec(0, 5 * (1 - Smooth(p)) ^ 2, 0)) * turn(0, (1 - Smooth(p)) * -7, 0))
				k.Shake = 0.35 * (1 - p) ^ 2
				k:Cam(stand + vec(-20 * (1 - Smooth(p)), 11 - Smooth(p) * 8, -26 + p * 8), stand + vec(0, 3.6, 0), 60)
			end },
		},
		View = function(t)
			return -0.12 + math.sin(t * 0.32) * 0.3, 0.02
		end,
		Idle = function(t) -- der Boss schaut zu und verneigt sich
			k:Put(sea, cf(isle + vec(0, math.sin(t * 1.3) * 0.5, 48 - t * 5 % LENGTH - LENGTH / 2)))
			local bow = math.max(0, math.sin(t * 0.9)) ^ 2
			place(cf(isle + vec(40, 3 + math.sin(t * 1.1) * 0.8 - bow * 2, 70)) * turn(0, 0.3, 0) * turn(-bow * 0.16, 0, math.sin(t * 0.8) * 0.04), 0.1 + math.sin(t * 1.6) * 0.06)
		end,
	}
end
