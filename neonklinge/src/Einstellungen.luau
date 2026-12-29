return {
	TASTE = Enum.KeyCode.V, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn die Maske zuschnappt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/neonklinge.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Neonstadt); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- Hand am Griff: ab hier bleiben die Gegner stehen
	EINSCHLAG = 13.3, -- die Maske schnappt zu, hier gibt es Schaden
	DAUER = 19.0, -- Länge der Animation
	ZEITLUPEN = { { 6.72, 0.8, 0.40 }, { 7.36, 0.6, 0.40 }, { 13.34, 0.8, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
