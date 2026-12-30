# In this town (everybody gets a superpower)

Kurze Roblox-Story im „In this town“-Format: Hochformat 2160×3840, 30 Bilder je Sekunde, 64 s, englischer Ich-Erzähler,
Untertitel Wort für Wort. Geschichte, Stadt, Figuren, Animation, Musik und Geräusche sind selbst gebaut.

- `video/inthistown_tiktok.mp4` – fertiges Video
- `sound/inthistown.mp3` – Stimme, Musik und Geräusche

## Neu erzeugen
```
cd tools
npm i three @fontsource/montserrat          # playwright muss vorhanden sein
python stimme.py <Ordner mit kokoro-v1.0.fp16.onnx und voices-v1.0.bin>   # pip: kokoro-onnx soundfile scipy
python3 sound.py                            # nutzt Klangbausteine aus ../../sonnemond/tools/sound.py
node rendern.js bilder 2160 3840 3 0        # Ordner, Breite, Höhe, Anzahl Prozesse, Nummer (0–2)
```
`text.py` Erzähltext, `plan.json` Zeitplan je Satz und Wort, `szene.js` Bildfolge, `stadt.js` Stadt und Figuren,
`basis.js` Bausteine, Gesichter, Posen und Effekte, `film.js` Licht, Kamera und Untertitel.
Stimme: Kokoro-82M (Apache 2.0), Mischung aus af_bella und am_michael. Schrift: Montserrat (OFL).
