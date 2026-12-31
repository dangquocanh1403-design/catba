#!/usr/bin/env python3
"""Phòng gym Quốc Fitness -> data/gym.json

Chạy:  python3 tools/gym.py   (numpy, shapely; chỉ ghi file của mình; rồi chạy tools/solids.py).

TRANG TRÍ: chủ dự án đặt tên và đồng ý cửa hàng không cần đúng vị trí thật. Thay một căn nhà sâu 24 m sát Phố Cát Bà (hình bao Google Open Buildings).
Khung: gốc giữa chân mặt tiền, x sang phải khi đứng ngoài đường nhìn vào, z ra đường (tọa độ game: Đông, Bắc).
"""
import json, os
import numpy as np
from shapely.geometry import LineString, Polygon

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
HOUSE = "overture/db278705-d5de-4504-96e9-1671b7951912"
W, BACK, FRONT = 10.6, 23.4, 3.0


def main():
    layers = json.load(open(os.path.join(D, "focus_layers.json")))
    fix = json.load(open(os.path.join(D, "building_fixes.json")))
    rings = {b["id"]: np.array(fix["rings"].get(b["id"]) or b["polygons"][0][0], float) for b in layers["buildings"]}
    c = np.array(Polygon(rings[HOUSE]).minimum_rotated_rectangle.exterior.coords[:4])
    c = c[np.argsort(c[:, 0])]
    front, rear = c[:2].mean(0), c[2:].mean(0)
    z = (front - rear) / np.hypot(*(front - rear))
    r = np.array([-z[1], z[0]])
    o = front - z * 0.3
    at = lambda x, d: o + r * x + z * d
    ring = [at(-W / 2, FRONT), at(W / 2, FRONT), at(W / 2, -BACK), at(-W / 2, -BACK)]
    body = Polygon([at(-W / 2, 0), at(W / 2, 0), at(W / 2, -BACK), at(-W / 2, -BACK)])
    gone = set(fix["hide"]) | {HOUSE}
    near = min((Polygon(g).buffer(0).distance(body), k) for k, g in rings.items() if k not in gone)
    road = min((LineString(q["points"]).distance(body) - q["width"] / 2, q["id"]) for q in layers["roads"])
    print("cách nhà gần nhất %.2f m (%s), cách mép đường %.2f m" % (*near, road[0]))
    assert near[0] > 0.02 and road[0] > 1.5
    R = lambda p: np.round(p, 2).tolist()
    json.dump({"status": __doc__.split("\n\n")[2], "shops": {"quoc-fitness": {"name": "Phòng gym Quốc Fitness", "o": np.round(o, 3).tolist(), "z": np.round(z, 5).tolist(), "w": W, "back": BACK, "front": FRONT}},
               "replaces": [HOUSE], "rings": [{"id": "gym/quoc-fitness", "ring": [R(p) for p in ring]}],
               "places": [{"id": "quoc-fitness", "name": "Phòng gym Quốc Fitness", "game": R(at(0, FRONT - 0.5)), "look": R(at(0, -3))}]},
              open(os.path.join(D, "gym.json"), "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
