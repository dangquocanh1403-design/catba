#!/usr/bin/env python3
"""Khu tái định cư Khe Sâu (khu tập thể 54 căn, thôn Hải Sơn, Trân Châu): nền, ngõ, bảng từng căn -> data/khe_sau*.*

Chạy SAU CÙNG, sau island_road.py, gia_luan_road.py, petrol.py:  python3 tools/khe_sau.py   (numpy, scipy, shapely; vài giây; chạy lại nhiều lần không đổi thêm).

VERIFIED: vị trí, bốn dãy 14 + 14 + 14 + 12 = 54 căn, ô đất 8 m, hình và màu từng mái, mái hiên, bếp sau, ngõ trong khu (Esri z18 và ảnh vệ tinh Google lệch nhau khoảng 1 m;
số căn khớp báo Hải Phòng 22/07/2015 và Tuổi Trẻ 26/07/2012); kiểu nhà một tầng tường xanh, mái tôn đỏ, bếp vữa phía sau theo ảnh Tuổi Trẻ 2012.
ESTIMATED: cao độ nền và ngõ (DEM 30 m), mọi chiều cao, cửa mặt trước, hàng rào, chỗ đặt cột điện, chiều cao nhà hàng xóm. TRANG TRÍ: người, xe, phơi đồ, chậu cây, luống rau.
File chung có sửa: island_trees.f32, island_items_a.f32 (bỏ cây, đồ trên ngõ), island_road.json (ba đường nhánh cũ), island_buildings.json (nhà đè lên ngõ).

Khung khu: gốc O (game), u dọc dãy nhà xuống phía nam-đông nam, v ngang dãy sang phía đông-đông bắc.
"""
import json, math, os, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
from shapely import contains_xy, distance, points
from shapely.geometry import LineString, Polygon, box
from shapely.ops import unary_union

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import civic

J, P_ = civic.J, civic.P_
O = np.array([-1900.0, 3720.0])
A_ = math.radians(27.5)
U, V = np.array([math.sin(A_), -math.cos(A_)]), np.array([math.cos(A_), math.sin(A_)])
OLD_SIDE = ("way/533294748:", "way/533294751:", "way/1189124451:")


def game(p):
    p = np.asarray(p, float)
    return O + p[..., :1] * U + p[..., 1:2] * V


def local(g):
    d = np.asarray(g, float) - O
    return np.stack([d @ U, d @ V], -1)


def pad(v):
    """Mặt nền khu: một mặt phẳng thoải về phía ruộng, thoát nước như thật."""
    return 11.2 - 0.9 / 124 * (np.asarray(v, float) + 16)


# ---------- ngõ: [tên, rộng, mặt, [(u, v, y hoặc None = theo nền khu)]] ----------
ROADS = [
    ["vao", 5.6, "be-tong", [(-97.3, -23.6, "tim"), (-97.6, -20.5, "tim"), (-98.5, -12, 16.15), (-99.5, 0, 15.0), (-100.5, 15, 13.55), (-101.5, 30, 12.1), (-102, 42, 10.98), (-102.5, 50, None), (-106, 68, None), (-111, 88, None), (-116, 104, None), (-119, 116, 10.15), (-126, 145, 9.6), (-134, 180, 8.9), (-138, 198, 8.6)]],
    ["ngo-tren", 3.6, "be-tong", [(-76.8, -37, "tim"), (-73, -37.1, "tim"), (-68, -37.4, 16.5), (-57, -38.2, 14.85), (-45, -41.8, 14.05), (-32, -45, 13.7), (-20, -48.6, 13.4), (0, -51, 12.95), (20, -50, 12.65), (40, -46, 12.4), (60, -41, 12.15), (70, -38.4, 12.0), (80, -35.6, 11.75), (100, -27, 11.15), (115, -17, 10.75), (130, -10, 10.4)]],
    ["dau-bac", 6.0, "be-tong", [(-55.5, -37.5, 14.75), (-55, -32, 13.95), (-54.7, -24, 12.6), (-54.5, -17, 11.55), (-54.5, -10, 11.17), (-54.5, 0, None), (-54.5, 108, None)]],
    ["dau-nam", 5.6, "be-tong", [(70.3, -37.5, 11.98), (70, -30, 11.62), (69.6, -20, 11.24), (69.5, -10, None), (69.5, 108, None)]],
    ["pho-a", 6.0, "be-tong", [(-54.5, -16, None), (69.5, -16, None)]],
    ["pho-bc", 6.0, "be-tong", [(-103, 46.6, None), (-54.5, 46.6, None), (69.5, 46.6, None)]],
    ["pho-d", 6.0, "be-tong", [(-117, 108, None), (-54.5, 108, None), (69.5, 108, None), (74, 108, None)]],
    ["xom", 3.0, "dat", [(-114.5, 98, None), (-122, 95.6, 10.1), (-128, 94, 9.9), (-140, 91, 9.6), (-152, 87, 9.3)]],
]

