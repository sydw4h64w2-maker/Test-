return {
	TASTE = Enum.KeyCode.Zero, -- Taste, die den Angriff startet (die 0)
	ABKLINGZEIT = 28, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 100, -- Schaden in der Mitte, wenn alle Gegner in den Boden krachen
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/kettensturm.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (verschneites Hochgebirge); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- die Kette fliegt los: ab hier hängen die Gegner fest
	EINSCHLAG = 9.7, -- alle krachen in den Boden, hier gibt es Schaden
	DAUER = 18.4, -- Länge der Animation
	ZEITLUPEN = { { 3.40, 0.45, 0.35 }, { 7.50, 0.5, 0.40 }, { 9.66, 1.2, 0.40 }, { 13.05, 0.65, 0.42 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
