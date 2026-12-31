"""Bước 3: tóc và râu. Tóc là các dải lưới 3D mọc từ da đầu (mỗi dải mang một lọn sợi), chải theo kiểu, không xuyên đầu và vai.
    python3 make_hair.py [--sex=nam|nu] [--only=ten,ten]"""
import sys
from bind import *
from kit import *
import make_base as MB
from make_base import smoothstep, scalp_field, beard_field, mouth_center

ARG = dict((a[2:].split("=", 1) + ["1"])[:2] for a in sys.argv[1:] if a.startswith("--"))
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

class Head:
    def __init__(self, sex):
        P = self.P = Person(sex)
        self.sex = sex
        hj = P.j["head"]
        self.hj, self.top = hj, P.top
        cen = P.g[P.tri].mean(1)
        up = cen[:, 1] > P.j["spine_03"][1] - .22
        self.sp, self.sn = P.points(90000, up & (np.abs(cen[:, 0]) < .27), 1)
        neck = self.sp[:, 1] < hj[1] + .005
        self.clear = np.where(neck, np.where(self.sp[:, 1] < P.j["neck_01"][1] + .02, .017, .006), 0)  # vai, lưng: chừa chỗ cho áo
        self.tree = cKDTree(self.sp)
        self.hh = self.top - hj[1]
        from kit import _cube
        self.eye_y = P.raw[sorted(_cube["joint-l-eye"])].mean(0)[1]
        self.C = np.array([0, hj[1] + .52 * self.hh, hj[2] + .035])
        self.scalp = scalp_field(cen, hj, self.top) > -.02
        self.head_only = np.zeros(len(BV), bool)
        self.head_only[:NB] = BW[:NB, BONES.index("head")] > .5

    def roots(self, n, seed, edge=.0, keep=None):
        p, m = self.P.points(n * 5, self.scalp, seed)
        f = scalp_field(p, self.hj, self.top)
        rng = np.random.default_rng(seed + 9)
        ok = f > edge + rng.random(len(p)) * .008
        if keep is not None:
            ok &= keep(self.local(p))
        p, m = p[ok], m[ok]
        # thưa đều: bỏ điểm quá gần nhau
        r = np.sqrt(self.P.area[self.scalp].sum() / max(n, 1)) * .72
        t = cKDTree(p)
        alive = np.ones(len(p), bool)
        for i in range(len(p)):
            if alive[i]:
                for q in t.query_ball_point(p[i], r):
                    if q > i:
                        alive[q] = False
        k = np.flatnonzero(alive)
        k = np.sort(rng.permutation(k)[:n])
        return p[k], m[k]

    def local(self, p):  # ang: 0 trước mặt .. pi sau gáy; h: 0 khớp đầu .. 1 đỉnh; x có dấu
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        return dict(ang=np.arctan2(np.abs(x), z - (self.hj[2] + .035)), h=(y - self.hj[1]) / self.hh, x=x, z=z - (self.hj[2] + .035), y=y)

    def surf(self, p):
        d, i = self.tree.query(p, k=6)
        w = 1 / (d + 1e-4)
        w /= w.sum(1, keepdims=True)
        n = unit((self.sn[i] * w[..., None]).sum(1))
        q = (self.sp[i] * w[..., None]).sum(1)
        return ((p - q) * n).sum(1), n, (self.clear[i] * w).sum(1)

    def grow(self, p, n, length, flow, vol, lift=.5, grav=.25, follow=.35, cling=.3, segs=8, seed=0, curl=None, jitter=.12, free=0.0, eyes=True):
        """length, vol: m theo từng sợi. flow(vị trí, gốc, t) -> hướng chải. cling: bám đầu; free: sau quãng t này thì buông tự do."""
        rng = np.random.default_rng(seed)
        N = len(p)
        if N == 0:
            return np.zeros((0, segs + 1, 3))
        root = p.copy()
        L0 = self.local(root)
        out = [p - n * .002]
        d = unit(n * lift + unit(flow(p, L0, 0.0)) + rng.normal(0, jitter, (N, 3)))
        step = (length / segs)[:, None]
        sub = 2
        for s in range(segs * sub):
            t = (s + 1) / (segs * sub)
            _, sn, _ = self.surf(p)
            f = flow(p, L0, t)
            f = f - sn * (f * sn).sum(1, keepdims=True) * .8
            d = unit(d * (1 - follow) + unit(f) * follow + np.array([0, -1, 0]) * grav * (.4 + t) + rng.normal(0, jitter * .35, (N, 3)))
            p = p + d * step / sub
            dist, sn, cl = self.surf(p)
            want = vol * np.clip(t * 3.2, .15, 1) + cl
            push = np.maximum(want - dist, 0)
            pull = np.maximum(dist - want * 1.15, 0) * cling * (1 if t < free or free == 0 else 0)
            p = p + sn * (push - pull)[:, None]
            inn = (d * sn).sum(1, keepdims=True)
            d = unit(d - sn * np.where((push[:, None] > 0) & (inn < 0), inn, 0))
            if s % sub == sub - 1:
                out.append(p.copy())
        S = np.stack(out, 1)
        for _ in range(3):  # vuốt mượt chỗ gãy do né vai, né đầu
            S[:, 1:-1] = S[:, 1:-1] * .5 + (S[:, :-2] + S[:, 2:]) * .25
        F = S[:, 1:].reshape(-1, 3)  # vuốt xong có thể lẹm vào đầu: đẩy ra lại
        dist, sn, cl = self.surf(F)
        lo = np.repeat(vol, S.shape[1] - 1) * .55 * np.clip(np.tile(np.arange(1, S.shape[1]), N) / 2, 0, 1) + .0015
        S[:, 1:] = (F + sn * np.maximum(lo + cl - dist, 0)[:, None]).reshape(N, -1, 3)
        if eyes:  # tóc mái dừng trên mắt: cắt sợi ở chỗ chui vào vùng mắt
            eye = self.eye_y
            r_ = rng.random((N, 1)) ** 2 * .030
            bad = (S[..., 1] < eye + .013 + r_) & (np.abs(S[..., 0]) < .050) & (S[..., 2] > self.hj[2] + .07)
            hit = np.where(bad.any(1), bad.argmax(1), S.shape[1] - 1)
            tt = np.linspace(0, 1, S.shape[1])[None] * np.maximum(hit - 1, 2)[:, None]
            i0 = np.minimum(tt.astype(int), S.shape[1] - 2)
            fr = (tt - i0)[..., None]
            rows = np.arange(N)[:, None]
            S = S[rows, i0] * (1 - fr) + S[rows, i0 + 1] * fr
        if curl is not None:
            rad, pitch = curl[:2]
            arc = np.concatenate([np.zeros((N, 1)), np.cumsum(np.linalg.norm(np.diff(S, axis=1), axis=2), 1)], 1)
            T = unit(np.gradient(S, axis=1))
            U = unit(np.cross(T, np.array([.3, .2, .93])))
            V = np.cross(T, U)
            ph = rng.random((N, 1)) * 6.28 if len(curl) < 3 else rng.normal(0, curl[2], (N, 1)) + S[:, :1, 0] * 30
            a = arc / pitch * 6.283 + ph
            r = rad * np.clip(arc / .03, 0, 1) * (.75 + .5 * rng.random((N, 1)))
            S = S + (U * np.cos(a)[..., None] + V * np.sin(a)[..., None]) * r[..., None]
            F = S.reshape(-1, 3)
            dist, sn, cl = self.surf(F)
            S = (F + sn * np.maximum(.003 + cl - dist, 0)[:, None]).reshape(S.shape)
        return S

