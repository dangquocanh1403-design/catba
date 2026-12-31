class_name Vegetation
extends Node3D
## Cây rừng: vị trí lấy từ data/vegetation.json. Đây là tán cây MINH HỌA sinh trên vùng rừng OSM và đồi DEM
## (provenance: "not a verified forest inventory"), không phải từng cây thật. Chia khối 250 m, 5 mức chi tiết (gần, vừa, xa, rất xa: thưa một nửa, tít xa: bốn cây gộp một).

const CHUNK := 250.0
## Tầm (m) của bản gần và bản vừa theo bậc: Thấp / Cân bằng / Cao trên card tích hợp / như trên đã rút một nấc / Cao trên card rời.
const NEAR_ENDS := [50.0, 65.0, 120.0, 100.0, 420.0]
const MID_ENDS := [170.0, 230.0, 450.0, 360.0, 1300.0]
## Mỗi điểm cây gốc sinh thêm EXTRA cây quanh nó (trong SPREAD m) để tán rừng dày hơn. Vẫn là minh họa.
const EXTRA := 3
const SPREAD := 28.0
const FAR_END := 9000.0

var terrain: IslandTerrain


## Rừng dày thêm quanh khu chi tiết (minh họa): lưới DENSE_STEP m có xê dịch, trong bán kính DENSE_RADIUS,
## chỉ trên đất cao/rừng OSM, tránh bãi cát, mặt nước, cỏ/công viên OSM, vách quá dốc và chỗ có nhà/đường.
const DENSE_RADIUS := 3200.0
const DENSE_STEP := 14.0
const CLOSE_RADIUS := 1000.0
const CLOSE_STEP := 8.0
## Sườn núi quanh thung lũng Hà Sen, nhìn thấy từ ba trường: ảnh người dùng gửi cho thấy rừng khép tán.
## [x, z Godot của tâm, bán kính, bước lưới (m)]; chỉ trồng từ độ cao HILL_FROM để chừa khu dân cư dưới thung lũng.
## Mục thứ hai: đồi quanh bãi Tùng Thu (ảnh 12/2026: rừng kín tới sát chân), số cuối = trồng từ độ cao này. Mục thứ ba, thứ tư: núi quanh và phía bắc bến Bèo.
const HILLS := [[-430.0, -650.0, 460.0, 8.5], [-860.0, -420.0, 430.0, 9.8, 2.4], [960.0, -330.0, 500.0, 9.6, 3.0], [1000.0, -1010.0, 330.0, 10.4, 1.6]]
const FORT_STEP := 5.2 # m
const HILL_FROM := 27.0 # m; từ 19 m trở lên chỉ trồng nếu là sườn dốc

var landcover_a: Image
var landcover_b: Image
var lc_rect := Vector4.ZERO # mép tây, mép bắc (game), rộng, cao (m)
var blocked := {} # ô 8 m (Vector2i, tọa độ Godot) có nhà hoặc đường
var dense_count := 0
var _level := -1
var _lods: Array = [[], [], [], [], []] # các MultiMeshInstance3D theo mức gần, vừa, xa, rất xa, tít xa
const HILL_BEGIN := [1000.0, 1300.0, 2200.0, 1800.0, 8000.0] # m: từ đây mỗi cây chỉ cao vài điểm ảnh, bốn cây gộp thành một tán to
const THIN_BEGIN := [420.0, 480.0, 1100.0, 800.0, 3000.0] # m: từ đây chỉ vẽ nửa số cây, mỗi cây to hơn một chút


