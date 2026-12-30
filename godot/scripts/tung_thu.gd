class_name TungThu
extends Fort
## Bãi tắm Tùng Thu, Phố Tùng Thu ven núi và lối xuống bãi (khu nhà dân đầu phố vẽ bằng Neighbourhood, data/tung_dinh_ground.json).
## Vị trí, kích thước mặt bằng: đo trên ảnh Esri 08/01/2026 (tools/tung_thu.py -> data/tung_thu_ground.json). Vật liệu, màu, kiểu lan can,
## kè, dù, nhà chòi, thuyền, máy xúc: theo ảnh khách chụp trên Google Maps tới 12/2026 (chỉ để xem).
## ESTIMATED: mọi chiều cao, số bàn ghế, mặt đứng nhà, chỗ đặt cột đèn. TRANG TRÍ: người, xe, thuyền, bụi cây, gạch vụn, biển chỉ đường, biển tên ở đầu dốc.

const GALV := Color("a3abae")
const KERB := Color("bdbab1")
const PAVE := Color("c3c0b8")
const TEAL := Color("1f7f86")
const GREEN_STEEL := Color("1f3d33")
const PLANK := Color("8b6b4c")
const VILLA := [[-877.0, 412.0], [0.77, 0.64], 18.0, 11.0]
const ANNEXES := [[[-893.0, 399.0], [0.77, 0.64], 9.5, 7.0], [[-886.5, 424.0], [0.77, 0.64], 8.0, 6.5]]
const DINER := [[-868.5, 367.0], [1.0, 0.0], 30.0, 15.0]
const STALLS := [[-839.5, 356.5], [1.0, 0.0], 13.0, 5.0]
const PAVILION := [[-783.0, 366.0], [1.0, 0.0], 20.0, 16.0]
const HUT := [[-730.5, 143.0], [0.12, 0.99], 11.5, 7.5]
const KIOSK := [[-880.0, 562.0], [-0.03, 1.0], 6.0, 3.6]

var spec := {}
var palm: Array = [] # lưới cây dừa gần và xa của palms.gd
var _fr: Array = [] # mặt cắt đường mỗi 2,5 m: x, z, cao, hướng ra biển
var _leaf_mat: Material
var _shapes: Beaches


static func _corners(b: Array, grow := 0.0) -> Array:
	var c := Vector2(b[0][0], b[0][1])
	var u := Vector2(b[1][0], b[1][1]).normalized()
	var n := u.orthogonal()
	var l := float(b[2]) * 0.5 + grow
	var w := float(b[3]) * 0.5 + grow
	return [c - u * l - n * w, c + u * l - n * w, c + u * l + n * w, c - u * l + n * w]


## Nhà vẽ bằng mô hình riêng, dạng {id, ring}: để cây và đồ đường phố tránh ra.
static func footprints(_d: Dictionary) -> Array:
	var out := []
	var k := 0
	for b: Array in [VILLA, DINER, STALLS, PAVILION, HUT, KIOSK] + ANNEXES:
		var ring := []
		for p: Vector2 in _corners(b):
			ring.append([p.x, p.y])
		out.append({"id": "tung-thu/%d" % k, "ring": ring})
		k += 1
	return out


func raise_beach(base: Landmarks, leaf_mat: Material, car_mat: Material) -> void:
	spec = terrain.tung
	if spec.is_empty():
		return
	_rng.seed = 2608
	_fr = spec.frames
	_leaf_mat = leaf_mat
	_shapes = Beaches.new()
	_mats = base._mats.duplicate()
	_cloth = base._cloth
	_mats.erase("pool")
	_mats.erase("net")
	_mats.merge({
		"earth": Pbr.surface(4.0, 2.6, 0.9, 0.95),
		"cast": Pbr.surface(12.0, 2.8, 0.9, 0.92),
		"gravel": Pbr.surface(Pbr.L_ROCK, 1.4, 0.8, 0.95),
		"straw": Pbr.surface(Pbr.L_PALM_BARK, 0.6, 1.0, 0.95, true),
		"slab": Pbr.surface(6.0, 1.6, 0.8, 0.9),
		"crushed": Pbr.surface(4.0, 1.3, 1.6, 0.95),
		"stone": Pbr.surface(Pbr.L_PLASTER, 2.0, 0.12, 0.4),
	})
	for k in 4: # Phố Tùng Thu chia đoạn để phần khuất không phải vẽ
		_part("Road%d" % k, _road_side.bind(lerpf(96.0, 626.0, k / 4.0), lerpf(96.0, 626.0, (k + 1) / 4.0)))
	_part("Entry", _entry)
	_part("Diner", _diner)
	_part("Villa", _villa)
	_part("Pavilion", _pavilion)
	_part("Yard", _yard_things)
	_part("Sand", _sand_things)
	_part("East", _east_shore)
	_part("Slope", _cleared_slope)
	_copies_all()
	_plants_all()
	_vehicles(car_mat)
	_people()
	_paths()
	_shapes.free()


# ---------- tiện ích ----------

func _part(prefix: String, make: Callable) -> void:
	super._part("Tung" + prefix, make)


func _gh(p: Vector2) -> float:
	return terrain.surface_at(p.x, p.y)


