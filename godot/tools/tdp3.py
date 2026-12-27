#!/usr/bin/env python3
"""Tổ dân phố 3 (Cát Bà): từng nhà và từng ngõ đo trên ảnh vệ tinh Esri World Imagery z18.

  python3 tools/tdp3.py            -> data/tdp3.json, thêm vào landmarks.json (sau landmarks.py), sửa tim ngõ trong focus_layers.json
  refine(...) gọi từ grade-ground.py -> mặt đất mịn 1,25 m theo dốc: data/tdp3_fine.f32/.u8, tdp3_cells.u8, tdp3_ground.json

Nguồn mặt bằng: tools/tdp3_trace.txt (khung mái vẽ tay trên ảnh). Ảnh chụp nghiêng nên mái lệch khỏi chân tường
(+0,139; +0,218) m cho mỗi mét chiều cao (đo trên tòa nhà 62 m); ở đây kéo mái về chân tường theo số tầng.
VERIFIED theo ảnh: vị trí, hướng, cỡ, kiểu và màu mái, tim ngõ. ESTIMATED: số tầng, chiều cao, cao độ nền (DEM 30 m), bề
rộng ngõ, mặt tiền, tường chắn. UNKNOWN: ranh giới hành chính chính xác của tổ, số nhà, chủ hộ (không ghi vào bản đồ)."""
import json, math, os, sys
import numpy as np
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.strtree import STRtree

here = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(here, "..", "data")
J = lambda n: json.load(open(os.path.join(D, n)))
LEAN = np.array((0.139, 0.218))
STOREY = 3.3
GAP_LANE, GAP_HOUSE, GAP_SITE = 0.35, 0.14, 0.5
JOIN = (-403.8, 543.6)      # ngõ chính gặp đường vòng sau trường
JOIN_W = (-408.4, 530.8)    # nhánh tây rẽ khỏi ngõ chính

# Tim ngõ đọc trên ảnh (OSM lệch 2-5 m). id -> (điểm, bề rộng m)
LANES = {
    "way/636702272:0": ([(-392, 421.8), (-396.5, 425.5), (-399.5, 429), (-401.4, 434.4), (-402.6, 441.9), (-405.1, 447.2), (-407.6, 453.8),
                         (-409.5, 458.8), (-410.4, 465), (-407.6, 470.6), (-405.8, 475.6), (-405.8, 480.6), (-408.3, 488.8), (-410.4, 493.8),
                         (-411.6, 503), (-410.6, 513.3), (-409.7, 522), JOIN_W, (-406.6, 536.4), JOIN], 4.4),
    "way/896412769:0": ([(-349.47, 296.54), (-354.83, 313.01), (-360.62, 328.35), (-371, 339.5), (-378.6, 346.5), (-382, 354), (-384.5, 359),
                         (-386.8, 365), (-388, 372), (-389, 378), (-390, 386), (-390.5, 391), (-389, 398), (-387, 405), (-386, 412), (-386.3, 416),
                         (-388, 419), (-392, 421.8)], 3.8),
    "way/636702284:0": ([JOIN, (-400.78, 547.78), (-395.15, 565.9), (-389.7, 577.92), (-383.12, 586.97), (-381.75, 588.85), (-370.42, 599.56),
                         (-360.22, 611.07), (-340.84, 646.88), (-309.8, 685.69), (-302.26, 693.92), (-296.82, 703.95)], 4.4),
    "way/636702284:w": ([JOIN_W, (-411.9, 530.4), (-417.5, 532.4), (-422.5, 534.2), (-426.9, 537.3), (-430, 540.8), (-431.6, 544.5),
                         (-433.8, 550.1), (-435, 554.5), (-436.3, 557)], 3.4),
    "way/896412768:0": ([(-383.12, 586.97), (-415, 595), (-418.9, 593.1), (-424.5, 587.5), (-429.5, 581.3), (-432, 577.5), (-437.6, 575), (-443.9, 575),
                         (-447.6, 577.5), (-451.4, 580), (-455, 583.8), (-456.5, 587), (-459, 594), (-462, 603), (-468.34, 608.6)], 3.8),
    "tdp3/901": ([(-399.5, 429), (-401.8, 422), (-402, 406.3)], 2.6),
    "tdp3/902": ([(-386.3, 416), (-382, 411.8), (-375, 409.5), (-368, 411), (-362, 411.5), (-352, 411), (-345, 407), (-341, 401), (-344, 393.5),
                  (-349.5, 387.5), (-355, 381.5)], 3.4),
    "tdp3/903": ([(-411.6, 503), (-419, 506), (-425.5, 508.5)], 2.0),
    "tdp3/904": ([(-459, 594), (-463, 591), (-470, 585.5), (-476, 580), (-480, 571), (-475, 560.6), (-469.4, 553.8)], 2.4),
}
# Ngõ OSM trùng ảnh, chỉ đặt bề rộng và mặt bê tông.
KEEP_LINE = {"way/636702273:0": 4.4, "way/636702283:0": 4.0, "way/636702286:0": 4.4, "way/636702288:0": 4.6, "way/885426026:0": 3.4,
             "way/885426028:0": 5.0, "way/896412765:0": 4.0, "way/896412766:0": 4.4, "way/896412767:0": 4.4}
# Nhà dữ liệu trong vùng vẫn giữ (ngoài phần đo tay, hoặc cụm mái đỏ lớn trên Phố Hà Sen).
STAY = {"73793828", "73793827", "57f49cf7", "9218c8df", "a04faf4f", "18abb835", "93ce53b3", "9b194263", "0cc4"}


