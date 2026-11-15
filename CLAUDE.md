# CLAUDE.md – Castle Platformer (Arbeitstitel)

Projektkontext für Claude. Der Besitzer heißt Ralf. Gespräch und Doku (CLAUDE.md, README): Deutsch.
**Kommentare im Quelltext: Englisch.** **Alle Ausgaben (Spieltexte, Meldungen, Logs, Test-Ausgaben): Englisch.**
Mehrsprachigkeit (i18n, Umschaltung u. a. auf Deutsch) kommt später; bis dahin reicht Englisch.
Bezeichner und Daten-IDs ebenfalls Englisch (z. B. Schlüsselfarben `red`, `blue`).

## Vision

- 2D-Plattformer für Gelegenheitsspieler, Inspiration: Midnight Mansion (Einzelentwickler-Klassiker).
- Kurze Sitzungen (10 bis 30 Minuten), keine Story, keine große Einarbeitung, faire Gegner.
- Ein großes Schloss zum Erkunden: Schlüssel und Türen, Geheimgänge, die man entdecken muss.
  Bildschirmgroße Räume, kein Scrolling. Auch Räume im Freien (Burghof, Außenanlagen).
- Spielmodi (u. a. ein Entspannungsmodus ohne Gegner), siehe Abschnitt "Beschlossen, noch nicht gebaut".
- Komplett offline, Einzelspieler. Kein Level-Editor für Spieler (nur für Ralf, im Godot-Editor).
- Start klein: ein Schloss, fünf Level. Weitere Schlösser später als zusätzliche Räume.
- Plattform: Windows zuerst, Mac später (nur Export-Schritt, nichts Windows-Spezifisches einbauen).
- Optik: reines 2D, **zeitgemäß gemalt, keine Pixelart** (Entscheidung Ralf, 14.11.2026). Das Spiel ist
  von der Mechanik her schon retro, die Grafik darf moderner sein; Retro-Pixelart nur, weil sie gerade
  angesagt ist, will Ralf nicht. Pixelart-Variante wurde getestet und verworfen.
- Midnight-Mansion-Screenshots dienen nur als Stimmungsbild: nichts nachbauen, nicht als KI-Bildvorlage
  verwenden. Nicht jeder Raum braucht eine eigene Farbwelt, ein Tile-Satz für innen und einer für außen
  reichen als Basis.
- Setting ist eine Burg: **kein Lava, keine Lianen** (nur Seile). Gefahren sind Wasserlöcher, Fallgruben,
  dunkle Abgründe, Gitter, später evtl. Strom.

## Technik und Regeln

- Godot 4.7 (Standardversion, nicht .NET), nur **GDScript**. Kein C#.
- Nur Open-Source-Werkzeuge und -Bibliotheken. Das fertige Spiel soll als Open Source veröffentlicht werden.
- KISS: lieber die einfachste Lösung, die funktioniert. Keine Framework-Bauten auf Vorrat.
- Ralf ist Webentwickler (Backend, Datenbanken). GDScript-Eigenheiten kurz erklären, wenn sie auffallen.
- Aufgebaut und getestet wurde das Gerüst mit Godot 4.3. Ralf nutzt 4.7. Bei Warnungen oder
  geänderten Funktionen in 4.7 bitte prüfen und anpassen.
- Kein `class_name` für Querverweise zwischen Scripts. Stattdessen Gruppen (`player`, `room`) und
  Duck-Typing, das vermeidet Probleme mit dem Klassen-Cache.

## Architektur

- **Ein Raum = eine Szene** unter `scenes/rooms/<room_id>.tscn`. Dateiname = `room_id`.
- **Ein Raum = genau ein Bildschirm** (1280×720 = 40×22,5 Kacheln, `ROOM_SIZE` in `room.gd`). Es gibt keine
  Kamera und kein Scrolling, (0, 0) ist die linke obere Bildschirmecke. Der Smoke-Test prüft, dass jeder Raum passt.
- **Türen** (`door.gd`) kennen nur `target_room`, `target_spawn` und optional `required_key`
  (`red`, `blue`, `green`, `yellow`). Spawns sind `Marker2D` unter `Spawns`, der Knotenname ist der Spawn-Name.
- **Spielstand** liegt komplett als Daten in `scripts/autoload/game_state.gd`. Wer neuen Zustand
  einführt, muss ihn in `to_dict()` UND `from_dict()` eintragen.
- Dinge im Raum (Türen, Schlüssel, Geheimgänge) identifizieren sich über `<room_id>/<Knotenname>`.
  Knotennamen in einem Raum deshalb eindeutig lassen und nach dem Veröffentlichen nicht umbenennen.
- **Gegner:** Das Würfelergebnis pro Raum und besiegte Gegner werden gespeichert
  (siehe "Gegner" unten). Das ersetzt die frühere Regel "Gegner starten beim Betreten neu".
- Kollisionsebenen: 1 = Welt (Blöcke), 2 = Spielfigur. Bereiche (Türen, Schlüssel, Geheimgänge) prüfen Ebene 2.
- Ursprünge: `Block` und `SecretWall` = obere linke Ecke. Spielfigur, Tür, Treppe und Spawn = Füße (unten Mitte).
- **Aussehen der Figur** (Arnold): Kindknoten `Visual` in `scenes/player.tscn` mit `scripts/player_visual.gd`.
  Am Boden und in der Luft eine Cut-out-Puppe aus den vier Teilen (`Parts`, Gelenke an den Pivots,
  Gehzyklus über die reine Funktion `walk_pose(ph)`, Phase hängt an der gelaufenen Strecke; Sprungposen über `jump_state()`/`jump_pose()`, Körper-Pivot an der Hüfte; Sturz über
  `knockdown_pose()`, Zwischenknoten `Rig` dreht um die Füße, Sterne in `knockdown_stars.gd`).
  Leiter und Seil: Einzelbilder über die reine Funktion `frame_for(kind, distance, moving)`, Anker
  (Füße bzw. Griffpunkt am Seil) auf der Figur. Liest `facing`, `climb_kind()`, `is_on_floor()`, `ROPE_HANG`.
  Größe und Tempi als Konstanten oben im Skript. Mipmaps für `assets/characters/` sind an.
  Kletterbereich (Leiter, Seil) = obere Mitte, er reicht `height` px nach unten.
