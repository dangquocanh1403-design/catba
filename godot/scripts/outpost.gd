class_name Outpost
extends RefCounted
## Mảnh đất chi tiết nằm rời, xa mảnh 5 m trung tâm (bến phà Cái Viềng: lưới 2,5 m, tools/cai_vieng.py). Thay trọn các ô 30 m bên dưới;
## mép mảnh lấy đúng cao độ lưới 30 m nên không hở khe.

const CELLS := 48 # bước lưới mỗi khối vẽ (120 m)
const DEEP := -1.95 # đáy sâu hơn mức này nước che kín, không vẽ

var x0 := 0.0
var z_top := 0.0
var step := 2.5
var nx := 0
var nz := 0
var cells := Rect2i() # ô 30 m bị thay
var box := Rect2() # Godot x, z
var ground := PackedFloat32Array() # mặt đất vẽ (hạ xuống dưới mặt lát)
var top := PackedFloat32Array() # mặt đi được: mặt lát, dốc phà, đất
var cover := PackedByteArray()
var tris := 0
var sink: Array = [] # khung game phải san phẳng ở lớp đất khác
var karst := false # đảo đá vôi (hai đảo trước bến Bèo): dùng vật liệu địa hình, có đổ bóng


static func open(name: String) -> Outpost:
	var path := "res://data/%s" % name
	if not FileAccess.file_exists(path + ".json"):
		return null
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var o := Outpost.new()
	o.x0 = float(d.x0)
	o.karst = d.get("karst", false)
	o.sink = d.get("sink", [])
	o.z_top = float(d.zTop)
	o.step = float(d.step)
	o.nx = int(d.nx)
	o.nz = int(d.nz)
	o.cells = Rect2i(int(d.c0), int(d.r0), int(d.cols), int(d.rows))
	o.box = Rect2(o.x0, -o.z_top, (o.nx - 1) * o.step, (o.nz - 1) * o.step)
	o.ground = FileAccess.get_file_as_bytes(path + ".f32").to_float32_array()
	o.top = FileAccess.get_file_as_bytes(path + "_top.f32").to_float32_array()
	o.cover = FileAccess.get_file_as_bytes(path + ".u8")
	if o.ground.size() != o.nx * o.nz or o.top.size() != o.ground.size() or o.cover.size() != o.ground.size() * 4:
		push_error("%s sai kích thước: chạy lại tools/%s.py" % [path, name])
		return null
	return o


func has(x: float, z: float) -> bool:
	return x >= box.position.x and z >= box.position.y and x < box.end.x and z < box.end.y


func height(x: float, z: float) -> float:
	var fi := (x - x0) / step
	var fj := (z_top + z) / step
	var i := clampi(floori(fi), 0, nx - 2)
	var j := clampi(floori(fj), 0, nz - 2)
	var tx := clampf(fi - i, 0.0, 1.0)
	var tz := clampf(fj - j, 0.0, 1.0)
	var k := j * nx + i
	if tx + tz <= 1.0:
		return top[k] + (top[k + 1] - top[k]) * tx + (top[k + nx] - top[k]) * tz
	return top[k + nx + 1] + (top[k + nx] - top[k + nx + 1]) * (1.0 - tx) + (top[k + 1] - top[k + nx + 1]) * (1.0 - tz)


## Đảo đá: chân đảo nối vào đáy biển chung của lưới 30 m để không lộ mép khối dưới nước.
func settle(t: IslandTerrain) -> void:
	for j in nz:
		for i in nx:
			var k := j * nx + i
			var p := Vector2(x0 + i * step, -(z_top - j * step))
			if t.bay != null and t.bay.owns(p.x, p.y): # vịnh Lan Hạ có đáy và bờ riêng ở đây: chỉ giữ phần đảo
				var b := t.bay.surface(p.x, p.y)
				if ground[k] < -0.3 or b > 1.0:
					ground[k] = maxf(ground[k], b) if b < -1.0 else -8.0
					top[k] = ground[k]
				continue
			if ground[k] < -0.9:
				ground[k] = maxf(ground[k], t.floor_at(p.x, p.y))
				top[k] = ground[k]


func _normal(i: int, j: int) -> Vector3:
	var a := j * nx
	var dx := (ground[a + mini(i + 1, nx - 1)] - ground[a + maxi(i - 1, 0)]) / (2.0 * step)
	var dz := (ground[mini(j + 1, nz - 1) * nx + i] - ground[maxi(j - 1, 0) * nx + i]) / (2.0 * step)
	return Vector3(-dx, 1.0, -dz).normalized()


func build(parent: Node3D, noise: Texture2D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Pbr.shader("coast_ground")
	mat.set_shader_parameter("noise_tex", noise)
	var skin: Material = (parent as IslandTerrain).material if karst else mat
	for j0 in range(0, nz - 1, CELLS):
		for i0 in range(0, nx - 1, CELLS):
			_chunk(parent, skin, i0, j0, mini(i0 + CELLS, nx - 1), mini(j0 + CELLS, nz - 1))


func _chunk(parent: Node3D, mat: Material, i0: int, j0: int, i1: int, j1: int) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()
	var cols := i1 - i0 + 1
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * nx + i
			verts.append(Vector3(x0 + i * step, ground[k], -(z_top - j * step)))
			normals.append(_normal(i, j))
			colors.append(Color8(cover[k * 4], cover[k * 4 + 1], cover[k * 4 + 2], cover[k * 4 + 3]))
	for j in j1 - j0:
		for i in i1 - i0:
			var a := j * cols + i
			for t: Array in [[a, a + 1, a + cols], [a + 1, a + cols + 1, a + cols]]:
				if maxf(verts[t[0]].y, maxf(verts[t[1]].y, verts[t[2]].y)) < (IslandTerrain.SEA_FLOOR + 0.01 if karst else DEEP):
					continue
				for q: int in t:
					indices.append(q)
					faces.append(verts[q])
	if indices.is_empty():
		return
	tris += indices.size() / 3
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Outpost_%d_%d" % [i0 / CELLS, j0 / CELLS]
	mi.mesh = mesh
	if not karst:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # đất gần như phẳng, bóng không đáng kể
	parent.add_child(mi)
	var body := StaticBody3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	mi.add_child(body)
