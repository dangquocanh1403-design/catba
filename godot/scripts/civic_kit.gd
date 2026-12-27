class_name CivicKit
extends ParkKit
## Phần chung của trụ sở công an và bệnh viện (tools/civic.py -> data/civic.json): mặt đứng có cửa sổ lùi vào tường, bậc thềm, tường chắn,
## sân lát phủ sát đất, xe có sơn riêng, đồ trong nhà. Các hàm dựng dùng khung `_xf`: x sang phải khi đứng trước nhìn vào, y lên, z ra phía người xem.

const CREAM_WALL := Color("f1e5bb")
const WHITE_WALL := Color("f0efea")
const BRICK_RED := Color("6b3a35")
const MAROON_STONE := Color("4a2422")
const FRAME_DARK := Color("2c3434")
const FLOOR_CREAM := Color("e6dcc2")
const STEEL := Color("b9bec1")

var civic := {}
var car_mat: Material
var palm: Array = [] # [cau vua gần, cau vua xa]


func setup(leaves: Material, noise_tex: Texture2D, cars: Material, seed_value: int) -> void:
	civic = terrain.civic
	leaf_mat = leaves
	noise = noise_tex
	car_mat = cars
	_rng.seed = seed_value
	_mats = kit_materials(noise_tex)
	var pane := ShaderMaterial.new()
	pane.shader = load("res://shaders/pane.gdshader")
	_mats["pane"] = pane
	var clear := StandardMaterial3D.new() # kính trong nhìn xuyên được
	clear.albedo_color = Color(0.62, 0.74, 0.76, 0.17)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.06
	clear.metallic_specular = 0.7
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["clear"] = clear
	_mats["concrete"] = Pbr.surface(12.0, 3.2, 0.6, 0.9)
	_mats["bars"] = Pbr.surface(12.0, 3.2, 0.2, 0.5) # song hoa sắt mảnh: chỉ hiện khi đứng gần, ở xa chỉ gây nhấp nháy
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = load("res://shaders/civic_tiles.gdshader")
	floor_mat.set_shader_parameter("noise_tex", noise_tex)
	_mats["marble"] = floor_mat
	_mats["plaster"] = Pbr.surface(Pbr.L_PLASTER, 2.5, 0.75, 0.9) # vữa cũ
	night_mats = [_mats.bulb, pane]


## Hai khuôn viên (tools/civic.py): cây trồng rải, xe đỗ, đèn đường của thị trấn tránh ra.
static func footprints(d: Dictionary) -> Array:
	if d.is_empty():
		return []
	var out := [{"id": "civic/cong-an", "ring": d.police.yard}, {"id": "civic/cong-an-via-he", "ring": [[66.0, 366.8], [67.9, 366.9], [69.9, 399.9], [67.1, 399.9]]}]
	for k: String in ["low", "mid", "high"]:
		out.append({"id": "civic/benh-vien-" + k, "ring": d.hospital[k]})
	return out


## Một nhóm lưới; đồ nhỏ khuất dần theo `fine`.
func _mass(prefix: String, make: Callable, reach: float, fine: float) -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	make.call()
	_xf = Transform3D.IDENTITY
	_finish(_mats, prefix, reach, ["bars", "concrete", "asphalt", "slab", "tile", "paint", "bulb", "glass", "court", "fan", "soil", "pane", "clear", "marble"])
	for c in get_children():
		if c is MeshInstance3D and str(c.name).begins_with(prefix + "_") and str(c.name).trim_prefix(prefix + "_") in ["trim", "steel", "clear", "marble", "wood", "bulb", "bars"]:
			c.visibility_range_end = 42.0 if str(c.name).ends_with("_bars") else fine


func _h(p: Vector2) -> float:
	return terrain.surface_at(p.x, p.y)


## Khung nhà: `p` điểm giữa chân mặt trước, `out` hướng mặt trước nhìn ra (tọa độ game x Đông, z Bắc).
func _front(p: Vector2, out: Vector2, y: float) -> void:
	var z := Vector3(out.x, 0, -out.y).normalized()
	_xf = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, y, -p.y))


## Dựng trong khung con: gốc `at`, quay `yaw` (90° = mặt ngoài nhìn sang +x của khung cha).
func _on(at: Vector3, yaw: float, make: Callable) -> void:
	var keep := _xf
	_xf = _xf * Transform3D(Basis(Vector3.UP, yaw), at)
	make.call()
	_xf = keep


func _hit3(lo: Vector3, hi: Vector3) -> void:
	for s in 2:
		var x := hi.x if s else lo.x
		var z := hi.z if s else lo.z
		var y := hi.y if s else lo.y
		_solid(Vector3(x, lo.y, lo.z), Vector3(x, lo.y, hi.z), Vector3(x, hi.y, hi.z), Vector3(x, hi.y, lo.z))
		_solid(Vector3(lo.x, lo.y, z), Vector3(hi.x, lo.y, z), Vector3(hi.x, hi.y, z), Vector3(lo.x, hi.y, z))
		_solid(Vector3(lo.x, y, lo.z), Vector3(hi.x, y, lo.z), Vector3(hi.x, y, hi.z), Vector3(lo.x, y, hi.z))


## Tấm phẳng trong mặt z, quay ra +z (s = 1) hoặc vào (-1).
func _face_q(mat: String, x0: float, x1: float, y0: float, y1: float, z: float, col: Color, s := 1.0) -> void:
	_quad(mat, Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3(0, 0, s), col)


