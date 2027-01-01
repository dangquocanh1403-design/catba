"""Trục trung tâm Xanh Island: đài phun - vườn tròn - sân gạch lượn sóng - quảng trường quạt sát biển.
Hình vẽ tay trên ảnh Esri World Imagery z18 (0,34 m), đối chiếu ảnh flycam công khai (cafef.vn 06/2026). Mọi vị trí, kích thước
ESTIMATED (sai số ~1-2 m), trừ tâm đài phun, tâm vườn tròn, hai chòi Highlands/Katinat, kênh: OSM.
Từng cây dừa, bụi, dù, ghế, quầy nhỏ là TRANG TRÍ rải theo mật độ thấy trên ảnh.
Ghi data/xanh_axis.json (scripts/xanh_axis.gd dựng) và data/xanh_axis.png (shaders/axis_paint.gdshaderinc tô mặt nền):
  R = gạch đỏ, G = gạch hồng, R+G = nền cát vàng, B = bồn cỏ (B+R = bồn cây rậm), A = có lát (0,5 = dải đá sẫm).
Chạy: python3 tools/xanh_axis.py"""
import json, math, os, random
import numpy as np
from PIL import Image, ImageDraw
from shapely.geometry import Polygon, Point, LineString, MultiPolygon, box
from shapely.ops import nearest_points, unary_union
from shapely.prepared import prep

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
X0, Z0, X1, Z1, RES, SS = -372.0, -972.0, 216.0, -345.0, 0.3, 3

# Quy đổi điểm ảnh của các ảnh cắt đã dùng để vẽ sang tọa độ game.
P1 = lambda *q: [(60 + x * 0.145, -345 - y * 0.145) for x, y in q]
P2 = lambda *q: [(-5 + x / 14, -455 - y / 14) for x, y in q]
P2A = lambda *q: [(-140 + x / 8, -480 - y / 8) for x, y in q]
P3 = lambda *q: [(-110 + x * 0.17, -540 - y * 0.17) for x, y in q]
P4 = lambda *q: [(-190 + x / 11, -560 - y / 11) for x, y in q]
P5 = lambda *q: [(-190 + x * 0.305, -450 - y * 0.305) for x, y in q]
P6 = lambda *q: [(-420 + x / 3, -430 - y / 3) for x, y in q]

BOWL = (126.98, -439.34)   # OSM way/1460535517
BOWL_R = {"pool": 16.0, "ring": 20.3, "wall": 25.6, "top": 26.7}  # Esri: hồ, vành hồng, tường nước, gờ đá đen
BOWL_STAIRS = [-4.0, 90.0, 161.0, 292.4]  # độ, theo đầu các lối đi OSM tới vành; bề rộng 4,6 m (Esri)
GARDEN = (46.47, -511.69)  # OSM way/1570361607
FAN = (-115.9, -650.5)
L = json.load(open(os.path.join(D, "focus_layers.json")))
ROAD = {r["id"].split(":")[0]: r for r in L["roads"]}
rng = random.Random(27)


def smooth(ring, n=2):
    for _ in range(n):
        out = []
        for i, a in enumerate(ring):
            b = ring[(i + 1) % len(ring)]
            out += [(a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75)]
        ring = out
    return ring


def curve(pts, n=2):
    for _ in range(n):
        out = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            out += [(a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75)]
        pts = out + [pts[-1]]
    return pts


def at(c, r, deg):
    return (c[0] + r * math.cos(math.radians(deg)), c[1] + r * math.sin(math.radians(deg)))


def sector(c, r0, r1, a0, a1):
    n = max(2, int((a1 - a0) / 3))
    k = [a0 + (a1 - a0) * i / n for i in range(n + 1)]
    return [at(c, r1, a) for a in k] + [at(c, r0, a) for a in reversed(k)]


def road_strip(way, half, x0=-1e9, x1=1e9):
    pts = [p for p in ROAD[way]["points"]]
    ls = LineString(pts).intersection(box(x0, -1e4, x1, 1e4))
    return ls.buffer(half, cap_style=2)


smooth_ = smooth
# ---- Bốn ô của trục (mép ngoài theo ảnh Esri; giữa ô và lòng đường là hè đá xám) ----
BLOCK_A = Polygon(P1((95, 655), (172, 572), (240, 512), (330, 437), (440, 340), (520, 212), (590, 170), (640, 150), (820, 130), (1010, 470),
                     (945, 592), (820, 695), (690, 812), (560, 922), (425, 1035), (345, 1000), (205, 850)))
