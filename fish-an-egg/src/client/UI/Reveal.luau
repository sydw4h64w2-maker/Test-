--!strict
-- Schlupf-Animation auf einer eigenen Bühne hoch über der Insel (RevealStage.luau): Das Ei wackelt und platzt,
-- dunkle Umrisse wechseln sich ab, bei seltenen Pets folgt eine grosse Show (Config.Game.Reveal.Acts).
-- Dann erscheint das Pet, die Zahl klettert bis zur echten Chance ("1 ZU 100.000"), und es wächst auf seine Grösse.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local EggBuilder = require(ReplicatedStorage.Shared.Builders.EggBuilder)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local Starts = require(script.Parent.Parent.RevealOpenings)
local RevealFx = require(script.Parent.Parent.RevealFx)
local RevealStage = require(script.Parent.Parent.RevealStage)
local Freeze = require(script.Parent.Parent.Freeze)
local Hud = require(script.Parent.Hud)
local Sfx = require(script.Parent.Parent.Sfx)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Thumb = require(script.Parent.Thumb)

local Reveal = { Active = false }

local STAGE_HEIGHT = 420 -- so hoch über dem Brutplatz: kein Zaun, kein anderes Ei und keine Figur steht im Bild
local AWAKEN = { -- Text zum Zeichen
	Meadow = "ETWAS BLÜHT AUF ...", Sakura = "DER WIND DREHT SICH ...", Desert = "DAS SIEGEL BRICHT ...", Candy = "WAS IST DA DRIN?", Snow = "DIE KÄLTE KOMMT ...",
	Reef = "DIE TIEFE ERWACHT ...", Volcano = "DIE ERDE BEBT ...", Mushroom = "NICHT EINATMEN ...", Crystal = "DIE KRISTALLE RUFEN ...", Cosmos = "ETWAS SIEHT DICH ...",
}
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
local rainbow: UIGradient -- färbt die Zahl bunt
local awaken: TextLabel
local skipButton: TextButton
local skipped = false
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
	local pet, egg = Config.Pets[result.Pet], Config.Eggs[result.Egg]
	local rarity = Config.Rarities[pet.Rarity]
	local item = { Id = result.Pet, Size = result.Size }
	local size = Formulas.Size(item)
	local climbSeconds, growSeconds = Formulas.RevealTimes(result.Chance, size.Order, rarity.Order)
	local golden = result.Egg:find("RareEgg$") ~= nil
	local tier = Formulas.RevealTier(rarity.Order, size.Order)
	local ground = result.Origin or (if character then character:GetPivot() else CFrame.new(0, 5, 0))
	local origin: CFrame = CFrame.new(ground.Position + Vector3.new(0, STAGE_HEIGHT, 0))

	skipped = false
	skipButton.Visible = true
	Freeze.Set("Reveal", true) -- während der Animation bleibt die Figur stehen
	Hud.SetVisible(false)
	fillEggCard(result.Egg)
	cinema.Visible = true
	local stage = RevealStage.new(origin, egg.Zone, golden)

	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60
	local side = if #egg.Zone % 2 == 0 then 1 else -1 -- von welcher Seite die Kamera kommt
	-- Eier und Pets blicken nach -Z, also filmt die Kamera von dort. angle: seitlich um die Bühne herum
	local function view(distance: number, height: number, look: number?, angle: number?): CFrame
		local around = origin * CFrame.Angles(0, (angle or 0) * side, 0)
		return CFrame.lookAt((around * CFrame.new(0, height, -distance)).Position, (origin * CFrame.new(0, look or height * 0.82, 0)).Position)
	end
	local function shaken(at: CFrame, time: number, shake: number): CFrame
		return at * CFrame.new(math.sin(time * 71) * shake, math.cos(time * 63) * shake, 0)
	end
	-- wiederholt `step` jedes Bild; beim Überspringen kommt nur noch das letzte Bild
	local clock = os.clock()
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
	local far, near = view(11, 2.9), view(6.6, 2.5)
	local eggColor, zoneColor, color = egg.Base, stage.Glow, rarity.Color

	-- 1. Zoom, die Welt macht sich über das Ei her, Licht bricht heraus
	local model: Model = EggBuilder.Build(result.Egg, 1.25)
	model:PivotTo(origin)
	model.Parent = stage.Folder
	flash.BackgroundColor3 = Color3.new()
	flash.BackgroundTransparency = 0
	Theme.Tween(flash, 0.35, { BackgroundTransparency = 1 })
	local lastBeat = -1
	run(settings.Wobble, function(time, progress)
		local pose = stage:Opening(progress, time)
		local up = origin:PointToObjectSpace((pose * CFrame.new(0, 1.8, 0)).Position).Y - 1.8
		camera.CFrame = shaken(view(12 - progress * 2.4, 3.6 + up * 0.35, 1.9 + up * 0.75), time, progress * progress * 0.08)
		stage:Paint(eggColor, time, 0)
		stage:Weather(time)
		stage:Burst(progress, 1.8 + up, time)
		local beat = math.floor(progress * progress * 9)
		if beat ~= lastBeat then
			lastBeat = beat
			Sfx.Play("Wobble", 0.8 + progress)
		end
		model:PivotTo(pose)
	end)
	local broken = model:GetPivot()
	stage:Opening(nil, 0)
	stage:Burst(0, 0, 0)
	stage:Blast(0.7, zoneColor, 2)
	Sfx.Play("Flash")
	blink(Theme.White, 1, 0.35)
	Reveal.Confetti(stage.Folder, broken, { eggColor, egg.Pattern, egg.Accent, Theme.White }, 36)

	-- 2. Welches Pet wird es? Umrisse aus diesem Ei wechseln immer langsamer, der letzte ist der echte
	model:Destroy()
	local shapes: { string } = {}
	for _, entry in egg.Pets do
		if entry.Id ~= result.Pet then
			table.insert(shapes, entry.Id)
		end
	end
	local dark: { [string]: Model } = {}
	local function shadow(id: string): Model
		if not dark[id] then
			dark[id] = PetBuilder.Smooth(id, 0.9 / Config.Rarities[Config.Pets[id].Rarity].Scale, 260)
			darken(dark[id], zoneColor)
			dark[id]:PivotTo(origin)
		end
		return dark[id]
	end
	odds.Visible = true
	oddsLabel.Text = "1 ZU ???"
	oddsLabel.TextColor3 = Theme.White
	luckyLabel.Text = ""
	oddsScale.Scale = 1
	rainbow.Enabled = true
	local current = shadow(shapes[1] or result.Pet)
	current.Parent = stage.Folder
	lastBeat = 0
	local flight, changed = Starts.Flights[stage.Kind], 0
	run(settings.Shuffle, function(time, progress)
		local beat = math.min(11, math.floor((1 - (1 - progress) ^ 2) * 12))
		if beat ~= lastBeat then
			lastBeat = beat
			changed = time
			current.Parent = nil
			current = shadow(if beat >= 11 or #shapes == 0 then result.Pet else shapes[beat % #shapes + 1])
			current.Parent = stage.Folder
			Sfx.Play("Click", 0.7 + beat * 0.08)
		end
		-- am Anfang geht es schnell, am Schluss hat der Umriss Zeit für seinen Auftritt
		current:PivotTo(origin * Starts.Entrances[stage.Kind](math.min(1, (time - changed) / (0.07 + progress * 0.2)), time))
		stage:Weather(time)
		local pop = math.sin(time * 9) * 0.12
		stage:Ring(3.3 + pop, 0, zoneColor)
		stage:Paint(zoneColor, time, 0)
		rainbow.Offset = Vector2.new(math.sin(time * 2) * 0.4, 0)
		camera.CFrame = view(8.6 - progress * 1.2, 2.5, 2)
	end)

	-- 3. Die grosse Show
	local acts: { [string]: (number, number) -> () } = {}
	function acts.Dissolve(time, progress)
		stage:Dissolve(progress, current, zoneColor, color)
		stage:Weather(time)
		stage:Sky(Color3.new(), progress * 0.7)
		current.Parent = nil
		stage:Ring(3.3 + progress * 26, progress, zoneColor:Lerp(color, progress))
		stage:Paint(zoneColor, time, 0)
		camera.CFrame = shaken(view(7.4 + progress * 10, 2.5 + progress * 2, 2 + math.sin(progress * math.pi) * 5 + progress * 2), time, progress ^ 4 * 0.3)
	end
	function acts.Erupt(time, progress)
		stage:Erupt(progress, zoneColor)
		stage:Ripple(progress, 5)
		stage:Weather(time)
		stage:Sky(zoneColor, (1 - progress) ^ 2)
		camera.FieldOfView = 60 + 28 * (1 - progress) ^ 2
		stage:Ring(4 + progress * 34, progress, color)
		stage:Paint(zoneColor, time, 0)
		camera.CFrame = shaken(view(17.4 + progress * 4, 4.5 + progress * 11, 4 - progress * 2, progress * 0.35), time, 0.8 * (1 - progress) ^ 2)
	end
	function acts.Rise(time, progress)
		stage:Finale(progress, 0, 0, time, zoneColor)
		stage:Weather(time)
		local smooth = progress * progress * (3 - 2 * progress)
		stage:Paint(zoneColor, time, 0)
		camera.CFrame = shaken(view(21.4 - progress * 3, 15.5 - progress * 9 + math.sin(progress * math.pi) * flight.Climb, 2 + progress * 2.5, 0.35 - progress * 0.6 + smooth * flight.Turn), time, 0.1)
	end
	local omen = zoneColor:Lerp(color, 0.4)
	local titan: Model? = nil
	function acts.Awaken(time, progress)
		-- der Schatten des Pets steigt riesengross hinter der Bühne auf
		if not titan then
			local giant = PetBuilder.Smooth(result.Pet, 0.9 / rarity.Scale * 10, 420)
			darken(giant, color)
			giant.Parent = stage.Folder
			titan = giant
		end
		(titan :: Model):PivotTo(origin * CFrame.new(0, -38 * (1 - progress) ^ 3 + 2, 40) * CFrame.Angles(0, 0, math.sin(time * 2) * 0.05))
		stage:Weather(time * 2)
		stage:Sky(omen, 0.75 * progress + math.sin(time * 9) * 0.06)
		stage:Bolts(time, math.floor(progress * 5), omen)
		stage:Ripple(time % 1.1 / 1.1, 2)
		stage:Finale(1, progress * 0.35, 0, time, zoneColor:Lerp(color, progress))
		stage:Omen(math.sin(math.min(1, progress * 1.4) * math.pi / 2), time, omen)
		stage:Ring(6 + time * 14 % 16, 0.3 + time * 14 % 16 / 24, color)
		stage:Paint(color, time, 0)
		awaken.Text = if golden then "GOLD ERWACHT ..." else AWAKEN[egg.Zone] or "ETWAS ERWACHT ..."
		awaken.Visible = true
		awaken.TextColor3 = color:Lerp(Theme.White, 0.4)
		awaken.TextTransparency = 1 - math.sin(progress * math.pi) ^ 0.5
		camera.CFrame = shaken(view(18.4 + progress * 3, 6.5 - progress * 4.6, 4.5 + progress * 7, -0.25), time, 0.06 + progress * 0.16)
	end
	local cracked = if tier >= 6 then 0.35 else 0
	function acts.Crack(time, progress)
		awaken.Visible = false
		-- die Schale springt in vier Rucken auf
		local jump = (math.floor(progress * 4) + math.min(1, progress * 4 % 1 * 4)) / 4
		stage:Finale(1, cracked + (1 - cracked) * math.min(1, jump), 0, time, color)
		stage:Paint(color, time, 0)
		stage:Weather(time * 3)
		stage:Bolts(time, if tier >= 5 then 6 elseif progress > 0.5 then 3 else 0, color)
		stage:Ripple(progress * 4 % 1, 2.5)
		stage:Sky(omen, (if tier >= 6 then 0.7 else 0.15) + progress * 0.25)
		camera.FieldOfView = 60 - progress * 14
		if tier >= 6 then
			stage:Omen(math.max(0.01, 1 - progress), time + 2.2, omen)
		end
		camera.CFrame = shaken(view(if tier >= 6 then 21.4 - progress * 4 else 18.4 - progress * 1, if tier >= 6 then 1.9 + progress * 3 else 6.5 - progress * 1.6, if tier >= 6 then 11.5 - progress * 7 else 4.5, -0.25 + progress * 0.15), time, 0.08 + progress * progress * 0.45)
	end
	function acts.Shatter(time, progress)
		stage:Finale(1, 1, progress, time, color)
		stage:Omen(0, time, color)
		stage:Bolts(time, 0, color)
		stage:Weather(time)
		stage:Ripple(progress, 4)
		stage:Sky(color:Lerp(Theme.White, 0.4 * (1 - progress)), (1 - progress) * 0.9)
		if titan then
			titan:Destroy()
			titan = nil
		end
		camera.FieldOfView = 60 + 38 * (1 - progress) ^ 3
		stage:Ring(4 + progress * 36, progress, color)
		stage:Paint(color, time, progress)
		camera.CFrame = shaken(view(17.4 - progress * 6, 4.9 - progress * 2, 4 - progress * 1.6, -0.1 * (1 - progress)), time, 0.9 * (1 - progress) ^ 2)
	end
	local starts: { [string]: () -> () } = {
		Dissolve = function()
			odds.Visible = false
			Sfx.Play("Catch", 0.6)
		end,
		Erupt = function()
			blink(zoneColor:Lerp(Theme.White, 0.5), 0.35, 0.3)
			stage:Blast(1.3, zoneColor, 1.5, true)
			Sfx.Play("Splash", 0.6)
		end,
		Rise = function()
			stage:Blast(0.5, zoneColor, 1)
			Sfx.Play("Wobble", 0.5)
		end,
		Awaken = function()
			stage:Charge(70, omen)
			Sfx.Play("Reveal", 0.6)
		end,
		Crack = function()
			stage:Charge(120, color)
			for index = 0, 3 do
				task.delay(index * 0.325, function()
					if not skipped then
						stage:Blast(0.3 + index * 0.1, color, 5)
						Sfx.Play("Stop", 0.8 + index * 0.15)
					end
				end)
			end
		end,
		Shatter = function()
			stage:Charge(0, color)
			stage:Blast(1.6, color, 4, true)
			blink(color:Lerp(Theme.White, 0.6), 0.55, 0.45)
			Sfx.Play("Flash", 0.8)
		end,
	}
	local function show(scale: number)
		model:Destroy()
		model = PetBuilder.Smooth(result.Pet, 0.9 / rarity.Scale * scale, 1200)
		model:PivotTo(origin)
		model.Parent = stage.Folder
		-- leuchtende Kante in der Farbe der Seltenheit
		Theme.New("Highlight", { FillTransparency = 1, OutlineColor = rarity.Color:Lerp(Theme.White, 0.3), OutlineTransparency = 0.25, Parent = model })
	end
	local shown = false
	for _, act in settings.Acts do
		if tier >= act.From then
			starts[act.Id]()
			if act.Id == "Shatter" then
				show(1) -- das Pet steht schon da, wenn sich das Finale auflöst
				shown = true
			end
			run(act.Seconds, acts[act.Id])
		end
	end
	awaken.Visible = false
	for _, other in dark do
		other:Destroy()
	end
	if not shown then
		show(1)
		stage:Blast(0.6, rarity.Color, 2)
		blink(Theme.White, 1, 0.45)
		Sfx.Play("Flash", 0.9)
	end
	stage:Ring(3.3, 1, color)
	Reveal.Confetti(stage.Folder, origin, { zoneColor, pet.Primary, pet.Accent, Theme.White }, 14)

	-- 4. Pet ist zu sehen, darüber klettert die Zahl
	local oneIn = 1 / result.Chance
	local isCommon = oneIn < settings.OddsFrom
	local lucky = result.Lucky or 1
	local loud = math.min(1, math.log10(oneIn) / 8)
	local start = camera.CFrame
	odds.Visible = true
	rainbow.Enabled = false
	luckyLabel.Text = if isCommon then "GLÜCKSZAHL" else ""
	local lastStep = -1
	color = Theme.White
	run(climbSeconds, function(time, progress)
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
		local power = if isCommon then 0.2 else loud * eased
		stage:Paint(color, time + 2, power)
		stage:Weather(time)
		camera.FieldOfView = 60
		camera.CFrame = shaken(start:Lerp(near:Lerp(far, 0.3), math.min(1, time / 0.4)), time, power * eased * 0.12)
		local hop = math.abs(math.sin(time * 5)) * 0.4 * math.max(0, 1 - time / 1.4)
		model:PivotTo(origin * CFrame.new(0, hop, 0) * CFrame.Angles(0, math.sin(time * 2.2) * 0.5, 0))
	end)

	-- 5. Die Zahl steht: Knall in der Farbe der Seltenheit
	color = rarity.Color
	rainbow.Enabled = tier >= 5 -- ab legendär bleibt sie bunt
	oddsLabel.TextColor3 = if tier >= 5 then Theme.White else color
	luckyLabel.Text = if isCommon then "GLÜCKSZAHL" else `GLÜCKSZAHL {Format.Grouped(lucky)}`
	oddsScale.Scale = 1.7
	Theme.Tween(oddsScale, 0.4, { Scale = 1.12 }, Enum.EasingStyle.Back)
	blink(color:Lerp(Theme.White, 0.4), if isCommon then 0.3 else 0.75, 0.5)
	stage:Blast(0.5 + loud * 0.4, color, 7) -- über dem Pet, damit es sichtbar bleibt
	Sfx.Play("Reveal", 0.9 + rarity.Order * 0.05)
	Reveal.Confetti(stage.Folder, origin, { color, pet.Primary, pet.Accent, Theme.White }, 10 + rarity.Order * 12)

	clock = os.clock()
	local scale, step = 1, 1
	local ringStart, ringColor = clock, color
	local function frame(shake: number)
		local time = os.clock() - clock
		local spread = math.min(1, (os.clock() - ringStart) / 0.7)
		stage:Ring(2 + spread * 26, spread, ringColor)
		stage:Ripple(spread, 0.6 + loud * 1.6) -- flach, sonst verdeckt der Boden die Landschaft
		stage:Sky(color, loud * (0.25 + (1 - spread) * 0.4))
		stage:Weather(time)
		stage:Paint(color, time * 1.6, 0.35 + loud * 0.65)
		rainbow.Offset = Vector2.new(math.sin(time * 2) * 0.4, 0)
		-- je grösser das Pet, desto weiter weg steht die Kamera
		local pull = view(8.1 * (0.4 + 0.6 * scale), 2.6 * (0.4 + 0.6 * scale))
		camera.CFrame = shaken(camera.CFrame:Lerp(pull, 0.2), time, shake)
		model:PivotTo(origin * CFrame.new(0, math.abs(math.sin(time * 5)) * 0.4 * shake, 0) * CFrame.Angles(0, math.sin(time * 1.6) * 0.45, 0))
	end

	-- 6. Besondere Grösse: das Pet wächst Stufe für Stufe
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
		ringStart, ringColor = os.clock(), grown.Color
		stage:Blast(0.6, grown.Color, 7)
		Reveal.Confetti(stage.Folder, origin, { grown.Color, Theme.White }, 8)
		run(growSeconds / (size.Order - 1), function(time)
			frame(0.25 * math.max(0, 1 - time * 3))
		end)
	end

	-- 7. Name und Einkommen, auch nach dem Überspringen in Ruhe zu lesen
	skipped = false
	skipButton.Visible = false
	rarityLabel.Text = rarity.Name:upper()
	rarityLabel.TextColor3 = rarity.Color
	nameLabel.Text = Formulas.PetName(item)
	nameLabel.TextColor3 = size.Color
	incomeLabel.Text = `{Format.Money(Formulas.PetIncome(item))}/s` .. (if result.Placed then "  ·  im Gehege" else "  ·  im Rucksack")
	newLabel.Visible = result.New
	info.Visible = true
	infoScale.Scale = 0.2
	Theme.Tween(infoScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	local rockets = 0
	run(settings.Hold, function(time)
		-- ab legendär: Feuerwerk rund um das Pet
		if tier >= 5 and rockets < math.floor(time / 0.28) then
			rockets += 1
			ringStart = os.clock()
			ringColor = if rockets % 2 == 0 then color else zoneColor
			Reveal.Confetti(stage.Folder, origin * CFrame.Angles(0, rockets * 2.4, 0) * CFrame.new(0, 5, 9), { color, zoneColor, pet.Accent, Theme.White }, 22)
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
	odds.Visible = false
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

	local side = Theme.New("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 0.9, -12), Size = UDim2.fromOffset(210, 56), BackgroundTransparency = 1, ZIndex = 3, Parent = cinema })
	Theme.AutoScale(side)
	skipButton = Theme.Button({
		Name = "Skip", Text = "Überspringen", Color = Theme.Blue, Radius = 18, Size = UDim2.fromScale(1, 1), Parent = side,
		OnClick = function()
			skipped = true
		end,
	})
	awaken = Theme.Text({ Name = "Awaken", Text = "ETWAS ERWACHT ...", Size = UDim2.fromScale(0.7, 0.07), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.82), Outline = 5, Visible = false, ZIndex = 4, Parent = gui })

	-- oben die kletternde Zahl
	local top = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.115), Size = UDim2.fromOffset(860, 150), BackgroundTransparency = 1, ZIndex = 6, Parent = gui,
	})
	Theme.AutoScale(top)
	odds = Theme.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = top })
	oddsScale = Theme.New("UIScale", { Parent = odds })
	luckyLabel = Theme.Text({ Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 104), Outline = 4, Parent = odds })
	oddsLabel = Theme.Text({ Name = "Odds", Size = UDim2.new(1, 0, 0, 92), Position = UDim2.fromOffset(0, 8), Outline = 8, Parent = odds })
	rainbow = Theme.New("UIGradient", {
		Enabled = false, Parent = oddsLabel,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 110, 110)), ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 200, 60)), ColorSequenceKeypoint.new(0.4, Color3.fromRGB(130, 255, 110)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(90, 220, 255)), ColorSequenceKeypoint.new(0.8, Color3.fromRGB(180, 130, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 120, 210)),
		}),
	})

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
