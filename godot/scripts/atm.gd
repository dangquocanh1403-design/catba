class_name Atm
extends Node3D
## Cây ATM quanh đảo: dựng buồng máy, đứng trước máy bấm phím nhặt đồ (G) để rút, nộp tiền (bảng máy: scripts/atm_panel.gd, tiền: scripts/wallet.gd).
## Buồng AUTOBANK Agribank ở bến cảng: theo ảnh khách chụp và vị trí trên Google Maps (209 Một Tháng Tư, 20.7250616, 107.0484045), hai máy CDM + ATM.
## Agribank 67 Cái Bèo, Saigonbank đường Một Tháng Tư: có thật ở đó, buồng một máy là ESTIMATED. Các cây "ATM 24H" (nơi ngoài thị trấn): TRANG TRÍ.
## Khung mỗi buồng: gốc giữa nền, x sang phải khi đứng trước nhìn vào, z hướng về người đứng. Chỗ đặt do tests/find_atm_spot.gd dò.

const REACH := 1.15 # m: đứng cách chỗ bấm máy chừng này
const RED := Color("9d1c37") # đỏ Agribank
const WHITE := Color("eceef0")
const GREY := Color("b9bec2")
const DARK := Color("23262b")
const STEEL := Color("8d9499")
## big: buồng hai máy; cdm: máy nhận cả nộp tiền; hue: màu bảng tên
const SPOTS := [
	{"id": "agribank_cang", "bank": "AGRIBANK", "name": "Agribank bến cảng", "at": Vector3(105.14, 3.108, 260.75), "turn": 157.5, "hue": Color("9d1c37"), "cdm": true, "big": true},
	{"id": "agribank_cai_beo", "bank": "AGRIBANK", "name": "Agribank Phố Cái Bèo", "at": Vector3(360.95, 38.712, -404.73), "turn": 180.0, "hue": Color("9d1c37"), "cdm": true},
	{"id": "saigonbank", "bank": "SAIGONBANK", "name": "Saigonbank đường Một Tháng Tư", "at": Vector3(418.39, 2.997, 662.0), "turn": 292.5, "hue": Color("1b4f9c"), "cdm": false},
	{"id": "xanh", "bank": "ATM 24H", "name": "ATM quảng trường Xanh Island", "at": Vector3(62.23, 2.084, 527.08), "turn": 292.5, "hue": Color("0f5f78"), "cdm": true},
	{"id": "benh_vien", "bank": "ATM 24H", "name": "ATM bệnh viện", "at": Vector3(-477.69, 10.927, -887.64), "turn": 0.0, "hue": Color("0f5f78"), "cdm": true},
	{"id": "xang69", "bank": "ATM 24H", "name": "ATM cây xăng Hùng Sơn", "at": Vector3(-1660.77, 5.01, -1214.38), "turn": 22.5, "hue": Color("0f5f78"), "cdm": true},
	{"id": "ben_beo", "bank": "ATM 24H", "name": "ATM Bến Bèo", "at": Vector3(1116.65, 4.54, -495.55), "turn": 45.0, "hue": Color("0f5f78"), "cdm": true},
	{"id": "cat_co_3", "bank": "ATM 24H", "name": "ATM bãi Cát Cò 3", "at": Vector3(252.11, 2.9, 1314.89), "turn": 0.0, "hue": Color("0f5f78"), "cdm": true},
	{"id": "cai_vieng", "bank": "ATM 24H", "name": "ATM Bến phà Cái Viềng", "at": Vector3(-14037.15, 3.0, -9858.04), "turn": 337.5, "hue": Color("0f5f78"), "cdm": true},
	{"id": "gia_luan", "bank": "ATM 24H", "name": "ATM Bến phà Gia Luận", "at": Vector3(-6918.56, 2.12, -14389.43), "turn": 90.0, "hue": Color("0f5f78"), "cdm": true},
	{"id": "vuon", "bank": "ATM 24H", "name": "ATM Vườn quốc gia", "at": Vector3(-6034.53, 32.608, -7354.61), "turn": 22.5, "hue": Color("0f5f78"), "cdm": true},
]

