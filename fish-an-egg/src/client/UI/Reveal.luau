--!strict
-- Schlupf-Animation auf einer eigenen Bühne hoch über der Insel: Das Ei wackelt und platzt, das Pet erscheint,
-- darüber klettert die Zahl bis zur echten Chance ("1 ZU 100.000"), danach wächst das Pet auf seine Grösse.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local EggBuilder = require(ReplicatedStorage.Shared.Builders.EggBuilder)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local Freeze = require(script.Parent.Parent.Freeze)
local Hud = require(script.Parent.Hud)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

local Reveal = { Active = false }

local STAGE_HEIGHT = 420 -- so hoch über dem Brutplatz: kein Zaun, kein anderes Ei und keine Figur steht im Bild
local TIERS = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

local gui: ScreenGui
local flash: Frame
local info: Frame
local rarityLabel: TextLabel
local nameLabel: TextLabel
local oddsLabel: TextLabel
local incomeLabel: TextLabel
local newLabel: TextLabel
local infoScale: UIScale
local odds: Frame
local oddsScale: UIScale
local luckyLabel: TextLabel
local sizeLabel: TextLabel
local sizeScale: UIScale
local cinema: Frame
local eggCard: Frame
local queue: { any } = {}

function Reveal.Confetti(parent: Instance, origin: CFrame, colors: { Color3 }, amount: number)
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

-- Karte unten links: aus welchem Ei das Pet stammt und mit welchem Glück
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
	local chip = Theme.Box(Theme.Orange, { Size = UDim2.fromOffset(130, 26), Position = UDim2.fromOffset(108, 46), Parent = eggCard }, 14, 2.5)
	Theme.Text({ Text = zoneName, Size = UDim2.fromScale(0.9, 0.62), Position = UDim2.fromScale(0.05, 0.14), Outline = 2, Parent = chip })
	Theme.Text({
		Text = `x{Format.Short(Formulas.PetLuck(State.Data.Rebirths, State.Data.Passes))} Glück`, Size = UDim2.fromOffset(192, 28), Position = UDim2.fromOffset(108, 80),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = eggCard,
	})
end

type Stage = { Folder: Folder, Rays: { { Part: BasePart, Angle: number } }, Lights: { BasePart }, Backdrop: BasePart }

local function block(parent: Instance, size: Vector3, at: CFrame, color: Color3, neon: boolean, transparency: number?): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.Parent = parent
	return part
end

-- Bühne: runde Stufen, dunkler Hintergrund und Strahlen, die sich hinter dem Pet drehen
local function buildStage(origin: CFrame): Stage
	local folder = Instance.new("Folder")
	folder.Name = "RevealStage"
	folder.Parent = Workspace
	local stage: Stage = { Folder = folder, Rays = {}, Lights = {}, Backdrop = block(folder, Vector3.new(220, 160, 1), origin * CFrame.new(0, 0, 34), Color3.fromRGB(24, 16, 62), false) }
	for index, ring in { { 7.4, Color3.fromRGB(54, 44, 116) }, { 5.6, Color3.fromRGB(86, 70, 176) } } :: { { any } } do
		for turn = 0, 3 do
			block(folder, Vector3.new(ring[1] * 2, 0.6, ring[1] * 0.83), origin * CFrame.new(0, -0.9 + index * 0.3, 0) * CFrame.Angles(0, turn * math.pi / 4, 0), ring[2], false)
		end
	end
	for index = 0, 15 do -- leuchtende Steine am Rand
		table.insert(stage.Lights, block(folder, Vector3.new(0.9, 0.5, 0.9), origin * CFrame.Angles(0, index * math.pi / 8, 0) * CFrame.new(0, -0.2, -6.7), Theme.White, true))
	end
	for index = 0, 11 do
		table.insert(stage.Rays, { Part = block(folder, Vector3.new(if index % 2 == 0 then 5 else 3, 60, 0.4), CFrame.new(), Theme.White, true, 0.82), Angle = index * math.pi / 6 })
	end
	return stage
end

