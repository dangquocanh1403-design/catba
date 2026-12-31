class_name PoliceHQ
extends CivicKit
## Trụ sở Công an Đặc khu Cát Hải (trước là Công an huyện Cát Hải), số 16 đường 1/4, thị trấn Cát Bà.
## Vị trí, đường bao: Esri World Imagery z18 trừ độ nghiêng ảnh, đối chiếu ảnh chụp từ mái nhà xuống phố (tools/civic.py). Hình dáng, màu, chữ: theo ảnh chụp
## mặt tiền, mặt bắc, sân sau năm 2022 và thông báo địa chỉ của chính quyền năm 2025 (ảnh chỉ để xem). Khung nhà: gốc giữa chân mặt trước, x sang phải là phía bắc,
## z ra phố. ESTIMATED: chiều cao tầng, bề rộng từng mảng, mặt sau, mái, cổng bắc, sân sau, cao độ. TRANG TRÍ: bên trong nhà, xe, người, chậu cây, chữ nhỏ trên bảng.

const O := Vector2(58.0, 382.2) # giữa chân mặt trước (game)
const G0 := 32.4
const FL := 3.35 # sàn tầng 1 so với G0
const LV := 3.4
const TOP := FL + LV * 6.0
const BAYS := [[5.25, 7.45], [9.05, 11.25]]
const LEDGE := Color("efe6c4")
const TERRACOTTA := Color("c06a43")
const YARD_PINK := Color("b98a80")
const CLOTH_RED := Color("b3161b")

var _yy := 0.0


