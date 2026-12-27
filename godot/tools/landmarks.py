"""Chợ Cát Bà và ba trường ở Hà Sen: mặt bằng cho scripts/landmarks.gd, fix-buildings.py, grade-ground.py, bake-infill.mjs.
(Người dùng 2026-12-25: "bị thiếu mất chợ cát bà rồi, sau đó hãy cập nhật thêm trường cấp tiểu học nguyễn văn trỗi, trường
trung học cơ sở thị trấn cát bà và trường trung học phổ thông cát bà".)

Nguồn:
 - Chợ: OSM và Overture không có nhà chợ; mặt bằng đo trên ảnh Esri z18 (mái tôn đỏ), đường vào chợ way/458259702 (OSM).
   Hình dáng: ảnh cổng chợ trên các trang du lịch (chỉ xem, không đưa ảnh vào game).
 - THPT Cát Bà: way/1573793826 (OSM), 3 tầng (bài báo về trường: ba tòa nhà ba tầng), ảnh sân trường.
   v29: ảnh chụp từ trên cao của người dùng (2026-12-25). Giải ngược vị trí máy ảnh theo góc mái trên Esri để đo bề dày
   từng dãy, bước cột, gian giữa, sân khấu, chỗ đứng của cây (sai số khoảng 1 m).
 - THCS Cát Bà: way/636702287, 636702280, 636702279 (OSM); ảnh sân chính và ảnh cổng (biển năm học 2026-2027) của người
   dùng. Nhà thể chất (khối mái đỏ) và sân sau: mặt bằng, màu mái đo trên Esri; không tìm được ảnh nào nên mặt đứng, bên
   trong, vạch sân bóng, trụ bóng rổ đều ESTIMATED.
 - TH Nguyễn Văn Trỗi: way/636702274 (OSM). v29: ảnh flycam 11/2022 do người dùng gửi, đo bằng cách trên (bậc giữa, cổng,
   bồn cây, bể bơi, chênh cao hai sân). Màu mái, hai cây cổ thụ, mái sân khấu theo ảnh này; Esri mới hơn cho thấy mái xanh
   và không còn cây lớn, người dùng chọn ảnh nên giữ theo ảnh.
Mọi cao độ, chiều cao tầng, bề dày, vị trí cổng/cây/đồ vật: ESTIMATED. Hàng hóa, người, xe: TRANG TRÍ.
Chạy: python3 tools/landmarks.py  (trước bake-roads.mjs) -> data/landmarks.json"""
import json, math, os
import numpy as np
from shapely.geometry import Polygon, LineString, Point

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
R = lambda p: [round(float(p[0]), 2), round(float(p[1]), 2)]
V = lambda *p: np.array(p, float)


class Frame:
    """Hệ trục riêng: gốc o, s dọc u, t dọc n (tọa độ game)."""
    def __init__(self, o, u, n=None):
        self.o, self.u = V(*o), V(*u) / np.hypot(*u)
        self.n = V(-self.u[1], self.u[0]) if n is None else V(*n) / np.hypot(*n)

    def __call__(self, s, t):
        return R(self.o + self.u * s + self.n * t)

    def rect(self, s0, s1, t0, t1):
        return [self(s0, t0), self(s1, t0), self(s1, t1), self(s0, t1)]

    def data(self):
        return {"o": R(self.o), "u": [round(float(v), 5) for v in self.u], "n": [round(float(v), 5) for v in self.n]}


def block(id, a, b, depth, floors, toward, **kw):
    """Dãy lớp học: mép trước (hành lang) a-b, thân nhà lùi `depth` m về phía sau; `toward` = một điểm phía sân."""
    a, b = V(*a), V(*b)
    u = (b - a) / np.hypot(*(b - a))
    n = V(-u[1], u[0])
    if (V(*toward) - a) @ n < 0:
        n = -n
    f = Frame(a, u, n)
    L = float(np.hypot(*(b - a)))
    return {"id": id, "a": R(a), "b": R(b), "n": [round(float(v), 5) for v in n], "depth": depth, "floors": floors,
            "ring": f.rect(0, L, -depth, 0), **kw}


