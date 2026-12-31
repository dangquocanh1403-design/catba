"""Bước 2: dựng characters/male/male_base.glb, characters/female/female_base.glb, ảnh da và bảng số liệu (khớp xương, điểm gắn theo từng nét chỉnh).
    python3 make_base.py [--sex=nam|nu] [--no-tex]"""
import sys
from scipy.ndimage import gaussian_filter
from PIL import Image
from kit import *
from raster import raster, sample, grow

ARG = dict((a[2:].split("=", 1) + ["1"])[:2] for a in sys.argv[1:] if a.startswith("--"))
DIR = {"nam": GODOT + "/characters/male/male_base.glb", "nu": GODOT + "/characters/female/female_base.glb"}
SKIN = {"nam": "skins/young_asian_male/young_lightskinned_male_diffuse3.png", "nu": "skins/young_asian_female/young_lightskinned_female_diffuse3.png"}
LASH = {"nam": "eyelashes/eyelashes01/eyelashes01", "nu": "eyelashes/eyelashes03/eyelashes03"}

F = [(f, t) for f, t, n in zip(BF, BFT, BFG) if n == "body"]
CEN = np.array([BVT[t].mean(0) for _, t in F])
_hw = np.array([BW[f][:, [BONES.index("head"), BONES.index("neck_01")]].sum(1).mean() for f, _ in F])
is_head = (CEN[:, 0] > .635) & (CEN[:, 1] > .14) & (_hw > .3)
inner = (_hw > .3) & (((CEN[:, 0] > .75) & (CEN[:, 1] < .137)) | ((CEN[:, 0] < .152) & (CEN[:, 1] > .546) & (CEN[:, 1] < .634)))
HEAD_BOX = (.636, .144, .999, .824)  # khung uv gốc của da đầu (gốc dưới)
# Tay: cắt khỏi thân ở bắp tay, phóng to đặt vào chỗ trống của da đầu cũ -> hình xăm ở tay rõ hơn.
arm_l = ~is_head & ~inner & (CEN[:, 0] > .562) & (CEN[:, 1] > .72)
arm_r = ~is_head & ~inner & (CEN[:, 0] < .199) & (CEN[:, 1] > .72)

def uv_new():  # uv mới theo từng góc mặt
    out = []
    for i, (f, t) in enumerate(F):
        u = BVT[t].astype(np.float64)
        if is_head[i]:
            u = (u - HEAD_BOX[:2]) / (HEAD_BOX[2] - HEAD_BOX[0], HEAD_BOX[3] - HEAD_BOX[1])
        elif inner[i]:
            u = np.array([.97, .03]) + (u % .1) * .1
        elif arm_l[i]:
            u = np.stack([.665 + (u[:, 0] - .555) * 1.6, .57 + (u[:, 1] - .73) * 1.65], 1)
        elif arm_r[i]:
            u = np.stack([.665 + (u[:, 0] - .005) * 1.6, .20 + (u[:, 1] - .73) * 1.65], 1)
        out.append(u)
    return out

def pack(faces, uvs):  # gộp góc mặt trùng (đỉnh, uv)
    key, vi, uu, tri = {}, [], [], []
    for i in faces:
        ids = []
        for v, u in zip(F[i][0], uvs[i]):
            k = (v, round(u[0], 6), round(u[1], 6))
            if k not in key:
                key[k] = len(vi)
                vi.append(v)
                uu.append(u)
            ids.append(key[k])
        tri += [(ids[0], ids[n], ids[n + 1]) for n in range(1, len(ids) - 1)]
    return np.array(vi), np.array(uu, np.float32), np.array(tri, np.uint32)

UVS = uv_new()
HEAD = pack(np.flatnonzero(is_head | inner), UVS)
BODY = pack(np.flatnonzero(~is_head & ~inner), UVS)
FACES = [f for f, _ in F]
EDGE = np.unique(np.sort(np.array([(a, b) for f in FACES for a, b in zip(f, f[1:] + f[:1])]), 1), axis=0)

