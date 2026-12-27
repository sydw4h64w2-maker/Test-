--!strict
-- Baut den Fusions-Reaktor: fünf bunte Kapseln, Leitungen und in der Mitte ein schwebendes Energie-Ei in drei Ringen.
-- Ursprung ist die Mitte des Bodens, vorne ist -Z. Glas, Schrift und Funken kommen in server/FusionStand.luau dazu.
local Creature = require(script.Parent.Creature)
local Kit = require(script.Parent.ShapeKit)
local Sculpt = require(script.Parent.Sculpt)

local FusionBuilder = {}

type S = Sculpt.Sculpt

local vec, rgb, at = Vector3.new, Color3.fromRGB, CFrame.new
local rot, shade = Sculpt.Rot, Sculpt.Shade
local drum, beam = Kit.Drum, Kit.Beam

local INK, STEEL, VIOLET = rgb(30, 24, 58), rgb(66, 56, 112), rgb(112, 78, 214)
local GOLD, WHITE = rgb(255, 196, 48), rgb(255, 255, 255)
local CYAN, PINK = rgb(70, 236, 255), rgb(255, 80, 210)

FusionBuilder.Id = "FusionMachine"
FusionBuilder.Core = vec(0, 8.4, 0) -- Mitte des Energie-Eis
FusionBuilder.Board = at(0, 17.6, -4.4) * rot(8, 0, 0) -- Mitte des Schilds, leicht nach unten geneigt
FusionBuilder.Colors = { rgb(255, 72, 84), rgb(255, 156, 40), rgb(110, 236, 84), rgb(52, 170, 255), rgb(196, 92, 255) }

-- Kapseln im Bogen um die Mitte, hinten höher; jeweils der Boden, auf dem das Pet steht
local PODS: { CFrame } = {}
for index, info in { { -68, 7, 2.1 }, { -124, 7.3, 4 }, { 180, 7.3, 5.4 }, { 124, 7.3, 4 }, { 68, 7, 2.1 } } do
	local spot = rot(0, -info[1], 0) * vec(0, info[3], -info[2])
	PODS[index] = at(spot) * CFrame.Angles(0, math.atan2(spot.X, spot.Z) * (if index == 3 then 0 else 0.45), 0)
end
FusionBuilder.Pods = PODS
FusionBuilder.PodSize = vec(3.5, 4.6, 3.5) -- Glas

-- Ei aus gestapelten Achtecken
local function egg(v: S, center: CFrame, height: number, color: (t: number) -> Color3, neon: boolean)
	local steps = 9
	for index = 0, steps - 1 do
		local t = (index + 0.5) / steps
		local radius = math.sin(math.pi * t ^ 0.86) ^ 0.62 * height * 0.37
		drum(v, center * at(0, (t - 0.5) * height, 0), radius, height / steps * 1.03, color(t), neon)
	end
end