var main: Node
var player: Player
var panel: AtmPanel
var points: Array[Dictionary] = [] # từng máy: {name, bank, at, look, cdm}
var _st := {} # lớp -> SurfaceTool
var _root: Node3D
var _solid: StaticBody3D


func setup(who: Node) -> void:
	main = who
	player = who.player
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.45
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.88, 0.9, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mats := {"son": paint, "sang": glow, "kinh": glass}
	for s: Dictionary in SPOTS:
		_root = Node3D.new()
		_root.name = "Atm_" + str(s.id)
		_root.position = s.at
		_root.rotation.y = deg_to_rad(s.turn)
		add_child(_root)
		_solid = StaticBody3D.new()
		_root.add_child(_solid)
		_st.clear()
		for k: String in mats:
			_st[k] = SurfaceTool.new()
			_st[k].begin(Mesh.PRIMITIVE_TRIANGLES)
		if s.get("big", false):
			_big_booth(s)
		else:
			_small_booth(s)
		for k: String in mats:
			var mi := MeshInstance3D.new()
			mi.mesh = _st[k].commit()
			mi.material_override = mats[k]
			mi.visibility_range_end = 220.0
			if k != "son":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root.add_child(mi)
	panel = AtmPanel.new()
	panel.atm = self
	panel.visible = false
	main.hud.add_panel(panel)


# ---------- hình ----------
func _box(size: Vector3, at: Vector3, col: Color, layer := "son", turn := Basis.IDENTITY) -> void:
	var st: SurfaceTool = _st[layer]
	var h := size * 0.5
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var u := Vector3(absf(n.y) + absf(n.z), absf(n.x), 0.0).normalized() if n.z == 0.0 else Vector3.RIGHT
		if absf(n.x) > 0.5:
			u = Vector3.UP
		var v := n.cross(u)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			st.set_color(col)
			st.set_normal(turn * n)
			st.add_vertex(at + turn * ((n + u * q.x + v * q.y) * h))


func _hit(size: Vector3, at: Vector3) -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	_solid.add_child(c)


