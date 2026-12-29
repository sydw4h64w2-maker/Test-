# Tuschedrache

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Ein leeres, weißes Blatt. Du hältst einen riesigen Zauberpinsel, ein einziger **Tuschetropfen** fällt.
2. Mit drei Hieben **malst du dir die Welt**: Berge, Bambus, Pagode, Tempeltor, zuletzt stempelst du eine rote Sonne an den Himmel.
3. Du ziehst einen Kreis in die Luft. Aus ihm bricht ein gewaltiger **Tuschedrache** und schlängelt sich über dich hinweg.
4. Auge in Auge: Er ist blind. Du springst hoch und malst ihm **in Zeitlupe den letzten Punkt ins Auge** (nach der chinesischen Sage vom Maler, dessen Drache erst mit den Augen lebendig wurde).
5. Farbe läuft über jede Schuppe, er brüllt, schraubt sich über deine Gegner hoch und **stürzt herab**. Die Farbe spritzt auf und überflutet das ganze Bild: Aus Schwarz-Weiß wird eine bunte Welt.
6. Ein roter Stempel, und man sieht: Alles war ein **Rollbild**. Es rollt sich ein und landet in deiner Hand.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Tuschedrache.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **L** (Controller: L2, Handy: Knopf „Drache“).

**Eigener Ton:** `sound/tuschedrache.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die Tuschelandschaft und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Strohhut und Gewand im Video gehören nur zur Vorschau.

Alle sechs Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Das Stempelzeichen ist mit der freien Schrift „Yuji Syuku“ gezeichnet (`python3 tools/modelle.py - PFAD/yuji.ttf`). Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
