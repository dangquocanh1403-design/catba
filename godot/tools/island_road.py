#!/usr/bin/env python3
"""Đường xuyên đảo Cát Bà (Đường Hùng Sơn), hai nhánh:
A: ngã ba Áng Sỏi (đường ven biển) -> đèo -> làng Trân Châu -> Hang Quân Y -> cổng Vườn quốc gia; B: cổng Vườn quốc gia -> Hiền Hào (đường ven biển).

Chạy ở thư mục gốc dự án: python3 godot/tools/island_road.py [thư mục ảnh Esri]
Thứ tự: chạy SAU national_park.py và coast_road.py (đọc mép mảnh vườn, nền đường ven biển) và sửa nhẹ dữ liệu của hai bên ở chỗ nối; chạy lại bao nhiêu lần cũng được.
Ghi: data/island_road.json, island_cells.i16, island_ground.f32, island_mask.u8, island_items_a.f32, island_items_b.f32, island_trees.f32, island_buildings.json.

Tim đường: data/island_line.json (OSM, dời theo mặt nhựa trên ảnh Esri z18 2026-01). Bề rộng mặt nhựa: đo trên ảnh đó.
Kiểu đường: ảnh chụp trên Google Maps và báo 2022-2025 (đèo: gờ bê tông sơn đỏ trắng, bồn trắng chân vách; đoạn rừng: cọc tiêu hai bên, cột điện bê tông).
Hang Quân Y: đường mòn, bậc, chỗ cửa hang theo OSM (way 454322289, 454322290, 454322799, 160415587, 1461311678); sân bê tông và mái che khoanh trên Esri z18;
cầu thang trên cột thép, tường chắn và miệng hang theo ảnh khách chụp. Cao độ sân hang, số bậc: ESTIMATED.
ESTIMATED: mọi cao độ (DEM 30 m làm mịn, dốc dọc tối đa 10 %), taluy, vách, chỗ đặt rào, bồn, cọc, cột, cây, số tầng nhà không có trong OSM.
"""
import json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d, distance_transform_edt, gaussian_filter, median_filter
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree
from shapely.strtree import STRtree
import shapely
from shapely.geometry import Polygon, LineString, Point
from shapely.ops import unary_union, substring

ROOT = os.getcwd()
WEB = os.environ.get('WEB_DATA', os.path.join(ROOT, 'public'))
OUT = os.path.join(ROOT, 'godot', 'data')
SUB = 8
STEP = 4.0
HALF = 2.9            # nửa mặt nhựa chỗ hẹp nhất; chỗ rộng hơn cộng thêm `wide`
PLAT = 3.3            # m từ mép nhựa: nền phẳng
RNG = np.random.default_rng(483)

man = json.load(open(f'{OUT}/manifest.json'))
T = man['terrain']
DEM = np.maximum(np.fromfile(f'{OUT}/elevation.f32', '<f4').reshape(T['height'], T['width']), 0).astype(float)
W0, N0 = T['origin']
FG = json.load(open(f'{OUT}/focus.json'))
FX, FZ = FG['x0'], FG['zTop']


def tri_mix(a, b, c, d, u, v):
    """Nội suy đúng hai tam giác của một ô lưới (terrain.gd)."""
    return np.where(u + v <= 1, a + (b - a) * u + (c - a) * v, d + (c - d) * (1 - u) + (b - d) * (1 - v))


# ---------- mặt đất đang có: lưới 30 m, ô mịn của đường ven biển, mảnh Vườn quốc gia ----------
cc = np.fromfile(f'{OUT}/coast_cells.i16', '<i2').reshape(-1, 2)
CG = np.fromfile(f'{OUT}/coast_ground.f32', '<f4').reshape(-1, SUB + 1, SUB + 1)
CM = np.fromfile(f'{OUT}/coast_mask.u8', np.uint8).reshape(-1, SUB + 1, SUB + 1, 6)
cat = np.full((T['height'], T['width']), -1, int); cat[cc[:, 1], cc[:, 0]] = np.arange(len(cc))
park = json.load(open(f'{OUT}/national_park.json'))
PG = np.fromfile(f'{OUT}/national_park.f32', '<f4').reshape(park['nz'], park['nx']).astype(float)
PX0, PX1 = park['x0'], park['x0'] + (park['nx'] - 1) * park['step']
PZ1, PZ0 = park['zTop'], park['zTop'] - (park['nz'] - 1) * park['step']


def cell_of(x, z):
    fi = (np.asarray(x, float) - W0) / 30 - 0.5; fj = (N0 - np.asarray(z, float)) / 30 - 0.5
    i = np.clip(np.floor(fi + 1e-6).astype(int), 0, T['width'] - 2); j = np.clip(np.floor(fj + 1e-6).astype(int), 0, T['height'] - 2)
    return i, j, np.clip(fi - i, 0, 1), np.clip(fj - j, 0, 1)


def coarse_at(x, z):
    i, j, u, v = cell_of(x, z)
    return tri_mix(DEM[j, i], DEM[j, i + 1], DEM[j + 1, i], DEM[j + 1, i + 1], u, v)


def base_at(x, z, field=None):
    """Mặt đất trước khi làm đường xuyên đảo. field: kênh của coast_mask thay cho cao độ."""
    i, j, u, v = cell_of(x, z)
    k = cat[j, i]
    a = np.minimum((u * SUB).astype(int), SUB - 1); b = np.minimum((v * SUB).astype(int), SUB - 1)
    G = CG if field is None else CM[..., field].astype(float)
    kk = np.maximum(k, 0)
    fine = tri_mix(G[kk, b, a], G[kk, b, a + 1], G[kk, b + 1, a], G[kk, b + 1, a + 1], u * SUB - a, v * SUB - b)
    if field is not None:
        return np.where(k >= 0, fine, 0)
    return np.where(k >= 0, fine, coarse_at(x, z))


def park_at(x, z):
    fi = np.clip((np.asarray(x, float) - PX0) / park['step'], 0, park['nx'] - 1); fj = np.clip((PZ1 - np.asarray(z, float)) / park['step'], 0, park['nz'] - 1)
    i = np.minimum(np.floor(fi + 1e-6).astype(int), park['nx'] - 2); j = np.minimum(np.floor(fj + 1e-6).astype(int), park['nz'] - 2)
    return tri_mix(PG[j, i], PG[j, i + 1], PG[j + 1, i], PG[j + 1, i + 1], np.clip(fi - i, 0, 1), np.clip(fj - j, 0, 1))


def arclen(p):
    return np.r_[0, np.cumsum(np.hypot(*np.diff(np.asarray(p, float)[:, :2], axis=0).T))]


def resample(p, step, sigma=0.0):
    p = np.asarray(p, float)
    p = p[np.r_[True, np.hypot(*np.diff(p, axis=0).T) > 0.05]]
    d = arclen(p); n = max(2, int(round(d[-1] / step)) + 1); s = np.linspace(0, d[-1], n)
    q = np.c_[np.interp(s, d, p[:, 0]), np.interp(s, d, p[:, 1])]
    if sigma > 0 and n > 6:
        g = gaussian_filter1d(q, sigma / (d[-1] / (n - 1)), axis=0, mode='nearest')
        w = np.clip(np.minimum(s, d[-1] - s) / (sigma * 3), 0, 1)[:, None]
        q = q * (1 - w) + g * w
    return q


def normals(p):
    d = np.gradient(p, axis=0); d /= np.maximum(np.hypot(*d.T), 1e-9)[:, None]
    return np.c_[-d[:, 1], d[:, 0]], d   # +: bên trái hướng đi (x đông, z bắc)


def ease(t):
    t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)


# ---------- hai nhánh ----------
coast = json.load(open(f'{OUT}/coast_road.json'))
CR = np.array(coast['main']).reshape(-1, 3)
CLINE = LineString(CR[:, :2])
raw = json.load(open(f'{OUT}/island_line.json'))
END_STUB = 47.0       # m: đường ven biển còn vẽ nhánh Hiền Hào tới đây, sau đó là đường xuyên đảo
stub_file = f'{OUT}/island_stub.json'
if not os.path.exists(stub_file):       # nhánh Hiền Hào nguyên bản của coast_road.py, giữ lại để chạy lại được
    json.dump(next(r for r in coast['side'] if r['id'] == 'way/hienhao:0'), open(stub_file, 'w'))
elif (now := next(r for r in coast['side'] if r['id'] == 'way/hienhao:0')) and arclen(np.array(now['p']).reshape(-1, 3))[-1] > 300:
    json.dump(now, open(stub_file, 'w'))    # coast_road.py vừa chạy lại
STUB = np.array(json.load(open(stub_file))['p']).reshape(-1, 3)
stub_s = arclen(STUB)


def to_park(p, w_line, side):
    """Kéo dần tim đường về đúng tim đường trong mảnh vườn, rồi cắt ở mép mảnh."""
    L = LineString(w_line)
    g = np.array([np.array(L.interpolate(L.project(Point(q))).coords[0]) for q in p])
    d = np.minimum(np.abs(p[:, 0] - PX1), np.abs(p[:, 0] - PX0)) if False else np.abs(p[:, 0] - side)
    w = ease(1 - (d - 12) / 70)[:, None] * (np.hypot(*(g - p).T) < 14)[:, None]
    return p * (1 - w) + g * w


