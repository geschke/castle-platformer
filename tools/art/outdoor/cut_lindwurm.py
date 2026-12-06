"""Cuts the three Lindwurm poses out of the Gemini sheet (magenta background) into assets/outdoor/props/.
Usage: python cut_lindwurm.py <sheet.jpg> <out_dir>      (Pillow, numpy, scipy)
Removes the magenta per pixel (with unmixing at the edges), drops the broken bottom strip (y >= 1100),
splits the three poses, scales them with one common factor (lying pose = 330 px wide at 2x), writes
lindwurm_<lying|coiled|rearing>[_left](.png|_2x.png)."""
import sys, os
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)[:1100]
pink = (a[..., 0] + a[..., 2]) / 2 - a[..., 1]
alpha = 1 - np.clip((pink - 35) / (190 - 35), 0, 1)
M = np.array([255, 0, 255], np.float32)
al = np.maximum(alpha, 1e-3)[..., None]
col = np.clip((a - (1 - al) * M) / al, 0, 255)
col[alpha < 0.02] = 0
full = Image.fromarray(np.dstack([col, alpha * 255]).astype(np.uint8), "RGBA")
lab, n = ndi.label(alpha > 0.5)
sizes = ndi.sum(alpha > 0.5, lab, range(1, n + 1))
objs = ndi.find_objects(lab)
boxes = sorted((o[1].start, o[0].start, o[1].stop, o[0].stop) for o, s in zip(objs, sizes) if s > 5000)
assert len(boxes) == 3, boxes
f = 330 / (boxes[0][2] - boxes[0][0])
rs = lambda im, w, h: im.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
for name, (x0, y0, x1, y1) in zip(("lying", "coiled", "rearing"), boxes):
    c = full.crop((x0 - 6, y0 - 6, x1 + 6, y1 + 6))
    im2 = rs(c, round(c.width * f), round(c.height * f))
    im1 = rs(im2, (im2.width + 1) // 2, (im2.height + 1) // 2)
    for suffix, fn in (("", lambda i: i), ("_left", lambda i: i.transpose(Image.FLIP_LEFT_RIGHT))):
        fn(im2).save(f"{out}/lindwurm_{name}{suffix}_2x.png")
        fn(im1).save(f"{out}/lindwurm_{name}{suffix}.png")
