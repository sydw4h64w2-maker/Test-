--!strict
-- Trainings-Teich neben dem Gehege: Modell der aktuellen Stufe, Schild und Fänge.
-- Der Teich kostet nichts, er wächst mit der Zahl der Fänge (Config/Ponds.luau).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Formulas = require(Shared.Formulas)
local PondBuilder = require(Shared.Builders.PondBuilder)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local PenService = require(script.Parent.PenService)
local PlotParts = require(script.Parent.PlotParts)

type Profile = DataService.Profile

local PondService = {}

local shown: { [Profile]: number } = {} -- gebaute Stufe

function PondService.Level(profile: Profile): number
	return Formulas.PondLevel(profile.Data.PondCatches)
end

local function updateSign(sign: Instance, profile: Profile)
	local catches = profile.Data.PondCatches
	local nextPond = Config.Ponds[PondService.Level(profile) + 1]
	for _, label in sign:GetDescendants() do
		if label:IsA("TextLabel") and label.Name == "Progress" then
			label.Text = if nextPond then `🎣 {Format.Short(catches)} / {Format.Short(nextPond.Catches)}` else "MAX"
		end
	end
end

local function render(profile: Profile)
	local index, folder = PenService.PlotOf(profile)
	if not index or not folder then
		return
	end
	local level = PondService.Level(profile)
	local old = folder:FindFirstChild("Pond")
	if shown[profile] == level and old then
		updateSign(old, profile)
		return
	end
	if old then
		old:Destroy()
	end
	local pond, info = Config.Ponds[level], PondBuilder.Info(level)
	local origin = Config.Map.PondCFrame(index)
	if shown[profile] and level > shown[profile] then
		PlotParts.Celebrate(folder, origin * CFrame.new(0, 2, 0), 20, { pond.Water, pond.Board })
	end
	shown[profile] = level

	local structure = Instance.new("Folder")
	structure.Name = "Pond"
	local model = PondBuilder.Build(level)
	model:PivotTo(origin)
	model.Parent = structure
	CollectionService:AddTag(model, "PenModel")
	for turn = 0, 3 do -- Becken als Achteck, damit niemand hineinläuft
		PlotParts.Solid(structure, Vector3.new(info.Radius * 2, 9, info.Radius * 0.83), origin * CFrame.Angles(0, turn * math.pi / 4, 0) * CFrame.new(0, 4.5, 0))
	end

	-- Schild vorne: Name, Kraft und Fortschritt; öffnet die Übersicht aller Teiche
	local at = origin * CFrame.new(9.2, 0, -11.6)
	PlotParts.Part(structure, Vector3.new(0.7, 2, 0.7), at * CFrame.new(0, 1, 0.2), pond.Wood)
	PlotParts.Part(structure, Vector3.new(6.6, 4.4, 0.4), at * CFrame.new(0, 3.8, 0.2), pond.Wood)
	local board = PlotParts.Part(structure, Vector3.new(6, 3.8, 0.6), at * CFrame.new(0, 3.8, 0), pond.Board)
	board.Name = "Board"
	local gui = PlotParts.Surface(board, Enum.NormalId.Front)
	PlotParts.Text(gui, "Title", `{pond.Icon} {pond.Name}`, Color3.new(1, 1, 1), UDim2.fromScale(0.92, 0.32), UDim2.fromScale(0.04, 0.04))
	PlotParts.Text(gui, "Strength", `💪 {Format.Short(pond.Strength)}`, Color3.fromRGB(255, 226, 90), UDim2.fromScale(0.9, 0.28), UDim2.fromScale(0.05, 0.37))
	PlotParts.Text(gui, "Progress", "", Color3.fromRGB(140, 255, 130), UDim2.fromScale(0.9, 0.26), UDim2.fromScale(0.05, 0.68))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Alle Teiche"
	prompt.ObjectText = "Trainings-Teich"
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Panel", "Training")
	prompt.Parent = board
	updateSign(structure, profile)
	structure.Parent = folder
end

-- Steht die Figur an ihrem eigenen Teich?
function PondService.IsAt(profile: Profile, position: Vector3): boolean
	local index = PenService.PlotOf(profile)
	return index ~= nil and Config.Map.InPond(index, position)
end

-- Stelle auf dem Wasser, an der der Köder landet
function PondService.Landing(profile: Profile, x: number, z: number): Vector3
	local index = PenService.PlotOf(profile) :: number
	return (Config.Map.PondCFrame(index) * CFrame.new(x, PondBuilder.Info(PondService.Level(profile)).Y + 0.2, z)).Position
end

-- Vor dem Teich, Blick aufs Wasser
function PondService.HomeCFrame(profile: Profile): CFrame?
	local index = PenService.PlotOf(profile)
	if not index then
		return nil
	end
	return Config.Map.PondCFrame(index) * CFrame.new(0, 4, -13) * CFrame.Angles(0, math.pi, 0)
end

-- Schreibt einen Fang gut; liefert die neue Stufe, wenn er einen Teich freischaltet
function PondService.AddCatch(profile: Profile, strength: number): number?
	local before = PondService.Level(profile)
	profile.Data.PondCatches += 1
	DataService.Mark(profile, "PondCatches")
	EconomyService.AddStrength(profile, strength)
	render(profile)
	local after = PondService.Level(profile)
	return if after > before then after else nil
end

-- Tauscht die grobe Fassung gegen die feine, sobald deren Vorlage fertig ist
function PondService.Refresh(id: string)
	for profile, level in shown do
		if PondBuilder.TemplateId(level) == id then
			local _, folder = PenService.PlotOf(profile)
			local old = folder and folder:FindFirstChild("Pond")
			if old then
				old:Destroy()
			end
			render(profile)
		end
	end
end

-- Nach PenService starten: der Platz muss schon vergeben sein
function PondService.Start()
	DataService.OnLoaded(function(profile)
		render(profile)
		table.insert(profile.OnRelease, function()
			shown[profile] = nil
		end)
	end)
end

return PondService
