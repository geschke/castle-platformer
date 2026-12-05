"""Draws the stair sprites between rooms (own drawing in code, no AI model). Side view: a zigzag flight of steps against a
neutral wall. Surfaces come from small crops of Ralf's own stair photos in stairs_src/ (author: Ralf), shaped and shaded in code.

Usage: python draw_stairs.py OUT_DIR
  stairs_<id>_up(.png|_2x.png), stairs_<id>_down(.png|_2x.png)   64x80 (and 128x160), origin = bottom centre (feet)
  ids: stone (grey stone), wood (wooden boards on plastered steps), slate (brown slate slabs on rough stone)
  up: flight rises to the right, lighter wall with a gradient; down: falls to the right, darker wall with a gradient.
Needs draw_doors.py next to it (Canvas class) and the crops in stairs_src/. Requires: numpy, opencv-python.
"""
import os
import sys
import zlib

import cv2
import numpy as np

import draw_doors as dd
from draw_doors import Canvas

W, H = 64, 80
HERE = os.path.dirname(os.path.abspath(__file__))
FAMILIES = {   # tread crop, riser crop, tread brightness, riser brightness
    "stone": ("stone_tread", "stone_riser", 0.95, 2.1),
    "wood": ("wood_tread", "plaster_riser", 0.72, 1.32),
    "slate": ("slate_tread", "slate_riser", 1.05, 0.9),
}
_cache = {}
CALM = {"stone": 0.6, "slate": 0.15}


def patch(name):
    if name not in _cache:
        _cache[name] = cv2.imread(os.path.join(HERE, "stairs_src", name + ".png")).astype(np.float32)
    return _cache[name]


def lerp(a, b, t):
    return a + (b - a) * t


def face(c, pts, name, k, rng):
    """Fill the polygon `pts` with a window of a photo crop, scaled to its bounding box and dimmed by k."""
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    S = dd.SS
    x0, x1 = int(np.floor(min(xs) * S)), int(np.ceil(max(xs) * S))
    y0, y1 = int(np.floor(min(ys) * S)), int(np.ceil(max(ys) * S))
    bw, bh = max(x1 - x0, 2), max(y1 - y0, 2)
    p = patch(name)
    ph, pw = p.shape[:2]
    aspect = bw / bh
    wh = ph
    ww = wh * aspect
    if ww > pw:
        ww = pw
        wh = ww / aspect
    ww, wh = int(ww), int(max(wh, 2))
    ox = int(rng.integers(0, max(pw - ww, 1)))
    oy = int(rng.integers(0, max(ph - wh, 1)))
    crop = p[oy:oy + wh, ox:ox + ww]
    crop = cv2.resize(crop, (bw, bh), interpolation=cv2.INTER_AREA)
    tex = np.zeros((c.H, c.W, 3), np.float32)
    ya, yb, xa, xb = max(y0, 0), min(y0 + bh, c.H), max(x0, 0), min(x0 + bw, c.W)
    tex[ya:yb, xa:xb] = crop[ya - y0:yb - y0, xa - x0:xb - x0]
    c.blend(c.poly(pts), tex * k)


def stack_fill(c, pts, name, k, rng, strip=5.5, calm=0.0):
    """Fill polygon `pts` with horizontal courses cut from a photo crop (stacked strips with random windows)."""
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    S = dd.SS
    x0, x1 = int(min(xs) * S), int(np.ceil(max(xs) * S))
    y0, y1 = int(min(ys) * S), int(np.ceil(max(ys) * S))
    bw = max(x1 - x0, 2)
    p = patch(name)
    ph, pw = p.shape[:2]
    tex = np.zeros((c.H, c.W, 3), np.float32)
    sh = int(strip * S)
    y = y0
    while y < y1:
        hh = min(sh, y1 - y)
        wh = ph
        ww = int(wh * bw / max(hh, 1))
        if ww > pw:
            ww = pw
            wh = max(int(ww * hh / bw), 2)
        ox = int(rng.integers(0, max(pw - ww, 1)))
        oy = int(rng.integers(0, max(ph - wh, 1)))
        crop = cv2.resize(p[oy:oy + wh, ox:ox + ww], (bw, hh), interpolation=cv2.INTER_AREA)
        ya, yb2, xa, xb = max(y, 0), min(y + hh, c.H), max(x0, 0), min(x0 + bw, c.W)
        tex[ya:yb2, xa:xb] = crop[ya - y:yb2 - y, xa - x0:xb - x0]
        c.paint(c.strip([(min(xs), (y + hh) / S), (max(xs), (y + hh) / S)], 0.25, False), (20, 18, 20), 0.35 * (1 - calm),
                clip=c.poly(pts))
        y += hh
    if calm > 0:
        m = c.poly(pts) > 0
        mean = tex[m].mean(axis=0)
        smooth = cv2.GaussianBlur(tex, (0, 0), 6 * S / 2)
        tex = np.where(m[..., None], (mean * 0.5 + smooth * 0.5) * calm + tex * (1 - calm), tex)
    c.blend(c.poly(pts), tex * k)


