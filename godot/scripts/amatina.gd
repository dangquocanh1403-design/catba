class_name Amatina
extends PetrolKit
## Khu đô thị du lịch Cái Giá ở Tùng Thu (tools/amatina.py + amatina_plan.py -> data/amatina*): đường, kè, kênh, cầu, đảo, dãy nhà phố và biệt thự hiện đại.
## VERIFIED (ảnh vệ tinh Esri 08/01/2026): bờ nước, tim đường, vị trí 74 khối nhà kiểu A. Mặt tiền kiểu A theo ảnh flycam vietnammoi.vn 25/02/2025 (chỉ xem).
## ESTIMATED: cao độ, bề rộng đường; các khối B, C, D, U, V, W lấp vào lô còn trống ngoài đời. TRANG TRÍ: cây, xe, đèn, người. Trong nhà để trống, không vào được.
## Khung nhà: gốc giữa mép mặt tiền tầng trệt, x sang phải khi đứng ngoài đường nhìn vào, z ra đường, y = 0 là chỗ đất cao nhất quanh nhà.

const BED := -2.6 # đáy kênh (tools/amatina.py)
const LAGOON := Vector4(-1612.0, -1256.0, -606.0, -646.0) # khung hồ, kênh (x0, z0, x1, z1 Godot) cho shaders/water.gdshader
const CELL := 72.0
const NEAR := 92.0
const MID := 300.0
const WHITE := Color("eeece5")
const SOFT := Color("d9d6cd")
const COAL := Color("3b3633")
const BRONZE := Color("4a3a30")
const TIMBER := Color("8a6243")
const TILES := Color("4c4f54")
const STONE := Color("8d8f8c")
const IRON := Color("2f3133")
const PAINT := [Color.WHITE, Color.WHITE, Color.WHITE, Color("f4f1ea"), Color("e4e7e8"), Color("d2d6d8"), Color("e6dfd3"), Color("efe4d0")] # màu sơn từng khối lấp thêm (trang trí)
const HUES := {"nhua": "4b4d50", "vach": "e9e8e2", "vang": "d9a92c", "he": "b9b5aa", "lat": "98a69b", "san": "c4bfb3", "cau": "b3ada0", "co": "6d8a42", "dao-tron": "5f8a3a", "bai": "a39a86", "ke": "a7a59d", "tuong": "8f8c84", "diem": "8f8c84", "mep": "a19d94", "day": "6f6c66"}

var estate: Estate
var info := {}
var _lod := 0
var _glow := 0


func raise_estate(leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	estate = terrain.estate
	info = estate.info
	setup(leaves, noise_tex, cars, 8301)
	_mats["grass"] = Pbr.surface(2.0, 2.6, 1.0, 0.95)
	_mats["asphalt"] = Pbr.surface(5.0, 4.0, 0.75, 0.92)
	_ground_mesh()
	_houses()
	_railings()
	_lamp_posts()
	_street_trees()
	_plants()
	_works()
	_stairs_down()
	_traffic()
	_folk()
	_routes()


func _h(p: Vector2) -> float:
	return estate.height(p.x, p.y)


## Hình bao từng khối nhà cho minimap, cây, thú.
static func footprints(d: Dictionary) -> Array:
	var out := []
	for i in d.houses.size():
		var h: Array = d.houses[i]
		var t := Vector2(cos(float(h[4])), sin(float(h[4])))
		var n := Vector2(-t.y, t.x)
		var o := Vector2(h[1], h[2])
		var deep := 11.0 if h[0] in ["U", "V", "W"] else 14.0
		var ring := []
		for q: Vector2 in [Vector2(-6, 0), Vector2(6, 0), Vector2(6, -deep), Vector2(-6, -deep)]:
			var p := o + t * q.x + n * q.y
			ring.append([p.x, p.y])
		out.append({"id": "amatina/%d" % i, "polygons": [[ring]], "model": true})
	return out


# ---------- mặt đất ----------

func _ground_mesh() -> void:
	var raw := FileAccess.get_file_as_bytes("res://data/amatina_ground.bin")
	var hue := PackedColorArray()
	for k: String in info.hue:
		hue.append(Color(HUES.get(k, "ff00ff")))
	var faces := {}
	for t: Array in info.tiles: # [cột, hàng, vật liệu, byte đầu, số đỉnh, số chỉ số]
		var at := int(t[3])
		var n := int(t[4])
		var pos := raw.slice(at, at + n * 12).to_vector3_array()
		var nrm := raw.slice(at + n * 12, at + n * 24).to_vector3_array()
		var kind := raw.slice(at + n * 24, at + n * 28).to_float32_array()
		var idx := raw.slice(at + n * 28, at + n * 28 + int(t[5]) * 4).to_int32_array()
		var col := PackedColorArray()
		col.resize(n)
		for i in n:
			col[i] = hue[int(kind[i])]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, _mats[t[2]])
		var mi := MeshInstance3D.new()
		mi.name = "Ground_%s_%d_%d" % [t[2], int(t[0]), int(t[1])]
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var key := Vector2i(int(t[0]), int(t[1]))
		if not faces.has(key):
			faces[key] = PackedVector3Array()
		var tri := PackedVector3Array()
		tri.resize(idx.size())
		for i in idx.size():
			tri[i] = pos[idx[i]]
		faces[key].append_array(tri)
	for key: Vector2i in faces:
		var body := StaticBody3D.new()
		body.name = "GroundBody_%d_%d" % [key.x, key.y]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces[key])
		var c := CollisionShape3D.new()
		c.shape = shape
		body.add_child(c)
		add_child(body)


# ---------- xếp nhà ----------

## Mẫu một kiểu nhà ở một mức chi tiết: mỗi vật liệu một mặt của cùng một lưới.
func _model(kind: String, lod: int, glow: int) -> ArrayMesh:
	_lod = lod
	_glow = glow
	_rng.seed = kind.unicode_at(0) * 100 + glow
	_xf = Transform3D.IDENTITY
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	var into := {"steel": "wall", "bars": "wall", "trim": "wall"} # gộp vật liệu cho ít lệnh vẽ
	if lod > 0:
		into.merge({"glass": "wall", "leafy": "wall", "bulb": "wall", "stonework": "wall"})
	if lod == 2:
		into["roof"] = "wall"
	for k: String in into:
		_st[k] = _st[into[k]]
	call("_kind_" + kind.to_lower())
	var mesh := ArrayMesh.new()
	for k: String in _mats:
		if into.has(k):
			continue
		var st: SurfaceTool = _st[k]
		var had := mesh.get_surface_count()
		st.index()
		mesh = st.commit(mesh)
		if mesh.get_surface_count() > had:
			mesh.surface_set_material(had, _mats[k])
	_hit = PackedVector3Array()
	return mesh


func _houses() -> void:
	var cells := {}
	for h: Array in info.houses: # [kiểu, x, z, y, góc, chênh đất, phố, có thật]
		var a := float(h[4])
		_front(Vector2(h[1], h[2]), Vector2(-sin(a), cos(a)), float(h[3]))
		var key := Vector2i(floori(_xf.origin.x / CELL), floori(_xf.origin.z / CELL))
		if not cells.has(key):
			cells[key] = {}
		var g := "%s%d" % [h[0], posmod(key.x + key.y, 2)]
		if not cells[key].has(g):
			cells[key][g] = []
		cells[key][g].append([_xf, (Color.WHITE if int(h[7]) == 1 else PAINT[_rng.randi() % PAINT.size()]).darkened(_rng.randf() * 0.06)])
	_xf = Transform3D.IDENTITY
	var near := {}
	var mid := {}
	var far := {}
	var solid := {}
	for kind: String in ["A", "B", "C", "D", "U", "V", "W"]:
		solid[kind] = []
		for b: Array in call("_solid_" + kind.to_lower()):
			var box := BoxShape3D.new()
			box.size = b[1] - b[0]
			solid[kind].append([box, ((b[0] as Vector3) + (b[1] as Vector3)) * 0.5])
		for glow in 2:
			near[kind + str(glow)] = _model(kind, 0, glow)
			mid[kind + str(glow)] = _model(kind, 1, glow)
			far[kind + str(glow)] = _model(kind, 2, glow)
	for key: Vector2i in cells:
		var body := StaticBody3D.new()
		body.name = "HouseBody_%d_%d" % [key.x, key.y]
		add_child(body)
		var pile := {} # nhà ở xa: gộp cả ô thành một lưới
		for g: String in cells[key]:
			var list: Array = cells[key][g]
			for lod in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = near[g] if lod == 0 else mid[g]
				mm.instance_count = list.size()
				for i in list.size():
					mm.set_instance_transform(i, list[i][0])
					mm.set_instance_color(i, list[i][1])
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "House%s_%d_%d_%d" % [g, lod, key.x, key.y]
				mmi.multimesh = mm
				# tâm khoảng nhìn đặt giữa ô để ba mức đổi cùng lúc
				mmi.custom_aabb = AABB(Vector3(key.x * CELL - 14.0, -6.0, key.y * CELL - 14.0), Vector3(CELL + 28.0, 46.0, CELL + 28.0))
				mmi.visibility_range_begin = 0.0 if lod == 0 else NEAR
				mmi.visibility_range_end = NEAR if lod == 0 else MID
				add_child(mmi)
			for q: Array in list:
				for b: Array in solid[g[0]]:
					var s := CollisionShape3D.new()
					s.shape = b[0]
					s.transform = (q[0] as Transform3D) * Transform3D(Basis.IDENTITY, b[1])
					body.add_child(s)
				_pile(pile, far[g], q[0], q[1])
		var mesh := ArrayMesh.new()
		for m: Material in pile:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = pile[m][0]
			arrays[Mesh.ARRAY_NORMAL] = pile[m][1]
			arrays[Mesh.ARRAY_COLOR] = pile[m][2]
			arrays[Mesh.ARRAY_INDEX] = pile[m][3]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		var mi := MeshInstance3D.new()
		mi.name = "HouseFar_%d_%d" % [key.x, key.y]
		mi.mesh = mesh
		mi.custom_aabb = AABB(Vector3(key.x * CELL - 14.0, -6.0, key.y * CELL - 14.0), Vector3(CELL + 28.0, 46.0, CELL + 28.0))
		mi.visibility_range_begin = MID
		mi.visibility_range_end = 6000.0
		add_child(mi)


