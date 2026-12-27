class_name Roads
extends Node3D
## Đường OSM trong khu chi tiết.
## - Màu, mép đường: ảnh trường khoảng cách data/roads.png (tools/bake-roads.mjs), tô chung cho mặt đất và dải đường.
## - Hình khối: mọi dải đường nằm trên CÙNG một mặt nền trơn (IslandTerrain.surface_at, tools/grade-ground.py) nên
##   không gập ghềnh, chỗ giao nhau không có bậc. Mặt đất dưới đường thấp hơn 0,15 m để không trồi lên.
##   Dải có va chạm để đi bộ lên được.
## Tim đường và bề rộng là dữ liệu; san nền và cao độ mặt đường là ESTIMATED.

const STEP := 2.0 # m giữa hai mặt cắt
const CROSS := 2.0 # m giữa hai điểm ngang đường
const LANE_STEP := 1.25 # m bước của ngõ trên mặt nền mịn (tools/tdp3.py)
const EXTRA := 1.2 # m dải rộng hơn mép đường mỗi bên; phần thừa bị shader bỏ theo roads.png
const SLOPE_W := 0.9 # m mép vát ngang
const SLOPE_D := 0.45 # m mép vát hạ xuống (chôn vào đất hai bên)
const LIFT_ROAD := 0.03 # m mặt đường xe trên mặt nền
const LIFT_PATH := 0.05 # m lối đi bộ trên mặt nền
const LIFT_FREE := 0.25 # m nâng dải trên mặt đất ở nơi không có lưới san nền (ngoài khu 5 m, bậc thang)

var terrain: IslandTerrain


static func apply(material: ShaderMaterial) -> bool:
	var path := "res://data/roads_tex.json"
	if not FileAccess.file_exists(path):
		push_warning("Thiếu data/roads_tex.json: chạy node godot/tools/bake-roads.mjs")
		return false
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var tex: Texture2D = load("res://data/roads.png")
	material.set_shader_parameter("road_tex", tex)
	material.set_shader_parameter("road_class", tex)
	if material.get_shader_parameter("noise_tex") != null:
		material.set_shader_parameter("road_noise", material.get_shader_parameter("noise_tex"))
	material.set_shader_parameter("road_range", float(meta.range))
	var res := float(meta.resolution)
	material.set_shader_parameter("road_rect", Vector4(meta.west, meta.north, float(meta.width) * res, float(meta.height) * res))
	if meta.get("sidewalksFile") != null and ResourceLoader.exists("res://data/" + str(meta.sidewalksFile)):
		material.set_shader_parameter("side_tex", load("res://data/" + str(meta.sidewalksFile)))
		material.set_shader_parameter("side_on", 1.0)
	# Nền bê tông trang trí (tools/bake-infill.mjs); thiếu file thì giữ cỏ như cũ.
	if FileAccess.file_exists("res://data/paved.json") and ResourceLoader.exists("res://data/paved.png"):
		var pm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/paved.json"))
		material.set_shader_parameter("paved_tex", load("res://data/paved.png"))
		var pr := float(pm.resolution)
		material.set_shader_parameter("paved_rect", Vector4(pm.west, pm.north, float(pm.width) * pr, float(pm.height) * pr))
	return true


## Vùng đã lát sẵn (sân quảng trường Xanh, tọa độ Godot): lối đi bộ/bậc nằm trong đó không vẽ dải riêng
## (tránh mảnh lối đi lơ lửng/sáng màu trên mặt sân).
var skip_area := PackedVector2Array()
var own_mesh := {} # id lối đi có mô hình riêng (scripts/cat_co_walk.gd)


