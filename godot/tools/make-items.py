"""Dựng đồ trong balo: items/<id>.glb (mô hình) và items/<id>.webp (hình trong ô balo, 256 px).

Cần: Python 3.13 + `pip install bpy pillow numpy`; mẫu Poly Haven (CC0, glTF 1k) ở --ph=<thư mục>/<tên mẫu>/m.gltf.
    python3 tools/make-items.py --ph=<dir> [--only=id,id]   (khoảng 2 phút, chạy trong thư mục godot/)
Món tự dựng: bánh mì cay, nước suối, dừa, mật ong, nón lá, bản đồ, balo. Nguồn từng món: items/NGUON.md.
"""
import bpy, bmesh, sys, os, math, io, json, struct
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ARG = dict((a[2:].split("=", 1) + [""])[:2] for a in sys.argv[1:] if a.startswith("--"))
PH, TMP, OUT = ARG["ph"], ARG.get("tmp", "/tmp/items-tex"), "items"
os.makedirs(TMP, exist_ok=True)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
RNG = np.random.default_rng(7)


# ---------- ảnh ----------
def noise(w, h, cells, wrap=True):
    """Nhiễu mềm 0..1, liền mép theo chiều ngang."""
    n = RNG.random((max(2, cells * h // w), cells))
    if wrap:
        n = np.concatenate([n, n[:, :1]], 1)
    im = Image.fromarray((n * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im, np.float32) / 255.0


def fbm(w, h, cells):
    return sum(noise(w, h, cells * 2 ** i) * 0.5 ** (i + 1) for i in range(4)) / 0.9375


def save(name, arr):
    im = arr if isinstance(arr, Image.Image) else Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8))
    p = f"{TMP}/{name}.png"
    im.save(p)
    return p


def mixc(a, b, t):
    return np.asarray(a, np.float32) * (1 - t[..., None]) + np.asarray(b, np.float32) * t[..., None]


def hexc(s):
    return tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4))


def bump(name, h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    return save(name, n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5)


# ---------- vật liệu, lưới ----------
def mat(name, color="ffffff", rough=0.6, tex=None, normal=None, metal=0.0, alpha=1.0, spec=0.5, two=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in hexc(color)]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Specular IOR Level"].default_value = spec
    b.inputs["Alpha"].default_value = alpha
    if tex:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(tex)
        nt.links.new(t.outputs[0], b.inputs["Base Color"])
    if normal:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(normal)
        t.image.colorspace_settings.name = "Non-Color"
        n = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t.outputs[0], n.inputs[1])
        nt.links.new(n.outputs[0], b.inputs["Normal"])
    if alpha < 1.0:
        m.surface_render_method = "BLENDED"
    m.use_backface_culling = not two
    return m


