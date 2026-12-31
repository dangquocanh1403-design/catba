class_name QuocGym
extends SchoolCafes
## Phòng gym Quốc Fitness (tên do chủ dự án đặt), tools/gym.py -> data/gym.json: nhà, nội thất, 16 chỗ tập. Người chơi tập: scripts/gym_visit.gd.
## Kiểu dáng, kích thước máy theo máy phòng tập thương mại phổ biến (dài 1,2-2,3 m, ghế cao 0,45-0,5 m, đòn Olympic 2,2 m, bánh tạ 45 cm). TRANG TRÍ: vị trí, cách bày, người.
##
## Khung mỗi máy: gốc trên sàn, người tập nhìn về +z, tay trái ở +x. Tư thế ghi cho bên trái, bên phải đối xứng (GymPose). t = 0 lúc bắt đầu, 1 lúc gắng hết.

const GYM := "quoc-fitness"
const F := 0.15 # sàn
const HOT := Color("d8232a")
const JET := Color("17181b")
const STEEL_BLACK := Color("383b42") # khung máy sơn đen
const LEATHER_BLACK := Color("1b1c1f") # đệm da
const CHROME := Color("c9ced2")
const ROOM_DEEP := 21.6

## Mỗi máy: tên, cơ {nhóm: phần tác động}, mức tạ [nhẹ nhất, nặng nhất, bước], giây một lần, vị trí x, z trong phòng, góc quay (độ), chỗ đứng ra [x, z] trong khung máy.
const KINDS := {
	"day_nguc": {"name": "Ghế đẩy ngực", "work": {"nguc": 1.0, "tay_sau": 0.4, "vai": 0.3}, "kg": [20, 140, 10], "time": 2.6, "do": "ĐẨY NGỰC"},
	"ganh_ta": {"name": "Khung gánh tạ", "work": {"dui": 1.0, "mong": 0.8, "lung": 0.2}, "kg": [20, 180, 10], "time": 3.0, "do": "GÁNH TẠ (SQUAT)"},
	"keo_ta": {"name": "Sàn kéo tạ đất", "work": {"lung": 1.0, "mong": 0.7, "dui": 0.4}, "kg": [40, 200, 10], "time": 3.0, "do": "KÉO TẠ ĐẤT (DEADLIFT)"},
	"cuon_tay": {"name": "Ghế cuốn tay trước", "work": {"tay_truoc": 1.0}, "kg": [10, 60, 5], "time": 2.4, "do": "CUỐN TẠ ĐÒN"},
	"ta_don": {"name": "Giá tạ đơn", "work": {"tay_truoc": 0.9, "vai": 0.15}, "kg": [4, 40, 2], "time": 2.3, "do": "CUỐN TẠ ĐƠN"},
	"gap_bung": {"name": "Ghế gập bụng", "work": {"bung": 1.0}, "kg": [0, 25, 5], "time": 2.4, "do": "GẬP BỤNG"},
	"keo_xo": {"name": "Máy kéo xô", "work": {"lung": 1.0, "tay_truoc": 0.4}, "kg": [20, 120, 5], "time": 2.6, "do": "KÉO XÔ"},
	"cheo_cap": {"name": "Máy kéo cáp ngồi", "work": {"lung": 0.9, "tay_truoc": 0.4, "vai": 0.15}, "kg": [20, 120, 5], "time": 2.5, "do": "KÉO CÁP NGỒI"},
	"ep_nguc": {"name": "Máy ép ngực", "work": {"nguc": 1.0, "vai": 0.15}, "kg": [15, 100, 5], "time": 2.6, "do": "ÉP NGỰC"},
	"day_vai": {"name": "Máy đẩy vai", "work": {"vai": 1.0, "tay_sau": 0.4}, "kg": [10, 90, 5], "time": 2.5, "do": "ĐẨY VAI"},
	"cap_tay_sau": {"name": "Cáp kéo tay sau", "work": {"tay_sau": 1.0}, "kg": [10, 70, 5], "time": 2.2, "do": "KÉO CÁP TAY SAU"},
	"dap_dui": {"name": "Máy đạp đùi", "work": {"dui": 1.0, "mong": 0.6, "bap_chan": 0.2}, "kg": [40, 300, 20], "time": 2.8, "do": "ĐẠP ĐÙI"},
	"da_dui": {"name": "Máy đá đùi", "work": {"dui": 1.0}, "kg": [15, 100, 5], "time": 2.4, "do": "ĐÁ ĐÙI TRƯỚC"},
	"nhon_got": {"name": "Máy nhón bắp chân", "work": {"bap_chan": 1.0}, "kg": [20, 160, 10], "time": 1.9, "do": "NHÓN BẮP CHÂN"},
	"xa_don": {"name": "Xà đơn", "work": {"lung": 0.9, "tay_truoc": 0.6}, "kg": [0, 30, 5], "time": 2.8, "do": "HÍT XÀ"},
	"chay_bo": {"name": "Máy chạy bộ", "work": {"tim": 1.0, "bap_chan": 0.25, "dui": 0.15}, "kg": [6, 16, 1], "time": 2.0, "do": "CHẠY BỘ"},
}
const SPOTS := [
	["chay_bo", -4.35, -2.0, 0.0, 0.0, -1.35], ["chay_bo", -3.25, -2.0, 0.0, 0.0, -1.35],
	["day_nguc", -3.75, -5.6, 90.0, 0.0, 1.15], ["ganh_ta", -3.75, -8.5, 90.0, 0.0, 1.35], ["keo_ta", -3.7, -11.6, 90.0, 0.0, 1.35], ["cuon_tay", -3.9, -13.9, 90.0, 0.0, 1.4],
	["ta_don", -3.35, -16.8, -90.0, 0.0, -0.6], ["gap_bung", -3.9, -20.0, 90.0, 0.0, 1.35],
	["keo_xo", 3.3, -5.0, 90.0, 0.0, -1.0], ["cheo_cap", 2.95, -7.0, 90.0, 0.0, -0.9], ["ep_nguc", 3.95, -9.2, -90.0, 0.0, 1.35], ["day_vai", 3.95, -11.2, -90.0, 0.0, 1.25],
	["cap_tay_sau", 3.75, -13.0, 90.0, 0.0, -0.6], ["dap_dui", 3.55, -15.2, -90.0, 1.25, 0.2], ["da_dui", 4.0, -17.5, -90.0, 0.0, 1.45], ["nhon_got", 3.9, -19.8, 90.0, 0.0, -0.7],
	["xa_don", 0.0, -20.6, 0.0, 0.0, 0.75],
]

var stations: Array = [] # {kind, xf, out, parts: [{node, how, ...}]}
var _g_m := "" # đang dựng lưới rời thì mọi vật liệu là "_"
var _g_metal: StandardMaterial3D


