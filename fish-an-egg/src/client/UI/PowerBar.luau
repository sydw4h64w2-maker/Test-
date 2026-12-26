--!strict
-- Vertikale Power-Skala mit laufendem Zeiger.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Theme)

local PowerBar = {}

local HEIGHT = 300
local Bar = Config.Game.Bar

local gui: ScreenGui
local track: Frame
local fill: UIGradient
local pointer: Frame
local perfect: Frame
local result: TextLabel
local resultScale: UIScale

local RED, ORANGE = Color3.fromRGB(235, 45, 40), Color3.fromRGB(255, 140, 30)
local YELLOW, GREEN = Color3.fromRGB(255, 225, 50), Color3.fromRGB(70, 225, 70)

local RATINGS = {
	Perfect = { Text = "PERFEKT!", Color = Color3.fromRGB(255, 214, 50) },
	Great = { Text = "Super!", Color = Color3.fromRGB(110, 235, 90) },
	Good = { Text = "Gut", Color = Color3.fromRGB(255, 170, 60) },
	Weak = { Text = "Schwach ...", Color = Color3.fromRGB(255, 95, 95) },
}

function PowerBar.Start()
	gui = Theme.New("ScreenGui", {
		Name = "PowerBar", ResetOnSpawn = false, DisplayOrder = 2, Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- schmale Leiste direkt neben der Figur
	local holder = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.64, 0.45),
		Size = UDim2.fromOffset(140, HEIGHT + 60), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(holder)
	track = Theme.New("Frame", {
		Position = UDim2.fromOffset(45, 0), Size = UDim2.fromOffset(50, HEIGHT), BackgroundColor3 = Theme.White, Parent = holder,
	}, { Theme.Corner(18), Theme.Stroke(5) })
	fill = Theme.New("UIGradient", { Rotation = 90, Parent = track })
	-- perfekter Bereich: Regenbogen mit weissem Rand
	perfect = Theme.New("Frame", { AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Theme.White, ZIndex = 4, Parent = track }, {
		Theme.Stroke(3, Theme.White),
		Theme.New("UIGradient", { Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 200)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(150, 90, 255)),
			ColorSequenceKeypoint.new(0.7, Color3.fromRGB(60, 200, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 255, 150)),
		}) }),
	})
	pointer = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(70, 13), BackgroundColor3 = Theme.White, ZIndex = 8, Parent = track,
	}, { Theme.Corner(7), Theme.Stroke(4) })
	Theme.Text({ Text = "KLICK!", Size = UDim2.fromOffset(140, 32), Position = UDim2.fromOffset(0, HEIGHT + 20), Outline = 4, Parent = holder })

	result = Theme.Text({
		Text = "", Size = UDim2.fromOffset(420, 80), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.42, 0.24), Outline = 6, Visible = false,
	})
	resultScale = Theme.New("UIScale", { Parent = result })
	local resultGui = Theme.New("ScreenGui", {
		Name = "ThrowResult", ResetOnSpawn = false, DisplayOrder = 3, Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	result.Parent = resultGui
end

function PowerBar.Show(center: number)
	-- Farbverlauf rot -> gelb -> grün um die Trefferzone (0 = oben, 1 = unten)
	local middle = 1 - center
	local points = {}
	local function color(at: number): Color3
		local distance = math.abs(at - middle)
		if distance <= Bar.PerfectHalfWidth then
			return GREEN
		elseif distance <= Bar.GreatHalfWidth then
			return GREEN:Lerp(YELLOW, 0.35)
		elseif distance <= Bar.GoodHalfWidth then
			return YELLOW:Lerp(ORANGE, (distance - Bar.GreatHalfWidth) / (Bar.GoodHalfWidth - Bar.GreatHalfWidth))
		end
		return ORANGE:Lerp(RED, math.min((distance - Bar.GoodHalfWidth) / 0.2 + 0.35, 1))
	end
	for index = 0, 18 do
		table.insert(points, ColorSequenceKeypoint.new(index / 18, color(index / 18)))
	end
	fill.Color = ColorSequence.new(points)
	-- am Rand der Skala abschneiden
	local low, high = math.max(middle - Bar.PerfectHalfWidth, 0), math.min(middle + Bar.PerfectHalfWidth, 1)
	perfect.Size = UDim2.fromScale(1, high - low)
	perfect.Position = UDim2.fromScale(0, (low + high) / 2)
	gui.Enabled = true
end

function PowerBar.Hide()
	gui.Enabled = false
end

function PowerBar.SetPointer(position: number)
	pointer.Position = UDim2.fromScale(0.5, 1 - position)
end

-- text: Wurfweite oder gewonnene Kraft
function PowerBar.ShowResult(rating: string, text: string)
	local info = (RATINGS :: any)[rating]
	result.Text = `{info.Text}  {text}`
	result.TextColor3 = info.Color
	result.Visible = true
	resultScale.Scale = 0.3
	Theme.Tween(resultScale, 0.35, { Scale = if rating == "Perfect" then 1.25 else 1 }, Enum.EasingStyle.Back)
	task.delay(1.4, function()
		result.Visible = false
	end)
end

return PowerBar
