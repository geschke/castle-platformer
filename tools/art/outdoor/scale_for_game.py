"""Seamless outdoor textures at game scale (2/3 of the drawn size).

The outdoor graphics were drawn for Arnold = 96 px, in the game he is 64 px. To keep the stone size
of the approved preview, the tile textures are shrunk to 2/3: the texture is laid out 3 x 3 and that
block is resized to exactly 2/3, so the result (1280 x 896 for 640 x 448) is seamless again.

    python tools/art/outdoor/scale_for_game.py assets/outdoor
writes stone_out_game.png and cobble_game.png next to the originals (which stay unchanged).
"""
import sys
import cv2
import numpy as np

out = sys.argv[1] if len(sys.argv) > 1 else 'assets/outdoor'
for name in ('stone_out', 'cobble'):
    img = cv2.imread(f'{out}/{name}.png', cv2.IMREAD_UNCHANGED)
    h, w = img.shape[:2]
    big = np.tile(img, (3, 3, 1))
    small = cv2.resize(big, (w * 2, h * 2), interpolation=cv2.INTER_AREA)
    cv2.imwrite(f'{out}/{name}_game.png', small)
    print(f'{name}_game.png {small.shape[1]}x{small.shape[0]}')
