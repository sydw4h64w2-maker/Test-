--!strict
-- Robux: Game Passes und Developer Products (IDs in Config.Store eintragen).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FishingService = require(script.Parent.FishingService)
local Remotes = require(script.Parent.Remotes)

local StoreService = {}

local RECEIPT_KEEP_SECONDS = 60 * 24 * 3600

local ALL_PASSES: { any } = { Config.Store.ShopRod, table.unpack(Config.Store.Passes) }

local function givePass(profile: DataService.Profile, key: string)
	profile.Passes[key] = true
	DataService.Mark(profile, "Passes")
	local data, rod = profile.Data, Config.ShopRod.Id
	if key == "ShopRod" and not data.Rods[rod] then
		data.Rods[rod] = true
		data.EquippedRod = rod
		DataService.Mark(profile, "Rods", "EquippedRod")
	end
end

-- Fragt Roblox bis zu dreimal, ein kurzer Aussetzer soll niemandem seinen Kauf nehmen
local function ask(question: () -> any): (boolean, any)
	for try = 1, 3 do
		local ok, result: any = pcall(question)
		if ok or try == 3 then
			return ok, result
		end
		task.wait(try * 2)
	end
	return false, nil
end

-- In manchen Ländern darf Zufallsware nicht für Robux verkauft oder getauscht werden. Ohne Antwort gilt: nicht erlaubt.
local function loadPolicy(profile: DataService.Profile)
	profile.Passes.NoPaidEggs, profile.Passes.NoPaidTrade = true, true -- bis die Antwort da ist
	DataService.Mark(profile, "Passes")
	local ok, policy = ask(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(profile.Player)
	end)
	profile.Passes.NoPaidEggs = not ok or policy.ArePaidRandomItemsRestricted ~= false or nil
	profile.Passes.NoPaidTrade = not ok or policy.IsPaidItemTradingAllowed ~= true or nil
	DataService.Mark(profile, "Passes")
end

local function loadPasses(profile: DataService.Profile)
	for _, pass in ALL_PASSES do
		if pass.Id ~= 0 then
			local ok, owns = ask(function()
				return MarketplaceService:UserOwnsGamePassAsync(profile.Player.UserId, pass.Id)
			end)
			if ok and owns then
				givePass(profile, pass.Key)
			end
		end
	end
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
		local found: any = nil
		for _, list in { Config.Store.Products :: { any }, Config.Store.EggPacks } do
			for _, product in list do
				if product.Id ~= 0 and product.Id == receipt.ProductId then
					found = product
				end
			end
		end
		if not found then
			warn("[StoreService] Unbekanntes Produkt", receipt.ProductId)
			return retry
		end
		if found.Egg then -- Gekauftes kommt immer an, auch wenn der Rucksack voll ist
			for _ = 1, found.Count do
				FishingService.GiveEgg(profile, found.Egg)
			end
		else
			EconomyService.AddMoney(profile, math.max(found.Min, EconomyService.Income(profile) * found.Seconds))
		end
		receipts[receipt.PurchaseId] = os.time()
		Remotes.Notify(profile.Player, "Danke für deinen Kauf: " .. (if found.Egg then `{found.Count}x {Config.Eggs[found.Egg].Name}` else found.Name), "Success")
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
		task.spawn(loadPolicy, profile)
		loadPasses(profile)
	end)
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local profile = DataService.Get(player)
		if purchased and profile then
			for _, pass in ALL_PASSES do
				if pass.Id == passId then
					givePass(profile, pass.Key)
				end
			end
		end
	end)
end

return StoreService
