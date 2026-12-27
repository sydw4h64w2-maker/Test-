--!strict
-- Wege der Pets im Gehege. Alles folgt aus Serverzeit und Startwert: Jeder Spieler sieht ein Pet
-- an derselben Stelle, ohne dass der Server Positionen verschicken muss.
-- Koordinaten: X quer zum Eingang, Z in das Gehege hinein (wie Config.Map.PlotCFrame).
local Config = require(script.Parent.Config)
local Creature = require(script.Parent.Builders.Creature)
local PenBuilder = require(script.Parent.Builders.PenBuilder)

local PetPath = {}

PetPath.Floor = 0.8 -- Standhöhe über dem Boden der Insel

local HEADROOM = 5 -- was höher hängt, stört kein Pet
local ENTRANCE = 3 -- so tief bleibt der Eingang frei
local SQRT2 = math.sqrt(2)

type Area = { Cells: { number }, Inside: { [number]: boolean } }
type Grid = { Size: number, Half: number, Room: { number }, Areas: { [number]: Area } }
export type Walk = { Level: number, Radius: number, Seed: number, X: number, Z: number, Since: number, Speed: number }
export type Leg = { Index: number, Points: { Vector3 }, Length: number, Duration: number }
export type State = { Position: Vector3, Direction: Vector3, Pace: number, Rest: number, Leg: number }

local grids: { [number]: Grid } = {}

-- Room[Zelle] = Abstand der Zellmitte zum nächsten Hindernis in Studs
local function grid(level: number): Grid
	if grids[level] then
		return grids[level]
	end
	local entry = Config.Pen[level]
	local size, half = entry.Size, entry.Size / 2
	local room = table.create(size * size, math.huge)
	local function block(low: Vector3, high: Vector3)
		for z = math.max(0, math.floor(low.Z)), math.min(size - 1, math.ceil(high.Z) - 1) do
			for x = math.max(0, math.floor(low.X + half)), math.min(size - 1, math.ceil(high.X + half) - 1) do
				room[z * size + x + 1] = 0
			end
		end
	end
	for _, group in PenBuilder.Sculpt(level).Groups do
		if group.Name ~= "Slots" and not group.Name:match("^Orbit") then
			for _, piece in group.Pieces do
				local low, high = Creature.Bounds({ piece })
				if low.Y < HEADROOM and high.Y > 1.3 then
					block(low, high)
				end
			end
		end
	end
	for _, solid in PenBuilder.Info(level).Solids do
		block(Creature.Bounds({ solid } :: any))
	end
	block(Vector3.new(-half, 0, 0), Vector3.new(half, 0, ENTRANCE))
	-- Abstände in zwei Durchgängen über das Raster verteilen
	local function relax(x: number, z: number, dx: number, dz: number, cost: number)
		local nx, nz, cell = x + dx, z + dz, z * size + x + 1
		local other = if nx < 0 or nz < 0 or nx >= size or nz >= size then 0 else room[nz * size + nx + 1]
		room[cell] = math.min(room[cell], other + cost)
	end
	for z = 0, size - 1 do
		for x = 0, size - 1 do
			relax(x, z, -1, 0, 1)
			relax(x, z, 0, -1, 1)
			relax(x, z, -1, -1, SQRT2)
			relax(x, z, 1, -1, SQRT2)
		end
	end
	for z = size - 1, 0, -1 do
		for x = size - 1, 0, -1 do
			relax(x, z, 1, 0, 1)
			relax(x, z, 0, 1, 1)
			relax(x, z, 1, 1, SQRT2)
			relax(x, z, -1, 1, SQRT2)
		end
	end
	grids[level] = { Size = size, Half = half, Room = room, Areas = {} }
	return grids[level]
end

local function cellAt(map: Grid, x: number, z: number): number?
	local cx, cz = math.floor(x + map.Half), math.floor(z)
	if cx >= 0 and cz >= 0 and cx < map.Size and cz < map.Size then
		return cz * map.Size + cx + 1
	end
	return nil
end