func _text(text: String, at: Vector3, high: float, col: Color, far := 40.0, bold := 0.0, slant := 0.0, turn := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.outline_size = 0
	l.pixel_size = high / 52.0 # chữ hoa cao khoảng 52 điểm ở cỡ 72
	l.modulate = col
	l.shaded = false
	l.double_sided = false
	l.position = at
	l.rotation.y = turn
	l.visibility_range_end = far
	if bold != 0.0 or slant != 0.0:
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.variation_embolden = bold
		f.variation_transform = Transform2D(Vector2(1, 0), Vector2(slant, 1), Vector2.ZERO)
		l.font = f
	_root.add_child(l)
	return l


## Một máy, mặt trước ở z, lưng ở z - 0.62. dark: máy CDM thân đen phía trên như ảnh.
func _machine(x: float, z: float, y: float, dark: bool, foot := RED) -> void:
	var skin := DARK if dark else Color("c4c9cb")
	var low := Color("dfe2e3") if dark else Color("a9afb3")
	_box(Vector3(0.62, 0.74, 0.56), Vector3(x, y + 0.42, z - 0.32), low)
	_box(Vector3(0.66, 0.06, 0.60), Vector3(x, y + 0.03, z - 0.31), DARK if dark else foot)
	_box(Vector3(0.52, 0.50, 0.012), Vector3(x, y + 0.40, z - 0.037), low.lightened(0.12)) # cửa két
	_box(Vector3(0.025, 0.05, 0.012), Vector3(x + 0.20, y + 0.42, z - 0.028), DARK)
	_box(Vector3(0.62, 0.76, 0.40), Vector3(x, y + 1.17, z - 0.40), skin) # thân trên lùi vào
	for s: float in [-1, 1]:
		_box(Vector3(0.05, 0.72, 0.20), Vector3(x + s * 0.285, y + 1.17, z - 0.12), skin) # hai má che
	_box(Vector3(0.62, 0.16, 0.22), Vector3(x, y + 1.47, z - 0.11), skin.lightened(0.06)) # mái che, chỗ ghi tên máy
	var lean := Basis(Vector3.RIGHT, -0.22)
	_box(Vector3(0.42, 0.32, 0.03), Vector3(x, y + 1.205, z - 0.185), Color("15181c"), "son", lean)
	_box(Vector3(0.33, 0.25, 0.008), Vector3(x, y + 1.21, z - 0.168), Color("1f63b8") if dark else Color("2a7f63"), "sang", lean)
	_box(Vector3(0.33, 0.045, 0.004), Vector3(x, y + 1.305, z - 0.184), Color("f4f6f8"), "sang", lean)
	for k in 3:
		_box(Vector3(0.13, 0.03, 0.004), Vector3(x + 0.08, y + 1.245 - k * 0.055, z - 0.171 + k * 0.012), Color("dce9f7"), "sang", lean)
	for s: float in [-1, 1]: # bốn phím mỗi bên màn hình
		for k in 4:
			_box(Vector3(0.026, 0.024, 0.014), Vector3(x + s * 0.19, y + 1.295 - k * 0.058, z - 0.186 + k * 0.013), Color("d9dcdd"), "son", lean)
	var desk := Basis(Vector3.RIGHT, 0.30)
	_box(Vector3(0.56, 0.035, 0.27), Vector3(x, y + 0.86, z - 0.12), skin.lightened(0.04), "son", desk) # mặt bàn phím
	for r in 4:
		for c in 4:
			var hue: Color = [Color("c8343a"), Color("e0b82e"), Color("37a35a"), Color("d3d7d9")][r] if c == 3 else Color("e4e7e8")
			_box(Vector3(0.026, 0.014, 0.022), Vector3(x - 0.10 + c * 0.034, y + 0.888 - (r - 1.5) * 0.0086 - 0.003, z - 0.155 + r * 0.030), hue, "son", desk)
	_box(Vector3(0.11, 0.05, 0.04), Vector3(x + 0.18, y + 1.005, z - 0.175), DARK) # khe thẻ
	_box(Vector3(0.075, 0.008, 0.006), Vector3(x + 0.18, y + 1.005, z - 0.152), Color("5cf08a"), "sang")
	_box(Vector3(0.12, 0.03, 0.03), Vector3(x - 0.18, y + 1.005, z - 0.180), DARK) # khe hóa đơn
	_box(Vector3(0.30, 0.055, 0.03), Vector3(x, y + 0.735, z - 0.035), DARK) # khe nhả tiền
	_box(Vector3(0.24, 0.010, 0.006), Vector3(x, y + 0.735, z - 0.018), Color("7fd0ff"), "sang")
	_hit(Vector3(0.66, 1.56, 0.62), Vector3(x, y + 0.78, z - 0.31))


## Hàng logo thẻ nhận được (ô màu, không vẽ logo thật).
func _cards(x: float, y: float, z: float) -> void:
	for k in 5:
		_box(Vector3(0.075, 0.045, 0.004), Vector3(x + (k - 2) * 0.09, y, z), Color("f4f5f6"))
		_box(Vector3(0.05, 0.016, 0.006), Vector3(x + (k - 2) * 0.09, y, z), [Color("2f57a8"), Color("1c3f94"), Color("e0662e"), Color("2c8f62"), Color("c62f3a")][k])


func _point(s: Dictionary, x: float, z: float, cdm: bool) -> void:
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(s.turn)), s.at)
	points.append({"id": s.id, "name": s.name, "bank": s.bank, "cdm": cdm, "at": t * Vector3(x, 0.1, z + 0.45), "look": t * Vector3(x, 1.2, z - 0.2), "hue": s.hue})


