#!/usr/bin/env python3
"""Trường mầm non, tiểu học, THCS còn thiếu trên đảo Cát Bà (14 cơ sở): nền sân, ngõ vào, hàng rào, nhà hàng xóm -> data/more_schools*, data/civic_truong_*

Chạy ở thư mục godot, SAU CÙNG (sau khe_sau.py, amatina.py, small_man_bar.py):  python3 tools/more_schools.py   (numpy, scipy, shapely, pillow; khoảng nửa phút; chạy lại nhiều lần không đổi thêm).

VERIFIED: vị trí 14 cơ sở, hình bao và màu từng mái, sân, cổng, sân bóng (Esri z18; OSM, Overture); tên trường theo thông báo sắp xếp trường học của đặc khu Cát Hải (8/2026) và trang web các trường;
số tầng, màu tường, kiểu cổng, biển tên của Sơn Ca cơ sở 2, Hoàng Thanh Loan, Sao Biển, Hiền Hào, Phù Long, Việt Hải (ảnh chụp, chỉ xem).
ESTIMATED: cao độ nền, chiều cao tầng, mặt sau; Sơn Ca cơ sở 1 (xác định qua sân và dãy nhà trên ảnh vệ tinh), Chu Văn An, Hà Sen, Khe Sâu, Gia Luận chưa có ảnh mặt đất nên màu tường, cổng lấy theo các trường cùng loại.
TRANG TRÍ: đồ chơi, cây, bồn hoa, người. Chưa rõ vị trí nên không dựng: Sơn Ca cơ sở 3 và 4, mầm non Việt Hải.
File chung có sửa: cây và đồ ven đường nằm trên sân (coast_trees, island_trees, gia_luan_trees, coast_items, island_items_*, gia_luan_items_c), chỗ mở lề trước cổng (mouthL, mouthR trong coast_road.json, island_road.json).
Mặt bằng: tools/more_schools_plan.py.
"""
import json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
from shapely import contains_xy, distance, points, prepare
from shapely.geometry import LineString, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "esri"))
import civic
from more_schools_plan import SITES

J, P_ = civic.J, civic.P_
ROOT = os.path.join(HERE, "..", "..")
DROP = 0.10     # lưới đất nằm dưới mặt lát chừng này
S3 = 3.75
t = J("manifest.json")["terrain"]
W, N = t["origin"]
WD, HT = t["width"], t["height"]
dem = np.maximum(np.fromfile(P_("elevation.f32"), "<f4").reshape(HT, WD), 0).astype(float)


def rnd(a, k=2):
    return np.round(np.asarray(a, float), k).tolist()


def block_ring(b):
    a, c = np.array(b["a"], float), np.array(b["b"], float)
    u = (c - a) / np.hypot(*(c - a)); n = np.array([u[1], -u[0]])
    return Polygon([a, c, c - n * b["d"], a - n * b["d"]])


def gate_line(g):
    p, o = np.array(g[0], float), np.array(g[1], float); o /= np.hypot(*o)
    s = np.array([-o[1], o[0]])
    return p, o, s


# ---------- mặt đất đang có ----------
CELL = {}
for name in ("coast", "island", "gia_luan", "khe_sau", "amatina"):
    c = np.fromfile(P_(name + "_cells.i16"), "<i2").reshape(-1, 2)
    h = np.fromfile(P_(name + "_ground.f32"), "<f4").reshape(-1, 9, 9)
    m = np.fromfile(P_(name + "_mask.u8"), "u1").reshape(-1, 9, 9, 6)
    for k, ij in enumerate(c): CELL[tuple(ij)] = (h[k], m[k])


def ground(x, z):
    fi, fj = (x - W) / 30 - .5, (N - z) / 30 - .5
    i, j = int(math.floor(fi)), int(math.floor(fj)); u, v = fi - i, fj - j
    if (i, j) in CELL:
        h = CELL[(i, j)][0]; a, b = min(int(u * 8), 7), min(int(v * 8), 7)
        return float(civic.tri(h[b, a], h[b, a + 1], h[b + 1, a], h[b + 1, a + 1], u * 8 - a, v * 8 - b))
    return float(civic.tri(dem[j, i], dem[j, i + 1], dem[j + 1, i], dem[j + 1, i + 1], u, v))


