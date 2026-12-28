--!strict
-- Hier kannst du alles anpassen, ohne den Rest anzufassen.
return {
	TASTE = Enum.KeyCode.F, -- Taste, die den Angriff startet
	ABKLINGZEIT = 20, -- Sekunden bis zum nächsten Einsatz
	SCHADEN = 80, -- Schaden in der Mitte des Einschlags
	RADIUS = 38, -- Reichweite des Einschlags (Studs)
	SPIELER_TREFFEN = true, -- false = nur NPCs bekommen Schaden
	KAMERA = true, -- false = Angriff ohne Kamerafahrt
	TEST_GEGNER = true, -- stellt Test-Gegner auf; im fertigen Spiel auf false

	-- Zeitplan: bitte nur ändern, wenn du auch die Animation anpasst
	EINSCHLAG = 10.1, -- Sekunde, in der die Faust trifft
	DAUER = 14.6, -- Gesamtlänge
	ENTFERNUNG = 62, -- so weit vor dir schlägt sie ein (Studs)
}
