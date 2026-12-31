class_name PetrolStations
extends PetrolKit
## Hai cây xăng Petrolimex trên đảo Cát Bà (tools/petrol.py -> data/petrol.json): Cửa hàng 25 ở 11 Hà Sen, Cửa hàng 69 ở TDP Hùng Sơn (đường ven biển) có trạm sạc xe điện.
## Vị trí, đường bao mái và nhà: Esri z19, ảnh vệ tinh Google, flycam 07/2024. Màu, chữ, cách bố trí trụ bơm: ảnh khách chụp 2025-2026 (chỉ xem).
## ESTIMATED: mọi chiều cao, mặt sau, nhà hàng xóm phía đông Cửa hàng 25. TRANG TRÍ: bên trong nhà bán hàng, người, xe, chai lọ, số trên đồng hồ bơm.
## Khung mỗi nơi: gốc giữa mép trước mái che, x sang phải khi đứng ngoài đường nhìn vào, z ra đường.

const UNIFORM := Color("23408c")
const GALV := Color("a9adab")
const CLEAR69 := 4.7
const SHOP := Vector3(-16.4, 0, -6.2) # giữa mặt trước nhà bán hàng Cửa hàng 69, quay mặt về phía mái che
const E10 := Color("ef7d31")

var stations := {}


static func load_petrol() -> Dictionary:
	if not FileAccess.file_exists("res://data/petrol.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/petrol.json"))


