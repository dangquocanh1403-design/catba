"""Dựng động vật (chó cỏ, mèo ta, khỉ vàng, gà ta, bồ câu, chim sẻ, cò trắng, diều hâu) -> data/animals.json, animals.u8, characters/animal_*.webp.

    python3 make-animals.py --out=<thư mục godot> [--cache=<thư mục> --only=cho,meo]      (cần: pip install bpy numpy scipy scikit-image pillow)

Tự dựng hoàn toàn, không dùng mô hình có sẵn: thân là khối trơn ghép từ các đoạn nón (trường khoảng cách), lông vũ là dải mỏng, ảnh lông vẽ
bằng công thức ngay trên bề mặt. Mỗi con có ba bản lưới (gần, vừa, xa). Động tác tính từ quỹ đạo bàn chân rồi nướng thành ma trận xương;
scripts/animals.gd uốn lưới trong shader. Hệ trục Godot: đầu nhìn về -Z, Y lên trên, mét. Tỉ lệ theo ảnh chụp (đã xem, không chép): ESTIMATED.
"""
import sys, os, json, math, pickle
os.environ.setdefault('OMP_NUM_THREADS', '1')
import numpy as np
from multiprocessing import Pool

ARG = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--"))
V = lambda *a: np.array(a, float)
lerp = lambda a, b, t: a + (b - a) * t
sstep = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


# ---------- nhiễu ----------
_R = np.random.default_rng(7).random((64, 64, 64)).astype(np.float32)


def noise(p):
    i = np.floor(p).astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * _R[(i[..., 0] + dx) & 63, (i[..., 1] + dy) & 63, (i[..., 2] + dz) & 63]
    return out


def fbm(p, n=3):
    return sum(noise(p * 2 ** k + 17.3 * k) * 0.5 ** k for k in range(n)) / sum(0.5 ** k for k in range(n))


# ---------- hình khối ----------
class Shape:
    """Các đoạn nón tròn: (xương, a, b, bán kính a, bán kính b, độ hoà, dẹt). dẹt = [(hướng, hệ số < 1)]. Tên xương kết thúc bằng L thì tự thêm bên R."""

    def __init__(self):
        self.prims, self.strips, self.balls = [], [], []

    def add(self, bone, a, b, ra, rb, k=0.02, flat=(), cut=False):
        for m in ((1, -1) if bone.endswith("L") else (1,)):
            mm = V(m, 1, 1)
            self.prims.append((bone if m == 1 else bone[:-1] + "R", V(*a) * mm, V(*b) * mm, ra, rb, k, [(V(*d) * mm / np.linalg.norm(d), f) for d, f in flat], cut))

    def strip(self, bone, pts, widths, nrm, part, both=True):
        """Lông vũ: dải mỏng theo đường pts, bề rộng widths, mặt quay về nrm."""
        for m in ((1, -1) if both else (1,)):
            mm = V(m, 1, 1)
            self.strips.append((bone if m == 1 or not bone.endswith("L") else bone[:-1] + "R", [V(*p) * mm for p in pts], widths, V(*nrm) * mm, part))

    def ball(self, bone, c, r, part):
        for m in (1, -1):
            self.balls.append((bone, V(*c) * V(m, 1, 1), r, part))

    @staticmethod
    def one(p, pr):
        _, a, b, ra, rb, _, flat, _ = pr
        p, a, b = p.astype(np.float32), a.astype(np.float32), b.astype(np.float32)
        flat = [(d.astype(np.float32), f) for d, f in flat]
        ba = b - a
        L2 = max(ba @ ba, 1e-9)
        t = np.clip((p - a) @ ba / L2, 0, 1)
        q = p - (a + t[..., None] * ba)
        lo = 1.0
        for d, f in flat:
            q = q + (q @ d)[..., None] * d * (1 / f - 1)
            lo = min(lo, f)
        n = np.sqrt((q * q).sum(-1))
        r = ra + (rb - ra) * t
        return (n - r) * (lo + (1 - lo) * np.clip(n / max(r.max() if hasattr(r, "max") else r, 1e-4) - 1, 0, 1)) if lo < 1 else n - r

    def sdf(self, p):
        d = None
        for pr in self.prims:
            e = self.one(p, pr).astype(np.float32)
            k = pr[5]
            if d is None:
                d = e
            elif pr[7]:
                h = np.clip(0.5 - 0.5 * (d + e) / k, 0, 1)
                d = d + (-e - d) * h + k * h * (1 - h)
            else:
                h = np.clip(0.5 + 0.5 * (d - e) / k, 0, 1)
                d = d + (e - d) * h - k * h * (1 - h)
        return d

    def grad(self, p, h):
        return unit(np.stack([self.sdf(p + V(*e) * h) - self.sdf(p - V(*e) * h) for e in np.eye(3)], -1))

    def weights(self, p, bones, tau):
        D = np.full((len(p), len(bones)), 9.0)
        for pr in self.prims:
            if not pr[7]:
                j = bones.index(pr[0])
                D[:, j] = np.minimum(D[:, j], self.one(p, pr))
        W = np.exp(-(D - D.min(1, keepdims=True)) / tau)
        o = np.argsort(-W, 1)[:, :4]
        w = np.take_along_axis(W, o, 1)
        w[w < 0.03] = 0
        return o, w / w.sum(1, keepdims=True)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# ---------- động tác ----------
def rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def turn(a, b):
    a, b = unit(a), unit(b)
    v, c = np.cross(a, b), a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / max(1 + c, 1e-6)


class Rig:
    """bones: tên -> (cha, vị trí khớp gốc). legs: tên -> (ba khớp + bàn, chiều gập)."""

    def __init__(self, bones, legs=()):
        self.names, self.parent, self.at, self.legs = list(bones), {b: v[0] for b, v in bones.items()}, {b: V(*v[1]) for b, v in bones.items()}, dict(legs)

    def frame(self, move=(0, 0, 0), rot=None, feet=None):
        """rot: xương -> ma trận xoay thêm. feet: chân -> (điểm cổ chân, góc bàn, hướng gập)."""
        rot, feet = rot or {}, feet or {}
        R, P = {}, {}
        owned = {b: leg for leg, ch in self.legs.items() for b in ch[0]}
        for b in self.names:
            if b in P:
                continue
            par = self.parent[b]
            R0 = R[par] if par else np.eye(3)
            P[b] = P[par] + R0 @ (self.at[b] - self.at[par]) if par else self.at[b] + V(*move)
            if b in owned and owned[b] in feet:
                self._leg(self.legs[owned[b]], feet[owned[b]], R0, P[b], R, P)
            else:
                R[b] = R0 @ rot.get(b, np.eye(3))
        return np.array([[*np.c_[R[b], P[b] - R[b] @ self.at[b]].reshape(-1)] for b in self.names]).reshape(-1, 3, 4)

    def _leg(self, leg, foot, R0, root, R, P):
        (u, l, m, w), bend = leg
        toe, pitch, flat = V(*foot[0]), foot[1], foot[2]
        rm = rx(pitch)
        ank = toe - rm @ (self.at[w] - self.at[m])  # đốt cuối xoay theo góc pitch, cổ bàn chân nằm đúng điểm toe
        a, b = np.linalg.norm(self.at[l] - self.at[u]), np.linalg.norm(self.at[m] - self.at[l])
        d = ank - root
        n = np.linalg.norm(d)
        if n > (a + b) * 0.998:
            d *= (a + b) * 0.998 / n
            n = (a + b) * 0.998
        n = max(n, abs(a - b) * 1.02)
        x = (a * a - b * b + n * n) / (2 * n)
        h = math.sqrt(max(a * a - x * x, 0))
        e = unit(d)
        pole = V(foot[3] if len(foot) > 3 else 0, 0.0, bend) if len(foot) < 5 else V(*foot[4])
        side = unit(pole - e * (pole @ e))
        knee = root + e * x + side * h
        R[u] = turn(R0 @ (self.at[l] - self.at[u]), knee - root) @ R0
        P[u], P[l] = root, knee
        end = root + d
        R[l] = turn(R[u] @ (self.at[m] - self.at[l]), end - knee) @ R[u]
        P[m], R[m] = end, rm
        P[w], R[w] = end + rm @ (self.at[w] - self.at[m]), rx(flat)


