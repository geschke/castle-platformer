"""Cuts the Gemini cow sheet (2 x 2 variants on flat green) into transparent game sprites.
Usage: cut_cow.py SHEET.jpg OUT_DIR [native_width]  ->  cow_0..3.png and cow_<n>_2x.png (bottom centre = anchor).
Order in the sheet: top-left base, bottom-left mid-chew, top-right ear flick, bottom-right tail swing."""
import sys, os
import cv2
import numpy as np

def key(bgr):
    b, g, r = [bgr[..., i].astype(np.float32) for i in range(3)]
    spill = g - np.maximum(r, b)
    alpha = np.clip(1.0 - (spill - 25) / 70.0, 0, 1)          # green background -> 0, cow -> 1
    alpha[spill < 25] = 1.0
    g2 = np.minimum(g, np.maximum(r, b) + 6)                  # despill: no green fringe
    out = np.dstack([b, g2, r])
    return out, alpha

def main(sheet, out, native_w=170):
    os.makedirs(out, exist_ok=True)
    im = cv2.imread(sheet); H, W = im.shape[:2]
    col, alp = key(im)
    solid = (alp > 0.5).astype(np.uint8)
    grp = cv2.dilate(solid, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (31, 31)))
    n, lab, st, cen = cv2.connectedComponentsWithStats(grp)
    big = sorted(range(1, n), key=lambda k: -st[k, cv2.CC_STAT_AREA])[:4]
    assert len(big) == 4, 'expected 4 cows'
    order = {}
    for k in big:                                                    # frame by position: TL, BL, TR, BR
        cx, cy = cen[k]; order[(0 if cx < W / 2 else 2) + (0 if cy < H / 2 else 1)] = k
    cw, ch = W // 2, H // 2
    cut = {}
    for i in range(4):
        k = order[i]
        x0, y0, w0, h0 = st[k, 0], st[k, 1], st[k, 2], st[k, 3]
        mx, my = (cw - w0) // 2, (ch - h0) // 2                   # centre every cow on an equal canvas
        c = np.zeros((ch, cw, 3), np.float32); a = np.zeros((ch, cw), np.float32)
        sel = (lab[y0:y0 + h0, x0:x0 + w0] == k)
        c[my:my + h0, mx:mx + w0] = col[y0:y0 + h0, x0:x0 + w0]
        a[my:my + h0, mx:mx + w0] = np.where(sel, alp[y0:y0 + h0, x0:x0 + w0], 0)
        cut[i] = (c, a)
    # align frames 1..3 to frame 0 on the lying body (phase correlation on the alpha masks)
    ref = cut[0][1]
    shifts = {0: (0.0, 0.0)}
    for i in (1, 2, 3):
        (dx, dy), _ = cv2.phaseCorrelate(np.float32(ref > 0.5), np.float32(cut[i][1] > 0.5))
        shifts[i] = (dx, dy)
    frames = {}
    for i in range(4):
        c, a = cut[i]; dx, dy = shifts[i]
        M = np.float32([[1, 0, -dx], [0, 1, -dy]])
        c = cv2.warpAffine(c, M, (c.shape[1], c.shape[0]), flags=cv2.INTER_CUBIC, borderValue=(0, 0, 0))
        a = cv2.warpAffine(a, M, (a.shape[1], a.shape[0]), flags=cv2.INTER_CUBIC, borderValue=0)
        frames[i] = np.dstack([np.clip(c, 0, 255), np.clip(a, 0, 1) * 255]).astype(np.float32)
    # common crop box over all frames (same canvas, so the anchor stays put)
    union = np.zeros(frames[0].shape[:2], bool)
    for f in frames.values(): union |= f[..., 3] > 8
    ys, xs = np.where(union); x0, x1, y0, y1 = xs.min() - 2, xs.max() + 3, ys.min() - 2, ys.max() + 3
    ow, oh = x1 - x0, y1 - y0
    h = int(round(native_w * oh / ow))
    for i in range(4):
        f = frames[i][y0:y1, x0:x1].copy()
        a = f[..., 3:] / 255.0
        f[..., :3] = f[..., :3] * a                                   # premultiply before resizing, no dark/green halos
        for sc, suf in ((2, '_2x'), (1, '')):
            r = cv2.resize(f, (native_w * sc, h * sc), interpolation=cv2.INTER_AREA)
            al = r[..., 3:] / 255.0
            rgb = np.where(al > 1e-3, r[..., :3] / np.maximum(al, 1e-3), 0)
            cv2.imwrite(os.path.join(out, f'cow_{i}{suf}.png'), np.clip(np.dstack([rgb, r[..., 3:]]), 0, 255).astype(np.uint8))
    print('size', native_w, h, 'shifts', shifts)

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 170)
