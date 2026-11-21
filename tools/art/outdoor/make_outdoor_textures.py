"""Builds seamless outdoor textures (rubble wall, cobblestones): painted stone shapes (periodic Voronoi cells with
mortar and a light bevel), coloured and grained from samples of own photos.

Usage: python make_outdoor_textures.py OUT_DIR PHOTO_DIR
  needs in PHOTO_DIR: wall_ruin.jpg, wall_house.jpg, cobble.jpg (own photos, not in the repo)
Writes OUT_DIR/stone_out.png and cobble.png (640x448, tile seamlessly).
Requires: numpy, scipy, opencv-python.
"""
import os
import sys

import cv2
import numpy as np
from scipy.spatial import cKDTree

from tilelib import flatten_light, load

W, H = 640, 448


def cells(n_x, n_y, jitter, seed):
    rng = np.random.default_rng(seed)
    gx, gy = np.meshgrid((np.arange(n_x) + 0.5) / n_x, (np.arange(n_y) + 0.5) / n_y)
    px = (gx + (rng.random(gx.shape) - 0.5) * jitter / n_x) % 1.0
    py = (gy + (rng.random(gy.shape) - 0.5) * jitter / n_y) % 1.0
    return np.stack([px.ravel() * W, py.ravel() * H], 1)


def voronoi(pts, stretch_y):
    """F1, F2 and the nearest cell index on a seamless 3x3 tiling (y stretched: stones wider than high)."""
    big = np.concatenate([pts + np.array([dx * W, dy * H]) for dy in (-1, 0, 1) for dx in (-1, 0, 1)])
    ids = np.tile(np.arange(len(pts)), 9)
    tree = cKDTree(big * np.array([1.0, stretch_y]))
    yy, xx = np.mgrid[0:H, 0:W]
    q = np.stack([xx.ravel() + 0.5, (yy.ravel() + 0.5) * stretch_y], 1)
    d, i = tree.query(q, k=2)
    return d[:, 0].reshape(H, W), d[:, 1].reshape(H, W), ids[i[:, 0]].reshape(H, W)


def samples(path, rect, n, patch=5, seed=0):
    x, y, w, h = rect
    img = flatten_light(load(path)[y:y + h, x:x + w], 0.25, 0.9)
    rng = np.random.default_rng(seed)
    out = []
    for _ in range(n):
        ys, xs = rng.integers(0, img.shape[0] - patch), rng.integers(0, img.shape[1] - patch)
        c = img[ys:ys + patch, xs:xs + patch].reshape(-1, 3).mean(0)   # BGR
        b, g, r = c
        if b > r + 6 or g > r + 10 or not 60 < c.mean() < 205 or c.max() - c.min() > 55:
            continue                                                  # sky, leaves, signs: not stone
        out.append(c)
    return np.array(out, np.float32), img


def grain(img, scale, seed):
    """Zero-mean fine detail taken from the photo itself (seamless via a random tiled crop + periodic blend)."""
    rng = np.random.default_rng(seed)
    g = cv2.cvtColor(cv2.resize(img, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA), cv2.COLOR_BGR2GRAY).astype(np.float32)
    g = g - cv2.GaussianBlur(g, (0, 0), 4)
    out = np.zeros((H, W), np.float32)
    for yy in range(0, H, g.shape[0]):
        for xx in range(0, W, g.shape[1]):
            c = np.roll(g, (int(rng.integers(0, g.shape[0])), int(rng.integers(0, g.shape[1]))), (0, 1))
            hh, ww = min(g.shape[0], H - yy), min(g.shape[1], W - xx)
            out[yy:yy + hh, xx:xx + ww] = c[:hh, :ww]
    return cv2.GaussianBlur(out, (0, 0), 0.6)


def paint(f1, f2, cid, pal, mortar, gr, mortar_w, bevel_w, tint_var, seed, gain, darken_mortar):
    rng = np.random.default_rng(seed)
    n = cid.max() + 1
    base = pal[rng.integers(0, len(pal), n)] * (1 + (rng.random((n, 1)) - 0.5) * tint_var)
    col = base[cid]
    e = f2 - f1                                    # 0 at the seam between two stones
    h = np.clip(e / bevel_w, 0, 1) ** 0.7          # rounded stone surface
    # light from the top left: slope of the height field (periodic)
    gx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    shade = 1.0 - 0.45 * (gx * 0.7 + gy * 0.7) * 2.0
    col = col * np.clip(shade, 0.7, 1.25)[..., None] * gain
    col += gr[..., None] * 0.9
    m = np.clip(1 - e / mortar_w, 0, 1)[..., None] ** 1.5
    mc = np.array(mortar, np.float32)[None, None, :] + gr[..., None] * 0.5
    col = col * (1 - m) + mc * m * darken_mortar
    return np.clip(col, 0, 255).astype(np.uint8)


def main(out_dir, photo_dir):
    P = lambda k: os.path.join(photo_dir, k)
    os.makedirs(out_dir, exist_ok=True)
    # --- rubble wall: irregular stones, wider than high ---
    pal1, img1 = samples(P('wall_ruin.jpg'), (608, 776, 372, 420), 160, 9, 1)
    pal2, _ = samples(P('wall_house.jpg'), (935, 840, 625, 170), 100, 7, 2)
    pal = np.concatenate([pal1, pal2])
    pal = np.clip((pal - pal.mean(0)) * 1.1 + pal.mean(0), 0, 255)
    f1, f2, cid = voronoi(cells(52, 38, 1.0, 5), 1.5)
    gr = grain(img1, 0.30, 3) * 0.8
    stone = paint(f1, f2, cid, pal, (58, 54, 50), gr, 1.8, 4.0, 0.2, 5, 1.0, 1.0)
    cv2.imwrite(os.path.join(out_dir, 'stone_out.png'), stone)
    # --- cobblestones: small, roundish, close together ---
    pc, imgc = samples(P('cobble.jpg'), (1240, 1960, 400, 240), 200, 5, 4)
    pc = np.clip((pc - pc.mean(0)) * 1.15 + pc.mean(0) * 0.95, 0, 255)
    f1, f2, cid = voronoi(cells(64, 46, 0.8, 9), 1.15)
    gr = grain(imgc, 0.5, 6) * 0.7
    cob = paint(f1, f2, cid, pc, (56, 56, 56), gr, 1.5, 3.0, 0.16, 8, 0.95, 1.0)
    cv2.imwrite(os.path.join(out_dir, 'cobble.png'), cob)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
