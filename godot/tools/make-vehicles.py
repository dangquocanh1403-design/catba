#!/usr/bin/env python3
"""Dựng xe cho game (thư mục vehicles/): ô tô gầm cao, ô tô bốn cửa, xe điện chở khách 14 chỗ, xe tay ga, xe số.

Chạy: python3 tools/make-vehicles.py --out=vehicles [--only=xe_dien,xe_khach]   (cần `pip install bpy pillow numpy`, khoảng 1 phút)
Mọi hình khối tự dựng ở đây, không lấy mẫu của ai. Kích thước, màu và chữ xem vehicles/NGUON.md. Trục, vật liệu: tools/vehicle_kit.py.
Vật thể trong mỗi tệp: than (thân), banh_* (bánh), cua (cửa lái), cua_sau_t / cua_sau_p (cửa sau trái, phải), volang / co_lai (vô lăng, cổ lái), chan_chong. Gốc xe nằm giữa hai trục, trên mặt đường."""
import sys, os, math, json
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vehicle_kit import *
from PIL import Image, ImageDraw, ImageFont

ARG = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
OUT = os.path.abspath(ARG.get("out", "vehicles"))
ONLY = ARG.get("only", "")
os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)


# ---------------------------------------------------------------- ô tô

def pick(v, f, m, keys):
    """Tách các mặt có màu trong `keys`."""
    ix, nv, nf, nm = {}, [], [], []
    for q, k in zip(f, m):
        if k in keys:
            for i in q:
                if i not in ix:
                    ix[i] = len(nv)
                    nv.append(v[i])
            nf.append(tuple(ix[i] for i in q))
            nm.append(k)
    return nv, nf, nm


def edge_pull(v, f, d):
    """Thu mép hở của tấm vào `d` mét để lộ khe giữa hai tấm."""
    cnt, nb = {}, {}
    for q in f:
        for a, b in zip(q, q[1:] + q[:1]):
            k = (min(a, b), max(a, b))
            cnt[k] = cnt.get(k, 0) + 1
            nb.setdefault(a, set()).add(b)
            nb.setdefault(b, set()).add(a)
    edge = {i for k, c in cnt.items() if c == 1 for i in k}
    out = [Vector(p) for p in v]
    for i in edge:
        ins = [Vector(v[j]) - Vector(v[i]) for j in nb[i] if j not in edge]
        if ins:
            out[i] = out[i] + sum(ins, Vector()).normalized() * d
        else:  # góc tấm: kéo chéo
            s = sum([(Vector(v[j]) - Vector(v[i])).normalized() for j in nb[i]], Vector())
            if s.length > .3:
                out[i] = out[i] + s.normalized() * d * 1.3
    return [tuple(p) for p in out]


def frame(v, f, w):
    """Viền đen quanh ô kính: trả về (kính, viền)."""
    me = bpy.data.meshes.new("k")
    me.from_pydata(v, [], f)
    bm = bmesh.new()
    bm.from_mesh(me)
    r = bmesh.ops.inset_region(bm, faces=bm.faces[:], thickness=w, depth=0, use_even_offset=True, use_boundary=True)
    rim = set(r["faces"])
    bm.verts.index_update()
    V = [tuple(q.co) for q in bm.verts]
    F = [tuple(q.index for q in g.verts) for g in bm.faces]
    M = ["vien" if g in rim else "kinh" for g in bm.faces]
    bm.free()
    return V, F, M


CARS = {
    # Mỗi trạm: y, gầm, nửa rộng, cao vai, cao nóc, nửa rộng nóc
    "suv": {
        "r": .335, "w": .215, "rim": "nam", "ax": 1.29, "clad": True,
        "st": [(2.10, .40, .62, .66, .72, .46), (2.06, .27, .76, .80, .87, .56), (1.92, .22, .845, .90, .965, .62), (1.62, .21, .875, .945, 1.02, .645), (1.22, .21, .885, .97, 1.055, .65),
               (.92, .21, .888, .985, 1.075, .66), (.62, .21, .89, .99, 1.27, .645), (.18, .21, .89, .995, 1.545, .60), (-.32, .21, .89, 1.0, 1.60, .605), (-.39, .21, .89, 1.002, 1.602, .605),
               (-1.05, .21, .89, 1.015, 1.585, .595), (-1.12, .21, .89, 1.018, 1.578, .592), (-1.62, .23, .88, 1.03, 1.53, .57), (-1.72, .24, .875, 1.03, 1.505, .565), (-2.00, .27, .85, 1.02, 1.115, .60), (-2.06, .32, .81, .93, .99, .57), (-2.08, .44, .70, .76, .80, .48)],
        "cowl": 5, "a": 6, "head": 7, "b": (8, 9), "c": (10, 11), "roof": 13, "deck": 14, "seat": (.0, -.92), "trunk": False},
    "sedan": {
        "r": .32, "w": .205, "rim": "muoi", "ax": 1.34, "clad": False,
        "st": [(2.27, .38, .60, .56, .61, .44), (2.23, .24, .74, .68, .74, .54), (2.08, .18, .835, .77, .835, .61), (1.74, .17, .87, .83, .905, .64), (1.30, .17, .88, .865, .95, .65),
               (.96, .17, .885, .885, .975, .66), (.60, .17, .887, .90, 1.17, .635), (.08, .17, .887, .91, 1.405, .575), (-.34, .17, .887, .918, 1.445, .575), (-.41, .17, .887, .92, 1.445, .575),
               (-1.07, .17, .885, .935, 1.395, .56), (-1.14, .17, .885, .938, 1.38, .555), (-1.18, .17, .884, .94, 1.37, .552), (-1.24, .175, .883, .942, 1.35, .548), (-1.80, .19, .865, .955, 1.045, .63), (-2.10, .21, .84, .955, 1.03, .62), (-2.27, .25, .80, .90, .975, .58), (-2.31, .40, .70, .74, .78, .48)],
        "cowl": 5, "a": 6, "head": 7, "b": (8, 9), "c": (10, 11), "roof": 13, "deck": 14, "seat": (.02, -.90), "trunk": True},
    "nho": {
        "r": .285, "w": .175, "rim": "nam", "ax": 1.19, "clad": False, "like": "suv", "file": "oto_nho", "sx": .34,
        "st": [(1.83, .38, .56, .62, .67, .42), (1.79, .25, .68, .75, .81, .50), (1.68, .20, .755, .84, .90, .56), (1.44, .19, .785, .885, .965, .585), (1.14, .18, .795, .905, 1.01, .59),
               (.92, .18, .798, .915, 1.03, .595), (.62, .18, .80, .925, 1.24, .585), (.16, .18, .80, .935, 1.46, .545), (-.34, .18, .80, .945, 1.495, .55), (-.41, .18, .80, .947, 1.495, .55),
               (-.98, .18, .80, .965, 1.475, .54), (-1.05, .18, .80, .968, 1.468, .537), (-1.38, .19, .79, .985, 1.43, .52), (-1.48, .20, .785, .985, 1.405, .515), (-1.70, .22, .765, .975, 1.06, .54), (-1.75, .28, .73, .89, .95, .52), (-1.77, .40, .64, .72, .76, .44)],
        "cowl": 5, "a": 6, "head": 7, "b": (8, 9), "c": (10, 11), "roof": 13, "deck": 14, "seat": (.0, -.80), "trunk": False},
    "taxi": {
        "r": .33, "w": .205, "rim": "op", "ax": 1.30, "clad": True, "like": "suv", "file": "oto_taxi",
        "st": [(2.12, .40, .60, .60, .65, .44), (2.08, .26, .75, .73, .79, .54), (1.95, .20, .84, .83, .895, .61), (1.64, .19, .872, .89, .975, .64), (1.26, .19, .882, .925, 1.035, .65),
               (1.00, .19, .885, .945, 1.065, .655), (.66, .19, .885, .955, 1.27, .64), (.16, .19, .885, .97, 1.525, .595), (-.34, .19, .885, .985, 1.575, .60), (-.41, .19, .885, .987, 1.575, .60),
               (-1.05, .19, .885, 1.02, 1.545, .585), (-1.12, .19, .885, 1.025, 1.535, .582), (-1.52, .21, .878, 1.055, 1.475, .555), (-1.66, .22, .872, 1.06, 1.43, .545), (-2.02, .26, .845, 1.04, 1.125, .59), (-2.09, .32, .80, .93, .99, .56), (-2.11, .44, .69, .76, .80, .47)],
        "cowl": 5, "a": 6, "head": 7, "b": (8, 9), "c": (10, 11), "roof": 13, "deck": 14, "seat": (.03, -.92), "trunk": False},
    "ban_tai": {
        "r": .385, "w": .265, "rim": "nam", "ax": 1.61, "clad": True, "like": "pickup", "file": "oto_ban_tai", "lift": .14,
        "st": [(2.62, .52, .68, .80, .87, .52), (2.58, .38, .82, .97, 1.05, .62), (2.44, .34, .905, 1.07, 1.15, .69), (2.10, .33, .928, 1.115, 1.205, .715), (1.66, .33, .932, 1.14, 1.245, .72),
               (1.26, .33, .934, 1.15, 1.265, .72), (.94, .33, .935, 1.155, 1.47, .695), (.46, .33, .935, 1.16, 1.765, .64), (-.08, .33, .935, 1.165, 1.815, .645), (-.15, .33, .935, 1.165, 1.815, .645),
               (-.78, .33, .935, 1.17, 1.80, .635), (-.85, .33, .935, 1.17, 1.795, .632), (-1.00, .33, .935, 1.17, 1.775, .625), (-1.10, .33, .935, 1.17, 1.215, .72), (-1.17, .33, .935, 1.17, 1.17, .775), (-1.8, .34, .935, 1.17, 1.17, .775), (-2.52, .40, .93, 1.17, 1.17, .775), (-2.59, .44, .915, 1.155, 1.155, .765), (-2.61, .52, .87, 1.10, 1.10, .74)],
        "cowl": 5, "a": 6, "head": 7, "b": (8, 9), "c": (10, 11), "roof": 12, "deck": 13, "bed": (14, 16), "seat": (.13, -.56), "trunk": False},
    "van": {
        "r": .335, "w": .215, "rim": "op", "ax": 1.86, "clad": False, "like": "van", "file": "xe_16_cho", "lift": .30, "sx": .46,
        "st": [(2.82, .46, .68, .74, .80, .50), (2.78, .30, .84, .94, 1.02, .62), (2.62, .25, .945, 1.05, 1.15, .72), (2.36, .24, .978, 1.12, 1.24, .75), (2.12, .24, .985, 1.17, 1.33, .76),
               (1.98, .24, .985, 1.19, 1.39, .76), (1.62, .24, .985, 1.20, 1.80, .765), (1.12, .24, .985, 1.21, 2.27, .75), (.56, .24, .985, 1.22, 2.365, .775), (.46, .24, .985, 1.22, 2.37, .775),
               (-.62, .24, .985, 1.22, 2.38, .775), (-.71, .24, .985, 1.22, 2.38, .775), (-1.60, .24, .985, 1.22, 2.375, .775), (-1.69, .24, .985, 1.22, 2.375, .775), (-2.56, .26, .982, 1.22, 2.35, .77), (-2.74, .28, .975, 1.215, 2.31, .76), (-2.84, .32, .955, 1.18, 1.30, .74), (-2.88, .38, .93, 1.00, 1.08, .70), (-2.90, .48, .84, .74, .78, .60)],
        "cowl": 5, "a": 6, "head": 7, "b": (8, 9), "c": (10, 11), "roof": 15, "deck": 16, "panes": (11, 13), "seat": (.98, -2.30), "trunk": False},
}


def seat(p, x, y, z, col="da_xam", wide=.52, back=.64, head=True, tilt=16, side=True):
    r = Matrix.Translation((x, y, z))
    t = math.radians(tilt)
    p.box((x, y + .02, z + .02), (wide, .52, .15), col, .05, 3, (.06, 0, 0))
    b = Vector((x, y - .24, z + .06))
    up = Vector((0, -math.sin(t), math.cos(t)))
    p.box(tuple(b + up * back / 2), (wide * .96, .13, back), col, .05, 3, (t, 0, 0), taper=(.86, .8))
    if side:
        for s in (-1, 1):
            p.box((x + s * wide * .46, y + .02, z + .06), (.07, .46, .14), col, .03, 2)
            q = b + up * back * .42
            p.box((x + s * wide * .44, q.y + .05, q.z), (.07, .13, back * .7), col, .03, 2, (t, 0, 0))
    if head:
        h = b + up * (back + .13)
        p.box(tuple(h), (.27, .10, .18), col, .045, 3, (t, 0, 0))
        for s in (-1, 1):
            p.tube([tuple(h - up * .16 + Vector((s * .06, 0, 0))), tuple(h + Vector((s * .06, 0, 0)))], .007, "crom", 6)
    return p


def steering(name, r=.185):
    p = Part()
    n = 40
    pts = [(r * math.cos(2 * math.pi * k / n), 0, r * math.sin(2 * math.pi * k / n)) for k in range(n)]
    v = []
    for k in range(n):
        a = 2 * math.pi * k / n
        for j in range(8):
            b = 2 * math.pi * j / 8
            q = r + .0145 * math.cos(b)
            v.append((q * math.cos(a), .0145 * math.sin(b), q * math.sin(a)))
    f = [(i * 8 + j, ((i + 1) % n) * 8 + j, ((i + 1) % n) * 8 + (j + 1) % 8, i * 8 + (j + 1) % 8) for i in range(n) for j in range(8)]
    p.raw(v, f, "da_den")
    p.box((0, .012, -.01), (.15, .035, .11), "nhua", .02, 3)
    for a in (0, math.pi, math.pi * 1.5):
        c = Vector((math.cos(a), 0, math.sin(a)))
        p.box(tuple(c * r * .62), (r * .62 if abs(c.x) > .5 else .045, .018, .035 if abs(c.x) > .5 else r * .62), "nhua_xam", .006)
    p.tube([(0, .02, 0), (0, .30, 0)], .03, "nhua", 10)
    return p.build(name)


def label(p, shell, words, s, y, z, size, m, lift=.004):
    """Chữ dán lên hông xe (s = 1 bên phải), từng đỉnh chiếu vào thân."""
    t = Part().text(words, (0, 0, 0), size, m, Matrix(), 0.0)
    v = []
    for q in t.v:
        w = Vector((s * 3, y + q[0] * s, z + q[1]))
        h = shell.ray_cast(w, Vector((-s, 0, 0)))
        v.append((h[0].x + s * lift, w.y, w.z) if h[0] else (s * .9, w.y, w.z))
    p.raw(v, t.f, m)