# ---------- đường đang có ----------
P3 = lambda p: np.array(p, float).reshape(-1, 3)
FILES = {k: J(k + "_road.json") for k in ("coast", "island", "gia_luan")}
MAIN, SIDE = {}, {}
MAIN["main"] = (P3(FILES["coast"]["main"]), FILES["coast"]["half"] + np.array(FILES["coast"]["wide"], float), FILES["coast"])
for a in FILES["island"]["arms"]: MAIN["isl-" + a["name"]] = (P3(a["main"]), a["half"] + np.array(a["wide"], float), a)
for a in FILES["gia_luan"]["arms"]: MAIN["gl-" + a["name"]] = (P3(a["main"]), a["half"] + np.array(a["wide"], float), a)
for f, k in (("coast", "c:"), ("island", "i:"), ("gia_luan", "g:")):
    for r in FILES[f]["side"]: SIDE[k + r["id"]] = (P3(r["p"]), np.full(len(r["p"]) // 3, float(r.get("w", 4)) / 2), None)
ROADS = {**MAIN, **SIDE}


def road_near(key, p, o):
    """Mép đường gần cổng: (điểm mép, cao độ, chỉ số, bên trái?)."""
    if key == "main" or key.startswith("isl"): sel = {key: ROADS[key]}
    else: sel = {key: ROADS[key]}
    q, half, _ = sel[key]
    best = None
    for k in range(len(q) - 1):
        a, b = q[k], q[k + 1]; d = b[:2] - a[:2]; L = d @ d
        if L < 1e-6: continue
        s = np.clip((p - a[:2]) @ d / L, 0, 1); c = a + (b - a) * s
        e = np.hypot(*(c[:2] - p))
        if best is None or e < best[0]: best = (e, c, half[k], k, d / math.sqrt(L))
    e, c, h, k, d = best
    n = (p - c[:2]) / e
    return c[:2] + n * (h - .15), c[2], k, d[0] * n[1] - d[1] * n[0] > 0, e, h


def walk3(p, gap=2.0):
    p = np.asarray(p, float); s = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]
    n = max(2, int(round(s[-1] / gap)) + 1); u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, p[:, k]) for k in range(p.shape[1])], 1), u, s


def lay(lane, done):
    """Tim ngõ có cao độ: theo đất làm mượt, qua các điểm ghim; dốc tối đa 14 %."""
    raw = lane["p"]
    xy = np.array([q[:2] for q in raw], float)
    q, u, s = walk3(xy)
    if len(raw) > 3:
        for k in (0, 1): q[1:-1, k] = gaussian_filter1d(q[:, k], 1.4, mode="nearest")[1:-1]
    g = np.array([ground(*c) for c in q]); g = gaussian_filter1d(g, 4 if len(q) > 12 else 1, mode="nearest")
    pin_s, pin_d = [], []
    for k, c in enumerate(raw):
        y = c[2]
        if y == "nhanh":
            y = min(((np.hypot(*(r[:, :2] - xy[k]).T).min(), r[np.hypot(*(r[:, :2] - xy[k]).T).argmin(), 2]) for r in done))[1]
        if y is not None: pin_s.append(s[k]); pin_d.append(y - np.interp(s[k], u, g))
    if pin_s:
        g = g + np.interp(u, pin_s, pin_d)
    for _ in range(3):
        for r in (range(1, len(q)), range(len(q) - 2, -1, -1)):
            for k in r:
                p = k - 1 if r.step > 0 else k + 1
                if any(abs(u[k] - a) < .6 for a in pin_s): continue
                m = .14 * abs(u[k] - u[p]); g[k] = np.clip(g[k], g[p] - m, g[p] + m)
    return np.c_[q, g]


def solve(H0, T, fixed, reach):
    D = np.where(np.isnan(T), 0, T - H0)
    idx = np.full(H0.shape, -1); fr = np.argwhere(~fixed); idx[~fixed] = np.arange(len(fr))
    rows, cols, vals, rhs = [], [], [], np.zeros(len(fr)); sink = (S3 / reach) ** 2
    for n, (j, i) in enumerate(fr):
        rows.append(n); cols.append(n); vals.append(4 + sink)
        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            k = idx[j + dj, i + di]
            if k >= 0: rows.append(n); cols.append(k); vals.append(-1)
            else: rhs[n] += D[j + dj, i + di]
    D[~fixed] = spsolve(coo_matrix((vals, (rows, cols))).tocsc(), rhs)
    return H0 + D


