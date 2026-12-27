--!strict
-- Bausteine für Gehege und Trainings-Teiche: Teile, Schilder, Hindernisse, Konfetti.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TextFont = require(ReplicatedStorage.Shared.TextFont)

local PlotParts = {}

function PlotParts.Part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, neon: boolean?): Part
	local result = Instance.new("Part")
	result.Anchored = true
	result.Size = size
	result.CFrame = cframe
	result.Color = color
	result.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	result.TopSurface = Enum.SurfaceType.Smooth
	result.BottomSurface = Enum.SurfaceType.Smooth
	result.Parent = parent
	return result
end

function PlotParts.Text(parent: Instance, name: string, content: string, color: Color3, size: UDim2, position: UDim2)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.FontFace = TextFont
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = content
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if parent:IsA("BillboardGui") then 2 else 5
	stroke.Color = Color3.fromRGB(12, 12, 18)
	stroke.Parent = label
	label.Parent = parent
end

function PlotParts.Surface(board: BasePart, face: Enum.NormalId, pixels: number?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels or 40
	gui.Parent = board
	return gui
end

-- Unsichtbares Bauteil, gegen das man läuft
function PlotParts.Solid(parent: Instance, size: Vector3, cframe: CFrame)
	local block = PlotParts.Part(parent, size, cframe, Color3.new(1, 1, 1))
	block.Name = "Solid"
	block.Transparency = 1
	block.CastShadow = false
end

-- Konfetti beim Ausbau
function PlotParts.Celebrate(parent: Instance, at: CFrame, size: number, colors: { Color3 })
	local burst = PlotParts.Part(parent, Vector3.new(size, 1, size), at, Color3.new(1, 1, 1))
	burst.Transparency = 1
	burst.CanCollide = false
	burst.CanQuery = false
	for _, color in { colors[1], colors[2], Color3.fromRGB(255, 225, 90) } do
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(color)
		sparks.LightEmission = 0.6
		sparks.Rate = 130
		sparks.Lifetime = NumberRange.new(0.8, 1.6)
		sparks.Speed = NumberRange.new(14, 26)
		sparks.Acceleration = Vector3.new(0, -14, 0)
		sparks.SpreadAngle = Vector2.new(25, 25)
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
		sparks.Parent = burst
		task.delay(1, function()
			sparks.Enabled = false
		end)
	end
	task.delay(3, function()
		burst:Destroy()
	end)
end

return PlotParts
