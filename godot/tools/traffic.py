#!/usr/bin/env python3
"""Mạng làn đường cho xe NPC (scripts/traffic.gd) -> data/traffic.json, data/traffic.f32.

Chạy lại khi đường, nhà, cột đèn, cây có va chạm hay xe đậu (data/vehicles.json) thay đổi. Cần numpy, scipy, shapely, networkx. Tại thư mục godot/:
  G="godot --headless --path . --fixed-fps 60 -s res://tools/traffic_probe.gd -- --new-bag --no-animals --no-traffic"
  $G --dump=/tmp/tr/dump.json                              && python3 tools/traffic.py graph
  $G --probe=/tmp/tr/lanes.f32 --out=/tmp/tr/lanes.out     && python3 tools/traffic.py lanes
  $G --probe=/tmp/tr/turns.f32 --out=/tmp/tr/turns.out     && python3 tools/traffic.py bake
  $G --verify=/tmp/tr/verify.f32                           && python3 tools/traffic.py fix     (hai, ba lượt, tới khi báo không còn chỗ vướng)

Đi bên phải. Tim đường, bề rộng lấy từ map; chỗ chạy trong làn (cách tim bao nhiêu) là ESTIMATED, dịch đi khi có vật cản.
"""
import json, math, pickle, sys
from pathlib import Path
import networkx as nx
import numpy as np
import shapely
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, unary_union

HERE = Path(__file__).resolve().parent.parent
TMP = Path('/tmp/tr')
MIN_W = 4.4      # đường hẹp hơn: hai xe không tránh nhau được, không cho xe NPC vào
STEP = 2.0       # m giữa hai điểm của một làn
COLS = 33
# Vòng quay đầu tự đặt ở cuối đường cụt (tọa độ game đông, bắc): bãi xe Bến Bèo. Một chiều, ngược kim đồng hồ.
LOOPS = [[(1134 - 14 * math.cos(a), 470 - 9 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 25)]]
CAR, BIKE, BIG = 0.95, 0.38, 1.28   # nửa bề rộng xe


def one_way_roads():
    out = []
    for r in json.loads((HERE / 'data/focus_layers.json').read_text())['roads']:
        if r.get('twoWay') is False:
            out.append(LineString([(p[0], -p[1]) for p in r['points']]))
    return out


