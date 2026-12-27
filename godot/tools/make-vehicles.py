#!/usr/bin/env python3
"""Dựng xe cho game (thư mục vehicles/): ô tô gầm cao, ô tô bốn cửa, xe điện chở khách 14 chỗ, xe tay ga, xe số.

Chạy: python3 tools/make-vehicles.py --out=vehicles [--only=xe_dien]   (cần `pip install bpy pillow numpy`, khoảng 1 phút)
Mọi hình khối tự dựng ở đây, không lấy mẫu của ai. Kích thước, màu và chữ xem vehicles/NGUON.md. Trục, vật liệu: tools/vehicle_kit.py.
Vật thể trong mỗi tệp: than (thân), banh_* (bánh), cua (cửa lái), volang / co_lai (vô lăng, cổ lái), chan_chong. Gốc xe nằm giữa hai trục, trên mặt đường."""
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


def car(kind):
    C = CARS[kind]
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
            elif h == 5 and c1 <= i < rf - (1 if C["trunk"] else 0) and kind == "suv":
                q = "kinh_h" + sd
            elif h == 5 and (i == b0 or i == c0 or cw <= i < a):
                q = "tru"
            elif h == 7 and cw <= i < hd:
                q = "kinh_t"
            elif h == 7 and rf <= i < dk:
                q = "kinh_sau"
            elif h >= 6 and 1 <= i < cw:
                q = "capo"
            elif kind == "suv" and i >= rf and h >= 4 and i < n - 2:
                q = "cop"
            elif kind == "sedan" and i >= dk and h >= 6 and i < n - 2:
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
        gv, gf, gm = evaluate(gv, gf, col, solid=.022, solid_mat="noi_that")
        gv, gf, gm = cut(gv, gf, gm, arch)
        (door if g == "cua_ct" else body).raw(gv, gf, gm)
    for g in sorted(set(m)):
        if g.startswith("kinh"):
            gv, gf, gm = pick(v, f, m, {g})
            V, F, M = frame(gv, gf, .032 if g in ("kinh_t", "kinh_sau") else .022)
            P = door if g == "kinh_ct" else body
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
                    t = -.30 + (math.pi + .60) * k / 24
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
        body.patch(shell, q([(.56, front_y, .43), (.74, front_y - .1, .46), (.74, front_y - .1, .34), (.60, front_y, .33)]), (-s * .3, -1, 0), "nhua", 6, 4, .004)
        body.patch(shell, q([(.60, front_y, .415), (.70, front_y - .1, .43), (.70, front_y - .1, .385), (.62, front_y, .375)]), (-s * .3, -1, 0), "den_truoc", 5, 2, .010)
        # đèn hậu
        zt = st[-3][3]
        if kind == "suv":
            Q = [(.34, rear_y, zt - .07), (.86, rear_y + .22, zt - .02), (.86, rear_y + .22, zt - .20), (.36, rear_y, zt - .19)]
        else:
            Q = [(.38, rear_y, zt - .10), (.82, rear_y + .22, zt - .055), (.82, rear_y + .22, zt - .18), (.42, rear_y, zt - .20)]
        body.patch(shell, q(Q), (-s * .6, 1, -.05), "nhua", 14, 5, .004)
        Q = [Vector(p) for p in Q]
        c = sum(Q, Vector()) / 4
        body.patch(shell, q([tuple(c + (p - c) * .90) for p in Q]), (-s * .6, 1, -.05), "den_sau", 14, 4, .010, .006)
        body.patch(shell, q([(.58, rear_y, .40), (.74, rear_y + .1, .41), (.74, rear_y + .1, .365), (.59, rear_y, .355)]), (-s * .3, 1, 0), "den_sau", 5, 2, .006)
    body.patch(shell, [(-.27, front_y, zb - .12), (.27, front_y, zb - .12), (.27, front_y, zb - .20), (-.27, front_y, zb - .20)], F, "nhua", 14, 3, .004)
    body.patch(shell, [(-.27, front_y, zb - .135), (.27, front_y, zb - .135), (.27, front_y, zb - .145), (-.27, front_y, zb - .145)], F, "crom", 14, 1, .010)
    body.patch(shell, [(-.50, front_y, .50), (.50, front_y, .50), (.44, front_y, .33), (-.44, front_y, .33)], F, "nhua", 18, 5, .004)
    for i in range(4):
        z = .475 - i * .038
        body.patch(shell, [(-.46, front_y, z), (.46, front_y, z), (.46, front_y, z - .010), (-.46, front_y, z - .010)], F, "nhua_xam", 16, 1, .010)
    hz = shell.ray_cast(Vector((0, 4, .42)), F)[0].y
    body.box((0, hz + .018, .42), (.52, .012, .112), "bien_so", .004)
    B = Vector((0, 1, 0))
    body.patch(shell, [(-.62, rear_y, .47), (.62, rear_y, .47), (.60, rear_y, .33), (-.60, rear_y, .33)], B, "nhua", 20, 4, .004)
    pz = .76 if kind == "suv" else .62
    hz = shell.ray_cast(Vector((0, -4, pz)), B)[0].y
    body.patch(shell, [(-.30, rear_y, pz + .09), (.30, rear_y, pz + .09), (.30, rear_y, pz - .09), (-.30, rear_y, pz - .09)], B, "nhua", 12, 4, .004)
    body.box((0, hz - .016, pz), (.33, .012, .165), "bien_so", .004)
    if kind == "suv":
        body.patch(shell, [(-.36, rear_y, zt - .115), (.36, rear_y, zt - .115), (.36, rear_y, zt - .150), (-.36, rear_y, zt - .150)], B, "den_sau", 16, 2, .010, .004)
        tz = lambda x, y: shell.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))[0].z
        body.sheet([[(x, y, (tz(x * .95, -1.58) if y < -1.6 else tz(x, y)) + d) for x in (-.52, -.40, -.2, 0, .2, .40, .52)] for y, d in ((-1.50, .002), (-1.60, .008), (-1.74, .002), (-1.86, -.022))], "son", 1, .016, "son")
        body.box((0, -1.868, tz(0, -1.58) - .032), (.30, .012, .012), "den_sau", .003)
    # tay nắm cửa, gương, gạt nước, ăng ten
    for s in (1, -1):
        for y, P in ((st[b0][0] + .16, door if s < 0 else body), (st[c0][0] + .20, body)):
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
    zf = st[8][1] + .05
    body.box((0, -.25, zf), (1.62, 2.35, .03), "tham", .004)
    body.box((0, ws[0] - .02, zf + .27), (1.60, .03, .55), "noi_that", .004)
    zd = ws[3]
    body.loft([(0, ws[0] + .02, zd - .06, .76, .06), (0, ws[0] - .16, zd - .05, .79, .09), (0, ws[0] - .34, zd - .09, .79, .10), (0, ws[0] - .40, zd - .15, .78, .06)], "noi_that", 14, 1, .5)
    body.box((-.37, ws[0] - .33, zd + .015), (.30, .10, .07), "nhua", .02)
    body.box((-.37, ws[0] - .386, zd + .02), (.25, .008, .05), "man_hinh", .003)
    body.box((0, ws[0] - .41, zd - .02), (.26, .018, .16), "man_hinh", .01, 2, (-.12, 0, 0))
    for x in (-.70, .70, -.12, .12):
        body.box((x, ws[0] - .425, zd - .10), (.12, .01, .05), "nhua_xam", .003)
    body.box((0, .10, zf + .15), (.22, 1.0, .28), "noi_that", .03)
    body.tube([(0, .28, zf + .28), (0, .25, zf + .40)], .014, "crom", 8)
    body.lathe([(-.03, .001), (-.02, .026), (.02, .026), (.03, .001)], (0, .25, zf + .41), "da_den", n=14, axis="Z")
    for x in (-.37, .37):
        seat(body, x, sy0, zf + .27)
    body.box((0, sy1 + .02, zf + .28), (1.34, .50, .17), "da_xam", .05, 3)
    body.box((0, sy1 - .28, zf + .62), (1.34, .15, .62), "da_xam", .05, 3, (.30, 0, 0))
    for x in (-.42, 0, .42):
        body.box((x, sy1 - .40, zf + .98), (.25, .09, .15), "da_xam", .04, 2, (.30, 0, 0))
    door.box((-W + .075, st[a][0] - .48, st[8][3] - .22), (.06, .50, .05), "nhua", .015)
    door.box((-W + (.105 if kind == "suv" else .15), st[a][0] - .46, st[8][1] + .22), (.05, .60, .14), "nhua", .02)
    h = shell.ray_cast(Vector((0, st[hd][0] - .05, 1.0)), Vector((0, 0, 1)))[0]
    body.box((0, h.y, h.z - .10), (.22, .025, .065), "nhua", .012)
    hinge = (-W, st[a][0], 0)
    door.v = [tuple(Vector(p) - Vector(hinge)) for p in door.v]
    objs = [(body.build("than"), (0, 0, 0)), (door.build("cua"), hinge)]
    for s, sx in ((1, "t"), (1, "p"), (-1, "t"), (-1, "p")):
        g = -1 if sx == "t" else 1
        objs.append((car_wheel("banh_%s%s" % ("truoc_" if s > 0 else "sau_", sx), r, C["w"], C["rim"], g), (g * (W - C["w"] / 2 - .012), s * ax, r)))
    objs.append((steering("volang"), (-.37, sy0 + .44, zf + .68)))
    finish(objs, [], OUT + "/" + ("oto_gam_cao" if kind == "suv" else "oto_bon_cua") + ".glb")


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


save_palette(OUT + "/bang_mau.json")
for key, make in {"oto_gam_cao": lambda: car("suv"), "oto_bon_cua": lambda: car("sedan"), "xe_dien": shuttle, "xe_tay_ga": scooter, "xe_so": underbone}.items():
    if ONLY in ("", key):
        make()