static func _gl(points: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in points:
		r.append(Vector2(p[0], -float(p[1])))
	return r


## Điểm ở mét `s` dọc Phố Tùng Thu, lệch `o` mét khỏi tim (+ ra biển), cao hơn mặt đường `up`.
func _at_road(s: float, o: float, up := 0.0) -> Vector3:
	var k := clampf(s / 2.5, 0.0, _fr.size() - 1.001)
	var i := int(k)
	var t := k - i
	var a: Array = _fr[i]
	var b: Array = _fr[i + 1]
	return Vector3(lerpf(float(a[0]) + float(a[3]) * o, float(b[0]) + float(b[3]) * o, t), lerpf(a[2], b[2], t) + up, -lerpf(float(a[1]) + float(a[4]) * o, float(b[1]) + float(b[4]) * o, t))


## Độ lệch của điểm so với tim Phố Tùng Thu (+ ra biển); INF khi ở xa hơn 30 m.
func _off_road(p: Vector2) -> float:
	var best := 30.0
	var out := INF
	for i in _fr.size() - 1:
		var a := Vector2(_fr[i][0], -float(_fr[i][1]))
		if absf(a.x - p.x) > 33.0 or absf(a.y - p.y) > 33.0:
			continue
		var d := Geometry2D.get_closest_point_to_segment(p, a, Vector2(_fr[i + 1][0], -float(_fr[i + 1][1]))).distance_to(p)
		if d < best:
			best = d
			out = d * signf((p - a).dot(Vector2(_fr[i][3], -float(_fr[i][4]))))
	return out


func _road_p(s: float, o: float) -> Vector2:
	var v := _at_road(s, o)
	return Vector2(v.x, v.z)


## Kéo một mặt cắt dọc đường: prof = [[lệch, cao], …] liệt kê theo chiều mặt ngoài ở bên trái; faces = [vật liệu, màu, có va chạm] mỗi cạnh.
func _sweep(s0: float, s1: float, step: float, prof: Array, faces: Array) -> void:
	var n := maxi(1, roundi((s1 - s0) / step))
	for i in n:
		var a := lerpf(s0, s1, float(i) / n)
		var b := lerpf(s0, s1, float(i + 1) / n)
		for k in faces.size():
			var f: Array = faces[k]
			if f.is_empty():
				continue
			var p: Array = prof[k]
			var q: Array = prof[k + 1]
			var v := [_at_road(a, p[0], p[1]), _at_road(b, p[0], p[1]), _at_road(b, q[0], q[1]), _at_road(a, q[0], q[1])]
			var out := _at_road(a, 1.0) - _at_road(a, 0.0)
			out.y = 0.0
			var d := Vector2(float(q[0]) - float(p[0]), float(q[1]) - float(p[1])).normalized()
			_quad(f[0], v[0], v[1], v[2], v[3], (out * -d.y + Vector3.UP * d.x).normalized(), f[1])
			if f[2]:
				_solid(v[0], v[1], v[2], v[3])


## Phủ đa giác lên đúng các tam giác 1,25 m của mặt đất (khít, không xuyên, không hở).
func _drape_area(mat: String, ring: PackedVector2Array, up: float, col: Color, vary := 0.0) -> void:
	const S := 1.25
	var ox := float(terrain.focus.x0)
	var oz := -float(terrain.focus.zTop)
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	for j in range(floori((box.position.y - oz) / S), ceili((box.end.y - oz) / S)):
		for i in range(floori((box.position.x - ox) / S), ceili((box.end.x - ox) / S)):
			var a := Vector2(ox + i * S, oz + j * S)
			var c := [a, a + Vector2(S, 0), a + Vector2(0, S), a + Vector2(S, S)]
			if not Rect2(a, Vector2(S, S)).intersects(box):
				continue
			var h := [_gh(c[0]), _gh(c[1]), _gh(c[2]), _gh(c[3])]
			var tone := col.darkened(vary * fposmod(sin(i * 12.9898 + j * 78.233) * 43758.5453, 1.0)) if vary > 0.0 else col
			for t: Array in [[0, 1, 2], [1, 3, 2]]:
				var pa := _v(c[t[0]], h[t[0]])
				var pb := _v(c[t[1]], h[t[1]])
				var pc := _v(c[t[2]], h[t[2]])
				var n := (pb - pa).cross(pc - pa).normalized()
				if n.y < 0.0:
					n = -n
				var tri := PackedVector2Array([c[t[0]], c[t[1]], c[t[2]]])
				for piece in Geometry2D.intersect_polygons(tri, ring):
					var idx := Geometry2D.triangulate_polygon(piece)
					for q in range(0, idx.size(), 3):
						var w: Array[Vector3] = []
						for e in 3:
							var p := piece[idx[q + e]]
							w.append(Vector3(p.x, pa.y - (n.x * (p.x - pa.x) + n.z * (p.y - pa.z)) / n.y + up, p.y))
						_tri(mat, w[0], w[1], w[2], n, tone)


## Khung riêng của một khối chữ nhật: gốc ở góc, trục u dọc, trục n rộng. Trả về cao độ nền (cao hơn chỗ đất cao nhất dưới nhà).
func _seat_on(b: Array, front: Vector2, lift := 0.14) -> float:
	var c := _g(b[0])
	_u = Vector2(b[1][0], -float(b[1][1])).normalized()
	_n = _u.orthogonal()
	if _n.dot(front) < 0.0:
		_n = -_n
	_o = c - _u * float(b[2]) * 0.5 - _n * float(b[3]) * 0.5
	var top := -INF
	for i in 7:
		for j in 5:
			top = maxf(top, _gh(_p(float(b[2]) * i / 6.0, float(b[3]) * j / 4.0)))
	return top + lift


func _omni(p: Vector3, reach: float, energy: float, col := Color("ffdca6"), far := 90.0) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = reach
	l.omni_attenuation = 0.95
	l.light_energy = energy
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = far
	l.distance_fade_length = 25.0
	l.visible = false
	add_child(l)
	lamps.append(l)


# ---------- Phố Tùng Thu ----------

func _road_side(s0: float, s1: float) -> void:
	var w0 := float(spec.walkS[0])
	var w1 := float(spec.walkS[1])
	# Phía núi: bó vỉa sơn đỏ trắng từng mét (ảnh 12/2026).
	var n := roundi(s1 - s0)
	for i in n:
		var a := lerpf(s0, s1, float(i) / n)
		var b := lerpf(s0, s1, float(i + 1) / n)
		var col := Color("b23a31") if i % 2 == 0 else Color("e6e4dd")
		_sweep(a, b, b - a, [[-5.36, -0.15], [-5.36, 0.21], [-5.09, 0.19], [-5.09, -0.05]], [["concrete", col.darkened(0.08), false], ["concrete", col, true], ["concrete", col.darkened(0.04), true]])
	# Phía biển: vỉa hè lát đá xám, gờ bê tông, ống thép mạ kẽm lớn trên cọc thấp.
	var a0 := maxf(s0, w0)
	var a1 := minf(s1, w1)
	if a1 > a0 + 1.0:
		_sweep(a0, a1, 2.5, [[5.02, -0.05], [5.02, 0.17], [5.24, 0.17], [8.42, 0.15], [8.42, 0.66], [8.80, 0.66], [8.80, -0.06], [9.08, -0.06]],
			[["cast", KERB, true], ["cast", KERB.lightened(0.12), true], ["slab", PAVE, true], ["cast", CONC, true], ["cast", CONC.lightened(0.05), true], ["cast", CONC.darkened(0.1), true], ["cast", CONC.darkened(0.2), false]])
		var m := maxi(1, roundi((a1 - a0) / 5.0))
		for i in m:
			var a := lerpf(a0, a1, float(i) / m)
			var b := lerpf(a0, a1, float(i + 1) / m)
			for k in 2:
				var c := lerpf(a, b, k * 0.5)
				_tube("steel", _at_road(c, 8.61, 0.62), _at_road(c, 8.61, 1.06), [[0.0, 0.11], [0.02, 0.11], [0.02, 0.05], [0.44, 0.05]], GALV.darkened(0.12), 8)
			_tube("steel", _at_road(a, 8.61, 1.12), _at_road(b, 8.61, 1.12), [[0.0, 0.082], [_at_road(a, 8.61).distance_to(_at_road(b, 8.61)), 0.082]], GALV, 10)
			_tube("steel", _at_road(b, 8.61, 1.12) - (_at_road(b, 8.61) - _at_road(a, 8.61)).normalized() * 0.09, _at_road(b, 8.61, 1.12) + (_at_road(b, 8.61) - _at_road(a, 8.61)).normalized() * 0.09, [[0.0, 0.094], [0.18, 0.094]], GALV.darkened(0.15), 10)
			var p := _at_road(a, 8.61, 0.6)
			var q := _at_road(b, 8.61, 0.6)
			_wall_hit(p, q, 0.62)
		# Tường chắn: từ chân đất lên mép vỉa hè; đoạn đầu là taluy cây bụi nên tường chỉ lộ thấp.
		var k := maxi(1, roundi((a1 - a0) / 2.5))
		for i in k:
			var a := lerpf(a0, a1, float(i) / k)
			var b := lerpf(a0, a1, float(i + 1) / k)
			var va := _road_p(a, 9.08)
			var vb := _road_p(b, 9.08)
			var nn := (_road_p(a, 10.0) - _road_p(a, 9.0)).normalized()
			var ga := minf(_gh(va), _gh(_road_p(a, 9.9))) - 0.6
			var gb := minf(_gh(vb), _gh(_road_p(b, 9.9))) - 0.6
			var ya := _at_road(a, 0.0).y - 0.06
			var yb := _at_road(b, 0.0).y - 0.06
			_old_wall("cast", va, vb, minf(ga, ya - 0.5), minf(gb, yb - 0.5), ya, yb, nn)
			if i % 4 == 2:
				_panel("trim", va + nn * 0.02, vb + nn * 0.02 - (vb - va) * 0.985, minf(ga, ya - 0.5), ya, nn, Color("55524b")) # khe co giãn
			if i % 2 == 1 and ya - ga > 2.2: # lỗ thoát nước và vệt ẩm bên dưới
				var c := va.lerp(vb, 0.5) + nn * 0.02
				var d := (vb - va).normalized()
				var yh := lerpf(ga, ya, 0.42)
				_panel("trim", c - d * 0.05, c + d * 0.05, yh, yh + 0.1, nn, Color("1f1f1d"))
				_panel("trim", c - d * 0.04, c + d * 0.05, yh - 0.7, yh, nn, Color("6f6b5f"))
		for e: Array in [[w0, -1.0], [w1, 1.0]]: # hai đầu vỉa hè: dốc nối xuống lề đường
			var s := float(e[0])
			if s < s0 - 0.1 or s > s1 + 0.1 or (s == w1 and s1 < w1) or (s == w0 and s0 > w0):
				continue
			var f := s + float(e[1]) * 1.5
			var r := [_at_road(s, 5.02, 0.17), _at_road(s, 8.42, 0.15), _at_road(f, 8.42, -0.02), _at_road(f, 5.02, -0.02)]
			_quad("slab", r[0], r[1], r[2], r[3], Vector3.UP, PAVE.darkened(0.06))
			_solid(r[0], r[1], r[2], r[3])
			var o := (_road_p(f, 5.0) - _road_p(s, 5.0)).normalized()
			_panel("cast", _road_p(s, 8.42), _road_p(s, 9.08), _at_road(s, 0.0).y - 1.6, _at_road(s, 0.0).y + 0.66, o, CONC)
			_wall_hit(_at_road(s, 8.42, -0.5), _at_road(s, 9.08, -0.5), 1.8)
	# Đèn cao áp mạ kẽm chỉ đứng phía núi, cần vươn ra lòng đường (ảnh); khoảng cách 32 m ESTIMATED.
	var s := ceilf((s0 - 112.0) / 32.0) * 32.0 + 112.0
	while s < s1:
		_street_lamp(s)
		s += 32.0
	for e: Array in [[150.0, -1.0], [604.0, 1.0]]: # biển tam giác báo đường cong (trang trí)
		if float(e[0]) >= s0 and float(e[0]) < s1:
			_curve_sign(float(e[0]), float(e[1]))


func _street_lamp(s: float) -> void:
	var p := _road_p(s, -6.35)
	var y := maxf(_gh(p), _at_road(s, 0.0).y - 0.2)
	var d := (_road_p(s, 0.0) - p).normalized()
	_block("cast", p, d, 0.55, 0.55, y - 0.5, y + 0.16, Color("a9a69d"), true)
	_tube("steel", _v(p, y + 0.1), _v(p, y + 8.0), [[0.0, 0.16], [0.03, 0.16], [0.03, 0.095], [7.9, 0.055]], GALV, 10)
	var prev := _v(p, y + 8.0)
	for k in 4: # cần cong
		var t := (k + 1) / 4.0
		var q := _v(p + d * 2.1 * t, y + 8.0 + 0.85 * sin(t * PI * 0.5))
		_strut(prev, q, 0.06, GALV)
		prev = q
	var c := Vector2(prev.x, prev.z) + d * 0.32
	_block("steel", c, d, 0.75, 0.3, prev.y - 0.05, prev.y + 0.07, Color("6f757a"))
	_block("bulb", c, d, 0.55, 0.22, prev.y - 0.075, prev.y - 0.05, Color("fff0d2"))
	_quad("bulb", _v(c - d * 0.27 - d.orthogonal() * 0.1, prev.y - 0.076), _v(c + d * 0.27 - d.orthogonal() * 0.1, prev.y - 0.076), _v(c + d * 0.27 + d.orthogonal() * 0.1, prev.y - 0.076), _v(c - d * 0.27 + d.orthogonal() * 0.1, prev.y - 0.076), Vector3.DOWN, Color("fff0d2"))
	for k in 4:
		_wall_hit(_v(p + Vector2.from_angle(TAU * k / 4.0) * 0.14, y), _v(p + Vector2.from_angle(TAU * (k + 1) / 4.0) * 0.14, y), 2.6)
	_omni(_v(c, prev.y - 0.4), 17.0, 3.4, Color("ffe2b0"), 130.0)


func _curve_sign(s: float, way: float) -> void:
	var p := _road_p(s, -6.2)
	var y := _gh(p)
	var out := (_road_p(s + way * 2.0, 0.0) - _road_p(s, 0.0)).normalized()
	var d := out.orthogonal()
	_tube("steel", _v(p, y - 0.4), _v(p, y + 2.9), [[0.0, 0.04], [3.3, 0.04]], Color("d9d9d4"), 8)
	var f := p + out * 0.05
	for e: Array in [[0.45, 0.0, Color("c23028")], [0.34, 0.006, Color("f2c62f")]]:
		var r := float(e[0])
		var q := f + out * float(e[1])
		_tri("plain", _v(q - d * r, y + 2.35 - r * 0.5 + 0.2), _v(q + d * r, y + 2.35 - r * 0.5 + 0.2), _v(q, y + 2.55 + r * 1.05), _d3(out), e[2])
	var pts := [[-0.04, 2.42], [-0.02, 2.55], [0.05, 2.63], [0.07, 2.72]]
	for k in pts.size() - 1:
		_strut(_v(f + out * 0.012 + d * float(pts[k][0]), y + float(pts[k][1])), _v(f + out * 0.012 + d * float(pts[k + 1][0]), y + float(pts[k + 1][1])), 0.045, Color("1d1d1d"))


# ---------- đầu dốc xuống bãi ----------

func _low_wall(points: Array, h: float, w: float, col: Color, solid := true) -> void:
	var line := _gl(points)
	for i in line.size() - 1:
		var n := maxi(1, ceili(line[i].distance_to(line[i + 1]) / 2.0))
		for k in n:
			var a := line[i].lerp(line[i + 1], float(k) / n)
			var b := line[i].lerp(line[i + 1], float(k + 1) / n)
			var d := (b - a).normalized()
			var o := d.orthogonal() * w * 0.5
			var ya := _gh(a)
			var yb := _gh(b)
			for s: float in [-1.0, 1.0]:
				_quad("cast", _v(a + o * s, ya - 0.7), _v(b + o * s, yb - 0.7), _v(b + o * s, yb + h), _v(a + o * s, ya + h), _d3(o * s).normalized(), col)
			_quad("cast", _v(a - o, ya + h), _v(b - o, yb + h), _v(b + o, yb + h), _v(a + o, ya + h), Vector3.UP, col.lightened(0.08))
			if solid:
				_solid(_v(a - o, ya + h), _v(b - o, yb + h), _v(b + o, yb + h), _v(a + o, ya + h))
				for s: float in [-1.0, 1.0]:
					_solid(_v(a + o * s, ya - 0.7), _v(b + o * s, yb - 0.7), _v(b + o * s, yb + h), _v(a + o * s, ya + h))
	for e in [0, line.size() - 1]:
		var y := _gh(line[e])
		_post(line[e], y - 0.5, y + h + 0.12, w + 0.16, col.lightened(0.04), "cast")


func _entry() -> void:
	# Gờ thấp quanh khoảnh đất cạnh đường và hai bên dốc (ảnh Esri: vệt sáng mảnh).
	_low_wall([[-857.0, 480.6], [-842.0, 473.8], [-820.0, 464.2], [-803.5, 456.4]], 0.42, 0.25, Color("c9c5b8"))
	_low_wall([[-856.0, 449.6], [-846.0, 455.0], [-835.0, 457.4], [-822.0, 456.4]], 0.5, 0.22, Color("c9c5b8"))
	_low_wall([[-865.6, 478.0], [-865.2, 466.0], [-864.0, 452.0]], 0.45, 0.25, Color("c9c5b8"))
	# Trụ cổng, thanh chắn đang mở, biển tên bãi (vị trí trụ theo ảnh Esri, chữ trên biển là TRANG TRÍ).
	var a := _g([-867.2, 487.0])
	var b := _g([-855.6, 484.6])
	for p: Vector2 in [a, b]:
		var y := _gh(p)
		_block("wall", p, Vector2.RIGHT, 0.55, 0.55, y - 0.6, y + 2.1, Color("e9e2cf"), true)
		_block("cast", p, Vector2.RIGHT, 0.75, 0.75, y + 2.1, y + 2.24, Color("8f4b3c"))
		_block("cast", p, Vector2.RIGHT, 0.65, 0.65, y - 0.6, y + 0.3, Color("8f8c84"))
	var yb := _gh(b)
	_strut(_v(b + Vector2(-0.45, 0), yb + 0.95), _v(b + Vector2(-0.75, 0.2), yb + 5.6), 0.09, Color("d8433a"))
	_block("steel", b + Vector2(-0.45, 0), Vector2.RIGHT, 0.3, 0.3, yb - 0.1, yb + 1.05, Color("d9b23c"), true)
	var out := (_road_p(505.0, 0.0) - _g([-853.0, 484.0])).normalized()
	var c := _g([-852.2, 481.8])
	var d := out.orthogonal()
	var y := maxf(_gh(c), _gh(c + d * 2.0))
	for s: float in [-2.3, 2.3]:
		_tube("steel", _v(c + d * s, y - 1.2), _v(c + d * s, y + 3.3), [[0.0, 0.07], [4.5, 0.07]], Color("e2e2dc"), 8)
		_wall_hit(_v(c + d * s, y - 0.5), _v(c + d * (s + 0.1), y - 0.5), 2.6)
	_block("steel", c, d, 5.2, 0.12, y + 1.75, y + 3.25, Color("e9ebe8"))
	for s: float in [-1.0, 1.0]: # hai mặt biển đều đọc được
		var f := c + out * s * 0.066
		_panel("trim", f - d * 2.5, f + d * 2.5, y + 1.83, y + 3.17, out * s, Color("1c6f9c"))
		_panel("trim", f + out * s * 0.004 - d * 2.5, f + out * s * 0.004 + d * 2.5, y + 1.83, y + 1.95, out * s, Color("f0c441"))
		_label("BÃI TẮM TÙNG THU", _v(f + out * s * 0.012, y + 2.72), _d3(out * s), 0.52, 4.6, Color("f6f6f2"), 170.0, 8)
		_label("Tung Thu Beach", _v(f + out * s * 0.012, y + 2.2), _d3(out * s), 0.26, 3.4, Color("dcecf2"), 90.0)
	# Quán tôn nhỏ bên đường ở đầu bắc (Esri: mái nhỏ).
	var ky := _seat_on(KIOSK, _road_p(560.0, 0.0) - _g(KIOSK[0]), 0.06)
	var l := float(KIOSK[2])
	var w := float(KIOSK[3])
	_box("cast", 0, l, 0, w, ky - 0.8, ky, Color("a9a59a"), true)
	for q: Array in [[0.0, l, 0.0, 0.12], [0.0, 0.12, 0.0, w * 0.6], [l - 0.12, l, 0.0, w * 0.6]]:
		_box("sheet", q[0], q[1], q[2], q[3], ky, ky + 2.5, Color("6f93a5"), true)
	for sx: float in [0.1, l - 0.1]:
		_box("steel", sx - 0.04, sx + 0.04, w - 0.14, w - 0.06, ky, ky + 2.5, Color("8d9296"))
	_quad("sheet", _q(-0.4, -0.3, ky + 2.5), _q(l + 0.4, -0.3, ky + 2.5), _q(l + 0.4, w + 0.6, ky + 2.85), _q(-0.4, w + 0.6, ky + 2.85), Vector3.UP, Color("8a9ea6"))
	_quad("sheet", _q(-0.4, -0.3, ky + 2.48), _q(l + 0.4, -0.3, ky + 2.48), _q(l + 0.4, w + 0.6, ky + 2.83), _q(-0.4, w + 0.6, ky + 2.83), Vector3.DOWN, Color("6d7b80"))
	_box("wood", 0.5, l - 0.5, w * 0.62, w * 0.62 + 0.55, ky, ky + 0.95, Color("9a7a58"), true)
	for k in 10:
		var bottle: Color = [Color("c94f42"), Color("5f8c52"), Color("8fb7c9"), Color("d9a441")][k % 4]
		_tube("trim", _q(0.9 + 0.44 * k, w * 0.62 + 0.25, ky + 0.95), _q(0.9 + 0.44 * k, w * 0.62 + 0.25, ky + 1.3), [[0.0, 0.035], [0.18, 0.035], [0.23, 0.014], [0.29, 0.014], [0.29, 0.0]], bottle, 7)


# ---------- nhà hàng và dãy quầy ----------

func _dining_set(s: float, t: float, y: float, col: Color) -> void:
	_box("wood", s - 0.75, s + 0.75, t - 0.42, t + 0.42, y + 0.70, y + 0.75, col, true)
	for e: Array in [[-0.6, -0.3], [0.6, -0.3], [-0.6, 0.3], [0.6, 0.3]]:
		_box("wood", s + e[0] - 0.03, s + e[0] + 0.03, t + e[1] - 0.03, t + e[1] + 0.03, y, y + 0.7, col.darkened(0.2))
	for sx: float in [-0.38, 0.38]:
		for tz: float in [-1.0, 1.0]:
			_box("wood", s + sx - 0.2, s + sx + 0.2, t + tz * 0.72 - 0.2, t + tz * 0.72 + 0.2, y + 0.42, y + 0.46, col.lightened(0.06))
			_box("wood", s + sx - 0.2, s + sx + 0.2, t + tz * 0.92 - 0.02, t + tz * 0.92 + 0.02, y + 0.46, y + 0.88, col.lightened(0.02))
			_box("wood", s + sx - 0.17, s + sx - 0.13, t + tz * 0.72 - 0.17, t + tz * 0.72 + 0.17, y, y + 0.42, col.darkened(0.25))
			_box("wood", s + sx + 0.13, s + sx + 0.17, t + tz * 0.72 - 0.17, t + tz * 0.72 + 0.17, y, y + 0.42, col.darkened(0.25))


func _diner() -> void:
	var y := _seat_on(DINER, Vector2(0, 1)) # mặt trước nhìn ra biển (nam)
	var l := float(DINER[2])
	var w := float(DINER[3])
	_box("cast", -0.4, l + 0.4, -0.4, w + 0.6, y - 1.0, y, Color("a8a398"), true)
	_box("tile", 0.0, l, 0.0, w, y, y + 0.012, Color("a7644a"))
	# Khung thép sẫm, mái tôn hai lớp màu xám than, diềm trước xanh rêu (ảnh Esri: mái sẫm 31 x 16 m).
	for i in 7:
		var s := 0.25 + (l - 0.5) * i / 6.0
		for t: float in [0.2, w * 0.36, w * 0.68, w - 0.2]:
			_box("steel", s - 0.07, s + 0.07, t - 0.07, t + 0.07, y, y + 3.2, Color("3a3f3f"))
			_hit_box(s - 0.09, s + 0.09, t - 0.09, t + 0.09, y, y + 2.6)
		_box("steel", s - 0.05, s + 0.05, 0.0, w, y + 3.12, y + 3.26, Color("3a3f3f"))
	_ridge_roof("sheet", -0.7, l + 0.7, -0.6, w + 0.9, y + 3.3, 2.1, Color("4b5054"), true, true)
	_quad("plain", _q(-0.6, -0.5, y + 3.27), _q(l + 0.6, -0.5, y + 3.27), _q(l + 0.6, w + 0.8, y + 3.27), _q(-0.6, w + 0.8, y + 3.27), Vector3.DOWN, Color("6b6259"))
	# Khối bếp phía sau, quầy pha chế.
	_box("wall", 0.4, 11.4, 0.4, 5.0, y, y + 3.1, Color("e7dfcb"), true)
	_window(_p(3.0, 5.0), _u, _n, y + 1.0, 2.2, 1.3, 3, Color("3b4a45"))
	_door(_p(6.6, 5.0), _u, _n, y, 1.1, 2.2, Color("3b4a45"))
	_window(_p(9.4, 5.0), _u, _n, y + 1.0, 2.2, 1.3, 3, Color("3b4a45"))
	_box("wood", 13.4, 19.6, 3.4, 4.1, y, y + 1.08, Color("7a5638"), true)
	_box("wood", 13.2, 19.8, 3.3, 4.25, y + 1.08, y + 1.14, Color("4d3526"))
	_box("wood", 13.4, 19.6, 0.5, 0.85, y, y + 2.3, Color("5a402d"), true)
	for k in 26:
		var bottle: Color = [Color("8fb7c9"), Color("b5793a"), Color("5f8c52"), Color("c94f42"), Color("e6dcc0")][k % 5]
		_tube("trim", _q(13.7 + 0.22 * k, 0.9, y + 1.42), _q(13.7 + 0.22 * k, 0.9, y + 1.75), [[0.0, 0.035], [0.16, 0.035], [0.21, 0.014], [0.27, 0.014], [0.27, 0.0]], bottle, 6)
	for k in 6:
		_tube("wood", _q(14.0 + 1.0 * k, 4.75, y), _q(14.0 + 1.0 * k, 4.75, y + 0.75), [[0.0, 0.16], [0.03, 0.16], [0.03, 0.03], [0.7, 0.03], [0.7, 0.17], [0.75, 0.17], [0.75, 0.0]], Color("3f2f25"), 10)
	for i in 6:
		for j in 2:
			_dining_set(2.9 + 4.85 * i, 8.0 + 4.2 * j, y + 0.012, Color("8a6547"))
	# Lan can gỗ thấp phía trước, chừa hai lối vào có bậc; dây đèn vàng dưới diềm mái.
	for e: Array in [[0.3, 8.4], [11.0, 19.0], [21.6, l - 0.3]]:
		_railing(_p(e[0], w + 0.35), _p(e[1], w + 0.35), y, Color("6b4b34"))
	for s: float in [9.7, 20.3]:
		_box("cast", s - 1.2, s + 1.2, w + 0.6, w + 0.95, y - 0.9, y - 0.12, Color("b3aea2"), true)
		_box("cast", s - 1.2, s + 1.2, w + 0.95, w + 1.3, y - 0.9, y - 0.24, Color("b3aea2"), true)
	for i in 6:
		_bulbs(_q(l * i / 6.0, w + 0.75, y + 3.1), _q(l * (i + 1) / 6.0, w + 0.75, y + 3.1))
	for i in 5:
		for t: float in [6.5, 11.5]:
			var c := _q(3.5 + 5.7 * i, t, y + 2.75)
			_tube("steel", c + Vector3.UP * 0.5, c, [[0.0, 0.01], [0.34, 0.01], [0.34, 0.05], [0.5, 0.2]], Color("2e312f"), 10)
			_block("bulb", Vector2(c.x, c.z), _u, 0.16, 0.16, c.y + 0.0, c.y + 0.1, Color("ffd99a"))
	_omni(_q(7.5, 9.0, y + 2.6), 13.0, 1.8)
	_omni(_q(22.5, 9.0, y + 2.6), 13.0, 1.8)
	_stalls()


func _stalls() -> void:
	var y := _seat_on(STALLS, Vector2(0, 1), 0.08)
	var l := float(STALLS[2])
	var w := float(STALLS[3])
	var N3 := _face()
	_box("cast", -0.2, l + 0.2, -0.2, w + 0.2, y - 0.9, y, Color("b1ab9f"), true)
	_box("sheet", 0.0, l, 0.0, 0.12, y, y + 2.7, Color("d7d9d4"), true)
	for s: float in [0.0, l * 0.5 - 0.05, l - 0.1]:
		_box("sheet", s, s + 0.1, 0.0, w * 0.62, y, y + 2.7, Color("d7d9d4"), true)
		_box("steel", s, s + 0.1, w - 0.14, w - 0.04, y, y + 2.75, Color("8d9296"))
	for f: float in [1.0, -1.0]:
		_quad("sheet", _q(-0.4, -0.4, y + 2.7 + 0.01 * f), _q(l + 0.4, -0.4, y + 2.7 + 0.01 * f), _q(l + 0.4, w + 0.5, y + 3.0 + 0.01 * f), _q(-0.4, w + 0.5, y + 3.0 + 0.01 * f), Vector3.UP * f, Color("3f7fb0"))
	# Bảng xanh chữ trắng, viền dây đèn vàng (ảnh 12/2026).
	_box("trim", 0.4, l - 0.4, w + 0.54, w + 0.64, y + 2.68, y + 3.86, Color("1f5fae"))
	_label("NHÀ HÀNG TÙNG THU", _q(l * 0.5, w + 0.655, y + 3.42), N3, 0.5, l - 2.0, Color("f7f7f2"), 150.0, 8)
	_label("Hải sản tươi sống · Đồ uống", _q(l * 0.5, w + 0.655, y + 2.87), N3, 0.17, l - 4.0, Color("ffe38a"), 70.0)
	for e: Array in [[0.4, l - 0.4, 3.78], [0.4, l - 0.4, 2.52]]:
		_bulbs(_q(e[0], w + 0.7, y + e[2] + 0.12), _q((float(e[0]) + float(e[1])) * 0.5, w + 0.7, y + e[2] + 0.12))
		_bulbs(_q((float(e[0]) + float(e[1])) * 0.5, w + 0.7, y + e[2] + 0.12), _q(e[1], w + 0.7, y + e[2] + 0.12))
	for k in 2: # hai quầy: mặt quầy, tủ mát, thùng xốp
		var s := 0.6 + k * l * 0.5
		_box("wood", s, s + 4.0, w * 0.66, w * 0.66 + 0.6, y, y + 0.95, [Color("b9c7c2"), Color("d9b06a")][k], true)
		_box("trim", s + 4.35, s + 5.05, 1.0, 1.65, y, y + 1.9, Color("c23b32") if k == 0 else Color("2d62a8"), true)
		_panel("glass", _p(s + 4.4, 1.665), _p(s + 5.0, 1.665), y + 0.35, y + 1.75, _n, Color("8fa9ae"))
		for i in 7:
			_box("trim", s + 0.2 + 0.52 * i, s + 0.6 + 0.52 * i, w * 0.66 + 0.1, w * 0.66 + 0.42, y + 0.95, y + 1.1 + 0.05 * (i % 3), [Color("e8762c"), Color("6fa64a"), Color("e3c13c"), Color("d9d9d2")][(i + k) % 4])
	_omni(_q(l * 0.5, w + 1.0, y + 2.4), 10.0, 1.6)


# ---------- biệt thự và nhà mái hồng sau vườn dừa ----------

func _villa() -> void:
	var sea := Vector2(0.64, 0.77).normalized() # mặt trước nhìn ra sân và biển (đông nam, tọa độ Godot)
	var y := _seat_on(VILLA, sea, 0.5)
	var l := float(VILLA[2])
	var w := float(VILLA[3])
	var white := Color("f2efe6")
	_box("cast", -0.3, l + 0.3, -0.3, w + 2.4, y - 2.4, y, Color("9c988d"), true)
	_box("wall", 0.0, l, 0.0, w, y, y + 7.0, white, true)
	_box("trim", -0.08, l + 0.08, -0.08, w + 0.08, y + 3.35, y + 3.6, Color("d8d2c2"))
	_hip("tile", _p(l * 0.5, w * 0.5), _u, l + 2.0, w + 2.0, y + 7.0, 3.1, Color("6f8396")) # mái dốc xanh xám (Esri + ảnh)
	# Hiên hai tầng phía trước: cột tròn, lan can, cửa kính.
	_box("cast", 0.0, l, w, w + 2.2, y + 3.4, y + 3.6, Color("e4dfd2"), true, true)
	for i in 6:
		var s := 0.35 + (l - 0.7) * i / 5.0
		_tube("wall", _q(s, w + 1.95, y), _q(s, w + 1.95, y + 7.0), [[0.0, 0.24], [0.12, 0.24], [0.16, 0.17], [3.3, 0.15], [3.6, 0.17], [6.9, 0.15], [7.0, 0.2]], white, 12)
		_hit_box(s - 0.17, s + 0.17, w + 1.78, w + 2.12, y, y + 2.8)
		if i < 5:
			var e := 0.35 + (l - 0.7) * (i + 1) / 5.0
			var m := (s + e) * 0.5
			for k in 7:
				_box("trim", lerpf(s, e, (k + 1) / 8.0) - 0.03, lerpf(s, e, (k + 1) / 8.0) + 0.03, w + 1.92, w + 1.98, y + 3.6, y + 4.5, Color("dfe3e3"))
			_box("trim", s, e, w + 1.9, w + 2.0, y + 4.48, y + 4.56, Color("c9b28c"))
			for f in 2:
				if i == 2:
					_door(_p(m, w), _u, _n, y + 0.02 + 3.6 * f, 1.9, 2.4, Color("5a3a2a"))
				else:
					_window(_p(m, w), _u, _n, y + 0.75 + 3.6 * f, 1.8, 1.6, 2, Color("5a3a2a"))
	_wall_hit(_q(0, w + 1.95, y + 3.6), _q(l, w + 1.95, y + 3.6), 1.0)
	for t: float in [w * 0.28, w * 0.72]:
		for f in 2:
			_window(_p(0, t), _n, -_u, y + 0.95 + 3.6 * f, 1.4, 1.4, 2, Color("5a3a2a"))
			_window(_p(l, t), _n, _u, y + 0.95 + 3.6 * f, 1.4, 1.4, 2, Color("5a3a2a"))
	for i in 4:
		for f in 2:
			_window(_p(l * (i + 0.5) / 4.0, 0), _u, -_n, y + 1.1 + 3.6 * f, 1.3, 1.2, 2, Color("5a3a2a"))
	for k in 4: # bậc trước hiên
		_box("cast", l * 0.5 - 1.6, l * 0.5 + 1.6, w + 2.4 + 0.3 * k, w + 2.7 + 0.3 * k, y - 2.2, y - 0.15 * (k + 1), Color("c9c4b7"), true)
	_omni(_q(l * 0.5, w + 1.2, y + 2.8), 9.0, 1.3)
	for k in 2: # hai nhà mái ngói hồng một tầng
		var b: Array = ANNEXES[k]
		var ay := _seat_on(b, sea, 0.3)
		var al := float(b[2])
		var aw := float(b[3])
		_box("cast", -0.2, al + 0.2, -0.2, aw + 0.2, ay - 2.2, ay, Color("9c988d"), true)
		_box("wall", 0.0, al, 0.0, aw, ay, ay + 3.3, Color("f0ebe0"), true)
		_hip("tile", _p(al * 0.5, aw * 0.5), _u, al + 1.5, aw + 1.5, ay + 3.3, 2.1, Color("c98d84"))
		_door(_p(al * 0.5, aw), _u, _n, ay, 1.5, 2.3, Color("2f6b5b"))
		for s: float in [al * 0.2, al * 0.8]:
			_window(_p(s, aw), _u, _n, ay + 0.95, 1.5, 1.35, 2, Color("2f6b5b"))
			_window(_p(s, 0), _u, -_n, ay + 1.05, 1.2, 1.1, 2, Color("2f6b5b"))
		_window(_p(0, aw * 0.5), _n, -_u, ay + 1.0, 1.3, 1.2, 2, Color("2f6b5b"))
		_window(_p(al, aw * 0.5), _n, _u, ay + 1.0, 1.3, 1.2, 2, Color("2f6b5b"))


# ---------- nhà chòi phía đông ----------

func _pavilion() -> void:
	var y := _seat_on(PAVILION, Vector2(0, 1), 0.38)
	var l := float(PAVILION[2])
	var w := float(PAVILION[3])
	# Sàn gỗ, cả dải sàn hở phía biển (Esri: dải sáng z 350–358).
	_box("cast", 0.0, l, 0.0, w, y - 1.2, y - 0.08, Color("8d897f"), true)
	_box("wood", 0.0, l, 0.0, w, y - 0.08, y, PLANK, true)
	_box("wood", 0.0, l, w, w + 7.5, y - 0.9, y - 0.05, PLANK.lightened(0.16), true)
	for k in 42:
		_box("trim", l * k / 42.0 - 0.012, l * k / 42.0 + 0.012, w + 0.02, w + 7.48, y - 0.05, y - 0.046, PLANK.darkened(0.45))
	# Cột vuông xanh sẫm, mái phẳng hơi dốc diềm xanh (ảnh nhìn từ bãi cát 12/2026).
	for i in 6:
		var s := 0.2 + (l - 0.4) * i / 5.0
		for t: float in [0.2, w * 0.34, w * 0.67, w - 0.2]:
			_box("steel", s - 0.08, s + 0.08, t - 0.08, t + 0.08, y, y + 3.3, GREEN_STEEL)
			_hit_box(s - 0.1, s + 0.1, t - 0.1, t + 0.1, y, y + 2.6)
		_box("steel", s - 0.06, s + 0.06, 0.0, w, y + 3.1, y + 3.28, GREEN_STEEL)
	for t: float in [0.2, w * 0.34, w * 0.67, w - 0.2]:
		_box("steel", 0.0, l, t - 0.05, t + 0.05, y + 3.0, y + 3.12, GREEN_STEEL)
	var a := [_q(-0.8, -0.6, y + 3.35), _q(l + 0.8, -0.6, y + 3.35), _q(l + 0.8, w + 1.2, y + 3.75), _q(-0.8, w + 1.2, y + 3.75)]
	_quad("sheet", a[0], a[1], a[2], a[3], (Vector3.UP - _d3(_n) * 0.02).normalized(), Color("3d4a4a"))
	_quad("plain", a[0] - Vector3.UP * 0.06, a[1] - Vector3.UP * 0.06, a[2] - Vector3.UP * 0.06, a[3] - Vector3.UP * 0.06, Vector3.DOWN, Color("5d5146"))
	_box("trim", -0.8, l + 0.8, w + 1.2, w + 1.26, y + 3.42, y + 3.86, Color("2f7a5c"))
	for s: float in [-0.8, l + 0.74]:
		_box("trim", s, s + 0.06, -0.6, w + 1.2, y + 3.28, y + 3.6, Color("2f7a5c"))
	# Quầy phía sau, vách gỗ, kệ.
	_box("wood", 0.0, l, 0.0, 0.14, y, y + 3.0, Color("4a3a2f"), true)
	_box("wood", 0.0, 0.14, 0.0, w * 0.36, y, y + 3.0, Color("4a3a2f"), true)
	_box("wood", l - 0.14, l, 0.0, w * 0.36, y, y + 3.0, Color("4a3a2f"), true)
	_box("wood", 5.0, 15.0, 2.4, 3.1, y, y + 1.1, Color("6b4b34"), true)
	_box("trim", 4.9, 15.1, 2.32, 3.2, y + 1.1, y + 1.15, Color("d7cdb7"))
	for r in 3:
		_box("wood", 5.0, 15.0, 0.16, 0.46, y + 1.2 + 0.5 * r, y + 1.24 + 0.5 * r, Color("7a5a40"))
		for k in 24:
			var bottle: Color = [Color("8fb7c9"), Color("b5793a"), Color("5f8c52"), Color("c94f42"), Color("e6dcc0")][(k + r * 2) % 5]
			_tube("trim", _q(5.3 + 0.41 * k, 0.3, y + 1.24 + 0.5 * r), _q(5.3 + 0.41 * k, 0.3, y + 1.6 + 0.5 * r), [[0.0, 0.035], [0.16, 0.035], [0.21, 0.014], [0.27, 0.014], [0.27, 0.0]], bottle, 6)
	for i in 4:
		for j in 2:
			_dining_set(2.6 + 4.9 * i, 6.6 + 5.2 * j, y, Color("9b7350"))
	for s: float in [3.2, 13.9, 17.3]: # chừa lối thẳng từ bậc vào trong
		_dining_set(s, w + 3.6, y - 0.05, Color("b08a62"))
	# Hàng rào dây thừng quanh sàn hở, bậc xuống cát.
	var rope := func(p: Vector2, q: Vector2) -> void:
		var n := maxi(1, roundi(p.distance_to(q) / 2.0))
		for k in n + 1:
			var c := p.lerp(q, float(k) / n)
			_tube("wood", _v(c, y - 0.3), _v(c, y + 0.95), [[0.0, 0.06], [1.2, 0.055], [1.25, 0.03], [1.25, 0.0]], Color("5b4636"), 8)
			if k < n:
				var d := p.lerp(q, float(k + 1) / n)
				var last := _v(c, y + 0.85)
				for m in 5:
					var t := (m + 1) / 5.0
					var next := _v(c.lerp(d, t), y + 0.85 - 0.22 * sin(PI * t))
					_strut(last, next, 0.035, Color("cbb68b"))
					last = next
		_wall_hit(_v(p, y - 0.3), _v(q, y - 0.3), 1.2)
	rope.call(_p(0.1, w + 0.2), _p(0.1, w + 7.4))
	rope.call(_p(l - 0.1, w + 0.2), _p(l - 0.1, w + 7.4))
	rope.call(_p(0.1, w + 7.4), _p(l * 0.5 - 1.8, w + 7.4))
	rope.call(_p(l * 0.5 + 1.8, w + 7.4), _p(l - 0.1, w + 7.4))
	for k in 3:
		_box("wood", l * 0.5 - 1.7, l * 0.5 + 1.7, w + 7.5 + 0.34 * k, w + 7.84 + 0.34 * k, y - 1.2, y - 0.05 - 0.15 * (k + 1), PLANK.darkened(0.08), true)
	for k in 3: # bậc phía bãi xe
		_box("cast", l + 0.0 + 0.32 * k, l + 0.32 + 0.32 * k, 8.4, 10.6, y - 1.2, y - 0.13 * (k + 1), Color("b3aea2"), true)
	# Dây đèn mắc chéo trên sàn hở và dọc diềm.
	for i in 4:
		_bulbs(_q(l * i / 4.0, w + 1.1, y + 3.3), _q(l * (i + 1) / 4.0, w + 1.1, y + 3.3))
	for s: float in [0.3, l * 0.5 - 2.0, l * 0.5 + 2.0, l - 0.3]:
		_tube("wood", _q(s, w + 7.2, y - 0.1), _q(s, w + 7.2, y + 3.2), [[0.0, 0.06], [3.3, 0.045]], Color("4a3a2f"), 8)
		_bulbs(_q(s, w + 7.2, y + 3.1), _q(clampf(s, 2.0, l - 2.0), w + 1.2, y + 3.3))
	_omni(_q(5.0, 9.0, y + 2.7), 12.0, 1.7)
	_omni(_q(15.0, 9.0, y + 2.7), 12.0, 1.7)
	_omni(_q(10.0, w + 5.0, y + 2.7), 10.0, 1.2)


# ---------- sân, vườn dừa, bãi xe ----------

func _yard_things() -> void:
	_drape_area("concrete", _gl(spec.concrete), 0.045, Color("b9b4a8"), 0.07)
	# Bãi xe rải đá dăm xám, mép lẫn đất cát (ảnh khách chụp); phần bắc còn đất vàng (Esri).
	_drape_area("crushed", _ragged(_gl([[-850.0, 366.0], [-843.0, 362.5], [-826.0, 361.0], [-808.0, 361.0], [-799.0, 366.0], [-795.5, 380.0], [-797.0, 394.0], [-803.0, 405.0], [-815.0, 403.0], [-826.0, 409.0], [-838.0, 416.0], [-849.0, 417.0], [-851.0, 398.0], [-851.0, 380.0]]), 2.0, 1.1), 0.03, Color("7b8084"), 0.05)
	_drape_area("concrete", _gl(spec.jetty), 0.03, Color("b3aea2"), 0.08)
	# Sân bê tông có một sân chơi xanh viền đỏ 10 x 15 m (Esri).
	_o = _g([-843.0, 447.0])
	_u = Vector2(1, 0)
	_n = Vector2(0, 1)
	_drape_area("concrete", _rect(0, 10, 0, 15), 0.06, Color("a8483b"))
	_drape_area("concrete", _rect(1.6, 8.4, 0.9, 14.1), 0.07, Color("3c7d5c"))
	for e: Array in [[1.95, 8.05, 1.25, 1.29], [1.95, 8.05, 13.71, 13.75], [1.95, 1.99, 1.25, 13.75], [8.01, 8.05, 1.25, 13.75], [2.41, 2.45, 1.25, 13.75], [7.55, 7.59, 1.25, 13.75], [1.95, 8.05, 5.5, 5.54], [1.95, 8.05, 9.46, 9.5], [4.98, 5.02, 1.25, 5.5], [4.98, 5.02, 9.5, 13.75]]:
		_drape_area("trim", _rect(e[0], e[1], e[2], e[3]), 0.08, Color("f2f2ec"))
	var ny := _gh(_p(5, 7.5))
	for s: float in [1.7, 8.3]:
		_tube("steel", _q(s, 7.5, ny), _q(s, 7.5, ny + 1.55), [[0.0, 0.18], [0.05, 0.18], [0.05, 0.03], [1.55, 0.03]], Color("d9d9d4"), 8)
	for k in 9:
		_strut(_q(1.7, 7.5, ny + 0.8 + 0.09 * k), _q(8.3, 7.5, ny + 0.8 + 0.09 * k), 0.008 if k < 8 else 0.04, Color("e9e9e4") if k == 8 else Color("4a4f4a"))
	for k in 34:
		var s := 1.7 + 6.6 * k / 33.0
		_strut(_q(s, 7.5, ny + 0.8), _q(s, 7.5, ny + 1.52), 0.008, Color("4a4f4a"))
	# Rạp trắng trong vườn (Esri) và rạp nhỏ.
	for e: Array in [[[-890.0, 383.0], 10.0, 5.5, Color("f1f1ec")], [[-904.0, 373.0], 4.0, 4.0, Color("eceae2")], [[-822.0, 440.0], 6.0, 4.0, Color("f1f1ec")]]:
		_marquee(_g(e[0]), Vector2(0.86, 0.5) if float(e[1]) > 8.0 else Vector2.RIGHT, e[1], e[2], e[3])
	# Hai nhà vệ sinh di động xanh ngọc ở chân kè (ảnh).
	for p: Array in [[-757.6, 387.0], [-756.0, 384.6]]:
		_toilet(_g(p), Vector2(0.55, 0.83).orthogonal())
	# Đống bạt xanh, chậu cây, thùng rác, ghế đá, ống nước.
	_heap(_g([-760.0, 365.5]), 2.3, 1.1, Color("2f6a55"))
	_heap(_g([-846.5, 420.5]), 1.7, 0.9, Color("3f7fb0"))
	for p: Array in [[-852.0, 353.4], [-826.5, 353.2], [-796.0, 349.0], [-768.0, 349.0], [-816.0, 424.0]]:
		_bin(_g(p))
	for e: Array in [[[-846.0, 351.5], 0.0], [[-822.0, 350.2], 0.15], [[-812.0, 349.6], 0.0], [[-885.0, 356.0], 0.0], [[-896.0, 355.0], 0.2]]:
		_stone_bench(_g(e[0]), Vector2.RIGHT.rotated(float(e[1])))
	# Lối gạch cong trong vườn dừa (ảnh chụp từ trên cao: lối nhỏ giữa các chòi).
	for l: Array in [[[-856.0, 377.5], [-859.0, 386.0], [-866.0, 393.0], [-875.0, 397.0], [-884.0, 396.0], [-892.0, 391.0], [-897.0, 383.0], [-896.0, 373.0], [-891.0, 365.0], [-886.0, 358.0]], [[-857.5, 382.0], [-852.5, 389.0], [-852.0, 400.0], [-854.0, 412.0], [-857.0, 424.0], [-858.0, 432.0]]]:
		var line := _smooth(_gl(l), 3)
		var pts := PackedVector3Array()
		for p in line:
			pts.append(_v(p, 0))
		var e := _edges(pts, 0.6)
		for i in line.size() - 1:
			_drape_area("slab", PackedVector2Array([Vector2(e[0][i].x, e[0][i].z), Vector2(e[0][i + 1].x, e[0][i + 1].z), Vector2(e[1][i + 1].x, e[1][i + 1].z), Vector2(e[1][i].x, e[1][i].z)]), 0.02, Color("b0a797").darkened(0.06 * (i % 3)))
	# Hàng rào tre thấp quanh vườn phía trước nhà mái hồng.
	_picket([[-866.0, 402.5], [-861.0, 407.5], [-860.5, 414.0]], 0.9)
	# Cờ.
	for p: Array in [[-851.0, 356.0], [-794.6, 349.2]]:
		_flag(_g(p), _gh(_g(p)), 5.2, Vector2(0.9, 0.3).normalized(), 1.35, Color("c8202b"), true)
	# Đá lăn dưới chân vách và mép vườn.
	for k in 26:
		var s := _rng.randf_range(200.0, 600.0)
		var p := _road_p(s, -_rng.randf_range(7.9, 8.9))
		_boulder(_v(p, _gh(p) + 0.05), _rng.randf_range(0.25, 0.7))
	for p: Array in [[-921.0, 372.0], [-917.0, 383.0], [-909.0, 396.0], [-905.0, 408.0], [-900.0, 420.0], [-932.0, 350.0], [-927.0, 361.0]]:
		_boulder(_v(_g(p), _gh(_g(p)) + 0.2), _rng.randf_range(0.8, 1.6))


## Mép đất lở không thẳng: chia nhỏ từng cạnh rồi xê dịch.
static func _ragged(ring: PackedVector2Array, gap: float, amp: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := maxi(1, roundi(a.distance_to(b) / gap))
		var o := (b - a).normalized().orthogonal()
		for k in n:
			var p := a.lerp(b, float(k) / n)
			out.append(p + o * amp * (sin(p.x * 0.71 + p.y * 0.33) * 0.6 + sin(p.x * 1.9 - p.y * 1.3) * 0.4))
	return out


static func _smooth(line: PackedVector2Array, times: int) -> PackedVector2Array:
	for k in times:
		var r := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			r.append(line[i].lerp(line[i + 1], 0.25))
			r.append(line[i].lerp(line[i + 1], 0.75))
		r.append(line[line.size() - 1])
		line = r
	return line


func _picket(points: Array, h: float) -> void:
	var col := Color("b79a68")
	for w: Array in _walk(_gl(points), 0.19):
		var y := _gh(w[0])
		_block("wood", w[0], w[1], 0.07, 0.03, y - 0.2, y + h * (0.94 + 0.06 * sin(float(w[2]) * 9.0)), col.darkened(0.12 * fposmod(float(w[2]) * 3.7, 1.0)))
	var line := _gl(points)
	for i in line.size() - 1:
		for k: float in [0.3, 0.72]:
			_strut(_v(line[i], _gh(line[i]) + h * k), _v(line[i + 1], _gh(line[i + 1]) + h * k), 0.045, col.darkened(0.2))
		_wall_hit(_v(line[i], _gh(line[i]) - 0.2), _v(line[i + 1], _gh(line[i + 1]) - 0.2), h + 0.2)


func _marquee(c: Vector2, d: Vector2, l: float, w: float, col: Color) -> void:
	d = d.normalized()
	var o := d.orthogonal()
	var y := _gh(c)
	var n := maxi(1, roundi(l / 5.0))
	for k in n + 1:
		for s: float in [-1.0, 1.0]:
			var p := c + d * (l * k / n - l * 0.5) + o * w * 0.5 * s
			_strut(_v(p, minf(_gh(p), y) - 0.2), _v(p, y + 2.4), 0.06, Color("d0d3d3"))
	var top := func(u: float, s: float, h: float) -> Vector3: return _v(c + d * u + o * s, y + h)
	for s: float in [-1.0, 1.0]:
		var nn := (_d3(o) * s * 0.9 + Vector3.UP * w * 0.5).normalized()
		_quad("plain", top.call(-l * 0.5, s * w * 0.5, 2.4), top.call(l * 0.5, s * w * 0.5, 2.4), top.call(l * 0.5, 0.0, 3.3), top.call(-l * 0.5, 0.0, 3.3), nn, col.darkened(0.03 if s > 0.0 else 0.0))
		_quad("plain", top.call(-l * 0.5, s * w * 0.5, 2.1), top.call(l * 0.5, s * w * 0.5, 2.1), top.call(l * 0.5, s * w * 0.5, 2.4), top.call(-l * 0.5, s * w * 0.5, 2.4), _d3(o) * s, col.darkened(0.08))
		_tri("plain", top.call(s * l * 0.5, -w * 0.5, 2.4), top.call(s * l * 0.5, w * 0.5, 2.4), top.call(s * l * 0.5, 0.0, 3.3), _d3(d) * s, col.darkened(0.06))


func _toilet(c: Vector2, out: Vector2) -> void:
	out = out.normalized()
	var d := out.orthogonal()
	var y := _gh(c)
	_block("plain", c, d, 1.12, 1.12, y - 0.1, y + 2.15, TEAL, true)
	_block("plain", c, d, 1.2, 1.2, y + 2.15, y + 2.3, Color("dfe5e4"))
	_panel("trim", c + out * 0.57 - d * 0.4, c + out * 0.57 + d * 0.4, y + 0.08, y + 2.0, out, TEAL.darkened(0.18))
	_panel("trim", c + out * 0.575 - d * 0.34, c + out * 0.575 + d * 0.34, y + 0.2, y + 1.88, out, TEAL.lightened(0.1))
	_panel("trim", c + out * 0.58 + d * 0.2, c + out * 0.58 + d * 0.28, y + 1.0, y + 1.14, out, Color("e8e8e4"))
	for k in 3:
		_panel("trim", c + out * 0.58 - d * 0.22, c + out * 0.58 + d * 0.22, y + 1.62 + 0.07 * k, y + 1.65 + 0.07 * k, out, TEAL.darkened(0.4))


func _bin(c: Vector2) -> void:
	var y := _gh(c)
	_block("plain", c, Vector2.RIGHT, 0.55, 0.62, y, y + 0.92, Color("2f7d47"), true)
	_block("plain", c, Vector2.RIGHT, 0.62, 0.70, y + 0.92, y + 1.02, Color("e3b430"))


func _stone_bench(c: Vector2, d: Vector2) -> void:
	var y := _gh(c)
	_block("granite", c, d, 1.4, 0.4, y + 0.4, y + 0.48, Color("b9b4a8"), true)
	for s: float in [-0.5, 0.5]:
		_block("granite", c + d * s, d, 0.14, 0.34, y - 0.15, y + 0.4, Color("a29d92"))
	_block("granite", c - d.orthogonal() * 0.2, d, 1.4, 0.07, y + 0.48, y + 0.86, Color("b9b4a8"))


## Đồ đạc phủ bạt: gò thấp có nếp gấp.
func _heap(c: Vector2, r: float, h: float, col: Color) -> void:
	var y := _gh(c)
	var rows := [[1.0, 0.0], [0.86, 0.34], [0.6, 0.78], [0.28, 1.0]]
	const N := 14
	var pts := []
	for e: Array in rows:
		var row := []
		for k in N:
			var a := TAU * k / N
			var q := r * float(e[0]) * (1.0 + 0.10 * sin(a * 3.0 + c.x) + 0.05 * sin(a * 7.0))
			var p := c + Vector2(cos(a) * q, sin(a) * q * 0.72)
			row.append(_v(p, y + h * float(e[1]) * (1.0 + 0.12 * sin(a * 5.0)) - (0.06 if float(e[1]) == 0.0 else 0.0)))
		pts.append(row)
	for i in rows.size() - 1:
		for k in N:
			var a: Vector3 = pts[i][k]
			var b: Vector3 = pts[i][(k + 1) % N]
			var d: Vector3 = pts[i + 1][k]
			var e: Vector3 = pts[i + 1][(k + 1) % N]
			var n := (b - a).cross(d - a).normalized()
			if n.y < 0.0:
				n = -n
			_quad("plain", a, b, e, d, n, col.darkened(0.12 * (k % 2)))
			_solid(a, b, e, d)
	for k in range(1, N - 1):
		_tri("plain", pts[-1][0], pts[-1][k], pts[-1][k + 1], Vector3.UP, col.lightened(0.04))


# ---------- trên cát ----------

## Vỏ thuyền theo khung bất kỳ; mặt cắt [z, nửa rộng, đáy, mép].
func _hull_at(mat: String, t: Transform3D, sections: Array, col: Color, inside: Color, band := Color.TRANSPARENT) -> void:
	for i in range(1, sections.size()):
		var a: Array = sections[i - 1]
		var b: Array = sections[i]
		for s: float in [-1.0, 1.0]:
			var pa := [Vector3(float(a[1]) * 0.25 * s, a[2], a[0]), Vector3(float(a[1]) * 0.82 * s, lerpf(a[2], a[3], 0.45), a[0]), Vector3(float(a[1]) * s, a[3], a[0])]
			var pb := [Vector3(float(b[1]) * 0.25 * s, b[2], b[0]), Vector3(float(b[1]) * 0.82 * s, lerpf(b[2], b[3], 0.45), b[0]), Vector3(float(b[1]) * s, b[3], b[0])]
			for k in 2:
				var n: Vector3 = (Vector3(pb[k]) - Vector3(pa[k])).cross(Vector3(pa[k + 1]) - Vector3(pa[k])).normalized()
				if n.x * s < 0.0:
					n = -n
				_quad(mat, t * Vector3(pa[k]), t * Vector3(pb[k]), t * Vector3(pb[k + 1]), t * Vector3(pa[k + 1]), (t.basis * n).normalized(), band if k == 1 and band.a > 0.0 else col.darkened(0.12 * (1 - k)))
			var ia := Vector3((float(a[1]) - 0.09) * s, float(a[3]) + 0.02, a[0])
			var ib := Vector3((float(b[1]) - 0.09) * s, float(b[3]) + 0.02, b[0])
			_quad(mat, t * Vector3(pa[2]), t * Vector3(pb[2]), t * ib, t * ia, t.basis.y.normalized(), col.lightened(0.12))
		_quad(mat, t * Vector3(-float(a[1]) + 0.09, float(a[3]) - 0.32, a[0]), t * Vector3(float(a[1]) - 0.09, float(a[3]) - 0.32, a[0]), t * Vector3(float(b[1]) - 0.09, float(b[3]) - 0.32, b[0]), t * Vector3(-float(b[1]) + 0.09, float(b[3]) - 0.32, b[0]), t.basis.y.normalized(), inside)


## Thuyền gỗ cũ nằm trên cỏ gần cây phi lao: vỏ nâu, cabin mái ván xám trắng (ảnh 12/2026).
func _old_boat() -> void:
	var c := _g([-751.0, 347.0])
	var t := Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.06) * Basis(Vector3.BACK, 0.05), _v(c, _gh(c) + 0.35))
	_hull_at("wood", t, [[-5.6, 0.95, 0.35, 1.35], [-4.4, 1.35, 0.05, 1.2], [-1.0, 1.65, -0.15, 1.15], [2.4, 1.5, -0.1, 1.2], [4.6, 0.8, 0.15, 1.5], [6.0, 0.06, 0.7, 1.95]], Color("4a3a30"), Color("6b5a49"), Color("5b463a"))
	for s: float in [-1.0, 1.0]:
		for z: float in [-4.6, -2.7, -0.8, 1.1]:
			_strut(t * Vector3(1.2 * s, 1.0, z), t * Vector3(1.25 * s, 2.75, z), 0.09, Color("4a3529"))
		_quad("wood", t * Vector3(1.27 * s, 1.1, -4.6), t * Vector3(1.27 * s, 1.1, 1.1), t * Vector3(1.27 * s, 1.75, 1.1), t * Vector3(1.27 * s, 1.75, -4.6), t.basis.x * s, Color("584638"))
	for k in 13: # mái ván
		var z := -5.1 + 0.52 * k
		_cube("wood", t * Transform3D(Basis(), Vector3(0, 2.82, z)), Vector3(3.1, 0.05, 0.48), Color("b9b6ad").darkened(0.16 * fposmod(k * 0.37, 1.0)))
	for z: float in [-3.6, 0.6]:
		_cube("wood", t * Transform3D(Basis(), Vector3(0, -0.12, z)), Vector3(2.4, 0.3, 0.3), Color("4d4038"))
	_cube_hit(t * Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(2.9, 1.7, 10.6))


