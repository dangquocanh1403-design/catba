"""Bước 4b: phụ kiện rời (GLB riêng cho từng món, từng giới), có trọng số xương và nét co giãn theo người.
    python3 make_acc.py [--sex=nam|nu] [--only=ten,ten]
Tên vật liệu: đuôi _m = phần đổi được màu; kim (kim loại), da, vai, len, nhua, kinh, ngoc, daquy, la."""
import sys
from bind import *
from kit import *
from solid import *
import make_base as MB
from make_base import scalp_field, mouth_center

ARG = dict((a[2:].split("=", 1) + ["1"])[:2] for a in sys.argv[1:] if a.startswith("--"))
X, Y, Z = np.eye(3)
B = BONES.index
JEW = W + "/p/legacy-jewelery_pack_CC0/"
GLA = W + "/p/legacy-Glasses_CC0_pk1/"

class Man:
    def __init__(s, sex):
        s.sex = sex
        P = s.P = Person(sex)
        s.j, s.hj, s.top = P.j, P.j["head"], P.top
        s.hh = s.top - s.hj[1]
        fw = BW[P.tri].mean(1)
        s.fw = fw
        s.arm = fw[:, [i for i, b in enumerate(BONES) if b[-2:] in ("_l", "_r") and b[:-2] in ("upperarm", "lowerarm", "hand") or b[:3] in ("ind", "mid", "pin", "rin", "thu")]].sum(1)
        s.torso, s.tn = P.points(60000, (s.arm < .35) & (fw[:, B("head")] < .5) & (fw[:, [B("calf_l"), B("calf_r"), B("foot_l"), B("foot_r")]].sum(1) < .1), 3)
        s.tt = cKDTree(s.torso)
        from kit import _cube
        s.eye = P.raw[sorted(_cube["joint-l-eye"])].mean(0)
        s.head, s.headn = P.points(60000, fw[:, B("head")] > .5, 4)
        s.C = np.array([0, s.hj[1] + .55 * s.hh, s.hj[2] + .035])
        d = s.head - s.C
        ear = (np.abs(s.head[:, 0]) > .066) & (s.head[:, 1] < s.eye[1] + .035)
        low = s.head[:, 1] < s.eye[1] - .01
        k = ~ear & ~low
        s.rt, s.rr = cKDTree(unit(d[k])), np.linalg.norm(d[k], axis=1)
        e = Clo(JEW + "pearl_earrings/pearl_earrings.mhclo").fit(P.raw)
        s.lobe = e[e[:, 0] > 0].mean(0)

    def radius(s, d):
        q, i = s.rt.query(d.reshape(-1, 3), k=60)
        w = np.exp(-(q / .10) ** 2) + 1e-6
        return ((s.rr[i] * w).sum(1) / w.sum(1)).reshape(d.shape[:-1])

    def dome(s, rim, off, U=48, V=14, y_top=None, flat=0.0):
        """Vỏ trùm đầu: hàng theo phương vị (0 = trước mặt), cột từ đỉnh xuống vành. rim(a) -> phần chiều cao đầu."""
        a = np.linspace(0, 2 * np.pi, U, endpoint=False)
        ph = np.linspace(0, 2.2, 60)
        d = np.stack([np.sin(a)[:, None] * np.sin(ph)[None], np.tile(np.cos(ph), (U, 1)), np.cos(a)[:, None] * np.sin(ph)[None]], -1)
        R = s.radius(d)
        R[:, 0] = R[:, 0].mean()
        p = s.C + d * (R + off)[..., None]
        ang = np.minimum(a, 2 * np.pi - a)
        ty = s.hj[1] + rim(ang) * s.hh
        G = np.zeros((U, V, 3))
        for i in range(U):
            pe = np.interp(-ty[i], -p[i, :, 1], ph)
            t = np.linspace(0, 1, V) * pe
            for k in range(3):
                G[i, :, k] = np.interp(t, ph, p[i, :, k])
        return G, a

    def slab(s, bones, n=20000):
        m = s.fw[:, [B(b) for b in bones]].sum(1) > .5
        return s.P.points(n, m, 7)[0]

    def drape(s, p, off, pts=None):  # kéo các điểm lên mặt thân rồi nhích ra
        d, i = s.tt.query(p, k=24)
        w = 1 / (d + .004) ** 2
        w /= w.sum(1, keepdims=True)
        n = unit((s.tn[i] * w[..., None]).sum(1))
        q = (s.torso[i] * w[..., None]).sum(1)
        return q + n * off, n

def spline(ctrl, n):
    from scipy.interpolate import CubicSpline
    c = np.array(ctrl, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1) ** .6)])
    return CubicSpline(t, c)(np.linspace(0, t[-1], n))

ITEMS = {}
def item(slot, i, ten, mau="", fit="mem", **kw):
    """fit: dau (theo hình đầu), mem (từng đỉnh bám da), cung (cả món dời như khối cứng)"""
    def f(fn):
        ITEMS[i] = dict(fn=fn, slot=slot, ten=ten, mau=mau, fit=fit, **kw)
        return fn
    return f

RIM = lambda a: np.interp(a, [0, .6, 1.2, 1.9, np.pi], [.715, .68, .53, .40, .27])

# ---------- đầu ----------
def cap(m, S, back=False, col="ffffff"):
    G, a = m.dome(RIM, .0095, 60, 14)
    front = np.clip(np.cos(a), 0, 1) ** 1.5
    lift = np.sin(np.linspace(0, 1, 14) * np.pi) ** 1.2
    G += (front[:, None] * lift[None] * (not back))[..., None] * np.array([0, .008, .010])
    S.grid("vai_m", G, closed_u=True, col=col)
    S.grid("vai", G * .996 + m.C * .004, closed_u=True, flip=True, col="1c1c1e")
    for k in range(6):  # đường may sáu múi
        S.tube("vai_m", G[(k * 10 + 5) % 60] + unit(G[(k * 10 + 5) % 60] - m.C) * .0002, .0009, 5, col="c8c8c8", caps=False)
    rim = G[:, -1]
    S.tube("vai_m", rim, .0014, 5, closed=True, col="d0d0d0")
    S.lathe("vai_m", [(0, .005), (.006, .0045), (.0075, .001), (.0075, -.002)][::-1], G[0, 0], Y, 14)
    # lưỡi trai
    N, K = 25, 10
    t = np.linspace(-1, 1, N)
    az = t * .98 + (np.pi if back else 0)
    base = np.stack([np.interp(np.mod(az, 2 * np.pi), np.append(a, 2 * np.pi), np.append(rim[:, k], rim[0, k])) for k in range(3)], 1)
    L = .074 * (1 - np.abs(t) ** 2.6)
    s = np.linspace(0, 1, K)
    V = np.zeros((N, K, 3))
    for i in range(N):
        d = unit(np.array([np.sin(t[i] * .98) * .22, -.20, 1]) if not back else np.array([-np.sin(t[i] * .98) * .22, -.42, -1]))
        V[i] = base[i] + d * (L[i] * s)[:, None] + np.array([0, -1, 0]) * (.014 * (np.abs(t[i]) ** 2) * s + .010 * s ** 2)[:, None]
    e = np.array([0, .0012, 0])
    S.grid("vai_m", V + e, flip=False, col=col)
    S.grid("vai_m", V - e, flip=True, col="b8b8b8")
    edge = V[:, -1]
    S.tube("vai_m", edge, .0014, 6, col=col)
    for q in (.35, .55, .75, .9):
        S.tube("vai_m", np.stack([np.interp(q, s, V[i, :, k]) for i in range(1, N - 1) for k in range(3)]).reshape(-1, 3) + e * 1.05, .0004, 4, caps=False, col="a8a8a8")

