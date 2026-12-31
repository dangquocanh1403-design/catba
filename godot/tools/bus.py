#!/usr/bin/env python3
"""Ba tuyến xe buýt (scripts/bus_lines.gd) -> data/bus.json, data/bus.f32.

Chạy lại khi đường, nhà, trụ, cây có va chạm, xe đậu thay đổi, và SAU MỖI LẦN chạy tools/traffic.py (chỗ cắt nhau với làn xe NPC tính theo tệp đó).
Cần numpy, scipy, shapely, networkx. Tại thư mục godot/ (mỗi lần nạp map khoảng 35 giây):
  G="godot --headless --path . --fixed-fps 60 -s res://tools/traffic_probe.gd -- --new-bag --no-animals --no-traffic --no-bathers"
  $G --dump=/tmp/tr/dump.json                                     && python3 tools/bus.py path
  $G --follow --probe=/tmp/tr/bus.f32 --out=/tmp/tr/bus.out                && python3 tools/bus.py lane
  $G --follow --probe=/tmp/tr/bus2.f32 --out=/tmp/tr/bus2.out              && python3 tools/bus.py bake
  $G --verify-bus=/tmp/tr/busv.f32                                && python3 tools/bus.py fix      (lặp tới khi báo 0 chỗ vướng)

Lộ trình và tên trạm tuyến 14: moovitapp.com (tuyến 14 Cái Viềng - thị trấn Cát Bà, hai chiều); trạm có cột trên đường ven biển lấy ở data/coast_road.json (OSM).
Chỗ trạm trong phố ESTIMATED theo số nhà. Hai tuyến địa danh: xem ROUTES.
"""
import hashlib, json, math, pickle, sys
from pathlib import Path
import numpy as np
import networkx as nx

HERE = Path(__file__).resolve().parent.parent
TMP = Path('/tmp/tr')
HALF = 1.22          # nửa bề rộng xe
LEN = {'14': 8.9, 'VQG': 7.2, 'BIEN': 10.2}
STEP = 1.0
COLS = 33
OFF = (np.arange(COLS) - 16) * 0.5
BIT = {'14': 8, 'VQG': 16, 'BIEN': 32}

# ---------- lộ trình (tọa độ game: đông, bắc) ----------
BAY = [[197.03, -312.98], [249.86, -384.57]]          # dải vạch vàng chỗ xe buýt đỗ cạnh Quảng trường Xanh (data/xanh_features.json)
BAY_OUT = [-0.798, -0.602]                             # hướng ra khỏi lòng đường
CV_LOOP = [(-13916, 9797), (-13920, 9815), (-13931, 9833), (-13944, 9844), (-13956, 9845), (-13961, 9836), (-13955, 9824), (-13944, 9811)]
GL_LOOP = [(-6913.0, 14250), (-6913.4, 14264), (-6917, 14275), (-6925, 14280), (-6934, 14276), (-6938, 14266), (-6934, 14256), (-6926, 14250), (-6919.5, 14245), (-6917.0, 14236)]
BB_LOOP = [(1108, 478), (1119, 465), (1134, 459), (1149, 464), (1153, 474), (1145, 481), (1131, 483), (1116, 483.5), (1104, 487)]
CT_LOOP = [(516, -1046, 0), (519, -1046, 0)]           # sân Cát Cò 1: [đông, bắc, hướng độ (0 là đông)], nối bằng cung tròn bán kính 9 m

