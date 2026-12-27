--!strict
-- Anfang der Schlupf-Animation, je Welt anders: was mit dem Ei passiert (Openings), wie die Umrisse
-- auftreten (Entrances), was danach einschlägt (Missiles), welches Zeichen aus Licht das Finale ankündigt (Omens),
-- welches Wetter herrscht (Weather) und wie die Kamera fliegt (Flights).
local Finales = require(script.Parent.RevealFinales)

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local WHITE = rgb(255, 255, 255)

-- Legt Teile an und gibt eine Funktion zurück: Fortschritt und Zeit -> Lage des Eis
type Opening = (add: Finales.Add, put: Finales.Put) -> (number, number) -> CFrame
type Missile = { Path: string, Shape: (put: (size: Vector3, at: CFrame, color: Color3, neon: boolean?) -> ()) -> () }

local function rattle(progress: number, time: number, strength: number): CFrame
	local tilt = math.sin(time * (14 + progress * 26)) * math.rad(3 + progress * 16) * strength
	return turn(0, 0, tilt) * cf(0, math.abs(tilt) * 0.5, 0)
end

local function list(add: Finales.Add, count: number, make: (number) -> (Color3, boolean?)): { BasePart }
	local parts = {}
	for index = 1, count do
		local color, neon = make(index)
		table.insert(parts, add(color, neon))
	end
	return parts
end

local Openings: { [string]: Opening } = {}

-- Ranken schlingen sich um das Ei und drücken zu
function Openings.Meadow(add, put)
	local vines = list(add, 72, function(index)
		return if index % 6 == 0 then rgb(255, 130, 180) else rgb(60, 160, 60):Lerp(rgb(140, 220, 80), index % 3 / 3), index % 6 == 0
	end)
	return function(progress, time)
		for index, part in vines do
			local vine, step = index % 4, index // 4
			local shown = math.clamp(progress * 1.5 * 18 - step, 0, 1)
			local radius = 2.5 - step * 0.07 - progress * 0.35 + math.sin(time * 9) * 0.06
			put(part, turn(0, vine * PI / 2 + step * 0.42, 0) * cf(0, step * 0.21, -radius) * turn(0, 0, 0.3), vec(1.2, 0.36, 0.42) * math.max(shown, 0.05), if shown <= 0 then 1 else 0)
		end
		return rattle(progress, time, 0.6)
	end
end

-- Der Wind hebt das Ei an und wirbelt es herum
function Openings.Sakura(add, put)
	local petals = list(add, 60, function(index)
		return if index % 2 == 0 then rgb(255, 150, 200) else rgb(255, 220, 236), index % 5 == 0
	end)
	return function(progress, time)
		for index, part in petals do
			local share = index / 60
			put(part, turn(0, index * 2.4 + time * (4 + progress * 9), 0) * cf(0, share * 5.5, -(2 + share * 2.4)) * turn(time * 4 + index, index, 0), vec(0.5, 0.12, 0.65), 1 - math.min(1, progress * 4))
		end
		return cf(0, progress * 1.8 + math.sin(time * 5) * 0.2, 0) * turn(math.sin(time * 6) * 0.2, progress * progress * 34, math.sin(time * 7) * 0.25)
	end
end

-- Treibsand verschluckt das Ei, dann schleudert eine Säule es hoch
function Openings.Desert(add, put)
	local sand = list(add, 12, function(index)
		return if index % 2 == 0 then rgb(236, 196, 116) else rgb(214, 168, 90)
	end)
	local grains = list(add, 40, function()
		return rgb(255, 224, 140), true
	end)
	return function(progress, time)
		local down = math.sin(math.clamp(progress / 0.55, 0, 1) * PI / 2) * 2.6
		local up = math.clamp((progress - 0.62) / 0.3, 0, 1)
		local height = if up > 0 then -2.6 + (1 - (1 - up) ^ 3) * 4.6 else -down
		for index, part in sand do
			local layer = (index - 1) // 4
			local pillar = math.max(0.3, (height + 0.4) * (if layer == 2 then 1 else 0))
			put(part, cf(0, if layer == 2 then pillar / 2 else 0.1 + layer * 0.2, 0) * turn(0, index * PI / 4 + time * (2 - layer), 0),
				if layer == 2 then vec(2.8, pillar, 1.2) else vec(8 - layer * 2.4, 0.3, 3.3 - layer) * math.min(1, progress * 5), 0)
		end
		for index, part in grains do
			local along = (time * 1.4 + index * 0.21) % 1
			put(part, turn(0, index * 2.4 + along * 3, 0) * cf(0, 0.3 + up * along * 6, -4.4 * (1 - along)), vec(0.22, 0.22, 0.22), 0)
		end
		return cf(0, height, 0) * rattle(progress, time, 0.7) * turn(0, up * 9, 0)
	end
