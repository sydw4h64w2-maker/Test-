--!strict
-- Angeln: gebogene Rute mit Griff, Rolle und Führungsringen.
-- Element-Angeln haben zusätzlich eine eigene Form (THEMES) und eine Aura.
-- Gelenke "Orbit..." lässt der Client kreisen (Attribut Spin = Umdrehungen pro Sekunde).
local Config = require(script.Parent.Parent.Config)
local Voxel = require(script.Parent.Voxel)

type V = Voxel.Voxel
type Rod = typeof(Config.Rods[1])

local RodBuilder = {}

local vec = Vector3.new
local DARK = Color3.fromRGB(28, 26, 36)
local WHITE = Color3.new(1, 1, 1)
local SEGMENTS = 9
local SEGMENT_LENGTH = 0.82

local function rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Mittelpunkte der Rutensegmente entlang einer Biegung nach vorn (-Z)
local function curve(): { CFrame }
	local frames = {}
	local cursor = CFrame.new(0, 1.0, 0)
	for index = 1, SEGMENTS do
		cursor *= CFrame.Angles(math.rad(-0.55 * index), 0, 0)
		table.insert(frames, cursor * CFrame.new(0, SEGMENT_LENGTH / 2, 0))
		cursor *= CFrame.new(0, SEGMENT_LENGTH, 0)
	end
	table.insert(frames, cursor)
	return frames
end

local function put(v: V, frame: CFrame, size: Vector3, color: Color3, neon: boolean?, transparency: number?)
	return v:Box(size, frame.Position, color, { Rotation = frame.Rotation, Neon = neon, Transparency = transparency })
end

-- Ring aus `count` Teilen um `frame`, eigenes Gelenk und damit drehbar
local function orbit(v: V, name: string, frame: CFrame, radius: number, count: number, spin: number, build: (CFrame, number) -> ())
	v:Group("Orbit" .. name, frame.Position)
	v._joint:SetAttribute("Spin", spin)
	for index = 1, count do
		local turn = CFrame.Angles(0, index / count * 2 * math.pi, 0)
		build(CFrame.new(frame.Position) * turn * CFrame.new(0, 0, -radius), index)
	end
	v:Group()
end

local THEMES: { [string]: (V, Rod, { CFrame }) -> () } = {}

function THEMES.Glacier(v, rod, path)
	-- Eiszapfen wachsen aus der Rute, ein Kristallkranz umgibt den Griff
	for index = 1, 7 do
		for side = -1, 1, 2 do
			local size = 1.0 - index * 0.09
			local frame = path[index] * rot(0, index * 47, 0) * CFrame.new(side * (0.16 + size * 0.2), 0, 0) * rot(0, 0, side * -32)
			put(v, frame, vec(0.17, size, 0.17), rod.Accent, true, 0.1)
			put(v, frame * CFrame.new(0, size * 0.55, 0), vec(0.09, size * 0.4, 0.09), WHITE, true)
		end
	end
	orbit(v, "Ice", path[1], 0.85, 6, 0.25, function(frame, index)
		put(v, frame * rot(20, 0, 45), vec(0.24, 0.24 + index % 2 * 0.2, 0.24), rod.Shaft, true, 0.15)
	end)
end

function THEMES.Magma(v, rod, path)
	-- dunkle Gesteinsplatten mit glühenden Rissen, Flammenkranz an der Rolle
	for index = 1, 7 do
		local width = 0.62 - index * 0.045
		put(v, path[index] * rot(0, index * 28, 0), vec(width, 0.46, width), DARK)
		put(v, path[index] * rot(0, index * 28, 0), vec(width + 0.05, 0.1, width + 0.05), rod.Accent, true)
		put(v, path[index] * rot(0, index * 28, 0) * CFrame.new(width / 2, 0.12, 0), vec(0.06, 0.36, 0.12), Color3.fromRGB(255, 220, 80), true)
	end
	orbit(v, "Fire", path[1] * CFrame.new(0, -0.1, 0), 0.62, 7, 0.4, function(frame, index)
		local height = 0.55 + index % 3 * 0.25
		put(v, frame * CFrame.new(0, height / 2, 0) * rot(-14, 0, 0), vec(0.2, height, 0.16), rod.Accent, true)
		put(v, frame * CFrame.new(0, height, 0.06) * rot(-14, 0, 45), vec(0.13, 0.13, 0.13), Color3.fromRGB(255, 225, 90), true)
	end)