def graph():
    d = json.loads((TMP / 'dump.json').read_text())
    lines = [(LineString([(q[0], q[1]) for q in p]), w, name) for p, w, foot, name in d['lines'] if not foot and w >= MIN_W and len(p) > 1]
    loops = [LineString([(x, -y) for x, y in l]) for l in LOOPS]
    lines += [(l, 5.0, '') for l in loops]
    tree = shapely.STRtree([l[0] for l in lines])
    # đầu đường dừng ở mép đường khác: kéo tới tim đường đó
    fixed = []
    added = {}
    for i, (ln, w, name) in enumerate(lines):
        c = list(ln.coords)
        for end in (0, -1):
            p = Point(c[end])
            best = None
            for j in tree.query(p.buffer(14)):
                if j == i:
                    continue
                dist = lines[j][0].distance(p)
                if 0.02 < dist < lines[j][1] / 2 + 4 and (best is None or dist < best[0]):
                    at = lines[j][0].project(p)
                    q = lines[j][0].interpolate(at)
                    best = (dist, Point(round(q.x, 1), round(q.y, 1)), j, at)
                elif dist <= 0.02:
                    best = None
                    break
            if best:
                k = (best[1].x, best[1].y)
                added.setdefault(best[2], []).append((best[3], k))
                c = [k] + c if end == 0 else c + [k]
        fixed.append((LineString(c), w, name))
    for j, list_ in added.items(): # chỗ nối là một đỉnh chung của cả hai đường
        ln, w, name = lines[j]
        c = [(ln.project(Point(q)), q) for q in ln.coords] + list_
        head, tail = list(fixed[j][0].coords), list(ln.coords)
        body = [q for _, q in sorted(c, key=lambda e: e[0])]
        if head[0] != tail[0]:
            body = [head[0]] + body
        if head[-1] != tail[-1]:
            body = body + [head[-1]]
        if tail[0] == tail[-1]:
            body = body + [tail[-1]] if body[-1] != tail[-1] else body
        fixed[j] = (LineString(body), w, name)
    parts = unary_union([shapely.set_precision(f[0], 0.05) for f in fixed])
    merged = linemerge(parts)
    tree = shapely.STRtree([f[0] for f in fixed])
    single = one_way_roads() + loops
    g = nx.MultiGraph()
    key = lambda q: (round(q[0], 1), round(q[1], 1))
    for ln in merged.geoms:
        if ln.length < 0.5:
            continue
        ws = []
        for t in np.linspace(0.1, 0.9, 9):
            p = ln.interpolate(t, normalized=True)
            near = [fixed[j][1] for j in tree.query(p.buffer(0.3)) if fixed[j][0].distance(p) < 0.3]
            ws.append(max(near) if near else MIN_W)
        way = 0
        m = ln.interpolate(0.5, normalized=True)
        for s in single:
            if s.distance(m) < 0.3:
                a = s.project(ln.interpolate(0.45, normalized=True))
                b = s.project(ln.interpolate(0.55, normalized=True))
                way = 1 if b > a else -1
        g.add_edge(key(ln.coords[0]), key(ln.coords[-1]), line=ln, w=float(np.median(ws)), way=way)
    # gộp nút sát nhau
    def join(a, b, k):
        data = [(u, v, dict(e)) for u, v, _, e in g.edges(b, keys=True, data=True)]
        g.remove_edge(a, b, k)
        for u, v, e in data:
            other = v if u == b else u
            if {u, v} == {a, b} and e['line'].length < 7:
                continue
            c = list(e['line'].coords)
            if key(c[0]) == b:
                c[0] = a
            if key(c[-1]) == b:
                c[-1] = a
            e['line'] = LineString(c)
            g.add_edge(a, a if other == b else other, **e)
        g.remove_node(b)
    while True:
        short = [(u, v, k) for u, v, k, e in g.edges(keys=True, data=True) if u != v and e['line'].length < 7 and g.degree(u) > 1 and g.degree(v) > 1]
        if not short:
            break
        join(*short[0])
    # bỏ ngõ cụt, chỉ giữ mảng lớn nhất đi vòng được
    def prune():
        while True:
            dead = [n for n in g if g.degree(n) <= 1 or (g.degree(n) == 2 and any(u == v for u, v, _ in g.edges(n, keys=True)))]
            dead += [n for n in g if n not in dead and len(set(nx.all_neighbors(g, n))) == 0]
            if not dead:
                break
            g.remove_nodes_from(set(dead))
    prune()

    def flow():
        d = nx.MultiDiGraph()
        for u, v, k, e in g.edges(keys=True, data=True):
            a, b = (u, v) if key(e['line'].coords[0]) == u or Point(u).distance(Point(e['line'].coords[0])) < Point(v).distance(Point(e['line'].coords[0])) else (v, u)
            if e['way'] >= 0:
                d.add_edge(a, b, e=(u, v, k))
            if e['way'] <= 0:
                d.add_edge(b, a, e=(u, v, k))
        return d
    d2 = flow()
    big = max(nx.strongly_connected_components(d2), key=len)
    g.remove_nodes_from([n for n in list(g) if n not in big])
    prune()
    print('nút', g.number_of_nodes(), 'đoạn', g.number_of_edges(), 'dài %.1f km' % (sum(e['line'].length for *_, e in g.edges(data=True)) / 1000))
    # mẫu để đo
    rows, spans = [], {}
    edges = []
    for u, v, e in g.edges(data=True):
        ln = e['line']
        a = Point(ln.coords[0])
        if a.distance(Point(u)) > a.distance(Point(v)):
            u, v = v, u
        n = max(2, int(math.ceil(ln.length / STEP)) + 1)
        ss = np.linspace(0, ln.length, n)
        pts = np.array([ln.interpolate(s).coords[0] for s in ss])
        soft = np.array([(np.array(ln.interpolate(max(s - 5, 0)).coords[0]) + 2 * np.array(ln.interpolate(s).coords[0]) + np.array(ln.interpolate(min(s + 5, ln.length)).coords[0])) / 4 for s in ss])
        soft[0], soft[-1] = pts[0], pts[-1]
        dr = np.gradient(soft, axis=0)
        dr /= np.linalg.norm(dr, axis=1)[:, None] + 1e-9
        edges.append(dict(u=u, v=v, w=e['w'], way=e['way'], p=soft, d=dr, at=len(rows), length=ln.length))
        for p, q in zip(soft, dr):
            rows.append([p[0], p[1], q[0], q[1], e['w'] / 2])
    np.array(rows, np.float32).tofile(TMP / 'lanes.f32')
    pickle.dump(edges, open(TMP / 'edges.pkl', 'wb'))
    print('điểm đo', len(rows))
    return edges