def rect(o, u, s0, s1, t0, t1):
    n = np.array((-u[1], u[0]))
    return [tuple(o + u * s + n * t) for s, t in ((s0, t0), (s1, t0), (s1, t1), (s0, t1))]


class House:
    def __init__(self, tag, ring, floors, roof):
        self.tag, self.floors, self.roof = tag, floors, roof
        a, b, c, d = map(np.array, ring)
        self.u = (b - a) / np.linalg.norm(b - a)
        self.n = np.array((-self.u[1], self.u[0]))
        self.roof_ring = [tuple(p) for p in ring]
        self.o = a - LEAN * (floors * STOREY + 0.5)
        t = (c - b) @ self.n
        self.e = [0.0, float(np.linalg.norm(b - a)), min(0.0, t), max(0.0, t)]  # s0 s1 t0 t1
        self.e0 = list(self.e)

    def ring(self):
        return rect(self.o, self.u, *self.e)

    def poly(self):
        return Polygon(self.ring())

    def area(self):
        return (self.e[1] - self.e[0]) * (self.e[3] - self.e[2])

    def cuts(self, bad, gap):
        """Bốn cách xén một phía để hết đè lên `bad`: [(mét phải xén, chỉ số cạnh, giá trị mới)]."""
        parts = getattr(bad, "geoms", [bad])
        P = np.concatenate([np.array(q.exterior.coords) for q in parts if q.geom_type == "Polygon"]) - self.o
        s, t = P @ self.u, P @ self.n
        w, h = self.e[1] - self.e[0], self.e[3] - self.e[2]
        return sorted([((s.max() + gap - self.e[0]) * h, 0, s.max() + gap), ((self.e[1] - s.min() + gap) * h, 1, s.min() - gap),
                       ((t.max() + gap - self.e[2]) * w, 2, t.max() + gap), ((self.e[3] - t.min() + gap) * w, 3, t.min() - gap)])


def load_trace():
    out, o, tag, n = [], None, "", 0
    for line in open(os.path.join(here, "tdp3_trace.txt")):
        v = line.split("#")[0].split()
        if not v:
            continue
        if v[0][0] == "@":
            o, tag, n = (float(v[1]), float(v[2]), float(v[3]) if len(v) > 3 else 16.0), v[0][1:], 0
            continue
        p = [np.array((o[0] + float(v[i]) / o[2], o[1] - float(v[i + 1]) / o[2])) for i in (0, 2, 4)]
        u = (p[1] - p[0]) / np.linalg.norm(p[1] - p[0])
        m = np.array((-u[1], u[0]))
        k = (p[2] - p[0]) @ m
        out.append(House(f"{tag}.{n}", [p[0], p[1], p[1] + m * k, p[0] + m * k], int(v[6]), v[7]))
        n += 1
    return out


def smooth(line, joints):
    """Cùng phép bo góc với bake-roads.mjs, để nhà được xén theo đúng mép ngõ sẽ vẽ."""
    pts = [np.array(p, float) for p in line]
    fixed = [i in (0, len(pts) - 1) or tuple(line[i]) in joints for i in range(len(pts))]
    for _ in range(2):
        out, fx = [pts[0]], [True]
        for i in range(1, len(pts) - 1):
            if fixed[i]:
                out.append(pts[i]); fx.append(True); continue
            for j in (i - 1, i + 1):
                k = np.linalg.norm(pts[j] - pts[i])
                out.append(pts[i] + (pts[j] - pts[i]) * min(3, k * 0.25) / k); fx.append(False)
        out.append(pts[-1]); fx.append(True)
        pts, fixed = out, fx
    return [tuple(p) for p in pts]


def update_lanes(L):
    roads = {r["id"]: r for r in L["roads"]}
    for k, (pts, w) in LANES.items():
        r = roads.get(k)
        if r is None:
            r = {"id": k, "kind": "street", "highway": "service", "name": None, "north": True, "classWidth": 3.4, "sidewalks": roads["way/636702284:0"]["sidewalks"]}
            r["pointsSource"] = "Vẽ theo ảnh vệ tinh Esri z18 (OSM không có ngõ này)" if k.startswith("tdp3") else "Tách từ way/636702284, tim ngõ theo ảnh Esri z18"
            L["roads"].append(r)
        else:
            r.setdefault("osmPoints", r["points"])
            r["pointsSource"] = "Tim ngõ theo ảnh vệ tinh Esri z18; điểm OSM gốc ở osmPoints"
        r["points"] = [list(p) for p in pts]
        KEEP_LINE[k] = w
    for k, w in KEEP_LINE.items():
        r = next(r for r in L["roads"] if r["id"] == k)
        r.update({"lane": True, "width": w, "twoWay": w >= 4, "surface": "concrete", "widthSource": "ESTIMATED: đọc khoảng hở giữa nhà trên ảnh Esri z18"})


