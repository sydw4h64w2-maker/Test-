--!strict
-- Hier kannst du alles anpassen, ohne den Rest anzufassen.
return {
	TASTE = Enum.KeyCode.G, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 90, -- Schaden in der Mitte, wenn der Kristall zerspringt
	RADIUS = 40, -- so weit werden Gegner eingefroren (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/sonnenfresser.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Abendhimmel, Berge, Arena); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	-- Zeitplan: bitte nur ändern, wenn du auch die Animation anpasst
	BISS = 8.0, -- der Drache verschlingt die Sonne
	ERSTARREN = 12.1, -- Gegner frieren ein
	EINSCHLAG = 14.3, -- alles zerspringt, hier gibt es Schaden
	DAUER = 17.4, -- Länge der Animation
	-- Zeitlupen: { ab wann, wie viele echte Sekunden, Tempo }
	ZEITLUPEN = { { 7.8, 1.0, 0.3 }, { 14.36, 1.5, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir taucht der Drache ein (Studs)
}
