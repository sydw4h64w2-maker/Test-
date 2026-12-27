--!strict
-- Die grosse Zahl beim Schlüpfen: jede Ziffer ist ein eigener, plastischer Buchstabe aus mehreren Schichten
-- (Umrandung, Tiefe, glänzende Front, Lichtstreifen). Ziffern hüpfen beim Wechsel, am Ende läuft eine Welle durch.
local Theme = require(script.Parent.Theme)

local Counter = { RainbowFrom = 1_000_000 }
Counter.__index = Counter

-- Farbe je Höhe: 1, 10, 100, 1.000 ... dazwischen fliessend
local HEAT = {
	Color3.fromRGB(244, 247, 255), Color3.fromRGB(96, 236, 88), Color3.fromRGB(56, 176, 255), Color3.fromRGB(172, 88, 255),
	Color3.fromRGB(255, 84, 190), Color3.fromRGB(255, 186, 30), Color3.fromRGB(255, 62, 52),
}

local TEXT = 92 -- Schriftgrösse, Roblox erlaubt höchstens 100
local DEPTH = 9 -- so weit ragt die Tiefe nach unten
local ROW = 88 -- Mitte der Zahlenreihe
local WIDTHS = { ["1"] = 0.47, ["."] = 0.29, ["?"] = 0.6 } -- Breite je Zeichen, alle anderen Ziffern sind gleich breit
local LETTER = 0.655
local SPARKS = 18
local BAND = 122 -- Höhe des dunklen Bands

type Layer = { Label: TextLabel, Fill: UIGradient, Rise: number }
type Glyph = { Char: string, X: number, Goal: number, Hop: number, Speed: number, Tilt: number, Layers: { Layer }, Edge: UIStroke, Shine: UIGradient }

export type Counter = typeof(setmetatable({} :: {
	Frame: Frame,
	Scale: UIScale,
	Row: Frame,
	Caption: { TextLabel },
	Glyphs: { Glyph },
	Band: Frame,
	Lines: { Frame },
	Flare: Frame,
	Sparks: { Frame },
	Color: Color3,
	Rainbow: boolean,
	Popped: number, -- Zeitpunkt des letzten Funkenstosses
	Landed: number, -- Zeitpunkt des Schlusstons, 0: noch unterwegs
	Clock: number,
}, Counter))

-- Heller Streifen, der an beiden Enden ausläuft
local function streak(parent: Instance, height: number, y: number, zIndex: number): Frame
	return Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(600, height), ZIndex = zIndex, Parent = parent,
	}, {
		Theme.New("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 1) }) }),
	})
end

function Counter.new(parent: Instance): Counter
	local frame = Theme.New("Frame", { Name = "Odds", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = parent })
	local self = setmetatable({
		Frame = frame, Scale = Theme.New("UIScale", { Parent = frame }), Row = nil :: any, Caption = {}, Glyphs = {},
		Band = nil :: any, Lines = {}, Flare = nil :: any, Sparks = {}, Color = Theme.White, Rainbow = false, Popped = 0, Landed = 0, Clock = os.clock(),
	}, Counter)
	-- dunkles Band, damit die Zahl vor jedem Himmel gut zu lesen ist, oben und unten eine Leuchtlinie
	self.Band = streak(frame, BAND, ROW - 5, 1)
	self.Band.BackgroundColor3 = Theme.Ink
	self.Band.BackgroundTransparency = 0.45
	table.insert(self.Lines, streak(frame, 4, ROW + 57, 2))
	for side = 0, 1 do -- links und rechts neben "1 ZU"
		local line = streak(frame, 4, 22, 2)
		line.AnchorPoint = Vector2.new(1 - side, 0.5)
		;(line:FindFirstChildOfClass("UIGradient") :: UIGradient).Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - side), NumberSequenceKeypoint.new(1, side) })
		table.insert(self.Lines, line)
	end
	self.Flare = streak(frame, 10, ROW, 4)
	self.Flare.Visible = false
	for index = 1, SPARKS do
		local spark = Theme.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), Rotation = 45, Visible = false, ZIndex = 3, Parent = frame }, { Theme.Corner(3) })
		table.insert(self.Sparks, spark)
	end
	self.Row = Theme.New("Frame", { Name = "Row", Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 5, Parent = frame })
	for layer = 0, 1 do
		table.insert(self.Caption, Theme.Text({
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 20 + (1 - layer) * 4), Size = UDim2.fromOffset(500, 44), TextScaled = false, TextSize = 40,
			TextColor3 = if layer == 0 then Theme.Ink else Theme.White, Outline = 5, ZIndex = 6 + layer, Parent = frame,
		}))
	end
	return self
end

local function widthOf(char: string): number
	return (WIDTHS[char] or LETTER) * TEXT
end

