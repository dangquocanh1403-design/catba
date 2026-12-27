#!/usr/bin/env python3
"""Đường ven biển Cát Bà (ĐT.356): Phố Hà Sen -> Áng Sỏi -> Xuân Đám -> Hiền Hào -> Phù Long -> ngã ba Cái Viềng.

Chạy ở thư mục gốc dự án (có public/ của bản web và godot/): python3 godot/tools/coast_road.py [thư mục ảnh Esri]
Ghi: data/coast_road.json, coast_cells.i16, coast_ground.f32, coast_mask.u8, coast_items.f32, coast_trees.f32.
Không đụng mảnh 5 m (focus): chỉ thay các ô 30 m dọc đường, nên chạy lúc nào cũng được, sau hay trước các bước nướng khác.

Tim đường: OSM (bản sống 2026-12-26), dời theo mặt đường thật trên ảnh Esri z18 2026-01 (data/coast_shift.json, tools/coast_shift.py).
Mặt cắt: báo catba.com.vn, nguoiquansat.vn 19/04/2026 (mặt nhựa 12 m, hè 3 m mỗi bên trong khu dân cư).
Ba chòi vọng cảnh, đảo tròn Xuân Đám, bệ đỗ xe: đo trên Esri z18 (2026-01) + nút OSM. Trạm xe buýt: nút OSM.
ESTIMATED: mọi cao độ (DEM 30 m làm mịn), vách taluy, chỗ đặt rào, bồn hoa, cột, cọc, cây (theo kiểu trong ảnh, không phải kiểm kê).
"""
import json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d, distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree
import shapely
from shapely.geometry import Polygon, LineString, Point, MultiPolygon, shape
from shapely.ops import unary_union

ROOT = os.getcwd()
WEB = os.environ.get('WEB_DATA', os.path.join(ROOT, 'public'))
OUT = os.path.join(ROOT, 'godot', 'data')
SUB = 8
HALF = 6.0            # nửa mặt nhựa
END = (-13697.3, 9425.39)  # điểm nối với bến phà Cái Viềng (luồng khác dựng tiếp)
RNG = np.random.default_rng(356)

man = json.load(open(f'{OUT}/manifest.json'))
T = man['terrain']
DEM = np.fromfile(f'{OUT}/elevation.f32', '<f4').reshape(T['height'], T['width'])
W0, N0 = T['origin']
LAND = DEM > -9000


def coarse_heights():
    """Đúng cách terrain.gd dựng lưới 30 m (đáy biển thoải theo số ô tới đất gần nhất, 4 hướng)."""
    from collections import deque
    dist = np.where(LAND, 0, -1).astype(int)
    q = deque(map(tuple, np.argwhere(LAND)))
    H, W = LAND.shape
    while q:
        j, i = q.popleft()
        for dj, di in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            a, b = j + dj, i + di
            if 0 <= a < H and 0 <= b < W and dist[a, b] == -1:
                dist[a, b] = dist[j, i] + 1
                if dist[a, b] < 16:
                    q.append((a, b))
    h = np.maximum(DEM, 0.0).astype(float)
    sea = np.where(dist < 0, -12.0, -np.minimum(0.35 + dist * 30 * 0.06, 12.0))
    return np.where(LAND, h, sea)


CH = coarse_heights()


def coarse_at(x, z):
    fi = (np.asarray(x, float) - W0) / 30 - 0.5
    fj = (N0 - np.asarray(z, float)) / 30 - 0.5
    i = np.clip(np.floor(fi + 1e-9).astype(int), 0, T['width'] - 2)
    j = np.clip(np.floor(fj + 1e-9).astype(int), 0, T['height'] - 2)
    tx, tz = fi - i, fj - j
    a, b, c, d = CH[j, i], CH[j, i + 1], CH[j + 1, i], CH[j + 1, i + 1]
    return np.where(tx + tz <= 1, a + (b - a) * tx + (c - a) * tz, d + (c - d) * (1 - tx) + (b - d) * (1 - tz))


def smooth_h(x, z, r=14.0):
    s = 0
    for a, b in ((0, 0), (r, 0), (-r, 0), (0, r), (0, -r)):
        s = s + np.maximum(coarse_at(x + a, z + b), 0)
    return s / 5


ROADS = {r['id'].split(':')[0].replace('way/', ''): r for r in json.load(open(f'{WEB}/data/runtime-map/roads.json'))['roads']}


def pts(i):
    return np.array([p[:2] for p in ROADS[i]['points']], float)


def resample(p, step, sigma=0.0, keep=True):
    p = np.asarray(p, float)
    p = p[np.r_[True, np.hypot(*np.diff(p, axis=0).T) > 0.05]]
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    n = max(2, int(round(d[-1] / step)) + 1)
    s = np.linspace(0, d[-1], n)
    q = np.c_[np.interp(s, d, p[:, 0]), np.interp(s, d, p[:, 1])]
    if sigma > 0 and n > 6:
        g = gaussian_filter1d(q, sigma / (d[-1] / (n - 1)), axis=0, mode='nearest')
        if keep:  # giữ nguyên hai đầu
            w = np.clip(np.minimum(s, d[-1] - s) / (sigma * 3), 0, 1)[:, None]
            g = q * (1 - w) + g * w
        q = g
    return q


def arclen(p):
    return np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]


def normals(p):
    d = np.gradient(p, axis=0)
    d /= np.maximum(np.hypot(*d.T), 1e-9)[:, None]
    return np.c_[-d[:, 1], d[:, 0]], d   # +: bên trái hướng đi (tọa độ game, z = bắc)


# ---------- tim đường chính ----------
CHAIN = ['1414688783', '896375788', '1036702840', '776799117', '1110125245', '1110125247', '1414688782r', '1110159462',
         '1110125239', '1110159503', '160415586', '1111256448', '62343799', '314485133', '314485132']


def build_chain():
    cur = pts('1414688783')
    out = [cur]
    for i in CHAIN[1:]:
        ring = i.endswith('r')
        p = pts(i.rstrip('r'))
        e = out[-1][-1]
        if ring:
            nxt = pts('1110159462')
            tgt = min((nxt[0], nxt[-1]), key=lambda q: np.min(np.hypot(*(p - q).T)))
            a = int(np.argmin(np.hypot(*(p - e).T))); b = int(np.argmin(np.hypot(*(p - tgt).T)))
            p = p[a:b + 1] if a <= b else p[b:a + 1][::-1]
        elif math.dist(p[0], e) > math.dist(p[-1], e):
            p = p[::-1]
        assert math.dist(p[0], e) < 3, (i, p[0], e)
        out.append(p)
    c = np.vstack(out)
    k = int(np.argmin(np.hypot(c[:, 0] - END[0], c[:, 1] - END[1])))
    return c[:k + 1]


raw = build_chain()
STEP = 4.0
C = resample(resample(raw, 2.0, 5.0), STEP)
S = arclen(C)
N = len(C)
Nl, Dr = normals(C)
# ---------- độ lệch theo ảnh vệ tinh ----------
# OSM lệch mặt đường thật trên ảnh Esri (nhất là khúc vòng mới 130-620 m): dời tim đường theo data/coast_shift.json.
if os.path.exists(f'{OUT}/coast_shift.json'):
    sh = np.array(json.load(open(f'{OUT}/coast_shift.json'))['shift'])
    C = resample(resample(C + Nl * np.interp(S, sh[:, 0], sh[:, 1])[:, None], 2.0, 6.0), STEP)
    S = arclen(C); N = len(C); Nl, Dr = normals(C)
# Ngã ba bắc Xuân Đám: OSM bẻ góc bán kính 14 m, ngoài thật là khúc cua rộng (Esri z18) nên làm tròn tới khoảng 36 m.
T9 = lambda q: np.array(q, float) * [.35, -.35] + [-7440.0, 4305.0]      # điểm ảnh Esri z18 (0,35 m) -> mét, ngã ba bắc Xuân Đám
T12 = lambda q: np.array(q, float) * [.35, -.35] + [-8475.0, 5806.0]     # ngã ba Hiền Hào
k = int(np.argmin(np.hypot(*(C - T9([(310, 330)])[0]).T)))
w = np.clip((85 - np.abs(S - S[k])) / 40, 0, 1)[:, None]
C = resample(gaussian_filter1d(C, 6.5, axis=0, mode='nearest') * w + C * (1 - w), STEP)
S = arclen(C); N = len(C); Nl, Dr = normals(C)
S0 = S
print('tuyến chính', round(S[-1]), 'm,', N, 'mặt cắt; lệch tim OSM tối đa', round(max(LineString(raw).distance(Point(q)) for q in C[::5]), 2))

# Đoạn hai chiều có dải phân cách giữa (ảnh Esri 2026-01): hai mặt nhựa 8,5 m, dải giữa 3,5 m. wide = phần rộng thêm mỗi bên.
DUAL = [S[np.argmin(np.hypot(C[:, 0] - a, C[:, 1] - b))] for a, b in ((-1161.6, 1107.8), (-1717.3, 1332.9))]
WIDE = 4.25
wide = np.clip(np.minimum(S - DUAL[0], DUAL[1] - S) / 45, 0, 1); wide = WIDE * wide * wide * (3 - 2 * wide)
print('dải phân cách', np.round(DUAL))

