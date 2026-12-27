"""Khu thể thao Cát Bà: Sân vận động Cát Bà (sân cỏ), Trung tâm Văn hóa - Thông tin và Thể thao, sân bóng mini, sân cầu lông,
sân có mái, sân tennis, sân pickleball. Mặt bằng cho scripts/stadium.gd và các công cụ san nền, sửa nhà.
(Người dùng 2026-12-25: "thêm cả sân vận thể thao cát bà, lấy hình ảnh từ nhiều nguồn chính xác".)

Nguồn mặt bằng (ảnh chỉ để đo và so sánh, không đưa vào game):
 - Esri World Imagery z18: sân cỏ, nhà thi đấu, sân tennis, ba sân pickleball, lối xe. Google Maps ghim "Sân vận động Cát Bà"
   (P2MX+87C) đúng giữa bãi cỏ này: hai nguồn khớp nhau.
 - Ảnh flycam 09/2025 trên trang Google Maps của trung tâm: sân bóng mini, sân cầu lông, sân có mái, ô cỏ, cổng, bậc cổng.
   Tỉ lệ 8,02 điểm ảnh/m lấy từ sân cầu lông 13,4 x 6,1 m, khớp Esri. Nhà cao 19,8 m bị nghiêng trên cả hai ảnh; vị trí chân nhà
   suy từ bậc thềm và ô cỏ (vật nằm sát đất), sai số khoảng 2 m.
 - Báo An ninh Hải Phòng 14/05/2019 (anhp.vn, khánh thành): cao 19,8 m, 3 tầng, trên 2.000 m2, khán đài 800 ghế, một sân bóng mini,
   một sân bóng chuyền ngoài trời.
 - Mặt đứng, bên trong: ảnh người dân đăng trên Google Maps 2019-2025. Tên trên tường theo ảnh mới nhất (đặc khu Cát Hải).
ESTIMATED: mọi cao độ, bề dày, vị trí sân khấu trong nhà (đặt ở đầu phía bắc), khung thành và vạch của bãi cỏ lớn (ảnh vệ tinh
không thấy rõ). TRANG TRÍ: người, xe, cờ, dù.
Chạy: python3 tools/stadium.py (sau landmarks.py và tdp3.py) -> data/stadium.json, thêm phần "svd" vào data/landmarks.json"""
import json, os
import numpy as np
from shapely.geometry import Polygon, LineString

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
R = lambda p: [round(float(p[0]), 2), round(float(p[1]), 2)]


class Frame:
    def __init__(self, o, u, n):
        self.o, self.u, self.n = np.array(o, float), np.array(u, float) / np.hypot(*u), np.array(n, float) / np.hypot(*n)

    def __call__(self, s, t):
        return R(self.o + self.u * s + self.n * t)

    def rect(self, s0, s1, t0, t1):
        return [self(s0, t0), self(s1, t0), self(s1, t1), self(s0, t1)]

    def data(self):
        return {"o": R(self.o), "u": [round(float(v), 5) for v in self.u], "n": [round(float(v), 5) for v in self.n]}


# Trục trung tâm: s dọc mặt trước nhà thi đấu (sang đông), t từ mặt trước ra Phố Hà Sen.
C = Frame((29.74, 550.62), (0.970, -0.243), (-0.243, -0.970))
# Trục dải tennis: s dọc sân về phía nam, t sang tây.
T = Frame((0.6, 641.0), (-0.169, -0.986), (-0.986, 0.169))
YARD, FIELD, COURTS = 27.0, 25.2, 25.9   # cao độ ESTIMATED (DEM 30 m: 22-27 m, lẫn sườn núi và mái nhà)

field = [[14.5, 663.5], [97.0, 664.0], [100.5, 655.0], [99.5, 624.5], [60.0, 624.0], [12.5, 624.5], [11.0, 640.0]]
yard = [C(-26.5, -1.5), C(-21.2, -1.5), C(-21.2, -53.0), C(21.2, -53.0), C(21.2, -27.4), C(46.0, -27.4), C(46.0, 50.0), C(24.0, 52.2), C(-26.5, 52.2)]
courts = [T(-0.6, 0.8), T(73.0, 0.8), T(73.0, 18.6), T(35.0, 20.6), T(-0.6, 20.6)]
club = Frame((-26.4, 646.8), (0.12, -0.993), (-0.993, -0.12))   # nhà mái ngói cam cạnh sân tennis (Esri): 28,6 x 12,6 m
out = {"status": __doc__.split("Nguồn mặt bằng")[1].strip(), "c": C.data(), "t": T.data(), "club": {**club.data(), "size": [28.6, 12.6]},
       "yard": yard, "field": field, "courts": courts, "level": YARD, "field_level": FIELD, "court_level": COURTS}

rings = [{"id": "svd/nha-thi-dau", "ring": C.rect(-22.0, 22.0, -52.4, 7.0)}, {"id": "svd/san", "ring": yard},
         {"id": "svd/tennis", "ring": courts}, {"id": "svd/clb", "ring": club.rect(0, 28.6, 0, 12.6)}]
