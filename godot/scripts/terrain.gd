class_name IslandTerrain
extends Node3D
## Địa hình toàn đảo từ DEM Copernicus GLO-30 (data/elevation.f32, lưới 30 m, UTM 48N).
##
## Mỗi đỉnh lưới đặt đúng tâm ô DEM (giống elevationMetersAt của bản web), không làm mịn, không thêm đồi núi.
## Ô nodata là biển: đặt xuống SEA_FLOOR để mặt nước phủ lên (độ sâu này chỉ để hiển thị, ESTIMATED,
## vì không có dữ liệu độ sâu). Lưới chia thành khối CHUNK x CHUNK ô để GPU loại bỏ khối ngoài tầm nhìn.

const CHUNK := 32
const SEA_FLOOR := -12.0
const QUAY := 6.0 # m: bề rộng mặt kè đá quanh hồ/kênh (ESTIMATED theo video: lối đi lát đá ven kênh)
const BANK := 8.0 # m: bờ hồ được nắn trong dải này quanh mép polygon
const FINE_END := 480.0 # m
const FINE_CHUNK := 16 # ô 5 m mỗi khối mặt mịn
const FOCUS_CHUNK := 64 # đỉnh, 5 m mỗi bước = khối 320 m

var width := 0
var height := 0
var resolution := 30.0
var west := 0.0 # tọa độ game x của mép tây lưới
var north := 0.0 # tọa độ game z (Bắc) của mép bắc lưới
var nodata := -9999.0
var heights := PackedFloat32Array() # độ cao hiển thị tại tâm mỗi ô (m)
var land := PackedByteArray() # 1 = có dữ liệu DEM (đất), 0 = biển

var material: ShaderMaterial

# Mảnh mặt đất chi tiết 5 m (data/focus.f32, tools/bake-focus.mjs) cho Xanh Island + Cát Cò + thị trấn.
var focus := {} # x0, zTop, step, nx, nz (tọa độ game)
var ground_s := PackedFloat32Array() # mặt nền trơn dùng chung (surface_at)
var focus_h := PackedFloat32Array() # cao độ hiển thị; biển đã được lấp thành đáy dốc thoải
var focus_land := PackedByteArray()
var focus_sand := PackedByteArray() # 1 = mặt cát bãi Cát Cò (tô màu cát qua COLOR.r)
var base_h := PackedFloat32Array() # mặt đất khi chưa khoét hồ/kênh (đỉnh trong hồ lấy theo mặt nền chung)
var bed_h := PackedFloat32Array() # đáy hồ/kênh, chỉ có nghĩa ở các ô trong _wet
var _wet := {} # ô 5 m chạm hồ hoặc mặt kè (chỉ số j * nx + i): lưới đất ở đó được cắt đúng theo mép kè
var pit := Vector3.ZERO # hố tròn khoét khỏi lưới đất (x, z Godot, bán kính): lòng chảo đài phun Xanh Island
var quay_tris := PackedVector3Array() # tam giác mặt kè, cắt từ chính lưới đất nên khít với đất xung quanh
# Mặt đất chi tiết 1,25 m quanh bờ Cát Cò (tools/cat_co.py): vách đá, thềm lối đi ven biển, sau bãi cát.
var fine := {} # x0, zTop, step, nx, nz, sub, i0, j0, ni, nj
var fine_m := PackedByteArray() # 3 byte mỗi đỉnh: đá, cát, chỗ trống (lối đi, sân, bãi: không trồng cây)
var _skip := Rect2i() # ô 30 m bị mảnh 5 m thay thế (cột, hàng)
var estate: Estate # nền khu đô thị Cái Giá ở Tùng Thu (tools/amatina.py)
var outposts: Array[Outpost] = [] # mảnh đất chi tiết nằm rời (bến Cái Viềng)
# Ô 30 m dọc đường ven biển và đường xuyên đảo vẽ bằng lưới 3,75 m (tools/coast_road.py, tools/island_road.py): mép ngoài trùng lưới 30 m nên không hở.
const COAST_SUB := 8
const COAST_CHUNK := 16 # ô 30 m mỗi khối
const COAST_NEAR := 560.0 # m: xa hơn vẽ lưới 7,5 m
var _coast_cells := PackedInt32Array() # từng cặp cột, hàng
var _coast_at := PackedInt32Array() # ô 30 m (hàng * width + cột) -> thứ tự trong coast_ground.f32, -1 = lưới thường
var _coast_h := PackedFloat32Array() # 9 x 9 cao độ mỗi ô
var _coast_m := PackedByteArray() # 9 x 9 x 6: đá, cát, chỗ trống, pháp tuyến x, z, sân bê tông
var bay: LanHaGround # vịnh Lan Hạ (tools/lan_ha/build.py): thay các ô 30 m ngoài vịnh, kéo dài quá mép DEM cũ
var lakes: Array = [] # data/lakes.json (tools/bake-lakes.mjs): polygon OSM + mực nước ESTIMATED


func load_dem(manifest: Dictionary) -> void:
	var t: Dictionary = manifest.terrain
	width = int(t.width)
	height = int(t.height)
	resolution = float(t.resolution)
	west = float(t.origin[0])
	north = float(t.origin[1])
	nodata = float(t.nodata)
	var bytes := FileAccess.get_file_as_bytes("res://data/" + str(t.file))
	if bytes.size() != width * height * 4:
		push_error("elevation.f32 sai kích thước (%d byte)" % bytes.size())
		return
	var raw := bytes.to_float32_array()
	heights.resize(raw.size())
	land.resize(raw.size())
	for i in raw.size():
		var v := raw[i]
		if v <= nodata or is_nan(v):
			heights[i] = SEA_FLOOR
			land[i] = 0
		else:
			heights[i] = max(v, 0.0)
			land[i] = 1
	_shape_sea_floor()
	bay = LanHaGround.open()
	for n in ["cai_vieng", "beo_dao"]:
		var o := Outpost.open(n)
		if o != null:
			if o.karst:
				if bay != null and not o.sink.is_empty():
					bay.sink(o.sink)
				o.settle(self)
			outposts.append(o)
	var park := ParkGround.open_park() # Vườn quốc gia Cát Bà (tools/national_park.py)
	if park != null:
		outposts.append(park)
	estate = Estate.open()
	_load_coast()


## Đáy biển của lưới 30 m, chưa kể mảnh rời.
func floor_at(x: float, z: float) -> float:
	var fi := clampf((x - west) / resolution - 0.5, 0.0, width - 1.001)
	var fj := clampf((z + north) / resolution - 0.5, 0.0, height - 1.001)
	var i := int(fi)
	var j := int(fj)
	return _tri(_h(i, j), _h(i + 1, j), _h(i, j + 1), _h(i + 1, j + 1), fi - i, fj - j)


## Mảnh rời phủ điểm Godot (x, z), null nếu không có.
func outpost_at(x: float, z: float) -> Outpost:
	for o in outposts:
		if o.has(x, z):
			return o
	return null


func _load_coast() -> void:
	_coast_at.resize(width * height)
	_coast_at.fill(-1)
	for set_name: String in ["coast", "island", "gia_luan", "khe_sau", "amatina", "more_schools"]: # đường ven biển, đường xuyên đảo (tools/island_road.py), đường ra bến Gia Luận (tools/gia_luan_road.py), khu tập thể Khe Sâu (tools/khe_sau.py), khu đô thị Cái Giá (tools/amatina.py), sân các trường (tools/more_schools.py); bộ sau đè lên ô trùng ở chỗ nối
		var path := "res://data/%s_" % set_name
		if not FileAccess.file_exists(path + "cells.i16"):
			continue
		var raw := FileAccess.get_file_as_bytes(path + "cells.i16")
		var n := raw.size() / 4
		var h := FileAccess.get_file_as_bytes(path + "ground.f32").to_float32_array()
		var m := FileAccess.get_file_as_bytes(path + "mask.u8")
		if h.size() != n * 81 or m.size() != n * 81 * 6:
			push_error("%sground.f32 sai kích thước: chạy lại tools/%s_road.py" % [path, set_name])
			continue
		var first := _coast_h.size() / 81
		_coast_h.append_array(h)
		_coast_m.append_array(m)
		for k in n:
			var i := raw.decode_s16(k * 4)
			var j := raw.decode_s16(k * 4 + 2)
			_coast_cells.append(i)
			_coast_cells.append(j)
			_coast_at[j * width + i] = first + k
	if _coast_cells.is_empty():
		_coast_at.clear()


