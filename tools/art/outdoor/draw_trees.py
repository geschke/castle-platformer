"""Painterly trees, bushes, boulder for the outdoor rooms (own drawing in code, MIT).
v2 (21.11.2026): crowns are height fields (hemispheres per leaf clump) lit from the top left and quantised to four muted tones,
leaf texture from noise, edge outline in a darker green (no black). Usage: draw_trees.py out_dir"""
import numpy as np, cv2, sys, os
S = 3                                   # supersampling

def rgb(*c): return np.array(c[::-1], np.float32)          # RGB -> BGR
PAL = {
 'green':  [rgb(34,60,42), rgb(56,96,56), rgb(92,134,70), rgb(134,168,92)],
 'conif':  [rgb(24,48,40), rgb(40,76,58), rgb(62,106,72), rgb(94,138,92)],
 'autumn': [rgb(96,50,28), rgb(164,88,36), rgb(206,134,50), rgb(232,178,88)],
 'bush':   [rgb(30,56,38), rgb(52,92,52), rgb(84,128,64), rgb(122,160,86)],
}
BARK = [rgb(46,32,26), rgb(78,56,40), rgb(110,82,58)]

def noise(shape, sigma, rng):
    n = rng.standard_normal(shape).astype(np.float32)
    n = cv2.GaussianBlur(n, (0, 0), sigma)
    return n / (n.std() + 1e-6)

def hemis(h, cx, cy, rx, ry, lift=0.0):
    H, W = h.shape
    x0, x1 = max(0, int(cx-rx)-1), min(W, int(cx+rx)+2); y0, y1 = max(0, int(cy-ry)-1), min(H, int(cy+ry)+2)
    if x1 <= x0 or y1 <= y0: return
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    d2 = ((xx-cx)/rx)**2 + ((yy-cy)/ry)**2
    v = np.sqrt(np.clip(1-d2, 0, None)) * min(rx, ry) + lift
    v[d2 >= 1] = 0
    h[y0:y1, x0:x1] = np.maximum(h[y0:y1, x0:x1], v)

def shade(h, pal, rng, leaf=0.16, ragged=0.35):
    """Height field -> BGR image + mask."""
    H, W = h.shape
    hs = cv2.GaussianBlur(h, (0, 0), 0.8*S)
    rm = h.max() + 1e-6
    edge_n = noise(h.shape, 1.1*S, rng)
    mask = (h + edge_n*ragged*S*1.6) > 0.9*S
    mask &= h > 0
    gy, gx = np.gradient(hs)
    nz = np.ones_like(hs)/ (S*0.9)
    nrm = np.sqrt(gx**2 + gy**2 + nz**2)
    L = np.array([-0.55, -0.75, 0.55]); L /= np.linalg.norm(L)
    lam = (-gx*L[0] - gy*L[1]*-1*-1 + nz*L[2]) / nrm
    lam = (-gx*(-L[0]) + (-gy)*(-L[1]) + nz*L[2]) / nrm if False else ((gx*L[0] + gy*L[1]) * -1 * -1 + nz*L[2]) / nrm
    # light from top-left: surfaces whose gradient points down-right are lit -> gradient (gx,gy) negative on lit side
    lam = ((-gx)*(-L[0])*-1 + (-gy)*(-L[1])*-1 + nz*L[2]) / nrm
    yy = np.linspace(0, 1, H, dtype=np.float32)[:, None]
    ys = np.nonzero(mask.any(1))[0]
    top, bot = (ys[0], ys[-1]) if len(ys) else (0, H-1)
    vert = np.clip((np.arange(H)[:, None]-top)/max(1, bot-top), 0, 1)
    inten = 0.55 + 0.9*(lam-0.5) + 0.35*(hs/rm - 0.5) - 0.28*vert
    inten += leaf*noise(h.shape, 0.7*S, rng) + 0.07*noise(h.shape, 3.0*S, rng)
    q = np.digitize(inten, [0.30, 0.52, 0.74])
    img = np.zeros((H, W, 3), np.float32)
    for i in range(4): img[q == i] = pal[i]
    # needle/leaf specks in the next lighter tone
    sp = noise(h.shape, 0.6*S, rng) > 1.9
    q2 = np.clip(q+1, 0, 3)
    for i in range(4): img[sp & (q == i)] = pal[q2[sp & (q == i)][0]] if (sp & (q == i)).any() else img[sp & (q == i)]
    return img.astype(np.uint8), mask