func _big_booth(s: Dictionary) -> void:
	const W := 3.5
	const D := 2.3
	const F := 0.10 # nền
	const H := 2.42 # trần
	_box(Vector3(W + 0.3, F + 0.4, D + 0.3), Vector3(0, F * 0.5 - 0.2, 0), Color("9c9a96"))
	_box(Vector3(W, 0.012, D), Vector3(0, F + 0.006, 0), Color("dedcd6"))
	for i in range(-2, 3): # mạch gạch 60 cm
		_box(Vector3(0.006, 0.002, D), Vector3(i * 0.6, F + 0.013, 0), Color("b5b3ad"))
	for i in range(-1, 2):
		_box(Vector3(W, 0.002, 0.006), Vector3(0, F + 0.013, i * 0.6), Color("b5b3ad"))
	_hit(Vector3(W + 0.3, F + 0.4, D + 0.3), Vector3(0, F * 0.5 - 0.2, 0))
	var back := -D * 0.5
	_box(Vector3(W, H - F, 0.08), Vector3(0, (H + F) * 0.5, back + 0.04), WHITE)
	_hit(Vector3(W, H - F, 0.10), Vector3(0, (H + F) * 0.5, back + 0.05))
	for x: float in [-0.85, 0.75]: # nẹp đỏ sau máy
		_box(Vector3(0.92, H - F, 0.03), Vector3(x, (H + F) * 0.5, back + 0.095), RED)
		_cards(x, F + 1.80, back + 0.113)
		for k in 4:
			_box(Vector3(0.03, 0.03, 0.01), Vector3(x + (k - 1.5) * 0.2, F + 2.18, back + 0.112), Color("4a0d1a"))
	_text("CDM", Vector3(-1.07, F + 1.97, back + 0.116), 0.11, Color.WHITE, 40.0, 0.6)
	_text("ATM", Vector3(0.53, F + 1.97, back + 0.116), 0.11, Color.WHITE, 40.0, 0.6)
	_machine(-0.85, back + 0.74, F, true)
	_machine(0.75, back + 0.74, F, false)
	_text("AGRIBANK", Vector3(0.75, F + 1.47, back + 0.743), 0.055, RED, 14.0)
	_text("AGRIBANK", Vector3(-0.85, F + 1.47, back + 0.743), 0.055, WHITE, 14.0)
	_box(Vector3(0.03, 0.22, 0.4), Vector3(0.75 + 0.35, F + 1.2, back + 0.45), Color(0.8, 0.9, 0.9), "kinh") # tấm che bên
	_box(Vector3(0.22, 0.30, 0.22), Vector3(-0.05, F + 0.15, back + 0.28), Color("1d1e20")) # thùng rác
	# Khung và kính
	for x: float in [-1, 1]:
		for z: float in [-1, 1]:
			_box(Vector3(0.07, H - F, 0.07), Vector3(x * (W * 0.5 - 0.035), (H + F) * 0.5, z * (D * 0.5 - 0.035)), RED)
		_box(Vector3(0.05, 0.06, D), Vector3(x * (W * 0.5 - 0.035), F + 0.04, 0), RED)
		_box(Vector3(0.012, H - F - 0.1, D - 0.14), Vector3(x * (W * 0.5 - 0.035), (H + F) * 0.5, 0), WHITE, "kinh")
		_box(Vector3(0.016, 0.10, D - 0.14), Vector3(x * (W * 0.5 - 0.035), F + 1.05, 0), Color("dfe5e6")) # dải dán mờ
		_hit(Vector3(0.07, H - F, D), Vector3(x * (W * 0.5 - 0.035), (H + F) * 0.5, 0))
		# vách kính trước và cánh cửa đang mở
		var front := D * 0.5 - 0.035
		var side := W * 0.5 - 0.07 - 0.80
		_box(Vector3(0.80, H - F - 0.1, 0.012), Vector3(x * (side + 0.40), (H + F) * 0.5, front), WHITE, "kinh")
		_box(Vector3(0.80, 0.10, 0.016), Vector3(x * (side + 0.40), F + 1.05, front), Color("dfe5e6"))
		_hit(Vector3(0.80, H - F, 0.06), Vector3(x * (side + 0.40), (H + F) * 0.5, front))
		_box(Vector3(0.012, H - F - 0.14, 0.82), Vector3(x * side, (H + F) * 0.5, front + 0.43), WHITE, "kinh")
		_box(Vector3(0.05, 0.05, 0.14), Vector3(x * side, F + 0.03, front + 0.09), STEEL)
		_box(Vector3(0.05, 0.05, 0.14), Vector3(x * side, H - 0.06, front + 0.09), STEEL)
		_box(Vector3(0.10, 0.018, 0.018), Vector3(x * side, F + 0.75, front + 0.72), STEEL)
		_box(Vector3(0.10, 0.018, 0.018), Vector3(x * side, F + 1.35, front + 0.72), STEEL)
		for k: float in [-1, 1]:
			_box(Vector3(0.026, 0.9, 0.026), Vector3(x * side + k * 0.05, F + 1.05, front + 0.72), DARK) # tay nắm
		_hit(Vector3(0.05, H - F, 0.82), Vector3(x * side, (H + F) * 0.5, front + 0.43))
	_box(Vector3(W, 0.07, 0.07), Vector3(0, H - 0.035, D * 0.5 - 0.035), RED)
	# Mái, bảng tên
	_box(Vector3(W + 0.9, 0.05, D + 0.7), Vector3(0, H + 0.025, 0.1), WHITE)
	for x: float in [-1.0, 0.0, 1.0]:
		_box(Vector3(0.14, 0.012, 0.14), Vector3(x, H - 0.006, 0.0), Color("fff7e6"), "sang")
		_box(Vector3(0.12, 0.01, 0.12), Vector3(x, H - 0.005, D * 0.5 + 0.2), Color("fff7e6"), "sang")
	_box(Vector3(W + 0.9, 0.62, D + 0.7), Vector3(0, H + 0.36, 0.1), RED)
	_box(Vector3(2.0, 0.92, 0.30), Vector3(0, H + 0.36, D * 0.5 + 0.43), Color("f6f8fb"), "sang")
	_box(Vector3(2.02, 0.94, 0.26), Vector3(0, H + 0.36, D * 0.5 + 0.42), Color("8a8f94"))
	var face := D * 0.5 + 0.585
	_box(Vector3(0.27, 0.27, 0.01), Vector3(-0.72, H + 0.36, face), Color("20264a")) # ô vuông thay logo
	_text("AGRIBANK", Vector3(0.17, H + 0.36, face + 0.004), 0.175, Color("20242c"), 120.0)
	for x: float in [-1, 1]:
		_text("AUTOBANK", Vector3(x * 1.60, H + 0.42, D * 0.5 + 0.457), 0.125, Color.WHITE, 90.0, 0.9, 0.18)
		_text("Hotline: 1900 558818", Vector3(x * 1.60, H + 0.22, D * 0.5 + 0.457), 0.062, Color.WHITE, 40.0)
		_text("AUTOBANK", Vector3(x * (W * 0.5 + 0.455), H + 0.38, 0.1), 0.16, Color.WHITE, 90.0, 0.9, 0.18, x * PI * 0.5)
	_box(Vector3(0.12, 0.07, 0.12), Vector3(1.45, H - 0.04, -0.7), DARK) # camera
	_hit(Vector3(W + 0.9, 0.7, D + 0.7), Vector3(0, H + 0.36, 0.1))
	_point(s, -0.85, back + 0.74, true)
	_point(s, 0.75, back + 0.74, false)


