#!/usr/bin/env python3
"""Cửa hàng quần áo, tiệm tóc và tiệm xăm đổi được diện mạo -> data/style_shops.json

Chạy:  python3 tools/style_shops.py   (numpy, shapely; vài giây; chỉ ghi file của mình, chạy lại lúc nào cũng được sau các bước bake; rồi chạy tools/solids.py).

VERIFIED (Google Maps 12/2026, haiphongreview.com, chỉ xem): Souvenirs CatBa, cửa hàng quần áo, 164b đường 1/4, ghim 20.7266863, 107.0466684;
Minh Thu Salon Hair & Barber Shop, 119 đường 1/4, ghim 20.7273653, 107.0479652; mặt tiền cửa hàng quần áo và đồ trong tiệm tóc theo ảnh khách chụp.
ESTIMATED: căn nào trên ảnh Esri là cửa hàng nào (ghim lệch vài mét), mọi kích thước, khoảng lùi vỉa hè; mặt tiền tiệm tóc (không có ảnh chụp từ ngoài phố).
TRANG TRÍ: tiệm xăm Quốc Tattoo cạnh tiệm tóc (tên do chủ dự án đặt, chỗ và mặt tiền tự chọn), phòng thử đồ, quầy, ma nơ canh, người, giá tiền.

Khung: gốc giữa chân mặt tiền, x sang phải khi đứng ngoài đường nhìn vào, z ra đường (tọa độ game: Đông, Bắc).
"""
import json, os
import numpy as np
from shapely.geometry import LineString, Polygon

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
HOUSE = "overture/e0c78ef5-e215-4c95-baed-d841730af335"  # nhà ống 4,5 m giữa quán My Way và dãy nhà phía bắc
BLOCK = "overture/0f9c9712-4956-4683-86e8-812e98256705"  # khối 455 m² (hai mái khác màu trên ảnh Esri): góc đông bắc là tiệm tóc, kế bên là tiệm xăm, phần còn lại giữ nguyên
SALON_W, SALON_D = 6.4, 11.0
INK_W = 5.0  # tiệm xăm, sâu bằng tiệm tóc


def main():
    layers = json.load(open(os.path.join(D, "focus_layers.json")))
    fix = json.load(open(os.path.join(D, "building_fixes.json")))
    rings = {b["id"]: np.array(fix["rings"].get(b["id"]) or b["polygons"][0][0], float) for b in layers["buildings"]}
    out = {"status": __doc__.split("\n\n")[2], "shops": {}, "replaces": [HOUSE], "trims": {}, "rings": [], "places": []}

    def box(ring):  # bốn góc hình chữ nhật bao
        return np.array(Polygon(ring).minimum_rotated_rectangle.exterior.coords[:4])

    def put(key, name, o, z, w, back, front):
        r = np.array([-z[1], z[0]])
        at = lambda x, d: o + r * x + z * d
        ring = [at(-w / 2, front), at(w / 2, front), at(w / 2, -back), at(-w / 2, -back)]
        out["shops"][key] = {"name": name, "o": np.round(o, 3).tolist(), "z": np.round(z, 5).tolist(), "w": w, "back": back, "front": front}
        out["rings"].append({"id": "dien-mao/" + key, "ring": np.round(ring, 2).tolist()})
        out["places"].append({"id": key, "name": name, "game": np.round(at(0, front - 0.4), 2).tolist(), "look": np.round(at(0, -3), 2).tolist()})
        return Polygon([at(-w / 2, 0), at(w / 2, 0), at(w / 2, -back), at(-w / 2, -back)])

    polys = []
    # cửa hàng quần áo: cạnh ngắn phía tây là mặt tiền
    c = box(rings[HOUSE])
    west = c[np.argsort(c[:, 0])[:2]]
    east = c[np.argsort(c[:, 0])[2:]]
    z = west.mean(0) - east.mean(0)
    z /= np.hypot(*z)
    polys.append(put("cua-hang-quan-ao", "Cửa hàng quần áo Quốc Store", west.mean(0) - z * 1.0, z, 4.36, 12.6, 2.3))
    # tiệm tóc: góc đông bắc khối nhà, mặt tiền nhìn ra đường phía bắc
    c = box(rings[BLOCK])
    ne = c[np.argmax(c[:, 0] * 0.417 + c[:, 1] * 0.909 + c[:, 0] * 0.5)]
    rest = [p for p in c if not np.allclose(p, ne)]
    rest.sort(key=lambda p: np.hypot(*(p - ne)))
    se, nw = rest[0], rest[1]  # cạnh ngắn 20 m đi vào trong, cạnh dài 23 m dọc phố
    u, z = (nw - ne) / np.hypot(*(nw - ne)), (ne - se) / np.hypot(*(ne - se))
    polys.append(put("tiem-toc", "Tiệm cắt tóc Quốc Barber", ne + u * (SALON_W / 2 + 0.05) - z * 1.1, z, SALON_W, SALON_D, 2.6))
    polys.append(put("tiem-xam", "Tiệm xăm Quốc Tattoo", ne + u * (SALON_W + 0.15 + INK_W / 2) - z * 1.1, z, INK_W, SALON_D, 2.6))
    cut = SALON_W + INK_W + 0.25
    out["trims"][BLOCK] = np.round([ne + u * cut, nw, nw + se - ne, se + u * cut], 2).tolist()

    gone = set(fix["hide"]) | set(out["replaces"])
    for i, p in zip(out["shops"], polys):
        near = min((Polygon(out["trims"].get(k, g)).buffer(0).distance(p), k) for k, g in rings.items() if k not in gone)
        road = min((LineString(r["points"]).distance(p) - r["width"] / 2, r["id"]) for r in layers["roads"])
        print("%-17s cách nhà gần nhất %.2f m (%s), cách mép đường %.2f m (%s)" % (i, *near, *road))
        assert near[0] > 0.02 and road[0] > 1.5, i
    json.dump(out, open(os.path.join(D, "style_shops.json"), "w"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
