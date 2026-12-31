class_name Palms
extends Node3D
## Cây dừa/cọ trang trí (HỌA TIẾT, không phải dữ liệu kiểm kê cây): dọc mép trong các bãi tắm Cát Cò và hai bên
## đường trục trong khu chi tiết, tạo không khí phố biển nhiệt đới. Không trồng lên nhà, mặt đường hay biển.

const ROAD_SPACING := 24.0 # m giữa hai cây cùng một bên đường
const XANH_CENTRE := Vector2(215.0, 365.0) # tọa độ Godot (x, z) tâm quảng trường
const BEACH_SPACING := 10.0 # m dọc mép trong bãi tắm

var terrain: IslandTerrain
var count := 0
var _houses := {} # ô 3 m (Vector2i, tọa độ Godot) có nhà


var road_dist: Callable


func build(layers: Dictionary, beaches: Array, trunk_mat: Material, frond_mat: Material) -> void:
	_index_houses(layers.buildings)
	var spots: Array[Transform3D] = []
	# Hai bên đường trục (primary/secondary/tertiary), so le hai bên.
	for r in layers.roads:
		if r.kind != "main" or r.id == "ben-beo/pho": # Phố Cái Bèo có hàng cây riêng (scripts/ben_beo.gd)
			continue
		var pts: Array = r.points
		var offset := float(r.width) * 0.5 + 2.2
		var along := 0.0
		var next := ROAD_SPACING * 0.5
		var side := 1.0
		for i in range(1, pts.size()):
			var a := Vector2(pts[i - 1][0], -float(pts[i - 1][1]))
			var b := Vector2(pts[i][0], -float(pts[i][1]))
			var len := a.distance_to(b)
			if len < 0.1:
				continue
			var dir := (b - a) / len
			var nrm := Vector2(-dir.y, dir.x)
			while next <= along + len:
				var c := a + dir * (next - along) + nrm * offset * side
				# Quanh quảng trường Xanh: vỉa hè trồng cây tán lá (xanh_features street_trees) thay cho dừa, như video.
				if c.distance_to(XANH_CENTRE) > 450.0:
					_try(spots, c, hash(r.id) + int(next))
				side = -side
				next += ROAD_SPACING * 0.5
			along += len
	# Mép trong (phía đất liền) của bãi tắm.
	for p in Beaches.palm_spots():
		_try(spots, p, int(p.x * 71.0 + p.y * 13.0))
	for beach in beaches:
		if beach.id != "cat-co-1" and not Beaches.load_data().is_empty():
			continue # Cát Cò 2, 3: vị trí theo ảnh Esri (Beaches.palm_spots)
		var poly: Array = beach.polygon
		var sea: Array = beach.seaward
		for i in poly.size() - 1:
			if i < sea.size() and sea[i]:
				continue
			var a := Vector2(poly[i][0], -float(poly[i][1]))
			var b := Vector2(poly[i + 1][0], -float(poly[i + 1][1]))
			# Cát Cò 1: hai hàng dừa dày ngay sau bãi (video), các bãi khác một hàng thưa.
			var rows := [0.0, 4.5] if beach.id == "cat-co-1" else [0.0]
			var n := int(floor(a.distance_to(b) / (6.0 if beach.id == "cat-co-1" else BEACH_SPACING)))
			for off in rows:
				for k in n:
					var out: Vector2 = (b - a).normalized().orthogonal() * float(off)
					if off > 0.0 and CatCo._in_ring(Vector2(a.lerp(b, 0.5).x + out.x, -(a.lerp(b, 0.5).y + out.y)), poly):
						out = -out
					var c: Vector2 = a.lerp(b, (k + 0.5 + 0.45 * signf(float(off))) / maxf(n, 1)) + out
					if terrain.fine_mask(c.x, c.y, 2) > 0 and terrain.fine_mask(c.x, c.y, 1) == 0:
						continue # đang ở trên lối đi, kè, sân
					_try(spots, c, hash(str(beach.id)) + i * 31 + k + int(off * 100.0))
	# Cây dò từ ảnh vệ tinh Esri ở Xanh Island (tools/detect-trees.py): vị trí ESTIMATED, loài UNKNOWN.
	if FileAccess.file_exists("res://data/imagery_trees.json"):
		var it: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/imagery_trees.json"))
		for t in it.trees:
			if XanhAxis.covers(Vector2(float(t[0]), -float(t[1]))):
				continue # trục trung tâm: cây vẽ theo ảnh ở dưới
			_try(spots, Vector2(float(t[0]), -float(t[1])), int(t[0] * 131.0 + t[1] * 7.0))
	# Trục trung tâm và công viên dừa ven biển Xanh Island (tools/xanh_axis.py): cây cao hơn, thân nghiêng.
	for p in XanhAxis.load_data().get("palms", []):
		var n := spots.size()
		_try(spots, Vector2(float(p[0]), -float(p[1])), int(p[0] * 53.0 + p[1] * 19.0))
		if spots.size() > n:
			spots[n].basis = spots[n].basis.scaled(Vector3.ONE * 1.14)
	# Hàng dừa ven kênh/hồ ngay sau mặt kè (như video thực tế khu Xanh; TRANG TRÍ, cách 12 m).
	for lake in terrain.lakes:
		var ring: PackedVector2Array = lake.ring
		var area := 0.0
		for i in ring.size():
			area += ring[i].cross(ring[(i + 1) % ring.size()])
		var along := 0.0
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var len := a.distance_to(b)
			if len < 0.1:
				continue
			var d := (b - a) / len
			var n := Vector2(d.y, -d.x) * (1.0 if area > 0.0 else -1.0) # ra ngoài hồ
			var t := fmod(12.0 - fmod(along, 12.0), 12.0)
			while t < len:
				var q := a + d * t + n * (IslandTerrain.QUAY + 1.6)
				if terrain.is_land_at(q.x, -q.y) and not XanhAxis.covers(Vector2(q.x, -q.y)):
					_try(spots, Vector2(q.x, -q.y), int(q.x * 17.0 + q.y * 3.0))
				t += 12.0
			along += len
	for q in Landmarks.load_data().get("small_palms", []): # dừa, cau cảnh sân trường THCS (ảnh)
		var g := Vector2(float(q[0]), -float(q[1]))
		spots.append(Transform3D(Basis(Vector3.UP, float(q[3])).scaled(Vector3.ONE * float(q[2])), Vector3(g.x, terrain.surface_at(g.x, g.y) + 0.1, g.y)))
	_royal(trunk_mat, frond_mat)
	Solids.trunks(spots, 0.22, 8.0)
	count = spots.size()
	if count == 0:
		return
	# Khối 75 m, hai mức chi tiết: ngoài khung nhìn thì không vẽ, ở xa dùng bản ít tàu lá (bản xa chỉ đổ bóng ở mức Cao).
	var meshes := [_palm_mesh(trunk_mat, frond_mat, true), _palm_mesh(trunk_mat, frond_mat, false)]
	var chunks := {}
	for t in spots:
		var key := Vector2i(floori(t.origin.x / 75.0), floori(t.origin.z / 75.0))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(t)
	for key in chunks:
		var list: Array = chunks[key]
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[lod]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Palms_%d_%d_lod%d" % [key.x, key.y, lod]
			mmi.multimesh = mm
			mmi.visibility_range_begin = 0.0 if lod == 0 else (105.0 if Quality.strong else 75.0)
			mmi.visibility_range_end = (105.0 if Quality.strong else 75.0) if lod == 0 else (1400.0 if Quality.strong else 950.0)
			if lod == 1:
				mmi.add_to_group("far_shadow")
			add_child(mmi)
			if lod == 0:
				Quality.lean_shadow(mmi, meshes[1])


