"""Draws the flyer enemies (three moth/hornet variants, 4 wing-beat frames each; own drawings, no photos, no AI model).

Usage: python draw_flyers.py OUT_DIR
  flyer_<variant>_<0..3>.png / _2x.png   48x44 (and 96x88), facing right, body centre at (26, 26) from the top-left
Variants: moth_jagged (rust/grey cave moth with jagged wings), moth_cave (olive-violet with wavy dark edges),
hornet (yellow/black striped, glassy wings).
Inspired by cave moths (Zackeneule, Wegdornspanner); nothing traced.
Requires: numpy, opencv-python and draw_doors.py (same folder).
"""
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from draw_doors import Canvas, mat  # noqa: E402

CW, CH = 48, 44
BODY = (26.0, 26.0)
ROOT = (24.0, 22.0)          # where the wings grow out of the thorax


def frame_basis(alpha_deg):
    a = np.radians(alpha_deg)
    d = np.array([-np.cos(a), -np.sin(a)])      # along the wing: backwards and up (alpha > 0)
    n = np.array([d[1], -d[0]])                  # towards the trailing edge
    return d, n


def T(root, alpha, u, v):
    d, n = frame_basis(alpha)
    return (root[0] + u * d[0] + v * n[0], root[1] + u * d[1] + v * n[1])


def wing_mask(c, root, alpha, pts):
    return c.poly([T(root, alpha, u, v) for u, v in pts])


def fore_jagged(L):
    return [(0, 0), (L * .35, -1.5), (L * .75, -1.0), (L, 0), (L * .88, 3.5), (L * .8, 2.2), (L * .72, 6.5), (L * .6, 4.8),
            (L * .5, 9.5), (L * .36, 7.2), (L * .22, 10.5), (L * .1, 6.5), (0, 5)]


def fore_wavy(L):
    pts = [(0, 0), (L * .4, -2.0), (L * .8, -1.2), (L, 0.5)]
    for i in range(9):
        t = i / 8
        u = L * (1 - 0.98 * t)
        v = 3.2 + 7.0 * np.sin(np.pi * min(1, t * 1.05)) + (1.1 if i % 2 else -0.4)
        pts.append((u, v))
    return pts + [(0, 4.5)]


def fore_slim(L):
    return [(0, 0), (L * .5, -1.6), (L, -0.2), (L * .9, 1.4), (L * .5, 4.6), (0, 3.4)]


def hind(L, W):
    return [(0, 0), (L * .5, -1.0), (L, 0.5), (L * .85, W * .6), (L * .45, W), (0, W * .7)]


def draw_body_moth(c, fur, belly, wing_dark):
    # abdomen (tapering to the back), thorax, head, feathery antennae, legs
    c.add(c.poly([(24, 24.2), (11, 28.6), (9, 30.2), (12, 31.0), (24, 29.4)]), fur, outline=0.7, bevel=0.8)
    c.add(c.ellipse((25.5, 26.2), (7.2, 5.4), -8), fur, outline=0.7, bevel=0.9)
    c.paint(c.ellipse((24, 24), (4.0, 2.2), -8), fur["light"][::-1], 0.55)
    c.add(c.circle((33.2, 25.4), 4.2), fur, outline=0.7, bevel=0.8)
    c.paint(c.circle((34.8, 24.6), 2.1), (16, 12, 14), 1.0)
    c.paint(c.circle((35.5, 23.9), 0.7), (240, 240, 240), 1.0)
    for sgn, ang in ((1, 0), (1, 1)):
        pts = [(33.5, 21.8), (35.5, 17.5), (39.5, 14.2 + ang * 2.5)] if ang == 0 else [(32.5, 22.0), (33.8, 17.0), (36.5, 13.0)]
        c.add(c.strip(pts, 1.0, True), wing_dark, outline=0.3, bevel=0)
    for x, dy in ((29, 3.0), (25, 3.4), (21, 3.0)):
        c.add(c.strip([(x, 30.2), (x - 1.0, 30.2 + dy)], 1.0, True), wing_dark, outline=0.3, bevel=0)