def main():
    L = J("focus_layers.json")
    update_lanes(L)
    json.dump(L, open(os.path.join(D, "focus_layers.json"), "w"), ensure_ascii=False)
    LM = J("landmarks.json")
    LM["replaces"] = [i for i in LM["replaces"] if i not in set(LM.get("tdp3", []))]
    LM["rings"] = [r for r in LM["rings"] if not r["id"].startswith("tdp3/")]
    H = load_trace()
    use = {}
    for r in L["roads"]:
        for p in r["points"]:
            use[tuple(p)] = use.get(tuple(p), 0) + 1
    joints = {p for p, n in use.items() if n > 1}
    area = unary_union([h.poly() for h in H])
    lanes = []
    for r in L["roads"]:
        if r["kind"] == "path" or len(r["points"]) < 2:
            continue
        ls = LineString(smooth([tuple(p) for p in r["points"]], joints))
        if ls.distance(area) < 25:
            lanes.append((r["id"], ls, float(r["width"]) / 2 + (2.0 if r["kind"] == "main" else 0)))
    # Nhà dữ liệu bị thay: nằm trong vùng đã đo tay.
    zone = area.buffer(13).buffer(-10)
    replaced, kept = [], []
    hidden = set(J("hidden_buildings.json")["ids"])
    old = set(LM["replaces"])
    fixes = J("building_fixes.json") if os.path.exists(os.path.join(D, "building_fixes.json")) else {"hide": [], "rings": {}}
    for b in L["buildings"]:
        if b["id"] in old:
            continue
        p = Polygon(b["polygons"][0][0]).buffer(0)
        if p.distance(area) > 6:
            continue
        ov = p.intersection(area).area / p.area
        if b["id"][-8:] not in STAY and (ov > 0.1 or zone.contains(p.centroid)):
            replaced.append(b["id"])
        elif b["id"] not in hidden:
            kept.append(p)
    solid = [("site", Polygon(s["ring"]).buffer(0)) for s in LM["sites"]] + [("site", Polygon(r["ring"]).buffer(0)) for r in LM["rings"]] + [("kept", p) for p in kept]
    solid = [(k, p) for k, p in solid if p.distance(area) < 5]
    report = {"lane": 0, "site": 0, "pair": 0, "drop": []}

    def trim(h, bad, gap, why):
        for _, i, v in h.cuts(bad, gap):
            e = list(h.e)
            e[i] = v
            if e[1] - e[0] >= 2.2 and e[3] - e[2] >= 2.2:
                h.e = e
                report[why] += 1
                return True
        report["drop"].append(h.tag)
        return False

    alive = []
    for h in H:
        ok = True
        for _ in range(6):
            p, hit = h.poly(), False
            for _, ls, w in lanes:
                x = p.intersection(ls.buffer(w + GAP_LANE))
                if x.area > 0.01:
                    ok, hit = trim(h, x, 0.0, "lane"), True
                    break
            if not hit:
                for _, q in solid:
                    x = p.intersection(q.buffer(GAP_SITE, join_style="mitre"))
                    if x.area > 0.01:
                        ok, hit = trim(h, x, 0.0, "site"), True
                        break
            if not hit or not ok:
                break
        if ok and h.area() > 0.35 * (h.e0[1] - h.e0[0]) * (h.e0[3] - h.e0[2]) or ok and h.area() > 30:
            alive.append(h)
        elif ok:
            report["drop"].append(h.tag)
    H = alive
    for _ in range(12):
        P = [h.poly() for h in H]
        T, n, dead = STRtree(P), 0, set()
        for i, h in enumerate(H):
            for j in T.query(P[i].buffer(GAP_HOUSE)):
                if j <= i or i in dead or j in dead:
                    continue
                a, b = H[i], H[j]
                x = a.poly().intersection(b.poly().buffer(GAP_HOUSE / 2, join_style="mitre"))
                if a.poly().distance(b.poly()) >= GAP_HOUSE * 0.9:
                    continue
                n += 1
                if x.area < 1e-4:  # chỉ sát nhau: tách một khe
                    x = a.poly().buffer(GAP_HOUSE / 2, join_style="mitre").intersection(b.poly().buffer(GAP_HOUSE / 2, join_style="mitre"))
                    if x.area < 1e-6:
                        continue
                # Căn nào xén ít hơn (theo phần diện tích của mình) thì xén căn đó.
                ca, cb = a.cuts(x, 0.02), b.cuts(a.poly().intersection(b.poly()) if a.poly().intersection(b.poly()).area > 1e-3 else x, GAP_HOUSE)
                if ca[0][0] / a.area() <= cb[0][0] / b.area():
                    if not trim(a, x, 0.02, "pair"):
                        dead.add(i)
                else:
                    y = b.poly().intersection(a.poly().buffer(GAP_HOUSE, join_style="mitre"))
                    if y.area > 1e-6 and not trim(b, y, 0.0, "pair"):
                        dead.add(j)
        H = [h for i, h in enumerate(H) if i not in dead]
        if n == 0:
            break
    H = [h for h in H if h.area() >= 7]
    P = [h.poly() for h in H]
    T = STRtree(P)
    bad = sum(1 for i, p in enumerate(P) for j in T.query(p) if j > i and p.intersection(P[j]).area > 0.001)
    bad_lane = sum(1 for p in P for _, ls, w in lanes if ls.buffer(w + 0.2).intersects(p))
    cut = np.array([1 - h.area() / ((h.e0[1] - h.e0[0]) * (h.e0[3] - h.e0[2])) for h in H])

    colors = json.load(open(os.path.join(here, "tdp3_roofs.json"))) if os.path.exists(os.path.join(here, "tdp3_roofs.json")) else {}
    out = []
    for h in H:
        r = h.ring()
        out.append({"id": "tdp3/" + h.tag, "ring": [[round(float(x), 2), round(float(z), 2)] for x, z in r], "floors": h.floors, "roof": h.roof, "color": colors.get(h.tag)})
    faces(out, lanes, [p for _, p in solid])
    json.dump({"status": __doc__.split("Nguồn mặt bằng")[1].strip(), "houses": out, "around": [[[round(float(x), 2), round(float(z), 2)] for x, z in p.exterior.coords[:-1]] for k, p in solid if k == "kept"], "lanes": {k: [[round(x, 2), round(z, 2)] for x, z in ls.coords] + [w] for k, ls, w in lanes if k in KEEP_LINE}},
              open(os.path.join(D, "tdp3.json"), "w"), ensure_ascii=False)
    LM["rings"] += [{"id": h["id"], "ring": h["ring"]} for h in out]
    LM["tdp3"] = replaced
    LM["replaces"] += replaced
    json.dump(LM, open(os.path.join(D, "landmarks.json"), "w"), ensure_ascii=False)
    print(f"tdp3: {len(H)} nhà (đo {len(load_trace())}), thay {len(replaced)} nhà dữ liệu, giữ {len(kept)} nhà cạnh; xén ngõ {report['lane']}, trường/nhà giữ {report['site']}, "
          f"cặp {report['pair']}; bỏ {report['drop']}; còn chồng {bad}, chạm ngõ {bad_lane}; bị xén >25%: {(cut > .25).sum()}, trung vị {np.median(cut):.1%}")


