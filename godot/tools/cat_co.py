"""Cát Cò 1-2-3: đường đi bộ ven biển, bậc thang, vách đá và mặt đất 1,25 m.

Vì sao: lưới đất 5 m và DEM 30 m không tả được một lối đi 2,4 m men vách đá, nên v25 đường nằm trên một dải đất giả,
gãy góc, treo ngoài mép vách, bậc thang rơi thẳng đứng. Ở đây mặt đất quanh bờ được giải lại trên lưới 1,25 m với các mốc:
đường bờ OSM, mặt cát, đường xe, và chính lối đi (tạo thềm phẳng dưới lối đi); đất liền phía trong giữ nguyên.

DỮ LIỆU:  tuyến OSM (way/173258534, 6273327xx), số bậc OSM (70, 86, 52), đường bờ OSM (public/.../cat-co.json).
          Mũi đá phía nam: lối đi vẽ lại theo ảnh vệ tinh Esri World Imagery (lệch OSM tối đa ~10 m), thấy rõ trên ảnh.
          Hồ bơi, sân quanh hồ, bệ bê tông đầu bãi Cát Cò 1, sân quay xe, chòi ngắm cảnh: vẽ từ ảnh Esri.
ESTIMATED: mọi cao độ (bậc cao 0,17 m x số bậc OSM; sân quay xe ~14,5 m khớp DEM), bề rộng lối đi (ảnh chụp ~2,4 m),
          hình khối vách đá. Kiểu lan can giả gỗ, kè đá, lan can trắng theo ảnh chụp công khai (xem data/cat_co_walk.json).
          Theo hai video người dùng gửi (chỉ xem khung hình): kè bê tông nghiêng và mỏm đá đầu bãi Cát Cò 1, tường biển và bậc xuống
          biển trước bãi nhỏ, chiếu nghỉ hình quạt đầu 86 bậc, đoạn đường mở rộng trước mũi đá, đoạn gạch đỏ xuống Cát Cò 3.
          Đá lộ trên sườn núi: tools/cat_co_rock.py (phân loại màu ảnh Esri).

  python3 tools/cat_co.py lines   # sau widen-roads.py, trước bake-roads.mjs: đưa tuyến vẽ lại vào focus_layers.json
  refine(...)                     # grade-ground.py gọi: trả mặt đất đã sửa và ghi cat_co_fine.*, cat_co_walk.json
"""
import json, os, sys
import numpy as np
from scipy import ndimage
import scipy.sparse as sp
from scipy.sparse.linalg import spsolve
import shapely
from shapely.geometry import LineString, Polygon, Point
from shapely.ops import unary_union
import cat_co_beach as cb  # ba bãi tắm đo trên ảnh Esri

here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
J = lambda n: json.load(open(os.path.join(here, n)))
SRC = os.path.join(here, "..", "..", "public", "data", "runtime-map", "cat-co.json")

W = lambda n: f"way/{n}:0"
CLIFF, STEP70, STEP86, STEP52, PROM, CC1, CC1A, CC1B, CC3E, CC3, STEPW = map(W, (
    173258534, 627332742, 627332743, 627332745, 627332744, 627332737, 627332735, 627332736, 627332749, 627332751, 627332750))
SKY = [W(1460512340), W(1460512341), W(1460512342), W(1460512343)]  # Cầu Mây trên cao: không san đất theo
WALK = [CLIFF, STEP70, STEP86, STEP52, PROM, CC1, CC1A, CC1B, CC3E, CC3, STEPW]
SKIP = set(WALK + SKY)

BAY, DECK, PATH3 = 14.5, 4.2, 3.0
BEACH = 3.2   # lối đi sau bãi Cát Cò 1
LOW = 1.9     # đỉnh tường biển trước bãi nhỏ, bệ thấp phía nam
STEP_K = "cc1-crest"  # bậc từ mỏm đá xuống mặt kè (thấy trong video; OSM không vẽ)
STEP_B = "cc1-small"  # bậc từ sân hồ bơi xuống bãi nhỏ (thấy trong video; OSM không vẽ)
RISER = 0.17
TOP86 = DECK + 86 * RISER   # 18,8 m
STRIKE = np.radians(158)       # hướng phiến đá ở mũi phía nam (ước theo video, 0 = bắc)
TOP52 = PATH3 + 52 * RISER  # 11,8 m
WIDTH = {CLIFF: 2.4, CC3E: 2.4, PROM: 3.0, CC1: 2.6, CC3: 3.0, CC1A: 2.0, CC1B: 2.0, STEP70: 3.2, STEP86: 2.4, STEP52: 2.2, STEPW: 2.0, STEP_K: 2.4, STEP_B: 3.0}

# Lối đi quanh mũi đá, chấm theo ảnh Esri z18 (tọa độ game). Đoạn bị tán cây che nối trơn theo hướng OSM.
TRACE = [(491, -1162), (499, -1173), (506, -1183.5), (510.8, -1196), (513.4, -1212), (516.3, -1235), (518.6, -1259), (522, -1278),
         (525.8, -1291.7), (530, -1305.8), (532.6, -1317), (533, -1328), (535, -1340), (540, -1350.5), (545, -1361), (552.5, -1370),
         (562, -1375.6), (570, -1380.6), (575.5, -1388), (578, -1398), (578.6, -1412), (578.2, -1427), (575.4, -1434),
         (569, -1437), (557, -1437), (548.6, -1435), (543, -1430.6), (537.6, -1425), (531.6, -1418.6), (524.6, -1416.2), (515, -1418),
         (503.3, -1423.3), (490, -1430), (478, -1433.2), (465, -1431.3), (452, -1426.8), (444.6, -1420.4), (438.6, -1410.6),
         (430, -1398), (420, -1384), (410, -1373)]
# Lối đi từ mỏm đá ra bãi Cát Cò 1: chạy trên đỉnh kè bê tông (Esri + video), OSM vẽ lệch vào trong ~8 m.
TRACE1 = [(531.07, -1071.77), (536, -1066.3), (541, -1060), (547.3, -1052.5), (552.8, -1043.5), (556.3, -1036), (560.5, -1028.5),
          (567.5, -1019.5), (577.46, -1011.42), (607.28, -999.4), (612.92, -1006.41)]