class Mesh:  # gom các dải thành lưới
    def __init__(self, H):
        self.H, self.v, self.nn, self.uv, self.col, self.tri, self.count = H, [], [], [], [], [], 0

    def cards(self, S, width, taper=.55, seed=0, roll=.35, depth=None, cols=(0, 8), cup=.18, face=None, part=1.0):
        """S: (N, đốt, 3). width m. Dải ba đỉnh ngang, hơi khum như lọn tóc thật."""
        rng = np.random.default_rng(seed + 77)
        N, K = S.shape[:2]
        if N == 0:
            return self
        T = unit(np.gradient(S, axis=1))
        _, sn, _ = self.H.surf(S.reshape(-1, 3))
        sn = sn.reshape(S.shape)
        out = unit(S - self.H.C)
        far = np.clip((np.linalg.norm(S - self.H.C, axis=2, keepdims=True) - .13) / .06, 0, 1) * 0
        nor = unit(sn * (1 - far) + out * far) if face is None else face
        side = unit(np.cross(T, nor))
        a = rng.normal(0, roll, (N, 1, 1))
        side = unit(side * np.cos(a) + np.cross(T, side) * np.sin(a))
        nm = unit(np.cross(side, T))
        nm = np.where((nm * nor).sum(2, keepdims=True) < 0, -nm, nm)
        t = np.linspace(0, 1, K)[None, :, None]
        w = (np.asarray(width).reshape(-1, 1, 1) if np.ndim(width) else width) * (1 - taper * t ** 2.2) * np.clip(.55 + t * 4, 0, 1)
        c = rng.integers(cols[0], cols[1], N)
        flip = rng.random(N) < .5
        tint = rng.random(N)
        shift = rng.random(N) * (1 - part)  # part < 1: chỉ lấy vài sợi trong lọn
        smooth = unit(nm * .45 + nor * .75)
        ao = np.ones((N, K)) if depth is None else depth
        base = self.count
        for m, e in ((0, -.5), (1, 0), (2, .5)):
            self.v.append((S + side * w * e + nm * w * cup * (1 - abs(e) * 4) * .5).reshape(-1, 3))
            self.nn.append(unit(smooth + side * e * .9).reshape(-1, 3))
            u = np.where(flip, .5 - e, .5 + e)
            u = shift + u * part
            self.uv.append(np.stack([np.repeat((c + .04 + u * .92) / 8, K), 1 - np.tile(np.linspace(.0, .995, K), N)], 1))
            self.col.append(np.stack([ao.reshape(-1), np.repeat(tint, K), np.tile(np.linspace(0, 1, K), N), np.ones(N * K)], 1))
        M = N * K
        i = (np.arange(N)[:, None] * K + np.arange(K - 1)[None]).reshape(-1) + base
        for m in (0, 1):
            A, B, Cc, D = i + m * M, i + 1 + m * M, i + (m + 1) * M, i + 1 + (m + 1) * M
            self.tri += [np.stack([A, Cc, B], 1), np.stack([Cc, D, B], 1)]
        self.count += 3 * M
        return self

    def finish(self, path, name="toc", hat=True, only_head=False, shape_only=None):
        H, P = self.H, self.H.P
        v = np.concatenate(self.v)
        n = np.concatenate(self.nn).astype(np.float32)
        uv, col = np.concatenate(self.uv).astype(np.float32), np.concatenate(self.col)
        tri = np.concatenate(self.tri).astype(np.uint32)
        # hốc tối: đỉnh nằm sâu dưới lớp ngoài thì sẫm
        r = np.linalg.norm(v - H.C, axis=1)
        dirs = unit(v - H.C)
        t = cKDTree(dirs)
        sub = np.random.default_rng(0).choice(len(v), min(len(v), 6000), replace=False)
        ts = cKDTree(dirs[sub])
        _, i = ts.query(dirs, k=24)
        outer = np.sort(r[sub][i], 1)[:, -4]
        col[:, 0] *= 1 - .62 * np.clip((outer - r) / .02, 0, 1)
        link = P.link(v, 12, .012, H.head_only if only_head else None)
        w = P.bones(link)
        hb, nb, sb = (BONES.index(x) for x in ("head", "neck_01", "spine_03"))
        # tóc đi theo đầu; phần rủ quá cổ thì chuyển dần sang cổ, lưng trên
        y0, y1 = P.j["head"][1] - .015, P.j["neck_01"][1] - .05
        k = np.clip((y0 - v[:, 1]) / (y0 - y1), 0, 1)
        w = np.zeros_like(w)
        w[:, hb] = (1 - k) ** 1.5
        w[:, sb] = k ** 1.5
        w[:, nb] = np.maximum(1 - w[:, hb] - w[:, sb], 0)
        if hat:  # tóc đi theo hình đầu bằng phép affine (base.json "dau"); chỉ phần rủ trên vai cần nét riêng
            sh = {}
            if k.max() > .3:
                hv = np.flatnonzero(H.head_only[:NB] & P.used & (P.g[:NB, 1] > H.hj[1] + .3 * H.hh))
                for a in ("can_nang+", "co_bap+", "vai+", "nguc+", "vong_mot+"):
                    if a in P.sh:
                        A = affine(P.g[hv], P.sh[a][hv])
                        full = (P.sh[a][link[0]] * link[1][..., None]).sum(1)
                        sh[a] = ((full - v @ A[:, :3].T - A[:, 3]) * k[:, None]).astype(np.float32)
        else:
            sh = P.shapes(link, 1.2e-3, shape_only)
        shapes = {a: [(d, None)] for a, d in sh.items()}
        if hat:  # đội mũ: ép tóc phía trên vành mũ sát da đầu
            dist, sn, _ = H.surf(v)
            q = v - sn * np.maximum(dist - .0035, 0)[:, None]
            lo = H.hj[1] + np.interp(H.local(v)["ang"], [0, 1.2, 1.9, np.pi], [.62, .43, .29, .13]) * H.hh
            m = smoothstep(lo - .012, lo + .02, v[:, 1])[:, None]
            shapes["ep+"] = [(((q - v) * m).astype(np.float32), None)]
        s = write_glb(path, P.J, [dict(name=name, surfaces=[dict(mat=name, pos=v.astype(np.float32), nrm=n, uv=uv, tri=tri, w=w, col=col, two=True)], shapes=shapes)], 2 ** -12)
        print(f"{os.path.relpath(path, GODOT)}: {len(v)} đỉnh, {len(tri)} tam giác, {len(shapes)} nét, {s / 1e6:.2f} MB", flush=True)

