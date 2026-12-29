# Totengericht

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Wüstennacht: eine Prachtstraße mit Säulen, Sphinxen, Obelisken und Feuerschalen führt zur großen Pyramide. Du bist der Pharao mit Kopftuch und goldenem **Zepter**.
2. Das Zepter schlägt auf den Stein. Ein Siegel leuchtet auf, alle Feuer werden türkis, die Gegner erstarren, und ein Schwarm **Skarabäen** steigt um dich in den Himmel.
3. Aus dem Sand erhebt sich **Anubis**, seine Augen gehen an.
4. Er wiegt die Gegner auf seiner goldenen **Waage** gegen die Feder der Wahrheit. Sie sind zu schwer, die Schale kracht herunter.
5. Du hebst das Zepter: Die **Pyramide** reißt sich los, fliegt über die Gegner und dreht sich auf den Kopf. Ihre Stufen drehen sich gegeneinander, am Himmel öffnet sich das **Auge des Horus**.
6. Ein Lichtstrahl hält die Gegner fest, dann schlägt die Pyramide mit der Spitze voran ein und bohrt sich in den Sand.
7. Die Gegner stehen als goldene **Sarkophage** da. Ein Tippen mit dem Zepter, und sie zerfallen zu Sand.
8. Die Sonne geht auf, Anubis verneigt sich und versinkt, und ein goldener Skarabäus landet auf deiner Hand.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Totengericht.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **X** (Controller: Steuerkreuz rechts, Handy: Knopf „Anubis“).

**Eigener Ton:** `sound/totengericht.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation den Wüstentempel und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Anubis, Waage und Pyramide erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Schurz, Umhang und Schmuck im Video gehören nur zur Vorschau, Kopftuch und Zepter sind in der Fähigkeit enthalten.

Alle elf Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
