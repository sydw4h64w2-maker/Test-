# Tiefenzorn

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Sturm über einem versunkenen Meerestempel. Du bist der Herr der Tiefe mit Korallenkrone und dem **Dreizack**.
2. Der Dreizack schlägt auf den Stein, die Gegner erstarren. Das Meer zieht sich zurück und türmt sich hinter dir zu einer **Riesenwelle** auf.
3. Die Welle bricht, alles steht unter Wasser. Die Gegner treiben in Luftblasen, um den Tempel erblüht ein **Riff** mit Quallen und Fischschwärmen.
4. Das Licht geht aus, ein riesiges Auge öffnet sich: Der **Krake** packt die Gegner mit seinen Fangarmen.
5. Du rufst noch tiefer. Unter den Gegnern öffnet sich der Abgrund, und sogar der Krake flieht.
6. Aus der Schwärze steigt der **Urhai**, sein Maul schnappt zu.
7. Er bricht durch die Oberfläche in den Sonnenuntergang, und du reitest auf seinem Rücken.
8. Das Wasser läuft ab, das Riff bleibt. Eine **Flaschenpost** rollt dir vor die Füße, darin sitzen die Gegner, winzig klein.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Tiefenzorn.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **C** (Controller: rechten Stick drücken, Handy: Knopf „Dreizack“).

**Eigener Ton:** `sound/tiefenzorn.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation Tempel und Meer und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Welle, Krake und Hai erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Rüstung, Bart und Umhang im Video gehören nur zur Vorschau, Krone und Dreizack sind in der Fähigkeit enthalten.

Alle zwölf Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