BLOCK_B = Polygon([(50, -447), (57, -452.5), (66, -462), (103, -505), (100, -514), (88, -524), (70, -540), (40, -565), (31, -573), (24, -567), (-24, -515), (-10, -497), (12, -484), (30, -468)])
BLOCK_C = Polygon([(-33, -521), (18, -579), (6, -590), (-20, -612), (-46, -633), (-60, -648), (-104, -596), (-98, -581), (-70, -551), (-45, -529)])
BLOCK_D = Polygon(P5((190, 372), (240, 400), (305, 432), (330, 470), (440, 610), (470, 640), (500, 700), (520, 819), (215, 819), (205, 760), (212, 660), (160, 610), (60, 480), (0, 420), (0, 228), (60, 268), (130, 305)))
# Lối dạo gạch đỏ dọc phố biển: mép ngoài lượn sóng viền trắng (Esri, ảnh flycam c7)
PROM_N = Polygon(P6((176, 148), (300, 172), (420, 203), (560, 236), (690, 262), (735, 292), (820, 345), (745, 372), (712, 330), (690, 316), (655, 306), (640, 278), (600, 272), (560, 256), (520, 258), (480, 240), (440, 244), (400, 226), (360, 222), (330, 206), (318, 250), (270, 262), (300, 296), (240, 322), (178, 300)))
PROM_S = Polygon(P6((1066, 664), (1118, 640), (1180, 760), (1218, 850), (1236, 930), (1250, 1050), (1252, 1200), (1254, 1362), (1212, 1362), (1204, 1300), (1212, 1250), (1202, 1200), (1210, 1150), (1198, 1100), (1204, 1040), (1192, 990), (1200, 940), (1188, 900), (1190, 868), (1160, 850), (1110, 850), (1096, 790), (1092, 720)))
# Công viên dừa sau bãi biển
PARK = [Polygon(smooth_(P6(*q), 2)) for q in (
    ((342, 214), (400, 232), (480, 246), (556, 262), (598, 278), (636, 284), (652, 312), (640, 340), (596, 352), (560, 322), (500, 318), (440, 300), (380, 300), (350, 296)),
    ((396, 330), (440, 312), (500, 330), (556, 336), (590, 362), (612, 380), (600, 402), (575, 420), (520, 392), (450, 368), (410, 352)),
    ((648, 366), (690, 332), (722, 348), (736, 384), (716, 426), (676, 446), (650, 420)),
    ((930, 800), (970, 790), (1022, 766), (1052, 850), (1080, 940), (1000, 936), (968, 880)),
    ((1012, 756), (1050, 742), (1088, 770), (1106, 846), (1160, 856), (1182, 882), (1190, 930), (1100, 944), (1062, 850)),
    ((1010, 962), (1090, 952), (1186, 948), (1194, 990), (1198, 1070), (1130, 1078), (1088, 1056), (1034, 1036)),
    ((1012, 1072), (1062, 1072), (1106, 1130), (1116, 1200), (1100, 1262), (1008, 1240)),
    ((1132, 1096), (1196, 1106), (1204, 1150), (1194, 1200), (1190, 1280), (1176, 1330), (1166, 1200)),
    ((1010, 1254), (1100, 1274), (1150, 1250), (1160, 1330), (1110, 1380), (1004, 1440)))]
NW, SE = ROAD["way/1487179636"]["points"], ROAD["way/1487179635"]["points"]
CORE = Polygon([(155, -353), (124, -380), (80, -418), (58, -437), (12, -476), (-33, -515), (-98, -571), (-35.5, -639), (15, -596), (40, -575), (75, -545), (106, -519), (142, -488), (187, -449), (200, -438), (165, -372)])
AXIS_PAVE = unary_union([CORE, BLOCK_A, BLOCK_B, BLOCK_C, BLOCK_D, PROM_N, PROM_S, LineString([(-33, -515), (0, -552), (22, -577)]).buffer(9, cap_style=2)])

# ---- Bồn cây ----
beds = []  # {ring, kind: lawn|dense, kerb (m), palms, shrubs}


def bed(ring, kind="dense", kerb=0.18, palms=0.0, shrubs=0.35, trees=0.0, name="", y=0.0, clip=None):
    p = Polygon(ring).buffer(0)
    if clip is not None:
        p = p.difference(clip)
    for g in (p.geoms if isinstance(p, MultiPolygon) else [p]):
        if g.area > 1.5:
            beds.append({"poly": g, "kind": kind, "kerb": kerb, "palms": palms, "shrubs": shrubs, "trees": trees, "name": name, "y": y})


