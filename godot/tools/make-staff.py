"""Dựng bác sĩ, điều dưỡng, công an, cảnh sát giao thông -> THÊM vào data/crowd.json, crowd.u8 và characters/crowd_*.webp.

Chạy SAU make-crowd.py (chạy lại được nhiều lần), cùng nguồn CC0 và cách cài (xem characters/NGUON.md):
    python3 make-staff.py --assets=<dir> --anims=<file.gltf> --out=<thư mục godot> [--only=tên]
Áo sơ mi có cổ của gói CC0 cắt tay, nhuộm màu; vạt áo blouse, mũ kêpi, mũ điều dưỡng, thắt lưng, cầu vai, ve áo, ống nghe, gậy tự dựng ở dưới.
Đồng phục theo Thông tư 45/2015/TT-BYT và ảnh chụp công an xã, CSGT Hải Phòng; phù hiệu giản lược, không chép số hiệu, tên người.
"""
import importlib.util, json, math, os
_s = importlib.util.spec_from_file_location("make_crowd", os.path.join(os.path.dirname(os.path.abspath(__file__)), "make-crowd.py"))
mc = importlib.util.module_from_spec(_s)
_s.loader.exec_module(mc)
import bpy, bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from PIL import Image, ImageFilter

S, OUT = mc.S, mc.OUT
SHIRT = {1: "male_casualsuit03", 0: "female_elegantsuit01"}
GREEN, TAN, WHITE = (84, 120, 44), (196, 160, 108), (236, 239, 240)
# sleeve: chỗ cắt tay áo, tính từ vai (0) tới khuỷu (1), None = tay dài. coat: vạt áo dài tới đâu, từ háng (0) tới gối (1).
CAST = {
    "ca_nam": dict(g=1, age=.55, w=.5, h=.6, skin="young_asian_male", hair="short02", shoes="shoes01", top=GREEN, bottom=(78, 112, 41), sleeve=.86, kepi=GREEN, belt=1),
    "ca_nu": dict(g=0, age=.5, w=.44, h=.64, skin="young_asian_female", hair="ponytail01", shoes="shoes03", top=GREEN, bottom=(78, 112, 41), sleeve=.80, coat=.03, kepi=GREEN),
    "csgt": dict(g=1, age=.6, w=.54, h=.62, skin="young_asian_male", hair="short02", shoes="shoes01", top=TAN, bottom=(188, 152, 101), sleeve=.86, kepi=TAN, belt=1, baton=1),
    "bs_nam": dict(g=1, age=.74, w=.54, h=.54, skin="middleage_asian_male", hair="short02", shoes="shoes01", top=WHITE, bottom=(52, 57, 70), sleeve=None, coat=.93, scope=1),
    "bs_nu": dict(g=0, age=.6, w=.45, h=.62, skin="young_asian_female", hair="braid01", shoes="shoes03", top=WHITE, bottom=(46, 48, 56), sleeve=None, coat=.9, scope=1),
    "dieu_duong": dict(g=0, age=.52, w=.46, h=.6, skin="young_asian_female", hair="ponytail01", shoes="shoes05", top=WHITE, bottom=(232, 235, 236), sleeve=.72, coat=.16, trim=1, cap=1),
}
for _c in CAST.values():
    _c["suit"] = "dong_phuc"
COLOURS = dict(red=(186, 28, 30), gold=(222, 176, 62), black=(26, 26, 29), belt=(66, 42, 28), blue=(38, 98, 178), white=(238, 240, 240), steel=(150, 156, 162),
               cloth=None, board=(52, 82, 34), card=(120, 170, 214))
UV = {n: ((530 + i * 48) / 1024, 1 - 970 / 1024) for i, n in enumerate(COLOURS)}
mc.LODS = [dict(da=2700, ao=3400, toc=900, giay=500, may=120, mat=172), dict(da=620, ao=800, toc=260, giay=130, mat=60), dict(da=130, ao=230, toc=50, giay=36)]
now = {}


