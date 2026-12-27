--!strict
-- Zeigt den Boss im See: Auftauchen, Bewegung, Lebensbalken, Schnüre aller Mitspieler und die eigenen Züge.
-- Der Stand kommt aus den Attributen von server/BossService.luau; auch wer später dazukommt, sieht alles richtig.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local BossBuilder = require(ReplicatedStorage.Shared.Builders.BossBuilder)
local CastVisuals = require(script.Parent.CastVisuals)
local Sfx = require(script.Parent.Sfx)
local Hud = require(script.Parent.UI.Hud)
local Panels = require(script.Parent.UI.Panels)
local State = require(script.Parent.State)
local Theme = require(script.Parent.UI.Theme)
local Thumb = require(script.Parent.UI.Thumb)

local Boss = {}

local info = Config.Boss
local HOME = CFrame.new(info.Position)
local DEEP = -40 -- so tief wartet er unter Wasser
local WATER = Color3.fromRGB(150, 220, 255)

local folder: Folder? = nil
local model: Model? = nil
local hook: Attachment? = nil
local joints: { { Weld: Weld, Base: CFrame, Name: string } } = {}
local foam: { BasePart } = {}
local tint: ColorCorrectionEffect? = nil
local lines: { [Player]: Beam } = {}
local shownPhase: string? = nil
local lastHealth = 1
local hitAt, splashAt = 0, 0

local gui: ScreenGui
local bar: Frame
local prize: Frame -- das Pet, das es nur hier gibt
local fill: Frame
local nameLabel: TextLabel
local percentLabel: TextLabel
local timeLabel: TextLabel
local meter: Frame
local meterText: TextLabel
local steps: { Frame } = {}

local pending, count, sending = 0, 0, false

local function since(): number
	return Workspace:GetServerTimeNow() - (Workspace:GetAttribute("BossSince") :: number? or 0)
end

function Boss.InFight(): boolean
	return Workspace:GetAttribute("BossPhase") == "Fight"
end

local function clear()
	if folder then
		folder:Destroy()
	end
	if tint then
		tint:Destroy()
	end
	folder, model, hook, tint = nil, nil, nil, nil
	joints, foam, lines = {}, {}, {}
end

local function build(boss: any)
	clear()
	local parent = Instance.new("Folder")
	parent.Name = "Boss"
	local built = BossBuilder.Build(boss.Id)
	for _, weld in built:GetDescendants() do
		if weld:IsA("Weld") and weld.Name == "Joint" and weld.Parent then
			table.insert(joints, { Weld = weld, Base = weld.C0, Name = weld.Parent.Name })
		end
	end
	built:PivotTo(HOME * CFrame.new(0, DEEP, 0))
	built.Parent = parent
	hook = Theme.New("Attachment", { Position = Vector3.new(0, boss.Mouth, -13), Parent = built.PrimaryPart })
	for index = 1, 22 do -- brodelnder Schaum rund um den Boss
		foam[index] = Theme.New("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic,
			Color = if index % 3 == 0 then WATER else Theme.White, Size = Vector3.one * (1.6 + index % 4 * 0.6), Parent = parent,
		})
	end
	parent.Parent = Workspace
	folder, model = parent, built
	tint = Theme.New("ColorCorrectionEffect", { Name = "BossTint", TintColor = Color3.new(1, 1, 1):Lerp(boss.Color, 0.22), Contrast = 0.08, Parent = Lighting })
end

local function splash(power: number)
	if folder then
		CastVisuals.Splash(folder, info.Position, WATER, power)
		Sfx.Play("Splash", 0.45)
	end
end

local function pose(phase: string, time: number): CFrame
	if phase == "Warn" then
		-- nur der Schatten kreist und kommt langsam näher
		local rise = math.min(1, time / info.WarnSeconds)
		return HOME * CFrame.new(math.sin(time * 1.3) * 6 * (1 - rise), -30 + rise * 7, 0) * CFrame.Angles(0, math.sin(time * 1.3) * 0.5, 0)
	elseif phase == "Fight" then
		local up = math.min(1, time / 1.1)
		local jump = -23 * (1 - up) ^ 2 + math.sin(up * math.pi) * 9
		-- je weniger Kraft er hat, desto wilder wehrt er sich
		local rage = 1 + (1 - lastHealth) * 1.6
		local hit = math.max(0, 1 - (os.clock() - hitAt) / 0.22)
		return HOME
			* CFrame.new(math.sin(time * 0.9 * rage) * 2.2, jump + math.sin(time * 1.7) * 0.9 - hit * 0.6, -hit * 1.8)
			* CFrame.Angles(math.sin(time * 1.4 * rage) * 0.05 + hit * 0.09, math.sin(time * 0.8 * rage) * 0.2, math.sin(time * 1.1 * rage) * 0.06 * rage)
	elseif phase == "Won" then
		local t = time / 2.2 -- letzter hoher Sprung mit Salto, danach ist er weg
		if t < 1 then
			return HOME * CFrame.new(0, math.sin(t * math.pi) * 34 - t * t * 30, 0) * CFrame.Angles(t * math.pi * 2, 0, 0)
		end
		return HOME * CFrame.new(0, DEEP, 0)
	end
	local t = math.min(1, time / 1.6)
	return HOME * CFrame.new(0, t * t * DEEP, t * 10) * CFrame.Angles(-t * 0.7, 0, 0)