TOWN_IN = [(-528, 1013), (-300, 703), (-140, 536), (72, 470), (73, 380), (105, 60), (0, -20), (-90, -62), (-101, -134), (0, -224), (104, -252), (187, -302), (223.4, -348.8)]
TOWN_OUT = [(223.4, -348.8), (251, -386), (261, -379.4), (390, -322), (590, -298), (568, -83), (633, 135), (500, 330), (250, 432), (74, 476), (-140, 536), (-300, 703), (-528, 1013)]
COAST = [(-835, 1350), (-1735, 1364), (-3420, 2727), (-5180, 2438), (-6381, 2732), (-6588, 3022), (-8300, 5120), (-8410, 5680), (-10421, 8315), (-12820, 8340), (-13600, 9330), (-13680, 9396)]
CV_ROAD = [(-13697.3, 9425.4), (-13850, 9685), (-13920, 9780)]
ISLAND = [(-1735.3, 1364.1), (-1767, 2856), (-2884, 4634), (-4927, 6584), (-6100, 7250), (-6412, 7654)]
r = lambda a: a[::-1]
ROUTES = {
    '14': [('road', CV_ROAD[::-1] + COAST[::-1] + TOWN_IN), ('road', TOWN_OUT + COAST + CV_ROAD), ('free', CV_LOOP)],
    'VQG': [('road', [(-6914, 14235), (-6916, 14150), (-7016, 12221)] + ISLAND[::-1] + [(-1065, 1310), (-835, 1350)] + TOWN_IN), ('road', TOWN_OUT + [(-835, 1350), (-1065, 1310)] + ISLAND + [(-7016, 12221), (-6916, 14150), (-6914, 14235)]), ('free', GL_LOOP)],
    'BIEN': [('road', [(1080, 500), (1000, 435), (880, 120), (640, 137), (500, 330), (250, 432), (74, 476), (-140, 536), (-300, 703), (-528, 1013), (-640, 850), (-860, 640), (-720, 300), (-565, 134), (-540, 105), (-545, -10), (-400, -50), (-232, -118), (-129, -106), (-101, -134), (0, -224), (104, -252), (187, -302), (223.4, -348.8)]),
             ('road', [(223.4, -348.8), (251, -386), (330, -550), (366, -764), (420, -935), (497, -1022)]), ('turn', CT_LOOP),
             ('road', [(497, -1022), (420, -935), (366, -764), (400, -690), (320, -499), (287, -432), (261, -379.4), (390, -322), (590, -298), (568, -83), (633, 135), (640, 137), (880, 120), (1000, 435), (1080, 500)]), ('free', BB_LOOP)],
}
# Trạm: [tên, đông, bắc, có cột sẵn trên map, chiều (góc hướng xe chạy qua trạm, None: lấy lần đi qua gần nhất)]
C14_IN = [('Ga cáp treo Phù Long', 20190.0, 1, 'moi'), ('UBND xã Phù Long', 18917.8, 1), ('Trạm pháo – Ao Cối', 16342.8, 1), ('UBND xã Hiền Hào', 12182.9, 1), ('Chòi vọng cảnh Hiền Hào 1', 11534.9, 1),
          ('Chòi vọng cảnh Hiền Hào 2', 11328.9, 1), ('Thôn 3 Xuân Đám', 7421.9, 1), ('Bến xe buýt Xuân Đám', 6492.9, 1), ('Trại Woodstock', 6156.9, 1), ('Trường TH và THCS Hà Sen', 4163.0, 1),
          ('Điện lực Cát Hải', 3342.0, 1), ('Tổ dân phố Hùng Sơn', 1650.0, 1), ('Nghĩa trang liệt sĩ Cát Hải', 780.0, 1), ('Khu Cái Giá', 510.0, 1)]
C14_OUT = [('Khu Cái Giá', 530.0, -1), ('Nghĩa trang liệt sĩ Cát Hải', 786.0, -1), ('Tổ dân phố Hùng Sơn', 1662.0, -1, 'moi'), ('Điện lực Cát Hải', 3356.0, -1, 'moi'), ('Trường TH và THCS Hà Sen', 4154.0, -1), ('Trại Woodstock', 6184.9, -1), ('Bến xe buýt Xuân Đám', 6499.9, -1),
           ('Thôn 2 Xuân Đám', 7434.9, -1), ('Chợ xã Xuân Đám', 7940.9, -1), ('UBND xã Hiền Hào', 12132.9, -1), ('Trạm pháo – Ao Cối', 16369.8, -1), ('UBND xã Phù Long', 18869.8, -1), ('Ga cáp treo Phù Long', 20200.0, -1, 'moi')]
