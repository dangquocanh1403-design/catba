"""Mở rộng mảnh mặt đất 5 m (data/focus.f32) để phủ hết mạng đường (trước đây đường phía Tùng Thu nằm ngoài mảnh,
chạy trên lưới 30 m nên nhấp nhô). Phần thêm: DEM Copernicus 30 m nội suy bậc ba (trơn, không thêm chi tiết),
mép đất thấp cắt theo đường bờ OSM. ESTIMATED như phần cũ.
Chạy SAU fix-coast.py, TRƯỚC bake-roads.mjs: python3 godot/tools/extend-focus.py (chạy lại không mở rộng thêm)."""
import json, os
import numpy as np
from scipy import ndimage
from shapely.geometry import Polygon
from shapely import contains_xy
from shapely.ops import unary_union

here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
W, E, N, S = 36, 12, 150, 0  # số cột/hàng 5 m thêm mỗi phía (bội của 6 = ô 30 m)
F = json.load(open(os.path.join(here, "focus.json")))
if F.get("extended"):
    raise SystemExit("focus.f32 đã mở rộng rồi")
step, nx0, nz0 = F["step"], F["nx"], F["nz"]
old = np.fromfile(os.path.join(here, F["file"]), "<f4").reshape(nz0, nx0)
sand = np.fromfile(os.path.join(here, F["sandFile"]), "u1").reshape(nz0, nx0)
T = json.load(open(os.path.join(here, "manifest.json")))["terrain"]
dem = np.fromfile(os.path.join(here, T["file"]), "<f4").reshape(T["height"], T["width"]).astype(float)
sea = dem <= T["nodata"]
filled = np.where(sea, 0.0, np.maximum(dem, 0.0))

nx, nz = nx0 + W + E, nz0 + N + S
x0, z_top = F["x0"] - W * step, F["zTop"] + N * step
X = x0 + np.arange(nx) * step
Z = z_top - np.arange(nz) * step
gx, gz = np.meshgrid(X, Z)
ci = (gx - T["origin"][0]) / T["resolution"] - 0.5
cj = (T["origin"][1] - gz) / T["resolution"] - 0.5
h = np.maximum(ndimage.map_coordinates(filled, [cj, ci], order=3), 0.0)
wet = ndimage.map_coordinates(sea.astype(float), [cj, ci], order=1) > 0.5
ctx = json.load(open(os.path.join(here, "..", "..", "public/data/runtime-map/context.json")))
land = unary_union([Polygon(r).buffer(0) for r in ctx["boundary"]])
inside = contains_xy(land, gx, gz)
h[wet | (~inside & (h < 2.0))] = np.nan
h[inside & np.isnan(h)] = 0.0
sl = (slice(N, N + nz0), slice(W, W + nx0))
h[sl] = old
# Nối êm hai phần: làm mượt dải 20 m quanh đường ghép.
seam = np.zeros((nz, nx), bool)
seam[N, W:W + nx0] = seam[N:N + nz0, W] = seam[N:N + nz0, W + nx0 - 1] = True
band = ndimage.distance_transform_edt(~seam) <= 4
ok = ~np.isnan(h)
sm = ndimage.gaussian_filter(np.where(ok, h, 0), 2) / np.maximum(ndimage.gaussian_filter(ok.astype(float), 2), 1e-6)
h[band & ok] = sm[band & ok]
s2 = np.zeros((nz, nx), "u1")
s2[sl] = sand
h.astype("<f4").tofile(os.path.join(here, F["file"]))
s2.tofile(os.path.join(here, F["sandFile"]))
F.update({"x0": x0, "zTop": z_top, "nx": nx, "nz": nz, "extended": {"west": W, "east": E, "north": N, "south": S}})
json.dump(F, open(os.path.join(here, "focus.json"), "w"), ensure_ascii=False, indent=1)
print(f"Mảnh 5 m: {nx0}x{nz0} -> {nx}x{nz}, x {X[0]:.0f}..{X[-1]:.0f}, z {Z[-1]:.0f}..{Z[0]:.0f}")