## Mặt đất dọc đường ven biển: khối 480 m, gần lưới 3,75 m, xa lưới 7,5 m (cũng dùng để đổ bóng).
func _build_coast() -> void:
	var groups := {}
	for k in _coast_cells.size() / 2:
		if _coast_at[_coast_cells[k * 2 + 1] * width + _coast_cells[k * 2]] != k: # ô đã bị bộ sau thay
			continue
		var key := Vector2i(_coast_cells[k * 2] / COAST_CHUNK, _coast_cells[k * 2 + 1] / COAST_CHUNK)
		if not groups.has(key):
			groups[key] = PackedInt32Array()
		groups[key].append(k)
	var step := resolution / COAST_SUB
	for key: Vector2i in groups:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var fine_i := PackedInt32Array()
		var far_i := PackedInt32Array()
		var faces := PackedVector3Array()
		for k: int in groups[key]:
			var o := vertex(_coast_cells[k * 2], _coast_cells[k * 2 + 1])
			var base := verts.size()
			for q in 81:
				verts.append(Vector3(o.x + (q % 9) * step, _coast_h[k * 81 + q], o.z + (q / 9) * step))
				var m := (k * 81 + q) * 6
				var nx := (_coast_m[m + 3] - 127.5) / 127.0
				var nz := (_coast_m[m + 4] - 127.5) / 127.0
				normals.append(Vector3(nx, sqrt(maxf(1.0 - nx * nx - nz * nz, 0.01)), nz))
				colors.append(Color(_coast_m[m + 1] / 255.0, _coast_m[m] / 255.0, 0.0, 1.0 - _coast_m[m + 5] / 255.0))
			for w: int in [1, 2]:
				var out := fine_i if w == 1 else far_i
				for b in range(0, 8, w):
					for a in range(0, 8, w):
						var v := base + b * 9 + a
						out.append_array([v, v + w, v + 9 * w, v + w, v + 9 * w + w, v + 9 * w])
				if w == 1:
					fine_i = out
				else:
					far_i = out
		for v in fine_i:
			faces.append(verts[v])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		for part in 3: # gần, xa, bóng đổ
			arrays[Mesh.ARRAY_INDEX] = fine_i if part == 0 else far_i
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], MeshLod.of(arrays))
			mesh.surface_set_material(0, material)
			var mi := MeshInstance3D.new()
			mi.name = "%s_%d_%d" % [["Coast", "CoastFar", "CoastShade"][part], key.x, key.y]
			mi.mesh = mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if part == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part == 0:
				mi.visibility_range_end = COAST_NEAR
			elif part == 1:
				mi.visibility_range_begin = COAST_NEAR
			else:
				mi.position.y = -0.6
			add_child(mi)
		var body := StaticBody3D.new()
		body.name = "CoastBody_%d_%d" % [key.x, key.y]
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		add_child(body)


## Thứ tự ô đường ven biển chứa điểm Godot (x, z), -1 nếu ngoài hành lang đường.
func coast_cell_at(x: float, z: float) -> int:
	if _coast_at.is_empty():
		return -1
	var i := floori((x - west) / resolution - 0.5)
	var j := floori((z + north) / resolution - 0.5)
	if i < 0 or j < 0 or i >= width or j >= height:
		return -1
	return _coast_at[j * width + i]


## Đáy biển hiển thị: thoải dần theo khoảng cách tới ô đất gần nhất (ESTIMATED, không có dữ liệu độ sâu).
static func sea_floor_at(distance_m: float) -> float:
	return -minf(0.35 + distance_m * 0.06, -SEA_FLOOR)


func _shape_sea_floor() -> void:
	var dist := PackedInt32Array()
	dist.resize(width * height)
	var queue := PackedInt32Array()
	for k in width * height:
		dist[k] = 0 if land[k] == 1 else -1
		if land[k] == 1:
			queue.append(k)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		var i := k % width
		var j := k / width
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ii := i + o.x
			var jj := j + o.y
			if ii < 0 or jj < 0 or ii >= width or jj >= height:
				continue
			var kk := jj * width + ii
			if dist[kk] == -1:
				dist[kk] = dist[k] + 1
				if dist[kk] < 16:
					queue.append(kk)
	for k in width * height:
		if land[k] == 0:
			heights[k] = SEA_FLOOR if dist[k] < 0 else sea_floor_at(dist[k] * resolution)


## Nạp mảnh 5 m. Đỉnh biển (NaN) được lấp thành đáy thoải theo khoảng cách tới đất gần nhất
## (chỉ để hiển thị màu nước/bọt sóng, ESTIMATED); viền mảnh lấy đúng lưới 30 m để không hở mép.
func load_focus() -> void:
	if not FileAccess.file_exists("res://data/focus.json"):
		return
	focus = JSON.parse_string(FileAccess.get_file_as_string("res://data/focus.json"))
	var nx := int(focus.nx)
	var nz := int(focus.nz)
	# Ưu tiên bản đã san phẳng dưới đường (tools/bake-roads.mjs); không có thì dùng mặt đất gốc.
	var file := "res://data/focus_graded.f32"
	if not FileAccess.file_exists(file):
		file = "res://data/" + str(focus.file)
	var raw := FileAccess.get_file_as_bytes(file).to_float32_array()
	if raw.size() != nx * nz:
		push_error("focus.f32 sai kích thước")
		focus = {}
		return
	if FileAccess.file_exists("res://data/ground_surface.f32"):
		ground_s = FileAccess.get_file_as_bytes("res://data/ground_surface.f32").to_float32_array()
		if ground_s.size() != nx * nz:
			push_error("ground_surface.f32 sai kích thước: chạy lại tools/bake-roads.mjs")
			ground_s = PackedFloat32Array()
	if focus.has("sandFile") and FileAccess.file_exists("res://data/" + str(focus.sandFile)):
		focus_sand = FileAccess.get_file_as_bytes("res://data/" + str(focus.sandFile))
	if focus_sand.size() != nx * nz:
		focus_sand.resize(nx * nz)
		focus_sand.fill(0)
	raw = _widen_west(raw)
	raw = _widen_east(raw)
	nx = int(focus.nx)
	var step := float(focus.step)
	var per := int(round(resolution / step))
	var col0 := int(round((float(focus.x0) - west) / resolution - 0.5))
	var row0 := int(round((north - float(focus.zTop)) / resolution - 0.5))
	_skip = Rect2i(col0, row0, (nx - 1) / per, (nz - 1) / per)
	focus_h.resize(nx * nz)
	focus_land.resize(nx * nz)
	# Khoảng cách (số bước 5 m, xấp xỉ 8 hướng) từ đỉnh biển tới đỉnh đất gần nhất.
	var dist := PackedInt32Array()
	dist.resize(nx * nz)
	var queue := PackedInt32Array()
	for k in raw.size():
		if is_nan(raw[k]):
			dist[k] = -1
			focus_land[k] = 0
		elif raw[k] < -0.25: # đáy biển quanh Cát Cò đã có cao độ sẵn (tools/cat_co.py): không tính là đất
			dist[k] = -1
			focus_land[k] = 0
			focus_h[k] = raw[k]
		else:
			dist[k] = 0
			focus_land[k] = 1
			focus_h[k] = raw[k]
			queue.append(k)
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		var i := k % nx
		var j := k / nx
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ii: int = i + o.x
			var jj: int = j + o.y
			if ii < 0 or jj < 0 or ii >= nx or jj >= nz:
				continue
			var kk := jj * nx + ii
			if dist[kk] == -1:
				dist[kk] = dist[k] + 1
				queue.append(kk)
	for k in raw.size():
		if focus_land[k] == 0 and is_nan(raw[k]):
			focus_h[k] = sea_floor_at(float(maxi(dist[k], 1)) * step)
	# Viền mảnh: dùng đúng cao độ lưới 30 m.
	for j in nz:
		for i in nx:
			if i == 0 or j == 0 or i == nx - 1 or j == nz - 1:
				var gx := float(focus.x0) + i * step
				var gz := float(focus.zTop) - j * step
				focus_h[j * nx + i] = _coarse_height_at(gx, -gz)
	_load_fine(raw)
	_carve_lakes()
	_press_coast()
	if estate != null:
		estate.press(self)