func _small_boat(p: Vector2, yaw: float, y: float, col: Color, tilt := 0.0) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt), _v(p, y))
	_hull_at("wood", t, [[-2.3, 0.45, 0.06, 0.55], [-1.2, 0.68, -0.05, 0.48], [0.3, 0.72, -0.08, 0.47], [1.6, 0.46, 0.0, 0.58], [2.5, 0.05, 0.28, 0.8]], col, Color("8b7a62"), col.lightened(0.25))
	for z: float in [-1.4, 0.0, 1.2]:
		_cube("wood", t * Transform3D(Basis(), Vector3(0, 0.36, z)), Vector3(1.05 if z < 1.0 else 0.8, 0.05, 0.26), Color("a08a6c"))
	_strut(t * Vector3(-0.3, 0.5, -1.6), t * Vector3(0.55, 0.62, 1.4), 0.05, Color("b79a68"))


func _sand_things() -> void:
	_old_boat()
	# Thuyền nan nhỏ úp gần mép kè (ảnh 12/2026).
	var p := _g([-760.0, 262.0])
	_small_boat(p, 1.9, _gh(p) + 0.12, Color("3f3a33"), 0.12)
	# Ghế cứu hộ khung thép trắng kiểu thang.
	var c := _g([-856.0, 306.0])
	var y := _gh(c)
	for a: float in [-0.65, 0.65]:
		_strut(_v(c + Vector2(a, 0.95), y - 0.3), _v(c + Vector2(a * 0.75, 0.25), y + 2.6), 0.08, Color("eceae4"))
		_strut(_v(c + Vector2(a, -0.75), y - 0.3), _v(c + Vector2(a * 0.75, -0.35), y + 3.9), 0.08, Color("eceae4"))
	for k in 8:
		_strut(_v(c + Vector2(-0.63, 0.86 - 0.075 * k), y + 0.2 + 0.32 * k), _v(c + Vector2(0.63, 0.86 - 0.075 * k), y + 0.2 + 0.32 * k), 0.05, Color("eceae4"))
	_block("plain", c + Vector2(0, -0.05), Vector2.RIGHT, 1.05, 0.7, y + 2.55, y + 2.64, Color("d2402f"))
	_block("plain", c + Vector2(0, -0.38), Vector2.RIGHT, 1.05, 0.06, y + 2.64, y + 3.35, Color("d2402f"))
	_block("plain", c + Vector2(0, -0.05), Vector2.RIGHT, 1.7, 1.5, y + 3.95, y + 4.02, Color("d2402f"))
	_wall_hit(_v(c + Vector2(-0.65, 0.2), y), _v(c + Vector2(0.65, 0.2), y), 2.4)
	var hull := func(t: Transform3D) -> void: # mô tô nước trên xe kéo
		for s: float in [-0.55, 0.55]:
			_tube("trim", t * Vector3(s - 0.09, 0.3, 0.1), t * Vector3(s + 0.09, 0.3, 0.1), [[0.0, 0.0], [0.0, 0.3], [0.18, 0.3], [0.18, 0.0]], Color("24262a"), 14)
			_strut(t * Vector3(s * 0.8, 0.36, -1.3), t * Vector3(s * 0.15, 0.42, 2.1), 0.07, Color("7d8387"))
		_strut(t * Vector3(-0.55, 0.32, 0.1), t * Vector3(0.55, 0.32, 0.1), 0.07, Color("7d8387"))
	for e: Array in [[[-806.0, 334.0], 2.6], [[-801.5, 335.5], 2.75]]:
		var q := _g(e[0])
		hull.call(Transform3D(Basis(Vector3.UP, float(e[1])), _v(q, _gh(q))))
	# Đống bạt phủ mô tô nước, phao: gần dãy dù trắng.
	_heap(_g([-797.0, 335.5]), 1.5, 1.0, Color("51616c"))
	_heap(_g([-812.5, 336.0]), 1.4, 0.9, Color("3c4a46"))
	# Biển nội quy bãi tắm trên cọc gỗ.
	_wood_sign(_g([-846.0, 343.0]), _gh(_g([-846.0, 343.0])) + 1.0, Vector2(0, -1), 1.7, 0.95, ["NỘI QUY BÃI TẮM", "Không bơi quá phao", "Giữ sạch bãi biển"], 1.0)
	# Giá ván chèo đứng SUP cạnh nhà chòi: vàng, hồng, trắng (ảnh).
	var r := _g([-769.5, 351.5])
	var ry := _gh(r)
	for s: float in [-1.7, 1.7]:
		_strut(_v(r + Vector2(s, 0.5), ry - 0.2), _v(r + Vector2(s, 0.05), ry + 1.5), 0.08, Color("6b4b34"))
		_strut(_v(r + Vector2(s, -0.6), ry - 0.2), _v(r + Vector2(s, 0.05), ry + 1.5), 0.08, Color("6b4b34"))
	_strut(_v(r + Vector2(-1.8, 0.05), ry + 1.5), _v(r + Vector2(1.8, 0.05), ry + 1.5), 0.08, Color("6b4b34"))
	var oval := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		oval.append(Vector2(cos(a) * 0.39 * (1.0 - 0.18 * maxf(sin(a), 0.0)), sin(a) * 1.6))
	for k in 6:
		var col: Color = [Color("f0c52e"), Color("e0568a"), Color("f2f0ea"), Color("f0c52e"), Color("3fa7b5"), Color("e0568a")][k]
		var t := Transform3D(Basis(Vector3.UP, -0.12 + 0.05 * k) * Basis(Vector3.RIGHT, -0.36), _v(r + Vector2(-1.45 + 0.58 * k, 0.62), ry + 1.52))
		_plate("plain", t, oval, 0.1, col)
		_plate("trim", t * Transform3D(Basis(), Vector3(0, -0.2, 0.052)), PackedVector2Array([Vector2(-0.24, -0.55), Vector2(0.24, -0.55), Vector2(0.24, 0.45), Vector2(-0.24, 0.45)]), 0.01, col.darkened(0.55))
	_wall_hit(_v(r + Vector2(-1.8, 0.3), ry), _v(r + Vector2(1.8, 0.3), ry), 1.6)


