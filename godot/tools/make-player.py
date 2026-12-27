"""Dựng nhân vật người chơi (characters/player.glb).

Cần: Python 3.13 + `pip install bpy pillow numpy`, tiện ích MPFB (github.com/makehumancommunity/mpfb2) đặt trong
extensions/user_default/mpfb của Blender, gói "legacy-mh_system_CC0.zip" (MakeHuman system assets, CC0) giải nén ở --assets,
gói "legacy-community_hair_pack1_CC0.zip" (CC0) ở --hair,
và glTF của Universal Animation Library (Quaternius, CC0) ở --anims.
    python3 make-player.py --assets=<dir> --hair=<dir> --anims=<file.gltf> --out=<player.glb>
"""
import bpy, addon_utils, sys, os, math, importlib, json
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from PIL import Image, ImageDraw, ImageFilter

ARG = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
HAIR = ARG["hair"].rstrip("/")
S, ANIM, OUT = ARG["assets"].rstrip("/") + "/", ARG["anims"], os.path.abspath(ARG["out"])
TMP = ARG.get("tmp", "/tmp/player-tex/")
os.makedirs(TMP, exist_ok=True)

addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
P = "bl_ext.user_default.mpfb.services."
HS = importlib.import_module(P + "humanservice").HumanService
TS = importlib.import_module(P + "targetservice").TargetService
ES = importlib.import_module(P + "exportservice").ExportService
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)

# ---------- hình người ----------
# Thanh niên Việt khoảng 25 tuổi, cao ~1,72 m, dáng gọn. Khuôn mặt chung, không theo người thật nào.
MACRO = {"gender": 1.0, "age": 0.5, "muscle": 0.62, "weight": 0.47, "proportions": 0.8, "height": 0.57, "cupsize": 0.5,
         "firmness": 0.5, "race": {"asian": 0.85, "caucasian": 0.1, "african": 0.05}}
FACE = {"eyes/%s-eye-height%d-incr" % (s, i): 0.4 for s in "lr" for i in (1, 2, 3)}  # mắt mở hơn, mày và khóe miệng bớt nghiêm
FACE.update({"eyebrows/eyebrows-angle-up": 0.4, "eyebrows/eyebrows-trans-up": 0.35, "mouth/mouth-angles-up": 0.3, "head/head-oval": 0.35,
             "torso/measure-shoulder-dist-decr": 0.6})
TS_DIR = os.path.join(os.path.dirname(importlib.import_module(P + "targetservice").__file__), "..", "data", "targets")
body = HS.create_human(macro_detail_dict=MACRO)
for t, w in FACE.items():
    TS.load_target(body, os.path.join(TS_DIR, t + ".target.gz"), weight=w, name=os.path.basename(t))
rig = HS.add_builtin_rig(body, "game_engine")
HS.set_character_skin(S + "skins/young_asian_male/young_asian_male.mhmat", body, skin_type="GAMEENGINE")
PARTS = [("eyes/low-poly/low-poly", "Eyes", "mat"), ("eyebrows/eyebrow001/eyebrow001", "Eyebrows", "long_may"),
         ("eyelashes/eyelashes01/eyelashes01", "Eyelashes", "long_mi"), (HAIR + "/hair_05/hair_05", "Hair", "toc"),
         ("clothes/male_casualsuit06/male_casualsuit06", "Clothes", "quan_ao"), ("clothes/shoes06/shoes06", "Clothes", "giay")]
objs = {"da": body}
for path, kind, name in PARTS:
    objs[name] = HS.add_mhclo_asset((path if path[0] == "/" else S + path) + ".mhclo", body, asset_type=kind, material_type="GAMEENGINE", subdiv_levels=0)

# ---------- ảnh ----------
def tex(src, size):
    im = Image.open(S + src)
    im = im.convert("RGBA" if "A" in im.getbands() else "RGB")
    return im.resize((size, size), Image.LANCZOS)

def mul(im, c):
    a = np.asarray(im).astype(np.float32)
    a[..., :3] *= np.array(c, np.float32)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), im.mode)

skin = mul(tex("skins/young_asian_male/young_lightskinned_male_diffuse3.png", 2048), (0.97, 0.90, 0.84))
k = 2048 / 196.0  # phần thân dưới quần áo không bao giờ thấy: tô phẳng
patch = Image.new("L", skin.size, 0)
ImageDraw.Draw(patch).rectangle([int(24 * k), int(95 * k), int(122 * k), int(166 * k)], fill=255)
skin.paste(Image.new("RGB", skin.size, (190, 146, 112)), (0, 0), patch)

