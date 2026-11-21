"""Painterly trees/bushes/boulders for the courtyard (own drawing, MIT). Clump based foliage, light from top left."""
import numpy as np, cv2, sys, os
S = 4  # supersample

def blob(rng, cx, cy, r, n=22, rough=0.16):
    a = np.linspace(0, 2*np.pi, n, endpoint=False)
    rr = r * (1 + rng.uniform(-rough, rough, n))
    return np.stack([cx + np.cos(a)*rr, cy + np.sin(a)*rr*0.9], 1)

def fill(img, pts, col):
    cv2.fillPoly(img, [np.round(pts*S).astype(np.int32)], col, cv2.LINE_AA, 0)

def clump(img, rng, cx, cy, r, pal):
    dark, mid, light, hi = pal
    fill(img, blob(rng, cx, cy, r), dark)
    fill(img, blob(rng, cx-r*0.12, cy-r*0.16, r*0.82), mid)
    fill(img, blob(rng, cx-r*0.24, cy-r*0.32, r*0.52), light)
    if r > 9: fill(img, blob(rng, cx-r*0.32, cy-r*0.42, r*0.24), hi)

def speckle(img, rng, mask, pal, n):
    ys, xs = np.nonzero(mask[::S, ::S])
    for _ in range(n):
        i = rng.integers(len(ys)); x, y = xs[i], ys[i]
        c = pal[rng.integers(0, 4)]
        cv2.circle(img, (x*S, y*S), int(rng.integers(1, 3)*S*0.5), c, -1, cv2.LINE_AA)

def finish(img, mask, outline):
    m = mask.astype(np.uint8)
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (int(1.6*S)*2+1,)*2)
    edge = cv2.dilate(m, k) - m
    img[edge > 0] = outline
    a = cv2.dilate(m, k)
    return img, a