func raise_hq(leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	if terrain.civic.is_empty():
		return
	setup(leaves, noise_tex, cars, 1945)
	_yy = 32.6 - G0
	_mass("HqFront", _facade, 2600.0, 420.0)
	_mass("HqBody", _body, 2600.0, 420.0)
	_mass("HqPorch", _porch, 1200.0, 330.0)
	_mass("HqInside", _inside, 75.0, 60.0)
	_mass("HqAnnex", _annex, 2200.0, 360.0)
	_mass("HqYard", _yard_front, 700.0, 260.0)
	_mass("HqBack", _yard_back, 900.0, 260.0)
	_vehicles()
	_plants_here()
	_folk()
	_routes()


func _at_hq() -> void:
	_front(O, Vector2(1, 0), G0)


## Điểm khung nhà -> thế giới.
func _w(x: float, y: float, z: float) -> Vector3:
	return Vector3(O.x + z, G0 + y, -(O.y + x))


# ---------- mặt tiền ----------

func _facade() -> void:
	_at_hq()
	# trụ tường và các ô cửa hai bên khối giữa
	for s: float in [-1.0, 1.0]:
		for q: Array in [[2.75, 5.25], [7.45, 9.05], [11.25, 12.8]]:
			var a := minf(s * float(q[0]), s * float(q[1]))
			var b := maxf(s * float(q[0]), s * float(q[1]))
			var low := FL + 3.45 if q[0] == 2.75 else FL - 0.05
			_box3("wall", Vector3(a, low, -0.34), Vector3(b, TOP + (1.75 if q[0] == 2.75 else 0.0), 0), CREAM_WALL)
		for q: Array in BAYS:
			var c := s * (float(q[0]) + float(q[1])) * 0.5
			_on(Vector3(c, 0, -0.22), 0.0, _bay.bind(2.2))
	# khối giữa: vách kính tầng 2-6
	_curtain()
	# mái đua: hai bên và khối giữa nhô cao
	for s: float in [-1.0, 1.0]:
		var a := minf(s * 5.25, s * 13.1)
		var b := maxf(s * 5.25, s * 13.1)
		_box3("wall", Vector3(a, TOP, -1.2), Vector3(b, TOP + 0.16, 0.72), Color("f7f4e6"))
		_box3("wall", Vector3(a, TOP + 0.16, -0.5), Vector3(b, TOP + 0.62, 0.80), Color("f7f4e6"))
		_box3("wall", Vector3(a, TOP + 0.62, -0.5), Vector3(b, TOP + 0.70, 0.86), Color("dfe3d2"))
	_box3("wall", Vector3(-5.25, TOP, -5.8), Vector3(5.25, TOP + 1.75, -0.34), CREAM_WALL)
	_face_q("wall", -2.75, 2.75, TOP - 0.1, TOP + 1.75, -0.02, CREAM_WALL)
	_box3("wall", Vector3(-5.95, TOP + 1.75, -6.3), Vector3(5.95, TOP + 1.93, 0.95), Color("f7f4e6"))
	_box3("wall", Vector3(-5.95, TOP + 1.93, -6.3), Vector3(5.95, TOP + 2.36, 1.03), Color("f7f4e6"))
	_box3("wall", Vector3(-6.02, TOP + 2.36, -6.36), Vector3(6.02, TOP + 2.43, 1.10), Color("dfe3d2"))
	# chân tường trắng, gờ phào
	for s: float in [-1.0, 1.0]:
		var a := minf(s * 3.05, s * 12.95)
		var b := maxf(s * 3.05, s * 12.95)
		_box3("wall", Vector3(a, -0.9, -0.3), Vector3(b, FL - 0.62, 0.12), WHITE_WALL)
		for k in 3:
			_box3("wall", Vector3(a - 0.0, FL - 0.62 + 0.13 * k, -0.3), Vector3(b, FL - 0.49 + 0.13 * k, 0.17 + 0.07 * k), WHITE_WALL.darkened(0.02 * (2 - k)))
		_box3("wall", Vector3(a, FL - 0.23, -0.3), Vector3(b, FL - 0.05, 0.02), CREAM_WALL)
	_hit3(Vector3(-12.95, -0.9, -0.3), Vector3(-3.0, FL, 0.12))
	_hit3(Vector3(3.0, -0.9, -0.3), Vector3(12.95, FL, 0.12))


## Một cột cửa: mảng ốp gạch đỏ, gờ kem, cửa sổ bốn cánh có hoa sắt, sáu tầng.
func _bay(w: float) -> void:
	var st := {"cols": 3, "grille": true, "reveal": CREAM_WALL, "lit": 0.45}
	var gaps := []
	for f in 6:
		var y := FL + LV * f
		gaps.append([-w * 0.5, w * 0.5, y + 0.85, y + 2.75])
	_holed("brick", -w * 0.5, w * 0.5, FL - 0.05, TOP, 0.0, 1.0, gaps, BRICK_RED, false)
	for g: Array in gaps:
		_win(0.0, g[2], w, float(g[3]) - float(g[2]), 0.12, st)
		for yy: float in [float(g[2]) - 0.12, float(g[3])]:
			_box3("trim", Vector3(-w * 0.5, yy, 0), Vector3(w * 0.5, yy + 0.12, 0.14), LEDGE)


func _curtain() -> void:
	const Y0 := FL + 3.95
	const Y1 := TOP - 0.1
	var bar := Color("23282b")
	_face_q("pane", -2.75, 2.75, Y0, Y1, -0.30, Color("93a6a6").darkened(0.5))
	for s: float in [-1.0, 1.0]:
		_quad("wall", Vector3(s * 2.75, Y0 - 0.4, -0.34), Vector3(s * 2.75, Y0 - 0.4, 0), Vector3(s * 2.75, Y1, 0), Vector3(s * 2.75, Y1, -0.34), Vector3(-s, 0, 0), CREAM_WALL.darkened(0.08))
	for f in 5: # dải trắng ngang sàn mỗi tầng, tay vịn sau kính
		var y := FL + LV * (f + 1)
		_face_q("glass", -2.72, 2.72, maxf(y - 0.12, Y0), y + 0.62, -0.285, Color("c9d2d2"))
		for q in 3:
			_face_q("steel", -2.72, 2.72, y + 0.74 + 0.16 * q, y + 0.765 + 0.16 * q, -0.282, Color("aeb9ba"))
	for k in 5:
		var x := -2.75 + 5.5 * k / 4.0
		_box3("trim", Vector3(x - 0.05, Y0, -0.32), Vector3(x + 0.05, Y1, -0.19), bar)
	var rows := [Y0]
	for f in 5:
		var y := FL + LV * (f + 1)
		rows.append_array([y + 0.65, y + 1.35, y + 2.55])
	rows.append(Y1)
	for y: float in rows:
		if y < Y1 + 0.01:
			_box3("trim", Vector3(-2.75, y - 0.035, -0.32), Vector3(2.75, y + 0.035, -0.20), bar)
	for q: Array in [[0, 0], [3, 0], [0, 2], [3, 1], [3, 3], [0, 4]]: # vài ô hất ra ngoài (ảnh)
		var x0 := -2.75 + 1.375 * int(q[0])
		var y := FL + LV * (int(q[1]) + 1) + 1.38
		var a := Vector3(x0 + 0.06, y + 1.14, -0.18)
		var out := Vector3(0, -1.12, 0.34)
		for f: float in [-1.0, 1.0]:
			_quad("glass", a, a + Vector3(1.25, 0, 0), a + Vector3(1.25, 0, 0) + out, a + out, Vector3(0, 0.3, f), Color("5d7076"))
		for e: Array in [[a, a + out], [a + Vector3(1.25, 0, 0), a + Vector3(1.25, 0, 0) + out], [a + out, a + out + Vector3(1.25, 0, 0)]]:
			_strut(e[0], e[1], 0.06, bar)
	# huy hiệu trên nền đỏ
	_box3("trim", Vector3(-1.42, 13.75, -0.2), Vector3(1.42, 17.05, 0.02), Color("c01a20"))
	_badge(0.0, 15.45, 0.03, 1.12)


# ---------- thân nhà, cánh lùi, mái ----------

func _rear_style() -> Dictionary:
	return {"wall": CREAM_WALL, "sill": 0.85, "h": 1.9, "cols": 3, "ledge": LEDGE, "brick": BRICK_RED, "grille": true, "lit": 0.4, "deep": 0.12}


func _body() -> void:
	_at_hq()
	var st := _rear_style()
	var plain := st.duplicate()
	plain.erase("brick")
	# cánh bắc lùi 2,5 m, cao bằng nhà chính, tầng trệt là cửa gara
	_on(Vector3(14.5, 0, -2.5), 0.0, func() -> void:
		_elev(-1.7, 1.7, FL, 6, LV, [[0.0, 1.9]], st)
		_box3("wall", Vector3(-1.7, TOP, -0.6), Vector3(2.1, TOP + 0.62, 0.45), Color("f7f4e6"))
		_box3("wall", Vector3(-1.7, FL - 0.4, -0.3), Vector3(1.85, FL + 0.02, 0.22), Color("f7f4e6")))
	_on(Vector3(16.2, 0, -8.25), PI * 0.5, _elev.bind(-5.75, 5.75, FL, 6, LV, [[-3.6, 1.7], [0.0, 1.7], [3.6, 1.7]], st)) # mặt bắc
	_on(Vector3(12.8, 0, -1.25), PI * 0.5, _elev.bind(-1.25, 0.95, FL, 6, LV, [[0.0, 0.7]], st)) # má tường bắc của khối chính
	_box3("wall", Vector3(12.46, FL - 0.05, -0.34), Vector3(12.8, TOP, 0.0), CREAM_WALL)
	# cánh nam lùi, thấp hơn một tầng
	_on(Vector3(-13.8, 0, -3.0), 0.0, func() -> void:
		_face_q("wall", -1.0, 1.0, -0.9, TOP - LV, 0.0, CREAM_WALL)
		for f in 5:
			_win_flat(0.0, FL + LV * f + 1.0, 0.8, 1.5)
		_box3("wall", Vector3(-1.4, TOP - LV, -1.0), Vector3(1.0, TOP - LV + 0.5, 0.4), Color("f7f4e6")))
	_on(Vector3(-14.8, 0, -8.5), -PI * 0.5, func() -> void: # mặt nam cánh nam
		_face_q("wall", -5.5, 5.5, -0.9, FL, 0.0, WHITE_WALL)
		_elev(-5.5, 5.5, FL, 5, LV, [[-3.4, 1.5], [0.0, 1.5], [3.4, 1.5]], plain))
	_on(Vector3(-12.8, 0, -1.5), -PI * 0.5, _elev.bind(-1.16, 1.5, FL, 6, LV, [[0.2, 0.7]], st))
	_on(Vector3(-12.8, 0, -8.5), -PI * 0.5, func() -> void: # phần nhà chính nhô trên cánh nam
		_face_q("wall", -5.5, 5.5, TOP - LV, TOP, 0.0, CREAM_WALL)
		for x: float in [-3.4, 0.0, 3.4]:
			_win_flat(x, TOP - LV + 0.95, 1.5, 1.7))
	# mặt sau, hai cánh ôm giếng trời
	_on(Vector3(10.5, 0, -14.0), PI, _elev.bind(-5.7, 5.7, FL, 6, LV, [[-4.0, 1.8], [-0.4, 1.8], [3.4, 1.8]], plain))
	_on(Vector3(-8.5, 0, -14.0), PI, func() -> void:
		_elev(-4.3, 4.3, FL, 6, LV, [[-2.4, 1.8], [2.0, 1.8]], plain)
		_elev(4.3, 6.3, FL, 5, LV, [[5.3, 0.8]], plain)
		_face_q("wall", -4.3, 6.3, -0.9, FL, 0.0, WHITE_WALL))
	_on(Vector3(0.3, 0, -6.0), PI, _elev.bind(-4.5, 4.5, FL + LV, 5, LV, [[-2.6, 1.8], [0.4, 1.8], [3.0, 1.2]], plain))
	_on(Vector3(4.8, 0, -10.0), -PI * 0.5, _elev.bind(-4.0, 4.0, FL + LV, 5, LV, [[-1.8, 1.6], [1.8, 1.6]], plain))
	_on(Vector3(-4.2, 0, -10.0), PI * 0.5, _elev.bind(-4.0, 4.0, FL + LV, 5, LV, [[-1.8, 1.6], [1.8, 1.6]], plain))
	_on(Vector3(0.3, 0, -14.0), PI, func() -> void: # tường sau của sảnh thấp
		_holed("wall", -4.5, 4.5, -0.9, FL + 3.95, 0.0, 1.0, [[-3.4, -1.6, FL + 1.0, FL + 2.6], [1.6, 3.4, FL + 1.0, FL + 2.6]], CREAM_WALL, false)
		for x: float in [-2.5, 2.5]:
			_win(x, FL + 1.0, 1.8, 1.6, 0.12, plain))
	# ống nước mưa mặt sau và mặt bắc
	for q: Array in [[4.55, -14.06], [15.9, -14.06], [-4.0, -14.06], [16.26, -13.6], [16.26, -2.9]]:
		_tube(Vector3(q[0], -0.2, q[1]), Vector3(q[0], TOP, q[1]), 0.055, 0.055, Color("e9e4d0"), "trim", 6, false)
	for q: Array in [[8.0, 3], [11.6, 1], [13.4, 4], [-6.6, 2], [-10.6, 4]]: # cục nóng mặt sau
		_unit(Vector3(q[0], FL + LV * int(q[1]) + 0.1, -14.0), PI)
	for f: int in [1, 3, 5]:
		_unit(Vector3(16.2, FL + LV * f + 0.1, -5.0 - f), PI * 0.5)
	# mái: sân thượng lát gạch đỏ, tường chắn mái, tum thang, mái tôn trắng phía nam, bồn nước
	for r: Array in [[-12.8, 12.8, -6.0, 0.0], [4.8, 12.8, -14.0, -6.0], [-12.8, -4.2, -14.0, -6.0], [12.8, 16.2, -14.0, -2.5]]:
		_top_q("tile", r[0], r[1], r[2], r[3], TOP + 0.03, TERRACOTTA)
	_top_q("sheet", -14.8, -12.8, -14.0, -3.0, TOP - LV + 0.05, Color("d9dcda"))
	_top_q("concrete", -4.2, 4.8, -14.0, -6.0, FL + 3.95, Color("9aa08f"))
	for e: Array in [[-12.8, -14.0, -4.2, -14.0], [4.8, -14.0, 16.2, -14.0], [16.2, -14.0, 16.2, -2.5], [16.2, -2.5, 12.8, -2.5], [12.8, -2.5, 12.8, 0.4], [-12.8, 0.4, -12.8, -14.0], [-4.2, -14.0, -4.2, -6.0], [-4.2, -6.0, 4.8, -6.0], [4.8, -6.0, 4.8, -14.0], [-12.8, 0.4, -5.95, 0.4], [5.95, 0.4, 12.8, 0.4]]:
		_wall3(Vector3(e[0], TOP, e[1]), Vector3(e[2], TOP, e[3]), 1.0, 0.2, CREAM_WALL, Color("f7f4e6"))
	_box3("wall", Vector3(6.2, TOP, -11.0), Vector3(10.2, TOP + 2.7, -7.4), CREAM_WALL)
	_box3("wall", Vector3(5.9, TOP + 2.7, -11.3), Vector3(10.5, TOP + 2.86, -7.1), Color("f7f4e6"))
	_on(Vector3(8.2, TOP, -7.4), 0.0, _leaf_door.bind(0.0, 0.0, 0.9, 2.1, Color("6b7479"), "", false))
	for z: float in [-13.0, -8.0, -3.0]: # khung mái tôn trắng (ảnh vệ tinh: mảng trắng góc nam)
		for x: float in [-12.5, -9.2]:
			_strut(Vector3(x, TOP, z), Vector3(x, TOP + (2.5 if x < -10.0 else 2.9), z), 0.09, STEEL)
		_strut(Vector3(-12.9, TOP + 2.45, z), Vector3(-8.8, TOP + 2.95, z), 0.09, STEEL)
	_quad("sheet", Vector3(-13.2, TOP + 2.5, -13.6), Vector3(-8.7, TOP + 3.05, -13.6), Vector3(-8.7, TOP + 3.05, -2.4), Vector3(-13.2, TOP + 2.5, -2.4), Vector3(-0.12, 1, 0).normalized(), Color("e8eae8"))
	for q: Array in [[11.4, -12.4], [13.6, -12.4]]:
		_xf_tank(Vector3(q[0], TOP, q[1]))
	for k in 5:
		_strut(Vector3(-2.4 + 1.2 * k, TOP + 2.4, -3.0), Vector3(-2.4 + 1.2 * k, TOP + 2.4 + 1.6 + 0.5 * (k % 2), -3.0), 0.03, Color("b9bec1"))
	_strut(Vector3(4.6, TOP + 2.4, -4.6), Vector3(4.6, TOP + 7.6, -4.6), 0.07, Color("b9bec1")) # cột thu sét, ăng ten
	_strut(Vector3(4.1, TOP + 6.2, -4.6), Vector3(5.1, TOP + 6.2, -4.6), 0.03, Color("b9bec1"))
	# khối va chạm
	_hit3(Vector3(-12.8, -0.9, -14.0), Vector3(-9.0, TOP, 0.0))
	_hit3(Vector3(-14.8, -0.9, -14.0), Vector3(-12.8, TOP - LV, -3.0))
	_hit3(Vector3(-9.0, -0.9, -14.0), Vector3(-4.2, TOP, -6.0))
	_hit3(Vector3(10.0, FL - 0.4, -14.0), Vector3(12.8, TOP, 0.0))
	_hit3(Vector3(12.8, FL - 0.4, -14.0), Vector3(16.2, TOP, -2.5))
	_hit3(Vector3(4.8, FL - 0.4, -14.0), Vector3(10.0, TOP, -6.0))
	_hit3(Vector3(-9.0, FL + 3.1, -6.0), Vector3(10.0, TOP, 0.0))
	_hit3(Vector3(-4.2, FL + 3.6, -14.0), Vector3(4.8, FL + 3.95, -6.0))
	_hit3(Vector3(-9.0, -0.9, -13.9), Vector3(3.2, FL, -0.2))


## Cửa sổ dán trên mặt tường phẳng (chỗ khuất, không cần khoét).
func _win_flat(x: float, y: float, w: float, h: float) -> void:
	_box3("trim", Vector3(x - w * 0.5 - 0.06, y - 0.06, 0), Vector3(x + w * 0.5 + 0.06, y + h + 0.06, 0.04), LEDGE)
	_face_q("trim", x - w * 0.5, x + w * 0.5, y, y + h, 0.045, FRAME_DARK)
	for s: float in [-1.0, 1.0]:
		_face_q("pane", x + s * w * 0.25 - w * 0.21, x + s * w * 0.25 + w * 0.21, y + 0.05, y + h - 0.05, 0.05, Color.BLACK if _rng.randf() < 0.6 else Color("d9cfae"))


func _wall3(a: Vector3, b: Vector3, h: float, w: float, col: Color, cap: Color) -> void:
	_bar("wall", a, b, w, h, col)
	_bar("wall", a + Vector3.UP * h, b + Vector3.UP * h, w + 0.12, 0.08, cap)


func _unit(at: Vector3, yaw: float) -> void:
	_on(at, yaw, func() -> void:
		_box3("trim", Vector3(-0.4, 0, 0.12), Vector3(0.4, 0.56, 0.42), Color("e4e5e1"))
		for k in 12:
			var a := TAU * k / 12.0
			var b := TAU * (k + 1) / 12.0
			_tri("trim", Vector3(-0.1, 0.28, 0.426), Vector3(-0.1 + cos(a) * 0.22, 0.28 + sin(a) * 0.22, 0.426), Vector3(-0.1 + cos(b) * 0.22, 0.28 + sin(b) * 0.22, 0.426), Vector3.BACK, Color("3a3e41") if k % 2 else Color("4c5154"))
		_box3("steel", Vector3(-0.35, -0.05, 0.0), Vector3(0.35, 0.0, 0.42), Color("8b8f92")))


func _xf_tank(at: Vector3) -> void:
	_on(at, 0.0, func() -> void:
		for s: float in [-0.5, 0.5]:
			_box3("concrete", Vector3(-0.8, 0, s - 0.1), Vector3(0.8, 0.5, s + 0.1), Color("a9a69d"))
		_turned("steel", Vector3.ZERO, [[0.0, 0.5], [0.62, 0.5], [0.66, 0.6], [0.66, 1.9], [0.55, 2.05], [0.2, 2.12], [0.2, 2.2], [0.0, 2.2]], 14, Color("d5dadd")))


# ---------- sảnh đón, bậc thềm, chốt gác ----------

func _porch() -> void:
	_at_hq()
	var slab := FL + 3.1
	_box3("wall", Vector3(-4.1, slab, -0.1), Vector3(4.1, slab + 0.16, 3.35), Color("f6f5f0"))
	_box3("wall", Vector3(-4.1, slab + 0.16, -0.1), Vector3(4.1, slab + 0.95, 3.35), Color("f0efe8"))
	_box3("trim", Vector3(-4.16, slab + 0.1, 3.35), Vector3(4.16, slab + 0.98, 3.42), Color("c9252b")) # băng đỏ chữ vàng
	for s: float in [-1.0, 1.0]:
		_box3("trim", Vector3(minf(s * 4.1, s * 4.16), slab + 0.1, 0.0), Vector3(maxf(s * 4.1, s * 4.16), slab + 0.98, 3.42), Color("c9252b"))
		_box3("trim", Vector3(-4.2, slab + 0.06, 3.30), Vector3(4.2, slab + 0.10, 3.45), Color("d8dadb"))
	var ink := Color("ffd84a")
	_label("CÁN BỘ CHIẾN SĨ CÔNG AN HUYỆN CÁT HẢI CHẤP HÀNH NGHIÊM ĐIỀU LỆNH", Vector3(0, slab + 0.72, 3.45), Vector3.BACK, 0.25, 7.9, ink, 160.0, 5)
	_label("XÂY DỰNG NẾP SỐNG VĂN HÓA VÌ NHÂN DÂN PHỤC VỤ", Vector3(0, slab + 0.36, 3.45), Vector3.BACK, 0.25, 6.2, ink, 160.0, 5)
	_pennants([-4.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0], slab + 0.98, 3.2, ["5b2d91", "3aa844", "f29bb0", "4a86c5", "vn", "3d3a9c", "f2d21f", "ee5a26", "8fd9a8"], 1.05)
	_turned("trim", Vector3(0, slab - 0.02, 1.7), [[0.24, 0.02], [0.24, -0.05], [0.0, -0.08]], 16, Color("dfe3ea"))
	_light(Vector3(0, slab - 0.4, 1.8), 9.0, Color("ffeccb"))
	# hai cột vuông ốp đá đỏ sẫm
	for s: float in [-1.0, 1.0]:
		_box3("granite", Vector3(s * 2.75 - 0.38, FL, 2.02), Vector3(s * 2.75 + 0.38, slab, 2.78), MAROON_STONE)
		_box3("granite", Vector3(s * 2.75 - 0.43, slab - 0.12, 1.97), Vector3(s * 2.75 + 0.43, slab, 2.83), MAROON_STONE.lightened(0.05))
		_box3("granite", Vector3(s * 2.75 - 0.42, FL, 1.98), Vector3(s * 2.75 + 0.42, FL + 0.12, 2.82), MAROON_STONE.darkened(0.15))
		_hit3(Vector3(s * 2.75 - 0.38, FL, 2.02), Vector3(s * 2.75 + 0.38, slab, 2.78))
		# mảng tường trắng hai bên cửa kính, che khe giữa sảnh và ô cửa sổ
		var a := minf(s * 2.6, s * 5.25)
		var b := maxf(s * 2.6, s * 5.25)
		_box3("wall", Vector3(a, FL - 0.05, -0.62), Vector3(b, FL + 3.95, 0.0), Color("f3f0e2"))
		_hit3(Vector3(a, FL, -0.62), Vector3(b, FL + 3.4, 0.0))
	_box3("wall", Vector3(-2.6, FL + 2.85, -0.62), Vector3(2.6, FL + 4.05, -0.3), Color("f3f0e2"))
	# sàn sảnh đá đỏ, vách kính, hai cánh cửa mở vào
	_box3("granite", Vector3(-3.05, -0.9, 0.0), Vector3(3.05, FL, 2.98), MAROON_STONE.lightened(0.06))
	_hit3(Vector3(-9.0, FL - 0.35, -13.9), Vector3(10.0, FL, 0.0))
	_hit3(Vector3(-3.05, FL - 0.5, 0.0), Vector3(3.05, FL, 2.98))
	var rim := Color("9aa3a6")
	for q: Array in [[-2.6, -1.0], [1.0, 2.6]]:
		_face_q("clear", q[0], q[1], FL + 0.04, FL + 2.85, -0.42, Color.WHITE)
		_box3("steel", Vector3(q[0], FL, -0.45), Vector3(q[1], FL + 0.06, -0.39), rim)
		_hit3(Vector3(q[0], FL, -0.45), Vector3(q[1], FL + 2.85, -0.39))
	_face_q("clear", -1.0, 1.0, FL + 2.3, FL + 2.85, -0.42, Color.WHITE)
	_box3("steel", Vector3(-1.0, FL + 2.27, -0.45), Vector3(1.0, FL + 2.31, -0.39), rim)
	for s: float in [-1.0, 1.0]: # cánh kính mở hẳn vào trong
		var h := Vector3(s * 0.98, FL + 0.03, -0.45)
		var e := h + Vector3(s * 0.12, 0, -0.95)
		_quad("clear", h, e, e + Vector3(0, 2.22, 0), h + Vector3(0, 2.22, 0), Vector3(-s, 0, 0), Color.WHITE)
		_strut(h + Vector3(0, 0.03, 0), e + Vector3(0, 0.03, 0), 0.05, rim)
		_strut(e + Vector3(-s * 0.06, 0.7, 0.12), e + Vector3(-s * 0.06, 1.5, 0.12), 0.035, STEEL)
	# bậc thềm đá đỏ sẫm: 19 lần nâng
	var yb := _h(Vector2(O.x + 8.6, -O.y)) - G0 + 0.02
	_stairs(0.0, 3.05, 3.55, 2.98, FL, 8.15, yb, 19, "granite", MAROON_STONE, Color("8d5a52"))
	_box3("granite", Vector3(-3.6, -0.9, 8.1), Vector3(3.6, yb + 0.02, 8.5), MAROON_STONE.lightened(0.1))
	# tường má giật cấp, mặt trắng, nắp đá đỏ
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var z0 := 2.2 + 1.55 * k
			var z1 := z0 + 1.62
			var x0 := lerpf(3.05, 3.55, (z1 - 2.98) / 5.2) + 0.02
			var y1 := FL + 0.82 - 0.86 * k + (0.0 if k < 3 else 0.05)
			var a := minf(s * x0, s * (x0 + 0.42))
			var b := maxf(s * x0, s * (x0 + 0.42))
			_box3("wall", Vector3(a, -0.9, z0), Vector3(b, y1, z1), Color("f1f1ee"))
			_box3("granite", Vector3(a - 0.06, y1, z0 - 0.04), Vector3(b + 0.06, y1 + 0.07, z1 + 0.06), Color("7d3f38"))
			_hit3(Vector3(a, -0.9, z0), Vector3(b, y1 + 0.07, z1))
		# lan can phẳng cạnh sàn sảnh
		_box3("wall", Vector3(minf(s * 3.07, s * 3.49), -0.9, 0.0), Vector3(maxf(s * 3.07, s * 3.49), FL + 0.82, 2.2), Color("f1f1ee"))
		_box3("granite", Vector3(minf(s * 3.0, s * 3.55), FL + 0.82, 0.0), Vector3(maxf(s * 3.0, s * 3.55), FL + 0.89, 2.24), Color("7d3f38"))
		_hit3(Vector3(minf(s * 3.07, s * 3.49), -0.9, 0.0), Vector3(maxf(s * 3.07, s * 3.49), FL + 0.89, 2.2))
	_booth()


## Chốt gác phía nam bậc thềm: tường trắng kẻ mạch, cửa nhôm đen, mái đua trắng, mái tôn đỏ bốn dốc.
func _booth() -> void:
	const X0 := -8.1
	const X1 := -4.5
	const Z0 := 3.9
	const Z1 := 7.3
	var y := maxf(_h(Vector2(O.x + Z1, -(O.y + X0))), _h(Vector2(O.x + Z0, -(O.y + X0)))) - G0 + 0.16
	_box3("wall", Vector3(X0 - 0.12, y - 0.9, Z0 - 0.12), Vector3(X1 + 0.12, y, Z1 + 0.12), Color("c9c7c0"))
	_hit3(Vector3(X0 - 0.12, y - 0.9, Z0 - 0.12), Vector3(X1 + 0.12, y, Z1 + 0.12))
	var st := {"wall": Color("f2f2ef"), "reveal": Color("f2f2ef"), "cols": 4, "transom": 0.99, "frame": Color("1f2427"), "deep": 0.12, "lit": 1.0}
	var hole := [[-0.85, 0.85, y + 0.95, y + 2.25]]
	for side in 4: # đông (ra phố), bắc (cạnh bậc), tây, nam
		var at: Vector3 = [Vector3((X0 + X1) * 0.5, 0, Z1), Vector3(X1, 0, (Z0 + Z1) * 0.5), Vector3((X0 + X1) * 0.5, 0, Z0), Vector3(X0, 0, (Z0 + Z1) * 0.5)][side]
		var half := (X1 - X0) * 0.5 if side % 2 == 0 else (Z1 - Z0) * 0.5
		_on(at, [0.0, PI * 0.5, PI, -PI * 0.5][side], func() -> void:
			if side == 2: # cửa vào
				_holed("wall", -half, half, y, y + 2.75, 0.0, 1.0, [[-0.45, 0.45, y, y + 2.15]], st.wall)
				_holed("wall", -half, half, y, y + 2.75, -0.14, -1.0, [[-0.45, 0.45, y, y + 2.15]], st.wall, false)
				return
			_holed("wall", -half, half, y, y + 2.75, 0.0, 1.0, hole, st.wall)
			_holed("wall", -half, half, y, y + 2.75, -0.14, -1.0, hole, st.wall, false)
			_solid(Vector3(-0.85, y + 0.95, 0), Vector3(0.85, y + 0.95, 0), Vector3(0.85, y + 2.25, 0), Vector3(-0.85, y + 2.25, 0))
			for k in 5: # khung nhôm đen, kính trong
				var x := -0.85 + 1.7 * k / 4.0
				_box3("trim", Vector3(x - 0.03, y + 0.95, -0.10), Vector3(x + 0.03, y + 2.25, -0.04), Color("1f2427"))
			for yy: float in [0.95, 2.21]:
				_box3("trim", Vector3(-0.85, y + yy, -0.10), Vector3(0.85, y + yy + 0.05, -0.04), Color("1f2427"))
			_face_q("clear", -0.85, 0.85, y + 1.0, y + 2.2, -0.07, Color.WHITE)
			for yy: float in [0.62, 1.55, 2.35]: # mạch ngang chìm
				for q: Array in [[-half, -0.95], [0.95, half]]:
					_face_q("trim", q[0], q[1], y + yy, y + yy + 0.03, 0.004, Color("c4c5c2")))
	_box3("wall", Vector3(X0 - 0.55, y + 2.75, Z0 - 0.55), Vector3(X1 + 0.55, y + 2.95, Z1 + 0.55), Color("f4f4f1"))
	_box3("wall", Vector3(X0 - 0.62, y + 2.95, Z0 - 0.62), Vector3(X1 + 0.62, y + 3.22, Z1 + 0.62), Color("f4f4f1"))
	_hip_roof("sheet", X0 - 0.35, X1 + 0.35, Z0 - 0.35, Z1 + 0.35, y + 3.24, 0.95, Color("a3262a"))
	_top_q("tile", X0, X1, Z0, Z1, y + 0.01, Color("cfc9bc"))
	_top_q("wall", X0, X1, Z0, Z1, y + 2.74, Color("f4f4f1"), -1.0)
	_on(Vector3((X0 + X1) * 0.5, y, (Z0 + Z1) * 0.5 + 0.75), PI, func() -> void: # bàn trực
		_desk(0.0, 0.0, 1.7, 0.55, Color("9b7346"))
		_monitor(0.45, 0.77, 0.0, -1.0))
	_tube_lamp((X0 + X1) * 0.5, y + 2.72, (Z0 + Z1) * 0.5, 1.2, false, 5.0)
	_sign((X0 + X1) * 0.5, y + 2.52, Z1 + 0.0, 1.5, 0.28, "TRỰC BAN", Color("b3161b"), Color("ffe27a"), 70.0)


# ---------- bên trong ----------

func _inside() -> void:
	_at_hq()
	var wall := Color("f4efdf")
	var top := FL + 3.1
	# sàn, trần, tường sảnh
	_top_q("marble", -9.0, 10.0, -6.0, -0.6, FL + 0.012, FLOOR_CREAM)
	_top_q("marble", -4.2, 4.8, -13.8, -6.0, FL + 0.012, FLOOR_CREAM)
	_top_q("wall", -9.0, 10.0, -6.0, -0.4, top, Color("f7f6f0"), -1.0)
	_top_q("wall", -4.2, 4.8, -13.8, -6.0, top + 0.45, Color("f7f6f0"), -1.0)
	_face_q("wall", -4.2, 4.8, top, top + 0.45, -6.0, wall, -1.0)
	_on(Vector3(0, FL, 0), 0.0, _hall.bind(wall))
	_on(Vector3(-6.6, FL, 0), 0.0, _duty_room.bind(wall))
	_on(Vector3(7.4, FL, 0), 0.0, _public_room.bind(wall))
	_garage()


## Sảnh: x -4,2..4,8, z -13,8..-0,6; cuối sảnh là phông đỏ (ảnh trong nhà).
func _hall(wall: Color) -> void:
	var dado := Color("b98a6a")
	# tường nam và bắc: đoạn trước có cửa sang phòng trực ban và phòng tiếp dân
	for s: float in [-1.0, 1.0]:
		var x := -4.2 if s < 0 else 4.8
		_on(Vector3(x, 0, -7.2), PI * 0.5 * -s, func() -> void:
			var dx := 3.4 * s # +x của khung con ra phố khi s > 0, vào trong khi s < 0
			_holed("wall", -6.6, 6.6, 0.0, 3.55, 0.0, 1.0, [[dx - 0.55, dx + 0.55, 0.0, 2.2]], wall)
			_face_q("marble", -6.6, dx - 0.55, 0.0, 0.95, 0.008, dado)
			_face_q("marble", dx + 0.55, 6.6, 0.0, 0.95, 0.008, dado)
			for e: float in [-1.0, 1.0]:
				_box3("wood", Vector3(dx + e * 0.55 - 0.05, 0, -0.16), Vector3(dx + e * 0.55 + 0.05, 2.25, 0.03), Color("6f4a30"))
			_box3("wood", Vector3(dx - 0.6, 2.2, -0.16), Vector3(dx + 0.6, 2.28, 0.03), Color("6f4a30"))
			_sign(dx, 2.52, 0.0, 1.9, 0.3, "PHÒNG TRỰC BAN" if s < 0 else "PHÒNG TIẾP CÔNG DÂN", Color("b3161b"), Color("ffe27a"))
			for q: Array in [[-1.0 * s, "ĐỘI CẢNH SÁT QLHC VỀ TTXH" if s < 0 else "ĐỘI TỔNG HỢP"], [-4.4 * s, "CẦU THANG BỘ" if s < 0 else "PHÒNG HỌP"]]:
				_leaf_door(float(q[0]), 0.0, 1.5, 2.2, Color("7a5233"))
				_sign(float(q[0]), 2.52, 0.0, 2.1, 0.26, str(q[1]), Color("1f4f9a"), Color("f3f4f2"))
			_poster(1.5 * s, 1.72, 0.0, 1.1, 0.8, Color("f6f2e4"), "NỘI QUY TIẾP CÔNG DÂN" if s > 0 else "LỊCH TRỰC", Color("9c1f1f"), 7))
	# cuối sảnh
	_face_q("wall", -4.2, 4.8, 0.0, 3.55, -13.78, wall)
	_solid(Vector3(-4.2, 0, -13.7), Vector3(4.8, 0, -13.7), Vector3(4.8, 3.6, -13.7), Vector3(-4.2, 3.6, -13.7))
	for k in 24: # rèm nhung đỏ xếp nếp
		var x := -2.9 + 6.4 * k / 24.0
		_box3("plain", Vector3(x, 0.05, -13.72), Vector3(x + 0.2, 2.75, -13.6 - 0.05 * (k % 2)), CLOTH_RED.darkened(0.14 * (k % 2)))
	_box3("trim", Vector3(-3.1, 2.75, -13.74), Vector3(3.7, 3.35, -13.62), Color("c01a20"))
	_label("ĐẢNG CỘNG SẢN VIỆT NAM QUANG VINH MUÔN NĂM", Vector3(0.3, 3.05, -13.6), Vector3.BACK, 0.24, 6.3, Color("ffd84a"), 40.0, 5)
	_star(Vector3(0.3, 2.1, -13.52), 0.42, Color("ffd23c"))
	for s: float in [-1.0, 1.0]: # hai câu khẩu hiệu bên phông
		_box3("trim", Vector3(0.3 + s * 3.95 - 0.42, 0.9, -13.76), Vector3(0.3 + s * 3.95 + 0.42, 2.7, -13.7), Color("c01a20"))
		for i in 3:
			_label((["VÌ AN NINH", "TỔ QUỐC", "★"] if s < 0 else ["VÌ HẠNH PHÚC", "NHÂN DÂN", "★"])[i], Vector3(0.3 + s * 3.95, 2.25 - 0.45 * i, -13.68), Vector3.BACK, 0.16, 0.76, Color("ffd84a"), 30.0, 4)
	_box3("trim", Vector3(-0.35, 0, -12.7), Vector3(0.95, 1.1, -12.1), Color("6b3d22")) # bục nói, lẵng hoa
	_box3("trim", Vector3(-0.45, 1.1, -12.78), Vector3(1.05, 1.16, -12.02), Color("7d4a2b"))
	_on(Vector3(0.3, 0.68, -12.1), 0.0, _badge.bind(0.0, 0.0, 0.01, 0.26))
	_hit3(Vector3(-0.45, 0, -12.78), Vector3(1.05, 1.2, -12.02))
	for x: float in [-1.4, 2.0]:
		_potted(Vector3(x, 0, -12.6), 1.0)
	# hàng ghế gấp, lối đi giữa
	for r in 3:
		_seats(-3.3, -10.6 + 1.15 * r, 4, -1.0, ["35507a"])
		_seats(1.9, -10.6 + 1.15 * r, 4, -1.0, ["35507a"])
	# quầy hướng dẫn cạnh cửa, máy lấy số, bình nước, cờ
	_on(Vector3(3.2, 0, -5.0), PI * -0.25, func() -> void:
		_box3("trim", Vector3(-0.9, 0, -0.3), Vector3(0.9, 1.05, 0.3), Color("8a5a36"))
		_box3("marble", Vector3(-0.98, 1.05, -0.38), Vector3(0.98, 1.1, 0.38), Color("e9e6df"))
		_label("HƯỚNG DẪN", Vector3(0, 0.62, 0.31), Vector3.BACK, 0.2, 1.5, Color("ffe27a"), 30.0, 5)
		_hit3(Vector3(-0.98, 0, -0.38), Vector3(0.98, 1.1, 0.38)))
	for q: Array in [[-3.7, -2.0], [4.3, -7.6], [-3.7, -6.4]]:
		_potted(Vector3(q[0], 0, q[1]), 0.9)
	_flag_stand(Vector3(-2.2, 0, -12.6))
	for z: float in [-2.6, -5.0]:
		_tube_lamp(0.3, 3.09, z, 1.2, false, 7.0 if z < -4.0 else 0.0)
	for z: float in [-8.0, -11.0]:
		_tube_lamp(-1.6, 3.54, z, 1.2)
		_tube_lamp(2.2, 3.54, z, 1.2)
	_light(Vector3(0.3, 2.9, -10.0), 9.0)


func _potted(at: Vector3, k: float) -> void:
	_on(at, 0.0, func() -> void:
		_turned("wall", Vector3.ZERO, [[0.17 * k, 0.0], [0.26 * k, 0.40 * k], [0.29 * k, 0.40 * k], [0.29 * k, 0.46 * k], [0.0, 0.44 * k]], 12, Color("d9d6cc"))
		for q in 16:
			var a := TAU * q / 16.0
			var o := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-o.z, 0, o.x) * 0.05 * k
			var h := (0.6 + 0.35 * float((q * 7) % 5) / 4.0) * k
			var b := Vector3(0, 0.44 * k, 0) + o * 0.05
			var m := b + o * 0.22 * k + Vector3.UP * h
			var t := b + o * 0.52 * k + Vector3.UP * (h * 0.85)
			var col := Color("4d7d35").darkened(0.15 * (q % 3))
			_quad("plain", b - side * 0.5, b + side * 0.5, m + side, m - side, (o * 0.4 + Vector3.UP).normalized(), col)
			_tri("plain", m - side, m + side, t, (o + Vector3.UP).normalized(), col.lightened(0.08)))