end

-- Das Ei hüpft auf einem Wackelpudding, jedes Mal höher
function Openings.Candy(add, put)
	local jelly = list(add, 8, function(index)
		return if index <= 4 then rgb(255, 90, 160) else rgb(255, 150, 200)
	end)
	local drops = list(add, 30, function(index)
		return ({ rgb(255, 230, 90), rgb(110, 220, 255), rgb(170, 255, 130) })[index % 3 + 1], true
	end)
	return function(progress, time)
		local beat = progress * 4 % 1
		local height = math.sin(beat * PI) * (0.8 + progress * 4)
		local squash = math.max(0, 1 - math.sin(beat * PI) * 2.4)
		for index, part in jelly do
			local layer = (index - 1) // 4
			put(part, cf(0, (0.35 + layer * 0.7) * (1 - squash * 0.4), 0) * turn(0, index * PI / 4, 0), vec((5 - layer) * (1 + squash * 0.25), 0.75 * (1 - squash * 0.4), (2.1 - layer * 0.4) * (1 + squash * 0.25)), 0.15)
		end
		for index, part in drops do
			put(part, turn(0, index * 2.4, 0) * cf(0, 1.2 + math.sin(beat * PI) * (1 + index % 4), -(2 + beat * 4)), vec(0.35, 0.35, 0.35), beat)
		end
		local flip = if progress > 0.5 then progress * 8 * PI else 0 -- die letzten zwei Sprünge mit Salto
		return cf(0, 1.3 * (1 - squash * 0.4) + height + 1.8, 0) * turn(flip, 0, 0) * cf(0, -1.8, 0)
	end
end

-- Eis friert das Ei ein, dann springt der Block
function Openings.Snow(add, put)
	local ice = list(add, 18, function(index)
		return rgb(120, 214, 255):Lerp(WHITE, index % 3 * 0.25)
	end)
	local flakes = list(add, 36, function()
		return WHITE, true
	end)
	return function(progress, time)
		local jump = math.max(0, progress - 0.6) * 2.5
		for index, part in ice do
			local layer, corner = (index - 1) // 6, index % 6
			local shown = math.clamp(progress * 6 - layer * 1.1, 0, 1)
			put(part, turn(0, corner * PI / 3 + layer * 0.3, 0) * cf(math.sin(time * 50 + index) * jump * 0.08, 0.7 + layer * 1.35, -(1.6 - layer * 0.12 + jump * 0.35)) * turn(0.1, 0, 0), vec(2, 1.5 * shown, 0.8), if shown <= 0 then 1 else 0.3)
		end
		for index, part in flakes do
			local along = (time * 0.8 + index * 0.27) % 1
			put(part, turn(0, index * 2.4 + along * 2, 0) * cf(0, 5 - along * 5, -6 + along * 4), vec(0.24, 0.24, 0.24), 0)
		end
		return if progress > 0.6 then rattle(progress, time, 0.5) else turn(0, 0, math.sin(time * 40) * 0.02)
	end
end

-- Eine Luftblase trägt das Ei, bis sie platzt
function Openings.Reef(add, put)
	local skin = list(add, 20, function()
		return rgb(150, 240, 255)
	end)
	local bubbles = list(add, 40, function(index)
		return if index % 3 == 0 then WHITE else rgb(120, 230, 255), true
	end)
	return function(progress, time)
		local lift = math.sin(math.min(1, progress * 1.3) * PI / 2) * 1.5
		local grown = math.min(1, progress * 4) * (1 + math.sin(time * 6) * 0.05 + progress * 0.2)
		for index, part in skin do
			local layer = (index - 1) // 4
			local radius = ({ 1.5, 2.4, 2.8, 2.4, 1.5 })[layer + 1] * grown
			put(part, cf(0, 1.7 + lift + (layer - 2) * 1.05 * grown, 0) * turn(0, index * PI / 4, 0), vec(radius * 2, 1.05 * grown, radius * 0.83), 0.8)
		end
		for index, part in bubbles do
			local along = (time * (0.6 + index % 3 * 0.2) + index * 0.31) % 1
			local size = 0.2 + index % 4 * 0.12
			put(part, turn(0, index * 2.4 + math.sin(time + index) * 0.3, 0) * cf(0, along * 8, -(3 + index % 4)), vec(size, size, size), 0.2 + along * 0.8)
		end
		return cf(0, lift + math.sin(time * 4) * 0.25, 0) * turn(math.sin(time * 3) * 0.3, time, progress * math.sin(time * 9) * 0.5)
	end
