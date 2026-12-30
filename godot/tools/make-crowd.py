"""Dựng người đi dạo, người chợ, học sinh (bản nhẹ, nhiều người cùng lúc) -> data/crowd.json, crowd.u8, characters/crowd_*.webp.

Cùng nguồn CC0 và cách cài như tools/make-player.py (xem characters/NGUON.md):
    python3 make-crowd.py --assets=<dir> --anims=<file.gltf> --out=<thư mục godot> [--only=tên]
Mỗi người có ba bản lưới (gần, vừa, xa); động tác nướng thành ma trận xương, scripts/crowd.gd uốn lưới trong shader.
"""
import bpy, addon_utils, sys, os, math, importlib, json
import numpy as np
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree
import bmesh
from PIL import Image, ImageFilter

ARG = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
S, ANIM, OUT = ARG["assets"].rstrip("/") + "/", ARG["anims"], os.path.abspath(ARG["out"]) + "/"
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
P = "bl_ext.user_default.mpfb.services."
HS = importlib.import_module(P + "humanservice").HumanService

NAVY, BLACK = (38, 50, 74), (36, 37, 44)
# age: 0,1875 = trẻ em, 0,5 = thanh niên, 1 = già. bottom: màu quần (None = giữ quần bò trong ảnh).
CAST = {
    "nam_tre": dict(g=1, age=.5, w=.47, h=.55, skin="young_asian_male", suit="male_casualsuit06", hair="short04", shoes="shoes05"),
    "nam_so_mi": dict(g=1, age=.72, w=.62, h=.5, skin="middleage_asian_male", suit="male_casualsuit03", hair="short02", shoes="shoes01", bottom=(62, 60, 58)),
    "nu_tre": dict(g=0, age=.5, w=.42, h=.62, skin="young_asian_female", suit="female_casualsuit01", hair="long01", shoes="shoes05"),
    "nu_vay": dict(g=0, age=.58, w=.47, h=.6, skin="young_asian_female", suit="female_elegantsuit01", hair="bob01", shoes="shoes03"),
    "co_cho": dict(g=0, age=.78, w=.66, h=.52, skin="middleage_asian_female", suit="female_casualsuit01", hair="braid01", shoes="shoes03", bottom=(58, 50, 52), hat=1),
    "hs_nam": dict(g=1, age=.38, w=.42, h=.64, skin="young_asian_male", suit="male_casualsuit06", hair="short04", shoes="shoes05", bottom=BLACK, bag=1),
    "hs_nu": dict(g=0, age=.38, w=.42, h=.64, skin="young_asian_female", suit="female_casualsuit01", hair="ponytail01", shoes="shoes05", bottom=BLACK, bag=1),
    "be_nam": dict(g=1, age=.24, w=.5, h=.5, skin="young_asian_male", suit="male_casualsuit06", hair="short04", shoes="shoes05", bottom=NAVY, bag=1, scarf=1),
    "be_nu": dict(g=0, age=.24, w=.5, h=.5, skin="young_asian_female", suit="female_casualsuit01", hair="ponytail01", shoes="shoes05", bottom=NAVY, bag=1, scarf=1),
}
CLIPS = {"dung": "Idle_Loop", "noi": "Idle_Talking_Loop", "di": "Walk_Loop"}
LODS = [dict(da=2700, ao=2100, toc=900, giay=500, may=120, mat=172), dict(da=620, ao=560, toc=260, giay=130, mat=60), dict(da=130, ao=150, toc=60, giay=36)]

def find_png(d, *skip):
    return os.path.join(d, [x for x in sorted(os.listdir(d)) if x.endswith("diffuse.png") or (x.endswith(".png") and not any(s in x for s in ("_ao", "normal")) and "diffuse" in x)][0])

def box(name, verts, faces, color_uv, bone):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.uv_layers.new()
    for l in me.uv_layers[0].data:
        l.uv = color_uv
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.vertex_groups.new(name=bone).add(range(len(verts)), 1.0, "REPLACE")
    return o

