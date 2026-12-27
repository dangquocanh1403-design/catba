class_name Buildings
extends Node3D
## Nhà trong khu chi tiết, dựng từ footprint thật (data/focus_layers.json).
##
## Footprint giữ nguyên tọa độ. Chiều cao: heightMeters hoặc số tầng OSM (VERIFIED) nếu có; còn lại là khối mặc
## định theo loại nhà, giống getBuildingRenderHeight của bản web (ESTIMATED, dữ liệu ghi heightStatus UNKNOWN).
## Chân tường kéo xuống dưới mặt đất để nhà không lơ lửng trên sườn dốc. Lỗ trong (sân trong) chưa dựng.

const CHUNK := 250.0
const FLOOR := 3.1

var terrain: IslandTerrain
var raised := 0
var buried := 0
var road_dist: Callable # khoảng cách tới mép đường (main.gd): mái hiên, ban công không chìa ra lòng đường
var levels := {} # id -> cao độ nền nhà (data/building_levels.json)
var custom: Array = [] # [nhà, vòng chân, chân tường, nền, đỉnh]: tòa nhà có mặt ngoài riêng (scripts/resort.gd)
var info := {} # id -> Dictionary (để HUD tra nguồn/độ tin cậy)


func build(buildings: Array, wall_material: Material, roof_material: Material) -> void:
	var chunks := {}
	if FileAccess.file_exists("res://data/building_levels.json"):
		levels = JSON.parse_string(FileAccess.get_file_as_string("res://data/building_levels.json")).levels
	_index_polys(buildings)
	for b in buildings:
		if b.get("model", false): # đã có mô hình riêng (scripts/xanh_axis.gd), chỉ giữ chỗ cho cây, đèn, xe tránh
			continue
		for poly in b.polygons:
			var ring: Array = poly[0]
			if ring.size() < 4:
				continue
			var c := Vector2.ZERO
			for p in ring:
				c += Vector2(p[0], p[1])
			c /= ring.size()
			var key := Vector2i(floori(c.x / CHUNK), floori(c.y / CHUNK))
			if not chunks.has(key):
				chunks[key] = [SurfaceTool.new(), SurfaceTool.new()]
				for st0 in chunks[key]:
					st0.begin(Mesh.PRIMITIVE_TRIANGLES)
					st0.set_smooth_group(0xFFFFFFFF) # pháp tuyến phẳng: góc tường sắc, không loang bóng
			_add_building(b, ring, chunks[key][0], chunks[key][1])
		info[b.id] = b
	for key in chunks:
		var mesh := ArrayMesh.new()
		for n in 2:
			var st: SurfaceTool = chunks[key][n]
			st.generate_normals()
			st.index()
			mesh = st.commit(mesh)
		mesh.surface_set_material(0, wall_material)
		mesh.surface_set_material(1, roof_material)
		var mi := MeshInstance3D.new()
		mi.name = "Buildings_%d_%d" % [key.x, key.y]
		mi.mesh = mesh
		mi.visibility_range_end = 4500.0
		add_child(mi)
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = mesh.create_trimesh_shape()
		body.add_child(col)
		mi.add_child(body)
	_build_rooftop_props(wall_material)
	_build_relief()


func _build_rooftop_props(wall_material: Material) -> void:
	var tank := CylinderMesh.new()
	tank.top_radius = 0.55
	tank.bottom_radius = 0.55
	tank.height = 1.3
	tank.radial_segments = 10
	tank.rings = 1
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("c9ccce")
	steel.metallic = 0.8
	steel.roughness = 0.35
	tank.material = steel
	var hut := BoxMesh.new()
	hut.size = Vector3(3.0, 2.6, 3.2)
	var hut_mat := StandardMaterial3D.new()
	hut_mat.albedo_color = Color("d9d5cc")
	hut_mat.roughness = 0.9
	hut.material = hut_mat
	for item in [[tank, tanks, Vector3(0, 0.95, 0), "RoofTanks"], [hut, huts, Vector3(0, 1.3, 0), "RoofHuts"]]:
		var list: Array = item[1]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = item[0]
		mm.instance_count = list.size()
		for i in list.size():
			var t: Transform3D = list[i]
			mm.set_instance_transform(i, t.translated(item[2]))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = item[3]
		mmi.multimesh = mm
		mmi.visibility_range_end = 1200.0
		add_child(mmi)


## Nhà nằm trên sườn núi (để ẩn khi hiển thị, theo yêu cầu người dùng). Ngưỡng là lựa chọn hiển thị, không phải dữ liệu:
## mặt đất tại tâm > 30 m, hoặc > 15 m và dốc > 0,45 (đo ±10 m). Nhà có tên trong OSM luôn giữ.
static func is_hillside(b: Dictionary, t) -> bool:
	if b.get("name") != null and str(b.name) != "":
		return false
	var ring: Array = b.polygons[0][0]
	var cx := 0.0
	var cz := 0.0
	for p in ring:
		cx += float(p[0])
		cz -= float(p[1])
	cx /= ring.size()
	cz /= ring.size()
	var h: float = t.height_at(cx, cz)
	if h > 30.0:
		return true
	if h <= 15.0:
		return false
	var sx := absf(t.height_at(cx + 10.0, cz) - t.height_at(cx - 10.0, cz))
	var sz := absf(t.height_at(cx, cz + 10.0) - t.height_at(cx, cz - 10.0))
	return maxf(sx, sz) / 20.0 > 0.45


static func render_height(b: Dictionary) -> float:
	# Nhà phố Xanh Island: số tầng ƯỚC TÍNH theo quy hoạch chủ đầu tư (tools/xanh-heights.py), không phải số đo.
	if b.has("estLevels"):
		return float(b.estLevels) * FLOOR + PARAPET
	if b.heightMeters != null and float(b.heightMeters) > 0.0:
		return float(b.heightMeters)
	if b.levels != null and float(b.levels) > 0.0:
		return float(b.levels) * FLOOR
	var role := role_of(b)
	if role == "hotel":
		return 12.4
	if role == "commercial" or ["house", "residential", "apartments"].has(b.buildingType):
		return 6.2
	if role == "landmark":
		return 7.5
	if b.buildingType == "ruins":
		return 1.8
	return 5.0


