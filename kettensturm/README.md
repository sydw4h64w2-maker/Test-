# Kettensturm

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Morgensonne im **verschneiten Hochgebirge**. Die Kamera rast im Tiefflug den Berghang hinab, an den Gegnern vorbei bis zu dir.
2. Du lässt eine glühende **Enterhaken-Kette** kreisen und wirfst sie. Die Kamera reitet auf dem Haken mit, die Kette wickelt sich um alle Gegner.
3. Du reißt dich an der Kette heran: **fünf Treffer** im Nahkampf, die Kamera fegt einmal um den ganzen Kampf herum.
4. **Felsnadeln** brechen aus dem Boden. Du läufst senkrecht an einer hoch, schwingst dich an der Kette um die nächste und wirbelst mit doppeltem Salto in den Himmel.
5. Luft-Combo: Fünf Treffer spannen die Kette zu einem **Stern**. Dann Hammerwurf, Sturzflug, Einschlag mit Krater.
6. Stille. Der Berg bricht, eine riesige **Lawine** kommt. Du trittst eine Steinplatte hoch und **surfst** darauf vor ihr her: großer Sprung, Slalom durch den Wald.
7. Im letzten Moment schwingst du dich auf eine Felsnadel, unter dir rauscht die Lawine vorbei. Unten schauen von den Gegnern nur noch die zappelnden Beine heraus.

Neu gegenüber den anderen Fähigkeiten: echte **Materialien** (Fels, Schnee, Eisen, Stoff mit Relief, Rauheit und Metallglanz, in Roblox als SurfaceAppearance), ein **Umhang**, der sich wie Stoff im Wind bewegt, Tiefenschärfe und deutlich mehr Bewegung in Figur und Kamera.

Alle Videos sind in 4K mit Ton, jeweils quer (3840 × 2160) und hochkant (2160 × 3840):

- **Film-Version:** `vorschau.mp4` und `vorschau_tiktok.mp4`, mit Bewegungsunschärfe und Kostümen.
- **Roblox-Version:** `roblox.mp4` und `roblox_tiktok.mp4`, so nah wie möglich an dem, was man im Spiel sieht: normaler Avatar, schlichte Test-Gegner, keine Bewegungsunschärfe.

Beide sind mit einem Nachbau außerhalb von Roblox gerendert und keine Aufnahmen aus Studio. Licht, Schatten und Leuchten können dort etwas anders aussehen. Bewegungsunschärfe kann Roblox nicht.

## Einbauen
1. `Kettensturm.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Für das beste Licht im Explorer bei **Lighting** den *LightingStyle* auf **Realistic** stellen.
4. Play drücken, kurz warten (die Materialien werden berechnet), dann die **0** über den Buchstaben (Handy: Knopf „Kette“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/kettensturm.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation das Hochgebirge und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Kette, Umhang, Felsnadeln, Krater, Steinplatte und Lawine erscheinen trotzdem. Die Flucht vor der Lawine führt dann etwa 400 Studs geradeaus nach hinten, dafür sollte die Map flach und frei sein. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Ledermantel, Fellkragen und Stirnband im Video gehören nur zur Vorschau, Kette, Haken und Umhang sind in der Fähigkeit enthalten.

Alle dreiundzwanzig Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**, Frostfuchs auf **O**, Zuckerschock auf **I**, Höllenexpress auf **Y**, Schachmatt auf **Z**, Donnerriff auf **Q**, Blütenzorn auf **E**, Kettensturm auf **0**. Damit sind alle Buchstaben außer den Lauftasten W, A, S und D belegt.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, scikit-learn, Pillow, mapbox_earcut und ffmpeg.
