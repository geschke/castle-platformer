"""Draws the fireplace gag graphics: stone fireplace (empty / damp logs / charred logs), fire loop, flash fire (Stichflamme),
glow, and the squirrel (idle + run). Own drawings in code, no photos traced, no AI model.

Usage: python draw_hearth.py OUT_DIR
  fireplace.png / fireplace_wood.png / fireplace_burnt.png  (+_2x)  96x96, origin = bottom centre
  fire_0..3.png, fire_burst_0..5.png (+_2x)  96x96, same origin: draw OVER the fireplace
  fire_glow.png 160x160 soft warm light (draw additive, centred on the opening)
  squirrel_idle_0..3.png 40x40 (sitting, facing right, feet = bottom edge), squirrel_run_0..3.png 48x32 (feet = bottom edge)
Requires: numpy, opencv-python and draw_doors.py (same folder).
"""
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from draw_doors import Canvas, mat  # noqa: E402

W = H = 96
OPEN = (24, 36, 72, 80)       # inner opening x0, y0, x1, y1


def rng(seed):
    return np.random.RandomState(seed)


def stones(c, x0, y0, x1, y1, seed=3, row=(7, 10), skip=None):
    r = rng(seed)
    mortar = (176, 158, 118)
    c.paint(c.rect(x0, y0, x1 - x0, y1 - y0), mortar, 1.0)
    pal = [(156, 122, 100), (168, 140, 104), (138, 118, 106), (150, 108, 90), (176, 150, 112), (128, 110, 100)]
    y = y0
    while y < y1:
        h = r.uniform(*row)
        h = min(h, y1 - y)
        x = x0 - r.uniform(0, 8)
        while x < x1:
            w = r.uniform(11, 22)
            xa, xb = max(x, x0), min(x + w, x1)
            if xb - xa > 3 and not (skip and skip(xa, y, xb, y + h)):
                col = pal[r.randint(len(pal))]
                col = tuple(int(np.clip(v + r.randint(-8, 9), 0, 255)) for v in col)
                m = c.poly([(xa + .6, y + .8), (xb - .6, y + .5), (xb - .4, y + h - .6), (xa + .4, y + h - .4)])
                c.add(m, mat(col), outline=0.45, bevel=0.7)
            x += w + 1.0
        y += h + 1.0


def hearth_base(c, logs):
    c.blank()
    # chimney breast
    stones(c, 6, 0, 90, 80, seed=4)
    # opening
    ox0, oy0, ox1, oy1 = OPEN
    c.paint(c.rect(ox0, oy0, ox1 - ox0, oy1 - oy0), (28, 22, 22), 1.0)
    back = c.rect(ox0 + 2, oy0 + 2, ox1 - ox0 - 4, oy1 - oy0 - 8)
    c.paint(back, (58, 44, 38), 1.0)
    r = rng(8)
    for y in range(oy0 + 4, oy1 - 6, 5):
        c.paint(c.rect(ox0 + 2, y, ox1 - ox0 - 4, 0.7), (30, 24, 22), 0.9, clip=back)
        off = r.randint(0, 8)
        for x in range(ox0 + 2 + off, ox1, 9):
            c.paint(c.rect(x, y, 0.7, 5), (30, 24, 22), 0.9, clip=back)
    c.paint(c.rect(ox0, oy0, ox1 - ox0, 7), (18, 14, 14), 0.55)
    # side stone walls of the opening (little depth)
    c.paint(c.rect(ox0, oy0, 2.2, oy1 - oy0), (22, 18, 18), 1.0)
    c.paint(c.rect(ox1 - 2.2, oy0, 2.2, oy1 - oy0), (22, 18, 18), 1.0)
    # steel lintel
    lm = mat((40, 38, 42))
    c.add(c.rect(ox0 - 4, oy0 - 5, ox1 - ox0 + 8, 6.0), lm, outline=0.5, bevel=0.6)
    for x, w in ((ox0 + 5, 7), (ox0 + 24, 9), (ox1 - 12, 6)):
        c.paint(c.rect(x, oy0 - 1.6, w, 1.2), (150, 76, 36), 0.8)
    # hearth bench (stone lip in front) and grate
    for x in range(ox0 + 3, ox1 - 2, 4):
        c.add(c.strip([(x, oy1 - 10), (x, oy1 - 3)], 1.3, False), mat((74, 58, 50)), outline=0.2, bevel=0)
    c.add(c.strip([(ox0 + 2, oy1 - 8), (ox1 - 2, oy1 - 8)], 1.4, False), mat((74, 58, 50)), outline=0.2, bevel=0)
    c.paint(c.rect(ox0 + 2, oy1 - 3, ox1 - ox0 - 4, 3), (40, 36, 36), 1.0)
    bench = [(14, 82.0, 80, 7.0, (150, 118, 98)), (10, 88.5, 40, 7.5, (166, 134, 102)), (50, 88.5, 38, 7.5, (140, 114, 102))]
    for x, y, w, h, col in bench:
        c.add(c.poly([(x, y + 1), (x + w, y), (x + w + 1, y + h), (x + 1, y + h + 0.5)]), mat(col), outline=0.5, bevel=0.8)
    logs(c)


