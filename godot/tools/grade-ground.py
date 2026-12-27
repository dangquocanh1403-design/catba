"""San nền: một mặt nền TRƠN DUY NHẤT cho đường, vỉa hè, quảng trường, nền nhà (người dùng 2026-12-24: "đường xá đừng cho
gập ghềnh lên nữa mà hãy cho phẳng lại"). Mọi thứ nằm trên đường (dải đường, vạch sơn, vỉa hè) lấy cao độ từ mặt này
nên không còn bậc ở ngã ba. Vị trí ngang không đổi; cao độ là ESTIMATED (DEM 30 m lẫn cả mái nhà, không phải số đo).

1. Giải chung cao độ mọi đường xe chạy: bám DEM nhưng phạt độ cong dọc đường, hai đường chạm/chồng nhau phải cùng
   cao độ, đường cạnh quảng trường bằng mặt quảng trường. Rồi tới lối đi bộ, với đường xe chạy giữ nguyên.
2. Mặt nền lưới 5 m: lòng đường + vỉa hè, quảng trường, nền nhà cố định; đất còn lại chuyển dần về mặt đất cũ.
Được gọi từ bake-roads.mjs (hình đường hiển thị đã bo góc)."""
import json, os, sys
import numpy as np
import scipy.sparse as sp
from scipy.sparse.linalg import spsolve
from scipy import ndimage
from shapely.geometry import Polygon, box
import shapely
from shapely import contains_xy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cat_co  # đường ven biển, vách đá Cát Cò
import tdp3  # tổ dân phố 3: nhà và ngõ trên dốc

here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
J = lambda n: json.load(open(os.path.join(here, n)))
roads = [r for r in json.load(open(sys.argv[1])) if len(r["points"]) > 1 and r["highway"] != "steps" and r["id"] not in cat_co.SKIP]
F = J("focus.json")
nx, nz, step, X0, ZT = F["nx"], F["nz"], F["step"], F["x0"], F["zTop"]
raw = np.fromfile(os.path.join(here, F["file"]), "<f4").reshape(nz, nx).astype(float)
gx, gz = np.meshgrid(X0 + np.arange(nx) * step, ZT - np.arange(nz) * step)
sea = np.isnan(raw)
near = ndimage.distance_transform_edt(sea, return_distances=False, return_indices=True)
h0 = raw[tuple(near)]  # biển: lấy cao độ bờ gần nhất
xf = J("xanh_features.json")
plaza = Polygon(xf["plaza"]["ring"])
LEVEL = float(xf["plaza"]["level"])
mem = xf["memorial"]
square = Polygon(J("focus_layers.json")["xanhSquare"]["plaza"]["polygon"]).buffer(0)
SQ_LEVEL = 2.1  # sân trung tâm Xanh Island (ESTIMATED): cùng mặt với đất lấn biển quanh đó
wet = np.zeros_like(sea)
for l in J("lakes.json")["lakes"]:
    wet |= contains_xy(Polygon(l["ring"], l.get("holes") or []).buffer(6), gx, gz)
nodata = sea | wet

# Đồng bằng ven kênh (người dùng: "đường bị nhảy lên cao nhiều quá"). DEM 30 m lấy lẫn vách núi và mái nhà nên Phố Cát Bà
# bị đội lên 8-15 m cạnh công viên 2 m, còn đất lấn biển Xanh Island lại ~0 m. Ảnh, video cho thấy đây là một mặt bằng
# phẳng sát kênh: đất lấn biển nâng lên 2 m, công viên 2,6 m, đường trục chạy cạnh kênh/công viên ngang quảng trường (3 m).
sand = np.fromfile(os.path.join(here, F["sandFile"]), "u1").reshape(nz, nx) > 0
shore = ndimage.distance_transform_edt(~(sea | sand)) * step
h0 = np.maximum(h0, np.where(sea | sand, h0, 2.0 * np.clip((shore - 5) / 20, 0, 1)))
from shapely.ops import unary_union  # noqa: E402
park = unary_union([Polygon(q) for q in xf["park"]["polygons"]])
h0[contains_xy(park, gx, gz) & (h0 > 1.5)] = 2.6
canal = Polygon(J("lakes.json")["lakes"][1]["ring"])
LOWLAND = unary_union([park, canal, plaza]).buffer(95).intersection(box(-1e4, -800, 1e4, 1e4))

