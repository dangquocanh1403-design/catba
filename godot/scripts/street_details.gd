class_name StreetDetails
extends Node3D
## Chi tiết phố TRANG TRÍ (không phải dữ liệu): OSM ở đây hầu như không gắn thẻ vỉa hè, không có vị trí xe đỗ
## hay biển quảng cáo. Mọi thứ trong file này là họa tiết đặt theo quy tắc, chỉ trong khu có nhà:
## - Vỉa hè: tô phẳng cùng mặt đường (tools/bake-roads.mjs -> sidewalks.png, road_paint.gdshaderinc), không ở đây.
## - Ô tô đỗ sát mép đường, xe máy dựng thành cụm trên vỉa hè trước nhà.
## - Biển quảng cáo trên cột dọc đường trục, hình vẽ chung chung, không có nhãn hiệu thật.
## Dựa vào tim đường + cao độ mặt đường (road_profiles.json) và trường khoảng cách đường (roads.png).

const SIDEWALK_ROADS := ["primary", "secondary", "tertiary", "secondary_link", "residential", "unclassified", "living_street"]
## Người chơi yêu cầu (30/12/2026) bỏ hết xe mô hình đỗ ngoài đường. Xe trên phố giờ là xe lái được (scripts/fleet.gd) và xe chạy (scripts/traffic.gd).
## Danh sách chỗ đỗ vẫn tính như cũ để cây cối, đồ đạc rải theo cùng bộ số ngẫu nhiên không đổi chỗ; đặt true để xem lại.
const MODELS := false
const CAR_SLOT := 6.5 # m mỗi chỗ đỗ
const BOARD_SPACING := 150.0 # m giữa hai biển quảng cáo dọc một đường trục

var terrain: IslandTerrain
var car_count := 0
var bike_count := 0
var board_count := 0

var _img: Image
var _side_img: Image
var _meta := {}
var _houses := {} # ô 3 m có nhà (Vector2i theo tọa độ Godot)
var _mouths := PackedVector2Array() # miệng lối đi bộ
var _urban := {} # ô 24 m có nhà ở gần


func build(layers: Dictionary, car_mat: Material, board_mat: Material, metal_mat: Material) -> void:
	for r: Dictionary in layers.roads: # hai đầu mọi lối đi bộ: không đỗ xe chắn miệng lối
		if r.kind == "path":
			for p: Array in [r.points[0], r.points[-1]]:
				_mouths.append(Vector2(p[0], -float(p[1])))
	_meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/roads_tex.json"))
	var profiles := {}
	if _meta.get("profilesFile") != null and FileAccess.file_exists("res://data/" + str(_meta.profilesFile)):
		profiles = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + str(_meta.profilesFile)))
	var tex: Texture2D = load("res://data/roads.png")
	_img = tex.get_image()
	if _img.is_compressed():
		_img.decompress()
	_index_houses(layers.buildings)
	if _meta.get("sidewalksFile") != null and ResourceLoader.exists("res://data/" + str(_meta.sidewalksFile)):
		_side_img = (load("res://data/" + str(_meta.sidewalksFile)) as Texture2D).get_image()
		if _side_img.is_compressed():
			_side_img.decompress()

	var cars: Array = [] # [Transform3D, Color, kiểu]
	var bikes: Array = [] # [Transform3D, Color]
	var boards: Array = [] # [Transform3D, seed]
	var rng := RandomNumberGenerator.new()
	for r in layers.roads:
		if not profiles.has(r.id):
			continue
		var main: bool = r.kind == "main"
		if not main and not SIDEWALK_ROADS.has(str(r.highway)):
			continue
		var line := PackedVector2Array()
		var hs := PackedFloat32Array()
		for p in profiles[r.id]:
			line.append(Vector2(p[0], -float(p[1])))
			hs.append(NAN if p[2] == null else float(p[2]))
		if line.size() < 2:
			continue
		rng.seed = hash(r.id)
		var e0 := float(r.width) * 0.5
		var sw := 2.0 if main else 1.5
		var nrms := _miter_normals(line)
		for side in [1.0, -1.0]:
			_sidewalk_side(line, hs, nrms, side, e0, sw, bikes, rng)
			# Xe đỗ một bên (bên phải), chỉ ở đường đủ rộng để vẫn còn hai làn trống (hoặc đường một chiều).
			var two: bool = r.get("twoWay", true)
			if side > 0.0 and float(r.width) >= (7.5 if two else 5.5):
				_park_cars(line, hs, side, e0, sw, main, cars, rng)
		if main:
			_place_boards(line, e0 + sw, boards, rng)

	_build_cars(cars, car_mat)
	# Hàng xe máy mép sân quay xe Cát Cò (theo video, TRANG TRÍ).
	if FileAccess.file_exists("res://data/cat_co_buildings.json"):
		var row: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cat_co_buildings.json")).bikes
		var a := Vector2(row.from[0], -float(row.from[1]))
		var b := Vector2(row.to[0], -float(row.to[1]))
		for k in int(row.count):
			var p := a.lerp(b, float(k) / (float(row.count) - 1.0))
			var n := (b - a).normalized().orthogonal()
			bikes.append([Transform3D(Basis(Vector3.UP, atan2(n.x, n.y) + rng.randf_range(-0.1, 0.1)), Vector3(p.x, maxf(terrain.height_at(p.x, p.y), 14.52), p.y)), _bike_color(rng)])
	_build_bikes(bikes, car_mat)
	_build_boards(boards, board_mat, metal_mat)