SW = np.array([(-6400, 7392.2), (-6372, 7392.5), (-6330, 7393), (-6300, 7393)], float)        # nhánh Hiền Hào trong national_park.py
HW = np.array([q[:2] for q in park['highway']], float); HW = np.vstack([HW[HW[:, 0] > -5010], HW[-1] + (HW[-1] - HW[-8]) * 6])
A0 = np.array(raw['A'], float); A0 = to_park(resample(A0, 2.0), HW, PX1)
k = int(np.argmax(A0[:, 0] < PX1 - .3)); A0 = A0[:k + 1]; A0[-1] = A0[-2] + (A0[-1] - A0[-2]) * ((PX1 - .3 - A0[-2, 0]) / (A0[-1, 0] - A0[-2, 0]))
B0 = np.array(raw['B'], float); B0 = to_park(resample(B0, 2.0), SW, PX0)
k = int(np.argmax(B0[:, 0] < PX0 + .3)); B0 = B0[k - 1:]; B0[0] = B0[0] + (B0[1] - B0[0]) * ((PX0 + .3 - B0[0, 0]) / (B0[1, 0] - B0[0, 0]))
end = np.array([np.interp(END_STUB, stub_s, STUB[:, c]) for c in (0, 1)])                    # nhập vào nhánh đã có ở Hiền Hào
SL = LineString(STUB[:, :2])
s_on = np.array([SL.project(Point(q)) for q in B0]); g = np.array([SL.interpolate(t).coords[0] for t in s_on])
w = ease(1 - (s_on - END_STUB - 10) / 90) * (np.hypot(*(g - B0).T) < 25) * (np.arange(len(B0)) > len(B0) - 120)
B0 = B0 * (1 - w[:, None]) + g * w[:, None]
B0 = np.vstack([B0[~((s_on < END_STUB + 3) & (np.arange(len(B0)) > len(B0) - 120))], end])


class Arm:
    pass


def arm(name, line, sig):
    a = Arm(); a.name = name
    a.C = resample(resample(line, 2.0, sig), STEP); a.S = arclen(a.C); a.N = len(a.C); a.Nl, a.Dr = normals(a.C)
    return a


ARMS = [arm('A', A0, 3.0), arm('B', B0, 3.0)]
A, B = ARMS
LA, LB = A.S[-1], B.S[-1]
# nửa bề rộng mặt nhựa, đo trên Esri z18: đèo 10,2 m; làng và rừng khoảng 7 m; nhánh Hiền Hào 5,8 m; hai đầu khớp mảnh vườn và nút giao
A.half = PchipInterpolator([0, 130, 210, 3110, 3230, 3300, LA - 90, LA - 8, LA], [4.8, 4.6, 5.1, 5.1, 3.35, 3.5, 3.5, 3.9, 3.9])(A.S)
B.half = PchipInterpolator([0, 10, 80, LB - 150, LB - 70, LB], [3.7, 3.7, 2.9, 2.9, 4.9, 5.0])(B.S)
PASS = 3115.0         # hết đoạn đèo mới mở rộng
print('nhánh A', round(LA), 'm, nhánh B', round(LB), 'm')


def limit(y, top):
    lo, hi = y.copy(), y.copy(); n = len(y)
    for r, o in ((range(1, n), -1), (range(n - 2, -1, -1), 1)):
        for k in r:
            lo[k] = min(lo[k], lo[k + o] + top * STEP); hi[k] = max(hi[k], hi[k + o] - top * STEP)
    return lo, hi


def profile(a, y0, y1, top=0.10):
    """Mặt dọc: DEM quanh tim, bỏ gai, dốc không quá `top`; đèo hạ nền là chính, đắp ít."""
    side = np.mean([base_at(*(a.C + a.Nl * o).T) for o in (-15, 0, 15)], axis=0)
    h = gaussian_filter1d(median_filter(side, 15, mode='nearest'), 40 / STEP, mode='nearest')
    n = a.N
    for _ in range(3):
        h = h * (1 - ease(1 - (a.S - 6) / 45)) + y0 * ease(1 - (a.S - 6) / 45)
        w = ease(1 - (a.S[-1] - a.S - 6) / 45); h = h * (1 - w) + y1 * w
        lo, hi = limit(h, top); h = gaussian_filter1d(.8 * lo + .2 * hi, 16 / STEP, mode='nearest')
    w = np.maximum(ease(1 - (a.S - 4) / 24), 0); h = h * (1 - w) + y0 * w
    w = ease(1 - (a.S[-1] - a.S - 4) / 24); h = h * (1 - w) + y1 * w
    return h


LIFT_PARK = 0.055     # mặt nhựa trong mảnh vườn nổi 5 cm trên đất (national_park.py LIFT)
ya0 = float(CR[np.argmin(np.hypot(*(CR[:, :2] - A.C[0]).T)), 2])
ya1 = float(park_at(PX1, np.interp(PX1, A.C[-2:, 0][::-1], A.C[-2:, 1][::-1]))) + LIFT_PARK
yb0 = float(park_at(PX0, B.C[0, 1])) + LIFT_PARK
yb1 = float(np.interp(END_STUB, stub_s, STUB[:, 2]))
A.y = profile(A, ya0, ya1)
B.y = profile(B, yb0, yb1)
# qua thôn Hải Sơn: hạ mặt đường về nền thật để hai lối vào khu tái định cư Khe Sâu không dốc gắt (v51, tools/khe_sau.py)
KHE = [(2740, 40), (2790, 32.6), (2850, 28.9), (2904, 25.6), (2952, 22.4), (3000, 19.3), (3040, 17.3), (3075, 16.6), (3120, 16.4), (3168, 15.6), (3216, 14.0), (3264, 12.5), (3320, 11.4), (3380, 10.9), (3460, 40)]
A.y = np.where((A.S > 2740) & (A.S < 3460), np.minimum(A.y, PchipInterpolator(*np.array(KHE, float).T)(A.S)), A.y)
w_ = ease(np.minimum(A.S - 2700, 3400 - A.S) / 40); A.y = A.y * (1 - w_) + gaussian_filter1d(A.y, 5, mode='nearest') * w_
low = B.S > LB - 260
B.y = np.where(low, np.maximum(B.y, yb1 - 1.2), B.y); B.y = B.y * 1.0
B.y[-60:] = np.r_[gaussian_filter1d(B.y, 4, mode='nearest')[-60:-4], B.y[-4:]]
for a in ARMS:
    gr = np.diff(a.y) / np.diff(a.S)
    print('  ', a.name, 'cao', round(a.y.min(), 1), round(a.y.max(), 1), 'dốc nhất %.1f %%' % (np.abs(gr).max() * 100), 'đầu', round(a.y[0], 2), 'cuối', round(a.y[-1], 2))

# ---------- tra cứu điểm gần nhất trên cả hai nhánh ----------
P1, Y1, H1, S1, A1, K0 = [], [], [], [], [], []
for n, a in enumerate(ARMS):
    p = resample(a.C, 1.0); s = np.linspace(0, a.S[-1], len(p))
    P1.append(p); Y1.append(np.interp(s, a.S, a.y)); H1.append(np.interp(s, a.S, a.half)); S1.append(s); A1.append(np.full(len(p), n))
N1 = np.vstack([normals(p)[0] for p in P1]); P1 = np.vstack(P1); Y1, H1, S1, A1 = map(np.concatenate, (Y1, H1, S1, A1))
TREE = cKDTree(P1)
line = [LineString(a.C) for a in ARMS]
lines = shapely.MultiLineString(line)


def near(x, z):
    """(khoảng cách tới MÉP nhựa, y, s, nhánh, chỉ số điểm 1 m)."""
    d, k = TREE.query(np.c_[np.ravel(x), np.ravel(z)])
    return np.maximum(d - H1[k], 0), Y1[k], S1[k], A1[k], k


def along(r):
    """Dải tới cách mép nhựa r mét."""
    out = []
    for a in ARMS:
        w = (a.half + r)[:, None]; L_, R_ = a.C + a.Nl * w, a.C - a.Nl * w
        out += [Polygon(np.r_[L_[i:i + 26], R_[i:i + 26][::-1]]).buffer(0) for i in range(0, a.N - 1, 25)]
    return unary_union(out)


ROAD0 = along(0.0)
# ---------- ngã ba Áng Sỏi: mảng nhựa loe ra đường ven biển, khoanh trên Esri z18 ----------
FAN = Polygon([(-1739.0, 1392.4), (-1739.6, 1373.2), (-1743.6, 1366.6), (-1751.5, 1361.0), (-1751.0, 1356.5), (-1737.5, 1350.5), (-1722.0, 1343.5), (-1717.6, 1344.2), (-1723.2, 1354.0), (-1726.8, 1366.0), (-1728.4, 1378.0), (-1728.0, 1392.4)])
# ---------- Hang Quân Y ----------
LOT = Polygon([(-2889.6, 4652.6), (-2882.9, 4656.7), (-2877.7, 4650.4), (-2858.4, 4655.4), (-2848.6, 4657.2), (-2843.0, 4656.9), (-2853.5, 4647.3), (-2864.0, 4641.0), (-2873.1, 4633.0), (-2879.0, 4632.0)])
SHED = [(-2865.4, 4649.4), (-2857.0, 4654.7), (-2853.9, 4651.5), (-2863.3, 4645.2)]
HUB = np.array([-2863.5, 4707.1])       # OSM: chỗ lối bậc phía nam, cầu thang phía bắc và lối vào hang gặp nhau
INW = np.array([18.3, 7.7]) / np.hypot(18.3, 7.7)      # hướng vào hang (OSM 1461311678)
CAVE = HUB + INW * 11.2                 # mặt vách tại miệng hang
WAY_IN = [(-2859.7, 4654.2), (-2856.5, 4657.6), (-2848.0, 4661.0), (-2840.8, 4663.1), (-2838.7, 4671.1), (-2846.7, 4680.9), (-2860.0, 4697.5), tuple(HUB)]
WAY_UP = [tuple(HUB), (-2862.6, 4714.0), (-2860.3, 4734.3), (-2869.7, 4737.2)]            # cầu thang bê tông trên cột thép xanh, chạy dọc vách đá
WAY_OUT = [(-2869.7, 4737.2), (-2870.3, 4745.0), (-2879.1, 4744.4), (-2884.9, 4743.7), (-2896.8, 4718.4), (-2912.7, 4705.6), (-2925.5, 4688.5)]
CLIFF = [(-2847.0, 4694.0), (-2853.0, 4702.0), (-2854.4, 4706.5), tuple(CAVE), (-2855.0, 4719.0), (-2855.6, 4728.0), (-2857.2, 4737.0), (-2862.0, 4746.0), (-2867.0, 4754.0)]     # chân vách đá (ước theo OSM + ảnh)


