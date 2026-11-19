"""Builds the seamless wood textures (light / mid / dark) with horizontal grain from own photos of old wood.

Usage: python make_wood_texture.py OUT_DIR PHOTO@x,y,w,h[,rotation[,scale]] [...]
  rotation: degrees counter-clockwise (90 turns vertical planks into horizontal ones), default 0
  scale:    photo downscale factor, default 0.3 (planks of about 32 px)
Writes OUT_DIR/wood_light.png, wood_mid.png, wood_dark.png (640x448, tile seamlessly).
"""
import os
import sys

import cv2
import numpy as np

from make_stone_texture import tone
from quilt import quilt
from tilelib import levels, load, periodic_component, saturate, tiled_filter

OUT_W, OUT_H = 640, 448
TONES = {'light': (1.0, 1.0, (1, 1, 1)), 'mid': (0.78, 0.95, (0.98, 0.99, 1.0)), 'dark': (0.58, 0.85, (1.0, 0.99, 0.96))}


def rotate(img, deg):
    if deg % 90 == 0:
        return np.ascontiguousarray(np.rot90(img, int(deg // 90) % 4))
    h, w = img.shape[:2]
    m = cv2.getRotationMatrix2D((w / 2, h / 2), deg, 1.0)
    out = cv2.warpAffine(img, m, (w, h), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)
    return out[int(h * 0.12):int(h * 0.88), int(w * 0.12):int(w * 0.88)]


def flatten_brightness(img, sigma_frac=0.25, strength=0.9):
    """Remove uneven lighting from the brightness only, so the warm wood colour stays."""
    lab = cv2.cvtColor(img, cv2.COLOR_BGR2LAB).astype(np.float32)
    lum = lab[..., 0]
    blur = cv2.GaussianBlur(lum, (0, 0), max(img.shape[:2]) * sigma_frac)
    lab[..., 0] = lum * (1 - strength) + lum / np.maximum(blur, 1.0) * lum.mean() * strength
    return cv2.cvtColor(np.clip(lab, 0, 255).astype(np.uint8), cv2.COLOR_LAB2BGR)


def load_crop(spec):
    path, _, rest = spec.partition('@')
    nums = [float(v) for v in rest.split(',')] if rest else []
    img = load(path)
    if nums:
        x, y, w, h = (int(v) for v in nums[:4])
        img = img[y:y + h, x:x + w]
    deg = nums[4] if len(nums) > 4 else 0
    scale = nums[5] if len(nums) > 5 else 0.3
    img = flatten_brightness(rotate(img, deg))
    return cv2.resize(img, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)


def main(out_dir, specs):
    srcs = [s for s in (load_crop(p) for p in specs) if min(s.shape[:2]) > 44]
    per = periodic_component(quilt(srcs, OUT_W, OUT_H, block=40, overlap=12, seed=5))

    def smooth(big):
        b = cv2.bilateralFilter(big, 5, 18, 5)
        return cv2.addWeighted(b, 1.25, cv2.GaussianBlur(b, (0, 0), 0.8), -0.25, 0)

    base = levels(saturate(tiled_filter(per, smooth), 1.2), 0.0, 0.8, 0.8)   # lift the dark gaps and brighten
    m = base.reshape(-1, 3).mean(0)
    base = np.clip(m + (base.astype(np.float32) - m) * 1.5, 0, 255).astype(np.uint8)   # more contrast
    os.makedirs(out_dir, exist_ok=True)
    for name, (gain, sat, tint) in TONES.items():
        cv2.imwrite(os.path.join(out_dir, f'wood_{name}.png'), tone(base, gain, sat, tint))


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:])
