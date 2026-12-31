"""Một món quần áo: lấy lưới áo CC0 đã ướm vào người, sửa phom, cho rủ, nướng nếp gấp, ghi GLB + ảnh. Dùng bởi make_cloth.py."""
import json
import subprocess, tempfile, hashlib
from scipy.sparse import coo_matrix, csr_matrix, identity
from scipy.sparse.csgraph import connected_components
from scipy.ndimage import gaussian_filter
from PIL import Image
from bind import *
from kit import *
from solid import Solid, hexc, hull_loop, resample
from raster import raster, sample, grow
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
CACHE = W + "/ru"

def subdivide(f, ft, nv, nt):
    """Chia mỗi mặt thành 4 (tam giác: 3 ô). Trả về mặt mới và hai ma trận thưa đỉnh cũ -> đỉnh mới, uv cũ -> uv mới."""
    def run(faces, n):
        rows, cols, val, key, out, k = list(range(n)), list(range(n)), [1.] * n, {}, [], n
        def pt(ids):
            nonlocal k
            q = tuple(sorted(ids))
            if q not in key:
                key[q] = k
                for i in ids:
                    rows.append(k); cols.append(i); val.append(1 / len(ids))
                k += 1
            return key[q]
        for f in faces:
            m = len(f)
            c = pt(f) if m != 3 else pt(f)
            e = [pt((f[i], f[(i + 1) % m])) for i in range(m)]
            for i in range(m):
                out.append([f[i], e[i], c, e[i - 1]])
        return out, csr_matrix((val, (rows, cols)), shape=(k, n))
    a, A = run(f, nv)
    b, T = run(ft, nt)
    return a, A, b, T

