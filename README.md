# Castles and Things

Ein kleiner 2D-Plattformer für Gelegenheitsspieler: ein Schloss erkunden, Schlüssel finden, Türen
öffnen, Geheimgänge entdecken. Offline, Einzelspieler, ohne Story-Ballast.

Dies ist das **Greybox-Gerüst**: Figur, Raumsystem, Türen, Schlüssel, Geheimgang, Speichern.
Alle Flächen sind noch einfache Rechtecke. Die echte Grafik kommt später.

## Starten

1. Godot **4.7** (getestet mit 4.7.2) (Standard-Version, **nicht** die .NET-Version) von godotengine.org holen.
2. Godot starten, *Importieren*, `project.godot` wählen, mit **F5** spielen.

## Steuerung

| Aktion | Tastatur | Controller |
|---|---|---|
| Laufen | Pfeiltasten / A D | Stick / Steuerkreuz |
| Springen | Leertaste | A |
| Klettern, Treppe | Pfeil hoch/runter / W S | Stick / Steuerkreuz |
| Tür öffnen | E / Enter | X |
| Karte | Tab | Back |
| Inventar | I | Y |
| Gegenstand benutzen | U | B |
| Menü | Esc | Start |
| Schnellspeichern / -laden | F5 / F9 | – |
| Ton aus/an | M | – |
| Tastenübersicht | H | – |

**Für Tester:** **F3 zwei Sekunden halten** blendet unten links die Debug-Anzeige ein (Raumnummer und -name, Version,
Position, FPS), noch einmal halten blendet sie aus. Bitte bei Fehlermeldungen die Raumnummer nennen. In der
Entwicklungsfassung (Editor) ist sie immer an.

## Was schon geht

- Spielmodi Relaxed (unendlich Leben) und Beginner (5 Leben), Wahl beim Spielstart.
- Gefahren (Grube, Wasser, Gitter) und Fallschaden kosten ein Leben, Neustart an der letzten
  sicheren Position. Münzen, Anzeige von Leben und Münzen, Game Over. Testraum „Hazards“.
- Gegner-Plätze pro Raum, beim ersten Betreten ausgewürfelt und gespeichert. Erster fester Gegner:
  die Spinne am Faden. Schonzeit nach dem Betreten, kurze Unverwundbarkeit nach einem Treffer.
  Testraum „Enemies“.
- Laufen und Springen mit Feinschliff (Coyote-Time, Sprung-Puffer, variable Sprunghöhe).
  Alle Werte stehen als Konstanten oben in `scripts/player.gd`.
- Gebäude, im Menü bei „New Game“ wählbar. Bisher das Stadtschloss mit 13 Räumen (Keller bis Turm, dazu ein Schlosshof), drei
  Schlüsselfarben, Geheimwand, Hebel und Gitter. Wer den Schatz findet, hat das Gebäude geschafft und darf weiter
  erkunden. Dazu die Burgruine mit 25 Räumen (Zugbrücke, vier Schlüssel, dunkle Höhle mit Geheimwand, Wippe vor der Schatzkammer).
- Räume entstehen aus Textskizzen (`tools/rooms/`, Format siehe `tools/rooms/README.md`):
  `godot --headless --path . -s tools/build_rooms.gd`.
- Türen mit und ohne Schlüssel, Raumwechsel mit Überblendung.
- Leitern (auch über Raumgrenzen), Treppen und Seile. Testräume (nur beim Start aus dem Editor) über
  New Game → „Test Rooms“. Tuning-Werte (`CLIMB_SPEED`, `ROPE_GRAB_DISTANCE`, `ROPE_JUMP` …) in `scripts/player.gd`.
- Geheimgang in der Bibliothek: Er sieht aus wie eine Wand. Einfach hineinlaufen.
- Automatische Karte (Tab): besuchte Räume, Verbindungen, „?“ für noch unbekannte Ausgänge.
- Inventar (I): Leben, Münzen, Rüstung, Schlüssel und gefundene Gegenstände mit kurzem Text.

## Speichern

- **Autosave** (Standard: an): bei jedem Raumwechsel, alle 30 Sekunden und beim Beenden.
  Drei Slots rotieren, es wird immer der älteste überschrieben. Im Menü abschaltbar.
- **Manuell** jederzeit mit F5 oder über das Menü, Laden über das Menü oder F9.
- Gespeichert wird die **letzte sichere Position** (Figur stand stabil am Boden), nicht die
  aktuelle. So landet man nach dem Laden nie mitten im Sprung über einer Gefahr.
- Geschrieben wird erst in eine `.tmp`-Datei und dann umbenannt, ein Absturz beim Speichern
  zerstört keinen Spielstand.
- **Spielerprofile:** Mehrere Leute am selben Rechner spielen unter ihrem Namen (kein Passwort, nur Ordnung).
  Jeder Spieler hat einen eigenen Ordner `players/<id>/` mit Spielständen, Einstellungen und `progress.json`.
  Spieler wechseln im Hauptmenü, löschen in den Optionen des Hauptmenüs.
- Jedes Gebäude hat eigene Spielstände (`<gebäude>_manual.json`, `<gebäude>_autosave_0..2.json`).
  Geschaffte Gebäude stehen in `progress.json`.
