"""Draws the item sprites (own drawings in code, no photos, no AI model).

Usage: python draw_items.py OUT_DIR [ITEM_ID ...]   ->  <id>_64.png and <id>_32.png per item (transparent PNGs)
All items share one look: dark outline, three-tone shading, light from the top left.
Requires: numpy, opencv-python.
"""
import os
import sys

import cv2
import numpy as np

U = 64            # sprite size in drawing units
SS = 16           # supersampling factor
N = U * SS


def mat(rgb):
    """Material from an RGB base colour (0..255): base, dark, light and outline in BGR."""
    base = np.array(rgb[::-1], np.float32)
    return {"base": base, "dark": base * 0.66, "light": np.minimum(base * 1.22 + 22, 255), "out": base * 0.26}


GOLD, STEEL, PEWTER = mat((232, 190, 70)), mat((170, 176, 188)), mat((140, 146, 156))
WOOD, BROWN, CREAM = mat((150, 98, 56)), mat((196, 128, 58)), mat((238, 230, 214))
RED, GREEN, YELLOW = mat((176, 48, 52)), mat((92, 140, 70)), mat((250, 214, 52))
WHITE, BLUE, DARK = mat((244, 244, 240)), mat((60, 120, 200)), mat((52, 46, 44))


class Art:
    def __init__(self):
        self.img = np.zeros((N, N, 4), np.float32)

    # ---- masks (hard edged, in drawing units) ----
    @staticmethod
    def _pt(p):
        return (int(round(p[0] * SS)), int(round(p[1] * SS)))

    def poly(self, pts):
        m = np.zeros((N, N), np.uint8)
        cv2.fillPoly(m, [np.array([self._pt(p) for p in pts], np.int32)], 255)
        return m

    def circle(self, c, r):
        m = np.zeros((N, N), np.uint8)
        cv2.circle(m, self._pt(c), int(r * SS), 255, -1)
        return m

    def ellipse(self, c, axes, ang=0):
        m = np.zeros((N, N), np.uint8)
        cv2.ellipse(m, self._pt(c), (int(axes[0] * SS), int(axes[1] * SS)), ang, 0, 360, 255, -1)
        return m

    def rrect(self, x, y, w, h, r=2):
        m = np.zeros((N, N), np.uint8)
        r = min(r, w / 2, h / 2)
        cv2.rectangle(m, self._pt((x + r, y)), self._pt((x + w - r, y + h)), 255, -1)
        cv2.rectangle(m, self._pt((x, y + r)), self._pt((x + w, y + h - r)), 255, -1)
        for cx, cy in ((x + r, y + r), (x + w - r, y + r), (x + r, y + h - r), (x + w - r, y + h - r)):
            cv2.circle(m, self._pt((cx, cy)), int(r * SS), 255, -1)
        return m

    def strip(self, pts, widths, round_ends=True):
        """Tube along pts with a width (or list of widths) in units."""
        pts = np.array(pts, float)
        w = np.broadcast_to(np.array(widths, float), (len(pts),))
        m = np.zeros((N, N), np.uint8)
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
                cv2.circle(m, self._pt(p), int(wi / 2 * SS), 255, -1)
        return m

    @staticmethod
    def arc(c, r, a0, a1, n=24):
        t = np.radians(np.linspace(a0, a1, n))
        return np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t)], 1)

    # ---- painting ----
    def _blend(self, m, col, alpha=1.0):
        a = (m.astype(np.float32) / 255.0 * alpha)[..., None]
        self.img[..., :3] = self.img[..., :3] * (1 - a) + np.array(col, np.float32) * a
        self.img[..., 3:] = np.maximum(self.img[..., 3:], a * 255)

    def add(self, m, material, outline=True, bevel=True):
        o = int(0.85 * SS)
        if outline:
            big = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * o + 1, 2 * o + 1)))
            self._blend(big, material["out"])
        self._blend(m, material["base"])
        if bevel:
            d = int(1.5 * SS)
            sh = np.roll(np.roll(m, -d, 0), -d, 1)
            self._blend(cv2.bitwise_and(m, cv2.bitwise_not(sh)), material["dark"], 0.9)
            hi = np.roll(np.roll(m, d, 0), d, 1)
            band = cv2.bitwise_and(m, cv2.bitwise_not(hi))
            band = cv2.erode(band, np.ones((3, 3), np.uint8), iterations=int(0.2 * SS))
            self._blend(band, material["light"], 0.85)

    def paint(self, m, material_or_color, alpha=1.0, clip=None):
        col = material_or_color["base"] if isinstance(material_or_color, dict) else material_or_color[::-1]
        if clip is not None:
            m = cv2.bitwise_and(m, clip)
        self._blend(m, col, alpha)

    def result(self):
        return cv2.GaussianBlur(self.img, (0, 0), 1.0)


# ---------------------------------------------------------------- items
def pie(a):
    a.add(a.rrect(8, 34, 48, 14, 6), mat((176, 110, 52)))
    top = a.ellipse((32, 33), (25, 13))
    a.add(top, mat((226, 168, 84)))
    inner = a.ellipse((32, 33), (19, 9))
    a.paint(inner, mat((166, 90, 44)))
    for x in (-10, -3, 4, 11):
        a.paint(a.strip([(32 + x - 6, 28), (32 + x + 6, 38)], 1.6, False), mat((236, 190, 110)), clip=inner)
        a.paint(a.strip([(32 + x + 6, 28), (32 + x - 6, 38)], 1.6, False), mat((236, 190, 110)), clip=inner)


def chicken_leg(a):
    a.add(a.strip([(37, 38), (49, 51)], 5), CREAM)
    a.add(a.circle((51, 54), 3.6), CREAM)
    a.add(a.circle((55, 49), 3.6), CREAM)
    a.add(a.ellipse((25, 27), (18, 14), -38), mat((196, 112, 48)))
    a.paint(a.ellipse((20, 22), (9, 5), -38), mat((226, 150, 80)), 0.7)


def crank(a):
    a.add(a.strip([(12, 54), (12, 18), (42, 18)], 7), STEEL)
    a.add(a.strip([(46, 14), (46, 46)], 10), WOOD)
    a.add(a.circle((12, 54), 4.5), STEEL)


def gear(a):
    pts = []
    for i in range(8):
        c = i * np.pi / 4
        for da, r in ((-0.21, 20), (-0.14, 28), (0.14, 28), (0.21, 20)):
            pts.append((32 + r * np.cos(c + da), 32 + r * np.sin(c + da)))
    a.add(a.poly(pts), mat((176, 164, 136)))
    a.add(a.circle((32, 32), 20), mat((176, 164, 136)), outline=False)
    a.paint(a.circle((32, 32), 8.5), mat((36, 32, 36)))
    a.paint(a.circle((32, 32), 6), mat((20, 18, 22)))


