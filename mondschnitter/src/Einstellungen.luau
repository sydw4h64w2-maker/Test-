--!strict
-- Hier kannst du alles anpassen, ohne den Rest anzufassen.
return {
	TASTE = Enum.KeyCode.H, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 90, -- Schaden in der Mitte, wenn das Schwert in die Scheide klickt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/mondschnitter.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Spiegelsee, Berge, Tor, Kirschbäume); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	-- Zeitplan: bitte nur ändern, wenn du auch die Animation anpasst
	ERSTARREN = 9.0, -- der große Schnitt, Gegner bleiben stehen
	EINSCHLAG = 12.92, -- das Schwert klickt in die Scheide, hier gibt es Schaden
	DAUER = 17.0, -- Länge der Animation
	-- Zeitlupen: { ab wann, wie viele echte Sekunden, Tempo }
	ZEITLUPEN = { { 8.97, 1.3, 0.3 }, { 9.97, 1.9, 0.5 }, { 12.94, 1.5, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
