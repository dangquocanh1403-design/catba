class_name ParkGround
extends Outpost
## Mặt đất Vườn quốc gia Cát Bà (tools/national_park.py): lưới 1,5 m trên núi đá, ba mức chi tiết theo khoảng cách.
## Khối vẽ chỉ là lưới phẳng dùng chung, cao độ do shaders/park_ground.gdshader đọc từ ảnh; va chạm là HeightMapShape3D.
## Hai miệng hang khoét khỏi lưới (`holes`), lòng hang dựng riêng ở scripts/park_cave.gd.

const BLOCK := 80 # bước lưới mỗi khối (120 m)
const NEAR := 175.0 # m tới tâm khối
const MIDDLE := 620.0

var low := PackedFloat32Array() # cao độ thưa cho bản xa, hạ thấp cạnh mặt đường để không trồi lên trên đường
var low_every := 4
var holes := {}
var info := {}
var _parts: Array = [[], [], []]


static func open_park() -> ParkGround:
	var path := "res://data/national_park"
	if not FileAccess.file_exists(path + ".json"):
		return null
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var o := ParkGround.new()
	o.info = d
	o.x0 = float(d.x0)
	o.z_top = float(d.zTop)
	o.step = float(d.step)
	o.nx = int(d.nx)
	o.nz = int(d.nz)
	o.low_every = int(d.low)
	o.cells = Rect2i(int(d.c0), int(d.r0), int(d.cols), int(d.rows))
	o.box = Rect2(o.x0, -o.z_top, (o.nx - 1) * o.step, (o.nz - 1) * o.step)
	o.ground = FileAccess.get_file_as_bytes(path + ".f32").to_float32_array()
	o.top = FileAccess.get_file_as_bytes(path + "_top.f32").to_float32_array()
	o.low = FileAccess.get_file_as_bytes(path + "_low.f32").to_float32_array()
	o.cover = FileAccess.get_file_as_bytes(path + ".u8")
	for h: Array in d.holes:
		o.holes[Vector2i(int(h[0]), int(h[1]))] = true
	if o.ground.size() != o.nx * o.nz or o.top.size() != o.ground.size() or o.cover.size() != o.ground.size() * 4:
		push_error("data/national_park sai kích thước: chạy lại tools/national_park.py")
		return null
	return o


func build(parent: Node3D, noise: Texture2D) -> void:
	var ni := Image.create_from_data(nx, nz, false, Image.FORMAT_RG8, FileAccess.get_file_as_bytes("res://data/national_park_n.u8"))
	ni.generate_mipmaps()
	var ci := Image.create_from_data(nx, nz, false, Image.FORMAT_RGBA8, cover)
	ci.generate_mipmaps()
	var lx := (nx - 1) / low_every + 1
	var lz := (nz - 1) / low_every + 1
	var mats := []
	for k in 2:
		var mat := ShaderMaterial.new()
		mat.shader = Pbr.shader("park_ground")
		mat.set_shader_parameter("noise_tex", noise)
		mat.set_shader_parameter("normal_tex", ImageTexture.create_from_image(ni) if k == 0 else mats[0].get_shader_parameter("normal_tex"))
		mat.set_shader_parameter("cover_tex", ImageTexture.create_from_image(ci) if k == 0 else mats[0].get_shader_parameter("cover_tex"))
		mat.set_shader_parameter("height_tex", ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, ground.to_byte_array()) if k == 0 else Image.create_from_data(lx, lz, false, Image.FORMAT_RF, low.to_byte_array())))
		mat.set_shader_parameter("cell", step * (1 if k == 0 else low_every))
		mat.set_shader_parameter("origin", box.position)
		mat.set_shader_parameter("extent", box.size)
		mats.append(mat)
	var size := BLOCK * step
	var grids := [_grid(size, BLOCK), _grid(size, BLOCK / 4), _grid(size, BLOCK / 8)]
	for j0 in range(0, nz - 1, BLOCK):
		for i0 in range(0, nx - 1, BLOCK):
			var range_: Array = info.ranges[j0 / BLOCK * ((nx - 1) / BLOCK) + i0 / BLOCK]
			var lo := float(range_[0])
			var hi := float(range_[1])
			var cut := []
			for h: Vector2i in holes:
				if Rect2i(i0, j0, BLOCK, BLOCK).has_point(h):
					cut.append(h - Vector2i(i0, j0))
			var at := Vector3(x0 + i0 * step, 0, -z_top + j0 * step)
			for lod in 3:
				var mi := MeshInstance3D.new()
				mi.name = "Park_%d_%d_%d" % [i0 / BLOCK, j0 / BLOCK, lod]
				var under := _over_cave(at, size, [BLOCK, BLOCK / 4, BLOCK / 8][lod])
				mi.mesh = grids[lod] if under.is_empty() and (lod > 0 or cut.is_empty()) else _grid(size, [BLOCK, BLOCK / 4, BLOCK / 8][lod], cut if lod == 0 else [], under)
				mi.material_override = mats[mini(lod, 1)]
				mi.position = at
				mi.custom_aabb = AABB(Vector3(0, lo - 9.0, 0), Vector3(size, hi - lo + 9.0, size))
				mi.visibility_range_begin = [0.0, NEAR, MIDDLE][lod]
				mi.visibility_range_end = [NEAR, MIDDLE, 0.0][lod]
				if lod == 2:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(mi)
				_parts[lod].append(mi)
			_collide(parent, i0, j0, cut)


