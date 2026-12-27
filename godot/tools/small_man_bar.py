#!/usr/bin/env python3
"""Quán Small Man Bar đối diện cổng Sun Cát Bà: nền đất, hình bao nhà, chỗ đứng -> data/small_man_bar.json, data/civic_small_man_bar_*

Chạy ở thư mục godot, SAU civic.py và petrol.py:  python3 tools/small_man_bar.py   (numpy, scipy, shapely; vài giây; chạy lại nhiều lần không đổi thêm).

VERIFIED: vị trí, bề ngang mặt tiền, nhà mái tôn bên phải (ghim Google Maps, hình nhà Overture "The Bigman", ảnh Esri z18, ảnh vệ tinh Google; mép đường của map); bốn tầng,
vườn trước, lò pizza bên phải, bưu điện bên trái (ảnh khách chụp 2024-2026, chỉ xem). ESTIMATED: cao độ nền, chiều sâu, chiều cao từng tầng, mặt sau, bưu điện.
Nền: mô hình độ cao 30 m dựng một quả đồi 9 m ngay dưới quán; ảnh thật là đất bằng ngang vỉa hè. San phẳng khu đất, phía sau có tường chắn.
File chung có sửa: xanh_features.json (bỏ một cây vỉa hè đứng chắn giữa mặt tiền).

Khung: gốc O góc trái chân mặt tiền, s sang phải khi đứng ngoài đường nhìn vào, d vào trong nhà (âm = ra phố).
"""
import json, os, sys
import numpy as np
from shapely import distance
from shapely.geometry import Polygon

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import civic

J, P_ = civic.J, civic.P_
O = np.array([220.2, -302.4])
T = np.array([0.582, -0.813]) / np.hypot(0.582, 0.813)
I = np.array([-T[1], T[0]])
Y0 = 3.60  # m: nền sân và chân nhà
WALL = 12.9  # tường chắn sau nhà
YARD = [(-6.6, -7.2), (15.8, -7.2), (15.8, 12.9), (-6.6, 12.9)]
RINGS = {
    "bar/small-man-bar": [(0, 0), (10, 0), (10, 10.5), (0, 10.5)],
    "bar/bep": [(10, 3.3), (15.5, 3.3), (15.5, 12.6), (10, 12.6)],
    "bar/buu-dien": [(-6.5, 0), (0, 0), (0, 12.9), (-6.5, 12.9)],
    "clear/small-man-bar-san": [(-6.5, -7.0), (15.5, -7.0), (15.5, 3.3), (10, 3.3), (10, 0), (-6.5, 0)],
}
TREE = (218.1, -311.7)


def game(p):
    p = np.asarray(p, float)
    return O + p[..., :1] * T + p[..., 1:2] * I


def main():
    ids = [x["id"] for x in J("focus_layers.json")["buildings"]]
    old = [i for i in ids if i.startswith("overture/ac2a250a")]
    assert len(old) == 1
    b = civic.Base()
    c = game([(4.5, 3.0)])[0]
    x0, z0 = b.x0 + 5 * round((c[0] - 25 - b.x0) / 5), b.zt - 5 * round((b.zt - c[1] + 25) / 5)
    pt = civic.Patch(b, x0, z0, x0 + 50, z0 + 50)
    q = np.stack([pt.X, pt.Z], -1) - O
    s, d = q @ T, q @ I
    H0 = pt.H0
    G = np.full(H0.shape, np.nan)
    # phố, vỉa hè và nhà hàng xóm giữ nguyên
    G[(d < -7.0) | (s > 20.0) | (s < -13.5) | (d > 18.0)] = H0[(d < -7.0) | (s > 20.0) | (s < -13.5) | (d > 18.0)]
    lot = (s > -7.0) & (s < 16.2) & (d > -4.8) & (d < WALL)
    G[lot] = Y0
    H = pt.solve(G)
    # sau tường chắn: hạ đất sát tường để tam giác 1,25 m không lòi ra trước tường
    behind = (s > -1.0) & (s < 16.2) & (d >= WALL) & (d < WALL + civic.TUCK)
    H[behind] = Y0
    yard = Polygon(game(YARD))
    dist = distance(pt.P, yard)
    mask = np.zeros(H0.shape + (3,), np.uint8)
    mask[..., 2] = np.where((dist < 2.5) | ((s > -14.0) & (s < 18.0) & (d > -7.0) & (d < 21.0)), 255, 0)  # quanh nhà là nền cứng, không để nhà trên cỏ
    cells = civic.cells_of(pt, H, mask)
    H.astype("<f4").tofile(P_("civic_small_man_bar_fine.f32"))
    mask.tofile(P_("civic_small_man_bar_fine.u8"))
    cells.tofile(P_("civic_small_man_bar_cells.u8"))
    print("Small Man Bar: ô mịn %d, đổi %.2f..%.2f m" % (cells.sum(), (H - H0).min(), (H - H0).max()))
    g = lambda p: np.round(game(p), 2).tolist()
    x = J("xanh_features.json")
    n = len(x["street_trees"])
    x["street_trees"] = [t for t in x["street_trees"] if np.hypot(t[0] - TREE[0], t[1] - TREE[1]) > 0.5]
    if len(x["street_trees"]) != n:
        json.dump(x, open(P_("xanh_features.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        print("bỏ", n - len(x["street_trees"]), "cây vỉa hè")
    json.dump({
        "note": __doc__.split("\n\n")[2].strip(),
        "replaces": old,
        "patches": [pt.meta(name="small_man_bar", yard=g(YARD))],
        "o": O.tolist(), "out": (-I).round(6).tolist(), "y": Y0, "wall": WALL,
        "back": g([(12.4, WALL), (5.0, WALL), (-0.1, WALL)]),
        "terrace": g([(-0.6, -6.95), (15.6, -6.95), (15.6, 0.3), (-0.6, 0.3)]),
        "kerb": g([(-0.6, -7.05), (15.6, -7.05)]),
        "rings": [{"id": k, "ring": g(v)} for k, v in RINGS.items()],
        "places": [{"id": "small-man-bar", "name": "Small Man Bar (đối diện cổng Sun Cát Bà)", "game": g([(4.9, -15.5)])[0], "look": g([(4.9, 0)])[0]}],
    }, open(P_("small_man_bar.json"), "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