T_IN = [('Bệnh viện Đa khoa Cát Bà', -418, 862, 0), ('Trường THPT Cát Bà', -262, 652, 0), ('Tổ dân phố 1', 97, 150, 0), ('Chợ Cát Bà', -52, -38, 0), ('178 đường 1 tháng 4', 40, -224, 0)]
T_OUT = [('285 Núi Ngọc', 350, -334, 0), ('122 Núi Ngọc', 612, -160, 0), ('154 Cái Bèo', 470, 362, 0), ('57 Cái Bèo', 190, 452, 0), ('Sân vận động Cát Bà', 20, 491, 0), ('120 Hà Sen', -262, 668, 0), ('Bệnh viện Đa khoa Cát Bà', -412, 865, 0)]
HUB = 'Trung tâm Sun Cát Bà'
STOPS = {
    '14': [('Bến phà Cái Viềng', -13944, 9844, 0)] + C14_IN + T_IN + [(HUB, 0.5)] + T_OUT + C14_OUT,
    'VQG': [('Bến phà Gia Luận', -6925, 14280, 0), ('Làng Gia Luận', -7013, 12221, 0), ('Vườn quốc gia Cát Bà', -6097, 7249, 0), ('Hang Quân Y', -2880, 4640, 0), ('Khu Khe Sâu', -1970, 3781, 0), ('Đèo Áng Sỏi', -1771, 2856, 0),
            ('Nghĩa trang liệt sĩ Cát Hải', 780.0, 1)] + T_IN + [(HUB, 0.17)] + T_OUT + [('Nghĩa trang liệt sĩ Cát Hải', 786.0, -1), ('Đèo Áng Sỏi', -1764, 2856, 0), ('Khu Khe Sâu', -1970, 3781, 0),
            ('Hang Quân Y', -2872, 4630, 0), ('Vườn quốc gia Cát Bà', -6104, 7258, 0), ('Làng Gia Luận', -7020, 12221, 0)],
    'BIEN': [('Bến Bèo – Vịnh Lan Hạ', 1134, 459, 0), ('Đường ra Bến Bèo', 905, 200, 0), ('154 Cái Bèo', 474, 366, 0), ('57 Cái Bèo', 190, 452, 0), ('Sân vận động Cát Bà', 20, 491, 0), ('120 Hà Sen', -262, 668, 0), ('Bệnh viện Đa khoa Cát Bà', -412, 865, 0), ('Khu đô thị Cái Giá', -690, 800, 0),
             ('Bãi tắm Tùng Thu', -866, 520, 0), ('93 Tùng Dinh', -380, -52, 0), ('178 đường 1 tháng 4', 40, -224, 0), (HUB, 0.83), ('Sun Cát Bà – bãi biển trung tâm', 340, -600, 0), ('Bãi Cát Cò 1', 517, -1046, 0),
             ('Đường Cát Tiên', 402, -665, 0), ('285 Núi Ngọc', 350, -334, 0), ('122 Núi Ngọc', 612, -160, 0), ('Đường ra Bến Bèo', 912, 200, 0)],
}
END = {'14': 'Bến phà Cái Viềng', 'VQG': 'Bến phà Gia Luận', 'BIEN': 'Bến Bèo – Vịnh Lan Hạ'}
DUAL = {'Phố Cát Bà'}      # hai mặt đường tách riêng, mỗi mặt một chiều (chỉ đoạn rộng 7 m)


def spline(pts, step=STEP):
    from scipy.interpolate import splprep, splev
    p = np.array(pts, float)
    tck, u = splprep([p[:, 0], p[:, 1]], s=0, k=min(3, len(p) - 1))
    q = np.stack(splev(np.linspace(0, 1, 600), tck), axis=1)
    return even(q, step)


def dubins(a, b, R=9.0):
    """Đường ngắn nhất giữa hai tư thế (x, y, góc rad) chỉ gồm cung bán kính R và đoạn thẳng."""
    got = None
    for s0 in (1, -1):
        for s1 in (1, -1):
            c0 = np.array([a[0] - s0 * R * math.sin(a[2]), a[1] + s0 * R * math.cos(a[2])])
            c1 = np.array([b[0] - s1 * R * math.sin(b[2]), b[1] + s1 * R * math.cos(b[2])])
            d = c1 - c0
            D = math.hypot(*d)
            if s0 != s1 and D < 2 * R:
                continue
            t = math.atan2(d[1], d[0]) + (0 if s0 == s1 else s0 * math.asin(2 * R / D))
            u0, u1 = (s0 * (t - a[2])) % (2 * math.pi), (s1 * (b[2] - t)) % (2 * math.pi)
            u0, u1 = [0 if u > 2 * math.pi - 1e-4 else u for u in (u0, u1)]
            ln = R * (u0 + u1) + (D if s0 == s1 else math.sqrt(D * D - 4 * R * R))
            if got is None or ln < got[0]:
                got = ln, s0, s1, c0, c1, u0, u1
    _, s0, s1, c0, c1, u0, u1 = got
    on = lambda c, s, h: (c[0] + s * R * math.sin(h), c[1] - s * R * math.cos(h))
    q = [on(c0, s0, a[2] + s0 * u) for u in np.linspace(0, u0, 40)] + [on(c1, s1, b[2] - s1 * u) for u in np.linspace(u1, 0, 40)]
    return even(np.array(q))


def arc(p):
    return np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])


def even(p, step=STEP, *more):
    keep = np.concatenate([[True], np.linalg.norm(np.diff(p, axis=0), axis=1) > 1e-6])
    p = p[keep]
    s = arc(p)
    q = np.linspace(0, s[-1], max(2, int(round(s[-1] / step)) + 1))
    out = np.stack([np.interp(q, s, p[:, k]) for k in range(2)], axis=1)
    if more:
        return (out,) + tuple(np.interp(q, s, m[keep]) for m in more)
    return out


def heading(p, k=2):
    a = np.concatenate([np.repeat(p[:1], k, 0), p[:-k]])
    b = np.concatenate([p[k:], np.repeat(p[-1:], k, 0)])
    d = b - a
    return d / (np.linalg.norm(d, axis=1)[:, None] + 1e-9)


def right_of(d):
    return np.stack([d[:, 1], -d[:, 0]], axis=1)       # hệ đông, bắc


