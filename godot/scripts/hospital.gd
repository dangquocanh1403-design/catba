class_name CatBaHospital
extends CivicKit
## Bệnh viện Đa khoa Cát Bà, số 123 phố Hà Sen (tools/civic.py -> data/civic.json).
## Đường bao từng nhà: OpenStreetMap (way 1416093115–1416093121), đối chiếu Esri World Imagery z18. Hình dáng, màu, chữ trên biển: ảnh khách chụp cổng, đường nội bộ,
## cửa chính, sảnh và ảnh nhìn từ trên xuống (Google Maps, tới 12/2026), chỉ để xem. ESTIMATED: cao độ nền, chiều cao tầng, mặt sau các nhà, tường chắn, bậc sân, dãy phía tây và
## phía nam (ảnh chỉ thấy từ xa). TRANG TRÍ: đồ trong phòng, xe, người, chậu cây, ghế đá, chữ nhỏ trên bảng tin. Không dựng tượng, không ghi tên bác sĩ hay số điện thoại riêng.

const Y0 := 10.9 # sân trước
const YM := 12.2
const YU := 14.0
const F := 0.75 # sàn tầng 1 nhà chính so với sân
const ST := 3.6
const EAVE := F + ST * 3.0
const OLD_CREAM := Color("e6d9ab")
const BLUE_PANE := Color("1f6fc4")
const AQUA := Color("3fa9c9")
const TEAL_SHEET := Color("49645f")
const RED_SHEET := Color("93564c")
const PINK_BRICK := Color("a4605a")
const WARD_WHITE := Color("eceade")

var hos := {}