## Đầu đường ven biển nằm trong mảnh 5 m: hạ đất dưới lòng đường (và mép mảnh) để không nhô qua mặt nhựa (scripts/coast_road.gd).
func _press_coast() -> void:
	if not FileAccess.file_exists("res://data/coast_road.json"):
		return
	var road: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/coast_road.json"))
	var nx := int(focus.nx)
	var step := float(focus.step)
	var m: Array = road.main
	var level := {}
	for k in 22:
		var x := float(m[k * 3])
		var z := float(m[k * 3 + 1])
		var i := roundi((x - float(focus.x0)) / step)
		var j := roundi((float(focus.zTop) - z) / step)
		for dj in range(-3, 4):
			for di in range(-3, 4):
				var a := i + di
				var b := j + dj
				if a < 0 or b < 0 or a >= nx or b >= int(focus.nz):
					continue
				var d := Vector2(float(focus.x0) + a * step - x, float(focus.zTop) - b * step - z).length()
				if d < 12.0 and (not level.has(b * nx + a) or d < level[b * nx + a][0]):
					level[b * nx + a] = [d, float(m[k * 3 + 2]) - 0.3]
	for q: int in level:
		focus_h[q] = minf(focus_h[q], level[q][1])
		if not base_h.is_empty():
			base_h[q] = minf(base_h[q], level[q][1])
		if not ground_s.is_empty():
			ground_s[q] = minf(ground_s[q], level[q][1])


## Bãi Tùng Thu nằm ngoài mép tây của lưới 5 m: ghép thêm các cột phía tây (tools/tung_thu.py) lúc nạp, các file dùng chung giữ nguyên.
func _widen_west(raw: PackedFloat32Array) -> PackedFloat32Array:
	if ground_s.is_empty() or not FileAccess.file_exists("res://data/tung_thu_ground.json"):
		return raw
	tung = JSON.parse_string(FileAccess.get_file_as_string("res://data/tung_thu_ground.json"))
	var add := int(tung.west)
	var nx := int(focus.nx)
	var nz := int(focus.nz)
	var more := FileAccess.get_file_as_bytes("res://data/tung_thu_west.f32").to_float32_array()
	if more.size() != add * nz:
		push_error("tung_thu_west.f32 sai kích thước: chạy lại tools/tung_thu.py")
		tung = {}
		return raw
	var out := PackedFloat32Array()
	var ground := PackedFloat32Array()
	var sand := PackedByteArray()
	var plain := PackedByteArray()
	plain.resize(add)
	for j in nz:
		var row := more.slice(j * add, (j + 1) * add)
		out.append_array(row)
		out.append_array(raw.slice(j * nx, (j + 1) * nx))
		for i in add: # biển: chỉ để mặt nền chung có số, mặt vẽ vẫn là đáy biển
			row[i] = 0.0 if is_nan(row[i]) else row[i]
		ground.append_array(row)
		ground.append_array(ground_s.slice(j * nx, (j + 1) * nx))
		sand.append_array(plain)
		sand.append_array(focus_sand.slice(j * nx, (j + 1) * nx))
	ground_s = ground
	focus_sand = sand
	focus.x0 = float(focus.x0) - add * float(focus.step)
	focus.nx = nx + add
	return out


## Bến Bèo nằm sát mép đông của lưới 5 m: ghép thêm các cột phía đông (tools/ben_beo.py) để mép lưới nằm hẳn ngoài biển.
func _widen_east(raw: PackedFloat32Array) -> PackedFloat32Array:
	if ground_s.is_empty() or not FileAccess.file_exists("res://data/ben_beo.json"):
		return raw
	beo = JSON.parse_string(FileAccess.get_file_as_string("res://data/ben_beo.json"))
	var add := int(beo.east)
	var nx := int(focus.nx)
	var nz := int(focus.nz)
	var more := FileAccess.get_file_as_bytes("res://data/ben_beo_east.f32").to_float32_array()
	if more.size() != add * nz:
		push_error("ben_beo_east.f32 sai kích thước: chạy lại tools/ben_beo.py")
		beo = {}
		return raw
	var out := PackedFloat32Array()
	var ground := PackedFloat32Array()
	var sand := PackedByteArray()
	var plain := PackedByteArray()
	plain.resize(add)
	for j in nz:
		var row := more.slice(j * add, (j + 1) * add)
		out.append_array(raw.slice(j * nx, (j + 1) * nx))
		out.append_array(row)
		for i in add:
			row[i] = 0.0 if is_nan(row[i]) else row[i]
		ground.append_array(ground_s.slice(j * nx, (j + 1) * nx))
		ground.append_array(row)
		sand.append_array(focus_sand.slice(j * nx, (j + 1) * nx))
		sand.append_array(plain)
	ground_s = ground
	focus_sand = sand
	focus.nx = nx + add
	return out


## Bến Bèo và Phố Cái Bèo: nút 5 m lấy từ data/ben_beo_nodes.*, mảnh mịn 1,25 m phủ dọc đường, sân bến, bờ nước.
func _load_ben_beo() -> void:
	if beo.is_empty():
		return
	var h := FileAccess.get_file_as_bytes("res://data/ben_beo_nodes.f32").to_float32_array()
	var state := FileAccess.get_file_as_bytes("res://data/ben_beo_nodes.u8") # 0 đất, 1 dưới lòng đường (hạ 0,15 m), 2 đáy biển
	var cols := int(beo.nodes.ni) + 1
	var rows := int(beo.nodes.nj) + 1
	var patch := _load_patch(beo, "res://data/ben_beo_fine", "res://data/ben_beo_cells.u8", 1.0)
	if patch == null or h.size() != cols * rows or state.size() != h.size():
		push_error("ben_beo_nodes sai kích thước: chạy lại tools/ben_beo.py")
		beo = {}
		return
	var nx := int(focus.nx)
	var i0 := roundi((float(beo.nodes.x0) - float(focus.x0)) / float(focus.step))
	var j0 := roundi((float(focus.zTop) - float(beo.nodes.zTop)) / float(focus.step))
	for j in rows:
		for i in cols:
			if i0 + i >= nx - 1: # viền ngoài cùng giữ đúng lưới 30 m
				continue
			var k := (j0 + j) * nx + i0 + i
			var q := j * cols + i
			ground_s[k] = h[q]
			focus_h[k] = h[q] - (0.15 if state[q] == 1 else 0.0)
			focus_land[k] = 0 if state[q] == 2 else 1
	for j in patch.nj + 1:
		for i in patch.ni + 1:
			focus_sand[(patch.j0 + j) * nx + patch.i0 + i] = 1 if patch.m[(j * patch.sub * patch.nx + i * patch.sub) * 3 + 1] > 127 else 0
	_patches.append(patch)
	beo_box = Rect2(patch.x0, -patch.z_top, (patch.nx - 1) * patch.step, (patch.nz - 1) * patch.step)


## Nền trụ sở công an và bệnh viện (tools/civic.py): hai mảnh mịn; nút 5 m lấy theo mảnh, độ hạ dưới lòng đường chỉ giữ ở ngoài khuôn viên.
func _load_civic() -> void:
	if not FileAccess.file_exists("res://data/civic.json"):
		return
	civic = JSON.parse_string(FileAccess.get_file_as_string("res://data/civic.json"))
	var nx := int(focus.nx)
	var patches: Array = civic.patches.duplicate()
	for more: String in ["petrol", "small_man_bar", "more_schools"]: # sân cây xăng Hà Sen (tools/petrol.py), nền quán Small Man Bar (tools/small_man_bar.py), sân ba trường trong thị trấn (tools/more_schools.py), cùng cách ghép
		if FileAccess.file_exists("res://data/%s.json" % more):
			patches.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % more)).patches)
	for meta: Dictionary in patches:
		var name_ := "res://data/civic_%s" % str(meta.name)
		var p := _load_patch(meta, name_ + "_fine", name_ + "_cells.u8", 0.0)
		if p == null:
			civic = {}
			return
		var yard := PackedVector2Array()
		for q in meta.yard:
			yard.append(Vector2(float(q[0]), float(q[1])))
		for old in _patches: # ô mịn của mảnh khác (tổ dân phố 3) nằm trong khung này đã được chép vào mảnh mới
			for j in p.nj:
				for i in p.ni:
					var a := i + p.i0 - old.i0
					var b := j + p.j0 - old.j0
					if p.cells[j * p.ni + i] == 1 and a >= 0 and b >= 0 and a < old.ni and b < old.nj:
						old.cells[b * old.ni + a] = 0
		for j in p.nj + 1:
			for i in p.ni + 1:
				var k := (p.j0 + j) * nx + p.i0 + i
				var sink := ground_s[k] - focus_h[k]
				if Geometry2D.is_point_in_polygon(Vector2(p.x0 + i * float(focus.step), p.z_top - j * float(focus.step)), yard):
					sink = 0.0
				ground_s[k] = p.h[j * p.sub * p.nx + i * p.sub]
				focus_h[k] = ground_s[k] - sink
		_patches.append(p)