local function paintStage(stage: Stage, origin: CFrame, color: Color3, time: number, power: number)
	stage.Backdrop.Color = Color3.fromRGB(24, 16, 62):Lerp(Theme.Dark(color), 0.35 + 0.35 * power)
	for index, ray in stage.Rays do
		ray.Part.Color = color:Lerp(Theme.White, if index % 2 == 0 then 0.45 else 0.1)
		ray.Part.Transparency = 0.9 - 0.3 * power
		ray.Part.CFrame = origin * CFrame.new(0, 3, 30 + index * 0.05) * CFrame.Angles(0, 0, ray.Angle + time * (0.25 + power)) * CFrame.new(0, 33, 0)
	end
	for index, light in stage.Lights do
		light.Color = if (index + math.floor(time * (4 + power * 10))) % 4 == 0 then Theme.White else color
	end
end

-- Ring, der sich vom Pet aus über die Bühne ausbreitet
local function shockwave(stage: Stage, origin: CFrame, color: Color3)
	for index = 0, 23 do
		local at = origin * CFrame.Angles(0, index * math.pi / 12, 0)
		local piece = block(stage.Folder, Vector3.new(1.1, 0.35, 0.5), at * CFrame.new(0, 0.3, -1.5), color:Lerp(Theme.White, index % 2 * 0.6), true)
		Theme.Tween(piece, 0.7, { CFrame = at * CFrame.new(0, 0.6, -15), Transparency = 1 })
	end
end

-- Eigene Figur und alle anderen ausblenden, auch Aura und Schrift
function Reveal.HideCharacters(hide: boolean)
	for _, player in Players:GetPlayers() do
		for _, item in if player.Character then player.Character:GetDescendants() else {} do
			if item:IsA("BasePart") or item:IsA("Decal") or item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
				(item :: any).LocalTransparencyModifier = if hide then 1 else 0
			end
		end
	end
end