end

-- Das Ei kocht in einem Lavasee und springt wie im Topf
function Openings.Volcano(add, put)
	local pool = list(add, 8, function(index)
		return if index <= 4 then rgb(255, 80, 16) else rgb(255, 170, 40), true
	end)
	local blobs = list(add, 34, function(index)
		return if index % 2 == 0 then rgb(255, 120, 20) else rgb(255, 210, 70), true
	end)
	return function(progress, time)
		for index, part in pool do
			local layer = (index - 1) // 4
			local radius = (4.8 - layer * 1.5) * math.min(1, progress * 3) + math.sin(time * 5 + layer) * 0.15
			put(part, cf(0, 0.08 + layer * 0.1, 0) * turn(0, index * PI / 4 + time * 0.3, 0), vec(radius * 2, 0.25, radius * 0.83), 0)
		end
		for index, part in blobs do
			local along = (time * 1.6 + index * 0.37) % 1
			local size = (0.25 + index % 4 * 0.14) * (0.5 + progress)
			put(part, turn(0, index * 2.4, 0) * cf(0, math.sin(along * PI) * (1.5 + progress * 4), -(1.6 + index % 5 * 0.5 + along)), vec(size, size, size), along * along)
		end
		return cf(0, math.abs(math.sin(time * 9)) * progress * 1.1, 0) * rattle(progress, time, 1.5)
	end
end

-- Ein Hexenring aus Pilzen wächst und pulsiert, das Ei tanzt im Takt
function Openings.Mushroom(add, put)
	local stems = list(add, 9, function()
		return rgb(230, 220, 206)
	end)
	local caps = list(add, 9, function(index)
		return ({ rgb(200, 70, 220), rgb(60, 210, 200), rgb(240, 80, 130) })[index % 3 + 1]
	end)
	local tops = list(add, 9, function()
		return rgb(150, 255, 220), true
	end)
	local spores = list(add, 40, function(index)
		return if index % 2 == 0 then rgb(120, 255, 210) else rgb(220, 140, 255), true
	end)
	return function(progress, time)
		local beat = math.abs(math.sin(time * (5 + progress * 7)))
		for index = 1, 9 do
			local shown = math.clamp(progress * 13 - index, 0, 1)
			local height = (1.4 + index % 3 * 0.5) * shown * (0.85 + beat * 0.3)
			local at = turn(0, index * 2 * PI / 9, 0) * cf(0, 0, -4)
			put(stems[index], at * cf(0, height / 2, 0), vec(0.5, height, 0.5), if shown <= 0 then 1 else 0)
			put(caps[index], at * cf(0, height + 0.2, 0), vec(1.9, 0.6, 1.9) * (0.8 + beat * 0.4) * math.max(shown, 0.05), if shown <= 0 then 1 else 0)
			put(tops[index], at * cf(0, height + 0.6, 0), vec(1, 0.4, 1) * (0.8 + beat * 0.4) * math.max(shown, 0.05), if shown <= 0 then 1 else 0)
		end
		for index, part in spores do
			local along = (time * 0.7 + index * 0.29) % 1
			put(part, turn(0, index * 2.4 + along * 2, 0) * cf(0, 1.5 + along * 5, -4 + along * 3), vec(0.2, 0.2, 0.2), along)
		end
		return cf(0, beat * progress * 1.2, 0) * turn(0, math.sin(time * 5) * 0.8, math.sin(time * (5 + progress * 7)) * 0.35)
	end
end