clear_bowl = Point(BOWL).buffer(31.0)
# Ô đài phun
bed(smooth(P1((232, 528), (330, 440), (420, 362), (442, 366), (436, 430), (395, 474), (330, 520), (285, 560), (250, 548))), "lawn", 0.15, 0.045, 0.06, name="A bắc")
bed(smooth(P1((640, 165), (700, 128), (738, 150), (742, 290), (700, 304), (662, 290), (652, 230))), "dense", 0.15, 0.03, 0.5, 0.012, name="A bờ kênh")
bed(smooth(P1((700, 560), (735, 488), (790, 472), (880, 478), (955, 505), (985, 545), (945, 572), (880, 528), (770, 588), (776, 640), (752, 690), (712, 712), (690, 650))), "dense", 0.15, 0.05, 0.4, 0.012, name="A đông", clip=clear_bowl)
bed(smooth(P1((705, 735), (790, 688), (815, 700), (700, 808), (600, 888), (572, 905), (566, 880), (640, 810))), "lawn", 0.15, 0.05, 0.08, name="A nam", clip=clear_bowl)
bed(smooth(P1((120, 712), (165, 762), (212, 842), (290, 928), (346, 992), (372, 985), (330, 905), (262, 830), (205, 765), (150, 700))), "lawn", 0.15, 0.05, 0.15, name="A tây nam")
u = (-0.743, -0.669)
oc = (BOWL[0] + u[0] * 38.4, BOWL[1] + u[1] * 38.4)
bed([(oc[0] + u[0] * 5.2 * math.sin(t) - u[1] * 12.5 * math.cos(t), oc[1] + u[1] * 5.2 * math.sin(t) + u[0] * 12.5 * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 33)[:-1]], "lawn", 0.2, 0.05, 0.12, name="A bồn bầu dục")
# Bụi viền quanh gờ đá đen, chừa bốn bậc thang (ảnh flycam)
st = sorted(a % 360 for a in BOWL_STAIRS)
for i, a in enumerate(st):
    b = st[(i + 1) % 4] + (360 if i == 3 else 0)
    bed(sector(BOWL, 26.9, 28.5, a + 7.5, b - 7.5), "dense", 0.0, 0.0, 0.9, name="viền đài phun")
# Vườn tròn: bốn khán đài bậc đá quay lưng vào bồn cây tường trắng (Esri + ảnh flycam)
SEATS = [[128, 204], [237, 282], [-41, 20], [48, 87]]
LAWN_GAPS = [34, 107, 221, 299]
for a0, a1 in SEATS:
    bed(sector(GARDEN, 21.0, 26.3, a0, a1), "dense", 0.0, 0.035, 0.55, name="khán đài", y=0.45)
for i, a in enumerate(LAWN_GAPS):
    b = LAWN_GAPS[(i + 1) % 4] + (360 if i == 3 else 0)
    bed(sector(GARDEN, 7.6, 12.9, a + 9, b - 9), "lawn", 0.06, 0.0, 0.28, name="vành cỏ")
clear_garden = Point(GARDEN).buffer(27.6)
bed(smooth(P2((372, 312), (470, 268), (578, 330), (578, 402), (430, 404), (362, 408))), "dense", 0.35, 0.05, 0.4, name="B tây bắc", clip=clear_garden)
bed(smooth(P2((640, 60), (720, 60), (770, 215), (800, 262), (756, 262), (700, 330), (660, 190))), "dense", 0.35, 0.05, 0.35, name="B bắc", clip=clear_garden)
bed(smooth(P2((842, 226), (1010, 100), (1062, 160), (1085, 300), (1140, 430), (1122, 640), (1096, 690), (1062, 560), (1028, 470), (980, 338), (900, 292))), "dense", 0.4, 0.05, 0.35, name="B đông bắc", clip=clear_garden)
bed(smooth(P2((1122, 190), (1190, 240), (1280, 350), (1370, 480), (1318, 610), (1276, 660), (1206, 590), (1172, 440), (1120, 300))), "dense", 0.4, 0.05, 0.35, name="B đông", clip=clear_garden)
bed(smooth(P2((1104, 890), (1180, 800), (1262, 790), (1292, 850), (1200, 930), (1130, 972))), "dense", 0.35, 0.05, 0.35, name="B đông nam", clip=clear_garden)
bed(smooth(P2((940, 1062), (1080, 1040), (1128, 1004), (1158, 1060), (1088, 1130), (942, 1132))), "dense", 0.35, 0.05, 0.4, name="B nam", clip=clear_garden)
bed(smooth(P2((832, 1192), (930, 1162), (958, 1210), (902, 1286), (852, 1256))), "dense", 0.35, 0.05, 0.4, name="B nam 2", clip=clear_garden)
bed(smooth(P2((32, 1012), (62, 932), (170, 902), (286, 936), (298, 984), (260, 1112), (100, 1200), (42, 1176))), "dense", 0.35, 0.045, 0.35, name="B tây", clip=clear_garden)
bed(smooth(P2((152, 1292), (290, 1192), (402, 1086), (436, 1150), (398, 1256), (320, 1340), (204, 1350))), "dense", 0.35, 0.05, 0.35, name="B tây nam", clip=clear_garden)
bed(smooth(P2((240, 540), (330, 470), (360, 520), (320, 570), (262, 588))), "dense", 0.35, 0.03, 0.4, name="B tây bắc 2", clip=clear_garden)
# Sân gạch lượn sóng: hai cụm dừa dày thành dải cong viền trắng, hai bồn tròn
for pts, w in [(P3((392, 92), (430, 62), (480, 18)), 4.2), (P3((468, 192), (520, 130), (572, 62), (592, 22)), 4.6), (P3((500, 262), (560, 222), (622, 152), (662, 98)), 4.6),
               (P3((556, 316), (620, 282), (682, 222), (726, 196)), 4.4), (P3((250, 268), (296, 236), (344, 192), (372, 178)), 1.6)]:
    bed(list(LineString(curve(pts)).buffer(w / 2).exterior.coords)[:-1], "dense", 0.3, 0.075 if w > 2 else 0.0, 0.35 if w > 2 else 0.8, name="C dải cong")
