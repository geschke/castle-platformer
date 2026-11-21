"""Castle courtyard props: iron mask (helmet), armour on a stand, wood pile (own drawing, MIT). Usage: draw_castle_props.py out_dir"""
import numpy as np, cv2, sys, os
S = 4
def P(a): return np.round(np.asarray(a, float) * S).astype(np.int32)
def poly(img, pts, col): cv2.fillPoly(img, [P(pts)], col, cv2.LINE_AA)
def line(img, a, b, col, w=1): cv2.line(img, tuple(P(a)), tuple(P(b)), col, max(1, int(w*S)), cv2.LINE_AA)
def ell(img, c, ax, col, ang=0): cv2.ellipse(img, tuple(P(c)), tuple(P(ax)), ang, 0, 360, col, -1, cv2.LINE_AA)
OUT = (24, 22, 28)

def save(img, out, W, H, outline=OUT, scale=1.0):
    mask = (img.sum(2) > 0).astype(np.uint8)
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (int(1.4*S)*2+1,)*2)
    ring = cv2.dilate(mask, k) - mask
    img[ring > 0] = outline
    a = cv2.dilate(mask, k)
    rgba = np.dstack([img, a*255]).astype(np.uint8)
    for sc, suf in ((2, '_2x'), (1, '')):
        cv2.imwrite(out+suf+'.png', cv2.resize(rgba, (round(W*sc*scale), round(H*sc*scale)), interpolation=cv2.INTER_AREA))

STEEL = [(40,34,36), (66,56,56), (98,88,86), (150,140,134)]   # BGR dark..light

def mask_helm(out):
    W, H = 52, 70; img = np.zeros((H*S, W*S, 3), np.uint8); c = (26, 34)
    ell(img, c, (21, 31), (34,38,52))                    # rusty dark iron (BGR brown)
    ell(img, (c[0]-4, c[1]-5), (15, 24), (48,58,80))
    ell(img, (c[0]-8, c[1]-12), (7, 12), (74,88,112))     # highlight
    poly(img, [(12,8),(40,8),(36,14),(16,14)], (30,32,44))  # cap seam
    for x in (22, 28): cv2.circle(img, tuple(P((x, 12))), int(1.1*S), (160,215,235), -1, cv2.LINE_AA)
    for y in range(20, 60, 5): cv2.circle(img, tuple(P((27, y))), int(0.8*S), (22,26,36), -1, cv2.LINE_AA)  # rivets
    # glowing slits (curved)
    for pts in ([(10,38),(26,41),(25,45),(9,42)], [(31,41),(43,38),(43,42),(31,45)]):
        poly(img, pts, (205,235,250))
    for pts in ([(11,39),(25,42),(25,43),(11,40)], [(32,42),(42,39),(42,40),(32,43)]):
        poly(img, pts, (245,252,255))
    save(img, out, W, H, scale=0.6)