static func load_gym() -> Dictionary:
	if not FileAccess.file_exists("res://data/gym.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/gym.json"))


func raise_gym(d: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	cafes = d
	setup(leaves, noise_tex, cars, 240197)
	_slanted = FontVariation.new()
	_slanted.base_font = ThemeDB.fallback_font
	_slanted.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	_g_metal = StandardMaterial3D.new()
	_g_metal.vertex_color_use_as_albedo = true
	_g_metal.vertex_color_is_srgb = true
	_g_metal.roughness = 0.38
	_g_metal.metallic_specular = 0.6
	_mass("Gym", _g_house, 900.0, 210.0)
	_mass("GymIn", _g_inside, 75.0, 60.0)
	_mass("GymMay", _g_machines, 60.0, 45.0)
	_finish_bushes("GymBush")
	_g_parts()
	_bikes_fine([_facing_t(GYM, -4.4, 1.6, 0.2), _facing_t(GYM, -3.7, 1.65, 0.1), _facing_t(GYM, -3.0, 1.6, 0.15)], car_mat, "GymBikes")
	var s: Dictionary = cafes.shops[GYM]
	var stand := func(kind: String, x: float, z: float, a: float, shirt: Color, talk := false) -> void:
		Crowd.add(kind, PackedVector3Array([_w(GYM, x, F, z)]), atan2(float(s.z[0]), -float(s.z[1])) + PI + a, talk, shirt)
	stand.call("nu_tre", 4.55, -2.1, -PI * 0.5, HOT)
	stand.call("nam_tre", 0.9, -12.0, PI * 0.6, JET, true)
	stand.call("nam_tre", 0.2, -12.5, PI * -0.35, Color("3d6fa8"), true)
	stand.call("nam_tre", -1.3, -10.1, -PI * 0.5, Color("8a8f96"))
	var out := PackedVector3Array([_on_ground(GYM, 0.6, 3.4), _on_ground(GYM, 0.6, 0.9)])
	for z: float in [-0.5, -6.0, -11.0, -17.0, -19.3]:
		out.append(_w(GYM, 0.45 if z > -10.0 or z < -14.0 else -0.6, F, z))
	walk_paths.append(["Quốc Fitness: phố -> cửa -> cuối phòng", out])


# ---------- nhà ----------

func _g_house() -> void:
	_cafe_at(GYM)
	const W := 5.3
	var dark := Color("2b2d32")
	_paving(-W, W, 0.0, float(cafes.shops[GYM].front), Color("8b8780"), Color("a9a59c"))
	_shell(-W, W, float(cafes.shops[GYM].back), F, 4.3, ROOM_DEEP, 9.3, [[-5.0, 5.0, F, 3.25]], dark, Color("dcdcd8"), "plain", Color("33353a"))
	_steps(-1.1, 1.9, F, 1, Color("6f6c66"))
	# mặt kính suốt, cửa giữa mở
	for q: Array in [[-5.0, -0.9], [1.7, 5.0]]:
		_face_q("clear", q[0], q[1], F + 0.12, 3.25, -0.07, Color.WHITE)
		_box3("trim", Vector3(q[0], F, -0.11), Vector3(q[1], F + 0.12, -0.03), JET)
		_hit3(Vector3(q[0], F, -0.11), Vector3(q[1], 3.25, -0.03))
	for x: float in [-5.0, -2.95, -0.94, 1.7, 3.35, 4.95]:
		_box3("trim", Vector3(x, F, -0.12), Vector3(x + 0.05, 3.25, -0.02), JET)
	_box3("trim", Vector3(-5.0, 2.5, -0.12), Vector3(5.0, 2.56, -0.02), JET)
	_face_q("clear", -0.9, 1.7, 2.56, 3.25, -0.07, Color.WHITE)
	_leaf(Vector3(-0.90, F, -0.07), PI * 0.5, 1.2, 2.34, JET)
	_leaf(Vector3(1.70, F, -0.07), PI * 0.5, 1.2, 2.34, JET)
	_box3("trim", Vector3(-4.95, 1.05, -0.055), Vector3(-0.95, 1.17, -0.045), HOT) # dải đỏ dán kính
	_say("KHỎE MỖI NGÀY", -2.95, 1.42, -0.045, 0.22, 3.2, Color.WHITE, 45.0, 6)
	_say("GYM - CARDIO - TẠ TỰ DO", 3.35, 1.42, -0.045, 0.16, 2.9, Color.WHITE, 45.0, 5)
	# biển lớn: nền đen, chữ đỏ trắng, quả tạ
	_signbox(-5.2, 5.2, 3.35, 5.15, 0.08, 0.18, JET, HOT)
	_say("QUỐC", -2.25, 4.42, 0.30, 0.86, 2.9, HOT, 220.0, 10, true)
	_say("FITNESS", 1.75, 4.42, 0.30, 0.86, 4.6, Color.WHITE, 220.0, 10, true)
	_say("PHÒNG TẬP GYM  -  ĐƯỜNG 1/4, CÁT BÀ", 0.4, 3.66, 0.30, 0.20, 7.6, Color("f1c232"), 90.0, 5)
	for e: float in [-1.0, 1.0]:
		var c := Vector3(-4.45 + 0.27 * e, 4.25, 0.32)
		_box3("trim", c - Vector3(0.045, 0.40, 0.02), c + Vector3(0.045, 0.40, 0.03), HOT)
		_box3("trim", c + Vector3(0.09 * e - 0.035, -0.27, -0.02), c + Vector3(0.09 * e + 0.035, 0.27, 0.03), Color.WHITE)
	_box3("trim", Vector3(-4.72, 4.21, 0.30), Vector3(-4.18, 4.29, 0.34), CHROME)
	_sign_lamps(-5.0, 5.0, 5.1, 0.1, 6)
	# tầng trên: băng kính, nan đứng, bảng quảng cáo
	_on(Vector3(0, 5.15, 0), 0.0, func() -> void:
		_elev(-W, W, 0.0, 1, 4.15, [[-3.45, 2.9, 2.5, 0.75], [0.0, 2.9, 2.5, 0.75], [3.45, 2.9, 2.5, 0.75]], {"wall": dark, "frame": JET, "cols": 3, "lit": 0.6, "ledge": HOT}))
	_holed("wall", -W, W, 4.3, 5.15, 0.0, 1.0, [], dark)
	for x: float in [-1.72, 1.72]:
		_box3("trim", Vector3(x - 0.09, 5.3, 0.0), Vector3(x + 0.09, 9.6, 0.22), HOT)
	_solid(Vector3(-W, 4.3, 0), Vector3(W, 4.3, 0), Vector3(W, 9.3, 0), Vector3(-W, 9.3, 0))
	_flat_top(-W, W, float(cafes.shops[GYM].back), 9.3, dark)
	_cafe_pot(Vector3(2.6, _low(2.6, 0.45), 0.45), 0.22, 0.42, JET, 0.7)
	_light(Vector3(0.0, 2.8, 1.6), 9.0, Color("fff2e0"))


func _g_inside() -> void:
	_cafe_at(GYM)
	const X := 5.13
	const R := -ROOM_DEEP
	# sàn cao su ghép tấm, lốm đốm
	for i in 10:
		for j in 21:
			var c := Vector3(-5.1 + 1.02 * i, F + 0.004, -0.2 - 1.02 * (j + 1))
			_top_q("plain", c.x + 0.008, c.x + 1.012, c.z + 0.008, c.z + 1.012, c.y, Color("2a2c30").lightened(0.025 * ((i * 7 + j * 3) % 3)))
			for k in 4:
				var p := c + Vector3(_rng.randf_range(0.08, 0.9), 0.002, _rng.randf_range(0.08, 0.9))
				_top_q("plain", p.x, p.x + 0.035, p.z, p.z + 0.03, p.y, HOT.darkened(0.25) if k == 0 else Color("6a6e75"))
	_top_q("plain", -0.1, 0.0, R + 1.8, -3.2, F + 0.007, HOT) # vạch đỏ chia lối đi
	# gương hai vách, dải đỏ, khẩu hiệu
	for s: float in [-1.0, 1.0]:
		_on(Vector3(X * s, 0, 0), -PI * 0.5 * s, func() -> void: # x khung con = z nhà * s
			for k in 11:
				var a := (-4.2 - 1.45 * k) * s
				var b := a - 1.42 * s
				_face_q("glass", minf(a, b), maxf(a, b), F + 0.35, 2.55, 0.012, Color("a9b9be"))
			var u := -4.1 * s
			var v := (R + 0.9) * s
			_box3("trim", Vector3(minf(u, v), 2.58, 0.0), Vector3(maxf(u, v), 2.72, 0.02), HOT)
			_say("KHÔNG BỎ CUỘC" if s < 0.0 else "MẠNH HƠN HÔM QUA", -9.5 * s, 3.35, 0.02, 0.55, 7.5, JET, 40.0, 10, true)
			_say("QUỐC FITNESS", -17.0 * s, 3.35, 0.02, 0.45, 4.5, HOT, 40.0, 10, true))
	_face_q("wall", -X, X, F, 4.15, R + 0.012, Color("24262b"))
	_say("QUỐC FITNESS", 0.0, 3.35, R + 0.03, 0.62, 7.0, Color.WHITE, 45.0, 10, true)
	_box3("trim", Vector3(-3.6, 2.85, R + 0.01), Vector3(3.6, 2.91, R + 0.03), HOT)
	# quầy lễ tân bên phải cửa, tủ nước, kệ khăn
	_cafe_counter(3.0, 3.55, -3.4, -1.1, F, 1.08, JET, Color("d9dadb"))
	_on(Vector3(3.0, 0, -2.25), -PI * 0.5, func() -> void: _say("QUỐC FITNESS", 0, F + 0.62, 0.02, 0.22, 1.7, HOT, 25.0, 6, true))
	_on(Vector3(3.28, F + 1.08, -1.7), PI * 0.5, func() -> void: _monitor(0, 0, 0, 1.0))
	_fridge(Vector3(4.8, F, -3.45), -PI * 0.5, HOT, "NƯỚC UỐNG")
	_on(Vector3(X, 0, -1.7), -PI * 0.5, func() -> void:
		for i in 4:
			_say(["BẢNG GIÁ", "Vé ngày  30.000", "Khăn, nước lọc miễn phí", "Tập xong trả tạ về chỗ"][i], 0, F + 2.55 - 0.24 * i, 0.03, 0.17 if i == 0 else 0.12, 1.9, HOT if i == 0 else JET, 22.0, 4))
	# ghế nghỉ, bình nước, bóng tập, tạ ấm ở cuối phòng
	_box3("plain", Vector3(1.9, F + 0.40, R + 0.15), Vector3(3.0, F + 0.47, R + 0.55), LEATHER_BLACK)
	for x: float in [2.0, 2.9]:
		_box3("trim", Vector3(x - 0.03, F, R + 0.2), Vector3(x + 0.03, F + 0.40, R + 0.5), STEEL_BLACK)
	_hit3(Vector3(1.9, F, R + 0.15), Vector3(3.0, F + 0.47, R + 0.55))
	for k in 3:
		_on(Vector3(-2.3 + 0.62 * k, 0, 0), 0.0, func() -> void: _g_ball(Vector3(0, F + 0.30, R + 0.38), 0.30, [Color("3f6f9f"), HOT, Color("8a8f96")][k]))
	_hit3(Vector3(-2.6, F, R + 0.05), Vector3(-0.75, F + 0.6, R + 0.68))
	# quạt, đèn tuýp dài
	for z: float in [-3.0, -8.0, -13.0, -18.0]:
		for x: float in [-2.6, 2.6]:
			_tube_lamp(x, 4.14, z, 3.6, true)
		_light(Vector3(0.0, 3.5, z), 8.5, Color("fff6ea"))
	_fan(0.0, 4.16, -6.0, 0.3)
	_fan(0.0, 4.16, -15.0, 0.9)


func _g_ball(c: Vector3, r: float, col: Color) -> void:
	var prof := []
	for k in 11:
		prof.append([sin(PI * k / 10.0) * r, -cos(PI * k / 10.0) * r])
	_turned("trim", c, prof, 18, col)


# ---------- bộ phận máy ----------

func _g_mt(n: String) -> String:
	return _g_m if _g_m != "" else n


## Thanh thép hộp từ a tới b.
func _g_beam(a: Vector3, b: Vector3, r := 0.032, col := STEEL_BLACK) -> void:
	_tube(a, b, r, r, col, _g_mt("trim"), 8)


func _g_rod(a: Vector3, b: Vector3, r := 0.014, col := CHROME) -> void:
	_tube(a, b, r, r, col, _g_mt("steel"), 10)


## Đệm da có viền đỏ dưới, tâm `c`, nửa cỡ `h`, nghiêng `tip` độ quanh trục x.
func _g_pad(c: Vector3, h: Vector3, tip := 0.0) -> void:
	var keep := _xf
	_xf = _xf * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tip)), c)
	_box3(_g_mt("plain"), -h, h, LEATHER_BLACK)
	_box3(_g_mt("trim"), Vector3(-h.x * 0.94, -h.y - 0.012, -h.z * 0.97), Vector3(h.x * 0.94, -h.y, h.z * 0.97), HOT)
	_xf = keep


