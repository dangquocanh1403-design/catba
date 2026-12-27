# Sửa footprint nhà KHI HIỂN THỊ để không nhà nào cắt vào nhà khác hay lấn lòng đường (người dùng 2026-12-24:
# "đừng để các tòa nhà bị mắc vào nhau hay đường xá bị lỗi"). Dữ liệu OSM gốc giữ nguyên.
#  - Hai nhà chồng nhau: nhà có tên > nhà OSM > nhà lớn được giữ; nhà còn lại bị cắt bỏ phần nằm trong nhà lớn (nhà sát vách dùng chung tường là bình thường).
#    Còn lại < 25 % diện tích (gần như trùng, thường là bản vẽ trùng trong OSM) thì ẩn nhà nhỏ.
#  - Hai nhà lệch hướng nhau (> 8°) mà dính/sát nhau: nhà ít ưu tiên thu lại thành chữ nhật nhỏ hơn, hở 1,3 m.
#  - Nhà lấn lòng đường xe chạy (hình đường hiển thị, nửa bề rộng + 0,3 m), lối đi bộ, bậc thang, mặt hồ: cắt bỏ phần lấn.
# Chạy sau bake-roads.mjs: python3 godot/tools/fix-buildings.py -> godot/data/building_fixes.json
# Cần: pip install shapely
import json, math, os
import numpy as np
from shapely import contains_xy
from shapely.affinity import rotate
from shapely.geometry import Polygon, LineString, MultiPolygon, box
from shapely.ops import unary_union
from shapely.strtree import STRtree
from shapely.validation import make_valid

here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
L = json.load(open(os.path.join(here, "focus_layers.json")))
prof = json.load(open(os.path.join(here, "road_profiles.json")))
hidden_path = os.path.join(here, "hidden_buildings.json")
lock_path = os.path.join(here, "hidden_lock.json")  # danh sách đã chốt, xem grade-ground.py
hidden = set(json.load(open(lock_path))["fix"]) if os.path.exists(lock_path) else set(json.load(open(hidden_path))["ids"]) if os.path.exists(hidden_path) else set()

def largest(g):
    g = make_valid(g)
    if isinstance(g, Polygon):
        return g
    polys = [p for p in getattr(g, "geoms", []) if isinstance(p, (Polygon, MultiPolygon))]
    flat = []
    for p in polys:
        flat += list(p.geoms) if isinstance(p, MultiPolygon) else [p]
    return max(flat, key=lambda p: p.area) if flat else Polygon()

extra_path = os.path.join(here, "imagery_buildings.json")
extra = json.load(open(extra_path))["buildings"] if os.path.exists(extra_path) else []
B = [b for b in L["buildings"] + extra if b["id"] not in hidden]
geo = {b["id"]: largest(Polygon(b["polygons"][0][0])) for b in B}
orig = {k: v.area for k, v in geo.items()}

# 1) Đường xe chạy (hình hiển thị).
roads = []
for r in L["roads"]:
    if r["kind"] == "path" or r["highway"] in ("steps", "track"):
        continue
    pts = [(p[0], p[1]) for p in prof.get(r["id"], [])] or [tuple(p) for p in r["points"]]
    if len(pts) >= 2:
        roads.append(LineString(pts).buffer(float(r["width"]) / 2 + 0.3, cap_style=1, join_style=1))
# Lối đi bộ, bậc thang (đúng bề rộng) và mặt hồ cũng không được nằm dưới nhà.
for r in L["roads"]:
    if r["kind"] == "path" or r["highway"] == "steps":
        pts = [(p[0], p[1]) for p in prof.get(r["id"], [])] or [tuple(p) for p in r["points"]]
        if len(pts) >= 2:
            roads.append(LineString(pts).buffer(float(r["width"]) / 2 + 0.1, cap_style=2, join_style=1))
lakes_path = os.path.join(here, "lakes.json")
if os.path.exists(lakes_path):
    for l in json.load(open(lakes_path))["lakes"]:
        roads.append(make_valid(Polygon(l["ring"])))
road_union = unary_union(roads)

# 2) Nhà chồng nhau: lớn giữ nguyên, nhỏ bị cắt.
# Ưu tiên giữ: nhà có tên, rồi nhà OSM (Overture hay vẽ trùng), rồi nhà lớn.
names = {b["id"]: bool(b.get("name")) for b in B}
order = sorted(geo, key=lambda k: (not names[k], not k.startswith("way/"), -geo[k].area))
fixed = {}
placed = []
tree_geoms = []
CLEAR = 1.3   # m: hai nhà lệch hướng nhau phải hở ít nhất chừng này (nhà cùng hướng được sát vách như nhà phố)
SKEW = 8.0    # độ