def bend(p, k=3):
    """Độ cong tại từng điểm (1/m), đo trên cung 2k mét."""
    d = heading(p, k)
    a = np.unwrap(np.arctan2(d[:, 1], d[:, 0]))
    return np.abs(np.gradient(a)) / STEP


def round_off(p, lim=1 / 8.5, rounds=400):
    """Bo mọi khúc gắt hơn bán kính cho phép, giữ nguyên chỗ khác."""
    for n in range(rounds):
        k = bend(p)
        bad = k > lim
        if not bad.any():
            break
        w = np.convolve(bad.astype(float), np.ones(9) / 3, 'same').clip(0, 1)[:, None]
        w[0] = w[-1] = 0
        m = p.copy()
        m[1:-1] = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4
        p = p + (m - p) * w
        if n % 20 == 19:
            p = even(p)
    return p


class Net:
    def __init__(self):
        d = json.loads((TMP / 'dump.json').read_text())
        g = nx.Graph()
        pts, wid = [], []
        ends = []
        for pl, w, foot, name in d['lines']:
            if foot or w < 5.4 or len(pl) < 2:
                continue
            q = even(np.array([[a[0], -a[1]] for a in pl], float), 4.0)
            at = len(pts)
            for i, a in enumerate(q):
                pts.append(a)
                wid.append(-w if name in DUAL and abs(w - 7) < .1 else w)
                if i:
                    g.add_edge(at + i - 1, at + i, d=float(np.linalg.norm(q[i] - q[i - 1])))
            ends += [(at, w), (at + len(q) - 1, w)]
        self.p, self.w = np.array(pts), np.array(wid)
        from scipy.spatial import cKDTree
        t = cKDTree(self.p)
        for e, w in ends:
            for j in t.query_ball_point(self.p[e], 16):
                dist = float(np.linalg.norm(self.p[e] - self.p[j]))
                if j != e and dist < abs(self.w[j]) / 2 + 9.5 and not g.has_edge(e, j):
                    g.add_edge(e, j, d=dist * 1.6 + 0.1)
        for i, j in t.query_pairs(2.4):
            if not g.has_edge(i, j):
                g.add_edge(i, j, d=float(np.linalg.norm(self.p[i] - self.p[j])) * 1.6 + .1)
        self.g, self.t = g, t

    def path(self, way):
        out = []
        ids = [int(self.t.query(q)[1]) for q in way]
        for q, i in zip(way, ids):
            if np.linalg.norm(self.p[i] - q) > 14:
                print('  xa đường', q, np.round(np.linalg.norm(self.p[i] - q), 1))
        for a, b in zip(ids, ids[1:]):
            n = nx.shortest_path(self.g, a, b, 'd')
            ln = sum(self.g[x][y]['d'] for x, y in zip(n, n[1:]))
            st = np.linalg.norm(self.p[a] - self.p[b])
            if ln > 2.2 * st + 60:
                print('  vòng xa', np.round(self.p[a]), np.round(self.p[b]), round(ln), round(st))
            out += n if not out else n[1:]
        k = 0                                           # bỏ khúc đi ra rồi quay lại ở điểm mốc
        while k + 2 < len(out):
            if out[k] == out[k + 2]:
                del out[k + 1:k + 3]
                k = max(k - 1, 0)
            else:
                k += 1
        return self.p[out], self.w[out]


def lane_off(w):
    """Tim làn phải cách tim đường: đường hai chiều; w âm là mặt đường một chiều."""
    a = np.abs(w)
    two = np.where(a >= 10, a / 4, np.where(a >= 6.4, a / 4 - 0.05, a / 2 - 1.45))
    return np.where(w < 0, 1.55, two)


