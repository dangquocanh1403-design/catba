#!/usr/bin/env python3
"""Mặt đất và mặt bằng bến phà Cái Viềng (v39). Chạy: python3 tools/cai_vieng.py [ảnh-nắn.png]

Đọc: data/elevation.f32 (viền mảnh khớp lưới 30 m), ảnh Esri z18 đã nắn theo tọa độ game (chỉ để ĐO vùng nước, bùn, cây ngập mặn;
không đưa ảnh vào game). Không có ảnh thì dùng lại data/cai_vieng_class.png.
Ghi: data/cai_vieng.json, cai_vieng.f32 (mặt đất vẽ), cai_vieng_top.f32 (mặt đi được), cai_vieng.u8 (bùn, đất, cỏ, đá), cai_vieng_class.png.

VERIFIED: vị trí, đường bao lấy từ Esri z18 (01/2026) và OSM/Overture. ESTIMATED: mọi cao độ (sân bến 3,0 m, bờ bùn, đê, đáy đầm), vì ở đây chỉ có DEM 30 m.
"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from shapely.geometry import LineString, Point, Polygon, MultiPolygon
from shapely.ops import unary_union

D = Path(__file__).resolve().parent.parent / 'data'
STEP = 2.5
SUB = 12
SEA = -0.25
PAVE = 3.0
GROUND = 2.92
C0, C1 = 13, 41      # nút 30 m theo cột (x = west + (c + 0,5)·30)
Z_TOP, Z_LOW = 10496.482, 9416.482

man = json.loads((D / 'manifest.json').read_text())['terrain']
W, N, NX, NZ = man['origin'][0], man['origin'][1], man['width'], man['height']
dem = np.fromfile(D / man['file'], '<f4').reshape(NZ, NX)
X0 = W + (C0 + .5) * 30
R0 = round((N - Z_TOP) / 30 - .5)
R1 = round((N - Z_LOW) / 30 - .5)
nx, nz = (C1 - C0) * SUB + 1, (R1 - R0) * SUB + 1
X1 = X0 + (nx - 1) * STEP
xs = X0 + np.arange(nx) * STEP
zs = Z_TOP - np.arange(nz) * STEP
GX, GZ = np.meshgrid(xs, zs)

# ---------- hình đo trên ảnh (tọa độ game) ----------
RAMP = {'a': [-14082.5, 9843.0], 'b': [-14064.0, 9883.0], 'len': 27.0, 'under': 10.0, 'top': PAVE, 'edge': 0.15}
ROAD = [[-13928.0, 9786.8], [-13912.3, 9772.5], [-13903.0, 9762.4], [-13894.4, 9752.0], [-13882.5, 9736.0], [-13870.37, 9718.88], [-13697.30, 9425.39]]
ROAD_ON = [[-13677.0, 9396.6]]           # đoạn sau điểm nối: phần đường ven biển vẽ, ở đây chỉ đắp nền
YARD = [[-14082.5, 9843.0], [-14064.0, 9883.0], [-14059.0, 9879.0], [-14060.6, 9876.6], [-14027.0, 9851.6], [-14012.0, 9843.4], [-13998.0, 9835.4], [-13957.0, 9811.6],
        [-13921.5, 9789.0], [-13924.0, 9777.6], [-13934.0, 9786.0], [-13951.0, 9797.5], [-13970.0, 9802.0], [-13990.0, 9809.5], [-14006.0, 9816.0], [-14018.0, 9812.0], [-14038.0, 9820.0], [-14060.0, 9831.0]]
WALK_N = [[-14020.0, 9857.5], [-14012.0, 9843.4], [-13998.0, 9835.4], [-13957.0, 9811.6], [-13921.5, 9789.0], [-13919.0, 9792.6], [-13955.0, 9815.6], [-13996.0, 9839.6], [-14006.0, 9846.0], [-14016.0, 9860.0]]
WALK_S = [[-13924.0, 9777.6], [-13934.0, 9786.0], [-13951.0, 9797.5], [-13970.0, 9802.0], [-13990.0, 9809.5], [-14006.0, 9816.0], [-14008.0, 9810.0], [-13992.0, 9804.0], [-13972.0, 9796.0], [-13953.0, 9792.6], [-13937.0, 9781.8], [-13927.0, 9773.0]]
PLATFORM = [[-14084.0, 9842.0], [-14060.0, 9829.0], [-14040.0, 9819.0], [-14016.0, 9808.0], [-14000.0, 9799.0], [-13988.0, 9794.0], [-13976.0, 9783.0], [-13972.0, 9770.0], [-13962.0, 9759.0],
            [-13948.0, 9753.0], [-13932.0, 9754.0], [-13913.0, 9764.0], [-13880.0, 9760.0], [-13868.0, 9770.0], [-13860.0, 9786.0], [-13874.0, 9790.0], [-13892.0, 9789.0], [-13897.0, 9800.0], [-13884.0, 9812.0],
            [-13882.0, 9834.0], [-13896.0, 9850.0], [-13916.0, 9859.0], [-13936.0, 9863.0], [-13960.0, 9880.0], [-13974.0, 9897.0], [-13985.0, 9898.0], [-13998.0, 9886.0], [-14006.0, 9884.0], [-14022.0, 9878.0],
            [-14034.0, 9882.5], [-14051.0, 9895.0], [-14060.0, 9890.0], [-14064.0, 9885.0]]
DIRT = [[-13996.0, 9884.0], [-13984.0, 9896.0], [-13974.0, 9895.0], [-13960.0, 9878.0], [-13936.0, 9861.0], [-13916.0, 9856.0], [-13898.0, 9847.0], [-13886.0, 9833.0], [-13888.0, 9812.0], [-13901.0, 9799.0],
        [-13912.0, 9790.0], [-13919.0, 9792.6], [-13955.0, 9815.6], [-13975.0, 9827.0], [-13982.0, 9846.0], [-13976.0, 9862.0]]
DYKES = [  # [tim, bề rộng mặt, cao]
    ([[-13962, 9762], [-13968, 9753], [-13982, 9728], [-13988, 9700], [-13989, 9668], [-13983, 9642], [-13974, 9614], [-13960, 9583], [-13940, 9552], [-13915, 9524], [-13880, 9486], [-13845, 9452], [-13815, 9420], [-13800, 9405]], 4.5, 2.4),
    ([[-13908, 9778], [-13888, 9784], [-13868, 9786], [-13853, 9787], [-13800, 9843], [-13768, 9883], [-13748, 9918], [-13737, 9935], [-13722, 9965], [-13712, 9995], [-13695, 10046], [-13670, 10090], [-13640, 10130],
      [-13600, 10190], [-13565, 10240], [-13535, 10290], [-13518, 10330], [-13505, 10365], [-13480, 10420], [-13445, 10470], [-13400, 10492]], 5.0, 2.2),
    ([[-13737, 9935], [-13770, 9950], [-13808, 9975], [-13845, 9990], [-13840, 10000], [-13795, 10070], [-13740, 10170], [-13690, 10240], [-13645, 10305], [-13630, 10322], [-13590, 10312], [-13545, 10295]], 2.8, 1.7),
    ([[-13745, 9922], [-13700, 9895], [-13688, 9855], [-13660, 9810], [-13664, 9800], [-13630, 9765], [-13602, 9745], [-13505, 9905], [-13417, 9985]], 2.6, 1.7),
    ([[-13660, 9803], [-13548, 9955]], 2.8, 1.8),
    ([[-13866, 9764], [-13842, 9769], [-13800, 9738], [-13740, 9685], [-13710, 9643], [-13675, 9660], [-13640, 9612], [-13600, 9580], [-13560, 9548], [-13547, 9500], [-13550, 9416]], 3.2, 1.8),
    ([[-13505, 9905], [-13548, 9955], [-13600, 10002], [-13637, 10033], [-13600, 10112]], 2.6, 1.6),
    ([[-13535, 9825], [-13580, 9690], [-13490, 9660], [-13425, 9750], [-13535, 9825]], 2.6, 1.7),
    ([[-14262, 10242], [-14225, 10210], [-14190, 10170], [-14150, 10160], [-14075, 10178], [-14010, 10195], [-13975, 10215], [-13930, 10270], [-13868, 10335], [-13830, 10385], [-13795, 10430], [-13730, 10500]], 4.0, 2.0),
]
ISLET = None  # chân trụ cáp treo giữa biển vẽ riêng trong scripts/cai_vieng.gd


# ---------- phân loại ảnh vệ tinh ----------
def classes():
    out = D / 'cai_vieng_class.png'
    if len(sys.argv) > 1:
        im = np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(np.float32)  # 0,5 m, góc trên trái (X0, Z_TOP)
        r, g, b = [nd.gaussian_filter(im[..., k], 3.0) for k in range(3)]
        lum = (r + g + b) / 3
        mang = ((g - b) / (r + g + b) > .14) & (lum < 80) & (g > r)
        land = (r - g > 5) | mang
        def clean(m, px):
            for v in (True, False):
                lab, n = nd.label(m == v)
                size = nd.sum(np.ones_like(lab), lab, np.arange(n + 1))
                small = size[lab] < px
                small[lab == 0] = False
                m = np.where(small, not v, m)
            return m
        mang, land = clean(mang, 160), clean(land, 900)
        a = np.zeros(mang.shape, np.uint8)
        a[land] = 120
        a[mang] = 255
        Image.fromarray(a).save(out)
    return np.asarray(Image.open(out))


cls = classes()
S = 0.5
H, WD = cls.shape
def raster(shape):
    """Đa giác shapely -> mặt nạ 0,5 m."""
    im = Image.new('L', (WD, H)); d = ImageDraw.Draw(im)
    for p in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
        d.polygon([((x - X0) / S, (Z_TOP - z) / S) for x, z in p.exterior.coords], fill=1)
        for q in p.interiors:
            d.polygon([((x - X0) / S, (Z_TOP - z) / S) for x, z in q.coords], fill=0)
    return np.asarray(im) > 0
def away(m):  # m: khoảng cách ra tới vùng
    return nd.distance_transform_edt(~m) * S if m.any() else np.full(m.shape, 999.0)
def nodes(a):
    return a[np.clip(np.arange(nz) * 5, 0, H - 1)][:, np.clip(np.arange(nx) * 5, 0, WD - 1)]

mang, land = cls == 255, nd.binary_closing(cls >= 100, iterations=5)
yy, xx = np.mgrid[0:H, 0:WD]
px, pz = X0 + xx * S, Z_TOP - yy * S
# Bãi bùn phía biển: ngoài đê, tây nam bến. Ảnh chụp lúc nước đục nâu phủ mỏng: phần sát bờ lộ ra, ra xa chìm dần.
dyke_line = LineString(DYKES[0][0])
sea_side = raster(Polygon([[-14300, 9400], [-14300, 9870]] + [[-14110, 9856], [-14084, 9842], [-14040, 9820], [-13988, 9794]] + DYKES[0][0] + [[-13800, 9400]]))
land_auto = land & ~sea_side
h = np.where(land_auto, np.minimum(.24, SEA + .10 + .10 * nd.distance_transform_edt(land_auto) * S), np.maximum(-2.1, SEA - .10 - .30 * away(land_auto)))
shore = unary_union([Polygon(PLATFORM), dyke_line.buffer(3)])
ds = away(raster(shore))
wob = nd.gaussian_filter(np.random.default_rng(39).standard_normal((H // 8 + 2, WD // 8 + 2)), 3)
wob = nd.zoom(wob / wob.std(), 8, order=1)[:H, :WD]
flat = np.interp(ds + wob * 7, [0, 6, 40, 62, 90, 140], [.55, .30, .06, -.42, -1.5, -2.4])
north = np.clip((pz - 9800) / 40, 0, 1) * np.clip((-14020 - px) / 30, 0, 1)  # bên hông dốc phà: bãi hẹp lại
flat = np.where(sea_side, np.interp(ds + 18 * north + wob * 3, [0, 6, 40, 62, 90, 140], [.55, .30, .06, -.42, -1.5, -2.4]), flat)
h = np.where(sea_side, flat, h)
h = np.where(mang, np.maximum(h, -.12), h)
h += wob * .03 * (h > SEA)
# Luồng trước dốc phà và cạnh cầu tàu: đủ sâu cho phà đỗ.
deep = raster(unary_union([LineString([[-14094, 9874], [-14150, 9932]]).buffer(16), LineString([[-14060, 9900], [-14010, 9925]]).buffer(11), Point(-13993, 9899).buffer(6)]))
h = np.minimum(h, np.interp(away(deep), [0, 14], [-2.4, 1.0]))

road = LineString(ROAD + ROAD_ON)
ARCH = {'c': [-13743.0, 9502.0], 'long': 26.0, 'wide': 25.0, 'high': 17.88}
arch_d = np.array(ROAD[-1]) - np.array(ROAD[-2]); arch_d /= np.linalg.norm(arch_d)
ARCH['d'] = arch_d.tolist()
ARCH['c'] = list(LineString(ROAD).interpolate(LineString(ROAD).project(Point(ARCH['c']))).coords[0])
arch_pad = LineString([np.array(ARCH['c']) - arch_d * 17, np.array(ARCH['c']) + arch_d * 17]).buffer(15.5, cap_style=2)
bank = unary_union([road.buffer(9.6), arch_pad])
solid = np.full(h.shape, -99.0)
for shape, top, slope in [(Polygon(PLATFORM), GROUND, 1.25), (bank, GROUND, 1.7)]:
    solid = np.maximum(solid, top - away(raster(shape)) / slope)
for line, width, top in DYKES:
    solid = np.maximum(solid, top + wob * .06 - np.maximum(away(raster(LineString(line).buffer(width / 2))) - 0, 0) / 1.5)
on_bank = solid > h
h = np.maximum(h, solid)

# Dốc phà và mặt lát: mặt thật vẽ bằng khối riêng, đất hạ xuống dưới.
a, b = np.array(RAMP['a']), np.array(RAMP['b'])
v = (b - a) / np.linalg.norm(b - a); wdir = np.array([-v[1], v[0]])
RAMP['v'], RAMP['w'], RAMP['width'] = v.tolist(), wdir.tolist(), float(np.linalg.norm(b - a))
full = RAMP['len'] + RAMP['under']
ramp = Polygon([a, b, b + wdir * full, a + wdir * full])
t = (px - a[0]) * wdir[0] + (pz - a[1]) * wdir[1]
ramp_y = PAVE - (PAVE - RAMP['edge']) / RAMP['len'] * t
yard = Polygon(YARD).buffer(0)
ribbon = LineString(ROAD).buffer(6.0, cap_style=2, join_style=1)
asphalt = yard
way = ribbon.difference(yard).buffer(0)
walks = [Polygon(WALK_N).buffer(0), Polygon(WALK_S).buffer(0)]
verge = LineString(ROAD).buffer(7.5, cap_style=2, join_style=1).difference(unary_union([yard, ribbon] + walks)).buffer(0)
paved = unary_union([yard, ribbon, verge] + walks)
top = h.copy()
rm, pm = raster(ramp), raster(paved)
h = np.where(rm, np.minimum(h, ramp_y - .35), h)
under = away(rm)
h = np.where((under < 4) & ~rm & (t > 0), np.minimum(h, np.maximum(ramp_y - .1, SEA - .4) + .02), h)  # hai bên dốc: đất không trùm lên mép
h = np.where(nd.distance_transform_edt(pm) * S > 2.6, h - .25, h)
top = np.where(rm, ramp_y, np.where(pm, PAVE, np.where(under < 4, h, top)))

hn, tn = nodes(h).astype(np.float32), nodes(top).astype(np.float32)
# ---------- viền mảnh khớp lưới 30 m ----------
# Đáy biển hiển thị của terrain.gd (khoảng cách 4 hướng tới ô đất, m).
from collections import deque
land30 = dem > -900
dist = np.where(land30, 0, -1); q = deque(zip(*np.nonzero(land30)))
while q:
    j, i = q.popleft()
    for dj, di in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        y, x = j + dj, i + di
        if 0 <= y < NZ and 0 <= x < NX and dist[y, x] < 0:
            dist[y, x] = dist[j, i] + 1
            if dist[y, x] < 16: q.append((y, x))
sea_floor = np.where(dist < 0, -12.0, -np.minimum(.35 + dist * 30 * .06, 12.0))
coarse = np.where(land30, np.maximum(dem, 0), sea_floor)
fi, fj = (GX - W) / 30 - .5, (N - GZ) / 30 - .5
i, j = np.clip(np.floor(fi + 1e-6).astype(int), 0, NX - 2), np.clip(np.floor(fj + 1e-6).astype(int), 0, NZ - 2)
tx, tz = fi - i, fj - j
ha, hb, hc, hd = coarse[j, i], coarse[j, i + 1], coarse[j + 1, i], coarse[j + 1, i + 1]
cg = np.where(tx + tz <= 1, ha + (hb - ha) * tx + (hc - ha) * tz, hd + (hc - hd) * (1 - tx) + (hb - hd) * (1 - tz))
edge = np.minimum(np.minimum(GX - X0, X1 - GX), np.minimum(Z_TOP - GZ, GZ - Z_LOW))
k = np.clip(edge / 22.5, 0, 1); k = k * k * (3 - 2 * k)
# Nền đường ở mép nam: cả hai mảnh dùng chung một công thức nên không hở khe.
dr = np.vectorize(lambda x, z: road.distance(Point(x, z)))(GX, GZ) if False else nodes(away(raster(LineString(ROAD + ROAD_ON + [[-13665.4, 9385.0]]).buffer(8.0))))
line = LineString(ROAD + ROAD_ON + [[-13665.4, 9385.0]])
low = np.array([max(cg[-1, c], 2.92 - max(0, line.distance(Point(xs[c], Z_LOW)) - 8.0) / 2) for c in range(nx)])
cg[-1] = low
rowk = np.clip((GZ - Z_LOW) / 22.5, 0, 1); rowk = rowk * rowk * (3 - 2 * rowk)
mix = np.where(GZ - Z_LOW < np.minimum(np.minimum(GX - X0, X1 - GX), Z_TOP - GZ), low[None, :], cg)
hn, tn = (mix * (1 - k) + hn * k).astype(np.float32), (mix * (1 - k) + tn * k).astype(np.float32)
hn.tofile(D / 'cai_vieng.f32'); tn.tofile(D / 'cai_vieng_top.f32')

# ---------- lớp phủ: bùn, đất khô, cỏ, đá/bê tông ----------
soil = raster(Polygon(DIRT)) | raster(Polygon(PLATFORM)) | raster(LineString(DYKES[1][0]).buffer(2.4)) | raster(dyke_line.buffer(1.6))
rubble = (away(raster(Polygon([[-14100, 9850], [-14084, 9845], [-14040, 9823], [-13995, 9801], [-13985, 9795], [-13993, 9786], [-14030, 9800], [-14075, 9822], [-14100, 9838]]))) < 1) \
    | ((away(raster(dyke_line.buffer(.6))) < 9) & sea_side) | raster(Polygon([[-14066, 9882], [-14056, 9890], [-14036, 9880], [-14030, 9886], [-14056, 9899], [-14072, 9893]]))
grass = on_bank & ~soil & ~rubble
m = np.stack([1.0 - np.clip(on_bank * 1.0, 0, 1), soil & ~rubble, grass, rubble], -1).astype(np.float32)
m = np.stack([nd.gaussian_filter(m[..., c], 2.0) for c in range(4)], -1)
m /= np.maximum(m.sum(-1, keepdims=True), 1e-3)
mn = np.stack([nodes(m[..., c]) for c in range(4)], -1)
(np.clip(mn * 255, 0, 255)).astype(np.uint8).tofile(D / 'cai_vieng.u8')

# ---------- cây ngập mặn ----------
rng = np.random.default_rng(1604)
ok = mang & (away(pm | rm) > 5) & ~nd.binary_dilation(solid > .9, iterations=2) & (away(raster(Polygon(PLATFORM))) > 1)
inner = nd.distance_transform_edt(ok) * S
trees, grid = [], {}
for _ in range(420000):
    x, z = rng.uniform(X0 + 4, X1 - 4), rng.uniform(Z_LOW + 4, Z_TOP - 4)
    r, c = int((Z_TOP - z) / S), int((x - X0) / S)
    if not ok[r, c]: continue
    key = (int(x // 3.8), int(z // 3.8))
    if any((x - q[0]) ** 2 + (z - q[1]) ** 2 < 3.8 ** 2 for a_ in (-1, 0, 1) for b_ in (-1, 0, 1) for q in grid.get((key[0] + a_, key[1] + b_), [])): continue
    s = float(np.interp(inner[r, c], [0, 8], [.6, 1.0]) * rng.uniform(.8, 1.2))
    grid.setdefault(key, []).append((x, z)); trees.append([round(x, 1), round(z, 1), round(s, 2)])
# Cây bụi trên bờ đê, taluy đường.
bushes = []
for line_, width, top_ in DYKES:
    L = LineString(line_)
    for d in np.arange(4, L.length, 3.1):
        p, q_ = L.interpolate(d), L.interpolate(min(d + .5, L.length))
        for side in (-1, 1):
            if rng.random() < .55: continue
            n_ = np.array([-(q_.y - p.y), q_.x - p.x]); n_ = n_ / max(np.linalg.norm(n_), 1e-6) * side * (width / 2 + rng.uniform(.6, 2.0))
            bushes.append([round(p.x + n_[0], 1), round(p.y + n_[1], 1)])
keep = unary_union([paved.buffer(2.0), Polygon(PLATFORM).buffer(1), ramp.buffer(3)])
bushes = [q for q in bushes if not keep.contains(Point(q)) and X0 + 3 < q[0] < X1 - 3 and Z_LOW + 3 < q[1] < Z_TOP - 3]

def rings(shape):
    out = []
    for p in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
        p = p.buffer(-.02, join_style=2).buffer(.02, join_style=2)
        if p.geom_type != 'Polygon':
            p = max(p.geoms, key=lambda q: q.area)
        p = p.simplify(.05)
        if p.area < 1 or p.interiors:
            assert not p.interiors, 'đa giác có lỗ'
            continue
        out.append([[round(x, 2), round(z, 2)] for x, z in list(p.exterior.coords)[:-1]])
    return out

json.dump({
    'x0': X0, 'zTop': Z_TOP, 'step': STEP, 'nx': nx, 'nz': nz, 'c0': C0, 'r0': R0, 'cols': C1 - C0, 'rows': R1 - R0,
    'pave': PAVE, 'ramp': RAMP, 'road': ROAD, 'yard': rings(asphalt), 'way': rings(way), 'walks': [r for w_ in walks for r in rings(w_)], 'verge': rings(verge),
    'platform': PLATFORM, 'dirt': DIRT, 'dyke': DYKES[0][0], 'mangroves': trees, 'bushes': bushes,
    'moored': [[-13886.5, 10154.0, -0.15, 0.989], [-13868.5, 10156.0, -0.15, 0.989]], 'arch': ARCH, 'place': {'id': 'cai-vieng', 'game': [-14030.0, 9834.0], 'look': [-14090.0, 9868.0]},
}, open(D / 'cai_vieng.json', 'w'), separators=(',', ':'))
print('lưới %dx%d, x %.1f..%.1f, z %.1f..%.1f' % (nx, nz, X0, X1, Z_LOW, Z_TOP), '| cây ngập mặn', len(trees), '| bụi', len(bushes), '| cao %.2f..%.2f' % (hn.min(), hn.max()))
if '--view' in sys.argv:
    Image.fromarray(np.clip((hn + 2.5) / 6 * 255, 0, 255).astype(np.uint8)).resize((nx * 4, nz * 4), 0).save('/tmp/h.png')