- **Treppen** nutzen `door.gd` mit `kind = stairs_up`/`stairs_down` (Szene `scenes/stairs.tscn`),
  ausgelöst mit `move_up`/`move_down`. Gleiche Daten und Schlüssel-Logik wie die Tür.
- **Leiter und Seil** sind `scenes/climbable.tscn` (`climbable.gd`, Gruppe `climbable`, `kind` = `ladder`/`rope`).
  Die Bereiche melden sich bei der Figur, die Regeln zum Greifen stehen in `player.gd` (Zustand `CLIMB`).
  Leiter am Raumrand: `exit_up_room/_spawn` bzw. `exit_down_room/_spawn`. Der Ziel-Spawn muss im
  Leiterbereich des Zielraums liegen, dann hängt die Figur bei Ankunft an der Leiter.
  Leitern brauchen einen offenen Schacht. Der Leiterkopf ist eine Einweg-Plattform (von oben trittfest),
  beim Klettern ignoriert die Figur ihn.
- **Gefahren** (`hazard.gd`, `scenes/hazard.tscn`, Ursprung oben links, `kind` = `pit`/`water`/`grate`,
  `size`): melden `GameState.player_hurt(reset = true, "hazard")`. **Fallschaden** meldet `player_hurt(false, "fall")`
  (`FALL_DAMAGE_HEIGHT` in `player.gd`, gemessen vom höchsten Punkt seit Boden/Klettern).
  `main.gd` entscheidet: Leben abziehen (nur wenn der Modus es will), bei `reset` Abblenden und
  Neustart an der sicheren Position (Raum wird nicht neu gebaut), bei 0 Leben Game Over.
  Fallschaden, der ein Leben kostet, ruft `player.knock_down(game_over)`: Steuerung aus, Arnold liegt kurz
  (Zeiten in `player_visual.gd`, `knockdown_total()`), danach `KNOCKDOWN_GRACE_TIME` Schutz. Bei Game Over
  bleibt er liegen. `reset_motion()` beendet den Sturz sofort.
  Nach Fallschaden bleibt die Figur, wo sie gelandet ist. Unten aus dem Raum fallen zählt wie eine Grube.
- **Modi** stehen nur in `GameState.MODES` (Leben, ob Gefahren Leben kosten, Gegnerzahl für Schritt 3).
  `mode`, `lives` (-1 = unendlich) und `coins` sind im Spielstand; alte Stände laden als `beginner`.
  `GameState.game_over` wird nicht gespeichert und blockiert jedes Speichern (auch beim Beenden).
- **Münzen** (`coin.gd`, `scenes/coin.tscn`) wie Schlüssel über `collected_items`. HUD hört auf `stats_changed`.
- **Rüstung** (`armor_pickup.gd`, `scenes/armor_pickup.tscn`, Ursprung Mitte, `hits` = Haltbarkeit, Standard 5):
  `GameState.armor_hits`/`armor_max` im Spielstand. Schadensgründe von `player_hurt`: `"enemy"` (Läufer, Flieger:
  `wear_armor()`), `"heavy_enemy"` (Spinne, `hit_by_enemy(true)`), `"hazard"`, `"fall"` (alle drei: `break_armor()`).
  `main._on_player_hurt` prüft die Rüstung vor den Leben. Anzeige: HUD „Armor 80%“, Stahlton und Aufblitzen
  (`ARMOR_TINT`, `flash()` in `player_visual.gd`). Liegt in `test_hazards`, `test_stomp` und `room_03`.
- **Menü** (`menu.gd`) hat die Ansichten Pause, Laden, Modus-Wahl (auch beim allerersten Start ohne
  Spielstand) und Game Over (New Game, Load, Quit ohne Autosave; Esc schließt nicht).
- **Gegner-Plätze:** Unter dem Knoten `Enemies` eines Raums liegen fertig eingestellte Gegner-Instanzen.
  Jede ist ein Platz. `room.setup_enemies(entry)` (aus `main._place_room`) behält nur die belegten und
  entfernt den Rest. Gewürfelt wird einmal beim ersten Betreten (Anzahl aus `GameState.MODES[mode]["enemies"]`,
  nur Plätze mit mindestens `MIN_ENEMY_DISTANCE` px horizontalem Abstand zum Eingang) und das Ergebnis
  steht in `GameState.enemy_rolls` (im Spielstand). Zufall über `GameState.rng` (im Test seedbar).
  Im Modus Entspannt gibt es nie Gegner. Testräume setzen `all_enemies = true` (alle Plätze belegt).
- **Spinne** (`spider.gd`, `scenes/spider.tscn`): fester Gegner, Ursprung = Aufhängepunkt. Position rein aus
  der Zeit (oben warten, runter, unten warten, rauf), `phase = -1` verteilt die Startphasen automatisch.
  Nur der Körper trifft.