def refine(pk, faces, sel, uvs):
    """Chia mỗi ô trong vùng `sel` (mặt) thành 4 ô cong theo pháp tuyến: sọ tròn, không lộ góc cạnh. Trả về (đỉnh mới: bộ 4 đỉnh gốc, uv, tam giác)."""
    vi, uv, tri = pk
    out, uu, tr, key = [(v, v, v, v) for v in vi], list(uv), [], {}
    look = {}
    for a, (v, u) in enumerate(zip(vi, uv)):
        look[(v, round(float(u[0]), 5), round(float(u[1]), 5))] = a
    edge = {}
    for i in faces:
        f = F[i][0]
        for a, b in zip(f, f[1:] + f[:1]):
            edge.setdefault((min(a, b), max(a, b)), []).append(sel[i])
    flat = set()
    def new(ids, quad):
        k = (tuple(sorted(quad)), tuple(sorted(ids)))
        if k not in key:
            key[k] = len(out)
            out.append(quad)
            uu.append(np.mean([uu[x] for x in ids], 0))
            if len(set(quad)) == 2 and not all(edge[(min(quad), max(quad))]):
                flat.add(key[k])
        return key[k]
    for i in faces:
        f = F[i][0]
        ids = [look[(v, round(float(np.float32(u[0])), 5), round(float(np.float32(u[1])), 5))] for v, u in zip(f, uvs[i])]
        if not sel[i] or len(f) != 4:
            tr += [(ids[0], ids[n], ids[n + 1]) for n in range(1, len(ids) - 1)]
            continue
        m = [new((ids[k], ids[(k + 1) % 4]), (f[k], f[k], f[(k + 1) % 4], f[(k + 1) % 4])) for k in range(4)]
        c = new(tuple(ids), tuple(f))
        for k in range(4):
            tr += [(ids[k], m[k], c), (ids[k], c, m[k - 1])]
    quad = np.array(out)
    curve = np.ones(len(out), np.float32)
    curve[list(flat)] = 0
    return quad, np.array(uu, np.float32), np.array(tr, np.uint32), curve

def at(quad, curve, g, n):  # vị trí, pháp tuyến của đỉnh sau khi chia nhỏ
    p = g[quad].mean(1)
    q = p[:, None] - ((p[:, None] - g[quad]) * n[quad]).sum(-1, keepdims=True) * n[quad]
    m = n[quad].mean(1)
    return (p + (q.mean(1) - p) * curve[:, None] * .75).astype(np.float32), m / np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-9)

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def underwear(sex, p):
    """Đồ lót luôn có sẵn trên người: 0..1 theo vị trí. Nam: quần đùi ôm. Nữ: áo thể thao + quần đùi ôm."""
    J = {b: joints(PEOPLE[sex][0])[i] for i, b in enumerate(BONES)}
    hip = J["thigh_l"][1]
    x = np.abs(p[..., 0])
    m = smoothstep(hip - (.155 if sex == "nam" else .095), hip - (.151 if sex == "nam" else .091), p[..., 1]) * (1 - smoothstep(hip + (.098 if sex == "nam" else .050), hip + (.102 if sex == "nam" else .054), p[..., 1])) * (x < .26)
    if sex == "nu":
        c = J["upperarm_l"]
        sh = c[1]
        top = sh - .055 - .05 * np.exp(-(x / .05) ** 2)  # cổ áo trũng ở giữa
        band = smoothstep(sh - .218, sh - .214, p[..., 1]) * (1 - smoothstep(top - .002, top + .002, p[..., 1]))
        sx = c[0]
        band *= x < sx + .035
        # hở nách
        arm = smoothstep(sx - .045, sx - .041, x) * smoothstep(sh - .115, sh - .111, p[..., 1])
        band = band * (1 - arm)
        strap = (np.abs(x - sx * .62) < .021) & (p[..., 1] > sh - .12)
        m = np.maximum(m, np.maximum(band, strap.astype(float)))
    return m

