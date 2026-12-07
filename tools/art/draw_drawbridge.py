"""Draws the drawbridge pictures (castle ruin), after Ralf's photos of the Hochosterwitz bridge gate.
Usage: python draw_drawbridge.py <out_dir>    (needs stonelib.py next to it; Pillow + numpy)
All files are 2x pictures, drawn at half size in the game.
-> drawbridge_deck_2x.png    512x28  side view of the bridge for length 256 (hinge at the LEFT end, flip for side=left,
                                      stretched horizontally for other lengths). Top 8 px: plank ends with growth rings,
                                      below: the long side beam with iron straps; hinge plate left, iron shoe with ring right.
-> drawbridge_chain_2x.png   12x28   seamless vertical tile, two links (one seen flat, one edge-on). Tile it along the chain.
-> drawbridge_pulley_2x.png  80x64   iron pulley block on a timber arm, wall on the LEFT (flip for the other side).
                                      The chain leaves the wheel at CHAIN_POINT (px in this picture)."""
import math, os, sys
from PIL import Image, ImageChops
from stonelib import *

WOOD = (132, 118, 104)         # weathered grey-brown wood, like in the photos
WOOD_HI = (176, 164, 146)
WOOD_LO = (78, 70, 62)
WOOD_END = (150, 130, 104)     # cut ends are a bit warmer
IRON = (52, 50, 56)
IRON_HI = (104, 100, 106)
IRON_LO = (28, 26, 30)
RUST = (122, 70, 46)

CHAIN_POINT = (66, 44)         # pulley: where the chain leaves the wheel (2x px)
HINGE_POINT = (14, 4)          # deck: hinge pin (2x px); the top edge of the picture is the walking surface


def deck():
    sh = Sheet(512, 28, seed=31)
    # side beam
    beam = sh.poly([(0, 9), (512, 9), (512, 27), (0, 27)])
    sh.part(beam, base=WOOD, hi=WOOD_HI, lo=WOOD_LO, outline=1.4, band=2.6, key="db", lichen=False)
    rng = sh.rng
    for k in range(26):                                     # grain
        y = 11 + rng.random() * 14
        x0 = rng.random() * 440
        sh.line([(x0, y), (x0 + 30 + rng.random() * 90, y + (rng.random() - 0.5) * 1.4)], WOOD_LO, 0.8, alpha=0.5)
    for x in (140, 372):                                    # knots
        sh.fill(sh.ellipse(x, 18, 4.4, 3.0), WOOD_LO, 0.9)
        sh.fill(sh.ellipse(x - 0.4, 17.6, 2.4, 1.6), (58, 46, 38), 0.9)
    # plank ends on top (growth rings), slightly different widths
    x = 1.0
    i = 0
    while x < 511:
        w = 22 + (i * 7) % 11
        w = min(w, 511 - x)
        end = sh.poly([(x, 1.5), (x + w - 1.5, 1.5), (x + w - 1.5, 9.5), (x, 9.5)])
        sh.part(end, base=WOOD_END, hi=(196, 176, 146), lo=(96, 76, 58), outline=1.1, band=1.6, key="de%d" % i, tex=True, lichen=False)
        cx = x + w * (0.35 + 0.3 * ((i * 5) % 3) / 2)
        for r in (1.6, 3.1, 4.6):
            sh.line([(cx - r * 1.5, 5.5 + r * 0.3), (cx, 5.5 - r * 0.9), (cx + r * 1.5, 5.5 + r * 0.3)], (110, 86, 62), 0.7, alpha=0.7)
        x += w
        i += 1
    # iron straps over the beam, with rivets
    for sx in (92, 224, 356):
        strap = sh.poly([(sx, 9), (sx + 14, 9), (sx + 14, 27), (sx, 27)])
        sh.part(strap, base=IRON, hi=IRON_HI, lo=IRON_LO, outline=1.0, band=1.6, tex=False, lichen=False, key="ds%d" % sx)
        sh.fill(sh.ellipse(sx + 7, 13, 1.7, 1.7), IRON_HI)
        sh.fill(sh.ellipse(sx + 7, 23, 1.7, 1.7), IRON_HI)
    # rust trails under the straps
    for sx in (96, 228, 360):
        sh.line([(sx, 22), (sx + 0.5, 27)], RUST, 1.3, smooth=False, alpha=0.45)
    # hinge plate on the left: a long iron plate with the pin
    hinge = sh.poly([(0, 7), (40, 7), (46, 13), (40, 21), (0, 21)])
    sh.part(hinge, base=IRON, hi=IRON_HI, lo=IRON_LO, outline=1.2, band=1.8, tex=False, lichen=False, key="dh")
    sh.fill(sh.ellipse(HINGE_POINT[0] + 6, 14, 4.2, 4.2), IRON_LO)
    sh.fill(sh.ellipse(HINGE_POINT[0] + 6, 14, 2.6, 2.6), IRON_HI)
    for x in (24, 34):
        sh.fill(sh.ellipse(x, 14, 1.6, 1.6), IRON_HI)
    # iron shoe at the tip with the chain ring
    shoe = sh.poly([(470, 7), (512, 7), (512, 27), (470, 27), (476, 17)])
    sh.part(shoe, base=IRON, hi=IRON_HI, lo=IRON_LO, outline=1.2, band=1.8, tex=False, lichen=False, key="dt")
    for y in (12, 22):
        sh.fill(sh.ellipse(500, y, 1.7, 1.7), IRON_HI)
    ring = sh.ellipse(497, 5, 5.2, 5.2)
    hole = sh.ellipse(497, 5, 2.8, 2.8)
    sh.part(ImageChops.subtract(ring, hole), base=IRON, hi=IRON_HI, lo=IRON_LO, outline=0.9, band=1.2, tex=False, lichen=False, key="dr")
    return sh


