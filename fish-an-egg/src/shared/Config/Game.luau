--!strict
-- Zentrale Balancing-Werte. Hier drehst du an den Stellschrauben des Spiels.
return {
	Data = {
		StoreName = "FishAnEgg_v1", -- Namen ändern = alle Spielstände zurücksetzen
		AutosaveSeconds = 60,
		LockTimeoutSeconds = 180, -- nach dieser Zeit gilt ein abgestürzter Server als tot
		LoadAttempts = 8,
		LoadRetrySeconds = 5,
	},

	Start = { Money = 50, Strength = 10, Rod = "Wood" },
	Limits = { MaxEggs = 100, MaxPets = 300 },

	-- Power-Bar: Der Zeiger folgt einer Cosinus-Welle, die Server UND Client gleich berechnen.
	Bar = {
		Period = 1.7, -- Sekunden für einmal hoch + runter
		CenterMin = 0.4, -- Optimal-Zone liegt jede Runde zufällig in diesem Bereich
		CenterMax = 0.82,
		PerfectHalfWidth = 0.045, -- Gold
		GreatHalfWidth = 0.12, -- Grün
		GoodHalfWidth = 0.25, -- Gelb
		MaxLatency = 0.5, -- so weit darf ein Klick-Zeitstempel höchstens zurückliegen
	},

	-- Wurfweite = (Base + PerDecade * log10(1 + Kraft / StrengthUnit)) * Timing-Faktor
	Throw = {
		Base = 14,
		PerDecade = 51,
		StrengthUnit = 10,
		MinFactor = 0.5, -- völlig danebengeklickt
		MaxFactor = 1.0, -- Rand der goldenen Zone
		PerfectFactor = 1.15, -- goldene Zone
		PerfectLuck = 1.5, -- Glück auf seltene Eier bei perfektem Wurf
		DepthLuck = 0.5, -- bis +50 % Glück am hinteren Ende einer Zone
	},

	Cast = {
		WindupTime = 0.35,
		FlightBase = 0.7,
		FlightPerStud = 1 / 400,
		BiteMin = 0.5,
		BiteMax = 1.1,
		ReelBase = 0.8,
		ReelPerStud = 1 / 620,
		CameraFollow = true, -- Kamera fliegt beim eigenen Wurf mit
	},

	-- Training am Teich neben dem Gehege, kostenlos. Kraft pro Fang steht in Ponds.luau (mal Angel mal Rebirth-Bonus).
	Training = {
		Rating = { Perfect = 2, Great = 1.4, Good = 1, Weak = 0.5 }, -- gutes Timing gibt mehr Kraft
		BiteMin = 0.15, BiteMax = 0.45, -- hier beisst es schneller als im See
	},

	Rebirth = {
		BaseStrength = 100_000,
		StrengthGrowth = 20,
		MoneyBonus = 0.5, -- +50 % Geld je Rebirth
		StrengthBonus = 0.5, -- +50 % Trainingsgewinn je Rebirth
		LuckBonus = 0.1, -- +10 % Pet-Glück je Rebirth
		MaxLuck = 3,
	},

	Sell = { EggSeconds = 20, PetSeconds = 60 }, -- Verkaufspreis = Einkommen * Sekunden
	Offline = { Rate = 0.25, MaxSeconds = 2 * 3600, MinSeconds = 60 },
	AutoPlacePets = false, -- true: frisch geschlüpfte Pets direkt ins Gehege setzen, wenn Platz ist
	AnnounceFromRarity = "Legendary", -- ab hier Server-weite Chat-/Banner-Meldung
}