def car(kind):
    C = CARS[kind]
    like = C.get("like", kind)  # kiểu đuôi: suv (cửa hậu dốc), sedan (cốp), pickup (thùng hở), van (đuôi đứng)
    side = C.get("sx", .37)  # người lái ngồi lệch trái
    bed = C.get("bed", (99, 99))
    st = C["st"]
    n = len(st)
    v = []
    for y, z0, hw, zb, zr, wr in st:
        half = [(0, z0), (hw * .80, z0), (hw * .965, z0 + .07), (hw, z0 + .46 * (zb - z0)), (hw * .985, zb - .10 * min(1, (zb - z0) / .7)), (hw * .945, zb), (wr + .035, zr - .055 if zr - zb > .16 else zb + (zr - zb) * .62), (wr * .93, zr - .012), (0, zr + .014)]
        ring = half + [(-x, z) for x, z in half[-2:0:-1]]
        v += [(x, y, z) for x, z in ring]
    K = 16
    f, m = [], []
    cw, a, hd, (b0, b1), (c0, c1), rf, dk = C["cowl"], C["a"], C["head"], C["b"], C["c"], C["roof"], C["deck"]
    for i in range(n - 1):
        for k in range(K):
            right = k < 8  # nửa đầu vòng: x dương (bên phải)
            h = k if right else 15 - k
            sd = "p" if right else "t"
            f.append((i * K + k, i * K + (k + 1) % K, (i + 1) * K + (k + 1) % K, (i + 1) * K + k))
            q = "son"
            front, rear = a <= i < b0, b1 <= i < c0
            if h == 0:
                q = "gam"
            elif 1 <= h <= 4 and (front or rear):
                q = ("cua_c" if front else "cua_s") + sd
            elif h == 5 and (front or rear):
                q = ("kinh_c" if front else "kinh_s") + sd
            elif h == 5 and i in C.get("panes", ()):
                q = "kinh_%d%s" % (i, sd)
            elif bed[0] <= i < bed[1] and h >= 6:
                q = "ho"  # miệng thùng xe: bỏ mặt này
            elif h == 5 and c1 <= i < rf and like == "suv":
                q = "kinh_h" + sd
            elif h == 5 and (i == b0 or i == c0 or cw <= i < a):
                q = "tru"
            elif h == 7 and cw <= i < hd:
                q = "kinh_t"
            elif h == 7 and rf <= i < dk:
                q = "kinh_sau"
            elif h >= 6 and 1 <= i < cw:
                q = "capo"
            elif like in ("suv", "van") and i >= rf and h >= 4 and i < n - 2:
                q = "cop"
            elif like == "sedan" and i >= dk and h >= 6 and i < n - 2:
                q = "cop"
            m.append(q)
    for e in (0, n - 1):  # bịt hai đầu
        o = e * K
        for k in range(8):
            q = [o + k, o + k + 1, o + (15 - k), o + (16 - k) % 16]
            q = [i for j, i in enumerate(q) if i not in q[:j]]
            if len(q) > 2:
                f.append(tuple(q))
                m.append("son")
    v, f, m = evaluate(v, f, m, sub=2)
    shell = tree(v, f)
    body, door = Part(), Part()
    back = {"p": Part()} if like == "van" else {"t": Part(), "p": Part()}  # cửa sau mở được; xe 16 chỗ chỉ có cửa lùa bên phải
    r, ax, W = C["r"], C["ax"], C["st"][5][2]
    arch = [cylinder((0, s * ax, r + .005), r + .055, x0, x1) for s in (1, -1) for x0, x1 in ((W - .30, 1.3), (-1.3, -W + .30))]
    groups = ["son", "gam", "tru", "capo", "cop", "cua_cp", "cua_sp", "cua_st", "cua_ct"]
    for g in groups:
        gv, gf, gm = pick(v, f, m, {g})
        if not gf:
            continue
        if g not in ("gam", "tru"):
            gv = edge_pull(gv, gf, .0032)
        col = {"gam": "lot", "tru": "nhua"}.get(g, "son")
        gv, gf, gm = evaluate(gv, gf, col, solid=.022, solid_mat="noi_that", rim=99)
        gv, gf, gm = cut(gv, gf, gm, arch)
        (door if g == "cua_ct" else back.get(g[-1], body) if g.startswith("cua_s") else body).raw(gv, gf, gm)
    for g in sorted(set(m)):
        if g.startswith("kinh"):
            gv, gf, gm = pick(v, f, m, {g})
            V, F, M = frame(gv, gf, .032 if g in ("kinh_t", "kinh_sau") else .022)
            P = door if g == "kinh_ct" else back.get(g[-1], body) if g.startswith("kinh_s") and g != "kinh_sau" else body
            a_, b_, c_ = pick(V, F, M, {"vien"})
            a_, b_, c_ = evaluate(a_, b_, "nhua", solid=.016)
            P.raw(a_, b_, c_)
            P.raw(*pick(V, F, M, {"kinh"}))
    # hốc bánh
    for s in (1, -1):
        for x0, x1 in ((W - .30, W - .02), (-W + .30, -W + .02)):
            p = [(x0, r + .057), (x1, r + .057)]
            body.lathe(p, (0, s * ax, r + .005), "lot", n=20, a0=0.0, a1=math.pi)
            body.lathe([(x0, .02), (x0, r + .057)], (0, s * ax, r + .005), "lot", n=20, a0=-.2, a1=math.pi + .2)
        if C["clad"]:  # ốp hốc bánh nhựa đen
            for sx in (1, -1):
                vv = []
                for k in range(25):
                    low = .30 if like != "pickup" else .02
                    t = -low + (math.pi + low * 2) * k / 24
                    for q in (.050, .062, .098, .104):
                        yy, zz = s * ax + (r + q) * math.cos(t), r + .005 + (r + q) * math.sin(t)
                        h = shell.ray_cast(Vector((sx * 1.5, yy, max(zz, .30))), Vector((-sx, 0, 0)))
                        x = abs(h[0].x) if h[0] else W
                        vv.append((sx * (x + (.012 if q in (.062, .098) else -.012)), yy, zz))
                fc = grid_faces(25, 4)
                body.add(vv, fc if sx * s > 0 else fc, "nhua")
    front_y, rear_y = st[0][0], st[-1][0]
    if C["clad"]:
        for s in (1, -1):
            body.box((s * (W - .012), 0, .27), (.05, 2 * ax - 2 * r - .22, .10), "nhua", .015)
            up = lambda y, d: (s * .555, y, shell.ray_cast(Vector((s * .555, y, 3)), Vector((0, 0, -1)))[0].z + d)
            body.tube([up(.02, -.005), up(-.10, .035), up(-.6, .038), up(-1.2, .038), up(-1.42, .034), up(-1.54, -.005)], .013, "nhom", 8)
    for i in (a, b0, b1, c0, c1):  # khung cửa đen bên trong, che khe giữa các cánh cửa
        y, z0, hw, z1 = st[i][:4]
        for s in (1, -1):
            hit = [shell.ray_cast(Vector((s * 2, y, z0 + .05 + (z1 - z0 - .06) * k / 6)), Vector((-s, 0, 0)))[0] for k in range(7)]
            body.add([(h.x - s * .034, y + dy, h.z) for h in hit if h for dy in (-.075, .075)], grid_faces(sum(1 for h in hit if h), 2), "nhua", solid=.012)
    # đèn, lưới tản nhiệt, cản: miếng ốp chiếu lên thân
    zb = st[2][3]
    F = Vector((0, -1, 0))
    dz = {"pickup": .17, "van": .07}.get(like, 0)
    lamp = [(.30, front_y, zb - .13), (.80, front_y - .22, zb - .055), (.80, front_y - .22, zb - .15), (.33, front_y, zb - .20)]
    for s in (1, -1):
        def q(l): return [(s * x, y, z) for x, y, z in l]
        view = (-s * .55, -1, -.10)
        body.patch(shell, q([(.27, front_y, zb - .105), (.83, front_y - .25, zb - .035), (.83, front_y - .25, zb - .17), (.30, front_y, zb - .225)]), view, "nhua", 14, 5, .004)
        body.patch(shell, q([(.32, front_y, zb - .125), (.80, front_y - .23, zb - .06), (.80, front_y - .23, zb - .10), (.33, front_y, zb - .155)]), view, "den_truoc", 12, 3, .010, .006)
        for i in range(3):
            c = q([(.42 + .12 * i, front_y, zb - .17 + .012 * i)])[0]
            h = shell.ray_cast(Vector(c) - Vector(view).normalized() * 1.5, Vector(view).normalized())
            if h[0]:
                body.lathe([(-.004, .031, "crom"), (.008, .031, "crom"), (.008, .025, "den_truoc"), (.013, .001, "den_truoc")], tuple(h[0]), "crom", n=18, axis="Z", rot=h[1].to_track_quat("Z", "Y").to_matrix())
        body.patch(shell, q([(.56, front_y, .43 + dz), (.74, front_y - .1, .46 + dz), (.74, front_y - .1, .34 + dz), (.60, front_y, .33 + dz)]), (-s * .3, -1, 0), "nhua", 6, 4, .004)
        body.patch(shell, q([(.60, front_y, .415 + dz), (.70, front_y - .1, .43 + dz), (.70, front_y - .1, .385 + dz), (.62, front_y, .375 + dz)]), (-s * .3, -1, 0), "den_truoc", 5, 2, .010)
        # đèn hậu
        zt = st[-3][3]
        wide = W / .89
        if like == "pickup":
            Q = [(.70, rear_y, zt - .10), (.97, rear_y + .14, zt - .10), (.97, rear_y + .14, zt - .46), (.70, rear_y, zt - .46)]
        elif like == "van":
            Q = [(.78, rear_y, 1.16), (1.02, rear_y + .16, 1.16), (1.02, rear_y + .16, .74), (.78, rear_y, .74)]
        elif like == "suv":
            Q = [(.34, rear_y, zt - .07), (.86, rear_y + .22, zt - .02), (.86, rear_y + .22, zt - .20), (.36, rear_y, zt - .19)]
        else:
            Q = [(.38, rear_y, zt - .10), (.82, rear_y + .22, zt - .055), (.82, rear_y + .22, zt - .18), (.42, rear_y, zt - .20)]
        if like == "suv":
            Q = [(x * wide, y, z) for x, y, z in Q]
        body.patch(shell, q(Q), (-s * .6, 1, -.05), "nhua", 14, 5, .004)
        Q = [Vector(p) for p in Q]
        c = sum(Q, Vector()) / 4
        body.patch(shell, q([tuple(c + (p - c) * .90) for p in Q]), (-s * .6, 1, -.05), "den_sau", 14, 4, .010, .006)
        body.patch(shell, q([(.58, rear_y, .40), (.74, rear_y + .1, .41), (.74, rear_y + .1, .365), (.59, rear_y, .355)]), (-s * .3, 1, 0), "den_sau", 5, 2, .006)
    body.patch(shell, [(-.27, front_y, zb - .12), (.27, front_y, zb - .12), (.27, front_y, zb - .20), (-.27, front_y, zb - .20)], F, "nhua", 14, 3, .004)
    body.patch(shell, [(-.27, front_y, zb - .135), (.27, front_y, zb - .135), (.27, front_y, zb - .145), (-.27, front_y, zb - .145)], F, "crom", 14, 1, .010)
    if like in ("pickup", "van"):
        g0, g1, gw = zb - .125, zb - (.40 if like == "pickup" else .27), .40 if like == "pickup" else .30
        body.patch(shell, [(-gw, front_y, g0), (gw, front_y, g0), (gw * .86, front_y, g1), (-gw * .86, front_y, g1)], F, "nhua", 18, 8, .012)
        for i in range(4 if like == "pickup" else 2):
            z = g0 - .045 - i * .068
            body.patch(shell, [(-gw * .93, front_y, z), (gw * .93, front_y, z), (gw * .92, front_y, z - .022), (-gw * .92, front_y, z - .022)], F, "nhua_xam" if like == "pickup" else "crom", 16, 1, .022)
    body.patch(shell, [(-.50, front_y, .50 + dz), (.50, front_y, .50 + dz), (.44, front_y, .33 + dz), (-.44, front_y, .33 + dz)], F, "nhua", 18, 5, .004)
    for i in range(4):
        z = .475 - i * .038 + dz
        body.patch(shell, [(-.46, front_y, z), (.46, front_y, z), (.46, front_y, z - .010), (-.46, front_y, z - .010)], F, "nhua_xam", 16, 1, .010)
    hz = shell.ray_cast(Vector((0, 4, .42 + dz)), F)[0].y
    body.box((0, hz + .018, .42 + dz), (.52, .012, .112), "bien_so", .004)
    B = Vector((0, 1, 0))
    body.patch(shell, [(-.62, rear_y, .47 + dz), (.62, rear_y, .47 + dz), (.60, rear_y, .33 + dz), (-.60, rear_y, .33 + dz)], B, "nhua", 20, 4, .004)
    pz = {"sedan": .62, "van": .66}.get(like, .76)
    if like == "pickup":  # cản sau mạ, biển số nằm trên cản
        body.box((0, rear_y - .035, .50), (1.74, .15, .17), "nhua_xam", .04, 3)
        body.box((0, rear_y - .085, .575), (.90, .10, .02), "nhua", .006)
    hz = shell.ray_cast(Vector((0, -4, pz)), B)[0].y
    body.patch(shell, [(-.30, rear_y, pz + .09), (.30, rear_y, pz + .09), (.30, rear_y, pz - .09), (-.30, rear_y, pz - .09)], B, "nhua", 12, 4, .004)
    body.box((0, hz - .016, pz), (.33, .012, .165), "bien_so", .004)
    if like == "suv":
        body.patch(shell, [(-.36, rear_y, zt - .115), (.36, rear_y, zt - .115), (.36, rear_y, zt - .150), (-.36, rear_y, zt - .150)], B, "den_sau", 16, 2, .010, .004)
        ye = st[rf][0]
        tz = lambda x, y: shell.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))[0].z
        body.sheet([[(x, y, (tz(x * .95, ye + .14) if y < ye + .12 else tz(x, y)) + d) for x in (-.52 * wide, -.40, -.2, 0, .2, .40, .52 * wide)] for y, d in ((ye + .22, .002), (ye + .12, .008), (ye - (.02 if kind == "suv" else .0), .002), (ye - (.14 if kind == "suv" else .055), -.022 if kind == "suv" else -.012))], "son", 1, .016, "son")
        body.box((0, ye - (.148 if kind == "suv" else .06), tz(0, ye + .14) - (.032 if kind == "suv" else .022)), (.30, .012, .012), "den_sau", .003)
    # tay nắm cửa, gương, gạt nước, ăng ten
    for s in (1, -1):
        for y, P in ((st[b0][0] + .16, door if s < 0 else body), (st[c0][0] + .20, back.get("t" if s < 0 else "p", body))):
            z = st[8][3] - .115
            h = shell.ray_cast(Vector((s * 2, y, z)), Vector((-s, 0, 0)))
            x = h[0].x
            P.patch(shell, [(x, y - .10, z + .028), (x, y + .10, z + .028), (x, y + .10, z - .028), (x, y - .10, z - .028)], (-s, 0, 0), "nhua", 6, 3, .002)
            P.box((x + s * .022, y, z + .004), (.016, .19, .024), "son", .007, 2)
            for dy in (-.075, .075):
                P.box((x + s * .008, y + dy, z + .004), (.03, .025, .02), "son", .004)
        P = door if s < 0 else body
        y, z = st[a][0] - .06, st[a][3] + .045
        P.tube([(s * (W - .06), y, z - .02), (s * (W + .03), y + .01, z + .0)], .018, "nhua", 8)
        P.loft([(s * (W + .10), y + .10, z + .05, .055, .03), (s * (W + .10), y + .075, z + .05, .095, .062), (s * (W + .10), y + .02, z + .05, .108, .073), (s * (W + .10), y - .012, z + .05, .106, .071)], "son", 12, 1, .6)
        P.box((s * (W + .10), y - .018, z + .05), (.185, .006, .118), "guong", .02, 3)
        P.box((s * (W + .165), y + .055, z + .05), (.06, .012, .012), "cam", .004)
    ws = st[cw]
    for x0, x1 in ((-.50, .02), (.05, .50)):
        h0 = shell.ray_cast(Vector((x0, ws[0] - .03, 3)), Vector((0, 0, -1)))[0]
        h1 = shell.ray_cast(Vector((x1, ws[0] - .14, 3)), Vector((0, 0, -1)))[0]
        body.tube([tuple(h0 + Vector((0, .02, .012))), tuple(h1 + Vector((0, 0, .02)))], .006, "nhua", 6)
        body.box(tuple((h0 + h1) / 2 + Vector((.06, 0, .012))), (.42, .012, .014), "nhua", .003, rot=(0, 0, math.atan2(h1.y - h0.y, h1.x - h0.x)))
    body.loft([(0, st[rf][0] + .30, st[rf - 1][4] + .02, .03, .02), (0, st[rf][0] + .20, st[rf - 1][4] + .045, .022, .04), (0, st[rf][0] + .13, st[rf - 1][4] + .05, .008, .045)], "son", 8)
    # khoang lái
    sy0, sy1 = C["seat"]
    zf = st[8][1] + .05 + C.get("lift", 0)
    ye = {"van": -2.70, "pickup": -1.02}.get(like, -1.425 if kind != "nho" else -1.25)
    body.box((0, (.925 + ws[0] - .92 + ye) / 2, zf), (2 * W - .16, .925 + ws[0] - .92 - ye, .03), "tham", .004)
    body.box((0, ws[0] - .02, zf + .27), (2 * W - .18, .03, .55), "noi_that", .004)
    zd = ws[3]
    dw = W - .10
    body.loft([(0, ws[0] + .02, zd - .06, dw - .03, .06), (0, ws[0] - .16, zd - .05, dw, .09), (0, ws[0] - .34, zd - .09, dw, .10), (0, ws[0] - .40, zd - .15, dw - .01, .06)], "noi_that", 14, 1, .5)
    body.box((-side, ws[0] - .33, zd + .015), (.30, .10, .07), "nhua", .02)
    body.box((-side, ws[0] - .386, zd + .02), (.25, .008, .05), "man_hinh", .003)
    body.box((0, ws[0] - .41, zd - .02), (.26, .018, .16), "man_hinh", .01, 2, (-.12, 0, 0))
    for x in (-.70, .70, -.12, .12):
        body.box((x, ws[0] - .425, zd - .10), (.12, .01, .05), "nhua_xam", .003)
    body.box((0, sy0 + .10, zf + .15), (.22, 1.0 if like != "van" else .5, .28), "noi_that", .03)
    body.tube([(0, sy0 + .28, zf + .28), (0, sy0 + .25, zf + .40)], .014, "crom", 8)
    body.lathe([(-.03, .001), (-.02, .026), (.02, .026), (.03, .001)], (0, sy0 + .25, zf + .41), "da_den", n=14, axis="Z")
    for x in (-side, side):
        seat(body, x, sy0, zf + .27, wide=.52 if kind != "nho" else .48)
    rows = [(sy1, 1.34 * wide)]
    if like == "van":
        rows += [(sy1 + k * .83, 1.18) for k in (1, 2, 3)]
    for yy, wd in rows:
        x0 = 0 if wd > 1.2 else -.27
        body.box((x0, yy + .02, zf + .28), (wd, .48, .17), "da_xam", .05, 3)
        body.box((x0, yy - .28 + (.06 if like == "pickup" else 0), zf + .62), (wd, .15, .62), "da_xam", .05, 3, (.30 if like in ("suv", "sedan") else .16, 0, 0))
        for k in (-1, 0, 1):
            body.box((x0 + k * wd * .31, yy - (.40 if like in ("suv", "sedan") else .33 if like == "van" else .27), zf + .98), (.25, .09, .15), "da_xam", .04, 2, (.30 if like in ("suv", "sedan") else .16, 0, 0))
    if like == "pickup":  # lòng thùng, vách, ốp miệng thùng, khung thể thao
        y0, y1 = st[14][0] + .02, st[16][0] - .02
        ym, yl = (y0 + y1) / 2, y0 - y1
        body.box((0, ym, .74), (1.58, yl, .03), "nhua", .004)
        for i in range(9):
            body.box((-.68 + i * .17, ym, .760), (.05, yl - .06, .014), "nhua_xam", .004, 1)
        for s in (1, -1):
            body.box((s * .785, ym, .955), (.03, yl, .43), "nhua", .006)
            body.box((s * .845, ym, 1.182), (.15, yl + .02, .026), "nhua", .010)
            body.box((s * .70, st[-1][0] + ax - 0 if False else -ax, .87), (.20, .86, .26), "nhua", .05, 3)
            body.tube([(s * .80, -1.98, 1.19), (s * .76, -1.55, 1.46), (s * .70, -1.27, 1.60), (s * .66, -1.20, 1.62)], .030, "nhua", 12)
        body.tube([(-.68, -1.21, 1.62), (.68, -1.21, 1.62)], .030, "nhua", 12, 0)
        body.box((0, y0 - .01, .955), (1.58, .03, .43), "nhua", .006)
        body.box((0, y1 + .02, .955), (1.58, .035, .43), "nhua", .006)
        body.box((0, y1 - .02, 1.182), (1.80, .09, .026), "nhua", .010)
        for s in (1, -1):  # bậc lên xuống
            body.box((s * (W + .035), .05, .36), (.16, 1.75, .045), "nhua", .015)
            body.box((s * (W + .035), .05, .385), (.12, 1.55, .008), "nhom", .003)
        body.patch(shell, [(-.22, rear_y, zt - .055), (.22, rear_y, zt - .055), (.22, rear_y, zt - .125), (-.22, rear_y, zt - .125)], B, "nhua", 10, 2, .010)
    if like == "van":  # khe cửa lùa, cửa hậu hai cánh, bậc, ghế phụ, cục lạnh nóc
        for s in (1, -1):
            body.patch(shell, [(s * W, -.64, 1.075), (s * W, -2.45, 1.075), (s * W, -2.45, 1.05), (s * W, -.64, 1.05)], (-s, 0, 0), "nhua", 20, 1, .003)
            body.patch(shell, [(s * W, 1.25, .50), (s * W, -2.40, .50), (s * W, -2.40, .43), (s * W, 1.25, .43)], (-s, 0, 0), "nhua", 40, 1, .004)
        body.patch(shell, [(-.006, rear_y, 1.95), (.006, rear_y, 1.95), (.006, rear_y, .52), (-.006, rear_y, .52)], B, "lot", 1, 14, .006)
        body.box((.10, rear_y - .02, .92), (.12, .03, .035), "nhua", .008)
        body.box((0, rear_y - .05, .42), (1.70, .16, .10), "nhua", .03)
        body.box((W - .02, -.08, .30), (.14, .95, .05), "nhua", .012)
        body.box((0, -1.1, 2.405), (.95, 1.25, .13), "trang", .05, 3, taper=(.9, .88))
    if kind == "taxi":  # mào taxi, chữ hông xe
        zt2 = shell.ray_cast(Vector((0, -.05, 3)), Vector((0, 0, -1)))[0].z
        body.box((0, -.05, zt2 + .012), (.52, .16, .03), "nhua", .01)
        body.box((0, -.05, zt2 + .080), (.46, .13, .115), "trang", .03, 3, taper=(.9, .7))
        for s in (1, -1):
            body.text("TAXI", (0, -.05 + s * .062, zt2 + .078), .085, "ngoc", (Matrix.Rotation(math.pi, 4, "Z") if s > 0 else Matrix()) @ Matrix.Rotation(math.radians(76), 4, "X"))
            label(back["t" if s < 0 else "p"], shell, "TAXI ĐIỆN", s, -.78, .80, .115, "trang")
            label(back["t" if s < 0 else "p"], shell, "CÁT BÀ", s, -.78, .67, .080, "trang")
            label(door if s < 0 else body, shell, "XANH", s, .14, .74, .15, "trang")
    door.box((-W + .075, st[a][0] - .48, st[8][3] - .22), (.06, .50, .05), "nhua", .015)
    door.box((-W + (.105 if like != "sedan" else .15), st[a][0] - .46, st[8][1] + .22), (.05, .60, .14), "nhua", .02)
    h = shell.ray_cast(Vector((0, st[hd][0] - .05, 1.0)), Vector((0, 0, 1)))[0]
    body.box((0, h.y, h.z - .10), (.22, .025, .065), "nhua", .012)
    hinge = (-W, st[a][0], 0)
    door.v = [tuple(Vector(p) - Vector(hinge)) for p in door.v]
    objs = [(body.build("than"), (0, 0, 0)), (door.build("cua"), hinge)]
    for sd, P in back.items():
        s = -1 if sd == "t" else 1
        P.box((s * (W - (.075 if like != "van" else .06)), (st[b1][0] + st[c0][0]) / 2, st[8][3] - .22), (.06, .42, .05), "nhua", .015)  # tay vịn trong cửa
        pin = (s * W, st[b1][0], 0)
        P.v = [tuple(Vector(p) - Vector(pin)) for p in P.v]
        objs.append((P.build("cua_sau_" + sd), pin))
    for s, sx in ((1, "t"), (1, "p"), (-1, "t"), (-1, "p")):
        g = -1 if sx == "t" else 1
        objs.append((car_wheel("banh_%s%s" % ("truoc_" if s > 0 else "sau_", sx), r, C["w"], C["rim"], g), (g * (W - C["w"] / 2 - .012), s * ax, r)))
    objs.append((steering("volang"), (-side, sy0 + .44, zf + .68)))
    finish(objs, [], OUT + "/" + {"suv": "oto_gam_cao", "sedan": "oto_bon_cua"}.get(kind, C.get("file", kind)) + ".glb")


# ---------------------------------------------------------------- xe điện 14 chỗ