## Bánh tạ, trục x, tâm `c`.
func _g_plate(c: Vector3, r := 0.225, w := 0.045, col := JET) -> void:
	if col == JET: # bánh đen: sáng hơn chút cho thấy mặt bánh
		col = Color("3b3e44")
	var h := Vector3(w * 0.5, 0, 0)
	for e: float in [-1.0, 1.0]: # _tube chỉ bịt một đầu nên dựng từ giữa ra hai phía
		_tube(c, c + h * e, r, r, col, _g_mt("trim"), 22)
		_tube(c, c + h * 1.12 * e, r * 0.80, r * 0.80, col.lightened(0.10), _g_mt("trim"), 18)
		_tube(c, c + h * 1.3 * e, 0.05, 0.05, CHROME, _g_mt("steel"), 12)


## Đòn tạ trục x, tâm ở gốc; `plates`: bán kính từng bánh mỗi bên.
func _g_barbell(half: float, inner: float, plates: Array, hues: Array) -> void:
	_g_rod(Vector3(-half, 0, 0), Vector3(half, 0, 0))
	for e: float in [-1.0, 1.0]:
		_g_rod(Vector3(e * inner, 0, 0), Vector3(e * half, 0, 0), 0.025)
		_g_rod(Vector3(e * (inner - 0.02), 0, 0), Vector3(e * inner, 0, 0), 0.038)
		var x := inner + 0.03
		for k in plates.size():
			_g_plate(Vector3(e * x, 0, 0), plates[k], 0.045, hues[k % hues.size()])
			x += 0.052
		_g_rod(Vector3(e * x, 0, 0), Vector3(e * (x + 0.035), 0, 0), 0.036, Color("8d9396"))


