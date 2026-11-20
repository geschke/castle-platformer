"""Draws the door sprites and gate tiles (own drawings in code, no photos used, no AI model).

Usage: python draw_doors.py OUT_DIR
  door_<id>.png / door_<id>_2x.png            closed door, 48x80 (and 96x160), origin = bottom centre of the door
  door_<id>_open.png / door_<id>_open_2x.png  open doorway (dark inside, the door leaf seen edge-on at the left)
  gate_lattice(.png|_2x.png), gate_grid(...)  seamless tiles for gates
  doors.json                                  size, shape and lock position per door
Inspired by door types from Ralf's photos (plank, iron, panel, arched doors), nothing traced.
Requires: numpy, opencv-python.
"""
import json
import os
import sys

import cv2
import numpy as np

SS = 8


def mat(rgb):
    base = np.array(rgb[::-1], np.float32)
    return {"base": base, "dark": base * 0.62, "light": np.minimum(base * 1.25 + 24, 255), "out": base * 0.24}


class Canvas:
    def __init__(self, w, h, seed=1):
        self.w, self.h = w, h
        self.W, self.H = w * SS, h * SS
        self.img = np.zeros((self.H, self.W, 4), np.float32)
        self.rng = np.random.default_rng(seed)
        yy, xx = np.mgrid[0:self.H, 0:self.W].astype(np.float32)
        self.X, self.Y = xx / SS, yy / SS

    # ---- masks ----
    def _pt(self, p):
        return (int(round(p[0] * SS)), int(round(p[1] * SS)))

    def blank(self):
        return np.zeros((self.H, self.W), np.uint8)

    def poly(self, pts):
        m = self.blank()
        cv2.fillPoly(m, [np.array([self._pt(p) for p in pts], np.int32)], 255)
        return m

    def rect(self, x, y, w, h):
        return self.poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)])

    def circle(self, c, r):
        m = self.blank()
        cv2.circle(m, self._pt(c), max(1, int(r * SS)), 255, -1)
        return m

    def ellipse(self, c, axes, ang=0):
        m = self.blank()
        cv2.ellipse(m, self._pt(c), (max(1, int(axes[0] * SS)), max(1, int(axes[1] * SS))), ang, 0, 360, 255, -1)
        return m

    def ring(self, c, r, t):
        return cv2.subtract(self.circle(c, r + t / 2), self.circle(c, max(r - t / 2, 0.1)))

    def strip(self, pts, widths, round_ends=True):
        pts = np.array(pts, float)
        w = np.broadcast_to(np.array(widths, float), (len(pts),))
        m = self.blank()
        for i in range(len(pts) - 1):
            d = pts[i + 1] - pts[i]
            n = np.hypot(*d)
            if n < 1e-6:
                continue
            nv = np.array([-d[1] / n, d[0] / n])
            quad = [pts[i] + nv * w[i] / 2, pts[i + 1] + nv * w[i + 1] / 2,
                    pts[i + 1] - nv * w[i + 1] / 2, pts[i] - nv * w[i] / 2]
            cv2.fillConvexPoly(m, np.array([self._pt(q) for q in quad], np.int32), 255)
        if round_ends:
            for p, wi in ((pts[0], w[0]), (pts[-1], w[-1])):
                cv2.circle(m, self._pt(p), max(1, int(wi / 2 * SS)), 255, -1)
        return m

    @staticmethod
    def arc(c, r, a0, a1, n=28):
        t = np.radians(np.linspace(a0, a1, n))
        return np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t)], 1)

    @staticmethod
    def spiral(c, r0, r1, turns, a0=0.0, n=80, ccw=True):
        t = np.linspace(0, 1, n)
        r = r0 + (r1 - r0) * t
        a = np.radians(a0) + (1 if ccw else -1) * t * turns * 2 * np.pi
        return np.stack([c[0] + r * np.cos(a), c[1] + r * np.sin(a)], 1)

    def arch(self, x0, x1, top_y, bottom_y):
        r = (x1 - x0) / 2
        cx = (x0 + x1) / 2
        pts = [(x0, bottom_y), (x0, top_y + r)] + [tuple(p) for p in self.arc((cx, top_y + r), r, 180, 360)] + [(x1, top_y + r), (x1, bottom_y)]
        return self.poly(pts)

    # ---- painting ----
    def blend(self, m, col, alpha=1.0):
        a = (m.astype(np.float32) / 255.0 * alpha)[..., None]
        if isinstance(col, np.ndarray) and col.ndim == 3:
            c = col
        else:
            c = np.array(col, np.float32)
        self.img[..., :3] = self.img[..., :3] * (1 - a) + c * a
        self.img[..., 3:] = np.maximum(self.img[..., 3:], a * 255)

    def add(self, m, material, outline=0.8, bevel=1.1, tex=None):
        if outline:
            o = int(outline * SS)
            big = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * o + 1, 2 * o + 1)))
            self.blend(big, material["out"])
        self.blend(m, material["base"] if tex is None else tex)
        if bevel:
            d = int(bevel * SS)
            sh = np.roll(np.roll(m, -d, 0), -d, 1)
            self.blend(cv2.bitwise_and(m, cv2.bitwise_not(sh)), material["dark"], 0.75)
            hi = np.roll(np.roll(m, d, 0), d, 1)
            band = cv2.bitwise_and(m, cv2.bitwise_not(hi))
            band = cv2.erode(band, np.ones((3, 3), np.uint8), iterations=int(0.15 * SS))
            self.blend(band, material["light"], 0.7)

    def paint(self, m, col, alpha=1.0, clip=None):
        c = col["base"] if isinstance(col, dict) else np.array(col[::-1], np.float32)
        if clip is not None:
            m = cv2.bitwise_and(m, clip)
        self.blend(m, c, alpha)

    # ---- wood ----
    def streaks(self, angle=0.0, length=40, scale=1.0, seed=0):
        """Wood grain, 0..1, running along the angle (0 = vertical)."""
        rng = np.random.default_rng(seed)
        n = int(max(self.H, self.W) * 1.6)
        base = rng.random((n, n)).astype(np.float32)
        base = cv2.resize(base, (int(n / (3 * scale)), n // 1), interpolation=cv2.INTER_LINEAR)
        base = cv2.resize(base, (n, n))
        base = cv2.GaussianBlur(base, (0, 0), sigmaX=1.5 * SS * scale / 2, sigmaY=length * SS / 4)
        base = (base - base.min()) / (base.max() - base.min() + 1e-6)
        M = cv2.getRotationMatrix2D((n / 2, n / 2), angle, 1.0)
        rot = cv2.warpAffine(base, M, (n, n), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
        y0, x0 = (n - self.H) // 2, (n - self.W) // 2
        return rot[y0:y0 + self.H, x0:x0 + self.W]

    def planks(self, rgb, region, edges, angle=0.0, var=0.10, grain=0.28, seed=0, seam=0.55, uneven=True):
        """Colour image of planks; edges = plank boundaries along the axis perpendicular to the grain
        (x for vertical planks). Returns (H,W,3) BGR float image to be used as tex."""
        rng = np.random.default_rng(seed)
        th = np.radians(angle)
        u = self.X * np.cos(th) + self.Y * np.sin(th)
        g = self.streaks(angle, seed=seed + 3)
        g2 = self.streaks(angle, length=14, scale=0.6, seed=seed + 9)
        base = np.array(rgb[::-1], np.float32)
        img = np.zeros((self.H, self.W, 3), np.float32) + base
        ids = np.digitize(u, edges)
        gain = np.ones((self.H, self.W), np.float32)
        for i in range(len(edges) + 1):
            f = 1.0 + rng.uniform(-var, var)
            gain[ids == i] = f
        shade = 1.0 + (g - 0.5) * grain * 2 + (g2 - 0.5) * grain
        img = img * (gain * shade)[..., None]
        for e in edges:
            d = np.abs(u - e)
            w = seam
            line = np.clip(1 - d / w, 0, 1)
            img = img * (1 - 0.55 * line[..., None])
            side = np.clip(1 - np.abs(u - e - 0.9) / 0.5, 0, 1)
            img = img + 14 * side[..., None]
        return np.clip(img, 0, 255)

    def finish(self):
        return self.img

    def to_png(self, out_w, out_h):
        im = np.clip(self.img, 0, 255).astype(np.uint8)
        a = im[..., 3:].astype(np.float32)
        pm = im.astype(np.float32); pm[..., :3] *= a / 255.0
        small = cv2.resize(pm, (out_w, out_h), interpolation=cv2.INTER_AREA)
        al = np.maximum(small[..., 3:], 1e-3)
        small[..., :3] = small[..., :3] / (al / 255.0)
        return np.clip(small, 0, 255).astype(np.uint8)


# ---------------------------------------------------------------- doors

IRON = mat((66, 64, 70)); IRON_D = mat((44, 42, 48)); RUST = mat((120, 74, 52)); BRASS = mat((214, 170, 70))
STONE_FRAME = mat((70, 62, 56))
W, H = 48, 80


def frame_and_leaf(c, arched=False, frame=STONE_FRAME, inset=2.0):
    outer = c.arch(0, W, 0, H) if arched else c.rect(0, 0, W, H)
    c.add(outer, frame, outline=0, bevel=0.9)
    leaf = c.arch(inset, W - inset, inset, H) if arched else c.rect(inset, inset, W - 2 * inset, H - inset)
    return outer, leaf


def strap(c, y, x0, x1, th=3.0, mat_=IRON, curl=True, side="left"):
    c.add(c.strip([(x0, y), (x1, y)], th, False), mat_, outline=0.6, bevel=0.7)
    if curl:
        sgn = 1 if side == "right" else -1
        xe = x1 if side == "right" else x0
        # forked, curled end (like a fish-tail strap)
        for dy in (-1, 1):
            pts = np.vstack([[(xe, y)], c.arc((xe - sgn * 3.2, y + dy * 3.4), 3.4, 90 * (1 if dy > 0 else -1) + (0 if sgn < 0 else 0), 90 * (1 if dy > 0 else -1) + 250 * (-sgn * dy))])
            c.add(c.strip(pts, 1.5, True), mat_, outline=0.5, bevel=0.5)


def rivets(c, pts, r=0.7, m=IRON_D):
    for p in pts:
        c.paint(c.circle(p, r + 0.35), m["out"]); c.paint(c.circle(p, r), m["light"])


def d_oak_arched(c):
    outer, leaf = frame_and_leaf(c, arched=True)
    tex = c.planks((156, 104, 62), leaf, [12.5, 21.5, 30.5, 39.5], seed=2, var=0.09)
    c.add(leaf, mat((156, 104, 62)), outline=0.6, bevel=1.0, tex=tex)
    for y, x1 in ((26, 36), (62, 36)):
        strap(c, y, 3, x1, 3.0, IRON, curl=True, side="right")
        rivets(c, [(7, y), (15, y), (23, y), (31, y)])
    # ring knocker with plate, lock plate
    c.add(c.circle((37, 43), 2.3), IRON, outline=0.5, bevel=0.5)
    c.add(c.ring((37, 47.2), 3.7, 1.25), IRON_D, outline=0.4, bevel=0.4)
    c.add(c.rect(38.2, 31, 5.5, 7), IRON, outline=0.5, bevel=0.5); c.paint(c.rect(40.4, 33.4, 1.2, 2.4), (14, 12, 14))


def d_iron_diamond(c):
    outer, leaf = frame_and_leaf(c)
    plate = mat((70, 66, 66))
    n = c.streaks(35, length=20, scale=2, seed=4)
    tex = np.clip(np.array(plate["base"], np.float32) * (0.82 + 0.4 * n[..., None]), 0, 255)
    c.add(leaf, plate, outline=0.6, bevel=1.0, tex=tex)
    clip = leaf
    step = 17.0
    for k in range(-6, 8):
        for sgn in (1, -1):
            x0 = 2 + k * step
            p0, p1 = ((x0, 2), (x0 + 80 * sgn * -1, 82)) if sgn == 1 else ((x0, 2), (x0 + 80, 82))
            pass
    for k in np.arange(-100, 160, step):
        for a, b in (((k, 2), (k + 90, 92)), ((k + 50, 2), (k - 40, 92))):
            m = c.strip([a, b], 1.1, False)
            c.paint(m, mat((30, 28, 30)), 0.9, clip=clip)
            m2 = c.strip([(a[0] + 0.9, a[1]), (b[0] + 0.9, b[1])], 0.5, False)
            c.paint(m2, mat((120, 112, 108)), 0.5, clip=clip)
    for k in np.arange(-100, 160, step):
        for t in np.arange(0, 90, 5.2):
            for a in ((k + t, 2 + t), (k + 50 - t, 2 + t)):
                if 3 < a[0] < 45 and 3 < a[1] < 79:
                    c.paint(c.circle(a, 0.55), mat((150, 96, 70)), 0.9)
    # lever handle on a plate
    c.add(c.rect(36.5, 36, 4.5, 16), mat((176, 172, 160)), outline=0.5, bevel=0.5)
    c.add(c.strip([(38.7, 42.5), (32.5, 42.5), (32.5, 45)], 1.8, True), RUST, outline=0.4, bevel=0.4)
    c.paint(c.circle((38.7, 49), 0.8), (14, 12, 12))


def d_old_planks(c):
    outer, leaf = frame_and_leaf(c, frame=mat((84, 70, 60)))
    # irregular, slightly sloping top edge
    leaf = cv2.bitwise_and(leaf, c.poly([(0, 6), (48, 2), (48, 90), (0, 90)]))
    tex = c.planks((140, 124, 104), leaf, [16.5, 32.0], seed=7, var=0.07, grain=0.34)
    c.add(leaf, mat((140, 124, 104)), outline=0.6, bevel=0.9, tex=tex)
    for x in (16.5, 32.0):
        c.paint(c.strip([(x, 6), (x, 80)], 0.5, False), (30, 24, 20), 0.9, clip=leaf)
    for y, x1 in ((20, 46), (44, 46), (65, 46)):
        c.add(c.poly([(2, y - 1.6), (x1 - 4, y - 1.6), (x1, y), (x1 - 4, y + 1.6), (2, y + 1.6)]), mat((88, 70, 62)), outline=0.5, bevel=0.5)
        rivets(c, [(7, y), (20, y), (34, y)], 0.55)
    # box lock + latch
    c.add(c.rect(7, 36, 9, 10), mat((60, 58, 64)), outline=0.5, bevel=0.6); c.paint(c.circle((11.5, 42), 0.8), (12, 10, 12))
    c.add(c.strip([(14, 33), (14, 36)], 1.2, True), IRON, outline=0.3, bevel=0.3)
    c.paint(c.strip([(27, 8), (29, 30), (26, 50)], 0.5, False), (40, 32, 26), 0.8, clip=leaf)


def d_iron_cross(c):
    outer, leaf = frame_and_leaf(c, frame=mat((38, 40, 48)))
    plate = mat((52, 60, 76))
    n = c.streaks(10, length=18, scale=2, seed=11)
    tex = np.clip(np.array(plate["base"], np.float32) * (0.78 + 0.5 * n[..., None]), 0, 255)
    c.add(leaf, plate, outline=0.6, bevel=1.0, tex=tex)
    for y in (26, 52):
        c.paint(c.strip([(2, y), (46, y)], 0.45, False), (20, 24, 32), 0.9, clip=leaf)
    c.paint(c.strip([(18, 2), (18, 80)], 0.45, False), (20, 24, 32), 0.9, clip=leaf)
    # frame strap rectangle + big X
    band = mat((70, 78, 90))
    c.add(c.rect(2.6, 2.6, 42.8, 2.6), band, outline=0.4, bevel=0.5)
    c.add(c.rect(2.6, 72.6, 42.8, 4.4), band, outline=0.4, bevel=0.5)
    c.add(c.rect(2.6, 2.6, 2.6, 74.4), band, outline=0.4, bevel=0.5); c.add(c.rect(42.8, 2.6, 2.6, 74.4), band, outline=0.4, bevel=0.5)
    c.add(c.strip([(5, 5), (43, 72)], 3.0, False), band, outline=0.5, bevel=0.6)
    c.add(c.strip([(43, 5), (5, 72)], 3.0, False), band, outline=0.5, bevel=0.6)
    # barred window
    c.add(c.rect(17, 16, 14, 13), mat((10, 10, 14)), outline=0.6, bevel=0)
    for a, b in (((17, 16), (31, 29)), ((31, 16), (17, 29))):
        c.add(c.strip([a, b], 1.2, False), band, outline=0.3, bevel=0.3)
    c.add(c.strip([(24, 16), (24, 29)], 1.2, False), band, outline=0.3, bevel=0.3)
    c.add(c.strip([(17, 22.5), (31, 22.5)], 1.2, False), band, outline=0.3, bevel=0.3)
    # ring handle
    c.add(c.ring((24, 47), 3.4, 1.4), mat((150, 144, 130)), outline=0.4, bevel=0.5)
    c.add(c.strip([(24, 40), (24, 44)], 1.8, True), mat((100, 96, 90)), outline=0.4, bevel=0.4)
    rivets(c, [(8, 12), (8, 40), (8, 66), (40, 12), (40, 40), (40, 66), (24, 72)], 0.6)
    c.add(c.rect(41, 33, 3.6, 5), mat((150, 144, 130)), outline=0.4, bevel=0.4); c.paint(c.circle((42.8, 35.5), 0.7), (10, 10, 12))


def d_panel_dark(c):
    outer, leaf = frame_and_leaf(c, frame=mat((40, 34, 32)))
    wood = (86, 58, 44)
    tex = c.planks(wood, leaf, [], seed=21, var=0.04, grain=0.24)
    c.add(leaf, mat(wood), outline=0.6, bevel=0.9, tex=tex)
    pan = mat((70, 46, 36))
    for y0, y1 in ((6, 28), (33, 55), (60, 76)):
        c.add(c.rect(6, y0, 36, y1 - y0), mat((60, 40, 32)), outline=0.5, bevel=0.9)
        inner = c.rect(9.5, y0 + 3.5, 29, y1 - y0 - 7)
        t2 = c.planks((98, 68, 52), inner, [], angle=90, seed=y0, var=0.06, grain=0.36)
        c.add(inner, mat((98, 68, 52)), outline=0.4, bevel=0.8, tex=t2)
    c.paint(c.strip([(9.5, (28 + 6) / 2 + 0.5), (38.5, (28 + 6) / 2 + 0.5)], 0.4, False), (30, 20, 16), 0.9)
    c.paint(c.strip([(9.5, 44 + 0.0), (38.5, 44)], 0.4, False), (30, 20, 16), 0.9)
    # brass lever handle on a long plate + lock
    c.add(c.rect(37.2, 36, 4.2, 14), BRASS, outline=0.4, bevel=0.5)
    c.add(c.strip([(39.3, 42), (33.2, 42), (33.2, 44.4)], 1.8, True), BRASS, outline=0.4, bevel=0.4)
    c.paint(c.circle((39.3, 47.5), 0.7), (20, 14, 10))


DOORS_A = {"oak_arched": (d_oak_arched, True), "iron_diamond": (d_iron_diamond, False), "old_planks": (d_old_planks, False),
           "iron_cross": (d_iron_cross, False), "panel_dark": (d_panel_dark, False)}



def d_gothic_window(c):
    outer, leaf = frame_and_leaf(c, frame=mat((190, 176, 140)))
    wood = (112, 80, 56)
    tex = c.planks(wood, leaf, [11.5, 20.5, 27.5, 36.5], seed=31, var=0.07, grain=0.34)
    c.add(leaf, mat(wood), outline=0.6, bevel=0.9, tex=tex)
    # central batten
    c.add(c.rect(21.5, 2, 5, 70), mat((104, 76, 54)), outline=0.5, bevel=0.8)
    # two pointed-arch windows
    for cx in (12.5, 35.5):
        pts = [(cx - 6, 24), (cx - 6, 13)] + [tuple(p) for p in c.arc((cx - 6 + 6.0 + 0, 13), 6, 180, 215, 6)]
        win = c.poly([(cx - 6.5, 25), (cx - 6.5, 14), (cx - 4, 9), (cx, 6), (cx + 4, 9), (cx + 6.5, 14), (cx + 6.5, 25)])
        c.add(win, mat((20, 28, 48)), outline=0.6, bevel=0)
        c.paint(c.poly([(cx - 5, 20), (cx - 1, 9.5), (cx - 0.5, 9.5), (cx - 4, 20)]), (70, 100, 150), 0.55, clip=win)
        c.add(c.strip([(cx, 6), (cx, 25)], 1.1, False), IRON, outline=0.3, bevel=0.3)
        c.add(c.strip([(cx - 6.5, 16), (cx + 6.5, 16)], 1.1, False), IRON, outline=0.3, bevel=0.3)
        c.add(c.ring((cx, 16), 3.0, 1.0), IRON, outline=0.3, bevel=0.3)
        for sgn in (-1, 1):
            c.add(c.strip(c.spiral((cx + sgn * 4.6, 11.0), 0.6, 1.8, 1.5, ccw=(sgn > 0)), 0.8, True), IRON, outline=0.25, bevel=0.2)
    for cx in (12.5, 35.5):
        c.add(c.rect(cx - 7.5, 25.5, 15, 3.4), mat((120, 86, 60)), outline=0.4, bevel=0.6)
    # kick plate with scalloped top
    c.add(c.rect(2, 70, 44, 10), mat((54, 52, 58)), outline=0.4, bevel=0.6)
    for x in np.arange(5, 46, 5.5):
        c.add(c.circle((x, 70.4), 2.2), mat((54, 52, 58)), outline=0.3, bevel=0.4)
        c.paint(c.circle((x, 70.6), 0.6), mat((130, 126, 130)))
    c.paint(c.strip([(4, 76), (44, 76)], 0.5, False), (110, 106, 110), 0.7)
    # wrought lever handle on a plate
    c.add(c.poly([(40, 38), (43, 40), (43, 52), (40, 54), (38.5, 46)]), mat((46, 44, 50)), outline=0.4, bevel=0.5)
    c.add(c.strip([(41, 44), (35, 44), (35, 46)], 1.6, True), mat((70, 66, 70)), outline=0.4, bevel=0.4)


def d_spiral_iron(c):
    outer, leaf = frame_and_leaf(c, frame=mat((96, 90, 86)))
    wood = (122, 78, 62)
    tex = c.planks(wood, leaf, [12.5, 24.0, 35.5], seed=41, var=0.06, grain=0.28)
    c.add(leaf, mat(wood), outline=0.6, bevel=0.9, tex=tex)
    ir = mat((112, 108, 108))
    rows = [(15.0, 28.0), (41.0, 54.0), (66.0, 78.0)]
    for yb in (28.0, 53.0):
        c.add(c.strip([(2.5, yb), (45.5, yb)], 3.0, False), ir, outline=0.5, bevel=0.6)
        c.paint(c.strip([(2.5, yb - 0.6), (45.5, yb - 0.6)], 0.4, False), (40, 38, 38), 0.8)
        rivets(c, [(10, yb), (22, yb), (34, yb)], 0.55)
    for cy in (15.0, 41.0, 65.5):
        for cx, flip in ((9.5, False), (22.5, True), (35.5, False)):
            if cy == 41.0 and cx > 30:
                continue
            r = 5.2
            pts = c.spiral((cx, cy), 0.8, r, 2.1, a0=(210 if not flip else 330), ccw=not flip)
            c.add(c.strip(pts, 1.5, True), ir, outline=0.4, bevel=0.4)
    # lock plate + handle
    c.add(c.rect(38.5, 34, 7, 12), mat((54, 52, 56)), outline=0.4, bevel=0.5); c.paint(c.circle((42, 38), 0.8), (14, 12, 12))
    c.add(c.strip([(42, 41.5), (36.5, 41.5)], 1.5, True), mat((70, 66, 66)), outline=0.4, bevel=0.4)
    c.add(c.strip([(2.5, 5), (14, 5)], 2.4, False), ir, outline=0.4, bevel=0.5)


def d_green_diagonal(c):
    outer, leaf = frame_and_leaf(c, frame=mat((52, 96, 52)))
    g = (84, 124, 66)
    tex = c.planks(g, leaf, [], seed=51, var=0.03, grain=0.2)
    c.add(leaf, mat(g), outline=0.6, bevel=0.9, tex=tex)
    # window with diagonal iron lattice
    win = c.rect(7, 7, 34, 26)
    c.add(win, mat((22, 30, 34)), outline=0.7, bevel=0)
    for k in np.arange(-30, 60, 7):
        for a, b in (((7 + k, 7), (7 + k + 26, 33)), ((7 + k + 26, 7), (7 + k, 33))):
            c.paint(c.strip([a, b], 1.2, False), mat((46, 44, 50)), clip=win)
    c.paint(c.strip([(24, 10), (24, 28)], 0.2, False), (46, 44, 50), 0.0)
    c.add(c.rect(5, 33, 38, 3.2), mat((78, 120, 62)), outline=0.4, bevel=0.6)   # sill
    # lower panel with diagonal planks
    pan = c.rect(7, 40, 34, 34)
    t2 = c.planks((90, 130, 70), pan, np.arange(7, 120, 4.6).tolist(), angle=45, seed=52, var=0.05, grain=0.3, seam=0.4)
    c.add(pan, mat((90, 130, 70)), outline=0.5, bevel=0.8, tex=t2)
    c.add(c.rect(5, 74, 38, 3), mat((78, 120, 62)), outline=0.4, bevel=0.5)
    # handle
    c.add(c.rect(36.5, 37.5, 3.6, 8), mat((60, 58, 62)), outline=0.4, bevel=0.5)
    c.add(c.strip([(38.3, 41), (32, 41)], 1.5, True), mat((60, 58, 62)), outline=0.4, bevel=0.4)


def d_herringbone(c):
    outer, leaf = frame_and_leaf(c, frame=mat((52, 38, 30)))
    wood = (96, 62, 40)
    tex = c.planks(wood, leaf, [], seed=61, var=0.03, grain=0.22)
    c.add(leaf, mat(wood), outline=0.6, bevel=0.9, tex=tex)
    top = c.rect(6, 5, 36, 28)
    L = c.planks((122, 78, 50), top, np.arange(-40, 120, 4.2).tolist(), angle=45, seed=62, var=0.07, grain=0.34, seam=0.4)
    R = c.planks((122, 78, 50), top, np.arange(-40, 120, 4.2).tolist(), angle=-45, seed=63, var=0.07, grain=0.34, seam=0.4)
    sel = (c.X < 24)[..., None]
    t = np.where(sel, L, R)
    c.add(top, mat((122, 78, 50)), outline=0.5, bevel=0.8, tex=t)
    dia = c.poly([(24, 9), (36, 19), (24, 29), (12, 19)])
    c.add(dia, mat((34, 42, 54)), outline=0.7, bevel=0)
    c.paint(c.poly([(24, 11), (30, 15.5), (22, 15.5), (17, 19)]), (92, 112, 140), 0.45, clip=dia)
    c.add(c.rect(5, 34, 38, 3.4), mat((110, 70, 46)), outline=0.4, bevel=0.6)
    for x0 in (6, 25):
        for y0, y1 in ((40, 56), (59, 75)):
            p = c.rect(x0, y0, 17, y1 - y0)
            t2 = c.planks((118, 76, 50), p, np.arange(-60, 140, 4.0).tolist(), angle=45, seed=x0 + y0, var=0.07, grain=0.34, seam=0.4)
            c.add(p, mat((118, 76, 50)), outline=0.45, bevel=0.7, tex=t2)
    c.add(c.rect(15, 77.2, 8, 2.3), mat((190, 150, 120)), outline=0.2, bevel=0.2)
    # iron L-hinges at the top corners and a handle
    for sgn, x in ((1, 3), (-1, 45)):
        c.add(c.strip([(x, 6), (x + sgn * 10, 6)], 2.0, False), IRON, outline=0.4, bevel=0.4)
        c.add(c.strip([(x, 6), (x, 14)], 2.0, False), IRON, outline=0.4, bevel=0.4)
    c.add(c.rect(37.5, 41, 3.4, 8), mat((200, 200, 196)), outline=0.4, bevel=0.5)
    c.add(c.strip([(39.2, 44), (33.5, 44)], 1.5, True), mat((200, 200, 196)), outline=0.4, bevel=0.4)


def d_barred_arch(c):
    outer, leaf = frame_and_leaf(c, arched=True, frame=mat((200, 192, 176)))
    wood = (128, 84, 68)
    tex = c.planks(wood, leaf, [8.5, 14.5, 20.5, 26.5, 32.5, 38.5], seed=71, var=0.08, grain=0.4)
    # whitewash weathering streaks
    w = c.streaks(0, length=22, scale=0.8, seed=72)
    wash = np.clip((w - 0.62) * 3.2, 0, 1)[..., None]
    tex = tex * (1 - 0.55 * wash) + np.array([200, 205, 210], np.float32) * 0.55 * wash
    c.add(leaf, mat(wood), outline=0.6, bevel=1.0, tex=tex)
    # half-round window with mesh
    win = c.poly([(10, 26)] + [tuple(p) for p in c.arc((24, 26), 14, 180, 360)] + [(38, 26)])
    win = cv2.bitwise_and(win, c.rect(0, 9, 48, 17))
    win = c.poly([(11, 24.5)] + [tuple(p) for p in c.arc((24, 24.5), 13, 180, 360)] + [(37, 24.5)])
    c.add(win, mat((16, 18, 22)), outline=0.7, bevel=0)
    for x in np.arange(11, 38, 2.2):
        c.paint(c.strip([(x, 8), (x, 25)], 0.18, False), (110, 116, 122), 0.7, clip=win)
    for y in np.arange(9, 25, 2.2):
        c.paint(c.strip([(10, y), (38, y)], 0.18, False), (110, 116, 122), 0.7, clip=win)
    c.add(c.rect(3, 26, 42, 2.4), mat((120, 80, 62)), outline=0.4, bevel=0.5)
    # long rusty hinge strap + big lock plate
    c.add(c.strip([(3, 33), (32, 33)], 3.0, False), mat((168, 96, 64)), outline=0.5, bevel=0.6)
    rivets(c, [(9, 33), (17, 33), (25, 33)], 0.5)
    c.add(c.rect(36, 30, 7.5, 40), mat((150, 94, 66)), outline=0.5, bevel=0.7)
    c.add(c.poly([(39.8, 44), (42, 46), (40, 52), (37.5, 50)]), mat((74, 54, 52)), outline=0.4, bevel=0.5)
    c.add(c.strip([(40, 48), (31, 48), (30, 50)], 1.6, True), mat((88, 62, 56)), outline=0.4, bevel=0.4)
    c.paint(c.circle((39.8, 40), 0.7), (14, 10, 10))


def d_forged_grille(c):
    """Wrought-iron lattice door (see-through, arched)."""
    outer = c.arch(0, W, 0, H)
    c.add(outer, mat((58, 56, 62)), outline=0, bevel=0.9)
    inner = c.arch(3.5, W - 3.5, 3.5, H - 2)
    c.add(inner, mat((30, 26, 24)), outline=0.5, bevel=0)
    bar = mat((118, 116, 124))
    # ogee lattice
    for cy in np.arange(-6, 90, 13.0):
        for cx in (12.0, 36.0):
            for ox in (0, 12.0):
                pass
    for row, cy in enumerate(np.arange(4, 96, 12.0)):
        for cx in np.arange(-6 + (6 if row % 2 else 0), 60, 12.0):
            pts = [(cx, cy - 6.0), (cx + 3.4, cy - 2.4), (cx + 3.4, cy + 2.4), (cx, cy + 6.0), (cx - 3.4, cy + 2.4), (cx - 3.4, cy - 2.4), (cx, cy - 6.0)]
            m = c.strip(pts, 1.3, True)
            c.paint(m, bar, 1.0, clip=inner)
            c.paint(c.circle((cx, cy - 6.0), 0.9), mat((100, 98, 104)), 1.0, clip=inner)
    for y in (24, 46, 66):
        c.paint(c.strip([(3, y), (45, y)], 0.9, False), bar, 1.0, clip=inner)
    # lock plate and lever
    c.add(c.circle((9, 44), 5.0), mat((60, 58, 64)), outline=0.5, bevel=0.6); c.paint(c.circle((9, 46.5), 0.8), (12, 10, 12))
    c.add(c.strip(c.spiral((9, 41.5), 0.4, 2.0, 1.5), 1.3, True), mat((90, 88, 92)), outline=0.3, bevel=0.3)


DOORS_B = {"gothic_window": (d_gothic_window, False), "spiral_iron": (d_spiral_iron, False),
           "green_diagonal": (d_green_diagonal, False), "herringbone": (d_herringbone, False),
           "barred_arch": (d_barred_arch, True), "forged_grille": (d_forged_grille, True)}


# ---------------------------------------------------------------- gate tiles
def tile3(draw, tw, th, scale=1):
    """Draw on a 3x3 canvas and cut out the middle tile, so the pattern repeats seamlessly."""
    c = Canvas(tw * 3, th * 3)
    draw(c, tw, th)
    full = c.to_png(tw * 3 * scale, th * 3 * scale)
    return full[th * scale:2 * th * scale, tw * scale:2 * tw * scale]

GIRON = mat((104, 104, 112))

def lattice(c, tw, th):
    # forged ogee lattice: pointed lenses in staggered rows, with a small clamp ring where they meet
    for row in range(-1, 5):
        cy = row * th / 2.0
        for col in range(-2, 7):
            cx = col * tw / 2.0 + (0 if row % 2 == 0 else 0)
            if (col + row) % 2:
                continue
            hw, hh = tw * 0.33, th * 0.5
            pts = [(cx, cy - hh), (cx + hw, cy - hh * 0.42), (cx + hw, cy + hh * 0.42), (cx, cy + hh),
                   (cx - hw, cy + hh * 0.42), (cx - hw, cy - hh * 0.42), (cx, cy - hh)]
            c.add(c.strip(pts, 2.0, True), GIRON, outline=0.45, bevel=0.4)
    for row in range(-1, 5):
        for col in range(-2, 7):
            if (col + row) % 2 == 0:
                continue
            cx, cy = col * tw / 2.0, row * th / 2.0
            c.add(c.ring((cx, cy), 2.1, 1.3), mat((130, 128, 136)), outline=0.35, bevel=0.3)

def grid(c, tw, th):
    for i in range(-1, 5):
        x = i * tw
        c.add(c.strip([(x + tw / 2, -th), (x + tw / 2, th * 4)], 2.6, False), GIRON, outline=0.45, bevel=0.5)
    for j in range(-1, 5):
        y = j * th
        c.add(c.strip([(-tw, y + th / 2), (tw * 4, y + th / 2)], 2.2, False), mat((88, 88, 96)), outline=0.45, bevel=0.5)
    for i in range(-1, 5):
        for j in range(-1, 5):
            c.paint(c.circle((i * tw + tw / 2, j * th + th / 2), 1.0), mat((150, 146, 150)))



DOORS = {**{k: v for k, v in DOORS_A.items()}, **DOORS_B}
# lock / handle position in native pixels from the top-left of the sprite (for the key-colour marker)
LOCKS = {"oak_arched": (40.9, 34.5), "iron_diamond": (38.7, 49.0), "old_planks": (11.5, 42.0), "iron_cross": (42.8, 35.5),
         "panel_dark": (39.3, 47.5), "gothic_window": (41.0, 44.0), "spiral_iron": (42.0, 38.0),
         "green_diagonal": (38.3, 41.0), "herringbone": (39.2, 44.0), "barred_arch": (39.8, 40.0), "forged_grille": (9.0, 46.5)}


def leaf_mask(arched):
    c = Canvas(48, 80)
    m = c.arch(2, 46, 2, 80) if arched else c.rect(2, 2, 44, 78)
    return m


def open_version(closed_hi, arched, scale):
    """closed_hi: RGBA array of the closed door at scale*(48x80). Dark doorway plus the leaf squeezed to the left."""
    h, w = closed_hi.shape[:2]
    lm = cv2.resize(leaf_mask(arched), (w, h), interpolation=cv2.INTER_AREA)
    a = (lm.astype(np.float32) / 255.0)[..., None]
    out = closed_hi.astype(np.float32).copy()
    yy = np.linspace(0, 1, h)[:, None]
    dark = np.zeros_like(out)
    dark[..., :3] = np.array([20, 16, 22], np.float32) * (0.75 + 0.5 * yy[..., None])
    dark[..., 3] = 255
    out = out * (1 - a) + dark * a
    # leaf squeezed to ~7 px (native) wide on the left side
    x0, x1 = 2 * scale, 46 * scale
    leaf = closed_hi[:, x0:x1]
    sw = int(7 * scale)
    sq = cv2.resize(leaf, (sw, h), interpolation=cv2.INTER_AREA).astype(np.float32)
    sq[..., :3] *= 0.8
    for i in range(sw):                      # far edge shorter: simple perspective
        t = i / max(sw - 1, 1)
        cut = int(t * 3 * scale)
        sq[:cut, i, 3] = 0
        sq[h - 0:, i, 3] = sq[h - 0:, i, 3]
    sq_a = (sq[..., 3:4] / 255.0) * a[:, x0:x0 + sw]
    out[:, x0:x0 + sw, :3] = out[:, x0:x0 + sw, :3] * (1 - sq_a) + sq[..., :3] * sq_a
    return np.clip(out, 0, 255).astype(np.uint8)


def write(path, img):
    cv2.imwrite(path, img)


def main(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    info = {}
    for name, (fn, arched) in DOORS.items():
        c = Canvas(48, 80, seed=3)
        fn(c)
        for scale, suffix in ((1, ""), (2, "_2x")):
            img = c.to_png(48 * scale, 80 * scale)
            write(os.path.join(out_dir, f"door_{name}{suffix}.png"), img)
            write(os.path.join(out_dir, f"door_{name}_open{suffix}.png"), open_version(img, arched, scale))
        info[name] = {"size": [48, 80], "origin": "bottom_center", "arched": arched, "lock": list(LOCKS[name])}
    for name, (draw, tw, th) in (("gate_lattice", (lattice, 24, 24)), ("gate_grid", (grid, 16, 16))):
        for scale, suffix in ((1, ""), (2, "_2x")):
            write(os.path.join(out_dir, f"{name}{suffix}.png"), tile3(draw, tw, th, scale))
        info[name] = {"tile": [tw, th]}
    with open(os.path.join(out_dir, "doors.json"), "w", encoding="utf-8") as f:
        json.dump(info, f, indent=2)
    print(len(DOORS), "doors")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "out_doors")
