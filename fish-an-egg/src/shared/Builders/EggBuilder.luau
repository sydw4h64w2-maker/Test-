--!strict
-- Eier: abgerundete Voxel-Silhouette mit eigener Verzierung je Zone.
-- Goldene Eier tragen zusätzlich einen kreisenden Ring, Krone und Aura.
local Config = require(script.Parent.Parent.Config)
local Voxel = require(script.Parent.Voxel)

type V = Voxel.Voxel
type Egg = typeof(Config.Eggs.MeadowEgg)

local EggBuilder = {}

local vec = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(25, 20, 35)

-- Breite jeder Schicht von unten nach oben = Ei-Silhouette
local LAYERS = { 1.25, 1.8, 2.15, 2.35, 2.45, 2.42, 2.3, 2.1, 1.82, 1.45, 0.95 }
local LAYER_HEIGHT = 0.32

local function rot(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function put(v: V, frame: CFrame, size: Vector3, color: Color3, neon: boolean?, transparency: number?)
	return v:Box(size, frame.Position, color, { Rotation = frame.Rotation, Neon = neon, Transparency = transparency })
end

-- Punkt auf der Eierschale: Winkel in Grad, Höhe als Schicht (auch Zwischenwerte), Abstand nach aussen
local function surface(angle: number, layer: number, out: number): CFrame
	local low = math.clamp(math.floor(layer), 1, #LAYERS)
	local high = math.min(low + 1, #LAYERS)
	local width = LAYERS[low] + (LAYERS[high] - LAYERS[low]) * (layer - low)
	-- Die Schale besteht aus drei Quadern; Radius = äusserster Quader in dieser Richtung
	local sin, cos = math.abs(math.sin(math.rad(angle))) + 1e-6, math.abs(math.cos(math.rad(angle))) + 1e-6
	local radius = math.max(
		math.min(width / 2 / sin, width / 4 / cos),
		math.min(width / 4 / sin, width / 2 / cos),
		math.min(width * 0.41 / sin, width * 0.41 / cos)
	)
	return CFrame.Angles(0, math.rad(angle), 0) * CFrame.new(0, (layer - 0.5) * LAYER_HEIGHT, -radius - 0.03 - out)
end

local DECOR: { [string]: (V, Egg, boolean) -> () } = {}

function DECOR.Meadow(v, egg)
	-- Rankenband mit Blüten, Blätterkrone oben
	for index = 0, 11 do
		put(v, surface(index * 30, 5.5 + math.sin(index * math.pi / 2) * 0.9, 0.03) * rot(0, 0, 20), vec(0.62, 0.24, 0.14), Color3.fromRGB(48, 132, 48))
	end
	for index = 0, 3 do
		local center = surface(index * 90 + 20, 6 + index % 2 * 1.6, 0.08)
		local petal = if index % 2 == 0 then WHITE else Color3.fromRGB(255, 120, 150)
		for turn = 0, 3 do
			put(v, center * rot(0, 0, turn * 90) * CFrame.new(0, 0.27, 0), vec(0.32, 0.32, 0.14), petal)
		end
		put(v, center, vec(0.26, 0.26, 0.26), egg.Accent, true)
	end
	for index = 0, 3 do
		put(v, CFrame.new(0, 3.5, 0) * rot(0, index * 90 + 45, 0) * CFrame.new(0, 0.05, -0.32) * rot(-28, 0, 0), vec(0.36, 0.1, 0.75), Color3.fromRGB(80, 190, 70))
	end
	put(v, CFrame.new(0.05, 3.75, 0) * rot(0, 0, -12), vec(0.14, 0.55, 0.14), Color3.fromRGB(95, 150, 60))
end

function DECOR.Sakura(v, egg)
	-- Kirschzweig windet sich um das Ei, Blüten sitzen daran
	for index = 0, 15 do
		put(v, surface(index * 26, 2.4 + index * 0.42, 0.02) * rot(0, 0, 24), vec(0.6, 0.16, 0.14), Color3.fromRGB(110, 70, 62))
	end
	for index = 0, 6 do
		local center = surface(index * 60 + 12, 2.7 + index * 0.95, 0.1)
		for petal = 0, 4 do
			put(v, center * rot(0, 0, petal * 72) * CFrame.new(0, 0.26, 0), vec(0.27, 0.32, 0.12), if petal % 2 == 0 then egg.Accent:Lerp(WHITE, 0.45) else WHITE)
		end
		put(v, center * CFrame.new(0, 0, -0.06), vec(0.2, 0.2, 0.14), Color3.fromRGB(255, 220, 90), true)
	end
end

function DECOR.Desert(v, egg)
	-- Zickzackband wie auf alten Tonkrügen, Sonnenscheibe und Skarabäus-Steine
	for index = 0, 15 do
		put(v, surface(index * 22.5, 4.4, 0.03) * rot(0, 0, if index % 2 == 0 then 40 else -40), vec(0.62, 0.17, 0.12), egg.Pattern)
		put(v, surface(index * 22.5, 7, 0.03) * rot(0, 0, if index % 2 == 0 then -40 else 40), vec(0.54, 0.15, 0.12), egg.Accent, true)
	end
	for side = 0, 1 do
		local center = surface(side * 180, 5.7, 0.1)
		for turn = 0, 3 do
			put(v, center * rot(0, 0, turn * 45), vec(0.24, 1.1, 0.1), egg.Accent, true)
		end
		put(v, center * rot(0, 0, 45), vec(0.55, 0.55, 0.22), Color3.fromRGB(255, 225, 110))
	end
	for index = 0, 7 do
		put(v, surface(index * 45 + 12, 2.2, 0.03) * rot(0, 0, 45), vec(0.3, 0.3, 0.14), if index % 2 == 0 then egg.Pattern else Color3.fromRGB(230, 90, 60))
	end
end

function DECOR.Candy(v, egg)
	-- Zuckerguss läuft von oben herunter, bunte Streusel, Kirsche
	for index = 0, 11 do
		local length = 0.4 + index * 5 % 4 * 0.24
		put(v, surface(index * 30, 8.6, 0.05) * CFrame.new(0, -length / 2 + 0.25, 0), vec(0.5, length + 0.5, 0.22), egg.Pattern)
	end
	put(v, CFrame.new(0, 3.42, 0), vec(1.35, 0.28, 1.35), egg.Pattern)
	put(v, CFrame.new(0, 3.42, 0) * rot(0, 45, 0), vec(1.35, 0.26, 1.35), egg.Pattern)
	local sprinkles = { Color3.fromRGB(255, 90, 110), Color3.fromRGB(255, 215, 80), Color3.fromRGB(90, 190, 255), egg.Accent }
	for index = 0, 21 do
		put(v, surface(index * 67, 1.8 + index * 0.27, 0.04) * rot(0, 0, index * 50), vec(0.34, 0.13, 0.1), sprinkles[index % 4 + 1])
	end
	put(v, CFrame.new(0, 3.8, 0), vec(0.55, 0.5, 0.55), Color3.fromRGB(230, 40, 60))
	put(v, CFrame.new(0.1, 4.2, 0) * rot(0, 0, -20), vec(0.1, 0.5, 0.1), Color3.fromRGB(80, 160, 60))
end

function DECOR.Reef(v, egg)
	-- Wellenband, Korallenäste und Seesterne
	for index = 0, 17 do
		put(v, surface(index * 20, 5.2 + math.sin(index * 1.05) * 0.7, 0.03), vec(0.46, 0.24, 0.12), Color3.fromRGB(150, 235, 245), true)
	end
	for index = 0, 6 do
		local base = surface(index * 51 + 10, 1.8 + index % 2 * 0.5, 0.05)
		local color = if index % 2 == 0 then egg.Pattern else Color3.fromRGB(255, 150, 210)
		put(v, base * CFrame.new(0, 0.3, 0), vec(0.2, 1, 0.2), color)
		put(v, base * CFrame.new(0.22, 0.45, 0) * rot(0, 0, -40), vec(0.16, 0.55, 0.16), color)
		put(v, base * CFrame.new(-0.2, 0.25, 0) * rot(0, 0, 40), vec(0.16, 0.5, 0.16), color)
	end
	for index = 0, 2 do
		local center = surface(index * 120 + 30, 7.6, 0.08)
		for arm = 0, 4 do
			put(v, center * rot(0, 0, arm * 72) * CFrame.new(0, 0.24, 0), vec(0.2, 0.46, 0.14), egg.Accent)
		end
	end
end

function DECOR.Mushroom(v, egg)
	-- Pilzhut als Haube, kleine Leuchtpilze an der Schale
	for layer = 0, 3 do
		local width = 3 - layer * 0.62
		local color = Color3.fromRGB(215, 50, 110):Lerp(WHITE, layer * 0.06)
		for turn = 0, 1 do
			put(v, CFrame.new(0, 2.95 + layer * 0.3, 0) * rot(0, turn * 45, 0), vec(width, 0.32, width * 0.72), color)
			put(v, CFrame.new(0, 2.95 + layer * 0.3, 0) * rot(0, turn * 45 + 90, 0), vec(width, 0.32, width * 0.72), color)
		end
	end
	for index = 0, 7 do
		put(v, CFrame.new(0, 3.15 + index % 2 * 0.4, 0) * rot(0, index * 45, 0) * CFrame.new(0, 0, -1.35 + index % 2 * 0.36), vec(0.36, 0.3, 0.3), egg.Pattern)
	end
	for index = 0, 8 do
		local center = surface(index * 40, 2 + index % 3 * 1.5, 0.12)
		put(v, center * CFrame.new(0, -0.14, 0), vec(0.14, 0.3, 0.14), egg.Pattern)
		put(v, center * CFrame.new(0, 0.08, 0), vec(0.46, 0.18, 0.4), egg.Accent, true)
	end
end

function DECOR.Snow(v, egg, golden)
	-- Schneehaube mit Eiszapfen, Schneeflocken auf der Schale
	if not golden then
		for layer = 9, 11 do
			local width = LAYERS[layer] + 0.16
			local y = (layer - 0.5) * LAYER_HEIGHT + 0.08
			put(v, CFrame.new(0, y, 0), vec(width, LAYER_HEIGHT, width * 0.55), WHITE)
			put(v, CFrame.new(0, y, 0), vec(width * 0.55, LAYER_HEIGHT, width), WHITE)
			put(v, CFrame.new(0, y, 0), vec(width * 0.84, LAYER_HEIGHT, width * 0.84), WHITE)
		end
	end
	for index = 0, 9 do
		local length = 0.35 + index * 7 % 4 * 0.17
		put(v, surface(index * 36, 9, 0.03) * CFrame.new(0, -length / 2 + 0.1, 0), vec(0.32, length, 0.2), WHITE)
		put(v, surface(index * 36, 9, 0.05) * CFrame.new(0, -length, 0), vec(0.15, 0.24, 0.13), egg.Accent, true)
	end
	for index = 0, 3 do
		local center = surface(index * 90 + 45, 4.3 + index % 2 * 0.7, 0.05)
		for turn = 0, 2 do
			put(v, center * rot(0, 0, turn * 60), vec(0.13, 0.95, 0.1), if golden then WHITE else egg.Accent, true)
		end
	end
end

function DECOR.Volcano(v, egg)
	-- glühende Risse zwischen Gesteinsplatten, Krater mit Flamme
	for index = 0, 8 do
		local angle = index * 40
		put(v, surface(angle, 3.4, 0.01) * rot(0, 0, 26), vec(0.2, 0.95, 0.12), egg.Pattern, true)
		put(v, surface(angle + 7, 5.6, 0.01) * rot(0, 0, -32), vec(0.18, 0.95, 0.12), egg.Accent, true)
		put(v, surface(angle, 7.7, 0.01) * rot(0, 0, 20), vec(0.16, 0.8, 0.12), egg.Pattern, true)
		put(v, surface(angle + 26, 4.4 + index % 2 * 2, 0.05) * rot(0, 0, index * 25), vec(0.5, 0.42, 0.18), Color3.fromRGB(48, 36, 42))
	end
	for index = 0, 4 do
		local height = 0.4 + index % 3 * 0.22
		put(v, CFrame.new(0, 3.5, 0) * rot(0, index * 72, 0) * CFrame.new(0, height / 2, -0.22) * rot(-12, 0, 0), vec(0.22, height, 0.2), if index % 2 == 0 then egg.Accent else egg.Pattern, true)
	end
end

function DECOR.Crystal(v, egg)
	-- Kristalle brechen durch die Schale
	for index = 0, 10 do
		local size = 0.7 + index * 5 % 4 * 0.2
		local frame = surface(index * 71, 2.4 + index * 0.66, 0) * rot(-52 + index % 3 * 14, 0, 45)
		local color = if index % 3 == 0 then egg.Accent elseif index % 3 == 1 then egg.Pattern else egg.Pattern:Lerp(egg.Accent, 0.5)
		put(v, frame, vec(0.24, size, 0.24), color, true, 0.08)
		put(v, frame * CFrame.new(0, size * 0.6, 0), vec(0.14, size * 0.35, 0.14), WHITE, true)
	end
	for _, tilt in { rot(0, 0, 0), rot(0, 0, 24), rot(20, 0, -20) } do
		put(v, CFrame.new(0, 3.4, 0) * tilt * CFrame.new(0, 0.4, 0), vec(0.26, 0.9, 0.26), egg.Pattern, true, 0.05)
	end
end

function DECOR.Cosmos(v, egg)
	-- Galaxiespirale, Sterne und ein Planetenring
	for index = 0, 19 do
		local color = egg.Pattern:Lerp(egg.Accent, index / 19)
		put(v, surface(index * 29, 2 + index * 0.4, 0.02) * rot(0, 0, 18), vec(0.55, 0.15 + index % 3 * 0.05, 0.08), color, true)
	end
	for index = 0, 9 do
		put(v, surface(index * 83 + 15, 2.4 + index * 0.75, 0.04) * rot(0, 0, 45), vec(0.17, 0.17, 0.1), if index % 2 == 0 then WHITE else Color3.fromRGB(255, 225, 120), true)
	end
	v:Group("OrbitPlanet", vec(0, 1.8, 0))
	v._joint:SetAttribute("Spin", 0.15)
	for index = 0, 21 do
		put(v, CFrame.new(0, 1.8, 0) * rot(14, 0, -16) * rot(0, index * 16.36, 0) * CFrame.new(0, 0, -1.85), vec(0.5, 0.06, 0.26), if index % 2 == 0 then egg.Pattern else egg.Accent, true, 0.1)
	end
	v:Group()
end

-- Unterkante des Eis liegt auf y = 0
function EggBuilder.Build(eggId: string, scale: number?): Model
	local egg = Config.Eggs[eggId]
	local golden = egg.Neon
	local v = Voxel.new(eggId, scale)

	for index, width in LAYERS do
		local y = (index - 0.5) * LAYER_HEIGHT
		-- Verlauf von dunkel (unten) nach hell (oben)
		local color = egg.Base:Lerp(if index < 5 then DARK else WHITE, math.abs(index - 5) * 0.035)
		v:Box(vec(width, LAYER_HEIGHT, width * 0.5), vec(0, y, 0), color)
		v:Box(vec(width * 0.5, LAYER_HEIGHT, width), vec(0, y, 0), color)
		v:Box(vec(width * 0.82, LAYER_HEIGHT, width * 0.82), vec(0, y, 0), color)
	end
	DECOR[egg.Zone](v, egg, golden)

	if golden then
		-- Zierband, Krone, kreisender Funkenring und Aura
		for index = 0, 7 do
			put(v, surface(index * 45, 1.9, 0.02) * rot(0, 0, 45), vec(0.26, 0.26, 0.12), Color3.fromRGB(255, 245, 190), true)
			local height = if index % 2 == 0 then 0.5 else 0.3
			put(v, CFrame.new(0, 3.42, 0) * rot(0, index * 45, 0) * CFrame.new(0, height / 2, -0.52), vec(0.24, height, 0.12), Color3.fromRGB(255, 235, 130), true)
		end
		v:Group("OrbitRing", vec(0, 1.7, 0))
		v._joint:SetAttribute("Spin", -0.3)
		for index = 0, 7 do
			put(v, CFrame.new(0, 1.7, 0) * rot(0, index * 45, 0) * CFrame.new(0, math.sin(index * 1.57) * 0.3, -1.95) * rot(45, 0, 45), vec(0.2, 0.2, 0.2), if index % 2 == 0 then egg.Accent else Color3.fromRGB(255, 240, 160), true)
		end
		v:Group()
		local aura = v:Box(vec(2.6, 3.2, 2.6), vec(0, 1.8, 0), egg.Base, { Transparency = 1, Name = "AuraPart" })
		v:Sparkle(aura, egg.Base, 14)
		v:Glow(aura, egg.Base, 11, 1.6)
	end
	return v.Model
end

return EggBuilder