def meat_hook(a):
    t = np.radians(np.linspace(-10, 235, 30))
    curve = np.stack([25 + 9 * np.cos(t), 40 + 9 * np.sin(t)], 1)
    pts = np.vstack([[(32, 16)], [(32, 30)], curve])
    w = np.concatenate([[5, 5], np.linspace(5, 1.4, len(curve))])
    a.add(a.strip(pts, w, True), STEEL)
    ring = cv2.subtract(a.circle((32, 11), 6.5), a.circle((32, 11), 3.3))
    a.add(ring, STEEL)


def lantern(a):
    glow = a.circle((32, 34), 29)
    a.paint(glow, (255, 220, 120), 0.10)
    a.add(a.strip(a.arc((32, 14), 11, 200, 340), 3), STEEL)
    a.add(a.poly([(19, 19), (45, 19), (40, 11), (24, 11)]), mat((120, 120, 128)))
    body = a.rrect(19, 19, 26, 28, 3)
    a.add(body, mat((255, 214, 110)))
    a.paint(a.ellipse((32, 34), (7, 9)), mat((255, 248, 200)), 0.85)
    for x in (19, 31, 43):
        a.paint(a.strip([(x + 1, 19), (x + 1, 47)], 2.2, False), mat((70, 64, 60)))
    a.add(a.rrect(17, 46, 30, 7, 2), mat((120, 120, 128)))


def feather(a):
    t = np.linspace(0, 1, 40)
    cx, cy = 14 + 38 * t + 6 * np.sin(np.pi * t), 54 - 44 * t
    prof = 11 * np.sin(np.pi * np.clip(t * 1.05, 0, 1) ** 0.85) * (0.4 + 0.6 * t)
    dx, dy = np.gradient(cx), np.gradient(cy)
    n = np.hypot(dx, dy)
    nx, ny = -dy / n, dx / n
    left = np.stack([cx + nx * prof, cy + ny * prof], 1)
    right = np.stack([cx - nx * prof, cy - ny * prof], 1)
    a.add(a.poly(np.vstack([left, right[::-1]])), mat((226, 232, 240)))
    a.paint(a.strip(np.stack([cx, cy], 1), 1.8, False), mat((150, 156, 168)))
    a.paint(a.strip([(8, 60), (16, 52)], 2.4), mat((150, 156, 168)))


SHIELD = [(14, 10), (50, 10), (50, 32), (32, 56), (14, 32)]


def _crest_symbols(a, clip_x=None, dark=None):
    def keep(m):
        if clip_x is None:
            return m
        c = np.zeros((N, N), np.uint8)
        c[:, int(clip_x[0] * SS):int(clip_x[1] * SS)] = 255
        return cv2.bitwise_and(m, c)
    dark = dark or mat((120, 40, 40))
    # lion head (left), tower (middle), motto bars (right)
    a.paint(keep(a.circle((21, 24), 6.5)), dark)
    a.paint(keep(a.circle((17, 19), 2.4)), dark)
    a.paint(keep(a.circle((25, 19), 2.4)), dark)
    a.paint(keep(a.rrect(29, 24, 7, 16, 0.5)), dark)
    for x in (28.5, 31.2, 34.0):
        a.paint(keep(a.rrect(x, 20, 2.5, 5, 0.3)), dark)
    for y in (22, 28, 34):
        a.paint(keep(a.rrect(39, y, 8, 2.6, 0.6)), dark)


def crest(a):
    shield = a.poly(SHIELD)
    a.add(shield, mat((176, 40, 56)))
    border = cv2.subtract(shield, cv2.erode(shield, np.ones((3, 3), np.uint8), iterations=int(2.2 * SS)))
    a.paint(border, GOLD)
    a.paint(cv2.erode(shield, np.ones((3, 3), np.uint8), iterations=int(2.2 * SS)), mat((176, 40, 56)))
    _crest_symbols(a, dark=GOLD)


def _crest_part(a, x0, x1):
    shield = a.poly(SHIELD)
    ghost = cv2.subtract(cv2.dilate(shield, np.ones((3, 3), np.uint8), iterations=int(0.7 * SS)), shield)
    a.paint(ghost, mat((232, 190, 70)), 0.45)
    c = np.zeros((N, N), np.uint8)
    c[:, int(x0 * SS):int(x1 * SS)] = 255
    part = cv2.bitwise_and(shield, c)
    a.add(part, GOLD)
    _crest_symbols(a, (x0, x1))


def crest_a(a):
    _crest_part(a, 0, 26.5)


def crest_b(a):
    _crest_part(a, 26.5, 37.5)


def crest_c(a):
    _crest_part(a, 37.5, 64)


def rubber_duck(a):
    a.add(a.poly([(48, 36), (58, 28), (54, 42)]), YELLOW)
    a.add(a.ellipse((29, 41), (21, 14)), YELLOW)
    a.add(a.circle((39, 22), 10), YELLOW)
    a.add(a.ellipse((52, 25), (7, 3.2)), mat((240, 130, 40)))
    a.paint(a.circle((41, 19.5), 1.9), mat((20, 20, 20)))
    a.paint(a.ellipse((26, 42), (10, 6), -20), mat((238, 190, 36)))


def moldy_sandwich(a):
    bread = mat((214, 164, 98))
    a.add(a.rrect(8, 38, 48, 11, 4), bread)
    a.add(a.rrect(6, 33, 52, 6, 3), mat((120, 150, 96)))
    a.add(a.rrect(9, 29, 46, 5, 1), mat((236, 190, 70)))
    top = a.rrect(8, 14, 48, 16, 8)
    a.add(top, bread)
    for c, r in (((20, 21), 3.2), ((34, 18), 2.6), ((44, 24), 3.6), ((28, 26), 2.2), ((16, 43), 2.4), ((46, 43), 2.8)):
        a.paint(a.circle(c, r), mat((98, 140, 124)), 0.9)
        a.paint(a.circle((c[0] - 0.8, c[1] - 0.8), r * 0.5), mat((190, 220, 205)), 0.8)


