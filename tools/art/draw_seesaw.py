"""Draws the seesaw pictures (castle ruin): the barrel lying on its side, seen end-on (a round lid), and the plank.
Usage: python draw_seesaw.py <out_dir>    (needs stonelib.py next to it; Pillow + numpy)
-> seesaw_barrel_2x.png (108x108, drawn at half size into a 54x54 square) and seesaw_plank_2x.png (462x20, stretched
   over the plank rectangle 231x10 at half size). The medicine ball is drawn in draw_items.py."""
import math, os, sys
from stonelib import *

WOOD = (150, 98, 56)
WOOD_HI = (194, 142, 88)
WOOD_LO = (92, 58, 34)
WOOD_DARK = (112, 72, 42)
IRON = (84, 86, 96)
IRON_HI = (140, 144, 156)


def barrel():
    sh = Sheet(108, 108, seed=21)
    cx = cy = 54
    # chime (outer rim) and the lid inside it
    outer = sh.ellipse(cx, cy, 52, 52)
    sh.part(outer, base=WOOD_DARK, hi=WOOD_HI, lo=WOOD_LO, outline=2.0, band=4.0, key="bo", lichen=False)
    # staves seen end-on: short radial ticks on the rim
    for i in range(36):
        a = i / 36 * 2 * math.pi
        sh.line([(cx + math.cos(a) * 44.5, cy + math.sin(a) * 44.5), (cx + math.cos(a) * 51, cy + math.sin(a) * 51)], WOOD_LO, 1.1, smooth=False, alpha=0.7)
    # iron band around the rim
    ring = sh.ellipse(cx, cy, 47, 47)
    inner_cut = sh.ellipse(cx, cy, 42.5, 42.5)
    from PIL import ImageChops
    band = ImageChops.subtract(ring, inner_cut)
    sh.part(band, base=IRON, hi=IRON_HI, lo=(46, 48, 58), outline=1.2, band=2.0, tex=False, lichen=False, key="bi")
    # lid: boards
    lid = sh.ellipse(cx, cy, 41, 41)
    sh.part(lid, base=WOOD, hi=WOOD_HI, lo=WOOD_LO, outline=1.4, band=3.0, key="bl", lichen=False)
    for k, x in enumerate((-26, -13, 0, 13, 26)):
        sh.line([(cx + x, cy - 41), (cx + x + (1 if k % 2 else -1), cy + 41)], WOOD_LO, 1.5, smooth=False, alpha=0.9)
    # clip the board lines to the lid: repaint the outside with the iron band edge
    sh.part(band, base=IRON, hi=IRON_HI, lo=(46, 48, 58), outline=1.2, band=2.0, tex=False, lichen=False, key="bi2")
    # nails on the board ends, a bung hole, a knot, a scratch
    for x in (-26, -13, 0, 13, 26):
        for y in (-30, 30):
            if math.hypot(x, y) < 36:
                sh.dot(cx + x + 0.5, cy + y, 1.5, (60, 52, 50))
    sh.fill(sh.ellipse(cx + 17, cy - 8, 6.5, 6.5), (40, 28, 22))
    sh.fill(sh.ellipse(cx + 17, cy - 9, 4.6, 4.6), (22, 15, 12))
    sh.fill(sh.ellipse(cx - 17, cy + 14, 3.6, 5.2, 20), WOOD_LO)
    sh.line([(cx - 8, cy - 26), (cx - 2, cy - 10), (cx - 4, cy + 4)], WOOD_LO, 1.2, alpha=0.8)
    return sh


def plank():
    sh = Sheet(462, 20, seed=23)
    body = sh.poly([(2, 3), (460, 3), (460, 18), (2, 18)])
    sh.part(body, base=WOOD, hi=WOOD_HI, lo=WOOD_LO, outline=1.4, band=3.0, key="pb", lichen=False)
    rng = sh.rng
    for k in range(16):                                     # grain
        y = 5 + rng.random() * 11
        x0 = rng.random() * 380
        sh.line([(x0, y), (x0 + 30 + rng.random() * 70, y + (rng.random() - 0.5) * 1.6)], WOOD_LO, 0.8, alpha=0.55)
    for x in (90, 300):                                     # knots
        sh.fill(sh.ellipse(x, 11, 4.2, 3.0), WOOD_LO, 0.9)
        sh.fill(sh.ellipse(x - 0.4, 10.6, 2.3, 1.6), (60, 38, 24), 0.9)
    for x in (13, 449):                                     # nails at both ends
        sh.dot(x, 6.5, 1.8, (52, 46, 46))
        sh.dot(x, 14.5, 1.8, (52, 46, 46))
    for x in (222, 240):                                    # worn patches where it rests on the barrel
        sh.fill(sh.ellipse(x, 11, 6, 6.5), (120, 82, 50), 0.35)
    return sh


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    for name, fn in (("barrel", barrel), ("plank", plank)):
        im2, _ = fn().finish()
        im2.save(f"{out}/seesaw_{name}_2x.png")
        print(name, im2.size)