## Bậc cây (Quality._reach): tầm của từng mức chi tiết; bóng cây chỉ từ bản gần và vừa, mức Thấp tắt bóng cây.
func set_quality(level: int) -> void:
	if level == _level: # đổi tầm của hàng nghìn cụm cây làm game khựng 0,2 - 0,3 giây: chỉ làm khi bậc thật sự đổi
		return
	_level = level
	var ends := [NEAR_ENDS[level], MID_ENDS[level], THIN_BEGIN[level], HILL_BEGIN[level], [3000.0, 4500.0, 6000.0, 5000.0, FAR_END][level]]
	for lod in 5:
		for m: MultiMeshInstance3D in _lods[lod]:
			m.visibility_range_begin = 0.0 if lod == 0 else ends[lod - 1]
			m.visibility_range_end = ends[lod]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lod >= 2 or (level < 4 and lod == 0) or level == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Đánh dấu ô bị chiếm bởi nhà (polygon) và đường (dải theo bề rộng).
func block_layers(buildings: Array, roads: Array) -> void:
	for b in buildings:
		for poly in b.polygons:
			var ring: Array = poly[0]
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for p in ring:
				lo = lo.min(Vector2(p[0], -float(p[1])))
				hi = hi.max(Vector2(p[0], -float(p[1])))
			for x in range(floori(lo.x / 8.0) - 1, floori(hi.x / 8.0) + 2):
				for z in range(floori(lo.y / 8.0) - 1, floori(hi.y / 8.0) + 2):
					blocked[Vector2i(x, z)] = true
	for r in roads:
		var pts: Array = r.points
		var pad := int(ceil((float(r.width) * 0.5 + 3.0) / 8.0))
		for i in range(1, pts.size()):
			var a := Vector2(pts[i - 1][0], -float(pts[i - 1][1]))
			var b := Vector2(pts[i][0], -float(pts[i][1]))
			var n := int(ceil(a.distance_to(b) / 4.0))
			for k in n + 1:
				var p := a.lerp(b, float(k) / maxi(n, 1))
				var c := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
				for dx in range(-pad, pad + 1):
					for dz in range(-pad, pad + 1):
						blocked[c + Vector2i(dx, dz)] = true


func _lc(img: Image, x: float, z: float) -> Color:
	if img == null:
		return Color(0, 0, 0, 0)
	var u := (x - lc_rect.x) / lc_rect.z
	var v := (lc_rect.y + z) / lc_rect.w # z Godot = -Bắc
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return Color(0, 0, 0, 0)
	return img.get_pixel(int(u * img.get_width()), int(v * img.get_height()))


func _forest_ok(x: float, z: float, h: float) -> bool:
	if blocked.has(Vector2i(floori(x / 8.0), floori(z / 8.0))) or terrain.is_sand(x, z) or terrain.outpost_at(x, z) != null or (terrain.estate != null and terrain.estate.kind(x, z) > 0) or (terrain.bay != null and terrain.bay.owns(x, z)) or Geometry2D.is_point_in_polygon(Vector2(x, z), terrain.tung_bare):
		return false
	if terrain.fine_mask(x, z, 0) > 90 or terrain.fine_mask(x, z, 2) > 0: # vách đá, lối đi ven biển, sân
		return false
	if h > 1.4 and Geometry2D.is_point_in_polygon(Vector2(x, z), terrain.tung_ridge): # mũi đất phía tây bãi Tùng Thu: ảnh lớp phủ ghi sai là mặt nước, Esri là rừng kín
		return true
	var a := _lc(landcover_a, x, z)
	var b := _lc(landcover_b, x, z)
	if a.b > 0.5 or b.r > 0.5 or b.g > 0.5 or a.r > 0.5: # bãi biển, mặt nước, cỏ/công viên, đá trơ
		return false
	var slope := absf(terrain.height_at(x + 4.0, z) - terrain.height_at(x - 4.0, z)) / 8.0 + absf(terrain.height_at(x, z + 4.0) - terrain.height_at(x, z - 4.0)) / 8.0
	if slope > (3.4 if terrain.in_fine_box(x, z) else 2.6 if terrain.tung_box.has_point(Vector2(x, z)) or terrain.beo_box.has_point(Vector2(x, z)) else 1.6): # quanh Cát Cò cây bụi bám cả sườn dựng (video), vách đá đã có mặt nạ riêng
		return false
	return a.g > 0.5 or a.a > 0.5 or h > 6.0


