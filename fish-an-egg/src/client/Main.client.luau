--!strict
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Formulas = require(ReplicatedStorage.Shared.Formulas)
local Net = require(ReplicatedStorage.Shared.Net)

local Client = script.Parent
local State = require(Client.State)
local Sfx = require(Client.Sfx)
local Hud = require(Client.UI.Hud)
local Panels = require(Client.UI.Panels)
local Freeze = require(Client.Freeze)
local Reveal = require(Client.UI.Reveal)
local Hotbar = require(Client.Hotbar)
local UpgradeSigns = require(Client.UpgradeSigns)
local Training = require(Client.Training)
local FishingController = require(Client.FishingController)
local WorldAnimator = require(Client.WorldAnimator)
local AdminTools = require(Client.AdminTools)
local ChatTitles = require(Client.ChatTitles)
local ShowFx = require(Client.ShowFx)
local Trading = require(Client.Trading)
local Boss = require(Client.Boss)
local EventFx = require(Client.EventFx)
local FusionMachine = require(Client.FusionMachine)
local Tutorial = require(Client.Tutorial)
local Ambience = require(Client.Ambience)

State.Start() -- wartet, bis der Server den Spielstand geladen hat

Freeze.Start()
Hud.Start(Panels.Open, FishingController.Action)
Panels.Start()
Hotbar.Start()
Reveal.Start()
WorldAnimator.Start()
FusionMachine.Start()
Ambience.Start()
FishingController.Start()
UpgradeSigns.Start()
Training.Start()
AdminTools.Start(Panels.Open)
Trading.Start(function()
	Panels.Show("Trade")
end, Panels.Refresh)
Boss.Start()
EventFx.Start()
ShowFx.Start()
ChatTitles.Start()
Tutorial.Start()

Net.Events.Notify.OnClientEvent:Connect(Hud.Toast)
Net.Events.Banner.OnClientEvent:Connect(Hud.Banner)

Net.Events.EggCaught.OnClientEvent:Connect(function(eggId: string)
	local egg = Config.Eggs[eggId]
	Sfx.Play("Catch")
	Hud.Toast(`{egg.Name} geangelt!`, "Success")
end)

Net.Events.PetHatched.OnClientEvent:Connect(function(result)
	Panels.Close()
	if not result.Placed then
		Hotbar.Select("Pet", { Id = result.Pet, Size = result.Size })
	end
	Reveal.Play(result)
end)

Net.Events.Announce.OnClientEvent:Connect(function(playerName: string, petId: string, chance: number, sizeId: string?)
	local pet = Config.Pets[petId]
	Hud.Toast(`{playerName}: {Formulas.PetName({ Id = petId, Size = sizeId })} ({Config.Rarities[pet.Rarity].Name}, {Format.Odds(chance)})`, "Info")
end)

-- Stände auf der Map öffnen ihr Fenster
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local upgrade = prompt:GetAttribute("Upgrade")
	if type(upgrade) == "string" then
		if UpgradeSigns.IsOwn(prompt) then
			UpgradeSigns.Upgrade(upgrade)
		else
			Hud.Toast("Das Schild gehört dir nicht", "Info")
		end
		return
	end
	if prompt.Name == "TrainPrompt" then
		if UpgradeSigns.IsOwn(prompt) then
			Training.Set(true)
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