# ---------- 54 căn. Mái: mã màu; hiên và bếp: [u0, u1, v0, v1, kiểu] đọc trên hai ảnh vệ tinh ----------
# kiểu: R tôn đỏ, O tôn đỏ cam, T ngói đỏ, M tôn đỏ sẫm, S hồng cam nhạt, C kem, G mái bằng bê tông xám, B tôn xanh xám, L tôn trắng, N xanh lơ nhạt, K sẫm, W lưới xanh trên giàn
ROWS = {
    "A": dict(front=-1.3, back=7.2, wall=15.6, fence=-9.8, kerb=-13.0, u0=-48, roofs="RRRRRRRRRRRRRR"),
    "B": dict(front=32.5, back=24.0, wall=15.8, fence=40.4, kerb=43.6, u0=-48, roofs="RRRRRRRRRJMMMM"),
    "C": dict(front=59.7, back=68.2, wall=77.9, fence=52.4, kerb=49.6, u0=-48, roofs="JBMMMMRMMMMMMK"),
    "D": dict(front=95.0, back=86.5, wall=78.1, fence=102.1, kerb=105.0, u0=-48, roofs="MMMMMRMMMMMM"),
}
PORCH = {
    "A": [(-47.8, -40.1, -5.5, "R"), (-40, -32, -5.5, "R"), (-31.8, -24, -5.0, "T"), (-24, -16, -6.5, "R"), (-15.2, -7.5, -3.8, "B"), (-7.4, 0, -5.2, "R"), (.8, 8.6, -5.2, "S"), (8.8, 16.2, -5.9, "R"), (16.6, 24.4, -5.0, "S"),
          (24.6, 31.5, -5.3, "M"), (32, 40, -5.2, "R"), (40, 48.4, -7.8, "R"), (48.5, 56.4, -5.2, "O")],
    "B": [(-47.7, -39.4, 41.0, "R"), (-31.6, -24, 36.4, "S"), (-15.2, -8.2, 35.6, "C"), (-7.8, -.3, 36.0, "R"), (0, 7.8, 36.5, "R"), (8, 15.8, 36.5, "T"), (16, 24, 36.5, "R"), (24.8, 32, 40.0, "C"), (32.6, 39.6, 35.8, "C"), (40.4, 48, 36.6, "O"),
          (49.4, 56, 36.4, "M"), (56.2, 63.6, 36.6, "L")],
    "C": [(-47.8, -40, 56.0, "R"), (-39.4, -32, 57.4, "B"), (-32, -24, 56.0, "R"), (-23.4, -16.6, 57.2, "K"), (-15.8, -8, 57.4, "R"), (-7.8, 0, 57.0, "R"), (.2, 8, 55.8, "O"), (8.2, 16.4, 52.6, "R"), (16.6, 24.2, 56.0, "O"), (24.6, 32.2, 56.0, "N"),
          (47.8, 55, 55.8, "R"), (55.6, 64, 52.6, "R")],
    "D": [(-31.8, -24.2, 99.4, "B"), (-24, -16, 98.6, "B"), (-15.4, -8.2, 98.0, "B"), (.6, 8.2, 98.4, "L"), (24.4, 32, 98.0, "W")],
}
# mái rời trong sân trước (giàn, chỗ để xe): u0, u1, v0, v1, kiểu
AWN = {
    "A": [(-47.6, -44, -8.9, -5.8, "S"), (-43, -38.6, -12.6, -9.9, "N"), (41.4, 49, -12.6, -8.1, "L"), (9.8, 12.8, -9.4, -6.1, "S")],
    "B": [(-.8, 7.8, 36.8, 41.0, "W"), (25, 32, 40.3, 43.0, "C"), (46, 48, 36.8, 41, "O"), (54.6, 57.2, 41, 43.4, "S")],
    "C": [(-39.6, -37.2, 49.8, 57.2, "C"), (1, 7.4, 52.4, 55.4, "L"), (.6, 17, 49.7, 51.9, "L"), (-37, -32.4, 54, 57.2, "C")],
    "D": [(-24, -16.6, 98.8, 101.6, "S")],
}
YARD = {
    "A": [(-47, -40, 7.4, 10, "T"), (-44, -42.4, 10, 15.2, "T"), (-42.2, -39, 9.2, 15.2, "C"), (-39, -31.4, 7.4, 11.4, "S"), (-39, -36.4, 11.6, 15.2, "G"), (-36.2, -33, 11.6, 15, "R"), (-31, -29, 7.4, 15.2, "T"), (-28.8, -25, 7.4, 15.2, "T"),
          (-24, -21, 9.4, 15.2, "G"), (-20.4, -16.4, 7.4, 15.2, "R"), (-15, -8.6, 7.4, 10, "S"), (-14.6, -10.6, 10.2, 15.2, "G"), (-7.4, -.2, 7.4, 10.2, "R"), (-4.4, -.2, 10.4, 15, "R"), (-7.4, -5, 11.4, 15, "G"), (.8, 8, 7.4, 10, "T"), (3.2, 5.6, 10.2, 15.2, "T"), (6, 8.6, 11, 15.2, "C"),
          (9, 16, 7.4, 15.2, "R"), (19.8, 24, 7.4, 15.2, "T"), (16.8, 19.4, 10, 15.2, "G"), (24.8, 30, 7.4, 10.4, "S"), (24.8, 27, 11.6, 14.6, "R"), (27.2, 30, 10.6, 15.2, "S"), (30.4, 34.8, 7.4, 10, "T"), (30.6, 34.8, 11, 15.2, "G"), (35.2, 39, 7.4, 15.2, "T"),
          (40, 48, 7.4, 10.4, "R"), (40.4, 42.4, 10.6, 12.8, "S"), (42.6, 44.8, 10.6, 15.2, "R"), (45, 48, 10.8, 13.4, "B"), (49, 56, 7.4, 11, "R"), (50.6, 56.2, 11.2, 15.2, "S"), (57.4, 62.6, 10.4, 14, "G")],
    "B": [(-43, -40, 20.2, 23.8, "T"), (-42, -39.6, 16.1, 20, "T"), (-47.4, -45, 21.8, 23.8, "S"), (-47.4, -44.6, 16.1, 20, "G"), (-31, -26.2, 20.6, 23.8, "T"), (-29, -24.2, 16.1, 20.4, "R"), (-23.2, -21.2, 16.1, 20.4, "G"), (-20.8, -15.6, 16.1, 23.6, "C"), (-13, -9.2, 16.1, 20.8, "R"), (-15.4, -8.4, 21, 23.8, "R"),
          (-9, -5.4, 16.1, 20.8, "G"), (-8.2, -4.2, 21, 23.8, "R"), (-4, .2, 19.6, 23.8, "B"), (-3, .2, 16.1, 19.2, "G"), (2.6, 5.2, 16.1, 23.8, "T"), (5.6, 8.2, 16.1, 23.8, "R"), (8.6, 15.8, 16.1, 23.8, "R"), (16.4, 24, 20.6, 23.6, "B"), (16.6, 20, 16.1, 20.2, "G"), (20.4, 23.6, 16.1, 20.4, "B"),
          (26.4, 32, 16.1, 21.4, "R"), (24.4, 31.8, 21.6, 23.8, "R"), (32.4, 34.8, 21.4, 23.8, "B"), (35, 37.8, 19.2, 23.8, "L"), (35.2, 38, 16.1, 19, "N"), (38, 40, 20.2, 23.8, "C"), (40.2, 44.4, 21, 23.8, "N"), (40.4, 43.4, 16.4, 19.8, "G"), (44.6, 48, 16.1, 23.8, "N"),
          (48.4, 56, 19, 23.8, "M"), (50.8, 54.6, 16.1, 18.8, "M"), (56.4, 59.6, 21, 23.8, "B"), (56.4, 59, 16.1, 19.4, "L"), (59.8, 63.8, 18.8, 23.8, "S")],
    "C": [(-47.6, -40, 68.4, 72, "J"), (-45.2, -39.8, 72.2, 77.4, "R"), (-39.6, -35.2, 68.4, 75, "B"), (-34.8, -33, 70, 77.2, "C"), (-31.8, -26.2, 68.4, 77.4, "R"), (-26, -24, 70, 75, "G"), (-23.4, -17, 70.6, 75.4, "G"), (-15.4, -10.4, 68.4, 77.4, "R"), (-7.4, -.2, 68.4, 77.4, "R"),
          (1, 3.6, 68.6, 71.6, "L"), (3.8, 5.8, 68.4, 77.4, "C"), (1, 3.6, 72, 77, "G"), (6, 8, 72.6, 77.4, "R"), (8.2, 15.8, 68.4, 77.4, "R"), (16, 19, 68.4, 72, "R"), (19.2, 24.2, 68.4, 77.4, "R"), (16.2, 19, 72.2, 76.4, "G"), (24.8, 28, 70.6, 77, "G"), (33, 38.6, 70, 76.6, "G"),
          (40.2, 47.8, 68.4, 72.4, "R"), (43.2, 47.8, 72.6, 77.4, "R"), (40.4, 43, 73, 77, "G"), (48, 55, 68.4, 72.2, "R"), (51, 55, 72.4, 77.4, "R"), (48.2, 50.8, 72.6, 77, "G"), (56.4, 62.6, 73, 76, "G")],
    "D": [(-47, -42.4, 79.6, 84, "G"), (-39.6, -37.2, 79, 83, "G"), (-39.6, -37.4, 83.2, 86.3, "T"), (-36.8, -33, 78.4, 86.3, "C"), (-31.8, -24.2, 78.5, 86.3, "B"), (-23.8, -22, 78.6, 86, "G"), (-21.8, -16, 78.5, 86.3, "R"), (-15.8, -12.8, 80, 86.3, "R"), (-12.6, -9.8, 78.5, 86.3, "B"), (-8, -1.6, 78.4, 82, "M"),
          (.4, 3.6, 83.4, 86.3, "S"), (3.8, 7.4, 80, 86.3, "R"), (.4, 3.2, 79, 82.6, "G"), (9, 13.2, 80, 85, "G"), (16.2, 21, 79, 86.3, "M"), (21.4, 23.6, 79, 83.8, "G"), (25.2, 31, 78.5, 86.2, "S"), (33.2, 38.6, 78.8, 84.6, "G"), (40.2, 47.8, 78.4, 86.3, "S")],
}
# nhà hàng xóm thấy rõ trên ảnh mà bộ dữ liệu không có: u0, u1, v0, v1, màu mái, cao
NEIGH = [(-146, -138, 52, 58, "#b5614a", 4), (-146, -124, 99, 105, "#7f98b5", 4), (-137, -123, 111, 119, "#c0604a", 4), (-153, -143, 131, 141, "#aebfb8", 4), (-141, -133, 125, 132, "#c97a5c", 4), (-146, -130, 143, 150, "#b9c9c1", 4), (-121, -114, 153, 162, "#a8bccb", 4), (-112.5, -105, 152, 165, "#7d463c", 4),
         (-97, -83, 156, 168, "#98989a", 7), (-81.5, -69, 165, 179, "#5f8a80", 4), (-88, -81, 133, 142, "#3f7478", 4), (-79, -62, 133, 140, "#8fa0a8", 4), (-43, -35, 114.6, 122.6, "#e9e9e2", 4), (-33.8, -25, 115.4, 122, "#4f7d74", 4), (82.5, 94, 6.5, 19, "#6f6b70", 7), (97.5, 107, -8.5, 5, "#8d8078", 4), (118, 128, -8, 3, "#4f8f88", 4)]
