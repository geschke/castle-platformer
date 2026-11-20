"""Draws the key and coin sprites (own drawings in code, no photos, no AI model).

Usage: python draw_keys_coins.py OUT_DIR
  key_<color>.png / key_<color>_2x.png   24x36 (and 48x72), sprite centre = key origin, one bow shape per colour
  coin_<0..7>.png / coin_<0..7>_2x.png   20x20 (and 40x40), 8 frames of a spinning coin (0 = front, 4 = back)
Key colours are the ones in GameState.KEY_COLORS (extend KEYS below for a new colour).
Requires: numpy, opencv-python and draw_doors.py (same folder).
"""
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from draw_doors import Canvas, mat  # noqa: E402

# colour id -> (RGB as in GameState.KEY_COLORS, bow shape)
KEYS = {
    "red": ((219, 66, 66), "trefoil"),
    "blue": ((77, 128, 230), "round"),
    "green": ((77, 199, 102), "diamond"),
    "yellow": ((237, 209, 71), "square"),
}


def rrect(c, x, y, w, h, r):
    m = c.rect(x + r, y, w - 2 * r, h) | c.rect(x, y + r, w, h - 2 * r)
    for cx, cy in ((x + r, y + r), (x + w - r, y + r), (x + r, y + h - r), (x + w - r, y + h - r)):
        m = m | c.circle((cx, cy), r)
    return m


def draw_key(c, rgb, bow):
    m = mat(rgb)
    cx, by = 12.0, 9.0
    # shaft and bit first, the bow on top
    c.add(c.strip([(cx, 15), (cx, 33.2)], 3.2, False), m, outline=0.7, bevel=0.8)
    c.add(c.rect(cx - 2.6, 17.4, 5.2, 1.8), m, outline=0.5, bevel=0.5)           # collar
    c.add(c.rect(cx + 1.0, 25.0, 7.2, 3.0), m, outline=0.6, bevel=0.6)           # bit teeth
    c.add(c.rect(cx + 1.0, 30.0, 5.0, 3.2), m, outline=0.6, bevel=0.6)
    c.paint(c.rect(cx + 5.2, 28.4, 1.6, 1.6), (20, 16, 18), 0.0)
    if bow == "round":
        outer = c.circle((cx, by), 7.6); inner = c.circle((cx, by), 3.6)
    elif bow == "trefoil":
        pts = [(cx, 4.6), (cx - 4.6, 11.4), (cx + 4.6, 11.4)]
        outer = c.circle((cx, 9.4), 4.2)
        for p in pts:
            outer = outer | c.circle(p, 4.2)
        inner = c.circle(pts[0], 1.7) | c.circle(pts[1], 1.7) | c.circle(pts[2], 1.7)
    elif bow == "diamond":
        outer = c.poly([(cx, 0.8), (cx + 8.2, by), (cx, 17.2), (cx - 8.2, by)])
        inner = c.poly([(cx, 5.4), (cx + 3.8, by), (cx, 12.6), (cx - 3.8, by)])
    else:  # square
        outer = rrect(c, cx - 7.6, 2.2, 15.2, 13.6, 3.0); inner = rrect(c, cx - 3.6, 6.0, 7.2, 6.0, 1.2)
    ring = cv2.subtract(outer, inner)
    c.add(ring, m, outline=0.7, bevel=0.9)
    # small glint
    c.blend(cv2.bitwise_and(c.circle((cx - 4.2, by - 3.6), 0.9), ring), m["light"], 0.9)


def draw_coin(c, ang_deg):
    R = 8.6
    cx, cy = 10.0, 10.0
    ca = np.cos(np.radians(ang_deg))
    a = max(abs(ca) * R, 1.5)
    gold = mat((240, 192, 60)); rim = mat((196, 140, 36)); deep = (150, 98, 24)
    if abs(ca) < 0.12:                                   # edge on
        c.add(c.rect(cx - 1.6, cy - R, 3.2, 2 * R), rim, outline=0.6, bevel=0.5)
        for y in np.arange(cy - R + 1.5, cy + R - 1, 1.8):
            c.paint(c.rect(cx - 1.6, y, 3.2, 0.5), deep, 0.7)
        return
    c.add(c.ellipse((cx, cy), (a, R)), rim, outline=0.7, bevel=0.8)
    face = c.ellipse((cx, cy), (a * 0.80, R * 0.80))
    c.add(face, gold, outline=0.0, bevel=0.7)
    s = abs(ca)
    if ca > 0:                                           # front: small crown
        pts = [(-4.2, 2.6), (-4.6, -2.6), (-2.2, 0.0), (0, -3.6), (2.2, 0.0), (4.6, -2.6), (4.2, 2.6)]
        c.paint(c.poly([(cx + x * s, cy + y + 0.2) for x, y in pts]), deep, 1.0)
        c.paint(c.rect(cx - 4.2 * s, cy + 3.4, 8.4 * s, 1.5), deep, 1.0)
    else:                                                # back: castle tower
        c.paint(c.rect(cx - 3.0 * s, cy - 1.0, 6.0 * s, 6.0), deep, 1.0)
        for x in (-3.0, -0.8, 1.4):
            c.paint(c.rect(cx + x * s, cy - 3.2, 1.6 * s, 2.4), deep, 1.0)
        c.paint(c.rect(cx - 0.9 * s, cy + 2.2, 1.8 * s, 2.8), gold["base"][::-1], 1.0)
    c.blend(cv2.bitwise_and(c.circle((cx - a * 0.45, cy - R * 0.5), 0.9), face), gold["light"], 0.9)


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for name, (rgb, bow) in KEYS.items():
        c = Canvas(24, 36)
        draw_key(c, rgb, bow)
        for scale, suf in ((1, ""), (2, "_2x")):
            cv2.imwrite(os.path.join(out_dir, f"key_{name}{suf}.png"), c.to_png(24 * scale, 36 * scale))
    for i in range(8):
        c = Canvas(20, 20)
        draw_coin(c, i * 45.0)
        for scale, suf in ((1, ""), (2, "_2x")):
            cv2.imwrite(os.path.join(out_dir, f"coin_{i}{suf}.png"), c.to_png(20 * scale, 20 * scale))
    print("ok")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out_kc")
