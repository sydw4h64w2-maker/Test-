--!strict
-- Belebt den Fusions-Reaktor und spielt die Show: fünf Pets fliegen in den Kern, heraus kommt das neue.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local FusionBuilder = require(ReplicatedStorage.Shared.Builders.FusionBuilder)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local Freeze = require(script.Parent.Freeze)
local Hotbar = require(script.Parent.Hotbar)
local Sfx = require(script.Parent.Sfx)
local Hud = require(script.Parent.UI.Hud)
local Reveal = require(script.Parent.UI.Reveal)
local Theme = require(script.Parent.UI.Theme)

local FusionMachine = {}

local RANGE = 200
local ORIGIN = Config.Map.Stands.Fusion
local CORE = ORIGIN * CFrame.new(FusionBuilder.Core)

local joints: { { Weld: Weld, Base: CFrame, Name: string } } = {}
local power = 0 -- 0 = Leerlauf, 1 = volle Ladung
local angle = 0 -- läuft bei voller Ladung schneller
local coreScale = 1
local show = 0 -- Nummer der laufenden Show; eine neue bricht die alte ab
local ownShow = false
local gui: ScreenGui
local flash: Frame
local title: TextLabel
local subtitle: TextLabel
local titleScale: UIScale

local function attach(model: Instance)
	task.wait(0.1) -- Modelle kommen in Teilen an
	joints = {}
	for _, weld in model:GetDescendants() do
		if weld:IsA("Weld") and weld.Name == "Joint" and weld.Parent then
			table.insert(joints, { Weld = weld, Base = weld.C0, Name = weld.Parent.Name })
		end
	end
end

local function animate(delta: number)
	angle += delta * (0.7 + power * 9)
	local time = os.clock()
	for _, joint in joints do
		local offset = CFrame.identity
		if joint.Name == "Core" then
			-- während das Ergebnis schwebt, versinkt der Kern im Sockel
			offset = CFrame.new(0, math.sin(time * 1.6) * 0.25 - (1 - coreScale) * 40, 0) * CFrame.Angles(0, angle * 0.6, 0)
		elseif joint.Name == "Gyro1" then
			offset = CFrame.Angles(angle, angle * 0.4, 0)
		elseif joint.Name == "Gyro2" then
			offset = CFrame.Angles(0.6, 0, angle * 0.8)
		elseif joint.Name == "Gyro3" then
			offset = CFrame.Angles(-angle * 0.6, 0, angle * 0.3 + 0.8)
		elseif joint.Name == "GearL" or joint.Name == "GearR" then
			offset = CFrame.Angles(0, 0, angle * (if joint.Name == "GearL" then 1 else -1))
		end
		joint.Weld.C0 = joint.Base * offset
	end
end

local function block(parent: Instance, size: Vector3, at: CFrame, color: Color3, transparency: number?): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Transparency = transparency or 0
	part.Parent = parent
	return part
end

-- Blitz in fünf Zacken, verschwindet sofort wieder
local function lightning(parent: Instance, from: Vector3, to: Vector3, color: Color3)
	local random = Random.new()
	local last = from
	for index = 1, 5 do
		local spot = from:Lerp(to, index / 5)
		if index < 5 then
			spot += Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)) * 1.1
		end
		local part = block(parent, Vector3.new(0.22, 0.22, (spot - last).Magnitude), CFrame.lookAt((last + spot) / 2, spot), color:Lerp(Theme.White, 0.5))
		Theme.Tween(part, 0.22, { Transparency = 1 })
		task.delay(0.24, function()
			part:Destroy()
		end)
		last = spot
	end
end

local function shockwave(parent: Instance)
	for index = 0, 29 do
		local at = CORE * CFrame.new(0, -2, 0) * CFrame.Angles(0, index * math.pi / 15, 0)
		local piece = block(parent, Vector3.new(1.6, 0.5, 0.8), at * CFrame.new(0, 0, -2), FusionBuilder.Colors[index % 5 + 1])
		Theme.Tween(piece, 0.9, { CFrame = at * CFrame.new(0, 0, -26), Transparency = 1 })
	end
end

