--!strict
-- Baukasten für das UI: glänzende bunte Flächen, dunkelblaue Umrandung, runde weisse Schrift.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sfx = require(script.Parent.Parent.Sfx)
local TextFont = require(ReplicatedStorage.Shared.TextFont)

local Theme = {}

local rgb = Color3.fromRGB

Theme.Ink = rgb(24, 22, 56) -- Umrandungen: dunkles Nachtblau
Theme.White = rgb(255, 255, 255)
Theme.Navy = rgb(28, 30, 70) -- dunkle Leisten und leere Fächer
Theme.Deep = rgb(18, 84, 108) -- Kopfleiste im Shop
Theme.Green = rgb(150, 232, 30) -- Limette: alles, was man drücken soll
Theme.Mint = rgb(44, 214, 110)
Theme.Blue = rgb(44, 170, 255)
Theme.Cyan = rgb(48, 214, 240)
Theme.Red = rgb(250, 60, 84)
Theme.Pink = rgb(255, 78, 176)
Theme.Yellow = rgb(255, 214, 40)
Theme.Purple = rgb(168, 84, 255)
Theme.Orange = rgb(255, 156, 36)
Theme.Teal = rgb(34, 204, 184)
Theme.Gray = rgb(132, 138, 172)
Theme.Money = rgb(158, 255, 84)

function Theme.New(class: string, props: { [string]: any }, children: { any }?): any
	local instance: any = Instance.new(class :: any)
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
	end
	for key, value in props do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

function Theme.Corner(radius: number): any
	return Theme.New("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Theme.Stroke(thickness: number, color: Color3?): any
	return Theme.New("UIStroke", {
		Thickness = thickness,
		Color = color or Theme.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

-- Verlauf von hell nach satt, der Farbton wandert mit (Gelb wird Orange, Blau wird Königsblau)
function Theme.Fill(color: Color3): ColorSequence
	local hue, saturation, value = color:ToHSV()
	local shift = if hue < 0.18 then -0.045 elseif hue < 0.62 then 0.045 else -0.035
	local deep = Color3.fromHSV((hue + shift) % 1, math.min(saturation * 1.12, 1), value * 0.86)
	return ColorSequence.new({
		-- dunkle Flächen bleiben satt, Weiss würde sie grau machen
		ColorSequenceKeypoint.new(0, if value < 0.5 then Color3.fromHSV(hue, saturation, value * 1.2) else color:Lerp(Theme.White, 0.2)),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(1, deep),
	})
end

-- Dunkle Innenfläche passend zur Rahmenfarbe eines Fensters
function Theme.Dark(color: Color3): Color3
	local hue, saturation = color:ToHSV()
	return Color3.fromHSV(if hue < 0.18 then hue * 0.6 else hue, math.clamp(saturation * 1.1, 0.6, 0.92), 0.36)
end

-- Umrandung einer Fläche: dunkel, mit einem Hauch der eigenen Farbe
function Theme.Edge(color: Color3): Color3
	return Theme.Ink:Lerp(Theme.Dark(color), 0.5)
end

-- Heller Innenrand und Glanz auf der oberen Hälfte
function Theme.Gloss(parent: GuiObject, radius: number, strength: number?)
	Theme.New("Frame", {
		Name = "Gloss", Position = UDim2.fromOffset(4, 3), Size = UDim2.new(1, -8, 0.42, 0),
		BackgroundColor3 = Theme.White, BackgroundTransparency = 1 - (strength or 0.26), Parent = parent,
	}, { Theme.Corner(math.max(radius - 3, 3)) })
end

-- Feiner heller Rand innen, wie bei lackierten Knöpfen
function Theme.Rim(parent: GuiObject, radius: number)
	local stroke = Theme.Stroke(2, Theme.White)
	stroke.Transparency = 0.72
	Theme.New("Frame", { Name = "Rim", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundTransparency = 1, Parent = parent }, { Theme.Corner(math.max(radius - 3, 3)), stroke })
end

-- Lichtstreifen, der alle paar Sekunden über die Fläche zieht
function Theme.Shine(parent: GuiObject, radius: number)
	local gradient = Theme.New("UIGradient", {
		Rotation = 25, Offset = Vector2.new(-1, 0),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
		}),
	})
	Theme.New("Frame", { Name = "Shine", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.White, ZIndex = 5, Parent = parent }, { Theme.Corner(radius), gradient })
	TweenService:Create(gradient, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 2.6), { Offset = Vector2.new(1, 0) }):Play()
