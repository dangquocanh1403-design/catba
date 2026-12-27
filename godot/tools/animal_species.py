# Từng loài: hình khối, xương, động tác, màu lông. Được tools/make-animals.py nạp vào (dùng chung các hàm ở đó).

# ---------- vẽ lông ----------
def strands(p, d, F):
    d = unit(np.asarray(d, float))
    a = (p * d).sum(-1, keepdims=True)
    return noise((p - a * d) * F + a * d * F * 0.1 + 40.0)


def fur(p, F, legs_y):
    """Sợi lông: dọc thân thì nằm ngang, dưới legs_y (chân) thì xuôi xuống. Trả về hệ số sáng quanh 1."""
    d = np.where((p[:, 1] < legs_y)[:, None], V(0, 1, 0.1), V(0, -0.35, 1))
    s = 0.55 * strands(p, d, F * 1.35) + 0.45 * strands(p, d, F * 0.6)
    return (0.87 + 0.24 * s + 0.12 * (fbm(p * F * 0.05) - 0.5))[:, None]


def mix(c, d, m):
    m = np.clip(m, 0, 1)
    m = m[:, None] if np.ndim(m) == 1 else m
    return c * (1 - m) + d * m


def near(p, c, r0, r1):
    q = np.c_[np.abs(p[:, 0]), p[:, 1:]]
    return 1 - sstep(r0, r1, np.linalg.norm(q - V(*c), axis=1))


def eye(p, c, r, iris, slit=0.0, cone=(0.75, 0.42)):
    s = np.sign(p[:, 0])
    q = (p - np.c_[s * c[0], np.full(len(p), c[1]), np.full(len(p), c[2])]) / r
    look = unit(np.stack([s * 0.55, np.full(len(p), 0.08), np.full(len(p), -1.0)], -1))
    side = unit(np.cross(look, V(0, 1, 0)))
    u, v, w = (q * side).sum(1), q[:, 1] - look[:, 1], (q * look).sum(1)
    rr = np.sqrt((u / (1 - slit)) ** 2 + v ** 2)
    c0 = np.tile(rgb("1a1310"), (len(p), 1))
    c0 = mix(c0, rgb(iris) * (0.75 + 0.5 * noise(q * 6 + 9))[:, None], (1 - sstep(cone[0] - 0.05, cone[0] + 0.05, rr)) * (w > 0))
    return mix(c0, rgb("060505"), (1 - sstep(cone[1] - 0.05, cone[1] + 0.05, rr)) * (w > 0))


def on_skin(s, c, r, sink=0.30):
    """Đẩy tâm mắt ra sát mặt da theo hướng da gần nhất, chìm vào sink * r."""
    c = V(*c)
    for _ in range(12):
        c = c - s.grad(c[None], .001)[0] * (float(s.sdf(c[None])[0]) + r * sink)
    return tuple(c)


def tail_lie(rig, pitch, tip, slopes, yaws):
    """Đuôi nằm trên mặt đất khi mông xoay góc pitch: từng đốt có độ dốc slopes, quay ngang yaws (cộng dồn)."""
    n = len(slopes)
    at = [rig.at["duoi%d" % (i + 1)] for i in range(n)] + [V(*tip)]
    out, up, yaw = {}, rx(pitch), 0
    for i in range(n):
        d = at[i + 1] - at[i]
        yaw += yaws[i]
        A = ry(yaw) @ rx(math.atan2(d[1], d[2]) - slopes[i])
        out["duoi%d" % (i + 1)] = up.T @ A
        up = A
    return out


# ---------- dáng đi bốn chân ----------
def quad_gait(rig, n, sec, ph, duty, reach, lift, pitch, sway, more):
    """ph: pha từng chân; reach, lift, pitch: (trước, sau); more(t) -> (dời, xoay thêm)."""
    fr = []
    for t in np.arange(n) / n:
        feet = {}
        for leg, o in ph.items():
            k = 0 if leg[0] == "T" else 1
            z, y, sw = track(t + o, duty, reach[k], lift[k])
            j = rig.at[rig.legs[leg][0][3]]
            u = (z / reach[k] + 1) / 2
            a = lerp(pitch[k][0], -pitch[k][1], u)
            fl = -0.35 * max(0.0, u - 0.8) / 0.2 if sw < 0 else -0.35 - 0.5 * math.sin(math.pi * min(sw * 1.4, 1.0))
            if sw >= 0:
                a -= pitch[k][2] * math.sin(math.pi * sw) ** 1.2
                fl = lerp(fl, 0.15, sw)
            feet[leg] = ((j[0] * (1 - sway), j[1] + y + (0.012 * max(0, u - 0.8) / 0.2 * j[1] / 0.025 if sw < 0 else 0), j[2] + z), a, fl)
        mv, rot = more(t)
        fr.append(rig.frame(mv, rot, feet))
    return fr, sec, 2 * max(reach) / (duty * sec)


WALK = {"SL": 0.0, "TL": 0.75, "SR": 0.5, "TR": 0.25}
GALLOP = {"SL": 0.0, "SR": 0.10, "TL": 0.42, "TR": 0.54}


def tail_rot(n, a, b=None):
    return {"duoi%d" % (i + 1): ry(a(i)) @ rx(b(i) if b else 0.0) for i in range(n)}