def frame(g):
    """Trục dài của nhà (radian) theo hình chữ nhật bao nhỏ nhất."""
    c = list(g.minimum_rotated_rectangle.exterior.coords)
    e = max((c[0], c[1]), (c[1], c[2]), key=lambda q: math.dist(*q))
    return math.atan2(e[1][1] - e[0][1], e[1][0] - e[0][0])


def skew(a, b):
    d = abs(math.degrees(a - b)) % 90
    return min(d, 90 - d)


def largest_rect(g, bad, th):
    """Hình chữ nhật lớn nhất cùng hướng nhà, nằm trong g và ngoài `bad` (lưới 0,4 m): nhà thu lại chứ không bị cắt vát."""
    C = 0.4
    h = rotate(g, -math.degrees(th), origin=(0, 0)).buffer(0.05)
    k = rotate(bad, -math.degrees(th), origin=(0, 0))
    x0, y0, x1, y1 = h.bounds
    nx, ny = int((x1 - x0) / C), int((y1 - y0) / C)
    if nx < 3 or ny < 3:
        return Polygon()
    px, py = np.meshgrid(x0 + (np.arange(nx) + 0.5) * C, y0 + (np.arange(ny) + 0.5) * C)
    free = contains_xy(h, px, py) & ~contains_xy(k.buffer(C * 0.7), px, py)
    up, best = np.zeros(nx, int), (0, None)
    for j in range(ny):
        up = np.where(free[j], up + 1, 0)
        st = []
        for i in range(nx + 1):
            v = up[i] if i < nx else 0
            start = i
            while st and st[-1][1] >= v:
                start, hh = st.pop()
                if min(i - start, hh) * C >= 3.0 and (i - start) * hh > best[0]:
                    best = ((i - start) * hh, (start, j - hh + 1, i, j + 1))
            st.append((start, v))
    if best[1] is None:
        return Polygon()
    a, b, c, d = best[1]
    return rotate(box(x0 + a * C, y0 + b * C, x0 + c * C, y0 + d * C), math.degrees(th), origin=(0, 0))


axes = {k: frame(g) for k, g in geo.items()}
xf_path = os.path.join(here, "xanh_features.json")
if os.path.exists(xf_path):  # công trình dựng riêng (tòa Paradise) đứng trước mọi nhà
    xf = json.load(open(xf_path))
    if "paradise" in xf:
        t0 = Polygon(xf["paradise"]["ring"])
        placed.append("paradise"); tree_geoms.append(t0); axes["paradise"] = frame(t0)
    order = [k for k in order if k not in set(xf.get("replaces", []))]
OWN = {"paradise"}
lm_path = os.path.join(here, "landmarks.json")
if os.path.exists(lm_path):  # chợ Cát Bà, ba trường (tools/landmarks.py): dựng riêng, nhà khác phải nhường chỗ
    lm = json.load(open(lm_path))
    for r in lm["rings"]:
        t0 = Polygon(r["ring"])
        placed.append(r["id"]); tree_geoms.append(t0); axes[r["id"]] = frame(t0); OWN.add(r["id"])
    order = [k for k in order if k not in set(lm["replaces"])]
shrunk = 0
for k in order:
    g = geo[k]
    if placed:
        t = STRtree(tree_geoms)
        near = [j for j in t.query(g.buffer(CLEAR)) if g.distance(tree_geoms[j]) < CLEAR]
        for j in near:
            if skew(axes[k], axes[placed[j]]) <= SKEW and g.intersection(tree_geoms[j]).area > 0.2:
                g = largest(g.difference(tree_geoms[j].buffer(0.05)))
        cross = [tree_geoms[j] for j in near if skew(axes[k], axes[placed[j]]) > SKEW]
        if cross and not g.is_empty:
            bad = unary_union([o.buffer(CLEAR, join_style=2) for o in cross])
            if g.intersection(bad).area > 0.05:
                shrunk += 1
                if g.area > 0.85 * g.minimum_rotated_rectangle.area:
                    g = largest_rect(g, bad, axes[k])
                else:
                    g = largest(g.difference(bad))
                    g = largest(g.buffer(-1.2, join_style=2).buffer(1.2, join_style=2).intersection(g))
    if g.intersects(road_union):
        g = largest(g.difference(road_union))  # nằm gần hết trên lòng đường -> lỗi vẽ OSM, ẩn ở dưới
    # Phần còn lại sau khi cắt theo đường có thể thành mảnh nhọn: bỏ mẩu mỏng dưới 2 m.
    if not g.is_empty and g.area < orig[k] - 0.3:
        g = largest(g.buffer(-1.0, join_style=2).buffer(1.0, join_style=2).intersection(g))
    if g.is_empty or g.area < 0.25 * orig[k] or g.area < 6:
        fixed[k] = None
        continue
    g = g.simplify(0.15)  # gộp các điểm gần thẳng hàng: mặt nhà mới chia được ô cửa sổ
    if abs(g.area - orig[k]) > 0.3:
        ring = [[round(x, 2), round(z, 2)] for x, z in g.exterior.coords]
        fixed[k] = ring
    elif len(g.exterior.coords) - len(g.simplify(0.15).exterior.coords) >= 4:
        # Tường thẳng vẽ bằng nhiều điểm sát nhau: gộp lại để mặt nhà có cửa sổ, không thành mảng tường trơn.
        g = g.simplify(0.15)
        fixed[k] = [[round(x, 2), round(z, 2)] for x, z in g.exterior.coords]
    placed.append(k)
    tree_geoms.append(g)

