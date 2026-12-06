# Raumskizzen

Textskizzen, aus denen `tools/build_rooms.gd` die Raumszenen baut:

```
godot --headless --path . -s tools/build_rooms.gd                     # baut alle fehlenden Räume
godot --headless --path . -s tools/build_rooms.gd -- --replace room_02 # baut genau diesen einen Raum neu
```

**Das Werkzeug überschreibt nie eine vorhandene `.tscn`**, außer dem einen Raum hinter `--replace`.
Nach dem Bauen ist die `.tscn` die Quelle der Wahrheit, im Godot-Editor nachbearbeiten. Wer danach
`--replace` benutzt, verliert die Änderungen aus dem Editor.

Ablage: `tools/rooms/<building>/<room_id>.txt`, der Dateiname ist die `room_id`, der Ordner das Gebäude.

**Regel:** Schlüssel, Gegenstände, Rüstung und Schatz mindestens 6 Kacheln waagerecht von jedem Spawn weg, wenn sie auf
derselben Höhe liegen (weniger als 3 Kacheln darüber oder darunter, auch oben auf einem Block, über den man springt). Münzen sind ausgenommen. Der Smoke-Test prüft es.

**Regel:** Der Spawn zu einer Tür oder Treppe steht auf derselben Kachel wie die Tür zurück (`spawn from_x at=` = `at=` der Tür).

## Aufbau

```
title: Kitchen
building: town_palace
map_cell: -1,0
number: 4
########################################
#......................................#
...                                         (23 Zeilen à 40 Zeichen)
########################################
door   ToHall   at=37,19 target=room_01/from_kitchen label="Entrance Hall"
```

Kopfzeilen: `title`, `building`, `map_cell`, `number`, optional `all_enemies: true` (Testräume) und
`dark: true` (dunkler Raum, Lichtkreis um Arnold, größer mit Laterne) und `tone: light|mid|dark|outdoor`
(Tonstufe der Mauer, Vorgabe `light`: oben hell, Erdgeschoss mittel, Keller dunkel; `outdoor` = Außenraum mit
Bruchsteinmauer und Pflaster, ohne Hintergrundmauer) und `backdrop: day` (Bild hinter allem, für Außenräume).
Kommentarzeilen beginnen mit `//`.

## Raster (ein Zeichen = eine Kachel, 32 px)

