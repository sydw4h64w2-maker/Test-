--!strict
-- Baukasten für das Cartoon-UI: dicke Umrandungen, runde Ecken, kräftige Verläufe.
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sfx = require(script.Parent.Parent.Sfx)

local Theme = {}

local rgb = Color3.fromRGB

Theme.Font = Enum.Font.FredokaOne
Theme.Ink = rgb(28, 24, 48) -- Umrandungen
Theme.White = rgb(255, 255, 255)
Theme.Panel = rgb(236, 244, 255)
Theme.Card = rgb(255, 255, 255)
Theme.Green = rgb(88, 214, 76)
Theme.Blue = rgb(58, 160, 255)
Theme.Red = rgb(255, 84, 92)
Theme.Yellow = rgb(255, 200, 48)
Theme.Purple = rgb(168, 98, 255)
Theme.Orange = rgb(255, 146, 44)
Theme.Pink = rgb(255, 110, 180)
Theme.Gray = rgb(160, 168, 186)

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

function Theme.Gradient(color: Color3, rotation: number?): any
	return Theme.New("UIGradient", {
		Color = ColorSequence.new(color:Lerp(Theme.White, 0.28), color:Lerp(Theme.Ink, 0.1)),
		Rotation = rotation or 90,
	})
end

function Theme.Text(props: { [string]: any }): TextLabel
	local outline = props.Outline
	props.Outline = nil
	local label: TextLabel = Theme.New("TextLabel", {
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextColor3 = if outline == false then Theme.Ink else Theme.White,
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
		Theme.Corner(radius or 14),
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
		Theme.Corner(radius or 12),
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
	fill.Color = ColorSequence.new(color:Lerp(Theme.White, 0.28), color:Lerp(Theme.Ink, 0.1))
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
