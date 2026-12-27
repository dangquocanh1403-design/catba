#!/usr/bin/env python3
"""Đường từ Vườn quốc gia Cát Bà ra bến phà Gia Luận (Đường Hùng Sơn, phía bắc đảo, khoảng 8,7 km) và nền đất của bến.

Chạy ở thư mục gốc dự án: python3 godot/tools/gia_luan_road.py [thư mục ảnh Esri]
Thứ tự: chạy SAU national_park.py, coast_road.py và island_road.py (đọc nền đã có, bỏ cây trùng ở chỗ nối); chạy lại bao nhiêu lần cũng được.
Ghi: data/gia_luan_road.json, gia_luan_cells.i16, gia_luan_ground.f32, gia_luan_mask.u8, gia_luan_items_c.f32, gia_luan_trees.f32, gia_luan_buildings.json, gia_luan.json (bến).

Tim đường: data/gia_luan_line.json (OSM, dời theo mặt nhựa trên ảnh Esri z18 2026-01). Bề rộng, đoạn mặt bê tông: đo trên ảnh đó.
Bến: cầu tàu, dốc phà, bãi xe, đảo cây ngập mặn, nhà chờ khoanh trên Esri z18; kiểu dáng theo ảnh khách chụp (scripts/gia_luan.gd).
ESTIMATED: mọi cao độ (DEM 30 m làm mịn; hai đèo và đoạn sát biển đặt bằng tay ở KNOTS vì DEM lẫn vách núi), độ sâu khe dưới cầu Gia Luận, taluy, vách,
chỗ đặt rào, cọc, cột, cây, số tầng nhà không có trong OSM.
"""
import json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d, distance_transform_cdt, distance_transform_edt, gaussian_filter, median_filter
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
RNG = np.random.default_rng(1376)

man = json.load(open(f'{OUT}/manifest.json'))
T = man['terrain']
RAW = np.fromfile(f'{OUT}/elevation.f32', '<f4').reshape(T['height'], T['width'])
LAND = RAW > -9000
W0, N0 = T['origin']
FG = json.load(open(f'{OUT}/focus.json'))
FX, FZ = FG['x0'], FG['zTop']


def coarse_heights():
    """Đúng cách terrain.gd dựng lưới 30 m (đáy biển thoải theo số ô tới đất gần nhất, 4 hướng)."""
    d = distance_transform_cdt(~LAND, metric='taxicab')
    return np.where(LAND, np.maximum(RAW, 0.0), -np.minimum(.35 + d * 30 * .06, 12.0)).astype(float)


DEM = coarse_heights()

def tri_mix(a, b, c, d, u, v):
    """Nội suy đúng hai tam giác của một ô lưới (terrain.gd)."""
    return np.where(u + v <= 1, a + (b - a) * u + (c - a) * v, d + (c - d) * (1 - u) + (b - d) * (1 - v))


# ---------- mặt đất đang có: lưới 30 m, ô mịn của hai con đường đã làm, mảnh Vườn quốc gia ----------
cat = np.full((T['height'], T['width']), -1, int); CG, CM = [], []
for name in ('coast', 'island'):
    cc = np.fromfile(f'{OUT}/{name}_cells.i16', '<i2').reshape(-1, 2)
    cat[cc[:, 1], cc[:, 0]] = np.arange(len(cc)) + sum(map(len, CG))
    CG.append(np.fromfile(f'{OUT}/{name}_ground.f32', '<f4').reshape(-1, SUB + 1, SUB + 1)); CM.append(np.fromfile(f'{OUT}/{name}_mask.u8', np.uint8).reshape(-1, SUB + 1, SUB + 1, 6))
CG, CM = np.concatenate(CG), np.concatenate(CM)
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
    """Mặt đất trước khi làm đường này. field: kênh của coast_mask thay cho cao độ."""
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




# ---------- tuyến ----------
raw = json.load(open(f'{OUT}/gia_luan_line.json'))
Z_END = 14236.0       # hết đường, bắt đầu bến: từ đây nhựa do scripts/gia_luan.gd vẽ
HW = np.array([q[:2] for q in park['highway']], float); HW = HW[HW[:, 0] < -6250]
A0 = resample(np.array(raw['A'], float), 2.0)
HL = LineString(HW); g = np.array([np.array(HL.interpolate(HL.project(Point(q))).coords[0]) for q in A0])
w = ease(1 - (np.abs(A0[:, 0] - PX0) - 12) / 70)[:, None] * (np.hypot(*(g - A0).T) < 14)[:, None]      # nhập vào đúng tim đường trong mảnh vườn
A0 = A0 * (1 - w) + g * w
k0 = int(np.argmax(A0[:, 0] < PX0 - .3)); s_off = arclen(A0)[k0]
A0 = A0[k0 - 1:]; A0[0] = A0[0] + (A0[1] - A0[0]) * ((PX0 - .3 - A0[0, 0]) / (A0[1, 0] - A0[0, 0]))
WHARF = A0[A0[:, 1] > Z_END - 1]                    # cầu tàu
k = int(np.argmax(A0[:, 1] > Z_END)); A0 = A0[:k + 1]; A0[-1] = A0[-2] + (A0[-1] - A0[-2]) * ((Z_END - A0[-2, 1]) / (A0[-1, 1] - A0[-2, 1]))


class Arm:
    pass


a = ROAD = Arm(); a.name = 'C'
a.C = resample(resample(A0, 2.0, 3.0), STEP); a.S = arclen(a.C); a.N = len(a.C); a.Nl, a.Dr = normals(a.C)
LC = a.S[-1]; SL_ = a.S + s_off       # SL_: mét theo tim đường đã đo (gia_luan_line.json)
# nửa bề rộng mặt nhựa đo trên Esri z18: rừng 6,0 m; đoạn bê tông qua đèo 6,5 m; làng 7,8 m; ven biển 6,5 m
a.half = PchipInterpolator([s_off, s_off + 12, s_off + 90, 3040, 3090, 3480, 3530, 5480, 5560, 6500, 6600, 6800, 7600, 7700, 9300], [3.9, 3.9, 3.02, 3.02, 3.27, 3.27, 3.02, 3.02, 3.9, 3.9, 3.35, 3.3, 3.3, 3.27, 3.35])(SL_)
CONC = ((SL_ > 3070) & (SL_ < 3500)) | ((SL_ > 6810) & (SL_ < 7600))      # mặt bê tông (ảnh vệ tinh: hai đoạn trắng)
SEA_FROM = 7655.0     # từ đây sát biển
Y_SEA = 2.55
KNOTS = [(3560, 23.0), (3480, 24.5), (3330, 30.0), (3210, 32.0), (3110, 29.5), (2990, 25.8)], [(6720, 12.6), (6810, 14.4), (6950, 24.0), (7100, 33.5), (7190, 35.0), (7290, 31.5), (7450, 16.5), (7570, 5.0), (7640, 2.9), (7700, Y_SEA)]
b0, b1 = [float(arclen(A0)[-1] * 0 + LineString(a.C).project(Point(q))) for q in ((-6836, 12289), (-6791, 12392))]      # Cầu Gia Luận (OSM 85682288)
print('dài', round(LC), 'm; lệch gốc', round(s_off, 1), '; cầu', round(b0), round(b1))