# ---------------------------------------------------------------- tra cứu

func _sdf(p: Vector2) -> float:
	# Khoảng cách có dấu tới mép đường gần nhất (m, âm = trong lòng đường), chặn ở ±range.
	var res := float(_meta.resolution)
	var u := int((p.x - float(_meta.west)) / res)
	var v := int((float(_meta.north) + p.y) / res) # p.y là z Godot = -Bắc
	if u < 0 or v < 0 or u >= _img.get_width() or v >= _img.get_height():
		return float(_meta.range)
	return (_img.get_pixel(u, v).r - 0.5) * 2.0 * float(_meta.range)


func _side(p: Vector2) -> float:
	# Khoảng cách có dấu tới mép dải vỉa hè (âm = trên vỉa hè); không có ảnh thì coi như không có vỉa hè.
	if _side_img == null:
		return float(_meta.range)
	var res := float(_meta.resolution)
	var u := int((p.x - float(_meta.west)) / res)
	var v := int((float(_meta.north) + p.y) / res)
	if u < 0 or v < 0 or u >= _side_img.get_width() or v >= _side_img.get_height():
		return float(_meta.range)
	return (_side_img.get_pixel(u, v).r - 0.5) * 2.0 * float(_meta.range)


func _house(p: Vector2) -> bool:
	return _houses.has(Vector2i(floori(p.x / 3.0), floori(p.y / 3.0)))


func _is_urban(p: Vector2) -> bool:
	return _urban.has(Vector2i(floori(p.x / 24.0), floori(p.y / 24.0)))


func _wet(p: Vector2) -> bool:
	return terrain.lake_level_at(p.x, p.y) > -INF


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
			for x in range(floori(lo.x / 3.0), floori(hi.x / 3.0) + 1):
				for z in range(floori(lo.y / 3.0), floori(hi.y / 3.0) + 1):
					_houses[Vector2i(x, z)] = true
			var c := (lo + hi) * 0.5
			var cell := Vector2i(floori(c.x / 24.0), floori(c.y / 24.0))
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					_urban[cell + Vector2i(dx, dz)] = true


