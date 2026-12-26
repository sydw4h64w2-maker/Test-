--!strict
-- Baukasten für das UI: kantige Flächen, schwarze Umrandung, Noppen und fette weisse Schrift.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sfx = require(script.Parent.Parent.Sfx)
local TextFont = require(ReplicatedStorage.Shared.TextFont)

local Theme = {}

local rgb = Color3.fromRGB

Theme.Ink = rgb(12, 12, 18) -- Umrandungen
Theme.White = rgb(255, 255, 255)
Theme.Panel = rgb(34, 37, 54) -- Fensterfläche
Theme.Slate = rgb(62, 68, 96) -- ruhige Zeilen im Fenster
Theme.Green = rgb(92, 214, 40)
Theme.Blue = rgb(38, 132, 240)
Theme.Red = rgb(238, 48, 56)
Theme.Yellow = rgb(255, 206, 56)
Theme.Purple = rgb(150, 82, 235)
Theme.Orange = rgb(255, 150, 40)
Theme.Teal = rgb(52, 178, 178)
Theme.Gray = rgb(112, 118, 142)
Theme.Money = rgb(74, 232, 58)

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

-- Verlauf mit heller Oberkante und dunkler Unterlippe: wirkt wie ein Baustein
function Theme.Fill(color: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Theme.White, 0.3)),
		ColorSequenceKeypoint.new(0.5, color),
		ColorSequenceKeypoint.new(0.88, color:Lerp(Theme.Ink, 0.16)),
		ColorSequenceKeypoint.new(0.89, color:Lerp(Theme.Ink, 0.42)),
		ColorSequenceKeypoint.new(1, color:Lerp(Theme.Ink, 0.42)),
	})
end

-- dezentes Noppenmuster auf einer Fläche
function Theme.Studs(parent: GuiObject, columns: number, rows: number)
	for column = 1, columns do
		for row = 1, rows do
			Theme.New("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((column - 0.5) / columns, (row - 0.5) / rows * 0.88),
				Size = UDim2.fromOffset(13, 13), BackgroundColor3 = Theme.White, BackgroundTransparency = 0.86, Parent = parent,
			}, { Theme.Corner(4) })
		end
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