func _flag_stand(at: Vector3) -> void:
	_on(at, 0.0, func() -> void:
		_box3("wood", Vector3(-0.2, 0, -0.2), Vector3(0.2, 0.08, 0.2), Color("5a3a24"))
		_strut(Vector3(0, 0, 0), Vector3(0, 2.6, 0), 0.04, Color("d9b45a"))
		for k in 4:
			var x := 0.1 * k
			_quad("plain", Vector3(x, 2.5, 0.05 * (k % 2)), Vector3(x + 0.1, 2.48, 0.05 * ((k + 1) % 2)), Vector3(x + 0.08, 1.3, 0.05 * ((k + 1) % 2)), Vector3(x, 1.25, 0.05 * (k % 2)), Vector3.BACK, Color("cf2119").darkened(0.12 * (k % 2)))
		_star(Vector3(0.22, 2.0, 0.07), 0.13, Color("ffd23c")))


## Phòng trực ban: x -2,4..2,4 quanh gốc (nhà: -9..-4,2), z -6..-0,6.
func _duty_room(wall: Color) -> void:
	_room_box(-2.4, 2.4, wall)
	_on(Vector3(-0.3, 0, -3.1), 0.0, func() -> void:
		_desk(0.0, 0.0, 1.8, 0.75)
		_monitor(-0.4, 0.77, -0.05, -1.0)
		_box3("trim", Vector3(0.35, 0.77, -0.15), Vector3(0.6, 0.84, 0.1), Color("b3161b"))) # điện thoại đỏ
	_seats(-0.3, -3.9, 1, 1.0, ["2f3336"])
	_seats(-1.9, -1.25, 3, -1.0, ["35507a"])
	for k in 3: # tủ hồ sơ
		_box3("steel", Vector3(-2.3 + 0.95 * k, 0, -5.95), Vector3(-1.38 + 0.95 * k, 1.95, -5.5), Color("9aa7ae"))
		_box3("trim", Vector3(-1.85 + 0.95 * k, 0.1, -5.5), Vector3(-1.83 + 0.95 * k, 1.9, -5.49), Color("5a666c"))
	_hit3(Vector3(-2.3, 0, -5.95), Vector3(0.55, 1.95, -5.5))
	_on(Vector3(1.4, 1.75, -5.97), 0.0, _poster.bind(0.0, 0.0, 0.0, 1.5, 1.1, Color("e7efe9"), "BẢN ĐỒ ĐẶC KHU CÁT HẢI", Color("1f4f9a"), 0))
	for q: Array in [[1.2, 1.7, 0.22, 0.10], [1.42, 1.86, 0.16, 0.2], [1.66, 1.62, 0.12, 0.09]]: # hình đảo cách điệu
		_box3("plain", Vector3(q[0] - q[2], q[1] - q[3], -5.93), Vector3(q[0] + q[2], q[1] + q[3], -5.925), Color("7fae6e"))
	_tube_lamp(0.0, 3.09, -3.2, 1.2, false, 6.0)


