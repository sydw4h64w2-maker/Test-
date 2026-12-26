--!strict
-- Standardmäßig in jedem Roblox-Client enthaltene Sounds (keine Uploads nötig).
-- Für eigene Sounds einfach "rbxassetid://<ID>" eintragen.
local Sounds: { [string]: { Id: string, Volume: number, Speed: number } } = {
	Click = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.5, Speed = 1.1 },
	Stop = { Id = "rbxasset://sounds/snap.wav", Volume = 0.6, Speed = 1 },
	Perfect = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.7, Speed = 1.4 },
	Cast = { Id = "rbxasset://sounds/swordslash.wav", Volume = 0.5, Speed = 0.8 },
	Splash = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.7, Speed = 1 },
	Catch = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Speed = 1 },
	Wobble = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.8, Speed = 0.6 },
	Flash = { Id = "rbxasset://sounds/flashbulb.wav", Volume = 0.8, Speed = 1 },
	Reveal = { Id = "rbxasset://sounds/victory.wav", Volume = 0.6, Speed = 1 },
	Buy = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.5, Speed = 0.8 },
	Error = { Id = "rbxasset://sounds/bass.wav", Volume = 0.5, Speed = 1 },
}

return Sounds