# ---------- chó cỏ ----------
def cho():
    rig = Rig({
        "hong": (None, (0, .46, .20)), "lung": ("hong", (0, .47, .03)), "nguc": ("lung", (0, .46, -.13)), "co": ("nguc", (0, .50, -.21)), "dau": ("co", (0, .628, -.312)),
        "duoi1": ("hong", (0, .49, .262)), "duoi2": ("duoi1", (0, .555, .335)), "duoi3": ("duoi2", (0, .645, .355)),
        **{k + s: (pa + (s if pa != "nguc" and pa != "hong" else ""), (x * m, y, z)) for s, m in (("L", 1), ("R", -1)) for k, pa, x, y, z in (
            ("vai", "nguc", .055, .37, -.185), ("khuyu", "vai", .064, .262, -.122), ("cotay", "khuyu", .066, .105, -.150), ("bant", "cotay", .067, .024, -.168),
            ("dui", "hong", .052, .43, .19), ("goi", "dui", .066, .285, .118), ("nhuong", "goi", .068, .142, .252), ("bans", "nhuong", .068, .024, .226))}},
        {a + s: ([x + s for x in ch], b) for s in "LR" for a, ch, b in (("T", ("vai", "khuyu", "cotay", "bant"), 1), ("S", ("dui", "goi", "nhuong", "bans"), -1))})
    s, X = Shape(), (1, 0, 0)
    s.add("nguc", (0, .425, -.155), (0, .435, -.03), .108, .102, .05, [(X, .74)])
    s.add("lung", (0, .438, -.03), (0, .462, .10), .098, .076, .05, [(X, .80)])
    s.add("hong", (0, .466, .10), (0, .462, .215), .076, .078, .05, [(X, .88)])
    s.add("co", (0, .475, -.175), (0, .600, -.295), .088, .062, .05, [(X, .84)])
    s.add("co", (0, .435, -.215), (0, .565, -.315), .050, .038, .04)
    s.add("dau", (0, .645, -.322), (0, .652, -.350), .063, .058, .03, [(X, .95)])  # sọ
    s.add("dau", (0, .634, -.385), (0, .622, -.468), .040, .0245, .028, [(X, .92)])  # mõm
    s.add("dau", (0, .612, -.368), (0, .603, -.448), .030, .016, .016, [(X, .9)])  # hàm dưới
    s.add("dau", (0, .634, -.480), (0, .633, -.488), .0125, .0115, .006, [((0, 1, 0), .85)])  # mũi
    s.add("dauL", (.034, .628, -.352), (.030, .624, -.385), .026, .018, .02)
    s.add("dauL", (.022, .662, -.388), (.026, .655, -.372), .014, .014, .015)  # gờ mày
    ear = [((.35, .1, -1), .50)]
    s.add("dauL", (.040, .688, -.322), (.061, .762, -.336), .031, .006, .016, ear)
    s.add("dauL", (.046, .702, -.349), (.062, .748, -.351), .017, .004, .006, ear, cut=True)
    s.add("duiL", (.050, .425, .195), (.063, .310, .140), .078, .046, .045, [(X, .62)])
    s.add("goiL", (.066, .295, .128), (.068, .165, .240), .043, .0185, .03, [(X, .8)])
    s.add("nhuongL", (.068, .148, .252), (.068, .045, .230), .0185, .0165, .014)
    s.add("bansL", (.068, .024, .226), (.068, .021, .198), .0225, .0205, .012, [((0, 1, 0), .9)])
    s.add("vaiL", (.050, .395, -.170), (.060, .275, -.130), .066, .036, .045, [(X, .60)])
    s.add("khuyuL", (.064, .268, -.124), (.066, .115, -.150), .032, .0185, .02, [(X, .85)])
    s.add("cotayL", (.066, .108, -.150), (.067, .045, -.162), .0190, .0175, .012)
    s.add("bantL", (.067, .024, -.168), (.067, .021, -.196), .0235, .0210, .012, [((0, 1, 0), .9)])
    for b, z in (("bansL", .188), ("bantL", -.206)):  # ngón
        for dx in (-.0135, -.0045, .0045, .0135):
            s.add(b, (.0675 + dx, .017, z + abs(dx) * .5), (.0675 + dx, .013, z - .010 + abs(dx) * .6), .0085, .0070, .003)
    s.add("duoi1", (0, .488, .258), (0, .530, .312), .026, .025, .02)
    s.add("duoi1", (0, .530, .312), (0, .565, .338), .025, .025, .012)
    s.add("duoi2", (0, .565, .338), (0, .612, .356), .025, .025, .012)
    s.add("duoi2", (0, .612, .356), (0, .650, .354), .025, .023, .012)
    s.add("duoi3", (0, .650, .354), (0, .690, .336), .023, .018, .012)
    s.add("duoi3", (0, .690, .336), (0, .716, .306), .018, .007, .010)
    e = on_skin(s, (.0300, .6560, -.3880), .0088)
    s.ball("dau", e, .0088, "mat")

    def coat(p, n, part, c):
        if part == "mat":
            return eye(p, e, .0088, "3f2613"), .9
        ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        head = sstep(-.270, -.315, z) * sstep(.555, .60, y)
        belly = sstep(.2, -.75, n[:, 1]) * (z < .25) * (y > .30)
        under = np.maximum(belly, sstep(.60, .50, y) * sstep(-.2, -.26, z) * sstep(.05, .02, ax) * (y > .33))
        muzz = head * sstep(-.405, -.435, z)
        inner = sstep(.052, .035, ax) * (y < .36)
        socks = sstep(.13, .06, y + .02 * (fbm(p * 30) - .5))
        blotch = fbm(p * V(9, 9, 9) + 3.1 * 5)
        if c == "vang":
            col = np.tile(rgb("a87643"), (len(p), 1))
            col = mix(col, rgb("7d5230"), sstep(.3, 1.0, n[:, 1]) * .6 * (y > .4))
            col = mix(col, rgb("cfb48d"), np.maximum(np.maximum(under * .85, inner * .7), head * sstep(.635, .61, y) * .8))
            col = mix(col, rgb("7b4a2a"), muzz * .45)
        elif c == "den":
            col = np.tile(rgb("2b2724"), (len(p), 1))
            col = mix(col, rgb("d9d2c6"), sstep(.036, .012, ax + .02 * (fbm(p * 40) - .5)) * sstep(.47, .43, y) * sstep(.32, .36, y) * sstep(-.17, -.22, z))
            col = mix(col, rgb("a5703c"), np.maximum(socks * .8, near(p, (.022, .672, -.384), .006, .011)))
        elif c == "ven":  # vện
            st = np.sin(z * 260 + 16 * fbm(p * 10) + 45 * y) + 1.6 * (fbm(p * 45) - .5)
            col = mix(np.tile(rgb("77522f"), (len(p), 1)), rgb("35271e"), sstep(-.8, 1.2, st) * sstep(.08, .16, y) * (.45 + .4 * fbm(p * 14 + 3)))
            col = mix(col, rgb("d8c2a0"), under * .7)
            col = mix(col, rgb("2c211c"), muzz * .8)
        elif c == "khoang":  # trắng khoang vàng
            col = np.tile(rgb("d9d2c6"), (len(p), 1))
            col = mix(col, rgb("946136"), sstep(.50, .53, blotch) * (y > .3))
            col = mix(col, rgb("946136"), head * sstep(.016, .026, ax) * sstep(-.42, -.39, z))
        else:  # kem
            col = np.tile(rgb("c9b18c"), (len(p), 1))
            col = mix(col, rgb("ddd2bd"), np.maximum(under, socks * .6))
        if c in ("vang", "ven"):
            col = mix(col, rgb("e9dcc4"), socks * .55)
        col = col * fur(p, 330, .27)
        inear = sstep(.690, .705, y) * near(p, (.052, .73, -.352), .010, .022) * (n[:, 2] < -.3)
        col = mix(col, rgb("b98a78"), inear * .7)
        ym = .6155 + .10 * np.abs(z + .42) * (z < -.42) * 0 + .06 * (ax > .012) * (ax - .012)
        col = mix(col, rgb("1d1512"), head * (z < -.392) * (1 - sstep(.0012, .0032, np.abs(y - ym))) * .9)
        col = mix(col, rgb("1c1411"), near(p, e, .0086, .0135) * .85)
        nose = near(p, (0, .634, -.487), .0135, .0165)
        col = mix(col, rgb("161314"), nose)
        nail = (y < .014) * ((z < -.212) | ((z > .15) * (z < .181)))
        return mix(col, rgb("2a2320"), nail * .7), nose * .7

    base = lambda t: tail_rot(3, lambda i: .22 * S(t, 2, -.1 * i))
    clips = {}
    clips["di"] = quad_gait(rig, 24, .66, WALK, .62, (.175, .175), (.055, .045), ((.35, .55, .75), (.25, .45, .25)), .12, lambda t: (
        (.006 * S(t), -.006 + .006 * S(t, 2, .1), 0), {"hong": ry(.05 * S(t)) @ rz(.03 * S(t)), "nguc": ry(-.07 * S(t)), "co": rx(-.12 + .035 * S(t, 2, .2)), "dau": rx(.10 - .02 * S(t, 2, .2)), **base(t)}))
    clips["ngui"] = quad_gait(rig, 24, .95, WALK, .66, (.13, .13), (.04, .035), ((.30, .45, .6), (.2, .4, .2)), .12, lambda t: (
        (.005 * S(t), -.03 + .004 * S(t, 2), 0), {"nguc": rx(-.10), "co": rx(-1.22 + .06 * S(t, 2)) @ ry(.16 * S(t)), "dau": rx(.42 + .06 * S(t, 3)), **base(t)}))
    clips["chay"] = quad_gait(rig, 18, .46, GALLOP, .30, (.26, .27), (.10, .09), ((.45, .9, .9), (.4, .8, .3)), .35, lambda t: (
        (0, -.02 + .035 * S(t, 1, .55), 0), {"hong": rx(.12 * S(t, 1, .10)), "lung": rx(-.20 * S(t, 1, .02)), "nguc": rx(-.10 * S(t, 1, .02)), "co": rx(-.30 + .10 * S(t, 1, .1)), "dau": rx(.22),
                                             **tail_rot(3, lambda i: .05 * S(t), lambda i: (.5 if i == 0 else .25) + .1 * S(t, 1, -.1 * i))}))
    rest = {k: (rig.at[ch[0][3]], 0, 0) for k, ch in rig.legs.items()}
    clips["dung"] = (loop(36, lambda t: rig.frame((0, .002 * S(t, 3), 0), {"nguc": rx(.008 * S(t, 3)), "co": ry(.32 * bump(t, .15, .45, .08) - .38 * bump(t, .6, .85, .08)) @ rx(.03 * S(t, 2)),
                                                                          "dau": ry(.18 * bump(t, .15, .45, .08) - .2 * bump(t, .6, .85, .08)), **tail_rot(3, lambda i: .30 * S(t, 9, -.07 * i))}, rest)), 3.6, 0)

    def sit(t):
        ft = {}
        for q, m in (("L", 1), ("R", -1)):
            ft["T" + q] = ((.058 * m, .024, -.150), .18, 0)
            ft["S" + q] = ((.095 * m, .024, .075), 1.30, 0, 0, (.55 * m, .55, -1))
        return rig.frame((0, -.335, .045), {"hong": rx(.86), "lung": rx(.06), "nguc": rx(-.02 + .015 * S(t, 4)), "co": rx(-.50) @ ry(.30 * bump(t, .2, .5, .06)), "dau": rx(-.36 + .02 * S(t, 4)) @ ry(.2 * bump(t, .2, .5, .06) - .35 * bump(t, .65, .85, .06)),
                                            **tail_lie(rig, .86, (0, .716, .306), (-.45, -.05, .10), (.35 * S(t, 6), .2 * S(t, 6, -.1), .3))}, ft)
    clips["ngoi"] = (loop(36, sit), 4.2, 0)

    def lie(t):
        ft = {}
        for q, m in (("L", 1), ("R", -1)):
            ft["T" + q] = ((.062 * m, .022, -.365), 1.35, 0, 0, (.2 * m, -.8, 1))
            ft["S" + q] = ((.130 * m, .022, -.015), 1.35, 0, 0, (1.0 * m, .10, -.45))
        hd = bump(t, .55, .95, .10)  # gục đầu xuống chân rồi ngẩng lên
        return rig.frame((0, -.335, .02), {"hong": rx(.02), "nguc": rx(.10 + .012 * S(t, 4)), "co": rx(-.12 - .95 * hd) @ ry(.25 * S(t)), "dau": rx(.02 + .88 * hd), **tail_lie(rig, .02, (0, .716, .306), (-.95, -.08, .05), (.3, .45, .6))}, ft)
    clips["nam"] = (loop(40, lie), 6.0, 0)
    return dict(rig=rig, shape=s, res=.0045, size=1.0, tau=.011, tris=(5200, 1500, 420), tex=768, coats=("vang", "den", "ven", "khoang", "kem"), paint=coat, clips=clips, height=.75, face=((0, .655, -.40), .12, 1.5))


