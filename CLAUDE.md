# CLAUDE.md – Castle Platformer (Arbeitstitel)

Projektkontext für Claude. Der Besitzer heißt Ralf. Gespräch und Doku (CLAUDE.md, README): Deutsch.
**Kommentare im Quelltext: Englisch.** **Alle Ausgaben (Spieltexte, Meldungen, Logs, Test-Ausgaben): Englisch.**
Mehrsprachigkeit (i18n, Umschaltung u. a. auf Deutsch) kommt später; bis dahin reicht Englisch.
Bezeichner und Daten-IDs ebenfalls Englisch (z. B. Schlüsselfarben `red`, `blue`).

## Vision

- 2D-Plattformer für Gelegenheitsspieler, Inspiration: Midnight Mansion (Einzelentwickler-Klassiker).
- Kurze Sitzungen (10 bis 30 Minuten), keine Story, keine große Einarbeitung, faire Gegner.
- Ein großes Schloss zum Erkunden: Schlüssel und Türen, Geheimgänge, die man entdecken muss.
- Geplante Entspannungsstufe: gleiche Räume, aber ohne Gegner und Gefahren.
- Komplett offline, Einzelspieler. Kein Level-Editor für Spieler (nur für Ralf, im Godot-Editor).
- Start klein: ein Schloss, fünf Level. Weitere Schlösser später als zusätzliche Räume.
- Plattform: Windows zuerst, Mac später (nur Export-Schritt, nichts Windows-Spezifisches einbauen).
- Optik: reines 2D, altmodisch, Pixelart ist möglich, muss aber nicht sein.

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
- **Türen** (`door.gd`) kennen nur `target_room`, `target_spawn` und optional `required_key`
  (`red`, `blue`, `green`, `yellow`). Spawns sind `Marker2D` unter `Spawns`, der Knotenname ist der Spawn-Name.
- **Spielstand** liegt komplett als Daten in `scripts/autoload/game_state.gd`. Wer neuen Zustand
  einführt, muss ihn in `to_dict()` UND `from_dict()` eintragen.
- Dinge im Raum (Türen, Schlüssel, Geheimgänge) identifizieren sich über `<room_id>/<Knotenname>`.
  Knotennamen in einem Raum deshalb eindeutig lassen und nach dem Veröffentlichen nicht umbenennen.
- **Gegner werden nicht gespeichert**, sie starten beim Betreten eines Raums neu.
- Kollisionsebenen: 1 = Welt (Blöcke), 2 = Spielfigur. Bereiche (Türen, Schlüssel, Geheimgänge) prüfen Ebene 2.
- Ursprünge: `Block` und `SecretWall` = obere linke Ecke. Spielfigur, Tür und Spawn = Füße (unten Mitte).
- Kachelraster 32 px. Räume bestehen aus zwei `TileMapLayer`: `Background` (Hintergrundmauer,
  ohne Kollision) und `Tiles` (Stein und Holz als Terrain „Stone“/„Wood“, Kollision Ebene 1).
  Gemeinsames TileSet: `assets/tiles/castle_tileset.tres`. Bisher ist nur `room_01` umgebaut,
  `room_02`/`room_03` nutzen noch Greybox-Blöcke (`Block`, Rechtecke per `_draw`).
- Tiles entstehen mit `godot --headless --path . -s tools/build_tiles.gd` aus den nahtlosen
  Quellbildern in `assets/tiles/src/` (dort `.gdignore`, Godot importiert sie nicht). Ergebnis: zwei
  Atlanten mit gleichem Layout (`atlas_painted.png` 32 px, `atlas_retro.png` 16 px mit Palette, 2-fach).
  Das TileSet nur neu bauen (`-- --tileset`), wenn sich das Atlas-Layout ändert.
- **Grafik-Test läuft:** F2 schaltet im Spiel zwischen „Painted“ und „Retro“ (`main.gd`,
  `toggle_tile_style`). Das ist provisorisch und fliegt raus, sobald Ralf den Stil entschieden hat.
- `SecretWall` zeichnet noch ein Rechteck. In gekachelten Räumen muss sie später wie die Wand aussehen.

## Speichern (Entscheidungen von Ralf)

- Speichern überall möglich, Autosave als Standard, in den Optionen abschaltbar.
- Autosave: bei Raumwechsel, alle 30 s und beim Beenden. Drei rotierende Slots, der älteste wird überschrieben.
- Gespeichert wird immer die **letzte sichere Position** (Figur stand stabil am Boden), nicht die aktuelle.
- Dateien werden erst als `.tmp` geschrieben und dann umbenannt. Beim Laden wird bei Defekt auf `.tmp` zurückgegriffen.
- Nach dem Laden kein sofortiger Autosave.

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

1. Grafik-Test mit einem Raum. Technik steht (Platzhalter-Tiles, beide Stile per F2). Offen:
   eigene Fotos als Quellbilder, Stil-Entscheidung, Kachel-Varianten gegen Wiederholung,
   restliche Räume umbauen.
2. Gegner und Entspannungsstufe.
3. Karte, die sich beim Erkunden füllt.
4. Fünf Level, Playtests, Sound, Windows-Export.

## Umgang miteinander

Ralf schätzt Direktheit, Humor und Einfachheit. Ehrliche Einschätzungen sind erwünscht,
auch wenn eine Idee Aufwand oder Risiko hat.