bed(smooth(P2A((383, 792), (430, 728), (530, 748), (524, 832), (440, 842), (388, 815))), "dense", 0.3, 0.02, 0.4, 0.02, name="C bồn tây")
bed(smooth(P2A((735, 1190), (782, 1082), (836, 1180), (802, 1242), (752, 1274))), "dense", 0.3, 0.02, 0.4, 0.02, name="C bồn nam")
OVAL = {"a": P2A((650, 960))[0], "b": P2A((815, 835))[0], "r": 5.7}
bed(list(LineString([OVAL["a"], OVAL["b"]]).buffer(OVAL["r"] - 0.5).exterior.coords)[:-1], "lawn", 0.0, 0.0, 0.0, name="bồn cỏ dài", y=0.32)
# Quảng trường quạt: vành cỏ trong và các vòm cây lớn
for a0, a1 in [(-22, -4), (3, 39), (47, 86), (94, 128)]:
    bed(sector(FAN, 11.6, 20.4, a0, a1), "lawn", 0.12, 0.0, 0.2, name="D vành cỏ")
bed(smooth(P5((206, 440), (240, 424), (290, 438), (312, 480), (300, 508), (262, 512), (222, 508), (202, 480))), "dense", 0.3, 0.012, 0.3, 0.022, name="D vòm bắc")
bed(smooth(P5((396, 588), (430, 592), (446, 628), (430, 672), (396, 688), (372, 650), (374, 612))), "dense", 0.3, 0.012, 0.3, 0.022, name="D vòm đông")
bed(smooth(P5((62, 394), (112, 384), (168, 422), (190, 470), (186, 500), (160, 480), (138, 500), (140, 540), (178, 548), (212, 578), (224, 612), (206, 628), (152, 596), (102, 530), (62, 470))), "lawn", 0.12, 0.03, 0.22, 0.012, name="D tây")
bed(smooth(P5((272, 668), (308, 682), (318, 736), (300, 766), (244, 762), (232, 722))), "dense", 0.2, 0.03, 0.25, 0.016, name="D nam")
bed(smooth(P5((362, 742), (418, 736), (440, 790), (436, 818), (352, 818), (346, 780))), "dense", 0.2, 0.03, 0.25, 0.016, name="D đông nam")

for i, p in enumerate(PARK):
    bed(list(p.exterior.coords)[:-1], "lawn", 0.0, 0.022 if i != 1 else 0.012, 0.05, 0.004, name="công viên dừa")

# ---- Chòi, nhà hàng nhỏ (mái nâu bốn phía, tường ốp gạch nâu; ảnh flycam) ----
osm = {b["id"]: b["polygons"][0][0][:4] for b in L["buildings"] if b["id"] in ("way/1460535514", "way/1460535515")}
KIOSKS = [
    {"id": "axis/highlands", "ring": osm["way/1460535514"], "roof": "hip", "floors": 1, "src": "OSM way/1460535514"},
    {"id": "axis/katinat", "ring": osm["way/1460535515"], "roof": "hip", "floors": 1, "src": "OSM way/1460535515"},
    {"id": "axis/a-tay", "ring": P1((80, 655), (162, 577), (207, 640), (134, 702)), "roof": "hip", "floors": 1},
    {"id": "axis/a-tay-2", "ring": P1((168, 574), (196, 548), (231, 590), (206, 616)), "roof": "hip", "floors": 1},
    {"id": "axis/a-nam", "ring": P1((365, 960), (420, 910), (470, 965), (415, 1010)), "roof": "hip", "floors": 1},
    {"id": "axis/b-tay", "ring": P2A((985, 270), (1075, 362), (1150, 290), (1060, 200)), "roof": "hip", "floors": 2},
    {"id": "axis/b-tay-2", "ring": P2A((1067, 196), (1152, 152), (1218, 235), (1156, 286)), "roof": "flat", "floors": 1},
    {"id": "axis/b-nam", "ring": P2A((1381, 556), (1440, 510), (1525, 600), (1474, 650)), "roof": "hip", "floors": 2, "awning": "red"},
    {"id": "axis/b-nam-2", "ring": P2A((1305, 615), (1375, 560), (1469, 655), (1395, 740)), "roof": "terrace", "floors": 1, "awning": "red"},
    {"id": "axis/b-bac", "ring": [(48.2, -457.9), (57.4, -451.6), (66.4, -460.6), (57.9, -469.6)], "roof": "hip", "floors": 1},
    {"id": "axis/b-dong", "ring": [(88.6, -507.5), (97.9, -500.7), (102.5, -506.4), (94.0, -512.2)], "roof": "flat", "floors": 1},
    {"id": "axis/c-tay", "ring": P2A((590, 610), (680, 510), (765, 590), (690, 660)), "roof": "hip", "floors": 2},
    {"id": "axis/c-tay-2", "ring": P2A((548, 712), (606, 640), (668, 690), (604, 768)), "roof": "terrace", "floors": 1},
    {"id": "axis/c-nam", "ring": P2A((905, 1020), (985, 945), (1050, 1000), (960, 1085)), "roof": "hip", "floors": 2},
    {"id": "axis/c-nam-2", "ring": P2A((825, 1050), (880, 1010), (922, 1068), (865, 1110)), "roof": "terrace", "floors": 1},
    {"id": "axis/d-tay", "ring": P5((65, 330), (92, 296), (124, 320), (98, 354)), "roof": "tile", "floors": 1},
    {"id": "axis/d-tay-2", "ring": P5((152, 372), (172, 344), (203, 372), (181, 398)), "roof": "tile", "floors": 1},
    {"id": "axis/d-nam", "ring": P5((447, 728), (482, 710), (504, 758), (474, 774)), "roof": "tile", "floors": 1},
]


