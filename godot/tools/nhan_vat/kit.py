"""Dùng chung: đọc người MakeHuman (CC0), ghép áo tóc .mhclo vào người, ghi GLB có xương và blend shape."""
import json, os, struct, io, gzip
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GODOT = os.path.abspath(os.path.join(HERE, "..", ".."))
W = os.environ.get("NV_WORK", "/root/w")  # nơi để mpfb2/, p/ (các gói CC0 đã giải nén), body.npz
MH = W + "/mpfb2/src/mpfb/data/"
SYS = W + "/p/legacy-mh_system_CC0/"
NB = 13380  # số đỉnh cơ thể thật, phần sau là khối phụ để ghép quần áo

def read_obj(path):
    v, vt, f, ft, g, fg = [], [], [], [], "", []
    for l in open(path, errors="replace"):
        p = l.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            g = p[1] if len(p) > 1 else ""
        elif p[0] == "f":
            q = [c.split("/") for c in p[1:]]
            f.append([int(c[0]) - 1 for c in q])
            ft.append([int(c[1]) - 1 if len(c) > 1 and c[1] else 0 for c in q])
            fg.append(g)
    return np.array(v, np.float32), np.array(vt or [[0, 0]], np.float32), f, ft, fg

# skeleton gốc: tên, thứ tự, hướng xương lấy đúng từ characters/player.glb để dùng chung mọi động tác
def _skeleton():
    d = open(GODOT + "/characters/player.glb", "rb").read()
    j = json.loads(d[20:20 + struct.unpack("<I", d[12:16])[0]])
    order = j["skins"][0]["joints"]
    par = [-1] * len(order)
    for a, i in enumerate(order):
        for c in j["nodes"][i].get("children", []):
            par[order.index(c)] = a
    nd = [j["nodes"][i] for i in order]
    return [n["name"] for n in nd], par, [n.get("rotation", [0, 0, 0, 1]) for n in nd], [n.get("translation", [0, 0, 0]) for n in nd]

def qmat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
BONES, PAR, LROT, _lt = _skeleton()
GROT, _p = [], []
for _i, _n in enumerate(BONES):
    _t = np.array(_lt[_i])
    _r = qmat(LROT[_i])
    GROT.append(_r if PAR[_i] < 0 else GROT[PAR[_i]] @ _r)
    _p.append(_t if PAR[_i] < 0 else _p[PAR[_i]] + GROT[PAR[_i]] @ _t)
OLD_JOINTS = np.array(_p)

BV, BVT, BF, BFT, BFG = read_obj(MH + "3dobjs/base.obj")
_rig = json.load(open(MH + "rigs/standard/rig.game_engine.json"))
_cube = {}
for f, g in zip(BF, BFG):
    if g.startswith("joint-"):
        _cube.setdefault(g, set()).update(f)
_grp = json.load(open(MH + "mesh_metadata/basemesh_vertex_groups.json"))

def joints(v):  # vị trí khớp theo hình người (trung bình các khối phụ), tuyến tính nên dùng được cho cả nét chỉnh
    out = []
    for b in BONES:
        h = _rig[b]["head"]
        c = h.get("cube_name")
        if h["strategy"] == "CUBE":
            out.append(v[sorted(_cube[c])].mean(0))
        elif h["strategy"] == "VERTEX":
            out.append(v[h["vertex_index"]])
        else:
            out.append(v[h["vertex_indices"]].mean(0))
    return np.array(out)

BW = np.zeros((len(BV), len(BONES)), np.float32)
for b, l in json.load(open(MH + "rigs/standard/weights.game_engine.json"))["weights"].items():
    if b in BONES and l:
        a = np.array(l)
        BW[a[:, 0].astype(int), BONES.index(b)] = a[:, 1]
BW /= np.maximum(BW.sum(1, keepdims=True), 1e-6)

def load_people():
    z = np.load(W + "/body.npz")
    out = {}
    for sex in ("nam", "nu"):
        g = z[sex + "/goc"].copy()
        lo = g[:NB, 1].min()
        g[:, 1] -= lo
        sh = {}
        for k in z.files:
            a, n = k.split("/", 1)
            if n == "goc" or a not in (sex, "chung"):
                continue
            d = z[k].copy()
            d[:, 1] -= (g + d)[:NB, 1].min()  # bàn chân luôn chạm đất
            d[np.abs(d) < 2e-5] = 0
            sh[n] = d
        out[sex] = (g, sh)
    return out

