# Weltenbogen

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Eine Lichtung im Zauberwald. Du hebst die Hand, die Blätter bleiben in der Luft stehen und ein **lebender Kristallbogen** wächst dir Stück für Stück aus der Faust.
2. Du legst einen Pfeil aus Licht auf und spannst. Zeitlupe, Schuss, und zwischen den Bäumen öffnet sich ein **Rankentor**.
3. Die Kamera fliegt mit dem Pfeil **durch vier Welten**: ein Lavatal mit Vulkan, eine Tiefsee mit Wal, eine Kristallhöhle, die beim Durchfliegen wächst, und eine Wüste, in der ein Sandwurm aus dem Boden bricht. In jeder Welt nimmt der Pfeil ein Element mit.
4. Zurück im Wald ist es still. Dann geht über den Gegnern das Tor am Himmel auf und der Pfeil kommt als **Elementvogel** zurück.
5. Er zieht eine Schleife über dir und stürzt sich auf die Gegner: Feuer, Wasser, Eis und Sonne schlagen auf einmal ein.
6. An der Stelle schießt ein **Weltenbaum** in den Himmel und blüht rosa auf. Die Gegner werden zu Blütenblättern.
7. Der Bogen zerfällt, eine einzelne Blüte landet in deiner Hand, ein Wirbel aus Blüten schließt das Bild.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Weltenbogen.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **B** (Controller: Steuerkreuz hoch, Handy: Knopf „Bogen“).

**Eigener Ton:** `sound/weltenbogen.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation den Zauberwald und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Haare und Kleidung im Video gehören nur zur Vorschau.

Alle acht Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
