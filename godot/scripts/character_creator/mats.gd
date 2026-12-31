class_name CharMats
## Vật liệu của quần áo, phụ kiện, tra theo tên vật liệu trong tệp GLB. Đuôi "_m": phần mang màu người chơi chọn.

const GAIN := 2.0 # ảnh nền của phần nhuộm màu ghi ở nửa sáng (tuyến tính)
const FABRIC := "res://characters/fabrics/%s.webp"
# tên: [ảnh sợi, số ô trên 1 m, độ nổi, nhám, kim loại, bóng, viền sáng vải]
const KIND := {
	"kim": ["", 0.0, 0.0, 0.26, 1.0, 0.5, 0.0],
	"da": ["da", 25.0, 0.55, 0.48, 0.0, 0.45, 0.0],
	"da_bong": ["da", 25.0, 0.2, 0.25, 0.0, 0.55, 0.0],
	"vai": ["vai_tho", 25.0, 0.55, 0.88, 0.0, 0.25, 0.10],
	"thun": ["vai_thun", 25.0, 0.45, 0.9, 0.0, 0.25, 0.10],
	"denim": ["denim", 22.0, 0.5, 0.88, 0.0, 0.25, 0.05],
	"len": ["len", 12.5, 0.9, 0.95, 0.0, 0.2, 0.18],
	"ni": ["ni", 18.0, 0.4, 0.95, 0.0, 0.2, 0.18],
	"lua": ["lua", 12.0, 0.25, 0.62, 0.0, 0.3, 0.15],
	"gan": ["gan", 20.0, 0.7, 0.92, 0.0, 0.2, 0.12],
	"luoi": ["luoi", 30.0, 0.7, 0.75, 0.0, 0.3, 0.05],
	"du": ["vai_tho", 25.0, 0.22, 0.74, 0.0, 0.28, 0.06],
	"nhua": ["", 0.0, 0.0, 0.38, 0.0, 0.5, 0.0],
	"cao_su": ["", 0.0, 0.0, 0.7, 0.0, 0.35, 0.0],
	"man": ["", 0.0, 0.0, 0.12, 0.0, 0.6, 0.0],
	"ngoc": ["", 0.0, 0.0, 0.16, 0.0, 0.6, 0.35],
	"go": ["", 0.0, 0.0, 0.45, 0.0, 0.45, 0.0],
	"la": ["", 0.0, 0.0, 0.62, 0.0, 0.4, 0.0],
}


## `item`: mục trong catalog (ảnh nền, nếp gấp, tỉ lệ vải nếu có). `color`: màu người chơi chọn.
static func make(mat: String, color: Color, item := {}) -> Material:
	var loose := mat.ends_with("_r") # phần dựng thêm (cổ, khuy, dây): không dùng ảnh nướng của món
	var own := mat.trim_suffix("_r").ends_with("_m")
	var kind := mat.trim_suffix("_r").trim_suffix("_m")
	if kind.begins_with("kinh"):
		return _glass(kind)
	if kind == "daquy":
		var s := StandardMaterial3D.new()
		s.albedo_color = Color(0.92, 0.95, 1.0)
		s.metallic = 0.55
		s.metallic_specular = 1.0
		s.roughness = 0.04
		s.rim_enabled = true
		return s
	var k: Array = KIND.get(kind, KIND.vai)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/char_cloth.gdshader")
	m.set_shader_parameter("tint", color if own else Color.WHITE)
	if k[0] != "":
		m.set_shader_parameter("weave_tex", load(FABRIC % k[0]))
		m.set_shader_parameter("weave_scale", Vector2.ONE * float(k[1]) * float(item.get("met", 1.0)))
		m.set_shader_parameter("weave_power", k[2])
	m.set_shader_parameter("rough", k[3])
	m.set_shader_parameter("metal", k[4])
	m.set_shader_parameter("spec", k[5])
	m.set_shader_parameter("sheen", k[6])
	m.set_shader_parameter("on_uv2", item.has("che"))
	if item.has("che"):
		m.set_shader_parameter("base_gain", GAIN if own and not loose and item.has("anh") else 1.0)
	if not loose and (own or item.get("anh_het", false) or item.has("che")):
		if item.has("nep"):
			m.set_shader_parameter("fold_tex", load("res://characters/" + item.nep))
			m.set_shader_parameter("fold_power", float(item.get("nep_manh", 1.0)))
		if item.has("bong"):
			m.set_shader_parameter("shade_tex", load("res://characters/" + item.bong))
		if item.has("anh"):
			m.set_shader_parameter("base_tex", load("res://characters/" + item.anh))
	return m


## Màu và hoa văn người chơi chọn, đổi tại chỗ không phải nạp lại món.
static func dye(m: ShaderMaterial, c: Color, on: Dictionary) -> void:
	m.set_shader_parameter("tint", c)
	var p := CharLook.item("hoa_van", String(on.get("pattern", "")))
	m.set_shader_parameter("pattern_size", float(p.get("o", 0.0)))
	if p.has("o"):
		m.set_shader_parameter("pattern_tex", load(FABRIC % ("hv_" + String(p.id))))
		m.set_shader_parameter("tint2", Color(String(on.get("color2", "f4f2ec"))))


static func _glass(kind: String) -> Material:
	var s := StandardMaterial3D.new()
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.albedo_color = Color(0.03, 0.03, 0.035, 0.90) if kind == "kinh_ram" else Color(0.9, 0.95, 1.0, 0.07)
	s.roughness = 0.05
	s.metallic_specular = 0.8
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	return s
