#!/usr/bin/env python3
"""Bãi tắm Tùng Thu, Phố Tùng Thu và khu nhà dân đầu Phố Tùng Dinh -> data/tung_thu*.*, data/tung_dinh*.*

Chạy SAU CÙNG, sau mọi lần nướng đường và sau fort.py:  python3 tools/tung_thu.py   (numpy, scipy, shapely, pillow; khoảng 40 giây)

Đo trên ảnh Esri World Imagery z18 (Vantor, chụp 08/01/2026, 0,34 m), sai số đọc khoảng ±1–2 m: tim đường, bề rộng mặt nhựa và vỉa hè,
mép nước, kè đá, lối xuống bãi, từng công trình, từng mái nhà (tung_thu_trace.txt). Vật liệu, lan can, bảng, dù, đèn: theo ảnh khách chụp
12/2026 và ảnh báo (chỉ để nhìn). ESTIMATED: mọi cao độ (DEM 30 m kéo cả vách núi vào lòng đường, ảnh cho thấy mặt đường chỉ cao hơn
bãi khoảng 4–5 m), độ dốc bãi, số tầng, chiều cao nhà. File chung chỉ sửa roads.png và sidewalks.png trong dải quanh đường đã vẽ lại;
focus_layers.json, ground_surface.f32, focus_graded.f32 giữ nguyên, phần thay nằm trong file riêng và được ghép lúc nạp (scripts/terrain.gd).
"""
import json, math, os, shutil, sys, tempfile
import numpy as np
import shapely
from PIL import Image
from scipy import ndimage
from scipy.interpolate import splev, splprep
from scipy.spatial import cKDTree
from shapely import contains_xy, distance, points
from shapely.geometry import LineString, MultiPoint, Point, Polygon, box
from shapely.ops import unary_union
from shapely.strtree import STRtree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tdp3  # khung mái, mặt tiền, mặt đất mịn quanh nhà: dùng lại cách làm của tổ dân phố 3

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")
J = lambda n: json.load(open(os.path.join(DATA, n), encoding="utf-8"))
P_ = lambda n: os.path.join(DATA, n)
STEP, SUB = 1.25, 4
WEST = 36                    # cột 5 m thêm về phía tây lưới chung (bội của 6 = ô 30 m)
ROAD = "way/494169380:0"
NEW_ROAD = "tung-thu/pho"    # mã riêng: các lớp trang trí theo mã OSM (xe đỗ, biển quảng cáo, đèn so le) không đặt đồ lên đường này
SINK = 0.15
SEA = -0.25

# ---------- Phố Tùng Thu: tim đường đọc trên ảnh, từ ngã ba Tùng Dinh ra bãi rồi đi tiếp về phía bắc ----------
CENTRE = [(-565, 135), (-577, 152), (-587, 172), (-600, 190), (-620, 204), (-647, 210), (-675, 219), (-695, 232), (-709, 252), (-715, 275), (-720, 300), (-722, 327),
          (-726, 352), (-732, 377), (-742, 402), (-755, 427), (-772, 448), (-793, 467), (-812, 477), (-845, 493), (-868, 530), (-870, 588), (-863, 620), (-837, 673)]
WIDTH = 10.0                 # m mặt nhựa (đo trên ảnh: 9,5–10,5)
# mét dọc đường -> cao độ (ESTIMATED): qua yên ngựa giữa hai quả đồi rồi thoải xuống ven bãi. None = giữ cao độ cũ.
PROFILE = [(72, None), (112, 12.7), (160, 11.7), (200, 10.0), (240, 8.5), (285, 7.4), (340, 6.95), (400, 6.75), (460, 6.6), (505, 6.55), (560, 5.9), (605, 5.2), (650, 4.3), (690, 3.5)]
WALK = (166.0, 430.0)        # vỉa hè + tường gờ + ống thép phía biển
WALL = (252.0, 430.0)        # kè đứng phía biển (trước đó là taluy cây bụi)

# ---------- bãi ----------
SHORE = [(-957, 266), (-945, 269), (-930, 271), (-900, 274), (-870, 274), (-840, 268), (-800, 258), (-770, 243), (-749, 229)]
EAST = [(-749, 229), (-747.6, 200), (-746.4, 166)]                       # chân kè đá phía đông
QUAY = [(-746.4, 166), (-745.4, 163), (-745.2, 133), (-741, 128.5)]       # bến bê tông nhỏ
SOUTH = [(-741, 128.5), (-737, 119), (-734, 106), (-731, 85)]
# Mũi đất hẹp phía tây bãi (Esri: rừng kín tới mép nước)
RIDGE = [[-1046, 350], [-1036, 300], [-1030, 250], [-1040, 200], [-1040, 150], [-1034, 98], [-1012, 98], [-1002, 150], [-992, 200], [-978, 240], [-958, 285], [-948, 330], [-950, 352]]
HEAD = [(-988, 85), (-990, 120), (-990, 160), (-987, 205), (-981, 232), (-973, 250), (-965, 258), (-957, 266)]  # mũi đá phía tây
SAND = [(-957, 266), (-954, 285), (-951, 303), (-948, 318), (-944, 331), (-930, 342), (-912, 350), (-890, 351), (-852, 349), (-835, 352), (-806, 347), (-790, 344), (-776, 337), (-764, 325),
        (-754, 309), (-748.5, 298), (-746.5, 283), (-748, 250), (-749, 229)]
REVET = [(-749.5, 229), (-748, 200), (-746.8, 165), (-738, 165), (-737.5, 200), (-738, 250), (-740, 285), (-743, 300), (-748.5, 297), (-746.5, 283), (-748, 250)]
# Đất bằng sau bãi (sân, vườn, bãi xe, biệt thự, dải cỏ dưới kè, đường đất ra bến).
PLATEAU = [(-944, 331), (-934, 345), (-926, 356), (-921, 368), (-914, 380), (-906, 392), (-902, 408), (-896, 424), (-884, 434), (-871, 440), (-868, 452), (-868, 474), (-862, 486), (-842, 477), (-800, 459),
           (-780, 442), (-760, 425), (-744, 392), (-734, 360), (-729, 330), (-727, 300), (-723, 280), (-720, 262), (-720, 250), (-721, 235), (-722, 200), (-722, 170), (-720, 158), (-722, 138), (-730, 129), (-741, 128.5),
           (-745.2, 133), (-745.4, 163), (-738, 166), (-737.5, 200), (-738, 250), (-740, 285), (-743, 300), (-748.5, 298)]
LEVELS = [(-940, 338, 2.5), (-918, 352, 2.75), (-900, 352, 2.7), (-870, 352, 2.7), (-840, 354, 2.7), (-800, 352, 2.7), (-770, 340, 2.65), (-750, 320, 2.6), (-738, 300, 2.6), (-908, 376, 3.3), (-868, 367, 2.85),
          (-830, 380, 2.85), (-790, 376, 2.8), (-760, 375, 2.9), (-742, 365, 2.9), (-880, 414, 4.1), (-896, 415, 4.4), (-866, 408, 3.6), (-850, 408, 3.1), (-820, 410, 3.0), (-792, 410, 3.1), (-775, 405, 2.95),
          (-840, 440, 3.5), (-858, 443, 3.65), (-815, 441, 3.55), (-800, 437, 3.7), (-848, 466, 5.0), (-832, 458, 4.6), (-812, 460, 4.9), (-733, 260, 2.4), (-730, 210, 2.3), (-730, 172, 2.1), (-735, 148, 1.95), (-740, 134, 1.9)]
