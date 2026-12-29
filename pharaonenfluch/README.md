# Pharaonenfluch

Eine Roblox-Cutscene und zugleich eine Fähigkeit fürs Spiel. Alles entsteht aus Code, es müssen keine Modelle oder Bilder hochgeladen werden.

1. Gleißende Mittagssonne, eine Allee aus Sphingen, dahinter die große Pyramide. Du bist der Pharao mit dem **Sonnenstab**.
2. Der Stab trifft den Sand: Ein Siegel leuchtet auf, Hieroglyphen steigen hoch, und unter den Gegnern dreht sich **Treibsand**.
3. Ein riesiger goldener **Skarabäus** bricht hervor und knetet alle in eine Sandkugel.
4. Du springst auf seinen Rücken, und er rollt die Kugel zwischen den Säulen hindurch und die Pyramide hinauf. Arme und Beine schauen heraus und zappeln.
5. An der Spitze schießt er sie in den Himmel. Vier Obelisken saugen das Tageslicht auf, **Sonnenfinsternis**, und die Kugel wird zur neuen Sonne.
6. Dein Stab wächst, und du schlägst die Sonne wie beim Baseball zurück zur Erde.
7. Der Einschlag schmilzt die Wüste zu einer **Krone aus Glas**.
8. Fünf Sarkophage klappen auf, und fünf Mumien mit den Kronen der Gegner hüpfen heraus.
9. Dann fällt der Sphinx die Nase ab. Du warst es nicht.

Vorschau: `vorschau.mp4` (3840 × 2160, quer) und `vorschau_tiktok.mp4` (2160 × 3840, hochkant), beide in 4K mit Ton. Sie sind mit einem Nachbau außerhalb von Roblox gerendert, in Studio können Licht und Leuchten etwas anders aussehen.

## Einbauen
1. `Pharaonenfluch.rbxmx` in Roblox Studio in den Ordner **ReplicatedStorage** ziehen.
2. In den Experience Settings unter *Security* **Allow Mesh / Image APIs** einschalten.
3. Play drücken, kurz warten, dann **P** (Handy: Knopf „Stab“). Auf dem Controller sind schon alle Knöpfe mit den anderen Fähigkeiten belegt.

**Eigener Ton:** `sound/pharaonenfluch.mp3` bei Roblox hochladen und die Nummer in `Einstellungen` bei `SOUND_ID` eintragen, zum Beispiel `"rbxassetid://123"`. Ohne Eintrag spielen einfache Töne aus Studio.

## Anpassen
In `Einstellungen` stehen Taste, Abklingzeit, Schaden, Radius, Kamerafahrt und Zeitlupen. `BUEHNE = true` zeigt während der Animation die Wüste und blendet die Map solange beim Angreifer aus. Mit `false` läuft alles in deiner eigenen Map, Pyramide, Obelisken, Sphinx, Skarabäus und Mumien erscheinen trotzdem. Für das fertige Spiel `TEST_GEGNER = false` setzen. Schaden, Festhalten und Abklingzeit prüft der Server.

Die Figur ist immer der eigene Avatar des Spielers. Schurz, Umhang und Armreife im Video gehören nur zur Vorschau, Kopftuch, Halskragen und Sonnenstab sind in der Fähigkeit enthalten.

Alle sechzehn Fähigkeiten vertragen sich im selben Spiel: Kosmosfaust liegt auf **F**, Sonnenfresser auf **G**, Mondschnitter auf **H**, Zeitbrecher auf **J**, Puppenspieler auf **K**, Tuschedrache auf **L**, Himmelsspalter auf **N**, Weltenbogen auf **B**, Neonklinge auf **V**, Jokerspiel auf **M**, Totengericht auf **X**, Tiefenzorn auf **C**, Mitternachtsfeuer auf **T**, Märchenfalle auf **R**, Vulkanhammer auf **U**, Pharaonenfluch auf **P**.

## Selbst bauen
`python3 tools/modelle.py` erzeugt Modelle und Texturen, `python3 tools/sound.py` den Soundtrack, `python3 tools/bauen.py` die `.rbxmx`. Benötigt numpy, scipy, scikit-image, Pillow, mapbox_earcut und ffmpeg.