func _miter_normals(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := line.size()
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
		var miter := 1.0 / maxf(nrm.dot(Vector2(-d_out.y, d_out.x)), 0.6)
		out.append(nrm * miter)
	return out


# ---------------------------------------------------------------- vỉa hè

func _sidewalk_side(line: PackedVector2Array, hs: PackedFloat32Array, nrms: PackedVector2Array, side: float, e0: float, sw: float, bikes: Array, rng: RandomNumberGenerator) -> void:
	# Vỉa hè giờ là mặt phẳng tô chung với mặt đường (sidewalks.png). Ở đây chỉ đặt cụm xe máy lên vỉa hè
	# trước nhà, cao độ đúng mặt đường.
	for i in line.size() - 1:
		if is_nan(hs[i]) or is_nan(hs[i + 1]):
			continue
		var mid := (line[i] + line[i + 1]) * 0.5
		var nm := ((nrms[i] + nrms[i + 1]) * 0.5 * side).normalized()
		var spot := mid + nm * (e0 + sw * 0.55)
		if _side(spot) > -0.15 or not _house(mid + nm * (e0 + sw + 2.0)) or rng.randf() > 0.12:
			continue
		var dir := (line[i + 1] - line[i]).normalized()
		var count := rng.randi_range(2, 4)
		var ok := true
		for k in [0, count - 1]:
			if _side(spot + dir * (float(k) - (count - 1) * 0.5) * 0.85) > -0.15:
				ok = false
		if not ok:
			continue
		var h := (hs[i] + hs[i + 1]) * 0.5
		var yaw := atan2(-nm.x, -nm.y) # đầu xe quay ra đường
		for k in count:
			var p := spot + dir * (float(k) - (count - 1) * 0.5) * 0.85
			var basis := Basis(Vector3.UP, yaw + rng.randf_range(-0.12, 0.12))
			var bike := [Transform3D(basis, Vector3(p.x, h, p.y)), _bike_color(rng)]
			if not Neighbourhood.kept_out(p):
				bikes.append(bike)


# ---------------------------------------------------------------- ô tô đỗ

func _park_cars(line: PackedVector2Array, hs: PackedFloat32Array, side: float, e0: float, sw: float, main: bool, cars: Array, rng: RandomNumberGenerator) -> void:
	var along := 0.0
	var next := CAR_SLOT
	var chance := 0.13
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var len := a.distance_to(b)
		if len < 0.05 or is_nan(hs[i]) or is_nan(hs[i + 1]):
			along += len
			continue
		var dir := (b - a) / len
		var nrm := Vector2(-dir.y, dir.x) * side
		while next <= along + len:
			var t := (next - along) / len
			next += CAR_SLOT
			if rng.randf() > chance:
				continue
			var c := a.lerp(b, t)
			# Không đỗ ở ngã ba: vỉa hè hai đầu xe phải chỉ giáp đường này; phải có nhà quanh đó.
			var probe := e0 + sw * 0.5
			if not _is_urban(c) or _sdf(c + dir * 3.5 + nrm * probe) < sw * 0.5 - 0.5 or _sdf(c - dir * 3.5 + nrm * probe) < sw * 0.5 - 0.5:
				continue
			var p := c + nrm * (e0 - 1.05)
			if XanhFeatures.near_plaza(p) or _sdf(p) > -0.6 or _wet(p) or XanhFeatures.in_road_gap(p.x, p.y):
				continue
			var clear := true
			for m in _mouths:
				var off := m - p
				if absf(off.dot(dir)) < 3.6 and absf(off.dot(nrm)) < 6.0:
					clear = false
					break
			if not clear:
				continue
			var h := lerpf(hs[i], hs[i + 1], t)
			var fwd := dir # đỗ bên phải, đầu xe theo chiều đi
			var yaw := atan2(fwd.x, fwd.y)
			var basis := Basis(Vector3.UP, yaw)
			cars.append([Transform3D(basis, Vector3(p.x, h, p.y)), _car_color(rng), rng.randi_range(0, 2)])
		along += len


func _car_color(rng: RandomNumberGenerator) -> Color:
	var r := rng.randf()
	if r < 0.32:
		return Color(0.93, 0.93, 0.92) # trắng
	if r < 0.50:
		return Color(0.70, 0.72, 0.74) # bạc
	if r < 0.63:
		return Color(0.12, 0.12, 0.13) # đen
	if r < 0.72:
		return Color(0.40, 0.42, 0.45) # xám
	if r < 0.81:
		return Color(0.70, 0.10, 0.12) # đỏ
	if r < 0.90:
		return Color(0.14, 0.30, 0.62) # xanh
	return [Color(0.95, 0.75, 0.20), Color(0.85, 0.85, 0.55), Color(0.30, 0.55, 0.45)][rng.randi_range(0, 2)]


func _bike_color(rng: RandomNumberGenerator) -> Color:
	return [Color(0.92, 0.92, 0.9), Color(0.1, 0.1, 0.12), Color(0.75, 0.12, 0.12), Color(0.2, 0.35, 0.7), Color(0.55, 0.57, 0.6), Color(0.95, 0.6, 0.7)][rng.randi_range(0, 5)]


# ---------------------------------------------------------------- biển quảng cáo

func _place_boards(line: PackedVector2Array, off: float, boards: Array, rng: RandomNumberGenerator) -> void:
	var along := 0.0
	var next := BOARD_SPACING * rng.randf_range(0.3, 1.0)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var len := a.distance_to(b)
		if len < 0.05:
			continue
		var dir := (b - a) / len
		var nrm := Vector2(-dir.y, dir.x)
		while next <= along + len:
			var c := a.lerp(b, (next - along) / len)
			next += BOARD_SPACING * rng.randf_range(0.8, 1.2)
			side = -side
			var p := c + nrm * side * (off + 3.0)
			var clear := not _house(p) and not _house(p + dir * 3.0) and not _house(p - dir * 3.0) and not _wet(p)
			if not clear or XanhFeatures.near_plaza(p) or XanhFeatures.keep_clear(p.x, p.y) or XanhFeatures.in_road_gap(p.x, p.y) or _sdf(p) < 3.0 or _sdf(p + dir * 3.0) < 2.5 or _sdf(p - dir * 3.0) < 2.5:
				continue
			var g := minf(terrain.height_at(p.x + dir.x * 2.5, p.y + dir.y * 2.5), terrain.height_at(p.x - dir.x * 2.5, p.y - dir.y * 2.5))
			# Mặt biển quay về phía đường (trục -Z cục bộ của biển hướng ra đường).
			var face := -nrm * side
			var basis := Basis(Vector3.UP, atan2(-face.x, -face.y))
			boards.append([Transform3D(basis, Vector3(p.x, g, p.y)), rng.randf()])
		along += len


# ---------------------------------------------------------------- hình khối

func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var corners := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z)]
	_hexa(st, corners, col)