# ---------- bờ kè đá, đường đất và bến nhỏ phía đông ----------

func _east_shore() -> void:
	# Bến bê tông: tường bến, gờ, cọc neo, vè cầu nhỏ.
	var quay := _gl(spec.quay)
	for i in quay.size() - 1:
		var a := quay[i]
		var b := quay[i + 1]
		var n := (b - a).normalized().orthogonal()
		if _gh((a + b) * 0.5 + n * 3.0) > _gh((a + b) * 0.5 - n * 3.0):
			n = -n
		var k := maxi(1, roundi(a.distance_to(b) / 2.5))
		for j in k:
			var p := a.lerp(b, float(j) / k)
			var q := a.lerp(b, float(j + 1) / k)
			_old_wall("cast", p + n * 0.55, q + n * 0.55, -3.0, -3.0, 2.12, 2.12, n)
			var o := n * 0.55
			_quad("cast", _v(p + o, 2.12), _v(q + o, 2.12), _v(q - n * 0.5, 2.12), _v(p - n * 0.5, 2.12), Vector3.UP, Color("c2bdb0"))
			_quad("cast", _v(p - n * 0.5, 1.6), _v(q - n * 0.5, 1.6), _v(q - n * 0.5, 2.12), _v(p - n * 0.5, 2.12), _d3(-n), Color("aaa598"))
			_solid(_v(p + o, 2.12), _v(q + o, 2.12), _v(q - n * 0.5, 2.12), _v(p - n * 0.5, 2.12))
			_wall_hit(_v(p - n * 0.5, 1.6), _v(q - n * 0.5, 1.6), 0.52)
	for e: Array in [[-745.0, 160.0], [-744.9, 150.5], [-744.8, 137.0]]:
		var p := _g(e)
		_tube("steel", _v(p, 2.1), _v(p, 2.6), [[0.0, 0.17], [0.05, 0.17], [0.05, 0.11], [0.34, 0.11], [0.38, 0.18], [0.46, 0.17], [0.5, 0.0]], Color("4f4a44"), 12)
	# Cầu gỗ ngắn chìa ra biển (Esri: vệt mảnh).
	var a := _g([-744.6, 142.0])
	var b := _g([-754.5, 146.2])
	var d := (b - a).normalized()
	var o := d.orthogonal() * 0.75
	for k in 28:
		var c := a.lerp(b, (k + 0.5) / 28.0)
		_block("wood", c, d.orthogonal(), 1.6, 0.33, 1.98, 2.04, Color("8a7a64").darkened(0.18 * fposmod(k * 0.41, 1.0)))
	_solid(_v(a - o, 2.04), _v(b - o, 2.04), _v(b + o, 2.04), _v(a + o, 2.04))
	for k in 5:
		for s: float in [-1.0, 1.0]:
			var c := a.lerp(b, k / 4.0) + o * s * 0.9
			_tube("wood", _v(c, -3.6), _v(c, 2.5), [[0.0, 0.1], [6.1, 0.085], [6.1, 0.0]], Color("5b4a3a"), 8)
	for s: float in [-1.0, 1.0]:
		_strut(_v(a + o * s * 0.85, 1.9), _v(b + o * s * 0.85, 1.9), 0.14, Color("5b4a3a"))
	# Nhà vàng trên bến (Esri: khối 8 x 12 m).
	var y := _seat_on(HUT, Vector2(-1, 0), 0.12)
	var l := float(HUT[2])
	var w := float(HUT[3])
	_box("cast", -0.3, l + 0.3, -0.3, w + 1.2, y - 1.6, y, Color("a9a59a"), true)
	_box("wall", 0.0, l, 0.0, w, y, y + 3.2, Color("e2c06a"), true)
	_ridge_roof("sheet", -0.4, l + 0.4, -0.5, w + 1.3, y + 3.2, 1.3, Color("8b5a45"), false, false, Color("dcb95f"))
	_box("trim", -0.02, l + 0.02, -0.02, w + 0.02, y, y + 0.5, Color("9a7a3c"))
	_door(_p(2.4, w), _u, _n, y, 1.2, 2.2, Color("3f6f8a"))
	_window(_p(5.6, w), _u, _n, y + 1.0, 1.6, 1.3, 2, Color("3f6f8a"))
	_window(_p(9.2, w), _u, _n, y + 1.0, 1.6, 1.3, 2, Color("3f6f8a"))
	_window(_p(0, w * 0.5), _n, -_u, y + 1.0, 1.4, 1.2, 2, Color("3f6f8a"))
	_window(_p(l, w * 0.5), _n, _u, y + 1.0, 1.4, 1.2, 2, Color("3f6f8a"))
	_omni(_q(4.0, w + 1.4, y + 2.6), 9.0, 1.0)
	# Thùng xốp, phao lưới, lưới đánh cá trên sân bến.
	for k in 14:
		var c := _g([-727.0 + 0.95 * (k % 4) + 0.1 * k, 161.0 + 1.0 * (k / 4)])
		var h := _gh(c)
		_block("plain", c, Vector2.from_angle(0.2 * k), 0.8, 0.55, h - 0.05, h + 0.42 + (0.4 if k % 5 == 0 else 0.0), Color("ecebe4").darkened(0.05 * (k % 3)), true)
	for k in 9:
		var c := _g([-737.5 + 0.75 * (k % 3), 137.0 + 0.7 * (k / 3)])
		var h := _gh(c)
		_tube("plain", _v(c, h), _v(c, h + 0.6), [[0.0, 0.05], [0.1, 0.24], [0.3, 0.31], [0.5, 0.24], [0.6, 0.0]], [Color("e8762c"), Color("3e6fb0"), Color("d9d6cc")][k % 3], 10)
	_heap(_g([-734.0, 162.0]), 1.5, 0.6, Color("3a6b52"))
	if StreetDetails.MODELS:
		_excavator()
	var sea := -0.25
	for e: Array in [[[-757.0, 214.0], 0.4, Color("33506b")], [[-764.0, 204.0], 0.9, Color("6b4a38")], [[-780.0, 193.0], 2.2, Color("3f6b5a")], [[-752.5, 176.0], 0.1, Color("7b3b30")], [[-755.0, 165.0], -0.2, Color("33506b")], [[-750.5, 155.0], 0.15, Color("4a4038")], [[-776.0, 128.0], 1.4, Color("6b4a38")], [[-757.0, 138.0], 0.6, Color("3f6b5a")]]:
		var p := _g(e[0])
		_small_boat(p, e[1], sea + 0.05, e[2])
	# Hai tàu câu nhỏ có mui.
	for e: Array in [[[-790.0, 152.0], 0.5, Color("2f6a9c")], [[-802.0, 120.0], 2.4, Color("2f7d6b")]]:
		var t := Transform3D(Basis(Vector3.UP, float(e[1])), _v(_g(e[0]), sea - 0.1))
		_hull_at("wood", t, [[-4.2, 0.9, 0.1, 1.15], [-2.6, 1.25, -0.3, 1.0], [0.6, 1.35, -0.4, 1.0], [2.8, 0.95, -0.1, 1.2], [4.6, 0.06, 0.6, 1.7]], e[2], Color("9a8a70"), Color("d8d2c0"))
		_cube("wall", t * Transform3D(Basis(), Vector3(0, 1.55, -2.3)), Vector3(1.7, 1.5, 2.2), Color("dfe3df"))
		_cube("glass", t * Transform3D(Basis(), Vector3(0, 1.8, -1.18)), Vector3(1.4, 0.55, 0.04), Color("31424a"))
		_cube("wood", t * Transform3D(Basis(), Vector3(0, 2.36, -1.9)), Vector3(2.1, 0.08, 3.6), Color("b9b6ad"))
		_strut(t * Vector3(0, 2.4, -2.6), t * Vector3(0, 4.4, -2.6), 0.06, Color("8d9296"))


