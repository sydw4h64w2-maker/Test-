# Himmelsspalter

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Sturm über einem schwarzen Meer. Auf einem Basaltfelsen steckt ein **Runenschwert**, du greifst zu und der Regen bleibt in der Luft stehen.
2. Neun Runen zünden nacheinander, du reißt das Schwert aus dem Fels und ein **Blitz schlägt in die Klinge**. Sie zerspringt in fünf schwebende Teile um einen Kern aus Licht.
3. Die Lichtklinge wächst und wächst, bis sie **durch die Wolkendecke stößt** und über ihr im Mondlicht steht.
4. In Zeitlupe schlägst du zu. Ein Schnitt, alles schwarz-weiß, Stille.
5. Dann **reißt der Himmel auf** und das Meer teilt sich. Hinter den Wolken liegt ein goldener Sternenhimmel.
6. Drei Runenkreise drehen sich ein, 40 Schwerter aus Licht regnen herab, zuletzt eines so groß wie ein Berg. Die Wasserwände schlagen zusammen.
7. Stille See, Sonnenaufgang. Du steckst das Schwert zurück in den Fels.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Himmelsspalter.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **N** (Controller: R2, Handy: Knopf „Schwert“).

**Eigener Ton:** `sound/himmelsspalter.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation das Sturmmeer und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Haare und Rüstung im Video gehören nur zur Vorschau.

Alle sieben Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