func _public_room(wall: Color) -> void:
	_room_box(-2.6, 2.6, wall)
	_on(Vector3(0.4, 0, -3.0), 0.0, func() -> void:
		_desk(0.0, 0.0, 2.2, 0.9, Color("7d4a2b"))
		_box3("trim", Vector3(-0.35, 0.77, 0.05), Vector3(0.35, 0.95, 0.09), Color("c01a20"))
		_label("TIẾP CÔNG DÂN", Vector3(0, 0.86, 0.10), Vector3.BACK, 0.08, 0.64, Color("ffe27a"), 15.0, 2))
	_seats(-0.2, -3.95, 2, 1.0, ["6d3b22"])
	_seats(-0.4, -1.7, 3, -1.0, ["6d3b22"])
	_poster(-1.3, 1.75, -5.98, 1.2, 0.9, Color("f6f2e4"), "QUY TRÌNH TIẾP NHẬN", Color("9c1f1f"), 8)
	_poster(1.3, 1.75, -5.98, 1.2, 0.9, Color("eef3f7"), "THỦ TỤC HÀNH CHÍNH", Color("1f4f9a"), 8)
	_potted(Vector3(2.15, 0, -5.4), 1.0)
	_tube_lamp(0.0, 3.09, -3.2, 1.2, false, 6.0)