## Bãi tắm, Phố Tùng Thu và khu nhà dân: các nút 5 m trong khung lấy từ data/tung_thu_nodes.*, hai mảnh mịn 1,25 m phủ lên.
func _load_tung_thu() -> void:
	if tung.is_empty():
		return
	var n: Dictionary = tung.nodes
	var h := FileAccess.get_file_as_bytes("res://data/tung_thu_nodes.f32").to_float32_array()
	var state := FileAccess.get_file_as_bytes("res://data/tung_thu_nodes.u8") # 0 đất, 1 dưới lòng đường (hạ 0,15 m), 2 đáy biển
	var cols := int(n.ni) + 1
	var rows := int(n.nj) + 1
	if h.size() != cols * rows or state.size() != h.size():
		push_error("tung_thu_nodes sai kích thước: chạy lại tools/tung_thu.py")
		return
	var quarter: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tung_dinh_ground.json"))
	var town := _load_patch(quarter, "res://data/tung_dinh_fine", "res://data/tung_dinh_cells.u8", 0.0)
	var beach := _load_patch(tung, "res://data/tung_thu_fine", "res://data/tung_thu_cells.u8", 1.0)
	if town == null or beach == null:
		return
	var nx := int(focus.nx)
	for j in rows:
		for i in cols:
			var k := (int(n.j0) + j) * nx + int(n.i0) + i
			var q := j * cols + i
			ground_s[k] = h[q]
			focus_h[k] = h[q] - (0.15 if state[q] == 1 else 0.0)
			focus_land[k] = 0 if state[q] == 2 else 1
	for j in beach.nj + 1:
		for i in beach.ni + 1:
			if beach.m[(j * beach.sub * beach.nx + i * beach.sub) * 3 + 1] > 127:
				focus_sand[(beach.j0 + j) * nx + beach.i0 + i] = 1
	_patches.append(town)
	_patches.append(beach)
	tung_box = Rect2(beach.x0, -beach.z_top, (beach.nx - 1) * beach.step, (beach.nz - 1) * beach.step)
	for p in tung.ridge:
		tung_ridge.append(Vector2(p[0], -float(p[1])))
	for p in tung.cleared:
		tung_bare.append(Vector2(p[0], -float(p[1])))


## Một mảnh lưới mịn 1,25 m thay cho các ô 5 m được đánh dấu: bờ Cát Cò (tools/cat_co.py), tổ dân phố 3 trên dốc (tools/tdp3.py).
class FinePatch:
	var x0 := 0.0
	var z_top := 0.0
	var step := 1.25
	var nx := 0
	var nz := 0
	var sub := 4
	var i0 := 0
	var j0 := 0
	var ni := 0
	var nj := 0
	var mapped := 1.0 # 1 = đá lộ theo mặt nạ riêng; 0 = theo độ dốc như phần còn lại của đảo
	var h := PackedFloat32Array()
	var m := PackedByteArray()
	var cells := PackedByteArray()
	var holes: Array[PackedVector2Array] = [] # hố, hào, miệng hầm khoét khỏi mặt đất (tọa độ Godot x, z)
	var boxes: Array[Rect2] = []


var _patches: Array[FinePatch] = []
var fort_box := Rect2() # khung mảnh pháo đài (Godot x, z)
var _fort: FinePatch
var tung := {} # data/tung_thu_ground.json
var tung_box := Rect2() # khung mảnh bãi Tùng Thu (Godot x, z)
var tung_ridge := PackedVector2Array() # mũi đất hẹp phía tây bãi, rừng kín
var beo := {} # data/ben_beo.json
var beo_box := Rect2() # khung mảnh bến Bèo (Godot x, z)
var civic := {} # data/civic.json: trụ sở công an, bệnh viện
var tung_bare := PackedVector2Array() # khoảnh đất trống trên sườn khu Tùng Dinh, không trồng rừng


## Điểm nằm trên ô mịn của đồi pháo đài.
func in_fort(x: float, z: float) -> bool:
	return _patch_at(floori((x - float(focus.x0)) / float(focus.step)), floori((float(focus.zTop) + z) / float(focus.step))) == _fort


func _load_patch(meta: Dictionary, prefix: String, cells_file: String, mapped: float) -> FinePatch:
	var p := FinePatch.new()
	p.x0 = float(meta.x0)
	p.z_top = float(meta.zTop)
	p.step = float(meta.step)
	p.nx = int(meta.nx)
	p.nz = int(meta.nz)
	p.sub = int(meta.sub)
	p.i0 = roundi((p.x0 - float(focus.x0)) / float(focus.step)) # tính theo lưới hiện tại: lưới có thể đã được nới về phía tây
	p.j0 = roundi((float(focus.zTop) - p.z_top) / float(focus.step))
	p.ni = int(meta.ni)
	p.nj = int(meta.nj)
	p.mapped = mapped
	p.h = FileAccess.get_file_as_bytes(prefix + ".f32").to_float32_array()
	p.m = FileAccess.get_file_as_bytes(prefix + ".u8")
	p.cells = FileAccess.get_file_as_bytes(cells_file)
	if p.h.size() != p.nx * p.nz or p.m.size() != p.h.size() * 3 or p.cells.size() != p.ni * p.nj:
		push_error("%s sai kích thước: chạy lại tools/bake-roads.mjs" % prefix)
		return null
	return p


func _load_fine(raw: PackedFloat32Array) -> void:
	if ground_s.is_empty():
		return
	var nx := int(focus.nx)
	if FileAccess.file_exists("res://data/cat_co_walk.json") and FileAccess.file_exists("res://data/cat_co_fine.f32"):
		fine = JSON.parse_string(FileAccess.get_file_as_string("res://data/cat_co_walk.json"))
		for key in ["nx", "nz", "sub", "ni", "nj"]:
			fine[key] = int(fine[key])
		var p := _load_patch(fine, "res://data/cat_co_fine", "res://data/cat_co_cells.u8", 1.0)
		if p == null:
			fine = {}
		else:
			_patches.append(p)
			fine_m = p.m
			# Đỉnh 5 m trong khung lấy đúng lưới mịn để hai lưới khớp nhau (cả đáy biển sát bờ).
			for j in range(1, p.nj):
				for i in range(1, p.ni):
					var k: int = (p.j0 + j) * nx + p.i0 + i
					var q: int = j * p.sub * p.nx + i * p.sub
					var sink := 0.0 if is_nan(raw[k]) else maxf(0.0, ground_s[k] - raw[k])
					focus_h[k] = p.h[q] - sink
					focus_land[k] = 1 if p.h[q] > -0.2 else 0
					focus_sand[k] = 1 if p.m[q * 3 + 1] > 127 else 0
	# Tổ dân phố 3: nút 5 m lấy theo mảnh mịn, giữ độ hạ dưới lòng đường (tools/tdp3_fill.py chỉ sửa mảnh mịn, không sửa ground_surface.f32).
	if FileAccess.file_exists("res://data/tdp3_ground.json") and FileAccess.file_exists("res://data/tdp3_fine.f32"):
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tdp3_ground.json"))
		var p := _load_patch(meta, "res://data/tdp3_fine", "res://data/tdp3_cells.u8", 0.0)
		if p != null:
			for j in p.nj + 1:
				for i in p.ni + 1:
					var k: int = (p.j0 + j) * nx + p.i0 + i
					var sink := ground_s[k] - focus_h[k]
					ground_s[k] = p.h[j * p.sub * p.nx + i * p.sub]
					focus_h[k] = ground_s[k] - sink
			_patches.append(p)
	# Pháo đài Thần công (tools/fort.py): nút 5 m lấy theo mảnh mịn, giữ độ hạ dưới lòng đường; hố pháo và hào khoét khỏi lưới.
	if FileAccess.file_exists("res://data/fort_ground.json") and FileAccess.file_exists("res://data/fort_fine.f32"):
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fort_ground.json"))
		var p := _load_patch(meta, "res://data/fort_fine", "res://data/fort_cells.u8", 0.0)
		if p != null:
			for hole in meta.holes:
				var ring := PackedVector2Array()
				for q in hole:
					ring.append(Vector2(float(q[0]), -float(q[1])))
				var box := Rect2(ring[0], Vector2.ZERO)
				for q in ring:
					box = box.expand(q)
				p.holes.append(ring)
				p.boxes.append(box)
			for j in p.nj + 1:
				for i in p.ni + 1:
					var k: int = (p.j0 + j) * nx + p.i0 + i
					var sink := ground_s[k] - focus_h[k]
					ground_s[k] = p.h[j * p.sub * p.nx + i * p.sub]
					focus_h[k] = ground_s[k] - sink
			_patches.append(p)
			_fort = p
			fort_box = Rect2(p.x0, -p.z_top, (p.nx - 1) * p.step, (p.nz - 1) * p.step)
	_load_tung_thu()
	_load_ben_beo()
	_load_civic()