func _index_houses(buildings: Array) -> void:
	for b in buildings:
		for poly in b.polygons:
			var ring: Array = poly[0]
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for p in ring:
				var v := Vector2(p[0], -float(p[1]))
				lo = lo.min(v)
				hi = hi.max(v)
			var pts := PackedVector2Array()
			for p in ring:
				pts.append(Vector2(p[0], -float(p[1])))
			var grown := Geometry2D.offset_polygon(pts, 2.6) # theo đúng hình nhà (nhà xoay chéo không chiếm cả khung bao)
			for x in range(floori(lo.x / 3.0) - 1, floori(hi.x / 3.0) + 2):
				for z in range(floori(lo.y / 3.0) - 1, floori(hi.y / 3.0) + 2):
					for g in grown:
						if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, z + 0.5) * 3.0, g):
							_houses[Vector2i(x, z)] = true


func _try(spots: Array[Transform3D], c: Vector2, seed: int) -> void:
	if _houses.has(Vector2i(floori(c.x / 3.0), floori(c.y / 3.0))):
		return
	if XanhFeatures.in_road_gap(c.x, c.y) or XanhFeatures.keep_clear(c.x, c.y):
		return
	if road_dist.is_valid() and float(road_dist.call(c)) < 0.5:
		return
	var h := terrain.height_at(c.x, c.y)
	if h < -0.1 or terrain.lake_level_at(c.x, c.y) > -INF:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var s := rng.randf_range(0.85, 1.2)
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
	spots.append(Transform3D(basis, Vector3(c.x, h - 0.2, c.y)))