func _top_q(mat: String, x0: float, x1: float, z0: float, z1: float, y: float, col: Color, up := 1.0) -> void:
	_quad(mat, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3(0, up, 0), col)


## Cửa sổ trong lỗ tường: mặt kính lùi `deep`, má tường, khung, thanh chia, hoa sắt. `st`: cols, frame, glass (màu, rỗng = kính tối), transom, grille, lit.
func _win(x: float, y: float, w: float, h: float, deep: float, st: Dictionary) -> void:
	var x0 := x - w * 0.5
	var x1 := x + w * 0.5
	var z := -deep
	var wall: Color = st.get("reveal", CREAM_WALL)
	for s: float in [-1.0, 1.0]:
		var e := x1 if s > 0 else x0
		_quad("wall", Vector3(e, y, z), Vector3(e, y, 0), Vector3(e, y + h, 0), Vector3(e, y + h, z), Vector3(-s, 0, 0), wall.darkened(0.06))
	_top_q("wall", x0, x1, z, 0, y, wall)
	_top_q("wall", x0, x1, z, 0, y + h, wall.darkened(0.15), -1.0)
	var frame: Color = st.get("frame", FRAME_DARK)
	_face_q("trim", x0, x1, y, y + h, z, frame)
	var cols := int(st.get("cols", 3))
	var t: float = st.get("transom", 0.72)
	var lit: float = st.get("lit", 0.4)
	var glow := Color(0.0, 0.0, 0.0)
	if _rng.randf() < lit:
		glow = [Color("d9e2dc"), Color("e7d2a4"), Color("cfdde6")][_rng.randi() % 3].darkened(_rng.randf() * 0.35)
	var pw := (w - 0.05) / cols
	for k in cols:
		var a := x0 + 0.025 + pw * k + 0.035
		var b := a + pw - 0.07
		for part: Array in ([[0.05, t - 0.03], [t + 0.02, 1.0 - 0.05 / h]] if t < 0.98 else [[0.05, 0.96]]):
			var g: Color = st.get("glass", Color.TRANSPARENT)
			if part[0] > 0.5 and st.has("glass_top"):
				g = st.glass_top
			_face_q("glass" if g.a > 0.0 else "pane", a, b, y + h * float(part[0]) + 0.02, y + h * float(part[1]), z + 0.02, g if g.a > 0.0 else glow)
	if bool(st.get("grille", false)):
		var bar := Color(st.get("bars", Color("aeb6b4")))
		var n := maxi(4, roundi(w / 0.16))
		for k in range(1, n):
			var a := x0 + w * k / n
			_face_q("bars", a - 0.007, a + 0.007, y + 0.05, y + h * t, z + 0.05, bar)
		for yy: float in [0.2, 0.5, 0.82]:
			_face_q("bars", x0 + 0.03, x1 - 0.03, y + h * t * yy, y + h * t * yy + 0.014, z + 0.052, bar)


## Mặt đứng phẳng nhiều tầng tại z = 0 của khung: tường khoét lỗ, cửa sổ, mảng ốp gạch dưới cửa, gờ, ô văng. xs: [tâm x, rộng, (cao)] từng cột cửa.
## st: wall, mat, sill (m trên sàn), h, deep, brick (màu), ledge, shade (ô văng), skip {"tầng:cột": true}, và tham số của _win.
func _elev(x0: float, x1: float, y0: float, floors: int, fh: float, xs: Array, st: Dictionary) -> void:
	var gaps := []
	var sill: float = st.get("sill", 0.9)
	var skip: Dictionary = st.get("skip", {})
	for f in floors:
		for k in xs.size():
			if skip.has("%d:%d" % [f, k]):
				continue
			var h: float = xs[k][2] if (xs[k] as Array).size() > 2 else st.get("h", 1.7)
			var lo: float = sill if (xs[k] as Array).size() < 4 else float(xs[k][3])
			gaps.append([float(xs[k][0]) - float(xs[k][1]) * 0.5, float(xs[k][0]) + float(xs[k][1]) * 0.5, y0 + f * fh + lo, y0 + f * fh + lo + h])
	var wall: Color = st.get("wall", CREAM_WALL)
	_holed(st.get("mat", "wall"), x0, x1, y0, y0 + floors * fh, 0.0, 1.0, gaps, wall, false)
	var s2 := st.duplicate()
	s2["reveal"] = wall
	for g: Array in gaps:
		var x := (float(g[0]) + float(g[1])) * 0.5
		var w := float(g[1]) - float(g[0])
		_win(x, g[2], w, float(g[3]) - float(g[2]), st.get("deep", 0.14), s2)
		if st.has("ledge"):
			for yy: float in [float(g[2]) - 0.1, float(g[3])]:
				_box3("trim", Vector3(x - w * 0.5 - 0.06, yy, 0), Vector3(x + w * 0.5 + 0.06, yy + 0.1, 0.09), st.ledge)
		if st.has("shade"):
			_box3("trim", Vector3(x - w * 0.5 - 0.2, float(g[3]) + 0.06, 0), Vector3(x + w * 0.5 + 0.2, float(g[3]) + 0.16, 0.5), st.shade)
		if st.has("brick"):
			_face_q("brick", x - w * 0.5, x + w * 0.5, maxf(float(g[2]) - 1.35, y0), float(g[2]) - 0.1, 0.012, st.brick)