def draw_moth(c, v, alpha):
    root = ROOT
    far = alpha * 0.75 + 10
    # far-side wings, darker and slightly offset
    fr = (root[0] + 1.6, root[1] - 0.6)
    if v == "moth_jagged":
        wmat = mat((158, 128, 98)); hmat = mat((150, 112, 78)); fur = mat((172, 128, 90)); dark = mat((70, 52, 44))
        for r, a, shade in ((fr, far, 0.68), (root, alpha, 1.0)):
            hm = c.add if shade == 1.0 else None
            hmask = wing_mask(c, r, a + 14, hind(15, 9))
            m2 = {k: (val * shade) for k, val in hmat.items()}
            c.add(hmask, m2, outline=0.7, bevel=0.8)
            fm = wing_mask(c, r, a, fore_jagged(21.5))
            m1 = {k: (val * shade) for k, val in wmat.items()}
            c.add(fm, m1, outline=0.7, bevel=0.9)
            if shade == 1.0:
                band = c.poly([T(r, a, 13.5, -3), T(r, a, 17.0, -3), T(r, a, 17.0, 14), T(r, a, 13.5, 14)])
                c.paint(band, (206, 202, 196), 0.85, clip=fm)
                rust = c.poly([T(r, a, 4.0, -3), T(r, a, 12.5, -3), T(r, a, 12.5, 13), T(r, a, 4.0, 13)])
                c.paint(rust, (196, 92, 50), 0.9, clip=fm)
                for uu, vv in ((6.5, 3.2), (9.5, 2.6)):
                    c.paint(c.circle(T(r, a, uu, vv), 0.9), (244, 240, 232), 1.0)
        draw_body_moth(c, fur, None, dark)
    elif v == "moth_cave":
        wmat = mat((58, 150, 156)); hmat = mat((226, 200, 110)); fur = mat((84, 104, 92)); dark = mat((30, 44, 52))
        for r, a, shade in ((fr, far, 0.7), (root, alpha, 1.0)):
            hmask = wing_mask(c, r, a + 14, hind(15.5, 10))
            c.add(hmask, {k: val * shade for k, val in hmat.items()}, outline=0.7, bevel=0.8)
            fm = wing_mask(c, r, a, fore_wavy(22))
            c.add(fm, {k: val * shade for k, val in wmat.items()}, outline=0.7, bevel=0.9)
            if shade == 1.0:
                for uu in (6, 10.5, 15):
                    c.paint(c.strip([T(r, a, uu, -2), T(r, a, uu + 1.2, 13)], 0.6, False), (24, 60, 74), 0.6, clip=fm)
                c.paint(c.strip([T(r, a, 2, 0.0), T(r, a, 21, 0.2)], 1.3, False), (236, 226, 150), 0.7, clip=fm)
                c.paint(c.circle(T(r, a, 9.5, 5.5), 1.0), (20, 30, 40), 0.9)
        draw_body_moth(c, fur, None, dark)
    else:  # hornet
        glass = (150, 120, 96); vein = (50, 30, 20)
        for r, a, shade in ((fr, far, 0.6), (root, alpha, 1.0)):
            hm = wing_mask(c, r, a + 16, hind(14, 6.5))
            c.paint(hm, glass, 0.55 * shade + 0.1)
            c.paint(cv2.subtract(cv2.dilate(hm, np.ones((9, 9), np.uint8)), cv2.erode(hm, np.ones((9, 9), np.uint8))), vein, 0.8 * shade)
            fm = wing_mask(c, r, a, fore_slim(23))
            c.paint(fm, glass, 0.55 * shade + 0.1)
            c.paint(cv2.subtract(cv2.dilate(fm, np.ones((11, 11), np.uint8)), cv2.erode(fm, np.ones((11, 11), np.uint8))), vein, 0.85 * shade)
            if shade == 1.0:
                c.paint(c.strip([T(r, a, 1, 0.8), T(r, a, 21, 0.2)], 0.5, False), vein, 0.8, clip=fm)
        yel, blk = mat((236, 168, 24)), mat((26, 20, 20))
        abd = c.poly([(24, 23.5), (13, 26.5), (7.5, 29.0), (6.5, 31.4), (9.5, 32.2), (24, 30.2)])
        abd = c.ellipse((16, 28.4), (10.2, 4.8), 12)
        c.add(abd, yel, outline=0.7, bevel=0.9)
        for x in (10.0, 13.6, 17.2, 20.8):
            c.paint(c.rect(x, 20, 2.3, 14), (28, 24, 24), 0.95, clip=abd)
        c.add(c.poly([(7.0, 29.6), (0.6, 35.4), (8.2, 32.4)]), blk, outline=0.4, bevel=0)
        c.add(c.ellipse((26.2, 26.0), (6.4, 5.4), -8), mat((176, 70, 28)), outline=0.7, bevel=0.9)
        c.add(c.circle((33.2, 25.4), 4.4), mat((236, 176, 40)), outline=0.7, bevel=0.8)
        c.paint(c.circle((35.0, 24.6), 2.7), (190, 20, 16), 1.0)
        c.paint(c.rect(34.7, 22.4, 0.9, 4.4), (20, 10, 10), 1.0)
        c.add(c.poly([(31.0, 20.6), (38.6, 23.6), (38.6, 21.2), (33.0, 19.0)]), blk, outline=0.2, bevel=0)
        c.add(c.poly([(33.4, 28.0), (37.8, 28.4), (38.6, 31.4), (36.4, 30.6), (34.8, 31.8)]), blk, outline=0.3, bevel=0)
        c.add(c.poly([(27.0, 20.6), (25.5, 17.2), (29.5, 20.0)]), blk, outline=0.2, bevel=0)
        for pts in ([(33.5, 21.6), (35.5, 17.0), (39.0, 14.0)], [(32.5, 21.8), (33.6, 16.5), (35.5, 12.5)]):
            c.add(c.strip(pts, 1.0, True), blk, outline=0.25, bevel=0)
            c.add(c.circle(pts[-1], 1.2), blk, outline=0.2, bevel=0)
        for x, dy in ((29, 3.2), (25.5, 3.6), (22, 3.2)):
            c.add(c.strip([(x, 30.4), (x - 1.0, 30.4 + dy)], 1.0, True), blk, outline=0.3, bevel=0)


VARIANTS = ["moth_jagged", "moth_cave", "hornet"]
ALPHAS = [62.0, 22.0, -26.0, 22.0]        # wing angle per frame: up, middle, down, middle
BOB = [0.0, 0.5, 1.2, 0.5]               # body dips a little when the wings go down (units)


def render(v, i):
    c = Canvas(CW, CH, seed=5)
    draw_moth(c, v, ALPHAS[i])
    img = c.to_png(CW, CH)
    return c


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for v in VARIANTS:
        for i in range(4):
            c = Canvas(CW, CH, seed=5)
            draw_moth(c, v, ALPHAS[i])
            for scale, suf in ((1, ""), (2, "_2x")):
                cv2.imwrite(os.path.join(out_dir, f"flyer_{v}_{i}{suf}.png"), c.to_png(CW * scale, CH * scale))
    print("ok")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out_fly")