func build(roads: Array, material: ShaderMaterial) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/roads_tex.json"))
	var profiles := {}
	if meta.get("profilesFile") != null and FileAccess.file_exists("res://data/" + str(meta.profilesFile)):
		profiles = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + str(meta.profilesFile)))
	for r in roads:
		if own_mesh.has(r.id) or r.get("own", false):
			continue
		# Đường có vỉa hè (họa tiết, xem bake-roads.mjs): dải rộng thêm để phủ cả vỉa hè phẳng.
		var path: bool = r.kind == "path" or str(r.highway) == "steps"
		if path:
			var inside := 0
			for p in r.points:
				# Trục trung tâm Xanh có mặt lát vẽ riêng (scripts/xanh_axis.gd), kể cả bậc xuống đài phun.
				if XanhAxis.covers(Vector2(p[0], -float(p[1]))):
					inside += 1
				elif skip_area.size() >= 3 and Geometry2D.is_point_in_polygon(Vector2(p[0], -float(p[1])), skip_area):
					inside += 1
			if inside * 2 >= r.points.size():
				continue
		# Lối đi bộ: dải đúng bề rộng (shader tô kín, mép sắc); đường xe: rộng thêm để phủ vỉa hè, lề.
		var half := float(r.width) * 0.5 + (0.0 if path else maxf(EXTRA, _sidewalk_width(r) + 0.6))
		var line := PackedVector2Array() # (x, z Godot)
		var hs := PackedFloat32Array()
		if r.has("profile") or profiles.has(r.id): # `profile`: lối đi pháo đài (tools/fort.py)
			for p in r.get("profile", profiles.get(r.id)):
				line.append(Vector2(p[0], -float(p[1])))
				hs.append(NAN if p[2] == null else float(p[2]))
		else:
			# Bậc thang và đường ngoài mảnh 5 m: chia nhỏ tim đường, cao độ theo mặt đất.
			var pts: Array = r.points
			for i in pts.size():
				var b := Vector2(pts[i][0], -float(pts[i][1]))
				if i > 0:
					var a := line[line.size() - 1]
					var n := int(ceil(a.distance_to(b) / STEP))
					for k in range(1, n):
						line.append(a.lerp(b, float(k) / n))
						hs.append(NAN)
				line.append(b)
				hs.append(NAN)
		_kind = _class_of(r)
		_hold = terrain.civic.get("holds", {}).get(r.id, [])
		if r.get("lane", false):
			_extend_lane(line, hs, half)
		_add_strip(line, hs, half, r.kind != "path" and str(r.highway) != "steps", r.get("lane", false), r.get("level", false))
	if _cells.is_empty():
		return
	# Va chạm là một khối chung; phần vẽ chia ô để đường ngoài khung hình không tốn GPU.
	var root := Node3D.new()
	root.name = "RoadSurface"
	add_child(root)
	var body := StaticBody3D.new()
	root.add_child(body)
	var faces := PackedVector3Array()
	for key in _cells:
		_cells[key].index()
		var mesh: ArrayMesh = _cells[key].commit()
		mesh.surface_set_material(0, material)
		faces.append_array(mesh.get_faces())
		var mi := MeshInstance3D.new()
		mi.name = "Road_%d_%d" % [key.x, key.y]
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 2500.0
		root.add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	_cells = {}


var _cells := {} # ô 220 m -> SurfaceTool


func _cell(p: Vector2) -> SurfaceTool:
	var key := Vector2i(floori(p.x / 220.0), floori(p.y / 220.0))
	if not _cells.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_cells[key] = st
	return _cells[key]


const SIDEWALK_ROADS := ["primary", "secondary", "tertiary", "primary_link", "secondary_link", "tertiary_link", "residential", "unclassified", "living_street"]
const MAIN_ROADS := ["primary", "secondary", "tertiary", "primary_link", "secondary_link", "tertiary_link"]


static func _sidewalk_width(r: Dictionary) -> float:
	if not SIDEWALK_ROADS.has(str(r.highway)):
		return 0.0
	return 2.0 if (r.kind == "main" or MAIN_ROADS.has(str(r.highway))) else 1.5


## Ngõ trên dốc nằm trên mặt nền mịn 1,25 m: chia dải dày như mặt nền và kéo dài hai đầu theo từng bước, để mặt ngõ
## bám đúng đất (một đoạn dài bắc qua chỗ gãy dốc sẽ kênh lên hoặc chìm xuống).
func _extend_lane(line: PackedVector2Array, hs: PackedFloat32Array, half: float) -> void:
	var n := line.size()
	if n < 2 or Array(hs).any(func(h: float) -> bool: return is_nan(h)):
		return
	var src := PackedVector2Array(line)
	src.insert(0, line[0] - (line[1] - line[0]).normalized() * half)
	src.append(line[n - 1] + (line[n - 1] - line[n - 2]).normalized() * half)
	line.clear()
	hs.clear()
	line.append(src[0])
	hs.append(0.0) # cao độ lấy từ mặt nền, ở đây chỉ cần khác NAN
	for i in src.size() - 1:
		var k := maxi(1, ceili(src[i].distance_to(src[i + 1]) / LANE_STEP))
		for j in range(1, k + 1):
			line.append(src[i].lerp(src[i + 1], float(j) / k))
			hs.append(0.0)


var _hold: Array = [] # [x, z, y, trọng số]: đoạn ngõ sát tường chắn giữ cao độ này, vì đất sau tường đã hạ (tools/civic.py)


func _lane_y(q: Vector2) -> float:
	var y := terrain.surface_at(q.x, q.y)
	if _hold.is_empty():
		return y
	var best := 9.0 # m²: ngoài 3 m thì theo đất
	var at: Array = []
	for h: Array in _hold:
		var d := Vector2(h[0], -float(h[1])).distance_squared_to(q)
		if d < best:
			best = d
			at = h
	return y if at.is_empty() else lerpf(y, at[2], at[3])