## Mảnh mịn phủ ô 5 m (i, j), null nếu ô đó vẽ bằng lưới 5 m.
func _patch_at(i: int, j: int) -> FinePatch:
	for p in _patches:
		var a := i - p.i0
		var b := j - p.j0
		if a >= 0 and b >= 0 and a < p.ni and b < p.nj and p.cells[b * p.ni + a] == 1:
			return p
	return null


## Mặt nền 1,25 m tại điểm trong ô (i, j); tx, tz = vị trí 0..1 trong ô 5 m.
func _fine_at(p: FinePatch, i: int, j: int, tx: float, tz: float) -> float:
	var u: float = tx * p.sub
	var v: float = tz * p.sub
	var a := mini(int(u), p.sub - 1)
	var b := mini(int(v), p.sub - 1)
	var k: int = ((j - p.j0) * p.sub + b) * p.nx + (i - p.i0) * p.sub + a
	return _tri(p.h[k], p.h[k + 1], p.h[k + p.nx], p.h[k + p.nx + 1], u - a, v - b)


## Trong khung lưới mịn của Cát Cò (đá lộ theo mặt nạ riêng).
func in_fine_box(x: float, z: float) -> bool:
	return not fine.is_empty() and x > float(fine.x0) + 1.0 and x < float(fine.x0) + (fine.nx - 1) * float(fine.step) - 1.0 \
			and -z < float(fine.zTop) - 1.0 and -z > float(fine.zTop) - (fine.nz - 1) * float(fine.step) + 1.0


## Giá trị mặt nạ lưới mịn (kênh 0 đá, 1 cát, 2 chỗ trống) tại điểm Godot, 0..255; ngoài mọi mảnh trả về 0.
func fine_mask(x: float, z: float, channel: int) -> int:
	for p in _patches:
		var i := roundi((x - p.x0) / p.step)
		var j := roundi((p.z_top + z) / p.step)
		if i >= 0 and j >= 0 and i < p.nx and j < p.nz:
			return p.m[(j * p.nx + i) * 3 + channel]
	var c := coast_cell_at(x, z)
	if c >= 0:
		var u := fposmod((x - west) / resolution - 0.5, 1.0) * COAST_SUB
		var v := fposmod((z + north) / resolution - 0.5, 1.0) * COAST_SUB
		return _coast_m[(c * 81 + roundi(v) * 9 + roundi(u)) * 6 + channel]
	return 0


## Trong vòng ~3 m quanh lối đi ven biển, sân, bãi (tools/cat_co.py).
func is_near_path(x: float, z: float) -> bool:
	for d: Vector2 in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
		if fine_mask(x + d.x, z + d.y, 2) > 0:
			return true
	return false


## Độ hạ của lưới đất dưới mặt nền (chỉ khác 0 dưới lòng đường xe).
func _sink_at(k: int, tx: float, tz: float) -> float:
	var nx := int(focus.nx)
	return _tri(ground_s[k] - focus_h[k], ground_s[k + 1] - focus_h[k + 1], ground_s[k + nx] - focus_h[k + nx], ground_s[k + nx + 1] - focus_h[k + nx + 1], tx, tz)


## Cao độ mặt nền trơn dùng chung cho đường, vỉa hè, vạch sơn, sân, bồn cỏ (data/ground_surface.f32,
## tools/grade-ground.py). Lưới đất đang vẽ nằm ở đúng mặt này, riêng dưới mặt đường thấp hơn 0,15 m.
func surface_at(x: float, z: float) -> float:
	if estate != null and estate.has(x, z):
		return estate.height(x, z)
	if ground_s.is_empty():
		return height_at(x, z)
	var step := float(focus.step)
	var nx := int(focus.nx)
	var fi := (x - float(focus.x0)) / step
	var fj := (float(focus.zTop) + z) / step
	if fi < 0.0 or fj < 0.0 or fi >= nx - 1.0 or fj >= float(focus.nz) - 1.0:
		return _coarse_height_at(x, z)
	var i := floori(fi)
	var j := floori(fj)
	var k := j * nx + i
	var patch := _patch_at(i, j)
	if patch != null:
		return _fine_at(patch, i, j, fi - i, fj - j)
	return _tri(ground_s[k], ground_s[k + 1], ground_s[k + nx], ground_s[k + nx + 1], fi - i, fj - j)


## Hạ đáy hồ trong mảnh 5 m: đỉnh nằm trong polygon hồ xuống dưới mực nước 0,35 m ở mép, sâu dần tới ~1,6 m
## (ESTIMATED, không có số đo độ sâu). Hồ bằng mực biển thì mặt biển tự hiện qua chỗ hạ.
func _carve_lakes() -> void:
	if not FileAccess.file_exists("res://data/lakes.json"):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/lakes.json"))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var nx := int(focus.nx)
	var nz := int(focus.nz)
	var step := float(focus.step)
	var x0 := float(focus.x0)
	var z_top := float(focus.zTop)
	base_h = focus_h.duplicate()
	bed_h = focus_h.duplicate()
	for lake in data.get("lakes", []):
		var ring := PackedVector2Array()
		for p in lake.ring:
			ring.append(Vector2(float(p[0]), float(p[1])))
		var holes: Array[PackedVector2Array] = []
		for hole in lake.get("holes", []):
			var hp := PackedVector2Array()
			for p in hole:
				hp.append(Vector2(float(p[0]), float(p[1])))
			holes.append(hp)
		var level := float(lake.level)
		var slope := 0.25 if bool(lake.sea) else 0.12 # kênh nước mặn hẹp: lòng sâu hơn
		var max_depth := 2.5 if bool(lake.sea) else 1.6
		var box := Rect2(ring[0], Vector2.ZERO)
		for p in ring:
			box = box.expand(p)
		var bands: Array[PackedVector2Array] = Geometry2D.offset_polygon(ring, QUAY, Geometry2D.JOIN_ROUND)
		lakes.append({"ring": ring, "holes": holes, "level": level, "sea": bool(lake.sea), "box": box, "band": bands[0]})
		var reach := QUAY + step * 1.5
		var i0 := maxi(1, floori((box.position.x - reach - x0) / step))
		var i1 := mini(nx - 2, ceili((box.end.x + reach - x0) / step))
		var j0 := maxi(1, floori((z_top - box.end.y - reach) / step))
		var j1 := mini(nz - 2, ceili((z_top - box.position.y + reach) / step))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var g := Vector2(x0 + i * step, z_top - j * step)
				var d := INF
				for a in ring.size():
					var c := Geometry2D.get_closest_point_to_segment(g, ring[a], ring[(a + 1) % ring.size()])
					d = minf(d, g.distance_to(c))
				var wet := _in_lake(g, ring, holes)
				var k := j * nx + i
				if wet or d <= reach:
					# Đáy: ngay chân tường kè đã thấp hơn mặt nước 0,5 m, ra giữa sâu dần (ESTIMATED).
					bed_h[k] = maxf(level - 0.5 - (slope * d if wet else 0.0), level - max_depth)
				if wet:
					if not ground_s.is_empty():
						base_h[k] = ground_s[k]
					focus_h[k] = bed_h[k]
				if wet or d <= QUAY + step * 1.42: # mọi ô có đỉnh này đều có thể chạm mặt kè
					for o in [0, 1, nx, nx + 1]:
						_wet[k - o] = lakes.size() - 1
	# Quanh kè: mặt đất đúng bằng mặt nền chung (không hạ dưới đường) để không hở khe với mặt kè.
	if not ground_s.is_empty():
		for cell in _wet:
			for o in [0, 1, nx, nx + 1]:
				var k: int = cell + o
				if focus_land[k] == 1:
					if focus_h[k] == base_h[k]:
						focus_h[k] = ground_s[k]
					base_h[k] = ground_s[k]