func raise_stations(d: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	stations = d
	setup(leaves, noise_tex, cars, 1956)
	_mass("P69Canopy", _canopy_69, 1800.0, 420.0)
	_mass("P69Pumps", _pumps_69, 190.0, 170.0)
	_mass("P69Shop", _shop_69, 900.0, 260.0)
	_mass("P69Yard", _yard_69, 700.0, 240.0)
	_mass("P69Charge", _charge_69, 500.0, 220.0)
	_mass("P69Sheds", _sheds_69, 900.0, 260.0)
	_mass("P25Canopy", _canopy_25, 900.0, 300.0)
	_mass("P25Pump", _pump_25, 170.0, 150.0)
	_mass("P25Yard", _yard_25, 420.0, 170.0)
	_mass("P25Shop", _shop_25, 260.0, 130.0)
	_mass("P25House", _house_25, 900.0, 220.0)
	_mass("P25West", _west_25, 900.0, 200.0)
	_vehicles()
	_plants_here()
	_folk()
	_routes()


func _at_station(k: String) -> void:
	var s: Dictionary = stations[k]
	_front(Vector2(s.o[0], s.o[1]), Vector2(s.z[0], s.z[1]), float(s.y))


## Điểm khung cửa hàng -> thế giới.
func _w(k: String, x: float, y: float, z: float) -> Vector3:
	var s: Dictionary = stations[k]
	var f := Vector3(s.z[0], 0, -float(s.z[1])).normalized()
	return Vector3(s.o[0], float(s.y) + y, -float(s.o[1])) + Vector3.UP.cross(f) * x + f * z


func _spot(k: String, x: float, z: float) -> Array:
	var p := _w(k, x, 0, z)
	return [p.x, -p.z]


# ---------- Cửa hàng 69 ----------

func _canopy_69() -> void:
	_at_station("s69")
	const H := 1.3
	_canopy(-6.25, 6.25, -13.0, 0.0, CLEAR69, H, 3, 4)
	# mặt đường: sóng chạy từ mép trái, biểu tượng ở giữa
	_wave(-6.25, 6.25, CLEAR69 - 0.02, H, 0.006)
	_logo(0.0, CLEAR69 + H * 0.56, 0.01, 1.5, 0.12)
	_box3("bulb", Vector3(-0.45, CLEAR69 + H * 0.56 - 0.7, 0.004), Vector3(0.45, CLEAR69 + H * 0.56 + 0.6, 0.012), Color("dfe8ff"))
	# mặt phía nhà bán hàng: biểu tượng và chữ PETROLIMEX nổi (ảnh 2026)
	_on(Vector3(-6.25, 0, -6.5), -PI * 0.5, func() -> void:
		_wave(-6.5, 6.5, CLEAR69 - 0.02, H, 0.006)
		_logo(-0.6, CLEAR69 + H * 0.56, 0.01, 1.15, 0.12)
		_label("PETROLIMEX", Vector3(3.2, CLEAR69 + H * 0.62, 0.09), Vector3.BACK, 0.62, 5.4, BLUE.darkened(0.35), 260.0, 16)
		_label("PETROLIMEX", Vector3(3.2, CLEAR69 + H * 0.62, 0.11), Vector3.BACK, 0.62, 5.4, BLUE, 260.0, 14))
	_on(Vector3(6.25, 0, -6.5), PI * 0.5, func() -> void: _wave(6.5, -6.5, CLEAR69 - 0.02, H, 0.006))
	_on(Vector3(0, 0, -13.0), PI, func() -> void: _wave(-6.25, 6.25, CLEAR69 - 0.02, H, 0.006))
	_pennants([-5.6, -4.5, -3.4, -2.2, 1.0, 2.1, 3.2, 4.3, 5.5], CLEAR69 + H - 0.05, -0.12, ["e0439a", "f2c21b", "a8d84a", "vn", "f29a1b", "ffffff", "e0439a", "35b86b", "7a4fc0"], 1.05)
	for x: float in [-4.4, 4.4]:
		for z: float in [-2.8, -10.3]:
			_column(x, z, 0.58, CLEAR69, 1.9, 1.05)
	for x: float in [-1.8, 1.8]: # thanh treo biển tên
		_strut(Vector3(x, 4.52, -2.8), Vector3(x, CLEAR69, -2.8), 0.05, Color("c9cccd"))
	_on(Vector3(0, 3.36, -2.8), 0.0, _name_board.bind(8.15, 1.16, "PETROLIMEX-CỬA HÀNG 69", "ĐỊA CHỈ: TDP HÙNG SƠN, ĐẶC KHU CÁT HẢI, TP HẢI PHÒNG", "ĐIỆN THOẠI: (0225) 3696-186"))
	for p: Array in [[-3.1, -2.4], [3.1, -2.4], [-3.1, -10.0], [3.1, -10.0]]:
		_light(Vector3(p[0], CLEAR69 - 0.6, p[1]), 11.0, Color("f4f7ff"))


func _pumps_69() -> void:
	_at_station("s69")
	_island(-5.2, -1.55, -3.45, -2.15, 0.17, Color("b8b2a6"))
	_island(1.0, 5.2, -3.45, -2.15, 0.17, Color("b8b2a6"))
	_island(-5.2, -3.5, -10.85, -9.75, 0.17, Color("b8b2a6"))
	_island(3.5, 5.2, -10.85, -9.75, 0.17, Color("b8b2a6"))
	var left := [["XĂNG E10 RON95-III", E10, "01", Color("e2b52c")], ["XĂNG E5 RON92-II", Color("5a9c48"), "02", Color("e2b52c")]]
	var right := [["XĂNG E10 RON95-V", E10, "03", Color("ef7d31")], ["DO 0,001S-V", AQUA, "04", AQUA]]
	_on(Vector3(-2.55, 0.17, -2.8), 0.0, _pump.bind(1.0, 0.62, 2.3, left, "side"))
	_on(Vector3(1.95, 0.17, -2.8), 0.0, _pump.bind(1.0, 0.62, 2.3, right, "side"))
	# tem và băng rôn trên cột
	for x: float in [-4.4, 4.4]:
		_on(Vector3(x, 0, -2.8), 0.0, func() -> void:
			if x > 0.0:
				_tags(0.0, 0.295, 0.58, 2.2)
			else:
				_banner(0.0, 1.95, 0.297))
		_on(Vector3(x, 0, -2.8), PI, _tags.bind(0.0, 0.295, 0.58, 2.2))
		_on(Vector3(x, 0, -10.3), 0.0, _tags.bind(0.0, 0.295, 0.58, 2.2))
	# bình chữa cháy, thùng cát, thùng rác, ghế đỏ
	for p: Array in [[-4.95, -2.55], [4.95, -2.45], [-4.9, -10.0]]:
		_extinguisher(Vector3(p[0], 0.17, p[1]))
	_turned("trim", Vector3(5.55, 0, -2.2), [[0.24, 0.0], [0.27, 0.04], [0.29, 0.62], [0.0, 0.62]], 12, Color("2e7d4a"))
	_label("CÁT CỨU HỎA", Vector3(5.55, 0.36, -1.9), Vector3.BACK, 0.09, 0.4, Color("f3e04a"), 12.0, 4)
	_box3("trim", Vector3(5.6, 0, -10.8), Vector3(6.6, 0.62, -10.2), Color("b9271f"))
	_label("CÁT", Vector3(6.1, 0.32, -10.18), Vector3.BACK, 0.2, 0.6, Color.WHITE, 20.0, 5)
	for p: Array in [[-0.4, -10.6, 0.3], [0.5, -10.4, -0.4], [-3.0, -9.3, 2.6]]:
		_stool(Vector3(p[0], 0.02, p[1]), p[2], Color("c8283a"))
	# nắp bể ngầm và họng nhập giữa hai làn
	for q: Array in [[-1.3, -5.6, 0.9, 0.9], [-0.2, -5.6, 0.9, 0.9], [0.9, -5.6, 0.9, 0.9], [-0.75, -6.7, 0.9, 0.9], [0.35, -6.7, 0.9, 0.9]]:
		var a := Vector2(q[0], q[1])
		_top_q("concrete", a.x - 0.55, a.x + 0.55, a.y - 0.55, a.y + 0.55, 0.014, Color("4d4f50"))
		_top_q("concrete", a.x - 0.46, a.x + 0.46, a.y - 0.46, a.y + 0.46, 0.020, Color("99948a"))
		for e: float in [-0.3, 0.3]:
			_top_q("bars", a.x + e - 0.05, a.x + e + 0.05, a.y - 0.02, a.y + 0.02, 0.024, Color("2c2e30"))
	_drain(-6.6, 6.6, 0.35)


## Băng rôn xanh ngọc dán cột: Petrolimex E10, Euro 5.
func _banner(x: float, y: float, z: float) -> void:
	_face_q("trim", x - 0.27, x + 0.27, y - 1.55, y + 0.35, z, Color("58c4bd"))
	_face_q("trim", x - 0.27, x + 0.27, y + 0.10, y + 0.35, z + 0.003, Color("e7f5f3"))
	_label("PETROLIMEX", Vector3(x, y + 0.28, z + 0.012), Vector3.BACK, 0.06, 0.46, BLUE, 18.0, 4)
	_face_q("trim", x - 0.22, x - 0.02, y + 0.12, y + 0.22, z + 0.006, Color("2f8f4c"))
	_label("5", Vector3(x - 0.12, y + 0.17, z + 0.015), Vector3.BACK, 0.09, 0.1, Color.WHITE, 14.0, 4)
	_face_q("trim", x + 0.02, x + 0.23, y + 0.12, y + 0.22, z + 0.006, BLUE)
	_label("E10", Vector3(x + 0.125, y + 0.17, z + 0.015), Vector3.BACK, 0.08, 0.18, Color.WHITE, 14.0, 4)
	_poly("trim", _smooth_ring([Vector2(-0.16, -0.36), Vector2(-0.19, 0.1), Vector2(0.0, 0.36), Vector2(0.27, 0.2), Vector2(0.18, -0.08), Vector2(0.0, -0.14)], 4), Vector2(x, y - 0.42), 0.62, z + 0.006, Color("1c7f63"))
	for i in 3:
		_label(["SẠCH BUỒNG ĐỐT", "TỐT MÔI TRƯỜNG", "DÙNG TIẾN XA HƠN"][i], Vector3(x, y - 0.86 - 0.12 * i, z + 0.012), Vector3.BACK, 0.055, 0.48, Color("0f4d55"), 14.0, 4)


func _shop_69() -> void:
	_at_station("s69")
	_on(SHOP, PI * 0.5, _shop_front)


## Nhà bán hàng: x -8.2 (đầu gần đường) .. 8.2, lùi sâu 8.8; hai cửa nhôm kính sẫm, mái đua có dải sóng.
func _shop_front() -> void:
	const D := 8.8
	const TOP := 3.5
	const F := 0.16
	var white := Color("eceeee")
	var frame := Color("2b3034")
	# nền, bậc lát gạch
	_box3("concrete", Vector3(-8.4, -0.3, 0.0), Vector3(8.4, F - 0.02, 1.35), Color("9b8f84"))
	_top_q("tile", -8.4, 8.4, 0.0, 1.35, F, Color("a5948a"))
	_box3("concrete", Vector3(-8.2, -0.3, -D), Vector3(8.2, F - 0.02, 0.0), Color("a8a49a"))
	_solid(Vector3(-8.4, 0.0, 1.62), Vector3(8.4, 0.0, 1.62), Vector3(8.4, F, 1.35), Vector3(-8.4, F, 1.35))
	_solid(Vector3(-8.4, F, 1.35), Vector3(8.4, F, 1.35), Vector3(8.4, F, -D), Vector3(-8.4, F, -D))
	# mặt trước: [trái, phải, đáy, đỉnh]
	var doors := [[-6.6, -3.6, F, 2.95], [-1.4, 1.1, F, 2.95]]
	var gaps := doors + [[3.9, 5.7, 1.1, 2.6]]
	_holed("wall", -8.2, 8.2, 0.0, TOP, 0.0, 1.0, gaps, white, true)
	_holed("wall", -8.2, 8.2, 0.0, TOP, -0.16, -1.0, gaps, white.darkened(0.06), false)
	for g: Array in gaps:
		for s: float in [-1.0, 1.0]:
			var e: float = g[1] if s > 0 else g[0]
			_quad("wall", Vector3(e, g[2], -0.16), Vector3(e, g[2], 0), Vector3(e, g[3], 0), Vector3(e, g[3], -0.16), Vector3(-s, 0, 0), white.darkened(0.08))
		_top_q("wall", g[0], g[1], -0.16, 0.0, g[3], white.darkened(0.2), -1.0)
	_on(Vector3.ZERO, 0.0, func() -> void: _win(4.8, 1.1, 1.8, 1.5, 0.1, {"cols": 2, "frame": frame, "reveal": white, "lit": 1.0}))
	for q: Array in doors: # khung nhôm, ô thoáng, cánh mở vào trong
		var a: float = q[0]
		var b: float = q[1]
		_box3("trim", Vector3(a, 2.35, -0.12), Vector3(b, 2.42, -0.04), frame)
		_box3("trim", Vector3(a, 2.88, -0.12), Vector3(b, 2.95, -0.04), frame)
		for x: float in [a + 0.03, (a + b) * 0.5, b - 0.03]:
			_box3("trim", Vector3(x - 0.03, 2.35, -0.12), Vector3(x + 0.03, 2.95, -0.04), frame)
		for x: float in [a + 0.03, b - 0.03]:
			_box3("trim", Vector3(x - 0.03, F, -0.12), Vector3(x + 0.03, 2.4, -0.04), frame)
		_face_q("pane", a, b, 2.42, 2.88, -0.08, Color("5a6a6d"))
		var leaf := (b - a) / (4.0 if b - a > 2.8 else 2.0)
		if b - a > 2.8: # cửa bốn cánh: hai cánh giữa trượt mở
			for x: float in [a, b - leaf]:
				_glass_leaf(Vector3(x, F, -0.07), 0.0, leaf, frame)
			for x: float in [a + 0.12, b - leaf - 0.12]:
				_glass_leaf(Vector3(x, F, -0.13), 0.0, leaf, frame)
		else:
			_glass_leaf(Vector3(a, F, -0.10), PI * 0.47, leaf, frame)
			_on(Vector3(b, 0, -0.10), PI, func() -> void: _glass_leaf(Vector3(0, F, 0), -PI * 0.47, leaf, frame))
	_sign((-6.6 - 3.6) * 0.5, 2.65, -0.03, 0.62, 0.14, "BÁN HÀNG", Color("2a9c8d"), Color.WHITE, 18.0)
	_sign(-0.15, 2.65, -0.03, 0.62, 0.14, "VĂN PHÒNG", Color("2a9c8d"), Color.WHITE, 18.0)
	# ba mặt còn lại
	for s: float in [-1.0, 1.0]:
		_quad("wall", Vector3(s * 8.2, 0, -D), Vector3(s * 8.2, 0, 0), Vector3(s * 8.2, TOP, 0), Vector3(s * 8.2, TOP, -D), Vector3(s, 0, 0), white)
		_quad("wall", Vector3(s * 8.04, F, -D), Vector3(s * 8.04, F, 0), Vector3(s * 8.04, TOP, 0), Vector3(s * 8.04, TOP, -D), Vector3(-s, 0, 0), white.darkened(0.05))
		_solid(Vector3(s * 8.2, 0, -D), Vector3(s * 8.2, 0, 0), Vector3(s * 8.2, TOP, 0), Vector3(s * 8.2, TOP, -D))
		_on(Vector3(s * 8.2, 0, -D * 0.5), s * PI * 0.5, func() -> void:
			for x: float in [-2.2, 1.6]:
				_win(x, 1.2, 1.5, 1.3, -0.02, {"cols": 2, "frame": frame, "reveal": white, "lit": 0.5}))
	_face_q("wall", -8.2, 8.2, 0.0, TOP, -D, white, -1.0)
	_face_q("wall", -8.04, 8.04, F, TOP, -D + 0.16, white.darkened(0.05), 1.0)
	_solid(Vector3(-8.2, 0, -D), Vector3(8.2, 0, -D), Vector3(8.2, TOP, -D), Vector3(-8.2, TOP, -D))
	# mái bằng đua ra, diềm sóng
	const E := 1.25
	_box3("wall", Vector3(-8.9, TOP, -D - 0.5), Vector3(8.9, TOP + 0.78, E), PANEL)
	_wave(-8.9, 8.9, TOP - 0.0, 0.78, E + 0.006)
	_on(Vector3(-8.9, 0, (E - D - 0.5) * 0.5), -PI * 0.5, func() -> void: _wave((E + D + 0.5) * 0.5, -(E + D + 0.5) * 0.5, TOP, 0.78, 0.006))
	_on(Vector3(8.9, 0, (E - D - 0.5) * 0.5), PI * 0.5, func() -> void: _wave(-(E + D + 0.5) * 0.5, (E + D + 0.5) * 0.5, TOP, 0.78, 0.006))
	_top_q("sheet", -8.7, 8.7, -D - 0.3, E - 0.2, TOP + 0.79, Color("3f63b4"))
	for x: float in [-6.0, 0.0, 6.0]:
		_tube_lamp(x, TOP - 0.0, 0.7, 1.2)
	_light(Vector3(-4.0, 2.9, 1.4), 9.0, Color("eef3ff"))
	# bên trong gian bán hàng
	_top_q("marble", -8.04, 1.9, -D + 0.16, -0.16, F + 0.004, FLOOR_CREAM)
	_top_q("trim", -8.04, 8.04, -D + 0.16, -0.16, TOP - 0.02, Color("e9eaea"), -1.0)
	_quad("wall", Vector3(1.9, F, -D), Vector3(1.9, F, -0.16), Vector3(1.9, TOP, -0.16), Vector3(1.9, TOP, -D), Vector3(-1, 0, 0), white.darkened(0.04))
	_solid(Vector3(1.9, F, -D), Vector3(1.9, F, -0.16), Vector3(1.9, TOP, -0.16), Vector3(1.9, TOP, -D))
	_on(Vector3(0, F, 0), 0.0, func() -> void:
		_oil_rack(-6.7, -D + 0.5, 2.2, 1.9, 4)
		_oil_rack(-4.2, -D + 0.5, 2.2, 1.9, 4, BLUE)
		_oil_rack(-1.7, -D + 0.5, 2.0, 1.9, 4)
		_desk(-1.4, -4.3, 1.9, 0.75, Color("6c4a33"))
		_monitor(-1.6, 0.77, -4.4, -1.0)
		_stool(Vector3(-1.4, 0, -5.4), 0.0, BLUE)
		_stool(Vector3(-0.8, 0, -2.4), PI, Color("2f62b8"))
		for k in 5:
			_gas(Vector3(-7.6 + 0.36 * k, 0, -1.0 - 0.35 * (k % 2)), Color("2f63b5") if k % 2 else Color("cfd4d6"))
		_seats(-7.2, -4.4, 3, 1.0, ["2f62b8"])
		_box3("trim", Vector3(1.0, 0, -3.2), Vector3(1.75, 1.95, -2.4), Color("c0392b"))
		_on(Vector3(1.0, 0, -2.8), -PI * 0.5, func() -> void:
			_face_q("clear", -0.34, 0.34, 0.35, 1.6, 0.012, Color.WHITE)
			_face_q("trim", -0.34, 0.34, 0.35, 1.6, 0.004, Color("dfe6ea"))
			for t in 3:
				for k in 7:
					_box3("trim", Vector3(-0.31 + 0.09 * k, 0.42 + 0.40 * t, 0.004), Vector3(-0.25 + 0.09 * k, 0.66 + 0.40 * t, 0.010), [Color("a3261d"), Color("e08a2a"), Color("3a8f4b")][(k + t) % 3])
			_label("NƯỚC GIẢI KHÁT", Vector3(0, 1.76, 0.02), Vector3.BACK, 0.12, 0.64, Color.WHITE, 16.0, 4))
		_tube_lamp(-3.0, TOP - F - 0.05, -3.0, 1.2, false, 9.0, Color("f2f6ff"))
		_tube_lamp(-3.0, TOP - F - 0.05, -6.2, 1.2))
	_on(Vector3(0, 0, -D + 0.17), 0.0, func() -> void:
		_poster(0.6, 2.2, 0.0, 1.0, 0.7, Color("f7f7f3"), "BẢNG GIÁ XĂNG DẦU", BLUE, 5)
		_face_q("trim", -7.8, 1.7, 2.75, 3.15, 0.006, BLUE)
		_label("PETROLIMEX  ·  DẦU NHỜN  ·  GAS  ·  BẢO HIỂM PJICO", Vector3(-3.0, 2.95, 0.02), Vector3.BACK, 0.2, 8.6, Color.WHITE, 30.0, 5))
	# đồ trước hiên: bảng đỏ, bình chữa cháy, ghế xanh, chậu rửa
	for q: Array in [[-2.5, "PHÒNG CHÁY"], [2.4, "NỘI QUY"]]:
		_poster(q[0], 1.55, 0.0, 0.62, 0.9, SIGNAL, q[1], Color.WHITE, 6)
	for x: float in [-3.1, -2.85, 1.5]:
		_extinguisher(Vector3(x, F, 0.25))
	_stool(Vector3(-7.4, F, 0.6), 0.2, Color("2f62b8"))
	_stool(Vector3(-7.0, F, 0.9), 0.6, Color("2f62b8"))
	_box3("steel", Vector3(6.4, 2.2, 0.0), Vector3(7.3, 2.8, 0.32), Color("dfe2e3")) # cục nóng máy lạnh
	for k in 7:
		_face_q("bars", 6.48, 7.0, 2.27 + 0.07 * k, 2.30 + 0.07 * k, 0.325, Color("8f9699"))


func _glass_leaf(p: Vector3, yaw: float, w: float, frame: Color) -> void:
	_on(p, yaw, func() -> void:
		const H := 2.18
		_face_q("clear", 0.06, w - 0.06, 0.12, H - 0.07, 0.0, Color.WHITE)
		_box3("trim", Vector3(0, 0, -0.02), Vector3(w, 0.12, 0.02), frame)
		_box3("trim", Vector3(0, H - 0.07, -0.02), Vector3(w, H, 0.02), frame)
		_box3("trim", Vector3(0, 0.12, -0.02), Vector3(0.06, H - 0.07, 0.02), frame)
		_box3("trim", Vector3(w - 0.06, 0.12, -0.02), Vector3(w, H - 0.07, 0.02), frame)
		_solid(Vector3(0, 0, 0), Vector3(w, 0, 0), Vector3(w, H, 0), Vector3(0, H, 0)))


func _yard_69() -> void:
	_at_station("s69")
	# dải nối từ mặt nhựa vào sân, theo đúng mép đường; phần còn lại phẳng, chia tấm 5 m
	var f: Array = stations.front69
	for k in f.size() - 1:
		var a := Vector3(f[k][0], f[k][2], f[k][1])
		var b := Vector3(f[k + 1][0], f[k + 1][2], f[k + 1][1])
		var c := Vector3(b.x, 0.0, 1.0)
		var d := Vector3(a.x, 0.0, 1.0)
		_quad("concrete", a, b, c, d, Vector3.UP, APRON.darkened(0.04 * (k % 2)))
		_solid(a, b, c, d)
	var x0: float = f[0][0]
	var x1: float = f[-1][0]
	var xs := [-24.6, x0]
	for k in 7:
		xs.append(lerpf(x0, x1, (k + 1) / 8.0))
	xs.append_array([x1, 24.0])
	var zs := [1.0, -4.0, -9.0, -14.0, -19.0, -25.0, -31.0, -37.0, -43.0, -49.0, -55.0]
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			if zs[j] <= -25.0 and xs[i] >= 11.0:
				continue
			var hi: float = xs[i + 1]
			if zs[j] <= -25.0 and hi > 11.0:
				hi = 11.0
			var tone := APRON.darkened(0.09 * fposmod(sin(i * 12.9 + j * 78.2) * 43758.5, 1.0))
			_top_q("concrete", xs[i], hi, zs[j + 1], zs[j], 0.0, tone)
			_top_q("bars", xs[i], hi, zs[j] - 0.012, zs[j] + 0.012, 0.005, Color("5f5b53"))
			_top_q("bars", hi - 0.012, hi + 0.012, zs[j + 1], zs[j], 0.005, Color("5f5b53"))
	for s: Array in [[-24.6, x0, 1.0, 5.1], [x1, 24.0, 1.0, 4.4]]: # hai góc sau hè phố
		_top_q("concrete", s[0], s[1], s[2], s[3], 0.0, APRON.darkened(0.05))
		_solid(Vector3(s[0], 0, s[2]), Vector3(s[1], 0, s[2]), Vector3(s[1], 0, s[3]), Vector3(s[0], 0, s[3]))
	_solid(Vector3(-24.6, 0, -55), Vector3(24, 0, -55), Vector3(24, 0, 1), Vector3(-24.6, 0, 1))
	for e: Array in [[Vector3(-24.6, 0, 5.1), Vector3(-24.6, 0, -55), Vector3(-1, 0, 0)], [Vector3(24, 0, 4.4), Vector3(24, 0, -55), Vector3(1, 0, 0)], [Vector3(-24.6, 0, -55), Vector3(24, 0, -55), Vector3(0, 0, -1)]]:
		_quad("concrete", e[0] + Vector3(0, -1.6, 0), e[1] + Vector3(0, -1.6, 0), e[1], e[0], e[2], Color("8d887d"))
	# bãi cỏ sau nhà mái trắng, có bó vỉa
	_top_q("leafy", 11.2, 23.8, -54.8, -25.2, 0.05, Color("6f8c3e"))
	_box3("concrete", Vector3(11.0, -0.1, -55.0), Vector3(11.2, 0.13, -25.0), Color("b3aea3"))
	_box3("concrete", Vector3(11.0, -0.1, -25.2), Vector3(24.0, 0.13, -25.0), Color("b3aea3"))
	# bồn cây giữa sân (ảnh 9/2025, vệ tinh)
	for q: Array in [[-7.0, -21.5, 2.2], [0.6, -19.4, 1.8]]:
		_turned("concrete", Vector3(q[0], 0, q[1]), [[float(q[2]), 0.0], [float(q[2]), 0.34], [float(q[2]) - 0.22, 0.34], [float(q[2]) - 0.22, 0.24]], 20, Color("aaa59a"))
		_turned("soil", Vector3(q[0], 0, q[1]), [[float(q[2]) - 0.2, 0.25], [0.0, 0.30]], 20, Color("6a5a40"))
		_post_hit(Vector3(q[0], 0, q[1]), float(q[2]), 0.36)
	_box3("trim", Vector3(-9.3, 0, -18.6), Vector3(-8.1, 0.62, -17.9), Color("3f7fae")) # thùng xanh dương cạnh gốc cây
	_box3("trim", Vector3(-9.35, 0.62, -18.65), Vector3(-8.05, 0.68, -17.85), Color("356f9a"))
	for q: Array in [[8.6, -15.6], [9.4, -15.7]]: # thùng rác xanh lá có bánh
		_box3("trim", Vector3(float(q[0]) - 0.28, 0.08, float(q[1]) - 0.33), Vector3(float(q[0]) + 0.28, 0.92, float(q[1]) + 0.33), Color("2f7d4f"))
		_box3("trim", Vector3(float(q[0]) - 0.31, 0.92, float(q[1]) - 0.37), Vector3(float(q[0]) + 0.31, 1.0, float(q[1]) + 0.36), Color("276a42"))
	for q: Array in [[-14.6, -17.4, 0.0], [9.8, -22.6, PI], [-22.6, -38.0, 0.0]]:
		_yard_lamp(Vector3(q[0], 0, q[1]), q[2], 7.6)
	# rào thép vàng nhạt cuối sân
	var rail := Color("d9cfa0")
	var line := func(a: Vector3, b: Vector3, h: float, col: Color, gap: float) -> void:
		var l := a.distance_to(b)
		var d := (b - a) / l
		for yy: float in [0.18, h - 0.16]:
			_strut(a + Vector3(0, yy, 0), b + Vector3(0, yy, 0), 0.045, col)
		var n := int(l / gap)
		for k in n + 1:
			var p := a + d * l * k / n
			_strut(p + Vector3(0, 0.02, 0), p + Vector3(0, h if k % 12 else h + 0.12, 0), 0.075 if k % 12 == 0 else 0.036, col)
		_solid(a, b, b + Vector3(0, h, 0), a + Vector3(0, h, 0))
	line.call(Vector3(-24.4, 0, -54.8), Vector3(10.6, 0, -54.8), 1.25, rail, 0.2)
	line.call(Vector3(-24.4, 0, -26.2), Vector3(-24.4, 0, -16.2), 1.25, rail, 0.2)
	line.call(Vector3(23.8, 0, -13.4), Vector3(23.8, 0, -16.8), 1.1, Color("eceeed"), 0.2) # rào trắng nối tới nhà kho
	line.call(Vector3(16.6, 0, -16.8), Vector3(23.8, 0, -16.8 + 0.02), 1.1, Color("eceeed"), 0.2)


## Trạm sạc xe điện dọc rìa đông nam: tường sóng mũi tên xanh trắng, trụ sạc, tủ điện, ô đỗ.
func _charge_69() -> void:
	_at_station("s69")
	_on(Vector3(-23.6, 0, -39.5), PI * 0.5, func() -> void: # khung: x chạy dọc rìa vào trong, z nhìn ra sân
		const L := 12.0
		const H := 1.75
		_box3("wall", Vector3(-L, -0.2, -0.14), Vector3(L, H, 0.0), Color("f0f2f3"), true)
		var step := 1.5
		for k in 16:
			var x := -L + step * k
			var col := BLUE.lightened(0.08) if k % 2 == 0 else Color("5fa3dd")
			for s: float in [-1.0, 1.0]:
				var y0 := H * 0.5
				var y1 := H * 0.5 + s * (H * 0.5 - 0.04)
				var a := Vector3(x + 0.62, y0, 0.006)
				var b := Vector3(x + 1.34, y0, 0.006)
				var c := Vector3(x + 0.72, y1, 0.006)
				var d := Vector3(x, y1, 0.006)
				_quad("trim", a, b, c, d, Vector3.BACK, col)
		for k in 6: # năm trụ, một trụ nhanh đứng cuối
			var x := -9.8 + 3.7 * k
			var fast := k == 5
			_box3("concrete", Vector3(x - 0.45, -0.05, 0.35), Vector3(x + 0.45, 0.14, 1.05), Color("a9a59b"))
			var h := 2.05 if fast else 1.7
			var hw := 0.36 if fast else 0.22
			_box3("trim", Vector3(x - hw, 0.14, 0.5), Vector3(x + hw, h, 0.95), Color("f3f5f5"), true)
			_box3("trim", Vector3(x - hw - 0.01, h - 0.12, 0.49), Vector3(x + hw + 0.01, h + 0.02, 0.96), Color("2b63b8"))
			_face_q("pane", x - hw * 0.62, x + hw * 0.62, h * 0.66, h * 0.82, 0.955, Color("6fd0e8"))
			_face_q("trim", x - hw * 0.62, x + hw * 0.62, h * 0.40, h * 0.60, 0.955, Color("2c8f62"))
			_label("180 kW" if fast else "60 kW", Vector3(x, h * 0.50, 0.97), Vector3.BACK, 0.09, hw * 1.2, Color.WHITE, 18.0, 4)
			for s: float in [-1.0, 1.0]:
				_box3("trim", Vector3(x + s * (hw + 0.045) - 0.045, h * 0.52, 0.66), Vector3(x + s * (hw + 0.045) + 0.045, h * 0.60, 0.78), Color("22262a")) # móc treo súng sạc
				var back := Vector3(0, -0.90, 0.44).normalized()
				var top := Vector3(0, -0.44, -0.90).normalized()
				_holster("dien", "SẠC ĐIỆN", Color.WHITE, Transform3D(Basis(top.cross(back), top, back), Vector3(x + s * (hw + 0.05), h * 0.55, 0.79)), Vector3(0, -0.045, 0.40), [],
					[Vector3(x + s * (hw + 0.24), 0.32, 0.98), Vector3(x + s * (hw + 0.20), 0.17, 0.72), Vector3(x + s * hw, 0.5, 0.66)])
			_box3("trim", Vector3(x - 0.9, 0.0, 1.35), Vector3(x + 0.9, 0.12, 1.5), Color("e2b52c") if k % 2 else Color("2b2d30")) # chặn bánh
			for e: float in [-1.85, 1.85]:
				if e < 0.0 or fast:
					_top_q("paint", x + e - 0.05, x + e + 0.05, 1.6, 6.6, 0.012, Color("f3f4f2"))
			_top_q("paint", x - 1.8, x + 1.8, 1.6, 6.6, 0.008, Color("7fae93"))
		_board_ev(-12.9)
		# trạm biến áp và tủ hạ thế
		_box3("wall", Vector3(12.6, -0.1, -0.6), Vector3(14.4, 2.3, 1.2), Color("d5d8d6"), true)
		_box3("wall", Vector3(12.45, 2.3, -0.75), Vector3(14.55, 2.44, 1.35), Color("b9bdbb"))
		_face_q("trim", 12.8, 14.2, 0.2, 2.0, 1.206, Color("9ba19f"))
		for k in 10:
			_face_q("bars", 12.9, 14.1, 0.4 + 0.15 * k, 0.45 + 0.15 * k, 1.212, Color("5e6462"))
		_face_q("trim", 13.25, 13.75, 1.35, 1.75, 1.215, Color("f1c82e"))
		_label("ĐIỆN ÁP NGUY HIỂM", Vector3(13.5, 1.62, 1.23), Vector3.BACK, 0.07, 0.46, SIGNAL, 14.0, 4)
		_tube(Vector3(15.6, 0, 0.4), Vector3(15.6, 7.6, 0.4), 0.16, 0.11, Color("8f8a80"), "wall", 10)
		_tube(Vector3(15.6, 3.2, 0.75), Vector3(15.6, 4.5, 0.75), 0.36, 0.36, Color("9aa1a0"), "steel", 12)
		for s: float in [-0.25, 0.0, 0.25]:
			_tube(Vector3(15.6 + s, 4.5, 0.75), Vector3(15.6 + s, 4.85, 0.75), 0.05, 0.03, Color("7a3f2c"), "trim", 6)
		_strut(Vector3(14.9, 7.1, 0.4), Vector3(16.3, 7.1, 0.4), 0.09, Color("6f767a"))
		_post_hit(Vector3(15.6, 0, 0.4), 0.2, 3.0)
		_light(Vector3(0, 3.4, 3.0), 13.0, Color("e6f1ff")))


func _board_ev(x: float) -> void:
	_box3("trim", Vector3(x - 0.55, 0, 0.45), Vector3(x + 0.55, 3.9, 0.7), Color("f3f5f5"), true)
	_face_q("trim", x - 0.55, x + 0.55, 2.7, 3.9, 0.706, Color("1f63c0"))
	_label("TRẠM SẠC", Vector3(x, 3.52, 0.72), Vector3.BACK, 0.22, 0.95, Color.WHITE, 90.0, 6)
	_label("XE ĐIỆN", Vector3(x, 3.18, 0.72), Vector3.BACK, 0.22, 0.95, Color.WHITE, 90.0, 6)
	_label("VINFAST", Vector3(x, 2.45, 0.72), Vector3.BACK, 0.18, 0.95, Color("1f63c0"), 70.0, 6)
	_label("24/7", Vector3(x, 2.12, 0.72), Vector3.BACK, 0.16, 0.8, Color("2c8f62"), 50.0, 6)


func _sheds_69() -> void:
	_at_station("s69")
	# nhà kho trắng vuông 6 m, diềm sóng (ảnh 9/2025)
	_on(Vector3(17.2, 0, -20.0), -PI * 0.5, func() -> void:
		var white := Color("e9ebea")
		_box3("wall", Vector3(-3.0, -0.2, -6.0), Vector3(3.0, 2.9, 0.0), white, true)
		_box3("wall", Vector3(-3.3, 2.9, -6.3), Vector3(3.3, 3.45, 0.5), PANEL)
		_wave(-3.3, 3.3, 2.9, 0.55, 0.506)
		_on(Vector3(3.3, 0, -2.9), PI * 0.5, func() -> void: _wave(-3.4, 3.4, 2.9, 0.55, 0.006))
		_on(Vector3(-3.3, 0, -2.9), -PI * 0.5, func() -> void: _wave(3.4, -3.4, 2.9, 0.55, 0.006))
		_leaf_door(-1.2, 0.0, 1.3, 2.2, Color("8a9296"), "KHO", false)
		_win(1.4, 1.1, 1.1, 1.0, -0.02, {"cols": 2, "reveal": white, "lit": 0.3}))
	# nhà mái trắng ba quả cầu thông gió (ảnh vệ tinh Google)
	_on(Vector3(12.4, 0, -33.4), -PI * 0.5, func() -> void:
		var white := Color("e4e6e4")
		_holed("wall", -5.2, 5.2, -0.2, 3.7, 0.0, 1.0, [[-1.7, 1.7, 0.0, 3.0]], white, true)
		_box3("steel", Vector3(-1.7, 0.0, -0.14), Vector3(1.7, 3.0, -0.08), Color("9aa3a8"), true)
		for k in 18:
			_face_q("bars", -1.7, 1.7, 0.16 * k + 0.06, 0.16 * k + 0.08, -0.076, Color("6c757a"))
		for x: float in [-3.5, 3.5]:
			_win(x, 1.2, 1.5, 1.2, -0.02, {"cols": 2, "reveal": white, "lit": 0.3})
		for s: float in [-1.0, 1.0]:
			_quad("wall", Vector3(s * 5.2, -0.2, -11.0), Vector3(s * 5.2, -0.2, 0), Vector3(s * 5.2, 3.7, 0), Vector3(s * 5.2, 3.7, -11.0), Vector3(s, 0, 0), white)
			_solid(Vector3(s * 5.2, -0.2, -11.0), Vector3(s * 5.2, -0.2, 0), Vector3(s * 5.2, 3.7, 0), Vector3(s * 5.2, 3.7, -11.0))
		_face_q("wall", -5.2, 5.2, -0.2, 3.7, -11.0, white, -1.0)
		_solid(Vector3(-5.2, -0.2, -11.0), Vector3(5.2, -0.2, -11.0), Vector3(5.2, 3.7, -11.0), Vector3(-5.2, 3.7, -11.0))
		_quad("sheet", Vector3(-5.6, 3.6, 0.5), Vector3(-5.6, 3.6, -11.4), Vector3(0, 4.7, -11.4), Vector3(0, 4.7, 0.5), Vector3(-0.19, 0.98, 0), Color("dcdfdf"))
		_quad("sheet", Vector3(5.6, 3.6, 0.5), Vector3(5.6, 3.6, -11.4), Vector3(0, 4.7, -11.4), Vector3(0, 4.7, 0.5), Vector3(0.19, 0.98, 0), Color("dcdfdf"))
		for z: float in [0.0, -11.0]:
			_tri("wall", Vector3(-5.2, 3.7, z), Vector3(5.2, 3.7, z), Vector3(0, 4.66, z), Vector3(0, 0, 1.0 if z == 0.0 else -1.0), white)
		for z: float in [-2.6, -5.5, -8.4]:
			_turned("steel", Vector3(0, 4.62, z), [[0.26, 0.0], [0.26, 0.2], [0.38, 0.34], [0.40, 0.52], [0.26, 0.70], [0.0, 0.76]], 12, Color("cfd4d6")))
	# tường rào xám và biển lớn PJICO ở rìa tây bắc
	_box3("plaster", Vector3(23.6, -0.6, -13.4), Vector3(23.85, 1.7, 3.4), Color("9a968c"), true)
	_on(Vector3(23.2, 0, -5.6), -PI * 0.5, func() -> void:
		for x: float in [-3.6, 0.0, 3.6]:
			_box3("steel", Vector3(x - 0.07, 0, -0.18), Vector3(x + 0.07, 5.7, -0.04), Color("8f969a"))
			_strut(Vector3(x, 3.4, -0.1), Vector3(x, 0.0, -1.0 + 0.6), 0.06, Color("8f969a"))
		_box3("trim", Vector3(-4.3, 1.9, -0.04), Vector3(4.3, 5.7, 0.04), Color("dfe3e4"))
		_face_q("trim", -4.2, 4.2, 2.6, 5.62, 0.046, Color("eef4f7"))
		_face_q("trim", -4.2, 4.2, 1.98, 2.6, 0.047, Color("1f63b8"))
		_label("PJICO", Vector3(-3.0, 5.2, 0.06), Vector3.BACK, 0.42, 1.8, BLUE, 160.0, 8)
		_label("PETROLIMEX", Vector3(2.9, 5.22, 0.06), Vector3.BACK, 0.26, 2.0, BLUE, 120.0, 6)
		_face_q("trim", -1.6, 1.5, 4.95, 5.45, 0.05, Color("2f86d6"))
		_label("Điểm bán Bảo hiểm", Vector3(-0.05, 5.2, 0.065), Vector3.BACK, 0.26, 2.9, Color.WHITE, 120.0, 6)
		for k in 4:
			var x := -3.15 + 2.1 * k
			_face_q("trim", x - 0.92, x + 0.92, 3.5, 4.75, 0.05, [Color("9cc4dd"), Color("c9b68a"), Color("8fb98c"), Color("a7b8c9")][k])
			_face_q("trim", x - 0.92, x + 0.92, 3.5, 3.95, 0.053, [Color("55626a"), Color("7a6a50"), Color("4d7a4b"), Color("4c78a4")][k])
			_box3("bars", Vector3(x - 0.5, 3.8, 0.053), Vector3(x + 0.45, 4.15, 0.056), [Color("c8402f"), Color("f0efe9"), Color("e6b13a"), Color("f0efe9")][k])
			_label(["Ô TÔ", "XE MÁY", "NHÀ Ở", "HÀNG HẢI"][k], Vector3(x, 3.25, 0.06), Vector3.BACK, 0.2, 1.6, Color("23376f"), 70.0, 5)
		_label("PETROLIMEX - CỬA HÀNG 69", Vector3(0, 2.3, 0.06), Vector3.BACK, 0.28, 7.6, Color.WHITE, 110.0, 6))


# ---------- Cửa hàng 25 ----------

const CLEAR25 := 3.95


func _canopy_25() -> void:
	_at_station("s25")
	const H := 0.95
	_canopy(-3.6, 3.6, -3.75, 0.0, CLEAR25, H, 2, 2)
	_wave(3.6, -3.6, CLEAR25 - 0.02, H, 0.006)
	_logo(2.75, CLEAR25 + H * 0.52, 0.01, 0.95, 0.12)
	_label("PETROLIMEX", Vector3(-1.35, CLEAR25 + H * 0.62, 0.02), Vector3.BACK, 0.36, 3.4, BLUE, 160.0, 10)
	_on(Vector3(-3.6, 0, -1.88), -PI * 0.5, func() -> void: _wave(1.87, -1.87, CLEAR25 - 0.02, H, 0.006))
	_on(Vector3(3.6, 0, -1.88), PI * 0.5, func() -> void: _wave(-1.87, 1.87, CLEAR25 - 0.02, H, 0.006))
	for x: float in [-2.35, 2.35]:
		_column(x, -1.9, 0.60, CLEAR25, 2.15, 0.62)
	_on(Vector3(0, 2.98, -1.9), 0.0, _name_board.bind(4.08, 0.80, "PETROLIMEX-CỬA HÀNG 25", "ĐC: SỐ 11 ĐƯỜNG HÀ SEN, ĐẶC KHU CÁT HẢI, HP"))
	# mái tôn thấp phía sau trên khung thép
	var rust := Color("9a5a48")
	for s: float in [1.0, -1.0]:
		_quad("sheet", Vector3(-3.75, 4.35 + 0.02 * s, -3.7), Vector3(3.95, 4.35 + 0.02 * s, -3.7), Vector3(3.95, 3.95 + 0.02 * s, -6.55), Vector3(-3.75, 3.95 + 0.02 * s, -6.55), Vector3(0, s, -0.14 * s).normalized(), rust if s > 0 else Color("a5a49d"))
	for z: float in [-4.1, -5.2, -6.35]:
		_strut(Vector3(-3.7, 4.26 + (z + 3.7) * 0.14, z), Vector3(3.9, 4.26 + (z + 3.7) * 0.14, z), 0.07, Color("b4683c"))
	for x: float in [-3.5, 3.7]:
		_strut(Vector3(x, 0, -6.35), Vector3(x, 3.95, -6.35), 0.09, Color("7f8588"))
		_strut(Vector3(x, 4.25, -3.7), Vector3(x, 3.9, -6.35), 0.07, Color("b4683c"))
		_post_hit(Vector3(x, 0, -6.35), 0.08, 3.0)
	_light(Vector3(-1.3, CLEAR25 - 0.5, 0.4), 10.0, Color("f4f7ff"))
	_light(Vector3(1.6, CLEAR25 - 0.5, -3.6), 9.0, Color("f4f7ff"))


func _pump_25() -> void:
	_at_station("s25")
	_island(-3.05, 3.05, -2.55, -1.25, 0.15, Color("a5764c"))
	var g := [["XĂNG E10 RON95-III", E10, "01", E10], ["XĂNG E10 RON95-III", E10, "02", E10], ["DO 0,001S-V", AQUA, "03", AQUA]]
	_on(Vector3(-0.1, 0.15, -1.9), 0.0, _pump.bind(1.86, 0.62, 2.3, g, "front", false))
	for x: float in [-2.35, 2.35]:
		_on(Vector3(x, 0, -1.9), 0.0, _tags.bind(0.0, 0.305, 0.60, 2.2))
	_on(Vector3(-2.65, 0, -1.9), -PI * 0.5, _banner.bind(0.0, 2.3, 0.004))
	# máy quay trên cột, bình chữa cháy đỏ lớn cạnh cột phải
	_strut(Vector3(-2.35, 2.9, -1.58), Vector3(-2.35, 2.86, -1.40), 0.04, Color("e6e8e8"))
	_box3("trim", Vector3(-2.41, 2.79, -1.50), Vector3(-2.29, 2.90, -1.26), Color("eef0f0"))
	for q: Array in [[1.55, -2.35, 1.0], [1.35, -2.4, 1.0], [2.0, -3.3, 1.6]]:
		_extinguisher(Vector3(q[0], 0.15 if q[2] < 1.2 else 0.02, q[1]), q[2])
	_drum(Vector3(1.75, 0.02, -0.9), 0.22, 0.42, Color("2d5fb0"))
	_hose([Vector3(2.3, 0.03, 0.4), Vector3(3.2, 0.03, 0.9), Vector3(3.5, 0.03, 0.2), Vector3(2.7, 0.03, -0.2), Vector3(2.2, 0.03, 0.5), Vector3(3.0, 0.03, 1.1), Vector3(3.8, 0.03, 0.6)], 0.022)
	_stool(Vector3(-1.75, 0.15, -1.6), 0.3, Color("2f62b8"))
	_stool(Vector3(-3.9, 0.02, 0.1), 0.35, Color("2f62b8"))
	_on(Vector3(0, 0.035, 0), 0.0, _drain.bind(-6.6, 4.4, 0.35, 0.3))


func _yard_25() -> void:
	# nền bê tông lộ sỏi, tựa sát mặt đất tới mép phố
	_drape("concrete", stations.s25.yard, 0.03, Color("8d877c"), 0.03)
	_at_station("s25")
	var old := Color("a8a49b")
	# tường đông: vữa xám cũ, trụ, bảng nội quy đỏ
	var a := Vector2(-7.85, -1.2)
	var b := Vector2(-10.3, -19.6)
	_on(Vector3(a.x, 0, a.y), -atan2((b - a).y, (b - a).x), func() -> void: # x chạy vào trong, mặt +z nhìn vào sân
		var l := a.distance_to(b)
		_box3("plaster", Vector3(0, -0.5, -0.2), Vector3(l, 2.15, 0), old, true)
		_box3("concrete", Vector3(0, 2.15, -0.26), Vector3(l, 2.25, 0.06), Color("8c877d"))
		for x: float in [0.15, 9.0]:
			_box3("plaster", Vector3(x - 0.16, -0.5, -0.24), Vector3(x + 0.16, 2.5, 0.05), old.lightened(0.05))
		_poster(6.6, 1.72, 0.0, 0.52, 0.85, SIGNAL, "QUY ĐỊNH", Color("ffe36a"), 7)
		for k in 6:
			var tier := 1 if k > 3 else 0
			_drum(Vector3(5.0 + 0.62 * (k % 4) + 0.3 * tier, 0.52 * tier, 0.42), 0.28, 0.52, [Color("234f9c"), Color("2c62b4")][k % 2]))
	# vách ngang có bảng quảng cáo du thuyền, cụm họng nhập xăng nắp xanh, đỏ, cuộn vòi xanh
	_on(Vector3(-7.6, 0, -13.2), 0.0, func() -> void:
		_box3("plaster", Vector3(-2.0, -0.4, -0.18), Vector3(1.5, 1.25, 0.0), Color("b5b1a7"), true)
		_box3("trim", Vector3(-1.5, 0.22, 0.0), Vector3(1.5, 1.2, 0.03), Color("f1f3f2"))
		for k in 6:
			_face_q("trim", -1.4 + 0.36 * (k % 3), -1.08 + 0.36 * (k % 3), 0.72 - 0.40 * (k / 3), 1.04 - 0.40 * (k / 3), 0.034, [Color("5d93a8"), Color("3f7f6a"), Color("8aa7b5")][k % 3])
		_label("DU THUYỀN", Vector3(0.75, 0.46, 0.045), Vector3.BACK, 0.24, 1.2, Color("c02a2a"), 40.0, 5)
		_label("LAN HẠ · HẠ LONG", Vector3(0.75, 0.86, 0.045), Vector3.BACK, 0.17, 1.2, Color("2b3f63"), 30.0, 4)
		for k in 4:
			var x := -0.6 + 0.55 * k
			var cap: Color = [Color("2f8f57"), Color("2f8f57"), SIGNAL, SIGNAL][k]
			_tube(Vector3(x, 0.0, -0.45), Vector3(x, 1.42, -0.45), 0.055, 0.055, Color("3f7f5c"), "steel", 8)
			_tube(Vector3(x, 1.42, -0.45), Vector3(x + 0.05, 1.50, -0.12), 0.055, 0.055, Color("3f7f5c"), "steel", 8)
			_turned("steel", Vector3(x + 0.05, 1.46, -0.08), [[0.10, 0.0], [0.10, 0.08], [0.0, 0.08]], 9, cap)
		_box3("trim", Vector3(-1.75, 0.0, -0.55), Vector3(-1.35, 1.5, -0.25), Color("9aa09f"))
		_turned("trim", Vector3(-1.55, 1.5, -0.4), [[0.24, 0.0], [0.24, 0.05], [0.13, 0.06], [0.13, 0.42], [0.24, 0.43], [0.24, 0.48], [0.0, 0.48]], 12, Color("2f74c4")))
	# ống thông hơi bể ngầm
	for k in 3:
		_tube(Vector3(-9.6 + 0.2 * k, 0, -14.6), Vector3(-9.6 + 0.2 * k, 4.9, -14.6), 0.03, 0.03, Color("b9bec0"), "steel", 6)
	# nắp bể trước dãy trụ
	for k in 3:
		_box3("steel", Vector3(-6.4 + 1.2 * k, 0.0, -8.4), Vector3(-5.5 + 1.2 * k, 0.06, -7.5), Color("6e7376"))
	# tường tây: vữa loang của nhà bên, bảng PJICO, biển chỉ xe máy, thang nhôm
	_on(Vector3(5.02, 0, -12.2), -PI * 0.5, func() -> void: # x chạy ra phía đường
		_box3("plaster", Vector3(-5.1, -0.4, -0.12), Vector3(5.6, 5.4, 0.0), Color("cdc6b4"), true)
		_box3("trim", Vector3(2.2, 1.75, 0.0), Vector3(4.6, 3.35, 0.05), Color("dfe4e6"))
		_face_q("trim", 2.25, 4.55, 1.8, 3.3, 0.054, Color("f2f6f8"))
		_face_q("trim", 2.25, 4.55, 1.8, 2.12, 0.057, Color("1f63b8"))
		_label("PJICO", Vector3(2.85, 3.08, 0.07), Vector3.BACK, 0.22, 0.9, BLUE, 60.0, 6)
		_label("PETROLIMEX", Vector3(3.95, 3.08, 0.07), Vector3.BACK, 0.16, 1.0, BLUE, 50.0, 5)
		for k in 2:
			var x := 2.85 + 1.12 * k
			_face_q("trim", x - 0.48, x + 0.48, 2.34, 2.88, 0.058, [Color("7fb0cf"), Color("b7a27c")][k])
			_box3("bars", Vector3(x - 0.3, 2.42, 0.058), Vector3(x + 0.3, 2.62, 0.062), [Color("f0f0ec"), Color("b8302a")][k])
			_label(["Ô TÔ", "XE MÁY"][k], Vector3(x, 2.22, 0.07), Vector3.BACK, 0.12, 0.8, Color("23376f"), 25.0, 4)
		_label("ĐIỂM BÁN BẢO HIỂM", Vector3(3.4, 1.96, 0.07), Vector3.BACK, 0.16, 2.1, Color.WHITE, 40.0, 4)
		_sign(3.4, 1.28, 0.0, 1.9, 0.5, "XE MÁY VÀO TRONG →", SIGNAL, Color("ffe36a"), 45.0)
		for e: float in [0.0, 0.38]: # thang nhôm dựng tường
			_strut(Vector3(0.9 + e, 0.0, 0.75), Vector3(0.9 + e, 4.4, 0.06), 0.05, Color("c5cacc"))
		for k in 13:
			_strut(Vector3(0.9, 0.3 + 0.31 * k, 0.75 - 0.049 * k), Vector3(1.28, 0.3 + 0.31 * k, 0.75 - 0.049 * k), 0.03, Color("c5cacc")))
	_extinguisher(Vector3(4.6, 0.02, -7.4), 1.0)
	_box3("trim", Vector3(4.0, 0.0, -8.6), Vector3(4.7, 0.95, -8.0), Color("2f7d4f"))
	# mái lưới đen che bãi xe máy
	for q: Array in [[1.2, -7.4], [4.7, -7.4], [1.2, -13.4], [4.7, -13.4]]:
		_strut(Vector3(q[0], 0, q[1]), Vector3(q[0], 2.75, q[1]), 0.06, Color("6f7578"))
	for i in 4:
		for j in 6:
			var h := func(u: int, v: int) -> Vector3: return Vector3(1.2 + 3.5 * u / 4.0, 2.75 - 0.22 * sin(PI * u / 4.0) * sin(PI * v / 6.0) - 0.05 * ((u + v) % 2), -7.4 - 6.0 * v / 6.0)
			_quad("plain", h.call(i, j), h.call(i + 1, j), h.call(i + 1, j + 1), h.call(i, j + 1), Vector3.UP, Color("4c4e4b").darkened(0.1 * ((i + j) % 2)))


func _shop_25() -> void:
	_at_station("s25")
	const Z := -14.7 # mặt trước
	const B := -22.2
	const L := -8.9
	const R := 1.5
	var blue := Color("5f8fcf")
	var cream := Color("e2ddcf")
	_box3("concrete", Vector3(L, -0.4, B), Vector3(R, 0.10, Z + 0.5), Color("a29c91"))
	_solid(Vector3(L, 0.10, B), Vector3(R, 0.10, B), Vector3(R, 0.10, Z + 0.5), Vector3(L, 0.10, Z + 0.5))
	_solid(Vector3(L, 0.0, Z + 0.75), Vector3(R, 0.0, Z + 0.75), Vector3(R, 0.10, Z + 0.5), Vector3(L, 0.10, Z + 0.5))
	for q: Array in [[Vector3(L, 0, B), Vector3(L, 0, Z), 1.0], [Vector3(R, 0, B), Vector3(R, 0, Z), -1.0], [Vector3(L, 0, B), Vector3(R, 0, B), 0.0]]:
		var u := Vector3(0, 3.0 if q[2] != 0.0 else 3.5, 0)
		var n := Vector3(q[2], 0, 0) if q[2] != 0.0 else Vector3.BACK
		_quad("wall", q[0], q[1], q[1] + u, q[0] + u, n, cream)
		_quad("plaster", q[0] - n * 0.12, q[1] - n * 0.12, q[1] + u - n * 0.12, q[0] + u - n * 0.12, -n, Color("b9b4a7"))
		_solid(q[0], q[1], q[1] + u, q[0] + u)
	# mái tôn xanh nhạt dốc ra trước, đà thép
	for s: float in [1.0, -1.0]:
		_quad("sheet", Vector3(L - 0.3, 3.62 + 0.02 * s, B - 0.3), Vector3(R + 0.3, 3.62 + 0.02 * s, B - 0.3), Vector3(R + 0.3, 2.95 + 0.02 * s, Z + 1.0), Vector3(L - 0.3, 2.95 + 0.02 * s, Z + 1.0), Vector3(0, s, 0.08 * s).normalized(), blue if s > 0 else blue.lightened(0.25))
	for k in 4:
		var x := lerpf(L + 0.1, R - 0.1, k / 3.0)
		_strut(Vector3(x, 0.1, Z + 0.1), Vector3(x, 3.0, Z + 0.1), 0.09, Color("7f8588"))
		_strut(Vector3(x, 2.93, Z + 0.9), Vector3(x, 3.52, B), 0.07, Color("7f8588"))
	_box3("trim", Vector3(L, 2.62, Z + 0.96), Vector3(R, 2.92, Z + 1.0), BLUE)
	_label("DẦU NHỜN - GAS PETROLIMEX", Vector3((L + R) * 0.5, 2.77, Z + 1.02), Vector3.BACK, 0.2, 6.0, Color.WHITE, 60.0, 5)
	_on(Vector3(0, 0.1, 0), 0.0, func() -> void:
		_oil_rack(-7.3, B + 0.4, 2.4, 2.1, 4)
		_oil_rack(-4.6, B + 0.4, 2.4, 2.1, 4)
		_oil_rack(-1.9, B + 0.4, 2.4, 2.1, 4)
		_oil_rack(-0.4, Z - 0.6, 1.9, 1.5, 3)
		_desk(-5.6, Z - 2.6, 1.7, 0.7, Color("7a5236"))
		_monitor(-5.8, 0.77, Z - 2.7, -1.0)
		_stool(Vector3(-5.6, 0, Z - 3.6), 0.0, Color("2f62b8"))
		for k in 10:
			_gas(Vector3(-8.5 + 0.35 * (k % 5), 0.0, Z - 0.4 - 0.36 * (k / 5)), Color("2f63b5") if k % 3 else Color("b8bdbf"))
		_tube_lamp(-3.7, 3.05, Z - 2.4, 1.2, false, 9.0, Color("f2f6ff")))
	# bảng đỏ khu vực nguy hiểm và giờ bán hàng, đứng trước hiên (ảnh 2026)
	_on(Vector3(-0.4, 0.03, -11.6), 0.0, func() -> void:
		_board2(2.5, 0.55, 1.15, SIGNAL, Color("8f9598"), [["KHU VỰC NGUY HIỂM CHÁY, NỔ", 0.2, Color("ffe36a")], ["CẤM LỬA · CẤM HÚT THUỐC", 0.13, Color.WHITE], ["CẤM SỬ DỤNG ĐIỆN THOẠI", 0.13, Color.WHITE]]))
	_on(Vector3(-1.7, 0.03, -12.3), 0.0, func() -> void:
		_board2(1.7, 2.05, 0.75, Color("eef1f0"), Color("8f9598"), [["GIỜ BÁN HÀNG", 0.17, Color("23376f")], ["5h - 23h", 0.24, Color("23376f")]]))


## Nhà trắng phía đông sau tường (ảnh 9/2026): hàng hiên cột chạm, gờ phào, mái tôn xanh (flycam). Chiều cao ESTIMATED.
func _house_25() -> void:
	_at_station("s25")
	_on(Vector3(-14.0, 0.2, -5.4), deg_to_rad(18.3), func() -> void:
		var white := Color("f1f0eb")
		const W := 4.5
		const D := 12.4
		const T := 7.6
		_box3("wall", Vector3(-W, -0.8, -D), Vector3(W, 0.35, 0.0), Color("d8d5cc"), true)
		var xs := [[-2.7, 1.3], [0.0, 1.5, 2.4, 0.05], [2.7, 1.3]]
		_on(Vector3(0, 0.35, -2.6), 0.0, func() -> void:
			_elev(-W, W, 0.0, 2, 3.6, xs, {"wall": white, "sill": 0.95, "h": 1.75, "ledge": white.darkened(0.04), "frame": Color("6b4a35")})
			_solid(Vector3(-W, 0, 0), Vector3(W, 0, 0), Vector3(W, 7.2, 0), Vector3(-W, 7.2, 0)))
		for s: float in [-1.0, 1.0]:
			_on(Vector3(s * W, 0.35, -(D + 2.6) * 0.5), s * PI * 0.5, func() -> void:
				var half := (D - 2.6) * 0.5
				_elev(-half, half, 0.0, 2, 3.6, [[-2.6, 1.2], [1.6, 1.2]], {"wall": white, "sill": 0.95, "h": 1.6, "ledge": white.darkened(0.04)})
				_solid(Vector3(-half, 0, 0), Vector3(half, 0, 0), Vector3(half, 7.2, 0), Vector3(-half, 7.2, 0)))
		_face_q("wall", -W, W, 0.35, 7.55, -D, white, -1.0)
		# hiên trước: bốn cột chạm hoa, dầm phào nhiều lớp, lan can con tiện tầng hai
		for x: float in [-4.1, -1.45, 1.45, 4.1]:
			_turned("wall", Vector3(x, 0.35, -0.35), [[0.27, 0.0], [0.27, 0.25], [0.20, 0.32], [0.18, 2.35], [0.20, 2.45], [0.17, 2.55], [0.30, 2.95]], 12, white)
			_box3("wall", Vector3(x - 0.33, 3.28, -0.68), Vector3(x + 0.33, 3.45, -0.02), white)
			for k in 8: # lá chạm đầu cột
				var o := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0))
				_strut(Vector3(x, 2.92, -0.35) + o * 0.19, Vector3(x, 3.24, -0.35) + o * 0.34, 0.09, white.darkened(0.03))
			_post_hit(Vector3(x, 0.35, -0.35), 0.25, 3.0)
		_box3("wall", Vector3(-W - 0.1, 3.45, -2.6), Vector3(W + 0.1, 3.85, 0.0), white)
		_box3("trim", Vector3(-W - 0.2, 3.85, -2.6), Vector3(W + 0.2, 3.95, 0.12), white)
		_box3("trim", Vector3(-W - 0.3, 3.95, -2.6), Vector3(W + 0.3, 4.07, 0.24), white)
		for k in 30: # răng cưa dưới phào
			var x := -W + 2.0 * W * (k + 0.5) / 30.0
			_box3("trim", Vector3(x - 0.07, 3.72, 0.0), Vector3(x + 0.07, 3.85, 0.09), white.darkened(0.04))
		for k in 11: # hoa văn nổi trên dầm
			var x := -4.0 + 0.8 * k
			for q in 5:
				var o := Vector3(cos(TAU * q / 5.0), sin(TAU * q / 5.0), 0) * 0.09
				_strut(Vector3(x, 3.58, 0.015), Vector3(x, 3.58, 0.015) + o, 0.045, white.darkened(0.06))
		for k in 28:
			var x := -W + 0.2 + (2.0 * W - 0.4) * k / 27.0
			_turned("trim", Vector3(x, 4.07, -0.2), [[0.05, 0.0], [0.075, 0.18], [0.035, 0.36], [0.05, 0.62]], 6, white)
		_box3("trim", Vector3(-W, 4.69, -0.3), Vector3(W, 4.81, -0.1), white)
		for x: float in [-W + 0.02, 0.0, W - 0.02]:
			_box3("wall", Vector3(x - 0.16, 4.07, -0.36), Vector3(x + 0.16, 5.0, -0.04), white)
		for x: float in [-2.75, 2.75]: # đèn tường kiểu cổ
			_box3("bulb", Vector3(x - 0.08, 2.35, -2.55), Vector3(x + 0.08, 2.62, -2.42), Color("ffe3b0"))
			_box3("steel", Vector3(x - 0.1, 2.62, -2.6), Vector3(x + 0.1, 2.68, -2.38), Color("26282a"))
		# mái tôn xanh hai dốc
		_box3("trim", Vector3(-W - 0.35, T - 0.1, -D - 0.3), Vector3(W + 0.35, T + 0.12, -2.2), white)
		for s: float in [-1.0, 1.0]:
			_quad("sheet", Vector3(s * (W + 0.5), T + 0.12, -2.0), Vector3(s * (W + 0.5), T + 0.12, -D - 0.45), Vector3(0, T + 1.45, -D - 0.45), Vector3(0, T + 1.45, -2.0), Vector3(s * 0.26, 0.96, 0), Color("2f62c4"))
		for z: float in [-2.3, -D - 0.2]:
			_tri("wall", Vector3(-W - 0.2, T + 0.1, z), Vector3(W + 0.2, T + 0.1, z), Vector3(0, T + 1.36, z), Vector3(0, 0, 1.0 if z > -5.0 else -1.0), white))


