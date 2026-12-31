class_name VehicleModels
extends RefCounted
## Nạp mẫu xe ở vehicles/ (dựng bằng tools/make-vehicles.py) và gắn vật liệu. Mọi xe dùng chung vật liệu, chỉ khác màu sơn.
## Tên bề mặt trong tệp: son (sơn), vo (vỏ in hình của xe điện), chung (bảng màu), kinh, den_truoc, den_sau.

static var _shared: StandardMaterial3D
static var _paints := {}
static var _skins := {}
static var _glass: StandardMaterial3D
static var _far_glass: StandardMaterial3D
static var _burnt: Array = []
static var _dead: StandardMaterial3D
static var _cracks: Array = []
static var _lamp: Array = [] # [tắt, bật]
static var _tail: Array = [] # [tắt, đèn đêm, phanh]


## `paint`: màu sơn, hoặc tên ảnh vỏ ("vang", "xanh") với xe điện. Trả về gốc xe, đầu xe quay về -Z.
static func make(kind: String, paint: Variant) -> Node3D:
	var n: Node3D = (load("res://vehicles/%s.glb" % kind) as PackedScene).instantiate()
	dress(n, paint)
	return n


## Gắn vật liệu lành lặn cho mọi bề mặt (lúc dựng xe, lúc sửa xe).
static func dress(n: Node3D, paint: Variant) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in mi.mesh.get_surface_count():
			var which := mi.mesh.surface_get_material(i).resource_name
			var m: Material
			match which:
				"son": m = paint_of(paint if paint is Color else Color.WHITE)
				"vo": m = _skin(str(paint))
				"kinh": m = glass()
				"kinh_xa": m = far_glass()
				"den_truoc": m = lamp(false)
				"den_sau": m = tail(0)
				_: m = shared()
			mi.set_surface_override_material(i, m)


## Thêm bản nhẹ để vẽ khi ở xa (vehicles/xa, dựng bằng tools/make-vehicle-lods.gd) và chia tầm nhìn: bản đủ chi tiết tới NEAR,
## bản vừa tới MID, bản xa tới `end`. Ở cách 30 m một chiếc xe chỉ cao vài chục điểm ảnh, vẽ đủ 40.000 tam giác là phí.
const NEAR := [30.0, 20.0] # m: ô tô, xe máy
const MID := [75.0, 48.0]

static func add_far(shell: Node3D, kind: String, paint: Variant, bike: bool, end: float) -> void:
	var k := 1 if bike else 0
	var full := shell.find_children("*", "MeshInstance3D", true, false)
	var ends := [NEAR[k], MID[k], end]
	if not ResourceLoader.exists("res://vehicles/xa/%s_1.res" % kind):
		ends = [end]
	for lod in range(1, ends.size()):
		var mi := MeshInstance3D.new()
		mi.name = "xa_%d" % lod
		mi.mesh = load("res://vehicles/xa/%s_%d.res" % [kind, lod])
		mi.visibility_range_begin = ends[lod - 1]
		mi.visibility_range_begin_margin = 1.5
		mi.visibility_range_end = ends[lod]
		mi.visibility_range_end_margin = 1.5 if lod == 1 else 8.0
		shell.add_child(mi)
	for mi: MeshInstance3D in full:
		mi.visibility_range_end = ends[0]
		mi.visibility_range_end_margin = 1.5 if ends.size() > 1 else 8.0
	dress(shell, paint)


## Kính ở xa: đặc, sẫm, để khỏi vẽ lớp trong suốt và khỏi thấy trong xe trống.
static func far_glass() -> StandardMaterial3D:
	if _far_glass == null:
		_far_glass = StandardMaterial3D.new()
		_far_glass.albedo_color = Color(0.05, 0.065, 0.075)
		_far_glass.roughness = 0.12
		_far_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _far_glass


## Vỏ xe cháy đen, kính cháy thì mất hẳn.
static func char_coal(gone: bool) -> StandardMaterial3D:
	var k := 1 if gone else 0
	if _burnt.is_empty():
		for i in 2:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.045, 0.04, 0.038)
			m.roughness = 0.95
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_burnt.append(m)
		_burnt[1].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_burnt[1].albedo_color.a = 0.0
	return _burnt[k]


static func dead_lamp() -> StandardMaterial3D:
	if _dead == null:
		_dead = StandardMaterial3D.new()
		_dead.albedo_color = Color(0.12, 0.12, 0.13)
		_dead.roughness = 0.6
	return _dead