- Das Spiel startet mit dem Titelbild (nach 30 s ohne Eingabe laufen die Credits aus `assets/ui/credits.txt`),
  eine Taste führt ins Hauptmenü. „Continue“ lädt den neuesten Stand des aktiven Spielers.
- Alles bleibt auf dem eigenen Rechner, das Spiel sendet nichts.
- Im Pausenmenü führt „Main menu“ (nach dem Speichern) zum Hauptmenü, z. B. um das Gebäude zu wechseln.
- Speicherort: `%APPDATA%\CastlePlatformer` (fester Ordnername `custom_user_dir_name` in `project.godot`, bleibt auch bei
  einem neuen Spielnamen gleich; im Editor derselbe Ordner, *Projekt → Projektdatenordner öffnen*).

## Aufbau

```
scenes/
  main.tscn            Hauptszene (Figur, Raum, Anzeige, Menü)
  player.tscn
  block.tscn           feste Fläche, Größe im Inspector einstellbar
  door.tscn            Tür: Ziel-Raum, Ziel-Spawn, optional Schlüsselfarbe
  key_pickup.tscn      Schlüssel zum Einsammeln
  secret_wall.tscn     Geheimgang (sieht aus wie Wand, ohne Kollision)
  rooms/room_XX.tscn   ein Raum pro Datei
scripts/
  autoload/            GameState (Spielstand als Daten), SaveManager, PlayerProfiles, Settings, InputSetup
tests/smoke_test.gd    automatischer Test ohne Fenster
assets/                später Grafik, Sound (mit Lizenznotiz, siehe unten)
```

## Neuen Raum anlegen

1. `scenes/rooms/room_03.tscn` kopieren, z. B. nach `room_04.tscn`.
2. Am Wurzelknoten `room_id` auf den **Dateinamen ohne Endung** setzen (`room_04`) und einen Titel vergeben.
3. Blöcke, Türen und Schlüssel aus dem Dateisystem-Dock per Drag-and-drop in den Raum ziehen.
4. In einer Tür `target_room` und `target_spawn` setzen. Der Spawn ist ein `Marker2D` unter `Spawns` im
   Zielraum, sein **Knotenname** ist der Spawn-Name. `start` ist der Standard.
5. Optional `required_key` in der Tür setzen: `red`, `blue`, `green` oder `yellow`.

Ein neues Schloss ist später einfach ein weiterer Satz Räume. Am Code ändert sich nichts.

## Grafik (Kacheln)

Räume werden im Godot-Editor mit dem TileMap-Werkzeug gemalt: Ebene `Tiles` auswählen, unten
*TileMap → Terrains*, „Stone“ oder „Wood“ wählen und malen. Kanten und Ecken setzt Godot selbst.
Die Hintergrundmauer kommt in die Ebene `Background`. Raster: 32 px.

Die Kacheln entstehen aus nahtlosen Quellbildern in `assets/tiles/src/` (`stone.png`,
`background.png`, `wood.png`, beliebige Größe, quadratisch). Bild austauschen, dann:

```
godot --headless --path . -s tools/build_tiles.gd
```

Ergebnis ist `assets/tiles/atlas.png` mit 32-px-Kacheln.

## Export (Windows, Beta)

```
./tools/export.ps1            # Godot aus -Godot, $env:GODOT oder godot im PATH
```

Baut mit dem Preset „Windows Desktop“ eine einzige `.exe` (PCK eingebettet) nach `build/CastlesAndThings-<Version>/`,
legt `LICENSE.txt`, `LICENSE-ASSETS.md`, `THIRD-PARTY.txt` (Godot-Lizenzen direkt aus der Engine, `tools/export_licenses.gd`)
und `README-PLAYER.txt` (Vorlage `tools/export/README-PLAYER.txt`, mit Ralfs Kontakt) daneben und packt
alles als `build/CastlesAndThings-<Version>-windows-x64.zip` mit `.sha256`. Die Version kommt aus
`application/config/version` in `project.godot` (steht unten rechts im Hauptmenü); `file_version`/`product_version` im
Preset müssen dazu passen (`0.1.0-beta1` → `0.1.0.1`, das Skript prüft es). Export-Vorlagen der passenden Godot-Version
müssen installiert sein (*Editor → Export-Vorlagen verwalten*). Die exe ist nicht signiert, Windows warnt beim ersten Start.

## Tests

```
godot --headless --path . -s tests/smoke_test.gd
```

Prüft Laufen, Springen, Klettern (Leiter, Seil), Treppen, Türen, Schlüssel, Geheimgang, Speichern/Laden, Autosave-Rotation und defekte Dateien.
Der Test spielt als Test-Spieler `__test__` und löscht nur dessen Ordner, echte Spielerprofile bleiben unberührt.

## Lizenz

- Code: MIT (siehe `LICENSE`).
- Grafik und Sound: jeweils mit Herkunft und Lizenz in `assets/LICENSE-ASSETS.md` eintragen.

## Nächste Schritte

1. Grafik-Test mit einem Raum: eigene Fotos von Mauerwerk, per KI verfremdet, als nahtlose Tiles.
2. Gegner und die Entspannungsstufe (gleiche Räume, keine Gegner).
3. Karte, die sich beim Erkunden füllt.
4. Fünf Level, Playtests, Sound, Windows-Export.