def folk():
    out = []
    for path in json.loads((TMP / 'dump.json').read_text())['people']:
        a = np.array(path, float)
        if len(a) == 1:
            out.append(a)
        else: # đường đi dạo dài thì người tự tránh xe, chỉ kể người đứng yên
            pass
    return np.vstack(out)


OFF = (np.arange(COLS) - 16) * 0.5


def clear(mask, half, big=False):
    """mask: (n, COLS) vật cản. Trả về hàm: ở độ lệch c có chỗ trống không."""
    bad = (mask == 1) | (big & (mask == 2))
    cs = np.arange(-6.5, 6.51, 0.25)
    ok = np.ones((len(mask), len(cs)), bool)
    for k, c in enumerate(cs):
        ok[:, k] = ~bad[:, np.abs(OFF - c) < half + 0.25].any(axis=1)
    return cs, ok


def best_line(cs, ok, want, lo, hi):
    """Quy hoạch động: đường chạy gần `want` nhất, đổi làn từ từ."""
    n = len(ok)
    cost = np.abs(cs[None, :] - want) * 1.0 + 6.0 * np.maximum(lo - cs, 0)[None, :]
    cost = np.where(ok & (cs[None, :] <= hi), cost, 1e4)
    acc = cost[0].copy()
    back = np.zeros((n, len(cs)), int)
    slide = np.abs(np.arange(-2, 3)) * 1.2
    for i in range(1, n):
        opts = np.stack([np.concatenate([np.full(max(-s, 0), 1e6), acc[max(s, 0):len(cs) + min(s, 0)], np.full(max(s, 0), 1e6)]) + slide[s + 2] for s in range(-2, 3)])
        pick = opts.argmin(axis=0)
        back[i] = pick - 2
        acc = opts.min(axis=0) + cost[i]
    k = int(acc.argmin())
    out = np.zeros(n)
    stuck = []
    for i in range(n - 1, -1, -1):
        out[i] = cs[k]
        if cost[i, k] >= 1e4:
            stuck.append(i)
        k += back[i, k]
    return out, stuck


def smooth(a, k=3):
    if len(a) < 3:
        return a
    for _ in range(k):
        a = np.concatenate([[a[0]], (a[:-2] + 2 * a[1:-1] + a[2:]) / 4, [a[-1]]])
    return a


