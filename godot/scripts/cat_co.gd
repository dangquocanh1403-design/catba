class_name CatCo
extends Node3D
## Bãi Cát Cò 1, 2, 3 và bãi nhỏ không tên (data/focus.json -> beaches, focus_layers.json -> catCo).
## DỮ LIỆU: polygon bãi (OSM; Cát Cò 2 vẽ từ ảnh Esri), cạnh giáp biển, vách đá OSM natural=cliff, đường bờ OSM.
## TRANG TRÍ (không phải dữ liệu, giống bản web): hình từng tảng đá, kè đá sau bãi, vị trí ô dù và ghế nằm
## (rải theo hàng cách mép nước 7–11 m và 13–17 m, hạt giống cố định). Kiểu ô dù theo ảnh/video từng bãi.

const ROCK_STEP_CLIFF := 4.5
const ROCK_STEP_COAST := 2.6

var terrain: IslandTerrain
var beaches: Array = []


func build(focus_beaches: Array, cat_co: Dictionary, mats: Dictionary) -> void:
	beaches = focus_beaches
	_build_seawalls(mats.seawall)
	_build_rocks(cat_co, mats.rock)
	if Beaches.load_data().is_empty():
		_build_umbrellas(mats) # bản dự phòng khi thiếu data/cat_co_beach.json


# ---------- hình học phẳng (tọa độ game x, z Bắc) ----------

static func _in_ring(p: Vector2, ring: Array) -> bool:
	var inside := false
	var j := ring.size() - 1
	for i in ring.size():
		var a := Vector2(ring[i][0], ring[i][1])
		var b := Vector2(ring[j][0], ring[j][1])
		if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		j = i
	return inside


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func _dist_to_sea(beach: Dictionary, p: Vector2) -> float:
	var ring: Array = beach.polygon
	var best := INF
	for i in ring.size():
		if beach.seaward[i]:
			var a := Vector2(ring[i][0], ring[i][1])
			var b := Vector2(ring[(i + 1) % ring.size()][0], ring[(i + 1) % ring.size()][1])
			best = minf(best, _seg_dist(p, a, b))
	return best


func _near_beach(p: Vector2, margin: float) -> bool:
	for b in beaches:
		var ring: Array = b.polygon
		if _in_ring(p, ring):
			return true
		for i in ring.size():
			var a := Vector2(ring[i][0], ring[i][1])
			var c := Vector2(ring[(i + 1) % ring.size()][0], ring[(i + 1) % ring.size()][1])
			if _seg_dist(p, a, c) < margin:
				return true
	return false


func _ground(p: Vector2) -> float:
	return terrain.height_at(p.x, -p.y)


# ---------- kè đá sau bãi ----------
## Ở mỗi cạnh giáp đất, nếu mặt đất phía sau cao hơn mặt cát > 0,6 m thì dựng mái kè nghiêng
## (đá xám) hoặc vách đá vôi (khi chênh > 4 m), phủ đúng lên dốc của mặt đất 5 m.
func _build_seawalls(mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for b in beaches:
		if not terrain.fine.is_empty():
			continue # sau các bãi đã có kè của lối đi (cat_co_walk.gd, beaches.gd) và vách đá trên lưới 1,25 m
		var ring: Array = b.polygon
		var area := 0.0
		for i in ring.size():
			var p: Array = ring[i]
			var q: Array = ring[(i + 1) % ring.size()]
			area += p[0] * q[1] - q[0] * p[1]
		for i in ring.size():
			if b.seaward[i]:
				continue
			var a := Vector2(ring[i][0], ring[i][1])
			var c := Vector2(ring[(i + 1) % ring.size()][0], ring[(i + 1) % ring.size()][1])
			var length := a.distance_to(c)
			if length < 0.5:
				continue
			var d := (c - a) / length
			var out := Vector2(d.y, -d.x) if area > 0.0 else Vector2(-d.y, d.x) # pháp tuyến ra ngoài bãi
			var pieces := maxi(1, ceili(length / 1.5))
			var prev_bottom := Vector3.ZERO
			var prev_top := Vector3.ZERO
			var prev_ok := false
			for k in pieces + 1:
				var p := a + (c - a) * float(k) / pieces
				var sand_h := _ground(p - out * 0.3)
				var back := _ground(p + out * 6.0)
				var rise := back - sand_h
				var ok := rise > 0.6
				var run := clampf(rise * 0.75, 1.0, 6.0)
				var bottom := Vector3(p.x, sand_h - 0.15, -p.y)
				var top_p := p + out * run
				var top := Vector3(top_p.x, maxf(_ground(top_p), sand_h) + 0.12, -top_p.y)
				if k > 0 and ok and prev_ok:
					var col := Color("a3a39a") if rise > 4.0 else Color("c9c2b2")
					for v in [prev_bottom, bottom, top, prev_bottom, top, prev_top]:
						st.set_color(col)
						st.set_uv(Vector2(v.x + v.z, v.y))
						st.add_vertex(v)
					count += 1
				prev_bottom = bottom
				prev_top = top
				prev_ok = ok
	if count == 0:
		return
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Seawalls"
	st.index()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


# ---------- đá dọc vách đá và bờ đá OSM ----------
## Tảng đá vôi: khối cầu bị gọt bởi nhiều mặt phẳng ngẫu nhiên nên có mặt vỡ phẳng và cạnh sắc; chân sẫm vì sóng.
static func _rock_mesh(seed_value: int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 12
	sphere.rings = 7
	sphere.radius = 1.0
	sphere.height = 2.0
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var planes: Array[Plane] = []
	for i in 13:
		var y := rng.randf_range(-0.5, 1.0)
		var a := rng.randf() * TAU
		planes.append(Plane(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)), rng.randf_range(0.52, 0.86)))
	for i in verts.size():
		var v := verts[i]
		for p in planes:
			var over := p.distance_to(v)
			if over > 0.0:
				v -= p.normal * over
		verts[i] = v * Vector3(1.15, 0.8, 0.95)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for n in range(0, idx.size(), 3):
		var tri := [verts[idx[n]], verts[idx[n + 1]], verts[idx[n + 2]]]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]).length() < 0.0005:
			continue
		for v: Vector3 in tri:
			var k := lerpf(0.5, 1.0, smoothstep(-0.25, 0.45, v.y))
			st.set_color(Color(k, k, k))
			st.add_vertex(v)
	st.generate_normals()
	st.index()
	return st.commit()