## Ba mặt trong của phòng nhỏ hai bên sảnh; mặt trước có rèm sáo che cửa sổ.
func _room_box(x0: float, x1: float, wall: Color) -> void:
	_face_q("wall", x0, x1, 0.0, 3.1, -5.99, wall)
	_solid(Vector3(x0, 0, -5.98), Vector3(x1, 0, -5.98), Vector3(x1, 3.1, -5.98), Vector3(x0, 3.1, -5.98))
	_solid(Vector3(x0, 0, -0.42), Vector3(x1, 0, -0.42), Vector3(x1, 3.1, -0.42), Vector3(x0, 3.1, -0.42))
	_face_q("wall", x0, x1, 0.0, 3.1, -0.5, wall, -1.0)
	for s: float in [-1.0, 1.0]: # má tường bên, chừa cửa ở phía sảnh
		var x := x0 if s < 0 else x1
		var inner := (s > 0) == (x1 < 2.5) # phía sảnh: +x với phòng trực, -x với phòng tiếp dân
		_on(Vector3(x, 0, -3.3), PI * 0.5 * -s, func() -> void:
			var dx := -0.5 if s > 0 else 0.5
			_holed("wall", -2.8, 2.8, 0.0, 3.1, 0.0, 1.0, [[dx - 0.55, dx + 0.55, 0.0, 2.2]] if inner else [], wall, not inner))
	_box3("trim", Vector3(x0 + 0.5, 0.8, -0.56), Vector3(x1 - 0.5, 2.8, -0.52), Color("8a9091"))
	for k in 24:
		_face_q("plain", x0 + 0.55, x1 - 0.55, 0.85 + 0.08 * k, 0.91 + 0.08 * k, -0.57, Color("e9e6da"), -1.0)


## Gara tầng trệt dưới nửa bắc: vào từ sân trước, ra sân sau.
func _garage() -> void:
	_at_hq()
	var c := Color("d6d4cc")
	_top_q("concrete", 3.2, 16.1, -14.0, -0.3, 0.215, Color("8f8e88"))
	_top_q("wall", 3.2, 16.1, -14.0, -0.3, FL - 0.42, c.darkened(0.1), -1.0)
	for e: Array in [[Vector3(16.2, 0, -8.25), PI * 0.5, 5.75, [[-4.6, -2.4], [-1.2, 1.2], [2.4, 4.6]]], [Vector3(9.7, 0, -14.0), PI, 6.5, []], [Vector3(14.5, 0, -2.5), 0.0, 1.7, []]]:
		_on(e[0], e[1], func() -> void: # dầm trên cửa gara, tường bắc có ô thoáng chấn song
			var w: float = e[2]
			_box3("wall", Vector3(-w, FL - 0.62, -0.3), Vector3(w, FL, 0.0), CREAM_WALL)
			if (e[3] as Array).is_empty():
				return
			var gaps: Array = (e[3] as Array).map(func(g: Array) -> Array: return [g[0], g[1], 1.0, 2.3])
			_holed("wall", -w, w, -0.9, FL - 0.62, 0.0, 1.0, gaps, WHITE_WALL)
			_holed("wall", -w, w, 0.0, FL - 0.42, -0.2, -1.0, gaps, WHITE_WALL, false)
			for g: Array in gaps:
				_box3("wall", Vector3(float(g[0]) - 0.08, 0.92, -0.24), Vector3(float(g[1]) + 0.08, 1.0, 0.08), WHITE_WALL)
				_solid(Vector3(g[0], 1.0, 0), Vector3(g[1], 1.0, 0), Vector3(g[1], 2.3, 0), Vector3(g[0], 2.3, 0))
				for k in 12:
					var x := lerpf(g[0], g[1], (k + 0.5) / 12.0)
					_box3("steel", Vector3(x - 0.012, 1.0, -0.11), Vector3(x + 0.012, 2.3, -0.086), Color("3b4246")))
	_on(Vector3(3.2, 0, -7.1), PI * 0.5, _face_q.bind("wall", -6.9, 6.9, 0.0, FL - 0.4, 0.0, c))
	_on(Vector3(8.0, 0, -0.32), PI, _face_q.bind("wall", -4.9, 4.9, 0.0, FL - 0.4, 0.0, c))
	for q: Array in [[7.4, -4.6], [7.4, -9.8], [12.5, -4.6], [12.5, -9.8]]:
		_box3("wall", Vector3(q[0] - 0.22, 0.2, q[1] - 0.22), Vector3(q[0] + 0.22, FL - 0.4, q[1] + 0.22), c)
		_box3("trim", Vector3(q[0] - 0.225, 0.6, q[1] - 0.225), Vector3(q[0] + 0.225, 0.95, q[1] + 0.225), Color("e2b52c"))
		_box3("trim", Vector3(q[0] - 0.226, 0.95, q[1] - 0.226), Vector3(q[0] + 0.226, 1.3, q[1] + 0.226), Color("26282a"))
		_hit3(Vector3(q[0] - 0.22, 0, q[1] - 0.22), Vector3(q[0] + 0.22, FL, q[1] + 0.22))
	for q: Array in [[5.4, -3.0], [10.0, -7.2], [14.4, -7.2], [10.0, -12.0]]:
		_tube_lamp(q[0], FL - 0.42, q[1], 1.2)
	_light(Vector3(10.0, 2.2, -7.2), 11.0, Color("f3f0e2"))
	for x: float in [6.9, 10.0, 13.1]: # vạch ô đỗ
		_top_q("paint", x - 0.05, x + 0.05, -13.6, -9.0, 0.225, Color("e8e6df"))


