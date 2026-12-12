"""Invented, simple interior textures for the school (seamless 640x448, light/mid/dark).
Usage: python make_interior_textures.py OUT_DIR   (numpy + opencv only; grain added to match the photo textures)"""
import sys, os
import cv2
import numpy as np

W, H = 640, 448
rng = np.random.default_rng(5)


def noise(scale, amp, shape=(H, W)):
    """seamless value noise: small random field upscaled with wrap"""
    sh, sw = max(2, int(shape[0] / scale)), max(2, int(shape[1] / scale))
    n = rng.normal(0, 1, (sh, sw)).astype(np.float32)
    big = np.tile(n, (3, 3))
    big = cv2.resize(big, (sw * 3 * int(scale), sh * 3 * int(scale)), interpolation=cv2.INTER_CUBIC)
    oy, ox = sh * int(scale), sw * int(scale)
    out = big[oy:oy + oy, ox:ox + ox]
    out = cv2.resize(out, (shape[1], shape[0]), interpolation=cv2.INTER_CUBIC)
    return out * amp


def grain(amp=6):
    return rng.normal(0, amp, (H, W)).astype(np.float32)


def rgb(base, lum):
    b = np.array(base, np.float32)[::-1]  # base given as RGB -> BGR
    return np.clip(b[None, None, :] + lum[..., None], 0, 255)


def plaster():
    lum = noise(40, 5) + noise(8, 3) + grain(5)
    img = rgb((214, 208, 190), lum)
    # a few specks and fine hairline cracks
    for _ in range(260):
        x, y = rng.integers(0, W), rng.integers(0, H)
        cv2.circle(img, (int(x), int(y)), int(rng.integers(0, 2)), (150, 150, 150), -1)
    return img


def linoleum():
    lum = noise(30, 5) + grain(7)
    img = rgb((122, 134, 112), lum)
    for _ in range(2600):  # flecks
        x, y = int(rng.integers(0, W)), int(rng.integers(0, H))
        c = [(70, 80, 66), (170, 176, 150), (100, 112, 92)][rng.integers(0, 3)]
        cv2.line(img, (x, y), (x + int(rng.integers(-3, 4)), y + int(rng.integers(-2, 3))), c[::-1], 1)
    for _ in range(14):  # scuffs
        x, y = int(rng.integers(0, W)), int(rng.integers(0, H))
        cv2.line(img, (x, y), (x + int(rng.integers(20, 70)), y + int(rng.integers(-6, 7))), (95, 105, 88), 1)
    return img


def wc_tiles():
    lum = noise(60, 4) + grain(4)
    img = rgb((196, 214, 216), lum)
    tw, th = 32, 32
    for x in range(0, W, tw):
        cv2.line(img, (x, 0), (x, H), (128, 138, 138), 1)
    for y in range(0, H, th):
        cv2.line(img, (0, y), (W, y), (128, 138, 138), 1)
    for _ in range(40):  # darker single tiles
        x, y = int(rng.integers(0, W // tw)) * tw, int(rng.integers(0, H // th)) * th
        img[y + 1:y + th, x + 1:x + tw] *= 0.94
    return img


def ceiling():
    lum = noise(12, 3) + grain(8)
    img = rgb((226, 224, 214), lum)
    for x in range(0, W, 80):
        cv2.line(img, (x, 0), (x, H), (150, 148, 140), 1)
    for y in range(0, H, 56):
        cv2.line(img, (0, y), (W, y), (150, 148, 140), 1)
    for _ in range(900):  # perforation holes
        x, y = int(rng.integers(0, W)), int(rng.integers(0, H))
        cv2.circle(img, (x, y), 0, (150, 148, 140), -1)
    return img


def blackboard():
    lum = noise(50, 4) + grain(4)
    img = rgb((52, 70, 62), lum)
    for _ in range(40):  # chalk smears
        x, y = int(rng.integers(0, W)), int(rng.integers(0, H))
        ov = img.copy()
        cv2.ellipse(ov, (x, y), (int(rng.integers(20, 90)), int(rng.integers(6, 20))), float(rng.integers(0, 180)), 0, 360, (150, 160, 154), -1)
        img = cv2.addWeighted(ov, 0.07, img, 0.93, 0)
    return img


def wood():
    lum = grain(3)
    img = rgb((150, 112, 72), lum)
    n = noise(6, 1)  # grain lines along x
    rows = noise(5, 14, (H, 1)).repeat(W, axis=1) + noise(3, 5, (H, 1)).repeat(W, axis=1)
    img = rgb((150, 112, 72), rows + noise(30, 5) + grain(3))
    for y in range(0, H, 56):
        cv2.line(img, (0, y), (W, y), (70, 50, 32)[::-1], 1)
    return img


TONES = {'light': (1.0, (1, 1, 1)), 'mid': (0.78, (0.98, 0.99, 1.0)), 'dark': (0.58, (1.0, 0.99, 0.96))}

if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name, fn in dict(plaster=plaster, linoleum=linoleum, wc_tiles=wc_tiles, ceiling=ceiling, blackboard=blackboard, wood=wood).items():
        base = fn()
        for t, (g, tint) in TONES.items():
            x = np.clip(base * g * np.array(tint, np.float32)[None, None, ::-1][..., ::-1], 0, 255).astype(np.uint8)
            cv2.imwrite(os.path.join(out, f'school_{name}_{t}.png'), x)
        print(name)
