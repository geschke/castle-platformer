"""Builds the 1280x720 outdoor backdrops (day, dusk) from own photos of mountains: crop above the houses, painterly
filter, slight haze. The sky above the photo is extended with a gradient taken from the photo's top row.

Usage: python make_outdoor_backdrop.py OUT_DIR PHOTO_DIR
  needs in PHOTO_DIR: mountain_day.jpg (crop y 0..880), mountain_dusk.jpg (crop y 0..1250)
Writes OUT_DIR/outdoor_day.png and outdoor_dusk.png.
Requires: numpy, opencv-python.
"""
import os
import sys

import cv2
import numpy as np

W, H = 1280, 720


def backdrop(path, crop_h, haze, shift_y=0):
    img = cv2.imread(path)[:crop_h]
    s = W / img.shape[1]
    img = cv2.resize(img, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
    img = cv2.edgePreservingFilter(img, flags=1, sigma_s=30, sigma_r=0.35)   # painterly, no outlines
    img = cv2.GaussianBlur(img, (0, 0), 1.0)
    img = img[14:]                      # the filter leaves a dark edge row at the top
    h = img.shape[0]
    out = np.zeros((H, W, 3), np.uint8)
    top = H - h + shift_y
    if top > 0:
        # extend the sky upwards: darken the top row slowly (a real sky gets deeper toward the zenith)
        row = img[:6].mean(0, keepdims=True)
        t = np.linspace(1.0, 0.0, top)[:, None, None]
        ext = row * (1 - 0.12 * t)
        out[:top] = np.clip(ext, 0, 255).astype(np.uint8)
        out[top:] = img[:H - top]
        blend = 40
        for i in range(blend):
            a = i / blend
            out[top + i] = (out[top + i] * a + ext[-1] * (1 - a)).astype(np.uint8)
    else:
        out[:] = img[-top:H - top]
    # haze toward the bottom (the courtyard wall hides it anyway) and a little less contrast overall
    fog = np.array(haze, np.float32)
    g = np.linspace(0, 0.35, H)[:, None, None] ** 1.5
    out = (out * (1 - g * 0.5) + fog * g * 0.5).astype(np.uint8)
    return out


def main(out_dir, photo_dir):
    os.makedirs(out_dir, exist_ok=True)
    day = backdrop(os.path.join(photo_dir, 'mountain_day.jpg'), 880, (205, 190, 165))
    dusk = backdrop(os.path.join(photo_dir, 'mountain_dusk.jpg'), 1250, (150, 160, 190))
    cv2.imwrite(os.path.join(out_dir, 'outdoor_day.png'), day)
    cv2.imwrite(os.path.join(out_dir, 'outdoor_dusk.png'), dusk)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
