--!strict
-- Schlupf-Animation: Kamera-Zoom, Wackeln, Lichtblitz, Pet mit Seltenheit und Chance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local EggBuilder = require(ReplicatedStorage.Shared.Builders.EggBuilder)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local Hud = require(script.Parent.Hud)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

local Reveal = { Active = false }

local WOBBLE_SECONDS = 1.7
local SHOW_SECONDS = 2.7

local gui: ScreenGui
local flash: Frame
local info: Frame
local rarityLabel: TextLabel
local nameLabel: TextLabel
local oddsLabel: TextLabel
local incomeLabel: TextLabel
local newLabel: TextLabel
local infoScale: UIScale
local cinema: Frame
local eggCard: Frame
local queue: { any } = {}

local function confetti(parent: Instance, origin: CFrame, colors: { Color3 }, amount: number)
	local random = Random.new()
	for index = 1, amount do
		local piece = Instance.new("Part")
		local size = random:NextNumber(0.15, 0.4)
		piece.Size = Vector3.new(size, size, size)
		piece.Color = colors[index % #colors + 1]
		piece.Material = Enum.Material.Neon
		piece.CanCollide = false
		piece.CFrame = origin * CFrame.new(0, 2, 0)
		piece.Parent = parent
		piece.AssemblyLinearVelocity = Vector3.new(random:NextNumber(-22, 22), random:NextNumber(18, 48), random:NextNumber(-22, 22))
		piece.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-12, 12), random:NextNumber(-12, 12), random:NextNumber(-12, 12))
	end
end

-- Karte oben rechts: aus welchem Ei das Pet stammt und mit welchem Glück
local function fillEggCard(eggId: string)
	for _, child in eggCard:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local egg = Config.Eggs[eggId]
	local zoneName = ""
	for _, zone in Config.Zones do
		if zone.Id == egg.Zone then
			zoneName = zone.Name
		end
	end
	local picture = Theme.Box(Theme.Yellow, { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(12, 12), Parent = eggCard })
	Thumb.New("Egg", eggId, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = picture })
	Theme.Text({ Text = egg.Name, Size = UDim2.fromOffset(192, 30), Position = UDim2.fromOffset(108, 12), TextXAlignment = Enum.TextXAlignment.Left, Parent = eggCard })
	local chip = Theme.Box(Theme.Orange, { Size = UDim2.fromOffset(130, 26), Position = UDim2.fromOffset(108, 46), Parent = eggCard }, 6, 2.5)
	Theme.Text({ Text = zoneName, Size = UDim2.fromScale(0.9, 0.62), Position = UDim2.fromScale(0.05, 0.14), Outline = 2, Parent = chip })
	Theme.Text({
		Text = `🍀 x{Format.Short(Formulas.PetLuck(State.Data.Rebirths))} Glück`, Size = UDim2.fromOffset(192, 28), Position = UDim2.fromOffset(108, 80),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = eggCard,
	})
end

local function play(result: any)
	local camera = Workspace.CurrentCamera :: Camera
	local character = Players.LocalPlayer.Character
	local pet = Config.Pets[result.Pet]
	local rarity = Config.Rarities[pet.Rarity]
	local origin: CFrame = result.Origin
		or (if character then character:GetPivot() * CFrame.new(0, -3, -8) * CFrame.Angles(0, math.pi, 0) else CFrame.new(0, 5, 0))

	Hud.SetVisible(false)
	fillEggCard(result.Egg)
	cinema.Visible = true
	local stage = Instance.new("Folder")
	stage.Name = "RevealStage"
	stage.Parent = Workspace
	local egg = EggBuilder.Build(result.Egg, 1.05)
	egg:PivotTo(origin)
	egg.Parent = stage

	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	local startFrame = camera.CFrame
	local focus = origin.Position + Vector3.new(0, 2.3, 0)
	-- Eier und Pets blicken nach -Z, also filmt die Kamera von dort
	local far = CFrame.lookAt((origin * CFrame.new(1.4, 3.6, -10.5)).Position, focus)
	local near = CFrame.lookAt((origin * CFrame.new(0, 2.8, -6.6)).Position, focus)

	-- 1. Zoom + immer heftigeres Wackeln
	local started = os.clock()
	local lastBeat = -1
	while true do
		local time = os.clock() - started
		if time >= WOBBLE_SECONDS then
			break
		end
		local progress = time / WOBBLE_SECONDS
		if time < 0.45 then
			camera.CFrame = startFrame:Lerp(far, 1 - (1 - time / 0.45) ^ 3)
		else
			camera.CFrame = far:Lerp(near, (progress - 0.26) / 0.74)
		end
		local beat = math.floor(progress * progress * 9)
		if beat ~= lastBeat then
			lastBeat = beat
			Sfx.Play("Wobble", 0.8 + progress)
		end
		local tilt = math.sin(time * (14 + progress * 26)) * math.rad(4 + progress * 18)
		egg:PivotTo(origin * CFrame.Angles(0, 0, tilt) * CFrame.new(0, math.abs(tilt) * 0.5, 0))
		RunService.RenderStepped:Wait()
	end

	-- 2. Lichtblitz verdeckt den Tausch Ei -> Pet
	flash.BackgroundColor3 = rarity.Color:Lerp(Theme.White, 0.7)
	flash.BackgroundTransparency = 0
	Sfx.Play("Flash")
	egg:Destroy()
	local model = PetBuilder.Build(result.Pet, 0.9 / rarity.Scale)
	model:PivotTo(origin)
	model.Parent = stage
	confetti(stage, origin, { rarity.Color, pet.Primary, pet.Accent, Theme.White }, 14 + rarity.Order * 8)
	Theme.Tween(flash, 0.7, { BackgroundTransparency = 1 })
	Sfx.Play("Reveal", 0.9 + rarity.Order * 0.05)

	-- 3. Seltenheit, Name, exakte Chance
	rarityLabel.Text = rarity.Name:upper()
	rarityLabel.TextColor3 = rarity.Color
	nameLabel.Text = pet.Name
	oddsLabel.Text = Format.Odds(result.Chance)
	incomeLabel.Text = `{Format.Money(pet.Income)}/s` .. (if result.Placed then "  ·  im Gehege" else "  ·  im Rucksack")
	newLabel.Visible = result.New
	info.Visible = true
	infoScale.Scale = 0.2
	Theme.Tween(infoScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)

	started = os.clock()
	while os.clock() - started < SHOW_SECONDS do
		local time = os.clock() - started
		local pop = 1 - (1 - math.min(time / 0.4, 1)) ^ 3
		local shake = math.max(0, 0.35 - time) * (rarity.Order / 7)
		camera.CFrame = far * CFrame.new(math.sin(time * 70) * shake, math.cos(time * 63) * shake, 1.4 - pop * 0.6)
		local hop = math.abs(math.sin(time * 5)) * 0.5 * math.max(0, 1 - time / 1.6)
		model:PivotTo(origin * CFrame.new(0, hop, 0) * CFrame.Angles(0, (1 - pop) * math.pi * 2 + math.sin(time * 1.6) * 0.45, 0))
		RunService.RenderStepped:Wait()
	end

	info.Visible = false
	cinema.Visible = false
	stage:Destroy()
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	camera.FieldOfView = oldFov
	Hud.SetVisible(true)