local function newGlyph(self: Counter): Glyph
	local glyph: Glyph = { Char = "", X = 0, Goal = 0, Hop = 0, Speed = 0, Tilt = 0, Layers = {}, Edge = nil :: any, Shine = nil :: any }
	-- von hinten nach vorn: Umrandung, Tiefe, Front mit heller Kante, Lichtstreifen
	for index, look in { { DEPTH, 9 }, { 0, 9 }, { DEPTH, 3 }, { DEPTH * 0.5, 3 }, { 0, 3 }, { 0, 0 } } do
		local label = Theme.Text({
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(TEXT * 1.3, TEXT * 1.3), TextScaled = false, TextWrapped = false, TextSize = TEXT,
			TextColor3 = if index <= 2 then Theme.Ink else Theme.White, Outline = if look[2] > 0 then look[2] else false, ZIndex = index, Parent = self.Row,
		})
		local fill = Theme.New("UIGradient", { Rotation = if index == 6 then 20 else 90, Enabled = index >= 5, Parent = label })
		if index == 5 then
			glyph.Edge = label:FindFirstChildOfClass("UIStroke") :: UIStroke
		elseif index == 6 then
			glyph.Shine = fill
			label.TextTransparency = 1
			fill.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.7, 1), NumberSequenceKeypoint.new(1, 1) })
		end
		table.insert(glyph.Layers, { Label = label, Fill = fill, Rise = look[1] })
	end
	return glyph
end