def outline_dark(img, mask, pal):
    m = mask.astype(np.uint8)
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (int(1.3*S)*2+1,)*2)
    ring = (cv2.dilate(m, k) - m) > 0
    img = img.copy(); img[ring] = (pal[0]*0.55).astype(np.uint8)
    return img, (cv2.dilate(m, k) > 0)

def composite(parts, W, H):
    """parts: list of (bgr, mask) painted back to front (masks incl. outline)."""
    out = np.zeros((H*S, W*S, 3), np.uint8); a = np.zeros((H*S, W*S), bool)
    for img, m in parts:
        out[m] = img[m]; a |= m
    return out, a

def save(out_base, img, a, W, H):
    rgba = np.dstack([img, a.astype(np.uint8)*255])
    for sc, suf in ((2, '_2x'), (1, '')):
        cv2.imwrite(out_base+suf+'.png', cv2.resize(rgba, (W*sc, H*sc), interpolation=cv2.INTER_AREA))

def trunk_layer(W, H, rng, x, y_bot, y_top, w_bot, w_top, branches=()):
    img = np.zeros((H*S, W*S, 3), np.uint8); m = np.zeros((H*S, W*S), np.uint8)
    P = lambda p: np.round(np.array(p, float)*S).astype(np.int32)
    flare = w_bot*1.25
    pts = [(x-flare/2, y_bot), (x-w_bot/2, y_bot-6), (x-w_top/2, y_top), (x+w_top/2, y_top), (x+w_bot/2, y_bot-6), (x+flare/2, y_bot)]
    cv2.fillPoly(m, [P(pts)], 1)
    for (x0, y0, x1, y1, w) in branches:
        cv2.line(m, tuple(P((x0, y0))), tuple(P((x1, y1))), 1, max(1, int(w*S)), cv2.LINE_AA)
    # two-tone bark (lit left, shaded right) + a few dark furrows
    xs = np.arange(W*S)[None, :].astype(np.float32)
    cxs = x*S
    lit = ((xs - cxs) / (w_bot*S/2)) < -0.15
    base = np.where(lit[..., None], BARK[2], BARK[1]).astype(np.float32)
    base = np.broadcast_to(base, (H*S, W*S, 3)).copy()
    shade_r = ((xs - cxs) / (w_bot*S/2)) > 0.35
    base[np.broadcast_to(shade_r, (H*S, W*S))] = BARK[0]
    fur = noise((H*S, W*S), 1.2*S, rng)
    fur_m = (np.abs(fur) < 0.08) & (np.arange(W*S)[None, :] % 3 == 0)
    base[fur_m] *= 0.7
    img[m > 0] = base.astype(np.uint8)[m > 0]
    return outline_dark(img, m > 0, [BARK[0]*1.0]*4)

def crown(W, H, clumps, pal, rng, leaf=0.16, ragged=0.35):
    h = np.zeros((H*S, W*S), np.float32)
    for (cx, cy, rx, ry, lift) in clumps: hemis(h, cx*S, cy*S, rx*S, ry*S, lift*S)
    img, mask = shade(h, pal, rng, leaf, ragged)
    return outline_dark(img, mask, pal)

def broadleaf(out, autumn=False, seed=3):
    W, H = 190, 230; rng = np.random.default_rng(seed); pal = PAL['autumn' if autumn else 'green']
    cx = W/2
    parts = [trunk_layer(W, H, rng, cx, H-3, 118, 22, 11, [(cx, 142, cx-40, 100, 7), (cx, 136, cx+42, 96, 7), (cx, 122, cx+2, 80, 8)])]
    clumps = []
    for (dx, dy, r) in ((-42, 8, 34), (40, 6, 36), (0, -22, 38), (-18, 28, 30), (24, 30, 30)):   # big lobes = silhouette and large shadow areas
        clumps.append((cx+dx, 92+dy, r, r*0.85, 0))
    for _ in range(170):                                   # small leaf clusters on the lobes = fine structure
        a = rng.uniform(0, 2*np.pi); rr = rng.uniform(0, 1)**0.5
        x = cx + np.cos(a)*rr*72; y = 88 + np.sin(a)*rr*54
        r = rng.uniform(6.5, 11); clumps.append((x, y, r, r*0.85, rng.uniform(8, 26)*(1-rr*0.5)))
    for _ in range(26):                                    # ragged rim
        a = rng.uniform(0, 2*np.pi); x = cx + np.cos(a)*70; y = 88 + np.sin(a)*52
        r = rng.uniform(5, 8); clumps.append((x, y, r, r*0.85, 0))
    parts.append(crown(W, H, clumps, pal, rng, leaf=0.13, ragged=0.25))
    img, a = composite(parts, W, H); save(out, img, a, W, H)