def dented_crown(a):
    a.add(a.poly([(11, 40), (11, 17), (22, 28), (30, 11), (42, 27), (53, 21), (53, 40)]), GOLD)
    a.add(a.rrect(11, 38, 42, 9, 2), mat((220, 176, 60)))
    a.paint(a.ellipse((44, 27), (7, 5), 20), mat((120, 84, 30)), 0.5)
    for x, col in ((19, (200, 40, 50)), (32, (50, 110, 210)), (45, (60, 170, 90))):
        a.add(a.circle((x, 42.5), 2.5), mat(col), outline=False)


def left_gauntlet(a):
    s = mat((168, 174, 186))
    a.add(a.rrect(17, 44, 28, 13, 3), mat((140, 146, 158)))
    a.add(a.rrect(17, 26, 28, 20, 4), s)
    for x, top in ((17, 10), (24.5, 7), (32, 8), (39.5, 13)):
        a.add(a.rrect(x, top, 6.2, 24, 3), s)
    a.add(a.strip([(43, 40), (52, 33), (54, 26)], 7), s)
    for y in (22, 28, 34):
        a.paint(a.strip([(19, y + 14), (43, y + 14)], 1.2, False), mat((100, 106, 118)), 0.5)


def stern_portrait(a):
    a.add(a.rrect(9, 6, 46, 52, 3), mat((176, 126, 60)))
    inner = a.rrect(15, 12, 34, 40, 1)
    a.add(inner, mat((40, 34, 32)), bevel=False)
    a.paint(a.poly([(17, 52), (21, 42), (43, 42), (47, 52)]), mat((70, 58, 54)))
    a.paint(a.poly([(25, 42), (39, 42), (32, 49)]), mat((236, 236, 230)))
    a.paint(a.ellipse((32, 31), (8.5, 10.5)), mat((228, 188, 160)))
    a.paint(a.poly([(22, 26), (32, 17), (42, 26), (42, 22), (32, 14), (22, 22)]), mat((60, 50, 48)))
    for sx in (-1, 1):
        a.paint(a.strip([(32 + sx * 2.5, 27), (32 + sx * 7.5, 25)], 1.6, False), mat((50, 40, 36)))
        a.paint(a.circle((32 + sx * 4.5, 29.5), 1.3), mat((40, 30, 30)))
    a.paint(a.strip([(28, 37), (36, 37)], 1.5, False), mat((120, 70, 64)))


def single_sock(a):
    sock = a.poly([(23, 6), (41, 6), (41, 34), (56, 41), (58, 55), (30, 55), (23, 45)])
    a.add(sock, mat((240, 236, 226)))
    for y in (11, 19):
        a.paint(a.rrect(18, y, 30, 5, 0), RED, clip=sock)
    a.paint(a.circle((53, 50), 7), mat((196, 140, 80)), clip=sock)
    a.paint(a.circle((27, 47), 5), mat((196, 140, 80)), clip=sock)


def _smooth(pts, rounds=4):
    p = np.array(pts, float)
    for _ in range(rounds):                      # Chaikin corner cutting
        q = 0.75 * p[:-1] + 0.25 * p[1:]
        r = 0.25 * p[:-1] + 0.75 * p[1:]
        p = np.vstack([p[:1], np.stack([q, r], 1).reshape(-1, 2), p[-1:]])
    return p


def usb_cable(a):
    pts = [(10, 47), (20, 53), (34, 51), (46, 42), (45, 28), (33, 21), (22, 28), (26, 40), (39, 44), (49, 36)]
    a.add(a.strip(_smooth(pts), 3.2), mat((54, 56, 66)))
    a.add(a.rrect(48, 30, 12, 9, 1.5), STEEL)
    a.paint(a.rrect(51, 32, 7, 5, 0.5), mat((40, 40, 48)))
    a.add(a.rrect(3, 42, 9, 7, 1.5), mat((88, 90, 100)))


def energy_drink_can(a):
    body = a.rrect(19, 11, 26, 42, 3)
    a.add(body, mat((52, 112, 196)))
    a.paint(a.rrect(19, 18, 26, 4, 0), mat((190, 196, 206)), clip=body)
    a.paint(a.rrect(19, 42, 26, 4, 0), mat((190, 196, 206)), clip=body)
    a.paint(a.poly([(35, 24), (26, 34), (32, 34), (28, 44), (40, 31), (34, 31), (38, 24)]), YELLOW)
    a.add(a.ellipse((32, 11.5), (13, 3.6)), mat((200, 206, 214)))
    a.paint(a.ellipse((32, 11.5), (5, 1.6)), mat((120, 126, 136)))


def coffee_cup(a):
    a.add(a.ellipse((30, 53), (23, 5)), WHITE)
    a.add(a.strip(a.arc((46, 34), 7.5, -80, 90), 4.4), WHITE)
    a.add(a.poly([(13, 21), (47, 21), (42, 51), (18, 51)]), WHITE)
    a.add(a.ellipse((30, 21), (17, 4.6)), mat((236, 232, 224)))
    a.paint(a.ellipse((30, 21.5), (14, 3.4)), mat((88, 52, 34)))
    for dx in (-6, 5):
        a.paint(a.strip([(30 + dx, 15), (28 + dx, 11), (32 + dx, 7), (30 + dx, 3)], 1.4), (220, 224, 230), 0.5)


def visitor_badge(a):
    a.paint(a.strip([(18, 2), (32, 14), (46, 2)], 3.4, False), RED)
    a.add(a.rrect(28, 11, 8, 7, 2), STEEL)
    card = a.rrect(13, 16, 38, 44, 4)
    a.add(card, WHITE)
    a.paint(a.rrect(13, 16, 38, 11, 0), RED, clip=card)
    a.paint(a.rrect(18, 31, 13, 15, 1), mat((190, 198, 210)))
    a.paint(a.circle((24.5, 36), 3.4), mat((110, 118, 132)))
    a.paint(a.ellipse((24.5, 46), (6, 4.2)), mat((110, 118, 132)), clip=a.rrect(18, 31, 13, 15, 1))
    for y in (33, 38, 43):
        a.paint(a.rrect(34, y, 12, 2.4, 0.8), mat((90, 90, 96)))
    a.paint(a.rrect(18, 50, 28, 3, 1), mat((150, 150, 156)))


def salt_shaker(a):
    body = a.rrect(19, 21, 26, 34, 7)
    a.add(body, mat((206, 226, 236)))
    a.paint(a.rrect(19, 36, 26, 19, 7), WHITE, clip=body)
    a.paint(a.rrect(25, 24, 5, 24, 2), mat((250, 254, 255)), 0.6)
    a.add(a.rrect(21, 9, 22, 13, 4), mat((176, 182, 194)))
    for x, y in ((27, 15), (32, 13), (37, 15), (32, 17.5)):
        a.paint(a.circle((x, y), 1.1), mat((40, 40, 46)))