end

function THEMES.Aurora(v, rod, path)
	-- zwei Lichtbänder winden sich als Doppelhelix um die Rute
	local colors = rod.Aura :: { Color3 }
	for index = 1, 27 do
		local spot = 1 + (index - 1) / 27 * 7.5
		local base = path[math.floor(spot)]:Lerp(path[math.floor(spot) + 1], spot % 1)
		for strand = 0, 1 do
			local frame = base * CFrame.Angles(0, index * 0.62 + strand * math.pi, 0) * CFrame.new(0, 0, -0.56 + index * 0.012)
			local color = if strand == 0 then colors[1]:Lerp(colors[2], index / 27) else colors[3]:Lerp(colors[2], index / 27)
			put(v, frame * rot(0, 0, -28), vec(0.36, 0.13, 0.07), color, true, 0.05)
		end
	end
	orbit(v, "Aurora", path[1], 0.95, 5, -0.3, function(frame, index)
		put(v, frame * rot(0, 0, 18), vec(0.12, 0.7, 0.26), colors[index % 3 + 1], true, 0.2)
	end)
end

function THEMES.Solaris(v, rod, path)
	-- Sonnenscheibe hinter der Rolle, goldene Schwingen an der Rute
	v:Group("OrbitSun", vec(0, 1.55, 0.42))
	v._joint:SetAttribute("Spin", 0.2)
	v._joint:SetAttribute("Axis", "Z")
	for index = 0, 3 do
		v:Box(vec(0.95, 0.95, 0.14), vec(0, 1.55, 0.42), rod.Accent, { Neon = true, Rotation = rot(0, 0, index * 22.5) })
	end
	for index = 0, 11 do
		local frame = CFrame.new(0, 1.55, 0.42) * rot(0, 0, index * 30)
		local long = index % 2 == 0
		put(v, frame * CFrame.new(0, if long then 0.98 else 0.8, 0), vec(0.17, if long then 0.7 else 0.38, 0.1), if long then rod.Shaft else Color3.fromRGB(255, 140, 30), true)
	end
	v:Group()
	for index = 2, 6 do
		for side = -1, 1, 2 do
			put(v, path[index] * CFrame.new(side * 0.4, 0.1, 0) * rot(0, 0, side * -38), vec(0.12, 0.85 - index * 0.06, 0.22), rod.Accent, true)
		end
	end
end

function THEMES.Supernova(v, rod, path)
	-- pulsierender Sternkern mit gekippten Ringen, Splitter fliegen nach aussen
	local core = CFrame.new(0, 1.65, 0)
	for _, turn in { rot(0, 0, 0), rot(45, 0, 45), rot(0, 45, 45) } do
		put(v, core * turn, vec(0.72, 0.72, 0.72), Color3.fromRGB(255, 235, 255), true)
	end
	for ring = 1, 2 do
		local tilt = CFrame.new(core.Position) * rot(ring * 50 - 75, 0, ring * 30 - 45)
		v:Group("OrbitRing" .. ring, core.Position)
		v._joint:SetAttribute("Spin", if ring == 1 then 0.5 else -0.35)
		for index = 1, 16 do
			local frame = tilt * CFrame.Angles(0, index / 16 * 2 * math.pi, 0) * CFrame.new(0, 0, -0.85 - ring * 0.18)
			put(v, frame, vec(0.42, 0.07, 0.16), if ring == 1 then rod.Accent else rod.Shaft, true)
		end
		v:Group()
	end
	for index = 2, 8 do
		local frame = path[index] * rot(0, index * 70, 0)
		put(v, frame * CFrame.new(0.34, 0, 0) * rot(30, 0, 45), vec(0.24, 0.24, 0.24), rod.Accent, true)
		put(v, frame * CFrame.new(-0.4, 0.2, 0) * rot(0, 30, 45), vec(0.15, 0.15, 0.15), rod.Shaft, true)
	end
end

