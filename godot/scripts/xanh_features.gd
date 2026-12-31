class_name XanhFeatures
extends Node3D
## Công trình quanh quảng trường/kênh Xanh Island theo video drone người dùng gửi + ảnh vệ tinh Esri
## (data/xanh_features.json, vị trí/kích thước ESTIMATED): cổng vòm trắng, đài phun bầu dục, chòi mái quạt đỏ,
## chòi bát giác, lan can cầu qua kênh, hàng xe buýt (TRANG TRÍ).

var terrain: IslandTerrain
var _st: SurfaceTool
var road_mat: ShaderMaterial
static var _gap := PackedVector2Array()
static var _gap_loaded := false
static var _lane: Array = []
static var _lane_loaded := false


## Mặt đường lấp giữa hai chiều Phố Cát Bà cạnh quảng trường (tọa độ Godot x, z): cây/cột đèn không đặt vào đây.
static func in_road_gap(x: float, z: float) -> bool:
	if not _gap_loaded:
		_gap_loaded = true
		if FileAccess.file_exists("res://data/xanh_features.json"):
			var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_features.json"))
			if f.has("road_gap"):
				for q in f.road_gap.ring:
					_gap.append(Vector2(float(q[0]), -float(q[1])))
	return _gap.size() > 2 and Geometry2D.is_point_in_polygon(Vector2(x, z), _gap)


## Trong dải vạch xe buýt cạnh quảng trường (rộng 7,5 m tính từ mép đường): không dựng cột đèn.
static func in_bus_lane(x: float, z: float) -> bool:
	if not _lane_loaded:
		_lane_loaded = true
		if FileAccess.file_exists("res://data/xanh_features.json"):
			var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_features.json"))
			_lane = f.get("marks", {}).get("hatch", [])
	for h: Array in _lane:
		var off := Vector2(x - float(h[0]), -z - float(h[1]))
		var n := Vector2(h[3], h[4])
		var out := off.dot(n)
		if out > -0.5 and out < 7.5 and absf(off.cross(n)) < 1.5:
			return true
	return false


## Mặt sân quảng trường và khoảng quanh cổng vòm: không trồng dừa (video cho thấy sân trống, chữ cổng không bị che).
static func keep_clear(x: float, z: float) -> bool:
	if _plaza.is_empty() and FileAccess.file_exists("res://data/xanh_features.json"):
		var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_features.json"))
		for q in f.plaza.ring:
			_plaza.append(Vector2(float(q[0]), -float(q[1])))
		_gate = [Vector2(f.arch.a[0], -float(f.arch.a[1])), Vector2(f.arch.b[0], -float(f.arch.b[1])), Vector2(f.memorial.center[0], -float(f.memorial.center[1]))]
	var p := Vector2(x, z)
	if _plaza.is_empty():
		return false
	return Geometry2D.is_point_in_polygon(p, _plaza) or p.distance_to(Geometry2D.get_closest_point_to_segment(p, _gate[0], _gate[1])) < 14.0 or p.distance_to(_gate[2]) < 9.5


## Đoạn Phố Cát Bà giáp quảng trường (dải ô chéo dừng xe buýt): không đặt xe đỗ.
static func near_plaza(p: Vector2) -> bool:
	keep_clear(p.x, p.y) # nạp hình sân
	for i in _plaza.size():
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, _plaza[i], _plaza[(i + 1) % _plaza.size()])) < 11.0:
			return true
	return false


static var _plaza := PackedVector2Array()
static var _gate: Array[Vector2] = []


func build(layers: Dictionary, profiles: Dictionary, roof_mat: Material, pool_mat: Material, paving_mat: ShaderMaterial) -> void:
	if not FileAccess.file_exists("res://data/xanh_features.json"):
		return
	var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_features.json"))
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	_arch(f.arch)
	if f.has("plaza"):
		var pm: ShaderMaterial = paving_mat.duplicate()
		pm.set_shader_parameter("tile_size", Vector2(1.6, 0.4)) # đá xám thanh dài như video
		pm.set_shader_parameter("stone", Color(0.47, 0.48, 0.49))
		var ps := SurfaceTool.new()
		ps.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ring := PackedVector2Array()
		for q in f.plaza.ring:
			ring.append(Vector2(float(q[0]), -float(q[1])))
		var y := float(f.plaza.level) + 0.04
		var idx := Geometry2D.triangulate_polygon(ring)
		for t in range(0, idx.size(), 3):
			var a := Vector3(ring[idx[t]].x, y, ring[idx[t]].y)
			var b := Vector3(ring[idx[t + 1]].x, y, ring[idx[t + 1]].y)
			var c := Vector3(ring[idx[t + 2]].x, y, ring[idx[t + 2]].y)
			_tri(ps, a, b, c, Vector3(a.x, y - 10.0, a.z), Color.WHITE)
		# Mép sân vát xuống 0,6 m ra ngoài: không còn gờ mỏng làm chân nhân vật mắc vào.
		var cw := Geometry2D.is_polygon_clockwise(ring)
		for i in ring.size():
			var p0 := ring[(i - 1 + ring.size()) % ring.size()]
			var p1 := ring[i]
			var p2 := ring[(i + 1) % ring.size()]
			var p3 := ring[(i + 2) % ring.size()]
			var o1 := p1 + _miter(p0, p1, p2, cw) * 0.6
			var o2 := p2 + _miter(p1, p2, p3, cw) * 0.6
			_quad(ps, Vector3(p1.x, y, p1.y), Vector3(p2.x, y, p2.y), Vector3(o2.x, y - 0.25, o2.y), Vector3(o1.x, y - 0.25, o1.y), Vector3(p1.x, y - 10.0, p1.y), Color.WHITE)
		_add("CatBaPlaza", ps, pm, true)
	if f.has("memorial"):
		_memorial(f.memorial, paving_mat.get_shader_parameter("noise_tex"))
	if f.has("paradise"):
		_paradise(f.paradise)
	if f.has("park"):
		_park(f.park, paving_mat, _off_hatch(f.get("street_trees", []), f.get("marks", {}).get("hatch", [])))
	if f.has("marks"):
		_marks(f.marks)
	_people(f)
	if f.has("road_gap"):
		_road_gap(f.road_gap, paving_mat)
	_finish_paint()
	var water := _fountain(f.fountain)
	_fan(f.fan, roof)
	for p in f.pavilions:
		_octagon(p, roof)
	var nb := _bridges(layers.roads, profiles, f.get("arch_bridges", {}))
	_buses(f.bus_row)
	var mat := Pbr.surface(Pbr.L_PLASTER, 2.5, 0.6, 0.6)
	_add("XanhFeatures", _st, mat, true)
	_add("XanhFeatureRoofs", roof, roof_mat, true)
	if water != null:
		_add("XanhFountainWater", water, pool_mat, false)
	print("Công trình theo video: cổng vòm, đài phun, chòi quạt, %d chòi bát giác, %d cầu có lan can, %d chỗ xe buýt" % [f.pavilions.size(), nb, int(f.bus_row.count)])


## Hướng ra ngoài đa giác tại đỉnh b (đã bù độ dài vát góc, tối đa 2 lần).
static func _miter(a: Vector2, b: Vector2, c: Vector2, clockwise: bool) -> Vector2:
	var s := 1.0 if clockwise else -1.0
	var n1 := (b - a).normalized().orthogonal() * s
	var n2 := (c - b).normalized().orthogonal() * s
	var m := (n1 + n2).normalized()
	return m * minf(1.0 / maxf(m.dot(n1), 0.5), 2.0)


func _add(n: String, st: SurfaceTool, mat: Material, collide: bool) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = n
	st.index()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.visibility_range_end = 2500.0
	add_child(mi)
	if not collide: # lớp vẽ sát mặt đường, mặt nước: không đổ bóng
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if collide:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = mi.mesh.create_trimesh_shape()
		body.add_child(col)
		mi.add_child(body)


func _g(p) -> Vector3:
	var x := float(p[0])
	var z := -float(p[1])
	return Vector3(x, terrain.height_at(x, z), z)


## Tam giác mặt trước quay ra xa `inside` (Godot: mặt trước theo chiều kim đồng hồ).
var _soft := false # bật khi vẽ ống, bụi cây, mặt cong


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.dot((a + b + c) / 3.0 - inside) > 0.0:
		var t := b
		b = c
		c = t
	st.set_smooth_group(0 if _soft else -1) # -1 = mỗi mặt một pháp tuyến (cạnh sắc)
	for p in [a, b, c]:
		st.set_color(col)
		st.set_uv(Vector2(p.x + p.z, p.y * 2.0))
		st.add_vertex(p)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, col: Color) -> void:
	_tri(st, a, b, c, inside, col)
	_tri(st, a, c, d, inside, col)


## Hộp xoay theo yaw quanh trục đứng, đáy tại `base`.
func _box(base: Vector3, size: Vector3, yaw: float, col: Color) -> void:
	var bs := Basis(Vector3.UP, yaw)
	var c := base + Vector3(0, size.y * 0.5, 0)
	var h := size * 0.5
	var v: Array[Vector3] = []
	for k in 8:
		v.append(c + bs * Vector3(h.x * (1 if k & 1 else -1), h.y * (1 if k & 2 else -1), h.z * (1 if k & 4 else -1)))
	for q in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		_quad(_st, v[q[0]], v[q[1]], v[q[2]], v[q[3]], c, col)