def no_logs(c):
    pass


def damp_logs(c):
    bark = mat((100, 70, 50))
    for (x0, y0, x1, y1, w) in ((28, 74.5, 66, 75.5, 9), (30, 67, 68, 66, 9), (34, 59, 62, 60, 9)):
        c.add(c.strip([(x0, y0), (x1, y1)], w), bark, outline=0.5, bevel=0.8)
        c.paint(c.strip([(x0 + 3, y0 - 1.5), (x1 - 3, y1 - 1.5)], 0.9, False), (58, 42, 32), 0.7)
        c.add(c.ellipse((x1, y1), (2.6, w / 2 - 0.4), 0), mat((196, 156, 104)), outline=0.35, bevel=0)
        c.paint(c.circle((x1, y1), 1.0), (130, 92, 56), 0.9)
    for x, y in ((38, 71), (52, 63), (46, 75), (60, 68)):
        c.paint(c.ellipse((x, y), (2.6, 1.5), 15), (84, 118, 60), 0.9)


def burnt_logs(c):
    ch = mat((44, 38, 38))
    for (x0, y0, x1, y1, w) in ((28, 74.5, 66, 75.5, 9), (30, 67, 68, 66, 8.5), (34, 59.5, 62, 60.5, 8)):
        c.add(c.strip([(x0, y0), (x1, y1)], w), ch, outline=0.5, bevel=0.6)
        for k in range(5):
            t = (k + 0.5) / 5
            c.paint(c.strip([(x0 + (x1 - x0) * t, y0 - 2 + (y1 - y0) * t), (x0 + (x1 - x0) * t + 1.5, y0 + 2 + (y1 - y0) * t)], 0.7, False), (214, 90, 30), 0.85)
        c.paint(c.circle((x1, y1), 2.4), (30, 26, 26), 1.0)
        c.paint(c.circle((x1, y1), 1.0), (230, 110, 36), 0.9)


def smooth(pts, n=8):
    pts = np.array(pts, float)
    P = np.vstack([pts[0], pts, pts[-1]])
    out = []
    for i in range(1, len(P) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * ((2 * P[i]) + (-P[i - 1] + P[i + 1]) * t + (2 * P[i - 1] - 5 * P[i] + 4 * P[i + 1] - P[i + 2]) * t * t
                              + (-P[i - 1] + 3 * P[i] - 3 * P[i + 1] + P[i + 2]) * t ** 3))
    out.append(P[-2])
    return out


def tube(c, pts, widths):
    w = np.interp(np.linspace(0, 1, len(pts)), np.linspace(0, 1, len(widths)), widths)
    return c.strip(pts, list(w), True)


def flame_mask(c, cx, by, h, w, sway, lean=0.0, lobes=0.0):
    left, right = [], []
    for t in np.linspace(0, 1, 14):
        hw = w * np.sin(np.pi * min(1, t ** 0.75 * 0.98 + 0.02)) * (1 - 0.35 * t) * 0.5
        hw *= 1 + lobes * np.sin(t * 11)
        x = cx + sway * t * t + lean * t
        y = by - h * t
        left.append((x - hw, y))
        right.append((x + hw, y))
    return c.poly(left + right[::-1])


def fire_layers(c, cx, by, h, w, sway, lean=0.0, lobes=0.0):
    layers = ((1.0, 1.0, (224, 62, 26), 0.5), (0.8, 0.8, (248, 140, 32), 0), (0.55, 0.6, (253, 214, 66), 0), (0.3, 0.38, (255, 246, 200), 0))
    for hs, ws, col, ol in layers:
        m = flame_mask(c, cx, by, h * hs, w * ws, sway * hs, lean * hs, lobes)
        if ol:
            c.add(m, mat(col), outline=ol, bevel=0)
        else:
            c.paint(m, col, 1.0)