## Khối 6 mặt từ 8 đỉnh (0-3 mặt sau z-, 4-7 mặt trước z+, thứ tự dưới-trái, dưới-phải, trên-phải, trên-trái).
func _hexa(st: SurfaceTool, v: Array, col: Color, top_col := Color(-1, 0, 0)) -> void:
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]
	for fi in faces.size():
		var f: Array = faces[fi]
		var a: Vector3 = v[f[0]]
		var b: Vector3 = v[f[1]]
		var c: Vector3 = v[f[2]]
		var d: Vector3 = v[f[3]]
		var n := (b - a).cross(c - a).normalized()
		if n == Vector3.ZERO:
			n = (c - a).cross(d - a).normalized()
		st.set_color(top_col if fi == 4 and top_col.r >= 0.0 else col)
		# Godot: mặt trước theo chiều kim đồng hồ -> đảo thứ tự so với pháp tuyến tính theo tay phải.
		for p in [a, c, b, a, d, c]:
			st.set_normal(n)
			st.add_vertex(p)


func _car_mesh(kind: int, near := true) -> ArrayMesh:
	# Trục +Z là đầu xe. Kích thước kiểu xe con phổ biến (ước lượng, không phải mẫu xe thật).
	# Thân xe là các mặt cắt ngang nối dọc theo chiều dài: nắp ca-pô, kính nghiêng, mui cong, cốp; bánh xe tròn có vành.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := Color(1, 1, 1, 1)
	var glass := Color(0.12, 0.16, 0.22, 0)
	var tyre := Color(0.06, 0.06, 0.06, 0)
	var trim := Color(0.09, 0.09, 0.10, 0)
	var rim := Color(0.62, 0.63, 0.65, 0)
	var L: float = [4.3, 4.6, 3.6][kind]
	var W: float = [1.78, 1.86, 1.65][kind] * 0.5
	# [z theo phần chiều dài, nửa bề ngang, cao vai xe]: từ đuôi tới mũi.
	var body: Array = [
		[[-0.5, 0.84, 0.86], [-0.47, 0.94, 0.96], [-0.36, 1.0, 1.0], [-0.1, 1.0, 0.98], [0.2, 1.0, 0.95], [0.36, 0.98, 0.86], [0.46, 0.92, 0.76], [0.5, 0.80, 0.66]],
		[[-0.5, 0.88, 1.02], [-0.48, 0.96, 1.10], [-0.36, 1.0, 1.12], [-0.1, 1.0, 1.10], [0.2, 1.0, 1.08], [0.38, 0.98, 1.02], [0.47, 0.93, 0.92], [0.5, 0.84, 0.80]],
		[[-0.5, 0.86, 0.96], [-0.48, 0.95, 1.02], [-0.34, 1.0, 1.03], [-0.1, 1.0, 1.0], [0.24, 1.0, 0.96], [0.38, 0.97, 0.88], [0.47, 0.90, 0.78], [0.5, 0.80, 0.68]]][kind]
	var ring := func(q: Array) -> Array:
		var z: float = q[0] * L
		var w: float = q[1] * W
		var h: float = q[2]
		var y0 := 0.24 if absf(q[0]) < 0.46 else 0.32
		return [Vector3(-w * 0.90, y0, z), Vector3(-w, y0 + 0.18, z), Vector3(-w, h - 0.20, z), Vector3(-w * 0.95, h - 0.04, z), Vector3(-w * 0.80, h, z),
			Vector3(w * 0.80, h, z), Vector3(w * 0.95, h - 0.04, z), Vector3(w, h - 0.20, z), Vector3(w, y0 + 0.18, z), Vector3(w * 0.90, y0, z)]
	for i in body.size() - 1:
		var r0: Array = ring.call(body[i])
		var r1: Array = ring.call(body[i + 1])
		var mid := Vector3(0, 0.6, (r0[0].z + r1[0].z) * 0.5)
		for k in r0.size() - 1:
			_face_out(st, [r0[k], r0[k + 1], r1[k + 1], r1[k]], mid, trim if k == 0 or k == 8 else paint)
	for end in [0, body.size() - 1]: # mặt đuôi và mặt mũi
		var r: Array = ring.call(body[end])
		var sgn := -1.0 if end == 0 else 1.0
		var inner := Vector3(0, 0.6, r[0].z - sgn)
		_face_out(st, [r[1], r[2], r[7], r[8]], inner, paint)
		_face_out(st, [r[2], r[3], r[6], r[7]], inner, paint)
		_face_out(st, [r[3], r[4], r[5], r[6]], inner, paint)
		_face_out(st, [r[0], r[1], r[8], r[9]], inner, trim)
		var z: float = r[0].z + sgn * 0.02
		_box(st, Vector3(0, 0.47, z), Vector3(W * 1.1, 0.14, 0.03), trim) # lưới tản nhiệt, cản sau
		_box(st, Vector3(0, 0.66 if end == 0 else 0.56, z + sgn * 0.01), Vector3(0.42, 0.11, 0.02), Color(0.85, 0.85, 0.83, 0)) # biển số trắng, không số
	# Cabin: [z chân, z mui, nửa ngang chân, nửa ngang mui, cao mui].
	var cab: Array = [[-1.55, 1.05, -0.92, 0.18, 1.45], [-2.12, 1.22, -1.86, 0.42, 1.76], [-1.62, 1.02, -1.30, 0.28, 1.52]][kind]
	var y0: float = [0.97, 1.09, 1.0][kind]
	var bw := W * 0.90
	var tw := W * 0.70
	var ct: float = cab[4]
	var base := [Vector3(-bw, y0, cab[0]), Vector3(bw, y0, cab[0]), Vector3(bw, y0 - 0.03, cab[1]), Vector3(-bw, y0 - 0.03, cab[1])]
	var roof := [Vector3(-tw, ct - 0.05, cab[2]), Vector3(tw, ct - 0.05, cab[2]), Vector3(tw, ct - 0.05, cab[3]), Vector3(-tw, ct - 0.05, cab[3])]
	var c := Vector3(0, y0 + 0.1, (float(cab[0]) + float(cab[1])) * 0.5)
	for i in 4:
		var j := (i + 1) % 4
		_face_out(st, [base[i], base[j], roof[j], roof[i]], c, paint) # khung cửa sơn
		# Ô kính lùi vào trong khung, nhô 1 cm. Hai bên hông: chia hai cửa bằng trụ giữa.
		var n: Vector3 = (base[j] - base[i]).cross(roof[i] - base[i]).normalized()
		if n.dot((base[i] + roof[j]) * 0.5 - c) < 0.0:
			n = -n
		var spans := [[0.06, 0.94]] if i % 2 == 0 else [[0.09, 0.48], [0.53, 0.91]]
		for sp in spans:
			var p := func(u: float, v: float) -> Vector3:
				return base[i].lerp(base[j], u).lerp(roof[i].lerp(roof[j], u), v) + n * 0.012
			_face_out(st, [p.call(sp[0], 0.12), p.call(sp[1], 0.12), p.call(sp[1], 0.90), p.call(sp[0], 0.90)], c, glass)
	var crown := [Vector3(-tw * 0.8, ct, cab[2] + 0.15), Vector3(tw * 0.8, ct, cab[2] + 0.15), Vector3(tw * 0.8, ct, cab[3] - 0.15), Vector3(-tw * 0.8, ct, cab[3] - 0.15)]
	for i in 4:
		_face_out(st, [roof[i], roof[(i + 1) % 4], crown[(i + 1) % 4], crown[i]], c, paint)
	_face_out(st, crown, c, paint)
	if not near:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_box(st, Vector3(sx * (W - 0.10), 0.32, sz * (L * 0.5 - [0.80, 0.86, 0.66][kind])), Vector3(0.24, 0.60, 0.60), tyre)
		st.index()
		return st.commit()
	var hr: float = body[body.size() - 2][2]
	var hb: float = body[1][2]
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(sx * W * 0.68, hr - 0.15, L * 0.485), Vector3(0.40, 0.12, 0.12), Color(0.95, 0.95, 0.85, 0)) # đèn pha
		_box(st, Vector3(sx * W * 0.76, hb - 0.16, -L * 0.488), Vector3(0.28, 0.15, 0.08), Color(0.85, 0.08, 0.06, 0)) # đèn hậu
		_box(st, Vector3(sx * (W + 0.09), y0 + 0.06, float(cab[1]) - 0.35), Vector3(0.18, 0.13, 0.10), paint) # gương
		_box(st, Vector3(sx * W * 0.985, 0.30, 0.0), Vector3(0.06, 0.10, L * 0.46), trim) # bậu cửa
		for sz: float in [-1.0, 1.0]:
			var hub := Vector3(sx * (W - 0.10), 0.32, sz * (L * 0.5 - [0.80, 0.86, 0.66][kind]))
			var side := Vector3(sx, 0, 0)
			const N := 14
			for k in N:
				var a0 := TAU * k / N
				var a1 := TAU * (k + 1) / N
				var e0 := Vector3(0, sin(a0), cos(a0))
				var e1 := Vector3(0, sin(a1), cos(a1))
				var o := hub + side * 0.115
				_face_out(st, [hub + e0 * 0.32 - side * 0.12, hub + e1 * 0.32 - side * 0.12, o + e1 * 0.32, o + e0 * 0.32], hub, tyre)
				_face_out(st, [o + e0 * 0.32, o + e1 * 0.32, o + e1 * 0.21, o + e0 * 0.21], hub, tyre)
				_face_out(st, [o + e0 * 0.21, o + e1 * 0.21, o + e1 * 0.05 - side * 0.03, o + e0 * 0.05 - side * 0.03], hub, rim if k % 3 != 2 else trim)
				if e0.y + e1.y > -0.3: # hốc bánh tối trên thân xe
					_face_out(st, [hub + e0 * 0.32 + side * 0.104, hub + e1 * 0.32 + side * 0.104, hub + e1 * 0.39 + side * 0.104, hub + e0 * 0.39 + side * 0.104], hub, trim)
	st.index()
	return st.commit()


