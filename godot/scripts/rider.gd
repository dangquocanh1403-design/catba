class_name Rider
extends MeshInstance3D
## Người ngồi trên xe NPC: tài xế, người ngồi sau, khách xe điện. Một lưới, một lệnh vẽ (đi xe máy thêm mũ bảo hiểm).
## Lưới và ảnh lấy của đám đông (scripts/crowd.gd), tư thế nướng sẵn trong data/riders.f32 (tools/bake-riders.gd). Mũ bảo hiểm tự dựng bên dưới, không thêm nguồn ngoài.

const PEOPLE := ["nam_tre", "nam_so_mi", "nu_tre"]
const HELMETS := [Color("20242b"), Color("8e1f24"), Color("e6e6e2"), Color("2b4f86"), Color("5b6168"), Color("d98f2b"), Color("3b6b54"), Color("c77f97")]
const REACH := [10.0, 42.0] # m: lưới kỹ, lưới vừa, xa hơn thì lưới nhẹ
const BONES := 22

static var _rows := {}
static var _heads := {}
static var _data := PackedFloat32Array()
static var _bones: ImageTexture
static var _lods := {} # người -> ba lưới
static var _cap: ArrayMesh
static var _caps := {} # màu mũ -> vật liệu

var who := "nam_tre"
var colour := Color.WHITE
var row := 0
var _lod := -1
var _mat: ShaderMaterial
var _hat: MeshInstance3D


static func _ready_data(crowd: Crowd) -> void:
	if not _rows.is_empty():
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/riders.json"))
	_heads = d.heads
	var bytes := FileAccess.get_file_as_bytes("res://data/riders.f32")
	_data = bytes.to_float32_array()
	_bones = ImageTexture.create_from_image(Image.create_from_data(BONES * 3, bytes.size() / (BONES * 48), false, Image.FORMAT_RGBAF, bytes))
	var raw := FileAccess.get_file_as_bytes("res://data/crowd.u8")
	for p: String in PEOPLE:
		_lods[p] = []
		for l: Dictionary in crowd._info.people[p].lods:
			_lods[p].append(crowd._mesh(raw, l))
	_rows = d.rows


## `what`: "lai" (cầm lái), "sau" (ngồi sau xe máy), "khach_0..2" (ghế xe điện).
func setup(crowd: Crowd, person: String, kind: String, what: String, shirt: Color, helmet: Variant) -> void:
	_ready_data(crowd)
	who = person
	colour = shirt
	row = int(_rows["%s/%s/%s" % [person, kind, what]])
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/rider.gdshader")
	_mat.set_shader_parameter("atlas", load("res://characters/crowd_%s.webp" % person))
	_mat.set_shader_parameter("bones", _bones)
	_mat.set_shader_parameter("shirt", Vector3(shirt.r, shirt.g, shirt.b))
	_mat.set_shader_parameter("row", row)
	_mat.set_shader_parameter("row_stop", int(_rows.get("%s/%s/dung" % [person, kind], row)) if what == "lai" else row)
	material_override = _mat
	var head := _bone(row, 13)
	custom_aabb = AABB(Vector3(-0.5, 0, head.origin.z - 1.2), Vector3(1.0, 2.6, 2.4))
	if helmet is Color:
		_hat = MeshInstance3D.new()
		_hat.mesh = _helmet()
		_hat.material_override = _paint(helmet)
		_hat.transform = head * hat_on(person)
		_hat.visibility_range_end = 90.0
		add_child(_hat)
	look(INF)


## Ma trận của một xương trong hàng tư thế: đưa điểm trên lưới đứng thẳng sang hệ xe.
static func _bone(row: int, b: int) -> Transform3D:
	var i := (row * BONES + b) * 12
	return Transform3D(Basis(Vector3(_data[i], _data[i + 4], _data[i + 8]), Vector3(_data[i + 1], _data[i + 5], _data[i + 9]), Vector3(_data[i + 2], _data[i + 6], _data[i + 10])),
		Vector3(_data[i + 3], _data[i + 7], _data[i + 11]))