func raise_hospital(leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	if terrain.civic.is_empty():
		return
	setup(leaves, noise_tex, cars, 1961)
	_mats.marble.set_shader_parameter("turn", 0.082)
	hos = civic.hospital
	_mass("BvMain", _main_block, 2200.0, 380.0)
	_mass("BvEntry", _entry, 900.0, 260.0)
	_mass("BvInside", _inside, 75.0, 60.0)
	_mass("BvNorth", _north_blocks, 2000.0, 320.0)
	_mass("BvEast", _east_blocks, 2000.0, 320.0)
	_mass("BvSouth", _south_blocks, 2000.0, 320.0)
	_mass("BvGate", _gate_front, 800.0, 240.0)
	_mass("BvYard", _yards, 700.0, 240.0)
	_vehicles()
	_plants_here()
	_folk()
	_routes()


## Khung nhà theo mép trước p0 -> p1 (trái sang phải khi đứng trước nhìn vào). Trả về bề rộng.
func _edge(p0: Array, p1: Array, y: float) -> float:
	var a := Vector2(p0[0], p0[1])
	var b := Vector2(p1[0], p1[1])
	var d := (b - a).normalized()
	_front((a + b) * 0.5, Vector2(d.y, -d.x), y)
	return a.distance_to(b)


func _main() -> void:
	_edge([-471.6, 861.8], [-508.1, 864.8], Y0)


# ---------- nhà chính ba tầng ----------

func _main_block() -> void:
	_main()
	var st := {"wall": OLD_CREAM, "sill": 0.9, "h": 1.7, "cols": 2, "deep": 0.12, "lit": 0.4, "shade": Color("d8cda6"), "frame": Color("4a5358")}
	# mặt nam ra vườn, cửa sổ có ô văng
	_on(Vector3(0, 0, -9.0), PI, func() -> void:
		var xs := []
		for k in 9:
			xs.append([-15.6 + 3.9 * k, 1.5])
		_elev(-18.3, 18.3, F, 3, ST, xs, st.merged({"skip": {"0:2": true, "0:6": true}}))
		_box3("wall", Vector3(-18.35, -0.9, -0.3), Vector3(18.35, F, 0.06), Color("a9a598"))
		for x: float in [-7.8, 7.8]:
			_on(Vector3(x, F, 0), 0.0, _leaf_door.bind(0.0, 0.0, 1.5, 2.3, Color("6f4a30")))
			for k in 3:
				_box3("concrete", Vector3(x - 1.2, -0.3, 0.0), Vector3(x + 1.2, F - 0.25 * (k + 1), 0.4 + 0.32 * k), Color("a9a69d"))
			_solid(Vector3(x - 1.2, F, 0.1), Vector3(x + 1.2, F, 0.1), Vector3(x + 1.2, 0, 1.3), Vector3(x - 1.2, 0, 1.3))
		# mái hiên tôn trắng dọc mặt nam (ảnh vệ tinh)
		_quad("sheet", Vector3(-17.8, F + 3.35, 0.02), Vector3(17.8, F + 3.35, 0.02), Vector3(17.8, F + 2.85, 2.5), Vector3(-17.8, F + 2.85, 2.5), Vector3(0, 1, 0.2).normalized(), Color("e3e5e2"))
		_quad("plain", Vector3(-17.8, F + 3.31, 0.02), Vector3(17.8, F + 3.31, 0.02), Vector3(17.8, F + 2.81, 2.5), Vector3(-17.8, F + 2.81, 2.5), Vector3(0, -1, -0.2).normalized(), Color("9ba09d"))
		for k in 8:
			var x := -17.6 + 35.2 * k / 7.0
			_strut(Vector3(x, 0, 2.42), Vector3(x, F + 2.84, 2.42), 0.08, STEEL)
			_solid(Vector3(x - 0.05, 0, 2.42), Vector3(x + 0.05, 0, 2.42), Vector3(x + 0.05, 2.4, 2.42), Vector3(x - 0.05, 2.4, 2.42)))
	# hai đầu hồi
	for s: float in [-1.0, 1.0]:
		_on(Vector3(s * 18.3, 0, -5.8), PI * 0.5 * s, func() -> void:
			_elev(-3.2, 3.2, F, 3, ST, [[0.5 * s, 1.1]], st)
			_face_q("wall", -3.2, 3.2, -0.9, F, 0.0, OLD_CREAM.darkened(0.12))
			for f in 3: # ô thoáng nhỏ
				for x: float in [-1.9, -1.2]:
					_box3("trim", Vector3(x * s - 0.24, F + ST * f + 2.5, 0.0), Vector3(x * s + 0.24, F + ST * f + 2.8, 0.03), Color("d8cda6"))
					_face_q("pane", x * s - 0.2, x * s + 0.2, F + ST * f + 2.54, F + ST * f + 2.76, 0.035, Color.BLACK))
	# mái tôn xanh rêu thấp hai dốc
	_gable_roof("sheet", -18.7, 18.7, -9.5, 0.25, EAVE + 0.32, 1.5, TEAL_SHEET, OLD_CREAM, 0.42)
	for s: float in [-1.0, 1.0]:
		_box3("wall", Vector3(minf(s * 18.0, s * 18.32), EAVE - 0.1, -9.0), Vector3(maxf(s * 18.0, s * 18.32), EAVE + 0.4, -0.1), OLD_CREAM)
	_box3("wall", Vector3(-18.6, EAVE, -9.4), Vector3(18.6, EAVE + 0.3, -8.9), Color("cfc49c"))
	_box3("steel", Vector3(-0.35, EAVE + 1.72, -9.3), Vector3(0.35, EAVE + 1.9, 0.0), Color("dfe3e1")) # nẹp giữa mái
	for s: float in [-1.0, 1.0]:
		_tower(s)
	_middle()
	# khối va chạm: dãy phòng phía nam, tầng trên, hai tháp
	_hit3(Vector3(-18.3, -0.9, -9.0), Vector3(-12.8, EAVE, -3.0))
	_hit3(Vector3(-6.5, -0.9, -9.0), Vector3(18.3, EAVE, -3.0))
	_hit3(Vector3(-12.8, -0.9, -9.0), Vector3(-6.5, EAVE, -8.85))
	_hit3(Vector3(-13.3, F + 3.3, -9.0), Vector3(13.3, EAVE, 0.0))


## Khối tháp đầu nhà: tường vữa kem bong tróc, dải cửa sổ mũi nhọn viền trắng.
func _tower(s: float) -> void:
	var x0 := minf(s * 13.3, s * 18.3)
	var x1 := maxf(s * 13.3, s * 18.3)
	_face_q("plaster", x0, x1, -0.9, EAVE + 0.35, 1.8, OLD_CREAM)
	_face_q("wall", x0, x1, -0.9, F - 0.2, 1.812, Color("9c988b"))
	_on(Vector3(s * 18.3, 0, -0.4), PI * 0.5 * s, func() -> void:
		_face_q("plaster", -2.2, 2.2, -0.9, EAVE + 0.35, 0.0, OLD_CREAM)
		_face_q("wall", -2.2, 2.2, -0.9, F - 0.2, 0.012, Color("9c988b"))
		_lancet(-0.95, 0.0, 0.84)
		_lancet(1.05, 0.0, 0.84))
	_on(Vector3(s * 13.3, 0, -0.4), -PI * 0.5 * s, _face_q.bind("plaster", -2.2, 2.2, -0.9, EAVE + 0.35, 0.0, OLD_CREAM.darkened(0.05)))
	_on(Vector3(s * 15.8, 0, 1.8), 0.0, _lancet.bind(0.0, 0.0, 0.92))
	_box3("wall", Vector3(x0 - 0.06, EAVE + 0.35, -2.6), Vector3(x1 + 0.06, EAVE + 0.5, 1.88), Color("b9b29a"))
	_top_q("concrete", x0 + 0.1, x1 - 0.1, -2.6, 1.8, EAVE + 0.51, Color("8f8c80"))
	for q in 3: # khe co giãn đắp ngang
		_face_q("trim", x0, x1, F + ST * (q + 1) - 0.03, F + ST * (q + 1), 1.806, Color("bdb48e"))
	_hit3(Vector3(x0, -0.9, -3.0), Vector3(x1, EAVE + 0.5, 1.8))
	_unit_at(Vector3(s * 14.0, F + 0.6 + ST, 1.8), 0.0)


## Dải cửa sổ dọc ba tầng, đỉnh nhọn, viền trắng nhô; kính xanh, mảng gạch đỏ giữa các tầng.
func _lancet(x: float, z: float, w: float) -> void:
	var h := w * 0.5
	var white := Color("eceae0")
	var top := EAVE - 0.95
	for s: float in [-1.0, 1.0]:
		_box3("trim", Vector3(x + s * (h + 0.07) - 0.07, F - 0.1, z), Vector3(x + s * (h + 0.07) + 0.07, top, z + 0.2), white)
		_strut(Vector3(x + s * (h + 0.07), top, z + 0.1), Vector3(x, top + 1.05, z + 0.1), 0.17, white)
	var y := F
	for f in 3:
		var a := F + ST * f
		_face_q("trim", x - h, x + h, a + 0.72, a + 2.62 if f < 2 else top, z + 0.012, FRAME_DARK)
		_face_q("glass", x - h + 0.05, x + h - 0.05, a + 0.77, a + 1.72, z + 0.03, BLUE_PANE if f < 2 else Color("3c4a55"))
		_face_q("pane", x - h + 0.05, x + h - 0.05, a + 1.80, a + 2.57, z + 0.03, Color("b9c9cf").darkened(0.35) if _rng.randf() < 0.4 else Color.BLACK)
		_holed("brick", x - h, x + h, y - (0.1 if f == 0 else 0.0), a + 0.72, z + 0.02, 1.0, [], BRICK_RED, false)
		y = a + 2.62
	for q: Array in [[0.0, FRAME_DARK, "trim", 0.0], [0.05, Color.BLACK, "pane", 0.016]]:
		var k: float = q[0]
		_tri(q[2], Vector3(x - h + k, top, z + 0.012 + float(q[3])), Vector3(x + h - k, top, z + 0.012 + float(q[3])), Vector3(x, top + 0.95 - k * 2.0, z + 0.012 + float(q[3])), Vector3.BACK, q[1])


func _unit_at(at: Vector3, yaw: float) -> void:
	_on(at, yaw, func() -> void:
		_box3("trim", Vector3(-0.4, 0, 0.12), Vector3(0.4, 0.56, 0.42), Color("d9dad3"))
		for k in 12:
			var a := TAU * k / 12.0
			var b := TAU * (k + 1) / 12.0
			_tri("trim", Vector3(-0.1, 0.28, 0.426), Vector3(-0.1 + cos(a) * 0.22, 0.28 + sin(a) * 0.22, 0.426), Vector3(-0.1 + cos(b) * 0.22, 0.28 + sin(b) * 0.22, 0.426), Vector3.BACK, Color("3a3e41") if k % 2 else Color("4c5154"))
		_box3("steel", Vector3(-0.35, -0.05, 0.0), Vector3(0.35, 0.0, 0.42), Color("8b8f92")))


## Phần giữa tầng 2-3: khối cửa sổ mũi nhọn, mảng gạch, lô gia mái cong; hai bên là hành lang cột tròn.
func _middle() -> void:
	const F2 := F + ST
	const F3 := F + ST * 2.0
	var white := Color("efe7c9")
	# hành lang hai bên
	for s: float in [-1.0, 1.0]:
		var a := minf(s * 5.7, s * 13.3)
		var b := maxf(s * 5.7, s * 13.3)
		for y: float in [F2, F3, EAVE]:
			_box3("wall", Vector3(a, y - 0.32, -2.6), Vector3(b, y, 0.06), white)
			_box3("trim", Vector3(a, y - 0.06, 0.06), Vector3(b, y, 0.14), white.lightened(0.1))
		for y: float in [F2, F3]:
			_top_q("tile", a, b, -2.6, 0.0, y + 0.01, Color("b98a6a"))
			_balusters(a, b, y, 0.0, white)
			for x: float in [s * 8.2, s * 10.8]:
				_turned("wall", Vector3(x, y, -0.12), [[0.24, 0.0], [0.24, 0.12], [0.17, 0.2], [0.16, 2.95], [0.23, 3.08], [0.23, 3.28]], 12, white)
			_on(Vector3((a + b) * 0.5, y, -2.6), 0.0, func() -> void:
				_holed("wall", -3.8, 3.8, 0.0, ST - 0.32, 0.0, 1.0, [[-3.1, -1.7, 1.0, 2.5], [1.7, 3.1, 1.0, 2.5]], OLD_CREAM, false)
				for x: float in [-2.4, 2.4]:
					_win(x, 1.0, 1.4, 1.5, 0.12, {"cols": 2, "reveal": OLD_CREAM, "frame": Color("6b4a35"), "lit": 0.5})
				_leaf_door(0.0, 0.0, 1.3, 2.35, Color("6f4a30")))
	# khối giữa: sườn trắng, kính, gạch
	for x: float in [-5.5, -3.6, -2.35, 2.35, 3.6, 5.5]:
		var w := 0.2 if absf(x) > 5.0 else 0.11
		_box3("wall", Vector3(x - w, F2 - 0.35, -2.6 if absf(x) > 5.0 else -0.2), Vector3(x + w, EAVE if absf(x) != 3.6 else F3 + 1.0, 0.14), white)
	for s: float in [-1.0, 1.0]:
		for q: Array in [[3.71, 5.3, 2], [2.46, 3.49, 1]]:
			var c := s * (float(q[0]) + float(q[1])) * 0.5
			var w := float(q[1]) - float(q[0])
			_on(Vector3(c, 0, 0), 0.0, func() -> void:
				_face_q("wall", -w * 0.5, w * 0.5, F2 - 0.35, F2 + 0.2, 0.0, white)
				_face_q("trim", -w * 0.5, w * 0.5, F2 + 0.2, F2 + 2.75, -0.06, FRAME_DARK)
				var n: int = q[2]
				for k in n:
					var x0 := -w * 0.5 + w * k / n + 0.04
					var x1 := -w * 0.5 + w * (k + 1) / n - 0.04
					_face_q("glass", x0, x1, F2 + 0.26, F2 + 1.85, -0.045, Color("7f979c"))
					_face_q("glass", x0, x1, F2 + 1.93, F2 + 2.68, -0.045, Color("9db0b2"))
				_holed("brick", -w * 0.5, w * 0.5, F2 + 2.75, F3 + 1.0, 0.0, 1.0, [], BRICK_RED, false)
				_face_q("wall", -w * 0.5, w * 0.5, F3, F3 + 1.0, -0.14, white, -1.0))
	_mid_window(white, F2, F3)
	# lô gia tầng 3 và mái đua cong
	_top_q("tile", -5.4, 5.4, -2.6, -0.1, F3 + 0.01, Color("b98a6a"))
	_box3("wall", Vector3(-5.4, F3 + 1.0, -0.16), Vector3(5.4, F3 + 1.1, 0.18), white)
	_on(Vector3(0, F3, -2.6), 0.0, func() -> void:
		_holed("wall", -5.5, 5.5, 0.0, ST, 0.0, 1.0, [[-4.6, -3.0, 0.9, 2.4], [3.0, 4.6, 0.9, 2.4]], OLD_CREAM.darkened(0.12), false)
		for x: float in [-3.8, 3.8]:
			_win(x, 0.9, 1.6, 1.5, 0.12, {"cols": 2, "reveal": OLD_CREAM, "frame": Color("6b4a35"), "lit": 0.5})
		_leaf_door(0.0, 0.0, 1.5, 2.35, Color("6f4a30")))
	for k in 12: # mặt trước cong nhẹ
		var x0 := -5.75 + 11.5 * k / 12.0
		var x1 := x0 + 11.5 / 12.0
		var h := func(x: float) -> float: return EAVE + 1.0 - 1.0 * (x / 5.75) * (x / 5.75)
		_quad("wall", Vector3(x0, EAVE - 0.35, 0.35), Vector3(x1, EAVE - 0.35, 0.35), Vector3(x1, h.call(x1), 0.35), Vector3(x0, h.call(x0), 0.35), Vector3.BACK, white)
		_quad("wall", Vector3(x0, EAVE - 0.35, 0.1), Vector3(x1, EAVE - 0.35, 0.1), Vector3(x1, h.call(x1), 0.1), Vector3(x0, h.call(x0), 0.1), Vector3.FORWARD, white)
		_quad("wall", Vector3(x0, h.call(x0), -0.1), Vector3(x1, h.call(x1), -0.1), Vector3(x1, h.call(x1), 0.42), Vector3(x0, h.call(x0), 0.42), Vector3.UP, white.lightened(0.1))
	_top_q("wall", -5.75, 5.75, -2.6, 0.4, EAVE - 0.35, white, -1.0)
	_star(Vector3(0, EAVE + 0.3, 0.36), 0.28, Color("c9231f"))
	_cross(0.0, F3 + 0.52, 0.0, 0.3)


func _mid_window(white: Color, y2: float, y3: float) -> void:
	# tường kem khoét ô mũi nhọn: hai má, dải trên hai bên đỉnh
	const HW := 1.42
	const SILL := 0.25
	const HEAD := 2.15
	const PEAK := 3.45
	for s: float in [-1.0, 1.0]:
		_face_q("wall", minf(s * HW, s * 2.24), maxf(s * HW, s * 2.24), y2 - 0.35, y3 + 1.0, 0.0, white)
		_quad("wall", Vector3(0, y2 + PEAK, 0), Vector3(s * HW, y2 + HEAD, 0), Vector3(s * HW, y3 + 1.0, 0), Vector3(0, y3 + 1.0, 0), Vector3.BACK, white)
		_strut(Vector3(s * HW, y2 + HEAD, -0.02), Vector3(0, y2 + PEAK, -0.02), 0.07, Color("4a5a5e"))
		_strut(Vector3(s * HW, y2 + SILL, -0.02), Vector3(s * HW, y2 + HEAD, -0.02), 0.07, Color("4a5a5e"))
	_face_q("wall", -HW, HW, y2 - 0.35, y2 + SILL, 0.0, white)
	_face_q("wall", -2.24, 2.24, y3, y3 + 1.0, -0.14, white, -1.0)
	var pane := Color("8fa5aa")
	_face_q("glass", -HW, HW, y2 + SILL, y2 + HEAD, -0.06, pane)
	_tri("glass", Vector3(-HW, y2 + HEAD, -0.06), Vector3(HW, y2 + HEAD, -0.06), Vector3(0, y2 + PEAK, -0.06), Vector3.BACK, pane.lightened(0.1))
	for x: float in [-0.47, 0.47]:
		_strut(Vector3(x, y2 + SILL, -0.03), Vector3(x, y2 + PEAK - absf(x) * 0.92, -0.03), 0.05, Color("4a5a5e"))
	_strut(Vector3(-HW, y2 + HEAD - 0.1, -0.03), Vector3(HW, y2 + HEAD - 0.1, -0.03), 0.05, Color("4a5a5e"))


## Lan can xây có con tiện vuông.
func _balusters(a: float, b: float, y: float, z: float, col: Color) -> void:
	_box3("wall", Vector3(a, y, z - 0.1), Vector3(b, y + 0.12, z + 0.06), col)
	_box3("wall", Vector3(a, y + 0.86, z - 0.12), Vector3(b, y + 0.98, z + 0.08), col.lightened(0.05))
	var n := roundi((b - a) / 0.3)
	for k in n:
		var x := lerpf(a, b, (k + 0.5) / n)
		_box3("trim", Vector3(x - 0.05, y + 0.12, z - 0.06), Vector3(x + 0.05, y + 0.86, z + 0.02), col)


# ---------- cửa chính, mái đón, dốc xe lăn ----------

func _entry() -> void:
	_main()
	var frame := Color("c9ced0")
	# nền tầng trệt lộ ra ngoài
	_hit3(Vector3(-13.3, F - 0.5, -3.0), Vector3(13.3, F, 0.62))
	_hit3(Vector3(-12.8, F - 0.5, -8.9), Vector3(-6.5, F, -3.0))
	_box3("granite", Vector3(-3.5, -0.6, 0.55), Vector3(3.5, F, 1.65), Color("7d8285"))
	_box3("granite", Vector3(2.2, -0.6, 1.65), Vector3(3.5, F, 2.4), Color("7d8285")) # chiếu nghỉ ở đầu dốc xe lăn
	_hit3(Vector3(-3.5, -0.6, 0.55), Vector3(9.2, F, 1.0))
	_hit3(Vector3(-3.5, -0.6, 0.55), Vector3(3.5, F, 1.65))
	_hit3(Vector3(2.2, -0.6, 1.65), Vector3(3.5, F, 2.4))
	_x_rail(2.2, 3.5, F, 2.32, STEEL)
	_stairs(-0.65, 2.85, 2.85, 1.65, F, 2.85, 0.03, 5, "granite", Color("6f7477"), Color("8f9497"))
	# khối bảng tin phía đông: tường kem mái bằng
	_box3("plaster", Vector3(-13.3, -0.9, 0.0), Vector3(-9.3, F + 3.0, 2.2), OLD_CREAM)
	_box3("wall", Vector3(-13.35, F + 3.0, -0.1), Vector3(-9.2, F + 3.22, 2.45), Color("d9cfa6"))
	_hit3(Vector3(-13.3, -0.9, 0.0), Vector3(-9.3, F + 3.2, 2.2))
	_poster(-11.3, F + 1.75, 2.2, 3.3, 2.0, Color("eef4ef"), "THÔNG TIN - TRUYỀN THÔNG GIÁO DỤC SỨC KHỎE", Color("1f5fa8"), 0, Color("4a6a8a"))
	for k in 12: # các ô tin nhỏ
		var x := -12.5 + 0.78 * (k % 4)
		var y := F + 2.1 - 0.52 * (k / 4)
		_box3("plain", Vector3(x - 0.32, y - 0.2, 2.24), Vector3(x + 0.32, y + 0.2, 2.25), [Color("e25b4e"), Color("5aa860"), Color("f1c94b"), Color("4d8fd0"), Color("f3f1ea")][(k * 3) % 5])
		for q in 3:
			_face_q("plain", x - 0.26, x + 0.16, y + 0.06 - 0.09 * q, y + 0.09 - 0.09 * q, 2.254, Color("f7f7f2") if (k * 3) % 5 != 4 else Color("6b7479"))
	# buồng kính xanh trên bệ gạch: x -9,3..-3,5
	_holed("brick", -9.3, -3.5, -0.6, F + 0.15, 2.4, 1.0, [], BRICK_RED)
	_box3("wall", Vector3(-9.3, F + 0.15, 0.62), Vector3(-3.5, F + 0.22, 2.42), Color("c7c9c4"))
	_face_q("glass", -9.26, -3.54, F + 0.22, F + 3.05, 2.36, AQUA)
	for k in 5:
		var x := -9.27 + 5.74 * k / 4.0
		_box3("steel", Vector3(x - 0.02, F + 0.2, 2.34), Vector3(x + 0.02, F + 3.05, 2.385), Color("a7c7d0"))
	_on(Vector3(-3.5, 0, 1.5), PI * 0.5, func() -> void: # má tây sát bậc
		_holed("brick", -0.9, 0.9, -0.6, F + 0.15, 0.0, 1.0, [], BRICK_RED)
		_face_q("glass", -0.86, 0.86, F + 0.2, F + 3.05, 0.0, AQUA)
		_box3("steel", Vector3(-0.9, F + 0.15, -0.03), Vector3(-0.84, F + 3.05, 0.03), frame))
	_on(Vector3(-9.3, 0, 2.3), -PI * 0.5, _face_q.bind("brick", -0.1, 0.1, -0.6, F + 0.15, 0.0, BRICK_RED))
	_hit3(Vector3(-9.3, -0.6, 0.62), Vector3(-3.5, F + 3.1, 2.4))
	# cột kem và hai cửa kính mở (ảnh cửa chính)
	for x: float in [-3.3, -1.45, 1.45, 3.35]:
		_box3("wall", Vector3(x - 0.16, F, 0.42), Vector3(x + 0.16, F + 3.0, 0.74), Color("efe3b4"))
		_hit3(Vector3(x - 0.16, F, 0.42), Vector3(x + 0.16, F + 3.0, 0.74))
	for q: Array in [[-3.14, -1.61], [1.61, 3.19]]:
		_face_q("clear", q[0], q[1], F, F + 2.55, 0.58, Color.WHITE)
		_box3("steel", Vector3(q[0], F, 0.55), Vector3(q[1], F + 0.07, 0.61), frame)
		_solid(Vector3(q[0], F, 0.58), Vector3(q[1], F, 0.58), Vector3(q[1], F + 2.5, 0.58), Vector3(q[0], F + 2.5, 0.58))
	for s: float in [-1.0, 1.0]: # cửa giữa kéo sang hai bên
		_face_q("clear", minf(s * 0.75, s * 1.29), maxf(s * 0.75, s * 1.29), F, F + 2.55, 0.5, Color.WHITE)
		_box3("steel", Vector3(s * 0.78 - 0.015, F + 0.8, 0.5), Vector3(s * 0.78 + 0.015, F + 1.5, 0.56), STEEL)
		_solid(Vector3(s * 0.75, F, 0.5), Vector3(s * 1.29, F, 0.5), Vector3(s * 1.29, F + 2.5, 0.5), Vector3(s * 0.75, F + 2.5, 0.5))
	_label("10", Vector3(1.45, F + 2.0, 0.75), Vector3.BACK, 0.16, 0.26, Color("1f4f9a"), 40.0, 4)
	# bảng LED chữ đỏ chạy ngang trên cửa
	_box3("trim", Vector3(-3.45, F + 2.5, 0.74), Vector3(3.5, F + 3.1, 0.9), Color("14080a"))
	for yy: float in [2.5, 3.07]:
		_box3("bulb", Vector3(-3.42, F + yy + 0.0, 0.9), Vector3(3.47, F + yy + 0.03, 0.91), Color("ffb03a"))
	_label("HỌC TẬP VÀ LÀM THEO TƯ TƯỞNG, ĐẠO ĐỨC, PHONG CÁCH HỒ CHÍ MINH", Vector3(0.02, F + 2.8, 0.92), Vector3.BACK, 0.24, 6.6, Color("ff5a3a"), 90.0, 4)
	# chỗ chờ phía tây: kính nửa dưới dán xanh, tường gạch của dốc xe lăn
	_holed("brick", 3.5, 9.0, -0.6, F + 0.3, 1.0, 1.0, [], BRICK_RED, false)
	_face_q("clear", 3.55, 9.0, F + 1.45, F + 3.0, 0.98, Color.WHITE)
	_face_q("glass", 3.55, 9.0, F + 0.3, F + 1.45, 0.98, AQUA.lightened(0.1))
	for k in 4:
		var x := 3.55 + 5.45 * k / 3.0
		_box3("steel", Vector3(x - 0.02, F + 0.3, 0.96), Vector3(x + 0.02, F + 3.0, 1.0), frame)
	_solid(Vector3(3.5, F, 0.98), Vector3(9.0, F, 0.98), Vector3(9.0, F + 3.0, 0.98), Vector3(3.5, F + 3.0, 0.98))
	_solid(Vector3(3.5, F, 0.62), Vector3(3.5, F, 1.0), Vector3(3.5, F + 3.0, 1.0), Vector3(3.5, F + 3.0, 0.62))
	_quad("concrete", Vector3(3.5, F, 1.0), Vector3(3.5, F, 2.2), Vector3(9.3, 0.03, 2.2), Vector3(9.3, 0.03, 1.0), Vector3(0.13, 1, 0).normalized(), Color("9a9a93"))
	_solid(Vector3(3.5, F, 1.0), Vector3(3.5, F, 2.3), Vector3(9.4, 0.0, 2.3), Vector3(9.4, 0.0, 1.0))
	_box3("brick", Vector3(3.5, -0.6, 2.2), Vector3(9.0, F + 0.1, 2.4), BRICK_RED)
	_box3("wall", Vector3(3.48, F + 0.1, 2.17), Vector3(9.03, F + 0.16, 2.43), Color("a98f86"))
	_hit3(Vector3(3.5, -0.6, 2.2), Vector3(9.0, F + 0.4, 2.4))
	# đoạn tường kem tới tháp tây
	_holed("plaster", 9.0, 13.3, -0.9, F + 3.0, 1.0, 1.0, [[10.2, 12.2, F + 1.0, F + 2.5]], OLD_CREAM)
	_win(11.2, F + 1.0, 2.0, 1.5, 0.12, {"cols": 4, "lit": 1.0, "reveal": OLD_CREAM, "transom": 0.99, "grille": true})
	_solid(Vector3(10.2, F + 0.9, 1.0), Vector3(12.2, F + 0.9, 1.0), Vector3(12.2, F + 2.6, 1.0), Vector3(10.2, F + 2.6, 1.0))
	_poster(15.0 + 2.0, F + 1.5, 1.82, 1.1, 1.5, Color("dcecf6"), "BẢO HIỂM Y TẾ", Color("1f5fa8"), 7)
	_poster(-14.1, F + 1.7, 1.82, 1.3, 2.2, Color("f4f3ee"), "", Color("b3161b"), 0)
	for q: Array in [["★", 0.72, 0.4], ["CÁN BỘ, NHÂN VIÊN", 0.32, 0.1], ["ĐOÀN KẾT - KỶ CƯƠNG", 0.05, 0.1], ["THI ĐUA", -0.22, 0.12], ["TẬN TÂM VÌ", -0.5, 0.1], ["NGƯỜI BỆNH", -0.72, 0.12]]:
		_label(q[0], Vector3(-14.1, F + 1.7 + float(q[1]), 1.87), Vector3.BACK, q[2], 1.2, Color("c9231f"), 45.0, 4)
	# mái đón: tôn múi sẫm, trần phẳng, ống tôn tròn ở mép
	var tin := Color("3b3f42")
	_quad("sheet", Vector3(-9.4, F + 3.85, -0.05), Vector3(13.25, F + 3.85, -0.05), Vector3(13.25, F + 3.4, 3.05), Vector3(-9.4, F + 3.4, 3.05), Vector3(0, 1, 0.15).normalized(), tin)
	_quad("trim", Vector3(-9.4, F + 3.08, 0.0), Vector3(13.25, F + 3.08, 0.0), Vector3(13.25, F + 3.08, 2.95), Vector3(-9.4, F + 3.08, 2.95), Vector3.DOWN, Color("8d8788"))
	for x: float in [-9.4, 13.25]:
		_quad("trim", Vector3(x, F + 3.08, 0.0), Vector3(x, F + 3.08, 2.95), Vector3(x, F + 3.42, 3.05), Vector3(x, F + 3.85, 0.0), Vector3(signf(x), 0, 0), Color("77797a"))
	_tube(Vector3(-9.5, F + 3.22, 3.02), Vector3(13.35, F + 3.22, 3.02), 0.2, 0.2, Color("b4b9bb"), "steel", 14)
	for k in 17: # khớp nối ống
		var x := -9.0 + 1.38 * k
		_tube(Vector3(x, F + 3.22, 3.02), Vector3(x + 0.05, F + 3.22, 3.02), 0.208, 0.208, Color("8d9395"), "steel", 14, false)
	_tube_lamp(0.0, F + 3.08, 1.7, 1.2, false, 8.0)
	_tube_lamp(6.4, F + 3.08, 1.7, 1.2)
	_tube_lamp(-6.4, F + 3.08, 2.7, 0.9)
	# biển cấp cứu treo hộp đèn
	_box3("bulb", Vector3(9.4, F + 2.35, 1.02), Vector3(12.9, F + 2.95, 1.2), Color("c9231f"))
	_label("CẤP CỨU 24/24", Vector3(11.3, F + 2.65, 1.22), Vector3.BACK, 0.34, 2.9, Color("fff6ee"), 110.0, 6)
	_cross(9.75, F + 2.65, 1.2, 0.2, Color("fff6ee"))


# ---------- bên trong tầng trệt ----------

func _inside() -> void:
	_main()
	_on(Vector3(0, F, 0), 0.0, _corridor)


func _corridor() -> void:
	var wall := Color("f0dfa8") # tường vàng nhạt (ảnh sảnh)
	const H := 3.3
	_top_q("marble", -13.3, 13.3, -3.0, 1.0, 0.012, Color("d9c08c"))
	_top_q("wall", -13.3, 13.3, -3.0, 1.0, H, Color("f3f1e8"), -1.0)
	for x: float in [-9.3, -5.0, -1.0, 3.4, 7.8, 11.4]: # dầm trần, phào
		_box3("wall", Vector3(x - 0.14, H - 0.3, -3.0), Vector3(x + 0.14, H, 0.62), Color("f0e7cd"))
	for z: float in [-2.95, 0.55]:
		_box3("trim", Vector3(-13.3, H - 0.1, z - 0.05), Vector3(13.3, H, z + 0.05), Color("fbfaf4"))
	# tường nam: phòng khám, quầy thuốc, phòng cấp cứu mở cửa
	var gaps := [[-10.4, -8.8, 0.0, 2.35], [2.2, 4.8, 1.05, 2.3]]
	_holed("wall", -13.3, 13.3, 0.0, H, -3.0, 1.0, gaps, wall)
	_solid(Vector3(2.2, 0, -3.0), Vector3(4.8, 0, -3.0), Vector3(4.8, 2.4, -3.0), Vector3(2.2, 2.4, -3.0))
	for q: Array in [[-13.3, -10.4], [-8.8, 13.3]]: # gạch ốp chân tường
		_face_q("marble", q[0], q[1], 0.0, 1.0, -2.99, Color("8a5a3c"))
		_box3("trim", Vector3(q[0], 1.0, -3.0), Vector3(q[1], 1.05, -2.97), Color("6f4a30"))
	for q: Array in [[-4.6, "PHÒNG KHÁM SỐ 1"], [-1.2, "PHÒNG KHÁM SỐ 2"], [6.9, "PHÒNG SIÊU ÂM"], [10.0, "PHÒNG XÉT NGHIỆM"]]:
		_leaf_door(float(q[0]), -2.99, 1.4, 2.3, Color("7a5233"))
		_box3("trim", Vector3(float(q[0]) + 0.92, 2.2, -3.0), Vector3(float(q[0]) + 0.96, 2.72, -2.2), Color("22324a")) # biển vuông góc tường
		_label(str(q[1]), Vector3(float(q[0]), 2.62, -2.93), Vector3.BACK, 0.15, 1.7, Color("1f3f7a"), 40.0, 5)
		for e: Array in [[0.97, Vector3.RIGHT], [0.91, Vector3.LEFT]]:
			_label("PHÒNG\nSỐ %d" % ([-4.6, -1.2, 6.9, 10.0].find(float(q[0])) + 1), Vector3(float(q[0]) + float(e[0]), 2.46, -2.6), e[1], 0.17, 0.7, Color("f3f4f2"), 35.0, 4)
	# quầy phát thuốc
	_box3("trim", Vector3(2.0, 1.0, -3.12), Vector3(5.0, 1.08, -2.62), Color("e9e6df"))
	_hit3(Vector3(2.0, 0.0, -3.0), Vector3(5.0, 1.08, -2.62))
	_face_q("wall", 2.0, 5.0, 0.0, 1.0, -2.7, Color("dfe6e4"))
	_face_q("clear", 2.2, 4.8, 1.3, 2.3, -3.02, Color.WHITE)
	_sign(3.5, 2.6, -3.0, 2.9, 0.34, "QUẦY CẤP PHÁT THUỐC BHYT", Color("1f8a5a"), Color("f6fbf7"))
	_top_q("marble", 1.8, 5.2, -5.4, -3.0, 0.012, Color("d9c08c"))
	_face_q("wall", 1.8, 5.2, 0.0, H, -5.4, Color("e6ece8"))
	for r in 5: # kệ thuốc
		_box3("steel", Vector3(1.9, 0.5 + 0.45 * r, -5.38), Vector3(5.1, 0.53 + 0.45 * r, -5.05), Color("b9c1c3"))
		for k in 17:
			var x := 2.0 + 0.18 * k
			var h := 0.16 + 0.16 * float((k * 5 + r * 3) % 4) / 3.0
			_box3("plain", Vector3(x, 0.53 + 0.45 * r, -5.3), Vector3(x + 0.13, 0.53 + 0.45 * r + h, -5.12), [Color("f4f4f0"), Color("6fb3d9"), Color("e57b6a"), Color("8cc58a"), Color("f0cf6b")][(k + r * 2) % 5])
	_tube_lamp(3.5, 3.1, -4.2, 1.2)
	# ghế chờ dọc tường nam và phía cửa kính
	_seats(-7.4, -2.6, 4, 1.0, ["1f6fb0"])
	_seats(-0.1, -2.6, 3, 1.0, ["1f6fb0"])
	_seats(4.2, 0.55, 8, -1.0, ["a9c93c", "2f8fc4"])
	_seats(8.2, -2.6, 2, 1.0, ["a9c93c"])
	# nơi đăng ký: vách nhôm kính mờ, quầy ghi, bên trong có bàn máy tính
	_on(Vector3(-6.4, 0, 0.45), PI, func() -> void:
		_box3("wall", Vector3(-2.9, 0, -0.05), Vector3(2.9, 1.0, 0.0), Color("e7e4d6"))
		_box3("trim", Vector3(-2.9, 1.0, -0.2), Vector3(2.9, 1.05, 0.32), Color("e3eef0"))
		_hit3(Vector3(-2.9, 0, -0.2), Vector3(2.9, 1.05, 0.32))
		_solid(Vector3(-2.9, 0, 0), Vector3(2.9, 0, 0), Vector3(2.9, H, 0), Vector3(-2.9, H, 0))
		for k in 6:
			var x := -2.9 + 1.16 * k
			_box3("trim", Vector3(x - 0.03, 1.05, -0.04), Vector3(x + 0.03, 2.5, 0.02), Color("d8dadb"))
		_face_q("clear", -2.9, 2.9, 1.25, 2.45, -0.02, Color.WHITE)
		_box3("trim", Vector3(-2.95, 2.45, -0.05), Vector3(2.95, 2.95, 0.03), Color("f1f2ee"))
		_label("NƠI ĐĂNG KÝ KHÁM CHỮA BỆNH", Vector3(0, 2.7, 0.045), Vector3.BACK, 0.22, 5.0, Color("1f3f9a"), 45.0, 5)
		for k in 2:
			_label(["CỬA SỐ 1", "CỬA SỐ 2"][k], Vector3(-1.45 + 2.9 * k, 2.2, 0.0), Vector3.BACK, 0.12, 0.8, Color("c9231f"), 25.0, 4)
			_on(Vector3(-1.4 + 2.9 * k, 0, -0.85), 0.0, func() -> void:
				_desk(0.0, 0.0, 1.5, 0.6, Color("c9b48c"))
				_monitor(0.2, 0.77, 0.0, -1.0)))
	_tube_lamp(-6.4, H, 1.5, 1.2, false, 5.0)
	_top_q("marble", -9.3, -3.5, 0.45, 2.35, 0.011, Color("d9c08c"))
	_top_q("wall", -9.3, -3.5, 0.45, 2.35, H, Color("f3f1e8"), -1.0)
	_on(Vector3(-9.28, 0, 1.4), PI * 0.5, _face_q.bind("wall", -0.95, 0.95, 0.0, H, 0.0, wall))
	# biển treo trần
	for q: Array in [[-9.6, "PHÒNG TRỰC CẤP CỨU", Color("c9231f"), Color("ffffff")], [0.9, "KHOA KHÁM BỆNH", Color("1f4f9a"), Color("ffffff")]]:
		_strut(Vector3(q[0], H, -1.6), Vector3(q[0], 2.86, -1.6), 0.02, STEEL)
		_box3("trim", Vector3(float(q[0]) - 0.03, 2.46, -2.4), Vector3(float(q[0]) + 0.03, 2.86, -0.8), q[2])
		for s: float in [-1.0, 1.0]:
			_label(q[1], Vector3(float(q[0]) + 0.04 * s, 2.66, -1.6), Vector3(s, 0, 0), 0.17, 1.45, q[3], 40.0, 5)
	for x: float in [-7.2, -2.9, 1.2, 5.6, 9.6]:
		_fan(x, H, -1.2, x)
	for x: float in [-11.2, -3.0, 5.6]:
		_tube_lamp(x, H, -0.5, 1.2, false, 6.5)
	for x: float in [1.2, 9.6]:
		_tube_lamp(x, H, -0.5, 1.2)
	# hai đầu hành lang
	for s: float in [-1.0, 1.0]:
		_on(Vector3(s * 13.28, 0, -1.2), -PI * 0.5 * s, func() -> void:
			_face_q("wall", -2.2, 2.2, 0.0, H, 0.0, wall)
			_solid(Vector3(-2.2, 0, 0), Vector3(2.2, 0, 0), Vector3(2.2, H, 0), Vector3(-2.2, H, 0))
			_leaf_door(0.0, 0.0, 1.5, 2.3, Color("7a5233"), "KHOA NỘI" if s > 0 else "KHOA NGOẠI - SẢN")
			_box3("steel", Vector3(-1.55, 0, 0.06), Vector3(-1.35, 0.55, 0.22), Color("c9231f"))) # bình chữa cháy
	_on(Vector3(-11.3, 0, 0.6), PI, func() -> void: # tường sau khối bảng tin
		_face_q("wall", -2.0, 2.0, 0.0, H, 0.0, wall)
		_solid(Vector3(-2.0, 0, 0), Vector3(2.0, 0, 0), Vector3(2.0, H, 0), Vector3(-2.0, H, 0))
		_poster(0.0, 1.7, 0.0, 2.2, 1.2, Color("f6f4ea"), "QUY TRÌNH KHÁM CHỮA BỆNH", Color("1f5fa8"), 7))
	_on(Vector3(11.2, 0, 0.98), PI, _face_q.bind("wall", -2.2, 2.2, 0.0, H, 0.0, wall))
	_poster(12.2, 1.7, -3.0, 1.0, 1.3, Color("f6f4ea"), "QUYỀN VÀ NGHĨA VỤ", Color("9c1f1f"), 8)
	for q: Array in [[-2.7, 0.2], [2.7, 0.2], [12.7, 0.3], [-12.7, -2.6]]:
		_plant_pot(Vector3(q[0], 0, q[1]), 0.85)
	_emergency(wall)


## Phòng trực cấp cứu: x -12,8..-6,5, z -8,85..-3; hai giường, bàn, máy theo dõi, tủ thuốc.
func _emergency(wall: Color) -> void:
	const H := 3.3
	var white := Color("e9efee")
	_top_q("marble", -12.8, -6.5, -8.85, -3.0, 0.012, Color("dfe4df"))
	_top_q("wall", -12.8, -6.5, -8.85, -3.0, H, Color("f7f7f2"), -1.0)
	_face_q("wall", -12.8, -6.5, 0.0, H, -8.84, white)
	_on(Vector3(-9.65, 0, -3.15), PI, _holed.bind("wall", -3.15, 3.15, 0.0, H, 0.0, 1.0, [[-0.85, 0.75, 0.0, 2.35]], white))
	for s: float in [-1.0, 1.0]:
		_on(Vector3(-9.65 + s * 3.15, 0, -5.9), -PI * 0.5 * s, func() -> void:
			_face_q("wall", -2.95, 2.95, 0.0, H, 0.0, white)
			_face_q("marble", -2.95, 2.95, 0.0, 1.5, 0.006, Color("bcd9d6"))
			_solid(Vector3(-2.95, 0, 0), Vector3(2.95, 0, 0), Vector3(2.95, H, 0), Vector3(-2.95, H, 0)))
	for x: float in [-11.6, -9.4]:
		_on(Vector3(x, 0, -7.5), 0.0, func() -> void: # giường bệnh
			for q: Array in [[-0.45, -1.0], [0.45, -1.0], [-0.45, 0.95], [0.45, 0.95]]:
				_strut(Vector3(q[0], 0.08, q[1]), Vector3(q[0], 0.62 if q[1] > 0 else 1.05, q[1]), 0.045, Color("dfe3e4"))
			_box3("steel", Vector3(-0.47, 0.48, -1.0), Vector3(0.47, 0.54, 0.97), Color("cfd5d7"))
			_box3("plain", Vector3(-0.45, 0.54, -0.98), Vector3(0.45, 0.66, 0.95), Color("f5f7f6"))
			_box3("plain", Vector3(-0.32, 0.66, -0.92), Vector3(0.32, 0.77, -0.55), Color("ffffff"))
			_box3("plain", Vector3(-0.47, 0.6, -0.1), Vector3(0.47, 0.69, 0.96), Color("7fb6cf"))
			for s: float in [-1.0, 1.0]:
				_strut(Vector3(s * 0.48, 0.85, -0.7), Vector3(s * 0.48, 0.85, 0.3), 0.03, STEEL)
				_strut(Vector3(s * 0.48, 0.52, 0.3), Vector3(s * 0.48, 0.85, 0.3), 0.03, STEEL)
			_strut(Vector3(0.72, 0, -0.85), Vector3(0.72, 1.95, -0.85), 0.03, STEEL) # cọc truyền
			_strut(Vector3(0.6, 1.95, -0.85), Vector3(0.84, 1.95, -0.85), 0.025, STEEL)
			_box3("plain", Vector3(0.58, 1.6, -0.88), Vector3(0.68, 1.88, -0.82), Color("e6f1ee"))
			_hit3(Vector3(-0.5, 0, -1.0), Vector3(0.5, 0.8, 0.97)))
		for k in 8: # rèm kéo
			var z := -8.7 + 0.2 * k
			_quad("plain", Vector3(x + 1.02, 0.5, z), Vector3(x + 1.02 + 0.05 * (k % 2 * 2 - 1), 0.5, z + 0.2), Vector3(x + 1.02 + 0.05 * (k % 2 * 2 - 1), 2.3, z + 0.2), Vector3(x + 1.02, 2.3, z), Vector3(-1, 0, 0), Color("9fd0c6").darkened(0.08 * (k % 2)))
		_strut(Vector3(x + 1.02, 2.32, -8.8), Vector3(x + 1.02, 2.32, -6.4), 0.03, STEEL)
	_on(Vector3(-7.4, 0, -5.0), -PI * 0.5, func() -> void:
		_desk(0.0, 0.0, 1.5, 0.65, Color("d9d4c4"))
		_monitor(-0.3, 0.77, -0.05, -1.0))
	_seats(-8.3, -5.0, 1, 1.0, ["2f3336"])
	_box3("steel", Vector3(-7.4, 0, -8.8), Vector3(-6.6, 1.8, -8.4), Color("dfe5e6")) # tủ thuốc
	_face_q("clear", -7.35, -6.65, 0.9, 1.75, -8.39, Color.WHITE)
	_cross(-7.0, 0.55, -8.39, 0.16)
	_hit3(Vector3(-7.4, 0, -8.8), Vector3(-6.6, 1.8, -8.4))
	for x: float in [-10.5]: # máy theo dõi trên xe đẩy
		_box3("steel", Vector3(x - 0.2, 0.1, -8.6), Vector3(x + 0.2, 0.95, -8.25), Color("d5dbdc"))
		_monitor(x, 0.95, -8.4)
		for q in 3:
			_face_q("bulb", x - 0.22, x + 0.2, 1.17 + 0.08 * q, 1.18 + 0.08 * q, -8.37, [Color("5ae37a"), Color("f0d24a"), Color("58c2f0")][q])
	_poster(-9.65 + 2.0, 1.8, -8.83, 1.0, 1.2, Color("f6f4ea"), "PHÁC ĐỒ CẤP CỨU", Color("c9231f"), 8)
	_tube_lamp(-9.65, H, -6.0, 1.2, false, 7.0)
	_box3("trim", Vector3(-10.4, 2.4, -3.0), Vector3(-8.8, 2.72, -2.96), Color("c9231f"))
	_label("PHÒNG CẤP CỨU", Vector3(-9.6, 2.56, -2.95), Vector3.BACK, 0.18, 1.45, Color.WHITE, 40.0, 5)


func _plant_pot(at: Vector3, k: float) -> void:
	_on(at, 0.0, func() -> void:
		_turned("wall", Vector3.ZERO, [[0.20 * k, 0.0], [0.30 * k, 0.16 * k], [0.34 * k, 0.40 * k], [0.38 * k, 0.44 * k], [0.34 * k, 0.46 * k], [0.0, 0.42 * k]], 12, Color("6d6a60"))
		for q in 18:
			var a := TAU * q / 18.0
			var o := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-o.z, 0, o.x) * 0.06 * k
			var h := (0.5 + 0.4 * float((q * 7) % 5) / 4.0) * k
			var b := Vector3(0, 0.42 * k, 0) + o * 0.06
			var m := b + o * 0.24 * k + Vector3.UP * h
			var t := b + o * 0.6 * k + Vector3.UP * (h * 0.8)
			var col := Color("47763a").darkened(0.12 * (q % 3))
			_quad("plain", b - side * 0.5, b + side * 0.5, m + side, m - side, (o * 0.4 + Vector3.UP).normalized(), col)
			_tri("plain", m - side, m + side, t, (o + Vector3.UP).normalized(), col.lightened(0.08)))