def village(group, out, taken, clear):
    """Nền 3,75 m cho các trường ngoài thị trấn; `group`: các trường sát nhau giải chung."""
    pads = [(Polygon(r), y, s) for s in group for r, y in s["pads"]]
    lanes, geo = [], []
    for s in group:
        g = s["gate"]; p, o, side = gate_line(g); L = s["pads"][0][1]
        if "ramp" in s:
            e, y, k, left, d, h = road_near(s["ramp"]["road"], p, o)
            w = 0. if s["ramp"]["road"] not in MAIN else (3.5 if s["ramp"]["road"] == "main" else 2.5)     # miệng đường đã rải tới đây (coast_road.gd, island_road.gd)
            n = (p - e) / np.hypot(*(p - e)); e = e + n * w; y -= .03 * (w > 0) - .008
            q = p - o * (max(1.2, (y - L) / .11 - (d - h - w)) if y > L else .5)     # đường cao hơn sân: dốc kéo vào trong cổng
            lanes.append((dict(w=g[2] + .4, stub=True, site=s["id"]), np.array([[*e, y], [*(e + (q - e) * .5), y + (L - y) * .5], [*q, L + .012]])))
            d -= w
            print("   %s: cổng cách tim đường %.1f m (nửa mặt %.1f), đường %.2f, sân %.2f, dốc %.0f %%" % (s["id"], d, h, y, L, 100 * abs(L - y) / np.hypot(*(q - e))))
            if s["ramp"]["road"] in MAIN:
                rd = MAIN[s["ramp"]["road"]][2]; m = rd["mouthL" if left else "mouthR"]
                print("      kiểu lề", rd["kindL" if left else "kindR"][k])
                for a in range(k - 1, k + 3): m[a] = 1
        for l in s.get("lanes", []):
            if l.get("stub"):
                q = np.array([[c[0], c[1], 0] for c in l["p"]]); ys = []
                for c in l["p"]:
                    y = c[2]
                    if y is None:       # đầu nối vào ngõ đã có
                        near = min(((np.hypot(*(r[:, :2] - np.array(c[:2])).T).min(), r[np.hypot(*(r[:, :2] - np.array(c[:2])).T).argmin(), 2]) for r in [x[1] for x in lanes] + [v[0] for v in ROADS.values()]))
                        y = near[1] + .004
                    ys.append(y)
                q[:, 2] = ys
                m_ = (q[0] + q[-1]) / 2
                lanes.append((dict(w=l["w"], stub=True, site=s["id"]), np.array([q[0], m_, q[-1]])))
            else:
                lanes.append((dict(w=l["w"], dash=l.get("dash", False), site=s["id"]), lay(l, [x[1] for x in lanes])))
    strips = [LineString(q[:, :2]).buffer(m["w"] / 2, cap_style="flat") for m, q in lanes]
    occ = unary_union([p for p, _, _ in pads] + strips); prepare(occ)
    x0, z0, x1, z1 = occ.buffer(26).bounds
    i0, i1 = int((x0 - W) / 30 - .5), int((x1 - W) / 30 - .5) + 1
    j0, j1 = int((N - z1) / 30 - .5), int((N - z0) / 30 - .5) + 1
    sel = np.zeros((j1 - j0, i1 - i0), bool)
    wide = unary_union([p.buffer(18) for p, _, _ in pads] + [s.buffer(7) for s in strips]); prepare(wide)
    for j in range(j0, j1):
        for i in range(i0, i1):
            sel[j - j0, i - i0] = wide.intersects(box(W + (i + .5) * 30, N - (j + 1.5) * 30, W + (i + 1.5) * 30, N - (j + .5) * 30))
    ny, nx = sel.shape[0] * 8 + 1, sel.shape[1] * 8 + 1
    X, Z = np.meshgrid(W + (i0 + .5) * 30 + np.arange(nx) * S3, N - (j0 + .5) * 30 - np.arange(ny) * S3)
    H0, M, old = np.zeros((ny, nx)), np.zeros((ny, nx, 6), "u1"), np.zeros((ny, nx), bool)
    u_, v_ = np.meshgrid(np.arange(9) / 8, np.arange(9) / 8)
    for pas in (0, 1):
        for j in range(j0, j1):
            for i in range(i0, i1):
                s = np.s_[(j - j0) * 8:(j - j0) * 8 + 9, (i - i0) * 8:(i - i0) * 8 + 9]
                have = CELL.get((i, j))
                if pas == 0 and have is None:
                    q = dem[j:j + 2, i:i + 2]; H0[s] = civic.tri(q[0, 0], q[0, 1], q[1, 0], q[1, 1], u_, v_)
                elif pas == 1 and have is not None:
                    H0[s], M[s] = have; old[s] = True
    P = points(X, Z)
    full = np.kron(sel, np.ones((8, 8), bool)); cnt = np.zeros((ny, nx), int)
    for a, b in ((0, 0), (0, 1), (1, 0), (1, 1)): cnt[a:ny - 1 + a, b:nx - 1 + b] += full
    inside = cnt == 4
    dm = np.full((ny, nx), np.inf)              # tới mép đường đang có
    for q, half, _ in ROADS.values():
        if q[:, 0].max() < X.min() - 30 or q[:, 0].min() > X.max() + 30 or q[:, 1].max() < Z.min() - 30 or q[:, 1].min() > Z.max() + 30: continue
        qq = walk3(np.c_[q, half], 1.5)[0]
        d, k = cKDTree(qq[:, :2]).query(np.stack([X, Z], -1)); dm = np.minimum(dm, d - qq[k, 3])
    T = np.full((ny, nx), np.nan)
    dr = np.full((ny, nx), np.inf)
    for m, q in lanes:
        qq = walk3(q, 1.0)[0]; d, k = cKDTree(qq[:, :2]).query(np.stack([X, Z], -1)); e = d - m["w"] / 2
        a = (e < 2.7) & (e < dr) & (dm > 1.2); T[a] = qq[k[a], 2] - .13; dr = np.minimum(dr, e)
    for p, y, _ in pads[::-1]:
        a = (distance(P, p) < 2.7) & (dm > .6) & ~((dr < .3) & (distance(P, p) > .3)); T[a] = y - DROP
    fixed = ~inside | ~np.isnan(T) | (dm < 2.6)
    T[~inside] = np.nan
    H = solve(H0, T, fixed, 12.0)
    for m, q in lanes:                          # tam giác đất không trồi qua mặt ngõ
        qq = walk3(q, 1.0)[0]; n = np.gradient(qq[:, :2], axis=0); n = np.stack([-n[:, 1], n[:, 0]], -1) / np.maximum(np.hypot(*n.T), 1e-6)[:, None]
        for o in np.linspace(-1, 1, 5) * (m["w"] / 2 + .2):
            g = qq[:, :2] + n * o; fi, fj = (g[:, 0] - X[0, 0]) / S3, (Z[0, 0] - g[:, 1]) / S3
            for k in range(len(qq)):
                a, b = int(fi[k]), int(fj[k]); tx, ty = fi[k] - a, fj[k] - b
                if not (0 <= a < nx - 1 and 0 <= b < ny - 1): continue
                over = float(civic.tri(H[b, a], H[b, a + 1], H[b + 1, a], H[b + 1, a + 1], tx, ty)) - (qq[k, 2] - .06)
                if over > .002:
                    for w in ((b, a) if tx + ty <= 1 else (b + 1, a + 1), (b, a + 1), (b + 1, a)):
                        if inside[w] and dm[w] > .8: H[w] -= over
    # ---------- nhà hàng xóm ----------
    reach = [(unary_union([Polygon(r) for r, _ in s["pads"]] + [st for (m, _), st in zip(lanes, strips) if m["site"] == s["id"]]), s["houses"]) for s in group if s.get("houses")]
    new = []
    blocked = unary_union([occ.buffer(.9)] + [LineString(q[:, :2]).buffer(float(h.max()) + .8) for q, h, _ in ROADS.values() if LineString(q[:, :2]).distance(occ) < 160]); prepare(blocked)
    for hid, name, ring in RAW:
        c = Point(ring.mean(0))
        if not any(z.distance(c) < d for z, d in reach): continue
        q = Polygon(ring).buffer(0)
        if q.is_empty or q.geom_type != "Polygon" or q.area < 14: continue
        area0 = q.area
        q = q.difference(blocked)
        near = [k for k in taken.query(q) if taken.geometries[k].intersects(q)] if not q.is_empty else []
        for k in near: q = q.difference(taken.geometries[k].buffer(.3, join_style=2))
        for _, r in new:
            if r.distance(q) < .3: q = q.difference(r.buffer(.3, join_style=2))
        if q.is_empty: continue
        q = max(getattr(q, "geoms", [q]), key=lambda g: g.area)
        q = q.buffer(-.6, join_style=2).buffer(.6, join_style=2).simplify(.15)
        if q.is_empty or q.geom_type != "Polygon" or q.area < max(14, area0 * .45): continue
        fi, fj = (np.array(q.exterior.coords)[:, 0] - W) / 30 - .5, (N - np.array(q.exterior.coords)[:, 1]) / 30 - .5
        r = np.array(q.exterior.coords); hs = [ground(*c) for c in r]
        if np.ptp(hs) > 5: continue
        new.append((hid, q))
    # ---------- mặt nạ ----------
    do = distance(P, occ); near = do < 26
    M[..., 2] = np.where(do < 2.2, 255, M[..., 2])
    M[..., 5] = np.where(distance(P, unary_union([p for p, _, _ in pads])) < 2.0, 255, M[..., 5])
    if new:
        dh = distance(P, unary_union([q for _, q in new]))
        M[..., 5] = np.where(dh < 1.9, 255, M[..., 5]); M[..., 2] = np.where(dh < 1.9, 255, M[..., 2])
    M[..., 1] = np.where(~old & near, np.maximum(M[..., 1], np.clip(1 - (do - 1) / 5, 0, 1) * 95), M[..., 1])
    gz, gx = np.gradient(H, S3); ln = np.sqrt(1 + gx ** 2 + gz ** 2)
    M[..., 3] = np.where(inside | ~old, np.round(127.5 - gx / ln * 127), M[..., 3]); M[..., 4] = np.where(inside | ~old, np.round(127.5 - gz / ln * 127), M[..., 4])
    cells = np.argwhere(sel); s = lambda c: np.s_[c[0] * 8:c[0] * 8 + 9, c[1] * 8:c[1] * 8 + 9]
    for c in cells: out["cells"].append((c[1] + i0, c[0] + j0)); out["h"].append(H[s(c)]); out["m"].append(M[s(c)])
    print("   ô 30 m %d, nền đổi %.1f..%.1f m, thêm %d nhà hàng xóm" % (len(cells), (H - H0).min(), (H - H0).max(), len(new)))
    for m, q in lanes:
        d = np.hypot(*np.diff(q[:, :2], axis=0).T); print("   ngõ %-22s %4.0f m, rộng %.1f, dốc nhất %.0f %%" % (m["site"], d.sum(), m["w"], 100 * np.abs(np.diff(q[:, 2]) / d).max()))
    clear.append(occ.buffer(1.8)); clear += [q.buffer(1.5) for _, q in new]
    solid_ = unary_union([occ.buffer(.7)] + [q.buffer(.4) for _, q in new])
    out["hard"].append(solid_); out["houses"] += new
    out["lanes"] += [dict(m, p=rnd(q, 3)) for m, q in lanes]

    def low(poly):          # nền ngoài hàng rào thấp nhất: chân tường xây tới đó
        r = np.array(poly.buffer(3.5).exterior.segmentize(3).coords); v = []
        for x, z in r:
            a, b = int(np.clip((x - X[0, 0]) / S3, 0, nx - 1)), int(np.clip((Z[0, 0] - z) / S3, 0, ny - 1)); v.append(H[b, a])
        return min(v)
    for p, y, s in pads: s.setdefault("low", []).append(round(float(low(p)), 2))