func build(data: Dictionary, trunk_mat: Material, leaf_mat: Material, dense_center := Vector3.INF, extra := PackedFloat32Array()) -> void:
	var meshes := []
	for form in 2:
		for lod in 3:
			meshes.append(_tree_mesh(lod, trunk_mat, leaf_mat, form))
	var thin_mesh := _tree_mesh(3, trunk_mat, leaf_mat)
	var hill_mesh := _tree_mesh(4, trunk_mat, leaf_mat)
	var chunks := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220 # cố định để lần chạy nào cũng giống nhau
	for t in data.trees:
		for n in EXTRA + 1:
			var x: float = t[0]
			var z: float = -float(t[1])
			if n > 0:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * SPREAD
				x += cos(a) * r
				z += sin(a) * r
			if terrain.bay != null and terrain.bay.owns(x, z): # rừng trên vịnh Lan Hạ do lan_ha_ground.gd trồng; bốc nốt số ngẫu nhiên để rừng nơi khác không đổi
				if terrain.raw_height_at(x, z) >= (0.3 if n == 0 else 3.0):
					rng.randf()
					rng.randf()
				continue
			var coast := terrain.coast_cell_at(x, z) >= 0 # dọc đường ven biển: xét chỗ trồng theo mặt đất đã san, sau khi bốc số ngẫu nhiên để rừng nơi khác không đổi
			var h := terrain.raw_height_at(x, z) if coast else terrain.height_at(x, z)
			if h < (0.3 if n == 0 else 3.0) or (not coast and (terrain.fine_mask(x, z, 0) > 90 or terrain.fine_mask(x, z, 2) > 0)):
				continue
			var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
			if not chunks.has(key):
				chunks[key] = []
			var s: float = t[2] * (1.0 if int(t[4]) == 0 else 0.85) * rng.randf_range(0.75, 1.15)
			var basis := Basis(Vector3.UP, t[3] + n * 1.7).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s))
			if coast:
				h = terrain.height_at(x, z)
				if h < 2.0 or terrain.fine_mask(x, z, 0) > 90 or terrain.fine_mask(x, z, 2) > 0:
					continue
			chunks[key].append(Transform3D(basis, Vector3(x, h - 0.3, z)))
	# Rừng khép tán hai bên đường ven biển (tools/coast_road.py): [x, z bắc, cỡ].
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 356
	for i in range(0, extra.size() - 2, 3):
		var x := extra[i]
		var z := -extra[i + 1]
		if terrain.estate != null and terrain.estate.kind(x, z) > 0: # khu đô thị Cái Giá có cây riêng
			continue
		var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		var s := extra[i + 2]
		chunks[key].append(Transform3D(Basis(Vector3.UP, rng2.randf() * TAU).scaled(Vector3(s, s * rng2.randf_range(0.85, 1.25), s)), Vector3(x, terrain.height_at(x, z) - 0.3, z)))
	if dense_center != Vector3.INF:
		# Rừng gần trung tâm (CLOSE_RADIUS) dày gần khép tán như ảnh thật; xa hơn thưa dần để nhẹ máy.
		var cells: Array[Vector3] = []
		for pass_i in 2:
			var step := CLOSE_STEP if pass_i == 0 else DENSE_STEP
			var steps := int((CLOSE_RADIUS if pass_i == 0 else DENSE_RADIUS) / step)
			for gi in range(-steps, steps + 1):
				for gj in range(-steps, steps + 1):
					var d := Vector2(gi, gj).length() * step
					if (pass_i == 0) == (d <= CLOSE_RADIUS):
						cells.append(Vector3(gi * step, step, gj * step))
		for cell in cells:
				var x := dense_center.x + cell.x + rng.randf_range(-0.45, 0.45) * cell.y
				var z := dense_center.z + cell.z + rng.randf_range(-0.45, 0.45) * cell.y
				var r2 := Vector2(x - dense_center.x, z - dense_center.z).length()
				if r2 > DENSE_RADIUS or rng.randf() < smoothstep(DENSE_RADIUS * 0.7, DENSE_RADIUS, r2):
					continue
				var h := terrain.height_at(x, z)
				if h < 1.5 or not _forest_ok(x, z, h):
					continue
				var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
				if not chunks.has(key):
					chunks[key] = []
				var s := rng.randf_range(0.75, 1.35)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s))
				chunks[key].append(Transform3D(basis, Vector3(x, h - 0.3, z)))
				dense_count += 1
		# Đồi pháo đài: ô 8 m quanh lối đi bị bỏ trống quá rộng; trồng lại sát lối đi theo mặt nạ của tools/fort.py (ảnh chụp: rừng khép tán trên lối).
		if terrain.fort_box.has_area():
			var box := terrain.fort_box
			for gi in int(box.size.x / FORT_STEP):
				for gj in int(box.size.y / FORT_STEP):
					var x := box.position.x + (gi + rng.randf()) * FORT_STEP
					var z := box.position.y + (gj + rng.randf()) * FORT_STEP
					var h := terrain.height_at(x, z)
					if not blocked.has(Vector2i(floori(x / 8.0), floori(z / 8.0))) or not terrain.in_fort(x, z) or terrain.fine_mask(x, z, 2) > 0:
						continue
					var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
					if not chunks.has(key):
						chunks[key] = []
					var s := rng.randf_range(0.6, 1.05)
					chunks[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s)), Vector3(x, h - 0.3, z)))
					dense_count += 1
		for hill: Array in HILLS:
			var step := float(hill[3])
			var n := int(float(hill[2]) / step)
			for gi in range(-n, n + 1):
				for gj in range(-n, n + 1):
					var x := float(hill[0]) + (gi + rng.randf_range(-0.45, 0.45)) * step
					var z := float(hill[1]) + (gj + rng.randf_range(-0.45, 0.45)) * step
					if Vector2(gi, gj).length() * step > float(hill[2]) or Vector2(x - dense_center.x, z - dense_center.z).length() < CLOSE_RADIUS:
						continue
					var h := terrain.height_at(x, z)
					var own := hill.size() > 4
					if own and Vector2(x - float(HILLS[0][0]), z - float(HILLS[0][1])).length() < float(HILLS[0][2]):
						continue
					if h < (float(hill[4]) if own else 19.0) or not _forest_ok(x, z, h) or (not own and h < HILL_FROM and absf(terrain.height_at(x + 6.0, z) - terrain.height_at(x - 6.0, z)) + absf(terrain.height_at(x, z + 6.0) - terrain.height_at(x, z - 6.0)) < 2.2):
						continue
					var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
					if not chunks.has(key):
						chunks[key] = []
					var s := rng.randf_range(0.9, 1.5) * (1.14 if own else 1.0)
					chunks[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.15), s)), Vector3(x, h - 0.3, z)))
					dense_count += 1
	for key in chunks:
		Solids.trunks(chunks[key], 0.26)
		# Tách theo dáng cây (3 tròn : 1 cao, xáo theo vị trí) rồi theo mức chi tiết.
		var forms := [[], []]
		for t: Transform3D in chunks[key]:
			forms[1 if fposmod(t.origin.x * 0.731 + t.origin.z * 1.337, 1.0) < 0.27 else 0].append(t)
		for part in 6:
			var lod := part % 3
			# Bản xa gộp cả hai dáng vào một lệnh vẽ (từ xa không phân biệt được).
			if part == 5:
				continue
			var list: Array = chunks[key] if lod == 2 else forms[part / 3]
			if list.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[part]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Trees%d_%d_%d_lod%d" % [part / 3, key.x, key.y, lod]
			mmi.multimesh = mm
			add_child(mmi)
			_lods[lod].append(mmi)
			if lod == 2:
				var thin := MultiMesh.new()
				thin.transform_format = MultiMesh.TRANSFORM_3D
				thin.mesh = thin_mesh
				thin.instance_count = (list.size() + 1) / 2
				for i in thin.instance_count:
					var t: Transform3D = list[i * 2]
					thin.set_instance_transform(i, Transform3D(t.basis * 1.3, t.origin))
				var tmi := MultiMeshInstance3D.new()
				tmi.name = "TreesThin_%d_%d" % [key.x, key.y]
				tmi.multimesh = thin
				add_child(tmi)
				_lods[3].append(tmi)
				var hill := MultiMesh.new()
				hill.transform_format = MultiMesh.TRANSFORM_3D
				hill.mesh = hill_mesh
				hill.instance_count = (thin.instance_count + 1) / 2
				for i in hill.instance_count:
					var t: Transform3D = list[i * 4]
					hill.set_instance_transform(i, Transform3D(t.basis * Basis.from_scale(Vector3(1.85, 1.3, 1.85)), t.origin))
				var hmi := MultiMeshInstance3D.new()
				hmi.name = "TreesHill_%d_%d" % [key.x, key.y]
				hmi.multimesh = hill
				add_child(hmi)
				_lods[4].append(hmi)
	set_quality(1)


