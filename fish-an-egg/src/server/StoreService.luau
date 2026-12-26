--!strict
-- Robux: Game Passes und Developer Products (IDs in Config.Store eintragen).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Remotes = require(script.Parent.Remotes)

local StoreService = {}

local RECEIPT_KEEP_SECONDS = 60 * 24 * 3600

local function loadPasses(profile: DataService.Profile)
	for _, pass in Config.Store.Passes do
		if pass.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(profile.Player.UserId, pass.Id)
			end)
			if ok and owns then
				profile.Passes[pass.Key] = true
			end
		end
	end
	DataService.Mark(profile, "Passes")
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local retry = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = player and DataService.Get(player)
	if not profile then
		return retry
	end
	local receipts = profile.Data.Receipts
	if not receipts[receipt.PurchaseId] then
		local found = nil
		for _, product in Config.Store.Products do
			if product.Id ~= 0 and product.Id == receipt.ProductId then
				found = product
			end
		end
		if not found then
			warn("[StoreService] Unbekanntes Produkt", receipt.ProductId)
			return retry
		end
		EconomyService.AddMoney(profile, math.max(found.Min, EconomyService.Income(profile) * found.Seconds))
		receipts[receipt.PurchaseId] = os.time()
		Remotes.Notify(profile.Player, "Danke für deinen Kauf: " .. found.Name, "Success")
	end
	-- Erst bestätigen, wenn Gutschrift und Quittung zusammen gespeichert sind.
	-- Klappt das nicht, fragt Roblox erneut; die Quittung verhindert doppelte Gutschrift.
	return if DataService.SaveNow(profile) then Enum.ProductPurchaseDecision.PurchaseGranted else retry
end

function StoreService.Start()
	DataService.OnLoaded(function(profile)
		for id, time in profile.Data.Receipts do
			if os.time() - time > RECEIPT_KEEP_SECONDS then
				profile.Data.Receipts[id] = nil
			end
		end
		loadPasses(profile)
	end)
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local profile = DataService.Get(player)
		if purchased and profile then
			for _, pass in Config.Store.Passes do
				if pass.Id == passId then
					profile.Passes[pass.Key] = true
					DataService.Mark(profile, "Passes")
				end
			end
		end
	end)
end

return StoreService