# ---------- dãy phía bắc đường nội bộ ----------

## Nhà chữ nhật nhiều tầng trong khung hiện tại: x ±w/2, z -dep..0; `side`, `back`: cột cửa sổ hai đầu và mặt sau.
func _shell(w: float, dep: float, floors: int, fh: float, y: float, st: Dictionary, front: Array, back: Array, left: Array, right: Array) -> void:
	var h := y + floors * fh
	if not front.is_empty():
		_elev(-w * 0.5, w * 0.5, y, floors, fh, front, st)
	_on(Vector3(0, 0, -dep), PI, _elev.bind(-w * 0.5, w * 0.5, y, floors, fh, back, st))
	_on(Vector3(w * 0.5, 0, -dep * 0.5), PI * 0.5, _elev.bind(-dep * 0.5, dep * 0.5, y, floors, fh, right, st))
	_on(Vector3(-w * 0.5, 0, -dep * 0.5), -PI * 0.5, _elev.bind(-dep * 0.5, dep * 0.5, y, floors, fh, left, st))
	var foot: Color = st.get("foot", Color("9f9c90"))
	for q: Array in [[-w * 0.5 - 0.05, w * 0.5 + 0.05, -0.08, 0.05], [-w * 0.5 - 0.05, w * 0.5 + 0.05, -dep - 0.05, -dep + 0.08], [-w * 0.5 - 0.05, -w * 0.5 + 0.08, -dep, 0.0], [w * 0.5 - 0.08, w * 0.5 + 0.05, -dep, 0.0]]:
		_box3("wall", Vector3(q[0], -1.7, q[2]), Vector3(q[1], y, q[3]), foot)
	for f in range(1, floors): # gờ sàn
		for q: Array in [[-w * 0.5 - 0.04, w * 0.5 + 0.04, -0.02, 0.06], [-w * 0.5 - 0.04, w * 0.5 + 0.04, -dep - 0.06, -dep + 0.02], [-w * 0.5 - 0.06, -w * 0.5 + 0.02, -dep, 0.0], [w * 0.5 - 0.02, w * 0.5 + 0.06, -dep, 0.0]]:
			if not (front.is_empty() and float(q[2]) > -0.05):
				_box3("trim", Vector3(q[0], y + fh * f - 0.14, q[2]), Vector3(q[1], y + fh * f, q[3]), (st.wall as Color).lightened(0.12))
	_hit3(Vector3(-w * 0.5, -1.2, -dep), Vector3(w * 0.5, h, 0.0))