def trunk(img, mask_all, rng, x, y0, y1, w0, w1, col, dark, lean=0):
    pts = np.array([[x-w0/2, y0], [x+w0/2, y0], [x+w1/2+lean, y1], [x-w1/2+lean, y1]], float)
    fill(img, pts, col)
    fill(img, np.array([[x+w0*0.1, y0], [x+w0/2, y0], [x+w1/2+lean, y1], [x+w1*0.1+lean, y1]], float), dark)
    for _ in range(int((y0-y1)/6)):
        t = rng.random(); yy = y0 - t*(y0-y1)
        xx = x + lean*t + rng.uniform(-w0*0.3, w0*0.3)
        cv2.line(img, (int(xx*S), int(yy*S)), (int(xx*S), int((yy-rng.uniform(3, 8))*S)), dark, S//2, cv2.LINE_AA)

def render(W, H, draw):
    img = np.zeros((H*S, W*S, 3), np.uint8); mask = np.zeros((H*S, W*S), np.uint8)
    draw(img, mask)
    return img, mask

def to_rgba(img, mask, outline, out, W, H):
    img, a = finish(img, mask, outline)
    a = np.maximum(a, 0)
    rgba = np.dstack([img, (a*255)]).astype(np.uint8)
    # outline pixels get alpha too
    for sc, suf in ((2, '_2x'), (1, '')):
        r = cv2.resize(rgba, (W*sc, H*sc), interpolation=cv2.INTER_AREA)
        cv2.imwrite(out + suf + '.png', r)

PAL = {  # BGR: dark, mid, light, highlight
 'green':  [(40,70,28), (58,112,45), (80,150,62), (110,180,88)],
 'conif':  [(38,62,26), (52,92,40), (66,118,52), (88,140,66)],
 'autumn': [(30,70,130), (40,115,195), (60,155,225), (95,190,240)],
 'bush':   [(34,60,24), (50,100,40), (72,138,56), (100,165,80)],
}
BARK = ((50,70,100), (30,42,66)); OUT = (22, 38, 20)

def thuja(out, seed=1):
    W, H = 130, 210; rng = np.random.default_rng(seed); pal = PAL['conif']
    def draw(img, mask):
        trunk(img, mask, rng, W/2, H-6, H-40, 14, 10, BARK[0], BARK[1])
        rows = []
        for yy in np.arange(H-18, 14, -9):
            t = (H-18-yy)/(H-30)              # 0 bottom ... 1 top
            half = 40*np.sin(np.pi*(0.18+0.82*(1-t))**0.9*0.55)**0.8*(1-t*0.7)+8
            rows.append((yy, half))
        for yy, half in rows:
            n = max(1, int(half/7))
            for i in range(n+1):
                x = W/2 + (-half + 2*half*i/max(n,1)) + rng.uniform(-3, 3)
                clump(img, rng, x, yy+rng.uniform(-3, 3), rng.uniform(10, 15)*(0.75+0.35*(1-(yy/H))), pal)
        mask[:] = (img.sum(2) > 0)
        speckle(img, rng, mask, pal, 320)
    img, mask = render(W, H, draw); mask = (img.sum(2) > 0).astype(np.uint8)
    to_rgba(img, mask, OUT, out, W, H)

def spruce(out, seed=2):
    W, H = 120, 220; rng = np.random.default_rng(seed); pal = PAL['conif']
    def draw(img, mask):
        trunk(img, mask, rng, W/2, H-4, H-30, 12, 9, BARK[0], BARK[1])
        tiers = 9
        for k in range(tiers):
            t = k/(tiers-1)
            yb = H-26 - t*(H-60); half = 50*(1-t)**0.9 + 8; h = 34 - 12*t
            for lay, col in ((0, pal[0]), (1, pal[1]), (2, pal[2])):
                sh = lay*2.2
                pts = [(W/2, yb-h+sh)]
                steps = 7
                for i in range(steps+1):
                    x = W/2 - half + 2*half*i/steps
                    droop = (6 if i % 2 else 0) + rng.uniform(-2, 2)
                    pts.append((x*(1-0.1*lay)+W/2*0.1*lay, yb - 4*lay + droop - (abs(i-steps/2)<1)*0))
                fill(img, np.array(pts, float) , col)
    img, mask = render(W, H, draw); mask = (img.sum(2) > 0).astype(np.uint8)
    speckle(img, rng, mask, pal, 260)
    to_rgba(img, mask, OUT, out, W, H)

def broadleaf(out, autumn=False, seed=3):
    W, H = 190, 230; rng = np.random.default_rng(seed); pal = PAL['autumn' if autumn else 'green']
    def draw(img, mask):
        cx = W/2
        # branches
        for dx, top, w in ((-1, 120, 6), (1, 112, 6), (0, 90, 7)):
            cv2.line(img, (int(cx*S), int(150*S)), (int((cx+dx*34)*S), int(top*S)), BARK[0], w*S, cv2.LINE_AA)
        trunk(img, mask, rng, cx, H-6, 128, 22, 12, BARK[0], BARK[1], lean=0)
        centers = []
        for _ in range(46):
            a = rng.uniform(0, 2*np.pi); rr = rng.uniform(0, 1)**0.7
            x = cx + np.cos(a)*rr*72; y = 82 + np.sin(a)*rr*58
            centers.append((y, x, rng.uniform(15, 24)))
        for y, x, r in sorted(centers, key=lambda c: -c[0]):   # lower clumps first, upper on top
            clump(img, rng, x, y, r, pal)
    img, mask = render(W, H, draw); mask = (img.sum(2) > 0).astype(np.uint8)
    speckle(img, rng, mask, pal, 420)
    to_rgba(img, mask, OUT if not autumn else (20, 40, 70), out, W, H)

def bush(out, seed=4):
    W, H = 70, 64; rng = np.random.default_rng(seed); pal = PAL['bush']
    def draw(img, mask):
        for _ in range(14):
            x = W/2 + rng.uniform(-20, 20); y = H-26 + rng.uniform(-14, 10)
            clump(img, rng, x, y, rng.uniform(10, 15), pal)
    img, mask = render(W, H, draw); mask = (img.sum(2) > 0).astype(np.uint8)
    speckle(img, rng, mask, pal, 120)
    to_rgba(img, mask, OUT, out, W, H)

def boulder(out, seed=5):
    W, H = 110, 64; rng = np.random.default_rng(seed)
    cols = [(52,60,72), (70,82,98), (92,106,124), (118,132,148)]
    def draw(img, mask):
        pts = np.array([(6,H-6),(10,40),(30,14),(62,8),(88,26),(104,H-8)], float) + rng.uniform(-2,2,(6,2))
        fill(img, pts, cols[1])
        top = np.array([(10,40),(30,14),(62,8),(88,26),(70,32),(40,34)], float); fill(img, top, cols[2])
        hi = np.array([(30,14),(62,8),(52,18),(34,24)], float); fill(img, hi, cols[3])
        sh = np.array([(70,32),(88,26),(104,H-8),(60,H-6),(66,46)], float); fill(img, sh, cols[0])
        for _ in range(26):  # lichen
            x, y = rng.uniform(20, 90), rng.uniform(16, 50)
            cv2.circle(img, (int(x*S), int(y*S)), int(rng.uniform(1, 3)*S*.6), (190,205,200), -1, cv2.LINE_AA)
        for _ in range(6):
            x, y = rng.uniform(20, 90), rng.uniform(20, 50)
            cv2.line(img, (int(x*S), int(y*S)), (int((x+rng.uniform(-8,8))*S), int((y+rng.uniform(4,10))*S)), cols[0], S//2, cv2.LINE_AA)
    img, mask = render(W, H, draw); mask = (img.sum(2) > 0).astype(np.uint8)
    to_rgba(img, mask, (28, 32, 40), out, W, H)

if __name__ == '__main__':
    d = sys.argv[1]; os.makedirs(d, exist_ok=True)
    thuja(d+'/thuja'); spruce(d+'/spruce'); broadleaf(d+'/plane'); broadleaf(d+'/plane_autumn', True)
    bush(d+'/bush'); boulder(d+'/boulder')