## Nhà cũ phía tây: hai tầng, tường vữa loang, mái tôn đỏ sẫm hai dốc (flycam 07/2024). Mặt sau ESTIMATED.
func _west_25() -> void:
	_at_station("s25")
	_on(Vector3(7.25, 0.15, -7.3), 0.0, func() -> void:
		const W := 2.1
		const D := 10.0
		var old := Color("cdc6b4")
		var shut := Color("4f7f8a")
		_box3("concrete", Vector3(-W, -0.9, -D), Vector3(W, 0.12, 0.35), Color("9c968b"))
		_elev(-W, W, 0.12, 2, 2.75, [[-0.9, 1.5, 2.2, 0.0], [1.0, 1.0]], {"mat": "plaster", "wall": old, "sill": 0.95, "h": 1.3, "frame": shut, "shade": old.darkened(0.12), "skip": {"0:1": true}})
		_on(Vector3(W, 0, -D * 0.5), PI * 0.5, func() -> void: _elev(-D * 0.5, D * 0.5, 0.12, 2, 2.75, [[-2.8, 1.1], [0.6, 1.1], [3.4, 1.1]], {"mat": "plaster", "wall": old, "sill": 0.95, "h": 1.3, "frame": shut, "shade": old.darkened(0.12)}))
		_quad("plaster", Vector3(-W, 0, -D), Vector3(-W, 0, 0), Vector3(-W, 5.62, 0), Vector3(-W, 5.62, -D), Vector3(-1, 0, 0), old)
		_face_q("plaster", -W, W, 0.0, 5.62, -D, old, -1.0)
		_hit3(Vector3(-W, -0.6, -D), Vector3(W, 5.62, 0.0))
		for z: float in [0.0, -D]:
			_tri("plaster", Vector3(-W, 5.62, z), Vector3(W, 5.62, z), Vector3(0, 6.7, z), Vector3(0, 0, 1.0 if z == 0.0 else -1.0), old)
		for s: float in [-1.0, 1.0]:
			for f: float in [1.0, -1.0]:
				_quad("sheet", Vector3(s * (W + 0.3), 5.52 + 0.02 * f, 0.5), Vector3(s * (W + 0.3), 5.52 + 0.02 * f, -D - 0.4), Vector3(0, 6.76 + 0.02 * f, -D - 0.4), Vector3(0, 6.76 + 0.02 * f, 0.5), Vector3(s * 0.46 * f, 0.89 * f, 0), Color("6d3230") if f > 0 else Color("8a8178"))
		_quad("sheet", Vector3(-W, 2.75, 0.02), Vector3(W, 2.75, 0.02), Vector3(W, 2.4, 1.7), Vector3(-W, 2.4, 1.7), Vector3(0, 0.98, 0.2), Color("3f74c0"))
		for x: float in [-W + 0.1, W - 0.1]:
			_strut(Vector3(x, 0, 1.6), Vector3(x, 2.42, 1.6), 0.06, Color("7f8588")))


