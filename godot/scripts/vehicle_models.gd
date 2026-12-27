class_name VehicleModels
extends RefCounted
## Nạp mẫu xe ở vehicles/ (dựng bằng tools/make-vehicles.py) và gắn vật liệu. Mọi xe dùng chung vật liệu, chỉ khác màu sơn.
## Tên bề mặt trong tệp: son (sơn), vo (vỏ in hình của xe điện), chung (bảng màu), kinh, den_truoc, den_sau.

const FILES := {"xe_dien": "xe_dien", "oto_gam_cao": "oto_gam_cao", "oto_bon_cua": "oto_bon_cua", "xe_tay_ga": "xe_tay_ga", "xe_so": "xe_so"}

static var _shared: StandardMaterial3D
static var _paints := {}
static var _skins := {}
static var _glass: StandardMaterial3D
static var _lamp: Array = [] # [tắt, bật]
static var _tail: Array = [] # [tắt, đèn đêm, phanh]


## `paint`: màu sơn, hoặc tên ảnh vỏ ("vang", "xanh") với xe điện. Trả về gốc xe, đầu xe quay về -Z.
static func make(kind: String, paint: Variant) -> Node3D:
	var n: Node3D = (load("res://vehicles/%s.glb" % FILES[kind]) as PackedScene).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in mi.mesh.get_surface_count():
			var which := mi.mesh.surface_get_material(i).resource_name
			var m: Material
			match which:
				"son": m = paint_of(paint if paint is Color else Color.WHITE)
				"vo": m = _skin(str(paint))
				"kinh": m = glass()
				"den_truoc": m = lamp(false)
				"den_sau": m = tail(0)
				_: m = shared()
			mi.set_surface_override_material(i, m)
	return n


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