## Mặt bốn cạnh có mặt trước quay ra xa điểm `inside` (Godot: mặt trước theo chiều kim đồng hồ).
func _face_out(st: SurfaceTool, v: Array, inside: Vector3, col: Color) -> void:
	var p: PackedVector3Array = PackedVector3Array(v)
	var n := (p[2] - p[0]).cross(p[3] - p[1]).normalized()
	var mid := (p[0] + p[1] + p[2] + p[3]) * 0.25
	var order := [0, 2, 1, 0, 3, 2]
	if n.dot(mid - inside) < 0.0:
		n = -n
		order = [0, 1, 2, 0, 2, 3]
	for i in order:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p[i])


func _bike_mesh() -> ArrayMesh:
	# Xe máy tay ga dựng chân chống, trục +Z là đầu xe.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := Color(1, 1, 1, 1)
	var tyre := Color(0.06, 0.06, 0.06, 0)
	var seat := Color(0.1, 0.09, 0.08, 0)
	var metal := Color(0.5, 0.5, 0.52, 0)
	for z in [-0.62, 0.62]:
		_box(st, Vector3(0, 0.27, z), Vector3(0.1, 0.54, 0.36), tyre)
		_box(st, Vector3(0, 0.27, z), Vector3(0.1, 0.36, 0.54), tyre)
	_box(st, Vector3(0, 0.5, -0.2), Vector3(0.36, 0.42, 0.95), paint) # thân sau
	_box(st, Vector3(0, 0.36, 0.25), Vector3(0.3, 0.12, 0.5), paint) # sàn để chân
	_box(st, Vector3(0, 0.62, 0.55), Vector3(0.34, 0.6, 0.16), paint) # yếm trước
	_box(st, Vector3(0, 0.77, -0.25), Vector3(0.32, 0.1, 0.7), seat) # yên
	_box(st, Vector3(0, 1.0, 0.6), Vector3(0.62, 0.06, 0.06), metal) # ghi đông
	_box(st, Vector3(0, 0.9, 0.64), Vector3(0.18, 0.16, 0.1), paint) # đầu đèn
	st.index()
	return st.commit()