## Máy xúc cũ màu vàng đỗ trên đường đất (ảnh 12/2026).
func _excavator() -> void:
	var c := _g([-725.6, 236.0])
	var t := Transform3D(Basis(Vector3.UP, PI + 0.15), _v(c, _gh(c)))
	var yellow := Color("c79a2b")
	for s: float in [-1.0, 1.0]:
		var track := PackedVector2Array()
		for k in 24:
			var a := TAU * k / 24.0
			track.append(Vector2(clampf(cos(a) * 1.9, -1.55, 1.55) + 0.42 * cos(a), 0.42 + 0.42 * sin(a)))
		_plate("steel", t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.05 * s, 0, 0)), Geometry2D.convex_hull(track).slice(1), 0.5, Color("3b3631"))
		for k in 5:
			_tube("steel", t * Vector3(1.3 * s, 0.4, -1.3 + 0.65 * k), t * Vector3(1.34 * s, 0.4, -1.3 + 0.65 * k), [[0.0, 0.0], [0.0, 0.22], [0.04, 0.22], [0.04, 0.0]], Color("6d5a35"), 10)
	_cube("steel", t * Transform3D(Basis(), Vector3(0, 0.95, 0)), Vector3(1.4, 0.3, 1.4), Color("4b463e"))
	_cube("plain", t * Transform3D(Basis(), Vector3(0.1, 1.55, -0.75)), Vector3(2.4, 0.95, 2.1), yellow)
	_cube("plain", t * Transform3D(Basis(), Vector3(0.1, 1.45, -1.95)), Vector3(2.4, 0.75, 0.5), yellow.darkened(0.25))
	_cube("plain", t * Transform3D(Basis(), Vector3(-0.72, 2.1, 0.55)), Vector3(0.95, 1.75, 1.45), yellow.darkened(0.08))
	for q: Array in [[Vector3(-0.72, 2.35, 1.29), Vector3(0.8, 0.95, 0.03)], [Vector3(-1.21, 2.35, 0.55), Vector3(0.03, 0.9, 1.1)], [Vector3(-0.23, 2.35, 0.55), Vector3(0.03, 0.9, 1.1)]]:
		_cube("glass", t * Transform3D(Basis(), q[0]), q[1], Color("2c3a40"))
	var knee := Vector3(0.35, 4.9, 2.9)
	var root := Vector3(0.35, 1.7, 0.7)
	var tip := Vector3(0.35, 2.3, 4.7)
	for e: Array in [[root, knee, 0.42], [knee, tip, 0.32]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var z := (b - a).normalized()
		var x := Vector3.RIGHT
		_cube("plain", t * Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(0.28, e[2], a.distance_to(b)), yellow)
	_strut(t * Vector3(0.35, 1.5, 1.2), t * Vector3(0.35, 3.4, 2.1), 0.14, Color("8d9296"))
	_strut(t * Vector3(0.35, 4.3, 2.1), t * Vector3(0.35, 4.5, 3.5), 0.11, Color("8d9296"))
	var bucket := PackedVector2Array([Vector2(-0.55, 0.45), Vector2(0.35, 0.5), Vector2(0.55, -0.1), Vector2(0.2, -0.6), Vector2(-0.35, -0.5)])
	_plate("steel", t * Transform3D(Basis(Vector3.UP, -PI * 0.5), tip - Vector3(0, 0.35, 0)), bucket, 0.85, Color("5b5347"))
	for k in 4:
		_strut(t * (tip + Vector3(-0.32 + 0.21 * k, -0.9, 0.15)), t * (tip + Vector3(-0.32 + 0.21 * k, -1.05, -0.12)), 0.07, Color("8d8a80"))
	_cube_hit(t * Transform3D(Basis(), Vector3(0, 1.5, -0.4)), Vector3(2.9, 3.0, 4.0))


# ---------- sườn đất trống phía trên khu nhà dân ----------

## Ảnh vệ tinh 01/2026: khoảnh đất đỏ và gạch vụn trên các nhà cuối ngõ. Nguyên nhân UNKNOWN; gạch vụn, móng cũ là TRANG TRÍ.
func _cleared_slope() -> void:
	var ring := _gl(spec.cleared)
	_drape_area("earth", _ragged(ring, 3.0, 1.6), 0.045, Color("8a6f60"), 0.14)
	for k in 26:
		var p := Vector2(_rng.randf_range(-600.0, -505.0), -_rng.randf_range(255.0, 326.0))
		if not Geometry2D.is_point_in_polygon(p, ring) or not Geometry2D.is_point_in_polygon(p + Vector2(3.0, 0), ring):
			continue
		var d := Vector2.RIGHT.rotated(_rng.randf_range(-0.5, 0.5))
		var l := _rng.randf_range(1.6, 4.0)
		var y := minf(_gh(p - d * l * 0.5), _gh(p + d * l * 0.5))
		var top := maxf(_gh(p - d * l * 0.5), _gh(p + d * l * 0.5)) + _rng.randf_range(0.1, 0.55)
		_block("brick" if k % 3 else "cast", p, d, l, 0.22, y - 0.4, top, Color("b0573f") if k % 3 else Color("b3aea2"), true)
		if k % 2 == 0:
			_block("cast", p + d.orthogonal() * 1.4, d, l * 0.8, 1.6, y - 0.5, y + 0.12, Color("a7a196"), true)


# ---------- vật lặp lại ----------

func _along_shore(gap: float, from_x: float, to_x: float) -> Array: # điểm dọc mép nước, hướng ra biển
	var out := []
	for w: Array in _walk(_gl(spec.shore), gap, gap * 0.5):
		var p: Vector2 = w[0]
		if p.x > from_x and p.x < to_x:
			var n: Vector2 = Vector2(w[1]).orthogonal()
			out.append([p, n if n.y > 0.0 else -n])
	return out


func _folded() -> void:
	_lathe(Vector3.ZERO, Vector3(0, 2.6, 0), [[0.0, 0.03], [1.0, 0.03]], Color("cfcac0"), 1.0, 6)
	_lathe(Vector3(0, 0.95, 0), Vector3(0, 2.75, 0), [[0.0, 0.04], [0.06, 0.15], [0.35, 0.12], [0.4, 0.09], [0.46, 0.13], [0.8, 0.06], [1.0, 0.01]], Color.WHITE, 1.0, 9)


func _lump() -> void: # hòn đá hộc
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var rings := [[-0.42, 0.42], [-0.12, 0.6], [0.2, 0.52], [0.42, 0.22]]
	const N := 7
	var pts := []
	for e: Array in rings:
		var row := []
		for k in N:
			var a := TAU * k / N + 0.3 * float(e[0])
			var q := float(e[1]) * rng.randf_range(0.76, 1.2)
			row.append(Vector3(cos(a) * q, float(e[0]) * rng.randf_range(0.85, 1.15), sin(a) * q * 0.82))
		pts.append(row)
	for i in rings.size() - 1:
		for k in N:
			var a: Vector3 = pts[i][k]
			var b: Vector3 = pts[i][(k + 1) % N]
			var c: Vector3 = pts[i + 1][(k + 1) % N]
			var d: Vector3 = pts[i + 1][k]
			for t: Array in [[a, b, c], [a, c, d]]:
				var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
				if n.dot(t[0] + t[1] + t[2]) < 0.0:
					n = -n
				_tri("_", t[0], t[1], t[2], n, Color.WHITE.darkened(0.22 * rng.randf()))
	for k in range(1, N - 1):
		_tri("_", pts[-1][0], pts[-1][k], pts[-1][k + 1], Vector3.UP, Color.WHITE)


func _brick_bit() -> void:
	_bar("_", Vector3(-0.16, 0, 0), Vector3(0.16, 0, 0), 0.15, 0.1, Color.WHITE)
	_bar("_", Vector3(0.05, 0.02, 0.2), Vector3(0.3, 0.06, 0.32), 0.14, 0.09, Color.WHITE.darkened(0.2))


func _reed() -> void: # bụi cỏ cao: lá mảnh cong ra ngoài
	for k in 26:
		var a := TAU * k * 0.382
		var u := Vector3(cos(a), 0, sin(a))
		var o := u.cross(Vector3.UP) * 0.014
		var lean := 0.22 + 0.045 * (k % 7)
		var h := 0.62 + 0.09 * (k % 5)
		var p0 := u * (0.03 + 0.018 * (k % 8))
		var p1 := p0 + u * lean * 0.45 + Vector3.UP * h * 0.75
		var p2 := p0 + u * lean * 1.1 + Vector3.UP * h
		var n := (Vector3.UP * 0.35 + u).normalized()
		var c := Color.WHITE.darkened(0.3 * fposmod(k * 0.37, 1.0))
		_quad("_", p0 - o, p0 + o, p1 + o, p1 - o, n, c.darkened(0.25))
		_tri("_", p1 - o, p1 + o, p2, n, c)


func _copies_all() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2612
	var kit := _shapes
	# Dù sẫm: 22 chiếc thành hàng trước nhà hàng, dù trắng 8 chiếc trước nhà chòi (Esri); một phần dù đang cụp (ảnh 12/2026).
	var dark: Array[Transform3D] = []
	var shut: Array[Transform3D] = []
	var white: Array[Transform3D] = []
	var beds: Array[Transform3D] = []
	var pale: Array[Transform3D] = []
	var towards := Vector2(0.0, 1.0)
	for k in 22:
		var p := _g([lerpf(-908.0, -830.0, k / 21.0), lerpf(325.0, 324.0, k / 21.0) + 2.0 * sin(k / 21.0 * PI)])
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.0, 1.1)), _v(p, _gh(p) - 0.05))
		if k % 3 == 2:
			shut.append(t)
		else:
			dark.append(t)
		beds.append(_place(p + Vector2(0, 0.5), towards, _gh(p) - 0.02))
	for k in 8:
		var p := _g([lerpf(-802.0, -778.0, k / 7.0), lerpf(323.0, 316.0, k / 7.0)])
		white.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.1), _v(p, _gh(p) - 0.05)))
		pale.append(_place(p + Vector2(-0.1, 0.5), Vector2(-0.28, 0.96), _gh(p) - 0.02))
	_instances("TungDark", _proto(_canvas_umbrella), dark, _cloth, Color("234a3f"), 600.0)
	_instances("TungShut", _proto(_folded), shut, _cloth, Color("27433b"), 400.0)
	_instances("TungWhite", _proto(_canvas_umbrella), white, _cloth, Color("f3f1ea"), 600.0)
	var pair := func(col: Color, frame: Color) -> Callable:
		return func() -> void:
			kit._lounger(-0.62, col, frame)
			kit._lounger(0.62, col, frame)
			kit._bar("_", Vector3(-0.2, 0, -0.3), Vector3(0.2, 0, -0.3), 0.36, 0.42, frame)
	_instances("TungBeds", kit._proto(pair.call(Color("5a5148"), Color("3a3028"))), beds, _mats.wood, Color.WHITE, 260.0)
	_instances("TungBedsLight", kit._proto(pair.call(Color("ece8dc"), Color("a48a6b"))), pale, _cloth, Color.WHITE, 260.0)
	# Chòi lá tròn trong vườn dừa và trước nhà hàng (Esri + ảnh), mỗi chòi một bàn.
	var straw: Array[Transform3D] = []
	for e: Array in [[-881.0, 351.8], [-870.0, 351.8], [-858.0, 351.8], [-895.0, 351.0], [-850.0, 416.0], [-849.5, 406.0], [-849.5, 396.0], [-858.5, 388.0], [-862.0, 398.5], [-872.0, 389.0], [-880.5, 385.0], [-899.5, 366.5], [-905.0, 360.0], [-904.0, 387.0], [-866.0, 383.5], [-855.8, 381.0]]:
		var p := _g(e)
		straw.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.12, 1.3)), _v(p, _gh(p) - 0.1)))
	_instances("TungStraw", _proto(_straw_umbrella), straw, _mats.straw, Color("e2d6c0"), 700.0)
	var set_mesh := kit._proto(func() -> void:
		kit._bar("_", Vector3(-0.55, 0.68, 0), Vector3(0.55, 0.68, 0), 1.1, 0.06, Color("8a6547"))
		kit._bar("_", Vector3(-0.06, 0, 0.12), Vector3(0.06, 0, 0.12), 0.12, 0.68, Color("5b4636"))
		for a in 4:
			var u := Vector3(cos(TAU * a / 4.0), 0, sin(TAU * a / 4.0))
			var o := u.cross(Vector3.UP)
			kit._bar("_", u * 1.0 - o * 0.22 + Vector3.UP * 0.42, u * 1.0 + o * 0.22 + Vector3.UP * 0.42, 0.42, 0.05, Color("7b5a42"))
			kit._bar("_", u * 1.22 - o * 0.22 + Vector3.UP * 0.47, u * 1.22 + o * 0.22 + Vector3.UP * 0.47, 0.05, 0.42, Color("7b5a42"))
			kit._bar("_", u * 1.0 - o * 0.17, u * 1.0 + o * 0.17, 0.3, 0.42, Color("4d3b2e")))
	var sets: Array[Transform3D] = []
	for t in straw:
		sets.append(Transform3D(Basis(Vector3.UP, t.basis.get_euler().y), t.origin + Vector3.UP * 0.1))
	_instances("TungSets", set_mesh, sets, _mats.wood, Color.WHITE, 220.0)
	# Đá hộc: kè phía đông, chân mũi đá phía tây, đầu bãi phía nam bến.
	var stones: Array[Transform3D] = []
	var revet := _gl(spec.revet)
	var box := Rect2(revet[0], Vector2.ZERO)
	for p in revet:
		box = box.expand(p)
	for k in 1500:
		var p := box.position + Vector2(rng.randf(), rng.randf()) * box.size
		if Geometry2D.is_point_in_polygon(p, revet):
			var s := rng.randf_range(0.45, 1.15) * (0.75 if rng.randf() < 0.5 else 1.0)
			stones.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))).scaled(Vector3(s, s * 0.75, s)), _v(p, _gh(p) + 0.08 * s)))
	for e: Array in [[spec.head, 260, 2.6], [spec.south, 90, 2.4]]:
		var line := _gl(e[0])
		for k in int(e[1]):
			var i := rng.randi() % (line.size() - 1)
			var p := line[i].lerp(line[i + 1], rng.randf()) + Vector2(rng.randfn(), rng.randfn()) * float(e[2])
			var h := _gh(p) if terrain.fine_mask(p.x, p.y, 1) < 200 else -9.0
			if h < -1.6 or h > 3.5:
				continue
			var s := rng.randf_range(0.7, 2.1)
			stones.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))).scaled(Vector3(s, s * 0.8, s)), _v(p, h)))
	for k in 520: # vệt đá cuội, vụn san hô sẫm ở góc đông bãi (ảnh 12/2026)
		var u := rng.randf()
		var p := _g([lerpf(-778.0, -750.0, u) + rng.randfn() * 1.2, lerpf(247.0, 236.0, u) + (4.0 if k % 3 else 13.0) + rng.randfn() * 1.1])
		var s := rng.randf_range(0.12, 0.42)
		stones.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.5, s)), _v(p, _gh(p) + 0.02)))
	_instances("TungRocks", _proto(_lump), stones, _mats.gravel, Color("8b877e"), 320.0)
	# Gạch vụn trên sườn đất trống.
	var bits: Array[Transform3D] = []
	var grey: Array[Transform3D] = []
	var ring := _gl(spec.cleared)
	for k in 2600:
		var p := Vector2(rng.randf_range(-620.0, -496.0), -rng.randf_range(248.0, 328.0))
		if Geometry2D.is_point_in_polygon(p, ring):
			var t := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))).scaled(Vector3.ONE * rng.randf_range(0.8, 2.2)), _v(p, _gh(p) + 0.03))
			if rng.randf() < 0.68:
				bits.append(t)
			else:
				grey.append(t)
	_instances("TungBrick", _proto(_brick_bit), bits, _mats.plain, Color("b5583f"), 170.0)
	_instances("TungRubble", _proto(_brick_bit), grey, _mats.plain, Color("bdb8ac"), 170.0)
	# Phao vùng tắm, kayak, mô tô nước, phao chuối.
	var orange: Array[Transform3D] = []
	var pearl: Array[Transform3D] = []
	var i := 0
	for e: Array in _along_shore(6.0, -950.0, -775.0):
		var p: Vector2 = Vector2(e[0]) + Vector2(e[1]) * 46.0
		if terrain.height_at(p.x, p.y) < -0.8:
			(orange if i % 2 == 0 else pearl).append(Transform3D(Basis(Vector3.UP, i * 1.7), _v(p, -0.25)))
			i += 1
	var gloss := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.1, 0.35, true)
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.56
	ball.radial_segments = 10
	ball.rings = 5
	var st := SurfaceTool.new()
	st.append_from(ball, 0, Transform3D(Basis(), Vector3(0, 0.08, 0)))
	st.index()
	var ball_mesh := kit._coloured(st.commit())
	_instances("TungBuoyA", ball_mesh, orange, gloss, Color("e8602c"), 420.0)
	_instances("TungBuoyB", ball_mesh, pearl, gloss, Color("f2f1ec"), 420.0)
	var kayaks: Array[Transform3D] = []
	for k in 5:
		var p := _g([-826.0 + 1.6 * k, 334.0 + 0.3 * k])
		kayaks.append(Transform3D(Basis(Vector3.UP, 0.25), _v(p, _gh(p) + 0.04)))
	kayaks.append(Transform3D(Basis(Vector3.UP, 1.1), _v(_g([-862.0, 243.0]), -0.23)))
	kayaks.append(Transform3D(Basis(Vector3.UP, 2.3), _v(_g([-818.0, 238.0]), -0.23)))
	_instances("TungKayak", kit._proto(kit._kayak), kayaks, gloss, Color("e07a2a"), 420.0)
	var ski: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, 2.6), _v(_g([-806.0, 334.0]), _gh(_g([-806.0, 334.0])) + 0.5)), Transform3D(Basis(Vector3.UP, 2.75), _v(_g([-801.5, 335.5]), _gh(_g([-801.5, 335.5])) + 0.5)), Transform3D(Basis(Vector3.UP, 0.7), _v(_g([-845.0, 216.0]), -0.22))]
	_instances("TungSki", kit._proto(kit._jet_ski), ski, gloss, Color.WHITE, 420.0)
	var banana: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, 1.9), _v(_g([-890.0, 232.0]), -0.2))]
	_instances("TungBanana", kit._proto(kit._banana), banana, gloss, Color.WHITE, 600.0)


