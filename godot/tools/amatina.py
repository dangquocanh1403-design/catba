#!/usr/bin/env python3
"""Khu đô thị du lịch Cái Giá ở Tùng Thu: nền, đường, kênh, xếp nhà -> data/amatina*.*

    python3 tools/amatina.py     (trong godot/, sau tung_thu.py và coast_road.py; numpy, scipy, shapely; chạy lại nhiều lần không đổi)

Mặt bằng: tools/amatina_plan.py (vẽ theo ảnh vệ tinh Esri 08/01/2026). Trong ranh khu, địa hình cũ được dìm xuống đáy kênh; mặt đường, hè, sân, cỏ, kè là lưới riêng
cắt theo lưới tam giác 10 m của một mặt cao độ trơn (không gờ, không vấp), mép chung trùng đỉnh nên không hở.
ESTIMATED: cao độ nền (DEM 30 m, ghép êm vào Phố Tùng Thu và đường ven biển), mọi nhà ngoài các dãy HAVE, vị trí đèn, cây.
File ra: amatina.json (nhà, cây, đèn, đường cho minimap), amatina_ground.bin (lưới mặt đất), amatina_top.f32 (cao độ nút 10 m), amatina_kind.u8 (1 m: 0 ngoài, 1 đất, 2 nước, 3 cầu),
amatina_nodes.f32 (nút 5 m trung tâm bị đổi), amatina_cells.i16 / _ground.f32 / _mask.u8 (lưới 3,75 m phần phía tây, bắc).
"""
import json, math, os, sys
import numpy as np
import shapely
from scipy.ndimage import gaussian_filter
from scipy.sparse import coo_matrix, vstack
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
from shapely import contains_xy, distance, points
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.ops import polygonize, unary_union
from shapely.strtree import STRtree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import amatina_plan as plan
import civic
from amatina_plan import G, poly, round_line

J, P_ = civic.J, civic.P_
RNG = np.random.default_rng(83)
S = 10.0                                   # bước lưới mặt nền
BED = -2.6
CATS = ["nuoc", "nhua", "he", "lat", "san", "co", "ke", "vach", "vang", "cau", "dao-tron", "bai"]


def rect(o, t, x0, x1, z0, z1):
    """Hình chữ nhật trong khung nhà: o giữa mép mặt tiền, t dọc mặt tiền, z ra phía đường (n)."""
    n = np.array([-t[1], t[0]])
    return Polygon([o + t * a + n * b for a, b in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))])


