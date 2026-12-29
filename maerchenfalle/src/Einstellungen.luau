return {
	TASTE = Enum.KeyCode.R, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn das Buch zuknallt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/maerchenfalle.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (alte Bibliothek); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der Zauberstab berührt das Buch: ab hier bleiben die Gegner stehen
	EINSCHLAG = 11.6, -- das Buch knallt zu, hier gibt es Schaden
	DAUER = 17.5, -- Länge der Animation
	ZEITLUPEN = { { 3.42, 0.7, 0.40 }, { 5.98, 0.5, 0.45 }, { 11.42, 0.5, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