def path():
    net = Net()
    coast = np.array(json.loads((HERE / 'data/coast_road.json').read_text())['main']).reshape(-1, 3)[:, :2]
    wide = np.array(json.loads((HERE / 'data/coast_road.json').read_text())['wide'])
    out = {}
    for name, parts in ROUTES.items():
        line, spread, free = [], [], []
        for kind, pts in parts:
            if kind == 'turn':
                line.append(pts); spread.append(None); free.append(None)
                continue
            if kind == 'free':
                q = spline(pts)
                line.append(q); spread.append(np.full(len(q), 7.0)); free.append(np.ones(len(q)))
                continue
            p, w = net.path(pts)
            sw = np.convolve(np.pad(np.abs(w), 2, 'edge'), np.ones(5) / 5, 'valid')
            p, w, sg = even(p, STEP, sw, np.sign(w))
            w = np.where(sg < 0, -np.abs(w), w)
            for _ in range(6):                           # làm mềm tim đường trước khi dời ngang
                p[1:-1] = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4
            off = lane_off(w)
            from scipy.spatial import cKDTree
            dist, k = cKDTree(coast).query(p)
            off = off + np.where(dist < 1.5, wide[k], 0)  # đoạn có dải phân cách giữa
            off = np.convolve(np.pad(off, 7, 'edge'), np.ones(15) / 15, 'valid')
            q = p + right_of(heading(p, 3)) * off[:, None]
            line.append(q); spread.append(np.abs(w)); free.append(np.zeros(len(q)))
        for j, pts in enumerate(line):
            if spread[j] is None:
                pose = lambda q, i: (*q[i], math.atan2(*(q[i + 3] - q[i - 3])[::-1]))
                go = [pose(line[j - 1], -4)] + [(x, y, math.radians(h)) for x, y, h in pts] + [pose(line[j + 1], 3)]
                line[j - 1], spread[j - 1], free[j - 1] = line[j - 1][:-4], spread[j - 1][:-4], free[j - 1][:-4]
                line[j + 1], spread[j + 1], free[j + 1] = line[j + 1][4:], spread[j + 1][4:], free[j + 1][4:]
                q = np.vstack([dubins(a, b) for a, b in zip(go, go[1:])])
                line[j], spread[j], free[j] = q, np.full(len(q), 7.0), np.ones(len(q))
        p, w, f = np.vstack(line), np.concatenate(spread), np.concatenate(free)
        # khép vòng: bắt đầu giữa đoạn thẳng của vòng quay cuối để không gãy ở chỗ nối
        turn = np.nonzero(f)[0]
        cut = int(turn[np.nonzero(np.diff(turn) > 1)[0][-1] + 1 if (np.diff(turn) > 1).any() else 0]) + 3
        p, w = np.vstack([p[cut:], p[:cut + 1]]), np.concatenate([w[cut:], w[:cut + 1]])
        p, w = even(p, STEP, w)
        p = round_off(p)
        p, w = even(p), np.interp(np.linspace(0, 1, len(even(p))), np.linspace(0, 1, len(w)), w)
        out[name] = [p, w]
        print(name, '%.2f km' % (len(p) * STEP / 1000), 'cua gắt nhất R=%.1f' % (1 / bend(p).max()), np.round(p[bend(p).argmax()]))
    stops = place_stops(out, coast)
    pickle.dump((out, stops), open(TMP / 'bus1.pkl', 'wb'))
    probe(out, 'bus.f32')


def place_stops(out, coast):
    stops = {}
    for name, (p, w) in out.items():
        d = heading(p, 3)
        rt = right_of(d)
        used = 0
        got = []
        for st in STOPS[name]:
            pole = None
            if len(st) == 2:                             # chỗ đỗ ở dải vạch trung tâm
                a, b = np.array(BAY[0]), np.array(BAY[1])
                q = a + (b - a) * st[1]
                at = q + np.array(BAY_OUT) * 2.1
            elif len(st) == 3 or st[3] == 'moi':        # trên đường ven biển: [quãng, bên]; 'moi' là chưa có cột
                k = int(st[1] / 4)
                t = coast[k + 1] - coast[k - 1]
                t /= np.linalg.norm(t)
                at = coast[k] + np.array([-t[1], t[0]]) * st[2] * 3.0
                pole = [st[1], st[2]] if len(st) == 3 else None
            else:
                at = np.array(st[1:3], float)
            dist = np.linalg.norm(p - at, axis=1)
            dist[:used] = 1e9
            i = int(dist.argmin())
            near = np.nonzero(dist < 12)[0]              # lần đi qua đầu tiên đủ gần, để giữ đúng thứ tự trạm
            if len(near):
                near = near[near < near[0] + 40]
                i = int(near[dist[near].argmin()])
            if dist[i] > 14:
                print('  trạm xa tuyến', name, st[0], round(dist[i], 1))
            got.append(dict(name=st[0], i=i, pole=pole, bay=len(st) == 2))
            used = i + 20
        stops[name] = got
        print(name, [(g['name'], g['i']) for g in got])
    return stops


def probe(out, to):
    rows = []
    for name, (p, w) in out.items():
        d = heading(p, 2)
        for a, b in zip(p, d):
            rows.append([a[0], -a[1], b[0], -b[1], 7.4])
    np.array(rows, np.float32).tofile(TMP / to)
    print('điểm đo', len(rows))


def smooth(a, k):
    for _ in range(k):
        a = np.concatenate([[a[0]], (a[:-2] + 2 * a[1:-1] + a[2:]) / 4, [a[-1]]])
    return a


