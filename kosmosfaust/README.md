# Kosmosfaust (Roblox-Fähigkeit mit Cutscene)

1. In Roblox Studio ein Baseplate-Projekt öffnen.
2. Im Explorer Rechtsklick auf `ReplicatedStorage` → aus Datei einfügen → `Kosmosfaust.rbxmx`.
   Eine ältere Version des Ordners `Kosmosfaust` vorher löschen.
3. Play drücken, ein paar Sekunden warten (Modelle und Texturen werden gebaut), dann **F** (Handy: Knopf „Faust“, Controller: Y).

Ablauf: Galaxie-Portal öffnet sich → Riesenhand greift drei Planeten einzeln und rammt sie zusammen → zerquetscht den Klumpen
zum Schwarzen Loch → ballt die Faust → Schlag, der die Gegner trifft (knapp 19 Sekunden).

Werte wie Taste, Schaden, Abklingzeit und Test-Gegner stehen im Modul `Einstellungen`.

Vor dem Veröffentlichen: `TEST_GEGNER = false` setzen und in Studio unter
Experience Settings → Security **Allow Mesh / Image APIs** einschalten, sonst fehlen die Modelle.

`vorschau.mp4` ist außerhalb von Roblox gerendert; Licht und Himmel sehen in Studio etwas anders aus.
Neu bauen: `python3 tools/modelle.py` (Modelle/Texturen, braucht numpy, scipy, scikit-image, pillow), dann `python3 tools/bauen.py`.