def pewter_mug(a):
    a.add(a.strip(a.arc((47, 33), 8.5, -80, 95), 5.2), PEWTER)
    a.add(a.poly([(13, 15), (45, 15), (42, 53), (16, 53)]), PEWTER)
    a.add(a.rrect(11, 12, 36, 7, 3), mat((176, 182, 192)))
    a.paint(a.rrect(15, 44, 28, 3, 1), mat((98, 104, 114)), 0.8)
    a.paint(a.rrect(15, 25, 28, 2, 1), mat((98, 104, 114)), 0.6)


def firewood(a):
    # three damp logs, a bit mossy, cut ends visible
    logs = [((10, 44), (46, 36), 11), ((14, 30), (50, 24), 11), ((6, 54), (52, 52), 11)]
    bark = mat((96, 68, 48))
    for p0, p1, w in (logs[2], logs[0], logs[1]):
        a.add(a.strip([p0, p1], w), bark)
        a.paint(a.strip([(p0[0] + 6, p0[1] - 2), (p1[0] - 4, p1[1] - 3)], 1.2, False), mat((60, 42, 32)), 0.7)
        a.add(a.ellipse(p1, (4.2, w / 2), 0), mat((200, 160, 108)))
        a.paint(a.ellipse(p1, (2.4, w / 2 - 3), 0), mat((176, 132, 84)), 0.8)
        a.paint(a.circle((p1[0], p1[1]), 0.9), mat((130, 90, 54)), 0.9)
    moss = mat((84, 118, 60))
    for x, y, r in ((22, 38, 3.4), (33, 42, 2.6), (40, 30, 3.0), (20, 26, 2.2), (30, 52, 2.4)):
        a.paint(a.ellipse((x, y), (r * 1.4, r), 20), moss, 0.9)
    a.paint(a.circle((30, 47), 1.1), mat((190, 190, 200)), 0.5)


def lighter(a):
    body = mat((196, 48, 48))
    a.add(a.rrect(20, 24, 24, 34, 5), body)
    a.paint(a.rrect(23, 28, 5, 24, 2), mat((236, 120, 110)), 0.55)
    a.paint(a.rrect(20, 44, 24, 3, 0), mat((240, 240, 240)), 0.35)
    a.add(a.rrect(22, 14, 20, 13, 3), STEEL)
    a.add(a.rrect(28, 6, 8, 9, 2), mat((120, 124, 136)))
    a.paint(a.circle((32, 10), 2.2), (60, 56, 60), 0.9)
    a.add(a.circle((46, 12), 3.8), STEEL)
    a.paint(a.circle((46, 12), 1.5), (70, 66, 70), 1.0)
    a.paint(a.strip([(40, 20), (46, 14)], 1.6, False), (90, 86, 90), 0.8)


def fuel_can(a):
    red = mat((184, 40, 36))
    a.add(a.rrect(10, 14, 44, 46, 5), red)
    # handle opening, spout, cap
    a.paint(a.rrect(20, 18, 16, 8, 3), (20, 16, 18), 1.0)
    a.add(a.rrect(18, 6, 20, 9, 3), red)
    a.add(a.strip([(44, 16), (52, 8)], 8), mat((236, 190, 52)))
    a.add(a.circle((52, 8), 5.0), mat((236, 190, 52)))
    a.paint(a.circle((52, 8), 2.0), (60, 50, 20), 0.8)
    # embossed X and rim
    for p0, p1 in (((14, 32), (50, 56)), ((50, 32), (14, 56))):
        a.paint(a.strip([p0, p1], 2.0, False), mat((140, 28, 26)), 0.8)
    a.paint(a.rrect(12, 30, 40, 2.2, 0), mat((140, 28, 26)), 0.8)
    a.paint(a.rrect(12, 16, 3, 40, 0), mat((226, 100, 88)), 0.5)
    a.add(a.rrect(24, 34, 16, 12, 2), mat((244, 232, 120)), outline=False, bevel=False)
    a.paint(a.poly([(32, 36), (37, 44), (27, 44)]), (40, 30, 24), 0.9)
    a.paint(a.rrect(31.2, 39, 1.6, 3, 0), (244, 232, 120), 1.0)
    a.paint(a.circle((32, 43.2), 0.9), (244, 232, 120), 1.0)


def first_aid_kit(a):
    """Life item: small cream first-aid case with a green cross (medical sign, not red: the red cross is protected)."""
    case = a.rrect(8, 21, 48, 33, 6)
    a.add(a.strip(a.arc((32, 22), 9, 180, 360), 3.2, False), mat((120, 124, 132)))      # handle
    a.add(case, CREAM)
    a.paint(a.rrect(8, 21, 48, 3.4, 0), mat((255, 252, 240)), 0.7, clip=case)
    a.add(a.rrect(28.2, 26, 7.6, 23, 2.2), mat((52, 160, 84)), bevel=True)               # cross, vertical arm
    a.add(a.rrect(20.5, 33.8, 23, 7.6, 2.2), mat((52, 160, 84)), outline=False, bevel=True)   # horizontal arm
    a.paint(a.rrect(28.2, 33.8, 7.6, 7.6, 0), mat((52, 160, 84)))                        # centre without seams
    for x in (13, 51):                                                                   # two rivets
        a.paint(a.circle((x, 48), 1.3), mat((150, 156, 166)))


def cola_bottle(a):
    """Boost food: generic plastic bottle with dark fizzy drink (no brand: plain red label band, no text)."""
    body = cv2.bitwise_or(a.rrect(21, 24, 22, 31, 5), a.poly([(25, 24), (39, 24), (36, 14), (28, 14)]))
    a.add(body, mat((70, 38, 28)), bevel=True)
    a.paint(a.rrect(21, 33, 22, 11, 0), RED["base"][::-1], clip=body)                    # label band
    a.paint(a.rrect(21, 33, 22, 1.5, 0), RED["light"][::-1], 0.8, clip=body)
    a.paint(a.rrect(21, 42.5, 22, 1.5, 0), RED["dark"][::-1], 0.9, clip=body)
    a.paint(a.rrect(23.5, 26, 2.2, 6, 1), (150, 110, 90), 0.55, clip=body)               # shine
    a.paint(a.rrect(24, 46, 2, 7, 1), (150, 110, 90), 0.45, clip=body)
    a.add(a.rrect(27, 9, 10, 6, 2), mat((236, 236, 232)))                                # cap
    a.paint(a.rrect(27, 11.5, 10, 1.2, 0), mat((190, 190, 190)), 0.9)
    for (x, y) in ((33, 20), (30, 17.5), (35, 17)):                                      # fizz bubbles
        a.paint(a.circle((x, y), 0.9), (200, 170, 150), 0.8)


