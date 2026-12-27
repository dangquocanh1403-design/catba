#!/usr/bin/env python3
"""Màu mái từng nhà đo từ ảnh vệ tinh Esri World Imagery z18 (đã chiếu về lưới game 1 m).

Đầu vào: esri_cache/game1m.png + .json (ngoài thư mục godot). Lấy trung vị màu các điểm ảnh trong footprint
(thu vào 1 m để tránh tường/bóng), bỏ điểm quá tối (bóng) và điểm màu cây. Nhà nhỏ < 20 m2, nhà bị cây che
(> 50 % điểm là cây) hoặc ít điểm hợp lệ thì bỏ qua (giữ bảng màu mặc định).
Màu đo từ ảnh có sẵn nắng/bóng nên giảm bão hòa nhẹ; trạng thái ESTIMATED. Ghi data/roof_colors.json {id: "#rrggbb"}.
"""
import json, sys
import numpy as np
from PIL import Image, ImageDraw
from shapely.geometry import Polygon

R = sys.argv[1] if len(sys.argv) > 1 else '../esri_cache/'
D = 'data/'
meta = json.load(open(R + 'game1m.json'))
img = np.asarray(Image.open(R + 'game1m.png').convert('RGB')).astype(np.int16)
H, W = img.shape[:2]
blds = json.load(open(D + 'focus_layers.json'))['buildings'] + json.load(open(D + 'imagery_buildings.json'))['buildings']
fixes = json.load(open(D + 'building_fixes.json'))['rings']
out = {}
for b in blds:
    ring = fixes.get(b['id'], b['polygons'][0][0])
    if len(ring) < 4:
        continue
    poly = Polygon(ring)
    if not poly.is_valid or poly.area < 20:
        continue
    inner = poly.buffer(-1.0)
    if inner.is_empty or inner.area < 8:
        inner = poly
    if inner.geom_type != 'Polygon':
        inner = max(inner.geoms, key=lambda g: g.area)
    minx, minz, maxx, maxz = inner.bounds
    px0 = int(minx - meta['west']); px1 = int(maxx - meta['west']) + 1
    py0 = int(meta['north'] - maxz); py1 = int(meta['north'] - minz) + 1
    if px0 < 0 or py0 < 0 or px1 >= W or py1 >= H:
        continue
    m = Image.new('L', (px1 - px0, py1 - py0), 0)
    ImageDraw.Draw(m).polygon([(x - meta['west'] - px0, meta['north'] - z - py0) for x, z in inner.exterior.coords], fill=1)
    mask = np.asarray(m).astype(bool)
    pix = img[py0:py1, px0:px1][mask]
    if len(pix) < 10:
        continue
    r, g, bl = pix[:, 0], pix[:, 1], pix[:, 2]
    tree = (2 * g - r - bl > 26) & (g > bl + 6)
    if tree.mean() > 0.5:
        continue
    lum = (r + g + bl) / 3
    ok = ~tree & (lum > 55)
    if ok.sum() < 8:
        continue
    c = np.median(pix[ok], axis=0)
    grey = c.mean()
    c = grey + (c - grey) * 0.8  # bớt bão hòa
    c = np.clip(c, 40, 225).astype(int)
    out[b['id']] = '#%02x%02x%02x' % tuple(c)
json.dump({'status': 'ESTIMATED: màu trung vị ảnh vệ tinh Esri z18 trong footprint (có nắng/bóng sẵn)',
           'generator': 'godot/tools/roof-colors.py', 'colors': out}, open(D + 'roof_colors.json', 'w'))
print('Màu mái theo ảnh vệ tinh:', len(out), 'nhà /', len(blds))