## Bậc thềm loe: nửa rộng trên/dưới, từ mép trên (zt, yt) xuống mép dưới (zb, yb), n lần nâng. Va chạm là mặt dốc trơn.
func _stairs(xc: float, half_t: float, half_b: float, zt: float, yt: float, zb: float, yb: float, n: int, mat: String, col: Color, lip: Color, base := -0.6) -> void:
	var rise := (yt - yb) / n
	var run := (zb - zt) / maxi(n - 1, 1)
	for k in range(1, n):
		var y := yb + rise * k
		var z1 := zb - run * (k - 1)
		var z0 := z1 - run
		var h0 := lerpf(half_b, half_t, float(k) / n)
		_top_q(mat, xc - h0, xc + h0, z0, z1 + 0.025, y, lip)
		_face_q(mat, xc - h0, xc + h0, y - rise, y - 0.035, z1, col)
		_face_q(mat, xc - h0, xc + h0, y - 0.035, y, z1 + 0.025, lip.darkened(0.12))
		for s: float in [-1.0, 1.0]:
			_quad(mat, Vector3(xc + s * h0, base, z0), Vector3(xc + s * h0, base, z1), Vector3(xc + s * h0, y, z1), Vector3(xc + s * h0, y, z0), Vector3(s, 0, 0), col.darkened(0.08))
	_face_q(mat, xc - half_t, xc + half_t, yt - rise, yt, zt, col)
	_solid(Vector3(xc - half_b, yb - 0.02, zb + run * 0.6), Vector3(xc + half_b, yb - 0.02, zb + run * 0.6), Vector3(xc + half_t, yt, zt), Vector3(xc - half_t, yt, zt))
	for s: float in [-1.0, 1.0]:
		_solid(Vector3(xc + s * half_t, base, zt), Vector3(xc + s * half_b, base, zb), Vector3(xc + s * half_b, yb + 0.05, zb), Vector3(xc + s * half_t, yt, zt))


## Phủ đa giác (tọa độ game) sát mặt đất 1,25 m: khít từng tam giác, không va chạm riêng.
func _drape(mat: String, ring_game: Array, up: float, col: Color, vary := 0.0) -> void:
	const S := 1.25
	var keep := _xf
	_xf = Transform3D.IDENTITY
	var ring := _line(ring_game)
	var ox := float(terrain.focus.x0)
	var oz := -float(terrain.focus.zTop)
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	for j in range(floori((box.position.y - oz) / S), ceili((box.end.y - oz) / S)):
		for i in range(floori((box.position.x - ox) / S), ceili((box.end.x - ox) / S)):
			var a := Vector2(ox + i * S, oz + j * S)
			var c := [a, a + Vector2(S, 0), a + Vector2(0, S), a + Vector2(S, S)]
			var whole := true
			for q: Vector2 in c:
				whole = whole and Geometry2D.is_point_in_polygon(q, ring)
			var h := [_h(c[0]), _h(c[1]), _h(c[2]), _h(c[3])]
			var tone := col.darkened(vary * fposmod(sin(i * 12.9898 + j * 78.233) * 43758.5453, 1.0)) if vary > 0.0 else col
			for t: Array in [[0, 1, 2], [1, 3, 2]]:
				var pa := _v(c[t[0]], h[t[0]])
				var pb := _v(c[t[1]], h[t[1]])
				var pc := _v(c[t[2]], h[t[2]])
				var n := (pb - pa).cross(pc - pa).normalized()
				n = -n if n.y < 0.0 else n
				var lift := Vector3.UP * up
				if whole:
					_tri(mat, pa + lift, pb + lift, pc + lift, n, tone)
					continue
				for piece in Geometry2D.intersect_polygons(PackedVector2Array([c[t[0]], c[t[1]], c[t[2]]]), ring):
					var idx := Geometry2D.triangulate_polygon(piece)
					for q in range(0, idx.size(), 3):
						var w: Array[Vector3] = []
						for e in 3:
							var p := piece[idx[q + e]]
							w.append(Vector3(p.x, pa.y - (n.x * (p.x - pa.x) + n.z * (p.y - pa.z)) / n.y + up, p.y))
						_tri(mat, w[0], w[1], w[2], n, tone)
	_xf = keep


## Vạch, dải hẹp phủ sát đất dọc đường gấp khúc (tọa độ game).
func _strip(mat: String, line: Array, w: float, up: float, col: Color) -> void:
	for i in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[i + 1][0], line[i + 1][1])
		var o := (b - a).normalized().orthogonal() * w * 0.5
		_drape(mat, [[a.x - o.x, a.y - o.y], [b.x - o.x, b.y - o.y], [b.x + o.x, b.y + o.y], [a.x + o.x, a.y + o.y]], up, col)