# ---------- nhà phụ năm tầng phía sau ----------

func _annex() -> void:
	_front(Vector2(27.3, 392.4), Vector2(0, -1), 32.6)
	var wall := Color("e3e2dc")
	var st := {"wall": wall, "sill": 0.9, "h": 1.75, "cols": 2, "ledge": Color("f0efe9"), "lit": 0.35, "deep": 0.12, "frame": Color("3b4a4a"), "grille": true}
	const H := 3.3
	_elev(-8.0, 8.0, 0.0, 5, H, [[-5.8, 1.5], [-3.0, 1.5], [0.0, 1.6], [3.0, 1.5], [5.8, 1.5]], st.merged({"skip": {"0:2": true}}))
	_on(Vector3(-8.0, 0, -5.8), -PI * 0.5, _elev.bind(-5.8, 5.8, 0.0, 5, H, [[-3.0, 1.3], [2.6, 0.9]], st))
	_on(Vector3(8.0, 0, -5.8), PI * 0.5, _elev.bind(-5.8, 5.8, 0.0, 5, H, [[-3.0, 1.3], [2.6, 1.3]], st))
	_on(Vector3(0, 0, -11.6), PI, _elev.bind(-8.0, 8.0, 0.0, 5, H, [[-5.8, 1.3], [-2.0, 0.8], [2.0, 0.8], [5.8, 1.3]], st))
	for f in range(1, 5):
		for e: Array in [[-8.06, 8.06, -0.02, 0.05], [-8.06, 8.06, -11.65, -11.58]]:
			_box3("trim", Vector3(e[0], H * f - 0.16, e[2]), Vector3(e[1], H * f, e[3]), Color("cfcec8"))
	_box3("wall", Vector3(-8.7, H * 5, -12.3), Vector3(8.7, H * 5 + 0.2, 0.7), Color("eceae4"))
	_box3("wall", Vector3(-8.8, H * 5 + 0.2, -12.4), Vector3(8.8, H * 5 + 0.62, 0.8), Color("f1f0ec"))
	_hip_roof("sheet", -8.5, 8.5, -12.1, 0.5, H * 5 + 0.64, 1.7, Color("e9ebea"))
	for x: float in [-2.6, 2.8]: # hai ô thông gió trên mái (ảnh vệ tinh)
		_box3("steel", Vector3(x - 0.8, H * 5 + 1.6, -4.6), Vector3(x + 0.8, H * 5 + 2.1, -3.8), Color("8f9597"))
	# mái hiên tôn trắng trước nhà, cửa kính, bậc
	_quad("sheet", Vector3(-8.0, 3.35, 0.02), Vector3(8.0, 3.35, 0.02), Vector3(8.0, 2.95, 3.4), Vector3(-8.0, 2.95, 3.4), Vector3(0, 1, 0.12).normalized(), Color("e9ebea"))
	for k in 5:
		var x := -7.8 + 3.9 * k
		_strut(Vector3(x, 0, 3.2), Vector3(x, 2.95, 3.2), 0.09, STEEL)
		_strut(Vector3(x, 2.92, 3.3), Vector3(x, 3.3, 0.05), 0.07, STEEL)
		_wall_hit_at(x, 3.2)
	_box3("concrete", Vector3(-8.2, -0.4, 0.0), Vector3(8.2, 0.14, 1.3), Color("a9a69d"))
	_hit3(Vector3(-8.2, -0.4, 0.0), Vector3(8.2, 0.14, 1.3))
	_on(Vector3(0, 0.14, 0), 0.0, _leaf_door.bind(0.0, 0.0, 1.8, 2.4, Color("4a5a5c"), "NHÀ LÀM VIỆC SỐ 2"))
	for q: Array in [[-7.0, 2, 0.0], [4.4, 3, 0.0], [1.4, 1, 0.0], [-1.4, 4, 0.0]]:
		_unit(Vector3(q[0], H * int(q[1]) + 0.05, 0.0), 0.0)
	_hit3(Vector3(-8.0, -0.6, -11.6), Vector3(8.0, H * 5 + 1.0, 0.0))


func _wall_hit_at(x: float, z: float) -> void:
	_solid(Vector3(x - 0.06, 0, z), Vector3(x + 0.06, 0, z), Vector3(x + 0.06, 2.4, z), Vector3(x - 0.06, 2.4, z))


# ---------- sân trước, cổng, vỉa hè ----------

func _yard_front() -> void:
	# sân lát gạch vuông hồng hai bên bậc thềm, dải đá đỏ mép ngoài
	_drape("tile", [[58.1, 367.2], [66.0, 367.7], [66.6, 379.0], [58.1, 379.0]], 0.03, YARD_PINK, 0.10)
	_drape("tile", [[58.1, 385.4], [66.7, 385.4], [67.1, 398.7], [55.6, 398.7], [55.6, 395.0], [58.1, 395.0]], 0.03, YARD_PINK, 0.10)
	# vỉa hè lát gạch đỏ nhạt từ mép đường vào chân rào
	_drape("tile", [[66.0, 366.8], [67.9, 366.9], [69.9, 399.9], [67.1, 399.9], [66.6, 379.0]], 0.025, Color("a98a84"), 0.14)
	_strip("granite", [[66.05, 367.6], [66.62, 378.6]], 0.3, 0.045, Color("7d4a44"))
	# rào đông: đoạn nam có rào thấp, đoạn bắc là cổng xếp inox cho xe
	_yard_fence([[65.75, 367.5], [65.95, 371.6]], 0.55, 1.75, Color("efeee9"), Color("f7f6f2"), Color("2b2e30"))
	for z: float in [386.6, 397.6]: # trụ cổng ốp đá xanh
		var p := Vector2(66.75, -z)
		var y := _h(p)
		_block("stonework", p, Vector2.UP, 0.7, 0.7, y - 0.5, y + 2.3, Color("59655f"), true)
		_block("wall", p, Vector2.UP, 0.86, 0.86, y + 2.3, y + 2.45, Color("f4f4f0"))
		_block("bulb", p, Vector2.UP, 0.26, 0.26, y + 2.45, y + 2.72, Color("ffeec4"))
	_fold_gate(Vector2(66.75, -397.2), Vector2(0, 1), 3.4)
	# tường bắc: kem, đá xanh chân, chông sắt (ảnh mặt tiền, bên phải)
	_yard_fence([[56.0, 398.95], [66.6, 399.1]], 1.35, 1.95, Color("efe6bf"), Color("f7f6f2"), Color("2b2e30"))
	_yard_wall_stone([[56.2, 398.78], [66.4, 398.92]], 1.1)
	# biển tên cơ quan gắn trụ, đèn sân, bồn cây
	_front(Vector2(66.75, 386.6), Vector2(1, 0), _h(Vector2(66.75, -386.6)))
	_box3("granite", Vector3(-0.32, 0.95, 0.35), Vector3(0.32, 1.95, 0.40), Color("7a1f1f"))
	for q: Array in [["CÔNG AN", 1.78, 0.10], ["THÀNH PHỐ HẢI PHÒNG", 1.64, 0.06], ["CÔNG AN", 1.45, 0.12], ["ĐẶC KHU CÁT HẢI", 1.27, 0.12], ["Số 16 đường 1/4", 1.07, 0.06]]:
		_label(q[0], Vector3(0, q[1], 0.415), Vector3.BACK, q[2], 0.58, Color("ffd84a"), 40.0, 3)
	_xf = Transform3D.IDENTITY
	_flag(Vector2(64.6, -387.6), _h(Vector2(64.6, -387.6)), 9.0, Vector2(0.2, 1.0).normalized(), 2.0, Color("d0241c"), true)
	_block("granite", Vector2(64.6, -387.6), Vector2.RIGHT, 1.1, 1.1, _h(Vector2(64.6, -387.6)) - 0.3, _h(Vector2(64.6, -387.6)) + 0.35, MAROON_STONE, true)
	for q: Array in [[59.0, 386.4], [59.0, 389.6], [59.0, 393.4], [59.0, 377.6], [59.0, 370.4], [62.6, 368.6]]:
		_xf = Transform3D(Basis.IDENTITY, _v(Vector2(q[0], -float(q[1])), _h(Vector2(q[0], -float(q[1])))))
		_potted(Vector3.ZERO, 1.5)
	_xf = Transform3D.IDENTITY
	for q: Array in [[65.0, 369.0], [65.6, 396.4]]:
		_lamp_post(Vector2(q[0], -float(q[1])), 4.2)
	# vạch người đi bộ trước cổng, giữa hai làn
	for k in 11:
		var x := 69.9 + 0.62 * k
		_drape("paint", [[x, 380.6], [x + 0.34, 380.6], [x + 0.34, 383.8], [x, 383.8]], 0.062, Color("eceae2"))


func _yard_wall_stone(line: Array, h: float) -> void:
	var a := _g(line[0])
	var b := _g(line[1])
	var y := _h((a + b) * 0.5)
	_block("stonework", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b), 0.14, y - 0.5, y + h, Color("4d5b54"))


## Cổng xếp inox tự động đã kéo gọn: chùm khung chữ X.
func _fold_gate(p: Vector2, d: Vector2, open: float) -> void:
	var y := _h(p) + 0.03
	var n := 13
	for k in n + 1:
		var a := p + d * open * k / n
		for s: float in [-0.24, 0.24]:
			_strut(_v(a + d.orthogonal() * s, y + 0.06), _v(a + d.orthogonal() * s, y + 1.45), 0.035, Color("ccd1d3"))
		_strut(_v(a - d.orthogonal() * 0.24, y + 1.45), _v(a + d.orthogonal() * 0.24, y + 1.45), 0.05, Color("dde1e2"))
		if k < n:
			var b := p + d * open * (k + 1) / n
			for s: float in [-0.24, 0.24]:
				for q in 2:
					_strut(_v(a + d.orthogonal() * s, y + 0.15 + 0.62 * q), _v(b + d.orthogonal() * s, y + 0.77 + 0.62 * q), 0.02, Color("b4babd"))
					_strut(_v(b + d.orthogonal() * s, y + 0.15 + 0.62 * q), _v(a + d.orthogonal() * s, y + 0.77 + 0.62 * q), 0.02, Color("b4babd"))
	_block("steel", p + d * (open + 0.15), d, 0.35, 0.5, y, y + 1.3, Color("b3161b"))
	_block("bulb", p + d * (open + 0.15), d, 0.14, 0.14, y + 1.3, y + 1.44, Color("ff5a3c"))
	_wall_hit(_v(p, y), _v(p + d * (open + 0.3), y), 1.5)


