"""Đồ nghề dựng xe (dùng bởi tools/make-vehicles.py). Hệ Blender: +Y là đầu xe, +Z lên, X sang phải; ra Godot thành -Z là đầu xe."""
import bpy, bmesh, math, json
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

# Bảng màu dùng chung: tên -> (sRGB, độ nhám, kim loại). Mọi phần không phải sơn, kính, đèn gộp vào một vật liệu "chung".
PAL = {
    "lop": ("17181a", .92, 0), "nhua": ("1c1d1f", .62, 0), "nhua_xam": ("4a4c50", .6, 0), "vanh": ("b9bcc0", .32, .85), "vanh_toi": ("3a3c40", .35, .8),
    "crom": ("d8dadd", .14, 1), "nhom": ("a9adb1", .42, .75), "thep": ("63666a", .5, .7), "bien_so": ("e9e9e4", .55, 0), "chu": ("16181c", .6, 0),
    "da_den": ("202124", .55, 0), "da_be": ("cdb893", .58, 0), "da_xam": ("6f7276", .6, 0), "noi_that": ("2b2d31", .75, 0), "tran": ("c9c7c0", .85, 0), "tham": ("26272a", .95, 0),
    "dia_phanh": ("8d8f93", .3, .9), "cam": ("e07a16", .25, 0), "trang": ("ecebe6", .5, 0), "lot": ("0c0d0e", .95, 0), "do": ("9c1410", .3, 0), "man_hinh": ("0d1a24", .1, 0),
    "san": ("5b5f63", .8, .2), "guong": ("aab4bd", .05, 1),
    "ngoc": ("138a94", .4, 0), "vang_dong": ("b8892f", .3, .8), "do_yen": ("b0201c", .55, 0), "bac": ("c7cbcf", .5, .15),
    "nhua_bong": ("101114", .12, 0), "bien_vang": ("e2b21c", .5, 0), "da_nau": ("5e3a22", .55, 0),
    "tay_vin": ("f2b705", .35, .1), "xanh_bien": ("2b5fae", .35, 0), "do_buyt": ("c9342b", .3, 0), "tim_than": ("26275c", .3, 0), "rem": ("e6d9b0", .9, 0), "ghe_xanh": ("2f6fb7", .45, 0), "ghe_luc": ("3f9a4c", .45, 0), "bac_xe": ("b9bfc4", .3, .35),
}
PN = list(PAL)
OWN = ["son", "kinh", "den_truoc", "den_sau", "vo"]  # vật liệu riêng: sơn đổi màu, kính, đèn pha, đèn hậu, vỏ có hình in


def grid_faces(n, m, close=False, off=0):
    f = []
    for i in range(n - 1):
        for k in range(m if close else m - 1):
            a, b = i * m + k, i * m + (k + 1) % m
            f.append((off + a, off + b, off + b + m, off + a + m))
    return f


