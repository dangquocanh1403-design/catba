"""Đắp dải đất phía núi dọc lối đi sau bãi Cát Cò 1 (way/627332737) lên sát mặt lối đi.

Chạy sau tools/bake-roads.mjs (tools/cat_co.py ghi lại lưới):  python3 godot/tools/cat_co_edges.py
cat_co.py san đất phẳng rộng hơn lối đi 1,3 m, còn bên trong là hố cát sâu tới 5 m kẹp giữa lối đi và vách: bậc lưới 1,25 m thành các nêm đá nhọn.
Tool này lấp hố đó bằng nền thoải ngay dưới mặt lối đi. Cao độ ESTIMATED (như cả lối đi). Ghi cả lưới 5 m (ground_surface, focus_graded) vì
terrain.gd suy ra độ hạ dưới đường từ hiệu hai lưới. Chạy lại nhiều lần không đổi kết quả.
"""
import json, os
import numpy as np

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
W = json.load(open(os.path.join(D, "cat_co_walk.json")))
nx, nz, step = W["nx"], W["nz"], W["step"]
H = np.fromfile(os.path.join(D, "cat_co_fine.f32"), "<f4").reshape(nz, nx)
M = np.fromfile(os.path.join(D, "cat_co_fine.u8"), "u1").reshape(nz, nx, 3)
gx, gz = np.meshgrid(W["x0"] + np.arange(nx) * step, W["zTop"] - np.arange(nz) * step)
seg = next(s for s in W["segments"] if s["id"].startswith("way/627332737"))
P = np.array(seg["pts"])
half = seg["width"] / 2
inland = -seg["sea"]  # +1: bên trái hướng đi
T = np.gradient(P[:, :2], axis=0)
T /= np.hypot(*T.T)[:, None]
WIDE = 11.0
box = (gx > P[:, 0].min() - 12) & (gx < P[:, 0].max() + 12) & (gz > P[:, 1].min() - 12) & (gz < P[:, 1].max() + 12)
ii = np.argwhere(box)
dx, dz = gx[box][:, None] - P[None, :, 0], gz[box][:, None] - P[None, :, 1]
dist = np.hypot(dx, dz)
k = dist.argmin(1)
r = np.arange(len(k))
d = dist[r, k]
off = (-T[k, 1] * dx[r, k] + T[k, 0] * dz[r, k]) * inland
other = np.vstack([np.array(s["pts"])[:, :2] for s in W["segments"] if s is not seg])  # lối đi khác: giữ nguyên đất
free = np.array([np.hypot(other[:, 0] - gx[a, b], other[:, 1] - gz[a, b]).min() for a, b in ii]) > 3.2
H0 = H.copy()
done = 0
for q in np.flatnonzero((off > half - 1.4) & (d < WIDE) & free & (k > 0) & (k < len(P) - 1) & (gx[box] < 566)):
    a, b = ii[q]
    want = P[k[q], 2] - 0.14 - 0.05 * max(d[q] - half - 1.3, 0.0) - 0.25 * max(d[q] - 6.0, 0.0)
    if H[a, b] < want - 0.02:
        H[a, b] = want
        M[a, b, 0], M[a, b, 1] = 0, 255  # cát
        done += 1
    elif d[q] < half + 3.2 and H[a, b] < P[k[q], 2] + 0.1 and M[a, b, 0] > M[a, b, 1]:
        M[a, b, 0], M[a, b, 1] = 0, 255  # mép đã san sẵn: cát thay cho vân đá
# Không trồng cây trùm lên cầu trượt nước (hai vòng xoắn và sàn xuất phát, scripts/cat_co_walk.gd): kênh 2 = chỗ trống.
for x, z, rad in ((478.4, -1146.8, 7.5), (470.4, -1142.6, 7.5), (482.5, -1154.0, 5.0), (486.5, -1160.5, 5.0)):
    M[np.hypot(gx - x, gz - z) < rad, 2] = 255
dH = H - H0
H.astype("<f4").tofile(os.path.join(D, "cat_co_fine.f32"))
M.tofile(os.path.join(D, "cat_co_fine.u8"))
F = json.load(open(os.path.join(D, "focus.json")))
sub = W["sub"]
for name in ("ground_surface.f32", "focus_graded.f32"):
    G = np.fromfile(os.path.join(D, name), "<f4").reshape(F["nz"], F["nx"])
    for j in range(1, W["nj"]):
        for i in range(1, W["ni"]):
            v = dH[j * sub, i * sub]
            if v:
                G[W["j0"] + j, W["i0"] + i] += v
    G.astype("<f4").tofile(os.path.join(D, name))
print(f"đã đắp {done} nút đất phía núi của lối đi sau bãi Cát Cò 1, cao nhất {dH.max():.1f} m")
