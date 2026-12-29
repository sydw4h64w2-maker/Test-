return {
	TASTE = Enum.KeyCode.N, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn das große Schwert einschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/himmelsspalter.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Sturmmeer mit Basaltinseln); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- du greifst das Schwert: ab hier bleiben die Gegner stehen
	EINSCHLAG = 14.2, -- das große Schwert schlägt ein, hier gibt es Schaden
	DAUER = 19.0, -- Länge der Animation
	ZEITLUPEN = { { 2.0, 0.9, 0.4 }, { 7.74, 0.9, 0.28 }, { 14.24, 0.8, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
