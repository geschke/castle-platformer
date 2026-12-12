"""Image quilting (Efros/Freeman) with minimum-cut seams: builds a big texture from small photo crops."""
import cv2
import numpy as np


def _min_cut_vertical(err):
    """err: (h, w). Returns bool mask (h, w): True = take NEW pixels (right of seam)."""
    h, w = err.shape
    cost = err.copy()
    for y in range(1, h):
        prev = cost[y - 1]
        left = np.concatenate([[np.inf], prev[:-1]])
        right = np.concatenate([prev[1:], [np.inf]])
        cost[y] += np.minimum(np.minimum(left, prev), right)
    mask = np.zeros((h, w), bool)
    x = int(np.argmin(cost[-1]))
    for y in range(h - 1, -1, -1):
        mask[y, x:] = True
        if y > 0:
            lo = max(x - 1, 0)
            hi = min(x + 2, w)
            x = lo + int(np.argmin(cost[y - 1, lo:hi]))
    return mask


def quilt(sources, out_w, out_h, block=48, overlap=14, seed=1, tol=0.12):
    rng = np.random.default_rng(seed)
    step = block - overlap
    nx = (out_w - overlap) // step + 1
    ny = (out_h - overlap) // step + 1
    W = nx * step + overlap
    H = ny * step + overlap
    out = np.zeros((H, W, 3), np.float32)
    srcs = [s.astype(np.float32) for s in sources]
    for j in range(ny):
        for i in range(nx):
            y0, x0 = j * step, i * step
            # build template with mask of the overlap area
            templ = np.zeros((block, block, 3), np.float32)
            mask = np.zeros((block, block), np.float32)
            if i > 0:
                templ[:, :overlap] = out[y0:y0 + block, x0:x0 + overlap]
                mask[:, :overlap] = 1
            if j > 0:
                templ[:overlap, :] = out[y0:y0 + overlap, x0:x0 + block]
                mask[:overlap, :] = 1
            cands = []
            for si, s in enumerate(srcs):
                if i == 0 and j == 0:
                    ys = rng.integers(0, s.shape[0] - block)
                    xs = rng.integers(0, s.shape[1] - block)
                    cands.append((0.0, si, ys, xs))
                    continue
                m3 = np.dstack([mask] * 3)
                res = cv2.matchTemplate(s, templ, cv2.TM_SQDIFF, mask=m3)
                res = np.nan_to_num(res, nan=1e30, posinf=1e30)
                lo = max(float(res.min()), 0.0)
                res = np.maximum(res, 0.0)
                ys, xs = np.where(res <= lo * (1 + tol) + 1e-3)
                if len(ys) > 60:
                    sel = rng.choice(len(ys), 60, replace=False)
                    ys, xs = ys[sel], xs[sel]
                for yy, xx in zip(ys, xs):
                    cands.append((float(res[yy, xx]), si, int(yy), int(xx)))
            best = min(c[0] for c in cands)
            pool = [c for c in cands if c[0] <= best * (1 + tol) + 1e-3]
            _, si, ys, xs = pool[rng.integers(len(pool))]
            patch = srcs[si][ys:ys + block, xs:xs + block].copy()
            take = np.ones((block, block), bool)
            if i > 0:
                e = ((patch[:, :overlap] - templ[:, :overlap]) ** 2).sum(2)
                m = _min_cut_vertical(e)
                take[:, :overlap] &= m
            if j > 0:
                e = ((patch[:overlap, :] - templ[:overlap, :]) ** 2).sum(2)
                m = _min_cut_vertical(e.T).T
                take[:overlap, :] &= m
            region = out[y0:y0 + block, x0:x0 + block]
            region[take] = patch[take]
    return np.clip(out[:out_h, :out_w], 0, 255).astype(np.uint8)