func _g_dumbbell(r := 0.07) -> void:
	_g_rod(Vector3(-0.09, 0, 0), Vector3(0.09, 0, 0), 0.015)
	for e: float in [-1.0, 1.0]:
		_tube(Vector3(e * 0.07, 0, 0), Vector3(e * (0.09 + r * 1.1), 0, 0), r, r, JET, _g_mt("trim"), 6)
		_tube(Vector3(e * (0.09 + r * 1.1), 0, 0), Vector3(e * (0.094 + r * 1.1), 0, 0), r * 0.55, r * 0.55, HOT, _g_mt("trim"), 10)


## Khung cột tạ khối: hai cột, xà trên, thanh dẫn, vỏ che; tâm chân ở `c`, phần khối đứng yên cao `low`.
func _g_tower(c: Vector3, h := 2.15, w := 0.30, low := 0.55) -> void:
	for e: float in [-1.0, 1.0]:
		_g_beam(c + Vector3(e * w, 0, 0), c + Vector3(e * w, h, 0), 0.036)
		_g_rod(c + Vector3(e * 0.10, 0.08, 0), c + Vector3(e * 0.10, h - 0.08, 0), 0.011)
	_g_beam(c + Vector3(-w, h, 0), c + Vector3(w, h, 0), 0.036)
	_g_beam(c + Vector3(-w, 0.05, 0), c + Vector3(w, 0.05, 0), 0.036)
	for k in int(low / 0.058):
		_box3("trim", c + Vector3(-0.19, 0.09 + 0.058 * k, -0.07), c + Vector3(0.19, 0.142 + 0.058 * k, 0.07), JET)
		_box3("trim", c + Vector3(-0.02, 0.105 + 0.058 * k, -0.074), c + Vector3(0.02, 0.127 + 0.058 * k, 0.074), Color("e8e8e6"))
	_hit3(c + Vector3(-w - 0.04, 0, -0.10), c + Vector3(w + 0.04, h, 0.10))


## Phần khối tạ được nhấc lên.
func _g_stack_up() -> void:
	for k in 5:
		_box3("_", Vector3(-0.19, 0.058 * k, -0.07), Vector3(0.19, 0.052 + 0.058 * k, 0.07), JET)
	_g_rod(Vector3(0, 0.29, 0), Vector3(0, 0.42, 0), 0.012)
	_box3("_", Vector3(-0.045, 0.02, 0.07), Vector3(0.045, 0.034, 0.12), Color("f1c232"))


func _g_pulley(c: Vector3, r := 0.055) -> void:
	_tube(c - Vector3(0.014, 0, 0), c + Vector3(0.014, 0, 0), r, r, Color("4b4f55"), _g_mt("trim"), 14)


func _g_seat(y: float, z: float, back := true, lean := -8.0) -> void:
	_g_pad(Vector3(0, y - 0.04, z), Vector3(0.19, 0.035, 0.20))
	_g_beam(Vector3(0, 0.04, z), Vector3(0, y - 0.08, z), 0.04)
	if back:
		_g_pad(Vector3(0, y + 0.36, z - 0.215), Vector3(0.17, 0.33, 0.035), lean)
		_g_beam(Vector3(0, 0.04, z - 0.36), Vector3(0, y + 0.55, z - 0.33), 0.036)
	_hit3(Vector3(-0.19, 0, z - 0.25), Vector3(0.19, y, z + 0.2))


func _g_base(z0: float, z1: float, w := 0.32) -> void:
	_g_beam(Vector3(0, 0.04, z0), Vector3(0, 0.04, z1), 0.036)
	for z: float in [z0, z1]:
		_g_beam(Vector3(-w, 0.035, z), Vector3(w, 0.035, z), 0.034)


func _g_title(text: String, y: float, z: float, yaw := PI) -> void:
	_on(Vector3(0, y, z), yaw, func() -> void:
		_box3("trim", Vector3(-0.24, -0.06, 0.0), Vector3(0.24, 0.06, 0.012), HOT)
		_say(text, 0, 0, 0.018, 0.055, 0.44, Color.WHITE, 9.0, 3))


func _g_machines() -> void:
	for s: Array in SPOTS:
		_cafe_at(GYM)
		_xf = _xf * Transform3D(Basis(Vector3.UP, deg_to_rad(s[3])), Vector3(s[1], F + 0.006, s[2]))
		call("_" + str(s[0]))


