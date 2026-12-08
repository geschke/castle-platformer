# Gemini prompt: stone pig (collectible curiosity item)

A small polished stone figurine, cute and a bit chunky. Reference: Ralf's own photos of the real figurine (7 views, not in the repo).
Attach: 2 or 3 of the photos (side view, front view, rear view) and, for the game style, two existing item sprites such as
`assets/items/medicine_ball_64.png` and `assets/items/rubber_duck_64.png` (enlarge them first, they are tiny) or any prop sheet.
Gemini-made assets get the Arnold note in `assets/LICENSE-ASSETS.md`.

> Create a single game item sprite in a flat cartoon style: a clean dark brown outline, simple cel shading with a light top-left edge
> and a darker bottom edge, small clean glossy highlights. Subject: the small polished stone pig from the attached photos, drawn
> as a cute collectible item. Keep its real look: a chubby little pig with a big rounded amber-brown head and a round amber-brown
> snout that sticks out and is a bit darker, a small round ear, a tiny engraved eye, a creamy white to pale pink body with a light
> back, a warm pink-brown rump, and fine black tree-like veins in the stone on the side. Short stubby legs with two little toe
> grooves on each foot, head held low. Polished gemstone look (like jasper or agate), smooth and shiny.
> Strict side view, standing on four legs, facing LEFT, full body inside the picture with a little empty space around it.
> Square picture 1024x1024. Flat solid pure magenta background (#FF00FF), no ground, no cast shadow, no text, no letters, no
> other objects, no hands.

## After generation
- Cut it out, remove the magenta (check the outline for a pink fringe), crop to the figure, centre it on a 64x64 canvas (figure about 48 px wide, feet near the bottom), save as `stone_pig_64.png`; `stone_pig_32.png` is the same scaled to 32x32.
- Look at it at real size (64 and 32 px): the head, snout and the veins must still read.
- Replace `assets/items/stone_pig_64.png` and `stone_pig_32.png` (the drawn version from `draw_items.py` `stone_pig` is the fallback); update the row in `assets/LICENSE-ASSETS.md` (Gemini, own photos as reference).