@item("mu", "luoi_trai", "Mũ lưỡi trai", "1d2c4a", "dau", ep=1)
def _(m, S): cap(m, S)

@item("mu", "luoi_trai_nguoc", "Mũ lưỡi trai đội ngược", "7a1f22", "dau", ep=1)
def _(m, S): cap(m, S, True)

@item("mu", "len", "Mũ len", "3a3f45", "dau", ep=1)
def _(m, S):
    rim = lambda a: np.interp(a, [0, .6, 1.2, 1.9, np.pi], [.73, .69, .52, .36, .20])
    U = 240
    G, a = m.dome(rim, .010, U, 18)
    v = np.linspace(0, 1, 18)
    n = unit(G - m.C)
    rib = np.cos(a * 60)[:, None] * .0011 * np.clip(v * 3, 0, 1)
    G = G + n * (rib + .006 * np.exp(-((v - .15) / .25) ** 2))[..., None] + Y * (.022 * (1 - v) ** 2)[None, :, None] - Z * (.012 * (1 - v) ** 2)[None, :, None]
    S.grid("len_m", G, closed_u=True)
    # gấu gập
    r, e = G[:, -1], n[:, -1]
    up = unit(G[:, -4] - G[:, -1])
    prof = np.array([(-.001, -.004), (.001, .000), (.006, .003), (.0085, .014), (.0085, .030), (.0065, .042), (.001, .044)])
    C = r[:, None] + e[:, None] * (prof[None, :, :1] + (np.cos(a * 60)[:, None, None] * .0014)) + up[:, None] * prof[None, :, 1:]
    S.grid("len_m", C, closed_u=True, flip=True)

@item("mu", "tai_beo", "Mũ tai bèo", "b9ad8f", "dau", ep=1)
def _(m, S):
    U = 60
    G, a = m.dome(lambda a: RIM(a) + .05, .012, U, 12)
    top = G[:, 0, 1].mean() + .004
    c = np.array([0, 0, m.C[2] - .006])
    v = np.linspace(0, 1, 12)
    r1 = G[:, -1] - c
    rad = np.hypot(r1[:, 0], r1[:, 2])
    d = np.stack([r1[:, 0] / rad, 0 * a, r1[:, 2] / rad], 1)
    band_y = G[:, -1, 1]
    prof = np.interp(v, [0, .30, .38, 1], [0, .80, .86, 1.0])
    y = np.interp(v, [0, .30, .38, 1], [0, .02, .06, 1])
    Q = c * [1, 0, 1] + d[:, None] * (rad[:, None] * prof[None])[..., None] + Y * (top + (band_y[:, None] - top) * y[None])[..., None]
    lim = np.linalg.norm(G - m.C, axis=2)  # không lẹm vào đầu
    dirs = unit(Q - m.C); need = m.radius(dirs) + .009
    L = np.linalg.norm(Q - m.C, axis=2)
    Q = m.C + dirs * np.maximum(L, need)[..., None]
    S.grid("vai_m", Q, closed_u=True)
    s = np.linspace(0, 1, 7)
    wav = 1 + .06 * np.sin(a * 5 + 1)
    Br = Q[:, -1][:, None] + d[:, None] * (.050 * s * wav[:, None])[..., None] - Y * ((.034 * s ** 1.1)[None] * (2 - wav[:, None]))[..., None]
    S.grid("vai_m", Br, closed_u=True)
    S.grid("vai_m", Br - Y * .0014, closed_u=True, flip=True, col="cfcfcf")
    for q in range(1, 7):
        S.tube("vai_m", Br[:, q] + Y * .0004, .0005 if q < 6 else .0012, 4, closed=True, col="c4c4c4")
    S.tube("vai_m", Q[:, 4], .0011, 5, closed=True, col="d0d0d0")

