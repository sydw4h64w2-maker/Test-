return {
	TASTE = Enum.KeyCode.X, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn die Pyramide einschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/totengericht.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Wüstentempel); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der Stab trifft den Boden: ab hier bleiben die Gegner stehen
	EINSCHLAG = 12.4, -- die Pyramide schlägt ein, hier gibt es Schaden
	DAUER = 18.6, -- Länge der Animation
	ZEITLUPEN = { { 4.55, 0.5, 0.40 }, { 6.92, 0.7, 0.36 }, { 10.02, 0.6, 0.40 }, { 12.42, 0.9, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
