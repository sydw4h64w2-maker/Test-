# Mitternachtsfeuer

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Silvester in einer verschneiten Altstadt, die Turmuhr steht kurz vor zwölf. Du bist der Feuerwerker mit Fliegerbrille, langem Schal und der **Raketenlanze**.
2. Die Lanze trifft das Pflaster, die Gegner erstarren. Eine **Zündschnur** fängt Feuer, der Funke rast durch den Schnee auf sie zu.
3. Eine **Riesenrakete** mit Zähnen bricht aus dem Schnee, die Gegner hängen festgebunden daran.
4. **Drei, zwei, eins** als sprühende Ziffern über dem Platz.
5. Mitternacht: Die Rakete hebt ab, und du reitest auf deiner Lanze daneben her, durch die Wolken bis ins Mondlicht.
6. Brille runter, Sturzflug, die Lanze durchbohrt die Rakete: die größte Explosion des Jahres.
7. Aus den Funken entsteht über der Stadt der **Feuervogel** und lässt goldenen Regen fallen.
8. Am Himmel leuchtet die **neue Jahreszahl**. Sie richtet sich nach dem Datum, ab Juli steht dort schon das nächste Jahr.
9. Du landest im Schnee, die Gegner schweben verrußt an kleinen Fallschirmen herunter.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Mitternachtsfeuer.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **T** (Controller: linken Stick drücken, Handy: Knopf „Lanze“).

**Eigener Ton:** `sound/mitternachtsfeuer.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation Altstadt und Wolken und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Rakete, Feuervogel und Feuerwerk erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Uniform und Haare im Video gehören nur zur Vorschau, Brille, Schal und Lanze sind in der Fähigkeit enthalten.

Alle dreizehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack (darin die gemeinfreie Melodie „Auld Lang Syne“), `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