def path_line(p, sigma):
    q = resample(p, 1.0); g = gaussian_filter1d(q, sigma, axis=0, mode='nearest'); g[0], g[-1] = q[0], q[-1]
    w = ease(np.minimum(arclen(q), arclen(q)[-1] - arclen(q)) / 4)[:, None]
    return resample(q * (1 - w) + g * w, 0.5)


_, yk, sk, _, _ = near(np.array([-2879.0]), np.array([4644.0]))
LOT_Y = round(float(yk[0]) - 0.02, 2)


def lot_y(x, z):
    """Sân đỗ xe: sát đường thì theo dốc của đường, vào trong phẳng dần."""
    e, y, _, _, _ = near(np.atleast_1d(x), np.atleast_1d(z)); r = np.reshape(LOT_Y + (y + .02 - LOT_Y) * (1 - ease((e - .4) / 11)), np.shape(x)); return r


W_IN, W_OUT = path_line(WAY_IN, 1.6), path_line(WAY_OUT, 1.2)
HUB_Y, FOOT_Y = round(LOT_Y + 13.4, 2), round(LOT_Y + 5.6, 2)      # chỗ gặp nhau, chân cầu thang
CAVE_Y = round(HUB_Y + 2.6, 2)


def path_y(p, y0, y1, top=0.52):
    h = gaussian_filter1d(coarse_at(p[:, 0], p[:, 1]), 14, mode='nearest'); s = arclen(p)
    w = ease(1 - s / 14); h = h * (1 - w) + y0 * w; w = ease(1 - (s[-1] - s) / 14); h = h * (1 - w) + y1 * w
    h = np.clip(h, y0 + (y1 - y0) * s / s[-1] - 1.2, y0 + (y1 - y0) * s / s[-1] + 1.2)      # lối bậc leo đều, không trèo lên gò rồi tụt xuống
    h = np.clip(h, min(y0, y1), max(y0, y1))
    h[0], h[-1] = y0, y1; ds = s[1]
    for r, o in ((range(1, len(h)), -1), (range(len(h) - 2, -1, -1), 1)):
        for k in r: h[k] = np.clip(h[k], h[k + o] - top * ds, h[k + o] + top * ds)
    h[-1] = y1
    return gaussian_filter1d(np.r_[np.full(12, y0), h, np.full(12, y1)], 3)[12:-12]


_, ye, _, _, _ = near(np.array([WAY_OUT[-1][0]]), np.array([WAY_OUT[-1][1]]))
Y_IN = path_y(W_IN, LOT_Y, HUB_Y); Y_OUT = path_y(W_OUT, FOOT_Y, float(ye[0]) - 0.05)
W_UP = path_line(WAY_UP, .7); u_s = arclen(W_UP); FL = 5            # năm nhịp bậc xen chiếu nghỉ
run = (HUB_Y - FOOT_Y) / FL / .46; rest = (u_s[-1] - FL * run) / (FL + 1)
Y_UP = np.interp(u_s, np.ravel([[rest + n * (run + rest), rest + n * (run + rest) + run] for n in range(FL)]), np.ravel([[HUB_Y - n * run * .46, HUB_Y - (n + 1) * run * .46] for n in range(FL)]))
print('cầu thang %.1f m, nhịp %.1f, chiếu nghỉ %.1f' % (u_s[-1], run, rest))
print('Hang Quân Y: sân', LOT_Y, 'cửa hang', CAVE_Y, 'lối vào %d m, dốc nhất %.2f; lối ra %d m, %.2f' % (arclen(W_IN)[-1], np.abs(np.gradient(Y_IN, arclen(W_IN))).max(), arclen(W_OUT)[-1], np.abs(np.gradient(Y_OUT, arclen(W_OUT))).max()))

# ---------- đường nhánh ----------
ROADS = json.load(open(f'{WEB}/data/runtime-map/roads.json'))['roads']
MAIN = {'483881410', '1487528880', '1487528879', '1093826222', '776799117', '1036702840', '1093826223', '1573858574', '930813612', '1111256449', '1111256450'}
KIND_W = {'secondary': 7.0, 'tertiary': 6.0, 'residential': 4.0, 'unclassified': 4.0, 'service': 3.4, 'track': 2.8}
zone = lines.buffer(84)
other_ground = unary_union([shapely.box(PX0, PZ0, PX1, PZ1), CLINE.buffer(16)])
others = {}
for r in ROADS:
    i = r['id'].split(':')[0].replace('way/', '')
    if i in MAIN or r['highway'] not in KIND_W or i in ('1241555157',): continue
    p = np.array([q[:2] for q in r['points']], float)
    if len(p) < 2: continue
    g = LineString(p)
    if g.distance(lines) > 24 or g.length < 14: continue
    ends = [lines.distance(Point(q)) for q in (p[0], p[-1])]
    if min(ends) < 12:                                 # nối hẳn vào tim đường đã dời
        k = 0 if ends[0] <= ends[1] else -1
        L = line[int(line[1].distance(Point(p[k])) < line[0].distance(Point(p[k])))]
        t = np.array(L.interpolate(L.project(Point(p[k]))).coords[0])
        p = np.vstack([t, p]) if k == 0 else np.vstack([p, t])
    part = LineString(resample(p, 4.0, 3.0)).intersection(zone).difference(other_ground)
    for m, q in enumerate(getattr(part, 'geoms', [part])):
        if q.geom_type == 'LineString' and q.length > 12 and q.distance(lines) < 24:
            q = np.array(q.coords); q = q if lines.distance(Point(q[0])) <= lines.distance(Point(q[-1])) else q[::-1]
            surf = str(r.get('surface') or '')
            others[f'{i}:{m}'] = dict(p=resample(q, 4.0), w=KIND_W[r['highway']], asphalt=surf == 'asphalt', dirt=surf in ('unpaved', 'dirt', 'ground') or r['highway'] == 'track' and surf != 'concrete')
for o in others.values():
    p = o['p']; e, ym, _, _, _ = near(p[:, 0], p[:, 1]); s = arclen(p)
    h = gaussian_filter1d(base_at(p[:, 0], p[:, 1]), 5, mode='nearest')
    w = ease(e / 45); o['y'] = ym * (1 - w) + h * w
    for k in range(1, len(p)): o['y'][k] = np.clip(o['y'][k], o['y'][k - 1] - .13 * (s[k] - s[k - 1]), o['y'][k - 1] + .13 * (s[k] - s[k - 1]))
print('đường nhánh', {n: round(arclen(o['p'])[-1]) for n, o in others.items()})

# ---------- ô đất 30 m được thay ----------
hb = json.load(open(f'{WEB}/data/runtime-map/buildings.json')); hb = hb['buildings'] if isinstance(hb, dict) else hb
cen = np.array([q['center'] for q in hb], float)
he, _, hs, ha, _ = near(cen[:, 0], cen[:, 1])
XX, ZZ = np.meshgrid(W0 + (np.arange(T['width'] - 1) + 1.0) * 30, N0 - (np.arange(T['height'] - 1) + 1.0) * 30)
sel = np.zeros(XX.shape, bool)
bx = (XX > P1[:, 0].min() - 150) & (XX < P1[:, 0].max() + 150) & (ZZ > P1[:, 1].min() - 150) & (ZZ < P1[:, 1].max() + 150)
d, _ = TREE.query(np.c_[XX[bx], ZZ[bx]]); pt = shapely.points(XX[bx], ZZ[bx])
ok = d < 78
ok |= shapely.distance(pt, unary_union([LineString(W_IN), LineString(W_UP), LineString(W_OUT), Point(-2850, 4716).buffer(14)])) < 26
ok &= ~((XX[bx] > PX0) & (XX[bx] < PX1) & (ZZ[bx] > PZ0) & (ZZ[bx] < PZ1))
ok &= ~((XX[bx] > FX - 1) & (ZZ[bx] < FZ + 1))
sel[bx] = ok
cells = np.argwhere(sel)
print('ô 30 m thay:', len(cells), 'trong đó đè lên đường ven biển', int((cat[cells[:, 0], cells[:, 1]] >= 0).sum()))
j0, i0 = cells.min(0); j1, i1 = cells.max(0) + 1
ny, nx = (j1 - j0) * SUB + 1, (i1 - i0) * SUB + 1
gx = W0 + (i0 + 0.5) * 30 + np.arange(nx) * 30 / SUB; gz = N0 - (j0 + 0.5) * 30 - np.arange(ny) * 30 / SUB
full = np.kron(sel[j0:j1, i0:i1], np.ones((SUB, SUB), bool))
inside = np.zeros((ny, nx), bool)
for a, b in ((0, 0), (0, 1), (1, 0), (1, 1)): inside[a:ny - 1 + a, b:nx - 1 + b] |= full
edge = np.pad(distance_transform_edt(np.pad(full, 1))[1:-1, 1:-1], 1)
ev = np.minimum(np.minimum(edge[:-1, :-1], edge[1:, :-1]), np.minimum(edge[:-1, 1:], edge[1:, 1:])) * 30 / SUB       # 0 tại đỉnh trên mép
V = np.argwhere(inside); X, Z = gx[V[:, 1]], gz[V[:, 0]]; EV = ev[V[:, 0], V[:, 1]]
H0 = base_at(X, Z)
on_park = (X > PX0 - .01) & (X < PX1 + .01) & (Z > PZ0 - .01) & (Z < PZ1 + .01)
H0[on_park] = park_at(X[on_park], Z[on_park])
P = shapely.points(X, Z)
noise = gaussian_filter(RNG.normal(size=(ny, nx)).astype(np.float32), 1.3); noise = (noise / noise.std())[V[:, 0], V[:, 1]]
in_coast = base_at(X, Z, 3) > 0
H = H0 + np.where(~in_coast & (H0 > 30), noise * .5, 0)

