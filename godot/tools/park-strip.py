"""Dải công viên giữa Phố Cát Bà và kênh Xanh Island (theo video drone + ảnh Esri).
Chạy sau bake-roads/bake-lakes và sau khi xanh_features.json có "plaza".
Ghi vào data/xanh_features.json mục "park": bãi cỏ (mảnh 2 m), mặt lối đi theo LỐI ĐI OSM (VERIFIED vị trí),
viền bó lối đi, hàng rào cây phía đường, cây tán lá (TRANG TRÍ, vị trí ngẫu nhiên có hạt cố định)."""
import json, random, math
import numpy as np
from shapely.geometry import LineString, Polygon, Point, MultiPolygon, box
from shapely.ops import unary_union
from PIL import Image

D = 'data/'
lake = json.load(open(D + 'lakes.json'))['lakes'][1]
LP = Polygon(lake['ring'])
can = LineString(lake['ring'][22:34])
L = json.load(open(D + 'focus_layers.json'))
R = {r['id']: r for r in L['roads']}
prof = json.load(open(D + 'road_profiles.json'))
MAIN = ['way/1414688776:0', 'way/1414688778:0', 'way/39577921:0', 'way/85704815:0']
roads = unary_union([LineString(r['points']).buffer(r['width'] / 2 + 3.2) for r in R.values() if r['kind'] != 'path' and len(r['points']) > 1])
mainb = unary_union([LineString(R[i]['points']).buffer(0.1) for i in MAIN])
B = unary_union([Polygon(b['polygons'][0][0]).buffer(1) for b in L['buildings'] if len(b['polygons'][0][0]) > 3])
f = json.load(open(D + 'xanh_features.json'))
plaza = Polygon(f['plaza']['ring']).buffer(8)
zone = can.buffer(45).difference(LP.buffer(6.5)).difference(roads).difference(B).difference(plaza)
parts = [p for p in zone.geoms if p.distance(LP) < 7 and p.area > 2000 and p.distance(mainb) < 12]
park = unary_union(parts).intersection(box(-1e4, -835, 1e4, 1e4)).buffer(-0.3).buffer(0.3).simplify(0.6)
polys = [g for g in (park.geoms if isinstance(park, MultiPolygon) else [park]) if g.area > 500]
park = unary_union(polys)

# Lối đi OSM trong công viên, chiều rộng theo dữ liệu đường (ESTIMATED nếu OSM không ghi).
paths = []
for r in R.values():
    if r['kind'] != 'path' or len(r['points']) < 2:
        continue
    ls = LineString(r['points'])
    if ls.intersects(park.buffer(2)):
        paths.append((r, ls))
pbuf = unary_union([ls.buffer(max(float(r['width']), 2.0) / 2, cap_style=1, join_style=1) for r, ls in paths])
walk = pbuf.intersection(park)
lawn = park.difference(pbuf)

def profile_h(x, z, src=None):
    best, bh = 1e9, None
    for r, ls in (src or paths):
        p = prof.get(r['id'])
        if not p:
            continue
        for a, b in zip(p[:-1], p[1:]):
            if a[2] is None or b[2] is None:
                continue
            seg = LineString([(a[0], a[1]), (b[0], b[1])])
            d = seg.distance(Point(x, z))
            if d < best:
                t = seg.project(Point(x, z)) / max(seg.length, 1e-6)
                best, bh = d, a[2] + (b[2] - a[2]) * t
    return round(bh, 2) if bh is not None and best < (4 if src is None else 14) else None

def cells(geom, step=2.0, with_h=False, src=None):
    out = []
    minx, minz, maxx, maxz = geom.bounds
    for x in np.arange(math.floor(minx / step) * step, maxx, step):
        for z in np.arange(math.floor(minz / step) * step, maxz, step):
            c = geom.intersection(box(x, z, x + step, z + step))
            for g in (c.geoms if hasattr(c, 'geoms') else [c]):
                if g.geom_type != 'Polygon' or g.area < 0.02:
                    continue
                g = g.simplify(0.02)
                ring = list(g.exterior.coords)[:-1]
                pts = [[round(px, 2), round(pz, 2)] + ([profile_h(px, pz, src)] if with_h else []) for px, pz in ring]
                out.append(pts)
    return out

edges = []
eb = pbuf.boundary.intersection(park.buffer(-0.2))
for g in (eb.geoms if hasattr(eb, 'geoms') else [eb]):
    if g.geom_type == 'LineString' and g.length > 1:
        edges.append([[round(x, 2), round(z, 2), profile_h(x, z)] for x, z in g.segmentize(2.0).coords])

