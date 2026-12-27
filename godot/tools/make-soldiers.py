"""Tượng pháo thủ ở hố pháo số 1 và hình nộm trong phòng truyền thống -> characters/fort_soldiers.glb (6 dáng, màu theo đỉnh).

Lấy thân, quần áo, giày từ characters/player.glb (MakeHuman/MPFB, CC0; xem characters/NGUON.md), tạo dáng theo ảnh chụp hố pháo.
    python3 tools/make-soldiers.py        (cần: pip install bpy)
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from shapely.geometry import MultiPoint

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters")
OUT = os.path.join(ROOT, "fort_soldiers.glb")
GREEN, DEEP, BELT = (0.035, 0.215, 0.105), (0.03, 0.18, 0.09), (0.30, 0.13, 0.09)
FACE, HAND, BOOT, CAP = (0.46, 0.38, 0.27), (0.38, 0.29, 0.17), (0.025, 0.12, 0.06), (0.055, 0.27, 0.14)

F, L, U = Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))
R = -L


def d(f=0.0, l=0.0, u=0.0):
    return (F * f + L * l + U * u).normalized()


# Mỗi dáng: hướng từng khúc xương (trước, trái, lên). hip = độ hạ hông.
STAND = {"spine": d(0.03, 0, 1), "head": d(0.05, 0, 1), "ul": d(0.02, 0.16, -1), "ur": d(0.02, -0.16, -1), "fl": d(0.18, 0.05, -1), "fr": d(0.18, -0.05, -1),
         "tl": d(0.0, 0.09, -1), "tr": d(0.0, -0.09, -1), "cl": d(-0.03, 0.03, -1), "cr": d(-0.03, -0.03, -1)}
POSES = {
    "nap_dan": dict(STAND, spine=d(0.95, 0, 0.62), head=d(0.75, 0, 0.55), ul=d(0.30, 0.16, -1), ur=d(0.05, -0.16, -1), fl=d(0.42, -0.12, -1), fr=d(0.30, 0.12, -1),
                    tl=d(0.62, 0.12, -1), tr=d(-0.16, -0.14, -1), cl=d(-0.22, 0.02, -1), cr=d(-0.42, -0.03, -1)),
    "ngam": dict(STAND, spine=d(0.20, 0, 1), head=d(0.10, 0, 1), ul=d(0.75, 0.30, -0.55), ur=d(0.55, -0.30, -0.70), fl=d(1, -0.30, 0.10), fr=d(1, 0.25, -0.05),
                 tl=d(0.24, 0.12, -1), tr=d(-0.14, -0.12, -1), cl=d(-0.05, 0.02, -1), cr=d(-0.24, -0.02, -1)),
    "phat_co": dict(STAND, spine=d(0.02, 0, 1), ur=d(0.25, -0.45, 1), fr=d(0.15, -0.05, 1), ul=d(0.05, 0.35, -1), fl=d(0.35, -0.35, -0.8)),
    "tro_phao": dict(STAND, spine=d(0.28, 0, 1), head=d(0.25, 0, 1), ul=d(0.60, 0.22, -0.75), ur=d(0.60, -0.22, -0.75), fl=d(1, -0.05, -0.20), fr=d(1, 0.05, -0.20),
                     tl=d(0.28, 0.10, -1), tr=d(-0.10, -0.10, -1), cl=d(-0.10, 0, -1), cr=d(-0.22, 0, -1)),
    "kinh": dict(STAND, head=d(0.06, 0, 1), ul=d(0.60, 0.24, -0.75), ur=d(0.60, -0.24, -0.75), fl=d(0.55, -0.55, 0.65), fr=d(0.55, 0.55, 0.65)),
    "dung": STAND,
}
CHAIN = [("spine", ["spine_01", "spine_02", "spine_03"], None), ("head", ["neck_01", "head"], None), ("ul", ["upperarm_l"], "lowerarm_l"), ("fl", ["lowerarm_l"], "hand_l"), ("ur", ["upperarm_r"], "lowerarm_r"),
         ("fr", ["lowerarm_r"], "hand_r"), ("tl", ["thigh_l"], "calf_l"), ("cl", ["calf_l"], "foot_l"), ("tr", ["thigh_r"], "calf_r"), ("cr", ["calf_r"], "foot_r")]


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "player.glb"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    rig.animation_data_clear()
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix()
    bpy.context.view_layer.update()
    return rig


def turn(rig, bone, now, want, share=1.0):
    pb = rig.pose.bones[bone]
    q = now.rotation_difference(want)
    if share < 1:
        q = Quaternion().slerp(q, share)
    m = pb.matrix.copy()
    at = m.translation.copy()
    m = q.to_matrix().to_4x4() @ m
    m.translation = at
    pb.matrix = m
    bpy.context.view_layer.update()


def pose(rig, p):
    P = rig.pose.bones
    # thân cong đều qua ba đốt, đầu chỉnh sau cùng; tay chân theo hướng tuyệt đối
    for i, b in enumerate(CHAIN[0][1]):
        now = (P["neck_01"].matrix.translation - P[b].matrix.translation).normalized()
        turn(rig, b, now, p["spine"], 1 / (3 - i))
    up = P["head"].matrix.to_quaternion() @ (REST_HEAD.inverted() @ U)
    turn(rig, "neck_01", up, p["head"], 0.5)
    up = P["head"].matrix.to_quaternion() @ (REST_HEAD.inverted() @ U)
    turn(rig, "head", up, p["head"])
    for key, (bone,), child in CHAIN[2:]:
        now = (P[child].matrix.translation - P[bone].matrix.translation).normalized()
        turn(rig, bone, now, p[key])
    for s in "lr":  # bàn chân nằm ngang
        foot = P["foot_" + s]
        now = foot.matrix.to_quaternion() @ (REST_FOOT[s].inverted() @ U)
        turn(rig, "foot_" + s, now, U)
        for f in ("index", "middle", "ring", "pinky"):  # ngón tay hơi nắm
            for k in ("01", "02", "03"):
                pb = P["%s_%s_%s" % (f, k, s)]
                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = Quaternion((1, 0, 0), math.radians(32)) if CURL_X else Quaternion((0, 0, 1), math.radians(32))
    bpy.context.view_layer.update()


def grab(o):
    dg = bpy.context.evaluated_depsgraph_get()
    e = o.evaluated_get(dg)
    m = e.to_mesh()
    v = np.array([(e.matrix_world @ x.co)[:] for x in m.vertices])
    m.calc_loop_triangles()
    f = np.array([t.vertices[:] for t in m.loop_triangles])
    names = {g.index: g.name for g in o.vertex_groups}
    arm = np.zeros(len(v))
    torso = np.zeros(len(v))
    for i, x in enumerate(m.vertices):
        for g in x.groups:
            n = names.get(g.group, "")
            if n.startswith(("upperarm", "lowerarm", "clavicle")): arm[i] += g.weight
            if n.startswith(("spine", "pelvis")): torso[i] += g.weight
    e.to_mesh_clear()
    return v, f, arm, torso


def dome(c, q, rx, ry, rz, brim, col, rows=5, sides=18, lip=0.0):
    v, f = [], []
    for r in range(rows + 1):
        a = math.pi / 2 * min(r / rows, 0.965)
        k = math.cos(a)
        for s in range(sides):
            t = math.tau * s / sides
            v.append((math.cos(t) * rx * k, math.sin(t) * ry * k, rz * math.sin(a)))
    for r in range(rows):
        for s in range(sides):
            a, b = r * sides + s, r * sides + (s + 1) % sides
            f += [(a, b, b + sides), (a, b + sides, a + sides)]
    v.append((0, 0, rz))
    f += [(rows * sides + s, rows * sides + (s + 1) % sides, len(v) - 1) for s in range(sides)]
    n = len(v)
    for s in range(sides):
        t = math.tau * s / sides
        v.append((math.cos(t) * (rx + brim), math.sin(t) * (ry + brim), -lip))
    for s in range(sides):
        a, b = s, (s + 1) % sides
        f += [(n + a, n + b, b), (n + a, b, a)]
    m = len(v)  # mặt dưới vành mũ: đỉnh riêng để pháp tuyến không triệt tiêu
    for s in range(sides):
        x, y, z = v[n + s]
        v += [(x, y, z - 0.004), (x * 0.72, y * 0.72, z + 0.01)]
    for s in range(sides):
        a, b = m + 2 * s, m + 2 * ((s + 1) % sides)
        f += [(b, a, a + 1), (b, a + 1, b + 1)]
    return [np.array([(c + q @ Vector(p))[:] for p in v]), np.array(f), np.tile(col, (len(v), 1))]


def tube(a, b, prof, col, sides=12):
    a, b = Vector(a), Vector(b)
    ax = (b - a)
    x = ax.normalized().orthogonal()
    y = ax.normalized().cross(x)
    v, f = [], []
    for t, r in prof:
        for s in range(sides):
            g = math.tau * s / sides
            v.append((a + ax * t + (x * math.cos(g) + y * math.sin(g)) * r)[:])
    for i in range(len(prof) - 1):
        for s in range(sides):
            p, q = i * sides + s, i * sides + (s + 1) % sides
            f += [(p, q, q + sides), (p, q + sides, p + sides)]
    return [np.array(v), np.array(f), np.tile(col, (len(v), 1))]


rig = load()
REST_HEAD = rig.pose.bones["head"].matrix.to_quaternion()
REST_FOOT = {s: rig.pose.bones["foot_" + s].matrix.to_quaternion() for s in "lr"}
CURL_X = True
results = {}
for name, p in POSES.items():
    rig = load()
    pose(rig, p)
    objs = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
    H = rig.matrix_world
    head = H @ rig.pose.bones["head"].matrix.translation
    hq = rig.pose.bones["head"].matrix.to_quaternion() @ REST_HEAD.inverted()
    parts = []
    for key, o in objs.items():
        if not key.startswith(("da", "quan_ao", "giay")):
            continue
        v, f, arm, torso = grab(o)
        n = np.zeros_like(v)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        for k in range(3):
            np.add.at(n, f[:, k], fn)
        n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        if key.startswith("da"):
            col = np.tile(FACE, (len(v), 1))
            hand = np.min([np.linalg.norm(v - np.array((H @ rig.pose.bones["hand_" + s].matrix.translation)[:]), axis=1) for s in "lr"], axis=0) < 0.24
            col[hand] = HAND
            sleeve = arm > 0.5
            col[sleeve] = GREEN
            v[sleeve] += n[sleeve] * 0.014
        elif key.startswith("giay"):
            col = np.tile(BOOT, (len(v), 1))
        else:
            v += n * 0.006
            col = np.tile(GREEN, (len(v), 1))
        parts.append([v, f, col])
    # thắt lưng: dải mỏng quanh eo, gắn theo xương sống
    allv = np.concatenate([q[0] for q in parts])
    c = head + hq @ (U * 0.105 + F * 0.012)
    if name == "dung":
        parts.append(dome(c + hq @ (U * 0.02), hq, 0.112, 0.135, 0.125, 0.055, (0.17, 0.20, 0.09), lip=0.03))
    else:
        parts.append(dome(c, hq, 0.120, 0.146, 0.150, 0.018, CAP, lip=0.012))
    # Thắt lưng: dải ôm đúng mặt cắt ngang thân tại eo.
    waist = H @ rig.pose.bones["spine_01"].matrix.translation + U * 0.02
    sq = (p["spine"] * 0.35 + U * 0.65).normalized()
    ex = sq.orthogonal().normalized()
    ey = sq.cross(ex)
    shirt = parts[[k for k in objs if k.startswith(("da", "quan_ao", "giay"))].index(next(k for k in objs if k.startswith("quan_ao")))][0] - np.array(waist[:])
    m = (np.abs(shirt @ np.array(sq[:])) < 0.03) & (np.linalg.norm(shirt, axis=1) < 0.24)
    hull = MultiPoint(np.stack([shirt[m] @ np.array(ex[:]), shirt[m] @ np.array(ey[:])], 1)).convex_hull.buffer(0.012).exterior
    ringp = [hull.interpolate(t / 22, normalized=True).coords[0] for t in range(22)]
    bv = [(waist + sq * h + ex * x + ey * y)[:] for h in (-0.022, 0.022) for x, y in ringp]
    bf = [t for i in range(22) for t in ((i, (i + 1) % 22, (i + 1) % 22 + 22), (i, (i + 1) % 22 + 22, i + 22))]
    bn = np.cross(np.array(bv[1]) - np.array(bv[0]), np.array(bv[23]) - np.array(bv[0])) @ (np.array(bv[0]) - np.array(waist[:]))
    parts.append([np.array(bv), np.array(bf) if bn > 0 else np.array(bf)[:, ::-1], np.tile(BELT, (44, 1))])
    if name == "nap_dan":  # viên đạn 138 mm trên hai tay
        hl, hr = (H @ rig.pose.bones["hand_" + s].matrix.translation for s in "lr")
        m = (hl + hr) / 2 - U * 0.11
        parts.append(tube(m - F * 0.46, m + F * 0.52, [(0, 0.0), (0.0, 0.066), (0.10, 0.069), (0.66, 0.069), (0.80, 0.058), (0.91, 0.036), (1.0, 0.006)], (0.34, 0.12, 0.07), 16))
    if name == "phat_co":  # cờ hiệu đỏ
        h = H @ rig.pose.bones["hand_r"].matrix.translation
        parts.append(tube(h - U * 0.12, h + U * 0.46, [(0, 0.009), (1, 0.009)], (0.45, 0.33, 0.2), 6))
        fv = [(h + U * (0.46 - 0.30 * j) + R * (0.40 * i / 4) + F * 0.03 * math.sin(i * 1.6))[:] for j in (0, 1) for i in range(5)]
        ff = [t for i in range(4) for t in ((i, i + 1, i + 6), (i, i + 6, i + 5), (i + 11, i + 10, i + 16), (i + 16, i + 10, i + 15))]
        fv += [(x, y - 0.003, z) for x, y, z in fv]
        parts.append([np.array(fv), np.array(ff), np.tile((0.62, 0.05, 0.04), (len(fv), 1))])
    if name == "kinh":  # kính ngắm hai ống
        top = c + hq @ (F * 0.20)
        for s in (-1, 1):
            q = top + L * 0.035 * s
            parts.append(tube(q - U * 0.42, q + U * 0.52, [(0, 0.022), (0.55, 0.022), (0.56, 0.017), (1, 0.017)], CAP, 8))
            parts.append(tube(q + U * 0.50 - F * 0.02, q + U * 0.53 + F * 0.10, [(0, 0.0), (0, 0.024), (1, 0.024), (1, 0.0)], CAP, 8))
        parts.append(tube(top - U * 1.6, top - U * 0.4, [(0, 0.014), (1, 0.014)], (0.12, 0.13, 0.12), 6))
    low = min(q[0][:, 2].min() for q in parts[:3])
    results[name] = [[q[0] - np.array((0, 0, low if name != "kinh" else low)), q[1], q[2]] for q in parts]

bpy.ops.wm.read_factory_settings(use_empty=True)
for name, parts in results.items():
    V, FF, C, base = [], [], [], 0
    for v, f, c in parts:
        V.append(v); FF.append(f + base); C.append(c); base += len(v)
    V, FF, C = np.concatenate(V), np.concatenate(FF), np.concatenate(C)
    me = bpy.data.meshes.new(name)
    me.from_pydata(V.tolist(), [], FF.tolist())
    a = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32).ravel())
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, 9000 / len(FF))
    dg = bpy.context.evaluated_depsgraph_get()
    done = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = done
    done.name = name
    for q in done.polygons:
        q.use_smooth = True
    print(name, len(done.polygons), "tam giác, cao %.2f" % max(v.co.z for v in done.vertices))
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_materials="NONE", export_animations=False, export_texcoords=False)

if "--xem" in sys.argv:  # ảnh xem nhanh
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "VERTEX"
    sc.display.shading.light = "STUDIO"
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for i, n in enumerate(results):
        bpy.data.objects[n].location = (i * 1.4, 0, 0)
        bpy.data.objects[n].rotation_euler = (0, 0, 0.7)
    cam.location = (3.5, -9, 1.9)
    cam.rotation_euler = (math.radians(84), 0, 0)
    cam.data.lens = 40
    sc.render.resolution_x, sc.render.resolution_y = 1500, 520
    sc.render.filepath = "/tmp/sol.png"
    bpy.ops.render.render(write_still=True)