MOVED = {CLIFF: (TRACE, 7, 3), CC1: (TRACE1, 3, 2), CC1A: ([(556.3, -1036), (560.9, -1039.5)], 0, 6)}
LOOKOUT = [(537, -1349.5), (549.5, -1353), (549, -1360.5), (547, -1365), (540, -1361)]
BAY_RING = [(504, -1030), (509, -1027), (518, -1029.5), (528, -1032), (534.5, -1038), (536, -1046), (532.5, -1053.5), (526, -1058.5), (522.5, -1063), (517.5, -1062.5), (510.5, -1052), (504, -1043)]
REVET_TOP = [(537.6, -1067.7), (542.7, -1061.3), (549.0, -1053.7), (554.0, -1047.6)]  # mép trên kè bê tông nghiêng
REVET_TOE = [(543.2, -1075.8), (548.4, -1070.2), (554.0, -1063.8), (559.3, -1057.6)]  # chân kè
LEDGE = [(544.6, -1077.4), (549.9, -1071.6), (555.5, -1065.2), (561.0, -1058.8)]      # mép ngoài bờ thấp dưới chân kè
OUTER = [(521.5, -1082.8), (508, -1098), (493.5, -1113.8), (494.6, -1124), (495.7, -1134), (496.8, -1145), (494.5, -1151.5)]  # mặt biển của tường
TERRACE = [(490.6, -1112), (493.5, -1113.8), (494.6, -1124), (495.7, -1134), (496.8, -1145), (494.5, -1151.5), (490.6, -1151.5)]
GARDEN = [(441, -1084), (470, -1082), (479, -1074), (479, -1040), (496, -1026), (480, -1008), (462, -988), (433, -955), (413, -961), (391, -976),
          (375, -1003), (368, -1032), (371, -1064), (379, -1072), (387, -1100), (401, -1113), (425, -1127), (437, -1124)]  # lòng chảo khu nghỉ dưỡng (Esri)
TIER = [(482.7, -1050.2), (478.5, -1054.4), (476.8, -1060.4), (478.5, -1067.2), (482.7, -1071.1), (488.7, -1072.8), (497.2, -1072.3), (504.8, -1068.9), (510.5, -1063.5), (509.9, -1054.4), (503, -1047)]
POOL_DECK = [(513, -1078.8), (503.5, -1080), (492, -1080.5), (470, -1084.5), (447, -1088), (442.5, -1097), (439, -1124), (441, -1143), (455, -1147), (470, -1143), (488, -1147), (489.5, -1140), (489.5, -1097), (502, -1082.6)]
POOL = [(473.3, -1095), (480, -1100), (480.8, -1110), (477.5, -1121.7), (471.7, -1131.7), (461.7, -1136.7), (451.7, -1135.8), (444.2, -1130), (443.3, -1121.7), (448.3, -1111.7), (456.7, -1106.7), (465, -1100)]
POOL_ISLE = ((460.5, -1117), 5.0)
SAND3_W = cb.SAND3_W
HEADLAND = [(628, -950), (735, -950), (770, -975), (930, -1080), (930, -1250), (640, -1250)]
LEVELS = {  # nền nhà quanh Cát Cò (ESTIMATED, so độ cao giữa các công trình trong video): DEM 30 m ở đây lẫn ngọn cây và vách núi
    "way/1573793184": BAY, "overture/00f83304-d7a5-4fb5-9875-c35b79986797": DECK,
    "overture/19ded8f7-b9a4-4024-bea9-92678de4f5b0": DECK + 0.3, "overture/f313d396-c9f3-4e53-b5a9-636674460b7f": DECK + 1.0,
    "way/1275458584": BEACH + 0.4, "overture/e23957bd-b932-4298-9f9d-72aa27f52df8": 3.4, "way/1460512344": 12.0,
    "way/1275458585": 8.5, "way/1275458586": 11.0, "way/494166586": 17.0, "overture/4d919b35-698d-4ff0-a9b3-41e3d542b177": 11.5,
    "overture/d2a2a7cb-fe72-4119-ac9b-8ab332cfbdfb": 7.0, "overture/bcb00586-5118-4e0e-a243-a92661a87435": 10.0,
    "overture/9063683c-9d2a-4b47-8d60-792834da1d7d": 7.0, **cb.LEVELS}
# Nhà hàng tròn cạnh sân quay xe: dựng riêng theo ảnh (scripts/resort.gd), không tự san nền theo đường.
OWN = {"overture/8b6f4e20-178b-426f-901c-79eb1405f8b7", "overture/d98b4ce5-646f-4bca-927a-ecf5403d9437", "overture/07889f0c-0516-4846-acf9-7801595607e8", *cb.GONE}
# Mốc cao độ đường xe (way, x, z, m, trọng số): sân quay xe; đường xuống Cát Cò 2 tới sát bãi. DEM ở đây lẫn ngọn cây và nhà.
# Trong sân quay xe mặt đường nằm dưới mặt sân 8 cm: mép sân là một đường gọn, hai mặt không cắt nhau lởm chởm.
YARD = BAY - 0.08
PINS = [("way/62343796:0", 500, -1030.5, YARD, 40), ("way/62343796:0", 504, -1035, YARD, 60), ("way/62343796:0", 508, -1040, YARD, 60), ("way/62343796:0", 520, -1059, YARD, 40),
        ("way/62343795:0", 508, -1040, YARD, 60), ("way/62343795:0", 514, -1032, YARD, 60), ("way/62343795:0", 518.5, -1026.5, YARD, 60),
        ("way/1570362387:0", 647, -922, 21.5, 40), ("way/1570362387:0", 677, -923, 16.4, 40), ("way/1570362387:0", 693, -926, 13.4, 40),
        ("way/1570362387:0", 713, -929, 9.2, 40), ("way/1570362387:0", 724, -934, 6.8, 40), ("way/1570362387:0", 733, -938, 5.2, 60),
        ("way/1570362387:0", 739, -928, 4.8, 60), ("way/1570362387:0", 730, -922, 4.7, 60), ("way/1570362387:0", 722, -917, 4.7, 60)] + cb.PINS


def smooth(pts, r=6.0, ds=1.0):
    """Đường cong trơn qua các điểm (bo góc) rồi chia đều ds."""
    p = np.asarray(pts, float)
    ls = LineString(p)
    n = max(2, int(round(ls.length / 0.25)))
    q = np.array([ls.interpolate(t, normalized=True).coords[0] for t in np.linspace(0, 1, n + 1)])
    ends = q[[0, -1]].copy()
    s = r / 0.25 / 2.5
    k = int(4 * s) + 1
    pad = np.vstack([2 * q[0] - q[k:0:-1], q, 2 * q[-1] - q[-2:-k - 2:-1]]) if len(q) > k + 2 else q
    f = ndimage.gaussian_filter1d(pad, s, axis=0)
    q = f[k:-k] if len(pad) > len(q) else q
    q[[0, -1]] = ends
    ls = LineString(q)
    m = max(1, int(np.ceil(ls.length / ds)))
    return np.array([ls.interpolate(t, normalized=True).coords[0] for t in np.linspace(0, 1, m + 1)])