def grid(name, fn, nu, nv, material, closed=True):
    """Lưới (u vòng quanh, v dọc) từ hàm fn(u, v) -> điểm; UV = (u, v)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    vs = [[bm.verts.new(fn(i / nu, j / nv)) for i in range(nu if closed else nu + 1)] for j in range(nv + 1)]
    for j in range(nv):
        for i in range(nu):
            k = (i + 1) % nu if closed else i + 1
            f = bm.faces.new((vs[j][i], vs[j][k], vs[j + 1][k], vs[j + 1][i]))
            f.smooth = True
            for l, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uv].uv = (a / nu, b / nv)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-7)
    if closed:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    o = bpy.data.objects.new(name, me)
    me.materials.append(material)
    bpy.context.scene.collection.objects.link(o)
    return o


def lathe(name, prof, material, sides=40, power=2.0, flat=1.0, v0=0.0, v1=1.0):
    """Vật tròn xoay quanh Z. prof: [(bán kính, cao)]. power > 2: tiết diện vuông bo góc; flat: bóp theo trục Y."""
    L = [0.0]
    for a, b in zip(prof, prof[1:]):
        L.append(L[-1] + math.dist(a, b))

    def fn(u, v):
        j = round(v * (len(prof) - 1))
        r, z = prof[j]
        a = u * math.tau - math.pi / 2
        c, s = math.cos(a), math.sin(a)
        k = (abs(c) ** power + abs(s) ** power) ** (-1 / power)
        return (r * k * c, r * k * s * flat, z)
    o = grid(name, fn, sides, len(prof) - 1, material)
    for l in o.data.uv_layers[0].data:
        t = L[round(l.uv.y * (len(prof) - 1))] / L[-1]
        l.uv.y = v0 + (v1 - v0) * t
    return o


def smooth_prof(pts, n=4):
    """Bo mềm đường sinh bằng Catmull-Rom."""
    P = [np.array(p, float) for p in pts]
    P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for k in range(n):
            t = k / n
            q = 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
            out.append((max(q[0], 0.0), q[1]))
    return out + [tuple(P[-2])]


def tube(name, pts, r, material, sides=8):
    pts = [Vector(p) for p in pts]
    if len(pts) == 2:
        pts = [pts[0], (pts[0] + pts[1]) / 2, pts[1]]

    def fn(u, v):
        j = round(v * (len(pts) - 1))
        d = (pts[min(j + 1, len(pts) - 1)] - pts[max(j - 1, 0)]).normalized()
        s = d.cross(Vector((0.31, 0.9, 0.2))).normalized()
        a = u * math.tau
        return pts[j] + s * math.cos(a) * r + d.cross(s) * math.sin(a) * r
    return grid(name, fn, sides, len(pts) - 1, material)


def rbox(name, size, center, material, r=0.01, seg=4, taper=None):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.name, o.scale = name, size
    bpy.ops.object.transform_apply(scale=True)
    if taper:
        for v in o.data.vertices:
            taper(v)
    m = o.modifiers.new("b", "BEVEL")
    m.width, m.segments, m.limit_method = r, seg, "NONE"
    bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=0.25)
    bpy.ops.object.mode_set(mode="OBJECT")
    o.data.materials.append(material)
    o.location = center
    return o


def label(name, w, h, bg, draw):
    im = Image.new("RGB", (w, h), bg)
    draw(ImageDraw.Draw(im), im)
    return save(name, im)


def text(d, xy, s, size, fill):
    d.text(xy, s, font=ImageFont.truetype(FONT, size), fill=fill, anchor="mm")


# ---------- món tự dựng ----------
def banh_mi_cay():
    # Ảnh thật: que dài ~20 cm, vỏ vàng ruộm, rạch dọc lưng, pa tê nâu lộ ra (Wikipedia, VinWonders, Thanh Niên).
    w, h = 512, 512
    ang = (np.arange(w) / w)[None, :] * np.ones((h, 1))  # 0.5 = lưng bánh
    lng = (np.arange(h) / h)[:, None] * np.ones((1, w))
    f, g = fbm(w, h, 6), fbm(w, h, 24)
    crust = mixc(hexc("f0cc85"), hexc("c98a3c"), np.clip(f * 1.5 - 0.35 + (np.abs(lng - 0.5) * 2) ** 6 * 0.6, 0, 1))
    crust = crust * (0.92 + 0.14 * g[..., None])
    d = np.abs(ang - 0.5) + (f - 0.5) * 0.012
    crumb = np.clip((0.115 - d) / 0.02, 0, 1)
    crust = mixc(crust, 0, crumb) + crumb[..., None] * np.array(hexc("f7e6bf"))
    meat = np.clip((0.062 - d) / 0.012, 0, 1) * (np.abs(lng - 0.5) < 0.44)
    pate = mixc(hexc("6b3a22"), hexc("9a5a35"), g)
    red = np.clip(noise(w, h, 40) * 3 - 1.9, 0, 1)
    pate = mixc(pate, 0, red) + red[..., None] * np.array(hexc("b5321c"))
    t = save("banhmi", mixc(crust, 0, meat) + meat[..., None] * pate)
    n = bump("banhmi_n", f * 0.5 + g * 0.8 * (1 + meat), 1.6)
    m = mat("banh_mi", rough=0.62, tex=t, normal=n)

    def stick(k):
        def fn(u, v):
            t_ = 0.5 - 0.5 * math.cos(v * math.pi)
            x = (t_ - 0.5) * 2
            r = 0.0185 * max(1 - abs(x) ** 5, 0.0) ** 0.42 * (1 + 0.04 * math.sin(v * 9 + k))
            off = abs(u - 0.5)
            if off < 0.055 and abs(x) < 0.92:
                r *= 0.80 + 0.1 * math.sin(v * 60 + k) * 0.4
            elif off < 0.12 and abs(x) < 0.95:
                r *= 1.05
            a = (u - 0.5) * math.tau
            return (x * 0.105, math.sin(a) * r, math.cos(a) * r * 0.86 + 0.016 + 0.004 * math.sin(v * math.pi))
        return grid("que", fn, 48, 40, m)
    for i, (y, z, rz, rx) in enumerate([(-0.036, 0, 0.03, 0.25), (0.0, 0.0, -0.04, 0.1), (0.036, 0, 0.02, -0.1), (-0.016, 0.028, 0.09, 0.15), (0.02, 0.028, -0.05, -0.05)]):
        o = stick(i * 1.7)
        o.matrix_world = Matrix.Translation((0.004 * (i % 2), y, z)) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(rx, 4, "X")


def nuoc_suoi():
    # Chai PET 500 ml trơn, nhãn chung (không theo hãng nào).
    prof = [(0.0, 0.004), (0.018, 0.001), (0.028, 0.0), (0.0325, 0.006)]
    for i in range(5):
        z = 0.016 + i * 0.0125
        prof += [(0.0325, z), (0.0305, z + 0.005), (0.0325, z + 0.010)]
    prof += [(0.0325, 0.080), (0.0325, 0.130), (0.0305, 0.134), (0.0325, 0.139), (0.0322, 0.150), (0.028, 0.170), (0.019, 0.188), (0.0135, 0.197), (0.013, 0.203), (0.0155, 0.204), (0.0155, 0.206), (0.0125, 0.207), (0.0125, 0.214)]
    lathe("nuoc", [(r * 0.94, z + 0.001) for r, z in prof if z < 0.186] + [(0.0, 0.187)], mat("nuoc", "a9d4ea", 0.05, alpha=0.45), 32)
    lathe("vo", prof, mat("pet", "dff1f8", 0.08, alpha=0.32, spec=0.8), 48)

    def draw(d, im):
        for y in range(256):
            d.line([(0, y), (1024, y)], fill=(20 + y // 6, 104 + y // 4, 190 + y // 8))
        for x0 in (0, 512):
            for k, c in ((0, (225, 242, 250)), (14, (124, 190, 226))):
                pts = [(x0 + i * 32, 206 + k - abs(((i * 5) % 9) - 4) * 11) for i in range(17)]
                d.polygon(pts + [(x0 + 512, 256), (x0, 256)], fill=c)
            text(d, (x0 + 256, 66), "NƯỚC SUỐI", 62, (255, 255, 255))
            text(d, (x0 + 256, 122), "Đảo Cát Bà · 500 ml", 30, (222, 240, 250))
    o = lathe("nhan", [(0.0331, 0.082), (0.0331, 0.128)], mat("nhan_nuoc", rough=0.35, tex=label("nuoc", 1024, 256, "white", draw)), 48)
    for l in o.data.uv_layers[0].data:
        l.uv.x += 0.25  # chữ quay ra mặt trước
    cap = [(0.0, 0.2225), (0.013, 0.2225), (0.0146, 0.221), (0.0146, 0.2075), (0.012, 0.2075)]
    ribs = np.tile([1, 1, 0.55, 0.55], 32)
    im = np.ones((8, 128, 3)) * np.array(hexc("2f7fd0")) * (0.75 + 0.25 * ribs)[None, :, None]
    lathe("nap", cap[::-1], mat("nap", rough=0.4, tex=save("nap", im)), 32)


def dua():
    # Dừa xiêm gọt trọc: vỏ xơ trắng ngà, chóp nhọn vạt phẳng, vòng xơ nâu quanh miệng, ống hút (ảnh các hàng dừa gọt).
    w, h = 512, 512
    v = (np.arange(h) / h)[::-1, None] * np.ones((1, w))
    fib = noise(w, h, 128) * 0.5 + noise(w, h, 40) * 0.5
    stretched = np.asarray(Image.fromarray((fib[:64] * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255
    f = fbm(w, h, 5)
    base = mixc(hexc("f3ead3"), hexc("d9c49a"), np.clip(f * 0.9 - 0.15 + (stretched - 0.5) * 0.7, 0, 1))
    ring = np.clip(1 - np.abs(v - 0.865) / 0.035 + (stretched - 0.5) * 1.6, 0, 1) * (v > 0.80) * (v < 0.92)
    base = mixc(base, 0, ring) + ring[..., None] * np.array(hexc("9c6d3b")) * (0.8 + 0.4 * stretched[..., None])
    top = v > 0.905
    base[top] = np.array(hexc("fbf8ee"))
    prof = smooth_prof([(0.0, 0.0), (0.040, 0.0), (0.058, 0.012), (0.066, 0.040), (0.064, 0.068), (0.050, 0.092), (0.030, 0.106)], 6)
    m = mat("dua", rough=0.75, tex=save("dua", base), normal=bump("dua_n", stretched * 0.7 + f * 0.4, 2.2))
    lathe("dua", prof + [(0.022, 0.107), (0.019, 0.101), (0.0, 0.100)], m, 56)
    tube("ong_hut", [(0.004, 0, 0.09), (0.007, 0, 0.135), (0.010, 0, 0.158), (0.019, 0, 0.170), (0.036, 0, 0.176)], 0.0030, mat("ong_hut", "3fae6a", 0.35), 12)


def mat_ong():
    # Chai dẹt vai tròn, nắp đen, mật nâu vàng, nhãn sáng: theo ảnh mật ong hoa rừng Cát Bà (hoaphuong.gov.vn, Sun World).
    body = smooth_prof([(0.0, 0.002), (0.034, 0.0), (0.040, 0.006), (0.041, 0.05), (0.040, 0.092), (0.033, 0.112), (0.018, 0.122), (0.0125, 0.128)], 4)
    lathe("mat", [(r * 0.93, z * 0.985 + 0.002) for r, z in body if z < 0.112] + [(0.0, 0.110)], mat("mat", "8a3d04", 0.12), 48, 3.4, 0.56)
    lathe("chai", body + [(0.0125, 0.140)], mat("thuy_tinh", "e9a03c", 0.04, alpha=0.18, spec=0.9), 56, 3.0, 0.6)
    lathe("nap", [(0.0125, 0.131), (0.0155, 0.131), (0.0155, 0.148), (0.0145, 0.150), (0.0, 0.150)], mat("nap_den", "191614", 0.35), 32)

    def draw(d, im):
        d.rectangle([10, 10, 501, 501], outline=(176, 112, 28), width=8)
        for i, (x, y) in enumerate([(170, 92), (222, 92), (196, 137), (248, 137), (274, 92), (300, 137), (326, 92)]):
            d.regular_polygon((x + 8, y, 29), 6, 30, fill=[(240, 178, 48), (222, 146, 24), (247, 200, 92)][i % 3], outline=(150, 88, 14))
        text(d, (256, 222), "MẬT ONG", 78, (120, 62, 10))
        text(d, (256, 296), "HOA RỪNG", 54, (60, 98, 40))
        text(d, (256, 366), "ĐẢO CÁT BÀ", 50, (120, 62, 10))
        text(d, (256, 444), "500 ml", 34, (90, 70, 50))
    m = mat("nhan_mat", rough=0.5, tex=label("mat", 512, 512, (253, 246, 226), draw))

    def lab(u, v):
        x = (u - 0.5) * 0.058
        k = (max(1 - (abs(x) / 0.0412) ** 3.0, 0)) ** (1 / 3.0) * 0.0412 * 0.6
        return (x, -k - 0.0006, 0.022 + v * 0.060)
    grid("nhan", lab, 16, 1, m, False)


def non_la():
    # Nón lá: chóp 40 cm, 16 vành tre, lớp lá trắng ngà, quai vải.
    w, h = 1024, 512
    v = (np.arange(h) / h)[:, None] * np.ones((1, w))
    streak = noise(w, 8, 160)[:1] * 0.6 + noise(w, 8, 60)[:1] * 0.4
    f = fbm(w, h, 5)
    c = mixc(hexc("f1e4bd"), hexc("d3b983"), np.clip(streak * 0.8 * np.ones((h, 1)) + f * 0.5 - 0.25, 0, 1))
    c *= (0.90 + 0.10 * np.clip(np.abs(((v * 16) % 1) - 0.5) * 9, 0, 1))[..., None]
    c[v > 0.985] = hexc("b08a4a")
    m = mat("la", rough=0.55, tex=save("non", c[::-1]), normal=bump("non_n", (streak * np.ones((h, 1))) * 0.6 + f * 0.3, 1.5), two=True)
    lathe("non", [(0.205 * (i / 24) ** 0.97 + 0.0004, 0.165 * (1 - i / 24)) for i in range(25)], m, 64)
    lathe("vanh", [(0.200, 0.002), (0.2065, -0.001), (0.2065, 0.003), (0.200, 0.004)], mat("tre", "a67c3d", 0.6), 64)
    tube("quai", [(math.cos(a) * 0.125, 0.0, 0.045 - math.sin(a) * 0.22) for a in np.linspace(0, math.pi, 25)], 0.0032, mat("quai", "c23a55", 0.8), 6)


def ban_do():
    # Bờ biển, đồi núi thật của Cát Bà lấy từ data/minimap_dao.png (Copernicus, OSM), in lên tờ giấy gấp.
    a = np.asarray(Image.open("data/minimap_dao.png").convert("RGB").resize((1024, 799), Image.BILINEAR), np.float32) / 255
    a = a[50:690]
    land = np.clip((a[..., 0] - 0.5) * 12 + 0.5, 0, 1)
    shade = 1 + (a[..., 1:2] - 0.53) * 1.1
    g = mixc(hexc("dfe3b4"), hexc("79a86a"), np.clip((a[..., 2] - 0.02) * 5, 0, 1)) * shade
    c = mixc(hexc("9fd0e4"), 0, land) + land[..., None] * g
    edge = np.clip(1 - np.abs(a[..., 0] - 0.5) * 9, 0, 1)
    c *= (1 - 0.35 * edge)[..., None]
    im = Image.fromarray(np.clip(c * 255, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for x in range(0, 1024, 128):
        d.line([(x, 0), (x, 640)], fill=(140, 178, 192), width=1)
    for y in range(0, 640, 128):
        d.line([(0, y), (1024, y)], fill=(140, 178, 192), width=1)
    d.rectangle([5, 5, 1018, 634], outline=(250, 246, 232), width=12)
    d.rectangle([690, 520, 990, 606], fill=(250, 246, 232), outline=(120, 84, 40), width=3)
    text(d, (840, 550), "ĐẢO CÁT BÀ", 38, (150, 40, 30))
    text(d, (840, 586), "Hải Phòng", 24, (70, 70, 70))
    m = mat("giay", rough=0.8, tex=save("bando", im), two=True)
    folds = 6

    def fn(u, v):
        k = u * folds
        z = abs((k % 2) - 1) if u < 1 else 1.0
        return ((u - 0.5) * 0.36, (v - 0.5) * 0.235, 0.022 * z + 0.004 * abs(v - 0.5))
    o = grid("ban_do", fn, folds * 2, 2, m, False)
    o.data.shade_flat()


def balo(worn=False):
    # Balo du lịch vải khoảng 20 lít: thân bo tròn, nắp phủ, túi trước, hai túi hông, quai đeo đệm.
    w = 512
    weave = (np.indices((w, w)).sum(0) % 4 < 2) * 0.10 + noise(w, w, 200) * 0.25 + fbm(w, w, 6) * 0.45
    def cloth(n, c):
        return mat(n, rough=0.85, tex=save(n, np.array(hexc(c)) * (0.72 + 0.42 * weave[..., None])), normal=bump(n + "_n", weave, 1.2), spec=0.2)
    green, dark, tan = cloth("vai", "56663f"), cloth("vai_dam", "333b2a"), mat("da", "8a5a32", 0.55)
    metal, zipm = mat("khoa", "c9c2b0", 0.3, metal=1.0), mat("khoa_keo", "1d1f1a", 0.5)
    # Trục: X ngang, -Y mặt ngoài (xa lưng), Z cao; gốc = giữa mặt lưng.
    def slim(v):
        if v.co.z > 0:
            v.co.x *= 0.86
            v.co.y = v.co.y * 0.78 + 0.013
    rbox("than", (0.29, 0.135, 0.42), (0, -0.070, 0), green, 0.045, 6, slim)
    rbox("lung", (0.24, 0.02, 0.37), (0, -0.006, -0.01), dark, 0.009, 3)
    rbox("tui_truoc", (0.215, 0.065, 0.19), (0, -0.150, -0.085), green, 0.026, 5)
    rbox("nap_tui", (0.222, 0.074, 0.055), (0, -0.150, 0.008), dark, 0.018, 4)
    rbox("nap", (0.268, 0.140, 0.085), (0, -0.074, 0.183), dark, 0.036, 6)
    for s in (-1, 1):
        rbox("tui_hong", (0.05, 0.095, 0.16), (s * 0.150, -0.070, -0.115), dark, 0.020, 5)
        rbox("day_nap", (0.024, 0.006, 0.17), (s * 0.068, -0.1420, 0.100), tan, 0.0025, 2)
        rbox("dai_tui", (0.022, 0.006, 0.075), (s * 0.068, -0.1885, -0.012), tan, 0.0025, 2)
        rbox("khoa", (0.032, 0.006, 0.022), (s * 0.068, -0.1925, -0.035), metal, 0.0025, 2)
        if worn:
            continue
        # quai đeo vòng qua vai: bản 5 cm
        path = [(s * 0.055, -0.01, 0.165), (s * 0.075, 0.045, 0.205), (s * 0.098, 0.115, 0.19), (s * 0.118, 0.172, 0.12), (s * 0.128, 0.182, 0.03), (s * 0.135, 0.150, -0.06), (s * 0.140, 0.075, -0.130), (s * 0.130, 0.0, -0.165)]
        P = [Vector(p) for p in path]
        Q = []
        for i in range(len(P) - 1):
            a, b, c, e = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
            for k in range(5):
                t = k / 5
                Q.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3))
        Q.append(P[-1])

        def strap(u, v, Q=Q, s=s):
            j = round(v * (len(Q) - 1))
            dd = (Q[min(j + 1, len(Q) - 1)] - Q[max(j - 1, 0)]).normalized()
            side = Vector((1, 0, 0)) - dd * dd.x
            side.normalize()
            a = u * math.tau
            half = 0.024 if v < 0.72 else 0.012
            q = lambda x: math.copysign(abs(x) ** 0.5, x)
            return Q[j] + side * q(math.cos(a)) * half + dd.cross(side) * q(math.sin(a)) * 0.0055
        grid("quai", strap, 16, len(Q) - 1, dark)
    if worn:
        body_straps(dark)
    tube("tay_xach", [(-0.035, -0.012, 0.205), (-0.03, -0.012, 0.236), (0, -0.012, 0.246), (0.03, -0.012, 0.236), (0.035, -0.012, 0.205)], 0.0065, dark, 8)
    tube("keo", [(-0.106, -0.158, -0.022), (0, -0.186, -0.0225), (0.106, -0.158, -0.022)], 0.0025, zipm, 6)


def body_straps(m):
    """Quai của balo đang đeo: ôm sát áo nhân vật (dò mặt áo trong characters/player.glb). Vị trí balo trên lưng: PACK_AT ở bag_world.gd."""
    from mathutils.bvhtree import BVHTree
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath="characters/player.glb")
    new = [o for o in bpy.data.objects if o not in before]
    coat = [o for o in new if o.name.startswith("quan_ao")][0]
    M = coat.matrix_world
    tree = BVHTree.FromPolygons([M @ v.co for v in coat.data.vertices], [tuple(p.vertices) for p in coat.data.polygons])
    lines = []
    for s in (-1, 1):
        pts = []
        for a in np.radians(np.linspace(28, 222, 26)):  # sau lưng, qua vai, xuống ngực
            t = (math.degrees(a) - 28) / 194
            c = Vector((s * (0.085 + 0.018 * math.sin(t * math.pi)), -0.02, 1.29))
            d = Vector((0, math.cos(a), math.sin(a)))
            hit = tree.ray_cast(c, d)
            pts.append((hit[0] + d * 0.008, d))
        for t in np.linspace(0.08, 1, 14):  # luồn dưới nách ra đáy balo
            a = math.radians(38 + 112 * t)
            d = Vector((s * math.sin(a), -math.cos(a), 0))
            hit = tree.ray_cast(Vector((0, -0.02, 1.165 - 0.085 * t)), d)
            pts.append((hit[0] + d * 0.007, d))
        lines.append(pts)
    for o in new:
        bpy.data.objects.remove(o)
    for pts in lines:
        P = [Vector((-p.x, -(p.y - 0.110), p.z - 1.235)) for p, _ in pts]
        N = [Vector((-n.x, -n.y, n.z)) for _, n in pts]
        for _ in range(3):
            P = [P[0]] + [(P[i - 1] + P[i] * 2 + P[i + 1]) / 4 for i in range(1, len(P) - 1)] + [P[-1]]

        def strap(u, v, P=P, N=N):
            j = round(v * (len(P) - 1))
            dd = (P[min(j + 1, len(P) - 1)] - P[max(j - 1, 0)]).normalized()
            n = (N[j] - dd * N[j].dot(dd)).normalized()
            a = u * math.tau
            half = 0.023 if j < 25 else 0.012
            q = lambda x: math.copysign(abs(x) ** 0.5, x)
            return P[j] + dd.cross(n) * q(math.cos(a)) * half + n * q(math.sin(a)) * 0.006
        grid("quai", strap, 16, len(P) - 1, m)


# ---------- món từ Poly Haven ----------
def ph(asset, keep=None, tint=None, size=512):
    bpy.ops.import_scene.gltf(filepath=f"{PH}/{asset}/m.gltf")
    for o in list(bpy.context.scene.objects):
        if keep and o.type == "MESH" and o.name not in keep:
            bpy.data.objects.remove(o)
    for im in bpy.data.images:
        if im.size[0] == 0:
            continue
        diff = "diff" in im.name or "diff" in im.filepath
        src = bpy.path.abspath(im.filepath) if im.filepath else ""
        if tint and diff:
            im.pack()
            a = np.empty(im.size[0] * im.size[1] * 4, np.float32)
            im.pixels.foreach_get(a)
            a = a.reshape(-1, 4)
            a[:, :3] = tint(a[:, :3])
            im.pixels.foreach_set(a.ravel())
            im.update()
        im.scale(size, size)
        im.pack()


def orange(c):
    lum = c @ np.array([0.3, 0.55, 0.15], np.float32)
    k = np.clip(lum / max(float(np.median(lum)), 1e-3), 0.35, 1.45)[:, None]
    o = np.array(hexc("e8811a"), np.float32) * k ** 0.8
    green = np.clip((c[:, 1] - c[:, 0]) * 1.2, 0, 0.16)[:, None]
    return np.clip(o * (1 - green) + np.array(hexc("b9b03a"), np.float32) * k * green, 0, 1)


def cam():
    # Cam giấy Gia Luận: quả nhỏ, dẹt nhẹ, vỏ vàng cam còn ửng xanh (ảnh Báo Nông nghiệp và Môi trường).
    ph("food_lime_01", tint=orange)
    src = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    leaf = mat("la_cam", "3f7a2c", 0.45, two=True)
    for i, (x, y, z, r) in enumerate([(0, 0, 0, 0.2), (0.067, 0.012, 0, 2.1), (0.030, 0.060, 0, 4.0), (0.033, 0.024, 0.050, 5.2)]):
        o = src if i == 0 else src.copy()
        if i:
            bpy.context.scene.collection.objects.link(o)
        o.parent = None
        o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(r, 4, "Z") @ Matrix.Rotation(0.25 * (i % 3 - 1), 4, "X") @ Matrix.Diagonal((1.06, 1.06, 0.80, 1)) @ src.matrix_world.to_3x3().to_4x4() if i == 0 else Matrix.Translation((x, y, z)) @ Matrix.Rotation(r, 4, "Z") @ Matrix.Rotation(0.25 * (i % 3 - 1), 4, "X") @ BASE
        if i == 0:
            BASE = Matrix.Rotation(-r, 4, "Z") @ o.matrix_world
    for a in (0.5, 2.3):
        def fn(u, v, a=a):
            wide = math.sin(min(v * 1.02, 1) * math.pi) ** 0.7 * 0.012
            p = Vector((0.004 + v * 0.046, (u - 0.5) * 2 * wide, 0.111 + 0.012 * math.sin(v * 3) - abs(u - 0.5) * -0.006))
            return Matrix.Translation((0.033, 0.024, 0)) @ Matrix.Rotation(a, 4, "Z") @ p
        grid("la", fn, 4, 8, leaf, False)
    tube("cuong", [(0.033, 0.024, 0.104), (0.031, 0.026, 0.122)], 0.0016, mat("cuong", "5c5a2c", 0.7), 6)


def khoai_lang():
    ph("sweet_potato")
    for o in bpy.context.scene.objects:  # nằm ngang, không dựng đứng
        o.matrix_world = Matrix.Rotation(math.pi / 2, 4, "Y") @ o.matrix_world


def decimate(limit):
    ms = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    n = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in ms)
    if n > limit:
        for o in ms:
            m = o.modifiers.new("d", "DECIMATE")
            m.ratio = limit / n


# id: (hàm dựng, hướng chụp, xoay hình quanh trục nhìn)
ITEMS = {
    "banh_mi_cay": (banh_mi_cay, (0.55, -1, 1.0)), "chuoi": (lambda: ph("bananas", ["bananas_bunch"]), (0.6, -1, 0.5)),
    "cam": (cam, (0.4, -1, 0.7)), "khoai_lang": (khoai_lang, (0.5, -1, 0.6)),
    "ca_hop": (lambda: ph("long_life_food", ["long_life_food_sardines"]), (0.35, -1, 1.1)),
    "nuoc_suoi": (nuoc_suoi, (0.0, -1, 0.28)), "dua": (dua, (0.3, -1, 0.5)), "sua": (lambda: ph("long_life_food", ["long_life_food_milk"]), (0.55, -1, 0.35)),
    "mat_ong": (mat_ong, (0.28, -1, 0.2)), "hop_y_te": (lambda: ph("medical_box"), (-0.4, 1, 0.9)), "bang_gac": (lambda: ph("medical_tape"), (0.5, -1, 0.75)),
    "den_pin": (lambda: ph("small_plastic_torch"), (0.9, -0.9, 0.7)), "ong_nhom": (lambda: ph("binoculars"), (0.5, -1, 0.8)),
    "non_la": (non_la, (0.2, -1, 0.42)), "mu_vai": (lambda: ph("fishermans_hat"), (0.5, -1, 0.55)), "ban_do": (ban_do, (0.0, -1, 1.7)),
    "balo": (balo, (0.55, -1, 0.35)), "balo_deo": (lambda: balo(True), None),
}


def icon(path, view):
    s = bpy.context.scene
    dg = bpy.context.evaluated_depsgraph_get()
    P = np.array([tuple(o.matrix_world @ v.co) for o in s.objects if o.type == "MESH" for v in o.evaluated_get(dg).data.vertices])
    d = Vector(view).normalized()
    rot = (-d).to_track_quat("-Z", "Y")
    R, U = np.array(rot @ Vector((1, 0, 0))), np.array(rot @ Vector((0, 1, 0)))
    a, b = P @ R, P @ U
    size = max(np.ptp(a), np.ptp(b)) * 1.09
    mid = Vector(R) * float((a.max() + a.min()) / 2) + Vector(U) * float((b.max() + b.min()) / 2) + d * float((P @ np.array(d)).mean())
    cam_ = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam_.data.type, cam_.data.ortho_scale, cam_.data.clip_start = "ORTHO", size, 0.001
    cam_.matrix_world = Matrix.Translation(mid + d * size * 4) @ rot.to_matrix().to_4x4()
    s.collection.objects.link(cam_)
    s.camera = cam_
    for off, power, col in (((-1.0, 0.9, 1.6), 1.0, (1, 0.96, 0.9)), ((1.5, 0.2, 0.6), 0.35, (0.8, 0.9, 1)), ((0.4, 1.4, -1.2), 0.6, (1, 1, 1))):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA"))
        l.data.size, l.data.energy, l.data.color = size * 1.6, power * 72 * size * size, col
        p = mid + (Vector(R) * off[0] + Vector(U) * off[1] + d * off[2]) * size * 1.4
        l.matrix_world = Matrix.Translation(p) @ (mid - p).to_track_quat("-Z", "Y").to_matrix().to_4x4()
        s.collection.objects.link(l)
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.66, 0.72, 1)
    s.render.engine, s.cycles.samples, s.cycles.use_denoising = "CYCLES", 48, False
    s.render.film_transparent, s.view_settings.view_transform = True, "Standard"
    s.render.resolution_x = s.render.resolution_y = 512
    s.render.image_settings.color_mode = "RGBA"
    s.render.filepath = f"{TMP}/icon.png"
    bpy.ops.render.render(write_still=True)
    im = Image.open(s.render.filepath).convert("RGBa").resize((256, 256), Image.LANCZOS).convert("RGBA")
    im.save(path, quality=90, method=6)


def clean_images(path):
    """Nén lại ảnh trong GLB thành JPEG thường: bộ đọc JPEG của Godot không nhận vài ảnh Blender ghi ra."""
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    d, data = json.loads(b[20:20 + n]), b[28 + n:]
    owner = {im["bufferView"]: im for im in d.get("images", [])}
    out = bytearray()
    for i, v in enumerate(d["bufferViews"]):
        raw = data[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
        if i in owner:
            f = io.BytesIO()
            Image.open(io.BytesIO(raw)).convert("RGB").save(f, "JPEG", quality=86, subsampling=2)
            raw, owner[i]["mimeType"] = f.getvalue(), "image/jpeg"
        out += b"\0" * (-len(out) % 4)
        v["byteOffset"], v["byteLength"] = len(out), len(raw)
        out += raw
    out += b"\0" * (-len(out) % 4)
    d["buffers"] = [{"byteLength": len(out)}]
    j = json.dumps(d, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(out)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(out), b"BIN\0") + out)


only = ARG.get("only", "").split(",") if ARG.get("only") else list(ITEMS)
for id_ in only:
    make, view = ITEMS[id_]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.preferences.addon_enable(module="cycles")
    make()
    bpy.context.view_layer.update()
    decimate(5000)
    if view:
        icon(f"{OUT}/{id_}.webp", view)
    for o in list(bpy.context.scene.objects):
        if o.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{id_}.glb", export_format="GLB", export_apply=True, export_image_format="JPEG", export_image_quality=85, export_tangents=False)
    clean_images(f"{OUT}/{id_}.glb")
    print("XONG", id_, os.path.getsize(f"{OUT}/{id_}.glb") // 1024, "KB", flush=True)
