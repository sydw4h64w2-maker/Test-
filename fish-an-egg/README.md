# Fish an Egg

Roblox-Simulator: Angel auswerfen, Eier fischen, ausbrüten, Pets sammeln, Gehege ausbauen, am eigenen Teich Kraft trainieren. Pets schlüpfen in sechs Grössen bis TITAN.

## Starten

**Ohne Zusatzprogramme:** `FishAnEgg.rbxlx` in Roblox Studio öffnen und auf *Play* klicken.
Die Map wird beim Start per Skript gebaut, im Bearbeiten-Modus ist die Welt deshalb zunächst leer.

**Mit Rojo:** `rojo serve` in diesem Ordner, in Studio über das Rojo-Plugin verbinden.
Place-Datei neu erzeugen: `rojo build -o FishAnEgg.rbxlx`

### Vor dem Veröffentlichen

1. *File > Publish to Roblox*, danach *Game Settings > Security > Enable Studio Access to API Services*.
   Ohne diesen Schalter speichert Studio nichts (steht dann auch im Output). Im veröffentlichten Spiel geht es immer.
2. Maximale Spielerzahl auf **8** stellen, denn es gibt 8 Gehege.
3. Robux-Artikel: IDs in `src/shared/Config/Store.luau` eintragen. Mit `Id = 0` steht dort „Bald!“.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `src/shared/Config` | Alle Werte zum Balancen: Angeln, Eier, Pets, Zonen, Grössen, Gehege, Brutplatz, Trainings-Teiche, Belohnungen, Sounds, Map |
| `src/shared/Formulas.luau` | Rechenlogik (Wurfweite, Chancen, Preise) |
| `src/shared/Builders` | Modelle für Pets, Eier und Angeln |
| `src/server` | Spielstände, Angeln, Gehege, Geld, Belohnungen, Robux, Map |
| `src/client` | UI, Power-Bar, Wurf- und Schlupf-Animation, Pet-Animationen |
| `tests` | Automatische Tests ohne Studio |

### Was der Server entscheidet

Der Client meldet beim Klick nur einen Zeitstempel. Zeigerposition, Bewertung, Wurfweite, Zone, Ei und Pet
berechnet der Server; Zeitstempel ausserhalb der Latenz werden begrenzt. Käufe, Verkauf und Belohnungen prüft er ebenso.
Was sich nicht verhindern lässt: ein Bot, der wirklich im richtigen Moment klickt.

Spielstände sind per Session-Lock geschützt, damit derselbe Stand nie auf zwei Servern gleichzeitig offen ist.
Lässt sich ein Stand nicht laden, wird der Spieler getrennt, statt mit leerem Stand zu spielen.

## Anpassen

- **Neues Pet:** Zeile in `Config/Pets.luau`, gleichnamige Funktion in `Builders/Pets/<Welt>.luau`, dann in einem Ei in
  `Config/Eggs.luau` eintragen. Jedes der 73 Pets hat eine eigene Bauform; ein Test prüft das.
- **Chancen:** `OneIn = 5000` heisst „1 zu 5.000“; `Weight`-Einträge teilen sich den Rest.
  Das häufigste Pet eines Eis steht als „Häufig“ da, alle anderen mindestens mit „1 zu 12“. Die angezeigten Zahlen sind die echten Chancen.
- **Grössen:** `Config/Sizes.luau` (Normal, Gross, Huge, Mega, Giga, Titan) mit Chance, Modellgrösse und Geld-Multiplikator. Sie wird getrennt vom Pet
  ausgelost; die Schlupf-Animation zeigt beide Chancen malgenommen. Das häufigste Pet zeigt stattdessen seine Glückszahl, den gewürfelten Wert.
