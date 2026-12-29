# Dämmerfaust – Anime-Kampfanimation

Ein kurzer Kampf wie aus einem Anime: 35 Sekunden, 24 Bilder pro Sekunde, 4K.
**Das ist ein Video, keine Roblox-Fähigkeit.** Alle Bilder und Töne stammen aus eigenem Code; es gibt keine fremden Modelle, Bilder oder Aufnahmen.

| Datei | Inhalt |
|---|---|
| `vorschau.mp4` | Querformat 3840 × 2160 |
| `vorschau_tiktok.mp4` | Hochformat 2160 × 3840, mit eigenen Kameraausschnitten |
| `sound/daemmerfaust.mp3` | Soundtrack allein |

## Ablauf

1. Zwei Kämpfer stehen sich bei Sonnenuntergang auf spiegelglattem Wasser gegenüber. Schnitt auf die Augen.
2. Ein Tropfen fällt, beide schießen los, Faust trifft Faust.
3. Schlagabtausch, Hagel der Fäuste, Kinnhaken in Zeitlupe.
4. Er springt wie ein flacher Stein übers Wasser und fängt sich.
5. Der Rivale ruft Blitze, der Held lodert auf.
6. Jagd durch den Himmel, Luftkampf, Hammerfuß nach unten.
7. Letzter Ansturm, Zeitlupe, Kreuzkonter: Die Faust sitzt.
8. Eine Wassersäule reißt die Wolken auf. Regen, Ruhe, eine ausgestreckte Hand. つづく

## Wie es gemacht ist

- **Figuren:** in `figuren.py` als Formeln modelliert, mit 25 Knochen, harten Zeichentrickschatten und Tuschelinien. Die Gesichter werden in `gesicht.js` gezeichnet.
- **Bewegung:** Die Figuren wechseln meist nur jedes zweite Bild die Pose, wie im gezeichneten Anime. Dazu kommen Schmierbilder und schwarz-weiße Trefferbilder.
- **Haare, Bänder, Mantel:** einfache Stoffsimulation (`stoff.js`).
- **Himmel und Wasser:** gemalte Wolken aus `himmel.py`, Spiegelung und Wellen in `welt.js`.
- **Effekte:** Flammen, Blitze, Gischt und Einschläge in `fx.js`.
- **Regie:** alle Einstellungen, Posen und Kameras stehen in `szene.js`.
- **Ton:** `sound.py` liest die Schnittzeiten aus `szene.js`. Lautstärke und Klangverteilung sind gemessen, nicht nach Gehör abgemischt.

## Neu bauen

Nötig sind Python (numpy, scipy, scikit-image, Pillow), Node mit `three` und `playwright` sowie ffmpeg.

```bash
mkdir bau && cd bau && ln -s ../tools/*.js ../tools/page.html . && npm i three playwright
python3 ../tools/figuren.py .
python3 ../tools/himmel.py . 1                 # dauert einige Minuten
for r in 0 1 2 3; do node rendern.js Q 3840 2160 4 $r & done; wait   # fortsetzbar
python3 ../tools/sound.py
ffmpeg -framerate 24 -i Q/%04d.jpg -i ../sound/daemmerfaust.mp3 -c:v libx264 -crf 19 -pix_fmt yuv420p -shortest vorschau.mp4
```
