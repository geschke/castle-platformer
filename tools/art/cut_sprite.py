"""Cuts a Gemini item sprite (flat magenta background) out and writes <name>_64.png and <name>_32.png.
Usage: python cut_sprite.py <gemini_image> <out_dir> <name> [outline_r,g,b] [width64]    (Pillow + numpy)
The key colour is read from the picture corners, removed with a soft key, the outline edge is recoloured to the outline colour
(no pink fringe; default dark brown, pass a dark green for green things), the figure is scaled with premultiplied alpha and
centred with its feet near the bottom. width64 = figure width on the 64 px canvas (default 56; the 32 px one gets half)."""
import os, sys
import numpy as np
from PIL import Image


def main(src, out, name, outline=(72, 40, 26), width=56):
    a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    corners = np.concatenate([a[:20, :20].reshape(-1, 3), a[:20, -20:].reshape(-1, 3),
                              a[-20:, :20].reshape(-1, 3), a[-20:, -20:].reshape(-1, 3)])
    key = np.median(corners, axis=0)
    alpha = np.clip((np.sqrt(((a - key) ** 2).sum(-1)) - 60) / 80, 0, 1)
    af = np.maximum(alpha, 1e-3)[..., None]
    fg = np.clip((a - (1 - af) * key) / af, 0, 255)
    # the outer band of the outline (where the key colour still tints the pixels) gets the outline colour
    from PIL import ImageFilter
    solid = Image.fromarray(((alpha > 0.5) * 255).astype(np.uint8), "L")
    inner = np.asarray(solid.filter(ImageFilter.MinFilter(2 * max(2, round(a.shape[1] * 0.004)) + 1))) > 0
    band = (alpha > 0) & ~inner
    fg[band] = np.array(outline, np.float32)
    alpha = np.where(band & (alpha > 0.5), 1.0, alpha)
    img = Image.fromarray(np.dstack([fg, alpha * 255]).astype(np.uint8), "RGBA")
    img = img.crop(img.getbbox())
    os.makedirs(out, exist_ok=True)
    for size, w in ((64, width), (32, width // 2)):
        h = round(img.height * w / img.width)
        arr = np.asarray(img).astype(np.float32)
        al = arr[..., 3:] / 255
        pm = Image.fromarray(np.dstack([arr[..., :3] * al, arr[..., 3:]]).astype(np.uint8), "RGBA")
        r = np.asarray(pm.resize((w, h), Image.LANCZOS)).astype(np.float32)
        ra = r[..., 3:] / 255
        rgb = np.where(ra > 0.01, r[..., :3] / np.maximum(ra, 1e-3), 0)
        piece = Image.fromarray(np.clip(np.dstack([rgb, r[..., 3:]]), 0, 255).astype(np.uint8), "RGBA")
        canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        canvas.alpha_composite(piece, ((size - w) // 2, size - round(size * 0.07) - h))
        canvas.save(os.path.join(out, f"{name}_{size}.png"))


if __name__ == "__main__":
    col = tuple(int(v) for v in sys.argv[4].split(",")) if len(sys.argv) > 4 else (72, 40, 26)
    main(sys.argv[1], sys.argv[2], sys.argv[3], col, int(sys.argv[5]) if len(sys.argv) > 5 else 56)