def faces(houses, lanes, solid):
    """Mặt tiền: cạnh nhìn thẳng ra ngõ gần nhất; không thì cạnh có khoảng trống lớn nhất phía trước."""
    P = [Polygon(h["ring"]) for h in houses]
    allp = P + solid
    T = STRtree(allp)
    for i, h in enumerate(houses):
        r = [np.array(p) for p in h["ring"]]
        best = None
        free = []
        for k in range(4):
            a, b = r[k], r[(k + 1) % 4]
            d = (b - a) / np.linalg.norm(b - a)
            n = np.array((d[1], -d[0]))
            if P[i].contains(Point(*((a + b) / 2 + n * 0.2))):
                n = -n
            m = (a + b) / 2
            length = float(np.linalg.norm(b - a))
            hits = []
            for f in (0.25, 0.5, 0.75):  # khoảng trống phía trước cạnh
                q = a + (b - a) * f
                ray = LineString([q + n * 0.05, q + n * 25])
                w = min([ray.intersection(allp[j]).distance(Point(*q)) for j in T.query(ray) if j != i and ray.intersects(allp[j])] or [25.0])
                hits.append(w)
                for key, ls, hw in lanes:
                    x = ray.intersection(ls)
                    if x.is_empty:
                        continue
                    dist = Point(*q).distance(x) - hw
                    if dist < w and dist < 14:
                        s = dist + 2.0 * (length > 9) - 0.6 * (length < 7)
                        if best is None or s < best[0]:
                            best = (s, k, key, round(dist, 2))
            free.append((np.median(hits), k))
        if best:
            h["front"], h["lane"], h["setback"] = best[1], best[2], best[3]
        else:
            w, k = max(free)
            h["front"], h["free"] = k, round(float(w), 1)
        h["open"] = [round(float(w), 1) for w, _ in sorted(free, key=lambda q: q[1])]
        # Khoảng hở thật tới nhà khác quanh từng cạnh (để mái đua, ban công không chạm nhà bên).
        near = [allp[j] for j in T.query(P[i].buffer(3)) if j != i]
        others = unary_union(near) if near else None
        lane_u = unary_union([ls.buffer(hw) for _, ls, hw in lanes if ls.distance(P[i]) < 14] or [Polygon()])
        h["gap"] = [round(min(2.0, LineString([r[k], r[(k + 1) % 4]]).distance(others)) if near else 2.0, 2) for k in range(4)]
        k = h["front"]
        a, b = r[k], r[(k + 1) % 4]
        d = (b - a) / np.linalg.norm(b - a)
        n = (a + b) / 2 - sum(r) / 4
        n /= np.linalg.norm(n)
        far = unary_union([allp[j] for j in T.query(P[i].buffer(12)) if j != i] or [Polygon()])
        slab = lambda t0, t1, side: Polygon([a + d * side + n * t0, b - d * side + n * t0, b - d * side + n * t1, a + d * side + n * t1])
        h["balcony"] = next((q for q in (1.1, 0.95, 0.8, 0.65, 0.5) if (best is None or q <= h["setback"] + 0.6) and slab(0.02, q + (0.1 if best else q + 0.3), 0.18).distance(far) > 0.08), 0.0)
        if best and 1.7 <= h["setback"] < 9:
            t = h["setback"] - 0.35
            yard = slab(0.05, t, 0.0)
            while t > 1.2 and (yard.distance(far) < 0.12 or yard.distance(lane_u) < 0.2):
                t -= 0.25
                yard = slab(0.05, t, 0.0)
            if t > 1.2:
                h["yard"] = round(float(t), 2)


SUB = 4
BOX = (-590, 335, -240, 815)
FLOOR = 0.14        # m: thềm cửa cao hơn mặt ngõ tại cửa