function THEMES.Cosmos(v, rod, path)
	-- schwarzes Loch mit Akkretionsscheibe, Planeten und Sternen
	local core = CFrame.new(0, 1.7, 0)
	for _, turn in { rot(0, 0, 0), rot(45, 0, 45), rot(0, 45, 45) } do
		put(v, core * turn, vec(0.85, 0.85, 0.85), Color3.fromRGB(6, 4, 14))
	end
	local colors = rod.Aura :: { Color3 }
	for ring = 1, 3 do
		v:Group("OrbitDisc" .. ring, core.Position)
		v._joint:SetAttribute("Spin", 0.7 - ring * 0.15)
		for index = 1, 18 do
			local frame = core * rot(16, 0, -12) * CFrame.Angles(0, index / 18 * 2 * math.pi, 0) * CFrame.new(0, 0, -0.62 - ring * 0.2)
			put(v, frame, vec(0.26 + ring * 0.07, 0.05, 0.15), colors[ring], true, if index % 6 == 0 then 0.6 else 0)
		end
		v:Group()
	end
	for index, color in { Color3.fromRGB(255, 120, 90), Color3.fromRGB(255, 215, 110), Color3.fromRGB(120, 170, 255) } do
		orbit(v, "Planet" .. index, path[index * 2 + 1], 0.75, 1, 0.55 - index * 0.12, function(frame)
			put(v, frame, vec(0.28, 0.28, 0.28), color)
			put(v, frame * rot(20, 0, 15), vec(0.48, 0.05, 0.48), rod.Accent, true, 0.2)
		end)
	end
	for index = 2, 9 do
		put(v, path[index] * rot(0, index * 80, 0) * CFrame.new(0.26, 0.15, 0) * rot(45, 0, 45), vec(0.13, 0.13, 0.13), WHITE, true)
	end
end

-- Aura: durchscheinende Hülle, aufsteigende Schwaden, Funken und Licht
local function aura(v: V, rod: Rod, path: { CFrame }, tier: number)
	local colors = rod.Aura :: { Color3 }
	local power = tier - 4 -- 1 (Glacier) .. 6 (Urknall)
	for index = 1, SEGMENTS do
		local width = 0.62 + power * 0.05 - index * 0.035
		put(v, path[index], vec(width, SEGMENT_LENGTH, width), colors[2], true, 0.86)
		put(v, path[index] * rot(0, 45, 0), vec(width * 1.35, SEGMENT_LENGTH * 0.94, width * 1.35), colors[3], true, 0.93)
	end

	local gradient = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colors[1]),
		ColorSequenceKeypoint.new(0.4, colors[2]),
		ColorSequenceKeypoint.new(1, colors[3]),
	})
	-- unsichtbarer Körper entlang der Rute, aus dem die Partikel kommen
	local body = v:Box(vec(0.7, SEGMENT_LENGTH * SEGMENTS, 0.7), path[5].Position, colors[2], { Transparency = 1, Rotation = path[5].Rotation, Name = "AuraPart" })
	local function emitter(name: string, texture: string, rate: number, size: number, transparency: number, speed: number, lifetime: number)
		local particles = Instance.new("ParticleEmitter")
		particles.Name = name
		particles.Texture = texture
		particles.Color = gradient
		particles.LightEmission = 1
		particles.LightInfluence = 0
		particles.Rate = rate
		particles.Lifetime = NumberRange.new(lifetime * 0.6, lifetime)
		particles.Speed = NumberRange.new(speed * 0.4, speed)
		particles.SpreadAngle = Vector2.new(25, 25)
		particles.Rotation = NumberRange.new(0, 360)
		particles.RotSpeed = NumberRange.new(-90, 90)
		particles.LockedToPart = true
		particles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.3 * v.Scale),
			NumberSequenceKeypoint.new(0.35, size * v.Scale),
			NumberSequenceKeypoint.new(1, 0),
		})
		particles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, transparency),
			NumberSequenceKeypoint.new(1, 1),
		})
		particles.Parent = body
	end
	emitter("Mist", "rbxasset://textures/particles/smoke_main.dds", 10 + power * 4, 1.1 + power * 0.12, 0.72, 1.2, 1.1)
	emitter("Sparks", "rbxasset://textures/particles/sparkles_main.dds", 6 + power * 5, 0.26, 0, 2.6, 0.9)
	v:Glow(body, colors[2], 9 + power * 1.5, 1.2 + power * 0.25)
