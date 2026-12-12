"""Nachbearbeitung school_brick (12.12.2026): dunkle Flecken/Zweige wegmalen, aufhellen, Mid/Dark aus Light ableiten (0.78 / 0.58).
Aufruf: python clean_brick.py IN_DIR OUT_DIR  (IN_DIR/school_brick_light.png vom make_school_textures.py)"""
import os, sys
import cv2
import numpy as np

H, W = 448, 640

def clean(img):
    big = np.tile(img, (3, 3, 1))
    g = cv2.cvtColor(big, cv2.COLOR_BGR2GRAY).astype(np.float32)
    loc = cv2.GaussianBlur(g, (0, 0), 7)
    m = (g < 0.84 * loc).astype(np.uint8) * 255
    m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    big = cv2.inpaint(big, m, 4, cv2.INPAINT_TELEA)
    return big[H:2 * H, W:2 * W], int((m[H:2*H, W:2*W] > 0).sum())

def lift(img):
    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV).astype(np.float32)
    hsv[..., 1] = np.clip(hsv[..., 1] * 1.7, 0, 255)
    hsv[..., 2] = np.clip(hsv[..., 2] * 1.3, 0, 255)
    return cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2BGR)

if __name__ == '__main__':
    if len(sys.argv) < 3: sys.exit(__doc__)
    ind, outd = sys.argv[1:3]; os.makedirs(outd, exist_ok=True)
    img, n = clean(cv2.imread(os.path.join(ind, 'school_brick_light.png')))
    print('masked px', n)
    img = lift(img)
    for tn, f in (('light', 1.0), ('mid', 0.78), ('dark', 0.58)):
        cv2.imwrite(os.path.join(outd, f'school_brick_{tn}.png'), np.clip(img.astype(np.float32) * f, 0, 255).astype(np.uint8))
