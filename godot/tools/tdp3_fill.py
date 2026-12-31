#!/usr/bin/env python3
"""Tổ dân phố 3, đợt bổ sung v79: nhà ở cuối ngõ phía tây (way/636702273) và cụm nhà trên dốc phía sau.

  python3 tools/tdp3_fill.py     (trong godot/, vài giây, chạy lại không đổi thêm). Chạy sau cùng, sau mọi lần bake lại mặt đất; rồi `godot --headless --import`.

VERIFIED theo ảnh Esri World Imagery z18: vị trí, hướng, cỡ, kiểu và màu mái của cụm phía tây; mái đỏ cam ngay cuối ngõ (khoảng 5,5 x 8 m).
ESTIMATED: số tầng, cao độ sàn (DEM 30 m), mặt tiền; hẻm cụt 3,4 m và căn nhà cuối hẻm (chỗ DEM tạo thành vách đá, ảnh chỉ thấy mái liền nhau).
Sửa: tdp3_ground.json, tdp3_fine.*, tdp3_cells.u8, landmarks.json (rings), paved.png.
Lưới 5 m (ground_surface.f32) không sửa: terrain.gd lấy nút 5 m trong khung tổ 3 thẳng từ tdp3_fine.f32 lúc nạp.
Bản gốc của các phần bị sửa nằm ở tools/tdp3_fill_base.npz: khi data/ còn dấu "fill" thì trả về gốc rồi mới làm lại."""
import json, os, sys
import numpy as np
import scipy.sparse as sp
import shapely
from PIL import Image
from scipy import ndimage
from scipy.sparse.linalg import spsolve
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tdp3

D, J = tdp3.D, tdp3.J
P_ = lambda n: os.path.join(D, n)
BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tdp3_fill_base.npz")

# ---- cuối ngõ: gốc E = điểm cuối tim ngõ, d đi tiếp vào trong, n sang phía bắc ----
E = np.array((-543.96, 644.86))
DIR = np.array((-0.9938, 0.1110)); NOR = np.array((0.1110, 0.9938))
at = lambda s, n: tuple(E + DIR * s + NOR * n)
# tên: (s0, s1, n0, n1, tầng, mái, màu)
END = {"x.0": (2.3, 8.8, -1.15, 5.3, 2, "t", "#a9694f"),     # mái đỏ cam thấy trên ảnh ở đúng cuối ngõ
       "x.1": (5.6, 9.3, -4.55, -1.32, 3, "f", "#b9b7ae")}   # nhà ống cuối hẻm cụt
W14_CUT = 5.0                                               # m: nhà trắng w6.14 lùi mặt đông, nhường chỗ cho hai căn trên
PAINT = {"x.0": "d5e0cf", "x.1": "ecd6c8"}                   # màu tường (TRANG TRÍ), để không trùng nhà vàng cạnh đó
ALLEY = [at(-1.0, -2.35), at(5.3, -2.95)]                     # tim hẻm cụt
ALLEY_W = 3.0

# ---- cụm phía tây: ba góc mái đọc trên ảnh (m, khung game), tầng, mái, màu ----
WEST = {
    "x.10": ((-583.9, 666.7), (-571.7, 661.9), (-578.9, 652.8), 2, "s", "#6f93a8"),   # mái tôn xanh xám lớn; ngõ trong map đi sát hơn ảnh nên chỉ còn khoảng 1/3
    "x.12": ((-579.7, 647.2), (-563.6, 650.6), (-563.6, 643.4), 2, "s", "#a79c86"),   # mái dài màu be giữa hai dãy đã có
    "x.24": ((-575.0, 666.7), (-570.6, 666.1), (-571.1, 661.7), 1, "s", "#c4d6cb"),
    "x.30": ((-563.3, 627.2), (-557.0, 627.2), (-557.0, 617.8), 1, "s", "#3f5a9c"),   # mái tôn xanh lam phía tây nam
}