func _day_nguc() -> void:
	_g_pad(Vector3(0, 0.42, 0.02), Vector3(0.15, 0.035, 0.62))
	_g_base(-0.55, 0.60, 0.28)
	_g_beam(Vector3(0, 0.04, 0.45), Vector3(0, 0.38, 0.45), 0.04)
	for e: float in [-1.0, 1.0]:
		_g_beam(Vector3(e * 0.56, 0.03, -0.75), Vector3(e * 0.56, 1.22, -0.52), 0.036)
		_g_beam(Vector3(e * 0.56, 0.035, -0.95), Vector3(e * 0.56, 0.035, -0.25), 0.034)
		_box3("steel", Vector3(e * 0.56 - 0.03, 1.07, -0.53), Vector3(e * 0.56 + 0.03, 1.085, -0.42), CHROME)
		_box3("steel", Vector3(e * 0.56 - 0.03, 1.07, -0.43), Vector3(e * 0.56 + 0.03, 1.14, -0.41), CHROME)
		for k in 2:
			_g_plate(Vector3(e * (0.64 + 0.05 * k), 0.42, -0.70), 0.225 - 0.05 * k, 0.045, [JET, Color("2f5f9e")][k])
	_g_beam(Vector3(-0.56, 0.28, -0.70), Vector3(0.56, 0.28, -0.70), 0.034)
	_hit3(Vector3(-0.17, 0, -0.6), Vector3(0.17, 0.45, 0.62))
	_hit3(Vector3(-0.62, 0, -0.85), Vector3(0.62, 1.2, -0.42))


func _ganh_ta() -> void:
	for e: float in [-1.0, 1.0]:
		for z: float in [-0.62, 0.62]:
			_g_beam(Vector3(e * 0.60, 0.0, z), Vector3(e * 0.60, 2.35, z), 0.04)
		for y: float in [0.05, 2.32]:
			_g_beam(Vector3(e * 0.60, y, -0.62), Vector3(e * 0.60, y, 0.62), 0.038)
		_g_beam(Vector3(e * 0.60, 0.62, -0.62), Vector3(e * 0.60, 0.62, 0.62), 0.024, HOT) # thanh an toàn
		_box3("steel", Vector3(e * 0.60 - 0.035, 1.34, -0.60), Vector3(e * 0.60 + 0.035, 1.36, -0.46), CHROME)
		for k in 3:
			_g_plate(Vector3(e * 0.70, 0.35 + 0.55 * k, 0.62), 0.225 - 0.03 * k, 0.05, [JET, HOT, Color("f1c232")][k])
			_g_rod(Vector3(e * 0.60, 0.35 + 0.55 * k, 0.62), Vector3(e * 0.80, 0.35 + 0.55 * k, 0.62), 0.024)
		_hit3(Vector3(e * 0.60 - 0.05, 0, -0.66), Vector3(e * 0.60 + 0.05, 2.35, -0.56))
		_hit3(Vector3(e * 0.60 - 0.05, 0, 0.56), Vector3(e * 0.60 + 0.05, 2.35, 0.66))
	for z: float in [-0.62, 0.62]:
		_g_beam(Vector3(-0.60, 2.32, z), Vector3(0.60, 2.32, z), 0.036, HOT if z > 0.0 else STEEL_BLACK)
	_g_beam(Vector3(-0.60, 0.05, -0.62), Vector3(0.60, 0.05, -0.62), 0.036)


func _keo_ta() -> void:
	_box3("wood", Vector3(-0.55, 0, -0.75), Vector3(0.55, 0.02, 0.85), Color("b48a5c"))
	for e: float in [-1.0, 1.0]:
		_box3("plain", Vector3(minf(e * 0.56, e * 1.20), 0, -0.75), Vector3(maxf(e * 0.56, e * 1.20), 0.022, 0.85), Color("17181a"))
	_g_say_floor("QUỐC FITNESS", Vector3(0, 0.026, 0.62))


func _g_say_floor(text: String, p: Vector3) -> void:
	_label(text, p, Vector3.UP, 0.14, 0.95, Color("3a2a1a"), 15.0, 4)


func _cuon_tay() -> void:
	_g_base(-0.25, 0.62)
	_g_seat(0.46, -0.08, false)
	_g_pad(Vector3(0, 0.74, 0.34), Vector3(0.30, 0.035, 0.24), 50.0)
	_g_beam(Vector3(0, 0.04, 0.42), Vector3(0, 0.72, 0.36), 0.04)
	for e: float in [-1.0, 1.0]:
		_g_beam(Vector3(e * 0.30, 0.45, 0.50), Vector3(e * 0.30, 0.66, 0.66), 0.024)
		_g_beam(Vector3(e * 0.30, 0.45, 0.50), Vector3(0, 0.45, 0.44), 0.024)
		_box3("steel", Vector3(e * 0.30 - 0.02, 0.65, 0.60), Vector3(e * 0.30 + 0.02, 0.665, 0.70), CHROME)
	_hit3(Vector3(-0.32, 0, 0.15), Vector3(0.32, 0.85, 0.66))


func _ta_don() -> void: # người đứng nhìn vào giá và gương
	for e: float in [-1.0, 1.0]:
		_g_beam(Vector3(e * 1.35, 0, 0.90), Vector3(e * 1.35, 1.05, 1.42), 0.04)
		_g_beam(Vector3(e * 1.35, 0.03, 0.85), Vector3(e * 1.35, 0.03, 1.50), 0.036)
		_g_beam(Vector3(e * 1.35, 0.03, 1.46), Vector3(e * 1.35, 1.05, 1.42), 0.036)
	for t in 3:
		var y := 0.28 + 0.36 * t
		var z := 0.95 + 0.18 * t
		_quad("trim", Vector3(-1.38, y, z - 0.12), Vector3(1.38, y, z - 0.12), Vector3(1.38, y + 0.10, z + 0.14), Vector3(-1.38, y + 0.10, z + 0.14), Vector3(0, 0.93, -0.36), STEEL_BLACK)
		_g_beam(Vector3(-1.38, y, z - 0.12), Vector3(1.38, y, z - 0.12), 0.02, HOT)
		for k in 9:
			var r := 0.085 - 0.012 * t - 0.002 * k
			if t == 2 and (k == 4 or k == 5): # đôi tạ người chơi cầm, dựng rời
				continue
			_on(Vector3(-1.20 + 0.30 * k, y + 0.05 + r, z), PI * 0.5, func() -> void: _g_dumbbell(r))
	_hit3(Vector3(-1.42, 0, 0.80), Vector3(1.42, 1.2, 1.52))


func _gap_bung() -> void:
	_xf = _xf
	_g_pad(Vector3(0, 0.50, -0.20), Vector3(0.15, 0.035, 0.62), -14.0)
	_g_base(-0.75, 0.55, 0.28)
	_g_beam(Vector3(0, 0.04, 0.45), Vector3(0, 0.98, 0.42), 0.04)
	_g_beam(Vector3(0, 0.04, -0.65), Vector3(0, 0.33, -0.65), 0.036)
	for q: Array in [[0.80, 0.40], [0.46, 0.62]]: # con lăn đệm kẹp chân
		_tube(Vector3(-0.24, q[0], q[1]), Vector3(0.24, q[0], q[1]), 0.055, 0.055, LEATHER_BLACK, "plain", 12)
	_g_beam(Vector3(0, 0.40, 0.44), Vector3(0, 0.46, 0.62), 0.024)
	_hit3(Vector3(-0.17, 0, -0.8), Vector3(0.17, 0.55, 0.65))


