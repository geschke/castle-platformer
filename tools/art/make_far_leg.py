"""Far leg = near leg shifted to the far hip and a bit darker (12.12.2026+, Ralf: old far leg looked like a wooden leg on light backgrounds).
Usage: python make_far_leg.py CHARACTERS_DIR OUT_DIR   (CHARACTERS_DIR has parts/ and armor/parts/)"""
import os, sys
import cv2
import numpy as np
DX, DARK = 90, 0.82   # hip pivots: near (290,925), far (380,925)
src, out = sys.argv[1:3]
for sub, o in (('parts', ''), ('armor/parts', 'armor')):
    near = cv2.imread(os.path.join(src, sub, 'arnold_leg_near.png'), cv2.IMREAD_UNCHANGED)
    new = np.zeros_like(near)
    new[:, DX:] = near[:, :near.shape[1] - DX]
    new[..., :3] = (new[..., :3] * DARK).astype(np.uint8)
    d = os.path.join(out, o); os.makedirs(d, exist_ok=True)
    cv2.imwrite(os.path.join(d, 'arnold_leg_far.png'), new)