| Zeichen | Bedeutung |
|---|---|
| `.` | leer |
| `#` | Stein (Kollision) |
| `=` | Holzplattform (Kollision) |
| `H` | Leiter: jede senkrechte Folge wird eine Leiter, oben ist der Leiterkopf (von oben begehbar). Ein `H` in einer Bodenzeile ist der Schacht |
| `|` | Seil. Unten lang genug lassen: gegriffen wird nur, solange die Füße über dem Seilende sind |
| `~` `_` `x` | Wasser, Grube, Gitter (Gefahren; zusammenhängende Flächen werden ein Rechteck, unten am Raumrand abgeschnitten) |
| `S` | Geheimwand (sieht aus wie Stein, man läuft hindurch) |
| `c` | Münze |
| `%` | Pflaster (Kollision, nur mit `tone: outdoor`), schließt ohne Kante an Stein an |
| `W` | Fassade: sieht aus wie Stein, ohne Kollision (Arnold läuft davor, z. B. Gebäudewand mit Tür) |
| `/` `\` | Rampe (Treppe im Raum), 45 Grad: eine schräge Kette wird **eine** Rampe, `/` steigt nach rechts, `\` nach links. Die Zellen unter der Schräge bleiben `.` |

Die Bodenoberkante von Zeile 20 liegt bei y = 640. Ein Sprung schafft gut 3 Kacheln Höhe und
etwa 5 Kacheln Weite; breitere Lücken meldet das Werkzeug als Hinweis (kein Fehler).

## Objektzeilen

`typ Name key=value ...`, Texte mit Leerzeichen in `"..."`, `\n` = Zeilenumbruch.
`at=Spalte,Zeile` ist die Kachel, in der das Objekt steht (Füße unten in der Kachel,
Gegenstände in der Kachelmitte).

| Typ | Angaben |
|---|---|
| `door` | `target=raum/spawn`, optional `key=red`, `label="..."`, `dev_only=true` |
| `stairs` | `kind=up`/`down`, sonst wie `door` |
| `key` | `color=red` (Farben aus `GameState.KEY_COLORS`) |
| `item` | `id=...` (aus `GameState.ITEMS`) |
| `armor`, `treasure` | nur `at` (Rüstung optional `hits=5`) |
| `coin` | Münze wie `c` im Raster, für Kacheln, die ihre Fassade (`W`) behalten sollen (`c` macht die Kachel leer) |
| `lever` | optional `one_way=true` |
| `fireplace` | Füße = Mitte der Kamin-Unterkante (Kamin-Gag, braucht `firewood`, `lighter`, `fuel_can` in anderen Räumen) |
| `squirrel` | Füße, in einer Raumecke, `facing=-1` schaut nach links (zur Raummitte), optional `flee_distance`, `flee_run` |
| `cow` | Kuh-Gag, Füße = Unterkante Mitte (ca. 100 px breit, frei auf dem Boden, nicht an einer Wand), `facing=-1` gespiegelt; höchstens eine pro Gebäude |
| `chair_spot` | Stellplatz für den Klappstuhl (Rätsel), Füße = Boden, Mitte des Stuhls, optional `spot_width=64`; Absatz daneben ca. 120 bis 140 px über dem Boden (ohne Stuhl zu hoch, mit Stuhl erreichbar), der Stuhl (`item … id=folding_chair`) liegt woanders |
| `seesaw` | Wippe für den Medizinball (Rätsel): Brett auf einem Fass, `at` = Kachel, an deren linker unterer Ecke der Drehpunkt steht (Boden unter dem Fass), `direction=right` (Absatz rechts) oder `left`. Das Brett reicht 3 Kacheln zu jeder Seite; der Absatz liegt 4 Kacheln über dem Boden und beginnt genau 3 Kacheln neben `at` (bei `right` also in Spalte `at`+3). Der Ball (`item … id=medicine_ball`) liegt woanders |
| `spout` | Wasserspeier (Deko, Wasser läuft dauernd): `at` = Kachel der oberen linken Bildecke, `kind=beard`/`lion`/`pipe`, `fall=174` (px vom Auslauf bis zum Boden), optional `flip=true`. Steht vor der Fassade, keine Kollision |
| `prop` | Deko ohne Wirkung, Füße = Unterkante Mitte, `kind=spruce` (Arten in `prop.gd` `KINDS`), optional `width=960` (Bild nebeneinander wiederholt, z. B. `grass_top`, `fence_iron`), `flip=true` |
| `ramp` | flachere Treppe: `at` = Kachel, in der sie unten beginnt, `steps=4`, `step_width=64` (64 = ca. 27 Grad), `step_height=32`, `direction=right`/`left` |
| `gate` | `at` = obere linke Kachel, `size=1,5` in Kacheln, `lever=Name` oder `lever=raum/Name` |
| `drawbridge` | Zugbrücke: `at` = Kachel, in der das Scharnier steht (Scharnier = ihre untere linke Ecke, also die Oberkante des Bodens darunter), `length=256` (px), `side=right`/`left` (wohin sie heruntergelassen reicht), `lever=Name` oder `lever=raum/Name`. Hochgeklappt steht sie senkrecht am Scharnier, ohne Kollision. Die Erreichbarkeitsprüfung nimmt an, dass alles auf der Scharnier-Seite (gegenüber der Spitze) erst mit dem Hebel erreichbar ist |
| `enemy Name walker` | Füße, `direction=-1`, `speed_min`, `speed_max` |
| `enemy Name flyer` | Kachelmitte, `travel=8,0` in Kacheln, `speed`, `wait`, `phase` |
| `enemy Name spider` | Aufhängepunkt = Oberkante der Kachel, `drop` in px, `wait_top`, `wait_bottom` |
| `spawn` | Füße |
| `ladder`, `rope` | `at` = irgendeine Kachel der Leiter: gibt ihr den Namen, Leiter optional `up=raum/spawn`, `down=raum/spawn` |
| `text` | Beschriftung, `at` = obere linke Ecke, `text="..."`, optional `size=18` |

Weitere `key=value` werden als Eigenschaft des Knotens gesetzt (Typ wie im Skript).
Fehler (unbekanntes Zeichen, falsche Zeilenlänge, unbekannte Eigenschaft ...) nennen die Zeile.