def smooth_op(sel, it):  # làm phẳng hình dưới đồ lót như vải
    A = EDGE
    deg = np.bincount(A.ravel(), minlength=len(BV)).astype(np.float32)
    k = sel[:, None]
    def f(v):
        v = v.copy()
        for _ in range(it):
            s = np.stack([np.bincount(A[:, 0], v[A[:, 1], c], len(BV)) + np.bincount(A[:, 1], v[A[:, 0], c], len(BV)) for c in range(3)], 1)
            v = v * (1 - k * .6) + (s / np.maximum(deg, 1)[:, None]) * k * .6
        return v.astype(np.float32)
    return f

PEOPLE = load_people()
HEAD_V = np.unique(HEAD[0])

def prepare(sex):
    g, sh = PEOPLE[sex]
    u = np.zeros(len(BV), np.float32)
    u[:NB] = underwear(sex, g[:NB])
    u[HEAD_V] = 0
    op = smooth_op(u * (.45 if sex == "nu" else 1), 4 if sex == "nu" else 10)
    g2 = op(g)
    n = np.zeros_like(g2)
    n[:NB] = normals(g2, FACES)[:NB]
    g2 += n * (u * .0022)[:, None]  # mép vải nổi lên khỏi da
    return g2, {k: op(d) for k, d in sh.items()}, u

ANCH = {  # điểm gắn phụ kiện: xương, đỉnh cơ thể gần vị trí này nhất (tính trên hình)
}

