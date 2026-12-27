--!strict
-- Bühne der Schlupf-Animation: runder Boden, Himmel und ein eigener Look je Welt.
-- Alle Bilder hängen nur vom übergebenen Fortschritt (0 bis 1) ab; den Ablauf macht UI/Reveal.luau.
local Workspace = game:GetService("Workspace")

local RevealStage = {}
RevealStage.__index = RevealStage

local rgb, vec, cf, turn = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local WHITE = rgb(255, 255, 255)
local FLOOR = -0.6 -- Oberkante des grossen Bodens, das Podest in der Mitte liegt auf 0
local WALL = 54

type Put = (size: Vector3, at: CFrame, color: Color3, neon: boolean?) -> ()
type Look = {
	Floor: { Color3 }, Low: Color3, High: Color3, -- Boden, Himmel unten und oben
	Glow: Color3, Shell: { Color3 }, -- Ring und Riesenei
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
		Floor = { rgb(74, 160, 62), rgb(98, 190, 74) }, Low = rgb(40, 120, 110), High = rgb(16, 34, 74), Glow = rgb(170, 255, 90), Shell = { rgb(110, 210, 80), rgb(76, 176, 66), rgb(255, 230, 90) },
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
		Floor = { rgb(214, 140, 176), rgb(240, 178, 206) }, Low = rgb(190, 80, 140), High = rgb(48, 20, 72), Glow = rgb(255, 150, 210), Shell = { rgb(255, 176, 212), rgb(255, 130, 186), rgb(255, 240, 246) },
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
		Floor = { rgb(214, 170, 96), rgb(236, 196, 120) }, Low = rgb(220, 120, 50), High = rgb(70, 26, 54), Glow = rgb(255, 214, 80), Shell = { rgb(236, 190, 100), rgb(206, 150, 70), rgb(60, 190, 200) },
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
		Floor = { rgb(255, 160, 210), rgb(255, 214, 234) }, Low = rgb(240, 90, 170), High = rgb(74, 30, 110), Glow = rgb(255, 120, 200), Shell = { rgb(255, 130, 190), rgb(255, 255, 255), rgb(120, 220, 255) },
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
		Floor = { rgb(120, 176, 226), rgb(168, 212, 246) }, Low = rgb(40, 130, 190), High = rgb(10, 24, 66), Glow = rgb(110, 240, 255), Shell = { rgb(120, 214, 255), rgb(70, 160, 240), rgb(220, 248, 255) },
		Spike = shard({ rgb(110, 206, 255), rgb(70, 160, 240), rgb(170, 232, 255) }, rgb(230, 255, 255)),
	},
	Reef = {
		Floor = { rgb(40, 110, 176), rgb(60, 140, 200) }, Low = rgb(20, 130, 170), High = rgb(6, 20, 70), Glow = rgb(70, 255, 220), Shell = { rgb(255, 120, 100), rgb(255, 170, 90), rgb(80, 220, 210) },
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
		Floor = { rgb(60, 46, 54), rgb(80, 60, 66) }, Low = rgb(200, 60, 24), High = rgb(40, 8, 20), Glow = rgb(255, 120, 30), Shell = { rgb(66, 48, 56), rgb(90, 60, 62), rgb(48, 34, 44) },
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
		Floor = { rgb(52, 74, 96), rgb(66, 94, 110) }, Low = rgb(30, 120, 120), High = rgb(24, 12, 60), Glow = rgb(90, 255, 200), Shell = { rgb(190, 80, 220), rgb(130, 60, 200), rgb(110, 255, 210) },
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
		Floor = { rgb(90, 70, 170), rgb(120, 94, 206) }, Low = rgb(130, 60, 200), High = rgb(24, 12, 70), Glow = rgb(210, 140, 255), Shell = { rgb(170, 110, 255), rgb(120, 80, 230), rgb(255, 150, 240) },
		Spike = shard({ rgb(170, 110, 255), rgb(255, 120, 220), rgb(110, 120, 255) }, rgb(255, 230, 255)),
	},
	Cosmos = {
		Floor = { rgb(48, 34, 104), rgb(66, 48, 136) }, Low = rgb(90, 30, 140), High = rgb(8, 6, 30), Glow = rgb(160, 120, 255), Shell = { rgb(56, 36, 120), rgb(90, 50, 170), rgb(255, 210, 90) },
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

type Bit = { Part: BasePart, At: CFrame }
type Spike = { Bits: { Bit }, Base: CFrame, Delay: number, Height: number }

-- 0 -> 1 mit kleinem Überschwung
local function back(x: number): number
	return 1 + 2.4 * (x - 1) ^ 3 + 1.4 * (x - 1) ^ 2
end

local function growSpike(stage: any, folder: Instance, base: CFrame, height: number, variant: number, delay: number): Spike
	local spike: Spike = { Bits = {}, Base = base, Delay = delay, Height = height }
	stage.Look.Spike(function(size, at, color, neon)
		table.insert(spike.Bits, { Part = block(folder, size, stage.Origin * base * at, color, neon), At = at })
	end, height, variant)
	return spike
end

-- origin: Mitte des Podests, das Pet blickt nach -Z zur Kamera
function RevealStage.new(origin: CFrame, zoneId: string): any
	local look = LOOKS[zoneId] or LOOKS.Meadow
	local folder = Instance.new("Folder")
	folder.Name = "RevealStage"
	folder.Parent = Workspace
	local random = Random.new(#zoneId * 7 + 3)
	local self = setmetatable({
		Folder = folder, Origin = origin, Look = look, Glow = look.Glow, Rays = {}, Lights = {}, RingParts = {}, Aurora = {}, Spikes = {}, Shell = {}, Core = {}, Beams = {}, Dust = {}, Seal = {},
	}, RevealStage) :: any

	-- Schachbrett-Boden und Podest
	for x = -6, 6 do
		for z = -6, 6 do
			if x * x + z * z <= 40 then
				block(folder, vec(8.6, 1, 8.6), origin * cf(x * 8.6, FLOOR - 0.5, z * 8.6), look.Floor[(x + z) % 2 + 1])
			end
		end
	end
	for index, ring in { { 7.4, shade(look.Floor[1], 0.45) }, { 5.6, shade(look.Floor[2], 0.2) } } :: { { any } } do
		for step = 0, 3 do
			block(folder, vec(ring[1] * 2, 0.6, ring[1] * 0.83), origin * cf(0, -0.9 + index * 0.3, 0) * turn(0, step * math.pi / 4, 0), ring[2])
		end
	end
	for index = 0, 15 do
		table.insert(self.Lights, block(folder, vec(0.9, 0.5, 0.9), origin * turn(0, index * math.pi / 8, 0) * cf(0, -0.2, -6.7), WHITE, true))
	end

	-- Himmel: drei Bänder ringsum, Decke, Sterne und Polarlicht
	for index = 0, 17 do
		local wall = origin * turn(0, index * math.pi / 9, 0)
		for band = 0, 2 do
			block(folder, vec(20, 25, 1), wall * cf(0, 6 + band * 24.8, -WALL), look.Low:Lerp(look.High, ({ 0.25, 0.65, 0.95 })[band + 1]))
		end
	end
	block(folder, vec(WALL * 2.2, 1, WALL * 2.2), origin * cf(0, 68, 0), look.High)
	for _ = 1, 46 do
		local size = random:NextNumber(0.25, 0.8)
		block(folder, vec(size, size, size), origin * turn(0, random:NextNumber(0, 6.28), 0) * cf(0, random:NextNumber(14, 62), -WALL + 2) * turn(0, 0, 0.78), look.Glow:Lerp(WHITE, 0.7), true)
	end
	for index = 0, 21 do
		table.insert(self.Aurora, block(folder, vec(6, 16, 0.4), origin, look.Glow:Lerp(look.Low, index % 3 * 0.25), true, 0.86))
	end
	-- Landschaft am Rand
	for index = 0, 11 do
		local at = turn(0, (index + 0.5) * math.pi / 6, 0) * cf(0, FLOOR, -random:NextNumber(36, 46)) * turn(0, random:NextNumber(0, 6), 0)
		growSpike(self, folder, at, random:NextNumber(12, 20), index, 0)
	end

	for index = 0, 11 do
		table.insert(self.Rays, { Part = block(folder, vec(if index % 2 == 0 then 5 else 3, 60, 0.4), origin, WHITE, true, 1), Angle = index * math.pi / 6 })
	end
	for _ = 0, 39 do
		table.insert(self.RingParts, block(folder, vec(1, 0.2, 0.3), origin, look.Glow, true, 1))
	end
	return self
end

-- Polarlicht, Lichter am Podest und Strahlen hinter dem Pet. power 0: keine Strahlen
function RevealStage.Paint(self: any, color: Color3, time: number, power: number)
	local origin = self.Origin
	for index, strip in self.Aurora do
		local wave = math.sin(time * 0.7 + index * 0.9)
		strip.CFrame = origin * turn(0, index * math.pi / 11 + time * 0.03, 0) * cf(0, 34 + wave * 4 + index % 3 * 6, -WALL + 3)
		strip.Transparency = 0.84 + wave * 0.08
	end
	for index, ray in self.Rays do
		ray.Part.Color = color:Lerp(WHITE, if index % 2 == 0 then 0.45 else 0.1)
		ray.Part.Transparency = if power <= 0 then 1 else 0.92 - 0.3 * power
		ray.Part.CFrame = origin * cf(0, 3, 30 + index * 0.05) * turn(0, 0, ray.Angle + time * (0.25 + power)) * cf(0, 33, 0)
	end
	for index, light in self.Lights do
		light.Color = if (index + math.floor(time * (4 + power * 10))) % 4 == 0 then WHITE else color
	end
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
	if #self.Beams == 0 then
		for _ = 1, 10 do
			table.insert(self.Beams, block(self.Folder, vec(0.2, 1, 0.2), self.Origin, self.Glow:Lerp(WHITE, 0.6), true, 1))
		end
	end
	for index, beam in self.Beams do
		local share = math.clamp(progress * 13 - 2 - index, 0, 1)
		local length = share * (5 + index % 3 * 2.5)
		beam.Size = vec(0.12 + share * 0.3, math.max(0.05, length), 0.12 + share * 0.3)
		beam.Transparency = if share <= 0 then 1 else 0.35
		beam.CFrame = self.Origin * cf(0, height, 0) * turn(0, index * 2.4 + time * 0.8, 0) * turn(0, 0, 0.5 + index * 0.71 % 1.9) * cf(0, length / 2, 0)
	end
end

-- Umriss zerfällt in Würfel: sie wirbeln hoch, sammeln sich zu einem Stern und stürzen auf den Boden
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
		local size = if progress >= 1 then 0.01 else bit.Size * (1 - rise * 0.75)
		bit.Part.Size = vec(size, size, size)
		bit.Part.CFrame = self.Origin * cf(spot) * turn(own * 6, own * 5, 0)
		bit.Part.Color = from:Lerp(to, own)
		bit.Part.Transparency = if progress >= 1 then 1 else 0
	end
	-- der Stern: wächst oben, fällt am Schluss
	if not self.Star then
		self.Star = {}
		for index = 0, 3 do
			table.insert(self.Star, { Part = block(self.Folder, vec(1, 1, 1), self.Origin, WHITE, true), Angle = index * math.pi / 4 })
		end
	end
	local grown = math.clamp((progress - 0.35) / 0.4, 0, 1)
	local fall = math.clamp((progress - 0.82) / 0.18, 0, 1)
	for index, arm in self.Star do
		local long = (if index % 2 == 1 then 3.6 else 1.9) * grown
		arm.Part.Size = vec(math.max(0.02, long), 0.3 * grown + 0.02, 0.3 * grown + 0.02)
		arm.Part.CFrame = self.Origin * cf(0, 9 - fall * fall * 9, 0) * turn(0, 0, arm.Angle)
		arm.Part.Transparency = if progress >= 1 or grown <= 0 then 1 else 0
		arm.Part.Color = to:Lerp(WHITE, 0.6)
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

local LAYERS = { 2.4, 3.3, 3.9, 4.1, 4, 3.7, 3.2, 2.5, 1.7, 0.8 } -- Halbmesser des Rieseneis von unten nach oben

-- Riesenei. rise: aus dem Boden wachsen, crack: Schale öffnet sich und das Licht darin wird sichtbar, burst: sie fliegt davon
function RevealStage.Giant(self: any, rise: number, crack: number, burst: number, time: number, color: Color3)
	if #self.Shell == 0 then
		local random = Random.new(5)
		for layer, radius in LAYERS do
			local count = math.max(4, math.floor(radius * 3))
			for index = 0, count - 1 do
				local pick = if layer % 4 == 0 then 3 elseif (index + layer) % 2 == 0 then 1 else 2
				table.insert(self.Shell, {
					Part = block(self.Folder, vec(2 * math.pi * radius / count + 0.16, 1.04, 0.7), self.Origin, self.Look.Shell[pick]),
					Size = vec(2 * math.pi * radius / count + 0.16, 1.04, 0.7), Angle = (index + layer % 2 * 0.5) * 2 * math.pi / count, Radius = radius, Y = layer - 0.5, Loose = random:NextNumber(0.35, 1), Spin = random:NextNumber(-5, 5),
				})
			end
			for step = 0, 1 do
				local wide = radius * 1.5
				table.insert(self.Core, { Part = block(self.Folder, vec(wide, 1.02, wide), self.Origin, color, true), Turn = step * math.pi / 4, Y = layer - 0.5 })
			end
		end
	end
	local sink = (1 - (if rise <= 0 then 0 else back(rise))) * -11
	local pulse = 1 + math.sin(time * 9) * 0.02 * (1 + crack)
	local shake = math.sin(time * 61) * crack * 0.1
	local gap = 1 - crack * crack * 0.34 -- schrumpfende Schalen geben leuchtende Fugen frei
	for _, tile in self.Shell do
		tile.Part.Size = vec(tile.Size.X * gap, tile.Size.Y * gap, 0.7)
		local open = crack * crack * tile.Loose * 0.5
		local away = burst * (10 + tile.Loose * 22)
		tile.Part.CFrame = self.Origin * cf(shake, sink + tile.Y * pulse + burst * (tile.Y - 2.5) * 2.4 - burst * burst * 7, 0) * turn(0, tile.Angle, 0)
			* cf(0, 0, -(tile.Radius * pulse + open + away)) * turn(open * 0.3 * tile.Spin / 5 + burst * tile.Spin, burst * tile.Spin, 0)
		tile.Part.Transparency = if rise <= 0 or burst >= 1 then 1 else math.max(0, burst * 2 - 1)
	end
	for _, core in self.Core do
		core.Part.CFrame = self.Origin * cf(shake, sink + core.Y * pulse, 0) * turn(0, core.Turn, 0)
		core.Part.Color = color:Lerp(WHITE, crack * 0.75)
		core.Part.Transparency = if rise <= 0 or burst > 0 then 1 else 0
	end
end

-- Säule aus Licht vom Himmel auf das Riesenei
function RevealStage.Pillar(self: any, width: number, color: Color3)
	if not self.Column then
		self.Column = { block(self.Folder, vec(1, 1, 1), self.Origin, color, true), block(self.Folder, vec(1, 1, 1), self.Origin, WHITE, true) }
	end
	for index, part in self.Column do
		local wide = math.max(0.05, width * (if index == 1 then 1 else 0.5))
		part.Size = vec(wide, 68, wide)
		part.CFrame = self.Origin * cf(0, 34, 0) * turn(0, width, 0)
		part.Transparency = if width <= 0 then 1 elseif index == 1 then 0.6 else 0.25
		part.Color = if index == 1 then color else WHITE
	end
end

function RevealStage.Destroy(self: any)
	self.Folder:Destroy()
end

return RevealStage