# ---------- vùng đất nước ----------
def rings(path, pick):
    out = []
    ox, oz = man['originUtm']
    for f in json.load(open(path))['features']:
        if not pick(f['properties']) or f['geometry']['type'] not in ('Polygon', 'MultiPolygon'):
            continue
        g = f['geometry']['coordinates']
        for poly in ([g] if f['geometry']['type'] == 'Polygon' else g):
            rr = []
            for r in poly:
                a = np.array(r)[:, :2]
                rr.append(np.c_[a[:, 0] - ox, a[:, 1] - oz])   # tệp đã ở EPSG:32648
            pg = Polygon(rr[0], rr[1:])
            out.append(pg if pg.is_valid else pg.buffer(0))
    return out


G = f'{WEB}/geodata/processed'
line = LineString(C)
dual_line = LineString(C[wide > .1])


def along(r):
    """Dải r mét tính từ tim, cộng phần rộng thêm ở đoạn hai chiều."""
    k = np.where(wide > .05)[0]
    return unary_union([line.buffer(r), Polygon(np.r_[(C + Nl * (r + wide)[:, None])[k], (C - Nl * (r + wide)[:, None])[k][::-1]]).buffer(0)])


near = line.buffer(260)
island = unary_union(rings(f'{G}/island_boundary.geojson', lambda p: True)).intersection(near.buffer(200))
water = unary_union([p for p in rings(f'{G}/natural_features.geojson', lambda p: p.get('natural') == 'water') if p.distance(line) < 70 and p.area < 6e5]).intersection(line.buffer(620))   # cả hồ, không chỉ phần sát đường
wet = unary_union([p for p in rings(f'{G}/natural_features.geojson', lambda p: p.get('natural') == 'wetland') if p.intersects(near)] or [Point(0, 0).buffer(.1)]).intersection(near)
beach = unary_union([p for p in rings(f'{G}/natural_features.geojson', lambda p: p.get('natural') == 'beach') if p.intersects(near)] or [Point(0, 0).buffer(.1)])
print('mặt nước', round(water.area), 'm2, đầm lầy', round(wet.area), 'bãi', round(beach.area))

# Đầm nuôi hai bên đường đắp Phù Long: OSM thiếu, khoanh theo Esri z17 (tọa độ game).
PONDS = [
    [(-10320, 8240), (-10395, 8250), (-10520, 8240), (-10740, 8210), (-10740, 7760), (-10480, 7660), (-10250, 7640), (-10262, 7672)],
    [(-10248, 7630), (-10600, 7612), (-10590, 7560), (-10330, 7470), (-10180, 7400), (-10150, 7420)],
    [(-10370, 8150), (-10265, 8195), (-10262, 8040), (-10310, 7995), (-10330, 7990)],
    [(-10320, 7945), (-10210, 7940), (-10110, 7880), (-10100, 7700), (-10080, 7560), (-10060, 7420), (-10115, 7420), (-10220, 7600), (-10290, 7800)],
    [(-13300, 8790), (-13265, 8730), (-13205, 8780), (-13330, 9010), (-13400, 9080), (-13480, 9090)],
]
# Bãi cát sát đường, khoanh theo Esri z18: Hiền Hào; bãi cạnh Woodstock (Xuân Đám).
SANDS = [
    [(-8606, 5598), (-8560, 5601), (-8520, 5594), (-8470, 5577), (-8420, 5557), (-8380, 5522), (-8351, 5482), (-8349, 5464), (-8364, 5468), (-8400, 5506), (-8450, 5541), (-8510, 5566), (-8570, 5580), (-8605, 5586)],
    [(-5390, 2170), (-5370, 2250), (-5330, 2330), (-5270, 2400), (-5200, 2440), (-5120, 2480), (-5060, 2490), (-5060, 2478), (-5110, 2462), (-5180, 2415), (-5240, 2370), (-5290, 2310), (-5340, 2230), (-5375, 2160)],
]
beach = unary_union([beach] + [Polygon(p).buffer(0) for p in SANDS])
ponds = unary_union([Polygon(p).buffer(0) for p in PONDS])
# Hai vũng nước hai bên khúc vòng đầu tuyến và lạch chui dưới cầu Phù Long (khoanh trên Esri z18).
ponds = unary_union([ponds, Polygon([(-618, 1315), (-600, 1307), (-585, 1312), (-573, 1335), (-560, 1362), (-548, 1385), (-560, 1400), (-580, 1385), (-600, 1365), (-618, 1340)]).buffer(0),
                     Polygon([(-655, 1195), (-630, 1190), (-615, 1235), (-617, 1248), (-630, 1244)]).buffer(0)])
creek = Polygon([(-12308, 8440), (-12300, 8395), (-12306, 8368), (-12303, 8345), (-12290, 8338), (-12280, 8325), (-12277, 8290), (-12270, 8240), (-12262, 8195), (-12236, 8195), (-12243, 8240),
                 (-12246, 8290), (-12246, 8330), (-12235, 8343), (-12204, 8352), (-12204, 8362), (-12240, 8366), (-12255, 8372), (-12262, 8400), (-12270, 8440)]).buffer(2).buffer(-2)
water = unary_union([unary_union([water, ponds]).difference(along(HALF + 3.0)), creek])
sea = near.difference(island)

# ---------- cao độ dọc tim ----------
h = smooth_h(C[:, 0], C[:, 1])
h = np.where(coarse_at(C[:, 0], C[:, 1]) < 0, 2.8, h)
from scipy.ndimage import median_filter
h = median_filter(h, 15, mode='nearest')
y = gaussian_filter1d(np.maximum(h, 2.9), 70 / STEP, mode='nearest')
fg = json.load(open(f'{OUT}/focus.json'))
gs = np.fromfile(f'{OUT}/ground_surface.f32', '<f4').reshape(fg['nz'], fg['nx'])
FZ = fg['zTop']
FX = fg['x0']
FE = FX + (fg['nx'] - 1) * fg['step']


def focus_y(x, z):
    fi = (x - FX) / 5; fj = (FZ - z) / 5
    i = int(fi); j = int(fj); a = fi - i; b = fj - j
    return float(gs[j, i] * (1 - a) * (1 - b) + gs[j, i + 1] * a * (1 - b) + gs[j + 1, i] * (1 - a) * b + gs[j + 1, i + 1] * a * b)


def pin(y, S, s0, v, r):
    w = np.clip(1 - np.abs(S - s0) / r, 0, 1); w = w * w * (3 - 2 * w)
    return y * (1 - w) + v * w


in_focus = (C[:, 1] < FZ - 1) & (C[:, 0] > FX)
y = pin(y, S, 0, focus_y(*C[0]), 160)
y = pin(y, S, S[-1], 3.0, 240)
RB = np.array([-6695.0, 2826.0])          # đảo tròn Xuân Đám, tâm đo trên Esri
srb = S[np.argmin(np.hypot(*(C - RB).T))]


def limit_grade(y, top=0.07):
    """Hạ chỗ cao cho tới khi dốc dọc không vượt mức."""
    y = y.copy()
    for r, o in ((range(1, N), -1), (range(N - 2, -1, -1), 1)):
        for k in r:
            y[k] = min(y[k], y[k + o] + top * STEP)
    return y


y = np.maximum(gaussian_filter1d(limit_grade(y), 24 / STEP, mode='nearest'), 2.8)
yrb = float(y[np.argmin(np.hypot(*(C - RB).T))])   # đảo tròn nằm ngang
w = np.clip(1 - np.maximum(np.abs(S - srb) - 90, 0) / 260, 0, 1); w = w * w * (3 - 2 * w)
y = gaussian_filter1d(limit_grade(y * (1 - w) + yrb * w), 16 / STEP, mode='nearest')
yrb = float(y[np.argmin(np.hypot(*(C - RB).T))])
for k in np.where(in_focus)[0]:
    y[k] = focus_y(*C[k])
kf = np.where(in_focus)[0].max()
for k in range(kf + 1, kf + 21):
    t = (k - kf) / 21; t = t * t * (3 - 2 * t)
    y[k] = y[kf] * (1 - t) + y[k] * t
y[-1] = 3.0
grade = np.diff(y) / np.diff(S)
print('đảo tròn cao', round(yrb, 2), 'chênh', round(float(np.ptp(y[np.abs(S - srb) < 60])), 2))
print('cao độ', round(y.min(), 1), round(y.max(), 1), 'dốc lớn nhất', round(float(np.abs(grade).max()) * 100, 1), '%')

# ---------- nhánh, nút giao ----------
others = {}
old_line = LineString(raw)
KIND_W = {'secondary': 10.0, 'tertiary': 7.0, 'residential': 5.0, 'unclassified': 5.0, 'living_street': 5.0, 'service': 4.0,
          'secondary_link': 7.0, 'tertiary_link': 7.0, 'primary': 7.0, 'primary_link': 7.0}
main_ids = {i.rstrip('r') for i in CHAIN}
JUNC = {'1110125246': 7.0, '1110125242': 7.0, '1110125248': 6.0, '1110125244': 6.0, '1110125241': 11.0, '1414688782': 11.0,
        '1110125247': 7.0, '1110159462': 7.0, '1414688781': 7.0, '1111256448': 8.0, '1111256449': 6.0, '1111256450': 6.0, '1111256451': 6.0, '1111256452': 6.0,
        '930811434': 11.0}