def best(cs, ok, want):
    n = len(ok)
    cost = np.where(ok, np.abs(cs[None, :] - want[:, None]), 1e4)
    acc, back = cost[0].copy(), np.zeros((n, len(cs)), int)
    pen = np.abs(np.arange(-1, 2)) * 1.5
    for i in range(1, n):
        o = np.stack([np.concatenate([np.full(max(-s, 0), 1e7), acc[max(s, 0):len(cs) + min(s, 0)], np.full(max(s, 0), 1e7)]) + pen[s + 1] for s in (-1, 0, 1)])
        k = o.argmin(0)
        back[i] = k - 1
        acc = o.min(0) + cost[i]
    k = int(acc.argmin())
    res = np.zeros(n)
    bad = []
    for i in range(n - 1, -1, -1):
        res[i] = cs[k]
        if cost[i, k] >= 1e4:
            bad.append(i)
        k += back[i, k]
    return res, bad


def lane():
    out, stops = pickle.load(open(TMP / 'bus1.pkl', 'rb'))
    raw = np.fromfile(TMP / 'bus.out', np.float32).reshape(-1, COLS, 2)
    d = json.loads((TMP / 'dump.json').read_text())
    from scipy.spatial import cKDTree
    folk = np.array([[f[0][0], -f[0][1]] for f in d['people'] if len(f) == 1])
    tree = cKDTree(folk)
    at = 0
    for name, (p, w) in out.items():
        n = len(p)
        y, bad = raw[at:at + n, :, 0], raw[at:at + n, :, 1] > 0
        at += n
        hd = heading(p, 2); rt = right_of(hd)
        for i, near in enumerate(tree.query_ball_point(p, 5)):   # người đứng trong lòng đường
            for j in near:
                v = folk[j] - p[i]
                if abs(v @ hd[i]) < 1.2:
                    bad[i, np.abs(OFF - v @ rt[i]) < 0.6] = True
        rise = np.abs(y - y[:, 16:17]) > 0.45                    # khác mặt đường: hè cao, mép dốc
        bad |= rise | np.isnan(y)
        kerb = np.zeros((n, COLS), bool)
        dy = np.abs(np.diff(y, axis=1)) > 0.09
        cs = np.arange(-3.0, 3.01, 0.25)
        ok = np.ones((n, len(cs)), bool)
        for k, c in enumerate(cs):
            ok[:, k] = ~bad[:, np.abs(OFF - c) < HALF + 0.2].any(1)
        want = np.zeros(n)
        for s in stops[name]:                                    # tấp vào lề ở trạm
            i = s['i']
            u = np.arange(n) - i
            if s['bay']:
                a, b = np.array(BAY[0]), np.array(BAY[1])
                e = (b - a) / np.linalg.norm(b - a)
                here = p[i] - a
                move = 2.1 - here @ np.array(BAY_OUT)
            else:
                flat = [k for k in range(16, COLS) if not np.isnan(y[i, 16:k + 1]).any() and (np.abs(np.diff(y[i, 16:k + 1])) < 0.07).all()]
                move = min(max(OFF[flat[-1]] - HALF - 0.35, 0.0), 1.7) if flat else 0.0
                if name + s['name'] in ('14Bến phà Cái Viềng', 'VQGBến phà Gia Luận', 'BIENBến Bèo – Vịnh Lan Hạ', 'BIENBãi Cát Cò 1'):
                    move = 0.0
            L = LEN[name]
            ramp = np.clip((np.where(u < 0, u + L + 16, L * .5 + 15 - u)) / 15, 0, 1)
            want = np.where(ramp > 0, np.maximum(want, move * (3 * ramp ** 2 - 2 * ramp ** 3)), want)
        want = want.clip(-3, 3)
        c, stuck = best(cs, ok, want)
        if stuck:
            g = np.split(np.array(sorted(stuck)), np.nonzero(np.diff(sorted(stuck)) > 5)[0] + 1)
            print(name, 'vướng', [(tuple(np.round(p[q[0]]).astype(int)), len(q)) for q in g])
        c = smooth(c, 12)
        q = p + rt * c[:, None]
        out[name][0] = round_off(q, 1 / 7.6)
        for s in stops[name]:
            s['p'] = q[s['i']]
        # điểm trên tuyến sau khi bo lại
        t, used = out[name][0], 0
        for s in stops[name]:
            dd = np.linalg.norm(t - s['p'], axis=1); dd[:used] = 1e9; dd[used + 9000:] = 1e9
            dd[np.abs(np.arange(len(t)) - s['i']) > 120] = 1e9
            s['i'] = int(dd.argmin()); used = s['i']
        out[name][1] = np.interp(np.linspace(0, 1, len(t)), np.linspace(0, 1, n), w)
        print(name, 'R nhỏ nhất %.1f' % (1 / bend(t).max()), np.round(t[bend(t).argmax()]))
    pickle.dump((out, stops), open(TMP / 'bus2.pkl', 'wb'))
    probe(out, 'bus2.f32')


def pace(p, top):
    k = np.maximum(bend(p, 4), 1e-4)
    k = np.array([k[max(i - 3, 0):i + 4].max() for i in range(len(k))])
    return np.clip(np.sqrt(1.7 / k), 2.6, top)