-- Front wie poliertes Metall: oben hell, in der Mitte eine harte Glanzkante, unten satt
local function tint(glyph: Glyph, color: Color3)
	local hue, saturation, value = color:ToHSV()
	local deep = Color3.fromHSV((hue - 0.03) % 1, if saturation < 0.08 then 0.3 else math.min(1, saturation * 1.15), value * 0.78)
	if saturation < 0.08 then
		deep = Color3.fromRGB(150, 176, 226) -- Weiss bekommt kühles Silber
	end
	glyph.Layers[5].Fill.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Theme.White, 0.75)), ColorSequenceKeypoint.new(0.46, color:Lerp(Theme.White, 0.28)),
		ColorSequenceKeypoint.new(0.5, color), ColorSequenceKeypoint.new(0.74, deep), ColorSequenceKeypoint.new(1, color:Lerp(Theme.White, 0.2)),
	})
	glyph.Edge.Color = color:Lerp(Theme.White, 0.82)
	for index, dim in { [3] = 0.42, [4] = 0.6 } do
		local side = Color3.fromHSV((hue - 0.05) % 1, math.clamp(saturation * 1.2, 0.45, 1), dim * math.max(value, 0.8))
		if saturation < 0.08 then
			side = Color3.fromRGB(96, 112, 190):Lerp(Theme.Ink, 0.62 - dim)
		end
		local layer = glyph.Layers[index]
		layer.Label.TextColor3 = side
		;(layer.Label:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = side
	end
end

-- Neue Zahl; nur Ziffern, die sich ändern, hüpfen. Gezählt wird von rechts, damit Einer Einer bleiben.
function Counter.Set(self: Counter, caption: string, text: string)
	self.Frame:SetAttribute("Text", if caption == "" then text else `{caption} {text}`)
	for _, label in self.Caption do
		label.Text = caption
	end
	while #self.Glyphs > #text do
		for _, layer in (table.remove(self.Glyphs) :: Glyph).Layers do
			layer.Label:Destroy()
		end
	end
	local total = 0
	for index = 1, #text do
		total += widthOf(text:sub(index, index))
	end
	local x = total / 2
	for index = 1, #text do
		local char = text:sub(#text - index + 1, #text - index + 1)
		local width = widthOf(char)
		local known: Glyph? = self.Glyphs[index]
		local glyph = known or newGlyph(self)
		local goal = x - width / 2
		if not known then
			glyph.X = goal
			glyph.Hop = 26
			tint(glyph, self.Color)
			self.Glyphs[index] = glyph
		end
		glyph.Goal = goal
		x -= width
		if glyph.Char ~= char then
			glyph.Char = char
			glyph.Speed = math.min(glyph.Speed + 90, 130)
			glyph.Tilt = if index % 2 == 0 then 5 else -5
			for _, layer in glyph.Layers do
				layer.Label.Text = char
			end
		end
	end
	self.Band.Size = UDim2.fromOffset(total + 420, BAND)
	local gap = if #caption > 6 then 142 else 58
	for index, line in self.Lines do
		line.Size = UDim2.fromOffset(if index == 1 then total + 340 else total / 2 + 170 - gap, 4)
		if index > 1 then
			line.Position = UDim2.new(0.5, if index == 2 then -gap else gap, 0, 22)
		end
	end
end

function Counter.Paint(self: Counter, color: Color3, rainbow: boolean)
	if self.Color ~= color or self.Rainbow and not rainbow then
		for _, glyph in self.Glyphs do
			tint(glyph, color)
		end
	end
	self.Color, self.Rainbow = color, rainbow
	for _, line in self.Lines do
		line.BackgroundColor3 = color:Lerp(Theme.White, 0.3)
	end
	self.Caption[2].TextColor3 = color:Lerp(Theme.White, 0.65)
end

-- Frisch anfangen, nichts vom letzten Mal bleibt stehen
function Counter.Reset(self: Counter)
	self.Landed, self.Popped = 0, 0
	self.Clock = os.clock()
	self.Scale.Scale = 1
	self.Flare.Visible = false
	for _, spark in self.Sparks do
		spark.Visible = false
	end
	for _, glyph in self.Glyphs do
		glyph.Hop, glyph.Speed, glyph.Tilt = 0, 0, 0
		glyph.Layers[6].Label.TextTransparency = 1
	end
	self.Frame.Visible = true
end

function Counter.ColorAt(value: number): Color3
	local at = math.clamp(math.log10(math.max(value, 1)), 0, #HEAT - 1)
	local step = math.min(math.floor(at), #HEAT - 2)
	return HEAT[step + 1]:Lerp(HEAT[step + 2], at - step)
end

-- Eine Stelle mehr: kurzer Funkenstoss unterwegs
function Counter.Pop(self: Counter)
	self.Popped = os.clock()
	self.Scale.Scale = 1.24
end

-- Die Zahl steht: Welle, Lichtblitz und Funken
function Counter.Land(self: Counter)
	self.Landed = os.clock()
	self.Popped = self.Landed
	self.Scale.Scale = 1.4
end

function Counter.Step(self: Counter)
	local now = os.clock()
	local dt = math.min(now - self.Clock, 0.05)
	self.Clock = now
	local since = if self.Landed > 0 then now - self.Landed else -1
	self.Scale.Scale += ((if since >= 0 then 1.12 else 1) - self.Scale.Scale) * math.min(1, dt * 11)
	local count = #self.Glyphs
	for index, glyph in self.Glyphs do
		local order = count - index -- 0 ist ganz links
		glyph.X += (glyph.Goal - glyph.X) * math.min(1, dt * 18)
		-- gedämpfte Feder: springt hoch und wippt nach
		glyph.Speed += (-glyph.Hop * 420 - glyph.Speed * 20) * dt
		glyph.Hop += glyph.Speed * dt
		glyph.Tilt *= math.max(0, 1 - dt * 9)
		local lift, tilt = glyph.Hop, glyph.Tilt
		if since >= 0 then
			local wave = since - 0.12 - order * 0.045
			if wave > 0 and wave < 0.42 then
				lift += math.sin(wave / 0.42 * math.pi) * 24
				tilt += math.sin(wave / 0.42 * math.pi * 2) * 6
			elseif wave >= 0.42 then
				lift += math.sin(now * 2.6 - order * 0.55) * 2.5
			end
			-- Lichtstreifen wandert von links nach rechts, alle zwei Sekunden wieder
			local sweep = (since % 2) / 0.8 * (count + 3) - order - 1.5
			glyph.Layers[6].Label.TextTransparency = if math.abs(sweep) < 1.5 then 0 else 1
			glyph.Shine.Offset = Vector2.new(sweep * 0.7, 0)
		elseif glyph.Char == "?" then
			lift += math.sin(now * 7 - order * 0.9) * 7
			tilt += math.sin(now * 5 - order) * 5
		end
		if self.Rainbow then
			tint(glyph, Color3.fromHSV((order * 0.075 - now * 0.35) % 1, 0.72, 1))
		end
		for _, layer in glyph.Layers do
			layer.Label.Position = UDim2.fromOffset(glyph.X, ROW - lift + layer.Rise)
			layer.Label.Rotation = tilt
		end
	end
	local burst = if self.Popped > 0 then math.min(1, (now - self.Popped) / (if since >= 0 then 0.75 else 0.4)) else 1
	local reach = self.Band.Size.X.Offset / 2 - 150
	self.Flare.Visible = burst < 1
	self.Flare.Size = UDim2.fromOffset(reach * 2 + 200 + burst * 900, 26 * (1 - burst) + 1)
	self.Flare.BackgroundTransparency = burst
	for index, spark in self.Sparks do
		spark.Visible = burst < 1
		if burst < 1 then
			local out = 1 - (1 - burst) ^ 3
			local angle = index / SPARKS * math.pi * 2 + index % 3 * 0.12
			local size = (10 + index % 4 * 5) * (1 - burst)
			spark.Position = UDim2.new(0.5, math.cos(angle) * (reach * 0.7 + out * (150 + index % 3 * 60)), 0, ROW + math.sin(angle) * (20 + out * (70 + index % 4 * 22)))
			spark.Size = UDim2.fromOffset(size, size)
			spark.Rotation = 45 + burst * 240
			spark.BackgroundColor3 = if index % 3 == 0 then Theme.White elseif self.Rainbow then Color3.fromHSV(index / SPARKS, 0.65, 1) else self.Color:Lerp(Theme.White, 0.25)
		end
	end
end

return Counter
