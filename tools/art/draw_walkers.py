"""Draws the walker enemies (frog and toad), 4 walking frames each (own drawing in code, no photo, no AI model).

Usage: python draw_walkers.py OUT_DIR   ->  walker_frog_0..3.png and walker_toad_0..3.png (transparent, facing right,
bottom edge of the image = feet, all frames of all variants have the same size).
The upper head (dome with eyes) is tilted up around the mouth hinge; it bobs while walking.
Requires: numpy, opencv-python and draw_items.py (same folder).
"""
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from draw_items import Art, mat, SS, N, U, WHITE, DARK  # noqa: E402

SCALE = 0.7  # drawing units -> game pixels

VARIANTS = {
    "frog": dict(body=mat((70, 150, 60)), far=mat((50, 118, 52)), belly=mat((176, 208, 120)), shine=(120, 190, 100),
                 mouth=mat((190, 74, 78)), tongue=mat((226, 118, 122)), iris=(250, 214, 52), spots=False),
    "toad": dict(body=mat((150, 104, 62)), far=mat((108, 74, 46)), belly=mat((226, 200, 150)), shine=(190, 146, 98),
                 mouth=mat((150, 84, 72)), tongue=mat((196, 120, 104)), iris=(232, 140, 40), spots=True),
}


def composite(base, layer):
    a = layer[..., 3:] / 255.0
    base[..., :3] = base[..., :3] * (1 - a) + layer[..., :3] * a
    base[..., 3:] = np.maximum(base[..., 3:], layer[..., 3:])


def spots(a, m, pts, col, r=1.5):
    for p in pts:
        a.paint(a.circle(p, r), col, clip=m)


def draw(a, v, step=0.0, tilt=25.0, scale=1.2, ox=-2.0):
    G, GD, R = v["body"], v["far"], v["mouth"]
    hx, hy = 40 + ox, 40
    px, py = hx - 9, hy + 3
    a.add(a.strip([(hx - 6, 49), (hx - 5 - step * 0.4, 59)], 5), GD)
    a.add(a.ellipse((hx - 3 - step * 0.4, 60), (4.6, 2.5)), GD)
    fx = step
    a.add(a.strip([(10 + fx, 60), (28 + fx, 60)], 4.6), G)
    a.add(a.strip([(18, 46), (11 + fx * 0.5, 54), (11 + fx, 59)], [9, 6, 5]), G)
    rump = a.ellipse((21, 43), (15, 11))
    a.add(rump, G)
    a.paint(a.ellipse((24, 50), (10, 4)), v["belly"], 0.7)
    thigh = a.ellipse((17, 44), (11, 10), -20)
    a.add(thigh, G)
    a.paint(a.ellipse((14, 40), (6, 3.2), -20), v["shine"][::1] and mat(v["shine"]), 0.45)
    if v["spots"]:
        spots(a, rump, [(14, 38), (22, 36), (29, 40), (19, 47)], (236, 214, 170), 1.3)
        spots(a, thigh, [(13, 40), (20, 46), (10, 47)], (236, 214, 170), 1.3)
    # lower jaw and the (narrow, muted) mouth wedge
    jaw = py - 0.5
    th = np.radians(tilt)
    L = (hx + 19) - px
    tip = (px + L * scale * np.cos(th), py - L * scale * np.sin(th))
    mouth = a.poly([(px, py), tip, (hx + 19, jaw + 1), (px, jaw + 1)]) | a.ellipse(
        ((tip[0] + hx + 19) / 2 - 1, (tip[1] + jaw) / 2), (5.5, abs(jaw - tip[1]) / 2 + 1))
    a.add(mouth, R, bevel=False)
    a.add(a.ellipse((hx + 10, jaw - 0.2), (6.5, 2.2), 6), v["tongue"], bevel=False)
    a.add(a.ellipse((hx + 1, jaw + 2.6), (17.5, 6.2)), G)
    a.paint(a.ellipse((hx + 1, jaw + 5.0), (12, 2.4)), v["belly"], 0.7)
    # upper head in its own layer, tilted and enlarged around the hinge
    h = Art()
    up = h.ellipse((hx, hy - 1), (17, 11)) | h.ellipse((hx + 10, hy), (8, 6.5))
    up[int(py * SS):, :] = 0
    h.add(up, G)
    h.paint(h.ellipse((hx + 2, hy - 6), (9, 2.4)), mat(v["shine"]), 0.4)
    if v["spots"]:
        spots(h, up, [(hx - 2, hy - 4), (hx + 8, hy - 2), (hx - 8, hy)], (236, 214, 170), 1.2)
    h.add(h.circle((hx - 4, hy - 11), 5.2), GD)
    h.add(h.circle((hx + 3, hy - 10), 6.4), G)
    h.paint(h.circle((hx + 3.6, hy - 10), 4.6), v["iris"])
    h.paint(h.ellipse((hx + 4.6, hy - 10), (1.8, 3.6)), DARK)
    h.paint(h.circle((hx + 3.4, hy - 12), 1.1), WHITE)
    h.paint(h.circle((hx + 14, hy - 3), 1.1), mat((34, 84, 38) if not v["spots"] else (70, 44, 28)))
    lay = h.img.copy()
    lay[..., :3] *= lay[..., 3:] / 255.0
    M = cv2.getRotationMatrix2D((px * SS, py * SS), tilt, scale)
    lay = cv2.warpAffine(lay, M, (N, N), flags=cv2.INTER_LINEAR)
    al = np.maximum(lay[..., 3:], 1e-3)
    lay[..., :3] = lay[..., :3] / (al / 255.0)
    composite(a.img, lay)
    a.add(a.strip([(hx - 8, 49), (hx - 7 + step * 0.4, 59)], 5.4), G)
    a.add(a.ellipse((hx - 5 + step * 0.4, 60), (5, 2.7)), G)


def frame(name, i):
    ph = 2 * np.pi * i / 4
    a = Art()
    draw(a, VARIANTS[name], step=4.0 * np.sin(ph), tilt=25.0 + 5.0 * np.cos(2 * ph))
    img = np.clip(a.result(), 0, 255).astype(np.uint8)
    s = int(round(U * SCALE))
    return cv2.resize(img, (s, s), interpolation=cv2.INTER_AREA)


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    frames = {(n, i): frame(n, i) for n in VARIANTS for i in range(4)}
    ys, xs = [], []
    for f in frames.values():
        yy, xx = np.where(f[..., 3] > 8)
        ys += [yy.min(), yy.max()]
        xs += [xx.min(), xx.max()]
    y0, y1, x0, x1 = min(ys), max(ys) + 1, min(xs), max(xs) + 1
    for (n, i), f in frames.items():
        cv2.imwrite(os.path.join(out_dir, f"walker_{n}_{i}.png"), f[y0:y1, x0:x1])
    print("size", x1 - x0, "x", y1 - y0)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out")
