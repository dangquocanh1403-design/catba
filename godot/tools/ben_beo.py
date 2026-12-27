#!/usr/bin/env python3
"""Bến Bèo (bến tàu khách du lịch Cái Bèo) và Phố Cái Bèo từ ngã ba thị trấn ra bến -> data/ben_beo*.*

Chạy SAU CÙNG, sau tung_thu.py, rồi `--import`:  python3 tools/ben_beo.py   (numpy, scipy, shapely, pillow; khoảng 30 giây)

Đo trên ảnh Esri World Imagery z18 (0,3 m), sai số đọc khoảng ±1–2 m: tim đường, bề rộng mặt nhựa và vỉa hè, khoảnh lát cạnh đường, kè, sân bến,
bãi cát, từng mái nhà (ben_beo_trace.txt). OpenStreetMap ngày 26/12/2026: tên bến, cổng, nhà vệ sinh, phao. Kiểu nhà chờ, cổng chào, cầu dẫn, thuyền:
98 ảnh khách chụp trên Google Maps (chỉ để nhìn). ESTIMATED: mọi cao độ và độ dốc (DEM 30 m lẫn sườn núi vào lòng đường), số tầng, độ sâu nước.
File chung chỉ sửa roads.png, sidewalks.png trong dải quanh đường đã vẽ lại và paved.png (nền lát) trên sườn dốc quanh nhà; phần còn lại nằm trong file riêng, ghép lúc nạp (scripts/terrain.gd).
"""
import json, os, sys
import numpy as np
import scipy.sparse as sp
import shapely
from PIL import Image
from scipy import ndimage
from scipy.interpolate import splev, splprep
from scipy.sparse.linalg import cg
from scipy.spatial import cKDTree
from shapely import contains_xy, distance, points
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.strtree import STRtree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tdp3
from tung_thu import Patch, SUB, STEP, arc, hold, line_level, ring_of, smoothstep, walk

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")
P_ = lambda n: os.path.join(DATA, n)
J = lambda n: json.load(open(P_(n), encoding="utf-8"))
EAST = 36            # cột 5 m thêm về phía đông lưới chung (bội của 6 = ô 30 m): mép lưới nằm hẳn ngoài biển
SEA = -0.25
Q = 2.3              # m: mặt kè và sân bến (ESTIMATED: ảnh chụp thấy mép kè cao hơn nước khoảng 2–2,5 m)
OLD_ROAD = "way/62343792:0"
NEW_ROAD = "ben-beo/pho"
WIDTH = 10.0         # m mặt nhựa (đo trên ảnh: 9–10,5)
WALKW = 3.0          # m vỉa hè mỗi bên
WIN = (617, -84, 1373, 767)       # khung nút 5 m được viết lại
FINE = (642, -84, 1243, 767)      # khung lưới 1,25 m
RESET = 742                       # từ đây về đông, nền cũ (nắn theo đường cũ) bỏ, lấy lại DEM

CENTRE = [(649.69, 136.64), (662, 135.6), (680, 135.4), (700, 135.6), (718, 134.6), (735, 131), (755, 126.2), (785, 120), (800, 118.2), (820, 116), (840, 114.2), (852, 113.6), (862, 114.6), (871, 118),
          (878, 123.5), (883, 130.5), (887, 141), (890.5, 151), (896, 170), (902.2, 190), (905.5, 200), (913, 220), (919, 240), (924.2, 260), (929.6, 280), (935.3, 300), (941, 320), (947.3, 340), (954, 360),
          (959.5, 380), (965, 400), (969.5, 413), (975, 423.5), (982.5, 431), (990, 435.8), (1000, 440.6), (1010, 444), (1020, 448.2), (1030, 452.3), (1040, 456.4), (1050, 461.8), (1060, 471.5), (1067, 481),
          (1073.5, 490), (1079, 499.5), (1085.5, 510), (1092, 520), (1099, 530.5), (1106.5, 538), (1114, 542.3), (1123, 544), (1132, 543.4), (1142, 541.4), (1152, 539), (1160.5, 536.8)]
# Cao độ mặt đường tại các điểm trên tim (ESTIMATED: DEM quanh đường, trừ phần lẫn sườn núi; ảnh cho thấy đường đổ dốc đều từ yên ngựa xuống bến)
GRADE = [(720, 134.3, 47.2), (785, 120, 40.6), (862, 114.6, 32.3), (890.5, 151, 27.6), (905.5, 200, 21.6), (924.2, 260, 15.6), (941, 320, 12.9), (959.5, 380, 11.7), (990, 435.8, 10.6), (1040, 456.4, 9.0), (1067, 481, 7.4),
         (1092, 520, 5.0), (1106.5, 538, 3.9), (1123, 544, 3.15), (1142, 541.4, 2.7), (1160.5, 536.8, 2.5)]

# ---------- bờ nước, từ bắc xuống nam ----------
ROCK_N = [(1206, 782), (1203, 770), (1197, 755), (1188, 745), (1181, 735), (1178.5, 722), (1178, 712)]
COVE = [(1178, 712), (1180, 706), (1190, 702.5), (1200, 702), (1209.5, 700)]
QUAY_N = [(1209.5, 700), (1208, 680), (1204, 662), (1199, 650), (1196.5, 638), (1194, 626), (1190.5, 608), (1186.5, 599.5), (1182.5, 592), (1178, 575), (1173, 555), (1170.5, 546), (1167.8, 544.4)]
APRON_E = [(1167.8, 544.4), (1188.9, 536.7), (1183.9, 519.4)]
QUAY = [(1183.9, 519.4), (1181, 504.4), (1177.8, 492.2), (1172.2, 477.8), (1171.1, 471.7), (1167.8, 462.2), (1163, 450), (1158.7, 435), (1155, 423.7), (1150, 407.5), (1146, 391), (1142.5, 378.7), (1137.5, 362.5), (1136, 359.5),
        (1120, 352.5), (1100, 345), (1080, 336), (1068.7, 330.6)]
QUAY_IN = [(1173.9, 520), (1173.3, 512), (1171.7, 500), (1167.8, 489), (1163.9, 473), (1162.6, 463), (1157.3, 448), (1151, 426), (1146, 410), (1142, 398), (1137.5, 385), (1134.5, 372), (1132, 362.5), (1119, 358.7), (1105, 352.8), (1087.5, 346.5), (1070.6, 339.6)]
ROCK_M = [(1068.7, 330.6), (1066, 318), (1057, 309), (1060, 298), (1052, 285), (1042, 281)]
BEACH = [(1042, 281), (1032, 265), (1020, 240), (1007.5, 220), (992, 195), (980, 175), (967, 145), (957, 120), (950.5, 95), (949, 75)]
ROCK_S = [(949, 75), (950, 55), (952, 25), (955, 0), (960, -12), (968, -19), (980, -22), (992, -19), (1010, -18.5), (1030, -23), (1042, -29), (1056, -37), (1070, -46), (1076, -52), (1092, -56), (1120, -66), (1150, -76), (1175, -90)]
BEACH_BACK = [(949, 75), (941, 78), (940, 95), (942, 110), (945, 130), (950, 150), (955, 165), (960, 180), (972, 196), (982, 208), (992, 228), (1000, 243), (1010, 255), (1019, 273), (1036, 282), (1042, 281)]