-- Kristalle wachsen aus der Schale und sprengen sie
function Openings.Crystal(add, put)
	local tones = { rgb(190, 130, 255), rgb(255, 140, 230), rgb(130, 150, 255) }
	local gems, tips = list(add, 18, function(index)
		return tones[index % 3 + 1]
	end), list(add, 18, function()
		return WHITE, true
	end)
	return function(progress, time)
		local pose = rattle(progress, time, 0.7) * turn(0, progress * 2, 0)
		for index = 1, 18 do
			local shown = math.clamp(progress * 21 - index, 0, 1)
			local length = shown * (1.4 + index % 4 * 0.5) * (0.7 + progress * 0.7)
			local at = pose * cf(0, 1.8, 0) * turn(0, index * 2.4, 0) * turn((index % 5 - 1.5) * 0.4, 0, 0)
			put(gems[index], at * cf(0, 0, -1 - length / 2), vec(0.6, 0.6, length), if shown <= 0 then 1 else 0)
			put(tips[index], at * cf(0, 0, -1.1 - length), vec(0.34, 0.34, 0.5), if shown <= 0 then 1 else 0)
		end
		return pose
	end
end

-- Schwerelos: das Ei taumelt, Asteroiden kreisen immer enger
function Openings.Cosmos(add, put)
	local rocks = list(add, 26, function(index)
		return if index % 4 == 0 then rgb(255, 210, 100) else rgb(90, 74, 130):Lerp(rgb(60, 46, 90), index % 3 / 3), index % 4 == 0
	end)
	local trail = list(add, 36, function(index)
		return ({ rgb(255, 130, 230), rgb(120, 220, 255), rgb(255, 230, 140) })[index % 3 + 1], true
	end)
	return function(progress, time)
		local lift = progress * 2.4
		for index, part in rocks do
			local size = 0.4 + index % 4 * 0.25
			put(part, cf(0, 1.8 + lift + math.sin(index) * 1.6, 0) * turn(math.sin(index * 3) * 0.5, index * 2.4 + time * (2 + progress * 7), 0) * cf(0, 0, -(6 - progress * 3.2 + index % 3 * 0.4)) * turn(time * 2, index, time), vec(size, size, size * 0.8), 0)
		end
		for index, part in trail do
			put(part, cf(0, 1.8 + lift, 0) * turn(0.5, index * PI / 18 + time * 5, 0.3) * cf(0, 0, -3.4 + progress), vec(0.5, 0.1, 0.16), 1 - math.min(1, progress * 3))
		end
		return cf(0, lift, 0) * cf(0, 1.8, 0) * turn(time * 1.7 * progress, time * 1.3, time * 1.1 * progress) * cf(0, -1.8, 0)
	end
end

-- Goldregen: Münzen prasseln herab und türmen sich um das Ei
function Openings.Golden(add, put)
	local coins = list(add, 90, function(index)
		return if index % 3 == 0 then rgb(255, 240, 150) else rgb(255, 200, 50), index % 3 == 0
	end)
	return function(progress, time)
		for index, part in coins do
			local fall = math.clamp(progress * 1.6 - index / 90, 0, 0.35) / 0.35
			local ground = 0.15 + index % 6 * 0.22
			local radius = 1.7 + index % 7 * 0.42
			put(part, turn(0, index * 2.4, 0) * cf(0, ground + (1 - fall * fall) * 13, -radius) * turn(time * 9 * (1 - fall) + 0.2, index, 0), vec(0.7, 0.16, 0.7), if fall <= 0 then 1 else 0)
		end
		return cf(0, progress * progress * 1.4, 0) * turn(0, progress * progress * 16, 0) * rattle(progress, time, 0.5)
	end
end

local function pop(age: number): number
	return (1 - age) ^ 3
end

