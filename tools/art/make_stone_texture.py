"""Builds the seamless stone textures (light / mid / dark) from own photos of castle walls.

Usage: python make_stone_texture.py OUT_DIR PHOTO[@x,y,w,h] [PHOTO ...]
An optional crop rectangle picks the wall area of a photo (default: the whole photo).
Writes OUT_DIR/stone_light.png, stone_mid.png, stone_dark.png (640x448, tile seamlessly).
Requires: numpy, opencv-python (see README.md).
"""
import os
import sys

import cv2
import numpy as np

from quilt import quilt
from tilelib import flatten_light, levels, load, periodic_component, saturate, tiled_filter

SCALE = 0.08      # photo downscale factor: the finer, the smaller the stones look
BLOCK, OVERLAP, SEED = 32, 10, 11
OUT_W, OUT_H = 640, 448


def soften(img):
    """Smooth the quilting noise while keeping the stone edges (on a 3x3 tiling, so it stays seamless)."""
    def fn(big):
        b = cv2.bilateralFilter(big, 5, 18, 5)
        blur = cv2.GaussianBlur(b, (0, 0), 0.8)
        return cv2.addWeighted(b, 1.3, blur, -0.3, 0)
    return tiled_filter(img, fn)


def warm(img, tint=(0.97, 1.0, 1.04)):
    return np.clip(img.astype(np.float32) * np.array(tint, np.float32), 0, 255).astype(np.uint8)


def tone(img, gain, sat, tint):
    x = np.clip(img.astype(np.float32) * gain * np.array(tint, np.float32), 0, 255).astype(np.uint8)
    return saturate(x, sat)


TONES = {
    'light': (1.0, 1.0, (1, 1, 1)),                # upper rooms
    'mid': (0.78, 0.95, (0.98, 0.99, 1.0)),        # middle rooms
    'dark': (0.58, 0.85, (1.0, 0.99, 0.96)),       # lower rooms / cellars
}


def main(out_dir, photos):
    srcs = []
    for p in photos:
        path, _, rect = p.partition('@')
        img = load(path)
        if rect:
            x, y, w, h = (int(v) for v in rect.split(','))
            img = img[y:y + h, x:x + w]
        img = flatten_light(img, 0.25, 0.9)
        srcs.append(cv2.resize(img, None, fx=SCALE, fy=SCALE, interpolation=cv2.INTER_AREA))
    base = periodic_component(quilt(srcs, OUT_W, OUT_H, block=BLOCK, overlap=OVERLAP, seed=SEED))
    base = warm(levels(saturate(soften(base), 0.92), 0.04, 0.93, 1.0))
    os.makedirs(out_dir, exist_ok=True)
    for name, (gain, sat, tint) in TONES.items():
        cv2.imwrite(os.path.join(out_dir, f'stone_{name}.png'), tone(base, gain, sat, tint))


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:])