def chain():
    """Seamless vertical tile 12 x 28: a flat link (an oval ring) over an edge-on link (a narrow bar)."""
    sh = Sheet(12, 28, seed=33)
    flat_o = sh.ellipse(6, 7, 4.6, 7.4)
    flat_i = sh.ellipse(6, 7, 2.2, 4.8)
    sh.part(ImageChops.subtract(flat_o, flat_i), base=IRON, hi=IRON_HI, lo=IRON_LO, outline=0.7, band=1.0, tex=False, lichen=False, key="cf")
    edge = sh.poly([(4.6, 11.5), (7.4, 11.5), (7.4, 23.0), (4.6, 23.0)])
    sh.part(edge, base=IRON, hi=IRON_HI, lo=IRON_LO, outline=0.7, band=0.9, tex=False, lichen=False, key="ce")
    # the flat link of the next tile overlaps the top/bottom: draw the top half again at the bottom for a seamless tile
    f2o = sh.ellipse(6, 21 + 14, 4.6, 7.4)
    f2i = sh.ellipse(6, 21 + 14, 2.2, 4.8)
    sh.part(ImageChops.subtract(f2o, f2i), base=IRON, hi=IRON_HI, lo=IRON_LO, outline=0.7, band=1.0, tex=False, lichen=False, key="cf2")
    sh.fill(sh.ellipse(6, 4.2, 1.0, 0.9), RUST, 0.5)
    return sh


def pulley():
    sh = Sheet(80, 64, seed=35)
    # timber arm sticking out of the wall (wall is on the left)
    arm = sh.poly([(0, 6), (62, 6), (62, 24), (0, 24)])
    sh.part(arm, base=WOOD, hi=WOOD_HI, lo=WOOD_LO, outline=1.4, band=2.4, key="pa", lichen=False)
    rng = sh.rng
    for k in range(9):
        y = 8 + rng.random() * 14
        x0 = 4 + rng.random() * 30
        sh.line([(x0, y), (x0 + 14 + rng.random() * 26, y + (rng.random() - 0.5) * 1.2)], WOOD_LO, 0.8, alpha=0.5)
    # end grain on the right face
    sh.line([(62, 8), (62, 22)], (96, 76, 58), 1.2, smooth=False, alpha=0.8)
    # iron wall plate with rivets (left edge)
    plate = sh.poly([(0, 2), (10, 2), (10, 62), (0, 62)])
    sh.part(plate, base=IRON, hi=IRON_HI, lo=IRON_LO, outline=1.2, band=1.6, tex=False, lichen=False, key="pw")
    for y in (8, 20, 32, 44, 56):
        sh.fill(sh.ellipse(5, y, 1.7, 1.7), IRON_HI)
    # iron straps around the arm
    for sx in (22, 48):
        s = sh.poly([(sx, 6), (sx + 8, 6), (sx + 8, 24), (sx, 24)])
        sh.part(s, base=IRON, hi=IRON_HI, lo=IRON_LO, outline=0.9, band=1.2, tex=False, lichen=False, key="ps%d" % sx)
    # pulley frame: two cheeks hanging from the arm and the sheave between them (side view: one cheek, the wheel in front)
    cheek = sh.poly([(48, 24), (74, 24), (76, 40), (70, 58), (52, 58), (46, 40)], smooth=False)
    sh.part(cheek, base=IRON, hi=IRON_HI, lo=IRON_LO, outline=1.3, band=1.8, tex=False, lichen=False, key="pc")
    wheel = sh.ellipse(61, 42, 12.5, 12.5)
    sh.part(wheel, base=(40, 38, 44), hi=IRON_HI, lo=IRON_LO, outline=1.2, band=2.0, tex=False, lichen=False, key="pwh")
    groove = sh.ellipse(61, 42, 9.2, 9.2)
    sh.part(groove, base=(26, 24, 28), hi=(60, 58, 62), lo=(16, 14, 18), outline=0.0, band=1.2, tex=False, lichen=False, key="pg")
    for a in (0, 60, 120):                                   # spokes
        ar = math.radians(a)
        sh.line([(61 - math.cos(ar) * 8.5, 42 - math.sin(ar) * 8.5), (61 + math.cos(ar) * 8.5, 42 + math.sin(ar) * 8.5)], IRON, 1.5, smooth=False)
    sh.fill(sh.ellipse(61, 42, 3.4, 3.4), IRON_HI)
    sh.fill(sh.ellipse(61, 42, 1.6, 1.6), IRON_LO)
    for x, y in ((51, 30), (71, 30), (50, 52), (72, 52)):   # bolts
        sh.fill(sh.ellipse(x, y, 1.5, 1.5), IRON_HI)
    # a little rust under the wheel
    sh.line([(66, 56), (66.5, 61)], RUST, 1.4, smooth=False, alpha=0.5)
    # the chain hangs from the wheel's right edge
    sh.line([(CHAIN_POINT[0] + 5, CHAIN_POINT[1] - 2), (CHAIN_POINT[0] + 6, 63)], IRON, 2.2, smooth=False)
    return sh


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    for name, fn in (("deck", deck), ("chain", chain), ("pulley", pulley)):
        im2, _ = fn().finish()
        im2.save(f"{out}/drawbridge_{name}_2x.png")
        print(name, im2.size)