## Người chưa đo đầu (không có trong PEOPLE): suy từ nam_tre theo chiều cao, để ai ngồi sau xe máy cũng đội được mũ.
static func know_head(crowd: Crowd, person: String) -> void:
	_ready_data(crowd)
	if not _heads.has(person):
		var h: Array = (_heads.nam_tre as Array).duplicate()
		var up := float(crowd._info.people[person].height) - float(crowd._info.people.nam_tre.height)
		h[1] = float(h[1]) + up
		h[6] = float(h[6]) + up
		_heads[person] = h


## Chỗ đội mũ trên lưới người đứng thẳng: tâm sọ ở giữa hai tai, dưới đỉnh đầu nửa chiều sâu đầu.
static func hat_on(person: String) -> Transform3D:
	var h: Array = _heads[person]
	var top := maxf(float(h[1]) + float(h[4]), float(h[6]))
	var deep := float(h[5]) - 0.02
	return Transform3D(Basis.from_scale(Vector3(0.112, 0.118, 0.130)), Vector3(0, top - deep * 0.5 - 0.005, float(h[2]) + 0.03 + deep * 0.5))


## Chọn lưới theo khoảng cách tới camera.
func look(far: float) -> void:
	var lv := 0 if far < REACH[0] else (1 if far < REACH[1] else 2)
	if lv != _lod:
		_lod = lv
		mesh = _lods[who][lv]


func foot_down(k: float) -> void:
	_mat.set_shader_parameter("stop", k)


static func _paint(c: Color) -> StandardMaterial3D:
	if not _caps.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.28
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_caps[c] = m
	return _caps[c]


## Mũ bảo hiểm nửa đầu quen thuộc: vỏ tròn, gờ viền, lưỡi trai ngắn phía trước, quai. Bán kính 1, mặt nhìn về -Z.
static func _helmet() -> ArrayMesh:
	if _cap:
		return _cap
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 7
	var cols := 20
	var rim := func(a: float) -> float: # mép mũ: trước trán cao, sau gáy thấp
		return -0.12 + 0.16 * cos(a) if cos(a) > 0.0 else -0.12 + 0.22 * cos(a)
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * j / cols
		var low := asin(clampf(rim.call(a), -0.9, 0.9))
		var e := lerpf(low, PI * 0.5, float(i) / rows)
		return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))
	var quad := func(p: Array, n: Array, c: Color) -> void:
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal((n[k] as Vector3).normalized())
			st.add_vertex(p[k])
	for i in rows:
		for j in cols:
			var p := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			quad.call(p, p, Color.WHITE)
	for j in cols: # gờ viền đen
		var a: Vector3 = at.call(0, j)
		var b: Vector3 = at.call(0, j + 1)
		var o := Vector3(0, -0.07, 0)
		quad.call([a * 1.03 + o, a * 1.03 - o * 0.4, b * 1.03 - o * 0.4, b * 1.03 + o], [a, a, b, b], Color(0.06, 0.06, 0.06))
	for j in range(-4, 4): # lưỡi trai
		var a0 := TAU * j / cols
		var a1 := TAU * (j + 1) / cols
		var y := 0.05
		var out := func(a: float) -> Vector3:
			return Vector3(sin(a) * 1.05, y - 0.10, -cos(a) * 1.05 - 0.34 * cos(a * 1.25))
		var root := func(a: float) -> Vector3:
			return Vector3(sin(a) * 1.0, y, -cos(a) * 1.0)
		quad.call([root.call(a0), out.call(a0), out.call(a1), root.call(a1)], [Vector3(0, 1, -0.3), Vector3(0, 1, -0.3), Vector3(0, 1, -0.3), Vector3(0, 1, -0.3)], Color(0.10, 0.10, 0.10))
	for s: float in [-1.0, 1.0]: # quai mũ xuống cằm
		var a := Vector3(s * 0.94, -0.05, 0.12)
		var b := Vector3(s * 0.10, -1.42, -0.42)
		var w := Vector3(0, 0, 0.07)
		quad.call([a - w, b - w, b + w, a + w], [Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0), Vector3(s, 0, 0)], Color(0.05, 0.05, 0.05))
	_cap = st.commit()
	return _cap