# ---------- xe, cây, người ----------

func _car_t(k: String, x: float, z: float, yaw: float) -> Transform3D:
	var o := _w(k, x, 0.02, z)
	var f := _w(k, x + sin(yaw), 0.02, z + cos(yaw)) - o
	return Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), o)


func _vehicles() -> void:
	var cars := []
	for q: Array in [[-1.2, -5.35, PI * 0.5, "eef0ee", 0], [-9.4, -7.2, 0.12, "c4501f", 1], [9.2, -9.6, 0.2, "8d9296", 1],
			[-20.0, -29.7, -PI * 0.5, "f0f1ef", 1], [-20.0, -37.1, -PI * 0.5, "2d4f8e", 2], [-20.0, -44.5, PI * 0.5, "f0f1ef", 3]]:
		cars.append([_car_t("s69", q[0], q[1], q[2]), Color(q[3]), q[4]])
	_cars_fine(cars, car_mat)
	var body := StaticBody3D.new()
	body.name = "CoachBody"
	add_child(body)
	var at := []
	for q: Array in [[19.6, -6.0, 0.05], [7.6, -30.0, PI + 0.04], [7.6, -44.0, PI]]:
		var t := _car_t("s69", q[0], q[1], q[2])
		at.append(t)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = HeavyModels.BULK[HeavyModels.COACH]
		shape.shape = box
		shape.transform = t.translated_local(Vector3(0, box.size.y * 0.5, 0))
		if StreetDetails.MODELS:
			body.add_child(shape)
		else:
			shape.free()
	if StreetDetails.MODELS:
		var coach := HeavyModels.heavy(HeavyModels.COACH)
		coach.surface_set_material(0, car_mat)
		_multi("PetrolCoach", coach, at, 90.0, 0.0, 900.0, true, PackedColorArray(), PackedColorArray([Color("e4dcc0"), Color("c22f2a"), Color("eceeec")]))
	var bikes := []
	for q: Array in [["s69", 0.2, -0.9, 1.3], ["s69", 4.0, -0.6, -1.4], ["s69", -14.0, -3.2, 2.6], ["s69", -13.9, -8.9, 2.9], ["s69", 8.9, -13.8, -2.6], ["s69", 9.6, -13.9, -2.8], ["s69", 10.3, -13.9, -2.5],
			["s25", 0.9, -0.1, 1.75], ["s25", 2.9, 3.4, -0.7], ["s25", -5.6, -5.6, 0.4]]:
		bikes.append(_car_t(q[0], q[1], q[2], q[3]))
	for k in 8: # bãi xe máy dưới mái lưới
		bikes.append(_car_t("s25", 3.45, -7.9 - 0.68 * k, PI * 0.5 + _rng.randf_range(-0.08, 0.08)))
	_bikes_fine(bikes, car_mat, "PetrolBikes")


