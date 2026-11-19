"""Small image helpers for making seamless tile textures from photos."""
import cv2
import numpy as np


def load(path):
    img = cv2.imread(path)
    if img is None:
        raise FileNotFoundError(path)
    return img


def flatten_light(img, sigma_frac=0.18, strength=1.0):
    """Remove large-scale lighting by dividing the luminance by its blurred version."""
    lab = cv2.cvtColor(img, cv2.COLOR_BGR2LAB).astype(np.float32)
    L = lab[..., 0]
    sigma = max(img.shape[:2]) * sigma_frac
    blur = cv2.GaussianBlur(L, (0, 0), sigma)
    mean = float(L.mean())
    L2 = L / np.maximum(blur, 1.0) * mean
    lab[..., 0] = L * (1 - strength) + L2 * strength
    # flatten colour casts too
    for c in (1, 2):
        ch = lab[..., c]
        b = cv2.GaussianBlur(ch, (0, 0), sigma)
        lab[..., c] = ch - (b - 128.0) * strength
    lab = np.clip(lab, 0, 255).astype(np.uint8)
    return cv2.cvtColor(lab, cv2.COLOR_LAB2BGR)


def periodic_component(img):
    """Moisan periodic+smooth decomposition: returns a seamlessly tileable image."""
    u = img.astype(np.float64)
    out = np.zeros_like(u)
    h, w = u.shape[:2]
    q = np.arange(h).reshape(-1, 1)
    r = np.arange(w).reshape(1, -1)
    denom = 2 * np.cos(2 * np.pi * q / h) + 2 * np.cos(2 * np.pi * r / w) - 4
    denom[0, 0] = 1
    for c in range(u.shape[2]):
        ch = u[..., c]
        v = np.zeros_like(ch)
        d = ch[-1, :] - ch[0, :]
        v[0, :] += d
        v[-1, :] -= d
        d = ch[:, -1] - ch[:, 0]
        v[:, 0] += d
        v[:, -1] -= d
        vh = np.fft.fft2(v)
        sh = vh / denom
        sh[0, 0] = 0
        s = np.real(np.fft.ifft2(sh))
        out[..., c] = ch - s
    return np.clip(out, 0, 255).astype(np.uint8)


def wrap_resize(img, size):
    """Downscale a tileable image while keeping it tileable (resize 3x3 tiling, take centre)."""
    h, w = img.shape[:2]
    big = np.tile(img, (3, 3, 1))
    f = size / h
    big = cv2.resize(big, None, fx=f, fy=f, interpolation=cv2.INTER_AREA)
    s = size
    return big[s:2 * s, s:2 * s]


def saturate(img, f):
    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV).astype(np.float32)
    hsv[..., 1] = np.clip(hsv[..., 1] * f, 0, 255)
    return cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2BGR)


def levels(img, lo=0.0, hi=1.0, gamma=1.0):
    x = img.astype(np.float32) / 255.0
    x = np.clip((x - lo) / (hi - lo), 0, 1) ** gamma
    return (x * 255).astype(np.uint8)


def tiled_filter(img, fn):
    """Apply a filter on a 3x3 tiling so that seams stay seamless, return centre."""
    h, w = img.shape[:2]
    big = np.tile(img, (3, 3, 1))
    out = fn(big)
    return out[h:2 * h, w:2 * w]


def quantize(img, k=14):
    z = img.reshape(-1, 3).astype(np.float32)
    crit = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 12, 1.0)
    _, lab, cen = cv2.kmeans(z, k, None, crit, 2, cv2.KMEANS_PP_CENTERS)
    return cen[lab.flatten()].reshape(img.shape).astype(np.uint8)
