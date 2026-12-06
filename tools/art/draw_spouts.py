"""Draws the three water spouts (stone beard man, stone lion, plain teal pipe) into assets/props/.
Usage: python draw_spouts.py <out_dir>   (needs stonelib.py next to it; Pillow + numpy)
The sprites have NO water: the game animates it. 2x outlet points: beard (60,101), lion (65,97), pipe (112,80)."""
import math, sys, os
from PIL import Image
from stonelib import *

BRASS = (178, 142, 72)
BRASS_HI = (222, 190, 112)
BRASS_LO = (112, 82, 44)
TEAL = (126, 176, 178)
TEAL_HI = (176, 216, 214)
TEAL_LO = (72, 118, 124)
DARK = (30, 26, 34)
SPOUTS = {}


def plaque(sh, x0, y0, x1, y1, r=6, key="pl"):
    pts = [(x0 + r, y0), (x1 - r, y0), (x1, y0 + r), (x1, y1 - r), (x1 - r, y1), (x0 + r, y1), (x0, y1 - r), (x0, y0 + r)]
    m = sh.poly(pts, smooth=False)
    sh.part(m, key=key, outline=1.8, band=3.0)
    return m


def tube_end(sh, cx, cy, w=12, h=9, key="te"):
    """Brass spout seen from the front: a short pipe with a dark opening."""
    body = sh.poly([(cx - w / 2, cy - 4), (cx + w / 2, cy - 4), (cx + w / 2 - 1, cy + h), (cx - w / 2 + 1, cy + h)])
    sh.part(body, base=BRASS, hi=BRASS_HI, lo=BRASS_LO, outline=1.5, band=2.0, tex=False, lichen=False, key=key)
    sh.fill(sh.ellipse(cx, cy + h, w / 2 - 1, 3.0), DARK)
    return (cx, cy + h)


def beard_man():
    sh = Sheet(120, 150, seed=11)
    plaque(sh, 8, 8, 112, 142, key="b0")
    # beard (flowing, three tongues), moustache, face
    beard = sh.poly([(30, 70), (28, 100), (38, 126), (48, 112), (60, 134), (72, 112), (82, 126), (92, 100), (90, 70)], smooth=True, closed=True, n=8)
    face = sh.ellipse(60, 62, 31, 36)
    sh.part(face, key="bf", outline=1.8, band=3.5)
    sh.part(beard, base=(142, 136, 122), key="bb", outline=1.8, band=3.0)
    for fx in (46, 60, 74):
        sh.line([(fx, 98), (fx + (fx - 60) * 0.08, 118)], STONE_LO, 1.4, alpha=0.9)
    # eyes + brows
    for ex in (47, 73):
        sh.fill(sh.ellipse(ex, 56, 7, 5.8), DARK)
        sh.fill(sh.ellipse(ex, 56, 5.6, 4.6), (222, 216, 196))
        sh.fill(sh.ellipse(ex + (1 if ex > 60 else -1), 57, 2.4, 2.4), DARK)
    brow_l = sh.poly([(36, 50), (46, 42), (58, 49), (56, 52), (46, 47), (38, 55)], smooth=False)
    brow_r = sh.poly([(84, 50), (74, 42), (62, 49), (64, 52), (74, 47), (82, 55)], smooth=False)
    sh.part(brow_l, base=STONE_LO, outline=1.4, band=1.0, tex=False, lichen=False, key="bl")
    sh.part(brow_r, base=STONE_LO, outline=1.4, band=1.0, tex=False, lichen=False, key="br")
    # nose
    nose = sh.poly([(60, 50), (68, 70), (64, 76), (56, 76), (52, 70)], smooth=True, closed=True, n=6)
    sh.part(nose, key="bn", outline=1.5, band=2.0)
    # moustache
    mo = sh.poly([(60, 80), (46, 76), (30, 84), (22, 98), (36, 92), (52, 90), (60, 88), (68, 90), (84, 92), (98, 98), (90, 84), (74, 76)], smooth=True, closed=True, n=7)
    sh.part(mo, base=(142, 136, 122), key="bm", outline=1.7, band=2.5)
    # mouth hole with the pipe
    sh.fill(sh.ellipse(60, 96, 11, 8), DARK)
    sp = tube_end(sh, 60, 92, key="bt")
    return sh, sp