# Chợ và sân trường (tools/landmarks.py): mỗi sân một mặt phẳng. DEM 30 m quanh đó lẫn mái nhà ba tầng nên đất bên cạnh
# được hạ xuống không cao hơn mặt sân + độ dốc nhẹ (ESTIMATED).
LM = J("landmarks.json") if os.path.exists(os.path.join(here, "landmarks.json")) else {"sites": [], "replaces": []}
for st in LM["sites"]:
    d = np.maximum(shapely.distance(Polygon(st["ring"]), shapely.points(gx, gz)), 0)
    slope, reach = st["cap"]
    h0 = np.minimum(h0, st["level"] + 0.3 + slope * d + 0.45 * np.maximum(d - reach, 0) ** 1.3)

SINK = 0.15      # lưới đất hạ dưới mặt đường bấy nhiêu (dải đường nằm trên)
DS = 4.0
SMOOTH = {"main": 65.0, "street": 45.0, "path": 14.0}  # m: chiều dài đặc trưng làm phẳng dọc đường


def bilinear(a, x, z):
    return ndimage.map_coordinates(a, [(ZT - np.asarray(z)) / step, (np.asarray(x) - X0) / step], order=1, mode="nearest")


def resample(points, halves, ds):
    p = np.asarray(points, float)
    keep = np.r_[True, np.hypot(*np.diff(p, axis=0).T) > 1e-6]
    p, hv = p[keep], np.asarray(halves, float)[keep]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    n = max(2, int(np.ceil(s[-1] / ds)) + 1)
    t = np.linspace(0, s[-1], n)
    return np.c_[np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])], np.interp(t, s, hv), s[-1] / (n - 1)


for r in roads:
    r["p"], r["h"], r["ds"] = resample(r["points"], r["halves"], DS)
    r["path"] = r["kind"] == "path"


def solve(group, fixed):
    """Giải lặp: DEM 30 m hay lẫn mái nhà, tán cây, vách núi nên điểm DEM cao hơn mặt đường được tin ít hơn điểm thấp."""
    for _ in range(8):
        ties = solve_once(group, fixed)
        for r in group:  # đoạn dốc gắt: kéo thẳng thêm để dốc đều cả đoạn, không dồn vào một chỗ
            g = np.abs(np.diff(r["y"])).max() / r["ds"]
            if not r["path"] and g > 0.14:
                r["stiff"] = min(r.get("stiff", 1.0) * (g / 0.12), 30.0)
    return ties


