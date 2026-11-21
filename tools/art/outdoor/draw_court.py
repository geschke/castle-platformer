"""Draws the courtyard props (own drawings in code): covered draw well, iron fence segment, round tree (summer and
autumn), grass edge strip. Surface grain comes from the outdoor textures made from own photos.

Usage: python draw_court.py OUT_DIR TEX_DIR      (TEX_DIR holds stone_out.png and wood_mid.png)
Needs draw_doors.py in the same folder. Writes native and _2x pictures:
  well(.png|_2x.png)         140x132, origin = bottom centre
  fence_iron(...)            64x64 seamless along x, origin = bottom left (spear tips reach the top)
  tree_summer, tree_autumn   160x200, origin = bottom centre (trunk foot)
  grass_top(...)             64x14 seamless along x, laid on top of a ground tile
Requires: numpy, opencv-python.
"""
import os
import sys

import cv2
import numpy as np

import draw_doors as dd
from draw_doors import Canvas, SS, mat

IRON = mat((58, 58, 64)); IRON_D = mat((40, 40, 46))
WOOD = mat((104, 82, 62)); WOOD_D = mat((74, 58, 44))
STONE = mat((150, 146, 138))
ROOF = mat((92, 78, 66))


def sample(c, img, scale=1.0, off=(0, 0)):
    """Texture image (BGR uint8) sampled over the canvas, one texture pixel per drawing unit / scale."""
    ys = ((c.Y * scale + off[1]) % img.shape[0]).astype(np.int32)
    xs = ((c.X * scale + off[0]) % img.shape[1]).astype(np.int32)
    return img[ys, xs].astype(np.float32)


def shade(t, k):
    return np.clip(t * k, 0, 255)


def ground_shadow(c, cx, y, rx, ry, a=0.35):
    c.blend(c.ellipse((cx, y), (rx, ry)), (20, 20, 24), a)