func _small_booth(s: Dictionary) -> void:
	const W := 1.3
	const D := 1.15
	const H := 2.3
	const F := 0.06
	var hue: Color = s.hue
	var back := -D * 0.5
	_box(Vector3(W, F + 0.4, D), Vector3(0, F * 0.5 - 0.2, 0), Color("9c9a96"))
	_hit(Vector3(W, F + 0.4, D), Vector3(0, F * 0.5 - 0.2, 0))
	_box(Vector3(W, H, 0.07), Vector3(0, H * 0.5, back + 0.035), WHITE)
	_box(Vector3(0.92, H - 0.1, 0.02), Vector3(0, H * 0.5, back + 0.08), hue)
	_cards(0, F + 1.82, back + 0.093)
	_text("ATM", Vector3(0, F + 2.0, back + 0.096), 0.12, Color.WHITE, 35.0, 0.6)
	for x: float in [-1, 1]:
		_box(Vector3(0.05, H, 0.05), Vector3(x * (W * 0.5 - 0.025), H * 0.5, D * 0.5 - 0.025), hue)
		_box(Vector3(0.05, H, 0.34), Vector3(x * (W * 0.5 - 0.025), H * 0.5, back + 0.17), hue)
		_box(Vector3(0.012, H - 0.6, D - 0.40), Vector3(x * (W * 0.5 - 0.025), H * 0.5 + 0.2, 0.14), WHITE, "kinh")
		_hit(Vector3(0.05, H, D), Vector3(x * (W * 0.5 - 0.025), H * 0.5, 0))
	_machine(0, back + 0.72, F, s.cdm, hue)
	_text(s.bank, Vector3(0, F + 1.47, back + 0.723), 0.05, WHITE if s.cdm else hue, 12.0)
	_box(Vector3(W + 0.1, 0.46, D + 0.16), Vector3(0, H + 0.23, 0.03), hue)
	_box(Vector3(W + 0.02, 0.36, 0.02), Vector3(0, H + 0.23, D * 0.5 + 0.115), Color("f6f8fb"), "sang")
	_text(s.bank, Vector3(0, H + 0.23, D * 0.5 + 0.128), minf(0.17, 1.12 / (str(s.bank).length() * 0.95)), hue, 90.0, 0.8)
	for x: float in [-1, 1]:
		_text("ATM", Vector3(x * (W * 0.5 + 0.062), H + 0.23, 0.03), 0.2, Color.WHITE, 90.0, 0.9, 0.0, x * PI * 0.5)
	_box(Vector3(0.7, 0.012, 0.12), Vector3(0, H - 0.006, 0.1), Color("fff7e6"), "sang")
	_box(Vector3(0.09, 0.06, 0.09), Vector3(0.48, H - 0.03, 0.35), DARK)
	_hit(Vector3(W + 0.1, 0.46, D + 0.16), Vector3(0, H + 0.23, 0.03))
	_hit(Vector3(W, H, 0.1), Vector3(0, H * 0.5, back + 0.05))
	_point(s, 0, back + 0.72, s.cdm)