end

-- Verlegt den Ankerpunkt in die Mitte, ohne das Element zu verschieben: so wächst es beim Skalieren aus der Mitte
function Theme.Center(target: GuiObject)
	if target.AnchorPoint == Vector2.zero then
		local size = target.Size
		target.AnchorPoint = Vector2.new(0.5, 0.5)
		target.Position += UDim2.new(size.X.Scale / 2, size.X.Offset / 2, size.Y.Scale / 2, size.Y.Offset / 2)
	end
end

-- Feines Muster aus Punkten und Funkelsternen
function Theme.Dots(parent: GuiObject, count: number, color: Color3?, transparency: number?)
	for index = 1, count do
		local x, y = (index * 0.7549 + 0.13) % 1, (index * 0.5698 + 0.07) % 1
		local size = 4 + index % 3 * 2
		Theme.New("Frame", {
			Position = UDim2.fromScale(0.02 + x * 0.94, 0.05 + y * 0.86), Size = UDim2.fromOffset(size, size), Rotation = 45,
			BackgroundColor3 = color or Theme.White, BackgroundTransparency = transparency or 0.8, Parent = parent,
		}, { Theme.Corner(if index % 3 == 0 then 1 else 6) })
	end
end

-- Gleichmässige Reihen heller Punkte, die nach unten verblassen (Kopfzeile der Fenster)
function Theme.Polka(parent: GuiObject, width: number)
	for line = 0, 2 do
		for index = 0, width // 38 - 1 do
			Theme.New("Frame", {
				Position = UDim2.fromOffset(14 + index * 38 + line % 2 * 19, 4 + line * 20), Size = UDim2.fromOffset(12, 12), Rotation = 45,
				BackgroundColor3 = Theme.White, BackgroundTransparency = 0.62 + line * 0.12, Parent = parent,
			}, { Theme.Corner(5) })
		end
	end
end

-- Langsam drehende Lichtstrahlen hinter einem Bild
function Theme.Rays(parent: GuiObject, size: number, position: UDim2, color: Color3, transparency: number?)
	local wheel = Theme.New("Frame", {
		Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent,
	})
	for index = 0, 5 do
		Theme.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.11, 0.98), Rotation = index * 30,
			BackgroundColor3 = color, BackgroundTransparency = transparency or 0.82, Parent = wheel,
		}, { Theme.Corner(8) })
	end
	TweenService:Create(wheel, TweenInfo.new(24, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 }):Play()
end

-- Verlauf über mehrere Farben, z. B. für Banner
function Theme.Sweep(colors: { Color3 }, rotation: number): any
	local points = {}
	for index, color in colors do
		table.insert(points, ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color))
	end
	return Theme.New("UIGradient", { Color = ColorSequence.new(points), Rotation = rotation })
end

-- Kleines rundes Schild
function Theme.Pill(text: string, color: Color3, props: { [string]: any }): Frame
	local pill = Theme.Box(color, props, 30, 2.5)
	Theme.Text({ Name = "Label", Text = text, Size = UDim2.new(1, -18, 0.66, 0), Position = UDim2.new(0, 9, 0.17, 0), Outline = 2, ZIndex = 3, Parent = pill })
	return pill
end

-- Überschrift mit dicker Umrandung und Schatten nach unten
function Theme.Title(props: { [string]: any })
	props.Outline = props.Outline or 4
	local shadow = table.clone(props)
	shadow.TextColor3 = props.OutlineColor or Theme.Ink
	shadow.Position = props.Position + UDim2.fromOffset(0, 4)
	Theme.Text(shadow)
	Theme.Text(props)