## Lan can chữ X trắng (ảnh dãy nhà bên phải đường nội bộ).
func _x_rail(a: float, b: float, y: float, z: float, col: Color) -> void:
	for yy: float in [0.06, 0.86]:
		_box3("trim", Vector3(a, y + yy, z - 0.05), Vector3(b, y + yy + 0.1, z + 0.05), col)
	var n := maxi(1, roundi((b - a) / 0.8))
	for k in n:
		var x0 := lerpf(a, b, float(k) / n)
		var x1 := lerpf(a, b, float(k + 1) / n)
		_strut(Vector3(x0, y + 0.14, z), Vector3(x1, y + 0.88, z), 0.055, col)
		_strut(Vector3(x1, y + 0.14, z), Vector3(x0, y + 0.88, z), 0.055, col)
		_box3("trim", Vector3(x1 - 0.035, y + 0.1, z - 0.035), Vector3(x1 + 0.035, y + 0.9, z + 0.035), col)
	_solid(Vector3(a, y, z), Vector3(b, y, z), Vector3(b, y + 1.0, z), Vector3(a, y + 1.0, z))


## Hành lang trước nhà: sàn từng tầng, cột vuông, lan can chữ X, cửa phòng và cửa sổ trên tường lùi vào.
func _gallery(w: float, v: float, y: float, floors: int, fh: float, bays: int, wall: Color, titles: Array, open: Array = []) -> void:
	var white := Color("efeee6")
	var step := w / bays
	for f in floors + 1:
		var top := y + fh * f
		if f > 0:
			_box3("wall", Vector3(-w * 0.5, top - 0.28, -v), Vector3(w * 0.5, top, 0.0), white)
		if f < floors:
			_top_q("tile", -w * 0.5, w * 0.5, -v, 0.0, top + 0.012, Color("b9866c"))
	for f in floors:
		var lo := y + fh * f
		_on(Vector3(0, lo, -v), 0.0, func() -> void:
			var gaps := []
			for k in bays:
				gaps.append([-w * 0.5 + step * (k + 0.62) - 0.02, -w * 0.5 + step * (k + 0.62) + minf(1.4, step * 0.34), 0.95, 2.45])
			_holed("wall", -w * 0.5, w * 0.5, 0.0, fh - 0.28, 0.0, 1.0, gaps, wall, false)
			for k in bays:
				_win((float(gaps[k][0]) + float(gaps[k][1])) * 0.5, 0.95, float(gaps[k][1]) - float(gaps[k][0]), 1.5, 0.12, {"cols": 2, "frame": Color("6b4a35"), "reveal": wall, "lit": 0.5, "grille": true})
				var t: String = titles[(f * bays + k) % titles.size()] if not titles.is_empty() else ""
				_leaf_door(-w * 0.5 + step * (k + 0.28), 0.0, 1.15, 2.3, Color("7a4a34"), t))
		for k in bays + 1:
			var x := clampf(-w * 0.5 + step * k, -w * 0.5 + 0.17, w * 0.5 - 0.17)
			_box3("wall", Vector3(x - 0.17, lo, -0.36), Vector3(x + 0.17, lo + fh - 0.28, -0.02), white)
			if f == 0:
				_hit3(Vector3(x - 0.17, lo, -0.36), Vector3(x + 0.17, lo + fh, -0.02))
			if k < bays and not (f == 0 and open.has(k)):
				_x_rail(-w * 0.5 + step * k + 0.17, -w * 0.5 + step * (k + 1) - 0.17, lo, -0.18, white)


