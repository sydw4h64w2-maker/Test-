--!strict
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Net = require(ReplicatedStorage.Shared.Net)

local Client = script.Parent
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Hud = require(Client.UI.Hud)
local Panels = require(Client.UI.Panels)
local Reveal = require(Client.UI.Reveal)
local Hotbar = require(Client.Hotbar)
local PondSign = require(Client.PondSign)
local FishingController = require(Client.FishingController)
local WorldAnimator = require(Client.WorldAnimator)
local Ambience = require(Client.Ambience)

State.Start() -- wartet, bis der Server den Spielstand geladen hat

Hud.Start(Panels.Open, FishingController.Action)
Panels.Start()
Hotbar.Start()
Reveal.Start()
WorldAnimator.Start()
Ambience.Start()
FishingController.Start()
PondSign.Start()

Net.Events.Notify.OnClientEvent:Connect(Hud.Toast)

Net.Events.EggCaught.OnClientEvent:Connect(function(eggId: string)
	local egg = Config.Eggs[eggId]
	Sfx.Play("Catch")
	Hud.Toast(`{egg.Name} geangelt!`, "Success")
end)

Net.Events.FishCaught.OnClientEvent:Connect(function(rating: string)
	Sfx.Play(if rating == "Weak" then "Splash" else "Catch")
end)

Net.Events.PetHatched.OnClientEvent:Connect(function(result)
	Panels.Close()
	if not result.Placed then
		Hotbar.Select("Pet", result.Pet)
	end
	Reveal.Play(result)
end)

Net.Events.Announce.OnClientEvent:Connect(function(playerName: string, petId: string, chance: number)
	local pet = Config.Pets[petId]
	Hud.Toast(`{playerName}: {pet.Name} ({Config.Rarities[pet.Rarity].Name}, {Format.Odds(chance)})`, "Info")
end)

-- Stände auf der Map öffnen ihr Fenster
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("PondUpgrade") then
		if PondSign.IsOwn(prompt) then
			PondSign.Upgrade()
		else
			Hud.Toast("Das ist nicht dein Teich", "Info")
		end
		return
	end
	local panel = prompt:GetAttribute("Panel")
	if type(panel) == "string" and not Panels.IsOpen() then
		Panels.Open(panel, prompt:GetAttribute("Item") :: any)
	end
end)