# Lượt cuối: cặp nào còn chồng/sát chéo thì nhà ít ưu tiên hơn (xếp sau) lùi thẳng CLEAR m khỏi nhà kia.
# Mép đường gộp điểm (vẫn trùm kín lòng đường): nhà cắt theo mép này có mặt tường thẳng dài, đủ chỗ cho cửa sổ.
road_coarse = road_union.buffer(0.17).simplify(0.15)
for j, g in enumerate(tree_geoms):
    if placed[j] not in OWN and g.intersection(road_union).area > 0.05:
        g = tree_geoms[j] = largest(g.difference(road_coarse)).simplify(0.06)
        fixed[placed[j]] = None if g.area < 6 else [[round(x, 2), round(z, 2)] for x, z in g.exterior.coords]
for _ in range(3):
    T = STRtree(tree_geoms)
    for j, g in enumerate(tree_geoms):
        for i in sorted(T.query(g.buffer(1.0))):
            o = tree_geoms[i]
            if i >= j or placed[j] in OWN or not (g.intersection(o).area > 0.2 or (skew(axes[placed[i]], axes[placed[j]]) > SKEW and g.distance(o) < 1.0)):
                continue
            g = largest(g.difference(o.buffer(CLEAR, join_style=2)))
            g = largest(g.buffer(-1.0, join_style=2).buffer(1.0, join_style=2).intersection(g)) if not g.is_empty else g
            tree_geoms[j] = g
            k = placed[j]
            fixed[k] = None if g.is_empty or g.area < max(6, 0.25 * orig[k]) else [[round(x, 2), round(z, 2)] for x, z in g.exterior.coords]
    keep = [n for n, k in enumerate(placed) if fixed.get(k, 1) is not None]
    placed, tree_geoms = [placed[n] for n in keep], [tree_geoms[n] for n in keep]

json.dump({
    "status": "Chỉnh hình HIỂN THỊ (ESTIMATED), dữ liệu OSM giữ nguyên: cắt phần nhà chồng lên nhà khác / lấn lòng đường",
    "generator": "godot/tools/fix-buildings.py",
    "rings": {k: v for k, v in fixed.items() if v is not None},
    "hide": [k for k, v in fixed.items() if v is None],
}, open(os.path.join(here, "building_fixes.json"), "w"), ensure_ascii=False)
left = 0
T = STRtree(tree_geoms)
for i, g in enumerate(tree_geoms):
    for j in T.query(g.buffer(1.0)):
        if j > i and not (placed[i] in OWN and placed[j] in OWN) and (g.intersection(tree_geoms[j]).area > 0.2 or (skew(axes[placed[i]], axes[placed[j]]) > SKEW and g.distance(tree_geoms[j]) < 1.0)):
            left += 1
            print('  còn sát:', placed[i], placed[j], round(g.distance(tree_geoms[j]), 2), g.centroid.coords[0])
bad = [k for k, g in zip(placed, tree_geoms) if k not in OWN and g.intersection(road_union).area > 0.3]
print("Nhà còn lấn lòng đường/lối đi/hồ:", len(bad), bad[:5])
print("Nhà lệch hướng thu lại:", shrunk, " cặp nhà còn chồng/chéo dính nhau:", left)
print("Nhà chỉnh hình:", sum(1 for v in fixed.values() if v), " ẩn (trùng):", sum(1 for v in fixed.values() if v is None))