## Tường chắn dọc đường gấp khúc game, phía thấp bên trái hướng đi. Mép trên theo đất phía cao; dải lát che chỗ đất tụt sát tường.
## `lo`: cao độ chân, `gap`: [[x, z], rộng] chừa bậc lên, `slab_up`: dải lát cao hơn đất (âm: chui dưới mặt ngõ). Trả về các điểm đỉnh tường.
func _retain(line: Array, lo: float, mat: String, col: Color, cap: Color, slab: Color, gap: Array = [], over := 0.0, slab_w := 2.1, slab_up := 0.03) -> Array:
	var keep := _xf
	_xf = Transform3D.IDENTITY
	var out := []
	for i in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[i + 1][0], line[i + 1][1])
		var len := a.distance_to(b)
		var d := (b - a) / len
		var r := Vector2(d.y, -d.x) # phía cao
		if i > 0: # góc lồi: dải lát của hai đoạn hở một miếng hình nêm
			var d0 := Vector2(line[i][0] - line[i - 1][0], line[i][1] - line[i - 1][1]).normalized()
			var r0 := Vector2(d0.y, -d0.x)
			if d0.dot(r) < -0.05:
				var far := a + (r0 + r) / (1.0 + r0.dot(r)) * (slab_w + 0.1)
				var y := _h(Vector2(far.x, -far.y)) + 0.02
				var at := func(v: Vector2) -> Vector3: return Vector3(v.x, y, -v.y)
				var c := [at.call(a), at.call(a + r0 * (slab_w + 0.1)), at.call(far), at.call(a + r * (slab_w + 0.1))]
				_quad("concrete", c[0], c[1], c[2], c[3], Vector3.UP, slab)
				_solid(c[0], c[1], c[2], c[3])
		var cuts := [0.0, len]
		if not gap.is_empty():
			var g := Vector2(gap[0][0], gap[0][1])
			var at := (g - a).dot(d)
			if absf((g - a).dot(r)) < 1.5 and at > 0.0 and at < len:
				cuts = [0.0, at - float(gap[1]) * 0.5, at + float(gap[1]) * 0.5, len]
		for c in range(0, cuts.size(), 2):
			var n := maxi(1, ceili((float(cuts[c + 1]) - float(cuts[c])) / 2.5))
			for k in n:
				var p := a + d * lerpf(cuts[c], cuts[c + 1], float(k) / n)
				var q := a + d * lerpf(cuts[c], cuts[c + 1], float(k + 1) / n)
				var hp := _h(Vector2(p.x + r.x * slab_w, -(p.y + r.y * slab_w)))
				var hq := _h(Vector2(q.x + r.x * slab_w, -(q.y + r.y * slab_w)))
				var tp := maxf(hp, lo + 0.2) + over
				var tq := maxf(hq, lo + 0.2) + over
				var gp := func(v: Vector2, y: float) -> Vector3: return Vector3(v.x, y, -v.y)
				var f0 := p - r * 0.02
				var f1 := q - r * 0.02
				var b0 := p + r * 0.34
				var b1 := q + r * 0.34
				var nl := Vector3(-r.x, 0, r.y)
				_quad(mat, gp.call(f0, lo - 0.6), gp.call(f1, lo - 0.6), gp.call(f1, tq), gp.call(f0, tp), nl, col)
				if over > 0.0:
					_quad(mat, gp.call(b0, hp - 0.6), gp.call(b1, hq - 0.6), gp.call(b1, tq), gp.call(b0, tp), -nl, col)
				var o0 := p - r * 0.09
				var o1 := q - r * 0.09
				var i0 := p + r * 0.42
				var i1 := q + r * 0.42
				_quad("concrete", gp.call(o0, tp + 0.1), gp.call(o1, tq + 0.1), gp.call(i1, tq + 0.1), gp.call(i0, tp + 0.1), Vector3.UP, cap)
				_quad("concrete", gp.call(o0, tp - 0.02), gp.call(o1, tq - 0.02), gp.call(o1, tq + 0.1), gp.call(o0, tp + 0.1), nl, cap.darkened(0.06))
				_quad("concrete", gp.call(i0, tp - 0.02), gp.call(i1, tq - 0.02), gp.call(i1, tq + 0.1), gp.call(i0, tp + 0.1), -nl, cap.darkened(0.06))
				_solid(gp.call(f0, lo - 0.6), gp.call(f1, lo - 0.6), gp.call(f1, tq + 0.1), gp.call(f0, tp + 0.1))
				_solid(gp.call(i0, hp - 0.6), gp.call(i1, hq - 0.6), gp.call(i1, tq + 0.1), gp.call(i0, tp + 0.1))
				_solid(gp.call(o0, tp + 0.1), gp.call(o1, tq + 0.1), gp.call(i1, tq + 0.1), gp.call(i0, tp + 0.1))
				var e0: Vector3 = gp.call(p + r * (slab_w + 0.1), hp + slab_up - 0.005)
				var e1: Vector3 = gp.call(q + r * (slab_w + 0.1), hq + slab_up - 0.005)
				_quad("concrete", gp.call(p + r * 0.3, hp + slab_up), gp.call(q + r * 0.3, hq + slab_up), e1, e0, Vector3.UP, slab)
				_solid(gp.call(p + r * 0.3, hp + slab_up), gp.call(q + r * 0.3, hq + slab_up), e1, e0)
				for end: Array in ([[f0, b0, tp]] if k == 0 else []) + ([[f1, b1, tq]] if k == n - 1 else []): # bịt hai đầu
					var side := Vector3(d.x, 0, -d.y) * (1.0 if end[0] == f1 else -1.0)
					_quad(mat, gp.call(end[0], lo - 0.6), gp.call(end[1], lo - 0.6), gp.call(end[1], end[2]), gp.call(end[0], end[2]), side, col)
				out.append([gp.call((p + r * 0.16), tp + 0.1), gp.call((q + r * 0.16), tq + 0.1)])
	_xf = keep
	return out


## Lan can thép hai thanh trên các đoạn đỉnh tường của _retain.
func _top_rail(segs: Array, h: float, col: Color) -> void:
	var keep := _xf
	_xf = Transform3D.IDENTITY
	for s: Array in segs:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		for yy: float in [h * 0.5, h]:
			_strut(a + Vector3.UP * yy, b + Vector3.UP * yy, 0.05, col)
		for e: Vector3 in [a, (a + b) * 0.5]:
			_strut(e, e + Vector3.UP * h, 0.05, col)
		_solid(a, b, b + Vector3.UP * h, a + Vector3.UP * h)
	_xf = keep