func _plants_here() -> void:
	var trees := []
	for q: Array in [["s69", -7.0, -21.5, 1, 2.6, 5.6, 0.3], ["s69", 0.6, -19.4, 0, 2.2, 5.2, 1.1], ["s69", 13.4, -27.6, 0, 3.4, 7.2, 2.0], ["s69", 14.6, -46.0, 1, 3.8, 7.8, 0.8], ["s69", 20.2, -48.6, 0, 4.2, 8.4, 1.7], ["s69", 21.4, -42.6, 1, 3.4, 7.0, 0.1],
			["s25", -8.6, 1.4, 0, 3.4, 6.8, 0.6]]:
		trees.append(_spot(q[0], q[1], q[2]) + q.slice(3))
	for k in 22: # cây tạp dày hai bên và sau sân Cửa hàng 69 (ảnh vệ tinh); vị trí từng cây là trang trí
		var side := k % 3
		var x := [_rng.randf_range(-39.0, -31.5), _rng.randf_range(31.0, 41.0), _rng.randf_range(-22.0, 22.0)][side] as float
		var z := _rng.randf_range(-54.0, -8.0) if side < 2 else _rng.randf_range(-70.0, -63.0)
		trees.append(_spot("s69", x, z) + [k % 2, _rng.randf_range(2.6, 4.4), _rng.randf_range(5.4, 8.6), _rng.randf() * TAU])
	_grow(trees)
	for k in 70:
		var side := k % 3
		var x := [_rng.randf_range(-40.0, -30.0), _rng.randf_range(29.5, 42.0), _rng.randf_range(-24.0, 24.0)][side] as float
		var z := _rng.randf_range(-56.0, -4.0) if side < 2 else _rng.randf_range(-70.0, -61.5)
		var p := _w("s69", x, 0, z)
		_bush(Vector3(p.x, terrain.height_at(p.x, p.z) - 0.05, p.z), _rng.randf_range(0.8, 1.7))
	for q: Array in [[-7.6, -21.0], [-6.3, -22.2], [-7.9, -22.3], [0.2, -18.9], [1.1, -20.0]]:
		_bush(_w("s69", q[0], 0.25, q[1]), _rng.randf_range(0.5, 0.75))
	for k in 34:
		var x := _rng.randf_range(11.8, 23.2)
		var z := _rng.randf_range(-54.0, -26.0)
		if x > 11.6 and z < -27.2 and z > -39.6:
			continue
		_bush(_w("s69", x, 0.04, z), _rng.randf_range(0.45, 0.95))
	_finish_bushes("PetrolBush")