cloth = tex("clothes/male_casualsuit06/male_casualsuit06_diffuse.png", 2048).convert("RGB")
ao = tex("clothes/male_casualsuit06/male_casualsuit06_ao.png", 2048).convert("L")
a = np.asarray(cloth).copy()
row = np.arange(2048)[:, None] * np.ones((1, 2048), int)
shirt = row < int(84 / 196 * 2048)  # nửa trên ảnh là áo: áo thun trơn (bỏ hình in có sẵn), dưới là quần bò
rng = np.random.default_rng(3)
weave = rng.normal(0, 2.2, (2048, 2048, 1))
weave += 2.0 * (np.arange(2048)[None, :, None] % 4 < 2)
SHIRT = np.array([int(ARG.get("shirt", "46606b")[i:i + 2], 16) for i in (0, 2, 4)], np.float32)
a[shirt] = np.clip(SHIRT + weave, 0, 255)[shirt].astype(np.uint8)
a = a.astype(np.float32) * (0.35 + 0.65 * np.asarray(ao, np.float32)[..., None] / 255.0)
j = a[~shirt]
a[~shirt] = (j - j.mean(0)) * 0.6 + j.mean(0) * 0.72  # quần bò sẫm, bớt vệt bạc
cloth = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

TEX = {"da": skin, "quan_ao": cloth, "giay": tex("clothes/shoes06/shoes06_diffuse.png", 1024).convert("RGB"),
       "mat": tex("eyes/materials/brown_eye.png", 512)}
for path, kind, name in PARTS:
    if name in ("long_may", "long_mi"):
        d = os.path.dirname(path if path[0] == "/" else S + path)
        f = [x for x in os.listdir(d) if x.endswith(".png") and "normal" not in x][0]
        im = tex(os.path.relpath(os.path.join(d, f), S), 512).convert("RGBA")
        # Nền trong suốt lấy màu tóc để mép không bị viền trắng.
        r = np.asarray(im).copy()
        solid = r[..., 3] > 128
        r[~solid, :3] = r[solid][:, :3].mean(0)
        TEX[name] = Image.fromarray(r, "RGBA")
# Tóc: sợi đen chạy dọc lọn, tọa độ ảnh tự đặt theo đầu (xem dưới).
st = rng.normal(0, 1, (1, 1024)).repeat(1024, 0)
st = st * 0.7 + np.asarray(Image.fromarray(rng.normal(0, 1, (16, 1024)).astype(np.float32)).resize((1024, 1024), Image.BICUBIC)) * 0.9
TEX["toc"] = Image.fromarray(np.clip(np.array([31, 26, 24], np.float32) * (1 + 0.42 * st[..., None]), 4, 90).astype(np.uint8))
nrm = tex("clothes/male_casualsuit06/male_casualsuit06_normal.png", 1024).convert("RGB")
nrm.save(TMP + "quan_ao_n.png")

ROUGH = {"da": 0.55, "quan_ao": 0.92, "giay": 0.7, "mat": 0.12, "toc": 0.48, "long_may": 0.8, "long_mi": 0.8}
for name, o in objs.items():
    TEX[name].save(TMP + name + ".png")
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = ROUGH[name]
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(TMP + name + ".png")
    nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    if name == "toc":  # chân lọn tối hơn ngọn (màu đỉnh)
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type, mx.blend_type = "RGBA", "MULTIPLY"
        mx.inputs["Factor"].default_value = 1.0
        nt.links.new(t.outputs["Color"], mx.inputs["A"])
        nt.links.new(vc.outputs["Color"], mx.inputs["B"])
        nt.links.new(mx.outputs["Result"], bsdf.inputs["Base Color"])
    if name in ("long_may", "long_mi"):
        nt.links.new(t.outputs["Alpha"], bsdf.inputs["Alpha"])
    if name == "quan_ao":
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(TMP + "quan_ao_n.png")
        n.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(n.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    o.data.materials.clear()
    o.data.materials.append(m)
    o.name = name

# ---------- nướng dáng: bỏ phần da bị áo quần che, bỏ khối phụ ----------
for name, o in objs.items():
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    if o.data.shape_keys:
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    for md in list(o.modifiers):
        if md.type == "ARMATURE":
            continue
        bpy.ops.object.modifier_move_to_index(modifier=md.name, index=0)
        bpy.ops.object.modifier_apply(modifier=md.name)
    bones = {b.name for b in rig.data.bones}
    for g in list(o.vertex_groups):
        if g.name not in bones:
            o.vertex_groups.remove(g)
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    print("MESH", name, len(o.data.vertices), sum(len(p.vertices) - 2 for p in o.data.polygons))

# Da nằm dưới áo quần giày (tia theo pháp tuyến gặp vải trong 5 cm) thì cắt bỏ, chừa viền 2 vòng ở cổ, tay áo.
import bmesh
from mathutils.bvhtree import BVHTree
covers = []
for n in ("quan_ao", "giay"):
    me = objs[n].data
    covers.append(BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons]))