# ---------- các hướng chải ----------
X, Y, Z = np.eye(3)
def d3(x, y, z):
    return np.stack(np.broadcast_arrays(x, y, z), -1).astype(np.float64)

def lerp(a, b, t):
    return a + (b - a) * t

def sides(L, h0=.60, h1=.70):  # 1 ở hai bên và sau gáy, 0 trên đỉnh
    lo = np.interp(L["ang"], [0, .8, 1.5, 2.2, np.pi], [.3, .62, .66, .62, .60])
    return 1 - smoothstep(lo - .03, lo + .06, L["h"])

def crown_away(H, p, k=(0.012, .97, -.045)):  # tỏa ra từ xoáy tóc
    c = np.array([k[0], H.hj[1] + k[1] * H.hh, H.hj[2] + .035 + k[2]])
    v = p - c
    return unit(v)

STY = {}
def style(sex, name, label, shadow=1.0):
    def f(fn):
        STY[(sex, name)] = (fn, label, shadow)
        return fn
    return f

def two_layers(H, M, n, L, flow, vol, seed, width, **kw):
    """Lớp trong dày, rộng, ngắn hơn; lớp ngoài mảnh, nhiều hơn."""
    keep = kw.pop("keep", None)
    edge = kw.pop("edge", 0.0)
    for a, (cnt, vk, lk, wk) in enumerate(((.42, .35, .90, 1.35), (.55, .75, 1.0, 1.15), (.42, 1.08, 1.03, .95))):
        p, nn = H.roots(int(n * cnt), seed + a * 13, edge + a * .001, keep)
        loc = H.local(p)
        r = np.random.default_rng(seed + a).random(len(p))
        S = H.grow(p, nn, L(loc) * lk * (.86 + .24 * r), flow, vol(loc) * vk * (.8 + .4 * r), seed=seed + a, **kw)
        M.cards(S, width * wk * (.75 + .6 * r), seed=seed + a, taper=.35, cols=((0, 4), (2, 7), (4, 8))[a])
    return M

def fuzz(H, M, n, L, seed, keep=None, width=.007, flow=None, edge=0.0):  # tóc rất ngắn hai bên, sau gáy
    p, nn = H.roots(int(n * 3.6), seed, edge, keep)
    loc = H.local(p)
    fl = flow or (lambda q, l, t: d3(0, -1, -.35))
    S = H.grow(p, nn, L(loc) * 1.25, fl, np.full(len(p), .0022), lift=.35, segs=2, seed=seed, cling=.6, jitter=.08)
    return M.cards(S, width * .48, seed=seed, taper=.3, roll=.2, cols=(4, 8), part=.22)

side_flow = lambda q, l, t: d3(0, -1, -.45 * np.ones(len(q)))

# ----- nam -----
@style("nam", "undercut", "Undercut", .85)
def _(H):
    M = Mesh(H)
    top = lambda l: sides(l) < .55
    fuzz(H, M, 900, lambda l: np.interp(l["h"], [0, .3, .65], [.004, .006, .011]), 1, lambda l: ~top(l), .006, side_flow)
    fl = lambda q, l, t: d3(-.15 - q[:, 0] * 2.0, .10, -1.0)
    return two_layers(H, M, 700, lambda l: np.interp(l["z"], [-.08, .0, .08], [.055, .085, .115]), fl, lambda l: np.interp(l["z"], [-.06, .03, .085], [.010, .020, .030]) * np.interp(np.abs(l["x"]), [.025, .06], [1, .25]), 5, .013,
                      keep=top, lift=.75, grav=.05, follow=.34, cling=.35, segs=8, edge=.004)