function FusionBuilder.Sculpt(): S
	local v = Sculpt.new()
	local core = FusionBuilder.Core

	-- Plattform in drei Stufen mit Leuchtkreisen, vorne eine Treppe
	drum(v, at(0, 0.35, 0), 10.2, 0.7, INK)
	drum(v, at(0, 0.8, 0), 9.4, 0.5, STEEL)
	drum(v, at(0, 1.1, 0), 8.8, 0.36, INK)
	for index = 0, 23 do
		local turn = rot(0, index * 15, 0)
		v:Box(vec(1.7, 0.2, 0.36), turn * at(0, 1.1, -9.05), if index % 2 == 0 then CYAN else PINK, true)
		if index % 3 == 0 then
			v:Box(vec(1.1, 0.8, 0.7), turn * at(0, 0.6, -9.9), GOLD)
			v:Box(vec(0.5, 0.86, 0.5), turn * at(0, 0.7, -10), shade(GOLD, 0.4))
		end
	end
	for index = 0, 15 do -- Bodenplatten rund um den Kern
		v:Box(vec(1.5, 0.12, 1.9), rot(0, index * 22.5, 0) * at(0, 1.32, -4.6), if index % 2 == 0 then STEEL else shade(STEEL, 0.14))
	end
	for step = 0, 1 do
		v:Put(6 - step * 0.7, 0.42 + step * 0.4, 1.1, 0, 0.21 + step * 0.2, -10.9 + step * 0.8, if step == 0 then VIOLET else shade(VIOLET, 0.2))
	end

	-- Sockel des Kerns mit vier Krallen
	Kit.Group(v, "Reactor")
	drum(v, at(0, 1.9, 0), 3.3, 1.3, INK)
	drum(v, at(0, 2.7, 0), 2.8, 0.5, GOLD)
	drum(v, at(0, 3.2, 0), 2.3, 0.7, STEEL)
	drum(v, at(0, 3.62, 0), 1.7, 0.26, CYAN, true)
	for claw = 0, 3 do
		local turn = rot(0, 45 + claw * 90, 0)
		local points = { vec(0, 2, -2.6), vec(0, 3.6, -5.2), vec(0, 5.4, -4.4), vec(0, 6.2, -3.1) }
		v:Path(points, 7, function(frame, t, index, length)
			local size = 1.15 - t * 0.6
			v:Box(vec(size, length * 1.25, size), turn * frame, if index % 2 == 0 then VIOLET else shade(VIOLET, -0.25))
			v:Box(vec(size * 0.4, length * 0.9, size * 1.16), turn * frame, GOLD)
		end)
		v:Spike(turn * at(0, 6, -3.15) * rot(-28, 0, 0), 1.7, 0.7, GOLD, CYAN, true)
	end

	-- Kapseln: Sockel, Leuchtkranz, Deckel mit Antenne und die Leitung zum Kern
	Kit.Group(v, "Pods")
	for index, pod in PODS do
		local color = FusionBuilder.Colors[index]
		local base = pod.Position.Y
		drum(v, pod * at(0, (1.2 - base) / 2, 0), 1.9, base - 1.2, INK)
		drum(v, pod * at(0, 1.5 - base, 0), 2.35, 0.7, STEEL)
		drum(v, pod * at(0, -0.36, 0), 2.35, 0.55, STEEL)
		drum(v, pod * at(0, -0.05, 0), 2, 0.2, color, true)
		for bolt = 0, 7 do
			v:Box(vec(0.46, 0.5, 0.4), pod * rot(0, bolt * 45 + 22, 0) * at(0, -0.36, -2.3), GOLD)
		end
		for bar = 0, 3 do -- schmale Streben neben dem Glas
			v:Box(vec(0.26, 4.8, 0.26), pod * rot(0, 45 + bar * 90, 0) * at(0, 2.3, -2.02), shade(STEEL, 0.25))
		end
		drum(v, pod * at(0, 4.85, 0), 2.2, 0.5, STEEL)
		drum(v, pod * at(0, 5.15, 0), 1.9, 0.24, color, true)
		drum(v, pod * at(0, 5.55, 0), 1.7, 0.7, INK)
		drum(v, pod * at(0, 6.1, 0), 1.05, 0.5, GOLD)
		local top = (pod * at(0, 6.3, 0)).Position
		local out = vec(top.X, 0, top.Z).Unit
		local high = top + vec(0, 3.6, 0)
		v:Path({ top, high + out * 0.8, core + vec(0, 8.4, 0) + out * 4.6, core + vec(0, 6.4, 0) + out * 1.6 }, 12, function(frame, _, part, length)
			v:Box(vec(0.62, length * 1.12, 0.62), frame, if part % 3 == 0 then GOLD else color, part % 3 ~= 0)
			if part % 3 == 0 then
				v:Box(vec(0.95, 0.36, 0.95), frame, GOLD)
			end
		end)
	end

	-- zwei Türme hinten tragen den Strahler über dem Kern
	Kit.Group(v, "Towers")
	for side = -1, 1, 2 do
		local foot = vec(side * 9, 0.4, 1.6)
		v:Box(vec(2.6, 1.6, 2.6), at(foot + vec(0, 0.6, 0)), INK)
		local points = { foot, vec(side * 11.6, 9, 2.4), vec(side * 9, 17, 1.6), vec(side * 2.2, 17.2, 0.4) }
		v:Path(points, 15, function(frame, t, index, length)
			local size = 1.9 - t * 0.6
			v:Box(vec(size, length * 1.16, size), frame, if index % 2 == 0 then STEEL else INK)
			v:Box(vec(size * 0.36, length * 1.05, size + 0.14), frame, if index % 2 == 0 then CYAN else PINK, true)
			if index % 3 == 0 then
				v:Box(vec(size + 0.42, 0.5, size + 0.42), frame, GOLD)
				-- Stacheln nach aussen
				v:Spike(at(frame.Position) * rot(0, 0, -side * 58), 2.5 - t, 0.85, VIOLET, GOLD)
			end
		end)
	end
	-- Strahler
	drum(v, at(0, 16.6, 0), 3.2, 1, INK)
	drum(v, at(0, 17.3, 0), 2.6, 0.6, GOLD)
	drum(v, at(0, 17.9, 0), 1.9, 0.8, STEEL)
	drum(v, at(0, 15.9, 0), 2.4, 0.5, STEEL)
	drum(v, at(0, 15.5, 0), 1.7, 0.4, PINK, true)
	drum(v, at(0, 15.1, 0), 1, 0.6, WHITE, true)
	v:Spike(at(0, 15, 0) * rot(180, 0, 0), 1.8, 0.9, GOLD, WHITE, true)
	-- Kristallkrone
	for index = 0, 6 do
		local lean = if index == 0 then 0 else 30
		v:Spike(rot(0, index * 60, 0) * at(0, 18.4, if index == 0 then 0 else -1.2) * rot(-lean, 0, 0), if index == 0 then 6.4 else 4.6, 1.7, if index % 2 == 0 then CYAN else PINK, WHITE, true)
	end

	-- Schild vor dem Strahler
	Kit.Group(v, "Board")
	local board = FusionBuilder.Board
	v:Box(vec(12.6, 3.7, 0.5), board, INK)
	for side = -1, 1, 2 do
		v:Box(vec(13.2, 0.45, 0.9), board * at(0, side * 1.95, 0), GOLD)
		v:Box(vec(0.45, 4.3, 0.9), board * at(side * 6.4, 0, 0), GOLD)
		for edge = -1, 1, 2 do
			v:Box(vec(1.1, 1.1, 1.1), board * at(side * 6.4, edge * 2, 0) * rot(0, 0, 45), if edge > 0 then PINK else CYAN, true)
		end
		beam(v, vec(side * 4, 17.4, -4.2), vec(side * 2.6, 17, 0), 0.6, STEEL)
	end

	-- bewegliche Teile: client/FusionMachine.luau dreht sie
	v:Group("Core", at(core))
	egg(v, at(core), 5.2, function(t)
		return if t < 0.22 then PINK elseif t < 0.4 then rgb(196, 110, 255) elseif t < 0.62 then rgb(120, 170, 255) else CYAN
	end, true)
	for index = 0, 5 do -- goldene Bänder
		v:Box(vec(0.42, 0.42, 0.42), at(core) * rot(0, index * 60, 0) * at(0, -0.3, -1.98) * rot(0, 0, 45), WHITE, true)
	end
	for ring, info in { { 3.1, CYAN, GOLD }, { 3.75, GOLD, PINK }, { 4.4, VIOLET, CYAN } } :: { { any } } do
		v:Group("Gyro" .. ring, at(core))
		local radius = info[1]
		for index = 0, 19 do
			local frame = at(core) * rot(0, index * 18, 0) * at(0, 0, -radius)
			v:Box(vec(radius * 0.335, 0.4, 0.34), frame, info[2], ring == 1)
			if index % 5 == 0 then
				v:Box(vec(0.8, 0.8, 0.8), frame * rot(0, 0, 45), info[3], true)
			end
		end
	end
	for side = -1, 1, 2 do -- Zahnräder vorn am Sockel
		local spot = at(side * 4.2, 2, -7.6) * rot(0, side * -14, 0)
		v:Group(if side < 0 then "GearL" else "GearR", spot)
		drum(v, spot * rot(90, 0, 0), 1.35, 0.5, GOLD)
		drum(v, spot * at(0, 0, -0.1) * rot(90, 0, 0), 0.7, 0.6, INK)
		drum(v, spot * at(0, 0, -0.16) * rot(90, 0, 0), 0.34, 0.64, CYAN, true)
		for tooth = 0, 7 do
			v:Box(vec(0.55, 0.6, 0.5), spot * rot(0, 0, tooth * 45) * at(0, 1.5, 0), shade(GOLD, -0.15))
		end
	end
	return v
end

function FusionBuilder.Build(): Model
	return Creature.Build(FusionBuilder.Id, FusionBuilder.Sculpt, 1, 900)
end

return FusionBuilder