## Ba cây cau vua cạnh cổng Tiểu học Nguyễn Văn Trỗi, đúng chỗ thấy trên ảnh nên không lọc theo khoảng cách đường.
func _royal(trunk_mat: Material, frond_mat: Material) -> void:
	var at: Array = Landmarks.load_data().get("palms", [])
	if at.is_empty():
		return
	var royal := []
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _palm_mesh(trunk_mat, frond_mat, true, true)
	mm.instance_count = at.size()
	for i in at.size():
		var x := float(at[i][0])
		var z := -float(at[i][1])
		royal.append(Transform3D(Basis(Vector3.UP, x * 1.3).scaled(Vector3.ONE * (1.0 - 0.06 * (i % 3))), Vector3(x, terrain.surface_at(x, z) - 0.15, z)))
		mm.set_instance_transform(i, royal[i])
	Solids.trunks(royal, 0.25, 7.6)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "RoyalPalms"
	mmi.multimesh = mm
	mmi.visibility_range_end = 700.0
	add_child(mmi)


## Thân cong nhẹ 8 m, 19 tàu lá nhiều tầng. royal: cau vua, thân thẳng phình nhẹ giữa, tán gọn 14 tàu.
func _palm_mesh(trunk_mat: Material, frond_mat: Material, detailed: bool, royal := false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var SEG := 7 if detailed else 3
	var SIDES := 8 if detailed else 4
	var top := Vector3.ZERO
	var rings := []
	for k in SEG + 1:
		var t := float(k) / SEG
		var center := Vector3(t * t * 0.9, t * 8.0, 0.0)
		var r := lerpf(0.24, 0.15, t)
		if royal:
			center = Vector3(0.0, t * 7.6, 0.0)
			r = 0.21 + 0.06 * sin(PI * t) - 0.08 * t
		var ring := []
		for j in SIDES:
			var ang := TAU * j / SIDES
			ring.append(center + Vector3(cos(ang) * r, 0.0, sin(ang) * r))
		rings.append(ring)
		top = center
	for k in SEG:
		for j in SIDES:
			var a: Vector3 = rings[k][j]
			var b: Vector3 = rings[k][(j + 1) % SIDES]
			var c: Vector3 = rings[k + 1][(j + 1) % SIDES]
			var d: Vector3 = rings[k + 1][j]
			for v in [a, c, b, a, d, c]:
				st.set_uv(Vector2(float(j + (1 if v == b or v == c else 0)) / SIDES, v.y * 0.5))
				st.add_vertex(v)
	st.generate_normals()
	st.index()
	mesh = st.commit(mesh)
	mesh.surface_set_material(0, trunk_mat)
	# Tàu lá: dải cong rủ gập chữ V quanh sống lá; ảnh tàu lá do shader dán.
	var fr := SurfaceTool.new()
	fr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var FRONDS := 14 if royal else (19 if detailed else 11)
	var STEPS := 6 if detailed else 3
	for f in FRONDS:
		var ang := TAU * f * 0.382 + 0.2
		var tier := float(f) / FRONDS # 0 = tàu già rủ thấp, 1 = tàu non dựng
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var length := lerpf(3.7, 3.0, tier)
		var rise := lerpf(0.5, 2.6, tier)
		var drop := lerpf(3.3, 2.5, tier)
		var pm := top
		var pl := top
		var pr := top
		for s in range(1, STEPS + 1):
			var t := float(s) / STEPS
			var t0 := float(s - 1) / STEPS
			var m := top + out * (t * length * (1.0 - 0.12 * t)) + Vector3.UP * (rise * t - drop * t * t)
			var w := 0.95 # ảnh tàu lá đã thon sẵn ở gốc và ngọn
			var l := m + side * w - Vector3.UP * w * 0.42
			var r := m - side * w - Vector3.UP * w * 0.42
			for v in [[pm, 0.0, t0], [pl, 1.0, t0], [l, 1.0, t], [pm, 0.0, t0], [l, 1.0, t], [m, 0.0, t], [pm, 0.0, t0], [r, -1.0, t], [pr, -1.0, t0], [pm, 0.0, t0], [m, 0.0, t], [r, -1.0, t]]:
				fr.set_uv(Vector2(v[1], v[2]))
				fr.add_vertex(v[0])
			pm = m
			pl = l
			pr = r
	fr.generate_normals()
	fr.index()
	mesh = fr.commit(mesh)
	mesh.surface_set_material(1, frond_mat)
	return mesh
