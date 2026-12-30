class_name MeshKit
extends Node3D
## Bộ dựng khối dùng chung (CatCoWalk, Resort): gom tam giác theo vật liệu, tường, thanh, sàn, va chạm, bản sao.

const WOOD := Color("5b4636")
const DARK_WOOD := Color("3e3029")
const STRAW := Color("a5957a")
var terrain: IslandTerrain
var _st := {} # tên vật liệu -> SurfaceTool
var _hit := PackedVector3Array() # tam giác va chạm


func _begin(names: Array) -> void:
	for k in names:
		_st[k] = SurfaceTool.new()
		_st[k].begin(Mesh.PRIMITIVE_TRIANGLES)


## Chốt mọi khối thành MeshInstance3D và một thân va chạm. `no_shadow`: vật liệu không cần đổ bóng.
func _finish(mats: Dictionary, prefix: String, range_end: float, no_shadow: Array = []) -> void:
	for k in mats:
		_st[k].index()
		var mesh: ArrayMesh = _st[k].commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, mats[k])
		var mi := MeshInstance3D.new()
		mi.name = prefix + "_" + str(k)
		mi.mesh = mesh
		mi.visibility_range_end = range_end
		if k in no_shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	if _hit.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = prefix + "Body"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_hit)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _ground(p: Vector3) -> float:
	return terrain.height_at(p.x, p.z)