@item("mu", "non_la", "Nón lá", "", "dau", ep=1)
def _(m, S):
    apex = np.array([0, m.top + .092, m.C[2] - .005])
    R, H, U = .205, .185, 96
    a = np.linspace(0, 2 * np.pi, U, endpoint=False)
    s = np.linspace(0, 1, 18)
    d = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
    G = apex + d[:, None] * (R * s)[None, :, None] - Y * (H * s ** .97)[None, :, None]
    rng = np.random.default_rng(2)
    leaf = np.repeat(rng.normal(0, .045, U // 3), 3)[:, None] + rng.normal(0, .012, (U, 18))
    base = np.array([.83, .74, .52])
    col = np.clip(base * (1 + leaf[..., None]) * (1 - .10 * (np.arange(U) % 3 == 0))[:, None, None], 0, 1)
    c2 = np.concatenate([col, col[:1]]).reshape(-1, 3)
    S.grid("la", G, closed_u=True, col=c2)
    S.grid("la", G - Y * .002, closed_u=True, flip=True, col=c2 * .8)
    for k in range(1, 17):
        q = k / 16
        ring = apex + d * R * q - Y * H * q ** .97
        S.tube("la", ring + Y * .0006, .0007 if k < 16 else .0030, 5, closed=True, col="c9ad72" if k < 16 else "b5925a")
        if k % 2 == 0:
            S.tube("la", ring - Y * .0032, .0014, 4, closed=True, col="a98754")
    # quai nón vải lụa ôm dưới cằm
    y0 = np.interp(.5, s, G[0, :, 1])
    side = m.head[np.abs(m.head[:, 1] - (m.hj[1] + .02)) < .01]
    jaw = np.abs(side[(side[:, 2] > m.hj[2]) & (side[:, 2] < m.hj[2] + .05)][:, 0]).max() + .004
    chin = m.head[(np.abs(m.head[:, 0]) < .01) & (m.head[:, 2] > m.hj[2] + .035)][:, 1].min() - .006
    zc = m.hj[2] + .052
    path = spline([(.108, y0 - .008, m.C[2]), (.086, m.eye[1] - .02, zc - .02), (jaw * .92, m.hj[1] + .022, zc - .004), (.030, chin + .002, zc), (0, chin - .001, zc), (-.030, chin + .002, zc), (-jaw * .92, m.hj[1] + .022, zc - .004), (-.086, m.eye[1] - .02, zc - .02), (-.108, y0 - .008, m.C[2])], 40)
    o = path - np.array([0, m.eye[1], zc])
    S.ribbon("vai", path, unit(o), .014, .0008, closed=False, col="7c1f3a")

@item("mu", "phot", "Mũ phớt", "3b3430", "dau", ep=1)
def _(m, S):
    c = Clo(SYS + "clothes/fedora01/fedora01.mhclo")
    p = c.fit(m.P.raw)
    vi, ti, tri = split_uv(c.f, c.ft)
    p = m.C + (p - m.C) * 1.03 + Y * .004
    S.add("vai_m", p[vi], tri, uv=c.vt[ti] * .5, nrm=normals(p, c.f)[vi])

@item("mu", "tai_nghe", "Tai nghe chụp", "d8d8da", "dau")
def _(m, S):
    ear = m.lobe + np.array([0, .034, -.004])
    x = ear[0] + .010
    a = np.linspace(0, np.pi, 33)
    top = m.top + .024 - ear[1]
    path = np.stack([np.cos(a) * x * 1.05, ear[1] + np.sin(a) ** .8 * top, np.full(33, ear[2])], 1)
    o = unit(path - np.array([0, ear[1], ear[2]]))
    S.ribbon("nhua_m", path, o, .026, .005, closed=False)
    S.ribbon("da", path[7:26] - o[7:26] * .0065, o[7:26], .022, .0065, closed=False, col="1b1b1d")
    for s in (1, -1):
        at = np.array([s * (x - .006), ear[1], ear[2]])
        S.lathe("da", [(.020, -.010), (.034, -.012), (.038, -.004), (.036, .006)], at, X * s, 28, col="1b1b1d")
        S.lathe("nhua_m", [(.036, .004), (.037, .010), (.034, .018), (.024, .022), (0, .0225)], at, X * s, 28)
        S.lathe("kim", [(.013, .0222), (.013, .0236), (0, .0238)], at, X * s, 20, col="9a9a9e")

# ---------- kính ----------
def mh_glass(m, S, path, lens, col):
    c = Clo(path)
    p = c.fit(m.P.raw)
    vi, ti, tri = split_uv(c.f, c.ft)
    n = normals(p, c.f)
    S.add("nhua_m", p[vi], tri, uv=c.vt[ti], nrm=n[vi], col=col)
    return p, c

def frame(m, S, shape, mat, col, lens, wire=.0011, dz=.026, temple="kim_m"):
    """shape(a) -> (x, y) quanh tâm tròng, x dương hướng ra thái dương."""
    e = m.eye + np.array([.001, -.002, dz])
    a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    xy = np.array([shape(t) for t in a])
    bend = lambda x: -.10 * (np.maximum(x, 0) / .05) ** 2 * .05  # tròng cong theo mặt
    for s in (1, -1):
        P = np.stack([s * (e[0] + xy[:, 0]), e[1] + xy[:, 1], e[2] + bend(xy[:, 0])], 1)
        S.tube(mat, P, wire, 6, closed=True, col=col)
        c = P.mean(0) + Z * .0012
        rings = np.stack([c + (P - c) * r + Z * .0012 * (1 - r * r) for r in (0, .5, 1)], 1)
        S.grid(lens, rings, closed_u=True, flip=s > 0)
        out = P[np.argmax(P[:, 0] * s)] + Y * .003
        ez = m.lobe[2] - .006
        ys = m.lobe[1] + .050
        w = m.head[(np.abs(m.head[:, 1] - ys) < .012) & (m.head[:, 2] > ez - .02) & (m.head[:, 2] < e[2] - .02) & (m.head[:, 0] * s > 0)]
        def wid(z):
            k = w[np.abs(w[:, 2] - z) < .012]
            return np.percentile(np.abs(k[:, 0]), 60) + .003 if len(k) else abs(out[0])
        zs = np.linspace(out[2] - .008, ez + .004, 5)
        pt = [out, out + np.array([s * .004, 0, -.003])] + [np.array([s * max(wid(z), abs(out[0]) + .002 if i < 2 else 0), out[1] + (ys - out[1]) * (i + 1) / 5, z]) for i, z in enumerate(zs)]
        pt += [np.array([s * (wid(ez + .01) - .001), ys - .010, ez - .010]), np.array([s * (wid(ez + .01) - .004), ys - .030, ez - .018])]
        T = spline(pt, 26)
        S.tube(temple, T, np.interp(np.arange(26), [0, 16, 25], [wire, wire, wire * 1.7]), 6, col=col)
    bx = e[0] + xy[:, 0].min()
    b = np.stack([np.linspace(-bx, bx, 9), e[1] + .006 + .003 * np.cos(np.linspace(-1.5, 1.5, 9)), np.full(9, e[2] + .001) + .002 * np.cos(np.linspace(-1.5, 1.5, 9))], 1)
    S.tube(mat, b, wire, 6, col=col)
    return e, bx

@item("kinh", "can_vuong", "Kính cận gọng nhựa", "17181a", "nua")
def _(m, S):
    sh = lambda t: (.0255 * np.sign(np.cos(t)) * abs(np.cos(t)) ** .55, .0185 * np.sign(np.sin(t)) * abs(np.sin(t)) ** .6 + .0015 * np.cos(t))
    frame(m, S, sh, "nhua_m", "ffffff", "kinh", .0021, temple="nhua_m")

@item("kinh", "can_tron", "Kính cận gọng tròn", "b08d4a", "nua")
def _(m, S):
    e, bx = frame(m, S, lambda t: (.0225 * np.cos(t), .0225 * np.sin(t)), "kim_m", "ffffff", "kinh", .0009)

@item("kinh", "ram_phi_cong", "Kính râm phi công", "c9a75a", "nua")
def _(m, S):
    def sh(t):
        c, s = np.cos(t), np.sin(t)
        return (.027 * c * (1 + .10 * s) + .0015, .0235 * s * (1.0 if s < 0 else .72) - .003 * (c < 0) * (-s if s < 0 else 0))
    e, bx = frame(m, S, sh, "kim_m", "ffffff", "kinh_ram", .0010)
    S.tube("kim_m", np.stack([np.linspace(-.026, .026, 9), np.full(9, e[1] + .0165), np.full(9, e[2] + .001)], 1), .0010, 6)

@item("kinh", "ram_vuong", "Kính râm gọng vuông", "141416", "nua")
def _(m, S):
    sh = lambda t: (.0275 * np.sign(np.cos(t)) * abs(np.cos(t)) ** .5 + .001, .0200 * np.sign(np.sin(t)) * abs(np.sin(t)) ** .55 + .0025 * np.cos(t))
    frame(m, S, sh, "nhua_m", "ffffff", "kinh_ram", .0027, temple="nhua_m")

@item("kinh", "ram_mat_meo", "Kính râm mắt mèo", "5a1420", "nua")
def _(m, S):
    sh = lambda t: (.0265 * np.cos(t) + .001, .0185 * np.sin(t) + .0075 * max(np.cos(t), 0) ** 2)
    frame(m, S, sh, "nhua_m", "ffffff", "kinh_ram", .0024, temple="nhua_m")

@item("kinh", "the_thao", "Kính thể thao", "c0392b", "nua")
def _(m, S):
    sh = lambda t: (.0310 * np.sign(np.cos(t)) * abs(np.cos(t)) ** .8 + .003, .0165 * np.sign(np.sin(t)) * abs(np.sin(t)) ** .75 - .002 * np.cos(t))
    frame(m, S, sh, "nhua_m", "ffffff", "kinh_ram", .0018, dz=.024, temple="nhua_m")

# ---------- khuyên tai ----------
def both(m, S, f):
    for s, g in ((1, 0), (-1, 1)):
        f(S, m.lobe * [s, 1, 1] + np.array([s * .001, 0, 0]), s, g)

@item("tai", "khuyen_tron", "Khuyên tròn", "d9b25a", "cung")
def _(m, S):
    def f(S, p, s, g):
        a = np.linspace(0, 2 * np.pi, 32, endpoint=False)
        r = .013
        S.tube("kim_m", p + np.stack([0 * a, r * np.cos(a) - r * .86, r * np.sin(a)], 1), .0011, 7, closed=True, group=g)
    both(m, S, f)

@item("tai", "nu_da", "Nụ đính đá", "d8dade", "cung")
def _(m, S):
    def f(S, p, s, g):
        S.lathe("daquy", [(.0008, .0005), (.0030, .0022), (.0026, .0034), (0, .0036)], p + X * s * .002, X * s, 10, group=g)
        S.lathe("kim_m", [(.0014, -.002), (.0028, .0006), (.0033, .0020), (.0030, .0024)], p + X * s * .002, X * s, 12, group=g)
    both(m, S, f)

@item("tai", "ngoc_trai", "Khuyên ngọc trai", "", "cung")
def _(m, S):
    def f(S, p, s, g):
        S.ball("ngoc", p + X * s * .004, .0046, 14, group=g)
    both(m, S, f)

@item("tai", "khuyen_dai", "Khuyên dài", "d9b25a", "cung")
def _(m, S):
    def f(S, p, s, g):
        S.ball("kim_m", p + X * s * .002, .0018, 8, group=g)
        S.chain("kim_m", [p + X * s * .003 - Y * .001, p + X * s * .004 - Y * .026], .0032, .00035, closed=False, n=8, m=4, group=g)
        S.lathe("daquy", [(0, -.012), (.0030, -.008), (.0036, -.004), (0, .0025)], p + X * s * .004 - Y * .028, Y, 10, group=g)
    both(m, S, f)

# ---------- cổ ----------
def neck_loop(m, drop, off, n=160):
    nk = m.j["neck_01"]
    fr = m.torso[(np.abs(m.torso[:, 0]) < .012) & (np.abs(m.torso[:, 1] - (nk[1] - drop)) < .008) & (m.torso[:, 2] > nk[2])]
    bk = m.torso[(np.abs(m.torso[:, 0]) < .012) & (np.abs(m.torso[:, 1] - (nk[1] + .024)) < .008) & (m.torso[:, 2] < nk[2])]
    A, Bp = bk[:, 2].argmin(), fr[:, 2].argmax()
    A, Bp = bk[A], fr[Bp]
    nm = np.cross(X, Bp - A)
    pts = m.torso[(np.abs(m.torso[:, 0]) < (.064 if m.sex == "nam" else .054) + drop * .12)]
    P, o = hull_loop(pts, A * [0, 1, 1], nm, off, n, .006, 6)
    # dây chùng thành hình chữ U ở trước ngực, ôm sát mặt da
    q, nn = m.drape(P, off)
    for _ in range(4):
        q = q * .5 + (np.roll(q, 1, 0) + np.roll(q, -1, 0)) * .25
        nn = nn * .5 + (np.roll(nn, 1, 0) + np.roll(nn, -1, 0)) * .25
    fr = (q[:, 2] > nk[2] + .01)
    yb, xw = q[fr][:, 1].min(), np.abs(q[fr][:, 0]).max()
    ys = q[fr][np.abs(q[fr][:, 0]) > xw * .9][:, 1].mean()
    ft = m.tn[:, 2] > 0
    tf = cKDTree(m.torso[ft][:, :2])
    for i in np.flatnonzero(fr):  # trước ngực: dây chùng cong chữ U
        y = yb + (ys - yb) * min(abs(q[i, 0]) / xw, 1) ** 2.4
        k = np.clip((abs(q[i, 0]) / xw - .8) / .2, 0, 1)
        y = y * (1 - k) + q[i, 1] * k
        dd, ii = tf.query([q[i, 0], y], k=8)
        q[i, 1], q[i, 2] = y, m.torso[ft][ii][:, 2].mean() + off
    q = resample(q, n)
    for _ in range(2):
        q = q * .5 + (np.roll(q, 1, 0) + np.roll(q, -1, 0)) * .25
    d2, i2 = m.tt.query(q)
    nn = m.tn[i2]
    g = ((q - m.torso[i2]) * m.tn[i2]).sum(1)
    q = q + m.tn[i2] * np.maximum(off * .9 - g, 0)[:, None]
    return q, unit(nn), Bp

def front(P):
    k = np.lexsort((np.abs(P[:, 0]), -P[:, 2]))
    c = P[np.abs(P[:, 0]) < .02]
    return c[c[:, 1].argmin()]

NECK = {"ngan": .050, "dai": .115}
@item("day_co", "day_manh", "Dây chuyền mảnh", "d9b25a", ao=1)
def _(m, S):
    P, o, _ = neck_loop(m, NECK["dai"], .0016)
    S.chain("kim_m", P, .0050, .00055, n=8, m=4)

@item("day_co", "day_xich", "Dây xích to bản", "e0b84f", ao=1)
def _(m, S):
    P, o, _ = neck_loop(m, NECK["dai"], .0040)
    S.chain("kim_m", P, .0125, .0021, flat=True, n=10, m=6, up=np.cross(unit(np.roll(P, -1, 0) - P), o))

@item("day_co", "day_da", "Dây da", "2a1c14", ao=1)
def _(m, S):
    P, o, _ = neck_loop(m, NECK["dai"], .0018)
    S.tube("da_m", P, .0013, 6, closed=True)

@item("day_co", "vong_ngoc", "Vòng ngọc trai", "", ao=1)
def _(m, S):
    P, o, _ = neck_loop(m, NECK["ngan"], .0042)
    for p in resample(P, int(np.linalg.norm(np.roll(P, -1, 0) - P, axis=1).sum() / .0079)):
        S.ball("ngoc", p, .0039, 9)

@item("day_co", "vong_om", "Vòng ôm cổ", "17181a", ao=0)
def _(m, S):
    nk, h = m.j["neck_01"], m.j["head"]
    c = nk + (h - nk) * .30
    P, o = hull_loop(m.torso, c, unit(h - nk) + Z * .15, .0008, 96, .006, 2)
    S.ribbon("vai_m", P, o, .011, .0012)
    f = P[P[:, 2].argmax()]
    S.lathe("kim", [(.0045, -.0008), (.0050, 0), (.0045, .0008)], f + Z * .002 - Y * .009, Z, 16, col="d8d8dc")

def pend(i, ten, mau, **kw):
    def g(fn):
        def f(m, S):
            P, o, _ = neck_loop(m, NECK["dai"], .0030)
            p = front(P)
            q, n = m.drape((p - Y * .012)[None], .0036)
            n = unit(n[0] * [0, .6, 1] + Z * .5)
            y = unit(Y - n * (Y @ n)); x = np.cross(y, n)
            a = np.linspace(0, 2 * np.pi, 14, endpoint=False)
            S.tube("kim_m", p + y * (np.cos(a) * .0034 - .002)[:, None] + n * (np.sin(a) * .0034 + .0006)[:, None], .0007, 5, closed=True)
            fn(S, p - y * .0055 + n * .0012, x, y, n)
        ITEMS[i] = dict(fn=f, slot="mat_day", ten=ten, mau=mau, fit="cung", ao=1, **kw)
        return f
    return g

@pend("thanh_gia", "Mặt thánh giá", "d9b25a")
def _(S, p, x, y, n):
    R = np.stack([x, y, n], 1)
    S.box("kim_m", p - y * .017, (.0055, .034, .0026), R, .25)
    S.box("kim_m", p - y * .012, (.021, .0055, .0026), R, .25)

@pend("trai_tim", "Mặt trái tim", "c9303a")
def _(S, p, x, y, n):
    a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    hx, hy = 16 * np.sin(a) ** 3, 13 * np.cos(a) - 5 * np.cos(2 * a) - 2 * np.cos(3 * a) - np.cos(4 * a)
    c = p - y * .0085
    O = lambda k, z: c + x * (hx * .00062 * k)[:, None] + y * (hy * .00062 * k)[:, None] + n * z
    S.grid("kim_m", np.stack([O(.0, -.001), O(1, -.001), O(1.04, .0004), O(.95, .0020), O(.6, .0034), O(0, .0040)], 1), closed_u=True, flip=False)

@pend("the_bai", "Thẻ bài", "c8ccd2")
def _(S, p, x, y, n):
    a = np.linspace(0, 2 * np.pi, 36, endpoint=False)
    sx = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .45 * .0125
    sy = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .7 * .021
    for k, (dx, dz, r) in enumerate(((0, 0, 0), (.004, .0018, .10))):
        c = p - y * .021 + x * dx + n * dz
        X2, Y2 = x * np.cos(r) + y * np.sin(r), y * np.cos(r) - x * np.sin(r)
        O = lambda q, z: c + X2 * (sx * q)[:, None] + Y2 * (sy * q)[:, None] + n * z
        S.grid("kim_m", np.stack([O(0, -.0006), O(.96, -.0006), O(1, 0), O(.96, .0009), O(.92, .0004), O(0, .0004)], 1), closed_u=True)
        for l in range(4):
            S.box("kim_m", c + Y2 * (.007 - l * .0045) + n * .0005, (.015 - l * .002, .0012, .0005), np.stack([X2, Y2, n], 1), .1, col="8a8d92")

@pend("mat_ngoc", "Mặt ngọc bội", "3f8f63")
def _(S, p, x, y, n):
    a = np.linspace(0, 2 * np.pi, 36, endpoint=False)
    pr = np.linspace(0, 2 * np.pi, 9, endpoint=False)
    c = p - y * .0145
    G = c + (x * np.cos(a)[:, None] + y * np.sin(a)[:, None])[:, None] * (.0095 + .0048 * np.cos(pr))[None, :, None] + n * (np.sin(pr) * .0022)[None, :, None]
    S.grid("ngoc_m", G, closed_u=True, closed_v=True, flip=False)

@pend("mat_tron", "Mặt tròn chạm nổi", "d9b25a")
def _(S, p, x, y, n):
    c = p - y * .0135
    S.lathe("kim_m", [(0, -.0010), (.0128, -.0010), (.0138, 0), (.0134, .0016), (.0118, .0018), (.0114, .0010), (0, .0010)], c, n, 32)
    for k in range(12):
        a = k * np.pi / 6
        S.ball("kim_m", c + (x * np.cos(a) + y * np.sin(a)) * .0092 + n * .0010, .0011, 6)
    S.lathe("kim_m", [(.0052, .0010), (.0045, .0026), (.0020, .0034), (0, .0036)], c, n, 20)

@pend("nanh", "Mặt nanh thú", "ece3cf")
def _(S, p, x, y, n):
    t = np.linspace(0, 1, 14)
    P = p - y * (t * .030)[:, None] + x * (.009 * t ** 2)[:, None]
    S.tube("ngoc_m", P, .0042 * np.sqrt(1 - t ** 1.6 * .995), 9)
    S.lathe("kim", [(.0046, -.0055), (.0049, -.001), (.0036, .001), (0, .0012)], p, y, 14, col="cfd2d6")

# ---------- tay ----------
def wrist(m, side, back=.030, off=.0, n=72):
    k = "l" if side > 0 else "r"
    h, e = m.j["hand_" + k], m.j["lowerarm_" + k]
    ax = unit(e - h)
    c = h + ax * back
    P, o = hull_loop(m.slab(["lowerarm_" + k, "hand_" + k]), c, ax, off, n, .006, 3)
    cen = P.mean(0)
    # mu bàn tay: ngược phía lòng bàn tay
    kn = m.j["middle_01_" + k]
    th = m.j["thumb_01_" + k]
    f = unit(kn - h)
    pin = m.j["pinky_01_" + k] - m.j["index_01_" + k]
    d = unit(np.cross(f, pin)) * side
    return P, o, cen, ax, d

def dial(m, side, off=.0):
    P, o, cen, ax, d = wrist(m, side, off=off)
    i = ((P - cen) @ d).argmax()
    up = unit(P[i] - cen - ax * ((P[i] - cen) @ ax))
    return P, o, cen, ax, P[i], up, unit(np.cross(ax, up))

def watch(m, S, strap, r, col, face, hands="ececec", square=False, digital=False):
    P, o, cen, ax, at, up, sd = dial(m, 1, .0006)
    ang = np.arccos(np.clip(((unit(P - cen)) @ up), -1, 1))
    wd = np.interp(ang, [0, .7, 1.4, 3.2], [r * 1.25, r * 1.15, r * .95, r * .85])
    if strap == "kim_m":
        N = 34
        Q, qo = resample(P, N), None
        for i in range(N):
            c = Q[i]; oo = unit(c - cen - ax * ((c - cen) @ ax)); t = np.cross(ax, oo)
            a = np.arccos(np.clip(oo @ up, -1, 1))
            if a < .42:
                continue
            w = np.interp(a, [0, .7, 1.4, 3.2], [r * 1.3, r * 1.2, r, r * .9])
            L = np.linalg.norm(Q[(i + 1) % N] - c)
            R = np.stack([ax, oo, np.cross(ax, oo)], 1)
            S.box(strap, c + oo * .0014, (w * .44, .0026, L * .96), R, .3)
            for s in (1, -1):
                S.box(strap, c + oo * .0013 + ax * s * w * .37, (w * .25, .0024, L * .96), R, .3, col="d6d6d6")
    else:
        S.ribbon(strap, P, o, wd, .0026)
    b = at + up * .0012
    case = [(r * .92, -.001), (r * 1.0, .001), (r * 1.02, .0045), (r * .96, .0062)]
    if square:
        R = np.stack([ax, up, sd], 1)
        S.box("kim_m" if digital else "kim", b + up * .0042, (r * 1.85, .0088, r * 1.6), R, .28, col=col)
        S.box("man", b + up * .0083, (r * 1.62, .0022, r * 1.38), R, .3, col=face)
        S.box("kim", b + up * .0045 + sd * r * .85, (.004, .003, .0022), R, .3, col="9a9a9e")
        return
    S.lathe("kim", case, b, up, 36, col=col)
    S.lathe("kim", [(r * .96, .0062), (r * .90, .0070), (r * .84, .0064), (r * .83, .0052)], b, up, 36, col=col)
    S.lathe("man", [(r * .84, .0052), (0, .0052)], b, up, 36, col=face)
    for k in range(12):
        a = k * np.pi / 6
        d = ax * np.cos(a) + sd * np.sin(a)
        R = np.stack([d, up, np.cross(d, up)], 1)
        S.box("kim", b + up * .0055 + d * r * .69, (r * (.18 if k % 3 == 0 else .12), .0005, r * .05), R, .1, col=hands)
    for a, L, w in ((1.0, .46, .075), (-1.1, .66, .05), (2.6, .7, .018)):
        d = ax * np.cos(a) + sd * np.sin(a)
        R = np.stack([d, up, np.cross(d, up)], 1)
        S.box("kim", b + up * .0059 + d * r * L * .42, (r * L, .0004, r * w), R, .1, col=hands if w > .03 else "c0392b")
    S.lathe("kinh", [(r * .85, .0064), (r * .5, .0070), (0, .0072)], b, up, 24)
    S.lathe("kim", [(.0017, 0), (.0017, .003), (0, .0032)], b + up * .003 + sd * r * 1.0, sd, 10, col=col)
    for s in (1, -1):  # tai đồng hồ
        for q in (1, -1):
            S.box("kim", b + up * .0012 + np.cross(ax, up) * q * r * .95 + ax * s * r * .52, (.0028, .0050, .0075), np.stack([ax, up, sd], 1), .3, col=col)

@item("dong_ho", "dh_thep", "Đồng hồ dây thép", "c9ccd1")
def _(m, S): watch(m, S, "kim_m", .0185, "cfd2d6", "12243f")
@item("dong_ho", "dh_da", "Đồng hồ dây da", "4a2a18")
def _(m, S): watch(m, S, "da_m", .0180, "d9b98a", "f1ede2", "2a2a2c")
@item("dong_ho", "dh_the_thao", "Đồng hồ thể thao", "1b1c1e")
def _(m, S): watch(m, S, "nhua_m", .0215, "2a2b2e", "0c0d0f", "e8e13a")
@item("dong_ho", "dh_thong_minh", "Đồng hồ thông minh", "1b1c1e")
def _(m, S): watch(m, S, "nhua_m", .0195, "55575c", "0a0b0d", square=True)

@item("vong_tay", "vong_vang", "Vòng kim loại", "d9b25a")
def _(m, S):
    P, o, *_ = wrist(m, -1, .026, .0040)
    S.tube("kim_m", P, .0024, 10, closed=True)
@item("vong_tay", "vong_ban_rong", "Vòng bản rộng", "c9ccd1")
def _(m, S):
    P, o, *_ = wrist(m, -1, .032, .0022)
    S.ribbon("kim_m", P, o, .018, .0022)
@item("vong_tay", "vong_xich", "Vòng tay xích", "c9ccd1")
def _(m, S):
    P, o, *_ = wrist(m, -1, .026, .0028)
    S.chain("kim_m", P, .0110, .0016, flat=True, n=10, m=6, up=np.cross(unit(np.roll(P, -1, 0) - P), o))
@item("vong_tay", "vong_da", "Vòng da bện", "3a2416")
def _(m, S):
    P, o, _, ax, _ = wrist(m, -1, .028, .0022)
    P2 = resample(P, 180); o2 = unit(np.stack([np.interp(np.linspace(0, len(P), 180, endpoint=False), np.arange(len(P) + 1), np.append(o[:, k], o[0, k])) for k in range(3)], 1))
    a = np.linspace(0, 2 * np.pi, 180, endpoint=False) * 16
    for k in range(3):
        S.tube("da_m", P2 + ax * (np.sin(a + k * 2.094) * .0036)[:, None] + o2 * (np.sin(2 * (a + k * 2.094)) * .0013 + .0012)[:, None], .0018, 6, closed=True)
@item("vong_tay", "vong_hat", "Vòng hạt gỗ", "5a3420")
def _(m, S):
    P, o, *_ = wrist(m, -1, .026, .0052)
    n = int(np.linalg.norm(np.roll(P, -1, 0) - P, axis=1).sum() / .0101)
    for p in resample(P, n):
        S.ball("go_m", p, .0050, 10)

def ring(m, side, name="ring"):
    k = "l" if side > 0 else "r"
    a, b = m.j[f"{name}_01_{k}"], m.j[f"{name}_02_{k}"]
    P, o = hull_loop(m.slab([f"{name}_01_{k}"], 9000), a + (b - a) * .56, unit(b - a), .0008, 28, .004, 2)
    h, e = m.j["hand_" + k], m.j["lowerarm_" + k]
    d = unit(np.cross(unit(m.j["middle_01_" + k] - h), m.j["pinky_01_" + k] - m.j["index_01_" + k])) * side
    cen = P.mean(0)
    i = ((P - cen) @ d).argmax()
    ax = unit(b - a)
    return P, o, cen, ax, P[i], unit(P[i] - cen)

@item("nhan", "nhan_tron", "Nhẫn trơn", "d9b25a")
def _(m, S):
    P, o, *_ = ring(m, 1)
    S.ribbon("kim_m", P, o, .0045, .0014)
@item("nhan", "nhan_da_quy", "Nhẫn đính đá", "d8dade")
def _(m, S):
    P, o, c, ax, at, up = ring(m, 1)
    S.ribbon("kim_m", P, o, .0026, .0013)
    S.lathe("kim_m", [(.0012, 0), (.0024, .002), (.0030, .0034), (.0026, .0036)], at, up, 12)
    S.lathe("daquy", [(.0004, .001), (.0036, .0040), (.0026, .0055), (0, .0056)], at, up, 12)
@item("nhan", "nhan_mat", "Nhẫn mặt to", "c9ccd1")
def _(m, S):
    P, o, c, ax, at, up = ring(m, 1, "middle")
    a = np.arccos(np.clip(unit(P - c) @ up, -1, 1))
    S.ribbon("kim_m", P, o, np.interp(a, [0, .8, 3.2], [.012, .0070, .0045]), np.interp(a, [0, .8, 3.2], [.0026, .0018, .0014]))
    S.box("da", at + up * .0028, (.0085, .0012, .0080), np.stack([ax, up, np.cross(ax, up)], 1), .3, col="0e0e10")
@item("nhan", "nhan_nhieu", "Bộ nhẫn hai tay", "c9ccd1")
def _(m, S):
    for s, f in ((1, "ring"), (1, "index"), (-1, "ring"), (-1, "thumb")):
        P, o, *_ = ring(m, s, f) if f != "thumb" else ring(m, s, "middle")
        S.ribbon("kim_m", P, o, .0045, .0014, group=(1 if s > 0 else 3) + (f == "index") * 1 + (f == "thumb") * 1)

# ---------- mặt ----------
def mask(m, S, mat, col, pleat, off=.0035):
    e = m.eye
    y1, y0 = e[1] - .020, m.head[(np.abs(m.head[:, 0]) < .02) & (m.head[:, 2] > m.hj[2] + .055)][:, 1].min() - .003
    U, V = 33, 22
    f = m.head[(m.head[:, 2] > m.hj[2] + .01) & (np.abs(m.head[:, 0]) < .080)]
    u = np.linspace(-1, 1, U); v = np.linspace(0, 1, V)
    # lưới trong hệ trụ quanh trục đầu: phương vị x độ cao
    cx = np.array([0, 0, m.hj[2] + .02])
    az = np.arctan2(f[:, 0], f[:, 2] - cx[2]); rr = np.hypot(f[:, 0], f[:, 2] - cx[2])
    top = y1 - .014 * np.abs(u) ** 1.5 + .008 * np.exp(-(u / .12) ** 2)
    bot = y0 + .030 * np.abs(u) ** 1.6
    A = u * 1.02
    Yg = bot[:, None] + (top - bot)[:, None] * v[None]
    t = cKDTree(np.stack([az * .09, f[:, 1]], 1))
    q = np.stack([np.repeat(A[:, None], V, 1) * .09, Yg], -1).reshape(-1, 2)
    d, i = t.query(q, k=30)
    w = np.exp(-(d / .008) ** 2) + 1e-9
    Rg = np.max(np.where(d < np.maximum(d[:, :1] * 1.5, .009), rr[i], 0), 1).reshape(U, V)
    for _ in range(5):  # vải căng qua sống mũi, cằm
        k = np.pad(Rg, 1, mode="edge")
        Rg = np.maximum(Rg, (k[:-2, 1:-1] + k[2:, 1:-1] + k[1:-1, :-2] + k[1:-1, 2:]) / 4)
    Rg += off + pleat * np.abs(((v * 4.2) % 1) - .3)[None] * (1 - np.abs(u) ** 4)[:, None] * ((v > .15) & (v < .85))[None]
    G = np.stack([np.sin(A)[:, None] * Rg, Yg, np.cos(A)[:, None] * Rg + cx[2]], -1)
    S.grid(mat, G, col=col)
    S.grid(mat, G - unit(G - np.array([0, e[1] - .06, cx[2]])) * .0012, flip=True, col="e8e8e8")
    edge = np.concatenate([G[:, 0], G[-1, 1:], G[-2::-1, -1], G[0, -2:0:-1]])
    S.tube(mat, edge, .0011, 5, closed=True, col=col)
    for s, r in ((1, -1), (-1, 0)):
        lb = m.lobe * [s, 1, 1]
        a, b = G[r, 2], G[r, -3]
        bk = lb + np.array([s * .001, .036, -.020])
        x = abs(lb[0])
        p = spline([a, lb + np.array([-s * .004, -.004, .006]), lb + np.array([s * .001, .006, -.012]), bk + np.array([0, .008, 0]), lb + np.array([-s * .001, .056, -.002]), b], 26)
        dd, ii = cKDTree(m.head).query(p)
        nn = m.headn[ii]
        g = ((p - m.head[ii]) * nn).sum(1)
        p = p + nn * np.maximum(.0012 - g, 0)[:, None]
        S.tube("vai", p, .0011, 5, col="f2f2f2" if mat == "vai_y" or pleat else "1a1a1c")

@item("khau_trang", "kt_y_te", "Khẩu trang y tế", "8fc1d8", "mem")
def _(m, S): mask(m, S, "vai_m", "ffffff", .0035)
@item("khau_trang", "kt_vai", "Khẩu trang vải", "1c1d20", "mem")
def _(m, S): mask(m, S, "vai_m", "ffffff", 0)

# ---------- túi, khăn ----------
def puff(c, size, R, e=.45, U=40, V=20):  # khối gối bo tròn
    a = np.linspace(-np.pi, np.pi, U, endpoint=False); b = np.linspace(-np.pi / 2, np.pi / 2, V)
    sg = lambda x, p: np.sign(x) * np.abs(x) ** p
    g = np.stack([sg(np.cos(b), e)[None] * sg(np.cos(a), e)[:, None] * size[0] / 2, np.tile(sg(np.sin(b), e), (U, 1)) * size[1] / 2, -sg(np.cos(b), e)[None] * sg(np.sin(a), e)[:, None] * size[2] / 2], -1)
    return c + g @ R.T

def cross_loop(m, off, hip_y, n=120):
    sh = np.array([-.062, m.j["neck_01"][1] - .012, m.j["neck_01"][2]])
    hp = np.array([.165 if m.sex == "nam" else .150, hip_y, m.j["pelvis"][2]])
    nm = unit(np.cross(hp - sh, Z))
    pts = m.torso[(m.torso[:, 1] > hip_y - .06)]
    P, o = hull_loop(pts, sh, nm, off, n, .008, 3)
    return P, o

def bag(m, S, size, mat, ang, hip, flap):
    P, o = cross_loop(m, .010, m.j["pelvis"][1] + hip)
    low = P[:, 1].argmin()
    cen = P.mean(0)
    d = np.array([np.cos(ang), 0, np.sin(ang)])
    k = (P[:, 1] < P[:, 1].min() + .20)
    i = np.flatnonzero(k)[((P[k] - cen) * d).sum(1).argmax()]
    out = unit(o[i] * [1, 0, 1]); up = Y; x = np.cross(up, out)
    R = np.stack([x, up, out], 1)
    c = P[i] + out * (size[2] / 2 + .004) - up * size[1] * .30
    # dây: bỏ đoạn nằm sau túi
    keep = (np.abs((P - c) @ x) > size[0] * .42) | (P[:, 1] > c[1] + size[1] * .5)
    s0 = np.flatnonzero(~keep)
    if len(s0):
        g = np.roll(np.arange(len(P)), -((s0[np.argmax(np.diff(np.append(s0, s0[0] + len(P))))]) + 1))
        g = [q for q in g if keep[q]]
        S.ribbon("vai_m", P[g], o[g], .028, .0022, closed=False, col="8c8c8c", group=0)
    S.grid(mat, puff(c, size, R, .32), closed_u=True, group=1)
    f = size[2] / 2
    if flap:
        S.grid(mat, puff(c + up * size[1] * .20 + out * .004, (size[0] * 1.02, size[1] * .62, size[2] * 1.02), R, .28), closed_u=True, col="e2e2e2", group=1)
        S.box("kim", c + out * (f + .008) - up * size[1] * .08, (.030, .012, .004), R, .3, col="c0c2c6", group=1)
    else:
        S.box("kim", c + out * (f * .92) + up * size[1] * .30, (size[0] * .80, .004, .004), R, .3, col="c0c2c6", group=1)
        S.grid(mat, puff(c - up * size[1] * .12 + out * f * .55, (size[0] * .78, size[1] * .52, size[2] * .70), R, .3), closed_u=True, col="e6e6e6", group=1)
        S.box("kim", c + out * (f * 1.22) + up * size[1] * .10, (size[0] * .60, .003, .003), R, .3, col="c0c2c6", group=1)

@item("tui", "tui_cheo", "Túi đeo chéo", "2b2c30", "tui", ao=1)
def _(m, S): bag(m, S, (.20, .15, .060), "vai_m", .55, .035, False)
@item("tui", "tui_da", "Túi da đeo vai", "6b3f22", "tui", ao=1)
def _(m, S): bag(m, S, (.23, .17, .065), "da_m", .75, .02, True)
@item("tui", "tui_nguc", "Túi đeo ngực", "34393f", "tui", ao=1)
def _(m, S):
    P, o = cross_loop(m, .009, m.j["pelvis"][1] + .16)
    f = P[(P[:, 2] > m.j["spine_03"][2])]
    i = np.argmin(np.abs(P[:, 0] - .005) + (P[:, 2] < m.j["spine_03"][2] + .03) * 9)
    out = unit(o[i] * [.6, .3, 1])
    t = unit(P[(i + 3) % len(P)] - P[i - 3]); t = t if t[0] > 0 else -t
    t = t * [1, .55, 1]; x = unit(t - out * (t @ out)); up = np.cross(out, x)
    R = np.stack([x, up, out], 1)
    c = P[i] + out * .020
    S.ribbon("vai_m", P, o, .030, .0022, col="8c8c8c")
    S.grid("vai_m", puff(c, (.215, .115, .044), R, .40), closed_u=True, group=1)
    S.box("kim", c + out * .0205 + up * .026, (.16, .004, .004), R, .3, col="c0c2c6", group=1)
    S.grid("vai_m", puff(c + out * .010 - up * .018, (.165, .064, .040), R, .38), closed_u=True, col="e6e6e6", group=1)

@item("tui", "ba_lo", "Ba lô", "2f4a3a", "tui", ao=1)
def _(m, S):
    top = m.j["upperarm_l"][1]
    bk = m.torso[(np.abs(m.torso[:, 0]) < .10) & (m.torso[:, 1] > top - .36) & (m.torso[:, 1] < top)]
    zb = bk[:, 2].min()
    c = np.array([0, top - .165, zb - .078])
    I = np.stack([-X, Y, -Z], 1)
    G = puff(c, (.29, .43, .145), I, .42, 48, 24)
    S.grid("vai_m", G, closed_u=True, group=1)
    S.grid("vai_m", puff(c + np.array([0, -.075, -.050]), (.235, .205, .095), I, .36), closed_u=True, col="dadada", group=1)
    S.box("kim", c + np.array([0, .035, -.092]), (.17, .004, .004), I, .3, col="b8babd", group=1)
    a = np.linspace(-2.2, 2.2, 40)
    S.tube("kim", np.stack([np.sin(a) * .128, c[1] + .05 + np.cos(a) * .155, np.full(40, c[2] - .038)], 1), .0018, 5, col="55575a", group=1)
    h = np.linspace(0, np.pi, 15)
    S.tube("vai_m", np.stack([np.cos(h) * .035, c[1] + .205 + np.sin(h) * .035, np.full(15, c[2] + .045)], 1), .005, 7, col="8c8c8c", group=1)
    sx = m.j["upperarm_l"][0]
    for s in (1, -1):
        ctl = [(.060, top - .02, zb - .02), (.066, top + .045, zb + .035), (sx * .50, top + .058, m.j["neck_01"][2] - .01), (sx * .58, top + .01, .09), (sx * .66, top - .07, .12), (sx * .80, top - .155, .085), (sx * .86, top - .205, .02), (sx * .72, top - .26, zb + .05), (.110, top - .30, zb - .008)]
        p = spline(np.array(ctl) * [s, 1, 1], 60)
        q, n = m.drape(p[4:-3], .010)
        q = np.concatenate([p[:1], q, p[-1:]]); n = np.concatenate([n[:1], n, n[-1:]])
        for _ in range(4):
            q[1:-1] = q[1:-1] * .5 + (q[:-2] + q[2:]) * .25
            n[1:-1] = unit(n[1:-1] * .5 + (n[:-2] + n[2:]) * .25)
        w = np.interp(np.linspace(0, 1, len(q)), [0, .5, .62, 1], [.055, .055, .025, .025])
        S.ribbon("vai_m", q, n, w, np.interp(np.linspace(0, 1, len(q)), [0, .5, .62, 1], [.008, .008, .002, .002]), closed=False, col="b0b0b0")

@item("khan", "khan_len", "Khăn len", "7a2e2e", ao=1)
def _(m, S):
    nk = m.j["neck_01"]
    rng = np.random.default_rng(1)
    for k, (h, tilt, off, r) in enumerate(((.030, .30, .020, .021), (.002, .42, .024, .024))):
        P, o = hull_loop(m.torso[np.abs(m.torso[:, 0]) < .11], nk + Y * h, unit(Y + Z * tilt), off, 90, .008, 6)
        a = np.linspace(0, 2 * np.pi, 90, endpoint=False)
        P = P + Y * (np.sin(a * 3 + k) * .004)[:, None]
        rr = r * (1 + .10 * np.sin(a * 7 + k * 2) + .06 * np.sin(a * 13))
        S.tube("len_m", P, rr, 12, closed=True, sq=.72, up=o)
    f = P[(np.abs(P[:, 0] - .035)).argsort()[:6]]
    st = f[f[:, 2].argmax()]
    y = np.linspace(0, 1, 26)
    p = np.stack([st[0] + .012 * np.sin(y * 2), st[1] + .01 - y * .30, np.full(26, st[2])], 1)
    q, n = m.drape(p, .012)
    q[:4] = p[:4] + np.linspace(.8, .2, 4)[:, None] * Z * .012
    for _ in range(3):
        q[1:-1] = q[1:-1] * .5 + (q[:-2] + q[2:]) * .25
    S.ribbon("len_m", q, unit(n + Z), .075, .010, closed=False)
    for i in range(14):
        b = q[-1] + X * (i - 6.5) * .0053 + Z * .004
        S.tube("len_m", np.stack([b, b - Y * .012 + X * rng.normal(0, .001), b - Y * .026 + X * rng.normal(0, .002)]), .0016, 5)

# ---------- ghi ----------
def write(m, i):
    it = ITEMS[i]
    S = Solid()
    it["fn"](m, S)
    P, fit = m.P, it["fit"]
    head = np.eye(len(BONES), dtype=np.float32)[B("head")]
    shapes_src = {}
    def weights(p, g):
        if fit in ("dau", "nua") or it["slot"] in ("tai", "khau_trang"):
            return np.tile(head, (len(p), 1))
        w = P.bones(P.link(p, 14, .012, None))
        if fit == "tui":
            t = [B(b) for b in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01")]
            k = np.zeros_like(w); k[:, t] = w[:, t]; k[:, B("spine_03")] += 1e-3
            w = k / k.sum(1, keepdims=True)
            if (g == 1).any():
                w[g == 1] = w[g == 1].mean(0)
        elif fit == "cung":
            for q in np.unique(g):
                w[g == q] = w[g == q].mean(0)
        elif it["slot"] in ("dong_ho", "vong_tay"):
            w[:] = w.mean(0)
            low = [n for n in range(len(BONES)) if BONES[n][:8] == "lowerarm"]
            k = np.zeros_like(w); k[:, low] = w[:, low]; w = k / k.sum(1, keepdims=True)
        elif it["slot"] == "nhan":
            for q in np.unique(g):
                b = w[g == q].mean(0); w[g == q] = np.eye(len(BONES), dtype=np.float32)[b.argmax()]
        return w
    surf = S.surfaces(weights)
    A = np.concatenate([s["pos"] for s in surf]); G = np.concatenate([s["grp"] for s in surf])
    link = P.link(A, 14, .014, None)
    sh = {}
    if fit == "dau":
        pass
    elif fit == "mem" and it["slot"] not in ("dong_ho", "vong_tay", "nhan"):
        sh = P.shapes(link, 8e-4)
    else:
        near = np.unique(link[0])
        for k, d in P.sh.items():
            o = np.zeros_like(A)
            for q in np.unique(G):
                gm = G == q
                nb = np.unique(link[0][gm][:, :6])
                if fit in ("cung",) or (fit == "tui" and q == 1):
                    o[gm] = (d[link[0][gm]] * link[1][gm][..., None]).sum(1).mean(0)
                elif fit == "tui":
                    o[gm] = (d[link[0][gm]] * link[1][gm][..., None]).sum(1)
                else:  # kính, vòng, nhẫn: co giãn đều theo chỗ đang ôm
                    M = affine(P.g[nb], d[nb])
                    o[gm] = A[gm] @ M[:, :3].T + M[:, 3]
            if np.abs(o).max() > 5e-4:
                sh[k] = o.astype(np.float32)
    if it.get("ao"):  # mặc áo dày thì đẩy ra ngoài 25 mm
        n = unit((P.n[link[0]] * link[1][..., None]).sum(1))
        o = n * .025
        for q in np.unique(G):
            if fit == "cung" or q == 1:
                o[G == q] = o[G == q].mean(0)
        sh["do_ao+"] = o.astype(np.float32)
    shapes, k0 = {k: [] for k in sh}, 0
    for s in surf:
        for k in sh:
            shapes[k].append((sh[k][k0:k0 + len(s["pos"])], None))
        k0 += len(s["pos"])
        s.pop("grp")
    d = "male" if m.sex == "nam" else "female"
    sz = write_glb(f"{GODOT}/characters/accessories/{d}/{i}.glb", P.J, [dict(name=i, surfaces=surf, shapes=shapes)], 2 ** -13)
    print(m.sex, i, len(A), "đỉnh", sum(len(s["tri"]) for s in surf), "tam giác", len(sh), "nét", round(sz / 1e6, 2), "MB", flush=True)

SLOTS = [("mu", "Mũ, tai nghe"), ("kinh", "Kính"), ("tai", "Khuyên tai"), ("khau_trang", "Khẩu trang"), ("day_co", "Dây chuyền"), ("mat_day", "Mặt dây chuyền"), ("dong_ho", "Đồng hồ"), ("vong_tay", "Vòng tay"), ("nhan", "Nhẫn"), ("tui", "Túi, ba lô"), ("khan", "Khăn")]
def catalog_part():
    import catalog
    catalog.add("nhom_phu_kien", [{"id": a, "ten": b} for a, b in SLOTS])
    for a, _ in SLOTS:
        catalog.add("pk_" + a, [dict(id=i, ten=v["ten"], tep=f"accessories/%s/{i}.glb", mau=v["mau"], dau=v["fit"] == "dau", **({"ep": 1} if v.get("ep") else {})) for i, v in ITEMS.items() if v["slot"] == a])

if __name__ == "__main__":
    only = ARG["only"].split(",") if "only" in ARG else list(ITEMS)
    for sex in ([ARG["sex"]] if "sex" in ARG else ["nam", "nu"]):
        m = Man(sex)
        for i in only:
            try:
                write(m, i)
            except Exception as e:
                import traceback
                print("LỖI", i, traceback.format_exc()[-500:])
    catalog_part()
