"""Pháo đài Thần công (cứ điểm 177): mặt đất mịn 1,25 m, hố pháo, hào, hầm, lối đi -> data/fort_ground.json, fort_fine.f32/.u8, fort_cells.u8.

Chạy SAU CÙNG, sau mọi lần nướng đường (bake-roads.mjs, road-marks.py): python3 tools/fort.py   (cần numpy, scipy, shapely, pillow)
Vị trí: OpenStreetMap (khẩu số 1, số 2, hầm chữ U, phòng truyền thống, sân bay, khu trưng bày đạn, lối đi) và ảnh Esri World Imagery
(mái, sân, bệ). Cao độ nền, độ sâu hố, độ cao từng sân, chiều dài hào: ESTIMATED theo ảnh chụp, vì DEM 30 m không thấy các chi tiết này.
Lối đi chỉ dời khỏi tim OSM ở chỗ phải vòng qua hố pháo, nhà và hào (tối đa ~6 m); tim gốc vẫn nằm trong focus_layers.json.
"""
import json, os
import numpy as np
import scipy.sparse as sp
from PIL import Image
from scipy import ndimage
from scipy.sparse.linalg import spsolve
from shapely import contains_xy, distance, points, prepare
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
STEP, SUB = 1.25, 4
I0, J0, NI, NJ = 279, 287, 69, 24
V = lambda *p: np.array(p, float)