@style("nam", "side_part", "Rẽ ngôi lệch (Side Part)")
def _(H):
    M = Mesh(H)
    px = .034
    def fl(q, l, t):
        s = np.where(l["x"] > px, 1.0, -1.0)
        return d3(s * 1.0, -.15, np.where(l["z"] > .02, .10, -.35))
    top = lambda l: sides(l) < .5
    fuzz(H, M, 900, lambda l: np.interp(l["h"], [0, .3, .65], [.008, .016, .026]), 2, lambda l: ~top(l), .009, side_flow)
    return two_layers(H, M, 800, lambda l: np.where(l["x"] > px, .055, np.interp(l["z"], [-.08, .08], [.07, .105])), fl,
                      lambda l: np.where(l["x"] > px, .007, np.interp(np.abs(l["x"] - px), [0, .03], [.014, .019])), 9, .012, keep=top, lift=.55, grav=.12, follow=.4, cling=.4, segs=8, edge=.002)

@style("nam", "short", "Tóc ngắn (Short Hair)")
def _(H):
    M = Mesh(H)
    fl = lambda q, l, t: crown_away(H, q) * d3(1.1, .4, 1.2) + d3(0, -.1, .25)
    fuzz(H, M, 700, lambda l: np.interp(l["h"], [0, .3, .65], [.006, .011, .02]), 3, lambda l: sides(l) > .5, .008, side_flow)
    return two_layers(H, M, 950, lambda l: np.interp(sides(l), [0, 1], [.042, .02]), fl, lambda l: np.interp(sides(l), [0, 1], [.014, .005]), 4, .010, keep=lambda l: sides(l) < .7,
                      lift=.9, grav=.05, follow=.3, cling=.2, segs=5, jitter=.22)

@style("nam", "middle_part", "Rẽ ngôi giữa (Middle Part)")
def _(H):
    M = Mesh(H)
    def fl(q, l, t):
        s = np.where(l["x"] > 0, 1.0, -1.0)
        return d3(s * (1.0 - .75 * t), -.25 - .9 * t, np.where(l["z"] > .03, .30 - .45 * t, -.4))
    top = lambda l: sides(l) < .55
    fuzz(H, M, 850, lambda l: np.interp(l["h"], [0, .3, .65], [.010, .02, .034]), 12, lambda l: ~top(l), .010, side_flow)
    return two_layers(H, M, 850, lambda l: np.interp(l["z"], [-.08, 0, .085], [.075, .10, .13]), fl, lambda l: np.interp(np.abs(l["x"]), [0, .02, .06], [.012, .021, .016]), 21, .013,
                      keep=top, lift=.7, grav=.16, follow=.36, cling=.3, segs=10)

@style("nam", "layer", "Layer")
def _(H):
    M = Mesh(H)
    def fl(q, l, t):  # mái chải lệch một bên, hai bên ôm về sau tai, gáy ôm cổ
        c = crown_away(H, q, (.030, .97, -.04))
        f = c * d3(1, .5, 1) + d3(-.1, -.35, .05)
        mai = np.stack([-1.0 * np.ones(len(q)), -.25 - .5 * t * np.ones(len(q)), .45 - .7 * t * np.ones(len(q))], -1)
        ben = d3(0, -1, -.75)
        k = np.clip(l["z"] / .04, 0, 1)[:, None] * np.clip((l["h"] - .62) / .1, 0, 1)[:, None]
        b = np.clip((.66 - l["h"]) / .1, 0, 1)[:, None]
        return (f * (1 - k) + mai * k) * (1 - b) + ben * b
    r = np.random.default_rng(4)
    return two_layers(H, M, 1250, lambda l: np.interp(l["h"], [-.05, .25, .5, .7, 1], [.022, .030, .042, .070, .100]) * (.75 + .4 * r.random(len(l["x"]))), fl, lambda l: np.interp(l["h"], [0, .45, .7, 1], [.004, .006, .014, .020]), 31, .010,
                      lift=.7, grav=.12, follow=.4, cling=.35, segs=9, jitter=.14)

@style("nam", "curly", "Tóc xoăn (Curly Hair)")
def _(H):
    M = Mesh(H)
    fuzz(H, M, 700, lambda l: np.interp(l["h"], [0, .3, .65], [.005, .009, .018]), 5, lambda l: sides(l) > .55, .008, side_flow)
    fl = lambda q, l, t: crown_away(H, q) + d3(0, .1, .35)
    p, n = H.roots(1000, 41, 0, lambda l: sides(l) < .75)
    l = H.local(p)
    for a, vk in enumerate((.5, 1.0)):
        S = H.grow(p, n, np.interp(sides(l), [0, 1], [.085, .04]), fl, np.interp(sides(l), [0, 1], [.030, .010]) * vk, lift=1.3, grav=.02, follow=.18, cling=.1, segs=13, seed=42 + a, curl=(.0075, .034), jitter=.3)
        M.cards(S, .0095, seed=43 + a, taper=.35, roll=1.2, cols=(2, 8), part=.7)
    return M

@style("nam", "buzz_cut", "Đầu cua (Buzz Cut)", 1.0)
def _(H):
    return fuzz(H, Mesh(H), 1700, lambda l: np.full(len(l["x"]), .0062), 6, None, .0055, lambda q, l, t: crown_away(H, q) + d3(0, -.2, .3))

@style("nam", "quiff", "Vuốt dựng (Quiff)", .95)
def _(H):
    M = Mesh(H)
    top = lambda l: sides(l) < .55
    fuzz(H, M, 850, lambda l: np.interp(l["h"], [0, .3, .65], [.005, .009, .018]), 7, lambda l: ~top(l), .008, side_flow)
    fl = lambda q, l, t: d3(l["x"] * 1.5 + .12, np.interp(l["z"], [-.02, .08], [.1, .9]) * (1 - t) - .1 * t, -.35 - .75 * t)
    return two_layers(H, M, 750, lambda l: np.interp(l["z"], [-.08, 0, .085], [.045, .07, .10]), fl, lambda l: np.interp(l["z"], [-.08, .02, .085], [.010, .022, .040]), 51, .012,
                      keep=top, lift=1.5, grav=.0, follow=.22, cling=.12, segs=8, jitter=.16)

