# Vulkanhammer

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Tief im Krater eines Vulkans liegt eine alte Zwergenschmiede: Lavasee, Zahnräder, Kessel an Ketten. Du bist der Schmied mit Hörnerhelm, rotem Bart und **Runenhammer**.
2. Der Hammer kracht auf den Boden, die Gegner erstarren, und leuchtende Runen laufen auf sie zu.
3. Ein gewaltiger **Amboss** bricht unter ihnen hervor, an den Wänden stürzt die Lava herab.
4. Was aussah wie ein Felsen, öffnet die Augen: Der **Schmiedetitan** steigt aus der Lava und macht dir jede Bewegung nach.
5. Zwei Schläge, und die Gegner sind glühendes Eisen.
6. Der Titan hält dir die Hand hin und wirft dich durch den Krater nach draußen.
7. Über dem ausbrechenden Vulkan wächst dein Hammer im Blitzlicht zur **Riesengröße**. Dann stürzt du wie ein Komet zurück in den Schlund.
8. Der Einschlag, danach ein Eimer Wasser: Aus dem Dampf kommen fünf eiserne **Gartenzwerge** mit den Kronen der Gegner, und sie sind wütend.
9. Faust an Faust mit dem Titanen, dann das Schlussbild.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Vulkanhammer.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **U** (Handy: Knopf „Hammer“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/vulkanhammer.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die Schmiede und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Amboss, Titan, Hammer und Zwerge erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Lederschürze, Schulterplatten und Stiefel im Video gehören nur zur Vorschau, Helm, Bart und Hammer sind in der Fähigkeit enthalten.

Alle fünfzehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