def limit(y, top):
    lo, hi = y.copy(), y.copy(); n = len(y)
    for r, o in ((range(1, n), -1), (range(n - 2, -1, -1), 1)):
        for k in r:
            lo[k] = min(lo[k], lo[k + o] + top * STEP); hi[k] = max(hi[k], hi[k + o] - top * STEP)
    return lo, hi


LIFT_PARK = 0.055
ya = float(park_at(PX0, a.C[0, 1])) + LIFT_PARK
side = np.mean([base_at(*(a.C + a.Nl * o).T) for o in (-15, 0, 15)], axis=0)
h = gaussian_filter1d(median_filter(side, 15, mode='nearest'), 40 / STEP, mode='nearest')
for kn in KNOTS:
    q = np.array(sorted(kn)); f = PchipInterpolator(q[:, 0], q[:, 1]); m = (SL_ > q[0, 0]) & (SL_ < q[-1, 0])
    w = ease(np.minimum(SL_ - q[0, 0], q[-1, 0] - SL_) / 60 + .01) * m if q[-1, 0] < 5000 else m * 1.0
    h = h * (1 - w) + np.nan_to_num(f(np.clip(SL_, q[0, 0], q[-1, 0]))) * w
h = np.where(SL_ >= 7700, Y_SEA + .12 * np.sin(SL_ / 97.0) + .1 * np.sin(SL_ / 41.0), h)
for _ in range(3):
    w = ease(1 - (a.S - 6) / 45); h = h * (1 - w) + ya * w
    w = ease(1 - (LC - a.S - 6) / 45); h = h * (1 - w) + 2.5 * w
    lo, hi = limit(h, .10); h = gaussian_filter1d(.8 * lo + .2 * hi, 16 / STEP, mode='nearest')
w = ease(1 - (a.S - 4) / 24); h = h * (1 - w) + ya * w
w = ease(1 - (LC - a.S - 4) / 24); a.y = h * (1 - w) + 2.5 * w
print('   cao', a.y.min().round(2), a.y.max().round(1), 'dốc nhất %.1f %%' % (np.abs(np.diff(a.y) / np.diff(a.S)).max() * 100), 'đầu', a.y[0].round(2), 'cuối', a.y[-1].round(2))

# ---------- bến Gia Luận (khoanh trên Esri z18) ----------
YW = 2.5              # mặt cầu tàu, sân
APP = resample([(-6914.8, 14303.0), (-6918.5, 14312), (-6923.5, 14326), (-6927.0, 14346), (-6927.5, 14370), (-6928.5, 14388), (-6934.5, 14404), (-6945.0, 14417), (-6958, 14430.5), (-6971, 14444), (-6984, 14458), (-6993, 14468.5), (-6999.5, 14476.5)], 2.0, 3.0)
APP_S = arclen(APP)
APP_W = np.interp(APP_S, [0, 14, 30, 55, 85, 110, 130, 150, 190, 215], [3.4, 4.2, 5.5, 6.4, 7.0, 8.0, 9.0, 10.0, 10.5, 11.0])
APP_Y = np.interp(APP_S, [0, 20, 60, 112, 128, 152, 174, 190, 216], [2.5, 2.42, 2.2, 2.05, 1.85, .95, .05, -.75, -1.9]); APP_Y = gaussian_filter1d(APP_Y, 2, mode='nearest')
LOT = Polygon([(-6955, 14264), (-6950, 14251), (-6934, 14243), (-6921, 14236), (-6912, 14234), (-6911, 14312), (-6920, 14312), (-6934, 14303), (-6950, 14300), (-6962, 14298), (-6961, 14276)])
SHORE = Polygon([(-6922, 14311), (-6911, 14311), (-6910.5, 14452), (-6922, 14453), (-6930, 14455), (-6946, 14452), (-6952, 14443), (-6944, 14432), (-6920, 14404), (-6920.5, 14385), (-6920.5, 14345)])
ISLET = Polygon([(-6990, 14427), (-6975, 14431), (-6962, 14420), (-6946, 14404), (-6938, 14388), (-6936, 14370), (-6937, 14342), (-6945, 14326), (-6970, 14327), (-6984, 14333), (-6979, 14355), (-6987, 14385), (-6992, 14402)])
POND = Polygon([(-7047, 12967), (-7036, 12975), (-7020, 12982), (-7006, 12990), (-6989, 12993), (-6985, 12975), (-6993, 12955), (-7008, 12944), (-7028, 12941), (-7043, 12950)])     # ao cạnh đường qua đèo
ROCKS = [(-7178, 14312, 8, 1.2), (-7166, 14309, 6, .9), (-7176, 14268, 6, 1.0), (-7180, 14255, 7, 1.2), (-7170, 14243, 8, 1.2), (-7188, 14226, 9, 1.4), (-7196, 14203, 10, 1.5), (-7182, 14195, 10, 1.3)]       # bãi đá ngầm phía tây

# ---------- tra cứu điểm gần nhất ----------
P1 = resample(a.C, 1.0); S1 = np.linspace(0, LC, len(P1)); Y1 = np.interp(S1, a.S, a.y); H1 = np.interp(S1, a.S, a.half); N1 = normals(P1)[0]
TREE = cKDTree(P1); line = LineString(a.C)


def near(x, z):
    """(khoảng cách tới MÉP nhựa, y, s, chỉ số điểm 1 m)."""
    d, k = TREE.query(np.c_[np.ravel(x), np.ravel(z)])
    return np.maximum(d - H1[k], 0), Y1[k], S1[k], k


def along(r):
    w = (a.half + r)[:, None]; L_, R_ = a.C + a.Nl * w, a.C - a.Nl * w
    return unary_union([Polygon(np.r_[L_[i:i + 26], R_[i:i + 26][::-1]]).buffer(0) for i in range(0, a.N - 1, 25)])


def strip(c, w):
    n, _ = normals(c); w = np.broadcast_to(w, len(c))[:, None]
    return unary_union([Polygon(np.r_[(c + n * w)[i:i + 6], (c - n * w)[i:i + 6][::-1]]).buffer(0) for i in range(0, len(c) - 1, 5)])


WH = strip(WHARF, 3.7); RAMP = strip(APP, APP_W)
SITE = unary_union([LOT, SHORE, ISLET, WH, RAMP])

