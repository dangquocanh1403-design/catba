"""Mở rộng bề ngang đường xe chạy cho đủ HAI CHIỀU (người dùng 2026-12-25: "đường bé quá, tôi muốn đẩy ngang chiều rộng ra
để 1 chỗ cho đường 2 chiều"). Tim đường OSM giữ nguyên; OSM không ghi bề rộng nên số cũ và số mới đều ESTIMATED.
 - Bề rộng muốn có theo cấp đường (TARGET), nhưng không lấn quá sát nhà: giới hạn theo khoảng hở tim đường - tường nhà,
   thấp nhất MIN (vừa hai xe tránh nhau); chỗ vẫn chạm nhà thì fix-buildings.py xén phần nhà lấn.
 - Phố Cát Bà vẽ thành hai way một chiều song song: đã là đường hai chiều, mỗi chiều 7 m (hai làn).
Chạy sau export-godot.mjs, trước bake-roads.mjs: python3 tools/widen-roads.py  (chạy lại nhiều lần vẫn ra cùng kết quả)."""
import json, os
import numpy as np
from shapely.geometry import LineString, Polygon, Point
from shapely.strtree import STRtree

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
TARGET = {"primary": 8.0, "secondary": 8.0, "tertiary": 8.0, "residential": 7.0, "unclassified": 7.0, "living_street": 6.5,
          "primary_link": 7.0, "secondary_link": 7.0, "tertiary_link": 7.0, "service": 6.0}
MIN = {"service": 5.0}
MIN_DEFAULT = 5.6
# Hai phố trục và phố cắt ngang trục Xanh Island: ảnh Esri thấy mặt đá xám rộng 14-18 m kể cả hè.
AXIS = {"way/1487179636": 10.0, "way/1487179635": 10.0, "way/1487179632": 9.0}
# Ngõ sau chợ Cát Bà: ảnh Esri thấy lối hẹp giữa chợ và dãy nhà phía bắc.
AXIS["way/458259684"] = 3.0
path = os.path.join(D, "focus_layers.json")
L = json.load(open(path))
hidden = set(json.load(open(os.path.join(D, "hidden_buildings.json")))["ids"])
houses = [Polygon(b["polygons"][0][0]) for b in L["buildings"] if b["id"] not in hidden and len(b["polygons"][0][0]) > 3]
tree = STRtree(houses)
veh = [r for r in L["roads"] if r["kind"] != "path" and r["highway"] in TARGET and len(r["points"]) > 1]
line = {r["id"]: LineString(r["points"]) for r in veh}
mains = [r for r in veh if r["kind"] == "main"]
stats = {}
for r in veh:
    if r.get("lane"):  # ngõ tổ dân phố 3: bề rộng đọc trên ảnh (tools/tdp3.py)
        continue
    base = r.setdefault("classWidth", float(r["width"]))
    ls = line[r["id"]]
    pts = [ls.interpolate(s) for s in np.arange(0, ls.length + 0.01, 3.0)]
    # Một chiều của đường đôi: phần lớn chiều dài có way trục khác chạy song song cách 6-20 m.
    twin = False
    if r["kind"] == "main" and ls.length > 25:
        near = [sum(6 < line[o["id"]].distance(p) < 20 for p in pts) / len(pts) for o in mains if o is not r]
        twin = max(near, default=0) > 0.6
    r["twoWay"] = not twin
    if twin:
        r["width"] = 7.0  # mỗi chiều: hai làn 3,5 m
        continue
    gap = []
    for p in pts:
        i = tree.query_nearest(p, max_distance=12)
        gap.append(houses[i[0]].distance(p) if len(i) else 12.0)
    room = 2 * (float(np.percentile(gap, 15)) - 0.5)
    lo, hi = MIN.get(r["highway"], MIN_DEFAULT), TARGET[r["highway"]]
    if r.get("north") and r["highway"] == "service":
        lo, hi = 3.4, 5.0  # ngõ trong khu Hà Sen, Cái Bèo: ảnh Esri thấy hẹp, nhà san sát hai bên
    w = max(base, min(hi, max(lo, room)))
    r["width"] = AXIS.get(r["id"].split(":")[0], round(w * 2) / 2)
    r["widthSource"] = "ESTIMATED: hai làn theo cấp đường, giới hạn theo khoảng hở giữa nhà (tools/widen-roads.py)"
    stats.setdefault(r["highway"], []).append((r["width"], round(ls.length)))
json.dump(L, open(path, "w"), ensure_ascii=False)
for k, v in stats.items():
    d = {}
    for w, n in v:
        d[w] = d.get(w, 0) + n
    print(k, {w: d[w] for w in sorted(d)})
print("một chiều của đường đôi, giữ nguyên:", [(r["id"], r["name"]) for r in veh if not r["twoWay"]])