# ---------- cây ----------

func _plants_all() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var blocked: Array[PackedVector2Array] = []
	for k in footprints(spec):
		blocked.append_array(Geometry2D.offset_polygon(_gl(k.ring), 1.6))
	for k: Array in [spec.concrete, spec.carPark, spec.jetty]:
		blocked.append(_gl(k))
	var lines := [[_gl(spec.ramp.p), float(spec.ramp.w) * 0.5 + 0.7], [_gl(spec.lane.p), float(spec.lane.w) * 0.5 + 0.4], [_gl(spec.track.p), float(spec.track.w) * 0.5 + 0.3],
		[_smooth(_gl([[-856.0, 377.5], [-859.0, 386.0], [-866.0, 393.0], [-875.0, 397.0], [-884.0, 396.0], [-892.0, 391.0], [-897.0, 383.0], [-896.0, 373.0], [-891.0, 365.0], [-886.0, 358.0]]), 2), 0.9],
		[_smooth(_gl([[-857.5, 382.0], [-852.5, 389.0], [-852.0, 400.0], [-854.0, 412.0], [-857.0, 424.0], [-858.0, 432.0]]), 2), 0.9]]
	var free := func(p: Vector2, pad := 0.0) -> bool:
		var off := _off_road(p)
		if off < 9.3 and off > -6.6: # lòng đường, vỉa hè, lan can
			return false
		for poly in blocked:
			if Geometry2D.is_point_in_polygon(p, poly):
				return false
		for e: Array in lines:
			var l: PackedVector2Array = e[0]
			for i in l.size() - 1:
				if Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1]).distance_to(p) < float(e[1]) + pad:
					return false
		return true
	# Dừa: dày ở vườn phía tây (Esri x -920..-860), một hàng sau bãi, vài cây quanh nhà chòi.
	var spots: Array[Transform3D] = []
	var huts := _gl([[-881.0, 351.8], [-870.0, 351.8], [-858.0, 351.8], [-895.0, 351.0], [-850.0, 416.0], [-849.5, 406.0], [-849.5, 396.0], [-858.5, 388.0], [-862.0, 398.5], [-872.0, 389.0], [-880.5, 385.0], [-899.5, 366.5], [-905.0, 360.0], [-904.0, 387.0], [-866.0, 383.5], [-855.8, 381.0]])
	var add := func(p: Vector2, gap: float) -> void:
		if not free.call(p, 0.4):
			return
		for t in spots:
			if Vector2(t.origin.x, t.origin.z).distance_to(p) < gap:
				return
		for h in huts:
			if h.distance_to(p) < 2.6:
				return
		var s := rng.randf_range(0.72, 1.08)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), _v(p, _gh(p) - 0.2)))
	var garden := _gl([[-921.0, 356.0], [-905.0, 352.0], [-888.0, 352.5], [-886.0, 377.0], [-852.5, 378.0], [-852.0, 431.0], [-866.0, 436.0], [-862.0, 410.0], [-868.0, 398.0], [-886.0, 404.0], [-900.0, 407.0], [-908.0, 392.0], [-915.0, 377.0]])
	for k in 420:
		var p := Vector2(rng.randf_range(-921.0, -852.0), -rng.randf_range(352.0, 436.0))
		if Geometry2D.is_point_in_polygon(p, garden):
			add.call(p, 4.6)
	for e: Array in [[-889.0, 348.6], [-876.0, 348.4], [-864.0, 348.2], [-852.6, 348.2], [-829.0, 352.0], [-821.0, 351.6], [-813.0, 351.0], [-805.0, 350.6], [-797.0, 349.6], [-770.0, 345.4], [-762.0, 341.0], [-768.0, 371.0], [-769.5, 379.0], [-798.0, 383.0], [-776.0, 384.0], [-834.0, 361.5], [-828.0, 368.0], [-850.5, 440.0], [-812.0, 436.0], [-806.0, 430.0]]:
		add.call(_g(e), 3.0)
	_palm_copies(spots)
	# Cây tán rộng sau nhà chòi, dưới chân kè (Esri: tán xanh x -800..-770, z 380..450).
	var big := []
	for e: Array in [[-796.0, 424.5, 0], [-788.0, 431.0, 0], [-786.0, 420.0, 3], [-778.0, 421.0, 0], [-801.0, 433.0, 3], [-782.0, 410.0, 0], [-772.0, 403.0, 0], [-775.0, 396.5, 3], [-808.0, 444.5, 0], [-764.5, 377.0, 3], [-757.0, 371.0, 0], [-869.0, 447.0, 0], [-876.0, 437.0, 0], [-900.0, 411.0, 3], [-911.0, 378.0, 0], [-733.5, 238.0, 0], [-733.0, 214.0, 3], [-733.8, 190.0, 0]]:
		big.append([e[0], e[1], e[2], rng.randf_range(2.9, 4.6), rng.randf_range(5.5, 8.2), rng.randf() * TAU, null])
	data = {"big_trees": big}
	_big_trees(_leaf_mat)
	for c in get_children():
		if str(c.name).begins_with("BigTrees"):
			c.name = "Tung" + str(c.name)
	# Phi lao non cạnh thuyền cũ và cuối bãi (ảnh 12/2026).
	var pine := _leafy([[0.0, 0.75, 0.0, 0.8, 0.8], [0.14, 1.6, 0.05, 0.66, 0.75], [-0.08, 2.4, 0.06, 0.5, 0.75], [0.06, 3.2, 0.0, 0.34, 0.65], [0.0, 3.9, 0.02, 0.18, 0.45]], 30, 0.5, 2.4)
	var pines: Array[Transform3D] = []
	for e: Array in [[-757.5, 351.5, 1.35], [-755.2, 354.0, 1.0], [-744.5, 338.0, 1.15], [-912.0, 346.0, 1.5], [-917.0, 349.5, 1.2], [-906.5, 347.2, 1.3], [-746.0, 326.0, 0.9]]:
		var p := _g(e)
		pines.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(e[2])), _v(p, _gh(p) - 0.1)))
	var pine_mat: ShaderMaterial = _leaf_mat.duplicate()
	pine_mat.set_shader_parameter("tint", Vector3(0.62, 0.74, 0.62))
	_instances("TungPines", pine, pines, pine_mat, Color.WHITE, 400.0)
	# Cỏ cao, cây bụi, thầu dầu: taluy dưới đường, dải đất phía đông, chân vách, quanh vườn.
	var shrubs: Array[Transform3D] = []
	var reeds: Array[Transform3D] = []
	var put := func(p: Vector2, size: float, reed: bool) -> void:
		var off := _off_road(p)
		if off < 9.3 + 0.25 * size and off > -6.6: # không mọc trên lòng đường, vỉa hè
			return
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), _v(p, _gh(p) - 0.06))
		(reeds if reed else shrubs).append(t)
	for k in 720: # phía biển, dưới vỉa hè
		var s := rng.randf_range(140.0, 446.0)
		var p := _road_p(s, 9.6 + absf(rng.randfn()) * (4.2 if s < 262.0 else 1.6))
		if free.call(p, 0.2) and _gh(p) > 1.6:
			put.call(p, rng.randf_range(0.7, 1.5), rng.randf() < 0.55)
	for k in 460: # chân vách và dải cỏ phía núi
		var s := rng.randf_range(104.0, 626.0)
		put.call(_road_p(s, -rng.randf_range(6.9, 8.6)), rng.randf_range(0.45, 1.05), rng.randf() < 0.5)
	for k in 1500: # cây bám từng cụm trên vách xẻ (ảnh: mảng xanh trên đá)
		var s := rng.randf_range(100.0, 622.0)
		var p := _road_p(s, -rng.randf_range(9.0, 26.0))
		if terrain.fine_mask(p.x, p.y, 0) > 60 and sin(p.x * 0.13) + sin(p.y * 0.17 + 1.3) + sin((p.x - p.y) * 0.31) > 0.75:
			put.call(p, rng.randf_range(0.8, 1.7), rng.randf() < 0.25)
	for k in 9500: # bờ tây: ảnh từ trên cao và Esri thấy cây bụi phủ kín từ rừng xuống sát cát, mép nước chỉ hở một dải đá mỏng
		var p := Vector2(rng.randf_range(-1016.0, -922.0), -rng.randf_range(110.0, 366.0))
		if terrain.fine_mask(p.x, p.y, 1) < 50 and terrain.fine_mask(p.x, p.y, 2) == 0 and _gh(p) > 2.3 and (p.x < -930.0 or free.call(p, 1.0)):
			put.call(p, rng.randf_range(1.3, 3.0), false)
	for k in 420: # dải đất đông: giữa kè đá và đường đất
		var p := Vector2(rng.randf_range(-743.0, -719.0), -rng.randf_range(168.0, 318.0))
		if free.call(p, 0.3) and not Geometry2D.is_point_in_polygon(p, _gl(spec.revet)) and _gh(p) < 6.0:
			put.call(p, rng.randf_range(0.7, 1.6), rng.randf() < 0.5)
	for k in 2600: # bãi cỏ quanh thuyền cũ: cỏ dại từng đám, không phẳng như sân cỏ
		var p := Vector2(rng.randf_range(-774.0, -738.0), -rng.randf_range(322.0, 400.0))
		if terrain.fine_mask(p.x, p.y, 1) < 40 and free.call(p, 0.4) and sin(p.x * 0.42) + sin(p.y * 0.37 + 0.8) > -0.4 and p.distance_to(_g([-751.0, 347.0])) > 3.0:
			put.call(p, rng.randf_range(0.28, 0.7), rng.randf() < 0.45)
	for k in 900: # cỏ quanh vườn, mép sân
		var p := Vector2(rng.randf_range(-925.0, -738.0), -rng.randf_range(328.0, 484.0))
		if terrain.fine_mask(p.x, p.y, 1) < 40 and terrain.fine_mask(p.x, p.y, 2) > 0 and free.call(p, 0.3) and rng.randf() < (0.85 if p.x > -765.0 or p.x < -900.0 or -p.y > 430.0 else 0.25):
			put.call(p, rng.randf_range(0.35, 0.9), rng.randf() < 0.6)
	_instances("TungShrubs", _shrub_mesh(), shrubs, _leaf_mat, Color(0.62, 0.70, 0.52), 280.0)
	_instances("TungReeds", _proto(_reed), reeds, _cloth, Color("59702e"), 150.0)
	for c in get_children():
		if c is MultiMeshInstance3D and (str(c.name).begins_with("TungShrubs") or str(c.name).begins_with("TungReeds")):
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _palm_copies(list: Array[Transform3D]) -> void:
	var cells := {}
	for t in list:
		var key := Vector2i(floori(t.origin.x / 60.0), floori(t.origin.z / 60.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(t)
	var body := StaticBody3D.new()
	body.name = "TungPalmTrunks"
	for t in list:
		var shape := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = 0.22
		c.height = 3.0
		shape.shape = c
		shape.position = t.origin + Vector3.UP * 1.4
		body.add_child(shape)
	add_child(body)
	for key: Vector2i in cells:
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = palm[lod]
			mm.instance_count = cells[key].size()
			for i in mm.instance_count:
				mm.set_instance_transform(i, cells[key][i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "TungPalms_%d_%d_lod%d" % [key.x, key.y, lod]
			mmi.multimesh = mm
			mmi.visibility_range_begin = 0.0 if lod == 0 else 95.0
			mmi.visibility_range_end = 95.0 if lod == 0 else 1200.0
			if lod == 1:
				mmi.add_to_group("far_shadow")
			add_child(mmi)
	print("Bãi Tùng Thu: %d cây dừa" % list.size())


# ---------- xe, người, đường đi thử ----------

func _vehicles(car_mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 915
	var maker := StreetDetails.new()
	maker.name = "TungCars"
	add_child(maker)
	var cars: Array = []
	for e: Array in [[-848.0, 411.0, 0.1, 0], [-844.6, 411.4, 0.05, 1], [-838.0, 411.2, 0.12, 0], [-834.6, 411.0, 0.0, 2], [-824.0, 411.0, 0.06, 0], [-810.0, 386.0, 1.62, 1], [-810.3, 390.0, 1.5, 0],
			[-832.0, 462.6, 1.15, 0], [-846.0, 469.2, 1.2, 1], [-815.5, 454.0, 1.1, 0], [-806.0, 449.4, 1.05, 2]]: # 3 xe trắng cạnh đường: Esri
		var p := _g(e)
		cars.append([Transform3D(Basis(Vector3.UP, float(e[2])), _v(p, _gh(p) + 0.03)), Color(0.93, 0.93, 0.92) if float(e[1]) > 430.0 else maker._car_color(rng), e[3]])
	for e: Array in [[232.0, -2.4, PI, 0], [356.0, 2.4, 0.0, 1], [520.0, -2.5, PI, 0]]: # xe đang chạy trên phố, đứng yên (trang trí)
		var v := _at_road(e[0], e[1], 0.04)
		var d := _road_p(float(e[0]) + 1.0, 0.0) - _road_p(e[0], 0.0)
		cars.append([Transform3D(Basis(Vector3.UP, atan2(d.x, d.y) + float(e[2])), v), maker._car_color(rng), e[3]])
	maker._build_cars(cars, car_mat)
	var bikes: Array = []
	for k in 13:
		var p := _g([-846.0 + 0.82 * k, 380.5 + 0.02 * k])
		if rng.randf() < 0.85:
			bikes.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), _v(p, _gh(p) + 0.03)))
	for k in 9:
		var p := _g([-800.6, 361.0 + 0.8 * k])
		bikes.append(Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.12, 0.12)), _v(p, _gh(p) + 0.03)))
	for k in 5:
		var p := _g([-880.6, 547.0 + 0.85 * k])
		bikes.append(Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.1, 0.1)), _v(p, _gh(p) + 0.03)))
	for e: Array in [[188.0, 3.0, 0.0], [300.0, -3.4, PI], [410.0, 3.2, 0.0]]:
		var d := _road_p(float(e[0]) + 1.0, 0.0) - _road_p(e[0], 0.0)
		bikes.append(Transform3D(Basis(Vector3.UP, atan2(d.x, d.y) + float(e[2])), _at_road(e[0], e[1], 0.04)))
	_scooters(bikes, car_mat, rng)
	for c in get_children():
		if str(c.name).begins_with("MarketBikes"):
			c.name = "TungBikes"
	if StreetDetails.MODELS:
		_truck(_at_road(452.0, -2.6, 0.04), _road_p(451.0, 0.0) - _road_p(452.0, 0.0))


