"""Bước 4a: hình xăm. (1) characters/tattoos/*.webp: mẫu hình nền trong suốt; (2) characters/{male,female}/vung_xam.bin: bản đồ trải da của từng vị trí
(uv da -> tọa độ mét trên mặt da) để một mẫu dán được ở mọi vị trí và luôn dính vào da.
    python3 make_tattoos.py [--zones] [--art]
Hình gốc: game-icons.net (CC BY 3.0, npm @iconify-json/game-icons ở /tmp/gi), chữ: font OFL (npm @fontsource, /tmp/fo); hoa văn, vòng, kín tay: tự vẽ."""
import sys, math, subprocess
from kit import *
from make_base import prepare, BODY, PEOPLE
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
OUT = GODOT + "/characters/tattoos/"
ICON = os.environ.get("NV_ICONS", "/tmp/gi/package/icons.json")
FONT = os.environ.get("NV_FONTS", "/tmp/fo")

# ---------- bản đồ trải da ----------
ZONES = [("tay_trai", "Tay trái"), ("tay_phai", "Tay phải"), ("vai_trai", "Vai trái"), ("vai_phai", "Vai phải"), ("nguc", "Ngực"), ("bung", "Bụng"),
         ("lung", "Lưng"), ("co", "Cổ"), ("chan_trai", "Chân trái"), ("chan_phai", "Chân phải")]
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
UP = np.array([0, 1, 0])

def limb(P, pts, out):  # trải ống quanh đường gấp khúc pts; trả về góc, bán kính, độ cao dọc trục (+ về phía gốc chi)
    seg = [(pts[i], pts[i + 1]) for i in range(len(pts) - 1)]
    best, res, s0 = np.full(len(P), 1e9), np.zeros((len(P), 3)), 0
    tot = sum(np.linalg.norm(b - a) for a, b in seg)
    for k, (a, b) in enumerate(seg):
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        t = (P - a) @ d
        tc = np.clip(t, 0 if k else -1, L if k < len(seg) - 1 else 9)
        q = P - a - tc[:, None] * d
        r = np.linalg.norm(q, axis=1)
        o = unit(out - d * (out @ d))
        s = np.cross(UP, o)
        s = unit(s - d * (s @ d))
        ang = np.arctan2(q @ s, q @ o)
        m = r < best
        best[m] = r[m]
        res[m] = np.stack([ang, r, tot * .5 - (s0 + tc)], 1)[m]
        s0 += L
    return res

