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
2. **The Bridge That Counts** – Die alte Brücke zählt alle und behält immer jemanden. Wendung: Sie verzählt sich, weil sie ein Kind sucht, das nie zurückkam.
3. In Arbeit: **The Late Mirror** – Spiegel bewegen sich eine Sekunde vor den Menschen. Wendung: Nilos Spiegelbild ist nicht zu spät, es hält die Tür zu.

Nicht verwenden (zu häufig): verschwundenes Lachen, ansteckendes Gähnen, Lügen mit sichtbarer Strafe.

## Bauen
1. In `stil/kit`: `npm install` (Browser ist schon vorhanden), dann `gsap.min.js` nach `stil/kit/vendor/`, falls es fehlt.
2. In der Folge: `python3 make.py`, dann `node shoot.js frames render 0 2700` (aufteilbar in parallele Bereiche).
3. `python3 music.py`, Stimme und Musik mit ffmpeg mischen und mit den Bildern zusammenfügen.

## Nennung in der Videobeschreibung
Style: Block People Story by Artem Novitckii (https://github.com/artemnovitckii), MIT.

## Nilo im Stil „Blocky Game Short“ (ab Folge 2)

Gleiche Merkmale wie in Folge 1. Für `makeCharacter()`:

```ts
{ id: "nilo", role: "Nilo (hero of the series)", age: "kid", skin: "tan", hair: "boy-curly-afro", hairColor: "dark-brown",
  top: "hoodie", topColor: "#ffc928", bottom: "jeans", bottomColor: "#3d6fb5", shoes: "#ff5040",
  backpack: "#2aa7a0", face: ["blush"] }
```

- Keine andere Figur mit Namen trägt Gelb. Bild: `folge-02-the-bridge-that-counts/nilo.jpg`.
- Das Stil-Paket selbst gehört nicht ins Repo (Contelis-Lizenz): mit `get_style_pack` neu holen.
- Credit: Style: Blocky Game Short by Contelis (https://contelis.com), LicenseRef-Contelis-Style-Pack.