def main():
    man = J("manifest.json")["terrain"]; W0, N0 = man["origin"]
    dem = np.maximum(np.fromfile(P_("elevation.f32"), "<f4").reshape(man["height"], man["width"]), 0).astype(float)
    focus = J("focus.json"); tung = J("tung_thu_ground.json"); coast = J("coast_road.json")
    # lưới 5 m trung tâm sau khi nới 36 cột phía tây (terrain.gd _widen_west)
    fx, fz, nx, nz = focus["x0"] - tung["west"] * 5, focus["zTop"], focus["nx"] + tung["west"], focus["nz"]
    gs = np.hstack([np.nan_to_num(np.fromfile(P_("tung_thu_west.f32"), "<f4").reshape(nz, -1)), np.fromfile(P_("ground_surface.f32"), "<f4").reshape(nz, -1)]).astype(float)

    # ---------- đường cũ quanh khu ----------
    pho = next(r for r in tung["roads"] if r["id"] == "tung-thu/pho")
    pp = np.array(pho["points"], float)[:, :2]; ph = np.array([q[-1] if isinstance(q, list) else q for q in pho["profile"]], float)
    if len(ph) != len(pp):
        s = np.r_[0, np.cumsum(np.hypot(*np.diff(pp, axis=0).T))]; ph = np.interp(s, np.linspace(0, s[-1], len(ph)), ph)
    main_ = np.array(coast["main"]).reshape(-1, 3)
    near = lambda a: a[(a[:, 0] > -1750) & (a[:, 0] < -480) & (a[:, 1] > 480) & (a[:, 1] < 1500)]
    main_ = near(main_)
    PHO, SEAROAD = LineString(pp), LineString(main_[:, :2])

    # ---------- ranh ----------
    P = poly(plan.BOUND)
    P = P.difference(PHO.buffer(4.7)).difference(SEAROAD.buffer(8.0))
    cells = np.fromfile(P_("tung_thu_cells.u8"), "u1").reshape(tung["nj"], tung["ni"])
    P = P.difference(unary_union([box(tung["x0"] + i * 5, tung["zTop"] - j * 5 - 5, tung["x0"] + i * 5 + 5, tung["zTop"] - j * 5) for j, i in np.argwhere(cells > 0) if tung["zTop"] - j * 5 > 570]).buffer(.01))
    old, gone = [], []
    houses = J("focus_layers.json")["buildings"] + J("coast_buildings.json")["buildings"]
    for b in houses:
        q = Polygon(b["polygons"][0][0]).buffer(0)
        if q.distance(P) > 40: continue
        (gone if q.intersection(P).area > .3 * q.area else old).append((b["id"], q))
    OLD = unary_union([q for _, q in old])
    P = P.difference(OLD.buffer(1.2)).buffer(-1.5).buffer(1.5)
    P = max(P.geoms, key=lambda g: g.area) if P.geom_type != "Polygon" else P
    P = Polygon(P.exterior).simplify(.15)
    print("ranh %.1f ha, thay %d nhà cũ" % (P.area / 1e4, len(gone)))

    # ---------- đường ----------
    ways = {}
    for n, w, s, k, p in plan.lanes():
        ways[n] = dict(w=w, s=s, k=k, p=round_line(p))
    sides, joins = {}, []
    for r in coast["side"]:                    # đường nhánh cũ của đường ven biển: phần trong khu bỏ, phần ngoài nối vào phố mới
        m = np.array(r["p"]).reshape(-1, 3); ins = contains_xy(P, m[:, 0], m[:, 1])
        if not ins.any(): continue
        runs, cur = [], []
        for k in range(len(m)):
            if ins[k]:
                if cur: runs.append(cur + [k]); cur = []
            else:
                if not cur and k and ins[k - 1]: cur = [k - 1]
                cur.append(k)
        if cur: runs.append(cur)
        runs = [q for q in runs if len(q) > 3 and min(np.hypot(main_[:, 0] - m[k, 0], main_[:, 1] - m[k, 1]).min() for k in q) < 14]
        sides[r["id"]] = [np.round(m[q], 2).ravel().tolist() for q in runs]
        for q in runs:
            e = q[-1] if ins[q[-1]] else q[0] if ins[q[0]] else None
            if e is not None: joins.append((r["id"], m[e], m[q[-3] if ins[q[-1]] else q[2]]))
    for k, (i, e, b) in enumerate(joins):      # nối đầu đường nhánh với phố gần nhất
        a = np.array(e[:2]); d = (a - b[:2]) / np.hypot(*(a - b[:2]))
        q = shapely.ops.nearest_points(Point(a), unary_union([LineString(w["p"]) for w in ways.values()]))[1]
        ways["noi-%d" % k] = dict(w=6.0, s=1.5, k="nho", p=np.array([a - d * 3, a, [q.x, q.y]]), pin=float(e[2]))
        print("  nối", i, np.round(a), "y %.1f" % e[2], "dài %.0f m" % q.distance(Point(a)))
    carr = {n: LineString(w["p"]).buffer(w["w"] / 2, cap_style="flat") for n, w in ways.items()}
    wide = {n: LineString(w["p"]).buffer(w["w"] / 2 + w["s"], cap_style="flat") for n, w in ways.items()}
    C = lambda x, y, r: Point(*G((x, y))).buffer(r, 24)
    circ = [C(x, y, r) for _, x, y, r, _ in plan.CIRCLES]
    R = unary_union(list(carr.values()) + circ); R = R.buffer(4.5).buffer(-4.5).union(R)
    S_ = unary_union(list(wide.values()) + [c.buffer(2.0) for c in circ]); S_ = S_.buffer(2).buffer(-2)
    isle = [C(x, y, i) for _, x, y, _, i in plan.CIRCLES if i]
    R = R.difference(unary_union(isle))
    water = unary_union([poly(plan.LAGOON).difference(poly(plan.ISLAND)), poly(plan.BASIN), poly(plan.CANAL), poly(plan.CANAL_N)]).buffer(.3).buffer(-.3).intersection(P.buffer(-1.6)).difference(unary_union([v.buffer(1.2) for n, v in wide.items() if n not in plan.DECKS]))
    deck = water.intersection(unary_union([wide[n] for n in plan.DECKS]).buffer(.4))
    water = water.difference(deck.buffer(.01))
    water = MultiPolygon([g for g in getattr(water, "geoms", [water]) if g.area > 30])
    wet = unary_union([water, deck])

    # ---------- nhà ----------
    lots, taken = [], []
    hold = unary_union([S_, wet.buffer(1.2), poly(plan.PLANT)] + isle)
    fit = P.buffer(-1.5)

    def put(o, t, kind, w, d, front, street, real=False):
        body = rect(o, t, -w / 2, w / 2, -d, 0)
        lots.append(dict(o=o, t=t, kind=kind, w=w, d=d, front=front, street=street, real=real, body=body)); taken.append(body)
    for n, a, b, c, back, kind in plan.HAVE:
        a, b = G(a), G(b); L = np.hypot(*(b - a)); t = (b - a) / L; nn = np.array([-t[1], t[0]])
        if nn @ np.array([back[0], -back[1]]) > 0: t = -t; a, b = b, a       # n phải nhìn ra đường
        for k in range(c):
            put(a + t * L * (k + .5) / c, t, kind, 12.0, 14.0, 1.0, n, True)

    def ok(q, gap):
        return fit.contains(q) and not q.intersects(hold) and not q.buffer(gap, join_style=2).intersects(unary_union([x for x in taken if x.distance(q) < 12] or [Point(0, 0)]))

    def fill(name, kinds, w, d, front, gap, both=(1, -1), skip=0.0):
        way = ways[name]; L = LineString(way["p"]); off = way["w"] / 2 + way["s"] + front; n_ = 0
        for sg in both:
            s, k = w / 2 + 1, 0
            while s < L.length - w / 2:
                a, b = (np.array(L.interpolate(s + e).coords[0]) for e in (-w / 2, w / 2))
                t = (b - a) / np.hypot(*(b - a)); m = np.array(L.interpolate(s).coords[0]); nn = np.array([-t[1], t[0]]) * sg
                o = m + nn * off; T = t if sg < 0 else -t               # n của nhà quay lại phía đường
                q = rect(o, T, -w / 2, w / 2, -d, 0)
                if ok(q, gap):
                    put(o, T, kinds[(k // 1) % len(kinds)], w, d, front, name); k += 1; n_ += 1; s += w + gap
                else: s += .8
        return n_
    ROW = dict(w=12.0, d=14.0, front=1.4, gap=3.0)
    VIL = dict(w=12.0, d=11.0, front=4.6, gap=5.0)
    out = {}
    for n, k in (("ngo-giua-2", "BBCB"), ("ngo-giua", "CCBC"), ("ngo-kenh", "BBBC"), ("dai-lo", "DDCD"), ("dai-lo-dong", "DCDD"), ("ngo-nam", "BCBB"), ("pho-nam", "CDCC"), ("pho-ho", "CCDC"), ("pho-bac-2", "BBCB"), ("pho-bac-1", "CBCC"), ("cheo-2", "BCBC"),
                 ("cheo-1", "CBBC"), ("vong-trong", "BC"), ("vong-bac", "CBCB")):
        if n in ("dai-lo",):                                            # đoạn tây dọc hồ để biệt thự
            sub = ways[n]["p"]; ways["_e"] = dict(ways[n], p=sub[sub[:, 0] > -1130]); out[n] = fill("_e", k, **ROW); del ways["_e"]
        else: out[n] = fill(n, k, **ROW)
    for n in ("vong-dao", "ngo-dao-1", "ngo-dao-2", "noi-tay", "lan-tay", "lan-cung", "noi-tay-2", "cung-1", "cung-2", "dai-lo"):
        out[n + "*"] = fill(n, "VWUV", **VIL)
    kinds = {}
    for l in lots: kinds[l["kind"]] = kinds.get(l["kind"], 0) + 1
    print("nhà:", len(lots), "khối", kinds, "có thật", sum(l["real"] for l in lots), out)

    # ---------- phân mảng mặt đất ----------
    bodies = unary_union(taken)
    yard = []
    for l in lots:
        if l["kind"] in "VWU": yard += [rect(l["o"], l["t"], -l["w"] / 2 - .8, l["w"] / 2 + .8, -l["d"] - 1.2, .8), rect(l["o"], l["t"], -4.6, -1.0, 0, l["front"] + .3), rect(l["o"], l["t"], 1.2, 3.0, 0, l["front"] + .3)]
        else: yard.append(rect(l["o"], l["t"], -l["w"] / 2 - 3.2, l["w"] / 2 + 3.2, -l["d"] - 4.2, 7.5 if l["real"] else l["front"] + 2.0))
    prom = unary_union([poly(q) for q in plan.PROMENADE] + [wide[n].intersection(poly([(1062, 600), (1400, 380), (1420, 560), (1340, 830), (1100, 830)])) for n in ("dai-lo-dong", "cau-bac")])
    dry = P.difference(wet)
    ke = wet.buffer(.7).intersection(dry)
    # vạch sơn
    white, yellow, zebra = [], [], []
    RJ = {n: unary_union([carr[m] for m in ways if m != n] + circ).buffer(1.6) for n in ways}
    for n, w in ways.items():
        if w["k"] != "nhua": continue
        L = LineString(w["p"]); free = L.difference(RJ[n])
        for g in getattr(free, "geoms", [free]):
            if g.length < 8: continue
            s = 1.5
            while s + 2.5 < g.length:
                yellow.append(shapely.ops.substring(g, s, s + 2.5).buffer(.075, cap_style="flat")); s += 6
            if w["w"] > 12:
                for o in (-1, 1):
                    e = g.parallel_offset(w["w"] / 2 - .35, "left" if o > 0 else "right")
                    white.append(e.buffer(.07, cap_style="flat"))
        if w["w"] > 12:
            for m, v in ways.items():
                if m == n: continue
                x = L.intersection(LineString(v["p"]).buffer(.5))
                if x.is_empty: continue
                s0 = L.project(x.centroid)
                for sg in (-1, 1):
                    s = s0 + sg * (v["w"] / 2 + v["s"] + 2.6)
                    if not 4 < s < L.length - 4: continue
                    a, b = (np.array(L.interpolate(s + e).coords[0]) for e in (-.5, .5)); t = b - a; nn = np.array([-t[1], t[0]]); c = (a + b) / 2
                    zz = [Polygon([c + t * e + nn * f for e, f in ((-1.5, u), (1.5, u), (1.5, u + .5), (-1.5, u + .5))]) for u in np.arange(-w["w"] / 2 + .6, w["w"] / 2 - .6, 1.0)]
                    if unary_union(zz).intersects(RJ[n]) or any(unary_union(zz).distance(q) < 6 for q in zebra): continue
                    zebra.append(unary_union(zz))
    zeb = unary_union(zebra) if zebra else Polygon()
    white = unary_union(white + [zeb]); yellow = unary_union(yellow).difference(zeb.buffer(.6)); white = unary_union([unary_union(white), zeb])
    layers = [("nuoc", water), ("cau", deck.difference(R)), ("vach", white.intersection(R)), ("vang", yellow.intersection(R)), ("lat", R.intersection(prom).difference(unary_union([carr[n] for n in ("dai-lo-dong", "cau-bac", "pho-kenh", "pho-ho", "pho-nha-may", "pho-nam")]))),
              ("nhua", R), ("ke", ke), ("dao-tron", unary_union(isle)), ("lat", unary_union([prom, poly(plan.PLANT)]).difference(poly(plan.PLANT))), ("he", S_), ("san", unary_union(yard)), ("bai", poly(plan.PLANT))]
    rest = P; parts = []
    for c, g in layers:
        g = shapely.set_precision(g.intersection(rest), .01); g = unary_union([q for q in getattr(g, "geoms", [g]) if q.geom_type == "Polygon" and q.area > .02])
        parts.append((c, g)); rest = shapely.set_precision(rest.difference(g), .01)
    parts.append(("co", unary_union([q for q in getattr(rest, "geoms", [rest]) if q.geom_type == "Polygon"])))

    # ---------- cao độ ----------
    x0, x1, z0, z1 = (math.floor(P.bounds[0] / S) - 1) * S, (math.ceil(P.bounds[2] / S) + 1) * S, (math.floor(P.bounds[1] / S) - 1) * S, (math.ceil(P.bounds[3] / S) + 1) * S
    mx, mz = round((x1 - x0) / S) + 1, round((z1 - z0) / S) + 1
    X, Z = np.meshgrid(x0 + np.arange(mx) * S, z1 - np.arange(mz) * S)

    def dem_at(x, z, src=None):
        q = dem if src is None else src
        fi, fj = (np.asarray(x) - W0) / 30 - .5, (N0 - np.asarray(z)) / 30 - .5; i, j = np.floor(fi).astype(int), np.floor(fj).astype(int)
        return civic.tri(q[j, i], q[j, i + 1], q[j + 1, i], q[j + 1, i + 1], fi - i, fj - j)
    want = np.clip(dem_at(X, Z, gaussian_filter(dem, 1.6)), 2.7, 13)
    dw = distance(points(X, Z), water)
    want = 2.7 + (want - 2.7) * np.clip((dw - 6) / 70, 0, 1)

    def interp(x, z):
        """Hàng trọng số nội suy tam giác tại các điểm."""
        fi, fj = (np.asarray(x) - x0) / S, (z1 - np.asarray(z)) / S; i, j = np.floor(fi).astype(int), np.floor(fj).astype(int); u, v = fi - i, fj - j
        k = j * mx + i; lo = u + v <= 1; n = np.arange(len(k)); r, c, a = [], [], []
        for idx, wt in ((k, np.where(lo, 1 - u - v, 0)), (k + 1, np.where(lo, u, 1 - v)), (k + mx, np.where(lo, v, 1 - u)), (k + mx + 1, np.where(lo, 0, u + v - 1))): r.append(n); c.append(idx); a.append(wt)
        return coo_matrix((np.concatenate(a), (np.concatenate(r), np.concatenate(c))), (len(k), mx * mz)).tocsr()
    pins = []
    ring = LineString(P.exterior.coords); bd = np.array([ring.interpolate(s).coords[0] for s in np.arange(0, ring.length, 2.5)])
    tree = cKDTree(np.array([PHO.interpolate(s).coords[0] for s in np.arange(0, PHO.length, 1)])); ps = np.r_[0, np.cumsum(np.hypot(*np.diff(pp, axis=0).T))]
    d, k = tree.query(bd); m = d < 6.5; pins += [(p[0], p[1], h - .01) for p, h in zip(bd[m], np.interp(k[m], ps, ph))]
    for n, w in ways.items():
        if "pin" in w: pins += [(*(w["p"][1] + o), w["pin"] - .01) for o in np.array([[0, 0], [2, 0], [-2, 0], [0, 2], [0, -2]])]
    d2, k2 = cKDTree(main_[:, :2]).query(bd); m = (d2 < 9) & (d > 9); pins += [(p[0], p[1], h - .15) for p, h in zip(bd[m], main_[k2[m], 2])]
    qs = [np.array(g.interpolate(s).coords[0]) for q in water.geoms for g in [q.exterior, *q.interiors] for s in np.arange(0, g.length, 6)]
    pins_q = [(q[0], q[1], 2.65) for q in qs if PHO.distance(Point(q)) > 60]
    A = interp(*np.array(pins)[:, :2].T); Q = interp(*np.array(pins_q)[:, :2].T)
    rr, cc, vv = [], [], []; n = 0
    for dj, di in ((0, 1), (1, 0)):
        for j in range(dj, mz - dj):
            for i in range(di, mx - di):
                rr += [n] * 3; cc += [j * mx + i, (j - dj) * mx + i - di, (j + dj) * mx + i + di]; vv += [-2, 1, 1]; n += 1
    B = coo_matrix((vv, (rr, cc)), (n, mx * mz)).tocsr(); I = coo_matrix((np.ones(mx * mz), (np.arange(mx * mz),) * 2)).tocsr()
    wd = np.where(contains_xy(P.buffer(8), X, Z), .010, .0004).ravel()
    from scipy.sparse import diags
    M = 6 * B.T @ B + diags(wd) + 60 * A.T @ A + .35 * Q.T @ Q
    H = spsolve(M.tocsc(), wd * want.ravel() + 60 * A.T @ np.array(pins)[:, 2] + .35 * Q.T @ np.array(pins_q)[:, 2]).reshape(mz, mx)
    H = np.round(H, 3)
    at = lambda x, z: interp(np.atleast_1d(x).astype(float), np.atleast_1d(z).astype(float)) @ H.ravel()
    err = at(*np.array(pins)[:, :2].T) - np.array(pins)[:, 2]; print("ghép đường cũ: lệch lớn nhất %.2f m, trung bình %.3f" % (np.abs(err).max(), np.abs(err).mean()), np.round(np.array(pins)[np.argsort(-np.abs(err))[:5]], 1).tolist())
    for n, w in sorted(ways.items()):
        L = LineString(w["p"]); q = np.array([L.interpolate(s).coords[0] for s in np.arange(0, L.length, 5)]); y = at(q[:, 0], q[:, 1]); g = np.abs(np.diff(y)) / 5 * 100
        if len(g) and g.max() > 6: print("  dốc", n, "%.1f %%" % g.max(), "y %.1f..%.1f" % (y.min(), y.max()))

    # ---------- lưới: mọi đường biên + cạnh tam giác 10 m, chia mặt, gán loại ----------
    ln = [shapely.set_precision(q.boundary, .01) for _, q in parts if not q.is_empty]
    for i in range(mx): ln.append(LineString([(x0 + i * S, z0), (x0 + i * S, z1)]))
    for j in range(mz): ln.append(LineString([(x0, z1 - j * S), (x1, z1 - j * S)]))
    for k in range(-mz, mx + mz):          # đường chéo x + ... : từ (i+1, j) tới (i, j+1)
        a = (x0 + k * S, z1); b = (x0 + (k - mz + 1) * S, z0); ln.append(LineString([a, b]))
    net = shapely.union_all(ln, grid_size=.01); faces = [f for f in polygonize(net) if f.area > 1e-4]
    rep = np.array([f.representative_point().coords[0] for f in faces]); cat = np.full(len(faces), -1)
    for c, g in parts:
        shapely.prepare(g); m = (cat < 0) & contains_xy(g, rep[:, 0], rep[:, 1]); cat[m] = CATS.index(c)
    inP = contains_xy(P, rep[:, 0], rep[:, 1]); print("mặt chưa gán trong ranh:", int(((cat < 0) & inP).sum()), "tổng mặt", len(faces))
    cat[(cat < 0) & inP] = CATS.index("co")
    gz_, gx_ = np.gradient(gaussian_filter(H, .7), S); gz_ = -gz_
    key = lambda p: (round(p[0] * 100), round(p[1] * 100))
    bad = 0
    for f, c in zip(faces, cat):
        if c < 0: continue
        t = sum(q.area for q in shapely.constrained_delaunay_triangles(f).geoms)
        if abs(t - f.area) > .05: bad += 1; print("tam giác lệch", CATS[c], f.area, t, f.is_valid)
        elif CATS[c] != "nuoc" and f.intersection(water).area > .5: bad += 1; print("mặt lấn nước", CATS[c], round(f.area,2), round(f.intersection(water).area,2), len(f.exterior.coords), f.is_valid)
    print("mặt sai:", bad)
    TILE = 120.0; tiles = {}
    hc = {}

    def hgt(p):
        k = key(p)
        if k not in hc:
            i, j = min(int((p[0] - x0) / S), mx - 2), min(int((z1 - p[1]) / S), mz - 2); u, v = (p[0] - x0) / S - i, (z1 - p[1]) / S - j
            q = H[j:j + 2, i:i + 2]; y = q[0, 0] + (q[0, 1] - q[0, 0]) * u + (q[1, 0] - q[0, 0]) * v if u + v <= 1 else q[1, 1] + (q[1, 0] - q[1, 1]) * (1 - u) + (q[0, 1] - q[1, 1]) * (1 - v)
            g = [(a[j, i] * (1 - u) + a[j, i + 1] * u) * (1 - v) + (a[j + 1, i] * (1 - u) + a[j + 1, i + 1] * u) * v for a in (gx_, gz_)]; l = math.sqrt(1 + g[0] ** 2 + g[1] ** 2)
            hc[k] = (y, -g[0] / l, 1 / l, g[1] / l)      # pháp tuyến theo trục Godot (z = -bắc)
        return hc[k]

    FAM = dict(nhua="asphalt", vach="asphalt", vang="asphalt", he="court", lat="court", san="court", cau="court", co="grass", bai="soil", ke="granite", tuong="stonework", diem="stonework", mep="concrete", day="concrete"); FAM["dao-tron"] = "grass"
    HUE = CATS + ["tuong", "diem", "mep", "day"]

    def add(c, x, z, tri):                        # tri: 3 x (x, y, z game, nx, ny, nz)
        t = tiles.setdefault((int((x - x0) // TILE), int((z1 - z) // TILE)), {}).setdefault(FAM[c], ([], {}, []))
        for v in tri:
            v = (*(round(q, 3) for q in v), HUE.index(c))
            if v not in t[1]: t[1][v] = len(t[0]); t[0].append(v)
            t[2].append(t[1][v])
    edges = {}
    for f, c, r in zip(faces, cat, rep):
        if c < 0: continue
        name = CATS[c]
        co = [q for q in f.exterior.coords[:-1]]
        for a, b in zip(co, co[1:] + co[:1]): edges.setdefault(tuple(sorted((key(a), key(b)))), []).append((name, r, a, b))
        if name == "nuoc": continue
        tr = [co] if len(co) == 3 and not f.interiors else [list(t.exterior.coords[:-1]) for t in shapely.constrained_delaunay_triangles(f).geoms]
        ondeck = name == "cau" or deck.contains(Point(*r))
        for t in tr:
            v = [(p[0], hgt(p)[0], p[1], *hgt(p)[1:]) for p in t]
            add(name, *r, v)
            if ondeck: add("day", *r, [(p[0], hgt(p)[0] - .55, p[1], 0, -1, 0) for p in t])
    wall = 0
    isdeck = lambda n, r: n == "cau" or deck.contains(Point(*r))
    for q in edges.values():
        if len(q) == 1:                           # mép ngoài khu: diềm tường
            n1, r1, a, b = q[0]; lo = lambda y: y - 2.6; m = "diem"
            if n1 == "nuoc": continue
        else:
            (n1, r1, a, b), (n2, r2, *_ ) = q[0], q[1]
            k1, k2 = (0 if n1 == "nuoc" else 1 if isdeck(n1, r1) else 2), (0 if n2 == "nuoc" else 1 if isdeck(n2, r2) else 2)
            if k1 == k2: continue
            if k1 < k2: r1, r2, k1, k2 = r2, r1, k2, k1
            if (k1, k2) == (1, 0): lo = lambda y: y - .55; m = "mep"
            else: lo = lambda y: BED - .1; m = "tuong"
        d = np.array(b) - a; nn = np.array([d[1], -d[0]]) / max(np.hypot(*d), 1e-6)
        mid = (np.array(a) + b) / 2
        if nn @ (mid - r1) < 0: nn = -nn
        ya, yb = hgt(a)[0], hgt(b)[0]; o = (nn[0], 0.0, -nn[1])
        A_, B_, C_, D_ = (*[a[0], ya, a[1]], *o), (*[b[0], yb, b[1]], *o), (*[b[0], lo(yb), b[1]], *o), (*[a[0], lo(ya), a[1]], *o)
        add(m, *r1, [A_, B_, C_]); add(m, *r1, [A_, C_, D_]); wall += 1
    blob, idx = b"", []
    ntri = 0
    for (i, j), cs in sorted(tiles.items()):
        for c, (v, _, t) in sorted(cs.items()):
            v = np.array(v, "<f4"); v[:, [2, 5]] *= [-1, 1]; t = np.array(t, "<u4").reshape(-1, 3)
            fn = np.cross(v[t[:, 1], :3] - v[t[:, 0], :3], v[t[:, 2], :3] - v[t[:, 0], :3]); flip = (fn * v[t[:, 0], 3:6]).sum(1) > 0; t[flip] = t[flip][:, ::-1]      # Godot: mặt trước theo chiều kim đồng hồ
            idx.append([i, j, c, len(blob), len(v), t.size]); blob += v[:, :3].tobytes() + v[:, 3:6].tobytes() + v[:, 6].astype("<f4").tobytes() + t.astype("<u4").tobytes(); ntri += len(t)
    open(P_("amatina_ground.bin"), "wb").write(blob)
    print("lưới %d tam giác, %d mảng, %.1f MB, tường kè %d đoạn" % (ntri, len(idx), len(blob) / 1e6, wall))
    H.astype("<f4").tofile(P_("amatina_top.f32"))
    # mặt nạ 1 m
    gx, gz = np.meshgrid(np.arange(x0, x1) + .5, np.arange(z1, z0, -1) - .5)
    for g in (P, water, deck): shapely.prepare(g)
    ms = contains_xy(P, gx, gz).astype("u1"); ms[contains_xy(water, gx, gz)] = 2; ms[contains_xy(deck, gx, gz)] = 3; ms.tofile(P_("amatina_kind.u8"))

    # ---------- địa hình cũ: dìm trong ranh, ghép êm ngoài ranh ----------
    guard = unary_union([PHO.buffer(9), SEAROAD.buffer(9), OLD.buffer(4)] + [LineString(np.array(q).reshape(-1, 3)[:, :2]).buffer(4.5) for v in sides.values() for q in v])
    shapely.prepare(guard)
    bdt = cKDTree(bd); by = at(bd[:, 0], bd[:, 1])

    def reshape_(x, z, h, coarse):
        inside = contains_xy(P, x, z); d, k = bdt.query(np.stack([x, z], -1)); out_ = h.copy(); e = by[k]
        rim = inside & (d < coarse); out_[inside] = np.where(rim, np.minimum(e - .45, h), BED)[inside]
        w = np.clip(d / 16, 0, 1); w = w * w * (3 - 2 * w)
        m = ~inside & (d < 16) & ~contains_xy(guard, x, z); out_[m] = ((e - .06) * (1 - w) + h * w)[m]
        wm = contains_xy(wet, x, z) | (distance(points(x, z), wet) < 1.5); out_[inside & wm] = np.minimum(out_, BED)[inside & wm]
        return out_
    # nút 5 m
    i0, i1 = max(0, math.floor((P.bounds[0] - 20 - fx) / 5)), min(nx - 1, math.ceil((P.bounds[2] + 20 - fx) / 5)); j0, j1 = max(0, math.floor((fz - P.bounds[3] - 20) / 5)), min(nz - 1, math.ceil((fz - P.bounds[1] + 20) / 5))
    FX, FZ = np.meshgrid(fx + np.arange(i0, i1 + 1) * 5, fz - np.arange(j0, j1 + 1) * 5); h = gs[j0:j1 + 1, i0:i1 + 1]
    new = reshape_(FX, FZ, h, 7.2); new[np.abs(new - h) < 1e-4] = np.nan
    fine = np.zeros((nz + 1, nx + 1), bool)
    for j, i in np.argwhere(cells > 0): fine[tung["j0"] + j:tung["j0"] + j + 2, tung["i0"] + i:tung["i0"] + i + 2] = True
    new[fine[j0:j1 + 1, i0:i1 + 1]] = np.nan
    new.astype("<f4").tofile(P_("amatina_nodes.f32"))
    # ô 30 m ngoài lưới trung tâm
    have = {}
    for nm in ("coast", "island", "gia_luan", "khe_sau"):
        c_ = np.fromfile(P_(nm + "_cells.i16"), "<i2").reshape(-1, 2); g_ = np.fromfile(P_(nm + "_ground.f32"), "<f4").reshape(-1, 9, 9); k_ = np.fromfile(P_(nm + "_mask.u8"), "u1").reshape(-1, 9, 9, 6)
        for q, c in enumerate(c_): have[tuple(c)] = (g_[q], k_[q])
    keep, GH, GM = [], [], []; reach = P.buffer(17); u_, v_ = np.meshgrid(np.arange(9) / 8, np.arange(9) / 8)
    for j in range(int((N0 - P.bounds[3] - 60) / 30), int((N0 - P.bounds[1] + 60) / 30)):
        for i in range(int((P.bounds[0] - 60 - W0) / 30), int((P.bounds[2] + 60 - W0) / 30)):
            a, b = W0 + (i + .5) * 30, N0 - (j + .5) * 30
            if fx - .1 <= a and a + 30 <= fx + (nx - 1) * 5 + .1 and b <= fz + .1: continue          # nằm trong lưới 5 m
            if reach.distance(box(a, b - 30, a + 30, b)) > 0: continue
            x, z = a + u_ * 30, b - v_ * 30
            if (i, j) in have: h, k = have[(i, j)]; h, k = h.astype(float), k.copy()
            else: h = civic.tri(dem[j, i], dem[j, i + 1], dem[j + 1, i], dem[j + 1, i + 1], u_, v_); k = np.zeros((9, 9, 6), "u1"); k[..., 3:5] = 127
            g = reshape_(x, z, h, 5.0)
            ds, dx = np.gradient(g, 3.75); ln_ = np.sqrt(1 + dx ** 2 + ds ** 2); ch = np.abs(g - h) > .01
            k[..., 3] = np.where(ch, np.round(127.5 - dx / ln_ * 127), k[..., 3]); k[..., 4] = np.where(ch, np.round(127.5 - ds / ln_ * 127), k[..., 4]); k[..., 2] = np.where(distance(points(x, z), P) < 2.5, 255, k[..., 2]); k[..., 5] = np.where(ch, 0, k[..., 5])
            keep.append((i, j)); GH.append(g); GM.append(k)
    np.array(keep, "<i2").tofile(P_("amatina_cells.i16")); np.array(GH, "<f4").tofile(P_("amatina_ground.f32")); np.array(GM, "u1").tofile(P_("amatina_mask.u8"))
    print("ô 30 m:", len(keep), "nút 5 m:", int(np.isfinite(new).sum()))

    # ---------- đồ: cây, đèn, xe ----------
    solid = unary_union(taken); trees, lamps, cars, rails, bikes = [], [], [], [], []
    road_free = R.buffer(.6)

    def along(L, step, start=0.0):
        for s in np.arange(start, L.length, step):
            a = np.array(L.interpolate(s).coords[0]); b = np.array(L.interpolate(min(s + .5, L.length)).coords[0]); c = np.array(L.interpolate(max(s - .5, 0)).coords[0]); t = b - c; yield a, t / max(np.hypot(*t), 1e-6)
    used = []

    def clear(p, r): return all((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 > (r + q[2]) ** 2 for q in used)
    for n, w in ways.items():
        L = LineString(w["p"]); big = w["w"] > 12
        for e, sg in enumerate((1, -1)):
            if not big and sg < 0 and w["k"] == "nho": continue
            for p, t in along(L, 30.0 if big else 27.0, 6 + e * 13):
                q = p + np.array([-t[1], t[0]]) * sg * (w["w"] / 2 + .55); pt = Point(*q)
                if RJ[n].contains(pt) or road_free.buffer(-.55).contains(pt) or not P.contains(pt) or solid.distance(pt) < .6 or wet.contains(pt) and not deck.contains(pt) or not clear(q, 6): continue
                y = float(at(*q)[0]); lamps.append([round(q[0], 2), round(q[1], 2), round(y, 2), round(math.atan2(-t[0] * sg, t[1] * sg), 3), 9.0 if big else 6.5]); used.append((*q, .8))
        if w["s"] >= 2.0:
            for sg in (1, -1):
                for p, t in along(L, 8.2 if w["s"] > 3 else 9.6, 4):
                    q = p + np.array([-t[1], t[0]]) * sg * (w["w"] / 2 + min(w["s"] * .42, 1.5)); pt = Point(*q)
                    if RJ[n].buffer(1.5).contains(pt) or not P.contains(pt) or R.distance(pt) < .7 or solid.distance(pt) < 2.4 or wet.distance(pt) < 1.4 or not clear(q, 2.6): continue
                    trees.append([*np.round(q, 2), 1 if w["s"] > 3 else 0, round(RNG.uniform(1.7, 2.3), 2), round(RNG.uniform(4.6, 6.4), 2), round(RNG.uniform(0, 6.28), 2)]); used.append((*q, .8))
    for q in water.geoms:                         # hàng cây, lan can, cột đèn lồng dọc kè lát đá
        for g in [q.exterior, *q.interiors]:
            for p, t in along(LineString(g.coords), 7.5, 3):
                nn = np.array([-t[1], t[0]]); nn = nn if not q.contains(Point(*(p + nn * .5))) else -nn; c = p + nn * 3.4; pt = Point(*c)
                if prom.contains(pt) and R.distance(pt) > .8 and clear(c, 2.6) and solid.distance(pt) > 2.2: trees.append([*np.round(c, 2), 1, round(RNG.uniform(1.6, 2.1), 2), round(RNG.uniform(4.4, 5.8), 2), round(RNG.uniform(0, 6.28), 2)]); used.append((*c, .8))
            for p, t in along(LineString(g.coords), 15.0, 7):
                nn = np.array([-t[1], t[0]]); nn = nn if not q.contains(Point(*(p + nn * .5))) else -nn; c = p + nn * 1.3; pt = Point(*c)
                if (prom.contains(pt)) and R.distance(pt) > .4 and clear(c, 1.2): lamps.append([*np.round(c, 2), round(float(at(*c)[0]), 2), 0.0, 3.4]); used.append((*c, .5))
            line = LineString(g.coords); lines = line.simplify(.05).segmentize(12.0)
            co = np.array(lines.coords); cen = q
            if poly(plan.PROMENADE[0]).union(poly(plan.PROMENADE[1])).union(poly(plan.PROMENADE[2])).union(poly(plan.CANAL)).union(poly(plan.CANAL_N)).union(poly(plan.LAGOON)).buffer(1).intersects(line):
                for a, b in zip(co[:-1], co[1:]):
                    m = Point(*((a + b) / 2)); L_ = np.hypot(*(b - a))
                    if L_ < .4 or not P.buffer(-1).contains(m): continue
                    nn = np.array([-(b - a)[1], (b - a)[0]]) / L_; nn = nn if not q.contains(Point(*((a + b) / 2 + nn * .3))) else -nn
                    if deck.distance(m) < .06: continue                      # thành cầu dựng riêng
                    a_, b_ = a + nn * .3, b + nn * .3; rails.append([*np.round(a_, 2), round(float(at(*a_)[0]), 3), *np.round(b_, 2), round(float(at(*b_)[0]), 3)])
    para = []
    for g in getattr(deck, "geoms", [deck]):     # lan can hai thành cầu: cạnh cầu giáp nước
        co = np.array(LineString(g.exterior.coords).simplify(.05).segmentize(8.0).coords)
        for a, b in zip(co[:-1], co[1:]):
            m = Point(*((a + b) / 2))
            if water.distance(m) < .1 and np.hypot(*(b - a)) > .5:
                nn = np.array([-(b - a)[1], (b - a)[0]]) / np.hypot(*(b - a)); nn = nn if g.contains(Point(*((a + b) / 2 + nn * .3))) else -nn
                a_, b_ = a + nn * .2, b + nn * .2; para.append([*np.round(a_, 2), round(float(at(*a_)[0]), 3), *np.round(b_, 2), round(float(at(*b_)[0]), 3), *np.round(-nn, 3)])
    green = dict(parts)["co"].buffer(-2.2)
    lo = np.array(P.bounds)
    for _ in range(5200):                         # cây trong bãi cỏ
        q = RNG.uniform(lo[:2], lo[2:]); pt = Point(*q)
        if green.contains(pt) and clear(q, 5.2) and solid.distance(pt) > 3.0 and wet.distance(pt) > 2.6 and OLD.distance(pt) > 3:
            r = RNG.uniform(2.0, 3.4); trees.append([*np.round(q, 2), int(RNG.choice([0, 0, 1, 1, 4])), round(r, 2), round(r * RNG.uniform(1.75, 2.15), 2), round(RNG.uniform(0, 6.28), 2)]); used.append((*q, .8))
    shrubs = []
    for l in lots:                                # khóm cây giữa hai khối nhà, quanh biệt thự
        n_ = np.array([-l["t"][1], l["t"][0]])
        spots = [(sg * (l["w"] / 2 + 1.0), z) for sg in (-1, 1) for z in np.arange(.4, -l["d"], -1.9)] if l["kind"] not in "VWU" else [(sg * (l["w"] / 2 + 1.7), z) for sg in (-1, 1) for z in np.arange(3.6, -l["d"] - 1, -1.7)] + [(x, l["front"] - .5) for x in (-5.8, 4.0, 5.2)]
        for a, z in spots:
            q = l["o"] + l["t"] * a + n_ * z; pt = Point(*q)
            if RNG.random() < .8 and solid.distance(pt) > .55 and S_.distance(pt) > .25 and P.buffer(-.8).contains(pt): shrubs.append([*np.round(q, 2), round(float(at(*q)[0]), 2), round(RNG.uniform(.35, .75), 2)])
    for n, w in ways.items():                     # xe đỗ sát lề
        if w["w"] < 6.5: continue
        for sg in (1, -1):
            for p, t in along(LineString(w["p"]), 23.0, 14 + 7 * sg):
                q = p + np.array([-t[1], t[0]]) * sg * (w["w"] / 2 - 1.15); pt = Point(*q)
                if RNG.random() < .62 or RJ[n].buffer(5).contains(pt) or zeb.distance(pt) < 4 or deck.distance(pt) < 6 or not P.buffer(-4).contains(pt): continue
                d_ = -t if sg > 0 else t; cars.append([*np.round(q, 2), round(float(at(*q)[0]), 3), round(math.atan2(d_[1], d_[0]), 3), int(RNG.choice([0, 0, 1, 1, 2])), int(RNG.integers(0, 6))])
    hs = []
    for l in lots:
        y = at(*np.array(l["body"].exterior.coords)[:4].T); yf = at(*(l["o"] + np.array([-l["t"][1], l["t"][0]]) * (l["front"] + .2)))[0]
        hs.append([l["kind"], *np.round(l["o"], 2).tolist(), round(float(max(y.max(), yf)), 3), round(math.atan2(l["t"][1], l["t"][0]), 4), round(float(max(y.max(), yf) - min(y.min(), yf)), 2), l["street"], int(l["real"])])
    lines = [dict(points=np.round(w["p"][::1], 1).tolist(), width=w["w"]) for n, w in ways.items()]
    json.dump(dict(note=__doc__.split("\n")[0], x0=x0, z1=z1, step=S, nx=mx, nz=mz, bound=np.round(np.array(P.exterior.coords)[:-1], 2).tolist(), hue=HUE, water=[dict(ring=np.round(np.array(q.exterior.coords)[:-1], 2).tolist(), holes=[np.round(np.array(i.coords)[:-1], 2).tolist() for i in q.interiors]) for q in water.geoms],
                   nodes=[i0, j0, i1 - i0 + 1, j1 - j0 + 1], tile=TILE, tiles=idx, houses=hs, trees=trees, shrubs=shrubs, lamps=lamps, cars=cars, rails=rails, bridge=para, lines=lines, replaces=[i for i, _ in gone], sides=sides, plant=np.round(G(plan.PLANT), 2).tolist(),
                   ways={n: dict(w=w["w"], s=w["s"], k=w["k"], p=np.round(np.c_[w["p"], at(w["p"][:, 0].clip(x0, x1 - .1), w["p"][:, 1].clip(z0 + .1, z1))], 2).tolist()) for n, w in ways.items()},
                   places=[dict(id="cai-gia", name="Khu đô thị Cái Giá, Tùng Thu", game=[-775.0, 938.0], look=[-706.0, 1055.0]), dict(id="cai-gia-dao", name="Đảo biệt thự, khu Cái Giá", game=[-985.0, 881.5], look=[-1060.0, 868.0])]), open(P_("amatina.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    print("cây %d, khóm %d, đèn %d, xe %d, lan can %d, cầu %d; amatina.json %.0f KB" % (len(trees), len(shrubs), len(lamps), len(cars), len(rails), len(para), os.path.getsize(P_("amatina.json")) / 1e3))
    # ảnh kiểm tra
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw
        im = Image.open(sys.argv[1]).convert("RGB"); d = ImageDraw.Draw(im, "RGBA"); px = lambda c: [((x + 1600) / .7, (1400 - z) / .7) for x, z in c]
        col = dict(nuoc=(20, 90, 120), nhua=(60, 62, 66), he=(190, 185, 175), lat=(150, 170, 160), san=(205, 200, 190), co=(90, 130, 60), ke=(120, 120, 115), vach=(255, 255, 255), vang=(255, 210, 0), cau=(170, 160, 150), bai=(180, 160, 130)); col["dao-tron"] = (60, 140, 60)
        for c, g in parts:
            for q in getattr(g, "geoms", [g]):
                if q.is_empty: continue
                mk = Image.new("L", im.size); md = ImageDraw.Draw(mk); md.polygon(px(q.exterior.coords), fill=210)
                for h_ in q.interiors: md.polygon(px(h_.coords), fill=0)
                im.paste(col[c], mask=mk)
        d = ImageDraw.Draw(im)
        for l in lots: d.polygon(px(l["body"].exterior.coords), fill=dict(A=(250, 250, 250), B=(255, 190, 120), C=(170, 200, 255), D=(255, 140, 160), V=(200, 150, 255), W=(180, 255, 255), U=(255, 255, 120))[l["kind"]], outline=(0, 0, 0))
        for t in trees: x, y = px([t[:2]])[0]; r = t[3] / .7; d.ellipse((x - r, y - r, x + r, y + r), outline=(0, 90, 0))
        for t in lamps: x, y = px([t[:2]])[0]; d.ellipse((x - 1.5, y - 1.5, x + 1.5, y + 1.5), fill=(255, 0, 0))
        for i, q in old: d.polygon(px(q.exterior.coords), outline=(255, 0, 0))
        im.save(sys.argv[2])


main()
