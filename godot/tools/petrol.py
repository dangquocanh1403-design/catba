#!/usr/bin/env python3
"""Hai cây xăng Petrolimex đang hoạt động trên đảo Cát Bà: nền, sân, miệng đường vào -> data/petrol*.*

Chạy SAU CÙNG, sau coast_road.py, island_road.py, civic.py:  python3 tools/petrol.py   (numpy, scipy, shapely; vài giây; chạy lại nhiều lần không đổi thêm).

VERIFIED: hai cửa hàng, tên, địa chỉ, điện thoại trên biển hiệu (ảnh khách 2025-2026) và danh sách cửa hàng của Petrolimex Hải Phòng; vị trí ghim Google Maps;
mái che, nhà bán hàng, sân của Cửa hàng 69 đo trên ảnh Esri z19; mái che, nhà sau, nhà hai bên của Cửa hàng 25 đo trên ảnh toàn cảnh từ flycam 07/2024.
ESTIMATED: cao độ sân, chiều cao, mặt sau. File chung có sửa: coast_ground.f32, coast_mask.u8, coast_cells.i16 (nền sân Cửa hàng 69), coast_trees.f32,
coast_items.f32, coast_buildings.json (bỏ cây, đèn, nhà vẽ trùng trong sân), coast_road.json (mouthL: hè hạ xuống thành miệng vào sân).

Khung từng cửa hàng: gốc giữa mép trước mái che, x sang phải khi đứng ngoài đường nhìn vào, z ra phía đường.
"""
import json, os, sys
import numpy as np
from shapely import contains_xy, distance, points
from shapely.geometry import Polygon

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import civic

J, P_ = civic.J, civic.P_


class Frame:
    def __init__(self, o, x):
        self.o = np.array(o, float)
        self.x = np.array(x, float) / np.hypot(*x)
        self.z = np.array([self.x[1], -self.x[0]])

    def game(self, p):
        p = np.asarray(p, float)
        return self.o + p[..., :1] * self.x + p[..., 1:2] * self.z

    def local(self, g):
        d = np.asarray(g, float) - self.o
        return np.stack([d @ self.x, d @ self.z], -1)


# ---------- Cửa hàng 25, số 11 đường Hà Sen ----------
F25 = Frame((-132.05, 520.1), (-0.961, 0.278))
Y25 = 25.42
YARD25 = [(-8.3, 11.1), (-7.75, -4.5), (-10.4, -19.7), (-9.4, -22.9), (2.2, -22.9), (4.9, -17.3), (4.95, -7.2), (4.95, 2.8), (2.0, 9.2), (0.4, 12.7)]
WEST25 = [(5.15, -5.6), (9.35, -5.6), (9.35, -17.3), (5.15, -17.3)]  # nhà bên trái ảnh: mái đỏ sẫm, tường vữa cũ nhìn vào sân
REPLACES25 = ["overture/" + k for k in ("717cfc82", "f4f90c56", "5e1fffe7", "ba1f5ee1", "0d1be81c", "3738d920")]

# ---------- Cửa hàng 69, TDP Hùng Sơn ----------
F69 = Frame((-1671.5, 1238.3), (-0.535, 0.845))
Y69 = 5.16
YARD69 = [(-25.4, 6.0), (24.0, 6.0), (24.0, -55.0), (-24.6, -55.0), (-24.6, -16.0), (-25.4, -16.0)]
GRASS69 = [(11.0, -25.0), (23.8, -25.0), (23.8, -54.8), (11.0, -54.8)]
REPLACES69 = ["overture/" + k for k in ("3644d2c8", "5ede552c", "06808b8f", "80ec67c5")]


def town(out):
    """Mảnh mịn 1,25 m cho sân Cửa hàng 25 (cùng cách ghép với civic, terrain.gd nạp trong _load_civic)."""
    b = civic.Base()
    c = F25.game([(0, -6)])[0]
    x0, z0 = b.x0 + 5 * round((c[0] - 25 - b.x0) / 5), b.zt - 5 * round((b.zt - c[1] + 25) / 5)
    pt = civic.Patch(b, x0, z0, x0 + 50, z0 + 50)
    ring = F25.game(YARD25)
    yard = Polygon(ring)
    d = distance(pt.P, yard)
    lz = F25.local(np.stack([pt.X, pt.Z], -1))[..., 1]
    T = np.full(pt.X.shape, np.nan)
    m = d < 0.9
    T[m] = (Y25 + (pt.H0 - Y25) * civic.ss(1.5, 9.0, lz))[m]
    T[(d > 3.2) | (lz > 9.0)] = pt.H0[(d > 3.2) | (lz > 9.0)]
    H = pt.solve(T)
    mask = np.zeros(pt.X.shape + (3,), np.uint8)
    mask[..., 2] = np.where(d < 2.0, 255, 0)
    cells = civic.cells_of(pt, H, mask)
    H.astype("<f4").tofile(P_("civic_petrol_fine.f32"))
    mask.tofile(P_("civic_petrol_fine.u8"))
    cells.tofile(P_("civic_petrol_cells.u8"))
    print("Cửa hàng 25: ô mịn %d, đổi %.2f..%.2f m" % (cells.sum(), (H - pt.H0).min(), (H - pt.H0).max()))
    out["patches"] = [pt.meta(name="petrol", yard=np.round(ring, 2).tolist())]