static func height_is_verified(b: Dictionary) -> bool:
	return (b.heightMeters != null and float(b.heightMeters) > 0.0) or (b.levels != null and float(b.levels) > 0.0)


static func role_of(b: Dictionary) -> String:
	if b.tourism in ["hotel", "resort"] or b.buildingType == "hotel":
		return "hotel"
	if b.amenity in ["restaurant", "cafe", "fast_food", "shop", "commercial", "retail"] or b.buildingType in ["commercial", "retail", "office", "hotel"]:
		return "commercial"
	if b.category == "landmark" or b.buildingType in ["school", "hospital", "place_of_worship", "civic"]:
		return "landmark"
	return "residential"


## Kiểu mặt tiền (họa tiết, KHÔNG phải dữ liệu): vai trò theo thẻ OSM thật (tourism/amenity/category),
## kiểu cửa sổ chọn ổn định theo id. Mã gửi cho shader qua UV2.x = vai trò * 4 + kiểu cửa sổ.
const ROLE_CODE := {"residential": 0, "commercial": 1, "hotel": 2, "landmark": 3, "construction": 4, "ruins": 5, "shophouse": 6}
const PARAPET := 0.6 # m gờ tường mái, nằm TRONG chiều cao nhà (không làm nhà cao thêm)


static func style_role(b: Dictionary) -> String:
	if b.has("estLevels"):
		return "shophouse" # dãy nhà phố liền kề Xanh Island, mặt tiền 7,5 m/căn (họa tiết)
	if b.category == "construction" or b.buildingType == "construction":
		return "construction"
	if b.buildingType == "ruins" or b.category == "ruins":
		return "ruins"
	if b.tourism in ["hostel", "guest_house", "apartment"]:
		return "hotel"
	if b.amenity in ["bar", "pub", "nightclub", "karaoke_box"]:
		return "commercial"
	return role_of(b)


static func _rand(b: Dictionary, salt: String) -> float:
	return float(absi(hash(str(b.id) + salt)) % 10007) / 10007.0


## Kiểu tầng trệt nhà phố Xanh: 0 đá xám, 1 gạch đỏ vòm cuốn, 2 vàng đất, 3 hồng (dãy ven biển).
## Các dãy quanh đài phun đọc trực tiếp từ ảnh chụp từ trên cao (cafef.vn, sungroupcatba.vn); vị trí khớp dãy là
## ƯỚC LƯỢNG. Dãy không thấy rõ trong ảnh: chọn ổn định theo id (họa tiết).
const SHOP_THEME := {
	"imagery/esri-vivid-20260108/5": 1, "imagery/esri-vivid-20260108/7": 1,
	"imagery/esri-vivid-20260108/2": 2, "imagery/esri-vivid-20260108/10": 2,
	"imagery/esri-vivid-20260108/12": 0, "imagery/esri-vivid-20260108/11": 0, "imagery/esri-vivid-20260108/29": 0,
	"imagery/esri-vivid-20260108/23": 0, "imagery/esri-vivid-20260108/8": 0, "imagery/esri-vivid-20260108/30": 0,
}
## Dãy có ô tường xám đậm giữa khung trắng (ảnh từ trên cao).
const SHOP_DARK := ["imagery/esri-vivid-20260108/29", "imagery/esri-vivid-20260108/23", "imagery/esri-vivid-20260108/8", "imagery/esri-vivid-20260108/30"]


static func shop_theme(b: Dictionary) -> int:
	if SHOP_THEME.has(str(b.id)):
		return SHOP_THEME[str(b.id)]
	var p: Array = b.polygons[0][0][0]
	if float(p[1]) < -690.0: # các dãy trông ra bãi biển và lối đi dạo gạch
		return 3
	return [0, 0, 1, 2, 3][int(_rand(b, "theme") * 5.0) % 5]


static func style_code(b: Dictionary) -> int:
	var role := style_role(b)
	var ws := int(_rand(b, "w") * 4.0) % 4
	if role == "shophouse":
		return ROLE_CODE[role] * 4 + shop_theme(b)
	if b.has("windowStyle"):
		ws = int(b.windowStyle)
	elif b.has("custom"):
		ws = 2
	elif role == "hotel":
		ws = 2 + ws % 2 # kính liền hoặc ban công kính
	elif role == "residential" and ws == 3:
		ws = 1 # nhà dân: cửa sổ vuông, cửa đi ban công, dải kính
	return ROLE_CODE[role] * 4 + ws


## Màu tường: theo facadeColor nếu dữ liệu có, không thì bảng màu nhà phố ven biển (họa tiết) theo loại nhà.
static func wall_color(b: Dictionary) -> Color:
	if b.facadeColor != null and str(b.facadeColor) != "" and Color.html_is_valid(str(b.facadeColor)):
		return Color.html(str(b.facadeColor))
	# Bảng màu nhà phố HIỆN ĐẠI (họa tiết): trắng, xám nhạt, kem, ghi sẫm; ít màu nhạt pha xám.
	var palette := {
		"hotel": [Color("dedbd4"), Color("cdd3d5"), Color("cfc5b6"), Color("bcc6ca")],
		"commercial": [Color("d6d3cc"), Color("c2c2bd"), Color("b8ad9c"), Color("55595d"), Color("d3c7b1"), Color("a3afb4"), Color("c9a27a")],
		"landmark": [Color("eddba3"), Color("e8d6b8")],
		"residential": [Color("d9d6cf"), Color("cbc6bc"), Color("bfc3c4"), Color("c9bba5"), Color("5f6367"),
			Color("a9b1b4"), Color("d2c6b0"), Color("b9ab97"), Color("c3ccd0"), Color("e0d8c8"), Color("c7b08e"), Color("8f9498")],
		"shophouse": [Color("ecebe6"), Color("e6e3dc"), Color("efece4")], # tường trắng như video thực tế
		"construction": [Color("a9a7a1")],
		"ruins": [Color("8e887c")],
	}
	if style_role(b) == "shophouse" and shop_theme(b) == 0:
		if str(b.id) in SHOP_DARK or _rand(b, "dark") > 0.6:
			return Color("5a5a5c") # khung trắng, ô tường xám đậm
		return Color("b7b2af") # vữa xám nhạt
	var list: Array = palette[style_role(b)]
	return list[int(_rand(b, "c") * list.size()) % list.size()]