end

local function animate(phase: string, time: number)
	local rage = if phase == "Fight" then 1 + (1 - lastHealth) * 1.6 else 1
	for _, joint in joints do
		local offset = CFrame.identity
		local name = joint.Name
		if name == "Jaw" then
			offset = CFrame.Angles(-math.abs(math.sin(time * 1.5 * rage)) * 0.16, 0, 0)
		elseif name == "Lure" then
			offset = CFrame.Angles(math.sin(time * 1.9) * 0.07, 0, math.sin(time * 1.3) * 0.08)
		elseif name == "FinR" or name == "FinL" then
			local side = if name == "FinR" then 1 else -1
			offset = CFrame.Angles(0, side * math.sin(time * 4 * rage) * 0.35, side * math.sin(time * 4 * rage) * 0.14)
		elseif name == "Tail" then
			offset = CFrame.Angles(0, math.sin(time * 3 * rage) * 0.4, 0)
		end
		joint.Weld.C0 = joint.Base * offset
	end
	local wide = if phase == "Warn" then 6 + 8 * math.min(1, time / info.WarnSeconds) else 15
	for index, part in foam do
		local angle = index / #foam * math.pi * 2 + time * 0.5
		local reach = wide + math.sin(time * 3 + index * 2) * 1.2
		local show = phase == "Warn" or phase == "Fight" or time < 2
		part.CFrame = CFrame.new(info.Position + Vector3.new(math.cos(angle) * reach, (if show then math.sin(time * 5 + index * 1.7) * 0.7 else -20), math.sin(angle) * reach)) * CFrame.Angles(time + index, index, 0)
	end
end

-- Leine von der Angelspitze zum Maul, bei jedem, der gerade zieht
local function updateLines(fight: boolean)
	for _, player in Players:GetPlayers() do
		local pulled = player:GetAttribute("BossPull") :: number? or 0
		local recent = fight and Workspace:GetServerTimeNow() - pulled < 1.5
		local tip = if recent and player.Character then player.Character:FindFirstChild("Tip", true) else nil
		local on = tip ~= nil and tip:IsA("Attachment")
		local line = lines[player]
		if on and not line then
			lines[player] = Theme.New("Beam", {
				Attachment0 = tip, Attachment1 = hook, Width0 = 0.12, Width1 = 0.25, FaceCamera = true, LightEmission = 0.8,
				Color = ColorSequence.new(if player == Players.LocalPlayer then Theme.Yellow else Theme.White), Parent = folder,
			})
		elseif line and not on then
			line:Destroy()
			lines[player] = nil
		end
	end
	for player, line in lines do
		if not player.Parent then
			line:Destroy()
			lines[player] = nil
		end
	end
end

local function showMeter()
	local filled = count % info.MegaEvery
	for index, step in steps do
		step.BackgroundColor3 = if index <= filled then Theme.Yellow else Theme.Navy
	end
	meterText.Text = if count > 0 and filled == 0 then "MEGA-ZUG!" else `Züge: {count}`
end

-- Ein Klick: sofort zeigen, gesammelt melden
function Boss.Pull()
	if not Boss.InFight() then
		return
	end
	pending += 1
	count += 1
	hitAt = os.clock()
	local mega = count % info.MegaEvery == 0
	Sfx.Play(if mega then "Perfect" else "Click", if mega then 0.8 else 0.8 + count % info.MegaEvery * 0.06)
	if mega then
		splash(2)
	end
	showMeter()
	local scale = meter:FindFirstChild("Pop", true) :: UIScale
	scale.Scale = if mega then 1.3 else 1.1
	Theme.Tween(scale, 0.2, { Scale = 1 })
	if sending then
		return
	end
	sending = true
	task.spawn(function()
		while pending > 0 do
			task.wait(0.25)
			local clicks = pending
			pending = 0
			local ok, total = Net.Functions.BossPull:InvokeServer(clicks)
			if ok then
				count = total :: number + pending -- massgeblich ist der Server
			end
		end
		sending = false
	end)
end