def coast(out):
    """Nền sân Cửa hàng 69 trên lưới 3,75 m dọc đường ven biển."""
    t = J("manifest.json")["terrain"]
    W, N = t["origin"]
    dem = np.fromfile(P_("elevation.f32"), "<f4").reshape(t["height"], t["width"])
    C = np.fromfile(P_("coast_cells.i16"), "<i2").reshape(-1, 2)
    H = np.fromfile(P_("coast_ground.f32"), "<f4").reshape(-1, 9, 9)
    M = np.fromfile(P_("coast_mask.u8"), "u1").reshape(-1, 9, 9, 6)
    ring = F69.game(YARD69)
    yard = Polygon(ring)
    have = {tuple(c) for c in C}
    u, v = np.meshgrid(np.arange(9) / 8, np.arange(9) / 8)
    new = []
    for i in range(int((ring[:, 0].min() - W) / 30) - 2, int((ring[:, 0].max() - W) / 30) + 2):
        for j in range(int((N - ring[:, 1].max()) / 30) - 2, int((N - ring[:, 1].min()) / 30) + 2):
            cx, cz = W + (i + 1) * 30, N - (j + 1) * 30
            box = Polygon([(cx - 15, cz - 15), (cx + 15, cz - 15), (cx + 15, cz + 15), (cx - 15, cz + 15)])
            if (i, j) not in have and yard.distance(box) < 8.0:
                q = dem[j:j + 2, i:i + 2].astype(float)
                assert q.min() > 0
                h = civic.tri(q[0, 0], q[0, 1], q[1, 0], q[1, 1], u, v)
                gx, gz = np.gradient(h, 3.75)[1], np.gradient(h, 3.75)[0]
                ln = np.sqrt(1 + gx ** 2 + gz ** 2)
                m = np.zeros((9, 9, 6), "u1")
                m[..., 3], m[..., 4] = np.round(127.5 - gx / ln * 127), np.round(127.5 - gz / ln * 127)
                new.append(((i, j), h, m))
    if new:
        C = np.vstack([C, np.array([n[0] for n in new], "<i2")])
        H = np.concatenate([H, np.array([n[1] for n in new], "<f4")])
        M = np.concatenate([M, np.array([n[2] for n in new])])
    road = J("coast_road.json")
    main = np.array(road["main"]).reshape(-1, 3)
    from shapely.geometry import LineString
    line = LineString(main[380:430, :2])
    done = 0
    grass = Polygon(F69.game(GRASS69))
    for k, (i, j) in enumerate(C):
        X = W + (i + 0.5) * 30 + np.arange(9) * 3.75
        Z = N - (j + 0.5) * 30 - np.arange(9) * 3.75
        if abs(X.mean() - ring[0, 0]) > 120 or abs(Z.mean() - ring[0, 1]) > 120:
            continue
        X, Z = np.meshgrid(X, Z)
        P = points(X, Z)
        d = distance(P, yard)
        off = distance(P, line) > 14.2  # dải sát đường do coast_road.py đã hạ đúng dưới mặt nhựa
        h = np.where(d < 5.4, Y69 - 0.15, np.maximum(H[k], Y69 - 0.15 - (d - 5.4) / 1.6))
        H[k] = np.where(off & (d < 12), h, H[k])
        lawn = contains_xy(grass.buffer(-1.0), X, Z)
        M[k][..., 2] = np.where(d < 3.0, 255, M[k][..., 2])
        M[k][..., 5] = np.where(d < 1.0, np.where(lawn, 0, 255), np.where(d < 14, 0, M[k][..., 5]))
        done += 1
    # pháp tuyến các ô vừa sửa
    at = {}
    for k, (i, j) in enumerate(C):
        at[(i, j)] = k
    for (i, j), k in at.items():
        cx, cz = W + (i + 1) * 30, N - (j + 1) * 30
        if yard.distance(points(cx, cz)) > 40:
            continue
        g = np.full((11, 11), np.nan)
        g[1:-1, 1:-1] = H[k]
        for di, dj, s, q in ((-1, 0, np.s_[1:-1, 0], np.s_[:, 7]), (1, 0, np.s_[1:-1, -1], np.s_[:, 1]), (0, -1, np.s_[0, 1:-1], np.s_[7, :]), (0, 1, np.s_[-1, 1:-1], np.s_[1, :])):
            if (i + di, j + dj) in at:
                g[s] = H[at[(i + di, j + dj)]][q]
        g[1:-1, 0] = np.where(np.isnan(g[1:-1, 0]), 2 * g[1:-1, 1] - g[1:-1, 2], g[1:-1, 0])
        g[1:-1, -1] = np.where(np.isnan(g[1:-1, -1]), 2 * g[1:-1, -2] - g[1:-1, -3], g[1:-1, -1])
        g[0, 1:-1] = np.where(np.isnan(g[0, 1:-1]), 2 * g[1, 1:-1] - g[2, 1:-1], g[0, 1:-1])
        g[-1, 1:-1] = np.where(np.isnan(g[-1, 1:-1]), 2 * g[-2, 1:-1] - g[-3, 1:-1], g[-1, 1:-1])
        dx, dz = (g[1:-1, 2:] - g[1:-1, :-2]) / 7.5, (g[2:, 1:-1] - g[:-2, 1:-1]) / 7.5
        ln = np.sqrt(1 + dx ** 2 + dz ** 2)
        M[k][..., 3], M[k][..., 4] = np.round(127.5 - dx / ln * 127), np.round(127.5 - dz / ln * 127)
    C.astype("<i2").tofile(P_("coast_cells.i16"))
    H.astype("<f4").tofile(P_("coast_ground.f32"))
    M.tofile(P_("coast_mask.u8"))
    # miệng vào sân: mọi mặt cắt đường nằm trong bề ngang sân
    lx = F69.local(main[:, :2])
    near = np.flatnonzero((np.abs(lx[:, 1]) < 30) & (lx[:, 0] > -23.5) & (lx[:, 0] < 23.0))
    for k in near[:-1]:
        road["mouthL"][k] = 1
    json.dump(road, open(P_("coast_road.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    front = []
    D = np.gradient(main[:, :2], axis=0)
    D /= np.hypot(*D.T)[:, None]
    side = np.sign(((F69.o - main[near[0], :2]) * np.array([-D[near[0], 1], D[near[0], 0]])).sum())
    for k in near:
        n = np.array([-D[k, 1], D[k, 0]]) * side
        q = main[k, :2] + n * (road["half"] + road["wide"][k] + 3.6)
        front.append([*np.round(F69.local(q), 3).tolist(), round(main[k, 2] - 0.03 - Y69, 3)])
    print("Cửa hàng 69: ô 30 m mới %d, đã xét %d, miệng vào sân %d bước, mép trước z %.2f..%.2f" % (len(new), done, len(near), min(f[1] for f in front), max(f[1] for f in front)))
    keep = yard.buffer(3.0)
    tr = np.fromfile(P_("coast_trees.f32"), "<f4").reshape(-1, 3)
    bad = contains_xy(keep, tr[:, 0].astype(float), tr[:, 1].astype(float))
    tr[~bad].tofile(P_("coast_trees.f32"))
    it = np.fromfile(P_("coast_items.f32"), "<f4").reshape(-1, 7)
    gone = contains_xy(yard.buffer(4.0), it[:, 1].astype(float), it[:, 3].astype(float))
    it[~gone].tofile(P_("coast_items.f32"))
    cb = J("coast_buildings.json")
    n = len(cb["buildings"])
    cb["buildings"] = [b for b in cb["buildings"] if not any(b["id"].startswith(r) for r in REPLACES69)]
    json.dump(cb, open(P_("coast_buildings.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    print("bỏ %d cây, %d đồ ven đường, %d nhà trong sân" % (bad.sum(), gone.sum(), n - len(cb["buildings"])))
    out["front69"] = front


def main():
    ids = [x["id"] for x in J("focus_layers.json")["buildings"]]
    full = [i for r in REPLACES25 for i in ids if i.startswith(r)]
    assert len(full) == len(REPLACES25)
    g = lambda F, p: np.round(F.game(p), 2).tolist()
    out = {"note": __doc__.split("\n\n")[2].strip(), "replaces": full}
    town(out)
    coast(out)
    out |= {
        "s25": {"o": F25.o.tolist(), "z": F25.z.round(6).tolist(), "y": Y25, "yard": g(F25, YARD25)},
        "s69": {"o": F69.o.tolist(), "z": F69.z.round(6).tolist(), "y": Y69, "yard": g(F69, YARD69)},
        "rings": [{"id": "petrol/25", "ring": g(F25, YARD25)}, {"id": "petrol/25-nha-tay", "ring": g(F25, WEST25)}, {"id": "petrol/25-nha-dong", "ring": g(F25, [(-9.6, -7.0), (-18.3, -4.1), (-22.2, -15.8), (-13.5, -18.8)])}, {"id": "petrol/69", "ring": g(F69, YARD69)}],
        "places": [{"id": "cay-xang-25", "name": "Cây xăng Petrolimex Cửa hàng 25 (11 Hà Sen)", "game": g(F25, [(1.5, 8.2)])[0], "look": g(F25, [(-0.5, 0)])[0]},
                   {"id": "cay-xang-69", "name": "Cây xăng Petrolimex Cửa hàng 69 (TDP Hùng Sơn)", "game": g(F69, [(6.0, 12.0)])[0], "look": g(F69, [(-3.0, -3.0)])[0]}],
    }
    json.dump(out, open(P_("petrol.json"), "w"), ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
