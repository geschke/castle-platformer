# Herkunft und Lizenz der Assets

Für jede Grafik und jeden Sound eine Zeile eintragen, sobald die Datei ins Projekt kommt.
Das macht eine spätere Veröffentlichung als Open Source unkompliziert.

Hinweise für KI-erzeugte Grafik:
- Nur Modelle mit Lizenz verwenden, die die Weitergabe der Ergebnisse erlaubt
  (z. B. FLUX.1 [schnell], Qwen-Image: Apache-2.0). FLUX.1 [dev] ist nicht-kommerziell und tabu.
- Reine Prompt-Bilder sind in den USA vermutlich nicht urheberrechtlich schützbar.
  Eigene Fotos als Vorlage und eigene Nachbearbeitung verbessern die Lage.
- Bei Fotos als Vorlage: keine Personen, Kennzeichen oder fremde Werke im Bild.

| Datei | Typ | Erzeugt mit / Quelle | Vorlage | Lizenz | Anmerkung |
|---|---|---|---|---|---|
| (Beispiel) `tiles/mauer_01.png` | Tile | ComfyUI, FLUX.1 [schnell], img2img | eigenes Foto, Burg X, 2026 | CC0 oder MIT | nahtlos gemacht in Krita |
| `tiles/src/stone.png` | Quellbild | Platzhalter, erzeugt von `tools/build_tiles.gd` | – | MIT (wie Code) | wird durch eigenes Foto ersetzt |
| `tiles/src/background.png` | Quellbild | Platzhalter, erzeugt von `tools/build_tiles.gd` | – | MIT (wie Code) | wird durch eigenes Foto ersetzt |
| `tiles/src/wood.png` | Quellbild | Platzhalter, erzeugt von `tools/build_tiles.gd` | – | MIT (wie Code) | wird durch eigenes Foto ersetzt |
| `tiles/atlas_painted.png`, `tiles/atlas_retro.png` | Tile-Atlas | `tools/build_tiles.gd` aus `tiles/src/` | siehe Quellbilder | wie Quellbilder | automatisch erzeugt |
