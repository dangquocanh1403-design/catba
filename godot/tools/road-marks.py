"""Vạch sơn quanh quảng trường trung tâm Cát Bà theo video drone người dùng gửi:
- vạch qua đường (zebra) tại chỗ lối đi bộ OSM cắt Phố Cát Bà (vị trí theo OSM, VERIFIED giao cắt; vạch là ESTIMATED),
- dải kẻ ô chéo vàng dọc mép quảng trường giáp đường (theo video, ESTIMATED).
Chạy sau park-strip.py. Ghi vào data/xanh_features.json mục "marks"."""
import json, math
import numpy as np
from shapely.geometry import LineString, Point, Polygon
D = 'data/'
L = json.load(open(D + 'focus_layers.json'))
R = {r['id']: r for r in L['roads']}
prof = json.load(open(D + 'road_profiles.json'))
f = json.load(open(D + 'xanh_features.json'))
plaza = Polygon(f['plaza']['ring'])
centre = plaza.centroid
MAIN = [i for i, r in R.items() if r['kind'] == 'main']

def ph(rid, x, z):
    p = prof.get(rid)
    best, bh = 1e9, None
    for a, b in zip(p[:-1], p[1:]):
        if a[2] is None or b[2] is None:
            continue
        s = LineString([(a[0], a[1]), (b[0], b[1])])
        d = s.distance(Point(x, z))
        if d < best:
            t = s.project(Point(x, z)) / max(s.length, 1e-6)
            best, bh = d, a[2] + (b[2] - a[2]) * t
    return round(bh, 2)

zebras = []
for mid in MAIN:
    m = R[mid]
    ml = LineString(m['points'])
    if ml.distance(centre) > 400:
        continue
    for r in R.values():
        if r['kind'] != 'path' or len(r['points']) < 2:
            continue
        x = ml.intersection(LineString(r['points']))
        for p in getattr(x, 'geoms', [x]):
            if p.is_empty or p.geom_type != 'Point' or p.distance(centre) > 380:
                continue
            s = ml.project(p)
            q0, q1 = ml.interpolate(max(s - 1, 0)), ml.interpolate(min(s + 1, ml.length))
            d = np.array([q1.x - q0.x, q1.y - q0.y]); d /= np.linalg.norm(d)
            if any(math.dist(z['c'][:2], (p.x, p.y)) < 6 for z in zebras):
                continue
            zebras.append({'c': [round(p.x, 2), round(p.y, 2), ph(mid, p.x, p.y)], 'dir': [round(d[0], 3), round(d[1], 3)],
                           'width': float(m['width']), 'road': mid, 'path': r['id']})
# Dải ô chéo vàng: giữa mép phải Phố Cát Bà (way/39577921) và mép quảng trường, dọc đoạn giáp quảng trường.
a = LineString(R['way/39577921:0']['points'])
half = float(R['way/39577921:0']['width']) / 2
hatch = []
s0, s1 = a.project(Point(197, -313)), a.project(Point(250, -385))
for s in np.arange(s0, s1, 1.0):
    p = a.interpolate(s); q = a.interpolate(min(s + 0.5, a.length)); o = a.interpolate(max(s - 0.5, 0))
    d = np.array([q.x - o.x, q.y - o.y]); d /= np.linalg.norm(d)
    n = np.array([d[1], -d[0]])  # phải theo chiều way
    c = np.array([p.x, p.y])
    if plaza.distance(Point(*(c + n * 4))) > plaza.distance(Point(*(c - n * 4))):
        n = -n
    gap = plaza.distance(Point(*c))
    hatch.append([round(c[0], 2), round(c[1], 2), ph('way/39577921:0', p.x, p.y), round(n[0], 3), round(n[1], 3), round(half + 0.25, 2), round(max(gap - 0.3, half + 1.5), 2)])