def track(ph, duty, reach, lift, back=0.5):
    """Quỹ đạo bàn chân: chạm đất trôi lùi đều, nhấc lên đưa về trước. Trả về (z, y, trong pha nhấc 0..1 hay -1)."""
    ph %= 1.0
    if ph < duty:
        return lerp(-reach, reach, ph / duty), 0.0, -1.0
    t = (ph - duty) / (1 - duty)
    s = t * t * (3 - 2 * t)
    return lerp(reach, -reach, s), lift * math.sin(math.pi * t) ** 0.8, t


def loop(n, f):
    return [f(i / n) for i in range(n)]


S = lambda t, k=1, o=0.0: math.sin(2 * math.pi * (k * t + o))
bump = lambda t, a, b, w=0.05: float(sstep(a - w, a + w, t) - sstep(b - w, b + w, t))
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "animal_species.py"), encoding="utf-8").read())


# ---------- lưới, ảnh ----------
def unwrap_and_thin(sp, wants):
    import bpy
    from skimage.measure import marching_cubes
    sh, res = sp["shape"], sp["res"]
    pts = np.array([q for pr in sh.prims for q in (pr[1] - max(pr[3], pr[4]), pr[1] + max(pr[3], pr[4]), pr[2] - max(pr[3], pr[4]), pr[2] + max(pr[3], pr[4]))])
    lo, hi = pts.min(0) - res * 3, pts.max(0) + res * 3
    n = np.ceil((hi - lo) / res).astype(int)
    ax = [lo[i] + res * np.arange(n[i]) for i in range(3)]
    vol = np.zeros(n, np.float32)
    for i in range(0, n[0], 8):
        g = np.stack(np.meshgrid(ax[0][i:i + 8], ax[1], ax[2], indexing="ij"), -1).astype(np.float32)
        vol[i:i + 8] = sh.sdf(g)
    vs, fs, _, _ = marching_cubes(vol, 0.0)
    vs = vs * res + lo
    for c in (bpy.data.objects, bpy.data.meshes):
        for o in list(c):
            c.remove(o)

    def obj(name, vv, ff):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in vv], [], [tuple(int(i) for i in f) for f in ff])
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        return o

    def thin(o, want):
        bpy.context.view_layer.objects.active = o
        t = len(o.data.polygons)
        if t > want:
            md = o.modifiers.new("giam", "DECIMATE")
            md.ratio = want / t
            bpy.ops.object.modifier_apply(modifier=md.name)

    body = obj("than", vs, fs[:, ::-1])
    thin(body, wants[0])
    # lông vũ, mắt: phần riêng, không giảm chung với thân
    ev, ef, epart, ebone = [], [], [], []
    for bone, line, wd, nr, part in sh.strips:
        for i, p in enumerate(line):
            d = unit(line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)])
            s = unit(np.cross(d, nr))
            ev += [p - s * wd[i] / 2, p + s * wd[i] / 2]
            ebone += [bone] * 2
        b = len(ev) - 2 * len(line)
        for i in range(len(line) - 1):
            ef.append((b + 2 * i, b + 2 * i + 1, b + 2 * i + 3, b + 2 * i + 2))
            epart.append(part)
    nstrip = len(ef)
    for bone, c, r, part in sh.balls:
        b, nu, nv = len(ev), 8, 5
        for j in range(nv + 1):
            for i in range(nu):
                a, e = 2 * math.pi * i / nu, math.pi * j / nv
                ev.append(c + r * V(math.sin(e) * math.cos(a), math.cos(e), math.sin(e) * math.sin(a)))
                ebone.append(bone)
        for j in range(nv):
            for i in range(nu):
                ef.append((b + j * nu + i, b + j * nu + (i + 1) % nu, b + (j + 1) * nu + (i + 1) % nu, b + (j + 1) * nu + i))
                epart.append(part)
    nb, npoly = len(body.data.vertices), len(body.data.polygons)
    V0 = np.array([v.co[:] for v in body.data.vertices])
    F0 = [tuple(p.vertices) for p in body.data.polygons]
    allo = obj("ca", list(V0) + ev, F0 + [tuple(i + nb for i in f) for f in ef])
    bpy.context.view_layer.objects.active = allo
    allo.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.004, area_weight=0.3)
    # mặt được chụp ảnh lớn hơn (đầu nhiều chi tiết)
    bpy.ops.object.mode_set(mode="OBJECT")
    me = allo.data
    if sp.get("face"):
        c, r, k = sp["face"]
        big = [np.linalg.norm(np.mean([np.array(me.vertices[i].co) for i in p.vertices], 0) - V(*c)) < r for p in me.polygons]
        bpy.ops.object.mode_set(mode="EDIT")
        import bmesh
        bm = bmesh.from_edit_mesh(me)
        uvl = bm.loops.layers.uv.active
        # phóng từng mảnh UV thuộc đầu
        seen = set()
        bm.faces.ensure_lookup_table()
        for f in bm.faces:
            if f.index in seen:
                continue
            isl, todo = [], [f]
            seen.add(f.index)
            while todo:
                g = todo.pop()
                isl.append(g)
                for l in g.loops:
                    for l2 in l.edge.link_loops:
                        if l2.face.index not in seen and (l2[uvl].uv - l.link_loop_next[uvl].uv).length < 1e-6 and (l2.link_loop_next[uvl].uv - l[uvl].uv).length < 1e-6:
                            seen.add(l2.face.index)
                            todo.append(l2.face)
            if np.mean([big[g.index] for g in isl]) > 0.5:
                for g in isl:
                    for l in g.loops:
                        l[uvl].uv *= k
        bmesh.update_edit_mesh(me)
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
        bpy.ops.object.mode_set(mode="OBJECT")
    uv = me.uv_layers.active.data

    def grab(o, polys):
        """-> đỉnh tách theo UV, tam giác"""
        d = o.data
        ul = d.uv_layers.active.data
        key, vi, uu, tri, fp = {}, [], [], [], []
        for p in polys:
            ids = []
            for li in p.loop_indices:
                k = (d.loops[li].vertex_index, round(ul[li].uv[0], 5), round(ul[li].uv[1], 5))
                if k not in key:
                    key[k] = len(vi)
                    vi.append(k[0])
                    uu.append((ul[li].uv[0], 1 - ul[li].uv[1]))
                ids.append(key[k])
            for j in range(1, len(ids) - 1):
                tri.append((ids[0], ids[j], ids[j + 1]))
                fp.append(p.index)
        P = np.array([d.vertices[i].co[:] for i in vi]).reshape(-1, 3)
        return P, np.array(uu).reshape(-1, 2), np.array(tri, int).reshape(-1, 3), np.array(vi, int), np.array(fp, int)

    polys = list(me.polygons)
    ex = grab(allo, polys[npoly:])
    ebone_v = [ebone[i - nb] for i in ex[3]]
    epart_f = [epart[i - npoly] for i in ex[4]]
    lods = []
    import bmesh
    for lv, want in enumerate(wants):
        o = allo.copy()
        o.data = allo.data.copy()
        bpy.context.collection.objects.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in range(nb, len(bm.verts))], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        thin(o, want)
        lods.append(grab(o, list(o.data.polygons)))
    return lods, ex, ebone_v, epart_f, nstrip