func _lamp_post(p: Vector2, h: float) -> void:
	var y := _h(p)
	_tube(_v(p, y - 0.1), _v(p, y + h), 0.055, 0.04, Color("2f3436"), "trim", 8)
	_block("concrete", p, Vector2.RIGHT, 0.36, 0.36, y - 0.1, y + 0.2, Color("a9a69d"))
	_turned("bulb", _v(p, y + h), [[0.0, 0.0], [0.17, 0.08], [0.2, 0.24], [0.13, 0.4], [0.0, 0.44]], 10, Color("fff1d2"))
	_wall_hit(_v(p - Vector2(0.06, 0), y), _v(p + Vector2(0.06, 0), y), h)
	_light(_v(p, y + h - 0.1), 11.0)


# ---------- sân sau ----------

func _yard_back() -> void:
	# sân gạch đỏ (ảnh vệ tinh), đường bê tông vòng từ cổng bắc
	_drape("tile", [[29.6, 365.6], [38.0, 365.0], [38.4, 391.0], [29.6, 391.0]], 0.03, Color("b87c60"), 0.12)
	_drape("concrete", [[38.0, 365.0], [43.9, 365.4], [43.9, 398.7], [55.5, 398.7], [55.5, 399.2], [70.0, 400.7], [70.2, 406.6], [64.0, 407.9], [36.0, 410.6], [35.4, 404.2], [35.4, 392.6], [38.4, 391.0]], 0.028, Color("a3a198"), 0.06)
	_drape("concrete", [[17.0, 366.8], [29.6, 365.6], [29.6, 391.0], [19.2, 391.2], [19.2, 404.2], [35.4, 404.2], [36.0, 410.6], [17.0, 410.1]], 0.028, Color("9c998f"), 0.08)
	# tường chắn đá phía tây dưới chân núi, tường nam
	var west := _retain([[16.6, 410.4], [16.6, 366.3]], 32.6, "stonework", Color("8d8a82"), Color("b9b6ac"), Color("8f8d84"), [], 0.25, 3.0)
	_top_rail(west, 0.9, Color("5f676a"))
	_retain([[16.6, 366.3], [38.0, 364.6], [53.0, 366.0], [65.6, 367.5]], 32.6, "wall", Color("dcd9cf"), Color("f2f1ec"), Color("9f9c92"), [], 1.7, 3.0)
	_yard_fence([[16.6, 410.4], [36.0, 410.9], [55.0, 409.0], [63.8, 408.2]], 2.0, 2.0, Color("dcd9cf"), Color("f2f1ec"), Color("2b2e30"))
	_gate_house()
	_bike_shed()
	_transformer()
	# rãnh thoát nước, nắp ga
	_strip("concrete", [[17.3, 408.0], [17.3, 367.4]], 0.35, 0.034, Color("5d5b55"))
	for q: Array in [[41.0, 372.0], [41.0, 388.0], [47.0, 404.6], [33.5, 380.0]]:
		_drape("steel", [[q[0] - 0.4, q[1] - 0.4], [q[0] + 0.4, q[1] - 0.4], [q[0] + 0.4, q[1] + 0.4], [q[0] - 0.4, q[1] + 0.4]], 0.04, Color("55585a"))
	for q: Array in [[37.0, 392.2], [30.4, 367.6], [46.0, 408.4]]:
		_lamp_post(Vector2(q[0], -float(q[1])), 5.0)
	# sân bóng chuyền nhỏ kẻ vạch trên sân gạch (TRANG TRÍ)
	for e: Array in [[[30.6, 369.4], [30.6, 385.4]], [[37.0, 369.4], [37.0, 385.4]], [[30.6, 369.4], [37.0, 369.4]], [[30.6, 385.4], [37.0, 385.4]], [[30.6, 377.4], [37.0, 377.4]]]:
		_strip("paint", e, 0.07, 0.04, Color("e8e4d6"))
	_xf = Transform3D.IDENTITY
	var y := 32.6
	for x: float in [30.1, 37.5]:
		_strut(_v(Vector2(x, -377.4), y), _v(Vector2(x, -377.4), y + 2.5), 0.08, Color("3f6fa0"))
		_wall_hit(_v(Vector2(x - 0.05, -377.4), y), _v(Vector2(x + 0.05, -377.4), y), 2.4)
	for k in 9:
		_strut(_v(Vector2(30.1, -377.4), y + 1.45 + 0.11 * k), _v(Vector2(37.5, -377.4), y + 1.45 + 0.11 * k), 0.012 if k % 8 else 0.035, Color("e9e8e2") if k % 8 == 0 else Color("33383a"))
	for k in 36:
		_strut(_v(Vector2(30.2 + 0.2 * k, -377.4), y + 1.45), _v(Vector2(30.2 + 0.2 * k, -377.4), y + 2.33), 0.01, Color("33383a"))


## Cổng bắc: mái bê tông phẳng trên lối xe vào sân sau (hai mảng mái xám trên ảnh vệ tinh, công dụng ESTIMATED).
func _gate_house() -> void:
	_front(Vector2(63.6, 403.8), Vector2(1, 0), 32.3)
	for q: Array in [[-3.0, 3.6, -9.6, 0.0, 3.9], [1.2, 5.0, -9.6, -5.0, 3.5]]:
		_box3("wall", Vector3(q[0], q[4], q[2]), Vector3(q[1], float(q[4]) + 0.28, q[3]), Color("d8d3c4"))
		_top_q("concrete", float(q[0]) + 0.05, float(q[1]) - 0.05, float(q[2]) + 0.05, float(q[3]) - 0.05, float(q[4]) + 0.29, Color("b3ab98"))
	for z: float in [-0.4, -4.8, -9.2]:
		for x: float in [-2.75, 3.35]:
			_box3("wall", Vector3(x - 0.18, -0.5, z - 0.18), Vector3(x + 0.18, 3.9, z + 0.18), Color("efe6bf"))
			_hit3(Vector3(x - 0.18, -0.5, z - 0.18), Vector3(x + 0.18, 3.9, z + 0.18))
	_box3("trim", Vector3(-3.0, 3.95, 0.0), Vector3(3.6, 4.15, 0.03), Color("c9252b"))
	# barie đỏ trắng đang nâng
	_box3("trim", Vector3(3.0, 0.0, 0.5), Vector3(3.3, 1.05, 0.8), Color("e8c22e"))
	for k in 8:
		var a := Vector3(3.15 - 0.10 * k, 0.95 + 0.62 * k, 0.65)
		_strut(a, a + Vector3(-0.10, 0.62, 0), 0.07, Color("d8322c") if k % 2 else Color("f2f1ee"))
	_hit3(Vector3(3.0, 0.0, 0.5), Vector3(3.3, 1.05, 0.8))
	_light(Vector3(0.0, 3.4, -4.5), 9.0)
	_tube_lamp(0.0, 3.9, -4.5, 1.2)
	_xf = Transform3D.IDENTITY


## Nhà để xe mái tôn xanh dưới chân núi.
func _bike_shed() -> void:
	_front(Vector2(24.6, 384.0), Vector2(1, 0), 32.6)
	const H := 2.7
	for k in 6:
		var x := -6.8 + 2.72 * k
		for z: float in [-0.2, -3.8, -7.4]:
			_strut(Vector3(x, 0, z), Vector3(x, H + (z + 8.0) * -0.0 + (-z) * 0.09, z), 0.08, Color("6e787c"))
			if z > -1.0:
				_solid(Vector3(x - 0.05, 0, z), Vector3(x + 0.05, 0, z), Vector3(x + 0.05, 2.4, z), Vector3(x - 0.05, 2.4, z))
		_strut(Vector3(x, H, 0.2), Vector3(x, H + 0.72, -7.8), 0.08, Color("6e787c"))
	for z: float in [-0.1, -2.6, -5.2, -7.6]:
		_strut(Vector3(-7.0, H - z * 0.09 + 0.05, z), Vector3(7.0, H - z * 0.09 + 0.05, z), 0.06, Color("6e787c"))
	_quad("sheet", Vector3(-7.2, H + 0.08, 0.4), Vector3(7.2, H + 0.08, 0.4), Vector3(7.2, H + 0.72, -6.2), Vector3(-7.2, H + 0.72, -6.2), Vector3(0, 1, 0.1).normalized(), Color("3f5fae"))
	_quad("sheet", Vector3(-7.2, H + 0.72, -6.2), Vector3(7.2, H + 0.72, -6.2), Vector3(7.2, H + 0.88, -7.9), Vector3(-7.2, H + 0.88, -7.9), Vector3(0, 1, 0.1).normalized(), Color("b9798f"))
	_top_q("concrete", -7.0, 7.0, -7.8, 0.1, 0.035, Color("aaa79c"))
	_xf = Transform3D.IDENTITY