LAYBY = [(-882, 588), (-884, 560), (-880, 535), (-876, 518), (-871, 503), (-866, 491), (-858, 482), (-842, 474.5), (-820, 465), (-803, 457), (-794, 450), (-790, 446)]  # mép ngoài khoảnh đất ngang mặt đường
RAMP = {"p": [(-866, 495), (-863, 484), (-861.5, 470), (-860, 455), (-857, 443)], "y": [6.5, 6.35, 5.4, 4.3, 3.65], "w": 7.0}
LANE = {"p": [(-794, 452), (-788, 446), (-781, 438), (-773, 427), (-765, 416), (-760, 407), (-760.5, 399), (-767, 391.5), (-778, 389), (-790, 391)], "y": [6.45, 6.2, 5.6, 4.75, 3.95, 3.4, 3.1, 2.9, 2.85, 2.85], "w": 3.6}
TRACK = {"p": [(-742, 303), (-732, 286), (-727, 268), (-725, 250), (-726, 215), (-728.5, 185), (-732, 166), (-736, 156)], "w": 3.4}
COURT_YARD = [(-866, 449), (-857, 452), (-840, 456), (-822, 454.5), (-818, 447), (-818, 432), (-828, 430), (-845, 428), (-853, 430), (-865, 433)]
CAR_PARK = [(-853, 427), (-844, 429), (-826, 429), (-814, 423), (-800, 421), (-791, 413), (-787, 399), (-789, 386), (-795, 375), (-797, 361), (-803, 354), (-829, 355), (-846, 358), (-851, 375), (-854, 400)]
JETTY = [(-745.2, 133), (-745.4, 163), (-738, 166), (-726, 166), (-722, 158), (-724, 139), (-731, 130), (-741, 128.5)]

# ---------- khu nhà dân ----------
LANES = {"way/1110094222:0": 3.4, "way/1204947336:0": 2.8, "way/1204947337:0": 2.4, "way/896412770:0": 2.4, "way/458259700:0": 3.2, "way/458259701:0": 2.6}
NEW_LANES = {"tung-dinh/1": ([(-545.2, 217.0), (-545.3, 232.0), (-545.4, 251.0)], 1.7), "tung-dinh/2": ([(-522.6, 214.2), (-521.8, 228.0), (-520.6, 239.0), (-519.8, 247.0)], 1.7)}
LANE_GRADE = 0.13
KEEP_EAST = "way/458259695:0"
QBOX = (-657, 104, -462, 279)  # khung mặt đất mịn khu nhà dân
CLEARED = [(-618, 271), (-610, 281), (-592, 288), (-580, 300), (-566, 303), (-557, 316), (-556, 326), (-522, 326), (-519, 312), (-528, 299), (-526, 288), (-519, 275), (-507, 262), (-498, 250), (-508, 252),
           (-520, 263), (-530, 269), (-549, 269), (-562, 274), (-576, 278), (-592, 281)]


def arc(p):
    p = np.asarray(p, float)
    return np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]


def walk(p, gap):
    p = np.asarray(p, float)
    s = arc(p)
    t = np.linspace(0, s[-1], max(2, int(np.ceil(s[-1] / gap)) + 1))
    return np.c_[np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])], t


def tri(ha, hb, hc, hd, u, v):
    return np.where(u + v <= 1, ha + (hb - ha) * u + (hc - ha) * v, hd + (hc - hd) * (1 - u) + (hb - hd) * (1 - v))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ring_of(p, n=2):
    return [[round(float(a), n), round(float(b), n)] for a, b in p]


# =============================================================== lưới 5 m nới về phía tây