func _board_mesh(board_mat: Material, metal_mat: Material) -> ArrayMesh:
	# Biển 6 x 3 m trên hai cột, đáy biển cao 4 m. Mặt hình quay về -Z cục bộ.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grey := Color(0.45, 0.47, 0.5)
	for x in [-1.8, 1.8]:
		_box(st, Vector3(x, 2.4, 0.25), Vector3(0.28, 6.0, 0.28), grey)
	_box(st, Vector3(0, 5.5, 0.12), Vector3(6.3, 3.3, 0.22), grey) # khung + mặt sau
	_box(st, Vector3(0, 3.95, -0.2), Vector3(6.0, 0.06, 0.5), grey) # sàn thao tác
	for x in [-2.0, 0.0, 2.0]:
		_box(st, Vector3(x, 7.25, -0.45), Vector3(0.12, 0.12, 0.7), grey) # tay đèn rọi
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, metal_mat)
	# Mặt hình quảng cáo.
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := -0.005
	var pts := [Vector3(-3.0, 7.0, z), Vector3(3.0, 7.0, z), Vector3(3.0, 4.0, z), Vector3(-3.0, 4.0, z)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	# Nhìn từ -Z: (-3,7) ở bên phải người xem -> đảo u để hình không bị ngược.
	for k in [0, 2, 1, 0, 3, 2]:
		face.set_normal(Vector3(0, 0, -1))
		face.set_uv(Vector2(1.0 - uvs[k].x, uvs[k].y))
		face.add_vertex(pts[k])
	face.index()
	face.commit(mesh)
	mesh.surface_set_material(1, board_mat)
	return mesh


func _build_cars(cars: Array, mat: Material) -> void:
	car_count = cars.size() if MODELS else 0
	if car_count == 0:
		return
	var body := StaticBody3D.new()
	body.name = "ParkedCarColliders"
	add_child(body)
	for kind in 3:
		var list := cars.filter(func(c): return c[2] == kind)
		if list.is_empty():
			continue
		var cells := {} # ô 90 m
		for c in list:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.8, 1.4, [4.3, 4.6, 3.6][kind])
			shape.shape = box
			shape.transform = c[0].translated_local(Vector3(0, 0.75, 0))
			body.add_child(shape)
			c.append({"tough": 4.5, "mass": 1200.0, "carry": 0.45, "box": box, "center": Vector3(0, 0.75, 0), "at": c[0], "pics": []})
			Smash.breakable(shape, c[-1])
			var key := Vector2i(floori(c[0].origin.x / 90.0), floori(c[0].origin.z / 90.0))
			if not cells.has(key):
				cells[key] = []
			cells[key].append(c)
		for lod in 2: # gần: bánh tròn, đèn, gương; xa: bản gọn
			var mesh := _car_mesh(kind, lod == 0)
			mesh.surface_set_material(0, mat)
			for key in cells:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = mesh
				mm.instance_count = cells[key].size()
				for i in mm.instance_count:
					mm.set_instance_transform(i, cells[key][i][0])
					mm.set_instance_custom_data(i, cells[key][i][1])
					cells[key][i][-1].pics.append([mm, i, null, lod == 0])
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "ParkedCars%d_%d_%d_lod%d" % [kind, key.x, key.y, lod]
				mmi.multimesh = mm
				mmi.visibility_range_begin = 0.0 if lod == 0 else 75.0
				mmi.visibility_range_end = 75.0 if lod == 0 else 600.0
				add_child(mmi)


func _build_bikes(bikes: Array, mat: Material) -> void:
	bike_count = bikes.size() if MODELS else 0
	if bike_count == 0:
		return
	var mesh := _bike_mesh()
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = bike_count
	for i in bike_count:
		mm.set_instance_transform(i, bikes[i][0])
		mm.set_instance_custom_data(i, bikes[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ParkedBikes"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 300.0
	add_child(mmi)


func _build_boards(boards: Array, board_mat: Material, metal_mat: Material) -> void:
	board_count = boards.size()
	if board_count == 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _board_mesh(board_mat, metal_mat)
	mm.instance_count = board_count
	var body := StaticBody3D.new()
	body.name = "BillboardColliders"
	add_child(body)
	for i in board_count:
		mm.set_instance_transform(i, boards[i][0])
		mm.set_instance_custom_data(i, Color(boards[i][1], 0, 0, 0))
		for x in [-1.8, 1.8]:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.3, 6.0, 0.3)
			shape.shape = box
			shape.transform = boards[i][0].translated_local(Vector3(x, 2.4, 0.25))
			body.add_child(shape)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Billboards"
	mmi.multimesh = mm
	mmi.visibility_range_end = 1500.0
	add_child(mmi)