def fire_frame(c, i):
    c.blank()
    ph = i * np.pi / 2
    base = 66
    for k, (cx, h, w) in enumerate(((36, 20, 14), (48, 32, 20), (60, 22, 14), (42, 24, 13), (55, 26, 14))):
        s = 2.2 * np.sin(ph + k * 1.7)
        fire_layers(c, cx, base + (k >= 3) * 2, h + 2.4 * np.sin(ph * 1 + k * 2.1), w, s, lean=(k - 2) * 0.8, lobes=0.06)
    r = rng(i + 20)
    for _ in range(4):
        x, y = r.uniform(34, 62), r.uniform(34, 56)
        c.paint(c.circle((x, y), 0.8), (255, 210, 90), 0.95)


def burst_frame(c, i):
    c.blank()
    g = [0.35, 0.65, 0.95, 1.0, 0.78, 0.55][i]
    base = 76
    ph = i * 1.3
    spec = ((36, 0.9, 20), (48, 1.3, 28), (60, 0.95, 20), (30, 0.55, 15), (66, 0.55, 15), (42, 0.75, 17), (54, 0.8, 17))
    for k, (cx, hk, w) in enumerate(spec):
        h = (48 + 28 * hk) * g
        fire_layers(c, cx, base, h, w * (0.7 + 0.5 * g), 3.0 * np.sin(ph + k), lean=(cx - 48) * 0.25 * g, lobes=0.08)
    # flame licks out over the lintel and sparks
    r = rng(i + 40)
    for _ in range(int(6 * g) + 2):
        x, y = r.uniform(20, 76), r.uniform(2, 50 - 20 * (1 - g))
        c.paint(c.circle((x, y), r.uniform(0.7, 1.4)), (255, 220, 100), 0.95)


def glow():
    n = 160
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    d = np.hypot(xx - n / 2, yy - n / 2) / (n / 2)
    a = np.clip(1 - d, 0, 1) ** 2.0
    img = np.zeros((n, n, 4), np.uint8)
    img[..., 0], img[..., 1], img[..., 2] = 40, 150, 255
    img[..., 3] = (a * 150).astype(np.uint8)
    return img


# ---------------------------------------------------------------- squirrel
FUR, FUR_D, CREAM = (176, 84, 40), (128, 54, 30), (240, 222, 190)


def squirrel_idle(c, i):
    c.blank()
    sway = [0, 1.6, 2.4, 1.2][i]
    nib = [0, 1.5, 0, 1.5][i] if i != 2 else 0
    fm = mat(FUR)
    # tail: S curve behind the body
    tail = smooth([(12, 35), (6, 29), (4 + sway * .3, 21), (7 + sway * .6, 13), (13 + sway, 7)], 6)
    c.add(tube(c, tail, [6, 8, 10, 11, 9]), fm, outline=0.6, bevel=0.9)
    c.paint(c.strip(smooth([(9, 31), (6.5, 24), (8, 15), (12 + sway, 10)], 6), 2.0, False), (222, 130, 74), 0.7)
    # body, hind leg, belly
    c.add(c.ellipse((18, 28), (7.5, 8.5), -10), fm, outline=0.6, bevel=0.9)
    c.paint(c.ellipse((21, 29), (4.2, 6.0), -10), CREAM, 1.0)
    c.add(c.ellipse((14, 33), (5.0, 3.6), 0), mat(FUR_D), outline=0.5, bevel=0.5)
    c.add(c.ellipse((20, 36.6), (5.2, 1.7), 0), mat(FUR_D), outline=0.4, bevel=0)
    # head with ears
    hy = 17 + nib
    c.add(c.poly([(20, hy - 4), (19.5, hy - 10), (23.5, hy - 5)]), fm, outline=0.45, bevel=0)
    c.add(c.circle((24, hy), 6.0), fm, outline=0.6, bevel=0.9)
    c.paint(c.poly([(20.2, hy - 5.6), (19.8, hy - 9.0), (22.6, hy - 5.8)]), (60, 30, 24), 0.9)
    c.add(c.ellipse((28.4, hy + 2.0), (3.2, 2.4), 0), mat(CREAM), outline=0.4, bevel=0)
    c.paint(c.circle((31.2, hy + 1.2), 1.1), (30, 20, 20), 1.0)
    c.paint(c.circle((25.8, hy - 1.2), 1.5), (20, 14, 16), 1.0)
    c.paint(c.circle((26.3, hy - 1.7), 0.5), (255, 255, 255), 1.0)
    # nut and paws
    ny = 24.5 + nib * 0.6
    c.add(c.ellipse((27.6, ny), (3.0, 3.6), 20), mat((120, 82, 48)), outline=0.45, bevel=0.6)
    c.paint(c.ellipse((27, ny - 1.2), (1.2, 1.6), 20), (170, 130, 86), 0.8)
    c.add(c.ellipse((25.0, ny + 0.4), (2.0, 1.4), 0), fm, outline=0.35, bevel=0)
    c.add(c.ellipse((29.6, ny + 0.4), (1.6, 1.3), 0), fm, outline=0.35, bevel=0)