# ---------- mèo ta ----------
def meo():
    rig = Rig({
        "hong": (None, (0, .232, .125)), "lung": ("hong", (0, .240, .02)), "nguc": ("lung", (0, .232, -.085)), "co": ("nguc", (0, .250, -.130)), "dau": ("co", (0, .292, -.172)),
        "duoi1": ("hong", (0, .245, .165)), "duoi2": ("duoi1", (0, .232, .235)), "duoi3": ("duoi2", (0, .238, .305)), "duoi4": ("duoi3", (0, .268, .365)),
        **{k + s: (pa + (s if pa != "nguc" and pa != "hong" else ""), (x * m, y, z)) for s, m in (("L", 1), ("R", -1)) for k, pa, x, y, z in (
            ("vai", "nguc", .032, .195, -.112), ("khuyu", "vai", .038, .138, -.075), ("cotay", "khuyu", .038, .050, -.096), ("bant", "cotay", .038, .014, -.106),
            ("dui", "hong", .030, .212, .118), ("goi", "dui", .040, .145, .070), ("nhuong", "goi", .041, .070, .150), ("bans", "nhuong", .041, .014, .134))}},
        {a + s: ([x + s for x in ch], b) for s in "LR" for a, ch, b in (("T", ("vai", "khuyu", "cotay", "bant"), 1), ("S", ("dui", "goi", "nhuong", "bans"), -1))})
    s, X = Shape(), (1, 0, 0)
    s.add("nguc", (0, .212, -.095), (0, .212, -.02), .052, .053, .03, [(X, .78)])
    s.add("lung", (0, .212, -.02), (0, .214, .06), .054, .052, .03, [(X, .82)])
    s.add("hong", (0, .216, .06), (0, .222, .130), .052, .047, .03, [(X, .85)])
    s.add("co", (0, .232, -.110), (0, .284, -.165), .045, .034, .03, [(X, .9)])
    s.add("dau", (0, .304, -.182), (0, .306, -.198), .040, .036, .015, [((0, 1, 0), .94)])
    s.add("dauL", (.013, .296, -.200), (.015, .292, -.204), .0235, .020, .012)  # má
    s.add("dau", (0, .306, -.210), (0, .300, -.234), .019, .0095, .012)  # sống mũi
    s.add("dauL", (.0070, .2905, -.231), (.0075, .2895, -.234), .0115, .0105, .006)  # đệm ria
    s.add("dau", (0, .281, -.216), (0, .281, -.227), .0115, .0090, .008)
    ear = [((.35, .05, -1), .36)]
    s.add("dauL", (.0245, .331, -.184), (.0345, .370, -.190), .0190, .0025, .010, ear)
    s.add("dauL", (.0265, .336, -.197), (.0340, .362, -.198), .0110, .0015, .004, ear, cut=True)
    s.add("duiL", (.028, .208, .120), (.037, .155, .080), .042, .026, .025, [(X, .62)])
    s.add("goiL", (.040, .150, .075), (.041, .080, .143), .0235, .0115, .016, [(X, .85)])
    s.add("nhuongL", (.041, .071, .150), (.041, .022, .137), .0115, .0100, .008)
    s.add("bansL", (.041, .013, .134), (.041, .012, .114), .0125, .0125, .007, [((0, 1, 0), .9)])
    s.add("vaiL", (.028, .208, -.100), (.036, .145, -.080), .036, .021, .025, [(X, .62)])
    s.add("khuyuL", (.038, .140, -.077), (.038, .054, -.095), .0180, .0112, .012)
    s.add("cotayL", (.038, .052, -.096), (.038, .022, -.103), .0112, .0105, .007)
    s.add("bantL", (.038, .013, -.106), (.038, .012, -.122), .0130, .0130, .007, [((0, 1, 0), .9)])
    for b, x0, z in (("bansL", .041, .107), ("bantL", .038, -.129)):
        for dx in (-.0080, -.0027, .0027, .0080):
            s.add(b, (x0 + dx, .0095, z + abs(dx) * .5), (x0 + dx, .0085, z - .005 + abs(dx) * .6), .0052, .0045, .002)
    s.add("duoi1", (0, .245, .162), (0, .232, .235), .0155, .0135, .014)
    s.add("duoi2", (0, .232, .235), (0, .238, .305), .0135, .0130, .01)
    s.add("duoi3", (0, .238, .305), (0, .268, .365), .0130, .0120, .01)
    s.add("duoi4", (0, .268, .365), (0, .318, .388), .0120, .0070, .01)
    e = on_skin(s, (.0180, .3095, -.2260), .0080, .38)
    s.ball("dau", e, .0080, "mat")

    def coat(p, n, part, c):
        if part == "mat":
            return eye(p, e, .0080, {"muop": "a9a83c", "vang": "c08a2c", "tamthe": "9a9c3e", "bicolor": "b0b040"}[c], .55, (.86, .52)), .9
        ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        head = sstep(-.150, -.172, z) * sstep(.255, .275, y)
        belly = sstep(.1, -.7, n[:, 1]) * (y > .12)
        bib = sstep(.024, .012, ax) * sstep(-.10, -.13, z) * (y < .285) * (y > .13)
        socks = sstep(.045, .025, y)
        tail = z > .168
        s_tail = np.sin(np.hypot(z - .16, (y - .24) * .8) * 270)
        warp = 9 * (fbm(p * 18) - .5)
        s_body = np.sin(z * 400 + warp + 60 * np.abs(y - .22))
        s_leg = np.sin(y * 420 + warp)
        st = np.where(tail, s_tail, np.where((y < .155), s_leg, s_body))
        spine = sstep(.010, .004, ax) * (n[:, 1] > .5) * (1 - head)
        # mặt mướp: vệt dọc trán (chữ M), vệt ngang má
        fm = np.where(y > .318, np.sin(ax * 620 + 1.4), np.sin(y * 560 + ax * 260))
        st = np.where(head > .5, np.where(z > -.222, fm, -1), st)
        gap = np.where(tail | (head > .5), 0, 1.5 * np.maximum(0, fbm(p * 42 + 5.0) - .46) * 4)  # vằn đứt quãng
        tab = sstep(.10, .85, np.maximum(st - gap, spine * 1.5)) * (1 - .85 * belly) * (.72 + .28 * noise(p * 900))
        if c == "muop":
            col = np.tile(rgb("85786a"), (len(p), 1))
            col = mix(col, rgb("bfb3a1"), np.maximum(belly * .8, head * sstep(.300, .288, y) * .9))
            col = mix(col, rgb("332d28"), tab * .80)
        elif c == "vang":
            col = np.tile(rgb("bd8c55"), (len(p), 1))
            col = mix(col, rgb("95602f"), tab * .75)
            col = mix(col, rgb("ddd2c2"), np.maximum(np.maximum(belly * .9, bib), np.maximum(socks, head * sstep(.299, .290, y) * (z < -.205))))
        elif c == "tamthe":
            b = fbm(p * 15 + 7.7)
            col = np.tile(rgb("dcd5ca"), (len(p), 1))
            top = sstep(-.35, .15, n[:, 1] + (y - .2) * 5)
            col = mix(col, rgb("a96c38"), sstep(.47, .50, b) * top)
            col = mix(col, rgb("2a2523"), sstep(.53, .56, fbm(p * 13 + 31.0)) * top)
            col = mix(col, rgb("dcd5ca"), head * sstep(.012, .006, ax + (.33 - y) * .1))
        else:
            b = fbm(p * 12 + 2.2)
            col = np.tile(rgb("dbd6cd"), (len(p), 1))
            col = mix(col, rgb("23201f"), sstep(.30, .36, b * .4 + (y - .17) * 3.0) * (1 - head) * (y > .10))
            col = mix(col, rgb("23201f"), head * sstep(.302, .308, y - ax * .6 + .006))
            col = mix(col, rgb("23201f"), tail * 1.0)
        col = col * fur(p, 620, .15)
        col = mix(col, rgb("c79a8c"), (y > .334) * near(p, (.031, .350, -.198), .006, .012) * (n[:, 2] < -.3) * .75)
        nose = near(p, (0, .3015, -.2430), .0034, .0052)
        col = mix(col, rgb("a8655a") if c != "bicolor" else rgb("9c6660"), nose)
        ym = .2885 - .10 * ax
        col = mix(col, rgb("3a2822"), head * (z < -.224) * (1 - sstep(.0006, .0018, np.abs(y - ym))) * .8)
        col = mix(col, rgb("1f1814"), near(p, e, .0076, .0104) * .8)
        return col, nose * .4

    clips = {}
    up = lambda t: tail_rot(4, lambda i: .12 * S(t, 1, -.12 * i), lambda i: (-.95, -.35, -.10, .25)[i] + .05 * S(t, 1, -.1 * i))
    clips["di"] = quad_gait(rig, 24, .56, WALK, .64, (.088, .088), (.030, .024), ((.30, .5, .8), (.25, .45, .25)), .45, lambda t: (
        (.004 * S(t), -.006 + .003 * S(t, 2, .1), 0), {"hong": ry(.07 * S(t)) @ rz(.05 * S(t)), "nguc": ry(-.10 * S(t)) @ rz(-.04 * S(t)), "co": rx(-.30 + .03 * S(t, 2)), "dau": rx(.26) @ ry(.05 * S(t)), **up(t)}))
    clips["chay"] = quad_gait(rig, 18, .38, GALLOP, .28, (.15, .16), (.05, .05), ((.5, .9, .9), (.4, .8, .3)), .3, lambda t: (
        (0, -.02 + .022 * S(t, 1, .55), 0), {"hong": rx(.22 * S(t, 1, .10)), "lung": rx(-.36 * S(t, 1, .02)), "nguc": rx(-.15 * S(t, 1, .02)), "co": rx(-.42 + .12 * S(t, 1, .1)), "dau": rx(.36), **tail_rot(4, lambda i: .06 * S(t), lambda i: -.05 + .12 * S(t, 1, -.1 * i))}))
    rest = {k: (rig.at[ch[0][3]], 0, 0) for k, ch in rig.legs.items()}
    clips["dung"] = (loop(36, lambda t: rig.frame((0, .001 * S(t, 3), 0), {"co": rx(-.08) @ ry(.4 * bump(t, .1, .45, .08) - .35 * bump(t, .55, .9, .08)), "dau": rx(.08) @ ry(.2 * bump(t, .1, .45, .08) - .2 * bump(t, .55, .9, .08)),
                                                                          **tail_rot(4, lambda i: .20 * S(t, 2, -.12 * i), lambda i: (-.3, -.3, 0, .2)[i])}, rest)), 3.8, 0)

    def sit(t, groom=0.0):
        ft = {}
        for q, m in (("L", 1), ("R", -1)):
            ft["T" + q] = ((.018 * m, .014, -.062), .10, 0)
            ft["S" + q] = ((.050 * m, .014, .028), 1.32, 0, 0, (.55 * m, .6, -1))
        nod = 0.0
        if groom:  # đưa chân trước lên liếm
            g = bump(t, .12, .88, .08)
            nod = S(t, 9) * g
            ft["TL"] = (lerp(V(.018, .014, -.062), V(.012, .205 + .010 * nod, -.128), g), lerp(.10, -.2, g), -1.2 * g)
            nod = g * (.55 + .16 * S(t, 9))
        return rig.frame((0, -.168, .035), {"hong": rx(.95), "lung": rx(.08), "nguc": rx(.06 + .012 * S(t, 3)), "co": rx(-.55 - .35 * nod) @ ry((1 - groom) * (.35 * bump(t, .2, .5, .06) - .3 * bump(t, .65, .9, .06))), "dau": rx(-.42 - .6 * nod),
                                            **tail_lie(rig, .95, (0, .318, .388), (-.32, 0, 0, .04), (.55, .8, .75, .5 + .25 * S(t, 2)))}, ft)
    clips["ngoi"] = (loop(36, sit), 4.6, 0)
    clips["liem"] = (loop(48, lambda t: sit(t, 1.0)), 4.0, 0)

    def loaf(t):
        ft = {}
        for q, m in (("L", 1), ("R", -1)):
            ft["T" + q] = ((.026 * m, .014, -.165), 1.30, 0, 0, (.7 * m, -.8, 1))
            ft["S" + q] = ((.062 * m, .014, .000), 1.35, 0, 0, (1.0 * m, .10, -.45))
        return rig.frame((0, -.158 + .0015 * S(t, 2), 0), {"nguc": rx(.05), "co": rx(-.05 - .12 * bump(t, .4, .8, .1)) @ ry(.35 * bump(t, .1, .35, .08)), "dau": rx(.02),
                                                          **tail_lie(rig, 0, (0, .318, .388), (-.80, -.10, 0, .04), (.6, .85, .7, .5 + .25 * S(t)))}, ft)
    clips["nam"] = (loop(36, loaf), 5.5, 0)
    return dict(rig=rig, shape=s, res=.0024, size=.55, tau=.006, tris=(5000, 1400, 400), tex=768, coats=("muop", "vang", "tamthe", "bicolor"), paint=coat, clips=clips, height=.37, face=((0, .31, -.21), .07, 1.45))