## Tường rào theo đường game: chân xây liền, trụ, song sắt nhọn. Chân theo mặt đất từng nhịp. `solid_h`: phần xây đặc.
func _yard_fence(line: Array, solid_h: float, high: float, wall: Color, cap: Color, bars: Color, mat := "wall", foot := 0.6) -> void:
	var keep := _xf
	_xf = Transform3D.IDENTITY
	for i in line.size() - 1:
		var a := _g(line[i])
		var b := _g(line[i + 1])
		var len := a.distance_to(b)
		var d := (b - a) / len
		var n := maxi(1, roundi(len / 3.0))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			var y := maxf(_h(p), _h(q))
			var lo := minf(_h(p), _h(q)) - foot
			var m := (p + q) * 0.5
			var l := p.distance_to(q)
			_block(mat, m, d, l, 0.2, lo, y + solid_h, wall)
			_block("wall", m, d, l, 0.3, y + solid_h, y + solid_h + 0.09, cap)
			if high > solid_h + 0.3:
				for yy: float in [solid_h + 0.2, high - 0.22]:
					_block("steel", m, d, l, 0.04, y + yy, y + yy + 0.04, bars)
				var c := floori(l / 0.16)
				for e in range(1, c):
					var at := p + d * l * e / c
					_panel("steel", at - d * 0.012, at + d * 0.012, y + solid_h + 0.09, y + high, d.orthogonal(), bars)
			_wall_hit(_v(p, lo), _v(q, lo), y + high - lo)
			for e: Vector2 in ([p, q] if k == n - 1 else [p]):
				_block(mat, e, d, 0.36, 0.36, lo, y + high, wall.lightened(0.04))
				_block("wall", e, d, 0.48, 0.48, y + high, y + high + 0.1, cap)
	_xf = keep


# ---------- huy hiệu ----------

## Huy hiệu công an cách điệu: vành bông lúa vàng, đĩa đỏ sao vàng, nửa bánh răng. Tâm (x, y), mặt z, bán kính r.
func _badge(x: float, y: float, z: float, r: float) -> void:
	var gold := Color("e3b23c")
	var o := Vector3(x, y, z)
	var disc := func(rad: float, off: float, col: Color, k: int) -> void:
		for i in k:
			var a := TAU * i / k
			var b := TAU * (i + 1) / k
			_tri("trim", o + Vector3(0, 0, off), o + Vector3(cos(a) * rad, sin(a) * rad, off), o + Vector3(cos(b) * rad, sin(b) * rad, off), Vector3.BACK, col)
	for s: float in [-1.0, 1.0]: # hai bông lúa
		for i in 11:
			var a := deg_to_rad(-78.0 + 13.5 * i)
			var at := Vector3(cos(a) * s, sin(a), 0) * r * (0.80 + 0.012 * i)
			var dir := Vector3(-sin(a) * s, cos(a), 0)
			var side := Vector3(cos(a) * s, sin(a), 0)
			for e: float in [-1.0, 1.0]:
				var tip := at + (dir * 0.34 + side * 0.23 * e) * r
				var m := at + (dir * 0.10 + side * 0.17 * e) * r
				_tri("trim", o + at + Vector3(0, 0, 0.03), o + m + Vector3(0, 0, 0.07), o + tip + Vector3(0, 0, 0.03), Vector3(0, 0, 1), gold.darkened(0.10 if e < 0 else 0.0))
				_tri("trim", o + at + dir * 0.06 * r + Vector3(0, 0, 0.03), o + m + Vector3(0, 0, 0.07), o + tip + Vector3(0, 0, 0.03), (Vector3(0, 0, 1) + side * 0.4 * e).normalized(), gold.lightened(0.1))
	disc.call(r * 0.60, 0.05, gold, 32)
	disc.call(r * 0.52, 0.065, Color("2f5b3a"), 32)
	disc.call(r * 0.46, 0.075, gold.lightened(0.15), 32)
	disc.call(r * 0.42, 0.085, Color("b3161b"), 32)
	_star(o + Vector3(0, r * 0.03, 0.10), r * 0.33, gold.lightened(0.2))
	for i in 7: # nửa bánh răng
		var a := deg_to_rad(-150.0 + 20.0 * i)
		var c := o + Vector3(cos(a), sin(a), 0) * r * 0.44 + Vector3(0, 0, 0.095)
		var u := Vector3(cos(a), sin(a), 0) * r * 0.055
		var v := Vector3(-sin(a), cos(a), 0) * r * 0.05
		_quad("trim", c - u - v, c + u - v, c + u + v, c - u + v, Vector3.BACK, gold)
	_box3("trim", o + Vector3(-r * 0.34, -r * 0.92, 0.02), o + Vector3(r * 0.34, -r * 0.74, 0.1), Color("b3161b"))
	_box3("trim", o + Vector3(-r * 0.34, -r * 0.94, 0.02), o + Vector3(r * 0.34, -r * 0.92, 0.11), gold)


func _star(c: Vector3, r: float, col: Color) -> void:
	for k in 5:
		var a := TAU * k / 5.0
		var tip := c + Vector3(sin(a), cos(a), 0) * r
		for s: float in [-1.0, 1.0]:
			var e := a + s * 0.6283
			_tri("trim", c + Vector3(0, 0, 0.02), c + Vector3(sin(e), cos(e), 0) * r * 0.382, tip, Vector3(0, 0, 1), col.darkened(0.12 if s > 0 else 0.0))