func _north_blocks() -> void:
	# nhà 118: hai tầng, hành lang rộng, mái tôn đỏ bốn dốc
	var w := _edge([-493.3, 874.4], [-469.1, 871.6], Y0)
	var wall := Color("ece2bd")
	var st := {"wall": wall, "sill": 0.95, "h": 1.5, "cols": 2, "lit": 0.4, "frame": Color("6b4a35"), "shade": Color("dcd6c2")}
	const P := 0.45
	const FH2 := 3.5
	_on(Vector3(0, 0, -2.2), 0.0, _shell.bind(w, 7.4, 2, FH2, P, st, [], [[-9.0, 1.3], [-5.0, 1.3], [-1.0, 0.8], [3.0, 1.3], [7.0, 1.3], [10.6, 0.8]], [[1.2, 1.2], [-1.6, 1.2]], [[1.2, 1.2], [-1.6, 1.2]]))
	_box3("wall", Vector3(-w * 0.5 - 0.05, -0.9, -2.25), Vector3(w * 0.5 + 0.05, P, 0.05), Color("b9b5a6"))
	_hit3(Vector3(-w * 0.5, -0.9, -2.25), Vector3(w * 0.5, P, 0.05))
	_gallery(w, 2.2, P, 2, FH2, 7, wall, ["KHOA NHI", "PHÒNG BỆNH 1", "PHÒNG BỆNH 2", "PHÒNG HÀNH CHÍNH", "PHÒNG KHÁM SẢN", "PHÒNG TIÊM", "PHÒNG BỆNH 3", "PHÒNG BỆNH 4", "PHÒNG BÁC SĨ", "PHÒNG ĐIỀU DƯỠNG", "PHÒNG BỆNH 5", "PHÒNG BỆNH 6"], [3])
	var eave := P + FH2 * 2.0
	_box3("wall", Vector3(-w * 0.5 - 0.45, eave, -10.05), Vector3(w * 0.5 + 0.45, eave + 0.22, 0.65), Color("dad5c4"))
	_box3("wall", Vector3(-w * 0.5 - 0.5, eave + 0.22, -10.1), Vector3(w * 0.5 + 0.5, eave + 0.5, 0.72), Color("cfc9b6"))
	_hip_roof("sheet", -w * 0.5 - 0.2, w * 0.5 + 0.2, -9.8, 0.4, eave + 0.52, 1.9, RED_SHEET)
	# hiên đón giữa nhà, hai bậc
	_box3("wall", Vector3(-3.0, P + 2.75, 0.0), Vector3(3.0, P + 3.0, 2.0), Color("e6e2d2"))
	for x: float in [-2.8, 2.8]:
		_box3("wall", Vector3(x - 0.14, 0, 1.7), Vector3(x + 0.14, P + 2.75, 1.98), Color("efeee6"))
		_hit3(Vector3(x - 0.14, 0, 1.7), Vector3(x + 0.14, 2.6, 1.98))
	_steps3(0.0, 1.75, 0.05, P, 3, Color("a65a4a"))
	_sign(0.0, P + 2.88, 2.0, 3.6, 0.22, "KHU ĐIỀU TRỊ NỘI TRÚ", Color("1f4f9a"), Color("f3f4f2"), 70.0)
	_tube_lamp(0.0, P + 2.75, 1.0, 0.9, false, 7.0)
	_unit_at(Vector3(-10.9, P + 4.2, 0.02), 0.0)
	# nhà 118b: thấp hơn, mái đỏ, sảnh có mái bằng
	w = _edge([-512.2, 873.9], [-493.6, 871.8], Y0)
	var st2 := {"wall": Color("eee6c8"), "sill": 0.95, "h": 1.45, "cols": 3, "lit": 0.45, "frame": Color("3b5a7a"), "deep": 0.12}
	_shell(w, 6.0, 2, 3.2, 0.3, st2.merged({"skip": {"0:2": true}}), [[-7.4, 1.7], [-3.9, 1.7], [0.0, 1.6], [3.9, 1.7], [7.4, 1.7]], [[-6.5, 1.3], [-2.0, 1.3], [2.0, 1.3], [6.5, 1.3]], [[0.0, 1.2]], [[0.0, 1.2]])
	_box3("wall", Vector3(-w * 0.5 - 0.35, 6.7, -6.35), Vector3(w * 0.5 + 0.35, 7.0, 0.4), Color("dad5c4"))
	_hip_roof("sheet", -w * 0.5 - 0.2, w * 0.5 + 0.2, -6.2, 0.25, 7.02, 1.5, RED_SHEET.lightened(0.05))
	_on(Vector3(0, 0.3, 0), 0.0, _leaf_door.bind(0.0, 0.0, 1.7, 2.35, Color("4a6a86"), "KHOA Y HỌC CỔ TRUYỀN"))
	_box3("wall", Vector3(-2.2, 3.15, 0.0), Vector3(2.2, 3.4, 1.7), Color("e6e2d2"))
	for x: float in [-2.0, 2.0]:
		_strut(Vector3(x, 0, 1.55), Vector3(x, 3.15, 1.55), 0.14, Color("efeee6"))
		_hit3(Vector3(x - 0.08, 0, 1.47), Vector3(x + 0.08, 2.6, 1.63))
	_steps3(0.0, 1.8, 0.0, 0.3, 2, Color("a65a4a"))


## Bậc thềm nhỏ trước cửa: rộng ±w, từ z0, cao h, n bậc.
func _steps3(x: float, w: float, z0: float, h: float, n: int, col: Color) -> void:
	for k in n:
		_box3("tile", Vector3(x - w, -0.4, z0), Vector3(x + w, h * (n - k) / n, z0 + 0.32 * (k + 1)), col)
	_solid(Vector3(x - w, h, z0 - 0.02), Vector3(x + w, h, z0 - 0.02), Vector3(x + w, 0.0, z0 + 0.32 * n + 0.15), Vector3(x - w, 0.0, z0 + 0.32 * n + 0.15))


# ---------- nhà cạnh cổng và nhà vàng ----------

func _east_blocks() -> void:
	# nhà 117: một tầng trắng, mái tôn đỏ hai dốc chạy bắc nam, hiên cột ở đầu bắc
	var w := _edge([-458.3, 860.7], [-470.5, 861.4], Y0)
	var white := Color("efece0")
	var st := {"wall": white, "sill": 1.0, "h": 1.6, "cols": 2, "lit": 0.5, "frame": Color("7a5a45"), "grille": true, "deep": 0.12}
	const P := 0.45
	const V := 3.4
	const H := 3.9
	_on(Vector3(0, 0, -V), 0.0, _shell.bind(w, 14.6, 1, H, P, st, [[-3.9, 1.6], [3.9, 1.6]], [[-3.0, 1.5], [3.0, 1.5]], [[-5.0, 1.5], [-1.7, 1.5], [1.7, 1.5], [5.0, 1.5]], [[-5.0, 1.5], [-1.7, 1.5], [1.7, 1.5], [5.0, 1.5]]))
	_on(Vector3(0, P, -V), 0.0, _leaf_door.bind(0.0, 0.0, 1.8, 2.5, Color("8a6a50"), "PHÒNG TIẾP ĐÓN"))
	_box3("tile", Vector3(-w * 0.5, -0.9, -V), Vector3(w * 0.5, P, 0.0), Color("a9584a"))
	_hit3(Vector3(-w * 0.5, -0.9, -V), Vector3(w * 0.5, P, 0.0))
	for k in 2:
		_box3("tile", Vector3(-w * 0.5 + 0.3, -0.4, 0.0), Vector3(w * 0.5 - 0.3, P * (2 - k) / 3.0, 0.34 * (k + 1)), Color("a9584a"))
	_solid(Vector3(-w * 0.5 + 0.3, P, 0.0), Vector3(w * 0.5 - 0.3, P, 0.0), Vector3(w * 0.5 - 0.3, 0.0, 0.95), Vector3(-w * 0.5 + 0.3, 0.0, 0.95))
	for x: float in [-5.8, -2.1, 2.1, 5.8]:
		_box3("wall", Vector3(x - 0.2, P, -0.45), Vector3(x + 0.2, P + H - 0.3, -0.05), white)
		_hit3(Vector3(x - 0.2, P, -0.45), Vector3(x + 0.2, P + H - 0.3, -0.05))
	# mái hiên bê tông, diềm trước nhô chóp thấp (ảnh cổng)
	_box3("wall", Vector3(-w * 0.5 - 0.7, P + H - 0.3, -V - 0.1), Vector3(w * 0.5 + 0.7, P + H, 0.9), Color("e4e0d2"))
	for s: float in [-1.0, 1.0]:
		var a := s * (w * 0.5 + 0.7)
		_quad("plaster", Vector3(a, P + H, 0.9), Vector3(0, P + H, 0.9), Vector3(0, P + H + 1.05, 0.9), Vector3(a, P + H + 0.32, 0.9), Vector3.BACK, Color("dcd6c4"))
		_quad("plaster", Vector3(a, P + H, 0.72), Vector3(0, P + H, 0.72), Vector3(0, P + H + 1.05, 0.72), Vector3(a, P + H + 0.32, 0.72), Vector3.FORWARD, Color("cfc9b6"))
		_quad("wall", Vector3(a, P + H + 0.32, 0.68), Vector3(0, P + H + 1.05, 0.68), Vector3(0, P + H + 1.05, 0.96), Vector3(a, P + H + 0.32, 0.96), Vector3(-s * 0.12, 1, 0).normalized(), Color("a9a596"))
	_on(Vector3(0, 0, -9.0), PI * 0.5, func() -> void: # mái tôn đỏ, sống mái theo hướng bắc nam
		_gable_roof("sheet", -9.4, 9.2, -w * 0.5 - 0.5, w * 0.5 + 0.5, P + H + 0.05, 2.1, Color("8c4444"), white, 0.5))
	_box3("wall", Vector3(-w * 0.5 - 0.55, P + H - 0.05, -18.3), Vector3(-w * 0.5 - 0.35, P + H + 0.3, 0.0), Color("cfc9b6"))
	_box3("wall", Vector3(w * 0.5 + 0.0, P + H - 0.05, -18.3), Vector3(w * 0.5 + 0.2, P + H + 0.3, 0.0), Color("cfc9b6"))
	_tube_lamp(0.0, P + H - 0.3, -1.6, 1.2, false, 8.0)
	_on(Vector3(3.3, P, -V + 0.4), 0.0, _seats.bind(0.0, 0.0, 4, 1.0, ["1f6fb0"]))
	# nhà 116: ba tầng vàng, mái đỏ, ban công giữa mặt đông
	w = _edge([-471.1, 821.6], [-466.8, 840.1], YM)
	var yellow := Color("e8cf86")
	var sy := {"wall": yellow, "sill": 0.95, "h": 1.55, "cols": 2, "lit": 0.45, "frame": Color("33507a"), "ledge": Color("f3ead0"), "shade": Color("b9b3a2"), "deep": 0.12}
	_shell(w, 14.0, 3, 3.15, 0.2, sy.merged({"skip": {"1:1": true}}), [[-6.2, 1.15], [0.0, 1.15], [6.2, 1.15]], [[-6.4, 1.2], [-2.2, 1.2], [2.2, 1.2], [6.4, 1.2]], [[-4.4, 1.2], [0.0, 1.2], [4.4, 1.2]], [[-4.4, 1.2], [0.0, 1.2], [4.4, 1.2]])
	const T := 0.2 + 3.15 * 3.0
	for s: float in [-1.0, 1.0]: # nẹp góc trắng kẻ mạch
		for k in 12:
			_box3("trim", Vector3(s * (w * 0.5 - 0.35) - 0.38, 0.25 + 0.79 * k, 0.0), Vector3(s * (w * 0.5 - 0.35) + 0.38, 0.95 + 0.79 * k, 0.05), Color("f1ebd6"))
	_on(Vector3(0, 0.2 + 3.15, 0), 0.0, func() -> void:
		_leaf_door(0.0, 0.0, 1.1, 2.3, Color("33507a"))
		_box3("wall", Vector3(-1.3, -0.18, 0.0), Vector3(1.3, 0.0, 1.0), Color("e9dcb4"))
		_balusters(-1.3, 1.3, 0.0, 0.94, Color("d9bd8a"))
		for s: float in [-1.0, 1.0]:
			_box3("wall", Vector3(s * 1.24 - 0.08, 0.0, 0.0), Vector3(s * 1.24 + 0.08, 0.98, 0.95), Color("d9bd8a")))
	_box3("wall", Vector3(-w * 0.5 - 0.6, T, -14.6), Vector3(w * 0.5 + 0.6, T + 0.28, 0.6), Color("efe6c8"))
	_box3("wall", Vector3(-w * 0.5 - 0.7, T + 0.28, -14.7), Vector3(w * 0.5 + 0.7, T + 0.5, 0.7), Color("f5efda"))
	_hip_roof("sheet", -w * 0.5 - 0.5, w * 0.5 + 0.5, -14.5, 0.5, T + 0.52, 2.5, Color("964e47"))
	# nhà nhỏ một tầng bên vườn
	w = _edge([-485.1, 843.4], [-484.3, 848.6], Y0)
	_shell(w, 8.0, 1, 3.3, 0.15, {"wall": Color("e9e3cc"), "sill": 0.95, "h": 1.4, "cols": 2, "lit": 0.5, "frame": Color("4a6a86")}, [[-1.4, 1.2]], [[0.0, 1.2]], [[-2.0, 1.2], [2.0, 1.2]], [[-2.6, 1.2], [2.6, 1.2]])
	_on(Vector3(1.1, 0.15, 0), 0.0, _leaf_door.bind(0.0, 0.0, 0.95, 2.2, Color("6f4a30"), "NHÀ KHO"))
	_box3("wall", Vector3(-w * 0.5 - 0.4, 3.45, -8.4), Vector3(w * 0.5 + 0.4, 3.62, 0.4), Color("c9c4b4"))
	_gable_roof("sheet", -w * 0.5 - 0.3, w * 0.5 + 0.3, -8.3, 0.3, 3.64, 0.9, Color("c9ccca"), Color("e9e3cc"), 0.3)


# ---------- dãy tây và dãy nam ----------

