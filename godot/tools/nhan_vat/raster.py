"""Vẽ tam giác theo tọa độ uv ra bản đồ: mỗi điểm ảnh thuộc tam giác nào, ở đâu trong tam giác."""
import numpy as np

def raster(uv, tri, w, h=None):
    """uv gốc trên (0..1). Trả về (chỉ số tam giác hoặc -1, trọng số hai đỉnh đầu, số lần bị vẽ)."""
    h = h or w
    ids = np.full((h, w), -1, np.int32)
    bary = np.zeros((h, w, 2), np.float32)
    cnt = np.zeros((h, w), np.uint16)
    P = uv * [w, h] - .5
    for t, (a, b, c) in enumerate(tri):
        A, B, C = P[a], P[b], P[c]
        x0, x1 = max(int(np.floor(min(A[0], B[0], C[0]))), 0), min(int(np.ceil(max(A[0], B[0], C[0]))), w - 1)
        y0, y1 = max(int(np.floor(min(A[1], B[1], C[1]))), 0), min(int(np.ceil(max(A[1], B[1], C[1]))), h - 1)
        if x1 < x0 or y1 < y0:
            continue
        d = (B[0] - A[0]) * (C[1] - A[1]) - (C[0] - A[0]) * (B[1] - A[1])
        if abs(d) < 1e-9:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        v = ((X - A[0]) * (C[1] - A[1]) - (C[0] - A[0]) * (Y - A[1])) / d
        u = ((B[0] - A[0]) * (Y - A[1]) - (X - A[0]) * (B[1] - A[1])) / d
        m = (u >= -1e-4) & (v >= -1e-4) & (u + v <= 1.0001)
        s = ids[y0:y1 + 1, x0:x1 + 1]
        s[m] = t
        q = bary[y0:y1 + 1, x0:x1 + 1]
        q[m, 0], q[m, 1] = (1 - u - v)[m], v[m]
        cnt[y0:y1 + 1, x0:x1 + 1][m] += 1
    return ids, bary, cnt

def sample(attr, tri, ids, bary):
    t = tri[np.maximum(ids, 0)]
    b0, b1 = bary[..., :1], bary[..., 1:]
    o = attr[t[..., 0]] * b0 + attr[t[..., 1]] * b1 + attr[t[..., 2]] * (1 - b0 - b1)
    o[ids < 0] = 0
    return o

def grow(img, mask, n=8):  # loang màu ra ngoài mép uv để không lộ đường nối
    img, mask = img.astype(np.float32).copy(), mask.copy()
    if img.ndim == 2:
        return grow(img[..., None], mask, n)[..., 0]
    for _ in range(n):
        acc, k = np.zeros_like(img), np.zeros(mask.shape, np.float32)
        for ax, s in ((0, 1), (0, -1), (1, 1), (1, -1)):
            m = np.roll(mask, s, ax)
            acc += np.roll(img, s, ax) * m[..., None]
            k += m
        new = ~mask & (k > 0)
        img[new] = acc[new] / k[new][:, None]
        mask |= new
    return img