sites = [{"id": "svd", "level": YARD, "cap": [0.05, 14], "ring": yard}, {"id": "svd-co", "level": FIELD, "cap": [0.08, 9], "ring": field},
         {"id": "svd-tennis", "level": COURTS, "cap": [0.35, 4], "ring": courts}]

L = json.load(open(os.path.join(D, "focus_layers.json")))
LM = json.load(open(os.path.join(D, "landmarks.json")))
ids = [b["id"] for b in L["buildings"]]
# Bốn khối dữ liệu máy học bị thay: nhà thi đấu, sân có mái, hai khối vẽ nhầm giữa sân trống và chỗ cổng; nhà câu lạc bộ vẽ lại.
replaces = [next(k for k in ids if k.startswith("overture/" + q)) for q in ("112c194c", "1165bc48", "d63e90ce", "85a03135", "c71b3408", "ce3d6104")]

# Cây [x, z, loại lá, bán kính tán, cao, xoay, cao độ hoặc null = mặt đất]: tán lớn thấy trên Esri.
trees = []
def tree(x, z, k, r, h, y=None):
    trees.append([round(x, 1), round(z, 1), k, r, h, round(x * 1.7 % 6.28, 2), y])
for x, z, r in [(15.5, 655, 4.6), (11.0, 646, 4.4), (15.5, 640.5, 3.8), (103.5, 669, 5.6), (106.5, 645, 5.4), (112, 640, 5.0), (117.5, 636, 4.8), (106, 632, 4.2)]:
    tree(x, z, 0, r, 9.5 + r * 0.3)
for i, x in enumerate(np.arange(21, 78, 8.2)):   # hàng cây mép nam bãi cỏ
    tree(x, 621.6 + (i % 2) * 0.7, [0, 3, 0][i % 3], 3.7 + 0.3 * (i % 3), 8.4 + 0.5 * (i % 2))
for i, t in enumerate((-50, -43, -36, -29, -22, -15, -8)):   # rặng cây giữa lối xe và tường tây nhà thi đấu
    p = C(-26.6 - 0.8 * (i % 2), t)
    tree(p[0], p[1], [0, 0, 3][i % 3], 3.2 + 0.3 * (i % 3), 8.8 + 0.5 * (i % 2))
p = C(39.0, 55.6); tree(p[0], p[1], 0, 5.6, 11.0)   # cây to đầu sân bóng mini, sát vỉa hè
out["big_trees"] = trees
# Hàng cau vua dọc lối xe phía tây (ảnh lễ chào cờ).
out["palms"] = [C(-24.4, t) for t in (1.5, 7.5, 13.5)] + [T(q, -1.2) for q in (22, 30, 38, 46, 54)]
out["places"] = [{"id": "san-van-dong", "name": "Sân vận động và nhà thi đấu Cát Bà", "game": C(-0.4, 48.0), "look": C(0, 0)}]

yp = Polygon(yard)
assert yp.is_valid and Polygon(field).is_valid and Polygon(courts).is_valid
for r in L["roads"]:
    if len(r["points"]) > 1 and r["id"] != "way/494169385:0":
        for s in sites:
            a = LineString(r["points"]).buffer(float(r.get("width") or 3) / 2).intersection(Polygon(s["ring"])).area
            if a > 0.5:
                print("  đường chạm", s["id"], r["id"], r.get("width"), round(a, 1))
gone = set(replaces) | set(LM["replaces"])
for b in L["buildings"]:
    g = Polygon(b["polygons"][0][0]).buffer(0)
    for r in rings:
        a = g.intersection(Polygon(r["ring"])).area
        if b["id"] not in gone and a > 1:
            print("  nhà chạm", r["id"], b["id"][:20], round(a / g.area, 2), "của", round(g.area))

for k, new in (("rings", rings), ("sites", sites), ("places", out["places"])):
    LM[k] = [e for e in LM[k] if not e["id"].startswith(("svd", "san-van-dong"))] + new
LM["replaces"] = [i for i in LM["replaces"] if i not in replaces] + replaces
LM["clear"] = [e for e in LM["clear"] if not e["id"].startswith("svd")] + [{"id": "svd/cong", "ring": C.rect(-13.5, 13.5, 51.0, 57.0)}]
# Phố Hà Sen trước cổng: DEM 30 m lẫn mái nhà nên cao hơn sân 5 m, ảnh chụp ở cổng cho thấy chỉ hơn khoảng 1,3 m (ESTIMATED).
LM["pins"] = [["way/896375789:0", *C.__call__(s, 60.5), y, 40] for s, y in ((-58, 27.6), (-38, 27.85), (-20, 28.1), (0, 28.4), (20, 28.95), (40, 30.0))]
LM["palms"] = [q for q in LM["palms"] if q not in out["palms"]] + out["palms"]
json.dump(LM, open(os.path.join(D, "landmarks.json"), "w"), ensure_ascii=False)
json.dump(out, open(os.path.join(D, "stadium.json"), "w"), ensure_ascii=False)
print("stadium.json:", len(trees), "cây;", "nhà thay", len(replaces))