# cây lớn trên ảnh: u, v, bán kính tán
TREES = [(73.6, -15.5, 2.8), (73.8, -4.5, 3.0), (74, 3.6, 3.4), (74.4, 58.8, 4.4), (74.2, 73.4, 4.2), (73.6, 90, 3.0), (74, 106.6, 4.4), (-52.2, 97.6, 4.0), (-27.2, 103.6, 3.4), (-52, 40, 1.8), (-59.5, -9.5, 2.6), (-34, -21, 3.2), (53.5, -20.6, 3.0), (52, -11.4, 2.6), (51.5, 83.5, 3.2), (60, 82, 3.0), (57, 98, 2.6),
         (30, 72.6, 2.2), (29.6, 81.6, 2.0), (28.6, 100.2, 2.6), (13, 80.8, 2.2), (-20, 53, 2.6), (-61, 96, 3.0), (-62, 53, 2.4), (10.4, 113.6, 2.0), (-105, 101, 3.2), (6, 130, 2.4), (6, 141, 2.4)]


def arm_y(u, v):
    """Cao độ mép đường xuyên đảo, nhô hơn lề 1,5 cm (hai đầu ngõ nối vào)."""
    m = np.array(J("island_road.json")["arms"][0]["main"]).reshape(-1, 3)
    d = m[:, :2] - game((u, v)); k = int(np.argmin((d ** 2).sum(1)))
    a, b = m[max(k - 1, 0)], m[min(k + 1, len(m) - 1)]
    t = np.dot(game((u, v)) - a[:2], b[:2] - a[:2]) / ((b[:2] - a[:2]) ** 2).sum()
    return float(a[2] + (b[2] - a[2]) * t) - .012


