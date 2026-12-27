--!strict
-- Das grosse Finale der Schlupf-Animation, je Welt ein anderes. Goldene Eier haben ihr eigenes (Riesenei).
-- Ein Finale legt seine Teile an und gibt eine Funktion zurück, die jedes Bild nur aus dem Zustand berechnet:
-- Rise (erscheinen), Crack (es wird kritisch), Burst (Auflösung, das Pet steht schon da), jeweils 0 bis 1.
local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local WHITE = rgb(255, 255, 255)

export type State = { Rise: number, Crack: number, Burst: number, Time: number, Color: Color3 }
export type Add = (color: Color3, neon: boolean?) -> BasePart
-- Stelle relativ zur Bühnenmitte, Grösse, Durchsichtigkeit
export type Put = (part: BasePart, at: CFrame, size: Vector3, fade: number) -> ()
export type Finale = (add: Add, put: Put) -> (State) -> ()

local function back(x: number): number
	return if x <= 0 then 0 else 1 + 2.4 * (x - 1) ^ 3 + 1.4 * (x - 1) ^ 2
end

local function out(x: number): number
	return 1 - (1 - x) ^ 3
end

-- erst spät durchsichtig
local function late(burst: number): number
	return math.clamp(burst * 2.5 - 1.5, 0, 1)
end

