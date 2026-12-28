# Kosmosfaust (Roblox-Fähigkeit mit Cutscene)

1. In Roblox Studio ein Baseplate-Projekt öffnen.
2. Im Explorer Rechtsklick auf `ReplicatedStorage` → aus Datei einfügen → `Kosmosfaust.rbxmx`.
   Eine ältere Version des Ordners `Kosmosfaust` vorher löschen.
3. Play drücken, ein paar Sekunden warten (Modelle und Texturen werden gebaut), dann **F** (Handy: Knopf „Faust“, Controller: Y).

Ablauf: Galaxie-Portal öffnet sich → Riesenhand greift drei Planeten einzeln und rammt sie zusammen → zerquetscht den Klumpen
zum Schwarzen Loch → ballt die Faust → Schlag: Der Boden bricht auf, dann kommt die Explosion (rund 20 Sekunden).
Ist das Fenster höher als breit (Handy hochkant), passt sich die Kamera an.

**Soundtrack:** `sound/kosmosfaust.mp3` in Studio bei Roblox hochladen (Asset Manager → Audio), die Nummer kopieren und in
`Einstellungen` als `SOUND_ID = "rbxassetid://NUMMER"` eintragen. Ohne Nummer laufen einfache Standardtöne.

Werte wie Taste, Schaden, Abklingzeit und Test-Gegner stehen im Modul `Einstellungen`.

Vor dem Veröffentlichen: `TEST_GEGNER = false` setzen und in Studio unter
Experience Settings → Security **Allow Mesh / Image APIs** einschalten, sonst fehlen die Modelle.

`vorschau.mp4` (quer) und `vorschau_tiktok.mp4` (hochkant) sind außerhalb von Roblox gerendert; Licht und Himmel sehen in Studio etwas anders aus.
Neu bauen: `python3 tools/modelle.py` (Modelle/Texturen, braucht numpy, scipy, scikit-image, pillow), Ton: `python3 tools/sound.py`,
dann `python3 tools/bauen.py`.