def atlas(c):
    A = np.zeros((1024, 1024, 4), np.uint8)
    def put(im, x, y, n):
        A[y:y + n, x:x + n] = np.asarray(im.convert("RGBA").resize((n, n), Image.LANCZOS))
    d = S + "skins/" + c["skin"] + "/"
    sk = Image.open(d + [x for x in os.listdir(d) if x.endswith(".png")][0]).convert("RGB")
    a = np.asarray(sk.resize((512, 512), Image.LANCZOS)).astype(np.float32) * (0.95, 0.88, 0.81)
    A[:512, :512, :3], A[:512, :512, 3] = np.clip(a, 0, 255), 255
    d = S + "clothes/" + c["suit"] + "/" + c["suit"]
    im = np.asarray(Image.open(d + "_diffuse.png").convert("RGB").resize((512, 512), Image.LANCZOS)).astype(np.float32)
    ao = np.asarray(Image.open(d + "_ao.png").convert("L").resize((512, 512), Image.LANCZOS)).astype(np.float32)[..., None] / 255
    yy, xx = np.mgrid[0:512, 0:512] / 512.0
    if c["suit"] == "male_casualsuit06":
        shirt = yy < 0.43
    elif c["suit"] == "female_casualsuit01":
        shirt = (yy < 0.435) | ((xx > 0.75) & (yy > 0.5)) | (xx > 0.77)
    elif c["suit"] == "male_casualsuit03":  # quần bò xanh, áo sọc đỏ: ô nào gần màu nào hơn thì thuộc phần đó
        soft = lambda m: np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7))).astype(int)
        shirt = soft(im[..., 0] > im[..., 2] + 10) > soft(im[..., 2] > im[..., 0] + 6)
    else:  # váy công sở: ô trên là chân váy
        shirt = ~((yy < 0.565) & (xx < 0.815))
    im = np.where(shirt[..., None], 222.0, im)
    if c["suit"] == "female_elegantsuit01":
        im = np.where(shirt[..., None], im, np.array((52, 56, 66), np.float32))
    elif c.get("bottom"):
        lum = im.mean(-1, keepdims=True)
        m = lum[~shirt].mean()
        im = np.where(shirt[..., None], im, np.array(c["bottom"], np.float32) * (0.75 + 0.25 * np.minimum(lum / m, 1.6)))
    else:
        im = np.where(shirt[..., None], im, im * 0.75)
    im = im * (0.4 + 0.6 * ao)
    A[:512, 512:, :3], A[:512, 512:, 3] = np.clip(im, 0, 255), shirt * 255
    h = Image.open(find_png(S + "hair/" + c["hair"])).convert("RGBA").resize((512, 512), Image.LANCZOS)
    r = np.asarray(h).astype(np.float32)
    lum = r[..., :3].mean(-1, keepdims=True)
    solid = r[..., 3] > 128
    lum = np.where(solid[..., None], lum, lum[solid].mean())
    r[..., :3] = np.array((34, 28, 26), np.float32) * np.clip(lum / lum[solid].mean(), 0.45, 2.2)
    A[512:, :512] = np.clip(r, 0, 255)
    put(Image.open(S + "clothes/" + c["shoes"] + "/" + c["shoes"] + "_diffuse.png").convert("RGB"), 512, 512, 256)
    put(Image.open(S + "eyes/materials/brown_eye.png").convert("RGB"), 768, 512, 128)
    A[640:768, 768:896] = np.asarray(Image.open(S + "eyebrows/eyebrow001/eyebrow001.png").convert("RGBA").resize((128, 128), Image.LANCZOS))
    # Ô màu trơn: nón lá, khăn quàng, cặp sách (cặp nhận màu theo từng người).
    for i, (col, al) in enumerate([((214, 196, 146), 0), ((198, 38, 31), 0), ((90, 90, 96), 0), ((60, 60, 66), 0)]):
        A[900:940, 520 + i * 60:560 + i * 60] = (*col, al)
    return Image.fromarray(A, "RGBA")

def cell(i):
    return ((540 + i * 60) / 1024, 1 - 920 / 1024)

REGION = {"da": (0, 0, .5), "ao": (.5, 0, .5), "toc": (0, .5, .5), "giay": (.5, .5, .25), "mat": (.75, .5, .125), "may": (.75, .625, .125)}

bin_ = bytearray()
info = {"people": {}, "bones": []}
rows = []

def keep(arr):
    off = len(bin_)
    b = arr.tobytes()
    bin_.extend(b)
    bin_.extend(b"\0" * (-len(bin_) % 4))
    return [off, len(b)]


