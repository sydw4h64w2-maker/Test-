return {
	TASTE = Enum.KeyCode.K, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 90, -- Schaden in der Mitte, wenn das Buch zuschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/puppenspieler.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Theater mit Vorhang); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.25, -- Fingerschnippen: ab hier bleiben die Gegner stehen
	EINSCHLAG = 14.0, -- das Buch schlägt zu, hier gibt es Schaden
	DAUER = 18.9, -- Länge der Animation
	ZEITLUPEN = { { 12.43, 1.0, 0.2 }, { 14.02, 1.0, 0.3 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
