return {
	TASTE = Enum.KeyCode.T, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn die Rakete explodiert
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/mitternachtsfeuer.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (verschneite Altstadt an Silvester); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- die Lanze trifft den Boden: ab hier bleiben die Gegner stehen
	EINSCHLAG = 10.6, -- die Lanze durchbohrt die Rakete, hier gibt es Schaden
	DAUER = 18.2, -- Länge der Animation
	ZEITLUPEN = { { 5.90, 0.6, 0.40 }, { 9.92, 0.8, 0.40 }, { 10.66, 1.0, 0.45 }, { 13.60, 0.6, 0.50 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