## Kính rạn hình mạng nhện (1) hoặc chỉ còn vụn quanh khung (2). Ảnh vẽ lúc chạy, dán theo ba trục nên không cần tọa độ ảnh của mẫu xe.
static func cracked(level: int) -> StandardMaterial3D:
	if _cracks.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		var web := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		web.fill(Color(0.06, 0.08, 0.09, 0.42))
		for c in 5:
			var o := Vector2(rng.randf(), rng.randf()) * 256.0
			for a in 13:
				var way := TAU * (a + rng.randf() * 0.7) / 13.0
				var p := o
				for t in rng.randi_range(40, 105):
					way += rng.randf_range(-0.09, 0.09)
					p += Vector2.from_angle(way)
					web.set_pixel(posmod(int(p.x), 256), posmod(int(p.y), 256), Color(0.88, 0.94, 0.95, 0.85 - t * 0.004))
			for ring: float in [9.0, 19.0, 33.0]:
				for t in int(ring * 6.3):
					if rng.randf() < 0.72:
						var q := o + Vector2.from_angle(t / ring) * (ring + 3.0 * sin(t * 1.7 / ring * 6.0))
						web.set_pixel(posmod(int(q.x), 256), posmod(int(q.y), 256), Color(0.86, 0.92, 0.94, 0.7))
		web.generate_mipmaps()
		for k in 2:
			var m := StandardMaterial3D.new()
			m.albedo_texture = ImageTexture.create_from_image(web)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 1.6
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.12
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_cracks.append(m)
		_cracks[1].albedo_color.a = 0.10
	return _cracks[level - 1]


## Các bề mặt đèn của xe: [[lưới, chỉ số], ...], để bật tắt theo từng xe.
static func lights_of(n: Node3D, which: String) -> Array:
	var out := []
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(i).resource_name == which:
				out.append([mi, i])
	return out


## Bảng màu dựng lúc chạy từ bang_mau.json: màu, độ nhám (G), kim loại (B). Không lưu thành ảnh để Godot khỏi nén làm lem màu.
static func shared() -> StandardMaterial3D:
	if _shared == null:
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://vehicles/bang_mau.json"))
		var a := Image.create(8, 8, false, Image.FORMAT_RGB8)
		var b := Image.create(8, 8, false, Image.FORMAT_RGB8)
		for i in t.colors.size():
			var c: Array = t.colors[i]
			a.set_pixel(i % 8, i / 8, Color(str(c[1])))
			b.set_pixel(i % 8, i / 8, Color(1.0, c[2], c[3]))
		_shared = StandardMaterial3D.new()
		_shared.albedo_texture = ImageTexture.create_from_image(a)
		var orm := ImageTexture.create_from_image(b)
		_shared.roughness_texture = orm
		_shared.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		_shared.metallic = 1.0
		_shared.metallic_texture = orm
		_shared.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		_shared.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_shared.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shared


static func paint_of(c: Color) -> StandardMaterial3D:
	if not _paints.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = 0.25 if c.s < 0.15 and c.v > 0.3 and c.v < 0.85 else 0.05
		m.roughness = 0.30
		m.metallic_specular = 0.55
		m.clearcoat_enabled = true
		m.clearcoat = 0.7
		m.clearcoat_roughness = 0.08
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paints[c] = m
	return _paints[c]


static func _skin(name_: String) -> StandardMaterial3D:
	if not _skins.has(name_):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://vehicles/xe_dien_%s.webp" % name_)
		m.roughness = 0.34
		m.clearcoat_enabled = true
		m.clearcoat = 0.5
		m.clearcoat_roughness = 0.12
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_skins[name_] = m
	return _skins[name_]


static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.05, 0.075, 0.085, 0.42)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.04
		_glass.metallic_specular = 0.8
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


static func lamp(on: bool) -> StandardMaterial3D:
	if _lamp.is_empty():
		for k in 2:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.86, 0.88, 0.90)
			m.roughness = 0.12
			m.metallic = 0.2
			if k == 1:
				m.emission_enabled = true
				m.emission = Color(1.0, 0.95, 0.84)
				m.emission_energy_multiplier = 5.0
			_lamp.append(m)
	return _lamp[1 if on else 0]


## 0: tắt, 1: đèn đêm, 2: đang phanh.
static func tail(level: int) -> StandardMaterial3D:
	if _tail.is_empty():
		for k in 3:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.52, 0.03, 0.03)
			m.roughness = 0.15
			if k > 0:
				m.emission_enabled = true
				m.emission = Color(1.0, 0.06, 0.03)
				m.emission_energy_multiplier = [0.0, 1.1, 4.5][k]
			_tail.append(m)
	return _tail[level]