## Cây nhiệt đới, hai dáng (0 tán tròn xòe, 1 tán cao nhiều tầng): thân + lõi tán + thẻ cụm lá thật (leaves.gdshader).
static func _tree_mesh(lod: int, trunk_mat: Material, leaf_mat: Material, form := 0) -> ArrayMesh:
	var detailed := lod == 0
	var mesh := ArrayMesh.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.14
	trunk.bottom_radius = 0.30
	trunk.height = 5.5 if form == 0 else 7.0
	trunk.radial_segments = 6 if detailed else 3
	trunk.rings = 0
	trunk.cap_top = false
	trunk.cap_bottom = false
	if lod < 3: # từ 1 km không còn thấy thân cây
		var st := SurfaceTool.new()
		st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, trunk.height * 0.5, 0)))
		st.index()
		mesh = st.commit(mesh)
		mesh.surface_set_material(0, trunk_mat)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near := [[Vector3(0.2, 7.3, 0.1), Vector3(2.3, 1.6, 2.2)], [Vector3(1.9, 5.9, 0.9), Vector3(1.9, 1.3, 1.8)], [Vector3(-1.7, 6.2, -1.0), Vector3(2.0, 1.4, 1.8)], [Vector3(-0.6, 5.5, 1.9), Vector3(1.8, 1.2, 1.7)], [Vector3(0.7, 5.6, -1.9), Vector3(1.8, 1.3, 1.6)]]
	var far := [[Vector3(0.5, 6.7, 0.3), Vector3(3.2, 2.1, 3.1)], [Vector3(-1.2, 5.6, -0.6), Vector3(3.0, 1.7, 3.2)]]
	if form == 1:
		near = [[Vector3(0.1, 9.6, 0.0), Vector3(1.5, 1.5, 1.5)], [Vector3(0.9, 8.0, 0.5), Vector3(1.7, 1.2, 1.6)], [Vector3(-1.0, 7.2, -0.4), Vector3(1.8, 1.2, 1.7)], [Vector3(0.3, 5.9, 1.2), Vector3(1.7, 1.1, 1.6)], [Vector3(0.4, 5.3, -1.2), Vector3(1.6, 1.0, 1.6)]]
		far = [[Vector3(0.1, 8.6, 0.1), Vector3(2.1, 2.3, 2.1)], [Vector3(0.0, 6.2, 0.0), Vector3(2.7, 1.8, 2.6)]]
	if lod == 4: # tít xa: một tán duy nhất
		far = [[Vector3(0.0, 6.1, 0.0), Vector3(3.2, 2.7, 3.2)]]
	var hi := 9.0 if form == 0 else 11.0
	for i in (near if detailed else far).size():
		var b: Array = (near if detailed else far)[i]
		crown(leaves, b[0], b[1], [4, 3, 2, 2, 2][lod], [7, 5, 4, 4, 4][lod], 4.0, hi)
		cards(leaves, b[0], b[1], [11, 6, 2, 2, 2][lod], [1.9, 3.4, 4.6, 4.6, 5.2][lod], 4.0, hi, 100 * form + i)
	leaves.index()
	mesh = leaves.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, leaf_mat)
	return mesh


