# Mondschnitter

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Nacht über einem Spiegelsee, ein roter Riesenmond steht hinter einem Tor. Du gehst in die Ziehhaltung, der Daumen drückt das Schwert auf.
2. Hinter dir steigt ein **gigantischer Geister-Samurai** mit Dämonenmaske aus dem Wasser. Seine Augen flammen auf, hinter ihm dreht sich ein Flammenrad.
3. Ihr zieht gleichzeitig: ein einziger Schnitt teilt den See.
4. Stille. Dann gleitet **der Mond in zwei Hälften auseinander**, das Tor rutscht mit ab.
5. Du steckst das Schwert ein. Beim Klick wird alles aus hundert Richtungen zerschnitten und zerfällt zu Kirschblüten.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Mondschnitter.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **H** (Controller: R1, Handy: Knopf „Schnitt“).

**Eigener Ton:** `sound/mondschnitter.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation den Spiegelsee mit Bergen, Tor, Kirschbäumen und Laternen und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, dann ohne Spiegelung. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Einfrieren und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Kimono und Strohhut im Video gehören nur zur Vorschau.

Alle drei Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow und ffmpeg.
