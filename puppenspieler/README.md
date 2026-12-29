# Puppenspieler

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Dunkles Theater, ein einzelner Scheinwerfer. Du **schnippst mit den Fingern**, die Rampenlichter gehen reihum an.
2. Der rote Samtvorhang reißt auf und eine ganze **Welt aus Papier** klappt hoch: Wellen, Tannen, Schloss, Mond und Sterne an Schnüren.
3. Leuchtende Fäden schießen von oben herab und reißen deine Gegner hoch. Die Kamera folgt den Fäden bis zu zwei riesigen Handschuhen. Im Dunkeln gehen **zwei Augen und ein Grinsen** an.
4. Spot an: der **Harlekin**, ein Riese mit vier Armen. Er lässt deine Gegner als Marionetten zur Zirkusmusik tanzen, und du tanzt die Bewegungen vor.
5. Mit einer riesigen Schere **schneidet er alle Fäden durch**. Die Gegner fallen, die Bühne hebt sich, und man sieht: Alles stand in einem **Aufklappbuch**. Du klatschst, er schlägt es zu. „ENDE“.
6. Das Buch schrumpft in deine Hand, ihr verbeugt euch gemeinsam. Licht aus. Nur die Augen und das Grinsen bleiben.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Puppenspieler.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **K** (Controller: L1, Handy: Knopf „Puppe“).

**Eigener Ton:** `sound/puppenspieler.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation das Theater und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Frack und Zylinder im Video gehören nur zur Vorschau.

Alle fünf Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
