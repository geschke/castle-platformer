"""Cuts the Gemini stone pig (magenta background) out and writes assets/items/stone_pig_64.png and _32.png.
Usage: python cut_stone_pig.py <gemini_image> <out_dir>    (Pillow + numpy)
The magenta screen is removed with a soft key, the outline edge is recoloured dark brown (no pink fringe),
the figure is scaled with premultiplied alpha and centred with the feet near the bottom."""
import os, sys
import numpy as np
from PIL import Image

OUTLINE = np.array([72, 40, 26], np.float32)


def main(src, out):
    a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    mag = np.array([255, 0, 255], np.float32)
    alpha = np.clip((np.sqrt(((a - mag) ** 2).sum(-1)) - 60) / 80, 0, 1)
    af = np.maximum(alpha, 1e-3)[..., None]
    fg = np.clip((a - (1 - af) * mag) / af, 0, 255)
    fg[(alpha > 0) & (alpha < 0.995)] = OUTLINE
    img = Image.fromarray(np.dstack([fg, alpha * 255]).astype(np.uint8), "RGBA")
    img = img.crop(img.getbbox())
    os.makedirs(out, exist_ok=True)
    for size, width in ((64, 56), (32, 28)):
        h = round(img.height * width / img.width)
        arr = np.asarray(img).astype(np.float32)
        al = arr[..., 3:] / 255
        pm = Image.fromarray(np.dstack([arr[..., :3] * al, arr[..., 3:]]).astype(np.uint8), "RGBA")
        r = np.asarray(pm.resize((width, h), Image.LANCZOS)).astype(np.float32)
        ra = r[..., 3:] / 255
        rgb = np.where(ra > 0.01, r[..., :3] / np.maximum(ra, 1e-3), 0)
        piece = Image.fromarray(np.clip(np.dstack([rgb, r[..., 3:]]), 0, 255).astype(np.uint8), "RGBA")
        canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        canvas.alpha_composite(piece, ((size - width) // 2, size - round(size * 0.07) - h))
        canvas.save(os.path.join(out, f"stone_pig_{size}.png"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