class Garment:
    def __init__(g, P, path, comps=None, keep=None):
        c = g.c = Clo(path)
        g.P = P
        p = c.fit(P.raw)
        g.nv = len(p)
        e = np.array([(a, b) for q in c.f for a, b in zip(q, q[1:] + q[:1])])
        n, g.lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(p),) * 2))
        ok = np.ones(len(p), bool) if comps is None else np.isin(g.lab, comps)
        if keep is not None:
            ok &= keep(p)
        sel = [i for i, q in enumerate(c.f) if ok[q].all()]
        g.f, g.ft = [list(c.f[i]) for i in sel], [list(c.ft[i]) for i in sel]
        g.A = identity(len(p), format="csr")  # đỉnh gốc -> đỉnh hiện tại
        g.p, g.vt = p.astype(np.float64), c.vt.astype(np.float64)
        g.extra = Solid()
        g.compact()

    def compact(g):
        u = np.unique(np.concatenate([np.array(q) for q in g.f]))
        m = -np.ones(len(g.p), int); m[u] = np.arange(len(u))
        g.p, g.A = g.p[u], g.A[u]
        g.f = [[int(m[i]) for i in q] for q in g.f]
        t = np.unique(np.concatenate([np.array(q) for q in g.ft]))
        m = -np.ones(len(g.vt), int); m[t] = np.arange(len(t))
        g.vt = g.vt[t]
        g.ft = [[int(m[i]) for i in q] for q in g.ft]
        return g

    def tri(g):
        return np.array([(q[0], q[i], q[i + 1]) for q in g.f for i in range(1, len(q) - 1)])

    def ttri(g):
        return np.array([(q[0], q[i], q[i + 1]) for q in g.ft for i in range(1, len(q) - 1)])

    def nrm(g):
        return normals(g.p.astype(np.float32), g.tri()).astype(np.float64)

    def edges(g):
        e = np.sort(np.array([(a, b) for q in g.f for a, b in zip(q, q[1:] + q[:1])]), 1)
        u, c = np.unique(e, axis=0, return_counts=True)
        return u, c

    def rim(g):  # đỉnh ở mép hở
        u, c = g.edges()
        r = np.zeros(len(g.p), bool); r[u[c == 1].ravel()] = True
        return r

    def loops(g):  # các vòng mép hở, theo thứ tự
        u, c = g.edges()
        nb = {}
        for a, b in u[c == 1]:
            nb.setdefault(a, []).append(b); nb.setdefault(b, []).append(a)
        out, seen = [], set()
        for s in nb:
            if s in seen:
                continue
            path, cur, prev = [s], s, None
            seen.add(s)
            while True:
                nx = [x for x in nb[cur] if x != prev and x not in seen]
                if not nx:
                    break
                prev, cur = cur, nx[0]
                seen.add(cur); path.append(cur)
            out.append(np.array(path))
        return sorted(out, key=len, reverse=True)

    def subdiv(g, smooth=True):
        q0 = g.p.copy()
        g.f, A, g.ft, T = subdivide(g.f, g.ft, len(g.p), len(g.vt))
        n0 = len(g.p)
        n = g_n = normals(q0.astype(np.float32), np.array([(q[0], q[i], q[i + 1]) for q in [q for q in g.f] for i in (1, 2)])) if False else None
        g.p, g.A, g.vt = A @ g.p, A @ g.A, T @ g.vt
        if smooth:  # cong hơn: làm mượt nhẹ (gần Catmull-Clark)
            g.relax(1, .5)
        return g

    def lap(g):
        u, c = g.edges()
        N = len(g.p)
        rim = g.rim()
        inner = ~(rim[u[:, 0]] & rim[u[:, 1]] & (c > 1))
        a, b = u[:, 0], u[:, 1]
        w = np.ones(len(u))
        w[(rim[a] | rim[b]) & (c > 1)] = 0  # mép chỉ trượt theo mép
        M = coo_matrix((np.concatenate([w, w]), (np.concatenate([a, b]), np.concatenate([b, a]))), shape=(N, N)).tocsr()
        a2 = np.concatenate([a[c > 1], b[c > 1]]); b2 = np.concatenate([b[c > 1], a[c > 1]])
        k = ~rim[a2]
        M2 = coo_matrix((np.ones(k.sum()), (a2[k], b2[k])), shape=(N, N)).tocsr()
        R = coo_matrix((np.ones((c == 1).sum() * 2), (np.concatenate([a[c == 1], b[c == 1]]), np.concatenate([b[c == 1], a[c == 1]]))), shape=(N, N)).tocsr()
        M = M2 + R
        d = np.maximum(np.asarray(M.sum(1)).ravel(), 1)
        return M.multiply(1 / d[:, None]).tocsr()

    def relax(g, it=1, k=.5, w=None):
        L = g.lap()
        k = k if w is None else (k * w)[:, None]
        for _ in range(it):
            g.p = g.p * (1 - k) + (L @ g.p) * k
        return g

    def dist(g, p=None):
        """Khoảng cách có dấu tới da, pháp tuyến da."""
        P = g.P
        if not hasattr(P, "_dense"):
            q, m = P.points(160000, None, 11)
            P._dense = (cKDTree(q), q, m)
        t, q, m = P._dense
        d, i = t.query(g.p if p is None else p, k=5)
        n = unit(m[i].mean(1))
        pp = g.p if p is None else p
        return ((pp - q[i].mean(1)) * n).sum(1), n

    def clear(g, lo, it=3, hi=None):
        """Giữ vải cách da ít nhất lo (m), nhiều nhất hi."""
        lo = np.broadcast_to(lo, len(g.p))
        for _ in range(it):
            d, n = g.dist()
            m = np.maximum(lo - d, 0)
            if hi is not None:
                m = m - np.maximum(d - hi, 0)
            g.p = g.p + n * m[:, None]
        return g

    def inflate(g, d):
        g.p = g.p + g.nrm() * np.broadcast_to(d, len(g.p))[:, None]
        return g

    def drape(g, name, pin=None, **kw):
        os.makedirs(CACHE, exist_ok=True)
        kw = dict(kw)
        F = np.array([q + [-1] * (4 - len(q)) for q in g.f])
        P = g.P
        key = hashlib.md5(g.p.astype(np.float32).round(5).tobytes() + F.tobytes() + json.dumps(kw, sort_keys=True).encode() + (b"" if pin is None else np.asarray(pin, np.float32).tobytes())).hexdigest()[:12]
        out = f"{CACHE}/{P.sex}_{name}_{key}.npz"
        if not os.path.exists(out):
            inp = out[:-4] + "_vao.npz"
            np.savez(inp, v=g.p, f=F, pin=np.zeros(len(g.p)) if pin is None else pin, bv=P.g[:NB], bt=P.tri, kw=json.dumps(kw))
            r = subprocess.run([sys.executable, HERE + "/sim.py", inp, out], capture_output=True, text=True)
            if not os.path.exists(out):
                raise RuntimeError(r.stderr[-800:])
            os.remove(inp)
        g.p = np.load(out)["v"].astype(np.float64)
        return g