def armor(out):
    W, H = 84, 132; img = np.zeros((H*S, W*S, 3), np.uint8); d, m, l, h = STEEL; wood = ((70,110,150), (46,78,112))
    cx = 40
    # stand: post, cross foot
    poly(img, [(cx-4,70),(cx+4,70),(cx+4,122),(cx-4,122)], wood[0]); poly(img, [(cx+1,70),(cx+4,70),(cx+4,122),(cx+1,122)], wood[1])
    poly(img, [(cx-24,124),(cx+24,124),(cx+22,129),(cx-22,129)], wood[0])
    poly(img, [(cx-14,118),(cx-8,118),(cx-4,124),(cx-10,124)], wood[1]); poly(img, [(cx+14,118),(cx+8,118),(cx+4,124),(cx+10,124)], wood[1])
    # halberd pole + axe blade (behind, left)
    line(img, (cx-24,16), (cx-24,124), (60,84,110), 2); line(img, (cx-24,16), (cx-24,124), (40,60,86), 0.8)
    poly(img, [(cx-24,8),(cx-24,24),(cx-34,18),(cx-36,10)], (170,160,150)); poly(img, [(cx-25,4),(cx-23,4),(cx-23,12),(cx-25,12)], (120,112,104))
    # tassets / hip lames
    for i in range(6):
        y = 74 + i*6; w = 20 + i*0.9
        poly(img, [(cx-w,y),(cx+w,y),(cx+w-1,y+6.5),(cx-w+1,y+6.5)], m if i%2 else d)
        line(img, (cx-w+1,y+0.6), (cx+w-1,y+0.6), h if i%2==0 else l, 0.7)
    # belt
    poly(img, [(cx-17,70),(cx+17,70),(cx+18,75),(cx-18,75)], (60,90,120))
    # breastplate
    poly(img, [(cx-17,38),(cx+17,38),(cx+19,56),(cx+16,72),(cx-16,72),(cx-19,56)], d)
    poly(img, [(cx-14,40),(cx,38),(cx,70),(cx-13,70),(cx-16,56)], m)
    poly(img, [(cx-2,38),(cx+3,38),(cx+3,71),(cx-2,71)], l)               # centre ridge
    poly(img, [(cx-14,44),(cx-6,43),(cx-6,60),(cx-14,60)], (80,70,70))    # dark panel
    # pauldrons (lames)
    for sx in (-1, 1):
        for i in range(4):
            y = 34 + i*4.5; w = 12 - i*0.8
            poly(img, [(cx+sx*13,y),(cx+sx*(13+w),y+2),(cx+sx*(12+w),y+7),(cx+sx*12,y+6)], m if i%2 else d)
            line(img, (cx+sx*13,y+0.6), (cx+sx*(13+w),y+2.4), h, 0.6)
    # gorget + head post
    poly(img, [(cx-9,32),(cx+9,32),(cx+13,40),(cx-13,40)], l)
    poly(img, [(cx-3,22),(cx+3,22),(cx+3,34),(cx-3,34)], wood[0])
    # burgonet helmet
    poly(img, [(cx-11,24),(cx-10,12),(cx-5,6),(cx+5,6),(cx+10,12),(cx+11,24),(cx+7,30),(cx-7,30)], d)
    poly(img, [(cx-9,24),(cx-8,12),(cx-4,8),(cx+1,8),(cx+1,28),(cx-6,28)], m)
    poly(img, [(cx-1,3),(cx+1,3),(cx+2,12),(cx-2,12)], l)                  # comb
    poly(img, [(cx-12,19),(cx+12,19),(cx+10,26),(cx-10,26)], (50,44,46))   # visor/peak shadow
    line(img, (cx-11,19), (cx+11,19), h, 0.8)
    save(img, out, W, H, scale=0.78)

def woodpile(out):
    W, H = 128, 60; img = np.zeros((H*S, W*S, 3), np.uint8); rng = np.random.default_rng(7)
    tones = [(70,108,148),(56,92,132),(84,124,164),(48,80,116),(94,136,176)]
    y = H-4
    for row in range(5):
        x = 6 + row*2; h = 7
        while x < W-8-row*2:
            w = rng.uniform(12, 20); c = tones[rng.integers(0, 5)]
            poly(img, [(x,y-h),(x+w,y-h),(x+w,y),(x,y)], c)
            line(img, (x,y-h+1.2), (x+w,y-h+1.2), tuple(min(255,v+28) for v in c), 0.7)
            line(img, (x+w,y-h), (x+w,y), (34,54,80), 0.6)
            if rng.random() < .5:  # end grain ring / knot
                ell(img, (x+w*0.5, y-h/2), (1.6, 1.3), (40,66,96))
            x += w
        y -= h
    # loose boards on top, slanted
    poly(img, [(18,y+1),(98,y-12),(100,y-8),(20,y+5)], (86,128,168)); line(img, (18,y+1), (98,y-12), (120,160,196), 0.7)
    poly(img, [(40,y+3),(112,y-4),(113,y),(41,y+7)], (64,100,140))
    # sleeper beams below
    poly(img, [(8,H-4),(118,H-4),(118,H-1),(8,H-1)], (40,60,84))
    save(img, out, W, H)

if __name__ == '__main__':
    d = sys.argv[1]; os.makedirs(d, exist_ok=True)
    mask_helm(d+'/mask_helm'); armor(d+'/armor_stand'); woodpile(d+'/woodpile')