def paint(sp, lod0, ex, epart, size):
    """Vẽ ảnh cho từng bộ lông: mỗi điểm ảnh biết vị trí gốc trên con vật."""
    from scipy import ndimage
    pos, nrm = np.zeros((size, size, 3)), np.zeros((size, size, 3))
    part = np.zeros((size, size), int)
    sh = sp["shape"]
    names = ["than"] + sorted(set(epart))

    def raster(P, uv, tri, parts, eN=None):
        for f, t in enumerate(tri):
            q = uv[t] * size - 0.5
            x0, y0 = np.floor(q.min(0)).astype(int)
            x1, y1 = np.ceil(q.max(0)).astype(int) + 1
            x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, size), min(y1, size)
            d = (q[1, 0] - q[0, 0]) * (q[2, 1] - q[0, 1]) - (q[2, 0] - q[0, 0]) * (q[1, 1] - q[0, 1])
            if abs(d) < 1e-9 or x1 <= x0 or y1 <= y0:
                continue
            yy, xx = np.mgrid[y0:y1, x0:x1]
            a = ((q[1, 0] - xx) * (q[2, 1] - yy) - (q[2, 0] - xx) * (q[1, 1] - yy)) / d
            b = ((q[2, 0] - xx) * (q[0, 1] - yy) - (q[0, 0] - xx) * (q[2, 1] - yy)) / d
            c = 1 - a - b
            m = (a > -0.02) & (b > -0.02) & (c > -0.02)
            pos[yy[m], xx[m]] = a[m][:, None] * P[t[0]] + b[m][:, None] * P[t[1]] + c[m][:, None] * P[t[2]]
            part[yy[m], xx[m]] = 1 + names.index(parts[f])
            if eN is not None:
                nrm[yy[m], xx[m]] = eN[f]

    raster(lod0[0], lod0[1], lod0[2], ["than"] * len(lod0[2]))
    fn = unit(np.cross(ex[0][ex[2][:, 1]] - ex[0][ex[2][:, 0]], ex[0][ex[2][:, 2]] - ex[0][ex[2][:, 0]])) if len(ex[2]) else []
    raster(ex[0], ex[1], ex[2], epart, fn)
    body = part == 1
    p = pos[body]
    g = sh.grad(p, sp["res"])
    p = p - g * sh.sdf(p)[..., None]
    pos[body], nrm[body] = p, g
    L = sp["size"]
    ao = np.ones(len(p))
    for h, w in ((0.02, .45), (0.06, .4), (0.14, .3)):
        ao -= w * np.clip(1 - sh.sdf(p + g * h * L) / (h * L), 0, 1)
    ao = np.clip(ao, 0.25, 1)
    near = ndimage.distance_transform_edt(part == 0, return_distances=False, return_indices=True)
    out = []
    for coat in sp["coats"]:
        im = np.zeros((size, size, 4))
        for k, nm in enumerate(names):
            m = part == k + 1
            if not m.any():
                continue
            c, gloss = sp["paint"](pos[m], nrm[m], nm, coat)
            if nm == "than":
                c = c * (0.42 + 0.58 * ao[:, None])
            im[m] = np.c_[np.clip(c, 0, 1), 1 - np.clip(gloss, 0, 1) * np.ones(len(c))]
        im = im[near[0], near[1]]
        out.append((im * 255 + 0.5).astype(np.uint8))
    return np.concatenate(out, 1)