bm = bmesh.new()
bm.from_mesh(body.data)
bm.normal_update()
hid = set()
for v in bm.verts:
    if v.co.z < 1.40 and any(t.ray_cast(v.co - v.normal * 0.012, v.normal, 0.07)[0] is not None for t in covers):
        hid.add(v)
for _ in range(2):
    hid = {v for v in hid if all(e.other_vert(v) in hid for e in v.link_edges)}
bmesh.ops.delete(bm, geom=list(hid), context="VERTS")
bm.to_mesh(body.data)
bm.free()
print("DA CON", len(body.data.vertices))

# Tóc: UV quét quanh đầu cho sợi chạy từ xoáy tỏa ra; kẽ giữa các lọn tối lại.
hm = objs["toc"].data
hc = np.array([v.co[:] for v in hm.vertices])
mid = (hc.min(0) + hc.max(0)) / 2 + np.array([0, 0.01, -0.01])
rel = hc - mid
rad = np.linalg.norm(rel, axis=1)
dirs = rel / rad[:, None]
near = dirs @ dirs.T > math.cos(math.radians(11))
top = np.array([rad[n].max() for n in near])
depth = np.clip((top - rad) / 0.028, 0, 1)
shade = 1.0 - 0.72 * depth
col = hm.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
for i_, c in enumerate(shade):
    col.data[i_].color = (c, c, c, 1)
uv = hm.uv_layers.active or hm.uv_layers.new()
for p in hm.polygons:
    cen = rel[list(p.vertices)].mean(0)
    base = math.atan2(cen[0], -cen[1])
    for li, vi in zip(p.loop_indices, p.vertices):
        r_ = rel[vi]
        ang = math.atan2(r_[0], -r_[1])
        ang = base + (ang - base + math.pi) % (2 * math.pi) - math.pi
        uv.data[li].uv = (ang * 0.8, r_[2] * 3 + math.hypot(r_[0], r_[1]) * 3)

low = min((o.matrix_world @ v.co).z for o in objs.values() for v in o.data.vertices)
high = max((o.matrix_world @ v.co).z for o in objs.values() for v in o.data.vertices)
print("HEIGHT", round(low, 3), round(high, 3))

# ---------- động tác: chuyển từ xương Quaternius sang xương nhân vật ----------
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=ANIM)
new = [o for o in bpy.data.objects if o not in before]
src = next(o for o in new if o.type == "ARMATURE")
MAP = {"pelvis": "DEF-hips", "spine_01": "DEF-spine.001", "spine_02": "DEF-spine.002", "spine_03": "DEF-spine.003", "neck_01": "DEF-neck", "head": "DEF-head"}
for s, S2 in (("l", "L"), ("r", "R")):
    MAP.update({f"clavicle_{s}": f"DEF-shoulder.{S2}", f"upperarm_{s}": f"DEF-upper_arm.{S2}", f"lowerarm_{s}": f"DEF-forearm.{S2}",
                f"hand_{s}": f"DEF-hand.{S2}", f"thigh_{s}": f"DEF-thigh.{S2}", f"calf_{s}": f"DEF-shin.{S2}", f"foot_{s}": f"DEF-foot.{S2}", f"ball_{s}": f"DEF-toe.{S2}"})
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        for i in (1, 2, 3):
            MAP[f"{f}_0{i}_{s}"] = f"DEF-{'' if f == 'thumb' else 'f_'}{f}.0{i}.{S2}"
ALIGN = ("upperarm", "lowerarm", "hand", "thigh", "calf", "index", "middle", "ring", "pinky", "thumb")

def wrot(o, m):
    return (o.matrix_world @ m).to_quaternion()

def direction(o, names, i):  # hướng xương = từ khớp này tới khớp kế
    b = o.data.bones[names[i]]
    nxt = o.data.bones[names[i + 1]] if i + 1 < len(names) else None
    p = o.matrix_world @ b.head_local
    if nxt:
        return ((o.matrix_world @ nxt.head_local) - p).normalized()
    q = o.data.bones[names[i - 1]]
    return (p - (o.matrix_world @ q.head_local)).normalized()

chains = []
for s in "lr":
    chains += [[f"upperarm_{s}", f"lowerarm_{s}", f"hand_{s}", f"middle_01_{s}"], [f"thigh_{s}", f"calf_{s}", f"foot_{s}"]]
    chains += [[f"{f}_0{i}_{s}" for i in (1, 2, 3)] for f in ("index", "middle", "ring", "pinky", "thumb")]
