"""Draws the posthorn item sprite (own design: a plain brass coiled horn, no postal logo).

Proportions follow a stone statue of a postillion (own photo): flared bell on the left, one coil, a long leg
that crosses over the coil to the mouthpiece on the right.

Usage: python draw_posthorn.py OUT_DIR   ->  posthorn_256.png, posthorn_64.png, posthorn_32.png (transparent PNGs)
Requires: numpy, opencv-python.
"""
import os
import sys

import cv2
import numpy as np

S = 1600           # supersampled canvas width, scaled down at the end
TUBE = 0.22        # tube radius, in units of the coil radius
BELL_LEN, BELL_GROW = 1.25, 0.52


def bezier(p0, p1, p2, n=60):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2 = (np.array(p, float) for p in (p0, p1, p2))
    return (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t ** 2 * p2


def centre_line():
    """Bell opening -> coil -> mouthpiece, in screen units (y down). Returns points and where the leg starts.

    One smooth spiral: the bell is the straight, flaring continuation of the outer end of the coil (no bends),
    the inner end of the coil runs on as the leg to the mouthpiece and crosses the outer turn on the way.
    """
    a0 = np.pi / 2 + 0.49
    ang = np.linspace(a0, np.pi / 2 - 2 * np.pi, 260)              # counter-clockwise on screen, one full turn
    rad = np.linspace(0.86, 0.44, len(ang))
    coil = np.stack([rad * np.cos(ang), rad * np.sin(ang)], 1)
    back = coil[0] - coil[3]
    back /= np.hypot(*back)
    lead = np.stack([coil[0] + back * d for d in np.linspace(2.1, 0.0, 50, endpoint=False)])
    leg = bezier(coil[-1], (1.0, coil[-1][1] + 0.05), (2.0, -0.05), 70)
    pts = np.vstack([lead, coil, leg])
    return pts, len(lead) + len(coil) - 1


def resample(pts, step=0.01):
    seg = np.hypot(*np.diff(pts, axis=0).T)
    dist = np.concatenate([[0], np.cumsum(seg)])
    t = np.arange(0, dist[-1], step)
    return np.stack([np.interp(t, dist, pts[:, 0]), np.interp(t, dist, pts[:, 1])], 1), t, dist, seg


def render():
    raw, split = centre_line()
    pts, t, dist, _ = resample(raw)
    n_split = int(np.searchsorted(t, dist[split]))
    radii = np.full(len(pts), TUBE)
    radii[n_split:] = np.linspace(TUBE, 0.15, len(pts) - n_split)
    radii += BELL_GROW * np.clip(1 - t / BELL_LEN, 0, 1) ** 1.7                  # flared bell at the start

    x0, x1 = (pts[:, 0] - radii).min(), (pts[:, 0] + radii).max()
    y0, y1 = (pts[:, 1] - radii).min(), (pts[:, 1] + radii).max()
    k = S * 0.94 / (x1 - x0)
    W, H = S, int(S * 0.7)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2

    def px(p):
        return np.array([W / 2 + (p[0] - cx) * k, H / 2 + (p[1] - cy) * k])

    tang = np.gradient(pts, axis=0)
    tang /= np.maximum(np.hypot(tang[:, 0], tang[:, 1])[:, None], 1e-9)
    nrm = np.stack([-tang[:, 1], tang[:, 0]], 1)

    def mask(lo, hi, grow=0.0, shrink=0.0, off=(0.0, 0.0), skip_start=0):
        m = np.zeros((H, W), np.uint8)
        for i in range(max(lo, skip_start), hi - 1):
            quad = []
            for j, sgn in ((i, 1), (i + 1, 1), (i + 1, -1), (i, -1)):
                r = radii[j] * (1 - shrink) + grow
                quad.append(px(pts[j] + nrm[j] * sgn * r + np.array(off)))
            cv2.fillConvexPoly(m, np.round(np.array(quad)).astype(np.int32), 255)
        return m

    img = np.zeros((H, W, 4), np.float32)

    def paint(m, col):
        a = (m.astype(np.float32) / 255.0)[..., None]
        img[..., :3] = img[..., :3] * (1 - a) + np.array(col, np.float32) * a
        img[..., 3:] = np.maximum(img[..., 3:], a * 255)

    outline, deep, brass, light = (28, 62, 105), (35, 115, 175), (50, 155, 220), (135, 220, 252)
    o = 0.045
    n = len(pts)
    # part A: bell, lead and coil; part B: the leg, painted on top so that it crosses over the coil
    for lo, hi in ((0, n_split + 40), (n_split - 40, n)):
        paint(mask(lo, hi, grow=o, skip_start=lo + (38 if lo else 0)), outline)
        paint(mask(lo, hi), deep)
        paint(mask(lo, hi, shrink=0.30, off=(-0.012, -0.012)), brass)
        paint(mask(lo, hi, shrink=0.68, off=(-0.035, -0.04)), light)

    # bell opening: an ellipse seen at an angle, perpendicular to the bell axis
    b = px(pts[0])
    axis = pts[0] - pts[14]
    angle = np.degrees(np.arctan2(axis[1], axis[0]))
    br = radii[0] * k
    m = np.zeros((H, W), np.uint8)
    cv2.ellipse(m, (int(b[0]), int(b[1])), (int(br * 0.17), int(br * 0.98)), angle, 0, 360, 255, -1)
    paint(m, outline)
    m[:] = 0
    cv2.ellipse(m, (int(b[0]), int(b[1])), (int(br * 0.12), int(br * 0.80)), angle, 0, 360, 255, -1)
    paint(m, (28, 50, 85))
    m[:] = 0
    cv2.ellipse(m, (int(b[0] - 0.02 * k), int(b[1])), (int(br * 0.08), int(br * 0.58)), angle, 0, 360, 255, -1)
    paint(m, (14, 22, 40))

    # mouthpiece cup
    mp = px(pts[-1])
    for rr, col in ((0.24, outline), (0.18, brass), (0.085, (14, 22, 40))):
        m[:] = 0
        cv2.circle(m, (int(mp[0]), int(mp[1])), int(rr * k), 255, -1)
        paint(m, col)
    return cv2.GaussianBlur(img, (0, 0), 1.2)


def to_square(img, size):
    h, w = img.shape[:2]
    small = cv2.resize(img, (size, max(1, int(h * size / w))), interpolation=cv2.INTER_AREA)
    out = np.zeros((size, size, 4), np.float32)
    y0 = (size - small.shape[0]) // 2
    out[y0:y0 + small.shape[0]] = small
    return np.clip(out, 0, 255).astype(np.uint8)


def main(out_dir):
    img = render()
    os.makedirs(out_dir, exist_ok=True)
    for size in (256, 64, 32):
        cv2.imwrite(os.path.join(out_dir, f'posthorn_{size}.png'), to_square(img, size))


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1])
