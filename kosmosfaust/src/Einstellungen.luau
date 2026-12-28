--!strict
-- Hier kannst du alles anpassen, ohne den Rest anzufassen.
return {
	TASTE = Enum.KeyCode.F, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 80, -- Schaden in der Mitte des Einschlags
	RADIUS = 38, -- Reichweite des Einschlags (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs bekommen Schaden
	SOUND_ID = "", -- eigener Soundtrack: sound/kosmosfaust.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	-- Zeitplan: bitte nur ändern, wenn du auch die Animation anpasst
	AUFPRALL = 12.12, -- die Faust berührt den Boden
	EINSCHLAG = 12.5, -- die Explosion, hier gibt es Schaden
	DAUER = 17.0, -- Länge der Animation
	-- Zeitlupen: { ab wann, wie viele echte Sekunden, Tempo }
	ZEITLUPEN = { { 9.97, 1.6, 0.25 }, { 12.1, 1.3, 0.22 }, { 12.7, 1.2, 0.4 } },
	ENTFERNUNG = 62, -- so weit vor dir schlägt sie ein (Studs)
}
