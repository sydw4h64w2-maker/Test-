--!strict
-- Trainings-Teich neben dem Gehege: Modell der aktuellen Stufe, Upgrade-Tafel und Ausbau.
-- Ausgebaut wird mit Geld, indem man die Tafel neben dem Teich anklickt (Config/Ponds.luau).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local PondBuilder = require(Shared.Builders.PondBuilder)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local PenService = require(script.Parent.PenService)
local PlotParts = require(script.Parent.PlotParts)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local PondService = {}

local shown: { [Profile]: number } = {} -- gebaute Stufe

function PondService.Level(profile: Profile): number
	return profile.Data.PondLevel
end

-- Tafel neben dem Teich: aktuelle und nächste Stufe, darunter der grüne Knopf mit dem Preis. Den Klick wertet der Client aus.
local function buildSign(parent: Instance, origin: CFrame, level: number)
	local pond, nextPond = Config.Ponds[level], Config.Ponds[level + 1]
	local sign = Config.Map.PondSign
	local at = origin * sign.Offset
	local width, height = sign.Width, sign.Height
	for _, x in { -width / 2 + 0.5, width / 2 - 0.5 } do
		PlotParts.Part(parent, Vector3.new(0.9, 3, 0.9), at * CFrame.new(x, -height / 2, 0.4), pond.Wood)
	end
	PlotParts.Part(parent, Vector3.new(width, height, 0.6), at * CFrame.new(0, 0, 0.35), pond.Wood)
	local board = PlotParts.Part(parent, Vector3.new(width - 0.6, height - 0.6, 0.6), at, pond.Board)
	board.Name = "PondSign"
	local gui = PlotParts.Surface(board, Enum.NormalId.Front)
	PlotParts.Text(gui, "Title", if nextPond then "TEICH UPGRADE" else "MAX TEICH", Color3.fromRGB(255, 226, 90), UDim2.fromScale(0.92, 0.17), UDim2.fromScale(0.04, 0.03))
	PlotParts.Text(gui, "Next", if nextPond then `{nextPond.Icon} {nextPond.Name}` else `{pond.Icon} {pond.Name}`, Color3.new(1, 1, 1), UDim2.fromScale(0.92, 0.2), UDim2.fromScale(0.04, 0.21))
	PlotParts.Text(gui, "Strength", if nextPond then `💪 {Format.Short(pond.Strength)} > {Format.Short(nextPond.Strength)}` else `💪 {Format.Short(pond.Strength)}`, Color3.fromRGB(140, 255, 130), UDim2.fromScale(0.9, 0.18), UDim2.fromScale(0.05, 0.43))

	local green, dark = Color3.fromRGB(80, 210, 50), Color3.fromRGB(38, 122, 30)
	if not nextPond then
		green, dark = Color3.fromRGB(112, 118, 142), Color3.fromRGB(70, 74, 96)
	end
	PlotParts.Part(parent, Vector3.new(width - 1.2, 2, 0.6), at * CFrame.new(0, -height / 2 + 1.5, -0.3), dark)
	local button = PlotParts.Part(parent, Vector3.new(width - 1.6, 1.6, 0.6), at * CFrame.new(0, -height / 2 + 1.55, -0.6), green)
	button.Name = "Button"
	local face = PlotParts.Surface(button, Enum.NormalId.Front)
	PlotParts.Text(face, "Price", if nextPond then Format.Money(nextPond.Price) else "MAX", Color3.new(1, 1, 1), UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1))
	if not nextPond then
		return
	end
	button:SetAttribute("PondPrice", nextPond.Price) -- der Client färbt den Knopf grau, solange das Geld fehlt
	-- Leuchtpfeil über der Tafel
	local yellow = Color3.fromRGB(255, 222, 60)
	for step = 0, 4 do
		PlotParts.Part(parent, Vector3.new(3.4 - step * 0.7, 0.36, 0.5), at * CFrame.new(0, height / 2 + 1.8 + step * 0.35, 0), yellow, true)
	end
	PlotParts.Part(parent, Vector3.new(1.1, 1.3, 0.5), at * CFrame.new(0, height / 2 + 1, 0), yellow, true)

	for _, part in { board, button } do -- Hand-Zeiger über der Tafel
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 40
		click.Parent = part
	end
	-- E-Taste und Gamepad
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Teich upgraden"
	prompt.ObjectText = nextPond.Name
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("PondUpgrade", true)
	prompt.Parent = board
end

local function render(profile: Profile)
	local index, folder = PenService.PlotOf(profile)
	if not index or not folder then
		return
	end
	local level = PondService.Level(profile)
	local old = folder:FindFirstChild("Pond")
	if shown[profile] == level and old then
		return
	end
	if old then
		old:Destroy()
	end
	local pond, info = Config.Ponds[level], PondBuilder.Info(level)
	local origin = Config.Map.PondCFrame(index)
	if shown[profile] and level > shown[profile] then
		PlotParts.Celebrate(folder, origin * CFrame.new(0, 2, 6), 24, { pond.Water, pond.Board })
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

	PlotParts.Solid(structure, Vector3.new(14, 16, 14), origin * CFrame.new(0, 8, 17.5)) -- Figur hinter dem Teich
	buildSign(structure, origin, level)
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

local function upgrade(profile: Profile): (boolean, any?)
	local nextPond = Config.Ponds[profile.Data.PondLevel + 1]
	if not nextPond then
		return false, "Dein Teich ist schon auf Maximalstufe"
	end
	if not EconomyService.Spend(profile, nextPond.Price) then
		return false, "Nicht genug Geld"
	end
	profile.Data.PondLevel += 1
	DataService.Mark(profile, "PondLevel")
	render(profile)
	return true, profile.Data.PondLevel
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
	Remotes.Handle("UpgradePond", 0.3, upgrade)
	DataService.OnLoaded(function(profile)
		render(profile)
		table.insert(profile.OnRelease, function()
			shown[profile] = nil
		end)
	end)
end

return PondService