func _south_blocks() -> void:
	var cream := Color("ece6d2")
	# nhà 115: ba tầng dài 41 m quay ra vườn, giữa là ô cầu thang kính, mái đỏ sau tường chắn mái
	var w := _edge([-480.7, 815.5], [-520.5, 823.9], YU)
	var st := {"wall": cream, "sill": 0.85, "h": 1.75, "cols": 3, "lit": 0.45, "frame": Color("4a4f50"), "deep": 0.14, "grille": true}
	const FH3 := 3.5
	const T := 0.3 + FH3 * 3.0
	var hw := w * 0.5
	for s: float in [-1.0, 1.0]: # hai đầu nhà nhô ra
		var c := s * (hw - 3.6)
		_on(Vector3(c, 0, 0), 0.0, _elev.bind(-3.6, 3.6, 0.3, 3, FH3, [[-1.75, 2.5], [1.75, 2.5]], st.merged({"frame": Color("2f5fae") if s > 0 else st.frame}, true)))
		_on(Vector3(c - s * 3.6, 0, -2.3), -PI * 0.5 * s, _elev.bind(-2.3, 2.3, 0.3, 3, FH3, [[0.0, 0.9]], st))
		_on(Vector3(s * hw, 0, -6.2), PI * 0.5 * s, _elev.bind(-6.2, 6.2, 0.3, 3, FH3, [[-3.6, 1.2], [0.0, 1.2], [3.6, 1.2]], st))
	_on(Vector3(0, 0, -4.6), 0.0, func() -> void:
		var m := hw - 7.2
		var xs := []
		for x: float in [-10.6, -7.6, 7.6, 10.6]:
			xs.append([x, 2.5])
		for x: float in [-4.7, -3.0, 3.0, 4.7]:
			xs.append([x, 0.6, 1.0, 1.4])
		_elev(-m, m, 0.3, 3, FH3, xs, st.merged({"skip": {"0:1": true, "0:2": true}}))
		# ô cầu thang kính cao suốt ba tầng, nhô nhẹ
		_box3("wall", Vector3(-1.95, -0.9, 0.0), Vector3(1.95, T + 1.5, 0.5), cream.lightened(0.05))
		_face_q("trim", -1.55, 1.55, 3.4, T + 0.3, 0.51, Color("5a6163"))
		for r in 9:
			for k in 4:
				_face_q("pane", -1.5 + 0.76 * k, -0.8 + 0.76 * k, 3.45 + 0.82 * r, 4.2 + 0.82 * r, 0.52, Color.BLACK if (r * 3 + k) % 4 else Color("c9d6d2").darkened(0.3))
		_on(Vector3(0, 0.3, 0.5), 0.0, _leaf_door.bind(0.0, 0.0, 2.2, 2.5, Color("6b7479"), "KHU NHÀ B"))
		_box3("wall", Vector3(-2.6, 3.0, 0.5), Vector3(2.6, 3.2, 2.4), Color("e4e0d2"))
		for x: float in [-2.4, 2.4]:
			_strut(Vector3(x, 0, 2.2), Vector3(x, 3.0, 2.2), 0.2, cream)
			_hit3(Vector3(x - 0.1, 0, 2.1), Vector3(x + 0.1, 2.6, 2.3))
		_steps3(0.0, 1.6, 0.5, 0.3, 2, Color("a65a4a"))
		for x: float in [-7.6, 7.6]:
			_on(Vector3(x, 0.3, 0), 0.0, _leaf_door.bind(0.0, 0.0, 1.4, 2.3, Color("6f4a30"), "KHOA TRUYỀN NHIỄM" if x < 0 else "KHOA DƯỢC"))
			_steps3(x, 1.0, 0.0, 0.3, 2, Color("a9a69d")))
	_on(Vector3(0, 0, -12.4), PI, func() -> void:
		var xs := []
		for k in 11:
			xs.append([-18.0 + 3.6 * k, 1.3])
		_elev(-hw, hw, 0.3, 3, FH3, xs, st.merged({"shade": Color("d6d1c0")}))
		for f in 3: # ban công trắng phía nam (dải trắng trên ảnh vệ tinh)
			_box3("wall", Vector3(-hw, 0.3 + FH3 * (f + 1) - 0.2, 0.0), Vector3(hw, 0.3 + FH3 * (f + 1), 1.3), Color("e4e0d2")))
	_box3("wall", Vector3(-hw - 0.05, -1.4, -12.45), Vector3(hw + 0.05, 0.3, -4.55), Color("a9a598"))
	for s: float in [-1.0, 1.0]:
		_box3("wall", Vector3(minf(s * (hw - 7.25), s * (hw + 0.05)), -1.4, -4.6), Vector3(maxf(s * (hw - 7.25), s * (hw + 0.05)), 0.3, 0.05), Color("a9a598"))
		_hit3(Vector3(minf(s * (hw - 7.2), s * hw), -1.4, -4.6), Vector3(maxf(s * (hw - 7.2), s * hw), T, 0.0))
	_hit3(Vector3(-hw, -1.4, -12.4), Vector3(hw, T, -4.6))
	for e: Array in [[-hw, 0.0, -hw + 7.2, 0.0], [hw - 7.2, 0.0, hw, 0.0], [-hw + 7.2, 0.0, -hw + 7.2, -4.6], [hw - 7.2, 0.0, hw - 7.2, -4.6], [-hw + 7.2, -4.6, hw - 7.2, -4.6], [-hw, 0.0, -hw, -12.4], [hw, 0.0, hw, -12.4], [-hw, -12.4, hw, -12.4]]:
		var a := Vector3(e[0], T, e[1])
		var b := Vector3(e[2], T, e[3])
		_bar("plaster", a, b, 0.22, 0.95, cream)
		_bar("wall", a + Vector3.UP * 0.95, b + Vector3.UP * 0.95, 0.36, 0.09, Color("b9b3a2"))
	_top_q("concrete", -hw, hw, -12.4, -4.6, T + 0.03, Color("98958a"))
	for s: float in [-1.0, 1.0]:
		_top_q("concrete", minf(s * (hw - 7.2), s * hw), maxf(s * (hw - 7.2), s * hw), -4.6, 0.0, T + 0.03, Color("98958a"))
		var a := minf(s * (hw - 6.9), s * (hw - 0.4))
		var b := maxf(s * (hw - 6.9), s * (hw - 0.4))
		_on(Vector3((a + b) * 0.5, 0, -4.6), PI * 0.5, _gable_roof.bind("sheet", -4.2, 6.0, a - (a + b) * 0.5, b - (a + b) * 0.5, T + 0.5, 1.3, RED_SHEET, cream, 0.2))
	_gable_roof("sheet", -hw + 0.4, hw - 0.4, -12.0, -5.6, T + 0.55, 1.35, RED_SHEET, cream, 0.2)
	_box3("wall", Vector3(-2.3, T, -5.8), Vector3(2.3, T + 1.75, -4.1), cream)
	_box3("wall", Vector3(-3.4, T + 1.75, -6.2), Vector3(3.4, T + 1.95, -3.7), Color("cfc9b6"))
	_tank_here(Vector3(-5.2, T + 0.03, -5.0))
	# nhà 121: hai tầng, mái tôn nâu đỏ thấp
	w = _edge([-532.8, 810.2], [-528.5, 829.5], YU)
	_shell(w, 13.4, 2, 3.5, 0.3, {"wall": Color("e6dfc8"), "sill": 0.95, "h": 1.5, "cols": 2, "lit": 0.4, "frame": Color("5a5f60"), "shade": Color("cfc9b6")}, [[-7.6, 1.4], [-3.8, 1.4], [0.2, 1.4], [3.8, 1.4], [7.6, 1.4]], [[-6.4, 1.2], [0.0, 1.2], [6.4, 1.2]], [[-3.0, 1.2], [3.0, 1.2]], [[-3.0, 1.2], [3.0, 1.2]])
	_on(Vector3(-5.7, 0.3, 0), 0.0, _leaf_door.bind(0.0, 0.0, 1.3, 2.25, Color("6f4a30"), "NHÀ GIẶT"))
	_box3("wall", Vector3(-w * 0.5 - 0.4, 7.3, -13.8), Vector3(w * 0.5 + 0.4, 7.55, 0.4), Color("cfc9b6"))
	_on(Vector3(0, 0, -6.7), PI * 0.5, _gable_roof.bind("sheet", -6.9, 6.9, -w * 0.5 - 0.3, w * 0.5 + 0.3, 7.57, 1.1, Color("6b3a30"), Color("e6dfc8"), 0.3))
	_box3("steel", Vector3(3.0, 7.9, -6.4), Vector3(7.0, 8.7, -3.0), Color("8f938f")) # ô thông gió trên mái
	# nhà 120: chữ L hai tầng, mái tôn xanh rêu; cánh dài có hành lang phía vườn
	w = _edge([-531.4, 832.3], [-525.4, 864.7], Y0)
	var wall := Color("ebe3c6")
	var sg := {"wall": wall, "sill": 0.95, "h": 1.5, "cols": 2, "lit": 0.4, "frame": Color("6b4a35")}
	_on(Vector3(0, 0, -2.0), 0.0, _shell.bind(w, 8.7, 2, 3.5, 0.45, sg, [], [[-13.0, 1.2], [-8.7, 1.2], [-4.4, 1.2], [0.0, 1.2], [4.4, 1.2], [8.7, 1.2], [13.0, 1.2]], [[-1.6, 1.2], [1.8, 1.2]], [[-1.6, 1.2], [1.8, 1.2]]))
	_box3("wall", Vector3(-w * 0.5 - 0.05, -0.9, -2.05), Vector3(w * 0.5 + 0.05, 0.45, 0.05), Color("b9b5a6"))
	_hit3(Vector3(-w * 0.5, -0.9, -2.05), Vector3(w * 0.5, 0.45, 0.05))
	_gallery(w, 2.0, 0.45, 2, 3.5, 8, wall, ["PHÒNG BỆNH 11", "PHÒNG BỆNH 12", "PHÒNG BỆNH 13", "PHÒNG TRỰC", "PHÒNG BỆNH 14", "PHÒNG THỦ THUẬT", "PHÒNG BỆNH 15", "PHÒNG BỆNH 16"], [2, 5])
	for k: int in [2, 5]:
		_steps3(-w * 0.5 + w / 8.0 * (k + 0.5), 1.5, 0.05, 0.45, 3, Color("a65a4a"))
	_box3("wall", Vector3(-w * 0.5 - 0.35, 7.45, -11.05), Vector3(w * 0.5 + 0.35, 7.75, 0.4), Color("dad5c4"))
	_gable_roof("sheet", -w * 0.5 - 0.3, w * 0.5 + 0.3, -11.0, 0.35, 7.77, 1.4, TEAL_SHEET, wall, 0.3)
	# cánh bắc: đầu hồi quay ra đường nội bộ, góc tầng 2 là ban công mở
	w = _edge([-520.1, 863.7], [-518.8, 872.0], Y0)
	_shell(w, 26.0, 2, 3.5, 0.3, sg.merged({"skip": {"1:1": true, "0:1": true}}), [[-1.9, 1.5], [2.0, 1.5]], [[-2.0, 1.2], [2.0, 1.2]], [[-10.0, 1.2], [-6.0, 1.2]], [[-10.0, 1.2], [-6.0, 1.2], [-2.0, 1.2], [2.0, 1.2], [6.0, 1.2], [10.0, 1.2]])
	_on(Vector3(2.0, 0.3, 0), 0.0, _leaf_door.bind(0.0, 0.0, 1.5, 2.35, Color("6f4a30"), "KHOA XÉT NGHIỆM"))
	_on(Vector3(2.0, 3.8, 0), 0.0, func() -> void:
		_leaf_door(0.0, 0.0, 1.3, 2.3, Color("6f4a30"))
		_box3("wall", Vector3(-1.9, -0.2, 0.0), Vector3(1.9, 0.0, 1.4), Color("dfd8c2"))
		_balusters(-1.9, 1.9, 0.0, 1.32, Color("efe7c9")))
	_steps3(2.0, 1.3, 0.0, 0.3, 2, Color("a65a4a"))
	_box3("wall", Vector3(-w * 0.5 - 0.35, 7.3, -26.4), Vector3(w * 0.5 + 0.35, 7.6, 0.4), Color("dad5c4"))
	_on(Vector3(0, 0, -13.0), PI * 0.5, _gable_roof.bind("sheet", -13.3, 13.3, -w * 0.5 - 0.3, w * 0.5 + 0.3, 7.62, 1.2, TEAL_SHEET, wall, 0.3))
	# nhà mái đỏ nhỏ giữa hai dãy
	w = _edge([-511.4, 864.2], [-517.0, 864.9], Y0)
	_shell(w, 10.6, 1, 3.4, 0.2, {"wall": Color("efe9d4"), "sill": 0.95, "h": 1.4, "cols": 2, "lit": 0.6, "frame": Color("4a6a86")}, [[-1.4, 1.2]], [[0.0, 1.2]], [[-2.6, 1.2], [2.6, 1.2]], [[-2.6, 1.2], [2.6, 1.2]])
	_on(Vector3(1.3, 0.2, 0), 0.0, _leaf_door.bind(0.0, 0.0, 1.0, 2.2, Color("6f4a30"), "NHÀ THUỐC"))
	_on(Vector3(0, 0, -5.3), PI * 0.5, _gable_roof.bind("sheet", -5.7, 5.7, -w * 0.5 - 0.35, w * 0.5 + 0.35, 3.6, 1.1, RED_SHEET, Color("efe9d4"), 0.35))


func _tank_here(at: Vector3) -> void:
	_on(at, 0.0, func() -> void:
		_box3("concrete", Vector3(-0.8, 0, -0.6), Vector3(0.8, 0.4, 0.6), Color("a9a69d"))
		_turned("steel", Vector3.ZERO, [[0.0, 0.4], [0.62, 0.4], [0.66, 0.5], [0.66, 1.8], [0.55, 1.95], [0.2, 2.02], [0.0, 2.05]], 14, Color("3f6fc0")))


# ---------- cổng, biển, hàng rào ----------