import sys

def ring_dist(g, loop, n=99):  # số vòng cạnh từ một mép
    N = len(g.p)
    u, _ = g.edges()
    M = coo_matrix((np.ones(len(u) * 2), (np.concatenate([u[:, 0], u[:, 1]]), np.concatenate([u[:, 1], u[:, 0]]))), shape=(N, N)).tocsr()
    d = np.full(N, 99); cur = np.zeros(N, bool); cur[loop] = True; d[loop] = 0
    for k in range(1, n):
        nx = (M @ cur.astype(float) > 0) & (d == 99)
        if not nx.any():
            break
        d[nx] = k; cur = nx
    return d

def geo(p, u, src):  # khoảng cách theo mặt vải tới các đỉnh src
    from scipy.sparse.csgraph import dijkstra
    N = len(p)
    L = np.linalg.norm(p[u[:, 0]] - p[u[:, 1]], axis=1) + 1e-6
    G = coo_matrix((np.tile(L, 2), (np.concatenate([u[:, 0], u[:, 1]]), np.concatenate([u[:, 1], u[:, 0]]))), shape=(N, N)).tocsr()
    return dijkstra(G, indices=src, min_only=True)

def metric_uv(p, tri, vt, tt):
    """uv thứ hai tính bằng mét, chiều dọc thẳng đứng, cho sợi vải và hoa văn."""
    e = np.concatenate([tt[:, [0, 1]], tt[:, [1, 2]]])
    n, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(vt),) * 2))
    P3 = np.zeros((len(vt), 3)); P3[tt.ravel()] = p[tri.ravel()]
    out = np.zeros_like(vt)
    for k in range(n):
        m = lab == k
        t = m[tt[:, 0]]
        if not t.any():
            continue
        A, Bb, C = (vt[tt[t][:, i]] for i in range(3))
        e1, e2 = Bb - A, C - A; a2 = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum() + 1e-12
        A, Bb, C = (P3[tt[t][:, i]] for i in range(3))
        a3 = np.linalg.norm(np.cross(Bb - A, C - A), axis=1).sum()
        q = vt[m] - vt[m].mean(0)
        g, *_ = np.linalg.lstsq(q, P3[m][:, 1] - P3[m][:, 1].mean(), rcond=None)
        g = g / max(np.linalg.norm(g), 1e-9)
        s = np.sqrt(a3 / a2)
        r = np.stack([q @ [g[1], -g[0]], q @ g], 1)
        # co giãn riêng từng chiều cho hoa văn không bị bẹp: L3² = s1² a² + s2² b² trên các cạnh
        full = np.zeros_like(vt); full[m] = r
        e2 = np.concatenate([tt[t][:, [0, 1]], tt[t][:, [1, 2]], tt[t][:, [2, 0]]])
        d2, l2 = full[e2[:, 0]] - full[e2[:, 1]], ((P3[e2[:, 0]] - P3[e2[:, 1]]) ** 2).sum(1)
        k2, *_ = np.linalg.lstsq(d2 ** 2, l2, rcond=None)
        sc = np.sqrt(np.clip(k2, (s * .4) ** 2, (s * 2.5) ** 2))
        out[m] = r * sc + [0, P3[m][:, 1].mean()]
    return out