# ---------- khu dân cư ----------
for n, a in enumerate(ARMS):
    m = (ha == n) & (he < 42)
    c = np.array([((np.abs(hs[m] - s) < 60)).sum() for s in a.S])
    a.town = gaussian_filter1d((c >= 4).astype(float), 25 / STEP) > .5
    a.wide = a.half - HALF
    print('  ', a.name, 'khu dân cư', round(a.town.sum() * STEP), 'm')
TW = np.concatenate([np.interp(np.linspace(0, a.S[-1], int((A1 == n).sum())), a.S, gaussian_filter1d(a.town.astype(float), 6)) for n, a in enumerate(ARMS)])

# ---------- san nền ----------
de, ym, sm, am, km = near(X, Z)
tw = TW[km]
plat = PLAT + 1.4 * tw
up = 2.6 * (1 - tw) + .5 * tw
cut = ym + np.minimum(np.maximum(de - plat, 0) * up, 11.0) + np.maximum(np.maximum(de - plat, 0) - 11.0 / up, 0) * 1.15
fill = ym - np.maximum(de - plat, 0) * .62
G0 = np.where(H > ym, np.minimum(H, cut), np.maximum(H, fill))
Hn = np.where(de <= plat, ym - .12, G0)
# qua hai đầu tuyến và trong nền đường ven biển: giữ nguyên mặt đất đã có
past = np.zeros(len(X), bool)
past |= (am == 0) & (sm < .6) & (((np.c_[X, Z] - A.C[0]) @ A.Dr[0]) < 0)
past |= (am == 1) & (sm > LB - .6) & (((np.c_[X, Z] - B.C[-1]) @ B.Dr[-1]) > 0)
dcm = shapely.distance(P, CLINE)
keep = past | (dcm < 13.2)
H = np.where(keep, H0, Hn)
for o in others.values():
    p1 = resample(o['p'], 1.5); yy = np.interp(np.linspace(0, 1, len(p1)), np.linspace(0, 1, len(o['y'])), o['y'])
    d, k = cKDTree(p1).query(np.c_[X, Z], distance_upper_bound=40); f = np.isfinite(d); yk = np.zeros_like(d); yk[f] = yy[k[f]]
    pl = o['w'] / 2 + 2.4
    t = np.where(H > yk, np.minimum(H, yk + np.maximum(d - pl, 0) * 1.2), np.maximum(H, yk - np.maximum(d - pl, 0) * .7))
    H = np.where(f & (de > plat) & ~keep, np.where(d <= pl, yk - .12, t), H)
# sân và lối bậc Hang Quân Y
near_h = (np.hypot(X + 2872, Z - 4695) < 110)
d = shapely.distance(P, LOT.buffer(1.5)); LOTV = lot_y(X, Z); lim = np.where(H > LOTV, 1.5, .8) * np.maximum(d, 0)
H = np.where(near_h & (de > plat), np.where(d <= 0, LOTV - .1, np.clip(H, LOTV - .1 - lim, LOTV - .1 + lim)), H)
# trũng đất dưới cầu thang, vách đá phía đông, lòng hang khoét vào vách
cl = path_line(CLIFF, 1.0); CL = LineString(cl); dcl = shapely.distance(P, CL); q_ = cKDTree(cl).query(np.c_[X, Z])[1]
cn_, _ = normals(cl); behind = -np.einsum('ij,ij->i', np.c_[X, Z] - cl[q_], cn_[q_])         # + là sau vách (phía đông)
hol = Polygon([(-2866.5, 4711.5), (-2852, 4714), (-2852, 4741), (-2864, 4749), (-2890, 4748), (-2892, 4727), (-2882, 4716)])
dh_ = shapely.distance(P, hol); lv = FOOT_Y - .35 + 2.2 * ease((4732 - Z) / 22)
H = np.where(near_h & (behind < .5), np.minimum(H, lv + np.maximum(dh_ - .5, 0) * 1.6), H)
for p, yy, hw_ in ((W_IN, Y_IN, 1.5), (W_OUT, Y_OUT, 1.5)):
    d, k = cKDTree(p).query(np.c_[X, Z], distance_upper_bound=40); f = np.isfinite(d) & near_h & (de > plat * .6) & (shapely.distance(P, LOT) > .5)
    yk = np.where(f, yy[np.where(f, k, 0)], 0); r = np.maximum(d - hw_, 0)
    H = np.where(f, yk - .1 + np.clip(H - yk + .1, -r * 1.1, r * 1.5), H)
land = LineString([HUB, HUB + INW * 6.0]).buffer(2.6); d = shapely.distance(P, land)
H = np.where(near_h, HUB_Y - .12 + np.clip(H - HUB_Y + .12, -d * 1.6, d * 1.6), H)
foot = np.where(dh_ < 4, lv, HUB_Y - .2); on_line = near_h & (dcl < 24) & (CL.project(P) > .5) & (CL.project(P) < CL.length - .5)
H = np.where(on_line & (behind > 0) & (shapely.distance(P, LineString(W_IN)) > 3), np.maximum(H, foot + np.minimum(behind * 3.4, 15)), H)
inw = (np.c_[X, Z] - CAVE) @ INW; lat = np.abs((np.c_[X, Z] - CAVE) @ np.array([-INW[1], INW[0]]))
H = np.where(near_h & (inw > -1.5) & (inw < 14.5) & (lat < 8.6), CAVE_Y - .15, H)

grid0 = np.full((ny, nx), -1, int); grid0[V[:, 0], V[:, 1]] = np.arange(len(V))
cj, ci = np.nonzero(full)
a_, b_, c_, d_ = grid0[cj, ci], grid0[cj, ci + 1], grid0[cj + 1, ci], grid0[cj + 1, ci + 1]
ALLT = np.vstack([np.c_[a_, b_, c_], np.c_[b_, d_, c_]])


def press(shape, level, reach, far):
    """Hạ mọi đỉnh của tam giác chạm `shape` xuống dưới `level`."""
    tri = ALLT[(reach[ALLT].min(1) < far) & np.isfinite(level[ALLT]).all(1)]
    geo = shapely.polygons(np.stack([np.c_[X[tri[:, k]], Z[tri[:, k]]] for k in range(3)], 1))
    shapely.prepare(shape)
    v = np.unique(tri[shapely.intersects(shape, geo)])
    v = v[~(on_park[v])]
    H[v] = np.minimum(H[v], level[v])


wb = ease(EV / 20)
corridor = 1 - ease((de - plat - 1.5) / 10); corridor = np.where(past, 0, corridor)      # đường đi ra khỏi vùng thay: nền đường giữ tới sát mép
wb = np.maximum(wb, corridor)
H = H0 * (1 - wb) + H * wb
H = np.where(EV < .01, H0, H)
for i in range(2):                      # từng nhánh: mặt nhựa và lề
    a = ARMS[i]; w = (a.half + 2.75)[:, None]
    shape = unary_union([Polygon(np.r_[(a.C + a.Nl * w)[q:q + 26], (a.C - a.Nl * w)[q:q + 26][::-1]]).buffer(0) for q in range(0, a.N - 1, 25)])
    press(shape, np.where((am == i) & (EV > .01), ym - .12, np.nan), de, 9)
press(FAN.difference(CLINE.buffer(6.5)), np.where(EV > .01, ym - .12, np.nan), shapely.distance(P, FAN), 6)
for o in others.values():
    p1 = resample(o['p'], 1.5); yy = np.interp(np.linspace(0, 1, len(p1)), np.linspace(0, 1, len(o['y'])), o['y'])
    d, k = cKDTree(p1).query(np.c_[X, Z], distance_upper_bound=o['w'] / 2 + 12); lv = np.full(len(X), np.nan); f = np.isfinite(d) & (EV > .01); lv[f] = yy[k[f]] - .12
    press(LineString(o['p']).buffer(o['w'] / 2 + .3), lv, np.where(np.isfinite(d), d, 99), o['w'] / 2 + 6)
press(LOT, np.where(near_h & (EV > .01), LOTV - .1, np.nan), shapely.distance(P, LOT), 6)
grid = np.full((ny, nx), np.nan); grid[V[:, 0], V[:, 1]] = H


def ground(x, z):
    x = np.asarray(x, float); z = np.asarray(z, float)
    fi = (x - gx[0]) / (30 / SUB); fj = (gz[0] - z) / (30 / SUB)
    i = np.clip(np.floor(fi).astype(int), 0, nx - 2); j = np.clip(np.floor(fj).astype(int), 0, ny - 2)
    g = tri_mix(grid[j, i], grid[j, i + 1], grid[j + 1, i], grid[j + 1, i + 1], fi - i, fj - j)
    g = np.where(np.isnan(g) | (fi < 0) | (fj < 0) | (fi > nx - 1) | (fj > ny - 1), base_at(x, z), g)
    pk = (x > PX0) & (x < PX1) & (z > PZ0) & (z < PZ1)
    return np.where(pk, park_at(x, z), g)