# ---------- đường nhánh ----------
ROADS = json.load(open(f'{WEB}/data/runtime-map/roads.json'))['roads']
MAIN = {'1573858574', '618212007', '85682288', '85682284', '1376515235', '1376515236', '85682289', '85682286', '342483052', '727563988', '249662078', '1376515242'}
KIND_W = {'secondary': 7.0, 'tertiary': 6.0, 'residential': 4.0, 'unclassified': 4.0, 'service': 3.4, 'track': 2.8}
zone = line.buffer(84); other_ground = shapely.box(PX0, PZ0, PX1, PZ1)
others = {}
for r in ROADS:
    i = r['id'].split(':')[0].replace('way/', '')
    if i in MAIN or r['highway'] not in KIND_W: continue
    p = np.array([q[:2] for q in r['points']], float)
    if len(p) < 2: continue
    g = LineString(p)
    if g.distance(line) > 24 or g.length < 14: continue
    ends = [line.distance(Point(q)) for q in (p[0], p[-1])]
    if min(ends) < 14:
        t = np.array(line.interpolate(line.project(Point(p[0 if ends[0] <= ends[1] else -1]))).coords[0]); p = np.vstack([t, p]) if ends[0] <= ends[1] else np.vstack([p, t])
    part = LineString(resample(p, 4.0, 3.0)).intersection(zone).difference(other_ground)
    for m, q in enumerate(getattr(part, 'geoms', [part])):
        if q.geom_type == 'LineString' and q.length > 12 and q.distance(line) < 24:
            q = np.array(q.coords); q = q if line.distance(Point(q[0])) <= line.distance(Point(q[-1])) else q[::-1]
            surf = str(r.get('surface') or '')
            others[f'{i}:{m}'] = dict(p=resample(q, 4.0), w=KIND_W[r['highway']], asphalt=surf == 'asphalt', dirt=surf in ('unpaved', 'dirt', 'ground', 'sand') or r['highway'] == 'track' and surf != 'concrete')
for o in others.values():
    p = o['p']; e, ym, _, _ = near(p[:, 0], p[:, 1]); s = arclen(p)
    h = gaussian_filter1d(base_at(p[:, 0], p[:, 1]), 5, mode='nearest'); w = ease(e / 45); o['y'] = ym * (1 - w) + h * w
    for k in range(1, len(p)): o['y'][k] = np.clip(o['y'][k], o['y'][k - 1] - .13 * (s[k] - s[k - 1]), o['y'][k - 1] + .13 * (s[k] - s[k - 1]))
print('đường nhánh', {n: round(arclen(o['p'])[-1]) for n, o in others.items()})

# ---------- ô đất 30 m được thay ----------
hb = json.load(open(f'{WEB}/data/runtime-map/buildings.json')); hb = hb['buildings'] if isinstance(hb, dict) else hb
cen = np.array([q['center'] for q in hb], float); he, _, hs, _ = near(cen[:, 0], cen[:, 1])
XX, ZZ = np.meshgrid(W0 + (np.arange(T['width'] - 1) + 1.0) * 30, N0 - (np.arange(T['height'] - 1) + 1.0) * 30)
sel = np.zeros(XX.shape, bool)
bx = (XX > -8500) & (XX < -6250) & (ZZ > 7400) & (ZZ < 14700)
d, _ = TREE.query(np.c_[XX[bx], ZZ[bx]]); pt = shapely.points(XX[bx], ZZ[bx])
ok = (d < 78) | (shapely.distance(pt, SITE) < 62) | (shapely.distance(pt, unary_union([Point(q[:2]) for q in ROCKS])) < 30)
ok &= ~((XX[bx] > PX0) & (XX[bx] < PX1) & (ZZ[bx] > PZ0) & (ZZ[bx] < PZ1))
sel[bx] = ok
sel &= ~((RAW[:-1, :-1] < -9000) & (RAW[1:, :-1] < -9000) & (RAW[:-1, 1:] < -9000) & (RAW[1:, 1:] < -9000) & (DEM[:-1, :-1] < -11.9) & (DEM[1:, 1:] < -11.9))
cells = np.argwhere(sel)
print('ô 30 m thay:', len(cells), 'trong đó đè lên đường xuyên đảo', int((cat[cells[:, 0], cells[:, 1]] >= 0).sum()))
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
H = H0 + np.where(H0 > 32, noise * .5, 0)

# ---------- khu dân cư ----------
a = ROAD
m = he < 42; c = np.array([((np.abs(hs[m] - s) < 60)).sum() for s in a.S])
a.town = (gaussian_filter1d((c >= 4).astype(float), 25 / STEP) > .5) & (SL_ < 7000)
a.wide = a.half - HALF
print('   khu dân cư', round(a.town.sum() * STEP), 'm')
TW = np.interp(S1, a.S, gaussian_filter1d(a.town.astype(float), 6))

# ---------- san nền ----------
de, ym, sm, km = near(X, Z); sr = sm + s_off
sv = np.einsum('ij,ij->i', np.c_[X, Z] - P1[km], N1[km])          # + bên trái (tây), - bên phải (đông)
sea = ((sv < 0) & (sr > SEA_FROM)) | ((sv > 0) & (sr > 7668) & (sr < 7884))      # biển sát đường: phía đông, và cả hai bên đoạn đê chắn đầm
tw = TW[km]
plat = np.where(sea, 1.9, PLAT + 1.4 * tw)
up = 2.6 * (1 - tw) + .5 * tw
up = np.where(((sr > 3040) & (sr < 3600)) | ((sr > 6720) & (sr < 7655)), 1.05, up)       # hai đèo: ảnh vệ tinh cho thấy cây phủ kín tới mép đường, taluy đất chứ không phải vách đá lộ
cut = ym + np.minimum(np.maximum(de - plat, 0) * up, 11.0) + np.maximum(np.maximum(de - plat, 0) - 11.0 / up, 0) * 1.15
fill = ym - np.maximum(de - plat, 0) * np.where(sr > 7560, .85, .62)
floor_ = np.interp(de, [0, 14, 30, 60, 78], [-1.6, -2.4, -4.2, -10.0, -12.0])          # đáy nước cạnh bờ (ESTIMATED)
Hn = np.where(de <= plat, ym - .12, np.where(sea, np.maximum(fill, np.minimum(floor_, H + 0 * H)), np.where(H > ym, np.minimum(H, cut), np.maximum(H, fill))))
gap = (sm > b0 + 30) & (sm < b1 - 30); gl = np.minimum(sm - b0 - 30, b1 - 30 - sm)           # khe dưới Cầu Gia Luận
Hn = np.where(gap & (de < 34), np.minimum(Hn, ym - .25 - np.clip(gl, 0, 9) * .42 * ease((40 - de) / 14)), Hn)
past = (sm < .6) & (((np.c_[X, Z] - a.C[0]) @ a.Dr[0]) < 0)
H = np.where(past, H0, Hn)
for o in others.values():
    p1 = resample(o['p'], 1.5); yy = np.interp(np.linspace(0, 1, len(p1)), np.linspace(0, 1, len(o['y'])), o['y'])
    d, k = cKDTree(p1).query(np.c_[X, Z], distance_upper_bound=40); f = np.isfinite(d); yk = np.zeros_like(d); yk[f] = yy[k[f]]
    pl = o['w'] / 2 + 2.4
    t = np.where(H > yk, np.minimum(H, yk + np.maximum(d - pl, 0) * 1.2), np.maximum(H, yk - np.maximum(d - pl, 0) * .7))
    H = np.where(f & (de > plat) & ~past, np.where(d <= pl, yk - .12, t), H)