def finish(g, hi, path, name, res=1024, mats=None, src=None, ref=None, seam=.018, fold=1.0, keepcol=False, shade=None, own=True, hem=(.004, .020), hide=True, hide_edge=.016, skin_clear=None, extra_w=None, do_ao=False, rgb=None, closed=False):
    """g: lưới vẽ trong game; hi: lưới mịn (cùng phom, đã rủ) để nướng nếp gấp. mats: tên vật liệu từng mặt."""
    P = g.P
    # ---- uv gọn trong khung 0..1
    lo, up = g.vt.min(0) - .004 * np.ptp(g.vt, 0), g.vt.max(0) + .004 * np.ptp(g.vt, 0)
    N = lambda t: (t - lo) / (up - lo)
    T, TT, HT, HTT = g.tri(), g.ttri(), hi.tri(), hi.ttri()
    ids, ba, _ = raster(np.stack([N(hi.vt)[:, 0], 1 - N(hi.vt)[:, 1]], 1), HTT, res)
    on = ids >= 0
    nh, nl = hi.nrm(), g.nrm()
    # pháp tuyến lưới thô nội suy lên lưới mịn: lấy qua uv của lưới thô
    idl, bal, _ = raster(np.stack([N(g.vt)[:, 0], 1 - N(g.vt)[:, 1]], 1), TT, res)
    def samp(attr, tri, i, b):
        return sample(attr, tri, i, b)
    NH = unit(samp(nh, HT, ids, ba)); NL = unit(samp(nl, T, idl, bal))
    # tiếp tuyến theo uv
    uv = N(g.vt)
    A, Bb, C = g.p[T[:, 0]], g.p[T[:, 1]], g.p[T[:, 2]]
    a, b, c = uv[TT[:, 0]], uv[TT[:, 1]], uv[TT[:, 2]]
    du1, du2 = b - a, c - a
    det = du1[:, 0] * du2[:, 1] - du2[:, 0] * du1[:, 1]
    det = np.where(np.abs(det) < 1e-12, 1e-12, det)
    tx = ((Bb - A) * du2[:, 1:] - (C - A) * du1[:, 1:]) / det[:, None]
    ty = ((C - A) * du1[:, :1] - (Bb - A) * du2[:, :1]) / det[:, None]
    tanU = np.zeros((len(uv), 3)); tanV = np.zeros((len(uv), 3))
    for k in range(3):
        np.add.at(tanU, TT[:, k], unit(tx)); np.add.at(tanV, TT[:, k], unit(ty))
    TU, TV = samp(tanU, TT, idl, bal), samp(tanV, TT, idl, bal)
    TU = unit(TU - NL * (TU * NL).sum(-1, keepdims=True))
    BT = np.cross(NL, TU); BT *= np.sign((BT * TV).sum(-1, keepdims=True) + 1e-9)
    ok = on & (idl >= 0)
    nx = np.where(ok, (NH * TU).sum(-1), 0); ny = np.where(ok, (NH * BT).sum(-1), 0)
    nx, ny = np.clip(nx, -.8, .8) * fold, np.clip(ny, -.8, .8) * fold
    # hốc: đáy nếp gấp sẫm hơn
    L = hi.lap()
    conc = ((L @ hi.p - hi.p) * nh).sum(1)
    for _ in range(2):
        conc = L @ conc * .5 + conc * .5
    conc[hi.rim()] = 0
    s = np.percentile(np.abs(conc), 96) + 1e-6
    ao = 1 - .45 * np.clip(samp(np.clip(conc / s, -1, 2)[:, None], HT, ids, ba)[..., 0], 0, 1.6) / 1.6
    # đường may gấu
    if seam:
        u, c2 = hi.edges()
        rim = np.unique(u[c2 == 1])
        if len(rim):
            D = samp(np.minimum(geo(hi.p, u, rim), .2)[:, None], HT, ids, ba)[..., 0]
            for off in (seam, seam - .004):
                w = np.exp(-((D - off) / .0011) ** 2)
                ao = ao * (1 - .33 * w * on)
            gy, gx = np.gradient(np.exp(-((D - seam) / .0022) ** 2) * on)
            m = ~(gaussian_filter((~on).astype(float), 1.5) > .02)
            nx += gx * 2.2 * m; ny += -gy * 2.2 * m
    base = None
    def crop(f):
        im = Image.open(f).convert("RGB")
        W0, H0 = im.size
        X = (lo[0] + (np.arange(res) + .5) / res * (up[0] - lo[0])) * W0 - .5
        Y = (1 - (up[1] - (np.arange(res) + .5) / res * (up[1] - lo[1]))) * H0 - .5
        from scipy.ndimage import map_coordinates
        a = np.asarray(im, np.float32)
        k = max(W0 * (up[0] - lo[0]) / res, 1)
        if k > 1.5:
            a = np.stack([gaussian_filter(a[..., c], k * .4) for c in range(3)], -1)
        yy, xx = np.meshgrid(Y, X, indexing="ij")
        return np.stack([map_coordinates(a[..., c], [yy, xx], order=1, mode="wrap") for c in range(3)], -1)
    if src and src.get("n"):
        a = crop(src["n"]) / 127.5 - 1
        k = src.get("n_manh", 1.0)
        nx += a[..., 0] * k * on; ny += a[..., 1] * k * on
        cv = np.gradient(a[..., 0], axis=1) - np.gradient(a[..., 1], axis=0)
        ao = ao * (1 - np.clip(-gaussian_filter(cv, 1.5) * 1.6, -.12, .35) * on)
    if src and src.get("ao"):
        a = crop(src["ao"])[..., 0] / 255
        ao = ao * (.55 + .45 * np.clip(a / max(np.percentile(a[on], 90), .1), 0, 1))
    if src and src.get("mau"):
        base = crop(src["mau"])
        if rgb is not None:
            base = rgb(base, on, samp(hi.p, HT, ids, ba))
    if base is not None and not keepcol:  # chia cho màu trung bình: nhân với màu chọn sẽ ra lại ảnh gốc
        r = np.asarray(ref if ref is not None else np.median(base[on], 0), np.float32)
        lin = (base / 255) ** 2.2 / np.maximum((r / 255) ** 2.2, 1e-3)
        lin = np.clip(lin * .5, 0, 1)
        # phần không nhuộm màu (sơ mi lót, giày trắng...) giữ nguyên màu ảnh
        fm0 = np.concatenate([[m.endswith("_m")] * (len(q) - 2) for m, q in zip(mats if mats is not None else ["vai_m"] * len(g.f), g.f)])
        keep = (idl >= 0) & ~fm0[np.maximum(idl, 0)]
        base = np.where(keep[..., None], base, lin ** (1 / 2.2) * 255)
        g.ref = r
    nz = np.sqrt(np.maximum(1 - np.clip(nx, -.9, .9) ** 2 - np.clip(ny, -.9, .9) ** 2, .05))
    nn = np.stack([np.clip(nx, -.9, .9), np.clip(ny, -.9, .9), nz], -1)
    dout = os.path.dirname(path); os.makedirs(dout, exist_ok=True)
    img = path[:-4]
    save = lambda a, s, q=90: Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(img + s + ".webp", quality=q, method=5)
    save(grow((nn * .5 + .5) * 255, on, 12), "_n", 92)
    save(np.repeat(grow(ao * 255, on, 12)[..., None], 3, -1), "_ao")
    if base is not None:
        save(grow(np.where(on[..., None], base, 0), on, 16), "_mau", 90)
    # ---- lưới
    Q = g
    mats = np.array(mats if mats is not None else ["vai_m"] * len(g.f))
    fm = np.concatenate([[m] * (len(q) - 2) for m, q in zip(mats, g.f)])
    n3 = g.nrm()
    # gấu áo có bề dày: gập mép vào trong
    ex_p, ex_n, ex_uv, ex_src, ex_t, ex_m = [], [], [], [], [], []
    vt2 = metric_uv(g.p, T, g.vt, TT)
    P3uv = {}
    for a_, b_ in zip(T.ravel(), TT.ravel()):
        P3uv.setdefault(a_, b_)
    fmat = {}
    for f_, m_ in zip(g.f, mats):
        for a_ in f_:
            fmat.setdefault(a_, m_)
    k0 = 0
    if hem:
        L1 = g.lap()
        u, c1 = g.edges(); rimv = np.zeros(len(g.p), bool); rimv[u[c1 == 1].ravel()] = True
        nbr = {}
        for a_, b_ in u[c1 == 2]:
            if rimv[a_] != rimv[b_]:
                r_, i_ = (a_, b_) if rimv[a_] else (b_, a_)
                nbr.setdefault(r_, []).append(i_)
        for lp in g.loops():
            if len(lp) < 6:
                continue
            inw = np.array([unit(g.p[nbr[i]].mean(0) - g.p[i]) if i in nbr else np.zeros(3) for i in lp])
            for _ in range(2):
                inw = unit(inw + np.roll(inw, 1, 0) * .5 + np.roll(inw, -1, 0) * .5)
            r0, no = g.p[lp], n3[lp]
            r1 = r0 - no * hem[0]
            r2 = r0 - no * hem[0] + inw * hem[1]
            n = len(lp)
            tv = np.array([P3uv[i] for i in lp])
            for r, nn_ in ((r0, unit(-inw + no * .3)), (r1, unit(-inw - no)), (r2, -no)):
                ex_p.append(r); ex_n.append(nn_); ex_uv.append(tv); ex_src.append(lp)
            for j in range(2):
                for i in range(n):
                    i2 = (i + 1) % n
                    A_, B_, C_, D_ = (k0 + j * n + i, k0 + j * n + i2, k0 + (j + 1) * n + i, k0 + (j + 1) * n + i2)
                    ex_t += [(A_, B_, C_), (B_, D_, C_)]; ex_m += [fmat[lp[i]]] * 2
            k0 += 3 * n
    # gộp góc
    key, vi, ti = {}, [], []
    tri = np.zeros_like(T)
    for a_ in range(len(T)):
        for k in range(3):
            q = (T[a_, k], TT[a_, k])
            if q not in key:
                key[q] = len(vi); vi.append(q[0]); ti.append(q[1])
            tri[a_, k] = key[q]
    vi, ti = np.array(vi), np.array(ti)
    pos, nrm, uv0, uv2, srcv = g.p[vi], n3[vi], N(g.vt)[ti], vt2[ti], vi
    if k0:
        tri = np.concatenate([tri, np.array(ex_t) + len(vi)]); fm = np.concatenate([fm, np.array(ex_m)])
        # hướng mặt của phần gập: quay lưng ra ngoài
        pos = np.concatenate([pos, *ex_p]); nrm = np.concatenate([nrm, *ex_n])
        eu = np.concatenate(ex_uv); uv0 = np.concatenate([uv0, N(g.vt)[eu]]); uv2 = np.concatenate([uv2, vt2[eu]]); srcv = np.concatenate([srcv, *ex_src])
        f = tri[len(T):]
        gn = np.cross(pos[f[:, 1]] - pos[f[:, 0]], pos[f[:, 2]] - pos[f[:, 0]])
        flip = (gn * nrm[f].mean(1)).sum(1) < 0
        f[flip] = f[flip][:, ::-1]; tri[len(T):] = f
    w = np.asarray(g.A @ g.c.weights())
    if extra_w is not None:
        w = extra_w(g, w)
    w = w / np.maximum(w.sum(1, keepdims=True), 1e-9)
    raw, rsh = P.raw, P.rsh
    p00 = g.c.fit(raw)
    SH = {}
    for k, dl in rsh.items():
        q = g.A @ (g.c.fit(raw + dl) - p00)
        if np.abs(q).max() > 1.2e-3:
            SH[k] = q
    # độ cao lúc dựng (m / 1.4) ghi vào alpha của màu đỉnh: quần giấu phần nằm dưới áo theo mốc này
    COL = np.ones((len(pos), 4)); COL[:, 3] = np.clip(pos[:, 1] / 1.4, 0, 1)
    if own:
        rm = [g.p[l][:, 1] for l in g.loops() if len(l) > 12 and abs(g.p[l][:, 0].mean()) < .05 and np.ptp(g.p[l][:, 0]) > .15]
        if rm:
            b_ = min(rm, key=lambda y: y.mean())
            os.makedirs(W + "/info", exist_ok=True)
            json.dump([round(float(np.percentile(b_, 4)), 3), round(float(np.percentile(b_, 96)), 3)], open(f"{W}/info/{P.sex}_{os.path.basename(path)[:-4]}.json", "w"))
    arms = [i for i, b in enumerate(BONES) if b[:-2] in ("upperarm", "lowerarm", "hand")]
    COL[w[srcv][:, arms].sum(1) > .5, 3] = 1  # tay áo buông thấp hơn cạp: không tính là phần dưới
    surf = []
    order = []
    for m in dict.fromkeys(fm):
        t = tri[fm == m]
        us = np.unique(t); mp = -np.ones(len(pos), int); mp[us] = np.arange(len(us))
        surf.append(dict(mat=m, pos=pos[us].astype(np.float32), nrm=nrm[us].astype(np.float32), uv=uv0[us], uv2=uv2[us], tri=mp[t], w=w[srcv[us]].astype(np.float32), col=COL[us]))
        order.append((us, None))
    if g.extra.p:
        E = g.extra
        def bind_w(p, gr):
            t = cKDTree(g.p); d, i = t.query(p, k=6)
            q = 1 / (d + .004) ** 2; q /= q.sum(1, keepdims=True)
            return (w[i] * q[..., None]).sum(1).astype(np.float32)
        for s in E.surfaces(bind_w):
            t = cKDTree(g.p); d, i = t.query(s["pos"], k=6)
            q = 1 / (d + .004) ** 2; q /= q.sum(1, keepdims=True)
            s.pop("grp"); s["uv2"] = s["uv"]; s["mat"] += "_r"
            s["col"] = np.asarray(s["col"], float).copy(); s["col"][:, 3] = np.where(s["w"][:, arms].sum(1) > .5, 1, np.clip(s["pos"][:, 1] / 1.4, 0, 1))
            surf.append(s); order.append((i, q))
    shapes = {k: [] for k in SH}
    for us, q in order:
        for k in SH:
            shapes[k].append(((SH[k][srcv[us]] if q is None else (SH[k][us] * q[..., None]).sum(1)).astype(np.float32), None))
    sz = write_glb(path, P.J, [dict(name=name, surfaces=surf, shapes=shapes)], 2 ** -12)
    # ---- phần da bị che: để trống dưới vải
    if hide:
        import make_base as MB
        vi_, uv_, tr_ = MB.BODY
        R = 512
        if not hasattr(P, "_buv"):
            i_, b_, _ = raster(np.stack([uv_[:, 0], 1 - uv_[:, 1]], 1), tr_, R)
            P._buv = (i_, sample(P.g[vi_], tr_, i_, b_), sample(P.n[vi_], tr_, i_, b_))
        i_, bp, bn = P._buv
        m = i_ >= 0
        cen = hi.p
        t = cKDTree(cen)
        q = bp[m]
        d, j = t.query(q, k=4)
        v = cen[j].mean(1) - q
        out = (v * unit(bn[m])).sum(1)
        u, c2 = hi.edges(); rim = np.unique(u[c2 == 1])
        dr = cKDTree(cen[rim]).query(q)[0] if len(rim) else np.full(len(q), 9.)
        side = np.linalg.norm(v - unit(bn[m]) * out[:, None], axis=1)
        cov = (out > -.012) & (side < .012 + .30 * np.abs(out)) & (d[:, 0] < .10) & (dr > np.hypot(np.maximum(out, 0) + .012, hide_edge + .012))
        if closed:  # giày kín: giấu hết bàn chân dưới miệng giày
            tops = [(hi.p[l][:, 1].mean(), hi.p[l][:, 1].min()) for l in hi.loops() if len(l) > 12 and hi.p[l][:, 1].mean() > .04]
            if tops:
                cov |= q[:, 1] < max(tops)[1] - .006
        H = np.zeros((R, R), np.float32); H[m] = cov
        full = np.zeros((R, R), bool)
        if closed and tops:  # đầu ngón chân là mảnh uv nhỏ: không làm mềm mép kẻo hở
            full[m] = q[:, 1] < max(tops)[1] - .006
        H = np.maximum(gaussian_filter(H, 1.0) > .55, full).astype(np.float32)
        H = 1 - grow(H, m, 4)
        Image.fromarray((H * 255).astype(np.uint8)).save(os.path.join(dout, "che_" + os.path.basename(img) + ".png"), optimize=True)
    print(P.sex, name, len(pos), "đỉnh", len(tri) + sum(len(x[4]) for x in g.extra.p), "tam giác", len(SH), "nét", round(sz / 1e6, 2), "MB", flush=True)