const TILE := Color("c06c4c") # ngói đỏ cam (màu mái nhà phố Xanh trong video người dùng gửi)


## Footprint gần chữ nhật (mái hông bốn phía dựng được).
func _boxy(pts: PackedVector2Array) -> bool:
	var axis := Vector2.RIGHT
	var best := 0.0
	for i in pts.size():
		var e := pts[(i + 1) % pts.size()] - pts[i]
		if e.length() > best:
			best = e.length()
			axis = e.normalized()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in pts:
		var q := Vector2(p.dot(axis), p.dot(axis.orthogonal()))
		lo = lo.min(q)
		hi = hi.max(q)
	return absf(_area(pts)) >= 0.85 * (hi.x - lo.x) * (hi.y - lo.y)


## Mái ngói vòng quanh, giữa là sân thượng bê tông có tường bao trắng (kiểu mái thấy trên ảnh từ trên cao).
func _add_court_roof(st: SurfaceTool, pts: PackedVector2Array, top: float, rc: Color) -> bool:
	var run := 3.4
	var rise := 1.7
	var eave := 0.05 if _crowded(pts, 0.7) else 0.5
	var outs := Geometry2D.offset_polygon(pts, eave, Geometry2D.JOIN_MITER)
	var ins := Geometry2D.offset_polygon(pts, -run, Geometry2D.JOIN_MITER)
	if outs.size() != 1 or ins.size() != 1 or outs[0].size() != pts.size() or ins[0].size() != pts.size() or absf(_area(ins[0])) < 30.0:
		return false
	var outer := _match_ring(pts, outs[0])
	var inner := _match_ring(pts, ins[0])
	var tile := rc
	tile.a = 0.5
	var n := pts.size()
	var mid := Vector2.ZERO
	for p in pts:
		mid += p / n
	var eaves := Color("bdb9b0")
	var white := Color("dedbd3")
	var court := PackedVector2Array()
	for i in n:
		court.append(inner[i] + (mid - inner[i]).normalized() * 0.45)
	var v3 := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
	for i in n:
		var j := (i + 1) % n
		var deep: Vector3 = v3.call((pts[i] + pts[j]) * 0.5, top - 20.0)
		var a: Vector3 = v3.call(outer[i], top)
		var b: Vector3 = v3.call(outer[j], top)
		var c: Vector3 = v3.call(inner[j], top + rise)
		var d: Vector3 = v3.call(inner[i], top + rise)
		_tri_out(st, a, b, c, deep, tile)
		_tri_out(st, a, c, d, deep, tile)
		# Mặt dưới phần chìa mái.
		var high := deep + Vector3(0, 60, 0)
		_tri_out(st, a, b, v3.call(pts[j], top), high, eaves)
		_tri_out(st, a, v3.call(pts[j], top), v3.call(pts[i], top), high, eaves)
		# Gờ trắng quanh sân thượng và mặt trong tường bao.
		_tri_out(st, d, c, v3.call(court[j], top + rise), deep, white)
		_tri_out(st, d, v3.call(court[j], top + rise), v3.call(court[i], top + rise), deep, white)
		var back: Vector3 = v3.call(inner[i].lerp(inner[j], 0.5) + (inner[i].lerp(inner[j], 0.5) - mid).normalized() * 5.0, top + 0.8)
		_tri_out(st, v3.call(court[i], top + 0.35), v3.call(court[j], top + 0.35), v3.call(court[j], top + rise), back, white)
		_tri_out(st, v3.call(court[i], top + 0.35), v3.call(court[j], top + rise), v3.call(court[i], top + rise), back, white)
	_add_flat(st, court, top + 0.35, Color("a9a69e"), false)
	return true