def chips_bag(a):
    """Boost food: crinkly yellow bag of crisps with a few chips on top (no brand, no text)."""
    bag = a.poly([(14, 14), (50, 14), (52, 50), (12, 50)])
    a.add(bag, mat((236, 178, 48)), bevel=True)
    for i, x in enumerate(range(14, 52, 4)):                                             # crimped top and bottom edge
        y = 14 if i % 2 == 0 else 17
        a.paint(a.poly([(x, 14), (x + 4, 14), (x + 2, y + 2)]), mat((190, 136, 30)), 0.9, clip=bag)
        y2 = 50 if i % 2 == 0 else 47
        a.paint(a.poly([(x - 1, 50), (x + 3, 50), (x + 1, y2 - 2)]), mat((190, 136, 30)), 0.9, clip=bag)
    a.paint(a.rrect(14, 28, 38, 12, 0), RED["base"][::-1], 0.95, clip=bag)               # red band
    a.paint(a.rrect(14, 28, 38, 1.4, 0), RED["light"][::-1], 0.8, clip=bag)
    a.paint(a.ellipse((32, 34), (8, 3.6)), mat((250, 214, 120)), 0.95)                   # chip on the band
    for (cx, cy, ang) in ((24, 11, -20), (33, 8.5, 10), (42, 11.5, 25)):                 # chips poking out of the top
        a.add(a.ellipse((cx, cy), (6, 3.4), ang), mat((246, 206, 96)), bevel=True)


def gummy_bears(a):
    """Boost food: three gummy bears (red, green, yellow) sitting in a heap on a pale cloth-like bag."""
    a.add(a.rrect(6, 40, 52, 14, 5), mat((226, 232, 236)), bevel=True)

    def bear(cx, cy, col, k=1.0):
        m = a.ellipse((cx, cy + 3 * k), (6.4 * k, 7.4 * k))                               # body
        for dx in (-1, 1):
            m = cv2.bitwise_or(m, a.circle((cx + dx * 4.4 * k, cy - 11.6 * k), 2.3 * k))  # ears
            m = cv2.bitwise_or(m, a.circle((cx + dx * 7 * k, cy + 1.5 * k), 2.5 * k))     # arms
            m = cv2.bitwise_or(m, a.circle((cx + dx * 3.8 * k, cy + 9.8 * k), 2.8 * k))   # legs
        m = cv2.bitwise_or(m, a.circle((cx, cy - 7 * k), 5.4 * k))                        # head
        a.add(m, col, bevel=True)
        a.paint(a.circle((cx, cy - 5.4 * k), 2.4 * k), col["light"][::-1], 0.8)           # snout
        a.paint(a.circle((cx, cy - 5.8 * k), 0.8 * k), (60, 36, 36), 0.95)
        for dx in (-2.2, 2.2):
            a.paint(a.circle((cx + dx * k, cy - 8.4 * k), 0.8 * k), (50, 34, 34), 0.95)
        a.paint(a.ellipse((cx - 2.5 * k, cy + 2 * k), (1.2 * k, 2.4 * k), 15), col["light"][::-1], 0.6)

    bear(20, 36, mat((214, 48, 56)), 0.95)
    bear(44, 36, mat((84, 176, 70)), 0.95)
    bear(32, 41, mat((250, 214, 52)), 1.0)


def herb_lemonade(a):
    """Boost food: slim glass bottle of golden herbal lemonade. Generic on purpose: crown cap, plain cream label with a
    green herb sprig, no text, no figures, no brand colours or shapes."""
    body = cv2.bitwise_or(a.rrect(22, 26, 20, 29, 5), a.poly([(27, 26), (37, 26), (35, 12), (29, 12)]))
    a.add(body, mat((214, 168, 40)), bevel=True)
    a.paint(a.rrect(22, 26, 20, 29, 5), mat((236, 196, 70)), 0.55, clip=body)              # lighter lower part of the drink
    a.paint(a.rrect(22, 34, 20, 15, 0), mat((246, 238, 214)), clip=body)                  # cream label
    a.paint(a.rrect(22, 34, 20, 1.4, 0), mat((255, 252, 240)), 0.9, clip=body)
    a.paint(a.rrect(22, 47.6, 20, 1.4, 0), mat((206, 194, 164)), 0.9, clip=body)
    green = mat((72, 140, 60))
    a.paint(a.strip([(32, 47), (32, 37)], 1.2, False), green)                             # herb sprig: stem and leaves
    for (x, y, ang) in ((29.2, 39, -35), (34.8, 39, 35), (29.6, 43, -35), (34.4, 43, 35), (32, 36.4, 0)):
        a.paint(a.ellipse((x, y), (2.8, 1.5), ang), green)
    a.paint(a.rrect(24, 28, 1.8, 4.5, 1), (255, 244, 180), 0.6, clip=body)                # shine
    a.paint(a.rrect(24, 51, 1.8, 2.6, 1), (255, 244, 180), 0.45, clip=body)
    a.add(a.rrect(27.4, 8.5, 9.2, 5, 1.6), mat((196, 154, 52)))                           # crown cap
    for x in (28.6, 30.8, 33, 35):
        a.paint(a.rrect(x, 12, 0.9, 1.6, 0), mat((140, 106, 30)), 0.9)
    for (x, y) in ((33.5, 22), (30.5, 19.5), (35, 18.5)):                                 # bubbles
        a.paint(a.circle((x, y), 0.9), (255, 240, 170), 0.8)


def folding_chair(a):
    """Folded camping chair: two wooden frames pressed together with the striped canvas between, strap in the middle.
    Neutral on purpose (wood and green canvas), no brand look."""
    wood = mat((176, 120, 66))
    canvas = mat((96, 140, 92))
    a.add(a.poly([(21, 56), (43, 56), (39, 10), (25, 10)]), mat((86, 118, 82)), outline=True)       # canvas bundle behind
    for x0 in (26.5, 32, 37.5):                                                                      # canvas stripes
        a.paint(a.strip([(x0 - 1.5, 55), (x0 + 0.5 - 1.5 * 0.4, 12)], 2.2, False), (232, 224, 190), 0.9)
    a.add(a.strip([(21, 58), (27, 8)], 4.6), wood)                                                  # left frame
    a.add(a.strip([(43, 58), (37, 8)], 4.6), wood)                                                  # right frame
    a.add(a.strip([(25, 24), (39, 24)], 3.2, False), mat((200, 160, 90)))                            # cross brace
    a.add(a.rrect(19, 33, 26, 7, 2), mat((120, 70, 44)))                                             # strap
    a.add(a.rrect(29.5, 31.5, 5, 10, 1.4), mat((226, 190, 90)))                                      # buckle
    a.paint(a.rrect(31, 33.4, 2, 6, 0.6), mat((70, 50, 40)))


