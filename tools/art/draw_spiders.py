"""Draws the spider enemy (three variants, 4 leg-wiggle frames each; own drawing, no photos, no AI model).

Usage: python draw_spiders.py OUT_DIR
  spider_<variant>_<0..3>.png / _2x.png   56x50 (and 112x100), front view, hanging
  Body centre (hitbox centre) at (28, 28) from the top-left; thread attaches at the top of the abdomen, (28, 9).
Variants: cross (brown, cream cross), widow (black, red marks, red eyes), cave (pale violet, big eyes).
Requires: numpy, opencv-python and draw_doors.py (same folder).
"""
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from draw_doors import Canvas, mat  # noqa: E402

CW, CH = 56, 50
CX = 28.0

V = {
    "cross": dict(body=(124, 84, 60), abd=(142, 96, 64), leg=(92, 62, 46), eye=(250, 200, 40), mark=(240, 226, 170), fang=(60, 36, 30)),
    "widow": dict(body=(40, 36, 44), abd=(34, 30, 38), leg=(54, 48, 58), eye=(255, 50, 40), mark=(220, 40, 36), fang=(120, 110, 110)),
    "cave": dict(body=(168, 150, 190), abd=(184, 168, 206), leg=(130, 114, 154), eye=(40, 30, 50), mark=(220, 206, 236), fang=(80, 60, 90)),
}


def legs(c, v, ph):
    lm = mat(v["leg"])
    for side in (-1, 1):
        for i in range(4):
            w = np.sin(ph + i * 1.6 + (0 if side > 0 else 1.2))
            by = 27.5 + i * 1.9
            kx = CX + side * (15.0 + (1.5 - i) * 1.3 + 1.0 * w)
            ky = 14.5 + i * 4.6 + 1.3 * w
            fx = CX + side * (22.5 + (1.5 - i) * 1.2 + 1.2 * w)
            fy = 28.0 + i * 4.6 + 2.0 * w
            c.add(c.strip([(CX + side * 5.5, by), (kx, ky), (fx, fy)], 2.0, True), lm, outline=0.6, bevel=0.5)


def draw(c, name, ph):
    v = V[name]
    legs(c, v, ph)
    bm, am = mat(v["body"]), mat(v["abd"])
    c.add(c.ellipse((CX, 19.5), (10.5, 10.5), 0), am, outline=0.7, bevel=0.9)
    # markings on the abdomen
    ab = c.ellipse((CX, 19.5), (10.5, 10.5), 0)
    if name == "cross":
        c.paint(c.rect(CX - 0.9, 12.0, 1.8, 11), v["mark"], 0.95, clip=ab)
        c.paint(c.rect(CX - 4.0, 16.0, 8, 1.7), v["mark"], 0.95, clip=ab)
        for dx, dy in ((-5, 22), (5, 22), (0, 25)):
            c.paint(c.circle((CX + dx, dy), 1.0), v["mark"], 0.9, clip=ab)
    elif name == "widow":
        c.add(c.poly([(CX - 3.2, 14.2), (CX + 3.2, 14.2), (CX + 0.8, 19.0), (CX + 3.4, 24.0), (CX - 3.4, 24.0), (CX - 0.8, 19.0)]), mat(v["mark"]), outline=0.3, bevel=0)
        c.paint(c.circle((CX - 4.2, 12.5), 2.6), (200, 190, 210), 0.35, clip=ab)
    else:
        for dx, dy, r in ((-4, 15, 1.6), (4, 14, 1.3), (0, 19, 2.0), (-5, 22, 1.2), (5, 21, 1.5)):
            c.paint(c.circle((CX + dx, dy), r), v["mark"], 0.9, clip=ab)
    # cephalothorax
    c.add(c.ellipse((CX, 29.0), (9.4, 8.0), 0), bm, outline=0.7, bevel=0.9)
    # fangs
    fm = mat(v["fang"])
    for s in (-1, 1):
        c.add(c.strip([(CX + s * 3.0, 34.0), (CX + s * 2.2, 38.8)], 2.2, True), fm, outline=0.5, bevel=0.3)
    # eyes: two big + four small
    big = 2.9 if name == "cave" else 2.4
    for s in (-1, 1):
        c.paint(c.circle((CX + s * 3.6, 27.2), big + 0.7), (20, 16, 20), 1.0)
        c.paint(c.circle((CX + s * 3.6, 27.2), big), v["eye"], 1.0)
        c.paint(c.circle((CX + s * 3.6, 27.2), big * 0.45), (14, 10, 14), 1.0)
        c.paint(c.circle((CX + s * 3.0, 26.4), 0.7), (255, 255, 255), 1.0)
        c.paint(c.circle((CX + s * 6.2, 24.4), 1.2), v["eye"], 1.0)
        c.paint(c.circle((CX + s * 2.0, 23.6), 1.0), v["eye"], 1.0)
    if name != "cave":   # angry brow
        for s in (-1, 1):
            c.add(c.poly([(CX + s * 0.6, 23.8), (CX + s * 7.2, 21.6 + 0), (CX + s * 7.2, 23.4), (CX + s * 0.6, 25.8)]), mat((20, 16, 18)), outline=0.15, bevel=0)


PH = [0.0, 1.57, 3.14, 4.71]


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for n in V:
        for i in range(4):
            c = Canvas(CW, CH, seed=7)
            draw(c, n, PH[i])
            for s, suf in ((1, ""), (2, "_2x")):
                cv2.imwrite(os.path.join(out_dir, f"spider_{n}_{i}{suf}.png"), c.to_png(CW * s, CH * s))
    print("ok")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out_spi")