local function center(map: Grid, cell: number): Vector3
	return Vector3.new((cell - 1) % map.Size + 0.5 - map.Half, 0, (cell - 1) // map.Size + 0.5)
end

local function neighbours(map: Grid, cell: number, visit: (cell: number, cost: number) -> ())
	local x, z = (cell - 1) % map.Size, (cell - 1) // map.Size
	for dz = -1, 1 do
		for dx = -1, 1 do
			local nx, nz = x + dx, z + dz
			if (dx ~= 0 or dz ~= 0) and nx >= 0 and nz >= 0 and nx < map.Size and nz < map.Size then
				visit(nz * map.Size + nx + 1, if dx ~= 0 and dz ~= 0 then SQRT2 else 1)
			end
		end
	end
end

-- Grösste zusammenhängende Fläche, in der ein Pet dieser Breite überall hinkommt
local function area(map: Grid, radius: number): Area
	if map.Areas[radius] then
		return map.Areas[radius]
	end
	local best: Area = { Cells = {}, Inside = {} }
	local seen: { [number]: boolean } = {}
	for start = 1, #map.Room do
		if not seen[start] and map.Room[start] > radius then
			local found: Area = { Cells = { start }, Inside = { [start] = true } }
			seen[start] = true
			local index = 1
			while found.Cells[index] do
				neighbours(map, found.Cells[index], function(cell)
					if not seen[cell] and map.Room[cell] > radius then
						seen[cell] = true
						found.Inside[cell] = true
						table.insert(found.Cells, cell)
					end
				end)
				index += 1
			end
			if #found.Cells > #best.Cells then
				best = found
			end
		end
	end
	map.Areas[radius] = best
	return best
end

local MAX_RADIUS = 3.6 -- riesige Pets dürfen mit dem Rand über Deko ragen, sonst fänden sie keinen Weg

-- Platzbedarf eines Pets ({ Id, Size? })
function PetPath.Radius(pet: any): number
	local size = Config.Sizes.ById[pet.Size or "Normal"] or Config.Sizes.List[1]
	return math.min(MAX_RADIUS, 1.8 * Config.Rarities[Config.Pets[pet.Id].Rarity].Scale * size.Scale)
end

function PetPath.Free(level: number, x: number, z: number, radius: number): boolean
	local map = grid(level)
	local cell = cellAt(map, x, z)
	return cell ~= nil and area(map, radius).Inside[cell] == true
end

function PetPath.Nearest(level: number, x: number, z: number, radius: number): Vector3
	if PetPath.Free(level, x, z, radius) then
		return Vector3.new(x, 0, z)
	end
	local map, wanted = grid(level), Vector3.new(x, 0, z)
	local best, distance = Vector3.new(0, 0, Config.Pen[level].Size / 2), math.huge
	for _, cell in area(map, radius).Cells do
		local point = center(map, cell)
		if (point - wanted).Magnitude < distance then
			best, distance = point, (point - wanted).Magnitude
		end
	end
	return best
end

local function clear(map: Grid, inside: { [number]: boolean }, from: Vector3, to: Vector3): boolean
	local steps = math.max(1, math.ceil((to - from).Magnitude / 0.4))
	for step = 1, steps - 1 do
		local point = from + (to - from) * (step / steps)
		local cell = cellAt(map, point.X, point.Z)
		if not cell or not inside[cell] then
			return false
		end
	end
	return true
end

-- Kürzester Weg um Hindernisse (A*), danach auf möglichst wenige gerade Stücke gekürzt
function PetPath.Route(level: number, from: Vector3, to: Vector3, radius: number): { Vector3 }
	local map = grid(level)
	local inside = area(map, radius).Inside
	if clear(map, inside, from, to) then
		return { from, to }
	end
	local start, goal = cellAt(map, from.X, from.Z), cellAt(map, to.X, to.Z)
	if not start or not goal or not inside[start] or not inside[goal] then
		return { from, to }
	end
	local cost, previous, done = { [start] = 0 }, {} :: { [number]: number }, {} :: { [number]: boolean }
	local heap: { { number } } = { { 0, start } } -- { Schätzung, Zelle }, kleinste zuerst
	local function push(item: { number })
		local index = #heap + 1
		heap[index] = item
		while index > 1 and heap[index // 2][1] > item[1] do
			heap[index], heap[index // 2] = heap[index // 2], item
			index //= 2
		end
	end
	local function pop(): { number }
		local top, last = heap[1], table.remove(heap) :: { number }
		if #heap > 0 then
			local index = 1
			heap[1] = last
			while true do
				local child = index * 2
				if child + 1 <= #heap and heap[child + 1][1] < heap[child][1] then
					child += 1
				end
				if child > #heap or heap[child][1] >= last[1] then
					break
				end
				heap[index], heap[child] = heap[child], last
				index = child
			end
		end
		return top
	end
	while #heap > 0 do
		local cell = pop()[2]
		if cell == goal then
			break
		end
		if done[cell] then
			continue
		end
		done[cell] = true
		neighbours(map, cell, function(other, step)
			local total = cost[cell] + step
			if inside[other] and total < (cost[other] or math.huge) then
				cost[other] = total
				previous[other] = cell
				push({ total + (center(map, other) - to).Magnitude, other })
			end
		end)
	end
	local cells = { to }
	local cell = previous[goal]
	while cell and cell ~= start do
		table.insert(cells, 1, center(map, cell))
		cell = previous[cell]
	end
	table.insert(cells, 1, from)
	local points, index = { from }, 1
	while index < #cells do
		local nextIndex = index + 1
		for candidate = #cells, index + 2, -1 do
			if clear(map, inside, cells[index], cells[candidate]) then
				nextIndex = candidate
				break
			end
		end
		table.insert(points, cells[nextIndex])
		index = nextIndex
	end
	return points
end

-- Gleichmässig verteilte Zahl von 0 bis 1, auf jedem Gerät dieselbe
function PetPath.Hash(seed: number, index: number, salt: number): number
	local value = (seed % 65521 * 31 + index % 65521 * 1009 + salt * 7919 + 12345) % 2147483647
	for _ = 1, 3 do
		value = value * 48271 % 2147483647
	end
	return value / 2147483647
end

-- Sekunden je Abschnitt aus Weg und Pause: langsame Pets und grosse Gehege brauchen länger
local function period(walk: Walk): number
	return 1.5 + Config.Pen[walk.Level].Size * 0.45 / walk.Speed + PetPath.Hash(walk.Seed, 0, 9) * 2.5
end

-- Ziel Nummer index: mal quer durchs Gehege, mal nur ein paar Schritte weiter
local function target(walk: Walk, index: number): Vector3
	if index <= 0 then
		return PetPath.Nearest(walk.Level, walk.X, walk.Z, walk.Radius)
	end
	if index % 2 == 0 then
		local near, angle = target(walk, index - 1), PetPath.Hash(walk.Seed, index, 2) * 2 * math.pi
		local reach = 6 + PetPath.Hash(walk.Seed, index, 3) * 8
		return PetPath.Nearest(walk.Level, near.X + math.cos(angle) * reach, near.Z + math.sin(angle) * reach, walk.Radius)
	end
	local map = grid(walk.Level)
	local cells = area(map, walk.Radius).Cells
	return center(map, cells[math.floor(PetPath.Hash(walk.Seed, index, 1) * #cells) + 1])
end

-- Nummer des Abschnitts und die Zeit darin; Abschnitt 0 = noch am Platz stehen
local function timing(walk: Walk, now: number): (number, number)
	local passed = now - walk.Since - 1.5 - PetPath.Hash(walk.Seed, 0, 8) * 4
	if passed < 0 then
		return 0, 0
	end
	return passed // period(walk) + 1, passed % period(walk)
end

function PetPath.LegIndex(walk: Walk, now: number): number
	return (timing(walk, now))
end

function PetPath.Leg(walk: Walk, index: number): Leg
	local goal = target(walk, index)
	local points = if index <= 0 then { goal, goal } else PetPath.Route(walk.Level, target(walk, index - 1), goal, walk.Radius)
	local length = 0
	for i = 2, #points do
		length += (points[i] - points[i - 1]).Magnitude
	end
	-- weite Wege geht es etwas schneller, damit danach immer eine Pause bleibt
	return { Index = index, Points = points, Length = length, Duration = math.clamp(length / walk.Speed, 0.01, period(walk) - 1.2) }
end

local RAMP = 0.12 -- Anteil des Wegs zum Anlaufen und Abbremsen

function PetPath.At(walk: Walk, leg: Leg, now: number): State
	local _, time = timing(walk, now)
	local progress = math.clamp(time / leg.Duration, 0, 1)
	local travelled, pace = progress, 1
	local top = 1 / (1 - RAMP)
	if progress < RAMP then
		travelled, pace = top * progress * progress / (2 * RAMP), progress / RAMP
	elseif progress > 1 - RAMP then
		local left = 1 - progress
		travelled, pace = 1 - top * left * left / (2 * RAMP), left / RAMP
	else
		travelled = top * (progress - RAMP / 2)
	end
	local moving = leg.Index > 0 and leg.Length > 0.05 and progress < 1
	local rest, distance = math.max(0, time - leg.Duration), travelled * leg.Length
	local points = leg.Points
	for i = 2, #points do
		local step = points[i] - points[i - 1]
		if distance <= step.Magnitude or i == #points then
			local direction = if step.Magnitude > 0.01 then step.Unit else Vector3.zero
			return {
				Position = points[i - 1] + direction * math.min(distance, step.Magnitude), Direction = direction,
				Pace = if moving then pace else 0, Rest = rest, Leg = leg.Index,
			}
		end
		distance -= step.Magnitude
	end
	return { Position = points[1], Direction = Vector3.zero, Pace = 0, Rest = rest, Leg = leg.Index }
end

return PetPath
