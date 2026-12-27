--!strict
-- Leiste unten: Pet oder Ei auswählen, dann ins eigene Gehege oder auf den Brutplatz klicken oder tippen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local PetPath = require(ReplicatedStorage.Shared.PetPath)
local Creature = require(ReplicatedStorage.Shared.Builders.Creature)
local EggBuilder = require(ReplicatedStorage.Shared.Builders.EggBuilder)
local PetBuilder = require(ReplicatedStorage.Shared.Builders.PetBuilder)
local Sfx = require(script.Parent.Sfx)
local State = require(script.Parent.State)
local UpgradeSigns = require(script.Parent.UpgradeSigns)
local Hud = require(script.Parent.UI.Hud)
local Theme = require(script.Parent.UI.Theme)
local Thumb = require(script.Parent.UI.Thumb)

local Hotbar = {}

local SLOTS = 7
local EGG_SLOTS = 3 -- so viele Plätze bleiben für Eier, wenn es auch viele Pets gibt
local SIZE = 66
local KEYS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven" }

-- Gleiche Pets (gleiche Grösse und Stufe) oder Eier teilen sich einen Platz
type Stack = { Kind: string, Id: string, Size: string?, Grade: string?, Uids: { string } }

local bar: Frame
local hint: TextLabel
local stacks: { Stack } = {}
local selected: Stack?
local pinned = "" -- aus dem Rucksack gewählt: steht ganz vorn
local signature = ""
local ghost: Model?
local pointer: Vector3? -- letzte Mausposition
local busy = false

local function keyOf(stack: Stack): string
	return stack.Kind .. (if stack.Kind == "Pet" then Formulas.PetStack(stack) else stack.Id)
end

local ownPlot = UpgradeSigns.OwnPlot

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
end

local function collect(kind: string): { Stack }
	local found: { [string]: Stack } = {}
	local result = {}
	for uid, item in if kind == "Pet" then State.Data.Pets else State.Data.Eggs do
		if not item.Slot and not item.Nest then
			local key = if kind == "Pet" then Formulas.PetStack(item) else item.Id
			if not found[key] then
				found[key] = { Kind = kind, Id = item.Id, Size = item.Size, Grade = item.Grade, Uids = {} }
				table.insert(result, found[key])
			end
			table.insert(found[key].Uids, uid)
		end
	end
	table.sort(result, function(a, b)
		if (keyOf(a) == pinned) ~= (keyOf(b) == pinned) then
			return keyOf(a) == pinned
		end
		if kind == "Pet" and Formulas.PetIncome(a) ~= Formulas.PetIncome(b) then
			return Formulas.PetIncome(a) > Formulas.PetIncome(b)
		end
		local x, y = (Config :: any)[kind .. "s"][a.Id].Order, (Config :: any)[kind .. "s"][b.Id].Order
		return if x ~= y then x > y else keyOf(a) < keyOf(b)
	end)
	return result
end

local render: () -> ()

local function choose(stack: Stack?)
	selected = stack
	clearGhost()
	render()
end