-- Farbe der Seltenheit, an der die kletternde Zahl gerade vorbeikommt
local function tierColor(oneIn: number): Color3
	local tier = math.clamp(math.floor(math.log10(math.max(oneIn, 1)) * 0.8) + 1, 1, #TIERS)
	return Config.Rarities[TIERS[tier]].Color
end

local function play(result: any)
	local camera = Workspace.CurrentCamera :: Camera
	local character = Players.LocalPlayer.Character
	local settings = Config.Game.Reveal
	local pet = Config.Pets[result.Pet]
	local rarity = Config.Rarities[pet.Rarity]
	local item = { Id = result.Pet, Size = result.Size }
	local size = Formulas.Size(item)
	local climbSeconds, growSeconds = Formulas.RevealTimes(result.Chance, size.Order)
	local ground = result.Origin or (if character then character:GetPivot() else CFrame.new(0, 5, 0))
	local origin: CFrame = CFrame.new(ground.Position + Vector3.new(0, STAGE_HEIGHT, 0))

	Freeze.Set("Reveal", true) -- während der Animation bleibt die Figur stehen
	Hud.SetVisible(false)
	fillEggCard(result.Egg)
	cinema.Visible = true
	local stage = buildStage(origin)
	local egg = EggBuilder.Build(result.Egg, 1.25)
	egg:PivotTo(origin)
	egg.Parent = stage.Folder

	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60
	-- Eier und Pets blicken nach -Z, also filmt die Kamera von dort
	local function view(distance: number, height: number): CFrame
		return CFrame.lookAt((origin * CFrame.new(0, height, -distance)).Position, (origin * CFrame.new(0, height * 0.82, 0)).Position)
	end
	local far, near = view(11, 2.9), view(6.6, 2.5)
	local eggColor = Config.Eggs[result.Egg].Base

	-- 1. Zoom + immer heftigeres Wackeln
	local started = os.clock()
	local lastBeat = -1
	flash.BackgroundColor3 = Color3.new()
	flash.BackgroundTransparency = 0
	Theme.Tween(flash, 0.35, { BackgroundTransparency = 1 })
	while true do
		local time = os.clock() - started
		if time >= settings.Wobble then
			break
		end
		local progress = time / settings.Wobble
		Reveal.HideCharacters(true)
		camera.CFrame = far:Lerp(near, progress * progress)
		paintStage(stage, origin, eggColor, time, progress)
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
	flash.BackgroundColor3 = Theme.White
	flash.BackgroundTransparency = 0
	Sfx.Play("Flash")
	egg:Destroy()
	local model: Model
	local function show(scale: number)
		if model then
			model:Destroy()
		end
		model = PetBuilder.Build(result.Pet, 0.9 / rarity.Scale * scale)
		model:PivotTo(origin)
		model.Parent = stage.Folder
	end
	show(1)
	Reveal.Confetti(stage.Folder, origin, { eggColor, pet.Primary, pet.Accent, Theme.White }, 14)
	Theme.Tween(flash, 0.5, { BackgroundTransparency = 1 })

	-- 3. Pet ist zu sehen, darüber klettert die Zahl
	local oneIn = 1 / result.Chance
	local isCommon = oneIn < settings.OddsFrom
	local lucky = result.Lucky or 1
	odds.Visible = true
	luckyLabel.Text = if isCommon then "GLÜCKSZAHL" else ""
	started = os.clock()
	local lastStep = -1
	local color = Theme.White
	while true do
		local time = os.clock() - started
		local progress = math.min(time / climbSeconds, 1)
		-- kurz vor dem Ziel wird die Zahl langsamer
		local eased = 1 - (1 - progress) ^ 2.2
		if isCommon then
			oddsLabel.Text = Format.Grouped(math.max(1, math.round(lucky * eased)))
		else
			local value = if progress >= 1 then oneIn else oneIn ^ eased
			oddsLabel.Text = "1 ZU " .. Format.Grouped(math.round(value))
			color = tierColor(value)
		end
		oddsLabel.TextColor3 = color
		local step = math.floor(eased * climbSeconds * 9)
		if step ~= lastStep then
			lastStep = step
			Sfx.Play("Click", 0.7 + eased * 1.2)
			oddsScale.Scale = 1.1
		end
		oddsScale.Scale += (1 + eased * 0.12 - oddsScale.Scale) * 0.25
		local power = if isCommon then 0.2 else math.min(1, math.log10(oneIn) / 8) * eased
		Reveal.HideCharacters(true)
		paintStage(stage, origin, color, time + 2, power)
		local shake = power * eased * 0.12
		camera.CFrame = near:Lerp(far, 0.45) * CFrame.new(math.sin(time * 71) * shake, math.cos(time * 63) * shake, 0)
		local hop = math.abs(math.sin(time * 5)) * 0.4 * math.max(0, 1 - time / 1.4)
		model:PivotTo(origin * CFrame.new(0, hop, 0) * CFrame.Angles(0, math.sin(time * 2.2) * 0.5, 0))
		if progress >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end

	-- 4. Die Zahl steht: Knall in der Farbe der Seltenheit
	color = rarity.Color
	oddsLabel.TextColor3 = color
	luckyLabel.Text = if isCommon then "GLÜCKSZAHL" else `GLÜCKSZAHL {Format.Grouped(lucky)}`
	oddsScale.Scale = 1.7
	Theme.Tween(oddsScale, 0.4, { Scale = 1.12 }, Enum.EasingStyle.Back)
	flash.BackgroundColor3 = color:Lerp(Theme.White, 0.4)
	flash.BackgroundTransparency = if isCommon then 0.7 else 0.25
	Theme.Tween(flash, 0.5, { BackgroundTransparency = 1 })
	Sfx.Play("Reveal", 0.9 + rarity.Order * 0.05)
	shockwave(stage, origin, color)
	Reveal.Confetti(stage.Folder, origin, { color, pet.Primary, pet.Accent, Theme.White }, 10 + rarity.Order * 12)

	local loud = math.min(1, math.log10(oneIn) / 8)
	local scale, step = 1, 1
	local function frame(time: number, shake: number)
		Reveal.HideCharacters(true)
		paintStage(stage, origin, color, time * 1.6, 0.35 + loud * 0.65)
		-- je grösser das Pet, desto weiter weg steht die Kamera
		local pull = view(9.4 * (0.4 + 0.6 * scale), 2.6 * (0.4 + 0.6 * scale))
		camera.CFrame = camera.CFrame:Lerp(pull, 0.2) * CFrame.new(math.sin(time * 70) * shake, math.cos(time * 63) * shake, 0)
		model:PivotTo(origin * CFrame.new(0, math.abs(math.sin(time * 5)) * 0.4 * shake, 0) * CFrame.Angles(0, math.sin(time * 1.6) * 0.45, 0))
		RunService.RenderStepped:Wait()
	end

	-- 5. Besondere Grösse: das Pet wächst Stufe für Stufe
	started = os.clock()
	while step < size.Order do
		step += 1
		local current = Config.Sizes.List[step]
		scale = current.Scale
		show(scale)
		sizeLabel.Text = current.Name .. "!"
		sizeLabel.TextColor3 = current.Color
		sizeLabel.Visible = true
		sizeScale.Scale = 1.9
		Theme.Tween(sizeScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		Sfx.Play("Flash", 0.8 + step * 0.12)
		shockwave(stage, origin, current.Color)
		Reveal.Confetti(stage.Folder, origin, { current.Color, Theme.White }, 8)
		local begin = os.clock()
		while os.clock() - begin < growSeconds / (size.Order - 1) do
			frame(os.clock() - started, 0.25 * math.max(0, 1 - (os.clock() - begin) * 3))
		end
	end

	-- 6. Name und Einkommen
	rarityLabel.Text = rarity.Name:upper()
	rarityLabel.TextColor3 = rarity.Color
	nameLabel.Text = Formulas.PetName(item)
	nameLabel.TextColor3 = size.Color
	incomeLabel.Text = `{Format.Money(Formulas.PetIncome(item))}/s` .. (if result.Placed then "  ·  im Gehege" else "  ·  im Rucksack")
	newLabel.Visible = result.New
	info.Visible = true
	infoScale.Scale = 0.2
	Theme.Tween(infoScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	local begin = os.clock()
	while os.clock() - begin < settings.Hold do
		frame(os.clock() - started, loud * 0.3 * math.max(0, 1 - (os.clock() - begin) * 2.5))
	end
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	camera.FieldOfView = oldFov
end

-- Räumt immer auf, auch nach einem Fehler: Kamera, Anzeige und Figur dürfen nie hängen bleiben
local function cleanUp()
	info.Visible = false
	odds.Visible = false
	sizeLabel.Visible = false
	cinema.Visible = false
	flash.BackgroundTransparency = 1
	local stage = Workspace:FindFirstChild("RevealStage")
	if stage then
		stage:Destroy()
	end
	local camera = Workspace.CurrentCamera :: Camera
	if camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
	end
	Reveal.HideCharacters(false)
	Freeze.Set("Reveal", false)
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
			warn("[Reveal]", err)
			;(Workspace.CurrentCamera :: Camera).FieldOfView = 70
		end
		cleanUp()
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
	local corner = Theme.New("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 0.9, -12), Size = UDim2.fromOffset(312, 118), BackgroundTransparency = 1, ZIndex = 3, Parent = cinema })
	Theme.AutoScale(corner)
	eggCard = Theme.Box(Theme.Deep, { Size = UDim2.fromScale(1, 1), Parent = corner }, 20, 4)

	-- oben die kletternde Zahl
	local top = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.115), Size = UDim2.fromOffset(860, 150), BackgroundTransparency = 1, ZIndex = 6, Parent = gui,
	})
	Theme.AutoScale(top)
	odds = Theme.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = top })
	oddsScale = Theme.New("UIScale", { Parent = odds })
	luckyLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 104), Outline = 4, Parent = odds })
	oddsLabel = Theme.Text({ Name = "Odds", Size = UDim2.new(1, 0, 0, 92), Position = UDim2.fromOffset(0, 8), Outline = 8, Parent = odds })

	-- unten Grösse, Name und Einkommen
	local holder = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.89), Size = UDim2.fromOffset(700, 220), BackgroundTransparency = 1, ZIndex = 6, Parent = gui,
	})
	Theme.AutoScale(holder)
	sizeLabel = Theme.Text({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 0, 0, 78), Position = UDim2.new(0.5, 0, 0, 30), Rotation = -4, Outline = 8, Visible = false, Parent = holder })
	sizeScale = Theme.New("UIScale", { Parent = sizeLabel })
	info = Theme.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = holder })
	infoScale = Theme.New("UIScale", { Parent = info })
	rarityLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 32), Position = UDim2.fromOffset(0, 74), Outline = 4, Parent = info })
	nameLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 58), Position = UDim2.fromOffset(0, 108), Outline = 6, Parent = info })
	incomeLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 172), TextColor3 = Theme.Money, Outline = 3.5, Parent = info })
	newLabel = Theme.Text({ Text = "NEU!", Size = UDim2.fromOffset(110, 42), Position = UDim2.fromOffset(96, 66), Rotation = -14, TextColor3 = Theme.Red, Outline = 5, Parent = info })
end

return Reveal