def well(stone, wood):
    c = Canvas(140, 132, seed=4)
    ground = 129
    ground_shadow(c, 70, ground, 52, 5)
    # --- round stone shaft ---
    body = c.poly([(32, 100), (108, 100), (111, 124), (109, 128), (31, 128), (29, 124)])
    base_e = c.ellipse((70, 126), (41, 5.5))
    c.add(cv2.bitwise_or(body, base_e), STONE, outline=0.9, bevel=0, tex=shade(sample(c, stone, 1.0, (30, 40)), 0.95))
    # roundness: darker toward the sides, light from the left
    xs = (c.X - 70) / 40.0
    ring = np.clip(np.abs(xs) ** 2, 0, 1)
    c.blend(cv2.bitwise_and(body, np.full_like(body, 255)), (24, 26, 30), 0.0)
    shade_m = (np.clip(ring * 0.55 + (xs > 0) * 0.1, 0, 0.7) * 255).astype(np.uint8)
    c.blend(cv2.bitwise_and(cv2.bitwise_or(body, base_e), shade_m), (24, 26, 30), 0.85)
    # --- wooden cover on top ---
    top = c.ellipse((70, 100), (41, 8))
    edges = np.arange(40, 105, 7.5)
    c.add(top, WOOD, outline=0.9, bevel=0.6, tex=c.planks((104, 82, 62), None, edges, angle=0, var=0.12, seed=3))
    # --- posts, braces ---
    for x0 in (34, 99):
        c.add(c.rect(x0, 36, 8, 66), WOOD, outline=0.8, bevel=0.9, tex=c.planks((92, 72, 54), None, [x0 + 4], angle=0, var=0.08, seed=x0))
    for (xa, ya, xb, yb) in ((22, 116, 38, 84), (118, 116, 102, 84)):
        c.add(c.strip([(xa, ya), (xb, yb)], 5.0, False), WOOD, outline=0.7, bevel=0.7)
    c.add(c.rect(18, 118, 36, 6), WOOD_D, outline=0.7, bevel=0.6)
    c.add(c.rect(86, 118, 36, 6), WOOD_D, outline=0.7, bevel=0.6)
    # --- big wheel behind the left post ---
    c.paint(c.ring((24, 70), 24, 3.2), WOOD_D)
    c.paint(c.ring((24, 70), 23, 1.2), WOOD)
    for a in (0, 60, 120):
        d = np.radians(a)
        c.add(c.strip([(24 - 23 * np.cos(d), 70 - 23 * np.sin(d)), (24 + 23 * np.cos(d), 70 + 23 * np.sin(d))], 2.2, False), WOOD_D, outline=0.4, bevel=0.3)
    # --- roller with chain and bucket ---
    c.add(c.rect(30, 58, 80, 8), WOOD, outline=0.8, bevel=0.9, tex=c.planks((86, 68, 52), None, [], angle=90, var=0.0, seed=8))
    for x in (46, 94):
        c.paint(c.rect(x, 58, 3, 8), IRON)
    c.add(c.strip([(70, 66), (70, 80)], 1.3, False), IRON, outline=0.3, bevel=0.0)
    c.add(c.rect(62, 80, 16, 15), WOOD, outline=0.8, bevel=0.7, tex=c.planks((98, 76, 56), None, np.arange(64, 78, 3.2), angle=0, var=0.1, seed=6))
    for yb in (84, 91):
        c.paint(c.rect(62, yb, 16, 1.6), IRON)
    c.paint(c.strip([(63, 80), (70, 76), (77, 80)], 1.0, False), IRON)
    # --- roof: wooden shingles with moss ---
    roof = c.poly([(6, 44), (134, 44), (120, 10), (20, 10)])
    rows = int(34 / 5.0)
    tex = np.zeros((c.H, c.W, 3), np.float32) + np.array(ROOF["base"], np.float32)
    rng = np.random.default_rng(12)
    for r in range(rows + 1):
        y = 10 + r * 5.0
        shift = (r % 2) * 5
        for x in np.arange(-5 + shift, 142, 10):
            f = rng.uniform(0.82, 1.12)
            m = c.rect(x, y, 9, 5)
            tex[m > 0] = np.array(ROOF["base"], np.float32) * f
            line = cv2.bitwise_and(m, cv2.bitwise_not(cv2.erode(m, np.ones((3, 3), np.uint8), iterations=int(0.5 * SS))))
            tex[line > 0] *= 0.62
    moss = cv2.GaussianBlur(rng.random((c.H // 6, c.W // 6)).astype(np.float32), (0, 0), 2.2)
    moss = cv2.resize(moss, (c.W, c.H))
    moss = np.clip((moss - np.percentile(moss, 55)) * 14, 0, 1)
    mc = np.array((78, 128, 98), np.float32) * (0.8 + 0.4 * rng.random((c.H, c.W, 1)))
    tex = tex * (1 - moss[..., None] * 0.78) + mc * moss[..., None] * 0.78
    c.add(roof, ROOF, outline=1.0, bevel=0.0, tex=tex)
    # eaves: dark underside and light top edge
    c.paint(c.poly([(6, 44), (134, 44), (133, 47), (7, 47)]), mat((48, 38, 30)))
    c.paint(c.poly([(20, 10), (120, 10), (121, 12), (19, 12)]), mat((150, 136, 112)), 0.6)
    return c


def fence_iron():
    c = Canvas(64, 64, seed=2)
    # rails
    c.add(c.rect(0, 18, 64, 3), IRON, outline=0.5, bevel=0.6)
    c.add(c.rect(0, 54, 64, 3), IRON, outline=0.5, bevel=0.6)
    # circle band between two thin rails
    c.add(c.rect(0, 30, 64, 1.6), IRON, outline=0.4, bevel=0.0)
    c.add(c.rect(0, 40, 64, 1.6), IRON, outline=0.4, bevel=0.0)
    for x in np.arange(4, 64, 8):
        c.paint(c.ring((x, 35.5), 4.2, 1.4), IRON)
    # bars with spear tips (period 8 units, so the tile repeats)
    for x in np.arange(0, 64, 8):
        cx = x + 4
        c.add(c.rect(cx - 1.2, 8, 2.4, 56), IRON, outline=0.5, bevel=0.6)
        tip = c.poly([(cx, 0), (cx + 3.6, 8.5), (cx + 1.2, 8.5), (cx + 1.2, 10), (cx - 1.2, 10), (cx - 1.2, 8.5), (cx - 3.6, 8.5)])
        c.add(tip, IRON, outline=0.5, bevel=0.5)
    return c


def leaf_noise(c, seed, scale):
    rng = np.random.default_rng(seed)
    n = cv2.resize(rng.random((c.H // 4, c.W // 4)).astype(np.float32), (c.W, c.H), interpolation=cv2.INTER_CUBIC)
    n = cv2.GaussianBlur(n, (0, 0), scale)
    return (n - n.min()) / (n.max() - n.min() + 1e-6)


def tree(autumn, wood):
    c = Canvas(160, 200, seed=7)
    ground_shadow(c, 80, 197, 46, 5, 0.3)
    # trunk
    trunk = c.poly([(72, 198), (76, 150), (74, 112), (86, 112), (84, 150), (92, 198)])
    c.add(trunk, WOOD_D, outline=0.9, bevel=0.0, tex=shade(sample(c, wood, 0.6, (120, 40)), 0.62))
    c.paint(c.poly([(72, 198), (76, 150), (76, 150), (78, 198)]), (30, 24, 20), 0.35)
    for (xa, ya, xb, yb) in ((80, 140, 56, 108), (82, 132, 108, 100), (80, 120, 80, 88)):
        c.add(c.strip([(xa, ya), (xb, yb)], 6.0, False), WOOD_D, outline=0.7, bevel=0.0)
    pal = ([(52, 128, 188), (40, 108, 170), (66, 150, 204), (46, 96, 150)] if autumn
           else [(66, 130, 76), (52, 110, 62), (88, 156, 92), (40, 92, 54)])
    # crown: overlapping blobs, back to front, lit from the top left
    blobs = [(80, 70, 48), (46, 82, 32), (114, 80, 32), (60, 44, 34), (102, 46, 34), (80, 30, 30), (34, 100, 20), (126, 98, 20)]
    for i, (x, y, r) in enumerate(blobs):
        col = pal[i % len(pal)]
        m = c.circle((x, y), r)
        c.add(m, mat(col[::-1]), outline=0.9, bevel=0.0)
        hl = c.circle((x - r * 0.28, y - r * 0.3), r * 0.62)
        c.blend(cv2.bitwise_and(hl, m), np.minimum(np.array(col[::-1][::-1], np.float32) * 1.25 + 14, 255)[::-1] if False else tuple(min(v * 1.22 + 12, 255) for v in col[::-1]), 0.55)
    # leaf speckle
    n = leaf_noise(c, 5, 1.6)
    alpha = c.img[..., 3] > 200
    dark = (n < 0.38) & alpha
    light = (n > 0.7) & alpha
    c.img[..., :3][dark] *= 0.8
    c.img[..., :3][light] = np.minimum(c.img[..., :3][light] * 1.16 + 6, 255)
    return c


def grass_top():
    c = Canvas(64, 14, seed=3)
    rng = np.random.default_rng(21)
    base = c.rect(0, 9, 64, 5)
    c.blend(base, (52, 118, 70))                          # BGR green band that sits on the ground edge
    for x in np.arange(0, 64, 1.0):
        for k in range(2):
            h = rng.uniform(4, 11)
            x0 = (x + rng.uniform(-0.6, 0.6))
            lean = rng.uniform(-2.2, 2.2)
            g = rng.uniform(0.75, 1.25)
            col = (min(54 * g, 255), min(124 * g, 255), min(76 * g, 255))
            for off in (-64, 0, 64):                      # wrap so it tiles
                pts = [(x0 + off - 0.8, 13), (x0 + off + lean, 13 - h), (x0 + off + 0.8, 13)]
                c.blend(c.poly(pts), col, 0.95)
    return c


def write(path, c, w, h):
    cv2.imwrite(path + '.png', c.to_png(w, h))
    cv2.imwrite(path + '_2x.png', c.to_png(w * 2, h * 2))


def main(out_dir, tex_dir):
    os.makedirs(out_dir, exist_ok=True)
    stone = cv2.imread(os.path.join(tex_dir, 'stone_out.png'))
    wood = cv2.imread(os.path.join(tex_dir, 'wood_mid.png'))
    write(os.path.join(out_dir, 'well'), well(stone, wood), 140, 132)
    write(os.path.join(out_dir, 'fence_iron'), fence_iron(), 64, 64)
    write(os.path.join(out_dir, 'tree_summer'), tree(False, wood), 160, 200)
    write(os.path.join(out_dir, 'tree_autumn'), tree(True, wood), 160, 200)
    write(os.path.join(out_dir, 'grass_top'), grass_top(), 64, 14)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