def thuja(out, seed=1):
    W, H = 120, 210; rng = np.random.default_rng(seed); pal = PAL['conif']
    parts = [trunk_layer(W, H, rng, W/2, H-3, H-26, 12, 9)]
    clumps = []
    for yy in np.arange(H-22, 12, -4.2):
        t = (H-22-yy)/(H-34)
        half = (38*np.sin(np.pi*min(1, 0.25+0.75*(1-t))*0.5)**0.7)*(1-t*0.6)+5
        n = max(2, int(half/3.6))
        for i in range(n+1):
            x = W/2 + (-half + 2*half*i/n) + rng.uniform(-1.5, 1.5)
            rr = rng.uniform(4.5, 7)
            clumps.append((x, yy+rng.uniform(-1.5, 1.5), rr*0.8, rr*1.5, rng.uniform(1, 7)))
    parts.append(crown(W, H, clumps, pal, rng, leaf=0.14, ragged=0.22))
    img, a = composite(parts, W, H); save(out, img, a, W, H)

def spruce(out, seed=2):
    W, H = 120, 220; rng = np.random.default_rng(seed); pal = PAL['conif']
    parts = [trunk_layer(W, H, rng, W/2, H-3, H-30, 11, 8)]
    clumps = []
    tiers = 12
    for k in range(tiers):
        t = k/(tiers-1); yb = H-30 - t*(H-70); half = 50*(1-t)**0.95 + 7
        n = max(3, int(half/3.8))
        for i in range(n+1):
            u = -1 + 2*i/n; x = W/2 + u*half + rng.uniform(-1.5, 1.5)
            droop = 9*abs(u)**1.3
            clumps.append((x, yb + droop*0.8 + rng.uniform(-1.5, 1.5), 4.2+2*(1-t), 6+3*(1-t) + droop*0.55, rng.uniform(1, 6)))
    clumps.append((W/2, 24, 5, 20, 3))
    parts.append(crown(W, H, clumps, pal, rng, leaf=0.14, ragged=0.22))
    img, a = composite(parts, W, H); save(out, img, a, W, H)

def bush(out, seed=4):
    W, H = 96, 76; rng = np.random.default_rng(seed); pal = PAL['bush']
    clumps = [(W/2-14, H-30, 22, 18, 0), (W/2+16, H-30, 22, 18, 0), (W/2, H-40, 24, 20, 0)]
    for _ in range(46):
        a = rng.uniform(np.pi, 2*np.pi) if rng.uniform() < 0.3 else rng.uniform(0, 2*np.pi)
        rr = rng.uniform(0, 1)**0.5; x = W/2 + np.cos(a)*rr*34; y = H-32 + np.sin(a)*rr*22
        r = rng.uniform(5.5, 9); clumps.append((x, min(y, H-14), r, r*0.85, rng.uniform(4, 14)))
    img, m = crown(W, H, clumps, pal, rng, leaf=0.13, ragged=0.22)
    save(out, *composite([(img, m)], W, H), W, H)

def boulder(out, seed=5):
    W, H = 110, 64; rng = np.random.default_rng(seed)
    h = np.zeros((H*S, W*S), np.float32)
    for (cx, cy, rx, ry, lift) in ((34, 38, 30, 24, 4), (70, 40, 34, 22, 3), (54, 30, 28, 20, 6)):
        hemis(h, cx*S, cy*S, rx*S, ry*S, lift*S)
    h[int(52*S):, :] = 0
    # faceted look: blocky gradient from coarse noise
    pal = [rgb(46,44,52), rgb(78,72,76), rgb(112,104,100), rgb(150,142,130)]
    img, mask = shade(h*1.0, pal, rng, leaf=0.12, ragged=0.15)
    lich = noise(h.shape, 2.0*S, rng) > 1.45
    img[lich & mask] = rgb(172,184,160).astype(np.uint8)
    img, m = outline_dark(img, mask, pal)
    save(out, *composite([(img, m)], W, H), W, H)

if __name__ == '__main__':
    d = sys.argv[1]; os.makedirs(d, exist_ok=True)
    thuja(d+'/thuja'); spruce(d+'/spruce'); broadleaf(d+'/plane'); broadleaf(d+'/plane_autumn', True)
    bush(d+'/bush'); boulder(d+'/boulder')