BRANCH = ['930811433', '843749866', '930811435', '1467073199']   # đường mới qua cầu Phú Long mới (12 m)
zone = line.buffer(80)
focus_box = shapely.box(FX, -1500, FE, FZ - 6)
for i, r in ROADS.items():
    if i in main_ids or i in JUNC or r['highway'] not in KIND_W or i == '731554413':
        continue
    p = LineString(pts(i))
    if not p.intersects(zone):
        continue
    parts = p.intersection(zone.union(shapely.box(0, 0, 0.01, 0.01))).difference(focus_box)
    if i in BRANCH:
        parts = p
    for k, g in enumerate(getattr(parts, 'geoms', [parts])):
        if g.geom_type != 'LineString' or g.length < 14 or g.distance(line) > 45:
            continue
        surf = str(r.get('surface') or '')
        others[f'{i}:{k}'] = dict(p=resample(np.array(g.coords), 4.0, 3.0), w=11.0 if i in BRANCH else KIND_W[r['highway']],
                                  asphalt=r['highway'] in ('secondary', 'tertiary') or surf == 'asphalt', branch=i in BRANCH)
for i, wd in JUNC.items():
    if i in ROADS:
        others[f'{i}:j'] = dict(p=resample(pts(i), 3.0), w=wd, asphalt=True, junction=True)
def R1(q): return np.array(q, float) * [.45, -.45] + [-6925.0, 3016.0]    # đảo tròn Xuân Đám, điểm ảnh Esri 0,45 m
def R2(q): return np.array(q, float) * [.45, -.45] + [-8520.0, 5930.0]    # Hiền Hào
def R3(q): return np.array(q, float) * [.45, -.45] + [-7500.0, 4430.0]    # ngã ba bắc Xuân Đám


# Mép nhựa ba nút giao, khoanh trên Esri z18.
TRACED = {0: R1([(608, 200), (585, 238), (535, 290), (478, 345), (440, 368), (420, 410), (418, 470), (410, 560), (392, 620), (380, 640), (396, 650), (425, 622), (470, 575), (530, 522), (560, 520),
                    (620, 540), (690, 560), (780, 585), (790, 560), (720, 540), (680, 515), (645, 470), (625, 420), (620, 375), (640, 355), (628, 330), (612, 300), (622, 250), (640, 200)]),
          1: T12([(180, 352), (245, 292), (320, 215), (385, 180), (470, 140), (490, 160), (440, 185), (405, 215), (398, 260), (415, 305), (440, 345), (410, 340), (380, 305), (345, 282), (300, 280), (255, 300), (200, 362)]),
          3: T9([(38, 306), (150, 290), (280, 268), (410, 243), (470, 231), (548, 230), (546, 241), (480, 262), (430, 288), (400, 306), (380, 330), (366, 372), (358, 420), (362, 500), (336, 506), (318, 440), (290, 392), (245, 360), (190, 342), (120, 338), (38, 336)])}
NUT = unary_union([Polygon(q).buffer(0) for q in TRACED.values()])

# Các nhánh đi tiếp ra khỏi nút giao, khoanh trên Esri rồi nối theo OSM.
osm = np.array(pts('1093826222'))
ne = R2([(400, 432), (470, 398), (540, 365), (610, 330), (690, 292), (780, 285), (890, 295), (1022, 350)])
k = int(np.argmin(np.hypot(*(osm - ne[-1]).T)))
tail = osm[k::-1] if np.hypot(*(osm[0] - ne[0])) > np.hypot(*(osm[-1] - ne[0])) else osm[k:]
tail = tail[[np.hypot(*(q - ne[0])) > np.hypot(*(ne[-1] - ne[0])) + 5 for q in tail]]
ne = np.array(LineString(np.vstack([ne, tail])).segmentize(4).coords); ne = ne[arclen(ne) < 520]
others['hienhao:0'] = dict(p=resample(ne, 4.0, 8.0), w=10.0, asphalt=True, ext=True)
others['xuandam:0'] = dict(p=resample(R1([(425, 600), (405, 625), (350, 668), (290, 730), (235, 795), (180, 840), (110, 880)]), 4.0, 6.0), w=8.0, asphalt=True, ext=True)
others['t9:0'] = dict(p=resample(R3([(535, 466), (640, 458), (740, 450), (850, 432), (910, 405), (945, 375), (960, 330), (985, 280), (1022, 252)]), 4.0, 6.0), w=4.5, asphalt=False, ext=True)
others['t9:1'] = dict(p=resample(R3([(462, 470), (440, 440), (388, 372), (380, 345)]), 4.0, 3.0), w=4.0, asphalt=False, ext=True)
others.pop('1110125238:0', None)
others['t9:a'] = dict(p=resample(T9([(318, 318), (360, 294), (420, 268), (470, 252), (548, 236)]), 3.0), w=12.0, asphalt=True, junction=True)
others['t9:b'] = dict(p=resample(T9([(348, 430), (346, 385), (362, 336), (395, 298), (440, 272)]), 3.0), w=8.0, asphalt=True, junction=True)
for i in BRANCH:
    if f'{i}:0' not in others and i in ROADS:
        others[f'{i}:0'] = dict(p=resample(pts(i), 4.0, 4.0), w=11.0, asphalt=True, branch=True)

for o in others.values():        # tim đường đã dời theo ảnh vệ tinh: kéo đầu nhánh tới mép đường mới
    p = o['p']
    for end in (0, -1):
        q = Point(p[end])
        if old_line.distance(q) < 6 and line.distance(q) > 3:
            t = np.array(line.interpolate(line.project(q)).coords[0])
            p = np.vstack([t, p]) if end == 0 else np.vstack([p, t])
    o['p'] = resample(p, 4.0 if not o.get('junction') else 3.0)
TREE = cKDTree(resample(C, 1.0)); C1 = resample(C, 1.0); Y1 = np.interp(np.linspace(0, S[-1], len(C1)), S, y)
S1 = np.linspace(0, S[-1], len(C1))


def main_near(x, z):
    d, k = TREE.query(np.c_[np.ravel(x), np.ravel(z)])
    d = np.maximum(d - np.interp(S1[k], S, wide), 0)
    return d.reshape(np.shape(x)), Y1[k].reshape(np.shape(x)), S1[k].reshape(np.shape(x)), k.reshape(np.shape(x))


ends = {}
for name, o in others.items():
    p = o['p']; d, ym, _, _ = main_near(p[:, 0], p[:, 1])
    s = arclen(p)
    base = gaussian_filter1d(np.maximum(smooth_h(p[:, 0], p[:, 1], 8.0), 1.6), 5, mode='nearest')
    if o.get('branch'):
        base = np.maximum(gaussian_filter1d(base, 14, mode='nearest'), 2.8)
    if o.get('ext') or o.get('junction'):      # nền nút giao bằng phẳng: nhánh chỉ bắt đầu dốc từ mép mảng nhựa
        d = np.minimum(d, HALF + shapely.distance(NUT, shapely.points(p[:, 0], p[:, 1])) * .6)
    wt = np.clip((d - HALF) / 45, 0, 1); wt = wt * wt * (3 - 2 * wt)
    if o.get('junction'):
        wt = wt * 0
    o['y'] = ym * (1 - wt) + base * wt
    lim = 0.14 * 4                 # nhánh nhỏ: dốc tối đa 14 %, tính từ đường chính ra
    order = np.argsort(d)
    k0 = int(order[0])
    for r in (range(k0 + 1, len(p)), range(k0 - 1, -1, -1)):
        prev = k0
        for k in r:
            o['y'][k] = np.clip(o['y'][k], o['y'][prev] - lim, o['y'][prev] + lim); prev = k
print('nhánh', len(others))
# nối cao độ hai đầu các đoạn của đường mới
for a, b in ((('1467073199:0'), ('930811434:j')),):
    if a in others and b in others:
        pass

# ---------- chòi vọng cảnh (Esri z18) ----------
PAV = [
    dict(id='choi-1', name='Chòi vọng cảnh 1', c=[-8381, 5191], plaza=[-8383.5, 5189.5, 15.5], rings=[[-8357, 5178, 6.5], [-8336, 5172, 3.4]], pads=[[-8391, 5224, 13, 13, 0.12]],
         knobs=[], beds=[[-8394, 5196, 3.0], [-8381, 5175, 3.2]], rail=[[-8393, 5252], [-8396.5, 5238], [-8397.5, 5212], [-8399.5, 5200], [-8391, 5178], [-8371, 5168], [-8336, 5165.5], [-8316, 5155], [-8292, 5141]], wc=[-8392.5, 5240]),
    dict(id='choi-2', name='Chòi vọng cảnh 2', c=[-8271, 5023], plaza=[-8271, 5023, 9.5], rings=[], pads=[[-8275.5, 5051, 13, 9, 0.15], [-8286, 5061, 6, 8, 0.1], [-8264, 5035, 12, 7, 0.75]],
         knobs=[[-8277.5, 5012.5], [-8258, 5014], [-8283, 5034]], beds=[], rail=[[-8287, 5104], [-8290, 5070], [-8285, 5046], [-8284, 5012], [-8262, 5009], [-8240, 5008]], wc=None),
    dict(id='choi-3', name='Chòi vọng cảnh 3', c=[-9768, 6897], plaza=[-9769, 6897, 0], square=[-9769, 6897, 19, 19], rings=[[-9767, 6912.5, 4.6], [-9769.5, 6882, 4.4]], pads=[[-9756, 6925, 11, 11, -0.4]],
         knobs=[], beds=[], rail=[[-9750, 6962], [-9764, 6936], [-9780, 6911], [-9780, 6872], [-9764, 6857], [-9750, 6846]], wc=None),
]
pads = []
for p, fl in zip(PAV, (17.5, 11.5, 14.5)):
    p['flat'] = fl
    ring = [tuple(q) for q in p['rail']]
    d, ym, sm, k = main_near(np.array([p['c'][0]]), np.array([p['c'][1]]))
    a, b = [int(main_near(np.array([q[0]]), np.array([q[1]]))[3][0]) for q in (ring[0], ring[-1])]
    seg = C1[min(a, b):max(a, b) + 1]
    seg = seg if a > b else seg[::-1]
    poly = Polygon(ring + [tuple(q) for q in (seg if math.dist(seg[0], ring[-1]) < math.dist(seg[-1], ring[-1]) else seg[::-1])]).buffer(0)
    p['y'] = round(float(ym[0]) + 0.02, 2)
    p['s'] = round(float(sm[0]), 1)
    p['area'] = poly
    pads.append(poly)

