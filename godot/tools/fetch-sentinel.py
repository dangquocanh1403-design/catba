# Ảnh vệ tinh Sentinel-2 L2A (ESA Copernicus, kho mở AWS sentinel-cogs) cho khu thị trấn + Xanh Island.
# Cảnh S2A_48QYH_20261013 (mây 3,7 %). Độ phân giải 10 m. Dùng để phân loại: mặt nước / cây cỏ (NDVI cao) / bê tông-đất trống.
# Cần: pip install rasterio numpy.  Chạy: python3 godot/tools/fetch-sentinel.py  -> godot/data/sentinel_town.u8 + .json
import json, os
import numpy as np
import rasterio
from rasterio.windows import from_bounds

SCENE = "sentinel-s2-l2a-cogs/48/Q/YH/2026/10/S2A_48QYH_20261013_0_L2A"
BASE = "https://sentinel-cogs.s3.us-west-2.amazonaws.com/" + SCENE + "/"
E0, N0 = 713212.3122, 2293338.518
WEST, EAST, SOUTH, NORTH = -780, 1200, -1580, 1060  # game m (cả khu Hà Sen phía Bắc)
out = {}
for b in ["B04", "B08"]:
    with rasterio.open(BASE + b + ".tif") as ds:
        w = from_bounds(E0 + WEST, N0 + SOUTH, E0 + EAST, N0 + NORTH, ds.transform)
        out[b] = ds.read(1, window=w, boundless=True).astype(float)
        tr = ds.window_transform(w)
r, n = out["B04"], out["B08"]
ndvi = (n - r) / (n + r + 1e-6)
water = (n < 1100) & (ndvi < 0.15)
code = np.clip(np.round((ndvi + 1.0) * 127.0), 0, 254).astype(np.uint8)
code[water] = 255
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
code.tofile(os.path.join(here, "sentinel_town.u8"))
json.dump({
    "status": "VERIFIED (ảnh vệ tinh Sentinel-2 L2A 10 m, 2026-10-13); phân loại bê tông/cây cỏ theo ngưỡng NDVI là ESTIMATED",
    "source": BASE, "file": "sentinel_town.u8",
    "layout": "uint8, hàng từ Bắc xuống Nam; giá trị = round((NDVI+1)*127), 255 = mặt nước",
    "west": tr.c - E0, "north": tr.f - N0, "resolution": 10, "width": int(code.shape[1]), "height": int(code.shape[0]),
}, open(os.path.join(here, "sentinel_town.json"), "w"), ensure_ascii=False, indent=1)
print("sentinel_town:", code.shape, "nước", int(water.sum()), "ô")