## Xếp lại đỉnh của vòng `ring` cho khớp thứ tự đỉnh gần nhất của `pts`.
static func _match_ring(pts: PackedVector2Array, ring: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		var best := ring[0]
		for q in ring:
			if q.distance_squared_to(p) < best.distance_squared_to(p):
				best = q
		out.append(best)
	return out


## Mái dốc 4 phía (mái hông) trên hình chữ nhật bao theo cạnh dài; trả về false nếu footprint không gần chữ nhật.
## Độ dốc ~29°, chìa mái 0,5 m (ESTIMATED theo video). COLOR.a = 0,5 báo shader vẽ hàng ngói.
func _add_hip_roof(st: SurfaceTool, pts: PackedVector2Array, top: float, rc: Color, white_eaves := false) -> bool:
	var axis := Vector2.RIGHT
	var best := 0.0
	for i in pts.size():
		var e := pts[(i + 1) % pts.size()] - pts[i]
		if e.length() > best:
			best = e.length()
			axis = e.normalized()
	var side := Vector2(-axis.y, axis.x)
	var u0 := INF
	var u1 := -INF
	var v0 := INF
	var v1 := -INF
	for p in pts:
		u0 = minf(u0, p.dot(axis))
		u1 = maxf(u1, p.dot(axis))
		v0 = minf(v0, p.dot(side))
		v1 = maxf(v1, p.dot(side))
	if (v1 - v0) < 4.0 or absf(_area(pts)) < 0.85 * (u1 - u0) * (v1 - v0):
		return false
	var E := 0.05 if _crowded(pts, 0.7) else 0.5 # sát vách nhà bên: mái không chìa sang
	u0 -= E
	u1 += E
	v0 -= E
	v1 += E
	var hw := (v1 - v0) * 0.5
	var vc := (v0 + v1) * 0.5
	var rh := minf(3.2, hw * 0.55)
	var ra := minf(u0 + hw, (u0 + u1) * 0.5)
	var rb := maxf(u1 - hw, (u0 + u1) * 0.5)
	var P := func(u: float, v: float, y: float) -> Vector3:
		var q := axis * u + side * v
		return Vector3(q.x, y, q.y)
	var c00: Vector3 = P.call(u0, v0, top)
	var c10: Vector3 = P.call(u1, v0, top)
	var c11: Vector3 = P.call(u1, v1, top)
	var c01: Vector3 = P.call(u0, v1, top)
	var ra3: Vector3 = P.call(ra, vc, top + rh)
	var rb3: Vector3 = P.call(rb, vc, top + rh)
	var mid := (c00 + c11) * 0.5
	var col := rc
	col.a = 0.5
	var faces := [[c00, c10, rb3], [c00, rb3, ra3], [c11, c01, ra3], [c11, ra3, rb3], [c10, c11, rb3], [c01, c00, ra3]]
	for f in faces:
		_tri_out(st, f[0], f[1], f[2], mid, col)
	# Mặt dưới phần chìa mái (đóng khe nhìn từ dưới lên).
	var under := Color("bdb9b0") if white_eaves else col.darkened(0.45)
	under.a = 1.0
	_tri_out(st, c00, c10, c11, mid + Vector3(0, 10, 0), under)
	_tri_out(st, c00, c11, c01, mid + Vector3(0, 10, 0), under)
	return true


## Tam giác có mặt trước quay ra xa điểm `inside` (Godot: mặt trước theo chiều kim đồng hồ).
## UV = (mét dọc mái, mét theo hướng dốc) cho hàng ngói.
func _tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	var out := (a + b + c) / 3.0 - inside
	if n.dot(out) > 0.0:
		var t := b
		b = c
		c = t
		n = -n
	var nn := -n.normalized()
	var flat := Vector3(nn.x, 0.0, nn.z)
	var along := Vector3.UP.cross(flat).normalized() if flat.length() > 0.05 else Vector3.RIGHT
	for p in [a, b, c]:
		st.set_color(col)
		st.set_uv(Vector2(p.dot(along), p.y * 2.0))
		st.add_vertex(p)


static func roof_color(b: Dictionary) -> Color:
	if b.has("roofColor"):
		return Color.html(str(b.roofColor))
	# Màu mái đo từ ảnh vệ tinh Esri (tools/roof-colors.py), nếu có.
	if style_role(b) == "shophouse":
		# Mái ngói: lấy màu ảnh vệ tinh nếu ảnh thấy ngói đỏ, không thì màu ngói theo video (ảnh 2026-01 nhiều mái chưa lợp).
		if b.has("roofSat"):
			var sc := Color.html(str(b.roofSat))
			if sc.r > sc.g + 0.05:
				return sc.lerp(TILE, 0.6)
		return TILE
	if b.has("roofSat"):
		return Color.html(str(b.roofSat))
	if b.roofMaterial in ["roof_tiles", "tile"]:
		return Color("9a5a42")
	# Sân thượng bê tông là chủ yếu; ít mái tôn xanh/đỏ (họa tiết).
	var list := [Color("8f8d88"), Color("9d9a93"), Color("7f7d78"), Color("a39f96"), Color("6e7072"), Color("54585c"), Color("8a8c8e")]
	return list[int(_rand(b, "r") * list.size()) % list.size()]


func _add_building(b: Dictionary, ring: Array, walls: SurfaceTool, roofs: SurfaceTool) -> void:
	var pts := PackedVector2Array()
	for p in ring:
		pts.append(Vector2(p[0], -float(p[1]))) # (x, z Godot)
	if pts[0].is_equal_approx(pts[pts.size() - 1]):
		pts.remove_at(pts.size() - 1)
	if pts.size() < 3:
		return
	if Geometry2D.is_polygon_clockwise(pts):
		pts.reverse()
	# Nền nhà: điểm thấp nhất của mặt đất dưới các góc; tường kéo xuống thêm để không hở chân.
	var lo := INF
	var hi := -INF
	for p in pts:
		var h := terrain.height_at(p.x, p.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	# Nền nhà theo phía dốc trên (tối đa 6 m trên điểm thấp nhất) để đất dốc không đâm xuyên tường/mái;
	# phía dốc dưới thành chân đế (tường kéo xuống tới đất).
	var height := render_height(b)
	var base := maxf(minf(hi, lo + 6.0), 0.0)
	var key := str(b.id).get_slice("#", 0) # khối tách từ một footprint (data/cat_co_buildings.json) dùng chung nền
	if levels.has(key):
		# Nền đã san (tools/grade-ground.py): cửa nhà ngang mặt đường, lưng nhà có thể tựa vào sườn núi.
		base = minf(float(levels[key]) + 0.12, lo + 4.0) # không để chân đế cao quá một tầng
		if hi > base + height * 0.8: # sườn dốc quá: nâng để đất không trùm mái
			base = minf(hi - height * 0.6, maxf(base, lo + 4.0))
			raised += 1
			if hi > base + height + 1.0: # gần như nằm hẳn trong vách núi (DEM lệch)
				if not b.get("name"): # nhà không tên: không dựng
					buried += 1
					return
				base = maxf(minf(float(levels[key]) + 0.12, lo + 4.0), lo) # có tên: giữ, mặt trước ngang đường, lưng tựa vách
	var foot := minf(base, lo) - 1.5
	var top := base + height
	var wc := wall_color(b)
	wc.a = clampf(height / 64.0, 0.0, 1.0) # chiều cao nhà, shader dùng để biết tầng trên cùng
	var rc := roof_color(b)
	var role := style_role(b)
	var style := Vector2(style_code(b), _rand(b, "s"))
	_ring_now = pts
	# Tường: u = mét dọc tường, v = mét từ nền (shader vẽ cửa sổ theo đó).
	_add_walls(walls, pts, foot, top, base, wc, style, false)
	if b.has("custom"):
		_add_flat(roofs, pts, top, rc, false)
		custom.append([b, pts, foot, base, top])
		return

	# Mái bằng có gờ tường (đặc trưng nhà phố/sân thượng). Gờ nằm trong chiều cao nhà.
	var inner := PackedVector2Array()
	# Nhà phố Xanh: mái dốc 4 phía lợp ngói (như video/ảnh thực tế khu này), nếu footprint gần chữ nhật.
	if role == "shophouse" and (_rand(b, "court") < 0.55 or not _boxy(pts)) and _add_court_roof(roofs, pts, top, rc):
		pass
	elif (role == "shophouse" or b.has("hip")) and _add_hip_roof(roofs, pts, top, rc, role == "shophouse"):
		pass
	elif height >= 3.0 and role != "ruins":
		var off := Geometry2D.offset_polygon(pts, -0.25, Geometry2D.JOIN_MITER)
		if off.size() == 1 and off[0].size() >= 3:
			inner = off[0]
			if Geometry2D.is_polygon_clockwise(inner):
				inner.reverse()
	if inner.is_empty():
		_add_flat(roofs, pts, top, rc, false)
	else:
		var slab := top - PARAPET
		_add_flat(roofs, inner, slab, rc, false)
		_add_walls(walls, inner, slab, top, base, wc, style, true)
		var cap := wc.darkened(0.12)
		cap.a = 1.0
		_add_ring(roofs, pts, inner, top, cap, false)
		_add_rooftop(b, inner, slab, height)

	# Mái hiên tầng trệt cho hàng quán/khách sạn (họa tiết; nhà có thẻ OSM nhà hàng, quán cà phê, khách sạn...).
	if role in ["commercial", "hotel"] and height >= 5.0 and not b.has("hip") and not _crowded(pts, 1.1):
		var out := Geometry2D.offset_polygon(pts, 0.9, Geometry2D.JOIN_MITER)
		if out.size() == 1:
			var outer: PackedVector2Array = out[0]
			if Geometry2D.is_polygon_clockwise(outer):
				outer.reverse()
			var awn: Color = AWNINGS[int(_rand(b, "a") * AWNINGS.size()) % AWNINGS.size()]
			_add_ring(roofs, outer, pts, base + 3.0, awn, false)
			_add_ring(roofs, outer, pts, base + 2.85, awn.darkened(0.35), true)
			_add_walls(walls, outer, base + 2.85, base + 3.0, base, Color(awn, 0.0), Vector2(-1, 0), false)


const AWNINGS := [Color("b8432f"), Color("2f6e4f"), Color("2d5d8a"), Color("d08a2c"), Color("7b3f5e"), Color("e7e2d6")]


func _add_walls(st: SurfaceTool, pts: PackedVector2Array, y0: float, y1: float, base: float, c: Color, style: Vector2, inward: bool) -> void:
	var along := 0.0
	var order := [0, 2, 1, 0, 3, 2] if inward else [0, 1, 2, 0, 2, 3]
	var code := int(style.x)
	if code / 4 == 6 and not inward:
		_add_shop_walls(st, pts, y0, y1, base, c, code, style.y)
		return
	var bay := 3.4
	for i in pts.size():
		var a := pts[i]
		var e := pts[(i + 1) % pts.size()]
		var len := a.distance_to(e)
		if len < 0.05:
			continue
		# Mỗi mặt tường có số ô cửa nguyên (co giãn nhẹ), nên không còn cửa sổ bị cắt đôi ở góc nhà.
		var bays := maxi(1, roundi(len / bay))
		var u1 := along + bays * bay
		var st2 := style if len >= 1.6 or code < 0 else Vector2(-1, 0) # mảng tường quá hẹp: không cửa
		var quad := [
			[Vector3(a.x, y0, a.y), Vector2(along, y0 - base)],
			[Vector3(e.x, y0, e.y), Vector2(u1, y0 - base)],
			[Vector3(e.x, y1, e.y), Vector2(u1, y1 - base)],
			[Vector3(a.x, y1, a.y), Vector2(along, y1 - base)],
		]
		for idx in order:
			st.set_color(c)
			st.set_uv(quad[idx][1])
			st.set_uv2(st2)
			st.add_vertex(quad[idx][0])
		if not inward and code >= 0 and len >= 2.6:
			_wall_relief(a, e, len, bays, base, y1 - base, c, code)
		along = u1


## Tường nhà phố Xanh: mỗi căn 7,5 m là một mảng riêng (UV.x 0..7,5) mang số ngẫu nhiên của căn, để cửa vẽ trong
## shader khớp với ban công, mái hiên, cột trụ đặt nổi ở _shop_relief.
func _add_shop_walls(st: SurfaceTool, pts: PackedVector2Array, y0: float, y1: float, base: float, c: Color, code: int, rnd: float) -> void:
	for i in pts.size():
		var a := pts[i]
		var e := pts[(i + 1) % pts.size()]
		var len := a.distance_to(e)
		if len < 0.05:
			continue
		var units := maxi(1, roundi(len / 7.5))
		for k in units:
			var p := a.lerp(e, float(k) / units)
			var q := a.lerp(e, float(k + 1) / units)
			var r := fposmod(rnd * 7.31 + i * 0.377 + k * 0.618034, 1.0)
			var st2 := Vector2(code, r) if len >= 3.4 else Vector2(-1, 0)
			var quad := [
				[Vector3(p.x, y0, p.y), Vector2(0.0, y0 - base)], [Vector3(q.x, y0, q.y), Vector2(7.5, y0 - base)],
				[Vector3(q.x, y1, q.y), Vector2(7.5, y1 - base)], [Vector3(p.x, y1, p.y), Vector2(0.0, y1 - base)],
			]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.set_uv(quad[idx][1])
				st.set_uv2(st2)
				st.add_vertex(quad[idx][0])
			if len >= 3.4:
				_shop_relief(p, q, k == units - 1, base, y1 - base, code % 4, r)


const SHOP_WHITE := Color("e4e1d9")


## Phần nổi của một căn nhà phố (họa tiết theo ảnh thực tế): trụ trắng, gờ phào, ban công hoặc hàng con tiện,
## mái hắt ngói trên cửa, mái hiên sẫm tầng trệt. Mặt áp sát nhà khác hoặc lòng đường thì chỉ có tường phẳng.
func _shop_relief(a: Vector2, e: Vector2, last: bool, base: float, height: float, theme: int, r: float) -> void:
	var w := a.distance_to(e)
	var d := (e - a) / w
	var out := Vector2(d.y, -d.x)
	var mid := (a + e) * 0.5
	if Geometry2D.is_point_in_polygon(mid + out * 0.2, _ring_now):
		out = -out
	for t: float in [0.06, 0.5, 0.94]:
		if _occupied(a.lerp(e, t) + out * 1.2):
			return
	var yaw := atan2(out.x, out.y)
	var turn := Basis(Vector3.UP, yaw)
	var put := func(kind: int, p: Vector2, y: float, scale: Vector3, col: Color) -> void:
		var key := Vector2i(floori(p.x / 120.0), floori(p.y / 120.0))
		if not _relief[kind].has(key):
			_relief[kind][key] = []
		_relief[kind][key].append([Transform3D(turn.scaled_local(scale), Vector3(p.x, base + y, p.y)), col])
		relief_count += 1
	var white := Color(SHOP_WHITE, 0.0)
	var top := height - 0.6
	var floors := maxi(1, floori(top / 3.1 + 0.01))
	var type := int(r * 3.0)
	var sub := fposmod(r * 3.0, 1.0)
	# Trụ trắng giữa các căn, từ trên tầng trệt tới mái.
	put.call(2, a + d * 0.21, 3.0, Vector3(0.42, height - 3.0, 0.16), white)
	if last:
		put.call(2, e - d * 0.21, 3.0, Vector3(0.42, height - 3.0, 0.16), white)
	# Gờ phào trên tầng trệt và dưới mái.
	put.call(3, mid, 2.86, Vector3(w, 0.26, 0.34), white)
	put.call(3, mid, height - 0.42, Vector3(w, 0.40, 0.46), white)
	# Tầng trệt: mái hiên sẫm màu trên cửa hàng (hơn nửa số căn; dãy vòm cuốn không có).
	if theme != 1 and sub < 0.6:
		put.call(4, mid, 2.72, Vector3(w * 0.80, 1.0, 1.25), Color(Color("4a3a30"), 0.0))
	var rail := Color(SHOP_WHITE, 0.5 if theme == 1 or theme == 2 else 0.0)
	for f in range(1, floors):
		var y := f * 3.1
		var pick := fposmod(r * 11.7 + f * 0.37, 1.0)
		if type == 2:
			put.call(5, mid, y, Vector3(w * 0.80, 1.0, 1.0), rail)
		elif type == 0 and pick < 0.6:
			put.call(5, mid, y, Vector3(w * 0.86, 1.0, 0.62), rail)
		elif type == 1 and pick < 0.55:
			put.call(5, mid, y, Vector3(w * 0.86, 0.86, 0.80), Color(SHOP_WHITE, 1.0)) # lan can con tiện trắng
		elif f > 1:
			put.call(2, mid, y - 0.12, Vector3(w, 0.16, 0.10), white) # chỉ sàn
		if type == 0 and pick > 0.35 and pick < 0.75:
			put.call(4, mid, y + 2.74, Vector3(w * 0.84, 1.0, 0.85), Color(TILE.lightened(0.06), 0.0)) # mái hắt ngói


## Chi tiết nổi khối trên tường (họa tiết, khớp ô cửa mà shader vẽ): ban công có lan can cho kiểu cửa đi,
## gờ hắt trên cửa sổ cho kiểu cửa sổ vuông. Bỏ mặt tường áp sát nhà khác.
## [ban công, gờ hắt, khối trụ/chỉ, gờ phào, mái hắt dốc, ban công rộng cả căn]: ô -> mảng [Transform3D, Color]
var _relief := [{}, {}, {}, {}, {}, {}]
var relief_count := 0


func _wall_relief(a: Vector2, e: Vector2, len: float, bays: int, base: float, height: float, c: Color, code: int) -> void:
	var role := code / 4
	var ws := code % 4
	if not role in [0, 1, 2] or ws == 2:
		return
	var kind := 1 if ws == 0 else 0
	var d := (e - a) / len
	var out := Vector2(d.y, -d.x) # vòng thuận chiều (x, z): phía ngoài
	if Geometry2D.is_point_in_polygon((a + e) * 0.5 + out * 0.2, _ring_now):
		out = -out
	var yaw := atan2(out.x, out.y)
	var w := len / bays
	for k in bays:
		var p := a + d * ((k + 0.5) * w)
		if _occupied(p + out * 1.3) or _occupied(p + out * 1.2 + d * w * 0.44) or _occupied(p + out * 1.2 - d * w * 0.44):
			continue
		var f := 1
		while (f + 1) * 3.1 < height - 0.2:
			var key := Vector2i(floori(p.x / 120.0), floori(p.y / 120.0))
			var y := base + f * 3.1 + (0.0 if kind == 0 else 2.72)
			var bs := Basis(Vector3.UP, yaw).scaled_local(Vector3(w * (0.84 if kind == 0 else 0.82), 1.0, 1.0))
			if not _relief[kind].has(key):
				_relief[kind][key] = []
			_relief[kind][key].append([Transform3D(bs, Vector3(p.x, y, p.y)), Color(c, 0.0)])
			relief_count += 1
			f += 1


var _ring_now := PackedVector2Array()
var _polys := {} # ô 24 m -> mảng đa giác (x, z Godot)


func _index_polys(buildings: Array) -> void:
	for b in buildings:
		for poly in b.polygons:
			var r := PackedVector2Array()
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for p in poly[0]:
				var v := Vector2(p[0], -float(p[1]))
				r.append(v)
				lo = lo.min(v)
				hi = hi.max(v)
			for x in range(floori(lo.x / 24.0), floori(hi.x / 24.0) + 1):
				for z in range(floori(lo.y / 24.0), floori(hi.y / 24.0) + 1):
					var k := Vector2i(x, z)
					if not _polys.has(k):
						_polys[k] = []
					_polys[k].append(r)


func _occupied(p: Vector2) -> bool:
	for r in _polys.get(Vector2i(floori(p.x / 24.0), floori(p.y / 24.0)), []):
		if Geometry2D.is_point_in_polygon(p, r):
			return true
	return road_dist.is_valid() and float(road_dist.call(p)) < 0.0


## Có nhà khác nằm trong khoảng `gap` m quanh tường nhà này không.
func _crowded(pts: PackedVector2Array, gap: float) -> bool:
	for i in pts.size():
		var a := pts[i]
		var e := pts[(i + 1) % pts.size()]
		var len := a.distance_to(e)
		if len < 0.3:
			continue
		var out := Vector2((e - a).y, -(e - a).x) / len * gap
		if Geometry2D.is_point_in_polygon((a + e) * 0.5 + out * 0.02, pts):
			out = -out
		var n := ceili(len / 1.0)
		for k in n + 1:
			if _occupied(a.lerp(e, float(k) / n) + out):
				return true
	return false


func _build_relief() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/balcony.gdshader")
	var solid := ShaderMaterial.new()
	solid.shader = load("res://shaders/relief.gdshader")
	# Ban công rộng 1 (co theo ô cửa), sâu 0,95 m; gờ hắt sâu 0,45 m. +Z = ra ngoài.
	var bal := SurfaceTool.new()
	bal.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rbox(bal, Vector3(0, -0.02, 0.47), Vector3(1.0, 0.16, 0.95), 0.0)
	_rbox(bal, Vector3(0, 0.56, 0.92), Vector3(1.0, 1.0, 0.03), 1.0)
	_rbox(bal, Vector3(-0.495, 0.56, 0.46), Vector3(0.01, 1.0, 0.92), 1.0)
	_rbox(bal, Vector3(0.495, 0.56, 0.46), Vector3(0.01, 1.0, 0.92), 1.0)
	bal.generate_normals()
	var hood := SurfaceTool.new()
	hood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rbox(hood, Vector3(0, 0.0, 0.21), Vector3(1.0, 0.1, 0.45), 0.0)
	_rbox(hood, Vector3(0, -2.08, 0.1), Vector3(1.0, 0.08, 0.22), 0.0)
	hood.generate_normals()
	# Nhà phố Xanh: khối 1 x 1 x 1 (gốc ở mép dưới, giữa, sát tường), gờ phào hai nấc, mái hắt dốc, ban công cả căn.
	var block := SurfaceTool.new()
	block.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rbox(block, Vector3(0, 0.5, 0.5), Vector3.ONE, 0.0)
	block.generate_normals()
	var cornice := SurfaceTool.new()
	cornice.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rbox(cornice, Vector3(0, 0.25, 0.3), Vector3(1.0, 0.5, 0.6), 0.0)
	_rbox(cornice, Vector3(0, 0.75, 0.5), Vector3(1.0, 0.5, 1.0), 0.0)
	cornice.generate_normals()
	var canopy := SurfaceTool.new()
	canopy.begin(Mesh.PRIMITIVE_TRIANGLES)
	canopy.set_smooth_group(0xFFFFFFFF)
	var c0 := [Vector3(-0.5, 0.28, 0), Vector3(0.5, 0.28, 0), Vector3(0.5, -0.12, 1), Vector3(-0.5, -0.12, 1)]
	for side: float in [0.0, -0.07]: # mặt trên, mặt dưới
		for idx in [0, 1, 2, 0, 2, 3]:
			canopy.set_uv(Vector2(c0[idx].x * 6.0, c0[idx].z))
			canopy.set_uv2(Vector2(0.4 if side == 0.0 else 0.0, 0))
			canopy.add_vertex(c0[idx] + Vector3(0, side, 0))
	_rbox(canopy, Vector3(0, -0.155, 1.0), Vector3(1.0, 0.07, 0.03), 0.0)
	canopy.generate_normals()
	var wide := SurfaceTool.new()
	wide.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rbox(wide, Vector3(0, 0.0, 0.5), Vector3(1.0, 0.18, 1.0), 0.0)
	_rbox(wide, Vector3(0, 0.58, 0.965), Vector3(1.0, 1.0, 0.03), 1.0, 6.2)
	_rbox(wide, Vector3(-0.497, 0.58, 0.48), Vector3(0.006, 1.0, 0.94), 1.0)
	_rbox(wide, Vector3(0.497, 0.58, 0.48), Vector3(0.006, 1.0, 0.94), 1.0)
	wide.generate_normals()
	var shapes := [bal, hood, block, cornice, canopy, wide]
	for kind in shapes.size():
		(shapes[kind] as SurfaceTool).index()
		var mesh: ArrayMesh = (shapes[kind] as SurfaceTool).commit()
		mesh.surface_set_material(0, mat if kind in [0, 5] else solid)
		for key in _relief[kind]:
			var list: Array = _relief[kind][key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = list.size()
			var o := Vector3((key.x + 0.5) * 120.0, 0, (key.y + 0.5) * 120.0)
			for i in list.size():
				var t: Transform3D = list[i][0]
				t.origin -= o
				mm.set_instance_transform(i, t)
				mm.set_instance_custom_data(i, list[i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Relief%d_%d_%d" % [kind, key.x, key.y]
			mmi.position = o
			mmi.multimesh = mm
			mmi.visibility_range_end = 330.0
			add_child(mmi)
	_relief = [{}, {}, {}, {}, {}, {}]
	_polys = {}
	print("Ban công + gờ hắt (họa tiết): %d; nhà phải nâng nền vì sườn dốc: %d, bỏ vì vùi trong vách núi: %d" % [relief_count, raised, buried])


static func _rbox(st: SurfaceTool, c: Vector3, s: Vector3, rail: float, meters := 2.8) -> void:
	var box := BoxMesh.new()
	box.size = s
	var arr := box.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	st.set_smooth_group(0xFFFFFFFF)
	for i in arr[Mesh.ARRAY_INDEX]:
		var v := vs[i]
		st.set_uv(Vector2((v.x * meters if s.x > s.z else v.z) + 5.0, v.y / s.y + 0.5))
		st.set_uv2(Vector2(rail, 0))
		st.add_vertex(v + c)


func _add_flat(st: SurfaceTool, pts: PackedVector2Array, y: float, c: Color, down: bool) -> void:
	var tri := Geometry2D.triangulate_polygon(pts)
	for k in range(0, tri.size(), 3):
		var ids := [tri[k], tri[k + 2], tri[k + 1]] if down else [tri[k], tri[k + 1], tri[k + 2]]
		for idx in ids:
			st.set_color(c)
			st.set_uv(pts[idx] * 0.25)
			st.add_vertex(Vector3(pts[idx].x, y, pts[idx].y))


## Mặt phẳng hình vành khăn giữa hai đa giác lồng nhau (mặt gờ mái, mái hiên).
func _add_ring(st: SurfaceTool, outer: PackedVector2Array, inner: PackedVector2Array, y: float, c: Color, down: bool) -> void:
	var all := PackedVector2Array(outer)
	all.append_array(inner)
	var tri := Geometry2D.triangulate_delaunay(all)
	for k in range(0, tri.size(), 3):
		var p0 := all[tri[k]]
		var p1 := all[tri[k + 1]]
		var p2 := all[tri[k + 2]]
		var mid := (p0 + p1 + p2) / 3.0
		if not Geometry2D.is_point_in_polygon(mid, outer) or Geometry2D.is_point_in_polygon(mid, inner):
			continue
		# Cùng chiều với đa giác ngoài = mặt quay lên (giống mái tam giác hóa từ footprint).
		var same := ((p1 - p0).cross(p2 - p0) > 0.0) == (_area(outer) > 0.0)
		var ids := [p0, p1, p2] if same != down else [p0, p2, p1]
		for p in ids:
			st.set_color(c)
			st.set_uv(p * 0.25)
			st.add_vertex(Vector3(p.x, y, p.y))


## Đồ trên sân thượng (họa tiết): bồn nước inox trên nhà dân nhỏ, tum thang trên nhà lớn.
var tanks: Array[Transform3D] = []
var huts: Array[Transform3D] = []


func _add_rooftop(b: Dictionary, inner: PackedVector2Array, slab: float, height: float) -> void:
	var tri := Geometry2D.triangulate_polygon(inner)
	if tri.is_empty():
		return
	var best := 0.0
	var spot := Vector2.ZERO
	for k in range(0, tri.size(), 3):
		var p0 := inner[tri[k]]
		var p1 := inner[tri[k + 1]]
		var p2 := inner[tri[k + 2]]
		var area := absf((p1 - p0).cross(p2 - p0)) * 0.5
		if area > best:
			best = area
			spot = (p0 + p1 + p2) / 3.0
	var area_total := absf(_area(inner))
	if area_total < 25.0:
		return
	if style_role(b) == "shophouse":
		_add_unit_tums(b, inner, slab)
		return
	var yaw := _rand(b, "y") * TAU
	if area_total < 260.0 and style_role(b) != "landmark" and _rand(b, "t") < 0.7:
		tanks.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(spot.x, slab, spot.y)))
	elif area_total >= 260.0 and height >= 9.0:
		huts.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(spot.x, slab, spot.y)))


## Nhà phố Xanh: mỗi căn 7,5 m một tum thang (quy hoạch: 4 tầng + 1 tum) đặt phía sau mái + bồn nước.
## Vị trí từng tum là HỌA TIẾT (không có dữ liệu từng căn).
func _add_unit_tums(b: Dictionary, inner: PackedVector2Array, slab: float) -> void:
	var axis := Vector2.RIGHT
	var best := 0.0
	for i in inner.size():
		var e := inner[(i + 1) % inner.size()] - inner[i]
		if e.length() > best:
			best = e.length()
			axis = e.normalized()
	var side := Vector2(-axis.y, axis.x)
	var umin := INF
	var umax := -INF
	var vmin := INF
	var vmax := -INF
	for p in inner:
		umin = minf(umin, p.dot(axis))
		umax = maxf(umax, p.dot(axis))
		vmin = minf(vmin, p.dot(side))
		vmax = maxf(vmax, p.dot(side))
	if vmax - vmin < 6.0:
		return
	var units := maxi(1, int(round((umax - umin) / 7.5)))
	var w := (umax - umin) / units
	var yaw := -atan2(axis.y, axis.x)
	# Tum về phía sau (phía v lớn hoặc nhỏ chọn ổn định theo id), cách mép sau 2,2 m.
	var back := vmax - 2.2 if _rand(b, "b") < 0.5 else vmin + 2.2
	for k in units:
		var u := umin + w * (k + 0.5)
		var c := axis * u + side * back
		if Geometry2D.is_point_in_polygon(c, inner):
			huts.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.9, 1.0, 0.95)), Vector3(c.x, slab, c.y)))
		var t := axis * (u + w * 0.3) + side * lerpf(back, (vmin + vmax) * 0.5, 0.6)
		if Geometry2D.is_point_in_polygon(t, inner) and _rand(b, "k%d" % k) < 0.6:
			tanks.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(t.x, slab, t.y)))


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return a * 0.5