- **Schlupf-Animation:** Die grosse Zahl besteht aus plastischen Ziffern (`UI/OddsCounter.luau`), ihre Farbe wandert mit der Höhe (Tabelle `HEAT`). Jede Welt hat ihren eigenen kleinen Film mit eigenem Ort und eigener Kamerafahrt, dazu je einer für goldene Eier, Boss-Pets, das Piraten-Ei und das Glücks-Ei: ein Modul je Film in `client/Films`, Werkzeugkasten in `client/Films/Kit.luau` (Formen, Gelände, Himmel, Nebel, Funken, Kamera). Ein Film ist eine Liste von Einstellungen; `Step(p, t)` läuft jedes Bild, `From` gibt an, ab welcher Stufe eine Einstellung gezeigt wird. Ablauf, Zahl und Schlussbild in `client/UI/Reveal.luau`, Funken, Strahlen und Kinolicht in `client/RevealFx.luau`, Kulissen in `shared/Builders/ShowBuilder.luau`, Filmlängen in `Config/Game.luau` unter `Reveal.Film`. Sie läuft hoch über der Insel.
- **Einführung:** Schritte, Texte und Belohnung in `Config/Tutorial.luau`, geprüft wird in `server/TutorialService.luau`, Karte und Pfeile zeichnet
  `client/Tutorial.luau`. Admins können sie unter „Ich“ noch einmal ansehen.
- **Eiermarkt und Tauschen:** Ware, Preise und Grenzen in `Config/Market.luau`, Ablauf in `server/MarketService.luau` und `server/TradeService.luau`, Stand in `server/MarketStand.luau`.
- **Freunde-Bonus:** Bonus je Freund und Höchstzahl in `Config/Friends.luau`, Ablauf in `server/FriendService.luau`.
- **Shop füllen (Robux):** Im Creator Dashboard unter Monetization je Ei 3 Developer Products (1, 3, 10 Eier, also 6 Stück) und einen Pass (Angel) anlegen und die IDs in `Config/Store.luau` bei `EggPacks` und `ShopRod` eintragen. Solange `Id = 0` ist, steht dort "Bald!".
- **Piraten-Ei und Glücks-Ei:** `PirateEgg` und `LuckyEgg` in `Config/Eggs.luau`, nur im Shop (Karten in `Config/Store.luau` unter `Shop.Eggs`). Die je fünf Pets stehen in `Config/Pets.luau` (Zonen "Pirate" und "Lucky"), ihr Grundwert in `Config/Extra.luau`. Der Shop zeigt immer die echten Chancen, wie Roblox es verlangt. In Ländern, in denen Roblox gekaufte Zufallsware verbietet, sperrt das Spiel Kauf und Tausch von selbst.
- **Zeitwandler:** die Shop-Angel (`Config/ShopRod.luau`), immer 1,5x stärker als die beste andere Angel im Besitz. Sie bleibt nach einem Rebirth erhalten. Testen ohne Robux: Admin-Panel, "Shop-Angel" und bei "Eier" das Piraten-Ei.
- **Boss-Pets:** je Boss ein eigenes Pet (`Pet` in `Config/Boss.luau`), nie aus einem Ei. Chance `PetOneIn` je Sieg, nach `PetSure` Siegen ohne Pet sicher; jedes andere Boss-Pet im Gehege bringt `PetBonus` mehr Geld auf alles. Formen in `Builders/Pets/Boss.luau`, Film in `client/Films/Boss.luau`.
- **Boss:** Zeiten, Stärke und Belohnung in `Config/Boss.luau`, Ablauf in `server/BossService.luau`, Figuren in `Builders/BossBuilder.luau`, Anzeige in `client/Boss.luau`.
- **Index-Belohnungen:** Stufen und Boni in `Config/IndexRewards.luau`, abgeholt wird in `server/IndexService.luau`.
- **Aufgaben:** Liste, Ziele und Belohnungen in `Config/Quests.luau`, gezählt wird in `server/QuestLog.luau`, abgeholt in `server/QuestService.luau`.
- **Bestenlisten:** Tafeln, Medaillen und Abstände in `Config/Ranks.luau`, gezählt wird in `server/RankService.luau` (über alle Server), das Tor baut
  `server/RankBoards.luau`. Admins zählen nicht mit (`ShowAdmins`), nur in Studio sieht man sich zum Testen selbst.
- **Codes:** Im Admin-Panel unter „Codes“ anlegen (Geld, Kraft, Eier oder Pet, mit Ablaufzeit und Höchstzahl), Spieler lösen sie links über „Codes“ ein.
  Sie gelten auf allen Servern (`server/CodeService.luau`, gespeichert unter `Shared_Codes`), Grenzen stehen in `Config/Admin.luau`.
- **Fusions-Reaktor:** 5 gleiche Pets werden zu einem goldenen, 5 goldene zu einem Regenbogen-Pet. Anzahl, Geld-Multiplikator und Dauer der Show in
  `Config/Fusion.luau`, Aussehen in `Builders/FusionBuilder.luau`, Prüfung in `server/FusionService.luau`, Show in `client/FusionMachine.luau`.