def solve_once(group, fixed):
    """Bình phương tối thiểu cao độ của `group`; `fixed` = đường đã có cao độ r["y"]."""
    off, n = {}, 0
    for r in group:
        off[r["id"]] = n
        n += len(r["p"])
    I, K, V, B = [], [], [], []
    m = 0

    def row(cols, vals, b, w):
        nonlocal m
        for c, v in zip(cols, vals):
            I.append(m); K.append(c); V.append(v * w)
        B.append(b * w)
        m += 1

    for r in group:
        o, y0 = off[r["id"]], bilinear(h0, *r["p"].T)
        bad = bilinear(nodata.astype(float), *r["p"].T) > 0.3
        L = SMOOTH["path" if r["path"] else ("main" if r["kind"] == "main" else "street")]
        w2 = r.get("stiff", 1.0) * L ** 2 / r["ds"] ** 2
        k = len(y0)
        if r["kind"] == "main" or r["highway"] in ("secondary", "tertiary", "primary"):
            low = contains_xy(LOWLAND, *r["p"].T)
            y0 = np.where(low, LEVEL, y0)
        else:
            low = np.zeros(k, bool)
        for i in range(k):
            high = "y" in r and y0[i] > r["y"][i] + 0.5
            row([o + i], [1], y0[i], 0.02 if bad[i] else 6.0 if low[i] else 0.7 if high else 1.0)
            if 0 < i < k - 1:
                row([o + i - 1, o + i, o + i + 1], [1, -2, 1], 0, w2)
        for way, x, z, y, w in cat_co.PINS + LM.get("pins", []):
            if way == r["id"]:
                row([o + int(np.hypot(*(r["p"] - (x, z)).T).argmin())], [1], y, w)
        if not r["path"]:
            d = np.array([plaza.distance(q) for q in map(P, r["p"])]) - r["h"]
            for i in np.flatnonzero(d < 9):
                row([o + i], [1], LEVEL, 30)
            d = np.array([square.distance(q) for q in map(P, r["p"])]) - r["h"]
            for i in np.flatnonzero(d < 3):
                row([o + i], [1], SQ_LEVEL, 30)
    # Hai way nối tiếp nhau gần thẳng hàng: độ dốc liên tục qua điểm nối.
    ends = {}
    for r in group:
        k, o = len(r["p"]), off[r["id"]]
        for e, i, j in ((0, 0, 1), (1, k - 1, k - 2)):
            q = r["p"][i]
            v = r["p"][j] - q
            ends.setdefault((round(q[0], 1), round(q[1], 1)), []).append((o + i, o + j, v / np.linalg.norm(v), r))
    for lst in ends.values():
        for a in range(len(lst)):
            for b in range(a):
                A, C = lst[a], lst[b]
                if A[3] is not C[3] and A[2] @ C[2] < -0.7:
                    L = SMOOTH["path" if A[3]["path"] else "street"]
                    row([A[1], A[0], C[0], C[1]], [1, -1, -1, 1], 0, L ** 2 / DS ** 2)
    # Đường chạm / chồng / chạy sát nhau: cùng cao độ.
    ties = 0
    others = [(r, off[r["id"]]) for r in group] + [(r, None) for r in fixed]
    boxes = {id(r): (r["p"].min(0) - 14, r["p"].max(0) + 14) for r, _ in others}
    for r in group:
        o, lo, hi = off[r["id"]], r["p"].min(0), r["p"].max(0)
        for q, oq in others:
            bl, bh = boxes[id(q)]
            if q is r or (bl > hi).any() or (bh < lo).any():
                continue
            a, b = q["p"][:-1], q["p"][1:]
            ab = b - a
            t = np.clip(((r["p"][:, None] - a) * ab).sum(2) / (ab ** 2).sum(1), 0, 1)
            d = np.hypot(*np.moveaxis(r["p"][:, None] - (a + ab * t[..., None]), 2, 0))
            j = d.argmin(1)
            ar = np.arange(len(j))
            tt = t[ar, j]
            gap = d[ar, j] - r["h"] - (q["h"][j] * (1 - tt) + q["h"][j + 1] * tt)
            if "y" in r and "y" in q:  # hai bậc sườn khác nhau chạy sát nhau: không phải một mặt đường
                yq = q["y"][j] * (1 - tt) + q["y"][j + 1] * tt
                gap = np.where((gap > 0.3) & (np.abs(yq - r["y"]) > 3), 99, gap)
            for i in np.flatnonzero(gap < 6):
                w = 60.0 * (1 if gap[i] < 1 else np.exp(-(gap[i] - 1)))
                if oq is None:
                    row([o + i], [1], q["y"][j[i]] * (1 - tt[i]) + q["y"][j[i] + 1] * tt[i], w)
                else:
                    row([o + i, oq + j[i], oq + j[i] + 1], [1, tt[i] - 1, -tt[i]], 0, w)
                ties += 1
    A = sp.csr_matrix((V, (I, K)), (m, n))
    y = spsolve((A.T @ A).tocsc(), A.T @ np.array(B))
    for r in group:
        r["y"] = np.maximum(y[off[r["id"]]:off[r["id"]] + len(r["p"])], 0.35)
    return ties


from shapely.geometry import Point as P  # noqa: E402

veh = [r for r in roads if not r["path"]]
paths = [r for r in roads if r["path"]]
print("Ràng buộc cùng cao độ:", solve(veh, []), "(đường xe),", solve(paths, veh), "(lối đi)")

# ---------- Mặt nền trên lưới 5 m ----------
cover = np.full(raw.shape, np.inf)      # khoảng cách tới mép dải đường gần nhất
num, den = np.zeros(raw.shape), np.zeros(raw.shape)
lvl_v, dist_v = np.zeros(raw.shape), np.full(raw.shape, np.inf)  # đường xe gần nhất (cho nền nhà)
for group in (veh, paths):
    n2, d2 = np.zeros(raw.shape), np.zeros(raw.shape)
    for r in group:
        margin = r["h"] + (r["sidewalk"] if not r["path"] else 0)
        reach = margin.max() + 32
        for i in range(len(r["p"]) - 1):
            a, b = r["p"][i], r["p"][i + 1]
            i0, i1 = np.clip([int((min(a[0], b[0]) - reach - X0) / step), int((max(a[0], b[0]) + reach - X0) / step) + 2], 0, nx)
            j0, j1 = np.clip([int((ZT - max(a[1], b[1]) - reach) / step), int((ZT - min(a[1], b[1]) + reach) / step) + 2], 0, nz)
            s = np.s_[j0:j1, i0:i1]
            ab = b - a
            t = np.clip(((gx[s] - a[0]) * ab[0] + (gz[s] - a[1]) * ab[1]) / (ab @ ab), 0, 1)
            d = np.hypot(gx[s] - a[0] - ab[0] * t, gz[s] - a[1] - ab[1] * t) - (margin[i] * (1 - t) + margin[i + 1] * t)
            y = r["y"][i] * (1 - t) + r["y"][i + 1] * t
            if group is veh:
                q = d < dist_v[s]
                dist_v[s] = np.where(q, d, dist_v[s]); lvl_v[s] = np.where(q, y, lvl_v[s])
            core = d < (6.5 if group is veh else 3.8)
            w = np.where(core, 1 / (np.maximum(d, 0) + 0.4) ** 3, 0)
            n2[s] += w * y; d2[s] += w
            cover[s] = np.minimum(cover[s], d)
    new = (d2 > 0) & (den == 0)
    num[new], den[new] = n2[new], d2[new]
