--!strict
-- Schlupf-Animation: Jede Welt hat ihren eigenen Film (client/Films), hoch über der Insel. Hier laufen die Einstellungen
-- eines Films ab, dann klettert die Zahl bis zur echten Chance ("1 ZU 100.000") und das Pet wächst auf seine Grösse.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local EggBuilder = require(ReplicatedStorage.Shared.Builders.EggBuilder)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local Films = require(script.Parent.Parent.Films)
local Creature = require(ReplicatedStorage.Shared.Builders.Creature)
local RevealFx = require(script.Parent.Parent.RevealFx)
local Freeze = require(script.Parent.Parent.Freeze)
local Hud = require(script.Parent.Hud)
local OddsCounter = require(script.Parent.OddsCounter)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

local Reveal = { Active = false }

local STAGE_HEIGHT = 420 -- so hoch über dem Brutplatz: kein Zaun, kein anderes Ei und keine Figur steht im Bild

local gui: ScreenGui
local flash: Frame
local info: Frame
local rarityLabel: TextLabel
local nameLabel: TextLabel
local incomeLabel: TextLabel
local newLabel: TextLabel
local infoScale: UIScale
local odds: OddsCounter.Counter -- die grosse Zahl
local sizeLabel: TextLabel
local sizeScale: UIScale
local cinema: Frame
local eggCard: Frame
local awaken: TextLabel
local skipButton: TextButton
local allButton: TextButton -- nur da, wenn noch mehr Eier warten
local skipped = false
local resultSince: number? = nil -- seit wann das Ergebnis zu sehen ist
local queue: { any } = {}
local dropped = 0 -- übersprungene Filme aus der Warteschlange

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

-- Karte unten links: aus welchem Ei das Pet stammt und mit welchem Glück, oder von welchem Boss
local function fillCard(eggId: string?, boss: any)
	for _, child in eggCard:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local picture = Theme.Box(Theme.Yellow, { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(12, 12), Parent = eggCard })
	local title, place, note = boss and boss.Name, "Boss-Kampf", "Gewonnen!"
	if eggId then
		local egg = Config.Eggs[eggId]
		title, place, note = egg.Name, if Config.Extra[egg.Zone] then Config.Extra[egg.Zone].From else place, `x{Format.Short(Formulas.PetLuck(State.Data.Rebirths, State.Data.Passes))} Glück`
		for _, zone in Config.Zones do
			place = if zone.Id == egg.Zone then zone.Name else place
		end
		Thumb.New("Egg", eggId, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = picture })
	else
		Thumb.New("Rod", State.Data.EquippedRod, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = picture })
	end
	Theme.Text({ Text = title, Size = UDim2.fromOffset(192, 30), Position = UDim2.fromOffset(108, 12), TextXAlignment = Enum.TextXAlignment.Left, Parent = eggCard })
	local chip = Theme.Box(Theme.Orange, { Size = UDim2.fromOffset(130, 26), Position = UDim2.fromOffset(108, 46), Parent = eggCard }, 14, 2.5)
	Theme.Text({ Text = place, Size = UDim2.fromScale(0.9, 0.62), Position = UDim2.fromScale(0.05, 0.14), Outline = 2, Parent = chip })
	Theme.Text({
		Text = note, Size = UDim2.fromOffset(192, 28), Position = UDim2.fromOffset(108, 80),
		TextXAlignment = Enum.TextXAlignment.Left, Parent = eggCard,
	})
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

-- Macht aus einem Pet einen schwarzen Umriss mit leuchtendem Rand
local function darken(model: Model, color: Color3)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Color = Color3.fromRGB(8, 10, 22)
			item.Material = Enum.Material.SmoothPlastic
			if item:IsA("UnionOperation") then
				item.UsePartColor = true
			elseif item:IsA("MeshPart") then
				item.TextureID = ""
			end
		elseif item:IsA("ParticleEmitter") or item:IsA("Light") then
			(item :: any).Enabled = false
		end
	end
	Theme.New("Highlight", { FillColor = Color3.fromRGB(8, 10, 22), FillTransparency = 0, OutlineColor = color, Parent = model })
end

