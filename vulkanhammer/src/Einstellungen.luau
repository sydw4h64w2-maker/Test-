return {
	TASTE = Enum.KeyCode.U, -- Taste, die den Angriff startet
	ABKLINGZEIT = 28, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 100, -- Schaden in der Mitte, wenn der Riesenhammer trifft
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/vulkanhammer.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (Schmiede im Vulkan); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 1.9, -- der Hammer trifft den Boden: ab hier bleiben die Gegner stehen
	EINSCHLAG = 11.5, -- der Riesenhammer schlägt ein, hier gibt es Schaden
	DAUER = 17.4, -- Länge der Animation
	ZEITLUPEN = { { 2.95, 0.6, 0.40 }, { 6.01, 0.35, 0.45 }, { 9.66, 0.7, 0.50 }, { 11.32, 0.5, 0.35 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
