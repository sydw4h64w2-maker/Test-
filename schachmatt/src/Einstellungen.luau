return {
	TASTE = Enum.KeyCode.Z, -- Taste, die den Angriff startet
	ABKLINGZEIT = 28, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 100, -- Schaden in der Mitte, wenn der König fällt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/schachmatt.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (fliegendes Schachbrett über den Wolken); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- das Schwert trifft das Brett: ab hier sind die Gegner Schachfiguren
	EINSCHLAG = 10.4, -- der Schwerthieb fällt den schwarzen König, hier gibt es Schaden
	DAUER = 18.0, -- Länge der Animation
	ZEITLUPEN = { { 4.08, 0.4, 0.40 }, { 6.48, 0.4, 0.40 }, { 10.14, 1.2, 0.40 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