def town(s, base, out):
    ring = Polygon(s["ring"]); y = s["y"]; c = ring.centroid
    x0, z0 = base.x0 + 5 * round((ring.bounds[0] - 14 - base.x0) / 5), base.zt - 5 * round((base.zt - ring.bounds[1] + 14) / 5)
    x1, z1 = base.x0 + 5 * round((ring.bounds[2] + 14 - base.x0) / 5), base.zt - 5 * round((base.zt - ring.bounds[3] - 14) / 5)
    pt = civic.Patch(base, x0, z0, x1, z1)
    d = distance(pt.P, ring); T = np.full(pt.X.shape, np.nan)
    rd = np.full(pt.X.shape, np.inf)
    for r in LAYERS["roads"]:
        l = LineString(r["points"])
        if l.distance(ring) < 40: rd = np.minimum(rd, distance(pt.P, l) - r["width"] / 2)
    T[rd < .9] = pt.H0[rd < .9]
    T[d > 7] = pt.H0[d > 7]
    T[(d < 1.0) & (rd > .3)] = y - .06
    p, o, side = gate_line(s["gate"])
    H = pt.solve(T, 5.0)
    stub = None
    e = None                                    # lối từ mép đường tới cổng
    for r in LAYERS["roads"]:
        q = np.array(r["points"], float)
        for a, b in zip(q[:-1], q[1:]):
            v = b - a; k = np.clip((p - a) @ v / max(v @ v, 1e-6), 0, 1); w = a + v * k; n = np.hypot(*(w - p))
            if (w - p) @ o > 0 and (e is None or n < e[0]): e = (n, w, r["width"] / 2, r["id"])
    n = (p - e[1]) / e[0]; edge = e[1] + n * (e[2] + .1)
    k = lambda q: float(H[int(round((pt.zt - q[1]) / 1.25)), int(round((q[0] - pt.x0) / 1.25))])
    out["lanes"].append(dict(w=s["gate"][2] + .4, stub=True, site=s["id"], p=rnd([[*edge, k(edge) + .03], [*((edge + p) / 2), (k(edge) + y) / 2 + .03], [*(p - o * 1.2), y + .012]], 3)))
    print("   %s: cổng cách tim %s %.1f m, mép đường %.2f, sân %.2f" % (s["id"], e[3], e[0], k(edge), y))
    mask = np.zeros(H.shape + (3,), "u1"); mask[..., 2] = np.where(d < 2.2, 255, 0)
    cells = civic.cells_of(pt, H, mask); name = "truong_" + s["id"].replace("-", "_")
    H.astype("<f4").tofile(P_("civic_%s_fine.f32" % name)); mask.tofile(P_("civic_%s_fine.u8" % name)); cells.tofile(P_("civic_%s_cells.u8" % name))
    out["patches"].append(pt.meta(name=name, yard=rnd(ring.buffer(1.0, join_style=2).exterior.coords[:-1])))
    v = H[(d > 1.2) & (d < 4)]; s["low"] = [round(float(v.min()), 2)]; s["pads"] = [(s["ring"], y)]
    print("   ô mịn %d, đổi %.2f..%.2f m" % (cells.sum(), (H - pt.H0).min(), (H - pt.H0).max()))