func _folk() -> void:
	var yaw := func(k: String, a: float) -> float: # góc trong khung cửa hàng (0 = nhìn ra đường) -> thế giới
		var s: Dictionary = stations[k]
		return atan2(float(s.z[0]), -float(s.z[1])) + PI + a
	var stand := func(k: String, kind: String, x: float, y: float, z: float, a: float, shirt: Color, talk := false) -> void:
		Crowd.add(kind, PackedVector3Array([_w(k, x, y, z)]), yaw.call(k, a), talk, shirt)
	stand.call("s69", "nam_so_mi", -1.35, 0.02, -3.95, PI, UNIFORM)
	stand.call("s69", "nam_so_mi", 0.35, 0.02, -1.9, 0.5, UNIFORM)
	stand.call("s69", "nam_tre", 1.25, 0.02, -0.4, PI + 0.4, Color("f2f2ee"), true)
	stand.call("s69", "nu_tre", 4.9, 0.02, -0.4, -2.2, Color("d59ab0"))
	stand.call("s69", "nam_so_mi", -20.6, 0.18, -6.0, PI * 0.5, UNIFORM)
	stand.call("s69", "nam_tre", -20.6, 0.03, -33.4, -PI * 0.5, Color("4a4c50"))
	Crowd.add("nu_tre", PackedVector3Array([_w("s69", -13.2, 0.02, 2.0), _w("s69", -13.2, 0.02, -15.0)]), 0.0, false, Color("5c8f6c"))
	Crowd.add("nam_so_mi", PackedVector3Array([_w("s69", 14.6, 0.02, 0.5), _w("s69", 14.6, 0.02, -21.0)]), 0.0, false, Color("a9c0d2"))
	stand.call("s25", "nam_so_mi", -1.35, 0.17, -1.45, 0.35, UNIFORM)
	stand.call("s25", "nam_so_mi", -4.7, 0.05, -0.8, 0.5, UNIFORM)
	stand.call("s25", "nam_tre", 2.1, 0.05, 0.75, PI + 0.6, Color("4a4c50"))
	stand.call("s25", "co_cho", 3.5, 0.03, 3.6, PI + 0.6, Color("7c5a86"))
	stand.call("s25", "nam_so_mi", -5.6, 0.12, -18.0, 0.0, UNIFORM)