# Phố Cát Bà cạnh quảng trường: OSM vẽ 2 way một chiều cách nhau ~11 m (tim mỗi chiều). Video cho thấy đây là MỘT mặt
# đường liền có vạch tim vàng -> lấp mặt đường giữa hai mép trong, vạch tim vàng ở giữa (ESTIMATED theo video).
b = LineString(R['way/85704815:0']['points'])
hb = float(R['way/85704815:0']['width']) / 2
gap = []
for s in np.arange(a.project(Point(120, -258)), a.project(Point(250, -385)), 2.0):
    p = a.interpolate(s)
    q = b.interpolate(b.project(p))
    d = math.dist((p.x, p.y), (q.x, q.y))
    if d > 14 or d < half + hb + 0.5:
        continue
    u = np.array([q.x - p.x, q.y - p.y]) / d
    pa = np.array([p.x, p.y]) + u * 0.4
    pb = np.array([q.x, q.y]) + u * 2.6  # dải hiển thị của chiều kia lệch so với tim OSM: phủ qua cả vỉa hè thừa
    gap.append([round(pa[0], 2), round(pa[1], 2), ph('way/39577921:0', p.x, p.y), round(pb[0], 2), round(pb[1], 2), ph('way/85704815:0', q.x, q.y)])
ring = [g[:2] for g in gap] + [g[3:5] for g in reversed(gap)]
fj = json.load(open(D + 'focus.json'))
gpoly = Polygon(ring).buffer(6.0)
gground = []
for j in range(fj['nz']):
    z = fj['zTop'] - j * fj['step']
    if z < gpoly.bounds[1] - 6 or z > gpoly.bounds[3] + 6:
        continue
    for i in range(fj['nx']):
        x = fj['x0'] + i * fj['step']
        if gpoly.contains(Point(x, z)):
            gground.append([i, j, round(min(ph('way/39577921:0', x, z), ph('way/85704815:0', x, z)) - 0.25, 2)])
f['road_gap'] = {'strip': gap, 'ring': ring, 'ground': gground}
# Cây tán lá dày dọc vỉa hè Phố Cát Bà quanh quảng trường như video (TRANG TRÍ): mỗi bên 10 m/cây, tránh nhà,
# lòng đường, quảng trường, công viên, kênh.
from shapely.ops import unary_union
Bs = unary_union([Polygon(bb['polygons'][0][0]).buffer(1.2) for bb in L['buildings'] if len(bb['polygons'][0][0]) > 3])
Rs = unary_union([LineString(r['points']).buffer(float(r['width']) / 2 + 1.0) for r in R.values() if r['kind'] != 'path' and len(r['points']) > 1])
lake = Polygon(json.load(open(D + 'lakes.json'))['lakes'][1]['ring']).buffer(8)
parkp = unary_union([Polygon(q) for q in f['park']['polygons']])
gapp = Polygon(ring)
avoid = unary_union([Bs, Rs, lake, plaza.buffer(1), parkp, gapp, Point(*f['memorial']['center']).buffer(9)])
st = []
for mid in MAIN:
    ml = LineString(R[mid]['points'])
    off = float(R[mid]['width']) / 2 + 2.4
    for sd in (1, -1):
        for s in np.arange(5.0 if sd > 0 else 10.0, ml.length, 10.0):
            p = ml.interpolate(s)
            if p.distance(centre) > 450:
                continue
            q = ml.interpolate(min(s + 0.5, ml.length)); o = ml.interpolate(max(s - 0.5, 0))
            d = np.array([q.x - o.x, q.y - o.y]); d /= max(np.linalg.norm(d), 1e-6)
            t = np.array([p.x, p.y]) + np.array([-d[1], d[0]]) * off * sd
            pt = Point(*t)
            if avoid.contains(pt) or any(math.dist(t, u[:2]) < 6 for u in st):
                continue
            st.append([round(t[0], 1), round(t[1], 1), round(0.55 + 0.25 * ((s * 7.3) % 1.0), 2), round((s * 1.7) % 6.28, 2)])
f['street_trees'] = st
print('street trees', len(st))
f['marks'] = {'zebras': zebras, 'hatch': hatch,
              'note': 'Vạch qua đường tại giao cắt lối đi bộ OSM với Phố Cát Bà; dải ô chéo vàng theo video. Hình vạch ESTIMATED.'}
json.dump(f, open(D + 'xanh_features.json', 'w'), ensure_ascii=False, indent=1)
print('zebra', len(zebras), 'hatch samples', len(hatch), [ (z['c'][:2]) for z in zebras])