def arc(p):
    return np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]


def lines():
    L = J("focus_layers.json")
    for r in L["roads"]:
        if r["id"] not in SKIP:
            continue
        if r["id"] in WIDTH:
            r["width"] = WIDTH[r["id"]]
        if r["id"] in MOVED:
            r.setdefault("osmPoints", r["points"])
            pts, rad, ds = MOVED[r["id"]]
            r["points"] = [[round(a, 2), round(b, 2)] for a, b in (smooth(pts, rad, ds) if rad else pts)]
    json.dump(L, open(os.path.join(here, "focus_layers.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    F = J("focus.json")
    F["beaches"] = [b for b in F["beaches"] if not b["id"].startswith("cat-co-2")] + cb.beach_rings(L["catCo"]["coastline"])
    json.dump(F, open(os.path.join(here, "focus.json"), "w"), ensure_ascii=False, indent=1)
    cb.write()
    print("Cát Cò: đã đưa tuyến ven biển vẽ theo ảnh Esri vào focus_layers.json")


def build_walk(road_level):
    """Các đoạn lối đi nối tiếp nhau, mỗi điểm [x, z, y]. road_level(x, z) = mặt đường xe tại điểm."""
    osm = {r["id"]: r.get("osmPoints", r["points"]) for r in J("focus_layers.json")["roads"] if r["id"] in SKIP}
    segs = []

    def add(i, kind, p, y, **kw):
        segs.append({"id": i, "kind": kind, "width": WIDTH[i], "pts": np.c_[p, y], **kw})
        return segs[-1]

    def flight(i, pts, y0, y1, n, **kw):
        """Bậc thang: chiếu nghỉ ở các góc gãy, phần còn lại chia đều cho n bậc."""
        p = np.asarray(pts, float)
        s = arc(p)
        run = min(0.30, s[-1] / n * 0.98)
        rest = s[-1] - run * n
        u = np.diff(p, axis=0) / np.diff(s)[:, None]
        sharp = np.einsum("ij,ij->i", u[1:], u[:-1]) < 0.9  # chỉ góc rẽ thật (> 25 độ) mới có chiếu nghỉ
        corners = s[1:-1][sharp]
        lan = min(rest / len(corners), 2.6) if len(corners) else 0.0
        run = (s[-1] - lan * len(corners)) / n
        # vị trí mép từng bậc
        edges, pos, left = [0.0], 0.0, list(corners)
        for _ in range(n):
            pos += run
            if left and pos >= left[0] - lan / 2:
                left.pop(0)
                pos += lan
            edges.append(pos)
        edges = np.array(edges) * s[-1] / edges[-1]
        ls = LineString(p)
        t = np.unique(np.r_[np.linspace(0, s[-1], int(s[-1] / 0.5) + 2), s])
        q = np.array([ls.interpolate(v).coords[0] for v in t])
        ys = np.interp(t, edges, np.linspace(y0, y1, n + 1))
        g = add(i, "steps", q, ys, count=n, **kw)
        g["edges"] = edges
        return g

    cliff = smooth(TRACE, 7, 0.25)
    s = arc(cliff)
    # 86 bậc cần khoảng 25 m chạy ngang, OSM chỉ vẽ 12 m: bậc nối dài lên đầu đường men vách.
    top = 86 * 0.29 - 12.04
    k = int(np.searchsorted(s, top))
    flight(STEP86, np.vstack([osm[STEP86], cliff[k // 2], cliff[k]]), DECK, TOP86, 86, rail="log2")
    def lead(pts, d=1.4):
        """Tách d mét đầu của cầu thang làm chiếu bằng nối vào lối đi trước (chỗ rẽ gấp, mặt lối đi trùm lên bậc)."""
        ls = LineString(pts)
        cut = shapely.ops.substring(ls, 0, d), shapely.ops.substring(ls, d, ls.length)
        return [np.array(c.coords) for c in cut]

    # Đoạn gạch đỏ thẳng cuối đường đã có bậc (video): 52 bậc bắt đầu sớm hơn OSM 7 m để đủ chỗ cho chiếu nghỉ ở góc.
    tail = smooth(osm[CC3E], 4, 0.25)
    k7 = int(np.searchsorted(arc(tail), arc(tail)[-1] - 7.0))
    steps52 = np.vstack([tail[k7], tail[-1], osm[STEP52][1:]])
    flatw, stepsw = lead(osm[STEPW])
    rest = resample(np.vstack([cliff[k:], tail[1:k7 + 1]]), 1.0)
    t = np.linspace(0, 1, len(rest))
    g = add(CLIFF, "path", rest, TOP86 + (TOP52 - TOP86) * np.interp(t, [0, 0.04, 0.96, 1], [0, 0.02, 0.98, 1]), rail="log", rock=1)
    s = arc(rest)
    w = np.full(len(rest), WIDTH[CLIFF])
    w += 3.6 * np.interp(s, [0, 1.0, 5.0, 8.0], [0, 0.7, 1, 0])  # chiếu nghỉ hình quạt đầu bậc (video)
    a, b = [s[np.hypot(rest[:, 0] - x, rest[:, 1] - z).argmin()] for x, z in ((498.5, -1425), (485, -1431.5))]
    w += 2.2 * np.interp(s, [a - 2, a, b, b + 2], [0, 1, 1, 0])  # đoạn mở rộng trước mũi đá (video)
    g["w"] = w
    g["brick"] = float(s[-1] - 40)  # 40 m cuối về phía Cát Cò 3 lát gạch đỏ (video)
    flight(STEP52, steps52, TOP52, PATH3, 52, rail="log2", brick=0.0)
    add(CC3, "path", *(lambda q: (q, np.full(len(q), PATH3)))(resample(np.vstack([smooth(osm[CC3], 4), flatw[1:]]), 1.0)), rail="")
    y = road_level(*osm[STEPW][-1])
    flight(STEPW, stepsw, PATH3, y, int(round((y - PATH3) / RISER)), rail="log2")
    g = flight(STEP70, osm[STEP70], BAY, DECK, 70, rail="log", batter=0.22)
    q = g["pts"]
    crest = float(q[np.hypot(q[:, 0] - TRACE1[0][0], q[:, 1] - TRACE1[0][1]).argmin(), 2])
    p = smooth(TRACE1, 3, 0.5)
    s = arc(p)
    n = 18
    k0 = int(np.searchsorted(s, WIDTH[STEP70] / 2 - 0.1))  # bắt đầu từ mép chiếu nghỉ của cầu thang chính
    k = int(np.searchsorted(s, s[k0] + n * 0.30))
    y0 = crest - n * RISER
    flight(STEP_K, [p[k0], p[(k0 + k) // 2], p[k]], crest, y0, n, rail="log")
    p, s = p[k:], s[k:] - s[k]
    a, b = [s[np.hypot(p[:, 0] - x, p[:, 1] - z).argmin()] for x, z in ((554, -1041), (567.5, -1019.5))]
    ys = np.interp(s, [0, a, b, s[-1] - 8, s[-1]], [y0, 4.5, BEACH, BEACH, 2.4])
    add(CC1, "path", p, ys, rail="")
    for i, x, z in ((CC1A, *MOVED[CC1A][0][0]), (CC1B, *osm[CC1B][0])):
        ya = float(ys[np.hypot(p[:, 0] - x, p[:, 1] - z).argmin()])
        q = np.asarray(MOVED[i][0] if i in MOVED else osm[i], float)
        q[0] += (q[1] - q[0]) / np.hypot(*(q[1] - q[0])) * (WIDTH[CC1] / 2 - 0.1)
        flight(i, q, ya, 2.0, int(np.ceil((ya - 2.0) / RISER)), rail="")
    p = smooth(osm[PROM], 5)
    g = add(PROM, "path", p, np.full(len(p), DECK), rail="white", sett=1)
    # Bậc từ sân xuống bãi nhỏ, ngang chỗ hở của lan can trắng.
    m = np.array([497.5, -1088.5]); d = np.array([0.77, -0.64])
    c = p[np.hypot(p[:, 0] - m[0], p[:, 1] - m[1]).argmin()] + d * (WIDTH[PROM] / 2 - 0.1)
    flight(STEP_B, [c, c + d * 4.8], DECK, 1.6, 16, rail="")
    g["gate"] = [round(float(v), 2) for v in c]
    return segs


def resample(p, ds):
    ls = LineString(p)
    m = max(1, int(np.ceil(ls.length / ds)))
    return np.array([ls.interpolate(t, normalized=True).coords[0] for t in np.linspace(0, 1, m + 1)])


def noise(shape, scale, rng):
    n = ndimage.gaussian_filter(rng.standard_normal(shape), scale, mode="nearest")
    return n / n.std()


SUB = 4
# +1: biển ở bên trái hướng đi của tuyến (tọa độ game)
SEA_SIDE = {}
SMALL = "unnamed-1274769686"


def crest_path(segs, p):
    q = next(s for s in segs if s["id"] == CC1)["pts"]
    return float(q[np.hypot(q[:, 0] - p[0], q[:, 1] - p[1]).argmin(), 2])


def seaside(segs, gx, gz, shore, dmin):
    """Nút nằm phía biển của lối đi gần nhất (gần bờ hơn chính lối đi)."""
    best, near = np.full(gx.shape, np.inf), np.full(gx.shape, -1e9)
    m = dmin < 7
    x0, zt, r = gx[0, 0], gz[0, 0], gx[0, 1] - gx[0, 0]
    for s in segs:
        p = s["pts"]
        ps = ndimage.map_coordinates(shore, [(zt - p[:, 1]) / r, (p[:, 0] - x0) / r], order=1, mode="nearest")
        d = np.hypot(gx[m][:, None] - p[None, :, 0], gz[m][:, None] - p[None, :, 1])
        k = d.argmin(1)
        q = d[np.arange(len(k)), k]
        b = best[m]; n = near[m]
        t = q < b
        b[t] = q[t]; n[t] = ps[k[t]]
        best[m] = b; near[m] = n
    return shore < near - 0.3


def refine(F, G, fixed, sea, sink, sand):
    """G: mặt nền 5 m; fixed: nút lưới của đường xe, sân, nhà. Trả về (G mới, mặt nạ nút đã sửa)."""
    step, X0, ZT = F["step"], F["x0"], F["zTop"]
    i0, i1 = int((152 - X0) / step) + 1, int((932 - X0) / step)
    j0, j1 = int((ZT + 745) / step) + 1, int((ZT + 1478) / step)
    ni, nj = i1 - i0, j1 - j0
    r = step / SUB
    x0, zt = X0 + i0 * step, ZT - j0 * step
    gx, gz = np.meshgrid(x0 + np.arange(ni * SUB + 1) * r, zt - np.arange(nj * SUB + 1) * r)
    sh = gx.shape
    P = shapely.points(gx, gz)
    sub = G[j0:j1 + 1, i0:i1 + 1]
    crd = np.meshgrid(np.arange(nj * SUB + 1) / SUB, np.arange(ni * SUB + 1) / SUB, indexing="ij")
    T = ndimage.map_coordinates(sub, crd, order=1)
    # Mũi đá phía đông Cát Cò 1: DEM 30 m bỏ sót (biển hoặc ~0 m), ảnh chụp và Esri cho thấy sống núi có rừng.
    # Dựng sống núi thoải theo khoảng cách tới bờ, dốc như trong video, cao nhất ~40 m (ESTIMATED).
    head = shapely.contains_xy(Polygon(HEADLAND), gx, gz)
    man = J("manifest.json")["terrain"]
    dem = np.fromfile(os.path.join(here, "elevation.f32"), "<f4").reshape(man["height"], man["width"]).astype(float)
    dem = np.where(dem > -999, dem, 0)
    dem = ndimage.map_coordinates(dem, [(man["origin"][1] - gz) / 30 - 0.5, (gx - man["origin"][0]) / 30 - 0.5], order=1)
    bil = lambda x, z: float(ndimage.map_coordinates(G, [[(ZT - z) / step], [(x - X0) / step]], order=1)[0])

    # ---- khoảng cách có dấu tới bờ (dương = đất) ----
    C = json.load(open(SRC))
    so = C["shore"]
    sd5 = np.array(so["signedDistance"], float).reshape(so["rows"], so["cols"])
    sgn = ndimage.map_coordinates(sd5, [(so["origin"][1] - gz) / so["step"], (gx - so["origin"][0]) / so["step"]], order=1, mode="nearest")
    coast = unary_union([LineString(c["points"]) for c in C["coastline"]])
    d = shapely.distance(coast, P)
    shore = np.where(np.abs(sgn) > 6, np.sign(sgn) * np.maximum(d, 1), np.where(sgn >= 0, d, -d))
    beaches = F["beaches"]
    seaward = {}
    for b in beaches:
        ring = b["polygon"]
        n = len(ring)
        seaward[b["id"]] = unary_union([LineString([ring[k], ring[(k + 1) % n]]) for k in range(n) if b["seaward"][k]])
    # ---- mốc cố định ----
    H = np.full(sh, np.nan)
    land = shore > 0
    H[~land] = -0.35 - np.minimum(-shore[~land], 60) * 0.09
    level = np.where(land, 1, 2)
    fx5 = fixed[j0:j1 + 1, i0:i1 + 1]
    keep = ndimage.map_coordinates(fx5.astype(float), crd, order=1) > 0.999
    segs = build_walk(bil)
    walk = unary_union([LineString(s["pts"][:, :2]) for s in segs])
    dw = shapely.distance(walk, P)
    street = keep & land
    keep &= (dw > 3.2) & land
    H[keep] = T[keep]
    bay = next(s for s in segs if s["id"] == STEP70)["pts"]
    bay = Polygon(BAY_RING).difference(LineString(bay[:, :2]).buffer(WIDTH[STEP70] / 2 + 0.02, cap_style="flat"))  # khoét lối cầu thang
    bay = max(bay.geoms, key=lambda q: q.area) if bay.geom_type == "MultiPolygon" else bay
    quay3 = Polygon(cb.QUAY3 + list(LineString(cb.QUAY3).parallel_offset(cb.QUAY3_W, "right").coords)[::1 if LineString(cb.QUAY3).parallel_offset(cb.QUAY3_W, "right").coords[0][1] < -1390 else -1]).buffer(0)
    polys = [(Polygon(TIER), 7.2), (bay, BAY), (Polygon(POOL_DECK).buffer(0), DECK), (Polygon(TERRACE), LOW),
             (Polygon(cb.GARDEN1), cb.GARDEN1_Y),
             # Sau tường: đất chỉ đắp từ 2,3 m trở vào, phần dưới lối đi để thấp nên không trồi ra trước mặt tường.
             (Polygon(cb.TERRACE3).difference(LineString([(333, -1330.5), (312, -1327.5), (285, -1325.3), (250, -1325)] + cb.WALL3).buffer(2.9)), PATH3),
             (quay3.difference(LineString(cb.QUAY3).buffer(2.2)), PATH3)]
    deck2 = Polygon(cb.DECK2_RING).buffer(0)
    brim2 = LineString(list(deck2.exterior.coords))
    sands = np.zeros(sh, bool)
    for b in beaches:
        m = shapely.contains_xy(Polygon(b["polygon"]).buffer(1.5), gx, gz)
        if b["id"] == "cat-co-3":
            m |= shapely.contains_xy(Polygon(SAND3_W).buffer(1.5), gx, gz)
        e = unary_union([seaward[b["id"]], coast]) if b["id"] == "cat-co-3" else seaward[b["id"]]
        m &= land
        two = b["id"].startswith("cat-co-2")
        if two:
            m &= ~keep  # đường xe xuống sát bãi: giữ mặt đường
        H[m] = np.minimum(cb.DECK2 - 0.2, 0.1 + shapely.distance(e, P[m]) / 11) if two else np.minimum(2.2, 0.1 + shapely.distance(e, P[m]) / 14)
        if b["id"] == SMALL:  # bãi nhỏ nằm sau tường biển: mặt cát gần phẳng
            H[m] = 1.55 + 0.02 * np.minimum(shapely.distance(e, P[m]), 10)
        sands |= m
    keep &= ~sands
    deck_mask = np.zeros(sh, bool)
    for poly, y in polys:
        m = shapely.contains_xy(poly.buffer(0.6), gx, gz)
        H[m] = y - (0.1 if y != DECK else 0.06)
        deck_mask |= m
        sands &= ~m
    m = shapely.contains_xy(deck2.buffer(0.6), gx, gz)
    H[m] = cb.DECK2 - 0.1
    low2 = (shapely.distance(brim2, P) < 1.5) & (shore < 7)  # sát biển là tường đứng: đất dưới mép sân hạ thấp
    H[low2 & m] = 0.35
    deck_mask |= m
    sands &= ~(m & (shapely.contains_xy(deck2, gx, gz) | low2))
    # Chân kè cong phía tây và tường thấp Cát Cò 3: cát chạy vào tới dưới mép tường.
    e3 = unary_union([seaward["cat-co-3"], coast])
    m = (shapely.distance(LineString(cb.QUAY3), P) < 2.2) & np.isnan(H)
    H[m] = np.where(land[m], np.minimum(1.9, 0.1 + shapely.distance(e3, P[m]) / 14), -0.6)
    sands |= m & (gz > -1377) & land
    # Kè bê tông nghiêng: đất hạ dưới mặt kè, mặt kè dựng ở scripts/cat_co_walk.gd.
    top, toe = LineString(REVET_TOP), LineString(REVET_TOE)
    ytop = np.interp(np.array([0, 1, 2, 3]), [0, 3], [crest_path(segs, REVET_TOP[0]) - 0.02, crest_path(segs, REVET_TOP[3]) - 0.02])
    revet = Polygon(REVET_TOP + REVET_TOE[::-1])
    m = shapely.contains_xy(revet.buffer(0.4), gx, gz)
    a, b = shapely.distance(top, P[m]), shapely.distance(toe, P[m])
    H[m] = 1.1 + (np.interp(gx[m], [p[0] for p in REVET_TOP], ytop) - 1.1) * b / np.maximum(a + b, 0.01) - 0.55
    deck_mask |= m
    m2 = shapely.contains_xy(Polygon(REVET_TOE + LEDGE[::-1]).buffer(0.3), gx, gz) & ~m
    H[m2] = 0.7
    deck_mask |= m2
    sands &= ~deck_mask
    m = shapely.contains_xy(Polygon(POOL).buffer(-0.4), gx, gz)
    H[m] = DECK - 1.6  # lòng hồ bơi
    for ring, deep in ((cb.LAGOON, 1.5), (cb.POND, 0.9), (cb.SPLASH, 0.5), (cb.POOL3, 1.5)):
        m = shapely.contains_xy(Polygon(ring).buffer(0.2 if ring is not cb.POOL3 else 0.2), gx, gz)
        H[m] = (cb.DECK2 if ring is not cb.POOL3 else PATH3) - deep
        deck_mask |= m
    for s in segs:  # biển ở bên nào của lối đi
        if s["id"] in (PROM, CC1, CC3, STEP70):
            p = s["pts"]
            p = {PROM: p, CC1: p[: len(p) // 3], CC3: p, STEP70: p[-len(p) // 3:]}[s["id"]]
            tg = np.gradient(p[:, :2], axis=0)
            nrm = np.c_[-tg[:, 1], tg[:, 0]]
            look = lambda k: ndimage.map_coordinates(shore, [(zt - p[:, 1] - k * nrm[:, 1]) / r, (p[:, 0] + k * nrm[:, 0] - x0) / r], order=1, mode="nearest").sum()
            SEA_SIDE[s["id"]] = -1 if look(6) > look(-6) else 1
    lo = Polygon(LOOKOUT)
    bench = np.zeros(sh, bool)
    ypath = np.full(sh, np.nan)
    dmin = np.full(sh, np.inf)
    for s in segs:
        p = s["pts"]
        near = dw < 7
        ii = np.argwhere(near)
        dd = np.hypot(gx[near][:, None] - p[None, :, 0], gz[near][:, None] - p[None, :, 1])
        kk = dd.argmin(1)
        dist = dd[np.arange(len(kk)), kk]
        q = dist < dmin[near]
        t = dmin[near]; t[q] = dist[q]; dmin[near] = t
        yy = ypath[near]; yy[q] = p[kk[q], 2]; ypath[near] = yy
        half = (s["w"][kk] if "w" in s else s["width"]) / 2 + 1.3  # mọi ô lưới chạm mặt lối đi đều phẳng: đất không trồi lên mép đường
        b = np.zeros(sh, bool); b[near] = dist < half
        b &= dmin >= np.where(b, 0, 0)
        if s["id"] in (STEP_B, CC1A, CC1B):  # cầu thang xuống cát: hai bên là thành bậc, đất không đắp theo
            half = 0.6
            b[near] = dist < half
        if s["id"] in SEA_SIDE:  # phía biển là tường/kè dựng đứng: đất dưới mép lối đi hạ sẵn, không trồi ra trước tường
            tg = np.gradient(p[:, :2], axis=0)[kk]
            tg /= np.hypot(*tg.T)[:, None]
            o = (-tg[:, 1] * (gx[near] - p[kk, 0]) + tg[:, 0] * (gz[near] - p[kk, 1])) * SEA_SIDE[s["id"]]
            cut = (o > s["width"] / 2 - 1.25) & (dist < half)
            if s["id"] == CC1:
                cut &= p[kk, 0] < 606
            if s["id"] == STEP70:
                cut &= p[kk, 2] < 6.5
            b[near] &= ~cut
        for e, t in ((0, p[0] - p[1]), (len(p) - 1, p[-1] - p[-2])):  # quá đầu lối đi là mặt đường xe: giữ nguyên, không hạ theo bậc
            b[near] &= ~(street[near] & (kk == e) & ((gx[near] - p[e, 0]) * t[0] + (gz[near] - p[e, 1]) * t[1] > 0))
        yb = np.full(sh, np.inf); yb[near] = p[kk, 2] - (0.30 if s["kind"] == "steps" else 0.10)
        H[b] = np.where(bench[b], np.minimum(H[b], yb[b]), yb[b])  # chỗ hai lối đi kề nhau: đất theo lối thấp hơn
        bench |= b
    e, t = (lambda p: (p[-1], p[-1] - p[-2]))(next(s for s in segs if s["id"] == "way/627332750:0")["pts"])
    m = (np.hypot(gx - e[0], gz - e[1]) < 4.5) & ((gx - e[0]) * t[0] + (gz - e[1]) * t[1] > -0.3)
    H[m] = e[2] - 0.03  # đầu trên cầu thang Cát Cò 3 nối bằng mặt đường xe
    keep |= m
    m = street & ~bench & ~deck_mask & ~sands & np.isnan(H)
    H[m] = T[m]
    keep |= m
    m = shapely.contains_xy(lo.buffer(0.6), gx, gz)
    yl = segs[1]["pts"][np.hypot(segs[1]["pts"][:, 0] - 543, segs[1]["pts"][:, 1] + 1357).argmin(), 2]
    H[m] = yl - 0.1
    bench |= m
    # Sườn phía biển của đường men vách: thoải và có bụi cây gần lối đi, dựng đứng ở mép nước (hai video).
    g = next(s for s in segs if s["id"] == CLIFF)
    dc = shapely.distance(LineString(g["pts"][:, :2]), P)
    t = shore / np.maximum(shore + dc, 0.1)
    lip = land & (dc < 26) & (np.abs(dc - dw) < 0.01)
    tree = shapely.STRtree(shapely.points(g["pts"][:, :2]))
    k = tree.nearest(P[lip])
    ps = ndimage.map_coordinates(shore, [(zt - g["pts"][:, 1]) / r, (g["pts"][:, 0] - x0) / r], order=1, mode="nearest")
    lip[lip] = shore[lip] < ps[k] - 0.3
    k = tree.nearest(P[lip])
    lip_y = np.full(sh, np.nan)
    lip_y[lip] = g["pts"][k, 2] * (1 - (1 - np.clip(t[lip], 0, 1)) ** 2.7) - 0.25
    m = lip & np.isnan(H)
    H[m] = lip_y[m]
    lips = m
    # Cát chạy tới tận chân kè của lối đi sau bãi.
    toe = ~bench & ~deck_mask & ~sands & land & (dw < 7) & (ndimage.distance_transform_edt(~sands) * r < 6) & ~keep
    i_s = ndimage.distance_transform_edt(~sands | bench, return_distances=False, return_indices=True)
    low = toe & (np.nan_to_num(ypath, nan=99) > np.nan_to_num(H[tuple(i_s)], nan=99) + 0.25) & (np.nan_to_num(ypath, nan=99) < 6)
    low &= seaside(segs, gx, gz, shore, dmin)
    H[low] = H[tuple(i_s)][low]
    sands |= low
    sands &= ~bench
    border = np.zeros(sh, bool); border[[0, -1]] = True; border[:, [0, -1]] = True
    H[border] = T[border]
    fixedf = ~np.isnan(H)
    garden = shapely.contains_xy(Polygon(GARDEN), gx, gz) & ~fixedf

    # ---- giải mặt đất: trơn gần bờ/lối đi, bám đất cũ ở xa ----
    far = np.minimum(shore, dw)
    trust = np.clip((far - 16) / 26, 0, 1) ** 2 * (r / 7.0) ** 2
    back = ndimage.distance_transform_edt(~(keep | sands)) * r  # cách đường, nhà, bãi: núi dốc đều về mọi phía
    ridge = 52 * (1 - np.exp(-np.minimum(np.maximum(shore, 0), back) * 1.25 / 52))
    T = np.where(head, np.maximum(np.maximum(T, dem), ridge), T)
    trust = np.where(head, np.maximum(trust, np.clip((np.minimum(shore, dw) - 5) / 8, 0, 1) * (r / 5.0) ** 2), trust)
    # Vườn khu nghỉ dưỡng: thoải từ sân hồ bơi lên chân dãy khách sạn (video), không theo ngọn cây trong DEM.
    T = np.where(garden, 5.0 + 6.0 * np.clip((shapely.distance(Polygon(POOL_DECK).buffer(0), P) - 8) / 70, 0, 1) + 6.0 * np.clip((gz + 1020) / 45, 0, 1), T)
    trust = np.where(garden, 0.25, trust)
    idx = np.arange(gx.size).reshape(sh)
    free = ~fixedf.ravel()
    e = np.r_[idx[:, :-1].ravel(), idx[:-1].ravel()]
    f = np.r_[idx[:, 1:].ravel(), idx[1:].ravel()]
    A = sp.coo_matrix((np.ones(len(e)), (e, f)), (gx.size,) * 2)
    A = (A + A.T).tocsr()
    M = sp.diags(np.asarray(A.sum(1)).ravel() + trust.ravel()) - A
    h = np.where(fixedf, H, 0).ravel()
    rhs = (trust * T).ravel()[free] - M[free][:, ~free] @ h[~free]
    h[free] = spsolve(M[free][:, free].tocsc(), rhs, permc_spec="MMD_AT_PLUS_A")
    H = h.reshape(sh)

    # ---- vách đá vôi ----
    rng = np.random.default_rng(173258534)
    n1, n2, n3 = noise(sh, 7 / r / 2, rng), noise(sh, 2.6 / r / 2, rng), noise(sh, 0.6, rng)
    # Đá phân phiến dựng đứng, chạy dài theo một hướng (video): nhiễu kéo dài theo đường phương, hẹp theo chiều ngang.
    su, sv = np.sin(STRIKE), np.cos(STRIKE)
    along, across = gx * su + gz * sv, gx * sv - gz * su
    fold = ndimage.map_coordinates(noise((400, 400), 1.0, rng), [(across / 1.9) % 399, (along / 7.5) % 399], order=1)
    ridge = 1 - np.abs(n2)
    loose = ~(keep | sands | bench | deck_mask | border) & land & ~garden
    dfix = ndimage.distance_transform_edt(loose) * r        # cách mốc phẳng gần nhất
    # Taluy phía núi: gờ đá thấp rồi dốc lên, đá lộ từng mảng.
    wall_h = np.clip(1.7 + 1.1 * n1 + 0.7 * n2, 0.4, 4.2)
    inner = loose & ~lips & (dmin < 7) & np.isfinite(dmin) & (H > ypath + 0.05)
    up = np.clip((dfix - 0.2) / 1.6, 0, 1)
    H = np.where(inner, np.maximum(H, ypath + wall_h * up * np.clip((7 - dmin) / 1.5, 0, 1)), H)
    gy, gx_ = np.gradient(ndimage.gaussian_filter(H, 1.2), r)
    slope = np.hypot(gy, gx_)
    top = np.where(np.isfinite(lip_y), 0.62 * np.nan_to_num(g["pts"][:, 2].mean()), 8.0)
    hi = top + 2.4 * n1 + 1.3 * n2                               # phía dưới: đá trơ sóng đánh, phía trên: bụi cây
    low_rock = 1 / (1 + np.exp((H - hi) / 0.8))
    steep = np.clip((slope - 0.95 + 0.12 * n2) / 0.35, 0, 1) * np.clip((14 + 4 * n1 - H) / 4, 0.0, 1)
    band = np.clip((34 - np.minimum(shore, dw * 1.6)) / 10, 0, 1)
    rocky = np.clip(np.maximum(low_rock * np.clip((slope - 0.12) / 0.2, 0, 1), steep), 0, 1) * band * loose
    rocky = np.where(inner & (dfix < 4), np.maximum(rocky, np.clip((slope - 0.5) / 0.4 + 0.3 * n1, 0, 1)), rocky)
    if os.path.exists(os.path.join(here, "cat_co_rock.u8")):
        m = J("cat_co_rock.json")
        sat = np.fromfile(os.path.join(here, "cat_co_rock.u8"), "u1").reshape(m["nz"], m["nx"]) / 255.0
        sat = ndimage.map_coordinates(sat, [(m["zTop"] - gz) / m["step"] - 0.5, (gx - m["x0"]) / m["step"] - 0.5], order=1)
        rocky = np.where(loose & (ndimage.distance_transform_edt(~keep) * r > 7), np.maximum(rocky, np.clip(sat * 1.6 + 0.12 * n3, 0, 1) * (sat > 0.12)), rocky)
    amp = np.clip(dfix / 3.5, 0, 1) * rocky
    H = H + amp * (0.35 * n3 + 0.75 * fold + 0.5 * (ridge - 0.35) + 0.3 * n1)
    # Mép nước: khối đá lô nhô chứ không phải vệt cỏ chạm biển.
    off_sand = ndimage.distance_transform_edt(~sands) * r > 5
    edge = loose & (shore < 5) & ~sands & off_sand
    H = np.where(edge, np.maximum(H, 0.5 + 0.7 * np.clip(shore, 0, 2) + 0.5 * n3), H)
    H = np.where(loose, np.maximum(H, 0.15), H)
    rocky = np.where(edge | (~land & (shore > -6) & off_sand & ~deck_mask), 1, rocky)
    # Quanh kè, mỏm đá, chân cầu thang và tường biển: đá, không phải cỏ. Mép đất dốc sát lối đi cũng là đá.
    stone = [LineString(REVET_TOP + REVET_TOE), LineString(OUTER)] + [LineString(s["pts"][:, :2]) for s in segs if s["id"] in (STEP70, STEP_K, STEPW)]
    quay = ~sands & ~garden & (shapely.distance(unary_union(stone), P) < 8) & ~shapely.contains_xy(Polygon(POOL_DECK).buffer(1), gx, gz)
    rocky = np.where(quay, 1, rocky)
    rocky = np.where(bench & ~sands & (dw > 0.8), 1, rocky)
    # Thềm dù lá Cát Cò 3: cát dưới hàng dù, cỏ dưới hàng dừa, không lộ đá; vườn dừa Cát Cò 1 là cỏ.
    t3 = Polygon(cb.TERRACE3)
    m = shapely.contains_xy(t3, gx, gz) | shapely.contains_xy(Polygon(cb.GARDEN1), gx, gz)
    rocky = np.where(m, 0, rocky)
    sands |= shapely.contains_xy(t3, gx, gz) & (shapely.distance(LineString([(333, -1330.5), (312, -1327.5), (285, -1325.3), (250, -1325)] + cb.WALL3), P) < 8.5)

    # ---- ô 5 m cần chi tiết ----
    G = G.copy()
    changed = np.zeros(G.shape, bool)
    c = H[::SUB, ::SUB]
    inside = np.zeros(c.shape, bool); inside[1:-1, 1:-1] = True
    G[j0:j1 + 1, i0:i1 + 1] = np.where(inside, c, sub)
    changed[j0:j1 + 1, i0:i1 + 1] = inside & (np.abs(c - sub) > 0.01)
    c = G[j0:j1 + 1, i0:i1 + 1]
    u, v = np.meshgrid(np.arange(SUB + 1) / SUB, np.arange(SUB + 1) / SUB)
    cells = np.zeros((nj, ni), bool)
    soft = np.minimum(dw, np.where(land, shore, np.maximum(-shore * 2.5, 0)))
    for j in range(nj):
        for i in range(ni):
            a, b, q, w = c[j, i], c[j, i + 1], c[j + 1, i], c[j + 1, i + 1]
            tri = np.where(u + v <= 1, a + (b - a) * u + (q - a) * v, w + (q - w) * (1 - u) + (b - w) * (1 - v))
            blk = H[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1]
            # Xa lối đi và mép nước, sườn núi đã có cây che: chỉ chia nhỏ chỗ lưới 5 m lệch rõ.
            tol = 0.12 if soft[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1].min() < 14 else 0.55
            cells[j, i] = blk.max() > -1.2 and (np.abs(blk - tri).max() > tol)
    near = (dw < 5) | (np.abs(shore) < 4) | (shapely.distance(unary_union([p for p, _ in polys] + [revet]), P) < 4)
    for j, i in np.argwhere(~cells):
        if near[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1].any():
            cells[j, i] = H[j * SUB:(j + 1) * SUB + 1, i * SUB:(i + 1) * SUB + 1].max() > -1.2
    cells[[0, -1]] = False; cells[:, [0, -1]] = False
    # Cạnh giáp ô thường: nội suy thẳng để không hở.
    lin = np.arange(SUB + 1) / SUB
    for j, i in np.argwhere(cells):
        J0, I0 = j * SUB, i * SUB
        for dj, di, s in ((-1, 0, np.s_[J0, I0:I0 + SUB + 1]), (1, 0, np.s_[J0 + SUB, I0:I0 + SUB + 1]),
                          (0, -1, np.s_[J0:J0 + SUB + 1, I0]), (0, 1, np.s_[J0:J0 + SUB + 1, I0 + SUB])):
            if not cells[j + dj, i + di]:
                e = H[s]
                H[s] = e[0] * (1 - lin) + e[-1] * lin
    H.astype("<f4").tofile(os.path.join(here, "cat_co_fine.f32"))
    bare = deck_mask | bench | sands | (dw < 2.6)
    np.stack([(np.clip(rocky, 0, 1) * 255).astype("u1"), (sands * 255).astype("u1"), (bare * 255).astype("u1")], -1).tofile(os.path.join(here, "cat_co_fine.u8"))
    cells.astype("u1").tofile(os.path.join(here, "cat_co_cells.u8"))
    ls = lambda a: [[round(float(v), 2) for v in p] for p in a]
    out = []
    for s in segs:
        g = {"id": s["id"], "kind": s["kind"], "width": s["width"], "rail": s["rail"], "pts": [[round(float(v), 3) for v in p] for p in s["pts"]]}
        if "edges" in s:
            g["count"], g["edges"] = s["count"], [round(float(v), 3) for v in s["edges"]]
        for k in ("sett", "brick", "batter", "gate"):
            if k in s:
                g[k] = s[k]
        if "w" in s:
            g["w"] = [round(float(v), 2) for v in s["w"]]
        # phía biển của lối đi (+1: bên trái hướng đi), để đặt lan can
        p = s["pts"]
        t = np.gradient(p[:, :2], axis=0); t /= np.hypot(*t.T)[:, None]
        nrm = np.c_[-t[:, 1], t[:, 0]]
        look = lambda k: ndimage.map_coordinates(shore, [(zt - p[:, 1] - k * nrm[:, 1]) / r, (p[:, 0] + k * nrm[:, 0] - x0) / r], order=1, mode="nearest")
        g["sea"] = int(np.sign((look(-6) - look(6)).sum())) or 1
        out.append(g)
    json.dump({"status": "Tuyến OSM/Esri; cao độ, bề rộng, kiểu lan can ESTIMATED (tools/cat_co.py)",
               "sources": ["OpenStreetMap", "Esri World Imagery z18", "https://quangthangcatba.com/coastal-path-connecting-cat-co-1-and-3",
                           "https://catbaexpress.com (ảnh Cát Bà Island Resort & Spa)", "YouTube: Khám Phá Đường Mòn Ven Biển Nối Cát Cò 1 - 3 (MN Family Vlogs)",
                           "TikTok @ninhhieu_review_catba, @manhvu1996hp (video người dùng gửi, xem khung hình)"],
               "x0": x0, "zTop": zt, "step": r, "nx": sh[1], "nz": sh[0], "sub": SUB, "i0": i0, "j0": j0, "ni": ni, "nj": nj,
               "ids": sorted(SKIP), "segments": out, "bay": {"ring": ls(list(bay.exterior.coords)[:-1]), "y": BAY}, "lookout": {"ring": ls(LOOKOUT), "y": round(float(yl), 2)},
               "revet": {"top": [[*p, round(float(y), 2)] for p, y in zip(REVET_TOP, ytop)], "toe": ls(REVET_TOE), "ledge": ls(LEDGE), "y": 1.1},
               "outer": {"line": ls(OUTER), "y": LOW, "stairs": [508.6, -1097.4]}, "terrace": {"ring": ls(TERRACE), "y": LOW}, "deck": {"ring": ls(POOL_DECK), "y": DECK}, "pool": {"ring": ls(POOL), "isle": [*POOL_ISLE[0], POOL_ISLE[1]]}},
              open(os.path.join(here, "cat_co_walk.json"), "w"), ensure_ascii=False)
    print(f"Cát Cò: {int(cells.sum())} ô 5 m chi tiết 1,25 m, {len(segs)} đoạn lối đi, đường ven vách {LineString(segs[1]['pts'][:, :2]).length:.0f} m")
    # Mặt cát trên lưới 5 m cho các lớp khác (dừa, ô dù, cây).
    s5 = sand.copy()
    s5[j0:j1 + 1, i0:i1 + 1] = sands[::SUB, ::SUB]
    return G, changed, s5


if __name__ == "__main__" and sys.argv[1:] == ["lines"]:
    lines()