for p, yy in ((W_IN, Y_IN), (W_OUT, Y_OUT)):        # lối bậc hẹp hơn ô lưới 3,75 m: hạ đỉnh lưới tới khi không tam giác nào trồi lên bậc
    n_, _ = normals(p); q = np.vstack([p + n_ * o for o in (-1.15, -.6, 0, .6, 1.15)]); top = np.tile(yy, 5) - .17
    keep_ = shapely.distance(LOT, shapely.points(q)) > .3; q, top = q[keep_], top[keep_]
    fi = (q[:, 0] - gx[0]) / (30 / SUB); fj = (gz[0] - q[:, 1]) / (30 / SUB); i, j = np.floor(fi).astype(int), np.floor(fj).astype(int); low = fi - i + fj - j <= 1
    for _ in range(12):
        over = np.nan_to_num(ground(q[:, 0], q[:, 1]) - top, nan=0.0)
        if over.max() < .01: break
        for k in np.where(over > .005)[0]:
            for v in ((j[k], i[k]) if low[k] else (j[k] + 1, i[k] + 1), (j[k], i[k] + 1), (j[k] + 1, i[k])): cut_ = max(float(ground(*q[k])) - top[k], 0); grid[v] -= cut_
    print('lối bậc: đất còn trồi %.2f m' % np.nan_to_num(ground(q[:, 0], q[:, 1]) - top).max())
H = grid[V[:, 0], V[:, 1]]

# ---------- mặt nạ: đá, cát, chỗ trống, pháp tuyến, sân bê tông ----------
mask = np.zeros((ny, nx, 6), np.uint8)
gX, gZ = np.meshgrid(gx, gz)
whole = np.where(np.isnan(grid), base_at(gX, gZ), grid)
dzr, dxr = np.gradient(whole, 30 / SUB); ln = np.sqrt(1 + dxr ** 2 + dzr ** 2)
mask[..., 3] = np.clip(np.round(127.5 - dxr / ln * 127), 0, 255); mask[..., 4] = np.clip(np.round(127.5 - dzr / ln * 127), 0, 255)
rock = np.clip((np.hypot(dzr, dxr) - .75) / .8, 0, 1)
crock = np.zeros((ny, nx)); crock[V[:, 0], V[:, 1]] = np.where(in_coast & (de > 14), base_at(X, Z, 0) / 255, 0)
mask[..., 0] = np.maximum(rock, crock) * 255
csand = np.zeros((ny, nx)); csand[V[:, 0], V[:, 1]] = base_at(X, Z, 1); mask[..., 1] = csand

# ---------- kiểu từng bên đường ----------
side_u = unary_union([LineString(o['p']).buffer(o['w'] / 2 + 1.0) for o in others.values()] + [LOT.buffer(.5), LineString(W_OUT[-24:]).buffer(1.6)])
for n, a in enumerate(ARMS):
    ang = np.unwrap(np.arctan2(a.Dr[:, 1], a.Dr[:, 0])); a.curv = gaussian_filter1d(np.gradient(ang, a.S), 3)
    a.side = {}
    jn = (a.S < 34) if n == 0 else (a.S > LB - 20)
    for sg, key in ((1, 'l'), (-1, 'r')):
        at_ = lambda r: ground(*(a.C + a.Nl * (a.half + r)[:, None] * sg).T)
        g7, g11, g14, g20 = at_(7.0), at_(11.0), at_(14.0), at_(20.0)
        kind = np.zeros(a.N, int)                         # 0 phẳng, 1 vách, 2 vực, 4 khu dân cư, 6 nút giao
        kind[(g7 - a.y > 1.6) | (g11 - a.y > 3.6)] = 1
        kind[((g14 - a.y < -1.7) | (g7 - a.y < -1.5)) & (kind == 0)] = 2
        kind[a.town & (kind != 1)] = 4
        kind = median_filter(kind, 5, mode='nearest')
        kind[jn] = 6
        mouth = shapely.intersects(side_u, shapely.linestrings(np.stack([a.C + a.Nl * (a.half - .1)[:, None] * sg, a.C + a.Nl * (a.half + 1.5)[:, None] * sg], 1)))
        Hf = np.zeros(a.N)
        for k in np.where(kind == 1)[0]:
            hv = 0.0
            for t in np.arange(1.0, 13.0, .5):
                q = a.C[k] + a.Nl[k] * sg * (a.half[k] + 2.4 + .30 * t + 5.0)
                if float(ground(q[0], q[1])) - a.y[k] < t - 1.2: break
                hv = t
            Hf[k] = hv
        Hf = gaussian_filter1d(np.where(mouth, 0, Hf), 1.3); Hf[Hf < 1.2] = 0
        ends_ = np.minimum(a.S, a.S[-1] - a.S) < 14; Hf[ends_] = 0
        a.side[key] = dict(kind=kind, mouth=mouth, face=Hf)
        print('  ', a.name, key, {n_: round((kind == v).sum() * STEP) for n_, v in dict(phang=0, vach=1, vuc=2, dancu=4, nut=6).items()}, 'vách cao', round(Hf.max(), 1), 'miệng nhánh', int(mouth.sum()))

# ---------- đồ dọc đường ----------
TY = dict(barrier=0, planter=1, bush=2, small=3, marker=4, lamp=5, power=6, wall=7, reed=8, mangrove=9, curve=10, scrub=11)


def at(a, s, off):
    k = np.interp(s, a.S, np.arange(a.N)); i = int(min(k, a.N - 2)); t = k - i
    p = a.C[i] * (1 - t) + a.C[i + 1] * t; n = a.Nl[i] * (1 - t) + a.Nl[i + 1] * t; n = n / np.hypot(*n)
    hw_ = a.half[i] * (1 - t) + a.half[i + 1] * t
    return p + n * (off + np.sign(off) * hw_), a.y[i] * (1 - t) + a.y[i + 1] * t, math.atan2(n[1], n[0]), i if t < .5 else i + 1