func _keo_xo() -> void:
	_g_tower(Vector3(0, 0, 1.30))
	_g_seat(0.50, 0.0, false)
	_g_base(-0.15, 1.30)
	_g_beam(Vector3(0, 0.04, 0.36), Vector3(0, 0.72, 0.36), 0.034)
	_tube(Vector3(-0.26, 0.73, 0.34), Vector3(0.26, 0.73, 0.34), 0.062, 0.062, LEATHER_BLACK, "plain", 12)
	for x: float in [-0.05, 0.05]:
		_g_beam(Vector3(x, 2.15, 1.30), Vector3(x, 2.22, 0.12), 0.026)
	_g_pulley(Vector3(0, 2.16, 0.18))
	_g_pulley(Vector3(0, 2.12, 1.22))
	_g_rod(Vector3(0, 2.20, 0.18), Vector3(0, 2.17, 1.22), 0.005, JET)
	_g_title("KÉO XÔ", 1.6, 1.19)


func _cheo_cap() -> void:
	_g_tower(Vector3(0, 0, 1.62), 1.95)
	_g_pad(Vector3(0, 0.34, 0.05), Vector3(0.17, 0.035, 0.45))
	_g_base(-0.35, 1.60)
	_g_beam(Vector3(0, 0.04, -0.2), Vector3(0, 0.30, -0.2), 0.036)
	_g_beam(Vector3(0, 0.04, 0.35), Vector3(0, 0.30, 0.35), 0.036)
	for e: float in [-1.0, 1.0]:
		_quad("trim", Vector3(e * 0.17 - 0.09, 0.24, 0.80), Vector3(e * 0.17 + 0.09, 0.24, 0.80), Vector3(e * 0.17 + 0.09, 0.52, 0.93), Vector3(e * 0.17 - 0.09, 0.52, 0.93), Vector3(0, 0.42, -0.9), Color("5a5e64"))
	_g_beam(Vector3(-0.26, 0.38, 0.89), Vector3(0.26, 0.38, 0.89), 0.03)
	_g_beam(Vector3(0, 0.04, 0.95), Vector3(0, 0.80, 1.40), 0.032)
	_g_pulley(Vector3(0, 0.82, 1.42))
	_g_title("KÉO CÁP NGỒI", 1.5, 1.51)
	_hit3(Vector3(-0.19, 0, -0.4), Vector3(0.19, 0.38, 0.5))


func _ep_nguc() -> void:
	_g_tower(Vector3(0, 0, -0.85), 1.95)
	_g_seat(0.50, 0.0)
	_g_base(-0.80, 0.40)
	_g_beam(Vector3(0, 1.93, -0.85), Vector3(0, 1.93, -0.05), 0.045)
	_g_beam(Vector3(-0.24, 1.93, -0.02), Vector3(0.24, 1.93, -0.02), 0.04)
	_g_title("ÉP NGỰC", 1.70, -0.73, 0.0)


func _day_vai() -> void:
	_g_tower(Vector3(0, 0, -0.85), 1.95)
	_g_seat(0.50, 0.0)
	_g_base(-0.80, 0.40)
	_g_beam(Vector3(-0.42, 1.28, -0.55), Vector3(0.42, 1.28, -0.55), 0.034)
	for e: float in [-1.0, 1.0]:
		_g_beam(Vector3(e * 0.30, 0.05, -0.85), Vector3(e * 0.42, 1.28, -0.55), 0.03)
	_g_title("ĐẨY VAI", 1.75, -0.73, 0.0)


func _cap_tay_sau() -> void:
	_g_tower(Vector3(0, 0, 0.85), 2.25)
	_g_beam(Vector3(0, 2.22, 0.85), Vector3(0, 2.22, 0.42), 0.034)
	_g_pulley(Vector3(0, 2.14, 0.44))
	_g_title("CÁP TAY SAU", 1.55, 0.74)
	for k in 3: # tay nắm thay thế treo cạnh máy
		_g_rod(Vector3(0.36, 1.45 - 0.2 * k, 0.76), Vector3(0.36, 1.33 - 0.2 * k, 0.76), 0.016, [JET, CHROME, Color("b9a583")][k])


func _dap_dui() -> void:
	_g_pad(Vector3(0, 0.30, 0.02), Vector3(0.22, 0.04, 0.20), 12.0)
	_g_pad(Vector3(0, 0.62, -0.42), Vector3(0.21, 0.04, 0.40), 50.0)
	for e: float in [-1.0, 1.0]:
		_g_beam(Vector3(e * 0.36, 0.05, 0.12), Vector3(e * 0.36, 1.52, 1.52), 0.036) # ray 45 độ
		_g_beam(Vector3(e * 0.36, 0.05, 1.52), Vector3(e * 0.36, 1.52, 1.52), 0.036)
		_g_beam(Vector3(e * 0.36, 0.05, -0.85), Vector3(e * 0.36, 0.05, 1.52), 0.036)
		_g_beam(Vector3(e * 0.36, 0.05, -0.80), Vector3(e * 0.20, 0.88, -0.66), 0.034)
		_g_rod(Vector3(e * 0.33, 0.44, 0.02), Vector3(e * 0.33, 0.44, 0.20), 0.018, JET) # tay nắm
		_g_beam(Vector3(e * 0.36, 0.33, 0.10), Vector3(e * 0.33, 0.44, 0.02), 0.02)
	for z: float in [-0.85, 1.52]:
		_g_beam(Vector3(-0.36, 0.05, z), Vector3(0.36, 0.05, z), 0.036)
	_g_beam(Vector3(-0.36, 1.52, 1.52), Vector3(0.36, 1.52, 1.52), 0.036, HOT)
	_hit3(Vector3(-0.24, 0, -0.85), Vector3(0.24, 0.7, 0.2))
	_hit3(Vector3(-0.45, 0, 0.55), Vector3(0.45, 1.3, 1.55))


func _da_dui() -> void:
	_g_tower(Vector3(0, 0, -0.85), 1.7)
	_g_seat(0.52, 0.06)
	_g_base(-0.80, 0.45)
	for e: float in [-1.0, 1.0]:
		_g_rod(Vector3(e * 0.24, 0.50, 0.0), Vector3(e * 0.30, 0.56, 0.06), 0.016, JET)
		_g_beam(Vector3(e * 0.24, 0.10, 0.28), Vector3(e * 0.24, 0.55, 0.40), 0.028)
	_g_pulley(Vector3(0.24, 0.55, 0.40), 0.07)
	_g_title("ĐÁ ĐÙI", 1.5, -0.73, 0.0)


