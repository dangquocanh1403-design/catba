"""Dựng người tắm biển -> data/bathers.json, bathers.u8, characters/bather_*.webp (vẽ bằng scripts/bathers.gd).

Cùng nguồn CC0 và cách cài như tools/make-crowd.py (xem characters/NGUON.md):
    python3 make-bathers.py --assets=<dir> --anims=<file.gltf> --out=<thư mục godot> [--only=tên]
Quần áo: quần bò có sẵn cắt thành quần đùi, áo thun làm áo bơi; áo phao nở ra từ thân người. Đứng, nói chuyện, đi, chạy, bơi,
quỳ lấy từ Universal Animation Library; té nước, tung bóng, ngồi, nằm, vịn phao tự đặt theo hướng từng khúc xương (hàm pose).
"""
import importlib.util, json, math, os, sys
_s = importlib.util.spec_from_file_location("make_crowd", os.path.join(os.path.dirname(os.path.abspath(__file__)), "make-crowd.py"))
mc = importlib.util.module_from_spec(_s)
_s.loader.exec_module(mc)
import bpy, bmesh
import numpy as np
from mathutils import Quaternion, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from PIL import Image, ImageFilter

S, ANIM, OUT, HS, MAP = mc.S, mc.ANIM, mc.OUT, mc.HS, mc.MAP
M6, F1 = "male_casualsuit06", "female_casualsuit01"
# hem: mép quần, tính từ gối (0) lên háng (1). top=0: cởi trần. vest: áo phao.
CAST = {
    "nam": dict(g=1, age=.5, w=.45, h=.56, mus=.62, skin="young_asian_male", suit=M6, hair="short04", hem=.10, top=0,
                clips="dung noi di boi dap_nuoc te_nuoc tung_bong ngoi nam ghe nam_phao"),
    "nam_lon": dict(g=1, age=.72, w=.66, h=.5, mus=.5, skin="middleage_asian_male", suit=M6, hair="short02", hem=.16, top=0,
                    clips="dung noi di dap_nuoc te_nuoc ngoi ghe"),
    "nu": dict(g=0, age=.5, w=.44, h=.6, mus=.5, skin="young_asian_female", suit=F1, hair="ponytail01", hem=.34, top=1,
               clips="dung noi di boi dap_nuoc te_nuoc tung_bong ngoi ghe nam_phao"),
    "nu_lon": dict(g=0, age=.72, w=.62, h=.52, mus=.45, skin="middleage_asian_female", suit=F1, hair="braid01", hem=.12, top=1,
                   clips="dung noi di dap_nuoc te_nuoc ngoi ghe"),
    "nam_phao": dict(g=1, age=.45, w=.5, h=.52, mus=.5, skin="young_asian_male", suit=M6, hair="short02", hem=.1, top=1, vest=1,
                     clips="dung noi dap_nuoc te_nuoc tung_bong"),
    "nu_phao": dict(g=0, age=.55, w=.48, h=.56, mus=.45, skin="young_asian_female", suit=F1, hair="ponytail01", hem=.25, top=1, vest=1,
                    clips="dung noi dap_nuoc te_nuoc tung_bong"),
    "be_trai": dict(g=1, age=.19, w=.5, h=.5, mus=.5, skin="young_asian_male", suit=M6, hair="short04", hem=.12, top=1,
                    clips="dung di chay te_nuoc phao xay_cat ngoi"),
    "be_gai": dict(g=0, age=.19, w=.5, h=.5, mus=.5, skin="young_asian_female", suit=F1, hair="ponytail01", hem=.12, top=1,
                   clips="dung di chay te_nuoc phao xay_cat ngoi"),
    "cuu_ho": dict(g=1, age=.52, w=.5, h=.62, mus=.7, skin="young_asian_male", suit=M6, hair="short04", hem=.14, top=1, clips="dung noi di"),
}
LIB = {"dung": "Idle_Loop", "noi": "Idle_Talking_Loop", "di": "Walk_Loop", "chay": "Jog_Fwd_Loop", "boi": "Swim_Fwd_Loop", "dap_nuoc": "Swim_Idle_Loop",
       "xay_cat": "Fixing_Kneeling"}