A = {b: Quaternion() for b in MAP}
for c in chains:
    n = len(c) if c[0][:3] not in ("upp", "thi") else len(c) - 1
    for i in range(n):
        if c[i].startswith(ALIGN):
            A[c[i]] = direction(rig, c, i).rotation_difference(direction(src, [MAP[x] for x in c], i))
order = [b.name for b in rig.data.bones if b.name in MAP]  # cha luôn đứng trước con
rest_t = {b: wrot(rig, rig.data.bones[b].matrix_local) for b in order}
rest_s = {b: wrot(src, src.data.bones[MAP[b]].matrix_local) for b in order}
hip_t = (rig.matrix_world @ rig.data.bones["pelvis"].head_local)
hip_s = (src.matrix_world @ src.data.bones["DEF-hips"].head_local)
ratio = hip_t.z / hip_s.z
print("RATIO", ratio, "facing", direction(rig, ["foot_l", "ball_l"], 0), direction(src, ["DEF-foot.L", "DEF-toe.L"], 0))
CLIPS = {k: v for k, v in {"dung": "Idle_Loop", "di": "Walk_Loop", "chay_cham": "Jog_Fwd_Loop", "chay": "Sprint_Loop", "nhay": "Jump_Start", "roi": "Jump_Loop",
         "tiep_dat": "Jump_Land", "boi_dung": "Swim_Idle_Loop", "boi": "Swim_Fwd_Loop"}.items() if k in ARG.get("clips", k).split(",")}
STRIDE_MIX = {"chay_cham": (float(ARG.get("jog", 0.42)), 0.17), "chay": (float(ARG.get("run", 0.7)), 0.16)}  # tỉ lệ nhịp chạy, lệch pha
RELAX = {"dung": (0, 11, 0.55), "di": (1.5, 4, 0.5), "chay_cham": (0, 0, 0.15)}  # độ khép chân, độ khép tay, độ mở bàn tay
scene = bpy.context.scene
scene.render.fps = 30
if not src.animation_data:
    src.animation_data_create()
for t in list(src.animation_data.nla_tracks):
    src.animation_data.nla_tracks.remove(t)