# ---------- ô đất 30 m được thay ----------
WID = 78.0
cx = W0 + (np.arange(T['width'] - 1) + 1.0) * 30
cz = N0 - (np.arange(T['height'] - 1) + 1.0) * 30
XX, ZZ = np.meshgrid(cx, cz)
box = (XX > C[:, 0].min() - 200) & (XX < C[:, 0].max() + 200) & (ZZ > C[:, 1].min() - 200) & (ZZ < C[:, 1].max() + 200)
sel = np.zeros_like(box)
idx = np.argwhere(box)
d, _, sm, _ = main_near(XX[box], ZZ[box])
ok = d < WID
for name, o in others.items():
    if o.get('branch') or o.get('junction') or o.get('ext'):
        dd, _ = cKDTree(o['p']).query(np.c_[XX[box], ZZ[box]])
        ok |= dd < 45
ok |= shapely.dwithin(shapely.points(XX[box], ZZ[box]), water, 34)
# không đụng mảnh 5 m và phần của bến phà (ô nằm qua đầu tuyến)
ok &= ~((XX[box] > FX - 1) & (XX[box] < FE + 1) & (ZZ[box] < FZ + 1))
ax = Dr[-1]
past = (XX[box] - C[-1, 0]) * ax[0] + (ZZ[box] - C[-1, 1]) * ax[1]
ok &= ~((ZZ[box] > 9396) & (np.hypot(XX[box] - C[-1, 0], ZZ[box] - C[-1, 1]) < 700) & (XX[box] < -13540))
sel[idx[ok][:, 0], idx[ok][:, 1]] = True
cells = np.argwhere(sel)          # (j, i)
print('ô 30 m thay:', len(cells), '->', len(cells) * SUB * SUB * 2, 'tam giác')
j0, i0 = cells.min(0); j1, i1 = cells.max(0) + 1
ny, nx = (j1 - j0) * SUB + 1, (i1 - i0) * SUB + 1
gx = W0 + (i0 + 0.5) * 30 + np.arange(nx) * 30 / SUB
gz = N0 - (j0 + 0.5) * 30 - np.arange(ny) * 30 / SUB
inside = np.zeros((ny, nx), bool)
for j, i in cells - [j0, i0]:
    inside[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1] = True
full = np.kron(sel[j0:j1, i0:i1], np.ones((SUB, SUB), bool))
sea4 = ~(LAND[:-1, :-1] | LAND[:-1, 1:] | LAND[1:, :-1] | LAND[1:, 1:])       # ô toàn biển: lưới 30 m không vẽ, khỏi phải khớp mép
full |= np.kron(sea4[j0:j1, i0:i1], np.ones((SUB, SUB), bool))
edge = distance_transform_edt(np.pad(full, 1))[1:-1, 1:-1]     # khoảng cách ô con tới mép vùng
ev = np.zeros((ny, nx))
pad = np.pad(edge, 1)
ev = np.minimum(np.minimum(pad[:-1, :-1], pad[1:, :-1]), np.minimum(pad[:-1, 1:], pad[1:, 1:])) * 30 / SUB   # 0 tại đỉnh trên mép
V = np.argwhere(inside)
X, Z = gx[V[:, 1]], gz[V[:, 0]]
H0 = coarse_at(X, Z)
H = H0.copy()
P = shapely.points(X, Z)
# bờ biển theo OSM (đảo), chỉ trong hành lang
shapely.prepare(island); shapely.prepare(water)
isl = shapely.contains(island, P)
shore = island.boundary
dc = shapely.distance(P, shore)
near_c = dc < 60
m = isl & near_c
H = np.where(m, np.minimum(np.maximum(H, np.minimum(0.25 + dc * 0.35, 1.6)), -0.25 + dc * 1.35 + 0.02 * dc ** 2), H)
bh = shapely.contains(beach, P)
H = np.where(bh, np.clip(-0.25 + dc * 0.10, -0.25, 1.7), H)
H = np.where(~isl, np.minimum(H, np.maximum(-0.25 - dc * 0.24, -9.0)), H)     # mép nước đúng đường bờ, đáy dốc ra xa
wat = shapely.contains(water, P)
dw = shapely.distance(P, water.boundary)
H = np.where(wat, np.minimum(H, -0.25 - np.minimum(dw * 0.45, 2.6)), np.minimum(H, -0.25 + dw * 0.55 + 0.01 * dw ** 2))
wetm = shapely.contains(wet, P) & (H < 2.5)
H = np.where(wetm, np.minimum(H, -0.35), H)
noise = gaussian_filter(RNG.normal(size=(ny, nx)).astype(np.float32), 1.3)
noise = (noise / noise.std())[V[:, 0], V[:, 1]]
H += np.where(isl & (H0 > 9), noise * 0.5, 0)

hb = json.load(open(f'{WEB}/data/runtime-map/buildings.json'))
hb = hb['buildings'] if isinstance(hb, dict) else hb
focus_ids = {q['id'] for q in json.load(open(f'{OUT}/focus_layers.json'))['buildings']}
cen = np.array([q['center'] for q in hb], float)
dd, _, sb, kb = main_near(cen[:, 0], cen[:, 1])
town_c = np.histogram(sb[dd < 45], bins=np.r_[S - 2, S[-1] + 2])[0].astype(float)
town = gaussian_filter1d(town_c, 45 / STEP) * STEP * 0 + np.array([((np.abs(sb - s) < 60) & (dd < 45)).sum() for s in S])
town = gaussian_filter1d((town >= 4).astype(float), 25 / STEP) > 0.5

dm, ym, sm, km = main_near(X, Z)
tw = np.interp(sm, S, gaussian_filter1d(town.astype(float), 6))
plat = 9.4 + 3.0 * tw
up = 2.6 * (1 - tw) + 0.45 * tw
cut = ym + np.minimum(np.maximum(dm - plat, 0) * up, 11.0) + np.maximum(np.maximum(dm - plat, 0) - 11.0 / up, 0) * 1.1
fill = ym - np.maximum(dm - plat, 0) * np.where(wat | ~isl, 1.0, 0.6)
G0 = np.where(H > ym, np.minimum(H, cut), np.maximum(H, fill))
H = np.where(dm <= plat, ym - 0.12, G0)
# đất nhánh
for name, o in others.items():
    p1 = resample(o['p'], 1.5); yy = np.interp(np.linspace(0, 1, len(p1)), np.linspace(0, 1, len(o['y'])), o['y'])
    d, k = cKDTree(p1).query(np.c_[X, Z], distance_upper_bound=40)
    f = np.isfinite(d); yk = np.zeros_like(d); yk[f] = yy[k[f]]
    pl = o['w'] / 2 + 3.2
    t = np.where(H > yk, np.minimum(H, yk + np.maximum(d - pl, 0) * 1.2), np.maximum(H, yk - np.maximum(d - pl, 0) * 0.7))
    t = np.where(d <= pl, yk - 0.12, t)
    H = np.where(f & (dm > plat), t, H)
for p, poly in zip(PAV, pads):
    d = shapely.distance(P, poly)
    # nền chòi phẳng, xa chòi hoặc sát đường thì theo dốc đường
    far = np.clip((np.hypot(X - p['c'][0], Z - p['c'][1]) - p['flat']) / 18, 0, 1); far = far * far * (3 - 2 * far)
    byroad = 1 - np.clip((dm - 9.4) / 10, 0, 1); byroad = byroad * byroad * (3 - 2 * byroad)
    py = p['y'] + (ym - p['y']) * np.maximum(far, byroad)
    t = np.where(H > py, np.minimum(H, py + np.maximum(d - 1, 0) * 1.5), np.maximum(H, py - np.maximum(d - 4.5, 0) * 1.5))
    H = np.where((d < 30) & (dm > plat), np.where(d < 4.5, py - 0.1, t), H)
rbd = np.hypot(X - RB[0], Z - RB[1])
H = np.where(rbd < 62, np.where(dm < plat, H, yrb - 0.1), H)
ck = shapely.contains(creek, P)
H = np.where(ck, -0.25 - np.minimum(shapely.distance(P, creek.boundary) * 0.42, 2.2), H)     # lòng lạch, cả dưới gầm cầu
H = np.where((dm > plat) & (H < -12), -12, H)
grid0 = np.full((ny, nx), -1, int); grid0[V[:, 0], V[:, 1]] = np.arange(len(V))


cj, ci = np.nonzero(full & (grid0[:-1, :-1] >= 0) & (grid0[1:, 1:] >= 0) & (grid0[:-1, 1:] >= 0) & (grid0[1:, :-1] >= 0))
a, b, c, d = grid0[cj, ci], grid0[cj, ci + 1], grid0[cj + 1, ci], grid0[cj + 1, ci + 1]
ALLT = np.vstack([np.c_[a, b, c], np.c_[b, d, c]])