## Lõi tán (đặc, sẫm) để không nhìn xuyên qua cây; nằm lọt trong lớp thẻ lá. y_lo..y_hi: khoảng cao để tô đáy tối, đỉnh sáng.
static func crown(st: SurfaceTool, c: Vector3, r: Vector3, lat: int, lon: int, y_lo: float, y_hi: float, tile := -1.0) -> void:
	var g := []
	for i in lat + 1:
		var row := []
		var phi := PI * i / lat
		for j in lon:
			var th := TAU * j / lon + (PI / lon if i % 2 else 0.0)
			var k := 0.62 + 0.28 * fposmod(sin(i * 12.99 + j * 78.23 + c.x * 31.7 + c.z * 11.3) * 43758.5, 1.0)
			if i == 0 or i == lat:
				k = 0.75
			row.append(c + Vector3(sin(phi) * cos(th) * r.x, cos(phi) * r.y, sin(phi) * sin(th) * r.z) * k)
		g.append(row)
	for i in lat:
		for j in lon:
			var j2 := (j + 1) % lon
			# Ở hai cực các điểm trùng nhau: bỏ tam giác suy biến.
			var tris := []
			if i > 0:
				tris += [g[i][j], g[i][j2], g[i + 1][j2]]
			if i < lat - 1:
				tris += [g[i][j], g[i + 1][j2], g[i + 1][j]]
			for v: Vector3 in tris:
				var q := clampf((v.y - y_lo) / (y_hi - y_lo), 0.0, 1.0) * 0.8
				st.set_color(Color(q, q, q))
				st.set_normal(((v - c) / (r * r)).normalized())
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2(0.0, tile))
				st.add_vertex(v)


