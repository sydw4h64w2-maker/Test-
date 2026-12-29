# Höllenexpress

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Kamerafahrt in eine **Westernstadt** vor einer riesigen Abendsonne. Du bist der Sheriff.
2. Dein leuchtendes **Lasso** kreist, fliegt los und schnürt alle Gegner zu einem Bündel zusammen.
3. Glühende Geisterschienen verlegen sich selbst bis zum Horizont. Aus der Sonne rast der **Höllenexpress**, eine Dampflok mit gehörntem Totenschädel, und lädt das Bündel auf seinen Kuhfänger.
4. Du ziehst dich am Seil auf das Dach. Der Zug fährt in einer Spirale in den Himmel und an der Sonne vorbei.
5. Auf dem Führerhaus wirbelst du den **Revolver** und schießt. Die Kamera folgt der Kugel bis zum Weichensignal, das von Grün auf Rot springt.
6. Die Strecke kippt senkrecht nach unten, der Zug schlägt in der Stadt ein. Du stehst davor, tippst an den Hut und drehst dich nicht um.
7. Fünf **Steckbriefe** knallen an die Wand und werden mit „GEFASST“ abgestempelt, die Belohnung reicht von 5 $ bis „geschenkt“.
8. Zum Schluss fordert dich ein **Steppenläufer** mit Hut zum Duell. Du ziehst schneller, aber aus dem Lauf kommt nur eine Fahne mit „PENG!“. Er fällt trotzdem dramatisch um.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Hoellenexpress.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **Y** (Handy: Knopf „Lasso“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/hoellenexpress.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die Westernstadt und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Schienen, Zug, Steckbriefe und Steppenläufer erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Weste, Gürtel und Stiefel im Video gehören nur zur Vorschau, Hut, Halstuch, Lasso und Revolver sind in der Fähigkeit enthalten.

Alle neunzehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**, Frostfuchs auf **O**, Zuckerschock auf **I**, Höllenexpress auf **Y**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