local function blink(color: Color3, strength: number, seconds: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - strength
	Theme.Tween(flash, seconds, { BackgroundTransparency = 1 })
end

local function play(result: any)
	local camera = Workspace.CurrentCamera :: Camera
	local character = Players.LocalPlayer.Character
	local settings = Config.Game.Reveal
	-- Boss-Pets kommen ohne Ei
	local pet, egg, boss = Config.Pets[result.Pet], if result.Egg then Config.Eggs[result.Egg] else nil, Config.Boss.ByPet[result.Pet]
	local rarity = Config.Rarities[pet.Rarity]
	local item = { Id = result.Pet, Size = result.Size }
	local size = Formulas.Size(item)
	local climbSeconds, growSeconds = Formulas.RevealTimes(result.Chance, size.Order, rarity.Order)
	local golden = egg ~= nil and result.Egg:find("RareEgg$") ~= nil
	local tier = Formulas.RevealTier(rarity.Order, size.Order)
	local ground = result.Origin or (if character then character:GetPivot() else CFrame.new(0, 5, 0))
	local origin: CFrame = CFrame.new(ground.Position + Vector3.new(0, STAGE_HEIGHT, 0))

	skipped, resultSince = false, nil
	Theme.SetText(skipButton, "Überspringen")
	Freeze.Set("Reveal", true) -- während der Animation bleibt die Figur stehen
	Hud.SetVisible(false)
	fillCard(result.Egg, boss)
	cinema.Visible = true
	RevealFx.Save()
	local kit = Films.Kit.new(origin, "RevealStage")
	kit.Subject = if boss then boss.Id else ""
	local film = Films.Play(if golden then "Golden" elseif egg then egg.Zone else "Boss", kit)
	local fx = RevealFx.new(kit.Folder, origin * film.Stand, film.Glow, film.Light or 0)
	kit.Boom = function(power: number, tone: Color3, at: Vector3, big: boolean?)
		fx:Move(origin * CFrame.new(at))
		fx:Blast(power, tone, 0, big)
	end

	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	-- wiederholt `step` jedes Bild; beim Überspringen kommt nur noch das letzte Bild
	local function run(seconds: number, step: (time: number, progress: number) -> ())
		local started = os.clock()
		while true do
			local time = if skipped then seconds else os.clock() - started
			local progress = math.min(time / seconds, 1)
			Reveal.HideCharacters(true)
			step(time, progress)
			if progress >= 1 then
				return
			end
			RunService.RenderStepped:Wait()
		end
	end
	local color = rarity.Color
	local began = os.clock()

	-- Darsteller: das Ei, dunkle Umrisse aus demselben Ei und das Pet
	local model: Model? = if egg then EggBuilder.Build(result.Egg, 1.25) else nil
	local shapes: { string } = {}
	if egg then
		for _, entry in egg.Pets do
			table.insert(shapes, entry.Id)
		end
	else
		for id in Config.Boss.ByPet do
			table.insert(shapes, id)
		end
	end
	local own = table.find(shapes, result.Pet)
	if own then
		table.remove(shapes, own)
	end
	local dark: { [string]: Model } = {}
	local pets: Model? = nil
	local tall, middle = 5, 2.5 -- Höhe und Mitte des Pets, danach richtet sich die Kamera
	local function shadow(who: number, scale: number): Model
		local id = if who <= 0 or #shapes == 0 then result.Pet else shapes[(who - 1) % #shapes + 1]
		local key = `{id}{scale}`
		if not dark[key] then
			dark[key] = PetBuilder.Build(id, 0.9 / Config.Rarities[Config.Pets[id].Rarity].Scale * scale)
			darken(dark[key], film.Glow)
		end
		return dark[key]
	end
	local function show(scale: number)
		if pets then
			pets:Destroy()
		end
		local pose = PetBuilder.Build(result.Pet, 0.9 / rarity.Scale * scale)
		local low, high = Creature.Extents(pose)
		tall, middle = math.max(high.Y - low.Y, 3.5 * scale), (low.Y + high.Y) / 2
		pose:PivotTo(origin * film.Stand)
		pose.Parent = kit.Folder
		-- leuchtende Kante in der Farbe der Seltenheit
		Theme.New("Highlight", { FillTransparency = 1, OutlineColor = rarity.Color:Lerp(Theme.White, 0.3), OutlineTransparency = 0.25, Parent = pose })
		pets = pose
	end
	local eye = CFrame.new()
	-- ein Bild auf die Leinwand
	local function film24(time: number, tone: Color3, power: number)
		camera.CFrame = origin * kit.Eye * CFrame.new(math.sin(time * 71) * kit.Shake, math.cos(time * 63) * kit.Shake, 0)
		camera.FieldOfView = kit.Fov
		if kit.Dome then
			kit:Put(kit.Dome, CFrame.new(kit.Eye.Position))
		end
		fx:Update(tone, time, power, camera.CFrame, 24)
	end

	-- 1. Der Film: Einstellungen je nach Seltenheit, zusammen immer so lang wie in Config.Game.Reveal.Film
	flash.BackgroundColor3 = Color3.new()
	flash.BackgroundTransparency = 0
	Theme.Tween(flash, 0.35, { BackgroundTransparency = 1 })
	local shots, weight = {}, 0
	for _, shot in film.Shots do
		if tier >= (shot.From or 1) then
			table.insert(shots, shot)
			weight += shot.Weight
		end
	end
	odds:Reset()
	odds:Set("1 ZU", "???")
	odds:Paint(Theme.White, true)
	for index, shot in shots do
		local last = index == #shots
		odds.Frame.Visible = shot.Guess == true
		awaken.Visible = shot.Say == true
		awaken.Text = film.Say
		awaken.TextColor3 = film.Glow:Lerp(Theme.White, 0.5)
		kit.Shake = 0
		if last then
			show(1)
			blink(Theme.White, 0.8, 0.45)
			Sfx.Play("Flash", 0.8)
		elseif index > 1 then
			blink(film.Glow:Lerp(Theme.White, 0.4), 0.3, 0.22) -- weicher Schnitt
			Sfx.Play(if index % 2 == 0 then "Splash" else "Catch", 0.5 + index * 0.08)
		end
		if shot.Start then
			shot.Start()
		end
		local lastBeat = -1
		run(settings.Film[tier] * shot.Weight / weight, function(_, progress)
			local time = os.clock() - began
			kit.EggAt, kit.PetAt = nil, nil
			table.clear(kit.Ghosts)
			shot.Step(progress, time)
			local at = kit.EggAt :: CFrame?
			if model then
				model.Parent = if at then kit.Folder else nil
				if at then
					model:PivotTo(origin * at)
				end
			end
			local used: { [Model]: boolean } = {}
			for _, ghost in kit.Ghosts do
				local shape = shadow(ghost.Who, ghost.Scale)
				used[shape] = true
				shape:PivotTo(origin * ghost.At)
				shape.Parent = kit.Folder
			end
			for _, shape in dark do
				if not used[shape] then
					shape.Parent = nil
				end
			end
			if pets then
				pets:PivotTo(origin * (kit.PetAt or film.Stand))
			end
			if shot.Say then
				awaken.TextTransparency = 1 - math.sin(progress * math.pi) ^ 0.5
			end
			if shot.Guess then
				odds:Step()
			end
			local beat = math.floor(progress * 5)
			if beat ~= lastBeat then
				lastBeat = beat
				Sfx.Play(if shot.Guess then "Click" else "Wobble", 0.6 + index * 0.1 + progress * 0.4)
			end
			film24(time, film.Glow, 0)
		end)
	end
	awaken.Visible = false
	if model then
		model:Destroy()
	end
	for _, other in dark do
		other:Destroy()
	end
	kit.Shake = 0

	-- 2. Schlussbild: Die Kamera kreist um das Pet, genau so weit weg, dass Zahl und Name es nicht verdecken
	local closing = os.clock()
	local turnAway = CFrame.identity
	local function stay(tone: Color3, power: number, shake: number, scale: number, blend: number)
		local time = os.clock() - closing
		local around, lift = film.View(time)
		local base = film.Stand.Position
		local center = base + Vector3.new(0, middle, 0)
		local way = (CFrame.Angles(0, around, 0) * CFrame.Angles(lift, 0, 0)):VectorToWorldSpace(Vector3.new(0, 0, -1))
		local distance = math.clamp(tall * 2.55, 9, 46)
		kit.Shake = shake
		local wanted = CFrame.lookAt(center + way * distance, center)
		eye = eye:Lerp(wanted, blend)
		kit.Eye, kit.Fov = eye, 60
		turnAway = CFrame.new(center - Vector3.new(0, 4, 0)) * CFrame.Angles(0, around, 0)
		fx:Move(origin * turnAway)
		if pets then
			pets:PivotTo(origin * film.Stand * (if film.Pose then film.Pose(time) else CFrame.Angles(0, math.sin(time * 1.4) * 0.45, 0)))
		end
		if film.Idle then
			film.Idle(time, tone)
		end
		odds:Step()
		film24(os.clock() - began, tone, if film.Rays then power else 0)
	end
	eye = kit.Eye
	local stand = origin * film.Stand
	Reveal.Confetti(kit.Folder, stand, { film.Glow, pet.Primary, pet.Accent, Theme.White }, 14)

	-- 3. Darüber klettert die Zahl
	local oneIn = 1 / result.Chance
	local isCommon = egg ~= nil and oneIn < settings.OddsFrom
	local lucky = result.Lucky or 1
	local loud = math.min(1, math.log10(oneIn) / 8)
	odds:Reset()
	odds:Paint(Theme.White, false)
	local lastStep, lastDigits, height = -1, 0, 1
	run(climbSeconds, function(_, progress)
		-- kurz vor dem Ziel wird die Zahl langsamer
		local eased = 1 - (1 - progress) ^ 2.2
		if isCommon then
			height = math.max(1, lucky * eased)
			odds:Set("GLÜCKSZAHL", Format.Grouped(math.round(height)))
		else
			local value = if progress >= 1 then oneIn else oneIn ^ eased
			odds:Set("1 ZU", Format.Grouped(math.round(value)))
			height = value
		end
		-- die Farbe wandert mit der Höhe, bei jeder neuen Stelle knallt es kurz
		color = OddsCounter.ColorAt(height)
		odds:Paint(color, false)
		local digits = #tostring(math.round(height))
		if digits ~= lastDigits then
			if lastDigits > 0 and digits > lastDigits then
				odds:Pop()
				Sfx.Play("Flash", 0.7 + digits * 0.09)
			end
			lastDigits = digits
		end
		local step = math.floor(eased * climbSeconds * 9)
		if step ~= lastStep then
			lastStep = step
			Sfx.Play("Click", 0.7 + eased * 1.2)
			odds.Scale.Scale = 1.06 + eased * 0.1
		end
		local power = if isCommon then 0.15 else loud * eased
		stay(color, power * 0.8, power * eased * 0.08, 1, if skipped then 1 else 0.12)
	end)

	-- 4. Die Zahl steht: Knall in der Farbe der Seltenheit
	color = rarity.Color
	odds:Paint(OddsCounter.ColorAt(height), tier >= 6 or not isCommon and oneIn >= OddsCounter.RainbowFrom) -- ganz oben läuft ein Regenbogen durch die Ziffern
	odds:Land()
	blink(color:Lerp(Theme.White, 0.4), if isCommon then 0.25 else 0.42, 0.4)
	fx:Blast(0.4 + loud * 0.4, color, 9) -- über dem Pet, damit es sichtbar bleibt
	Sfx.Play("Reveal", 0.9 + rarity.Order * 0.05)
	Reveal.Confetti(kit.Folder, stand, { color, pet.Primary, pet.Accent, Theme.White }, 10 + rarity.Order * 12)

	local scale, step = 1, 1
	local function frame(shake: number)
		stay(color, 0.3 + loud * 0.5, shake * 0.6, scale, 0.12)
	end

	-- 5. Besondere Grösse: das Pet wächst Stufe für Stufe
	while step < size.Order do
		step += 1
		local grown = Config.Sizes.List[step]
		scale = grown.Scale
		show(scale)
		sizeLabel.Text = grown.Name .. "!"
		sizeLabel.TextColor3 = grown.Color
		sizeLabel.Visible = true
		sizeScale.Scale = 1.9
		Theme.Tween(sizeScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		Sfx.Play("Flash", 0.8 + step * 0.12)
		fx:Blast(0.6, grown.Color, 7)
		Reveal.Confetti(kit.Folder, stand, { grown.Color, Theme.White }, 8)
		run(growSeconds / (size.Order - 1), function(time)
			frame(0.25 * math.max(0, 1 - time * 3))
		end)
	end

	-- 6. Name und Einkommen, auch nach dem Überspringen zu lesen, bis die Zeit um ist oder "Weiter" gedrückt wird
	skipped, resultSince = false, os.clock()
	Theme.SetText(skipButton, "Weiter")
	rarityLabel.Text = rarity.Name:upper()
	rarityLabel.TextColor3 = rarity.Color
	nameLabel.Text = Formulas.PetName(item)
	nameLabel.TextColor3 = size.Color
	incomeLabel.Text = `{Format.Money(Formulas.PetIncome(item))}/s` .. (if result.Placed then "  ·  im Gehege" else "  ·  im Rucksack") .. (if isCommon then "" elseif boss then `  ·  Gehege +{Formulas.Percent(1 + Config.Boss.PetBonus)} % Geld` else `  ·  Glückszahl {Format.Grouped(lucky)}`)
	newLabel.Visible = result.New
	info.Visible = true
	infoScale.Scale = 0.2
	Theme.Tween(infoScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	local rockets = 0
	run(settings.Hold, function(time)
		-- ab legendär: Feuerwerk rund um das Pet
		if tier >= 5 and rockets < math.floor(time / 0.28) then
			rockets += 1
			Reveal.Confetti(kit.Folder, stand * CFrame.Angles(0, rockets * 2.4, 0) * CFrame.new(0, 5, 9), { color, film.Glow, pet.Accent, Theme.White }, 22)
			Sfx.Play("Flash", 0.9 + rockets * 0.08)
		end
		frame(loud * 0.3 * math.max(0, 1 - time * 2.5))
	end)
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	camera.FieldOfView = oldFov
end

-- Räumt immer auf, auch nach einem Fehler: Kamera, Anzeige und Figur dürfen nie hängen bleiben
local function cleanUp()
	info.Visible = false
	odds.Frame.Visible = false
	sizeLabel.Visible = false
	cinema.Visible = false
	awaken.Visible = false
	RevealFx.Restore()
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

-- Überspringt den Film, beim Ergebnis geht es weiter. Ein Doppelklick soll das Ergebnis nicht mit wegklicken.
local function skip()
	if Reveal.Active and not (resultSince and os.clock() - resultSince < 0.5) then
		skipped = true
	end
end

-- Alle wartenden Filme fallen weg, die Pets sind trotzdem da
local function skipAll()
	dropped += #queue
	table.clear(queue)
	allButton.Visible = false
	skipped = true
end

-- Startet die Animation; mehrere Schlüpfer hintereinander laufen nacheinander ab
function Reveal.Play(result: any)
	table.insert(queue, result)
	if Reveal.Active then
		allButton.Visible = true
		return
	end
	Reveal.Active = true
	while #queue > 0 do
		local nextResult = table.remove(queue, 1)
		allButton.Visible = #queue > 0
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
	if dropped > 0 then
		Hud.Toast(if dropped == 1 then "Noch 1 Pet ist geschlüpft!" else `Noch {dropped} Pets sind geschlüpft!`, "Success")
		dropped = 0
	end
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
			Theme.New("UIGradient", { Rotation = if side == 0 then 90 else -90, Transparency = NumberSequence.new(0.62, 1) }),
		})
		Theme.New("Frame", { AnchorPoint = Vector2.new(side, 0), Position = UDim2.fromScale(side, 0.1), Size = UDim2.fromScale(0.2, 0.8), BackgroundColor3 = Color3.new(), Parent = cinema }, {
			Theme.New("UIGradient", { Rotation = side * 180, Transparency = NumberSequence.new(0.62, 1) }),
		})
	end
	local corner = Theme.New("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 0.9, -12), Size = UDim2.fromOffset(312, 118), BackgroundTransparency = 1, ZIndex = 3, Parent = cinema })
	Theme.AutoScale(corner)
	eggCard = Theme.Box(Theme.Deep, { Size = UDim2.fromScale(1, 1), Parent = corner }, 20, 4)

	local side = Theme.New("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 0.9, -12), Size = UDim2.fromOffset(250, 66), BackgroundTransparency = 1, ZIndex = 3, Parent = cinema })
	Theme.AutoScale(side)
	skipButton = Theme.Button({
		Name = "Skip", Text = "Überspringen", Color = Theme.Orange, Radius = 20, Size = UDim2.fromScale(1, 1), Parent = side,
		OnClick = skip,
	})
	allButton = Theme.Button({
		Name = "SkipAll", Text = "Alle überspringen", Color = Theme.Red, Radius = 16, Size = UDim2.new(1, 0, 0, 48), Position = UDim2.fromOffset(0, -60), Visible = false, Parent = side,
		OnClick = skipAll,
	})
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Space and not processed then
			skip()
		end
	end)
	awaken = Theme.Text({ Name = "Awaken", Text = "ETWAS ERWACHT ...", Size = UDim2.fromScale(0.7, 0.07), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.82), Outline = 5, Visible = false, ZIndex = 4, Parent = gui })

	-- oben die kletternde Zahl
	local top = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.115), Size = UDim2.fromOffset(860, 150), BackgroundTransparency = 1, ZIndex = 6, Parent = gui,
	})
	Theme.AutoScale(top)
	odds = OddsCounter.new(top)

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