PARK_IN = shapely.box(PX0, PZ0, PX1, PZ1)
SIGNS = [LineString([(-2864.0, 4628.3), (-2860.3, 4623.6)]).buffer(2.8), Point(-2925.4, 4691.6).buffer(2.8)]      # hai biển lớn Hang Quân Y (scripts/hospital_cave.gd)
SOFT = unary_union([along(1.7), LOT.buffer(1.5)] + [LineString(o['p']).buffer(o['w'] / 2 + 1.2) for o in others.values()] + [LineString(q).buffer(2.0) for q in (W_IN, W_UP, W_OUT)] + SIGNS); shapely.prepare(SOFT)
for n, a in enumerate(ARMS):
    a.items = []
    put = lambda t, x, z, y, yaw, sc=1.0, var=0.0: a.items.append((TY[t], x, y, z, yaw, sc, var))
    for sg, key in ((1, 'l'), (-1, 'r')):
        K, M = a.side[key]['kind'], a.side[key]['mouth']
        s = 6.0
        while s < a.S[-1] - 4:
            p, yy, yaw, k = at(a, s, sg * .75)
            kd = K[k]
            if M[k] or M[min(k + 1, a.N - 1)] or kd in (4, 6):
                s += 1.0; continue
            bend = abs(a.curv[k]) > 1 / 200
            pas = n == 0 and s < PASS
            if kd == 2 and (pas or bend):          # gờ bê tông sơn đỏ trắng phía vực
                put('barrier', p[0], p[1], yy, yaw)
                if pas and RNG.random() < .30 + .5 * (.5 + .5 * math.sin(s / 47.0)):
                    q, _, _, _ = at(a, s + RNG.uniform(-.6, .6), sg * (2.0 + RNG.uniform(-.2, .5)))
                    put('bush', q[0], q[1], max(float(ground(*q)), yy - .9), RNG.uniform(0, 6.28), RNG.uniform(.7, 1.25), int(RNG.choice(5, p=[.46, .20, .16, .12, .06])))
                s += 2.12
            elif kd == 1 and pas:                  # bồn trắng chân vách
                q, _, _, _ = at(a, s, sg * .95); put('planter', q[0], q[1], yy, yaw)
                for ds in (-.72, 0.0, .72):
                    if RNG.random() < .7:
                        q, _, _, _ = at(a, s + ds, sg * .95); put('small', q[0], q[1], yy + .42, RNG.uniform(0, 6.28), RNG.uniform(.6, 1.05), int(RNG.choice(5, p=[.4, .15, .15, .2, .1])))
                s += 3.1
            else:                                   # cọc tiêu trắng đầu đỏ
                q, _, _, _ = at(a, s, sg * .85)
                put('marker', q[0], q[1], float(min(yy, max(ground(*q), yy - .3))), yaw)
                s += 10.0 if kd != 2 else 5.0
        if n == 0:                                  # đèn ở đoạn phố Áng Sỏi
            for s in np.arange(52.0 + (16 if sg < 0 else 0), 430.0, 36.0):
                p, yy, yaw, k = at(a, s, sg * 1.7)
                if not M[k] and K[k] != 1: put('lamp', p[0], p[1], yy - .05, yaw + (math.pi if sg > 0 else 0), 1.0, sg)
    # cột điện bê tông một bên: phía ít vực hơn
    s = 40.0; last = -1
    while s < a.S[-1] - 14:
        k = int(np.interp(s, a.S, np.arange(a.N)))
        kr, kl = a.side['r']['kind'][k], a.side['l']['kind'][k]
        want = last if (kr if last < 0 else kl) != 2 else -last
        last = want
        p, yy, yaw, k = at(a, s, want * (2.3 if a.side['r' if want < 0 else 'l']['kind'][k] != 1 else 1.6))
        if not a.side['r' if want < 0 else 'l']['mouth'][k] and a.side['l']['kind'][k] != 6:
            put('power', p[0], p[1], max(float(ground(*p)), yy - 1.5), yaw, 1.0, want)
        s += 46.0
    for sg, key in ((1, 'l'), (-1, 'r')):           # cỏ lau, bụi thấp ven rừng
        K, M = a.side[key]['kind'], a.side[key]['mouth']
        for s in np.arange(8, a.S[-1] - 6, 1.9):
            p, yy, yaw, k = at(a, s, sg * RNG.uniform(1.7, 6.5))
            if K[k] in (0, 2) and RNG.random() < .62 and not M[k] and not PARK_IN.buffer(1).contains(Point(p)):
                put('reed', p[0], p[1], float(ground(*p)) - .04, RNG.uniform(0, 6.28), RNG.uniform(.45, 1.05))
    for sg, key in ((1, 'l'), (-1, 'r')):           # cây bụi dày sát lề ở đoạn rừng và ven đèo (ảnh: mảng xanh kín tới mép đường)
        K, M = a.side[key]['kind'], a.side[key]['mouth']
        for r0, r1, gap, k0, k1 in ((1.9, 3.4, 1.7, .55, 1.05), (3.6, 7.5, 1.5, 1.0, 1.9), (7.5, 14.0, 1.9, 1.3, 2.4)):
            for s in np.arange(8, a.S[-1] - 6, gap):
                p, yy, yaw, k = at(a, s, sg * RNG.uniform(r0, r1))
                deepw = (s > 4470) if n == 0 else (s < LB - 640)
                if a.town[k] or M[k] or K[k] in (1, 4, 6) and r0 < 7 or RNG.random() > (.82 if deepw else .34) or PARK_IN.buffer(1).contains(Point(p)): continue
                if shapely.intersects_xy(SOFT, *p): continue
                put('scrub', p[0], p[1], float(ground(*p)) - .1, RNG.uniform(0, 6.28), RNG.uniform(k0, k1))
    if n == 0:                                      # sườn quanh Hang Quân Y: cây bụi phủ kín, chừa sân, lối bậc và khoảng trống dưới cầu thang
        CL = LineString(CLIFF)
        for _ in range(2600):
            p = HUB + RNG.uniform(-1, 1, 2) * (62, 58)
            if shapely.intersects_xy(SOFT, *p) or hol.buffer(-1).contains(Point(p)) or shapely.distance(Point(p), CL) < 1.2 or np.hypot(*(p - CAVE)) < 9 or RNG.random() < .25: continue
            put('scrub', p[0], p[1], float(ground(*p)) - .12, RNG.uniform(0, 6.28), RNG.uniform(.7, 2.0))
    last = -999                                     # biển khúc cua
    for k in range(10, a.N - 20):
        if abs(a.curv[k]) > 1 / 80 and a.S[k] - last > 300 and not a.town[k]:
            last = a.S[k]
            for ds, sg in ((-55, -1), (75, 1)):
                s = a.S[k] + ds
                if 40 < s < a.S[-1] - 20:
                    p, yy, yaw, i = at(a, s, sg * 1.35)
                    if not a.side['l' if sg > 0 else 'r']['mouth'][i]: put('curve', p[0], p[1], yy - .1, yaw + (math.pi if sg < 0 else 0), 1.0, 1.0 if a.curv[k] * (1 if ds < 0 else -1) > 0 else 0.0)
    print('đồ dọc đường', a.name, {t: sum(1 for i in a.items if i[0] == v) for t, v in TY.items()})

# ---------- nhà ----------
near_c_ = LineString([HUB, CAVE + INW * 14]).buffer(8)
cb_file = f'{OUT}/coast_buildings.json'
cb = json.load(open(cb_file))
road_u = unary_union([along(1.7), FAN.buffer(1.0), LOT.buffer(.6)] + [LineString(o['p']).buffer(o['w'] / 2 + .6) for o in others.values()] + [LineString(q).buffer(1.6) for q in (W_IN, W_UP, W_OUT)] + [near_c_])
shapely.prepare(road_u)
clip_c = 0; coast_keep = []
for b in cb['buildings']:                # nhà của đường ven biển nằm đè lên đường xuyên đảo: cắt bớt hoặc bỏ
    r = np.array(b['polygons'][0][0])
    if np.abs(r[:, 0] - np.clip(r[:, 0], P1[:, 0].min(), P1[:, 0].max())).max() < 60:
        q = Polygon(r)
        if road_u.intersects(q):
            q2 = q.difference(road_u); q2 = max(getattr(q2, 'geoms', [q2]), key=lambda g: g.area) if not q2.is_empty else q2
            q2 = q2.buffer(-.6, join_style=2).buffer(.6, join_style=2).simplify(.15) if not q2.is_empty else q2
            clip_c += 1
            if q2.is_empty or q2.geom_type != 'Polygon' or q2.area < max(14, q.area * .45): continue
            b = {**b, 'polygons': [[np.round(np.array(shapely.geometry.polygon.orient(q2, 1).exterior.coords)[:-1], 2).tolist()]]}
    coast_keep.append(b)
taken_ids = {b['id'] for b in coast_keep}
focus_ids = {q['id'] for q in json.load(open(f'{OUT}/focus_layers.json'))['buildings']}
kept = [Polygon(b['polygons'][0][0]) for b in coast_keep]; kbox = [q.bounds for q in kept]; n_coast = len(kept)
solid = unary_union([road_u, unary_union([CLINE.buffer(9.4)])]); shapely.prepare(solid)
cand = []
for n in np.where(he < 90)[0]:
    b = hb[n]
    if b['id'] in focus_ids or b['id'] in taken_ids: continue
    x, z = cen[n]
    if PX0 - 6 < x < PX1 + 6 and PZ0 - 6 < z < PZ1 + 6: continue
    if x > FX - 5 and z < FZ + 8: continue
    g = b['geometry']['coordinates'][0]; pg = Polygon(g if b['geometry']['type'] == 'Polygon' else g[0]); pg = pg if pg.is_valid else pg.buffer(0)
    if pg.geom_type != 'Polygon' or pg.area < 14: continue
    cand.append((0 if b.get('name') else 1, 0 if 'way/' in b['id'] else 1, -pg.area, n, b, pg))
cand.sort(key=lambda c: c[:4]); houses = []; why = dict(duong=0, chong=0, doc=0, ngoai=0)
for _, _, _, _, b, pg in cand:
    q = pg.difference(solid) if solid.intersects(pg) else pg
    if q.is_empty: why['duong'] += 1; continue
    x0, z0, x1, z1 = q.bounds; kb_ = np.array(kbox)
    for n in np.where((kb_[:, 0] < x1 + 1) & (kb_[:, 2] > x0 - 1) & (kb_[:, 1] < z1 + 1) & (kb_[:, 3] > z0 - 1))[0]:
        if kept[n].distance(q) < .25: q = q.difference(kept[n].buffer(.3, join_style=2))
    if q.is_empty: why['chong'] += 1; continue
    if q.geom_type != 'Polygon': q = max(q.geoms, key=lambda g: g.area)
    q = q.buffer(-.6, join_style=2).buffer(.6, join_style=2).simplify(.15)
    if q.is_empty or q.geom_type != 'Polygon' or q.area < max(14, pg.area * .45): why['chong'] += 1; continue
    r = np.array(q.exterior.coords); i, j, _, _ = cell_of(r[:, 0], r[:, 1])
    if not sel[j, i].all(): why['ngoai'] += 1; continue
    gh = ground(r[:, 0], r[:, 1])
    if np.ptp(gh) > 6.0: why['doc'] += 1; continue
    kept.append(q); kbox.append(q.bounds); houses.append((b, q))
print('nhà:', len(houses), 'bỏ', why, '; nhà ven biển sửa', clip_c)
roofs = {}
if len(sys.argv) > 1:                    # màu mái: trung vị ảnh Esri trong footprint
    sys.path.insert(0, sys.argv[1])
    import mosaic
    tiles = {}
    for b, q in houses:
        c = q.centroid; tiles.setdefault((math.floor(c.x / 300), math.floor(c.y / 300)), []).append((b, q))
    for (tx, tz), lst in tiles.items():
        im = np.asarray(mosaic.grid(tx * 300 - 40, tz * 300 + 340, tx * 300 + 340, tz * 300 - 40, .6, 18)).astype(float)
        for b, q in lst:
            qi = q.buffer(-.8); x0, z0, x1, z1 = q.bounds if qi.is_empty else qi.bounds
            a_, b_ = np.meshgrid(np.arange(x0, x1 + .01, .8), np.arange(z0, z1 + .01, .8)); ins = shapely.contains_xy(q, a_, b_)
            if ins.sum() < 4: continue
            u = ((a_[ins] - (tx * 300 - 40)) / .6).astype(int); v = ((tz * 300 + 340 - b_[ins]) / .6).astype(int)
            roofs[b['id']] = [int(t) for t in np.median(im[np.clip(v, 0, im.shape[0] - 1), np.clip(u, 0, im.shape[1] - 1)], axis=0)]
elif os.path.exists(f'{OUT}/island_buildings.json'):   # không có ảnh: giữ màu mái đã đo lần trước
    roofs = {b['id']: [int(b['roofSat'][i:i + 2], 16) for i in (1, 3, 5)] for b in json.load(open(f'{OUT}/island_buildings.json'))['buildings'] if b.get('roofSat')}