## Trạm biến áp treo trên bốn cột bê tông (ảnh sân sau 2022).
func _transformer() -> void:
	_front(Vector2(26.6, 371.6), Vector2(1, 0), 32.6)
	for x: float in [-1.5, 1.5]:
		for z: float in [-1.0, 1.0]:
			_tube(Vector3(x, -0.3, z), Vector3(x, 7.6, z), 0.15, 0.11, Color("a8a59b"), "wall", 8)
			_hit3(Vector3(x - 0.14, 0, z - 0.14), Vector3(x + 0.14, 4.0, z + 0.14))
	_box3("steel", Vector3(-1.9, 2.9, -1.2), Vector3(1.9, 3.02, 1.2), Color("8b9296"))
	_box3("trim", Vector3(-0.75, 3.05, -0.5), Vector3(0.75, 4.35, 0.5), Color("8f9a9c"))
	for k in 9:
		_box3("trim", Vector3(-0.8 + 0.18 * k, 3.15, 0.5), Vector3(-0.74 + 0.18 * k, 4.2, 0.72), Color("7c888b"))
	for k in 3:
		_tube(Vector3(-0.45 + 0.45 * k, 4.35, 0), Vector3(-0.45 + 0.45 * k, 4.85, 0), 0.07, 0.04, Color("7a3f2c"), "trim", 8)
		_strut(Vector3(-0.45 + 0.45 * k, 4.85, 0), Vector3(-0.9 + 0.9 * k, 7.1, 0.9), 0.025, Color("26282a"))
	for yy: float in [5.6, 7.1]:
		for z: float in [-1.0, 1.0]:
			_strut(Vector3(-1.9, yy, z), Vector3(1.9, yy, z), 0.09, Color("7e858a"))
	for s: float in [-1.0, 1.0]: # lan can sàn, tủ điện
		_strut(Vector3(-1.9, 3.95, s * 1.18), Vector3(1.9, 3.95, s * 1.18), 0.04, Color("d8b32a"))
		_strut(Vector3(s * 1.9, 3.95, -1.18), Vector3(s * 1.9, 3.95, 1.18), 0.04, Color("d8b32a"))
	_box3("trim", Vector3(-0.5, 0.35, 1.02), Vector3(0.5, 1.75, 1.42), Color("cfd3d1"))
	_hit3(Vector3(-0.5, 0.0, 1.02), Vector3(0.5, 1.75, 1.42))
	_sign(0.0, 1.45, 1.42, 0.7, 0.2, "NGUY HIỂM", Color("e8c22e"), Color("26282a"), 20.0)
	_xf = Transform3D.IDENTITY


# ---------- xe, cây, người ----------

func _car_at(x: float, z: float, y: float, d: Vector2) -> Transform3D: # d: hướng đầu xe (game)
	var f := Vector3(d.x, 0, -d.y).normalized()
	return Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), Vector3(x, y, -z))


func _vehicles() -> void:
	var white := Color("eef0ef")
	var cars := []
	var duty := []
	var gy := func(x: float, z: float) -> float: return _h(Vector2(x, -z)) + 0.04
	# sân trước: một xe tuần tra; gara: hai xe; sân sau: hàng xe đỗ theo ảnh vệ tinh (x ≈ 38)
	for q: Array in [[62.4, 391.2, -1.0, 0.12, 1], [48.4, 390.6, 1.0, 0.0, 1], [48.4, 387.5, 1.0, 0.0, 3], [41.6, 381.8, -1.0, 0.0, 4], [41.6, 384.9, -1.0, 0.0, 1]]:
		var y: float = gy.call(q[0], q[1]) if q[0] > 60.0 or q[0] < 45.0 else G0 + 0.22
		var t := _car_at(q[0], q[1], y, Vector2(q[2], q[3]))
		cars.append([t, white, q[4]])
		duty.append([t, q[4]])
	for q: Array in [[41.6, 369.8, "d7d9d8", 0], [41.6, 372.8, "3c4247", 1], [41.6, 375.8, "f0f0ec", 0], [41.6, 378.8, "8c2f2c", 2]]:
		cars.append([_car_at(q[0], q[1], gy.call(q[0], q[1]), Vector2(-1, 0)), Color(q[2]), q[3]])
	_cars_fine(cars.slice(0, duty.size()), car_mat, true) # xe tuần tra trong sân, gara
	_cars_fine(cars.slice(duty.size()), car_mat)
	_mass("HqLivery", func() -> void:
		for q: Array in duty:
			_livery(q[0], q[1], "police"), 160.0, 120.0)
	var bikes: Array = []
	for r in 2:
		for k in 15:
			bikes.append(Transform3D(Basis(Vector3.UP, PI * (0.5 if r else -0.5) + _rng.randf_range(-0.08, 0.08)), Vector3(18.6 + 3.6 * r, 32.64, -(377.8 + 0.86 * k))))
	for k in 6:
		bikes.append(Transform3D(Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.1, 0.1)), Vector3(60.4, gy.call(60.4, 371.4 + 0.8 * k), -(370.2 + 0.8 * k))))
	_bikes_fine(bikes, car_mat, "HqBikes")


func _plants_here() -> void:
	_royal([[67.35, 370.4, 1.0], [67.75, 377.2, 1.08], [68.0, 387.8, 1.05], [68.35, 394.2, 0.98], [68.6, 400.0 - 1.4, 1.02]])
	_grow([[58.6, 402.0 + 8.6, 2, 5.0, 8.6, 0.7], [13.6, 372.0, 0, 5.2, 9.4, 1.4], [12.4, 383.0, 1, 5.6, 10.0, 0.2], [13.0, 394.0, 0, 5.0, 9.0, 2.2], [26.2, 407.6, 0, 3.2, 6.2, 1.0]])
	for q: Array in [[20.0, 368.2], [21.6, 367.7], [23.2, 367.5], [18.4, 400.0], [18.4, 396.0], [18.5, 404.0], [36.8, 407.8], [39.4, 408.2], [42.0, 407.8]]:
		var p := Vector2(q[0], -float(q[1]))
		_bush(_v(p, _h(p)), _rng.randf_range(0.8, 1.2))
	for k in 40: # bụi trên bờ đất phía trên tường chắn
		var p := Vector2(_rng.randf_range(5.0, 14.8), -_rng.randf_range(365.0, 397.0))
		_bush(_v(p, terrain.height_at(p.x, p.y) - 0.05), _rng.randf_range(0.7, 1.5))
	_finish_bushes("HqBush")


func _folk() -> void:
	var stand := func(kind: String, at: Vector3, yaw: float, shirt := Color.WHITE, talk := false) -> void:
		Crowd.add(kind, PackedVector3Array([at]), yaw, talk, shirt)
	var f := G0 + FL + 0.012
	stand.call("ca_nam", _w(-6.3, FL + 0.6 - 2.72, 6.2) * Vector3(1, 0, 1) + Vector3(0, _h(Vector2(64.2, -375.9)) + 0.17, 0), -PI * 0.5) # trong chốt gác
	stand.call("ca_nam", Vector3(66.4, _h(Vector2(66.4, -384.9)) + 0.03, -386.0), -PI * 0.5)
	stand.call("ca_nam", Vector3(O.x - 4.5, f, -(O.y - 7.0)), -PI * 0.5)
	stand.call("ca_nu", Vector3(O.x - 5.6, f, -(O.y + 3.6)), -PI * 0.75, Color.WHITE, true)
	stand.call("nam_tre", Vector3(O.x - 4.4, f, -(O.y + 2.3)), PI * 0.25, Color("35689f"), true)
	stand.call("ca_nam", Vector3(O.x - 4.0, f, -(O.y + 7.8)), -PI * 0.5)
	Crowd.add("ca_nam", PackedVector3Array([Vector3(40.4, 32.63, -390.0), Vector3(40.4, 32.63, -402.0)]), 0.0)
	Crowd.add("ca_nam", PackedVector3Array([Vector3(34.0, 32.63, -390.0), Vector3(34.0, 32.63, -368.0)]), 0.0)
	stand.call("ca_nam", Vector3(60.6, _h(Vector2(60.6, -389.0)) + 0.03, -396.7), PI, Color.WHITE, true)
	stand.call("csgt", Vector3(60.6, _h(Vector2(60.6, -389.0)) + 0.03, -395.6), 0.0)
	stand.call("csgt", Vector3(70.3, _h(Vector2(70.3, -396.6)) + 0.03, -396.6), -PI * 0.5) # đứng vỉa hè trông ra đường 1/4
	Crowd.add("nu_tre", PackedVector3Array([Vector3(68.7, _h(Vector2(68.7, -368.0)) + 0.03, -368.0), Vector3(70.2, _h(Vector2(70.2, -398.0)) + 0.03, -398.0)]), 0.0, false, Color("d59ab0"))


## Các lối đi thử (tests/check_catco.gd -- --part=civic).
func _routes() -> void:
	var yb := _h(Vector2(O.x + 9.4, -O.y))
	var up := [Vector3(69.0, _h(Vector2(69.0, -O.y)), -O.y), Vector3(67.4, yb, -O.y), _w(0, FL, 2.4), _w(0, FL, -0.4), _w(0.2, FL, -4.0)]
	var back := up.duplicate()
	back.reverse()
	walk_paths.append(["phố -> bậc thềm -> sảnh công an", PackedVector3Array(up)])
	walk_paths.append(["sảnh công an -> bậc thềm -> phố", PackedVector3Array(back)])
	walk_paths.append(["sảnh -> phông đỏ cuối sảnh", PackedVector3Array([_w(0, FL, -1.4), _w(0.45, FL, -6.0), _w(0.45, FL, -11.4)])])
	walk_paths.append(["sảnh -> phòng trực ban", PackedVector3Array([_w(0, FL, -2.0), _w(-3.4, FL, -3.8), _w(-5.4, FL, -3.8)])])
	walk_paths.append(["sảnh -> phòng tiếp công dân", PackedVector3Array([_w(0, FL, -2.0), _w(3.0, FL, -3.8), _w(6.0, FL, -3.8)])])
	var gy := func(x: float, z: float) -> Vector3: return Vector3(x, _h(Vector2(x, -z)), -z)
	walk_paths.append(["phố -> sân bắc -> gara -> sân sau", PackedVector3Array([gy.call(69.5, 392.2), gy.call(66.0, 392.2), gy.call(58.8, 396.4), _w(14.5, 0.2, -3.2), _w(14.5, 0.2, -13.0), gy.call(41.5, 396.6)])])
	walk_paths.append(["phố -> cổng bắc -> sân sau -> trạm điện", PackedVector3Array([gy.call(72.0, 403.4), gy.call(66.0, 403.6), gy.call(52.0, 403.8), gy.call(39.6, 402.0), gy.call(37.5, 388.0), gy.call(33.0, 366.8 + 1.4), gy.call(29.0, 369.6)])])
	walk_paths.append(["sân sau -> nhà xe", PackedVector3Array([gy.call(33.0, 388.6), gy.call(26.0, 388.8), gy.call(20.3, 390.6)])])
	walk_paths.append(["vỉa hè trước trụ sở", PackedVector3Array([gy.call(69.0, 366.5), gy.call(69.4, 375.0), gy.call(69.9, 386.0), gy.call(70.7, 398.0)])])
	var lane := PackedVector3Array() # cao độ lấy theo mặt lối đi: nền ngay sau tường chắn nằm thấp dưới dải lát
	for r: Dictionary in terrain.civic.roads:
		if r.id == "civic/loi-bo":
			for k in range(0, 21, 4):
				lane.append(Vector3(r.profile[k][0], float(r.profile[k][2]) + 0.03, -float(r.profile[k][1])))
	walk_paths.append(["ngõ nam cạnh tường trụ sở", lane])