class Kit:
    """HumanService của MPFB, thêm: bộ đồng phục = áo sơ mi + (nữ) quần lấy từ bộ khác."""
    def __getattr__(self, n):
        return getattr(HS0, n)

    def create_human(self, **k):
        now["body"] = HS0.create_human(**k)
        return now["body"]

    def add_mhclo_asset(self, path, body, **k):
        if "dong_phuc" not in path:
            o = HS0.add_mhclo_asset(path, body, **k)
            if "/hair/" in path:
                now["hair"] = o
            return o
        f = lambda n: HS0.add_mhclo_asset(S + "clothes/%s/%s.mhclo" % (n, n), body, **k)
        now["top"] = f(SHIRT[now["c"]["g"]])
        now["pants"] = f("female_casualsuit01") if not now["c"]["g"] else None
        for m in [m for m in body.modifiers if m.type == "MASK" and "elete" in m.name + m.vertex_group]:
            body.modifiers.remove(m)  # áo gốc giấu cả cẳng tay; mc.build tự bỏ phần da nằm dưới vải
        return now["top"]


HS0 = mc.HS
mc.HS = Kit()
bake0, build0 = mc.bake_mesh, mc.build


def rig():
    return next(o for o in bpy.data.objects if o.type == "ARMATURE")


def joint(b):
    r = rig()
    return r.matrix_world @ r.data.bones[b].head_local


def uv_of(o):
    return o.data.uv_layers.active.data