- **Läufer** (`walker.gd`, `scenes/walker.tscn`, CharacterBody2D, Ursprung = Füße): besiegbar, läuft in Richtung
  `direction` und dreht an Wänden und Kanten um (Strahl vor den Füßen), fällt also nie in Gruben. Tempo: Der Raum
  würfelt beim ersten Betreten pro Läufer einen Wert aus `speed_min`..`speed_max` (Standard 40..100) und speichert
  ihn in `GameState.enemy_speeds` (Spielstand). Danach bleibt es fest (Abwechslung, aber planbar).
  Kollidiert nur mit der Welt, die Figur läuft durch ihn hindurch.
- **Flieger** (`flyer.gd`, `scenes/flyer.tscn`, Ursprung = Startpunkt): besiegbar, pendelt rein aus der Zeit
  zwischen Start und Start + `travel` (waagerecht, senkrecht oder schräg), optional `wait` an den Enden.
- **Draufspringen** (bewusst großzügig, Ralf: senkrecht-von-oben-Pflicht frustriert): Besiegbare Gegner rufen bei
  Kontakt `player.touch_enemy(bottom_y)`. Fällt die Figur (oder fiel sie vor höchstens `STOMP_GRACE_TIME`) und
  sind die Füße nicht unter der Unterkante des Gegners (+ `STOMP_TOLERANCE`), ist er besiegt, auch schräg oder
  seitlich-tief getroffen (reine Funktion `is_stomp()`). Sie federt ab (`STOMP_BOUNCE`, mit gehaltener Leertaste
  ein voller Sprung). Ein Leben kostet nur Hineinlaufen am Boden oder Hineinspringen von unten. Draufspringen
  geht auch während der Schutzzeit. Besiegt: `room.enemy_defeated()` speichert `<room_id>/<Knotenname>` mit
  Münzposition in `GameState.defeated_enemies` und lässt eine Münze `<Knotenname>Coin` herausspringen: Sie hüpft
  hoch, landet auf dem Boden darunter (Strahl nach unten, ohne Boden bleibt sie an Ort und Stelle) und ist erst
  nach der Landung einsammelbar (`coin.drop()`). Gespeichert wird der Landeplatz.
  `setup_enemies()` entfernt Besiegte und legt nicht eingesammelte Münzen wieder hin.
- **Treffer durch Gegner:** `player.hit_by_enemy()` → ein Leben weg (über `player_hurt(false, "enemy")`, kein
  Zurücksetzen), danach `HIT_INVULNERABLE_TIME` unverwundbar. Nach Raumwechsel, Laden und Neustart gilt
  `ENTRY_GRACE_TIME` Schonzeit. Die Figur blinkt, solange sie geschützt ist. Gefahren und Fallschaden
  ignorieren den Schutz.
- Testräume `test_climb`, `test_climb_upper`, `test_hazards`, `test_enemies` und `test_stomp` (Greybox),
  erreichbar über die Treppe „Test room“ in `room_01`; von dort Tür „Enemies“ (dort rechts Tür „Stomp“)
  und (oberes Stockwerk) Tür „Hazards“.
- Kachelraster 32 px. Räume bestehen aus zwei `TileMapLayer`: `Background` (Hintergrundmauer,
  ohne Kollision) und `Tiles` (Stein und Holz als Terrain „Stone“/„Wood“, Kollision Ebene 1).
  Gemeinsames TileSet: `assets/tiles/castle_tileset.tres`. Bisher ist nur `room_01` umgebaut,
  `room_02`/`room_03` nutzen noch Greybox-Blöcke (`Block`, Rechtecke per `_draw`).
- Tiles entstehen mit `godot --headless --path . -s tools/build_tiles.gd` aus den nahtlosen
  Quellbildern in `assets/tiles/src/` (dort `.gdignore`, Godot importiert sie nicht). Ergebnis:
  `assets/tiles/atlas.png` (32-px-Kacheln). Das TileSet nur neu bauen (`-- --tileset`), wenn sich das
  Atlas-Layout ändert.
- `SecretWall` zeichnet noch ein Rechteck. In gekachelten Räumen muss sie später wie die Wand aussehen.

## Speichern (Entscheidungen von Ralf)

- Speichern überall möglich, Autosave als Standard, in den Optionen abschaltbar.
- Autosave: bei Raumwechsel, alle 30 s und beim Beenden. Drei rotierende Slots, der älteste wird überschrieben.
- Gespeichert wird immer die **letzte sichere Position** (Figur stand stabil am Boden), nicht die aktuelle.
- Dateien werden erst als `.tmp` geschrieben und dann umbenannt. Beim Laden wird bei Defekt auf `.tmp` zurückgegriffen.
- Nach dem Laden kein sofortiger Autosave.
- Dass man nach einem Verlust den letzten Autosave laden kann, ist bewusst akzeptiert ("der Umweg ist der Preis").
- Im Game Over wird nicht autogespeichert, sonst würde der Umweg über den Autosave zerstört.

## Beschlossen, noch nicht gebaut

Design-Entscheidungen von Ralf (14.11.2026). Reihenfolge der Umsetzung siehe "Nächste Schritte".
Spieltexte, Meldungen und Bezeichner bleiben Englisch (siehe oben).

### Steuerung (gebaut)

| Aktion | Tasten |
|---|---|
| Laufen | links/rechts, A/D, Stick |
| Springen | **nur Leertaste** (Controller: A). Pfeil hoch und W springen NICHT mehr, sie sind fürs Klettern frei |
| Klettern, Treppe | hoch/runter, W/S, Stick |
| Tür öffnen | E oder Enter (Controller: X) |

Umgesetzt in `scripts/autoload/input_setup.gd` (Aktionen `move_up`, `move_down`).

### Verbindungen zwischen Räumen und Klettern (gebaut bis auf Hebel, Sperren, Zugbrücke)