-- Baut die Leiste neu, wenn sich etwas Sichtbares geändert hat
render = function()
	local parts = {}
	for _, stack in stacks do
		table.insert(parts, `{keyOf(stack)}x{#stack.Uids}{Creature.IsFine(stack.Id)}`)
	end
	local now = table.concat(parts, ",") .. "|" .. (if selected then keyOf(selected) else "")
	if now == signature then
		return
	end
	signature = now
	for _, child in bar:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index = #stacks + 1, SLOTS do -- leere Fächer
		Theme.Box(Theme.Navy, { Name = "Empty", Size = UDim2.fromOffset(SIZE, SIZE), LayoutOrder = index, Parent = bar })
	end
	for index, stack in stacks do
		local info = (Config :: any)[stack.Kind .. "s"][stack.Id]
		local active = selected ~= nil and keyOf(selected) == keyOf(stack)
		local slot = Theme.Button({
			Color = if active then Theme.Yellow else Config.Rarities[info.Rarity].Color, Size = UDim2.fromOffset(SIZE, SIZE), LayoutOrder = index, Parent = bar,
			OnClick = function()
				choose(if active then nil else stack)
			end,
		})
		slot.Name = "Slot" .. index
		;(slot:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = if active then Theme.White else Theme.Ink
		Thumb.New(stack.Kind, Formulas.PetKey(stack), { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 1), ZIndex = 2, Parent = slot })
		Theme.Text({ Text = tostring(index), Size = UDim2.fromOffset(16, 18), Position = UDim2.fromOffset(4, 2), Outline = 2, ZIndex = 5, Parent = slot })
		if stack.Size then
			local size = Formulas.Size(stack)
			Theme.Text({ Text = size.Name, Size = UDim2.fromOffset(46, 17), Position = UDim2.fromOffset(18, 2), TextColor3 = size.Color, TextXAlignment = Enum.TextXAlignment.Right, Outline = 2, ZIndex = 5, Parent = slot })
		end
		if #stack.Uids > 1 then
			Theme.Text({ Text = "x" .. #stack.Uids, Size = UDim2.fromOffset(34, 20), Position = UDim2.new(1, -36, 1, -22), Outline = 2, ZIndex = 5, Parent = slot })
		end
	end
end

local function refresh()
	local pets, eggs = collect("Pet"), collect("Egg")
	stacks = {}
	local eggRoom = math.min(#eggs, math.max(EGG_SLOTS, SLOTS - #pets))
	for index = 1, math.min(#pets, SLOTS - eggRoom) do
		table.insert(stacks, pets[index])
	end
	for index = 1, eggRoom do
		table.insert(stacks, eggs[index])
	end
	if selected then
		-- weiter dasselbe in der Hand, solange noch eins davon da ist
		local key = keyOf(selected)
		selected = nil
		for _, stack in stacks do
			if keyOf(stack) == key then
				selected = stack
			end
		end
		if not selected then
			clearGhost()
		end
	end
	render()
end

-- Stelle im eigenen Gehege (Pet) oder auf dem Brutplatz (Ei), vom Eingang aus gemessen; nil, wenn der Klick daneben ging
local function hitArea(ray: Ray, kind: string): Vector3?
	local plot = ownPlot()
	if not plot or ray.Direction.Y > -0.01 or UpgradeSigns.Hits(ray) then -- der Klick aufs Schild baut aus
		return nil
	end
	local hit = ray.Origin + ray.Direction * ((PetPath.Floor - ray.Origin.Y) / ray.Direction.Y)
	local origin, width, depth = Config.Map.PlotCFrame(plot), Config.Pen[State.Data.PenLevel].Size, Config.Pen[State.Data.PenLevel].Size
	if kind == "Egg" then
		origin, width, depth = Config.Map.HatcheryCFrame(plot), Config.Map.Hatchery.Width, Config.Map.Hatchery.Depth
	end
	local at = origin:PointToObjectSpace(hit)
	return if math.abs(at.X) <= width / 2 and at.Z >= 0 and at.Z <= depth then Vector3.new(at.X, 0, at.Z) else nil
end

local function nearestNest(at: Vector3): number?
	local used = {}
	for _, egg in State.Data.Eggs do
		if egg.Nest then
			used[egg.Nest] = true
		end
	end
	local best, distance = nil, math.huge
	for nest = 1, Config.Hatchery[State.Data.HatchLevel].Nests do
		local away = (Config.Map.NestOffset(nest).Position * Vector3.new(1, 0, 1) - at).Magnitude
		if not used[nest] and away < distance then
			best, distance = nest, away
		end
	end
	return best
end

local function click(ray: Ray)
	local stack = selected
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not stack or busy or (root and Config.Map.InShore(root.Position)) then
		return
	end
	local at = hitArea(ray, stack.Kind)
	if not at then
		return
	end
	busy = true
	local ok
	if stack.Kind == "Pet" then
		ok = Hud.Call("PlacePet", stack.Uids[1], at.X, at.Z)
	else
		ok = Hud.Call("PlaceEgg", stack.Uids[1], nearestNest(at))
	end
	busy = false
	if ok then
		Sfx.Play("Click")
	end
end

-- Mit der Maus steht das ausgewählte Pet oder Ei schon als Vorschau an der Stelle
local function preview()
	local stack = selected
	local at = nil
	if stack and pointer then
		at = hitArea((Workspace.CurrentCamera :: Camera):ScreenPointToRay(pointer.X, pointer.Y), stack.Kind)
	end
	local nest = if stack and at and stack.Kind == "Egg" then nearestNest(at) else nil
	if not stack or not at or (stack.Kind == "Egg" and not nest) then
		clearGhost()
		return
	end
	local plot = Config.Map.PlotCFrame(ownPlot() :: number)
	if not ghost then
		local model = if stack.Kind == "Pet" then PetBuilder.Build(Formulas.PetKey(stack), Formulas.Size(stack).Scale, true) else EggBuilder.Build(stack.Id, 1.05)
		model.Name = "HotbarGhost"
		if stack.Kind == "Pet" then
			-- runde Pets haben innen viele Teile, durchsichtig sähe das unordentlich aus: heller Schimmer statt dessen
			local glow = Instance.new("Highlight")
			glow.FillColor, glow.FillTransparency = Color3.new(1, 1, 1), 0.55
			glow.Parent = model
		else
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 1 then
					part.Transparency = 0.45
				end
			end
		end
		model.Parent = Workspace
		ghost = model
	end
	if nest then
		(ghost :: Model):PivotTo(Config.Map.HatcheryCFrame(ownPlot() :: number) * Config.Map.NestOffset(nest) * CFrame.new(0, 0.5, 0))
	else
		local spot = PetPath.Nearest(State.Data.PenLevel, at.X, at.Z, PetPath.Radius(stack));
		(ghost :: Model):PivotTo(plot * CFrame.new(spot.X, PetPath.Floor, spot.Z))
	end
end

-- Aus dem Rucksack, dem Eier-Fenster oder nach dem Schlüpfen in die Hand nehmen
function Hotbar.Select(kind: string, item: any)
	pinned = keyOf({ Kind = kind, Id = item.Id, Size = item.Size, Grade = item.Grade, Uids = {} })
	refresh()
	for _, stack in stacks do
		if keyOf(stack) == pinned then
			choose(stack)
		end
	end
end

-- Steht der Spieler dort, wo das Ausgewählte hingehört?
local function isNear(): boolean
	local plot = ownPlot()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not selected or not plot or not root then
		return false
	end
	local origin, size = Config.Map.PlotCFrame(plot), Config.Pen[State.Data.PenLevel].Size
	if selected.Kind == "Egg" then
		origin, size = Config.Map.HatcheryCFrame(plot), Config.Map.Hatchery.Depth
	end
	return ((origin * CFrame.new(0, 0, size / 2)).Position - root.Position).Magnitude <= size * 0.8 + 10
end

-- Fach mit dem ersten Pet oder Ei; nil, wenn schon eins in der Hand ist oder keins da ist
function Hotbar.SlotOf(kind: string): GuiObject?
	if selected and selected.Kind == kind then
		return nil
	end
	for index, stack in stacks do
		if stack.Kind == kind then
			return bar:FindFirstChild("Slot" .. index) :: GuiObject?
		end
	end
	return nil
end

function Hotbar.IsHolding(): boolean
	return selected ~= nil
end

function Hotbar.Start()
	local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Hud")
	local holder = Theme.New("Frame", {
		Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(SLOTS * (SIZE + 6), SIZE), BackgroundTransparency = 1, Parent = hud,
	})
	Theme.AutoScale(holder)
	hint = Theme.Text({ Text = "", Size = UDim2.new(1, 120, 0, 34), Position = UDim2.fromOffset(-60, -78), Visible = false, Outline = 4, Parent = holder })
	local tray = Theme.Box(Theme.Deep, { Size = UDim2.new(1, 14, 1, 20), Position = UDim2.fromOffset(-7, -8), Parent = holder }, 22, 3)
	Theme.Dots(tray, 14, Theme.White, 0.85)
	bar = Theme.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = holder }, {
		Theme.New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	State.Observe(function(changes)
		if changes.Pets or changes.Eggs then
			refresh()
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			pointer = input.Position
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			click((Workspace.CurrentCamera :: Camera):ScreenPointToRay(input.Position.X, input.Position.Y))
			return
		end
		local index = table.find(KEYS, input.KeyCode.Name)
		local stack = index and stacks[index]
		if stack then
			choose(if selected and keyOf(selected) == keyOf(stack) then nil else stack)
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		if not processed then
			click((Workspace.CurrentCamera :: Camera):ViewportPointToRay(position.X, position.Y))
		end
	end)
	RunService.RenderStepped:Connect(function()
		preview()
		hint.Visible = selected ~= nil
		if selected then
			if selected.Kind == "Pet" then
				hint.Text = if isNear() then "Klicke irgendwo in dein Gehege!" else "Geh zu deinem Gehege, um das Pet abzusetzen"
			else
				hint.Text = if isNear() then "Klicke auf deinen Brutplatz!" else "Geh zu deinem Brutplatz neben dem Gehege"
			end
		end
	end)
end

return Hotbar
