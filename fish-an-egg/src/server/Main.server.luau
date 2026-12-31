--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local MapBuilder = require(script.Parent.MapBuilder)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local PenService = require(script.Parent.PenService)
local PondService = require(script.Parent.PondService)
local FishingService = require(script.Parent.FishingService)
local FusionService = require(script.Parent.FusionService)
local FusionStand = require(script.Parent.FusionStand)
local RewardService = require(script.Parent.RewardService)
local StoreService = require(script.Parent.StoreService)
local BossService = require(script.Parent.BossService)
local MarketService = require(script.Parent.MarketService)
local MarketStand = require(script.Parent.MarketStand)
local TradeService = require(script.Parent.TradeService)
local FriendService = require(script.Parent.FriendService)
local AdminService = require(script.Parent.AdminService)
local IndexService = require(script.Parent.IndexService)
local QuestService = require(script.Parent.QuestService)
local RankService = require(script.Parent.RankService)
local CodeService = require(script.Parent.CodeService)
local TutorialService = require(script.Parent.TutorialService)
local CreatureBake = require(script.Parent.CreatureBake)
local CharacterService = require(script.Parent.CharacterService)

if not Workspace:FindFirstChild("Map") then
	MapBuilder.Build()
end
-- Figuren erst jetzt (CharacterAutoLoads ist im Projekt aus): vorher gäbe es keinen Boden und man fiele ins Leere
Players.CharacterAutoLoads = true
for _, player in Players:GetPlayers() do
	if not player.Character then
		task.spawn(player.LoadCharacterAsync, player)
	end
end

-- Kompletter Spielstand beim Beitritt; danach nur noch Änderungen über StateChanged
Net.Functions.GetState.OnServerInvoke = function(player: Player): any
	local profile = DataService.Get(player)
	return if profile then DataService.Snapshot(profile) else nil
end

EconomyService.Start()
PenService.Start()
PondService.Start()
FishingService.Start()
FusionService.Start()
RewardService.Start()
StoreService.Start()
CharacterService.Start()
BossService.Start()
MarketService.Start()
TradeService.Start()
FriendService.Start()
AdminService.Start()
TutorialService.Start()
CodeService.Start()
RankService.Start()
QuestService.Start()
IndexService.Start()
DataService.Start() -- zuletzt: ab hier werden Spieler geladen
CreatureBake.Start(function(id)
	PenService.Refresh(id)
	PondService.Refresh(id)
	CharacterService.RefreshRod(id)
	MapBuilder.RefreshRod(id)
	FusionStand.Refresh(id)
	MarketStand.Refresh(id)
end)
