"""Builds the calm, dark background textures (light / mid / dark) from smooth plaster and rock areas of own photos.

Usage: python make_background_texture.py OUT_DIR PHOTO@x,y,w,h [PHOTO@x,y,w,h ...]
Writes OUT_DIR/background_light.png, background_mid.png, background_dark.png (640x448, tile seamlessly).
Cracks and cast shadows are flattened on purpose: the background must stay quiet behind platforms.
"""
import os
import sys

import cv2
import numpy as np

from quilt import quilt
from tilelib import flatten_light, load, periodic_component, saturate, tiled_filter

SCALE = 0.14
OUT_W, OUT_H = 640, 448
CONTRAST, GAIN, SAT = 0.8, 0.5, 0.6
# brightness relative to the light background, same steps as the stone tones
TONES = {'light': 1.0, 'mid': 0.78, 'dark': 0.58}


def build(srcs):
    per = periodic_component(quilt(srcs, OUT_W, OUT_H, block=40, overlap=12, seed=7))

    def smooth(big):
        return cv2.GaussianBlur(cv2.bilateralFilter(big, 5, 22, 5), (0, 0), 0.7)

    x = saturate(tiled_filter(per, smooth), SAT).astype(np.float32)
    lum = x.mean(2, keepdims=True)
    mu, sd = lum.mean(), lum.std()
    lo, hi = mu - 1.1 * sd, mu + 1.4 * sd      # squash dark cracks/shadows and bright spots
    lum2 = np.where(lum < lo, lo - (lo - lum) * 0.15, np.where(lum > hi, hi + (lum - hi) * 0.2, lum))
    x = x * (lum2 / np.maximum(lum, 1))
    m = x.mean((0, 1))
    x = m + (x - m) * CONTRAST
    return np.clip(x * GAIN * np.array([1.0, 0.99, 0.96]), 0, 255)


def main(out_dir, photos):
    srcs = []
    for p in photos:
        path, _, rect = p.partition('@')
        img = load(path)
        if rect:
            x, y, w, h = (int(v) for v in rect.split(','))
            img = img[y:y + h, x:x + w]
        img = cv2.resize(flatten_light(img, 0.25, 0.9), None, fx=SCALE, fy=SCALE, interpolation=cv2.INTER_AREA)
        if min(img.shape[:2]) > 48:
            srcs.append(img)
    base = build(srcs)
    os.makedirs(out_dir, exist_ok=True)
    for name, k in TONES.items():
        cv2.imwrite(os.path.join(out_dir, f'background_{name}.png'), np.clip(base * k, 0, 255).astype(np.uint8))


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:])