# ---------- khỉ vàng (Macaca mulatta) ----------
def khi():
    rig = Rig({
        "hong": (None, (0, .355, .150)), "lung": ("hong", (0, .378, .02)), "nguc": ("lung", (0, .378, -.095)), "co": ("nguc", (0, .405, -.155)), "dau": ("co", (0, .452, -.200)),
        "duoi1": ("hong", (0, .372, .205)), "duoi2": ("duoi1", (0, .375, .275)), "duoi3": ("duoi2", (0, .335, .335)),
        **{k + s: (pa + (s if pa != "nguc" and pa != "hong" else ""), (x * m, y, z)) for s, m in (("L", 1), ("R", -1)) for k, pa, x, y, z in (
            ("vai", "nguc", .064, .335, -.125), ("khuyu", "vai", .074, .195, -.095), ("cotay", "khuyu", .074, .048, -.128), ("bant", "cotay", .074, .020, -.156),
            ("dui", "hong", .050, .335, .148), ("goi", "dui", .068, .205, .075), ("nhuong", "goi", .068, .048, .155), ("bans", "nhuong", .068, .018, .105))}},
        {a + s: ([x + s for x in ch], b) for s in "LR" for a, ch, b in (("T", ("vai", "khuyu", "cotay", "bant"), 1), ("S", ("dui", "goi", "nhuong", "bans"), -1))})
    s, X = Shape(), (1, 0, 0)
    s.add("nguc", (0, .352, -.105), (0, .350, -.01), .088, .086, .045, [(X, .84)])
    s.add("lung", (0, .350, -.01), (0, .350, .08), .087, .080, .045, [(X, .86)])
    s.add("hong", (0, .350, .08), (0, .345, .160), .080, .072, .045, [(X, .92)])
    s.add("co", (0, .385, -.135), (0, .440, -.185), .066, .054, .04)
    s.add("dau", (0, .474, -.212), (0, .474, -.232), .054, .049, .02)
    s.add("dau", (0, .456, -.248), (0, .445, -.279), .032, .0225, .018, [(X, 1.0)])  # mõm
    s.add("dau", (0, .434, -.240), (0, .431, -.268), .021, .0150, .012)
    s.add("dauL", (.016, .4865, -.263), (.006, .4870, -.266), .0095, .0095, .009)  # gờ mày
    s.add("dauL", (.022, .452, -.236), (.024, .448, -.225), .024, .024, .015)  # má lông
    s.add("dauL", (.050, .474, -.208), (.060, .477, -.204), .0165, .0145, .006, [((.8, 0, -1), .38)])  # tai
    s.add("duiL", (.046, .335, .150), (.064, .220, .088), .064, .042, .04, [(X, .70)])
    s.add("goiL", (.068, .210, .080), (.068, .068, .148), .037, .0185, .025, [(X, .88)])
    s.add("nhuongL", (.068, .034, .155), (.068, .020, .110), .0190, .0160, .014, [((0, 1, 0), .85)])
    s.add("bansL", (.068, .017, .105), (.068, .013, .070), .0170, .0120, .008, [((0, 1, 0), .7)])
    s.add("vaiL", (.052, .355, -.115), (.072, .205, -.100), .056, .031, .035, [(X, .72)])
    s.add("khuyuL", (.074, .200, -.097), (.074, .060, -.126), .031, .0175, .02)
    s.add("cotayL", (.074, .046, -.128), (.074, .024, -.150), .0165, .0150, .01)
    s.add("bantL", (.074, .017, -.156), (.074, .013, -.176), .0155, .0130, .008, [((0, 1, 0), .7)])
    for b, x0, z, ln in (("bansL", .068, .064, .030), ("bantL", .074, -.180, .028)):
        for k in range(4):
            dx = (k - 1.5) * .0078
            s.add(b, (x0 + dx, .0105, z), (x0 + dx * 1.25, .0070, z - ln + abs(k - 1.4) * .005), .0054, .0040, .002)
        s.add(b, (x0 - .012, .0110, z + .020), (x0 - .026, .0070, z + .004), .0060, .0042, .003)  # ngón cái
    s.add("duoi1", (0, .370, .200), (0, .375, .275), .0205, .0185, .02)
    s.add("duoi2", (0, .375, .275), (0, .335, .335), .0185, .0165, .015)
    s.add("duoi3", (0, .335, .335), (0, .275, .360), .0165, .0070, .015)
    e = on_skin(s, (.0165, .4745, -.2705), .0078, .25)
    s.ball("dau", e, .0078, "mat")

    def coat(p, n, part, c):
        if part == "mat":
            return eye(p, e, .0078, "8a5a26", 0, (.74, .40)), .9
        ax, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        head = sstep(-.160, -.195, z) * sstep(.40, .43, y)
        front = sstep(.10, -.10, z)
        col = mix(np.tile(rgb("80623f"), (len(p), 1)), rgb("75664f"), front)  # vai nâu xám, mông vàng cam
        col = mix(col, rgb("8a6439"), sstep(.05, .16, z) * (y > .12) * .7)
        col = mix(col, rgb("bdb2a0"), np.maximum(sstep(.0, -.8, n[:, 1]) * (y > .2), sstep(.056, .026, ax) * sstep(.352, .312, y)) * .8 * (z < .19))
        col = mix(col, rgb("6e5e49"), head * sstep(.49, .51, y) * .7)
        col = mix(col, rgb("a69a87"), head * sstep(.468, .45, y) * .6)
        col = mix(col, rgb("8d8372"), sstep(.2, .08, y) * .5)
        col = col * fur(p, 420, .22) * (0.92 + 0.16 * fbm(p * 60)[:, None])
        # mặt trần: hai hốc mắt và mõm
        ey = np.sqrt(((ax - .011) / .024) ** 2 + ((y - .474) / .0175) ** 2)
        mz = np.sqrt((ax / .027) ** 2 + ((y - .449) / .025) ** 2)
        bare = sstep(1.08, .88, np.minimum(ey, mz)) * sstep(-.236, -.246, z)
        skin = {"cai": "b9877a", "duc": "b06a5c", "con": "c69c8d"}[c]
        sk = rgb(skin) * (0.88 + .24 * fbm(p * 180))[:, None]
        sk = mix(sk, rgb(skin) * V(.72, .62, .60), near(p, (.0165, .4745, -.2705), .008, .013) * .7)
        col = mix(col, sk, bare)
        ear_ = near(p, (.057, .476, -.206), .013, .017)
        palm = (y < .024) | ((y < .035) & (((z < -.15)) | ((z > .03) & (z < .10))))
        col = mix(col, rgb("8f6a5c"), palm * .75)
        col = mix(col, rgb(skin) * .92, ear_ * .85)
        col = mix(col, rgb("c06a5a"), sstep(.205, .222, z) * sstep(.05, .03, ax) * sstep(.352, .342, y) * sstep(.285, .30, y) * (z < .245) * (.5 if c == "con" else .9))  # chai mông
        col = mix(col, rgb("4a2c26"), head * (z < -.258) * (1 - sstep(.0010, .0024, np.abs(y - .4400 - .10 * ax))) * .85)
        for q, r in (((.0055, .4560, -.2990), .0022), ):
            col = mix(col, rgb("35201b"), near(p, q, r, r * 2.6) * .9)
        return col, bare * .15

    clips = {}
    tl = lambda t: tail_rot(3, lambda i: .10 * S(t, 1, -.1 * i), lambda i: (-.35, -.10, .0)[i])
    clips["di"] = quad_gait(rig, 24, .72, {"SL": 0.0, "TL": .55, "SR": .5, "TR": .05}, .62, (.165, .165), (.050, .045), ((.3, .45, .6), (.15, .9, .1)), .15, lambda t: (
        (.008 * S(t), -.018 + .006 * S(t, 2, .1), 0), {"hong": ry(.08 * S(t)) @ rz(.05 * S(t)), "nguc": ry(-.12 * S(t)), "co": rx(-.05 + .03 * S(t, 2)) @ ry(.08 * S(t)), "dau": rx(.04), **tl(t)}))
    clips["chay"] = quad_gait(rig, 18, .46, GALLOP, .30, (.23, .24), (.08, .08), ((.4, .8, .8), (.2, 1.0, .1)), .25, lambda t: (
        (0, -.025 + .035 * S(t, 1, .55), 0), {"hong": rx(.18 * S(t, 1, .10)), "lung": rx(-.30 * S(t, 1, .02)), "nguc": rx(-.12 * S(t, 1, .02)), "co": rx(-.05 + .10 * S(t, 1, .1)), "dau": rx(.05), **tail_rot(3, lambda i: .05 * S(t), lambda i: -.45 + .12 * S(t, 1, -.1 * i))}))
    rest = {k: (rig.at[ch[0][3]], 0, 0) for k, ch in rig.legs.items()}
    clips["dung"] = (loop(36, lambda t: rig.frame((0, -.006 + .002 * S(t, 3), 0), {"co": ry(.5 * bump(t, .1, .42, .06) - .5 * bump(t, .55, .9, .06)) @ rx(.12), "dau": ry(.3 * bump(t, .1, .42, .06) - .3 * bump(t, .55, .9, .06)), **tl(t)}, rest)), 3.4, 0)

    def sit(t, mode):
        ft = {}
        look = .55 * bump(t, .15, .45, .05) - .5 * bump(t, .6, .85, .05)
        g = .5 - .5 * math.cos(2 * math.pi * (2 * t % 1))
        nod = 0
        if mode == "an":
            look, nod = 0, -.10 - .05 * S(t, 8) * (g < .5)
        if mode == "gai":
            look, nod = -.5, -.15
        for q, m in (("L", 1), ("R", -1)):
            ft["S" + q] = ((.086 * m, .018, -.020), .10, 0, 0, (.30 * m, 1.0, -.55))
        rot = {"hong": rx(1.02), "lung": rx(-.10), "nguc": rx(-.12 + .012 * S(t, 3)), "co": rx(-.42) @ ry(look * .6), "dau": rx(-.32 + nod) @ ry(look * .7), **tail_lie(rig, 1.02, (0, .275, .360), (-.50, .0, .05), (.35, .3, .4))}
        mv = (0, -.268, .020)
        M = dict(zip(rig.names, rig.frame(mv, rot, ft)))  # lượt đầu: xem gối và miệng nằm đâu
        spot = lambda b, p: M[b][:, :3] @ V(*p) + M[b][:, 3]
        for q, m in (("L", 1), ("R", -1)):  # tay gác lên gối, bàn tay thõng xuống
            k = spot("goi" + q, rig.at["goi" + q])
            ft["T" + q] = (k + V(-.004 * m, -.075 + .003 * S(t, 3), -.150), .45, -.60, 0, (.25 * m, -1, .30))
        ft["TL"] = ((.052, .022, -.165), .35, .1, 0, (.25, -.4, .8))  # tay kia chống xuống đất trước bụng
        if mode == "an":  # bốc đồ ăn đưa lên miệng
            up = spot("dau", (-.010, .425, -.305))
            ft["TR"] = (lerp(V(-.070, .022, -.160), up, g), lerp(.35, 1.75, g), lerp(.1, 1.2, g), 0, (-.35, -1, .3))
        if mode == "gai":  # gãi sườn
            ft["TR"] = ((-.100, .205 + .020 * S(t, 14), .035), .5, .3, 0, (-.8, -.5, .5))
        return rig.frame(mv, rot, ft)
    clips["ngoi"] = (loop(36, lambda t: sit(t, "")), 4.4, 0)
    clips["an"] = (loop(48, lambda t: sit(t, "an")), 4.0, 0)
    clips["gai"] = (loop(48, lambda t: sit(t, "gai")), 3.4, 0)
    return dict(rig=rig, shape=s, res=.0034, size=.75, tau=.009, tris=(5600, 1500, 420), tex=768, coats=("cai", "duc", "con"), paint=coat, clips=clips, height=.53, face=((0, .465, -.25), .085, 1.6))