class Part:
    """Một vật thể gồm nhiều mảnh; mỗi mảnh có thể bo cạnh, làm mịn trước khi ghép."""

    def __init__(s):
        s.v, s.f, s.m, s.uv = [], [], [], []

    def raw(s, v, f, m, uv=None):
        o = len(s.v)
        s.v += [tuple(map(float, p)) for p in v]
        s.f += [tuple(o + i for i in q) for q in f]
        s.m += [m] * len(f) if isinstance(m, str) else list(m)
        s.uv += uv if uv is not None else [None] * len(f)
        return s

    def add(s, v, f, m, sub=0, bevel=0.0, seg=2, solid=0.0, solid_mat=None, solid_off=-1.0, mirror=False, xf=None, crease=None):
        v, f, m = evaluate(v, f, m, sub, bevel, seg, solid, solid_mat, solid_off, crease)
        if xf is not None:
            v = [tuple(xf @ Vector(p)) for p in v]
        s.raw(v, f, m)
        if mirror:
            s.raw([(-p[0], p[1], p[2]) for p in v], [tuple(reversed(q)) for q in f], m)
        return s

    # ---- khối cơ bản ----
    def box(s, c, size, m, bevel=0.008, seg=2, rot=(0, 0, 0), mirror=False, taper=None):
        h = [q / 2 for q in size]
        v = [(x * h[0], y * h[1], z * h[2]) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        if taper:  # thu nhỏ mặt trên (x, y)
            v = [(p[0] * (taper[0] if p[2] > 0 else 1), p[1] * (taper[1] if p[2] > 0 else 1), p[2]) for p in v]
        f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        r = Matrix.Translation(c) @ (Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X"))
        return s.add(v, f, m, bevel=min(bevel, min(size) * .45), seg=seg, mirror=mirror, xf=r)

    def tube(s, pts, r, m, n=10, smooth=2, mirror=False, caps=True):
        p = [Vector(q) for q in pts]
        for _ in range(smooth if len(p) > 2 else 0):  # bo góc bằng cắt góc Chaikin
            q = [p[0]]
            for a, b in zip(p[:-1], p[1:]):
                q += [a.lerp(b, .25), a.lerp(b, .75)]
            p = q[:1] + q[2:-1] + [p[-1]] if len(q) > 3 else q
        rr = r if callable(r) else (lambda t: r)
        ref = None
        v = []
        for i, c in enumerate(p):
            d = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
            if ref is None:
                ref = d.orthogonal().normalized()
            ref = (ref - d * ref.dot(d)).normalized()
            w = d.cross(ref)
            for k in range(n):
                a = 2 * math.pi * k / n
                v.append(tuple(c + (ref * math.cos(a) + w * math.sin(a)) * rr(i / (len(p) - 1))))
        f = grid_faces(len(p), n, True)
        if caps:
            f += [tuple(range(n))[::-1], tuple(range((len(p) - 1) * n, len(p) * n))]
        s.raw(v, f, m)
        if mirror:
            s.raw([(-q[0], q[1], q[2]) for q in v], [tuple(reversed(q)) for q in f], m)
        return s

    def lathe(s, prof, c, m, n=32, axis="X", a0=0.0, a1=2 * math.pi, mirror=False, rot=None):
        """prof: [(dọc trục, bán kính, [tên màu])]; màu của mảnh lấy theo điểm đầu."""
        full = abs(a1 - a0) > 6.28
        k = n if full else n + 1
        v, mats = [], []
        for i in range(k):
            a = a0 + (a1 - a0) * i / n
            for q in prof:
                p = {"X": (q[0], q[1] * math.cos(a), q[1] * math.sin(a)), "Y": (q[1] * math.cos(a), q[0], q[1] * math.sin(a)), "Z": (q[1] * math.cos(a), q[1] * math.sin(a), q[0])}[axis]
                v.append(tuple((rot @ Vector(p) if rot else Vector(p)) + Vector(c)))
        L = len(prof)
        f = []
        for i in range(n):
            for j in range(L - 1):
                a, b = i * L + j, ((i + 1) % k) * L + j
                f.append((a, b, b + 1, a + 1))
                mats.append(prof[j][2] if len(prof[j]) > 2 else m)
        s.raw(v, f, mats)
        if mirror:
            s.raw([(-q[0], q[1], q[2]) for q in v], [tuple(reversed(q)) for q in f], mats)
        return s

    def loft(s, st, m, n=10, sub=1, power=.75, mirror=False, caps=True, solid=0):
        """Vỏ cong nối các mặt cắt bầu dục: mỗi trạm (x, y, z, nửa rộng, nửa cao, [góc nghiêng độ quanh X]); góc 0 = mặt cắt thẳng đứng."""
        v = []
        for q in st:
            t = math.radians(q[5] if len(q) > 5 else 0)
            pw = q[6] if len(q) > 6 else power
            for k in range(n):
                a = 2 * math.pi * (k + .5) / n
                cx = math.copysign(abs(math.cos(a)) ** pw, math.cos(a)) * q[3]
                cz = math.copysign(abs(math.sin(a)) ** pw, math.sin(a)) * q[4]
                v.append((q[0] + cx, q[1] - cz * math.sin(t), q[2] + cz * math.cos(t)))
        f = grid_faces(len(st), n, True)
        if caps:
            f += [tuple(range(n))[::-1], tuple(range((len(st) - 1) * n, len(st) * n))]
        return s.add(v, f, m, sub=sub, mirror=mirror, solid=solid)

    def sheet(s, rows, m, sub=1, solid=.012, solid_mat=None, mirror=False, off=-1.0):
        """Tấm cong từ lưới điểm."""
        v = [p for r in rows for p in r]
        return s.add(v, grid_faces(len(rows), len(rows[0])), m, sub=sub, solid=solid, solid_mat=solid_mat, solid_off=off, mirror=mirror)

    def text(s, words, at, size, m, rot, depth=.002, mirror=False):
        cu = bpy.data.curves.new("t", "FONT")
        cu.body, cu.size, cu.extrude, cu.align_x, cu.align_y = words, size, depth, "CENTER", "CENTER"
        cu.resolution_u = 2
        if words != words.encode("ascii", "ignore").decode():  # chữ có dấu
            cu.font = bpy.data.fonts.load("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", check_existing=True)
        o = bpy.data.objects.new("t", cu)
        bpy.context.collection.objects.link(o)
        me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        xf = Matrix.Translation(at) @ rot
        v = [tuple(xf @ q.co) for q in me.vertices]
        f = [tuple(p.vertices) for p in me.polygons]
        bpy.data.objects.remove(o)
        return s.raw(v, f, m)

    def patch(s, tree, quad, view, m, n=8, k=4, lift=.004, solid=.0, sub=0, mirror=False):
        """Miếng ốp lên thân xe: bốn góc `quad` (điểm 3D gần đúng), chiếu theo hướng `view` vào thân rồi nhấc lên `lift`."""
        a, b, c, d = [Vector(q) for q in quad]
        w = Vector(view).normalized()
        v = []
        for i in range(k + 1):
            for j in range(n + 1):
                p = a.lerp(b, j / n).lerp(d.lerp(c, j / n), i / k)
                h = tree.ray_cast(p - w * 1.5, w)
                v.append(tuple(h[0] + (-w * .35 + (h[1] if h[1].dot(w) < 0 else -h[1]) * .65).normalized() * lift) if h[0] is not None else tuple(p))
        f = grid_faces(k + 1, n + 1)
        n0 = (Vector(v[1]) - Vector(v[0])).cross(Vector(v[n + 1]) - Vector(v[0]))
        if n0.dot(w) > 0:
            f = [tuple(reversed(q)) for q in f]
        return s.add(v, f, m, sub=sub, solid=solid, solid_off=1.0, mirror=mirror)

    def build(s, name, smooth=38, weld=True, fix=True):
        me = bpy.data.meshes.new(name)
        me.from_pydata(s.v, [], s.f)
        mats = sorted({("chung" if q in PAL else q) for q in s.m}, key=lambda q: (["son", "vo", "chung", "den_truoc", "den_sau", "kinh"].index(q)))
        for q in mats:
            me.materials.append(material(q))
        uv = me.uv_layers.new(name="UVMap")
        for p, q, u in zip(me.polygons, s.m, s.uv):
            p.material_index = mats.index("chung" if q in PAL else q)
            p.use_smooth = True
            for j, l in enumerate(p.loop_indices):
                if u is not None:
                    uv.data[l].uv = u[j]
                elif q in PAL:
                    i = PN.index(q)
                    uv.data[l].uv = ((i % 8 + .5) / 8, 1 - (i // 8 + .5) / 8)
        me.validate()
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
        if weld:
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
        bm.to_mesh(me)
        bm.free()
        me.set_sharp_from_angle(angle=math.radians(smooth))
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        return o


_mats = {}


def material(q):
    if q not in _mats:
        m = bpy.data.materials.new(q)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = {"son": (.7, .1, .1, 1), "vo": (.9, .7, .1, 1), "den_truoc": (1, 1, .9, 1), "den_sau": (.6, .02, .02, 1), "kinh": (.1, .13, .15, 1)}.get(q, (.3, .3, .3, 1))
        _mats[q] = m
    return _mats[q]


def evaluate(v, f, m, sub=0, bevel=0.0, seg=2, solid=0.0, solid_mat=None, solid_off=-1.0, crease=None, rim=0):
    names = [m] * len(f) if isinstance(m, str) else list(m)
    if not (sub or bevel or solid):
        return list(v), list(f), names
    me = bpy.data.meshes.new("t")
    me.from_pydata([tuple(p) for p in v], [], f)
    slots = sorted(set(names))
    if solid_mat:
        slots += [solid_mat]
    for q in slots:
        me.materials.append(None)
    for p, q in zip(me.polygons, names):
        p.material_index = slots.index(q)
    bm = bmesh.new()
    bm.from_mesh(me)
    if solid == 0:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("t", me)
    bpy.context.collection.objects.link(o)
    if bevel:
        d = o.modifiers.new("b", "BEVEL")
        d.width, d.segments, d.limit_method, d.angle_limit = bevel, seg, "ANGLE", math.radians(30)
    if sub:
        d = o.modifiers.new("s", "SUBSURF")
        d.levels = d.render_levels = sub
    if solid:
        d = o.modifiers.new("d", "SOLIDIFY")
        d.thickness, d.offset, d.use_even_offset = solid, solid_off, False
        if solid_mat:
            d.material_offset, d.material_offset_rim = 99, rim
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    rv = [tuple(p.co) for p in e.vertices]
    rf = [tuple(p.vertices) for p in e.polygons]
    rm = [slots[min(p.material_index, len(slots) - 1)] for p in e.polygons]
    bpy.data.objects.remove(o)
    return rv, rf, rm


def cut(v, f, m, cutters, mat="lot"):
    """Trừ các khối (v, f) khỏi mảnh; mặt cắt lấy màu `mat`."""
    slots = sorted(set(m)) + [mat]
    me = bpy.data.meshes.new("a")
    me.from_pydata(v, [], f)
    for q in slots:
        me.materials.append(material("son") if False else bpy.data.materials.get("_" + q) or bpy.data.materials.new("_" + q))
    for p, q in zip(me.polygons, m):
        p.material_index = slots.index(q)
    o = bpy.data.objects.new("a", me)
    bpy.context.collection.objects.link(o)
    for cv, cf in cutters:
        cm = bpy.data.meshes.new("c")
        cm.from_pydata(cv, [], cf)
        cm.materials.append(bpy.data.materials["_" + mat])
        b = bmesh.new()
        b.from_mesh(cm)
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        b.to_mesh(cm)
        b.free()
        c = bpy.data.objects.new("c", cm)
        bpy.context.collection.objects.link(c)
        d = o.modifiers.new("x", "BOOLEAN")
        d.operation, d.object, d.solver = "DIFFERENCE", c, "EXACT"
        d.material_mode = "TRANSFER"
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    ms = [q.name[1:] if q else mat for q in e.materials]
    r = [tuple(p.co) for p in e.vertices], [tuple(p.vertices) for p in e.polygons], [ms[p.material_index] for p in e.polygons]
    for q in [o] + [d.object for d in o.modifiers]:
        bpy.data.objects.remove(q)
    return r


def cylinder(c, r, x0, x1, n=40):
    v = [(x, c[1] + r * math.cos(2 * math.pi * k / n), c[2] + r * math.sin(2 * math.pi * k / n)) for x in (x0, x1) for k in range(n)]
    return v, [tuple(range(n)), tuple(range(n, 2 * n))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]


def tree(v, f):
    return BVHTree.FromPolygons([Vector(p) for p in v], f)


def car_wheel(name, r, w, style, side=1):
    """Bánh ô tô quay quanh gốc; mặt ngoài quay về phía x * side."""
    p = Part()
    R = r * .66
    h = w / 2
    p.lathe([(-h * .8, R, "lop"), (-h * .95, r * .88, "lop"), (-h * .82, r * .975, "lop"), (-h * .45, r, "lop"), (0, r * .995, "lop"), (h * .45, r, "lop"), (h * .82, r * .975, "lop"), (h * .97, r * .88, "lop"), (h * .9, r * .74, "lop"), (h * .78, R * 1.02, "vanh"),
             (h * .84, R * .97, "vanh"), (h * .55, R * .93, "vanh_toi"), (-h * .7, R * .9, "vanh_toi"), (-h * .7, .02, "vanh_toi")], (0, 0, 0), "lop", n=40)
    p.lathe([(h * .02, .02, "dia_phanh"), (h * .02, R * .70, "dia_phanh"), (-h * .1, R * .70, "dia_phanh")], (0, 0, 0), "dia_phanh", n=32)
    spokes = {"nam": 5, "muoi": 10, "op": 9, "tai": 8}[style]
    for i in range(spokes):
        a = 2 * math.pi * i / spokes
        rot = Matrix.Rotation(a, 4, "X")
        wd = {"nam": (.085, .045), "muoi": (.036, .022), "op": (.075, .10), "tai": (.10, .11)}[style]
        st = [(R * .14, wd[0] * .55, h * .70), (R * .5, wd[0] * .40, h * .74), (R * .95, wd[1], h * .76)]
        v = [(x + dx, sg * q * (r / .33), z) for z, q, x in st for dx, sg in ((0, -1), (0, 1), (-.02, 1), (-.02, -1))]
        p.add(v, grid_faces(3, 4, True), "vanh", bevel=.004, seg=1, xf=rot)
        if style == "nam":
            pass
    p.lathe([(h * .74, .0, "crom"), (h * .76, R * .13, "vanh"), (h * .60, R * .20, "vanh")], (0, 0, 0), "vanh", n=20)
    if side < 0:
        p.v = [(-q[0], q[1], q[2]) for q in p.v]
        p.f = [tuple(reversed(q)) for q in p.f]
    return p.build(name)



def finish(objs, parents, path):
    """Đặt cha con, gốc xoay rồi ghi GLB."""
    for o, at in objs:
        o.location = at
    for child, par in parents:
        w = child.location.copy()
        child.parent = par
        child.location = w - par.location
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_animations=False, export_image_format="NONE", export_apply=True, export_tangents=False)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o, _ in objs)
    print("%s: %d tam giác, %d vật thể" % (path, tris, len(objs)))
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)


def save_palette(path):
    json.dump({"cols": 8, "colors": [[k] + list(PAL[k]) for k in PN]}, open(path, "w"), ensure_ascii=False)
