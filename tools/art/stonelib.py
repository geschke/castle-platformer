"""Small drawing helpers for stone props (cartoon style: dark outline, cel shading, mottled stone).
Coordinates are in 2x sprite pixels; everything is drawn SS times larger and scaled down at the end."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops

SS = 4
OUTLINE = (34, 30, 40)
STONE = (158, 151, 138)
STONE_HI = (196, 189, 172)
STONE_LO = (104, 100, 100)
MOSS = (110, 138, 90)


def catmull(pts, n=12, closed=False):
    P = list(pts)
    if closed:
        P = [P[-1]] + P + [P[0], P[1]]
    else:
        P = [P[0]] + P + [P[-1]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    out.append(P[-2])
    return out


def resample(path, step=1.5):
    """Equidistant points along a polyline."""
    out = [path[0]]
    acc = 0.0
    for a, b in zip(path, path[1:]):
        d = math.dist(a, b)
        if d == 0:
            continue
        pos = step - acc
        while pos <= d:
            t = pos / d
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            pos += step
        acc = d - (pos - step)
    out.append(path[-1])
    return out


class Sheet:
    def __init__(self, w, h, seed=1):
        self.w, self.h = w, h
        self.W, self.H = w * SS, h * SS
        self.img = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))
        self.rng = np.random.default_rng(seed)
        self._noise = {}

    # ---- masks -------------------------------------------------------
    def _new(self):
        return Image.new("L", (self.W, self.H), 0)

    def poly(self, pts, smooth=False, closed=True, n=10):
        if smooth:
            pts = catmull(pts, n=n, closed=closed)
        m = self._new()
        ImageDraw.Draw(m).polygon([(x * SS, y * SS) for x, y in pts], fill=255)
        return m

    def ellipse(self, cx, cy, rx, ry, ang=0.0):
        pts = []
        ca, sa = math.cos(math.radians(ang)), math.sin(math.radians(ang))
        for i in range(72):
            t = i / 72 * 2 * math.pi
            x, y = rx * math.cos(t), ry * math.sin(t)
            pts.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
        return self.poly(pts)

    def tube(self, path, radii, step=1.2):
        """Union of circles along a smooth path; radii is interpolated along the path."""
        pl = resample(catmull(path, n=14), step)
        rs = np.interp(np.linspace(0, 1, len(pl)), np.linspace(0, 1, len(radii)), radii)
        m = self._new()
        d = ImageDraw.Draw(m)
        for (x, y), r in zip(pl, rs):
            d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=255)
        return m, pl, rs

    def union(self, *ms):
        out = ms[0]
        for m in ms[1:]:
            out = ImageChops.lighter(out, m)
        return out

    def dilate(self, m, r):
        k = int(round(r * SS)) * 2 + 1
        if k <= 1:
            return m
        return m.filter(ImageFilter.MaxFilter(min(k, 31))) if k <= 31 else m.filter(ImageFilter.MaxFilter(31))

    def shift(self, m, dx, dy):
        return ImageChops.offset(m, int(dx * SS), int(dy * SS))

    # ---- texture -----------------------------------------------------
    def noise(self, key, scale, seed_off=0):
        k = (key, scale)
        if k in self._noise:
            return self._noise[k]
        rng = np.random.default_rng(hash(key) % 9999 + seed_off)
        a = rng.random((self.H, self.W)).astype(np.float32)
        im = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(scale * SS))
        b = np.asarray(im).astype(np.float32)
        b = (b - b.mean()) / (b.std() + 1e-6)
        self._noise[k] = b
        return b

    # ---- painting ----------------------------------------------------
    def fill(self, m, color, alpha=1.0):
        solid = Image.new("RGBA", (self.W, self.H), color + (255,))
        mm = m.point(lambda v: int(v * alpha))
        self.img.paste(solid, (0, 0), mm)

    def part(self, m, base=STONE, hi=STONE_HI, lo=STONE_LO, outline=1.6, band=3.0, tex=True, lichen=True, key="p"):
        """Outline, base color, top highlight band, bottom shadow band, mottling, lichen."""
        if outline:
            self.fill(self.dilate(m, outline), OUTLINE)
        self.fill(m, base)
        if tex:
            n = self.noise(key + "a", 2.2) * 0.6 + self.noise(key + "b", 6.0) * 0.4
            arr = np.asarray(self.img).astype(np.float32)
            mk = np.asarray(m).astype(np.float32)[..., None] / 255.0
            var = (n[..., None] * 9.0)
            arr[..., :3] = np.clip(arr[..., :3] + var * mk, 0, 255)
            self.img = Image.fromarray(arr.astype(np.uint8), "RGBA")
        top = ImageChops.subtract(m, self.shift(m, 0, band))
        bot = ImageChops.subtract(m, self.shift(m, 0, -band * 1.3))
        self.fill(top, hi, 0.75)
        self.fill(bot, lo, 0.8)
        if lichen:
            n = self.noise(key + "l", 5.0, 7)
            spots = Image.fromarray(((n > 1.25) * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(0.6 * SS))
            spots = ImageChops.multiply(spots, m)
            self.fill(spots, MOSS, 0.55)

    def line(self, pts, color, width, smooth=True, alpha=1.0):
        if smooth:
            pts = catmull(pts, n=10)
        m = self._new()
        d = ImageDraw.Draw(m)
        d.line([(x * SS, y * SS) for x, y in pts], fill=255, width=max(1, int(width * SS)), joint="curve")
        r = width * SS / 2
        for x, y in (pts[0], pts[-1]):
            d.ellipse([x * SS - r, y * SS - r, x * SS + r, y * SS + r], fill=255)
        self.fill(m, color, alpha)
        return m

    def dot(self, cx, cy, r, color):
        self.fill(self.ellipse(cx, cy, r, r), color)

    def finish(self):
        img2 = self.img.resize((self.w, self.h), Image.LANCZOS)
        img1 = img2.resize((self.w // 2, self.h // 2), Image.LANCZOS)
        return img2, img1


def flip(img):
    return img.transpose(Image.FLIP_LEFT_RIGHT)


def over(bg, fg, xy):
    bg.alpha_composite(fg, xy)