def mouth(name, q, w):
    """Miệng ngõ ở đường xuyên đảo: loe ra 1,7 m mỗi bên; hai mép bám đúng cao độ lề đường (nhô 1,5 cm)."""
    if name not in ("vao", "ngo-tren"):
        return {}
    arm = J("island_road.json")["arms"][0]
    m = np.array(arm["main"]).reshape(-1, 3); half = arm["half"] + np.array(arm["wide"])
    mid = LineString(m[:, :2]); s = np.r_[0, np.cumsum(np.hypot(*np.diff(m[:, :2], axis=0).T))]
    n = np.gradient(q[:, :2], axis=0); n = np.stack([-n[:, 1], n[:, 0]], -1) / np.hypot(*n.T)[:, None]
    run = np.r_[0, np.cumsum(np.hypot(*np.diff(q[:, :2], axis=0).T))]
    out = np.zeros((len(q), 6))

    def gap(p):
        g = points(*game(p)); t = mid.project(g)
        return mid.distance(g) - np.interp(t, s, half), t

    for c, sg in ((0, -1), (3, 1)):
        e = q[:, :2] + n * (w / 2 + 1.7 * np.maximum(0, 1 - run / 7) ** 2)[:, None] * sg
        first = next(k for k in range(len(q)) if gap(e[k])[0] >= .02)
        if first:                               # mép ngõ bắt đầu đúng ở mép nhựa, không lấn vào lòng đường
            a, b = e[first - 1], e[first]
            for _ in range(20):
                h = (a + b) / 2; a, b = (h, b) if gap(h)[0] < .02 else (a, h)
            e[:first] = b
        for k in range(len(q)):
            d, t = gap(e[k])
            y = np.interp(t, s, m[:, 2]) + .015 - .03 * np.clip(d / 2.6, 0, 1); f = civic.ss(2.9, 6.5, d)
            out[k, c:c + 3] = *e[k], y * (1 - f) + q[k, 2] * f
    return {"edge": np.round(out, 3).tolist()}