@style("nam", "mai_han", "Mái Hàn Quốc")
def _(H):
    M = Mesh(H)
    def fl(q, l, t):
        c = crown_away(H, q, (.02, .985, -.035))
        return c * d3(1, .6, 1) + d3(-.12, -.35, np.where(np.abs(l["x"]) < .075, .55, -.1) * (1 - .6 * t))
    fuzz(H, M, 600, lambda l: np.interp(l["h"], [-.1, .2, .5], [.008, .016, .035]), 8, lambda l: l["h"] < .40, .010, side_flow)
    return two_layers(H, M, 1050, lambda l: np.interp(l["h"], [.3, .6, 1], [.045, .08, .118]), fl, lambda l: np.interp(l["h"], [.3, .7, 1], [.010, .017, .021]), 61, .012,
                      keep=lambda l: l["h"] > .33, lift=.6, grav=.2, follow=.4, cling=.35, segs=9, jitter=.12)

@style("nam", "vuot_nguoc", "Vuốt ngược (Slick Back)")
def _(H):
    M = Mesh(H)
    fl = lambda q, l, t: d3(l["x"] * 1.0, -.25 - .3 * t, -1.0)
    return two_layers(H, M, 1150, lambda l: np.interp(l["h"], [-.05, .3, .7, 1], [.02, .055, .11, .13]), fl, lambda l: np.interp(l["h"], [0, .5, 1], [.004, .009, .013]), 71, .012,
                      lift=.35, grav=.05, follow=.5, cling=.55, segs=9, jitter=.05)

@style("nam", "moi", "Mohican", .75)
def _(H):
    M = Mesh(H)
    st = lambda l: (np.abs(l["x"]) < .034) & (l["h"] > .35)
    fuzz(H, M, 1200, lambda l: np.interp(l["h"], [0, .5, .8], [.004, .006, .009]), 14, lambda l: ~st(l), .006, side_flow)
    fl = lambda q, l, t: d3(-l["x"] * 6, 1.0, -.25)
    return two_layers(H, M, 380, lambda l: np.interp(l["z"], [-.1, 0, .08], [.03, .055, .06]), fl, lambda l: np.full(len(l["x"]), .03), 81, .011, keep=st, lift=2.0, grav=0, follow=.3, cling=0, segs=5, jitter=.14)

# ----- nữ (kiểu buông) -----
H0 = None  # đầu đang làm (long_flow cần biết độ cao cằm)

def long_flow(part=0.0, wave=0.0, fwd=.25, bang=None):
    def fl(q, l, t):
        s = np.where(l["x"] > part, 1.0, -1.0)
        k = np.clip(t * 5, 0, 1)
        front = l["z"] > .0
        low = np.clip((H0.hj[1] + .03 - q[:, 1]) / .05, 0, 1)  # qua cằm thì ôm vào cổ, rủ xuống trước ngực hoặc sau lưng, không xòe trên vai
        ax = np.abs(q[:, 0])
        fx = lerp(1.0, .05, k) * (1 - low) - low * np.clip((ax - .070) * 22, -.3, 1.6)
        face = np.clip((.064 - ax) / .012, 0, 1) * (q[:, 2] > H0.hj[2] + .05)  # vén tóc ra khỏi mặt
        fx = fx + face * 2.2
        fz = np.where(front, lerp(.12, -.10, k), lerp(-.7, -.1, k)) * (1 - low) + low * np.where(front, .75, -.55)
        return d3(np.sign(q[:, 0]) * low * fx + s * (1 - low) * fx, lerp(-.35, -1.6, k), fz)
    return fl

def long_hair(H, M, n, length, vol, part, seed, width=.017, segs=15, curl=None, grav=.45, **kw):
    a = dict(lift=.5, grav=grav, follow=.35, cling=.35, free=.45, segs=segs, jitter=.035, curl=curl)
    a.update(kw)
    return two_layers(H, M, n, length, long_flow(part), vol, seed, width, **a)

def bangs(H, M, n, length, seed, xw=.062, part=None, vol=.011, width=.011):  # mái trước trán
    keep = lambda l: (np.abs(l["x"]) < xw) & (l["z"] > .035) & (l["h"] > .62)
    def fl(q, l, t):
        side = 0 if part is None else np.where(l["x"] > part, 1.0, -1.0) * lerp(.7, .25, t)
        return d3(l["x"] * 2.5 + side, lerp(-.2, -1.6, np.clip(t * 2.2, 0, 1)), lerp(1.0, .0, np.clip(t * 2, 0, 1)))
    return two_layers(H, M, n * 5, lambda l: np.interp(l["z"], [.03, .08], [length * 1.35, length]), fl, lambda l: np.full(len(l["x"]), vol), seed, width, keep=keep, lift=.5, grav=.3, follow=.45, cling=.55, segs=8, jitter=.05)

@style("nu", "dai_thang", "Tóc dài thẳng")
def _(H):
    return long_hair(H, Mesh(H), 900, lambda l: np.interp(l["h"], [-.05, .3, 1], [.30, .38, .50]), lambda l: np.interp(l["h"], [0, .5, 1], [.008, .013, .016]), .012, 101)

@style("nu", "dai_layer", "Tóc layer")
def _(H):
    M = Mesh(H)
    rng = np.random.default_rng(3)
    long_hair(H, M, 560, lambda l: np.interp(l["h"], [-.05, .3, 1], [.24, .32, .44]), lambda l: np.interp(l["h"], [0, .5, 1], [.007, .011, .013]), -.014, 111, curl=(.006, .16, .8))
    return long_hair(H, M, 420, lambda l: np.interp(l["h"], [-.05, .3, 1], [.13, .19, .27]) * (.8 + .4 * rng.random(len(l["x"]))), lambda l: np.interp(l["h"], [0, .5, 1], [.009, .015, .017]), -.014, 121, segs=11, curl=(.009, .13, .8))

@style("nu", "ngan", "Tóc ngắn")
def _(H):
    M = Mesh(H)
    fl = lambda q, l, t: crown_away(H, q, (.02, .97, -.03)) * d3(1.1, .5, 1.1) + d3(-.30 * (l["z"] > .02), -.6, .10)
    return two_layers(H, M, 1150, lambda l: np.interp(l["h"], [-.05, .3, .7, 1], [.035, .06, .105, .13]), fl, lambda l: np.interp(l["h"], [0, .4, 1], [.007, .014, .019]), 131, .012, lift=.6, grav=.2, follow=.4, cling=.4, segs=9, jitter=.09)

