return {
	TASTE = Enum.KeyCode.I, -- Taste, die den Angriff startet
	ABKLINGZEIT = 28, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 100, -- Schaden in der Mitte, wenn die Kaugummiblase platzt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/zuckerschock.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Zuckerland mit Schokosee); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der Lolli trifft den Keks: ab hier kleben die Gegner fest
	EINSCHLAG = 10.4, -- die Kaugummiblase schlägt ein, hier gibt es Schaden
	DAUER = 18.0, -- Länge der Animation
	ZEITLUPEN = { { 3.34, 0.5, 0.45 }, { 6.75, 0.5, 0.5 }, { 9.12, 0.5, 0.35 }, { 10.42, 0.6, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
