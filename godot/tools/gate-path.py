#!/usr/bin/env python3
"""Lối đi bộ way/85704817 trên quảng trường Xanh: nắn sang phía đài phun để vòng qua bệ chân Nam của cổng vòm và bồn cây dưới cột trắng.

Tim OSM chạy xuyên qua hai vật này. Vị trí cổng, cột là ESTIMATED (ảnh Esri + ảnh chụp), hai nguồn lệch nhau khoảng 1–2 m,
nên chỉ dời phần HIỂN THỊ của lối đi (tối đa SHIFT m); điểm OSM gốc giữ ở `osmPoints`.

Chạy: python3 tools/gate-path.py   (trước bake-roads.mjs; chạy một mình cũng được vì tự sửa luôn road_profiles.json và roads.png)
"""
import json, os
import numpy as np
from PIL import Image

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
WAY = "way/85704817:0"
SHIFT = 1.9  # m về phía đài phun
RAMP = [(24.0, 0.0), (35.5, 1.0), (51.0, 1.0), (62.5, 0.0)]  # m dọc lối đi tính từ góc CORNER -> phần của SHIFT
CORNER = 1  # điểm OSM ở góc phía nam sân, đoạn sau nó chạy dọc cổng
CLASS_PATH = 2


def load(name):
    return json.load(open(os.path.join(HERE, name), encoding="utf-8"))


def arc(p):
    return np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]


def bend(line, start):
    """Dời các điểm (N, 2) sang phải hướng đi theo RAMP, vào ra êm."""
    s = arc(line) - start
    k = np.interp(s, [a for a, _ in RAMP], [b for _, b in RAMP])
    k = k * k * (3 - 2 * k)
    t = np.gradient(line, axis=0)
    t /= np.hypot(*t.T)[:, None]
    return line + np.c_[t[:, 1], -t[:, 0]] * (k * SHIFT)[:, None]


def dense(pts, step):
    out = [pts[0]]
    for a, b in zip(pts[:-1], pts[1:]):
        n = max(1, int(np.ceil(np.hypot(*(b - a)) / step)))
        out += [a + (b - a) * i / n for i in range(1, n + 1)]
    return np.array(out)


def seg_distance(X, Z, pts):
    d = np.full(X.shape, 1e9)
    for a, b in zip(pts[:-1], pts[1:]):
        v = b - a
        t = np.clip(((X - a[0]) * v[0] + (Z - a[1]) * v[1]) / max(v @ v, 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(X - a[0] - t * v[0], Z - a[1] - t * v[1]))
    return d


def main():
    layers = load("focus_layers.json")
    road = next(r for r in layers["roads"] if r["id"] == WAY)
    osm = np.array(road.setdefault("osmPoints", road["points"]), float)
    old = np.array(road["points"], float)
    start = arc(osm)[CORNER]
    fine = dense(osm, 1.0)
    new = bend(fine, start)
    moved = np.hypot(*(new - fine).T) > 0.01
    keep = moved | np.isin(np.arange(len(fine)), [int(np.argmin(np.hypot(*(fine - p).T))) for p in osm])
    # Góc nhỏ ở cuối sân nằm trong đoạn đã dời: đường cong thay cho góc.
    road["points"] = [[round(float(a), 2), round(float(b), 2)] for a, b in new[keep]]
    road["pointsSource"] = "Nắn tối đa %.1f m quanh chân cổng vòm (tools/gate-path.py); điểm OSM gốc ở osmPoints" % SHIFT
    json.dump(layers, open(os.path.join(HERE, "focus_layers.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

    # Hồ sơ cao độ: rải lại theo tim mới, cao độ nội suy theo quãng đường (sân phẳng 3,0 m).
    prof = load("road_profiles.json")
    p = np.array(prof[WAY], float)
    line = np.array(road["points"], float)
    q = dense(line, 1.0)
    h = np.interp(arc(q) / arc(q)[-1], arc(p[:, :2]) / arc(p[:, :2])[-1], p[:, 2])
    prof[WAY] = [[round(float(a), 2), round(float(b), 2), round(float(c), 3)] for (a, b), c in zip(q, h)]
    json.dump(prof, open(os.path.join(HERE, "road_profiles.json"), "w"))

    # Ảnh trường khoảng cách: chỉ tô lại điểm ảnh của lối đi bộ quanh đoạn vừa dời.
    meta = load("roads_tex.json")
    R = meta["range"]
    path = os.path.join(HERE, "roads.png")
    im = np.array(Image.open(path))
    lo, hi = np.minimum(old.min(0), line.min(0)) - R - 2, np.maximum(old.max(0), line.max(0)) + R + 2
    c0, c1 = int(lo[0] - meta["west"]), int(hi[0] - meta["west"])
    r0, r1 = int(meta["north"] - hi[1]), int(meta["north"] - lo[1])
    X, Z = np.meshgrid(meta["west"] + np.arange(c0, c1) + 0.5, meta["north"] - np.arange(r0, r1) - 0.5)
    was = seg_distance(X, Z, old) - road["width"] / 2
    now = seg_distance(X, Z, line) - road["width"] / 2
    best, cls = np.full(X.shape, float(R)), np.full(X.shape, -1)
    for r in layers["roads"]:
        pts = np.array(r["points"], float)
        if (pts.max(0) < lo - 10).any() or (pts.min(0) > hi + 10).any():
            continue
        d = seg_distance(X, Z, pts) - r["width"] / 2
        near = d < best
        best[near] = d[near]
        cls[near] = CLASS_PATH if r["id"] == WAY else 100
    win = im[r0:r1, c0:c1]
    had = (0.5 + was / (2 * R)) * 255
    mine = (np.abs(had - win[..., 0]) < 1.5) & (win[..., 3] == CLASS_PATH * 32 + 10) & (was < R)  # đang là của lối này
    blank = win[..., 0] == 255
    todo = (mine | blank) & (np.minimum(was, now) < R) & (np.abs(was - now) > 0.01) & (cls < 100)
    win[..., 0][todo] = np.clip(np.round((0.5 + best / (2 * R)) * 255), 0, 255)[todo]
    win[..., 1][todo], win[..., 2][todo], win[..., 3][todo] = 255, 0, CLASS_PATH * 32 + 10
    Image.fromarray(im).save(path)
    print("dời %.2f m, %d điểm ảnh tô lại" % (np.hypot(*(new - fine).T).max(), int(todo.sum())))


if __name__ == "__main__":
    main()
