# Frostfuchs

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Eine Polarnacht über einem **zugefrorenen See**, das Polarlicht spiegelt sich im Eis. Du lässt deinen magischen **Eisfächer** aufschnappen.
2. Der Fächer trifft das Eis: Frost breitet sich aus und hält die Gegner fest. **Unter dem Eis** läuft etwas Leuchtendes im Kreis.
3. Ein riesiger **Frostfuchs** bricht hervor und springt in hohem Bogen über dich hinweg.
4. Du springst im Lauf auf und surfst auf seinem Rücken über den See, eine gefrorene Riesenwelle hinauf und hinein in den Himmel. Sein Schweif malt Polarlicht.
5. Er kreist um die Gegner, der Schneesturm friert sie in eine **haushohe Schneeflocke** ein.
6. Dein Fächer wächst, und ein Schlag schleudert die Flocke wie einen Wurfstern auf den See.
7. Der Einschlag öffnet eine gewaltige **Eisblume**.
8. Die Gegner schlittern als Eiswürfel über das Eis, eine **Pinguin-Jury** vergibt Punkte: 10, 9 und 3.
9. Dann muss der Fuchs niesen.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Frostfuchs.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **O** (Handy: Knopf „Fächer“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/frostfuchs.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation den See und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Frostfuchs, Eiswelle, Riesenflocke, Eisblume und Pinguine erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Parka, Handschuhe und Stiefel im Video gehören nur zur Vorschau, Fellkapuze, Fellkragen und Eisfächer sind in der Fähigkeit enthalten.

Alle siebzehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**, Frostfuchs auf **O**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
