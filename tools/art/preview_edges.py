"""Renders a test scene of the edge look for the three stone tones.

Usage: python preview_edges.py OUT_DIR [SPRITE_BGRA.png]
Reads the textures from assets/tiles/src/stone_{light,mid,dark}.png.
"""
import os
import sys

import cv2

import edge_render

SRC = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'tiles', 'src')

if len(sys.argv) < 2:
    sys.exit(__doc__)
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
if len(sys.argv) > 2:
    edge_render.arn = cv2.imread(sys.argv[2], cv2.IMREAD_UNCHANGED)
for tone in ('light', 'mid', 'dark'):
    tex = cv2.imread(os.path.join(SRC, f'stone_{tone}.png'))
    edge_render.render(tex, os.path.join(out, f'scene_{tone}.png'), seed=5, amp=5.5, amp_top=3.0, base=1.0)