class Clo:  # một món .mhclo: mỗi đỉnh bám 3 đỉnh cơ thể
    def __init__(self, path):
        self.dir = os.path.dirname(path)
        self.kv, rows, on = {}, [], False
        self.delete = np.zeros(len(BV), bool)
        mode = ""
        for l in open(path, errors="replace"):
            p = l.split()
            if not p or p[0][0] == "#":
                continue
            if p[0] == "verts":
                mode = "v"
            elif p[0] == "delete_verts":
                mode = "d"
            elif mode == "v" and (p[0].lstrip("-").isdigit()):
                rows.append([float(x) for x in p] if len(p) >= 9 else [float(p[0])] * 3 + [1, 0, 0, 0, 0, 0])
            elif mode == "d":
                t = " ".join(p).split()
                i = 0
                while i < len(t):
                    if i + 2 < len(t) and t[i + 1] == "-":
                        self.delete[int(t[i]):int(t[i + 2]) + 1] = True
                        i += 3
                    else:
                        self.delete[int(t[i])] = True
                        i += 1
            else:
                self.kv[p[0]] = p[1:]
        r = np.array([x[:9] for x in rows])
        self.i, self.w, self.o = r[:, :3].astype(int), r[:, 3:6].astype(np.float32), r[:, 6:9].astype(np.float32)
        self.v0, self.vt, self.f, self.ft, _ = read_obj(os.path.join(self.dir, " ".join(self.kv["obj_file"])))

    def fit(self, body):
        s = []
        for ax, k in enumerate(("x_scale", "y_scale", "z_scale")):
            a, b, d = self.kv[k][:3] if k in self.kv else (0, 0, 0)
            s.append(abs(body[int(a)][ax] - body[int(b)][ax]) / float(d) if float(d) else .1)
        return ((body[self.i] * self.w[..., None]).sum(1) + self.o * np.array(s, np.float32)).astype(np.float32)

    def weights(self):
        return (BW[self.i] * np.abs(self.w[..., None])).sum(1)

def split_uv(f, ft):  # mỗi cặp (đỉnh, uv) thành một đỉnh glTF; trả về đỉnh gốc, uv, tam giác
    key, vi, ti, tri = {}, [], [], []
    for a, b in zip(f, ft):
        ids = []
        for x, y in zip(a, b):
            k = (x, y)
            if k not in key:
                key[k] = len(vi)
                vi.append(x)
                ti.append(y)
            ids.append(key[k])
        for n in range(1, len(ids) - 1):
            tri.append((ids[0], ids[n], ids[n + 1]))
    return np.array(vi), np.array(ti), np.array(tri, np.uint32)

def normals(v, f):  # pháp tuyến mượt theo đỉnh gốc (không gãy ở mép uv); f: danh sách mặt hoặc mảng tam giác
    t = f if isinstance(f, np.ndarray) else np.array([(a[0], a[i], a[i + 1]) for a in f for i in range(1, len(a) - 1)])
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    o = np.stack([np.bincount(t.ravel(), np.repeat(n[:, c], 3), len(v)) for c in range(3)], 1)
    return (o / np.maximum(np.linalg.norm(o, axis=1, keepdims=True), 1e-12)).astype(np.float32)