MAP = {"pelvis": "DEF-hips", "spine_01": "DEF-spine.001", "spine_02": "DEF-spine.002", "spine_03": "DEF-spine.003", "neck_01": "DEF-neck", "head": "DEF-head"}
for s, U in (("l", "L"), ("r", "R")):
    MAP.update({f"clavicle_{s}": f"DEF-shoulder.{U}", f"upperarm_{s}": f"DEF-upper_arm.{U}", f"lowerarm_{s}": f"DEF-forearm.{U}", f"hand_{s}": f"DEF-hand.{U}",
                f"thigh_{s}": f"DEF-thigh.{U}", f"calf_{s}": f"DEF-shin.{U}", f"foot_{s}": f"DEF-foot.{U}", f"ball_{s}": f"DEF-toe.{U}"})
CHAINS = [c for s in "lr" for c in ([f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}", f"middle_01_{s}"], [f"thigh_{s}", f"calf_{s}", f"foot_{s}"])]
FINGER = {"middle_01_l": "DEF-f_middle.01.L", "middle_01_r": "DEF-f_middle.01.R"}


def rot_of(o, m):
    return (o.matrix_world @ m).to_quaternion()


def wire(o, a, b):
    return (o.matrix_world @ o.data.bones[b].head_local - o.matrix_world @ o.data.bones[a].head_local).normalized()


def only(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


def bake_mesh(o, bones):
    only(o)
    if o.data.shape_keys:
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    for md in list(o.modifiers):
        if md.type != "ARMATURE":
            bpy.ops.object.modifier_move_to_index(modifier=md.name, index=0)
            bpy.ops.object.modifier_apply(modifier=md.name)
        else:
            o.modifiers.remove(md)
    for g in list(o.vertex_groups):
        if g.name not in bones:
            o.vertex_groups.remove(g)


def extras(c, rig, objs):
    """Nón lá, khăn quàng đỏ, cặp sách: khối nhỏ gắn vào xương đầu hoặc ngực."""
    out = []
    head = objs["toc"].data.vertices
    hs = np.array([v.co[:] for v in head])
    if c.get("hat"):
        top, n = hs[:, 2].max(), 16
        cx, cy = 0.0, (hs[hs[:, 2] > top - 0.08][:, 1]).mean()
        v = [(cx, cy, top + 0.12)] + [(cx + 0.23 * math.cos(2 * math.pi * i / n), cy + 0.23 * math.sin(2 * math.pi * i / n), top - 0.095) for i in range(n)]
        out.append(box("non", v, [(0, i + 1, (i + 1) % n + 1) for i in range(n)], cell(0), "head"))
    vs = np.array([v.co[:] for v in objs["ao"].data.vertices])
    neck = (rig.matrix_world @ rig.data.bones["neck_01"].head_local)
    chest = (rig.matrix_world @ rig.data.bones["spine_03"].head_local)
    k = neck.z / 1.45
    tree = BVHTree.FromPolygons([v.co for v in objs["ao"].data.vertices], [p.vertices for p in objs["ao"].data.polygons])
    def skin_y(x, z, front):
        h = tree.ray_cast(Vector((x, -1.0 if front else 1.0, z)), Vector((0, 1.0 if front else -1.0, 0)))[0]
        return h.y if h else (neck.y - 0.1 if front else neck.y + 0.1)
    if c.get("bag"):
        z1, z0, wd, dp = neck.z - 0.05 * k, neck.z - 0.40 * k, 0.135 * k, 0.12 * k
        yb = max(skin_y(0, (z0 + z1) / 2, False), skin_y(0, z1 - 0.05, False), skin_y(0, z0 + 0.03, False)) - 0.005
        v, f, n = [], [], 6
        for iz in range(n):
            t = iz / (n - 1)
            r = 0.72 + 0.28 * math.sin(math.pi * min(1, max(0, 0.12 + t * 0.8)))
            z = z0 + (z1 - z0) * t
            for x, y in ((-1, 0), (1, 0), (1, .6), (.7, 1), (-.7, 1), (-1, .6)):
                v.append((x * wd * r, yb + y * dp * r, z))
        for iz in range(n - 1):
            for j in range(6):
                a, b = iz * 6 + j, iz * 6 + (j + 1) % 6
                f.append((a, b, b + 6, a + 6))
        f += [tuple(range(5, -1, -1)), tuple(range((n - 1) * 6, n * 6))]
        out.append(box("cap", v, f, cell(2), "spine_03"))
        for sx in (-1, 1):  # quai cặp men theo vai áo
            x, pts = sx * 0.088 * k, []
            for z in np.linspace(z0 + 0.10 * k, z1 + 0.005, 7):
                pts.append((x, skin_y(x, z, True) - 0.007, z))
            top = tree.ray_cast(Vector((x, neck.y + 0.01, 2.5)), Vector((0, 0, -1)))[0]
            pts += [(x, neck.y - 0.03, top.z + 0.006), (x, neck.y + 0.04, top.z + 0.004), (x, yb + 0.03, z1 - 0.01)]
            v, f = [], []
            for p in pts:
                v += [(p[0] - 0.016 * k, p[1], p[2]), (p[0] + 0.016 * k, p[1], p[2])]
            for i in range(len(pts) - 1):
                f.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
            out.append(box("quai", v, f, cell(3), "spine_03"))
    if c.get("scarf"):
        n, v, f = 12, [], []
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n
            ring.append((math.sin(a), -math.cos(a)))
        z = neck.z + 0.01
        for x, y in ring:
            v += [(x * 0.072 * k, neck.y - 0.008 + y * 0.066 * k, z + 0.028 * k - 0.02 * k * max(0, -y)), (x * 0.088 * k, neck.y - 0.008 + y * 0.092 * k, z - 0.018 * k - 0.03 * k * max(0, -y))]
        for i in range(n):
            a, b = 2 * i, 2 * ((i + 1) % n)
            f.append((a, b, b + 1, a + 1))
        for sx in (-1, 1):
            b0 = len(v)
            zz = neck.z - 0.035 * k
            for x, dz in ((0.0, 0.0), (0.062, -0.17), (0.03, -0.2)):
                v.append((sx * x * k, skin_y(sx * x * k, zz + dz * k, True) - 0.022, zz + dz * k))
            f.append((b0, b0 + 1, b0 + 2))
        out.append(box("khan", v, f, cell(1), "spine_03"))
    return out


def build(name, c):
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.armatures, bpy.data.actions):
        for o in list(coll):
            coll.remove(o)
    body = HS.create_human(macro_detail_dict={"gender": float(c["g"]), "age": c["age"], "muscle": .5, "weight": c["w"], "proportions": .65, "height": c["h"],
                                              "cupsize": .4, "firmness": .5, "race": {"asian": .9, "caucasian": .06, "african": .04}})
    rig = HS.add_builtin_rig(body, "game_engine")
    objs = {"da": body}
    for part, path, kind in (("mat", "eyes/low-poly/low-poly", "Eyes"), ("may", "eyebrows/eyebrow001/eyebrow001", "Eyebrows"), ("toc", "hair/%s/%s" % ((c["hair"],) * 2), "Hair"),
                             ("ao", "clothes/%s/%s" % ((c["suit"],) * 2), "Clothes"), ("giay", "clothes/%s/%s" % ((c["shoes"],) * 2), "Clothes")):
        objs[part] = HS.add_mhclo_asset(S + path + ".mhclo", body, asset_type=kind, material_type="GAMEENGINE", subdiv_levels=0)
    bones = {b.name for b in rig.data.bones}
    for o in objs.values():
        bake_mesh(o, bones)
    # Bỏ da nằm dưới quần áo, giày.
    trees = [BVHTree.FromPolygons([v.co for v in objs[n].data.vertices], [p.vertices for p in objs[n].data.polygons]) for n in ("ao", "giay")]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    lim = rig.data.bones["neck_01"].head_local.z - 0.03
    hid = {v for v in bm.verts if v.co.z < lim and any(t.ray_cast(v.co - v.normal * .012, v.normal, .07)[0] is not None for t in trees)}
    for _ in range(2):
        hid = {v for v in hid if all(e.other_vert(v) in hid for e in v.link_edges)}
    bmesh.ops.delete(bm, geom=list(hid), context="VERTS")
    bm.to_mesh(body.data)
    bm.free()
    if c["suit"] != "female_elegantsuit01":  # tất nằm trong ống quần: cắt để không lòi ra ngoài vải
        hem = min(v.co.z for v in objs["ao"].data.vertices) + 0.015
        bm = bmesh.new()
        bm.from_mesh(objs["giay"].data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > hem + 0.02], context="VERTS")
        bm.to_mesh(objs["giay"].data)
        bm.free()
    for part, o in objs.items():  # đưa UV vào ô của mình trong ảnh chung
        x, y, k = REGION[part]
        for l in o.data.uv_layers.active.data:
            u, v = l.uv
            l.uv = (x + min(max(u, .002), .998) * k, 1 - (y + (1 - min(max(v, .002), .998)) * k))
    more = extras(c, rig, objs)
    order = [b.name for b in rig.data.bones if b.name in MAP]
    if not info["bones"]:
        info["bones"] = order
    idx = {b: i for i, b in enumerate(info["bones"])}
    low = min(v.co.z for v in objs["giay"].data.vertices)
    high = max(v.co.z for v in objs["toc"].data.vertices)
    lods = []
    for lv, want in enumerate(LODS):
        V, N, UV, C, BI, BW, F = [], [], [], [], [], [], []
        base = 0
        for part, o in list(objs.items()) + [(m.name.split(".")[0], m) for m in more]:
            if part in REGION and part not in want or (lv == 2 and part == "quai"):
                continue
            d = o.copy()
            d.data = o.data.copy()
            bpy.context.collection.objects.link(d)
            tris = sum(len(p.vertices) - 2 for p in d.data.polygons)
            if part in want and tris > want[part]:
                only(d)
                md = d.modifiers.new("giam", "DECIMATE")
                md.ratio = want[part] / tris
                bpy.ops.object.modifier_apply(modifier=md.name)
            me = d.data
            me.calc_loop_triangles()
            nrm = me.corner_normals if part not in ("cap", "quai", "khan", "non") else None
            grp = {g.index: g.name for g in d.vertex_groups}
            seen = {}
            kind = {"ao": (255, 0, 0), "toc": (0, 255, 0), "may": (0, 255, 0), "cap": (0, 0, 255)}.get(part, (0, 0, 0))
            vn = me.vertex_normals
            for t in me.loop_triangles:
                tri = []
                for li, vi in zip(t.loops, t.vertices):
                    uv = me.uv_layers.active.data[li].uv
                    key = (vi, round(uv[0], 4), round(uv[1], 4))
                    if key not in seen:
                        seen[key] = base + len(seen)
                        co, no = me.vertices[vi].co, vn[vi].vector
                        w = {}
                        for g in me.vertices[vi].groups:
                            b = grp.get(g.group)
                            while b and b not in idx:  # ngón tay dồn về bàn tay
                                p = rig.data.bones[b].parent
                                b = p.name if p else None
                            if b:
                                w[idx[b]] = w.get(idx[b], 0) + g.weight
                        top = sorted(w.items(), key=lambda e: -e[1])[:4 if lv < 2 else 2] or [(0, 1.0)]
                        s_ = sum(e[1] for e in top) or 1.0
                        top += [(0, 0.0)] * (4 - len(top))
                        V.append((-co.x, co.z - low, co.y))  # Blender -> Godot, mặt nhìn về -Z
                        N.append((-no.x, no.z, no.y))
                        UV.append((uv[0], 1 - uv[1]))
                        C.append((*kind, 255))
                        BI.append([e[0] for e in top])
                        q = [int(round(255 * e[1] / s_)) for e in top]
                        q[0] += 255 - sum(q)
                        BW.append(q)
                    tri.append(seen[key])
                F += [tri[0], tri[2], tri[1]]  # Godot: mặt trước theo chiều kim đồng hồ
            base += len(seen)
            bpy.data.objects.remove(d)
        lods.append({"n": len(V), "tris": len(F) // 3, "v": keep(np.array(V, np.float32)), "nrm": keep(np.array(N, np.float32)), "uv": keep(np.array(UV, np.float32)),
                     "c": keep(np.array(C, np.uint8)), "bi": keep(np.array(BI, np.uint8)), "bw": keep(np.array(BW, np.uint8)), "f": keep(np.array(F, np.int32))})
    # Động tác -> ma trận da (tư thế gốc -> tư thế khung hình), hệ trục Godot.
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=ANIM)
    src = next(o for o in bpy.data.objects if o not in before and o.type == "ARMATURE")
    for t in list(src.animation_data.nla_tracks):
        src.animation_data.nla_tracks.remove(t)
    rt = {b: rot_of(rig, rig.data.bones[b].matrix_local) for b in order}
    rs = {b: rot_of(src, src.data.bones[MAP[b]].matrix_local) for b in order}
    al = {b: Quaternion() for b in order}
    for ch in CHAINS:
        for i in range(len(ch) - 1):
            al[ch[i]] = wire(rig, ch[i], ch[i + 1]).rotation_difference(wire(src, MAP.get(ch[i]), {**MAP, **FINGER}[ch[i + 1]]))
    hd = {b: rig.matrix_world @ rig.data.bones[b].head_local for b in order}
    hs = src.matrix_world @ src.data.bones["DEF-hips"].head_local
    ratio = hd["pelvis"].z / hs.z
    sole = [(v.co.copy(), max(((g.weight, objs["giay"].vertex_groups[g.group].name) for g in v.groups), default=(0, "foot_l"))[1]) for v in objs["giay"].data.vertices][::3]
    clips = {}
    speed = 0
    for clip, an in CLIPS.items():
        act = next(a for a in bpy.data.actions if a.name.startswith(an))
        src.animation_data.action = act
        if act.slots:
            src.animation_data.action_slot = act.slots[0]
        f0, f1 = (int(round(x)) for x in act.frame_range)
        step = 1 if clip == "di" else 2  # đứng, nói chuyện: 15 hình/giây là đủ
        frames, feet = [], []
        for f in range(f0, f1, step):
            bpy.context.scene.frame_set(f)
            R = {b: rot_of(src, src.pose.bones[MAP[b]].matrix) @ rs[b].inverted() @ al[b] @ rt[b] for b in order}
            hip = ((src.matrix_world @ src.pose.bones["DEF-hips"].matrix).translation - hs) * ratio
            for sd, sg in (("l", 1), ("r", -1)):
                q = Quaternion((0, 1, 0), math.radians((6 if clip == "di" else 11) * sg))
                for b in ("upperarm_", "lowerarm_", "hand_"):
                    R[b + sd] = q @ R[b + sd]
                if clip != "di":
                    q = Quaternion((0, 1, 0), math.radians(5 * sg))
                    for b in ("thigh_", "calf_", "foot_", "ball_"):
                        R[b + sd] = (q if b[0] in "tc" else Quaternion()) @ rt[b + sd]
            if clip != "di":
                hip = Vector((0, 0, 0))
                for b in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r"):
                    R[b] = R[b].slerp(rt[b], 0.7 if clip == "dung" else 0.45)
            pos, D = {}, {}
            for b in order:
                D[b] = R[b] @ rt[b].inverted()
                par = rig.data.bones[b].parent.name
                pos[b] = hd[b] + hip if par not in D else pos[par] + D[par] @ (hd[b] - hd[par])
            frames.append((D, pos))
            feet.append(([pos["ball_l"][:], pos["ball_r"][:]], min((pos[b] + D[b] @ (co - hd[b])).z for co, b in sole if b in D)))
        drop = min(e[1] for e in feet) - low
        start = len(rows)
        for D, pos in frames:
            row = []
            for b in info["bones"]:
                m = D[b].to_matrix()
                t = pos[b] - m @ hd[b] - Vector((0, 0, drop))
                # Đổi trục: G = K·B, K: (x,y,z) -> (-x, z - low, y)
                K = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)
                mg = K @ np.array(m) @ K.T
                tg = K @ np.array(t) + (np.eye(3) - mg) @ np.array([0, -low, 0])
                row += [[*mg[i], tg[i]] for i in range(3)]
            rows.append(row)
        clips[clip] = [start, len(frames), round(30 / step / len(frames), 4)]  # hàng đầu, số hình, vòng/giây
        if clip == "di":
            ft = np.array([e[0] for e in feet])
            v = np.diff(ft[:, :, 1], axis=0) * 30
            speed = float(np.median(v[ft[:-1, :, 2] < ft[:, :, 2].min() + .02]))
    atlas(c).save(OUT + "characters/crowd_%s.webp" % name, quality=88, method=4, exact=True)
    info["people"][name] = {"height": round(high - low, 2), "speed": round(speed, 2), "pupil": bool(c.get("bag")), "clips": clips, "lods": lods}

if __name__ == "__main__":  # tools/make-bathers.py dùng lại các hàm ở trên
    names = [n for n in CAST if n in ARG.get("only", n).split(",")]
    for name in names:
        build(name, CAST[name])
    W = len(info["bones"]) * 3
    M = np.array(rows, np.float32).reshape(-1, W, 4)
    info["matrix"] = {"width": W, "height": len(M), "data": keep(M)}
    os.makedirs(OUT + "data", exist_ok=True)
    open(OUT + "data/crowd.u8", "wb").write(bin_)
    json.dump(info, open(OUT + "data/crowd.json", "w"), separators=(",", ":"))
    print("WROTE", len(bin_), M.shape, json.dumps({k: [v["speed"], v["height"], [l["tris"] for l in v["lods"]]] for k, v in info["people"].items()}))
