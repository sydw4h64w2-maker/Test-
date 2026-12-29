# Donnerriff

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Nacht im ausverkauften **Stadion**: Tausende Fans mit Leuchtstäben, eine Bühne mit Boxentürmen und dahinter ein riesiger Totenschädel mit Irokesenschnitt. Du bist der Rockstar mit Sonnenbrille und **E-Gitarre**.
2. Der erste **Akkord** rollt als Schallwelle durch das Stadion, die Gegner hängen fest.
3. Eine leuchtende **Notenbahn** rollt sich in den Himmel aus. Die Gegner kommen als Noten heruntergerast, du triffst alle fünf im Takt: „GUT!“, „SUPER!“, „KRASS!“, „WAHNSINN!“, „PERFEKT!“
4. Hinter dir gehen zwei Augen an. Der **Schädel** wacht auf und brüllt die Gegner auf die runde Bühne.
5. Die Hebebühne fährt dich beim Solo nach oben, bis der **Blitz** in deine Hand einschlägt.
6. Deine Gitarre wird **riesengroß**, du springst und zerschmetterst sie auf der Bühne. Ein Kreis aus Equalizer-Balken schießt hoch.
7. Flammen, Feuerwerk, zwei Riesenhände mit Rockergruß. Danach stehen die Gegner als **Wackelköpfe** am Fanstand, einer im Angebot „2 für 1“.
8. Du wartest auf Applaus. Stille. Eine Grille zirpt. Dann kommt eine **Maus** mit einer Triangel: „Pling.“ Das ganze Stadion rastet aus, und sie bekommt sogar deine Sonnenbrille.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Donnerriff.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **Q** (Handy: Knopf „Gitarre“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/donnerriff.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation das Stadion mit Publikum und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Bühne, Boxen, Schädel, Notenbahn und Maus erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Lederjacke, Frisur und Schminke im Video gehören nur zur Vorschau, Gitarre, Plektrum und Sonnenbrille sind in der Fähigkeit enthalten.

Alle einundzwanzig Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**, Frostfuchs auf **O**, Zuckerschock auf **I**, Höllenexpress auf **Y**, Schachmatt auf **Z**, Donnerriff auf **Q**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