func _nhon_got() -> void:
	_g_tower(Vector3(0, 0, 0.85), 1.95)
	_box3("trim", Vector3(-0.30, 0.0, 0.02), Vector3(0.30, 0.11, 0.24), STEEL_BLACK)
	_box3("plain", Vector3(-0.29, 0.11, 0.03), Vector3(0.29, 0.118, 0.23), Color("4a4d52"))
	_g_base(-0.10, 0.80)
	_g_title("BẮP CHÂN", 1.0, 0.74)
	_hit3(Vector3(-0.30, 0, 0.02), Vector3(0.30, 0.118, 0.24))


func _xa_don() -> void:
	for e: float in [-1.0, 1.0]:
		_g_beam(Vector3(e * 0.75, 0.0, -0.12), Vector3(e * 0.75, 2.42, -0.12), 0.042)
		_g_beam(Vector3(e * 0.75, 0.035, -0.6), Vector3(e * 0.75, 0.035, 0.5), 0.038)
		_g_beam(Vector3(e * 0.75, 2.10, -0.12), Vector3(e * 0.75, 2.40, 0.10), 0.026)
		_g_rod(Vector3(e * 0.75, 2.40, 0.02), Vector3(e * 0.60, 2.32, 0.02), 0.017)
		_hit3(Vector3(e * 0.75 - 0.05, 0, -0.18), Vector3(e * 0.75 + 0.05, 2.4, -0.06))
	_g_rod(Vector3(-0.62, 2.33, 0.02), Vector3(0.62, 2.33, 0.02), 0.017)
	_g_beam(Vector3(-0.75, 2.40, -0.12), Vector3(0.75, 2.40, -0.12), 0.038, HOT)
	for k in 5: # thang gióng bên trong khung
		_g_rod(Vector3(-0.75, 0.4 + 0.35 * k, -0.12), Vector3(0.75, 0.4 + 0.35 * k, -0.12), 0.015, Color("4a4d52"))
	_hit3(Vector3(-0.75, 0.0, -0.16), Vector3(0.75, 2.0, -0.10))


func _chay_bo() -> void: # người chạy nhìn ra đường
	_box3("trim", Vector3(-0.42, 0.02, -0.92), Vector3(0.42, 0.13, 0.95), JET)
	_box3("plain", Vector3(-0.27, 0.13, -0.90), Vector3(0.27, 0.145, 0.62), Color("202124"))
	for e: float in [-1.0, 1.0]:
		_box3("trim", Vector3(e * 0.345 - 0.07, 0.13, -0.90), Vector3(e * 0.345 + 0.07, 0.165, 0.70), Color("6d7177"))
		_g_beam(Vector3(e * 0.36, 0.13, 0.78), Vector3(e * 0.36, 1.25, 0.62), 0.036, CHROME)
		_g_beam(Vector3(e * 0.36, 0.98, 0.62), Vector3(e * 0.36, 0.95, 0.12), 0.024, JET)
	_box3("trim", Vector3(-0.30, 0.13, 0.66), Vector3(0.30, 0.26, 0.95), Color("3a3d43"))
	_box3("trim", Vector3(-0.38, 1.02, 0.55), Vector3(0.38, 1.12, 0.72), JET)
	_quad("trim", Vector3(-0.34, 1.12, 0.60), Vector3(0.34, 1.12, 0.60), Vector3(0.34, 1.50, 0.72), Vector3(-0.34, 1.50, 0.72), Vector3(0, 0.3, -0.95), JET)
	_quad("trim", Vector3(-0.34, 1.12, 0.62), Vector3(0.34, 1.12, 0.62), Vector3(0.34, 1.50, 0.74), Vector3(-0.34, 1.50, 0.74), Vector3(0, -0.3, 0.95), JET)
	_quad("bulb", Vector3(-0.24, 1.18, 0.612), Vector3(0.24, 1.18, 0.612), Vector3(0.24, 1.42, 0.688), Vector3(-0.24, 1.42, 0.688), Vector3(0, 0.3, -0.95), Color("1f5f9f"))
	_box3("trim", Vector3(-0.03, 1.02, 0.52), Vector3(0.03, 1.06, 0.55), HOT) # nút dừng khẩn
	_hit3(Vector3(-0.42, 0, 0.55), Vector3(0.42, 1.45, 0.95))
	_hit3(Vector3(-0.42, 0, -0.92), Vector3(0.42, 0.14, 0.95))


# ---------- phần cử động ----------