- **Tür:** E/Enter, wie gebaut. Optional mit Schlüssel.
- **Treppe:** eine Markierung im Raum. Nur hoch/runter auf dem Cursor löst sie aus, links/rechts bleibt
  normales Laufen. Führt in einen anderen Raum. Gleiche Daten wie die Tür (Ziel-Raum, Ziel-Spawn, optional Schlüssel).
- **Leiter:** Davorstehen, hoch/runter drücken, klettern. Kein Anspringen. Innerhalb eines Raums ein Kletterbereich.
  Eine Leiter am Raumrand führt beim Erreichen des Endes in den nächsten Raum.
- **Seil:** In der Luft anspringen (Richtung + Leertaste) und festhalten, loslassen mit Sprung zur Seite.
  Wann genau die Figur zupackt, soll ein einstellbarer Wert sein und beim Spielen getunt werden.
- Leiter und Seil sind technisch beide ein Kletterbereich, nur die Regel zum Festhalten unterscheidet sich.
- **Lesbarkeitsregel:** Alles, was Räume verbindet (Tür, Treppe, Leiter), sieht einladend und gestaltet aus.
  Eine Gefahr (Fallgrube, Wasserloch) ist ein düsteres Nichts am unteren Rand und hat nie eine Leiter oder Treppe.
- Wer in eine Grube fällt, landet NICHT in einem Keller. Keller erreicht man nur über Treppen und Leitern.
- Weitere Bausteine: **Hebel und Sperren** (Zustand wird gespeichert), **Zugbrücke** (Plattform, per Hebel hoch/runter).

### Leben, Gefahren, Fallschaden

- Standard: 5 Leben. Ab einer bestimmten Münzenzahl später ein Extraleben (spätere Priorität).
- Fallschaden: Wer von zu hoch stürzt, verliert ein Leben. Die Höhe ist ein einstellbarer Wert.
- Fallgrube, Wasserloch, Gitter: Leben verloren, Neustart an der letzten sicheren Position.
- **Bei 0 Leben ist das Spiel zu Ende** (Game Over, außer im Modus Entspannt). Game-Over-Bildschirm
  mit New game, Load, Quit. Im Game Over kein Autosave.
- **Münzen:** werden gezählt, angezeigt und gespeichert. Geldsäcke und Schriftrolle erst später.
- **Karte:** füllt sich beim Betreten der Räume automatisch (kein Zeichnen). Dafür bekommt jeder Raum später eine Kartenposition.

### Spielmodi

- Der Modus wird beim Spielstart gewählt, im Spielstand gespeichert und nicht mitten im Spiel gewechselt
  (später evtl. nur Wechsel zu leichter, noch nicht entschieden).
- **Entspannt (relaxed):** keine Gegner (auch keine festen), unendlich Leben mit Unendlich-Anzeige. Feste Hindernisse
  wie Fallgruben sind da, kosten aber kein Leben, man wird nur zurückgesetzt.
- **Anfänger (beginner):** 0 bis 4 Gegner pro Raum (feste und besiegbare zusammen).
- Später: Fortgeschritten (5 bis 10) und Experte (10 bis 20). Zahlen sind beliebig und werden an einer einzigen Stelle gepflegt.
- Zuerst werden nur Entspannt und Anfänger gebaut.

### Gegner

- Jeder Raum hat feste **Gegner-Plätze**, jeder Platz hat eine Art (Läufer, Flieger, Spinne am Faden ...).
  Der Modus bestimmt nur, wie viele Plätze belegt werden. Mehr als die vorhandenen Plätze gibt es nie,
  dadurch überlagern sich nie zwei Gegner an einer Stelle. Zufallsauswahl mit Mindestabstand zum Eingang,
  nach dem Betreten kurze Schonzeit.
- **Der Wurf passiert einmal pro Raum beim ersten Betreten und wird im Spielstand gespeichert**
  (welche Plätze belegt sind, welche Gegner besiegt sind). Neuladen würfelt nicht neu.
- **Besiegbare Gegner** (Mario-Prinzip): Von oben draufspringen besiegt sie, von der Seite berührt kostet ein Leben.
  Großzügige Trefferfläche, nach einem Treffer kurz unverwundbar. Besiegte bleiben besiegt, auch bei Rückkehr in den Raum.
  Ein besiegter Gegner hinterlässt eine Münze (Motivation, ihn zu besiegen statt nur drüberzuspringen).
  Bewegung planbar, nie auf die Figur zu: **Läufer** (hin und her, dreht an Kanten und Wänden) und
  **Flieger** (pendelt auf fester Bahn). Beide besiegbar durch Draufspringen.
- **Feste Gegner:** feste Regel, nicht besiegbar, man weicht per Timing aus. Erstes Beispiel: Spinne am Faden
  (z. B. 2 s oben, dann runter, dann zurück). Mehrere Spinnen im Raum bekommen unterschiedliche Startphasen.

### Rüstung (gebaut, Regeln von Ralf 15.11.2026)

- Der Held findet irgendwo eine Rüstung (in einem Raum oder Geheimraum, ggf. hinter einem Schlüssel) und zieht sie an.
- Eine normale Rüstung hält **5 Treffer** von Läufern oder Fliegern, jeder kostet 20 % Härte, Leben bleiben.
  Danach ist sie verbraucht und **endgültig weg**: neue suchen oder ohne weiterspielen.
- **Komplett weg** (Leben bleiben) bei: Spinne (gefährlicherer Gegner), Grube/Wasser/Gitter (Neustart an der
  sicheren Position) und Fallschaden (ein schwerer Mann in Rüstung knallt erst recht auf, kein Umfallen).