-- Auftritt eines Umrisses. age 0: neu, 1: steht
local Entrances: { [string]: (age: number, time: number) -> CFrame } = {
	Meadow = function(age) -- wächst aus dem Boden
		return cf(0, -5 * pop(age), 0)
	end,
	Sakura = function(age) -- weht im Bogen herein
		return turn(0, pop(age) * 3, 0) * cf(pop(age) * 5, pop(age) * 2, 0)
	end,
	Desert = function(age) -- dreht sich aus dem Sand
		return cf(0, -4 * pop(age), 0) * turn(0, pop(age) * 9, 0)
	end,
	Candy = function(age) -- plumpst von oben und federt
		return cf(0, pop(age) * 4 + math.abs(math.sin(age * PI * 2)) * (1 - age) * 1.2, 0)
	end,
	Snow = function(age) -- schlittert von der Seite
		return cf(-6 * pop(age), 0, 0) * turn(0, 0, -0.5 * pop(age))
	end,
	Reef = function(age, time) -- schwimmt heran
		return cf(math.sin(time * 3) * 0.3, 0.5 + math.sin(time * 4) * 0.3, 9 * pop(age)) * turn(0, math.sin(time * 5) * 0.3, 0)
	end,
	Volcano = function(age, time) -- kracht herab, alles bebt
		return cf(math.sin(time * 60) * 0.12 * (1 - age), pop(age) * 4, 0)
	end,
	Mushroom = function(age, time) -- schunkelt
		return cf(0, math.abs(math.sin(time * 9)) * 0.5, 0) * turn(0, pop(age) * 2, math.sin(time * 9) * 0.16)
	end,
	Crystal = function(age) -- dreht wie ein Juwel
		return cf(0, 0.6 * (1 - pop(age)), 0) * turn(0, pop(age) * 12, 0)
	end,
	Cosmos = function(age, time) -- schwebt kopfüber heran
		return cf(0, 0.4 + pop(age) * 2 + math.sin(time * 3) * 0.2, 0) * cf(0, 1.5, 0) * turn(0, 0, pop(age) * PI) * cf(0, -1.5, 0)
	end,
	Golden = function(age) -- Münzwurf
		return cf(0, math.sin(age * PI) * 2, 0) * turn(0, pop(age) * 18, 0)
	end,
}

-- Was einschlägt. Path: Top von oben, Side schräg aus der Ferne, Spiral kreisend, Below aus dem Boden
local Missiles: { [string]: Missile } = {
	Meadow = { Path = "Spiral", Shape = function(put)
		put(vec(1.5, 2, 1.5), cf(), rgb(190, 130, 60))
		put(vec(1.1, 2.4, 1.1), cf(), rgb(255, 236, 120), true)
		for side = -1, 1, 2 do
			put(vec(2.6, 0.2, 1.2), cf(side * 1.5, 1.6, 0) * turn(0, 0, side * 0.4), rgb(120, 230, 80), true)
		end
	end },
	Sakura = { Path = "Spiral", Shape = function(put)
		for index = 0, 4 do
			put(vec(1.4, 0.3, 2.2), turn(0, index * PI / 2.5, 0) * cf(0, 0, -1.4) * turn(0.3, 0, 0), rgb(255, 160, 205), true)
		end
		put(vec(1, 0.7, 1), cf(), rgb(255, 235, 150), true)
	end },
	Desert = { Path = "Top", Shape = function(put)
		put(vec(2.6, 2.6, 1), cf(), rgb(255, 210, 70), true)
		put(vec(2.6, 2.6, 0.9), turn(0, 0, PI / 4), rgb(255, 180, 40), true)
		for index = 0, 7 do
			put(vec(0.5, 1.6, 0.5), turn(0, 0, index * PI / 4) * cf(0, 2.9, 0), rgb(255, 240, 160), true)
		end
	end },
	Candy = { Path = "Side", Shape = function(put)
		put(vec(2.4, 2.4, 2.4), cf(), rgb(255, 70, 130), true)
		put(vec(2.5, 0.6, 2.5), cf(), WHITE, true)
		for side = -1, 1, 2 do
			put(vec(1.3, 1.8, 0.4), cf(side * 1.9, 0, 0) * turn(0, 0, side * 0.3), rgb(255, 170, 210), true)
		end
	end },
	Snow = { Path = "Side", Shape = function(put)
		for index = 0, 2 do
			put(vec(3, 3, 3), turn(index * 0.8, index * 0.5, 0), rgb(230, 246, 255), index == 1)
		end
	end },
	Reef = { Path = "Below", Shape = function(put)
		for index = 0, 3 do
			put(vec(2.4 - index * 0.4, 5, 2.4 - index * 0.4), cf(0, -index * 2.4, 0) * turn(0, index * 0.7, 0), if index % 2 == 0 then rgb(90, 220, 255) else rgb(210, 250, 255), true)
		end
	end },
	Volcano = { Path = "Side", Shape = function(put)
		put(vec(2.6, 2.6, 2.6), turn(0.5, 0.5, 0), rgb(70, 48, 50))
		put(vec(2.2, 2.9, 2.2), turn(0.2, 0.9, 0.4), rgb(255, 110, 24), true)
		for index = 1, 5 do -- Schweif gegen die Flugrichtung
			put(vec(2.3 - index * 0.35, 2.3 - index * 0.35, 2.2), cf(vec(-26, 22, 14).Unit * index * 1.9) * turn(index, index, 0), rgb(255, 210 - index * 28, 60), true)
		end
	end },
	Mushroom = { Path = "Below", Shape = function(put)
		put(vec(2.6, 2.6, 2.6), cf(), rgb(190, 90, 230), true)
		for index = 0, 5 do
			put(vec(0.7, 0.7, 3.2), turn(index * 0.9, index * 1.3, 0), rgb(130, 255, 215), true)
		end
	end },
	Crystal = { Path = "Top", Shape = function(put)
		put(vec(2.2, 1, 2.2), cf(0, 0.8, 0) * turn(0, PI / 4, 0), rgb(255, 170, 240), true)
		put(vec(1.7, 1.4, 1.7), cf(0, -0.2, 0) * turn(0, PI / 4, 0), rgb(190, 130, 255), true)
		put(vec(0.9, 1.4, 0.9), cf(0, -1.5, 0) * turn(0, PI / 4, 0), WHITE, true)
	end },
	Cosmos = { Path = "Side", Shape = function(put)
		put(vec(2, 2, 2), turn(0.6, 0.6, 0), WHITE, true)
		for index = 1, 9 do
			put(vec(1.7 - index * 0.15, 1.7 - index * 0.15, 2.4), cf(vec(-26, 22, 14).Unit * index * 2.1) * turn(0, index, index), ({ rgb(130, 220, 255), rgb(200, 130, 255), rgb(255, 140, 220) })[index % 3 + 1], true)
		end
	end },
	Golden = { Path = "Top", Shape = function(put)
		for index = 0, 3 do
			put(vec(3.6, 1.5, 0.5), turn(0, 0, index * PI / 4), rgb(255, 204, 56), true)
		end
		put(vec(0.7, 2, 0.7), cf(), rgb(255, 246, 190), true)
	end },
}

