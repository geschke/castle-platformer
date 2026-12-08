# Gemini prompt: pumpkin cushion (collectible curiosity item)

A soft cushion shaped like a pumpkin: dark olive-green fluffy bouclé (teddy) fabric, eight puffy ribs, a short curly orange-brown stem.
Reference: Ralf's own photos of the real cushion (4 views, not in the repo).
Attach: 2 or 3 of the photos (front and top views) and, for the game style, two existing item sprites such as
`assets/items/medicine_ball_64.png` and `assets/items/stone_pig_64.png` (enlarge them first, they are tiny).
Gemini-made assets get the Arnold note in `assets/LICENSE-ASSETS.md`.

> Create a single game item sprite in a flat cartoon style: a clean dark outline, simple cel shading with a light top-left edge and a
> darker bottom edge. Subject: the soft pumpkin-shaped cushion from the attached photos, drawn as a cute collectible item. Keep its real
> look: a wide, flat, puffy pumpkin with about eight rounded ribs (the vertical grooves between the ribs clearly visible), made of
> dark olive-green fluffy bouclé teddy fabric (show the fabric as small curly tufts along the edges and a soft mottled texture, not
> as a hard shiny surface), and one short, thick, slightly bent stem on top in warm orange-brown with the same curly fabric texture.
> No face, no carved eyes, it is not a jack-o'-lantern. Seen from the side, slightly from above, the whole cushion inside the
> picture with a little empty space around it, centred. Square picture 1024x1024. Flat solid pure magenta background (#FF00FF), no
> ground, no cast shadow, no text, no letters, no other objects, no hands.

## After generation
- Cut it out with `python tools/art/cut_sprite.py <image> <out_dir> pumpkin_cushion 28,50,36 58` (generic: reads the background colour from the corners, recolours the outline edge to the given dark green, centres on 64x64 and 32x32). Check the outline for a fringe.
- Look at it at real size (64 and 32 px): the ribs and the stem must still read.
- Put the files in `assets/items/`, add a row to `assets/LICENSE-ASSETS.md` (Gemini, own photos as reference).