def refine(F, G, roads, LM):
    """Mặt đất mịn quanh nhà và ngõ của tổ. G: mặt nền 5 m (đã có đường); roads: đường đã giải cao độ (p, h, y).
    Ngõ phẳng theo chiều ngang, dốc theo chiều dọc; nền trước cửa ngang ngõ; sau nhà đất tự đi theo sườn, chỗ hụt do móng nhà che."""
    import scipy.sparse as sp
    from scipy import ndimage
    from scipy.sparse.linalg import spsolve
    import shapely
    T = J("tdp3.json")
    step, X0, ZT = F["step"], F["x0"], F["zTop"]
    i0, i1 = int((BOX[0] - X0) / step), int((BOX[2] - X0) / step)
    j0, j1 = int((ZT - BOX[3]) / step), int((ZT - BOX[1]) / step)
    ni, nj, r = i1 - i0, j1 - j0, step / SUB
    x0, zt = X0 + i0 * step, ZT - j0 * step
    gx, gz = np.meshgrid(x0 + np.arange(ni * SUB + 1) * r, zt - np.arange(nj * SUB + 1) * r)
    sh, P = gx.shape, shapely.points(gx, gz)
    fi, fj = np.arange(ni * SUB + 1) / SUB, np.arange(nj * SUB + 1) / SUB
    a, b = np.minimum(fi.astype(int), ni - 1), np.minimum(fj.astype(int), nj - 1)
    u, v = np.meshgrid(fi - a, fj - b)
    A, B = np.meshgrid(a, b)
    sub = G[j0:j1 + 1, i0:i1 + 1]
    q = lambda dj, di: sub[B + dj, A + di]
    base = np.where(u + v <= 1, q(0, 0) + (q(0, 1) - q(0, 0)) * u + (q(1, 0) - q(0, 0)) * v,
                    q(1, 1) + (q(1, 0) - q(1, 1)) * (1 - u) + (q(0, 1) - q(1, 1)) * (1 - v))  # đúng hai tam giác của lưới 5 m
    houses = T["houses"]
    poly = [Polygon(h["ring"]) for h in houses]
    built = unary_union(poly)
    ids = set(T["lanes"])
    lanes = [k for k in roads if k["id"] in ids]
    lane_area = unary_union([LineString(k["p"]).buffer(float(np.max(k["h"]))) for k in lanes])
    # ---- ô 5 m được chia nhỏ ----
    want = shapely.distance(unary_union([built, lane_area]), shapely.points(*np.meshgrid(x0 + (np.arange(ni) + .5) * step, zt - (np.arange(nj) + .5) * step))) < 7.5
    sites = unary_union([Polygon(s["ring"]).buffer(0) for s in LM["sites"]] + [Polygon(p) for p in [k["ring"] for k in LM["rings"] if not k["id"].startswith("tdp3/")]])
    big = unary_union([LineString(k["p"]).buffer(float(np.max(k["h"])) + k["sidewalk"] + 1.5) for k in roads if k["kind"] == "main"])
    cx, cz = np.meshgrid(x0 + np.arange(ni) * step, zt - np.arange(nj) * step)
    cellbox = shapely.box(cx, cz - step, cx + step, cz)
    # Ô chạm sân trường chỉ được chia nhỏ khi có ngõ sát bên (ngõ cao hơn sân thì đất phải đổi cao độ trong khoảng hẹp).
    near_lane = shapely.intersects(cellbox, lane_area.buffer(2.6))
    cells = want & (near_lane | ~shapely.intersects(cellbox, sites.buffer(0.5))) & ~shapely.intersects(cellbox, big)
    cells[[0, -1]] = False; cells[:, [0, -1]] = False
    cells &= ndimage.uniform_filter(cells.astype(float), 3) > 0.34  # bỏ ô lẻ
    # Nút nằm trong hẳn vùng ô mịn mới được đổi; mép vùng giữ đúng mặt lưới 5 m để không hở khe.
    node = np.zeros(sh, int)
    big_c = np.kron(cells, np.ones((SUB, SUB), int))
    for dj in (0, 1):
        for di in (0, 1):
            node[dj:sh[0] - 1 + dj, di:sh[1] - 1 + di] += big_c
    inner = node == 4
    in_site = shapely.contains_xy(sites.buffer(0.3), gx, gz)
    H = np.where(inner & ~in_site, np.nan, base)

    # ---- mặt ngõ ----
    dl = np.full(sh, np.inf)
    num, den = np.zeros(sh), np.zeros(sh)
    for k in lanes:
        p, y, hw = k["p"], np.asarray(k["y"]), k["h"]
        for i in range(len(p) - 1):
            c, e = p[i], p[i + 1]
            reach = 10.0
            m = (gx > min(c[0], e[0]) - reach) & (gx < max(c[0], e[0]) + reach) & (gz > min(c[1], e[1]) - reach) & (gz < max(c[1], e[1]) + reach)
            ab = e - c
            raw_t = ((gx[m] - c[0]) * ab[0] + (gz[m] - c[1]) * ab[1]) / (ab @ ab)
            t = np.clip(raw_t, 0, 1)
            d = np.hypot(gx[m] - c[0] - ab[0] * t, gz[m] - c[1] - ab[1] * t) - (hw[i] * (1 - t) + hw[i + 1] * t)
            yy = y[i] * (1 - t) + y[i + 1] * t
            w = 1 / (np.maximum(d, 0) + 0.25) ** 4
            num[m] += w * yy; den[m] += w
            dl[m] = np.minimum(dl[m], d)
    ylane = np.where(den > 0, num / np.maximum(den, 1e-12), np.nan)
    band = (dl < 1.15) & np.isfinite(ylane)
    # Lòng ngõ làm mịn thêm: chỗ nhiều ngõ gặp nhau không gợn.
    w0 = band.astype(float)
    ys = np.where(band, ylane, 0)
    k3 = np.array([[1, 2, 1], [2, 4, 2], [1, 2, 1]], float)
    for _ in range(4):
        ys = np.where(band, ndimage.convolve(ys * w0, k3) / np.maximum(ndimage.convolve(w0, k3), 1e-9), 0)
    use = band & inner
    H[use] = ys[use]
    yl = lambda x, z: float(ndimage.map_coordinates(np.where(np.isfinite(ylane), ylane, base), [[(zt - z) / r], [(x - x0) / r]], order=1, mode="nearest")[0])
    ya = lambda M, x, z: float(ndimage.map_coordinates(M, [[(zt - z) / r], [(x - x0) / r]], order=1, mode="nearest")[0])

    # ---- cao độ sàn từng nhà ----
    natural = ndimage.gaussian_filter(base, 2.0 / r)
    floor, fixed_floor = np.zeros(len(houses)), np.zeros(len(houses), bool)
    for i, h in enumerate(houses):
        R = [np.array(p) for p in h["ring"]]
        c = sum(R) / 4
        k = h["front"]
        e0, e1 = R[k], R[(k + 1) % 4]
        g = float(ya(natural, *c))
        if "lane" in h and h["setback"] < 9:
            nrm = (e0 + e1) / 2 - c
            nrm /= np.linalg.norm(nrm)
            s = max(h["setback"], 0.3)
            ys0, ys1 = (yl(*(e + nrm * (s + 0.4))) for e in (e0, e1))
            up = 0.0 if ys0 >= ys1 else 1.0
            L = np.linalg.norm(e1 - e0)
            f = up + (0.5 - up) * (0.62 if L > 6 else 0.75)  # tâm cửa lệch về đầu cao của mặt tiền
            yd = ys0 * (1 - f) + ys1 * f
            slack = 0.10 + 0.22 * max(h["setback"] - 1.2, 0)
            y = yd + float(np.clip(g - yd, -slack, slack)) + FLOOR
            h["door"] = round(float(f), 2)
            h["laneY"] = [round(ys0, 2), round(ys1, 2)]
            fixed_floor[i] = True
        else:
            y = g + 0.2
        floor[i] = y
    # Nhà phía trong: bám sườn đất nhưng không nhảy bậc lạ so với nhà sát bên.
    tree = STRtree(poly)
    nb = [[j for j in tree.query(p.buffer(2.5)) if j != i and p.distance(poly[j]) < 2.5] for i, p in enumerate(poly)]
    g0 = floor.copy()
    for _ in range(40):
        for i in np.flatnonzero(~fixed_floor):
            if nb[i]:
                f_nb = [floor[j] for j in nb[i]]
                y = 0.6 * g0[i] + 0.4 * np.mean(f_nb)
                floor[i] = np.clip(y, max(f_nb) - 3.0, min(f_nb) + 3.0) if max(f_nb) - 3.0 <= min(f_nb) + 3.0 else np.mean(f_nb)

    # ---- nền quanh nhà ----
    owner = np.full(sh, -1)
    yard = np.zeros(sh, bool)
    for i, h in enumerate(houses):
        ins = shapely.contains_xy(poly[i].buffer(0.05), gx, gz) & inner & ~band
        owner[ins] = i
        R = [np.array(p) for p in h["ring"]]
        k = h["front"]
        e0, e1 = R[k], R[(k + 1) % 4]
        nrm = (e0 + e1) / 2 - sum(R) / 4
        nrm /= np.linalg.norm(nrm)
        out = min(max(h.get("setback", h.get("free", 2.0)) - 0.9, 0.0), 1.6)
        strip = Polygon([e0 - nrm * 1.5, e1 - nrm * 1.5, e1 + nrm * out, e0 + nrm * out])
        m = shapely.contains_xy(strip, gx, gz) & inner & ~band & np.isnan(H)
        others = tree.query(strip)
        for j in others:
            if j != i and poly[j].intersects(strip):
                m &= ~shapely.contains_xy(poly[j].buffer(0.05), gx, gz)
        H[m] = floor[i] - 0.13
        yard |= m
        if "lane" not in h:
            H[ins & np.isnan(H)] = floor[i] - 0.13

    # ---- giải phần đất còn lại ----
    idx = np.arange(gx.size).reshape(sh)
    e = np.r_[idx[:, :-1].ravel(), idx[:-1].ravel()]
    f = np.r_[idx[:, 1:].ravel(), idx[1:].ravel()]
    W = sp.coo_matrix((np.ones(len(e)), (e, f)), (gx.size,) * 2)
    W = (W + W.T).tocsr()
    trust = np.where(owner >= 0, 0.004, 0.02).ravel()
    cap = np.where(owner >= 0, floor[np.maximum(owner, 0)] - 0.13, np.inf)
    # Sát tường ngoài: đất không vùi quá 1,7 m tường, móng không lộ quá 3 m (taluy đứng thì lùi ra xa nhà).
    low = np.full(sh, -np.inf)
    for i, p in enumerate(poly):
        m = shapely.contains_xy(p.buffer(1.5), gx, gz) & (owner < 0)
        cap[m] = np.minimum(cap[m], floor[i] + 1.7)
        low[m] = np.maximum(low[m], floor[i] - 3.0)
    low = np.minimum(low, cap)
    known = ~np.isnan(H)
    val = np.where(known, H, 0.0)
    for _ in range(8):
        free = ~known.ravel()
        M = sp.diags(np.asarray(W.sum(1)).ravel() + trust) - W
        h_ = val.ravel().copy()
        rhs = (trust * base.ravel())[free] - M[free][:, ~free] @ h_[~free]
        h_[free] = spsolve(M[free][:, free].tocsc(), rhs, permc_spec="MMD_AT_PLUS_A")
        S = h_.reshape(sh)
        over, under = ~known & (S > cap + 0.01), ~known & (S < low - 0.01)
        if not (over | under).any():
            break
        known = known | over | under
        val = np.where(over, cap, np.where(under, low, val))
    H = S

    # Trong nhà: đất không được nhô khỏi tường phía thấp (móng nhà che chỗ hụt).
    gy, gx_ = np.gradient(H, r)
    slope = np.hypot(gx_, gy)
    outside = (owner < 0) & inner & ~band
    d_h = shapely.distance(built, P)
    open_ = ((dl < 2.4) | (d_h < 1.6)) & (node > 0)
    rock = np.clip((slope - 1.1) / 0.6, 0, 1) * outside * (d_h > 0.6)
    G = G.copy()
    c = H[::SUB, ::SUB]
    ch = inner[::SUB, ::SUB]
    G[j0:j1 + 1, i0:i1 + 1] = np.where(ch, c, sub)
    H.astype("<f4").tofile(os.path.join(D, "tdp3_fine.f32"))
    np.stack([(rock * 255).astype("u1"), np.zeros(sh, "u1"), (open_ * 255).astype("u1")], -1).tofile(os.path.join(D, "tdp3_fine.u8"))
    cells.astype("u1").tofile(os.path.join(D, "tdp3_cells.u8"))

    trees = greens(built, lane_area, sites, big, T.get("around", []))
    poles = lamp_posts(lanes, built, lane_area, sites, big, unary_union([yard_of(h) for h in houses if "yard" in h]))

    # ---- mép ngõ hụt hoặc có taluy: chỗ dựng tường chắn, lan can ----
    walls = edge_walls(lanes, roads, H, ya, built, lane_area, sites, x0, zt, r)
    out = []
    for i, h in enumerate(houses):
        o = {k: h[k] for k in ("id", "ring", "floors", "roof", "color", "front", "open") }
        o.update({k: h[k] for k in ("gap", "balcony", "yard", "lane", "setback", "free", "door", "laneY") if k in h})
        o["y"] = round(float(floor[i]), 2)
        out.append(o)
    json.dump({"status": T["status"], "x0": x0, "zTop": zt, "step": r, "nx": sh[1], "nz": sh[0], "sub": SUB, "i0": i0, "j0": j0, "ni": ni, "nj": nj,
               "place": {"id": "to-dan-pho-3", "name": "Tổ dân phố 3", "game": [-384.4, 584.4], "look": [-395.0, 562.0]}, "houses": out, "walls": walls, "trees": trees, "poles": poles, "lanes": {k["id"]: {"w": round(float(2 * np.median(k["h"])), 2), "p": [[round(float(a), 2), round(float(b), 2), round(float(c), 2)] for (a, b), c in zip(k["p"], k["y"])]} for k in lanes}},
              open(os.path.join(D, "tdp3_ground.json"), "w"), ensure_ascii=False)
    gr = {k["id"]: float(np.abs(np.diff(k["y"])).max() / k["ds"]) for k in lanes}
    print(f"Tổ dân phố 3: {int(cells.sum())} ô mịn, {len(houses)} nhà ({int(fixed_floor.sum())} nhà ngang ngõ); dốc ngõ tối đa " +
          ", ".join(f"{k.split('/')[1]} {v:.0%}" for k, v in gr.items()) + f"; {len(walls)} đoạn tường chắn/lan can; dốc đất ngoài nhà p95 {np.percentile(slope[outside], 95):.2f}")
    return G