def rect(ring):
    """Hình chữ nhật xoay sát đường bao vẽ tay (cạnh vuông vắn, xây được)."""
    q = list(Polygon(ring).minimum_rotated_rectangle.exterior.coords)[:4]
    c = Polygon(ring).centroid
    s = math.sqrt(Polygon(ring).area / Polygon(q).area)
    return [(c.x + (x - c.x) * s, c.y + (z - c.y) * s) for x, z in q]


for k in KIOSKS:
    k["ring"] = rect(k["ring"])
    k.setdefault("src", "Esri z18, ESTIMATED")
kiosk_area = unary_union([Polygon(k["ring"]) for k in KIOSKS])
roads_area = unary_union([LineString(r["points"]).buffer(r["width"] / 2) for r in L["roads"] if r["kind"] != "path" and len(r["points"]) > 1])
CROSS = LineString([(-33, -515), (0, -552), (22, -577)]).buffer(9, cap_style=2)  # lối cắt ngang trục, lát dải gạch như ảnh

# ---- Bồn tròn nhỏ có 2-3 cây dừa giữa sân gạch quanh đài phun (ảnh flycam; vị trí từng bồn TRANG TRÍ) ----
taken = unary_union([b["poly"].buffer(1.2) for b in beds] + [kiosk_area.buffer(3.2), Point(BOWL).buffer(31.5)] +
                    [LineString([at(BOWL, 26, a), at(BOWL, 52, a)]).buffer(3.4) for a in BOWL_STAIRS])
JETTY = {"c": (191.5, -389.5), "a0": 178, "a1": 254, "tip": (177.0, -399.0), "tip_r": 3.5}
canal = Polygon(next(q for q in json.load(open(os.path.join(D, "lakes.json")))["lakes"] if q["index"] == 54)["ring"]).buffer(0)
free = BLOCK_A.buffer(-2.2).difference(taken).difference(Polygon(P1((690, 300), (740, 290), (900, 470), (870, 500), (760, 480), (680, 400)))).difference(canal.buffer(6.5))
planters = []
for _ in range(6000):
    x0, z0, x1, z1 = free.bounds
    p = Point(rng.uniform(x0, x1), rng.uniform(z0, z1))
    r = rng.uniform(1.3, 1.9)
    if free.contains(p.buffer(r)) and all(p.distance(Point(q[0], q[1])) > 6.4 for q in planters):
        planters.append((p.x, p.y, r))
# ---- Dừa, cây tán, bụi ----
palms, trees, shrubs = [], [], []
block = kiosk_area.buffer(1.6)