# ---------- mặt đất bến ----------
at_site = (Z > 14240) & (X > -7100)
wob = gaussian_filter1d(noise, 1) * .10
dl = lambda g_: shapely.distance(P, g_)
d_app, k_app = cKDTree(APP).query(np.c_[X, Z]); d_app = np.maximum(d_app - APP_W[k_app], 0); y_app = APP_Y[k_app]
inner = lambda g_: shapely.distance(g_.exterior, P) * shapely.contains(g_, P)
land_ = np.maximum.reduce([
    2.5 - .10 - np.maximum(dl(LOT) - 1, 0) * .55,
    np.minimum(1.0 + inner(SHORE) * .35, 1.95) - dl(SHORE) * .42,
    np.minimum(.05 + inner(ISLET) * .10, .95) + wob * 1.6 - dl(ISLET) * .16,
    y_app - .3 - d_app * .30])
land_ = np.where(d_app < .8, y_app - .22, land_)
land_ = np.where((d_app > .8) & (d_app < 6), np.minimum(land_, y_app - .16 + (d_app - .8) * .42), land_)       # đất hai bên không trùm lên mép dốc
land_ = np.maximum(land_, -2.9 - np.clip(dl(SITE) - 9, 0, 45) * .21)         # đáy sâu dần tới -12 m để không thấy mép mảnh đáy
land_ = np.where(shapely.contains(WH.buffer(1.0), P) & (Z > 14312), np.minimum(land_, YW - .9), land_)
hill = ease((14300 - Z) / 16) * ease((-6930 - X) / 14)                 # núi phía tây nam bãi xe: giữ nguyên
H = np.where(at_site, np.maximum(land_, np.where(hill > 0, np.minimum(H, (H - land_) * hill + land_), -99)), H)
dlot = dl(LOT); f = at_site & (dlot < 12); H = np.where(f, np.minimum(H, 2.4 + np.maximum(dlot, 0) * 2.2), H)
for x_, z_, r_, y_ in ROCKS:
    d = np.hypot(X - x_, Z - z_); H = np.where(d < r_ * 2.2, np.maximum(H, y_ + noise * .45 - np.maximum(d - r_ * .6, 0) * .5), H)

dp = shapely.distance(P, POND); f = dp < 40; POND_Y = round(float(np.min(ym[dp < .5])) - 3.2, 2) if (dp < .5).any() else 0.0      # mặt ao thấp hơn đường (ESTIMATED)
ins = shapely.distance(POND.exterior, P) * (dp <= 0)
H = np.where(f & (de > plat), np.where(dp <= 0, POND_Y + .1 - np.minimum(ins * .5, 1.6), np.clip(H, POND_Y + .12 + dp * .05, POND_Y + .5 + dp * .55)), H)

grid0 = np.full((ny, nx), -1, int); grid0[V[:, 0], V[:, 1]] = np.arange(len(V))
cj, ci = np.nonzero(full)
a_, b_, c_, d_ = grid0[cj, ci], grid0[cj, ci + 1], grid0[cj + 1, ci], grid0[cj + 1, ci + 1]
ALLT = np.vstack([np.c_[a_, b_, c_], np.c_[b_, d_, c_]])


def press(shape, level, reach, far):
    """Hạ mọi đỉnh của tam giác chạm `shape` xuống dưới `level`."""
    tri = ALLT[(reach[ALLT].min(1) < far) & np.isfinite(level[ALLT]).all(1)]
    geo = shapely.polygons(np.stack([np.c_[X[tri[:, k]], Z[tri[:, k]]] for k in range(3)], 1))
    shapely.prepare(shape); v = np.unique(tri[shapely.intersects(shape, geo)]); v = v[~on_park[v]]; H[v] = np.minimum(H[v], level[v])


wb = ease(EV / 20)
corridor = 1 - ease((de - plat - 1.5) / 10); wb = np.maximum(wb, np.where(past, 0, corridor))
# Ô 30 m toàn biển ở ngoài mảnh không được vẽ đáy: mép giáp các ô đó phải xuống hẳn -12 m, mép giáp ô có vẽ thì giữ đúng độ cao chung
drawn = (LAND[:-1, :-1] + LAND[:-1, 1:] + LAND[1:, :-1] + LAND[1:, 1:]) > 0
to_cells = lambda m: cKDTree(np.argwhere(np.kron(m[j0 - 3:j1 + 3, i0 - 3:i1 + 3], np.ones((2, 2), bool))) * 15.0 + 7.5 - 90)
def cell_dist(m):
    c_, _ = to_cells(m).query(np.c_[gz[0] - Z, X - gx[0]], p=np.inf); return np.maximum(c_ - 7.5, 0)
open_t = ease(cell_dist(drawn & ~sel) / 40) * (1 - ease(cell_dist(~drawn & ~sel) / 60))
deep = lambda h: np.where(h < -.3, h * (1 - open_t) + np.minimum(h, -12.05) * open_t, h)
H0 = deep(H0); H = deep(H)
H = H0 * (1 - wb) + H * wb
sea4 = np.zeros(sel.shape, bool); L4 = [LAND[:-1, :-1], LAND[:-1, 1:], LAND[1:, :-1], LAND[1:, 1:]]
H = np.where(EV < .01, H0, H)
w = (a.half + 2.75)[:, None]
press(unary_union([Polygon(np.r_[(a.C + a.Nl * w)[q:q + 26], (a.C - a.Nl * w)[q:q + 26][::-1]]).buffer(0) for q in range(0, a.N - 1, 25)]), np.where(EV > .01, ym - .12, np.nan), de, 9)
for o in others.values():
    p1 = resample(o['p'], 1.5); yy = np.interp(np.linspace(0, 1, len(p1)), np.linspace(0, 1, len(o['y'])), o['y'])
    d, k = cKDTree(p1).query(np.c_[X, Z], distance_upper_bound=o['w'] / 2 + 12); lv = np.full(len(X), np.nan); f = np.isfinite(d) & (EV > .01); lv[f] = yy[k[f]] - .12
    press(LineString(o['p']).buffer(o['w'] / 2 + .3), lv, np.where(np.isfinite(d), d, 99), o['w'] / 2 + 6)
press(RAMP.buffer(.4), np.where(at_site, y_app - .16, np.nan), d_app, 6)
press(unary_union([LOT, WH.intersection(shapely.box(-6930, 14200, -6890, 14316))]), np.where(at_site, 2.40, np.nan), dl(LOT), 6)
grid = np.full((ny, nx), np.nan); grid[V[:, 0], V[:, 1]] = H


def ground(x, z):
    x = np.asarray(x, float); z = np.asarray(z, float)
    fi = (x - gx[0]) / (30 / SUB); fj = (gz[0] - z) / (30 / SUB)
    i = np.clip(np.floor(fi).astype(int), 0, nx - 2); j = np.clip(np.floor(fj).astype(int), 0, ny - 2)
    g = tri_mix(grid[j, i], grid[j, i + 1], grid[j + 1, i], grid[j + 1, i + 1], fi - i, fj - j)
    g = np.where(np.isnan(g) | (fi < 0) | (fj < 0) | (fi > nx - 1) | (fj > ny - 1), base_at(x, z), g)
    pk = (x > PX0) & (x < PX1) & (z > PZ0) & (z < PZ1)
    return np.where(pk, park_at(x, z), g)