def drop_faces(o, test):
    """Bỏ các mặt mà tâm UV thỏa test(u, v từ trên xuống)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    l = bm.loops.layers.uv.active
    bad = [f for f in bm.faces if test(sum(x[l].uv[0] for x in f.loops) / len(f.loops), 1 - sum(x[l].uv[1] for x in f.loops) / len(f.loops))]
    bmesh.ops.delete(bm, geom=bad, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def drop_skirt(o):
    """Bỏ mảng vải rời thấp nhất (chân váy)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    left, parts = set(bm.verts), []
    while left:
        todo, got = [left.pop()], []
        while todo:
            v = todo.pop()
            got.append(v)
            for e in v.link_edges:
                w = e.other_vert(v)
                if w in left:
                    left.discard(w)
                    todo.append(w)
        parts.append(got)
    bmesh.ops.delete(bm, geom=min(parts, key=lambda q: min(v.co.z for v in q)), context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def cut_sleeve(o, side, at):
    a, b = joint("upperarm_" + side), joint("lowerarm_" + side)
    axis = (b - a).normalized()
    p = a.lerp(b, at)
    far = joint("hand_" + side) + axis * 0.1
    arm = lambda f: (f.calc_center_median() - a).dot(axis) > 0.03 and (f.calc_center_median() - a).cross((far - a).normalized()).length < 0.13 and f.calc_center_median().z > far.z - 0.05
    bm = bmesh.new()
    bm.from_mesh(o.data)
    def slice_(q, outer):
        fs = [f for f in bm.faces if arm(f)]
        g = list({v for f in fs for v in f.verts}) + list({e for f in fs for e in f.edges}) + fs
        bmesh.ops.bisect_plane(bm, geom=g, plane_co=q, plane_no=axis, clear_outer=outer)
    slice_(p, True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(o.data)
    bm.free()


def torso_tree(o):
    """Cây tia của phần thân áo quần, bỏ hai tay áo."""
    arms = {g.index for g in o.vertex_groups if "arm" in g.name or "hand" in g.name}
    bad = {v.index for v in o.data.vertices if sum(g.weight for g in v.groups if g.group in arms) > 0.4}
    return BVHTree.FromPolygons([v.co for v in o.data.vertices], [p.vertices for p in o.data.polygons if not any(i in bad for i in p.vertices)])


def ring(tree, z, n, grow, cy, floor=0.05):
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        d = Vector((math.sin(a), -math.cos(a), 0))
        h = tree.ray_cast(Vector((0, cy, z)) + d, -d)[0]
        r = max(floor, (h - Vector((0, cy, z))).dot(d)) if h else None
        out.append(r)
    good = [r for r in out if r]
    out = [r if r else (sum(good) / len(good) if good else floor) for r in out]
    out = [max(out[i], (out[i - 1] + out[(i + 1) % n]) / 2) + grow for i in range(n)]
    return out


def coat(o, c):
    """Vạt áo blouse: ống vải từ eo xuống, xẻ giữa phía trước, uốn theo hai đùi."""
    tree = torso_tree(o)
    hip, knee = joint("thigh_l"), joint("calf_l")
    cy = hip.y
    z0, z1 = joint("spine_01").z + 0.02, hip.z + (knee.z - hip.z) * c["coat"]
    n, m = 30, max(4, int((z0 - z1) / 0.05))
    r = None
    V, F, W, T = [], [], [], []
    trim_at = m
    for j in range(m + 1):
        t = j / m
        z = z0 + (z1 - z0) * t
        q = ring(tree, z, n, 0.007 + 0.014 * t + 0.008 * math.sin(math.pi * t), cy)
        r = q if r is None else [max(x, y * (1.0 if z > hip.z - 0.02 else 0.995)) for x, y in zip(q, r)]
        for i in range(n + 1):  # cột đầu và cuối trùng nhau ở giữa ngực, mở dần về gấu
            a = 2 * math.pi * i / n
            gap = 0.030 * t * t * (c["coat"] > .5) * (1 if i == 0 else -1 if i == n else 0)
            fold = 1 + 0.02 * t * math.sin(a * 7)
            V.append((math.sin(a) * r[i % n] * fold + gap, cy - math.cos(a) * r[i % n] * fold - (0.004 if i == 0 else 0), z))
            leg = min(1, max(0, (hip.z + 0.03 - z) / 0.17))
            s = min(1, max(0, (V[-1][0] + 0.07) / 0.14))
            s = s * s * (3 - 2 * s)
            W.append((1 - leg, leg * s, leg * (1 - s)))
    for j in range(m):
        for i in range(n):
            a = j * (n + 1) + i
            F.append((a, a + n + 1, a + n + 2, a + 1))
    me = bpy.data.meshes.new("vat")
    me.from_pydata(V, [], F)
    me.uv_layers.new(name=o.data.uv_layers.active.name)
    for l in me.uv_layers[0].data:
        l.uv = (3.0, 3.0)
    d = bpy.data.objects.new("vat", me)
    bpy.context.collection.objects.link(d)
    for g, k in (("pelvis", 0), ("thigh_l", 1), ("thigh_r", 2)):
        vg = d.vertex_groups.new(name=g)
        for i, w in enumerate(W):
            if w[k] > 0:
                vg.add([i], w[k], "REPLACE")
    return d


def join(a, b):
    b.data.uv_layers.active.name = a.data.uv_layers.active.name
    bpy.ops.object.select_all(action="DESELECT")
    b.select_set(True)
    a.select_set(True)
    bpy.context.view_layer.objects.active = a
    bpy.ops.object.join()


def bake_mesh(o, bones):
    bake0(o, bones)
    c = now["c"]
    if o != now.get("top"):
        return
    if c["g"] == 0:
        p = now["pants"]
        bake0(p, bones)
        drop_skirt(o)
        nk = joint("neck_01")
        for v in o.data.vertices:  # nới cổ áo cho khỏi lòi da gáy
            up = min(1, max(0, (v.co.z - nk.z + 0.07) / 0.05))
            d = Vector((v.co.x, v.co.y - nk.y, 0))
            if d.length < 0.12:
                v.co += d.normalized() * 0.007 * up
        drop_faces(p, lambda u, v: not (v > 0.45 and u < 0.74))  # áo thun
        for l in uv_of(p):
            l.uv = (l.uv[0], l.uv[1] + 0.47)
    if c["sleeve"]:
        for s in "lr":
            cut_sleeve(o, s, c["sleeve"])
    if c["g"] == 0:
        join(o, p)
    if c.get("coat"):
        join(o, coat(o, c))
    # Ô màu trơn trong khung áo (u, v còn nhân 0,5 khi vào ảnh chung): đưa về góc ô vuông của COLOURS.
    for l in uv_of(o):
        if l.uv[0] > 1.5:
            l.uv = (0.985, 0.985)


mc.bake_mesh = bake_mesh


def atlas(c):
    suit = SHIRT[c["g"]]
    A = np.zeros((1024, 1024, 4), np.uint8)
    d = S + "skins/" + c["skin"] + "/"
    sk = Image.open(d + [x for x in os.listdir(d) if x.endswith(".png")][0]).convert("RGB")
    a = np.asarray(sk.resize((512, 512), Image.LANCZOS)).astype(np.float32) * (0.95, 0.88, 0.81)
    A[:512, :512, :3], A[:512, :512, 3] = np.clip(a, 0, 255), 255
    def load(n, k, mode):
        return np.asarray(Image.open(S + "clothes/%s/%s_%s.png" % (n, n, k)).convert(mode).resize((512, 512), Image.LANCZOS)).astype(np.float32)
    ao = load(suit, "ao", "L")
    nrm = load(suit, "normal", "RGB")
    yy, xx = np.mgrid[0:512, 0:512] / 512.0
    if c["g"]:
        im = load(suit, "diffuse", "RGB")
        soft = lambda m: np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7))).astype(int)
        shirt = soft(im[..., 0] > im[..., 2] + 10) > soft(im[..., 2] > im[..., 0] + 6)
    else:
        shirt = ~((yy < 0.515) & (xx < 0.76))
        up = lambda k, m: np.roll(load("female_casualsuit01", k, m), -int(0.47 * 512), 0)
        ao = np.where(shirt, ao, up("ao", "L"))
        nrm = np.where(shirt[..., None], nrm, up("normal", "RGB"))
    # Nếp vải: bóng che cộng độ nghiêng trong ảnh pháp tuyến, giữ đường may, hàng cúc.
    fold = np.clip(1 + (nrm[..., 1] - 128) / 128 * 0.35 + (nrm[..., 0] - 128) / 128 * 0.18, 0.7, 1.2)
    shade = (0.5 + 0.5 * ao / 255) * fold
    im = np.where(shirt[..., None], np.array(c["top"], np.float32), np.array(c["bottom"], np.float32)) * shade[..., None]
    if c.get("trim"):  # viền xanh quanh mép cổ áo
        from PIL import ImageDraw
        vt, isl = [], Image.new("L", (512, 512))
        for l in open(S + "clothes/%s/%s.obj" % (suit, suit)):
            if l.startswith("vt "):
                vt.append([float(x) for x in l.split()[1:3]])
            elif l.startswith("f "):
                q = [vt[int(x.split("/")[1]) - 1] for x in l.split()[1:]]
                if min(e[0] for e in q) > 0.75 and max(e[0] for e in q) < 0.86 and min(e[1] for e in q) > 0.6:
                    ImageDraw.Draw(isl).polygon([(e[0] * 512, (1 - e[1]) * 512) for e in q], fill=255)
        inner = np.asarray(isl.filter(ImageFilter.MinFilter(7))) > 0
        im = np.where(((np.asarray(isl.filter(ImageFilter.MaxFilter(5))) > 0) & ~inner)[..., None], np.array(COLOURS["blue"], np.float32), im)
    im[:16, 496:] = np.array(c["top"], np.float32) * 0.91
    A[:512, 512:, :3], A[:512, 512:, 3] = np.clip(im, 0, 255), 0
    h = Image.open(mc.find_png(S + "hair/" + c["hair"])).convert("RGBA").resize((512, 512), Image.LANCZOS)
    r = np.asarray(h).astype(np.float32).copy()
    lum = r[..., :3].mean(-1, keepdims=True)
    solid = r[..., 3] > 128
    lum = np.where(solid[..., None], lum, lum[solid].mean())
    r[..., :3] = np.array((34, 28, 26), np.float32) * np.clip(lum / lum[solid].mean(), 0.45, 2.2)
    A[512:, :512] = np.clip(r, 0, 255)
    shoe = np.asarray(Image.open(S + "clothes/%s/%s_diffuse.png" % ((c["shoes"],) * 2)).convert("RGB").resize((256, 256), Image.LANCZOS)).astype(np.float32)
    if not c.get("trim"):  # giày da đen; điều dưỡng giữ giày vải
        shoe = 24 + (shoe.mean(-1, keepdims=True) / max(shoe.mean(), 1)).clip(0, 2.5) * np.array((14, 14, 16))
    A[512:768, 512:768, :3], A[512:768, 512:768, 3] = np.clip(shoe, 0, 255), 255
    A[512:640, 768:896] = np.asarray(Image.open(S + "eyes/materials/brown_eye.png").convert("RGBA").resize((128, 128), Image.LANCZOS))
    A[640:768, 768:896] = np.asarray(Image.open(S + "eyebrows/eyebrow001/eyebrow001.png").convert("RGBA").resize((128, 128), Image.LANCZOS))
    for i, (n, col) in enumerate(COLOURS.items()):
        A[948:992, 510 + i * 48:550 + i * 48] = (*(col or c["top"]), 0)
    return Image.fromarray(A, "RGBA")