- Draufspringen nutzt die Rüstung nicht ab. Im Modus Entspannt verliert sie nie etwas.
- Neue Rüstung bei angeschlagener: Arnold zieht sie an (wieder 100 %). Bei voller bleibt die neue liegen.
- Später evtl.: langsamer mit Rüstung, echte Grafik als Overlay. Jetzt noch nicht.

## Grafik und Lizenzen

- Eigene Fotos (Mauerwerk, Stein, Holz) als Vorlage, per KI verfremdet. Figur und Gegner müssen anders entstehen.
- KI-Modelle nur mit Lizenz, die die Weitergabe der Ergebnisse erlaubt (z. B. FLUX.1 [schnell], Qwen-Image,
  Apache-2.0). **FLUX.1 [dev] nicht verwenden** (nicht-kommerziell).
- Keine Personen, Kennzeichen oder fremde Werke in den Vorlagefotos.
- Jedes Asset in `assets/LICENSE-ASSETS.md` eintragen (Herkunft, Modell, Vorlage, Lizenz).
- Code unter MIT (`LICENSE`).

## Tests

```
godot --headless --path . -s tests/smoke_test.gd
```

- `godot` ist bei Ralf eine `godot.cmd`, die auf die `_console`-Exe zeigt. Die Datei **nicht umbenennen**,
  der Starter sucht sich die normale exe über seinen eigenen Namen.
- Der Test **löscht die Spielstände** im `user://`-Ordner des Projekts.
- Nach jeder Änderung an Raumwechsel, Speichern oder Spielstand den Test laufen lassen und bei neuen
  Funktionen einen passenden Abschnitt ergänzen.
- Den Spielspaß kann der Test nicht prüfen. Spielgefühl, Optik und Timing testet Ralf selbst.

## Figur Arnold einbauen (aktueller Auftrag)

Die Spielfigur heißt **Arnold**: ein gelangweilt-sympathischer Wanderer in gelber Regenjacke, olivgrünem
Fischerhut und mit kleinem Tagesrucksack (Anti-Held, knuffig). Die Grafik liegt fertig in `assets/characters/`
und ist committet. Sie ersetzt das gelbe Platzhalter-Rechteck, das bisher in `Player._draw()` gezeichnet wird.
Ralf will vor allem **sehen, wie die Figur im Spiel wirkt**. Ob es gut aussieht, kann nur er beurteilen
(du kannst das Spiel nicht ansehen), also halte alle Größen und Tempi in Konstanten am Anfang des Skripts
und sag ihm am Ende, worauf er beim Testen achten soll.

### Vorhandene Dateien (`assets/characters/`)

| Datei | Größe | Inhalt |
|---|---|---|
| `arnold_side_full.png` | 621 x 1226 | Seitenansicht, schaut nach **rechts**. Fußlinie (Bodenkontakt) bei y = 1215, Körpermitte bei x ≈ 310 |
| `arnold_side_64.png`, `arnold_side_96.png` | vorskaliert | gleiche Figur in 64 bzw. 96 px Höhe (Ausweichlösung, falls die Verkleinerung unscharf wirkt) |
| `arnold_climb_a.png`, `arnold_climb_b.png` | 641 x 1196 | Rückansicht an der **Leiter**, B ist die Spiegelung von A (andere Hand oben). Füße am unteren Bildrand, gleicher Maßstab wie die Seitenansicht |
| `arnold_rope_hang.png`, `arnold_rope_bent.png`, `arnold_rope_bent_tuck.png`, `arnold_rope_pull.png` | alle 501 x 1236 | Rückansicht am **Seil**, vier Posen auf gemeinsamer Leinwand. Griffpunkt (Faust-Mitte am Seil) bei **x = 264, y = 0** (Oberkante). Die Bilder dürfen ohne Versatz getauscht werden |
| `parts/arnold_body.png`, `arnold_arm.png`, `arnold_leg_near.png`, `arnold_leg_far.png` | alle 621 x 1226 | Teile der Seitenansicht für die Laufanimation (Teil B), Pivots in `parts/arnold_parts.md` |

Nicht ändern: Kollisionsform (24 x 44), Physik, Steuerung, Kletterlogik. Es geht nur um die Darstellung.
Der Ursprung des Spielers bleibt an den Füßen.

### Teil A: Bilder statt Rechteck (erledigt)

1. Neuer Kindknoten `Visual` (Node2D) im `scenes/player.tscn`, dazu `scripts/player_visual.gd`.
   `_draw()`, `queue_redraw()` und `_drawn` in `player.gd` entfallen. Das Blinken in `Player._process`
   (`modulate.a`) muss weiter funktionieren (Kinder erben `modulate`).
2. **Maßstab:** Konstante `VISUAL_HEIGHT := 64.0` = Höhe der Figur in Spielpixeln, bezogen auf 1215 Quellpixel
   (Hut bis Sohle). Faktor `scale = VISUAL_HEIGHT / 1215.0` gilt für ALLE Bilder (sie sind im selben Maßstab
   erzeugt). Zum Vergleich: Tür 48 x 80, Kachel 32, Kollisionsbox 24 x 44. Der Hut ragt also etwas über die
   Kollisionsbox hinaus. Das ist gewollt, Ralf entscheidet nach dem Test, ob die Box angepasst wird.
