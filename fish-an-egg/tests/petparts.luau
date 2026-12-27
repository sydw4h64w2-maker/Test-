-- Rechnet aus, welche Teile der runden Pets man überhaupt sieht, und schreibt src/shared/Builders/PetVisible.luau:
--   lune run tests/petparts
local fs = require("@lune/fs")
local Harness = require("./harness")
local h = Harness.new({})
local Config = h.Require(h.Shared.Config)
local PetBuilder = h.Require(h.Shared.Builders.PetBuilder)
local FAR = 110 -- so viele Teile behält die ferne Fassung

local directions = {}
for index = 0, 89 do -- gleichmässig auf der Kugel verteilt
	local y = 1 - (index + 0.5) / 45
	local r, a = math.sqrt(1 - y * y), index * 2.399963
	table.insert(directions, { math.cos(a) * r, y, math.sin(a) * r })
end

-- eigene Zahlen statt Vector3: das Nachrechnen ist sonst zu langsam
local function unpackPiece(piece)
	local x, y, z, a, b, c, d, e, f, g, i, j = piece.At:GetComponents()
	return { P = { x, y, z }, M = { a, b, c, d, e, f, g, i, j }, S = { piece.Size.X / 2, piece.Size.Y / 2, piece.Size.Z / 2 }, Rod = piece.Round == "Rod", Reach = piece.Size.Magnitude / 2 }
end
local function inside(q, x, y, z)
	local m, s = q.M, q.S
	x, y, z = x - q.P[1], y - q.P[2], z - q.P[3]
	local u, v, w = (m[1] * x + m[4] * y + m[7] * z) / s[1], (m[2] * x + m[5] * y + m[8] * z) / s[2], (m[3] * x + m[6] * y + m[9] * z) / s[3]
	if q.Rod then return math.abs(u) < 0.995 and v * v + w * w < 0.99 end
	return u * u + v * v + w * w < 0.985
end

-- Lässt man nur die grössten Teile stehen, schweben manchmal Füsse: hier kommen die Teile dazwischen zurück
local function connect(figure, keep)
	local all, links = {}, {}
	for _, group in figure.Groups do
		local loose = group.Name:find("^Orbit") or group.Name:find("^Floaters")
		for _, piece in group.Pieces do
			local q = unpackPiece(piece)
			q.Loose = loose
			table.insert(all, q)
		end
	end
	local function touch(a, b)
		local x, y, z = a.P[1] - b.P[1], a.P[2] - b.P[2], a.P[3] - b.P[3]
		if x * x + y * y + z * z > (a.Reach + b.Reach) ^ 2 then return false end
		if inside(b, a.P[1], a.P[2], a.P[3]) then return true end
		local m, s = a.M, a.S
		for _, d in directions do
			local u, v, w = d[1] * s[1] * 1.04, d[2] * s[2] * 1.04, d[3] * s[3] * 1.04
			if inside(b, a.P[1] + m[1] * u + m[2] * v + m[3] * w, a.P[2] + m[4] * u + m[5] * v + m[6] * w, a.P[3] + m[7] * u + m[8] * v + m[9] * w) then return true end
		end
		return false
	end
	for index in all do links[index] = {} end
	for a = 1, #all do
		for b = a + 1, #all do
			if not all[a].Loose and not all[b].Loose and (touch(all[a], all[b]) or touch(all[b], all[a])) then
				table.insert(links[a], b)
				table.insert(links[b], a)
			end
		end
	end
	local function flood(start)
		local seen, stack, count = { [start] = true }, { start }, 1
		while #stack > 0 do
			for _, other in links[table.remove(stack)] do
				if keep[other] and not seen[other] then
					seen[other] = true
					count += 1
					table.insert(stack, other)
				end
			end
		end
		return seen, count
	end
	local tried = {}
	for _ = 1, 60 do
		local main, most, islands = nil, 0, {}
		local done = {}
		for index in all do
			if keep[index] and not done[index] and not all[index].Loose then
				local seen, count = flood(index)
				for other in seen do done[other] = true end
				table.insert(islands, { Start = index, Seen = seen })
				if count > most then main, most = seen, count end
			end
		end
		local island
		for _, item in islands do
			if item.Seen ~= main and not tried[item.Start] then island = item break end
		end
		if not island then break end
		tried[island.Start] = true
		-- kürzester Weg von der Insel zum Körper
		local from, line, head, goal = {}, {}, 1, nil
		for index in island.Seen do
			from[index] = 0
			table.insert(line, index)
		end
		while head <= #line and not goal do
			local here = line[head]
			head += 1
			for _, other in links[here] do
				if from[other] == nil then
					from[other] = here
					table.insert(line, other)
					if main[other] then goal = other break end
				end
			end
		end
		while goal and goal ~= 0 do
			keep[goal] = true
			goal = from[goal]
		end
	end