## Xe tải ben đậm màu trên phố (ảnh: xe tải chạy ngang bãi).
func _truck(at: Vector3, d: Vector2) -> void:
	_part("Truck", func() -> void:
		var t := Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), at)
		var body := Color("2f6b8a")
		_cube("steel", t * Transform3D(Basis(), Vector3(0, 0.82, -0.2)), Vector3(1.0, 0.24, 6.6), Color("2c2f31"))
		_cube("plain", t * Transform3D(Basis(), Vector3(0, 1.75, 2.35)), Vector3(2.2, 1.9, 1.7), body, true)
		_cube("glass", t * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 2.15, 3.2)), Vector3(1.95, 0.8, 0.05), Color("26343a"))
		for s: float in [-1.0, 1.0]:
			_cube("glass", t * Transform3D(Basis(), Vector3(1.11 * s, 2.15, 2.45)), Vector3(0.03, 0.7, 1.05), Color("26343a"))
			_cube("bulb", t * Transform3D(Basis(), Vector3(0.8 * s, 1.1, 3.22)), Vector3(0.3, 0.2, 0.05), Color("f4efdc"))
			_cube("steel", t * Transform3D(Basis(), Vector3(1.28 * s, 2.3, 3.0)), Vector3(0.12, 0.4, 0.2), Color("2c2f31"))
			for z: float in [2.3, -1.5, -2.7]:
				_tube("trim", t * Vector3(1.12 * s, 0.5, z), t * Vector3(0.8 * s, 0.5, z), [[0.0, 0.0], [0.0, 0.26], [0.02, 0.28], [0.02, 0.5], [0.32, 0.5], [0.32, 0.0]], Color("1e2022"), 16)
			_cube("plain", t * Transform3D(Basis(), Vector3(1.12 * s, 1.72, -1.35)), Vector3(0.08, 1.25, 4.6), Color("3f7a3f"), true)
		for z: float in [0.95, -3.65]:
			_cube("plain", t * Transform3D(Basis(), Vector3(0, 1.72, z)), Vector3(2.24, 1.25, 0.08), Color("3f7a3f"), true)
		_cube("steel", t * Transform3D(Basis(), Vector3(0, 1.08, -1.35)), Vector3(2.2, 0.1, 4.6), Color("3b3f41"))
		_cube("earth", t * Transform3D(Basis(), Vector3(0, 1.95, -1.35)), Vector3(2.1, 0.5, 4.4), Color("8a6a4a")))