def press(line_g, half, level, reach):
    tri = ALLT[np.isfinite(reach[ALLT]).all(1)]
    tri = tri[np.isfinite(level[tri]).all(1) & (reach[tri].min(1) < half + 6)]
    geo = shapely.polygons(np.stack([np.c_[X[tri[:, k]], Z[tri[:, k]]] for k in range(3)], 1))
    hit = shapely.distance(geo, line_g) < half
    v = np.unique(tri[hit])
    H[v] = np.minimum(H[v], level[v])


town_line = [LineString(C[a:b + 1]) for a, b in zip(*[np.flatnonzero(np.diff(np.r_[0, town.astype(int), 0]) == q) + o for q, o in ((1, 0), (-1, 0))]) if b - a > 1]
press(line, 8.35, ym - 0.12, dm)
press(LineString(C[wide > WIDE * .5]), 8.35 + WIDE, ym - 0.12, dm)
press(shapely.MultiLineString(town_line), 9.3, ym - 0.12, dm)
for name, o in others.items():
    if len(o['p']) < 2: continue
    p1 = resample(o['p'], 1.5); yy = np.interp(np.linspace(0, 1, len(p1)), np.linspace(0, 1, len(o['y'])), o['y'])
    d, k = cKDTree(p1).query(np.c_[X, Z], distance_upper_bound=o['w'] / 2 + 12)
    lv = np.full(len(X), np.nan); f = np.isfinite(d); lv[f] = yy[k[f]] - 0.12
    press(LineString(o['p']), o['w'] / 2 + 0.3, lv, d)
press(NUT, 0.3, ym - 0.12, shapely.distance(NUT, shapely.points(X, Z)))
wb = np.clip(ev[V[:, 0], V[:, 1]] / 20, 0, 1); wb = wb * wb * (3 - 2 * wb)
H = H0 * (1 - wb) + H * wb
edge_f = (Z > FZ - 1) & (Z < FZ + 45) & (X > FX) & (X < FE)      # giáp mảnh 5 m: hai lưới cùng hạ dưới mặt đường (terrain.gd làm phần bên kia)
press(LineString(C[:30]), 8.0, np.where(edge_f, ym - 0.3, np.nan), dm)
grid = np.full((ny, nx), np.nan, np.float32); grid[V[:, 0], V[:, 1]] = H
mask = np.zeros((ny, nx, 6), np.uint8)                       # đá lộ, cát, chỗ trống (không trồng cây), pháp tuyến x, z
gX, gZ = np.meshgrid(gx, gz)
whole = np.where(np.isnan(grid), coarse_at(gX, gZ), grid)
dzr, dxr = np.gradient(whole, 30 / SUB)                      # hàng tăng = về nam = +Z Godot
ln = np.sqrt(1 + dxr ** 2 + dzr ** 2)
mask[..., 3] = np.clip(np.round(127.5 - dxr / ln * 127), 0, 255); mask[..., 4] = np.clip(np.round(127.5 - dzr / ln * 127), 0, 255)
steep = np.zeros((ny, nx)); gg = np.where(np.isnan(grid), 0, grid)
gy, gxx = np.gradient(gg, 30 / SUB); steep = np.hypot(gy, gxx)
rock = np.clip((steep - 0.75) / 0.8, 0, 1) * (gg > 0.2)
r_shore = np.zeros((ny, nx)); r_shore[V[:, 0], V[:, 1]] = (near_c & (dc < 13) & ~bh & (H0 > 4)) * 1.0
rock = np.maximum(rock, gaussian_filter(r_shore, 0.8))
mask[..., 0] = rock * 255
sa = np.zeros((ny, nx)); sa[V[:, 0], V[:, 1]] = bh
mask[..., 1] = gaussian_filter(sa, 0.7) * 255
OUTC = np.empty((len(cells), SUB + 1, SUB + 1), '<f4'); OUTM = np.empty((len(cells), SUB + 1, SUB + 1, 6), np.uint8)
for n, (j, i) in enumerate(cells - [j0, i0]):
    s = np.s_[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1]
    OUTC[n] = grid[s]; OUTM[n] = mask[s]
assert not np.isnan(OUTC).any()
cells[:, ::-1].astype('<i2').tofile(f'{OUT}/coast_cells.i16')
OUTC.tofile(f'{OUT}/coast_ground.f32')


def ground(x, z):
    x = np.asarray(x, float); z = np.asarray(z, float)
    fi = (x - gx[0]) / (30 / SUB); fj = (gz[0] - z) / (30 / SUB)
    i = np.clip(np.floor(fi).astype(int), 0, nx - 2); j = np.clip(np.floor(fj).astype(int), 0, ny - 2)
    u, v = fi - i, fj - j
    a, b, c, d = grid[j, i], grid[j, i + 1], grid[j + 1, i], grid[j + 1, i + 1]
    g = np.where(u + v <= 1, a + (b - a) * u + (c - a) * v, d + (c - d) * (1 - u) + (b - d) * (1 - v))
    return np.where(np.isnan(g), coarse_at(x, z), g)


# ---------- kiểu từng bên đường ----------
junction_c = [tuple(RB), (-8345.0, 5706.0), (-13603.0, 9330.0), (-7325.0, 4203.0)]
in_j = np.zeros(N, bool)
for c, r in zip(junction_c, (66, 62, 100, 56)):
    in_j |= np.hypot(C[:, 0] - c[0], C[:, 1] - c[1]) < r
side_lines = [LineString(o['p']).buffer(o['w'] / 2 + 1.0) for o in others.values() if len(o['p']) > 1]
mouth_u = unary_union(side_lines)
pav_u = unary_union([p.buffer(1.0) for p in pads])
sides = {}
curv = np.zeros(N)
ang = np.unwrap(np.arctan2(Dr[:, 1], Dr[:, 0])); curv = gaussian_filter1d(np.gradient(ang, S), 3)
for sgn, key in ((1, 'l'), (-1, 'r')):
    o13 = C + Nl * (13 + wide)[:, None] * sgn; o20 = C + Nl * (20 + wide)[:, None] * sgn; o30 = C + Nl * (32 + wide)[:, None] * sgn
    hh = np.maximum(coarse_at(o20[:, 0], o20[:, 1]), H0.min())
    g13 = ground(o13[:, 0], o13[:, 1]); g20 = ground(o20[:, 0], o20[:, 1]); g30 = ground(o30[:, 0], o30[:, 1])
    pw = shapely.points(o20[:, 0], o20[:, 1])
    ww = shapely.contains(water, pw) | shapely.contains(sea, pw) | (g20 < -0.3)
    kind = np.zeros(N, int)                           # 0 phẳng, 1 vách, 2 vực, 3 nước, 4 phố, 5 chòi, 6 nút giao
    o17 = C + Nl * (17 + wide)[:, None] * sgn; g17 = ground(o17[:, 0], o17[:, 1])
    kind[(g13 - y > 1.6) | (g17 - y > 3.6)] = 1       # g17: sau dải đất đã hạ cho mặt đường
    kind[(g20 - y < -1.7) & (kind == 0)] = 2
    kind[ww & (kind != 1)] = 3
    kind[town & (kind != 1)] = 4
    kind[town & (kind == 1)] = 1
    kind = median_filter(kind, 5, mode='nearest')
    kind[in_j] = 6
    op = shapely.points(*(C + Nl * (9 + wide)[:, None] * sgn).T)
    kind[shapely.contains(pav_u, op)] = 5
    mouth = shapely.intersects(mouth_u, shapely.linestrings(np.stack([C + Nl * (5.9 + wide)[:, None] * sgn, C + Nl * (7.5 + wide)[:, None] * sgn], 1)))
    # vách đá: chiều cao tới chỗ gặp sườn núi
    Hf = np.zeros(N)
    for k in np.where(kind == 1)[0]:
        hv = 0.0
        for t in np.arange(1.0, 13.0, 0.5):
            q = C[k] + Nl[k] * sgn * (8.4 + wide[k] + 0.30 * t + 5.0)
            if float(ground(q[0], q[1])) - y[k] < t - 1.2:
                break
            hv = t
        Hf[k] = hv
    Hf = np.where(mouth | in_focus, 0, Hf); Hf = gaussian_filter1d(Hf, 1.3); Hf[Hf < 1.2] = 0
    sides[key] = dict(kind=kind, mouth=mouth, face=Hf)
    print(key, {n: round((kind == v).sum() * STEP) for n, v in dict(phang=0, vach=1, vuc=2, nuoc=3, pho=4, choi=5, nut=6).items()}, 'vách cao', round(Hf.max(), 1))

choi_s = [float(S[np.argmin(np.hypot(*(C - np.array(v['c'])).T))]) for v in PAV]
# ---------- đồ dọc đường ----------
ITEMS = []          # loại, x, y, z, góc, cỡ, màu
TY = dict(barrier=0, planter=1, bush=2, small=3, marker=4, lamp=5, power=6, wall=7, reed=8, mangrove=9, curve=10, hill=11)


def put(t, x, z, yy, yaw, sc=1.0, var=0.0):
    ITEMS.append((TY[t], x, yy, z, yaw, sc, var))


def at(s, off):
    k = np.interp(s, S, np.arange(N)); a = int(min(k, N - 2)); t = k - a
    p = C[a] * (1 - t) + C[a + 1] * t; n = Nl[a] * (1 - t) + Nl[a + 1] * t; n /= np.hypot(*n)
    d = np.array([n[1], -n[0]])
    off += np.sign(off) * wide[a]
    return p + n * off, y[a] * (1 - t) + y[a + 1] * t, math.atan2(d[0], -d[1]), a if t < .5 else a + 1   # yaw Godot: trục +Z cục bộ dọc đường