def lion():
    sh = Sheet(130, 150, seed=13)
    # round plaque
    disc = sh.ellipse(65, 74, 58, 64)
    sh.part(disc, key="l0", outline=1.8, band=3.0)
    # mane: scalloped ring
    pts = []
    for i in range(16):
        a = i / 16 * 2 * math.pi
        for r in (47, 41):
            pts.append((65 + math.cos(a + (0.0 if r == 47 else math.pi / 16)) * r * 1.0, 66 + math.sin(a + (0.0 if r == 47 else math.pi / 16)) * r * 1.08))
    mane = sh.poly(pts, smooth=True, closed=True, n=3)
    sh.part(mane, base=(146, 138, 122), key="lm", outline=1.8, band=3.0)
    for i in range(14):
        a = i / 14 * 2 * math.pi
        sh.line([(65 + math.cos(a) * 24, 66 + math.sin(a) * 26), (65 + math.cos(a) * 38, 66 + math.sin(a) * 41)], STONE_LO, 1.3, alpha=0.8)
    face = sh.ellipse(65, 70, 27, 30)
    sh.part(face, key="lf", outline=1.7, band=3.0)
    for ex in (53, 77):
        sh.fill(sh.ellipse(ex, 60, 5.8, 4.2), DARK)
        sh.fill(sh.ellipse(ex, 60, 4.4, 3.0), (222, 216, 196))
        sh.fill(sh.ellipse(ex, 60.5, 1.8, 1.8), DARK)
    for ex, s in ((53, -1), (77, 1)):
        sh.line([(ex - 9 * -s, 54), (ex, 52 + 1), (ex + 9 * -s, 56)], DARK, 2.6)
    nose = sh.poly([(57, 66), (73, 66), (69, 76), (61, 76)], smooth=True, closed=True, n=6)
    sh.part(nose, base=STONE_LO, hi=STONE, lo=(80, 76, 80), outline=1.4, band=1.2, tex=False, lichen=False, key="ln")
    sh.line([(65, 76), (65, 82)], DARK, 1.6, smooth=False)
    sh.line([(65, 82), (56, 86), (50, 84)], DARK, 1.7)
    sh.line([(65, 82), (74, 86), (80, 84)], DARK, 1.7)
    sh.fill(sh.ellipse(65, 92, 12, 8), DARK)
    sp = tube_end(sh, 65, 88, key="lt")
    for sx in (50, 80):
        sh.dot(sx, 76, 1.2, STONE_LO)
    return sh, sp


def pipe():
    """Plain old pipe out of a wall block (the wooden-trough look), moss on top."""
    sh = Sheet(150, 120, seed=17)
    wall = sh.poly([(0, 24), (66, 24), (66, 112), (0, 112)])
    sh.part(wall, key="p0", outline=1.8, band=3.0)
    for yy in (52, 82):
        sh.line([(0, yy), (66, yy)], STONE_LO, 1.5, smooth=False, alpha=0.85)
    sh.line([(33, 24), (33, 52)], STONE_LO, 1.5, smooth=False, alpha=0.85)
    sh.line([(16, 52), (16, 82)], STONE_LO, 1.5, smooth=False, alpha=0.85)
    sh.line([(46, 82), (46, 112)], STONE_LO, 1.5, smooth=False, alpha=0.85)
    # pipe: horizontal, then an elbow pointing down
    h = sh.poly([(60, 44), (112, 44), (112, 62), (60, 62)])
    el = sh.ellipse(112, 53, 12, 12)
    dn = sh.poly([(100, 54), (124, 54), (122, 80), (102, 80)])
    sh.part(sh.union(h, el, dn), base=TEAL, hi=TEAL_HI, lo=TEAL_LO, outline=1.7, band=2.4, tex=False, lichen=False, key="pp")
    for xx in (74, 94):
        sh.line([(xx, 44), (xx, 62)], TEAL_LO, 1.6, smooth=False, alpha=0.9)
    flange = sh.poly([(97, 74), (127, 74), (127, 80), (97, 80)])
    sh.part(flange, base=TEAL, hi=TEAL_HI, lo=TEAL_LO, outline=1.5, band=1.6, tex=False, lichen=False, key="pf")
    sh.fill(sh.ellipse(112, 80, 10, 3.2), DARK)
    # moss tuft on the wall top
    for i in range(7):
        x = 6 + i * 8
        sh.fill(sh.ellipse(x, 24, 6.5, 4.2), MOSS, 0.9)
    return sh, (112, 80)


def preview(items, path):
    W = sum(s.w for s, _ in items) + 20 * (len(items) + 1)
    H = max(s.h for s, _ in items) + 90
    bg = Image.new("RGBA", (W, H), (120, 112, 124, 255))
    x = 20
    import PIL.ImageDraw as D
    for sh, sp in items:
        im2, _ = sh.finish()
        bg.alpha_composite(im2, (x, 10))
        d = D.Draw(bg)
        sx, sy = x + sp[0], 10 + sp[1]
        # little demo water: stream falling into a basin line
        for k in range(8):
            d.line([(sx, sy + k * 8), (sx, sy + k * 8 + 5)], fill=(190, 226, 240, 255), width=3)
        x += sh.w + 20
    bg.save(path)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "/home/claude/art/out"
    os.makedirs(out, exist_ok=True)
    items = []
    for name, fn in (("beard", beard_man), ("lion", lion), ("pipe", pipe)):
        sh, sp = fn()
        im2, im1 = sh.finish()
        im2.save(f"{out}/water_spout_{name}_2x.png")
        im1.save(f"{out}/water_spout_{name}.png")
        print(name, im2.size, "spout at 2x", sp)
        items.append((sh, sp))
    preview(items, f"{out}/prev_spouts.png")