def crumpled_note(a):
    """Curiosity with a hint (castle ruin archive): a torn, crumpled sheet of paper with scribbled lines, slightly tilted."""
    sheet = [(12, 10), (22, 7), (31, 11), (41, 6), (52, 10), (50, 22), (54, 34), (49, 46), (52, 57), (40, 54),
             (30, 58), (20, 55), (11, 58), (14, 45), (9, 33), (13, 21)]
    paper = a.poly(sheet)
    a.add(paper, CREAM)
    # Crumple folds
    for pts in (((14, 30), (30, 27), (51, 31)), ((22, 9), (27, 32), (24, 56)), ((40, 8), (37, 30), (43, 55))):
        a.paint(a.strip(pts, 0.9, False), mat((200, 188, 166)), 0.8, clip=paper)
    # Scribbled handwriting
    for i, y in enumerate((17, 23, 29, 35, 41, 47)):
        x1 = 44 - (i % 3) * 5
        wave = [(17 + k * (x1 - 17) / 8, y + (0.9 if k % 2 else -0.9)) for k in range(9)]
        a.paint(a.strip(wave, 1.3, True), mat((60, 52, 70)), 0.9, clip=paper)


def medicine_ball(a):
    """Tool (castle ruin, seesaw puzzle): THE medicine ball from gym class. Matte brown leather, patchy and
    scuffed, coarse stitched seams, a dent and a laced slit (no text).
    The ball fills about 46 of the 64 px (seesaw.gd relies on that)."""
    c, r = (32, 33), 23
    ball = a.circle(c, r)
    a.add(ball, mat((126, 84, 50)))
    # patchy leather: dark stains and pale worn spots
    for p, ax, ang, col, al in (((22, 42), (6.5, 4.2), 25, (88, 58, 36), 0.55), ((43, 24), (5.2, 3.6), -20, (90, 60, 38), 0.5),
                                ((39, 45), (4.2, 3.0), 10, (92, 62, 40), 0.5), ((24, 24), (5.5, 3.0), -35, (164, 120, 80), 0.45),
                                ((46, 38), (3.4, 2.4), 30, (160, 116, 78), 0.4), ((30, 51), (4.5, 2.2), 0, (160, 116, 78), 0.35)):
        a.paint(a.ellipse(p, ax, ang), mat(col), al, clip=ball)
    seam, stitch = mat((66, 42, 28)), mat((196, 156, 108))

    def quad(p0, pc, p1, n=26):
        t = np.linspace(0, 1, n)[:, None]
        return (1 - t) ** 2 * np.array(p0, float) + 2 * (1 - t) * t * np.array(pc, float) + t ** 2 * np.array(p1, float)

    curves = (
        quad((36, 10), (21, 33), (36, 56)),     # long seam, top to bottom, bulging left
        quad((9, 30), (32, 48), (55, 30)),      # long seam across, bulging down
    )
    for pts in curves:
        a.paint(a.strip(pts, 1.7, False), seam, 0.95, clip=ball)
        for k in range(0, len(pts) - 1, 3):     # stitches: short light dashes along the seam
            p0, p1 = pts[k], pts[min(k + 1, len(pts) - 1)]
            nv = np.array([-(p1[1] - p0[1]), p1[0] - p0[0]], float)
            nv = nv / (np.hypot(*nv) + 1e-6) * 1.5
            a.paint(a.strip([tuple(np.array(p0) - nv), tuple(np.array(p0) + nv)], 0.6, False), stitch, 0.85, clip=ball)
    # the lacing: a slit with cross laces, like an old leather medicine ball
    a.paint(a.strip([(45, 14), (47, 29)], 3.4, True), (22, 14, 10), 0.95, clip=ball)
    for k in range(4):
        y = 16.5 + k * 3.4
        x = 45.4 + (y - 14) * 0.13
        a.paint(a.strip([(x - 3.0, y - 1.0), (x + 3.0, y + 1.2)], 1.0, False), stitch, 0.95, clip=ball)
        a.paint(a.strip([(x - 3.0, y + 1.2), (x + 3.0, y - 1.0)], 1.0, False), stitch, 0.95, clip=ball)
    # the dent
    a.paint(a.ellipse((43, 41), (5.2, 3.4), -30), mat((86, 56, 36)), 0.8, clip=ball)
    a.paint(a.ellipse((42.2, 40.2), (4.2, 2.1), -30), mat((158, 114, 76)), 0.5, clip=ball)
    # a little top-left sheen, matte
    a.paint(a.ellipse((24, 22), (6.5, 3.2), -40), mat((190, 146, 104)), 0.3, clip=ball)