@style("nu", "bob", "Tóc bob")
def _(H):
    M = Mesh(H)
    def fl(q, l, t):
        f = long_flow(.018)(q, l, t)
        return f + d3(-np.sign(l["x"]) * np.clip(t - .8, 0, 1) * 4, 0, np.where(l["z"] < 0, np.clip(t - .75, 0, 1) * 4, 0))
    # cắt ngang cằm: chiều dài đo từ gốc tới đường cắt
    return two_layers(H, M, 1050, lambda l: np.maximum((l["y"] - (H.hj[1] - .035)) * 1.18 + np.abs(np.sin(l["ang"])) * .0 + .035, .03), fl, lambda l: np.interp(l["h"], [0, .5, 1], [.013, .019, .019]), 141, .015,
                      lift=.5, grav=.4, follow=.4, cling=.4, segs=11, jitter=.03)

@style("nu", "xoan_dai", "Tóc xoăn dài")
def _(H):
    return long_hair(H, Mesh(H), 850, lambda l: np.interp(l["h"], [-.05, .3, 1], [.27, .36, .47]), lambda l: np.interp(l["h"], [0, .5, 1], [.014, .022, .026]), .01, 151, width=.013, segs=32, curl=(.013, .092, .9))

@style("nu", "xoan_ngan", "Tóc xoăn ngắn")
def _(H):
    M = Mesh(H)
    fl = lambda q, l, t: crown_away(H, q) + d3(0, -.25, .1)
    p, n = H.roots(1000, 161)
    l = H.local(p)
    for a, vk in enumerate((.5, 1.0)):
        S = H.grow(p, n, np.interp(l["h"], [0, 1], [.08, .15]), fl, np.interp(l["h"], [0, 1], [.022, .036]) * vk, lift=1.1, grav=.1, follow=.22, cling=.12, segs=18, seed=162 + a, curl=(.0095, .044), jitter=.2)
        M.cards(S, .011, seed=163 + a, taper=.4, roll=1.0, cols=(2, 8), part=.7)
    return M

@style("nu", "mai_bang", "Tóc dài mái bằng")
def _(H):
    M = Mesh(H)
    long_hair(H, M, 850, lambda l: np.interp(l["h"], [-.05, .3, 1], [.28, .36, .48]), lambda l: np.interp(l["h"], [0, .5, 1], [.008, .013, .015]), 0, 171, keep=lambda l: ~((np.abs(l["x"]) < .05) & (l["z"] > .06)))
    return bangs(H, M, 330, .082, 172)

@style("nu", "bob_mai", "Bob mái thưa")
def _(H):
    M = STY[("nu", "bob")][0](H)
    return bangs(H, M, 170, .078, 182, width=.008, vol=.016)

# ----- tóc buộc, búi, tết -----
def tied(H, M, tie, n, seed, part=None, vol=.007, keep=None, tuck=1.0):
    """Chải mọi sợi ôm đầu về điểm buộc `tie`."""
    def fl(q, l, t):
        v = tie - q
        f = unit(v)
        if part is not None:
            f = f + d3(np.where(l["x"] > part, 1.0, -1.0) * .9 * (1 - np.clip(t * 3, 0, 1)), 0, 0)
        return f
    p, nn = H.roots(n, seed, 0, keep)
    for a, vk in enumerate((.4, 1.0)):
        c = unit(p - H.C)
        ct = unit(tie - H.C)
        arc = np.arccos(np.clip((c * ct).sum(1), -1, 1)) * .108 + .012
        S = H.grow(p, nn, arc * 1.06, fl, np.full(len(p), vol * vk), lift=.25, grav=0, follow=.55, cling=.7, segs=9, seed=seed + a, jitter=.03)
        d = np.linalg.norm(S - tie, axis=2)  # qua điểm buộc rồi thì thu vào giữa
        k = np.maximum.accumulate((d < .016), axis=1)
        S = np.where(k[..., None], tie + (S - tie) * .35, S)
        M.cards(S, .013 if vk < 1 else .011, seed=seed + a, taper=.45, roll=.15)
    return M

def tail(H, M, at, dirn, length, n, seed, spread=.02, width=.014, curl=None, segs=14, grav=.35):
    rng = np.random.default_rng(seed)
    d0 = unit(np.array(dirn, float))
    u = unit(np.cross(d0, Y + .01))
    v = np.cross(d0, u)
    a, r = rng.random(n) * 6.283, np.sqrt(rng.random(n))
    off = u * (np.cos(a) * r)[:, None] + v * (np.sin(a) * r)[:, None]
    p = at + off * .010
    d = unit(d0 + off * .35)
    L = length * (.82 + .25 * rng.random(n))
    S = [p]
    for s in range(segs):
        t = (s + 1) / segs
        d = unit(d + np.array([0, -1, 0]) * grav + off * .05 * (1 - t) + rng.normal(0, .012, (n, 3)))
        want = at + off * (.012 + spread * np.sin(min(t * 1.5, 1.57)))
        p = p + d * (L / segs)[:, None]
        dist, sn, cl = H.surf(p)
        p = p + sn * np.maximum(.006 + cl + r * .012 - dist, 0)[:, None]
        S.append(p.copy())
    S = np.stack(S, 1)
    if curl:
        arc = np.linspace(0, 1, segs + 1)[None] * L[:, None]
        an = arc / curl[1] * 6.283 + rng.normal(0, .7, (n, 1))
        S = S + (u * np.cos(an)[..., None] + v * np.sin(an)[..., None]) * (curl[0] * np.clip(arc / .05, 0, 1))[..., None]
    cen = S.mean(0, keepdims=True)
    face = unit(S - cen + 1e-5)
    M.cards(S, width, seed=seed, taper=.6, roll=.3, face=face)

