# Zuckerschock

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Flug über ein **Zuckerland** mit Schokosee, Cupcake-Bergen und Regenbogen. Du bist der Konditor und trägst einen magischen **Lolli-Stab**.
2. Der Lolli trifft den Riesenkeks: Eine Spirale dreht sich über den Boden, hypnotisiert die Gegner und klebt sie in Karamell fest.
3. Ein riesiger **Gummibär** fällt vom Himmel und verschluckt alle. Man sieht sie in seinem durchsichtigen Bauch treiben.
4. Du springst auf seinen Kopf. Er hüpft über Marshmallows, macht einen Salto durch drei fliegende Donuts und landet auf einer Wolke, hinter ihm ein Regenbogen.
5. Dort pustet er eine riesige **Kaugummiblase** auf, mit den Gegnern darin.
6. Dein Lolli wächst und schmettert die Blase zurück auf den Keks.
7. Sie platzt, und eine **fünfstöckige Torte** ploppt Etage für Etage heraus, zuletzt fällt die Kirsche darauf.
8. Die Gegner tanzen als Lebkuchenmänner mit Krone auf der Torte.
9. Dann will der Gummibär kuscheln und drückt dich aus Versehen in seinen Bauch.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Zuckerschock.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **I** (Handy: Knopf „Lolli“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/zuckerschock.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation das Zuckerland und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Gummibär, Marshmallows, Donuts, Kaugummiblase und Torte erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Kochjacke, Schürze und Schuhe im Video gehören nur zur Vorschau, Konditormütze, Halstuch und Lolli sind in der Fähigkeit enthalten.

Alle achtzehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**, Frostfuchs auf **O**, Zuckerschock auf **I**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
