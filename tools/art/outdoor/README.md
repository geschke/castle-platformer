# Außenbereich – Grafik-Pipeline

Alles eigene Zeichnung/Bearbeitung, MIT. Die Urlaubsfotos (Quellen für Farbpaletten und den Berg) liegen **nicht** im Repo.

| Skript | Ergebnis |
|---|---|
| `make_outdoor_textures.py <out> <photos>` | `stone_out.png` (Bruchsteinmauer, 640×448 nahtlos), `cobble.png` (Pflaster, nahtlos). Periodische Voronoi-Steine, Palette aus Fotos gesampelt. |
| `make_outdoor_backdrop.py <out> <photos>` | Himmel+Berg aus Foto (Rohfassung, 1280×720) |
| `stylize_backdrop.py in out` | flacher "gemalter" Look → `assets/outdoor/backdrop_day.png` |
| `draw_court.py <props> <tex>` | Brunnen, Eisenzaun, Gras-Kante (Bäume dort sind veraltet) |
| `draw_trees.py <props>` | Fichte, Thuja, Laubbaum (Sommer/Herbst), Busch, Felsbrocken |

Texturgröße: Mauerstein ≈ 12 px breit, Pflasterstein ≈ 10 px (Arnold = 96 px hoch). Nicht wieder vergrößern.
Alle Props: Native + `_2x`, Anker = Unterkante Mitte.
Abendstimmung = gleiches Backdrop, Szene abdunkeln (×0.78, leicht warm) und Himmel durch Verlauf Lila→Orange ersetzen (Himmel = Pixel mit B−R > 45).
| `draw_castle_props.py <props>` | Rüstung auf Ständer (`armor_stand`), Eisenhelm-Maske (`mask_helm`, Gegenstand-Größe), Holzstapel (`woodpile`) |
| `scale_for_game.py <out>` | `stone_out_game.png`, `cobble_game.png` (1280×896, nahtlos): die Texturen auf 2/3 verkleinert für das Spiel |

**Maßstab im Spiel:** Arnold ist im Spiel 64 px hoch, nicht 96. Damit es aussieht wie die Vorschau, zeichnet `scripts/prop.gd`
die `_2x`-Bilder mit 1/3, und die Kacheln nutzen die `_game`-Texturen. Nach einer Änderung an `stone_out.png` oder
`cobble.png` also `scale_for_game.py` laufen lassen, dann `godot --headless --path . --import` und
`godot --headless --path . -s tools/build_tiles.gd -- --tileset`.
| `make_school_backdrop.py OUT.png SKY_PHOTO` | `backdrop_school.png`: flach gemalter Wolkenhimmel mit Baumstreifen für die Schule (1280×720) |