mc.atlas = atlas


def piece(name, V, F, col, bone=None, like=None):
    """Khối nhỏ một màu, gắn vào một xương hoặc theo trọng số của áo ở chỗ gần nhất."""
    o = mc.box(name, [tuple(v) for v in V], F, UV[col], bone or "pelvis")
    if like:
        src, kd = like
        o.vertex_groups.clear()
        names = {g.index: g.name for g in src.vertex_groups}
        for v in o.data.vertices:
            for g in src.data.vertices[kd.find(v.co)[1]].groups:
                n = names[g.group]
                (o.vertex_groups.get(n) or o.vertex_groups.new(name=n)).add([v.index], g.weight, "REPLACE")
    return o


def extras(c, _rig, objs):
    out = []
    ao = objs["ao"]
    tree = torso_tree(ao)
    full = BVHTree.FromPolygons([v.co for v in ao.data.vertices], [p.vertices for p in ao.data.polygons])
    kd = KDTree(len(ao.data.vertices))
    for v in ao.data.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    like = (ao, kd)
    neck, chest, waist = joint("neck_01"), joint("spine_03") + Vector((0, 0, .075)), joint("spine_01")
    k = neck.z / 1.45

    def patch(name, col, x, z, w, h, lift, nx=2, nz=2, star=0):  # miếng vải áp lên ngực, tâm (x, z)
        pts = []
        if star:
            shape = [(math.sin(math.pi * i / 5) * star * (1 if i % 2 == 0 else .42), math.cos(math.pi * i / 5) * star * (1 if i % 2 == 0 else .42)) for i in range(10)]
            pts, F = [(x, z)] + [(x + a, z + b) for a, b in shape], [(0, i + 1, (i + 1) % 10 + 1) for i in range(10)]
        else:
            pts = [(x + w * (i / nx - .5), z + h * (j / nz - .5)) for j in range(nz + 1) for i in range(nx + 1)]
            F = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(nz) for i in range(nx)]
        V = []
        for px, pz in pts:
            q = tree.ray_cast(Vector((px, -1, pz)), Vector((0, 1, 0)))[0]
            V.append((px, (q.y if q else chest.y - 0.1) - lift, pz))
        out.append(piece(name, V, F, col, like=like))

    if c.get("kepi"):
        a, b = joint("upperarm_l"), neck
        for s in (1, -1):  # cầu vai: nền xanh viền đỏ, sao vàng
            def board(col, half, x0, x1, lift, star=False):
                V, F = [], []
                for i in range(5):
                    x = x0 + (x1 - x0) * i / 4
                    for y in (-half, half):
                        q = full.ray_cast(Vector((x * s, a.y + y, 2.5)), Vector((0, 0, -1)))[0]
                        V.append((x * s, a.y + y, (q.z if q else a.z + .05) + lift))
                F = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(4)]
                out.append(piece("quai", V, F, col, like=like))
            xa, xb = a.x * 0.50, a.x * 1.06
            board("red", 0.024 * k, xa, xb, 0.007)
            board("board", 0.018 * k, xa + 0.004, xb - 0.006, 0.011)
            board("gold", 0.004 * k, xb - 0.035, xb - 0.025, 0.014)
            board("red", 0.018 * k, xb - 0.052, xb - 0.048, 0.013)
            # ve áo đỏ ở hai đầu cổ áo
            patch("ve", "red", s * 0.046 * k, neck.z - 0.040 * k, 0.026 * k, 0.040 * k, 0.012)
            patch("quai", "gold", s * 0.046 * k, neck.z - 0.040 * k, 0, 0, 0.015, star=0.009 * k)
        patch("quai", "blue", -0.085 * k, chest.z + 0.015, 0.06 * k, 0.014 * k, 0.006)  # biển tên trơn
        patch("quai", "gold", 0.085 * k, chest.z + 0.03, 0, 0, 0.007, star=0.016 * k)
    if c.get("belt"):
        z, n = waist.z - 0.045, 28
        V, F = [], []
        rr = ring(tree, z, n, 0.007, waist.y)
        for i in range(n):
            t = 2 * math.pi * i / n
            for dz in (-0.021, 0.021):
                V.append((math.sin(t) * rr[i], waist.y - math.cos(t) * rr[i], z + dz))
        out.append(piece("that_lung", V, [(2 * i, 2 * ((i + 1) % n), 2 * ((i + 1) % n) + 1, 2 * i + 1) for i in range(n)], "belt", like=like))
        y = waist.y - rr[0] - 0.004
        out.append(piece("quai", [(-.026, y, z - .02), (.026, y, z - .02), (.026, y, z + .02), (-.026, y, z + .02)], [(0, 1, 2, 3)], "gold", like=like))
    if c.get("trim"):
        for s in (1, -1):  # miệng túi viền xanh
            patch("quai", "blue", s * 0.085 * k, waist.z - 0.035 * k, 0.10 * k, 0.008, 0.007, nx=5, nz=1)
        patch("quai", "card", -0.075 * k, chest.z + 0.0, 0.05 * k, 0.03 * k, 0.007)
        for sd in "lr":  # viền gấu tay
            a, b = joint("upperarm_" + sd), joint("lowerarm_" + sd)
            d = (b - a).normalized()
            u = d.cross(Vector((0, 1, 0))).normalized()
            w = d.cross(u)
            V, n = [], 14
            for i in range(n):
                q = u * math.cos(2 * math.pi * i / n) + w * math.sin(2 * math.pi * i / n)
                m = a.lerp(b, c["sleeve"])
                h = full.ray_cast(m - d * .012, q)[0]
                R = min(.10, (h - m).dot(q)) if h else .055
                V += [m - d * .013 + q * (R + .004), m + d * .001 + q * (R + .004)]
            out.append(piece("vien", V, [(2 * i, 2 * ((i + 1) % n), 2 * ((i + 1) % n) + 1, 2 * i + 1) for i in range(n)], "blue", "upperarm_" + sd))
    if c.get("scope"):
        for s in (1, -1):  # ống nghe quàng cổ
            pts = [Vector((0.004 * s, neck.y + 0.068, neck.z + 0.012)), Vector((s * 0.05, neck.y + 0.045, neck.z + 0.012)), Vector((s * 0.073, neck.y - 0.005, neck.z - 0.002))]
            low = 0.20 if s > 0 else 0.27
            for i in range(6):
                t = i / 5
                x, z = s * (0.078 - 0.015 * t) * k, neck.z - (0.03 + low * t) * k
                q = tree.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0)))[0]
                pts.append(Vector((x, (q.y if q else neck.y - .08) - 0.009, z)))
            V, F = [], []
            for i, p in enumerate(pts):
                d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
                u = d.cross(Vector((0, 1, 0)) if i > 2 else Vector((0, 0, 1))).normalized()
                w = d.cross(u)
                V += [p + u * .0055, p + w * .0055, p - u * .0055, p - w * .0055]
            for i in range(len(pts) - 1):
                F += [(4 * i + j, 4 * i + (j + 1) % 4, 4 * i + 4 + (j + 1) % 4, 4 * i + 4 + j) for j in range(4)]
            out.append(piece("quai" if s < 0 else "ong_nghe", V, F, "black", like=like))
            p = pts[-1]
            n = 10
            R = .018 if s < 0 else .008
            V = [p + Vector((0, -.012, -.01))] + [p + Vector((R * math.cos(2 * math.pi * i / n), -.004, -.01 + R * math.sin(2 * math.pi * i / n))) for i in range(n)]
            out.append(piece("quai", V, [(0, i + 1, (i + 1) % n + 1) for i in range(n)], "steel", like=like))
        for s, z in ((1, chest.z - 0.0), (1, waist.z - 0.07), (-1, waist.z - 0.07)):  # ba túi áo blouse
            patch("quai", "steel", s * 0.09 * k, z, 0.10 * k, 0.004, 0.007 if z > waist.z else 0.012, nx=5, nz=1)
        patch("quai", "card", -0.085 * k, chest.z, 0.05 * k, 0.032 * k, 0.007)
    if c.get("kepi") or c.get("cap"):
        hats(c, objs, out)
    if c.get("baton"):  # gậy chỉ huy giao thông sọc trắng đỏ ở tay phải
        h, f = joint("hand_r"), joint("middle_01_r")
        g = h.lerp(f, 0.95) + Vector((0, -.012, -.018))
        d = Vector((0.0, -1, -0.12)).normalized()
        u = d.cross(Vector((0, 0, 1))).normalized()
        w = d.cross(u)
        for i, (p, q, col) in enumerate(((-.10, .05, "black"), (.05, .15, "white"), (.15, .22, "red"), (.22, .32, "white"), (.32, .38, "red"))):
            V = [g + d * t + (u * math.cos(math.pi * j / 3) + w * math.sin(math.pi * j / 3)) * .013 for t in (p, q) for j in range(6)]
            out.append(piece("gay", V, [(j, (j + 1) % 6, (j + 1) % 6 + 6, j + 6) for j in range(6)] + [tuple(range(5, -1, -1)), tuple(range(6, 12))], col, "hand_r"))
    return out


