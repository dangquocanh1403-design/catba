#!/usr/bin/env python3
"""Số tầng ƯỚC TÍNH cho nhà phố khu đô thị lấn biển Xanh Island (chỉ hiển thị).

Nguồn (tin quảng cáo của chủ đầu tư, không phải số đo từng căn):
  - doanhnhan.baophapluat.vn/sun-group-ra-mat-nha-pho-xanh-boutique-trung-tam-cat-ba-83296.html:
    nhà phố Xanh Boutique sát biển / giáp sông cảnh quan 3 tầng, vào trung tâm 4 tầng, cao nhất 5 tầng,
    mặt tiền 7,5 m.
  - thuviennhadat.vn/du-an-bat-dong-san/xanh-island-cat-ba-6001.html: shophouse 4 tầng + 1 tum.
Quy tắc: nhà không tên, không có số tầng OSM, nằm trên đất lấn biển (cao độ DEM < 2,5 m, x > -330):
  cách biển/kênh/hồ <= 45 m -> 3 tầng, còn lại 4 tầng. Không gán 5 tầng (không biết căn nào).
Nhà nhỏ (< 40 m2) hoặc mái công trường giữ nguyên.
Ghi data/xanh_heights.json: { id: số tầng } (levelsStatus ESTIMATED).
"""
import json, math
import numpy as np
from scipy import ndimage
from shapely.geometry import Polygon, Point

D = 'data/'
F = json.load(open(D + 'focus.json'))
x0, zt, st, nx, nz = F['x0'], F['zTop'], F['step'], F['nx'], F['nz']
g = np.fromfile(D + 'focus.f32', dtype='<f4').reshape(nz, nx)
water = np.isnan(g)
lakes = json.load(open(D + 'lakes.json'))['lakes']
polys = [Polygon(l['ring']) for l in lakes]
jj, ii = np.mgrid[0:nz, 0:nx]
X = x0 + ii * st
Z = zt - jj * st
for p in polys:
    minx, minz, maxx, maxz = p.bounds
    sel = (X >= minx) & (X <= maxx) & (Z >= minz) & (Z <= maxz)
    for j, i in zip(*np.nonzero(sel)):
        if p.contains(Point(X[j, i], Z[j, i])):
            water[j, i] = True
dist = ndimage.distance_transform_edt(~water) * st


def sample(arr, x, z):
    i = int(round((x - x0) / st)); j = int(round((zt - z) / st))
    if 0 <= i < nx and 0 <= j < nz:
        return arr[j, i]
    return float('nan')


blds = json.load(open(D + 'focus_layers.json'))['buildings']
blds += json.load(open(D + 'imagery_buildings.json'))['buildings']
out = {}
n3 = n4 = 0
for b in blds:
    if b.get('name') or b.get('levels') or b.get('heightMeters'):
        continue
    # OSM còn ghi 'construction' cho nhiều dãy nhà phố; ảnh Esri 2026-01 đã thấy khung nhà hoàn thiện
    # -> coi là đã xây xong (ESTIMATED). Nền móng vẽ từ ảnh (esri-*, construction) giữ nguyên công trường.
    if b['id'].startswith('esri') and b.get('category') == 'construction':
        continue
    if b.get('buildingType') in ('ruins', 'roof', 'hut', 'kiosk'):
        continue
    ring = b['polygons'][0][0]
    poly = Polygon(ring)
    if poly.area < 40:
        continue
    c = poly.centroid
    if c.x < -330:
        continue
    h = sample(g, c.x, c.y)
    if not (h == h) or h >= 2.5:
        continue
    d = min(sample(dist, x, z) for x, z in list(poly.exterior.coords))
    lv = 3 if d <= 45 else 4
    out[b['id']] = lv
    if lv == 3: n3 += 1
    else: n4 += 1

# Tòa cao tầng đang xây quây lưới xanh ở góc Nam dự án (OSM way/1573793185, building=construction; ảnh Esri 2026-01
# thấy móng + cần cẩu, video TikTok người dùng gửi thấy tòa cao quây lưới). Chiều cao ESTIMATED ~20 tầng x 3,3 m theo vlog
# YouTube 5pLXSTSw2pk (9:03 "lên tầng thứ 20"); chưa có số tầng thiết kế chính thức.
TOWERS = {'way/1573793185': 66.0}
# Khách sạn trắng cao bên Đông Phố Cát Bà: khớp bằng cách giải góc máy video TikTok (0:01) theo 7 điểm mốc trên ảnh Esri,
# rồi đối chiếu bóng đổ/độ nghiêng mặt nhà trên ảnh Esri. Tòa cao nhất = Catba Paradise (19 tầng, Expedia) dựng riêng trong
# xanh_features.json "paradise". Hai tòa dưới đây: số tầng = chiều cao đo từ video / 3,4 m (ESTIMATED).
HOTELS = {'way/1573793174': 13, 'overture/f008e73c-bf26-4964-8f76-e40a5e2089e0': 8}
for k, lv in HOTELS.items():
    TOWERS[k] = lv * 3.4
for k in TOWERS:
    if k in out:
        if out[k] == 3: n3 -= 1
        else: n4 -= 1
        del out[k]
json.dump({'towers': TOWERS, 'white': list(HOTELS), 'towers_note': 'ESTIMATED. way/1573793185: ~20 tầng (vlog YouTube 5pLXSTSw2pk 9:03), đang xây, quây lưới. Khách sạn phía Đông Phố Cát Bà: chiều cao đo từ góc máy video.', 'status': 'ESTIMATED (theo quy hoạch quảng cáo của chủ đầu tư, không phải số đo từng căn)',
           'sources': ['doanhnhan.baophapluat.vn ... 83296 (Xanh Boutique 3-5 tầng)',
                       'thuviennhadat.vn ... 6001 (shophouse 4 tầng + tum)'],
           'levels': out}, open(D + 'xanh_heights.json', 'w'), ensure_ascii=False, indent=0)
print(f'Nhà Xanh ước tính số tầng: {len(out)} (3 tầng: {n3}, 4 tầng: {n4})')