stops_osm = [  # nút OSM highway=bus_stop (2026-12-26), lat lon tên
    (20.773891, 106.968879, 'Chòi vọng cảnh 2'), (20.750110, 106.998162, 'Điểm dừng xe buýt'), (20.752592, 107.015010, 'Trường TH và THCS Hà Sen'),
    (20.775390, 106.967819, 'Chòi vọng cảnh 1'), (20.803929, 106.948497, 'Điểm dừng xe buýt'), (20.779995, 106.967530, 'UBND xã Hiền Hào'),
    (20.804223, 106.925163, 'UBND xã Phù Long'), (20.779509, 106.967346, 'UBND xã Hiền Hào'), (20.752738, 106.986523, 'Điểm dừng xe buýt'),
    (20.752421, 107.014968, 'Trường TH và THCS Hà Sen'), (20.804327, 106.925630, 'UBND xã Phù Long'), (20.803658, 106.948410, 'Điểm dừng xe buýt'),
    (20.755508, 106.984678, 'Điểm dừng xe buýt'), (20.752980, 106.986529, 'Điểm dừng xe buýt'), (20.750552, 106.994995, 'Điểm dừng xe buýt'),
    (20.750720, 106.994997, 'Điểm dừng xe buýt'), (20.750132, 106.997875, 'Điểm dừng xe buýt'), (20.748077, 107.019802, 'Điểm dừng xe buýt'),
    (20.739690, 107.039608, 'Điểm dừng xe buýt'), (20.739914, 107.039490, 'Điểm dừng xe buýt'), (20.739510, 107.037257, 'Nghĩa trang liệt sỹ Cát Hải'),
    (20.739455, 107.037451, 'Đối diện Nghĩa trang liệt sỹ Cát Hải'), (20.739267, 107.031460, 'Điểm dừng xe buýt'), (20.739305, 107.041763, 'Điểm dừng xe buýt')]
from pyproj import Transformer
B = Transformer.from_crs(4326, 32648, always_xy=True)


def ll(la, lo):
    a, b = B.transform(lo, la); return np.array([a - man['originUtm'][0], b - man['originUtm'][1]])


stops = []
for la, lo, nm in stops_osm:
    q = ll(la, lo); d, _, s, k = main_near(np.array([q[0]]), np.array([q[1]])); s = float(s[0])
    if d[0] > 25: continue
    a = int(np.interp(s, S, np.arange(N)))
    sg = 1.0 if np.dot(q - C[a], Nl[a]) > 0 else -1.0
    stops.append(dict(name=nm, s=round(s, 1), side=int(sg)))
stop_s = {1: [b['s'] for b in stops if b['side'] == 1], -1: [b['s'] for b in stops if b['side'] == -1]}


def clear_of_stop(s, sg, r=5.0):
    return all(abs(s - t) > r for t in stop_s[sg])


for sg, key in ((1, 'l'), (-1, 'r')):
    K = sides[key]['kind']; M = sides[key]['mouth']
    s = 6.0
    bloom = 0.0
    while s < S[-1] - 3:
        p, yy, yaw, k = at(s, sg * 6.75)
        kd = K[k]
        if in_focus[k] or M[k] or M[min(k + 1, N - 1)] or not clear_of_stop(s, sg) or kd in (4, 5, 6):
            s += 1.0; continue
        curve = abs(curv[k]) > 1 / 260
        if kd == 2 or (kd == 0 and curve):
            put('barrier', p[0], p[1], yy, yaw, 1.0, 0.0)
            dens = 0.5 + 0.5 * math.sin(s / 47.0) * math.sin(s / 131.0 + sg)
            if RNG.random() < 0.30 + 0.62 * dens:
                q, _, _, _ = at(s + RNG.uniform(-.6, .6), sg * (8.0 + RNG.uniform(-.25, .5)))
                put('bush', q[0], q[1], max(float(ground(*q)), yy - 0.9), RNG.uniform(0, 6.28), RNG.uniform(.75, 1.35), int(RNG.choice(5, p=[.46, .20, .16, .12, .06])))
            s += 2.12
        elif kd == 1:
            q, _, _, _ = at(s, sg * 6.95)
            put('planter', q[0], q[1], yy, yaw)
            hue = int(RNG.choice(5, p=[.4, .15, .15, .2, .1]))
            for ds in (-.72, 0.0, .72):
                if RNG.random() < .82:
                    q, _, _, _ = at(s + ds + RNG.uniform(-.12, .12), sg * 6.95)
                    put('small', q[0], q[1], yy + 0.42, RNG.uniform(0, 6.28), RNG.uniform(.65, 1.15), hue if RNG.random() < .8 else int(RNG.integers(5)))
            s += 3.1
        elif kd == 3:
            put('wall', p[0], p[1], yy, yaw); s += 2.0
        else:
            put('marker', p[0], p[1], yy, yaw)
            if RNG.random() < .45:
                q, _, _, _ = at(s, sg * 8.4)
                put('bush', q[0], q[1], float(ground(*q)), RNG.uniform(0, 6.28), RNG.uniform(.7, 1.1), int(RNG.integers(5)))
            s += 9.0
    # đèn: trong phố và đoạn OSM lit=yes (Hà Sen tới Xuân Đám, 776799117), cách 36 m, so le hai bên
    lit_end = S[np.argmin(np.hypot(*(C - pts('776799117')[0]).T))]; lit_end = max(lit_end, S[np.argmin(np.hypot(*(C - pts('776799117')[-1]).T))])
    s = 20.0 + (18 if sg < 0 else 0)
    while s < S[-1] - 10:
        p, yy, yaw, k = at(s, sg * (7.6 if K[k] != 4 else 7.0))
        if K[k] == 5 and min(abs(s - v) for v in choi_s) < 7:     # không chắn lối vào chòi
            s += 10; continue
        if (town[k] or (s < lit_end and sg > 0)) and not in_focus[k] and not M[k] and clear_of_stop(s, sg, 3) and K[k] != 6:
            put('lamp', p[0], p[1], yy, yaw + (math.pi if sg > 0 else 0), 1.0, sg)
        s += 36.0
    # cột điện: phía núi hoặc bên phải, cách 48 m (ảnh 2022, 2026: cột bê tông dọc tuyến)
    s = 30.0
    while s < S[-1] - 20 and sg < 0:
        ka = int(np.interp(s, S, np.arange(N)))
        side = -1 if sides['r']['kind'][ka] == 1 or sides['l']['kind'][ka] != 1 else 1
        if town[ka]: off = 9.3
        else: off = 8.1
        p, yy, yaw, k = at(s, side * off)
        if not in_focus[k] and not sides['r' if side < 0 else 'l']['mouth'][k] and K[k] != 6 and sides['r' if side < 0 else 'l']['kind'][k] != 5 and not shapely.contains(pav_u, shapely.Point(*p)):
            put('power', p[0], p[1], yy, yaw, 1.0, side)
        s += 48.0
    # lau sậy, cây ngập mặn
    for s in np.arange(10, S[-1] - 10, 3.0):
        p, yy, yaw, k = at(s, sg * RNG.uniform(9.0, 15.0))
        if K[k] in (0, 2) and RNG.random() < .55 and not M[k] and not in_focus[k]:
            put('reed', p[0], p[1], float(ground(*p)), RNG.uniform(0, 6.28), RNG.uniform(.7, 1.3))
    for s in np.arange(10, S[-1] - 10, 5.0):
        p, yy, yaw, k = at(s, sg * RNG.uniform(17.0, 60.0))
        g = float(ground(*p))
        if -2.3 < g < -0.3 and p[1] > 7000 and RNG.random() < .5:
            put('mangrove', p[0], p[1], max(g, -0.55), RNG.uniform(0, 6.28), RNG.uniform(.7, 1.5))
# biển khúc cua nguy hiểm: trước mỗi đoạn cong bán kính < 90 m
last = -999
for k in range(10, N - 20):
    if abs(curv[k]) > 1 / 95 and S[k] - last > 260 and not town[k] and not in_j[k]:
        last = S[k]
        for ds, sg in ((-55, -1), (75, 1)):
            s = S[k] + ds
            if 20 < s < S[-1] - 20:
                p, yy, yaw, a = at(s, sg * 7.5)
                if not in_focus[a] and sides['l' if sg > 0 else 'r']['kind'][a] != 6:
                    put('curve', p[0], p[1], yy, yaw + (math.pi if sg < 0 else 0), 1.0, 1.0 if curv[k] * (1 if ds < 0 else -1) > 0 else 0.0)

# ---------- nhà ----------
road_u = unary_union([along(HALF + 3.4)] + [LineString(o['p']).buffer(o['w'] / 2 + 0.6) for o in others.values()] + pads + [NUT.buffer(1.5)])
shapely.prepare(road_u)
cand = []
for n in np.where((dd < 95) & (cen[:, 1] > 1000))[0]:
    b = hb[n]
    if b['id'] in focus_ids: continue
    if cen[n, 0] > FX - 5 and cen[n, 1] < FZ + 8: continue
    if cen[n, 1] > 9396 and cen[n, 0] < -13400: continue
    pg = Polygon(b['geometry']['coordinates'][0] if b['geometry']['type'] == 'Polygon' else b['geometry']['coordinates'][0][0])
    pg = pg if pg.is_valid else pg.buffer(0)
    if pg.geom_type != 'Polygon' or pg.area < 14: continue
    cand.append((0 if b.get('name') else 1, 0 if 'way/' in b['id'] else 1, -pg.area, b, pg))
