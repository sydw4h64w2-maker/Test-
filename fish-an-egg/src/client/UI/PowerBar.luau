--!strict
-- Vertikale Power-Skala mit laufendem Zeiger.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Theme)

local PowerBar = {}

local HEIGHT = 380
local Bar = Config.Game.Bar

local gui: ScreenGui
local holder: Frame
local track: Frame
local pointer: Frame
local result: TextLabel
local resultScale: UIScale
local zones: { Frame } = {}
local onPress: () -> ()

local RATINGS = {
	Perfect = { Text = "PERFEKT!", Color = Color3.fromRGB(255, 214, 50) },
	Great = { Text = "Super!", Color = Color3.fromRGB(110, 235, 90) },
	Good = { Text = "Gut", Color = Color3.fromRGB(255, 170, 60) },
	Weak = { Text = "Schwach ...", Color = Color3.fromRGB(255, 95, 95) },
}

function PowerBar.Start(press: () -> ())
	onPress = press
	gui = Theme.New("ScreenGui", {
		Name = "PowerBar", ResetOnSpawn = false, DisplayOrder = 2, Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	holder = Theme.New("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -70, 0.47, 0),
		Size = UDim2.fromOffset(150, HEIGHT + 120), BackgroundTransparency = 1, Parent = gui,
	})
	Theme.AutoScale(holder)
	Theme.Text({ Text = "🎣 Wurfkraft", Size = UDim2.fromOffset(170, 30), Position = UDim2.fromOffset(-10, 0), Parent = holder })

	track = Theme.New("Frame", {
		Position = UDim2.fromOffset(45, 40), Size = UDim2.fromOffset(60, HEIGHT),
		BackgroundColor3 = Color3.fromRGB(255, 84, 92), ClipsDescendants = false, Parent = holder,
	}, { Theme.Corner(14), Theme.Stroke(5) })
	-- von aussen nach innen: Gut, Super, Perfekt
	for index, info in {
		{ Bar.GoodHalfWidth, Color3.fromRGB(255, 176, 50) },
		{ Bar.GreatHalfWidth, Color3.fromRGB(94, 222, 80) },
		{ Bar.PerfectHalfWidth, Color3.fromRGB(255, 226, 70) },
	} :: { { any } } do
		local zone = Theme.New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = info[2], ZIndex = index + 1, Parent = track,
		})
		zone.Size = UDim2.fromScale(1, info[1] * 2)
		zones[index] = zone
	end
	Theme.New("UIStroke", { Thickness = 3, Color = Theme.White, Parent = zones[3] })
	Theme.Text({ Text = "⭐", Size = UDim2.fromScale(1, 1), ZIndex = 5, Outline = false, Parent = zones[3] })

	pointer = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(92, 14), BackgroundColor3 = Theme.White, ZIndex = 8, Parent = track,
	}, { Theme.Corner(7), Theme.Stroke(4) })

	result = Theme.Text({
		Text = "", Size = UDim2.fromOffset(420, 80), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Outline = 5, Visible = false,
	})
	resultScale = Theme.New("UIScale", { Parent = result })
	local resultGui = Theme.New("ScreenGui", {
		Name = "ThrowResult", ResetOnSpawn = false, DisplayOrder = 3, Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	result.Parent = resultGui

	Theme.Button({
		Text = "WERFEN!", Color = Theme.Green, Size = UDim2.fromOffset(150, 56), Position = UDim2.fromOffset(0, HEIGHT + 58), Parent = holder,
		OnClick = function()
			onPress()
		end,
	})
end

function PowerBar.Show(center: number)
	gui.Enabled = true
	local widths = { Bar.GoodHalfWidth, Bar.GreatHalfWidth, Bar.PerfectHalfWidth }
	for index, zone in zones do
		-- am Rand der Skala abschneiden
		local low = math.max(center - widths[index], 0)
		local high = math.min(center + widths[index], 1)
		zone.Size = UDim2.fromScale(1, high - low)
		zone.Position = UDim2.fromScale(0, 1 - (low + high) / 2)
	end
end

function PowerBar.Hide()
	gui.Enabled = false
end

function PowerBar.SetPointer(position: number)
	pointer.Position = UDim2.fromScale(0.5, 1 - position)
end

function PowerBar.ShowResult(rating: string, distance: number)
	local info = (RATINGS :: any)[rating]
	result.Text = `{info.Text}  {math.floor(distance)} m`
	result.TextColor3 = info.Color
	result.Visible = true
	resultScale.Scale = 0.3
	Theme.Tween(resultScale, 0.35, { Scale = if rating == "Perfect" then 1.25 else 1 }, Enum.EasingStyle.Back)
	task.delay(1.4, function()
		result.Visible = false
	end)
end

return PowerBar
