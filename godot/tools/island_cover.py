#!/usr/bin/env python3
"""Đọc tán cây, ruộng/đất khô dọc đường xuyên đảo từ ảnh vệ tinh Esri z17 (±165 m) -> tools/island_cover.npz, lưới 3,75 m, dùng trong tools/island_road.py.
Thêm tham số `gia_luan`: đường vườn quốc gia - Gia Luận -> tools/gia_luan_cover.npz, dùng trong tools/gia_luan_road.py.

Chạy ở thư mục gốc dự án: python3 godot/tools/island_cover.py (khoảng 15 giây, tải ảnh khi chưa có; ảnh chỉ để đo, không đưa vào game).
Kênh R: tỉ lệ tán cây; G: ruộng, vườn, đất trống khô; B: 255 đã đọc, 128 mặt nước phẳng.
"""
import json, os, sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from scipy import ndimage as nd
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'esri'))
import mosaic

SITE = sys.argv[1] if len(sys.argv) > 1 else 'island'
X0, X1, Z0, Z1 = dict(island=(-8250., -1650., 1250., 7650.), gia_luan=(-8550., -5850., 7050., 14850.))[SITE]
R, F, B0 = 3.75, 3, 240.                # cỡ ô, số điểm ảnh mỗi ô, cỡ khối đọc
line = json.load(open(os.path.join(HERE, '..', 'data', f'{SITE}_line.json')))
near = cKDTree(np.array(line['A'] + line.get('B', []), float))
nx, ny, m = int((X1 - X0) / R), int((Z1 - Z0) / R), int(round(B0 / R))
todo = [(i, j) for i in range(int(np.ceil((X1 - X0) / B0))) for j in range(int(np.ceil((Z1 - Z0) / B0))) if near.query([X0 + (i + .5) * B0, Z0 + (j + .5) * B0])[0] < 340]


def block(c):
    x, z = X0 + c[0] * B0, Z0 + c[1] * B0
    return c, np.asarray(mosaic.grid(x - 8, z + B0 + 8, x + B0 + 8, z - 8, R / F, 17)).astype('f4')


big, ok = np.zeros(((ny + m) * F, (nx + m) * F, 3), 'f4'), np.zeros((ny + m, nx + m), bool)
p = int(round(8 / (R / F)))
with ThreadPoolExecutor(12) as ex:
    for (i, j), im in ex.map(block, todo):
        big[j * m * F:(j + 1) * m * F, i * m * F:(i + 1) * m * F] = im[p:p + m * F, p:p + m * F][::-1]     # hàng 0 = phía nam
        ok[j * m:(j + 1) * m, i * m:(i + 1) * m] = True
big, ok = big[:ny * F, :nx * F], ok[:ny, :nx]
r, g, b = [nd.gaussian_filter(big[..., k], 1.0) for k in range(3)]
L = .3 * r + .59 * g + .11 * b
mu = nd.uniform_filter(L, 9); sd = np.sqrt(np.maximum(nd.uniform_filter(L * L, 9) - mu * mu, 0))
water = nd.binary_dilation(nd.binary_opening((sd < 2.6) & (L < 72) & (b > r + 4), iterations=5), iterations=4)
canopy = (g >= r - 1) & (g > b) & (L < 72) & ~water
dry = (r > g * .93) & (L > 70) & (L < 150) & (b < r * .92) & (r - g < 22) & (g - r < 45)


def cell(a):
    return a.astype('f4').reshape(ny, F, nx, F).mean((1, 3))


gx, gz = np.meshgrid(X0 + (np.arange(nx) + .5) * R, Z0 + (np.arange(ny) + .5) * R)
know = ok & (near.query(np.c_[gx.ravel(), gz.ravel()], distance_upper_bound=200)[0].reshape(ny, nx) < 165)
out = np.zeros((ny, nx, 3), np.uint8)
out[..., 0] = np.clip(nd.gaussian_filter(cell(canopy), .8), 0, 1) * 255
out[..., 1] = np.clip(nd.gaussian_filter(cell(dry), .8), 0, 1) * 255
out[..., 2] = 255 - 127 * (cell(water) > .5)
out[~know] = 0
np.savez_compressed(os.path.join(HERE, f'{SITE}_cover.npz'), cover=out[::-1])
print('tán cây %.0f %%, ruộng và đất khô %.0f %% diện tích đã đọc' % (100 * out[..., 0][know].mean() / 255, 100 * out[..., 1][know].mean() / 255))
