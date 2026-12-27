--!strict
-- Eiermarkt (Händler und Angebote der Spieler) und Tauschen
return {
	-- Händler: alle RestockSeconds neue Ware, für alle Spieler zur selben Zeit.
	-- Zone = Abstand zur weitesten Welt, die der Spieler erreicht; Chance = wie oft es dabei ist
	RestockSeconds = 300,
	Stock = {
		{ Zone = 0, Gold = false, Min = 3, Max = 6, Chance = 1 },
		{ Zone = -1, Gold = false, Min = 4, Max = 8, Chance = 1 },
		{ Zone = 1, Gold = false, Min = 1, Max = 3, Chance = 0.8 },
		{ Zone = -1, Gold = true, Min = 1, Max = 3, Chance = 0.7 },
		{ Zone = 0, Gold = true, Min = 1, Max = 2, Chance = 0.6 },
		{ Zone = 1, Gold = true, Min = 1, Max = 1, Chance = 0.2 },
	},
	-- Preis = eigener Verkaufswert * Factor; muss über 1 liegen, sonst wäre es eine Geldmaschine
	Factor = 30,
	GoldFactor = 4,

	MaxOffers = 6, -- so viele Eier darf ein Spieler gleichzeitig anbieten
	StartFactor = 3, -- vorgeschlagener Preis = Verkaufswert * StartFactor
	MaxPrice = 1e100,

	Trade = {
		MaxItems = 8, -- je Seite
		AskSeconds = 20, -- so lange gilt eine Anfrage
		AskCooldown = 3,
		LockSeconds = 3, -- Sperre nach jeder Änderung und vor dem endgültigen Tausch
	},
}