def bus_art(name, paint, dark, big, small, num):
    """Hình in trên vỏ xe điện: nửa trên ảnh là mặt trước (2 m x 1 m), nửa dưới là hông bệ ghế và dải mép mui."""
    S = 2048
    im = Image.new("RGB", (S, S), paint)
    d = ImageDraw.Draw(im)
    font = lambda z, b=True: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if b else ""), z)
    px = lambda x, z: (int((x + 1.0) * 1024), int((1.2 - z) * 1024))  # x ngang mét, z cao từ 0,2 m tới 1,2 m
    # vùng đen dưới kính lái, mép dưới lượn quanh đèn
    low = [(-.80, .98), (-.80, .90), (-.72, .80), (-.60, .755), (-.46, .76), (-.36, .82), (-.24, .895), (-.10, .915)]
    top = [(-.80, 1.2), (.80, 1.2)]
    pts = low + [(-x, z) for x, z in low[::-1]]
    fine = []
    for a, b in zip(pts, pts[1:]):
        fine += [a]
    for _ in range(3):
        q = [fine[0]]
        for a, b in zip(fine, fine[1:]):
            q += [(a[0] * .75 + b[0] * .25, a[1] * .75 + b[1] * .25), (a[0] * .25 + b[0] * .75, a[1] * .25 + b[1] * .75)]
        fine = q + [fine[-1]]
    d.polygon([px(*p) for p in top + fine[::-1]], fill="#18191b")
    def check(x0, y0, x1, y1, c, col):
        for i, x in enumerate(range(x0, x1, c)):
            for j, y in enumerate(range(y0, y1, c)):
                if (i + j) % 2 == 0:
                    d.rectangle([x, y, min(x + c, x1) - 1, min(y + c, y1) - 1], fill=col)
    a, b = px(-.80, .66), px(.80, .545)
    check(a[0], a[1], b[0], b[1], 30, "#f3f3ea")
    f = font(98)
    w = d.textlength(big, f)
    d.rectangle([1024 - w / 2 - 30, a[1] - 4, 1024 + w / 2 + 30, b[1] + 4], fill=paint)
    d.text((1024, (a[1] + b[1]) // 2), big, font=f, fill=dark, anchor="mm")
    # rãnh cản dưới, đèn sương mù nằm trong rãnh
    d.rounded_rectangle([*px(-.66, .505), *px(.66, .44)], 32, fill="#1a1b1d")
    # hông: hàng 1024-1400, sọc ca rô và số xe
    check(0, 1130, S, 1300, 42, "#f3f3ea")
    for cx in (256, 768, 1280, 1792):
        d.rounded_rectangle([cx - 90, 1110, cx + 90, 1320], 30, fill=paint)
        d.text((cx, 1215), num, font=font(130), fill="#c41f1f", anchor="mm")
    # mép mui trước: chữ
    d.text((1024, 1500), small, font=font(92), fill=dark, anchor="mm")
    # phù hiệu tròn dán trên kính, vẽ ở góc
    d.ellipse([60, 1640, 460, 1960], fill="#f4f4f0", outline=dark, width=16)
    d.text((260, 1800), num, font=font(190), fill="#c41f1f", anchor="mm")
    im.save(OUT + "/" + name, quality=92, method=6)


def shuttle():
    body, W = Part(), .755
    r, fy, ry = .29, 1.42, -1.42
    # mặt trước: lưới theo đường biên dọc x ngang, cong về sau ở hai bên
    prof = [(2.40, .27), (2.50, .33), (2.545, .44), (2.55, .56), (2.545, .68), (2.53, .80), (2.50, .92), (2.46, 1.03), (2.40, 1.16), (2.29, 1.38), (2.13, 1.60), (1.92, 1.80), (1.68, 1.955), (1.42, 2.045)]
    xs = [0, .15, .30, .45, .58, .68, .735]
    def P(i, x):
        y, z = prof[i]
        u = abs(x) / W
        return (x, y - .30 * u ** 2.6 - .10 * max(0, u - .8) * 5 * .5, z)
    cols = [-x for x in xs[::-1]] + xs[1:]
    rows = [[P(i, x) for x in cols] for i in range(len(prof))]
    for i, rw in enumerate(rows):  # bẻ mép ra hông: chân mặt nạ rộng, lên kính lái thu lại thành cột cong
        z = prof[i][1]
        wrap = .34 if z < .75 else (.30 if z < 1.0 else .13)
        l, q = rw[0], rw[-1]
        rows[i] = [(-W, l[1] - wrap, z), (-W, l[1] - .07, z)] + rw + [(W, q[1] - .07, z), (W, q[1] - wrap, z)]
    n, k = len(rows), len(rows[0])
    v = [p for q in rows for p in q]
    f = grid_faces(n, k)
    m = []
    for i in range(n - 1):
        for j in range(k - 1):
            glass = 7 <= i <= 11 and 3 <= j <= k - 5
            m.append("kinh_t" if glass else ("khung" if 7 <= i else "vo"))
    v, f, m = evaluate(v, f, m, sub=2)
    f = [tuple(reversed(q)) if (Vector(v[q[1]]) - Vector(v[q[0]])).cross(Vector(v[q[2]]) - Vector(v[q[1]])).dot(Vector((v[q[0]][0] * .3, 1, .3))) < 0 else q for q in f]
    shell = tree(v, f)
    def front_u(p):  # nhìn từ trước: x dương nằm bên trái ảnh; phần bẻ ra hông tính theo chiều dài thật
        y = P(2, max(-.735, min(.735, p[0])))[1]
        far = abs(p[0]) + max(0.0, y - p[1] - .12)
        return .5 - math.copysign(min(far, .99), p[0]) / 2
    for g in ("vo", "khung"):
        gv, gf, gm = pick(v, f, m, {g})
        gv, gf, gm = evaluate(gv, gf, "vo", solid=.02, solid_mat="nhua")
        uv = []
        for q, c in zip(gf, gm):
            if c != "vo":
                uv.append(None)
            elif g == "vo":
                uv.append([(front_u(gv[i]), .5 + (gv[i][2] - .2) / 2) for i in q])
            elif sum(gv[i][2] for i in q) / len(q) > 1.90 and abs(sum(gv[i][0] for i in q) / len(q)) < .62:
                uv.append([((1 - gv[i][0] * .95) / 2, .27 + (gv[i][2] - 1.99) / 1.4) for i in q])
            else:
                uv.append([(.5 + .001 * i, .16) for i in range(len(q))])
        body.raw(gv, gf, gm, uv)
    gv, gf, gm = pick(v, f, m, {"kinh_t"})
    V, F, M = frame(gv, gf, .022)
    body.raw(*evaluate(*pick(V, F, M, {"vien"})[:2], "nhua", solid=.012))
    body.raw(*pick(V, F, M, {"kinh"}))
    # phù hiệu số xe dán trên kính
    c = shell.ray_cast(Vector((.36, 5, 1.62)), Vector((0, -1, 0)))
    N = c[1] if c[1].y > 0 else -c[1]
    X = Vector((0, 0, 1)).cross(N).normalized()
    Y = N.cross(X)
    ring = [c[0] + N * .006 - X * (.13 * math.cos(2 * math.pi * i / 28)) + Y * (.085 * math.sin(2 * math.pi * i / 28)) for i in range(28)]
    body.raw([tuple(p) for p in ring], [tuple(range(28))[::-1]], ["vo"], [[(.127 - .097 * math.cos(2 * math.pi * i / 28), 1 - .879 + .078 * math.sin(2 * math.pi * i / 28)) for i in range(28)][::-1]])
    # đèn pha đôi tròn, xi nhan, đèn sương mù
    for s in (1, -1):
        for x, z, q in ((.43, .835, .062), (.575, .845, .062)):
            h = shell.ray_cast(Vector((s * x, 5, z)), Vector((0, -1, 0)))
            nn = (h[1] if h[1].y > 0 else -h[1]).lerp(Vector((0, 1, 0)), .5).normalized()
            body.lathe([(-.04, q * 1.12, "nhua"), (.018, q * 1.12, "crom"), (.020, q, "crom"), (.004, q * .96, "den_truoc"), (.014, q * .55, "den_truoc"), (.017, .001, "den_truoc")], tuple(h[0]), "crom", n=22, axis="Z", rot=nn.to_track_quat("Z", "Y").to_matrix())
        h = shell.ray_cast(Vector((s * .685, 5, .885)), Vector((0, -1, 0)))
        body.lathe([(0, .045, "nhua"), (.016, .04, "cam"), (.022, .001, "cam")], tuple(h[0]), "cam", n=16, axis="Z", rot=Vector((s * .5, 1, 0)).to_track_quat("Z", "Y").to_matrix())
        h = shell.ray_cast(Vector((s * .60, 5, .472)), Vector((0, -1, 0)))
        body.lathe([(0, .042, "crom"), (.014, .04, "crom"), (.012, .032, "den_truoc"), (.018, .001, "den_truoc")], tuple(h[0]), "crom", n=18, axis="Z", rot=Vector((s * .35, 1, 0)).to_track_quat("Z", "Y").to_matrix())
    h = shell.ray_cast(Vector((0, 5, .365)), Vector((0, -1, 0)))
    body.box((0, h[0].y + .012, .365), (.36, .01, .105), "bien_so", .004)
    # gạt nước lớn
    q0 = shell.ray_cast(Vector((.05, 5, 1.03)), Vector((0, -1, 0)))[0] + Vector((0, .02, 0))
    q1 = shell.ray_cast(Vector((-.30, 5, 1.42)), Vector((0, -1, 0)))[0] + Vector((0, .025, .015))
    body.tube([tuple(q0), tuple(q1)], .009, "nhua", 6)
    e = (q1 - q0).normalized()
    a_, b_ = q1 - e * .33, q1 + e * .16
    body.tube([tuple(shell.ray_cast(Vector((p.x, 5, p.z)), Vector((0, -1, 0)))[0] + Vector((0, .012, .006))) for p in (a_, q1, b_)], .007, "nhua", 6, 0)
    # gầm, bậc lên, sàn
    zf = .40
    body.box((0, .05, zf - .03), (1.44, 4.3, .06), "san", .006)
    body.box((0, 0, .27), (.55, 4.4, .12), "lot", .01)
    for s in (1, -1):
        body.box((s * .735, 0, .335), (.07, 2 * abs(fy) - 2 * r - .10, .15), "nhua", .012)
        body.box((s * .735, 1.98, .335), (.07, .42, .13), "nhua", .012)
        body.box((s * .70, 0, .428), (.13, 2.1, .006), "nhom", .002)
    for y in (fy, ry):
        body.box((0, y, r), (1.2, .08, .08), "thep", .01)
    # bệ ghế: (y sau, y trước, z trên)
    arch = [cylinder((0, y, r + .005), r + .06, x0, x1) for y in (fy, ry) for x0, x1 in ((.46, 1.2), (-1.2, -.46))]
    def base(y0, y1, z1, z0=.40, wheel=False, u0=0.0):
        t = Part().box((0, (y0 + y1) / 2, (z0 + z1) / 2), (2 * W - .03, y1 - y0, z1 - z0), "vo", .028, 3)
        gv, gf, gm = t.v, t.f, t.m
        if wheel:
            gv, gf, gm = cut(gv, gf, gm, arch)
        uv = [[(2 * u0 + (y1 - y0) / 2.0 * (1 if gv[i][0] < 0 else 0) + (gv[i][1] - y0) / 2.0 * (-1 if gv[i][0] < 0 else 1) - u0, .5 - (z1 - gv[i][2] + .02) / 2.3) for i in q] if abs((Vector(gv[q[1]]) - Vector(gv[q[0]])).cross(Vector(gv[q[2]]) - Vector(gv[q[1]])).normalized().x) > .8 else [(.5, .13)] * len(q) for q in gf]
        body.raw(gv, gf, gm, [u if c == "vo" else None for u, c in zip(uv, gm)])
    base(1.00, 1.80, .70, .33, True, .05)
    base(.10, .56, .74, u0=.265)
    base(-.72, -.26, .74, u0=.515)
    base(-2.36, -1.04, .74, .33, True, .06)
    for y in (fy, ry):
        for s in (1, -1):
            body.lathe([(s * .44, .02), (s * .44, r + .062), (s * .735, r + .062)], (0, y, r + .005), "lot", n=24, a0=-.15, a1=math.pi + .15)
            body.lathe([(s * .728, r + .058), (s * .752, r + .06), (s * .752, r + .092), (s * .728, r + .094)], (0, y, r + .005), "nhua", n=28, a0=-.10, a1=math.pi + .10)
    # ghế băng
    def bench(y, z, face=1, w=1.42, col="da_den"):
        body.box((0, y, z + .055), (w, .44, .11), col, .04, 3)
        yb = y - face * .235
        body.box((0, yb - face * .05, z + .42), (w, .085, .36), col, .04, 3, (face * .20, 0, 0))
        for i in range(1, 3):
            body.box((-w / 2 + w * i / 3, y, z + .110), (.008, .40, .006), "lot", 0.002, 1)
        for s in (1, -1):
            x = s * (w / 2 - .02)
            body.tube([(x, yb + face * .02, z - .02), (x, yb, z + .22), (x, yb - face * .03, z + .36)], .017, "nhua", 8)
            if s < 0 or y < .9:
                body.tube([(x, yb - face * .02, z + .33), (x, yb + face * .12, z + .335), (x, yb + face * .30, z + .26), (x, yb + face * .32, z + .10)], .015, "nhua", 8)
        body.tube([(-w / 2 + .10, yb - face * .11, z + .47), (w / 2 - .10, yb - face * .11, z + .47)], .014, "nhom", 8)
        for s in (1, -1):
            body.tube([(s * (w / 2 - .10), yb - face * .11, z + .47), (s * (w / 2 - .10), yb - face * .07, z + .42)], .012, "nhom", 6)
    bench(1.24, .70)
    bench(.33, .74)
    bench(-.49, .74)
    bench(-1.32, .74)
    bench(-2.10, .74, -1)
    # cột nhôm hình thang và mui
    for s in (1, -1):
        for y in (.80, -1.72):
            x = s * (W - .03)
            for dy in (0, .115):
                body.box((x, y + dy, (.42 + 1.985) / 2), (.032, .038, 1.565), "nhom", .008)
            for i in range(5):
                body.box((x, y + .057, .92 + i * .25), (.024, .11, .030), "nhom", .004)
        body.tube([(s * (W - .035), -1.68, 1.72), (s * (W - .035), .90, 1.72)], .011, "nhom", 8, 0)
    top = []
    for i, y in enumerate([1.62, 1.40, .9, .3, -.3, -.9, -1.5, -2.1, -2.42, -2.50]):
        z = [1.985, 2.045, 2.085, 2.10, 2.105, 2.10, 2.09, 2.07, 2.045, 2.02][i]
        top.append([(x, y, z - .012 * 0 - .11 * abs(x / .79) ** 4) for x in (-.79, -.74, -.60, -.35, 0, .35, .60, .74, .79)])
    t = Part().sheet([q[::-1] for q in top], "vo", 1, .022, "tran")
    body.raw(t.v, t.f, t.m, [[(.5, .16)] * len(q) if c == "vo" else None for q, c in zip(t.f, t.m)])
    for x in (-.45, -.15, .15, .45):  # gân dập trên mui
        t = Part().box((x, -.55, 2.083 - .11 * abs(x / .79) ** 4), (.05, 2.7, .024), "vo", .008)
        body.raw(t.v, t.f, t.m, [[(.5, .16)] * len(q) for q in t.f])
    for y in (1.0, .1, -.8, -1.7):
        body.box((0, y, 2.012), (1.40, .035, .025), "nhom", .004)
    body.box((0, .5, 2.02), (.12, .5, .025), "trang", .008)
    # táp lô, chân ga phanh, gương
    body.loft([(0, 2.36, .98, .60, .05), (0, 2.18, 1.00, .68, .08), (0, 2.03, .97, .69, .09), (0, 1.97, .90, .68, .07)], "nhua", 14, 1, .5)
    body.box((0, 2.14, .66), (1.36, .30, .54), "nhua", .04)
    body.box((-.38, 1.945, 1.03), (.30, .07, .08), "nhua", .02, 2, (.35, 0, 0))
    body.box((-.38, 1.91, 1.035), (.24, .01, .05), "man_hinh", .003, 1, (.35, 0, 0))
    for x in (-.46, -.30):
        body.box((x, 1.965, .52), (.07, .02, .09), "thep", .006, 1, (-.5, 0, 0))
    for s in (1, -1):
        body.tube([(s * (W - .01), 2.03, 1.17), (s * (W + .10), 2.07, 1.17), (s * (W + .16), 2.06, 1.20)], .014, "nhua", 8)
        body.loft([(s * (W + .155), 2.085, 1.31, .05, .09), (s * (W + .155), 2.06, 1.31, .085, .135), (s * (W + .155), 2.015, 1.31, .088, .14)], "nhua", 12, 1, .5)
        body.box((s * (W + .155), 2.012, 1.31), (.145, .006, .245), "guong", .02, 2)
    # đuôi: đèn, bậc, biển số
    for s in (1, -1):
        body.box((s * .64, -2.366, .60), (.13, .025, .20), "nhua", .01)
        body.box((s * .64, -2.380, .635), (.11, .016, .10), "den_sau", .006)
        body.box((s * .64, -2.380, .545), (.11, .016, .06), "cam", .006)
    body.box((0, -2.376, .60), (.33, .012, .16), "bien_so", .004)
    body.box((0, -2.50, .36), (1.30, .24, .035), "nhom", .01)
    for s in (1, -1):
        body.box((s * .5, -2.42, .32), (.05, .30, .06), "thep", .008)
    objs = [(body.build("than", weld=False), (0, 0, 0))]
    for y, a in ((fy, "truoc"), (ry, "sau")):
        for s, b in ((-1, "t"), (1, "p")):
            objs.append((car_wheel("banh_%s_%s" % (a, b), r, .165, "op", s), (s * .655, y, r)))
    objs.append((steering("volang", .20), (-.38, 1.70, 1.07)))
    finish(objs, [], OUT + "/xe_dien.glb")
    bus_art("xe_dien_vang.webp", "#f2c21a", "#1f6b34", "GREEN ISLAND", "THAM QUAN DU LỊCH CÁT BÀ", "22")
    bus_art("xe_dien_xanh.webp", "#22aebb", "#12404a", "CITY TOUR", "THAM QUAN DU LỊCH CÁT BÀ", "16")


# ---------------------------------------------------------------- xe khách, xe tải: thân hộp dựng bằng các lát cắt ngang

def slab(levels, ys, na=6, nf=12):
    """levels: (z, y mũi, y đuôi, nửa rộng, bo góc mũi, bo góc đuôi, độ cong mũi) từ dưới lên; ys: các vạch dọc hông từ sau ra trước.
    Trả về đỉnh, mặt, nhãn (tầng, mặt nào: P hông phải, T hông trái, F mũi, B đuôi, G góc mũi; thứ tự)."""
    V, tags = [], None
    for z, yf, yr, hw, rf, rr, bow in levels:
        ring, tag = [], []
        front = lambda x: yf - bow * (x / hw) ** 2
        yc = front(hw - rf) - rf
        for i, y in enumerate(ys):
            ring.append((hw, min(max(y, yr + rr), yc), z)); tag.append(("P", i))
        for k in range(na + 1):
            a = math.pi / 2 * k / na
            ring.append((hw - rf + rf * math.cos(a), yc + rf * math.sin(a), z)); tag.append(("GP", k))
        for k in range(1, nf):
            x = (hw - rf) * (1 - 2 * k / nf)
            ring.append((x, front(x), z)); tag.append(("F", k))
        for k in range(na + 1):
            a = math.pi / 2 * (1 - k / na)
            ring.append((-(hw - rf + rf * math.cos(a)), yc + rf * math.sin(a), z)); tag.append(("GT", k))
        for i, y in reversed(list(enumerate(ys))):
            ring.append((-hw, min(max(y, yr + rr), yc), z)); tag.append(("T", i))
        for k in range(na + 1):
            a = math.pi / 2 * k / na
            ring.append((-(hw - rr + rr * math.cos(a)), yr + rr - rr * math.sin(a), z)); tag.append(("BT", k))
        for k in range(1, nf):
            ring.append((-(hw - rr) * (1 - 2 * k / nf), yr, z)); tag.append(("B", k))
        for k in range(na + 1):
            a = math.pi / 2 * (1 - k / na)
            ring.append((hw - rr + rr * math.cos(a), yr + rr - rr * math.sin(a), z)); tag.append(("BP", k))
        V += ring
        tags = tag
    n = len(tags)
    f, t = [], []
    for i in range(len(levels) - 1):
        for k in range(n):
            a, b = tags[k], tags[(k + 1) % n]
            f.append((i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k))
            side = a[0] if a[0] == b[0] else (a[0] if a[0] in ("F", "B") else b[0] if b[0] in ("F", "B") else a[0] if a[0][0] in "GB" else b[0])
            t.append((i, side, min(a[1], b[1]) if a[0] == b[0] else a[1]))
    f.append(tuple(range(n))[::-1]); t.append((-1, "D", 0))
    f.append(tuple(range((len(levels) - 1) * n, len(levels) * n))); t.append((len(levels) - 1, "N", 0))
    return V, f, t


def split(v, f, m, body, door, door_key, arch, skin=.025, inner="noi_that"):
    """Tách mảng theo màu: kính có viền, tôn dày, cánh cửa riêng, khoét hốc bánh."""
    for g in sorted(set(m)):
        if g == "bo":
            continue
        gv, gf, _ = pick(v, f, m, {g})
        P = door if g.startswith(door_key) else body
        base = g.split(":")[-1]
        if base == "kinh":
            V, F, M = frame(gv, gf, .030)
            P.raw(*evaluate(*pick(V, F, M, {"vien"})[:2], "nhua", solid=.018))
            P.raw(*pick(V, F, M, {"kinh"}))
            continue
        if P is door:
            gv = edge_pull(gv, gf, .004)
        gv, gf, gm = evaluate(gv, gf, base, solid=skin, solid_mat=inner)
        if arch and P is body:
            gv, gf, gm = cut(gv, gf, gm, arch)
        P.raw(gv, gf, gm)


def wells(body, r, ys, W, wide=.34):
    for y in ys:
        for x0, x1 in ((W - wide, W - .015), (-W + wide, -W + .015)):
            body.lathe([(x0, r + .075), (x1, r + .075)], (0, y, r + .005), "lot", n=20, a0=-.12, a1=math.pi + .12)
            body.lathe([(x0, .02), (x0, r + .075)], (0, y, r + .005), "lot", n=20, a0=-.2, a1=math.pi + .2)


def big_mirror(p, s, a, b, h=.34, w=.20):
    """Gương xe lớn: tay đòn từ a tới b, mặt gương nhìn ra sau."""
    a, b = Vector((s * a[0], a[1], a[2])), Vector((s * b[0], b[1], b[2]))
    p.tube([tuple(a), tuple(a.lerp(b, .6) + Vector((0, 0, .05))), tuple(b)], .016, "nhua", 8)
    c = b - Vector((0, 0, h / 2))
    p.loft([(c.x, c.y + .07, c.z, w * .30, h * .36), (c.x, c.y + .04, c.z, w * .47, h * .48), (c.x, c.y - .03, c.z, w * .5, h * .5)], "nhua", 12, 1, .45)
    p.box((c.x, c.y - .034, c.z), (w * .84, .006, h * .86), "guong", .015, 2)


def coach():
    """Xe khách đường dài 10,6 m, hai trục: thân đỏ, nửa trên đen, vạch trắng chéo sau cửa lái như xe tuyến Hà Nội - Cát Bà."""
    body, door = Part(), Part()
    W, r, ax = 1.245, .49, 2.95
    ys = [-5.0, -3.75, -3.69, -2.46, -2.40, -1.17, -1.11, .12, .18, 1.41, 1.47, 2.70, 2.76, 3.42, 3.48, 4.36, 4.42, 4.80]
    lv = [(.30, 5.16, -5.20, 1.18, .30, .14, .10), (.38, 5.24, -5.26, 1.235, .30, .14, .12), (.72, 5.30, -5.30, W, .30, .14, .13), (1.05, 5.31, -5.30, W, .30, .14, .14), (1.28, 5.29, -5.30, W, .30, .14, .15), (1.52, 5.24, -5.29, W, .30, .14, .16),
          (2.05, 5.11, -5.26, 1.24, .30, .14, .17), (2.52, 4.97, -5.22, 1.228, .30, .14, .18), (2.80, 4.85, -5.19, 1.215, .30, .15, .19), (3.04, 4.70, -5.14, 1.195, .30, .17, .20), (3.17, 4.50, -5.05, 1.13, .32, .20, .20), (3.235, 4.20, -4.90, 1.00, .34, .24, .20)]
    v, f, t = slab(lv, ys)
    m = []
    for i, s, k in t:
        z = lv[i][0] if i >= 0 else 0
        q = "son"
        if s == "D":
            q = "lot"
        elif s == "N" or z >= 2.80:
            q = "nhua_bong"
        elif s in ("P", "T"):
            if k == 14 and .38 <= z < 2.8:  # cửa trước: bên trái là cửa lái
                q = ("cua" if s == "T" else "") + (":kinh" if z >= 1.28 else ":son")
            elif 1.52 <= z < 2.52:
                q = "o%s%d:kinh" % (s, k) if k % 2 == 0 and k <= 12 else "nhua_bong"
            elif z >= 1.28:
                q = "nhua_bong"
        elif s in ("F", "GP", "GT"):
            if z >= 1.28 and z < 2.80 and (s == "F" or (s == "GP" and k >= 2) or (s == "GT" and k < 4)):
                q = "truoc:kinh"
            elif z >= 1.05:
                q = "nhua_bong"
        elif s in ("B", "BT", "BP"):
            if 1.52 <= z < 2.52 and s == "B":
                q = "sau:kinh"
            elif z >= 1.28:
                q = "nhua_bong"
        m.append(q)
    shell = tree(v, f)
    arch = [cylinder((0, s * ax, r + .005), r + .07, x0, x1) for s in (1, -1) for x0, x1 in ((W - .34, 1.6), (-1.6, -W + .34))]
    split(v, f, m, body, door, "cua", arch)
    wells(body, r, (ax, -ax), W)
    F, B = Vector((0, -1, 0)), Vector((0, 1, 0))
    for s in (1, -1):
        R_ = (-s, 0, 0)
        # vạch trắng chéo và mảng đỏ hất lên sau cửa trước
        body.patch(shell, [(s * W, 3.30, 1.10), (s * W, 3.44, 1.10), (s * W, 2.92, 2.92), (s * W, 2.70, 2.92)], R_, "trang", 3, 14, .008)
        body.patch(shell, [(s * W, 2.72, 1.16), (s * W, 3.30, 1.10), (s * W, 2.98, 2.20), (s * W, 2.76, 2.10)], R_, "son", 4, 8, .006)
        body.patch(shell, [(s * W, 2.60, 1.33), (s * W, -5.05, 1.33), (s * W, -5.05, 1.295), (s * W, 2.60, 1.295)], R_, "bac", 40, 1, .005)
        # nắp hầm hàng, khe, tay nắm, đèn cạnh
        for y0, y1 in ((2.15, 1.05), (1.02, -.08), (-.11, -1.21), (-1.24, -2.15), (-3.75, -5.0)):
            for a, b, c, d in ((y0, y1, 1.02, 1.012), (y0, y1, .445, .437)):
                body.patch(shell, [(s * W, a, c), (s * W, b, c), (s * W, b, d), (s * W, a, d)], R_, "lot", 12, 1, .004)
            for y in (y0, y1):
                body.patch(shell, [(s * W, y + .004, 1.02), (s * W, y - .004, 1.02), (s * W, y - .004, .44), (s * W, y + .004, .44)], R_, "lot", 1, 6, .004)
            body.box((s * (W + .004), (y0 + y1) / 2, .60), (.012, .16, .05), "nhua", .004)
            body.box((s * (W + .006), y0 - .12, .50), (.014, .07, .025), "cam", .004)
        for i in range(7):
            body.patch(shell, [(s * W, -3.9, .92 - i * .055), (s * W, -4.8, .92 - i * .055), (s * W, -4.8, .895 - i * .055), (s * W, -3.9, .895 - i * .055)], R_, "nhua", 8, 1, .006)
        label(body, shell, "DU LỊCH CÁT BÀ", s, .30, 1.165, .235, "trang", .007)
        # cụm đèn đứng hai bên mũi
        q = lambda l: [(s * x, y, z) for x, y, z in l]
        view = (-s * .75, -1, 0)
        body.patch(shell, q([(.86, 5.3, 1.02), (1.23, 4.95, 1.10), (1.23, 4.95, .62), (.90, 5.3, .62)]), view, "nhua_bong", 10, 10, .006)
        for i in range(4):
            z = .99 - i * .095
            body.patch(shell, q([(.94, 5.3, z), (1.17, 5.05, z + .03), (1.17, 5.05, z - .035), (.95, 5.3, z - .065)]), view, "den_truoc", 8, 2, .013, .008)
        body.patch(shell, q([(.70, 5.3, .52), (.98, 5.2, .52), (.98, 5.2, .42), (.70, 5.3, .42)]), (-s * .3, -1, 0), "nhua", 6, 3, .006)
        body.patch(shell, q([(.75, 5.3, .50), (.90, 5.25, .50), (.90, 5.25, .44), (.75, 5.3, .44)]), (-s * .3, -1, 0), "den_truoc", 5, 2, .012)
        body.patch(shell, q([(1.02, -5.3, 1.18), (1.20, -5.24, 1.18), (1.20, -5.24, .62), (1.02, -5.3, .62)]), (-s * .3, 1, 0), "nhua_bong", 5, 10, .006)
        for z, c in ((1.10, "den_sau"), (.96, "den_sau"), (.82, "cam"), (.70, "trang")):
            body.patch(shell, q([(1.045, -5.3, z + .05), (1.175, -5.25, z + .05), (1.175, -5.25, z - .05), (1.045, -5.3, z - .05)]), (-s * .3, 1, 0), c, 4, 2, .014, .008)
        big_mirror(body, s, (1.0, 4.95, 2.72), (1.42, 5.32, 2.40), .46, .24)
    # mũi: viền kính, hốc gió, bảng tuyến, biển số vàng, gạt nước
    body.patch(shell, [(-.80, 5.3, .60), (.80, 5.3, .60), (.62, 5.3, .40), (-.62, 5.3, .40)], F, "nhua", 18, 4, .005)
    for i in range(3):
        body.patch(shell, [(-.74 + i * .04, 5.3, .565 - i * .05), (.74 - i * .04, 5.3, .565 - i * .05), (.74 - i * .04, 5.3, .552 - i * .05), (-.74 + i * .04, 5.3, .552 - i * .05)], F, "bac", 16, 1, .012)
    body.patch(shell, [(-.42, 5.3, .90), (.42, 5.3, .90), (.34, 5.3, .84), (-.34, 5.3, .84)], F, "bac", 12, 1, .010)
    h = shell.ray_cast(Vector((0, 9, .72)), F)[0]
    body.box((0, h.y + .012, .72), (.50, .012, .13), "bien_vang", .004)
    body.box((0, -5.312, .86), (.36, .012, .17), "bien_vang", .004)
    body.patch(shell, [(-.80, 5, 2.76), (.80, 5, 2.76), (.80, 5, 2.56), (-.80, 5, 2.56)], F, "nhua_bong", 16, 3, .008)
    tx = Part().text("HÀ NỘI - CÁT BÀ", (0, 0, 0), .145, "cam", Matrix(), 0.0)
    vv = []
    for a in tx.v:
        h = shell.ray_cast(Vector((-a[0], 9, 2.66 + a[1])), F)[0]
        vv.append((h.x, h.y + .016, h.z))
    body.raw(vv, tx.f, "cam")
    for x0, x1 in ((.75, .05), (-.05, -.75)):
        a = shell.ray_cast(Vector((x0, 9, 1.30)), F)[0]
        b = shell.ray_cast(Vector((x1, 9, 1.42)), F)[0]
        body.tube([tuple(a + Vector((0, .02, 0))), tuple(b + Vector((0, .035, 0)))], .010, "nhua", 6)
        b0, b1 = shell.ray_cast(Vector((x1, 9, 1.32)), F)[0], shell.ray_cast(Vector((x1, 9, 2.10)), F)[0]
        body.tube([tuple(b0 + Vector((0, .022, 0))), tuple(b1 + Vector((0, .022, 0)))], .009, "nhua", 6)
    body.patch(shell, [(-.85, -5.3, 1.24), (.85, -5.3, 1.24), (.85, -5.3, .98), (-.85, -5.3, .98)], B, "nhua_bong", 12, 3, .005)
    body.box((0, -5.29, .44), (2.1, .10, .13), "nhua", .03)
    # cục lạnh nóc
    body.box((0, -.9, 3.29), (1.75, 2.9, .17), "nhua_bong", .06, 3, taper=(.9, .92))
    for x in (-.42, .42):
        for y in (-.2, -1.6):
            body.lathe([(.0, .27), (.012, .27), (.012, .24), (.002, .03), (.02, .02), (.02, .001)], (x, y, 3.372), "nhua", n=20, axis="Z")
    # khung cửa đen quanh cửa trước, trụ trong
    for y in (3.45, 4.39):
        for s in (1, -1):
            body.box((s * (W - .055), y, 1.55), (.05, .10, 2.35), "nhua", .012)
    # trong xe: sàn, khoang lái, ghế
    zf = .98
    body.box((0, -.95, zf), (2.36, 8.5, .05), "tham", .005)
    body.box((0, 4.05, .60), (2.36, 1.55, .05), "tham", .005)
    body.box((0, 3.30, .80), (2.36, .05, .40), "noi_that", .005)
    body.box((0, -.95, 2.93), (2.30, 8.6, .04), "tran", .01)
    for s in (1, -1):
        body.box((s * .93, -.9, 2.58), (.42, 8.3, .20), "tran", .06, 3)
    body.loft([(0, 5.00, 1.22, 1.08, .10), (0, 4.82, 1.25, 1.12, .13), (0, 4.62, 1.20, 1.12, .14), (0, 4.52, 1.08, 1.10, .10)], "noi_that", 14, 1, .5)
    body.box((0, 4.85, .85), (2.2, .30, .60), "noi_that", .05)
    body.box((-.62, 4.60, 1.35), (.46, .12, .13), "nhua", .03, 2, (.3, 0, 0))
    body.box((-.62, 4.545, 1.36), (.36, .012, .09), "man_hinh", .004, 1, (.3, 0, 0))
    body.box((0, 4.56, 1.28), (.30, .02, .18), "man_hinh", .01, 2)
    seat(body, -.62, 3.88, .93, "da_den")
    body.box((-.62, 3.88, .76), (.42, .42, .28), "nhua", .03)
    for i in range(9):
        y = 2.55 - i * .86
        for x in (-.86, -.42, .42, .86):
            col = "da_be" if i % 9 != 99 else "da_xam"
            body.box((x, y, zf + .42), (.42, .46, .15), col, .05, 2)
            body.box((x, y - .30, zf + .86), (.40, .15, .84), col, .05, 2, (.26, 0, 0))
            body.box((x, y - .39, zf + 1.22), (.28, .06, .16), "do", .02, 1, (.26, 0, 0))
        for s in (1, -1):
            body.box((s * .64, y, zf + .19), (.70, .10, .36), "nhua", .02, 1)
    # cánh cửa lái: tay nắm
    door.box((-W - .012, 3.62, 1.12), (.02, .16, .035), "nhua", .008)
    body.box((-W + .01, 3.92, .36), (.14, .70, .05), "nhom", .012)
    hinge = (-W, 4.40, 0)
    door.v = [tuple(Vector(p) - Vector(hinge)) for p in door.v]
    objs = [(body.build("than"), (0, 0, 0)), (door.build("cua"), hinge)]
    for s, a in ((1, "truoc_"), (-1, "sau_")):
        for g, b in ((-1, "t"), (1, "p")):
            objs.append((car_wheel("banh_" + a + b, r, .28 if s > 0 else .50, "tai", g), (g * (W - (.28 if s > 0 else .50) / 2 - .02), s * ax, r)))
    objs.append((steering("volang", .22), (-.62, 4.42, 1.47)))
    finish(objs, [], OUT + "/xe_khach.glb")


def truck():
    """Xe tải nhỏ 1,5 tấn cabin lật, thùng kín: dài 5,35 m, rộng 1,78 m."""
    body, door = Part(), Part()
    W, r, ax = .87, .335, 1.36
    ys = [.98, 1.06, 1.14, 2.02, 2.08, 2.14]
    lv = [(.34, 2.42, .96, .82, .12, .05, .05), (.42, 2.475, .96, .86, .13, .05, .06), (.62, 2.50, .96, W, .14, .05, .07), (.86, 2.495, .96, W, .15, .05, .07), (1.08, 2.45, .96, W, .16, .05, .08), (1.18, 2.40, .96, W, .17, .05, .09),
          (1.26, 2.34, .96, .868, .18, .05, .10), (1.60, 2.17, .96, .85, .19, .05, .10), (1.86, 2.03, .965, .825, .20, .06, .10), (1.95, 1.94, .98, .79, .20, .08, .10), (2.00, 1.80, 1.02, .70, .20, .10, .10)]
    v, f, t = slab(lv, ys)
    m = []
    for i, s, k in t:
        z = lv[i][0] if i >= 0 else 0
        q = "son"
        if s == "D":
            q = "lot"
        elif s in ("P", "T") and k in (2,) and .42 <= z < 1.86:
            q = ("cua" if s == "T" else "cuap") + (":kinh" if z >= 1.18 and z < 1.86 else ":son")
        elif s in ("F", "GP", "GT") and 1.26 <= z < 1.86 and (s == "F" or (s == "GP" and k >= 3) or (s == "GT" and k < 3)):
            q = "truoc:kinh"
        elif s in ("F",) and 1.18 <= z < 1.26:
            q = "nhua"
        elif s == "B" and 1.26 <= z < 1.86:
            q = "sau:kinh"
        elif z < .42 and s in ("F", "GP", "GT"):
            q = "nhua"
        m.append(q)
    shell = tree(v, f)
    arch = [cylinder((0, ax, r + .005), r + .055, x0, x1) for x0, x1 in ((W - .30, 1.3), (-1.3, -W + .30))]
    door_p = Part()
    keep = [q for q in m]
    split(v, f, ["bo" if q.startswith("cuap") else q for q in keep], body, door, "cua:", arch)
    split(v, f, [q if q.startswith("cuap") else "bo" for q in keep], body, door_p, "cuap", None)
    body.raw(door_p.v, door_p.f, door_p.m)
    wells(body, r, (ax,), W, .30)
    F = Vector((0, -1, 0))
    for s in (1, -1):
        q = lambda l: [(s * x, y, z) for x, y, z in l]
        body.patch(shell, q([(.42, 2.5, .90), (.86, 2.28, .96), (.86, 2.28, .66), (.46, 2.5, .68)]), (-s * .6, -1, 0), "nhua_bong", 12, 8, .005)
        body.patch(shell, q([(.46, 2.5, .875), (.83, 2.30, .925), (.83, 2.30, .76), (.48, 2.5, .73)]), (-s * .6, -1, 0), "den_truoc", 12, 5, .012, .008)
        body.patch(shell, q([(.70, 2.45, .735), (.84, 2.28, .74), (.84, 2.28, .68), (.70, 2.45, .69)]), (-s * .6, -1, 0), "cam", 5, 2, .014)
        body.patch(shell, q([(.52, 2.5, .53), (.72, 2.45, .53), (.72, 2.45, .44), (.54, 2.5, .44)]), (-s * .3, -1, 0), "nhua", 6, 3, .006)
        body.patch(shell, q([(.57, 2.5, .515), (.67, 2.46, .515), (.67, 2.46, .455), (.57, 2.5, .455)]), (-s * .3, -1, 0), "den_truoc", 4, 2, .012)
        big_mirror(body, s, (.86, 2.10, 1.30), (1.02, 2.20, 1.72), .32, .19)
        P = door if s < 0 else body
        P.patch(shell, [(s * W, 1.20, 1.06), (s * W, 1.40, 1.06), (s * W, 1.40, 1.00), (s * W, 1.20, 1.00)], (-s, 0, 0), "nhua", 6, 2, .004)
        P.box((s * (W + .018), 1.30, 1.03), (.018, .17, .026), "nhua_xam", .007)
        body.box((s * (W - .05), 1.72, .33), (.13, .40, .05), "nhom", .010)
    body.patch(shell, [(-.36, 2.5, .90), (.36, 2.5, .90), (.33, 2.5, .73), (-.33, 2.5, .73)], F, "nhua", 14, 5, .005)
    for i in range(3):
        body.patch(shell, [(-.32, 2.5, .875 - i * .05), (.32, 2.5, .875 - i * .05), (.32, 2.5, .855 - i * .05), (-.32, 2.5, .855 - i * .05)], F, "crom" if i == 0 else "nhua_xam", 12, 1, .012)
    body.patch(shell, [(-.42, 2.5, .60), (.42, 2.5, .60), (.40, 2.5, .44), (-.40, 2.5, .44)], F, "nhua", 14, 4, .005)
    h = shell.ray_cast(Vector((0, 9, .52)), F)[0]
    body.box((0, h.y + .012, .52), (.42, .012, .115), "bien_vang", .004)
    for x0, x1 in ((.55, .02), (-.04, -.57)):
        a, b = shell.ray_cast(Vector((x0, 9, 1.25)), F)[0], shell.ray_cast(Vector((x1, 9, 1.33)), F)[0]
        body.tube([tuple(a + Vector((0, .015, 0))), tuple(b + Vector((0, .022, 0)))], .008, "nhua", 6)
    # khung gầm, bình dầu, chắn bùn, thùng kín
    for s in (1, -1):
        body.box((s * .34, -.55, .50), (.075, 4.3, .13), "lot", .01)
        body.box((s * .60, -.30 if s < 0 else -.20, .47), (.34, .72 if s < 0 else .55, .26), "nhom" if s < 0 else "nhua", .06, 3)
        body.box((s * .665, -2.02, .40), (.36, .012, .34), "lot", .004)
        body.tube([(s * .86, .55, .47), (s * .86, -.80, .47)], .018, "bac", 8, 0)
        body.tube([(s * .86, .55, .60), (s * .86, -.80, .60)], .018, "bac", 8, 0)
        for y in (.45, -.70):
            body.box((s * .86, y, .60), (.03, .04, .34), "bac", .005)
    body.tube([(-.72, -ax, r), (.72, -ax, r)], .06, "lot", 12)
    y0, y1, z0, z1, X = .88, -2.74, .80, 2.56, .89
    body.box((0, (y0 + y1) / 2, z0 - .05), (1.72, y0 - y1, .10), "lot", .01)
    body.box((0, (y0 + y1) / 2, (z0 + z1) / 2), (2 * X - .02, y0 - y1 - .02, z1 - z0), "trang", .012, 2)
    for s in (1, -1):
        for y in (y0, y1):
            body.box((s * X, y, (z0 + z1) / 2), (.06, .06, z1 - z0 + .03), "bac", .010)
        for z in (z0, z1):
            body.box((s * X, (y0 + y1) / 2, z), (.055, y0 - y1, .055), "bac", .010)
        for i in range(17):  # gân tôn thùng
            y = y0 - .20 - i * .20
            body.box((s * (X - .006), y, (z0 + z1) / 2), (.022, .075, z1 - z0 - .10), "trang", .008, 1)
    for y in (y0, y1):
        for z in (z0, z1):
            body.box((0, y, z), (2 * X, .055, .055), "bac", .010)
    for x in (-.86, .86, 0):
        body.box((x if x else 0, y1 - .012, (z0 + z1) / 2), (.05 if x else .014, .02, z1 - z0 - .06), "bac" if x else "lot", .003)
    for x in (-.14, .14):
        body.tube([(x, y1 - .035, z0 + .05), (x, y1 - .035, z1 - .05)], .013, "crom", 8, 0)
        body.box((x + math.copysign(.08, x), y1 - .04, 1.45), (.18, .02, .03), "crom", .005)
    for s in (1, -1):
        for z in (1.1, 1.7, 2.3):
            body.box((s * .85, y1 - .025, z), (.10, .02, .06), "bac", .005)
        body.box((s * .72, y1 + .02, .585), (.26, .03, .12), "nhua", .01)
        body.box((s * .77, y1 + .002, .585), (.12, .016, .09), "den_sau", .006)
        body.box((s * .66, y1 + .002, .585), (.07, .016, .09), "cam", .006)
    body.box((0, y1 + .03, .50), (1.60, .07, .10), "bac", .02)
    body.box((0, y1 - .01, .62), (.33, .012, .165), "bien_vang", .004)
    body.box((0, 1.36, 2.065), (1.15, .50, .24), "son", .08, 3, (.32, 0, 0), taper=(.86, .5))  # chụp gió
    # khoang lái
    zf = .66
    body.box((0, 1.62, zf), (1.62, 1.20, .04), "tham", .005)
    body.box((0, 1.28, .80), (1.60, .60, .30), "noi_that", .03)
    body.box((0, 2.30, .92), (1.58, .10, .55), "noi_that", .03)
    body.loft([(0, 2.24, 1.16, .74, .05), (0, 2.12, 1.18, .78, .08), (0, 1.98, 1.14, .78, .09), (0, 1.94, 1.06, .76, .06)], "noi_that", 14, 1, .5)
    body.box((-.40, 1.975, 1.235), (.32, .08, .08), "nhua", .02)
    body.box((-.40, 1.932, 1.235), (.25, .01, .055), "man_hinh", .003)
    body.box((0, 1.925, 1.13), (.22, .015, .12), "man_hinh", .008)
    for x in (-.42, .42):
        seat(body, x, 1.36, .97, "da_xam", .50 if x < 0 else .56, .50, True, 8)
    hinge = (-W, 2.05, 0)
    door.v = [tuple(Vector(p) - Vector(hinge)) for p in door.v]
    objs = [(body.build("than"), (0, 0, 0)), (door.build("cua"), hinge)]
    for s, a in ((1, "truoc_"), (-1, "sau_")):
        wd = .19 if s > 0 else .36
        for g, b in ((-1, "t"), (1, "p")):
            objs.append((car_wheel("banh_" + a + b, r, wd, "tai", g), (g * (.86 - wd / 2 - .02), s * ax, r)))
    objs.append((steering("volang", .20), (-.42, 1.80, 1.36)))
    finish(objs, [], OUT + "/xe_tai.glb")


# ---------------------------------------------------------------- xe máy

def bike_wheel(name, r, w, spokes, disc):
    p = Part()
    p.lathe([(-w * .30, r - w * .82, "vanh"), (-w * .48, r - w * .62, "lop"), (-w * .5, r - w * .36, "lop"), (-w * .32, r - w * .08, "lop"), (0, r, "lop"), (w * .32, r - w * .08, "lop"), (w * .5, r - w * .36, "lop"), (w * .48, r - w * .62, "lop"), (w * .30, r - w * .82, "vanh"), (w * .22, r - w * 1.05, "vanh"), (-w * .22, r - w * 1.05, "vanh"), (-w * .30, r - w * .82, "vanh")], (0, 0, 0), "lop", n=44)
    R = r - w
    p.lathe([(-.045, .001), (-.045, .034), (.045, .034), (.045, .001)], (0, 0, 0), "vanh_toi", n=20)
    if spokes == "nan":
        for i in range(32):
            a = 2 * math.pi * i / 32
            s = 1 if i % 2 else -1
            b = a + (.35 if i % 4 < 2 else -.35)
            p.tube([(s * .036, .032 * math.cos(a), .032 * math.sin(a)), (s * .008, R * math.cos(b), R * math.sin(b))], .0022, "crom", 4, 0, caps=False)
    else:
        for i in range(5):
            rot = Matrix.Rotation(2 * math.pi * i / 5, 4, "X")
            for g in (-1, 1):
                v = [(x, g * (.012 + z * .16) + sg * .010, z) for z in (.02, R * .5, R + .006) for x, sg in ((-.012, -1), (-.012, 1), (.012, 1), (.012, -1))]
                p.add(v, grid_faces(3, 4, True), "vanh_toi", bevel=.003, seg=1, xf=rot)
    if disc:
        p.lathe([(-.052, .06), (-.052, .105), (-.056, .105), (-.056, .06), (-.052, .06)], (0, 0, 0), "dia_phanh", n=32)
    else:
        p.lathe([(-.05, .001), (-.055, .055), (.03, .058), (.03, .001)], (0, 0, 0), "nhom", n=24)
    return p.build(name)


def fender(p, c, r, w, a0, a1, m, drop=.030, n=14):
    rows = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        t = 1 - .25 * abs(2 * i / n - 1) ** 3
        rows.append([(x * w * t, c[0] + (r - d) * math.cos(a), c[1] + (r - d) * math.sin(a)) for x, d in ((-1, drop), (-.8, .008), (-.35, -.002), (.35, -.002), (.8, .008), (1, drop))])
    p.sheet([q[::-1] for q in rows], m, 1, .004, "nhua")


def grips(p, y, z, w=.335, back=.075, rise=.02):
    for s in (1, -1):
        p.tube([(0, y, z), (s * .12, y + .005, z + rise), (s * w * .72, y - back * .5, z + rise), (s * w, y - back, z + rise * .6)], .0115, "nhua", 10)
        a, b = Vector((s * w * .70, y - back * .47, z + rise)), Vector((s * w, y - back, z + rise * .6))
        p.tube([tuple(a), tuple(b)], .0175, "da_den", 12, 0)
        p.box(tuple(a.lerp(Vector((s * .12, y, z + rise)), .28)), (.06, .05, .045), "nhua", .012)
        p.tube([tuple(a + Vector((-s * .02, .035, .0))), tuple(a + Vector((s * .05, .062, -.005))), tuple(b + Vector((-s * .015, .052, -.012)))], .0055, "nhom", 6)
        g = a.lerp(Vector((s * .12, y, z + rise)), .35)
        p.tube([tuple(g), tuple(g + Vector((s * .01, .02, .08))), tuple(g + Vector((s * .07, .0, .15)))], .0055, "nhua", 6)
        c = g + Vector((s * .085, -.005, .175))
        p.loft([(c.x, c.y + .02, c.z, .03, .022), (c.x, c.y + .012, c.z, .058, .040), (c.x, c.y - .008, c.z, .060, .042)], "nhua", 12, 1, .75)
        p.lathe([(0, .001), (0, .036)], (c.x, c.y - .0125, c.z), "guong", n=20, axis="Y")


def exhaust(p, a, b, r):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    rot = d.to_track_quat("Z", "Y").to_matrix()
    L = (b - a).length
    p.lathe([(0, .001), (0, r * .5), (.05, r * .85), (.09, r), (L * .8, r), (L * .97, r * .8), (L, r * .72), (L, r * .35), (L - .05, r * .33), (L - .05, .001)], tuple(a), "nhua_xam", n=20, axis="Z", rot=rot)
    m = a.lerp(b, .42)
    x = Vector((1, 0, 0))
    rows = []
    for i in range(5):
        q = a.lerp(b, .22 + .5 * i / 4)
        rows.append([tuple(q + rot @ Vector((math.cos(t) * (r + .010), math.sin(t) * (r + .010), 0))) for t in (-.9, -.45, 0, .45, .9)])
    if (Vector(rows[2][2]) - m).x < 0:
        rows = [[tuple(q + rot @ Vector((-math.cos(t) * (r + .010), math.sin(t) * (r + .010), 0))) for t in (-.9, -.45, 0, .45, .9)] for q in [a.lerp(b, .22 + .5 * i / 4) for i in range(5)]]
    p.sheet(rows, "crom", 1, .004)


def plate(p, y, z, t=-.35):
    p.box((0, y, z), (.19, .008, .14), "bien_so", .003, 1, (t, 0, 0))


def scooter():
    """Xe tay ga 110 phân khối phổ thông: dài 1,87 m, trục cách 1,26 m, yên cao 0,76 m."""
    b, h = Part(), Part()
    rf, rr, fy, ry = .272, .255, .635, -.625
    # yếm: từ cổ lái xuống sàn, mặt trước nhô giữa
    st = [(0, .455, .985, .070, .050, 60), (0, .50, .90, .135, .062, 62), (0, .525, .80, .185, .068, 78), (0, .515, .68, .205, .066, 95), (0, .475, .56, .200, .062, 106), (0, .41, .45, .180, .056, 118), (0, .33, .365, .160, .046, 135), (0, .24, .315, .150, .036, 160)]
    b.loft([(x, y, z, w, d, t - 90) for x, y, z, w, d, t in st[:0]] or [(0, y, z, w, d, t - 90 + 90) for _, y, z, w, d, t in st], "son", 14, 2, .72)
    b.loft([(0, .44, .90, .10, .035, 78), (0, .445, .78, .155, .040, 88), (0, .43, .64, .165, .040, 97), (0, .385, .50, .150, .036, 110), (0, .31, .40, .130, .03, 128)], "nhua", 12, 2, .7)
    # sàn để chân
    b.loft([(0, .32, .300, .150, .035), (0, .18, .285, .158, .036), (0, 0, .283, .158, .038), (0, -.14, .295, .150, .045)], "nhua", 12, 1, .45)
    for x in (-.10, -.05, 0, .05, .10):
        b.box((x, .06, .323), (.014, .32, .006), "lot", .002, 1)
    b.loft([(0, .30, .262, .135, .04), (0, 0, .235, .14, .045), (0, -.18, .25, .13, .05), (0, -.27, .30, .12, .06)], "son", 12, 1, .5)
    # mặt nạ giữa yếm: miếng nhựa sẫm hình thoi, viền sáng
    b.loft([(0, .535, .915, .045, .022, 62), (0, .578, .82, .075, .026, 80), (0, .578, .71, .070, .026, 95), (0, .545, .60, .045, .022, 106), (0, .50, .52, .020, .015, 112)], "nhua", 12, 2, .75)
    for s in (1, -1):
        b.tube([(s * .105, .567, .86), (s * .150, .575, .74), (s * .120, .545, .60), (s * .06, .50, .50)], .006, "crom", 6)
    # thân sau
    b.loft([(0, -.135, .47, .115, .165), (0, -.20, .505, .140, .19), (0, -.34, .555, .152, .170), (0, -.55, .625, .150, .125), (0, -.75, .690, .122, .085), (0, -.92, .735, .080, .052), (0, -.985, .752, .045, .030)], "son", 14, 2, .70)
    for s in (1, -1):  # ốp nhựa sẫm dưới hông
        b.loft([(s * .125, -.17, .36, .022, .05), (s * .143, -.32, .425, .016, .042), (s * .146, -.52, .53, .012, .030), (s * .125, -.74, .625, .010, .016)], "nhua", 10, 1, .6)
    # yên hai người
    b.loft([(0, -.105, .700, .070, .030), (0, -.16, .715, .112, .045), (0, -.30, .728, .142, .048), (0, -.48, .742, .150, .050), (0, -.60, .772, .148, .050), (0, -.76, .790, .130, .045), (0, -.875, .792, .085, .030)], "da_den", 14, 2, .65)
    b.tube([(-.105, -.70, .775), (-.115, -.86, .80), (-.085, -.985, .825), (.085, -.985, .825), (.115, -.86, .80), (.105, -.70, .775)], .013, "nhua", 10)
    # đèn hậu, chắn bùn sau, biển số
    b.loft([(0, -.955, .712, .072, .030), (0, -.985, .706, .078, .034), (0, -1.000, .700, .062, .024)], "den_sau", 12, 1, .5)
    for s in (1, -1):
        b.loft([(s * .10, -.93, .712, .022, .020), (s * .108, -.965, .706, .024, .022), (s * .104, -.985, .70, .014, .014)], "cam", 8, 1, .6)
    fender(b, (ry, rr), rr + .055, .070, 45, 165, "nhua", .05)
    b.box((0, -.945, .545), (.13, .03, .26), "nhua", .01, 2, (-.42, 0, 0))
    plate(b, -.966, .537, -.42)
    b.box((0, -.995, .425), (.05, .012, .035), "den_sau", .004, 1, (-.42, 0, 0))
    # máy, hộp truyền động bên trái, ống xả bên phải
    b.loft([(-.105, -.20, .285, .045, .075), (-.115, -.30, .275, .055, .095), (-.115, -.46, .262, .050, .072), (-.112, -.62, .258, .050, .085), (-.108, -.72, .262, .035, .055)], "nhom", 12, 1, .6)
    b.lathe([(-.172, .001), (-.172, .045), (-.160, .058)], (0, -.31, .275), "nhua", n=20)
    b.box((0, -.30, .32), (.17, .22, .16), "thep", .03)
    b.box((-.10, -.50, .385), (.07, .26, .10), "nhua", .02, 2, (-.12, 0, 0))
    b.tube([(.06, -.20, .24), (.12, -.28, .20), (.135, -.40, .22)], .016, "thep", 10)
    exhaust(b, (.140, -.36, .235), (.158, -.88, .335), .058)
    b.tube([(.10, ry, rr), (.105, -.40, .28)], .02, "nhom", 8)
    for s in (-1,):  # giảm xóc sau
        b.tube([(s * .115, -.66, .33), (s * .105, -.60, .60)], .012, "crom", 8)
        for i in range(9):
            c = Vector((s * .115, -.66, .33)).lerp(Vector((s * .105, -.60, .60)), .25 + i * .07)
            b.lathe([(-.004, .024), (.004, .024)], tuple(c), "thep", n=12, axis="Z")
    for s in (1, -1):
        b.tube([(s * .12, -.24, .345), (s * .20, -.26, .335)], .012, "nhom", 8)
        b.box((s * .205, -.26, .338), (.08, .035, .016), "da_den", .005)
        b.tube([(s * .10, -.22, .22), (s * .115, -.42, .045)], .011, "thep", 8)
    b.lathe([(-.02, .016), (.02, .016)], (.0, .478, .80), "crom", n=14, axis="Y")
    b.tube([(0, .39, .735), (0, .36, .735)], .008, "nhom", 6)
    # cổ lái: phuộc, chắn bùn trước, cụm đèn, tay lái (gốc ở trục cổ)
    fender(h, (fy, rf), rf + .035, .062, 22, 150, "son", .055)
    for s in (1, -1):
        h.tube([(s * .068, fy, rf), (s * .068, fy - .055, rf + .17), (s * .062, .50, .76)], .017, "thep", 10, 0)
        h.lathe([(-.03, .001), (-.03, .022), (.03, .022), (.03, .001)], (s * .07, fy, rf), "nhom", n=14)
    h.box((0, .515, .72), (.16, .04, .05), "thep", .01)
    h.box((-.075, fy - .085, rf + .055), (.03, .06, .08), "nhua", .01)
    h.tube([(0, .53, .68), (0, .435, 1.00)], .022, "thep", 10)
    h.loft([(0, .575, 1.005, .070, .030, 10), (0, .545, 1.010, .135, .058, 10), (0, .48, 1.025, .160, .070, 5), (0, .42, 1.030, .140, .056), (0, .375, 1.022, .085, .030)], "son", 14, 2, .72)
    h.loft([(0, .598, .998, .040, .020, 10), (0, .578, .998, .098, .042, 10), (0, .545, 1.000, .120, .050, 10)], "den_truoc", 14, 1, .7)
    h.box((0, .400, 1.080), (.155, .070, .012), "man_hinh", .004, 1, (.45, 0, 0))
    h.loft([(0, .455, 1.075, .075, .012), (0, .43, 1.088, .090, .014), (0, .385, 1.070, .088, .012)], "nhua", 10, 1, .6)
    grips(h, .425, 1.035)
    # đèn ban ngày và xi nhan trên yếm
    tr = None
    for s in (1, -1):
        b.loft([(s * .115, .588, .80, .018, .012, 0), (s * .145, .582, .845, .030, .014, 0), (s * .165, .555, .875, .014, .008, 0)], "cam" if False else "den_truoc", 8, 1, .7)
        b.loft([(s * .150, .575, .765, .012, .012, 0), (s * .172, .558, .80, .016, .013, 0), (s * .182, .535, .83, .008, .008, 0)], "cam", 8, 1, .7)
    k = Part()
    k.tube([(0, 0, 0), (-.05, -.03, -.13), (-.10, -.06, -.232)], .011, "thep", 8)
    k.box((-.112, -.064, -.236), (.055, .03, .008), "thep", .003)
    neck = (0, .47, .86)
    h.v = [tuple(Vector(p) - Vector(neck)) for p in h.v]
    objs = [(b.build("than"), (0, 0, 0)), (h.build("co_lai"), neck), (k.build("chan_chong"), (-.10, -.10, .245)),
            (bike_wheel("banh_truoc_g", rf, .085, "duc", True), (0, fy, rf)), (bike_wheel("banh_sau_g", rr, .095, "duc", False), (0, ry, rr))]
    finish(objs, [(objs[3][0], objs[1][0])], OUT + "/xe_tay_ga.glb")


def underbone():
    """Xe số 110 phân khối phổ thông: dài 1,91 m, trục cách 1,22 m, yên cao 0,77 m, bánh 17 inch vành nan hoa."""
    b, h = Part(), Part()
    rf, rr, fy, ry = .288, .295, .645, -.58
    # ốp cổ và lưng xe hình chữ U
    b.loft([(0, .455, .90, .055, .045, 65), (0, .43, .78, .075, .055, 68), (0, .37, .665, .078, .060, 55), (0, .24, .575, .070, .055, 30), (0, .08, .545, .070, .055, 5), (0, -.06, .575, .080, .062, -15), (0, -.16, .62, .095, .062, -20)], "nhua", 12, 2, .75)
    # hai cánh yếm
    for s in (1, -1):
        rows = []
        for y0, z, w, dy in ((.500, .885, .10, .06), (.520, .80, .17, .10), (.500, .69, .205, .13), (.455, .57, .205, .135), (.385, .455, .180, .11), (.315, .385, .145, .06)):
            rows.append([(s * (.045 + (w - .045) * t), y0 + .03 - dy * t ** 1.8, z + .015 * t) for t in (0, .35, .7, .92, 1)])
        b.sheet(rows if s > 0 else [q[::-1] for q in rows][::1], "son", 2, .010, "nhua")
        b.loft([(s * .155, .515, .815, .020, .010), (s * .178, .490, .785, .022, .020), (s * .190, .455, .745, .010, .012)], "cam", 8, 1, .7)
    b.loft([(0, .555, .905, .050, .012, 10), (0, .560, .84, .070, .016, 0), (0, .548, .73, .062, .016, 0), (0, .52, .62, .035, .012, 0)][:0] or [(0, .53, .90, .060, .030, 65), (0, .555, .80, .072, .030, 85), (0, .54, .68, .055, .026, 100), (0, .50, .59, .030, .018, 110)], "son", 12, 1, .75)
    # thân sau và yên
    b.loft([(0, -.10, .575, .082, .060), (0, -.20, .595, .118, .092), (0, -.36, .625, .135, .092), (0, -.56, .675, .125, .072), (0, -.76, .725, .098, .052), (0, -.92, .765, .062, .034), (0, -.965, .775, .038, .022)], "son", 14, 2, .70)
    for s in (1, -1):
        b.loft([(s * .092, -.14, .52, .014, .040), (s * .116, -.28, .535, .012, .045), (s * .120, -.42, .575, .010, .030), (s * .11, -.56, .62, .008, .014)], "nhua", 10, 1, .6)
    b.loft([(0, -.06, .660, .055, .025), (0, -.13, .690, .090, .040), (0, -.27, .718, .120, .047), (0, -.45, .738, .130, .050), (0, -.60, .768, .130, .048), (0, -.75, .785, .118, .042), (0, -.855, .790, .080, .028)], "da_den", 14, 2, .65)
    b.tube([(-.095, -.62, .74), (-.115, -.80, .775), (-.085, -.955, .815), (.085, -.955, .815), (.115, -.80, .775), (.095, -.62, .74)], .0115, "crom", 10)
    b.loft([(0, -.93, .735, .060, .028), (0, -.968, .730, .070, .034), (0, -.985, .724, .056, .024)], "den_sau", 12, 1, .5)
    for s in (1, -1):
        b.tube([(s * .05, -.92, .70), (s * .115, -.935, .69)], .008, "nhua", 6)
        b.loft([(s * .135, -.915, .69, .022, .018), (s * .137, -.94, .69, .027, .023), (s * .137, -.962, .69, .016, .014)], "cam", 10, 1, .7)
    fender(b, (ry, rr), rr + .050, .060, 35, 175, "nhua", .045)
    b.box((0, -.935, .56), (.12, .025, .24), "nhua", .01, 2, (-.38, 0, 0))
    plate(b, -.953, .553, -.38)
    # máy nằm ngang
    b.loft([(0, .30, .36, .050, .055), (0, .22, .355, .066, .068), (0, .12, .345, .066, .066), (0, .04, .325, .075, .075)], "nhom", 12, 1, .5)
    for i in range(7):
        b.box((0, .13 + i * .024, .355), (.150, .007, .150), "nhom", .002, 1)
    b.loft([(0, .06, .300, .085, .070), (0, -.05, .285, .105, .098), (0, -.20, .290, .100, .095), (0, -.28, .300, .070, .070)], "nhom", 14, 1, .55)
    for s in (1, -1):
        b.lathe([(s * .100, .085, "nhom"), (s * .122, .080, "nhom"), (s * .128, .060, "nhua_xam"), (s * .130, .001, "nhua_xam")], (0, -.12, .285), "nhom", n=26)
        b.tube([(s * .085, -.10, .185), (s * .20, -.10, .185)], .012, "thep", 8)
        b.tube([(s * .165, -.10, .19), (s * .27, -.10, .195)], .018, "da_den", 10)
        b.tube([(s * .075, ry, rr), (s * .085, -.24, .33)], .017, "thep", 8)
        b.tube([(s * .105, ry + .01, rr + .02), (s * .108, -.50, .60)], .013, "crom", 10)
        for i in range(12):
            c = Vector((s * .105, ry + .01, rr + .02)).lerp(Vector((s * .108, -.50, .60)), .22 + i * .06)
            b.lathe([(-.0045, .023), (.0045, .023)], tuple(c), "crom" if i % 1 == 0 else "thep", n=12, axis="Z")
        b.tube([(s * .10, -.42, .34), (s * .16, -.44, .33)], .010, "thep", 8)
        b.box((s * .175, -.445, .335), (.08, .03, .016), "da_den", .005)
    b.tube([(-.11, -.04, .20), (-.125, .06, .185), (-.17, .075, .19)], .008, "crom", 8)  # cần số
    b.box((-.175, .075, .192), (.05, .022, .018), "da_den", .005)
    b.tube([(-.12, -.06, .20), (-.125, -.20, .21), (-.165, -.215, .215)], .008, "crom", 8)
    b.loft([(-.098, -.22, .315, .014, .070), (-.098, -.40, .315, .012, .062), (-.095, -.60, .297, .012, .072), (-.092, -.66, .295, .010, .055)], "nhua_xam", 10, 1, .6)
    b.tube([(.04, .30, .31), (.07, .24, .20), (.115, .02, .165), (.125, -.22, .185)], .0155, "crom", 10)
    exhaust(b, (.130, -.20, .190), (.150, -.90, .315), .046)
    # cổ lái
    fender(h, (fy, rf), rf + .038, .058, 15, 145, "son", .050)
    for s in (1, -1):
        h.tube([(s * .072, fy, rf), (s * .072, fy - .06, rf + .20)], .021, "nhom", 10)
        h.tube([(s * .072, fy - .055, rf + .18), (s * .068, .485, .80)], .015, "crom", 10)
        h.lathe([(-.02, .001), (-.02, .020), (.02, .020), (.02, .001)], (s * .078, fy, rf), "thep", n=12)
    h.box((0, .498, .775), (.17, .05, .035), "thep", .01)
    h.tube([(0, .50, .76), (0, .425, .985)], .02, "thep", 10)
    h.loft([(0, .590, .965, .055, .035, 8), (0, .555, .975, .098, .066, 8), (0, .49, 1.000, .125, .072, 4), (0, .43, 1.015, .118, .055), (0, .385, 1.015, .075, .030)], "son", 14, 2, .74)
    h.loft([(0, .612, .955, .036, .026, 8), (0, .594, .958, .072, .050, 8), (0, .560, .965, .088, .060, 8)], "den_truoc", 14, 1, .8)
    h.box((0, .405, 1.058), (.135, .060, .012), "man_hinh", .004, 1, (.42, 0, 0))
    grips(h, .420, 1.012, .335, .07, .018)
    k = Part()
    k.tube([(0, 0, 0), (-.06, -.02, -.11), (-.105, -.045, -.182)], .010, "thep", 8)
    k.box((-.118, -.048, -.186), (.05, .028, .008), "thep", .003)
    neck = (0, .455, .86)
    h.v = [tuple(Vector(p) - Vector(neck)) for p in h.v]
    objs = [(b.build("than"), (0, 0, 0)), (h.build("co_lai"), neck), (k.build("chan_chong"), (-.10, -.05, .195)),
            (bike_wheel("banh_truoc_g", rf, .070, "nan", True), (0, fy, rf)), (bike_wheel("banh_sau_g", rr, .080, "nan", False), (0, ry, rr))]
    finish(objs, [(objs[3][0], objs[1][0])], OUT + "/xe_so.glb")


def shock(p, a, b, r=.023, col="thep", n=10):
    """Giảm xóc lò xo từ a (dưới) tới b (trên)."""
    a, b = Vector(a), Vector(b)
    p.tube([tuple(a), tuple(b)], r * .5, "crom", 8)
    rot = (b - a).to_track_quat("Z", "Y").to_matrix()
    for i in range(n):
        p.lathe([(-.004, r), (.004, r)], tuple(a.lerp(b, .22 + .62 * i / n)), col, n=12, axis="Z", rot=rot)


def blinker(p, a, b):
    """Xi nhan có cần: từ a ra b."""
    a, b = Vector(a), Vector(b)
    p.tube([tuple(a), tuple(b)], .008, "nhua", 6)
    p.loft([(b.x, b.y + .022, b.z, .018, .014), (b.x, b.y, b.z, .026, .020), (b.x, b.y - .022, b.z, .016, .013)], "cam", 10, 1, .7)


def stand_leg(d=(-.105, -.045, -.182)):
    k = Part()
    k.tube([(0, 0, 0), (d[0] * .55, d[1] * .5, d[2] * .6), d], .011, "thep", 8)
    k.box((d[0] - .012, d[1] - .003, d[2] - .004), (.055, .03, .008), "thep", .003)
    return k


def bike_done(b, h, k, neck, at, wf, wr, path):
    h.v = [tuple(Vector(p) - Vector(neck)) for p in h.v]
    objs = [(b.build("than"), (0, 0, 0)), (h.build("co_lai"), neck), (k.build("chan_chong"), at), wf, wr]
    finish(objs, [(objs[3][0], objs[1][0])], OUT + "/" + path + ".glb")


def clutch():
    """Xe côn tay 150 phân khối dáng thể thao: dài 1,97 m, trục cách 1,29 m, yên cao 0,80 m, mâm đúc, phanh đĩa trước sau."""
    b, h = Part(), Part()
    rf, rr, fy, ry = .292, .298, .665, -.625
    # khung, bình xăng giữa thấp và cổ xe
    b.loft([(0, .455, .905, .050, .045, 65), (0, .42, .79, .078, .060, 62), (0, .33, .70, .085, .064, 42), (0, .20, .640, .084, .060, 18), (0, .05, .625, .085, .060, 0), (0, -.08, .655, .092, .062, -18), (0, -.17, .70, .100, .055, -22)], "nhua", 12, 2, .7)
    b.loft([(0, .30, .765, .030, .014, 42), (0, .19, .705, .055, .018, 22), (0, .05, .688, .062, .018, 0), (0, -.06, .708, .050, .016, -18)], "son", 10, 2, .7)
    for s in (1, -1):  # yếm nhọn hai lớp
        rows = []
        for y0, z, w, dy in ((.515, .905, .080, .05), (.545, .84, .155, .10), (.535, .745, .205, .145), (.470, .635, .215, .185), (.360, .510, .185, .20), (.250, .405, .130, .16), (.175, .345, .080, .08)):
            rows.append([(s * (.040 + (w - .040) * t), y0 + .02 - dy * t ** 1.5, z - .02 * t) for t in (0, .35, .7, .92, 1)])
        b.sheet(rows if s > 0 else [q[::-1] for q in rows], "son", 2, .010, "nhua")
        b.loft([(s * .205, .36, .73, .010, .030), (s * .222, .29, .655, .010, .050), (s * .205, .16, .565, .009, .036), (s * .165, .05, .50, .007, .014)], "nhua_xam", 10, 2, .6)
        b.loft([(s * .190, .42, .800, .008, .012), (s * .214, .36, .765, .010, .020), (s * .190, .22, .70, .006, .010)], "bac", 8, 1, .6)
        b.loft([(s * .135, .512, .855, .020, .012, 0), (s * .180, .468, .82, .022, .014, 0), (s * .200, .43, .785, .009, .008, 0)], "cam", 8, 1, .7)
    b.loft([(0, .535, .905, .050, .022, 68), (0, .565, .825, .058, .024, 82), (0, .555, .73, .045, .020, 98), (0, .515, .645, .022, .014, 112)], "nhua", 12, 1, .7)
    # thân sau vát cao, yên hai tầng
    b.loft([(0, -.11, .640, .092, .055), (0, -.22, .665, .128, .080), (0, -.38, .700, .140, .078), (0, -.56, .755, .122, .062), (0, -.74, .825, .086, .044), (0, -.90, .885, .050, .028), (0, -.96, .905, .026, .016)], "son", 14, 2, .62)
    for s in (1, -1):
        b.loft([(s * .112, -.15, .585, .012, .040), (s * .134, -.30, .615, .012, .044), (s * .130, -.46, .665, .010, .032), (s * .112, -.62, .735, .007, .014)], "nhua_xam", 10, 1, .6)
        b.loft([(s * .128, -.30, .715, .010, .012), (s * .132, -.45, .742, .012, .020), (s * .098, -.66, .815, .010, .010)], "bac", 8, 1, .6)
        b.tube([(s * .085, -.62, .835), (s * .108, -.74, .872), (s * .085, -.86, .905), (s * .055, -.88, .905)], .012, "nhua_xam", 8)
    b.loft([(0, -.03, .705, .050, .024), (0, -.10, .735, .088, .036), (0, -.24, .768, .122, .042), (0, -.40, .790, .130, .044), (0, -.50, .815, .125, .040)], "da_den", 14, 2, .62)
    b.loft([(0, -.47, .825, .112, .034), (0, -.55, .862, .116, .036), (0, -.70, .888, .100, .034), (0, -.82, .902, .066, .024)], "da_den", 14, 2, .62)
    b.loft([(0, -.925, .872, .050, .022), (0, -.965, .872, .056, .026), (0, -.985, .868, .040, .018)], "den_sau", 12, 1, .5)
    b.box((0, -.86, .72), (.10, .03, .26), "nhua", .01, 2, (-.62, 0, 0))
    fender(b, (ry, rr), rr + .038, .062, 62, 158, "nhua", .040)
    plate(b, -.955, .640, -.45)
    for s in (1, -1):
        blinker(b, (s * .04, -.89, .735), (s * .125, -.915, .725))
    # máy đứng, két nước, gắp sau
    b.loft([(0, .235, .44, .075, .080, 35), (0, .185, .39, .085, .085, 35), (0, .10, .33, .080, .080, 20)], "nhua_xam", 12, 1, .5)
    b.loft([(0, .12, .315, .080, .085), (0, 0, .300, .112, .115), (0, -.14, .305, .108, .110), (0, -.24, .32, .080, .080)], "nhom", 14, 1, .55)
    b.box((0, .315, .50), (.20, .035, .17), "lot", .008, 1, (.25, 0, 0))
    for i in range(6):
        b.box((0, .336, .440 + i * .024), (.19, .006, .008), "nhom", .002, 1, (.25, 0, 0))
    for s in (1, -1):
        b.lathe([(s * .105, .098, "nhom"), (s * .128, .092, "nhua_xam"), (s * .136, .070, "nhua_xam"), (s * .138, .001, "nhom")], (0, -.06, .300), "nhom", n=26)
        b.loft([(s * .080, ry - .02, rr, .012, .032), (s * .088, -.42, .335, .014, .040), (s * .085, -.20, .37, .016, .045)], "nhua_xam", 10, 1, .5)
        b.box((s * .125, -.185, .36), (.012, .13, .16), "nhom", .02, 2, (.35, 0, 0))
        b.tube([(s * .11, -.16, .285), (s * .225, -.17, .285)], .014, "nhom", 8)
        b.box((s * .215, -.17, .290), (.09, .036, .014), "nhua_xam", .005)
        b.tube([(s * .10, -.36, .45), (s * .175, -.40, .43)], .011, "nhom", 8)
        b.box((s * .19, -.405, .435), (.07, .03, .014), "nhua_xam", .005)
    shock(b, (0, -.30, .40), (0, -.16, .60), .034, "do", 9)
    b.loft([(-.098, .02, .315, .010, .055), (-.100, -.30, .345, .008, .030), (-.098, ry + .02, rr, .008, .072)], "nhua", 10, 1, .6)
    b.tube([(-.135, -.05, .265), (-.150, .09, .262), (-.185, .10, .268)], .008, "nhom", 8)
    b.tube([(.05, .20, .33), (.085, .16, .20), (.110, .02, .165), (.120, -.20, .20)], .017, "thep", 10)
    exhaust(b, (.128, -.20, .215), (.158, -.80, .455), .054)
    b.loft([(0, .12, .205, .10, .025), (0, -.04, .180, .115, .028), (0, -.20, .205, .095, .025)], "nhua", 10, 1, .5)
    # cổ lái: phuộc, chắn bùn nhọn, đèn hai tầng
    fender(h, (fy, rf), rf + .032, .056, 32, 132, "son", .045)
    fender(h, (fy, rf), rf + .026, .046, 12, 40, "nhua", .030)
    for s in (1, -1):
        h.tube([(s * .076, fy, rf), (s * .076, fy - .075, rf + .23)], .024, "vang_dong", 12)
        h.tube([(s * .076, fy - .07, rf + .21), (s * .072, .485, .84)], .0165, "crom", 10)
        h.box((s * .076, fy - .02, rf + .05), (.03, .05, .10), "nhua", .01, 2, (.3, 0, 0))
        h.loft([(s * .035, .606, .990, .022, .010, 10), (s * .078, .580, 1.010, .034, .013, 10), (s * .115, .530, 1.030, .014, .008, 10)], "den_truoc", 10, 1, .6)
    h.box((-.088, fy - .11, rf + .02), (.03, .055, .085), "nhua", .01)
    h.box((0, .496, .815), (.18, .05, .032), "nhom", .01)
    h.tube([(0, .50, .80), (0, .425, 1.02)], .02, "thep", 10)
    h.loft([(0, .625, .955, .036, .030, 15), (0, .590, .985, .088, .062, 15), (0, .525, 1.030, .130, .064, 12), (0, .455, 1.055, .120, .044, 5), (0, .40, 1.055, .072, .024)], "son", 14, 2, .64)
    h.loft([(0, .632, .945, .030, .022, 15), (0, .612, .950, .066, .036, 15), (0, .575, .955, .086, .044, 12)], "den_truoc", 14, 1, .6)
    h.loft([(0, .585, 1.030, .055, .008, 35), (0, .535, 1.080, .070, .008, 40), (0, .500, 1.115, .045, .006, 45)], "kinh", 12, 1, .6)
    h.box((0, .425, 1.092), (.150, .065, .014), "man_hinh", .005, 1, (.5, 0, 0))
    grips(h, .435, 1.040, .345, .085, .012)
    bike_done(b, h, stand_leg((-.11, -.05, -.20)), (0, .455, .88), (-.10, -.06, .215), (bike_wheel("banh_truoc_g", rf, .085, "duc", True), (0, fy, rf)), (bike_wheel("banh_sau_g", rr, .115, "duc", True), (0, ry, rr)), "xe_con_tay")


def knobs(o_name, r, w, disc):
    """Bánh cào cào: vành nan hoa cao, lốp gai."""
    p = Part()
    p.lathe([(-w * .28, r - w * .95, "bac"), (-w * .46, r - w * .66, "lop"), (-w * .5, r - w * .36, "lop"), (-w * .32, r - w * .14, "lop"), (0, r - .012, "lop"), (w * .32, r - w * .14, "lop"), (w * .5, r - w * .36, "lop"), (w * .46, r - w * .66, "lop"), (w * .28, r - w * .95, "bac"), (w * .22, r - w * 1.12, "bac"), (-w * .22, r - w * 1.12, "bac"), (-w * .28, r - w * .95, "bac")], (0, 0, 0), "lop", n=44)
    n = 30
    for i in range(n):
        for j, (x, d) in enumerate(((-.36, .012), (0, .002), (.36, .012))):
            a = 2 * math.pi * (i + (.5 if j == 1 else 0)) / n
            c = (x * w, (r - .008 - d) * math.cos(a), (r - .008 - d) * math.sin(a))
            p.box(c, (w * .24, .034, .020), "lop", .003, 1, (a - math.pi / 2, 0, 0))
    R = r - w * 1.1
    p.lathe([(-.045, .001), (-.045, .030), (.045, .030), (.045, .001)], (0, 0, 0), "nhom", n=20)
    for i in range(32):
        a = 2 * math.pi * i / 32
        s = 1 if i % 2 else -1
        q = a + (.35 if i % 4 < 2 else -.35)
        p.tube([(s * .036, .028 * math.cos(a), .028 * math.sin(a)), (s * .008, R * math.cos(q), R * math.sin(q))], .0022, "crom", 4, 0, caps=False)
    p.lathe([(-.052, .06), (-.052, disc), (-.056, disc), (-.056, .06), (-.052, .06)], (0, 0, 0), "dia_phanh", n=32)
    return p.build(o_name)


def dirt():
    """Xe cào cào 150 phân khối: dài 2,08 m, trục cách 1,37 m, yên cao 0,87 m, bánh trước 21 inch, sau 18 inch, phuộc vàng đồng."""
    b, h = Part(), Part()
    rf, rr, fy, ry = .345, .325, .735, -.635
    # khung thép
    for s in (1, -1):
        b.tube([(s * .03, .43, .92), (s * .10, .20, .80), (s * .115, -.10, .66), (s * .10, -.24, .40), (s * .09, -.22, .30)], .017, "nhua", 10)
        b.tube([(s * .02, .42, .85), (s * .08, .34, .52), (s * .10, .24, .29), (s * .10, -.20, .27)], .016, "nhua", 10)
        b.tube([(s * .10, -.10, .70), (s * .09, -.50, .80), (s * .06, -.86, .87)], .012, "nhua", 8)
        b.tube([(s * .11, -.22, .45), (s * .10, -.55, .74)], .011, "nhua", 8)
        b.loft([(s * .085, ry - .02, rr, .013, .030), (s * .092, -.42, .36, .015, .036), (s * .085, -.20, .39, .020, .045)], "nhom", 10, 1, .5)
    # bình xăng, ốp hông hai màu, yên dài phẳng
    b.loft([(0, .385, .875, .050, .040), (0, .30, .895, .105, .072), (0, .18, .885, .125, .080), (0, .05, .855, .112, .062), (0, -.05, .835, .085, .040)], "son", 14, 2, .68)
    b.lathe([(0, .032), (.014, .030), (.018, .001)], (0, .21, .965), "nhua", n=18, axis="Z")
    for s in (1, -1):
        rows = []
        for y0, z, w in ((.40, .93, .115), (.395, .84, .165), (.36, .74, .185), (.30, .64, .165), (.24, .56, .125)):
            rows.append([(s * (w - .030 * (1 - t)), y0 - .30 * t, z - .02 * t + .03 * t * (z - .7)) for t in (0, .3, .65, 1)])
        b.sheet(rows if s > 0 else [q[::-1] for q in rows], "son", 2, .010, "nhua")
        b.loft([(s * .150, .33, .79, .008, .030), (s * .170, .22, .74, .008, .036), (s * .150, .10, .70, .006, .018)], "trang", 8, 1, .5)
        b.sheet([[(s * x, y, z) for y, z in ((-.12, zt), (-.34, zt + .055), (-.56, zt + .10), (-.78, zt + .15))][:: s] for x, zt in ((.100, .775), (.128, .715), (.118, .640))], "trang", 2, .008, "nhua")
        b.loft([(s * .128, -.24, .72, .007, .016), (s * .130, -.42, .765, .007, .022), (s * .108, -.62, .835, .005, .010)], "son", 8, 1, .5)
    b.loft([(0, .13, .925, .055, .022), (0, .02, .905, .080, .036), (0, -.18, .890, .110, .040), (0, -.42, .895, .118, .040), (0, -.62, .915, .105, .036), (0, -.76, .930, .075, .024)], "do_yen", 14, 2, .60)
    rows = []  # chắn bùn sau hất lên
    for y, z, w in ((-.60, .872, .085), (-.78, .900, .080), (-.96, .925, .066), (-1.05, .930, .050)):
        rows.append([(x * w, y, z - .022 * abs(x) ** 3) for x in (1, .6, 0, -.6, -1)])
    b.sheet(rows, "trang", 2, .006, "nhua")
    b.loft([(0, -.965, .895, .042, .018), (0, -1.00, .895, .046, .020), (0, -1.02, .893, .034, .014)], "den_sau", 10, 1, .5)
    b.box((0, -1.00, .79), (.10, .02, .20), "nhua", .008, 1, (-.40, 0, 0))
    plate(b, -1.012, .765, -.40)
    for s in (1, -1):
        blinker(b, (s * .03, -.96, .87), (s * .12, -.975, .865))
        b.tube([(s * .09, -.46, .845), (s * .14, -.62, .885), (s * .12, -.86, .935), (s * .05, -.93, .935)], .011, "nhua", 8)
    # máy một xi lanh, cánh tản nhiệt, ống xả nâng cao bên phải
    b.loft([(0, .16, .345, .075, .085), (0, .03, .325, .110, .120), (0, -.11, .330, .108, .115), (0, -.21, .350, .080, .080)], "nhua_xam", 14, 1, .55)
    for i in range(9):
        b.box((0, .115 + i * .009, .440 + i * .026), (.165, .150, .010), "nhom" if i < 7 else "nhua_xam", .003, 1, (-.32, 0, 0))
    b.box((0, .100, .54), (.09, .10, .22), "nhua_xam", .02, 2, (-.32, 0, 0))
    for s in (1, -1):
        b.lathe([(s * .100, .092, "nhom"), (s * .120, .086, "nhom"), (s * .127, .065, "nhua_xam"), (s * .128, .001, "nhua_xam")], (0, -.05, .325), "nhom", n=24)
        b.tube([(s * .09, -.12, .270), (s * .215, -.13, .270)], .013, "thep", 8)
        b.box((s * .205, -.13, .278), (.085, .05, .012), "thep", .003, 1)
        for i in range(4):
            b.box((s * (.175 + i * .020), -.13, .288), (.006, .05, .012), "thep", .002, 1)
        b.tube([(s * .10, -.36, .47), (s * .17, -.40, .455)], .010, "nhom", 8)
    b.box((0, .06, .215), (.20, .36, .015), "nhom", .02, 2)
    shock(b, (0, -.28, .44), (0, -.13, .70), .036, "do", 9)
    b.loft([(-.095, 0, .345, .008, .045), (-.100, -.32, .365, .007, .026), (-.095, ry + .02, rr, .007, .066)], "nhua", 10, 1, .6)
    b.tube([(-.13, -.03, .285), (-.145, .11, .280), (-.18, .12, .288)], .008, "nhom", 8)
    b.tube([(.03, .20, .60), (.075, .28, .50), (.120, .20, .40), (.135, -.02, .46), (.135, -.22, .58)], .0165, "thep", 10)
    exhaust(b, (.140, -.22, .585), (.150, -.78, .755), .050)
    # cổ lái: phuộc vàng dài, chắn bùn cao, đầu đèn, tay lái ngang có thanh giằng
    rows = []
    for y, z, w in ((.42, .760, .045), (.56, .785, .062), (.74, .790, .068), (.92, .765, .058), (1.02, .735, .040)):
        rows.append([(x * w, y, z - .026 * abs(x) ** 3) for x in (-1, -.6, 0, .6, 1)])
    h.sheet(rows, "son", 2, .006, "nhua")
    for s in (1, -1):
        h.tube([(s * .092, fy, rf), (s * .092, fy - .125, rf + .30)], .025, "nhua_xam", 12)
        h.tube([(s * .092, fy - .115, rf + .27), (s * .092, .445, 1.03)], .021, "vang_dong", 12)
        h.box((s * .095, fy - .045, rf + .16), (.040, .05, .26), "son", .012, 2, (.40, 0, 0))
        h.tube([(s * .075, .49, .955), (s * .135, .50, .955)], .008, "nhua", 6)
        h.loft([(s * .155, .522, .955, .018, .014), (s * .160, .50, .955, .026, .020), (s * .160, .478, .955, .016, .013)], "cam", 10, 1, .7)
    for z, y in ((.80, .555), (1.005, .455)):
        h.box((0, y, z), (.22, .060, .030), "nhom", .01, 2, (.42, 0, 0))
    h.tube([(0, .545, .79), (0, .44, 1.02)], .021, "thep", 10)
    h.loft([(0, .640, .870, .060, .060, 12), (0, .610, .895, .100, .105, 14), (0, .560, .920, .108, .108, 16), (0, .515, .935, .080, .075, 18)], "trang", 14, 2, .62)
    h.loft([(0, .660, .870, .040, .034, 12), (0, .645, .875, .070, .060, 12), (0, .615, .885, .080, .068, 12)], "den_truoc", 14, 1, .7)
    h.box((0, .478, 1.055), (.10, .06, .05), "man_hinh", .012, 2, (.5, 0, 0))
    grips(h, .430, 1.055, .395, .075, .055)
    h.tube([(-.14, .425, 1.108), (.14, .425, 1.108)], .008, "nhom", 8, 0)
    bike_done(b, h, stand_leg((-.13, -.05, -.255)), (0, .47, .93), (-.105, -.10, .270), (knobs("banh_truoc_g", rf, .078, .115), (0, fy, rf)), (knobs("banh_sau_g", rr, .098, .105), (0, ry, rr)), "xe_cao_cao")


def classic():
    """Xe ga cổ thân thép tròn: dài 1,80 m, trục cách 1,25 m, đèn tròn trên ghi đông, hai hông phồng, yên da nâu."""
    b, h = Part(), Part()
    rf, rr, fy, ry = .250, .250, .630, -.620
    # yếm thép rộng, mép bọc crôm
    rows = []
    for y, z, w, c in ((.448, .93, .085, .02), (.462, .86, .155, .045), (.462, .76, .195, .075), (.445, .65, .205, .085), (.415, .54, .200, .080), (.370, .44, .185, .060), (.300, .355, .170, .030), (.215, .300, .165, .004)):
        rows.append([(x * w, y - c * abs(x) ** 2.2, z) for x in (1, .92, .7, .4, 0, -.4, -.7, -.92, -1)])
    b.sheet(rows, "son", 2, .014, "son")
    for s in (1, -1):
        b.tube([(s * w, y - c, z) for y, z, w, c in ((.448, .935, .080, .02), (.462, .86, .157, .045), (.462, .76, .197, .075), (.445, .65, .207, .085), (.415, .54, .202, .080), (.370, .44, .187, .060), (.300, .355, .172, .030))], .0075, "crom", 8, 1)
    b.loft([(0, .485, .905, .028, .016, 70), (0, .505, .80, .038, .024, 88), (0, .498, .66, .040, .024, 95), (0, .470, .54, .030, .018, 105)], "son", 12, 2, .8)  # sống giữa yếm
    b.box((0, .522, .845), (.035, .008, .045), "crom", .012, 2, (.08, 0, 0))
    # hộc đồ sau yếm
    b.loft([(0, .425, .82, .095, .030, 88), (0, .405, .70, .150, .045, 90), (0, .385, .58, .150, .045, 98), (0, .345, .485, .120, .030, 110)], "son", 12, 2, .6)
    b.box((0, .345, .69), (.22, .012, .17), "son", .02, 2, (-.06, 0, 0))
    b.lathe([(0, .012), (-.010, .010), (-.010, .001)], (0, .340, .755), "crom", n=14, axis="Y")
    # sàn có gân cao su
    b.loft([(0, .30, .300, .165, .026), (0, .16, .275, .168, .026), (0, -.02, .275, .168, .030), (0, -.17, .300, .155, .045)], "son", 12, 1, .45)
    for x in (-.115, -.065, .065, .115):
        b.box((x, .065, .306), (.020, .34, .010), "da_den", .004, 1)
        for e in (-.105, .235):
            b.box((x, e, .307), (.022, .012, .014), "crom", .003, 1)
    # thân sau và hai hông tròn
    b.loft([(0, -.135, .46, .120, .165), (0, -.20, .505, .145, .195), (0, -.36, .545, .150, .175), (0, -.56, .585, .140, .140), (0, -.76, .605, .115, .110), (0, -.90, .600, .070, .070), (0, -.935, .595, .035, .036)], "son", 14, 2, .74)
    for s in (1, -1):
        b.loft([(s * .125, -.235, .430, .020, .050), (s * .165, -.30, .445, .052, .115), (s * .185, -.44, .460, .068, .148), (s * .185, -.60, .462, .066, .145), (s * .168, -.76, .462, .050, .115), (s * .135, -.885, .465, .022, .055)], "son", 16, 2, .84)
        b.tube([(s * .245, -.32, .455), (s * .255, -.46, .470), (s * .250, -.62, .472), (s * .215, -.80, .468)], .006, "crom", 8)
    for i in range(6):  # khe gió hông phải
        b.box((.2535 - abs(i - 2.5) * .0012, -.40 - i * .035, .415), (.008, .012, .070), "lot", .003, 1)
    # yên da nâu hai người, tay nắm, đèn hậu tròn
    b.loft([(0, -.10, .700, .060, .024), (0, -.16, .722, .105, .042), (0, -.30, .735, .138, .048), (0, -.44, .738, .142, .046), (0, -.54, .752, .138, .050), (0, -.70, .765, .132, .048), (0, -.82, .762, .095, .034)], "da_nau", 14, 2, .68)
    b.tube([(-.138, -.30, .705), (-.140, -.55, .722), (-.105, -.82, .738), (0, -.862, .742), (.105, -.82, .738), (.140, -.55, .722), (.138, -.30, .705)], .0065, "crom", 8)
    b.tube([(-.10, -.74, .715), (-.105, -.90, .76), (0, -.955, .775), (.105, -.90, .76), (.10, -.74, .715)], .011, "crom", 10)
    b.lathe([(.0, .052, "crom"), (-.022, .052, "crom"), (-.024, .044, "den_sau"), (-.040, .030, "den_sau"), (-.044, .001, "den_sau")], (0, -.925, .640), "crom", n=22, axis="Y")
    fender(b, (ry, rr), rr + .050, .075, 25, 165, "son", .06)
    plate(b, -.945, .500, -.20)
    for s in (1, -1):
        b.lathe([(0, .026, "crom"), (-.018, .026, "crom"), (-.020, .020, "cam"), (-.030, .001, "cam")], (s * .115, -.900, .585), "crom", n=16, axis="Y")
        b.tube([(s * .09, -.20, .235), (s * .125, -.42, .055)], .011, "crom", 8)
        b.tube([(s * .14, -.24, .33), (s * .215, -.26, .325)], .010, "crom", 8)
        b.box((s * .215, -.26, .328), (.07, .032, .014), "da_den", .005)
    b.loft([(-.090, -.24, .270, .040, .070), (-.105, -.42, .258, .045, .068), (-.105, -.62, .250, .042, .072), (-.10, -.71, .250, .026, .045)], "nhom", 12, 1, .6)
    b.box((0, -.32, .295), (.17, .24, .14), "thep", .03)
    shock(b, (.105, -.63, .30), (.10, -.60, .50), .022)
    b.tube([(.06, -.20, .235), (.115, -.28, .185), (.125, -.42, .195)], .015, "thep", 10)
    exhaust(b, (.128, -.36, .195), (.150, -.86, .245), .048)
    # cổ lái: chắn bùn trước ôm tròn, càng một bên, ghi đông liền đèn tròn viền crôm
    rows = []
    for i in range(13):
        a = math.radians(14 + 150 * i / 12)
        w = .074 * (.62 + .38 * math.sin(math.pi * min(1, (i + 1.2) / 9)) ** .7)
        rows.append([(x * w, fy + (rf + .048 - d) * math.cos(a), rf + (rf + .048 - d) * math.sin(a)) for x, d in ((-1, .100), (-.96, .050), (-.70, .012), (0, 0), (.70, .012), (.96, .050), (1, .100))])
    h.sheet([q[::-1] for q in rows], "son", 2, .005, "nhua")
    h.tube([(0, fy - .02 + (rf + .056) * math.cos(math.radians(a)) * 1.0 + .02, rf + (rf + .056) * math.sin(math.radians(a))) for a in (40, 60, 80, 98)], .0055, "crom", 6)
    h.tube([(0, .53, .55), (0, .47, .74), (0, .425, .93)], .026, "son", 12)
    h.tube([(-.070, fy, rf), (-.078, fy - .05, rf + .16), (-.050, .54, .56), (0, .52, .60)], .020, "nhom", 10)
    shock(h, (.075, fy - .02, rf + .03), (.06, .555, .53), .024)
    h.lathe([(.072, .001), (.072, .022), (-.072, .022), (-.072, .001)], (0, fy, rf), "nhom", n=14)
    h.loft([(0, .515, .990, .060, .062, 6), (0, .470, 1.000, .088, .080, 4), (0, .410, 1.005, .082, .066), (0, .355, 1.000, .045, .035)], "son", 16, 2, .92)
    for s in (1, -1):
        h.tube([(s * .04, .430, 1.005), (s * .13, .412, 1.012), (s * .225, .388, 1.015)], lambda t: .042 - .020 * t, "son", 14)
    h.lathe([(-.03, .080, "crom"), (.012, .082, "crom"), (.018, .074, "crom"), (.010, .070, "den_truoc"), (.024, .045, "den_truoc"), (.028, .001, "den_truoc")], (0, .528, .995), "crom", n=30, axis="Y")
    h.lathe([(0, .044, "crom"), (.010, .042, "crom"), (.008, .036, "trang"), (.009, .001, "trang")], (0, .408, 1.064), "crom", n=22, axis="Z")
    grips(h, .415, 1.000, .335, .070, .016)
    bike_done(b, h, stand_leg((-.10, -.06, -.232)), (0, .465, .86), (-.10, -.12, .245), (bike_wheel("banh_truoc_g", rf, .085, "duc", True), (0, fy, rf)), (bike_wheel("banh_sau_g", rr, .090, "duc", False), (0, ry, rr)), "xe_ga_co")


def maxi():
    """Xe tay ga phân khối lớn 350 phân khối: dài 2,16 m, trục cách 1,51 m, yên cao 0,79 m, kính chắn gió, đèn đôi, phanh đĩa kép."""
    b, h = Part(), Part()
    rf, rr, fy, ry = .305, .295, .775, -.735
    # đầu xe cố định: mặt nạ nhọn, đèn đôi, kính chắn gió
    b.loft([(0, .905, .770, .040, .030, 5), (0, .865, .795, .115, .085, 8), (0, .780, .835, .185, .130, 10), (0, .660, .865, .215, .155, 8), (0, .540, .860, .205, .150), (0, .450, .840, .165, .110)], "son", 16, 2, .66)
    b.loft([(0, .870, .705, .040, .025, -10), (0, .820, .680, .100, .055, -10), (0, .730, .640, .150, .085, -8), (0, .600, .600, .170, .110), (0, .470, .570, .165, .120)], "nhua", 14, 2, .6)
    for s in (1, -1):
        b.loft([(s * .045, .908, .790, .022, .016, 0), (s * .095, .870, .812, .042, .022, 0), (s * .155, .795, .850, .030, .016, 0), (s * .188, .72, .880, .010, .007, 0)], "den_truoc", 10, 2, .6)
        b.loft([(s * .050, .895, .748, .020, .008, 0), (s * .105, .850, .765, .030, .009, 0), (s * .160, .775, .800, .014, .006, 0)], "den_truoc", 8, 1, .6)
        b.loft([(s * .190, .745, .815, .010, .012, 0), (s * .208, .690, .840, .012, .016, 0), (s * .214, .630, .855, .006, .008, 0)], "cam", 8, 1, .6)
        # cánh yếm hai bên và gác chân dài
        rows = []
        for y0, z, w in ((.700, .800, .175), (.690, .690, .205), (.610, .560, .225), (.500, .430, .220), (.380, .330, .200)):
            rows.append([(s * (w + .035 * t), y0 - .26 * t, z - .02 * t) for t in (0, .35, .7, 1)])
        b.sheet(rows if s > 0 else [q[::-1] for q in rows], "son", 2, .012, "nhua")
        b.loft([(s * .190, .400, .340, .050, .028), (s * .195, .20, .285, .066, .028), (s * .190, -.05, .285, .066, .030), (s * .165, -.24, .330, .045, .035)], "nhua", 12, 2, .5)
        for i in range(5):
            b.box((s * .200, .26 - i * .07, .316), (.085, .012, .006), "lot", .002, 1)
        b.loft([(s * .232, .29, .245, .014, .030), (s * .238, .05, .225, .016, .040), (s * .215, -.22, .255, .014, .036)], "son", 10, 1, .6)
    kv = []
    for y, z, w in ((.800, .935, .125), (.715, 1.050, .140), (.625, 1.165, .130), (.560, 1.245, .095)):
        kv.append([(x * w, y - .075 * abs(x) ** 2, z) for x in (1, .6, 0, -.6, -1)])
    b.sheet(kv, "kinh", 2, .006)
    b.loft([(0, .640, .985, .130, .020, 40), (0, .560, 1.030, .140, .022, 30), (0, .490, 1.020, .110, .020, 10)], "nhua", 12, 1, .6)
    b.box((0, .525, 1.045), (.19, .10, .014), "man_hinh", .010, 2, (.55, 0, 0))
    # ống giữa cao, thân sau, yên hai tầng lớn
    b.loft([(0, .46, .620, .135, .150), (0, .30, .545, .115, .135), (0, .12, .520, .110, .135), (0, -.04, .545, .120, .150), (0, -.12, .57, .13, .15)], "nhua", 14, 2, .62)
    b.loft([(0, .34, .690, .060, .012), (0, .18, .655, .078, .014), (0, .02, .670, .078, .014)], "nhua_xam", 10, 1, .6)
    b.loft([(0, -.09, .520, .140, .150), (0, -.20, .560, .185, .165), (0, -.38, .605, .200, .150), (0, -.60, .675, .185, .115), (0, -.82, .755, .145, .080), (0, -1.00, .820, .090, .048), (0, -1.075, .845, .048, .026)], "son", 16, 2, .64)
    for s in (1, -1):
        b.loft([(s * .165, -.16, .425, .016, .055), (s * .188, -.34, .465, .014, .055), (s * .182, -.56, .555, .012, .038), (s * .150, -.78, .665, .008, .016)], "nhua_xam", 10, 1, .6)
        b.tube([(s * .125, -.68, .850), (s * .150, -.82, .885), (s * .130, -1.00, .925), (s * .075, -1.04, .925)], .013, "nhua_xam", 10)
    b.loft([(0, -.02, .715, .075, .030), (0, -.10, .745, .135, .045), (0, -.26, .770, .180, .050), (0, -.42, .780, .185, .052), (0, -.52, .815, .170, .055)], "da_den", 16, 2, .60)
    b.loft([(0, -.48, .820, .150, .045), (0, -.56, .868, .158, .046), (0, -.74, .895, .150, .042), (0, -.92, .908, .110, .030)], "da_den", 16, 2, .60)
    for s in (1, -1):
        b.loft([(s * .045, -1.082, .825, .024, .012), (s * .085, -1.055, .815, .028, .014), (s * .120, -1.005, .800, .012, .008)], "den_sau", 10, 1, .6)
        blinker(b, (s * .05, -1.00, .70), (s * .145, -1.02, .695))
    fender(b, (ry, rr), rr + .040, .080, 40, 160, "nhua", .05)
    b.box((0, -1.02, .665), (.11, .025, .27), "nhua", .01, 2, (-.42, 0, 0))
    plate(b, -1.055, .620, -.42)
    # máy, truyền động, giảm xóc đôi, ống xả lớn
    b.box((0, -.32, .36), (.24, .34, .22), "nhua_xam", .05, 3)
    b.loft([(-.135, -.26, .300, .045, .085), (-.150, -.46, .295, .050, .080), (-.145, -.70, .295, .045, .080), (-.135, -.80, .295, .028, .050)], "nhom", 12, 1, .6)
    b.lathe([(-.202, .001), (-.202, .048), (-.188, .060)], (0, -.36, .298), "nhua", n=22)
    b.tube([(.125, ry, rr), (.130, -.44, .32)], .024, "nhom", 10)
    for s in (1, -1):
        shock(b, (s * .150, -.76, .37), (s * .140, -.66, .66), .025, "do", 11)
        b.tube([(s * .10, -.20, .235), (s * .125, -.42, .05)], .012, "thep", 8)
    b.tube([(.08, -.20, .26), (.15, -.28, .215), (.165, -.40, .235)], .020, "thep", 10)
    exhaust(b, (.172, -.36, .250), (.200, -.98, .420), .068)
    # cổ lái: phuộc đôi, chắn bùn, ghi đông trần
    fender(h, (fy, rf), rf + .036, .070, 20, 140, "son", .060)
    for s in (1, -1):
        h.tube([(s * .088, fy, rf), (s * .088, fy - .060, rf + .20)], .025, "nhua_xam", 12)
        h.tube([(s * .088, fy - .055, rf + .18), (s * .082, .610, .78)], .0175, "crom", 10)
        h.box((s * .078, fy - .105, rf + .03), (.036, .06, .09), "vang_dong", .012)
    h.box((0, .615, .765), (.20, .05, .034), "thep", .01)
    h.tube([(0, .615, .76), (0, .52, 1.04)], .022, "thep", 10)
    h.loft([(0, .53, 1.055, .055, .020), (0, .49, 1.068, .070, .024), (0, .45, 1.062, .050, .018)], "nhua", 10, 1, .6)
    grips(h, .490, 1.062, .365, .095, .020)
    bike_done(b, h, stand_leg((-.12, -.07, -.235)), (0, .55, .92), (-.13, -.16, .250), (bike_wheel("banh_truoc_g", rf, .120, "duc", True), (0, fy, rf)), (bike_wheel("banh_sau_g", rr, .150, "duc", True), (0, ry, rr)), "xe_ga_lon")


# ---------------------------------------------------------------- xe buýt

# Ba xe buýt ở Cát Bà (nguồn: vehicles/NGUON.md). y tính từ giữa hai trục, đầu xe dương; cửa khách bên phải: (mép sau, mép trước).
# ---------------------------------------------------------------- xe đạp

def spoke_wheel(name, r, w, disc=False, cogs=0, blocks=False):
    """Bánh xe đạp: lốp mảnh, vành nhôm hai tầng, 32 nan đan chéo, moay ơ; disc: đĩa phanh bên trái; cogs: số tầng líp bên phải; blocks: gai lốp địa hình."""
    p = Part()
    n = 48
    p.lathe([(-w * .34, r - w * .92, "lop"), (-w * .5, r - w * .52, "lop"), (-w * .36, r - w * .14, "lop"), (0, r, "lop"), (w * .36, r - w * .14, "lop"), (w * .5, r - w * .52, "lop"), (w * .34, r - w * .92, "lop")], (0, 0, 0), "lop", n=n)
    q, rim = r - w * .92, "vanh" if not blocks else "vanh_toi"
    p.lathe([(-w * .36, q + .004), (-w * .36, q - .010), (-.005, q - .024), (.005, q - .024), (w * .36, q - .010), (w * .36, q + .004)], (0, 0, 0), rim, n=n)
    if blocks:
        for i in range(56):
            a = 2 * math.pi * i / 56
            rot = Matrix.Rotation(a, 4, "X")
            for x, h, t in (((0, .002, 0), (-w * .36, -.006, .5), (w * .36, -.006, -.5)) if i % 2 else ((-w * .2, .000, .2), (w * .2, .000, -.2))):
                v = [(x + a_ * w * .10, b_ * .0075, r - .006 + h + c_ * .0045) for a_ in (-1, 1) for b_ in (-1, 1) for c_ in (-1, 1)]
                p.raw([tuple(rot @ Vector(k)) for k in v], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (1, 5, 7, 3)], "lop")
    p.lathe([(-.050, .001), (-.050, .008), (-.036, .008), (-.034, .023), (-.029, .023), (-.026, .013), (.026, .013), (.029, .023), (.034, .023), (.036, .008), (.050, .008), (.050, .001)], (0, 0, 0), "nhom", n=16)
    for i in range(32):
        a = 2 * math.pi * i / 32
        s = 1 if i % 2 else -1
        b = a + (.42 if i % 4 < 2 else -.42)
        p.tube([(s * .032, .021 * math.cos(a), .021 * math.sin(a)), (s * .002, (q - .02) * math.cos(b), (q - .02) * math.sin(b))], .0012, "crom", 3, 0, caps=False)
    p.tube([(.004, (q - .02) * .9, (q - .02) * .435), (.004, (q - .062) * .9, (q - .062) * .435)], .0042, "nhua", 6, 0)  # van
    p.box((0, -(q - .10) * .7, (q - .10) * .7), (.012, .030, .075), "cam", .004, 1, (math.radians(45), 0, 0))  # tấm phản quang
    if disc:
        for i in range(6):
            a = 2 * math.pi * i / 6
            p.tube([(-.040, .015 * math.cos(a), .015 * math.sin(a)), (-.040, .062 * math.cos(a + .5), .062 * math.sin(a + .5))], .0035, "thep", 4, 0)
        p.lathe([(-.041, .058), (-.041, .080), (-.039, .080), (-.039, .058), (-.041, .058)], (0, 0, 0), "dia_phanh", n=30)
    for i in range(cogs):
        c, x = .052 - .0055 * i if cogs > 1 else .036, .037 + i * .0036
        p.lathe([(x, .012), (x, c), (x + .0018, c), (x + .0018, .012)], (0, 0, 0), "thep" if i % 2 else "nhom", n=22)
    return p.build(name)


def crank(ring, arm=.17, guard=False):
    """Đùi đĩa: gốc ở trục giữa, đùi phải chỉ tới trước (+Y), đùi trái ra sau."""
    p = Part()
    p.lathe([(-.062, .001), (-.062, .013), (.062, .013), (.062, .001)], (0, 0, 0), "thep", n=14)
    for k, rr in enumerate(ring):
        x = .046 - k * .007
        p.lathe([(x, rr - .013), (x, rr), (x + .0025, rr), (x + .0025, rr - .013), (x, rr - .013)], (0, 0, 0), "thep" if k else "nhua", n=40)
        if k == 0:
            for i in range(36):
                a = 2 * math.pi * i / 36
                p.box((x + .0012, (rr + .002) * math.cos(a), (rr + .002) * math.sin(a)), (.0024, .006, .006), "thep", 0, 1, (a, 0, 0))
    if guard:
        p.lathe([(.053, ring[0] - .010), (.053, ring[0] + .007), (.056, ring[0] + .007), (.056, ring[0] - .010), (.053, ring[0] - .010)], (0, 0, 0), "nhua", n=40)
    for i in range(5):
        a = 2 * math.pi * i / 5
        p.loft([(.050, .010 * math.cos(a), .010 * math.sin(a), .003, .010), (.049, (ring[0] - .010) * math.cos(a), (ring[0] - .010) * math.sin(a), .003, .005)], "nhom", 6, 0)
    for s in (1, -1):
        p.loft([(s * .066, -s * .016, 0, .009, .017), (s * .070, s * .02, 0, .010, .016), (s * .076, s * arm * .55, 0, .008, .012), (s * .080, s * (arm - .01), 0, .008, .013), (s * .080, s * (arm + .012), 0, .007, .009)], "nhom" if not guard else "crom", 10, 1, .7)
        p.lathe([(s * .066, .009), (s * .078, .009), (s * .078, .001)], (0, 0, 0), "nhua", n=10)
    return p.build("dui_dia")


def pedal(name, s, wide=.095):
    p = Part()
    p.tube([(-s * .045, 0, 0), (s * wide * .5, 0, 0)], .0065, "thep", 8)
    for y in (-1, 1):
        p.box((s * .006, y * .036, 0), (wide, .012, .022), "nhua", .003, 1)
        p.box((s * .006, y * .0435, 0), (.055, .003, .013), "cam", .001, 1)
    for x in (-.5, 0, .5):
        p.box((s * .006 + x * wide * .92, 0, 0), (.009, .070, .016), "nhua_xam", .002, 1)
    return p.build(name)


def saddle(p, y, z, wide, long, m):
    p.loft([(0, y + long * .52, z - .012, .016, .012), (0, y + long * .40, z - .002, .024, .019), (0, y + long * .12, z, .034, .022), (0, y - long * .16, z + .004, wide * .40, .026), (0, y - long * .36, z + .012, wide * .5, .028), (0, y - long * .47, z + .014, wide * .40, .020)], m, 14, 2, .72)
    for s in (1, -1):
        p.tube([(s * .012, y + long * .36, z - .020), (s * .022, y + .03, z - .045), (s * .022, y - .05, z - .045), (s * .045, y - long * .36, z - .018)], .0035, "thep", 6)


def bar_end(p, a, b, lever=True):
    """Tay nắm từ a (trong) ra b (ngoài), tay phanh phía trước."""
    a, b = Vector(a), Vector(b)
    s = 1 if b.x > 0 else -1
    p.tube([tuple(a), tuple(b)], .0155, "da_den", 12, 0)
    for t in (0, 1):
        c = a.lerp(b, t)
        p.lathe([(-.004, .001), (-.004, .018), (.004, .018), (.004, .001)], tuple(c), "nhua", n=12)
    g = a + (a - b).normalized() * .025
    p.box(tuple(g), (.026, .030, .026), "nhua", .005)
    p.tube([tuple(g + Vector((0, .018, 0))), tuple(g + Vector((s * .02, .050, -.010))), tuple(b + Vector((-s * .02, .046, -.018)))], .0052, "nhom", 6)


def city_bike():
    """Xe đạp phố khung thấp dễ bước lên, giỏ mây trước, yên sau có nệm, chắn xích, chắn bùn: bánh 26 inch, dài 1,76 m."""
    b, h, k = Part(), Part(), Part()
    r, fy, ry, w = .335, .555, -.535, .040
    bb = (0, -.085, .285)
    ax = lambda z: .512 - (z - r) * .364  # trục cổ lái ngả 20 độ
    top, low = (0, ax(.86), .86), (0, ax(.72), .72)
    seat = (0, -.235, .745)
    b.tube([low, top], .0195, "son", 14, 0)
    for z in (.715, .865):
        b.lathe([(-.006, .001), (-.006, .023), (.006, .023), (.006, .001)], (0, ax(z), z), "crom", n=16, axis="Z")
    b.tube([bb, seat], .0165, "son", 12, 0)
    b.lathe([(-.036, .001), (-.036, .022), (.036, .022), (.036, .001)], bb, "son", n=16)
    # hai ống dưới cong song song kiểu khung nữ
    b.tube([(0, ax(.745), .745), (0, .235, .560), (0, .075, .360), (0, -.02, .300), bb], .0175, "son", 12, 3)
    b.tube([(0, ax(.825), .825), (0, .200, .640), (0, .02, .455), (0, -.10, .425), (0, -.143, .440)], .0125, "son", 12, 3)
    for s in (1, -1):
        b.tube([(s * .020, -.105, .285), (s * .046, -.24, .300), (s * .058, ry, r)], .0085, "son", 10)
        b.tube([(s * .014, -.225, .715), (s * .048, -.30, .640), (s * .058, ry, r)], .0070, "son", 10)
        b.box((s * .058, ry, r), (.006, .040, .034), "thep", .006, 1)
        b.lathe([(-.007, .001), (-.007, .010), (.007, .010), (.007, .001)], (s * .066, ry, r), "crom", n=10)
        b.tube([(s * .062, ry, r + .01), (s * .066, ry - .035, .690)], .0042, "nhua", 6)
        b.tube([(s * .062, ry, r + .005), (s * .040, ry - .235, .505)], .0025, "crom", 5)
    # cọc yên, yên nệm nâu có lò xo
    b.lathe([(-.016, .001), (-.016, .022), (.016, .022), (.016, .001)], (0, -.232, .735), "crom", n=14, axis="Z")
    b.tube([seat, (0, -.262, .835)], .0135, "crom", 12, 0)
    saddle(b, -.275, .868, .205, .265, "da_nau")
    for s in (1, -1):
        for i in range(5):
            b.lathe([(-.0035, .015), (.0035, .015)], (s * .055, -.365, .822 + i * .010), "crom", n=10, axis="Z")
    # yên sau (gác ba ga) có nệm
    for s in (1, -1):
        b.tube([(s * .050, -.265, .690), (s * .066, -.36, .705), (s * .066, -.735, .705), (s * .02, -.765, .705), (0, -.765, .705)], .0052, "nhua", 8)
    for i in range(5):
        b.tube([(-.064, -.38 - i * .08, .705), (.064, -.38 - i * .08, .705)], .0036, "nhua", 6)
    b.loft([(0, -.355, .728, .062, .017), (0, -.40, .732, .080, .024), (0, -.68, .732, .080, .024), (0, -.725, .728, .062, .017)], "da_nau", 14, 1, .55)
    b.loft([(0, -.762, .668, .028, .022), (0, -.778, .668, .030, .024), (0, -.786, .668, .020, .016)], "den_sau", 12, 1, .6)
    fender(b, (ry, r), r + .026, .030, 22, 205, "son", .020, 18)
    # chắn xích
    b.loft([(.052, -.005, .285, .010, .058), (.052, -.10, .295, .012, .095), (.052, -.24, .307, .010, .066), (.052, -.42, .324, .009, .048), (.052, -.565, .335, .006, .028)], "da_nau", 16, 1, .75)
    # chân chống cạnh, dây phanh sau
    b.box((-.050, -.42, .285), (.030, .034, .024), "thep", .005)
    b.tube([(-.018, ax(.80) - .02, .81), (-.022, .19, .600), (-.022, .05, .405), (-.03, -.12, .330), (-.045, -.40, .335)], .0028, "nhua", 5)
    k.tube([(0, 0, 0), (-.030, .005, -.13), (-.075, .012, -.255)], .0075, "crom", 8)
    k.box((-.083, .012, -.262), (.034, .028, .010), "nhua", .003)
    # cổ lái, phuộc, giỏ
    h.tube([(0, ax(.70), .70), (0, ax(.965), .965)], .0125, "crom", 12, 0)
    h.box((0, ax(.690), .695), (.105, .036, .026), "son", .010)
    for s in (1, -1):
        h.tube([(s * .044, ax(.70), .70), (s * .046, ax(.52), .52), (s * .048, .490, .405), (s * .050, fy, r)], .0100, "son", 10)
        h.lathe([(-.007, .001), (-.007, .010), (.007, .010), (.007, .001)], (s * .060, fy, r), "crom", n=10)
        h.tube([(s * .052, fy, r + .005), (s * .040, fy + .215, .520)], .0025, "crom", 5)
        # ghi đông cánh bướm vòng về phía người lái
        h.tube([(0, ax(.965) + .018, .968), (s * .06, ax(.965) + .035, .985), (s * .17, .270, 1.035), (s * .265, .195, 1.050), (s * .295, .075, 1.038)], .0110, "crom", 12, 2)
        bar_end(h, (s * .282, .150, 1.047), (s * .298, .035, 1.032))
        h.tube([(s * .255, .20, 1.040), (s * .12, .37, .98), (s * .03, .375, .85), (s * .02, .37, .74)], .0028, "nhua", 5)
    h.lathe([(-.018, .001), (-.018, .017), (.018, .017), (.018, .001)], (0, ax(.955), .955), "crom", n=14, axis="Z")
    h.lathe([(0, .001), (0, .024), (.010, .023), (.018, .014), (.021, .001)], (-.215, .225, 1.062), "crom", n=18, axis="Z")  # chuông
    fender(h, (fy, r), r + .026, .030, 12, 150, "son", .020, 16)
    for s in (1, -1):
        h.box((s * .030, ax(.70) + .036, .672), (.012, .040, .050), "nhom", .004)  # càng phanh
    cy, cz, hw, hd, hh = .505, .800, .168, .118, .115
    def basket(t, u):
        """t: chu vi 0..1, u: cao 0..1"""
        a = 2 * math.pi * t
        f = .84 + .16 * u
        return (math.copysign(abs(math.cos(a)) ** .45, math.cos(a)) * hw * f, cy + math.copysign(abs(math.sin(a)) ** .45, math.sin(a)) * hd * f, cz + hh * (2 * u - 1))
    for j in range(9):
        h.tube([basket(i / 40, j / 8) for i in range(41)], .0050 if j < 8 else .0095, "da_nau", 5 if j < 8 else 8, 0, caps=False)
    for i in range(36):
        h.tube([basket((i + .5) / 36, u) for u in (0, .5, 1)], .0042, "da_nau", 4, 0, caps=False)
    for i in range(9):
        h.tube([(-hw * .8, cy + (i - 4) * .023, cz - hh), (hw * .8, cy + (i - 4) * .023, cz - hh)], .0045, "da_nau", 4, 0)
    for s in (1, -1):
        h.tube([(s * .06, .400, .70), (s * .06, .40, .955), (s * .05, .31, .985)], .0050, "nhua", 6)
        h.tube([(s * .055, fy, r + .01), (s * .075, .55, .52), (s * .075, .53, .685)], .0045, "nhua", 6)
    h.loft([(0, .640, .645, .024, .022), (0, .672, .645, .034, .032), (0, .690, .645, .032, .030)], "nhua", 14, 1, .8)
    h.loft([(0, .688, .645, .030, .028), (0, .697, .645, .024, .022)], "den_truoc", 14, 1, .8)
    h.tube([(0, .55, .665), (0, .650, .640)], .006, "nhua", 6)
    neck = top
    h.v = [tuple(Vector(p) - Vector(neck)) for p in h.v]
    objs = [(b.build("than"), (0, 0, 0)), (h.build("co_lai"), neck), (k.build("chan_chong"), (-.055, -.42, .275)),
            (spoke_wheel("banh_truoc_g", r, w), (0, fy, r)), (spoke_wheel("banh_sau_g", r, w, cogs=1), (0, ry, r)),
            (crank([.078], .165), bb), (pedal("ban_dap_p", 1), (.128, bb[1] + .165, bb[2])), (pedal("ban_dap_t", -1), (-.128, bb[1] - .165, bb[2]))]
    finish(objs, [(objs[3][0], objs[1][0])], OUT + "/xe_dap.glb")


def mountain_bike():
    """Xe đạp địa hình 26 inch: khung nhôm ống to, phuộc nhún, phanh đĩa, ba đĩa bảy líp, lốp gai."""
    b, h, k = Part(), Part(), Part()
    r, fy, ry, w = .340, .560, -.535, .054
    bb = (0, -.100, .300)
    ax = lambda z: .518 - (z - r) * .364
    top, low = (0, ax(.885), .885), (0, ax(.765), .765)
    b.tube([low, top], .0235, "son", 16, 0)
    for z in (.760, .890):
        b.lathe([(-.007, .001), (-.007, .027), (.007, .027), (.007, .001)], (0, ax(z), z), "nhua", n=18, axis="Z")
    st = lambda z: -.100 - (z - .300) * .305
    b.tube([bb, (0, st(.735), .735)], .0175, "son", 14, 0)
    b.lathe([(-.036, .001), (-.036, .025), (.036, .025), (.036, .001)], bb, "son", n=18)
    b.loft([(0, ax(.795) - .012, .795, .021, .030, 40), (0, .235, .668, .022, .031, 45), (0, .06, .474, .022, .029, 48), (0, -.085, .315, .021, .024, 48)], "son", 14, 1, .85)
    b.loft([(0, ax(.860) - .010, .862, .017, .019, 20), (0, .10, .775, .015, .017, 22), (0, -.12, .700, .014, .015, 20), (0, st(.678), .678, .014, .014, 20)], "son", 14, 1, .85)
    for s in (1, -1):  # vạch trang trí hai bên ống dưới
        b.loft([(s * .0215, .250, .690, .002, .012, 45), (s * .0225, .150, .575, .002, .014, 48), (s * .0220, .030, .443, .002, .006, 48)], "trang", 8, 1, .6)
        b.tube([(s * .022, -.12, .300), (s * .046, -.24, .312), (s * .060, ry, r)], .0100, "son", 10)
        b.tube([(s * .013, st(.665), .665), (s * .050, -.31, .570), (s * .060, ry, r)], .0080, "son", 10)
        b.box((s * .061, ry, r), (.007, .044, .040), "nhom", .008, 1)
        b.lathe([(-.007, .001), (-.007, .010), (.007, .010), (.007, .001)], (s * .070, ry, r), "thep", n=10)
    b.lathe([(-.013, .001), (-.013, .023), (.013, .023), (.013, .001)], (0, st(.735), .735), "nhua", n=14, axis="Z")
    b.box((.028, st(.735) + .005, .735), (.030, .008, .012), "nhom", .003)
    b.tube([(0, st(.73), .73), (0, st(.875), .875)], .0140, "nhua", 12, 0)
    saddle(b, -.290, .915, .150, .275, "da_den")
    b.loft([(0, -.424, .908, .020, .010), (0, -.432, .906, .018, .009)], "den_sau", 8, 1, .7)
    # xích, tay đề sau, củ đề trước, phanh đĩa sau
    for dz, z1 in ((.088, .050), (-.088, -.050)):
        n0, n1 = Vector((.046, bb[1], bb[2] + dz)), Vector((.046, ry, r + z1 * .8))
        if dz > 0:
            b.tube([tuple(n0), tuple(n1)], .0036, "thep", 5, 0)
        else:
            b.tube([tuple(n0), (.046, ry + .085, r - .165)], .0036, "thep", 5, 0)
            b.tube([(.046, ry + .050, r - .150), (.046, ry + .036, r - .085), (.046, ry + .015, r - .040)], .0036, "thep", 5, 0)
    b.tube([(.064, ry - .005, r - .015), (.066, ry + .005, r - .060), (.060, ry + .036, r - .085)], .0110, "nhua", 8)
    b.loft([(.052, ry + .036, r - .080, .005, .014), (.052, ry + .062, r - .165, .005, .014)], "nhua_xam", 8, 1, .7)
    for dy, dz in ((.036, -.085), (.070, -.160)):
        b.lathe([(.041, .001), (.041, .018), (.051, .018), (.051, .001)], (0, ry + dy, r + dz), "nhua", n=12)
    b.box((.030, st(.43) + .005, .425), (.030, .040, .050), "nhua", .008)
    b.box((-.058, ry + .070, r + .050), (.026, .046, .034), "nhom", .008, 2, (.8, 0, 0))
    b.tube([(-.020, .24, .720), (-.025, .05, .505), (-.028, -.10, .345), (-.050, -.33, .350), (-.058, ry + .08, r + .045)], .0028, "nhua", 5)
    b.tube([(.022, .24, .715), (.026, .06, .505), (.028, -.09, .335), (.052, -.38, .315), (.064, ry + .03, r - .03)], .0028, "nhua", 5)
    # bình nước gắn ống dưới
    d = Vector((0, -.165, -.183)).normalized()
    c = Vector((0, .108, .600))
    rot = d.to_track_quat("Z", "Y").to_matrix()
    b.lathe([(-.105, .001), (-.105, .010), (-.085, .013), (-.082, .030), (-.060, .035), (.075, .035), (.082, .030), (.082, .001)], tuple(c), "xanh_bien", n=18, axis="Z", rot=rot)
    b.lathe([(-.106, .001), (-.106, .011), (-.084, .013), (-.081, .032), (-.062, .036), (-.060, .035)], tuple(c), "nhua", n=18, axis="Z", rot=rot)
    for t in (-.02, .055):
        b.lathe([(t - .003, .0355), (t - .003, .039), (t + .003, .039), (t + .003, .0355)], tuple(c), "nhom", n=18, axis="Z", rot=rot)
    b.box((-.050, -.395, .295), (.030, .036, .026), "thep", .005)
    k.tube([(0, 0, 0), (-.030, .004, -.13), (-.078, .010, -.262)], .0075, "nhua_xam", 8)
    k.box((-.086, .010, -.270), (.034, .028, .010), "nhua", .003)
    # phuộc nhún
    h.tube([(0, ax(.75), .75), (0, ax(.955), .955)], .0145, "nhua", 12, 0)
    h.loft([(-.068, ax(.735) + .004, .728, .001, .022), (-.050, ax(.735), .735, .018, .026), (0, ax(.745), .745, .018, .024), (.050, ax(.735), .735, .018, .026), (.068, ax(.735) + .004, .728, .001, .022)], "nhua", 10, 1, .8)
    for s in (1, -1):
        d0 = .012  # ống phuộc nằm trước trục lái
        h.tube([(s * .062, ax(.735) + d0, .735), (s * .062, ax(.545) + d0 + .010, .545)], .0140, "crom", 12, 0)
        h.lathe([(-.006, .001), (-.006, .017), (.006, .017), (.006, .001)], (s * .062, ax(.752) + d0, .752), "xanh_bien" if s < 0 else "nhom", n=14, axis="Z")
        h.tube([(s * .062, ax(.590) + d0 + .008, .590), (s * .063, ax(.42) + d0 + .016, .420), (s * .064, fy, r - .005)], .0205, "nhua", 12, 1)
        h.lathe([(-.008, .001), (-.008, .012), (.008, .012), (.008, .001)], (s * .082, fy, r), "thep", n=10)
    h.tube([(-.062, .500, .565), (-.055, .535, .640), (0, .550, .705), (.055, .535, .640), (.062, .500, .565)], .0105, "nhua", 10)
    h.box((-.064, fy - .062, r + .055), (.028, .044, .036), "nhom", .008, 2, (-.7, 0, 0))
    # pô tăng, ghi đông gần thẳng
    y0 = ax(.945)
    h.box((0, y0 + .030, .958), (.040, .088, .034), "nhua", .010, 2, (.12, 0, 0))
    h.lathe([(-.022, .001), (-.022, .021), (.022, .021), (.022, .001)], (0, y0 + .070, .965), "nhua", n=14)
    for s in (1, -1):
        h.tube([(0, y0 + .070, .965), (s * .07, y0 + .070, .967), (s * .15, y0 + .062, .985), (s * .325, y0 + .030, .992)], .0125, "nhua", 12, 2)
        bar_end(h, (s * .215, y0 + .051, .988), (s * .328, y0 + .029, .992))
        h.box((s * .172, y0 + .045, .970), (.040, .045, .026), "nhua", .008)  # tay đề
        h.tube([(s * .19, y0 + .085, .980), (s * .10, y0 + .130, .94), (s * .03, y0 + .100, .86), (s * .022, y0 + .075, .80)], .0028, "nhua", 5)
    h.tube([(-.03, y0 + .100, .86), (-.055, .475, .700), (-.075, .500, .52), (-.066, fy - .055, r + .075)], .0028, "nhua", 5)
    h.lathe([(0, .001), (0, .020), (.009, .019), (.015, .012), (.018, .001)], (-.105, y0 + .066, .985), "nhua_bong", n=16, axis="Z")
    h.loft([(0, y0 + .100, .995, .016, .014), (0, y0 + .135, .995, .019, .017), (0, y0 + .150, .995, .018, .016)], "nhua", 12, 1, .8)
    h.loft([(0, y0 + .148, .995, .016, .014), (0, y0 + .156, .995, .012, .010)], "den_truoc", 12, 1, .8)
    neck = top
    h.v = [tuple(Vector(p) - Vector(neck)) for p in h.v]
    objs = [(b.build("than"), (0, 0, 0)), (h.build("co_lai"), neck), (k.build("chan_chong"), (-.055, -.395, .285)),
            (spoke_wheel("banh_truoc_g", r, w, True, blocks=True), (0, fy, r)), (spoke_wheel("banh_sau_g", r, w, True, 7, True), (0, ry, r)),
            (crank([.088, .070, .052], .17, True), bb), (pedal("ban_dap_p", 1), (.128, bb[1] + .17, bb[2])), (pedal("ban_dap_t", -1), (-.128, bb[1] - .17, bb[2]))]
    finish(objs, [(objs[3][0], objs[1][0])], OUT + "/xe_dap_dia_hinh.glb")


BUSES = {
    "xe_buyt_hong": {"yf": 4.45, "yr": -4.45, "W": 1.22, "H": 3.08, "r": .46, "ax": 2.15, "zf": .74, "doors": [(3.02, 4.02), (-.62, .52)], "drv": (3.04, 3.96), "seat": (-.60, 3.22), "belt": 1.22, "top": 2.34,
                     "left": [(1.72, 2.92), (.44, 1.64), (-.84, .36), (-2.12, -.92), (-3.40, -2.20)], "right": [(1.86, 2.90), (.68, 1.78), (-2.02, -.78), (-3.40, -2.10)],
                     "pairs": [2.05, 1.25, .45, -.35, -1.15, -1.95, -2.75], "ones": [2.05, 1.25, -1.15, -1.95, -2.75], "cols": (-.93, -.49, .93), "back": -3.62, "col": "ghe_xanh",
                     "strip": "CÁI VIỀNG - PHÙ LONG - HIỀN HÀO - XUÂN ĐÁM - SUN CÁT BÀ", "board": "14  CÁI VIỀNG - SUN CÁT BÀ", "num": "14"},
    "xe_buyt_kem": {"yf": 3.40, "yr": -3.62, "W": 1.03, "H": 2.72, "r": .385, "ax": 2.05, "zf": .72, "doors": [(.62, 1.42)], "drv": (1.62, 2.52), "seat": (-.50, 1.86), "belt": 1.18, "top": 2.06,
                    "left": [(.28, 1.42), (-.96, .20), (-2.20, -1.04), (-3.24, -2.28)], "right": [(1.60, 2.40), (-.62, .50), (-1.92, -.70), (-3.24, -2.00)],
                    "pairs": [.95, .20, -.55, -1.30, -2.05], "ones": [.02, -.68, -1.38, -2.08], "cols": (-.78, -.37, .78), "back": -2.88, "col": "ghe_luc",
                    "strip": "CÁT BÀ - VƯỜN QUỐC GIA - GIA LUẬN", "board": "VƯỜN QUỐC GIA - GIA LUẬN", "num": ""},
    "xe_buyt_xanh": {"yf": 5.10, "yr": -5.10, "W": 1.245, "H": 3.18, "r": .48, "ax": 2.65, "zf": .72, "doors": [(3.58, 4.64), (-.62, .58)], "drv": (3.60, 4.56), "seat": (-.62, 3.82), "belt": 1.12, "top": 2.44,
                     "left": [(2.16, 3.46), (.80, 2.08), (-.56, .72), (-1.92, -.64), (-3.28, -2.00), (-4.10, -3.36)], "right": [(2.16, 3.44), (.74, 2.08), (-2.10, -.78), (-3.28, -2.18), (-4.10, -3.36)],
                     "pairs": [2.60, 1.80, 1.00, .20, -.60, -1.40, -2.20, -3.00], "ones": [2.60, 1.80, 1.15, -1.40, -2.20, -3.00], "cols": (-.95, -.50, .95), "back": -4.02, "col": "da_xam",
                     "strip": "BẾN BÈO - TÙNG THU - SUN CÁT BÀ - CÁT CÒ", "board": "BẾN BÈO - CÁT CÒ", "num": ""},
}


def bus(kind):
    B_ = BUSES[kind]
    mini, sun = kind == "xe_buyt_kem", kind == "xe_buyt_xanh"
    yf, yr, W, H, r, ax, zf, belt, top = (B_[k] for k in ("yf", "yr", "W", "H", "r", "ax", "zf", "belt", "top"))
    body, door = Part(), Part()
    ys = sorted({round(y, 3) for a in B_["left"] + B_["right"] + B_["doors"] + [B_["drv"]] for y in a} | {yr + .30, yf - .34})
    step = .34
    a, b = (.30, .16) if mini else (.10, .05)      # kính lái ngả nhiều (xe nhỏ), gần đứng (xe buýt)
    zs = sorted({.30, step + .02, .68 if mini else .62, .80 if mini else .92, belt, top, top + .06, top + .30, H - .16, H - .05, H})
    lv = []
    for z in zs:
        low = min(max((z - belt) / (H - belt), 0), 1)
        if mini:
            f = yf - .10 - 1.10 * low ** 1.25 if z > belt else yf - .02 * (z - .7) ** 2 - (.10 * (z - .80) / .4 if z > .8 else 0)
        else:
            f = yf - .16 * low ** 1.6
        w = W - (.012 if z < .35 else 0) - (.10 if mini else .035) * max(0, (z - belt) / (H - belt)) ** 1.6
        rnd = {H - .05: (.16, .10), H: (.42, .30)}.get(z, (.0, .0))
        lv.append((z, f - rnd[0], yr + .05 * low + rnd[0], w - rnd[1] * .9, .26 if mini else .20, .13, .12 if mini else .09))
    v, f, t = slab(lv, ys)
    mid = lambda k: (ys[k] + ys[k + 1]) / 2
    within = lambda y, l: next((i for i, q in enumerate(l) if q[0] < y < q[1]), None)
    glass = top - .001

    def skin(z, s):
        if mini:
            return "do_buyt" if z < .67 else ("tim_than" if z < .79 else "son")
        if sun:
            return "son"
        return "bac_xe" if z < .61 else ("son" if z < belt - .01 else ("trang" if z > top + .05 else "nhua_bong"))
    m = []
    for i, s, k in t:
        z = zs[i] if i >= 0 else 0
        q = skin(z, s)
        if s == "D":
            q = "lot"
        elif s == "N":
            q = "trang" if not sun else "son"
        elif s in ("P", "T") and k < len(ys) - 1:
            y = mid(k)
            if s == "P" and within(y, B_["doors"]) is not None and step <= z < glass:
                q = "bo"
            elif s == "T" and within(y, [B_["drv"]]) is not None and step <= z < glass:
                q = "cua" + (":kinh" if z >= belt - .01 else ":" + q)
            elif belt - .01 <= z < glass:
                g = within(y, B_["left"] if s == "T" else B_["right"])
                q = "o%s%d:kinh" % (s, g) if g is not None else "nhua_bong"
            elif glass < z < top + .05 and not mini:
                q = "nhua_bong"
        elif s in ("F", "GP", "GT"):
            if belt - .01 <= z < top + (.05 if not mini else .29):
                q = "truoc:kinh" if (s == "F" or (s == "GP" and k >= 3) or (s == "GT" and k < 3)) else ("nhua_bong" if not mini else "son")
            elif not mini and (z >= .91 if not sun else z >= .61) and z < H - .06:
                q = "nhua_bong"
        elif s in ("B", "BT", "BP"):
            if belt - .01 <= z < glass:
                q = "sau:kinh" if s == "B" else ("nhua_bong" if not mini else "son")
        m.append(q)
    shell = tree(v, f)
    arch = [cylinder((0, s * ax, r + .005), r + .07, x0, x1) for s in (1, -1) for x0, x1 in ((W - .34, 1.6), (-1.6, -W + .34))]
    split(v, f, m, body, door, "cua", arch, inner="tran")
    wells(body, r, (ax, -ax), W)
    F, B = Vector((0, -1, 0)), Vector((0, 1, 0))
    hit = lambda x, z, w=F, y=9: shell.ray_cast(Vector((x, y, z)), w)[0]
    gaps = lambda s: B_["doors"] if s > 0 else [B_["drv"]]

    def strip(s, z0, z1, c, lift=.005, over=False):
        """Dải ngang dọc hông, tránh ô cửa khách."""
        ends = [(yr + .16, yf - (.40 if z1 < belt or not mini else 1.30))]
        holes = [] if over else [(d[0] - .03, d[1] + .03) for d in gaps(s)]
        if z0 < 2 * r + .09:                                 # chừa hốc bánh
            hw = math.sqrt((r + .085) ** 2 - max(0, z0 - r) ** 2) if z0 - r < r + .085 else 0
            holes += [(c_ - hw, c_ + hw) for c_ in (ax, -ax)]
        for h0, h1 in holes:
            ends = [q_ for e0, e1 in ends for q_ in ((e0, min(e1, h0)), (max(e0, h1), e1)) if q_[1] > q_[0]]
        for y0, y1 in ends:
            if y1 - y0 > .08:
                body.patch(shell, [(s * W, y0, z1), (s * W, y1, z1), (s * W, y1, z0), (s * W, y0, z0)], (-s, 0, 0), c, max(2, int((y1 - y0) / .25)), 1, lift)

    for s in (1, -1):
        R_ = (-s, 0, 0)
        # khe tấm hông, đèn cạnh màu cam, đèn báo rẽ
        for y in [yr + .55, -ax + .75, -ax - .72, ax - .75] + ([.0] if s < 0 else []):
            if within(y, gaps(s)) is None:
                body.patch(shell, [(s * W, y + .004, belt - .10), (s * W, y - .004, belt - .10), (s * W, y - .004, .36), (s * W, y + .004, .36)], R_, "lot", 1, 4, .004)
        for y in (-ax - 1.0, -ax + 1.0, ax - 1.0):
            if within(y, gaps(s)) is None:
                body.box((s * (W + .004), y, .50), (.014, .09, .03), "cam", .004)
        if mini:
            strip(s, .86, .885, "do_buyt", .006)
            strip(s, .80, .815, "trang", .007)
            strip(s, top + .035, top + .235, "trang", .006, True)
            label(body, shell, B_["strip"], s, -1.35 if s < 0 else -1.45, top + .135, .155, "do_buyt", .012)
            for i in range(7):                       # lưới gió khoang máy
                body.patch(shell, [(s * W, .20, .60 - i * .03), (s * W, -.55, .60 - i * .03), (s * W, -.55, .588 - i * .03), (s * W, .20, .588 - i * .03)], R_, "nhua", 5, 1, .006)
            label(body, shell, "XE BUÝT CÁT BÀ", s, -.75, 1.01, .15, "tim_than", .007)
        elif sun:
            strip(s, belt - .045, belt - .015, "trang", .006)
            strip(s, .36, .44, "nhua", .005)
            label(body, shell, "XE BUÝT ĐIỆN", s, -1.62, .87, .20, "trang", .007)
            label(body, shell, B_["strip"], s, .9, top + .175, .17, "trang", .007)
        else:
            strip(s, .885, .925, "trang", .006)
            strip(s, top + .07, top + .30, "xanh_bien", .006, True)
            label(body, shell, B_["strip"], s, -.55, top + .185, .165, "trang", .012)
            label(body, shell, "XE BUÝT CÁT BÀ", s, -1.62, 1.065, .17, "trang", .007)
            body.lathe([(0, .17), (.010, .17), (.010, .001)], (s * (W + (.004 if s > 0 else -.004)) - (0 if s > 0 else .010), 2.72 if s < 0 else 2.72, .78), "trang", n=26)
            tx = Part().text("14", (0, 0, 0), .20, "son", Matrix(), 0.0)
            body.raw([(s * (W + .018), 2.72 + a_[0] * s, .78 + a_[1]) for a_ in tx.v], tx.f, "son")
        # đèn pha, đèn sương mù, đèn hậu
        q = lambda l: [(s * x, y, z) for x, y, z in l]
        vw = (-s * .6, -1, 0)
        z0 = .72 if mini else .66
        body.patch(shell, q([(W - .52, yf, z0 + .11), (W - .02, yf - .45, z0 + .16), (W - .02, yf - .45, z0 - .10), (W - .46, yf, z0 - .12)]), vw, "nhua_bong", 10, 6, .006)
        for i, c in enumerate(("den_truoc", "den_truoc", "cam")):
            x0, x1 = W - .46 + i * .145, W - .335 + i * .145
            y0, y1 = yf - .02 - i * .10, yf - .05 - i * .13
            body.patch(shell, q([(x0, y0, z0 + .085 + i * .012), (x1, y1, z0 + .095 + i * .012), (x1, y1, z0 - .075), (x0, y0, z0 - .085)]), vw, c, 4, 4, .014, .008)
        body.patch(shell, q([(W - .46, yf, .475), (W - .24, yf, .475), (W - .24, yf, .40), (W - .46, yf, .40)]), (-s * .3, -1, 0), "den_truoc", 4, 2, .012)
        body.patch(shell, q([(W - .26, yr, belt - .10), (W - .03, yr + .10, belt - .10), (W - .03, yr + .10, .52), (W - .26, yr, .52)]), (-s * .3, 1, 0), "nhua_bong", 5, 8, .006)
        for j, (c, h) in enumerate((("den_sau", .085), ("den_sau", .085), ("cam", .06), ("trang", .05))):
            z = belt - .19 - j * .125
            body.patch(shell, q([(W - .235, yr, z + h / 2), (W - .06, yr + .08, z + h / 2), (W - .06, yr + .08, z - h / 2), (W - .235, yr, z - h / 2)]), (-s * .3, 1, 0), c, 4, 2, .014, .008)
        fy = hit(W - .25, top - .02)
        big_mirror(body, s, (W - .18, fy.y - .05, top - .02 if not mini else 1.32), (W + (.17 if not mini else .13), fy.y + (.26 if not mini else .42), top - .18 if not mini else 1.66), .40 if not mini else .30, .21 if not mini else .17)
    # mũi xe
    lw = hit(0, .45)
    body.patch(shell, [(-W + .30, yf, .56), (W - .30, yf, .56), (W - .34, yf, .36), (-W + .34, yf, .36)], F, "nhua" if not mini else "do_buyt", 16, 3, .006)
    body.box((0, hit(0, .47).y + .014, .47), (.47, .012, .125), "bien_vang", .004)
    body.text("15B - 0%s" % {"xe_buyt_hong": "14.26", "xe_buyt_kem": "03.09", "xe_buyt_xanh": "20.25"}[kind], (0, hit(0, .47).y + .022, .47), .085, "chu", Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X"), .001)
    body.box((0, yr - .012, .62), (.36, .012, .17), "bien_vang", .004)
    if mini:
        body.patch(shell, [(-.48, yf, .82), (.48, yf, .82), (.42, yf, .66), (-.42, yf, .66)], F, "nhua", 12, 4, .006)
        for i in range(3):
            body.patch(shell, [(-.45, yf, .80 - i * .045), (.45, yf, .80 - i * .045), (.45, yf, .785 - i * .045), (-.45, yf, .785 - i * .045)], F, "bac", 12, 1, .012)
    if sun:                                                  # viền xanh dương quanh mặt đen
        for s in (1, -1):
            rows = [(s * (W - .10), .74), (s * (W - .06), 1.2), (s * (W - .07), 1.9), (s * (W - .13), 2.70)]
            pts = [tuple(hit(x, z) + Vector((0, .008, 0))) for x, z in rows]
            body.tube(pts, .012, "xanh_bien", 6)
        body.tube([tuple(hit(x, .80) + Vector((0, .010, 0))) for x in (-.95, -.5, 0, .5, .95)], .012, "xanh_bien", 6)
    # bảng điện tử trước, sau
    zb = top + (.185 if not mini else .40)
    hb = .24 if not mini else .17
    if not mini:
        body.patch(shell, [(-.92, yf, zb + hb / 2), (.92, yf, zb + hb / 2), (.92, yf, zb - hb / 2), (-.92, yf, zb - hb / 2)], F, "nhua_bong", 16, 3, .008)
    zb = zb if not mini else 2.30
    tx = Part().text(B_["board"], (0, 0, 0), .165 if not mini else .110, "cam", Matrix(), 0.0)
    if mini:                                                # bảng đặt sau kính lái
        y = hit(0, 2.12).y - .10
        body.box((0, y, 2.02), (1.30, .03, .16), "nhua_bong", .01)
        body.raw([(-a_[0], y + .018, 2.02 + a_[1]) for a_ in tx.v], tx.f, "cam")
    else:
        wx = max(abs(a_[0]) for a_ in tx.v)
        k = min(1, .86 / wx)
        body.raw([tuple(hit(-a_[0] * k, zb + a_[1] * k) + Vector((0, .016, 0))) for a_ in tx.v], tx.f, "cam")
    if B_["num"]:
        body.box((0, yr - .010, top + .16), (.46, .014, .24), "nhua_bong", .01)
        tx = Part().text(B_["num"], (0, 0, 0), .19, "cam", Matrix(), 0.0)
        body.raw([(a_[0], yr - .020, top + .16 + a_[1]) for a_ in tx.v], tx.f, "cam")
        body.lathe([(0, .13), (.012, .13), (.012, .001)], (0, hit(0, .76).y - .002, .76), "trang", n=26, axis="Y")
        tx = Part().text(B_["num"], (0, 0, 0), .16, "son", Matrix(), 0.0)
        body.raw([(-a_[0], hit(0, .76).y + .016, .76 + a_[1]) for a_ in tx.v], tx.f, "son")
    for x0, x1 in ((W * .60, .06), (-.05, -W * .60)):       # gạt nước
        p0, p1 = hit(x0, belt + .02), hit(x1, belt + .10)
        body.tube([tuple(p0 + Vector((0, .02, 0))), tuple(p1 + Vector((0, .035, 0)))], .010, "nhua", 6)
        p0, p1 = hit(x1, belt + .04), hit(x1, belt + .74)
        body.tube([tuple(p0 + Vector((0, .024, 0))), tuple(p1 + Vector((0, .024, 0)))], .009, "nhua", 6)
    body.box((0, yr + .03, .44), (2 * W - .16, .14, .14), "nhua" if not mini else "do_buyt", .03)
    body.patch(shell, [(-W * .62, yr, belt - .16), (W * .62, yr, belt - .16), (W * .62, yr, .78), (-W * .62, yr, .78)], B, "nhua", 10, 3, .005)
    for i in range(5):
        z = belt - .20 - i * .055
        if z > .80:
            body.patch(shell, [(-W * .58, yr, z), (W * .58, yr, z), (W * .58, yr, z - .014), (-W * .58, yr, z - .014)], B, "nhua_xam", 8, 1, .010)
    # nóc: cục lạnh, hộp pin xe điện
    if not mini:
        for y, ln, w in ([(-.6, 2.3, 1.62)] if not sun else [(1.6, 2.4, 1.7), (-1.7, 2.9, 1.7)]):
            c = "trang" if not sun else "bac_xe"
            body.box((0, y, H + .08), (w, ln, .20), c, .06, 3, taper=(.90, .94))
            for x in (-.40, .40):
                for dy in (-.6, .6):
                    body.lathe([(.0, .26), (.012, .26), (.012, .23), (.002, .03), (.02, .02), (.02, .001)], (x, y + dy, H + .178), "nhua", n=20, axis="Z")
    else:
        body.box((0, -.3, H + .03), (1.0, .60, .10), "trang", .04, 3, taper=(.88, .85))
    # khung cửa, bậc lên, sàn: trước cửa đầu tiên sàn hạ thấp thành bậc
    zs_ = .40
    xin = W - .05
    first = B_["doors"][0]
    for d0, d1 in B_["doors"]:
        for y in (d0 - .02, d1 + .02):
            body.box((W - .055, y, (step + top) / 2), (.07, .05, top - step), "nhua", .010)
        body.box((W - .055, (d0 + d1) / 2, top + .01), (.07, d1 - d0 + .08, .06), "nhua", .010)
        body.box((W - .20, (d0 + d1) / 2, zs_ - .03), (.40, d1 - d0, .05), "bac_xe", .006)
        body.box((W - .405, (d0 + d1) / 2, (zs_ + zf) / 2 - .01), (.02, d1 - d0, zf - zs_), "tay_vin", .004)
        for y in (d0 + .01, d1 - .01):
            body.box((W - .20, y, (zs_ + zf) / 2 - .01), (.40, .02, zf - zs_), "noi_that", .004)
    y1 = yf - .42
    cuts = sorted(B_["doors"])
    edge = [yr + .06] + [e for d in cuts for e in d] + [y1]
    for a0, a1 in zip(edge[::2], edge[1::2]):
        body.box((0, (a0 + a1) / 2, zf - .025), (2 * xin, a1 - a0, .05), "nhua_xam", .003)
    for d0, d1 in cuts:
        body.box(((-xin + W - .40) / 2, (d0 + d1) / 2, zf - .025), (W - .40 + xin, d1 - d0, .05), "nhua_xam", .003)
    for i in range(3):
        body.box((.10 + (i - 1) * .16, (yr + y1) / 2, zf + .002), (.012, y1 - yr - 1.2, .004), "nhua", .001, 1)
    roof = H - .13 if not mini else H - .10
    body.box((0, (yr + .1 + yf - (1.55 if mini else .55)) / 2, roof), (2 * W - .24, yf - (1.55 if mini else .55) - yr - .1, .03), "tran", .01)
    for s in (1, -1):
        body.box((s * .34, (yr + y1) / 2 - .4, roof - .022), (.10, y1 - yr - 2.0, .016), "trang", .004)      # máng đèn
    # khoang lái
    sx, sy = B_["seat"]
    yd = hit(0, belt).y - .30
    body.loft([(0, yd + .16, belt - .02, W - .14, .08), (0, yd - .02, belt + .02, W - .12, .11), (0, yd - .18, belt - .02, W - .13, .12), (0, yd - .28, belt - .12, W - .16, .09)], "noi_that", 14, 1, .5)
    body.box((0, yd + .02, (zf + belt) / 2 - .06), (2 * W - .30, .28, belt - zf - .06), "noi_that", .05)
    body.box((sx, yd - .20, belt + .10), (.44, .12, .13), "nhua", .03, 2, (.3, 0, 0))
    body.box((sx, yd - .255, belt + .11), (.34, .012, .09), "man_hinh", .004, 1, (.3, 0, 0))
    body.box((.02, yd - .20, belt + .04), (.24, .05, .15), "man_hinh", .01, 2, (.25, 0, 0))
    zs_d = zf + (.33 if not mini else .24)
    seat(body, sx, sy, zs_d, "da_den", .48)
    body.box((sx, sy, (zf + zs_d) / 2), (.38, .40, zs_d - zf), "nhua", .03)
    body.tube([(-.20, sy - .42, zf), (-.20, sy - .42, zf + 1.05), (-W + .10, sy - .42, zf + 1.05)], .016, "tay_vin", 8, 1)
    body.box(((-.20 - W + .08) / 2, sy - .44, zf + .55), (W - .34, .015, .88), "nhua_xam", .004)
    body.box((.02, sy + .10, zf + .48), (.20, .22, .26), "xanh_bien", .02, 2)                             # hộp vé
    body.tube([(.02, sy + .10, zf), (.02, sy + .10, zf + .36)], .025, "tay_vin", 8)
    # ghế khách
    seats = []
    h = .44

    def place(x, y, z=zf):
        c = B_["col"]
        if mini or sun:
            body.box((x, y, z + h - .06), (.40, .43, .12), c, .04, 2)
            body.box((x, y - .245, z + h + .30), (.39, .10, .66), c, .04, 2, (.20, 0, 0))
            if mini:
                body.box((x, y - .335, z + h + .60), (.30, .05, .16), "trang", .02, 1, (.20, 0, 0))
        else:                                                # ghế nhựa xe buýt
            body.box((x, y, z + h - .035), (.41, .42, .05), c, .02, 2, (.05, 0, 0))
            body.box((x, y - .23, z + h + .24), (.40, .045, .52), c, .02, 2, (.17, 0, 0))
            body.box((x, y + .01, z + h - .005), (.33, .34, .02), "da_den", .008, 1)
        seats.append([round(x, 3), round(z + h, 3), round(-y, 3)])

    x0, x1, x2 = B_["cols"]
    for y in B_["pairs"]:
        up = .16 if abs(abs(y) - ax) < .62 and not mini else 0
        for x in (x0, x1):
            place(x, y, zf + up)
        body.box((x0 / 2 + x1 / 2, y, zf + up / 2 + .17), (.62, .06, .32 + up), "nhua", .012, 1)
        if up:
            body.box((x0 / 2 + x1 / 2 - .02, y + .02, zf + up / 2), (abs(x0 - x1) + .46, .80, up), "nhua_xam", .01)
        body.tube([(x1 + .19, y - .30, zf + .50 + up), (x1 + .19, y - .34, zf + 1.02 + up), (x1 - .02, y - .34, zf + 1.02 + up)], .013, "tay_vin", 7, 1)
    for y in B_["ones"]:
        up = .16 if abs(abs(y) - ax) < .62 and not mini else 0
        place(x2, y, zf + up)
        body.box((x2, y, zf + up / 2 + .17), (.24, .06, .32 + up), "nhua", .012, 1)
        if up:
            body.box((x2 + .02, y + .02, zf + up / 2), (.46, .80, up), "nhua_xam", .01)
    n = 5
    for i in range(n):
        place((i - 2) * (W - .20) / 2.25, B_["back"], zf + (.16 if not mini else 0))
    body.box((0, B_["back"], zf + .20), (2 * W - .30, .50, .36), "noi_that", .02, 1)
    # tay vịn đứng, xà ngang, quai nắm
    if not mini:
        for x, y in [(x1 + .24, y) for y in B_["pairs"][::2]] + [(x2 - .30, d) for q_ in cuts for d in (q_[0] - .12, q_[1] + .10) if d < sy + .4]:
            body.tube([(x, y, zf), (x, y, roof)], .017, "tay_vin", 8)
        for s in (x1 + .24, x2 - .34):
            ya, yb = yr + 1.3, sy - .5
            body.tube([(s, ya, roof - .24), (s, yb, roof - .24)], .015, "tay_vin", 8)
            for i in range(int((yb - ya) / .55)):
                y = ya + .3 + i * .55
                body.tube([(s, y, roof - .24), (s, y, roof - .42)], .008, "nhua", 5)
                k = 10
                body.tube([(s, y + .055 * math.sin(2 * math.pi * j / k), roof - .475 - .055 * math.cos(2 * math.pi * j / k)) for j in range(k + 1)], .009, "nhua_xam", 5, 0)
    else:                                                    # rèm cửa sổ, tay vịn trần
        body.tube([(.22, yr + .9, roof - .10), (.22, sy - .6, roof - .10)], .014, "tay_vin", 8)
        for s, l in ((1, B_["right"][1:]), (-1, B_["left"])):
            for w0, w1 in l:
                for y in (w0 + .07, w1 - .07):
                    n_ = 9
                    rows = [[(s * (W - .085 - .07 * max(0, (z - 1.2) / 1.4) + .014 * (j % 2)), y + (j / (n_ - 1) - .5) * wd, z) for j in range(n_)] for z, wd in ((top - .02, .24), (1.62, .10), (belt - .04, .20))]
                    body.sheet(rows, "rem", 0, .004)
    # cánh cửa lái
    d0, d1 = B_["drv"]
    door.box((-W - .012, d0 + .14, belt - .10), (.02, .16, .035), "nhua", .008)
    hinge = (-W, d1, 0)
    door.v = [tuple(Vector(p) - Vector(hinge)) for p in door.v]
    objs = [(body.build("than"), (0, 0, 0)), (door.build("cua"), hinge)]
    # cửa khách: mỗi cửa hai cánh, gốc xoay ở trụ cửa, mở gập vào trong
    for i, (d0, d1) in enumerate(B_["doors"]):
        half = (d1 - d0) / 2 - .012
        for nm, at, s in (("truoc", d1, -1), ("sau", d0, 1)):
            p = Part()
            zc, hh = (step + top) / 2, top - step - .05
            c = "nhua" if not mini else "son"
            for y, w in ((.035, .07), (half - .03, .06)):
                p.box((0, s * y, zc), (.035, w, hh), c, .008)
            for z, w in ((step + .10, .16), (top - .06, .07)):
                p.box((0, s * half / 2, z), (.035, half, w), c, .008)
            if mini:
                p.box((0, s * half / 2, (step + belt) / 2), (.030, half - .04, belt - step), "son", .004)
            za = belt if mini else step + .18
            p.box((0, s * half / 2, (za + top - .09) / 2), (.010, half - .11, top - .09 - za), "kinh", 0)
            p.tube([(-.05, s * (half - .09), .80 + .1), (-.05, s * (half - .09), 1.55)], .014, "tay_vin", 7)
            objs.append((p.build("canh_%d_%s" % (i, nm)), (W - .045, at, 0)))
    wb, ww = (.24, .40) if not mini else (.20, .34)
    for s, a_ in ((1, "truoc_"), (-1, "sau_")):
        for g, b_ in ((-1, "t"), (1, "p")):
            w_ = wb if s > 0 else ww
            objs.append((car_wheel("banh_" + a_ + b_, r, w_, "tai", g), (g * (W - w_ / 2 - .02), s * ax, r)))
    hub = (sx, sy + .54 if not mini else sy + .44, zs_d + .56 if not mini else zs_d + .44)
    objs.append((steering("volang", .22 if not mini else .19), hub))
    finish(objs, [], OUT + "/%s.glb" % kind)
    info = {}
    path = OUT + "/xe_buyt.json"
    if os.path.exists(path):
        info = json.load(open(path))
    info[kind] = {"floor": zf, "step": zs_, "roof": roof, "doors": [[round(-(d0 + d1) / 2, 3), round(d1 - d0, 3)] for d0, d1 in B_["doors"]], "door_x": W, "aisle": round((x1 + .22 + x2 - .24) / 2, 3), "seats": seats, "driver": [sx, round(zs_d, 3), -sy], "hub": [round(hub[0], 3), round(hub[2], 3), round(-hub[1], 3)]}
    json.dump(info, open(path, "w"), ensure_ascii=False, separators=(",", ":"))


save_palette(OUT + "/bang_mau.json")
for key, make in {"oto_gam_cao": lambda: car("suv"), "oto_bon_cua": lambda: car("sedan"), "xe_dien": shuttle, "xe_tay_ga": scooter, "xe_so": underbone,
                  "oto_nho": lambda: car("nho"), "oto_taxi": lambda: car("taxi"), "oto_ban_tai": lambda: car("ban_tai"), "xe_16_cho": lambda: car("van"), "xe_khach": coach, "xe_tai": truck,
                  "xe_con_tay": clutch, "xe_cao_cao": dirt, "xe_ga_co": classic, "xe_ga_lon": maxi, "xe_dap": city_bike, "xe_dap_dia_hinh": mountain_bike, "xe_buyt_hong": lambda: bus("xe_buyt_hong"), "xe_buyt_kem": lambda: bus("xe_buyt_kem"), "xe_buyt_xanh": lambda: bus("xe_buyt_xanh")}.items():
    if ONLY == "" or key in ONLY.split(","):
        make()