HO = []
for b, q in houses:
    r = np.array(shapely.geometry.polygon.orient(q, 1).exterior.coords)[:-1]; fr = (sum(map(ord, b['id'])) * 7919 % 1000) / 1000; area = q.area
    e = dict(id=b['id'], name=b.get('name'), category=None, buildingType=None, tourism=None, amenity=None, roofType=None, roofMaterial=None, facadeColor=None, polygons=[[np.round(r, 2).tolist()]], levels=b.get('levels'), heightMeters=b.get('heightMeters'))
    for f in ('category', 'buildingType', 'tourism', 'amenity', 'shop', 'roofType', 'facadeColor'):
        if b.get(f): e[f] = b[f]
    if not b.get('levels') and not b.get('heightMeters'):     # nhà làng: phần lớn 1-2 tầng (ảnh vệ tinh, bóng đổ), ESTIMATED
        fl = 1 if area < 45 or area > 300 or fr < .62 else (2 if fr < .93 else 3)
        e['heightMeters'] = [4.0, 7.0, 10.2][fl - 1]; e['heightStatus'] = 'ESTIMATED'
    c = roofs.get(b['id'])
    if c and (max(c) < 75 or c[1] > max(c[0], c[2]) + 4): c = None      # bóng râm hoặc tán cây che mái
    if c:
        e['roofSat'] = '#%02x%02x%02x' % tuple(c)
        if c[0] > c[1] + 18 and area < 260: e['hip'] = True
    elif area < 90 and fr < .5: e['hip'] = True
    HO.append(e)

# ---------- cây ----------
hos = shapely.Polygon(SHED)
near_gate = unary_union([LineString([HUB, CAVE + INW * 17]).buffer(9.5), LineString(W_UP).buffer(2.6), CL.buffer(3.0)])
occ = unary_union([along(2.6), road_u, LOT.buffer(2), near_gate] + SIGNS + [LineString(o['p']).buffer(o['w'] / 2 + 2) for o in others.values()] + [LineString(q).buffer(2.2) for q in (W_IN, W_OUT)] + [q.buffer(2.5) for q in kept[n_coast:]])
shapely.prepare(occ)
yards = []
for q in kept[n_coast:]:
    c = q.centroid; d0 = lines.distance(q); yards.append(q.buffer(2.2, join_style=2))
    if d0 < 26:
        L = min(line, key=lambda l: l.distance(c)); yards.append(LineString([(c.x, c.y), L.interpolate(L.project(c)).coords[0]]).buffer(min(5.0, math.sqrt(q.area) * .45), cap_style=2))
yard_u = unary_union(yards); shapely.prepare(yard_u)
yv = np.clip(1 - shapely.distance(yard_u, P) / 3.75, 0, 1); yv = np.maximum(yv, np.where(in_coast & (de > 2), base_at(X, Z, 5) / 255, 0))
gy_, gx_ = np.gradient(grid, 3.75); steep = np.nan_to_num(np.hypot(gx_, gy_), nan=0.0)[V[:, 0], V[:, 1]]
COVER = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'island_cover.npz'))['cover'][::-1].astype(float) / 255   # đọc từ ảnh vệ tinh: tán cây, đất/ruộng khô, có dữ liệu


def cover(x, z):
    i = np.clip(((np.asarray(x, float) + 8250) / 3.75).astype(int), 0, COVER.shape[1] - 1); j = np.clip(((np.asarray(z, float) - 1250) / 3.75).astype(int), 0, COVER.shape[0] - 1)
    return COVER[j, i, 0], COVER[j, i, 1], COVER[j, i, 2] > .9


_, dryv, _ = cover(X, Z)                        # ruộng, vườn, đất trống ngả nâu ô liu theo ảnh vệ tinh
mask[..., 1][V[:, 0], V[:, 1]] = np.where(in_coast | (de < 1.5), mask[..., 1][V[:, 0], V[:, 1]], dryv * ease((26 - H) / 8 + .3) * 118)
yv = np.where(in_coast, yv, yv * (1 - ease((steep - .22) / .16)))      # lối vào nhà băng qua sườn dốc: để cỏ, không trải bê tông lên sườn
mask[..., 5][V[:, 0], V[:, 1]] = yv * 255
clr = np.zeros((ny, nx), bool); clr[V[:, 0], V[:, 1]] = shapely.contains_xy(occ, X, Z) | (yv > .4) | (base_at(X, Z, 2) > 127)
mask[..., 2] = clr * 255
OUTC = np.empty((len(cells), SUB + 1, SUB + 1), '<f4'); OUTM = np.empty((len(cells), SUB + 1, SUB + 1, 6), np.uint8)
for n, (j, i) in enumerate(cells - [j0, i0]):
    s = np.s_[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1]; OUTC[n] = grid[s]; OUTM[n] = mask[s]
assert not np.isnan(OUTC).any()
cells[:, ::-1].astype('<i2').tofile(f'{OUT}/island_cells.i16'); OUTC.tofile(f'{OUT}/island_ground.f32'); OUTM.tofile(f'{OUT}/island_mask.u8')

TR = []
for r0, r1, st in ((2.8, 58, 6.2), (58, 150, 9.5), (150, 300, 15.0)):
    x0, z0 = P1.min(0) - r1; x1, z1 = P1.max(0) + r1
    a_, b_ = np.meshgrid(np.arange(x0, x1, st), np.arange(z0, z1, st)); a_ = (a_ + RNG.uniform(-.45, .45, a_.shape) * st).ravel(); b_ = (b_ + RNG.uniform(-.45, .45, b_.shape) * st).ravel()
    d, k = TREE.query(np.c_[a_, b_], distance_upper_bound=r1 + 5); f = np.isfinite(d); a_, b_, d, k = a_[f], b_[f], d[f] - H1[k[f]], k[f]
    f = (d >= r0) & (d < r1); TR.append(np.c_[a_[f], b_[f], d[f], k[f]])
TR = np.vstack(TR); tx, tz, td, tk = TR[:, 0], TR[:, 1], TR[:, 2], TR[:, 3].astype(int)


def cell_in(x, z):
    i, j, _, _ = cell_of(x, z); return sel[j, i]


g = ground(tx, tz); sl = np.hypot(ground(tx + 3, tz) - ground(tx - 3, tz), ground(tx, tz + 3) - ground(tx, tz - 3)) / 6
ring = (tx > PX0 - 420) & (tx < PX1 + 420) & (tz > PZ0 - 420) & (tz < PZ1 + 420)       # vành rừng quanh vườn đã có cây (national_park.py)
okt = (g > 2.2) & (sl < 2.2) & ~shapely.contains_xy(occ, tx, tz) & (~ring | cell_in(tx, tz)) & ~((tx > PX0 - 2) & (tx < PX1 + 2) & (tz > PZ0 - 2) & (tz < PZ1 + 2)) & ~((tx > FX - 6) & (tz < FZ + 6))
dcoast = shapely.distance(shapely.points(tx, tz), CLINE); okt &= dcoast > np.minimum(td + H1[tk], 300)     # gần đường ven biển hơn: để rừng của đường ven biển
relief = np.maximum(coarse_at(tx, tz) - 10, 0)
forest = np.where(A1[tk] == 0, ((S1[tk] > 4420) | (S1[tk] > 4290) & (tx > -2880)) * 1.0, (S1[tk] < 3150) * 1.0)             # sau Hang Quân Y tới gần Hiền Hào: rừng kín cả đáy thung lũng (ảnh vệ tinh)
prob = np.clip(np.maximum(relief / 12, forest), .10, 1.0) * (1 - .75 * TW[tk] * (td < 66) * ~((A1[tk] == 0) & (S1[tk] > 4300)))
can_, _, seen = cover(tx, tz); prob = np.where(seen, np.maximum(ease((can_ - .12) / .6), forest * .8), prob)      # trong tầm đo: cây đứng đúng chỗ ảnh vệ tinh thấy tán
okt &= RNG.random(len(tx)) < prob
sv = np.einsum('ij,ij->i', np.c_[tx, tz] - P1[tk], N1[tk])
fl = np.concatenate([np.interp(S1[A1 == n], a.S, a.side['l']['face']) for n, a in enumerate(ARMS)]); fr_ = np.concatenate([np.interp(S1[A1 == n], a.S, a.side['r']['face']) for n, a in enumerate(ARMS)])
fh = np.where(sv > 0, fl[tk], fr_[tk]); okt &= td > 3.4 + .30 * fh + np.where(fh > 1, 1.2, 0)
sc = np.clip(RNG.normal(.95, .2, len(tx)), .55, 1.4) * np.where(td < 9, .72, 1.0) * (1 - .3 * TW[tk] * (td < 70) * (relief < 6))
np.c_[tx, tz, sc][okt].astype('<f4').tofile(f'{OUT}/island_trees.f32')
print('cây', int(okt.sum()))