local function enter(phase: string?, boss: any)
	shownPhase = phase
	if not phase then
		clear()
		return
	end
	if not model then
		build(boss)
	end
	if phase == "Warn" then
		Sfx.Play("Error", 0.5)
	elseif phase == "Fight" then
		pending, count = 0, 0
		showMeter()
		splash(4)
		Sfx.Play("Error", 0.35)
	elseif phase == "Won" then
		splash(4)
		task.delay(2.1, splash, 4)
	else
		splash(3)
	end
	nameLabel.Text = boss.Name
	local old = prize:FindFirstChild("Pet")
	if old then
		old:Destroy()
	end
	Thumb.New("Pet", boss.Pet, { Name = "Pet", Size = UDim2.fromOffset(66, 66), Position = UDim2.fromOffset(9, -4), ZIndex = 4, Parent = prize }, State.Data.Index[boss.Pet] == nil)
end

function Boss.Start()
	gui = Theme.New("ScreenGui", {
		Name = "Boss", ResetOnSpawn = false, DisplayOrder = 2, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	bar = Theme.Box(Theme.Deep, { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(560, 84), Visible = false, Parent = gui }, 24, 4)
	Theme.AutoScale(bar)
	prize = Theme.Box(Theme.Purple, { Name = "Prize", Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(568, 0), Parent = bar }, 20, 4)
	Theme.Text({ Text = `1 zu {info.PetOneIn}`, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.new(0, 4, 1, -23), Outline = 3, ZIndex = 6, Parent = prize })
	nameLabel = Theme.Text({ Text = "", Size = UDim2.fromOffset(360, 34), Position = UDim2.fromOffset(18, 5), TextXAlignment = Enum.TextXAlignment.Left, Outline = 4, ZIndex = 4, Parent = bar })
	timeLabel = Theme.Text({ Text = "", Size = UDim2.fromOffset(160, 26), Position = UDim2.fromOffset(382, 10), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.Yellow, Outline = 3, ZIndex = 4, Parent = bar })
	local track = Theme.New("Frame", { Size = UDim2.fromOffset(528, 32), Position = UDim2.fromOffset(16, 42), BackgroundColor3 = Color3.fromRGB(60, 14, 32), BorderSizePixel = 0, ZIndex = 3, Parent = bar }, { Theme.Corner(16), Theme.Stroke(3) })
	fill = Theme.Box(Theme.Red, { Name = "Fill", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = track }, 16, 0)
	percentLabel = Theme.Text({ Text = "", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 4), Outline = 3, ZIndex = 6, Parent = track })

	local holder = Theme.New("Frame", { Name = "Meter", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -248), Size = UDim2.fromOffset(340, 70), BackgroundTransparency = 1, Visible = false, Parent = gui })
	Theme.AutoScale(holder)
	meter = holder
	local inner = Theme.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = holder })
	Theme.New("UIScale", { Name = "Pop", Parent = inner })
	meterText = Theme.Text({ Text = "", Size = UDim2.new(1, 0, 0, 36), Outline = 4, ZIndex = 3, Parent = inner })
	local width = 340 / info.MegaEvery
	for index = 1, info.MegaEvery do
		steps[index] = Theme.New("Frame", {
			Size = UDim2.fromOffset(width - 6, 20), Position = UDim2.fromOffset((index - 1) * width + 3, 44), BackgroundColor3 = Theme.Navy, BorderSizePixel = 0, ZIndex = 3, Parent = inner,
		}, { Theme.Corner(8), Theme.Stroke(3) })
	end

	RunService.RenderStepped:Connect(function()
		local phase = Workspace:GetAttribute("BossPhase") :: string?
		local id = Workspace:GetAttribute("BossId")
		local boss: any = nil
		for _, entry in info.List do
			boss = if entry.Id == id then entry else boss
		end
		if not boss then
			phase = nil
		end
		if phase ~= shownPhase then
			enter(phase, boss)
		end
		local fight = phase == "Fight"
		bar.Visible = fight and not Panels.IsOpen()
		meter.Visible = bar.Visible and count > 0
		Hud.Lower(bar.Visible)
		if not phase or not model then
			return
		end
		local health = Workspace:GetAttribute("BossHealth") :: number? or 1
		if health < lastHealth then
			hitAt = os.clock()
		end
		lastHealth = health
		local time = since();
		((model :: Model).PrimaryPart :: BasePart).CFrame = pose(phase, time)
		animate(phase, time)
		updateLines(fight)
		if fight then
			fill.Size = UDim2.fromScale(math.max(health, 0.06), 1)
			percentLabel.Text = `{math.ceil(health * 100)} %`
			local left = math.max(0, (Workspace:GetAttribute("BossEnds") :: number? or 0) - Workspace:GetServerTimeNow())
			timeLabel.Text = `{Workspace:GetAttribute("BossPullers") or 0} Angler · {Format.Time(math.ceil(left))}`
			-- ab und zu schlägt er aufs Wasser
			if os.clock() - splashAt > 3.5 then
				splashAt = os.clock()
				splash(2.5)
			end
		end
	end)
end

return Boss