3. **Zustände und Bilder:**
   - Normal (Boden, Sprung, Fall): `arnold_side_full.png`. Blickrichtung über `Visual.scale.x = facing * scale`
     (das Bild schaut nach rechts, links wird gespiegelt). Fußpunkt der Textur auf den Ursprung legen:
     Sprite unten mittig bei (310, 1215) verankern.
   - Leiter: abwechselnd `arnold_climb_a` und `arnold_climb_b`, Wechsel alle `LADDER_FRAME_DISTANCE := 14.0`
     Pixel vertikaler Bewegung (rauf und runter). Steht Arnold still, bleibt das letzte Bild stehen.
     Keine Spiegelung nach `facing` (Rückansicht). Horizontal auf die Leiterachse (x = 0 des Spielers) mittig setzen.
   - Seil: Zyklus aus vier Posen in dieser Reihenfolge: `hang`, `bent`, `bent_tuck`, `pull`, dann wieder `hang`.
     Ein voller Durchlauf pro `ROPE_CYCLE_DISTANCE := 40.0` Pixel Bewegung nach oben. Beim Abwärtsklettern läuft
     die Reihenfolge rückwärts. Steht Arnold still, zeigt das Bild `hang` (optional ein sanftes Schaukeln
     um +-2 Grad um den Griffpunkt, nur kosmetisch). Keine Spiegelung.
     **Anker:** Griffpunkt (264, 0) des Bildes liegt auf dem Seil, `ROPE_HANG` ist der Abstand Hände zu Füßen.
     Die Figur ist dort etwa `1236 * scale` hoch (ca. 65 px), also `ROPE_HANG` entsprechend anpassen
     (aktuell 40) und prüfen, dass Greifen, Klemmen an Seilanfang/-ende und Absprung weiter stimmen.
   - Die Posen `bent` und `bent_tuck` heben den Körper nur um ca. 54 Quellpixel (ca. 3 px im Spiel)
     Richtung Hände. Das ist Absicht und keine Positionsänderung der Figur.
4. **Texturfilter:** Das Verkleinern von 1226 auf 64 px (Faktor ca. 19) flimmert ohne Mipmaps. Mipmaps für die
   Dateien in `assets/characters/` aktivieren (`mipmaps/generate=true` in den `.import`-Dateien, danach neu
   importieren) und an den Sprites `texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` setzen. Sieht es
   trotzdem unsauber aus, die vorskalierten `arnold_side_64/96.png` verwenden und das in einem Satz melden.
   Die geänderten `.import`-Dateien mit committen.
5. **Tests:** Die Bildauswahl als reine Funktion schreiben (Eingabe Zustand, Art des Kletterziels,
   zurückgelegte Strecke, Ausgabe Texturname oder Index) und im Smoke-Test prüfen: Normal, Leiter A/B-Wechsel,
   Seil-Reihenfolge inklusive Rückwärtslauf, Stillstand. Zusätzlich prüfen, dass alle Texturen laden.
   `godot --headless --path . -s tests/smoke_test.gd` muss grün bleiben.
6. Commit auf Englisch, getrennt von Teil B.

### Teil B: Laufanimation aus Teilen (erledigt)

Ziel: Arnold schlurft beim Laufen, statt als starres Bild zu gleiten. Technik: Cut-out-Puppe aus den vier Teilen.

- Aufbau: `Visual` mit Kind `Parts` (Position so, dass der Punkt (310, 1215) der Quellbilder auf dem Ursprung
  liegt). Zeichenreihenfolge von hinten nach vorn: `leg_far`, `leg_near`, `body`, `arm`. Alle Teile haben dieselbe
  Leinwand 621 x 1226 und liegen ohne Versatz übereinander. Jedes bewegliche Teil hängt an einem Gelenkknoten
  (Node2D) an seinem Pivot, das `Sprite2D` darin hat `centered = false` und `position = -pivot`.
- Pivots (Quellpixel): `arm` (225, 640), `leg_near` (290, 925), `leg_far` (380, 925). `body` bewegt sich nur.
- Gehzyklus mit Phase `ph` (0 bis 2 Pi), der Phasenfortschritt hängt an der zurückgelegten Strecke:
  `WALK_CYCLE_DISTANCE := 60.0` Spielpixel pro voller Phase.
  - `leg_near.rotation_degrees = 24 * sin(ph)`, `leg_far.rotation_degrees = -24 * sin(ph)`
    (Achtung, Vorzeichen: Godot dreht positiv im Uhrzeigersinn. Bei einer nach rechts schauenden Figur
    schwingt ein herabhängendes Bein oder der Arm damit nach HINTEN. **Vorn = negativ.** Für den Gehzyklus ist das
    egal, weil die Beine symmetrisch schwingen, für Sprung und Sturz unten zählt es.)
  - `arm.rotation_degrees = -16 * sin(ph)` (gegenläufig zum nahen Bein)
  - Körper und Arm heben sich um `abs(sin(ph)) * 18` Quellpixel nach oben, die Beine nicht.
- Stillstand: Teile fließend (kurz) in die Ruhepose zurück, leichtes Atmen (Körper +-5 Quellpixel, langsam)
  ist willkommen. In der Luft: Ruhepose oder die Beine leicht verdreht, nichts Aufwendiges.
- Leiter und Seil bleiben bei den Bildern aus Teil A (Rückansicht).
- Winkel, Tempo und Hubhöhe sind Konstanten und werden nach Ralfs Spieltest getunt. Der Gang soll schlurfig und
  entspannt wirken, nicht sportlich.
- Test: Reine Funktion für die Gelenkwinkel zu gegebener Phase mit ein paar Stichproben. Eigener Commit.

### Danach (nicht jetzt)

Treffer-Zucken bei Gegnerkontakt, Idle-Animation (Seufzen, auf die Uhr schauen), Rüstungs-Variante als
Overlay, Staub beim Landen. Alles erst auf Ralfs Wunsch. (Sprung und Sturz: siehe nächsten Abschnitt.)

## Arnold: Sprung und Sturz (aktueller Auftrag)