def write_glb(path, jpos, meshes, step=2 ** -15):
    """meshes: [{name, surfaces: [{mat, pos, nrm, uv, tri, w, col?}], shapes: {tên: [(dpos, dnrm|None) mỗi surface]}}]. uv kiểu OBJ (gốc dưới)."""
    J = {"asset": {"version": "2.0", "generator": "cat-ba nhan_vat"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [], "meshes": [], "skins": [], "accessors": [],
         "bufferViews": [], "materials": [], "buffers": []}
    blob = bytearray()
    def view(a, target=None):
        while len(blob) % 4:
            blob.append(0)
        J["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, **({"target": target} if target else {})})
        blob.extend(a.tobytes())
        return len(J["bufferViews"]) - 1
    def acc(a, typ, comp, target=None, mm=False, **kw):
        a = np.ascontiguousarray(a)
        d = {"bufferView": view(a, target), "componentType": comp, "count": len(a), "type": typ, **kw}
        if mm:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        J["accessors"].append(d)
        return len(J["accessors"]) - 1
    def sparse(a, step=step):  # chỉ ghi các đỉnh có dịch chuyển
        a = np.round(a.astype(np.float32) / step) * np.float32(step)  # làm tròn độ dời để tệp nén tốt hơn
        a = a.astype(np.float32)
        idx = np.flatnonzero(np.abs(a).max(1) > 0).astype(np.uint32)
        d = {"componentType": 5126, "count": len(a), "type": "VEC3", "min": a.min(0).tolist(), "max": a.max(0).tolist()}
        if len(idx) == 0:
            idx = np.zeros(1, np.uint32)
        if len(idx) > .7 * len(a):
            d["bufferView"] = view(a)
        else:
            d["sparse"] = {"count": len(idx), "indices": {"bufferView": view(idx), "componentType": 5125}, "values": {"bufferView": view(a[idx])}}
        J["accessors"].append(d)
        return len(J["accessors"]) - 1
    J["nodes"].append({"name": "Xuong", "children": []})
    first = 1
    for i, b in enumerate(BONES):
        p = PAR[i]
        t = jpos[i] if p < 0 else GROT[p].T @ (jpos[i] - jpos[p])
        J["nodes"].append({"name": b, "translation": [float(x) for x in t], "rotation": [float(x) for x in LROT[i]], "children": [first + k for k in range(len(BONES)) if PAR[k] == i]})
        if not J["nodes"][-1]["children"]:
            del J["nodes"][-1]["children"]
    J["nodes"][0]["children"].append(first)
    ib = np.zeros((len(BONES), 4, 4), np.float32)
    for i in range(len(BONES)):
        ib[i, :3, :3] = GROT[i].T
        ib[i, :3, 3] = -GROT[i].T @ jpos[i]
        ib[i, 3, 3] = 1
    J["skins"].append({"name": "Xuong", "joints": [first + i for i in range(len(BONES))], "skeleton": first, "inverseBindMatrices": acc(ib.transpose(0, 2, 1).reshape(-1, 16), "MAT4", 5126)})
    mats = {}
    for m in meshes:
        prims = []
        names = list(m.get("shapes", {}))
        for si, s in enumerate(m["surfaces"]):
            if s["mat"] not in mats:
                mats[s["mat"]] = len(mats)
                J["materials"].append({"name": s["mat"], "doubleSided": bool(s.get("two", False)), "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": .8}})
            top = np.argsort(-s["w"], 1)[:, :4]
            w = np.take_along_axis(s["w"], top, 1)
            w = w / np.maximum(w.sum(1, keepdims=True), 1e-9)
            top = np.where(w > 0, top, 0)
            uv = np.stack([s["uv"][:, 0], 1 - s["uv"][:, 1]], 1).astype(np.float32)
            rnd = lambda x, st: (np.round(np.asarray(x, np.float64) / st) * st).astype(np.float32)
            w = np.round(w * 255)
            w[:, 0] += 255 - w.sum(1)
            at = {"POSITION": acc(rnd(s["pos"], 2 ** -15), "VEC3", 5126, 34962, True), "NORMAL": acc(rnd(s["nrm"], 2 ** -9), "VEC3", 5126, 34962),
                  "TEXCOORD_0": acc(rnd(uv, 2 ** -14), "VEC2", 5126, 34962),
                  "JOINTS_0": acc(top.astype(np.uint8), "VEC4", 5121, 34962), "WEIGHTS_0": acc(w.astype(np.uint8), "VEC4", 5121, 34962, normalized=True)}
            if "col" in s:
                at["COLOR_0"] = acc((np.clip(s["col"], 0, 1) * 255).astype(np.uint8), "VEC4", 5121, 34962, normalized=True)
            if "uv2" in s:
                at["TEXCOORD_1"] = acc(s["uv2"].astype(np.float32), "VEC2", 5126, 34962)
            pr = {"attributes": at, "indices": acc(s["tri"].astype(np.uint32).reshape(-1), "SCALAR", 5125, 34963), "material": mats[s["mat"]]}
            if names:
                pr["targets"] = []
                for n in names:
                    dp, dn = m["shapes"][n][si]
                    pr["targets"].append({"POSITION": sparse(dp), **({"NORMAL": sparse(dn, 2 ** -8)} if dn is not None else {})})
            prims.append(pr)
        J["meshes"].append({"name": m["name"], "primitives": prims, **({"weights": [0.0] * len(names), "extras": {"targetNames": names}} if names else {})})
        J["nodes"].append({"name": m["name"], "mesh": len(J["meshes"]) - 1, "skin": 0})
        J["nodes"][0]["children"].append(len(J["nodes"]) - 1)
    J["buffers"].append({"byteLength": len(blob)})
    js = json.dumps(J, separators=(",", ":"), ensure_ascii=False).encode()
    js += b" " * (-len(js) % 4)
    blob.extend(b"\0" * (-len(blob) % 4))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(js) + len(blob), len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    return os.path.getsize(path)

def affine(p, d):
    """Phép biến đổi affine gần nhất với độ dời d tại các điểm p: trả về 3x4 (cộng thêm vào phép đồng nhất)."""
    A = np.concatenate([p, np.ones((len(p), 1))], 1)
    x, *_ = np.linalg.lstsq(A, d, rcond=None)
    return x.T
