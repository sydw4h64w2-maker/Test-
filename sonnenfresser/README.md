# Sonnenfresser

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Du rammst die Faust in den Boden, goldene Risse laufen los.
2. Ein Drache aus Jade und Gold bricht aus der Erde, windet sich um dich und brüllt.
3. Er steigt auf, umkreist die Sonne und **verschlingt sie**. Sofort ist Nacht: Sonnenfinsternis, Polarlicht, Sterne. Die Sonne glüht in seinem Bauch weiter.
4. Er stürzt sich auf die Gegner, alles erstarrt zu Kristall.
5. Du schnippst mit den Fingern. Alles zerspringt, die Sonne ist wieder frei.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Sonnenfresser.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **G** (Controller: X, Handy: Knopf „Drache“).

**Eigener Ton:** `sound/sonnenfresser.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation eine eigene Bühne mit Abendhimmel, Bergen, Säulen und verzierter Arena. Mit `false` läuft alles in deiner eigenen Map. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Einfrieren und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Das Kampfgewand im Video gehört nur zur Vorschau.

Beide Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow und ffmpeg.