out = {"status": "Mặt bằng OSM + Esri; chiều cao, chi tiết ESTIMATED; hàng hóa, người, cây TRANG TRÍ (xem tools/landmarks.py)"}
sites, rings, trees, replaces = [], [], [], []

# ---------- Chợ Cát Bà ----------
U = math.radians(26.1)  # trục vuông góc đường nội bộ way/458259703 trước chợ
C = Frame((-58, 16), (math.cos(U), math.sin(U)))
cho = C.data()
cho.update({
    "level": 5.65,
    "hall": [-7.9, 18.7, -25.6, 22.4],     # nhà chính mái cao (s0, s1, t0, t1)
    "west": [-16.4, -7.9, -15.0, 27.0],    # dãy mái thấp phía tây
    "porch": [-21.2, -7.9, 4.2, 11.0],     # mái cổng, đúng trục đường vào chợ
    "north": [-7.9, 12.6, 22.4, 27.2],     # mái nối phía bắc
    "house": [[-20.0, 12.6, 27.8, 38.4], [-20.0, -10.2, 38.4, 46.4]],  # nhà hai tầng mái ngói chữ L
})
out["cho"] = cho
rings += [{"id": "cho/hall", "ring": C.rect(-7.9, 18.7, -25.6, 22.4)}, {"id": "cho/west", "ring": C.rect(-16.4, -7.9, -15.0, 27.0)},
          {"id": "cho/porch", "ring": C.rect(-21.2, -16.4, 4.2, 11.0)}, {"id": "cho/north", "ring": C.rect(-7.9, 12.6, 22.4, 27.2)},
          {"id": "cho/house", "ring": C.rect(-20.0, 12.6, 27.8, 38.4)}, {"id": "cho/house2", "ring": C.rect(-20.0, -10.2, 38.4, 46.4)}]
sites.append({"id": "cho", "level": 5.65, "cap": [0.045, 40], "ring": C.rect(-21.8, 22.8, -28.5, 47.5)})
trees += [[*C(-19.6, -2.6), 0.95, 0.4], [*C(-19.4, -9.6), 0.75, 2.0]]  # cây phượng bên phải cổng (ảnh, Esri)

# ---------- THPT Cát Bà ----------
P0, P1, P2, P3 = V(-304, 695.9), V(-344, 646.2), V(-390.3, 683.1), V(-352.5, 730)
P4, P5, P6, P7 = V(-345, 724), V(-373.8, 688.3), V(-345.6, 665.9), V(-314.7, 704.4)
yard = V(-343, 695)
e = (P2 - P1) / np.hypot(*(P2 - P1))
w = (P0 - P1) / np.hypot(*(P0 - P1))
LV = 16.4   # v29: ảnh cổng cho thấy tường đá chắn đất ~1,7 m và đường dốc từ Phố Hà Sen (14,65 m) lên sân
# Dãy sau (B): hết chiều ngang; hai cánh bắt đầu từ mặt trước dãy sau.
back0, back1 = P1 + e * 1.5 + w * 13.4, P2 + w * 13.4
bf = back0 - w * 1.5               # mặt trước dãy B (Esri: diềm mái lùi 1,5 m so với đường nối hai cánh)
BL = 48.4                          # dãy B dài 48,4 m; phần còn lại là khối nối hai tầng mái bằng (ảnh, Esri: mái trắng)
nA, nC = V(-e[0], -e[1]) * -1, V(-e[0], -e[1])
pt = {"level": LV, "blocks": [
    block("pt/B", bf, bf + e * BL, 11.9, 3, yard, style="pt", mark="B", pediment=True, roof="#a4532f"),
    block("pt/A", P6 - w * 1.6 - nA * 1.5, P7 - nA * 1.5, 10.2, 3, yard, style="pt", mark="A"),
    block("pt/C", P5 + w * 0.2 - nC * 0.6, P4 - nC * 0.6, 9.2, 3, yard, style="pt", mark="C"),
    block("pt/L", bf + e * (BL + 0.05), bf + e * 57.6, 11.0, 2, yard, style="pt", flat="#cfcac0", link=True),
]}
def opened(back, wa, wb, g):
    a = V(*back["a"]); u = (V(*back["b"]) - a) / np.hypot(*(V(*back["b"]) - a))
    s = sorted([(V(*wa["a"]) - a) @ u, (V(*wb["a"]) - a) @ u])
    back["open"] = [round(float(s[0]), 2), round(float(s[1]), 2)]


