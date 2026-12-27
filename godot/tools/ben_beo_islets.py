#!/usr/bin/env python3
"""Hai đảo đá vôi trước bến Bèo và bè cá làng chài Cái Bèo -> data/beo_dao.json/.f32/_top.f32/.u8 (mảnh rời, scripts/outpost.gd).

Chạy lúc nào cũng được (1-2 giây, không phụ thuộc nướng đường):  python3 tools/ben_beo_islets.py

Đường bờ lần theo ảnh vệ tinh Esri z18. DEM 30 m bỏ sót cả hai đảo (nodata), nên chiều cao là ESTIMATED: ước từ độ dài bóng
đổ trên ảnh (mặt trời khoảng 40 độ) và ảnh khách chụp từ cầu tàu. Vân đá, khe, chỗ lõm là hoạ tiết."""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy import ndimage
from shapely.geometry import Polygon, Point
from PIL import Image, ImageDraw

D = Path(__file__).resolve().parent.parent / "data"
STEP = 2.0
WEST, NORTH, RES = -14662.3122, 16601.482, 30.0
C0, C1, R0, R1 = 533, 541, 514, 532  # nút lưới DEM 30 m
X0 = WEST + (C0 + 0.5) * RES
Z_TOP = NORTH - (R0 + 0.5) * RES
FLOOR = -12.0

# (x, bắc) theo ảnh vệ tinh
A = [(1372, 742), (1379, 755), (1388, 762), (1398, 761), (1409, 764), (1425, 755), (1440, 754), (1451, 751), (1461, 741), (1466, 731),
     (1475, 715), (1482, 700), (1493, 680), (1505, 665), (1507, 652), (1496, 647), (1489, 656), (1478, 663), (1469, 673), (1458, 681),
     (1451, 686), (1440, 693), (1430, 705), (1418, 703), (1406, 706), (1398, 714), (1388, 723)]
B = [(1401, 1071), (1403, 1085), (1407, 1096), (1412, 1106), (1420, 1113), (1433, 1115), (1447, 1114), (1462, 1111), (1477, 1105), (1493, 1096),
     (1497, 1078), (1499, 1062), (1502, 1043), (1507, 1026), (1519, 1016), (1530, 1006), (1541, 994), (1545, 979), (1545, 965), (1539, 950),
     (1535, 936), (1531, 925), (1540, 915), (1546, 906), (1552, 894), (1551, 880), (1547, 862), (1541, 843), (1535, 828), (1525, 820),
     (1514, 824), (1512, 840), (1514, 860), (1513, 880), (1511, 900), (1511, 914), (1507, 921), (1498, 931), (1489, 945), (1483, 959),
     (1471, 975), (1460, 992), (1452, 1011), (1441, 1028), (1428, 1043), (1420, 1053), (1408, 1061)]
# đỉnh: x, bắc, cao trên mặt biển, bán kính (m)
PEAKS = [(1402, 738, 23, 30), (1428, 730, 27, 30), (1455, 706, 20, 26), (1482, 676, 12, 22),
         (1425, 1090, 33, 32), (1455, 1078, 41, 36), (1470, 1040, 44, 36), (1488, 1005, 47, 36), (1510, 975, 42, 34), (1515, 945, 28, 26),
         (1530, 895, 25, 24), (1528, 860, 28, 26), (1524, 836, 18, 20)]


def noise(nz, nx, cell, seed):
    """Nhiễu mượt 0..1, ô `cell` m."""
    r = np.random.default_rng(seed)
    g = r.random((int(nz * STEP / cell) + 5, int(nx * STEP / cell) + 5))
    j, i = np.mgrid[0:nz, 0:nx] * STEP / cell + 1.0
    return ndimage.map_coordinates(g, [j, i], order=3, mode="nearest").clip(0, 1)