- **Brutplatz:** Preis, Nester und Tempo in `Config/Hatchery.luau`, Aussehen in `Builders/HatcheryBuilder.luau`.
- **Neue Angel:** Eintrag in `Config/Rods.luau` und eine Funktion mit derselben Id in `Builders/RodShapes.luau`; die Aura steht in `Builders/RodBuilder.luau` unter `AURAS`.
- **Feine Vorlagen** (Bäume, Wände, Efeu) verschmilzt `src/server/Bake.luau` beim Serverstart zu einzelnen Teilen.
  Steht im Output `[Map] Vorlage ... bleibt grob`, hat das nicht geklappt und die einfache Fassung wird gezeigt.
- **Modelle aus Blender:** `blender/MapModels.fbx` enthält alle 126 Vorlagen mit gebrochenen Kanten und weichen Schatten.
  1. In Studio unter *Avatar → 3D Importer* (Import 3D) die Datei wählen und importieren.
  2. Das importierte Modell nach `ServerStorage` ziehen und in `MapModels` umbenennen. Die Namen der Teile nicht ändern.
  3. Play drücken: Die Map benutzt diese Modelle automatisch. Stehen Tore und Wände verkehrt herum, am Ordner das
     Attribut `Turn` (Number) auf `180` setzen. Ohne diesen Import baut das Spiel die Vorlagen selbst.
  - `blender/MapModels.blend` ist zum Weiterbearbeiten. Neu erzeugen: `lune run tests/export blender`, dann
    `python blender/build_models.py blender/kits.json blender/MapModels` (braucht `pip install bpy numpy`).
- **Eier und Pets:** Formen in `Builders/EggBuilder.luau` und `Builders/Pets/<Welt>.luau`, gemeinsame Teile (Augen, Beine,
  Flügel) in `Builders/PetParts.luau`, Baukasten in `Builders/Sculpt.luau`. `src/server/CreatureBake.luau` verschmilzt Eier, Angeln, Gehege und Teiche nach dem Start im Hintergrund zu wenigen
  Bauteilen. Bis eine Figur fertig ist, zeigt das Spiel eine gröbere Fassung.
- **Runde Pets:** Pets baut jeder Client selbst aus Kugeln und Stäben, der Server schickt nur einen unsichtbaren Ursprung (`PetBuilder.Shell`).
  Es gibt zwei Fassungen: nah (im Schnitt 335 Teile) und fern (112). `client/WorldAnimator.luau` wechselt je nach Entfernung; ruckelt es, oben in der
  Datei `NEAR_COUNT` und `FAR_COUNT` senken. Nach Änderungen an `Builders/Pets` einmal `lune run tests/petparts` starten, das berechnet neu,
  welche Teile man sieht (`Builders/PetVisible.luau`).
  - Optional mit Kantenfasen und weichen Schatten: `blender/EggModels.fbx`, `blender/RodModels.fbx` und `blender/PenModels1.fbx` bis `PenModels4.fbx`
    importieren und nach `ServerStorage` ziehen, Namen nicht ändern. `Turn` funktioniert wie bei der Map.
  - Neu erzeugen: `python blender/build_models.py blender/eggs.json blender/EggModels`, Angeln: `blender/rods.json blender/RodModels`,
    Gehege: `blender/pens.json blender/PenModels1 1/4` (bis `4/4`).
- **Gehege:** Preis, Plätze und Größe je Stufe in `Config/Pen.luau`, das Aussehen unter derselben Id in `Builders/PenShapes.luau`.
  Vorne bleibt das Gehege stehen, es wächst nach hinten und zur Seite (höchstens 60 Studs, sonst berührt es den Teich daneben).
- **Trainings-Teiche:** Wer vor seinem Teich auf *Trainieren* drückt, angelt von selbst weiter und bekommt alle 5 Sekunden Kraft (`Training.Seconds` in `Config/Game.luau`): `Strength` des Teichs mal
  `Multiplier` der Angel (Holz-Angel am ersten Teich: 20 je Durchgang), dazu Rebirth-Bonus und 2x-Pass. Die 20 Stufen stehen in `Config/Ponds.luau`, das Aussehen
  unter derselben Id in `Builders/PondShapes.luau` (Becken) und `Builders/PondGuardians.luau` (Figur dahinter). Der Teich bleibt beim Rebirth erhalten.