## Lưới rời dùng chung cho các máy cùng loại. `how`: "tay" theo giữa hai tay, "trai"/"phai" theo từng tay, "vai" đè vai, "len" khối tạ đi lên,
## "tay_don" cánh tay máy quay quanh trục đứng, "chan" theo bàn chân, "goi" quay quanh trục gối, "cap" sợi cáp từ `from` tới phần thứ `to`, "bang" băng chạy.
func _g_parts() -> void:
	var made := {}
	var part := func(st: Dictionary, name_: String, make: Callable, how: String, idle: Transform3D, more := {}) -> void:
		if not made.has(name_):
			var keep := _xf
			_xf = Transform3D.IDENTITY
			_g_m = "_"
			made[name_] = _proto(make)
			_g_m = ""
			_xf = keep
			(made[name_] as ArrayMesh).surface_set_material(0, _g_metal)
		var n := MeshInstance3D.new()
		n.name = "%s_%s_%d" % [st.kind, name_, stations.size()]
		n.mesh = made[name_]
		n.transform = st.xf * idle
		n.visibility_range_end = 45.0
		add_child(n)
		st.parts.append({"node": n, "how": how, "idle": idle}.merged(more))
	var T := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	for s: Array in SPOTS:
		_cafe_at(GYM)
		var st := {"kind": s[0], "xf": _xf * Transform3D(Basis(Vector3.UP, deg_to_rad(s[3])), Vector3(s[1], F + 0.006, s[2])), "parts": []}
		st.out = st.xf * Vector3(s[4], 0.02, s[5])
		var cable := func() -> void: _g_rod(Vector3.ZERO, Vector3(0, 1, 0), 0.005, JET)
		var stack := func(z: float, low := 0.67) -> void:
			part.call(st, "khoi", _g_stack_up, "len", T.call(0, low, z), {"rise": 0.5})
			part.call(st, "cap", cable, "cap", T.call(0, 0, 0), {"from": Vector3(0, 1.93 if low > 0.0 else 0.0, z), "to": 0, "hook": Vector3(0, 0.40, 0)})
		match s[0]:
			"day_nguc":
				part.call(st, "don_nguc", func() -> void: _g_barbell(1.08, 0.66, [0.225, 0.225], [HOT, JET]), "tay", T.call(0, 1.11, -0.46))
			"ganh_ta":
				part.call(st, "don_ganh", func() -> void: _g_barbell(1.08, 0.68, [0.225, 0.225, 0.16], [Color("2f5f9e"), JET, Color("f1c232")]), "vai", T.call(0, 1.385, -0.52))
			"keo_ta":
				part.call(st, "don_dat", func() -> void: _g_barbell(1.08, 0.66, [0.225, 0.225, 0.225], [HOT, Color("2f5f9e"), JET]), "tay", T.call(0, 0.247, 0.12))
			"cuon_tay":
				part.call(st, "don_ez", func() -> void: _g_barbell(0.58, 0.34, [0.12, 0.10], [JET]), "tay", T.call(0, 0.68, 0.65))
			"ta_don":
				part.call(st, "ta_tay", _g_dumbbell.bind(0.062), "trai", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.30, 1.13, 1.31)))
				part.call(st, "ta_tay", Callable(), "phai", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 1.13, 1.31)))
			"keo_xo":
				stack.call(1.30)
				part.call(st, "thanh_xo", func() -> void:
					_g_rod(Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0), 0.016)
					for e: float in [-1.0, 1.0]:
						_g_rod(Vector3(e * 0.42, 0, 0), Vector3(e * 0.60, -0.09, 0), 0.018, JET)
					_g_rod(Vector3.ZERO, Vector3(0, 0.10, 0), 0.012), "tay", T.call(0, 1.80, 0.18), {"hook": Vector3(0, 0.10, 0)})
				part.call(st, "cap", cable, "cap", T.call(0, 0, 0), {"from": Vector3(0, 2.12, 0.18), "to": 2, "hook": Vector3(0, 0.10, 0)})
			"cheo_cap":
				stack.call(1.62)
				part.call(st, "tay_cheo", func() -> void:
					for e: float in [-1.0, 1.0]:
						_g_rod(Vector3(e * 0.10, -0.07, 0), Vector3(e * 0.10, 0.07, 0), 0.017, JET)
						for y: float in [-0.07, 0.07]:
							_g_rod(Vector3(e * 0.10, y, 0), Vector3(0, 0, 0.14), 0.009), "tay", T.call(0, 0.80, 1.18))
				part.call(st, "cap", cable, "cap", T.call(0, 0, 0), {"from": Vector3(0, 0.82, 1.38), "to": 2, "hook": Vector3(0, 0, 0.14)})
			"ep_nguc":
				stack.call(-0.85)
				for e: float in [1.0, -1.0]:
					part.call(st, "canh_ep", func() -> void:
						_g_beam(Vector3.ZERO, Vector3(0, 0, 0.54), 0.03)
						_g_beam(Vector3(0, 0, 0.54), Vector3(0, -0.62, 0.54), 0.026)
						_g_rod(Vector3(0, -0.66, 0.54), Vector3(0, -0.98, 0.54), 0.02, JET), "tay_don", T.call(e * 0.22, 1.90, -0.02), {"side": e})
			"day_vai":
				stack.call(-0.85)
				part.call(st, "canh_vai", func() -> void:
					for e: float in [-1.0, 1.0]:
						_g_rod(Vector3(e * 0.22, 0, 0), Vector3(e * 0.44, 0, 0), 0.019, JET)
						_g_beam(Vector3(e * 0.44, 0, 0), Vector3(e * 0.44, 0.0, -0.62), 0.028, HOT), "tay", T.call(0, 1.10, 0.10))
			"cap_tay_sau":
				stack.call(0.85)
				part.call(st, "thanh_v", func() -> void:
					for e: float in [-1.0, 1.0]:
						_g_rod(Vector3(0, 0.05, 0), Vector3(e * 0.20, -0.02, 0), 0.016)
					_g_rod(Vector3(0, 0.05, 0), Vector3(0, 0.12, 0), 0.012), "tay", T.call(0, 1.45, 0.44))
				part.call(st, "cap", cable, "cap", T.call(0, 0, 0), {"from": Vector3(0, 2.10, 0.44), "to": 2, "hook": Vector3(0, 0.12, 0)})
			"dap_dui":
				part.call(st, "ban_dap", func() -> void: # gốc giữa hai bàn chân, mặt đạp vuông góc với ray 45 độ
					_on(Vector3.ZERO, 0.0, func() -> void:
						_xf = _xf * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-45.0)), Vector3.ZERO)
						_box3("_", Vector3(-0.33, -0.26, 0.09), Vector3(0.33, 0.26, 0.12), Color("5a5e64"))
						_box3("_", Vector3(-0.40, -0.10, 0.12), Vector3(0.40, 0.10, 0.22), STEEL_BLACK)
						for e: float in [-1.0, 1.0]:
							_g_rod(Vector3(e * 0.40, 0, 0.17), Vector3(e * 0.68, 0, 0.17), 0.025)
							for k in 3:
								_g_plate(Vector3(e * (0.46 + 0.055 * k), 0, 0.17), 0.225, 0.048, [HOT, JET, Color("2f5f9e")][k])), "chan", T.call(0, 0.98, 0.58))
			"da_dui":
				stack.call(-0.85, 0.67)
				part.call(st, "can_da", func() -> void:
					_g_beam(Vector3(0.24, 0, 0), Vector3(0.24, -0.34, 0.05), 0.028, HOT)
					_g_beam(Vector3(-0.24, -0.34, 0.05), Vector3(0.24, -0.34, 0.05), 0.018)
					_tube(Vector3(-0.22, -0.34, 0.05), Vector3(0.22, -0.34, 0.05), 0.055, 0.055, LEATHER_BLACK, "_", 12), "goi", T.call(0, 0.55, 0.40), {"turn": -80.0})
			"nhon_got":
				stack.call(0.85)
				part.call(st, "dem_vai", func() -> void:
					for e: float in [-1.0, 1.0]:
						_g_pad(Vector3(e * 0.17, 0.05, 0.0), Vector3(0.07, 0.035, 0.13))
						_g_beam(Vector3(e * 0.17, 0.10, 0.10), Vector3(e * 0.17, 0.12, 0.72), 0.028, HOT)
						_g_rod(Vector3(e * 0.17, 0.10, 0.20), Vector3(e * 0.17, -0.02, 0.24), 0.016, JET), "vai", T.call(0, 1.42, 0.05), {"up": true})
			"chay_bo":
				part.call(st, "vach", func() -> void:
					for k in 6:
						_box3("_", Vector3(-0.26, 0.146, -0.88 + 0.25 * k), Vector3(0.26, 0.148, -0.855 + 0.25 * k), Color("4b4e55")), "bang", T.call(0, 0, 0))
		stations.append(st)
	for st: Dictionary in stations:
		GymPose.settle(st)
	_xf = Transform3D.IDENTITY