def wax_tube(a):
    """Curiosity (castle ruin guardroom, a German pun: Wachs-Tube / Wach-Stube): a squeezed tube of moustache wax,
    wax-yellow, crimped at the bottom left, brown cap at the top right, cream label with a curly moustache (no text)."""
    ux, uy = 0.7071, -0.7071              # along the tube, towards the cap
    vx, vy = 0.7071, 0.7071               # across the tube

    def T(u, v):
        return (10 + u * ux + v * vx + 8, 50 + u * uy + v * vy)

    wax = mat((238, 206, 96))
    body = a.poly([T(5, -9), T(34, -9), T(41, -4.6), T(41, 4.6), T(34, 9), T(5, 9)])
    crimp = a.poly([T(0, -10.5), T(6, -9.5), T(6, 9.5), T(0, 10.5)])
    a.add(crimp, mat((214, 180, 76)))
    for k in range(3):                                                  # ridges of the crimp
        a.paint(a.strip([T(1.2 + k * 1.6, -9.6), T(1.2 + k * 1.6, 9.6)], 0.7, False), mat((150, 118, 44)), 0.8, clip=crimp)
    a.add(body, wax)
    a.paint(a.strip([T(8, -6.2), T(33, -6.2)], 1.8, False), mat((255, 238, 160)), 0.8, clip=body)    # highlight stripe
    a.paint(a.poly([T(5, 6), T(34, 6), T(34, 9.5), T(5, 9.5)]), mat((176, 140, 52)), 0.45, clip=body)   # shade
    # label: cream patch with a curly moustache (no text)
    label = a.poly([T(10, -9), T(30, -9), T(30, 9), T(10, 9)])
    a.paint(label, mat((250, 240, 214)), 1.0, clip=body)
    a.paint(a.strip([T(10, -9), T(10, 9)], 0.6, False), mat((176, 140, 52)), 0.8, clip=body)
    a.paint(a.strip([T(30, -9), T(30, 9)], 0.6, False), mat((176, 140, 52)), 0.8, clip=body)
    mo = mat((84, 52, 36))
    for s_ in (-1, 1):
        pts = [T(19.6, s_ * 0.6), T(19.2, s_ * 3.0), T(18.6, s_ * 5.2), T(20.2, s_ * 6.8), T(22.6, s_ * 6.6)]
        a.paint(a.strip(pts, [3.4, 3.6, 3.0, 2.2, 1.4], True), mo, 1.0, clip=body)
    a.paint(a.ellipse(T(21, 0), (1.8, 1.4), 45), mo, 1.0, clip=body)
    # neck ring and cap
    ring = a.poly([T(41, -4.8), T(43, -4.8), T(43, 4.8), T(41, 4.8)])
    a.add(ring, mat((214, 180, 76)))
    cap = a.poly([T(43, -4.4), T(51, -3.6), T(52, 0), T(51, 3.6), T(43, 4.4)])
    a.add(cap, mat((122, 80, 46)))
    a.paint(a.strip([T(44, -2.4), T(50, -2)], 1.0, False), mat((190, 140, 96)), 0.8, clip=cap)


def stone_pig(a):
    """Curiosity (Ralf's real stone pig): a small polished stone figure facing left. Cream-white body with a pale back,
    orange-brown head and snout, warm pink rump, fine black tree-like veins, glossy highlights (no text)."""
    cream, white = mat((226, 206, 188)), mat((240, 236, 236))
    amber, nose = mat((206, 140, 66)), mat((168, 96, 46))
    # legs first (behind the body)
    for x, y, w in ((43, 38, 8), (52, 38, 8), (13, 38, 9), (23, 38, 8)):
        a.add(a.rrect(x, y, w, 17, 3), cream)
    # body and head
    body = a.ellipse((38, 33), (19, 13.5))
    a.add(body, cream)
    head = a.ellipse((17, 34), (11.5, 10.5))
    a.add(head, amber)
    ear = a.ellipse((22, 25), (3.6, 3.2), -20)
    a.add(ear, amber)
    snout = a.rrect(3.5, 36, 11, 8.5, 4)
    a.add(snout, nose)
    both = cv2.bitwise_or(body, head)
    # colour zones inside the stone: pale back, warm rump, amber shoulders melting into the cream
    a.paint(a.ellipse((40, 24), (14, 6.5), -4), white, 0.9, clip=body)
    for ax, al in (((15, 12.5), 0.16), ((13, 11), 0.16), ((11, 9.6), 0.18), ((9, 8), 0.18), ((7, 6), 0.18)):
        a.paint(a.ellipse((24, 33), ax, 0), amber, al, clip=body)
    a.paint(a.ellipse((54, 36), (6, 9), 0), mat((214, 170, 160)), 0.5, clip=body)
    a.paint(a.ellipse((47, 42), (10, 4), 0), mat((200, 170, 150)), 0.4, clip=body)
    # fine black veins
    vein = (62, 58, 60)
    for pts, w in (([(32, 23), (33, 27), (32, 31)], 0.7), ([(33, 27), (35.5, 28.5)], 0.5), ([(32.5, 30), (35, 32.5), (35.5, 35)], 0.55),
                   ([(36, 24), (37.5, 26)], 0.5), ([(31, 34), (32, 38)], 0.5)):
        a.paint(a.strip(pts, w, True), vein, 0.8, clip=body)
    for p in ((34.5, 25), (36.5, 31), (30.5, 28), (37, 36), (33.5, 38.5), (38.5, 28)):
        a.paint(a.circle(p, 0.55), vein, 0.75, clip=body)
    # engraved face: eye ring, nostril, little mouth line, toes
    dark = (70, 44, 28)
    a.paint(a.circle((13.5, 31.5), 1.7), (232, 190, 130), 0.8, clip=head)
    a.paint(a.circle((13.5, 31.5), 1.0), dark, 0.95, clip=head)
    a.paint(a.circle((7.2, 38.8), 0.9), dark, 0.95, clip=snout)
    a.paint(a.strip([(10, 42.5), (14.5, 42.8)], 0.6, False), dark, 0.8, clip=cv2.bitwise_or(snout, head))
    for x in (16.2, 19.2):
        a.paint(a.strip([(x, 50.5), (x, 54)], 0.6, False), (150, 120, 100), 0.8)
    for x in (45.2, 54.2):
        a.paint(a.strip([(x, 51), (x, 54.5)], 0.6, False), (150, 120, 100), 0.8)
    # polished: glossy highlights
    a.paint(a.ellipse((28, 21), (5.5, 1.6), -15), (255, 255, 255), 0.75, clip=body)
    a.paint(a.ellipse((54, 27), (2.0, 1.1), 40), (255, 255, 255), 0.6, clip=body)
    a.paint(a.ellipse((15, 27), (3.2, 1.1), -35), (255, 245, 225), 0.75, clip=head)
    a.paint(a.ellipse((8.5, 39.5), (1.4, 0.8), -20), (255, 235, 200), 0.6, clip=snout)
    # a soft shadow on the floor under the feet
    a.paint(a.ellipse((34, 56), (24, 1.6), 0), (30, 26, 24), 0.25)


