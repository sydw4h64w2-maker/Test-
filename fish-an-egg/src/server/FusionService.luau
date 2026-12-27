--!strict
-- Verschmilzt gleiche Pets am Fusions-Reaktor zu einem goldenen, goldene zu einem Regenbogen-Pet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local CreatureBake = require(script.Parent.CreatureBake)
local DataService = require(script.Parent.DataService)
local QuestLog = require(script.Parent.QuestLog)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local FusionService = {}

local function isNear(profile: Profile): boolean
	local character = profile.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - Config.Map.Stands.Fusion.Position).Magnitude <= Config.Fusion.Range
end

-- key: Formulas.PetStack der Pets, times: so oft hintereinander (höchstens so oft, wie es reicht)
local function fuse(profile: Profile, key: any, times: any): (boolean, any?)
	if type(key) ~= "string" or type(times) ~= "number" or times ~= times or times < 1 then
		return false, "Ungültige Auswahl"
	end
	if not isNear(profile) then
		return false, "Geh näher an den Fusions-Reaktor"
	end
	local data, need = profile.Data, Config.Fusion.Need
	local uids = {}
	for uid, pet in data.Pets do
		if not pet.Slot and Formulas.PetStack(pet) == key then
			table.insert(uids, uid)
		end
	end
	local count = math.min(math.floor(times), #uids // need)
	if count < 1 then
		return false, `Du brauchst {need} gleiche Pets im Rucksack`
	end
	local pet = data.Pets[uids[1]]
	local grade = Config.Fusion.List[Formulas.Grade(pet).Order + 1]
	if not grade then
		return false, "Höher geht es nicht"
	end
	for index = 1, count * need do
		data.Pets[uids[index]] = nil
	end
	for _ = 1, count do
		data.Pets[DataService.NewUid(profile)] = { Id = pet.Id, Size = pet.Size, Grade = grade.Id }
	end
	DataService.Mark(profile, "Pets")
	QuestLog.Add(profile, "Fuse", count)
	CreatureBake.RequestPet(Formulas.PetKey({ Id = pet.Id, Grade = grade.Id }))
	Net.Events.Fused:FireAllClients(profile.Player.UserId, { Id = pet.Id, Size = pet.Size, Grade = pet.Grade }, grade.Id, count)
	return true, count
end

function FusionService.Start()
	Remotes.Handle("Fuse", 0.5, fuse)
end

return FusionService