# ---------- chim đi dưới đất: gà, bồ câu, sẻ, cò ----------
def bird_rig(b):
    """b: than, co, co2, dau, duoi, hong, goi, nguoi (cổ chân), ban."""
    bones = {"than": (None, b["than"]), "co": ("than", b["co"]), "co2": ("co", b["co2"]), "dau": ("co2", b["dau"]), "duoi": ("than", b["duoi"])}
    for s, m in (("L", 1), ("R", -1)):
        for k, pa in (("dui", "than"), ("goi", "dui"), ("nguoi", "goi"), ("ban", "nguoi")):
            bones[k + s] = (pa + (s if pa != "than" else ""), V(*b[k]) * V(m, 1, 1))
    return Rig(bones, {"L": (["duiL", "goiL", "nguoiL", "banL"], -1), "R": (["duiR", "goiR", "nguoiR", "banR"], -1)})


def bird_legs(s, b, r, toe, thigh):
    up = [((1, 0, 0), .8)]
    s.add("duiL", b["dui"], b["goi"], thigh, thigh * .62, thigh * .6, up)
    s.add("goiL", b["goi"], b["nguoi"], thigh * .60, r * 1.15, r * 1.5)
    s.add("nguoiL", b["nguoi"], b["ban"], r, r * .9, r)
    x, y, z = b["ban"]
    for a, k in ((0, 1), (.45, .85), (-.45, .85), (math.pi, .55)):
        s.add("banL", (x, y, z), (x + math.sin(a) * toe * k, r * .55, z - math.cos(a) * toe * k), r * .85, r * .45, r * .6)


def bird_walk(rig, n, sec, reach, lift, bob, more=None, curl=.9):
    fr = []
    for t in np.arange(n) / n:
        feet = {}
        for leg, o in (("L", 0.0), ("R", .5)):
            z, y, sw = track(t + o, .60, reach, lift)
            j = rig.at["ban" + leg]
            u = (z / reach + 1) / 2
            a = lerp(.30, -.55, u) - (curl * math.sin(math.pi * sw) if sw >= 0 else 0)
            feet[leg] = ((j[0] * .7, j[1] + y, j[2] + z), a, 0 if sw < 0 else -.9 * math.sin(math.pi * sw) ** .7)
        # đầu gật: đứng yên so với đất nửa chu kỳ rồi vươn nhanh tới
        q = (2 * t) % 1
        h = lerp(-1, 1, q / .7) if q < .7 else lerp(1, -1, sstep(0, 1, (q - .7) / .3))
        mv, rot = (more(t) if more else ((0, 0, 0), {}))
        rot = {"than": rz(.05 * S(t)), "co": rx(-bob * h), "co2": rx(bob * .35 * h), "dau": rx(bob * .65 * h), **rot}
        fr.append(rig.frame(V(.10 * reach * S(t), .06 * lift * S(t, 2), 0) + V(*mv), rot, feet))
    return fr, sec, 2 * reach / (.60 * sec)


def bird_still(rig, n, sec, fn):
    rest = {k: (rig.at["ban" + k], 0, 0) for k in "LR"}

    def f(t):
        mv, rot = fn(t)
        return rig.frame(mv, rot, rest)
    return loop(n, f), sec, 0


def feather_noise(p, F):
    """Lông xếp vảy: từng phiến lông nhỏ sáng mép, lệch hàng nhau."""
    q = p * F
    c = noise(q * V(1.3, 1.3, .9) + 11) * .5 + noise(q * V(2.6, 2.6, 1.5) + 3) * .5
    edge = np.abs(np.sin((q[:, 2] * .8 + c * 2.0) * 3.14))
    return (0.88 + 0.10 * edge + 0.16 * (c - .5) + 0.16 * (strands(p, (0, -.2, 1), F * 5) - .5))[:, None]