end

-- Root = Griffpunkt. Die Rute zeigt nach +Y, an der Spitze sitzt das Attachment "Tip".
function RodBuilder.Build(rodId: string, scale: number?): Model
	local found: Rod?, tier = nil, 1
	for index, entry in Config.Rods do
		if entry.Id == rodId then
			found, tier = entry, index
		end
	end
	assert(found, "Unbekannte Angel: " .. rodId)
	local rod: Rod = found
	local v = Voxel.new(rodId, scale)
	local element = rod.Style == "Element"
	local path = curve()

	-- Griff mit Wicklung und Knauf
	v:Box(vec(0.34, 2.0, 0.34), vec(0, -0.05, 0), rod.Handle)
	for index = 0, 3 do
		v:Box(vec(0.41, 0.17, 0.41), vec(0, -0.6 + index * 0.36, 0), rod.Handle:Lerp(DARK, 0.45))
	end
	v:Box(vec(0.52, 0.26, 0.52), vec(0, -1.1, 0), rod.Shaft)
	v:Box(vec(0.3, 0.2, 0.3), vec(0, -1.32, 0), rod.Accent, { Neon = element, Rotation = rot(0, 45, 0) })
	v:Box(vec(0.5, 0.2, 0.5), vec(0, 0.98, 0), rod.Accent, { Neon = element })

	-- Rolle: Gehäuse, Spule mit Schnur, Kurbel
	v:Box(vec(0.16, 0.34, 0.4), vec(0, 0.62, -0.3), rod.Handle)
	for _, x in { -0.24, 0.24 } do
		v:Box(vec(0.1, 0.74, 0.74), vec(x, 0.62, -0.68), rod.Shaft)
		v:Box(vec(0.09, 0.74, 0.74), vec(x, 0.62, -0.68), rod.Shaft, { Rotation = rot(45, 0, 0) })
	end
	v:Box(vec(0.42, 0.52, 0.52), vec(0, 0.62, -0.68), Color3.fromRGB(240, 240, 245))
	v:Box(vec(0.3, 0.12, 0.12), vec(0.42, 0.62, -0.68), DARK)
	v:Box(vec(0.1, 0.5, 0.12), vec(0.56, 0.44, -0.68), DARK)
	v:Box(vec(0.26, 0.16, 0.16), vec(0.7, 0.24, -0.68), rod.Accent, { Neon = element })

	-- Rute mit Führungsringen
	for index = 1, SEGMENTS do
		local width = 0.3 - index * 0.023
		put(v, path[index], vec(width, SEGMENT_LENGTH + 0.02, width), if index % 2 == 0 then rod.Shaft else rod.Shaft:Lerp(rod.Handle, 0.22))
		if index % 2 == 0 then
			local ring = path[index] * CFrame.new(0, 0, -width / 2 - 0.13)
			put(v, path[index], vec(width + 0.08, 0.12, width + 0.08), if rod.Style == "Plain" then rod.Handle else rod.Accent, element)
			put(v, ring * CFrame.new(0, 0, -0.1), vec(0.24, 0.05, 0.05), rod.Accent, element)
			put(v, ring * CFrame.new(-0.1, 0, 0), vec(0.05, 0.05, 0.22), rod.Accent, element)
			put(v, ring * CFrame.new(0.1, 0, 0), vec(0.05, 0.05, 0.22), rod.Accent, element)
		end
		if rod.Style == "Ringed" then
			put(v, path[index] * CFrame.new(0, SEGMENT_LENGTH / 2, 0), vec(width + 0.07, 0.09, width + 0.07), rod.Accent)
		end
	end

	local tip = put(v, path[SEGMENTS + 1], vec(0.17, 0.17, 0.17), rod.Accent, element)
	tip.Name = "TipPart"
	local attachment = Instance.new("Attachment")
	attachment.Name = "Tip"
	attachment.Parent = tip

	if rod.Theme and rod.Aura then
		THEMES[rod.Theme](v, rod, path)
		aura(v, rod, path, tier)
	elseif rod.Id == "Gold" then
		v:Sparkle(tip, rod.Accent, 5, 0.25)
	end
	return v.Model
end

return RodBuilder