# ---------- mặt nạ: đá, cát, chỗ trống, pháp tuyến, sân bê tông ----------
mask = np.zeros((ny, nx, 6), np.uint8)
gX, gZ = np.meshgrid(gx, gz)
whole = np.where(np.isnan(grid), base_at(gX, gZ), grid)
dzr, dxr = np.gradient(whole, 30 / SUB); ln = np.sqrt(1 + dxr ** 2 + dzr ** 2)
mask[..., 3] = np.clip(np.round(127.5 - dxr / ln * 127), 0, 255); mask[..., 4] = np.clip(np.round(127.5 - dzr / ln * 127), 0, 255)
rock = np.clip((np.hypot(dzr, dxr) - .75) / .8, 0, 1)[V[:, 0], V[:, 1]]
rock = np.where(sea & (de > 1.0) & (de < 9), np.maximum(rock, .8), rock)                                    # kè đá hộc chân đường
for x_, z_, r_, y_ in ROCKS: rock = np.where(np.hypot(X - x_, Z - z_) < r_ * 1.8, .9, rock)
sand = np.where(at_site & (Z > 14296), ease((1.15 - H) / .7) * .85, 0)
shore_ = (H < .9) & (de > 3) & ~sea; sand = np.maximum(sand, np.where(shore_, ease((.9 - H) / .8) * .7, 0))
mask[V[:, 0], V[:, 1], 0] = rock * 255; mask[V[:, 0], V[:, 1], 1] = sand * 255

# ---------- kiểu từng bên đường ----------
side_u = unary_union([LineString(o['p']).buffer(o['w'] / 2 + 1.0) for o in others.values()])
ang = np.unwrap(np.arctan2(a.Dr[:, 1], a.Dr[:, 0])); a.curv = gaussian_filter1d(np.gradient(ang, a.S), 3); a.side = {}
for sg, key in ((1, 'l'), (-1, 'r')):
    at_ = lambda r: ground(*(a.C + a.Nl * (a.half + r)[:, None] * sg).T)
    g7, g11, g14, g20 = at_(7.0), at_(11.0), at_(14.0), at_(20.0)
    kind = np.zeros(a.N, int)                         # 0 phẳng, 1 vách, 2 vực hoặc biển, 4 khu dân cư, 6 nút giao, 7 cầu
    kind[(g7 - a.y > 1.6) | (g11 - a.y > 3.6)] = 1
    kind[((g14 - a.y < -1.7) | (g7 - a.y < -1.5)) & (kind == 0)] = 2
    kind[a.town & (kind != 1)] = 4
    kind = median_filter(kind, 5, mode='nearest')
    kind[((sg < 0) & (SL_ > SEA_FROM)) | (SL_ > 7664) & (SL_ < 7888)] = 2
    kind[(a.S > b0) & (a.S < b1)] = 7
    mouth = shapely.intersects(side_u, shapely.linestrings(np.stack([a.C + a.Nl * (a.half - .1)[:, None] * sg, a.C + a.Nl * (a.half + 1.5)[:, None] * sg], 1)))
    mouth |= (sg > 0) & (np.abs(a.C[:, 1] - 13740) < 12) & (SL_ > 8000)                                     # sân hai nhà ven biển
    Hf = np.zeros(a.N)
    for k in np.where(kind == 1)[0]:
        hv = 0.0
        for t in np.arange(1.0, 13.0, .5):
            q = a.C[k] + a.Nl[k] * sg * (a.half[k] + 2.4 + .30 * t + 5.0)
            if float(ground(q[0], q[1])) - a.y[k] < t - 1.2: break
            hv = t
        Hf[k] = hv
    Hf = gaussian_filter1d(np.where(mouth, 0, Hf), 1.3); Hf[Hf < 1.2] = 0
    Hf = np.minimum(Hf, np.where((SL_ > SEA_FROM), 7.5, 3.2)); Hf = gaussian_filter1d(Hf, 1.0)
    Hf[np.minimum(a.S, LC - a.S) < 14] = 0
    a.side[key] = dict(kind=kind, mouth=mouth, face=Hf)
    print('  ', key, {n_: round((kind == v).sum() * STEP) for n_, v in dict(phang=0, vach=1, vuc=2, dancu=4, cau=7).items()}, 'vách cao', round(Hf.max(), 1), 'miệng nhánh', int(mouth.sum()))

# ---------- đồ dọc đường ----------
TY = dict(barrier=0, planter=1, bush=2, small=3, marker=4, lamp=5, power=6, wall=7, reed=8, mangrove=9, curve=10, scrub=11)


def at(a, s, off):
    k = np.interp(s, a.S, np.arange(a.N)); i = int(min(k, a.N - 2)); t = k - i
    p = a.C[i] * (1 - t) + a.C[i + 1] * t; n = a.Nl[i] * (1 - t) + a.Nl[i + 1] * t; n = n / np.hypot(*n)
    hw_ = a.half[i] * (1 - t) + a.half[i + 1] * t
    return p + n * (off + np.sign(off) * hw_), a.y[i] * (1 - t) + a.y[i + 1] * t, math.atan2(n[1], n[0]), i if t < .5 else i + 1


PARK_IN = shapely.box(PX0, PZ0, PX1, PZ1).buffer(1)
SOFT = unary_union([along(1.7), SITE.buffer(1)] + [LineString(o['p']).buffer(o['w'] / 2 + 1.2) for o in others.values()]); shapely.prepare(SOFT)
a.items = []
put = lambda t, x, z, y, yaw, sc=1.0, var=0.0: a.items.append((TY[t], x, y, z, yaw, sc, var))
sea_s = SEA_FROM - s_off
for sg, key in ((1, 'l'), (-1, 'r')):
    K, M = a.side[key]['kind'], a.side[key]['mouth']
    s = 6.0
    while s < LC - 4:
        p, yy, yaw, k = at(a, s, sg * .75); kd = K[k]
        if M[k] or M[min(k + 1, a.N - 1)] or kd in (4, 6, 7): s += 1.0; continue
        if kd == 2 and (s > sea_s or abs(a.curv[k]) > 1 / 160 or CONC[k]):          # gờ bê tông sơn đỏ trắng phía biển, phía vực (ảnh: suốt đoạn ven biển)
            q, _, _, _ = at(a, s, sg * (.62 if s > sea_s else .75)); put('barrier', q[0], q[1], yy, yaw); s += 2.12 if s < sea_s else 2.6
        else:                                   # cọc tiêu trắng đầu đỏ
            q, _, _, _ = at(a, s, sg * .72); put('marker', q[0], q[1], float(min(yy, max(ground(*q), yy - .3))), yaw); s += 10.0 if kd != 2 else 5.0
for sg in (1, -1):                              # đèn trong làng
    for s in np.arange(5560.0 - s_off + (20 if sg < 0 else 0), 6480.0 - s_off, 40.0):
        p, yy, yaw, k = at(a, s, sg * 1.75)
        if not a.side['l' if sg > 0 else 'r']['mouth'][k] and a.side['l' if sg > 0 else 'r']['kind'][k] != 1: put('lamp', p[0], p[1], yy - .05, yaw + (math.pi if sg > 0 else 0), 1.0, sg)