## Ô chạm hồ/kênh: cắt hai tam giác của ô theo mép nước và mép kè, để mặt đất, mặt kè và đáy gặp nhau đúng một đường
## (lưới 5 m để nguyên thì cỏ nhô thành mũi nhọn đè lên kè). Trả về [đất, đáy]; mặt kè gom vào quay_tris.
func _cut_cell(i: int, j: int, lake: Dictionary) -> Array[PackedVector3Array]:
	var nx := int(focus.nx)
	var step := float(focus.step)
	var k := j * nx + i
	var o := Vector2(float(focus.x0) + i * step, float(focus.zTop) - j * step)
	var ga := o
	var gb := o + Vector2(step, 0)
	var gc := o + Vector2(0, -step)
	var gd := o + Vector2(step, -step)
	var ground := PackedVector3Array()
	var bed := PackedVector3Array()
	for tri in [PackedVector2Array([ga, gb, gc]), PackedVector2Array([gb, gd, gc])]:
		for piece in Geometry2D.clip_polygons(tri, lake.band):
			_drape(ground, piece, base_h, k, o)
		for in_band in Geometry2D.intersect_polygons(tri, lake.band):
			for piece in Geometry2D.clip_polygons(in_band, lake.ring):
				_drape(quay_tris, piece, ground_s if not ground_s.is_empty() else base_h, k, o)
		for piece in Geometry2D.intersect_polygons(tri, lake.ring):
			_drape(bed, piece, bed_h, k, o)
	return [ground, bed]


## Chia mảnh phẳng thành tam giác, đặt lên mặt lưới `h` của ô k; mặt trước hướng lên.
func _drape(out: PackedVector3Array, piece: PackedVector2Array, h: PackedFloat32Array, k: int, o: Vector2) -> void:
	var nx := int(focus.nx)
	var step := float(focus.step)
	var idx := Geometry2D.triangulate_polygon(piece)
	for t in range(0, idx.size(), 3):
		var v: Array[Vector3] = []
		for q in 3:
			var p := piece[idx[t + q]]
			var y := _tri(h[k], h[k + 1], h[k + nx], h[k + nx + 1], (p.x - o.x) / step, (o.y - p.y) / step)
			v.append(Vector3(p.x, y, -p.y))
		if (v[1] - v[0]).cross(v[2] - v[0]).y > 0.0: # Godot: mặt trước theo chiều kim đồng hồ
			out.append_array([v[0], v[2], v[1]])
		else:
			out.append_array([v[0], v[1], v[2]])


func _in_lake(g: Vector2, ring: PackedVector2Array, holes: Array) -> bool:
	if not Geometry2D.is_point_in_polygon(g, ring):
		return false
	for hole in holes:
		if Geometry2D.is_point_in_polygon(g, hole):
			return false
	return true


## Mực nước hồ tại điểm Godot (x, z), hoặc -INF nếu không nằm trong hồ nào (chỉ hồ trong mảnh 5 m).
func lake_level_at(x: float, z: float) -> float:
	var g := Vector2(x, -z)
	for lake in lakes:
		if lake.box.has_point(g) and _in_lake(g, lake.ring, lake.holes):
			return lake.level
	return -INF


## `breath` (tùy chọn): gọi với phần đã xong 0..1 và chờ, để intro vẽ được giữa các mảnh.
func build(terrain_material: ShaderMaterial, breath := Callable()) -> void:
	material = terrain_material
	if not lakes.is_empty():
		var step := float(focus.step)
		material.set_shader_parameter("lake_rect", Vector4(float(focus.x0), float(focus.zTop), float(focus.x0) + step * (int(focus.nx) - 1), float(focus.zTop) - step * (int(focus.nz) - 1)))
	for cj in range(0, height - 1, CHUNK):
		for ci in range(0, width - 1, CHUNK):
			_build_chunk(ci, cj, mini(ci + CHUNK, width - 1), mini(cj + CHUNK, height - 1))
		if breath.is_valid():
			await breath.call(0.3 * cj / (height - 1.0))
	if not focus.is_empty():
		var nx := int(focus.nx)
		var nz := int(focus.nz)
		for j0 in range(0, nz - 1, FOCUS_CHUNK):
			for i0 in range(0, nx - 1, FOCUS_CHUNK):
				_build_focus_chunk(i0, j0, mini(i0 + FOCUS_CHUNK, nx - 1), mini(j0 + FOCUS_CHUNK, nz - 1))
			if breath.is_valid():
				await breath.call(0.3 + 0.7 * j0 / (nz - 1.0))
	_build_coast()


