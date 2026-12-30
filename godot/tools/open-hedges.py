"""Mở lối qua hàng rào cây của công viên Phố Cát Bà (data/xanh_features.json: park.hedges).

Chạy sau tools/park-strip.py:  python3 godot/tools/open-hedges.py
Rào cây là TRANG TRÍ, nên phải nhường mọi lối đi: chừa khoảng trống ở lối đi OSM cắt qua hoặc kết thúc sát rào, ở vạch qua đường,
và cứ khoảng 40 m có một lối nhỏ để vào bãi cỏ. Chạy lại nhiều lần không đổi kết quả (rào gốc giữ ở park.hedges_full).
"""
import json, os
from shapely.geometry import LineString, Point
from shapely.ops import unary_union

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
F = os.path.join(D, "xanh_features.json")
f = json.load(open(F))
roads = json.load(open(os.path.join(D, "focus_layers.json")))["roads"]
park = f["park"]
full = park.setdefault("hedges_full", park["hedges"])
SIDE = 1.0  # xanh_features.gd đặt rào thụt vào công viên 1 m so với đường vẽ
EVERY = 40.0
out, count = [], 0
for h in full:
    line = LineString(h)
    holes = []
    for r in roads:
        if r["kind"] != "path":
            continue
        p = LineString(r["points"])
        if p.distance(line) > 4.0:
            continue
        near = [p.intersection(line.buffer(SIDE + 0.6))] if p.distance(line) < SIDE + 0.6 else []
        near += [Point(e) for e in (p.coords[0], p.coords[-1]) if Point(e).distance(line) < 4.0]
        for g in near:
            if g.length > 12:  # lối chạy dọc rào, không cắt qua: chỉ mở ở hai đầu
                continue
            spot = line.interpolate(line.project(g.centroid))
            holes.append(spot.buffer(float(r["width"]) / 2 + 0.9))
    for z in f["marks"]["zebras"]:
        c = Point(z["c"][0], z["c"][1])
        if c.distance(line) < 12:
            holes.append(line.interpolate(line.project(c)).buffer(2.0))
    cut = line.difference(unary_union(holes)) if holes else line
    for part in getattr(cut, "geoms", [cut]):
        n = int(part.length // EVERY) + 1
        for k in range(1, n):
            cut = cut.difference(part.interpolate(k / n, normalized=True).buffer(1.2))
    parts = [g for g in getattr(cut, "geoms", [cut]) if g.length > 1.5]
    count += len(parts) - 1
    out += [[[round(x, 2), round(z, 2)] for x, z in g.coords] for g in parts]
park["hedges"] = out
json.dump(f, open(F, "w"), ensure_ascii=False, indent=1)
print(f"rào cây công viên: {len(full)} hàng dài -> {len(out)} đoạn, {count} lối mở")
