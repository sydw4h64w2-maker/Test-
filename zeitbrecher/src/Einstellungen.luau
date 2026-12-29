return {
	TASTE = Enum.KeyCode.J, -- Taste, die den Angriff startet
	ABKLINGZEIT = 25, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 90, -- Schaden in der Mitte, wenn alle zwölf Zeiger einschlagen
	RADIUS = 45, -- so weit werden Gegner getroffen (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs werden getroffen
	SOUND_ID = "", -- eigener Soundtrack: sound/zeitbrecher.mp3 bei Roblox hochladen, dann "rbxassetid://NUMMER" eintragen
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	BUEHNE = true, -- eigene Kulisse in der Cutscene (schwebende Uhr über den Wolken); false = deine Map bleibt sichtbar
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	ERSTARREN = 2.55, -- die Taschenuhr klickt: ab hier steht die Zeit, Gegner bleiben stehen
	EINSCHLAG = 12.92, -- alle zwölf Zeiger schlagen gleichzeitig ein, hier gibt es Schaden
	DAUER = 17.8, -- Länge der Animation
	ZEITLUPEN = { { 8.97, 0.9, 0.35 }, { 12.95, 1.4, 0.3 } },
	ENTFERNUNG = 62, -- so weit vor dir liegt die Mitte des Angriffs (Studs)
}
