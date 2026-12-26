--!strict
-- Baukasten für das UI: Holz, Gras und Blöcke wie auf der Insel, dazu runde weisse Schrift.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sfx = require(script.Parent.Parent.Sfx)
local TextFont = require(ReplicatedStorage.Shared.TextFont)

local Theme = {}

local rgb = Color3.fromRGB

Theme.Ink = rgb(58, 34, 20) -- Umrandungen: dunkle Rinde
Theme.White = rgb(255, 255, 255)
Theme.Panel = rgb(255, 240, 208) -- Fensterfläche: helles Papier
Theme.Wood = rgb(170, 112, 62)
Theme.Bark = rgb(112, 68, 38)
Theme.Dirt = rgb(146, 94, 56)
Theme.Slate = rgb(196, 138, 82) -- ruhige Zeilen im Fenster: Bretter
Theme.Green = rgb(104, 196, 52)
Theme.Blue = rgb(58, 156, 232)
Theme.Red = rgb(232, 74, 58)
Theme.Yellow = rgb(255, 206, 64)
Theme.Purple = rgb(158, 98, 226)
Theme.Orange = rgb(248, 150, 46)
Theme.Teal = rgb(52, 178, 168)
Theme.Gray = rgb(160, 146, 128) -- Stein
Theme.Money = rgb(140, 240, 90)

local GRASS = { rgb(116, 206, 62), rgb(98, 188, 50), rgb(134, 220, 78) }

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
	return Theme.New("UICorner", { CornerRadius = UDim.new(0, math.min(radius, 5)) })
end

function Theme.Stroke(thickness: number, color: Color3?): any
	return Theme.New("UIStroke", {
		Thickness = thickness,
		Color = color or Theme.Ink,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Miter,
	})
end

-- Harte Stufen statt Verlauf: helle Oberkante, Fläche, dunkle Unterseite wie bei einem Block
function Theme.Fill(color: Color3): ColorSequence
	local light, lip = color:Lerp(Theme.White, 0.38), color:Lerp(Theme.Ink, 0.4)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, light),
		ColorSequenceKeypoint.new(0.07, light),
		ColorSequenceKeypoint.new(0.075, color),
		ColorSequenceKeypoint.new(0.87, color),
		ColorSequenceKeypoint.new(0.875, lip),
		ColorSequenceKeypoint.new(1, lip),
	})
end

-- Pixel-Muster auf einer Fläche, wie die Flecken auf den Blöcken der Insel
function Theme.Specks(parent: GuiObject, count: number, color: Color3, size: number?)
	for index = 1, count do
		local x, y = (index * 0.618 + 0.13) % 1, (index * 0.383 + 0.07) % 1
		Theme.New("Frame", {
			Position = UDim2.fromScale(0.03 + x * 0.76, 0.12 + y * 0.66), Size = UDim2.fromOffset((size or 7) * (1 + index % 2), size or 7),
			BackgroundColor3 = color, BackgroundTransparency = 0.72, Parent = parent,
		})
	end
end

-- Graskante: hängt in Stufen über die Oberkante
function Theme.Grass(parent: GuiObject, columns: number, height: number, rise: number)
	for index = 0, columns - 1 do
		local drop = height * ({ 0.7, 1, 0.55, 0.85, 0.62, 1.1, 0.5 })[index % 7 + 1]
		Theme.New("Frame", {
			Position = UDim2.new(index / columns, 0, 0, -rise), Size = UDim2.new(1 / columns, 1, 0, rise + drop),
			BackgroundColor3 = GRASS[index * 2 % 3 + 1], ZIndex = 2, Parent = parent,
		}, {
			Theme.New("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = rgb(176, 240, 112), ZIndex = 2 }),
			Theme.New("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = rgb(66, 140, 40), ZIndex = 2 }),
		})
	end
end

function Theme.Gradient(color: Color3, rotation: number?): any
	return Theme.New("UIGradient", {
		Color = Theme.Fill(color),
		Rotation = rotation or 90,
	})
end

function Theme.Text(props: { [string]: any }): TextLabel
	local outline = props.Outline
	props.Outline = nil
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
		stroke.Color = Theme.Ink
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Parent = label
	end
	return label
end

-- Fläche mit Verlauf, Umrandung und runden Ecken
function Theme.Box(color: Color3, props: { [string]: any }, radius: number?, stroke: number?): Frame
	local frame = Theme.New("Frame", { BackgroundColor3 = Theme.White }, {
		Theme.Corner(radius or 8),
		Theme.Stroke(stroke or 3),
		Theme.Gradient(color),
	})
	for key, value in props do
		(frame :: any)[key] = value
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
		Theme.Corner(radius or 8),
		Theme.Stroke(3),
		Theme.New("UIGradient", { Name = "Fill", Rotation = 90 }),
		scale,
	})
	for key, value in props do
		(button :: any)[key] = value
	end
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