def bake():
    out, stops = pickle.load(open(TMP / 'bus2.pkl', 'rb'))
    raw = np.fromfile(TMP / 'bus2.out', np.float32).reshape(-1, COLS, 2)
    tj = (HERE / 'data/traffic.json').read_bytes()
    segs = json.loads(tj)['segs']
    arr = np.fromfile(HERE / 'data/traffic.f32', np.float32).reshape(-1, 7)
    turns = [(k, arr[s['at']:s['at'] + s['n'], [0, 2]] * [1, -1]) for k, s in enumerate(segs) if s['w'] == 0]
    from scipy.spatial import cKDTree
    data, res, rooms, at = [], [], [], 0
    for name, (p, w) in out.items():
        n = len(p)
        y = raw[at:at + n, 16, 0].copy()
        at += n
        if np.isnan(y).any():
            print(name, 'không có mặt đất', np.isnan(y).sum())
            y = np.interp(np.arange(n), np.nonzero(~np.isnan(y))[0], y[~np.isnan(y)])
        y = smooth(y, 3)
        s = arc(np.column_stack([p, y]))
        hd = heading(p, 2)
        open_road = np.abs(w) >= 11
        inside = (p[:, 0] > -900) & (p[:, 1] < 1080)
        top = np.where(open_road, 16.7, np.where(inside, 8.9, 12.5))          # 60, 32, 45 km/h
        v = pace(p, top)
        # chỗ cắt lối rẽ của xe NPC
        t = cKDTree(p)
        zones = []
        for k, q in turns:
            dist, i = t.query(q)
            hit = dist < 2.5
            if not hit.any():
                continue
            qd = heading(q, 1)
            same = (qd * hd[i]).sum(1) > 0.93
            if (same | ~hit)[dist < 4].all():
                continue
            for gi in np.split(np.sort(i[hit]), np.nonzero(np.diff(np.sort(i[hit])) > 30)[0] + 1):
                zones.append([gi[0] - 2, gi[-1] + 2, [k]])
        # Phố hai mặt đường một chiều: bắt điểm mốc sang nhầm mặt kia thì xe buýt chạy ngược chiều xe NPC.
        for k, sg in enumerate(segs):
            if sg['w'] <= 0:
                continue
            q = arr[sg['at']:sg['at'] + sg['n'], [0, 2]] * [1, -1]
            dist, i = t.query(q)
            wrong = (dist < 1.9) & ((heading(q, 1) * hd[i]).sum(1) < -.8)
            if wrong.sum() > 6:
                print('  NGƯỢC CHIỀU làn', k, np.round(q[wrong][0]), np.round(q[wrong][-1]))
        zones.sort(key=lambda z: z[0])
        merged = []
        for z in zones:
            if merged and z[0] <= merged[-1][1] + 5:
                merged[-1][1] = max(merged[-1][1], z[1]); merged[-1][2] = sorted(set(merged[-1][2] + z[2]))
            else:
                merged.append(z)
        cuts = []
        a = 0
        for z0, z1, ks in merged:
            z0, z1 = max(z0, a + 1), min(z1, n - 2)
            if z1 <= z0:
                continue
            cuts += [(a, z0, []), (z0, z1, ks)]
            a = z1
        cuts.append((a, n - 1, []))
        pieces = []
        for a, b, ks in cuts:                                  # mỗi đoạn không quá 2000 điểm
            m = max(1, math.ceil((b - a) / 1900))
            e = np.linspace(a, b, m + 1).round().astype(int)
            pieces += [(int(x), int(z), ks) for x, z in zip(e, e[1:])]
        first = len(data)
        for i in range(n):
            data.append([p[i, 0], y[i], -p[i, 1], v[i]])
        H, M = raw[at - n:at, :, 0], raw[at - n:at, :, 1]
        shut = (M > 0) | np.isnan(H) | (np.abs(H - y[:, None]) > .45)
        room = np.zeros(n)                                       # còn lách sang trái được chừng này để tránh xe hỏng, xe đậu
        for c in np.arange(.5, 3.01, .5):
            room = np.where(~shut[:, (OFF >= -c - HALF - .3) & (OFF <= HALF + .1)].any(1), c, room)
        rooms.append(room)
        stop_out = []
        rt = right_of(hd)
        for q in stops[name]:
            i = q['i']
            e = dict(name=q['name'], s=round(float(s[i]), 2), i=i)
            put = lambda j, k: [round(float(z), 2) for z in (p[j, 0] + rt[j, 0] * OFF[k], H[j, k], -(p[j, 1] + rt[j, 1] * OFF[k]))]
            front = {'14': 5, 'VQG': 3, 'BIEN': 6}[name]
            free = lambda js, k0, k1: not shut[js, k0:k1 + 1].any() and np.nanmax(H[js, k0:k1 + 1]) - np.nanmin(H[js, k0:k1 + 1]) < .22
            js = [j for j in (front, front + 1, front - 1, front + 2, front + 3, 0, -2) if 4 < i + j < n - 5]
            if not q['pole']:                                    # cột trạm: sát lề, quá cửa trước một chút
                got = next(((i + j, k) for k in range(int(np.searchsorted(OFF, HALF + .6)), COLS - 3) for j in js if free(slice(i + j, i + j + 1), k, k + 1)), None)
                if got:
                    e['pole'] = put(*got)
            for k0 in range(int(np.searchsorted(OFF, HALF + 1.2)), COLS - 5):      # nhà chờ 3,6 x 1,4 m, còn lối đi phía trước
                got = next((j for j in (0, -1, 1, -2, 2, -4, 4, -6, 6) if 6 < i + j < n - 6 and free(slice(i + j - 2, i + j + 3), k0, k0 + 3) and abs(H[i + j, k0] - y[i]) < .4), None)
                if got is not None:
                    a_, b_ = put(i + got, k0 + 1), put(i + got, k0 + 2)
                    e['shed'] = [round((a_[0] + b_[0]) / 2, 2), round(float(np.nanmin(H[i + got - 2:i + got + 3, k0:k0 + 4])), 2), round((a_[2] + b_[2]) / 2, 2)]
                    break
            if q['pole']:
                e['ready'] = True
            stop_out.append(e)
        res.append(dict(id=name, bit=BIT[name], at=first, n=n, len=round(float(s[-1]), 2), end=END[name], hub=HUB, segs=[[a, b, ks] for a, b, ks in pieces], stops=stop_out))
        print(name, '%.2f km, %d đoạn, %d chỗ cắt, %d trạm' % (s[-1] / 1000, len(pieces), len(merged), len(stop_out)))
    rooms = np.concatenate(rooms)
    np.concatenate([np.array(data, np.float32).ravel(), rooms.astype(np.float32)]).tofile(HERE / 'data/bus.f32')
    note = 'Tuyến xe buýt, tools/bus.py. bus.f32: mỗi mét một điểm x, y, z (Godot), tốc độ nên chạy (m/s); sau đó mỗi điểm một số: còn lách sang trái được mấy mét. segs: [điểm đầu, điểm cuối, các lối rẽ của data/traffic.json bị cắt ngang]. s, i: chỗ giữa xe khi đỗ ở trạm; pole: cột trạm, shed: nhà chờ (Godot); ready: đã có cột trên đường ven biển.'
    print('trạm có cột mới %d, có nhà chờ %d' % tuple(sum(k in e for r in res for e in r['stops']) for k in ('pole', 'shed')))
    (HERE / 'data/bus.json').write_text(json.dumps(dict(note=note, traffic=hashlib.md5(tj).hexdigest(), routes=res), ensure_ascii=False, separators=(',', ':')))