def build(name):
    from PIL import Image
    sp = SPECIES[name]()
    rig, sh = sp["rig"], sp["shape"]
    real = lambda b: b if b in rig.names else b[:-1]  # "dauL": đối xứng hai bên nhưng cùng một xương
    sh.prims = [(real(q[0]), *q[1:]) for q in sh.prims]
    sh.strips = [(real(q[0]), *q[1:]) for q in sh.strips]
    lods, ex, ebone, epart, nstrip = unwrap_and_thin(sp, sp["tris"])
    img = paint(sp, lods[0], ex, epart, sp["tex"])
    keep_strip = ex[2]
    res = []
    for lv, (P, uv, tri, _, _) in enumerate(lods):
        g = sh.grad(P, sp["res"]).astype(np.float32)
        o, w = sh.weights(P, rig.names, sp["tau"])
        # mắt bỏ ở bản xa; lông vũ giữ mọi bản
        em = np.array([not (lv == 2 and q.startswith("mat")) for q in epart], bool)
        et = ex[2][em] if len(ex[2]) else ex[2]
        used = np.unique(et) if len(et) else np.zeros(0, int)
        re = {int(u): i + len(P) for i, u in enumerate(used)}
        eN = np.zeros((len(ex[0]), 3))
        for t, q in zip(ex[2], epart):
            n = np.cross(ex[0][t[1]] - ex[0][t[0]], ex[0][t[2]] - ex[0][t[0]])
            if not q.startswith("mat"):
                n = n if n[1] >= 0 else -n
            eN[t] += n
        for q, (bone, c, r, part) in enumerate(sh.balls):
            m = np.abs(np.linalg.norm(ex[0] - c, axis=1) - r) < 1e-5
            eN[m] = ex[0][m] - c
        VV = np.r_[P, ex[0][used]] if len(used) else P
        NN = np.r_[g, unit(eN[used])] if len(used) else g
        UU = np.r_[uv, ex[1][used]] if len(used) else uv
        BI = np.r_[o, [[rig.names.index(ebone[u]), 0, 0, 0] for u in used]] if len(used) else o
        BW = np.r_[w, [[1, 0, 0, 0]] * len(used)] if len(used) else w
        q = np.round(BW * 255).astype(int)
        q[:, 0] += 255 - q.sum(1)
        T = np.array([[re[int(i)] for i in t] for t in et], int).reshape(-1, 3)
        F = np.r_[tri, T] if len(T) else tri
        # Godot: mặt trước theo chiều kim đồng hồ
        fn = np.cross(VV[F[:, 1]] - VV[F[:, 0]], VV[F[:, 2]] - VV[F[:, 0]])
        flip = (fn * NN[F].sum(1)).sum(1) > 0
        F[flip] = F[flip][:, ::-1]
        res.append(dict(v=VV.astype(np.float32), nrm=NN.astype(np.float32), uv=UU.astype(np.float32), bi=BI.astype(np.uint8), bw=q.astype(np.uint8), f=F.astype(np.int32)))
    rows, clips = [], {}
    for cn, (frames, sec, speed) in sp["clips"].items():
        clips[cn] = [len(rows), len(frames), round(1 / sec, 4), round(speed, 3)]
        rows += frames + frames[:1]  # hình cuối lặp lại hình đầu để nội suy không cần chia dư
    rows = np.array(rows)
    os.makedirs(os.path.join(ARG["out"], "characters"), exist_ok=True)
    Image.fromarray(img, "RGBA").save(os.path.join(ARG["out"], "characters/animal_%s.webp" % name), quality=90, method=4, exact=True)
    return name, res, rows.astype(np.float32), clips, dict(coats=len(sp["coats"]), height=sp["height"])