def chicken(cock):
    k = 1.12 if cock else 1.0
    nb = dict(than=(0, .235, .02), co=(0, .280, -.075), co2=(0, .345, -.115), dau=(0, .405 if cock else .392, -.128), duoi=(0, .275, .115),
              dui=(.036, .195, .015), goi=(.044, .135, -.022), nguoi=(.044, .088, .030), ban=(.044, .010, .012))
    nb = {q: tuple(V(*v) * k) for q, v in nb.items()}
    rig, s, X = bird_rig(nb), Shape(), (1, 0, 0)
    a = lambda bone, p, q, ra, rb, kk=.02, flat=(), cut=False: s.add(bone, V(*p) * k, V(*q) * k, ra * k, rb * k, kk * k, flat, cut)
    a("than", (0, .228, -.045), (0, .235, .045), .072, .070, .04, [(X, .88)])
    a("than", (0, .240, .05), (0, .268, .110), .062, .034, .035, [(X, .8)])
    a("thanL", (.046, .250, -.030), (.040, .245, .095), .040, .016, .012, [(X, .45)])  # cánh khép
    a("co", (0, .270, -.070), (0, .335, -.108), .050, .032, .035)
    a("co2", (0, .335, -.108), (0, .392, -.125), .032, .0215, .02)
    a("dau", (0, .405 if cock else .392, -.128), (0, .402 if cock else .390, -.142), .0225, .0190, .012)
    h = .402 if cock else .390
    a("dau", (0, h - .002, -.155), (0, h - .009, -.180), .0085, .0025, .004)
    if cock:
        for i, (z, y, r) in enumerate(((-.158, .014, .008), (-.146, .024, .0085), (-.132, .029, .009), (-.118, .026, .0085), (-.105, .018, .007))):  # mào
            a("dau", (0, h + .010, z * .9 - .016), (0, h + .014 + y, z), r * 1.1, r * .55, .006, [(X, .32)])
        a("dauL", (.007, h - .016, -.152), (.008, h - .045, -.150), .0080, .0100, .004, [(X, .5)])  # tích
    else:
        for z in (-.150, -.138, -.127):
            a("dau", (0, h + .012, z), (0, h + .024, z), .0055, .0030, .004, [(X, .4)])
        a("dauL", (.006, h - .014, -.150), (.006, h - .022, -.149), .0050, .0050, .003, [(X, .5)])
    bird_legs(s, nb, .0062 * k, .046 * k, .038 * k)
    vv = lambda *p: tuple(V(*p) * k)
    if cock:  # lông đuôi cong hình lưỡi liềm
        for i in range(7):
            x, f = .006 + .006 * i, 1 - .09 * i
            g_ = .012 * (i % 3)
            s.strip("duoi", [vv(x * .4, .275, .095), vv(x * .8, .275 + .080 * f, .112), vv(x * 1.1, .275 + .138 * f, .148 + .004 * i), vv(x * 1.5, .275 + .155 * f, .196 + .004 * i), vv(x * 1.8, .275 + .125 * f, .242 + g_), vv(x * 2.0, .275 + .070 * f, .272 + g_), vv(x * 2.1, .275 + .010 * f - g_, .284 + g_)], [.016 * k, .022 * k, .025 * k, .025 * k, .021 * k, .015 * k, .003 * k], (1, .25, .15), "duoi")
    else:
        for i in range(6):
            x, r = .004 + .007 * i, .11 * i
            s.strip("duoi", [vv(x * .5, .275, .095), vv(x, .330 - .012 * i, .150 + .003 * i), vv(x * 1.6, .372 - .026 * i, .190 + .004 * i), vv(x * 1.8, .384 - .030 * i, .200 + .005 * i)], [.022 * k, .032 * k, .030 * k, .012 * k], (1, .2, .1), "duoi")
    for i in range(5):  # đầu cánh khép
        s.strip("thanL", [vv(.054 - .002 * i, .252 - .011 * i, .030), vv(.050, .250 - .012 * i, .085), vv(.040, .250 - .013 * i, .125 - .006 * i)], [.018 * k, .020 * k, .006 * k], (1, .15, .1), "canh")
    e = tuple(V(.0165, h + .003, -.143) * k)
    s.ball("dau", e, .0044 * k, "mat")

    def coat(p, n, part, c):
        q = p / k
        ax, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
        pal = {"tia": ("7c3219", "b57a30", "1c2623", "4e2215"), "o": ("2a2320", "934429", "162220", "1f1a18"), "nau": ("82573a", "9b7244", "3a2c22", "694530"), "vangnhat": ("ad8a5a", "bfa273", "5a4736", "917045"), "den": ("2b2725", "5a4634", "1c1a1a", "231f1e")}[c]
        body, neck, tail, wing = map(rgb, pal)
        if part == "mat":
            return eye(p, e, .0044 * k, "c4702a", 0, (.8, .45)), .9
        if part == "duoi":
            return tail * (0.8 + .7 * strands(q, (0, .6, 1), 500))[:, None] + V(.0, .025, .02) * (cock * 1.0), .35
        if part == "canh":
            return wing * (0.75 + .5 * strands(q, (0, 0, 1), 500))[:, None], .1
        col = np.tile(body, (len(p), 1))
        nk = sstep(.285, .33, y - (z + .09) * .35) * (z < .0)
        col = mix(col, neck, nk)
        if cock:
            col = mix(col, neck, sstep(.03, .09, z) * sstep(.25, .28, y) * .9)
            col = mix(col, rgb("1b1a1a"), sstep(.24, .20, y) * .85)
        sp_ = noise(q * 260)
        col = mix(col, col * .55, (sp_ > .62) * (0 if cock else .8) * (1 - nk * .5))
        col = mix(col, wing, (ax > .050) * (z > -.05) * (y > .2) * .8)
        col = col * feather_noise(q, 60) * (0.9 + .3 * strands(q, (0, 1, .4), 420) * nk)[:, None]
        head = (y > h - .022) & (z < -.115)
        red = rgb("9e2a22") * (0.85 + .3 * noise(q * 300))[:, None]
        comb = ((y > h + .019) & (z < -.08) & (ax < .010)) | ((y < h - .012) & (z < -.143) & (y > h - .062) & (ax < .02)) | (head & (z < -.136) & (z > -.160))
        col = mix(col, red, comb * 1.0)
        col = mix(col, rgb("c9a55a"), sstep(-.1595, -.162, z) * (y > h - .020) * (y < h + .012))
        leg = y < .098
        col = mix(col, rgb("a98a4e") * (0.8 + .3 * (np.sin(y * 900) > 0))[:, None], leg * 1.0)
        return col, leg * .1
    clips = {}
    clips["di"] = bird_walk(rig, 24, .60, .062 * k, .035 * k, .16)
    clips["chay"] = bird_walk(rig, 16, .36, .085 * k, .045 * k, .10, lambda t: ((0, -.012, 0), {"than": rx(-.18)}))
    clips["dung"] = bird_still(rig, 40, 4.0, lambda t: ((0, 0, 0), {"co": ry(.35 * bump(t, .1, .3, .02) - .45 * bump(t, .45, .7, .02)), "co2": rx(.10 * bump(t, .3, .5, .02)), "dau": ry(.5 * bump(t, .1, .3, .02) - .5 * bump(t, .45, .7, .02)) @ rz(.25 * bump(t, .78, .92, .02)), "duoi": rx(.05 * S(t, 2))}))

    def peck(t):
        d = bump(t, .06, .94, .06)
        j = max(0, S(t, 5)) * d
        return (0, -.018 * k * d, 0), {"than": rx(-.42 * d), "co": rx(-1.05 * d - .10 * j), "co2": rx(-.62 * d - .10 * j), "dau": rx(.50 * d - .12 * j), "duoi": rx(.12 * d)}
    clips["mo"] = bird_still(rig, 48, 3.0, peck)
    if cock:
        def crow(t):
            g = bump(t, .25, .75, .08)
            return (0, .008 * g, 0), {"than": rx(.28 * g), "co": rx(.10 * g), "co2": rx(-.25 * g), "dau": rx(.35 * g + .06 * S(t, 12) * g), "duoi": rx(-.1 * g)}
        clips["gay"] = bird_still(rig, 40, 2.6, crow)
    return dict(rig=rig, shape=s, res=.0026 * k, size=.45, tau=.006, tris=(3200, 1000, 300), tex=512, coats=("tia", "o") if cock else ("nau", "vangnhat", "den"), paint=coat, clips=clips, height=.47 * k, face=((0, h * k, -.145 * k), .05 * k, 1.5))


def perch_bird(kind):
    """Bồ câu và chim sẻ khi đậu dưới đất. Kích thước bồ câu; sẻ thu nhỏ, đầu to hơn."""
    sparrow = kind == "se"
    k, hd = (.43, 1.30) if sparrow else (1.0, 1.0)
    nb = dict(than=(0, .115, .01), co=(0, .150, -.055), co2=(0, .182, -.075), dau=(0, .212, -.085), duoi=(0, .105, .085),
              dui=(.022, .090, .008), goi=(.026, .066, -.014), nguoi=(.026, .034, .012), ban=(.026, .005, -.002))
    if sparrow:
        nb.update(co2=(0, .172, -.062), dau=(0, .190, -.070))
    nb = {q: tuple(V(*v) * k) for q, v in nb.items()}
    rig, s, X = bird_rig(nb), Shape(), (1, 0, 0)
    a = lambda bone, p, q, ra, rb, kk=.012, flat=(), cut=False: s.add(bone, V(*p) * k, V(*q) * k, ra * k, rb * k, kk * k, flat, cut)
    a("than", (0, .122, -.040), (0, .112, .030), .050, .040, .03, [(X, .92)])
    a("than", (0, .110, .035), (0, .102, .095), .034, .014, .02, [((0, 1, 0), .8)])
    a("thanL", (.034, .128, -.030), (.022, .112, .080), .030, .010, .008, [(X, .42)])
    a("co", (0, .142, -.050), (0, nb["co2"][1] / k, nb["co2"][2] / k), .038, .025, .022)
    y, z = nb["dau"][1] / k, nb["dau"][2] / k
    a("co2", (0, nb["co2"][1] / k, nb["co2"][2] / k), (0, y, z), .025 * hd, .019 * hd, .015)
    a("dau", (0, y + .003, z - .003), (0, y + .002, z - .010), .0190 * hd, .0165 * hd, .01)
    bk = (z - .010 - .014 * hd)
    a("dau", (0, y - .001, bk), (0, y - .005, bk - (.022 if not sparrow else .020)), .0050 * (1.5 if sparrow else 1), .0018, .003)
    bird_legs(s, nb, .0033 * k, .022 * k, .017 * k)
    vv = lambda *p: tuple(V(*p) * k)
    for i in range(5):
        x = .0035 + .0055 * i
        s.strip("duoi", [vv(x * .6, .108 - .001 * i, .075), vv(x, .101 - .0015 * i, .130), vv(x * 1.1, .094 - .002 * i, .178 - .002 * i)], [.013 * k, .016 * k, .013 * k], (0, 1, .1), "duoi", True)
    for i in range(4):
        s.strip("thanL", [vv(.036 - .002 * i, .124 - .008 * i, .015), vv(.026 - .003 * i, .115 - .006 * i, .080), vv(.012, .108 - .003 * i, .135 - .010 * i)], [.016 * k, .017 * k, .006 * k], (1, .5, .1), "canh")
    e = tuple(V(.0148 * hd, y + .005, z - .012) * k)
    s.ball("dau", e, .0036 * k * (1.15 if sparrow else 1), "mat")

    def coat(p, n, part, c):
        return bird_paint(kind, p / k, n, part, c, dict(y=y, z=z, bk=bk, e=V(*e) / k, r=.0036 * (1.15 if sparrow else 1), fly=False))
    clips = {}
    if sparrow:  # sẻ nhảy hai chân
        def hop(t):
            u = sstep(0, 1, bump(t, .25, .75, .22))
            air = max(0.0, math.sin(math.pi * np.clip((t - .25) / .5, 0, 1)))
            zz = lerp(-.030, .030, np.clip((t - .25) / .5, 0, 1)) * -1 if .25 <= t <= .75 else (lerp(0, .030, t / .25) if t < .25 else lerp(-.030, 0, (t - .75) / .25))
            mv = V(0, .030 * air * k, 0)
            return rig.frame(mv, {"than": rx(.16 * air), "dau": rx(-.12 * air)}, {q: (rig.at["ban" + q] + V(0, .026 * air, zz * .8) * k, -.35 * air, -.5 * air) for q in "LR"})
        clips["di"] = (loop(16, hop), .34, .30)
        clips["chay"] = clips["di"]
    else:
        clips["di"] = bird_walk(rig, 20, .46, .030 * k, .014 * k, .30)
        clips["chay"] = bird_walk(rig, 14, .26, .036 * k, .016 * k, .20)
    clips["dung"] = bird_still(rig, 40, 3.2, lambda t: ((0, 0, 0), {"co": ry(.3 * bump(t, .1, .3, .02) - .4 * bump(t, .45, .7, .02)), "dau": ry(.6 * bump(t, .1, .3, .02) - .6 * bump(t, .45, .7, .02)) @ rz(.3 * bump(t, .78, .92, .02)), "duoi": rx(.10 * max(0, S(t, 3)))}))

    def peck(t):
        d = bump(t, .08, .92, .07)
        j = max(0, S(t, 6)) * d
        return (0, -.008 * k * d, 0), {"than": rx((-.55 if sparrow else -.45) * d - .10 * j), "co": rx(-.75 * d - .12 * j), "co2": rx(-.40 * d), "dau": rx(.20 * d - .15 * j)}
    clips["mo"] = bird_still(rig, 48, 2.6, peck)
    return dict(rig=rig, shape=s, res=.0016 * k, size=.28 * k, tau=.004 * k, tris=(2200, 700, 180) if not sparrow else (1500, 500, 130), tex=512 if not sparrow else 256, coats=("xam", "soi", "trang") if not sparrow else ("se",), paint=coat, clips=clips, height=.24 * k)