cand.sort(key=lambda c: c[:3])
taken = []; tr = None; houses = []; cut_n = 0
from shapely.strtree import STRtree
kept = []; kbox = []


def in_cells(q):
    """Cả nhà nằm trên lưới mịn (ngoài đó mặt đất là lưới 30 m, không có sân bê tông)."""
    r = np.array(q.exterior.coords) if q.geom_type == 'Polygon' else np.array(q.convex_hull.exterior.coords)
    i = np.floor((r[:, 0] - W0) / 30 - 0.5).astype(int); j = np.floor((N0 - r[:, 1]) / 30 - 0.5).astype(int)
    return bool(sel[j, i].all())


for _, _, _, b, pg in cand:
    q = pg.difference(road_u) if road_u.intersects(pg) else pg
    x0, z0, x1, z1 = q.bounds
    kb_ = np.array(kbox).reshape(-1, 4)
    for n in np.where((kb_[:, 0] < x1 + 1) & (kb_[:, 2] > x0 - 1) & (kb_[:, 1] < z1 + 1) & (kb_[:, 3] > z0 - 1))[0] if len(kbox) else ():
        o = kept[n]
        if o.distance(q) < 0.25: q = q.difference(o.buffer(0.3, join_style=2))
    if q.is_empty or not in_cells(q): cut_n += 1; continue
    if q.geom_type != 'Polygon': q = max(q.geoms, key=lambda g: g.area)
    q = q.buffer(-0.6, join_style=2).buffer(0.6, join_style=2).simplify(0.15)
    if q.is_empty or q.geom_type != 'Polygon' or q.area < max(14, pg.area * 0.45): cut_n += 1; continue
    r = np.array(q.exterior.coords)
    gh = ground(r[:, 0], r[:, 1])
    if gh.min() < 0.3 or gh.max() - gh.min() > 5.5: cut_n += 1; continue
    kept.append(q); kbox.append(q.bounds); houses.append((b, q))
print('nhà:', len(houses), 'bỏ', cut_n)

roofs = {}
if len(sys.argv) > 1:           # màu mái: trung vị ảnh Esri trong footprint
    sys.path.insert(0, sys.argv[1])
    import mosaic
    tiles = {}
    for b, q in houses:
        c = q.centroid; tiles.setdefault((math.floor(c.x / 300), math.floor(c.y / 300)), []).append((b, q))
    for (tx, tz), lst in tiles.items():
        im = np.asarray(mosaic.grid(tx * 300 - 40, tz * 300 + 340, tx * 300 + 340, tz * 300 - 40, 0.6, 18)).astype(float)
        for b, q in lst:
            x0, z0, x1, z1 = q.buffer(-0.8).bounds if not q.buffer(-0.8).is_empty else q.bounds
            xs = np.arange(x0, x1 + .01, .8); zs = np.arange(z0, z1 + .01, .8)
            XXb, ZZb = np.meshgrid(xs, zs); ins = shapely.contains_xy(q, XXb, ZZb)
            if ins.sum() < 4: continue
            u = ((XXb[ins] - (tx * 300 - 40)) / .6).astype(int); v = ((tz * 300 + 340 - ZZb[ins]) / .6).astype(int)
            roofs[b['id']] = [int(t) for t in np.median(im[np.clip(v, 0, im.shape[0] - 1), np.clip(u, 0, im.shape[1] - 1)], axis=0)]
HO = []
for b, q in houses:
    r = np.array(shapely.geometry.polygon.orient(q, 1).exterior.coords)[:-1]
    fr = (abs(hash(b['id'])) if False else sum(map(ord, b['id'])) * 7919 % 1000) / 1000
    a = q.area
    e = dict(id=b['id'], name=b.get('name'), category=None, buildingType=None, tourism=None, amenity=None, roofType=None, roofMaterial=None, facadeColor=None, polygons=[[np.round(r, 2).tolist()]], levels=b.get('levels'), heightMeters=b.get('heightMeters'))
    for f in ('category', 'buildingType', 'tourism', 'amenity', 'shop', 'roofType', 'facadeColor'):
        if b.get(f): e[f] = b[f]
    if not b.get('levels') and not b.get('heightMeters'):   # nhà dân ven đường: 1-3 tầng, ESTIMATED
        fl = 1 if a < 45 or a > 320 or fr < .5 else (2 if fr < .88 else 3)
        e['heightMeters'] = [4.0, 7.0, 10.2][fl - 1]; e['heightStatus'] = 'ESTIMATED'
    cr = roofs.get(b['id'])
    if cr and (max(cr) < 75 or cr[1] > max(cr[0], cr[2]) + 4): cr = None      # bóng râm hoặc tán cây che mái
    if cr:
        e['roofSat'] = '#%02x%02x%02x' % tuple(cr)
        if cr[0] > cr[1] + 18 and a < 260: e['hip'] = True     # mái đỏ trên ảnh vệ tinh: mái dốc
    elif a < 90 and fr < .5: e['hip'] = True
    HO.append(e)

# ---------- cây rừng sát đường ----------
occ = unary_union([along(HALF + 4.2), road_u] + [LineString(o['p']).buffer(o['w'] / 2 + 3) for o in others.values() if o['asphalt']] + [q.buffer(2.5) for q in kept])
shapely.prepare(occ)
# sân bê tông quanh nhà và lối từ nhà ra đường
yards = []
for q in kept:
    c = q.centroid; d0 = line.distance(q)
    yards.append(q.buffer(2.4, join_style=2))
    if d0 < 24:
        yards.append(LineString([(c.x, c.y), line.interpolate(line.project(c)).coords[0]]).buffer(min(5.5, math.sqrt(q.area) * .5), cap_style=2))
yard_u = unary_union(yards); shapely.prepare(yard_u)
yv = np.clip(1 - shapely.distance(yard_u, P) / 3.75, 0, 1) * (~wat) * isl
mask[..., 5][V[:, 0], V[:, 1]] = yv * 255
clr = np.zeros((ny, nx), bool)
clr[V[:, 0], V[:, 1]] = shapely.contains_xy(occ, X, Z) | bh | wat | (yv > .4)
mask[..., 2] = clr * 255
for n, (j, i) in enumerate(cells - [j0, i0]):
    OUTM[n] = mask[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1]
OUTM.tofile(f'{OUT}/coast_mask.u8')
TR = []
for ring_d0, ring_d1, st in ((9, 62, 6.4), (62, 150, 9.5), (150, 300, 15.0)):
    bx = line.buffer(ring_d1, simplify=True) if False else line.buffer(ring_d1)
    x0, z0, x1, z1 = bx.bounds
    gxs = np.arange(x0, x1, st); gzs = np.arange(z0, z1, st)
    AX, AZ = np.meshgrid(gxs, gzs); AX = (AX + RNG.uniform(-.45, .45, AX.shape) * st).ravel(); AZ = (AZ + RNG.uniform(-.45, .45, AZ.shape) * st).ravel()
    d, k = TREE.query(np.c_[AX, AZ], distance_upper_bound=ring_d1)
    f = np.isfinite(d) & (d >= ring_d0)
    TR.append(np.c_[AX[f], AZ[f], d[f], k[f]])
TR = np.vstack(TR)
tx, tz = TR[:, 0], TR[:, 1]
g = ground(tx, tz)
gx1 = np.hypot(ground(tx + 3, tz) - ground(tx - 3, tz), ground(tx, tz + 3) - ground(tx, tz - 3)) / 6
okt = (g > 2.2) & (gx1 < 2.2) & ~shapely.contains_xy(occ, tx, tz) & ~shapely.contains_xy(water, tx, tz) & shapely.contains_xy(island.buffer(-7), tx, tz)
okt &= ~((tx > FX - 6) & (tx < FE + 6) & (tz < FZ + 6)) & ~((tz > 9396) & (tx < -13400))
yk = Y1[TR[:, 3].astype(int)]
twk = np.interp(S1[TR[:, 3].astype(int)], S, gaussian_filter1d(town.astype(float), 8))
# rừng chỉ trên sườn; đất thấp bằng phẳng (ruộng, làng) thưa
relief = np.maximum(coarse_at(tx, tz) - 4.0, 0)
prob = np.clip(relief / 12, 0.06, 1.0) * (1 - 0.75 * twk * (TR[:, 2] < 70))
okt &= RNG.random(len(tx)) < prob
# chừa mặt vách đá
fl = np.interp(S1[TR[:, 3].astype(int)], S, sides['l']['face']); fr_ = np.interp(S1[TR[:, 3].astype(int)], S, sides['r']['face'])
sidev = np.einsum('ij,ij->i', np.c_[tx, tz] - C1[TR[:, 3].astype(int)], normals(C1)[0][TR[:, 3].astype(int)])
fh = np.where(sidev > 0, fl, fr_)
okt &= TR[:, 2] - np.interp(S1[TR[:, 3].astype(int)], S, wide) > 9.4 + 0.30 * fh + np.where(fh > 1, 1.2, 0)
rel = shapely.contains_xy(unary_union(pads).buffer(3), tx, tz)
okt &= ~rel
TT = TR[okt]
sc = np.clip(RNG.normal(.95, .2, len(TT)), .55, 1.4) * np.where(TT[:, 2] < 16, .62, 1.0)
np.c_[TT[:, 0], TT[:, 1], sc].astype('<f4').tofile(f'{OUT}/coast_trees.f32')
print('cây rừng sát đường', len(TT))
np.array(ITEMS, '<f4').tofile(f'{OUT}/coast_items.f32')
print('đồ dọc đường', len(ITEMS), {t: sum(1 for i in ITEMS if i[0] == v) for t, v in TY.items()})

