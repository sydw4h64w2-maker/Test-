return {
	TASTE = Enum.KeyCode.C, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 95, -- Schaden in der Mitte, wenn der Hai zuschnappt
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/tiefenzorn.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Tempel im Meer, wird geflutet); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der Dreizack trifft den Boden: ab hier bleiben die Gegner stehen
	EINSCHLAG = 11.5, -- der Hai schnappt zu, hier gibt es Schaden
	DAUER = 17.9, -- Länge der Animation
	ZEITLUPEN = { { 3.80, 0.7, 0.40 }, { 7.36, 0.5, 0.45 }, { 11.16, 0.7, 0.32 }, { 12.20, 1.2, 0.36 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
