# Kosmosfaust (Roblox-Fähigkeit mit Cutscene)

1. In Roblox Studio ein Baseplate-Projekt öffnen.
2. Im Explorer Rechtsklick auf `ReplicatedStorage` → aus Datei einfügen → `Kosmosfaust.rbxmx`.
3. Play drücken, kurz stehen bleiben, dann **F** (Handy: Knopf „Faust“, Controller: Y).

Werte wie Taste, Schaden, Abklingzeit und Test-Gegner stehen im Modul `Einstellungen`.
Vor dem Veröffentlichen dort `TEST_GEGNER = false` setzen.

`vorschau.mp4` ist außerhalb von Roblox gerendert; Licht und Himmel sehen in Studio etwas anders aus.
Nach Änderungen in `src/` baut `python3 tools/bauen.py` die `.rbxmx` neu.