local function play(own: boolean, item: any, gradeId: string, count: number)
	show += 1
	local id = show
	ownShow = own
	local settings = Config.Fusion.Show
	local result = { Id = item.Id, Size = item.Size, Grade = gradeId }
	local grade = Formulas.Grade(result)
	local rarity = Config.Rarities[Config.Pets[item.Id].Rarity]
	local folder = Instance.new("Folder")
	folder.Name = "FusionShow"
	folder.Parent = Workspace

	local camera = Workspace.CurrentCamera :: Camera
	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	local target = (ORIGIN * CFrame.new(0, 9.4, 0)).Position
	local far = CFrame.lookAt((ORIGIN * CFrame.new(-7, 12, -33)).Position, target)
	local near = CFrame.lookAt((ORIGIN * CFrame.new(0, 9.6, -19)).Position, (ORIGIN * CFrame.new(0, 8.6, 0)).Position)
	if own then
		Freeze.Set("Fusion", true)
		Hud.SetVisible(false)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 60
		camera.CFrame = far
	end
	local function sound(name: string, speed: number)
		if own then
			Sfx.Play(name, speed)
		end
	end
	local started = os.clock()
	-- wiederholt `step` jedes Bild; false, wenn eine neuere Show übernommen hat
	local function run(seconds: number, step: (time: number, progress: number) -> ()): boolean
		started = os.clock()
		while show == id do
			local time = os.clock() - started
			step(time, math.min(time / seconds, 1))
			if own then
				Reveal.HideCharacters(true)
			end
			if time >= seconds then
				return true
			end
			RunService.RenderStepped:Wait()
		end
		return false
	end

	local pets: { Model } = {}
	local scale = 0.52 / rarity.Scale
	local lastBeat = 0
	local alive = run(settings.Load, function(time, progress)
		-- 1. ein Pet nach dem anderen erscheint in seiner Kapsel
		local due = math.min(Config.Fusion.Need, math.floor(progress * Config.Fusion.Need) + 1)
		while #pets < due do
			local index = #pets + 1
			local pod = ORIGIN * FusionBuilder.Pods[(index - 1) % #FusionBuilder.Pods + 1]
			local pet = PetBuilder.Build(Formulas.PetKey(item), scale, true)
			pet:PivotTo(pod * CFrame.new(0, 0.1, 0))
			pet.Parent = folder
			table.insert(pets, pet)
			local beam = block(folder, Vector3.new(2.6, 40, 2.6), pod * CFrame.new(0, 20, 0), FusionBuilder.Colors[(index - 1) % 5 + 1], 0.35)
			Theme.Tween(beam, 0.5, { Transparency = 1 })
			sound("Catch", 0.7 + index * 0.16)
		end
		for index, pet in pets do
			pet:PivotTo(ORIGIN * FusionBuilder.Pods[(index - 1) % 5 + 1] * CFrame.new(0, 0.1 + math.abs(math.sin(time * 6 + index)) * 0.35, 0))
		end
		power = progress * 0.25
		if own then
			camera.CFrame = far:Lerp(near, progress * 0.25)
		end
	end)

	-- 2. aufladen: Pets kreisen in den Kern, Blitze, der Strahler feuert
	local laser: BasePart?
	alive = alive and run(settings.Charge, function(time, progress)
		power = 0.25 + progress * 0.75
		laser = laser or block(folder, Vector3.one, CORE, Theme.White, 0.2)
		local width = 0.3 + progress * 1.5 + math.sin(time * 40) * 0.2;
		(laser :: BasePart).Size = Vector3.new(width, 5, width);
		(laser :: BasePart).CFrame = CORE * CFrame.new(0, 4.2, 0);
		(laser :: BasePart).Color = FusionBuilder.Colors[math.floor(time * 14) % 5 + 1]
		local pull = progress * progress
		for index, pet in pets do
			local pod = FusionBuilder.Pods[(index - 1) % 5 + 1].Position
			local flat = Vector3.new(pod.X, 0, pod.Z)
			local turned = CFrame.Angles(0, pull * 7, 0) * (flat * (1 - pull))
			local height = pod.Y + 0.1 + (FusionBuilder.Core.Y - 1 - pod.Y) * math.min(1, progress * 1.6)
			pet:PivotTo(ORIGIN * CFrame.new(turned.X, height, turned.Z) * CFrame.Angles(0, time * (3 + progress * 16), 0))
		end
		local beat = math.floor(progress * 16)
		if beat ~= lastBeat then
			lastBeat = beat
			local index = beat % 5 + 1
			lightning(folder, (ORIGIN * FusionBuilder.Pods[index] * CFrame.new(0, 6.4, 0)).Position, CORE.Position, FusionBuilder.Colors[index])
			sound("Wobble", 0.7 + progress * 1.6)
		end
		if own then
			local shake = pull * 0.35
			camera.CFrame = far:Lerp(near, 0.25 + progress * 0.75) * CFrame.new(math.sin(time * 47) * shake, math.cos(time * 53) * shake, 0)
		end
	end)

	-- 3. Lichtblitz, das neue Pet schwebt im Kern
	if alive then
		for _, pet in pets do
			pet:Destroy()
		end
		if laser then
			laser:Destroy()
		end
		coreScale = 0
		shockwave(folder)
		Reveal.Confetti(folder, CORE, FusionBuilder.Colors, 30)
		sound("Flash", 1)
		sound("Reveal", 1)
		local model = PetBuilder.Build(Formulas.PetKey(result), 0.95 / rarity.Scale)
		model:PivotTo(CORE * CFrame.new(0, -2.2, 0))
		model.Parent = folder
		if own then
			camera.CFrame = near
			flash.BackgroundTransparency = 0
			Theme.Tween(flash, 0.6, { BackgroundTransparency = 1 })
			title.Text = Formulas.PetName(result) .. (if count > 1 then ` x{count}` else "")
			title.TextColor3 = grade.Color
			subtitle.Text = `{Format.Money(Formulas.PetIncome(item))}/s  >  {Format.Money(Formulas.PetIncome(result))}/s`
			title.Visible, subtitle.Visible = true, true
			titleScale.Scale = 0.2
			Theme.Tween(titleScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		run(settings.Hold, function(time)
			power = math.max(0, 1 - time * 1.4)
			model:PivotTo(CORE * CFrame.new(0, -2.2 + math.sin(time * 2.4) * 0.25, 0) * CFrame.Angles(0, math.sin(time * 1.3) * 0.5, 0))
		end)
	end

	folder:Destroy()
	if own then
		title.Visible, subtitle.Visible = false, false
		flash.BackgroundTransparency = 1
		Reveal.HideCharacters(false)
		camera.CameraType = oldType
		camera.FieldOfView = oldFov
		Hud.SetVisible(true)
		Freeze.Set("Fusion", false)
		Hotbar.Select("Pet", result)
	end
	if show == id then
		power, coreScale, ownShow = 0, 1, false
	end
end

function FusionMachine.Start()
	gui = Theme.New("ScreenGui", { Name = "Fusion", DisplayOrder = 40, IgnoreGuiInset = true, ResetOnSpawn = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	flash = Theme.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.White, BackgroundTransparency = 1, Parent = gui })
	title = Theme.Text({ Text = "", Size = UDim2.fromScale(0.8, 0.12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.8), Visible = false, Outline = 6, ZIndex = 2, Parent = gui })
	subtitle = Theme.Text({ Text = "", Size = UDim2.fromScale(0.6, 0.055), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.9), TextColor3 = Theme.Money, Visible = false, Outline = 4, ZIndex = 2, Parent = gui })
	titleScale = Theme.New("UIScale", { Parent = title })

	CollectionService:GetInstanceAddedSignal("FusionMachine"):Connect(attach)
	for _, model in CollectionService:GetTagged("FusionMachine") do
		task.spawn(attach, model)
	end
	RunService.RenderStepped:Connect(function(delta: number?)
		if ((Workspace.CurrentCamera :: Camera).CFrame.Position - ORIGIN.Position).Magnitude < RANGE then
			animate(math.min(delta or 1 / 60, 0.1))
		end
	end)

	Net.Events.Fused.OnClientEvent:Connect(function(userId: number, item: any, gradeId: string, count: number)
		local own = userId == Players.LocalPlayer.UserId
		if not own then
			local other = Players:GetPlayerByUserId(userId)
			if gradeId == "Rainbow" and other then
				Hud.Toast(`{other.DisplayName} hat {Formulas.PetName({ Id = item.Id, Size = item.Size, Grade = gradeId })} erschaffen!`, "Info")
			end
			-- fremde Shows nur in der Nähe und nie über die eigene hinweg
			if ownShow or ((Workspace.CurrentCamera :: Camera).CFrame.Position - ORIGIN.Position).Magnitude > RANGE then
				return
			end
		end
		play(own, item, gradeId, count)
	end)
end

return FusionMachine