func _people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var y := func(p: Vector2) -> float: return _gh(p) + 0.02
	for e: Array in [[-900.0, 318.0], [-886.0, 312.0], [-872.0, 320.0], [-861.0, 300.0], [-846.0, 316.0], [-838.0, 304.0], [-822.0, 326.0], [-810.0, 312.0], [-795.0, 306.0], [-786.0, 322.0], [-774.0, 300.0], [-890.0, 296.0], [-853.0, 345.0], [-833.0, 349.0]]:
		var p := _g(e)
		Crowd.add_group(_v(p, y.call(p)), 2 + rng.randi() % 2, rng)
	for k in 9: # đi dạo dọc mép cát ướt và trên bãi khô
		var x0 := rng.randf_range(-925.0, -800.0)
		var z0 := rng.randf_range(286.0, 320.0)
		var path := PackedVector3Array()
		for i in 7:
			var p := _g([x0 + 6.0 * i, z0 - (0.10 * 6.0 * i if x0 > -860.0 else 0.0)])
			path.append(_v(p, y.call(p)))
		Crowd.add(["nam_tre", "nu_vay", "nu_tre", "be_nam", "nam_so_mi", "be_nu"][k % 6], path, 0.0, false, Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()])
	for e: Array in [[180.0, 250.0, "nu_tre"], [300.0, 380.0, "nam_tre"], [330.0, 260.0, "nu_vay"], [420.0, 360.0, "nam_so_mi"]]: # vỉa hè
		var path := PackedVector3Array()
		var n := ceili(absf(float(e[1]) - float(e[0])) / 5.0)
		for i in n + 1:
			path.append(_at_road(lerpf(e[0], e[1], float(i) / n), 6.9, 0.17))
		Crowd.add(e[2], path, 0.0, false, Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()])
	_seat_on(PAVILION, Vector2(0, 1), 0.38)
	var py := _seat_on(PAVILION, Vector2(0, 1), 0.38)
	Crowd.add_group(_q(9.6, 5.0, py + 0.01), 2, rng)
	Crowd.add_group(_q(16.2, float(PAVILION[3]) + 6.2, py - 0.04), 3, rng)
	var dy := _seat_on(DINER, Vector2(0, 1))
	Crowd.add_group(_q(16.4, 6.4, dy + 0.02), 2, rng)
	Crowd.add("nu_tre", PackedVector3Array([_q(12.6, 6.2, dy + 0.02), _q(25.6, 6.2, dy + 0.02)]), 0.0, false, Color("f2f2ee"))
	for e: Array in [[-839.0, 351.0], [-812.0, 398.0], [-738.0, 152.0], [-862.0, 500.0], [-840.0, 436.0]]:
		var p := _g(e)
		Crowd.add_group(_v(p, y.call(p)), 2, rng)
	# Người tắm: ngâm nước tới ngực.
	var stand: Array = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	for e: Array in _along_shore(3.4, -940.0, -778.0):
		if rng.randf() < 0.45:
			var p: Vector2 = Vector2(e[0]) + Vector2(e[1]) * rng.randf_range(3.0, 24.0)
			stand[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.88, 1.04)), _v(p, maxf(_gh(p), -1.35))))
	var skin := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.1, 0.75)
	for k in 3:
		_instances("TungSwim%d" % k, _proto(_person.bind([Color("d2433a"), Color("2c62b8"), Color("27292e")][k])), stand[k], skin, Color.WHITE, 170.0)


## Đường cho tests/check_catco.gd đi thử (--part=tung).
func _paths() -> void:
	var ground := func(list: Array, gap := 2.0) -> PackedVector3Array:
		var out := PackedVector3Array()
		for w: Array in _walk(_gl(list), gap):
			out.append(_v(w[0], _gh(w[0]) + 0.05))
		return out
	var road := PackedVector3Array()
	var s := 6.0
	while s < 690.0:
		road.append(_at_road(s, 0.0, 0.05))
		s += 2.5
	walk_paths.append(["Phố Tùng Thu từ khu nhà dân ra bãi", road])
	var back := PackedVector3Array(road)
	back.reverse()
	walk_paths.append(["Phố Tùng Thu từ bãi vào khu nhà dân", back])
	var side := PackedVector3Array([_at_road(160.0, 6.8, 0.0)])
	s = 164.0
	while s < 434.0:
		side.append(_at_road(s, 6.8, 0.16 if s > 166.0 and s < 430.0 else 0.0))
		s += 2.0
	walk_paths.append(["vỉa hè ven bãi", side])
	walk_paths.append(["đường -> dốc -> sân -> bãi cát -> mép nước", ground.call([[-864.5, 503.0], [-863.0, 484.0], [-861.5, 470.0], [-860.0, 455.0], [-857.0, 441.0], [-855.0, 420.0], [-853.4, 392.0], [-851.8, 372.0], [-850.6, 350.0], [-853.0, 330.0], [-852.0, 300.0], [-850.0, 274.0]])])
	walk_paths.append(["lối sỏi chân kè", ground.call(spec.lane.p)])
	walk_paths.append(["bãi cát -> đường đất -> bến nhỏ", ground.call([[-772.0, 310.0], [-756.0, 318.0], [-742.0, 303.0], [-732.0, 286.0], [-727.0, 268.0], [-722.4, 250.0], [-722.6, 230.0], [-727.0, 210.0], [-728.5, 185.0], [-733.5, 166.0], [-738.5, 156.0], [-739.0, 141.0]])])
	walk_paths.append(["dọc bãi cát từ tây sang đông", ground.call([[-945.0, 300.0], [-925.0, 312.0], [-890.0, 310.0], [-850.0, 308.0], [-810.0, 300.0], [-780.0, 286.0], [-764.0, 262.0], [-757.0, 244.0]])])
	var y := _seat_on(PAVILION, Vector2(0, 1), 0.38)
	var w := float(PAVILION[3])
	var g := _gh(_p(10.0, w + 9.6))
	walk_paths.append(["cát -> bậc -> nhà chòi", PackedVector3Array([_q(10.0, w + 10.5, _gh(_p(10.0, w + 10.5))), _q(10.0, w + 9.0, g + 0.05), _q(10.0, w + 6.5, y - 0.04), _q(10.0, w + 1.0, y), _q(5.2, w - 1.0, y), _q(5.2, 5.0, y)])])
	var dy := _seat_on(DINER, Vector2(0, 1))
	var dw := float(DINER[3])
	walk_paths.append(["cát -> bậc -> nhà hàng", PackedVector3Array([_q(9.7, dw + 3.0, _gh(_p(9.7, dw + 3.0))), _q(9.7, dw + 1.4, dy - 0.25), _q(9.7, dw - 0.6, dy), _q(10.2, 10.1, dy), _q(12.4, 6.0, dy)])])
	walk_paths.append(["lối gạch vườn dừa", ground.call([[-856.0, 377.5], [-859.0, 386.0], [-866.0, 393.0], [-875.0, 397.0], [-884.0, 396.0], [-892.0, 391.0], [-897.0, 383.0], [-896.0, 373.0], [-891.0, 365.0], [-886.0, 358.0]])])
