"""Builds the seamless school textures (light / mid / dark) from own photos of the school and its building site.

Usage: python make_school_textures.py PHOTO_DIR OUT_DIR [name ...]
PHOTO_DIR holds the photos under the names listed in MATERIALS (see below, or pass your own via the table).
Same method as make_stone_texture.py (crop -> flatten light -> image quilting -> periodic -> tones).
Writes OUT_DIR/school_<name>_<tone>.png (640x448, tile seamlessly).
Requires: numpy, opencv-python, quilt.py and tilelib.py next to it.
"""
import os
import sys

import cv2
import numpy as np

from quilt import quilt
from tilelib import flatten_light, levels, load, periodic_component, saturate, tiled_filter

OUT_W, OUT_H = 640, 448

# name: (photo id, [crop rects x,y,w,h in photo pixels], scale, block, overlap, flatten, saturation, (lo, hi, gamma), tint BGR)
MATERIALS = {
    'brick':     ('a4976e8b', [(290, 1500, 520, 330)], 0.62, 32, 10, 0.30, 0.95, (0.03, 0.97, 1.0), (1.0, 1.0, 1.0)),  # feine Ziegel; danach clean_school_brick.py (Flecken weg, heller, mid/dark aus light)
    'waschbeton': ('14651ac1', [(765, 1370, 70, 80), (850, 1335, 110, 75)], 1.6, 24, 8, 0.30, 0.55, (0.04, 0.96, 1.0), (0.96, 1.0, 1.04)),
    'white_tiles': ('b0d27bf5', [(190, 1015, 210, 130), (190, 1235, 210, 120)], 1.6, 32, 10, 0.30, 0.25, (0.02, 0.98, 1.0), (1.0, 1.0, 1.0)),
    'hex_pavers': ('d359cd5e', [(0, 2150, 1932, 420)], 0.55, 32, 10, 0.30, 0.55, (0.03, 0.97, 1.0), (1.0, 1.0, 1.0)),
    'yardconcrete': ('0e62f014', [(100, 1700, 500, 800)], 0.5, 32, 10, 0.30, 0.45, (0.03, 0.97, 1.0), (1.0, 1.0, 1.0)),
    'asphalt': ('0e62f014', [(1560, 1950, 360, 440)], 0.7, 32, 10, 0.30, 0.6, (0.0, 1.0, 1.0), (1.0, 1.0, 1.0)),
    'woodchips': ('2a2cec3b', [(1200, 1900, 700, 600)], 0.5, 32, 10, 0.30, 0.9, (0.03, 0.97, 1.0), (1.0, 1.0, 1.0)),
    'tarp':      ('39b10b8b', [(880, 1100, 900, 330)], 0.9, 40, 12, 0.35, 0.20, (0.05, 0.95, 1.0), (1.0, 1.0, 1.0)),
}

TONES = {
    'light': (1.0, 1.0, (1, 1, 1)),
    'mid': (0.78, 0.95, (0.98, 0.99, 1.0)),
    'dark': (0.58, 0.85, (1.0, 0.99, 0.96)),
}


def soften(img):
    def fn(big):
        b = cv2.bilateralFilter(big, 5, 18, 5)
        blur = cv2.GaussianBlur(b, (0, 0), 0.8)
        return cv2.addWeighted(b, 1.3, blur, -0.3, 0)
    return tiled_filter(img, fn)


def tone(img, gain, sat, tint):
    x = np.clip(img.astype(np.float32) * gain * np.array(tint, np.float32), 0, 255).astype(np.uint8)
    return saturate(x, sat)


def build(name, photo_dir):
    pid, rects, scale, block, overlap, flat, sat, lv, tint = MATERIALS[name]
    img = load(os.path.join(photo_dir, pid + '-image.jpg'))
    srcs = []
    for x, y, w, h in rects:
        crop = flatten_light(img[y:y + h, x:x + w], flat, 0.9)
        crop = cv2.resize(crop, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA if scale < 1 else cv2.INTER_CUBIC)
        srcs.append(crop)
    base = periodic_component(quilt(srcs, OUT_W, OUT_H, block=block, overlap=overlap, seed=11))
    base = levels(saturate(soften(base), sat), *lv)
    return np.clip(base.astype(np.float32) * np.array(tint, np.float32), 0, 255).astype(np.uint8)


def main(photo_dir, out_dir, names):
    os.makedirs(out_dir, exist_ok=True)
    for name in names or MATERIALS:
        base = build(name, photo_dir)
        for tn, (gain, sat, tint) in TONES.items():
            cv2.imwrite(os.path.join(out_dir, f'school_{name}_{tn}.png'), tone(base, gain, sat, tint))
        print(name)


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
