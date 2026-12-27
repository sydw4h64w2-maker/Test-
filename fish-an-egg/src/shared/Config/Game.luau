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

	Start = { Money = 50, Strength = 100, Rod = "Wood" },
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
		StrengthUnit = 180,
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

	Rebirth = {
		BaseStrength = 1_000_000,
		StrengthGrowth = 20,
		MoneyBonus = 0.5, -- +50 % Geld je Rebirth
		StrengthBonus = 0.5, -- +50 % Trainingsgewinn je Rebirth
		LuckBonus = 0.1, -- +10 % Pet-Glück je Rebirth
		MaxLuck = 3,
	},

	Training = { Seconds = 5 }, -- so oft gibt es am Teich Kraft

	-- Schlupf-Animation: je seltener das Pet, desto länger klettert die Zahl
	Reveal = {
		Wobble = 1.7, -- jede Welt stellt etwas anderes mit dem Ei an (client/RevealOpenings.luau)
		Shuffle = 1.7, -- dunkle Umrisse wechseln sich ab
		-- Danach die Show. Je seltener (Seltenheit oder Grösse, 1 bis 7), desto mehr davon ist zu sehen:
		Acts = {
			{ Id = "Dissolve", Seconds = 1.2, From = 3 }, -- der Umriss zerfällt, etwas schlägt ein
			{ Id = "Erupt", Seconds = 0.9, From = 3 }, -- die Welt schiesst aus dem Boden
			{ Id = "Rise", Seconds = 1.4, From = 4 }, -- das Finale der Welt erscheint (client/RevealFinales.luau)
			{ Id = "Awaken", Seconds = 2.2, From = 6 }, -- das Zeichen der Welt aus Licht, dahinter der riesige Schatten des Pets
			{ Id = "Crack", Seconds = 1.3, From = 4 }, -- es wird kritisch ...
			{ Id = "Shatter", Seconds = 0.8, From = 4 }, -- ... und löst sich auf
		},
		ClimbBase = 0.9, -- Sekunden, bis die Zahl steht ...
		ClimbPerDigit = 0.25, -- ... und je Stelle von "1 zu X" dazu
		ClimbMax = 3.5,
		PerSize = 0.55, -- je Grössenstufe über Normal
		Hold = 1.7,
		OddsFrom = 10, -- ab "1 zu 10" zeigt das Spiel die Chance, häufigere Pets heissen "HÄUFIG"
		LuckyMax = 1_000_000_000, -- Glückszahl von 1 bis hier, je höher, desto seltener das Pet
	},

	Sell = { EggSeconds = 20, PetSeconds = 60 }, -- Verkaufspreis = Einkommen * Sekunden
	Offline = { Rate = 0.25, MaxSeconds = 2 * 3600, MinSeconds = 60 },
	AutoPlacePets = false, -- true: frisch geschlüpfte Pets direkt ins Gehege setzen, wenn Platz ist
	AnnounceFromSize = "Mega", -- auch ab dieser Grösse
	AnnounceFromRarity = "Legendary", -- ab hier Server-weite Chat-/Banner-Meldung
}
