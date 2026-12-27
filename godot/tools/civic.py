#!/usr/bin/env python3
"""Trụ sở Công an Đặc khu Cát Hải (số 16 đường 1/4) và Bệnh viện Đa khoa Cát Bà (số 123 Hà Sen): nền, sân, tường chắn, đường -> data/civic*.*

Chạy SAU CÙNG, sau ben_beo.py:  python3 tools/civic.py   (numpy, scipy, shapely, pillow; khoảng 15 giây), rồi `--import`.

Vị trí: đường bao bệnh viện theo OSM (way 1416093115–1416093121); trụ sở công an đo trên ảnh Esri World Imagery z18 (chân nhà = mép mái
trừ độ nghiêng của ảnh, khoảng 0,33 m mỗi mét cao), đối chiếu ảnh chụp mặt tiền và ảnh chụp từ mái nhà. ESTIMATED: mọi cao độ nền (DEM 30 m
đặt sân sau bệnh viện và sân trụ sở lên lưng dốc, ảnh cho thấy sân gần bằng nhau, giật cấp bằng tường chắn), tường chắn, bậc sân.
File chung chỉ sửa roads.png, sidewalks.png, paved.png trong khung hai khu; phần còn lại nằm trong data/civic*, ghép lúc nạp (scripts/terrain.gd).
"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
from shapely import contains_xy, distance, points
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tdp3

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
J = lambda n: json.load(open(os.path.join(DATA, n), encoding="utf-8"))
P_ = lambda n: os.path.join(DATA, n)
STEP, SUB = 1.25, 4

# ---------- trụ sở công an ----------
YARD_P = 32.6  # m: sân sau
POLICE = {
    "yard": [(16.6, 410.4), (16.6, 366.3), (38.0, 364.6), (53.0, 366.0), (66.0, 367.6), (67.2, 400.4), (70.2, 400.4), (70.5, 406.9), (64.0, 408.2), (36.0, 410.9)],
    "front": [(58.0, 367.0), (66.0, 367.6), (67.1, 398.9), (55.5, 398.9), (55.5, 395.0), (58.0, 395.0)],
    "wall_w": [(16.6, 410.4), (16.6, 366.3)],
    "wall_s": [(16.6, 366.3), (38.0, 364.6), (53.0, 366.0), (65.6, 367.5)],
    "path": [(66.6, 366.4), (58.0, 365.75), (53.2, 365.0), (43.0, 363.4), (39.6, 361.6), (38.6, 357.0), (40.0, 350.0)],
}
REPLACES_P = ["overture/" + k for k in ("329f013f", "ec1b5f6e", "27dd9301", "18a55083", "aa53028e", "5f5ea88e")]
GONE_P = ["way/458259692:0", "way/957082249:0"]

# ---------- bệnh viện ----------
L0, M0, U0 = 10.9, 12.2, 14.0  # sân trước, vườn giữa, dãy nhà sau
U2 = np.array([0.978, -0.2077])
HOSPITAL = {
    "low": [(-454.2, 862.4), (-453.0, 870.0), (-455.2, 879.4), (-464.5, 881.0), (-467.0, 882.6), (-492.0, 885.4), (-494.2, 879.6), (-512.6, 879.8), (-518.2, 873.4), (-544.6, 878.0), (-546.9, 868.0),
            (-537.0, 866.0), (-543.0, 834.6), (-541.8, 833.3), (-531.2, 831.3), (-528.3, 831.6), (-526.0, 843.8), (-494.0, 843.8), (-484.6, 842.5), (-480.6, 843.6), (-466.6, 840.3), (-458.2, 842.0), (-456.2, 846.6), (-455.1, 858.6)],
    "mid": [(-526.0, 843.8), (-494.0, 843.8), (-484.6, 842.5), (-480.6, 843.6), (-466.6, 840.3), (-458.2, 842.0), (-470.2, 819.1), (-487.5, 822.7), (-528.3, 831.6)],
    "high": [(-548.0, 834.4), (-541.8, 833.3), (-531.2, 831.3), (-528.3, 831.6), (-487.5, 822.7), (-470.2, 819.1), (-480.6, 801.4), (-483.6, 802.0), (-523.4, 810.4), (-532.5, 809.0), (-547.0, 811.9)],
    "lane": [(-479.8, 801.0), (-470.4, 817.4), (-465.3, 825.0), (-455.6, 846.5), (-454.2, 862.4)],  # hàng rào dọc ngõ 636702283
    "garden": [[(-522.8, 840.5), (-500.9, 840.5), (-500.6, 827.0), (-525.0, 832.4)], [(-498.0, 840.5), (-487.0, 840.5), (-487.4, 838.0), (-486.8, 832.0), (-488.3, 824.2), (-497.7, 826.3)]],
    # tường chắn: phía thấp nằm bên trái hướng đi
    "walls": [
        {"id": "san-vuon", "p": [(-528.3, 831.6), (-526.0, 843.8), (-494.0, 843.8), (-484.6, 842.6), (-480.4, 843.5)], "lo": L0, "hi": M0, "gap": [(-499.4, 843.8), 2.6]},
        {"id": "dong", "p": [(-466.6, 840.2), (-458.3, 841.95)], "lo": L0, "hi": M0},
        {"id": "vuon-sau", "p": [(-528.3, 831.6), (-487.5, 822.7), (-470.2, 819.1)], "lo": M0, "hi": U0, "gap": [(-499.0, 825.2), 2.6]},
        {"id": "lung", "p": [(-547.0, 811.9), (-532.5, 809.0), (-523.4, 810.4), (-483.6, 802.0), (-479.8, 801.0)], "lo": U0, "hi": None},
    ],
}
BACK_LANE = "way/636702283:0"
REPLACES_H = ["way/14160931%d" % k for k in range(15, 22)] + ["overture/" + k for k in ("d13bab64", "709f296f")]
APPROACH = [(-452.6, 865.12), (-451.0, 865.0), (-436.0, 867.0), (-421.0, 877.0)]


def walk(p, gap):
    p = np.asarray(p, float)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    t = np.linspace(0, s[-1], max(2, int(np.ceil(s[-1] / gap)) + 1))
    return np.c_[np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])], t


def tri(ha, hb, hc, hd, u, v):
    return np.where(u + v <= 1, ha + (hb - ha) * u + (hc - ha) * v, hd + (hc - hd) * (1 - u) + (hb - hd) * (1 - v))


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Base:
    """Mặt nền v46: lưới 5 m, chồng mảnh mịn tổ dân phố 3."""

    def __init__(self):
        f = J("focus.json")
        self.nx, self.nz, self.x0, self.zt = f["nx"], f["nz"], f["x0"], f["zTop"]
        self.S = np.fromfile(P_("ground_surface.f32"), "<f4").reshape(self.nz, self.nx).astype(float)
        self.G = np.fromfile(P_("focus_graded.f32"), "<f4").reshape(self.nz, self.nx).astype(float)
        m = self.t = J("tdp3_ground.json")
        self.th = np.fromfile(P_("tdp3_fine.f32"), "<f4").reshape(m["nz"], m["nx"]).astype(float)
        self.tc = np.fromfile(P_("tdp3_cells.u8"), "u1").reshape(m["nj"], m["ni"])


class Patch:
    def __init__(self, b, x0, z0, x1, z1):
        self.b = b
        self.i0, self.j0 = round((x0 - b.x0) / 5), round((b.zt - z1) / 5)
        self.ni, self.nj = round((x1 - x0) / 5), round((z1 - z0) / 5)
        self.x0, self.zt = b.x0 + 5 * self.i0, b.zt - 5 * self.j0
        self.nx, self.nz = self.ni * SUB + 1, self.nj * SUB + 1
        self.X, self.Z = np.meshgrid(self.x0 + np.arange(self.nx) * STEP, self.zt - np.arange(self.nz) * STEP)
        self.P = points(self.X, self.Z)
        i, j = np.arange(self.nx) / SUB, np.arange(self.nz) / SUB
        a, c = np.minimum(i.astype(int), self.ni - 1), np.minimum(j.astype(int), self.nj - 1)
        u, v = np.meshgrid(i - a, j - c)
        A, B = np.meshgrid(a + self.i0, c + self.j0)
        S = b.S
        H = tri(S[B, A], S[B, A + 1], S[B + 1, A], S[B + 1, A + 1], u, v)
        # chỗ mảnh mịn tổ dân phố 3 đang vẽ: lấy đúng mặt của mảnh đó
        t = b.t
        di, dj = self.i0 - round((t["x0"] - b.x0) / 5), self.j0 - round((b.zt - t["zTop"]) / 5)
        for jj in range(self.nj):
            for ii in range(self.ni):
                q, r = jj + dj, ii + di
                if 0 <= q < t["nj"] and 0 <= r < t["ni"] and b.tc[q, r]:
                    H[jj * SUB:jj * SUB + SUB + 1, ii * SUB:ii * SUB + SUB + 1] = b.th[q * SUB:q * SUB + SUB + 1, r * SUB:r * SUB + SUB + 1]
        self.H0 = H

    def solve(self, target, reach=6.0, edge=1):
        """Mặt đất qua các nút đích, ngoài ra giữ nền cũ; chênh lệch tắt dần trong `reach` mét. Viền khung giữ nguyên."""
        H0 = self.H0
        fixed = ~np.isnan(target)
        rim = np.zeros(H0.shape, bool)
        rim[:edge] = rim[-edge:] = True
        rim[:, :edge] = rim[:, -edge:] = True
        d = np.where(fixed & ~rim, np.nan_to_num(target) - H0, 0.0)
        hold = fixed | rim
        lam = (STEP / reach) ** 2
        D = d.copy()
        for _ in range(900):
            N = np.zeros_like(D)
            N[1:-1, 1:-1] = (D[2:, 1:-1] + D[:-2, 1:-1] + D[1:-1, 2:] + D[1:-1, :-2]) / (4 + lam)
            N[hold] = d[hold]
            if np.abs(N - D).max() < 1e-4:
                break
            D = N
        return H0 + D

    def meta(self, **k):
        return {"x0": self.x0, "zTop": self.zt, "step": STEP, "nx": self.nx, "nz": self.nz, "sub": SUB, "ni": self.ni, "nj": self.nj, **k}


TUCK = 1.5  # m: nút đất ngay sau tường chắn hạ bằng chân tường để tam giác 1,25 m không lòi ra trước tường; dải lát 3 m của _retain (civic_kit.gd) che lại


def tuck(H, pt, line, behind, low):
    m = behind & (distance(pt.P, LineString(line)) < TUCK)
    m[[0, -1]] = m[:, [0, -1]] = False
    H[m] = low[m] if isinstance(low, np.ndarray) else low


def police(b):
    pt = Patch(b, -12.3122, 346.482, 72.6878, 421.482)
    X, Z, P = pt.X, pt.Z, pt.P
    yard = Polygon(POLICE["yard"])
    inside = contains_xy(yard, X, Z)
    d = distance(P, yard)
    S5 = lambda x, z: ndimage.map_coordinates(b.S, [(b.zt - z) / 5, (x - b.x0) / 5], order=1)
    street = S5(np.full(X.shape, 68.6), np.clip(Z, 362, 410))
    level = YARD_P + (street - YARD_P) * ss(40, 57.5, X)
    T = np.full(X.shape, np.nan)
    keep = ~inside & (d >= 0)
    T[keep] = np.minimum(pt.H0, YARD_P + 3.8 + 1.05 * np.maximum(d - 3.2, 0))[keep]
    T[inside] = level[inside]
    H = pt.solve(T)
    # ngõ đi bộ phía nam sát tường: hạ nền để dải lát không bị đất đội lên
    line = LineString(POLICE["path"])
    q, _ = walk(POLICE["path"], 1.0)
    y = ndimage.gaussian_filter1d(ndimage.map_coordinates(pt.H0, [(pt.zt - q[:, 1]) / STEP, (q[:, 0] - pt.x0) / STEP], order=1, mode="nearest"), 2.5, mode="nearest")
    dd, k = cKDTree(q).query(np.c_[X.ravel(), Z.ravel()])
    dd, k = dd.reshape(X.shape), k.reshape(X.shape)
    near = ~inside & (dd < 2.5)
    near[[0, -1]] = near[:, [0, -1]] = False
    H[near] = y[k[near]] - 0.05
    tuck(H, pt, POLICE["wall_w"], ~inside, YARD_P)
    tuck(H, pt, POLICE["wall_s"], ~inside, level)
    mask = np.zeros(X.shape + (3,), np.uint8)
    mask[..., 2] = np.where(d < 3.0, 255, 0)
    road = {"id": "civic/loi-bo", "name": None, "highway": "footway", "surface": "concrete", "width": 1.6, "sidewalks": False, "kind": "path", "level": True,
            "points": [[round(a, 2), round(c, 2)] for a, c in POLICE["path"]], "profile": [[round(float(a), 2), round(float(c), 2), round(float(e), 3)] for (a, c), e in zip(q, y)]}
    return pt, H, mask, [road], yard


def hospital(b):
    pt = Patch(b, -557.3122, 791.482, -442.3122, 896.482)
    X, Z, P = pt.X, pt.Z, pt.P
    low, mid, high = (Polygon(HOSPITAL[k]) for k in ("low", "mid", "high"))
    T = np.full(X.shape, np.nan)
    inside = np.zeros(X.shape, bool)
    for poly, y in ((low, L0), (mid, M0), (high, U0)):
        m = contains_xy(poly, X, Z)
        T[m] = y
        inside |= m
    # Dọc ngõ phía đông: bờ cỏ thoải từ mặt ngõ xuống sân, không cần tường chắn.
    lane = LineString(HOSPITAL["lane"])
    q, _ = walk(HOSPITAL["lane"], 1.0)
    ly = ndimage.map_coordinates(pt.H0, [(pt.zt - q[:, 1]) / STEP, (q[:, 0] - pt.x0) / STEP], order=1)
    dl, k = cKDTree(q).query(np.c_[X.ravel(), Z.ravel()])
    dl, k = dl.reshape(X.shape), k.reshape(X.shape)
    f = 1 - np.clip((dl - 0.5) / 2.0, 0, 1)
    m = inside & (dl < 2.5) & (Z < 860.5)
    T[m] = (T + (ly[k] - T) * f)[m]
    out = unary_union([low, mid, high])
    d = distance(P, out)
    T[~inside & (d < 60)] = pt.H0[~inside & (d < 60)]
    H = pt.solve(T)
    for w in HOSPITAL["walls"]:
        behind = contains_xy(high, X, Z) if w["id"] == "vuon-sau" else contains_xy(mid, X, Z) if w["id"] in ("san-vuon", "dong") else ~contains_xy(out, X, Z)
        tuck(H, pt, w["p"], behind, w["lo"])
    tuck(H, pt, [(-480.4, 843.5), (-466.6, 840.2)], contains_xy(mid, X, Z), L0)  # mặt bắc nhà 116 làm tường chắn
    # sân sau nhà 118: nền ngoài thấp hơn, để dốc tự nhiên
    mask = np.zeros(X.shape + (3,), np.uint8)
    mask[..., 2] = np.where(d < 2.0, 255, 0)
    # Ngõ sau chạy sát tường chắn "lung": đất ngay sau tường bị hạ (tuck), nên mặt ngõ đoạn đó giữ cao độ cũ [x, z, y, trọng số]
    back = next(r for r in J("focus_layers.json")["roads"] if r["id"] == BACK_LANE)
    q, s = walk(back["points"], 0.5)
    y = ndimage.gaussian_filter1d(ndimage.map_coordinates(pt.H0, [(pt.zt - q[:, 1]) / STEP, (q[:, 0] - pt.x0) / STEP], order=1, mode="nearest"), 3.0)
    near = np.flatnonzero(distance(points(q), LineString(next(w["p"] for w in HOSPITAL["walls"] if w["id"] == "lung"))) < 4.6)
    a, b_ = s[near[0]], s[near[-1]]
    w = np.minimum(ss(a - 4, a, s), 1 - ss(b_, b_ + 4, s))
    hold = [[round(float(v), 3) for v in (*q[i], y[i], w[i])] for i in np.flatnonzero(w > 0)]
    r0 = next(r for r in J("focus_layers.json")["roads"] if r["id"] == "way/636702278:0")
    prof = np.array(J("road_profiles.json")["way/636702278:0"])
    q, _ = walk(APPROACH, 1.0)
    _, k = cKDTree(prof[:, :2]).query(q)
    y = ndimage.gaussian_filter1d(prof[k, 2], 2.0, mode="nearest")
    road = {**r0, "id": "civic/duong-vao", "lane": True, "points": [list(p) for p in APPROACH], "profile": [[round(float(a), 2), round(float(c), 2), round(float(e), 3)] for (a, c), e in zip(q, y)]}
    road["hold"] = hold  # tạm gửi kèm, main() tách ra "holds"
    return pt, H, mask, [road], out


def cells_of(pt, H, mask):
    """Ô 5 m cần lưới mịn: có nút khác nền cũ; viền khung luôn trùng nền cũ."""
    ch = np.abs(H - pt.H0) > 0.004
    cells = np.zeros((pt.nj, pt.ni), np.uint8)
    for j in range(pt.nj):
        for i in range(pt.ni):
            cells[j, i] = ch[j * SUB:j * SUB + SUB + 1, i * SUB:i * SUB + SUB + 1].any()
    return cells


def current_roads():
    """Danh sách đường đang vẽ ở v46 trong hai khung (đường của tung_thu, ben_beo nằm ngoài)."""
    return [r for r in J("focus_layers.json")["roads"] if len(r["points"]) > 1]


def paint(gone, roads_new, windows):
    """Tô lại roads.png, sidewalks.png quanh đường bỏ và đường mới; cùng cách mã với bake-roads.mjs, tung_thu.paint, ben_beo.paint."""
    meta = J("roads_tex.json")
    R, W0, N0 = meta["range"], meta["west"], meta["north"]
    im, sw = np.array(Image.open(P_("roads.png"))), np.array(Image.open(P_("sidewalks.png")))
    layers = current_roads()
    by = {r["id"]: r for r in layers}
    MAIN = {"primary", "secondary", "tertiary", "primary_link", "secondary_link", "tertiary_link"}
    RANK = [5, 4, 1, 3, 2, 0, 4, 3]
    new = {r["id"] for r in roads_new}
    byte = lambda v: np.clip(np.round(v * 255), 0, 255).astype("u1")
    for wx0, wz0, wx1, wz1 in windows:
        c0, c1, r0, r1 = int(wx0 - W0), int(wx1 - W0), int(N0 - wz1), int(N0 - wz0)
        X, Z = np.meshgrid(W0 + np.arange(c0, c1) + 0.5, N0 - np.arange(r0, r1) - 0.5)
        P = points(X, Z)
        frame = box(wx0, wz0, wx1, wz1)
        lines = [LineString(by[i]["points"]) for i in gone] + [LineString(r["points"]) for r in roads_new]
        touch = distance(P, unary_union([l for l in lines if l.intersects(frame)])) < 8.5
        items = [r for r in layers if r["id"] not in gone and LineString(r["points"]).intersects(frame.buffer(20))] + [r for r in roads_new if LineString(r["points"]).intersects(frame)]
        dist, veh, cls = np.full(X.shape, float(R)), np.full(X.shape, float(R)), np.ones(X.shape, int)
        rank, cent, phase, two = np.full(X.shape, -1), np.full(X.shape, 2.0), np.zeros(X.shape), np.zeros(X.shape, bool)
        swe, best = np.full(X.shape, float(R)), np.full(X.shape, np.inf)
        for r in items:
            c = 5 if r["highway"] == "steps" else 3 if r.get("surface") in ("dirt", "gravel", "unpaved", "ground") else 0 if r["highway"] in MAIN else 2 if r["kind"] == "path" else 7 if r.get("lane") else 1
            q, t = walk(r["points"] if r["id"] in new else tdp3.smooth([tuple(p) for p in r["points"]], set()), 0.5)
            half = float(r["width"]) / 2
            d, k = cKDTree(q).query(np.c_[X.ravel(), Z.ravel()], distance_upper_bound=half + R + 3)
            ok = np.isfinite(d).reshape(X.shape)
            k = np.where(np.isfinite(d), k, 0)
            dc = np.where(ok, d.reshape(X.shape), 99.0)
            dd = dc - half
            dist = np.minimum(dist, dd)
            if r["kind"] != "path" and c != 5:
                veh = np.minimum(veh, dd)
            m = (dd < 1.5) & (RANK[c] > rank)  # rộng hơn mép để góc ngã ba bo tròn không lộ nhựa
            rank[m], cls[m] = RANK[c], c
            if r["highway"] in MAIN or r["highway"] in ("residential", "unclassified", "living_street"):
                swe = np.minimum(swe, dd - (2.0 if r["highway"] in MAIN else 1.5))
            if c == 0:
                m = dc < best
                best[m] = dc[m]
                tg = np.gradient(q, axis=0)[k]
                v = np.c_[X.ravel(), Z.ravel()] - q[k]
                ln = np.maximum(np.hypot(tg[:, 0], tg[:, 1]), 1e-9)
                cent[m] = np.clip(((tg[:, 0] * v[:, 1] - tg[:, 1] * v[:, 0]) / ln).reshape(X.shape), -2, 2)[m]
                along = t[k] + (tg[:, 0] * v[:, 0] + tg[:, 1] * v[:, 1]) / ln
                phase[m] = (0.5 + 0.5 * np.sin(2 * np.pi * along / 9)).reshape(X.shape)[m]
                two[m] = bool(r.get("twoWay"))
        # lòng đường và vạch kẻ của phố chính giữ nguyên điểm ảnh cũ: chỉ tô ngoài mép phố
        main = [LineString(r["points"]).buffer(float(r["width"]) / 2 + 1.0) for r in items if r["highway"] in MAIN]
        if main:
            touch &= ~contains_xy(unary_union(main), X, Z)
        blur = lambda f: ndimage.uniform_filter(ndimage.uniform_filter(f, 3), 3)
        dist, veh = blur(np.minimum(dist, R)), blur(np.minimum(veh, R))
        side = ndimage.uniform_filter(np.maximum(-dist, swe), 3)
        a, b = im[r0:r1, c0:c1], sw[r0:r1, c0:c1]
        a_new = [byte(0.5 + dist / (2 * R)), byte(0.5 + cent / 4), byte(phase), (cls * 32 + np.where(two, 26, 10)).astype("u1")]
        for ch, v in enumerate(a_new):
            a[..., ch][touch] = v[touch]
        b[..., 0][touch] = byte(0.5 + side / (2 * R))[touch]
        b[..., 2][touch] = byte(0.5 + veh / (2 * R))[touch]
        print("tô lại", int(touch.sum()), "điểm ảnh mặt đường")
    Image.fromarray(im).save(P_("roads.png"))
    Image.fromarray(sw).save(P_("sidewalks.png"))


def tidy(parts):
    """paved.png: trong hai khuôn viên là nền cứng, trên sườn dốc quanh đó trả lại cỏ, đá."""
    m = J("paved.json")
    im = np.array(Image.open(P_("paved.png")))
    k = m["resolution"]
    green = unary_union([Polygon(g) for g in HOSPITAL["garden"]] + [LineString(HOSPITAL["lane"][:-1]).buffer(2.4)])  # vườn cây, bờ cỏ dọc ngõ
    for pt, H, yard in parts:
        c0, c1 = int((pt.x0 - m["west"]) / k) + 2, int((pt.X[0, -1] - m["west"]) / k) - 2
        r0, r1 = int((m["north"] - pt.zt) / k) + 2, int((m["north"] - pt.Z[-1, 0]) / k) - 2
        X, Z = np.meshgrid(m["west"] + (np.arange(c0, c1) + 0.5) * k, m["north"] - (np.arange(r0, r1) + 0.5) * k)
        gz, gx = np.gradient(ndimage.gaussian_filter(H, 1.0), STEP)
        slope = ndimage.map_coordinates(np.hypot(gx, gz), [(pt.zt - Z) / STEP, (X - pt.x0) / STEP], order=1, mode="nearest")
        lawn = contains_xy(green, X, Z)
        ins = contains_xy(yard.buffer(0.8), X, Z) & ~lawn
        keep = np.where(ins, 1, np.where(lawn, 0, 1 - ss(0.35, 0.6, slope)))
        a = im[r0:r1, c0:c1]
        for ch in (0, 1):
            a[..., ch] = np.where(ins, 255, np.minimum(a[..., ch], np.round(255 * keep))).astype("u1")
    Image.fromarray(im).save(P_("paved.png"))


def main():
    b = Base()
    ids = {x["id"] for x in J("focus_layers.json")["buildings"]} | {x["id"] for x in J("imagery_buildings.json")["buildings"]}
    full = lambda names: [i for n in names for i in ids if i.startswith(n)]
    out = {"note": __doc__.split("\n\n")[2].strip(), "patches": []}
    parts, blob = [], {"f32": [], "u8": [], "cells": []}
    roads = []
    for name, make in (("police", police), ("hospital", hospital)):
        pt, H, mask, rs, yard = make(b)
        cells = cells_of(pt, H, mask)
        assert not (np.abs(H - pt.H0)[[0, -1]].max() > 1e-6 or np.abs(H - pt.H0)[:, [0, -1]].max() > 1e-6)
        H.astype("<f4").tofile(P_("civic_%s_fine.f32" % name))
        mask.tofile(P_("civic_%s_fine.u8" % name))
        cells.tofile(P_("civic_%s_cells.u8" % name))
        ring = [[round(float(x), 2), round(float(z), 2)] for x, z in list(yard.exterior.coords)[:-1]]
        out["patches"].append(pt.meta(name=name, yard=ring))
        roads += rs
        parts.append((pt, H, yard))
        gz, gx = np.gradient(H, STEP)
        print("%-9s ô mịn %d/%d | cao %.1f..%.1f | đổi %.1f..%.1f m" % (name, cells.sum(), cells.size, H.min(), H.max(), (H - pt.H0).min(), (H - pt.H0).max()))
        for r in rs:
            p = np.array(r["profile"])
            print("   ", r["id"], "cao %.1f..%.1f, dốc tối đa %.0f %%" % (p[:, 2].min(), p[:, 2].max(), 100 * (np.abs(np.diff(p[:, 2])) / np.maximum(np.hypot(*np.diff(p[:, :2], axis=0).T), 0.1)).max()))
    gone = GONE_P + ["way/636702278:0"]
    paint(gone, roads, [(6, 340, 120, 425), (-560, 785, -412, 900)])
    tidy(parts)
    holds = {BACK_LANE: next(r.pop("hold") for r in roads if "hold" in r)}
    out |= {"replaced": gone, "holds": holds, "roads": roads, "replaces": full(REPLACES_P + REPLACES_H), "police": POLICE, "hospital": HOSPITAL,
            "places": [{"id": "cong-an-cat-hai", "name": "Công an Đặc khu Cát Hải", "game": [69.0, 386.6], "look": [58.0, 381.8]},
                       {"id": "benh-vien-cat-ba", "name": "Bệnh viện Đa khoa Cát Bà", "game": [-443.5, 866.0], "look": [-456.0, 864.6]}]}
    json.dump(out, open(P_("civic.json"), "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
