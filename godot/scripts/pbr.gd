class_name Pbr
extends RefCounted
## Gắn ảnh vật liệu PBR dùng chung (textures/) làm tham số mặc định cho các shader của bản đồ.
## Nguồn và giấy phép từng ảnh: textures/NGUON.md. Đóng gói lại: tools/pack-textures.py.

# Lớp ảnh hay dùng (khớp shaders/pbr.gdshaderinc).
const L_ROCK := 1.0
const L_PLASTER := 8.0
const L_ROOF := 9.0
const L_BARK := 10.0
const L_PALM_BARK := 13.0
const L_FOLIAGE := 14.0

const SURFACES := ["terrain", "road", "building_wall", "building_roof", "paving", "lawn", "stone", "limestone", "leaves", "bark", "surface", "surface_one", "old_concrete", "coast_ground", "park_ground", "park_paving", "cave_rock", "coast_road", "coast_rock", "karst", "island_road", "boat_paint"]
const LEAFY := ["leaves", "fronds", "grass", "bloom"]

static var _keep: Array = [] # giữ shader và ảnh trong bộ nhớ suốt phiên chơi


static func setup() -> void:
	var ar: TextureLayered = load("res://textures/pbr_ar.webp")
	var no: TextureLayered = load("res://textures/pbr_no.webp")
	var leaves: Texture2D = load("res://textures/leaves.webp")
	_keep = [ar, no, leaves]
	for n in SURFACES:
		var s := shader(n)
		s.set_default_texture_parameter("pbr_ar", ar)
		s.set_default_texture_parameter("pbr_no", no)
		_keep.append(s)
	for n in LEAFY:
		var s := shader(n)
		s.set_default_texture_parameter("leaf_atlas", leaves)
		_keep.append(s)


## Card rời: ảnh lọc dị hướng + khúc xạ nước; card tích hợp: bản nhẹ. Chỉ gọi lúc mở game (Quality.prepare): đổi mã shader giữa chừng là dịch lại hết.
static func set_sharp(on: bool) -> void:
	for n in SURFACES + ["water"]:
		var s := shader(n)
		var code := s.code
		var want := code.replace("#define PBR_FAST", "#define PBR_SHARP") if on else code.replace("#define PBR_SHARP", "#define PBR_FAST")
		if want != code:
			s.code = want


static func shader(n: String) -> Shader:
	return load("res://shaders/%s.gdshader" % n)


static func bark(palm: bool, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader("bark")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("layer", 13.0 if palm else 10.0)
	return m


## Bề mặt màu theo COLOR (sRGB) có thớ ảnh thật, dùng cho khối dựng bằng SurfaceTool. metres = cỡ một ô ảnh.
## `thin`: tấm mỏng nhìn được từ cả hai phía (vải dù, lá mái); khối kín để false cho nhẹ.
static func surface(layer: float, metres: float, strength := 1.0, rough := 0.8, thin := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader("surface" if thin else "surface_one")
	m.set_shader_parameter("layer", layer)
	m.set_shader_parameter("metres", metres)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("rough", rough)
	return m
