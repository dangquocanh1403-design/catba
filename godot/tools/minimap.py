#!/usr/bin/env python3
"""Nền minimap: bờ nước và đồi núi của cả đảo -> data/minimap_dao.png (10 m/điểm), data/minimap_pho.png (thị trấn, 2,5 m/điểm), data/minimap.json,
data/sea_lanes.json (lưới biển cho thuyền tìm đường)

Chạy lại khi mặt đất trong game đổi (trong thư mục godot/, khoảng nửa phút):
    godot --headless --path . -s res://tools/minimap_heights.gd
    python3 tools/minimap.py [thư mục user:// của game]
rồi mở trình soạn Godot để nạp lại ảnh.

Kênh R: khoảng cách có dấu tới mép nước (0,5 = mép, lớn hơn = đất), kênh G: sáng tối sườn núi, kênh B: độ cao (255 = 330 m).
Đường và nhà KHÔNG nằm trong ảnh: scripts/hud_map.gd vẽ thẳng từ dữ liệu của map nên luôn khớp với map đang chạy.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, label, zoom

SEA = -0.25  # main.gd SEA_LEVEL
USER = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/.local/share/godot/app_userdata/Cat Ba Life RP - Godot")
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")


def rings(land, s):
    """Hồ, kênh trong thị trấn và hồ ở vườn quốc gia: mặt nước vẽ riêng nên cao độ không cho biết."""
    for ring in land:
        yield [((x - s["west"]) / s["step"] - 0.5, (s["north"] - z) / s["step"] - 0.5) for x, z in ring]


def sea_lanes(s, sd):
    """Lưới 30 m cho thuyền tìm đường (scripts/navigator.gd): ô cách bờ dưới 8 m là đặc, ô có bè cá thì đi vòng nếu được."""
    n = 3
    nz, nx = sd.shape[0] // n, sd.shape[1] // n
    block = (sd[: nz * n, : nx * n].reshape(nz, n, nx, n).max((1, 3)) > -8)
    ids, _ = label(~block)
    size = np.bincount(ids.ravel())
    size[0] = 0
    block |= ids != size.argmax()  # chỉ giữ vùng biển thông nhau, bỏ hồ và vũng kín
    runs = []
    for j, row in enumerate(block):
        e = np.flatnonzero(np.diff(np.concatenate([[0], row.astype(np.int8), [0]])))
        for a, b in zip(e[::2], e[1::2]):
            runs += [int(a), j, int(b - a)]
    slow = set()
    for r in json.load(open(os.path.join(HERE, "lan_ha.json")))["rafts"]:
        t = np.radians(r["a"])
        for c in r["cells"]:
            x = r["at"][0] + 5 * (c[0] * np.cos(t) - c[1] * np.sin(t))
            z = r["at"][1] + 5 * (c[0] * np.sin(t) + c[1] * np.cos(t))
            slow.add((int((x - s["west"]) // (n * s["step"])), int((s["north"] - z) // (n * s["step"]))))
    slow = sorted(q for q in slow if 0 <= q[0] < nx and 0 <= q[1] < nz)
    json.dump({"west": s["west"], "north": s["north"], "step": n * s["step"], "nx": nx, "nz": nz, "runs": runs, "slow": [int(v) for q in slow for v in q]},
              open(os.path.join(HERE, "sea_lanes.json"), "w"), separators=(",", ":"))
    print("luồng thuyền", (nz, nx), "biển %.0f%%" % (100 - block.mean() * 100), len(runs) // 3, "đoạn")


def main():
    sheets = json.load(open(os.path.join(USER, "minimap.json")))
    water = [l["ring"] for l in json.load(open(os.path.join(HERE, "lakes.json")))["lakes"]]
    water.append(json.load(open(os.path.join(HERE, "national_park.json")))["lake"])
    manifest = json.load(open(os.path.join(HERE, "manifest.json")))["landcover"]
    osm = np.asarray(Image.open(os.path.join(HERE, "landcover_b.png")))[:, :, 0] > 127
    out = {}
    for name, s in sheets.items():
        h = np.fromfile(os.path.join(USER, f"minimap_{name}.f32"), "<f4").reshape(s["nz"], s["nx"])
        wet = h < SEA
        # Vũng thấp lẫn trong đất (nhiễu DEM) không phải nước: chỉ giữ vùng nước từ 1500 m² trở lên.
        ids, n = label(wet)
        size = np.bincount(ids.ravel())
        wet &= size[ids] * s["step"] ** 2 >= 1500
        ids, n = label(~wet)  # vệt đất một ô ở rìa lưới (ngoài khơi phía đông, phía nam) là mép dữ liệu, không phải đảo
        if name == "dao":
            wet |= np.isin(ids, np.union1d(ids[-1], ids[:, -1])[1:])
        if name == "dao":  # hồ, đầm trong OSM ở ngoài thị trấn
            x = s["west"] + (np.arange(s["nx"]) + 0.5) * s["step"]
            z = s["north"] - (np.arange(s["nz"]) + 0.5) * s["step"]
            i = ((x - manifest["west"]) / manifest["resolution"]).astype(int)
            j = ((manifest["north"] - z) / manifest["resolution"]).astype(int)
            ok = (i[None, :] >= 0) & (i[None, :] < osm.shape[1]) & (j[:, None] >= 0) & (j[:, None] < osm.shape[0])
            town = (x[None, :] > -1100) & (x[None, :] < 1500) & (z[:, None] < 1500)
            lake = osm[np.clip(j, 0, osm.shape[0] - 1)][:, np.clip(i, 0, osm.shape[1] - 1)]
            wet |= lake & ok & ~town
        im = Image.fromarray(wet)
        d = ImageDraw.Draw(im)
        for r in rings(water, s):
            d.polygon(r, fill=1)
        wet = np.asarray(im)
        reach = 40.0
        sd = (distance_transform_edt(~wet) - distance_transform_edt(wet)) * s["step"]
        sd = gaussian_filter(sd.astype(np.float32), 0.7)
        # Sườn núi: ánh sáng từ tây bắc, làm mịn khoảng 12 m để không thấy bậc lưới DEM.
        g = gaussian_filter(np.maximum(h, 0), 12.0 / s["step"])
        dz, dx = np.gradient(g, s["step"])
        light = (-dx * -0.6 + -dz * -0.6 + 0.53) / np.sqrt(1 + dx * dx + dz * dz)
        rgb = np.stack([
            np.clip(0.5 + sd / (2 * reach), 0, 1),
            np.clip(light, 0, 1),
            np.clip(g / 330.0, 0, 1),
        ], -1)
        Image.fromarray((rgb * 255 + 0.5).astype(np.uint8)).save(os.path.join(HERE, f"minimap_{name}.png"))
        out[name] = dict(s, reach=reach)
        if name == "dao":
            sea_lanes(s, sd)
        print(name, h.shape, "nước %.0f%%" % (wet.mean() * 100), "cao nhất %.0f m" % h.max())
    json.dump(out, open(os.path.join(HERE, "minimap.json"), "w"))


main()