func _build_focus_chunk(i0: int, j0: int, i1: int, j1: int) -> void:
	var nx := int(focus.nx)
	var step := float(focus.step)
	var x0 := float(focus.x0)
	var z_top := float(focus.zTop)
	var cols := i1 - i0 + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	var colors := PackedColorArray()
	var fine_cells := {} # ô 80 m -> [đỉnh, pháp tuyến, màu, chỉ số] của mặt 1,25 m
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			verts.append(Vector3(x0 + i * step, focus_h[j * nx + i], -(z_top - j * step)))
			colors.append(Color(float(focus_sand[j * nx + i]), fine_mask(x0 + i * step, -(z_top - j * step), 0) / 255.0, 1.0 if in_fine_box(x0 + i * step, -(z_top - j * step)) else 0.0, 1))
			var dx := (_bh(i + 1, j) - _bh(i - 1, j)) / (2.0 * step)
			var dz := (_bh(i, j + 1) - _bh(i, j - 1)) / (2.0 * step)
			normals.append(Vector3(-dx, 1.0, -dz).normalized())
	for j in range(j1 - j0):
		for i in range(i1 - i0):
			var a := j * cols + i
			var b := a + 1
			var c := a + cols
			var d := c + 1
			var cell := (j0 + j) * nx + i0 + i
			if _wet.has(cell):
				for part in _cut_cell(i0 + i, j0 + j, lakes[_wet[cell]]):
					for q in range(0, part.size(), 3):
						# Bờ dùng pháp tuyến mặt đất gốc của tam giác cho liền màu với ô bên cạnh.
						var nm := -(part[q + 1] - part[q]).cross(part[q + 2] - part[q]).normalized()
						for v in 3:
							indices.append(verts.size())
							verts.append(part[q + v])
							normals.append(nm)
							colors.append(Color(0, 0, 0, 1))
							faces.append(part[q + v])
				continue
			if pit.z > 0.0 and Vector2(verts[a].x + step * 0.5 - pit.x, verts[a].z + step * 0.5 - pit.y).length() < pit.z + step * 0.75:
				_pit_cell([verts[a], verts[b], verts[c], verts[d]], verts, normals, colors, indices, faces)
				continue
			var patch := _patch_at(i0 + i, j0 + j)
			if patch != null:
				var key := Vector2i((i0 + i) / FINE_CHUNK, (j0 + j) / FINE_CHUNK)
				if not fine_cells.has(key):
					fine_cells[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
				var fc: Array = fine_cells[key]
				_fine_cell(patch, i0 + i, j0 + j, fc[0], fc[1], fc[2], fc[3], faces)
				fc[4].append_array([a, b, c, b, d, c])
				if patch.holes.is_empty() or _holes_in(patch, Rect2(verts[a].x, verts[a].z, step, step)).is_empty():
					fc[5].append_array([a, b, c, b, d, c]) # ô có hố không đổ bóng lưới thô, để nắng xuống được đáy hố
				continue
			if maxf(maxf(verts[a].y, verts[b].y), maxf(verts[c].y, verts[d].y)) <= SEA_FLOOR + 0.01:
				continue # biển sâu: không cần đáy
			indices.append_array([a, b, c, b, d, c])
			faces.append_array([verts[a], verts[b], verts[c], verts[b], verts[d], verts[c]])
	if indices.is_empty():
		return
	_add_mesh("Focus_%d_%d" % [i0 / FOCUS_CHUNK, j0 / FOCUS_CHUNK], verts, normals, indices, faces, colors)
	for key: Vector2i in fine_cells:
		_add_fine_mesh(key, fine_cells[key], verts, normals, colors)


## Mặt mịn 1,25 m chia ô 80 m để phần ngoài khung hình không tốn GPU; xa hơn FINE_END vẽ lưới 5 m. Bóng đổ dùng lưới 5 m (16 lần ít tam giác hơn),
## hạ 0,35 m để không tự tối. Va chạm đã nằm trong khối chung của chunk.
func _add_fine_mesh(key: Vector2i, fc: Array, coarse: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = fc[0]
	arrays[Mesh.ARRAY_NORMAL] = fc[1]
	arrays[Mesh.ARRAY_COLOR] = fc[2]
	arrays[Mesh.ARRAY_INDEX] = fc[3]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], MeshLod.of(arrays))
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.name = "Fine_%d_%d" % [key.x, key.y]
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = FINE_END
	add_child(mi)
	var low := PackedVector3Array()
	var far := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	for i: int in fc[4]:
		far[0].append(coarse[i])
		far[1].append(normals[i])
		far[2].append(colors[i])
	for i: int in fc[5]:
		low.append(coarse[i] + Vector3.DOWN * 0.35)
	arrays.fill(null)
	arrays[Mesh.ARRAY_VERTEX] = far[0]
	arrays[Mesh.ARRAY_NORMAL] = far[1]
	arrays[Mesh.ARRAY_COLOR] = far[2]
	var plain := ArrayMesh.new()
	plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	plain.surface_set_material(0, material)
	var fi := MeshInstance3D.new()
	fi.name = "FineFar_%d_%d" % [key.x, key.y]
	fi.mesh = plain
	fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fi.visibility_range_begin = FINE_END
	add_child(fi)
	if low.is_empty():
		return
	var shade := []
	shade.resize(Mesh.ARRAY_MAX)
	shade[Mesh.ARRAY_VERTEX] = low
	var caster := ArrayMesh.new()
	caster.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shade)
	var ci := MeshInstance3D.new()
	ci.name = "FineShade_%d_%d" % [key.x, key.y]
	ci.mesh = caster
	ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(ci)


## Ô chạm hố lòng chảo: giữ phần nằm ngoài vòng tròn, mép khít với thành hố (scripts/xanh_axis.gd dựng lòng hố).
func _pit_cell(q: Array, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, faces: PackedVector3Array) -> void:
	var circle := PackedVector2Array()
	for k in 96:
		circle.append(Vector2(pit.x, pit.y) + Vector2.from_angle(TAU * k / 96.0) * pit.z)
	var square := PackedVector2Array([Vector2(q[0].x, q[0].z), Vector2(q[1].x, q[1].z), Vector2(q[3].x, q[3].z), Vector2(q[2].x, q[2].z)])
	for piece in Geometry2D.clip_polygons(square, circle):
		var idx := Geometry2D.triangulate_polygon(piece)
		for t in range(0, idx.size(), 3):
			var p := [piece[idx[t]], piece[idx[t + 1]], piece[idx[t + 2]]]
			if (p[1] - p[0]).cross(p[2] - p[0]) < 0.0:
				p.reverse()
			for v: Vector2 in p:
				var u: float = (v.x - q[0].x) / (q[1].x - q[0].x)
				var w: float = (v.y - q[0].z) / (q[2].z - q[0].z)
				var h := lerpf(lerpf(q[0].y, q[1].y, u), lerpf(q[2].y, q[3].y, u), w)
				indices.append(verts.size())
				verts.append(Vector3(v.x, h, v.y))
				normals.append(Vector3.UP)
				colors.append(Color(0, 0, 0, 1))
				faces.append(Vector3(v.x, h, v.y))


## Một ô 5 m vẽ bằng lưới 1,25 m.
func _fine_cell(p: FinePatch, i: int, j: int, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, faces: PackedVector3Array) -> void:
	var n := p.sub
	var fx := p.nx
	var s := p.step
	var base := verts.size()
	var k0 := (j - p.j0) * n * fx + (i - p.i0) * n
	var ox := p.x0 + (i - p.i0) * n * s
	var oz := p.z_top - (j - p.j0) * n * s
	var cell := j * int(focus.nx) + i
	for b in n + 1:
		for a in n + 1:
			var k := k0 + b * fx + a
			verts.append(Vector3(ox + a * s, p.h[k] - _sink_at(cell, float(a) / n, float(b) / n), -(oz - b * s)))
			var up := k - fx if k >= fx else k # ô sát mép mảnh mịn
			var down := k + fx if k + fx < p.h.size() else k
			normals.append(Vector3((p.h[maxi(k - 1, 0)] - p.h[mini(k + 1, p.h.size() - 1)]) / (2.0 * s), 1.0, (p.h[up] - p.h[down]) / (2.0 * s)).normalized())
			colors.append(Color(p.m[k * 3 + 1] / 255.0, p.m[k * 3] / 255.0, p.mapped, 1))
	var cuts := _holes_in(p, Rect2(ox, -oz, n * s, n * s))
	for b in n:
		for a in n:
			var v := base + b * (n + 1) + a
			var q := v + n + 1
			if not cuts.is_empty():
				var here := _holes_in(p, Rect2(verts[v].x, verts[v].z, s, s))
				if not here.is_empty():
					_hole_cell(p, here, [v, v + 1, q, q + 1], verts, normals, colors, indices, faces)
					continue
			indices.append_array([v, v + 1, q, v + 1, q + 1, q])
			faces.append_array([verts[v], verts[v + 1], verts[q], verts[v + 1], verts[q + 1], verts[q]])


## Chỉ số các hố của mảnh mịn chạm vào khung (Godot x, z).
func _holes_in(p: FinePatch, box: Rect2) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in p.boxes.size():
		if p.boxes[k].intersects(box):
			out.append(k)
	return out


## Ô 1,25 m chạm hố: cắt từng tam giác theo mép hố, phần còn lại nằm đúng trên mặt cũ.
func _hole_cell(p: FinePatch, holes: PackedInt32Array, ids: Array, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, faces: PackedVector3Array) -> void:
	for tri: Array in [[ids[0], ids[1], ids[2]], [ids[1], ids[3], ids[2]]]:
		var a := verts[tri[0]]
		var b := verts[tri[1]]
		var c := verts[tri[2]]
		var pieces: Array[PackedVector2Array] = [PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])]
		for k in holes:
			var next: Array[PackedVector2Array] = []
			for piece in pieces:
				next.append_array(Geometry2D.clip_polygons(piece, p.holes[k]))
			pieces = next
		var plane := Plane(a, b, c)
		for piece in pieces:
			var idx := Geometry2D.triangulate_polygon(piece)
			for t in range(0, idx.size(), 3):
				var v: Array[Vector2] = [piece[idx[t]], piece[idx[t + 1]], piece[idx[t + 2]]]
				if (v[1] - v[0]).cross(v[2] - v[0]) < 0.0:
					v.reverse()
				for g in v:
					var at := Vector3(g.x, (plane.d - plane.normal.x * g.x - plane.normal.z * g.y) / plane.normal.y, g.y)
					indices.append(verts.size())
					verts.append(at)
					normals.append(normals[tri[0]])
					colors.append(colors[tri[0]])
					faces.append(at)