func _build_rocks(cat_co: Dictionary, mat: Material) -> void:
	var shapes := [_rock_mesh(11), _rock_mesh(23), _rock_mesh(37)]
	var lists := [[], [], []]
	var n := 0
	for pass_i in 2:
		var lines: Array = cat_co.get("cliffs", []) if pass_i == 0 else cat_co.get("coastline", [])
		var coast := pass_i == 1
		var step := ROCK_STEP_COAST if coast else ROCK_STEP_CLIFF
		for line in lines:
			var rng := RandomNumberGenerator.new()
			rng.seed = int(str(line.osm).split("/")[1]) % 2147483647
			var carry := 0.0
			var pts: Array = line.points
			for i in range(1, pts.size()):
				var a := Vector2(pts[i - 1][0], pts[i - 1][1])
				var b := Vector2(pts[i][0], pts[i][1])
				var length := a.distance_to(b)
				var t := carry
				while t < length:
					var p := a.lerp(b, t / length) + Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * (4.5 if coast else 2.0)
					t += step * rng.randf_range(0.5, 1.7)
					if _near_beach(p, 5.0 if coast else 3.0) or terrain.fine_mask(p.x, -p.y, 2) > 0:
						continue
					# Đá to nhỏ lẫn lộn, tảng lớn hiếm; vách đá đã có trên lưới đất nên ở đó chỉ rải ít tảng.
					var r := rng.randf()
					var size := 0.5 + 2.2 * r * r * r + 0.5 * rng.randf()
					if not coast and (rng.randf() < 0.6 or terrain.is_near_path(p.x, -p.y)):
						continue
					var g := maxf(_ground(p), -0.6) if coast else _ground(p)
					var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size * (0.8 + rng.randf() * 0.5), size * (0.6 + rng.randf() * 0.6), size * (0.8 + rng.randf() * 0.5)))
					lists[n % 3].append([Transform3D(basis, Vector3(p.x, g - size * 0.12, -p.y)), 0.8 + rng.randf() * 0.3])
					n += 1
				carry = t - length
	for k in 3:
		_multimesh("Rocks_%d" % k, shapes[k], mat, lists[k], 900.0, false)