# ---------- mặt lát và sân ----------
APRON_S = [(834, 107.6), (845, 103), (852, 98), (860, 93.8), (870, 93), (880, 97), (889, 103), (896, 111), (901, 120), (904, 130), (906.5, 142), (910, 155), (913.5, 168), (917.5, 178), (921, 186.5)]
APRON_N = [(921, 186.5), (929, 185.6), (933, 196), (936.5, 209), (939.4, 222), (941.5, 235), (945, 248), (946.6, 262), (947.6, 274), (945.6, 279.5), (942, 283), (938.7, 286)]
STRIPS = [[(937.2, 271.5), (933.9, 271.0), (926.2, 243.5), (925, 236.5), (928.3, 236)], [(925.2, 229.5), (922, 230), (913.6, 199.2), (916.8, 198.3)]]   # bồn cây giữa đường và khoảnh lát
DIRT_LOT = [(879, 191), (890.5, 189.5), (894.5, 200), (899, 212), (893, 218), (881, 214)]
TRACK = {"p": [(961.5, 386), (966, 376), (964, 362), (961, 344), (960, 319), (965, 304), (971.5, 295), (969, 283), (962, 268), (954.5, 257), (949.5, 248), (945.8, 234), (943.5, 220), (941, 206), (937.5, 192), (932, 173), (928, 158), (922, 150), (916, 130), (912, 100), (911, 77.4)],
         "y": [11.75, 11.5, 11.4, 11.3, 10.8, 9.8, 9.3, 9.3, 9.6, 9.5, 9.3, 9.2, 9.4, 9.6, 9.6, 8.6, 7.3, 6.5, 5.0, 4.0, 3.6], "w": 3.6}
SIDE = {"p": [(801.5, 113), (801, 92), (801, 65), (807, 50), (821, 33), (838, 13), (855, 0), (870, -8), (890, -18), (910, -27.5), (935, -31.5), (955, -29), (985, -31.5)],
        "y": [38.2, 38.0, 36.6, 35.2, 31.6, 27.4, 23.4, 19.9, 15.2, 10.8, 6.2, 3.9, 2.8], "w": 4.4}
RAMP = {"p": [(1080.5, 497.5), (1092, 491), (1106, 482.5), (1120, 474)], "y": [6.1, 5.0, 3.4, 2.65], "w": 9.0}
COAST = {"p": [(1160.8, 541), (1161.8, 552), (1164, 566), (1166.8, 580), (1172, 591.5), (1179, 599.5), (1186.8, 603.5)], "y": [2.55, 2.5, 2.45, 2.42, 2.4, 2.38, 2.35], "w": 3.6}
FORECOURT = [(1126, 539.5), (1131, 534.5), (1139.5, 530), (1149, 525.8), (1157.5, 525), (1161, 531), (1162.4, 541), (1150, 545), (1135, 547.5), (1124, 547.5)]
YARD = QUAY_IN + [(1068, 350), (1071, 364), (1083, 368), (1087, 388), (1072, 389), (1071, 417), (1082, 421), (1084, 434), (1092, 447), (1095, 457), (1106, 476), (1118, 484), (1127, 489.5), (1130, 497), (1119, 505.5), (1135, 533),
                  (1139, 530.5), (1149, 526), (1157.5, 525), (1160.5, 531), (1164.5, 535), (1175.5, 527)]
RESTAURANT = [(1118.5, 549.8), (1160, 549.8), (1162.3, 570), (1163.5, 585), (1151, 586), (1139, 577), (1118.5, 569)]
HOTEL = [(1067, 544), (1087, 531), (1094, 531.5), (1106, 545), (1100, 556), (1088, 563.5), (1078, 558)]
VILLA = [(1169.5, 645), (1194, 644.5), (1195.5, 652), (1200, 664), (1204, 681), (1205.5, 699), (1177, 699), (1171, 690), (1168.5, 660)]
PONDS = [(915, 151), (945, 142), (943, 112), (938, 98), (937, 77.5), (914, 77.5), (916, 100), (920, 125)]
FARM = [(905, 67), (941, 67), (946, 40), (948, 10), (943, -15), (925, -20), (907, -20), (902, 0), (904, 30)]
GRAVEL = [(968, 296), (980, 283), (988, 285), (992, 302), (1008, 296), (1030, 288), (1046, 285), (1053, 292), (1054, 300), (1040, 312), (1032, 309), (1003, 327), (990, 331), (981, 325), (984, 312)]
SHED_S = [(989, -33), (1035, -39), (1068, -45), (1070, -53), (1036, -50.5), (1010, -45.5), (989, -42.5)]
# Hai đảo đá nhỏ trước bến (Esri): vòng mép nước, chiều cao đỉnh ESTIMATED theo DEM
ISLETS = {"a": [(1340, 700), (1348, 672), (1368, 655), (1395, 650), (1425, 656), (1452, 668), (1474, 688), (1485, 712), (1480, 740), (1458, 762), (1430, 775), (1398, 780), (1368, 768), (1348, 742)],
          "b": [(1392, 900), (1400, 860), (1420, 828), (1450, 811), (1482, 815), (1508, 838), (1522, 875), (1532, 920), (1541, 970), (1545, 1025), (1536, 1080), (1515, 1122), (1484, 1145), (1450, 1138), (1428, 1110), (1418, 1065), (1410, 1010), (1398, 955)]}