def dvd_case(a):
    """Curiosity: a DVD case of a made-up doctor series, "Alpine Clinic Dr. Leitner". Black plastic case with a stylized cover:
    sky, snowy mountains, a yellow alpine house and a small white team (doctor and nurses) in front. The title is only hinted by two light bars (no letters)."""
    case = a.rrect(13, 5, 38, 54, 2)
    a.add(case, mat((38, 40, 48)))
    # spine on the left
    a.paint(a.rrect(13, 5, 4.5, 54, 2), mat((22, 24, 30)), 1.0, clip=case)
    a.paint(a.strip([(17.6, 7), (17.6, 57)], 0.6, False), mat((86, 90, 104)), 0.9, clip=case)
    # cover picture
    cov = a.rrect(19, 8, 29, 48, 1)
    a.paint(cov, mat((140, 190, 232)), 1.0)                                         # sky
    a.paint(a.rrect(19, 8, 29, 14, 1), mat((98, 160, 216)), 1.0, clip=cov)          # darker sky at the top
    # far mountain and near mountain with snow caps
    far = a.poly([(19, 40), (19, 31), (26, 22), (31, 28), (37, 19), (48, 33), (48, 40)])
    a.paint(far, mat((120, 140, 170)), 1.0, clip=cov)
    a.paint(a.poly([(37, 19), (33.4, 24.2), (35.5, 23.4), (37, 25.4), (38.6, 23.4), (40.6, 24.6)]), mat((246, 248, 252)), 1.0, clip=cov)
    a.paint(a.poly([(26, 22), (23.6, 25.6), (25, 25), (26, 26.6), (27.2, 25.2), (28.6, 26)]), mat((246, 248, 252)), 1.0, clip=cov)
    near = a.poly([(19, 46), (19, 36), (28, 27), (38, 38), (43, 33), (48, 40), (48, 46)])
    a.paint(near, mat((90, 112, 146)), 1.0, clip=cov)
    a.paint(a.poly([(28, 27), (24.4, 31.2), (26.4, 30.4), (28, 32.4), (29.6, 30.2), (31.8, 31)]), mat((246, 248, 252)), 1.0, clip=cov)
    # meadow and pavement in front of the house
    a.paint(a.poly([(19, 45), (28, 43), (38, 45), (48, 43), (48, 56), (19, 56)]), mat((92, 150, 78)), 1.0, clip=cov)
    a.paint(a.poly([(19, 52.4), (48, 52.4), (48, 56), (19, 56)]), mat((150, 152, 160)), 1.0, clip=cov)
    # the alpine house: yellow upper floor, cream ground floor, dark wooden gable roof, balcony (no sign, no lettering)
    a.paint(a.poly([(22, 38), (45, 38), (45, 52.4), (22, 52.4)]), mat((244, 186, 24)), 1.0, clip=cov)       # yellow walls
    a.paint(a.poly([(22, 46.4), (45, 46.4), (45, 52.4), (22, 52.4)]), mat((238, 234, 218)), 1.0, clip=cov)   # cream ground floor
    a.paint(a.poly([(19.6, 38.6), (33.5, 27.6), (47.4, 38.6), (47.4, 40), (19.6, 40)]), mat((74, 48, 36)), 1.0, clip=cov)  # roof
    a.paint(a.poly([(27.5, 38.6), (33.5, 33.4), (39.5, 38.6)]), mat((244, 186, 24)), 1.0, clip=cov)          # gable end under the roof
    a.paint(a.poly([(22.4, 38.6), (44.6, 38.6), (44.6, 40.4), (22.4, 40.4)]), mat((176, 128, 72)), 1.0, clip=cov)   # wooden balcony
    for wx in (24.2, 31.4, 38.6):                                                   # windows with white frames
        a.paint(a.rrect(wx, 41.2, 4.4, 3.6, 0.3), mat((248, 248, 244)), 1.0, clip=cov)
        a.paint(a.rrect(wx + 0.6, 41.8, 3.2, 1.7, 0.2), mat((226, 228, 232)), 1.0, clip=cov)   # roller shutter
        a.paint(a.rrect(wx + 0.6, 43.5, 3.2, 0.9, 0.2), mat((96, 130, 170)), 1.0, clip=cov)
    a.paint(a.poly([(22, 46.4), (45, 46.4), (45, 47.8), (22, 47.8)]), mat((214, 206, 182)), 1.0, clip=cov)   # awning
    a.paint(a.rrect(24.4, 48, 18.4, 4.2, 0.3), mat((70, 96, 120)), 1.0, clip=cov)                            # glass front
    a.paint(a.strip([(33.6, 48), (33.6, 52.2)], 0.5, False), mat((232, 232, 228)), 0.9, clip=cov)            # door gap
    # the team: a few white figures in front (doctor on the right of the group, a little taller; deliberately not symmetric)
    for fx, h in ((27.6, 3.2), (31.0, 3.2), (34.6, 4.0)):
        a.paint(a.rrect(fx - 0.8, 53.2 - h + 1.2, 1.7, h, 0.5), mat((252, 252, 252)), 1.0, clip=cov)
        a.paint(a.circle((fx, 53.2 - h + 0.4), 0.8), mat((236, 190, 150)), 1.0, clip=cov)
    # the title: two light bars on a darker band at the top (stands for the lettering)
    a.paint(a.rrect(19, 8, 29, 8.5, 1), mat((20, 30, 52)), 0.55, clip=cov)
    a.paint(a.strip([(22, 10.8), (44, 10.8)], 1.5, False), mat((252, 236, 190)), 0.95, clip=cov)
    a.paint(a.strip([(26, 13.9), (40, 13.9)], 1.0, False), mat((252, 236, 190)), 0.8, clip=cov)
    # cover edge and a glossy streak across the plastic
    a.paint(a.strip([(19, 8), (48, 8), (48, 56), (19, 56), (19, 8)], 0.5, False), mat((12, 14, 20)), 0.7)
    a.paint(a.poly([(22, 8), (26, 8), (21, 56), (19, 56), (19, 52)]), (255, 255, 255), 0.12, clip=cov)


ITEMS = {f.__name__: f for f in (pie, chicken_leg, crank, gear, meat_hook, lantern, feather, crest, crest_a, crest_b,
                                 crest_c, rubber_duck, moldy_sandwich, dented_crown, left_gauntlet, stern_portrait,
                                 single_sock, usb_cable, energy_drink_can, coffee_cup, visitor_badge, salt_shaker,
                                 pewter_mug, firewood, lighter, fuel_can, first_aid_kit, cola_bottle, chips_bag, gummy_bears, herb_lemonade, folding_chair,
                                 crumpled_note, medicine_ball, wax_tube, dvd_case)}   # stone_pig is NOT listed: the real picture comes from Gemini (cut_stone_pig.py)


def main(out_dir, ids):
    os.makedirs(out_dir, exist_ok=True)
    for name in ids or ITEMS:
        a = Art()
        ITEMS[name](a)
        img = a.result()
        for size in (64, 32):
            small = cv2.resize(img, (size, size), interpolation=cv2.INTER_AREA)
            cv2.imwrite(os.path.join(out_dir, f'{name}_{size}.png'), np.clip(small, 0, 255).astype(np.uint8))


if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2:])
