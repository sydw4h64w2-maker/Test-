--!strict
-- Trainings-Teich neben dem Gehege: Modell der aktuellen Stufe, Upgrade-Schild, Ausbau und Training.
-- Wer an seinem Teich steht, bekommt jede Sekunde Kraft. Ausgebaut wird mit Geld per Klick auf das Schild (Config/Ponds.luau).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local PondBuilder = require(Shared.Builders.PondBuilder)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local PenService = require(script.Parent.PenService)
local PlotParts = require(script.Parent.PlotParts)
local Remotes = require(script.Parent.Remotes)
local buildSign = require(script.Parent.UpgradeSign)

type Profile = DataService.Profile

local PondService = {}

local shown: { [Profile]: number } = {} -- gebaute Stufe

function PondService.Level(profile: Profile): number
	return profile.Data.PondLevel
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
	local pond, nextPond, info = Config.Ponds[level], Config.Ponds[level + 1], PondBuilder.Info(level)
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
	buildSign(structure, Config.Map.SignCFrame("Pond", index), {
		Kind = "Pond",
		Title = if nextPond then "TEICH UPGRADE" else "MAX TEICH",
		Name = if nextPond then `{nextPond.Icon} {nextPond.Name}` else `{pond.Icon} {pond.Name}`,
		-- der Besitzer sieht hier die Werte mit seiner Angel (client/UpgradeSigns.luau)
		Stats = { if nextPond then `💪 +{Format.Short(pond.Strength)}/s > +{Format.Short(nextPond.Strength)}/s` else `💪 +{Format.Short(pond.Strength)}/s` },
		Price = if nextPond then nextPond.Price else nil,
		Wood = pond.Wood, Board = pond.Board,
	})
	structure.Parent = folder
end

-- Steht die Figur an ihrem eigenen Teich?
function PondService.IsAt(profile: Profile, position: Vector3): boolean
	local index = PenService.PlotOf(profile)
	return index ~= nil and Config.Map.InPond(index, position)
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

-- Eine Sekunde Training für jeden, der an seinem Teich steht
local function train(profile: Profile)
	local character = profile.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local training = root ~= nil and humanoid ~= nil and humanoid.Health > 0 and PondService.IsAt(profile, root.Position)
	local level = if training then PondService.Level(profile) else nil
	profile.Player:SetAttribute("Training", level) -- alle Clients zeigen daraus das Angeln
	if level then
		local amount = Formulas.TrainStrength(level, Formulas.StrengthMultiplier(profile.Data, profile.Passes))
		EconomyService.AddStrength(profile, amount)
		Net.Events.Trained:FireClient(profile.Player, amount)
	end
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
	task.spawn(function()
		while true do
			task.wait(1)
			for _, profile in DataService.All() do
				train(profile)
			end
		end
	end)
end

return PondService
