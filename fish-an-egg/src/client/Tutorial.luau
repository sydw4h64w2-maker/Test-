--!strict
-- Zeigt die Einführung: Karte unten rechts, Pfeile auf dem Boden, ein grosser Pfeil über dem Ziel und einer über der Hotbar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Hotbar = require(script.Parent.Hotbar)
local Sfx = require(script.Parent.Sfx)
local State = require(script.Parent.State)
local UpgradeSigns = require(script.Parent.UpgradeSigns)
local Hud = require(script.Parent.UI.Hud)
local Theme = require(script.Parent.UI.Theme)

local Tutorial = {}

local Steps = Config.Tutorial.Steps
local CHEVRONS = 9 -- Pfeile auf dem Boden
local GAP = 4.5 -- Abstand der Pfeile
local HIDE = 9 -- so nah am Ziel braucht es keine Bodenpfeile mehr
local HEIGHT = 9 -- Spitze des grossen Pfeils über dem Boden

type Mark = { Part: BasePart, At: CFrame }

local step = 0 -- 0 = keine Einführung
local card: Frame
local cardScale: UIScale
local count: TextLabel
local title: TextLabel
local text: TextLabel
local dots: { Frame } = {}
local folder: Folder?
local arrow: { Mark } = {}
local floor: { { Mark } } = {}

-- Angezeigter Schritt: ohne Ei geht es zum Beispiel wieder ans Ufer
local function visibleStep(): string
	local id = Steps[step].Id
	if id == "Place" or id == "Hatch" then
		local loose, nest = false, false
		for _, egg in State.Data.Eggs do
			loose, nest = loose or not egg.Nest, nest or egg.Nest ~= nil
		end
		if id == "Hatch" and nest then
			return "Hatch"
		end
		return if loose or nest then "Place" else "Cast"
	end
	return id
end

-- Ei, das als Erstes fertig wird
local function nextEgg(): any
	local best = nil
	for _, egg in State.Data.Eggs do
		if egg.Nest and (not best or egg.ReadyAt < best.ReadyAt) then
			best = egg
		end
	end
	return best
end

local function targetOf(id: string): Vector3?
	local map = Config.Map
	if id == "Cast" then
		return Vector3.new(0, 0, -7)
	elseif id == "Rods" then
		return (map.Stands.Rods * CFrame.new(0, 0, 10)).Position
	elseif id == "Fusion" then
		return (map.Stands.Fusion * CFrame.new(0, 0, -13)).Position
	end
	local plot = UpgradeSigns.OwnPlot()
	if not plot then
		return nil
	elseif id == "Place" then
		return (map.HatcheryCFrame(plot) * CFrame.new(0, 0, 9)).Position
	elseif id == "Hatch" then
		local egg = nextEgg()
		return (map.HatcheryCFrame(plot) * (if egg then map.NestOffset(egg.Nest) else CFrame.new(0, 0, 9))).Position
	elseif id == "Pen" then
		return (map.PlotCFrame(plot) * CFrame.new(0, 0, 9)).Position
	end
	return (map.PondCFrame(plot) * CFrame.new(0, 0, -14)).Position
end

local function block(size: Vector3, at: CFrame, color: Color3): Mark
	local part = Instance.new("Part")
	part.Name = "TutorialArrow"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.Parent = folder
	return { Part = part, At = at }
end

local function buildArrows()
	folder = Theme.New("Folder", { Name = "Tutorial", Parent = Workspace })
	arrow, floor = {}, {}
	-- grosser Pfeil nach unten: Schaft und eine Spitze aus Stufen
	table.insert(arrow, block(Vector3.new(1.5, 3, 1.5), CFrame.new(0, 4.6, 0), Theme.Yellow))
	for index, width in { 4.2, 3, 1.8, 0.8 } do
		table.insert(arrow, block(Vector3.new(width, 0.8, width), CFrame.new(0, 3.5 - index * 0.8, 0), if index % 2 == 0 then Theme.Orange else Theme.Yellow))
	end
	for _ = 1, CHEVRONS do
		local chevron = {}
		for side = -1, 1, 2 do
			table.insert(chevron, block(Vector3.new(0.6, 0.16, 2.1), CFrame.new(side * 0.68, 0, 0) * CFrame.Angles(0, side * math.rad(45), 0), Theme.Yellow))
		end
		table.insert(floor, chevron)
	end
end

local function clear()
	if folder then
		folder:Destroy()
		folder = nil
	end
	card.Visible = false
end

local function place(marks: { Mark }, at: CFrame, transparency: number)
	for _, mark in marks do
		mark.Part.CFrame = at * mark.At
		mark.Part.Transparency = transparency
	end
end