def hats(c, objs, out):
    skin = BVHTree.FromPolygons([v.co for v in objs["da"].data.vertices], [p.vertices for p in objs["da"].data.polygons])
    hair = objs["toc"]
    top = max(v.co.z for v in objs["da"].data.vertices)
    ys = [v.co.y for v in objs["da"].data.vertices if v.co.z > top - .07]
    cy, n = (min(ys) + max(ys)) / 2, 28
    def rad(z, grow):
        return ring(skin, z, n, grow, cy, .06)
    def lathe(name, col, rows, close=False):  # rows: [bán kính theo hướng, z, nghiêng về trước]
        V, F = [], []
        for r, z, tilt in rows:
            for i in range(n):
                a = 2 * math.pi * i / n
                V.append((math.sin(a) * r[i], cy - math.cos(a) * r[i], z + tilt * math.cos(a)))
        for j in range(len(rows) - 1):
            F += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
        if close:
            F.append(tuple((len(rows) - 1) * n + i for i in range(n)))
        out.append(piece(name, V, F, col, "head"))
    def trim_hair(z):
        bm = bmesh.new()
        bm.from_mesh(hair.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > z], context="VERTS")
        bm.to_mesh(hair.data)
        bm.free()
    if c.get("cap"):  # mũ điều dưỡng: vành trắng thấp, một vạch xanh
        hs = np.array([v.co[:] for v in hair.data.vertices])
        t = hs[:, 2].max()
        ell = lambda a, b: [1 / math.sqrt((math.sin(2 * math.pi * i / n) / a) ** 2 + (math.cos(2 * math.pi * i / n) / b) ** 2) for i in range(n)]
        lathe("mu", "white", [(ell(.074, .082), t - .040, .004), (ell(.080, .088), t + .030, .012), (ell(.074, .080), t + .031, .012), (ell(.066, .072), t + .010, .004)], True)
        lathe("quai", "blue", [(ell(.0785, .0865), t + .006, .010), (ell(.0800, .0880), t + .014, .011)])
        return
    z0 = top - .068
    r0 = rad(z0, .013)
    r1 = [x * 1.0 + .001 for x in r0]
    trim_hair(z0 + .003)
    big = [x + .034 + .010 * max(0, math.cos(2 * math.pi * i / n)) for i, x in enumerate(r0)]
    lathe("mu", "red", [(r0, z0, 0), (r1, z0 + .040, .004)])
    lathe("quai", "gold", [([x + .002 for x in r0], z0 + .001, 0), ([x + .002 for x in r0], z0 + .006, 0)])
    lathe("mu", "cloth", [(r1, z0 + .038, .004), ([x + .018 for x in r1], z0 + .054, .012), (big, z0 + .073, .020)])
    lathe("quai", "red", [([x + .0015 for x in big], z0 + .071, .020), ([x + .0015 for x in big], z0 + .076, .020)])
    lathe("mu", "cloth", [(big, z0 + .075, .020), ([x * .93 for x in big], z0 + .084, .020), ([x * .5 for x in big], z0 + .090, .012)], True)
    V, F, m = [], [], 12  # lưỡi trai đen
    for i in range(m + 1):
        a = math.radians(-62 + 124 * i / m)
        r = r0[int(round(a / (2 * math.pi) * n)) % n]
        far = .052 * math.cos(a * 1.35) if abs(a * 1.35) < math.pi / 2 else 0
        for e, dz in ((0, .004), (.5, -.010), (1, -.028)):
            q = r + .002 + far * e
            V.append((math.sin(a) * q, cy - math.cos(a) * q, z0 + dz * (1 if far else .3)))
    for i in range(m):
        F += [(3 * i + j, 3 * i + 3 + j, 3 * i + 4 + j, 3 * i + 1 + j) for j in range(2)]
    out.append(piece("mu", V, F, "black", "head"))
    y = cy - r1[0]
    for col, R, d in (("gold", .021, .004), ("red", .015, .006)):  # huy hiệu
        V = [(0, y - d - .001, z0 + .034)] + [(R * math.cos(2 * math.pi * i / 12), y - d, z0 + .034 + R * math.sin(2 * math.pi * i / 12)) for i in range(12)]
        out.append(piece("mu" if col == "gold" else "quai", V, [(0, i + 1, (i + 1) % 12 + 1) for i in range(12)], col, "head"))
    V = [(0, y - .009, z0 + .034)] + [(math.sin(math.pi * i / 5) * .012 * (1 if i % 2 == 0 else .42), y - .009, z0 + .034 + math.cos(math.pi * i / 5) * .012 * (1 if i % 2 == 0 else .42)) for i in range(10)]
    out.append(piece("quai", V, [(0, i + 1, (i + 1) % 10 + 1) for i in range(10)], "gold", "head"))