## Ống tròn dọc đường cong (cổng vòm).
func _tube(path: Array[Vector3], radii: Array[float], col: Color) -> void:
	_soft = true
	const SIDES := 10
	for i in path.size() - 1:
		var t := (path[i + 1] - path[i]).normalized()
		var side := t.cross(Vector3.FORWARD if absf(t.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(t)
		var t2 := t if i + 2 >= path.size() else (path[i + 2] - path[i + 1]).normalized()
		var side2 := t2.cross(Vector3.FORWARD if absf(t2.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var up2 := side2.cross(t2)
		for s in SIDES:
			var a0 := TAU * s / SIDES
			var a1 := TAU * (s + 1) / SIDES
			var p0 := path[i] + (side * cos(a0) + up * sin(a0)) * radii[i]
			var p1 := path[i] + (side * cos(a1) + up * sin(a1)) * radii[i]
			var q0 := path[i + 1] + (side2 * cos(a0) + up2 * sin(a0)) * radii[i + 1]
			var q1 := path[i + 1] + (side2 * cos(a1) + up2 * sin(a1)) * radii[i + 1]
			_quad(_st, p0, p1, q1, q0, (path[i] + path[i + 1]) * 0.5, col)
	_soft = false


## Cổng vòm quảng trường (theo video): vòm bản rộng màu kem + cột buồm trắng cao, cờ đỏ trên đỉnh, bồn cây tròn dưới chân.
func _arch(a: Dictionary) -> void:
	# Cổng chào Cát Bà theo ảnh người dùng gửi: vòm gần nửa hình tròn màu kem có hai hàng đinh tán, dầm trắng mang chữ,
	# cột trắng, dải buồm chữ S và ba cánh trắng vút sang phải (nhìn từ phía đài phun).
	# Hai chân theo vệt trắng và bóng đổ trên ảnh Esri (ESTIMATED). Hình dạng lấy theo điểm ảnh trong ảnh chụp, tỉ lệ
	# suy từ khoảng cách hai chân (ESTIMATED). `a` = chân Nam (bên trái khi đứng ở đài phun), `b` = chân Bắc.
	var A := _g(a.a)
	var B := _g(a.b)
	var y0 := maxf(A.y, B.y)
	var mid := (A + B) * 0.5
	mid.y = y0
	var dir := Vector3(B.x - A.x, 0, B.z - A.z)
	var half := dir.length() * 0.5
	dir = dir.normalized()
	var nrm := dir.cross(Vector3.UP).normalized() # hướng ra phía đài phun
	var cream := Color("ecd9b4")
	var white := Color("f4f3ee")
	var hgt := float(a.height)
	var yaw := atan2(-dir.z, dir.x)
	var s := half * 2.0 / 555.0 # mét trên một điểm ảnh (vòm rộng 555 điểm)
	var at := func(px: float, py: float) -> Vector3:
		return mid + dir * ((px - 277.5) * s) + Vector3.UP * ((335.0 - py) * s)
	const N := 60
	const TH := 0.55 # nửa bề dày vòm
	const DEPTH := 2.0 # bề rộng bản vòm (hướng tâm)
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for k in N + 1:
		var t := PI * k / N
		outer.append(mid + dir * (-cos(t) * half) + Vector3.UP * (sin(t) * hgt - 0.3))
		inner.append(mid + dir * (-cos(t) * (half - DEPTH)) + Vector3.UP * (sin(t) * (hgt - DEPTH) - 0.3))
	for k in N:
		var c := (outer[k] + outer[k + 1] + inner[k] + inner[k + 1]) * 0.25
		for sgn in [-1.0, 1.0]:
			var f: Vector3 = nrm * TH * sgn
			_quad(_st, outer[k] + f, outer[k + 1] + f, inner[k + 1] + f, inner[k] + f, c - f * 10.0, cream)
			# Gờ mép nổi hai bên bản vòm.
			for e in 2:
				var p0: Vector3 = outer[k].lerp(inner[k], 0.05 if e == 0 else 0.95)
				var p1: Vector3 = outer[k + 1].lerp(inner[k + 1], 0.05 if e == 0 else 0.95)
				var w0: Vector3 = (outer[k] - inner[k]).normalized() * 0.09
				var g: Vector3 = f + nrm * 0.05 * sgn
				_quad(_st, p0 - w0 + g, p1 - w0 + g, p1 + w0 + g, p0 + w0 + g, c - f * 10.0, cream.darkened(0.16))
		_quad(_st, outer[k] + nrm * TH, outer[k + 1] + nrm * TH, outer[k + 1] - nrm * TH, outer[k] - nrm * TH, mid, cream.darkened(0.06))
		_quad(_st, inner[k] + nrm * TH, inner[k + 1] + nrm * TH, inner[k + 1] - nrm * TH, inner[k] - nrm * TH, c + (c - mid) * 3.0, cream.darkened(0.14))
	# Hai hàng đinh tán trên mỗi mặt vòm.
	var dot := Color("8f7a56")
	for k in range(1, N * 2):
		var kk := k >> 1
		var u := 0.5 * float(k & 1)
		if kk >= N:
			continue
		for lane in [0.17, 0.83]:
			var p: Vector3 = outer[kk].lerp(outer[kk + 1], u).lerp(inner[kk].lerp(inner[kk + 1], u), lane)
			for sgn in [-1.0, 1.0]:
				_box(p + nrm * (TH + 0.03) * sgn - Vector3(0, 0.07, 0), Vector3(0.14, 0.14, 0.06), yaw, dot)
	# Dầm trắng: bản mang chữ và nẹp trên, nẹp dưới; đầu trái chạm vòm, đầu phải chui vào vòm.
	var b0: Vector3 = at.call(34.0, 181.0)
	var b1: Vector3 = at.call(500.0, 181.0)
	var bc := (b0 + b1) * 0.5
	var bl := b0.distance_to(b1)
	const BH := 1.9
	_box(bc - Vector3(0, BH * 0.5, 0), Vector3(bl, BH, 0.8), yaw, white)
	for y in [-BH * 0.5, BH * 0.5 - 0.16]:
		_box(bc + Vector3(0, float(y), 0), Vector3(bl, 0.16, 1.0), yaw, white.darkened(0.05))
	var tc: Vector3 = at.call(346.0, 181.0)
	tc.y = bc.y
	for sgn in [-1.0, 1.0]:
		var out: Vector3 = nrm * sgn
		# Mặt sau: tâm chữ giữ bên nửa dầm không vướng cột, buồm.
		_label("CÁT BÀ KÍNH CHÀO QUÝ KHÁCH", tc + Vector3.UP * 0.33 + out * 0.44, out, Vector3.UP, 0.72, 11.4, Color("8c3b45"), 260.0)
		_label("WELCOME TO CAT BA", tc - Vector3.UP * 0.48 + out * 0.44, out, Vector3.UP, 0.5, 8.0, Color("2f7a45"), 260.0)
	# Cột trắng thẳng (hơi nghiêng) từ mặt đất lên quá đỉnh vòm.
	var m0: Vector3 = at.call(176.0, 341.0)
	var m1: Vector3 = at.call(208.0, -30.0)
	var mast: Array[Vector3] = [m0, m0.lerp(m1, 0.5), m1]
	var mw: Array[float] = [1.2, 0.95, 0.35]
	_ribbon(mast, mw, 0.32, nrm, white)
	# Dải buồm chữ S đọc theo ảnh: từ đỉnh cột xuống, lượn qua dầm rồi cuộn về chân.
	var sail: Array[Vector3] = []
	var sw: Array[float] = []
	var sp := [[210, -20, 5], [217, 30, 13], [229, 75, 16], [237, 112, 17], [232, 145, 19], [214, 172, 21], [186, 196, 22], [160, 220, 22], [147, 245, 21], [148, 270, 19], [158, 292, 16], [172, 312, 12]]
	for k in (sp.size() - 1) * 4 + 1:
		var i := mini(k / 4, sp.size() - 2)
		var t := (k - i * 4) / 4.0
		var q := []
		for d in 3:
			q.append(cubic_interpolate(float(sp[i][d]), float(sp[i + 1][d]), float(sp[maxi(i - 1, 0)][d]), float(sp[mini(i + 2, sp.size() - 1)][d]), t))
		sail.append(at.call(q[0], q[1]))
		sw.append(float(q[2]) * s)
	_ribbon(sail, sw, 0.62, nrm, white)
	# Ba cánh trắng: gốc dày ở cột, võng xuống rồi vút lên sang phải.
	for bl3 in [[236.0, 128.0, 300.0, 118.0, 416.0, 40.0], [238.0, 143.0, 350.0, 146.0, 488.0, 90.0], [238.0, 157.0, 400.0, 156.0, 560.0, 163.0]]:
		var blade: Array[Vector3] = []
		var bw: Array[float] = []
		for k in 19:
			var t := k / 18.0
			var x := (1 - t) * (1 - t) * float(bl3[0]) + 2 * t * (1 - t) * float(bl3[2]) + t * t * float(bl3[4])
			var y := (1 - t) * (1 - t) * float(bl3[1]) + 2 * t * (1 - t) * float(bl3[3]) + t * t * float(bl3[5])
			blade.append(at.call(x, y))
			bw.append(lerpf(15.0, 8.0, t) * s)
		_ribbon(blade, bw, 0.72, nrm, white)
	# Bồn cây tròn quanh chân cột (theo video), bệ đá hai chân vòm.
	var pot := Vector3(m0.x, y0, m0.z)
	_ring_wall(pot, 1.75, 2.0, 0.35, Color("8f8c86"))
	# Va chạm tròn trơn, cao hơn một bước chân: đi chạm bồn thì trượt vòng qua, không leo lên thành rồi mắc trong cây.
	var guard := CylinderShape3D.new()
	guard.radius = 2.02
	guard.height = 1.6
	var guard_col := CollisionShape3D.new()
	guard_col.shape = guard
	var guard_body := StaticBody3D.new()
	guard_body.name = "ArchPlanter"
	guard_body.position = pot + Vector3.UP * 0.4
	guard_body.add_child(guard_col)
	add_child(guard_body)
	for k in 26:
		var ang := TAU * k / 26.0 * 1.618 * 4.0
		var rr := 1.45 * sqrt((k + 0.5) / 26.0)
		_blob(pot + Vector3(cos(ang) * rr, 0.62 - rr * 0.12, sin(ang) * rr), Vector3(0.48, 0.4, 0.48), Color("3a6a2a").lightened(0.08 * float(k % 3)))
	for foot: Vector3 in [outer[0].lerp(inner[0], 0.5), outer[N].lerp(inner[N], 0.5)]:
		_box(Vector3(foot.x, y0 - 0.4, foot.z), Vector3(DEPTH + 0.7, 0.75, 1.9), yaw, Color("bdb6a8"))


## Khách sạn Catba Paradise (tòa trắng cao nhất trong video người dùng gửi): thân trắng mảnh, hông gần như trơn với một
## hàng ô nhỏ, mặt phố có lưới cửa sổ, khối chóp lùi vào mang biển đỏ, hồ bơi trên mái (thấy trong ảnh Esri).
func _paradise(d: Dictionary) -> void:
	var q: Array[Vector3] = []
	for v in d.ring:
		q.append(_g(v))
	var y0 := minf(minf(q[0].y, q[1].y), minf(q[2].y, q[3].y))
	for k in 4:
		q[k].y = y0
	var c := (q[0] + q[1] + q[2] + q[3]) * 0.25
	var out := ((q[0] + q[1]) * 0.5 - c).normalized() # mặt phố (Tây)
	var side := (q[1] - q[0]).normalized() # dọc mặt phố
	var w := q[0].distance_to(q[1])
	var l := q[1].distance_to(q[2])
	var yaw := atan2(-side.z, side.x)
	var h := float(d.height)
	var n := int(d.floors)
	var fh := h / n
	var white := Color("f0efea")
	var glass := Color("3b4a57")
	_box(c - Vector3.UP * 2.0, Vector3(w, h + 2.0, l), yaw, white)
	# Lan can mái, khối chóp mang biển.
	for e in [-1.0, 1.0]:
		_box(c + Vector3.UP * h + side * (w * 0.5 - 0.12) * e, Vector3(0.24, 1.1, l), yaw, white)
		_box(c + Vector3.UP * h + out * (l * 0.5 - 0.12) * e, Vector3(w, 1.1, 0.24), yaw, white)
	var cc := c - out * l * 0.18 + Vector3.UP * h
	_box(cc, Vector3(w * 0.82, 5.0, l * 0.5), yaw, white.darkened(0.03))
	_box(cc + Vector3.UP * 5.0, Vector3(w * 0.88, 0.35, l * 0.55), yaw, Color("8f2f2a"))
	_box(c + out * l * 0.3 + Vector3.UP * (h + 0.02), Vector3(w * 0.72, 0.25, l * 0.16), yaw, Color("3f8fc4"))
	# Mặt phố: 5 trục cửa sổ, tầng trệt kính cao, mái đón.
	for f in range(1, n):
		var y := y0 + f * fh + fh * 0.28
		for k in 5:
			var p := c + out * (l * 0.5) + side * ((k - 2) * w * 0.19)
			p.y = y
			_box(p, Vector3(w * 0.125, fh * 0.52, 0.12), yaw, glass)
			_box(p - Vector3.UP * 0.14, Vector3(w * 0.14, 0.12, 0.36), yaw, white.darkened(0.08))
		# Hai hông: một hàng ô nhỏ (như video); mặt sau: hai hàng.
		for e in [-1.0, 1.0]:
			var p2: Vector3 = c + side * (w * 0.5) * e + out * l * 0.2
			p2.y = y + 0.2
			_box(p2, Vector3(0.12, fh * 0.36, 0.95), yaw, glass)
			var p3: Vector3 = c - out * (l * 0.5) + side * w * 0.22 * e
			p3.y = y
			_box(p3, Vector3(1.4, fh * 0.45, 0.12), yaw, glass)
	var door := c + out * l * 0.5
	_box(door, Vector3(w * 0.8, 3.0, 0.16), yaw, glass)
	_box(door + Vector3.UP * 3.2 + out * 1.0, Vector3(w * 0.9, 0.3, 2.2), yaw, Color("8f2f2a"))
	var red := Color("c3202b")
	for o: Vector3 in [side, -side]:
		_label(str(d.name), cc + o * (w * 0.41 + 0.08) + Vector3.UP * 3.4, o, Vector3.UP, 1.5, l * 0.48, red, 900.0)
	_label("CATBA PARADISE", c + out * (l * 0.5 + 0.1) + Vector3.UP * (h - 1.0), out, Vector3.UP, 1.2, w * 0.85, red, 900.0)


## Dải phẳng có bề dày (2*th theo `nrm`), rộng theo `widths`, chạy theo `path` nằm trong mặt phẳng vuông góc `nrm`.
func _ribbon(path: Array[Vector3], widths: Array[float], th: float, nrm: Vector3, col: Color) -> void:
	var L: Array[Vector3] = []
	var R: Array[Vector3] = []
	for k in path.size():
		var tg := (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		var w := nrm.cross(tg).normalized() * widths[k] * 0.5
		L.append(path[k] + w)
		R.append(path[k] - w)
	for k in path.size() - 1:
		var c := (path[k] + path[k + 1]) * 0.5
		for sgn in [-1.0, 1.0]:
			var f: Vector3 = nrm * th * sgn
			_quad(_st, L[k] + f, L[k + 1] + f, R[k + 1] + f, R[k] + f, c - f * 10.0, col)
		_quad(_st, L[k] + nrm * th, L[k + 1] + nrm * th, L[k + 1] - nrm * th, L[k] - nrm * th, c - (L[k] - path[k]) * 5.0, col.darkened(0.08))
		_quad(_st, R[k] + nrm * th, R[k + 1] + nrm * th, R[k + 1] - nrm * th, R[k] - nrm * th, c - (R[k] - path[k]) * 5.0, col.darkened(0.08))


## Bồn cây/khối trụ tròn thấp.
func _disc(c: Vector3, r: float, h: float, col: Color) -> void:
	const N := 20
	for i in N:
		var t0 := TAU * i / N
		var t1 := TAU * (i + 1) / N
		var d0 := Vector3(cos(t0), 0, sin(t0)) * r
		var d1 := Vector3(cos(t1), 0, sin(t1)) * r
		_quad(_st, c + d0 - Vector3(0, 0.3, 0), c + d1 - Vector3(0, 0.3, 0), c + d1 + Vector3(0, h, 0), c + d0 + Vector3(0, h, 0), c, col.darkened(0.15))
		_tri(_st, c + Vector3(0, h, 0), c + d0 + Vector3(0, h, 0), c + d1 + Vector3(0, h, 0), c - Vector3(0, 5, 0), col)


## Đá tưởng niệm nơi Bác Hồ đặt chân lên đảo Cát Bà năm 1959: khối đá tự nhiên rộng 5 m, cao 3,5 m, dày 2 m
## (2 nguồn khớp nhau, xem xanh_features.json). Hai biển đồng: mặt Tây Bắc và mặt Đông Nam, chữ đúng nguyên văn nguồn.
## Vị trí ESTIMATED theo video. Dáng đá cụ thể là họa tiết (không có mô hình đo).
func _memorial(m: Dictionary, noise: Texture2D) -> void:
	var c := _g(m.center)
	var face := Vector3(-1, 0, -1).normalized() # mặt chính quay Tây Bắc (theo nguồn)
	var right := Vector3.UP.cross(face).normalized() # bên phải của người đứng xem mặt chính (Tây Nam)
	var br := float(m.bed_radius)
	var gold := Color("e9b93c")
	# Bó bồn đá đen bóng, gò cỏ thoải.
	_ring_wall(c, br, br + 0.32, 0.42, Color("1b1c1e"))
	const MR := 7
	const MS := 40
	_soft = true
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in MR:
		var r0 := br * i / MR
		var r1 := br * (i + 1) / MR
		var y0 := 0.3 + 0.55 * (1.0 - smoothstep(0.35, 1.0, r0 / br))
		var y1 := 0.3 + 0.55 * (1.0 - smoothstep(0.35, 1.0, r1 / br))
		for k in MS:
			var d0 := Vector3(cos(TAU * k / MS), 0, sin(TAU * k / MS))
			var d1 := Vector3(cos(TAU * (k + 1) / MS), 0, sin(TAU * (k + 1) / MS))
			_tri(grass, c + d0 * r0 + Vector3.UP * y0, c + d0 * r1 + Vector3.UP * y1, c + d1 * r1 + Vector3.UP * y1, c - Vector3(0, 9, 0), Color.WHITE)
			if i > 0:
				_tri(grass, c + d0 * r0 + Vector3.UP * y0, c + d1 * r1 + Vector3.UP * y1, c + d1 * r0 + Vector3.UP * y0, c - Vector3(0, 9, 0), Color.WHITE)
	_soft = false
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/lawn.gdshader")
	gm.set_shader_parameter("noise_tex", noise)
	_add("MemorialMound", grass, gm, true)
	# Bụi hoa trong bó bồn: nền lá xanh, hoa đỏ bên trái và vàng bên phải khi nhìn mặt chính (theo ảnh).
	var rng := RandomNumberGenerator.new()
	rng.seed = 310359
	for k in 54:
		var a := TAU * k / 54.0
		var d := Vector3(cos(a), 0, sin(a))
		var base := c + d * (br - 0.42) + Vector3.UP * 0.5
		_blob(base, Vector3(0.36, 0.3, 0.36) * rng.randf_range(0.85, 1.15), Color("3f7030").lightened(rng.randf() * 0.1), 4, 6)
		var flower := Color("c8281f") if d.dot(right) < 0.0 else Color("ecc52c")
		for f in 9:
			var o := Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(0.16, 0.3), rng.randf_range(-0.28, 0.28))
			_blob(base + o, Vector3(0.06, 0.045, 0.06) * rng.randf_range(0.8, 1.3), flower, 2, 4)
	# Cột inox và xích võng.
	const POSTS := 18
	var steel := Color("b9bec4")
	for k in POSTS:
		var p0 := c + Vector3(cos(TAU * k / POSTS), 0, sin(TAU * k / POSTS)) * (br - 0.85) + Vector3.UP * 0.3
		var p1 := c + Vector3(cos(TAU * (k + 1) / POSTS), 0, sin(TAU * (k + 1) / POSTS)) * (br - 0.85) + Vector3.UP * 0.3
		var post: Array[Vector3] = [p0, p0 + Vector3.UP * 0.9]
		var pr: Array[float] = [0.045, 0.045]
		_tube(post, pr, steel)
		_box(p0 + Vector3.UP * 0.9, Vector3(0.11, 0.05, 0.11), 0.0, steel)
		var chain: Array[Vector3] = []
		var cr: Array[float] = []
		for q in 7:
			var t := q / 6.0
			chain.append(p0.lerp(p1, t) + Vector3.UP * (0.78 - 0.26 * sin(t * PI)))
			cr.append(0.014)
		_tube(chain, cr, steel)
	_memorial_rock(m, c + Vector3.UP * 0.72, face, right, noise)
	# Bia đá đen "DI TÍCH QUỐC GIA": bệ hai cấp, mặt bia nghiêng (chữ nguyên văn theo ảnh).
	# Chỗ trống giữa lối đi vòng và đường ra cầu gạch, quay về phía quảng trường (vị trí ESTIMATED).
	face = Vector3(0.27, 0, -0.963).normalized()
	right = Vector3.UP.cross(face).normalized()
	var mk := c + face * 9.35
	mk.y = terrain.height_at(mk.x, mk.z) + 0.18
	var yaw := atan2(-right.z, right.x)
	_box(mk - Vector3.UP * 0.2, Vector3(2.1, 0.62, 1.05), yaw, Color("17181a"))
	_box(mk + Vector3.UP * 0.42, Vector3(1.75, 0.16, 0.75), yaw, Color("202224"))
	var lean := deg_to_rad(14.0)
	var up := (Vector3.UP * cos(lean) - face * sin(lean)).normalized()
	var out := (face * cos(lean) + Vector3.UP * sin(lean)).normalized()
	var o0 := mk + Vector3.UP * 0.56 + face * 0.18
	var hw0 := 0.72
	var hw1 := 0.64
	var sh := 0.95
	var f: Array[Vector3] = [o0 - right * hw0, o0 + right * hw0, o0 + up * sh + right * hw1, o0 + up * sh - right * hw1]
	var b: Array[Vector3] = []
	for v in f:
		b.append(v - out * 0.16)
	var sc := o0 + up * sh * 0.5 - out * 0.08
	var slab := Color("2f3236")
	_quad(_st, f[0], f[1], f[2], f[3], sc, slab)
	_quad(_st, b[0], b[1], b[2], b[3], sc, slab)
	for k in 4:
		_quad(_st, f[k], f[(k + 1) % 4], b[(k + 1) % 4], b[k], sc, slab.darkened(0.3))
	var lines: PackedStringArray = str(m.marker).split("\n")
	var ys := [0.72, 0.5, 0.33, 0.18]
	for k in mini(lines.size(), 4):
		_label(lines[k], o0 + up * float(ys[k]) + out * 0.012, out, up, 0.13 if k == 0 else (0.082 if k == 1 else 0.066), 1.14, gold if k == 0 else Color("f1f1ee"), 45.0)


## Khối đá vôi tưởng niệm: rộng 5 m, cao 3,5 m, dày 2 m (nguồn); đường bao vẽ theo ảnh nhìn mặt chính (ESTIMATED).
func _memorial_rock(m: Dictionary, base: Vector3, face: Vector3, right: Vector3, noise: Texture2D) -> void:
	var w := float(m.width)
	var h := float(m.height)
	var t := float(m.thick) * 0.5
	# [cao/tổng cao, mép trái, mép phải] theo phần của bề rộng (0 = trái, 1 = phải trong ảnh).
	var prof := [[0.0, 0.03, 0.80], [0.13, 0.0, 0.90], [0.3, 0.02, 0.96], [0.45, 0.06, 0.99], [0.55, 0.11, 1.0], [0.68, 0.21, 0.99], [0.8, 0.25, 1.0], [0.88, 0.34, 0.99], [0.94, 0.52, 0.94], [1.0, 0.66, 0.78]]
	var fl := FastNoiseLite.new()
	fl.seed = 1959
	fl.frequency = 1.0
	const LAT := 34
	const LON := 84
	var grid: Array = []
	for i in LAT + 1:
		var v := float(i) / LAT
		var k := 0
		while k < prof.size() - 2 and v > float(prof[k + 1][0]):
			k += 1
		var u := (v - float(prof[k][0])) / (float(prof[k + 1][0]) - float(prof[k][0]))
		var x0 := (lerpf(prof[k][1], prof[k + 1][1], u) - 0.5) * w
		var x1 := (lerpf(prof[k][2], prof[k + 1][2], u) - 0.5) * w
		var th := t * (0.92 - 0.45 * v * v) * (0.85 + 0.3 * smoothstep(0.0, 0.25, v))
		var row: Array[Vector3] = []
		for j in LON:
			var a := TAU * j / LON
			var ca := cos(a)
			var sa := sin(a)
			var x := (x0 + x1) * 0.5 + (x1 - x0) * 0.5 * signf(ca) * pow(absf(ca), 0.7)
			var z := th * signf(sa) * pow(absf(sa), 0.55)
			var y := v * h
			# Rãnh dọc do nước bào mòn + mặt vỡ nhỏ; phần đặt biển đồng giữ phẳng hơn.
			var flute := absf(fl.get_noise_3d(x * 1.5, y * 0.3, signf(sa) * 7.0)) * 0.42
			var chip := fl.get_noise_3d(x * 3.6, y * 2.6, z * 2.0) * 0.17
			var calm := 1.0 - 0.75 * exp(-pow((x + 0.05) / 0.75, 2.0) - pow((y - h * 0.5) / 0.5, 2.0)) * (1.0 if sa > 0.0 else 0.8)
			z -= signf(sa) * flute * calm * absf(sa)
			z += signf(sa) * chip * calm * minf(1.0, absf(sa) * 1.6) # hai đầu khối: không lệch để mặt không tự cắt nhau
			x += ca * absf(ca) * fl.get_noise_2d(y * 1.7, 9.0) * 0.3
			y += fl.get_noise_2d(x * 2.4 + 40.0, z * 2.4) * 0.2 * smoothstep(0.6, 0.95, v)
			row.append(base + right * x + face * z + Vector3.UP * (y - 0.12))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in LAT:
		for j in LON:
			var j2 := (j + 1) % LON
			# Thứ tự đỉnh cố định (không dùng `inside`): mặt đá lõm lồi nhiều nên đoán hướng theo tâm sẽ thủng lỗ.
			for v: Array in [[grid[i][j], 0.0], [grid[i + 1][j2], 1.0], [grid[i + 1][j], 1.0], [grid[i][j], 0.0], [grid[i][j2], 0.0], [grid[i + 1][j2], 1.0]]:
				var sh := lerpf(0.55, 1.0, minf(1.0, (float(i) + float(v[1])) / 5.0))
				st.set_color(Color(sh, sh, sh))
				st.add_vertex(v[0])
	var topc := Vector3.ZERO
	for p in grid[LAT]:
		topc += p
	topc /= LON
	for j in LON:
		for v: Vector3 in [grid[LAT][j], grid[LAT][(j + 1) % LON], topc + Vector3.UP * 0.05]:
			st.set_color(Color.WHITE)
			st.add_vertex(v)
	var rm := ShaderMaterial.new()
	rm.shader = load("res://shaders/limestone.gdshader")
	rm.set_shader_parameter("noise_tex", noise)
	_add("MemorialRock", st, rm, true)
	# Hai biển đồng, chữ vàng (nguyên văn theo nguồn), đặt sát mặt đá nhô ra nhất trong khung biển.
	var texts := [[face, right, "NƠI ĐÂY, NGÀY 31-3-1959\nCHỦ TỊCH HỒ CHÍ MINH\nĐÃ VỀ THĂM LÀNG CÁ CÁT BÀ"], [-face, -right, "RỪNG VÀNG, BIỂN BẠC CỦA TA\nDO NHÂN DÂN TA LÀM CHỦ"]]
	const PW := 1.15
	const PH := 0.72
	for tx in texts:
		var o: Vector3 = tx[0]
		var r: Vector3 = tx[1]
		var pc := base + Vector3.UP * h * 0.5
		var far := 0.0
		for row in grid:
			for p in row:
				var q: Vector3 = p - pc
				if absf(q.dot(r)) < PW * 0.55 and absf(q.y) < PH * 0.6:
					far = maxf(far, q.dot(o))
		pc += o * (far + 0.02)
		var yaw := atan2(-r.z, r.x)
		_box(pc - Vector3.UP * (PH * 0.5 + 0.04) - o * 0.09, Vector3(PW + 0.08, PH + 0.08, 0.2), yaw, Color("6d5a38"))
		_box(pc - Vector3.UP * PH * 0.5 - o * 0.07, Vector3(PW, PH, 0.2), yaw, Color("8d7a55"))
		var ls: PackedStringArray = str(tx[2]).split("\n")
		for k in ls.size():
			var y := PH * (0.5 - (k + 0.5) / ls.size()) * 0.86
			_label(ls[k], pc + Vector3.UP * y + o * 0.045, o, Vector3.UP, 0.105, PW * 0.92, Color("ffc531"), 60.0)


## Chữ nhìn thấy đúng chiều từ phía `out`. Label3D hiện mặt đúng về phía +Z cục bộ nên +Z phải trùng `out`
## (bản trước xoay thêm 180 độ nên người xem thấy mặt sau, chữ bị ngược). Tắt double_sided để không bao giờ lộ mặt sau.
func _label(text: String, pos: Vector3, out: Vector3, up: Vector3, height: float, max_width: float, col: Color, vis: float) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 96
	lb.outline_size = 0
	lb.modulate = col
	lb.double_sided = false
	lb.shaded = false
	lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	lb.pixel_size = minf(height / 70.0, max_width / maxf(width, 1.0)) # chữ hoa cao ~70 px ở cỡ 96
	var z := out.normalized()
	var x := up.cross(z).normalized()
	lb.transform = Transform3D(Basis(x, z.cross(x), z), pos)
	lb.visibility_range_end = vis
	add_child(lb)


func _ring_wall(c: Vector3, r0: float, r1: float, h: float, col: Color) -> void:
	const N := 48
	for k in N:
		var d0 := Vector3(cos(TAU * k / N), 0, sin(TAU * k / N))
		var d1 := Vector3(cos(TAU * (k + 1) / N), 0, sin(TAU * (k + 1) / N))
		var u := Vector3.UP * h
		var lo := Vector3.DOWN * 0.4
		_quad(_st, c + d0 * r1 + lo, c + d1 * r1 + lo, c + d1 * r1 + u, c + d0 * r1 + u, c, col)
		_quad(_st, c + d0 * r0 + u, c + d1 * r0 + u, c + d1 * r1 + u, c + d0 * r1 + u, c - Vector3(0, 9, 0), col.lightened(0.08))
		_quad(_st, c + d0 * r0 + lo, c + d1 * r0 + lo, c + d1 * r0 + u, c + d0 * r0 + u, c + d0 * 20.0, col)


func _fountain(fd: Dictionary) -> SurfaceTool:
	var c := _g(fd.center)
	var rx := float(fd.rx)
	var rz := float(fd.rz)
	var ang := deg_to_rad(float(fd.angle_deg))
	var bs := Basis(Vector3.UP, ang)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 40
	var stone := Color("1f2022") # tường ngoài đá đen (ảnh người dùng gửi)
	var basin := Color("8fd0de") # bậc bồn xanh nhạt
	for ring in [[1.0, 0.55, stone], [0.8, 0.42, basin], [0.55, 0.62, basin], [0.25, 0.85, basin]]:
		var k: float = ring[0]
		var h: float = ring[1]
		for i in N:
			var t0 := TAU * i / N
			var t1 := TAU * (i + 1) / N
			var o0 := bs * Vector3(cos(t0) * rx * k, 0, sin(t0) * rz * k)
			var o1 := bs * Vector3(cos(t1) * rx * k, 0, sin(t1) * rz * k)
			var i0 := o0 * (1.0 - 0.45 / (rx * k))
			var i1 := o1 * (1.0 - 0.45 / (rx * k))
			var lo := c.y - 0.1
			var hi := c.y + h
			_quad(_st, c + o0 + Vector3(0, lo, 0) - Vector3(0, c.y, 0), c + o1 + Vector3(0, lo - c.y, 0), c + o1 + Vector3(0, hi - c.y, 0), c + o0 + Vector3(0, hi - c.y, 0), c + Vector3(0, hi, 0) - Vector3(0, c.y, 0), ring[2])
			_quad(_st, c + o0 + Vector3(0, hi - c.y, 0), c + o1 + Vector3(0, hi - c.y, 0), c + i1 + Vector3(0, hi - c.y, 0), c + i0 + Vector3(0, hi - c.y, 0), c + Vector3(0, -10, 0), ring[2])
			_quad(_st, c + i0 + Vector3(0, lo - c.y, 0), c + i1 + Vector3(0, lo - c.y, 0), c + i1 + Vector3(0, hi - c.y, 0), c + i0 + Vector3(0, hi - c.y, 0), c + o0 * 2.0, ring[2])
			if k == 1.0:
				var wy := Vector3(0, 0.36, 0)
				_tri(water, c + wy, c + i0 + wy, c + i1 + wy, c + Vector3(0, -10, 0), Color.WHITE)
	# Đáy bể ốp gạch xanh.
	for i in N:
		var t0 := TAU * i / N
		var t1 := TAU * (i + 1) / N
		var o0 := bs * Vector3(cos(t0) * rx, 0.1, sin(t0) * rz)
		var o1 := bs * Vector3(cos(t1) * rx, 0.1, sin(t1) * rz)
		_tri(_st, c + Vector3(0, 0.1, 0), c + o0, c + o1, c + Vector3(0, -10, 0), Color("6fc0d4"))
	return water


func _fan(fd: Dictionary, roof: SurfaceTool) -> void:
	var c := _g(fd.center)
	var r := float(fd.radius)
	var bulge := Vector3(float(fd.bulge[0]), 0, -float(fd.bulge[1])).normalized()
	var across := Vector3.UP.cross(bulge).normalized()
	const N := 18
	var wall := Color("a0533a")
	var tile := Color("c0583d")
	tile.a = 0.5
	var eave := c.y + 4.2
	var ridge := c.y + 8.0
	var top := c + Vector3(0, ridge - c.y, 0)
	for i in N:
		var t0 := PI * i / N - PI * 0.5
		var t1 := PI * (i + 1) / N - PI * 0.5
		var d0 := bulge * cos(t0) + across * sin(t0)
		var d1 := bulge * cos(t1) + across * sin(t1)
		var w0 := c + d0 * (r - 1.0)
		var w1 := c + d1 * (r - 1.0)
		# Hàng cột/tường cong (cửa kính giữa các cột).
		_quad(_st, w0, w1, w1 + Vector3(0, eave - c.y, 0), w0 + Vector3(0, eave - c.y, 0), c, wall if i % 2 == 0 else Color("2c3438"))
		# Mái quạt ngói đỏ, gân mái mỗi ô.
		var e0 := c + d0 * (r + 0.6) + Vector3(0, eave - c.y - 0.3, 0)
		var e1 := c + d1 * (r + 0.6) + Vector3(0, eave - c.y - 0.3, 0)
		_tri(roof, top, e0, e1, c, tile)
		_tri(roof, c + Vector3(0, eave - c.y - 0.3, 0), e0, e1, c + Vector3(0, 30, 0), Color("6b3a2a"))
	# Mặt phẳng phía đường kính: tường kính + mái nửa vòm xanh ngọc (phần xanh trong ảnh/video).
	var a := c + across * (r + 0.6)
	var b := c - across * (r + 0.6)
	_quad(_st, c + across * (r - 1.0), c - across * (r - 1.0), c - across * (r - 1.0) + Vector3(0, eave - c.y, 0), c + across * (r - 1.0) + Vector3(0, eave - c.y, 0), c + bulge * 3.0, Color("2c3438"))
	_tri(roof, top, a + Vector3(0, eave - c.y - 0.3, 0), b + Vector3(0, eave - c.y - 0.3, 0), c + bulge * 3.0 + Vector3(0, 4, 0), tile)
	var green := Color("3f9e8e")
	var gr := r * 0.55
	for i in N:
		var t0 := PI * i / N - PI * 0.5
		var t1 := PI * (i + 1) / N - PI * 0.5
		var d0 := -bulge * cos(t0) + across * sin(t0)
		var d1 := -bulge * cos(t1) + across * sin(t1)
		var base := c - bulge * 0.5
		_quad(_st, base + d0 * gr, base + d1 * gr, base + d1 * gr + Vector3(0, 3.0, 0), base + d0 * gr + Vector3(0, 3.0, 0), base, Color("2c3438"))
		_tri(_st, base + Vector3(0, 5.2, 0), base + d0 * (gr + 0.4) + Vector3(0, 3.0, 0), base + d1 * (gr + 0.4) + Vector3(0, 3.0, 0), base, green)


func _octagon(p: Dictionary, roof: SurfaceTool) -> void:
	var c := _g(p.center)
	var r := float(p.radius)
	var tile := Color("c4593e")
	tile.a = 0.5
	var eave := 3.0
	var top := c + Vector3(0, 5.6, 0)
	for i in 8:
		var t0 := TAU * i / 8.0 + PI / 8.0
		var t1 := TAU * (i + 1) / 8.0 + PI / 8.0
		var d0 := Vector3(cos(t0), 0, sin(t0))
		var d1 := Vector3(cos(t1), 0, sin(t1))
		_box(c + d0 * (r - 0.6) - Vector3(0, 0.2, 0), Vector3(0.35, eave + 0.2, 0.35), 0.0, Color("6e3b26"))
		_tri(roof, top, c + d0 * (r + 0.5) + Vector3(0, eave, 0), c + d1 * (r + 0.5) + Vector3(0, eave, 0), c, tile)
		_tri(roof, c + Vector3(0, eave, 0), c + d0 * (r + 0.5) + Vector3(0, eave, 0), c + d1 * (r + 0.5) + Vector3(0, eave, 0), c + Vector3(0, 30, 0), Color("6b3a2a"))
	_box(c - Vector3(0, 0.3, 0), Vector3(r * 1.6, 0.45, r * 1.6), PI / 8.0, Color("b9b2a6"))


## Lan can + mặt dưới cầu ở chỗ đường xe cắt qua kênh/hồ (đường OSM; cầu theo video, dạng ESTIMATED).
func _bridges(roads: Array, profiles: Dictionary, arches: Dictionary) -> int:
	var n := 0
	for r in roads:
		if r.kind == "path" or not profiles.has(r.id):
			continue
		var rail := Color("e6e1d6")
		var fascia := Color("b9a48a")
		if arches.has(r.id):
			rail = Color(str(arches[r.id].rail))
			fascia = Color(str(arches[r.id].wall))
		var pts: Array = profiles[r.id]
		var half := float(r.width) * 0.5 + 0.25
		var inside := []
		for p in pts:
			inside.append(terrain.lake_level_at(float(p[0]), -float(p[1])) > -INF)
		var has := false
		for i in pts.size() - 1:
			if not (inside[i] or inside[i + 1] or (i > 0 and inside[i - 1]) or (i + 2 < pts.size() and inside[i + 2])):
				continue
			if pts[i][2] == null or pts[i + 1][2] == null:
				continue
			var a := Vector3(pts[i][0], float(pts[i][2]), -float(pts[i][1]))
			var b := Vector3(pts[i + 1][0], float(pts[i + 1][2]), -float(pts[i + 1][1]))
			var d := Vector3(b.x - a.x, 0, b.z - a.z)
			if d.length() < 0.05:
				continue
			var nrm := Vector3.UP.cross(d.normalized())
			var over: bool = inside[i] or inside[i + 1] # lan can chỉ trên nhịp cầu, không chắn lối đi dọc kênh ở hai đầu
			for s in [-1.0, 1.0] if over else []:
				var o: Vector3 = nrm * half * s
				var oi: Vector3 = nrm * (half - 0.3) * s
				# Lan can: tường thấp 1 m, dày 0,3 m.
				_quad(_st, a + o, b + o, b + o + Vector3(0, 1.0, 0), a + o + Vector3(0, 1.0, 0), (a + b) * 0.5, rail)
				_quad(_st, a + oi, b + oi, b + oi + Vector3(0, 1.0, 0), a + oi + Vector3(0, 1.0, 0), (a + b) * 0.5 + o * 3.0, rail)
				_quad(_st, a + o + Vector3(0, 1.0, 0), b + o + Vector3(0, 1.0, 0), b + oi + Vector3(0, 1.0, 0), a + oi + Vector3(0, 1.0, 0), (a + b) * 0.5, rail)
				# Mặt dầm cầu nhìn từ ngoài.
				_quad(_st, a + o + Vector3(0, -0.9, 0), b + o + Vector3(0, -0.9, 0), b + o, a + o, (a + b) * 0.5, fascia)
			# Mặt dưới cầu.
			_quad(_st, a + nrm * half + Vector3(0, -0.9, 0), b + nrm * half + Vector3(0, -0.9, 0), b - nrm * half + Vector3(0, -0.9, 0), a - nrm * half + Vector3(0, -0.9, 0), (a + b) * 0.5 + Vector3(0, 5, 0), fascia)
			has = true
		if has:
			n += 1
			if arches.has(r.id):
				_arch_span(pts, inside, half, fascia)
	return n


## Thành cầu vòm cuốn từ mặt cầu xuống mặt nước, chừa lỗ vòm bán elip ở giữa nhịp (theo video, ESTIMATED).
func _arch_span(pts: Array, inside: Array, half: float, col: Color) -> void:
	var i0 := -1
	var i1 := -1
	for i in pts.size():
		if inside[i]:
			if i0 < 0:
				i0 = i
			i1 = i
	if i0 < 0:
		return
	i0 = maxi(0, i0 - 1)
	i1 = mini(pts.size() - 1, i1 + 1)
	var a := Vector3(pts[i0][0], float(pts[i0][2]), -float(pts[i0][1]))
	var b := Vector3(pts[i1][0], float(pts[i1][2]), -float(pts[i1][1]))
	var mid := (a + b) * 0.5
	var water := terrain.lake_level_at(mid.x, mid.z)
	if water == -INF:
		water = 0.0
	var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var nrm := Vector3.UP.cross(d)
	const N := 18
	var deck: Array[Vector3] = []
	var arc: Array[float] = []
	for k in N + 1:
		var t := float(k) / N
		var fi := lerpf(float(i0), float(i1), t)
		var j := mini(int(fi), i1 - 1)
		var u := fi - j
		var p0 := Vector3(pts[j][0], float(pts[j][2]), -float(pts[j][1]))
		var p1 := Vector3(pts[j + 1][0], float(pts[j + 1][2]), -float(pts[j + 1][1]))
		var p := p0.lerp(p1, u) - Vector3(0, 0.9, 0)
		deck.append(p)
		var e := (t - 0.5) / 0.4
		var crown := maxf(p.y - 0.35 - water, 0.4)
		arc.append(water - 0.3 + (sqrt(1.0 - e * e) * crown if absf(e) < 1.0 else 0.0))
	for s in [-1.0, 1.0]:
		var o: Vector3 = nrm * half * s
		for k in N:
			var p0 := deck[k] + o
			var p1 := deck[k + 1] + o
			var q0 := Vector3(p0.x, minf(arc[k], p0.y), p0.z)
			var q1 := Vector3(p1.x, minf(arc[k + 1], p1.y), p1.z)
			_quad(_st, q0, q1, p1, p0, mid - o * 2.0, col.darkened(0.04 * float(k % 2)))
	for k in N:
		if arc[k] <= water - 0.25 and arc[k + 1] <= water - 0.25:
			continue
		var l0 := Vector3(deck[k].x, minf(arc[k], deck[k].y), deck[k].z)
		var l1 := Vector3(deck[k + 1].x, minf(arc[k + 1], deck[k + 1].y), deck[k + 1].z)
		_quad(_st, l0 + nrm * half, l1 + nrm * half, l1 - nrm * half, l0 - nrm * half, (l0 + l1) * 0.5 + Vector3(0, 3, 0), col.darkened(0.35))


## Hàng xe buýt điện xanh đỗ chéo (TRANG TRÍ, theo video; vị trí bãi theo ảnh vệ tinh).
func _buses(row: Dictionary) -> void:
	if not StreetDetails.MODELS:
		return
	var h := Vector2(float(row.heading[0]), float(row.heading[1]))
	var yaw := atan2(h.y, h.x) # x = E, z game = N -> Godot yaw
	for k in int(row.count):
		var c2 := Vector2(row.spots[k][0], row.spots[k][1])
		var base := _g([c2.x, c2.y])
		_box(base + Vector3(0, 0.35, 0), Vector3(10.5, 1.5, 2.5), yaw, Color("3fae4a"))
		_box(base + Vector3(0, 1.85, 0), Vector3(10.3, 0.95, 2.45), yaw, Color("1e2a2e"))
		_box(base + Vector3(0, 2.8, 0), Vector3(10.5, 0.3, 2.5), yaw, Color("e9e7df"))
		_box(base + Vector3(0, 0.35, 0), Vector3(10.55, 0.35, 2.52), yaw, Color("e8c531"))
		for sx in [-3.6, 3.6]:
			for sz in [-1.1, 1.1]:
				_box(base + Basis(Vector3.UP, yaw) * Vector3(sx, 0.0, sz), Vector3(0.9, 0.7, 0.3), yaw, Color("161616"))


## Bỏ cây (trang trí) mọc trên dải kẻ ô chéo vàng chỗ xe buýt đỗ.
static func _off_hatch(trees: Array, hatch: Array) -> Array:
	return trees.filter(func(t):
		for h in hatch:
			var d := Vector2(float(t[0]) - float(h[0]), float(t[1]) - float(h[1]))
			var u := d.dot(Vector2(float(h[3]), float(h[4])))
			if absf(d.dot(Vector2(-float(h[4]), float(h[3])))) < 1.2 and u > 0.0 and u < float(h[6]) + 0.6:
				return false
		return true)


## Dải công viên giữa Phố Cát Bà và kênh (tools/park-strip.py): bãi cỏ cắt tỉa, mặt lối đi OSM lát gạch hồng/xám có
## bó viền, hàng rào cây phía đường, cây tán lá. Lối đi theo vị trí OSM; cây, rào cây là TRANG TRÍ.
func _park(pk: Dictionary, paving_mat: ShaderMaterial, street_trees: Array = []) -> void:
	var lawn := SurfaceTool.new()
	lawn.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in pk.lawn:
		_piece(lawn, cell, 0.05)
	if pk.has("median"):
		for cell in pk.median.lawn:
			_piece(lawn, cell, 0.17)
		_kerbs(pk.median.edges, 0.05, 0.14, 0.18)
	var lm := ShaderMaterial.new()
	lm.shader = load("res://shaders/lawn.gdshader")
	lm.set_shader_parameter("noise_tex", paving_mat.get_shader_parameter("noise_tex"))
	_add("ParkLawn", lawn, lm, true)
	var walk := SurfaceTool.new()
	walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in pk.walk:
		_piece(walk, cell, 0.09)
	var wm: ShaderMaterial = paving_mat.duplicate()
	wm.set_shader_parameter("tile_size", Vector2(0.5, 0.5))
	wm.set_shader_parameter("stone", Color(0.58, 0.57, 0.55))
	wm.set_shader_parameter("alt", Color(0.66, 0.48, 0.45))
	wm.set_shader_parameter("alt_mix", 1.0)
	_add("ParkWalk", walk, wm, true)
	_kerbs(pk.edges, 0.09, 0.08, 0.1)
	# Hàng rào cây thấp phía Phố Cát Bà (thụt vào 1 m trong mép công viên).
	var hedge := Color("4a6d2c")
	var main_st := _st
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for hl in pk.hedges:
		for i in hl.size() - 1:
			var a := Vector2(float(hl[i][0]), -float(hl[i][1]))
			var b := Vector2(float(hl[i + 1][0]), -float(hl[i + 1][1]))
			var n := int(ceil(a.distance_to(b) / 2.5))
			var dir := (b - a).normalized()
			for k in n:
				var p := a.lerp(b, (k + 0.5) / n)
				var side := Vector2(-dir.y, dir.x)
				var q := p + side * 1.0
				if not _in_park(q, pk):
					q = p - side * 1.0
				var y := terrain.height_at(q.x, q.y)
				_box(Vector3(q.x, y - 0.2, q.y), Vector3(a.distance_to(b) / n + 0.1, 1.05, 0.8), atan2(-dir.y, dir.x), hedge.lightened(0.05 * float(k % 3)))
	_add("ParkHedges", _st, Pbr.surface(Pbr.L_FOLIAGE, 1.1, 1.0, 0.8), true)
	_st = main_st
	# Cây tán lá (MultiMesh).
	var keep := _st
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk: Array[Vector3] = [Vector3(0, -0.3, 0), Vector3(0.1, 2.4, 0), Vector3(0.05, 3.6, 0.1)]
	var tr: Array[float] = [0.24, 0.18, 0.12]
	_tube(trunk, tr, Color("5b4532"))
	_st.generate_normals()
	_st.index()
	var tmesh := _st.commit()
	_st = keep
	tmesh.surface_set_material(0, Pbr.surface(Pbr.L_BARK, 0.9, 1.0, 0.95))
	var lumps := [[Vector3(0.1, 5.7, 0), Vector3(1.9, 1.3, 1.9)], [Vector3(1.3, 4.7, 0.6), Vector3(1.5, 1.1, 1.5)], [Vector3(-1.2, 4.9, -0.6), Vector3(1.6, 1.1, 1.5)], [Vector3(-0.4, 4.4, 1.3), Vector3(1.5, 1.0, 1.3)], [Vector3(0.4, 4.4, -1.3), Vector3(1.4, 1.0, 1.4)]]
	var crown_mat := ShaderMaterial.new()
	crown_mat.shader = load("res://shaders/leaves.gdshader")
	crown_mat.set_shader_parameter("noise_tex", paving_mat.get_shader_parameter("noise_tex"))
	# Hai mức chi tiết: gần (tới 70 m) và xa.
	var meshes: Array[ArrayMesh] = []
	for lod in 2:
		var cr := SurfaceTool.new()
		cr.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in lumps.size():
			Vegetation.crown(cr, lumps[i][0], lumps[i][1], [4, 3][lod], [6, 4][lod], 3.3, 6.9)
			Vegetation.cards(cr, lumps[i][0], lumps[i][1], [13, 4][lod], [1.6, 2.6][lod], 3.3, 6.9, 500 + i)
		cr.index()
		var full: ArrayMesh = cr.commit(tmesh.duplicate())
		full.surface_set_material(0, tmesh.surface_get_material(0))
		full.surface_set_material(1, crown_mat)
		meshes.append(full)
	var all_trees: Array = pk.trees.duplicate()
	all_trees.append_array(street_trees)
	var axis := XanhAxis.load_data()
	for t in axis.get("trees", []): # vòm cây lớn trục trung tâm
		all_trees.append([t[0], t[1], 1.05 + 0.25 * fposmod(float(t[0]) * 3.7, 1.0), float(t[1])])
	for t in axis.get("street_trees", []): # cây nhỏ hai bên phố
		all_trees.append([t[0], t[1], 0.62, float(t[0])])
	all_trees.append_array(Landmarks.load_data().get("trees", [])) # cây sân chợ, sân trường (theo tán cây trên Esri)
	var groups := {}
	for t in all_trees:
		var x := float(t[0])
		var z := -float(t[1])
		var sc := float(t[2]) * 1.25
		var key := Vector2i(floori(x / 80.0), floori(z / 80.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(Transform3D(Basis(Vector3.UP, float(t[3])).scaled(Vector3(sc, sc, sc)), Vector3(x, terrain.surface_at(x, z), z)))
	for key in groups:
		Solids.trunks(groups[key], 0.21, 3.6)
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[lod]
			mm.instance_count = groups[key].size()
			for i in mm.instance_count:
				mm.set_instance_transform(i, groups[key][i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "ParkTrees_%d_%d_lod%d" % [key.x, key.y, lod]
			mmi.multimesh = mm
			mmi.visibility_range_begin = 0.0 if lod == 0 else 70.0
			mmi.visibility_range_end = 70.0 if lod == 0 else 900.0
			if lod == 1:
				mmi.add_to_group("far_shadow")
			add_child(mmi)
			if lod == 0:
				Quality.lean_shadow(mmi, meshes[1])
	_grass(pk)


## Bụi cỏ thấp trên bãi cỏ công viên và dải phân cách (TRANG TRÍ), khối 24 m, chỉ vẽ gần camera.
func _grass(pk: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in 3:
		var u := Vector3(cos(q * PI / 3.0), 0, sin(q * PI / 3.0)) * 0.34
		var o := Vector3(sin(q * 2.1), 0, cos(q * 2.1)) * 0.1
		var up := Vector3(0, 0.17, 0)
		for v in [[o - u, 0, 1], [o + u, 1, 1], [o + u + up, 1, 0], [o - u, 0, 1], [o + u + up, 1, 0], [o - u + up, 0, 0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0])
	st.index()
	var mesh := st.commit()
	var gm := ShaderMaterial.new()
	gm.shader = Pbr.shader("grass")
	mesh.surface_set_material(0, gm)
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var chunks := {}
	var sets := [[pk.lawn, 0.05]]
	if pk.has("median"):
		sets.append([pk.median.lawn, 0.17])
	for pair in sets:
		for cell in pair[0]:
			var ring := PackedVector2Array()
			var y := 0.0
			for p in cell:
				ring.append(Vector2(float(p[0]), -float(p[1])))
			var idx := Geometry2D.triangulate_polygon(ring)
			for t in range(0, idx.size(), 3):
				var a := ring[idx[t]]
				var b := ring[idx[t + 1]]
				var c := ring[idx[t + 2]]
				var ha := _ph(cell[idx[t]]).y
				var hb := _ph(cell[idx[t + 1]]).y
				var hc := _ph(cell[idx[t + 2]]).y
				var n := absf((b - a).cross(c - a)) * 0.5 * 5.0
				for k in int(n) + (1 if rng.randf() < fmod(n, 1.0) else 0):
					var r1 := sqrt(rng.randf())
					var r2 := rng.randf()
					var g := a * (1.0 - r1) + b * r1 * (1.0 - r2) + c * r1 * r2
					y = ha * (1.0 - r1) + hb * r1 * (1.0 - r2) + hc * r1 * r2 + float(pair[1]) - 0.02
					var key := Vector2i(floori(g.x / 24.0), floori(g.y / 24.0))
					if not chunks.has(key):
						chunks[key] = []
					var s := rng.randf_range(0.6, 1.25)
					chunks[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(g.x, y, g.y)))
	for key in chunks:
		var list: Array = chunks[key]
		var gmm := MultiMesh.new()
		gmm.transform_format = MultiMesh.TRANSFORM_3D
		gmm.mesh = mesh
		gmm.instance_count = list.size()
		for i in list.size():
			gmm.set_instance_transform(i, list[i])
		var gi := MultiMeshInstance3D.new()
		gi.multimesh = gmm
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = 60.0
		gi.add_to_group("grass")
		add_child(gi)


## Bó vỉa dọc polyline (điểm [x, z, cao độ mặt đường hoặc null]): rộng 2*half, cao hơn mặt (y + lift) một đoạn top.
func _kerbs(edges: Array, lift: float, half: float, top: float) -> void:
	var kerb := Color("bdb8ae")
	for e in edges:
		for i in e.size() - 1:
			var a := _ph(e[i]) + Vector3(0, lift, 0)
			var b := _ph(e[i + 1]) + Vector3(0, lift, 0)
			var d := Vector3(b.x - a.x, 0, b.z - a.z)
			if d.length() < 0.05:
				continue
			var nrm := Vector3.UP.cross(d.normalized()) * half
			var up := Vector3(0, top, 0)
			var lo := Vector3(0, -0.25, 0)
			_quad(_st, a - nrm + up, b - nrm + up, b + nrm + up, a + nrm + up, (a + b) * 0.5 + lo, kerb)
			_quad(_st, a + nrm + lo, b + nrm + lo, b + nrm + up, a + nrm + up, (a + b) * 0.5 - nrm, kerb.darkened(0.1))
			_quad(_st, a - nrm + lo, b - nrm + lo, b - nrm + up, a - nrm + up, (a + b) * 0.5 + nrm, kerb.darkened(0.1))


## Điểm dữ liệu [x, z, ...] đặt lên mặt nền chung.
func _ph(p) -> Vector3:
	var x := float(p[0])
	var z := -float(p[1])
	return Vector3(x, terrain.surface_at(x, z), z)


func _piece(st: SurfaceTool, cell: Array, lift: float) -> void:
	var ring := PackedVector2Array()
	var hs: Array[float] = []
	for p in cell:
		ring.append(Vector2(float(p[0]), -float(p[1])))
		hs.append(_ph(p).y + lift)
	var idx := Geometry2D.triangulate_polygon(ring)
	for t in range(0, idx.size(), 3):
		var v: Array[Vector3] = []
		for k in 3:
			var i: int = idx[t + k]
			v.append(Vector3(ring[i].x, hs[i], ring[i].y))
		_tri(st, v[0], v[1], v[2], (v[0] + v[1] + v[2]) / 3.0 - Vector3(0, 5, 0), Color.WHITE)


func _in_park(q: Vector2, pk: Dictionary) -> bool:
	for poly in pk.polygons:
		var ring := PackedVector2Array()
		for p in poly:
			ring.append(Vector2(float(p[0]), -float(p[1])))
		if Geometry2D.is_point_in_polygon(q, ring):
			return true
	return false


## Khối tán lá thấp đa giác (cầu dẹt, lệch đỉnh ngẫu nhiên cố định).
func _blob(c: Vector3, r: Vector3, col: Color, LAT := 5, LON := 8) -> void:
	_soft = true
	var g: Array = []
	for i in LAT + 1:
		var row: Array[Vector3] = []
		var phi := PI * i / LAT
		for j in LON:
			var th := TAU * j / LON + (0.3 if i % 2 else 0.0)
			var k := 0.85 + 0.3 * fposmod(sin(i * 12.99 + j * 78.23 + c.x * 3.1) * 43758.5, 1.0)
			row.append(c + Vector3(sin(phi) * cos(th) * r.x * k, cos(phi) * r.y * k, sin(phi) * sin(th) * r.z * k))
		g.append(row)
	for i in LAT:
		for j in LON:
			var j2 := (j + 1) % LON
			_quad(_st, g[i][j], g[i][j2], g[i + 1][j2], g[i + 1][j], c, col.lightened(0.06 * float((i * 3 + j) % 3)))
	_soft = false


## Vạch sơn (tools/road-marks.py): vạch qua đường trắng và dải ô chéo vàng dọc mép quảng trường (ESTIMATED).
## Tất cả nằm trong một lưới riêng KHÔNG va chạm (chỉ là hình vẽ), bám theo mặt đường.
func _marks(mk: Dictionary) -> void:
	var white := Color("eeeeea")
	var yellow := Color("e8b923")
	_paint = SurfaceTool.new()
	_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in mk.zebras:
		var c := Vector2(float(z.c[0]), -float(z.c[1]))
		var d := Vector2(float(z.dir[0]), -float(z.dir[1]))
		var n := Vector2(d.y, -d.x)
		var w := float(z.width) * 0.5 - 0.3
		var off := -w
		while off < w:
			var m := c + n * (off + 0.25)
			_stripe(m - d * 1.5, m + d * 1.5, 0.5, white)
			off += 1.0
	# Dải ô chéo: nền nhựa liền mạch từ mép đường tới mép sân, trên đó kẻ vạch vàng.
	var pts_in: Array[Vector2] = []
	var pts_out: Array[Vector2] = []
	for h in mk.hatch:
		var c := Vector2(float(h[0]), -float(h[1]))
		var n := Vector2(float(h[3]), -float(h[4]))
		pts_in.append(c + n * float(h[5]))
		pts_out.append(c + n * float(h[6]))
	var base := SurfaceTool.new()
	base.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LAT := 4
	for i in pts_in.size() - 1:
		for k in LAT:
			var q: Array[Vector3] = []
			for e in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var p := pts_in[e[0]].lerp(pts_out[e[0]] + (pts_out[e[0]] - pts_in[e[0]]).normalized() * 0.4, float(e[1]) / LAT)
				q.append(Vector3(p.x, terrain.surface_at(p.x, p.y) + 0.038, p.y))
			_quad(base, q[0], q[1], q[2], q[3], (q[0] + q[2]) * 0.5 - Vector3(0, 3, 0), Color(0, 0, 1.0 / 8.0))
	_add("HatchBase", base, road_mat, false)
	for i in pts_in.size() - 1:
		_stripe(pts_in[i], pts_in[i + 1], 0.15, yellow)
		_stripe(pts_out[i], pts_out[i + 1], 0.15, yellow)
	var k := 0
	while k + 3 < pts_in.size():
		_stripe(pts_in[k], pts_out[k + 3], 0.15, yellow)
		_stripe(pts_out[k], pts_in[k + 3], 0.15, yellow)
		k += 3


var _paint: SurfaceTool


## Vạch sơn rộng w từ a tới b (x, z Godot), chia đoạn 0,5 m để bám mặt đường.
func _stripe(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var len := a.distance_to(b)
	if len < 0.01:
		return
	var n := (b - a).orthogonal() / len * w * 0.5
	var m := ceili(len / 0.5)
	_paint.set_color(col)
	for i in m:
		var v: Array[Vector3] = []
		for e in [a.lerp(b, float(i) / m) - n, a.lerp(b, float(i + 1) / m) - n, a.lerp(b, float(i + 1) / m) + n, a.lerp(b, float(i) / m) + n]:
			v.append(Vector3(e.x, terrain.surface_at(e.x, e.y) + 0.055, e.y))
		for t in [0, 1, 2, 0, 2, 3]:
			_paint.add_vertex(v[t])


func _finish_paint() -> void:
	if _paint == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/road_mark.gdshader")
	_add("RoadMarks", _paint, mat, false)


## Người đi dạo (TRANG TRÍ, không phải dữ liệu): người trên quảng trường và lối đi công viên, vẽ bởi scripts/crowd.gd,
## vị trí ngẫu nhiên có hạt cố định, tránh đài phun, đá tưởng niệm, chân cổng vòm.
func _people(f: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1959
	var spots: Array[Vector3] = []
	var clear := func(_g: Vector2) -> bool: return false
	if f.has("plaza"):
		var ring := PackedVector2Array()
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in f.plaza.ring:
			var v := Vector2(float(q[0]), float(q[1]))
			ring.append(v)
			lo = lo.min(v)
			hi = hi.max(v)
		var avoid := [[f.fountain.center, 8.5], [f.memorial.center, 7.5], [f.arch.a, 3.0], [f.arch.b, 3.0], [[189.5, -361.4], 3.2]]
		clear = func(g: Vector2) -> bool:
			if not Geometry2D.is_point_in_polygon(g, ring):
				return false
			for av in avoid:
				if g.distance_to(Vector2(float(av[0][0]), float(av[0][1]))) < float(av[1]):
					return false
			return true
		if f.has("bus_row"):
			for b in f.bus_row.spots: # hai nửa thân xe
				var h := Vector2(f.bus_row.heading[0], f.bus_row.heading[1])
				for side: float in [-2.8, 2.8]:
					avoid.append([[float(b[0]) + h.x * side, float(b[1]) + h.y * side], 3.4])
		var tries := 0
		while spots.size() < 60 and tries < 4000:
			tries += 1
			var g := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
			if clear.call(g):
				spots.append(Vector3(g.x, float(f.plaza.level) + 0.02, -g.y))
	var on_plaza := spots.size()
	if f.has("park"):
		var cells: Array = f.park.walk
		for i in 22:
			var c: Array = cells[rng.randi_range(0, cells.size() - 1)]
			spots.append(_ph(c[0]) + Vector3(0, 0.09, 0))
	# Trên sân: gần nửa đi dạo theo đoạn thẳng trống trải, còn lại đứng thành nhóm. Trong công viên: đứng ngắm hoặc nói chuyện.
	var made := 0
	for k in spots.size():
		var p := spots[k]
		var shirt: Color = Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()]
		var kind: String = Crowd.ADULTS[rng.randi() % Crowd.ADULTS.size()]
		if k < on_plaza and k % 2 == 0:
			var way := Vector2.from_angle(rng.randf() * TAU)
			var end := p
			for m in range(1, 26):
				var g := Vector2(p.x, -p.z) + way * m
				if not clear.call(g):
					break
				end = Vector3(g.x, p.y, -g.y)
			if end.distance_to(p) > 5.0:
				Crowd.add(kind, PackedVector3Array([p, end]), 0.0, false, shirt)
				made += 1
				continue
		if k % 3 == 1:
			Crowd.add_group(p, 2 + rng.randi() % 2, rng)
			made += 2
		else:
			Crowd.add(kind, PackedVector3Array([p]), rng.randf() * TAU, false, shirt)
			made += 1
	print("Người đi dạo (trang trí): khoảng %d" % made)


func _road_gap(g: Dictionary, paving_mat: ShaderMaterial) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strip: Array = g.strip
	var yellow := Color("e8b923")
	var mids: Array[Vector3] = []
	var prev: Array = []
	const LAT := 18
	for i in strip.size():
		var a: Vector3 = _ph([strip[i][0], strip[i][1], strip[i][2]])
		var b: Vector3 = _ph([strip[i][3], strip[i][4], strip[i][5]])
		var row: Array[Vector3] = []
		for k in LAT + 1:
			var q := a.lerp(b, float(k) / LAT)
			row.append(_ph([q.x, -q.z]) + Vector3(0, 0.05, 0))
		mids.append(row[LAT / 2] + Vector3(0, 0.02, 0))
		if i > 0:
			for k in LAT:
				_quad(st, prev[k], row[k], row[k + 1], prev[k + 1], (prev[k] + row[k + 1]) * 0.5 - Vector3(0, 3, 0), Color(0, 0, 1.0 / 8.0))
		prev = row
	# Cùng vật liệu với dải đường, loại mặt 1 (nhựa): shader chỉ tô chỗ chưa có lòng đường nên không lộ mảng vá.
	_add("PhoCatBaInfill", st, road_mat, true)
	if _paint == null:
		_paint = SurfaceTool.new()
		_paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in mids.size() - 1:
		var p := Vector2(mids[i].x, mids[i].z)
		var q := Vector2(mids[i + 1].x, mids[i + 1].z)
		var n := (q - p).normalized().orthogonal() * 0.12
		_stripe(p + n, q + n, 0.12, yellow)
		_stripe(p - n, q - n, 0.12, yellow)