func _gate_front() -> void:
	var y := _h(Vector2(-453.4, -865.0))
	var stone := Color("6a2624")
	for q: Array in [[-453.8, 862.6], [-453.2, 867.2], [-453.0, 869.3]]: # trụ sơn đỏ sẫm, má xi măng, mũ chóp nhỏ
		_front(Vector2(q[0], q[1]), Vector2(0.996, 0.09), y)
		_box3("plaster", Vector3(-0.26, -0.6, -0.3), Vector3(0.26, 2.45, 0.28), Color("9a978c"))
		_face_q("trim", -0.2, 0.2, 0.0, 2.45, 0.285, stone)
		_box3("trim", Vector3(-0.2, 0.0, 0.28), Vector3(0.2, 2.45, 0.29), stone)
		_box3("wall", Vector3(-0.3, 2.45, -0.34), Vector3(0.3, 2.52, 0.32), Color("8b887d"))
		for e: float in [-1.0, 1.0]:
			_strut(Vector3(e * 0.16, 2.5, 0.0), Vector3(e * 0.16, 3.0, 0.0), 0.07, Color("8f8c80"))
			_quad("wall", Vector3(0, 3.14, -0.4), Vector3(0, 3.14, 0.4), Vector3(e * 0.42, 2.82, 0.4), Vector3(e * 0.42, 2.82, -0.4), Vector3(e * 0.6, 0.8, 0).normalized(), Color("77756b"))
			_quad("wall", Vector3(0, 3.08, -0.4), Vector3(0, 3.08, 0.4), Vector3(e * 0.42, 2.76, 0.4), Vector3(e * 0.42, 2.76, -0.4), Vector3(-e * 0.6, -0.8, 0).normalized(), Color("65635a"))
		for e: float in [-0.38, 0.38]:
			_tri("wall", Vector3(-0.4, 2.78, e), Vector3(0.4, 2.78, e), Vector3(0, 3.1, e), Vector3(0, 0, signf(e)), Color("8b887d"))
		_hit3(Vector3(-0.26, -0.6, -0.3), Vector3(0.26, 3.0, 0.28))
	# cánh cổng sắt mở vào trong, vòm trên
	for q: Array in [[-453.8, 862.9, Vector2(-0.84, 0.54), 1.95], [-453.2, 866.9, Vector2(-0.92, -0.38), 1.95], [-453.2, 867.5, Vector2(-1.0, 0.5), 1.35]]:
		_iron_leaf(Vector2(q[0], -float(q[1])), Vector2((q[2] as Vector2).x, -(q[2] as Vector2).y).normalized(), q[3], y)
	# biển tên bệnh viện trên hai cột thép
	_front(Vector2(-452.95, 865.95), Vector2(0.997, 0.08), y)
	for x: float in [-3.55, 3.55]:
		_tube(Vector3(x, -0.3, 0.0), Vector3(x, 5.2, 0.0), 0.06, 0.06, Color("9aa1a4"), "steel", 10)
		_solid(Vector3(x - 0.06, 0, 0), Vector3(x + 0.06, 0, 0), Vector3(x + 0.06, 2.4, 0), Vector3(x - 0.06, 2.4, 0))
	_box3("trim", Vector3(-3.7, 4.35, -0.06), Vector3(3.7, 5.55, 0.08), Color("eef0f1"))
	for e: Array in [[-3.72, -3.66, 4.33, 5.57], [3.66, 3.72, 4.33, 5.57]]:
		_box3("steel", Vector3(e[0], e[2], -0.07), Vector3(e[1], e[3], 0.09), Color("9aa1a4"))
	for yy: float in [4.33, 5.53]:
		_box3("steel", Vector3(-3.72, yy, -0.07), Vector3(3.72, yy + 0.05, 0.09), Color("9aa1a4"))
	_label("SỞ Y TẾ HẢI PHÒNG", Vector3(0, 5.36, 0.10), Vector3.BACK, 0.19, 2.7, Color("26407a"), 120.0, 2)
	_label("BỆNH VIỆN ĐA KHOA CÁT BÀ", Vector3(0, 5.02, 0.10), Vector3.BACK, 0.42, 6.9, Color("cf1f1f"), 260.0, 8)
	_label("CAT BA GENERAL HOSPITAL", Vector3(-0.35, 4.67, 0.10), Vector3.BACK, 0.19, 3.7, Color("26407a"), 120.0, 2)
	_label("SỐ 123 PHỐ HÀ SEN, CÁT BÀ", Vector3(-2.35, 4.46, 0.10), Vector3.BACK, 0.10, 2.3, Color("333a44"), 60.0, 1)
	_label("ĐIỆN THOẠI: 0225 3888 239", Vector3(2.4, 4.46, 0.10), Vector3.BACK, 0.10, 2.2, Color("333a44"), 60.0, 1)
	_label("BỆNH VIỆN ĐA KHOA CÁT BÀ", Vector3(0, 4.95, -0.08), Vector3.FORWARD, 0.36, 6.4, Color("b9bdc0"), 60.0, 2)
	_pennants([-3.5, -2.35, -1.2, 0.0, 1.2, 2.4, 3.5], 5.55, 0.0, ["f08a2c", "6a3f9e", "3fb54a", "vn", "ef8fc0", "f2d21f", "e0301e"], 1.15)
	# biển số nhà 123 trên trụ trái
	_front(Vector2(-453.8, 862.6), Vector2(0.996, 0.09), y)
	_box3("trim", Vector3(-0.17, 1.95, 0.29), Vector3(0.17, 2.15, 0.305), Color("1f4fae"))
	_label("123", Vector3(0, 2.05, 0.315), Vector3.BACK, 0.13, 0.3, Color.WHITE, 40.0, 2)
	_xf = Transform3D.IDENTITY
	# tường rào: từ trụ trái dọc ngõ phía đông, từ trụ phải lên phía bắc
	var iron := Color("2a2e30")
	_yard_fence([[-453.9, 862.1], [-455.0, 858.6], [-456.1, 846.6], [-465.9, 825.2], [-471.0, 817.6], [-480.4, 801.5]], 0.75, 1.75, Color("b3ae9d"), Color("a39e8e"), iron, "plaster", 0.9)
	_yard_fence([[-452.9, 869.8], [-455.1, 879.0], [-464.4, 880.7], [-467.8, 881.0]], 0.75, 1.75, Color("b3ae9d"), Color("a39e8e"), iron, "plaster", 0.9)
	_yard_fence([[-512.8, 879.6], [-518.4, 873.0]], 1.9, 1.9, Color("cfc9b6"), Color("b9b3a2"), iron, "plaster", 0.9)
	# cột điện nhiều dây bên phải cổng (ảnh cổng)
	var top := _pole(Vector2(-450.3, -871.0), Vector2(1, 0), 8.4)
	for k in 9:
		var to := Vector3(-439.0 + 1.3 * (k % 4), y + 7.0 + 0.35 * (k % 3), -(884.0 - 2.6 * k)) if k < 5 else Vector3(-456.5 - 2.0 * (k - 5), y + 6.3 + 0.3 * (k % 2), -(860.0 - 1.4 * (k - 5)))
		_wire(top + Vector3(0, -0.2 - 0.12 * k, 0), to, 0.55 + 0.12 * (k % 4), 0.02 + 0.006 * (k % 3))


func _wire(a: Vector3, b: Vector3, sag: float, w: float) -> void:
	var prev := a
	for k in range(1, 11):
		var t := k / 10.0
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		_strut(prev, p, w, Color("1e2022"))
		prev = p


func _iron_leaf(p: Vector2, d: Vector2, w: float, y: float) -> void:
	var iron := Color("202427")
	var at := func(t: float, h: float) -> Vector3: return Vector3(p.x + d.x * w * t, y + h, p.y + d.y * w * t)
	var arch := func(t: float) -> float: return 1.75 + 0.3 * t * (2.0 - t)
	for h: float in [0.12, 0.62, 1.45]:
		_strut(at.call(0.0, h), at.call(1.0, h), 0.045, iron)
	for k in 9:
		var t := k / 8.0
		_strut(at.call(t, 0.12), at.call(t, arch.call(t)), 0.05 if k % 8 == 0 else 0.026, iron)
		if k < 8:
			_strut(at.call(t, arch.call(t)), at.call(t + 0.125, arch.call(t + 0.125)), 0.045, iron)
			_strut(at.call(t + 0.0625, 0.12), at.call(t + 0.0625, 0.62), 0.02, iron)
	_solid(at.call(0.0, 0.0), at.call(1.0, 0.0), at.call(1.0, 2.0), at.call(0.0, 2.0))


# ---------- sân, đường nội bộ, vườn ----------

func _yards() -> void:
	# đường nội bộ bê tông đổ tấm, khe giữa, nắp cống; hè gạch đỏ phía bắc
	var road := Color("8f8d84")
	_drape("concrete", [[-449.6, 862.6], [-449.4, 868.9], [-453.0, 869.1], [-455.6, 878.6], [-464.6, 880.2], [-468.0, 879.8], [-469.0, 871.0], [-469.4, 869.3], [-493.6, 872.1], [-493.7, 871.2], [-512.3, 873.2], [-518.6, 872.0], [-519.9, 863.9], [-517.4, 864.6], [-511.4, 864.0], [-508.2, 866.4], [-471.2, 863.4], [-470.4, 861.6], [-458.2, 860.9], [-454.2, 861.4]], 0.028, road, 0.07)
	_drape("concrete", [[-508.8, 855.6], [-472.4, 852.6], [-471.8, 844.0], [-484.0, 843.2], [-484.2, 849.0], [-493.2, 850.2], [-493.8, 844.2], [-525.4, 844.2], [-529.0, 842.0], [-525.8, 862.0], [-517.6, 863.6], [-517.0, 854.0], [-511.2, 853.4], [-508.9, 856.0]], 0.028, Color("a8a598"), 0.08)
	_drape("tile", [[-469.1, 871.5], [-493.3, 874.3], [-493.6, 872.1], [-469.4, 869.3]], 0.10, PINK_BRICK, 0.10)
	_drape("tile", [[-493.6, 871.7], [-512.2, 873.8], [-512.3, 872.8], [-493.7, 870.7]], 0.10, PINK_BRICK, 0.10)
	for e: Array in [[[-469.4, 869.25], [-493.6, 872.05]], [[-493.7, 870.65], [-512.3, 872.75]]]: # bó vỉa, rãnh thoát nước
		var a := _g(e[0])
		var b := _g(e[1])
		_block("concrete", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b), 0.16, Y0 - 0.2, Y0 + 0.13, Color("a19e94"))
		_strip("concrete", [[e[0][0], float(e[0][1]) - 0.28], [e[1][0], float(e[1][1]) - 0.28]], 0.3, 0.036, Color("5c5a53"))
	_strip("concrete", [[-454.0, 866.0], [-470.0, 866.7], [-518.0, 869.6]], 0.035, 0.034, Color("55534c")) # khe dọc
	for k in 11: # khe ngang
		var x := -458.0 - 5.6 * k
		_strip("concrete", [[x, 863.0 + 0.1 * k * 0.8], [x - 0.35, 869.1 + 0.25 * maxf(0.0, k - 2.0)]], 0.03, 0.034, Color("55534c"))
	for q: Array in [[-463.0, 867.6], [-478.6, 868.6], [-499.0, 868.8]]: # nắp ga gang
		_drape("steel", [[q[0] - 0.55, q[1] - 0.45], [q[0] + 0.55, q[1] - 0.45], [q[0] + 0.55, q[1] + 0.45], [q[0] - 0.55, q[1] + 0.45]], 0.038, Color("4d4f50"))
	# mảng sân sau trên cao
	_drape("concrete", [[-528.0, 831.0], [-487.5, 822.2], [-481.0, 820.9], [-480.6, 815.7], [-487.6, 817.2], [-488.5, 812.8], [-514.3, 818.1], [-513.4, 822.6], [-520.4, 824.1], [-523.0, 812.2], [-528.4, 813.4], [-524.8, 829.0]], 0.028, Color("a8a598"), 0.08)
	_drape("concrete", [[-485.6, 824.6], [-471.2, 821.2], [-468.6, 819.6], [-486.6, 823.4]], 0.028, Color("a8a598"), 0.08)
	# lối đi trong vườn
	_drape("tile", [[-500.7, 840.7], [-498.1, 840.7], [-497.8, 826.8], [-500.4, 827.4]], 0.03, PINK_BRICK, 0.10)
	_drape("concrete", [[-486.4, 838.6], [-482.2, 837.9], [-484.6, 832.0], [-488.2, 824.4], [-489.6, 824.6], [-487.0, 832.4], [-488.0, 838.0]], 0.03, Color("a8a598"), 0.08)
	_drape("tile", [[-523.6, 836.4], [-500.6, 834.4], [-500.6, 832.8], [-524.0, 834.8]], 0.03, PINK_BRICK, 0.10)
	# tường chắn, bậc lên, lan can
	for q: Dictionary in hos.walls:
		var up := _retain(q.p, float(q.lo), "stonework", Color("8d897d"), Color("b0ab9d"), Color("a19e92"), q.get("gap", []), 0.0 if q.hi != null else 0.25, 3.0, 0.03 if q.hi != null else -0.04)
		_top_rail(up, 0.85, Color("6d7f86"))
		if q.has("gap") and q.hi != null:
			_garden_stair(q)
	_garden_kerbs()
	for q: Array in [[-505.6, 848.4, 1.0], [-503.4, 853.2, 1.0], [-479.6, 848.0, 1.0], [-503.0, 836.0, 0.0], [-509.0, 836.6, 0.0], [-516.0, 837.2, 0.0], [-496.6, 834.0, 0.0], [-496.9, 838.6, 0.0]]:
		var p := Vector2(q[0], -float(q[1]))
		_bench(p, Vector2(1, 0.08).normalized() if q[1] != 834.0 and q[1] != 838.6 else Vector2(0, 1), _h(p) + 0.03)
	# đèn đường cần thép dọc hè bắc, đèn sân
	for q: Array in [[-470.6, 869.7, 0.0, -1.0], [-487.0, 871.4, 0.0, -1.0], [-505.0, 872.6, 0.0, -1.0], [-503.0, 845.2, 0.0, 1.0], [-522.6, 845.4, 0.0, 1.0], [-495.6, 821.6, 0.0, -1.0]]:
		_street_lamp(Vector2(q[0], -float(q[1])), Vector2(q[2], -float(q[3])))
	# chậu cảnh trên hè
	for k in 9:
		var x := -470.8 - 2.55 * k
		if absf(x + 481.2) < 3.0:
			continue
		var p := Vector2(x, -(870.15 + 0.1157 * (-x - 469.4)))
		_xf = Transform3D(Basis.IDENTITY, _v(p, Y0 + 0.1))
		_plant_pot(Vector3.ZERO, 1.05 + 0.25 * float((k * 3) % 4) / 3.0)
	for q: Array in [[-472.4, 864.3], [-477.0, 864.7], [-501.6, 867.6], [-508.8, 867.4], [-459.4, 862.2], [-469.6, 862.7]]:
		var p := Vector2(q[0], -float(q[1]))
		_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p) + 0.02))
		_plant_pot(Vector3.ZERO, 1.25)
	_xf = Transform3D.IDENTITY
	# cột cờ bên hè, bảng chỉ dẫn các khoa
	_flag(Vector2(-495.6, -873.0), Y0 + 0.1, 7.5, Vector2(1.0, 0.25).normalized(), 1.8, Color("d0241c"), true)
	_front(Vector2(-456.6, 870.2), Vector2(0.95, -0.3), Y0)
	for x: float in [-1.0, 1.0]:
		_strut(Vector3(x, 0, 0), Vector3(x, 2.3, 0), 0.08, Color("7d8486"))
	_box3("trim", Vector3(-1.15, 0.85, -0.03), Vector3(1.15, 2.35, 0.03), Color("1f5fa8"))
	_label("SƠ ĐỒ CHỈ DẪN", Vector3(0, 2.18, 0.04), Vector3.BACK, 0.16, 2.0, Color("ffe27a"), 50.0, 4)
	for k in 5:
		_label(["← Khoa Khám bệnh - Cấp cứu", "→ Khu điều trị nội trú", "← Nhà thuốc bệnh viện", "↑ Khoa Xét nghiệm", "← Vườn, khu nhà B"][k], Vector3(0, 1.9 - 0.215 * k, 0.04), Vector3.BACK, 0.12, 2.1, Color("f4f7fa"), 35.0, 2)
	_hit3(Vector3(-1.15, 0, -0.05), Vector3(1.15, 2.35, 0.05))
	_xf = Transform3D.IDENTITY