def squirrel_run(c, i):
    c.blank()
    ph = i * np.pi / 2
    fm = mat(FUR)
    arch = [0, 1.0, 0, 1.0][i]
    tail = smooth([(11, 20), (4, 15), (3, 8), (8, 3.5), (15, 3)], 6)
    c.add(tube(c, tail, [5, 7, 9, 10, 8]), fm, outline=0.6, bevel=0.9)
    # legs
    fa, ha = np.sin(ph), -np.sin(ph)
    for (x, dx, dy) in ((15, -4 * ha - 1, 3.0), (31, 4 * fa + 1, 3.2)):
        c.add(c.strip([(x, 22), (x + dx * 0.5, 26.5), (x + dx, 30.2 - dy * (0.3 + 0.2 * abs(dx) / 4))], 2.8, True), mat(FUR_D), outline=0.4, bevel=0)
    c.add(c.ellipse((22, 20.5 - arch * 0.8), (11.5, 5.4), 4), fm, outline=0.6, bevel=0.9)
    c.paint(c.ellipse((26, 22.2 - arch * 0.8), (6.5, 2.6), 4), CREAM, 1.0)
    for (x, dx) in ((19, 4 * fa * 0.8), (27, -4 * ha * 0.8 + 1)):
        c.add(c.strip([(x, 23), (x + dx * 0.5, 26.5), (x + dx, 30.0)], 2.4, True), fm, outline=0.4, bevel=0)
    c.add(c.poly([(32, 15), (31, 10), (35, 14.5)]), fm, outline=0.45, bevel=0)
    c.add(c.circle((35, 18.4), 5.0), fm, outline=0.6, bevel=0.8)
    c.add(c.ellipse((39.6, 20.4), (3.0, 2.3), 0), mat(CREAM), outline=0.4, bevel=0)
    c.paint(c.circle((42.2, 19.8), 1.0), (30, 20, 20), 1.0)
    c.paint(c.circle((36.6, 17.2), 1.4), (20, 14, 16), 1.0)
    c.paint(c.circle((37.1, 16.7), 0.5), (255, 255, 255), 1.0)


def write(path, img):
    cv2.imwrite(path, img)


def crop_common(imgs):
    ys, xs = [], []
    for im in imgs:
        yy, xx = np.nonzero(im[..., 3] > 8)
        ys += [yy.min(), yy.max()]
        xs += [xx.min(), xx.max()]
    return min(ys), max(ys) + 1, min(xs), max(xs) + 1


def main(out):
    os.makedirs(out, exist_ok=True)

    def emit(name, c, w, h):
        write(os.path.join(out, name + ".png"), c.to_png(w, h))
        write(os.path.join(out, name + "_2x.png"), c.to_png(w * 2, h * 2))

    for name, logs in (("fireplace", no_logs), ("fireplace_wood", damp_logs), ("fireplace_burnt", burnt_logs)):
        c = Canvas(W, H, seed=2)
        hearth_base(c, logs)
        emit(name, c, W, H)
    for i in range(4):
        c = Canvas(W, H, seed=2)
        fire_frame(c, i)
        emit(f"fire_{i}", c, W, H)
    for i in range(6):
        c = Canvas(W, H, seed=2)
        burst_frame(c, i)
        emit(f"fire_burst_{i}", c, W, H)
    write(os.path.join(out, "fire_glow.png"), glow())
    for kind, fn, cw, ch in (("idle", squirrel_idle, 40, 40), ("run", squirrel_run, 48, 32)):
        n = 4
        cs = []
        for i in range(n):
            c = Canvas(cw, ch, seed=2)
            fn(c, i)
            cs.append(c)
        for i, c in enumerate(cs):
            emit(f"squirrel_{kind}_{i}", c, cw, ch)
    print("ok")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out_hearth")