s = 40.0; last = -1
while s < LC - 6:                               # cột điện bê tông; đoạn ven biển đứng phía núi
    k = int(np.interp(s, a.S, np.arange(a.N))); kr, kl = a.side['r']['kind'][k], a.side['l']['kind'][k]
    want = (1 if kl != 2 else -1) if s > sea_s else (last if (kr if last < 0 else kl) != 2 else -last); last = want
    sd = a.side['r' if want < 0 else 'l']
    p, yy, yaw, k = at(a, s, want * ((1.45 if s > sea_s else 2.3) if sd['kind'][k] != 1 else 1.6))
    if not sd['mouth'][k] and sd['kind'][k] != 7: put('power', p[0], p[1], max(float(ground(*p)), yy - 1.5), yaw, 1.0, want)
    s += 46.0
for sg, key in ((1, 'l'), (-1, 'r')):           # lau, bụi thấp ven rừng
    K, M = a.side[key]['kind'], a.side[key]['mouth']
    for s in np.arange(8, LC - 6, 1.9):
        p, yy, yaw, k = at(a, s, sg * RNG.uniform(1.7, 6.5))
        if K[k] in (0, 2) and RNG.random() < .55 and not M[k] and not PARK_IN.contains(Point(p)):
            y_ = float(ground(*p))
            if y_ > 1.0: put('reed', p[0], p[1], y_ - .04, RNG.uniform(0, 6.28), RNG.uniform(.45, 1.05))
    for r0, r1, gap_, k0, k1 in ((1.8, 3.2, 1.6, .55, 1.05), (3.4, 7.5, 1.5, 1.0, 1.9), (7.5, 14.0, 1.9, 1.3, 2.4)):
        for s in np.arange(8, LC - 6, gap_):
            p, yy, yaw, k = at(a, s, sg * RNG.uniform(r0, r1))
            if a.town[k] or M[k] or K[k] == 1 and r0 < 7 and a.side[key]['face'][k] > 0 or RNG.random() > .78 or PARK_IN.contains(Point(p)) or shapely.intersects_xy(SOFT, *p): continue
            y_ = float(ground(*p))
            if y_ > 1.0: put('scrub', p[0], p[1], y_ - .1, RNG.uniform(0, 6.28), RNG.uniform(k0, k1))
# cây ngập mặn (khoanh trên Esri z18): trong đầm, dọc chân đường, đảo ở bến
MANG = [(Polygon([(-7240, 13225), (-7222, 13250), (-7200, 13248), (-7188, 13215), (-7205, 13178), (-7232, 13180), (-7242, 13200)]), 2.6, .92), (Polygon([(-7262, 13130), (-7245, 13170), (-7238, 13130), (-7228, 13095), (-7262, 13062), (-7275, 13080)]), 4.5, .55),
        (Polygon([(-7166, 13300), (-7150, 13305), (-7138, 13240), (-7146, 13240), (-7155, 13270)]), 3.4, .6), (Polygon([(-7093, 13500), (-7082, 13500), (-7084, 13455), (-7096, 13460)]), 3.0, .8), (Polygon([(-7102, 13605), (-7088, 13605), (-7080, 13550), (-7096, 13562)]), 3.0, .85),
        (Polygon([(-7101, 13712), (-7090, 13712), (-7090, 13610), (-7098, 13610)]), 4.0, .55)]
MANG.append((ISLET.buffer(3).difference(RAMP.buffer(2.5)), 3.6, .46))
mang = []
for g_, st, pr in MANG:
    x0, z0, x1, z1 = g_.bounds
    for x_ in np.arange(x0, x1, st):
        for z_ in np.arange(z0, z1, st):
            q = np.array([x_, z_]) + RNG.uniform(-.45, .45, 2) * st
            if RNG.random() > pr or not g_.contains(Point(q)): continue
            y_ = float(ground(*q)); mang.append([round(float(q[0]), 1), round(float(q[1]), 1), round(float(RNG.uniform(.55, 1.05)), 2)])
last = -999                                     # biển khúc cua
for k in range(10, a.N - 20):
    if abs(a.curv[k]) > 1 / 80 and a.S[k] - last > 300 and not a.town[k]:
        last = a.S[k]
        for ds, sg in ((-55, -1), (75, 1)):
            s = a.S[k] + ds
            if 40 < s < LC - 20:
                p, yy, yaw, i = at(a, s, sg * 1.35)
                if not a.side['l' if sg > 0 else 'r']['mouth'][i]: put('curve', p[0], p[1], yy - .1, yaw + (math.pi if sg < 0 else 0), 1.0, 1.0 if a.curv[k] * (1 if ds < 0 else -1) > 0 else 0.0)

# ---------- nhà ----------
road_u = unary_union([along(1.7), RAMP.buffer(1), WH.buffer(1)] + [LineString(o['p']).buffer(o['w'] / 2 + .6) for o in others.values()]); shapely.prepare(road_u)
taken = {b['id'] for n in ('coast', 'island') for b in json.load(open(f'{OUT}/{n}_buildings.json'))['buildings']} | {q['id'] for q in json.load(open(f'{OUT}/focus_layers.json'))['buildings']}
kept, kbox, solid = [Point(0, 0).buffer(.1)], [(0, 0, 0, 0)], road_u; n_coast = 1
cand = []
for n in np.where(he < 90)[0]:
    b = hb[n]
    if b['id'] in taken or cen[n][1] > Z_END: continue        # nhà ở bến dựng riêng (scripts/gia_luan.gd)
    x, z = cen[n]
    if PX0 - 6 < x < PX1 + 6 and PZ0 - 6 < z < PZ1 + 6: continue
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
print('nhà:', len(houses), 'bỏ', why, '')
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
elif os.path.exists(f'{OUT}/gia_luan_buildings.json'):   # không có ảnh: giữ màu mái đã đo lần trước
    roofs = {b['id']: [int(b['roofSat'][i:i + 2], 16) for i in (1, 3, 5)] for b in json.load(open(f'{OUT}/gia_luan_buildings.json'))['buildings'] if b.get('roofSat')}
HO = []
for b, q in houses:
    r = np.array(shapely.geometry.polygon.orient(q, 1).exterior.coords)[:-1]; fr = (sum(map(ord, b['id'])) * 7919 % 1000) / 1000; area = q.area
    e = dict(id=b['id'], name=b.get('name'), category=None, buildingType=None, tourism=None, amenity=None, roofType=None, roofMaterial=None, facadeColor=None, polygons=[[np.round(r, 2).tolist()]], levels=b.get('levels'), heightMeters=b.get('heightMeters'))
    for f in ('category', 'buildingType', 'tourism', 'amenity', 'shop', 'roofType', 'facadeColor'):
        if b.get(f): e[f] = b[f]
    if not b.get('levels') and not b.get('heightMeters'):     # nhà làng: phần lớn 1-2 tầng (ảnh vệ tinh, bóng đổ), ESTIMATED
        fl = 1 if area < 45 or area > 300 or fr < .55 else (2 if fr < .93 else 3)
        e['heightMeters'] = [4.0, 7.0, 10.2][fl - 1]; e['heightStatus'] = 'ESTIMATED'
    c = roofs.get(b['id'])
    if c and (max(c) < 75 or c[1] > max(c[0], c[2]) + 4): c = None      # bóng râm hoặc tán cây che mái
    if c:
        e['roofSat'] = '#%02x%02x%02x' % tuple(c)
        if c[0] > c[1] + 18 and area < 260: e['hip'] = True
    elif area < 90 and fr < .5: e['hip'] = True
    HO.append(e)