## Chữ thập đỏ nổi trên mặt z.
func _cross(x: float, y: float, z: float, r: float, col := Color("d0231f")) -> void:
	_box3("trim", Vector3(x - r, y - r * 0.32, z), Vector3(x + r, y + r * 0.32, z + 0.03), col)
	_box3("trim", Vector3(x - r * 0.32, y - r, z), Vector3(x + r * 0.32, y + r, z + 0.031), col)


## Hàng cờ đuôi nheo nhỏ nghiêng trên cán, dọc trục x tại (y, z). hues: màu từng lá, "vn" là cờ đỏ sao vàng.
func _pennants(xs: Array, y: float, z: float, hues: Array, h := 1.0) -> void:
	for i in xs.size():
		var x := float(xs[i])
		var red := str(hues[i]) == "vn"
		var k := h * (1.35 if red else 1.0)
		var col := Color("d0241c") if red else Color(hues[i])
		var lean := 0.10 * sin(i * 2.1)
		var a := Vector3(x, y, z)
		var b := a + Vector3(lean, k, 0.12)
		_strut(a, b, 0.022, Color("d8dadb"))
		var prev := [b, b - Vector3(0, 0.55 * k, 0)]
		for q in range(1, 6):
			var t := q / 5.0
			var wave := 0.07 * sin(q * 1.7 + i)
			var m := b + Vector3(0.42 * k * t, -0.42 * k * t * t, wave)
			var nx := [m - Vector3(0, 0.02 * q, 0), m - Vector3(0, 0.55 * k * (1.0 - t * 0.45), 0)]
			_quad("plain", prev[0], prev[1], nx[1], nx[0], Vector3.BACK, col.darkened(0.09 * (q % 2)))
			prev = nx
		if red:
			_star(b + Vector3(0.17 * k, -0.34 * k, 0.08), 0.13 * k, Color("ffd23c"))


# ---------- đồ trong nhà ----------

func _desk(x: float, z: float, w: float, d: float, col := Color("8a5a36")) -> void:
	_box3("trim", Vector3(x - w * 0.5, 0.72, z - d * 0.5), Vector3(x + w * 0.5, 0.77, z + d * 0.5), col)
	for s: float in [-1.0, 1.0]:
		_box3("trim", Vector3(x + s * (w * 0.5 - 0.22) - 0.2, 0, z - d * 0.5 + 0.04), Vector3(x + s * (w * 0.5 - 0.22) + 0.2, 0.72, z + d * 0.5 - 0.04), col.darkened(0.12))
	_face_q("trim", x - w * 0.5 + 0.1, x + w * 0.5 - 0.1, 0.15, 0.72, z + d * 0.5 - 0.06, col.darkened(0.06))
	_hit3(Vector3(x - w * 0.5, 0, z - d * 0.5), Vector3(x + w * 0.5, 0.78, z + d * 0.5))


func _monitor(x: float, y: float, z: float, s := 1.0) -> void:
	_box3("trim", Vector3(x - 0.27, y + 0.12, z - 0.02), Vector3(x + 0.27, y + 0.45, z + 0.02), Color("1d2023"))
	_face_q("pane", x - 0.25, x + 0.25, y + 0.14, y + 0.43, z + 0.024 * s, Color("7fb0d8"), s)
	_box3("trim", Vector3(x - 0.03, y, z - 0.03), Vector3(x + 0.03, y + 0.14, z + 0.03), Color("1d2023"))
	_box3("trim", Vector3(x - 0.12, y, z - 0.09), Vector3(x + 0.12, y + 0.015, z + 0.09), Color("1d2023"))
	_box3("trim", Vector3(x - 0.2, y, z + 0.16 * s - 0.06), Vector3(x + 0.2, y + 0.02, z + 0.16 * s + 0.06), Color("34383b"))


## Ghế nhựa lưng cong nối băng: n ghế dọc trục x, quay mặt về +z (s = 1) hoặc -z.
func _seats(x0: float, z: float, n: int, s: float, hues: Array) -> void:
	for k in n:
		var x := x0 + 0.56 * k
		var col := Color(hues[k % hues.size()])
		_box3("trim", Vector3(x - 0.23, 0.41, z - 0.21), Vector3(x + 0.23, 0.45, z + 0.21), col)
		var back := [Vector3(0, 0.45, -0.20), Vector3(0, 0.62, -0.26), Vector3(0, 0.83, -0.29)]
		for q in 2:
			var a: Vector3 = back[q]
			var b: Vector3 = back[q + 1]
			for f: float in [-1.0, 1.0]:
				_quad("plain", Vector3(x - 0.22, a.y, z + (a.z + 0.012 * f) * s), Vector3(x + 0.22, a.y, z + (a.z + 0.012 * f) * s), Vector3(x + 0.19, b.y, z + (b.z + 0.012 * f) * s), Vector3(x - 0.19, b.y, z + (b.z + 0.012 * f) * s), Vector3(0, 0, f * s), col.darkened(0.05))
	var w := 0.56 * n
	_box3("steel", Vector3(x0 - 0.3, 0.33, z - 0.04), Vector3(x0 + w - 0.26, 0.40, z + 0.04), Color("3f4447"))
	for e: float in [x0, x0 + 0.56 * (n - 1)]:
		_box3("steel", Vector3(e - 0.03, 0.03, z - 0.03), Vector3(e + 0.03, 0.36, z + 0.03), Color("4a4f52"))
		_box3("steel", Vector3(e - 0.03, 0, z - 0.25), Vector3(e + 0.03, 0.04, z + 0.25), Color("6a5a4c"))
	_hit3(Vector3(x0 - 0.28, 0, z - 0.24), Vector3(x0 + w - 0.28, 0.8, z + 0.24))