def rect(c, u, l, w):
    """Chữ nhật tâm c, trục dài u, dài l, rộng w."""
    c, u = V(*c), V(*u) / np.hypot(*u)
    n = V(-u[1], u[0])
    return [tuple(c + u * a * l / 2 + n * b * w / 2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


# ---------- bố trí (tọa độ game: x Đông, z Bắc) ----------
G1 = {"c": (561.7, -479.6), "r": 4.2, "rim": 127.0, "floor": 124.7, "az": 250.0}
G2 = {"c": (747.7, -430.6), "r": 4.9, "rim": 132.3, "floor": 130.0, "az": 280.0}
AIR = {"c": (732.0, -452.0), "r": 13.6, "y": 137.9}
SHOW = {"c": (754.6, -444.6), "r": 4.6, "y": 131.4}
WEST = {"c": (520.8, -474.0), "r": 5.6, "y": 123.0}
RING = {"c": (794.0, -402.5), "r": 6.6, "y": 126.9}
MUS_U = (0.885, 0.466)
MUSEUM = {"c": (673.5, -444.2), "u": MUS_U, "l": 20.0, "w": 6.4, "y": 124.3}
TANK_U = (0.42, 0.907)
TANK = {"c": (759.5, -416.3), "u": TANK_U, "l": 11.5, "w": 4.4, "y": 127.9}
TERRACE = {"ring": [(750, -409.5), (750, -401), (760, -396.2), (781, -396.6), (781, -419.6), (769.6, -419.6), (766.2, -410.6)], "y": 127.7}
TURN = {"ring": [(648.5, -480.5), (662.5, -480), (666, -471), (661, -466.5), (651, -467.3)], "y": 133.4}
SHELTER = {"ring": [(651.1, -478.7), (646.9, -477.9), (646.5, -471.6), (653.6, -468.6)], "y": 133.4}
MOUTHS = {"ring": [(685.5, -428.4), (685.5, -421.5), (706.5, -420.5), (706.5, -427.4), (699.4, -428.0), (699.4, -430.6), (692.4, -430.6), (692.4, -428.8)], "y": 122.4}
DEPOT = {"c": (652.2, -459.0), "w": 5.4, "d": 5.6, "y": 125.8}
NESTS = [{"c": (579.0, -472.6), "r": 2.7, "y": 128.0}, {"c": (588.6, -488.4), "r": 2.4, "y": 130.4},
         {"c": (600.6, -487.6), "r": 2.6, "y": 130.8}, {"c": (618.3, -493.4), "r": 3.0, "y": 132.2}]  # ụ pháo phòng không
# Hào: tim, bề rộng, cao độ sàn và cao độ đất hai bên ở từng đỉnh.
TRENCH = [
    {"id": "g1-bac", "p": [(562.4, -475.9), (564.0, -471.0), (564.6, -466.6)], "w": 1.7, "floor": [124.7, 124.55, 124.3], "top": [127.0, 126.1, 124.4]},
    {"id": "g2-bac", "p": [(747.35, -426.0), (746.8, -421.4), (747.1, -414.6)], "w": 1.5, "floor": [130.0, 129.75, 127.75], "top": [132.4, 132.4, 127.9]},
    {"id": "g2-dong", "p": [(751.3, -427.5), (753.4, -421.5), (759.4, -408.6)], "w": 1.6, "floor": [130.0, 129.4, 127.7], "top": [132.4, 131.9, 127.8]},
    {"id": "g2-nam", "p": [(749.2, -435.1), (752.5, -441.5)], "w": 1.6, "floor": [130.0, 131.4], "top": [132.4, 132.2]},
]
TUNNEL = {"y": 122.4, "hall": 121.9, "w": 1.9, "h": 2.35, "a": [(689.0, -429.2), (693.2, -436.0)], "b": [(702.8, -428.0), (701.2, -436.0)],
          "hall_c": (697.3, -438.6), "hall_l": 12.4, "hall_w": 5.2, "hall_h": 3.5}
CLASS = {"path": 2, "dirt": 3, "steps": 5}


def arc(c, r, a0, a1, n):
    """Cung tròn theo phương vị (0 = bắc, thuận kim đồng hồ)."""
    return [(c[0] + r * np.sin(np.radians(a)), c[1] + r * np.cos(np.radians(a))) for a in np.linspace(a0, a1, n)]


PATHS = [
    # tên, bề rộng, loại mặt, điểm
    ("loop-tay", 1.8, "path", [(659.4, -476.5), (648.7, -481.5), (642, -487.6), (640.3, -493.4), (631.9, -497.4), (625, -492.2), (619.8, -487.9), (603, -496.9), (590.1, -495.5),
                               (583.5, -491.6), (582.4, -487.9), (581.2, -484.2), (579, -479.4), (576, -478.3), (569.6, -479.3)]),
    ("ho-1", 3.0, "dirt", arc(G1["c"], 7.6, 40, 338, 40)),
    ("loop-tay-2", 1.8, "path", [(554.4, -482.8), (548, -484.8), (540.3, -486.7), (531, -483.7), (525.5, -478.4)]),
    ("loop-bac", 1.8, "path", [(525.8, -469.8), (529.7, -467.1), (545.7, -462.8), (556.8, -459.1), (568.3, -456.3), (581.6, -461.2), (594.7, -468.3), (595.7, -476.3), (596.2, -482.2),
                               (601.5, -481.6), (614.7, -474.3), (624.5, -474.6), (639.4, -459.8), (649.5, -456.6), (657.5, -452.6), (660.6, -446.2), (671.2, -440.3), (680.9, -434.7), (681.9, -429.2), (685.6, -424.7)]),
    ("ra-hao-1", 1.5, "dirt", [(564.6, -466.4), (560.5, -465.6), (552.8, -465.0), (543.5, -463.6)]),
    ("noi-tay", 1.8, "path", [(596.2, -484.2), (590.1, -495.5)]),
    ("nha-sau", 1.5, "path", [(657.5, -452.6), (667, -452.4), (677.5, -449.2), (685.6, -443.6), (685.0, -437.6), (681.6, -431.4)]),
    ("cua-ham", 1.8, "path", [(685.6, -424.7), (692.7, -424.6), (695.8, -424.4), (702.7, -424.6), (706.7, -424.2), (708, -419.5), (710.5, -417.1), (715.1, -416.5), (720.9, -420), (726, -424.5),
                              (733, -425.7), (737.5, -422.2), (738.6, -416.1), (741.1, -411.2), (748.4, -407.0), (752.5, -405.2)]),
    ("ra-hao-2", 1.5, "path", [(747.1, -414.4), (747.8, -407.6)]),
    ("dong-nam", 1.8, "path", [(774.4, -419.0), (770.4, -424.6), (765.6, -431.6), (760.8, -437.6), (758.4, -442.0)]),
    ("dai-dong", 1.6, "path", [(780.6, -404.2), (784.6, -401.8), (788.0, -401.9)]),
]
STAIRS = [{"id": "len-san-bay", "p": [(751.9, -444.3), (746.4, -439.3), (745.4, -438.9), (742.7, -441.3)], "w": 1.6, "y": [131.4, 135.7, 135.7, 137.9]}]
REPLACED = ["way/316233489:0", "way/316233490:0", "way/458262406:0", "way/458262407:0", "way/458262408:0", "way/458262409:0", "way/689426883:0", "way/689426884:0", "way/689427191:0"]
PINS = [((660.6, -446.2), 124.3), ((671.2, -440.3), 124.3), ((680.9, -434.7), 124.2), ((681.6, -431.4), 123.4), ((685.6, -424.7), 122.4), ((702.7, -424.6), 122.4), ((752.5, -405.2), 127.7), ((747.8, -407.6), 127.7), ((569.6, -479.3), 127.0),
        ((554.4, -482.8), 127.0), ((525.5, -478.4), 123.0), ((525.8, -469.8), 123.0), ((564.6, -466.4), 124.3), ((747.1, -414.4), 127.75), ((774.4, -419.0), 127.7), ((758.4, -442.0), 131.4),
        ((780.6, -404.2), 127.6), ((788.0, -401.9), 126.9), ((649.5, -456.6), 125.8), ((656.8, -453.0), 125.8), ((659.4, -476.5), 133.4), ((619.8, -487.9), 132.2), ((582.4, -487.9), 130.2)]


def along(line, gap):
    ls = LineString(line)
    n = max(2, int(np.ceil(ls.length / gap)) + 1)
    s = np.linspace(0, ls.length, n)
    return s, np.array([ls.interpolate(t).coords[0] for t in s])


def main():
    F = json.load(open(os.path.join(HERE, "focus.json")))
    nx5, nz5, X0, ZT = F["nx"], F["nz"], F["x0"], F["zTop"]
    S5 = np.fromfile(os.path.join(HERE, "ground_surface.f32"), "<f4").reshape(nz5, nx5).astype(float)
    nx, nz = NI * SUB + 1, NJ * SUB + 1
    x0, zt = X0 + I0 * 5, ZT - J0 * 5
    xs, zs = x0 + np.arange(nx) * STEP, zt - np.arange(nz) * STEP
    XX, ZZ = np.meshgrid(xs, zs)

    # Mặt nền hiện có: nội suy đúng hai tam giác của ô 5 m (viền phải khớp tuyệt đối), phần trong dùng nội suy trơn.
    ii, jj = np.meshgrid(I0 + np.arange(nx) / SUB, J0 + np.arange(nz) / SUB)
    a, b = np.minimum(ii.astype(int), nx5 - 2), np.minimum(jj.astype(int), nz5 - 2)
    tx, ty = ii - a, jj - b
    ha, hb, hc, hd = S5[b, a], S5[b, a + 1], S5[b + 1, a], S5[b + 1, a + 1]
    lin = np.where(tx + ty <= 1, ha + (hb - ha) * tx + (hc - ha) * ty, hd + (hc - hd) * (1 - tx) + (hb - hd) * (1 - ty))
    soft = ndimage.map_coordinates(ndimage.gaussian_filter(S5[J0 - 6:J0 + NJ + 7, I0 - 6:I0 + NI + 7], 0.5), [jj - J0 + 6, ii - I0 + 6], order=3)

    # ---------- hình của từng phần ----------
    pits = [Point(g["c"]).buffer(g["r"], 24) for g in (G1, G2)]
    trench = [LineString(t["p"]).buffer(t["w"] / 2, cap_style=2, join_style=2) for t in TRENCH]
    hood = []
    for k in ("a", "b"):
        p, q = V(*TUNNEL[k][0]), V(*TUNNEL[k][1])
        d = (q - p) / np.hypot(*(q - p))
        hood.append(LineString([p - d * 0.05, p + d * 3.4]).buffer(TUNNEL["w"] / 2 + 0.25, cap_style=2))
    dc = DEPOT["c"]
    hood.append(box(dc[0] - DEPOT["w"] / 2 - 0.2, dc[1] - 3.6, dc[0] + DEPOT["w"] / 2 + 0.2, dc[1] + 0.05))
    holes = unary_union([p.buffer(0.12, 24) for p in pits] + [t.buffer(0.12, cap_style=3, join_style=2) for t in trench]).buffer(0)
    holes = [h for h in getattr(holes, "geoms", [holes])] + hood
    mus = Polygon(rect(MUSEUM["c"], MUS_U, MUSEUM["l"], MUSEUM["w"]))
    tank = Polygon(rect(TANK["c"], TANK_U, TANK["l"], TANK["w"]))
    show = Point(SHOW["c"]).buffer(SHOW["r"])
    pads = [(Point(AIR["c"]).buffer(AIR["r"] + 1.7), AIR["y"]), (Point(G1["c"]).buffer(G1["r"] + 5.6), G1["rim"]), (Point(G2["c"]).buffer(G2["r"] + 1.9), G2["rim"]),
            (show.buffer(1.35), SHOW["y"]), (Point(WEST["c"]).buffer(WEST["r"] + 1.3), WEST["y"]), (Point(RING["c"]).buffer(RING["r"] + 1.4), RING["y"]),
            (mus.buffer(1.4, join_style=2), MUSEUM["y"]), (tank.buffer(0.5), TANK["y"]), (Polygon(TERRACE["ring"]).buffer(1.3), TERRACE["y"]), (Polygon(TURN["ring"]).buffer(1.3), TURN["y"]), (Polygon(SHELTER["ring"]).buffer(0.6), SHELTER["y"]),
            (Polygon(MOUTHS["ring"]).buffer(1.2), MOUTHS["y"]), (box(dc[0] - 4.2, dc[1] - 0.45, dc[0] + 4.2, dc[1] + 2.4), DEPOT["y"])]
    pads += [(Point(n["c"]).buffer(n["r"] + 1.6), n["y"]) for n in NESTS]
    for k in ("a", "b"):  # sân trước từng miệng hầm, lấn dưới tường mặt để đất dốc nằm khuất sau tường
        p, q = V(*TUNNEL[k][0]), V(*TUNNEL[k][1])
        d = (q - p) / np.hypot(*(q - p))
        pads.append((LineString([p - d * 3.4, p + d * 0.75]).buffer(3.5, cap_style=2), TUNNEL["y"]))
    keep = unary_union(trench).buffer(1.6)

    # ---------- ô mịn đang dùng ----------
    lines = [LineString(p[3]) for p in PATHS] + [LineString(s["p"]) for s in STAIRS]
    tun = unary_union([LineString(TUNNEL["a"]), LineString(TUNNEL["b"]), Polygon(rect(TUNNEL["hall_c"], (1, 0), TUNNEL["hall_l"], TUNNEL["hall_w"]))])
    depot_room = box(dc[0] - DEPOT["w"] / 2, dc[1] - DEPOT["d"], dc[0] + DEPOT["w"] / 2, dc[1])
    used = unary_union([p for p, _ in pads] + [l.buffer(1.2) for l in lines] + [keep, tun.buffer(2), depot_room.buffer(2)])
    grow = used.buffer(5.5)
    cells = np.zeros((NJ, NI), np.uint8)
    for j in range(1, NJ - 1):
        for i in range(1, NI - 1):
            if box(x0 + i * 5, zt - j * 5 - 5, x0 + i * 5 + 5, zt - j * 5).intersects(grow):
                cells[j, i] = 1
    cells = ndimage.binary_closing(np.pad(cells, 2), iterations=2)[2:-2, 2:-2].astype(np.uint8)
    cells[0] = cells[-1] = 0
    cells[:, 0] = cells[:, -1] = 0
    free = np.ones((nz, nx), bool)  # nút thuộc ít nhất một ô không mịn: giữ nguyên
    active = np.zeros((nz, nx), bool)
    for j in range(NJ):
        for i in range(NI):
            s = np.s_[j * SUB:j * SUB + SUB + 1, i * SUB:i * SUB + SUB + 1]
            if cells[j, i]:
                active[s] = True
            else:
                free[s] = False
    free &= active
    free[0] = free[-1] = False
    free[:, 0] = free[:, -1] = False
    d = ndimage.distance_transform_edt(free) * STEP
    w = np.clip((d - STEP) / 5, 0, 1)
    H0 = lin * (1 - w) + soft * w

    # ---------- cao độ đích ----------
    def samp(A, x, z):
        return ndimage.map_coordinates(A, [(zt - np.asarray(z)) / STEP, (np.asarray(x) - x0) / STEP], order=1)

    target, weight = np.full((nz, nx), np.nan), np.zeros((nz, nx))
    P = points(XX, ZZ)
    roads, pins = [], [(V(*p), y) for p, y in PINS]
    road_line = unary_union([LineString(r["points"]) for r in json.load(open(os.path.join(HERE, "focus_layers.json")))["roads"] if r["id"] == "way/627332723:0"])
    for name, width, cls, pts in PATHS:
        if name == "ho-1":
            s, q = along(pts, 1.25)
            y = np.full(len(s), G1["rim"])
        else:
            s, q = along(pts, 1.25)
            y = ndimage.gaussian_filter1d(samp(H0, q[:, 0], q[:, 1]), 5.0, mode="nearest")
            knots = {}
            for p, yy in pins:
                k = int(np.argmin(np.hypot(*(q - p).T)))
                if np.hypot(*(q[k] - p)) < 0.9:
                    knots[k] = yy - y[k]
            if knots:
                ks = sorted(knots)
                y = y + np.interp(np.arange(len(y)), ks, [knots[k] for k in ks])
            for _ in range(60):  # dốc dọc tối đa 32 %
                g = np.diff(y)
                over = np.abs(g) - 0.32 * np.diff(s)
                if over.max() < 0.02:
                    break
                for k in np.where(over > 0)[0]:
                    m = np.sign(g[k]) * over[k] / 2
                    if k not in knots: y[k] += m
                    if k + 1 not in knots: y[k + 1] -= m
        roads.append({"id": "fort/" + name, "name": "", "highway": "footway", "surface": "dirt" if cls == "dirt" else "", "width": width, "sidewalks": False, "kind": "path", "level": True, "own": cls == "dirt", "cls": cls,
                      "points": [[round(float(u), 2), round(float(v), 2)] for u, v in pts], "profile": [[round(float(u), 2), round(float(v), 2), round(float(t), 2)] for (u, v), t in zip(q, y)]})
        dd = distance(P, LineString(pts))
        near = dd < width / 2 + 0.75
        k = np.argmin((XX[near][:, None] - q[:, 0]) ** 2 + (ZZ[near][:, None] - q[:, 1]) ** 2, axis=1)
        wt = np.clip(1.6 - dd[near] / (width / 2 + 0.75), 0.05, 1)
        old = np.nan_to_num(target[near]) * weight[near]
        weight[near] += wt
        target[near] = (old + y[k] * wt) / weight[near]
    for poly, y in pads:
        target[contains_xy(poly, XX, ZZ)] = y
    for st in STAIRS:
        ls = LineString(st["p"])
        dd = distance(P, ls)
        near = (dd < st["w"] / 2 + 0.7) & (np.hypot(XX - AIR["c"][0], ZZ - AIR["c"][1]) > AIR["r"] + 0.9) & ~contains_xy(show, XX, ZZ)
        at = np.array([ls.project(p) for p in P[near]])
        target[near] = np.interp(at, [ls.project(Point(p)) for p in st["p"]], st["y"]) - 0.12
    for t in TRENCH:
        ls = LineString(t["p"])
        dd = distance(P, ls)
        near = (dd < t["w"] / 2 + 1.5) & ~np.any([contains_xy(q, XX, ZZ) for q in (show, Polygon(TERRACE["ring"]))], axis=0)
        near &= np.hypot(XX - G2["c"][0], ZZ - G2["c"][1]) > G2["r"] + 1.0
        near &= np.hypot(XX - G1["c"][0], ZZ - G1["c"][1]) > G1["r"] + 1.0
        near &= ~contains_xy(tank.buffer(0.3), XX, ZZ)
        at = np.array([ls.project(p) for p in P[near]])
        target[near] = np.interp(at, [ls.project(Point(p)) for p in t["p"]], t["top"])
    # Đường ô tô lên đồi: giữ nguyên mặt nền đã nướng sẵn, trừ chỗ sân và lối đi đè lên.
    m = contains_xy(road_line.buffer(5.0), XX, ZZ) & np.isnan(target)
    target[m] = lin[m]
    # Đất phủ trên hầm: đủ dày để trần hầm không trồi lên.
    cover = []
    for k in ("a", "b"):
        p, q = V(*TUNNEL[k][0]), V(*TUNNEL[k][1])
        dv = (q - p) / np.hypot(*(q - p))
        cover.append((LineString([p + dv * 2.4, q]).buffer(TUNNEL["w"] / 2 + 1.0, cap_style=2), TUNNEL["y"] + TUNNEL["h"] + 0.75))
    cover.append((Polygon(rect(TUNNEL["hall_c"], (1, 0), TUNNEL["hall_l"] + 2, TUNNEL["hall_w"] + 2)), TUNNEL["hall"] + TUNNEL["hall_h"] + 0.7))
    cover.append((box(dc[0] - DEPOT["w"] / 2 - 0.8, dc[1] - DEPOT["d"] - 1.2, dc[0] + DEPOT["w"] / 2 + 0.8, dc[1] - 2.4), DEPOT["y"] + 2.3 + 0.6))
    for poly, y in cover:
        m = contains_xy(poly, XX, ZZ)
        target[m] = np.maximum(np.maximum(H0[m], y), np.nan_to_num(target[m], nan=-99))

    # ---------- mặt trơn đi qua các đích: hiệu so với nền cũ tắt dần trong ~7 m ----------
    fixed = ~free | ~np.isnan(target)
    delta = np.where(free & ~np.isnan(target), target - H0, 0.0)
    idx = -np.ones((nz, nx), int)
    un = ~fixed
    idx[un] = np.arange(un.sum())
    A, rhs = sp.lil_matrix((un.sum(), un.sum())), np.zeros(un.sum())
    lam = (STEP / 7.0) ** 2
    for j, i in zip(*np.where(un)):
        r = idx[j, i]
        A[r, r] = 4 + lam
        for v, u in ((j, i + 1), (j, i - 1), (j + 1, i), (j - 1, i)):
            if un[v, u]: A[r, idx[v, u]] = -1
            else: rhs[r] += delta[v, u]
    delta[un] = spsolve(A.tocsr(), rhs)
    H = H0 + delta

    # Đất ngay dưới mặt lối đi hạ 10 cm để không trồi qua (mặt lối vẽ theo `profile`).
    core = unary_union([LineString(p[3]).buffer(p[1] / 2 + 0.15) for p in PATHS if p[0] != "ho-1"])
    H[contains_xy(core, XX, ZZ) & free] -= 0.10

    # ---------- mặt nạ: kênh 2 = không trồng cây ----------
    clear = unary_union([p.buffer(1.0) for p, _ in pads] + [LineString(p[3]).buffer(p[1] / 2 + 1.1) for p in PATHS] + [LineString(s["p"]).buffer(1.8) for s in STAIRS] + [t.buffer(1.4) for t in trench])
    M = np.zeros((nz, nx, 3), np.uint8)
    low = unary_union([Point(G2["c"]).buffer(15), Point(SHOW["c"]).buffer(9), Point(RING["c"]).buffer(12), Point(WEST["c"]).buffer(9), Polygon(TERRACE["ring"]).buffer(4)])  # chỉ bụi thấp, giữ tầm nhìn
    clear = unary_union([clear, road_line.buffer(4.6)])
    M[..., 2] = np.where(contains_xy(clear, XX, ZZ), 255, contains_xy(low, XX, ZZ) * 128)

    ring = lambda p: [[round(float(u), 3), round(float(v), 3)] for u, v in list(p.exterior.coords)[:-1]]
    meta = {"note": "tools/fort.py: vị trí theo OSM + Esri; cao độ và kích thước ESTIMATED theo ảnh chụp", "x0": x0, "zTop": zt, "step": STEP, "nx": nx, "nz": nz, "sub": SUB, "i0": I0, "j0": J0, "ni": NI, "nj": NJ,
            "holes": [ring(h.simplify(0.005)) for h in holes], "replaced": REPLACED, "roads": roads, "gun1": G1, "gun2": G2, "airport": AIR, "show": SHOW, "west": WEST, "ring": RING, "museum": MUSEUM, "tank": TANK,
            "terrace": TERRACE, "turn": TURN, "shelter": SHELTER, "mouths": MOUTHS, "depot": DEPOT, "nests": NESTS, "trench": TRENCH, "tunnel": TUNNEL, "stairs": STAIRS,
            "place": {"id": "phao-dai-than-cong", "name": "Pháo đài Thần công (cứ điểm 177)", "game": [572.8, -478.6], "look": list(G1["c"])}}
    json.dump(meta, open(os.path.join(HERE, "fort_ground.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    H.astype("<f4").tofile(os.path.join(HERE, "fort_fine.f32"))
    M.tofile(os.path.join(HERE, "fort_fine.u8"))
    cells.tofile(os.path.join(HERE, "fort_cells.u8"))
    paint(clear)
    gz, gx = np.gradient(H, STEP)
    print("ô mịn", int(cells.sum()), "| dốc lớn nhất %.1f | đổi cao độ %.1f..%.1f m" % (np.hypot(gx, gz)[active].max(), delta.min(), delta.max()))
    for r in roads:
        p = np.array(r["profile"])
        g = np.abs(np.diff(p[:, 2])) / np.maximum(np.hypot(*np.diff(p[:, :2], axis=0).T), 0.1)
        print("%-12s dài %5.1f  cao %.1f..%.1f  dốc tối đa %.0f %%" % (r["id"][5:], np.hypot(*np.diff(p[:, :2], axis=0).T).sum(), p[:, 2].min(), p[:, 2].max(), g.max() * 100))


def paint(clear):
    """Tô lại data/roads.png trong khung pháo đài: bỏ lối đi OSM đã thay, tô lối đi mới; bỏ vạch kẻ trên đường lên đồi (đường bê tông hẹp)."""
    meta = json.load(open(os.path.join(HERE, "roads_tex.json")))
    f = json.load(open(os.path.join(HERE, "focus_layers.json")))["roads"]
    x0, x1, z0, z1 = 488, 832, -508, -389
    R = meta["range"]
    im = np.array(Image.open(os.path.join(HERE, "roads.png")))
    c0, c1, r0, r1 = int(x0 - meta["west"]), int(x1 - meta["west"]), int(meta["north"] - z1), int(meta["north"] - z0)
    X, Z = np.meshgrid(meta["west"] + np.arange(c0, c1) + 0.5, meta["north"] - np.arange(r0, r1) - 0.5)
    P = points(X, Z)
    best, cls = np.full(X.shape, float(R)), np.ones(X.shape, np.uint8)
    skip = [Point(g["c"]).buffer(g["r"] + 0.2) for g in (G1, G2)]
    items = [(LineString(p[3]), p[1] / 2, CLASS[p[2]]) for p in PATHS if p[2] != "dirt"]
    items += [(LineString(r["points"]), r["width"] / 2, 2 if r["kind"] == "path" else 1) for r in f if r["id"] not in REPLACED and LineString(r["points"]).intersects(box(x0 - 10, z0 - 10, x1 + 10, z1 + 10))]
    for ls, half, c in items:
        d = distance(P, ls) - half
        near = d < best
        best[near] = d[near]
        cls[near] = c
    win = im[r0:r1, c0:c1]
    win[..., 0] = np.clip(np.round((0.5 + best / (2 * R)) * 255), 0, 255)
    win[..., 1], win[..., 2], win[..., 3] = 255, 0, cls * 32 + 10  # cùng cách mã với bake-roads.mjs
    Image.fromarray(im).save(os.path.join(HERE, "roads.png"))
    sw = np.array(Image.open(os.path.join(HERE, "sidewalks.png")))
    sw[r0:r1, c0:c1, 1] = 0
    Image.fromarray(sw).save(os.path.join(HERE, "sidewalks.png"))


if __name__ == "__main__":
    main()
