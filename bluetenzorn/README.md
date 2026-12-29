# Blütenzorn

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Ein sonniger Morgen auf einer **Blumenwiese** mit Gärtnerhaus, Zaun und Schmetterlingen. Du bist der Gärtner mit Strohhut und magischer **Gießkanne**.
2. Du gießt im hohen Bogen. Wo das Wasser landet, schießen **Dornenranken** aus dem Boden und wickeln die Gegner ein.
3. Du pflanzt einen Samen. Es macht „plopp“, und ein winziger Keim schaut heraus. Dann: „WACHS!“ Eine riesige **Bohnenranke** hebt dich in den Himmel.
4. Unten bricht eine **Riesen-Fliegenfalle** aus der Erde. „SCHNAPP!“, „MAMPF!“, und sie spuckt die Gegner hoch in die Luft.
5. Hinter dir geht eine gewaltige, grinsende **Sonnenblume** auf, lädt sich mit Sonnenlicht auf und feuert einen **Sonnenstrahl**.
6. Der Treffer ist eine Blume aus Licht. „BLÜH AUF!“ Überall schießen Riesenblumen aus der Wiese.
7. Die Gegner landen als **Gartenzwerge** im Beet, plopp, plopp, plopp.
8. Stille. Ein **Maulwurf** mit Helm und Brille kommt heraus und stellt ein Schild auf: „RASEN BETRETEN VERBOTEN!“ Die Fliegenfalle frisst es auf. Zum Schluss reitest du auf ihrem Kopf, und sie rülpst das Schild wieder aus.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Bluetenzorn.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **E** (Handy: Knopf „Gießkanne“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/bluetenzorn.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die Blumenwiese mit dem Gärtnerhaus und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Ranken, Bohnenranke, Fliegenfalle, Sonnenblume, Gartenzwerge und Maulwurf erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Latzhose, Karohemd und Gummistiefel im Video gehören nur zur Vorschau, Gießkanne und Strohhut sind in der Fähigkeit enthalten.

Alle zweiundzwanzig Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**, Frostfuchs auf **O**, Zuckerschock auf **I**, Höllenexpress auf **Y**, Schachmatt auf **Z**, Donnerriff auf **Q**, Blütenzorn auf **E**. Benutzt dein Spiel **E** schon für Türen oder Gegenstände (ProximityPrompt), trag bei `TASTE` eine andere ein.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
