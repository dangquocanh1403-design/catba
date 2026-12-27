#!/usr/bin/env python3
"""Vị trí cây (tán cây) ở khu Xanh Island dò từ ảnh Esri World Imagery z18 (đã chiếu về lưới game 1 m).

Đầu vào: esri_cache/game1m.png + .json (ngoài thư mục godot; tải bằng script mosaic từ server.arcgisonline.com).
Cách dò: chỉ số xanh ExG = 2G - R - B (làm mờ 1,5 m), cực đại cục bộ cách nhau >= 5 m, chỉ trên đất lấn biển Xanh
(cao độ < 2,5 m, x > -330), không trong nhà (+1,5 m), không trong lòng đường (roads.png), không ở hồ/kênh.
Vị trí ESTIMATED (từ ảnh), loài cây UNKNOWN (vẽ cây dừa/cọ như ảnh/video khu này). Ghi data/imagery_trees.json.
"""
import json, sys
import numpy as np
from PIL import Image
from scipy import ndimage
from shapely.geometry import Polygon, Point
from shapely.prepared import prep
from shapely.ops import unary_union

R = sys.argv[1] if len(sys.argv) > 1 else '../esri_cache/'
D = 'data/'
meta = json.load(open(R + 'game1m.json'))
img = np.asarray(Image.open(R + 'game1m.png').convert('RGB')).astype(np.int16)
r, g, b = img[..., 0], img[..., 1], img[..., 2]
exg = ndimage.gaussian_filter((2 * g - r - b).astype(np.float32), 1.5)
lum = (r + g + b) / 3
F = json.load(open(D + 'focus.json'))
x0, zt, st, nx, nz = F['x0'], F['zTop'], F['step'], F['nx'], F['nz']
ground = np.fromfile(D + 'focus.f32', dtype='<f4').reshape(nz, nx)
rt = json.load(open(D + 'roads_tex.json'))
roads = np.asarray(Image.open(D + 'roads.png'))
blds = json.load(open(D + 'focus_layers.json'))['buildings'] + json.load(open(D + 'imagery_buildings.json'))['buildings']
house = prep(unary_union([Polygon(x['polygons'][0][0]).buffer(1.5) for x in blds if len(x['polygons'][0][0]) >= 4]))
lakes = prep(unary_union([Polygon(l['ring']).buffer(1.0) for l in json.load(open(D + 'lakes.json'))['lakes']]))

mx = ndimage.maximum_filter(exg, size=5)
gb = ndimage.uniform_filter((g - b).astype(np.float32), 3)
gr = ndimage.uniform_filter((g - r).astype(np.float32), 3)
cand = np.argwhere((exg == mx) & (exg > 26) & (lum < 140) & (gb > 6) & (gr > 2))
out = []
for py, px in cand:
    x = meta['west'] + px + 0.5
    z = meta['north'] - py - 0.5
    if x < -330:
        continue
    i = int(round((x - x0) / st)); j = int(round((zt - z) / st))
    if not (0 <= i < nx and 0 <= j < nz):
        continue
    h = ground[j, i]
    if not (h == h) or h >= 2.5:
        continue
    ri = int(x - rt['west']); rj = int(rt['north'] - z)
    if 0 <= ri < rt['width'] and 0 <= rj < rt['height']:
        d = (roads[rj, ri, 0] / 255.0 - 0.5) * 2 * rt['range']
        if d < 1.0:
            continue
    p = Point(x, z)
    if house.contains(p) or lakes.contains(p):
        continue
    out.append([round(x, 1), round(z, 1), round(float(exg[py, px]), 1)])

json.dump({'status': 'Vị trí ESTIMATED (dò tán cây từ ảnh Esri World Imagery z18), loài cây UNKNOWN',
           'generator': 'godot/tools/detect-trees.py', 'trees': out}, open(D + 'imagery_trees.json', 'w'))
print('Cây dò từ ảnh vệ tinh (Xanh Island):', len(out))