# ---------- cây ----------
occ = unary_union([along(2.6), road_u, POND.buffer(3), SITE.buffer(1.0)] + [LineString(o['p']).buffer(o['w'] / 2 + 2) for o in others.values()] + [q.buffer(2.5) for q in kept[1:]])
shapely.prepare(occ)
yards = []
for q in kept[n_coast:]:
    c = q.centroid; d0 = line.distance(q); yards.append(q.buffer(2.2, join_style=2))
    if d0 < 26:
        yards.append(LineString([(c.x, c.y), line.interpolate(line.project(c)).coords[0]]).buffer(min(5.0, math.sqrt(q.area) * .45), cap_style=2))
yard_u = unary_union(yards); shapely.prepare(yard_u)
yv = np.clip(1 - shapely.distance(yard_u, P) / 3.75, 0, 1); yv = np.where(at_site, 0, yv)
gy_, gx_ = np.gradient(grid, 3.75); steep = np.nan_to_num(np.hypot(gx_, gy_), nan=0.0)[V[:, 0], V[:, 1]]
COVER = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gia_luan_cover.npz'))['cover'][::-1].astype(float) / 255   # đọc từ ảnh vệ tinh: tán cây, đất/ruộng khô, có dữ liệu


def cover(x, z):
    i = np.clip(((np.asarray(x, float) + 8550) / 3.75).astype(int), 0, COVER.shape[1] - 1); j = np.clip(((np.asarray(z, float) - 7050) / 3.75).astype(int), 0, COVER.shape[0] - 1)
    return COVER[j, i, 0], COVER[j, i, 1], COVER[j, i, 2] > .9


_, dryv, _ = cover(X, Z)                        # ruộng, vườn, đất trống ngả nâu ô liu theo ảnh vệ tinh
mask[..., 1][V[:, 0], V[:, 1]] = np.maximum(mask[..., 1][V[:, 0], V[:, 1]], np.where((de < 1.5) | (H < 1.5), 0, dryv * ease((34 - H) / 8 + .3) * 118))
yv = yv * (1 - ease((steep - .22) / .16))      # lối vào nhà băng qua sườn dốc: để cỏ, không trải bê tông lên sườn
mask[..., 5][V[:, 0], V[:, 1]] = yv * 255
clr = np.zeros((ny, nx), bool); clr[V[:, 0], V[:, 1]] = shapely.contains_xy(occ, X, Z) | (yv > .4) | (H < 1.0)
mask[..., 2] = clr * 255
OUTC = np.empty((len(cells), SUB + 1, SUB + 1), '<f4'); OUTM = np.empty((len(cells), SUB + 1, SUB + 1, 6), np.uint8)
for n, (j, i) in enumerate(cells - [j0, i0]):
    s = np.s_[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1]; OUTC[n] = grid[s]; OUTM[n] = mask[s]
assert not np.isnan(OUTC).any()
cells[:, ::-1].astype('<i2').tofile(f'{OUT}/gia_luan_cells.i16'); OUTC.tofile(f'{OUT}/gia_luan_ground.f32'); OUTM.tofile(f'{OUT}/gia_luan_mask.u8')

TR = []
for r0, r1, st in ((2.8, 58, 6.2), (58, 150, 9.5), (150, 280, 15.0)):
    x0, z0 = P1.min(0) - r1; x1, z1 = P1.max(0) + r1
    a_, b_ = np.meshgrid(np.arange(x0, x1, st), np.arange(z0, z1, st)); a_ = (a_ + RNG.uniform(-.45, .45, a_.shape) * st).ravel(); b_ = (b_ + RNG.uniform(-.45, .45, b_.shape) * st).ravel()
    d, k = TREE.query(np.c_[a_, b_], distance_upper_bound=r1 + 5); f = np.isfinite(d); a_, b_, d, k = a_[f], b_[f], d[f] - H1[k[f]], k[f]
    f = (d >= r0) & (d < r1); TR.append(np.c_[a_[f], b_[f], d[f], k[f]])
TR = np.vstack(TR); tx, tz, td, tk = TR[:, 0], TR[:, 1], TR[:, 2], TR[:, 3].astype(int)


def cell_in(x, z):
    i, j, _, _ = cell_of(x, z); return sel[j, i]


g = ground(tx, tz); sl = np.hypot(ground(tx + 3, tz) - ground(tx - 3, tz), ground(tx, tz + 3) - ground(tx, tz - 3)) / 6
ring = (tx > PX0 - 420) & (tx < PX1 + 420) & (tz > PZ0 - 420) & (tz < PZ1 + 420)       # vành rừng quanh vườn đã có cây (national_park.py)
okt = (g > 2.0) & (sl < 2.4) & ~shapely.contains_xy(occ, tx, tz) & (~ring | cell_in(tx, tz)) & ~((tx > PX0 - 2) & (tx < PX1 + 2) & (tz > PZ0 - 2) & (tz < PZ1 + 2))
IL = json.load(open(f'{OUT}/island_line.json')); d_isl = shapely.distance(shapely.points(tx, tz), LineString(IL['B'])); okt &= d_isl > td + H1[tk]      # gần nhánh Hiền Hào hơn: rừng của đường xuyên đảo
relief = np.maximum(coarse_at(tx, tz) - 26, 0)
forest = ((S1[tk] + s_off < 5300) | (S1[tk] + s_off > 6560)) * 1.0
prob = np.clip(np.maximum(relief / 12, forest * .9), .10, 1.0) * (1 - .75 * TW[tk] * (td < 66))
can_, _, seen = cover(tx, tz); prob = np.where(seen, ease((can_ - .12) / .6), prob)      # trong tầm đo: cây đứng đúng chỗ ảnh vệ tinh thấy tán
okt &= RNG.random(len(tx)) < prob
sv_ = np.einsum('ij,ij->i', np.c_[tx, tz] - P1[tk], N1[tk])
fh = np.where(sv_ > 0, np.interp(S1, a.S, a.side['l']['face'])[tk], np.interp(S1, a.S, a.side['r']['face'])[tk]); okt &= td > 3.4 + .30 * fh + np.where(fh > 1, 1.2, 0)
sc = np.clip(RNG.normal(.95, .2, len(tx)), .55, 1.4) * np.where(td < 9, .72, 1.0) * (1 - .3 * TW[tk] * (td < 70) * (relief < 6))
np.c_[tx, tz, sc][okt].astype('<f4').tofile(f'{OUT}/gia_luan_trees.f32')
print('cây', int(okt.sum()))

