"""Baut den Himmel-Hintergrund fuer die Schule (1280x720, `assets/outdoor/backdrop_school.png`): flach gemalte Wolken aus
einem Foto (Himmel ueber der Turnhalle, nur Himmel, keine Haeuser), glatter Blauverlauf, unten ein flacher Streifen
ferner Baeume. Gleicher gemalter Stil wie `backdrop_day.png`.

Aufruf: python make_school_backdrop.py OUT.png SKY_PHOTO
  SKY_PHOTO: Foto mit freiem Himmel im Hochformat (oben 1932x1030 ab x=100 werden benutzt), z.B. die Turnhallenfotos.
Braucht: numpy, opencv-python.
"""
import sys

import cv2
import numpy as np

W, H = 1280, 720


def sky_gradient():
    top = np.array([222, 148, 92], np.float32)      # BGR, tiefer am Zenit
    bot = np.array([240, 208, 170], np.float32)     # heller zum Horizont
    t = np.linspace(0, 1, H, dtype=np.float32)[:, None, None] ** 0.9
    return np.broadcast_to(top * (1 - t) + bot * t, (H, W, 3)).copy()


def clouds(photo):
    img = cv2.imread(photo)
    crop = img[0:1030, 100:img.shape[1]]
    crop = cv2.resize(crop, (W, H), interpolation=cv2.INTER_AREA)
    small = cv2.resize(crop, (W // 2, H // 2), interpolation=cv2.INTER_AREA)
    s = cv2.pyrMeanShiftFiltering(small, 10, 20)
    s = cv2.resize(s, (W, H), interpolation=cv2.INTER_CUBIC).astype(np.float32)
    chroma = s[..., 0] - s[..., 2]                      # Himmel: hoch, Wolken: niedrig
    amount = np.clip((38.0 - chroma) / 16.0, 0, 1)      # 0 = Himmel, 1 = Wolke
    amount = cv2.GaussianBlur(amount, (0, 0), 2.0)
    lum = s.mean(2)
    inside = amount > 0.5
    qs = np.percentile(lum[inside], [22, 55, 82])
    pal = np.array([[222, 196, 170],                    # Unterseite (kuehles Blaugrau), BGR
                    [240, 226, 210],                    # Schatten
                    [250, 244, 238],                    # hell
                    [255, 255, 255]], np.float32)       # Licht
    idx = np.digitize(lum, qs)
    flat = pal[idx]
    flat = cv2.medianBlur(flat.astype(np.uint8), 7).astype(np.float32)
    return flat, amount


def tree_band(rng):
    out = np.zeros((H, W, 4), np.float32)

    def layer(base_y, rmin, rmax, col, alpha, haze):
        x = -rmax
        while x < W + rmax:
            r = rng.uniform(rmin, rmax)
            y = base_y - rng.uniform(0, r * 0.45)
            cv2.circle(out, (int(x), int(y)), int(r), (*col, 255), -1, cv2.LINE_AA)
            x += r * rng.uniform(0.9, 1.5)
        return None

    mask_far = np.zeros((H, W), np.uint8)
    mask_near = np.zeros((H, W), np.uint8)
    for mask, base_y, rmin, rmax in ((mask_far, 668, 26, 46), (mask_near, 706, 34, 60)):
        x = -rmax
        while x < W + rmax:
            r = rng.uniform(rmin, rmax)
            y = base_y - rng.uniform(0, r * 0.5)
            cv2.circle(mask, (int(x), int(y)), int(r), 255, -1, cv2.LINE_AA)
            x += r * rng.uniform(0.9, 1.4)
        mask[int(base_y + 40):] = 255
    return mask_far, mask_near


def main(out, photo):
    rng = np.random.RandomState(4)
    sky = sky_gradient()
    flat, amount = clouds(photo)
    a = amount[..., None]
    img = sky * (1 - a) + flat * a
    far, near = tree_band(rng)
    for mask, col in ((far, (150, 160, 120)), (near, (118, 128, 86))):      # BGR: ferne Baeume blaugruen und diesig, nahe dunkler
        m = (cv2.GaussianBlur(mask, (0, 0), 0.8).astype(np.float32) / 255.0)[..., None]
        img = img * (1 - m) + np.array(col, np.float32) * m
    # leichter Dunst nach unten wie beim Berg-Hintergrund
    g = (np.linspace(0, 0.35, H) ** 1.5)[:, None, None] * 0.35
    img = img * (1 - g) + np.array([226, 222, 214], np.float32) * g
    cv2.imwrite(out, np.clip(img, 0, 255).astype(np.uint8))


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