end

-- Startet die Animation; mehrere Schlüpfer hintereinander laufen nacheinander ab
function Reveal.Play(result: any)
	table.insert(queue, result)
	if Reveal.Active then
		return
	end
	Reveal.Active = true
	while #queue > 0 do
		local nextResult = table.remove(queue, 1)
		local ok, err: any = pcall(function(): any
			play(nextResult)
			return nil
		end)
		if not ok then
			-- Kamera und HUD dürfen niemals hängen bleiben
			warn("[Reveal]", err)
			info.Visible = false
			cinema.Visible = false
			flash.BackgroundTransparency = 1
			local stage = Workspace:FindFirstChild("RevealStage")
			if stage then
				stage:Destroy()
			end
			(Workspace.CurrentCamera :: Camera).CameraType = Enum.CameraType.Custom
			Hud.SetVisible(true)
		end
	end
	Reveal.Active = false
end

function Reveal.Start()
	gui = Theme.New("ScreenGui", {
		Name = "Reveal", ResetOnSpawn = false, DisplayOrder = 10, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	flash = Theme.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = gui })
	-- Kinobalken und abgedunkelte Ränder
	cinema = Theme.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	for _, side in { 0, 1 } do
		Theme.New("Frame", { AnchorPoint = Vector2.new(0, side), Position = UDim2.fromScale(0, side), Size = UDim2.fromScale(1, 0.1), BackgroundColor3 = Color3.new(), ZIndex = 2, Parent = cinema })
		Theme.New("Frame", { AnchorPoint = Vector2.new(0, side), Position = UDim2.fromScale(0, 0.1 + side * 0.8), Size = UDim2.fromScale(1, 0.24), BackgroundColor3 = Color3.new(), Parent = cinema }, {
			Theme.New("UIGradient", { Rotation = if side == 0 then 90 else -90, Transparency = NumberSequence.new(0.35, 1) }),
		})
		Theme.New("Frame", { AnchorPoint = Vector2.new(side, 0), Position = UDim2.fromScale(side, 0.1), Size = UDim2.fromScale(0.2, 0.8), BackgroundColor3 = Color3.new(), Parent = cinema }, {
			Theme.New("UIGradient", { Rotation = side * 180, Transparency = NumberSequence.new(0.35, 1) }),
		})
	end
	local corner = Theme.New("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0.1, 12), Size = UDim2.fromOffset(312, 118), BackgroundTransparency = 1, ZIndex = 3, Parent = cinema })
	Theme.AutoScale(corner)
	eggCard = Theme.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(28, 32, 48), Parent = corner }, { Theme.Corner(6), Theme.Stroke(4) })

	local holder = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.fromOffset(620, 180), BackgroundTransparency = 1, ZIndex = 6, Parent = gui,
	})
	Theme.AutoScale(holder)
	info = Theme.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = holder })
	infoScale = Theme.New("UIScale", { Parent = info })
	nameLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 58), Position = UDim2.fromOffset(0, 10), Outline = 6, Parent = info })
	rarityLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 32), Position = UDim2.fromOffset(0, 72), Outline = 4, Parent = info })
	oddsLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 38), Position = UDim2.fromOffset(0, 106), TextColor3 = Theme.Yellow, Outline = 5, Parent = info })
	incomeLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 25), Position = UDim2.fromOffset(0, 150), TextColor3 = Theme.Money, Outline = 3.5, Parent = info })
	newLabel = Theme.Text({ Text = "NEU!", Size = UDim2.fromOffset(100, 38), Position = UDim2.fromOffset(18, 70), Rotation = -14, TextColor3 = Theme.Red, Outline = 5, Parent = info })
end

return Reveal