- **Upgrade-Schilder:** Gehege, Teich und Brutplatz haben kein Fenster, sondern je ein Schild zum Anklicken. Aufbau in `server/UpgradeSign.luau`, Klick in
  `client/UpgradeSigns.luau`, Position und Grösse in `Config/Map.luau` (`Map.SignCFrame`, `Map.Sign`).
- **Laufende Pets:** Gangart je Pet (hüpfen, rennen, fliegen, schweben ...) und Tempo in `Config/Movement.luau`. Die Wege berechnet `PetPath.luau`
  aus der Serverzeit; Hindernisse erkennt es selbst an der Form des Geheges. Neue Pets dort eintragen, sonst laufen sie mit `Walk`.
- **Platzieren:** Hotbar in `client/Hotbar.luau`: Pet oder Ei auswählen, dann ins Gehege oder auf den Brutplatz klicken; der Server prüft in `PenService.luau`.
  Sollen geschlüpfte Pets von selbst ins Gehege, `AutoPlacePets` in `Config/Game.luau` auf `true` setzen.
- **Neue Welt:** Eintrag in `Config/Zones.luau`, `Config/Eggs.luau`, sechs Pets in `Config/Pets.luau` und eine Datei in `Builders/Pets`, Verzierung im
  `EggBuilder` und ein Eintrag in `Scenery.Biomes` samt `Scenery.Landmarks`; `LakeLength` in `Config/Map.luau` anpassen.
- **Ruckelt es auf dem Handy?** `Detail` in `Config/Map.luau` von `1` auf `0.5` stellen.
- **Aussehen der Welten:** Farben, Bäume und Wahrzeichen in `src/server/Scenery.luau` (`Scenery.Biomes`),
  Masse und Positionen in `Config/Map.luau`. Zuckerstangen, Schneemänner und Girlanden stehen in `plaza()` im `MapBuilder`.
- **Map von Hand bearbeiten:** in Studio in der Command Bar
  `require(game.ServerScriptService.Server.MapBuilder).Build()` ausführen, ändern, speichern.
  Gibt es `workspace.Map`, wird sie nicht mehr neu erzeugt.
- **Echter Noppen-Look:** `docs/noppen.png` als Decal zu Roblox hochladen und die Bild-ID bei `StudTexture` in
  `Config/Map.luau` eintragen (`rbxassetid://…`). Ohne Textur liegen einfache Noppen-Parts auf der Wiese.
- **Eigene Sounds:** `Config/Sounds.luau`, z. B. `rbxassetid://123`.
- **Admin-Panel:** Knopf rechts im Spiel oder Taste P. Admin ist, wem das Spiel (oder die Gruppe) gehört, dazu die `UserIds` in `Config/Admin.luau`;
  in Studio ist es jeder. Der Server prüft das bei jeder Aktion (`server/AdminService.luau`). Events, Tageszeit und Schwerkraft gelten nur für den
  Server, auf dem man gerade ist. Fenster: `client/UI/AdminPanel.luau`, Fliegen und Tempo: `client/AdminTools.luau`, Eier-Regen: `client/EventFx.luau`,
  Wetter, Disco, Feuerwerk und Meteore: `client/ShowFx.luau`. Vergebene Titel (`Titles`) stehen im
  Spielstand, über dem Kopf und im Chat (`client/ChatTitles.luau`). Die Boni je Titel stellt
  man im Panel ein (gespeichert unter `Shared_TitlePerks`), Startwerte sind `Perks`. Titel, Grössen, Wetter und Faktoren stehen in `Config/Admin.luau`.
- **Spielstände zurücksetzen:** einzelne Spieler im Admin-Panel, alle zusammen: `StoreName` in `Config/Game.luau` ändern.

## Tests

Benötigt [Lune](https://github.com/lune-org/lune) (0.10.x):

```
lune run tests/logic    # Formeln, Chancen, Balancing-Bot
lune run tests/server   # Server-Ablauf inkl. Speichern, Lock, Käufe; schneller in vier Teilen gleichzeitig: welt, extras, ablauf, admin
lune run tests/client   # jedes UI-Fenster und die Schlupf-Animation; schneller in zwei Teilen gleichzeitig: reveal, rest
```
