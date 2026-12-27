#!/usr/bin/env python3
"""Độ lệch giữa tim đường OSM và mặt đường thật trên ảnh Esri (z18, 2026-01) dọc đường ven biển.

Chạy: python3 godot/tools/coast_shift.py <thư mục có mosaic.py> -> data/coast_shift.json ([mét dọc tim OSM, lệch sang trái m]).
Cách tính: với mỗi mặt cắt 4 m, chấm điểm dải 11 m màu nhựa đường (xám, ít bão hòa) theo từng độ lệch, rồi chọn đường đi mượt nhất.
Hai đầu tuyến và hai nút giao giữ đúng OSM. tools/coast_road.py đọc tệp này.
"""
import json, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d, uniform_filter1d, map_coordinates
sys.argv, args = sys.argv[:1], sys.argv[1:]
sys.path.insert(0, args[0])
import mosaic
src = open('godot/tools/coast_road.py').read().split('# ---------- độ lệch theo ảnh vệ tinh')[0]
exec(compile(src, 'coast_road.py', 'exec'))
OFF = np.arange(-30, 30.01, .5)
prof = np.full((N, len(OFF), 3), np.nan)
grp = {}
for k in range(N):
    grp.setdefault((int(C[k, 0] // 200), int(C[k, 1] // 200)), []).append(k)
for (a, b), ks in grp.items():
    x0, z1 = a * 200 - 40, b * 200 + 240
    im = np.asarray(mosaic.grid(x0, z1, x0 + 280, z1 - 280, .5, 18)).astype(float)
    ks = np.array(ks)
    P = C[ks][:, None] + Nl[ks][:, None] * OFF[None, :, None]
    for c in range(3):
        prof[ks, :, c] = map_coordinates(im[..., c], [(z1 - P[..., 1]) / .5, (P[..., 0] - x0) / .5], order=1, mode='nearest')
prof = uniform_filter1d(prof, 5, axis=0)
mx, mn = prof.max(2), prof.min(2)
grey = np.exp(-((mx - mn) / 20.0) ** 2) * np.clip(1.4 - np.abs(mx - 105) / 75, 0, 1)
box = uniform_filter1d(grey, 22, axis=1, mode='constant')          # 11 m
side = (np.roll(grey, 16, 1) + np.roll(grey, -16, 1)) / 2           # ±8 m
score = box - .35 * uniform_filter1d(side, 5, axis=1) - .004 * np.abs(OFF)
pin = np.zeros(N, bool); pin[:2] = True; pin[S > S[-1] - 190] = True
for c in ((-6695.0, 2826.0), (-8345.0, 5706.0)):
    pin |= np.hypot(C[:, 0] - c[0], C[:, 1] - c[1]) < 85
z = len(OFF) // 2
town = (S > 17800) & (S < 19700)                                    # phố Phù Long: mái tôn xám dễ lẫn với nhựa, OSM vốn đã đúng
score[np.ix_(town, np.abs(OFF) > 3)] = -9
score[pin] = -9; score[pin, z] = 0
cost = np.full((N, len(OFF)), -1e9); back = np.zeros((N, len(OFF)), int); cost[0] = score[0]
J = (-2, -1, 0, 1, 2)                                                # tối đa 1 m mỗi 4 m
for k in range(1, N):
    cand = np.stack([np.r_[[-1e9] * max(j, 0), cost[k - 1][max(-j, 0):len(OFF) - max(j, 0)], [-1e9] * max(-j, 0)] - .10 * abs(j) for j in J])
    b = cand.argmax(0); back[k] = b; cost[k] = cand.max(0) + score[k]
i = int(cost[-1].argmax()); path = np.zeros(N, int)
for k in range(N - 1, -1, -1):
    path[k] = i
    if k: i = i - J[back[k, i]]
o = gaussian_filter1d(OFF[path], 5)
# Hai khúc khoanh tay trên ảnh Esri (điểm ảnh, gốc trên trái, cỡ điểm ảnh): khúc vòng mới 0-700 m; đoạn có dải phân cách 880-1850 m (tim dải).
def px(pts_, x0, z0, res):
    return [(x0 + a * res, z0 - b * res) for a, b in pts_]


T1 = px([(1149, 1220), (1118, 1195), (1075, 1100), (1030, 1000), (993, 900), (962, 800), (940, 700), (925, 620), (908, 560), (880, 500), (845, 450), (795, 400),
         (750, 370), (700, 345), (650, 325), (600, 312), (500, 303), (400, 296), (330, 275), (250, 248), (150, 215), (60, 188), (0, 170)], -930, 1440, .35)
T2 = (px([(708, 0), (712, 60), (705, 130), (685, 200), (662, 270), (630, 330), (580, 370), (520, 395), (460, 418), (380, 440), (300, 458), (220, 480), (140, 510), (60, 545)], -1299.6, 1233.2, .3)
      + px([(1200, 527), (1130, 545), (1070, 550), (1010, 543), (950, 522), (880, 487), (800, 442), (700, 392), (600, 343), (530, 307), (480, 268), (430, 222), (390, 178), (345, 118), (300, 52)], -1743.9, 1238.3, .35)
      + px([(690, 540), (640, 470), (590, 400), (550, 345), (510, 295), (475, 245), (445, 215), (410, 185), (370, 165), (310, 150), (200, 125), (100, 103), (0, 83)], -1859.8, 1406.4, .3))
# Làn phía đông đảo tròn Xuân Đám và khúc cua ngã ba Hiền Hào (OSM vẽ sát bó vỉa).
T3 = px([(690, 45), (650, 135), (628, 185), (613, 228), (610, 270), (609, 320), (607, 370), (611, 410), (628, 458), (662, 508), (705, 541), (760, 560), (830, 572), (900, 577)], -6925, 3016, .45)[::-1]
T4 = px([(500, 740), (478, 650), (450, 590), (425, 540), (395, 495), (360, 474), (325, 478), (285, 505), (235, 560), (190, 605), (140, 642), (80, 665), (0, 688)], -8520, 5930, .45)
for trace, first in ((T1, True), (T2, False), (T3, False), (T4, False)):
    tl = resample(resample(trace, 2.0, 8.0), 1.0)
    d0, d1 = sorted(float(S[np.argmin(np.hypot(*(C - e).T))]) for e in (tl[0], tl[-1]))
    for k in np.where((S >= d0) & (S <= d1))[0]:
        d = tl - C[k]; m = np.abs(d @ Dr[k]) < 1.2
        if m.any():
            v = float((d[m] @ Nl[k])[np.argmin(np.abs(d[m] @ Nl[k]))]); w = np.clip(min((d1 - S[k]) / 60, 1 if first else (S[k] - d0) / 60), 0, 1)
            o[k] = v * w + o[k] * (1 - w)
o = gaussian_filter1d(o, 2)
o *= np.clip(np.minimum(S / 25, (S[-1] - S) / 60), 0, 1)
json.dump(dict(note='tools/coast_shift.py: [mét dọc tim OSM, lệch sang trái (m)] theo ảnh Esri z18', shift=np.round(np.c_[S, o], 2)[::2].tolist()), open(f'{OUT}/coast_shift.json', 'w'))
print('lệch: trung vị', round(float(np.median(np.abs(o))), 2), '90%', round(float(np.percentile(np.abs(o), 90)), 2), 'lớn nhất', round(float(np.abs(o).max()), 1), 'tại s', round(float(S[np.abs(o).argmax()])))