local function many(add: Add, count: number, colors: { Color3 }, neonEach: number?): { BasePart }
	local parts = {}
	for index = 1, count do
		table.insert(parts, add(colors[index % #colors + 1], neonEach ~= nil and index % neonEach == 0))
	end
	return parts
end

-- runde Scheibe aus vier gedrehten Balken
local function disc(put: Put, parts: { BasePart }, first: number, at: CFrame, radius: number, height: number, fade: number)
	for step = 0, 3 do
		put(parts[first + step], at * turn(0, step * PI / 4, 0), vec(radius * 2, height, radius * 0.83), fade)
	end
end

local Finales: { [string]: Finale } = {}

-- Riesenknospe, die aufblüht; die Blütenblätter bleiben um das Pet liegen
function Finales.Meadow(add, put)
	local petals = {}
	for ring = 0, 2 do
		for index = 0, 5 do
			local tone = ({ rgb(255, 120, 170), rgb(255, 160, 200), rgb(255, 214, 110) })[ring + 1]
			local segments = {}
			for step = 1, 4 do
				local petal = if index % 2 == 0 then tone else tone:Lerp(rgb(214, 50, 130), 0.4)
				-- unten grüne Kelchblätter, oben helle Spitzen
				table.insert(segments, add(if step == 1 and ring == 0 then rgb(90, 186, 66) else petal:Lerp(WHITE, (step - 1) * 0.16)))
			end
			table.insert(petals, { Parts = segments, Angle = index * PI / 3 + ring * 0.35, Ring = ring })
		end
	end
	local leaves = many(add, 6, { rgb(80, 176, 62), rgb(110, 205, 70) })
	local heart = many(add, 8, { rgb(255, 236, 120) }, 1)
	local closed, open = { 0.75, 0.2, -0.45, -0.95 }, { 1.45, 1.56, 1.5, 1.2 }
	return function(state)
		local grown = back(state.Rise)
		local bloom = math.clamp(state.Crack * (0.16 + math.sin(state.Time * 11) * 0.05) + out(state.Burst), 0, 1.05)
		for _, petal in petals do
			local spot = vec(0, 0.5 - state.Burst * 0.7 + petal.Ring * 0.1, 0)
			local reach = 0.8 - petal.Ring * 0.2
			for step, part in petal.Parts do
				local lean = closed[step] + (open[step] - closed[step]) * bloom - petal.Ring * 0.12 * (1 - bloom)
				local length = 2.3 * grown * (1 - petal.Ring * 0.08)
				local direction = vec(0, math.cos(lean), -math.sin(lean))
				local middle = spot + direction * length / 2
				put(part, turn(0, petal.Angle, 0) * cf(0, middle.Y, middle.Z - reach) * turn(-lean, 0, 0), vec(({ 2, 3, 2.7, 1.5 })[step] * grown, length + 0.3, 0.45), if grown <= 0 then 1 else 0)
				spot += direction * length
			end
		end
		for index, leaf in leaves do
			put(leaf, turn(0, index * PI / 3 + 0.2, 0) * cf(0, 0.05, -4.4 * grown) * turn(0.12, 0, 0), vec(1.7, 0.3, 4.6 * grown), if grown <= 0 then 1 else 0)
		end
		for layer = 0, 1 do
			disc(put, heart, layer * 4 + 1, cf(0, 2 + layer * 1.6, 0), (1.4 + state.Crack * 0.6) * grown, 1.7, if state.Burst > 0 or grown <= 0 then 1 else 0)
		end
	end
end

-- Wirbelsturm aus Kirschblüten
function Finales.Sakura(add, put)
	local petals = many(add, 190, { rgb(255, 150, 196), rgb(255, 184, 216), rgb(255, 224, 240), rgb(240, 110, 170) }, 5)
	local eye = many(add, 2, { WHITE }, 1)
	return function(state)
		local grown = out(state.Rise)
		local spin = state.Time * 4 + state.Crack * state.Crack * 14
		for index, part in petals do
			local share = index / #petals
			local radius = (0.9 + share * 5.4 + math.sin(index * 7.7) * 0.5) * (1 - state.Crack * 0.4) * (0.3 + 0.7 * grown) + out(state.Burst) * (12 + index % 9 * 2)
			local height = share * 11.5 * grown + state.Burst * math.sin(index) * 4
			local size = 0.4 + index % 4 * 0.13
			put(part, turn(0, index * 2.4 - spin * (1.5 - share * 0.7), 0) * cf(0, height, -radius) * turn(index + state.Time * 5, index * 2 + state.Time * 4, 0), vec(size, 0.12, size * 1.4), if grown <= 0 then 1 else state.Burst)
		end
		for index, part in eye do
			local wide = (0.2 + state.Crack * 1.5) * index * 0.6
			put(part, cf(0, 5.5, 0) * turn(0, state.Time * 3, 0), vec(wide, 11, wide), if state.Rise <= 0 or state.Burst > 0 then 1 elseif index == 1 then 0.1 else 0.6)
			part.Color = state.Color:Lerp(WHITE, 0.5)
		end
	end
end

-- Pyramide: die Stufen verdrehen sich wie ein Schloss, bis sie auffliegt
function Finales.Desert(add, put)
	local steps, seams, marks = {}, {}, {}
	for index = 0, 6 do
		table.insert(steps, add(if index == 6 then rgb(255, 210, 70) elseif index % 2 == 0 then rgb(226, 180, 104) else rgb(204, 154, 82), index == 6))
		table.insert(seams, add(WHITE, true))
		for _ = 1, 4 do
			table.insert(marks, add(rgb(50, 200, 210), true))
		end
	end
	return function(state)
		local up = (1 - back(state.Rise)) * -12
		for index = 0, 6 do
			local wide = 9.4 - index * 1.35
			local lock = math.clamp(state.Crack * 1.8 - index * 0.12, 0, 1)
			local side = if index % 2 == 0 then 1 else -1
			local y = up + 0.7 + index * (1.35 + state.Crack * 0.28) + out(state.Burst) * (3 + index * 3.5)
			local at = cf(side * out(state.Burst) * (9 + index), y, 0) * turn(state.Burst * side * 0.8, side * lock * PI / 2 + state.Burst * 2, state.Burst * side)
			local fade = if state.Rise <= 0 then 1 else late(state.Burst)
			put(steps[index + 1], at, vec(wide, 1.35, wide), fade)
			put(seams[index + 1], cf(0, y + 0.75, 0) * turn(0, lock * side, 0), vec(wide * 0.84, 0.5, wide * 0.84), if state.Crack <= 0 or state.Burst > 0 or index == 6 then 1 else 0)
			seams[index + 1].Color = state.Color:Lerp(rgb(255, 230, 130), 0.4)
			for face = 0, 3 do
				put(marks[index * 4 + face + 1], at * turn(0, face * PI / 2, 0) * cf(0, 0, -wide / 2 - 0.03), vec(wide * 0.16, 0.6, 0.1), if index == 6 then 1 else fade)
			end
		end
	end
end

-- Riesengeschenk: fällt vom Himmel, hüpft immer wilder, Deckel fliegt weg und die Wände klappen auf
function Finales.Candy(add, put)
	local walls, ribbons = many(add, 4, { rgb(255, 120, 190), rgb(255, 150, 206) }), many(add, 4, { rgb(120, 226, 255) }, 1)
	local lid, cross, bow = add(rgb(240, 80, 160)), many(add, 2, { rgb(120, 226, 255) }, 1), many(add, 5, { rgb(120, 226, 255), rgb(190, 244, 255) })
	local light = add(WHITE, true)
	return function(state)
		local fall = (1 - state.Rise) ^ 2 * 34 + math.abs(math.sin(state.Rise * PI * 3)) * (1 - state.Rise) * 3
		local hop = math.abs(math.sin(state.Time * 13)) * state.Crack * 0.9 * (if state.Burst > 0 then 0 else 1)
		local base = cf(0, fall + hop, 0) * turn(0, 0, math.sin(state.Time * 17) * 0.07 * state.Crack * (if state.Burst > 0 then 0 else 1))
		local fade = if state.Rise <= 0 then 1 else 0
		local drop = out(state.Burst)
		for index = 1, 4 do
			local at = base * turn(0, (index + 0.5) * PI / 2, 0) * cf(0, -drop * 0.35, -3.2) * turn(-drop * PI / 2, 0, 0) * cf(0, 2.9, 0)
			put(walls[index], at, vec(6.4, 5.8, 0.4), fade)
			put(ribbons[index], at * cf(0, 0, -0.18), vec(1.2, 5.8, 0.2), fade)
		end
		local gone = math.max(fade, late(state.Burst))
		local top = base * cf(drop * 7, 6.1 + state.Crack * math.abs(math.sin(state.Time * 13 + 1)) * 0.7 + drop * 15, 0) * turn(0, PI / 4, 0) * turn(drop * 3, 0, state.Crack * math.sin(state.Time * 11) * 0.12 + drop * 2)
		put(lid, top, vec(7, 1.1, 7), gone)
		put(cross[1], top * cf(0, 0.06, 0), vec(1.2, 1.1, 7.1), gone)
		put(cross[2], top * cf(0, 0.06, 0), vec(7.1, 1.1, 1.2), gone)
		put(bow[1], top * cf(0, 1.1, 0), vec(1.2, 1.2, 1.2), gone)
		for index = 0, 3 do
			local side = if index % 2 == 0 then 1 else -1
			put(bow[index + 2], top * turn(0, PI / 4, 0) * cf(side * 1.6, if index < 2 then 1.7 else 0.9, 0) * turn(0, 0, side * (if index < 2 then 0.6 else -0.3)), vec(2.3, if index < 2 then 1.1 else 0.6, 1.1), gone)
		end
		put(light, base * cf(0, 3, 0) * turn(0, PI / 4, 0), vec(5.6, 5.9 + state.Crack * 0.6, 5.6), if state.Rise <= 0 or state.Burst > 0 then 1 else 0)
		light.Color = state.Color:Lerp(WHITE, 0.5)
	end
end

-- Riesige Schneeflocke setzt sich zusammen, dreht sich immer schneller und zerspringt
function Finales.Snow(add, put)
	local arms = {}
	for arm = 0, 5 do
		local list = {}
		local function piece(size: Vector3, at: CFrame, color: Color3, neon: boolean?)
			table.insert(list, { Part = add(color, neon), Size = size, At = at })
		end
		piece(vec(0.75, 4.6, 0.6), cf(0, 2.7, 0), rgb(150, 220, 255))
		piece(vec(1.1, 1.1, 0.8), cf(0, 5, 0) * turn(0, 0, PI / 4), WHITE, true)
		for side = -1, 1, 2 do
			piece(vec(0.55, 1.9, 0.5), cf(side * 0.75, 3.1, 0) * turn(0, 0, -side * 0.9), rgb(110, 196, 250))
			piece(vec(0.5, 1.3, 0.45), cf(side * 0.55, 4.3, 0) * turn(0, 0, -side * 0.9), rgb(200, 238, 255))
		end
		table.insert(arms, list)
	end
	local heart = many(add, 2, { rgb(190, 240, 255) }, 1)
	return function(state)
		local join, away = 1 - out(state.Rise), out(state.Burst)
		local spin = state.Time * 0.6 + state.Crack * state.Crack * 9
		for arm, list in arms do
			local at = cf(0, 5.4, 0) * turn(0, (join + state.Crack * 0.15 * math.sin(state.Time * 8)) * 1.5, spin + arm * PI / 3) * cf(0, join * 18 + away * 20, 0) * turn(away * 4, away * 3, join * 4)
			for _, item in list do
				put(item.Part, at * item.At, item.Size, if state.Rise <= 0 then 1 else late(state.Burst))
			end
		end
		for index, part in heart do
			local wide = (1.6 + state.Crack * 1.5) * (1 - join)
			put(part, cf(0, 5.4, 0) * turn(0, 0, -spin + index * PI / 4), vec(wide, wide, 1), if join >= 1 or state.Burst > 0 then 1 else 0)
			part.Color = state.Color:Lerp(WHITE, 0.6)
		end
	end
end

-- Riesenmuschel mit leuchtender Perle
function Finales.Reef(add, put)
	local shells = {}
	for half = 0, 1 do
		for rib = -3, 3 do
			for step = 0, 3 do
				table.insert(shells, {
					Part = add(if rib % 2 == 0 then rgb(255, 130, 120) else rgb(255, 176, 140)), Half = half, Angle = rib * 0.27, Step = step,
				})
			end
		end
	end
	local pearl = many(add, 12, { rgb(255, 240, 250) }, 1)
	local bubbles = many(add, 26, { rgb(140, 240, 255), WHITE }, 1)
	return function(state)
		local sink = (1 - back(state.Rise)) * -9 - state.Burst * state.Burst * 9
		local gape = 0.1 + state.Crack * (0.4 + math.sin(state.Time * 9) * 0.06) + out(state.Burst) * 1.1
		local fade = if state.Rise <= 0 then 1 else late(state.Burst)
		for _, item in shells do
			local arch = ({ 0.7, 1.5, 1.5, 0.75 })[item.Step + 1]
			local side = if item.Half == 1 then 1 else -1
			local hinge = cf(0, 2.2 + sink, 3.6) * turn(if item.Half == 1 then gape else 0, 0, 0)
			put(item.Part, hinge * turn(0, item.Angle, 0) * cf(0, side * arch, -1 - item.Step * 1.9) * turn(side * ({ 0.45, 0.2, -0.2, -0.5 })[item.Step + 1], 0, 0), vec(0.9 + item.Step * 0.42, 0.7, 2.2), fade)
		end
		for layer = 0, 2 do
			disc(put, pearl, layer * 4 + 1, cf(0, 1.7 + layer * 0.85 + sink, -0.4), ({ 1.2, 1.7, 1.2 })[layer + 1] * (1 + state.Crack * 0.25), 0.87, if state.Rise <= 0 or state.Burst > 0 then 1 else 0)
		end
		for index = 1, #pearl do
			pearl[index].Color = state.Color:Lerp(WHITE, 0.65)
		end
		for index, bubble in bubbles do
			local climb = (state.Time * (0.5 + index % 4 * 0.12) + index * 0.37) % 1
			local size = 0.25 + index % 4 * 0.16
			put(bubble, turn(0, index * 2.4, 0) * cf(0, climb * 12, -3 - index % 3 * 1.4 - state.Burst * 12), vec(size, size, size), if state.Rise < 0.5 then 1 else math.max(climb * climb, 0.25, state.Burst))
		end
	end
end

-- Vulkan wächst, spuckt Lava und bricht aus
function Finales.Volcano(add, put)
	local cone = many(add, 28, { rgb(72, 52, 58), rgb(88, 62, 64), rgb(60, 44, 52), rgb(80, 56, 60) })
	local streams = many(add, 24, { rgb(255, 120, 30), rgb(255, 170, 50) }, 1)
	local lake = many(add, 4, { rgb(255, 200, 80) }, 1)
	local lava = many(add, 44, { rgb(255, 110, 24), rgb(255, 190, 60), rgb(255, 70, 20) }, 1)
	return function(state)
		local sink = (1 - back(state.Rise)) * -9 - state.Burst * state.Burst * 10
		local fade = if state.Rise <= 0 then 1 else late(state.Burst)
		local swell = 1 + math.sin(state.Time * 15) * 0.03 * state.Crack
		for layer = 0, 6 do
			disc(put, cone, layer * 4 + 1, cf(0, 0.5 + layer + sink, 0) * turn(0, layer * 0.3, 0), (5.2 - layer * 0.55) * swell, 1.04, fade)
		end
		for index, part in streams do
			-- vier Ströme, die über alle Stufen hinunterlaufen
			local layer = index % 6
			put(part, turn(0, index // 6 * 1.7 + 0.4 + layer * 0.06, 0) * cf(0, 1 + layer + sink, -(5 - layer * 0.55) * swell), vec(0.6 + state.Crack * 0.6, 1.1, 0.9), if state.Rise <= 0 then 1 else math.max(fade, 0.5 - state.Crack))
		end
		disc(put, lake, 1, cf(0, 7.05 + sink + state.Crack * 0.4, 0), 1.6 * swell, 0.5, fade)
		for index, part in lava do
			-- Wurfbahn: beim Ausbruch einmal weit, vorher immer wieder klein
			local time = if state.Burst > 0 then state.Burst else (state.Time * 1.3 + index * 0.31) % 1
			local power = if state.Burst > 0 then 1 else state.Crack * 0.45
			local size = 0.45 + index % 4 * 0.22
			put(part, turn(0, index * 2.4, 0) * cf(0, 7 + (time * 26 - time * time * 30) * power, -time * (6 + index % 5 * 4) * power * 1.4) * turn(time * 7, index, 0), vec(size, size, size), if state.Rise < 1 or power <= 0.02 then 1 else math.max(0, time * 3 - 2))
		end
	end
end

-- Riesenpilz bläht sich auf und platzt zu Leuchtsporen
function Finales.Mushroom(add, put)
	local stalk, cap = many(add, 8, { rgb(232, 220, 206), rgb(214, 200, 190) }), many(add, 20, { rgb(190, 70, 220), rgb(206, 90, 232) })
	local gills, dots = many(add, 4, { rgb(130, 255, 220) }, 1), many(add, 18, { rgb(180, 255, 236) }, 1)
	local spores = many(add, 110, { rgb(110, 255, 210), rgb(200, 120, 255), WHITE }, 1)
	return function(state)
		local grown = back(state.Rise)
		local puff = grown * (1 + state.Crack * 0.42 + math.sin(state.Time * 12) * 0.05 * (0.3 + state.Crack))
		local gone = if state.Rise <= 0 or state.Burst > 0 then 1 else 0
		for layer = 0, 1 do
			disc(put, stalk, layer * 4 + 1, cf(0, (1.2 + layer * 2.2) * grown - state.Burst * 6, 0), (1.5 - layer * 0.25) * grown, 2.3 * grown, if state.Rise <= 0 then 1 else late(state.Burst))
		end
		local y = 4.6 * grown
		disc(put, gills, 1, cf(0, y, 0), 3.5 * puff, 0.5, gone)
		for layer = 0, 4 do
			disc(put, cap, layer * 4 + 1, cf(0, y + 0.7 * puff * (layer + 0.5) + 0.2, 0) * turn(0, layer * 0.35, 0), ({ 4.4, 4.2, 3.6, 2.7, 1.5 })[layer + 1] * puff, 0.72 * puff, gone)
		end
		for index, dot in dots do
			local layer = index % 3
			put(dot, turn(0, index * 2.4, 0) * cf(0, y + (0.8 + layer * 0.8) * puff, -({ 4.2, 3.9, 3.3 })[layer + 1] * puff), vec(1, 0.8, 0.5) * puff, gone)
		end
		for index, spore in spores do
			local size = 0.2 + index % 5 * 0.09
			local fly = out(state.Burst)
			local tilt = index / #spores * 2.6 - 0.5
			put(spore, cf(0, 6, 0) * turn(0, index * 2.4 + fly * 0.8, 0) * cf(0, math.sin(tilt) * (3 + fly * 9), -math.cos(tilt) * (3.6 + fly * (8 + index % 6 * 2))), vec(size, size, size), if state.Burst <= 0 then 1 else late(state.Burst))
		end
	end
end

-- Schwebende Kristalle kreisen, verbinden sich mit Lichtstrahlen und schiessen auseinander
function Finales.Crystal(add, put)
	local tones = { rgb(180, 120, 255), rgb(255, 130, 224), rgb(120, 140, 255) }
	local gems = {}
	for index = 0, 13 do
		local tone = tones[index % 3 + 1]
		table.insert(gems, { Body = add(tone), Top = add(tone:Lerp(WHITE, 0.35)), Bottom = add(tone:Lerp(Color3.new(), 0.25)), Beam = add(WHITE, true), Index = index })
	end
	local heart = many(add, 3, { WHITE }, 1)
	return function(state)
		local near = out(state.Rise)
		local spin = state.Time * 1.2 + state.Crack * state.Crack * 10
		local fade = if state.Rise <= 0 then 1 else late(state.Burst)
		local center = vec(0, 5.2, 0)
		for _, gem in gems do
			local level = gem.Index % 3 - 1
			local radius = 15 - near * 9.6 - state.Crack * 1.9 + math.abs(level) * -1 + out(state.Burst) * 24
			local around = turn(0, gem.Index * 2 * PI / 14 + spin * (if level == 0 then -1 else 1), 0)
			local spot = around * vec(0, 0, -radius) + center + vec(0, level * 3 + math.sin(state.Time * 2 + gem.Index) * 0.3 + (1 - near) * 8, 0)
			local at = CFrame.lookAt(spot, center) * turn(PI / 2, 0, 0) * turn(0, state.Time * 2, 0)
			put(gem.Body, at, vec(1.2, 2.2, 1.2), fade)
			put(gem.Top, at * cf(0, 1.5, 0), vec(0.75, 1, 0.75), fade)
			put(gem.Bottom, at * cf(0, -1.5, 0), vec(0.75, 1, 0.75), fade)
			local power = math.clamp(state.Crack * 16 - gem.Index, 0, 1) -- ein Strahl nach dem anderen
			put(gem.Beam, CFrame.lookAt((spot + center) / 2, center), vec(0.18, 0.18, (spot - center).Magnitude), if power <= 0 or state.Burst > 0 then 1 else 0.15)
			gem.Beam.Color = state.Color:Lerp(WHITE, 0.4)
		end
		for index, part in heart do
			local wide = (0.6 + state.Crack * 2.1) * near
			put(part, cf(center) * turn(index * 0.9 + spin * 0.4, spin * 0.5, index * 1.1), vec(wide, wide, wide), if state.Rise <= 0 or state.Burst > 0 then 1 else 0)
			part.Color = state.Color:Lerp(WHITE, 0.55)
		end
	end
end

-- Schwarzes Loch saugt alles ein, fällt zusammen und wird zur Supernova
function Finales.Cosmos(add, put)
	local hole = many(add, 28, { rgb(6, 4, 14) })
	local rings = many(add, 96, { rgb(255, 190, 80), rgb(255, 120, 200), rgb(130, 200, 255), rgb(255, 236, 170) }, 1)
	local nova = many(add, 60, { WHITE, rgb(255, 220, 120), rgb(160, 200, 255) }, 1)
	return function(state)
		local grown = back(state.Rise)
		local shrink = 1 - state.Crack ^ 3 * 0.88
		local radius = 2.9 * grown * shrink * (1 + math.sin(state.Time * 14) * 0.03 * state.Crack)
		local center = cf(0, 5.4, 0)
		for layer = 0, 6 do
			local y = (layer - 3) * 0.29
			disc(put, hole, layer * 4 + 1, center * cf(0, y * radius, 0) * turn(0, layer * 0.4, 0), radius * math.sqrt(1 - y * y), radius * 0.3, if state.Rise <= 0 or state.Burst > 0 then 1 else 0)
		end
		for index, part in rings do
			local lane = index % 4
			local orbit = (3.8 + lane * 0.75) * grown * (0.25 + 0.75 * shrink)
			local tilt = if index % 2 == 0 then turn(0.35, 0, 0.18) else turn(0.3, 0, 0.24)
			local flat = center * tilt * turn(0, (index // 4 + lane * 0.3) * 2 * PI / 24 + state.Time * (3.2 - lane * 0.4) * (1 + state.Crack * 2), 0)
			put(part, flat * cf(0, 0, -orbit), vec(1.3 * grown * shrink + 0.1, 0.14 + lane * 0.05, 0.42), if state.Rise <= 0 or state.Burst > 0 then 1 else 0)
		end
		for index, part in nova do
			local fly = out(state.Burst)
			local tilt = math.asin(index / #nova * 2 - 1)
			local size = 0.35 + index % 4 * 0.2
			put(part, center * turn(0, index * 2.4, 0) * turn(tilt, 0, 0) * cf(0, 0, -fly * (12 + index % 7 * 3)), vec(size * 0.6, size * 0.6, size * 5 * (1 - fly * 0.6)), if state.Burst <= 0 then 1 else late(state.Burst))
		end
	end
end

local LAYERS = { 2.4, 3.3, 3.9, 4.1, 4, 3.7, 3.2, 2.5, 1.7, 0.8 } -- Halbmesser von unten nach oben

-- Goldenes Riesenei: steigt auf, reisst leuchtend auf, die Schale fliegt davon
function Finales.Golden(add, put)
	local random = Random.new(5)
	local shell, core = {}, {}
	for layer, radius in LAYERS do
		local count = math.max(4, math.floor(radius * 3))
		for index = 0, count - 1 do
			table.insert(shell, {
				Part = add(if layer % 4 == 0 then rgb(255, 250, 224) elseif (index + layer) % 2 == 0 then rgb(255, 206, 64) else rgb(240, 176, 40)),
				Size = vec(2 * PI * radius / count + 0.16, 1.04, 0.7), Angle = (index + layer % 2 * 0.5) * 2 * PI / count,
				Radius = radius, Y = layer - 0.5, Loose = random:NextNumber(0.35, 1), Spin = random:NextNumber(-5, 5),
			})
		end
		for step = 0, 1 do
			table.insert(core, { Part = add(WHITE, true), Turn = step * PI / 4, Y = layer - 0.5, Wide = radius * 1.5 })
		end
	end
	return function(state)
		local crack, burst = state.Crack, state.Burst
		local sink = (1 - back(state.Rise)) * -11
		local pulse = 1 + math.sin(state.Time * 9) * 0.02 * (1 + crack)
		local gap = 1 - crack * crack * 0.34 -- schrumpfende Schalen geben leuchtende Fugen frei
		for _, tile in shell do
			local open = crack * crack * tile.Loose * 0.5
			put(tile.Part, cf(0, sink + tile.Y * pulse + burst * (tile.Y - 2.5) * 2.4 - burst * burst * 7, 0) * turn(0, tile.Angle, 0)
				* cf(0, 0, -(tile.Radius * pulse + open + burst * (10 + tile.Loose * 22))) * turn(open * 0.3 * tile.Spin / 5 + burst * tile.Spin, burst * tile.Spin, 0),
				vec(tile.Size.X * gap, tile.Size.Y * gap, 0.7), if state.Rise <= 0 then 1 else late(burst))
		end
		for _, item in core do
			put(item.Part, cf(0, sink + item.Y * pulse, 0) * turn(0, item.Turn, 0), vec(item.Wide, 1.02, item.Wide), if state.Rise <= 0 or burst > 0 then 1 else 0)
			item.Part.Color = state.Color:Lerp(WHITE, crack * 0.75)
		end
	end
end

return Finales
