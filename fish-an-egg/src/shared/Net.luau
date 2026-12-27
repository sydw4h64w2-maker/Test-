--!strict
-- Alle Remotes an einer Stelle. Der Server legt sie an, der Client wartet darauf.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FUNCTIONS = {
	"GetState",
	"StartBar", "StopBar",
	"BuyRod", "EquipRod", "Rebirth",
	"UpgradePen", "UpgradePond", "UpgradeHatchery", "SetTraining", "PlaceEgg", "HatchEgg", "PlacePet", "StorePet", "PlaceBestPets",
	"SellItem", "SellAll", "Fuse",
	"ClaimPlaytime", "ClaimDaily",
	"Teleport",
	"BossPull", -- Anzahl Züge seit der letzten Meldung
	"Market", -- (Aktion, ...), siehe MarketService
	"Trade", -- (Aktion, ...), siehe TradeService
	"RedeemCode",
	"ClaimIndex", -- (Zone, Anzahl Pets)
	"ClaimQuest", -- Nummer der Aufgabe oder "Bonus"
	"Tutorial", -- "Skip" oder (Admin) "Restart"
	"Admin", -- (Aktion, UserId oder "All", ...), siehe AdminService
}
local EVENTS = {
	"StateChanged", -- Server -> Client: geänderte Felder des Spielstands
	"CastStarted", -- Server -> alle: Wurf-Animation abspielen
	"EggCaught", -- Server -> Client: Ei ist im Inventar
	"Trained", -- Server -> Client: Kraft dieses Durchgangs am Trainings-Teich
	"PetHatched", -- Server -> Client: Reveal-Animation
	"Notify", -- Server -> Client: Hinweistext
	"Banner", -- Server -> alle: grosse Meldung (Titel, Zusatz, Farbe)
	"Show", -- Server -> alle: Feuerwerk oder Meteore
	"Body", -- Server -> Client: Spass mit der eigenen Figur (hochschleudern, drehen, tanzen)
	"Fused", -- Server -> alle: Show am Fusions-Reaktor
	"MarketChanged", -- Server -> alle: Angebote der Spieler am Eiermarkt
	"TradeAsked", -- Server -> Client: (UserId, Name, gültig bis) möchte tauschen
	"TradeChanged", -- Server -> Client: Stand des eigenen Tauschs, nil = vorbei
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