## Chia theo ô 160 m để bỏ khối ngoài tầm nhìn.
func _multimesh(node_name: String, mesh: Mesh, mat: Material, items: Array, range_end: float, shadow := true) -> void:
	var cells := {}
	for it in items:
		var o: Vector3 = it[0].origin
		var key := Vector2i(floori(o.x / 160.0), floori(o.z / 160.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(it)
	for key in cells:
		_cell("%s_%d_%d" % [node_name, key.x, key.y], mesh, mat, cells[key], range_end, shadow)


func _cell(node_name: String, mesh: Mesh, mat: Material, items: Array, range_end: float, shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		var c: Variant = items[i][1]
		mm.set_instance_color(i, c if c is Color else Color(c, c, c))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_end = range_end
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ---------- ô dù và ghế nằm ----------
func _build_umbrellas(mats: Dictionary) -> void:
	var poles := []
	var thatch := []
	var canvas := []
	var loungers := []
	for b in beaches:
		if b.umbrella == null:
			continue
		var ring: Array = b.polygon
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in ring:
			lo = lo.min(Vector2(p[0], p[1]))
			hi = hi.max(Vector2(p[0], p[1]))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(b.id))
		var x := lo.x + 2.0
		while x < hi.x:
			var z := lo.y + 2.0
			while z < hi.y:
				var p := Vector2(x + (rng.randf() - 0.5) * 1.6, z + (rng.randf() - 0.5) * 1.6)
				z += 5.5
				if not _in_ring(p, ring):
					continue
				var d := _dist_to_sea(b, p)
				if b.id == "cat-co-1": # hàng dù vàng và ghế dài ở nửa trên bãi, dưới chân Flamingo (hai video)
					if d < 15.0 or p.x < 566.0 or terrain.fine_mask(p.x, -p.y, 1) < 200:
						continue
				elif not ((d > 7.0 and d < 11.0) or (d > 13.0 and d < 17.0)) or rng.randf() < 0.3:
					continue
				var gx := _dist_to_sea(b, p + Vector2(0.5, 0)) - _dist_to_sea(b, p - Vector2(0.5, 0))
				var gz := _dist_to_sea(b, p + Vector2(0, 0.5)) - _dist_to_sea(b, p - Vector2(0, 0.5))
				var sea_dir := -Vector2(gx, gz).normalized() # hướng ra biển (game)
				var yaw := atan2(sea_dir.x, sea_dir.y) # quay quanh trục Y Godot: +Z cục bộ nhìn ra biển
				var y := _ground(p)
				var tr := Transform3D(Basis(Vector3.UP, yaw + PI), Vector3(p.x, y, -p.y))
				poles.append([tr, Color("8a6d4c")])
				var tint := rng.randf()
				if b.id == "cat-co-1":
					canvas.append([tr, Color("efc02c") if tint < 0.85 else Color("f3f1ea")])
				elif b.umbrella == "thatch":
					thatch.append([tr, Color("b8925a") * (0.85 + tint * 0.25)])
				elif b.umbrella == "yellow":
					canvas.append([tr, Color("f2c230") if tint < 0.7 else Color("f3f1ea")])
				else:
					canvas.append([tr, Color("2f7fc1") if tint < 0.5 else Color("f3f1ea")])
				for side in [-0.55, 0.55]:
					loungers.append([tr * Transform3D(Basis(), Vector3(side, 0, -1.6)), Color("f4f1ea")])
			x += 5.5
	var pole := CylinderMesh.new()
	pole.top_radius = 0.05
	pole.bottom_radius = 0.06
	pole.height = 2.4
	pole.radial_segments = 6
	pole.rings = 0
	_multimesh("UmbrellaPoles", _offset(pole, Vector3(0, 1.2, 0)), mats.plain, poles, 900.0)
	var thatch_top := CylinderMesh.new()
	thatch_top.top_radius = 0.02
	thatch_top.bottom_radius = 1.5
	thatch_top.height = 0.75
	thatch_top.radial_segments = 12
	thatch_top.rings = 0
	_multimesh("ThatchTops", _offset(thatch_top, Vector3(0, 2.55, 0)), mats.plain, thatch, 900.0)
	var canvas_top := CylinderMesh.new()
	canvas_top.top_radius = 0.02
	canvas_top.bottom_radius = 1.35
	canvas_top.height = 0.45
	canvas_top.radial_segments = 10
	canvas_top.rings = 0
	_multimesh("CanvasTops", _offset(canvas_top, Vector3(0, 2.4, 0)), mats.plain, canvas, 900.0)
	var lounger := BoxMesh.new()
	lounger.size = Vector3(0.7, 0.14, 1.9)
	var back := BoxMesh.new()
	back.size = Vector3(0.7, 0.08, 0.7)
	var st := SurfaceTool.new()
	st.append_from(lounger, 0, Transform3D(Basis(), Vector3(0, 0.32, 0)))
	st.append_from(back, 0, Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, 0.55, 0.85)))
	st.index()
	_multimesh("Loungers", st.commit(), mats.plain, loungers, 600.0)


func _offset(mesh: Mesh, offset: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(mesh, 0, Transform3D(Basis(), offset))
	st.index()
	return st.commit()
