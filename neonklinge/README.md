# Neonklinge

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Regennacht in einer Neonstadt mit Hochhäusern, Leuchtschildern, Fluggleitern und zwei Koi-Fischen aus Licht. Du greifst zum Schwert, der Regen bleibt in der Luft stehen.
2. Aus dem Griff wächst eine **Energie-Katana**: Glied für Glied fliegen Würfel heran und rasten ein.
3. **Digitalblick**: Die Stadt geht aus, nur noch Drahtgitter und Zielkreuze sind zu sehen.
4. Spurt von Hauswand zu Hauswand und den höchsten Turm hinauf, mit Lichtspur und Doppelgängern. Vor dem Mond holst du aus.
5. **Ein Hieb schneidet den Wolkenkratzer durch.** Du kniest unten, hinter dir rutscht die obere Hälfte langsam ab.
6. Der Turm zerfällt in Würfel, und daraus baut sich eine riesige **Oni-Maske** zusammen. Sie saugt der Stadt den Strom ab, brüllt und stürzt sich mit offenem Maul auf die Gegner.
7. Der Einschlag schlägt aus wie ein Equalizer, danach fällt der Strom aus. Über der dunklen Stadt stehen Mond und Sterne.
8. Du steckst die Klinge weg. **Klick.** Erst jetzt zerspringen die Gegner in Pixel, und die Stadt geht wieder an.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Neonklinge.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **V** (Controller: Steuerkreuz runter, Handy: Knopf „Neon“).

**Eigener Ton:** `sound/neonklinge.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die Neonstadt und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, nur der Turm erscheint. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Haare und Kleidung im Video gehören nur zur Vorschau.

Alle neun Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
