"""Bước 5: quần áo, giày. Mỗi món là một GLB riêng cho từng giới, chung bộ xương, tự co giãn theo dáng người.
    python3 make_cloth.py [--sex=nam|nu] [--only=ten,ten] [--list]
Thêm món mới: viết một hàm @wear(ô, mã, tên, màu...) bên dưới rồi chạy lại với --only=mã."""
import sys, traceback
from garment import *
import make_base as MB

ARG = dict((a[2:].split("=", 1) + ["1"])[:2] for a in sys.argv[1:] if a.startswith("--"))
X, Y, Z = np.eye(3)
S_ = lambda n: f"{SYS}clothes/{n}/{n}.mhclo"
T_ = lambda n, k: f"{SYS}clothes/{n}/{n}_{k}.png"
DR = W + "/p/legacy-dresses_pk1_CC0/"
FW = W + "/p/legacy-CC0_Footwear_pk1/"
ITEMS = {}

def wear(slot, i, ten, mau, sex="ca", **kw):
    def f(fn):
        ITEMS[i] = dict(fn=fn, slot=slot, ten=ten, mau=mau, sex=sex, **kw)
        return fn
    return f

def person(sex):
    P = Person(sex)
    # thân để vải va chạm: làm phẳng ngực, mông cho vải căng qua như thật
    u = np.zeros(len(BV), np.float32)
    y, z = P.g[:NB, 1], P.g[:NB, 2]
    t = P.j["upperarm_l"][1]
    arm = BW[:, [i for i, b in enumerate(BONES) if b[:-2] in ("upperarm", "lowerarm", "hand", "clavicle") or b[:3] in ("ind", "mid", "pin", "rin", "thu")]].sum(1)[:NB]
    u[:NB] = ((y < t + .02) & (y > P.j["thigh_l"][1] - .12) & (np.abs(P.g[:NB, 0]) < .3)) * (1 - arm)
    g = MB.smooth_op(u, 14)(P.g)
    n = np.zeros_like(g); n[:NB] = normals(g, MB.FACES)[:NB]
    P.soft = g + n * (u * .003)[:, None]
    return P

_old = Garment.drape
def drape(g, name, pin=None, **kw):
    P = g.P
    a = P.g
    P.g = P.soft
    try:
        return _old(g, name, pin, **kw)
    finally:
        P.g = a
Garment.drape = drape

def lift_neck(P, g, h, lo=.013):
    """Vải quanh chân cổ, vai nâng cao hơn da để cơ thang không lòi ra giữa các đỉnh."""
    for q in (g, h):
        w = np.interp(q.p[:, 1], [P.j["upperarm_l"][1] - .03, P.j["upperarm_l"][1] + .02], [0, 1]) * np.interp(np.abs(q.p[:, 0]), [.035, .055, .13, .17], [0, 1, 1, 0])  # chừa giữa ngực cho khóa kéo
        q.clear(np.where(w > 0, .0035 + (lo - .0035) * w, -1.0), 2)

def hide_pit(P, o):
    """Ẩn da ở nách dưới áo dài tay: nếp gấp nách hay lòi da khi buông tay."""
    f = os.path.join(os.path.dirname(o), "che_" + os.path.basename(o)[:-4] + ".png")
    i_, bp, _ = P._buv
    m = i_ >= 0
    H = np.zeros(m.shape, np.float32)
    for s in "lr":
        a = P.j["upperarm_" + s]
        H[m] = np.maximum(H[m], np.linalg.norm(bp[m] - (a + [-np.sign(a[0]) * .015, -.085, 0]), axis=1) < .075)
    H = grow(H, m, 4)
    a = np.asarray(Image.open(f), np.float32) / 255
    Image.fromarray((np.minimum(a, 1 - H) * 255).astype(np.uint8)).save(f, optimize=True)

def two(g, name, sim=True, ao=True, lo=.005, **kw):
    """Chia nhỏ một lần làm lưới trong game, hai lần làm lưới mịn; cho rủ; trả (thô, mịn)."""
    g.subdiv()
    h = copy(g).subdiv()
    top = kw.pop("ao", False)
    L = (lambda: np.maximum(level(g.P, h.p, 0) + .002, lo)) if top else (lambda: lo)
    h.clear(L())
    if sim:
        h.drape(name, **{k: v for k, v in kw.items() if k != "pin"}, pin=kw["pin"](h) if "pin" in kw else None)
    kw.get("sau")
    h.clear(np.maximum(L() - .002, .0035) if top else .0035, 2)
    g.p = h.p[:len(g.p)].copy()  # đỉnh thô là phần đầu của lưới mịn
    g.relax(1, .25)
    return g, h

def copy(g):
    import copy as C
    h = C.copy(g)
    h.p, h.vt = g.p.copy(), g.vt.copy()
    h.f, h.ft = [list(q) for q in g.f], [list(q) for q in g.ft]
    h.extra = Solid()
    return h

class Key:  # các mốc cơ thể
    def __init__(k, P):
        j = P.j
        k.crotch = P.g[:NB][(np.abs(P.g[:NB, 0]) < .012) & (P.g[:NB, 1] > j["calf_l"][1]) & (P.g[:NB, 1] < j["pelvis"][1] + .03)][:, 1].min()
        k.hip, k.waist = j["thigh_l"][1], j["spine_01"][1] + .045
        k.sh, k.knee, k.ank = j["upperarm_l"][1], j["calf_l"][1], j["foot_l"][1]
        k.nk = j["neck_01"][1]

def arm_t(P, p):  # vị trí dọc cánh tay: 0 vai, 1 khuỷu, 2 cổ tay; <0 ở thân
    out = np.full(len(p), -1.)
    for s in "lr":
        a, b, c = P.j["upperarm_" + s], P.j["lowerarm_" + s], P.j["hand_" + s]
        t1, t2 = (p - a) @ (b - a) / ((b - a) @ (b - a)), (p - b) @ (c - b) / ((c - b) @ (c - b))
        side = np.sign(p[:, 0]) == np.sign(a[0])
        q = np.where((t1 < 1)[:, None], a + np.maximum(t1, 0)[:, None] * (b - a), b + np.maximum(t2, 0)[:, None] * (c - b))
        side &= (np.linalg.norm(p - q, axis=1) < .14) & (np.abs(p[:, 0]) > abs(a[0]) - .03)
        t = np.where(t1 < 1, t1, 1 + np.maximum(t2, 0))
        out = np.where(side, t, out)
    return out

def level(P, p, lo_y):  # áo buông: dưới eo phồng ra để trùm cạp quần
    k = Key(P)
    return np.interp(p[:, 1], [k.hip - .05, k.waist, k.waist + .08], [.0165, .0145, .005])

def ribs(g, names, rings, mat="gan_m"):
    """Bo gấu: mặt nằm trong `rings` vòng tính từ các mép đã chọn."""
    m = ["thun_m"] * len(g.f) if not hasattr(g, "mats") else g.mats
    for lp, n in zip(names, rings):
        d = ring_dist(g, lp, n + 2)
        for i, q in enumerate(g.f):
            if max(d[x] for x in q) <= n:
                m[i] = mat
    g.mats = m
    return g

def find(g, P):  # nhận diện mép: cổ, gấu, hai cổ tay
    k = Key(P)
    out = {}
    for lp in g.loops():
        c = g.p[lp].mean(0)
        if len(lp) < 8:
            continue
        if abs(c[0]) > .12:
            out["tay_l" if c[0] > 0 else "tay_r"] = lp
        elif c[1] > k.sh:
            out.setdefault("co", lp)
        else:
            out.setdefault("gau", lp)
    return out

def tighten(g, lp, n, k, ao=True, lo=.004):  # bóp bo lại gần người
    d = ring_dist(g, lp, n + 2)
    s, nn = g.dist()
    w = np.clip(1 - d / (n + 1.), 0, 1)
    g.p = g.p - nn * ((s - lo) * w * k)[:, None]
    return g