rig.animation_data_create()
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"
info = {}
for out, name in CLIPS.items():
    act = next(a for a in bpy.data.actions if a.name == name or a.name.startswith(name + "_") and "RM" not in a.name)
    src.animation_data.action = act
    if act.slots:
        src.animation_data.action_slot = act.slots[0]
    f0, f1 = (int(round(x)) for x in act.frame_range)
    frames = []
    for f in range(f0, f1 + 1):
        scene.frame_set(f)
        rot = {b: wrot(src, src.pose.bones[MAP[b]].matrix) @ rest_s[b].inverted() @ A[b] @ rest_t[b] for b in order}
        hip = ((src.matrix_world @ src.pose.bones["DEF-hips"].matrix).translation - hip_s) * ratio
        # Dáng thường ngày: bớt dạng chân, khép tay, thả lỏng nắm tay (bản gốc đứng kiểu thủ thế).
        leg, arm, loose = RELAX.get(out, (0, 0, 0))
        for sd, sg in (("l", 1), ("r", -1)):
            ql = Quaternion((0, 1, 0), math.radians(leg * sg))
            for b in ("thigh_", "calf_"):
                rot[b + sd] = ql @ rot[b + sd]
            qa = Quaternion((0, 1, 0), math.radians(arm * sg))
            for b in [x for x in order if x.endswith("_" + sd) and x[:4] in ("uppe", "lowe", "hand", "inde", "midd", "ring", "pink", "thum")]:
                rot[b] = qa @ rot[b]
            hq = rot["hand_" + sd] @ rest_t["hand_" + sd].inverted()
            for b in [x for x in order if x.endswith("_" + sd) and x[:4] in ("inde", "midd", "ring", "pink", "thum")]:
                rot[b] = rot[b].slerp(hq @ rest_t[b], loose)
        if out == "dung":  # đứng thẳng thoải mái, chỉ giữ nhịp thở và tay của bản gốc
            for b in order:
                if b.startswith(("thigh", "calf", "foot", "ball")):
                    turn = Quaternion((0, 1, 0), math.radians((6.0 if b[:4] in ("thig", "calf") else 0) * (1 if b[-1] == "l" else -1)))
                    rot[b] = turn @ rest_t[b]
                elif b.startswith(("pelvis", "spine", "neck", "head", "clavicle")):
                    rot[b] = rot[b].slerp(rest_t[b], 0.75)
            hip = Vector((0, 0, hip.z * 0.0))
        frames.append((rot, hip))
    # Nhịp chạy gốc sải rất dài (chân khớp đất ở 7,3 và 11 m/s). Trộn chân với nhịp đi cùng pha để sải vừa với 4,2 và 8,5 m/s.
    if out == "di":
        walk = frames[:-1]
    if out in STRIDE_MIX:
        w, shift = STRIDE_MIX[out]
        for i, (rot, hip) in enumerate(frames):
            x = ((i / (len(frames) - 1) + shift) % 1.0) * len(walk)
            r0, h0 = walk[int(x) % len(walk)]
            r1, h1 = walk[(int(x) + 1) % len(walk)]
            for b in order:
                if b.startswith(("thigh", "calf", "foot", "ball")):
                    rot[b] = r0[b].slerp(r1[b], x % 1.0).slerp(rot[b], w)
                elif out == "chay_cham":  # chạy nhỏ thì thân đứng hơn chạy nhanh
                    rot[b] = r0[b].slerp(r1[b], x % 1.0).slerp(rot[b], 0.62)
            frames[i] = (rot, h0.lerp(h1, x % 1.0).lerp(hip, w))
    na = bpy.data.actions.new(out)
    rig.animation_data.action = na
    prev = {}
    ground = []
    feet = []
    keys = []
    for i, (rot, hip) in enumerate(frames):
        for b in order:
            par = rig.data.bones[b].parent.name
            if par in rot:
                q = (rot[par] @ rest_t[par].inverted() @ rest_t[b]).inverted() @ rot[b]
            else:
                q = rest_t[b].inverted() @ rot[b]
            if b in prev and prev[b].dot(q) < 0:
                q = -q
            prev[b] = q
            rig.pose.bones[b].rotation_quaternion = q
        rig.pose.bones["pelvis"].location = rest_t["pelvis"].inverted() @ hip
        bpy.context.view_layer.update()
        keys.append(({b: rig.pose.bones[b].rotation_quaternion.copy() for b in order}, hip.copy()))
        # Điểm thấp nhất của đế giày.
        dg = bpy.context.evaluated_depsgraph_get()
        e = objs["giay"].evaluated_get(dg)
        me = e.to_mesh()
        co = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        ground.append(co.reshape(-1, 3)[:, 2].min())
        e.to_mesh_clear()
        feet.append([(rig.pose.bones[b].matrix.translation)[:] for b in ("ball_l", "ball_r")])
    drop = min(ground) - low if out in ("dung", "di", "chay_cham", "chay") else 0.0
    for i, (qs, hip) in enumerate(keys):
        for b in order:
            pb = rig.pose.bones[b]
            pb.rotation_quaternion = qs[b]
            pb.keyframe_insert("rotation_quaternion", frame=i, group=b)
        rig.pose.bones["pelvis"].location = rest_t["pelvis"].inverted() @ (hip - Vector((0, 0, drop)))
        rig.pose.bones["pelvis"].keyframe_insert("location", frame=i, group="pelvis")
    # Tốc độ đi khớp bàn chân: vận tốc lùi của chân đang chạm đất.
    ft = np.array(feet)
    v = np.diff(ft[:, :, 1], axis=0) * 30
    lowmask = (ft[:-1, :, 2] < ft[:, :, 2].min() + 0.03)
    info[out] = {"len": (f1 - f0) / 30, "speed": round(float(np.median(v[lowmask])), 2) if lowmask.any() else 0, "drop": round(float(drop), 3)}
    na.use_fake_user = True
    tr = rig.animation_data.nla_tracks.new()
    tr.name = out
    st = tr.strips.new(out, 0, na)
    rig.animation_data.action = None
    tr.mute = True
print("CLIPS", json.dumps(info))
for o in new:
    bpy.data.objects.remove(o)
for a_ in list(bpy.data.actions):
    if a_.name not in CLIPS:
        bpy.data.actions.remove(a_)
for t in rig.animation_data.nla_tracks:
    t.mute = False
for pb in rig.pose.bones:
    pb.rotation_quaternion = (1, 0, 0, 0)
    pb.location = (0, 0, 0)
rig.name = "Xuong"
for o in objs.values():
    if o.parent != rig:
        o.parent = rig
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animation_mode="NLA_TRACKS", export_image_format="WEBP", export_image_quality=88,
                          export_yup=True, export_skins=True, export_morph=False, export_tangents=True, export_force_sampling=False, export_optimize_animation_size=True)
print("WROTE", OUT, os.path.getsize(OUT))