def band(M, at, dirn, r=.0125, h=.012, dark=.12):  # dây buộc
    d0 = unit(np.array(dirn, float))
    u = unit(np.cross(d0, Y + .01))
    v = np.cross(d0, u)
    K = 17
    a = np.linspace(0, 2 * np.pi, K)
    for k in range(3):
        ring = at + d0 * (k - 1) * h * .3 + np.outer(np.cos(a), u) * r + np.outer(np.sin(a), v) * r
        S = ring[None]
        M.cards(S, h * .8, seed=900 + k, taper=0, roll=0, cols=(0, 1), face=unit(S - at), depth=np.full((1, K), dark))

@style("nu", "buoc_cao", "Tóc buộc đuôi ngựa")
def _(H):
    M = Mesh(H)
    tie = np.array([0, H.hj[1] + .78 * H.hh, H.hj[2] - .080])
    tied(H, M, tie, 800, 201)
    at = tie + np.array([0, .002, -.004])
    tail(H, M, at, (0, .25, -1), .36, 170, 202, spread=.024, curl=(.004, .15))
    band(M, at + np.array([0, .001, -.004]), (0, .25, -1))
    return bangs(H, M, 60, .10, 203, xw=.07, part=0.0, width=.007, vol=.013)

@style("nu", "buoc_thap", "Tóc buộc thấp")
def _(H):
    M = Mesh(H)
    tie = np.array([0, H.hj[1] + .20 * H.hh, H.hj[2] - .070])
    tied(H, M, tie, 850, 211, part=.012, vol=.010)
    at = tie + np.array([0, -.006, -.014])
    tail(H, M, at, (0, -.8, -.6), .30, 160, 212, spread=.02)
    band(M, at, (0, -.8, -.6))
    return M

def bun(H, M, at, r, seed, n=130):
    rng = np.random.default_rng(seed)
    out = unit(at - H.C)
    u = unit(np.cross(out, Y + .02))
    v = np.cross(out, u)
    K = 16
    for lay in range(2):
        ph = rng.random(n) * 6.283
        tilt = rng.normal(0, .55, n)
        lat = rng.uniform(-1.25, 1.25, n)
        a = ph[:, None] + np.linspace(0, 2.4, K)[None]
        la = lat[:, None] + tilt[:, None] * np.linspace(-.5, .5, K)[None]
        R = r * (.88 + .12 * lay)
        prof = np.cos(la)
        S = at + out * .55 * r + (u[None, None] * (np.cos(a) * prof)[..., None] + v[None, None] * (np.sin(a) * prof)[..., None]) * R + out[None, None] * (np.sin(la) * R * .8)[..., None]
        M.cards(S, .012, seed=seed + lay, taper=.25, roll=.12, face=unit(S - at - out * .5 * r))
    return M

@style("nu", "bui_cao", "Tóc búi cao")
def _(H):
    M = Mesh(H)
    tie = np.array([0, H.hj[1] + .93 * H.hh, H.hj[2] - .055])
    tied(H, M, tie, 850, 221, vol=.008)
    bun(H, M, tie, .040, 222, 170)
    return bangs(H, M, 46, .11, 223, xw=.07, part=0.0, width=.007, vol=.014)

@style("nu", "bui_thap", "Tóc búi thấp")
def _(H):
    M = Mesh(H)
    tie = np.array([0, H.hj[1] + .28 * H.hh, H.hj[2] - .078])
    tied(H, M, tie, 850, 231, part=.012, vol=.010)
    return bun(H, M, tie, .036, 232, 160)

@style("nam", "bui_nam", "Búi tóc nam (Man Bun)", .95)
def _(H):
    M = Mesh(H)
    tie = np.array([0, H.hj[1] + .86 * H.hh, H.hj[2] - .070])
    top = lambda l: sides(l) < .6
    fuzz(H, M, 850, lambda l: np.interp(l["h"], [0, .3, .65], [.005, .008, .014]), 15, lambda l: ~top(l), .007, side_flow)
    tied(H, M, tie, 560, 241, vol=.009, keep=top)
    return bun(H, M, tie, .025, 242, 90)

def braid(H, M, path, r, seed, n=26):
    """Bím ba: ba lọn quấn nhau dọc `path` (K, 3)."""
    K = len(path)
    T = unit(np.gradient(path, axis=0))
    _, sn, _ = H.surf(path)
    s = unit(np.cross(T, sn))
    nn = np.cross(s, T)
    arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    rng = np.random.default_rng(seed)
    fade = np.interp(arc / arc[-1], [0, .1, .85, 1], [.8, 1, .75, .45])[:, None]
    for k in range(3):
        a = arc / .062 * 6.283 + k * 2.0944
        c = path + (s * np.sin(a)[:, None] * r * 1.05 + nn * np.sin(2 * a)[:, None] * r * .5) * fade
        tt = unit(np.gradient(c, axis=0))
        u = unit(np.cross(tt, nn))
        v = np.cross(u, tt)
        ang = np.linspace(0, 6.283, n, endpoint=False) + rng.random()
        off = (u[None] * np.cos(ang)[:, None, None] * .85 + v[None] * np.sin(ang)[:, None, None] * .62) * r * fade[None]
        S = c[None] + off
        M.cards(S, r * .75, seed=seed + k, taper=.1, roll=.05, face=unit(off))

def hang(H, at, dirn, length, K, grav=.4, off=.02):
    p, d = at.copy(), unit(np.array(dirn, float))
    out = [p.copy()]
    for _ in range(K - 1):
        d = unit(d + np.array([0, -1, 0]) * grav)
        p = p + d * length / (K - 1)
        dist, sn, cl = H.surf(p[None])
        p = p + sn[0] * max(off + cl[0] - dist[0], 0)
        out.append(p.copy())
    return np.array(out)

@style("nu", "tet_bim", "Tóc tết bím")
def _(H):
    M = Mesh(H)
    tie = np.array([0, H.hj[1] + .30 * H.hh, H.hj[2] - .074])
    tied(H, M, tie, 850, 251, part=.0, vol=.010)
    path = hang(H, tie + np.array([0, .0, -.008]), (0, -.6, -.7), .34, 60, off=.018)
    braid(H, M, path, .0125, 252)
    band(M, path[-3], path[-1] - path[-5], .008, .012)
    tail(H, M, path[-2], (0, -1, 0), .05, 40, 253, spread=.008, width=.008, segs=4)
    return bangs(H, M, 60, .10, 254, xw=.07, part=0.0, width=.007, vol=.013)

