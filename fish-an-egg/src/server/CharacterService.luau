--!strict
-- Angel in der Hand und Schnellreisen (Base / Brutplatz / Teich / Rods / Sell / See).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RodBuilder = require(ReplicatedStorage.Shared.Builders.RodBuilder)
local DataService = require(script.Parent.DataService)
local PenService = require(script.Parent.PenService)
local PondService = require(script.Parent.PondService)
local Remotes = require(script.Parent.Remotes)

type Profile = DataService.Profile

local CharacterService = {}

local function attachRod(profile: Profile)
	local character = profile.Player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("FishingRod")
	if old then
		old:Destroy()
	end
	-- R15: RightHand, R6: Right Arm
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local model = RodBuilder.Build(profile.Data.EquippedRod, 0.85)
	model.Name = "FishingRod"
	local root = model.PrimaryPart :: BasePart
	local grip = Instance.new("Weld")
	grip.Name = "Grip"
	grip.Part0 = hand
	grip.Part1 = root
	-- Rute zeigt aus der Faust nach vorn-oben
	grip.C0 = CFrame.new(0, -hand.Size.Y / 2 + 0.1, 0) * CFrame.Angles(math.rad(-65), 0, 0)
	root.CFrame = hand.CFrame * grip.C0
	grip.Parent = root
	root.Anchored = false
	model.Parent = character
	CollectionService:AddTag(model, "FishingRod")
end

-- Tauscht die grobe Angel gegen die feine, sobald ihre Vorlage fertig ist
function CharacterService.RefreshRod(templateId: string)
	for _, profile in DataService.All() do
		if RodBuilder.TemplateId(profile.Data.EquippedRod) == templateId then
			attachRod(profile)
		end
	end
end

-- Ziel einer Schnellreise
function CharacterService.Destination(profile: Profile, target: any): CFrame?
	local map = Config.Map
	local destination: CFrame?
	if target == "Base" then
		destination = PenService.HomeCFrame(profile)
	elseif target == "Eggs" then
		destination = PenService.HatcheryCFrame(profile)
	elseif target == "Pond" then
		destination = PondService.HomeCFrame(profile)
	elseif target == "Lake" then
		destination = CFrame.lookAt(Vector3.new(0, 4, -8), Vector3.new(0, 4, 10))
	elseif target == "Rods" or target == "Sell" then
		local stand = map.Stands[target]
		destination = stand * CFrame.new(0, 4, 7.5) -- Blick (-Z) auf den Tresen
	end
	return destination
end

local function teleport(profile: Profile, target: any): (boolean, any?)
	local character = profile.Player.Character
	if not character or not character.PrimaryPart then
		return false, "Kein Charakter"
	end
	local destination = CharacterService.Destination(profile, target)
	if not destination then
		return false, "Ziel nicht verfügbar"
	end
	character:PivotTo(destination)
	return true
end

function CharacterService.Start()
	DataService.OnLoaded(function(profile)
		local connection = profile.Player.CharacterAppearanceLoaded:Connect(function()
			attachRod(profile)
		end)
		table.insert(profile.OnRelease, function()
			connection:Disconnect()
		end)
		attachRod(profile)

		-- auf Angelwechsel reagieren (Kauf, Ausrüsten, Rebirth)
		local shown = profile.Data.EquippedRod
		while not profile.Released do
			task.wait(0.2)
			if profile.Data.EquippedRod ~= shown then
				shown = profile.Data.EquippedRod
				attachRod(profile)
			end
		end
	end)
	Remotes.Handle("Teleport", 1, teleport)
end

return CharacterService
