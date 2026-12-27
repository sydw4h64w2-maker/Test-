--!strict
-- Der Boss im See: erscheint alle paar Minuten, alle Spieler am Ufer ziehen gemeinsam.
-- Der Stand liegt als Attribute am Workspace (BossId, BossPhase, BossSince, BossEnds, BossHealth, BossPullers, BossNext),
-- gezeigt wird alles in client/Boss.luau. Phasen: nil -> Warn -> Fight -> Won oder Gone -> nil
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(script.Parent.DataService)
local FishingService = require(script.Parent.FishingService)
local Loot = require(script.Parent.Loot)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)

type Profile = DataService.Profile
type Puller = { Count: number, Last: number, Tokens: number }

local BossService = {}

local info = Config.Boss
local random = Random.new()
local phase: string? = nil
local ends = 0
local nextAt = 0
local health = 1
local bossIndex = 0
local pullers: { [Profile]: Puller } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function setPhase(name: string?, seconds: number)
	phase = name
	ends = now() + seconds
	Workspace:SetAttribute("BossSince", now())
	Workspace:SetAttribute("BossEnds", ends)
	Workspace:SetAttribute("BossPhase", name)
end

local function schedule(seconds: number)
	nextAt = now() + seconds
	Workspace:SetAttribute("BossNext", nextAt)
end