Ralf hat Teil A und B getestet und findet Arnold gelungen. Jetzt fehlen zwei Animationen. Beide laufen mit der
bestehenden Puppe aus `scripts/player_visual.gd`, es gibt dafür **keine neuen Bilder**. Es geht nur um die Darstellung:
Kollision, Physik, Fallschaden-Regel und Steuerung bleiben, bis auf den kleinen Eingriff in die Spielersteuerung
bei Teil 2 (siehe dort). Ralf hat eine Vorschau der Posen gesehen (gerendert mit denselben Teilen): Wenn dein Ergebnis
davon stark abweicht, melde es ihm.

**Vorzeichen:** Godot dreht positiv im Uhrzeigersinn. Bei der nach rechts schauenden Figur schwingt ein herabhängender
Arm oder ein Bein dadurch bei positivem Winkel nach HINTEN, **vorn/oben ist negativ**. Winkel unten sind in Godot-Vorzeichen
angegeben. Korrigiere auch den Kommentar zu `AIR_LEG_*`/`WALK_*` in `player_visual.gd`, falls dort "positiv = vorwärts" steht.

### Teil 1: Sprung (Squash and Stretch) (erledigt)

Vorbereitung an der Puppe:
- Der Körper-Joint bekommt seinen Pivot an der Hüfte `HIP = Vector2(330, 925)` (bisher `Vector2.ZERO`), damit er sich um die
  Hüfte stauchen und strecken lässt (`joint.scale`). `sprite.position = -pivot` wie bei den anderen Teilen.
- Die Schulter folgt dem Körper: `arm_joint.position = HIP + (ARM_PIVOT - HIP) * body_scale + Vector2(0, drop - lift)`.
- Beine: `joint.scale = Vector2(leg_sx, leg_sy)` um den Hüftpivot. Beim Hocken (`leg_sy < 1`) müssen Körper, Arm und Beine
  um `drop = 290 * (1 - leg_sy)` Quellpixel nach unten, damit die Sohlen auf dem Boden bleiben. Bei `leg_sy >= 1` ist `drop = 0`.
- Die einfache Luftpose (`AIR_LEG_*`, `_air_amount`) wird durch das Folgende ersetzt.

Posen (Quellpixel und Grad, Godot-Vorzeichen; `bsx/bsy` = Körper-Skalierung, `lsx/lsy` = Bein-Skalierung):

| Pose | Wann | Körper | Beine | Arm | Beine drehen (near / far) |
|---|---|---|---|---|---|
| `rise` | in der Luft, `velocity.y < -120` | bsx 0.96, bsy 1.06 | lsy 1.0 | -100 (vorn hoch) | +15 / -7 (hinten nachgezogen) |
| `apex` | in der Luft, `abs(velocity.y) <= 120` | 1.0 / 1.0 | 1.0 | -70 | -10 / +6 |
| `fall` | in der Luft, `velocity.y > 120` | bsx 0.98, bsy 1.03 | 1.0 | -35 | -21 / +13 (Beine nach vorn gestreckt) |
| `land` | `LAND_SQUASH_TIME := 0.12` s nach dem Aufsetzen | bsx 1.07, bsy 0.85 | lsx 1.07, lsy 0.70 | -12 | 0 / 0 |

Dazwischen weich überblenden (`move_toward` mit kurzer Zeit, `POSE_BLEND_TIME` oder kürzer), nicht springen. Beim Wechsel von
`land` zur Ruhe läuft die Skalierung über `POSE_BLEND_TIME` zurück auf 1.
Der Absprung selbst hat **keine Verzögerung**: Der Sprung reagiert sofort, die Streckung (`rise`) beginnt mit dem Absprung.
Die Hocke gibt es also beim Landen (`land`), vor dem Absprung nicht. (Option für später, nur auf Ralfs Wunsch:
`JUMP_CROUCH_TIME := 0.06` Sekunden echte Verzögerung mit Hocke vor dem Absprung. Das würde die Physik ändern.)
Die Landung staucht stärker, je höher der Fall war: `bsy` zwischen 0.92 (kleiner Hüpfer) und 0.78 (ab `FALL_DAMAGE_HEIGHT`),
nach der Fallhöhe interpoliert. Das gilt auch im Modus Entspannt, wo es keinen Schaden gibt.

Die Armhaltung ist absichtlich nicht höher als etwa -105 Grad: Darüber liegt die Hand vor Gesicht und Hut.

Reine Funktion `jump_pose(kind: String) -> Dictionary` (Winkel, Skalierungen) und die Auswahl der Pose aus `velocity.y` und
Bodenkontakt als eigene reine Funktion, beide im Smoke-Test mit Stichproben prüfen.

### Teil 2: Sturz mit Leben verloren (Arnold liegt kurz am Boden) (erledigt)

Wann: bei **Fallschaden**, wenn der Modus Leben kostet (`GameState.hazards_cost_life()`). Im Modus Entspannt gibt es
keinen Sturz, nur die starke Landungs-Stauchung aus Teil 1. Gegnertreffer und Gefahren mit Neustart (`reset = true`)
bekommen diese Animation **nicht**. Dafür muss `player_hurt` den Grund mitliefern (z. B. zweites Argument `cause: String`
mit `"fall"`, `"enemy"`, `"hazard"`), alle Sender und Tests anpassen.

Ablauf (Konstanten oben im Skript, Zeiten in Sekunden):
1. `KNOCKDOWN_FALL_TIME := 0.20`: Arnold kippt nach hinten (auf den Rucksack). Die Puppe dreht sich um die Füße von 0 auf
   **-90 Grad** (gegen den Uhrzeigersinn, bei gespiegelter Figur dank Spiegelung automatisch richtig). Dazu ein kleiner Hüpfer
   (ca. 14 px) in der ersten Hälfte. Ease-out (sofort schnell kippen; Ease-in sah aus wie erst stehen bleiben, dann umfallen).