# ---------- dùng máy ----------
func near() -> Dictionary:
	if not main.walking or player.riding != null or player.swimming or player.fallen():
		return {}
	var best := {}
	var far := REACH
	for q: Dictionary in points:
		var d: float = (q.at as Vector3).distance_to(player.global_position)
		if d < far:
			far = d
			best = q
	return best


func prompt() -> String:
	var q := near()
	return "" if q.is_empty() else "%s: dùng máy %s" % [Keys.text("nhat_do"), "rút, nộp tiền" if q.cdm else "ATM rút tiền"]


func take(event: InputEvent) -> bool:
	if not event.is_action_pressed("nhat_do"):
		return false
	var q := near()
	if q.is_empty():
		return false
	panel.point = q
	main.hud.open_modal(panel)
	return true


## Đang bấm máy thì đứng quay mặt vào máy.
func _process(delta: float) -> void:
	if panel == null or not panel.visible:
		return
	if player.fallen() or main.vitals.health <= 0.0 or (panel.point.at as Vector3).distance_to(player.global_position) > REACH + 0.6:
		main.hud.close_modal()
		return
	var d: Vector3 = panel.point.look - player.global_position
	player._body.rotation.y = lerp_angle(player._body.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-delta * 9.0))


## Cây gần nhất tính theo đường chim bay.
func nearest_to(p: Vector3) -> Dictionary:
	var best: Dictionary = points[0]
	for q in points:
		if (q.at as Vector3).distance_squared_to(p) < (best.at as Vector3).distance_squared_to(p):
			best = q
	return best


func dots() -> Array:
	return SPOTS.map(func(s: Dictionary) -> Vector2: return Vector2(s.at.x, s.at.z))
