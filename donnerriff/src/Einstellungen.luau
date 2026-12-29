return {
	TASTE = Enum.KeyCode.Q, -- Taste, die den Angriff startet
	ABKLINGZEIT = 28, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 100, -- Schaden in der Mitte, wenn die Gitarre einschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/donnerriff.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Stadion bei Nacht mit Bühne und Publikum); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der erste Akkord: ab hier hängen die Gegner fest
	EINSCHLAG = 10.4, -- die Riesengitarre schlägt ein, hier gibt es Schaden
	DAUER = 18.0, -- Länge der Animation
	ZEITLUPEN = { { 5.28, 0.4, 0.40 }, { 8.48, 0.4, 0.40 }, { 10.14, 1.2, 0.40 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
