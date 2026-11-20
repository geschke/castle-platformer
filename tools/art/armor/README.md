# Arnold in armor: how the pictures were made

Source: a Gemini render of Arnold wearing armor (2026-11-20, based on the existing Arnold
pictures as reference). The renders were cut out and registered onto the old sprites with
Python/OpenCV so that every armored picture has the SAME canvas, scale and anchor as its
jacket twin (see `assets/characters/parts/arnold_parts.md`).

- `build_side.py`: splits the armored side view into `body` and `arm` (arm polygon, torso behind
  the arm filled row by row, skirt rows copied, hem cut). Expects the registered render `new_reg.png`.
- `build_legs.py`: builds `leg_near` / `leg_far` (far leg = near leg shifted +60 px, RGB x 0.85).
- Rope and ladder pictures: Gemini render, background removed by color distance, scaled/centred
  onto the canvas of the jacket picture (rope 501x1236, ladder 641x1196). The second ladder
  frame is the mirrored Gemini frame (Gemini drew both with the left arm up).
- The scripts are documentation of the cut, not a build step: the Gemini originals are not in the
  repository and the paths inside are those of the working session.
