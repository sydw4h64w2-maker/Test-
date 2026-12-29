return {
	TASTE = Enum.KeyCode.M, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn der Joker klatscht
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/jokerspiel.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Theatersaal); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- Fingerschnippen: ab hier bleiben die Gegner stehen
	EINSCHLAG = 13.3, -- der Joker klatscht, hier gibt es Schaden
	DAUER = 19.6, -- Länge der Animation
	ZEITLUPEN = { { 4.3, 0.5, 0.40 }, { 7.62, 0.7, 0.40 }, { 8.62, 0.5, 0.24 }, { 11.84, 0.8, 0.40 }, { 13.32, 0.9, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
