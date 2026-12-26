--!strict
-- Alle Remotes an einer Stelle. Der Server legt sie an, der Client wartet darauf.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FUNCTIONS = {
	"GetState",
	"StartBar", "StopBar",
	"BuyRod", "EquipRod", "Rebirth",
	"UpgradePen", "PlaceEgg", "HatchEgg", "PlacePet", "StorePet", "PlaceBestPets",
	"SellItem", "SellAll",
	"ClaimPlaytime", "ClaimDaily",
	"Teleport",
}
local EVENTS = {
	"StateChanged", -- Server -> Client: geänderte Felder des Spielstands
	"CastStarted", -- Server -> alle: Wurf-Animation abspielen
	"EggCaught", -- Server -> Client: Ei ist im Inventar
	"FishCaught", -- Server -> Client: Fang am Trainings-Teich (Kraft, Bewertung, neue Teich-Stufe)
	"PetHatched", -- Server -> Client: Reveal-Animation
	"Notify", -- Server -> Client: Hinweistext
	"Announce", -- Server -> alle: seltenes Pet geschlüpft
}

local Net = { Functions = {} :: { [string]: RemoteFunction }, Events = {} :: { [string]: RemoteEvent } }

local folder: Instance
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in FUNCTIONS do
		local remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.Parent = folder
	end
	for _, name in EVENTS do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

for _, name in FUNCTIONS do
	Net.Functions[name] = folder:WaitForChild(name) :: RemoteFunction
end
for _, name in EVENTS do
	Net.Events[name] = folder:WaitForChild(name) :: RemoteEvent
end

return Net