def bird_paint(kind, q, n, part, c, g):
    ax, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
    st = lambda d, F: (0.80 + .4 * strands(q, d, F))[:, None]
    if part == "mat":
        return eye(q, g["e"], g["r"], {"bocau": "c8642a", "se": "2a1a12", "co": "d8c84a", "dieu": "6a4a24"}[kind], 0, (.8, .5)), .9
    head = np.linalg.norm(np.c_[q[:, 0], y - g["y"], z - g["z"]], axis=1)
    beak = z < g["bk"] - .001
    if kind == "bocau":
        body = {"xam": "8d949d", "soi": "5f666f", "trang": "e6e3dd"}[c]
        col = np.tile(rgb(body), (len(q), 1))
        dark = rgb("2f3339") if c != "trang" else rgb("cfcbc4")
        if part == "duoi":
            return mix(col, dark, sstep(.150, .158, z)) * st((0, 0, 1), 900), 0
        if part == "canh":
            return mix(col * .92, dark, sstep(.055, .085, z)) * st((0, 0, 1), 900), 0
        if part == "lcanh":
            far = ax if g["fly"] else z
            return mix(col * .95, dark, np.maximum(sstep(.20, .30, ax) * .6, sstep(.055, .075, z - g.get("tr", 0)))) * st((0, 0, 1), 900), 0
        if c != "trang":
            hd = sstep(.150, .180, y - (z + .06) * .3) if not g["fly"] else sstep(-.055, -.085, z)
            col = mix(col, rgb("454c57"), hd * .85)
            iri = mix(np.tile(rgb("3f6a55"), (len(q), 1)), rgb("6e4a72"), sstep(.35, .65, fbm(q * 60)))
            nb = near(q, (0, .155, -.058), .018, .034) if not g["fly"] else near(q, (0, g["y"] - .008, -.075), .018, .032)
            col = mix(col, iri, nb * .8)
            if c == "soi":
                col = mix(col, rgb("2f3339"), (noise(q * 190) > .55) * (ax > .02) * (z > -.04) * .8)
            if not g["fly"]:
                for zb in (.030, .052):
                    col = mix(col, rgb("2b2f35"), (ax > .024) * (1 - sstep(.004, .006, np.abs(z - zb + (y - .12) * .5))) * .9)
        col = col * feather_noise(q, 110)
        col = mix(col, rgb("3a3634"), beak * 1.0)
        col = mix(col, rgb("ded9d0"), near(q, (0, g["y"] + .003, g["bk"] - .002), .0035, .0052))
        leg = (y < .040) * (not g["fly"])
        return mix(col, rgb("9c4a42"), leg * 1.0), 0
    if kind == "se":
        back = mix(np.tile(rgb("94704a"), (len(q), 1)), rgb("33261c"), sstep(.1, .6, np.sin(q[:, 0] * 800 + 5 * fbm(q * 70))) * .55 * sstep(.030, .020, ax))
        if part in ("duoi", "canh", "lcanh"):
            return mix(np.tile(rgb("6f5238"), (len(q), 1)), rgb("b08a5e"), (strands(q, (0, 0, 1), 500) > .6) * .6), 0
        col = mix(np.tile(rgb("b9ae9d"), (len(q), 1)), back, sstep(-.15, .25, n[:, 1] + .5 * sstep(.020, .030, ax)) * sstep(g["z"] + .000, g["z"] + .022, z))
        r = head
        hh = (z < g["z"] + .020) * (y > g["y"] - .030)
        col = mix(col, rgb("6b4029"), hh * sstep(g["y"] + .003, g["y"] + .007, y))
        col = mix(col, rgb("cfc8bb"), hh * sstep(g["y"] + .004, g["y"] - .001, y) * (ax > .008))
        col = mix(col, rgb("1f1a17"), near(q, (.024, g["y"] - .008, g["z"] + .001), .005, .008))
        col = mix(col, rgb("1f1a17"), hh * (ax < .010) * (y < g["y"] - .004) * (z < g["z"] - .012))
        col = mix(col, rgb("1f1a17"), near(q, tuple(g["e"]), .003, .007) * .8)
        col = mix(col * feather_noise(q, 130), rgb("2b2724"), beak * 1.0)
        leg = (y < .040) * (not g["fly"])
        return mix(col, rgb("b08a72"), leg * 1.0), 0
    if kind == "co":
        col = np.tile(rgb("e2e2de"), (len(q), 1)) * (0.90 + .12 * strands(q, (0, 0, 1), 260))[:, None]
        if part != "than":
            return col * .98, 0
        col = mix(col, rgb("c9c06a"), near(q, tuple(V(*g["e"]) + V(-.002, 0, -.008)), .006, .012) * .8)
        col = mix(col, rgb("24231f"), beak * 1.0)
        leg = (y < .30) * (np.abs(z) < .2) * (ax > .015) if not g["fly"] else z > .165
        col = mix(col, rgb("262522"), leg * 1.0)
        foot = (y < .012) if not g["fly"] else z > .395
        return mix(col, rgb("b9a53a"), foot * leg * 1.0), 0
    # diều hâu
    col = np.tile(rgb("5d4431"), (len(q), 1))
    if part == "lcanh":
        t = g["W"]
        col = mix(np.tile(rgb("4a3627"), (len(q), 1)), rgb("241b16"), sstep(.62, .80, ax / t))
        col = mix(col, rgb("a89a86"), sstep(.50, .56, ax / t) * sstep(.76, .66, ax / t) * .75)
        bar = np.sin(np.hypot(ax - .3 * t, z) * 150) > .3
        return mix(col, col * .6, bar * .5) * st((0, 0, 1), 260), 0
    if part == "duoi":
        return mix(np.tile(rgb("6a4c34"), (len(q), 1)), rgb("3a2a20"), (np.sin(z * 260) > .2) * .55) * st((0, 0, 1), 260), 0
    col = mix(col, rgb("8b7358"), sstep(-.13, -.17, z) * .8)
    col = mix(col, rgb("a07a50"), (noise(q * 90) > .6) * (np.abs(n[:, 1]) > .3) * .45)
    col = mix(col, rgb("2a211c"), beak * 1.0)
    return col * feather_noise(q, 45), 0


def egret():
    nb = dict(than=(0, .355, .03), co=(0, .395, -.060), co2=(0, .455, -.040), dau=(0, .555, -.085), duoi=(0, .335, .135),
              dui=(.026, .325, .035), goi=(.030, .270, .005), nguoi=(.030, .155, .035), ban=(.030, .008, .015))
    rig, s, X = bird_rig(nb), Shape(), (1, 0, 0)
    a = s.add
    a("than", (0, .360, -.045), (0, .345, .060), .050, .042, .03, [(X, .85)])
    a("than", (0, .345, .060), (0, .330, .150), .040, .015, .025, [(X, .8)])
    a("thanL", (.030, .368, -.030), (.022, .335, .130), .036, .012, .012, [(X, .45)])
    a("co", (0, .385, -.055), (0, .420, -.085), .030, .021, .025)
    a("co", (0, .420, -.085), (0, .455, -.045), .021, .0165, .015)
    a("co2", (0, .455, -.045), (0, .510, -.050), .0165, .0135, .012)
    a("co2", (0, .510, -.050), (0, .550, -.082), .0135, .0135, .012)
    a("dau", (0, .556, -.088), (0, .554, -.110), .0185, .0130, .012)
    a("dau", (0, .552, -.120), (0, .540, -.200), .0080, .0018, .006)
    bird_legs(s, nb, .0052, .048, .019)
    for i in range(5):
        x = .004 + .005 * i
        s.strip("duoi", [(x * .6, .336, .120), (x, .322, .165), (x * 1.2, .312, .200 - .003 * i)], [.016, .020, .010], (0, 1, .3), "duoi")
        s.strip("thanL", [(.036 - .002 * i, .355 - .010 * i, .040), (.026, .340 - .008 * i, .120), (.010, .322 - .004 * i, .185 - .012 * i)], [.022, .024, .008], (1, .5, .1), "canh")
    e = (.0130, .558, -.108)
    s.ball("dau", e, .0040, "mat")
    g = dict(y=.556, z=-.09, bk=-.122, e=V(*e), r=.0040, fly=False)
    clips = {"di": bird_walk(rig, 24, 1.15, .105, .070, .12, None, .8)}
    clips["chay"] = bird_walk(rig, 18, .55, .120, .080, .10)
    clips["dung"] = bird_still(rig, 40, 5.0, lambda t: ((0, 0, 0), {"co": ry(.25 * S(t)), "co2": rx(-.06 * S(t, 2)), "dau": ry(.45 * bump(t, .1, .4, .03) - .45 * bump(t, .55, .85, .03))}))

    def stab(t):
        d = bump(t, .10, .90, .10)
        j = bump(t, .42, .50, .02) + bump(t, .66, .74, .02)
        return (0, -.02 * d, 0), {"than": rx(-.35 * d - .30 * j), "co": rx(-.55 * d - .35 * j), "co2": rx(-.55 * d + .1 * j), "dau": rx(.25 * d)}
    clips["mo"] = bird_still(rig, 48, 4.2, stab)
    return dict(rig=rig, shape=s, res=.0028, size=.5, tau=.006, tris=(2600, 800, 220), tex=512, coats=("trang",), paint=lambda p, n, part, c: bird_paint("co", p, n, part, c, g), clips=clips, height=.58)