def scatter(poly, n, gap, others, avoid=None):
    out = []
    x0, z0, x1, z1 = poly.bounds
    pp = prep(poly)
    tries = 0
    while len(out) < n and tries < n * 60 + 60:
        tries += 1
        p = (rng.uniform(x0, x1), rng.uniform(z0, z1))
        if not pp.contains(Point(p)) or (avoid is not None and avoid.contains(Point(p))):
            continue
        if any((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 < gap * gap for q in others) or any((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 < gap * gap for q in out):
            continue
        out.append(p)
    return out


for b in beds:
    a = b["poly"].area
    inner = b["poly"].buffer(-0.7)
    if inner.is_empty:
        inner = b["poly"].buffer(-0.15)
    if b["trees"]:
        trees += scatter(b["poly"].buffer(-2.0), round(a * b["trees"]), 5.2, trees, block)
    if b["palms"]:
        palms += scatter(inner, max(1, round(a * b["palms"])), 3.0, palms + trees, block)
    if b["shrubs"]:
        hug = 0.15 if b["name"] in ("viền đài phun",) else 0.45
        s = b["poly"].buffer(-hug)
        if not s.is_empty:
            y = b["y"]
            shrubs += [(x, z, y) for x, z in scatter(s, round(a * b["shrubs"]), 0.95 if b["kind"] == "dense" else 1.6, [], block)]
for x, z, r in planters:
    n = rng.choice([2, 2, 3])
    t = rng.uniform(0, 360)
    palms += [at((x, z), r * 0.45, t + k * 360 / n) for k in range(n)]
    shrubs += [(*at((x, z), r * 0.62, t + 30 + k * 60), 0.0) for k in range(6)]
# Dừa ngoài đường biển thoáng: hàng cây trồng trong ô dọc hai phố trục (cây con chống cọc trên ảnh flycam)
street_trees = []
for way, side in (("way/1487179636", -1), ("way/1487179635", 1)):
    ls = LineString(ROAD[way]["points"])
    h = ROAD[way]["width"] / 2
    for s in np.arange(6, ls.length, 11.0):
        p, q = ls.interpolate(s), ls.interpolate(min(s + 0.5, ls.length))
        d = math.hypot(q.x - p.x, q.y - p.y) or 1
        n = (-(q.y - p.y) / d, (q.x - p.x) / d)
        for sg in (1, -1):
            c = Point(p.x + n[0] * (h + 1.5) * sg, p.y + n[1] * (h + 1.5) * sg)
            if not (X0 + 5 < c.x < X1 and Z0 + 5 < c.y < Z1) or c.x < -98:
                continue
            if roads_area.distance(c) < 1.2 or kiosk_area.distance(c) < 1.8 or any(b["poly"].distance(c) < 0.8 for b in beds) or any(c.distance(Point(a, b_)) < r + 1 for a, b_, r in planters):
                continue
            street_trees.append((c.x, c.y))
# ---- Đồ nhỏ ----
parasols = P2((225, 510), (665, 240), (640, 330), (450, 325), (315, 580), (520, 1000), (310, 1250), (300, 1375), (455, 1205), (915, 1195), (875, 1255), (1205, 1010)) + P3((445, 232), (705, 265))
straw = []  # hai hàng dù lá nâu chụm vào nhau trên lối dạo phía nam (Esri: 3 cụm; ảnh flycam c7)
for y0, y1, xa, xb in ((842, 1002, 1208, 1216), (1046, 1186, 1214, 1220), (1212, 1346, 1221, 1228)):
    y = y0
    while y < y1:
        t = (y - y0) / (y1 - y0)
        for sd in (-1, 1):
            straw.append(P6((xa + (xb - xa) * t + sd * 6.2, y + (5 if sd > 0 else 0)))[0])
        y += 12.5
booths = [(*P1((388, 455))[0], 0), (*P1((606, 838))[0], 1), (*P1((552, 872))[0], 2), (*P1((250, 545))[0], 3), (*P1((800, 640))[0], 1), (-24.5, -541.0, 0), (-9.0, -601.5, 2), (28.0, -541.5, 1), (-61.0, -603.5, 3), (-20.5, -527.0, 3), (3.0, -574.5, 0)]


def off_road(x, z, gap):
    """Đẩy đồ nhỏ ra khỏi lòng đường (đường đã mở rộng), giữ cách mép `gap` m."""
    p = Point(x, z)
    zone = roads_area.buffer(gap)
    if not zone.contains(p):
        return x, z
    q = nearest_points(zone.boundary, p)[0]
    print("đẩy khỏi lòng đường:", (round(x, 1), round(z, 1)), "->", (round(q.x, 1), round(q.y, 1)))
    return q.x, q.y


booths = [(*off_road(x, z, 1.9), c) for x, z, c in booths]
parasols = [off_road(x, z, 1.7) for x, z in parasols]
straw = [off_road(x, z, 0.6) for x, z in straw]
floods = [at(BOWL, 33.5, 35), at(BOWL, 33.5, 215), (22.5, -494.5), (72.5, -531.0), (-31.0, -571.0), (-78.0, -613.0)]
benches = [at(BOWL, 30.6, a) for a in range(15, 360, 30) if min(abs((a - s + 180) % 360 - 180) for s in BOWL_STAIRS) > 9]

# ---- Vẽ mặt nền ----
W, H = int((X1 - X0) / RES), int((Z1 - Z0) / RES)
k = SS / RES
img = {c: Image.new("L", (W * SS, H * SS), 0) for c in "RGBA"}
drw = {c: ImageDraw.Draw(i) for c, i in img.items()}


def paint(shape, r, g, b, a=255):
    if isinstance(shape, list):
        shape = Polygon(shape)
    if shape.is_empty:
        return
    if not shape.is_valid:
        shape = shape.buffer(0)
    for p in getattr(shape, "geoms", [shape]):
        if p.geom_type != "Polygon":
            continue
        rings = [p.exterior] + list(p.interiors)
        q = [[((x - X0) * k, (Z1 - z) * k) for x, z in ri.coords] for ri in rings]
        for c, v in zip("RGBA", (r, g, b, a)):
            if v is None:
                continue
            if len(q) == 1:
                drw[c].polygon(q[0], fill=v)
            else:  # có lỗ: vẽ qua mặt nạ
                m = Image.new("L", img[c].size, 0)
                dm = ImageDraw.Draw(m)
                dm.polygon(q[0], fill=255)
                for hole in q[1:]:
                    dm.polygon(hole, fill=0)
                img[c].paste(v, (0, 0), m)
                drw[c] = ImageDraw.Draw(img[c])


GREY, DARK, BRICK, PINK, TAN, LAWN, DENSE = (0, 0, 0), (0, 0, 0, 128), (255, 0, 0), (0, 255, 0), (255, 255, 0), (0, 0, 255), (255, 0, 255)
paint(AXIS_PAVE, *GREY)
paint(PROM_N, *BRICK)
paint(PROM_S, *BRICK)
# Ô đài phun: gạch nâu đỏ khắp nơi, mảng nền vàng cát quanh hai chòi phía bắc và phía nam (Esri)
paint(BLOCK_A, *BRICK)
paint(smooth(P1((478, 345), (520, 300), (560, 322), (625, 310), (690, 330), (715, 400), (690, 455), (640, 470), (590, 480), (540, 462), (500, 442), (476, 400))), *TAN)
paint(smooth(P1((560, 190), (640, 170), (655, 250), (650, 300), (600, 250))), *TAN)
paint(smooth(P1((395, 885), (450, 850), (500, 860), (480, 930), (420, 900), (370, 950), (330, 930))), *TAN)
paint(smooth(P1((770, 640), (820, 660), (930, 600), (940, 590), (820, 700), (760, 700))), *TAN)
# Vườn tròn: đĩa gạch, vành đá, lối đá xám; mảng gạch hồng quanh các chòi
paint(Point(GARDEN).buffer(7.4), *BRICK)
for r0, r1 in ((13.0, 13.7), (17.0, 17.4)):
    paint(Point(GARDEN).buffer(r1, 64).difference(Point(GARDEN).buffer(r0, 64)), *DARK)
paint(smooth(P2((190, 640), (300, 590), (350, 640), (345, 800), (380, 980), (300, 1010), (290, 900), (190, 860), (240, 790))), *PINK)
paint(smooth(P2((590, 1180), (760, 1190), (850, 1270), (790, 1320), (700, 1230))), *PINK)
# Lối ngang vườn tròn - sân: các dải gạch hồng / đá xám, viền đá sáng (Esri)
cr = LineString([(-33, -515), (0, -552), (22, -577)])
s = 4.0
for w, g in ((3.0, 4.5), (3.6, 4.2), (3.0, 7.5), (3.4, 5.0), (4.0, 5.5), (3.6, 9.0), (4.0, 6.0)):
    a, b = cr.interpolate(s), cr.interpolate(s + w)
    d = math.hypot(b.x - a.x, b.y - a.y)
    n = (-(b.y - a.y) / d * 9.5, (b.x - a.x) / d * 9.5)
    paint([(a.x - n[0], a.y - n[1]), (b.x - n[0], b.y - n[1]), (b.x + n[0], b.y + n[1]), (a.x + n[0], a.y + n[1])], *PINK)
    s += w + g
# Sân gạch lượn sóng (dải hồng, dải đá sẫm)
for pts, w, c in [
    (P3((165, 392), (200, 350), (225, 302), (275, 266), (340, 236), (410, 202), (475, 152), (560, 112), (640, 60)), 4.6, PINK),
    (P3((130, 300), (165, 240), (215, 205), (250, 165)), 4.2, PINK),
    (P3((192, 505), (250, 482), (310, 456), (350, 420), (392, 402), (440, 402)), 3.2, PINK),
    (P3((262, 572), (320, 548), (372, 500), (420, 470), (470, 470)), 3.0, PINK),
    (P3((600, 330), (660, 280), (740, 235), (800, 200)), 3.4, PINK),
    (P3((95, 332), (150, 302), (205, 272), (250, 236), (300, 206), (380, 166), (440, 110)), 1.7, DARK),
    (P3((150, 434), (195, 416), (218, 386), (226, 345), (246, 310), (292, 284)), 2.0, DARK),
    (P3((168, 464), (240, 450), (300, 426), (346, 392), (402, 372), (470, 330)), 2.3, DARK),
    (P3((272, 526), (325, 502), (355, 456), (380, 410), (420, 384), (480, 345), (560, 330)), 2.5, DARK)]:
    paint(LineString(curve(pts, 3)).buffer(w / 2, cap_style=2).intersection(BLOCK_C.union(BLOCK_B)), *c)
# Quảng trường quạt
paint(BLOCK_D, *BRICK)
paint(P5((205, 640), (240, 600), (300, 640), (330, 720), (345, 780), (350, 819), (205, 819)), *TAN)
paint(P5((0, 330), (60, 345), (100, 384), (160, 400), (205, 430), (200, 520), (240, 620), (205, 640), (150, 610), (60, 480), (0, 440)), *TAN)
paint(sector(FAN, 11.2, 44.8, -36, 114), *TAN)
for a in np.arange(-34, 112, 8.6):
    paint(sector(FAN, 21.0, 37.5 if 2 < a < 70 else 43.5, a, a + 7.2), *PINK)
paint(Point(FAN).buffer(10.9), *BRICK)
for a in (-1, 43, 90):  # ba lối đá xám cắt vành cỏ
    paint(sector(FAN, 10.9, 21.0, a - 3.4, a + 3.4), *GREY)
# Bồn cây
for b in beds:
    paint(b["poly"], *(LAWN if b["kind"] == "lawn" else DENSE))
for x, z, r in planters:
    paint(Point(x, z).buffer(r), *DENSE)
paint(canal, 0, 0, 0, 0)
paint(roads_area.difference(CROSS.difference(unary_union([LineString(NW), LineString(SE)]).buffer(5.6))).intersection(box(X0, Z0, X1, Z1)), 0, 0, 0, 0)  # lòng đường: đá xám của mặt đường
# Dải gạch đỏ băng qua hai phố trục gần các ngã tư (ảnh flycam: từng cặp dải)
out = Image.merge("RGBA", [img[c].resize((W, H), Image.BOX) for c in "RGBA"])
out.save(os.path.join(D, "xanh_axis.png"))

r2 = lambda pts: [[round(x, 2), round(z, 2)] for x, z in pts]
data = {
    "status": "ESTIMATED: vẽ trên ảnh Esri z18 + ảnh flycam công khai 06/2026; cây, bụi, dù, ghế, quầy nhỏ, đèn là TRANG TRÍ",
    "generator": "tools/xanh_axis.py",
    "png": {"west": X0, "north": Z1, "width": X1 - X0, "height": Z1 - Z0},
    "blocks": [r2(list(p.exterior.coords)[:-1]) for p in (CORE, BLOCK_A, BLOCK_B, BLOCK_C, BLOCK_D, PROM_N, PROM_S, *PARK)],
    "bowl": {"center": BOWL, **BOWL_R, "stairs": BOWL_STAIRS, "stair_width": 4.6, "depth": 1.9},
    "garden": {"center": GARDEN, "seats": SEATS, "gaps": LAWN_GAPS},
    "fan": {"center": FAN},
    "oval": {"a": r2([OVAL["a"]])[0], "b": r2([OVAL["b"]])[0], "r": OVAL["r"]},
    "jetty": JETTY,
    "beds": [{"ring": r2(list(b["poly"].simplify(0.06).exterior.coords)[:-1]), "kind": b["kind"], "kerb": b["kerb"], "y": b["y"], "name": b["name"]} for b in beds],
    "planters": [[round(v, 2) for v in p] for p in planters],
    "kiosks": [{**q, "ring": r2(q["ring"])} for q in KIOSKS],
    "replaces": ["way/1460535514", "way/1460535515", "imagery/esri-vivid-20260108/9"],
    "palms": r2(palms), "trees": r2(trees), "street_trees": r2(street_trees),
    "shrubs": [[round(x, 2), round(z, 2), y] for x, z, y in shrubs],
    "parasols": r2(parasols), "straw": r2(straw), "booths": [[round(x, 2), round(z, 2), int(c)] for x, z, c in booths], "floods": r2(floods), "benches": r2(benches),
}
from bed_shore import clip  # bồn cây dừng ở mép lối ven kênh
clip(data, json.load(open(os.path.join(D, "lakes.json"))))
json.dump(data, open(os.path.join(D, "xanh_axis.json"), "w"), ensure_ascii=False)
bad = [(a["id"], b["id"]) for i, a in enumerate(KIOSKS) for b in KIOSKS[i + 1:] if Polygon(a["ring"]).intersection(Polygon(b["ring"])).area > 0.3]
bad += [(q["id"], "đường") for q in KIOSKS if roads_area.intersection(Polygon(q["ring"])).area > 0.05]
print(f"Trục Xanh: {len(beds)} bồn, {len(planters)} bồn tròn, {len(KIOSKS)} chòi, {len(palms)} dừa, {len(trees)} cây tán, {len(shrubs)} bụi, {len(street_trees)} cây phố; chòi vướng: {bad}")
