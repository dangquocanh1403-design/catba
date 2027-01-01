"""Cắt bồn cây của trục Xanh tại mép lối lát đá ven kênh: bó vỉa, bụi, cây không được nằm trên mặt nước, mặt kè (v112).

xanh_axis.py gọi clip() ngay trước khi ghi; chạy riêng thì sửa thẳng data/xanh_axis.json, không gieo lại cây:
    python3 godot/tools/bed_shore.py
"""
import json, os
from shapely.geometry import Point, Polygon

QUAY = 6.05  # m: bề rộng mặt kè (IslandTerrain.QUAY) cộng khe hở
LAKE = 54  # kênh cạnh quảng trường Xanh


def clip(data, lakes):
    canal = Polygon(next(q for q in lakes["lakes"] if q["index"] == LAKE)["ring"]).buffer(0)
    walk = canal.buffer(QUAY)
    beds, lost = [], []
    for b in data["beds"]:
        p = Polygon(b["ring"]).buffer(0)
        if p.intersects(walk):
            lost.append(p.intersection(walk))
            left = p.difference(walk).buffer(-0.4).buffer(0.4).simplify(0.06)
            for g in getattr(left, "geoms", [left]):
                if g.area > 4.0:
                    beds.append({**b, "ring": [[round(x, 2), round(z, 2)] for x, z in list(g.exterior.coords)[:-1]]})
        else:
            beds.append(b)
    data["beds"] = beds
    off = lambda q, room: any(a.distance(Point(q[0], q[1])) < room for a in lost)
    data["shrubs"] = [s for s in data["shrubs"] if not off(s, 0.45)]
    data["trees"] = [s for s in data["trees"] if not off(s, 0.6)]
    data["palms"] = [s for s in data["palms"] if not off(s, 0.5) and canal.distance(Point(s[0], s[1])) > 0.6]
    return data


if __name__ == "__main__":
    D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
    path = os.path.join(D, "xanh_axis.json")
    data = json.load(open(path))
    old = {k: len(data[k]) for k in ("beds", "shrubs", "trees", "palms")}
    clip(data, json.load(open(os.path.join(D, "lakes.json"))))
    json.dump(data, open(path, "w"), ensure_ascii=False)
    print({k: (n, len(data[k])) for k, n in old.items()})