def yard_of(h):
    r = [np.array(p) for p in h["ring"]]
    a, b = r[h["front"]], r[(h["front"] + 1) % 4]
    n = (a + b) / 2 - sum(r) / 4
    n /= np.linalg.norm(n)
    return Polygon([a, b, b + n * h["yard"], a + n * h["yard"]])


def greens(built, lane_area, sites, big, around):
    """Cây trong vườn: chỗ ảnh vệ tinh thấy tán lá, cách nhà và ngõ. Loài, chiều cao: TRANG TRÍ; vị trí theo mảng xanh trên ảnh."""
    from scipy import ndimage
    m = json.load(open(os.path.join(here, "tdp3_green.json")))
    g = np.fromfile(os.path.join(here, "tdp3_green.u8"), "u1").reshape(m["rows"], m["cols"]) > 0
    deep = ndimage.distance_transform_edt(np.pad(g, 1))[1:-1, 1:-1]
    walls = unary_union([built] + [Polygon(r).buffer(0) for r in around])
    rng = np.random.default_rng(3003)
    pts, grid = [], {}
    cand = np.argwhere(g)
    for j, i in cand[rng.permutation(len(cand))]:
        x, z = m["west"] + i + rng.random(), m["north"] - j - rng.random()
        p = Point(x, z)
        dw, dl = walls.distance(p), lane_area.distance(p)
        if min(built.distance(p), dl) > 15 or dw < 1.0 or dl < 0.8 or sites.distance(p) < 1.0 or big.distance(p) < 1.0:
            continue
        r = float(min(3.4, dw + 0.35, dl + 1.4, deep[j, i] + 1.0))  # bán kính tán
        if r < 1.1:
            continue
        key = (int(x // 4), int(z // 4))
        if any(math.hypot(x - q[0], z - q[1]) < 0.72 * (r + q[2]) for a in (-1, 0, 1) for b in (-1, 0, 1) for q in grid.get((key[0] + a, key[1] + b), [])):
            continue
        q = [round(float(x), 2), round(float(z), 2), round(r, 2)]
        grid.setdefault(key, []).append(q)
        pts.append(q)
    return pts


def lamp_posts(lanes, built, lane_area, sites, big, yards):
    """Cột điện bê tông dọc ngõ cách nhau ~27 m (TRANG TRÍ: ảnh vệ tinh không đủ nét để thấy cột)."""
    out = []
    for k in lanes:
        ls, hw = LineString(k["p"]), float(np.median(k["h"]))
        if hw < 1.6:
            continue
        s, side, line = 7.0, 1, []
        while s < ls.length - 3:
            hit = None
            for ds in (0, 1.5, -1.5, 3, -3, 4.5, 6, 7.5, 9):
                if not 2 < s + ds < ls.length - 2:
                    continue
                p, q = np.array(ls.interpolate(s + ds).coords[0]), np.array(ls.interpolate(s + ds + 0.4).coords[0])
                d = (q - p) / np.linalg.norm(q - p)
                for sd in (side, -side):
                    n = np.array((-d[1], d[0])) * sd
                    for off in (0.32, 0.55, 0.8):
                        c = Point(*(p + n * (hw + off)))
                        if built.distance(c) > 0.24 and lane_area.distance(c) > 0.2 and sites.distance(c) > 0.4 and big.distance(c) > 0.5 and not yards.contains(c) \
                                and all(math.hypot(c.x - o["p"][0], c.y - o["p"][1]) > 13 for o in out):
                            hit = {"p": [round(c.x, 2), round(c.y, 2)], "to": [round(float(-n[0]), 3), round(float(-n[1]), 3)], "lane": k["id"], "side": sd}
                            break
                    if hit:
                        break
                if hit:
                    side = hit["side"]
                    s += ds
                    out.append(hit)
                    break
            s += 27
    return out


def edge_walls(lanes, roads, H, ya, built, lane_area, sites, x0, zt, r):
    out = []
    for k in lanes:
        ls = LineString(k["p"])
        for side in (1, -1):
            run = []
            hw = float(np.median(k["h"]))
            for s in np.arange(0.6, ls.length - 0.5, 1.0):
                p, q = np.array(ls.interpolate(s).coords[0]), np.array(ls.interpolate(min(s + 0.5, ls.length)).coords[0])
                d = (q - p) / np.linalg.norm(q - p)
                n = np.array((-d[1], d[0])) * side
                e = p + n * (hw + 0.18)
                y = float(ya(H, *(p + n * hw * 0.8)))
                far = [float(ya(H, *(e + n * t))) for t in (2.2, 3.4)]
                clear = LineString([e, e + n * 2.0]).distance(built) > 0.05 and not Point(*e).buffer(0.1).intersects(lane_area) and not Point(*e).buffer(0.25).intersects(sites) \
                    and LineString([p + n * (hw + 0.3), e + n * 1.6]).distance(lane_area) > 0.05
                drop = y - min(far)
                kind = "rail" if drop > 0.75 else ("bank" if drop < -0.75 and max(far) - y > 0.75 else "")
                if clear and kind and (not run or run[0] == kind):
                    if not run:
                        run = [kind, []]
                    run[1].append([round(float(e[0]), 2), round(float(e[1]), 2), round(y, 2), round(max(far) if kind == "bank" else min(far), 2)])
                else:
                    if run and len(run[1]) >= 3:
                        out.append({"kind": run[0], "lane": k["id"], "side": side, "pts": run[1]})
                    run = []
            if run and len(run[1]) >= 3:
                out.append({"kind": run[0], "lane": k["id"], "side": side, "pts": run[1]})
        out = [w for w in out if w["kind"] == "rail" or len(w["pts"]) >= 6]  # một mảng tường ngắn đứng trơ thì để taluy đất
        # Đầu ngõ cụt mà đất phía trước tụt xuống: lan can chắn ngang.
        others = unary_union([LineString(o["p"]).buffer(float(np.median(o["h"]))) for o in roads if o is not k and o["kind"] != "path"])
        for end in (0.0, ls.length):
            p, q = np.array(ls.interpolate(end).coords[0]), np.array(ls.interpolate(abs(end - 1.0)).coords[0])
            d = (p - q) / np.linalg.norm(p - q)
            if Point(*(p + d * 0.5)).distance(others) < 0.3:
                continue
            n, run = np.array((-d[1], d[0])), []
            for t in np.linspace(-hw - 0.1, hw + 0.1, 5):
                e = p + d * 0.5 + n * t
                y, far = float(ya(H, *(p + n * t * 0.8))), min(float(ya(H, *(e + d * u))) for u in (1.6, 2.8))
                if y - far > 0.75 and LineString([e, e + d * 0.6]).distance(built) > 0.05:
                    run.append([round(float(e[0]), 2), round(float(e[1]), 2), round(y, 2), round(far, 2)])
            if len(run) >= 3:
                out.append({"kind": "rail", "lane": k["id"], "side": 0, "pts": run})
    return out


if __name__ == "__main__":
    main()