def line_y(pts):
    q = np.array([(u, v, pad(v) if y is None else arm_y(u, v) if y == "tim" else y) for u, v, y in pts], float)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(q[:, :2], axis=0).T))]
    n = max(2, int(round(s[-1] / 1.5)) + 1)
    t = np.linspace(0, s[-1], n)
    o = np.stack([np.interp(t, s, q[:, k]) for k in range(3)], 1)
    if len(pts) > 2:  # bo các chỗ gãy, giữ hai đầu
        for k, sg in ((0, 1.6), (1, 1.6), (2, 1.8)):
            o[1:-1, k] = gaussian_filter1d(o[:, k], sg, mode="nearest")[1:-1]
    return o


def main():
    t = J("manifest.json")["terrain"]
    W, N = t["origin"]
    dem = np.maximum(np.fromfile(P_("elevation.f32"), "<f4").reshape(t["height"], t["width"]), 0).astype(float)
    IC = np.fromfile(P_("island_cells.i16"), "<i2").reshape(-1, 2)
    IG = np.fromfile(P_("island_ground.f32"), "<f4").reshape(-1, 9, 9)
    IM = np.fromfile(P_("island_mask.u8"), "u1").reshape(-1, 9, 9, 6)
    have = {tuple(c): k for k, c in enumerate(IC)}

    lines = {r[0]: line_y(r[3]) for r in ROADS}
    wide = {r[0]: r[1] for r in ROADS}
    strips = {k: LineString(q[:, :2]).buffer(wide[k] / 2, cap_style="flat") for k, q in lines.items()}
    court = box(-51.5, -19, 66.8, 105)          # lòng khu: đúng mặt nền nghiêng
    # ---------- lưới 3,75 m ----------
    reach = unary_union([court.buffer(26)] + [s.buffer(24) for s in strips.values()])
    corner = game([(-170, -75), (150, -75), (150, 215), (-170, 215)])
    i0, i1 = int((corner[:, 0].min() - W) / 30), int((corner[:, 0].max() - W) / 30)
    j0, j1 = int((N - corner[:, 1].max()) / 30), int((N - corner[:, 1].min()) / 30)
    sel = np.zeros((j1 - j0, i1 - i0), bool)
    for j in range(j0, j1):
        for i in range(i0, i1):
            c = local([[W + (i + 1) * 30, N - (j + 1) * 30]])[0]
            sel[j - j0, i - i0] = reach.distance(points(*c)) < 21
    ny, nx = sel.shape[0] * 8 + 1, sel.shape[1] * 8 + 1
    X, Z = np.meshgrid(W + (i0 + .5) * 30 + np.arange(nx) * 3.75, N - (j0 + .5) * 30 - np.arange(ny) * 3.75)
    H0 = np.zeros((ny, nx)); M = np.zeros((ny, nx, 6), "u1"); nrm = np.zeros((ny, nx), bool)
    u_, v_ = np.meshgrid(np.arange(9) / 8, np.arange(9) / 8)
    old = np.zeros((ny, nx), bool)
    for pas in (0, 1):                            # lưới thường trước, ô đường xuyên đảo đè sau (mép chung trùng nhau)
        for j in range(j0, j1):
            for i in range(i0, i1):
                s = np.s_[(j - j0) * 8:(j - j0) * 8 + 9, (i - i0) * 8:(i - i0) * 8 + 9]
                k = have.get((i, j))
                if pas == 0 and k is None:
                    q = dem[j:j + 2, i:i + 2]
                    H0[s] = civic.tri(q[0, 0], q[0, 1], q[1, 0], q[1, 1], u_, v_)
                elif pas == 1 and k is not None:
                    H0[s] = IG[k]; M[s] = IM[k]; old[s] = True
    L = local(np.stack([X, Z], -1)); Lu, Lv = L[..., 0], L[..., 1]
    P = points(Lu, Lv)
    inside = np.zeros((ny, nx), bool)             # đỉnh nằm hẳn trong vùng thay
    full = np.kron(sel, np.ones((8, 8), bool))
    cnt = np.zeros((ny, nx), int)
    for a, b in ((0, 0), (0, 1), (1, 0), (1, 1)):
        cnt[a:ny - 1 + a, b:nx - 1 + b] += full
    inside = cnt == 4
    # đường xuyên đảo: nền đường giữ nguyên
    road = J("island_road.json")
    main_ = np.array(road["arms"][0]["main"]).reshape(-1, 3)
    half = road["arms"][0]["half"] + np.array(road["arms"][0]["wide"])
    dm, km = cKDTree(main_[:, :2]).query(np.stack([X, Z], -1))
    dm = dm - half[km]
    T = np.full((ny, nx), np.nan)
    d_court = distance(P, court)
    dr = np.full((ny, nx), np.inf)
    for r in ("xom", "dau-bac", "dau-nam", "ngo-tren", "vao"):
        q = lines[r]
        d, k = cKDTree(q[:, :2]).query(L)
        e = d - wide[r] / 2
        m = (e < 2.7) & (e < dr) & (dm > 3.0)
        T[m] = q[k[m], 2] - .13
        dr = np.minimum(dr, e)
    for r in ("pho-bc", "pho-d"):
        dr = np.minimum(dr, distance(P, LineString(lines[r][:, :2])) - wide[r] / 2)
        m = (distance(P, strips[r]) < 2.7) & (np.isnan(T) | (r == "pho-d") | (Lu > -96))
        T[m] = pad(Lv[m]) - .13
    m = d_court < 2.7
    m &= ~((Lv < -8) & (Lu < -51.5))
    T[m] = pad(Lv[m]) - .13
    fixed = ~inside | (dm < 5.4) & np.isnan(T) | ~np.isnan(T)
    D = np.where(np.isnan(T), 0, T - H0)
    D[~inside] = 0
    # phần giữa: chênh cao chuyển êm (phương trình có tắt dần, tầm khoảng 14 m)
    idx = np.full((ny, nx), -1); fr = np.argwhere(~fixed); idx[~fixed] = np.arange(len(fr))
    rows, cols, vals, rhs = [], [], [], np.zeros(len(fr))
    sink = (3.75 / 14) ** 2
    for n, (j, i) in enumerate(fr):
        rows.append(n); cols.append(n); vals.append(4 + sink)
        for dj, di in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            k = idx[j + dj, i + di]
            if k >= 0: rows.append(n); cols.append(k); vals.append(-1)
            else: rhs[n] += D[j + dj, i + di]
    D[~fixed] = spsolve(coo_matrix((vals, (rows, cols))).tocsc(), rhs)
    H = H0 + D
    # không cho tam giác nào trồi qua mặt ngõ: hạ đỉnh của tam giác chạm ngõ
    for r, q in lines.items():
        n_ = np.gradient(q[:, :2], axis=0); n_ = np.stack([-n_[:, 1], n_[:, 0]], -1) / np.hypot(*n_.T)[:, None]
        for o in np.linspace(-1, 1, 7) * (wide[r] / 2 + .35):
            g = game(q[:, :2] + n_ * o)
            fi, fj = (g[:, 0] - X[0, 0]) / 3.75, (Z[0, 0] - g[:, 1]) / 3.75
            a, b = np.floor(fi).astype(int), np.floor(fj).astype(int)
            for k in range(len(q)):
                tx, ty = fi[k] - a[k], fj[k] - b[k]
                over = float(civic.tri(H[b[k], a[k]], H[b[k], a[k] + 1], H[b[k] + 1, a[k]], H[b[k] + 1, a[k] + 1], tx, ty)) - (q[k, 2] - .07)
                if over > .002:
                    for w in ((b[k], a[k]) if tx + ty <= 1 else (b[k] + 1, a[k] + 1), (b[k], a[k] + 1), (b[k] + 1, a[k])):
                        if inside[w] and dm[w] > 1.2: H[w] -= over
    print("nền đổi %.2f..%.2f m trên %d đỉnh" % ((H - H0).min(), (H - H0).max(), inside.sum()))
    # ---------- mặt nạ: 1 đất khô, 2 chỗ trống, 3-4 pháp tuyến, 5 sân bê tông ----------
    occ = unary_union([court] + list(strips.values()))
    do = distance(P, occ)
    near = (do < 30) & inside
    M[..., 2] = np.where(do < 2.2, 255, M[..., 2])
    lots = unary_union([box(-46.5, -9, 62.5, 40), box(-46.5, 53, 62.5, 77), box(-46.5, 77, 46.5, 101)])      # sân trong lô; ngoài lô là đất, cỏ tới mép ngõ
    M[..., 5] = np.where(inside & contains_xy(lots, Lu, Lv), 255, np.where(near & (dm > 4), np.minimum(M[..., 5], np.where(old, 255, 0)), M[..., 5]))
    M[..., 5] = np.where(inside & ~contains_xy(lots, Lu, Lv) & (Lv > -31) & (Lu > -120) & (Lu < 78), 0, M[..., 5])
    dirt = np.maximum(np.clip(1 - distance(P, Polygon([(-36, 113), (66, 113), (74, 118), (70, 160), (10, 182), (-18, 170), (-30, 128)])) / 9, 0, 1) * 150, np.clip(1 - (do - 1) / 4, 0, 1) * 105)
    dirt = np.maximum(dirt, np.clip(1 - distance(P, box(-50, -33, 40, -20)) / 5, 0, 1) * 70)
    M[..., 1] = np.where(inside & (dm > 5), np.maximum(np.where(Lv > -45, np.minimum(M[..., 1], 60), M[..., 1]), dirt), M[..., 1])
    gz, gx = np.gradient(H, 3.75); ln = np.sqrt(1 + gx ** 2 + gz ** 2)
    upd = inside
    M[..., 3] = np.where(upd | ~old, np.round(127.5 - gx / ln * 127), M[..., 3]); M[..., 4] = np.where(upd | ~old, np.round(127.5 - gz / ln * 127), M[..., 4])
    cells = np.argwhere(sel)
    s = lambda c: np.s_[c[0] * 8:c[0] * 8 + 9, c[1] * 8:c[1] * 8 + 9]
    (cells[:, ::-1] + [i0, j0]).astype("<i2").tofile(P_("khe_sau_cells.i16"))
    np.array([H[s(c)] for c in cells], "<f4").tofile(P_("khe_sau_ground.f32"))
    np.array([M[s(c)] for c in cells], "u1").tofile(P_("khe_sau_mask.u8"))
    # ---------- dữ liệu dùng chung ----------
    clear = unary_union([occ.buffer(2.0)] + [box(a, c, b, d).buffer(1.5) for a, b, c, d, *_ in NEIGH])
    tr = np.fromfile(P_("island_trees.f32"), "<f4").reshape(-1, 3); l = local(tr[:, :2])
    bad = contains_xy(clear, l[:, 0], l[:, 1]); tr[~bad].tofile(P_("island_trees.f32"))
    it = np.fromfile(P_("island_items_a.f32"), "<f4").reshape(-1, 7); l = local(it[:, [1, 3]])
    solid = unary_union([occ.buffer(.8)] + [box(a, c, b, d).buffer(.5) for a, b, c, d, *_ in NEIGH])
    gone = contains_xy(solid, l[:, 0], l[:, 1]) & (cKDTree(main_[:, :2]).query(it[:, [1, 3]].astype(float))[0] > 5.4)
    it[~gone].tofile(P_("island_items_a.f32"))
    n = len(road["side"]); road["side"] = [r for r in road["side"] if not r["id"].startswith(OLD_SIDE)]
    json.dump(road, open(P_("island_road.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    ib = J("island_buildings.json"); keep, cut = [], []
    lots = unary_union([occ.buffer(.4)] + [box(a, c, b, d) for a, b, c, d, *_ in NEIGH])
    for b in ib["buildings"]:
        q = Polygon(local(b["polygons"][0][0]))
        (cut if q.intersects(lots) else keep).append(b)
    ib["buildings"] = keep; json.dump(ib, open(P_("island_buildings.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    print("ô 30 m %d, bỏ %d cây, %d đồ ven đường, %d đường nhánh, nhà đè ngõ %s" % (len(cells), bad.sum(), gone.sum(), n - len(road["side"]), [b["id"][:18] for b in cut]))
    for r, q in lines.items():
        g = np.abs(np.diff(q[:, 2]) / np.hypot(*np.diff(q[:, :2], axis=0).T)); print("  ", r, "%.0f m, dốc nhất %.1f %%" % (np.hypot(*np.diff(q[:, :2], axis=0).T).sum(), g.max() * 100))
    hs = []
    for k, (a, b, c, d, col, h) in enumerate(NEIGH):
        ring = np.round(game([(a, c), (b, c), (b, d), (a, d)]), 2).tolist()
        if Polygon(ring).exterior.is_ccw is False: ring = ring[::-1]
        hs.append(dict(id="khesau/nha-%d" % k, name=None, category=None, buildingType=None, tourism=None, amenity=None, roofType=None, roofMaterial=None, facadeColor=None, polygons=[[ring]], levels=None, heightMeters=h, heightStatus="ESTIMATED", roofSat=col, **({"hip": True} if h < 5 else {})))
    units = []
    for r, R in ROWS.items():
        for k, c in enumerate(R["roofs"]):
            u0 = R["u0"] + 8 * k; a, b = sorted((R["front"], R["back"]))
            units.append(dict(row=r, n=k + 1, u=u0, roof=c, ring=np.round(game([(u0 + .2, a), (u0 + 7.8, a), (u0 + 7.8, b), (u0 + .2, b)]), 2).tolist()))
    assert len(units) == 54
    g = lambda p: np.round(game(p), 2).tolist()
    out = dict(note=__doc__.split("\n\n")[2].strip(), o=O.tolist(), u=U.round(6).tolist(), v=V.round(6).tolist(), pad=[11.2, -16, -0.9 / 124],
               rows={k: {a: b for a, b in R.items() if a != "roofs"} for k, R in ROWS.items()}, units=units, porch=PORCH, awn=AWN, yard=YARD, trees=TREES,
               roads=[dict(id=r[0], w=r[1], kind=r[2], p=np.round(lines[r[0]], 3).ravel().tolist(), **mouth(r[0], lines[r[0]], r[1])) for r in ROADS], houses=hs, lines=[dict(points=g(lines[r[0]][::4 if r[0][:3] != 'pho' else 200, :2]) + [g(lines[r[0]][-1, :2])], width=r[1]) for r in ROADS],
               places=[dict(id="khu-khe-sau", name="Khu tái định cư Khe Sâu (54 căn, thôn Hải Sơn)", game=g([(-30, 46.6)])[0], look=g([(10, 47)])[0])])
    json.dump(out, open(P_("khe_sau.json"), "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
