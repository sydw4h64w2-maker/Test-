# Märchenfalle

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Eine alte Bibliothek voller schwebender Kerzen, darüber eine blaue Sternenkuppel. Du bist der junge Zauberer mit Spitzhut, **Zauberstab** und einem **Märchenbuch**.
2. Der Stab berührt die Seite, die Gegner erstarren, und das Buch fliegt ihnen vor die Füße.
3. Es springt **riesengroß** unter ihnen auf. Sie wirbeln hoch und landen als flache **Papierfiguren**.
4. Erste Seite: Ein **Klappwald** faltet sich auf, mit Lebkuchenhaus und Mond. Dann kommt der **böse Wolf** und verschluckt sie.
5. Umblättern. Zweite Seite: Ein **Schloss** klappt Turm für Turm hoch, die Gegner stecken auf den Zinnen.
6. Buntpapier faltet sich zu **Kranichen**. Du fliegst auf dem größten davon, der Schwarm reißt die Gegner in einen Wirbel.
7. Das Buch **knallt zu**, zwei goldene Schließen rasten ein.
8. Es schrumpft in deine Hand. Auf dem Titelbild sind jetzt fünf neue Figuren, und sie blinzeln.
9. Ab ins Regal, daraus winkt eine weiße Fahne. Du lüftest den Hut, ein kleiner Kranich setzt sich auf deine Schulter.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Maerchenfalle.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **R** (Handy: Knopf „Buch“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/maerchenfalle.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die Bibliothek und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Buch, Wolf, Schloss und Kraniche erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Robe, Brille und Haare im Video gehören nur zur Vorschau, Hut, Zauberstab und Buch sind in der Fähigkeit enthalten.

Alle vierzehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