func _bh(i: int, j: int) -> float:
	var nx := int(focus.nx)
	var src := focus_h if base_h.is_empty() else base_h
	return src[clampi(j, 0, int(focus.nz) - 1) * nx + clampi(i, 0, nx - 1)]


func _fh(i: int, j: int) -> float:
	var nx := int(focus.nx)
	return focus_h[clampi(j, 0, int(focus.nz) - 1) * nx + clampi(i, 0, nx - 1)]


## Vị trí Godot của đỉnh (i, j).
func vertex(i: int, j: int) -> Vector3:
	return Vector3(west + (i + 0.5) * resolution, heights[j * width + i], -(north - (j + 0.5) * resolution))


func _build_chunk(i0: int, j0: int, i1: int, j1: int) -> void:
	# Bỏ khối toàn biển: mặt nước che hết, không cần đáy.
	var any_land := false
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			if land[j * width + i] == 1:
				any_land = true
				break
		if any_land:
			break
	if not any_land:
		return

	var cols := i1 - i0 + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			verts.append(vertex(i, j))
			normals.append(_normal(i, j))
	for j in range(j1 - j0):
		for i in range(i1 - i0):
			var a := j * cols + i
			var b := a + 1
			var c := a + cols
			var d := c + 1
			# Bỏ ô mà cả 4 đỉnh đều là biển.
			var gi := i0 + i
			var gj := j0 + j
			if land[gj * width + gi] + land[gj * width + gi + 1] + land[(gj + 1) * width + gi] + land[(gj + 1) * width + gi + 1] == 0:
				continue
			if _skip.has_point(Vector2i(gi, gj)): # mảnh 5 m thay thế ô này
				continue
			if not _coast_at.is_empty() and _coast_at[gj * width + gi] >= 0: # lưới mịn dọc đường ven biển thay thế
				continue
			if bay != null and bay.owns(verts[a].x + 1.0, verts[a].z + 1.0):
				continue
			if outposts.any(func(o: Outpost) -> bool: return o.cells.has_point(Vector2i(gi, gj))):
				continue
			if maxf(maxf(verts[a].y, verts[b].y), maxf(verts[c].y, verts[d].y)) <= SEA_FLOOR + 0.01:
				continue # biển sâu: không cần đáy
			# Thứ tự theo chiều kim đồng hồ nhìn từ trên (mặt trước của Godot).
			indices.append_array([a, b, c, b, d, c])
			faces.append_array([verts[a], verts[b], verts[c], verts[b], verts[d], verts[c]])
	if indices.is_empty():
		return
	_add_mesh("Chunk_%d_%d" % [i0 / CHUNK, j0 / CHUNK], verts, normals, indices, faces)


func _add_mesh(mesh_name: String, verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, faces: PackedVector3Array, colors := PackedColorArray()) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	if colors.is_empty():
		colors.resize(verts.size())
		colors.fill(Color(0, 0, 0, 1))
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], MeshLod.of(arrays))
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	add_child(mi)

	var body := StaticBody3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	mi.add_child(body)


func _h(i: int, j: int) -> float:
	return heights[clampi(j, 0, height - 1) * width + clampi(i, 0, width - 1)]


func _normal(i: int, j: int) -> Vector3:
	var dx := (_h(i + 1, j) - _h(i - 1, j)) / (2.0 * resolution)
	var dz := (_h(i, j + 1) - _h(i, j - 1)) / (2.0 * resolution) # j tăng = +Z Godot
	return Vector3(-dx, 1.0, -dz).normalized()


## Độ cao mặt lưới đang vẽ tại vị trí Godot (x, z), nội suy đúng theo 2 tam giác của ô.
func height_at(x: float, z: float) -> float:
	if estate != null and estate.has(x, z):
		return estate.height(x, z)
	if not focus.is_empty():
		var step := float(focus.step)
		var fi := (x - float(focus.x0)) / step
		var fj := (float(focus.zTop) + z) / step
		if fi >= 0.0 and fj >= 0.0 and fi < float(focus.nx) - 1.0 and fj < float(focus.nz) - 1.0:
			var i := floori(fi)
			var j := floori(fj)
			var cell := j * int(focus.nx) + i
			if _wet.has(cell):
				var n := int(focus.nx)
				var src := bed_h if lake_level_at(x, z) > -INF else base_h
				return _tri(src[cell], src[cell + 1], src[cell + n], src[cell + n + 1], fi - i, fj - j)
			var patch := _patch_at(i, j)
			if patch != null:
				return _fine_at(patch, i, j, fi - i, fj - j) - _sink_at(cell, fi - i, fj - j)
			return _tri(_fh(i, j), _fh(i + 1, j), _fh(i, j + 1), _fh(i + 1, j + 1), fi - i, fj - j)
	return _coarse_height_at(x, z)


func _tri(ha: float, hb: float, hc: float, hd: float, tx: float, tz: float) -> float:
	if tx + tz <= 1.0:
		return ha + (hb - ha) * tx + (hc - ha) * tz
	return hd + (hc - hd) * (1.0 - tx) + (hb - hd) * (1.0 - tz)


func _coarse_height_at(x: float, z: float) -> float:
	if bay != null and bay.owns(x, z):
		var under := outpost_at(x, z)
		return bay.height(x, z) if under == null else maxf(bay.height(x, z), under.height(x, z))
	for o in outposts:
		if o.has(x, z):
			return o.height(x, z)
	var fi := (x - west) / resolution - 0.5
	var fj := (z + north) / resolution - 0.5
	var i := clampi(floori(fi), 0, width - 2)
	var j := clampi(floori(fj), 0, height - 2)
	var tx := clampf(fi - i, 0.0, 1.0)
	var tz := clampf(fj - j, 0.0, 1.0)
	if not _coast_at.is_empty() and _coast_at[j * width + i] >= 0:
		var a := mini(int(tx * COAST_SUB), COAST_SUB - 1)
		var b := mini(int(tz * COAST_SUB), COAST_SUB - 1)
		var k := _coast_at[j * width + i] * 81 + b * 9 + a
		return _tri(_coast_h[k], _coast_h[k + 1], _coast_h[k + 9], _coast_h[k + 10], tx * COAST_SUB - a, tz * COAST_SUB - b)
	return _tri(_h(i, j), _h(i + 1, j), _h(i, j + 1), _h(i + 1, j + 1), tx, tz)


## Mặt lưới 30 m gốc, bỏ qua phần đã san dọc đường ven biển.
func raw_height_at(x: float, z: float) -> float:
	var fi := clampf((x - west) / resolution - 0.5, 0.0, width - 1.001)
	var fj := clampf((z + north) / resolution - 0.5, 0.0, height - 1.001)
	var i := int(fi)
	var j := int(fj)
	return _tri(_h(i, j), _h(i + 1, j), _h(i, j + 1), _h(i + 1, j + 1), fi - i, fj - j)


## Độ cao DEM gốc (m) tại tọa độ game, null nếu là biển (không có dữ liệu).
## Mặt điểm (x, z Godot) có phải mặt cát bãi Cát Cò không.
## Ô 5 m gần nhất là đất (không phải biển) theo focus.f32; ngoài mảnh coi là đất.
func is_land_at(x: float, z: float) -> bool:
	if focus.is_empty():
		return true
	var i := int(round((x - float(focus.x0)) / float(focus.step)))
	var j := int(round((float(focus.zTop) + z) / float(focus.step)))
	if i < 0 or j < 0 or i >= int(focus.nx) or j >= int(focus.nz):
		return true
	return focus_land[j * int(focus.nx) + i] == 1


func is_sand(x: float, z: float) -> bool:
	if focus.is_empty():
		return false
	var step := float(focus.step)
	var i := roundi((x - float(focus.x0)) / step)
	var j := roundi((float(focus.zTop) + z) / step)
	if i < 0 or j < 0 or i >= int(focus.nx) or j >= int(focus.nz):
		return false
	return focus_sand[j * int(focus.nx) + i] == 1


func dem_meters_at_game(gx: float, gz: float) -> Variant:
	var i := floori((gx - west) / resolution)
	var j := floori((north - gz) / resolution)
	if i < 0 or j < 0 or i >= width or j >= height or land[j * width + i] == 0:
		return null
	return heights[j * width + i]
