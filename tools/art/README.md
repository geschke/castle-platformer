# tools/art

Python helpers to make the wall textures from own photos. Not needed to run the game;
the results are checked in (`assets/tiles/src/stone_*.png`).

- `make_stone_texture.py` photos -> three seamless wall textures (light / mid / dark)
- `make_wood_texture.py` photos of old wood -> three seamless plank textures (light / mid / dark)
- `draw_posthorn.py` draws the posthorn item sprite (no photos needed)
- `draw_items.py` draws all item sprites (`assets/items/<id>_64.png`, `_32.png`); `python draw_items.py <out_dir> [id ...]`
- `draw_walkers.py` draws the walker enemies (frog and toad, 4 walking frames each) into `assets/enemies/`; `python draw_walkers.py <out_dir>`
- `draw_flyers.py` draws the flyer enemies (moth_jagged, moth_cave, hornet; 4 wing-beat frames each, native + `_2x`) into `assets/enemies/`; needs `draw_doors.py` in the same folder; `python draw_flyers.py <out_dir>`
- `draw_spiders.py` draws the spider enemy (cross, widow, cave; 4 leg frames each, native + `_2x`) into `assets/enemies/`; needs `draw_doors.py` in the same folder; `python draw_spiders.py <out_dir>`
- `draw_hearth.py` draws the fireplace gag into `assets/props/` (fireplace in 3 states, fire loop, flash fire, glow, squirrel idle/run); needs `draw_doors.py` in the same folder; `python draw_hearth.py <out_dir>`. The three items (`firewood`, `lighter`, `fuel_can`) come from `draw_items.py`.
- `draw_spouts.py` draws the three water spouts into `assets/props/` (`python draw_spouts.py <out_dir>`; needs `stonelib.py` next to it, Pillow and numpy)
- `draw_drawbridge.py` draws the drawbridge pictures (deck, chain tile, pulley block) into `assets/props/` (`python draw_drawbridge.py <out_dir>`; needs `stonelib.py` next to it, Pillow and numpy). Reference: Ralf's photos of the Hochosterwitz gate (not in the repo)
- `gemini_prompts_lindwurm.md` prompt and references (`lindwurm_ref/`) for the Lindwurm statue, made with Gemini
- `draw_doors.py` draws the 11 door sprites (closed and open, 1x and 2x), the two gate tiles and `doors.json` into `assets/doors/`; `python draw_doors.py <out_dir>`
- `draw_keys_coins.py` draws the four key sprites and the 8-frame spinning coin into `assets/items/` (needs `draw_doors.py` next to it); `python draw_keys_coins.py <out_dir>`
- `make_background_texture.py` photos -> three calm, dark background textures (same tones)
- `make_school_textures.py` photos of the school and its building site -> seamless school textures (`assets/tiles/src/school_<name>_<light|mid|dark>.png`: brick, exposed aggregate concrete, white tiles, hexagonal pavers, yard concrete, asphalt, wood chips, tarp); `python make_school_textures.py PHOTO_DIR OUT_DIR [name ...]`
- `clean_school_brick.py` cleans up `school_brick` after `make_school_textures.py brick`: paints out dark spots and twigs, brightens, derives mid/dark from light (0.78 / 0.58); `python clean_school_brick.py IN_DIR OUT_DIR`
- `make_interior_textures.py` invented, plain school interior textures (plaster, linoleum, toilet tiles, ceiling, blackboard, wood floor), no photos needed; `python make_interior_textures.py OUT_DIR`
- `make_gym_textures.py` photos of the gym facade -> `school_gym_fascia_*` (brown band), `school_gym_panel_*` (white panels), `school_gym_glow_*` (glowing ribbed wall); `python make_gym_textures.py PHOTO_DIR OUT_DIR [name ...]`
- `draw_school_doors.py` draws the 15 school doors; run it with `--merge-json assets/doors/doors.json`, because `draw_doors.py` alone rewrites `doors.json` without the school entries
- `make_far_leg.py` rebuilds Arnold's far leg (`characters/parts/` and `armor/parts/arnold_leg_far.png`) from the near leg, shifted to the far hip (90 px) and darkened; needs OpenCV; `python make_far_leg.py CHARACTERS_DIR OUT_DIR`
- `preview_edges.py` test scene of the edge look (reference for `tools/build_tiles.gd`)
- `tilelib.py`, `quilt.py`, `edge_render.py` helpers

```
pip install numpy opencv-python
python tools/art/make_stone_texture.py assets/tiles/src PHOTO1.jpg PHOTO2.jpg
```

The raw photos stay out of the repo (`assets/tiles/photos/` is ignored).
Run the scripts from `tools/art/` or with `PYTHONPATH=tools/art`.
