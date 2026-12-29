# Zeitbrecher

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Schwebende Uhrenstadt zur blauen Stunde, am Himmel eine riesige Uhr. Du öffnest deine Taschenuhr und drückst die Krone: **Klick, die Zeit steht still**, alles wird grau.
2. Hinter dir setzt sich aus hunderten Zahnrädern **Chronos** zusammen, ein mechanischer Titan mit Porzellangesicht. Seine Augen gehen an.
3. Er reißt der Himmelsuhr den **Stundenzeiger** ab und schleudert ihn als Speer. Die Explosion friert mitten in der Luft ein, die Kamera fliegt herum. Sie stammt aus einer echten Strömungssimulation und besteht aus 3D-Modellen im Anime-Look.
4. Dann **läuft alles rückwärts** und passiert noch einmal, und wieder zurück.
5. Zwölf Zeiger, zwölf Schläge: Die Wirklichkeit bekommt Sprünge und **zerspringt wie Glas**, dahinter ist Morgen. Du klappst die Uhr zu, Chronos zerfällt zu goldenem Sand.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Zeitbrecher.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **J** (Controller: B, Handy: Knopf „Zeit“).

**Eigener Ton:** `sound/zeitbrecher.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die schwebende Uhrenstadt mit Plattform, Säulen und Inseln und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Einfrieren und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Mantel und Zylinder im Video gehören nur zur Vorschau.

Alle vier Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**.

## Selbst bauen
`python3 tools/explosion.py sim.npz` rechnet die Explosion, `python3 tools/explosion_netz.py sim.npz` macht 3D-Modelle daraus. `python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, numba, fast-simplification und ffmpeg.