def neck_ring(g, P, lp, n=72):  # đường cổ áo, theo chiều kim đồng hồ từ sau gáy
    q = resample(g.p[lp], n)
    a = np.arctan2(q[:, 0], -(q[:, 2] - q[:, 2].mean()))
    q = np.roll(q, -np.argmin(np.abs(a)), 0)
    if q[n // 4, 0] < 0:
        q = q[::-1]
        q = np.roll(q, 1, 0)
    return q

def smooth_loop(q, it):
    for _ in range(it):
        q = q * .5 + (np.roll(q, 1, 0) + np.roll(q, -1, 0)) * .25
    return q

def collar(g, P, lp, mat, h=.040, fall=.052, open_=.030, col="ffffff"):
    """Cổ bẻ: chân cổ đứng rồi lật xuống, hở ở trước."""
    q = smooth_loop(neck_ring(g, P, lp), 3)
    n = len(q)
    c = q.mean(0)
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    f = np.abs(((a - np.pi + np.pi) % (2 * np.pi)) - np.pi)  # 0 sau gáy .. pi trước
    k = np.flatnonzero(f < np.pi - open_ / .07)
    order = np.concatenate([k[k > n // 2], k[k <= n // 2]])
    q = q[order]; f = f[order]
    o = unit((q - c) * [1, 0, 1])
    front = np.clip((f - 1.9) / 1.1, 0, 1)
    s = np.array([(0, -.004), (-.004, .012), (-.008, .024), (-.007, .031), (.000, .032), (.010, .022), (.018, .006), (.024, -.010)])
    s2 = s.copy()
    G = np.zeros((len(q), len(s), 3))
    for j in range(len(s)):
        up = s[j, 1] * (h / .031 if s[j, 1] > 0 else 1) * (1 - .45 * front) if j < 5 else None
        r = s[j, 0]
        if j >= 5:
            t = (j - 4) / 3
            up = h * (1 - .45 * front) - fall * t * (1 + .35 * front)
            r = .003 + .021 * t
        G[:, j] = q + o * np.reshape(r, (-1, 1)) + Y * np.reshape(up, (-1, 1))
    # mũi cổ nhọn, chúi ra trước
    tip = np.clip((f - 2.2) / .7, 0, 1)
    G[:, 5:] += (Z * .010 - Y * .010)[None, None] * (tip[:, None] * np.linspace(.3, 1, 3)[None])[..., None]
    # hai mũi cổ tách ra thành hình chữ V
    away = unit(np.stack([np.where(q[:, 0] >= 0, 1., -1.), 0 * f, 0 * f - .35], 1))
    G[:, 4:] += (away * (tip ** 1.5)[:, None])[:, None] * np.array([0, .006, .016, .027])[None, :, None]
    # không lẹm vào áo và cổ
    F = G.reshape(-1, 3)
    d, nn = g.dist(F)
    lo = np.tile(np.array([.001, .003, .004, .006, .010, .010, .010, .010]), len(q))
    hn = nn * [1, 0, 1]
    F = F + np.where(np.tile(np.arange(8) >= 4, len(q))[:, None], hn * np.maximum(lo - d, 0)[:, None], 0)
    G = F.reshape(G.shape)
    g.extra.grid(mat, G, flip=False, col=col)
    g.extra.grid(mat, G - o[:, None] * .0012, flip=True, col=col)
    e = np.concatenate([G[0], G[1:, -1], G[-1, ::-1][1:]])
    g.extra.tube(mat, e, .0011, 5, col=col)
    return G

def front_line(g, P, y0, y1, n, x=0.0, off=.0005):  # đường giữa thân trước, bám mặt áo
    nn = g.nrm()
    m = (nn[:, 2] > .2) & (np.abs(g.p[:, 0] - x) < .05)
    t = cKDTree(g.p[m][:, :2])
    ys = np.linspace(y0, y1, n)
    d, i = t.query(np.stack([np.full(n, x), ys], 1), k=5)
    w = 1 / (d + .004) ** 2; w /= w.sum(1, keepdims=True)
    q = g.p[m][i]
    z = (q[..., 2] * w).sum(1)
    no = unit((nn[m][i] * w[..., None]).sum(1))
    z = smooth_loop(np.concatenate([z, z[::-1]])[:, None], 3)[:n, 0]
    return np.stack([np.full(n, x), ys, z], 1) + no * off, no

def buttons(g, P, y0, y1, n, mat="nhua", col="e9e6de", r=.0052, x=0.0):
    p, no = front_line(g, P, y0, y1, n, x, .0022)
    for a, b in zip(p, no):
        g.extra.lathe(mat, [(r, -.0010), (r, .0006), (r * .85, .0012), (r * .6, .0007), (0, .0007)], a, b, 12, col=col)

def placket(g, P, y0, y1, w=.030, mat="vai_m", col="f4f4f4", x=0.0):
    p, no = front_line(g, P, y0, y1, 26, x, .0012)
    g.extra.ribbon(mat, p, no, w, .0010, closed=False, col=col)

def zip_(g, P, y0, y1, x=0.0, col="b9bcc0"):
    p, no = front_line(g, P, y0, y1, 60, x, .0008)
    g.extra.ribbon("vai", p, no, .018, .0008, closed=False, col="26272a")
    g.extra.ribbon("kim", p + no * .0008, no, .0055, .0012, closed=False, col=col)
    a, b = p[-2], no[-2]
    g.extra.box("kim", a + b * .004 - Y * .010, (.0045, .020, .0016), np.stack([X, Y, Z], 1), .3, col=col)

def pocket(g, P, cx, cy, w, h, mat, col="f0f0f0", flap=False, off=.0035):
    U, V = 9, 9
    G = np.zeros((U, V, 3))
    for i, u in enumerate(np.linspace(-.5, .5, U)):
        p, no = front_line(g, P, cy - h / 2, cy + h / 2, V, cx + u * w, off)
        G[i] = p
    e = np.ones((U, V)); e[0] = e[-1] = 0; e[:, 0] = 0
    G[..., 2] -= (1 - e) * off * .8
    g.extra.grid(mat, G, flip=False, col=col)
    top = G[:, -1]
    g.extra.tube(mat, top, .0012, 5, col=col)
    return G

# ===================== ÁO =====================
def tee(P, long=False, name="ao_phong", grow_=.05, inf=0.0, **kw):
    if long:
        g = Garment(P, S_("male_casualsuit02"), [1])
    else:
        g = Garment(P, S_("male_casualsuit04"), [0]) if P.sex == "nam" else Garment(P, S_("female_casualsuit01"), [0])
    if inf:
        g.inflate(inf)
        g.relax(2, .4)
    g.clear(np.maximum(level(P, g.p, 0), inf * .6))
    return g

@wear("ao", "ao_phong", "Áo phông", "d9d8d3", hoa=1)
def _(P, o):
    g, h = two(tee(P), "ao_phong", ao=True, lo=.006, rong=.05, khung=30)
    e = find(g, P)
    g.mats = ["thun_m"] * len(g.f)
    ribs(g, [e["co"]], [1])
    finish(g, h, o, "ao", mats=g.mats)

@wear("ao", "ao_dai_tay", "Áo thun dài tay", "2b3a55", hoa=1)
def _(P, o):
    g, h = two(tee(P, True), "ao_dai_tay", ao=True, lo=.006, rong=.05, khung=30)
    e = find(g, P)
    g.mats = ["thun_m"] * len(g.f)
    ribs(g, [e["co"], e["tay_l"], e["tay_r"]], [1, 2, 2])
    finish(g, h, o, "ao", mats=g.mats)

@wear("ao", "ba_lo", "Áo ba lỗ", "d4d4d0", sex="nam", hoa=1)
def _(P, o):
    g = tee(P)
    k = Key(P)
    x = P.j["upperarm_l"][0]
    cut = lambda p: np.abs(p[:, 0]) < np.interp(p[:, 1], [k.sh - .12, k.sh - .06, k.sh + .03], [x + .02, x - .022, x - .045])
    ok = cut(g.p)
    sel = [i for i, q in enumerate(g.f) if ok[q].all()]
    g.f = [g.f[i] for i in sel]; g.ft = [g.ft[i] for i in sel]; g.compact(); g.relax(3, .5, w=g.rim() * 1.)
    g, h = two(g, "ba_lo", ao=True, lo=.005, rong=.03, khung=26)
    finish(g, h, o, "ao", mats=["gan_m"] * len(g.f))

def shirt(P):
    return tee(P, True)
def cuff(g, lp, mat, w=.055):
    """Măng sét: ống vải ôm cổ tay."""
    q = smooth_loop(resample(g.p[lp], 40), 3); c = q.mean(0)
    d = ring_dist(g, lp, 9); c2 = g.p[(d >= 3) & (d <= 4)].mean(0)
    ax = unit(c2 - c)
    r = unit(q - c); q = c + (q - c) * .97
    G = np.stack([q + r * a + ax * b for a, b in ((.001, -.004), (.0045, -.004), (.0050, .004), (.0055, w - .006), (.0050, w), (.001, w + .002))], 1)
    t = cKDTree(g.p); nn = g.nrm()
    F = G.reshape(-1, 3); di, i = t.query(F, k=4)
    out = ((F[:, None] - g.p[i]) * nn[i]).sum(-1).mean(1)
    F = F + unit(nn[i].mean(1)) * np.maximum(np.tile([-.001, .002, .003, .003, .002, -.001], 40) - out, 0)[:, None]
    G = F.reshape(G.shape)
    fl = (np.cross(G[1, 2] - G[0, 2], G[0, 3] - G[0, 2]) * r[0]).sum() < 0
    g.extra.grid(mat, G, closed_u=True, flip=fl)

def shirt_done(g, h, P, o, mat, short=False):
    k = Key(P)
    ft = (np.abs(g.p[:, 0]) < .05) & (g.nrm()[:, 2] > .1)
    y0 = g.p[ft][:, 1].min() + .03
    e = find(g, P)
    y1 = k.nk - .085
    if True:
        q = g.p[e["co"]]; y1 = q[q[:, 2].argmax()][1] - .022
        collar(g, P, e["co"], mat, .026, .048, .020)
        if not short:
            for a in ("tay_l", "tay_r"):
                cuff(g, e[a], mat)
    placket(g, P, y0 - .025, y1 + .015, .028, mat)
    buttons(g, P, y0 + .02, y1, 7)
    finish(g, h, o, "ao", mats=[mat] * len(g.f))

@wear("ao", "so_mi", "Sơ mi", "c9d3e0", hoa=1)
def _(P, o):
    g = shirt(P); g.clear(level(P, g.p, 0))
    g, h = two(g, "so_mi", ao=True, lo=.005, rong=.035, khung=26, uon=.4)
    shirt_done(g, h, P, o, "vai_m")

@wear("ao", "so_mi_ngan", "Sơ mi ngắn tay", "2f6f73", hoa=1, hoa_san="hoa")
def _(P, o):
    g = shirt(P)
    t = arm_t(P, g.p)
    ok = t < .78
    sel = [i for i, q in enumerate(g.f) if ok[q].all()]
    g.f = [g.f[i] for i in sel]; g.ft = [g.ft[i] for i in sel]; g.compact(); g.relax(3, .5, w=g.rim() * (np.abs(g.p[:, 0]) > .2))
    a = arm_t(P, g.p)
    g.inflate(np.clip(a, 0, 1) * .010)
    g.clear(level(P, g.p, 0))
    g, h = two(g, "so_mi_ngan", ao=True, lo=.006, rong=.04, khung=26, uon=.3)
    shirt_done(g, h, P, o, "vai_m", True)

@wear("ao", "polo", "Áo polo", "1f4d3a", hoa=1)
def _(P, o):
    g, h = two(tee(P), "polo", ao=True, lo=.006, rong=.03, khung=26, uon=.25)
    e, k = find(g, P), Key(P)
    g.mats = ["thun_m"] * len(g.f)
    ribs(g, [e[x] for x in ("tay_l", "tay_r") if x in e], [1, 1])
    q = g.p[e["co"]]
    y1 = q[q[:, 2].argmax()][1]
    placket(g, P, y1 - .13, y1 - .002, .030, "thun_m")
    buttons(g, P, y1 - .11, y1 - .018, 3)
    collar(g, P, e["co"], "gan_m", .022, .042, .014)
    finish(g, h, o, "ao", mats=g.mats)

def hood(g, P, lp, mat):
    """Mũ áo buông sau lưng: tấm vải từ vòng cổ đổ ra sau thành túi."""
    q = smooth_loop(neck_ring(g, P, lp), 4)
    n = len(q)
    c = q.mean(0)
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    back = .5 + .5 * np.cos(a)  # 1 sau gáy, 0 trước ngực
    o = unit((q - c) * [1, 0, 1])
    V = 15
    t = np.linspace(0, 1, V)
    # tiết diện: từ cổ áo đi ra ngoài, xuống lưng, vòng lên lại thành miệng mũ
    big = np.array([(0, 0), (.016, -.012), (.032, -.038), (.050, -.075), (.066, -.115), (.082, -.140), (.098, -.140), (.108, -.112), (.106, -.075), (.098, -.040), (.086, -.010), (.070, .012), (.054, .026), (.038, .030), (.026, .022)])
    small = np.array([(0, 0), (.006, -.004), (.012, -.010), (.018, -.015), (.022, -.018), (.026, -.018), (.029, -.014), (.030, -.008), (.029, -.001), (.026, .006), (.022, .011), (.017, .014), (.012, .014), (.008, .011), (.005, .007)])
    G = np.zeros((n, V, 3))
    kk = back ** 1.3
    for j in range(V):
        s = small[j][None] * (1 - kk[:, None]) + big[j][None] * kk[:, None]
        G[:, j] = q + o * s[:, :1] * [1, 0, 1] * np.array([.80 + .25 * kk, kk * 0 + 1, .80 + .25 * kk]).T + Y * s[:, 1:]
    G += Y * .006 * np.sin(a * 3)[:, None, None] * t[None, :, None] * kk[:, None, None]
    F = G.reshape(-1, 3)
    d, nn = g.dist(F)
    F = F + nn * np.maximum(np.tile(np.linspace(.010, .026, V), n) - d, 0)[:, None]
    G = F.reshape(G.shape)
    for _ in range(3):
        G[:, 1:-1] = G[:, 1:-1] * .5 + (G[:, :-2] + G[:, 2:]) * .25
        G = G * .6 + (np.roll(G, 1, 0) + np.roll(G, -1, 0)) * .2
    G[:, 0] = q - o * .002
    g.extra.grid(mat, G, closed_u=True, flip=True)
    g.extra.grid(mat, G - unit(np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0))) * .0018, closed_u=True, flip=False, col="d8d8d8")
    g.extra.tube(mat, G[:, -1], .0032, 7, closed=True)
    return G

def cords(g, P, lp, col="ececea"):
    q = g.p[lp]
    f = q[q[:, 2].argmax()]
    for s in (1, -1):
        p, no = front_line(g, P, f[1] - .16, f[1] + .004, 20, s * .026, .0050)
        p[:, 0] += s * .004 * np.sin(np.linspace(0, 4, 20))
        g.extra.tube("vai", p, .0022, 7, col=col)
        g.extra.lathe("kim", [(.0026, 0), (.0029, .002), (.0029, .012), (.0024, .014)], p[0] - Y * .012, Y, 9, col="c8cacd")

def sweat(P, name, inf, mat, rib=3, **kw):
    g = tee(P, True, inf=inf)
    g.clear(inf + .003)
    g, h = two(g, name, ao=True, lo=inf * .6, rong=kw.pop("rong", .04), khung=28, **kw)
    e = find(g, P)
    for q in (g, h):
        m = 2 if q is h else 1
        f = find(q, P)
        for a in ("tay_l", "tay_r"):
            tighten(q, f[a], rib * m, .75, .006)
        tighten(q, f["gau"], rib * m, .45, .012)
    g.mats = [mat] * len(g.f)
    ribs(g, [e["tay_l"], e["tay_r"], e["gau"]], [rib, rib, rib])
    return g, h, e

@wear("ao", "hoodie", "Áo hoodie", "5b6068", hoa=1, day=.6)
def _(P, o):
    g, h, e = sweat(P, "hoodie", .012, "ni_m", uon=1.0, rong=.05)
    k = Key(P)
    hood(g, P, e["co"], "ni_m")
    cords(g, P, e["co"])
    y = g.p[e["gau"]][:, 1].mean()
    # túi trước hình thang
    U, V = 17, 9
    G = np.zeros((U, V, 3))
    for j, v in enumerate(np.linspace(0, 1, V)):
        w = np.interp(v, [0, .35, 1], [.135, .135, .095])
        for i, u in enumerate(np.linspace(-1, 1, U)):
            p, no = front_line(g, P, y + .075 + v * .165, y + .075 + v * .165 + 1e-4, 2, u * w, .0060 if 0 < i < U - 1 and 0 < j < V - 1 else .0012)
            G[i, j] = p[0]
    g.extra.grid("ni_m", G, flip=False, col="f2f2f2")
    for r in (0, -1):
        g.extra.tube("ni_m", G[r], .0016, 5, col="e0e0e0")
    finish(g, h, o, "ao", mats=g.mats)

@wear("ao", "ao_len", "Áo len", "b98f5a", hoa=1, day=.35)
def _(P, o):
    g, h, e = sweat(P, "ao_len", .008, "len_m", uon=.8, rong=.035)
    ribs(g, [e["co"]], [1])
    q = smooth_loop(neck_ring(g, P, e["co"]), 3)
    g.extra.tube("gan_m", q + Y * .003, .0068, 9, closed=True, sq=1.5)
    finish(g, h, o, "ao", mats=g.mats)

@wear("ao", "bomber", "Áo khoác bomber", "2c3326", day=.7)
def _(P, o):
    g, h, e = sweat(P, "bomber", .015, "du_m", uon=.6, rong=.075)
    q = smooth_loop(neck_ring(g, P, e["co"]), 3)
    d = unit((q - q.mean(0)) * [1, 0, 1])
    G = np.stack([q + d * a + Y * b for a, b in ((.004, -.006), (.002, .008), (-.001, .022), (-.003, .030), (-.006, .031), (-.006, .018), (-.004, .004))], 1)
    a = np.linspace(0, 2 * np.pi, len(q), endpoint=False)
    G[..., 1] -= (np.exp(-((a - np.pi) / .35) ** 2) * .016)[:, None] * np.linspace(0, 1, 7)[None]
    g.extra.grid("gan_m", G, closed_u=True, flip=True)
    f = g.p[e["co"]]
    zip_(g, P, g.p[e["gau"]][:, 1].min() + .012, f[f[:, 2].argmax()][1] + .010)
    for s in (1, -1):  # túi xéo
        y = Key(P).waist - .01
        p, no = front_line(g, P, y - .055, y + .055, 14, s * .105, .0025)
        p[:, 0] += s * np.linspace(.018, -.018, 14)
        g.extra.ribbon("gan_m", p, no, .016, .0022, closed=False, col="d0d0d0")
    lift_neck(P, g, h)
    finish(g, h, o, "ao", mats=g.mats)
    hide_pit(P, o)

@wear("ao", "ao_gio", "Áo gió thể thao", "1f5f9e", hoa=1, day=.6)
def _(P, o):
    g, h, e = sweat(P, "ao_gio", .013, "du_m", rib=2, uon=.3, rong=.07)
    q = smooth_loop(neck_ring(g, P, e["co"]), 3)
    d = unit((q - q.mean(0)) * [1, 0, 1])
    G = np.stack([q + d * a_ + Y * b for a_, b in ((.004, -.006), (.004, .012), (.003, .030), (.002, .046), (-.002, .048), (-.004, .030), (-.003, .006))], 1)
    g.extra.grid("du_m", G, closed_u=True, flip=True)
    f = g.p[e["co"]]
    zip_(g, P, g.p[e["gau"]][:, 1].min() + .012, f[f[:, 2].argmax()][1] + .040, col="e8e8e8")
    for s in (1, -1):  # sọc tay phản quang
        a, b, c = (P.j[x + ("_l" if s > 0 else "_r")] for x in ("upperarm", "lowerarm", "hand"))
        t = np.linspace(0, 1, 30)[:, None]
        path = np.where(t < .5, a + (b - a) * t * 2, b + (c - b) * (t - .5) * 1.8)
        out = unit(np.array([s * .5, .8, 0.]))
        tr = cKDTree(g.p); nn = g.nrm()
        for w, cc in ((.026, "f2f2f2"),):
            pp = path + out * .05
            di, ii = tr.query(pp, k=6)
            pq = g.p[ii].mean(1) + unit(nn[ii].mean(1)) * .0026
            for _ in range(3):
                pq[1:-1] = pq[1:-1] * .5 + (pq[:-2] + pq[2:]) * .25
            g.extra.ribbon("du", pq, unit(nn[ii].mean(1)), w, .0008, closed=False, col=cc)
    lift_neck(P, g, h)
    finish(g, h, o, "ao", mats=g.mats)
    hide_pit(P, o)

@wear("ao", "ao_khoac", "Áo khoác kaki", "5c5f4c", day=.7)
def _(P, o):
    c = "male_casualsuit05"
    g = Garment(P, S_(c), [0, 1, 2])
    lab = np.asarray(g.A @ np.eye(3)[np.clip(g.c.i[:, 0] * 0 + g.lab, 0, 2)])
    inner = lab[:, 1] < .5
    g.clear(np.where(inner, .004, np.maximum(level(P, g.p, 0) + .004, .010)))
    g.subdiv(); h = copy(g).subdiv()
    lab = np.asarray(g.A @ np.eye(3)[np.clip(g.lab, 0, 2)])[:, 1]
    g.mats = ["vai_m" if lab[q].mean() > .5 else "thun" for q in g.f]
    finish(g, h, o, "ao", mats=g.mats, src=dict(n=T_(c, "normal"), mau=T_(c, "diffuse")), ref=(74, 78, 66), fold=.5,
           rgb=lambda b, on, p: np.where((b[..., 0] > b[..., 1] * 1.12)[..., None] | (b.max(-1) > 130)[..., None], np.array([150, 158, 134.]), b))

@wear("ao", "vest", "Áo vest", "2a2d36", day=.7)
def _(P, o):
    c = "male_elegantsuit01"
    g = Garment(P, S_(c), [1])
    im = np.asarray(Image.open(T_(c, "diffuse")).convert("RGB"), np.float32)
    H, W_ = im.shape[:2]
    lum = []
    for q in g.ft:
        u = g.vt[q].mean(0)
        lum.append(im[int((1 - u[1]) * (H - 1)) % H, int(u[0] * (W_ - 1)) % W_])
    lum = np.array(lum)
    g.mats = ["vai" if (l.max() > 78 or l[2] > l[0] * 1.25) else "du_m" for l in lum]
    h = copy(g); g.clear(.003); h.p = g.p.copy()
    finish(g, h, o, "ao", mats=g.mats, src=dict(mau=T_(c, "diffuse")), ref=(44, 44, 44), fold=.6, seam=0)

@wear("ao", "ao_the_thao", "Áo thể thao", "b3261e", hoa=1, hoa_san="soc")
def _(P, o):
    g, h = two(tee(P), "ao_the_thao", ao=True, lo=.007, rong=.06, khung=28, uon=.05)
    e = find(g, P)
    g.mats = ["luoi_m"] * len(g.f)
    q = smooth_loop(neck_ring(g, P, e["co"]), 3)
    g.extra.tube("gan_m", q, .0042, 8, closed=True, sq=1.6, col="ffffff")
    finish(g, h, o, "ao", mats=g.mats)

@wear("ao", "croptop", "Áo croptop", "e7c9cf", sex="nu", hoa=1)
def _(P, o):
    g = Garment(P, S_("female_sportsuit01"), [0]); g.clear(.005)
    g, h = two(g, "croptop", ao=True, lo=.005, rong=.03, khung=24)
    e = find(g, P); g.mats = ["thun_m"] * len(g.f); ribs(g, [e["co"]], [1])
    finish(g, h, o, "ao", mats=g.mats)

@wear("ao", "hai_day", "Áo hai dây", "2a2a2e", sex="nu", hoa=1, ho=1)
def _(P, o):
    g = Garment(P, W + "/p/legacy-undergarments_pack_CC0/camisole_top/camisole_top.mhclo"); g.clear(np.where(g.p[:, 1] < Key(P).waist + .04, .010, .0035))
    h = copy(g).subdiv()
    finish(g, h, o, "ao", mats=["lua_m"] * len(g.f))

@wear("ao", "ao_kieu", "Áo kiểu bèo vai", "f0e4d4", sex="nu", hoa=1, hoa_san="hoa")
def _(P, o):
    k = Key(P)
    g = tee(P)
    t = arm_t(P, g.p)
    g.inflate(np.clip(t, 0, .8) * .028)
    g.clear(level(P, g.p, 0) + np.interp(g.p[:, 1], [k.hip, k.waist + .05], [.018, 0]))
    g, h = two(g, "ao_kieu", ao=True, lo=.006, rong=.09, khung=30, uon=.08)
    e = find(g, P); g.mats = ["lua_m"] * len(g.f)
    q = smooth_loop(neck_ring(g, P, e["co"], 180), 6)
    d = unit((q - q.mean(0)) * [1, 0, 1]); a = np.linspace(0, 2 * np.pi, 180, endpoint=False)
    V = np.linspace(0, 1, 6)
    G = q[:, None] + d[:, None] * (.004 + .045 * V)[None, :, None] - Y * (.034 * V ** 1.2)[None, :, None] + (Y * .010 * (np.sin(a * 24))[:, None, None] + d[:, None] * (.006 * np.cos(a * 24))[:, None, None]) * V[None, :, None]
    F = G.reshape(-1, 3); dd, nn = g.dist(F); G = (F + nn * np.maximum(np.tile(np.linspace(.006, .013, 6), 180) - dd, 0)[:, None]).reshape(G.shape)
    g.extra.grid("lua_m", G, closed_u=True, flip=True)
    finish(g, h, o, "ao", mats=g.mats)

# ===================== QUẦN, VÁY =====================
def pants(P, src=None):
    n = src or ("male_casualsuit02" if P.sex == "nam" else "female_casualsuit01")
    c = {"male_casualsuit02": 0, "female_casualsuit01": 1, "female_sportsuit01": 1, "male_elegantsuit01": 0, "female_casualsuit02": 0, "female_elegantsuit01": 0}[n]
    return Garment(P, S_(n), [c]), n

def waist_fit(g, P, hi=.0085):  # phần dưới vạt áo phải gọn
    k = Key(P)
    d, n = g.dist()
    w = np.clip((g.p[:, 1] - (k.hip + .02)) / .05, 0, 1)
    g.p = g.p - n * (np.maximum(d - hi, 0) * w)[:, None] + n * (np.maximum(.0035 - d, 0))[:, None]
    return g

def cut_y(g, y, it=4):
    ok = g.p[:, 1] > y
    sel = [i for i, q in enumerate(g.f) if ok[q].all()]
    g.f = [g.f[i] for i in sel]; g.ft = [g.ft[i] for i in sel]; g.compact()
    g.relax(it, .5, w=g.rim() * (g.p[:, 1] < y + .08))
    r = g.rim() & (g.p[:, 1] < y + .06)
    for s in (1, -1):
        m = r & (g.p[:, 0] * s > 0)
        if m.any():
            g.p[m, 1] = g.p[m, 1] * .2 + g.p[m, 1].mean() * .8
    return g

def fly(g, P, y1, mat, col="d8b27a"):  # khuy, dây kéo, con đỉa
    p, no = front_line(g, P, y1 - .012, y1 - .011, 2, 0, .0024)
    g.extra.lathe("kim", [(.0085, -.001), (.0088, .0008), (.0070, .0018), (.0035, .0012), (0, .0012)], p[0], no[0], 16, col=col)

JEAN = lambda n: dict(n=T_(n, "normal"), mau=T_(n, "diffuse"), n_manh=.8)

@wear("quan", "jean", "Quần jean", "3f5573")
def _(P, o):
    g, n = pants(P); waist_fit(g.clear(.004), P)
    g.subdiv(); waist_fit(g, P); h = copy(g).subdiv()
    top = g.p[:, 1].max()
    fly(g, P, top - .008, "denim_m")
    finish(g, h, o, "quan", mats=["denim_m"] * len(g.f), src=JEAN(n), fold=.4, seam=0)

@wear("quan", "jean_ong_rong", "Quần jean ống rộng", "2b3340")
def _(P, o):
    g, n = pants(P)
    k = Key(P)
    w = np.interp(g.p[:, 1], [k.ank, k.knee, k.crotch, k.crotch + .06], [.030, .024, .012, .0])
    g.inflate(w); waist_fit(g.clear(.005), P)
    pin = lambda q: (q.p[:, 1] > Key(P).hip + .05) * 1.
    g, h = two(g, "jean_ong_rong", lo=.005, rong=.03, khung=26, uon=1.2, nang=.4, pin=pin)
    waist_fit(g, P); fly(g, P, g.p[:, 1].max() - .008, "denim_m")
    finish(g, h, o, "quan", mats=["denim_m"] * len(g.f), src=dict(mau=T_(n, "diffuse")), seam=.020)

@wear("quan", "quan_tay", "Quần tây", "23252b")
def _(P, o):
    g, n = pants(P, "male_elegantsuit01"); waist_fit(g.clear(.005), P)
    g, h = two(g, "quan_tay", lo=.005, rong=.015, khung=22, uon=.6, pin=lambda q: (q.p[:, 1] > Key(P).hip + .05) * 1.)
    waist_fit(g, P)
    finish(g, h, o, "quan", mats=["du_m"] * len(g.f), seam=.028)

@wear("quan", "kaki", "Quần kaki", "a88f68")
def _(P, o):
    g, n = pants(P); waist_fit(g.clear(.005), P)
    g, h = two(g, "kaki", lo=.005, rong=.02, khung=22, uon=.9, pin=lambda q: (q.p[:, 1] > Key(P).hip + .05) * 1.)
    waist_fit(g, P); fly(g, P, g.p[:, 1].max() - .008, "vai_m", "cfc6b4")
    finish(g, h, o, "quan", mats=["vai_m"] * len(g.f), src=dict(n=T_(n, "normal"), n_manh=.55), seam=.022)

@wear("quan", "jogger", "Quần jogger", "3c3f45", hoa=1)
def _(P, o):
    g, n = pants(P); k = Key(P)
    cut_y(g, k.ank + .030)
    g.inflate(np.interp(g.p[:, 1], [k.ank, k.ank + .1, k.knee, k.crotch, k.crotch + .06], [.006, .016, .014, .010, 0])); waist_fit(g.clear(.006), P)
    g, h = two(g, "jogger", lo=.006, rong=.05, khung=26, uon=.5, pin=lambda q: (q.p[:, 1] > Key(P).hip + .05) * 1.)
    lps = [l for l in g.loops() if g.p[l][:, 1].mean() < k.knee]
    for l in lps:
        tighten(g, l, 3, .8, .005)
    for l in [l for l in h.loops() if h.p[l][:, 1].mean() < k.knee]:
        tighten(h, l, 6, .8, .005)
    waist_fit(g, P); g.mats = ["ni_m"] * len(g.f)
    ribs(g, lps + [l for l in g.loops() if g.p[l][:, 1].mean() > k.hip], [3, 3, 2])
    for s in (1, -1):
        p, no = front_line(g, P, g.p[:, 1].max() - .13, g.p[:, 1].max() - .022, 14, s * .012, .0032)
        p[:, 0] += s * .008 * np.linspace(1, 0, 14); g.extra.tube("vai", p, .0020, 6, col="ececea")
    finish(g, h, o, "quan", mats=g.mats)

@wear("quan", "quan_the_thao", "Quần thể thao sọc", "17181c")
def _(P, o):
    g, n = pants(P); k = Key(P)
    g.inflate(np.interp(g.p[:, 1], [k.ank, k.knee, k.crotch, k.crotch + .06], [.010, .010, .007, 0])); waist_fit(g.clear(.006), P)
    g, h = two(g, "quan_the_thao", lo=.006, rong=.05, khung=26, uon=.2, pin=lambda q: (q.p[:, 1] > Key(P).hip + .05) * 1.)
    waist_fit(g, P)
    nn = g.nrm(); t = cKDTree(g.p)
    for s in (1, -1):
        leg = g.p[g.p[:, 0] * s > .02]
        ys = np.linspace(k.ank - .01, g.p[:, 1].max() - .02, 60); pts = []
        for y in ys:
            m = leg[np.abs(leg[:, 1] - y) < .018]
            c = m.mean(0); m = m[np.abs(m[:, 2] - c[2]) < .025]
            pts.append([m[(m[:, 0] * s).argmax()][0], y, c[2]])
        pts = np.array(pts)
        for _ in range(3):
            pts[1:-1] = pts[1:-1] * .5 + (pts[:-2] + pts[2:]) * .25
        for dz in (-.012, 0, .012):
            d, i = t.query(pts + Z * dz, k=5); n1 = unit(nn[i].mean(1))
            q = pts + Z * dz; q = q + n1 * ((((g.p[i] - q[:, None]) * n1[:, None]).sum(-1)).mean(1) + .0022)[:, None]
            g.extra.ribbon("du", q, n1, .0075, .0006, closed=False, col="f3f3f3")
    finish(g, h, o, "quan", mats=["du_m"] * len(g.f))

@wear("quan", "short_jean", "Quần short jean", "5f7ea3")
def _(P, o):
    k = Key(P)
    if P.sex == "nu":
        g, n = pants(P, "female_casualsuit02"); waist_fit(g.clear(.004), P)
    else:
        g, n = pants(P); cut_y(g, k.knee + .055); g.inflate(np.interp(g.p[:, 1], [k.knee, k.crotch, k.crotch + .05], [.012, .006, 0])); waist_fit(g.clear(.005), P)
    g.subdiv(); waist_fit(g, P); h = copy(g).subdiv()
    fly(g, P, g.p[:, 1].max() - .008, "denim_m")
    finish(g, h, o, "quan", mats=["denim_m"] * len(g.f), src=JEAN(n), fold=.4, seam=.02 if P.sex == "nam" else 0)

def shorts(P, name, y, inf, mat, seam=.022, **kw):
    k = Key(P)
    g, n = pants(P); cut_y(g, k.crotch + (k.knee - k.crotch) * y)
    g.inflate(np.interp(g.p[:, 1], [k.knee, k.crotch, k.crotch + .06], [inf * 1.6, inf * .8, 0])); waist_fit(g.clear(.006), P)
    g, h = two(g, name, lo=.006, khung=24, pin=lambda q: (q.p[:, 1] > Key(P).hip + .05) * 1., **kw)
    waist_fit(g, P)
    return g, h

@wear("quan", "short_the_thao", "Quần short thể thao", "1d2b52", hoa=1)
def _(P, o):
    g, h = shorts(P, "short_the_thao", .62 if P.sex == "nam" else .42, .022, "du_m", rong=.06, uon=.15)
    g.mats = ["du_m"] * len(g.f); k = Key(P)
    ribs(g, [l for l in g.loops() if g.p[l][:, 1].mean() > k.hip], [2])
    for s in (1, -1):
        p, no = front_line(g, P, g.p[:, 1].max() - .11, g.p[:, 1].max() - .022, 14, s * .010, .0032)
        p[:, 0] += s * .008 * np.linspace(1, 0, 14); g.extra.tube("vai", p, .0018, 6, col="f0f0f0")
    finish(g, h, o, "quan", mats=g.mats)

@wear("quan", "short_kaki", "Quần short kaki", "8c7a5a", hoa=1)
def _(P, o):
    g, h = shorts(P, "short_kaki", .82 if P.sex == "nam" else .5, .012, "vai_m", rong=.025, uon=1.0)
    fly(g, P, g.p[:, 1].max() - .008, "vai_m", "cfc6b4")
    finish(g, h, o, "quan", mats=["vai_m"] * len(g.f), seam=.024)

@wear("quan", "legging", "Quần legging", "1a1b1e", sex="nu", hoa=1)
def _(P, o):
    g, n = pants(P, "female_sportsuit01"); g.clear(.0028, hi=.0050); g.subdiv(); g.clear(.0028, hi=.0050); h = copy(g).subdiv()
    finish(g, h, o, "quan", mats=["thun_m"] * len(g.f), seam=.03)

def skirt_w(g, w):  # váy: theo đùi gần nhất, trộn mềm giữa hai chân
    L = g.lap()
    B = BONES.index
    leg = [B(x) for x in ("calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r")]
    w = w.copy()
    for a, b in (("calf_l", "thigh_l"), ("foot_l", "thigh_l"), ("ball_l", "thigh_l"), ("calf_r", "thigh_r"), ("foot_r", "thigh_r"), ("ball_r", "thigh_r")):
        w[:, B(b)] += w[:, B(a)] * .75; w[:, B("pelvis")] += w[:, B(a)] * .25; w[:, B(a)] = 0
    x = np.clip(g.p[:, 0] / .10, -1, 1)
    t = w[:, B("thigh_l")] + w[:, B("thigh_r")]
    k = .5 + .5 * np.sin(x * np.pi / 2)
    w[:, B("thigh_l")], w[:, B("thigh_r")] = t * k, t * (1 - k)
    for _ in range(12):
        w = w * .4 + (L @ w) * .6
    return w

def skirt(P, src, comps, y_top, name, mat, o, sim=None, src_tex=None, inf=0, y_bot=None, **kw):
    g = Garment(P, src, comps)
    if y_top is not None:
        ok = g.p[:, 1] < y_top
        sel = [i for i, q in enumerate(g.f) if ok[q].all()]
        g.f = [g.f[i] for i in sel]; g.ft = [g.ft[i] for i in sel]; g.compact(); g.relax(4, .5, w=g.rim() * (g.p[:, 1] > y_top - .04))
        r = g.rim() & (g.p[:, 1] > y_top - .03); g.p[r, 1] = y_top - .012
    waist_fit(g.clear(.0045), P)
    h = copy(g).subdiv()
    return g, h

@wear("quan", "vay_but_chi", "Chân váy bút chì", "2c2d33", sex="nu", hoa=1)
def _(P, o):
    g, n = pants(P, "female_elegantsuit01"); waist_fit(g.clear(.005), P); g.subdiv(); waist_fit(g, P); h = copy(g).subdiv()
    finish(g, h, o, "quan", mats=["vai_m"] * len(g.f), extra_w=skirt_w, seam=.02, hide_edge=.03)

def flare(P, y1, n_fold, out, amp, name, mat, sex_tex=None):
    """Chân váy dựng tay: cạp ôm eo, xòe dần, có nếp lượn; lấy lưới váy bút chì làm phom."""
    k = Key(P)
    g, _ = pants(P, "female_elegantsuit01")
    g.subdiv().subdiv()
    waist_fit(g.clear(.005), P)
    y0, yb = g.p[:, 1].max(), g.p[:, 1].min()
    t = np.clip((y0 - .035 - g.p[:, 1]) / (y0 - .035 - yb), 0, 1)
    c = np.array([0, 0, g.p[:, 2].mean()])
    a = np.arctan2(g.p[:, 0], g.p[:, 2] - c[2])
    d = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
    fold = np.cos(a * n_fold)
    g.p = g.p + d * (out * t ** .85 + amp * fold * np.clip(t * 1.6, 0, 1))[:, None]
    g.p[:, 1] = np.where(t > 0, y0 - .035 - t * (y0 - .035 - y1), g.p[:, 1])
    waist_fit(g.clear(np.interp(t, [0, .2], [.004, .012])), P)
    h = copy(g).subdiv()
    return g, h

@wear("quan", "vay_xoe", "Chân váy xòe", "a8324a", sex="nu", hoa=1, hoa_san="cham", vay=1)
def _(P, o):
    k = Key(P)
    g, h = flare(P, k.knee + .10, 15, .115, .013, "vay_xoe", "lua_m")
    finish(g, h, o, "quan", mats=["lua_m"] * len(g.f), extra_w=skirt_w, seam=.015, hide_edge=.04)

@wear("quan", "vay_xep", "Chân váy xếp ly", "2d3344", sex="nu", hoa=1, hoa_san="caro", vay=1)
def _(P, o):
    k = Key(P)
    g, h = flare(P, k.knee + .16, 30, .080, .0065, "vay_xep", "vai_m")
    finish(g, h, o, "quan", mats=["vai_m"] * len(g.f), extra_w=skirt_w, seam=.012, hide_edge=.04)

@wear("quan", "vay_dai", "Chân váy dài", "6b7a5a", sex="nu", hoa=1, vay=1)
def _(P, o):
    k = Key(P)
    g, h = flare(P, k.ank + .10, 13, .095, .012, "vay_dai", "lua_m")
    finish(g, h, o, "quan", mats=["lua_m"] * len(g.f), extra_w=skirt_w, seam=.02, hide_edge=.04)

# ===================== ĐẦM, BỘ LIỀN =====================
def dress(i, ten, mau, src, tex=None, mat="lua_m", real=True, **kw):
    @wear("dam", i, ten, mau, sex="nu", vay=1, **kw)
    def f(P, o):
        g = Garment(P, DR + src)
        k = Key(P)
        for lp in g.loops():  # viền cổ, nách, gấu của mẫu gốc hơi răng cưa
            for _ in range(6):
                g.p[lp] = g.p[lp] * .5 + (np.roll(g.p[lp], 1, 0) + np.roll(g.p[lp], -1, 0)) * .25
        g.clear(np.interp(g.p[:, 1], [k.knee, k.crotch, k.waist], [.012, .010, .0045]))
        h = copy(g).subdiv() if len(g.f) < 6000 else copy(g)
        s = dict(mau=os.path.dirname(DR + src) + "/" + tex) if tex else None
        finish(g, h, o, "dam", mats=[mat] * len(g.f), src=s, extra_w=skirt_w, seam=.014, hem=(.0025, .006), hide_edge=.035)

dress("dam_suong", "Đầm suông", "3a3d46", "shift_dress/dress_shift.mhclo", hoa=1)
dress("dam_co_yem", "Đầm cổ yếm", "7a1f33", "midi_halter_dress/dress_midi_halter.mhclo", hoa=1)
dress("dam_xoe", "Đầm hai dây xòe", "6a5a9a", "camisole_dress_with_full_skirt/dress_camisole_full_skirt.mhclo", hoa=1, hoa_san="hoa")
dress("dam_tang", "Đầm maxi tầng", "dfe3cf", "dress_with_tiered_skirt/dresstierskirt.mhclo", hoa=1, hoa_san="hoa")
dress("dam_cup", "Đầm cúp ngực", "c9606a", "bodice_dress_with_lace_ruffle_skirt/dress_bodice_ruffle_skirt.mhclo", hoa=1)
dress("dam_om", "Đầm ôm dài tay", "4a3a2c", "cut_outs_dress/dress_cut_outs.mhclo", mat="thun_m", hoa=1)
dress("dam_da_hoi", "Đầm dạ hội", "5a0f1c", "halter_dress_with_fluted_skirt/dress_long_fluted_skirt.mhclo", hoa=0)

@wear("dam", "ao_dai", "Áo dài", "e9eef2", sex="nu", hoa=1, vay=1)
def _(P, o):
    k = Key(P)
    # thân áo ôm, tay dài
    g = Garment(P, S_("male_casualsuit02"), [1])
    t = arm_t(P, g.p)
    g.clear(.0035, hi=np.interp(t, [-1, .2, 1.4, 2], [.007, .009, .011, .008]))
    g.subdiv(); g.clear(.0035, hi=np.interp(arm_t(P, g.p), [-1, .2, 1.4, 2], [.007, .009, .011, .008]))
    for lp in g.loops():  # cửa tay loe ra vì chạm gốc bàn tay: thu về cỡ cổ tay
        t = arm_t(P, g.p[lp])
        if t.mean() < 1.4:
            continue
        s = "l" if (g.p[lp][:, 0].mean() > 0) == (P.j["hand_l"][0] > 0) else "r"
        a, b = P.j["lowerarm_" + s], P.j["hand_" + s]; ax = unit(b - a)
        near = (np.sign(g.p[:, 0]) == np.sign(b[0])) & (arm_t(P, g.p) > 1.0)
        along = (g.p - a) @ ax / np.linalg.norm(b - a)
        off = g.p - a - np.outer((g.p - a) @ ax, ax); r = np.linalg.norm(off, axis=1)
        ref = np.median(r[near & (along > .72) & (along < .88)])
        m = near & (along > .85)
        g.p[m] -= off[m] * np.maximum(1 - ref * 1.06 / np.maximum(r[m], 1e-6), 0)[:, None]
    h = copy(g).subdiv()
    # hai tà trước sau, xẻ từ eo
    y0, yb = k.waist + .035, k.ank + .035  # tà xẻ từ eo như áo dài thật
    pts, nn = P.points(90000, None, 5)
    m = (np.abs(pts[:, 0]) < .20) & (pts[:, 1] > k.knee) & (pts[:, 1] < k.waist + .08)
    pts = pts[m]
    for s in (1, -1):
        U, V = 41, 46
        ys = np.linspace(y0, yb, V)
        G = np.zeros((U, V, 3))
        z0 = None
        for j, y in enumerate(ys):
            f = j / (V - 1)
            w = np.interp(f, [0, .12, .45, 1], [.150, .172, .185, .215]) * (1.0 if P.sex == "nu" else 1.1)
            body = pts[np.abs(pts[:, 1] - y) < .012]
            if y > k.hip and len(body) > 40:  # từ eo xuống hông tà ôm theo người
                w = min(w, np.percentile(np.abs(body[:, 0]), 99) * .97 + .003)
            x = np.linspace(-1, 1, U) * w
            q = pts[np.abs(pts[:, 1] - y) < .012] if y > k.knee + .02 else None
            if q is not None and len(q) > 40:
                a = np.linspace(-1, 1, U)
                zz = np.array([(q[np.abs(q[:, 0] - xi) < .02][:, 2] * s).max() if (np.abs(q[:, 0] - xi) < .02).any() else -9 for xi in x])
                b = zz.max()
                zz = np.maximum(zz, b - np.interp(y, [k.hip, k.waist], [.055, .10]) - .05 * np.abs(a) ** 3)
                z = gaussian_filter(zz, np.interp(y, [k.hip, k.waist], [3, 1.2])) + np.interp(y, [k.hip, k.waist], [.010, .009])
                z0 = z if z0 is None else np.maximum(z, z0 * .8 + z * .2)
                z = z0
            else:
                z = z0 = z0 * .97 + z0.mean() * .03
            wave = .010 * f ** 1.2 * np.sin(np.linspace(-1, 1, U) * 7.5 + s) + .006 * f * np.sin(np.linspace(-1, 1, U) * 13)
            G[:, j] = np.stack([x, np.full(U, y), s * (z + wave)], 1)
        for _ in range(3):
            G[:, 1:-1] = G[:, 1:-1] * .5 + (G[:, :-2] + G[:, 2:]) * .25
        g.extra.grid("lua_m", G, flip=(s > 0))
    # cổ đứng
    q = smooth_loop(neck_ring(g, P, find(g, P)["co"]), 3)
    d0 = P.j["head"] - P.j["neck_01"]
    c = q.mean(0)
    L, oo = hull_loop(P.points(90000, None, 6)[0], P.j["neck_01"] + d0 * .30, unit(d0) + Z * .12, .003, len(q), .006, 3)
    L = L[np.argsort(-np.arctan2(L[:, 0], -(L[:, 2] - L[:, 2].mean())))]
    al = np.arctan2(q[:, 0], -(q[:, 2] - c[2])); bl = np.arctan2(L[:, 0], -(L[:, 2] - L[:, 2].mean()))
    od = np.argsort(bl)
    top = np.stack([np.interp(al, bl[od], L[od][:, k_], period=2 * np.pi) for k_ in range(3)], 1)
    top = smooth_loop(top, 4)
    C = np.stack([q * (1 - v) + top * v + unit((q - c) * [1, 0, 1]) * .002 for v in np.linspace(-.04, 1.0, 7)], 1)
    g.extra.grid("lua_m", C, closed_u=True, flip=True)
    g.extra.tube("lua_m", C[:, -1], .0014, 5, closed=True)
    # quần lụa ống rộng
    e, _ = pants(P)
    e.inflate(np.interp(e.p[:, 1], [k.ank, k.knee, k.crotch, k.crotch + .06], [.032, .020, .008, 0]))
    waist_fit(e.clear(.005), P)
    e, eh = two(e, "quan_lua", lo=.005, rong=.04, khung=26, uon=.05, pin=lambda q: (q.p[:, 1] > Key(P).hip + .05) * 1.)
    T, vtx = e.tri(), e.p
    g.extra.add("lua", vtx, T, uv=np.stack([np.arctan2(vtx[:, 0], vtx[:, 2]) * .15, vtx[:, 1]], 1), nrm=e.nrm(), col="f7f5f0")
    P._them = eh
    finish(g, h, o, "dam", mats=["lua_m"] * len(g.f), seam=.012, hem=(.002, .004), hide_edge=.012)
    che_them(P, eh, o)

def che_them(P, hi, o):  # gộp thêm vùng da bị che bởi phần dựng thêm
    f = os.path.join(os.path.dirname(o), "che_" + os.path.basename(o)[:-4] + ".png")
    i_, bp, bn = P._buv
    m = i_ >= 0
    q = bp[m]; d, j = cKDTree(hi.p).query(q, k=4)
    v = hi.p[j].mean(1) - q; n = unit(bn[m]); out = (v * n).sum(1); side = np.linalg.norm(v - n * out[:, None], axis=1)
    u, c = hi.edges(); dr = cKDTree(hi.p[np.unique(u[c == 1])]).query(q)[0]
    cov = (out > -.012) & (side < .012 + .3 * np.abs(out)) & (d[:, 0] < .1) & (dr > .012)
    H = np.zeros(m.shape, np.float32); H[m] = cov
    H = 1 - grow((gaussian_filter(H, 1) > .55).astype(np.float32), m, 4)
    a = np.asarray(Image.open(f), np.float32) / 255
    Image.fromarray((np.minimum(a, H) * 255).astype(np.uint8)).save(f, optimize=True)

@wear("dam", "yem", "Quần yếm và áo phông", "4f6f9a")
def _(P, o):
    c = "male_worksuit01"
    g = Garment(P, S_(c))
    lab = np.asarray(g.A @ np.eye(int(g.lab.max()) + 1)[g.lab]).argmax(1)
    g.clear(np.where(lab == 0, .004, .009))
    big = set(np.flatnonzero(np.bincount(lab) > 200)) - {0}
    g.mats = ["thun" if lab[q[0]] == 0 else "denim_m" if lab[q[0]] in big else "kim" for q in g.f]
    h = copy(g).subdiv()
    finish(g, h, o, "dam", mats=g.mats, src=dict(n=T_(c, "normal"), mau=T_(c, "diffuse")), ref=(110, 155, 215), fold=.4, seam=0)

# ===================== GIÀY =====================
def shoe(i, ten, mau, src, tex, nor=None, mat="da_m", ref=None, socks=True, sex="ca", keepcol=False, **kw):
    @wear("giay", i, ten, mau, sex=sex, **kw)
    def f(P, o):
        g = Garment(P, src)
        d = os.path.dirname(src) + "/"
        lab = np.asarray(g.A @ np.eye(int(g.lab.max()) + 1)[g.lab]).argmax(1)
        sz = np.bincount(lab)
        yy = np.array([g.p[lab == k][:, 1].max() if sz[k] else 0 for k in range(len(sz))])
        sock = {k for k in range(len(sz)) if yy[k] > .17 and socks and sz[k] < 300}
        g.mats = ["gan" if lab[q[0]] in sock else mat for q in g.f]
        h = copy(g).subdiv() if len(g.f) < 3000 else copy(g)
        finish(g, h, o, "giay", mats=g.mats, res=1024, src=dict(mau=d + tex, **({"n": d + nor} if nor else {})), ref=ref, seam=0, hem=(.0025, .012), hide_edge=.004, closed=socks or i.startswith('bot'))

SH = lambda n: f"{SYS}clothes/{n}/{n}.mhclo"
shoe("sneaker", "Sneaker", "34435c", SH("shoes06"), "shoes06_diffuse.png", mat="da_m")
shoe("the_thao", "Giày thể thao", "b9babd", SH("shoes05"), "shoes05_diffuse.png")
shoe("da_nau", "Giày da", "7a4526", SH("shoes01"), "shoes01_diffuse.png", "shoes01_normal.png")
shoe("giay_tay", "Giày tây", "17171a", SH("shoes04"), "shoes04_diffuse.png", "shoes04_normal.png", mat="da_bong_m")
shoe("leo_nui", "Giày leo núi", "5a5c50", SH("shoes02"), "shoes02_diffuse.png")
shoe("luoi", "Giày lười", "4a2c1c", FW + "mens_loafers/shoes_loafers.mhclo", "Loafers.png", "LoafersNORM.png", sex="nam")
shoe("bot_da", "Bốt da cổ ngắn", "3a2618", FW + "ankle_boots_male/boots_ankle_male.mhclo", "BootsAnkleM.png", "BootsAnkle-norm.png", socks=False, sex="nam")
shoe("bot_nu", "Bốt cổ ngắn", "1c1a1b", FW + "ankle_boots_female/boots_ankle.mhclo", "BootsAnkle.png", "BootsAnkle-norm.png", socks=False, sex="nu")
shoe("bup_be", "Giày búp bê", "1f1f22", FW + "ballet_flats/flats_ballet.mhclo", "BalletFlats.png", "BalletFlatsPlainNorm.png", socks=False, sex="nu", mat="da_bong_m")
shoe("bup_be_no", "Giày búp bê nơ", "b03a5e", FW + "ballet_flats_with_bows/flats_ballet_bow.mhclo", "BalletFlatsBowUV.png", "BalletFlatsBowNORM.png", socks=False, sex="nu")
shoe("mary_jane", "Giày quai cài", "241c1e", FW + "mj_cloth_shoes/mj_shoes.mhclo", "MJ-shoes3.png", "MJ-shoes3-NORM.png", socks=False, sex="nu", mat="da_bong_m")

def soles(P, S, mat, thick, grow_, col, heel=0):
    """Đế dép theo đúng hình bàn chân. Trả về hàm lấy đường viền từng chân."""
    foot = P.fw_foot
    out = {}
    from scipy.spatial import ConvexHull
    for s in (1, -1):
        q = foot[(foot[:, 0] * s > 0) & (foot[:, 1] < .035)][:, [0, 2]]
        h = q[ConvexHull(q).vertices]
        h = resample(np.concatenate([h, np.zeros((len(h), 1))], 1), 64)[:, :2]
        for _ in range(3):
            h = h * .5 + (np.roll(h, 1, 0) + np.roll(h, -1, 0)) * .25
        c = h.mean(0)
        d = np.roll(h, -1, 0) - np.roll(h, 1, 0); n = unit(np.stack([d[:, 1], -d[:, 0]], 1))
        if ((h - c) * n).sum() < 0:
            n = -n
        h = h + n * grow_
        def ring(k, y):
            return np.stack([c[0] + (h[:, 0] - c[0]) * k, np.full(64, y), c[1] + (h[:, 1] - c[1]) * k], 1)
        G = np.stack([ring(0, -thick), ring(.94, -thick), ring(.985, -thick + .003), ring(1, -thick * .5), ring(.985, -.0015), ring(.94, .0005), ring(.8, -.0002), ring(0, -.0002)], 1)
        fl = np.cross(G[1, 3] - G[0, 3], G[0, 4] - G[0, 3]) @ np.array([n[0, 0], 0, n[0, 1]]) < 0
        S.grid(mat, G, closed_u=True, flip=not fl, col=col)
        for r in (-.3, -.7):
            S.tube(mat, ring(1.003, thick * r), .0006, 4, closed=True, col="9a9a9a")
        out[s] = (h, c)
    return out

def strap(P, S, mat, s, z, w, col="ffffff", x0=-1, x1=1, lift=.0035, th=.0035, y0=-.004):
    foot = P.fw_foot; nf = P.fw_footn
    m = (foot[:, 0] * s > 0) & (np.abs(foot[:, 2] - z) < .008)
    q, n = foot[m], nf[m]
    top = q[:, 1] > .004
    q, n = q[top], n[top]
    c = np.array([np.median(q[:, 0]), .0])
    a = np.arctan2(q[:, 1] - c[1], (q[:, 0] - c[0]) * s)
    A = np.linspace(.02, np.pi - .02, 21)
    r = np.array([np.hypot(q[:, 0] - c[0], q[:, 1] - c[1])[np.abs(a - t) < .16].max() if (np.abs(a - t) < .16).any() else np.nan for t in A])
    ok = ~np.isnan(r); r = gaussian_filter(np.interp(A, A[ok], r[ok]), 1.2) + lift
    p = np.stack([c[0] + s * np.cos(A) * r, np.sin(A) * r + 0, np.full(21, z)], 1)
    p[0, 1] = p[-1, 1] = y0
    o = unit(np.stack([s * np.cos(A), np.sin(A) + .1, 0 * A], 1))
    S.ribbon(mat, p, o, w, th, closed=False, col=col)
    return p

def foot_pts(P):
    f = [BONES.index(x) for x in ("foot_l", "foot_r", "ball_l", "ball_r")]
    m = BW[P.tri][:, :, f].sum(-1).mean(1) > .5
    P.fw_foot, P.fw_footn = P.points(40000, m, 9)

def solid_shoe(i, ten, mau, build, up, sex="ca", **kw):
    @wear("giay", i, ten, mau, sex=sex, nang=up, tran=1, **kw)
    def f(P, o):
        foot_pts(P)
        S = Solid(); build(P, S)
        def wt(p, g):
            w = P.bones(P.link(p, 12, .010, None))
            low = p[:, 1] < .002  # đế: gót theo bàn chân, mũi theo ngón
            t = {s: P.j["ball_" + s][2] for s in "lr"}
            k = np.clip((p[:, 2] - t["l"] + .012) / .024, 0, 1)
            for s, sg in (("l", 1), ("r", -1)):
                m = low & (p[:, 0] * sg > 0)
                w[m] = 0; w[m, BONES.index("ball_" + s)] = k[m]; w[m, BONES.index("foot_" + s)] = 1 - k[m]
            return w
        surf = S.surfaces(wt)
        shapes = {}
        for a, s in enumerate(surf):
            lk = P.link(s["pos"], 16, .02, None)
            for k, d in P.sh.items():
                shapes.setdefault(k, []).append(((d[lk[0]] * lk[1][..., None]).sum(1).astype(np.float32), None))
            s.pop("grp"); s["uv2"] = s["uv"]; s["mat"] += "_r"
        shapes = {k: v for k, v in shapes.items() if max(np.abs(x[0]).max() for x in v) > 1e-3}
        sz = write_glb(o, P.J, [dict(name="giay", surfaces=surf, shapes=shapes)], 2 ** -12)
        print(P.sex, i, sum(len(s["pos"]) for s in surf), "đỉnh", round(sz / 1e6, 2), "MB")

def _slide(P, S):
    soles(P, S, "cao_su_m", .024, .007, "ffffff")
    z = P.j["ball_l"][2]
    for s in (1, -1):
        for dz in np.linspace(-.024, .024, 5):
            strap(P, S, "cao_su_m", s, z + dz - .004, .0145, lift=.004, th=.0045)
solid_shoe("dep_le", "Dép lê", "1b1c1f", _slide, .024)

def _tong(P, S):
    soles(P, S, "cao_su_m", .018, .005, "ffffff")
    f = P.fw_foot
    for s in (1, -1):
        b = P.j["ball_" + ("l" if s > 0 else "r")]
        q = f[(f[:, 0] * s > 0)]
        toe = np.array([b[0] - s * .017, .004, b[2] + .036])
        for e in (1, -1):
            end = np.array([b[0] + e * s * (.040 if e > 0 else .036), -.002, b[2] - .058])
            t = np.linspace(0, 1, 22)[:, None]
            p = toe * (1 - t) + end * t
            d, i = cKDTree(q[:, [0, 2]]).query(p[:, [0, 2]], k=6)
            y = q[i][..., 1].max(1)
            p[:, 1] = gaussian_filter(np.maximum(y + .004, .004), 1.6)
            p[0, 1] = .022; p[-1, 1] = -.004
            S.tube("cao_su", p, np.interp(t[:, 0], [0, .5, 1], [.0032, .0048, .0055]), 8, sq=.6, col="2b2c30")
        S.tube("cao_su", [toe + Y * .020, toe - Y * .006], .0030, 8, col="2b2c30")
solid_shoe("dep_tong", "Dép tông", "2d5f8a", _tong, .018)

def _sandal(P, S):
    soles(P, S, "cao_su", .026, .006, "3b2d22")
    z, h = P.j["ball_l"][2], P.j["foot_l"][2]
    f = P.fw_foot
    for s in (1, -1):
        strap(P, S, "da_m", s, z + .012, .020)
        strap(P, S, "da_m", s, z - .040, .018)
        # quai cổ chân
        a = P.j["foot_" + ("l" if s > 0 else "r")]
        L, o = hull_loop(f[f[:, 0] * s > 0], a + Y * .004, Y + Z * .25, .003, 48, .006, 2) if len(f) else None
        S.ribbon("da_m", L, o, .013, .0028)
        S.box("kim", L[(L[:, 0] * s).argmax()] + X * s * .003, (.003, .015, .013), np.eye(3), .3, col="c9b27a")
solid_shoe("sandal", "Sandal", "7a5230", _sandal, .026)

# ===================== HOA VĂN =====================
def patterns():
    """Ảnh hoa văn lặp: r = phần màu phụ (0..1). Một ô: 20 cm (kẻ: 10 cm)."""
    d = GODOT + "/characters/fabrics/"
    N = 512
    y, x = np.mgrid[0:N, 0:N] / N
    s = lambda e: np.clip(e, 0, 1)
    out = {}
    out["soc_ngang"] = ((y * 4) % 1 < .42) * 1.
    out["soc"] = ((x * 8) % 1 < .16) * 1.
    c = ((x * 3) % 1 < .5) * .5 + ((y * 3) % 1 < .5) * .5
    out["caro"] = c * .8 + (np.abs((x * 3) % 1 - .75) < .02) * .4 + (np.abs((y * 3) % 1 - .75) < .02) * .4
    a, b = (x * 8) % 1 - .5, (y * 8) % 1 - .5
    off = (np.floor(y * 8) % 2) * .5
    a = (x * 8 + off) % 1 - .5
    out["cham"] = s((.20 - np.hypot(a, b)) * 60)
    rng = np.random.default_rng(8)
    n = lambda k, q: gaussian_filter(np.random.default_rng(q).standard_normal((N, N)), k, mode="wrap")
    q = n(22, 1); out["ran_ri"] = (q > np.percentile(q, 62)) * .55 + ((lambda r: r > np.percentile(r, 72))(n(16, 2))) * .45
    def flower(img, cx, cy, r, m, ph, v):
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                dx, dy = x - cx - ox, y - cy - oy
                rr, t = np.hypot(dx, dy), np.arctan2(dy, dx) + ph
                e = r * (.62 + .38 * np.abs(np.cos(m * t / 2)) ** .7)
                k = s((e - rr) * 220)
                core = s((r * .20 - rr) * 260)
                vein = .25 * (np.abs(np.sin(m * t / 2)) < .10) * (rr > r * .2)
                img[:] = np.maximum(img * (1 - k), k * (v - vein) * (1 - core) + core * .35)
        return img
    im = np.zeros((N, N))
    pts = []
    for _ in range(4000):
        p = rng.random(2); r = rng.choice([.085, .06, .035])
        if all(np.hypot(*(np.abs(p - q[0]) - (np.abs(p - q[0]) > .5))) > r + q[1] + .008 for q in pts):
            pts.append((p, r))
        if len(pts) > 34:
            break
    for p, r in pts:
        if r < .04:
            for ang in (0, 2.1, 4.2):  # lá
                for ox in (-1, 0, 1):
                    for oy in (-1, 0, 1):
                        dx, dy = x - p[0] - ox, y - p[1] - oy
                        u, v = dx * np.cos(ang) + dy * np.sin(ang), -dx * np.sin(ang) + dy * np.cos(ang)
                        im = np.maximum(im, s((1 - ((u - .022) / .022) ** 2 - (v / .008) ** 2) * 4) * .45)
        else:
            flower(im, p[0], p[1], r, 5, rng.random() * 6, 1.0)
    out["hoa"] = im
    im = np.zeros((N, N))
    for cx, cy, r in ((.3, .3, .11), (.78, .76, .11)):  # sen: cánh nhọn xòe
        for ang in np.linspace(-1.25, 1.25, 7):
            u, v = (x - cx) * np.sin(ang) - (y - cy - .04) * np.cos(ang), (x - cx) * np.cos(ang) + (y - cy - .04) * np.sin(ang)
            e = 1 - ((u - r * .55) / (r * .55)) ** 2 - (np.abs(v) / (r * .20)) ** 1.4
            k = s(e * 8); im = np.maximum(im * (1 - k * .5), k * (.65 + .35 * s(1 - e * 1.6)))
        st = s((.0035 - np.abs(x - cx - .02 * np.sin((y - cy) * 18))) * 500) * (y > cy + .04) * (y < cy + .24)
        im = np.maximum(im, st * .7)
    out["sen"] = im
    for k, a in out.items():
        Image.fromarray((gaussian_filter(np.clip(a, 0, 1), .6, mode="wrap") * 255).astype(np.uint8)).save(d + "hv_" + k + ".webp", quality=92)

SLOTS = [("ao", "Áo"), ("quan", "Quần, váy"), ("dam", "Đầm, áo dài, bộ liền"), ("giay", "Giày, dép")]
def catalog_part():
    import catalog, json
    try:
        c0 = json.load(open(GODOT + "/characters/catalog.json"))
        old = {(s, i["id"]): i.get("gau") for s in ("nam", "nu") for a, _ in SLOTS for i in c0.get(f"qa_{a}_{s}", [])}
    except FileNotFoundError:
        old = {}
    catalog.add("nhom_quan_ao", [{"id": a, "ten": b} for a, b in SLOTS])
    catalog.add("hoa_van", [{"id": "", "ten": "Trơn"}] + [{"id": a, "ten": b, "o": c} for a, b, c in (("soc_ngang", "Sọc ngang", .16), ("soc", "Sọc dọc", .16), ("caro", "Ca rô", .15), ("cham", "Chấm bi", .16), ("hoa", "Hoa", .26), ("sen", "Hoa sen", .30), ("ran_ri", "Rằn ri", .40))])
    for sex, d in (("nam", "male"), ("nu", "female")):
        for a, _ in SLOTS:
            L = []
            for i, v in ITEMS.items():
                if v["slot"] != a or v["sex"] not in ("ca", sex):
                    continue
                b = f"clothing/{d}/{i}"
                if not os.path.exists(f"{GODOT}/characters/{b}.glb"):
                    continue
                e = dict(id=i, ten=v["ten"], tep=b + ".glb", mau=v["mau"])
                for k, s in (("nep", "_n"), ("bong", "_ao"), ("anh", "_mau")):
                    if os.path.exists(f"{GODOT}/characters/{b}{s}.webp"):
                        e[k] = b + s + ".webp"
                c = f"clothing/{d}/che_{i}.png"
                if os.path.exists(f"{GODOT}/characters/{c}"):
                    e["che"] = c
                if a in ("giay", "quan"):
                    import struct
                    raw = open(f"{GODOT}/characters/{b}.glb", "rb").read()
                    js = json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])
                    P_ = [js["accessors"][q["attributes"]["POSITION"]] for m in js["meshes"] for q in m["primitives"]]
                    if a == "giay":
                        e["nang"] = round(max(0, -min(q["min"][1] for q in P_)), 4)
                    elif v.get("vay"):
                        e["cap"] = round(max(q["max"][1] for q in P_), 3)  # váy xòe: áo bỏ trong cạp
                if a in ("ao", "quan"):
                    f = f"{W}/info/{sex}_{i}.json"
                    e["gau"] = json.load(open(f)) if os.path.exists(f) else old.get((sex, i))
                    if e["gau"] and e["gau"][1] > 1.2:  # áo mở trước: mép gồm cả vạt, chỉ lấy phần gấu
                        e["gau"][1] = round(e["gau"][0] + .05, 3)
                e["day"] = {"ao": .36, "dam": .22}.get(a, 0)
                for k in ("hoa", "hoa_san", "day", "vay", "ho"):
                    if v.get(k):
                        e[k] = v[k]
                L.append(e)
            catalog.add(f"qa_{a}_{sex}", L)

if __name__ == "__main__":
    if "list" in ARG:
        print("\n".join(f"{i}: {v['slot']} {v['sex']}" for i, v in ITEMS.items())); sys.exit()
    if "catalog" in ARG:
        patterns(); catalog_part(); sys.exit()
    only = ARG["only"].split(",") if "only" in ARG else list(ITEMS)
    part = [int(x) for x in ARG.get("share", "0/1").split("/")]
    for sex in ([ARG["sex"]] if "sex" in ARG else ["nam", "nu"]):
        P = person(sex)
        todo = [i for i in only if ITEMS[i]["sex"] in ("ca", sex)]
        for i in todo[part[0]::part[1]]:
            try:
                ITEMS[i]["fn"](P, f"{GODOT}/characters/clothing/{'male' if sex == 'nam' else 'female'}/{i}.glb")
            except Exception:
                print("LỖI", sex, i, traceback.format_exc()[-700:], flush=True)
