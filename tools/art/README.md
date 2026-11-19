# tools/art

Python helpers to make the wall textures from own photos. Not needed to run the game;
the results are checked in (`assets/tiles/src/stone_*.png`).

- `make_stone_texture.py` photos -> three seamless wall textures (light / mid / dark)
- `make_wood_texture.py` photos of old wood -> three seamless plank textures (light / mid / dark)
- `draw_posthorn.py` draws the posthorn item sprite (no photos needed)
- `draw_items.py` draws all item sprites (`assets/items/<id>_64.png`, `_32.png`); `python draw_items.py <out_dir> [id ...]`
- `make_background_texture.py` photos -> three calm, dark background textures (same tones)
- `preview_edges.py` test scene of the edge look (reference for `tools/build_tiles.gd`)
- `tilelib.py`, `quilt.py`, `edge_render.py` helpers

```
pip install numpy opencv-python
python tools/art/make_stone_texture.py assets/tiles/src PHOTO1.jpg PHOTO2.jpg
```

The raw photos stay out of the repo (`assets/tiles/photos/` is ignored).
Run the scripts from `tools/art/` or with `PYTHONPATH=tools/art`.