local function animate()
	if step == 0 or not folder then
		return
	end
	local id = visibleStep()
	local target = targetOf(id)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local time = os.clock()
	if not target or not root then
		place(arrow, CFrame.new(), 1)
		for _, chevron in floor do
			place(chevron, CFrame.new(), 1)
		end
		return
	end
	place(arrow, CFrame.new(target.X, HEIGHT + math.sin(time * 4) * 0.9, target.Z) * CFrame.Angles(0, time * 1.8, 0), 0)

	-- Pfeile laufen von der Figur zum Ziel
	local from = Vector3.new(root.CFrame.X, 0, root.CFrame.Z)
	local way = Vector3.new(target.X, 0, target.Z) - from
	local length = way.Magnitude
	for index, chevron in floor do
		local along = 3 + (index - 1 + time * 1.6 % 1) * GAP
		if length > HIDE and along < length - 1.5 then
			local spot = from + way.Unit * along
			-- vorn und hinten sanft ausblenden
			local fade = math.clamp(math.min(along - 3, CHEVRONS * GAP + 3 - along) / 5, 0, 1)
			place(chevron, CFrame.lookAt(spot, spot + way) + Vector3.new(0, 0.95, 0), 1 - fade * 0.9)
		else
			place(chevron, CFrame.new(), 1)
		end
	end

	-- in der Hotbar auf das passende Ei oder Pet zeigen
	local slot = if id == "Place" then Hotbar.SlotOf("Egg") elseif id == "Pen" then Hotbar.SlotOf("Pet") else nil
	if slot then
		local pointer = slot:FindFirstChild("Pointer") :: TextLabel?
		if not pointer then
			pointer = Theme.Text({ Name = "Pointer", Text = "▼", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(60, 54), TextColor3 = Theme.Yellow, Outline = 5, ZIndex = 9, Parent = slot })
		end
		(pointer :: TextLabel).Position = UDim2.new(0.5, 0, 0, -6 - math.abs(math.sin(time * 5)) * 16)
	end
end

local function showText()
	if step == 0 then
		return
	end
	local id = visibleStep()
	for _, info in Steps do
		if info.Id == id then
			title.Text, text.Text = info.Title, info.Text
		end
	end
	local egg = if id == "Hatch" then nextEgg() else nil
	if egg then
		local left = egg.ReadyAt - os.time()
		text.Text = if left > 0 then `Noch {Format.Time(left)}, dann schlüpft dein Pet!` else "Dein Ei ist bereit! Geh hin und öffne es."
	end
end

local function setStep(value: number)
	local wasOn = step > 0
	local before = step
	step = if value > 0 and Steps[value] then value else 0
	if step == 0 then
		clear()
		return
	end
	if not folder then
		buildArrows()
	end
	count.Text = `{step}/{#Steps}`
	for index, dot in dots do
		dot.BackgroundColor3 = if index < step then Theme.Green elseif index == step then Theme.Yellow else Theme.Navy
	end
	showText()
	card.Visible = true
	if wasOn and step ~= before then
		Sfx.Play("Perfect")
	end
	local goal = cardScale.Scale
	cardScale.Scale = goal * 0.7
	Theme.Tween(cardScale, 0.4, { Scale = goal }, Enum.EasingStyle.Back)
end

function Tutorial.Start()
	local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Hud")
	-- auf dem Handy liegt unten rechts der Sprung-Knopf, dort sitzt die Karte höher
	local bottom = if UserInputService.TouchEnabled then -200 else -18
	local holder = Theme.New("Frame", {
		Name = "Tutorial", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, bottom), Size = UDim2.fromOffset(330, 136), BackgroundTransparency = 1, Parent = hud,
	})
	Theme.AutoScale(holder)
	card = Theme.Box(Theme.Purple, { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Visible = false, Parent = holder }, 22, 4)
	cardScale = Theme.New("UIScale", { Parent = card })
	Theme.Dots(card, 14, Theme.White, 0.75)
	local left = Enum.TextXAlignment.Left
	title = Theme.Text({ Text = "", Size = UDim2.new(1, -78, 0, 32), Position = UDim2.fromOffset(16, 10), TextColor3 = Theme.Yellow, TextXAlignment = left, Outline = 4, ZIndex = 3, Parent = card })
	count = Theme.Text({ Text = "", Size = UDim2.fromOffset(44, 24), Position = UDim2.new(1, -58, 0, 14), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Parent = card })
	text = Theme.Text({ Text = "", TextWrapped = true, Size = UDim2.new(1, -32, 0, 42), Position = UDim2.fromOffset(16, 46), TextXAlignment = left, Outline = 2.5, ZIndex = 3, Parent = card })
	for index in Steps do
		local dot = Theme.New("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(16 + (index - 1) * 25, 101), ZIndex = 3, Parent = card }, { Theme.Corner(9), Theme.Stroke(2.5) })
		table.insert(dots, dot)
	end
	Theme.Button({ Text = "Überspringen", Color = Theme.Red, Radius = 12, Size = UDim2.fromOffset(116, 32), Position = UDim2.new(1, -130, 1, -42), ZIndex = 3, Parent = card, OnClick = function()
		Hud.Call("Tutorial", "Skip")
	end })

	State.Observe(function(changes)
		if changes.Tutorial then
			setStep(changes.Tutorial)
		end
	end)
	RunService.RenderStepped:Connect(animate)
	task.spawn(function()
		while true do
			task.wait(0.5)
			showText()
		end
	end)
end

return Tutorial