def side(kind, fid):
    tname, rname, tb, rb = FAMILIES[fid]
    up = kind == "up"
    seed = zlib.crc32(f"side/{kind}/{fid}".encode())
    c = Canvas(W, H, seed=seed % 1000)
    rng = np.random.default_rng(seed)
    # neutral dark wall, slightly lighter than the stairs' shadow side so the profile stands out
    # background with a gentle gradient: lighter and warmer going up, darker going down
    t = (c.Y / H)[..., None]
    if up:
        top, bot = np.array((118, 112, 112)[::-1], np.float32), np.array((62, 58, 62)[::-1], np.float32)
    else:
        top, bot = np.array((52, 48, 54)[::-1], np.float32), np.array((20, 18, 22)[::-1], np.float32)
    c.img[..., :3] = top * (1 - t) + bot * t
    c.img[..., 3:] = 255
    c.paint(c.rect(0, H - 3, W, 3), (22, 20, 22))
    n, run, rise = 5, 11.0, 12.6
    x_start, x_end = 4.0, 60.0
    mir = (lambda x: x) if up else (lambda x: W - x)
    levels = [(x_start + i * run, H - (i + 1) * rise) for i in range(n)]
    # solid body (silhouette)
    pts = [(x_start, H)]
    for xi, yi in levels:
        pts += [(xi, yi), (xi + run, yi)]
    pts += [(x_end, levels[-1][1]), (x_end, H)]
    pts = sorted(set(pts), key=lambda p: 0) if False else pts
    body = [(mir(x), y) for x, y in pts]
    if not up:
        body = body[::-1]
    stack_fill(c, body, rname, rb * 0.80, rng, calm=CALM.get(fid, 0.0))
    # darker underside gradient so the front edge stays readable
    grad = np.clip((c.Y - 30) / (H - 30), 0, 1)
    a = (grad ** 1.5 * 0.35 * (c.poly(body) > 0))[..., None]
    c.img[..., :3] = c.img[..., :3] * (1 - a) + np.array((16, 14, 16), np.float32) * a
    # treads: slab side + lit top surface
    for xi, yi in levels:
        x0, x1 = xi - 1.6, min(xi + run, x_end)
        slab = [(x0, yi), (x1, yi), (x1, yi + 3.8), (x0, yi + 3.8)]
        top = [(x0, yi), (x1, yi), (x1 + 2.2, yi - 2.6), (x0 + 2.2, yi - 2.6)]
        slab = [(mir(x), y) for x, y in slab]
        top = [(mir(x), y) for x, y in top]
        face(c, slab, tname, tb * 0.78, rng)
        face(c, top, tname, tb * 1.12, rng)
        ym = yi + 3.8
        c.paint(c.strip([(mir(x0), ym), (mir(x1), ym)], 0.7, False), (14, 12, 14), 0.6)
        c.paint(c.strip([(mir(x0 + 2.2), yi - 2.6), (mir(x1 + 2.2), yi - 2.6)], 0.4, False), (255, 250, 235), 0.3)
        c.paint(c.strip([(mir(x0), yi), (mir(x1), yi)], 0.45, False), (255, 250, 235), 0.28)
    if not up:
        # the pit at the bottom of the flight: dark gradient
        c.paint(c.poly([(W - 1, H), (W - 20, H), (W - 1, H - 22)]), (16, 14, 16), 0.0)
    for r in ((0, 0, W, 1.4), (0, H - 1.4, W, 1.4), (0, 0, 1.4, H), (W - 1.4, 0, 1.4, H)):
        c.paint(c.rect(*r), (92, 82, 72))
    return c


def main(out):
    os.makedirs(out, exist_ok=True)
    for fid in FAMILIES:
        for kind in ("up", "down"):
            c = side(kind, fid)
            cv2.imwrite(os.path.join(out, f"stairs_{fid}_{kind}_2x.png"), c.to_png(W * 2, H * 2))
            cv2.imwrite(os.path.join(out, f"stairs_{fid}_{kind}.png"), c.to_png(W, H))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out")