CUSTOM = {"te_nuoc": 1.5, "tung_bong": 1.8, "ngoi": 5.0, "nam": 5.0, "ghe": 5.0, "phao": 2.4, "nam_phao": 4.0}  # giây mỗi vòng
FLOAT = {"boi": ("neck_01", 0.02), "dap_nuoc": ("neck_01", 0.03), "phao": ("spine_03", 0.10), "nam_phao": ("pelvis", 0.06)}  # xương này cao hơn mặt nước bấy nhiêu
LODS = [dict(da=4200, ao=1700, toc=900, may=120, mat=172, phao=500), dict(da=900, ao=420, toc=260, mat=60, phao=140), dict(da=240, ao=120, toc=60, phao=50)]
REGION = dict(mc.REGION, phao=mc.REGION["giay"])


def X(deg):
    return Quaternion((1, 0, 0), math.radians(deg))


def pose(clip, t, rest):
    """Độ quay thế giới của từng xương so với tư thế gốc. Blender: người nhìn về -Y, bên trái là +X. X(-90): ngả ngửa, chân đưa ra trước."""
    s = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    b = math.sin(2 * math.pi * t)
    Q = {}
    def torso(deg, head=None, bend=0.0):
        Q["pelvis"] = X(deg)
        for i, n in enumerate(("spine_01", "spine_02", "spine_03", "neck_01")):
            Q[n] = X(deg + bend * (i + 1) / 4)
        Q["head"] = X(deg + bend if head is None else head)
        for sd in "lr":
            Q["clavicle_" + sd] = Q["spine_03"]
    def limb(names, sd, dirs):
        sg = 1 if sd == "l" else -1
        for n, d in zip(names, dirs):
            v = Vector((d[0] * sg, d[1], d[2])).normalized()
            Q[n + sd] = rest[n + sd].rotation_difference(v)
    def arms(up, low, sides="lr"):
        for sd in sides:
            limb(("upperarm_", "lowerarm_"), sd, (up, low))
            Q["hand_" + sd] = Q["lowerarm_" + sd]
    def legs(thigh, shin, foot, sides="lr"):
        for sd in sides:
            limb(("thigh_", "calf_"), sd, (thigh, shin))
            Q["foot_" + sd] = Q["ball_" + sd] = X(foot)
    mix = lambda a, c, k: [x + (y - x) * k for x, y in zip(a, c)]
    if clip == "te_nuoc":  # hai tay hất nước ra trước
        torso(6 + 8 * (1 - s), 4)
        arms(mix((.42, .12, -.9), (.34, -.80, -.30), s), mix((.18, -.55, -.75), (.10, -.95, .25), s))
        legs((.16, -.10, -1), (.05, .12, -1), 0)
    elif clip == "tung_bong":  # đưa tay lên đỡ rồi đẩy bóng
        torso(2 - 5 * s, -8)
        arms(mix((.45, -.62, -.42), (.34, -.55, .76), s), mix((-.10, -.75, .60), (-.05, -.32, .95), s))
        legs((.17, -.08, -1), (.05, .10, -1), 0)
    elif clip == "ngoi":  # ngồi trên cát, chống tay ra sau
        torso(-24 + b, -6 + 2 * b, 8)
        arms((.36, .52, -.80), (.10, .28, -.95))
        for sd in "lr":
            Q["hand_" + sd] = X(-62)
        legs((.20, -.80, .60), (.02, -.50, -.86), 4, "l")
        legs((.24, -.95, .24), (.05, -.95, -.27), -40, "r")
    elif clip == "nam":  # nằm ngửa phơi nắng, một tay gối đầu
        torso(-89 + .6 * b, -74)
        arms((.62, .10, .02), (.12, -.98, -.10), "l")
        arms((.80, .62, .05), (-.80, .55, .10), "r")
        legs((.10, -1, .01), (.05, -1, -.02), -72, "l")
        legs((.10, -.80, .60), (.02, -.55, -.83), 0, "r")
    elif clip == "ghe":  # nửa nằm trên ghế, lưng ngả 43 độ
        torso(-46 + .6 * b, -26)
        for sd in "lr":
            Q["pelvis"] = X(-62)
        arms((.34, -.10, -.80), (.02, -.95, -.10))
        legs((.12, -1, .03), (.04, -1, -.03), -70)
    elif clip == "phao":  # đứng giữa phao tròn, vịn hai tay, chân đạp nhẹ
        torso(8, -4)
        arms((.80, -.35, -.18), (.10, -.92, -.10))
        for sd, k in (("l", b), ("r", -b)):
            limb(("thigh_", "calf_"), sd, ((.10, -.22 - .30 * k, -1), (.03, .42 - .28 * k, -1)))
            Q["foot_" + sd] = Q["ball_" + sd] = X(35)
    elif clip == "nam_phao":  # ngả người trên phao, chân gác ra ngoài
        torso(-52 + 2 * b, -20, -8)
        arms((.92, .22, -.10), (.75, -.45, -.42))
        legs((.22, -.88, .42), (.10, -.80, -.60 + .06 * b), -25)
    return Q


