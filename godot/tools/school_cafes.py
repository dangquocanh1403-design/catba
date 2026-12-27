#!/usr/bin/env python3
"""Các quán nước quanh ba trường ở Hà Sen -> data/school_cafes.json

Chạy:  python3 tools/school_cafes.py   (numpy, shapely; vài giây; không sửa file nào khác, chạy lại lúc nào cũng được sau các bước bake).

VERIFIED: tên, số nhà và ghim Google Maps của Mixue (128 Hà Sen), Long Coffee (196), Ăn Vặt Cát Bà (156); số 73, 75 trên biển số nhà trong ảnh của Trà sữa Kati Vân.
ESTIMATED: nhà nào trên ảnh Esri là quán nào (ghim lệch vài mét); riêng ghim Kati Vân nằm giữa khối nhà cạnh trường THPT nên vị trí lấy theo dãy số lẻ và ảnh mặt tiền;
bề ngang, chiều sâu, chiều cao, khoảng lùi (đường trong game rộng hơn vết xe ngoài thật nên mặt tiền lùi vào để có vỉa hè).
TRANG TRÍ, không có thật: hai quán vỉa hè "tra-da" (cạnh cổng THCS) và "nuoc-mia" (đối diện cổng Tiểu học).

Khung mỗi quán: gốc giữa chân mặt tiền, x sang phải khi đứng ngoài đường nhìn vào, z ra đường (tọa độ game: Đông, Bắc).
"""
import json, os
import numpy as np
from shapely.geometry import LineString, Point, Polygon

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
ROAD = "way/896375789:0"  # Phố Hà Sen
# id, tên, điểm gần mặt tiền (đo trên Esri z18), bên đường (+1 đông bắc, -1 tây nam), mặt tiền cách tim đường, rộng, sâu, mã nhà thay thế
SHOPS = [
    ("mixue", "Mixue Cát Bà (128 Hà Sen)", (-283.8, 696.1), 1, 6.2, 6.4, 11.6, ["4400ed38"]),
    ("kati", "Trà sữa Kati Vân (73 Hà Sen)", (-259.0, 651.1), -1, 9.2, 10.8, 8.0, ["91a383a0"]),
    ("anvat", "Ăn Vặt Cát Bà (156 Hà Sen)", (-334.0, 759.7), 1, 5.9, 6.4, 8.5, ["cce75653"]),
    ("long", "Long Coffee (196 Hà Sen)", (-433.0, 903.0), 1, 7.0, 6.6, 8.0, ["d2bd37b9", "ea376dfc"]),
]
# quán vỉa hè: gốc giữa mép sau, hướng ra đường, rộng, sâu
STALLS = [
    ("tra-da", "Quán trà đá cạnh cổng THCS", (-391.58, 824.79), (0.834, 0.551), 5.2, 2.6),
    ("nuoc-mia", "Quán nước mía cổng Tiểu học", (-425.65, 706.68), (-0.574, -0.819), 4.8, 2.4),
]


def main():
    layers = json.load(open(os.path.join(D, "focus_layers.json")))
    road = next(r for r in layers["roads"] if r["id"] == ROAD)
    line = LineString(road["points"])
    half = road["width"] / 2
    ids = [b["id"] for b in layers["buildings"]]
    out = {"status": __doc__.split("\n\n")[2], "shops": {}, "replaces": [], "rings": [], "places": []}

    def put(key, name, o, z, w, back, front, spot):
        r = np.array([-z[1], z[0]])
        at = lambda x, d: (o + r * x + z * d)
        ring = [at(-w / 2, front), at(w / 2, front), at(w / 2, -back), at(-w / 2, -back)]
        out["shops"][key] = {"name": name, "o": np.round(o, 3).tolist(), "z": np.round(z, 5).tolist(), "w": w, "back": back, "front": round(front, 2)}
        out["rings"].append({"id": "quannuoc/" + key, "ring": np.round(ring, 2).tolist()})
        out["places"].append({"id": "quan-" + key, "name": name, "game": np.round(at(0, spot), 2).tolist(), "look": np.round(at(0, -3), 2).tolist()})
        return Polygon(ring)

    polys = []
    for key, name, p, side, off, w, dep, rep in SHOPS:
        s = line.project(Point(p))
        a, b = line.interpolate(s - 3), line.interpolate(s + 3)
        d = np.array([b.x - a.x, b.y - a.y]) / np.hypot(b.x - a.x, b.y - a.y)
        n = np.array([d[1], -d[0]]) * side
        c = line.interpolate(s)
        polys.append(put(key, name, np.array([c.x, c.y]) + n * off, -n, w, dep, off - half - 0.35, off - half - 0.8))
        full = [i for i in ids if any(i.startswith("overture/" + k) for k in rep)]
        assert len(full) == len(rep), (key, full)
        out["replaces"] += full
    for key, name, o, z, w, dep in STALLS:
        z = np.array(z) / np.hypot(*z)
        polys.append(put(key, name, np.array(o), z, w, 0.0, dep, dep + 0.2))

    # không quán nào chạm nhà còn lại
    mark, civic = (json.load(open(os.path.join(D, f))) for f in ("landmarks.json", "civic.json"))
    fix = json.load(open(os.path.join(D, "building_fixes.json")))
    gone = set(fix["hide"]) | set(mark["replaces"]) | set(civic["replaces"]) | set(out["replaces"]) | set(json.load(open(os.path.join(D, "petrol.json")))["replaces"])
    others = {b["id"]: Polygon(fix["rings"].get(b["id"]) or b["polygons"][0][0]).buffer(0) for b in layers["buildings"] if b["id"] not in gone}
    others.update({k["id"]: Polygon(k["ring"]).buffer(0) for k in mark["rings"] + mark["sites"] + mark["clear"]})
    for (key, _), p in zip(out["shops"].items(), polys):
        near = min((g.distance(p), i) for i, g in others.items())
        print("%-9s cách nhà gần nhất %.2f m (%s), cách tim Phố Hà Sen %.1f m" % (key, near[0], near[1], line.distance(p)))
        assert near[0] > 0.05, key
    json.dump(out, open(os.path.join(D, "school_cafes.json"), "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