## Quạt trần ba cánh.
func _fan(x: float, y: float, z: float, turn := 0.0) -> void:
	_strut(Vector3(x, y, z), Vector3(x, y - 0.55, z), 0.03, Color("b88b4a"))
	_box3("steel", Vector3(x - 0.1, y - 0.66, z - 0.1), Vector3(x + 0.1, y - 0.52, z + 0.1), Color("d9d5c8"))
	for k in 3:
		var a := turn + TAU * k / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		var o := Vector3(-d.z, 0, d.x) * 0.07
		var c := Vector3(x, y - 0.6, z)
		for f: float in [-1.0, 1.0]:
			_quad("steel", c + d * 0.1 - o, c + d * 0.68 - o * 1.2, c + d * 0.68 + o * 1.2, c + d * 0.1 + o, Vector3(0, f, 0), Color("e8e6de"))


## Đèn máng trần sáng ban đêm, kèm đèn điểm nếu `reach` > 0.
func _tube_lamp(x: float, y: float, z: float, l: float, along_z := false, reach := 0.0, energy_col := Color("fff1d8")) -> void:
	var h := Vector3(0.07, 0, l * 0.5) if along_z else Vector3(l * 0.5, 0, 0.07)
	_box3("trim", Vector3(x, y - 0.05, z) - h * 1.05, Vector3(x, y, z) + h * 1.05, Color("eceae4"))
	_box3("bulb", Vector3(x, y - 0.075, z) - h * 0.95, Vector3(x, y - 0.05, z) + h * 0.95, Color("fff6e2"))
	if reach > 0.0:
		_light(Vector3(x, y - 0.5, z), reach, energy_col)


## Bảng treo tường: khung, nền, tiêu đề, dòng chữ giả (vạch). Mặt z, quay +z.
func _poster(x: float, y: float, z: float, w: float, h: float, face: Color, title: String, ink: Color, lines := 6, frame := Color("c9ccca")) -> void:
	_box3("trim", Vector3(x - w * 0.5 - 0.03, y - h * 0.5 - 0.03, z), Vector3(x + w * 0.5 + 0.03, y + h * 0.5 + 0.03, z + 0.03), frame)
	_face_q("plain", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z + 0.036, face)
	if title != "":
		_label(title, Vector3(x, y + h * 0.5 - h * 0.12, z + 0.05), Vector3.BACK, h * 0.11, w * 0.9, ink, 35.0, 4)
	for k in lines:
		var yy := y + h * 0.5 - h * (0.27 + 0.66 * k / maxf(lines, 1))
		_face_q("plain", x - w * 0.42, x - w * 0.42 + w * (0.84 if k % 3 != 2 else 0.5), yy - h * 0.012, yy + h * 0.012, z + 0.042, ink.lerp(face, 0.45))


## Cánh cửa gỗ/nhôm đóng trên mặt z quay +z.
func _leaf_door(x: float, z: float, w: float, h: float, col: Color, title := "", glass := true) -> void:
	_box3("trim", Vector3(x - w * 0.5 - 0.07, 0, z), Vector3(x + w * 0.5 + 0.07, h + 0.07, z + 0.03), col.darkened(0.25))
	_box3("trim", Vector3(x - w * 0.5, 0.01, z + 0.03), Vector3(x + w * 0.5, h, z + 0.05), col)
	_box3("trim", Vector3(x - 0.006, 0.02, z + 0.05), Vector3(x + 0.006, h, z + 0.054), col.darkened(0.4))
	for s: float in [-1.0, 1.0]:
		if glass:
			_face_q("pane", x + s * w * 0.25 - w * 0.17, x + s * w * 0.25 + w * 0.17, h * 0.5, h * 0.92, z + 0.053, Color("c9d6d2").darkened(0.3))
		_box3("steel", Vector3(x + s * 0.09 - 0.012, 0.95, z + 0.05), Vector3(x + s * 0.09 + 0.012, 1.15, z + 0.1), Color("c9ccca"))
	if title != "":
		_sign(x, h + 0.32, z, minf(w + 0.7, 0.13 * title.length() + 0.3), 0.3, title, Color("1f4f9a"), Color("f3f4f2"))


## Biển nhỏ gắn tường hoặc treo: nền màu, một dòng chữ.
func _sign(x: float, y: float, z: float, w: float, h: float, text: String, face: Color, ink: Color, far := 40.0) -> void:
	_box3("trim", Vector3(x - w * 0.5, y - h * 0.5, z), Vector3(x + w * 0.5, y + h * 0.5, z + 0.04), face)
	_label(text, Vector3(x, y, z + 0.055), Vector3.BACK, h * 0.5, w * 0.92, ink, far, 5)


# ---------- xe có sơn riêng ----------