rt = json.load(open(D + 'roads_tex.json'))
RI = np.asarray(Image.open(D + 'roads.png'))
random.seed(7)
trees = []
inner = lawn.buffer(-1.6).difference(Point(*f['memorial']['center']).buffer(float(f['memorial']['bed_radius']) + 3))
for P in polys:
    minx, minz, maxx, maxz = P.bounds
    for x in np.arange(minx, maxx, 7.5):
        for z in np.arange(minz, maxz, 7.5):
            px, pz = x + random.uniform(-2.5, 2.5), z + random.uniform(-2.5, 2.5)
            if not inner.contains(Point(px, pz)) or random.random() < 0.3:
                continue
            trees.append([round(px, 1), round(pz, 1), round(random.uniform(0.6, 0.9), 2), round(random.uniform(0, 6.28), 2)])
hedges = []
for P in polys:
    ring = list(P.exterior.coords)
    cur = []
    for a, b in zip(ring[:-1], ring[1:]):
        mid = Point((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        if mid.distance(mainb) < 9.5 and not pbuf.buffer(1.0).contains(mid):
            if not cur:
                cur = [list(a)]
            cur.append(list(b))
        else:
            if len(cur) >= 2:
                hedges.append(cur)
            cur = []
    if len(cur) >= 2:
        hedges.append(cur)
# Dải phân cách giữa hai chiều Phố Cát Bà (hai way OSM một chiều chạy song song cách ~12 m): bồn cỏ có bó vỉa,
# cao bằng mặt đường + 0,15 m. Hình dạng theo OSM, cây là TRANG TRÍ.
wa, wb = R[MAIN[0]], R[MAIN[1]]
mainsrc = [(wa, LineString(wa['points'])), (wb, LineString(wb['points']))]
med = Polygon(list(wa['points']) + list(reversed(wb['points']))).buffer(0)
med = med.difference(unary_union([ls.buffer(float(r['width']) / 2 + 0.5) for r, ls in mainsrc]))
med = med.difference(unary_union([LineString(r['points']).buffer(float(r['width']) / 2 + 1.0) for r in R.values() if r['kind'] != 'path' and r['id'] not in MAIN and len(r['points']) > 1]))
med = med.difference(B).difference(park.buffer(1.0)).difference(LP.buffer(7))
med = unary_union([g for g in (med.geoms if hasattr(med, 'geoms') else [med]) if g.area > 30 and 2 * g.area / g.length > 4.0])
medges = []
mb = med.boundary
for g in (mb.geoms if hasattr(mb, 'geoms') else [mb]):
    medges.append([[round(x, 2), round(z, 2), profile_h(x, z, mainsrc)] for x, z in g.segmentize(2.0).coords])
fj = json.load(open(D + 'focus.json'))
mg = []
mbig = med.buffer(7.0)
for j in range(fj['nz']):
    z = fj['zTop'] - j * fj['step']
    if z < mbig.bounds[1] - 6 or z > mbig.bounds[3] + 6:
        continue
    for i in range(fj['nx']):
        x = fj['x0'] + i * fj['step']
        if mbig.contains(Point(x, z)):
            h = profile_h(x, z, mainsrc)
            if h is not None:
                mg.append([i, j, round(h - 0.2, 2)])
median = {'ground': mg, 'lawn': cells(med, with_h=True, src=mainsrc), 'edges': medges}
print('median', round(med.area), len(median['lawn']))
f['park'] = {'median': median,
    'polygons': [[[round(x, 1), round(z, 1)] for x, z in P.exterior.coords] for P in polys],
    'lawn': cells(lawn), 'walk': cells(walk, with_h=True), 'edges': edges,
    'trees': trees, 'hedges': [[[round(x, 1), round(z, 1)] for x, z in h] for h in hedges],
    'osm_paths': [r['id'] for r, _ in paths],
    'note': 'Dải công viên giữa Phố Cát Bà và kênh (video drone + ảnh Esri). Lối đi = lối đi OSM (vị trí VERIFIED, rộng ESTIMATED), gạch hồng/xám theo video. Cây tán lá, hàng rào cây: TRANG TRÍ (không có dữ liệu từng cây).'}
json.dump(f, open(D + 'xanh_features.json', 'w'), ensure_ascii=False, indent=1)
print('park', len(polys), round(park.area), 'lawn', len(f['park']['lawn']), 'walk', len(f['park']['walk']), 'edges', len(edges), 'trees', len(trees), 'hedges', len(hedges), 'paths', len(paths))
