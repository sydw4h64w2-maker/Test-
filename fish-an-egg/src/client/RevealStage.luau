--!strict
-- Bühne der Schlupf-Animation: runder Boden, Himmel und ein eigener Look je Welt. Das Finale steht in RevealFinales.luau.
-- Alle Bilder hängen nur vom übergebenen Fortschritt (0 bis 1) ab; den Ablauf macht UI/Reveal.luau.
local Workspace = game:GetService("Workspace")

local Finales = require(script.Parent.RevealFinales)
local Fx = require(script.Parent.RevealFx)
local Starts = require(script.Parent.RevealOpenings)

local RevealStage = {}
RevealStage.__index = RevealStage

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local WHITE = rgb(255, 255, 255)
local FLOOR = -0.6 -- Oberkante des grossen Bodens, das Podest in der Mitte liegt auf 0
local WALL = 54

type Put = (size: Vector3, at: CFrame, color: Color3, neon: boolean?) -> ()
type Look = {
	Floor: { Color3 }, Low: Color3, High: Color3, -- Boden, Himmel unten und oben
	Glow: Color3, -- Ring und Licht
	Spike: (put: Put, height: number, variant: number) -> (), -- was aus dem Boden schiesst, y = 0 ist der Boden
}

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(), amount)
end

-- Kristall: drei Stufen, die oben spitz zulaufen
local function shard(colors: { Color3 }, tip: Color3): (Put, number, number) -> ()
	return function(put, height, variant)
		local wide = 0.7 + height * 0.13
		local color = colors[variant % #colors + 1]
		put(vec(wide, height * 0.62, wide), cf(0, height * 0.31, 0) * turn(0, math.pi / 4, 0), color)
		put(vec(wide * 0.68, height * 0.3, wide * 0.68), cf(0, height * 0.72, 0) * turn(0, math.pi / 4, 0), color:Lerp(WHITE, 0.25))
		put(vec(wide * 0.34, height * 0.2, wide * 0.34), cf(0, height * 0.92, 0) * turn(0, math.pi / 4, 0), tip, true)
		put(vec(wide * 0.6, height * 0.34, wide * 0.6), cf(wide * 0.8, height * 0.15, 0.2) * turn(0, 0.4, -0.35), shade(color, 0.15))
	end
end

local LOOKS: { [string]: Look } = {
	Meadow = {
		Floor = { rgb(74, 160, 62), rgb(98, 190, 74) }, Low = rgb(40, 120, 110), High = rgb(16, 34, 74), Glow = rgb(170, 255, 90),
		Spike = function(put, height, variant)
			local petal = ({ rgb(255, 110, 150), rgb(255, 210, 70), rgb(140, 170, 255) })[variant % 3 + 1]
			put(vec(0.5, height * 0.8, 0.5), cf(0, height * 0.4, 0), rgb(66, 150, 54))
			put(vec(1.7, 0.3, 0.8), cf(0.8, height * 0.36, 0) * turn(0, 0, 0.5), rgb(110, 205, 70))
			put(vec(1.5, 0.3, 0.8), cf(-0.7, height * 0.5, 0) * turn(0, 0, -0.5), rgb(110, 205, 70))
			for index = 0, 3 do
				put(vec(3, 0.45, 1), cf(0, height * 0.82, 0) * turn(0, index * math.pi / 4, 0), petal)
			end
			put(vec(1.1, 0.8, 1.1), cf(0, height * 0.82 + 0.2, 0), rgb(255, 236, 120), true)
		end,
	},
	Sakura = {
		Floor = { rgb(214, 140, 176), rgb(240, 178, 206) }, Low = rgb(190, 80, 140), High = rgb(48, 20, 72), Glow = rgb(255, 150, 210),
		Spike = function(put, height, variant)
			local lean = if variant % 2 == 0 then 0.25 else -0.25
			put(vec(0.8, height * 0.6, 0.8), cf(0, height * 0.28, 0) * turn(0, 0, lean * 0.5), rgb(96, 58, 52))
			put(vec(0.5, height * 0.35, 0.5), cf(lean * 3, height * 0.55, 0) * turn(0, 0, -lean * 2), rgb(96, 58, 52))
			put(vec(2.8, 1.5, 2.6), cf(-lean, height * 0.72, 0), rgb(255, 150, 196))
			put(vec(2, 1.3, 2), cf(lean * 4, height * 0.82, 0.3), rgb(255, 184, 216))
			put(vec(1.5, 1, 1.6), cf(0, height * 0.95, -0.2), rgb(255, 214, 234))
		end,
	},
	Desert = {
		Floor = { rgb(214, 170, 96), rgb(236, 196, 120) }, Low = rgb(220, 120, 50), High = rgb(70, 26, 54), Glow = rgb(255, 214, 80),
		Spike = function(put, height, variant)
			put(vec(2.2, 0.6, 2.2), cf(0, 0.3, 0), rgb(176, 126, 66))
			put(vec(1.5, height * 0.8, 1.5), cf(0, height * 0.4, 0), rgb(222, 176, 100))
			for index = 1, 3 do
				put(vec(1.62, 0.28, 1.62), cf(0, height * 0.2 * index, 0), if (index + variant) % 2 == 0 then rgb(40, 190, 200) else rgb(255, 214, 80), true)
			end
			put(vec(1.1, height * 0.12, 1.1), cf(0, height * 0.85, 0), rgb(255, 206, 70))
			put(vec(0.6, height * 0.1, 0.6), cf(0, height * 0.95, 0), rgb(255, 240, 160), true)
		end,
	},
	Candy = {
		Floor = { rgb(255, 160, 210), rgb(255, 214, 234) }, Low = rgb(240, 90, 170), High = rgb(74, 30, 110), Glow = rgb(255, 120, 200),
		Spike = function(put, height, variant)
			local red = ({ rgb(240, 60, 90), rgb(90, 200, 255), rgb(170, 110, 255) })[variant % 3 + 1]
			for index = 0, 5 do
				put(vec(0.8, height * 0.13, 0.8), cf(0, height * (0.065 + index * 0.13), 0), if index % 2 == 0 then red else WHITE)
			end
			if variant % 2 == 0 then
				put(vec(1.6, 0.8, 0.8), cf(0.5, height * 0.82, 0), red)
				put(vec(0.8, 0.9, 0.8), cf(1.6, height * 0.78, 0), WHITE)
			else
				for index = 0, 3 do
					put(vec(3 - index * 0.75, 3 - index * 0.75, 0.7 + index * 0.15), cf(0, height * 0.86, 0) * turn(0, 0, index * 0.4), if index % 2 == 0 then red else WHITE)
				end
			end
		end,
	},
	Snow = {
		Floor = { rgb(120, 176, 226), rgb(168, 212, 246) }, Low = rgb(40, 130, 190), High = rgb(10, 24, 66), Glow = rgb(110, 240, 255),
		Spike = function(put, height, variant)
			put(vec(0.7, height * 0.3, 0.7), cf(0, height * 0.15, 0), rgb(104, 72, 60))
			for step = 0, 3 do
				local wide = (3.4 - step * 0.8) * (0.7 + height * 0.05)
				put(vec(wide, height * 0.13, wide), cf(0, height * (0.32 + step * 0.17), 0) * turn(0, step * 0.5 + variant, 0), rgb(44, 110, 130))
				put(vec(wide * 0.86, height * 0.06, wide * 0.86), cf(0, height * (0.41 + step * 0.17), 0) * turn(0, step * 0.5 + variant, 0), rgb(236, 248, 255))
			end
			put(vec(0.6, 0.6, 0.6), cf(0, height, 0) * turn(0, 0, math.pi / 4), ({ rgb(120, 240, 255), rgb(255, 220, 110) })[variant % 2 + 1], true)
		end,
	},
	Reef = {
		Floor = { rgb(40, 110, 176), rgb(60, 140, 200) }, Low = rgb(20, 130, 170), High = rgb(6, 20, 70), Glow = rgb(70, 255, 220),
		Spike = function(put, height, variant)
			local color = ({ rgb(255, 100, 110), rgb(255, 160, 70), rgb(200, 100, 255) })[variant % 3 + 1]
			put(vec(1, height * 0.6, 1), cf(0, height * 0.3, 0), color)
			for side = -1, 1, 2 do
				local y = height * (if side == 1 then 0.42 else 0.56)
				put(vec(1.5, 0.7, 0.8), cf(side, y, 0), shade(color, 0.12))
				put(vec(0.75, height * 0.32, 0.75), cf(side * 1.6, y + height * 0.14, 0), color)
				put(vec(0.95, 0.5, 0.95), cf(side * 1.6, y + height * 0.31, 0), color:Lerp(WHITE, 0.6), true)
			end
			put(vec(1.2, 0.5, 1.2), cf(0, height * 0.62, 0), color:Lerp(WHITE, 0.6), true)
		end,
	},
	Volcano = {
		Floor = { rgb(60, 46, 54), rgb(80, 60, 66) }, Low = rgb(200, 60, 24), High = rgb(40, 8, 20), Glow = rgb(255, 120, 30),
		Spike = function(put, height, variant)
			local wide = 1.1 + height * 0.1
			put(vec(wide * 1.2, height * 0.4, wide * 1.2), cf(0, height * 0.2, 0) * turn(0, variant, 0), rgb(56, 42, 50))
			put(vec(wide * 0.85, height * 0.45, wide * 0.85), cf(0.1, height * 0.55, 0) * turn(0, variant + 0.5, 0), rgb(76, 56, 60))
			put(vec(wide * 0.5, height * 0.25, wide * 0.5), cf(0, height * 0.86, 0) * turn(0, variant, 0), rgb(255, 110, 24), true)
			put(vec(0.35, height * 0.7, 0.3), cf(0, height * 0.38, -wide * 0.6), rgb(255, 170, 50), true)
			put(vec(0.3, height * 0.5, 0.35), cf(wide * 0.6, height * 0.3, 0), rgb(255, 90, 20), true)
		end,
	},
	Mushroom = {
		Floor = { rgb(52, 74, 96), rgb(66, 94, 110) }, Low = rgb(30, 120, 120), High = rgb(24, 12, 60), Glow = rgb(90, 255, 200),
		Spike = function(put, height, variant)
			local cap = ({ rgb(200, 70, 220), rgb(60, 200, 210), rgb(240, 80, 110) })[variant % 3 + 1]
			put(vec(0.9, height * 0.75, 0.9), cf(0, height * 0.37, 0), rgb(226, 214, 200))
			put(vec(3.4, 0.7, 3.4), cf(0, height * 0.75, 0), cap)
			put(vec(2.5, 0.7, 2.5), cf(0, height * 0.75 + 0.6, 0), cap:Lerp(WHITE, 0.15))
			put(vec(1.4, 0.5, 1.4), cf(0, height * 0.75 + 1.1, 0), cap:Lerp(WHITE, 0.3))
			put(vec(2.6, 0.2, 2.6), cf(0, height * 0.75 - 0.42, 0), rgb(150, 255, 220), true)
			put(vec(0.6, 0.6, 0.2), cf(0.8, height * 0.75, -1.7), WHITE, true)
			put(vec(0.45, 0.45, 0.2), cf(-0.9, height * 0.75 + 0.1, -1.7), WHITE, true)
		end,
	},
	Crystal = {
		Floor = { rgb(90, 70, 170), rgb(120, 94, 206) }, Low = rgb(130, 60, 200), High = rgb(24, 12, 70), Glow = rgb(210, 140, 255),
		Spike = shard({ rgb(170, 110, 255), rgb(255, 120, 220), rgb(110, 120, 255) }, rgb(255, 230, 255)),
	},
	Cosmos = {
		Floor = { rgb(48, 34, 104), rgb(66, 48, 136) }, Low = rgb(90, 30, 140), High = rgb(8, 6, 30), Glow = rgb(160, 120, 255),
		Spike = function(put, height, variant)
			local star = ({ rgb(255, 214, 90), rgb(120, 230, 255), rgb(255, 130, 230) })[variant % 3 + 1]
			put(vec(1.2, height * 0.55, 1.2), cf(0, height * 0.27, 0) * turn(0, math.pi / 4, 0), rgb(54, 38, 116))
			put(vec(0.7, height * 0.25, 0.7), cf(0, height * 0.62, 0) * turn(0, math.pi / 4, 0), rgb(100, 70, 190))
			for index = 0, 2 do
				put(vec(2.1, 0.5, 0.5), cf(0, height * 0.88, 0) * turn(0, 0, index * math.pi / 3), star, true)
			end
			put(vec(2.6, 0.16, 0.5), cf(0, height * 0.6, 0) * turn(0, variant, 0.3), star, true)
			put(vec(0.5, 0.16, 2.6), cf(0, height * 0.6, 0) * turn(0.3, variant, 0), star, true)
		end,
	},
}
RevealStage.Looks = LOOKS

-- Oberfläche des Bodens und wie stark er spiegelt
local GROUND: { [string]: { Material: Enum.Material, Shine: number } } = {
	Meadow = { Material = Enum.Material.Grass, Shine = 0 }, Sakura = { Material = Enum.Material.Marble, Shine = 0.08 }, Desert = { Material = Enum.Material.Sandstone, Shine = 0 },
	Candy = { Material = Enum.Material.SmoothPlastic, Shine = 0.12 }, Snow = { Material = Enum.Material.Ice, Shine = 0.12 }, Reef = { Material = Enum.Material.Sand, Shine = 0.05 },
	Volcano = { Material = Enum.Material.Basalt, Shine = 0 }, Mushroom = { Material = Enum.Material.Slate, Shine = 0.05 }, Crystal = { Material = Enum.Material.Foil, Shine = 0.15 },
	Cosmos = { Material = Enum.Material.SmoothPlastic, Shine = 0.25 },
}

local function block(parent: Instance, size: Vector3, at: CFrame, color: Color3, neon: boolean?, transparency: number?): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.Parent = parent
	return part
end

-- Scheibe, die flach liegt
local function plate(parent: Instance, radius: number, height: number, at: CFrame, color: Color3, neon: boolean?): BasePart
	local part = block(parent, vec(height, radius * 2, radius * 2), at * turn(0, 0, math.pi / 2), color, neon) :: any
	part.Shape = Enum.PartType.Cylinder
	return part
end

type Bit = { Part: BasePart, At: CFrame }
type Spike = { Bits: { Bit }, Base: CFrame, Delay: number, Height: number }

-- 0 -> 1 mit kleinem Überschwung
local function back(x: number): number
	return 1 + 2.4 * (x - 1) ^ 3 + 1.4 * (x - 1) ^ 2
end

local function growSpike(stage: any, folder: Instance, base: CFrame, height: number, variant: number, delay: number): Spike
	local spike: Spike = { Bits = {}, Base = base, Delay = delay, Height = height }
	stage.Look.Spike(function(size, at, color, neon)
		local part = block(folder, size, stage.Origin * base * at, color, neon)
		part.CastShadow = not neon
		table.insert(spike.Bits, { Part = part, At = at })
	end, height, variant)
	return spike
end

-- origin: Mitte des Podests, das Pet blickt nach -Z zur Kamera
function RevealStage.new(origin: CFrame, zoneId: string, golden: boolean): any
	local look = LOOKS[zoneId] or LOOKS.Meadow
	local folder = Instance.new("Folder")
	folder.Name = "RevealStage"
	folder.Parent = Workspace
	local random = Random.new(#zoneId * 7 + 3)
	local self = setmetatable({
		Folder = folder, Origin = origin, Look = look, Glow = look.Glow, Kind = if golden then "Golden" elseif LOOKS[zoneId] then zoneId else "Meadow", Lights = {}, RingParts = {}, Spikes = {}, Dust = {}, Seal = {}, Tiles = {}, Walls = {}, Air = {}, Lightning = {}, Signs = {}, Trims = {}, Moon = {},
	}, RevealStage) :: any

	self.Fx = Fx.new(folder, origin, look.Glow, look.Low, Starts.Weather[self.Kind].Colors)
	local ground = GROUND[zoneId] or GROUND.Meadow

	-- Schachbrett-Boden, durch die Fugen leuchtet es herauf; darauf das Podest
	self.Under = plate(folder, 52, 1, origin * cf(0, FLOOR - 0.9, 0), look.Glow, true)
	for x = -6, 6 do
		for z = -6, 6 do
			if x * x + z * z <= 40 then
				local at = vec(x * 8.6, FLOOR - 0.5, z * 8.6)
				-- dick genug, dass in der Bodenwelle keine Lücken entstehen
				table.insert(self.Tiles, { Part = block(folder, vec(8.36, 5, 8.36), origin * cf(at - vec(0, 2, 0)), look.Floor[(x + z) % 2 + 1]), At = at - vec(0, 2, 0), Far = vec(at.X, 0, at.Z).Magnitude })
				local tile = self.Tiles[#self.Tiles].Part
				tile.Material = ground.Material
				tile.Reflectance = ground.Shine
			end
		end
	end
	plate(folder, 7.9, 0.5, origin * cf(0, -0.66, 0), shade(look.Floor[1], 0.6))
	table.insert(self.Trims, plate(folder, 7.5, 0.5, origin * cf(0, -0.6, 0), look.Glow, true))
	plate(folder, 7.3, 0.5, origin * cf(0, -0.52, 0), shade(look.Floor[1], 0.5))
	table.insert(self.Trims, plate(folder, 5.9, 0.5, origin * cf(0, -0.28, 0), look.Glow, true))
	local top = plate(folder, 5.7, 0.5, origin * cf(0, -0.25, 0), shade(look.Floor[2], 0.25))
	top.Reflectance = 0.12
	for index = 0, 15 do
		table.insert(self.Lights, block(folder, vec(0.8, 0.4, 0.5), origin * turn(0, index * math.pi / 8, 0) * cf(0, -0.22, -6.6), WHITE, true))
	end

	-- Himmel: Verlauf aus zehn Bändern, unten glüht der Horizont; Decke, Mond und Sterne
	for index = 0, 17 do
		local wall = origin * turn(0, index * math.pi / 9, 0)
		for band = 0, 9 do
			local share = band / 9
			local tone = look.Low:Lerp(look.Glow, 0.4 * (1 - share) ^ 5):Lerp(look.High, math.min(1, share * 1.35) ^ 0.8)
			table.insert(self.Walls, { Part = block(folder, vec(20, 7.7, 1), wall * cf(0, 0.4 + band * 7.6, -WALL), tone), Color = tone, Band = share })
		end
	end
	for index, ring in { { 15, 0.1, 46.6 }, { 18.5, 0.82, 47 }, { 23, 0.9, 47.4 } } do
		local disc = plate(folder, ring[1], 0.2, origin * cf(0, 21, ring[3]) * turn(math.pi / 2, 0, 0), look.Glow:Lerp(WHITE, 0.55):Lerp(look.Low, index * 0.12), true)
		disc.Transparency = ring[2]
		table.insert(self.Moon, { Part = disc, Color = disc.Color })
	end
	block(folder, vec(WALL * 2.2, 1, WALL * 2.2), origin * cf(0, 68, 0), look.High)
	for _ = 1, 46 do
		local size = random:NextNumber(0.25, 0.8)
		block(folder, vec(size, size, size), origin * turn(0, random:NextNumber(0, 6.28), 0) * cf(0, random:NextNumber(14, 62), -WALL + 2) * turn(0, 0, 0.78), look.Glow:Lerp(WHITE, 0.7), true)
	end
	-- Landschaft am Rand
	for index = 0, 11 do
		local at = turn(0, (index + 0.5) * math.pi / 6, 0) * cf(0, FLOOR, -random:NextNumber(36, 46)) * turn(0, random:NextNumber(0, 6), 0)
		growSpike(self, folder, at, random:NextNumber(12, 20), index, 0)
	end

	local air = Starts.Weather[self.Kind]
	for index = 1, 80 do
		table.insert(self.Air, block(folder, air.Size, origin, air.Colors[index % #air.Colors + 1], true))
	end
	for _ = 0, 39 do
		table.insert(self.RingParts, block(folder, vec(1, 0.2, 0.3), origin, look.Glow, true, 1))
	end
	return self
end

-- Lichter am Podest und Strahlen hinter dem Pet. power 0: keine Strahlen
function RevealStage.Paint(self: any, color: Color3, time: number, power: number)
	local origin = self.Origin
	local camera = Workspace.CurrentCamera
	self.Fx:Update(color, time, power, if camera then (camera.CFrame.Position - origin.Position).Magnitude else 16)
	self.Under.Color = shade(color, 0.35 + math.sin(time * 3) * 0.15)
	for _, trim in self.Trims do
		trim.Color = color:Lerp(WHITE, 0.2 + math.sin(time * 5) * 0.15)
	end
	for index, light in self.Lights do
		light.Color = if (index + math.floor(time * (4 + power * 10))) % 4 == 0 then WHITE else color
	end
end

-- Wetter der Welt
function RevealStage.Weather(self: any, time: number)
	local air = Starts.Weather[self.Kind]
	for index, part in self.Air do
		local height = (index * 5.3 + time * air.Speed) % 34
		local drift = math.sin(time * 1.3 + index) * air.Sway
		part.CFrame = self.Origin * turn(0, index * 2.4 + time * 0.05, 0) * cf(drift, height, -(6 + index * 7.3 % 38)) * turn(0, index, if air.Sway > 1 then math.sin(time * 2 + index) * 0.6 else 0)
	end
end

-- Druckwelle läuft durch den Boden und hebt die Platten an. progress 1: wieder glatt
function RevealStage.Ripple(self: any, progress: number, power: number)
	local front = progress * 66
	for _, tile in self.Tiles do
		local lift = math.max(0, 1 - math.abs(tile.Far - front) / 11) * power * (1 - progress)
		tile.Part.CFrame = self.Origin * cf(tile.At + vec(0, if tile.Far < 9 then 0 else lift, 0))
	end
end

-- Himmel färbt sich, unten am stärksten
function RevealStage.Sky(self: any, color: Color3, amount: number)
	if amount == self.Painted and color == self.PaintedColor then
		return
	end
	self.Painted, self.PaintedColor = amount, color
	for _, wall in self.Walls do
		wall.Part.Color = wall.Color:Lerp(shade(color, wall.Band * 0.6), math.clamp(amount * (1 - wall.Band * 0.5), 0, 1))
	end
	for _, moon in self.Moon do
		moon.Part.Color = moon.Color:Lerp(color:Lerp(WHITE, 0.3), math.clamp(amount, 0, 1))
	end
end

-- Blitze schlagen rund um das Podest ein, aber nur in stürmischen Welten. count 0: keine
function RevealStage.Bolts(self: any, time: number, count: number, color: Color3)
	if not Starts.Stormy[self.Kind] then
		return
	end
	if #self.Lightning == 0 then
		if count <= 0 then
			return
		end
		for _ = 1, 42 do
			table.insert(self.Lightning, block(self.Folder, vec(0.3, 1, 0.3), self.Origin, color, true, 1))
		end
	end
	local frame = math.floor(time * 7)
	for bolt = 0, 5 do
		local random = Random.new(frame * 13 + bolt)
		local foot = turn(0, random:NextNumber(1.7, 4.6), 0) * vec(0, FLOOR, -random:NextNumber(12, 34))
		local last = foot + vec(random:NextNumber(-8, 8), 44, random:NextNumber(-8, 8))
		for step = 1, 7 do
			local part = self.Lightning[bolt * 7 + step]
			local goal = last:Lerp(foot, 1 / (8 - step)) + (if step < 7 then vec(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3)) else vec(0, 0, 0))
			local wide = 0.5 - time * 7 % 1 * 0.4
			part.Size = vec(wide, wide, (goal - last).Magnitude + 0.2)
			part.CFrame = self.Origin * CFrame.lookAt((last + goal) / 2, goal)
			part.Color = color:Lerp(WHITE, 0.6)
			part.Transparency = if bolt < count then 0 else 1
			last = goal
		end
	end
end

-- Was die Welt mit dem Ei anstellt; gibt die Lage des Eis zurück. nil räumt auf
function RevealStage.Opening(self: any, progress: number?, time: number): CFrame
	if not progress then
		if self.Props then
			self.Props:Destroy()
		end
		return self.Origin
	end
	if not self.Props then
		self.Props = Instance.new("Folder")
		self.Props.Parent = self.Folder
		self.Open = Starts.Openings[self.Kind](function(tone, neon)
			return block(self.Props, vec(1, 1, 1), self.Origin, tone, neon, 1)
		end, function(part, at, size, fade)
			part.Size = vec(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
			part.CFrame = self.Origin * at
			part.Transparency = fade
		end)
	end
	return self.Origin * self.Open(progress, time)
end

-- Leuchtender Ring am Boden
function RevealStage.Ring(self: any, radius: number, transparency: number, color: Color3)
	local count = #self.RingParts
	local y = if radius < 7 then 0.12 else FLOOR + 0.12
	for index, part in self.RingParts do
		part.Size = vec(radius * 2 * math.pi / count + 0.1, 0.2, 0.22 + radius * 0.025)
		part.CFrame = self.Origin * turn(0, index * 2 * math.pi / count, 0) * cf(0, y, -radius)
		part.Transparency = transparency
		part.Color = color
	end
end

-- Lichtstrahlen, die aus dem wackelnden Ei brechen
function RevealStage.Burst(self: any, progress: number, height: number, time: number)
	self.Fx:Burst(progress, height, time, self.Glow)
end

-- Knall mit Funken, Lichtball und Staubwelle; frame: kurzer Schwarz-Weiss-Moment
function RevealStage.Blast(self: any, power: number, color: Color3, height: number, frame: boolean?)
	self.Fx:Blast(power, color, height, frame)
end

-- Energie strömt von allen Seiten in die Mitte, rate 0: aus
function RevealStage.Charge(self: any, rate: number, color: Color3)
	self.Fx:Charge(rate, color)
end

local STYLES = { Meadow = "Rise", Sakura = "Wind", Desert = "Crumble", Candy = "Pop", Snow = "Wind", Reef = "Rise", Volcano = "Crumble", Mushroom = "Pop", Crystal = "Rise", Cosmos = "Wind", Golden = "Pop" }

-- Umriss zerfällt in Würfel, die sich oben sammeln, dann schlägt das Geschoss der Welt ein (RevealOpenings.luau).
-- Rise: sie wirbeln hoch, Wind: grosse Spirale, Crumble: erst rieselt alles zu Boden, Pop: Knall in alle Richtungen
function RevealStage.Dissolve(self: any, progress: number, model: Model?, from: Color3, to: Color3)
	local dust = self.Dust
	if #dust == 0 and model then
		local random = Random.new(4)
		local parts = {}
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") and item.Transparency < 1 then
				table.insert(parts, item)
			end
		end
		for index = 1, if #parts > 0 then 130 else 0 do
			local part = parts[random:NextInteger(1, #parts)]
			local spot = part.CFrame * cf(random:NextNumber(-0.45, 0.45) * part.Size.X, random:NextNumber(-0.45, 0.45) * part.Size.Y, random:NextNumber(-0.45, 0.45) * part.Size.Z)
			table.insert(dust, { Part = block(self.Folder, vec(1, 1, 1), spot, from, true), From = self.Origin:PointToObjectSpace(spot.Position), Size = random:NextNumber(0.16, 0.42), Late = index / 130 * 0.3 })
		end
	end
	for index, bit in dust do
		local own = math.clamp((progress - bit.Late * 0.6) / 0.55, 0, 1)
		local rise = own * own
		local flat = vec(bit.From.X, 0, bit.From.Z) * (1 - rise) + vec(math.cos(index), 0, math.sin(index)) * math.sin(own * math.pi) * 1.6
		local spot = turn(0, rise * 5, 0) * flat + vec(0, bit.From.Y + (9 - bit.From.Y) * rise, 0)
		local style, arc = STYLES[self.Kind], math.sin(own * math.pi)
		if style == "Wind" then
			spot = turn(0, own * 9 + index * 0.02, 0) * (vec(flat.X, 0, flat.Z) + vec(arc * (3 + index % 5), 0, 0)) + vec(0, spot.Y, 0)
		elseif style == "Crumble" then
			local down = math.min(1, own * 2.6)
			local lift = math.clamp(own * 1.7 - 0.7, 0, 1) ^ 2
			spot = (vec(bit.From.X, bit.From.Y * (1 - down * down) + 0.2, bit.From.Z) + vec(math.cos(index), 0, math.sin(index)) * down * (1 + index % 4 * 0.6)):Lerp(vec(0, 9, 0), lift)
		elseif style == "Pop" then
			local tilt = index * 0.7 % 2.4 - 0.4
			spot += vec(math.cos(index * 2.4) * math.cos(tilt), math.sin(tilt), math.sin(index * 2.4) * math.cos(tilt)) * arc * 6
		end
		local size = if progress >= 1 then 0.01 else bit.Size * (1 - rise * 0.6)
		bit.Part.Size = vec(size, size, size)
		bit.Part.CFrame = self.Origin * cf(spot) * turn(own * 6, own * 5, 0)
		bit.Part.Color = from:Lerp(to, own)
		bit.Part.Transparency = if progress >= 1 then 1 else 0
	end
	-- das Geschoss
	local missile = Starts.Missiles[self.Kind]
	if not self.Missile then
		self.Missile = {}
		missile.Shape(function(size, at, color, neon)
			table.insert(self.Missile, { Part = block(self.Folder, size, self.Origin, color, neon, 1), At = at, Size = size })
		end)
	end
	local grown = math.clamp((progress - 0.25) / 0.35, 0, 1)
	local fall = math.clamp((progress - 0.4) / 0.6, 0, 1)
	local spin = progress * 9
	local at: CFrame
	if missile.Path == "Side" then
		at = cf(vec(-26, 22, 14) * (1 - fall ^ 1.6)) * (if self.Kind == "Snow" or self.Kind == "Candy" then turn(0, 0, -spin * 1.4) else cf())
	elseif missile.Path == "Spiral" then
		at = turn(0, fall * 11, 0) * cf(0, 12 * (1 - fall * fall), -6 * (1 - fall)) * turn(0, spin, 0)
	elseif missile.Path == "Below" then
		at = cf(0, -9 + math.sin(math.clamp(progress * 1.1 - 0.1, 0, 1) * math.pi) * 24, 0) * turn(0, spin, 0)
	else
		at = cf(0, 13 - fall * fall * fall * 13, 0) * turn(0, if self.Kind == "Desert" then 0 else spin, 0)
	end
	self.Fx:Fly(if progress < 1 and grown > 0 then at.Position else nil, self.Glow)
	for _, item in self.Missile do
		item.Part.Size = item.Size * math.max(grown, 0.02)
		item.Part.CFrame = self.Origin * at * cf(item.At.Position * grown) * item.At.Rotation
		item.Part.Transparency = if progress >= 1 or grown <= 0 then 1 else 0
	end
end

-- Stacheln der Welt schiessen von innen nach aussen aus dem Boden, dazu ein Siegel aus Lichtlinien.
-- Vorne bleibt eine Gasse für die Kamera frei.
function RevealStage.Erupt(self: any, progress: number, color: Color3)
	if #self.Spikes == 0 then
		local random = Random.new(11)
		for ring, info in { { 10, 9, 3.6 }, { 15.5, 15, 5.6 }, { 22, 19, 8.4 } } do
			local radius, count, height = info[1], info[2], info[3]
			for index = 0, count - 1 do
				local angle = (index + ring * 0.5) * 2 * math.pi / count
				local front = math.abs((angle + math.pi) % (2 * math.pi) - math.pi)
				if front > 0.62 then
					local base = turn(0, angle, 0) * cf(0, FLOOR, -radius - random:NextNumber(-1, 1)) * turn(-0.3 - random:NextNumber(0, 0.15), random:NextNumber(-0.3, 0.3), 0)
					table.insert(self.Spikes, growSpike(self, self.Folder, base, height * random:NextNumber(0.75, 1.25), index + ring, (ring - 1) * 0.22 + random:NextNumber(0, 0.12)))
				end
			end
		end
		for index = 0, 5 do
			for side = 0, 1 do
				table.insert(self.Seal, { Part = block(self.Folder, vec(0.2, 0.14, 1), self.Origin, color, true), Angle = index * math.pi / 3 + side * math.pi / 6, Inner = side == 1 })
			end
		end
	end
	for _, spike in self.Spikes do
		local own = math.clamp((progress - spike.Delay) / 0.3, 0, 1)
		local lift = if own <= 0 then -1.3 else back(own) - 1
		for _, bit in spike.Bits do
			bit.Part.CFrame = self.Origin * spike.Base * cf(0, lift * spike.Height, 0) * bit.At
			bit.Part.Transparency = if own <= 0 then 1 else 0
		end
	end
	for _, line in self.Seal do
		-- aussen ein Sechseck, innen Speichen
		local radius = (if line.Inner then 7.6 else 9.2) * math.min(1, progress * 2.5)
		line.Part.Size = if line.Inner then vec(0.24, 0.14, radius * 0.45) else vec(radius * 1.16, 0.14, 0.24)
		line.Part.CFrame = self.Origin * turn(0, line.Angle, 0) * cf(0, FLOOR + 0.1, -radius)
		line.Part.Color = color
	end
end

-- Das Finale der Welt (RevealFinales.luau)
function RevealStage.Finale(self: any, rise: number, crack: number, burst: number, time: number, color: Color3)
	if not self.Step then
		local shake = 0
		local function add(tone: Color3, neon: boolean?, shape: Enum.PartType?): BasePart
			local part = block(self.Folder, vec(1, 1, 1), self.Origin, tone, neon, 1)
			part.CastShadow = not neon
			if shape then
				(part :: any).Shape = shape
			end
			return part
		end
		local function put(part: BasePart, at: CFrame, size: Vector3, fade: number)
			part.Size = vec(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
			part.CFrame = self.Origin * cf(shake, 0, 0) * at
			part.Transparency = fade
		end
		local step = Finales[self.Kind](add, put)
		self.Step = function(state: Finales.State)
			shake = math.sin(state.Time * 61) * state.Crack * (1 - state.Burst) * 0.1
			step(state)
		end
	end
	self.Step({ Rise = rise, Crack = crack, Burst = burst, Time = time, Color = color })
end

-- Zeichen der Welt aus Licht, kurz bevor es losbricht (RevealOpenings.luau). power 0: weg
function RevealStage.Omen(self: any, power: number, time: number, color: Color3)
	if #self.Signs == 0 then
		if power <= 0 then
			return
		end
		for _ = 1, 64 do
			table.insert(self.Signs, block(self.Folder, vec(1, 1, 1), self.Origin, color, true, 1))
		end
	end
	for index, part in self.Signs do
		if power <= 0 then
			part.Transparency = 1
		else
			local at, size, tone = Starts.Omens[self.Kind](index - 1, power, time)
			part.CFrame = self.Origin * at
			part.Size = vec(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
			part.Color = tone or color:Lerp(WHITE, index % 3 * 0.3)
			part.Transparency = 0.1
		end
	end
end

function RevealStage.Destroy(self: any)
	Fx.Restore()
	self.Folder:Destroy()
end

return RevealStage
