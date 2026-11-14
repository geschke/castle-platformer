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
  `size`): melden `GameState.player_hurt(reset = true)`. **Fallschaden** meldet `player_hurt(false)`
  (`FALL_DAMAGE_HEIGHT` in `player.gd`, gemessen vom höchsten Punkt seit Boden/Klettern).
  `main.gd` entscheidet: Leben abziehen (nur wenn der Modus es will), bei `reset` Abblenden und
  Neustart an der sicheren Position (Raum wird nicht neu gebaut), bei 0 Leben Game Over.
  Nach Fallschaden bleibt die Figur, wo sie gelandet ist. Unten aus dem Raum fallen zählt wie eine Grube.
- **Modi** stehen nur in `GameState.MODES` (Leben, ob Gefahren Leben kosten, Gegnerzahl für Schritt 3).
  `mode`, `lives` (-1 = unendlich) und `coins` sind im Spielstand; alte Stände laden als `beginner`.
  `GameState.game_over` wird nicht gespeichert und blockiert jedes Speichern (auch beim Beenden).
- **Münzen** (`coin.gd`, `scenes/coin.tscn`) wie Schlüssel über `collected_items`. HUD hört auf `stats_changed`.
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
- **Treffer durch Gegner:** `player.hit_by_enemy()` → ein Leben weg (über `player_hurt(false)`, kein
  Zurücksetzen), danach `HIT_INVULNERABLE_TIME` unverwundbar. Nach Raumwechsel, Laden und Neustart gilt
  `ENTRY_GRACE_TIME` Schonzeit. Die Figur blinkt, solange sie geschützt ist. Gefahren und Fallschaden
  ignorieren den Schutz.
- Testräume `test_climb`, `test_climb_upper`, `test_hazards` und `test_enemies` (Greybox), erreichbar über
  die Treppe „Test room“ in `room_01`; von dort Tür „Enemies“ und (oberes Stockwerk) Tür „Hazards“.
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
  Bewegung der besiegbaren Gegner ist noch nicht definiert.
- **Feste Gegner:** feste Regel, nicht besiegbar, man weicht per Timing aus. Erstes Beispiel: Spinne am Faden
  (z. B. 2 s oben, dann runter, dann zurück). Mehrere Spinnen im Raum bekommen unterschiedliche Startphasen.

### Rüstung

- Der Held findet irgendwo eine Rüstung (in einem Raum oder Geheimraum, ggf. hinter einem Schlüssel) und zieht sie an.
- Die Rüstung bleibt dauerhaft. Wo der Held sonst ein Leben verlieren würde, verliert er stattdessen die Rüstung
  (auch bei Fallgruben: Rüstung weg, Neustart an der sicheren Position).
- Später evtl.: langsamer mit Rüstung. Jetzt noch nicht.
- Zustand "gerüstet" gehört in den Spielstand.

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

## Nächste Schritte

Reihenfolge (mit Ralf abgestimmt):

1. ~~**Steuerung:** Springen nur Leertaste, Hoch/Runter-Aktionen, Leitern, Treppen, ein Beispiel-Seil. Mit Testraum.~~
   Erledigt. Tuning (`CLIMB_SPEED`, `ROPE_GRAB_DISTANCE`, `ROPE_JUMP`) nach Ralfs Spieltest.
2. ~~**Regelwerk:** Leben, Fallschaden, Fallgrube, Neustart an sicherer Position, Münzen, Anzeige, Game Over.
   Modus Entspannt/Anfänger beim Spielstart wählbar.~~ Erledigt. Offen: `FALL_DAMAGE_HEIGHT` nach Spieltest
   tunen, Extraleben ab Münzenzahl (spätere Priorität).
3. ~~**Feste Gegner:** Gegner-Plätze, Würfeln pro Raum mit Speichern, Spinne.~~ Erledigt. Offen: echte Räume
   bekommen Gegner-Plätze, sobald sie gestaltet werden. Spinnen-Timing nach Spieltest tunen.
4. **Besiegbare Gegner:** Bewegung definieren, Draufspringen, Besiegt-Speicherung.
5. **Rüstung.**
6. Danach: Hebel, Sperren, Zugbrücke, automatische Karte, fünf Level, Playtests, Sound, Windows-Export.

Grafik läuft nach Bedarf parallel (Technik und Stil stehen: gemalt, Platzhalter-Tiles). Offen: eigene Fotos als
Quellbilder, Kachel-Varianten gegen Wiederholung, restliche Räume und Geheimwand auf Kacheln umbauen,
Figur, Türen und Gegner im selben Stil.

## Umgang miteinander

Ralf schätzt Direktheit, Humor und Einfachheit. Ehrliche Einschätzungen sind erwünscht,
auch wenn eine Idee Aufwand oder Risiko hat.