# ---------- nút giao: mặt nhựa liền một mảng ----------
JP = []
for c, r in zip(junction_c, (98, 58, 96, 52)):
    disk = Point(*c).buffer(r)
    parts = [line.buffer(HALF, cap_style=2).intersection(disk)]
    for n, o in others.items():
        if o.get('junction') or o['asphalt']:
            b = LineString(o['p']).buffer(o['w'] / 2, cap_style=1)
            parts.append(b.intersection(disk))
    u = unary_union(parts)
    if c == tuple(RB):
        u = unary_union([u, Point(*RB).buffer(37.5)]).difference(Point(*RB).buffer(25.0))
    trace = TRACED.get(junction_c.index(c))
    if trace is not None:          # mép nhựa khoanh trên Esri z18
        u = unary_union([u, Polygon(trace).buffer(0).intersection(disk)])
    big = []
    if c == tuple(RB):             # ba đảo cỏ tam giác, viền sơn gạch chéo
        core = line.buffer(HALF + .3)
        tri3 = [Polygon(R1(q)).difference(core) for q in ([(527, 325), (590, 268), (585, 355), (560, 348)], [(575, 480), (600, 445), (655, 505), (650, 512), (577, 497)], [(442, 500), (470, 497), (492, 518), (440, 575)])]
        big = [Polygon(R1(q)).difference(core).difference(t.buffer(.3)) for q, t in zip(([(518, 332), (606, 238), (598, 357), (560, 352)], [(568, 487), (597, 437), (690, 543), (610, 524), (570, 500)], [(436, 492), (474, 490), (500, 517), (412, 616)]), tri3)]
        u = u.difference(Point(*RB).buffer(25.0)).difference(unary_union(tri3).buffer(-.6).buffer(.6))
    u = u.buffer(3.0).buffer(-3.0).simplify(0.12)
    u = max(getattr(u, 'geoms', [u]), key=lambda g: g.area)
    yj = float(main_near(np.array([c[0]]), np.array([c[1]]))[1][0])
    tri = [t for t in shapely.constrained_delaunay_triangles(shapely.segmentize(u, 6.0)).geoms]
    tv = np.array([np.array(t.exterior.coords)[:3] for t in tri]).reshape(-1, 2)
    d, yv, _, _ = main_near(tv[:, 0], tv[:, 1])
    line_u = u.buffer(-0.35).difference(u.buffer(-0.55))
    # vạch mép chỉ vẽ ở mép thật, bỏ các đầu đường bị đĩa cắt ngang
    line_u = line_u.intersection(Point(*c).buffer(r - 1.2))
    if trace is not None:          # đảo sơn gạch chéo và vạch người đi bộ, đọc trên Esri z18
        paint = []
        T = {0: R1, 1: T12, 3: T9}[junction_c.index(c)]
        isl, zebra = {0: ([], [((612, 186), (638, 197)), ((770, 558), (766, 586)), ((393, 612), (412, 628))]),
                      1: ([[(253, 283), (308, 249), (312, 256), (262, 286)], [(385, 205), (438, 179), (444, 182), (392, 211)], [(371, 268), (380, 265), (408, 312), (402, 316)]], [((180, 345), (196, 360))]),
                      3: ([[(138, 314), (232, 304), (236, 312), (230, 321), (138, 317)], [(354, 292), (364, 284), (440, 260), (372, 297)], [(303, 363), (314, 361), (342, 482), (336, 478)]],
                          [((41, 307), (41, 333)), ((335, 507), (368, 500)), ((461, 234), (468, 269))])}[junction_c.index(c)]
        for g in [Polygon(T(q)) for q in isl] + [p for b in big for p in getattr(b, 'geoms', [b]) if p.area > 2]:
            a0, b0, a1, b1 = g.bounds
            hatch = unary_union([LineString([(a0 + t - 40, b0 - 2), (a0 + t + 40, b0 + 78)]).buffer(.22) for t in np.arange(-80, a1 - a0 + 90, 2.4)])
            paint += [g.difference(g.buffer(-.2)), g.intersection(hatch)]
        for a, b in zebra:
            a, b = T([a, b]); d_ = (b - a) / np.hypot(*(b - a)); n_ = np.array([-d_[1], d_[0]])
            for t in np.arange(.6, np.hypot(*(b - a)) - .4, 1.0):
                paint.append(LineString([a + d_ * t - n_ * 1.7, a + d_ * t + n_ * 1.7]).buffer(.24, cap_style=2))
        line_u = unary_union([line_u] + paint).intersection(u)
    lt = np.array([np.array(t.exterior.coords)[:3] for t in shapely.constrained_delaunay_triangles(shapely.segmentize(line_u, 6.0)).geoms]).reshape(-1, 2)
    _, yl, _, _ = main_near(lt[:, 0], lt[:, 1])
    JP.append(dict(c=[round(v, 2) for v in c], r=r, tri=np.round(np.c_[tv, yv], 2).ravel().tolist(), mark=np.round(np.c_[lt, yl], 2).ravel().tolist(),
                   islands=[np.round(np.array(i.coords)[:-1], 2).tolist() for i in u.interiors if Polygon(i).area > 25]))
    print('nút', c, 'đảo', [round(Polygon(i).area) for i in u.interiors])

SR = []
for n, o in others.items():
    if o.get('junction'): continue
    # nhánh chỉ vẽ tới mép mặt nhựa: bỏ phần nằm trên đường chính và mẩu thừa bên kia đường
    ls = LineString(o['p']); core = along(HALF - .4) if o.get('ext') else unary_union([along(HALF - .4), NUT])
    if ls.length < 1: continue
    rest = ls.difference(core)
    for m, g in enumerate(q for q in getattr(rest, 'geoms', [rest]) if q.geom_type == 'LineString' and (q.length > 12 or q.length > .8 * ls.length)):
        p = np.array(g.segmentize(4.0).coords); yy = np.interp([ls.project(Point(q)) for q in p], arclen(o['p']), o['y'])
        SR.append(dict(id='way/' + n + ('' if m == 0 else f'/{m}'), w=o['w'], asphalt=bool(o['asphalt']), branch=bool(o.get('branch')), p=np.round(np.c_[p, yy], 2).ravel().tolist()))
km_total = S[-1] + 510          # còn khoảng 510 m từ ngã ba tới mép bến
KM = []
for n in range(1, int(S[-1] // 1000) + 1):
    s = n * 1000.0
    for sg in (1, -1):
        a = int(np.interp(s, S, np.arange(N)))
        if sides['l' if sg > 0 else 'r']['kind'][a] in (0, 2, 3): break
    KM.append(dict(s=s, side=sg, town=n))
br = pts('314485133')
bs = sorted(float(main_near(np.array([q[0]]), np.array([q[1]]))[2][0]) for q in br)
b2 = pts('896375788'); bs2 = sorted(float(main_near(np.array([q[0]]), np.array([q[1]]))[2][0]) for q in b2)
data = dict(
    note='Đường ven biển Cát Bà (ĐT.356), tools/coast_road.py. Tim đường OSM; cao độ, taluy, rào, bồn hoa, cột, cây: ESTIMATED/trang trí.',
    step=STEP, half=HALF, sub=SUB, length=round(float(S[-1]), 1),
    main=np.round(np.c_[C, y], 2).ravel().tolist(), curve=np.round(curv, 5).tolist(), wide=np.round(wide, 2).tolist(), town=town.astype(int).tolist(), focus=in_focus.astype(int).tolist(),
    kindL=sides['l']['kind'].tolist(), kindR=sides['r']['kind'].tolist(), mouthL=sides['l']['mouth'].astype(int).tolist(), mouthR=sides['r']['mouth'].astype(int).tolist(),
    faceL=np.round(sides['l']['face'], 2).tolist(), faceR=np.round(sides['r']['face'], 2).tolist(),
    side=SR, junctions=JP, roundabout=[float(RB[0]), float(RB[1]), 25.0, yrb], stops=stops, km=KM, bridges=[[round(v, 1) for v in bs], [round(v, 1) for v in bs2]],
    pavilions=[{**p, 'area': np.round(np.array(p['area'].exterior.coords)[:-1], 2).tolist()} for p in PAV], end=dict(x=END[0], z=END[1], y=3.0, half=HALF),
    place=dict(id='duong-ven-bien', name='Đường ven biển Cát Bà', type='road', source='OSM ĐT.356 + Esri + ảnh báo chí 2022-2026', game=[-8357.0, 5191.0], look=[-8395.0, 5185.0]))
json.dump(data, open(f'{OUT}/coast_road.json', 'w'), ensure_ascii=False, separators=(',', ':'))
json.dump(dict(note='Nhà ven đường ven biển: footprint OSM/Overture; số tầng ESTIMATED; màu mái đo trên Esri.', buildings=HO), open(f'{OUT}/coast_buildings.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print({f: os.path.getsize(f'{OUT}/{f}') for f in ('coast_road.json', 'coast_buildings.json', 'coast_ground.f32', 'coast_mask.u8', 'coast_items.f32', 'coast_trees.f32')})