def fences(s):
    """Hàng rào quanh sân, trừ cổng và chỗ tường nhà đã khép kín."""
    out = []
    cut = [block_ring(b).buffer(.75, join_style=2) for b in s["blocks"] if b["k"] != "mai"]
    for g in [s["gate"]] + ([s["gate2"]] if "gate2" in s else []):
        p, o, side = gate_line(g); w = g[2] / 2 + .85
        cut.append(Polygon([p + side * w + o * 2, p - side * w + o * 2, p - side * w - o * 2, p + side * w - o * 2]))
    cut += [Point(c).buffer(w / 2) for c, w in s.get("gaps", [])]
    cut = unary_union(cut)
    for k, (r, y) in enumerate(s["pads"]):
        if s["id"] == "khe-sau" and k == 1: continue
        l = LineString(list(r) + [r[0]]).difference(cut)
        if l.geom_type == "MultiLineString":
            from shapely.ops import linemerge
            l = linemerge(l)
        for q in getattr(l, "geoms", [l]):
            if q.length > .8: out.append(dict(y=y, low=s["low"][k], pad=k, p=rnd(q.coords)))
    if "split" in s: out.append(dict(y=s["pads"][0][1], low=s["pads"][0][1], pad=0, p=rnd(s["split"])))
    return out