# Cột hành lang dãy B (ảnh): gian giữa nhô ba khoang 3,2 / 4,8 / 3,2 m, hai bên khoang 3,2 m.
PM = 26.6
opened(pt["blocks"][0], pt["blocks"][1], pt["blocks"][2], 3.0)
s_a = pt["blocks"][0]["open"][0]   # mép sân của dãy A trên trục dãy B
cols = [round(PM + k, 2) for k in (-15.2, -12.0, -8.8, -5.6, -2.4, 2.4, 5.6, 8.8, 12.0, 15.2, 18.4, 21.5)]
pt["blocks"][0].update({"mid": PM, "open": [round(s_a - 2.4, 2), cols[-1]], "cols": [round(s_a - 2.4, 2), round(s_a, 2)] + [c for c in cols if c > s_a + 1.2]})
out["pt"] = pt

# ---------- THCS thị trấn Cát Bà ----------
# Sân thấp hơn v28 1,6 m: ảnh cổng (2026-12-25) có 8 bậc x 16,5 cm từ lối vào Phố Hà Sen (12,7 m) lên mặt sân.
LC = 14.0
cs_yard = V(-420, 782)
# v29: ảnh sân chính do người dùng gửi (2026-12-25, ống kính rất rộng). Giải ngược máy ảnh theo mép ba dãy nhà trên Esri
# (sai số 2 điểm ảnh): tầng cao 3,8 m, bước cột dãy A 3,03 m (gian giữa 4,65), dãy B 2,05 m, dãy C 2,07 m. Cả B và C đều mở
# hành lang vào sân chính (v28 đặt B quay ngược). Trục As: s dọc mặt trước dãy A, t ra sân.
As = Frame((-467.2, 787.4), (36.4, -47.5), (47.5, 36.4))
bn = As.u * -1
cs = {"level": LC, **As.data(), "blocks": [
    block("cs/A", (-467.2, 787.4), (-430.8, 739.9), 9.8, 3, cs_yard, style="cs", mark="A", roof="#e9e6dc"),
    block("cs/B", (-428.26, 746.1), (-400.96, 767.6), 9.8, 2, cs_yard, style="cs", mark="B", roof="#b9c7a4"),
    block("cs/C", (-459.7, 788.4), (-433.8, 809.3), 10.2, 2, cs_yard, style="cs", mark="C", roof="#3f55a6"),
    block("cs/D", (-416.9, 737.5), (-394.5, 709.5), 16.4, 2, (-385, 735), style="cs", mark="D", gym=True, roof="#a9584a"),
]}
MA = 29.9
half = [2.32 + 3.03 * k for k in range(10)]
cs["blocks"][0]["cols"] = [round(MA - q, 2) for q in reversed(half)] + [round(MA + q, 2) for q in half]
cs["blocks"][0]["mid"] = MA
cs["link"] = [-6.6, 0.0, 2.4]          # cầu nối hai tầng từ dãy C sang dãy A, mái thấp hơn (ảnh; Esri: dải mái hẹp)
out["cs"] = cs
shed = Frame((-388, 770), (18.8, -21.2))
cs["shed"] = {**shed.data(), "size": [28.3, 5.6]}
rings.append({"id": "cs/shed", "ring": shed.rect(0, 28.3, 0, 5.6)})

