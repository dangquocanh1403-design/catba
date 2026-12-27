"""Nối khu phố phía Bắc thị trấn (Hà Sen, đoạn cuối phố Cát Bà, Cái Bèo) vào khu chi tiết: trước đây data/focus_layers.json chỉ lấy tới
z = 297 m nên chỗ ba trường học chỉ là rừng. Chỉ CHÉP nhà và đường thật từ public/data/runtime-map (OSM + Overture), giữ
nguyên tọa độ, mã và nhãn nguồn; không thêm hay dời đối tượng nào.
Chạy từ thư mục gốc dự án sau export-godot.mjs, trước fetch-sentinel.py / widen-roads.py: python3 godot/tools/extend-town.py
(chạy lại nhiều lần vẫn ra cùng kết quả)."""
import json, os

here = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(here, "..", "data")
R = os.path.join(here, "..", "..", "public", "data", "runtime-map")
BOX = {"west": -727, "east": 1133, "south": 297, "north": 1000}  # trong mảnh mặt đất 5 m (tới z = 1046)
# Khu đất mới lấn biển phía Tây đường Tùng Thu là dự án khác, chưa dựng: bỏ phần nằm phía Tây đường nối các điểm này.
WEST_LINE = [(-900, 640), (-880, 690), (-800, 770), (-660, 838), (-600, 930), (-530, 1010), (-520, 1100)]
# Lối nội bộ trong sân ba trường: sân trường được dựng riêng (scripts/landmarks.gd) nên không vẽ thành lòng đường nhựa.
IN_YARD = {"way/957806105"}


def west_x(z):
    for (x0, z0), (x1, z1) in zip(WEST_LINE, WEST_LINE[1:]):
        if z0 <= z <= z1:
            return x0 + (x1 - x0) * (z - z0) / (z1 - z0)
    return -1e9


def inside(p, pad=0):
    x, z = p
    return BOX["west"] - pad <= x <= BOX["east"] + pad and BOX["south"] - 1 <= z <= BOX["north"] + pad and x > west_x(z)


r2 = lambda pts: [[round(x, 2), round(z, 2)] for x, z in pts]
path = os.path.join(D, "focus_layers.json")
L = json.load(open(path))
L["buildings"] = [b for b in L["buildings"] if not b.get("north")]
L["roads"] = [r for r in L["roads"] if not r.get("north")]
have_b, have_r = {b["id"] for b in L["buildings"]}, {r["id"] for r in L["roads"]}
KEEP = ["id", "name", "category", "buildingType", "tourism", "amenity", "levels", "heightMeters", "roofType", "roofMaterial", "facadeColor", "geometryStatus", "heightStatus"]
nb = nr = 0
for b in json.load(open(os.path.join(R, "buildings.json")))["buildings"]:
    if b["id"] in have_b or not inside(b["center"]):
        continue
    g = b["geometry"]
    polys = [g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]
    L["buildings"].append({**{k: b.get(k) for k in KEEP}, "sources": b["sourceDatasets"], "polygons": [[r2(q) for q in p] for p in polys], "north": True})
    nb += 1
for r in json.load(open(os.path.join(R, "roads.json")))["roads"]:
    if r["id"] in have_r or r["id"].split(":")[0] in IN_YARD or r["highway"] == "construction":
        continue
    n = sum(inside(p) for p in r["points"])
    if n == 0 or n < len(r["points"]) * 0.5:
        continue
    L["roads"].append({"id": r["id"], "name": r["name"], "highway": r["highway"], "surface": r["surface"], "width": r["widthMeters"],
                       "widthSource": r["widthSource"], "sidewalks": r["sidewalks"], "kind": r["kind"], "points": r2(r["points"]), "north": True})
    nr += 1
L["northBox"] = BOX
json.dump(L, open(path, "w"), ensure_ascii=False)
print(f"Khu phía Bắc: thêm {nb} nhà, {nr} đường; tổng {len(L['buildings'])} nhà, {len(L['roads'])} đường")
