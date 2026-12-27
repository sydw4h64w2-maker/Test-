# In This Town – Serienregeln

## Immer gleich
- **Hauptfigur in jeder Folge: Nilo.** Dunkle Locken, gelber Hoodie, blaue Hose, rote Schuhe, türkiser Rucksack (nachts: hellblau gestreifter Schlafanzug). Freundlich, mutig, neugierig; löst Probleme mit Herz. Definition: `nilo` und `niloP` in `folge-01-the-new-kid/scene.js`, unverändert übernehmen.
- **Ort:** dieselbe bunte Stadt (Straße, Häuser, Platz mit Bank, Hügel, Laternen).
- **Erster Satz:** "In this town, ..." mit einer neuen seltsamen Regel und ihrem Preis.
- **Format:** 9:16, 1080x1920, 30 fps, 60-90 Sekunden, Untertitel mit höchstens 3 Wörtern.

## Jede Folge neu
- Regel, Gefahr, Nebenfiguren, Wendung. Claude sucht die Idee selbst aus und prüft vorher per Suche, dass es sie nicht schon oft gibt.
- Ab Folge 2: Stimme von ElevenLabs. Ablauf: Skript, Freigabe, Audiodatei vom Nutzer, dann Bild darauf abstimmen.

## Folgen
1. **The New Kid** – Der Nebel ruft Namen. Wendung: "Nobody ever asked my name before."
2. Geplant: **The Bridge That Counts** – Die alte Brücke zählt alle und behält immer jemanden. Wendung: Sie verzählt sich, weil sie ein Kind sucht, das nie zurückkam.

Nicht verwenden (zu häufig): verschwundenes Lachen, ansteckendes Gähnen, Lügen mit sichtbarer Strafe.

## Bauen
1. In `stil/kit`: `npm install` (Browser ist schon vorhanden), dann `gsap.min.js` nach `stil/kit/vendor/`, falls es fehlt.
2. In der Folge: `python3 make.py`, dann `node shoot.js frames render 0 2700` (aufteilbar in parallele Bereiche).
3. `python3 music.py`, Stimme und Musik mit ffmpeg mischen und mit den Bildern zusammenfügen.

## Nennung in der Videobeschreibung
Style: Block People Story by Artem Novitckii (https://github.com/artemnovitckii), MIT.