## Sọc, chữ, đèn ưu tiên trên xe CarModels tại khung `t` (đầu xe +z). job: "police" hoặc "ambulance".
func _livery(t: Transform3D, kind: int, job: String) -> void:
	var keep := _xf
	_xf = t
	var s: Vector3 = CarModels.SIZE[kind]
	var hw := s.x * 0.5 + 0.012
	var roof := s.y + 0.005
	var blue := Color("1f57b5")
	var red := Color("c9231f")
	for e: float in [-1.0, 1.0]:
		var side := func(z0: float, z1: float, y0: float, y1: float, col: Color, off := 0.0) -> void:
			_quad("plain", Vector3(e * (hw + off), y0, z0), Vector3(e * (hw + off), y0, z1), Vector3(e * (hw + off), y1, z1), Vector3(e * (hw + off), y1, z0), Vector3(e, 0, 0), col)
		var o := Vector3(e, 0, 0)
		if job == "police":
			side.call(-s.z * 0.40, s.z * 0.36, 0.62, 0.78, blue)
			side.call(-s.z * 0.40, s.z * 0.36, 0.80, 0.83, red)
			_label("CẢNH SÁT", Vector3(e * (hw + 0.012), 0.70, -0.15), o, 0.12, 1.3, Color.WHITE, 60.0, 4)
		else:
			side.call(-s.z * 0.44, s.z * 0.30, 0.74, 0.90, red)
			side.call(-s.z * 0.44, s.z * 0.30, 0.66, 0.69, red)
			_label("CẤP CỨU", Vector3(e * (hw + 0.012), 1.06, -0.5), o, 0.22, 1.5, red, 80.0, 6)
			var c := Vector3(e * (hw - 0.10), 1.72, -1.95)
			for q: Vector2 in [Vector2(0.24, 0.08), Vector2(0.08, 0.24)]:
				_quad("plain", c + Vector3(e * 0.12, -q.y, -q.x), c + Vector3(e * 0.12, -q.y, q.x), c + Vector3(e * 0.12, q.y, q.x), c + Vector3(e * 0.12, q.y, -q.x), o, red)
	var zb := 0.05 if kind != 4 else 0.9
	_box3("trim", Vector3(-0.55, roof - 0.02, zb - 0.13), Vector3(0.55, roof + 0.04, zb + 0.13), Color("22262a"))
	_box3("bulb", Vector3(-0.53, roof + 0.04, zb - 0.11), Vector3(-0.08, roof + 0.14, zb + 0.11), Color("ff3b30") if job == "police" else Color("3f7dff"))
	_box3("bulb", Vector3(0.08, roof + 0.04, zb - 0.11), Vector3(0.53, roof + 0.14, zb + 0.11), Color("3f7dff"))
	_box3("trim", Vector3(-0.08, roof + 0.04, zb - 0.1), Vector3(0.08, roof + 0.12, zb + 0.1), Color("d9dcdc"))
	_xf = keep


## Cột điện bê tông li tâm với xà, sứ, hòm công tơ.
func _pole(p: Vector2, d: Vector2, h: float) -> Vector3:
	var keep := _xf
	_xf = Transform3D.IDENTITY
	var y := _h(p)
	var o := d.orthogonal()
	_tube(_v(p, y - 0.4), _v(p, y + h), 0.17, 0.11, Color("8f8a80"), "wall", 10)
	_wall_hit(_v(p - d * 0.15, y), _v(p + d * 0.15, y), 3.5)
	_wall_hit(_v(p - o * 0.15, y), _v(p + o * 0.15, y), 3.5)
	for yy: float in [h - 0.4, h - 1.1]:
		_strut(_v(p - o * 0.7, y + yy), _v(p + o * 0.7, y + yy), 0.08, Color("6f767a"))
		for e: float in [-0.6, -0.2, 0.2, 0.6]:
			_tube(_v(p + o * e, y + yy + 0.04), _v(p + o * e, y + yy + 0.2), 0.045, 0.03, Color("7a3f2c"), "trim", 6)
	for k in 2:
		_box3("trim", _v(p + d * 0.2, y + 1.7 + 0.75 * k) + Vector3(-0.2, 0, -0.2), _v(p + d * 0.2, y + 2.25 + 0.75 * k) + Vector3(0.2, 0, 0.2), Color("c5c9c7"))
	_xf = keep
	return _v(p, y + h)


## Cây lớn: [x, z, kiểu, bán kính tán, cao, xoay]; kiểu 0 xanh ô liu, 1 xanh nõn, 2 tán đỏ tía, 3 xanh vàng, 4 phượng (mẫu của Landmarks._big_trees).
func _grow(list: Array) -> void:
	data = {"big_trees": []}
	for t: Array in list:
		data.big_trees.append(t + [null])
	_big_trees(leaf_mat)
	var body := StaticBody3D.new()
	body.name = "TreeBody"
	add_child(body)
	for t: Array in list:
		var c := CylinderShape3D.new()
		c.radius = maxf(0.18, 0.34 * float(t[3]) / 7.5)
		c.height = 3.0
		var s := CollisionShape3D.new()
		s.shape = c
		s.position = Vector3(t[0], _h(Vector2(t[0], -float(t[1]))) + 1.4, -float(t[1]))
		body.add_child(s)


## Cau vua bên hè: [x, z, cỡ].
func _royal(list: Array) -> void:
	if palm.size() != 2:
		return
	var at := []
	var body := StaticBody3D.new()
	body.name = "PalmBody"
	add_child(body)
	for q: Array in list:
		var p := Vector2(q[0], -float(q[1]))
		at.append(_spin(p, _h(p) - 0.05, float(q[2])))
		var c := CylinderShape3D.new()
		c.radius = 0.26 * float(q[2])
		c.height = 3.0
		var s := CollisionShape3D.new()
		s.shape = c
		s.position = _v(p, _h(p) + 1.4)
		body.add_child(s)
	for lod in 2:
		_multi("Royal%d" % lod, palm[lod], at, 80.0, [0.0, 110.0][lod], [110.0, 1400.0][lod])