def fix():
    """Kết quả cho thân xe đứng thử ở từng điểm: chỗ vướng thì in ra và đẩy tuyến sang bên còn trống."""
    v = np.fromfile(TMP / 'busv.f32', np.float32).reshape(-1, 3)      # vướng ở giữa, khi dịch trái 0,5 m, khi dịch phải 0,5 m
    out, stops = pickle.load(open(TMP / 'bus2.pkl', 'rb'))
    at = 0
    total = 0
    for name, (p, w) in out.items():
        n = len(p)
        r_ = v[at:at + n]
        at += n
        bad = np.nonzero(r_[:, 0] > 0)[0]
        total += len(bad)
        if not len(bad):
            continue
        push = np.zeros(n)
        for g in np.split(bad, np.nonzero(np.diff(bad) > 6)[0] + 1):
            left, rgt = r_[g, 1].sum(), r_[g, 2].sum()
            way = -1 if left < rgt else 1
            print('  %s vướng %d điểm ở (%.0f, %.0f) i=%d, dịch trái còn %d, phải còn %d' % (name, len(g), *p[g[0]], g[0], left, rgt))
            u = np.arange(n)
            dist = np.maximum(np.maximum(g[0] - u, u - g[-1]), 0)
            k = np.clip(1.25 - dist / 14, 0, 1)
            push = np.where(k > np.abs(push), way * 0.4 * k, push)
        out[name][0] = p + right_of(heading(p, 2)) * push[:, None]
    print('tổng điểm vướng', total)
    pickle.dump((out, stops), open(TMP / 'bus2.pkl', 'wb'))
    probe(out, 'bus2.f32')


if __name__ == '__main__':
    TMP.mkdir(exist_ok=True)
    {'path': path, 'lane': lane, 'bake': bake, 'fix': fix}[sys.argv[1]]()