def load():
    g = J("tdp3_ground.json")
    sh, cs = (g["nz"], g["nx"]), (g["nj"], g["ni"])
    A = {"H": np.fromfile(P_("tdp3_fine.f32"), "<f4").reshape(sh), "U": np.fromfile(P_("tdp3_fine.u8"), "u1").reshape(*sh, 3),
         "C": np.fromfile(P_("tdp3_cells.u8"), "u1").reshape(cs), "P": np.array(Image.open(P_("paved.png")))}
    pv = J("paved.json")
    pw = (slice(int((pv["north"] - 700) / 2), int((pv["north"] - 605) / 2)), slice(int((-598 - pv["west"]) / 2), int((-530 - pv["west"]) / 2)))
    cut = {"H": slice(None), "U": slice(None), "C": slice(None), "P": pw}
    LM = J("landmarks.json")
    if "fill" in g:
        z = np.load(BASE)
        for k in A:
            A[k][cut[k]] = z[k]
        g = json.loads(str(z["json"]))
        old = {r["id"]: r["ring"] for r in g["houses"]}
        LM["rings"] = [dict(r, ring=old.get(r["id"], r["ring"])) for r in LM["rings"] if not r["id"].startswith("tdp3/x.")]
    else:
        np.savez_compressed(BASE, json=json.dumps(g, ensure_ascii=False), **{k: A[k][cut[k]] for k in A})
    return g, A, pv, LM


