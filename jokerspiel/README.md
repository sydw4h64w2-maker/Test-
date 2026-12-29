# Jokerspiel

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Der rote Vorhang geht auf: ein goldenes Theater mit drei Rängen, Lauflichtern, Kronleuchter und riesigen Würfeln. Du bist der Magier und stehst im Scheinwerferlicht.
2. **Fingerschnippen.** Die Gegner erstarren, das Licht geht herunter. Aus deinem Zylinder schießen 92 Spielkarten, danach ziehst du deinen **Zauberstab** aus dem Hut.
3. Ein Wink mit dem Stab, und die Karten bauen um die Gegner ein **Kartenhaus** mit fünf Stockwerken.
4. Der Boden darunter wird zum **Roulette**. Die Kugel läuft, klackert und landet in Zeitlupe auf dem goldenen Stern.
5. Hinter dir fächern sich fünf Riesenkarten auf, jede greift an: **Pik** lässt Schwerter regnen, **Karo** treibt Edelsteine aus dem Boden, **Herz** schlägt mit einer Druckwelle, **Kreuz** zerstampft das Kartenhaus.
6. Aus der fünften Karte klettert der **Joker**, lacht und klatscht die Gegner zwischen seinen Riesenhandschuhen zusammen.
7. Konfetti, Münzen, Feuerwerk. Die Gegner sind jetzt selbst Spielkarten, fliegen in deine Hand und hüpfen in den Hut.
8. Verbeugung, Vorhang zu, und die Jokerkarte funkelt ein letztes Mal in die Kamera.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Jokerspiel.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **M** (Controller: Steuerkreuz links, Handy: Knopf „Joker“).

**Eigener Ton:** `sound/jokerspiel.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation den Theatersaal und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Karten, Roulette und Joker erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Haare und Frack im Video gehören nur zur Vorschau, Zylinder und Zauberstab sind in der Fähigkeit enthalten.

Alle zehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