def cut(o, z, up):
    """Cắt bỏ phần trên (up) hoặc dưới mặt phẳng ngang, mép thẳng."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, 1), clear_outer=up, clear_inner=not up)
    bm.to_mesh(o.data)
    bm.free()


def vest(body, rig):
    """Áo phao: lấy phần thân từ eo tới vai, nở ra 3,5 cm; ảnh riêng có dải phản quang và khóa cài."""
    o = body.copy()
    o.data = body.data.copy()
    o.name = "phao"
    bpy.context.collection.objects.link(o)
    H = lambda b: rig.data.bones[b].head_local
    z0, z1 = H("spine_01").z + .02, H("neck_01").z + .01
    wide = abs(H("upperarm_l").x) * .86
    grp = {g.index: g.name for g in o.vertex_groups}
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bm.normal_update()
    dl = bm.verts.layers.deform.active
    keep = lambda v: z0 < v.co.z < z1 and abs(v.co.x) < wide and max(((w, grp[g]) for g, w in v[dl].items()), default=(0, ""))[1][:5] in ("spine", "clavi", "pelvi")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v)], context="VERTS")
    cy = sum(v.co.y for v in bm.verts) / len(bm.verts)
    ring = {v for v in bm.verts if v.is_boundary}
    for v in bm.verts:
        d = Vector((v.co.x, v.co.y - cy, 0)).normalized()
        v.co += (v.normal * .5 + d * .5) * (.018 if v in ring else .038)
    uv = bm.loops.layers.uv.active
    for f in bm.faces:
        a = [math.atan2(l.vert.co.x, -(l.vert.co.y - cy)) / (2 * math.pi) + .5 for l in f.loops]
        if max(a) - min(a) > .5:
            a = [x + 1 if x < .5 else x for x in a]
        for l, u in zip(f.loops, a):
            l[uv].uv = (min(u, 1), (l.vert.co.z - z0) / (z1 - z0))
        f.smooth = True
    bm.to_mesh(o.data)
    bm.free()
    return o


def vest_image():
    a = np.zeros((256, 256, 4), np.uint8)
    a[:] = (232, 92, 26, 255)
    y, x = np.mgrid[0:256, 0:256]
    seam = (y % 52 < 2)
    a[seam, :3] = (190, 70, 18)
    a[((y > 84) & (y < 100)), :3] = (206, 208, 204)  # dải phản quang
    for yy in (126, 178):
        a[(y > yy) & (y < yy + 9), :3] = (34, 36, 40)  # dây đai
        a[(y > yy - 4) & (y < yy + 13) & (abs(x - 128) < 9), :3] = (20, 21, 24)
    a[abs(x - 128) < 2, :3] = (60, 40, 30)
    return a


def atlas(c):
    im = np.asarray(mc.atlas(dict(c, shoes="shoes05"))).copy()
    a = im[:512, 512:].astype(np.float32)
    al = a[..., 3] > 128
    if not al.all():  # quần: xám sáng, màu thật đặt theo từng người; giữ nếp vải
        lum = a[..., :3].mean(-1)
        lum = lum / max(lum[~al].mean(), 1) * 200
        a[..., :3] = np.where(al[..., None], a[..., :3], np.clip(120 + (lum - 120) * .55 + 40, 90, 235)[..., None])
    im[:512, 512:] = np.clip(a, 0, 255)
    im[512:768, 512:768] = vest_image()
    skin = im[:512, :512, :3].astype(np.float32)  # da trong ảnh gốc chân đỏ hơn tay, thân: san đều mảng lớn, giữ chi tiết nhỏ
    big = np.asarray(Image.fromarray(im[:512, :512, :3]).filter(ImageFilter.GaussianBlur(26))).astype(np.float32)
    tone = np.median(big.reshape(-1, 3), 0)
    im[:512, :512, :3] = np.clip(skin * (1 + .8 * (tone / np.maximum(big, 1) - 1)), 0, 255)
    return Image.fromarray(im, "RGBA")


def build(name, c):
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.armatures, bpy.data.actions):
        for o in list(coll):
            coll.remove(o)
    body = HS.create_human(macro_detail_dict={"gender": float(c["g"]), "age": c["age"], "muscle": c["mus"], "weight": c["w"], "proportions": .65, "height": c["h"],
                                              "cupsize": .4 if c["age"] > .3 else 0.0, "firmness": .5, "race": {"asian": .9, "caucasian": .06, "african": .04}})
    rig = HS.add_builtin_rig(body, "game_engine")
    objs = {"da": body}
    for part, path, kind in (("mat", "eyes/low-poly/low-poly", "Eyes"), ("may", "eyebrows/eyebrow001/eyebrow001", "Eyebrows"),
                             ("toc", "hair/%s/%s" % ((c["hair"],) * 2), "Hair"), ("ao", "clothes/%s/%s" % ((c["suit"],) * 2), "Clothes")):
        objs[part] = HS.add_mhclo_asset(mc.S + path + ".mhclo", body, asset_type=kind, material_type="GAMEENGINE", subdiv_levels=0)
    bones = {b.name for b in rig.data.bones}
    for md in list(body.modifiers):  # quần áo gốc dài hơn: giữ lại phần da mà gói quần áo định giấu
        if md.type == "MASK" and md.vertex_group.lower().startswith("delete"):
            body.modifiers.remove(md)
    for o in objs.values():
        mc.bake_mesh(o, bones)
    if c.get("vest"):
        objs["phao"] = vest(body, rig)
    ao = objs["ao"]
    H = lambda b: rig.data.bones[b].head_local
    if not c["top"]:  # cởi trần: bỏ các mặt áo (nửa trên ảnh)
        bm = bmesh.new()
        bm.from_mesh(ao.data)
        uv = bm.loops.layers.uv.active
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if sum(l[uv].uv.y for l in f.loops) / len(f.loops) > .57], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(ao.data)
        bm.free()
    hem = H("calf_l").z + (H("thigh_l").z - H("calf_l").z) * c["hem"]
    cut(ao, hem, False)
    span = H("thigh_l").z - hem
    for v in ao.data.vertices:  # ống quần hơi loe
        k = (H("thigh_l").z - .06 - v.co.z) / span
        if k > 0 and abs(v.co.x) < .35:
            cx = (H("thigh_l").x + (H("calf_l").x - H("thigh_l").x) * k * (1 - c["hem"])) * (1 if v.co.x > 0 else -1)
            v.co.x += (v.co.x - cx) * .14 * k
            v.co.y += (v.co.y - H("thigh_l").y) * .14 * k
    tree = BVHTree.FromPolygons([v.co for v in ao.data.vertices], [p.vertices for p in ao.data.polygons])
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    lim = H("neck_01").z - .03
    hid = {v for v in bm.verts if v.co.z < lim and tree.ray_cast(v.co - v.normal * .012, v.normal, .09)[0] is not None}
    under = set(hid)
    for _ in range(2):
        hid = {v for v in hid if all(e.other_vert(v) in hid for e in v.link_edges)}
    for v in under - hid:  # viền da còn lại dưới vải: lùi vào trong để không lòi ra khi cử động
        v.co -= v.normal * .018
    bmesh.ops.delete(bm, geom=list(hid), context="VERTS")
    bm.to_mesh(body.data)
    bm.free()
    for part, o in objs.items():
        x, y, k = REGION[part]
        for l in o.data.uv_layers.active.data:
            u, v = l.uv
            l.uv = (x + min(max(u, .002), .998) * k, 1 - (y + (1 - min(max(v, .002), .998)) * k))
    info = mc.info
    order = [b.name for b in rig.data.bones if b.name in MAP]
    if not info["bones"]:
        info["bones"] = order
    idx = {b: i for i, b in enumerate(info["bones"])}
    low = min(v.co.z for v in body.data.vertices)
    eyes = KDTree(len(objs["mat"].data.vertices))
    for v in objs["mat"].data.vertices:
        eyes.insert(v.co, v.index)
    eyes.balance()
    hair = BVHTree.FromPolygons([v.co for v in objs["toc"].data.vertices], [p.vertices for p in objs["toc"].data.polygons])
    scalp = lambda co, no: co.z > H("head").z + .06 and hair.ray_cast(co - no * .02, no, .07)[0] is not None  # da đầu dưới tóc: tô màu tóc
    high = max(v.co.z for v in objs["toc"].data.vertices)
    lods = []
    for lv, want in enumerate(LODS):
        V, N, UV, C, BI, BW, F = [], [], [], [], [], [], []
        base = 0
        for part, o in objs.items():
            if part not in want:
                continue
            d = o.copy()
            d.data = o.data.copy()
            bpy.context.collection.objects.link(d)
            tris = sum(len(p.vertices) - 2 for p in d.data.polygons)
            if tris > want[part]:
                mc.only(d)
                md = d.modifiers.new("giam", "DECIMATE")
                md.ratio = want[part] / tris
                if part == "da" and lv < 2:  # quanh mắt giữ gần nguyên số mặt, không thì mí che mất mắt
                    g = d.vertex_groups.new(name="giam_nhieu")
                    for v in d.data.vertices:
                        g.add([v.index], .25 if eyes.find(v.co)[2] < .013 else 1.0, "REPLACE")
                    md.vertex_group, md.vertex_group_factor = g.name, 1.0
                bpy.ops.object.modifier_apply(modifier=md.name)
            me = d.data
            me.calc_loop_triangles()
            grp = {g.index: g.name for g in d.vertex_groups if g.name != "giam_nhieu"}
            seen = {}
            kind = {"ao": (255, 0, 0), "toc": (0, 255, 0), "may": (0, 255, 0), "phao": (0, 0, 255)}.get(part, (0, 0, 0))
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
                            while b and b not in idx:
                                p = rig.data.bones[b].parent
                                b = p.name if p else None
                            if b:
                                w[idx[b]] = w.get(idx[b], 0) + g.weight
                        top = sorted(w.items(), key=lambda e: -e[1])[:4 if lv < 2 else 2] or [(0, 1.0)]
                        s_ = sum(e[1] for e in top) or 1.0
                        top += [(0, 0.0)] * (4 - len(top))
                        V.append((-co.x, co.z - low, co.y))
                        N.append((-no.x, no.z, no.y))
                        UV.append((uv[0], 1 - uv[1]))
                        C.append((*kind, 0 if part == "da" and scalp(co, no) else 255))
                        BI.append([e[0] for e in top])
                        q = [int(round(255 * e[1] / s_)) for e in top]
                        q[0] += 255 - sum(q)
                        BW.append(q)
                    tri.append(seen[key])
                F += [tri[0], tri[2], tri[1]]
            base += len(seen)
            bpy.data.objects.remove(d)
        K = mc.keep
        lods.append({"n": len(V), "tris": len(F) // 3, "v": K(np.array(V, np.float32)), "nrm": K(np.array(N, np.float32)), "uv": K(np.array(UV, np.float32)),
                     "c": K(np.array(C, np.uint8)), "bi": K(np.array(BI, np.uint8)), "bw": K(np.array(BW, np.uint8)), "f": K(np.array(F, np.int32))})
    # ---------- động tác ----------
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=ANIM)
    src = next(o for o in bpy.data.objects if o not in before and o.type == "ARMATURE")
    for t in list(src.animation_data.nla_tracks):
        src.animation_data.nla_tracks.remove(t)
    rt = {b: mc.rot_of(rig, rig.data.bones[b].matrix_local) for b in order}
    rs = {b: mc.rot_of(src, src.data.bones[MAP[b]].matrix_local) for b in order}
    al = {b: Quaternion() for b in order}
    dirs = {}
    for ch in mc.CHAINS:
        for i in range(len(ch) - 1):
            dirs[ch[i]] = mc.wire(rig, ch[i], ch[i + 1])
            al[ch[i]] = dirs[ch[i]].rotation_difference(mc.wire(src, MAP.get(ch[i]), {**MAP, **mc.FINGER}[ch[i + 1]]))
    hd = {b: rig.matrix_world @ rig.data.bones[b].head_local for b in order}
    hs = src.matrix_world @ src.data.bones["DEF-hips"].head_local
    ratio = hd["pelvis"].z / hs.z
    skin = []
    for o in (body, ao):
        names = {g.index: g.name for g in o.vertex_groups}
        for v in list(o.data.vertices)[::3]:
            b = max(((g.weight, names[g.group]) for g in v.groups), default=(0, "pelvis"))[1]
            while b not in idx:
                p = rig.data.bones[b].parent
                b = p.name if p else "pelvis"
            skin.append((v.co.copy(), b))
    clips, speed = {}, {}
    for clip in c["clips"].split():
        frames = []
        if clip in LIB:
            act = next(a for a in bpy.data.actions if a.name.startswith(LIB[clip]))
            src.animation_data.action = act
            if act.slots:
                src.animation_data.action_slot = act.slots[0]
            f0, f1 = (int(round(x)) for x in act.frame_range)
            step = 1 if clip in ("di", "chay") else 2
            ticks = range(f0, f1, step)
            rate = 30 / step / len(ticks)
        else:
            ticks = range(20)
            rate = 1 / CUSTOM[clip]
        for f in ticks:
            hip = Vector((0, 0, 0))
            if clip in LIB:
                bpy.context.scene.frame_set(f)
                R = {b: mc.rot_of(src, src.pose.bones[MAP[b]].matrix) @ rs[b].inverted() @ al[b] @ rt[b] for b in order}
                hip = ((src.matrix_world @ src.pose.bones["DEF-hips"].matrix).translation - hs) * ratio
                still = clip in ("dung", "noi")
                if clip in ("dung", "noi", "di"):
                    for sd, sg in (("l", 1), ("r", -1)):
                        q = Quaternion((0, 1, 0), math.radians((6 if clip == "di" else 11) * sg))
                        for b in ("upperarm_", "lowerarm_", "hand_"):
                            R[b + sd] = q @ R[b + sd]
                        if still:
                            q = Quaternion((0, 1, 0), math.radians(5 * sg))
                            for b in ("thigh_", "calf_", "foot_", "ball_"):
                                R[b + sd] = (q if b[0] in "tc" else Quaternion()) @ rt[b + sd]
                if still:
                    hip = Vector((0, 0, 0))
                    for b in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r"):
                        R[b] = R[b].slerp(rt[b], 0.7 if clip == "dung" else 0.45)
            else:
                Q = pose(clip, f / len(ticks), dirs)
                R = {b: Q[b] @ rt[b] for b in order}
            pos, D = {}, {}
            for b in order:
                D[b] = R[b] @ rt[b].inverted()
                par = rig.data.bones[b].parent.name
                pos[b] = hd[b] + hip if par not in D else pos[par] + D[par] @ (hd[b] - hd[par])
            frames.append((D, pos))
        if clip == "xay_cat":  # clip gốc có đoạn quỳ xuống, đứng lên: chỉ giữ lúc đang quỳ, chạy tới rồi lui cho liền
            deep = min(p["pelvis"].z for _, p in frames)
            frames = [e for e in frames if e[1]["pelvis"].z < deep + .06]
            rate *= len(ticks) / max(1, 2 * len(frames) - 2)
            frames += frames[-2:0:-1]
            print("QUỲ", name, len(ticks), "->", len(frames))
        if clip in FLOAT:  # gốc tọa độ nằm ở mặt nước
            b, up = FLOAT[clip]
            drop = float(np.mean([p[b].z for _, p in frames])) - low - up
        elif clip in ("ngoi", "nam", "ghe"):  # mông, lưng chạm mặt cát (lún 1,5 cm), không phải gót chân
            seat = [(co, b) for co, b in skin if b in ("pelvis", "spine_01", "spine_02", "spine_03", "thigh_l", "thigh_r")]
            drop = min(min((p[b] + D[b] @ (co - hd[b])).z for co, b in seat) for D, p in frames[::3]) - low + .015
        else:
            drop = min(min((p[b] + D[b] @ (co - hd[b])).z for co, b in skin) for D, p in frames[::3]) - low
        shift = Vector((0, float(np.mean([p["pelvis"].y for _, p in frames])) if clip in ("boi", "dap_nuoc", "xay_cat") else 0, drop))
        start = len(mc.rows)
        for D, pos in frames:
            row = []
            for b in info["bones"]:
                m = D[b].to_matrix()
                t = pos[b] - m @ hd[b] - shift
                K = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)
                mg = K @ np.array(m) @ K.T
                tg = K @ np.array(t) + (np.eye(3) - mg) @ np.array([0, -low, 0])
                row += [[*mg[i], tg[i]] for i in range(3)]
            mc.rows.append(row)
        clips[clip] = [start, len(frames), round(rate, 4)]
        if clip in ("di", "chay"):
            ft = np.array([[p["ball_l"][:], p["ball_r"][:]] for _, p in frames])
            v = np.diff(ft[:, :, 1], axis=0) * 30
            speed[clip] = round(float(np.median(v[ft[:-1, :, 2] < ft[:, :, 2].min() + (.02 if clip == "di" else .03)])), 2)
    atlas(c).save(OUT + "characters/bather_%s.webp" % name, quality=88, method=4, exact=True)
    info["people"][name] = {"height": round(high - low, 2), "speed": speed, "clips": clips, "lods": lods}


for name in [n for n in CAST if n in mc.ARG.get("only", n).split(",")]:
    build(name, CAST[name])
info = mc.info
W = len(info["bones"]) * 3
M = np.array(mc.rows, np.float32).reshape(-1, W, 4)
info["matrix"] = {"width": W, "height": len(M), "data": mc.keep(M)}
open(OUT + "data/bathers.u8", "wb").write(mc.bin_)
json.dump(info, open(OUT + "data/bathers.json", "w"), separators=(",", ":"))
print("WROTE", len(mc.bin_), M.shape, json.dumps({k: [v["speed"], v["height"], [l["tris"] for l in v["lods"]]] for k, v in info["people"].items()}))
