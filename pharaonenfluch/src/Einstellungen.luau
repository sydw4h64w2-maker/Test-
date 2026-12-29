return {
	TASTE = Enum.KeyCode.P, -- Taste, die den Angriff startet
	ABKLINGZEIT = 28, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 100, -- Schaden in der Mitte, wenn die Sonne einschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/pharaonenfluch.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Wüste mit Sphinx und Tempelallee); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der Stab trifft den Sand: ab hier bleiben die Gegner stehen
	EINSCHLAG = 10.4, -- die neue Sonne schlägt ein, hier gibt es Schaden
	DAUER = 17.8, -- Länge der Animation
	ZEITLUPEN = { { 3.45, 0.55, 0.45 }, { 6.98, 0.4, 0.5 }, { 9.16, 0.5, 0.35 }, { 10.42, 0.6, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