def zones(sex):
    g, _, _ = prepare(sex)
    vi, uv, tri = BODY
    p, n = g[vi], None
    J = {b: joints(PEOPLE[sex][0])[i] for i, b in enumerate(BONES)}
    w = BW[vi]
    W_ = lambda *b: sum(w[:, [i for i, x in enumerate(BONES) if x.startswith(c)]].sum(1) for c in b)
    nn = normals(g, np.asarray(vi)[tri])[vi]
    out = {}
    def add(name, a, sel, wrap=False):  # a: (N, 3) = (góc hoặc mét ngang, bán kính hoặc 1, dọc)
        ok = sel[tri].all(1)
        t = tri[ok]
        c = a[t].copy()
        if wrap:
            c[:, :, 0] -= 2 * np.pi * np.round((c[:, :, 0] - c[:, :1, 0]) / (2 * np.pi))
            m = c[:, :, 0].mean(1)
            c[:, :, 0] -= (2 * np.pi * np.round(m / (2 * np.pi)))[:, None]
        q = np.stack([uv[t][..., 0], 1 - uv[t][..., 1]], -1)
        out[name] = np.concatenate([q, c], -1).reshape(-1, 5).astype(np.float32)
    for s, k, sx in (("trai", "l", 1), ("phai", "r", -1)):
        o = np.array([sx, .25, .15])
        add("tay_" + s, limb(p, [J["upperarm_" + k], J["lowerarm_" + k], J["hand_" + k]], o), W_("upperarm_" + k, "lowerarm_" + k, "hand_" + k) > .5, True)
        add("chan_" + s, limb(p, [J["thigh_" + k], J["calf_" + k], J["foot_" + k]], np.array([sx, 0, .35])), W_("thigh_" + k, "calf_" + k) > .6, True)
        # bả vai: trải phẳng quanh đỉnh cơ delta
        d = unit(np.array([sx * .86, .20, .46]))
        c = J["upperarm_" + k] + np.array([0, -.022, 0])
        q = unit(p - c)
        th = np.arccos(np.clip(q @ d, -1, 1))
        e1 = unit(np.cross(UP, d))
        e2 = np.cross(d, e1)
        az = np.arctan2(q @ e2, q @ e1)
        rr = np.linalg.norm(p - c, axis=1)
        a = np.stack([th * np.cos(az) * rr, np.ones(len(p)), th * np.sin(az) * rr], 1)
        add("vai_" + s, a, (th < 1.6) & (rr < .13) & (W_("upperarm_" + k, "clavicle_" + k, "spine_03") > .6))
    sp3, pel = J["spine_03"], J["pelvis"]
    def slab(front):  # mặt trước / sau: đo theo cung ngang quanh sống lưng
        cz = np.interp(p[:, 1], [pel[1], sp3[1], J["neck_01"][1]], [pel[2], sp3[2] + .02, J["neck_01"][2]])
        x, z = p[:, 0], (p[:, 2] - cz) * front
        ang = np.arctan2(x * front, z + .06)
        return np.stack([ang * np.hypot(x, z + .06), np.ones(len(p)), p[:, 1]], 1), ang
    arm = W_("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky") < .5
    a, ang = slab(1)
    top = J["upperarm_l"][1]
    a1 = a.copy(); a1[:, 2] -= top - .085
    front = (nn[:, 2] > -.1) & arm & (np.abs(ang) < 1.5)
    add("nguc", a1, front & (p[:, 1] > top - .30) & (p[:, 1] < J["neck_01"][1] + .03))
    a2 = a.copy(); a2[:, 2] -= J["spine_01"][1] + .035
    add("bung", a2, front & (p[:, 1] < top - .13) & (p[:, 1] > pel[1] - .10))
    b, ang = slab(-1)
    b[:, 2] -= (top + pel[1]) / 2 + .03
    add("lung", b, (nn[:, 2] < .1) & arm & (np.abs(ang) < 1.5) & (p[:, 1] > pel[1] - .08) & (p[:, 1] < J["neck_01"][1] + .05))
    nk = limb(p, [J["head"] + np.array([0, .02, 0]), J["neck_01"] - np.array([0, .03, 0])], unit(np.array([.75, 0, .66])))
    add("co", nk, (nk[:, 1] < .10) & (W_("neck", "head", "spine_03", "clavicle") > .7) & (p[:, 1] > J["neck_01"][1] - .035), True)
    path = f"{GODOT}/characters/{'male' if sex == 'nam' else 'female'}/vung_xam.bin"
    head, blob, at = {}, b"", 0
    for z, _ in ZONES:
        head[z] = [at, len(out[z])]
        at += len(out[z])
        blob += out[z].tobytes()
        lo, hi = out[z][:, 2:].min(0), out[z][:, 2:].max(0)
        print(sex, z, len(out[z]) // 3, "tam giác", lo.round(2), hi.round(2))
    h = json.dumps(head).encode()
    h += b" " * (-len(h) % 4)
    open(path, "wb").write(struct.pack("<I", len(h)) + h + blob)

# ---------- mẫu hình ----------
ANY = ["tay", "vai", "nguc", "bung", "lung", "co", "chan"]
D = []  # (mã, tên, kiểu, dữ liệu, rộng m, tỉ lệ cao/rộng, vị trí hợp, màu)
def icon(i, ten, name, w, where=ANY, col=None):
    D.append(dict(id=i, ten=ten, icon=name, rong=w, ti_le=1.0, noi=where, col=col))
def svg(i, ten, body, w, vw, vh, where=ANY, vong=0, col=None, shade=True):
    D.append(dict(id=i, ten=ten, svg=body, rong=w, vw=vw, vh=vh, ti_le=vh / vw, noi=where, vong=vong, col=col, shade=shade))

icon("rong", "Rồng", "sea-dragon", .13)
icon("song_long", "Song long", "double-dragon", .16)
icon("dau_rong", "Đầu rồng", "spiked-dragon-head", .10)
icon("ho", "Hổ", "tiger-head", .11)
icon("su_tu", "Sư tử", "lion", .11)
icon("soi", "Sói hú", "wolf-howl", .11)
icon("dai_bang", "Đại bàng", "eagle-emblem", .16)
icon("qua", "Quạ", "raven", .10)
icon("en", "Chim én", "swallow", .07)
icon("oni", "Mặt nạ quỷ", "oni", .11)
icon("samurai", "Mũ võ sĩ", "samurai-helmet", .11)
icon("so", "Đầu lâu", "skull-crossed-bones", .10)
icon("so_lua", "Đầu lâu lửa", "burning-skull", .10)
icon("hoa_hong", "Hoa hồng", "rose", .09, col=("8c1420", "2c5a30"))
icon("dao_hoa", "Dao và hoa hồng", "dagger-rose", .12)
icon("sen", "Hoa sen", "lotus", .09)
icon("sen_mau", "Hoa ly", "lotus-flower", .10, col=("b03a5e", "b03a5e"))
icon("chuon", "Chuồn chuồn", "dragonfly", .07)
icon("ran", "Rắn", "snake", .10)
icon("bo_cap", "Bọ cạp", "scorpion", .09)
icon("nhen", "Nhện", "long-legged-spider", .08)
icon("mang_nhen", "Mạng nhện", "spider-web", .12)
icon("bach_tuoc", "Bạch tuộc", "octopus", .13)
icon("rua", "Rùa biển", "sea-turtle", .10)
icon("cang", "Mỏ neo", "anchor", .08)
icon("la_ban", "La bàn", "compass", .09)
icon("song", "Sóng biển", "big-wave", .11, col=("1d3f63", "1d3f63"))
icon("mat_troi", "Mặt trời", "sun", .10)
icon("trang", "Trăng và chim", "falcon-moon", .10)
icon("canh_tim", "Trái tim có cánh", "heart-wings", .12, col=("8c1420", "8c1420"))
icon("long_vu", "Lông vũ", "feather", .09)
icon("vuong_mien", "Vương miện", "queen-crown", .06)
icon("mat_na", "Mặt nạ thổ dân", "tribal-mask", .10)
icon("canh", "Đôi cánh", "feathered-wing", .15)

def text(i, ten, s, font, size, w, where=ANY):
    vw = 1000
    svg(i, ten, f'<text x="{vw / 2}" y="235" text-anchor="middle" font-family="{font}" font-size="{size}">{s}</text>', w, vw, 340, where, shade=False)
text("chu_catba", "Chữ Cát Bà", "Cát Bà", "Dancing", 300, .12)
text("chu_giadinh", "Chữ Gia Đình", "Gia Đình", "Dancing", 260, .14)
text("chu_me", "Chữ Mẹ", "Mẹ", "Dancing", 300, .10)
text("chu_tudo", "Chữ Tự Do", "Tự Do", "Dancing", 280, .12)
text("chu_family", "Chữ Family cổ", "Family", "Gothic", 270, .13)
text("chu_warrior", "Chữ Warrior cổ", "Warrior", "Gothic", 250, .15)

R = lambda n: n * math.pi / 180
def petal(r0, r1, w, a):  # một cánh hoa quanh tâm 500,500
    p = lambda r, t: (500 + r * math.cos(a + t), 500 + r * math.sin(a + t))
    x0, y0 = p(r0, 0); x1, y1 = p(r1, 0)
    c1 = p((r0 + r1) * .5, w); c2 = p((r0 + r1) * .5, -w)
    return f'M{x0:.1f},{y0:.1f} Q{c1[0]:.1f},{c1[1]:.1f} {x1:.1f},{y1:.1f} Q{c2[0]:.1f},{c2[1]:.1f} {x0:.1f},{y0:.1f}Z'
def mandala(n=16):
    s = '<g fill="none" stroke="#000" stroke-width="7">'
    for r0, r1, w, k, off in ((40, 150, .32, n // 2, 0), (110, 250, .20, n, .5), (200, 350, .19, n, 0), (300, 470, .12, n, .5)):
        for i in range(k):
            a = (i + off) * 2 * math.pi / k
            s += f'<path d="{petal(r0, r1, w, a)}"/>'
            s += f'<path fill="#000" stroke="none" d="{petal(r0 + (r1 - r0) * .35, r1 - (r1 - r0) * .15, w * .45, a)}"/>'
    for r in (38, 105, 262, 296, 480):
        s += f'<circle cx="500" cy="500" r="{r}"/>'
    for i in range(n * 4):
        a = i * math.pi / n / 2
        s += f'<circle cx="{500 + 279 * math.cos(a):.1f}" cy="{500 + 279 * math.sin(a):.1f}" r="7" fill="#000" stroke="none"/>'
    for i in range(n):
        a = i * 2 * math.pi / n
        s += f'<circle cx="{500 + 420 * math.cos(a):.1f}" cy="{500 + 420 * math.sin(a):.1f}" r="11" fill="#000" stroke="none"/>'
    return s + '<circle cx="500" cy="500" r="18" fill="#000"/></g>'
svg("mandala", "Mandala", mandala(16), .13, 1000, 1000, shade=False)
svg("mandala_lon", "Mandala lớn", mandala(24), .26, 1000, 1000, ["lung", "nguc", "bung"], shade=False)

# hoa văn đảo Thái Bình Dương: các dải lặp theo chiều ngang (w=1000), xếp chồng
def band(kind, y, h, n):
    s, st = "", 1000 / n
    for i in range(n):
        x = i * st
        if kind == "tam_giac":
            s += f'<path d="M{x},{y + h} L{x + st / 2},{y} L{x + st},{y + h}Z"/>'
        elif kind == "rang":
            s += f'<path d="M{x},{y} L{x + st / 2},{y + h * .92} L{x + st},{y}Z"/>'
        elif kind == "thoi":
            s += f'<path fill-rule="evenodd" d="M{x},{y + h / 2} L{x + st / 2},{y} L{x + st},{y + h / 2} L{x + st / 2},{y + h}Z M{x + st * .22},{y + h / 2} L{x + st / 2},{y + h * .78} L{x + st * .78},{y + h / 2} L{x + st / 2},{y + h * .22}Z"/><circle cx="{x + st / 2}" cy="{y + h / 2}" r="{h * .10}"/>'
        elif kind == "mui_giao":
            s += f'<path d="M{x},{y + h} L{x + st * .5},{y + h * .45} L{x + st},{y + h} L{x + st},{y + h * .55} L{x + st * .5},{y} L{x},{y + h * .55}Z"/>'
        elif kind == "song":
            cx, cy, r = x + st * .5, y + h * .55, min(st, h) * .40
            s += f'<path fill="none" stroke="#000" stroke-width="{h * .13}" d="M{x},{y + h * .93} Q{x + st * .1},{cy - r} {cx},{cy - r} A{r},{r} 0 1 1 {cx - r * .7},{cy + r * .5} A{r * .55},{r * .55} 0 1 1 {cx + r * .3},{cy}"/><path d="M{x},{y + h * .87} H{x + st} V{y + h} H{x}Z"/>'
        elif kind == "vach":
            s += f'<path d="M{x + st * .12},{y} h{st * .5} l{st * .2},{h} h{-st * .5}Z"/>'
        elif kind == "mat":
            s += f'<path fill-rule="evenodd" d="M{x},{y + h / 2} Q{x + st / 2},{y - h * .4} {x + st},{y + h / 2} Q{x + st / 2},{y + h * 1.4} {x},{y + h / 2}Z M{x + st * .2},{y + h / 2} Q{x + st / 2},{y + h * 1.0} {x + st * .8},{y + h / 2} Q{x + st / 2},{y} {x + st * .2},{y + h / 2}Z"/><circle cx="{x + st / 2}" cy="{y + h / 2}" r="{h * .14}"/>'
    return s
line = lambda y, h: f'<rect x="0" y="{y}" width="1000" height="{h}"/>'
def stack(rows):
    s, y = "", 0
    for k, h, n in rows:
        s += line(y, h) if k == "ke" else band(k, y, h, n) if k else ""
        y += h
    return s, y
b1, h1 = stack([("ke", 14, 0), ("", 12, 0), ("tam_giac", 70, 16), ("ke", 12, 0), ("", 10, 0), ("song", 110, 8), ("", 10, 0), ("ke", 12, 0), ("rang", 70, 16), ("", 12, 0), ("ke", 14, 0)])
svg("vong_dao", "Vòng hoa văn đảo", b1, 0, 1000, h1, ["tay", "chan"], vong=1, shade=False)
b2, h2 = stack([("ke", 16, 0), ("", 14, 0), ("thoi", 110, 9), ("", 14, 0), ("ke", 16, 0)])
svg("vong_thoi", "Vòng hình thoi", b2, 0, 1000, h2, ["tay", "chan"], vong=1, shade=False)
b3, h3 = stack([("ke", 60, 0), ("", 40, 0), ("ke", 24, 0)])
svg("vong_den", "Vòng đen", b3, 0, 1000, h3, ["tay", "chan"], vong=1, shade=False)
wire = "".join(f'<path fill="none" stroke="#000" stroke-width="13" d="M{x},100 q50,-60 100,0 t100,0 M{x},100 q50,60 100,0 t100,0"/><path d="M{x + 88},100 l-18,-88 l26,62 l26,-62 l-10,88 l10,88 l-26,-62 l-26,62z"/>' for x in range(0, 1000, 200))
svg("day_gai", "Dây thép gai", wire, 0, 1000, 200, ["tay", "chan", "co"], vong=1, shade=False)
import random
_r = random.Random(5)
KINDS = [("tam_giac", 60, 18), ("song", 115, 8), ("mui_giao", 85, 12), ("thoi", 105, 9), ("rang", 60, 18), ("mat", 90, 8), ("vach", 55, 26)]
rows, last = [], None
while sum(r[1] for r in rows) < 1750:
    k = _r.choice([x for x in KINDS if x is not last]); last = k
    rows += [k, ("", 9, 0), ("ke", _r.choice([12, 18, 40]), 0), ("", 9, 0)]
bs, hs = stack(rows[:-1])
svg("kin_dao", "Kín tay hoa văn đảo", bs, 0, 1000, hs, ["tay", "chan"], vong=1, shade=False)

def art():
    os.makedirs(OUT, exist_ok=True)
    ic = json.load(open(ICON))["icons"]
    font = lambda n, d, f: f"@font-face{{font-family:{n};src:url(file://{f}){d}}}"
    import glob
    ff = {}
    for f in glob.glob(FONT + "/*/package/files/*-400-normal.woff2"):
        ff[os.path.basename(f)] = f
    css = "".join(f"@font-face{{font-family:Dancing;src:url(file://{ff[f'dancing-script-{s}-400-normal.woff2']});{u}}}" for s, u in (("latin", ""), ("vietnamese", "unicode-range:U+0102-0103,U+0110-0111,U+0128-0129,U+0168-0169,U+01A0-01A1,U+01AF-01B0,U+0300-0301,U+0303-0304,U+0308-0309,U+0323,U+0329,U+1EA0-1EF9,U+20AB;")))
    css += f"@font-face{{font-family:Gothic;src:url(file://{ff['unifrakturmaguntia-latin-400-normal.woff2']})}}"
    tmp = "/tmp/xam"
    os.makedirs(tmp, exist_ok=True)
    cells = ""
    for d in D:
        if "icon" in d:
            d["px"] = (512, 512)
            cells += f'<div id="{d["id"]}" style="width:512px;height:512px"><svg width="512" height="512" viewBox="-14 -14 540 540" color="#000">{ic[d["icon"]]["body"]}</svg></div>'
        else:
            w = 1024 if d["vong"] else 768
            h = max(int(round(w * d["vh"] / d["vw"])), 16)
            d["px"] = (w, h)
            pad = "" if d["vong"] else ""
            cells += f'<div id="{d["id"]}" style="width:{w}px;height:{h}px"><svg width="{w}" height="{h}" viewBox="0 0 {d["vw"]} {d["vh"]}" preserveAspectRatio="none">{d["svg"]}</svg></div>'
    open(tmp + "/a.html", "w").write(f"<meta charset=utf8><style>{css}body{{margin:0;background:transparent}}</style>{cells}")
    open(tmp + "/s.js", "w").write("""const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1100,height:900}});await p.goto('file:///tmp/xam/a.html');await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(300);
for(const id of await p.$$eval('body>div',a=>a.map(x=>x.id))) await (await p.$('#'+id)).screenshot({path:'/tmp/xam/'+id+'.png',omitBackground:true});await b.close()})()""")
    subprocess.run(["node", tmp + "/s.js"], check=True)
    rng = np.random.default_rng(1)
    out = []
    for d in D:
        a = np.asarray(Image.open(f"{tmp}/{d['id']}.png").convert("RGBA")).astype(np.float32)[..., 3] / 255
        H, W_ = a.shape
        ink = np.ones(a.shape + (3,), np.float32) * np.array([.020, .026, .032])
        al = a.copy()
        if d.get("shade", True):  # đổ bóng kiểu kim xăm: viền đậm, trong lòng nhạt dần có chấm
            e = distance_transform_edt(a > .5)
            yy = np.linspace(0, 1, H)[:, None]
            cloud = gaussian_filter(rng.random(a.shape), 26)
            cloud = (cloud - cloud.min()) / np.ptp(cloud)
            inner = np.clip((e - 2.5) / 9, 0, 1)
            tone = 1 - inner * np.clip(.18 + .55 * cloud + .22 * (1 - yy), 0, .74)
            tone = tone * (1 - inner * .22 * (rng.random(a.shape) - .5))
            al = a * tone
            if d["col"]:
                c0, c1 = (np.array([int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)]) ** 2.2 for c in d["col"])
                mix = np.clip((yy - .52) / .06, 0, 1)[..., None]
                ink = ink * (1 - inner[..., None] * .93) + (c0 * (1 - mix) + c1 * mix) * inner[..., None] * .93
                al = a * np.maximum(tone, .72)
        al = gaussian_filter(al, .7) * .93  # mực loang nhẹ vào da
        if not d.get("vong"):
            al[[0, -1]] = 0; al[:, [0, -1]] = 0
        rgb = np.clip(ink, 0, 1) ** (1 / 2.2)
        Image.fromarray((np.dstack([rgb, al]) * 255).astype(np.uint8)).save(OUT + d["id"] + ".webp", quality=88, exact=True, method=5)
        out.append({"id": d["id"], "ten": d["ten"], "anh": f"tattoos/{d['id']}.webp", "rong": d["rong"], "ti_le": round(H / W_, 4), "noi": d["noi"], "vong": d.get("vong", 0)})
    import catalog
    catalog.add("hinh_xam", out)
    catalog.add("vung_xam", [{"id": z, "ten": t} for z, t in ZONES])
    print(len(out), "mẫu xăm")

if __name__ == "__main__":
    if "--art" in sys.argv or len(sys.argv) == 1:
        art()
    if "--zones" in sys.argv or len(sys.argv) == 1:
        for s in ("nam", "nu"):
            zones(s)