2. `KNOCKDOWN_LIE_TIME := 0.9`: Er liegt auf dem Rücken. Arm bei -100 Grad leicht schwingend (`+- 6` Grad), fernes Bein bei
   -12 Grad leicht zuckend. Drei kleine gelbe Sterne (Kreise, Radius 2 px, kein Bild) kreisen flach über dem Kopf
   (Bahn ca. 8 px breit, ca. 2 px hoch, ca. 5 rad/s).
3. `KNOCKDOWN_GETUP_TIME := 0.35`: Aufrichten in umgekehrter Reihenfolge (Drehung zurück auf 0, Ease-out, am Ende kurz
   `land`-Stauchung), danach normale Steuerung.

Rotation um die Füße: Zwischenknoten `Rig` im Ursprung der Figur, `Parts` liegt darin (bisher direkt unter `Visual`).
**Auf den Boden legen:** Nach der Drehung hängt der Rucksack unter dem Boden. Hebe die Puppe um
`LIE_DROP := 310 - min_x` Quellpixel (min_x = kleinstes x des Körperteils, gemessen ca. 2, also LIE_DROP etwa 308 Quellpixel,
das sind ca. 16 Spielpixel) an, mit der Drehung mitlaufend: `Rig.position.y = -LIE_DROP * abs(sin(angle))`
(in Quellpixeln, die Skalierung übernimmt `Visual`; für Zwischenwinkel nur eine Näherung, das genügt).
Prüfe im Test oder per Augenschein, dass nichts im Boden steckt und nichts schwebt.

Spiellogik dazu:
- Der Sturz-Auslöser setzt `controls_enabled = false` für die Gesamtdauer (0.20 + 0.9 + 0.35) und macht Arnold in dieser Zeit
  plus 0.5 s danach unverwundbar (Gegner dürfen ihn nicht erneut treffen). Das Blinken bei Unverwundbarkeit ist
  **während des Liegens aus**, erst nach dem Aufstehen an.
- Die Position bleibt, wo er gelandet ist (kein Neustart, kein Einblenden). Es wird weder gespeichert noch ein Autosave ausgelöst.
- Verliert er das **letzte Leben** (Game Over), bleibt Arnold liegen (kein Aufstehen), Sterne laufen weiter, das Game-Over-Menü
  öffnet sich wie bisher, spätestens nach `KNOCKDOWN_FALL_TIME`.
- Laden, Raumwechsel und Neustart setzen die Darstellung sofort zurück (`reset_motion()`), damit nie jemand liegend im
  neuen Raum steht.

Tests: reine Funktion `knockdown_pose(t)` (Winkel, Hub, Sterne sichtbar ja/nein) mit Stichproben bei t = 0, 0.2, 0.5, Ende;
Smoke-Test: Fallschaden in Modus `beginner` schaltet die Steuerung aus und nach der Gesamtdauer wieder an, in `relaxed`
bleibt sie an, bei letztem Leben bleibt sie aus. `godot --headless --path . -s tests/smoke_test.gd` muss grün bleiben.

Zwei getrennte Commits auf Englisch (Teil 1, Teil 2). Sag Ralf am Ende, worauf er beim Testen achten soll
(Sprunggefühl, Landung nach hohem Fall, Liegedauer).

## Nächste Schritte

Reihenfolge (mit Ralf abgestimmt). **Vorrang vor Schritt 4: Figur Arnold einbauen**, siehe Abschnitt oben.

1. ~~**Steuerung:** Springen nur Leertaste, Hoch/Runter-Aktionen, Leitern, Treppen, ein Beispiel-Seil. Mit Testraum.~~
   Erledigt. Tuning (`CLIMB_SPEED`, `ROPE_GRAB_DISTANCE`, `ROPE_JUMP`) nach Ralfs Spieltest.
2. ~~**Regelwerk:** Leben, Fallschaden, Fallgrube, Neustart an sicherer Position, Münzen, Anzeige, Game Over.
   Modus Entspannt/Anfänger beim Spielstart wählbar.~~ Erledigt. Offen: `FALL_DAMAGE_HEIGHT` nach Spieltest
   tunen, Extraleben ab Münzenzahl (spätere Priorität).
3. ~~**Feste Gegner:** Gegner-Plätze, Würfeln pro Raum mit Speichern, Spinne.~~ Erledigt. Offen: echte Räume
   bekommen Gegner-Plätze, sobald sie gestaltet werden. Spinnen-Timing nach Spieltest tunen.
4. ~~**Besiegbare Gegner:** Bewegung definieren, Draufspringen, Besiegt-Speicherung.~~ Erledigt (Läufer,
   Flieger, Münze beim Besiegen). Offen: Tempo, `STOMP_TOLERANCE`, `STOMP_BOUNCE` nach Spieltest tunen,
   echte Grafik.
5. ~~**Rüstung.**~~ Erledigt (5 Treffer, Spinne/Gefahr/Sturz brechen sie). Offen: echte Grafik, Tuning.
6. Danach: Hebel, Sperren, Zugbrücke, automatische Karte, fünf Level, Playtests, Sound, Windows-Export.

Grafik läuft nach Bedarf parallel (Technik und Stil stehen: gemalt, Platzhalter-Tiles). Offen: eigene Fotos als
Quellbilder, Kachel-Varianten gegen Wiederholung, restliche Räume und Geheimwand auf Kacheln umbauen,
Figur (Arnold: Grafik vorhanden, Einbau siehe Abschnitt oben), Türen und Gegner im selben Stil.

## Umgang miteinander

Ralf schätzt Direktheit, Humor und Einfachheit. Ehrliche Einschätzungen sind erwünscht,
auch wenn eine Idee Aufwand oder Risiko hat.