# ---------- chim đang bay ----------
def fly_bird(kind):
    """Cánh dang: cánh tay là khối dẹt, lông cánh là từng dải mỏng xoè quạt."""
    k, W, chord, sec, n1, n2 = {"bocau": (1.0, .33, .115, .20, 9, 8), "se": (.43, .27, .105, .11, 7, 6), "co": (1.0, .48, .185, .50, 9, 10), "dieu": (1.0, .73, .235, 1.0, 9, 11)}[kind]
    rig = Rig({"than": (None, (0, 0, 0)), "dau": ("than", V(0, .010, -.080 if kind != "dieu" else -.14) * k), "duoi": ("than", V(0, 0, .09 if kind != "dieu" else .16) * k),
               **{a + s: (pa + (s if pa != "than" else ""), V(x * W * m, .012, z * chord) * k) for s, m in (("L", 1), ("R", -1)) for a, pa, x, z in (("canh1", "than", .07, -.32), ("canh2", "canh1", .27, -.22), ("canh3", "canh2", .52, -.52))}})
    s, X, Y = Shape(), (1, 0, 0), (0, 1, 0)
    a = lambda bone, p, q, ra, rb, kk=.012, flat=(), cut=False: s.add(bone, V(*p) * k, V(*q) * k, ra * k, rb * k, kk * k, flat, cut)
    if kind in ("bocau", "se"):
        hd = 1.3 if kind == "se" else 1.0
        a("than", (0, 0, -.045), (0, -.002, .020), .044, .040, .02)
        a("than", (0, -.002, .02), (0, .002, .095), .036, .012, .02)
        a("dau", (0, .006, -.070), (0, .014, -.105), .032, .020 * hd, .015)
        y, z = .014, -.108
        a("dau", (0, y, z), (0, y, z - .006), .0185 * hd, .016 * hd, .01)
        bk = z - .006 - .013 * hd
        a("dau", (0, y - .002, bk), (0, y - .005, bk - .020), .0052, .0018, .003)
        e, r = V(.0145 * hd, y + .003, z - .006), .0036
        tl, tw, nt = .105, .020, 6
    elif kind == "co":
        a("than", (0, 0, -.070), (0, -.004, .050), .046, .040, .03)
        a("than", (0, -.004, .05), (0, 0, .140), .036, .014, .02)
        a("dau", (0, -.010, -.090), (0, -.022, -.150), .034, .026, .02)  # cổ gập chữ S khi bay
        a("dau", (0, -.022, -.150), (0, .018, -.145), .024, .017, .015)
        y, z = .022, -.172
        a("dau", (0, .020, -.150), (0, y, z - .010), .017, .0135, .01)
        bk = z - .020
        a("dau", (0, y - .002, bk), (0, y - .010, bk - .080), .0080, .0018, .006)
        a("duoiL", (.012, -.012, .110), (.012, -.012, .270), .010, .0048, .006)
        a("duoiL", (.012, -.012, .270), (.012, -.010, .395), .0055, .0045, .003)
        a("duoiL", (.012, -.010, .395), (.013, -.014, .450), .0055, .0025, .003)
        e, r = V(.0125, y + .003, z - .008), .0040
        tl, tw, nt = .085, .022, 5
    else:
        a("than", (0, 0, -.100), (0, -.004, .060), .058, .050, .03, [(Y, .92)])
        a("than", (0, -.004, .06), (0, .002, .170), .046, .018, .03, [(Y, .8)])
        a("dau", (0, .004, -.130), (0, .010, -.185), .046, .032, .025)
        y, z = .010, -.190
        a("dau", (0, y, z), (0, y, z - .014), .0310, .0250, .012)
        bk = z - .036
        a("dau", (0, y - .002, bk + .004), (0, y - .012, bk - .018), .0100, .0025, .006)
        e, r = V(.0225, y + .005, z - .014), .0056
        tl, tw, nt = .215, .040, 6
    for q in nt * [0]:
        pass
    root = .085 if kind != "dieu" else .135
    for i in range(nt):  # đuôi: xoè nhẹ; diều hâu chẻ cạn
        f = i / (nt - 1)
        an = {"dieu": .30, "co": .30}.get(kind, .24) * (f + .08)
        L = tl * (1 + (.16 * f if kind == "dieu" else -.10 * f))
        d = V(math.sin(an), -.02 * f, math.cos(an))
        o = V(.004 + .010 * f, .003 - .002 * f, root)
        s.strip("duoiL", [(o + d * L * u) * k for u in (0, .55, .92, 1.0)], [tw * .6 * k, tw * k, tw * .95 * k, tw * .45 * k], (0, 1, 0), "duoi")
    s.strips = [(("duoi" if b.startswith("duoi") else b), *rest) for b, *rest in s.strips]
    s.prims = [(("duoi" if pr[0].startswith("duoi") else pr[0]), *pr[1:]) for pr in s.prims]
    J = [V(.07, 0, -.32), V(.27, 0, -.22), V(.52, 0, -.52), V(.74, 0, -.30)]
    J = [V(j[0] * W, .012, j[2] * chord) for j in J]
    th = chord * .5
    fl = [(Y, .20)]
    a("thanL", J[0] * V(.4, 1, 1) + V(0, 0, .15 * chord), J[0] + V(0, 0, .12 * chord), th * .6, th * .70, .02, fl)
    a("canh1L", J[0] + V(0, 0, .12 * chord), J[1] + V(0, 0, .10 * chord), th * .72, th * .66, .012, fl)
    a("canh2L", J[1] + V(0, 0, .10 * chord), J[2] + V(0, 0, .20 * chord), th * .66, th * .46, .012, fl)
    a("canh3L", J[2] + V(0, 0, .14 * chord), J[3], th * .40, th * .14, .010, fl)
    s.prims = [((b if not b.startswith("than") else "than"), *rest) for b, *rest in s.prims]
    for i in range(n2):  # lông cánh thứ cấp, từ sát thân ra cổ tay
        f = i / (n2 - 1)
        x = lerp(.05, .53, f) * W
        o = V(x, .010 - .002 * f, lerp(-.10, -.30, sstep(.4, 1, f)) * chord)
        L = chord * lerp(.88, 1.02, f)
        an = .02 + .16 * f
        d = V(math.sin(an), -.03, math.cos(an))
        w = W * .50 / n2 * 1.75
        s.strip("canh1L" if f < .42 else "canh2L", [(o + d * L * u) * k for u in (0, .6, .93, 1.0)], [w * k, w * k, w * .85 * k, w * .3 * k], (0, 1, 0), "lcanh")
    finger = kind == "dieu"
    for i in range(n1):  # lông cánh sơ cấp, xoè từ cổ tay ra mút
        f = i / (n1 - 1)
        o = lerp(J[2], J[3], f * .85) + V(0, -.003 + .0006 * i, .02 * chord)
        an = lerp(.22, 1.36 if kind != "co" else 1.25, f ** .85)
        tipx = lerp(.70, 1.0, f ** .7) * W
        L = max((tipx - o[0]) / max(math.sin(an), .35), chord * .85) if f > .35 else chord * lerp(1.05, 1.5, f / .35)
        L = min(L, W * .52)
        d = V(math.sin(an), .02 * f, math.cos(an))
        w = lerp(W * .085, W * (.060 if finger else .070), f) * 1.25
        wd = [w * .8, w, w * (.50 if finger and f > .4 else .9), w * (.42 if finger and f > .4 else .65), w * .12]
        s.strip("canh3L", [(o + d * L * u) * k for u in (0, .45, .62 if finger else .75, .92, 1.0)], [q * k for q in wd], (0, 1, 0), "lcanh")
    s.ball("dau", e * k, r * k, "mat")
    g = dict(y=y, z=z, bk=bk, e=e, r=r, fly=True, W=W, tr=0)

    def flap(t, amp, up=.10):
        a_ = up + amp * math.cos(2 * math.pi * t)
        lag = math.cos(2 * math.pi * (t - .10))
        lag2 = math.cos(2 * math.pi * (t - .19))
        fold = max(0, math.sin(2 * math.pi * t)) * amp  # nâng cánh lên thì gập lại
        rot = {}
        for q, m in (("L", 1), ("R", -1)):
            rot["canh1" + q] = rz(m * a_) @ rx(-.25 * amp * math.sin(2 * math.pi * t))
            rot["canh2" + q] = rz(m * amp * (.30 * lag - .22)) @ ry(m * .35 * fold)
            rot["canh3" + q] = rz(m * amp * (.42 * lag2 - .15)) @ ry(-m * .75 * fold)
        return rig.frame((0, -.05 * W * k * amp * math.cos(2 * math.pi * t), 0), rot)

    def glide(t):
        rot = {}
        for q, m in (("L", 1), ("R", -1)):
            w = .02 * S(t)
            rot["canh1" + q] = rz(m * (.12 + w))
            rot["canh2" + q] = rz(m * -.05)
            rot["canh3" + q] = rz(m * (-.10 + w)) @ ry(-m * .10)
        rot["duoi"] = rz(.18 * S(t))
        rot["dau"] = ry(.25 * S(t, 1, .3)) @ rx(-.10)
        return rig.frame((0, 0, 0), rot)
    clips = {"bay": (loop(16, lambda t: flap(t, {"bocau": .85, "se": .95, "co": .62, "dieu": .50}[kind])), sec, 0), "luon": (loop(24, glide), 5.0, 0)}
    return dict(rig=rig, shape=s, res=(.0024 if kind != "dieu" else .0036) * k, size=.35 * k, tau=.008 * k, tris={"bocau": (1500, 500, 130), "se": (1100, 350, 90), "co": (1800, 550, 140), "dieu": (2200, 700, 170)}[kind],
                tex=512 if kind != "se" else 256, coats=("xam", "soi", "trang") if kind == "bocau" else ("mot",), paint=lambda p, n, part, c: bird_paint(kind, p / k, n, part, c, g), clips=clips, height=.2 * k)


SPECIES = {"cho": cho, "meo": meo, "khi": khi, "gatrong": lambda: chicken(True), "gamai": lambda: chicken(False), "bocau": lambda: perch_bird("bocau"), "se": lambda: perch_bird("se"), "co": egret,
           "bocau_bay": lambda: fly_bird("bocau"), "se_bay": lambda: fly_bird("se"), "co_bay": lambda: fly_bird("co"), "dieu_bay": lambda: fly_bird("dieu")}