def lanes():
    edges = pickle.load(open(TMP / 'edges.pkl', 'rb'))
    raw = np.fromfile(TMP / 'lanes.out', np.float32).reshape(-1, COLS, 2)
    ped = shapely.STRtree([Point(p[0], p[1]) for p in folk()])
    pts = folk()
    out = []
    drop = []
    for e in edges:
        n = len(e['p'])
        y = raw[e['at']:e['at'] + n, :, 0]
        mask = raw[e['at']:e['at'] + n, :, 1].copy()
        for i in range(n): # người đứng trong lòng đường
            for j in ped.query(Point(e['p'][i]).buffer(9)):
                r = pts[j][:2] - e['p'][i]
                if abs(r @ e['d'][i]) < 1.6:
                    mask[i, np.abs(OFF - (r @ np.array([-e['d'][i][1], e['d'][i][0]]))) < 0.5] = 1
        # chỗ bậc cao giữa hai cột ngang coi như vật cản
        for side in ((1,) if e['way'] > 0 else (-1,) if e['way'] < 0 else (1, -1)):
            yy, mm = (y, mask) if side > 0 else (y[::-1, ::-1], mask[::-1, ::-1])
            p, d = (e['p'], e['d']) if side > 0 else (e['p'][::-1], -e['d'][::-1])
            w = e['w']
            alone = e['way'] != 0
            want = 0.0 if alone else (max(1.15, w / 4 - 0.3) if w >= 7 else w / 4)
            cs, ok = clear(mm, CAR)
            lo = -w / 2 + 1.2 if alone else 0.95
            car, stuck = best_line(cs, ok, want, lo, w / 2 - 1.0)
            cs, okb = clear(mm, BIKE)
            bw = w / 2 - (0.75 if w >= 6 else 0.55)
            bike, stuckb = best_line(cs, okb, bw, 0.4 if not alone else 0.6, w / 2 - 0.4)
            _, high = clear(mm, BIG, True)
            u, v = (e['u'], e['v']) if side > 0 else (e['v'], e['u'])
            if stuckb:
                drop.append((e['u'], e['v'], side, w, round(e['length']), 'cả xe máy', [tuple(np.round(p[i], 1)) for i in stuckb[:2]]))
                continue
            if stuck:
                drop.append((e['u'], e['v'], side, w, round(e['length']), 'ô tô', [tuple(np.round(p[i], 1)) for i in stuck[:2]]))
            tall = w >= 6.4 and not stuck and all(high[i, np.abs(cs - car[i]).argmin()] for i in range(n))
            car = smooth(car); bike = smooth(bike)
            if stuck:
                car = bike.copy()
            left = np.zeros(n)
            for i in range(n): # còn lấn sang trái được bao nhiêu để vòng qua xe hỏng
                c = car[i]
                while c > -w / 2 + 1.0 and ok[i, np.abs(cs - c).argmin()]:
                    c -= 0.25
                left[i] = max(car[i] - c - 0.25, 0)
            h = np.array([np.interp(car[i], OFF[~np.isnan(yy[i])], yy[i][~np.isnan(yy[i])]) if (~np.isnan(yy[i])).any() else np.nan for i in range(n)])
            if np.isnan(h).any():
                drop.append((e['u'], e['v'], side, w, round(e['length']), 'không có mặt đất', []))
                continue
            low = np.array([np.interp(bike[i], OFF[~np.isnan(yy[i])], yy[i][~np.isnan(yy[i])]) for i in range(n)]) # mặt đường dưới bánh xe máy
            right = np.stack([-d[:, 1], d[:, 0]], axis=1)
            pos = p + right * car[:, None]
            out.append(dict(u=u, v=v, w=w, car=not stuck, big=tall, p=pos, c=p, r=right, y=smooth(h, 2), dip=smooth(low, 2) - smooth(h, 2), bike=bike - car, left=left, d=d, alone=alone))
    for x in drop:
        print('  vướng', x)
    # cắt lùi ở ngã rẽ rồi nối cung
    wide = {}
    deg = {}
    for l in out:
        for n in (l['u'], l['v']):
            wide[n] = max(wide.get(n, 0), l['w'])
            deg.setdefault(n, set()).add(tuple(np.round(l['p'][len(l['p']) // 2], 0)) if False else id(l))
    out = trim(out, wide)
    turns, rows = [], []
    by = {}
    for i, l in enumerate(out):
        by.setdefault(l['u'], []).append(i)
    for i, a in enumerate(out):
        for j in by.get(a['v'], []):
            b = out[j]
            p0, p1 = a['p'][-1], b['p'][0]
            d0, d1 = a['de'], b['ds']
            turn = math.degrees(math.atan2(d0[0] * d1[1] - d0[1] * d1[0], d0 @ d1)) # dương: rẽ phải (z hướng nam)
            if abs(turn) > 150 or b['v'] == a['u'] and abs(turn) > 120:
                continue
            gap = np.linalg.norm(p1 - p0)
            if gap < 0.05:
                gap = 0.05
            k = gap * (0.333 + 0.06 * abs(turn) / 90)
            t = np.linspace(0, 1, max(3, int(gap / 1.0) + 2))[:, None]
            c = (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * (p0 + d0 * k) + 3 * (1 - t) * t ** 2 * (p1 - d1 * k) + t ** 3 * p1
            s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
            m = max(3, int(math.ceil(s[-1] / 1.5)) + 1)
            q = np.stack([np.interp(np.linspace(0, s[-1], m), s, c[:, x]) for x in (0, 1)], axis=1)
            dr = np.gradient(q, axis=0)
            dr /= np.linalg.norm(dr, axis=1)[:, None] + 1e-9
            dr[0], dr[-1] = d0, d1
            ang = np.abs(np.diff(np.unwrap(np.arctan2(dr[:, 1], dr[:, 0]))))
            rad = float((s[-1] / (m - 1) / np.maximum(ang, 1e-6)).min())
            turns.append(dict(a=i, b=j, p=q, d=dr, at=len(rows), turn=turn, rad=rad))
            for x, z in zip(q, dr):
                rows.append([x[0], x[1], z[0], z[1], 3.0])
    np.array(rows, np.float32).tofile(TMP / 'turns.f32')
    pickle.dump((out, turns), open(TMP / 'lanes.pkl', 'wb'))
    print('làn', len(out), 'lối rẽ', len(turns), 'điểm đo', len(rows))


def trim(out, wide):
    arms = {}
    for l in out:
        for n, d in ((l['u'], l['d'][0]), (l['v'], -l['d'][-1])):
            arms.setdefault(n, []).append((math.atan2(d[1], d[0]), l['w'], l))
    for l in out:
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(l['p'], axis=0), axis=1))])
        total = s[-1]
        cut = []
        for n, d in ((l['u'], l['d'][0]), (l['v'], -l['d'][-1])):
            me = math.atan2(d[1], d[0])
            need = 1.0
            for a, w, o in arms[n]:
                g = abs(math.remainder(a - me, 2 * math.pi))
                if g > 0.25 and g < 2.75: # đường khác: lùi ra khỏi lòng đường đó
                    need = max(need, min((w / 2 + l['w'] / 2 * abs(math.cos(g))) / math.sin(max(g, 0.6)) + 3.0, 18))
                elif g >= 2.75:
                    need = max(need, 4.0)
            cut.append(need)
        k = min(1.0, 0.7 * total / sum(cut))
        a, b = cut[0] * k, total - cut[1] * k
        m = max(3, int(math.ceil((b - a) / STEP)) + 1)
        q = np.linspace(a, b, m)
        for name in ('p', 'c', 'r'):
            l[name] = np.stack([np.interp(q, s, l[name][:, x]) for x in (0, 1)], axis=1)
        for name in ('y', 'bike', 'left', 'dip'):
            l[name] = np.interp(q, s, l[name])
        dd = np.gradient(l['p'], axis=0)
        dd /= np.linalg.norm(dd, axis=1)[:, None] + 1e-9
        l['ds'], l['de'] = dd[0], dd[-1]
        l['len'] = float(np.linalg.norm(np.diff(l['p'], axis=0), axis=1).sum())
    return out


def fix():
    """Đọc kết quả thử thân xe thật trên làn đã nướng, ghi lại chỗ phải sửa rồi nướng lại."""
    v = np.fromfile(TMP / 'verify.f32', np.float32).reshape(-1, 5)
    f = TMP / 'fix.pkl'
    todo = pickle.load(open(f, 'rb')) if f.exists() else {}
    segs = json.loads((HERE / 'data/traffic.json').read_text())['segs']
    arr = np.fromfile(HERE / 'data/traffic.f32', np.float32).reshape(-1, 7)
    num = dict(xe_may=0, bo_xe_may=0, bo_o_to=0, bo_xe_lon=0)
    for key, s in zip(json.loads((TMP / 'keys.json').read_text()), segs):
        r = v[s['at']:s['at'] + s['n']]
        a = arr[s['at']:s['at'] + s['n']]
        t = todo.setdefault(tuple(key), dict(pull=np.zeros(s['n']), car=True, big=True, bike=True))

        def rough(y, base):  # gờ, bậc: mặt đường nhảy so với hai điểm bên cạnh
            y = np.where(np.isnan(y), base, y)
            j = np.zeros(len(y))
            j[1:-1] = np.abs(y[2:] - 2 * y[1:-1] + y[:-2]) / 2
            return y, j > 0.3
        yb, jb = rough(r[:, 0], a[:, 1] + a[:, 6])
        yc, jc = rough(r[:, 2], a[:, 1])
        badb, badc = (r[:, 1] > 0) | jb, (r[:, 3] > 0) | jc
        if s['ok'] & 2 and badc.any():
            t['car'] = False; num['bo_o_to'] += 1
        if s['ok'] & 4 and (r[:, 4] > 0).any():
            t['big'] = False; num['bo_xe_lon'] += 1
        had = t['pull'].copy()
        for i in np.nonzero(badb)[0]:  # xe máy vướng ở mép: chạy sát vào giữa làn hơn
            if had[i] > 0.95 or badc[i]:
                if t['bike']:
                    t['bike'] = False; num['bo_xe_may'] += 1
                break
            d = np.abs(np.arange(s['n']) - i)
            t['pull'] = np.maximum(t['pull'], np.clip(1.35 - d / 9, 0, 1) if had[i] > 0.4 else np.clip(0.75 - d / 9, 0, 1))
            num['xe_may'] += 1
        for what, bad, on in (('xe máy', badb, 1), ('ô tô', badc, 2)):
            if s['ok'] & on and bad.any():
                i = int(np.nonzero(bad)[0][0])
                print('  %s vướng %d điểm trong đoạn dài %d m%s, ở (%.0f, %.0f)%s' % (what, bad.sum(), s['len'], ' (rẽ)' if not s['w'] else '', a[i, 0], -a[i, 2], ' gờ' if (jb if on == 1 else jc)[i] else ''))
        t['y'], t['dip'] = yc, yb - yc
    pickle.dump(todo, open(f, 'wb'))
    print('sửa', num)
    bake()


def bake():
    out, turns = pickle.load(open(TMP / 'lanes.pkl', 'rb'))
    raw = np.fromfile(TMP / 'turns.out', np.float32).reshape(-1, COLS, 2)
    ped = folk()
    good = []
    todo = pickle.load(open(TMP / 'fix.pkl', 'rb')) if (TMP / 'fix.pkl').exists() else {}

    def mend(key, l):
        t = todo.get(key)
        l['walk'] = True
        if not t:
            return
        l['bike'] = l['bike'] * (1 - t['pull'])
        l['walk'], l['car'], l['big'] = t['bike'], l['car'] and t['car'], l['big'] and t['big'] and t['car']
        if 'y' in t:
            soft = lambda q: np.concatenate([q[:1], q[1:-1] / 2 + (q[:-2] + q[2:]) / 4, q[-1:]])
            l['y'], l['dip'] = soft(t['y']), soft(t['dip'] * (1 - t['pull']))
    for i, l in enumerate(out):
        mend((0, i), l)
    for ti, t in enumerate(turns):
        t['id'] = ti
        n = len(t['p'])
        y = raw[t['at']:t['at'] + n, :, 0]
        mask = raw[t['at']:t['at'] + n, :, 1]
        a, b = out[t['a']], out[t['b']]
        cs, ok = clear(mask, CAR)
        _, okb = clear(mask, BIKE)
        _, okh = clear(mask, BIG, True)
        mid = int(np.abs(cs).argmin())
        if np.isnan(y[:, 16]).any():
            continue
        near = np.array([np.linalg.norm(ped[:, :2] - p, axis=1).min() for p in t['p']]).min()
        t['car'] = bool(ok[:, mid].all() and near > 1.3 and a['car'] and b['car'] and t['rad'] > 2.4)
        t['big'] = bool(okh[:, mid].all() and near > 1.6 and a['big'] and b['big'] and t['rad'] > 5.0)
        bike = np.linspace(a['bike'][-1], b['bike'][0], n)
        right = np.stack([-t['d'][:, 1], t['d'][:, 0]], axis=1)
        bad = 0
        for i in range(n):
            j = int(np.abs(cs - bike[i]).argmin())
            bad += not okb[i, j]
        if bad:
            if okb[:, mid].all():
                bike = bike * (1 - np.sin(np.linspace(0, math.pi, n)))
            else:
                continue
        t['bike'] = bike
        t['dip'] = smooth(np.array([np.interp(bike[i], OFF[~np.isnan(y[i])], y[i][~np.isnan(y[i])]) for i in range(n)]) - y[:, 16], 1)
        t['dip'][0], t['dip'][-1] = a['dip'][-1], b['dip'][0]
        t['y'] = smooth(y[:, 16], 1)
        mend((1, ti), t)
        t['bike'][0], t['bike'][-1] = a['bike'][-1], b['bike'][0]
        t['y'][0], t['y'][-1] = a['y'][-1], b['y'][0]
        t['dip'][0], t['dip'][-1] = a['dip'][-1], b['dip'][0]
        good.append(t)
    # chỉ giữ phần mạng mà xe máy đi mãi không cụt; ô tô, xe lớn có mạng con riêng
    def core(ok_lane, ok_turn):
        d = nx.DiGraph()
        d.add_edges_from((t['a'], t['b']) for t in good if ok_turn(t))
        if not d:
            return set()
        return {n for n in max(nx.strongly_connected_components(d), key=len) if ok_lane(out[n])}
    for l in out:
        l['all'] = True
    bikes = core(lambda l: l['walk'], lambda t: t['walk'] and out[t['a']]['walk'] and out[t['b']]['walk'])
    cars = core(lambda l: l['car'], lambda t: t['car'])
    bigs = core(lambda l: l['big'], lambda t: t['big'])
    ids = {n: i for i, n in enumerate(sorted(bikes | cars | bigs))}
    segs, data, keys = [], [], []

    def pace(p, top):  # m/s: chậm lại ở chỗ cong, đo độ cong trên cung khoảng 8 m
        d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        at = lambda q: np.column_stack([np.interp(q, d, p[:, 0]), np.interp(q, d, p[:, 1])])
        u, v = p - at(np.maximum(d - 4, 0)), at(np.minimum(d + 4, d[-1])) - p
        bend = np.abs(np.arctan2(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0], (u * v).sum(1)))
        k = bend / np.maximum((np.linalg.norm(u, axis=1) + np.linalg.norm(v, axis=1)) / 2, 1.0)
        return np.clip(np.sqrt(2.4 / np.maximum(k, 1e-4)), 2.4, top)

    def put(p, y, bike, left, top, dip):
        at = len(data)
        for q in zip(p[:, 0], y, p[:, 1], bike, left, pace(p, top), dip):
            data.append(q)
        return at, len(p), round(float(np.linalg.norm(np.diff(np.column_stack([p, y]), axis=0), axis=1).sum()), 2)

    def level(n):
        return (1 if n in bikes else 0) | (2 if n in cars else 0) | (4 if n in bigs else 0)
    for n in ids:
        l = out[n]
        at, m, ln = put(l['p'], l['y'], l['bike'], l['left'], 14.5 if len(l['p']) > 200 else 10.5 if l['w'] >= 7 else 7.8, l['dip'])
        segs.append(dict(at=at, n=m, len=ln, w=round(l['w'], 1), ok=level(n), next=[], hit=[], turn=0))
        keys.append((0, n))
    node_turns = {}
    for t in good:
        if t['a'] not in ids or t['b'] not in ids:
            continue
        ok = level(t['a']) & level(t['b']) & ((1 if t['walk'] else 0) | (2 if t['car'] else 0) | (4 if t['big'] else 0))
        if not ok:
            continue
        at, m, ln = put(t['p'], t['y'], t['bike'], np.zeros(len(t['p'])), 10.5, t['dip'])
        k = len(segs)
        segs.append(dict(at=at, n=m, len=ln, w=0, ok=ok, next=[ids[t['b']]], hit=[], turn=round(t['turn'])))
        keys.append((1, t['id']))
        segs[ids[t['a']]]['next'].append(k)
        node_turns.setdefault(out[t['a']]['v'], []).append((k, t))
    for list_ in node_turns.values():
        for i, (k, t) in enumerate(list_):
            for k2, t2 in list_[i + 1:]:
                if t['a'] == t2['a']:
                    continue
                g = np.linalg.norm(t['p'][:, None] - t2['p'][None], axis=2).min()
                if g < 3.2:
                    segs[k]['hit'].append(k2)
                    segs[k2]['hit'].append(k)
    for s in segs:
        assert s['next'], s
    (TMP / 'keys.json').write_text(json.dumps([[int(a), int(b)] for a, b in keys]))
    arr = np.array(data, np.float32)
    arr.tofile(HERE / 'data/traffic.f32')
    note = 'Làn chạy cho xe NPC, tools/traffic.py. traffic.f32: mỗi điểm x, y, z (Godot), xe máy lệch phải, còn lấn trái được (m), tốc độ nên chạy (m/s), mặt đường chỗ xe máy cao hơn giữa làn (m). ok: 1 xe máy, 2 ô tô, 4 xe lớn.'
    (HERE / 'data/traffic.json').write_text(json.dumps({'note': note, 'segs': segs}, ensure_ascii=False, separators=(',', ':')))
    km = lambda s: sum(segs[ids[n]]['len'] for n in s) / 1000
    print('làn xe máy %.1f km, ô tô %.1f km, xe lớn %.1f km; %d đoạn, %d điểm' % (km(bikes), km(cars), km(bigs), len(segs), len(data)))


if __name__ == '__main__':
    TMP.mkdir(exist_ok=True)
    {'graph': graph, 'lanes': lanes, 'bake': bake, 'fix': fix}[sys.argv[1]]()