# ---------- Tiểu học Nguyễn Văn Trỗi ----------
Q7, Q6 = V(-494, 641.9), V(-447.9, 610.2)
N = Frame(Q7, Q6 - Q7, V(-461, 689.4) - Q7)
nv = N.data()
LN, LU = 16.9, 19.2  # bậc giữa cao 2,3 m (ảnh: 16 bậc)
nv.update({
    "level": LU, "low": LN,
    "blocks": [
        block("nv/B", N(0, 10.2), N(55.95, 10.2), 10.2, 2, N(28, 30), style="nv", roof="#8c3c4a"),
        block("nv/A", N(10.4, 10.3), N(10.4, 57.8), 10.4, 2, N(28, 30), style="nv", roof="#8c3c4a"),
        block("nv/C", N(46.0, 10.3), N(46.0, 57.8), 9.9, 2, N(28, 30), style="nv", roof="#8c3c4a"),
        block("nv/D", N(50.2, 74.6), N(67.6, 74.6), 9.6, 2, N(58, 90), style="nv", roof="#7f938b", low=True),
    ],
    "yard": [0.0, 55.95, 48.0, 58.6],      # phần sân trên lát thêm, che dốc đất xuống sân dưới
    "stairs": [25.6, 30.6],                # bậc giữa sân, dốc xe lăn 1,2 m ở giữa (ảnh)
    "pool": [8.8, 22.4, 64.8, 77.4],
    "deck": [4.6, 24.4, 61.2, 80.6],
    "gate": [28.75, 82.0],
    "guard": [40.8, 79.6],
    "annex": [0.7, 4.3, 61.6, 80.4],       # nhà phụ mái bằng cạnh bể bơi (ảnh)
    "canopy": [19.2, 32.8, 13.6, 23.4],
    "front": [24.4, 60.0, 82.6],
})
opened(nv["blocks"][0], nv["blocks"][1], nv["blocks"][2], 2.4)
out["nv"] = nv
replaces += ["overture/" + i for i in (
    "a079ad67-c602-4268-99a5-648ee1186997", "a519e9f2-8818-4e25-af3c-cff8499c7bfd",
    "a9c44415-f6e9-46c8-9ad9-2222875871f7", "8fad2b99-2fbd-47e5-a825-0fb203218284", "d5548334-0373-4b1c-ac8d-1894486475e5",
    "9dcf97e1-1302-4d16-abe8-f4d0fd0a9666", "eac02f71-1ca5-4005-b612-41e015edc848", "0ff8d6dc-67de-4bcf-b05f-b32b0bbe0f2e",
    "693ae8be-b0d7-4644-b176-e87894df9e94", "c2c6c196-c5b1-4159-9535-1e9e3d6a9063", "4a2339df-2fb5-409c-8dc6-482cc4cbaff9",
    "4bd7cc4c-fe97-4738-bb46-49bec905f806")] + ["way/1573793826", "way/636702287", "way/636702280", "way/636702279", "way/636702274"]

L = json.load(open(os.path.join(D, "focus_layers.json")))
ids = {b["id"]: b for b in L["buildings"]}
short = lambda q: next(k for k in ids if k.startswith("overture/" + q))
replaces += [short("34d4fca1")]

# ---------- Sân, hàng rào, cổng ----------
road = {r["id"].split(":")[0]: r for r in L["roads"]}
hasen = max((LineString(r["points"]) for r in L["roads"] if r["kind"] != "path" and len(r["points"]) > 1 and r["highway"] in ("secondary", "tertiary", "residential", "unclassified", "primary")),
            key=lambda l: -l.distance(Point(-332, 745)))
q = V(*hasen.interpolate(hasen.project(Point(-337, 731))).coords[0])
q2 = V(*hasen.interpolate(hasen.project(Point(-337, 731)) + 5).coords[0])
hu = (q2 - q) / 5.0
if hu @ V(1, -1) < 0:
    hu = -hu                      # hu: dọc Hà Sen về phía đông nam
hn = V(-hu[1], hu[0])
if (yard - q) @ hn > 0:
    hn = -hn                      # hn: từ trường ra đường
H = Frame(q - hn * 8.2, hu, hn)
F_PT = [H(-15.5, 0), H(44.0, 0)]
# Cổng (ảnh người dùng gửi 2026-12-25): cổng song song phố, đầu hồi dãy B nằm lệch trái trong khung hình; tính góc theo cột tầng ba
# ra s 17-22. Ảnh từ trên cao: lối xe ra khỏi khung ở s 13,5-19. Esri: khe hở giữa hai cụm cây ở s 17. Lấy s = 16,4.
GP, RW, RD = 16.4, 3.6, 13.0   # tâm cổng, nửa bề rộng dốc, chiều dài dốc
pt["front"] = {**H.data(), "s": [-14.0, 40.0], "gate": GP, "low": 14.65, "ramp": [RW, RD],
               "apron": [[-13.6, GP - RW - 0.25, -12.4, -0.3], [GP - RW, GP + RW, -RD - 1.2, -RD]]}
