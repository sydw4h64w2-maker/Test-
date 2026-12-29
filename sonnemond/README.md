# Sonne gegen Mond

Anime-Kampf mit den Roblox-Klotzfiguren aus den früheren Animationen: Sonnenfresser gegen Mondschnitter,
dazu der grüne Drache und der riesige Samurai mit der roten Maske. 23 Einstellungen, 1372 Bilder, 57,2 s bei 24 Bildern je Sekunde.

- `video/vorschau.mp4` – 3840×2160 (Querformat)
- `video/vorschau_tiktok.mp4` – 2160×3840 (Hochformat, eigene Kamera je Einstellung)
- `sound/sonnemond.mp3` – Musik und Geräusche

## Neu erzeugen
```
cd tools
npm i three                                 # playwright muss vorhanden sein
node rendern.js Q 3840 2160 3 0             # Ordner, Breite, Höhe, Anzahl Prozesse, Nummer des Prozesses (0–2)
node rendern.js H 2160 3840 3 0
python3 sound.py                            # numpy, scipy, ffmpeg
```
`szene.js` enthält die Choreografie, `figuren.js`/`gesicht.js`/`stoff.js` die Figuren, `riesen.js` Drache und Riese,
`welt.js` die Umgebung, `fx.js` die Effekte, `film.js` Kamera, Schatten und Nachbearbeitung.
`modelle.py` und `bilder.py` holen Modelle und Texturen aus den früheren Animationen.