def rafts():
    """Bè cá từ tools/ben_beo_rafts.txt; bè nào chạm bè khác hoặc chạm đảo thì thu nhỏ dần cho tới khi hở 1,2 m."""
    out = []
    for line in (D.parent / "tools/ben_beo_rafts.txt").read_text().splitlines():
        if line.startswith("#") or not line.strip(): continue
        q = line.split()
        huts = []
        for h in q[5:]:
            col, at, size = h.split(":")
            huts.append([col, *map(float, at.split(",")), *map(float, size.split("x"))])
        out.append([float(v) for v in q[:5]] + [huts])
    def quad(r):
        a = math.radians(r[2]); u = (math.cos(a), math.sin(a)); v = (-u[1], u[0])
        return Polygon([(r[0] + u[0] * r[3] * i / 2 + v[0] * r[4] * j / 2, r[1] + u[1] * r[3] * i / 2 + v[1] * r[4] * j / 2) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    rock = [Polygon(A).buffer(3), Polygon(B).buffer(3)]
    cut = 0
    for _ in range(60):
        bad = set()
        P = [quad(r) for r in out]
        for i in range(len(out)):
            if any(P[i].intersects(k) for k in rock): bad.add(i)
            for j in range(i):
                if P[i].distance(P[j]) < 1.2: bad |= {i, j}
        if not bad: break
        for i in bad:
            out[i][3] *= 0.97; out[i][4] *= 0.97
        cut += len(bad)
    print("%d bè, %d lượt thu nhỏ, còn chạm %d" % (len(out), cut, len(bad)))
    return [[round(r[0], 1), round(r[1], 1), r[2], round(r[3], 1), round(r[4], 1), r[5]] for r in out]


def main():
    nx = int((C1 - C0) * RES / STEP) + 1
    nz = int((R1 - R0) * RES / STEP) + 1
    k = 4  # vẽ đường bờ ở lưới 0,5 m để tính khoảng cách mịn
    im = Image.new("L", ((nx - 1) * k + 1, (nz - 1) * k + 1), 0)
    dr = ImageDraw.Draw(im)
    for ring in (A, B):
        dr.polygon([((x - X0) / STEP * k, (Z_TOP - z) / STEP * k) for x, z in ring], fill=255)
    fine = ndimage.gaussian_filter(np.asarray(im, float), 3.0) > 127
    d = (ndimage.distance_transform_edt(fine) - ndimage.distance_transform_edt(~fine)) * STEP / k
    d = d[::k, ::k]
    n1, n2, n3 = noise(nz, nx, 17, 5), noise(nz, nx, 7.5, 6), noise(nz, nx, 4.0, 7)
    # bờ khúc khuỷu: khe và mũi đá ±3 m
    d = d + (n2 - 0.5) * 5.0 + (n3 - 0.5) * 2.4
    jj, ii = np.mgrid[0:nz, 0:nx]
    xs, zs = X0 + ii * STEP, Z_TOP - jj * STEP
    w = np.zeros((nz, nx)); top = np.zeros((nz, nx))
    for x, z, h, r in PEAKS:
        g = np.exp(-((xs - x) ** 2 + (zs - z) ** 2) / (2 * (r * 0.75) ** 2))
        w += g; top += g * h
    top = np.where(w > 1e-6, top / np.maximum(w, 1e-6), 10.0)
    inside = np.maximum(d, 0.0)
    # vách dựng 5-9 m sát nước, trên đó sườn dốc 50-60 độ rồi tròn dần tới đỉnh
    cliff = (4.5 + 5.0 * n1) * (1 - np.exp(-inside / 1.6))
    slope = np.maximum(inside - 2.0, 0.0) * (1.25 + 0.5 * n1)
    raw = cliff + slope
    crest = top * (0.82 + 0.36 * n1)
    h = crest * (1 - np.exp(-raw / np.maximum(crest, 1.0) * 1.35))
    # gờ đá tai mèo: bậc ngắn theo cao độ và chỏm nhọn
    h += np.where(d > 2, (np.abs(n2 - 0.5) * -5.0 + (n3 - 0.5) * 3.4 + 1.0) * np.clip(inside / 8.0, 0, 1), 0)
    ledge = 6.0 + 4.0 * n1
    h = np.where(d > 0, np.maximum(h + 0.8 * np.sin(h / ledge * 2 * math.pi) * np.clip(inside / 5, 0, 1), 0.35), h)
    # dưới nước: thềm đá hẹp rồi dốc xuống đáy
    under = np.maximum(-0.9 + d * 1.5, FLOOR)
    h = np.where(d > 0, h, under)
    edge = np.zeros_like(h, bool); edge[0, :] = edge[-1, :] = edge[:, 0] = edge[:, -1] = True
    h[edge] = FLOOR
    gz, gx = np.gradient(ndimage.gaussian_filter(h, 0.7), STEP)
    steep = np.hypot(gx, gz)
    rock = np.clip((steep - 0.95) / 0.7 + (n2 - 0.5) * 1.1 + np.clip((7.0 - h) / 6.0, 0, 1) * 0.8, 0, 1)
    rock[h < 1.8] = 1.0
    cover = np.zeros((nz, nx, 4), np.uint8)
    cover[..., 1] = (rock * 255).astype(np.uint8)
    cover[..., 2] = 255
    cover[..., 3] = 255
    h.astype("<f4").tofile(D / "beo_dao.f32"); h.astype("<f4").tofile(D / "beo_dao_top.f32")
    cover.tofile(D / "beo_dao.u8")
    # cây: rải lưới lệch 4,3 m ở chỗ không trơ đá; bụi bám ở kẽ đá
    r = np.random.default_rng(11)
    trees, shrubs = [], []
    def at(a, x, z):
        return float(a[int(round((Z_TOP - z) / STEP)), int(round((x - X0) / STEP))])
    for ring in (A, B):
        P = Polygon(ring); x0, z0, x1, z1 = P.bounds
        for x in np.arange(x0, x1, 4.3):
            for z in np.arange(z0, z1, 4.3):
                px, pz = x + r.uniform(-1.9, 1.9), z + r.uniform(-1.9, 1.9)
                if not P.contains(Point(px, pz)): continue
                hh, rk = at(h, px, pz), at(rock, px, pz)
                if hh < 3.0: continue
                if rk < 0.8: trees.append([round(px, 1), round(pz, 1), round(hh, 2)])
                elif r.random() < 0.85: shrubs.append([round(px, 1), round(pz, 1), round(hh, 2)])
    meta = dict(x0=round(X0, 4), zTop=round(Z_TOP, 4), step=STEP, nx=nx, nz=nz, c0=C0, r0=R0, cols=C1 - C0, rows=R1 - R0, karst=True, sink=[1440, 800, 1512, 642],  # chỗ lưới vịnh Lan Hạ (DEM 30 m) còn núi thừa chồng lên đuôi đảo
                note="Hai đảo đá trước bến Bèo. Đường bờ: Esri z18. Chiều cao ESTIMATED (bóng đổ, ảnh). tools/ben_beo_islets.py",
                rings=[[list(p) for p in A], [list(p) for p in B]], trees=trees, shrubs=shrubs, rafts=rafts())
    json.dump(meta, open(D / "beo_dao.json", "w"), ensure_ascii=False, separators=(",", ":"))
    print("đảo cao nhất %.1f m, %d cây, %d bụi, lưới %dx%d" % (h.max(), len(trees), len(shrubs), nx, nz))
    if "--view" in sys.argv:
        Image.fromarray((np.clip(h, 0, 50) * 5).astype(np.uint8)).resize((nx * 4, nz * 4)).save("/tmp/b/dao.png")


main()