def main():
    g, A, pv, LM = load()
    H = A["H"].astype(float)
    T = J("tdp3.json")
    r, x0, zt, SUB = g["step"], g["x0"], g["zTop"], g["sub"]
    houses = g["houses"]
    by = {h["id"]: h for h in houses}
    samp = lambda M, x, z: float(ndimage.map_coordinates(M, [[(zt - z) / r], [(x - x0) / r]], order=1, mode="nearest")[0])
    lanes = [(k, LineString([p[:2] for p in l["p"]]), l["w"] / 2) for k, l in g["lanes"].items()]
    lane_u = unary_union([ls.buffer(w) for _, ls, w in lanes])
    alley = LineString(ALLEY)
    H0 = H.copy()

    # ---- nhà cũ phải đổi ----
    a, b, c, d = map(np.array, by["tdp3/w6.14"]["ring"])   # 0-1 là mặt đông
    v = (d - a) / np.linalg.norm(d - a)
    by["tdp3/w6.14"]["ring"] = [[round(float(q), 2) for q in p] for p in (a + v * W14_CUT, b + v * W14_CUT, c, d)]
    # ---- nhà mới ----
    new = []
    for k, (s0, s1, n0, n1, fl, roof, col) in END.items():
        new.append({"id": "tdp3/" + k, "ring": [at(s0, n0), at(s0, n1), at(s1, n1), at(s1, n0)], "floors": fl, "roof": roof, "color": col, "paint": PAINT[k]})
    solid = [Polygon(h["ring"]) for h in houses] + [Polygon(p) for p in T["around"]] + [Polygon(h["ring"]) for h in new] + [alley.buffer(ALLEY_W / 2, cap_style="flat")]
    for k, (p, q, e, fl, roof, col) in WEST.items():
        p, q, e = map(np.array, (p, q, e))
        u = (q - p) / np.linalg.norm(q - p)
        m = np.array((-u[1], u[0]))
        t = (e - p) @ m
        h = tdp3.House(k, [p, q, q + m * t, p + m * t], fl, roof)
        # Ô chữ nhật lớn nhất trong khung mái mà không đè ngõ, không chạm nhà khác (dò trên lưới 0,2 m).
        bad = unary_union([lane_u.buffer(tdp3.GAP_LANE)] + [z_.buffer(tdp3.GAP_HOUSE + 0.05, join_style="mitre") for z_ in solid] + [Point(*q_["p"]).buffer(0.5) for q_ in g["poles"]])
        ns, nt = int((h.e0[1] - h.e0[0]) / 0.2), int((h.e0[3] - h.e0[2]) / 0.2)
        ii, jj = np.meshgrid(np.arange(ns), np.arange(nt))
        cell = [h.o + h.u * (h.e0[0] + (i_ + .5) * 0.2) + h.n * (h.e0[2] + (j_ + .5) * 0.2) for j_, i_ in zip(jj.ravel(), ii.ravel())]
        I = np.pad(np.cumsum(np.cumsum((shapely.distance(bad, shapely.points(cell)) < 0.14).reshape(nt, ns), 0), 1), ((1, 0), (1, 0)))
        best = (0,)
        for j_ in range(nt):
            for l_ in range(j_ + 13, nt + 1):
                empty = I[l_] - I[j_]
                for i_ in range(ns):
                    k_ = int(np.searchsorted(empty, empty[i_], side="right")) - 1
                    if k_ - i_ >= 13 and (k_ - i_) * (l_ - j_) > best[0]:
                        best = ((k_ - i_) * (l_ - j_), i_, k_, j_, l_)
        if best[0]:
            h.e = [h.e0[0] + best[1] * 0.2, h.e0[0] + best[2] * 0.2, h.e0[2] + best[3] * 0.2, h.e0[2] + best[4] * 0.2]
        full = (h.e0[1] - h.e0[0]) * (h.e0[3] - h.e0[2])
        if not best[0] or h.area() < 0.3 * full:
            print("bỏ", k, "còn %.0f %%" % (100 * h.area() / full))
            continue
        solid.append(h.poly())
        new.append({"id": "tdp3/" + k, "ring": h.ring(), "floors": fl, "roof": roof, "color": col})
        print(k, "còn %.0f %%" % (100 * h.area() / full))
    for h in new:
        h["ring"] = [[round(float(p[0]), 2), round(float(p[1]), 2)] for p in h["ring"]]

    # ---- mặt tiền: tính lại cho nhà mới và nhà sát bên; nhà khác giữ nguyên ----
    allh = houses + new
    trial = [{k: h[k] for k in ("id", "ring", "floors", "roof", "color")} for h in allh]
    tdp3.faces(trial, lanes + [("tdp3/905", alley, ALLEY_W / 2)], [Polygon(p) for p in T["around"]])
    trial = {h["id"]: h for h in trial}
    fresh = {h["id"] for h in new} | {"tdp3/w6.14", "tdp3/w6.16"}
    zone = unary_union([Polygon(h["ring"]) for h in new] + [Polygon(by["tdp3/w6.14"]["ring"])])
    for h in allh:
        t = trial[h["id"]]
        if h["id"] in fresh:
            for k in ("front", "lane", "setback", "free", "open", "gap", "balcony", "yard", "door", "laneY"):
                h.pop(k, None)
            h.update({k: t[k] for k in ("front", "lane", "setback", "free", "open", "gap", "balcony", "yard") if k in t})
        elif Polygon(h["ring"]).distance(zone) < 13:
            h["open"], h["gap"] = t["open"], t["gap"]
            h["balcony"] = min(h["balcony"], t["balcony"]) if h["front"] == t["front"] else h["balcony"]
    by = {h["id"]: h for h in allh}
    for k, setback in (("tdp3/x.0", 1.0), ("tdp3/x.1", 0.5)):  # nhìn thẳng dọc ngõ, tia vuông góc không cắt tim ngõ
        h = by[k]
        h.update({"front": 0, "lane": "way/636702273:0" if k.endswith("x.0") else "tdp3/905", "setback": setback, "balcony": 0.8 if k.endswith("x.0") else 0.5})
        h.pop("free", None); h.pop("yard", None)
    h = by["tdp3/w6.14"]                                   # quay cửa sang sân phía bắc
    h.pop("lane", None); h.pop("setback", None); h.pop("yard", None)
    h.update({"front": 1, "free": h["open"][1], "balcony": 0.8})

    # ---- cao độ sàn ----
    y_end = float(g["lanes"]["way/636702273:0"]["p"][0][2])
    nat = ndimage.gaussian_filter(H0, 2.0 / r)
    for h in allh:
        if h["id"] not in fresh or h["id"] == "tdp3/w6.14":
            continue
        R = [np.array(p) for p in h["ring"]]
        k, c = h["front"], sum(R) / 4
        e0, e1 = R[k], R[(k + 1) % 4]
        if h["id"] in ("tdp3/x.0", "tdp3/x.1", "tdp3/w6.16"):
            h["y"], h["door"], h["laneY"] = round(y_end + 0.14 + (0.05 if h["id"] == "tdp3/x.1" else 0), 2), 0.5, [y_end, y_end]
        elif "lane" in h and h["setback"] < 9:
            nrm = (e0 + e1) / 2 - c
            nrm /= np.linalg.norm(nrm)
            s = max(h["setback"], 0.3) + 0.4
            q0, q1 = (samp(H0, *(e + nrm * s)) for e in (e0, e1))
            f = 0.31 if q0 >= q1 else 0.69
            yd = q0 * (1 - f) + q1 * f
            slack = 0.10 + 0.22 * max(h["setback"] - 1.2, 0)
            h["y"] = round(yd + float(np.clip(samp(nat, *c) - yd, -slack, slack)) + tdp3.FLOOR, 2)
            h["door"], h["laneY"] = f, [round(q0, 2), round(q1, 2)]
        else:
            m = (e0 + e1) / 2
            nrm = (m - c) / np.linalg.norm(m - c)
            h["y"] = round(0.4 * samp(nat, *c) + 0.6 * samp(nat, *(m + nrm)) + 0.2, 2)

    # ---- ô mịn thêm ở mép tây ----
    C, sh = A["C"], H.shape
    built_new = unary_union([Polygon(by[k]["ring"]) for k in fresh])
    for j in range(1, C.shape[0] - 1):
        for i in range(1, C.shape[1] - 1):
            if not C[j, i] and box(x0 + i * 5, zt - j * 5 - 5, x0 + i * 5 + 5, zt - j * 5).distance(built_new) < 3.5:
                C[j, i] = 1
    big = np.kron(C, np.ones((SUB, SUB), int))
    node = np.zeros(sh, int)
    for dj in (0, 1):
        for di in (0, 1):
            node[dj:sh[0] - 1 + dj, di:sh[1] - 1 + di] += big
    inner = node == 4

    # ---- mặt đất ----
    gx, gz = np.meshgrid(x0 + np.arange(sh[1]) * r, zt - np.arange(sh[0]) * r)
    pts = shapely.points(gx, gz)
    keep_poly = [h for h in houses if h["id"] not in fresh]
    kept_u = unary_union([Polygon(h["ring"]) for h in keep_poly] + [Polygon(p) for p in T["around"]])
    alley_a = alley.buffer(ALLEY_W / 2 + 0.6, cap_style="square").difference(lane_u)
    free = inner & (shapely.distance(unary_union([built_new, alley_a]), pts) < 7) & (shapely.distance(lane_u, pts) > 1.15) & (shapely.distance(kept_u, pts) > 0.9)
    val, known = H.copy(), ~free
    cap, low, trust = np.full(sh, np.inf), np.full(sh, -np.inf), np.full(sh, 0.03)
    others = [Polygon(h["ring"]) for h in allh]
    for h in keep_poly:                                    # tường nhà cũ: đất không vùi quá 1,7 m, móng không lộ quá 3 m
        p = Polygon(h["ring"])
        if p.distance(built_new) < 9:
            m = shapely.distance(p, pts) < 1.5
            cap[m] = np.minimum(cap[m], h["y"] + 1.7)
            low[m] = np.maximum(low[m], h["y"] - 3.0)
    pad = np.zeros(sh, bool)
    for k in fresh:
        h = by[k]
        p = Polygon(h["ring"])
        R = [np.array(q) for q in h["ring"]]
        e0, e1 = R[h["front"]], R[(h["front"] + 1) % 4]
        nrm = (e0 + e1) / 2 - sum(R) / 4
        nrm /= np.linalg.norm(nrm)
        ins = shapely.contains_xy(p.buffer(0.05), gx, gz) & free
        out = min(max(h.get("setback", h.get("free", 2.0)) - 0.9, 0.0), 1.6)
        front = shapely.contains_xy(Polygon([e0 - nrm * 1.5, e1 - nrm * 1.5, e1 + nrm * out, e0 + nrm * out]), gx, gz) & free
        m = ins | front
        for q in others:
            if q.distance(p) > 0.01:
                m &= ~shapely.contains_xy(q.buffer(0.05), gx, gz)
        val[m] = h["y"] - 0.13
        known |= m
        pad |= m
        m = (shapely.distance(p, pts) < 1.5) & ~ins
        cap[m] = np.minimum(cap[m], h["y"] + 1.7)
        low[m] = np.maximum(low[m], h["y"] - 3.0)
    m = shapely.contains_xy(alley_a, gx, gz) & free        # hẻm cụt: phẳng, ngang cuối ngõ
    val[m] = y_end
    known |= m
    apron = shapely.contains_xy(Polygon([at(-1.2, -3.6), at(-1.2, 1.9), at(2.4, 5.2), at(2.4, -3.6)]), gx, gz) & free & ~known  # khoảng trước hai căn
    val[apron] = y_end
    known |= apron
    # Tường chắn đá thay cho vách đất ở hai bên sân cuối ngõ: đất trước tường phẳng, sau tường theo sườn.
    ra, rb, rc = by["tdp3/w6.16"]["ring"], by["tdp3/x.1"]["ring"], by["tdp3/x.0"]["ring"]
    w9 = by["tdp3/w6.9"]["ring"]
    stone = [[ra[2], rb[0]], [rc[1], w9[3]]]
    court = unary_union([Polygon([ra[1], ra[2], rb[0], rb[1], rc[0]]), Polygon([rc[0], rc[1], w9[3], at(-1.2, 0.0)])]).buffer(0.0)
    m = shapely.contains_xy(court.buffer(1.35), gx, gz) & inner & (shapely.distance(lane_u, pts) > 1.15) & (shapely.distance(kept_u, pts) > 0.05) & ~pad
    val[m] = y_end
    known |= m
    low = np.minimum(low, cap)
    idx = np.arange(gx.size).reshape(sh)
    e, f = np.r_[idx[:, :-1].ravel(), idx[:-1].ravel()], np.r_[idx[:, 1:].ravel(), idx[1:].ravel()]
    W = sp.coo_matrix((np.ones(len(e)), (e, f)), (gx.size,) * 2)
    W = (W + W.T).tocsr()
    M = (sp.diags(np.asarray(W.sum(1)).ravel() + trust.ravel()) - W).tocsr()
    S = val
    for _ in range(8):
        fr = ~known.ravel()
        h_ = val.ravel().copy()
        h_[fr] = spsolve(M[fr][:, fr].tocsc(), (trust * H0).ravel()[fr] - M[fr][:, ~fr] @ h_[~fr])
        S = h_.reshape(sh)
        over, under = ~known & (S > cap + 0.01), ~known & (S < low - 0.01)
        if not (over | under).any():
            break
        known = known | over | under
        val = np.where(over, cap, np.where(under, low, val))
    H = S
    for k in fresh:                                        # nhà trong, đất nền thấp hơn sàn
        m = shapely.contains_xy(Polygon(by[k]["ring"]).buffer(-0.05), gx, gz) & free
        H[m] = np.minimum(H[m], by[k]["y"] - 0.13)

    changed = np.abs(H - H0) > 1e-4
    gy, gx_ = np.gradient(H, r)
    slope = np.hypot(gx_, gy)
    d_h = shapely.distance(unary_union([Polygon(h["ring"]) for h in allh]), pts)
    near = shapely.distance(unary_union([built_new, alley_a]), pts) < 7
    rock = np.clip((slope - 1.1) / 0.6, 0, 1) * (d_h > 0.6) * inner * (shapely.distance(lane_u, pts) > 1.15)
    A["U"][..., 0][near] = (rock[near] * 255).astype("u1")
    A["U"][..., 2][near & (d_h < 1.6)] = 255
    A["U"][..., 2][shapely.contains_xy(alley_a, gx, gz)] = 255
    dG = (H - H0)[::SUB, ::SUB]
    H.astype("<f4").tofile(P_("tdp3_fine.f32"))
    A["U"].tofile(P_("tdp3_fine.u8")); C.tofile(P_("tdp3_cells.u8"))

    # ---- cây: bỏ cây đứng trong nhà mới, tán không đè mái ----
    clear = unary_union([built_new, alley_a])
    trees = []
    for x, z, rad in g["trees"]:
        dist = clear.distance(Point(x, z))
        if dist < 1.0:
            continue
        rad = min(rad, round(dist + 0.35, 2))
        if rad >= 1.1:
            trees.append([x, z, rad])
    print("cây bỏ:", len(g["trees"]) - len(trees))

    # ---- lát xi măng quanh nhà mới ----
    ph, pw = A["P"].shape[:2]
    px, pz = np.meshgrid(pv["west"] + (np.arange(pw) + .5) * 2, pv["north"] - (np.arange(ph) + .5) * 2)
    s = (slice(int((pv["north"] - 700) / 2), int((pv["north"] - 605) / 2)), slice(int((-598 - pv["west"]) / 2), int((-530 - pv["west"]) / 2)))
    dist = shapely.distance(clear, shapely.points(px[s], pz[s]))
    A["P"][..., 1][s] = np.maximum(A["P"][..., 1][s], (np.clip((5.6 - dist) / 2.4, 0, 1) * 255).astype("u1"))
    A["P"][..., 2][s] = np.where(dist < 8, 255, A["P"][..., 2][s])
    Image.fromarray(A["P"]).save(P_("paved.png"), optimize=True)

    line = [np.array(alley.interpolate(t).coords[0]) for t in np.linspace(0.0, alley.length, 4)]
    g["lanes"]["tdp3/905"] = {"w": ALLEY_W, "p": [[round(float(p[0]), 2), round(float(p[1]), 2), y_end] for p in line]}
    g["houses"], g["trees"] = allh, trees
    for w in stone:                                        # cao tới mặt đất sau tường
        p, q = np.array(w[0]), np.array(w[1])
        nn = np.array((-(q - p)[1], (q - p)[0])) / np.linalg.norm(q - p)
        top = max(samp(H, *(p + (q - p) * t + nn * sd * k)) for t in (0, .5, 1) for sd in (1, -1) for k in (0.8, 1.4, 2.0))
        top = min(top + 0.35, y_end + 6.0)
        g["walls"] = g["walls"] + [{"kind": "stone", "lane": "tdp3/905", "side": 1, "pts": [[*map(float, w[0]), y_end, round(top, 2)], [*map(float, w[1]), y_end, round(top, 2)]]}]
        print("tường chắn", w, round(top - y_end, 1), "m")
    g["fill"] = "tools/tdp3_fill.py"
    json.dump(g, open(P_("tdp3_ground.json"), "w"), ensure_ascii=False)
    LM["rings"] = [dict(q, ring=by[q["id"]]["ring"]) if q["id"] == "tdp3/w6.14" else q for q in LM["rings"]] + [{"id": h["id"], "ring": h["ring"]} for h in new]
    json.dump(LM, open(P_("landmarks.json"), "w"), ensure_ascii=False)

    poly = [Polygon(h["ring"]) for h in allh]
    t = shapely.STRtree(poly)
    over = sum(1 for i, p in enumerate(poly) for j in t.query(p) if j > i and p.intersection(poly[j]).area > 0.001)
    hit = sum(p.intersects(lane_u) for p in poly)
    print(f"{len(new)} nhà mới, {len(allh)} nhà; chồng nhau {over}, chạm ngõ {hit}; đất đổi {int(changed.sum())} nút, xa nhất {np.abs(H - H0).max():.1f} m; đỉnh 5 m đổi {int((np.abs(dG) > 1e-4).sum())}")
    for h in new + [by["tdp3/w6.14"], by["tdp3/w6.16"]]:
        print(h["id"], h["floors"], "tầng sàn", h["y"], "mặt", h["front"], h.get("lane"), h.get("setback", h.get("free")), "ban công", h["balcony"], "hở", h["gap"])


main()