if __name__ == "__main__":
    names = [n for n in SPECIES if n in ARG.get("only", n).split(",")]
    with Pool(4) as pool:
        got = {g[0]: g for g in pool.imap_unordered(build, names, chunksize=1)}
    if "cache" in ARG:  # chỉ dựng lại vài loài: loài khác lấy từ lần trước
        os.makedirs(ARG["cache"], exist_ok=True)
        for n in SPECIES:
            f = os.path.join(ARG["cache"], n + ".pkl")
            if n in got:
                pickle.dump(got[n], open(f, "wb"))
            else:
                got[n] = pickle.load(open(f, "rb"))
        names = list(SPECIES)
    out = os.path.abspath(ARG["out"]) + "/data/"
    os.makedirs(out, exist_ok=True)
    blob, info = bytearray(), {"kinds": {}}

    def keep(a):
        off = len(blob)
        blob.extend(a.tobytes())
        blob.extend(b"\0" * (-len(blob) % 4))
        return [off, len(a.tobytes())]

    for n in names:
        _, lods, rows, clips, more = got[n]
        info["kinds"][n] = dict(clips=clips, lods=[dict(n=len(l["v"]), tris=len(l["f"]), **{k: keep(a) for k, a in l.items()}) for l in lods],
                                matrix=dict(width=rows.shape[1] * 3, height=len(rows), data=keep(rows)), **more)
        print(n, [len(l["f"]) for l in lods], {k: v[3] for k, v in clips.items()})
    open(out + "animals.u8", "wb").write(blob)
    json.dump(info, open(out + "animals.json", "w"), separators=(",", ":"))
    print("WROTE", len(blob))