@style("nu", "hai_ben", "Buộc hai bên")
def _(H):
    M = Mesh(H)
    for s in (1, -1):
        tie = np.array([s * .066, H.hj[1] + .42 * H.hh, H.hj[2] - .040])
        tied(H, M, tie, 460, 261 + s, vol=.009, keep=lambda l, s=s: l["x"] * s > .0)
        at = tie + np.array([s * .014, -.004, -.008])
        tail(H, M, at, (s * .7, -.5, -.2), .27, 100, 264 + s, spread=.018, curl=(.006, .10))
        band(M, at, (s * .7, -.5, -.2))
    return bangs(H, M, 230, .08, 268)

# ----- râu -----
BEARD = {}
def beard(name, label, shadow):
    def f(fn):
        BEARD[name] = (fn, label, shadow)
        return fn
    return f

def chin_roots(H, n, seed, keep):
    P = H.P
    cen = P.g[P.tri].mean(1)
    f = beard_field(cen, "nam") > .02
    p, m = P.points(n * 4, f, seed)
    mo = mouth_center("nam", P.g)
    ok = (beard_field(p, "nam") > np.random.default_rng(seed).random(len(p)) * .8 + .15) & keep(p, mo) & (m[:, 1] > -.5)
    return p[ok][:n], m[ok][:n], mo

def whisk(H, M, n, seed, L, keep, width=.0045, fl=None, vol=.004, segs=4, curl=None):
    p, m, mo = chin_roots(H, n, seed, keep)
    fl = fl or (lambda q, l, t: d3(q[:, 0] * 3, -1, .35))
    ln = L(p, mo) if callable(L) else np.full(len(p), L)
    S = H.grow(p, m, ln * (.8 + .4 * np.random.default_rng(seed).random(len(p))), fl, np.full(len(p), vol), lift=.55, grav=.1, follow=.3, cling=.2, segs=segs, seed=seed, jitter=.16, curl=curl)
    return M.cards(S, width * .8, seed=seed, taper=.6, roll=.6, cols=(3, 8), part=.3)

is_mus = lambda p, mo: (p[:, 1] > mo[1] + .003) & (np.abs(p[:, 0]) < .031)
is_goat = lambda p, mo: (p[:, 1] < mo[1] - .008) & (np.abs(p[:, 0]) < .024)
is_ring = lambda p, mo: (np.abs(p[:, 0]) < .034) & (np.abs(p[:, 0]) > .022) & (np.abs(p[:, 1] - mo[1]) < .03)
mus_flow = lambda q, l, t: d3(np.sign(q[:, 0]) * 1.1, -.75, .1)
no = lambda *a: False

@beard("rau_ngan", "Râu ngắn", 1.0)
def _(H):
    M = whisk(H, Mesh(H), 1100, 1, .005, lambda p, mo: ~is_mus(p, mo), .0035, vol=.0022, segs=2)
    return whisk(H, M, 260, 2, .005, is_mus, .0035, mus_flow, .0022, 2)

@beard("quai_non", "Râu quai nón", 1.0)
def _(H):
    ln = lambda p, mo: np.interp(p[:, 1], [mo[1] - .05, mo[1] - .02, mo[1] + .05], [.017, .016, .008])
    M = whisk(H, Mesh(H), 1500, 3, ln, lambda p, mo: ~is_mus(p, mo), .0070, vol=.006, segs=4, curl=(.0014, .014))
    return whisk(H, M, 800, 4, .013, is_mus, .005, mus_flow, .005, 4)

@beard("rau_cam", "Râu cằm", 0.0)
def _(H):
    return whisk(H, Mesh(H), 420, 5, .026, is_goat, .0055, lambda q, l, t: d3(-q[:, 0] * 10, -1, .25), .006, 5)

@beard("ria_mep", "Ria mép", 0.0)
def _(H):
    return whisk(H, Mesh(H), 800, 6, .012, is_mus, .005, mus_flow, .004, 4)

@beard("ria_cam", "Ria mép và râu cằm", 0.0)
def _(H):
    M = whisk(H, Mesh(H), 700, 7, .011, is_mus, .005, mus_flow, .004, 4)
    return whisk(H, M, 380, 8, .020, is_goat, .0055, lambda q, l, t: d3(-q[:, 0] * 8, -1, .25), .005, 5)

@beard("vong_mieng", "Râu vòng quanh miệng", 0.0)
def _(H):
    k = lambda p, mo: is_mus(p, mo) | is_goat(p, mo) | is_ring(p, mo)
    return whisk(H, Mesh(H), 900, 9, .009, k, .0042, lambda q, l, t: d3(np.sign(q[:, 0]) * .4, -1, .1), .003, 3)

@beard("rau_dai", "Râu dài", 1.0)
def _(H):
    ln = lambda p, mo: np.interp(p[:, 1], [mo[1] - .07, mo[1] - .03, mo[1] + .05], [.085, .065, .012])
    M = whisk(H, Mesh(H), 750, 10, ln, lambda p, mo: ~is_mus(p, mo), .010, lambda q, l, t: d3(-q[:, 0] * 6 * t, -1, .22), .010, 6, (.002, .03))
    return whisk(H, M, 700, 11, .018, is_mus, .006, mus_flow, .006, 4)

if __name__ == "__main__":
    only = ARG["only"].split(",") if "only" in ARG else None
    for sex, d in (("nam", "male"), ("nu", "female")):
        if ARG.get("sex", sex) != sex:
            continue
        H = H0 = Head(sex)
        for (s, n), (fn, label, sh) in STY.items():
            if s == sex and (only is None or n in only):
                fn(H).finish(f"{GODOT}/characters/hair/{d}/{n}.glb")
        if sex == "nam":
            for n, (fn, label, sh) in BEARD.items():
                if only is None or n in only:
                    fn(H).finish(f"{GODOT}/characters/beards/{n}.glb", "rau", hat=False)
