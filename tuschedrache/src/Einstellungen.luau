return {
	TASTE = Enum.KeyCode.L, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn der Drache einschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/tuschedrache.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (weißes Blatt mit Tuschelandschaft); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.2, -- der Tropfen fällt: ab hier bleiben die Gegner stehen
	EINSCHLAG = 14.0, -- der Drache schlägt ein, hier gibt es Schaden
	DAUER = 19.4, -- Länge der Animation
	ZEITLUPEN = { { 10.30, 1.0, 0.22 }, { 14.03, 0.9, 0.3 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
