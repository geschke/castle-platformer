"""Gym textures (outside facade) from photos: brown facade band, white panels, ribbed glowing wall.

Usage: python make_gym_textures.py PHOTO_DIR OUT_DIR [name ...]
Names: gym_fascia gym_panel gym_glow  ->  school_<name>_<light|mid|dark>.png (640x448, seamless)
The photos are stored as <id>-image.jpg in PHOTO_DIR. Only areas without lettering are used.
"""
import os
import sys

import cv2
import numpy as np

from quilt import quilt
from tilelib import flatten_light, levels, load, periodic_component, saturate, tiled_filter

OUT_W, OUT_H = 640, 448

TONES = {
    'light': (1.0, 1.0, (1, 1, 1)),
    'mid': (0.78, 0.95, (0.98, 0.99, 1.0)),
    'dark': (0.58, 0.85, (1.0, 0.99, 0.96)),
}

# Photos (file id): 491d0bb1 facade band, 7520f6ef panels, c3f92432 / 4905f4ca ribbed wall
FASCIA_PHOTO = '491d0bb1'
FASCIA_RECT = (1841, 606, 734, 221)       # x, y, w, h
FASCIA_JOINTS = (0.065, 0.223, 0.375, 0.529, 0.683, 0.833, 0.983)  # joints as a fraction of the width
PANEL_PHOTO = '7520f6ef'
PANEL_RECTS = [(116, 1270, 1700, 290), (50, 606, 1950, 255)]
GLOW_PHOTOS = [('c3f92432', (1421, 929, 443, 170)), ('4905f4ca', (862, 1004, 384, 115))]


def lum_flat(img, sigma_frac):
    """Smooth only the brightness (the photos' colour cast is dropped); result float 0..1, roughly normalised."""
    g = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY).astype(np.float32)
    blur = cv2.GaussianBlur(g, (0, 0), max(img.shape[:2]) * sigma_frac)
    return g / np.maximum(blur, 1.0)


def colorize(t, lo_bgr, hi_bgr):
    """t: float 0..1 -> colour ramp lo..hi (BGR)."""
    t = np.clip(t, 0, 1)[..., None]
    return np.array(lo_bgr, np.float32) * (1 - t) + np.array(hi_bgr, np.float32) * t


def soften(img):
    def fn(big):
        b = cv2.bilateralFilter(big, 5, 18, 5)
        blur = cv2.GaussianBlur(b, (0, 0), 0.8)
        return cv2.addWeighted(b, 1.3, blur, -0.3, 0)
    return tiled_filter(img, fn)


def tone(img, gain, sat, tint):
    x = np.clip(img.astype(np.float32) * gain * np.array(tint, np.float32), 0, 255).astype(np.uint8)
    return saturate(x, sat)


def build_fascia(photo_dir):
    img = load(os.path.join(photo_dir, FASCIA_PHOTO + '-image.jpg'))
    x, y, w, h = FASCIA_RECT
    band = img[y:y + h, x:x + w]
    # brightness structure: remove large gradients, keep fine spots and joints
    L = lum_flat(band, 0.12)
    panels = []
    for a, b in zip(FASCIA_JOINTS[:-1], FASCIA_JOINTS[1:]):
        panels.append(L[:int(h * 0.97), int(a * w) + 6:int(b * w) - 2])
    cols, rows = 8, 3
    pw = OUT_W // cols
    ys = [round(i * OUT_H / rows) for i in range(rows + 1)]
    rng = np.random.RandomState(5)
    t = np.zeros((OUT_H, OUT_W), np.float32)
    for r in range(rows):
        for c in range(cols):
            p = panels[rng.randint(len(panels))]
            ph = ys[r + 1] - ys[r]
            cell = cv2.resize(p, (pw - 3, ph - 2), interpolation=cv2.INTER_AREA)
            cell = cell * (1.0 + rng.uniform(-0.04, 0.04))
            t[ys[r] + 1:ys[r + 1] - 1, c * pw + 2:c * pw + 2 + pw - 3] = cell
            # joint: dark on the left and at the bottom
            t[ys[r]:ys[r + 1], c * pw:c * pw + 2] = 0.55
            t[ys[r + 1] - 1 if ys[r + 1] < OUT_H else OUT_H - 1, c * pw:(c + 1) * pw] = 0.55
    t = cv2.GaussianBlur(t, (0, 0), 0.6)
    # raise the contrast a little, then tint brown
    t = np.clip((t - 1.0) * 2.2 + 0.62, 0, 1)
    f = colorize(t, (34, 36, 48), (88, 96, 124))
    return np.clip(f, 0, 255).astype(np.uint8)


def build_panel(photo_dir):
    img = load(os.path.join(photo_dir, PANEL_PHOTO + '-image.jpg'))
    srcs = []
    for x, y, w, h in PANEL_RECTS:
        crop = flatten_light(img[y:y + h, x:x + w], 0.25, 0.95)
        srcs.append(cv2.resize(crop, None, fx=0.8, fy=0.8, interpolation=cv2.INTER_AREA))
    base = periodic_component(quilt(srcs, OUT_W, OUT_H, block=40, overlap=12, seed=3))
    base = saturate(soften(base), 0.08)
    # pull the brightness towards warm white (the photo had a red evening light)
    f = base.astype(np.float32)
    f = (f - f.mean()) * 2.2 + 226.0
    f *= np.array([0.96, 0.98, 1.0], np.float32)
    f = np.clip(f, 0, 255)
    # panel joints: 4 columns of 160 px, 2 rows of 224 px
    for xx in range(0, OUT_W, 160):
        f[:, xx:xx + 2] *= 0.74
        f[:, (xx + 2) % OUT_W:(xx + 3) % OUT_W + 1] *= 1.03
    for yy in range(0, OUT_H, 224):
        f[yy:yy + 2, :] *= 0.76
    return np.clip(f, 0, 255).astype(np.uint8)


def build_glow(photo_dir):
    srcs = []
    for pid, (x, y, w, h) in GLOW_PHOTOS:
        img = load(os.path.join(photo_dir, pid + '-image.jpg'))
        crop = img[y:y + h, x:x + w]
        L = lum_flat(crop, 0.30)
        L = np.clip((L - 1.0) * 3.2 + 0.62, 0, 1)     # ribs dark, faces light
        g = (L * 255).astype(np.uint8)
        g = cv2.resize(g, None, fx=1.4, fy=1.4, interpolation=cv2.INTER_CUBIC)
        srcs.append(cv2.cvtColor(g, cv2.COLOR_GRAY2BGR))
    base = periodic_component(quilt(srcs, OUT_W, OUT_H, block=40, overlap=12, seed=7))
    t = cv2.cvtColor(soften(base), cv2.COLOR_BGR2GRAY).astype(np.float32) / 255.0
    t = np.clip((t - 0.25) / 0.6, 0, 1)
    # ribs green, faces warm creamy yellow (like the glowing wall in the evening)
    f = colorize(t, (70, 120, 80), (168, 228, 236))
    return np.clip(f, 0, 255).astype(np.uint8)


BUILDERS = {'gym_fascia': build_fascia, 'gym_panel': build_panel, 'gym_glow': build_glow}


def main(photo_dir, out_dir, names):
    os.makedirs(out_dir, exist_ok=True)
    for name in names or BUILDERS:
        base = BUILDERS[name](photo_dir)
        for tn, (gain, sat, tint) in TONES.items():
            cv2.imwrite(os.path.join(out_dir, f'school_{name}_{tn}.png'), tone(base, gain, sat, tint))
        print(name)


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