def main(sex):
    g, sh, under = prepare(sex)
    J0 = joints(PEOPLE[sex][0])
    n0 = normals(g, FACES)
    names = list(sh)
    nrm = {}
    for k, d in sh.items():
        dn = normals(g + d, FACES) - n0
        dn[np.abs(dn) < .004] = 0
        nrm[k] = dn
    body_names = [k for k in names if np.abs(sh[k][np.unique(BODY[0])]).max() > 4e-4]
    print(sex, "nét ảnh hưởng thân:", body_names)
    meshes = []
    def surf(pk, mat):
        vi, uv, tri = pk
        return dict(mat=mat, pos=g[vi], nrm=n0[vi], uv=uv, tri=tri, w=BW[vi])
    eye, lash = Clo(SYS + "eyes/high-poly/high-poly.mhclo"), Clo(SYS + LASH[sex] + ".mhclo")
    cor = [bool((eye.vt[t].mean(0)[0] > .8) and (eye.vt[t].mean(0)[1] < .2)) for t in eye.ft]
    hf = np.flatnonzero(is_head | inner)
    hj = joints(PEOPLE[sex][0])[BONES.index("head")]
    fc = np.array([g[f].mean(0) for f in FACES])
    sel = is_head & (scalp_field(fc, hj, g[:NB, 1].max()) > -.03)
    quad, huv, htri, curve = refine(HEAD, hf, sel, UVS)
    hp, hn = at(quad, curve, g, n0)
    S, shp = [dict(mat="da_dau", pos=hp, nrm=hn, uv=huv, tri=htri, w=BW[quad].mean(1))], {}
    for k in names:
        p2, n2 = at(quad, curve, g + sh[k], normals(g + sh[k], FACES))
        dn = n2 - hn
        dn[np.abs(dn) < .004] = 0
        shp[k] = [(p2 - hp, dn)]
    raw, rsh = PEOPLE[sex]
    for c, mat, keep in ((eye, "mat", [not x for x in cor]), (lash, "long_mi", None)):
        f = [a for i, a in enumerate(c.f) if keep is None or keep[i]]
        ft = [a for i, a in enumerate(c.ft) if keep is None or keep[i]]
        vi, ti, tri = split_uv(f, ft)
        p0 = c.fit(raw)
        nn = normals(p0, c.f)
        S.append(dict(mat=mat, pos=p0[vi], nrm=nn[vi], uv=c.vt[ti], tri=tri, w=np.eye(len(BONES), dtype=np.float32)[[BONES.index("head")] * len(vi)], two=mat == "long_mi"))
        for k in names:
            d = c.fit(raw + rsh[k]) - p0
            d[np.abs(d) < 2e-5] = 0
            if k == "chop_mat" and mat != "long_mi":
                d[:] = 0
            shp[k].append((d[vi], None if mat != "long_mi" else np.zeros_like(d[vi])))
    # mọi surface của một mesh phải cùng loại dữ liệu
    for k in names:
        shp[k] = [(a, b if b is not None else np.zeros_like(a)) for a, b in shp[k]]
    meshes.append(dict(name="dau", surfaces=S, shapes=shp))
    meshes.append(dict(name="than", surfaces=[surf(BODY, "da_than")], shapes={k: [(sh[k][BODY[0]], nrm[k][BODY[0]])] for k in body_names}))
    size = write_glb(DIR[sex], J0, meshes)
    print(DIR[sex], round(size / 1e6, 2), "MB; đầu", len(quad), "đỉnh, thân", len(BODY[0]), "đỉnh,", len(htri) + len(BODY[2]), "tam giác,", len(names), "nét")
    # số liệu cho Godot: khớp xương dời theo từng nét
    info = {"cao": float(np.ptp(g[:NB, 1])), "khop": J0.round(5).tolist(), "xuong": BONES, "net": {}}
    for k in names:
        d = joints(PEOPLE[sex][1][k])
        if np.abs(d).max() > 2e-4:
            info["net"][k] = {"khop": d.round(5).tolist(), "cao": round(float(np.ptp((g + sh[k])[:NB, 1]) - info["cao"]), 4)}
    # Đầu: phép affine cho từng nét, để tóc, mũ, kính đi theo hình đầu mà không cần blend shape riêng
    hv = np.array([v for v in HEAD_V if v < NB and BW[v, BONES.index("head")] > .5 and scalp_field(g[v], hj, g[:NB, 1].max()) > .008])
    info["dau"] = {}
    for k in names:
        A = affine(g[hv], sh[k][hv])
        if np.abs(sh[k][hv]).max() > 4e-4:
            err = np.abs(g[hv] @ A[:, :3].T + A[:, 3] - sh[k][hv]).max()
            if err > .004:
                print("  lệch affine", k, round(float(err) * 1000, 1), "mm")
            info["dau"][k] = A.round(5).tolist()
    json.dump(info, open(os.path.join(os.path.dirname(DIR[sex]), "base.json"), "w"), separators=(",", ":"))
    if "no-tex" not in ARG:
        textures(sex, g, n0, under)