G = np.where(den > 0, num / np.maximum(den, 1e-12), np.nan)
fixed = den > 0
sq = contains_xy(plaza.buffer(4), gx, gz) | (np.hypot(gx - mem["center"][0], gz - mem["center"][1]) < 11)
G[sq] = LEVEL
sq2 = contains_xy(square.buffer(4), gx, gz)
G[sq2] = SQ_LEVEL
sq |= sq2
for st in LM["sites"]:
    m = contains_xy(Polygon(st["ring"]), gx, gz) & (cover > 0.8)
    G[m] = st["level"]
    if "core" in st:  # sân cao hơn phố, có tường chắn: viền sân để thấp ngang phố, mặt lát của sân che phía trên
        G[m & ~contains_xy(Polygon(st["core"]), gx, gz)] = st["edge"]
    sq |= m
fixed |= sq
# Trong lòng đường làm mịn thêm trên lưới để chỗ nhiều đường gặp nhau không gợn.
for _ in range(3):
    v = np.where(fixed, G, 0)
    k = np.array([[1, 2, 1], [2, 4, 2], [1, 2, 1]], float)
    sm = ndimage.convolve(v, k) / np.maximum(ndimage.convolve(fixed.astype(float), k), 1e-9)
    G = np.where(fixed & ~sq, sm, G)
road_node = fixed.copy()


def spread(fix, val, ell):
    """Độ chênh (mặt mới - mặt đất cũ) tắt dần ra ngoài vùng cố định theo chiều dài `ell` (phương trình Helmholtz)."""
    n = nx * nz
    idx = np.arange(n).reshape(nz, nx)
    c = (step / ell) ** 2
    c = np.broadcast_to(c, raw.shape).ravel()
    e = np.r_[idx[:, :-1].ravel(), idx[:-1].ravel()]
    f = np.r_[idx[:, 1:].ravel(), idx[1:].ravel()]
    W = sp.coo_matrix((np.ones(len(e)), (e, f)), (n, n))
    W = (W + W.T).tocsr()
    A = sp.diags(np.asarray(W.sum(1)).ravel() + c) - W
    fx = fix.ravel().copy()
    border = np.zeros(raw.shape, bool); border[[0, -1]] = True; border[:, [0, -1]] = True
    d = np.where(fix, val - h0, 0.0).ravel()
    fx |= border.ravel(); d[border.ravel()] = 0
    fr = ~fx
    x = d.copy()
    x[fr] = spsolve(A[fr][:, fr].tocsc(), -(A[fr][:, fx] @ d[fx]), permc_spec="MMD_AT_PLUS_A")
    return x.reshape(raw.shape) + h0


ell = np.full(raw.shape, 11.0)
for poly in xf["park"]["polygons"]:
    ell[contains_xy(Polygon(poly).buffer(4), gx, gz)] = 60.0  # công viên: theo mặt đường, không theo gợn DEM
G1 = spread(fixed, G, ell)