A1, C1 = V(*pt["blocks"][1]["b"]), V(*pt["blocks"][2]["b"])
pt_out = [R(P1 + e * 1.5), R(P2), R(P3), H(-14.0, 0), H(40.0, 0), R(V(*pt["blocks"][1]["ring"][1]))]
pt["yard"] = [R(bf), R(bf + e * 57.6), R(V(*pt["blocks"][2]["b"])), R(V(*pt["blocks"][2]["ring"][1])), H(-14.0, 0), H(GP - RW, 0), H(GP - RW, -RD), H(GP + RW, -RD), H(GP + RW, 0), H(40.0, 0), R(V(*pt["blocks"][1]["ring"][2])), R(V(*pt["blocks"][1]["b"]))]
# Lưới san nền 5 m: chỉ lõi sân ở cao độ sân; viền sát phố và chỗ dốc để thấp ngang phố, mặt lát sân và tường chắn che lại.
# Chỉ hai cạnh giáp phố (mặt cổng và cạnh tây bắc) nằm thấp ngang phố; cạnh giáp ngõ phía sau giữ cao sân, nếu không mặt ngõ bị kéo tụt.
_ring = [tuple(q) for q in pt_out]
_k = [min(range(len(_ring)), key=lambda i: math.dist(_ring[i], c)) for c in ((-307, 704), (-341, 746), (-352, 730), (-390, 683))]
low_side = LineString([_ring[i] for i in _k]).buffer(4.6)
core = Polygon(pt_out).difference(low_side).difference(Polygon(H.rect(GP - RW - 5.2, GP + RW + 5.2, -RD - 1.0, 5.0)))
core = max(getattr(core, "geoms", [core]), key=lambda g: g.area)
sites.append({"id": "pt", "level": LV, "edge": 14.5, "core": [R(q) for q in core.exterior.coords[:-1]], "cap": [0.05, 45], "ring": pt_out})
# Cây (ảnh + tán trên Esri). big: [x, z, loại lá, bán kính tán, cao, xoay]; loại 0 xanh sẫm, 1 xanh nõn, 2 vàng cam.
big = [[-341.0, 721.5, 3, 8.0, 11.5], [-344.8, 736.8, 3, 6.2, 11.0], [-318.2, 705.0, 3, 6.0, 11.0], [*H(22.8, -2.6), 3, 4.6, 10.0], [-311.6, 711.4, 3, 5.4, 10.5], [-302.0, 705.3, 0, 5.2, 10.0],
       [-324.3, 714.0, 2, 3.4, 8.0], [-327.8, 727.0, 1, 3.8, 7.5], [-330.8, 736.0, 3, 3.6, 7.0]]
PB = Frame(back0, e, V(*pt["blocks"][0]["n"]))
pt["planters"] = [[-341, 721.5, 2.2], [-318.2, 705.0, 1.8], [*H(22.8, -2.6), 1.4], [-324.3, 714.0, 0.9], [-327.8, 727.0, 1.2]]
for s, t, k in [(15.8, 30.0, 0.66), (15.8, 23.0, 0.6), (16.6, 16.6, 0.72), (18.6, 13.6, 0.42), (34.9, 13.4, 0.42), (42.5, 17.5, 0.7), (43.5, 26.0, 0.6), (43.8, 33.5, 0.55)]:
    trees.append([*PB(s, t), k, round(s * t % 6.28, 2)])
    pt["planters"].append([*PB(s, t), 0.9])
pt["garden"] = [37.2, 44.8, 1.2, 6.4]  # bồn cỏ có bảng trắng trước dãy B (ảnh), trục dãy B cũ (back0)

cs_out = [[-476.5, 781.0], [-469.0, 790.5], [-466.5, 796.5], [-440.5, 817.8], [-434.0, 823.0], [-428.5, 822.5], [-399.5, 791.5], [-388.5, 773.5], [-381.5, 773.0], [-361.8, 750.3], [-359.5, 744.6],
          [-363.5, 738.2], [-389.5, 709.5], [-408.5, 698.5], [-432.0, 728.5]]
