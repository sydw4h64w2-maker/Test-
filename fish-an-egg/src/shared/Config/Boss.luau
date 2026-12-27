--!strict
-- Der Boss im See: alle Spieler am Ufer ziehen gemeinsam. Gerechnet wird in server/BossService.luau.
local rgb = Color3.fromRGB

-- Mouth: Höhe des Mauls, dort hängen die Schnüre. Pet: gibt es nur bei diesem Boss
export type Boss = { Id: string, Name: string, Color: Color3, Mouth: number, Pet: string }

local List: { Boss } = {
	{ Id = "BossAbyss", Name = "TIEFEN-SCHLUND", Color = rgb(122, 70, 235), Mouth = 5, Pet = "AbyssLantern" },
	{ Id = "BossKing", Name = "KARPFENKÖNIG", Color = rgb(255, 160, 30), Mouth = 14.5, Pet = "CarpPrince" },
	{ Id = "BossPuffer", Name = "STACHEL-TITAN", Color = rgb(240, 80, 60), Mouth = 7, Pet = "SpikeBomb" },
}

local ByPet: { [string]: Boss } = {}
for _, boss in List do
	ByPet[boss.Pet] = boss
end

return {
	List = List,
	ByPet = ByPet,
	FirstSeconds = 240, -- erster Boss nach dem Serverstart
	EverySeconds = 600, -- danach so lange Pause
	WarnSeconds = 12, -- es brodelt, alle können zum Ufer laufen
	FightSeconds = 90,
	EndSeconds = 7, -- Sprung und Abtauchen
	Position = Vector3.new(0, -0.8, 50), -- schaut zum Ufer (-Z)

	-- So viele Züge braucht ein Spieler allein. Mehrere sind zusammen schneller, aber nicht sofort fertig.
	Pulls = 150,
	Share = 0.8, -- 1 = gleich lange egal wie viele mitmachen, 0 = zu zweit doppelt so schnell
	PerSecond = 9, -- schnelleres Klicken zählt nicht
	Burst = 6,
	MegaEvery = 10, -- jeder zehnte Zug ist ein Mega-Zug
	MegaPower = 5,
	MinPulls = 10, -- ab dann gibt es eine Belohnung

	PetOneIn = 12, -- Chance auf das Boss-Pet je Sieg, für jeden Mitkämpfer
	PetSure = 25, -- spätestens beim so vielten Sieg ohne Boss-Pet ist es sicher
	PetBonus = 0.1, -- so viel mehr Geld bringt das ganze Gehege je verschiedenem Boss-Pet darin
	PetDelay = 3.5, -- Sekunden nach dem Sieg, bis der Film startet (erst springt der Boss)

	Reward = { Kind = "Money", Min = 2_000, Seconds = 600 }, -- dazu ein Gold-Ei, der beste Angler bekommt zwei
	Consolation = { Kind = "Money", Min = 200, Seconds = 60 }, -- wenn er entkommt
}