mc.extras = extras

if __name__ == "__main__":
    old = json.load(open(OUT + "data/crowd.json"))
    raw = open(OUT + "data/crowd.u8", "rb").read()
    mx = old["matrix"]
    M = np.frombuffer(raw, np.float32, mx["data"][1] // 4, mx["data"][0]).reshape(-1, mx["width"], 4)
    base = old.get("before_staff") or {"bytes": mx["data"][0], "rows": mx["height"]}
    mc.bin_.extend(raw[:base["bytes"]])
    keep_rows = M[:base["rows"]]
    mc.rows.extend([[]] * base["rows"])  # giữ chỗ để số hàng của động tác mới đếm tiếp
    mc.info["bones"] = old["bones"]
    mc.info["people"] = {n: p for n, p in old["people"].items() if n not in CAST}
    for name in [n for n in CAST if n in mc.ARG.get("only", n).split(",")]:
        now.clear()
        now["c"] = CAST[name]
        build0(name, CAST[name])
        mc.info["people"][name]["staff"] = True
    W = mx["width"]
    new = np.array(mc.rows[base["rows"]:], np.float32).reshape(-1, W, 4)
    M = np.concatenate([keep_rows, new])
    mc.info["matrix"] = {"width": W, "height": len(M), "data": mc.keep(M)}
    mc.info["before_staff"] = base
    open(OUT + "data/crowd.u8", "wb").write(mc.bin_)
    json.dump(mc.info, open(OUT + "data/crowd.json", "w"), separators=(",", ":"))
    print("WROTE", len(mc.bin_), M.shape, json.dumps({k: [v["speed"], v["height"], [l["tris"] for l in v["lods"]]] for k, v in mc.info["people"].items()}))