## Dải liền qua các mẫu (nối góc kiểu vát, giới hạn độ dài vát). Mỗi mặt cắt có nhiều điểm ngang, điểm nào cũng
## lấy cao độ từ mặt nền chung nên dải chồng nhau trùng khít; mép thật do shader cắt.
func _add_strip(line: PackedVector2Array, hs: PackedFloat32Array, half: float, verge: bool, lane := false, level := false) -> void: # level: mặt ngang phẳng đúng theo hs
	var n := line.size()
	if n < 2:
		return
	var m := maxi(2, ceili(half * 2.0 / (LANE_STEP if lane else CROSS)))
	var lift := LIFT_ROAD if verge else LIFT_PATH
	var prev: Array[Vector3] = []
	var prev_c := line[0]
	for i in n:
		var d_in := (line[i] - line[maxi(i - 1, 0)]).normalized()
		var d_out := (line[mini(i + 1, n - 1)] - line[i]).normalized()
		if i == 0:
			d_in = d_out
		if i == n - 1:
			d_out = d_in
		var dir := (d_in + d_out).normalized()
		if dir == Vector2.ZERO:
			dir = d_out
		var nrm := Vector2(-dir.y, dir.x)
		var miter := 1.0 / maxf(nrm.dot(Vector2(-d_out.y, d_out.x)), 0.5)
		var c := line[i]
		# Hai đầu kéo dài thêm nửa bề rộng để lấp chỗ nối với đường khác.
		if lane:
			pass # _extend_lane đã kéo dài
		elif i == 0:
			c -= dir * half
		elif i == n - 1:
			c += dir * half
		var side := nrm * half * miter
		var free := _free_height(line[i], nrm * half) if is_nan(hs[i]) else 0.0
		# Hàng điểm: [mép vát trái, trái..phải, mép vát phải].
		var cur: Array[Vector3] = []
		for k in m + 1:
			var q := c + side * (1.0 - 2.0 * k / m)
			cur.append(Vector3(q.x, free if is_nan(hs[i]) else (hs[i] if level else _lane_y(q)) + lift, q.y))
		var out := Vector3(nrm.x, 0, nrm.y) * miter * SLOPE_W + Vector3.DOWN * SLOPE_D
		cur.push_front(cur[0] + out)
		cur.push_back(cur[m + 1] + Vector3(-out.x, out.y, -out.z))
		if i > 0:
			# Trên cầu qua kênh/hồ và dải kè: không mép vát, không viền cỏ (trước đây thò ra hai bên mặt cầu).
			var wet := _near_lake(c, nrm, half) or _near_lake(prev_c, nrm, half)
			var g := 0.0 if not verge else (0.65 if wet else 1.0) # 0,65 = đường xe trên cầu: có mặt nhựa, không lề cỏ
			var st := _cell(c)
			for k in m + 2:
				var s0 := 1 if k == 0 else 0
				var s1 := 1 if k == m + 1 else 0
				if (s0 or s1) and g < 1.0:
					continue
				_tri_c(st, [prev[k], prev[k + 1], cur[k + 1], prev[k], cur[k + 1], cur[k]], [s0, s1, s1, s0, s1, s0], g)
		prev = cur
		prev_c = c


var _kind := 1


func _near_lake(c: Vector2, nrm: Vector2, half: float) -> bool:
	var reach := half + IslandTerrain.QUAY + 1.0
	for o in [Vector2.ZERO, nrm * reach, -nrm * reach]:
		if terrain.lake_level_at(c.x + o.x, c.y + o.y) > -INF:
			return true
	return false


## Loại mặt đường giống classOf() trong tools/bake-roads.mjs (0 trục, 1 phố, 2 lối đi, 3 đất, 4 gạch, 5 bậc).
static func _class_of(r: Dictionary) -> int:
	if str(r.highway) == "steps":
		return 5
	var surf := str(r.get("surface"))
	if surf in ["sand", "dirt", "ground", "gravel", "unpaved", "compacted", "fine_gravel", "earth", "grass"]:
		return 3
	if surf in ["paving_stones", "sett", "concrete:plates", "bricks"]:
		return 4
	if MAIN_ROADS.has(str(r.highway)):
		return 0
	if r.kind == "path":
		return 2
	return 1


func _tri_c(st: SurfaceTool, verts: Array, slope: Array, verge: float) -> void:
	for k in verts.size():
		st.set_color(Color(float(slope[k]), verge, float(_kind) / 8.0, 1))
		st.set_normal(Vector3.UP)
		st.add_vertex(verts[k])


## Cao độ nơi không có hồ sơ san nền: mặt đất cao nhất qua mặt cắt + LIFT_FREE.
func _free_height(c: Vector2, side: Vector2) -> float:
	var hm := terrain.height_at(c.x, c.y)
	hm = maxf(hm, terrain.height_at(c.x + side.x, c.y + side.y))
	hm = maxf(hm, terrain.height_at(c.x - side.x, c.y - side.y))
	return maxf(hm, 0.0) + LIFT_FREE
