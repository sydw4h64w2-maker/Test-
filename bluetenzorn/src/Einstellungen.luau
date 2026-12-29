return {
	TASTE = Enum.KeyCode.E, -- Taste, die den Angriff startet
	ABKLINGZEIT = 28, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 100, -- Schaden in der Mitte, wenn der Sonnenstrahl einschlägt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/bluetenzorn.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Blumenwiese mit Gärtnerhaus); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- die Ranken packen zu: ab hier hängen die Gegner fest
	EINSCHLAG = 9.7, -- der Sonnenstrahl trifft, hier gibt es Schaden
	DAUER = 18.0, -- Länge der Animation
	ZEITLUPEN = { { 6.22, 0.4, 0.40 }, { 8.94, 0.4, 0.40 }, { 9.56, 1.2, 0.40 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