## Thẻ cụm lá rải đều quanh cụm tán (xoắn ốc Fibonacci), hơi nghiêng ngẫu nhiên; size = cạnh thẻ (m).
static func cards(st: SurfaceTool, c: Vector3, r: Vector3, n: int, size: float, y_lo: float, y_hi: float, seed_value: int, tile := -1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + seed_value
	for i in n:
		var y := 1.0 - (i + 0.5) / n * 1.62 # bỏ phần đáy tán
		var th := i * 2.39996 + rng.randf() * 0.5
		var h := sqrt(maxf(0.0, 1.0 - y * y))
		var d := Vector3(cos(th) * h, y, sin(th) * h)
		var p := c + d * r * rng.randf_range(0.80, 0.98)
		var f := (d + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.7), rng.randf_range(-0.6, 0.6))).normalized()
		var u := f.cross(Vector3.UP if absf(f.y) < 0.95 else Vector3.RIGHT).normalized().rotated(f, rng.randf() * TAU)
		var w := f.cross(u)
		var s := size * 0.5 * rng.randf_range(0.8, 1.2)
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var v := p + (u * k.x + w * k.y) * s
			var q := clampf((v.y - y_lo) / (y_hi - y_lo), 0.0, 1.0)
			st.set_color(Color(q, q, q))
			st.set_normal((d + (v - p) * 0.25).normalized())
			st.set_uv(k * 0.5 + Vector2(0.5, 0.5))
			st.set_uv2(Vector2(1.0, tile))
			st.add_vertex(v)