sites.append({"id": "cs", "level": LC, "cap": [0.045, 45], "ring": cs_out})
# Cổng chính (ảnh người dùng gửi 2026-12-25): giải ngược máy ảnh theo cột tầng ba dãy A nhìn qua cổng (ống kính rộng ~104 độ,
# máy đứng ở s 32,3 t 68,6): cổng nằm đúng trục gian giữa dãy A, song song dãy A; Esri có dải mái ngói đỏ ở chính chỗ đó
# (-398,5; 801,5) và lối vào rộng ~7,7 m từ Phố Hà Sen. v28 đặt cổng nhầm ở góc đông nam; chỗ đó giữ một cổng phụ (ESTIMATED).
G0, G1, GT = 26.3, 33.9, 62.9
cs["main_gate"] = {"s": 30.4, "t": GT, "walk": [G0, G1, GT + 4.4, 84.0], "low": LC - 1.27, "street": 84.5}
sites.append({"id": "cs-loi-vao", "level": round(LC - 1.40, 2), "cap": [0.05, 20], "ring": As.rect(G0 + 0.4, G1 - 0.4, 59.0, 84.0)})
k = cs_out.index([-399.5, 791.5])
cs["yard"] = cs_out[:k] + [As(G0 + 0.6, 55.1), As(G0 + 0.6, GT), As(G1, GT), As(G1, 55.8)] + cs_out[k:]
cs["side_gate"] = {"c": [-361.6, 741.6], "to": [-357.6, 738.4]}
# Hai nhà kẹp lối vào: nhà vàng ba tầng bên trái, nhà cũ tường xám tầng trên tôn xanh bên phải (ảnh). Mặt bằng đo trên Esri;
# bốn khối dữ liệu máy học ở đây (Microsoft) bị lệch vì bóng đổ, che mất lối vào nên được thay. Số tầng, mặt phố ESTIMATED.
cs["neighbours"] = [{"id": "cs/nha-vang", "s": [G1, 42.6], "t": [62.6, 79.0], "floors": 3}, {"id": "cs/nha-ton", "s": [18.6, 24.2], "t": [62.5, 76.5], "floors": 2}]
for q in cs["neighbours"]:
    rings.append({"id": q["id"], "ring": As.rect(*q["s"], *q["t"])})
replaces += [short(i) for i in ("c2f04fda", "78b73cbe", "1b15f6ac", "e27efc5a", "429df699")]
cs["guard"] = [36.4, 40.2, 52.6, 55.6]
rings.append({"id": "cs/bao-ve", "ring": As.rect(*cs["guard"])})
cs["beds"] = [[[-428.2, 806.5], [-421.0, 797.0], 1.6], [[-438.0, 796.4], [-430.6, 802.3], 1.6], [[-408.0, 783.5], [-402.5, 775.8], 1.4], [[-411.0, 797.5], [-396.5, 780.5], 2.2],
              [[-385.0, 760.0], [-373.5, 746.5], 1.6]]
cs["stage"] = [24.6, 36.3, 3.4, 9.6]   # sân khấu lát đỏ, mái tôn xanh xám trước gian giữa (ảnh)
# Bồn cỏ hai góc sân có dừa; bồn phải chỉ thấy một mép trên ảnh nên lấy đối xứng (ESTIMATED).
cs["corner_beds"] = [[[37.5, 24.6], [38.2, 25.3], [47.2, 25.3], [48.8, 24.2], [48.8, 20.4], [47.4, 19.2], [44.0, 19.8], [41.1, 21.6], [38.1, 23.6]]]
cs["corner_beds"].append([[round(2 * MA - q[0] - 2.8, 2), q[1]] for q in reversed(cs["corner_beds"][0])])
cs["front_beds"] = [[39.4, 47.6, 2.4, 4.4], [9.6, 21.0, 2.4, 4.4]]  # bồn trước dãy A
cs["topiary"] = [[42.3, 3.4], [18.4, 3.4]]
cs["pot"] = [36.7, 24.7]               # chậu hoa giấy
cs["mast"] = [30.3, 2.6]
cs["pits"] = [[45.7, 15.1], [45.3, 9.1], [12.4, 4.0 + 2.2], [10.9, 9.6], [12.3, 14.9], [11.8, 21.6]]
for x, z, s in [(-427.5, 797.8, 0.55), (-410.2, 774.2, 0.5), (-407.6, 741.0, 0.6), (-398.0, 757.0, 0.0),
                (-387.0, 721.5, 1.25), (-371.5, 733.5, 1.25), (-380.0, 745.0, 1.05), (-414.5, 811.0, 1.1), (-420.0, 816.5, 0.9), (-394.5, 786.0, 0.7), (-391.0, 779.0, 0.65),
                (-459.5, 757.5, 0.8), (-453.5, 750.0, 0.85), (-443.0, 736.0, 0.8), (-437.0, 727.0, 0.8), (-386.0, 757.0, 0.6)]:
    if s:
        trees.append([x, z, s, round(x * 1.3 % 6.28, 2)])

