return {
	TASTE = Enum.KeyCode.B, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn der Elementvogel einschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/weltenbogen.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Zauberwald); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der Bogen wächst in deiner Hand: ab hier bleiben die Gegner stehen
	EINSCHLAG = 13.3, -- der Vogel schlägt ein, hier gibt es Schaden
	DAUER = 19.0, -- Länge der Animation
	ZEITLUPEN = { { 4.63, 0.7, 0.35 }, { 13.34, 0.8, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