## Bậc xây ở chỗ chừa của tường chắn, đi về phía thấp, hai tường má.
func _garden_stair(q: Dictionary) -> void:
	var g := Vector2(q.gap[0][0], q.gap[0][1])
	var best := Vector2.RIGHT
	for i in (q.p as Array).size() - 1:
		var a := Vector2(q.p[i][0], q.p[i][1])
		var b := Vector2(q.p[i + 1][0], q.p[i + 1][1])
		var d := (b - a).normalized()
		if absf((g - a).dot(Vector2(d.y, -d.x))) < 1.5 and (g - a).dot(d) > 0.0 and (g - a).dot(d) < a.distance_to(b):
			best = d
	var out := Vector2(-best.y, best.x) # bên trái hướng đi là phía thấp
	_front(g, out, float(q.lo))
	var rise := float(q.hi) - float(q.lo) + 0.03
	var n := ceili(rise / 0.155)
	var w: float = float(q.gap[1]) * 0.5
	_box3("concrete", Vector3(-w, -0.6, -3.15), Vector3(w, rise, 0.12), Color("a19e92"))
	_hit3(Vector3(-w, -0.6, -3.15), Vector3(w, rise, 0.12))
	_stairs(0.0, w, w, 0.12, rise, 0.12 + 0.3 * (n - 1), 0.03, n, "concrete", Color("9a978b"), Color("b3b0a4"))
	for s: float in [-1.0, 1.0]:
		var zb := 0.12 + 0.3 * (n - 1)
		var a := minf(s * w, s * (w + 0.22))
		var b := maxf(s * w, s * (w + 0.22))
		for e: float in [a, b]:
			_quad("stonework", Vector3(e, -0.5, -0.4), Vector3(e, -0.5, zb + 0.3), Vector3(e, 0.3, zb + 0.3), Vector3(e, rise + 0.35, -0.4), Vector3(signf(e - (a + b) * 0.5), 0, 0), Color("8d897d"))
			_solid(Vector3(e, -0.5, -0.4), Vector3(e, -0.5, zb + 0.3), Vector3(e, 0.3, zb + 0.3), Vector3(e, rise + 0.35, -0.4))
		_quad("concrete", Vector3(a, rise + 0.35, -0.4), Vector3(b, rise + 0.35, -0.4), Vector3(b, 0.3, zb + 0.3), Vector3(a, 0.3, zb + 0.3), Vector3(0, 1, 0.4).normalized(), Color("b0ab9d"))
		_quad("stonework", Vector3(a, -0.5, zb + 0.3), Vector3(b, -0.5, zb + 0.3), Vector3(b, 0.3, zb + 0.3), Vector3(a, 0.3, zb + 0.3), Vector3.BACK, Color("8d897d"))
	_xf = Transform3D.IDENTITY


func _garden_kerbs() -> void:
	for ring: Array in hos.garden:
		for i in ring.size():
			var a := _g(ring[i])
			var b := _g(ring[(i + 1) % ring.size()])
			if a.distance_to(b) < 0.5:
				continue
			var n := maxi(1, roundi(a.distance_to(b) / 4.0))
			for k in n:
				var p := a.lerp(b, float(k) / n)
				var q := a.lerp(b, float(k + 1) / n)
				var y := (_h(p) + _h(q)) * 0.5
				_block("concrete", (p + q) * 0.5, (q - p).normalized(), p.distance_to(q), 0.14, y - 0.3, y + 0.11, Color("b0ab9d"))


## Đèn đường đầu dẹt trên cần thép (ảnh đường nội bộ).
func _street_lamp(p: Vector2, d: Vector2) -> void:
	var y := _h(p)
	d = d.normalized()
	var top := _v(p, y + 6.2)
	_tube(_v(p, y - 0.2), top, 0.07, 0.045, Color("8d9497"), "steel", 8)
	var tip := _v(p + d * 1.7, y + 6.55)
	_strut(top - Vector3(0, 0.05, 0), tip, 0.06, Color("8d9497"))
	var f := Vector3(d.x, 0, d.y)
	var r := Vector3(-f.z, 0, f.x)
	var keep := _xf
	_xf = Transform3D(Basis(r, Vector3.UP, r.cross(Vector3.UP)), tip)
	_box3("trim", Vector3(-0.13, -0.02, -0.3), Vector3(0.13, 0.08, 0.3), Color("2f3a4a"))
	_box3("bulb", Vector3(-0.1, -0.045, -0.24), Vector3(0.1, -0.02, 0.24), Color("fff1d2"))
	_xf = keep
	_wall_hit(_v(p - Vector2(0.07, 0), y), _v(p + Vector2(0.07, 0), y), 4.0)
	_light(tip - Vector3(0, 0.3, 0), 13.0, Color("ffe6b8"))


# ---------- xe, cây, người ----------

func _car_at(x: float, z: float, d: Vector2) -> Transform3D:
	var f := Vector3(d.x, 0, -d.y).normalized()
	return Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), Vector3(x, _h(Vector2(x, -z)) + 0.04, -z))


func _vehicles() -> void:
	var white := Color("f2f3f1")
	var cars := []
	var duty := []
	for q: Array in [[-505.6, 866.4, 1.0, -0.08], [-462.4, 875.4, 1.0, -0.35]]: # hai xe cấp cứu
		var t := _car_at(q[0], q[1], Vector2(q[2], q[3]))
		cars.append([t, white, 4])
		duty.append(t)
	for q: Array in [[-463.2, 872.2, 1.0, -0.35, "c9cdd0", 0], [-516.0, 870.4, 0.2, -1.0, "39424b", 1], [-476.6, 846.4, 0.05, 1.0, "8f2f2a", 2]]:
		cars.append([_car_at(q[0], q[1], Vector2(q[2], q[3])), Color(q[4]), q[5]])
	_cars_fine(cars.slice(0, duty.size()), car_mat, true) # xe cấp cứu trong sân
	_cars_fine(cars.slice(duty.size()), car_mat)
	_mass("BvLivery", func() -> void:
		for t: Transform3D in duty:
			_livery(t, 4, "ambulance"), 180.0, 140.0)
	var bikes := []
	for k in 8: # xe máy dưới gốc cây cạnh sân vườn
		var x := -509.6 - 0.75 * k
		bikes.append(Transform3D(Basis(Vector3.UP, 0.12 + _rng.randf_range(-0.06, 0.06)), Vector3(x + 1.0, Y0 + 0.04, -846.0)))
	for k in 6:
		bikes.append(Transform3D(Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.08, 0.08)), Vector3(-457.6 - 0.25 * k, Y0 + 0.04, -(872.0 + 0.85 * k))))
	_bikes_fine(bikes, car_mat, "BvBikes")


func _plants_here() -> void:
	# tán cây đo trên ảnh vệ tinh: vườn giữa, hai bên cổng, góc nam
	_grow([[-460.4, 877.6, 0, 4.4, 9.0, 0.4], [-452.0, 873.6, 4, 4.6, 8.4, 1.1], [-523.0, 848.0, 0, 4.4, 9.0, 0.9], [-518.6, 839.0, 0, 5.2, 10.5, 2.0], [-511.0, 831.6, 0, 4.8, 9.4, 0.1], [-505.0, 829.4, 1, 4.2, 8.6, 1.7],
			[-508.6, 841.0, 3, 3.6, 7.4, 2.6], [-493.0, 829.0, 0, 4.6, 9.6, 0.5], [-492.4, 837.4, 1, 3.4, 7.0, 1.9], [-482.0, 850.6, 1, 2.8, 6.0, 0.8], [-476.0, 808.6, 0, 4.2, 8.4, 2.9], [-456.6, 853.6, 3, 2.4, 5.6, 0.3]])
	for q: Array in hos.garden:
		var ring := _line(q)
		var box := Rect2(ring[0], Vector2.ZERO)
		for p in ring:
			box = box.expand(p)
		for k in 46:
			var p := Vector2(_rng.randf_range(box.position.x, box.end.x), _rng.randf_range(box.position.y, box.end.y))
			if Geometry2D.is_point_in_polygon(p, ring) and absf(-p.y - 834.6) > 1.8:
				_bush(_v(p, _h(p)), _rng.randf_range(0.45, 0.95))
	for k in 26: # bụi trên bờ cỏ dọc ngõ
		var t := k / 25.0
		var p := Vector2(lerpf(-457.4, -468.6, t * t * 0.6 + t * 0.4), -lerpf(857.0, 822.0, t))
		_bush(_v(p, _h(p)), _rng.randf_range(0.5, 0.9))
	for k in 18:
		var p := Vector2(-456.0 - 0.62 * k * 0.95, -(878.4 + 0.12 * k))
		_bush(_v(p, _h(p)), _rng.randf_range(0.5, 0.8))
	_finish_bushes("BvBush")


func _folk() -> void:
	var white := Color("f4f6f6")
	_main()
	var spot := func(x: float, z: float) -> Vector3: return _xf * Vector3(x, F + 0.012, z)
	var at := func(kind: String, p: Vector3, out: Vector2, shirt: Color, talk := false) -> void: # out: hướng nhìn (game)
		Crowd.add(kind, PackedVector3Array([p]), atan2(-out.x, out.y), talk, shirt)
	at.call("dieu_duong", spot.call(-7.7, 1.55), Vector2(0, -1), white)
	at.call("bs_nu", spot.call(-4.9, 1.55), Vector2(0, -1), white, true)
	at.call("nam_tre", spot.call(-4.9, -0.35), Vector2(0, 1), Color("c9a24a"), true)
	at.call("nu_vay", spot.call(-7.6, -0.4), Vector2(0, 1), Color("b9626f"))
	at.call("dieu_duong", spot.call(3.4, -3.7), Vector2(0, 1), white)
	at.call("nam_so_mi", spot.call(3.4, -2.05), Vector2(0, -1), Color("6f8fb5"))
	at.call("bs_nam", spot.call(-10.3, -6.5), Vector2(-0.4, -1), white, true)
	at.call("dieu_duong", spot.call(-8.3, -7.0), Vector2(-1, 0), white)
	Crowd.add("dieu_duong", PackedVector3Array([spot.call(-12.0, -1.6), spot.call(11.8, -1.6)]))
	Crowd.add("bs_nam", PackedVector3Array([spot.call(11.4, -0.95), spot.call(-3.0, -0.95)]))
	_xf = Transform3D.IDENTITY
	var g := func(x: float, z: float) -> Vector3: return Vector3(x, _h(Vector2(x, -z)) + 0.03, -z)
	Crowd.add("nam_so_mi", PackedVector3Array([g.call(-452.0, 865.6), g.call(-484.0, 867.8), g.call(-512.0, 870.0)]), 0.0, false, Color("d9d2bf"))
	Crowd.add("dieu_duong", PackedVector3Array([g.call(-506.0, 869.4), g.call(-470.0, 867.2)]))
	Crowd.add("bs_nu", PackedVector3Array([g.call(-499.4, 840.0), g.call(-499.1, 828.4)]))
	at.call("bs_nam", g.call(-466.4, 868.6), Vector2(1, 0), white, true) # dặn dò người nhà bệnh nhân
	at.call("nu_vay", g.call(-465.3, 868.6), Vector2(-1, 0), Color("d59ab0"))
	Crowd.add_group(g.call(-494.6, 852.0), 3, _rng)
	at.call("nam_so_mi", g.call(-456.0, 862.8), Vector2(1, 0.1), Color("5f7fa8")) # bảo vệ cổng


## Các lối đi thử (tests/check_catco.gd -- --part=civic).
func _routes() -> void:
	_main()
	var w := func(x: float, y: float, z: float) -> Vector3: return _xf * Vector3(x, y, z)
	var g := func(x: float, z: float) -> Vector3: return Vector3(x, _h(Vector2(x, -z)), -z)
	var into := [g.call(-440.0, 866.4), g.call(-452.0, 865.0), g.call(-470.0, 867.0), w.call(0.0, 0.0, 4.4), w.call(0.0, F, 1.0), w.call(0.0, F, -1.2)]
	walk_paths.append(["phố Hà Sen -> cổng -> cửa chính bệnh viện", PackedVector3Array(into)])
	var out := into.duplicate()
	out.reverse()
	walk_paths.append(["cửa chính bệnh viện -> cổng -> phố", PackedVector3Array(out)])
	walk_paths.append(["sảnh -> phòng cấp cứu", PackedVector3Array([w.call(0.0, F, -1.0), w.call(-9.6, F, -1.3), w.call(-9.6, F, -5.2)])])
	walk_paths.append(["hành lang đông tây", PackedVector3Array([w.call(-12.0, F, -1.3), w.call(12.2, F, -1.3)])])
	walk_paths.append(["dốc xe lăn", PackedVector3Array([w.call(11.0, 0.0, 3.4), w.call(10.0, 0.0, 1.62), w.call(2.9, F, 1.62), w.call(2.2, F, 1.2), w.call(0.0, F, 1.2), w.call(0.0, F, -0.4)])])
	_xf = Transform3D.IDENTITY
	walk_paths.append(["đường nội bộ tới nhà xét nghiệm", PackedVector3Array([g.call(-452.0, 866.4), g.call(-484.0, 868.2), g.call(-509.0, 868.2), g.call(-513.0, 866.6), g.call(-519.6, 864.8)])])
	walk_paths.append(["đường nội bộ -> sân vườn -> bậc -> vườn -> bậc -> nhà B", PackedVector3Array([g.call(-509.8, 868.6), g.call(-510.0, 860.0), g.call(-510.2, 851.0), g.call(-499.4, 848.6), Vector3(-499.4, YM, -841.8), g.call(-499.1, 829.0), Vector3(-498.6, YU, -823.2), g.call(-497.8, 819.6)])])
	walk_paths.append(["nhà B -> vườn -> sân", PackedVector3Array([g.call(-497.8, 819.6), Vector3(-498.6, YU, -823.2), g.call(-499.1, 829.0), Vector3(-499.4, YM, -841.8), g.call(-499.4, 848.6)])])
	walk_paths.append(["đường nội bộ -> hiên khu nội trú", PackedVector3Array([g.call(-480.8, 868.0), g.call(-481.1, 870.6), Vector3(-481.3, Y0 + 0.45, -874.0)])])
	walk_paths.append(["cổng -> hiên nhà tiếp đón", PackedVector3Array([g.call(-452.0, 865.4), g.call(-464.0, 864.6), Vector3(-464.3, Y0 + 0.45, -859.4)])])
	walk_paths.append(["sân nhà B sang nhà giặt", PackedVector3Array([g.call(-497.8, 819.9), g.call(-512.0, 826.4), g.call(-526.2, 826.6), g.call(-525.4, 815.6)])])
	walk_paths.append(["ngõ phía đông bệnh viện", PackedVector3Array([g.call(-453.2, 858.0), g.call(-454.6, 846.8), g.call(-464.4, 825.4), g.call(-477.0, 804.4)])])