static func _game_ring(points: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in points:
		r.append(Vector2(p[0], -float(p[1])))
	return r


func _tri(mat: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	var st: SurfaceTool = _st[mat]
	st.set_color(col)
	st.set_normal(n)
	# Mặt trước của Godot theo chiều kim đồng hồ: tích có hướng ngược pháp tuyến.
	for v in ([a, c, b] if (b - a).cross(c - a).dot(n) > 0.0 else [a, b, c]):
		st.add_vertex(v)


func _quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(mat, a, b, c, n, col)
	_tri(mat, a, c, d, n, col)


func _solid(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_hit.append_array([a, b, c, a, c, d])


## Bốn góc với màu và pháp tuyến riêng từng góc: mặt cong mượt, chuyển màu không thấy vệt.
func _quad4(mat: String, p: Array, n: Array, c: Array) -> void:
	var st: SurfaceTool = _st[mat]
	var face := (Vector3(p[1]) - Vector3(p[0])).cross(Vector3(p[2]) - Vector3(p[0]))
	if face.length_squared() < 1e-10:
		face = (Vector3(p[2]) - Vector3(p[0])).cross(Vector3(p[3]) - Vector3(p[0]))
	for i: int in ([0, 2, 1, 0, 3, 2] if face.dot(n[0]) > 0.0 else [0, 1, 2, 0, 2, 3]):
		st.set_color(c[i])
		st.set_normal(n[i])
		st.add_vertex(p[i])


## Máng trượt nước liền một dải: lòng máng, mặt ngoài và hai mép đều có hình (nhìn từ phía nào cũng thấy), có va chạm.
## `line`: đáy máng, đã đủ mịn (khoảng 0,3–0,8 m một điểm); r: bán kính lòng máng.
func _chute(line: PackedVector3Array, r: float, col: Color, mat := "steel") -> void:
	const SIDES := 10
	const THICK := 0.07
	var inner: Array = []
	var outer: Array = []
	var norms: Array = []
	for i in line.size():
		var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := Vector3(-d.z, 0, d.x).normalized()
		var up := side.cross(d).normalized()
		if up.y < 0.0:
			up = -up
		var a: Array[Vector3] = []
		var b: Array[Vector3] = []
		var m: Array[Vector3] = []
		for k in SIDES + 1:
			var g := PI * k / SIDES # 0..PI: từ mép này xuống đáy sang mép kia
			var out := side * cos(g) - up * sin(g)
			a.append(line[i] + up * r + out * r)
			b.append(line[i] + up * r + out * (r + THICK))
			m.append(out)
		inner.append(a)
		outer.append(b)
		norms.append(m)
		if i == 0:
			continue
		var tone := [col, col, col, col]
		var dark := col.darkened(0.12)
		var shade := [dark, dark, dark, dark]
		for k in SIDES:
			var p: Array = [inner[i - 1][k], inner[i - 1][k + 1], a[k + 1], a[k]]
			_quad4(mat, p, [-norms[i - 1][k], -norms[i - 1][k + 1], -m[k + 1], -m[k]], tone)
			_quad4(mat, [outer[i - 1][k], outer[i - 1][k + 1], b[k + 1], b[k]], [norms[i - 1][k], norms[i - 1][k + 1], m[k + 1], m[k]], shade)
			if k % 2 == 0:
				_solid(inner[i - 1][k], inner[i - 1][k + 2], a[k + 2], a[k])
		for k: int in [0, SIDES]: # mép máng
			_quad(mat, inner[i - 1][k], outer[i - 1][k], b[k], a[k], up, col.lightened(0.18))
	for i: int in [0, line.size() - 1]: # bịt bề dày ở hai đầu
		var d := (line[1] - line[0] if i == 0 else line[i - 1] - line[i]).normalized()
		for k in SIDES:
			_quad(mat, inner[i][k], inner[i][k + 1], outer[i][k + 1], outer[i][k], -d, col.lightened(0.1))


## Thanh hộp dọc đoạn a-b (tâm đáy), rộng w, cao h.
func _bar(mat: String, a: Vector3, b: Vector3, w: float, h: float, col: Color) -> void:
	var d := b - a
	var n := Vector3(-d.z, 0, d.x).normalized() * w * 0.5
	var up := Vector3.UP * h
	_quad(mat, a - n + up, a + n + up, b + n + up, b - n + up, Vector3.UP, col)
	_quad(mat, a + n, b + n, b + n + up, a + n + up, n.normalized(), col)
	_quad(mat, a - n, b - n, b - n + up, a - n + up, -n.normalized(), col)
	_quad(mat, a - n, a + n, a + n + up, a - n + up, -d.normalized(), col)
	_quad(mat, b - n, b + n, b + n + up, b - n + up, d.normalized(), col)


## Hai mép của tim đường (nối góc vát).
func _edges(line: PackedVector3Array, half: Variant) -> Array: # half: một số, hoặc mảng theo từng điểm
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var n := line.size()
	for i in n:
		var d0 := line[i] - line[maxi(i - 1, 0)]
		var d1 := line[mini(i + 1, n - 1)] - line[i]
		d0.y = 0
		d1.y = 0
		if i == 0:
			d0 = d1
		if i == n - 1:
			d1 = d0
		d0 = d0.normalized()
		d1 = d1.normalized()
		var dir := (d0 + d1).normalized()
		# +1 = bên trái hướng đi trong tọa độ game (z Bắc) = (-dz, dx) game
		var nl := Vector3(dir.z, 0, -dir.x)
		var m := 1.0 / maxf(nl.dot(Vector3(d1.z, 0, -d1.x)), 0.6)
		var w: float = half if half is float else half[i]
		left.append(line[i] + nl * w * m)
		right.append(line[i] - nl * w * m)
	return [left, right]


func _wall_hit(a: Vector3, b: Vector3, h: float) -> void:
	_solid(a, b, b + Vector3.UP * h, a + Vector3.UP * h)


func _flat(mat: String, ring: PackedVector2Array, y: float, col: Color, solid := true) -> void:
	var idx := Geometry2D.triangulate_polygon(ring)
	for t in range(0, idx.size(), 3):
		var v: Array[Vector3] = []
		for q in 3:
			v.append(Vector3(ring[idx[t + q]].x, y, ring[idx[t + q]].y))
		_tri(mat, v[0], v[1], v[2], Vector3.UP, col)
		if solid:
			_hit.append_array(v)


func _outward(ring: PackedVector2Array, a: Vector2, b: Vector2) -> Vector2:
	var n := (b - a).normalized().orthogonal()
	return -n if Geometry2D.is_point_in_polygon((a + b) * 0.5 + n * 0.3, ring) else n


func _strut(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := (b - a).normalized()
	var n := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * w * 0.5
	var u := d.cross(n).normalized() * w * 0.5
	for k in 4:
		var p: Vector3 = [n + u, u - n, -n - u, n - u][k]
		var q: Vector3 = [u - n, -n - u, n - u, n + u][k]
		_quad("steel", a + p, a + q, b + q, b + p, (p + q).normalized(), col)


func _cylinder(r0: float, r1: float, h: float, sides: int, offset: Vector3, basis: Basis) -> ArrayMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = r0
	m.top_radius = r1
	m.height = h
	m.radial_segments = sides
	m.rings = 0
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(basis, offset))
	st.index()
	return st.commit()


## Chia theo ô 80 m để loại bỏ khối ngoài tầm nhìn.
func _instances(node_name: String, mesh: Mesh, list: Array[Transform3D], mat: Material, col: Color, range_end: float) -> void:
	var cells := {}
	for t in list:
		var key := Vector2i(floori(t.origin.x / 80.0), floori(t.origin.z / 80.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(t)
	for key in cells:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = cells[key].size()
		for i in cells[key].size():
			var t: Transform3D = cells[key][i]
			mm.set_instance_transform(i, t)
			mm.set_instance_color(i, col.darkened(0.16 * fposmod(t.origin.x * 7.31 + t.origin.z * 3.17, 1.0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [node_name, key.x, key.y]
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.visibility_range_end = range_end
		if node_name == "Shrubs":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


# ---------- tiện ích dựng đồ vật (bãi tắm, trục trung tâm) ----------

func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


static func _line(points: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in points:
		r.append(Vector2(p[0], -float(p[1])))
	return r


static func _round(ring: PackedVector2Array, times: int) -> PackedVector2Array:
	for pass_i in times:
		var r := PackedVector2Array()
		for i in ring.size():
			r.append(ring[i].lerp(ring[(i + 1) % ring.size()], 0.25))
			r.append(ring[i].lerp(ring[(i + 1) % ring.size()], 0.75))
		ring = r
	return ring


## Làm mềm góc của đường gấp khúc hở, giữ nguyên hai đầu.
static func _round_open(line: PackedVector2Array, times := 2) -> PackedVector2Array:
	for pass_i in times:
		var r := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			r.append(line[i].lerp(line[i + 1], 0.25))
			r.append(line[i].lerp(line[i + 1], 0.75))
		r.append(line[line.size() - 1])
		line = r
	return line


## Các điểm cách đều `gap` dọc đường gấp khúc: [điểm, hướng đi, mét].
static func _walk(line: PackedVector2Array, gap: float, start := 0.0) -> Array:
	var out := []
	var next := start
	var run := 0.0
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var len := a.distance_to(b)
		while next <= run + len:
			out.append([a.lerp(b, (next - run) / maxf(len, 0.001)), (b - a) / maxf(len, 0.001), next])
			next += gap
		run += len
	return out


## Khối hộp xoay: tâm c, trục dài `axis`, dài l, rộng w.
func _block(mat: String, c: Vector2, axis: Vector2, l: float, w: float, y0: float, y1: float, col: Color, solid := false) -> void:
	var a := axis * l * 0.5
	_bar(mat, _v(c - a, y0), _v(c + a, y0), w, y1 - y0, col)
	if solid:
		var o := axis.orthogonal() * w * 0.5
		for s in [-1.0, 1.0]:
			_solid(_v(c - a + o * s, y0), _v(c + a + o * s, y0), _v(c + a + o * s, y1), _v(c - a + o * s, y1))
			_solid(_v(c + a * s - o, y0), _v(c + a * s + o, y0), _v(c + a * s + o, y1), _v(c + a * s - o, y1))
		_solid(_v(c - a - o, y1), _v(c + a - o, y1), _v(c + a + o, y1), _v(c - a + o, y1))


## Mái dốc bốn phía trên khung chữ nhật xoay, có mép chìa và mặt dưới.
func _hip(mat: String, c: Vector2, axis: Vector2, l: float, w: float, y: float, h: float, col: Color) -> void:
	var u := axis * l * 0.5
	var o := axis.orthogonal() * w * 0.5
	var r := axis * maxf(l - w, 0.0) * 0.5
	var p := [c - u - o, c + u - o, c + u + o, c - u + o]
	var t0 := _v(c - r, y + h)
	var t1 := _v(c + r, y + h)
	var up := func(d: Vector2) -> Vector3: return Vector3(d.x, w * 0.5 / maxf(h, 0.1), d.y).normalized()
	var on := axis.orthogonal()
	_quad(mat, _v(p[0], y), _v(p[1], y), t1, t0, up.call(-on), col)
	_quad(mat, _v(p[2], y), _v(p[3], y), t0, t1, up.call(on), col.darkened(0.05))
	_tri(mat, _v(p[1], y), _v(p[2], y), t1, up.call(axis), col.darkened(0.03))
	_tri(mat, _v(p[3], y), _v(p[0], y), t0, up.call(-axis), col.darkened(0.03))
	for i in 4:
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % 4]
		var n := ((a + b) * 0.5 - c).normalized()
		_quad(mat, _v(a, y - 0.14), _v(b, y - 0.14), _v(b, y), _v(a, y), Vector3(n.x, 0, n.y), col.darkened(0.25))
	_quad("wood", _v(p[0], y - 0.14), _v(p[1], y - 0.14), _v(p[2], y - 0.14), _v(p[3], y - 0.14), Vector3.DOWN, WOOD)


func _post(p: Vector2, y0: float, y1: float, w: float, col: Color, mat := "wood") -> void:
	_bar(mat, _v(p - Vector2(w * 0.5, 0), y0), _v(p + Vector2(w * 0.5, 0), y0), w, y1 - y0, col)


## Lan can gỗ/thép: hai thanh ngang và cọc cách 1,4 m, có va chạm.
func _railing(a: Vector2, b: Vector2, y: float, col: Color, mat := "wood") -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.4))
	for k in n + 1:
		_post(a.lerp(b, float(k) / n), y, y + 1.0, 0.09, col, mat)
	for h in [0.48, 0.94]:
		_bar(mat, _v(a, y + h), _v(b, y + h), 0.07, 0.07, col)
	_wall_hit(_v(a, y), _v(b, y), 1.1)


## Dây đèn bóng tròn võng giữa hai điểm.
func _bulbs(a: Vector3, b: Vector3) -> void:
	var n := maxi(2, roundi(a.distance_to(b) / 0.9))
	for k in range(1, n):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3.UP * (4.0 * t * (1.0 - t) * 0.28)
		_bar("bulb", p - Vector3(0.035, 0.04, 0), p + Vector3(0.035, -0.04, 0), 0.07, 0.08, Color("ffd98a"))


## Bộ bàn ghế gỗ nhỏ.
func _table(p: Vector2, y: float) -> void:
	_block("wood", p, Vector2.RIGHT, 0.9, 0.9, y + 0.68, y + 0.74, Color("7b5a42"))
	_post(p, y, y + 0.68, 0.1, DARK_WOOD)
	for d: Vector2 in [Vector2(0.85, 0), Vector2(-0.85, 0), Vector2(0, 0.85), Vector2(0, -0.85)]:
		_block("wood", p + d, Vector2.RIGHT, 0.42, 0.42, y + 0.4, y + 0.46, DARK_WOOD)
		_block("wood", p + d * 1.22, Vector2(-d.y, d.x).normalized(), 0.42, 0.05, y + 0.46, y + 0.88, DARK_WOOD)
		_post(p + d, y, y + 0.4, 0.3, DARK_WOOD)


## Nguyên mẫu cho MultiMesh: dựng bằng các hàm khối rồi chốt thành một lưới.
func _proto(make: Callable) -> ArrayMesh:
	_st["_"] = SurfaceTool.new()
	_st["_"].begin(Mesh.PRIMITIVE_TRIANGLES)
	make.call()
	_st["_"].index()
	var mesh: ArrayMesh = _st["_"].commit()
	_st.erase("_")
	return mesh


## Dù lá: hai lớp rơm xòe, mép răng cưa, chỏm buộc túm (ảnh Cát Cò 3).
func _straw_umbrella() -> void:
	_bar("_", Vector3(-0.06, 0, 0), Vector3(0.06, 0, 0), 0.12, 2.75, Color("4a3a2f"))
	for layer in 2:
		var r: float = [1.95, 1.25][layer]
		var y0: float = [2.02, 2.42][layer]
		var y1: float = [2.75, 3.12][layer]
		for k in 16:
			var a := TAU * k / 16.0
			var b := TAU * (k + 1) / 16.0
			var ra := r * (1.0 if k % 2 else 0.93)
			var rb := r * (0.93 if k % 2 else 1.0)
			var u := Vector3(cos(a), 0, sin(a))
			var v := Vector3(cos(b), 0, sin(b))
			var col := STRAW.lightened(0.08 * layer).darkened(0.12 * float((k * 7) % 3) / 2.0)
			var n := ((u + v) * 0.5 + Vector3.UP * 2.1).normalized()
			_quad("_", u * ra + Vector3.UP * (y0 - (0.1 if k % 2 else 0.0)), v * rb + Vector3.UP * (y0 - (0.0 if k % 2 else 0.1)), v * 0.12 + Vector3.UP * y1, u * 0.12 + Vector3.UP * y1, n, col)
	for k in 6: # chỏm túm rơm
		var a := TAU * k / 6.0
		var b := TAU * (k + 1) / 6.0
		_quad("_", Vector3(cos(a) * 0.13, 3.08, sin(a) * 0.13), Vector3(cos(b) * 0.13, 3.08, sin(b) * 0.13), Vector3(cos(b) * 0.2, 3.42, sin(b) * 0.2), Vector3(cos(a) * 0.2, 3.42, sin(a) * 0.2), Vector3(cos(a + 0.5), 0.2, sin(a + 0.5)), STRAW.lightened(0.15))


## Dù vải tám cánh có diềm; màu theo từng chiếc.
func _canvas_umbrella() -> void:
	_bar("_", Vector3(-0.03, 0, 0), Vector3(0.03, 0, 0), 0.06, 2.55, Color("c9c4b8"))
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var u := Vector3(cos(a) * 1.45, 2.12, sin(a) * 1.45)
		var v := Vector3(cos(b) * 1.45, 2.12, sin(b) * 1.45)
		var m := (u + v) * 0.5
		_tri("_", u, v, Vector3(0, 2.62, 0), Vector3(m.x, 3.6, m.z).normalized(), Color.WHITE.darkened(0.06 * (k % 2)))
		_quad("_", u, v, v - Vector3.UP * 0.2, u - Vector3.UP * 0.2, Vector3(m.x, 0, m.z).normalized(), Color.WHITE.darkened(0.12))


func _place(p: Vector2, sea: Vector2, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(sea.x, sea.y)), _v(p, y))


func _person(suit: Color) -> void:
	var tan := Color("c08d68")
	for s: float in [-1.0, 1.0]:
		_limb(Vector3(0.09 * s, 0.0, 0.06 * s), Vector3(0.095 * s, 0.46, 0.04 * s), 0.045, 0.06, tan)
		_limb(Vector3(0.095 * s, 0.46, 0.04 * s), Vector3(0.08 * s, 0.86, 0.0), 0.062, 0.088, tan if s > 0 else tan)
		_limb(Vector3(0.2 * s, 1.36, 0.0), Vector3(0.27 * s, 1.08, 0.03), 0.045, 0.036, tan)
		_limb(Vector3(0.27 * s, 1.08, 0.03), Vector3(0.25 * s, 0.84, 0.12), 0.036, 0.028, tan)
	_limb(Vector3(0, 0.78, 0), Vector3(0, 1.0, 0), 0.155, 0.14, suit)
	_limb(Vector3(0, 1.0, 0), Vector3(0, 1.36, 0), 0.138, 0.175, suit if suit.r > 0.5 else tan)
	_limb(Vector3(0, 1.36, 0), Vector3(0, 1.5, 0), 0.165, 0.05, tan)
	_limb(Vector3(0, 1.48, 0), Vector3(0, 1.62, 0), 0.05, 0.095, tan)
	_limb(Vector3(0, 1.62, 0), Vector3(0, 1.76, -0.01), 0.1, 0.05, Color("201b18"))


## Khúc ống sáu cạnh thon giữa hai điểm.
func _limb(a: Vector3, b: Vector3, ra: float, rb: float, col: Color) -> void:
	for k in 6:
		var u := Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0))
		var v := Vector3(cos(TAU * (k + 1) / 6.0), 0, sin(TAU * (k + 1) / 6.0))
		_quad("_", a + u * ra, a + v * ra, b + v * rb, b + u * rb, (u + v).normalized(), col)
	_quad("_", b + Vector3(-rb, 0, -rb) * 0.7, b + Vector3(rb, 0, -rb) * 0.7, b + Vector3(rb, 0, rb) * 0.7, b + Vector3(-rb, 0, rb) * 0.7, Vector3.UP, col)


## Khối tròn xoay mượt quanh đoạn a-b (tay, chân, thân, đầu): `prof` = [[phần dọc trục 0..1, bán kính], …]; `flat` ép dẹt theo trục z.
func _lathe(a: Vector3, b: Vector3, prof: Array, col: Color, flat := 1.0, sides := 9) -> void:
	var st: SurfaceTool = _st["_"]
	var axis := b - a
	var len := axis.length()
	var up := axis / maxf(len, 0.001)
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(up)
	for i in prof.size() - 1:
		var t0: float = prof[i][0]
		var t1: float = prof[i + 1][0]
		var r0: float = prof[i][1]
		var r1: float = prof[i + 1][1]
		for k in sides:
			var q := []
			for e: Array in [[k, t0, r0, i], [k + 1, t0, r0, i], [k + 1, t1, r1, i + 1], [k, t0, r0, i], [k + 1, t1, r1, i + 1], [k, t1, r1, i + 1]]:
				var g := TAU * int(e[0]) / sides
				var d := x * cos(g) + z * sin(g) * flat
				var j := int(e[3])
				var p0: Array = prof[maxi(j - 1, 0)]
				var p1: Array = prof[mini(j + 1, prof.size() - 1)]
				var slope := (float(p1[1]) - float(p0[1])) / maxf((float(p1[0]) - float(p0[0])) * len, 0.001)
				q.append([a + axis * float(e[1]) + d * float(e[2]), (x * cos(g) + z * sin(g) / flat - up * slope).normalized()])
			for v: Array in ([q[0], q[1], q[2], q[3], q[4], q[5]] if (Vector3(q[1][0]) - Vector3(q[0][0])).cross(Vector3(q[2][0]) - Vector3(q[0][0])).dot(q[0][1]) < 0.0 or (Vector3(q[4][0]) - Vector3(q[3][0])).cross(Vector3(q[5][0]) - Vector3(q[3][0])).dot(q[3][1]) < 0.0 else [q[0], q[2], q[1], q[3], q[5], q[4]]):
				st.set_color(col)
				st.set_normal(v[1])
				st.set_uv(Vector2.ZERO)
				st.add_vertex(v[0])


## Bụi cây thấp: chín thẻ lá xòe quanh gốc.
static func _shrub_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var a := TAU * k / 9.0
		var u := Vector3(cos(a), 0, sin(a))
		var up := (Vector3.UP + u * 0.5).normalized()
		var side := u.cross(Vector3.UP)
		var c := u * 0.3 + Vector3.UP * (0.34 + 0.14 * (k % 3))
		for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_color(Color(0.72, 0.72, 0.72) if v.y < 0 else Color.WHITE)
			st.set_normal((u + Vector3.UP).normalized())
			st.set_uv(v * 0.5 + Vector2(0.5, 0.5))
			st.set_uv2(Vector2(1.0, float(k % 3)))
			st.add_vertex(c + side * v.x * 0.55 + up * v.y * 0.42)
	st.index()
	return st.commit()