## Các nút trên mép khối nằm ngay trên động Trung Trang: diềm ở đó chỉ buông 1,4 m để không thò xuống lòng hang.
func _over_cave(at: Vector3, size: float, n: int) -> Dictionary:
	var out := {}
	var s := size / n
	for r: Array in info.cave:
		var p := Vector2(float(r[0]) - at.x, -float(r[1]) - at.z)
		var reach := float(r[3]) + 2.5 + s
		if p.x < -reach or p.y < -reach or p.x > size + reach or p.y > size + reach:
			continue
		for i in range(maxi(0, floori((p.x - reach) / s)), mini(n, ceili((p.x + reach) / s)) + 1):
			for j in range(maxi(0, floori((p.y - reach) / s)), mini(n, ceili((p.y + reach) / s)) + 1):
				if i in [0, n] or j in [0, n]:
					out[Vector2i(i, j)] = true
	return out


## Lưới phẳng n x n ô, cạnh `size` m; bốn mép có diềm buông xuống (đỉnh y = -1).
func _grid(size: float, n: int, cut: Array = [], under := {}) -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var s := size / n
	for j in n + 1:
		for i in n + 1:
			v.append(Vector3(i * s, 0, j * s))
	for j in n:
		for i in n:
			if cut.has(Vector2i(i, j)):
				continue
			var a := j * (n + 1) + i
			ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	for e in 4:
		var first := v.size()
		for k in n + 1:
			var drop := [Vector3(k * s, -1, 0), Vector3(size, -1, k * s), Vector3(size - k * s, -1, size), Vector3(0, -1, size - k * s)][e] as Vector3
			if under.has(Vector2i(roundi(drop.x / s), roundi(drop.z / s))):
				drop.y = -0.16
			v.append(drop)
		for k in n:
			var a: int = [k, k * (n + 1) + n, n * (n + 1) + n - k, (n - k) * (n + 1)][e]
			var b: int = [k + 1, (k + 1) * (n + 1) + n, n * (n + 1) + n - k - 1, (n - k - 1) * (n + 1)][e]
			ix.append_array([a, first + k, b, b, first + k, first + k + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tris += ix.size() / 3
	return mesh


func _collide(parent: Node3D, i0: int, j0: int, cut: Array) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var half := BLOCK * step * 0.5
	if cut.is_empty():
		var map := PackedFloat32Array()
		for j in range(j0, j0 + BLOCK + 1):
			map.append_array(top.slice(j * nx + i0, j * nx + i0 + BLOCK + 1))
		var shape := HeightMapShape3D.new()
		shape.map_width = BLOCK + 1
		shape.map_depth = BLOCK + 1
		shape.map_data = map
		col.shape = shape
		col.transform = Transform3D(Basis.from_scale(Vector3(step, 1, step)), Vector3.ZERO)
		body.position = Vector3(x0 + i0 * step + half, 0, -z_top + j0 * step + half)
	else:
		var faces := PackedVector3Array()
		for j in BLOCK:
			for i in BLOCK:
				if cut.has(Vector2i(i, j)):
					continue
				var q := []
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					q.append(Vector3(x0 + (i0 + i + c.x) * step, top[(j0 + j + c.y) * nx + i0 + i + c.x], -z_top + (j0 + j + c.y) * step))
				faces.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		col.shape = shape
	body.add_child(col)
	parent.add_child(body)