-- Kreisring aus Balken: Stück `index` von `count`
local function arc(index: number, count: number, radius: number, y: number, spin: number): (CFrame, number)
	return turn(0, index / count * 2 * PI + spin, 0) * cf(0, y, -radius), 2 * PI * radius / count
end

local RAINBOW = { rgb(255, 80, 100), rgb(255, 210, 70), rgb(90, 230, 130), rgb(90, 180, 255) }

-- 64 Leuchtteile (index 0 bis 63), power 0 bis 1 lässt das Zeichen wachsen
local Omens: { [string]: (index: number, power: number, time: number) -> (CFrame, Vector3, Color3?) } = {
	Meadow = function(index, power, time) -- vier Lichtranken winden sich in den Himmel
		local step = index // 4
		local shown = math.clamp(power * 17 - step, 0, 1)
		return turn(0, index % 4 * PI / 2 + step * 0.34 + time * 1.5, 0) * cf(0, step * 1.5, -5.6 - math.sin(step * 0.5 + time * 3) * 0.7) * turn(0, 0, 0.6), vec(2.4, 1, 1) * shown
	end,
	Sakura = function(index, power, time) -- acht Torii-Tore wachsen um die Bühne, die Kamera blickt durch eines hindurch
		local gate, piece = index // 8, index % 8
		local height = 9 * math.clamp(power * 2 - gate * 0.12, 0, 1)
		local at = turn(0, gate * PI / 4 - 0.25 + math.sin(time) * 0.04, 0) * cf(0, -0.6, -13)
		if piece == 0 then
			return at * cf(0, height / 2, 0), vec(10, height, 0.7 * math.min(1, height))
		end
		return at * cf((piece - 4) * 1.1, height * 0.4 + math.sin(time * 5 + index) * 1.4, 0) * turn(time * 3, index, 0), vec(0.4, 0.08, 0.5) * power
	end,
	Desert = function(index, power, time) -- eine Sonne steht über der Pyramide
		local center = cf(0, 17, 4)
		if index < 32 then
			local long = if index % 2 == 0 then 4.5 + math.sin(time * 8) else 2.4
			return center * turn(0, 0, index * PI / 16 + time * 0.6) * cf(0, 4.4 + long / 2, 0), vec(0.6, long, 0.4) * power
		elseif index < 48 then
			return center * turn(0, 0, index * PI / 16 - time * 0.6), vec(7.4 * power, 1.5 * power, 0.6)
		end
		return turn(0, index * PI / 8, 0) * cf(0, 8 * power, -7.4), vec(0.25, 16 * power, 0.25) -- Strahlen fallen herab
	end,
	Candy = function(index, power) -- vier Regenbögen wachsen über die Bühne
		local band, step = index % 4, index // 4
		local shown = math.clamp(power * 17 - step, 0, 1)
		local radius = 17 - band * 1.1
		return cf(0, 0, 8) * turn(0, 0, PI / 2 - (step + 0.5) * PI / 16) * cf(0, radius, 0), vec(radius * PI / 16 + 0.2, 1.1, 1.1) * shown, RAINBOW[band + 1]
	end,
	Snow = function(index, power, time) -- Polarlichter wehen als Vorhang herum
		local at, wide = arc(index, 64, 23 + math.sin(index * 0.6 + time * 2) * 2.4, 9 + math.sin(index * 0.4 - time * 2) * 2, time * 0.15)
		return at, vec(wide * 1.04, (7 + math.sin(index * 0.9 + time * 3) * 3) * power, 0.3), rgb(90, 255, 200):Lerp(rgb(150, 130, 255), 0.5 + math.sin(index * 0.3 + time) * 0.5)
	end,
	Reef = function(index, power, time) -- ein Strudel öffnet sich nach oben
		local level = index // 8
		local radius = (6 + level * 1.7) * (0.3 + power * 0.7)
		local at, wide = arc(index % 8, 8, radius, level * 2.2 * power, time * (4 - level * 0.35) + level * 0.5)
		return at * turn(0.4, 0, 0.12), vec(wide * 0.8, 0.22, 0.5 + index % 3 * 0.3) * math.min(1, power * 3), rgb(50, 190, 255):Lerp(rgb(190, 255, 250), index % 4 / 3)
	end,
	Volcano = function(index, power, time) -- Lavafontänen schiessen rund um den Berg hoch
		local jet, piece = index % 8, index // 8
		local push = math.max(0.12, math.sin(time * 4 + jet * 1.9)) * power
		local wide = (2 - piece * 0.2) * power
		return turn(0, jet * PI / 4 + 0.35, 0) * cf(0, (piece + 0.5) * 2 * push, -11) * turn(0, time * 3 + piece, 0), vec(wide, 2.1 * push, wide), rgb(255, 90, 20):Lerp(rgb(255, 230, 110), piece / 7)
	end,
	Mushroom = function(index, power, time) -- Schallringe sinken pulsierend über den Pilz
		local phase = (index // 16 / 4 + time * 0.5) % 1
		local at, wide = arc(index % 16, 16, 5 + phase * 9, 14 * (1 - phase) + 0.4, index // 16 * 0.4)
		return at, vec(wide + 0.2, 0.5, 0.5) * power * math.min(1, phase * 5, (1 - phase) * 5)
	end,
	Crystal = function(index, power, time) -- Lichtlinien spannen ein Sternen-Netz auf
		local level, step = index // 16, index % 16
		local radius, y = 15 - math.abs(level - 1.5) * 2.5, 1 + level * 4.6
		local spin = time * (if level % 2 == 0 then 0.6 else -0.6)
		local from = turn(0, step * PI / 8 + spin, 0) * vec(0, y, -radius)
		local to = turn(0, (step + 6) * PI / 8 + spin, 0) * vec(0, y, -radius)
		local goal = from:Lerp(to, math.max(0.01, power))
		return CFrame.lookAt((from + goal) / 2, goal), vec(0.22, 0.22, (goal - from).Magnitude)
	end,
	Cosmos = function(index, power, time) -- eine Galaxie dreht sich um das Schwarze Loch
		local arm, step = index % 4, index // 4
		local radius = (7 + step * 1.15) * (0.4 + power * 0.6)
		return cf(0, 5.4, 0) * turn(0.32, 0, 0.14) * turn(0, arm * PI / 2 + step * 0.17 - time * 1.4, 0) * cf(0, math.sin(step + time * 3) * 0.3, -radius), vec(2.6, 0.3, 1.3 - step * 0.05) * power,
			({ rgb(255, 130, 220), rgb(120, 210, 255), rgb(255, 225, 130), rgb(170, 130, 255) })[arm + 1]
	end,
	Golden = function(index, power, time) -- goldene Lichtsäule, Barren kreisen daran empor
		if index < 2 then
			local wide = (6 + math.sin(time * 30) * 0.3) * power * (1 - index * 0.5)
			return cf(0, 38, 4), vec(wide, 62, wide), if index == 1 then WHITE else rgb(255, 214, 90)
		end
		return turn(0, index * 0.7 + time * 2, 0) * cf(0, (index * 0.5 + time * 6) % 30, -7), vec(1.5, 0.6, 0.7) * power, rgb(255, 200, 50)
	end,
}
-- Zeichenteile, die fein gebaut sind (ShowBuilder.Skins) statt nur zu leuchten
local OmenSkins: { [string]: (index: number) -> string? } = {
	Meadow = function()
		return "Twig"
	end,
	Sakura = function(index)
		return if index % 8 == 0 then "Torii" else nil
	end,
}

-- Hier schlagen zusätzlich Blitze ein
local Stormy = { Volcano = true, Crystal = true, Cosmos = true, Golden = true }

type Air = { Colors: { Color3 }, Size: Vector3, Speed: number, Sway: number } -- Speed über 0: steigt auf
local Weather: { [string]: Air } = {
	Meadow = { Colors = { rgb(255, 250, 170), rgb(190, 255, 120) }, Size = vec(0.22, 0.22, 0.22), Speed = 1.2, Sway = 2 },
	Sakura = { Colors = { rgb(255, 170, 210), rgb(255, 224, 238) }, Size = vec(0.5, 0.1, 0.6), Speed = -4, Sway = 3 },
	Desert = { Colors = { rgb(255, 220, 140), rgb(240, 180, 90) }, Size = vec(1.3, 0.1, 0.1), Speed = 0.6, Sway = 9 },
	Candy = { Colors = { rgb(255, 110, 170), rgb(110, 220, 255), rgb(255, 230, 100) }, Size = vec(0.2, 0.7, 0.2), Speed = -7, Sway = 0.5 },
	Snow = { Colors = { WHITE, rgb(210, 240, 255) }, Size = vec(0.35, 0.35, 0.35), Speed = -5, Sway = 1.5 },
	Reef = { Colors = { rgb(150, 240, 255), WHITE }, Size = vec(0.45, 0.45, 0.45), Speed = 5, Sway = 1 },
	Volcano = { Colors = { rgb(255, 130, 30), rgb(255, 70, 20) }, Size = vec(0.3, 0.3, 0.3), Speed = 7, Sway = 2 },
	Mushroom = { Colors = { rgb(120, 255, 210), rgb(220, 130, 255) }, Size = vec(0.3, 0.3, 0.3), Speed = 2, Sway = 3 },
	Crystal = { Colors = { rgb(230, 180, 255), rgb(255, 170, 240) }, Size = vec(0.2, 0.7, 0.2), Speed = 1.5, Sway = 0.5 },
	Cosmos = { Colors = { rgb(255, 230, 150), rgb(130, 220, 255) }, Size = vec(0.12, 2.4, 0.12), Speed = -16, Sway = 0 },
	Golden = { Colors = { rgb(255, 214, 80), rgb(255, 246, 190) }, Size = vec(0.4, 0.1, 0.4), Speed = -6, Sway = 1 },
}

-- Kamerafahrt beim Finale: so weit dreht sie sich um die Bühne, so hoch steigt sie dabei
local Flights: { [string]: { Turn: number, Climb: number } } = {
	Meadow = { Turn = 0, Climb = -3 }, Sakura = { Turn = 2 * PI, Climb = 10 }, Desert = { Turn = 0, Climb = 14 }, Candy = { Turn = 0, Climb = 3 },
	Snow = { Turn = -2 * PI, Climb = 9 }, Reef = { Turn = 0, Climb = 6 }, Volcano = { Turn = 0, Climb = 12 }, Mushroom = { Turn = 2 * PI, Climb = 13 },
	Crystal = { Turn = -2 * PI, Climb = 12 }, Cosmos = { Turn = 4 * PI, Climb = 15 }, Golden = { Turn = 2 * PI, Climb = 12 },
}

return { Openings = Openings, Entrances = Entrances, Missiles = Missiles, Omens = Omens, OmenSkins = OmenSkins, Stormy = Stormy, Weather = Weather, Flights = Flights }