for (s, t), r, h in zip(cs["pits"], (3.0, 2.9, 3.4, 3.6, 5.2, 3.8), (6.0, 5.8, 6.8, 7.2, 8.0, 7.0)):
    big.append([*As(s, t), 4, r, h])   # hàng phượng hai bên sân (ảnh); cây thứ tư bên phải theo tán trên Esri
big.append([*As(23.0, 55.5), 4, 5.4, 10.5])   # cây lớn bên phải cổng (ảnh cổng), tán phủ mái nhà tôn
nv["fence_e"] = N(68.8, 82.6)
# Mép tây lùi vào trong dãy A 2,4 m: lưới san nền 5 m không kéo ngõ way/636702273 bên cạnh gãy theo bậc giữa hai sân.
up = [N(2.4, -1.0), N(57.0, -1.0), N(57.0, 50.5), N(2.4, 50.5)]
low = [N(4.0, 50.5), N(57.0, 50.5), N(57.0, 63.5), N(69.5, 63.5), N(69.5, 82.6), N(4.0, 82.6)]
sites.append({"id": "nv-low", "level": LN, "cap": [0.05, 45], "ring": low})
sites.append({"id": "nv", "level": LU, "cap": [0.06, 45], "ring": up})
# Hai dải bồn cây hai bên lối giữa với cây cổ thụ, bồn tròn gạch đỏ dọc hai cánh (ảnh 11/2022).
nv["beds"] = [[[30.8, 43.0], [31.6, 57.2], [34.6, 56.6], [33.8, 41.6]], [[22.6, 43.8], [23.2, 57.0], [20.0, 57.0], [20.2, 43.2]]]
for s, t, kind, r, h in [(33.6, 52.6, 1, 8.6, 18.5), (32.4, 43.2, 1, 7.0, 16.5), (21.4, 51.4, 0, 8.4, 17.5), (21.2, 45.2, 0, 7.4, 16.5)]:
    big.append([*N(s, t), kind, r, h])
nv["planters"] = [[16.2, 51.0], [16.2, 42.3], [16.0, 33.0], [15.8, 24.5], [39.8, 55.6], [39.4, 49.4], [39.2, 42.6], [39.0, 34.4], [38.8, 26.0]]
for (s, t), k in zip(nv["planters"], (0.95, 0.9, 0.85, 0.7, 0.85, 0.7, 0.9, 0.85, 0.7)):
    trees.append([*N(s, t), k, round(s * t % 6.28, 2)])
nv["parasols"] = [[44.3, 56.2, "5f93c4"], [43.0, 57.9, "d8c48a"], [41.0, 57.8, "b5486a"]]
# Dừa, cau cảnh sân THCS (ảnh): [x, z, cỡ, hướng nghiêng].
out["small_palms"] = [[*As(s, t), k, a] for s, t, k, a in ((39.6, 24.0, 0.46, 0.93), (46.6, 21.6, 0.4, 2.2), (51.9, 19.7, 0.46, 0.6), (37.9, 4.4, 0.33, 1.0), (22.6, 4.4, 0.5, 5.0))]
out["palms"] = [[*N(s, t)] for s, t in ((36.0, 83.25), (34.4, 83.1), (23.3, 73.8))]
trees.append([*N(56.8, 78.6), 0.5, 1.0])
out["big_trees"] = [t + [round(t[0] * 1.7 % 6.28, 2)] for t in big]

