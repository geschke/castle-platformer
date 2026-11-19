# Asset origin and licensing

Add one row for every graphic and sound as soon as the file enters the project.
This keeps a later open-source release straightforward.

Notes for AI-generated graphics:
- Only use models whose license allows redistributing the results
  (e.g. FLUX.1 [schnell], Qwen-Image: Apache-2.0). FLUX.1 [dev] is non-commercial and off limits.
- Pure prompt-to-image results are probably not copyrightable in the US.
  Using your own photos as a base and your own post-processing improves the situation.
- When using photos as a base: no people, license plates or third-party works in the picture.

| File | Type | Created with / source | Base | License | Notes |
|---|---|---|---|---|---|
| (example) `tiles/wall_01.png` | Tile | ComfyUI, FLUX.1 [schnell], img2img | own photo, castle X, 2026 | CC0 or MIT | made seamless in Krita |
| `tiles/atlas.png` | Tile shape atlas (outline, rim light, shading; no surface) | `tools/build_tiles.gd`, procedural | - | MIT (same as code) | generated automatically; the surface comes from `tiles/src/*_<tone>.png` via `tiles/tile_fill.gdshader` |
| `characters/arnold_side_full.png` | Player character | Gemini (image generator), 2026-11-14, several iterations | own photo (author: Ralf) as base | MIT (same as code). Per Gemini's statement of 2026-11-14, Google claims no ownership of the output; double-check the terms of use before release. The AI-generated part is probably not copyrightable | cut out with Python/PIL, original resolution 621x1226, basis for splitting into parts |
| `characters/arnold_side_64.png` | Player character | same as `arnold_side_full.png` | same as above | same as above | scaled to 64 px height |
| `characters/arnold_side_96.png` | Player character | same as `arnold_side_full.png` | same as above | same as above | scaled to 96 px height |
| `characters/parts/arnold_*.png` | Player character parts | cut from `characters/arnold_side_full.png` with Python/PIL/OpenCV | see `arnold_side_full.png` | same as `arnold_side_full.png` | body, arm, two legs; hidden areas painted in; pivots in `characters/parts/arnold_parts.md` |
| `characters/arnold_climb_a.png` | Player character (climbing, back view) | Gemini (image generator), 2026-11-14, reference: `arnold_side_full.png` | own photo (author: Ralf), via the side-view character | same as `arnold_side_full.png` | cut out with Python/PIL, original resolution 641x1196, same scale as `arnold_side_full.png` |
| `characters/arnold_climb_b.png` | Player character (climbing, back view) | mirrored copy of `arnold_climb_a.png` | same as above | same as above | alternate frame for the climb cycle |
| `characters/arnold_rope.png` | Player character (hanging on rope, back view) | Gemini (image generator), 2026-11-14, reference: `arnold_climb_a.png` | own photo (author: Ralf), via the side-view character | same as `arnold_side_full.png` | cut out with Python/PIL, 447x1236, same scale as the climb frames; rope grip point at x = 236, y = 0..70 (top of sprite) |
| `characters/arnold_rope_hang.png` | Player character (rope climbing, legs stretched, back view) | same image as `arnold_rope.png`, placed on a shared canvas | see `arnold_rope.png` | same as `arnold_side_full.png` | 501x1236; rope grip point at x = 264, top of sprite = top of fists; supersedes `arnold_rope.png` |
| `characters/arnold_rope_pull.png` | Player character (rope climbing, legs pulled up, back view) | Gemini (image generator), 2026-11-14, reference: `arnold_rope.png` | own photo (author: Ralf), via the side-view character | same as `arnold_side_full.png` | cut out with Python/PIL, 501x1236, same canvas, scale and grip point (x = 264) as `arnold_rope_hang.png` so the two frames can be swapped without any offset |
| `characters/arnold_rope_bent.png` | Player character (rope climbing, arms bent, legs stretched, back view) | derived from `arnold_rope_hang.png` by a vertical/horizontal warp of the arm region (Python/OpenCV) | see `arnold_rope.png` | same as `arnold_side_full.png` | body moved up 54 px toward the fists, elbows flared out; same canvas and grip point (x = 264) as the other rope frames. Gemini returned only copies of the references when asked for bent arms |
| `characters/arnold_rope_bent_tuck.png` | Player character (rope climbing, arms bent, legs pulled up, back view) | derived from `arnold_rope_pull.png` with the same warp | see `arnold_rope.png` | same as `arnold_side_full.png` | same canvas and grip point as the other rope frames |
| `tiles/src/stone_light.png` | Wall texture, light (upper rooms) | `tools/art/make_stone_texture.py` (flatten lighting, image quilting, seamless), Python/OpenCV, no AI model | own photos of castle masonry (Hochosterwitz, Klosterruine Arnoldstein; author: Ralf), raw photos not in the repo | MIT (same as code) | 640x448, tiles seamlessly; tone variant of the same base |
| `tiles/src/stone_mid.png` | Wall texture, medium dark (middle rooms) | same as `stone_light.png`, darkened | same as above | same as above | tone variant |
| `tiles/src/stone_dark.png` | Wall texture, dark (lower rooms, cellars) | same as `stone_light.png`, darkened more | same as above | same as above | tone variant |
| `tiles/src/background_light.png` | Background texture, light (upper rooms) | `tools/art/make_background_texture.py` (smooth plaster/rock areas, image quilting, seamless, darkened, calmed), Python/OpenCV, no AI model | own photos of cellar vault walls (Klosterruine Arnoldstein; author: Ralf), raw photos not in the repo | MIT (same as code) | 640x448, tiles seamlessly |
| `tiles/src/background_mid.png` | Background texture, medium dark | same as `background_light.png`, darkened | same as above | same as above | tone variant |
| `tiles/src/background_dark.png` | Background texture, dark (lower rooms, cellars) | same as `background_light.png`, darkened more | same as above | same as above | tone variant |
| `tiles/src/wood_light.png` | Wood texture (planks, horizontal grain), light | `tools/art/make_wood_texture.py` (flatten brightness, rotate, image quilting, seamless), Python/OpenCV, no AI model | own photos of old wooden doors (author: Ralf), raw photos not in the repo | MIT (same as code) | 640x448, tiles seamlessly |
| `tiles/src/wood_mid.png` | Wood texture, medium dark | same as `wood_light.png`, darkened | same as above | same as above | tone variant |
| `tiles/src/wood_dark.png` | Wood texture, dark | same as `wood_light.png`, darkened more | same as above | same as above | tone variant |
| `items/posthorn_64.png`, `posthorn_32.png`, `posthorn_256.png` | Item sprite: posthorn | `tools/art/draw_posthorn.py` (own drawing in code, no AI model, no photo) | none; deliberately not the logo of any postal company | MIT (same as code) | plain brass coiled horn |
| `items/<id>_64.png`, `<id>_32.png` (23 items: pie, chicken_leg, crank, gear, meat_hook, lantern, feather, crest, crest_a/b/c, rubber_duck, moldy_sandwich, dented_crown, left_gauntlet, stern_portrait, single_sock, usb_cable, energy_drink_can, coffee_cup, visitor_badge, salt_shaker, pewter_mug) | Item sprites | `tools/art/draw_items.py` (own drawings in code, no AI model, no photo) | none | MIT (same as code) | stylized, no real brands |