def textures(sex, g, n0, under):
    rng = np.random.default_rng(5)
    src = np.asarray(Image.open(SYS + SKIN[sex]).convert("RGB")).astype(np.float32)
    ref = src[int(2048 * .35):int(2048 * .42), 700:900].reshape(-1, 3).mean(0)  # màu da bụng làm chuẩn
    out = os.path.dirname(DIR[sex])
    olduv = {}
    for name, pk, faces in (("dau", HEAD, np.flatnonzero(is_head | inner)), ("than", BODY, np.flatnonzero(~is_head & ~inner))):
        vi, uv, tri = pk
        old = np.zeros((len(vi), 2), np.float32)  # uv cũ của từng đỉnh mới
        k = {}
        for i in faces:
            for v, u, t in zip(F[i][0], UVS[i], F[i][1]):
                k[(v, round(u[0], 6), round(u[1], 6))] = t
        for a, (v, u) in enumerate(zip(vi, uv.astype(np.float64))):
            pass
        lst = list(k.items())
        idx = {}
        for (v, a, b), t in lst:
            idx.setdefault(v, []).append((a, b, t))
        for a in range(len(vi)):
            c = idx[vi[a]]
            old[a] = BVT[min(c, key=lambda q: abs(q[0] - uv[a, 0]) + abs(q[1] - uv[a, 1]))[2]]
        N = 2048
        ids, ba, _ = raster(np.stack([uv[:, 0], 1 - uv[:, 1]], 1), tri, N)
        on = ids >= 0
        ou = sample(old, tri, ids, ba)
        pos = sample(g[vi], tri, ids, ba)
        nor = sample(n0[vi], tri, ids, ba)
        # lấy màu ảnh gốc (nội suy bậc ba qua PIL: đổi bản đồ tọa độ)
        from scipy.ndimage import map_coordinates
        cx, cy = ou[..., 0] * 2048 - .5, (1 - ou[..., 1]) * 2048 - .5
        col = np.stack([map_coordinates(src[..., c], [cy, cx], order=3, mode="nearest") for c in range(3)], -1)
        und = underwear(sex, sample(PEOPLE[sex][0][vi], tri, ids, ba)) * on if name == "than" else np.zeros((N, N))
        mask = np.zeros((N, N, 3), np.float32)
        x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
        if name == "dau":
            # da đầu: xóa chân tóc vẽ sẵn, thay bằng màu trán; chân tóc do shader tô theo màu tóc đang chọn
            hj = joints(PEOPLE[sex][0])[BONES.index("head")]
            top = g[:NB, 1].max()
            scalp = scalp_field(pos, hj, top)
            m = smoothstep(-.012, .010, scalp)
            fore = ref * [1.02, 1.0, .98]
            hi = col - np.stack([gaussian_filter(col[..., c], 6) for c in range(3)], -1)
            col = col * (1 - m[..., None]) + (fore + hi * .25) * m[..., None]
            mask[..., 0] = m
            mask[..., 1] = beard_field(pos, sex)
            # môi: đỏ hơn hẳn vùng quanh miệng
            red = col[..., 0] - col[..., 1]
            mo = mouth_center(sex, g)
            near = np.exp(-(((x) / .033) ** 2 + ((y - mo[1]) / .016) ** 2) ** 2) * (z > mo[2] - .03)
            base = np.median(red[(near > .02) & (near < .1) & on]) if ((near > .02) & (near < .1) & on).any() else 60
            mask[..., 2] = np.clip((red - base - 4) / 14, 0, 1) * near
        else:
            mask[..., 0] = und
        # chi tiết lỗ chân lông, vân da: nhiễu nhiều cỡ theo ảnh
        noise = gaussian_filter(rng.normal(0, 1, (N, N)), 1.0) * 2.2 + gaussian_filter(rng.normal(0, 1, (N, N)), 2.5) * 5 + gaussian_filter(rng.normal(0, 1, (N, N)), 14) * 26
        col = col * (1 + .012 * noise[..., None])
        # chỗ đồ lót: màu trung tính (shader tô), xóa vết in trên da
        col = col * (1 - und[..., None]) + 200 * und[..., None]
        col = grow(np.where(on[..., None], np.clip(col, 0, 255), 0), on, 40)
        lum = (col / 255.0) @ [.3, .59, .11]
        # pháp tuyến nhỏ từ sáng tối của ảnh (nếp môi, đốt ngón tay, gân) + lỗ chân lông
        h = gaussian_filter(lum, 1.2) - gaussian_filter(lum, 9)
        h = h * (1 - und) * 1.3
        gy, gx = np.gradient(h)
        s = 9.0 if name == "dau" else 7.0
        nx, ny = -gx * s, gy * s
        nn = np.stack([nx, ny, np.ones_like(nx)], -1)
        nn /= np.linalg.norm(nn, axis=-1, keepdims=True)
        far = ~grow(on.astype(np.float32), on, 24).astype(bool)
        nn[far] = (0, 0, 1)
        # độ nhám: mũi trán bóng hơn, má khô hơn; môi ướt
        rough = np.full((N, N), .56, np.float32) + .05 * noise / 4
        if name == "dau":
            tz = np.exp(-((x / .028) ** 2)) * (nor[..., 2] > .2)
            rough -= .09 * tz + .16 * mask[..., 2]
        rough = np.where(und > .5, .9, rough)
        ao = np.clip(1 - np.clip(gaussian_filter(lum, 30) - lum, 0, 1) * .8, .5, 1)
        base_ = f"{out}/{name}"
        Image.fromarray(col.clip(0, 255).astype(np.uint8)).save(base_ + "_da.webp", quality=93, method=6)
        Image.fromarray(((nn * .5 + .5) * 255).clip(0, 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(base_ + "_n.webp", quality=92, method=6)
        pk_ = np.stack([mask[..., 0], mask[..., 1] if name == "dau" else ao, mask[..., 2] if name == "dau" else rough], -1)
        Image.fromarray((grow(pk_, on, 6) * 255).clip(0, 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(base_ + "_mat_na.webp", quality=95, method=6)
        Image.fromarray((np.stack([grow(ao, on, 6), grow(rough, on, 6), np.zeros_like(ao)], -1) * 255).clip(0, 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(base_ + "_orm.webp", quality=92, method=6)
    json.dump({"mau_da_goc": (ref / 255).round(4).tolist()}, open(out + "/da.json", "w"))

def mouth_center(sex, g):  # khe giữa hai môi, tính từ chỗ các nét chỉnh môi tác động
    d = PEOPLE[sex][1]
    a, b = (np.linalg.norm(d[k][:NB], axis=1) ** 2 for k in ("moi_tren+", "moi_duoi+"))
    p = PEOPLE[sex][0][:NB]
    up, lo = (p * a[:, None]).sum(0) / a.sum(), (p * b[:, None]).sum(0) / b.sum()
    return np.array([0, (up[1] + lo[1]) / 2, max(up[2], lo[2])])

def scalp_field(p, hj, top):
    """>0 trong vùng mọc tóc (m tính từ đường chân tóc)."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    hh = top - hj[1]
    # đường chân tóc: trước trán cao, xuống thái dương, vòng sau tai, ngang gáy
    ang = np.arctan2(x, z - (hj[2] + .035))  # 0 = trước mặt, pi = sau gáy
    knots = np.array([0, .35, .62, .9, 1.12, 1.35, 1.62, 1.85, 2.1, 2.6, np.pi])
    line = np.array([.745, .735, .69, .60, .45, .34, .30, .20, .06, -.02, -.03])  # phần chiều cao đầu
    return y - (hj[1] + np.interp(ang, knots, line) * hh)

def beard_field(p, sex):
    if sex == "nu":
        return np.zeros(p.shape[:-1], np.float32)
    g = PEOPLE[sex][0]
    hj = joints(g)[BONES.index("head")]
    mo = mouth_center(sex, g)
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    ang = np.arctan2(x, z - (hj[2] + .035))
    up = np.interp(ang, [0, .3, .55, .8, 1.05, 1.3], [mo[1] + .021, mo[1] + .020, mo[1] - .001, mo[1] + .004, mo[1] + .03, mo[1] + .06])  # mép trên: dưới mũi, má, tóc mai
    dn = np.interp(ang, [0, .6, 1.1, 1.35], [mo[1] - .052, mo[1] - .050, mo[1] - .036, mo[1] - .008])
    m = smoothstep(-.006, .006, up - y) * smoothstep(-.012, .012, y - dn) * smoothstep(1.42, 1.32, ang) if False else np.clip((up - y) / .012 + .5, 0, 1) * np.clip((y - dn) / .024 + .5, 0, 1) * np.clip((1.40 - ang) / .1, 0, 1)
    lip = np.exp(-((x / .027) ** 2 + ((y - mo[1]) / .0095) ** 2) ** 3)
    return (m * (1 - lip)).astype(np.float32)

if __name__ == "__main__":
    for sx in ([ARG["sex"]] if "sex" in ARG else ["nam", "nu"]):
        main(sx)