## Lối đi thử (tests/check_catco.gd -- --part=petrol).
func _routes() -> void:
	var path := func(k: String, name_: String, pts: Array) -> void:
		var out := PackedVector3Array()
		for q: Array in pts:
			out.append(_w(k, q[0], float(q[2]) if q.size() > 2 else 0.0, q[1]))
		walk_paths.append([name_, out])
	path.call("s69", "cửa hàng 69: đường -> trước trụ bơm -> dọc mặt tiền", [[9.0, 7.5], [9.0, 1.0], [-6.0, 0.9], [-12.0, 0.9]])
	path.call("s69", "cửa hàng 69: làn giữa mái che", [[8.0, -5.4], [2.6, -6.6], [-3.0, -7.8], [-9.0, -7.8]])
	path.call("s69", "cửa hàng 69: sân -> bậc hiên -> gian bán hàng", [[-10.0, -1.1], [-14.2, -1.1], [-15.6, -1.1, 0.16], [-18.6, -1.1, 0.16], [-21.2, -1.4, 0.16]])
	path.call("s69", "cửa hàng 69: sân -> văn phòng", [[-10.0, -6.05], [-14.2, -6.05], [-15.6, -6.05, 0.16], [-17.0, -6.05, 0.16]])
	path.call("s69", "cửa hàng 69: sân sau -> trạm sạc", [[-12.0, -15.0], [-15.6, -24.0], [-15.6, -50.0]])
	path.call("s69", "cửa hàng 69: góc bắc -> rào cuối sân", [[14.0, 0.0], [13.6, -14.0], [4.4, -23.0], [3.4, -36.0], [3.4, -53.0]])
	var gy := func(x: float, z: float) -> Array:
		var p := _w("s25", x, 0, z)
		return [x, z, _h(Vector2(p.x, p.z)) + 0.03 - float(stations.s25.y)]
	path.call("s25", "cửa hàng 25: phố -> trước trụ bơm", [gy.call(-3.0, 9.0), gy.call(-3.0, 4.0), gy.call(-1.0, 1.2), gy.call(-5.6, 1.2)])
	path.call("s25", "cửa hàng 25: sân -> nhà bán hàng", [gy.call(-5.0, 2.0), gy.call(-4.6, -4.0), gy.call(-3.6, -9.6), gy.call(-3.6, -13.6), [-3.6, -14.6, 0.10], [-3.2, -17.2, 0.10]])
	path.call("s25", "cửa hàng 25: phố -> bãi xe máy", [gy.call(3.6, 4.6), gy.call(4.0, -4.6), gy.call(1.9, -6.8), gy.call(1.7, -12.6)])