# ---------- luống rau trong vườn cạnh nhà dân (vị trí theo mảng đất khô trên ảnh vệ tinh; loại cây là trang trí) ----------
beds, nbed = [], 0
for s in np.arange(30, LC - 30, 9.0):
    for sg in (1, -1):
        p, _, _, k = at(a, s, sg * RNG.uniform(8, 38))
        if not a.town[k] or len(beds) > 60 or RNG.random() < .25: continue
        t = a.Dr[k]; nn = np.array([-t[1], t[0]]); L_, W_ = RNG.uniform(9, 17), RNG.uniform(5, 9)
        box = Polygon([p + t * u * W_ / 2 + nn * v * L_ / 2 for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        if box.intersects(occ) or box.intersects(yard_u) or any(box.buffer(1).intersects(q) for q in beds): continue
        qx, qz = np.array(box.exterior.coords)[:4].T
        if np.ptp(ground(qx, qz)) > .7 or cover(qx, qz)[1].mean() < .28 or not cell_in(qx, qz).all(): continue
        beds.append(box)
        for u in np.arange(-W_ / 2 + .5, W_ / 2 - .3, 1.25):
            for v in np.arange(-L_ / 2 + .4, L_ / 2 - .2, .95):
                q = p + t * (u + RNG.uniform(-.1, .1)) + nn * v; a.items.append((TY['scrub'], q[0], float(ground(*q)) - .04, q[1], RNG.uniform(0, 6.28), RNG.uniform(.30, .44), 0.0)); nbed += 1
if beds:
    trees = np.c_[tx, tz, sc][okt]; trees = trees[~shapely.contains_xy(unary_union(beds).buffer(1.2), trees[:, 0], trees[:, 1])]; trees.astype('<f4').tofile(f'{OUT}/gia_luan_trees.f32')
print('luống rau', len(beds), '; đồ dọc đường', {t: sum(1 for i in a.items if i[0] == v) for t, v in TY.items()})

# ---------- bỏ cây trùng ở chỗ nối với vườn và nhánh Hiền Hào ----------
ct = np.fromfile(f'{OUT}/island_trees.f32', '<f4').reshape(-1, 3); q = ct[:, :2].astype(float)
e, _, _, k = near(q[:, 0], q[:, 1]); bad = (e < 280) & (shapely.distance(shapely.points(q), LineString(IL['B'])) > e + H1[k] + .5) & (q[:, 0] < PX0) | shapely.contains_xy(occ, q[:, 0], q[:, 1]); ct[~bad].tofile(f'{OUT}/island_trees.f32')
pl = np.fromfile(f'{OUT}/national_park_plants.f32', '<f4').reshape(-1, 6); px, pz = pl[:, 0].astype(float), -pl[:, 2].astype(float)
bad_p = ((px < PX0) | (px > PX1) | (pz < PZ0) | (pz > PZ1)) & cell_in(px, pz); pl[~bad_p].tofile(f'{OUT}/national_park_plants.f32')
print('bỏ ở chỗ nối: cây đường xuyên đảo', int(bad.sum()), 'cây vành vườn', int(bad_p.sum()))

# ---------- ghi ----------
SR = []; core = along(-.35)
for n, o in others.items():
    ls = LineString(o['p']); rest = ls.difference(core)
    for m, q in enumerate(q for q in getattr(rest, 'geoms', [rest]) if q.geom_type == 'LineString' and q.length > 8):
        p = np.array(q.segmentize(4.0).coords); yy = np.interp([ls.project(Point(v)) for v in p], arclen(o['p']), o['y'])
        SR.append(dict(id=f'way/{n}/{m}', w=o['w'], asphalt=o['asphalt'], dirt=o['dirt'], branch=False, p=np.round(np.c_[p, yy], 2).ravel().tolist()))
sd = a.side
arm = dict(name='C', step=STEP, half=HALF, length=round(float(LC), 1), main=np.round(np.c_[a.C, a.y], 3).ravel().tolist(), curve=np.round(a.curv, 5).tolist(), wide=np.round(a.wide, 3).tolist(), slab=CONC.astype(int).tolist(),
           town=a.town.astype(int).tolist(), focus=[0] * a.N, new=0, paint=1, bridge=[round(b0, 1), round(b1, 1)],
           kindL=sd['l']['kind'].tolist(), kindR=sd['r']['kind'].tolist(), mouthL=sd['l']['mouth'].astype(int).tolist(), mouthR=sd['r']['mouth'].astype(int).tolist(), faceL=np.round(sd['l']['face'], 2).tolist(), faceR=np.round(sd['r']['face'], 2).tolist())
wet = shapely.contains(POND.buffer(2.0), shapely.points([i[1] for i in a.items], [i[3] for i in a.items]))
a.items = [i for i, w_ in zip(a.items, wet) if not w_]            # không có bụi cây mọc giữa ao
print('bỏ đồ rơi vào ao:', int(wet.sum()))
np.array(a.items, '<f4').tofile(f'{OUT}/gia_luan_items_c.f32')
json.dump(dict(note='Đường vườn quốc gia - Gia Luận, tools/gia_luan_road.py. Tim đường OSM + Esri z18; cao độ, taluy, đồ dọc đường: ESTIMATED/trang trí.', set='gia_luan', arms=[arm], side=SR, junctions=[]), open(f'{OUT}/gia_luan_road.json', 'w'), ensure_ascii=False, separators=(',', ':'))
json.dump(dict(note='Nhà dọc đường Gia Luận: footprint OSM/Overture; số tầng ESTIMATED; màu mái đo trên Esri.', buildings=HO), open(f'{OUT}/gia_luan_buildings.json', 'w'), ensure_ascii=False, separators=(',', ':'))
r2 = lambda g_: np.round(np.array(g_.exterior.coords)[:-1], 2).tolist()
json.dump(dict(note='Bến phà Gia Luận, tools/gia_luan_road.py. Khoanh trên Esri z18; cao độ ESTIMATED.', deck=YW, wharf=np.round(resample(np.vstack([a.C[-1], WHARF[1:]]), 4.0), 2).tolist(), app=np.round(np.c_[APP, APP_W, APP_Y], 3).tolist(), lot=r2(LOT), shore=r2(SHORE), islet=r2(ISLET), mangroves=mang, pond=dict(ring=r2(POND.buffer(1.5)), y=POND_Y),
               places=[dict(id='ben-gia-luan', name='Bến phà Gia Luận', type='ferry', source='OSM + Esri + ảnh khách chụp', game=[-6925.6, 14366.0], look=[-6929.0, 14392.0]),
                       dict(id='cau-tau-gia-luan', name='Cầu tàu Gia Luận', type='ferry', source='OSM + Esri + ảnh khách chụp', game=[-6908.6, 14436.0], look=[-6908.9, 14470.0]),
                       *[dict(id=i, name=n, type='road', source='OSM Đường Hùng Sơn + Esri', game=np.round(at(a, s_ - s_off, 0)[0], 1).tolist(), look=np.round(at(a, s_ + 30 - s_off, 0)[0], 1).tolist()) for i, n, s_ in (('duong-bien-gia-luan', 'Đường sát biển ra bến Gia Luận', 8060.0), ('lang-gia-luan', 'Làng Gia Luận', 6330.0))]]), open(f'{OUT}/gia_luan.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print({f: os.path.getsize(f'{OUT}/{f}') for f in sorted(os.listdir(OUT)) if f.startswith('gia_luan')})