end

function Theme.Gradient(color: Color3, rotation: number?): any
	return Theme.New("UIGradient", {
		Color = Theme.Fill(color),
		Rotation = rotation or 90,
	})
end

function Theme.Text(props: { [string]: any }): TextLabel
	local outline, outlineColor = props.Outline, props.OutlineColor
	props.Outline, props.OutlineColor = nil, nil
	local label: TextLabel = Theme.New("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = TextFont,
		TextColor3 = Theme.White,
		TextScaled = true,
		TextWrapped = true,
	})
	for key, value in props do
		(label :: any)[key] = value
	end
	if outline ~= false then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = outline or 2.5
		stroke.Color = outlineColor or Theme.Ink
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = label
	end
	return label
end

-- Fläche mit Verlauf, Umrandung und runden Ecken
function Theme.Box(color: Color3, props: { [string]: any }, radius: number?, stroke: number?): Frame
	local frame = Theme.New("Frame", { BackgroundColor3 = Theme.White }, {
		Theme.Corner(radius or 14),
		Theme.Stroke(stroke or 3, Theme.Edge(color)),
		Theme.Gradient(color),
	})
	for key, value in props do
		(frame :: any)[key] = value
	end
	if (stroke or 3) >= 3 then
		Theme.Rim(frame, radius or 14)
	end
	return frame
end

function Theme.Tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local tween = TweenService:Create(instance, info, goal)
	tween:Play()
	return tween
end

-- Knopf mit Druck-Animation. props.Text / props.Color / props.OnClick
function Theme.Button(props: { [string]: any }): TextButton
	local color, text, onClick, textSize = props.Color or Theme.Green, props.Text, props.OnClick, props.TextInset or 0.14
	local radius = props.Radius
	props.Color, props.Text, props.OnClick, props.TextInset, props.Radius = nil, nil, nil, nil, nil
	local scale = Theme.New("UIScale", {})
	local button: TextButton = Theme.New("TextButton", {
		BackgroundColor3 = Theme.White,
		AutoButtonColor = false,
		Text = "",
	}, {
		Theme.Corner(radius or 14),
		Theme.Stroke(3),
		Theme.New("UIGradient", { Name = "Fill", Rotation = 90 }),
		scale,
	})
	for key, value in props do
		(button :: any)[key] = value
	end
	Theme.Center(button)
	Theme.Gloss(button, radius or 14)
	Theme.Rim(button, radius or 14)
	local label = Theme.Text({
		Name = "Label",
		Size = UDim2.fromScale(0.9, 1 - textSize * 2),
		Position = UDim2.fromScale(0.05, textSize),
		Text = text or "",
	})
	label.ZIndex = 4
	label.Parent = button
	Theme.Paint(button, color)
	button.MouseEnter:Connect(function()
		Theme.Tween(scale, 0.12, { Scale = 1.05 })
	end)
	button.MouseLeave:Connect(function()
		Theme.Tween(scale, 0.12, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		scale.Scale = 0.9
		Theme.Tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		Sfx.Play("Click")
		if onClick then
			onClick()
		end
	end)
	return button
end

function Theme.Paint(button: GuiButton, color: Color3)
	local fill = button:FindFirstChild("Fill") :: UIGradient
	fill.Color = Theme.Fill(color)
end

function Theme.SetText(button: GuiButton, text: string)
	(button:FindFirstChild("Label") :: TextLabel).Text = text
end

-- Skaliert ein Element passend zur Bildschirmgröße (Entwurf: 1280 x 720)
function Theme.AutoScale(target: GuiObject, minimum: number?)
	local scale = Instance.new("UIScale")
	scale.Name = "ScreenScale"
	scale.Parent = target
	local camera = Workspace.CurrentCamera :: Camera
	local function update()
		local size = camera.ViewportSize
		scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720), minimum or 0.5, 1.8)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
end

return Theme