func _pile(pile: Dictionary, mesh: ArrayMesh, at: Transform3D, tint: Color) -> void:
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		if not pile.has(m):
			pile[m] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
		var a := mesh.surface_get_arrays(s)
		var base: int = pile[m][0].size()
		pile[m][0].append_array(at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		pile[m][1].append_array(Transform3D(at.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in col.size():
			col[i] *= tint
		pile[m][2].append_array(col)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in idx.size():
			idx[i] += base
		pile[m][3].append_array(idx)


# ---------- chi tiết chung ----------

## Màu sáng đèn sau kính ban đêm; 0 = tối.
func _lit(odds := 0.42) -> Color:
	if _rng.randf() > odds:
		return Color.BLACK
	return [Color("e7cf9c"), Color("d8dccf"), Color("efd9ae"), Color("cbd8df")][_rng.randi() % 4].darkened(_rng.randf() * 0.45)


## Mảng kính có khung: x0..x1, y0..y1 ở mặt phẳng z, quay ra s. cols: số cánh.
func _glaze(x0: float, x1: float, y0: float, y1: float, z: float, s := 1.0, cols := 2, frame := IRON, odds := 0.42) -> void:
	var glow := _lit(odds)
	if _lod == 2:
		_face_q("pane", x0, x1, y0, y1, z + 0.02 * s, glow, s)
		return
	_face_q("wall", x0, x1, y0, y1, z + 0.01 * s, frame, s)
	var w := (x1 - x0) / cols
	for k in cols:
		_face_q("pane", x0 + w * k + 0.05, x0 + w * (k + 1) - 0.05, y0 + 0.06, y1 - 0.06, z + 0.022 * s, glow, s)
	if _lod == 0:
		for k in cols + 1:
			var x := x0 + w * k
			_box3("wall", Vector3(x - 0.035, y0, minf(z, z + 0.07 * s)), Vector3(x + 0.035, y1, maxf(z, z + 0.07 * s)), frame)
		for y: float in [y0 + 0.03, y1 - 0.03]:
			_box3("wall", Vector3(x0, y - 0.035, minf(z, z + 0.07 * s)), Vector3(x1, y + 0.035, maxf(z, z + 0.07 * s)), frame)


## Lan can: "song" song sắt đứng, "kinh" tấm kính tay vịn thép, "ngang" thanh ngang.
func _guard(a: Vector3, b: Vector3, kind := "song", col := BRONZE) -> void:
	var up := Vector3.UP
	var d := b - a
	var n := d.cross(up).normalized()
	if _lod == 2:
		return
	if kind == "kinh":
		for s: float in [-1.0, 1.0]:
			_quad("glass", a + n * 0.01 * s + up * 0.08, b + n * 0.01 * s + up * 0.08, b + n * 0.01 * s + up * 0.98, a + n * 0.01 * s + up * 0.98, n * s, Color("8fa6a6"))
		_bar3(a + up * 1.0, b + up * 1.0, 0.05, Color("9aa0a2"))
		return
	_bar3(a + up * 1.02, b + up * 1.02, 0.06, col)
	_bar3(a + up * 0.1, b + up * 0.1, 0.04, col)
	if _lod == 1: # xa: một tấm lưới màu nhạt thay cho song
		for s: float in [-1.0, 1.0]:
			for k in 3:
				var y := 0.28 + 0.26 * k
				_quad("wall", a + up * y, b + up * y, b + up * (y + 0.05), a + up * (y + 0.05), n * s, col)
		return
	if kind == "ngang":
		for k in 5:
			_bar3(a + up * (0.25 + 0.15 * k), b + up * (0.25 + 0.15 * k), 0.022, col)
		return
	var c := maxi(2, roundi(d.length() / 0.16))
	for k in range(1, c):
		var p := a + d * (float(k) / c)
		for s: float in [-1.0, 1.0]:
			var w := d.normalized() * 0.011
			_quad("bars", p - w + up * 0.1, p + w + up * 0.1, p + w + up * 1.0, p - w + up * 1.0, n * s, col)


func _bar3(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := (b - a).normalized()
	var n := d.cross(Vector3.UP).normalized() * w * 0.5
	var u := Vector3.UP * w * 0.5
	for q: Array in [[n + u, u - n, Vector3.UP], [u - n, -n - u, -n.normalized()], [-n - u, n - u, Vector3.DOWN], [n - u, n + u, n.normalized()]]:
		_quad("wall", a + q[0], a + q[1], b + q[1], b + q[0], q[2], col)


## Khối nhà kín bốn phía không nắp dưới; `top`: màu mái bằng.
func _hull4(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color, top := Color.TRANSPARENT, sides := "tpsf") -> void:
	if sides.contains("t"):
		_face_q("wall", x0, x1, y0, y1, z1, col)
	if sides.contains("s"):
		_face_q("wall", x0, x1, y0, y1, z0, col.darkened(0.03), -1.0)
	if sides.contains("p"):
		_quad("wall", Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3.RIGHT, col.darkened(0.02))
	if sides.contains("f"):
		_quad("wall", Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3.LEFT, col.darkened(0.02))
	if top.a > 0.0:
		_top_q("wall", x0, x1, z0, z1, y1, top)


## Khung hộp nhô ra quanh một ô: dày t, từ z0 ra z1.
func _box_frame(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, t: float, col: Color) -> void:
	_box3("wall", Vector3(x0, y0, z0), Vector3(x0 + t, y1, z1), col)
	_box3("wall", Vector3(x1 - t, y0, z0), Vector3(x1, y1, z1), col)
	_box3("wall", Vector3(x0 + t, y1 - t, z0), Vector3(x1 - t, y1, z1), col)
	_box3("wall", Vector3(x0 + t, y0, z0), Vector3(x1 - t, y0 + t, z1), col)


## Nan ngang hoặc nan đứng che nắng.
func _slats(x0: float, x1: float, y0: float, y1: float, z: float, col: Color, upright := false, step := 0.2) -> void:
	if _lod == 2:
		_face_q("wall", x0, x1, y0, y1, z, col.darkened(0.18))
		return
	if _lod == 1:
		step *= 2.6
	var span := (x1 - x0) if upright else (y1 - y0)
	var n := maxi(2, roundi(span / step))
	var w := span / n * 0.5
	for k in n:
		var c := (x0 if upright else y0) + span * (k + 0.5) / n
		if upright:
			_box3("wall", Vector3(c - w * 0.5, y0, z - 0.06), Vector3(c + w * 0.5, y1, z + 0.06), col)
		else:
			_box3("wall", Vector3(x0, c - w * 0.5, z - 0.05), Vector3(x1, c + w * 0.5, z + 0.05), col)


## Cục nóng điều hòa trên tường, quạt quay ra s.
func _cooler(x: float, y: float, z: float, s: float) -> void:
	if _lod > 0:
		return
	_box3("wall", Vector3(x - 0.42, y, minf(z, z + 0.32 * s)), Vector3(x + 0.42, y + 0.58, maxf(z, z + 0.32 * s)), Color("dcdcd8"))
	_face_q("wall", x - 0.3, x + 0.14, y + 0.07, y + 0.5, z + 0.325 * s, Color("5d6163"), s)


## Chậu cây dài trên ban công, mái.
func _planter_row(x0: float, x1: float, y: float, z: float, col := COAL) -> void:
	if _lod == 2:
		return
	_box3("wall", Vector3(x0, y, z - 0.17), Vector3(x1, y + 0.36, z + 0.17), col)
	var n := maxi(1, roundi((x1 - x0) / 0.55))
	for k in n:
		var x := x0 + (x1 - x0) * (k + 0.5) / n
		var h := _rng.randf_range(0.3, 0.6)
		for a: float in [0.4, 1.97]:
			var o := Vector3(cos(a), 0, sin(a)) * 0.34
			for s: float in [-1.0, 1.0]:
				_quad("leafy", Vector3(x, y + 0.3, z) - o, Vector3(x, y + 0.3, z) + o, Vector3(x, y + 0.36 + h, z) + o * 0.8, Vector3(x, y + 0.36 + h, z) - o * 0.8, (o.cross(Vector3.UP).normalized() * s + Vector3.UP * 0.8).normalized(), Color("56803a").lightened(_rng.randf() * 0.12))


## Nền nhà: đế đá tối, bậc trước cửa, móng ăn sâu xuống đất dốc.
func _base(x0: float, x1: float, z0: float, z1: float, y: float, col := COAL) -> void:
	_hull4(x0, x1, -3.4, y, z0, z1, col, col.lightened(0.12))
	if _lod < 2:
		_box3("wall", Vector3(x0 + 0.1, -0.6, z1), Vector3(x1 - 0.1, y * 0.5, z1 + 0.36), col.lightened(0.08))


## Mặt sau nhà phố: mỗi tầng hai cửa sổ, một ban công nhỏ, ống nước, cục nóng.
func _rear(c: float, z: float, floors: int, y0: float, fh: float, wall: Color) -> void:
	for f in floors:
		var y := y0 + fh * f
		_glaze(c - 2.3, c - 0.9, y + 1.0, y + 2.45, z, -1.0, 2, IRON, 0.3)
		_glaze(c + 0.7, c + 2.0, y + 0.15 if f > 0 else y + 0.15, y + 2.45, z, -1.0, 1, IRON, 0.2)
		if f > 0 and _lod < 2:
			_box3("wall", Vector3(c + 0.3, y - 0.12, z - 0.95), Vector3(c + 2.5, y + 0.05, z), wall.darkened(0.08))
			_guard(Vector3(c + 0.3, y + 0.05, z - 0.92), Vector3(c + 2.5, y + 0.05, z - 0.92), "ngang", IRON)
		_cooler(c - 0.3, y + 1.6, z, -1.0)


# ---------- kiểu A: dãy nhà có thật (ảnh flycam 02/2025) ----------

func _solid_a() -> Array:
	return [[Vector3(-6, -3.4, -14), Vector3(6, 14.0, -1.7)], [Vector3(-6, -3.4, -1.7), Vector3(6, 0.14, 0)], [Vector3(-6, 3.6, -1.7), Vector3(6, 14.0, 0.55)], [Vector3(-6, 14.0, -13.9), Vector3(6, 17.0, -4.6)],
		[Vector3(-6, 0, -1.7), Vector3(-5.6, 3.6, 0)], [Vector3(5.6, 0, -1.7), Vector3(6, 3.6, 0)], [Vector3(-0.3, 0, -1.7), Vector3(0.3, 3.6, 0)]]


func _kind_a() -> void:
	_base(-6.0, 6.0, -14.0, 0.0, 0.14)
	_hull4(-6.0, 6.0, 0.14, 13.9, -14.0, -1.2, WHITE, Color.TRANSPARENT, "psf")
	var z := -1.6
	_face_q("wall", -6.0, 6.0, 0.14, 3.75, z, COAL) # mặt lùi tầng trệt ốp đá tối
	_top_q("wall", -6.0, 6.0, z, 0.0, 3.75, SOFT, -1.0)
	for x: float in [-5.8, -0.0, 5.8]: # trụ đá
		_box3("wall", Vector3(x - (0.23 if x != 0.0 else 0.3), 0.14, z), Vector3(x + (0.23 if x != 0.0 else 0.3), 3.75, 0.0), COAL.lightened(0.05))
	for u: float in [-1.0, 1.0]:
		var c := 3.0 * u
		_glaze(c - 2.35, c + 2.35, 0.2, 3.1, z, 1.0, 4, IRON, 0.6)
		_face_q("wall", c - 2.35, c + 2.35, 3.12, 3.6, z + 0.02, BRONZE)
		# mái kính xanh
		if _lod < 2:
			_quad("glass", Vector3(c - 2.55, 3.35, 0.02), Vector3(c + 2.55, 3.35, 0.02), Vector3(c + 2.55, 3.2, 1.35), Vector3(c - 2.55, 3.2, 1.35), Vector3.UP, Color("86ac9d"))
			_quad("glass", Vector3(c - 2.55, 3.33, 0.02), Vector3(c + 2.55, 3.33, 0.02), Vector3(c + 2.55, 3.18, 1.35), Vector3(c - 2.55, 3.18, 1.35), Vector3.DOWN, Color("6f9486"))
			for k in 4:
				var x := c - 2.5 + 5.0 * k / 3.0
				_bar3(Vector3(x, 3.3, 0.0), Vector3(x, 3.15, 1.35), 0.05, IRON)
			_box3("bulb", Vector3(c - 0.5, 3.66, -0.9), Vector3(c + 0.5, 3.72, -0.75), Color("ffe2ad"))
		# tầng hai: cửa kính lùi, ban công suốt
		_glaze(c - 2.5, c + 2.5, 4.15, 6.75, -1.2, 1.0, 4, BRONZE)
		# tầng ba, tư: khung hộp trắng nhô ra, nan che nắng phía ngoài
		var a := minf(1.35 * u, 5.95 * u)
		var b := maxf(1.35 * u, 5.95 * u)
		_glaze(a + 0.4, b - 0.4, 7.85, 10.15, -0.9, 1.0, 3, BRONZE)
		_glaze(a + 0.4, b - 0.4, 11.0, 13.1, -0.9, 1.0, 3, BRONZE)
		_face_q("wall", a, b, 7.4, 13.75, -0.93, WHITE.darkened(0.05))
		_box3("wall", Vector3(a + 0.3, 10.35, -0.95), Vector3(b - 0.3, 10.75, 0.42), WHITE)
		if _lod < 2:
			_box_frame(a, b, 7.4, 13.75, -1.2, 0.55, 0.3, WHITE)
			_guard(Vector3(a + 0.3, 7.7, 0.38), Vector3(b - 0.3, 7.7, 0.38))
			_guard(Vector3(a + 0.3, 10.75, 0.38), Vector3(b - 0.3, 10.75, 0.38))
		else:
			_box3("wall", Vector3(a, 13.35, -0.95), Vector3(b, 13.75, 0.55), WHITE)
			_box3("wall", Vector3(a, 7.4, -0.95), Vector3(b, 7.8, 0.55), WHITE)
		var out := 4.35 * u
		_slats(minf(out, 5.65 * u), maxf(out, 5.65 * u), 7.75, 10.3, 0.3, Color("c9c8c2"))
		_slats(minf(out, 5.65 * u), maxf(out, 5.65 * u), 10.85, 13.4, 0.3, Color("c9c8c2"))
		_rear(c, -14.0, 4, 0.14, 3.4, WHITE)
		if _lod == 0: # cửa sổ nhỏ, nẹp nâu ở hồi nhà
			for f in 3:
				_quad("wall", Vector3(6.012 * u, 4.6 + 3.3 * f, -8.6), Vector3(6.012 * u, 4.6 + 3.3 * f, -7.7), Vector3(6.012 * u, 6.0 + 3.3 * f, -7.7), Vector3(6.012 * u, 6.0 + 3.3 * f, -8.6), Vector3(u, 0, 0), IRON)
		_quad("wall", Vector3(6.01 * u, 3.9, -2.9), Vector3(6.01 * u, 3.9, -2.0), Vector3(6.01 * u, 13.4, -2.0), Vector3(6.01 * u, 13.4, -2.9), Vector3(u, 0, 0), BRONZE)
	_face_q("wall", -6.0, 6.0, 3.75, 7.4, -1.2, WHITE)
	_box3("wall", Vector3(-6.0, 3.72, -1.6), Vector3(6.0, 4.0, 0.5), WHITE)
	_guard(Vector3(-5.9, 4.0, 0.42), Vector3(5.9, 4.0, 0.42))
	_box3("wall", Vector3(-0.09, 4.0, -1.2), Vector3(0.09, 7.4, 0.45), WHITE)
	# dải giữa màu nâu đậm có khe cửa sổ
	_box3("wall", Vector3(-1.36, 7.3, -1.2), Vector3(1.36, 13.75, 0.1), BRONZE)
	for u: float in [-1.0, 1.0]:
		_glaze(0.7 * u - 0.28, 0.7 * u + 0.28, 7.9, 13.2, 0.1, 1.0, 1, BRONZE.darkened(0.2), 0.7)
	_roof_a()


func _roof_a() -> void:
	var y0 := 13.75
	# mái trước dốc ra phố
	_quad("roof", Vector3(-6.0, y0, 0.6), Vector3(6.0, y0, 0.6), Vector3(6.0, 16.0, -4.8), Vector3(-6.0, 16.0, -4.8), Vector3(0, 5.4, 2.25).normalized(), TILES)
	_quad("wall", Vector3(-6.0, y0 - 0.25, 0.62), Vector3(6.0, y0 - 0.25, 0.62), Vector3(6.0, y0, 0.62), Vector3(-6.0, y0, 0.62), Vector3.BACK, SOFT)
	# tường lấy sáng, mái sau cao hơn dốc về phía sau
	_face_q("wall", -6.0, 6.0, 15.9, 17.35, -4.8, WHITE)
	for u: float in [-1.0, 1.0]:
		_glaze(3.0 * u - 2.2, 3.0 * u + 2.2, 16.35, 17.0, -4.8, 1.0, 5, IRON, 0.1)
	_quad("roof", Vector3(-6.05, 17.5, -4.3), Vector3(6.05, 17.5, -4.3), Vector3(6.05, 13.85, -14.4), Vector3(-6.05, 13.85, -14.4), Vector3(0, 10.1, -3.65).normalized(), TILES.darkened(0.04))
	_quad("wall", Vector3(-6.05, 17.3, -4.3), Vector3(6.05, 17.3, -4.3), Vector3(6.05, 17.5, -4.3), Vector3(-6.05, 17.5, -4.3), Vector3.BACK, SOFT)
	_quad("wall", Vector3(-6.05, 17.3, -4.3), Vector3(6.05, 17.3, -4.3), Vector3(6.05, 17.3, -4.8), Vector3(-6.05, 17.3, -4.8), Vector3.DOWN, SOFT)
	for s: float in [-1.0, 1.0]: # hồi nhà trắng cao hơn mái
		var x := 6.0 * s
		_quad("wall", Vector3(x, y0, 0.5), Vector3(x, y0, -4.8), Vector3(x, 16.3, -4.8), Vector3(x, 14.1, 0.5), Vector3(s, 0, 0), WHITE)
		_quad("wall", Vector3(x, 13.7, -4.8), Vector3(x, 13.7, -14.0), Vector3(x, 14.2, -14.0), Vector3(x, 17.55, -4.8), Vector3(s, 0, 0), WHITE)
	if _lod < 2: # sống phân cách hai nhà
		_quad("wall", Vector3(-0.16, y0 + 0.14, 0.6), Vector3(0.16, y0 + 0.14, 0.6), Vector3(0.16, 16.14, -4.8), Vector3(-0.16, 16.14, -4.8), Vector3(0, 0.92, 0.38), STONE)
		_quad("wall", Vector3(-0.16, 17.62, -4.3), Vector3(0.16, 17.62, -4.3), Vector3(0.16, 13.98, -14.4), Vector3(-0.16, 13.98, -14.4), Vector3(0, 0.94, -0.34), STONE)


# ---------- kiểu B: hai nhà phố trắng gỗ, mái bằng trồng cây ----------

func _solid_b() -> Array:
	return [[Vector3(-6, -3.4, -14), Vector3(6, 14.3, -1.5)], [Vector3(-6, -3.4, -1.5), Vector3(6, 0.14, 0)], [Vector3(-6, 3.6, -1.5), Vector3(6, 11.0, 0.7)]]


func _kind_b() -> void:
	_base(-6.0, 6.0, -14.0, 0.0, 0.14, Color("55534f"))
	_hull4(-6.0, 6.0, 0.14, 11.0, -14.0, -1.5, WHITE, Color("a7a39a"), "psft")
	for u: float in [-1.0, 1.0]:
		var c := 3.0 * u
		var flip := u
		# tầng trệt: cửa kính, mảng gỗ, mái hiên bê tông mỏng
		_glaze(c - 2.7, c + 1.0, 0.2, 3.0, -1.5, 1.0, 3, IRON, 0.55)
		_face_q("wall", c + 1.15, c + 2.8, 0.14, 3.0, -1.47, TIMBER)
		if _lod == 0:
			for k in 7:
				_box3("wall", Vector3(c + 1.2 + 0.23 * k, 0.16, -1.48), Vector3(c + 1.36 + 0.23 * k, 2.98, -1.42), TIMBER.darkened(0.06 * (k % 3)))
			_box3("wall", Vector3(c + 2.42, 1.0, -1.43), Vector3(c + 2.47, 1.5, -1.36), Color("c9c9c4"))
			_box3("bulb", Vector3(c - 0.6, 3.5, -0.8), Vector3(c + 0.6, 3.56, -0.65), Color("ffe2ad"))
		_box3("wall", Vector3(c - 2.98, 3.56, -1.5), Vector3(c + 2.98, 3.78, 0.95 if u > 0 else 0.6), WHITE)
		# tầng hai lệch: một bên hộp gỗ nhô, một bên ban công kính
		var lo := c - 2.95
		var hi := c + 2.95
		if u < 0.0:
			_box_room(lo, hi, 3.78, 7.35, 0.7, TIMBER.lightened(0.05))
			_balcony(lo, hi, 7.35, 11.0, 0.55, "kinh", WHITE)
		else:
			_balcony(lo, hi, 3.78, 7.35, 0.8, "kinh", WHITE)
			_box_room(lo, hi, 7.35, 11.0, 0.7, Color("e2dfd6"))
			_slats(c + 0.9, c + 2.7, 7.6, 10.75, 0.8, TIMBER, true, 0.22)
		_rear(c, -14.0, 3, 0.14, 3.6, WHITE)
		# tum lùi, sân thượng có giàn gỗ
		_hull4(c - 2.95, c + 2.95, 11.0, 14.2, -13.8, -5.6, SOFT if u > 0 else WHITE, Color("a7a39a"))
		_glaze(c - 2.3, c + 2.3, 11.1, 13.5, -5.6, 1.0, 4, IRON, 0.4)
		_box3("wall", Vector3(c - 3.0, 14.1, -13.9), Vector3(c + 3.0, 14.35, -4.4), WHITE)
		_guard(Vector3(c - 2.95, 11.0, 0.45), Vector3(c + 2.95, 11.0, 0.45), "kinh")
		_planter_row(c - 2.7, c + 2.7, 11.0, 0.1, SOFT)
		if _lod < 2:
			for k in 6:
				var x := c - 2.6 + 5.2 * k / 5.0
				_box3("wall", Vector3(x - 0.05, 13.55, -4.6), Vector3(x + 0.05, 13.72, -1.2), TIMBER)
			for x: float in [c - 2.6, c + 2.6]:
				_box3("wall", Vector3(x - 0.07, 11.0, -1.35), Vector3(x + 0.07, 13.72, -1.21), TIMBER)
		if _lod == 0:
			_steel_tank(Vector3(c + 1.5 * flip, 14.35, -11.0))
			_side_windows(6.0 * u, u, 3, 3.9)
	_box3("wall", Vector3(-0.08, 3.78, -1.5), Vector3(0.08, 11.6, 0.72), WHITE)


## Phòng nhô ra phố: hộp ốp màu, cửa kính lớn.
func _box_room(x0: float, x1: float, y0: float, y1: float, z: float, col: Color) -> void:
	_hull4(x0, x1, y0, y1, -1.5, z, col, col, "tpf")
	_top_q("wall", x0, x1, -1.5, z, y0, SOFT, -1.0)
	_glaze(x0 + 0.5, x0 + 3.4, y0 + 0.5, y1 - 0.5, z, 1.0, 2, IRON, 0.5)
	_glaze(x0 + 3.9, x1 - 0.5, y0 + 0.5, y1 - 0.5, z, 1.0, 1, IRON, 0.5)


## Ban công lùi, cửa kính suốt, khung trắng.
func _balcony(x0: float, x1: float, y0: float, y1: float, z: float, rail: String, col: Color) -> void:
	_box3("wall", Vector3(x0, y0 - 0.02, -1.5), Vector3(x1, y0 + 0.16, z), col)
	_glaze(x0 + 0.3, x1 - 0.3, y0 + 0.18, y1 - 0.75, -1.5, 1.0, 4, IRON)
	_box3("wall", Vector3(x0, y1 - 0.22, -1.5), Vector3(x1, y1, z), col)
	_guard(Vector3(x0 + 0.05, y0 + 0.16, z - 0.08), Vector3(x1 - 0.05, y0 + 0.16, z - 0.08), rail)
	_planter_row(x0 + 0.4, x0 + 2.2, y0 + 0.16, z - 0.35, SOFT)


func _steel_tank(p: Vector3) -> void:
	_turned("steel", p + Vector3(0, 0.5, 0), [[0.62, 0.0], [0.62, 1.25], [0.5, 1.42], [0.0, 1.5]], 12, Color("b9bec1"))
	_box3("steel", p + Vector3(-0.5, 0.0, -0.5), p + Vector3(0.5, 0.5, 0.5), Color("7d8285"))


## Cửa sổ nhỏ ở hồi nhà phía s.
func _side_windows(x: float, s: float, floors: int, y0: float) -> void:
	for f in floors:
		for z: float in [-4.4, -9.6]:
			var y := y0 + 3.5 * f + 0.9
			_quad("wall", Vector3(x + 0.012 * s, y, z), Vector3(x + 0.012 * s, y, z + 0.9), Vector3(x + 0.012 * s, y + 1.3, z + 0.9), Vector3(x + 0.012 * s, y + 1.3, z), Vector3(s, 0, 0), IRON)
			_quad("pane", Vector3(x + 0.02 * s, y + 0.06, z + 0.06), Vector3(x + 0.02 * s, y + 0.06, z + 0.84), Vector3(x + 0.02 * s, y + 1.24, z + 0.84), Vector3(x + 0.02 * s, y + 1.24, z + 0.06), Vector3(s, 0, 0), _lit(0.3))


# ---------- kiểu C: khung lớn xám trắng, tầng áp mái dốc một phía ----------

func _solid_c() -> Array:
	return [[Vector3(-6, -3.4, -14), Vector3(6, 11.0, -1.4)], [Vector3(-6, -3.4, -1.4), Vector3(6, 0.14, 0)], [Vector3(-6, 3.5, -1.4), Vector3(6, 11.6, 0.6)], [Vector3(-6, 11.0, -14), Vector3(6, 14.4, -4.5)]]


func _kind_c() -> void:
	var grey := Color("9a9c9d")
	_base(-6.0, 6.0, -14.0, 0.0, 0.14)
	_hull4(-6.0, 6.0, 0.14, 11.0, -14.0, -1.4, grey.lightened(0.45), Color("a7a39a"), "psft")
	for u: float in [-1.0, 1.0]:
		var c := 3.0 * u
		var lo := c - 2.95
		var hi := c + 2.95
		var skin := WHITE if u > 0 else grey.darkened(0.25)
		_face_q("wall", lo, hi, 0.14, 3.5, -1.38, grey.darkened(0.35))
		_glaze(c - 2.5, c + 0.9, 0.2, 2.9, -1.36, 1.0, 3, IRON, 0.55)
		_glaze(c + 1.3, c + 2.4, 0.2, 2.6, -1.36, 1.0, 1, TIMBER.darkened(0.2), 0.3)
		if _lod < 2:
			_box3("wall", Vector3(c - 2.7, 3.0, -1.4), Vector3(c + 2.7, 3.12, 0.8), IRON) # mái hiên thép mỏng
		if _lod == 0:
			_box3("bulb", Vector3(c + 1.5, 2.86, -0.7), Vector3(c + 2.2, 2.9, -0.55), Color("ffe2ad"))
		# khung lớn ôm hai tầng
		if _lod < 2:
			_box_frame(lo, hi, 3.5, 11.6, -1.4, 0.6, 0.32, skin)
		else:
			_box3("wall", Vector3(lo, 3.5, -1.4), Vector3(hi, 3.9, 0.6), skin)
			_box3("wall", Vector3(lo, 11.2, -1.4), Vector3(hi, 11.6, 0.6), skin)
		for f in 2:
			var y := 3.82 + 3.6 * f
			_glaze(lo + 0.5, hi - 0.5, y + 0.1, y + 2.75, -1.38, 1.0, 4, IRON)
			if f > 0:
				_box3("wall", Vector3(lo + 0.3, y - 0.2, -1.4), Vector3(hi - 0.3, y + 0.02, 0.45), skin)
			_guard(Vector3(lo + 0.35, y + 0.02, 0.38), Vector3(hi - 0.35, y + 0.02, 0.38), "ngang" if u > 0 else "kinh", IRON)
		var side := lo + 0.35 if u < 0 else hi - 2.05
		_slats(side, side + 1.7, 3.85, 11.25, 0.42, TIMBER if u > 0 else Color("cfd0cc"), true, 0.2)
		_planter_row(c - 0.8, c + 1.0, 3.84, 0.1)
		_rear(c, -14.0, 3, 0.14, 3.6, WHITE)
		# tầng mái: tường kính, mái dốc một phía lợp tấm sẫm
		_hull4(c - 2.95, c + 2.95, 11.0, 13.3, -13.8, -4.6, WHITE, Color.TRANSPARENT, "psft")
		_glaze(c - 2.4, c + 2.4, 11.1, 13.2, -4.6, 1.0, 4, IRON, 0.35)
	_quad("roof", Vector3(-6.2, 14.5, -3.4), Vector3(6.2, 14.5, -3.4), Vector3(6.2, 13.2, -14.4), Vector3(-6.2, 13.2, -14.4), Vector3(0, 11.0, -1.3).normalized(), TILES)
	_quad("wall", Vector3(-6.2, 14.3, -3.4), Vector3(6.2, 14.3, -3.4), Vector3(6.2, 13.0, -14.4), Vector3(-6.2, 13.0, -14.4), Vector3.DOWN, SOFT)
	_box3("wall", Vector3(-6.2, 14.25, -3.45), Vector3(6.2, 14.52, -3.3), IRON)
	_face_q("wall", -5.95, 5.95, 13.2, 14.35, -4.6, WHITE)
	for s: float in [-1.0, 1.0]:
		_quad("wall", Vector3(5.95 * s, 13.2, -4.6), Vector3(5.95 * s, 13.2, -13.8), Vector3(5.95 * s, 13.25, -13.8), Vector3(5.95 * s, 14.35, -4.6), Vector3(s, 0, 0), WHITE)
		if _lod == 0:
			_side_windows(6.0 * s, s, 3, 3.9)
	_guard(Vector3(-5.9, 11.0, -1.2), Vector3(5.9, 11.0, -1.2), "kinh")
	if _lod < 2:
		for x: float in [-5.6, -0.1, 5.6]:
			_box3("wall", Vector3(x, 11.0, -3.6), Vector3(x + 0.14, 14.3, -3.46), IRON)


# ---------- kiểu D: nhà mặt đại lộ năm tầng ----------

func _solid_d() -> Array:
	return [[Vector3(-6, -3.4, -14), Vector3(6, 17.9, -1.0)], [Vector3(-6, -3.4, -1.0), Vector3(6, 0.14, 0)], [Vector3(-6, 4.0, -1.0), Vector3(6, 17.9, 0.4)]]


func _kind_d() -> void:
	var band := WHITE
	_base(-6.0, 6.0, -14.0, 0.0, 0.14, Color("4b4845"))
	_hull4(-6.0, 6.0, 0.14, 17.4, -14.0, -1.0, SOFT, Color("a7a39a"), "psft")
	_glaze(-5.5, -1.3, 0.2, 3.6, -0.98, 1.0, 4, IRON, 0.75)
	_glaze(1.3, 5.5, 0.2, 3.6, -0.98, 1.0, 4, IRON, 0.75)
	_glaze(-0.9, 0.9, 0.2, 3.0, -0.98, 1.0, 2, TIMBER.darkened(0.25), 0.9)
	_box3("wall", Vector3(-6.0, 3.75, -1.0), Vector3(6.0, 4.1, 1.3), band)
	if _lod < 2:
		_box3("wall", Vector3(-6.0, 3.6, 1.2), Vector3(6.0, 3.95, 1.34), BRONZE)
		for x: float in [-5.7, 5.7]:
			_box3("wall", Vector3(x - 0.16, 0.14, 0.65), Vector3(x + 0.16, 3.75, 0.97), Color("6d6963"))
	if _lod == 0:
		for x: float in [-3.4, 0.0, 3.4]:
			_box3("bulb", Vector3(x - 0.5, 3.69, 0.2), Vector3(x + 0.5, 3.74, 0.35), Color("ffe2ad"))
	for f in 4:
		var y := 4.1 + 3.35 * f
		_glaze(-5.5, -1.9, y + 0.25, y + 2.7, -0.98, 1.0, 3, BRONZE)
		_glaze(1.9, 5.5, y + 0.25, y + 2.7, -0.98, 1.0, 3, BRONZE)
		_box3("wall", Vector3(-6.0, y + 2.95, -1.0), Vector3(6.0, y + 3.35, 0.45), band)
		_guard(Vector3(-5.95, y, 0.35), Vector3(-1.75, y, 0.35), "kinh")
		_guard(Vector3(1.75, y, 0.35), Vector3(5.95, y, 0.35), "kinh")
		if f % 2 == 0:
			_planter_row(-5.6, -3.6, y, 0.1, SOFT)
		else:
			_planter_row(3.6, 5.6, y, 0.1, SOFT)
	_box3("wall", Vector3(-1.7, 4.1, -1.0), Vector3(1.7, 17.9, 0.55), TIMBER.darkened(0.08)) # trục giữa ốp gỗ, dải kính đứng
	_glaze(-0.75, 0.75, 4.6, 17.2, 0.55, 1.0, 1, IRON, 0.8)
	_slats(-1.6, -0.85, 4.3, 17.6, 0.62, TIMBER.lightened(0.08), true, 0.19)
	_slats(0.85, 1.6, 4.3, 17.6, 0.62, TIMBER.lightened(0.08), true, 0.19)
	for u: float in [-1.0, 1.0]:
		_rear(3.0 * u, -14.0, 5, 0.14, 3.4, SOFT)
		if _lod == 0:
			_side_windows(6.0 * u, u, 4, 4.0)
	# tường chắn mái, tum, giàn
	_box3("wall", Vector3(-6.0, 17.4, -14.0), Vector3(-5.8, 18.2, 0.45), band)
	_box3("wall", Vector3(5.8, 17.4, -14.0), Vector3(6.0, 18.2, 0.45), band)
	_box3("wall", Vector3(-5.8, 17.4, 0.25), Vector3(5.8, 18.2, 0.45), band)
	_hull4(-2.4, 2.4, 17.4, 20.2, -12.5, -6.5, WHITE, Color("a7a39a"))
	if _lod < 2:
		_box3("wall", Vector3(-3.0, 20.1, -13.0), Vector3(3.0, 20.35, -5.4), band)
		for k in 9:
			_box3("wall", Vector3(-5.6 + 1.38 * k, 20.0, -5.4), Vector3(-5.5 + 1.38 * k, 20.16, -0.6), BRONZE)
		for x: float in [-5.6, 5.5]:
			_box3("wall", Vector3(x, 17.4, -0.8), Vector3(x + 0.12, 20.1, -0.68), BRONZE)
			_box3("wall", Vector3(x, 17.4, -5.4), Vector3(x + 0.12, 20.1, -5.28), BRONZE)
	if _lod == 0:
		_steel_tank(Vector3(-4.2, 17.4, -10.5))
		_steel_tank(Vector3(4.2, 17.4, -10.5))


# ---------- biệt thự: U mái dốc hai khối, V khối trắng so le, W chữ L gỗ đá ----------

func _solid_v() -> Array:
	return [[Vector3(-6, -3.4, -11), Vector3(6, 3.5, -1.2)], [Vector3(-6, 3.4, -11), Vector3(3.4, 7.1, 1.2)], [Vector3(-6, -3.4, -1.2), Vector3(6, 0.2, 0)]]


func _kind_v() -> void:
	_base(-6.0, 6.0, -11.0, 0.0, 0.2, Color("77746d"))
	_hull4(-6.0, 6.0, 0.2, 3.5, -11.0, -1.2, WHITE, Color("a7a39a"), "tpsf")
	_glaze(-5.4, -1.2, 0.3, 3.0, -1.2, 1.0, 4, IRON, 0.6)
	_face_q("wall", -0.9, 1.0, 0.2, 3.1, -1.18, TIMBER)
	_glaze(1.5, 5.6, 0.2, 2.8, -1.2, 1.0, 1, Color("6a6d70"), 0.0) # cửa ga ra
	if _lod < 2:
		_face_q("wall", 1.55, 5.55, 0.25, 2.75, -1.12, Color("85888a"))
		for k in 5:
			_box3("wall", Vector3(1.5, 0.7 + 0.45 * k, -1.13), Vector3(5.6, 0.74 + 0.45 * k, -1.08), Color("6a6d70"))
	# khối trên nhô về phía trước, khung trắng
	_hull4(-6.0, 3.4, 3.5, 7.0, -11.0, 0.9, WHITE, Color("a7a39a"), "psf")
	_face_q("wall", -6.0, 3.4, 3.5, 7.0, 0.2, SOFT)
	_top_q("wall", -6.0, 3.4, -1.2, 0.9, 3.5, WHITE.darkened(0.04), -1.0)
	_glaze(-5.4, -1.5, 3.75, 6.45, 0.2, 1.0, 3, IRON)
	_glaze(-0.9, 2.8, 3.75, 6.45, 0.2, 1.0, 3, IRON)
	_box3("wall", Vector3(-6.15, 3.3, -11.0), Vector3(3.55, 3.55, 1.25), WHITE)
	_box3("wall", Vector3(-6.15, 6.85, -11.15), Vector3(3.55, 7.15, 1.25), WHITE)
	_box3("wall", Vector3(-6.15, 3.55, 0.2), Vector3(-5.9, 6.85, 1.25), WHITE)
	_box3("wall", Vector3(3.3, 3.55, 0.2), Vector3(3.55, 6.85, 1.25), WHITE)
	_slats(1.2, 3.25, 3.6, 6.8, 1.0, TIMBER, true, 0.21)
	_guard(Vector3(-5.9, 3.55, 1.12), Vector3(1.2, 3.55, 1.12), "kinh")
	# sân thượng trên ga ra
	_guard(Vector3(3.6, 3.5, -1.3), Vector3(5.95, 3.5, -1.3), "kinh")
	_guard(Vector3(5.95, 3.5, -1.3), Vector3(5.95, 3.5, -10.9), "kinh")
	_planter_row(3.9, 5.7, 3.5, -1.7, SOFT)
	_quad("pane", Vector3(3.42, 3.7, -9.5), Vector3(3.42, 3.7, -4.5), Vector3(3.42, 6.2, -4.5), Vector3(3.42, 6.2, -9.5), Vector3.RIGHT, _lit())
	_villa_rear(-6.0, 3.4, 6.0)
	if _lod == 0:
		_box3("bulb", Vector3(-0.3, 3.2, 0.2), Vector3(0.4, 3.26, 0.35), Color("ffe2ad"))
		_steel_tank(Vector3(-3.5, 7.15, -9.2))


func _villa_rear(x0: float, x1: float, wide: float) -> void:
	_glaze(x0 + 0.8, x0 + 4.6, 0.3, 2.9, -11.0, -1.0, 4, IRON, 0.4)
	_glaze(wide - 3.4, wide - 1.6, 1.1, 2.6, -11.0, -1.0, 2, IRON, 0.3)
	for k in 2:
		var c := lerpf(x0, x1, 0.28 + 0.46 * k)
		_glaze(c - 1.2, c + 1.2, 4.2, 6.2, -11.0, -1.0, 2, IRON, 0.35)
	_cooler(wide - 0.8, 1.8, -11.0, -1.0)


func _solid_w() -> Array:
	return [[Vector3(-6, -3.4, -11), Vector3(0.6, 7.6, 0.4)], [Vector3(0.6, -3.4, -11), Vector3(6, 3.6, -3.4)], [Vector3(-6, -3.4, -3.4), Vector3(6, 0.2, 0)]]


func _kind_w() -> void:
	var rock := Color("817c74")
	_base(-6.0, 6.0, -11.0, 0.0, 0.2, Color("77746d"))
	_hull4(-6.0, 0.6, 0.2, 7.2, -11.0, 0.0, WHITE, Color("a7a39a"))
	_hull4(0.6, 6.0, 0.2, 3.5, -11.0, -3.4, SOFT, Color("a7a39a"), "tpsf")
	_box3("stonework", Vector3(-6.12, 0.2, -4.5), Vector3(-4.6, 7.9, 0.4), rock) # trụ đá suốt hai tầng
	_glaze(-4.3, 0.2, 0.3, 3.0, 0.0, 1.0, 4, IRON, 0.6)
	_glaze(-4.3, 0.2, 3.95, 6.6, 0.0, 1.0, 4, IRON, 0.45)
	_box3("wall", Vector3(-4.6, 3.35, 0.0), Vector3(0.9, 3.65, 1.3), WHITE)
	_guard(Vector3(-4.55, 3.65, 1.2), Vector3(0.85, 3.65, 1.2), "kinh")
	_guard(Vector3(0.85, 3.65, 1.2), Vector3(0.85, 3.65, 0.0), "kinh")
	_box3("wall", Vector3(-4.7, 7.1, -11.4), Vector3(1.5, 7.35, 1.6), WHITE) # mái bằng đua rộng, trần gỗ
	_top_q("wall", -4.7, 1.5, -11.4, 1.6, 7.09, TIMBER, -1.0)
	_glaze(1.0, 3.4, 0.3, 3.0, -3.4, 1.0, 2, IRON, 0.6)
	_face_q("wall", 3.7, 5.0, 0.2, 2.9, -3.38, TIMBER)
	_box3("wall", Vector3(0.6, 3.35, -3.4), Vector3(6.2, 3.6, -0.4), WHITE) # hiên xe
	for x: float in [5.7]:
		_box3("wall", Vector3(x, 0.2, -0.9), Vector3(x + 0.25, 3.35, -0.65), TIMBER)
	_guard(Vector3(0.75, 3.6, -0.5), Vector3(6.1, 3.6, -0.5), "kinh")
	_guard(Vector3(6.1, 3.6, -0.5), Vector3(6.1, 3.6, -10.9), "kinh")
	_planter_row(2.0, 5.6, 3.6, -0.9, COAL)
	_quad("pane", Vector3(0.62, 3.8, -8.5), Vector3(0.62, 3.8, -4.0), Vector3(0.62, 6.4, -4.0), Vector3(0.62, 6.4, -8.5), Vector3.RIGHT, _lit())
	_villa_rear(-6.0, 0.6, 6.0)
	if _lod < 2:
		for k in 6: # giàn gỗ trên sân thượng
			_box3("wall", Vector3(0.7, 6.3, -9.6 + 0.95 * k), Vector3(5.6, 6.45, -9.5 + 0.95 * k), TIMBER)
		_box3("wall", Vector3(5.5, 3.6, -9.6), Vector3(5.64, 6.3, -9.46), TIMBER)
		_box3("wall", Vector3(5.5, 3.6, -4.8), Vector3(5.64, 6.3, -4.66), TIMBER)
	if _lod == 0:
		_box3("bulb", Vector3(3.9, 3.28, -2.2), Vector3(4.7, 3.34, -2.05), Color("ffe2ad"))


func _solid_u() -> Array:
	return [[Vector3(-6, -3.4, -11), Vector3(0.2, 9.0, -0.4)], [Vector3(0.2, -3.4, -10.4), Vector3(6, 7.4, -2.2)], [Vector3(-6, -3.4, -2.2), Vector3(6, 0.2, 0)]]


func _kind_u() -> void:
	_base(-6.0, 6.0, -11.0, 0.0, 0.2, Color("77746d"))
	_hull4(-6.0, 0.2, 0.2, 6.6, -11.0, -0.4, WHITE)
	_hull4(0.2, 6.0, 0.2, 6.2, -10.4, -2.2, Color("a9a7a1"))
	_gable3(-6.0, 0.2, 6.6, 9.4, -11.0, -0.4, WHITE)
	_glaze(-5.3, -0.5, 0.3, 3.0, -0.4, 1.0, 4, IRON, 0.6)
	_glaze(-5.0, -0.8, 3.75, 6.3, -0.4, 1.0, 3, IRON, 0.45)
	_glaze(-3.9, -1.9, 6.7, 7.9, -0.4, 1.0, 2, IRON, 0.35)
	_box3("wall", Vector3(-5.6, 3.35, -0.4), Vector3(-0.2, 3.6, 0.9), WHITE)
	_guard(Vector3(-5.55, 3.6, 0.8), Vector3(-0.25, 3.6, 0.8), "ngang", IRON)
	# khối thấp: mái dốc một phía, tường gỗ
	_quad("roof", Vector3(0.1, 7.7, -1.5), Vector3(6.5, 6.2, -1.5), Vector3(6.5, 6.2, -10.9), Vector3(0.1, 7.7, -10.9), Vector3(0.23, 0.97, 0), TILES)
	_quad("wall", Vector3(0.1, 7.5, -1.5), Vector3(6.5, 6.0, -1.5), Vector3(6.5, 6.0, -10.9), Vector3(0.1, 7.5, -10.9), Vector3(-0.23, -0.97, 0), TIMBER)
	_quad("wall", Vector3(0.1, 7.45, -1.49), Vector3(6.5, 5.95, -1.49), Vector3(6.5, 6.22, -1.49), Vector3(0.1, 7.72, -1.49), Vector3.BACK, IRON)
	for s: float in [-1.0, 1.0]:
		var z := -2.2 if s > 0 else -10.4
		_tri("wall", Vector3(0.2, 6.2, z), Vector3(5.8, 6.2, z), Vector3(0.2, 7.5, z), Vector3(0, 0, s), Color("a9a7a1"))
	_glaze(0.8, 2.6, 0.2, 2.9, -2.2, 1.0, 1, TIMBER.darkened(0.15), 0.5)
	_glaze(3.0, 5.5, 0.9, 2.9, -2.2, 1.0, 2, IRON, 0.5)
	_face_q("wall", 0.4, 5.8, 3.4, 6.1, -2.18, TIMBER)
	_glaze(1.0, 5.2, 3.8, 5.8, -2.16, 1.0, 3, IRON, 0.4)
	if _lod < 2:
		_box3("wall", Vector3(0.4, 3.05, -2.2), Vector3(5.8, 3.2, -0.7), IRON)
	_villa_rear(-6.0, 0.2, 6.0)
	if _lod == 0:
		_box3("bulb", Vector3(1.4, 3.0, -1.4), Vector3(2.0, 3.05, -1.25), Color("ffe2ad"))


## Mái hai dốc hiện đại sát tường, sống mái dọc trục z, hồi quay ra phố.
func _gable3(x0: float, x1: float, y: float, top: float, z0: float, z1: float, wall: Color) -> void:
	var xm := (x0 + x1) * 0.5
	var w := (x1 - x0) * 0.5
	var r := top - y
	for s: float in [-1.0, 1.0]:
		var e := xm + s * (w + 0.18)
		var ye := y - r * 0.18 / w
		_quad("roof", Vector3(e, ye + 0.2, z0 - 0.3), Vector3(e, ye + 0.2, z1 + 0.45), Vector3(xm, top + 0.2, z1 + 0.45), Vector3(xm, top + 0.2, z0 - 0.3), Vector3(s * r, w, 0).normalized(), TILES)
		for g: float in [-1.0, 1.0]:
			var z := z1 + 0.45 if g > 0 else z0 - 0.3
			_quad("wall", Vector3(e, ye - 0.08, z), Vector3(e, ye + 0.21, z), Vector3(xm, top + 0.21, z), Vector3(xm, top - 0.08, z), Vector3(0, 0, g), WHITE)
	_tri("wall", Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(xm, top, z1), Vector3.BACK, wall)
	_tri("wall", Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(xm, top, z0), Vector3.FORWARD, wall)


# ---------- lan can kè, cầu, bậc xuống nước ----------

func _pt3(a: Array, k: int) -> Vector3:
	return Vector3(float(a[k]), float(a[k + 2]), -float(a[k + 1]))


func _railings() -> void:
	var skip := {}
	for i: int in _landings():
		skip[i] = true
	var groups := {}
	for i in info.rails.size():
		if skip.has(i):
			continue
		var r: Array = info.rails[i]
		var key := Vector2i(floori(float(r[0]) / 130.0), floori(float(r[1]) / 130.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(r)
	_lod = 0
	for key: Vector2i in groups:
		_mass("QuayRail_%d_%d" % [key.x, key.y], func() -> void:
			for r: Array in groups[key]:
				var a := _pt3(r, 0)
				var b := _pt3(r, 3)
				var n := maxi(1, roundi(a.distance_to(b) / 2.0))
				for k in n:
					var p := a.lerp(b, float(k) / n)
					_box3("trim", p + Vector3(-0.045, -0.05, -0.045), p + Vector3(0.045, 1.05, 0.045), Color("4a4d4f"))
				for y: float in [0.35, 0.68]:
					_strut(a + Vector3.UP * y, b + Vector3.UP * y, 0.028, Color("5d6163"))
				_strut(a + Vector3.UP * 1.05, b + Vector3.UP * 1.05, 0.06, Color("3d4042"))
				_solid(a, b, b + Vector3.UP * 1.1, a + Vector3.UP * 1.1), 900.0, 190.0)
	_mass("Bridges", func() -> void:
		for r: Array in info.bridge:
			var a := _pt3(r, 0)
			var b := _pt3(r, 3)
			var o := Vector3(float(r[6]), 0, -float(r[7]))
			_solid(a, b, b + Vector3.UP * 1.1, a + Vector3.UP * 1.1)
			for p: Vector3 in [a, b]:
				_box3("granite", p + Vector3(-0.2, -0.1, -0.2), p + Vector3(0.2, 1.25, 0.2), Color("b4b0a6"))
				_box3("granite", p + Vector3(-0.26, 1.25, -0.26), p + Vector3(0.26, 1.35, 0.26), Color("c5c1b6"))
			_strut(a + Vector3.UP * 1.05, b + Vector3.UP * 1.05, 0.1, Color("8a8f91"))
			_strut(a + Vector3.UP * 0.18, b + Vector3.UP * 0.18, 0.08, Color("8a8f91"))
			var n := roundi(a.distance_to(b) / 0.22)
			for k in range(1, n):
				var p := a.lerp(b, float(k) / n)
				_strut(p + Vector3.UP * 0.18, p + Vector3.UP * 1.05, 0.03, Color("8a8f91"))
			# cửa cống dưới mặt cầu: trụ và song chắn, không bơi qua được
			var m := a - o * -0.12
			var e := b - o * -0.12
			_solid(m + Vector3.UP * -0.5, e + Vector3.UP * -0.5, Vector3(e.x, BED, e.z), Vector3(m.x, BED, m.z))
			for k in roundi(a.distance_to(b) / 0.5) + 1:
				var p := m.lerp(e, float(k) / maxf(1.0, roundi(a.distance_to(b) / 0.5)))
				_strut(Vector3(p.x, p.y - 0.55, p.z), Vector3(p.x, -1.6, p.z), 0.12, Color("6b6e6c")), 1200.0, 300.0)




## Các đoạn kè có bậc xuống nước.
func _landings() -> Array:
	var out := []
	var last := []
	for i in info.rails.size():
		var r: Array = info.rails[i]
		var a := _pt3(r, 0)
		var b := _pt3(r, 3)
		if a.distance_to(b) < 6.0 or a.y > 3.6:
			continue
		var m := (a + b) * 0.5
		if last.all(func(q: Vector3) -> bool: return q.distance_to(m) > 120.0):
			var o := _water_side(a, b)
			if o != Vector3.ZERO and estate.kind(m.x + o.x * 8.0, m.z + o.z * 8.0) == 2:
				out.append(i)
				last.append(m)
	return out


func _water_side(a: Vector3, b: Vector3) -> Vector3:
	var m := (a + b) * 0.5
	var n := (b - a).cross(Vector3.UP).normalized()
	for s: float in [1.0, -1.0]:
		if estate.kind(m.x + n.x * 1.2 * s, m.z + n.z * 1.2 * s) == 2:
			return n * s
	return Vector3.ZERO


func _stairs_down() -> void:
	_mass("QuaySteps", func() -> void:
		for i: int in _landings():
			var a := _pt3(info.rails[i], 0)
			var b := _pt3(info.rails[i], 3)
			var o := _water_side(a, b)
			var m := (a + b) * 0.5
			var half := a.distance_to(b) * 0.5
			_xf = Transform3D(Basis(Vector3.UP.cross(o), Vector3.UP, o), Vector3(m.x, 0, m.z))
			var y := m.y
			_stairs(0.0, 1.3, 1.3, 0.28, y, 5.6, -0.85, roundi((y + 0.85) / 0.17), "granite", Color("9d9a92"), Color("b8b4aa"), BED)
			for s: float in [-1.0, 1.0]: # đoạn lan can hai bên và tay vịn
				var p := Vector3(1.4 * s, y, 0.0)
				var e := Vector3(half * s, y, 0.0)
				_strut(p + Vector3.UP * 1.05, e + Vector3.UP * 1.05, 0.06, Color("3d4042"))
				_strut(p + Vector3.UP * 0.5, e + Vector3.UP * 0.5, 0.028, Color("5d6163"))
				_box3("trim", p + Vector3(-0.045, -0.05, -0.045), p + Vector3(0.045, 1.05, 0.045), Color("4a4d4f"))
				_solid(p, e, e + Vector3.UP * 1.1, p + Vector3.UP * 1.1)
				_strut(p + Vector3.UP * 1.0, Vector3(1.4 * s, 0.35, 5.0), 0.05, Color("9aa0a2")), 900.0, 220.0)


# ---------- đèn, cây, xe, người ----------

func _lamp_posts() -> void:
	var tall := []
	var small := []
	for l: Array in info.lamps: # [x, z, y, góc, cao]
		var p := Vector3(float(l[0]), float(l[2]), -float(l[1]))
		var t := Transform3D(Basis(Vector3.UP, float(l[3])), p)
		if float(l[4]) > 4.0:
			var k := float(l[4]) / 9.0
			tall.append(t.scaled_local(Vector3(k, k, k)))
			_xf = Transform3D.IDENTITY
			_light(t * Vector3(1.5 * k, float(l[4]) - 1.4, 0), 19.0 if k > 0.9 else 15.0, Color("ffe6bd"))
		else:
			small.append(t)
			if small.size() % 2 == 0:
				_light(p + Vector3.UP * 2.7, 9.0, Color("ffd9a0"))
	var keep := lamps
	lamps = []
	var pole := _whole(func() -> void:
		_tube(Vector3(0, 0, 0), Vector3(0, 8.4, 0), 0.10, 0.055, Color("55595b"), "wall", 8)
		var prev := Vector3(0, 8.4, 0)
		for k in range(1, 5):
			var a := PI * 0.5 * k / 4.0
			var q := Vector3((1.0 - cos(a)) * 1.4, 8.4 + sin(a) * 0.6, 0)
			_tube(prev, q, 0.045, 0.04, Color("55595b"), "wall", 6)
			prev = q
		_box3("wall", prev + Vector3(-0.1, -0.03, -0.13), prev + Vector3(0.7, 0.07, 0.13), Color("6b7073"))
		_box3("bulb", prev + Vector3(0.0, -0.05, -0.1), prev + Vector3(0.64, -0.03, 0.1), Color("fff2d6"))
		_box3("wall", Vector3(-0.17, -0.2, -0.17), Vector3(0.17, 0.3, 0.17), Color("8f8d86")))
	var lantern := _whole(func() -> void:
		_tube(Vector3.ZERO, Vector3(0, 2.7, 0), 0.06, 0.045, Color("26282a"), "wall", 8)
		_box3("wall", Vector3(-0.13, -0.1, -0.13), Vector3(0.13, 0.25, 0.13), Color("26282a"))
		_box3("bulb", Vector3(-0.13, 2.76, -0.13), Vector3(0.13, 3.14, 0.13), Color("ffdfa6"))
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_box3("wall", Vector3(0.14 * x - 0.02, 2.7, 0.14 * z - 0.02), Vector3(0.14 * x + 0.02, 3.18, 0.14 * z + 0.02), Color("26282a"))
		_turned("wall", Vector3(0, 3.16, 0), [[0.26, 0.0], [0.05, 0.17], [0.0, 0.2]], 8, Color("26282a")))
	lamps = keep
	_multi("AmatinaLamp", pole, tall, 110.0, 0.0, 420.0, false)
	_multi("AmatinaLantern", lantern, small, 110.0, 0.0, 190.0, false)
	_posts(tall, 0.12)
	_posts(small, 0.1)


## Lưới nhiều vật liệu từ các hàm khối, dùng cho MultiMesh.
func _whole(make: Callable) -> ArrayMesh:
	_xf = Transform3D.IDENTITY
	_begin(_mats.keys())
	make.call()
	var mesh := ArrayMesh.new()
	for k: String in _mats:
		var had := mesh.get_surface_count()
		_st[k].index()
		mesh = _st[k].commit(mesh)
		if mesh.get_surface_count() > had:
			mesh.surface_set_material(had, _mats[k])
	return mesh


## Va chạm trụ tròn mảnh cho cột, thân cây.
func _posts(list: Array, r: float) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = 3.0
	for t: Transform3D in list:
		var s := CollisionShape3D.new()
		s.shape = shape
		s.position = t.origin + Vector3.UP * 1.45
		body.add_child(s)


## Cây phố tán gọn: hai mức chi tiết, hai sắc lá; hố trồng vuông có viền.
func _street_trees() -> void:
	var bark := Pbr.surface(Pbr.L_BARK, 1.2, 1.0, 0.95)
	var trunk := _proto(func() -> void:
		_tube(Vector3(0, -0.2, 0), Vector3(0.05, 2.4, 0.02), 0.13, 0.09, Color("6d5a48"), "_", 7, false)
		for k in 4:
			var a := 1.6 * k + 0.4
			_tube(Vector3(0.04, 1.8 + 0.2 * k, 0.02), Vector3(cos(a) * 0.95, 3.5 + 0.25 * (k % 2), sin(a) * 0.95), 0.06, 0.025, Color("6d5a48"), "_", 5, false))
	var lumps := [[0.0, 4.1, 0.0, 1.35, 1.0], [0.95, 3.6, 0.2, 1.05, 0.8], [-0.5, 3.55, 0.9, 1.1, 0.8], [-0.6, 3.7, -0.85, 1.0, 0.8], [0.35, 4.75, 0.1, 0.9, 0.7]] # cỡ gốc: tán 2 m, cao 5,2 m
	var list := []
	var hue := PackedColorArray()
	for t: Array in info.trees:
		var p := Vector2(t[0], -float(t[1]))
		list.append(Transform3D(Basis(Vector3.UP, float(t[5])).scaled(Vector3(float(t[3]) / 2.0, float(t[4]) / 5.2, float(t[3]) / 2.0)), _v(p, _h(p))))
		hue.append((Color(0.70, 0.78, 0.72) if int(t[2]) != 1 else Color(0.92, 0.93, 0.80)).darkened(_rng.randf() * 0.16))
	var leaf: ShaderMaterial = leaf_mat.duplicate()
	leaf.set_shader_parameter("tint", Vector3(1.22, 1.18, 0.84))
	for lod in 2:
		var crown := _leafy(lumps, [34, 9][lod], [0.62, 1.25][lod], 1.0)
		var mesh: ArrayMesh = trunk.duplicate()
		mesh.surface_set_material(0, bark)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, crown.surface_get_arrays(0))
		mesh.surface_set_material(1, leaf)
		_multi("AmatinaTree%d" % lod, mesh, list, [72.0, 72.0][lod], [0.0, 70.0][lod], [70.0, 1500.0][lod], true, hue)
	_posts(list, 0.16)
	var pit := _whole(func() -> void:
		_box3("granite", Vector3(-0.62, -0.2, -0.62), Vector3(0.62, 0.015, 0.62), Color("8c8a83"))
		_top_q("soil", -0.52, 0.52, -0.52, 0.52, 0.022, Color("5f4c38")))
	var pits := []
	for t: Array in info.trees:
		var p := Vector2(t[0], -float(t[1]))
		if float(t[3]) < 2.31 and not _on_grass(p):
			pits.append(Transform3D(Basis.IDENTITY, _v(p, _h(p))))
	_multi("AmatinaPit", pit, pits, 72.0, 0.0, 90.0, false)


func _on_grass(p: Vector2) -> bool:
	for w: String in info.ways:
		var q: Array = info.ways[w].p
		for k in q.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, Vector2(q[k][0], -float(q[k][1])), Vector2(q[k + 1][0], -float(q[k + 1][1]))).distance_to(p) < float(info.ways[w].w) * 0.5 + 4.6:
				return false
	return true


func _plants() -> void:
	for s: Array in info.shrubs:
		_bush(Vector3(float(s[0]), float(s[2]) - 0.1 * float(s[3]), -float(s[1])), float(s[3]))
	_multi("AmatinaBush", _shrub_mesh(), bushes, 72.0, 0.0, 120.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)


## Trạm xử lý nước cạnh Phố Tùng Thu: bể tròn, nhà mái xanh, rào lưới (hình trên ảnh vệ tinh; mặt đứng ESTIMATED, không ghi tên).
func _works() -> void:
	var at := func(px: float, pz: float) -> Vector2: return Vector2(-1600.0 + 0.7 * px, -(1400.0 - 0.7 * pz))
	_mass("WaterWorks", func() -> void:
		for q: Array in [[1338.0, 690.0, 4.6, 2.4], [1368.0, 706.0, 6.0, 2.0], [1326.0, 716.0, 3.2, 1.6]]:
			var p: Vector2 = at.call(q[0], q[1])
			var c := _v(p, _h(p) - 0.4)
			var r := float(q[2])
			var h := float(q[3]) + 0.4
			_turned("concrete", c, [[r, 0.0], [r, h], [r - 0.3, h], [r - 0.3, h - 0.7], [0.0, h - 0.7]], 28, Color("b1aea4"), func(_a: float, y: float) -> Color: return Color("3f5a47") if y < h - 0.5 and y > h - 0.9 else Color("b1aea4"))
			for k in 14:
				var a := TAU * k / 14.0
				var b := TAU * (k + 1) / 14.0
				var u := c + Vector3(cos(a) * r, 0, sin(a) * r)
				var v := c + Vector3(cos(b) * r, 0, sin(b) * r)
				_solid(u, v, v + Vector3.UP * h, u + Vector3.UP * h)
				_strut(u + Vector3.UP * h, u + Vector3.UP * (h + 1.0), 0.04, Color("d8b13a"))
				_strut(u + Vector3.UP * (h + 1.0), v + Vector3.UP * (h + 1.0), 0.04, Color("d8b13a"))
			_strut(c + Vector3(-r, h + 0.1, 0), c + Vector3(r, h + 0.1, 0), 0.5, Color("8c9092"))
		for q: Array in [[1386.0, 660.0, 16.0, 11.0, 5.2, "2f63a8"], [1309.0, 756.0, 19.0, 7.0, 4.0, "dfe3e4"], [1352.0, 742.0, 9.0, 12.0, 4.2, "a5493c"], [1326.0, 735.0, 8.0, 6.0, 3.6, "a5493c"]]:
			var p: Vector2 = at.call(q[0], q[1])
			_xf = Transform3D(Basis(Vector3.UP, 0.53), _v(p, _h(p)))
			var w := float(q[2]) * 0.5
			var d := float(q[3]) * 0.5
			_box3("wall", Vector3(-w, -1.0, -d), Vector3(w, q[4], d), Color("dcd8cb"))
			_hit3(Vector3(-w, -1.0, -d), Vector3(w, q[4], d))
			_gable_roof("roof", -w - 0.5, w + 0.5, -d - 0.5, d + 0.5, q[4], 1.5, Color(q[5]), Color("dcd8cb"))
			for k in maxi(2, int(w / 1.7)):
				var x := lerpf(-w + 1.4, w - 1.4, float(k) / maxi(1, maxi(2, int(w / 1.7)) - 1))
				_pane(x, 1.0, 1.3, 1.3, d, 1.0)
				_pane(x, 1.0, 1.3, 1.3, -d, -1.0)
		_xf = Transform3D.IDENTITY
		var ring := []
		for q: Array in info.plant:
			ring.append(Vector2(q[0], -float(q[1])))
		for i in ring.size():
			var a: Vector2 = ring[i]
			var b: Vector2 = ring[(i + 1) % ring.size()]
			var n := maxi(1, roundi(a.distance_to(b) / 3.0))
			for k in n:
				if i == 3 and k in [n / 2, n / 2 + 1]: # cổng
					continue
				var u := a.lerp(b, float(k) / n)
				var v := a.lerp(b, float(k + 1) / n)
				var p := _v(u, _h(u) - 0.3)
				var e := _v(v, _h(v) - 0.3)
				_box3("wall", p + Vector3(-0.14, 0, -0.14), p + Vector3(0.14, 2.3, 0.14), Color("cfcabc"))
				var o := (e - p).cross(Vector3.UP).normalized() * 0.07
				for s: float in [-1.0, 1.0]:
					_quad("wall", p + o * s, e + o * s, e + o * s + Vector3.UP * 0.95, p + o * s + Vector3.UP * 0.95, o * s, Color("cfcabc"))
				_quad("wall", p - o + Vector3.UP * 0.95, e - o + Vector3.UP * 0.95, e + o + Vector3.UP * 0.95, p + o + Vector3.UP * 0.95, Vector3.UP, Color("b9b4a6"))
				for y: float in [1.35, 1.75, 2.15]:
					_strut(p + Vector3.UP * y, e + Vector3.UP * y, 0.035, Color("6f8a78"))
				_solid(p, e, e + Vector3.UP * 2.2, p + Vector3.UP * 2.2), 1500.0, 260.0)


func _traffic() -> void:
	var paint := [Color("e9ebea"), Color("2c2f33"), Color("8b9196"), Color("7e2a26"), Color("2f4d74"), Color("c9c3b4")]
	var cars := []
	for c: Array in info.cars: # [x, z, y, góc, kiểu, màu]
		cars.append([Transform3D(Basis(Vector3.UP, float(c[3]) + PI * 0.5), Vector3(float(c[0]), float(c[2]) + 0.01, -float(c[1]))), paint[int(c[5])], int(c[4])])
	_cars_fine(cars, car_mat)
	var bikes := []
	for i in info.houses.size():
		var h: Array = info.houses[i]
		if i % 3 != 0 or h[0] in ["U", "V", "W"]:
			continue
		var a := float(h[4])
		_front(Vector2(h[1], h[2]), Vector2(-sin(a), cos(a)), 0.0)
		for k in 1 + _rng.randi() % 3:
			var t := _xf * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)), Vector3(-4.6 + 0.85 * k, 0, 1.3))
			if estate.kind(t.origin.x, t.origin.z) != 1:
				continue
			t.origin.y = estate.height(t.origin.x, t.origin.z)
			bikes.append(t)
	_xf = Transform3D.IDENTITY
	_bikes_fine(bikes, car_mat, "AmatinaBikes")


func _way(id: String, side := 0.0, from := 0.0, to := 1.0, step := 1) -> PackedVector3Array:
	var q: Array = info.ways[id].p
	var out := PackedVector3Array()
	var n := q.size() - 1
	for k in range(int(from * n), int(to * n) + 1, step):
		var a := Vector2(q[maxi(k - 1, 0)][0], -float(q[maxi(k - 1, 0)][1]))
		var b := Vector2(q[mini(k + 1, n)][0], -float(q[mini(k + 1, n)][1]))
		var p := Vector2(q[k][0], -float(q[k][1])) + (b - a).normalized().orthogonal() * side
		if estate.has(p.x, p.y):
			out.append(_v(p, _h(p) + 0.01))
	return out


func _folk() -> void:
	_rng.seed = 8302
	for q: Array in [["pho-kenh", 7.5, 0.1, 0.9], ["pho-kenh", 8.4, 0.9, 0.2], ["pho-ho", -4.4, 0.15, 0.7], ["dai-lo", 9.0, 0.55, 0.9], ["dai-lo", -9.0, 0.1, 0.5], ["dai-lo-dong", 7.9, 0.3, 0.6], ["vong-dao", 3.6, 0.1, 0.8], ["noi-tay", 4.0, 0.1, 0.6]]:
		var line := _way(q[0], q[1], minf(q[2], q[3]), maxf(q[2], q[3]))
		if line.size() > 3:
			Crowd.add(["nu_tre", "nam_tre", "nam_so_mi", "nu_tre"][_rng.randi() % 4], line, 0.0, false, [Color("4d6f9a"), Color("d2a0b2"), Color("d9d6c8"), Color("7f9a6d")][_rng.randi() % 4])
	for q: Array in [["pho-kenh", 9.5, 0.3], ["pho-kenh", 9.0, 0.62], ["pho-ho", -4.6, 0.4], ["dai-lo", 9.2, 0.7], ["ngo-giua", 3.8, 0.5], ["vong-dao", 3.7, 0.5]]:
		var line := _way(q[0], q[1], q[2], q[2])
		if not line.is_empty():
			Crowd.add_group(line[0], 2 + _rng.randi() % 2, _rng)


func _routes() -> void:
	for id: String in info.ways:
		var line := _way(id, 0.0, 0.0, 1.0)
		if line.size() > 2:
			walk_paths.append(["Cái Giá: đường " + id, line])
	for i in range(0, info.houses.size(), 9): # từ lòng đường tới bậc cửa
		var h: Array = info.houses[i]
		var a := float(h[4])
		_front(Vector2(h[1], h[2]), Vector2(-sin(a), cos(a)), 0.0)
		var out := PackedVector3Array()
		var side := 0.0 if h[0] in ["U", "V", "W"] else -3.0
		for dx: float in [side, side + 1.5, side + 3.0, side + 4.5]: # tránh gốc cây, cột đèn trên hè
			var line := [_xf * Vector3(dx, 0, 5.0), _xf * Vector3(dx, 0, 3.4), _xf * Vector3(dx, 0, 1.8)]
			if (info.trees + info.lamps).all(func(t: Array) -> bool: return line.all(func(q: Vector3) -> bool: return Vector2(q.x - t[0], q.z + t[1]).length() > 1.2)):
				side = dx
				break
		for z: float in [5.0, 1.8]:
			var p := _xf * Vector3(side, 0, z)
			if estate.has(p.x, p.z):
				out.append(Vector3(p.x, estate.height(p.x, p.z) + 0.01, p.z))
		if out.size() == 2:
			walk_paths.append(["Cái Giá: trước nhà %d (%s)" % [i, h[0]], out])
	_xf = Transform3D.IDENTITY