out["places"] = [
    {"id": "cho-cat-ba", "name": "Chợ Cát Bà", "game": C(-24.4, 7.6), "look": C(0, 7.6)},
    {"id": "th-nguyen-van-troi", "name": "Trường Tiểu học Nguyễn Văn Trỗi", "game": N(28.75, 87.0), "look": N(28.1, 40)},
    {"id": "thcs-cat-ba", "name": "Trường THCS Cát Bà", "game": As(31.0, 80.0), "look": As(30.4, 50.0)},
    {"id": "thpt-cat-ba", "name": "Trường THPT Cát Bà", "game": H(GP, 3.4), "look": R(yard)}]
for k in ("pt", "cs", "nv"):
    rings += [{"id": b["id"], "ring": b["ring"]} for b in out[k]["blocks"]]
rings.append({"id": "nv/annex", "ring": N.rect(0.7, 4.3, 61.6, 80.4)})
# Trước cổng để trống: không dừa, không xe đỗ.
gf = Frame((-361.6, 741.6), (-357.6 + 361.6, 738.4 - 741.6))
clear = [{"id": "clear/pt", "ring": H.rect(-17.0, 46.0, 0.4, 5.0)}, {"id": "clear/nv", "ring": N.rect(24.5, 37.5, 82.9, 86.5)},
         {"id": "clear/cs", "ring": gf.rect(0.4, 3.6, -5.0, 5.0)}, {"id": "clear/cs-cong", "ring": As.rect(G0 - 0.3, G1, GT - 6.0, 86.0)}, {"id": "clear/cho", "ring": C.rect(-23.6, -21.9, -16.0, 27.0)},
         # Dãy phía nam đường vào chợ: mặt nhà để phẳng, nhường chỗ cho mái bạt và biển hàng (scripts/landmarks.gd _market_street).
         {"id": "clear/pho-cho", "ring": Frame((-83.3, 5.64), (-110.88 + 83.3, -8.83 - 5.64)).rect(0.0, 31.1, -1.75, -1.15)}]
# Bốn dãy nhà phố hai bên đường vào chợ: OSM/Overture không ghi số tầng; bóng đổ trên Esri và ảnh cổng chợ cho thấy 3-4 tầng.
levels = {"way/1573793836": 3, "way/1573793837": 4, "overture/6443eca3-ec52-4290-acd5-f32346dc537e": 3, "overture/30d929bc-5c82-46a9-a993-76778aeaf989": 4}
out.update({"clear": clear, "levels": levels, "sites": sites, "rings": rings, "replaces": replaces, "trees": trees})

# ---------- Tự kiểm: không khối nào chồng nhau hay lấn lòng đường ----------
poly = {r["id"]: Polygon(r["ring"]) for r in rings}
bad = 0
for i, a in enumerate(poly):
    for b in list(poly)[i + 1:]:
        if poly[a].intersection(poly[b]).area > 1.0:
            print("  chồng:", a, b, round(poly[a].intersection(poly[b]).area, 1)); bad += 1
for r in L["roads"]:
    if len(r["points"]) < 2:
        continue
    ln = LineString(r["points"]).buffer(float(r["width"]) / 2 + 0.3)
    for k, p in poly.items():
        if ln.intersection(p).area > 0.1:
            print("  lấn đường:", k, r["id"], r["width"], round(ln.intersection(p).area, 1)); bad += 1
for b in L["buildings"]:
    if b["id"] in replaces:
        continue
    g = Polygon(b["polygons"][0][0]).buffer(0)
    for k, p in list(poly.items()) + [("sân " + s["id"], Polygon(s["ring"])) for s in sites]:
        if g.intersection(p).area > 0.08 * g.area:
            print("  nhà trong", k, ":", b["id"], round(g.intersection(p).area / g.area, 2), "của", round(g.area))
for s in sites:
    assert Polygon(s["ring"]).is_valid, s["id"]
json.dump(out, open(os.path.join(D, "landmarks.json"), "w"), ensure_ascii=False)
print("landmarks.json:", len(rings), "khối nhà,", len(sites), "sân,", len(trees), "cây, thay", len(replaces), "nhà dữ liệu; lỗi:", bad)