# Nền nhà phẳng: nhà sát đường (<= 14 m) ngang mặt đường trước nhà, nhà khác ngang mặt đất trung bình tại chỗ.
hidden = set(J("hidden_lock.json")["ground"] if os.path.exists(os.path.join(here, "hidden_lock.json")) else J("hidden_buildings.json")["ids"])
fixes = J("building_fixes.json") if os.path.exists(os.path.join(here, "building_fixes.json")) else {"hide": [], "rings": {}}
hidden |= set(fixes["hide"]) | cat_co.OWN | set(LM["replaces"])
pn, pd_ = np.zeros(raw.shape), np.zeros(raw.shape)
pads = lowered = 0
levels = {}
inside_min = np.full(raw.shape, np.inf)
for b in J("focus_layers.json")["buildings"] + J("imagery_buildings.json")["buildings"]:
    if b["id"] in hidden:
        continue
    poly = Polygon(fixes["rings"].get(b["id"]) or b["polygons"][0][0]).buffer(0)
    if poly.is_empty:
        continue
    pad = poly.buffer(7.2)  # đủ để mọi ô lưới chạm nhà đều phẳng
    x1, z1, x2, z2 = pad.bounds
    i0, i1 = np.clip([int((x1 - X0) / step), int((x2 - X0) / step) + 2], 0, nx)
    j0, j1 = np.clip([int((ZT - z2) / step), int((ZT - z1) / step) + 2], 0, nz)
    s = np.s_[j0:j1, i0:i1]
    m = contains_xy(pad, gx[s], gz[s])
    if not m.any():
        continue
    dv = np.where(m, dist_v[s], np.inf)
    y = float(np.mean(G1[s][m]))
    k = np.unravel_index(dv.argmin(), dv.shape)
    if dv[k] < 12 and abs(lvl_v[s][k] - y) < 25:
        y = float(lvl_v[s][k])
        lowered += 1
    y = cat_co.LEVELS.get(b["id"], y)
    ins = contains_xy(poly.buffer(1.0), gx[s], gz[s])
    d_h = np.maximum(shapely.distance(poly, shapely.points(gx[s], gz[s])), 0)
    w = np.where(m, np.where(ins, 1.0, 0.3 / (1 + d_h) ** 2), 0)
    pn[s] += w * y; pd_[s] += w
    levels[b["id"]] = round(y, 2)
    inside_min[s] = np.where(ins, np.minimum(inside_min[s], y), inside_min[s])
    pads += 1
hp = (pd_ > 0) & ~road_node & ~nodata
G[hp] = np.minimum(pn[hp] / pd_[hp], inside_min[hp])
fixed |= hp
G2 = spread(fixed, G, ell)
G2 = np.where(nodata & ~road_node, G2, np.maximum(G2, np.minimum(h0, 0.05)))

G2, near_coast, sand5 = cat_co.refine(F, G2, road_node | hp, sea, SINK, sand)
if os.path.exists(os.path.join(here, "tdp3.json")):
    G2 = tdp3.refine(F, G2, veh, LM)
sand5.astype("u1").tofile(os.path.join(here, "focus_sand_graded.u8"))
terr = G2 - np.where((cover < 1.0) & road_node, SINK, 0)
strip = Polygon(xf["road_gap"]["ring"]).buffer(3)
terr[contains_xy(strip, gx, gz)] = G2[contains_xy(strip, gx, gz)] - SINK
terr[sea & ~near_coast] = np.nan
terr.astype("<f4").tofile(os.path.join(here, "focus_graded.f32"))
G2.astype("<f4").tofile(os.path.join(here, "ground_surface.f32"))

json.dump({"status": "Cao độ nền nhà ESTIMATED: ngang mặt đường trước nhà nếu cách đường <= 14 m, không thì ngang mặt đất tại chỗ", "levels": levels}, open(os.path.join(here, "building_levels.json"), "w"), ensure_ascii=False)

prof, rep = {}, []
for r in roads:
    p, _, ds = resample(r["points"], r["halves"], 2.5)
    y = bilinear(G2, *p.T)
    prof[r["id"]] = [[round(a, 2), round(b, 2), round(c, 3)] for (a, b), c in zip(p, y)]
    if not r["path"] and len(y) > 8:
        g = np.gradient(ndimage.uniform_filter1d(y, 3), ds)
        rep.append((np.abs(g).max(), np.abs(np.diff(g)).max() / ds, r["id"], np.abs(y - bilinear(h0, *p.T)).max()))
json.dump(prof, open(os.path.join(here, "road_profiles.json"), "w"))
rep = np.array([(a, b, d) for a, b, _, d in rep])
print(f"Nền nhà: {pads} ({lowered} ngang mặt đường). Dốc dọc đường xe: tối đa {rep[:,0].max():.1%}, trung vị {np.median(rep[:,0]):.1%}; "
      f"đào/đắp tối đa {rep[:,2].max():.1f} m, trung vị {np.median(rep[:,2]):.1f} m")