class Grid:
    def __init__(self):
        f = J("focus.json")
        self.nx0, self.nz, self.x_old, self.zt = f["nx"], f["nz"], f["x0"], f["zTop"]
        self.nx, self.x0 = self.nx0 + WEST, f["x0"] - WEST * 5
        old = np.fromfile(P_("ground_surface.f32"), "<f4").reshape(self.nz, self.nx0).astype(float)
        raw = np.fromfile(P_("focus_graded.f32"), "<f4").reshape(self.nz, self.nx0)
        t = J("manifest.json")["terrain"]
        dem = np.fromfile(P_(t["file"]), "<f4").reshape(t["height"], t["width"]).astype(float)
        sea = dem <= t["nodata"]
        self.gx, self.gz = np.meshgrid(self.x0 + np.arange(self.nx) * 5, self.zt - np.arange(self.nz) * 5)
        ci, cj = (self.gx - t["origin"][0]) / 30 - 0.5, (t["origin"][1] - self.gz) / 30 - 0.5
        # Ô biển lấy cao độ bờ gần nhất trước khi nội suy bậc ba, để mặt đất không lượn âm sát bờ.
        near = ndimage.distance_transform_edt(sea, return_distances=False, return_indices=True)
        fill = np.where(sea, np.minimum(np.maximum(dem[tuple(near)], 0), 1.0), np.maximum(dem, 0))
        self.dem = np.maximum(ndimage.map_coordinates(fill, [cj, ci], order=3), 0)
        wet = ndimage.map_coordinates(sea.astype(float), [cj, ci], order=1) > 0.5
        self.S = np.empty((self.nz, self.nx))
        self.S[:, WEST:] = old
        # Phần nới: DEM, chỗ ghép bù độ chênh với lưới cũ rồi tắt dần trong 30 m.
        gap = np.where(np.isnan(raw[:, 0]) | wet[:, WEST], 0, old[:, 0] - self.dem[:, WEST])
        fade = np.clip(1 - np.arange(WEST, 0, -1) / 6, 0, 1)
        self.S[:, :WEST] = np.maximum(self.dem[:, :WEST] + gap[:, None] * fade, 0)
        self.sea = np.empty((self.nz, self.nx), bool)
        self.sea[:, WEST:] = np.isnan(raw)
        self.sea[:, :WEST] = wet[:, :WEST]

    def at(self, a, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        return ndimage.map_coordinates(a, [((self.zt - z) / 5).ravel(), ((x - self.x0) / 5).ravel()], order=1, mode="nearest").reshape(x.shape)


class Patch:
    """Khung mặt đất 1,25 m trên lưới 5 m đã nới."""

    def __init__(self, g, bx):
        self.g = g
        self.i0, i1 = int(round((bx[0] - g.x0) / 5)), int(round((bx[2] - g.x0) / 5))
        self.j0, j1 = int(round((g.zt - bx[3]) / 5)), int(round((g.zt - bx[1]) / 5))
        self.ni, self.nj = i1 - self.i0, j1 - self.j0
        self.x0, self.zt = g.x0 + self.i0 * 5, g.zt - self.j0 * 5
        self.nx, self.nz = self.ni * SUB + 1, self.nj * SUB + 1
        self.X, self.Z = np.meshgrid(self.x0 + np.arange(self.nx) * STEP, self.zt - np.arange(self.nz) * STEP)
        self.cx, self.cz = np.meshgrid(self.x0 + (np.arange(self.ni) + 0.5) * 5, self.zt - (np.arange(self.nj) + 0.5) * 5)
        i, j = np.arange(self.nx) / SUB, np.arange(self.nz) / SUB
        self.a, self.b = np.minimum(i.astype(int), self.ni - 1), np.minimum(j.astype(int), self.nj - 1)
        self.u, self.v = np.meshgrid(i - self.a, j - self.b)
        self.A, self.B = np.meshgrid(self.a, self.b)

    def lift(self, c):
        """Nút 5 m -> nút mịn theo đúng hai tam giác của ô 5 m."""
        q = lambda dj, di: c[self.B + dj, self.A + di]
        return tri(q(0, 0), q(0, 1), q(1, 0), q(1, 1), self.u, self.v)

    def cut(self, a):
        return a[self.j0:self.j0 + self.nj + 1, self.i0:self.i0 + self.ni + 1]

    def inner(self, cells):
        n = np.zeros((self.nz, self.nx), int)
        big = np.kron(cells.astype(int), np.ones((SUB, SUB), int))
        for dj in (0, 1):
            for di in (0, 1):
                n[dj:self.nz - 1 + dj, di:self.nx - 1 + di] += big
        return n == 4

    def meta(self, **k):
        return {"x0": self.x0, "zTop": self.zt, "step": STEP, "nx": self.nx, "nz": self.nz, "sub": SUB, "i0": self.i0, "j0": self.j0, "ni": self.ni, "nj": self.nj, **k}


# =============================================================== đường

class Road:
    """Tim đường làm trơn, mét dọc đường, cao độ; phía biển = bên trái hướng đi."""

    def __init__(self, g, old):
        q = np.array(CENTRE, float)
        q[0] = old["points"][0]  # giữ đúng điểm nối với Phố Tùng Dinh
        w = np.ones(len(q)); w[0] = 50
        tck, _ = splprep(q.T, s=len(q) * 0.6, k=3, w=w)
        d = np.array(splev(np.linspace(0, 1, 4000), tck)).T
        d[0] = q[0]
        tail = [p for p in old["points"] if p[1] > 715 or p[0] > -800 and p[1] > 600]
        self.join = float(arc(d)[-1])
        line = np.vstack([d[::20], d[-1:], tail])
        self.p, self.s = walk(line, 1.0)
        prof = np.array(J("road_profiles.json")[ROAD], float)
        dd, k = cKDTree(prof[:, :2]).query(self.p)
        was = np.where(dd < 14, prof[k, 2], np.nan)
        s_old = np.where(self.s <= PROFILE[0][0])[0]
        ks, ky = [], []
        for i in s_old[::6]:
            ks.append(self.s[i]); ky.append(float(g.at(g.S, *self.p[i])))
        for s, y in PROFILE[1:]:
            ks.append(s); ky.append(y)
        far = self.s > self.join + 62
        for i in np.where(far)[0][::8]:
            ks.append(self.s[i]); ky.append(float(was[i]))
        self.y = ndimage.gaussian_filter1d(np.interp(self.s, ks, ky), 8.0, mode="nearest")
        self.y[:12] = np.interp(self.s[:12], [0, 11], [ky[0], self.y[11]])
        t = np.gradient(self.p, axis=0)
        self.t = t / np.hypot(*t.T)[:, None]
        self.n = np.c_[-self.t[:, 1], self.t[:, 0]]
        self.tree = cKDTree(self.p)

    def near(self, X, Z, reach):
        """Mỗi điểm: mét dọc đường, độ lệch có dấu (+ biển), cao độ mặt đường; ngoài `reach` là inf."""
        q = np.c_[np.ravel(X), np.ravel(Z)]
        d, k = self.tree.query(q, distance_upper_bound=reach)
        ok = np.isfinite(d)
        k = np.where(ok, k, 0)
        v = q - self.p[k]
        o = np.einsum("ij,ij->i", v, self.n[k])
        a = np.einsum("ij,ij->i", v, self.t[k])
        o = np.where(ok, np.copysign(np.maximum(d, 0), o), np.inf)
        s = np.where(ok, self.s[k] + np.clip(a, -0.5, 0.5), -1)
        y = np.interp(s, self.s, self.y)
        sh = np.shape(X)
        return s.reshape(sh), o.reshape(sh), y.reshape(sh)

    def off(self, s, o):
        """Điểm cách tim `o` mét (+ biển) ở mét `s`."""
        x = np.interp(s, self.s, self.p[:, 0]); z = np.interp(s, self.s, self.p[:, 1])
        nx = np.interp(s, self.s, self.n[:, 0]); nz = np.interp(s, self.s, self.n[:, 1])
        return x + nx * o, z + nz * o


def hold(H, e, y, kf, kc):
    """Kẹp mặt đất quanh một mặt phẳng: e = mét ngoài mép (<= 0 là trên mặt), kf dốc đắp, kc dốc đào."""
    e = np.maximum(e, 0)
    return np.minimum(np.maximum(H, y - kf * e), y + kc * e)


def line_level(ls, y, P):
    """Khoảng cách tới đường gấp khúc và cao độ nội suy dọc theo nó."""
    p = np.asarray(ls, float)
    q, t = walk(p, 0.5)
    yy = np.interp(t, arc(p), y)
    d, k = cKDTree(q).query(np.c_[shapely.get_x(P).ravel(), shapely.get_y(P).ravel()])
    return d.reshape(P.shape), yy[k].reshape(P.shape)


def field(X, Z):
    """Cao độ đất bằng sau bãi: nội suy trơn từ các điểm mốc LEVELS (trọng số nghịch đảo khoảng cách)."""
    num, den = np.zeros(X.shape), np.zeros(X.shape)
    for x, z, y in LEVELS:
        w = 1 / ((X - x) ** 2 + (Z - z) ** 2 + 60.0) ** 1.6
        num += w * y; den += w
    return num / den


def beach_ground(g, road):
    pt = Patch(g, (-1017, 96, -597, 762))
    X, Z = pt.X, pt.Z
    P = points(X, Z)
    B = pt.lift(pt.cut(g.S))
    HN = pt.lift(pt.cut(g.dem))
    soft = ndimage.gaussian_filter(HN, 3.0)
    quarter = smoothstep(-668, -650, X)
    H = soft * (1 - quarter) + B * quarter
    shore, coast = LineString(SHORE), unary_union([LineString(EAST), LineString(QUAY), LineString(SOUTH), LineString(HEAD)])
    water = Polygon(HEAD[:-1] + SHORE + EAST[1:] + QUAY[1:] + SOUTH[1:] + [(-731, 60), (-988, 60)]).buffer(0)
    wet = contains_xy(water, X, Z)
    d_shore, d_coast = distance(P, shore), distance(P, coast)
    sand, revet, plateau = Polygon(SAND).buffer(0), Polygon(REVET).buffer(0), Polygon(PLATEAU).buffer(0)
    flat = unary_union([sand, revet, plateau]).buffer(0.05)
    in_flat = contains_xy(flat, X, Z)
    d_flat = distance(P, flat)
    PL = field(X, Z)
    prof = np.interp(d_shore, [0, 8, 26, 45, 52, 75, 400], [SEA, 0.1, 0.78, 1.85, 2.15, 2.6, 9.0])

    # Chân núi: mũi đá dựng thẳng từ mép nước, sườn sau vườn dốc vừa.
    rng = np.random.default_rng(1403)
    rough = ndimage.gaussian_filter(rng.standard_normal(X.shape), 1.6); rough /= rough.std()
    broad = ndimage.gaussian_filter(rng.standard_normal(X.shape), 5.0); broad /= broad.std()
    west = X < -930
    head = distance(P, LineString(HEAD + [(-953, 290), (-948, 318), (-943, 332)]))
    foot = np.where(west, np.clip(-0.5 + (2.1 + 0.5 * broad) * head + 0.45 * rough * np.clip(head / 3, 0, 1), -0.6, None), np.inf)
    H = np.where(~wet & ~in_flat & west, np.minimum(H, foot), H)
    H = np.where(~wet & ~in_flat & west, np.maximum(H, np.minimum(1.3 * head - 0.5, 5.0 + broad)), H)
    south = (Z < 170) & (X > -760)
    dsouth = distance(P, LineString(SOUTH))
    H = np.where(~wet & ~in_flat & south, np.minimum(H, -0.5 + (2.0 + 0.4 * broad) * dsouth + 0.4 * rough), H)
    kc = np.where(Z < 345, 1.55, 1.05)
    H = np.where(in_flat, np.minimum(PL, prof), np.minimum(H, np.where(wet, H, np.minimum(PL, prof) + kc * d_flat + 0.12 * rough * np.clip(d_flat, 0, 2))))
    # Kè đá đổ phía đông.
    m = contains_xy(revet, X, Z)
    t = np.clip((X + 748.5) / 9.0, 0, 1)
    toe = np.where(Z > 229, np.minimum(prof, 2.2), np.interp(Z, [165, 200, 229], [-1.4, -1.0, -0.4]))
    H = np.where(m, toe * (1 - t) + 2.35 * t + 0.10 * rough * np.sin(np.pi * t), H)
    # Đáy biển hiển thị: thoải từ mép cát, sâu hơn sát bờ đá (ESTIMATED).
    deep = SEA - np.minimum(0.05 * d_shore + np.minimum(0.55 * d_coast, 1.0) * np.clip(d_shore / 22, 0, 1), 3.6)
    H = np.where(wet, deep, H)

    # ---- lối xuống, khoảnh đất cạnh đường, đường ----
    s, o, y = road.near(X, Z, 60.0)
    d, yy = line_level(LANE["p"], LANE["y"], P)
    H = np.where(wet, H, hold(H, d - LANE["w"] / 2 - 0.5, yy, 0.8, 0.8))
    d, yy = line_level(RAMP["p"], RAMP["y"], P)
    H = np.where(wet, H, hold(H, d - RAMP["w"] / 2 - 0.4, yy, 0.9, 1.6))
    keep_lane = distance(P, LineString(LANE["p"])) < LANE["w"] / 2 + 0.7
    keep_ramp = (d < RAMP["w"] / 2 + 0.6) & (Z < 486)
    lay = Polygon([tuple(p) for p in LAYBY] + [tuple(road.off(q, 0)) for q in np.arange(424, 592, 4.0)]).buffer(0)
    keep = keep_lane | keep_ramp
    lay_y = y - 0.012 * np.clip(o - 5, 0, 20)
    H = np.where((s > 380) & (s < 625) & ~keep & ~wet, hold(H, distance(P, lay), lay_y, 0.75, 1.2), H)
    # Kẹp quanh lòng đường: phía núi là vách đá xẻ, phía biển là kè đứng (đoạn WALL), taluy hoặc sườn đồi.
    hill = -o
    cut = np.interp(s, [0, 95, 125, 190, 215, 330, 440, 520, 580, 640], [0.5, 0.5, 1.4, 1.7, 2.3, 2.6, 2.6, 2.4, 1.8, 1.2])
    cut = np.clip(cut * (1 + 0.16 * broad), 0.4, None)
    kf_sea = np.interp(s, [0, 160, 200, 240, WALL[0], WALL[0] + 1, WALL[1], WALL[1] + 6, 640], [0.5, 0.7, 0.75, 0.85, 1.1, 30, 30, 1.0, 0.8])
    kc_sea = np.interp(s, [0, 85, 105, 190, 230], [0.5, 0.5, 1.5, 1.5, 0.8])
    lip = np.interp(s, [0, 150, 166, 430, 440], [8.6, 8.6, 7.7, 7.7, 8.6])
    face = np.where(hill > 8.2, 0.5 * rough * smoothstep(8.6, 11, hill), 0)
    R1 = hold(H, hill - 8.2, y, 0.8, cut) + np.where((hold(H, hill - 8.2, y, 0.8, cut) < H - 0.01) | (H < y + 60) & (hill > 9), 0, 0)
    R1 = np.where((hill > 8.6) & (H > y + cut * (hill - 8.2)), R1 + face, R1)
    R2 = hold(H, o - lip, y, kf_sea, kc_sea)
    R = np.where(o < 0, R1, R2)
    body = np.abs(o) < 7.6
    reach = np.where(s < 100, smoothstep(18, 9, np.abs(o)), smoothstep(58, 46, np.abs(o)))
    use = np.isfinite(o) & ~wet & ~((keep_lane | keep_ramp) & ~body)
    H = np.where(use, H + (R - H) * np.where(np.isfinite(o), reach, 0), H)

    # ---- viền khung: về đúng mặt đất cũ ----
    edge = np.minimum(np.minimum(X - pt.x0, X[0, -1] - X), np.minimum(pt.zt - Z, Z - Z[-1, 0]))
    w = smoothstep(0, 22, edge)
    old_land = pt.lift(pt.cut(g.sea).astype(float)) < 0.01
    on = np.isfinite(o) & (np.abs(o) < 9)
    H = np.where(~wet & old_land & ~on, B + (H - B) * w, H)

    # ---- ô 5 m chia nhỏ ----
    C = points(pt.cx, pt.cz)
    cs, co, _ = road.near(pt.cx, pt.cz, 60.0)
    need = distance(C, unary_union([plateau, lay, LineString(LANE["p"]).buffer(3)])) < 8
    need |= distance(C, sand) < 6
    need |= (cs > 88) & (cs < 625) & (co > -30) & (co < 12)
    need |= (distance(C, LineString(HEAD[3:] + [(-951, 303), (-944, 331)])) < 13) | (distance(C, LineString(SOUTH[:3])) < 9)
    need &= ~(contains_xy(water, pt.cx, pt.cz) & (distance(C, unary_union([shore, coast])) > 9))
    need &= pt.cx < -652
    cells = ndimage.binary_closing(np.pad(need, 3), iterations=2)[3:-3, 3:-3]
    cells = ndimage.binary_opening(cells, iterations=1) | need & (ndimage.uniform_filter(need.astype(float), 3) > 0.4)
    cells[[0, -1]] = False; cells[:, [0, -1]] = False
    cells &= pt.cx < -652
    inner = pt.inner(cells)
    coarse = H[::SUB, ::SUB].copy()
    H = np.where(inner, H, pt.lift(coarse))

    # ---- mặt nạ ----
    gz, gx = np.gradient(H, STEP)
    slope = np.hypot(gx, gz)
    sandy = (contains_xy(sand, X, Z) | wet & (d_shore < 60)).astype(float)
    sandy = ndimage.gaussian_filter(sandy, 0.8)
    # Sau bãi: đất cát lẫn cỏ thành mảng (ảnh nhìn từ trên cao), gần cát nhiều cát hơn; góc đông (cạnh thuyền cũ) là cỏ.
    patchy = 0.62 * np.exp(-distance(P, sand) / 16.0) + 0.30 * np.clip(broad, -1, 2) * 0.5 + 0.10 * np.clip(rough, -1, 1) + 0.22 * smoothstep(-845, -870, X)
    patchy = patchy * (1 - 0.75 * smoothstep(-772, -758, X))
    sandy = np.where(contains_xy(plateau, X, Z) & (Z > 300), np.maximum(sandy, np.clip(patchy, 0, 0.85)), sandy)
    rock = np.zeros(X.shape)
    cliff = (hill > 8.2) & (hill < 45) & (s > 96) & (s < 640)
    rock = np.where(cliff, np.clip((slope - 1.05) / 0.55, 0, 1), rock)
    # Phần trên vách xẻ có mảng cây bám (Esri, ảnh 12/2026); dưới chân đá trơ.
    grown = smoothstep(13, 24, H - np.interp(s, road.s, road.y) + 6 * np.clip(broad, -1, 1) + 2 * np.clip(rough, -1, 1))
    rock = np.where(cliff, rock * (1 - 0.8 * grown), rock)
    ledge = np.clip(1 - (H - 3.0 - 1.4 * broad) / 2.0, 0, 1) * (slope > 0.5)
    rock = np.where(~wet & ~in_flat & (west & (head < 9) | south & (dsouth < 8)), np.maximum(rock, ledge), rock)
    rock = np.where(wet & (d_coast < 5) & (d_shore > 6), 1.0, rock)
    rock = np.where(m, 0.85, rock)
    rock = np.maximum(rock, np.where(~in_flat & (d_flat < 14) & (slope > 1.3), 0.8, 0))
    # Bờ tây: cây phủ xuống sát cát và mép nước (ảnh từ trên cao, Esri), đá chỉ hở một dải thấp.
    shade = (X < -925) & (Z < 365) & ~wet
    rock = np.where(shade, rock * smoothstep(3.4, 1.9, H + 0.8 * np.clip(broad, -1, 1)) * np.where(Z > 285, 0.55, 1.0), rock)
    rock[inner & (np.abs(o) < 8.0)] = 0
    lane_area = unary_union([LineString(k["p"]).buffer(k["w"] / 2 + 0.8) for k in (LANE, RAMP, TRACK)])
    bare = unary_union([sand, revet, plateau.buffer(1.0), lay.buffer(1.0), lane_area])
    clear = contains_xy(bare, X, Z) | (np.abs(o) < 10.5) & (s < 1e9) | wet
    M = np.stack([(np.clip(rock, 0, 1) * 255), np.clip(sandy, 0, 1) * 255, clear * 255], -1).astype("u1")
    return pt, H, M, cells, coarse, lay


# =============================================================== khu nhà dân

def quarter_houses(roads, layers, LM):
    H = []
    o, n, tag = None, 0, ""
    for line in open(os.path.join(HERE, "tung_thu_trace.txt"), encoding="utf-8"):
        v = line.split("#")[0].split()
        if not v:
            continue
        if v[0][0] == "@":
            tag, o, n = v[0][1:], (float(v[1]), float(v[2]), float(v[3])), 0
            continue
        p = [np.array((o[0] + float(v[i]) / o[2], o[1] - float(v[i + 1]) / o[2])) for i in (0, 2, 4)]
        u = (p[1] - p[0]) / np.linalg.norm(p[1] - p[0])
        m = np.array((-u[1], u[0]))
        k = (p[2] - p[0]) @ m
        H.append(tdp3.House(f"{tag}{n}", [p[0], p[1], p[1] + m * k, p[0] + m * k], int(v[6]), v[7]))
        n += 1
    traced = len(H)
    lanes = [(r["id"], LineString(r["p"]), float(np.max(r["h"])) + (1.6 if r["kind"] == "main" else 0.0)) for r in roads]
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
    for h in H:
        ok = True
        for _ in range(8):
            hit = next((x for _, ls, w in lanes for x in [h.poly().intersection(ls.buffer(w + tdp3.GAP_LANE))] if x.area > 0.01), None)
            if hit is None:
                break
            ok = trim(h, hit, 0.0)
            if not ok:
                break
        if ok and h.area() > 9:
            alive.append(h)
        else:
            report["bỏ"].append(h.tag)
    H = alive
    for _ in range(14):
        T, n, dead = STRtree([h.poly() for h in H]), 0, set()
        polys = [h.poly() for h in H]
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
    H = [h for h in H if h.area() >= 9]
    polys = [h.poly() for h in H]
    area = unary_union(polys)
    # Nhà dữ liệu cũ trong vùng vẽ lại được thay; nhà ngoài vùng giữ, mái vẽ tay chạm vào thì xén.
    zone = area.buffer(9).buffer(-7).union(Polygon(CLEARED))
    gone, around = [], []
    hidden = set(J("hidden_buildings.json")["ids"]) | set(LM.get("replaces", []))
    for b in layers["buildings"] + J("imagery_buildings.json")["buildings"]:
        p = Polygon(b["polygons"][0][0]).buffer(0)
        if p.is_empty or p.distance(area) > 12:
            continue
        if p.intersection(zone).area > 0.12 * p.area or zone.contains(p.centroid):
            gone.append(b["id"])
        elif b["id"] not in hidden:
            around.append(p)
    # Mái vẽ tay nằm trên khoảnh hồ, nhà cũ còn giữ: bỏ căn chồng.
    keep = [h for h in H if not any(h.poly().intersection(p).area > 0.3 for p in around)]
    report["bỏ"] += [h.tag for h in H if h not in keep]
    H = keep
    polys = [h.poly() for h in H]
    T = STRtree(polys)
    over = sum(1 for i, p in enumerate(polys) for j in T.query(p) if j > i and p.intersection(polys[j]).area > 0.001)
    touch = sum(1 for p in polys for _, ls, w in lanes if ls.buffer(w + 0.2).intersects(p))
    colors = roof_colours(H)
    out = [{"id": "tung-dinh/" + h.tag, "ring": ring_of(h.ring()), "floors": h.floors, "roof": h.roof, "color": colors.get(h.tag)} for h in H]
    tdp3.faces(out, [(k, ls, w - (1.6 if r["kind"] == "main" else 0)) for (k, ls, w), r in zip(lanes, roads)], around)
    print(f"khu nhà dân: {len(out)} nhà (vẽ {traced}), thay {len(gone)} nhà dữ liệu, giữ {len(around)} nhà cạnh; xén {report['xén']} lần, bỏ {report['bỏ']}; còn chồng {over}, chạm đường {touch}")
    return out, gone, [ring_of(p.exterior.coords[:-1]) for p in around]


def roof_colours(H):
    """Màu mái đo trên ảnh vệ tinh, lưu ở tung_thu_roofs.json (tools không cần mạng khi chạy lại)."""
    f = os.path.join(HERE, "tung_thu_roofs.json")
    return json.load(open(f)) if os.path.exists(f) else {}


def quarter_ground(g, G, roads, houses, around):
    """Mặt đất mịn quanh nhà và ngõ: dùng nguyên tdp3.refine với thư mục tạm."""
    tmp = tempfile.mkdtemp()
    old = tdp3.D, tdp3.BOX
    try:
        lanes = {r["id"]: ring_of(r["p"]) + [float(np.median(r["h"]))] for r in roads if r["kind"] != "main"}
        json.dump({"status": __doc__.split("\n\n")[2].strip(), "houses": houses, "around": around, "lanes": lanes}, open(os.path.join(tmp, "tdp3.json"), "w"), ensure_ascii=False)
        tdp3.D, tdp3.BOX = tmp, QBOX
        F = {"step": 5, "x0": g.x0, "zTop": g.zt}
        G2 = tdp3.refine(F, G, roads, {"sites": [], "rings": []})
        meta = json.load(open(os.path.join(tmp, "tdp3_ground.json")))
        for a, b in (("tdp3_fine.f32", "tung_dinh_fine.f32"), ("tdp3_fine.u8", "tung_dinh_fine.u8"), ("tdp3_cells.u8", "tung_dinh_cells.u8")):
            shutil.copyfile(os.path.join(tmp, a), P_(b))
    finally:
        tdp3.D, tdp3.BOX = old
        shutil.rmtree(tmp)
    return G2, meta


def lane_list(g, G, road, layers):
    """Các ngõ và phố quanh ngã ba, có tim, nửa bề rộng, cao độ, đúng dạng tdp3.refine cần."""
    by = {r["id"]: r for r in layers["roads"]}
    out = []

    def add(i, pts, w, kind, y=None, sidewalk=0.0):
        p, _ = walk(pts, 2.5)
        if y is None:
            y = ndimage.gaussian_filter1d(g.at(G, *p.T), 2.0, mode="nearest")
        for q in out:  # nối đúng cao độ đường đã có ở điểm gặp
            t = cKDTree(q["p"])
            for e in (0, -1):
                d, k = t.query(p[e])
                if d < 3.0:
                    fade = np.exp(-np.abs(np.arange(len(p)) - (0 if e == 0 else len(p) - 1)) / 3.0)
                    y = y + (q["y"][k] - y[e]) * fade
        if i in NEW_LANES:  # ngõ lên dốc: DEM 30 m dốc hơn thật, giữ tối đa LANE_GRADE từ đầu phía phố
            y = np.array(y, float)
            for k, ds in enumerate(np.diff(arc(p))):
                y[k + 1] = min(y[k + 1], y[k] + LANE_GRADE * ds)
        out.append({"id": i, "p": p, "h": np.full(len(p), w / 2), "y": np.asarray(y, float), "ds": float(arc(p)[-1] / (len(p) - 1)), "kind": kind, "sidewalk": sidewalk, "highway": "service", "points": pts, "width": w})

    n = int(np.searchsorted(road.s, 130))
    p, s = walk(road.p[:n], 2.5)
    out.append({"id": ROAD, "p": p, "h": np.full(len(p), WIDTH / 2), "y": np.interp(s, road.s, road.y), "ds": 2.5, "kind": "main", "sidewalk": 2.0, "highway": "secondary", "points": road.p[:n], "width": WIDTH})
    for i in ("way/1204947335:0", "way/1182833336:0", "way/160415583:0"):
        pts = [q for q in by[i]["points"] if q[0] < -440]
        add(i, pts, by[i]["width"], "main", sidewalk=2.0)
    add(KEEP_EAST, [q for q in by[KEEP_EAST]["points"] if q[0] < -436], 4.0, "street")
    # Ngõ dọc đầu bắc nối đúng vào ngõ chính vẽ theo OSM.
    for i, w in LANES.items():
        add(i, by[i]["points"], w, "street")
    for i, (pts, w) in NEW_LANES.items():
        add(i, pts, w, "street")
    return out


# =============================================================== ảnh mặt đường

def paint(roads_new, areas, road, layers, houses):
    """Tô lại roads.png, sidewalks.png quanh các đường đã vẽ lại; cùng cách mã với bake-roads.mjs. Điểm ảnh xa hơn 9 m giữ nguyên."""
    meta = J("roads_tex.json")
    R, W0, N0 = meta["range"], meta["west"], meta["north"]
    im, sw = np.array(Image.open(P_("roads.png"))), np.array(Image.open(P_("sidewalks.png")))
    c0, c1, r0, r1 = 0, int(-455 - W0), int(N0 - 765), int(N0 - 96)
    X, Z = np.meshgrid(W0 + np.arange(c0, c1) + 0.5, N0 - np.arange(r0, r1) - 0.5)
    P = points(X, Z)
    changed = {r["id"] for r in roads_new} | {ROAD}
    by = {r["id"]: r for r in layers["roads"]}
    old_lines = [LineString(by[i]["points"]) for i in changed if i in by]
    new_lines = [LineString(r["points"]) for r in roads_new]
    touch = distance(P, unary_union(old_lines + new_lines)) < 15.5
    for a in areas:
        touch |= distance(P, a["poly"]) < 5.5
    items = []
    for r in layers["roads"]:
        if r["id"] in changed or len(r["points"]) < 2 or not LineString(r["points"]).intersects(box(W0, 90, -440, 770)):
            continue
        items.append(r)
    items += roads_new
    MAIN = {"primary", "secondary", "tertiary", "primary_link", "secondary_link", "tertiary_link"}
    dist, veh, cls = np.full(X.shape, float(R)), np.full(X.shape, float(R)), np.ones(X.shape, int)
    rank, cent, phase, two, swe = np.full(X.shape, -1), np.full(X.shape, 2.0), np.zeros(X.shape), np.zeros(X.shape, bool), np.full(X.shape, float(R))
    best = np.full(X.shape, np.inf)
    RANK = [5, 4, 1, 3, 2, 0, 4, 3]
    ends = []
    for r in items:
        c = 5 if r["highway"] == "steps" else 3 if r.get("surface") in ("dirt", "gravel", "unpaved", "ground") else 0 if r["highway"] in MAIN else 2 if r["kind"] == "path" else 7 if r.get("lane") else 1
        q, t = walk(tdp3.smooth([tuple(p) for p in r["points"]], set()) if r["id"] not in changed else r["points"], 0.5)
        half = np.full(len(q), float(r["width"]) / 2)
        if r["id"] == NEW_ROAD:  # ở ngã ba nối vào hai nhánh rộng 7–8 m: nới dần trong 25 m
            half = np.interp(t, [0, 25], [4.3, WIDTH / 2])
        d, k = cKDTree(q).query(np.c_[X.ravel(), Z.ravel()], distance_upper_bound=half.max() + R + 3)
        ok = np.isfinite(d).reshape(X.shape)
        k = np.where(np.isfinite(d), k, 0)
        dc = np.where(ok, d.reshape(X.shape), 99.0)
        dd = dc - half[k].reshape(X.shape)
        dist = np.minimum(dist, dd)
        if r["kind"] != "path" and c != 5:
            veh = np.minimum(veh, dd)
            ends += [tuple(r["points"][0]) + (float(r["width"]),), tuple(r["points"][-1]) + (float(r["width"]),)]
        m = (dd < 0.5) & (RANK[c] > rank)
        rank[m], cls[m] = RANK[c], c
        if r["highway"] in MAIN or r["highway"] in ("residential", "unclassified", "living_street"):
            w = 2.0 if r["highway"] in MAIN else 1.5
            e = dd - w
            if r["id"] == NEW_ROAD:
                e = np.where(t[k].reshape(X.shape) > 126, float(R), e)
            swe = np.minimum(swe, e)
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
        dd = np.where(contains_xy(a["poly"], X, Z), -distance(P, a["poly"].exterior), distance(P, a["poly"]))
        m = (dd < 0.5) & (RANK[a["cls"]] > rank)
        rank[m], cls[m] = RANK[a["cls"]], a["cls"]
        dist, veh = np.minimum(dist, dd), np.minimum(veh, dd)
    blur = lambda f: ndimage.uniform_filter(ndimage.uniform_filter(f, 3), 3)
    dist, veh = blur(np.minimum(dist, R)), blur(np.minimum(veh, R))
    house = np.zeros(X.shape, bool)
    near = np.zeros(X.shape, bool)
    for h in houses:
        p = Polygon(h)
        house |= contains_xy(p, X, Z)
    near = ndimage.distance_transform_edt(~house) < 60
    side = np.where(near & ~house, np.maximum(-dist, swe), float(R))
    side = ndimage.uniform_filter(side, 3)
    mark = np.ones(X.shape)
    seen = {}
    for x, z, w in ends:
        seen.setdefault((round(x * 2), round(z * 2)), []).append((x, z, w))
    for lst in seen.values():
        x, z, w = lst[0][0], lst[0][1], max(q[2] for q in lst)
        others = sum(LineString(r["points"]).distance(Point(x, z)) < float(r["width"]) / 2 + 0.5 for r in items if r["kind"] != "path")
        if others >= 2:
            r_ = w / 2 + 4.5
            mark = np.minimum(mark, np.clip((np.hypot(X - x, Z - z) - r_) / 3, 0, 1))
    byte = lambda v: np.clip(np.round(v * 255), 0, 255).astype("u1")
    a, b = im[r0:r1, c0:c1], sw[r0:r1, c0:c1]
    for win, val in ((a, [byte(0.5 + dist / (2 * R)), byte(0.5 + cent / 4), byte(phase), (cls * 32 + np.where(two, 26, 10)).astype("u1")]), (b, [byte(0.5 + side / (2 * R)), byte(mark), byte(0.5 + veh / (2 * R))])):
        for ch, v in enumerate(val):
            win[..., ch][touch] = v[touch]
    Image.fromarray(im).save(P_("roads.png"))
    Image.fromarray(sw).save(P_("sidewalks.png"))
    print("tô lại", int(touch.sum()), "điểm ảnh mặt đường")


# =============================================================== chính

def main():
    layers, LM = J("focus_layers.json"), J("landmarks.json")
    old = next(r for r in layers["roads"] if r["id"] == ROAD)
    g = Grid()
    road = Road(g, old)
    pt, H, M, cells, coarse, lay = beach_ground(g, road)
    G = g.S.copy()
    nodes = np.s_[pt.j0:pt.j0 + pt.nj + 1, pt.i0:pt.i0 + pt.ni + 1]
    G[nodes] = coarse
    # Đoạn phố nằm ngoài vùng mịn (đầu khu nhà dân): nút 5 m sát vỉa hè không được cao hơn mặt đường, nếu không đất trồi lên vỉa hè.
    gx_, gz_ = pt.X[::SUB, ::SUB], pt.Z[::SUB, ::SUB]
    rs, ro, ry = road.near(gx_, gz_, 30.0)
    low = ~pt.inner(cells)[::SUB, ::SUB] & (np.abs(ro) < 13.5) & (rs > 30) & (rs < 640)
    print("nút hạ ngang vỉa hè:", int((low & (coarse > ry - 0.02)).sum()))
    coarse = np.where(low, np.minimum(coarse, ry - 0.02), coarse)
    H = np.where(pt.inner(cells), H, pt.lift(coarse))
    G[nodes] = coarse
    wetland = coarse < -0.2

    lanes = lane_list(g, G, road, layers)
    houses, gone, around = quarter_houses(lanes, layers, LM)
    G2, qm = quarter_ground(g, G, lanes, houses, around)
    # Khung nhà dân có thể nắn các nút 5 m ở mép chung: lưới mịn của bãi theo đúng các nút đó.
    now = G2[nodes]
    moved = np.abs(now - coarse) > 1e-3
    inner = pt.inner(cells)
    fixed = inner[::SUB, ::SUB]
    print("nút 5 m của mảnh bãi bị khu nhà dân nắn lại:", int(moved.sum()), "| trong vùng mịn:", int((moved & fixed).sum()))
    now[fixed] = coarse[fixed]
    G2[nodes] = now
    H = np.where(inner, H, pt.lift(now))
    coarse = now

    # Lưới đất hạ dưới lòng đường (nút 5 m): khung chung của hai mảnh.
    bx = Patch(g, (-1017, 96, -462, 762))
    cx, cz = bx.X[::SUB, ::SUB], bx.Z[::SUB, ::SUB]
    CP = points(cx, cz)
    changed = {r["id"] for r in lanes}
    sink = np.zeros(cx.shape, bool)
    full = [(road.p, WIDTH / 2 + 2.0)] + [(r["p"], float(np.max(r["h"])) + r["sidewalk"]) for r in lanes if r["id"] != ROAD]
    for r in layers["roads"]:
        if r["id"] not in changed and r["kind"] != "path" and len(r["points"]) > 1:
            full.append((np.array(r["points"]), r["width"] / 2 + 1.5))
    for p, w in full:
        sink |= distance(CP, LineString(p)) < w + 1.0
    # Nút không đổi cao độ giữ nguyên độ hạ của lần nướng đường trước.
    was = np.fromfile(P_("focus_graded.f32"), "<f4").reshape(g.nz, g.nx0)
    was = np.c_[np.full((g.nz, WEST), np.nan), was]
    cutb = lambda a: a[bx.j0:bx.j0 + bx.nj + 1, bx.i0:bx.i0 + bx.ni + 1]
    same = (np.abs(cutb(G2) - cutb(g.S)) < 1e-3) & ~np.isnan(cutb(was))
    sink = np.where(same, cutb(g.S) - cutb(was) > 0.05, sink)
    sea5 = np.zeros(cx.shape, bool)
    sea5[:, :pt.ni + 1] = wetland
    sink &= ~sea5
    final = G2[bx.j0:bx.j0 + bx.nj + 1, bx.i0:bx.i0 + bx.ni + 1]

    # Hồ sơ cao độ các đường vẽ lại.
    q, t = walk(road.p, 2.5)
    y = np.interp(t, road.s, road.y)
    roads_new = [{"id": NEW_ROAD, "name": old["name"], "highway": "tertiary_link", "surface": "asphalt", "width": WIDTH, "widthSource": "đo trên ảnh Esri 08/01/2026", "sidewalks": True, "kind": "coast", "twoWay": True, "level": True,
                  "points": ring_of(road.p[::4].tolist() + [road.p[-1].tolist()]), "profile": [[round(float(a), 2), round(float(b), 2), round(float(c), 3)] for (a, b), c in zip(q, y)]}]
    for r in lanes:
        if r["kind"] == "main":
            continue
        pts = r["points"] if r["id"] != KEEP_EAST else next(k for k in layers["roads"] if k["id"] == KEEP_EAST)["points"]
        w = r["width"]
        if r["id"] == KEEP_EAST:
            continue
        roads_new.append({"id": r["id"], "name": None, "highway": "service", "surface": "concrete", "width": w, "widthSource": "ESTIMATED: đọc khoảng hở giữa nhà trên ảnh Esri", "sidewalks": False, "kind": "street", "lane": True, "twoWay": False,
                          "points": ring_of(pts), "profile": [[round(float(a), 2), round(float(b), 2), round(float(c), 3)] for (a, b), c in zip(r["p"], r["y"])]})
    # Bê tông (khoảnh cạnh đường, dốc, sân) vẽ thành lưới phủ riêng trong scripts/tung_thu.gd: mép sắc, không răng cưa chỗ giáp mặt nhựa.
    apron = lay.difference(LineString(road.p).buffer(5.0)).buffer(0)
    concrete = unary_union([max(getattr(apron, "geoms", [apron]), key=lambda p: p.area), LineString(RAMP["p"]).buffer(RAMP["w"] / 2, cap_style=2), Polygon(COURT_YARD)]).buffer(0.6).buffer(-2.6).buffer(2.0).simplify(0.05)
    concrete = concrete if concrete.geom_type == "Polygon" else max(concrete.geoms, key=lambda p: p.area)
    print("mảng bê tông:", round(concrete.area), "m2, lỗ", len(concrete.interiors))
    areas = [{"poly": Polygon(CAR_PARK), "cls": 3}, {"poly": LineString(LANE["p"]).buffer(LANE["w"] / 2, cap_style=2), "cls": 3}, {"poly": LineString(TRACK["p"]).buffer(TRACK["w"] / 2), "cls": 3}]
    areas = [{"poly": max(getattr(a["poly"], "geoms", [a["poly"]]), key=lambda p: p.area), "cls": a["cls"]} for a in areas]
    dead = set(gone) | set(J("hidden_buildings.json")["ids"]) | set(LM["replaces"])
    rings = [h["ring"] for h in houses] + [b["polygons"][0][0] for b in layers["buildings"] if b["id"] not in dead and len(b["polygons"][0][0]) > 3 and -900 < b["polygons"][0][0][0][0] < -380 and 40 < b["polygons"][0][0][0][1] < 800]
    paint(roads_new, areas, road, layers, rings)

    # ---- ghi ----
    H.astype("<f4").tofile(P_("tung_thu_fine.f32"))
    M.tofile(P_("tung_thu_fine.u8"))
    cells.astype("u1").tofile(P_("tung_thu_cells.u8"))
    west = np.where(g.sea[:, :WEST], np.nan, G2[:, :WEST])
    west.astype("<f4").tofile(P_("tung_thu_west.f32"))
    qm["place"] = {"id": "khu-tung-dinh", "name": "Khu dân cư đầu Phố Tùng Thu", "game": [-604.5, 212.0], "look": [-590.0, 221.0]}
    json.dump(qm, open(P_("tung_dinh_ground.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    final.astype("<f4").tofile(P_("tung_thu_nodes.f32"))
    np.where(sea5, 2, sink).astype("u1").tofile(P_("tung_thu_nodes.u8"))
    meta = pt.meta(note=__doc__.split("\n\n")[2].strip(), west=WEST, nodes={"i0": bx.i0, "j0": bx.j0, "ni": bx.ni, "nj": bx.nj}, roads=roads_new, replaced=[ROAD] + [r["id"] for r in roads_new[1:] if r["id"].startswith("way/")], replaces=gone,
                   width=WIDTH, walkS=WALK, wallS=WALL,                    frames=[[round(float(v), 3) for v in (np.interp(s, road.s, road.p[:, 0]), np.interp(s, road.s, road.p[:, 1]), np.interp(s, road.s, road.y), np.interp(s, road.s, road.n[:, 0]), np.interp(s, road.s, road.n[:, 1]))] for s in np.arange(0, road.s[-1], 2.5)],
                   head=HEAD, south=SOUTH, ridge=RIDGE, shore=SHORE, sand=SAND, revet=REVET, plateau=PLATEAU, quay=QUAY, jetty=JETTY, concrete=ring_of(concrete.exterior.coords[:-1]), ramp=RAMP, lane=LANE, track=TRACK, yard=COURT_YARD, carPark=CAR_PARK, cleared=CLEARED,
                   place={"game": [-818.0, 334.0], "look": [-846.0, 270.0]})
    json.dump(meta, open(P_("tung_thu_ground.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    gz, gx = np.gradient(H, STEP)
    print("bãi: ô mịn", int(cells.sum()), "/", cells.size, "| cao", round(float(H.min()), 1), round(float(H.max()), 1), "| dốc đường tối đa %.1f %%" % (np.abs(np.diff(road.y)).max() * 100))
    for r in roads_new[1:]:
        p = np.array(r["profile"])
        print("  ", r["id"], "rộng", r["width"], "cao %.1f..%.1f dốc %.0f %%" % (p[:, 2].min(), p[:, 2].max(), (np.abs(np.diff(p[:, 2])) / np.maximum(np.hypot(*np.diff(p[:, :2], axis=0).T), 0.1)).max() * 100))


if __name__ == "__main__":
    main()