class Grid:
    """Lưới 5 m chung, nới EAST cột về phía đông."""

    def __init__(self):
        f = J("focus.json")
        self.nx0, self.nz, self.x0, self.zt = f["nx"], f["nz"], f["x0"], f["zTop"]
        self.nx = self.nx0 + EAST
        old = np.fromfile(P_("ground_surface.f32"), "<f4").reshape(self.nz, self.nx0).astype(float)
        raw = np.fromfile(P_("focus_graded.f32"), "<f4").reshape(self.nz, self.nx0)
        t = J("manifest.json")["terrain"]
        dem = np.fromfile(P_(t["file"]), "<f4").reshape(t["height"], t["width"]).astype(float)
        sea = dem <= t["nodata"]
        self.gx, self.gz = np.meshgrid(self.x0 + np.arange(self.nx) * 5, self.zt - np.arange(self.nz) * 5)
        ci, cj = (self.gx - t["origin"][0]) / 30 - 0.5, (t["origin"][1] - self.gz) / 30 - 0.5
        near = ndimage.distance_transform_edt(sea, return_distances=False, return_indices=True)
        fill = np.where(sea, np.minimum(np.maximum(dem[tuple(near)], 0), 1.0), np.maximum(dem, 0))
        self.dem = np.maximum(ndimage.map_coordinates(fill, [cj, ci], order=3), 0)
        wet = ndimage.map_coordinates(sea.astype(float), [cj, ci], order=1) > 0.5
        self.S = np.empty((self.nz, self.nx))
        self.S[:, :self.nx0] = old
        # Phần nới: DEM, chỗ ghép bù độ chênh với lưới cũ rồi tắt dần trong 30 m.
        k = self.nx0 - 1
        gap = np.where(np.isnan(raw[:, k]) | wet[:, k], 0, old[:, k] - self.dem[:, k])
        fade = np.clip(1 - np.arange(1, EAST + 1) / 6, 0, 1)
        self.S[:, self.nx0:] = np.maximum(self.dem[:, self.nx0:] + gap[:, None] * fade, 0)
        self.sea = np.empty((self.nz, self.nx), bool)
        self.sea[:, :self.nx0] = np.isnan(raw)
        self.sea[:, self.nx0:] = wet[:, self.nx0:]

    def at(self, a, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        return ndimage.map_coordinates(a, [((self.zt - z) / 5).ravel(), ((x - self.x0) / 5).ravel()], order=1, mode="nearest").reshape(x.shape)


class Road:
    """Tim đường làm trơn từng mét, cao độ; bên phải hướng đi (ra bến) = phía biển, dấu +."""

    def __init__(self, g):
        q = np.array(CENTRE, float)
        w = np.ones(len(q)); w[0] = w[-1] = 60
        tck, _ = splprep(q.T, s=len(q) * 0.28, k=3, w=w)
        d = np.array(splev(np.linspace(0, 1, 6000), tck)).T
        d[0], d[-1] = q[0], q[-1]
        self.p, self.s = walk(d[::10].tolist() + [d[-1].tolist()], 1.0)
        self.tree = cKDTree(self.p)
        ks, ky = [], []
        for i in range(0, 62, 6):  # đoạn đầu qua dãy nhà cũ: giữ cao độ đường cũ
            ks.append(self.s[i]); ky.append(float(g.at(g.S, *self.p[i])))
        for x, z, y in GRADE:
            ks.append(self.s[self.tree.query((x, z))[1]]); ky.append(y)
        self.y = ndimage.gaussian_filter1d(np.interp(self.s, ks, ky), 11.0, mode="nearest")
        self.y[:14] = np.interp(self.s[:14], [0, 13], [ky[0], self.y[13]])
        t = np.gradient(ndimage.gaussian_filter1d(self.p, 2.0, axis=0, mode="nearest"), axis=0)
        self.t = t / np.hypot(*t.T)[:, None]
        self.n = np.c_[self.t[:, 1], -self.t[:, 0]]

    def near(self, X, Z, reach):
        q = np.c_[np.ravel(X), np.ravel(Z)]
        d, k = self.tree.query(q, distance_upper_bound=reach)
        ok = np.isfinite(d)
        k = np.where(ok, k, 0)
        v = q - self.p[k]
        o = np.where(ok, np.copysign(np.maximum(d, 0), np.einsum("ij,ij->i", v, self.n[k])), np.inf)
        s = np.where(ok, self.s[k] + np.clip(np.einsum("ij,ij->i", v, self.t[k]), -0.5, 0.5), -1)
        sh = np.shape(X)
        return s.reshape(sh), o.reshape(sh), np.interp(s, self.s, self.y).reshape(sh)

    def off(self, s, o):
        f = lambda a: np.interp(s, self.s, a)
        return f(self.p[:, 0]) + f(self.n[:, 0]) * o, f(self.p[:, 1]) + f(self.n[:, 1]) * o

    def at(self, x, z):
        return self.s[self.tree.query((x, z))[1]]


# =============================================================== nhà

def read_houses():
    H = []
    for line in open(os.path.join(HERE, "ben_beo_trace.txt"), encoding="utf-8"):
        v = line.split("#")[0].split()
        if not v:
            continue
        p = [np.array((float(v[i]), float(v[i + 1]))) for i in (1, 3, 5)]
        u = (p[1] - p[0]) / np.linalg.norm(p[1] - p[0])
        m = np.array((-u[1], u[0]))
        k = (p[2] - p[0]) @ m
        H.append(tdp3.House(v[0], [p[0], p[1], p[1] + m * k, p[0] + m * k], int(v[7]), v[8]))
    return H


def settle(H, lanes, keep_out):
    """Xén nhà lấn đường, lấn nhau; trả về danh sách còn lại."""
    report = {"xén": 0, "bỏ": []}

    def trim(h, bad, gap):
        for _, i, v in h.cuts(bad, gap):
            e = list(h.e)
            e[i] = v
            if e[1] - e[0] >= 2.4 and e[3] - e[2] >= 2.4:
                h.e = e
                report["xén"] += 1
                return True
        return False

    alive = []
    walls = [(k, ls.buffer(w + tdp3.GAP_LANE, cap_style=2)) for k, ls, w in lanes] + [("sân", p) for p in keep_out]
    for h in H:
        ok = True
        for _ in range(8):
            hit = next((x for _, a in walls for x in [h.poly().intersection(a)] if x.area > 0.01), None)
            if hit is None:
                break
            ok = trim(h, hit, 0.02)
            if not ok:
                break
        if ok and h.area() > 9:
            alive.append(h)
        else:
            report["bỏ"].append(h.tag)
    H = alive
    for _ in range(16):
        polys = [h.poly() for h in H]
        T, n, dead = STRtree(polys), 0, set()
        for i, a in enumerate(H):
            for j in T.query(polys[i].buffer(tdp3.GAP_HOUSE)):
                if j <= i or i in dead or j in dead:
                    continue
                b = H[j]
                if a.poly().distance(b.poly()) >= tdp3.GAP_HOUSE * 0.9:
                    continue
                n += 1
                x, y = a.poly().intersection(b.poly().buffer(tdp3.GAP_HOUSE, join_style="mitre")), b.poly().intersection(a.poly().buffer(tdp3.GAP_HOUSE, join_style="mitre"))
                if x.area < 1e-6 or y.area < 1e-6:
                    continue
                first, second = ((a, x, i), (b, y, j)) if a.cuts(x, 0.02)[0][0] / a.area() <= b.cuts(y, 0.02)[0][0] / b.area() else ((b, y, j), (a, x, i))
                if not trim(first[0], first[1], 0.02) and not trim(second[0], second[1], 0.02):
                    small = first if first[0].area() < second[0].area() else second
                    dead.add(small[2]); report["bỏ"].append(small[0].tag)
        H = [h for i, h in enumerate(H) if i not in dead]
        if n == 0:
            break
    polys = [h.poly() for h in H]
    T = STRtree(polys)
    over = sum(1 for i, p in enumerate(polys) for j in T.query(p) if j > i and p.intersection(polys[j]).area > 0.001)
    touch = sum(1 for p in polys for _, ls, w in lanes if ls.buffer(w, cap_style=2).intersection(p).area > 0.01)
    print(f"nhà: {len(H)}; xén {report['xén']} lần, bỏ {report['bỏ']}; còn chồng {over}, chạm đường {touch}")
    return H


# =============================================================== mặt đất

def solve(H, known, trust, base, iters=700):
    """Mặt đất trơn qua các chỗ đã biết: phương trình Laplace có lực kéo về `base` (trust). H, base cùng cỡ."""
    n = H.size
    idx = np.arange(n).reshape(H.shape)
    e = np.r_[idx[:, :-1].ravel(), idx[:-1].ravel()]
    f = np.r_[idx[:, 1:].ravel(), idx[1:].ravel()]
    W = sp.coo_matrix((np.ones(len(e)), (e, f)), (n, n))
    W = (W + W.T).tocsr()
    k, t = known.ravel(), trust.ravel()
    M = sp.diags(np.asarray(W.sum(1)).ravel() + t) - W
    free = np.flatnonzero(~k)
    x = np.where(k, H.ravel(), base.ravel())
    A = M[free][:, free].tocsr()
    b = (t * base.ravel())[free] - M[free][:, np.flatnonzero(k)] @ x[k]
    d = sp.diags(1 / A.diagonal())
    y, info = cg(A, b, x0=x[free], rtol=1e-6, maxiter=iters, M=d)
    x[free] = y
    return x.reshape(H.shape)


def ground(g, road, houses):
    pt = Patch(g, FINE)
    X, Z = pt.X, pt.Z
    P = points(X, Z)
    B = pt.lift(pt.cut(g.S))
    HN = ndimage.gaussian_filter(pt.lift(pt.cut(g.dem)), 2.0)
    far = smoothstep(RESET - 40, RESET + 10, X)
    base = B * (1 - far) + HN * far
    land = Polygon(ROCK_N + COVE[1:] + QUAY_N[1:] + APRON_E[1:] + QUAY[1:] + ROCK_M[1:] + BEACH[1:] + ROCK_S[1:] + [(600, -95), (600, 785)]).buffer(0)
    dry = contains_xy(land, X, Z)
    quay = unary_union([LineString(q) for q in (QUAY_N, APRON_E, QUAY)])
    rocks = unary_union([LineString(q) for q in (ROCK_N, ROCK_M, ROCK_S)])
    sandy_shore = unary_union([LineString(BEACH), LineString(COVE)])
    d_quay, d_rock, d_sand = distance(P, quay), distance(P, rocks), distance(P, sandy_shore)
    rng = np.random.default_rng(1405)
    rough = ndimage.gaussian_filter(rng.standard_normal(X.shape), 1.5); rough /= rough.std()
    broad = ndimage.gaussian_filter(rng.standard_normal(X.shape), 5.0); broad /= broad.std()

    H = np.full(X.shape, np.nan)
    put = lambda m, v: H.__setitem__(m, (v[m] if np.ndim(v) else v))
    inside = lambda ring, b=0.0: contains_xy(Polygon(ring).buffer(0).buffer(b, join_style="mitre"), X, Z)
    s, o, y = road.near(X, Z, 45.0)

    # ---- bãi cát ----
    m = inside(BEACH + BEACH_BACK[1:-1]) & dry
    put(m, SEA + 0.02 + np.minimum(0.095 * d_sand, 2.6) + 0.04 * broad * np.clip(d_sand / 6, 0, 1))
    m = (Z > 699) & (Z < 713) & (X > 1178) & dry & (d_sand < 5)
    put(m, SEA + 0.05 + 0.1 * d_sand)
    sand = inside(BEACH + BEACH_BACK[1:-1], 2.5) | ((Z > 698) & (Z < 714) & (X > 1177) & (X < 1210))
    # ---- sân, khoảnh đất ----
    d_in = distance(P, LineString(QUAY_IN))
    put(inside(YARD), Q + 0.08 + np.clip(0.005 * d_in, 0, 0.32))
    put(inside(PONDS), 3.0)
    put(inside(FARM), 2.9)
    put(inside(GRAVEL), np.interp(X, [972, 990, 1010, 1045], [8.8, 7.8, 5.6, 2.7]))
    put(inside(SHED_S), 2.4)
    put(inside(VILLA), 2.55)
    put(inside(RESTAURANT, 0.8), 2.9)
    put(inside(HOTEL), 5.0)
    put(inside([(1164, 548), (1168.5, 548), (1177, 590), (1171, 588), (1167, 575)]), 2.35)
    # ---- lối xe, ngõ ----
    lanes = {}
    for name, L in (("track", TRACK), ("side", SIDE), ("coast", COAST), ("ramp", RAMP)):
        d, yy = line_level(L["p"], L["y"], P)
        lanes[name] = d - L["w"] / 2
        put((d < L["w"] / 2 + 0.8) & dry, yy)
    walk_n = LineString(QUAY_N[2:9])
    put((distance(P, walk_n) < 6.5) & dry & (Z > 602), 2.35)
    # ---- đường chính và khoảnh lát hai bên ----
    lay_s, lay_n = Polygon(APRON_S + [tuple(road.off(q, 6)) for q in np.arange(road.at(910, 190), road.at(836, 114), -2.0)]).buffer(0), Polygon(APRON_N + [tuple(road.off(q, 6)) for q in np.arange(road.at(934, 291), road.at(905, 190), -2.0)]).buffer(0)
    lay = unary_union([lay_s, lay_n]).buffer(0.01)
    put(contains_xy(lay.buffer(0.6), X, Z) & (o > 0), y - 0.012 * np.clip(o - 8, 0, 25))
    put(inside(DIRT_LOT), y + 0.02 * np.clip(-o - 8, 0, 20))
    lip = np.interp(s, [0, 40, 70, 1000], [6.6, 6.6, WIDTH / 2 + WALKW + 0.4, WIDTH / 2 + WALKW + 0.4])
    put(np.abs(o) < lip, y)
    put(inside(FORECOURT, 0.3), np.interp(X, [1124, 1142, 1160.5], [3.12, 2.7, 2.5]))
    street = np.abs(o) < lip
    work = ~np.isnan(H)

    # ---- sàn từng nhà ----
    edge = np.minimum(np.minimum(X - pt.x0, X[0, -1] - X), np.minimum(pt.zt - Z, Z - Z[-1, 0]))
    wet = ~dry
    deep = SEA - np.minimum(np.minimum(0.055 * d_sand + 0.02, 0.8 * d_rock + 0.05), np.minimum(2.45 + 0.03 * d_quay, 6.0))
    H = np.where(wet, deep, H)
    fix = (edge < 0.1) & ~wet
    H = np.where(fix & np.isnan(H), B, H)
    trust = np.where(dry, 0.02 + 0.05 * smoothstep(16, 0, edge), 0.02)
    base = np.where(edge < 20, base + (B - base) * smoothstep(20, 0, edge), base)
    low_shore = np.where(dry, np.minimum(d_rock, 1e3), 1e3)
    base = np.minimum(base, 0.4 + 1.9 * low_shore + 0.8 * broad * np.clip(low_shore / 4, 0, 1))
    first = solve(np.where(np.isnan(H), 0, H), ~np.isnan(H), trust, base)
    ya = lambda M, x, z: float(ndimage.map_coordinates(M, [[(pt.zt - z) / STEP], [(x - pt.x0) / STEP]], order=1, mode="nearest")[0])
    polys = [Polygon(h["ring"]) for h in houses]
    ways = [np.c_[road.p[::3], road.y[::3]]]
    for L in (TRACK, SIDE, COAST):
        q, t = walk(L["p"], 3.0)
        ways.append(np.c_[q, np.interp(t, arc(np.array(L["p"], float)), L["y"])])
    ways = np.vstack(ways)
    for h in houses:
        R = [np.array(p) for p in h["ring"]]
        c, k = sum(R) / 4, h["front"]
        a, b = R[k], R[(k + 1) % 4]
        n = (a + b) / 2 - c
        n /= np.linalg.norm(n)
        reach = max(h.get("setback", h.get("free", 1.0)), 0.3)
        mid = float(np.mean([ya(first, *q) for q in (c, a, b, R[(k + 2) % 4], R[(k + 3) % 4])]))
        if "lane" in h and h["setback"] < 9:
            e = [ya(first, *(q + n * (reach + 0.5))) for q in (a, b)]
            h["laneY"] = [round(v, 2) for v in e]
            h["door"] = 0.5 if abs(e[0] - e[1]) < 0.15 else (0.36 if e[0] > e[1] else 0.64)
            yd = e[0] + (e[1] - e[0]) * h["door"]
            slack = 0.1 + 0.16 * max(h["setback"] - 1.0, 0)
            h["y"] = round(yd + float(np.clip(mid - yd, -slack, slack)) + 0.14, 2)
        else:  # nhà phía trong: bám sườn đất, nhưng không cao vọt so với đường gần nhất (DEM lẫn sườn núi phía sau)
            d, k_ = cKDTree(ways[:, :2]).query(c)
            h["y"] = round(min(ya(first, *((a + b) / 2 + n * 0.8)), ways[k_, 2] + 0.2 * max(d - 13.0, 0.0)) + 0.16, 2)
    owner = np.full(X.shape, -1)
    for i, h in enumerate(houses):
        R = [np.array(p) for p in h["ring"]]
        k = h["front"]
        a, b = R[k], R[(k + 1) % 4]
        n = (a + b) / 2 - sum(R) / 4
        n /= np.linalg.norm(n)
        out = float(np.clip(h.get("setback", h.get("free", 2.0)) - 0.9, 0.0, 1.6))
        strip = unary_union([polys[i].buffer(0.05), Polygon([a - n, b - n, b + n * out, a + n * out])])
        m = contains_xy(strip, X, Z) & ~work & dry
        H[m] = h["y"] - 0.13
        owner[contains_xy(polys[i], X, Z)] = i
    G1 = solve(np.where(np.isnan(H), 0, H), ~np.isnan(H), trust, base)
    # Đất tự do gồ ghề nhẹ ở chỗ dốc, để vách và taluy không phẳng lì.
    gz, gx = np.gradient(G1, STEP)
    slope = np.hypot(gx, gz)
    free = np.isnan(H)
    calm = np.clip(ndimage.distance_transform_edt(free) / 3.0, 0, 1)
    G1 = G1 + free * calm * np.clip((slope - 0.35) / 0.8, 0, 1) * (0.42 * rough + 0.7 * broad)
    G1 = np.where(dry & (d_quay > 4), np.maximum(G1, SEA + 0.05), G1)
    # Dưới tấm bê tông mép kè: đất lùi vào 2,2 m rồi mới dựng lên, tường kè vẽ riêng che kín.
    G1 = np.where(dry & (d_quay < 2.3), np.minimum(G1, -2.5), G1)
    slab = (inside(QUAY + QUAY_IN[::-1], 0.0) | inside(APRON_E + [(1173.9, 520), (1175.5, 526.5), (1165, 530.5), (1163.5, 536)]) | (distance(P, LineString(QUAY_N)) < 3.6)) & dry
    G1 = np.where(slab & (d_quay >= 2.3), np.minimum(G1, Q - 0.22), G1)

    # ---- ô 5 m chia nhỏ ----
    C = points(pt.cx, pt.cz)
    cs, co, _ = road.near(pt.cx, pt.cz, 45.0)
    built = unary_union(polys)
    plots = unary_union([Polygon(p).buffer(0) for p in (YARD, PONDS, FARM, GRAVEL, SHED_S, VILLA, RESTAURANT, HOTEL, DIRT_LOT, FORECOURT, BEACH + BEACH_BACK[1:-1])] + [lay, built] + [LineString(L["p"]).buffer(L["w"] / 2) for L in (TRACK, SIDE, COAST, RAMP)])
    need = distance(C, plots) < 9
    need |= (cs > 62) & (np.abs(co) < 22)
    need |= (distance(C, unary_union([quay, rocks, sandy_shore])) < 8)
    need &= pt.cx > 718
    need &= ~(~contains_xy(land, pt.cx, pt.cz) & (distance(C, unary_union([quay, rocks, sandy_shore])) > 9))
    cells = ndimage.binary_closing(np.pad(need, 3), iterations=2)[3:-3, 3:-3]
    cells[[0, -1]] = False; cells[:, [0, -1]] = False
    inner = pt.inner(cells)
    coarse = G1[::SUB, ::SUB].copy()
    H1 = np.where(inner, G1, pt.lift(coarse))

    # ---- mặt nạ: đá, cát, chỗ trống ----
    gz, gx = np.gradient(H1, STEP)
    slope = np.hypot(gx, gz)
    rock = np.clip((slope - 1.0) / 0.6, 0, 1) * free * (1 - 0.55 * smoothstep(4, 16, np.minimum(np.where(np.isfinite(o), np.abs(o) - 8, 40), 40)))
    rock = np.where(dry & (d_rock < 7), np.maximum(rock, np.clip(1 - (H1 - 2.4 - 1.2 * broad) / 1.8, 0, 1)), rock)
    rock = np.where(wet & (d_rock < 6), 1.0, rock)
    rock = np.where(wet & (d_quay < 8), 0.6, rock)
    rock[street | (work & ~wet)] = 0
    sandy = ndimage.gaussian_filter((sand & dry | wet & (d_sand < 40)).astype(float), 0.8)
    bare = 0.55 + 0.25 * np.clip(broad, -1, 1)
    sandy = np.where(inside(GRAVEL) | inside(FARM) | inside(PONDS) | inside(VILLA), np.maximum(sandy, np.clip(bare, 0, 1)), sandy)
    sandy = np.where(inside(YARD), np.maximum(sandy, np.clip(0.45 + 0.35 * np.clip(broad, -1, 1) + 0.25 * (1 - smoothstep(424, 436, Z)), 0, 1)), sandy)
    clear = contains_xy(unary_union([plots.buffer(1.6), LineString(road.p).buffer(9.5)]), X, Z) | wet | slab
    M = np.stack([np.clip(rock, 0, 1) * 255, np.clip(sandy, 0, 1) * 255, clear * 255.0], -1).astype("u1")
    return pt, H1, M, cells, coarse, land, lay, {"slope": slope, "free": free & dry}


# =============================================================== ảnh mặt đường

def paint(roads_new, gone_roads, areas, road, layers):
    """Tô lại roads.png, sidewalks.png quanh các đường đã vẽ lại; cùng cách mã với bake-roads.mjs và tung_thu.paint."""
    meta = J("roads_tex.json")
    R, W0, N0 = meta["range"], meta["west"], meta["north"]
    im, sw = np.array(Image.open(P_("roads.png"))), np.array(Image.open(P_("sidewalks.png")))
    c0, c1, r0, r1 = int(640 - W0), im.shape[1], int(N0 - 720), int(N0 + 70)
    X, Z = np.meshgrid(W0 + np.arange(c0, c1) + 0.5, N0 - np.arange(r0, r1) - 0.5)
    P = points(X, Z)
    by = {r["id"]: r for r in layers["roads"]}
    lines = [LineString(by[i]["points"]) for i in gone_roads if i in by] + [LineString(r["points"]) for r in roads_new]
    touch = distance(P, unary_union(lines)) < 17.5
    for a in areas:
        touch |= distance(P, a["poly"]) < 6
    touch &= X > 652
    items = [r for r in layers["roads"] if r["id"] not in gone_roads and len(r["points"]) > 1 and LineString(r["points"]).intersects(box(600, -90, 1240, 770))] + roads_new
    MAIN = {"primary", "secondary", "tertiary", "primary_link", "secondary_link", "tertiary_link"}
    dist, veh, cls = np.full(X.shape, float(R)), np.full(X.shape, float(R)), np.ones(X.shape, int)
    rank, cent, phase, two, swe, best = np.full(X.shape, -1), np.full(X.shape, 2.0), np.zeros(X.shape), np.zeros(X.shape, bool), np.full(X.shape, float(R)), np.full(X.shape, np.inf)
    RANK = [5, 4, 1, 3, 2, 0, 4, 3]
    new = {r["id"] for r in roads_new}
    for r in items:
        c = 5 if r["highway"] == "steps" else 3 if r.get("surface") in ("dirt", "gravel", "unpaved", "ground") else 0 if r["highway"] in MAIN else 2 if r["kind"] == "path" else 7 if r.get("lane") else 1
        q, t = walk(r["points"] if r["id"] in new else tdp3.smooth([tuple(p) for p in r["points"]], set()), 0.5)
        half = np.full(len(q), float(r["width"]) / 2)
        if r["id"] == NEW_ROAD:  # chỗ nối vào ngã ba rộng 6,5 m: nới dần trong 26 m
            half = np.interp(t, [0, 26], [3.5, WIDTH / 2])
        d, k = cKDTree(q).query(np.c_[X.ravel(), Z.ravel()], distance_upper_bound=half.max() + R + 3)
        ok = np.isfinite(d).reshape(X.shape)
        k = np.where(np.isfinite(d), k, 0)
        dc = np.where(ok, d.reshape(X.shape), 99.0)
        dd = dc - half[k].reshape(X.shape)
        dist = np.minimum(dist, dd)
        if r["kind"] != "path" and c != 5:
            veh = np.minimum(veh, dd)
        m = (dd < 0.5) & (RANK[c] > rank)
        rank[m], cls[m] = RANK[c], c
        if r["id"] not in new and (r["highway"] in MAIN or r["highway"] in ("residential", "unclassified", "living_street")):
            swe = np.minimum(swe, dd - (2.0 if r["highway"] in MAIN else 1.5))
        if c == 0:
            m = dc < best
            best[m] = dc[m]
            tg = np.gradient(q, axis=0)[k]
            v = np.c_[X.ravel(), Z.ravel()] - q[k]
            ln = np.maximum(np.hypot(tg[:, 0], tg[:, 1]), 1e-9)
            side = ((tg[:, 0] * v[:, 1] - tg[:, 1] * v[:, 0]) / ln).reshape(X.shape)
            along = t[k] + (tg[:, 0] * v[:, 0] + tg[:, 1] * v[:, 1]) / ln
            cent[m] = np.clip(side, -2, 2)[m]
            phase[m] = (0.5 + 0.5 * np.sin(2 * np.pi * along / 9)).reshape(X.shape)[m]
            two[m] = bool(r.get("twoWay"))
    for a in areas:
        dd = np.where(contains_xy(a["poly"], X, Z), -distance(P, a["poly"].boundary), distance(P, a["poly"]))
        m = (dd < 0.5) & (RANK[a["cls"]] > rank)
        rank[m], cls[m] = RANK[a["cls"]], a["cls"]
        dist, veh = np.minimum(dist, dd), np.minimum(veh, dd)
    blur = lambda f: ndimage.uniform_filter(ndimage.uniform_filter(f, 3), 3)
    dist, veh = blur(np.minimum(dist, R)), blur(np.minimum(veh, R))
    side = ndimage.uniform_filter(np.where(X < 668, np.maximum(-dist, swe), float(R)), 3)
    mark = np.clip((np.hypot(X - 645, Z - 135) - 12) / 4, 0, 1) * np.clip((1121 - X) / 4 + 0.0, 0, 1)
    byte = lambda v: np.clip(np.round(v * 255), 0, 255).astype("u1")
    a, b = im[r0:r1, c0:c1], sw[r0:r1, c0:c1]
    for win, val in ((a, [byte(0.5 + dist / (2 * R)), byte(0.5 + cent / 4), byte(phase), (cls * 32 + np.where(two, 26, 10)).astype("u1")]), (b, [byte(0.5 + side / (2 * R)), byte(mark), byte(0.5 + veh / (2 * R))])):
        for ch, v in enumerate(val):
            win[..., ch][touch] = v[touch]
    Image.fromarray(im).save(P_("roads.png"))
    Image.fromarray(sw).save(P_("sidewalks.png"))
    print("tô lại", int(touch.sum()), "điểm ảnh mặt đường")


# =============================================================== nền lát quanh nhà

def tidy_paved(pt, H1, houses, road):
    """Nền lát (paved.png của bake-infill) phủ cả sườn dốc quanh nhà: chỗ dốc hơn khoảng 17 độ trả lại cỏ, đá; trong 2 m quanh nhà vẫn là nền cứng."""
    m = J("paved.json")
    im = np.array(Image.open(P_("paved.png")))
    k = m["resolution"]
    c0, r0, r1 = int((750 - m["west"]) / k), int((m["north"] - pt.zt) / k) + 4, int((m["north"] - pt.zt + H1.shape[0] * STEP) / k) - 4
    X, Z = np.meshgrid(m["west"] + (np.arange(c0, im.shape[1]) + 0.5) * k, m["north"] - (np.arange(r0, r1) + 0.5) * k)
    gz, gx = np.gradient(ndimage.gaussian_filter(H1, 1.2), STEP)
    slope = ndimage.map_coordinates(np.hypot(gx, gz), [(pt.zt - Z) / STEP, (X - pt.x0) / STEP], order=1, mode="nearest")
    P = points(X, Z)
    hard = unary_union([Polygon(h["ring"]) for h in houses]).buffer(2.0)
    keep = np.maximum(1 - smoothstep(0.22, 0.38, slope), contains_xy(hard, X, Z) * (1 - smoothstep(0.6, 0.9, slope)))
    keep = np.where(distance(P, LineString(road.p)) < WIDTH / 2 + WALKW + 1.5, 1, keep)
    a = im[r0:r1, c0:]
    gone = int(((keep < 0.5) & (a[..., :2].max(-1) > 127)).sum()) * k * k
    for ch in (0, 1):
        a[..., ch] = np.minimum(a[..., ch], np.round(255 * keep)).astype("u1")
    Image.fromarray(im).save(P_("paved.png"))
    print("nền lát: trả lại cỏ", gone, "m2 sườn dốc")


# =============================================================== chính

def main():
    layers = J("focus_layers.json")
    g = Grid()
    road = Road(g)
    print("đường: dài %.0f m, cao %.1f → %.1f, dốc tối đa %.1f %%" % (road.s[-1], road.y[0], road.y[-1], np.abs(np.diff(road.y)).max() * 100))
    lane_of = lambda i, L, w=None: (i, LineString(L["p"]), (w or L["w"]) / 2)
    lanes = [(NEW_ROAD, LineString(road.p[::3]), WIDTH / 2 + WALKW), lane_of("ben-beo/loi-bai", TRACK), lane_of("ben-beo/ngo-nui", SIDE), lane_of("ben-beo/ven-bien", COAST), lane_of("ben-beo/doc-san", RAMP)]
    H = settle(read_houses(), lanes, [Polygon(HOTEL).buffer(0), Polygon(RESTAURANT).buffer(0)])
    colors = J("../tools/ben_beo_roofs.json") if os.path.exists(os.path.join(HERE, "ben_beo_roofs.json")) else {}
    houses = [{"id": "ben-beo/" + h.tag, "ring": ring_of(h.ring()), "floors": h.floors, "roof": h.roof, "color": colors.get(h.tag)} for h in H]
    solids = [Polygon(HOTEL).buffer(-2.5), Polygon(RESTAURANT).buffer(-1)]
    tdp3.faces(houses, lanes, solids)
    pt, F, M, cells, coarse, land, lay, info = ground(g, road, houses)

    # Nhà dữ liệu cũ trong vùng đã vẽ lại.
    zone = unary_union([Polygon(h["ring"]).buffer(5) for h in houses] + [Polygon(p).buffer(3) for p in (YARD, PONDS, FARM, GRAVEL, SHED_S, VILLA, RESTAURANT, HOTEL)] + [LineString(road.p).buffer(9), lay.buffer(1)] + [LineString(L["p"]).buffer(L["w"] / 2 + 1) for L in (TRACK, SIDE)])
    gone, kept = [], []
    hidden = set(J("hidden_buildings.json")["ids"])
    for b in layers["buildings"] + J("imagery_buildings.json")["buildings"]:
        p = Polygon(b["polygons"][0][0]).buffer(0)
        if p.is_empty or p.centroid.x < 742 or not box(742, -90, 1373, 770).contains(p.centroid):
            continue
        (gone if p.centroid.x > 875 or p.intersects(zone) else kept).append(b["id"])
    near = [b["id"] for b in layers["buildings"] if Polygon(b["polygons"][0][0]).buffer(0).distance(LineString(road.p)) < WIDTH / 2 + 0.3 and b["id"] not in gone and b["id"] not in hidden]
    print("nhà dữ liệu được thay:", len(gone), "| giữ trong vùng:", len(kept), kept, "| còn chạm mặt đường:", near)

    # ---- nút 5 m của cả khung, gồm phần nới ----
    w = Patch(g, WIN)
    wx, wz = w.X[::SUB, ::SUB], w.Z[::SUB, ::SUB]
    WP = points(wx, wz)
    nodes = w.cut(g.S).copy()
    a, b = pt.i0 - w.i0, pt.j0 - w.j0
    nodes[b:b + pt.nj + 1, a:a + pt.ni + 1] = coarse
    dry = contains_xy(land, wx, wz) | (wx < 900)
    shore = unary_union([LineString(q) for q in (ROCK_N, COVE, QUAY_N, APRON_E, QUAY, ROCK_M, BEACH, ROCK_S)])
    out = np.ones(wx.shape, bool)
    out[b:b + pt.nj + 1, a:a + pt.ni + 1] = False
    dw = distance(WP, shore)
    isl = np.zeros(wx.shape)
    nodes = np.where(out & ~dry, SEA - np.clip(0.5 + 0.045 * dw, 0.5, 7.0), nodes)
    sea5 = ~dry | (nodes < SEA)
    # Hạ dưới lòng đường: nút dưới mặt nhựa và vỉa hè thấp hơn 0,15 m; nút cũ ngoài vùng giữ nguyên.
    was = np.full((g.nz, g.nx), np.nan)
    was[:, :g.nx0] = np.fromfile(P_("focus_graded.f32"), "<f4").reshape(g.nz, g.nx0)
    oldsink = np.nan_to_num(w.cut(g.S) - w.cut(was), nan=0.0) > 0.05
    s, o, _ = road.near(wx, wz, 45.0)
    fresh = LineString(road.p).buffer(WIDTH / 2 + WALKW + 1.0)
    sink = np.where(wx < 700, oldsink, False) | contains_xy(fresh, wx, wz)
    for L in (TRACK, SIDE, COAST, RAMP):
        sink |= distance(WP, LineString(L["p"])) < L["w"] / 2 + 1.0
    sink |= contains_xy(lay.buffer(-1.0), wx, wz)
    sink &= ~sea5

    # ---- đường ----
    prof = lambda p, y: [[round(float(u), 2), round(float(v), 2), round(float(c), 3)] for (u, v), c in zip(p, y)]
    q, t = walk(road.p, 2.0)
    roads_new = [{"id": NEW_ROAD, "name": "Phố Cái Bèo", "highway": "primary", "surface": "asphalt", "width": WIDTH, "widthSource": "đo trên ảnh Esri", "sidewalks": True, "kind": "main", "twoWay": True, "level": True,
                  "points": ring_of(road.p[::4].tolist() + [road.p[-1].tolist()]), "profile": prof(q, np.interp(t, road.s, road.y))}]
    for i, L, surf in (("ben-beo/loi-bai", TRACK, "dirt"), ("ben-beo/ngo-nui", SIDE, "concrete"), ("ben-beo/ven-bien", COAST, "concrete"), ("ben-beo/doc-san", RAMP, "concrete")):
        q, t = walk(tdp3.smooth(L["p"], set()), 2.0)
        yy = np.interp(t, arc(np.array(L["p"], float)), L["y"])
        roads_new.append({"id": i, "name": None, "highway": "service", "surface": surf, "width": L["w"], "widthSource": "đo trên ảnh Esri", "sidewalks": False, "kind": "street", "lane": True, "twoWay": False, "points": ring_of(q[::2].tolist() + [q[-1].tolist()]), "profile": prof(q, yy)})
    replaced = [OLD_ROAD, "way/896412762:0", "way/1195187870:0", "way/1195558374:0", "way/1195558375:0", "way/1195558377:0", "way/1195558378:0", "way/1195558379:0"]
    big = lambda p: max(getattr(p, "geoms", [p]), key=lambda k: k.area)
    areas = [{"poly": big(lay.difference(LineString(road.p).buffer(WIDTH / 2 + 0.5)).buffer(0)), "cls": 7}, {"poly": Polygon(FORECOURT).buffer(0), "cls": 1}, {"poly": Polygon(DIRT_LOT), "cls": 3}, {"poly": Polygon(GRAVEL).buffer(-1).buffer(0), "cls": 3}]
    yard = Polygon(YARD).buffer(0).difference(unary_union([Polygon([(1050, 330), (1100, 330), (1100, 428), (1050, 428)])]))
    areas.append({"poly": big(yard.intersection(Polygon([(1080, 540), (1180, 540)] + [(x, 428 + 3.2 * np.sin(x * 0.21) + 2.1 * np.sin(x * 0.53 + 1)) for x in range(1180, 1079, -2)])).buffer(0)), "cls": 7})
    paint(roads_new, set(replaced), areas, road, layers)
    tidy_paved(pt, F, houses, road)

    # ---- ghi ----
    F.astype("<f4").tofile(P_("ben_beo_fine.f32"))
    M.tofile(P_("ben_beo_fine.u8"))
    cells.astype("u1").tofile(P_("ben_beo_cells.u8"))
    nodes.astype("<f4").tofile(P_("ben_beo_nodes.f32"))
    np.where(sea5, 2, sink).astype("u1").tofile(P_("ben_beo_nodes.u8"))
    np.where(g.sea[:, g.nx0:], np.nan, g.S[:, g.nx0:]).astype("<f4").tofile(P_("ben_beo_east.f32"))
    fr = lambda q: [round(float(np.interp(q, road.s, c)), 3) for c in (road.p[:, 0], road.p[:, 1], road.y, road.n[:, 0], road.n[:, 1])]
    at = lambda x, z: round(float(road.at(x, z)), 1)
    town = {"status": __doc__.split("\n\n")[2].strip(), "houses": houses, "walls": [], "trees": [], "poles": [], "lanes": {}}
    meta = pt.meta(note=__doc__.split("\n\n")[2].strip(), east=EAST, nodes={"x0": w.x0, "zTop": w.zt, "ni": w.ni, "nj": w.nj}, roads=roads_new, replaced=replaced, replaces=gone, width=WIDTH, walk=WALKW, deck=Q,
                   frames=[fr(q) for q in np.arange(0, road.s[-1] + 0.01, 2.0)], length=float(road.s[-1]),
                   marks={k: at(*v) for k, v in {"apron0": (836, 114), "gap": (905, 190), "apron1": (934, 291), "track": (961.5, 386), "side": (801.5, 118), "ramp": (1078, 498), "forecourt": (1125, 544), "lot0": (900, 184), "lot1": (911, 216), "hotel0": (1090, 517), "hotel1": (1108, 539), "resto0": (1118, 543), "resto1": (1158, 537)}.items()},
                   quayN=QUAY_N, apronE=APRON_E, quay=QUAY, quayIn=QUAY_IN, apronS=APRON_S, apronN=APRON_N, strips=STRIPS, yard=YARD, forecourt=FORECOURT, beach=BEACH, back=BEACH_BACK, rockN=ROCK_N, rockM=ROCK_M, rockS=ROCK_S, cove=COVE,
                   ponds=PONDS, farm=FARM, villa=VILLA, hotel=HOTEL, restaurant=RESTAURANT, coast=COAST, track=TRACK, side=SIDE, ramp=RAMP, islets=ISLETS, land=ring_of(land.exterior.coords[:-1], 1), town=town,
                   place={"game": [1149.0, 540.0], "look": [1176.0, 531.0]})
    json.dump(meta, open(P_("ben_beo.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    sl = info["slope"][info["free"]]
    print("ô mịn", int(cells.sum()), "/", cells.size, "| cao", round(float(F.min()), 1), round(float(F.max()), 1), "| dốc đất tự do p50 %.2f p90 %.2f p99 %.2f" % tuple(np.percentile(sl, (50, 90, 99))))
    for h in houses:
        if h["y"] - max(ya for ya in h.get("laneY", [h["y"]])) > 0.9:
            print("   thềm cao:", h["id"], h["y"], h.get("laneY"), h.get("setback"))


if __name__ == "__main__":
    main()