-- Lässt sofort einen Boss kommen; ohne Angabe einen anderen als beim letzten Mal
function BossService.Spawn(): (boolean, any?)
	if phase then
		return false, "Es ist schon ein Boss da"
	end
	bossIndex = (bossIndex + random:NextInteger(1, #info.List - 1) - 1) % #info.List + 1
	local boss = info.List[bossIndex]
	health = 1
	pullers = {}
	Workspace:SetAttribute("BossId", boss.Id)
	Workspace:SetAttribute("BossHealth", 1)
	Workspace:SetAttribute("BossPullers", 0)
	setPhase("Warn", info.WarnSeconds)
	Net.Events.Banner:FireAllClients("EIN BOSS KOMMT!", `{boss.Name} taucht auf! Lauf zum Ufer`, boss.Color)
	return true, `{boss.Name} kommt`
end

-- Das Boss-Pet: Grundchance bei jedem Sieg, nach Config.Boss.PetSure Siegen ohne Pet ist es sicher
local function rollPet(profile: Profile, boss: any)
	local data = profile.Data
	data.BossWins += 1
	if data.BossWins < info.PetSure and random:NextNumber() * info.PetOneIn >= 1 then
		DataService.Mark(profile, "BossWins")
		return
	end
	data.BossWins = 0
	local sizeId, sizeChance = Loot.Roll(Config.Sizes.List, Formulas.PetLuck(data.Rebirths, profile.Passes))
	local size = Config.Sizes.ById[sizeId]
	local chance = sizeChance / info.PetOneIn
	local isNew = not data.Index[boss.Pet]
	-- gewonnen ist gewonnen: das Pet kommt auch in einen vollen Rucksack
	data.Pets[DataService.NewUid(profile)] = { Id = boss.Pet, Size = if size.Order > 1 then sizeId else nil }
	data.Index[boss.Pet] = (data.Index[boss.Pet] or 0) + 1
	DataService.Mark(profile, "BossWins", "Pets", "Index")
	local _, _, seconds = Formulas.RevealTimes(chance, size.Order, Config.Rarities[Config.Pets[boss.Pet].Rarity].Order)
	task.delay(info.PetDelay, function()
		if profile.Released then
			return
		end
		Net.Events.PetHatched:FireClient(profile.Player, { Pet = boss.Pet, Size = sizeId, Chance = chance, New = isNew, Placed = false })
		task.wait(seconds)
		if not profile.Released then
			Net.Events.Announce:FireAllClients(profile.Player.DisplayName, boss.Pet, chance, sizeId)
		end
	end)
end

local function reward(profile: Profile, best: boolean)
	local data = profile.Data
	local money = Formulas.RewardText(info.Reward, data, profile.Passes)
	RewardService.Grant(profile, info.Reward)
	local zone = Formulas.ZoneAt(Formulas.ThrowDistance(data.Strength, Config.Game.Throw.PerfectFactor))
	local eggId = zone.Id .. "RareEgg"
	for _ = 1, if best then 2 else 1 do
		FishingService.GiveEgg(profile, eggId)
	end
	Remotes.Notify(profile.Player, `Boss-Belohnung: {money} und {if best then "2x " else ""}{Config.Eggs[eggId].Name}!`, "Success")
end

local function finish(won: boolean)
	local boss = info.List[bossIndex]
	local best: Profile? = nil
	for profile, puller in pullers do
		if not profile.Released and puller.Count >= info.MinPulls and (not best or puller.Count > pullers[best].Count) then
			best = profile
		end
	end
	setPhase(if won then "Won" else "Gone", info.EndSeconds)
	if won then
		local text = if best then `Bester Angler: {best.Player.DisplayName} mit {pullers[best].Count} Zügen` else "Super gemacht!"
		Net.Events.Banner:FireAllClients("BOSS BESIEGT!", text, boss.Color)
		Net.Events.Show:FireAllClients("Fireworks")
	else
		Net.Events.Banner:FireAllClients("ENTKOMMEN!", `{boss.Name} war zu stark. Holt mehr Freunde!`, Color3.fromRGB(90, 105, 140))
	end
	for profile, puller in pullers do
		if not profile.Released and puller.Count >= info.MinPulls then
			if won then
				reward(profile, profile == best)
				rollPet(profile, boss)
			else
				Remotes.Notify(profile.Player, `Trostpreis: {Formulas.RewardText(info.Consolation, profile.Data, profile.Passes)}`, "Info")
				RewardService.Grant(profile, info.Consolation)
			end
		end
	end
	pullers = {}
end

-- `clicks` = Züge seit der letzten Meldung; mehr als erlaubt verfällt. Antwort: eigene Züge insgesamt
local function pull(profile: Profile, clicks: any): (boolean, any?)
	if phase ~= "Fight" then
		return false, "Kein Boss da"
	elseif type(clicks) ~= "number" or clicks ~= clicks or clicks < 1 then
		return false, "Ungültig"
	elseif not FishingService.AtShore(profile) then
		return false, "Geh näher ans Wasser"
	end
	local time = now()
	local puller = pullers[profile]
	if not puller then
		puller = { Count = 0, Last = time, Tokens = info.Burst }
		pullers[profile] = puller
	end
	puller.Tokens = math.min(info.Burst, puller.Tokens + (time - puller.Last) * info.PerSecond)
	puller.Last = time
	local active = 0
	for _, other in pullers do
		active += if time - other.Last < 5 then 1 else 0
	end
	local damage = 1 / (info.Pulls * active ^ info.Share)
	for _ = 1, math.min(math.floor(clicks), math.floor(puller.Tokens)) do
		puller.Tokens -= 1
		puller.Count += 1
		health -= damage * (if puller.Count % info.MegaEvery == 0 then info.MegaPower else 1)
	end
	local count = puller.Count
	Workspace:SetAttribute("BossHealth", math.max(0, health))
	Workspace:SetAttribute("BossPullers", active)
	profile.Player:SetAttribute("BossPull", time) -- daran erkennen die anderen, wessen Schnur am Boss hängt
	if health <= 0 then
		finish(true)
	end
	return true, count
end

local function tick()
	local time = now()
	if not phase then
		if time >= nextAt then
			if next(DataService.All()) then
				BossService.Spawn()
			else
				schedule(30)
			end
		end
	elseif time >= ends then
		if phase == "Warn" then
			setPhase("Fight", info.FightSeconds)
		elseif phase == "Fight" then
			finish(false)
		else
			setPhase(nil, 0)
			schedule(info.EverySeconds)
		end
	end
end

function BossService.Start()
	Remotes.Handle("BossPull", 0.1, pull)
	schedule(info.FirstSeconds)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, message = (pcall :: any)(tick)
			if not ok then
				warn("[Boss]", message)
			end
		end
	end)
end

return BossService
