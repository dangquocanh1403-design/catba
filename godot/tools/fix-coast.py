# Áp đất lấn biển thấy trên ảnh vệ tinh (data/coast_fix.json) vào data/focus.f32 (lưới 5 m).
# Chạy SAU bake-focus.mjs, TRƯỚC bake-roads.mjs: python3 godot/tools/fix-coast.py
import json, os
import numpy as np
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
F = json.load(open(os.path.join(here, "focus.json")))
fx = json.load(open(os.path.join(here, "coast_fix.json")))
path = os.path.join(here, F["file"])
g = np.fromfile(path, "<f4").reshape(F["nz"], F["nx"])
h = float(fx["height"])
if F.get("extended"):
    raise SystemExit("Lưới đã mở rộng (extend-focus.py): chạy lại từ bake-focus.mjs trước")
n = 0
for i, j in fx["cells"]:
    if not (g[j, i] >= h):
        g[j, i] = h
        n += 1
# Mép đất mới: ô biển kề bên hạ dần (0,3 m) để bờ có dốc thay vì vách đứng.
for i, j in fx["cells"]:
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            a, b = i + di, j + dj
            if 0 <= a < F["nx"] and 0 <= b < F["nz"] and not (g[b, a] > -0.25):
                g[b, a] = 0.3
g.astype("<f4").tofile(path)
print("Đất lấn biển áp vào lưới:", n, "ô 5 m")