end

-- sichtbare Fläche jedes Teils: Punkte auf der Oberfläche, die in keinem anderen Teil derselben Gruppe stecken
local function visible(figure)
	local areas = {}
	for _, group in figure.Groups do
		local list = {}
		for index, piece in group.Pieces do list[index] = unpackPiece(piece) end
		for index, q in list do
			local near = {}
			for other, o in list do
				if other ~= index then
					local x, y, z = o.P[1] - q.P[1], o.P[2] - q.P[2], o.P[3] - q.P[3]
					if x * x + y * y + z * z < (o.Reach + q.Reach) ^ 2 then table.insert(near, o) end
				end
			end
			local free, m, s = 0, q.M, q.S
			for _, d in directions do
				local u, v, w = d[1], d[2], d[3]
				if q.Rod then -- Punkte auf dem Mantel und den Enden
					local r = math.sqrt(v * v + w * w)
					if math.abs(u) < 0.8 then u, v, w = u / 0.8, v / r, w / r else u = math.sign(u) end
				end
				u, v, w = u * s[1], v * s[2], w * s[3]
				local x, y, z = q.P[1] + m[1] * u + m[2] * v + m[3] * w, q.P[2] + m[4] * u + m[5] * v + m[6] * w, q.P[3] + m[7] * u + m[8] * v + m[9] * w
				local hidden = false
				for _, o in near do
					if inside(o, x, y, z) then hidden = true break end
				end
				free += if hidden then 0 else 1
			end
			local a, b, c = s[1], s[2], s[3]
			table.insert(areas, { Free = free / #directions, Area = free / #directions * (((a * b) ^ 1.6 + (a * c) ^ 1.6 + (b * c) ^ 1.6) / 3) ^ (1 / 1.6) * (if group.Pieces[index].Keep then 6 else 1) })
		end
	end
	return areas
end

local function mask(list)
	local text = {}
	for index = 1, #list, 4 do
		local value = 0
		for bit = 0, 3 do value += if list[index + bit] then 2 ^ bit else 0 end
		table.insert(text, string.format("%x", value))
	end
	return table.concat(text)
end

local ids, lines, sums = {}, {}, { 0, 0, 0, 0 }
for id in Config.Pets do table.insert(ids, id) end
table.sort(ids)
for _, id in ids do
	local rough = PetBuilder.Sculpt(id, true, true)
	local near, far = visible(PetBuilder.Sculpt(id, true)), visible(rough)
	local nearKeep, farKeep, ranks = {}, {}, {}
	for index, item in near do
		nearKeep[index] = item.Free > 0.03
		sums[1] += 1
		sums[2] += if nearKeep[index] then 1 else 0
	end
	for _, item in far do table.insert(ranks, item.Area) end
	table.sort(ranks, function(a, b) return a > b end)
	local limit = ranks[math.min(FAR, #ranks)]
	for index, item in far do
		farKeep[index] = item.Area >= limit and item.Free > 0.03
	end
	connect(rough, farKeep)
	for index in far do
		sums[3] += 1
		sums[4] += if farKeep[index] then 1 else 0
	end
	table.insert(lines, `	{id} = \{ Near = "{mask(nearKeep)}", Far = "{mask(farKeep)}" },`)
end
print("Teile je Pet: nah", sums[1] / #ids, "->", sums[2] / #ids, " fern", sums[3] / #ids, "->", sums[4] / #ids)
fs.writeFile("src/shared/Builders/PetVisible.luau", [[
--!strict
-- Erzeugt mit `lune run tests/petparts`, nicht von Hand ändern. Nach Änderungen an Builders/Pets neu erzeugen.
-- Je Pet eine Bitmaske über alle Teile der runden Fassung (in Reihenfolge der Gruppen, 4 Teile je Zeichen):
-- Near = von aussen sichtbar, Far = die grössten sichtbaren Teile der gröberen Fassung für die Ferne.
local PetVisible: { [string]: { Near: string, Far: string } } = {
]] .. table.concat(lines, "\n") .. "\n}\n\nreturn PetVisible\n")