def roof_colours(houses):
    try: import mosaic
    except Exception: return {}
    out, tiles = {}, {}
    for hid, q in houses: tiles.setdefault((math.floor(q.centroid.x / 300), math.floor(q.centroid.y / 300)), []).append((hid, q))
    for (a, b), lst in tiles.items():
        im = np.asarray(mosaic.grid(a * 300 - 40, b * 300 + 340, a * 300 + 340, b * 300 - 40, .6, 18)).astype(float)
        for hid, q in lst:
            x0, z0, x1, z1 = q.bounds; x, z = np.meshgrid(np.arange(x0, x1, .8), np.arange(z0, z1, .8)); m = contains_xy(q, x, z)
            if m.sum() < 4: continue
            u = ((x[m] - (a * 300 - 40)) / .6).astype(int); v = ((b * 300 + 340 - z[m]) / .6).astype(int)
            out[hid] = [int(c) for c in np.median(im[np.clip(v, 0, im.shape[0] - 1), np.clip(u, 0, im.shape[1] - 1)][..., :3], axis=0)]
    return out


def raw_houses():
    """Nhà OSM, Overture của bản web (public/geodata/raw), đổi về tọa độ game."""
    import glob, xml.etree.ElementTree as ET
    from geo import game
    f = P_("../tools/more_schools_raw.json")
    src = os.path.join(ROOT, "public", "geodata", "raw")
    if not os.path.isdir(src): return [(a, b, np.array(c)) for a, b, c in json.load(open(f))]
    spots = [np.array(s["gate"][0]) for s in SITES if s.get("houses")]
    ok = lambda r: min(np.hypot(*(r.mean(0) - c)) for c in spots) < 420
    out = []
    for g in sorted(glob.glob(src + "/osm/*.osm")):
        nd, seen = {}, {h[0] for h in out}
        for e in ET.parse(g).getroot():
            if e.tag == "node": nd[e.get("id")] = (float(e.get("lon")), float(e.get("lat")))
            elif e.tag == "way":
                tg = {k.get("k"): k.get("v") for k in e.findall("tag")}
                if "building" in tg and "way/" + e.get("id") not in seen:
                    r = np.array([game(*nd[k.get("ref")]) for k in e.findall("nd") if k.get("ref") in nd])
                    if len(r) > 3 and ok(r): out.append(("way/" + e.get("id"), tg.get("name"), r))
    for g in glob.glob(src + "/overture/*.geojson"):
        for q in json.load(open(g))["features"]:
            c = q["geometry"]["coordinates"]; c = c[0] if q["geometry"]["type"] == "Polygon" else c[0][0]
            if len(c) < 4: continue
            r = np.array([game(*a[:2]) for a in (c[0], c[len(c) // 2])])
            if ok(r): out.append((str(q["id"]), None, np.array([game(*a[:2]) for a in c])))
    json.dump([[a, None, rnd(c)] for a, b, c in out], open(f, "w"), separators=(",", ":"))
    return out


def main():
    global LAYERS, RAW, RAWSET
    from shapely import STRtree
    LAYERS = J("focus_layers.json"); RAW = raw_houses()
    out = dict(cells=[], h=[], m=[], lanes=[], patches=[], houses=[], hard=[])
    clear = []
    base = civic.Base()
    for s in SITES:
        if s.get("town"): town(s, base, out)
    exist = {b["id"]: b for f in ("coast", "island", "gia_luan") for b in J(f + "_buildings.json")["buildings"]}
    polys = {k: Polygon(b["polygons"][0][0]).buffer(0) for k, b in exist.items()}
    sch = unary_union([Polygon(r) for s in SITES for r, _ in s["pads"]])
    taken = STRtree([q for q in polys.values() if q.intersection(sch).area < .3 * q.area])
    groups = [["th-thcs-ha-sen", "ha-sen-khu-2"], ["khe-sau"], ["th-thcs-hoang-thanh-loan"], ["mn-sao-bien"], ["hien-hao", "mn-hien-hao"], ["phu-long", "mn-phu-long"], ["gia-luan"], ["th-viet-hai"]]
    by = {s["id"]: s for s in SITES}
    for g in groups:
        print(g); village([by[k] for k in g], out, taken, clear)
    # ---------- nhà cũ nằm trên sân trường ----------
    occ = unary_union([Polygon(r).buffer(.35, join_style=2) for s in SITES for r, _ in s["pads"]] + [LineString([q[:2] for q in l["p"]]).buffer(l["w"] / 2 + .3, cap_style="flat") for l in out["lanes"]]); prepare(occ)
    fix = J("building_fixes.json"); pre = set(fix["hide"])
    for f in ("landmarks", "civic", "petrol", "school_cafes", "small_man_bar", "xanh_features", "ben_beo"): pre |= set(J(f + ".json").get("replaces", []))
    gone, trims = [], {}
    all_ = {**{b["id"]: Polygon(fix["rings"].get(b["id"]) or b["polygons"][0][0]).buffer(0) for b in LAYERS["buildings"] if b["id"] not in pre}, **polys}
    for k, q in all_.items():
        if not q.intersects(occ): continue
        r = q.difference(occ.buffer(.25, join_style=2))
        r = max(getattr(r, "geoms", [r]), key=lambda g: g.area) if not r.is_empty else r
        r = r.buffer(-.6, join_style=2).buffer(.6, join_style=2).simplify(.15) if not r.is_empty else r
        if r.is_empty or r.geom_type != "Polygon" or r.area < max(14, q.area * .3): gone.append(k)
        else: trims[k] = rnd(orient(r, 1).exterior.coords[:-1])
    print("bỏ %d nhà cũ, cắt bớt %d" % (len(gone), len(trims)), gone, list(trims))
    # ---------- ghi mặt đất ----------
    np.array(out["cells"], "<i2").tofile(P_("more_schools_cells.i16"))
    np.array(out["h"], "<f4").tofile(P_("more_schools_ground.f32"))
    np.array(out["m"], "u1").tofile(P_("more_schools_mask.u8"))
    zone = unary_union(clear); prepare(zone); hard = unary_union(out["hard"]); prepare(hard)
    for f in ("coast", "island", "gia_luan"):
        a = np.fromfile(P_(f + "_trees.f32"), "<f4").reshape(-1, 3); bad = contains_xy(zone, a[:, 0], a[:, 1]); a[~bad].tofile(P_(f + "_trees.f32")); print("cây", f, "bỏ", bad.sum())
    for f in ("coast_items", "island_items_a", "island_items_b", "gia_luan_items_c"):
        a = np.fromfile(P_(f + ".f32"), "<f4").reshape(-1, 7); bad = contains_xy(hard, a[:, 1], a[:, 3]); a[~bad].tofile(P_(f + ".f32")); print("đồ ven đường", f, "bỏ", bad.sum())
    for f in ("coast", "island"): json.dump(FILES[f], open(P_(f + "_road.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    # ---------- nhà hàng xóm ----------
    cols = roof_colours(out["houses"]); hs = []
    for hid, q in out["houses"]:
        fr = (sum(map(ord, hid)) * 7919 % 1000) / 1000; fl = 1 if q.area < 45 or q.area > 300 or fr < .66 else 2
        e = dict(id=hid, name=None, category=None, buildingType=None, tourism=None, amenity=None, roofType=None, roofMaterial=None, facadeColor=None, polygons=[[rnd(orient(q, 1).exterior.coords[:-1])]], levels=None, heightMeters=[4.0, 7.0][fl - 1], heightStatus="ESTIMATED")
        c = cols.get(hid)
        if c and not (max(c) < 75 or c[1] > max(c[0], c[2]) + 4):
            e["roofSat"] = "#%02x%02x%02x" % tuple(c)
            if c[0] > c[1] + 18 and q.area < 260: e["hip"] = True
        elif q.area < 90 and fr < .5: e["hip"] = True
        hs.append(e)
    sites, rings, places = [], [], []
    for s in SITES:
        p, o, side = gate_line(s["gate"])
        s = {k: v for k, v in s.items() if k not in ("lanes", "ramp", "ring", "y", "houses")}
        s["fences"] = fences(s); s["level"] = s["pads"][0][1]
        s["pads"] = [dict(ring=rnd(r), y=y) for r, y in s["pads"]]
        s["gate"] = dict(c=rnd(p), out=rnd(o, 4), w=s["gate"][2], kind=s["gate"][3])
        if "gate2" in s: g = s["gate2"]; a, b, _ = gate_line(g); s["gate2"] = dict(c=rnd(a), out=rnd(b, 4), w=g[2], kind=g[3], title=g[4], sub=g[5])
        sites.append(s)
        for k, b in enumerate(s["blocks"]): rings.append(dict(id="truong/%s-%d" % (s["id"], k), ring=rnd(orient(block_ring(b), 1).exterior.coords[:-1])))
        for k, b in enumerate(s["pads"]): rings.append(dict(id="clear/%s-%d" % (s["id"], k), ring=rnd(orient(Polygon(b["ring"]), 1).exterior.coords[:-1])))
        places.append(dict(id="truong-" + s["id"], name=s["name"], game=rnd(p + o * 5.5), look=rnd(p - o * 8)))
    json.dump(dict(note=__doc__.split("\n\n")[2].strip(), sites=sites, lanes=out["lanes"], patches=out["patches"], replaces=sorted(gone), trims=trims, rings=rings, houses=hs, places=places,
                   lines=[dict(points=[q[:2] for q in l["p"]], width=l["w"]) for l in out["lanes"] if not l.get("stub")]), open(P_("more_schools.json"), "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