# ---------- luống rau trong vườn, ruộng cạnh nhà dân (vị trí theo mảng đất khô trên ảnh vệ tinh; loại cây là trang trí) ----------
beds, nbed = [], 0
for n, a in enumerate(ARMS):
    for s in np.arange(30, a.S[-1] - 30, 9.0):
        for sg in (1, -1):
            p, _, _, k = at(a, s, sg * RNG.uniform(8, 38))
            if not a.town[k] or len(beds) > 90 or RNG.random() < .25: continue
            t = a.Dr[k]; nn = np.array([-t[1], t[0]]); L_, W_ = RNG.uniform(9, 17), RNG.uniform(5, 9)
            box = Polygon([p + t * u * W_ / 2 + nn * v * L_ / 2 for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            if box.intersects(occ) or box.intersects(yard_u) or any(box.buffer(1).intersects(q) for q in beds): continue
            gx, gz = np.array(box.exterior.coords)[:4].T; hh = ground(gx, gz)
            if np.ptp(hh) > .7 or cover(gx, gz)[1].mean() < .28 or not cell_in(gx, gz).all(): continue
            beds.append(box)
            for u in np.arange(-W_ / 2 + .5, W_ / 2 - .3, 1.25):
                for v in np.arange(-L_ / 2 + .4, L_ / 2 - .2, .95):
                    q = p + t * (u + RNG.uniform(-.1, .1)) + nn * v; a.items.append((TY['scrub'], q[0], float(ground(*q)) - .04, q[1], RNG.uniform(0, 6.28), RNG.uniform(.30, .44), 0.0)); nbed += 1
trees = np.c_[tx, tz, sc][okt]; trees = trees[~shapely.contains_xy(unary_union(beds).buffer(1.2), trees[:, 0], trees[:, 1])]; trees.astype('<f4').tofile(f'{OUT}/island_trees.f32')
print('luống rau', len(beds), 'vườn', nbed, 'khóm')

# ---------- sửa dữ liệu hai bên ở chỗ nối ----------
ct = np.fromfile(f'{OUT}/coast_trees.f32', '<f4').reshape(-1, 3)
e, _, _, _, k = near(ct[:, 0].astype(float), ct[:, 1].astype(float)); dc = shapely.distance(shapely.points(ct[:, 0].astype(float), ct[:, 1].astype(float)), CLINE)
bad = (e < 300) & (dc > e + H1[k]) | shapely.contains_xy(occ, ct[:, 0].astype(float), ct[:, 1].astype(float))
ct[~bad].tofile(f'{OUT}/coast_trees.f32')
ci_ = np.fromfile(f'{OUT}/coast_items.f32', '<f4').reshape(-1, 7)      # loại, x, y, z, góc, cỡ, màu
clear = unary_union([FAN.buffer(1.2), along(1.6)]); shapely.prepare(clear)
bad_i = shapely.contains_xy(clear, ci_[:, 1].astype(float), ci_[:, 3].astype(float)); ci_[~bad_i].tofile(f'{OUT}/coast_items.f32')
json.dump({**cb, 'buildings': coast_keep}, open(cb_file, 'w'), ensure_ascii=False, separators=(',', ':'))
pl = np.fromfile(f'{OUT}/national_park_plants.f32', '<f4').reshape(-1, 6)
px, pz = pl[:, 0].astype(float), -pl[:, 2].astype(float)
out_p = (px < PX0) | (px > PX1) | (pz < PZ0) | (pz > PZ1); bad_p = out_p & cell_in(px, pz); pl[~bad_p].tofile(f'{OUT}/national_park_plants.f32')
print('bỏ ở chỗ nối: cây ven biển', int(bad.sum()), 'đồ', int(bad_i.sum()), 'cây vành vườn', int(bad_p.sum()))
m = stub_s <= END_STUB + .01; short = np.vstack([STUB[m], [*end, yb1]]) if stub_s[m][-1] < END_STUB - .5 else STUB[m]
for r in coast['side']:
    if r['id'] == 'way/hienhao:0': r['p'] = np.round(short, 2).ravel().tolist()
coast['side'] = [r for r in coast['side'] if not r['id'].startswith('way/483881410')]
FAN_IN = FAN.buffer(.4); cn, _ = normals(CR[:, :2]); cw = np.array(coast['wide'])
for sg, key in ((1, 'mouthL'), (-1, 'mouthR')):
    hit = shapely.intersects(FAN_IN, shapely.linestrings(np.stack([CR[:, :2] + cn * (6.6 + cw)[:, None] * sg, CR[:, :2] + cn * (9.2 + cw)[:, None] * sg], 1)))
    for k in np.where(hit)[0]: coast[key][k] = 1
json.dump(coast, open(f'{OUT}/coast_road.json', 'w'), ensure_ascii=False, separators=(',', ':'))

# ---------- mảng nhựa ngã ba ----------
fan = FAN.difference(CLINE.buffer(5.9)); fan = max(getattr(fan, 'geoms', [fan]), key=lambda g: g.area).difference(substring(line[0], 28.5, 60).buffer(30, cap_style=2)).buffer(-.01)
fan = max(getattr(fan, 'geoms', [fan]), key=lambda g: g.area)
tv = np.array([np.array(t.exterior.coords)[:3] for t in shapely.constrained_delaunay_triangles(shapely.segmentize(fan, 4.0)).geoms]).reshape(-1, 2)
dm = shapely.distance(shapely.points(tv), CLINE); km_ = cKDTree(CR[:, :2]).query(tv)[1]
_, yf, _, _, _ = near(tv[:, 0], tv[:, 1]); t = ease((dm - 6) / 10); yv_ = CR[km_, 2] * (1 - t) + yf * t
JP = [dict(c=[round(float(fan.centroid.x), 2), round(float(fan.centroid.y), 2)], r=40, tri=np.round(np.c_[tv, yv_], 2).ravel().tolist(), mark=[], islands=[])]

# ---------- ghi ----------
SR = []
core = along(-.35)
for n, o in others.items():
    ls = LineString(o['p']); rest = ls.difference(unary_union([core, FAN]))
    for m, q in enumerate(q for q in getattr(rest, 'geoms', [rest]) if q.geom_type == 'LineString' and q.length > 8):
        p = np.array(q.segmentize(4.0).coords); yy = np.interp([ls.project(Point(v)) for v in p], arclen(o['p']), o['y'])
        SR.append(dict(id=f'way/{n}/{m}', w=o['w'], asphalt=o['asphalt'], dirt=o['dirt'], branch=False, p=np.round(np.c_[p, yy], 2).ravel().tolist()))
LOT_IN = LOT.difference(along(.02)); LOT_IN = max(getattr(LOT_IN, 'geoms', [LOT_IN]), key=lambda g: g.area)
tiles_ = [q for x in range(-2892, -2840, 2) for z in range(4630, 4660, 2) for q in [LOT_IN.intersection(shapely.box(x, z, x + 2, z + 2))] if q.area > .01]
lt = np.vstack([np.array(t.exterior.coords)[:3] for q in tiles_ for g_ in getattr(q, 'geoms', [q]) if g_.geom_type == 'Polygon' for t in shapely.constrained_delaunay_triangles(g_).geoms])
lot_tri = np.round(np.c_[lt, lot_y(lt[:, 0], lt[:, 1])], 3).ravel().tolist()
rim_ = np.array(LOT_IN.exterior.segmentize(2.0).coords); lot_rim = np.c_[rim_, lot_y(rim_[:, 0], rim_[:, 1])]
r3 = lambda p, y: np.round(np.c_[p, y], 2).tolist()
data = dict(note='Đường xuyên đảo Cát Bà, tools/island_road.py. Tim đường OSM + Esri z18; cao độ, taluy, đồ dọc đường: ESTIMATED/trang trí.', arms=[], side=SR, junctions=JP,
            cave=dict(lot=lot_tri, rim=np.round(lot_rim, 2).tolist(), lotY=LOT_Y, shed=[[*q, round(float(lot_y(*q)), 2)] for q in SHED], hub=[*np.round(HUB, 2).tolist(), HUB_Y], mouth=[*np.round(CAVE, 2).tolist(), CAVE_Y], inward=np.round(INW, 4).tolist(),
                      wayIn=r3(W_IN, Y_IN), wayUp=r3(W_UP, Y_UP), wayOut=r3(W_OUT, Y_OUT), cliff=np.round(cl[::2], 2).tolist()))
for n, a in enumerate(ARMS):
    data['arms'].append(dict(name=a.name, step=STEP, half=HALF, length=round(float(a.S[-1]), 1), main=np.round(np.c_[a.C, a.y], 3).ravel().tolist(), curve=np.round(a.curv, 5).tolist(), wide=np.round(a.wide, 3).tolist(),
                             town=a.town.astype(int).tolist(), focus=[0] * a.N, new=int(np.searchsorted(a.S, PASS)) if n == 0 else 0, paint=1 if n == 0 else 0,
                             kindL=a.side['l']['kind'].tolist(), kindR=a.side['r']['kind'].tolist(), mouthL=a.side['l']['mouth'].astype(int).tolist(), mouthR=a.side['r']['mouth'].astype(int).tolist(),
                             faceL=np.round(a.side['l']['face'], 2).tolist(), faceR=np.round(a.side['r']['face'], 2).tolist()))
    np.array(a.items, '<f4').tofile(f'{OUT}/island_items_{a.name.lower()}.f32')
c, _, _, _ = at(A, 1980.0, 0)[0], 0, 0, 0
look, _, _, _ = at(A, 2050.0, .1)
data['places'] = [dict(id='deo-ang-soi', name='Đèo Áng Sỏi (đường xuyên đảo)', type='road', source='OSM Đường Hùng Sơn + Esri + ảnh chụp', game=np.round(c, 1).tolist(), look=np.round(look, 1).tolist()),
                  dict(id='hang-quan-y', name='Hang Quân Y', type='attraction', source='OSM + Esri + ảnh khách chụp', game=[-2884.5, 4634.0], look=[-2874.0, 4652.0])]
json.dump(data, open(f'{OUT}/island_road.json', 'w'), ensure_ascii=False, separators=(',', ':'))
json.dump(dict(note='Nhà dọc đường xuyên đảo: footprint OSM/Overture; số tầng ESTIMATED; màu mái đo trên Esri.', buildings=HO), open(f'{OUT}/island_buildings.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print({f: os.path.getsize(f'{OUT}/{f}') for f in sorted(os.listdir(OUT)) if f.startswith('island_')})
