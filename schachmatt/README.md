# Schachmatt

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Ein riesiges **Schachbrett** fliegt über den Wolken, dahinter schwebt eine Schachuhr. Zwischen den haushohen weißen Marmorfiguren stehst du mit Krone, Umhang und Schwert.
2. Du rammst das **Schwert** in dein Feld. Eine Welle rollt durch das Brett, die Gegner werden zu schwarzen Bauern mit Kulleraugen.
3. Die Bauern wirbeln zusammen, aus dem Rauch steigt der **schwarze König** mit glühenden Augen und zwei schwebenden Fäusten.
4. **Turm**, **Läufer** und **Springer** greifen nacheinander an, jeder mit seinem echten Schachzug. Dann schlägt der König zurück: „SCHACH!“, und fegt alle vom Brett.
5. Acht Felder heben sich zu einer Wendeltreppe. Du springst hinauf, während die Fäuste jede Stufe hinter dir zerschlagen.
6. Wie ein Bauer auf dem achten Feld wirst du zur **Dame**: goldene Flügel, eine riesige Klinge aus Licht, ein Hieb in Zeitlupe.
7. Kurze Stille, dann klappt der König in zwei Hälften auseinander: „MATT!“. Die Bauern landen im Holzkasten, Deckel zu.
8. Zum Schluss wirft eine **Taube** die Figuren um wie Dominosteine, klaut dir die Krone und setzt sich auf deinen Kopf.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Schachmatt.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **Z** (Handy: Knopf „Zepter“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/schachmatt.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation den Himmel mit Wolken und Schachuhr und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Schachbrett, Figuren, Holzkasten und Taube erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Die königliche Uniform im Video gehört nur zur Vorschau, Krone, Umhang, Schwert und Flügel sind in der Fähigkeit enthalten.

Alle zwanzig Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**, Frostfuchs auf **O**, Zuckerschock auf **I**, Höllenexpress auf **Y**, Schachmatt auf **Z**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
