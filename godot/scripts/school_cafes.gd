class_name SchoolCafes
extends PetrolKit
## Các quán nước quanh ba trường ở Hà Sen (tools/school_cafes.py -> data/school_cafes.json): Mixue 128, Trà sữa Kati Vân 73, Ăn Vặt Cát Bà 156, Long Coffee 196,
## và hai quán vỉa hè cạnh cổng THCS, cổng Tiểu học.
## Biển hiệu, màu, cách bày: ảnh khách chụp trên Google Maps 02/2024 - 12/2025 (chỉ xem, không đưa ảnh vào game; hình linh vật và số điện thoại trên biển để trống).
## ESTIMATED: mọi kích thước, tầng trên, mặt bên và mặt sau, vị trí nhà 73. TRANG TRÍ: bên trong quán ngoài phần thấy trong ảnh, người, xe, đồ uống, giá tiền, hai quán vỉa hè.
## Khung mỗi quán: gốc giữa chân mặt tiền, x sang phải khi đứng ngoài đường nhìn vào, z ra đường.

const MIX_RED := Color("d8241f")
const KATI_PLUM := Color("4c1238")
const KATI_PINK := Color("d3168c")
const SUN_YELLOW := Color("f2b81c")
const T := 0.16 # dày tường
const DRINKS := [Color("e6a93a"), Color("c98d5a"), Color("d9573f"), Color("8fb84a"), Color("ead9bd"), Color("b8623a"), Color("e58fa6")]

var cafes := {}
var counters := [] # quầy lấy đồ uống bỏ balo (scripts/bag_world.gd); món lấy trong Items, miễn phí như các quầy khác
var _slanted: FontVariation


static func load_cafes() -> Dictionary:
	if not FileAccess.file_exists("res://data/school_cafes.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/school_cafes.json"))


func raise_cafes(d: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	cafes = d
	setup(leaves, noise_tex, cars, 1128)
	_slanted = FontVariation.new()
	_slanted.base_font = ThemeDB.fallback_font
	_slanted.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
	for q: Array in [["Mixue", _mixue, _mixue_in], ["Kati", _kati, _kati_in], ["AnVat", _anvat, _anvat_in], ["Long", _long, _long_in]]:
		_mass("Cafe" + q[0], q[1], 900.0, 210.0)
		_mass("Cafe" + q[0] + "In", q[2], 75.0, 60.0) # đồ trong quán chỉ vẽ khi tới gần
	_mass("CafeTraDa", _tra_da, 160.0, 110.0)
	_mass("CafeNuocMia", _nuoc_mia, 160.0, 110.0)
	_finish_bushes("CafeBush")
	_vehicles()
	_folk()
	_routes()
	_serve()


# ---------- khung, nền ----------

func _cafe_at(k: String) -> void:
	var s: Dictionary = cafes.shops[k]
	var o := Vector2(s.o[0], s.o[1])
	var z := Vector2(s.z[0], s.z[1])
	var r := Vector2(-z.y, z.x)
	var y := -INF
	for x: float in [-0.5, 0.0, 0.5]: # nền theo chỗ cao nhất dọc chân mặt tiền
		var p := o + r * x * float(s.w)
		y = maxf(y, terrain.surface_at(p.x, -p.y))
	_front(o, z, y)


func _w(k: String, x: float, y: float, z: float) -> Vector3:
	var keep := _xf
	_cafe_at(k)
	var p := _xf * Vector3(x, y, z)
	_xf = keep
	return p


const PAVE := 0.075 # m mặt gạch trên nền; dải vỉa hè của đường (roads.gd) đã cao 0,03


## Cao độ mặt gạch tại điểm khung hiện tại (so với gốc khung).
func _low(x: float, z: float) -> float:
	var p := _xf * Vector3(x, 0, z)
	return terrain.surface_at(p.x, p.z) - _xf.origin.y + PAVE


func _on_ground(k: String, x: float, z: float) -> Vector3:
	var p := _w(k, x, 0, z)
	return Vector3(p.x, terrain.surface_at(p.x, p.z) + PAVE, p.z)


## Hè lát gạch đỏ, xám so le như ảnh Phố Hà Sen, bám mặt đất, có va chạm.
func _paving(x0: float, x1: float, z0: float, z1: float, red := Color("b5796a"), grey := Color("b9b3a8")) -> void:
	var nx := maxi(1, roundi((x1 - x0) / 0.55))
	var nz := maxi(1, roundi((z1 - z0) / 0.45))
	for i in nx:
		for j in nz:
			var a := lerpf(x0, x1, float(i) / nx)
			var b := lerpf(x0, x1, float(i + 1) / nx)
			var c := lerpf(z0, z1, float(j) / nz)
			var d := lerpf(z0, z1, float(j + 1) / nz)
			var col := red if (i + 2 * j) % 4 < 1 or (i + j) % 5 == 0 else grey
			var v := [Vector3(a, _low(a, c), c), Vector3(b, _low(b, c), c), Vector3(b, _low(b, d), d), Vector3(a, _low(a, d), d)]
			_quad("tile", v[0], v[1], v[2], v[3], Vector3.UP, col.darkened(_rng.randf() * 0.10))
			_solid(v[0], v[1], v[2], v[3])
	var kerb := Color("a9a59b")
	for q: Array in [[x0, z1, x1, z1, Vector3.BACK], [x0, z0, x0, z1, Vector3.LEFT], [x1, z0, x1, z1, Vector3.RIGHT], [x0, z0, x1, z0, Vector3.FORWARD]]: # viền bó
		var a := Vector3(q[0], _low(q[0], q[1]), q[1])
		var b := Vector3(q[2], _low(q[2], q[3]), q[3])
		_quad("granite", a - Vector3(0, 0.3, 0), b - Vector3(0, 0.3, 0), b, a, q[4], kerb)


## Bậc từ vỉa hè lên sàn cao `f`: vẽ n bậc, va chạm là mặt dốc.
func _steps(x0: float, x1: float, f: float, n: int, col: Color) -> void:
	for k in n:
		_box3("granite", Vector3(x0, -0.5, 0.0), Vector3(x1, f * (n - k) / n, 0.30 * (k + 1)), col.darkened(0.05 * (k % 2)))
	var z := 0.30 * n + 0.12
	_solid(Vector3(x0, f, 0.0), Vector3(x1, f, 0.0), Vector3(x1, _low(x1, z), z), Vector3(x0, _low(x0, z), z))


# ---------- vỏ nhà ----------

## Nhà ống: tầng trệt cao `gh` có mặt trước khoét `gaps`, sâu `d`, phòng khách sâu `room`; các tầng trên do `upper` vẽ. Sàn ở `f`.
func _shell(x0: float, x1: float, d: float, f: float, gh: float, room: float, top: float, gaps: Array, wall: Color, inside: Color, floor_mat: String, floor_col: Color) -> void:
	_box3("concrete", Vector3(x0, -0.9, -d), Vector3(x1, f - 0.01, 0.0), Color("a29c91"))
	_solid(Vector3(x0, f, -d), Vector3(x1, f, -d), Vector3(x1, f, 0.0), Vector3(x0, f, 0.0))
	_top_q(floor_mat, x0 + T, x1 - T, -room, 0.0, f, floor_col)
	_holed("wall", x0, x1, -0.2, gh, 0.0, 1.0, gaps, wall)
	_holed("wall", x0 + T, x1 - T, f, gh - 0.12, -T, -1.0, gaps, inside, false)
	for g: Array in gaps:
		for s: float in [-1.0, 1.0]:
			var e: float = g[1] if s > 0 else g[0]
			_quad("wall", Vector3(e, g[2], -T), Vector3(e, g[2], 0), Vector3(e, g[3], 0), Vector3(e, g[3], -T), Vector3(-s, 0, 0), wall.darkened(0.08))
		_top_q("wall", g[0], g[1], -T, 0.0, g[3], wall.darkened(0.2), -1.0)
	for s: float in [-1.0, 1.0]:
		var x := x1 if s > 0 else x0
		_quad("wall", Vector3(x, -0.9, -d), Vector3(x, -0.9, 0), Vector3(x, top, 0), Vector3(x, top, -d), Vector3(s, 0, 0), wall.darkened(0.04))
		_solid(Vector3(x, -0.9, -d), Vector3(x, -0.9, 0), Vector3(x, top, 0), Vector3(x, top, -d))
		var e := x - s * T
		_quad("wall", Vector3(e, f, -room), Vector3(e, f, 0), Vector3(e, gh - 0.12, 0), Vector3(e, gh - 0.12, -room), Vector3(-s, 0, 0), inside)
		_solid(Vector3(e, f, -room), Vector3(e, f, 0), Vector3(e, gh, 0), Vector3(e, gh, -room))
	_face_q("wall", x0, x1, -0.9, top, -d, wall.darkened(0.06), -1.0)
	_solid(Vector3(x0, -0.9, -d), Vector3(x1, -0.9, -d), Vector3(x1, top, -d), Vector3(x0, top, -d))
	_face_q("wall", x0 + T, x1 - T, f, gh - 0.12, -room, inside, 1.0)
	_solid(Vector3(x0, f, -room), Vector3(x1, f, -room), Vector3(x1, gh, -room), Vector3(x0, gh, -room))
	_top_q("plain", x0 + T, x1 - T, -room, 0.0, gh - 0.12, Color("f0efea"), -1.0)


## Mái bằng có tường mái, bồn nước inox.
func _flat_top(x0: float, x1: float, d: float, y: float, wall: Color, tank := true) -> void:
	_top_q("concrete", x0, x1, -d, 0.0, y, Color("a9a49a"))
	_solid(Vector3(x0, y, -d), Vector3(x1, y, -d), Vector3(x1, y, 0.0), Vector3(x0, y, 0.0))
	for q: Array in [[x0, x1, -T, 0.0], [x0, x1, -d, -d + T], [x0, x0 + T, -d, 0.0], [x1 - T, x1, -d, 0.0]]:
		_box3("wall", Vector3(q[0], y, q[2]), Vector3(q[1], y + 0.75, q[3]), wall)
	if tank:
		var c := Vector3(x1 - 1.5, y + 1.15, -d + 1.8)
		_box3("steel", c + Vector3(-0.7, -1.15, -0.4), c + Vector3(-0.6, 0.0, 0.4), Color("6f7578"))
		_box3("steel", c + Vector3(0.6, -1.15, -0.4), c + Vector3(0.7, 0.0, 0.4), Color("6f7578"))
		_tube(c + Vector3(-0.9, 0.5, 0), c + Vector3(0.9, 0.5, 0), 0.5, 0.5, Color("cfd4d6"), "steel", 14)


## Ban công đua ra: sàn, lan can. style: "iron" song sắt đen, "baluster" con tiện.
func _balcony(x0: float, x1: float, y: float, out: float, style: String, slab: Color, rail: Color) -> void:
	_box3("wall", Vector3(x0, y - 0.22, 0.0), Vector3(x1, y, out), slab)
	var runs := [[Vector3(x0 + 0.06, y, out - 0.08), Vector3(x1 - 0.06, y, out - 0.08)], [Vector3(x0 + 0.06, y, 0.0), Vector3(x0 + 0.06, y, out - 0.08)], [Vector3(x1 - 0.06, y, 0.0), Vector3(x1 - 0.06, y, out - 0.08)]]
	for r: Array in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var l := a.distance_to(b)
		if style == "iron":
			for yy: float in [0.12, 0.72, 0.98]:
				_strut(a + Vector3(0, yy, 0), b + Vector3(0, yy, 0), 0.045 if yy > 0.9 else 0.025, rail)
			var n := maxi(2, int(l / 0.13))
			for k in n + 1:
				_strut(a.lerp(b, float(k) / n), a.lerp(b, float(k) / n) + Vector3(0, 0.98, 0), 0.018, rail)
			for k in int(l / 0.52): # hoa sắt uốn vòng
				var c := a.lerp(b, (k + 0.5) / maxf(int(l / 0.52), 1)) + Vector3(0, 0.85, 0)
				var u := (b - a) / l
				for m in 8:
					_strut(c + (u * cos(TAU * m / 8.0) + Vector3.UP * sin(TAU * m / 8.0)) * 0.10, c + (u * cos(TAU * (m + 1) / 8.0) + Vector3.UP * sin(TAU * (m + 1) / 8.0)) * 0.10, 0.018, rail)
		else:
			var w := Vector3(0.09, 0, 0.09)
			_box3("wall", a.min(b) - w + Vector3(0, 0.88, 0), a.max(b) + w + Vector3(0, 1.02, 0), rail)
			_box3("wall", a.min(b) - w, a.max(b) + w + Vector3(0, 0.10, 0), rail)
			var n := maxi(2, int(l / 0.24))
			for k in n:
				_turned("trim", a.lerp(b, (k + 0.5) / n) + Vector3(0, 0.10, 0), [[0.04, 0.0], [0.075, 0.22], [0.035, 0.42], [0.06, 0.62], [0.05, 0.78]], 7, rail.lightened(0.12))


## Cánh kính khung màu: bản lề tại p, quay yaw.
func _leaf(p: Vector3, yaw: float, w: float, h: float, frame: Color) -> void:
	_on(p, yaw, func() -> void:
		_face_q("clear", 0.05, w - 0.05, 0.10, h - 0.06, 0.0, Color.WHITE)
		_box3("trim", Vector3(0, 0, -0.02), Vector3(w, 0.10, 0.02), frame)
		_box3("trim", Vector3(0, h - 0.06, -0.02), Vector3(w, h, 0.02), frame)
		_box3("trim", Vector3(0, 0.10, -0.02), Vector3(0.05, h - 0.06, 0.02), frame)
		_box3("trim", Vector3(w - 0.05, 0.10, -0.02), Vector3(w, h - 0.06, 0.02), frame)
		_box3("steel", Vector3(w - 0.14, 0.85, 0.02), Vector3(w - 0.11, 1.35, 0.06), Color("c9cccd"))
		_solid(Vector3(0, 0, 0), Vector3(w, 0, 0), Vector3(w, h, 0), Vector3(0, h, 0)))


# ---------- biển ----------

## Hộp biển dày `t` treo trước mặt z.
func _signbox(x0: float, x1: float, y0: float, y1: float, z: float, t: float, face: Color, edge: Color) -> void:
	_box3("trim", Vector3(x0, y0, z), Vector3(x1, y1, z + t), edge)
	_face_q("trim", x0 + 0.03, x1 - 0.03, y0 + 0.03, y1 - 0.03, z + t + 0.004, face)


## Một dòng chữ mặt +z; `lean`: nghiêng như chữ viết tay.
func _say(text: String, x: float, y: float, z: float, h: float, w: float, col: Color, far := 90.0, bold := 6, lean := false) -> void:
	_label(text, Vector3(x, y, z), Vector3.BACK, h, w, col, far, bold)
	if lean:
		(get_child(-1) as Label3D).font = _slanted


## Đèn hắt biển ban đêm.
func _sign_lamps(x0: float, x1: float, y: float, z: float, n: int) -> void:
	for k in n:
		var x := lerpf(x0, x1, (k + 0.5) / n)
		_strut(Vector3(x, y, z), Vector3(x, y + 0.22, z + 0.55), 0.03, Color("2b2d30"))
		_box3("bulb", Vector3(x - 0.10, y + 0.17, z + 0.48), Vector3(x + 0.10, y + 0.21, z + 0.64), Color("fff4dc"))


## Đĩa tròn mặt +z.
func _disc(x: float, y: float, z: float, r: float, col: Color, mat := "trim", n := 16) -> void:
	for k in n:
		_tri(mat, Vector3(x, y, z), Vector3(x + cos(TAU * k / n) * r, y + sin(TAU * k / n) * r, z), Vector3(x + cos(TAU * (k + 1) / n) * r, y + sin(TAU * (k + 1) / n) * r, z), Vector3.BACK, col)


# ---------- đồ dùng ----------

## Cốc nhựa có nắp vòm và ống hút.
func _cup(p: Vector3, col: Color, s := 1.0) -> void:
	_turned("trim", p, [[0.030 * s, 0.0], [0.043 * s, 0.13 * s], [0.0, 0.13 * s]], 9, col)
	_turned("trim", p + Vector3(0, 0.13 * s, 0), [[0.046 * s, 0.0], [0.046 * s, 0.012 * s], [0.036 * s, 0.035 * s], [0.0, 0.045 * s]], 9, Color("eef1f1"))
	_strut(p + Vector3(0, 0.12, 0) * s, p + Vector3(0.018, 0.25, 0.01) * s, 0.010 * s, [Color("d8241f"), Color("2f8f57"), Color("2b63b8")][_rng.randi() % 3])


func _cups_row(x0: float, x1: float, y: float, z: float, n: int) -> void:
	for k in n:
		_cup(Vector3(lerpf(x0, x1, (k + 0.5) / n), y, z + _rng.randf_range(-0.03, 0.03)), DRINKS[_rng.randi() % DRINKS.size()], 1.1)


## Chồng cốc úp.
func _cafe_stack(p: Vector3, h: float, col := Color("eef0ee")) -> void:
	for k in int(h / 0.05):
		_turned("trim", p + Vector3(0, 0.05 * k, 0), [[0.046, 0.0], [0.040, 0.045]], 8, col.darkened(0.06 * (k % 2)))
	_turned("trim", p + Vector3(0, 0.05 * int(h / 0.05), 0), [[0.044, 0.0], [0.034, 0.10], [0.0, 0.10]], 8, col)


## Bàn vuông hoặc tròn một chân.
func _cafe_table(p: Vector3, r: float, h: float, top: Color, leg: Color, round_ := false, mat := "trim") -> void:
	if round_:
		_turned(mat, p, [[0.0, h - 0.03], [r, h - 0.03], [r, h], [0.0, h]], 18, top)
	else:
		_box3(mat, p + Vector3(-r, h - 0.03, -r), p + Vector3(r, h, r), top)
	_tube(p, p + Vector3(0, h - 0.03, 0), 0.035, 0.035, leg, "steel", 8, false)
	_turned("steel", p, [[r * 0.55, 0.0], [r * 0.5, 0.03], [0.04, 0.05]], 12, leg)
	_hit3(p + Vector3(-r, 0, -r) * Vector3(0.9, 1, 0.9), p + Vector3(r * 0.9, h, r * 0.9))


## Bàn nhựa thấp, ghế đẩu nhựa kiểu quán vỉa hè.
func _low_table(p: Vector3, col: Color) -> void:
	_box3("trim", p + Vector3(-0.28, 0.42, -0.22), p + Vector3(0.28, 0.45, 0.22), col)
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			_strut(p + Vector3(a * 0.26, 0, b * 0.20), p + Vector3(a * 0.23, 0.42, b * 0.17), 0.035, col.darkened(0.08))
	_hit3(p + Vector3(-0.26, 0, -0.2), p + Vector3(0.26, 0.45, 0.2))


func _low_stool(p: Vector3, col: Color) -> void:
	_turned("trim", p, [[0.155, 0.0], [0.12, 0.27], [0.135, 0.28], [0.13, 0.30], [0.0, 0.295]], 8, col)


## Ghế nhựa đúc lưng cong chân gỗ (ghế cam ở Mixue, ghế vàng ở Ăn Vặt).
func _shell_chair(p: Vector3, yaw: float, col: Color, legs := Color("b98d5a")) -> void:
	_on(p, yaw, func() -> void:
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				_strut(Vector3(a * 0.20, 0, b * 0.20), Vector3(a * 0.13, 0.43, b * 0.13), 0.028, legs)
		_box3("trim", Vector3(-0.21, 0.43, -0.19), Vector3(0.21, 0.46, 0.21), col)
		for k in 6:
			var u := lerpf(-1.0, 1.0, k / 6.0)
			var v := lerpf(-1.0, 1.0, (k + 1) / 6.0)
			var at := func(q: float, y: float) -> Vector3: return Vector3(q * 0.22, y, -0.22 + 0.10 * q * q)
			for f: float in [1.0, -1.0]:
				_quad("plain", at.call(u, 0.45), at.call(v, 0.45), at.call(v, 0.84 - 0.10 * v * v), at.call(u, 0.84 - 0.10 * u * u), Vector3(0, 0, f), col.darkened(0.05)))


## Ghế gỗ đen tựa nan (ảnh trong nhà Long Coffee).
func _slat_chair(p: Vector3, yaw: float, col := Color("241d1a")) -> void:
	_on(p, yaw, func() -> void:
		_box3("trim", Vector3(-0.21, 0.42, -0.2), Vector3(0.21, 0.46, 0.2), col)
		for a: float in [-1.0, 1.0]:
			_strut(Vector3(a * 0.19, 0, 0.18), Vector3(a * 0.19, 0.42, 0.18), 0.04, col)
			_strut(Vector3(a * 0.19, 0, -0.18), Vector3(a * 0.19, 0.95, -0.23), 0.04, col)
		_box3("trim", Vector3(-0.2, 0.86, -0.25), Vector3(0.2, 0.96, -0.21), col)
		for k in 4:
			_strut(Vector3(-0.12 + 0.08 * k, 0.46, -0.20), Vector3(-0.12 + 0.08 * k, 0.87, -0.225), 0.025, col))


## Bảng thực đơn sáng treo tường: ô hình cốc nước và vạch chữ, giá là chữ giả.
func _menu(x: float, y: float, z: float, w: float, h: float, face: Color, title: String, ink: Color, cols := 4, rows := 2) -> void:
	_box3("trim", Vector3(x - w * 0.5 - 0.03, y - h * 0.5 - 0.03, z), Vector3(x + w * 0.5 + 0.03, y + h * 0.5 + 0.03, z + 0.05), Color("2b2d30"))
	_face_q("trim", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z + 0.054, face)
	_say(title, x, y + h * 0.40, z + 0.07, h * 0.13, w * 0.9, ink, 30.0, 5)
	for i in cols:
		for j in rows:
			var cx := x - w * 0.5 + w * (i + 0.5) / cols
			var cy := y + h * 0.30 - h * 0.78 * (j + 0.45) / rows
			var hh := h * 0.42 / rows
			var ww := minf(w / cols * 0.42, hh * 0.55)
			_poly("trim", PackedVector2Array([Vector2(-ww * 0.35, -hh * 0.5), Vector2(ww * 0.35, -hh * 0.5), Vector2(ww * 0.5, hh * 0.4), Vector2(-ww * 0.5, hh * 0.4)]), Vector2(cx, cy), 1.0, z + 0.058, DRINKS[(i * 3 + j * 2) % DRINKS.size()])
			_face_q("trim", cx - ww * 0.55, cx + ww * 0.55, cy + hh * 0.4, cy + hh * 0.5, z + 0.060, Color.WHITE)
			_face_q("trim", cx - ww * 0.8, cx + ww * 0.8, cy - hh * 0.72, cy - hh * 0.62, z + 0.060, ink)


## Quầy: khối thân, mặt quầy, va chạm.
func _cafe_counter(x0: float, x1: float, z0: float, z1: float, y: float, h: float, body: Color, top: Color) -> void:
	_box3("trim", Vector3(x0, y, z0), Vector3(x1, y + h - 0.05, z1), body)
	_box3("granite", Vector3(x0 - 0.04, y + h - 0.05, z0 - 0.04), Vector3(x1 + 0.04, y + h, z1 + 0.04), top)
	_hit3(Vector3(x0, y, z0), Vector3(x1, y + h, z1))


## Tủ mát kính đứng đầy chai lon.
func _fridge(p: Vector3, yaw: float, col: Color, title: String) -> void:
	_on(p, yaw, func() -> void:
		_box3("trim", Vector3(-0.33, 0, -0.62), Vector3(0.33, 1.95, 0.0), col)
		_face_q("trim", -0.28, 0.28, 0.32, 1.6, 0.004, Color("e4eaed"))
		for t in 4:
			_box3("trim", Vector3(-0.28, 0.34 + 0.32 * t, 0.004), Vector3(0.28, 0.36 + 0.32 * t, 0.018), Color("aab2b5"))
			for k in 6:
				_box3("trim", Vector3(-0.265 + 0.09 * k, 0.36 + 0.32 * t, 0.004), Vector3(-0.20 + 0.09 * k, 0.55 + 0.32 * t + 0.04 * (k % 2), 0.014), [Color("a3261d"), Color("e08a2a"), Color("3a8f4b"), Color("2b63b8"), Color("e9e4d2")][(k + 2 * t) % 5])
		_face_q("clear", -0.29, 0.29, 0.30, 1.62, 0.024, Color.WHITE)
		_say(title, 0, 1.78, 0.02, 0.12, 0.58, Color.WHITE, 18.0, 4)
		_hit3(Vector3(-0.33, 0, -0.62), Vector3(0.33, 1.95, 0.02)))


## Quạt treo tường, mặt +z.
func _wall_fan(p: Vector3, col := Color("e9ebea")) -> void:
	_strut(p, p + Vector3(0, 0, 0.18), 0.05, col)
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		_strut(p + Vector3(cos(a) * 0.24, sin(a) * 0.24, 0.24), p + Vector3(cos(b) * 0.24, sin(b) * 0.24, 0.24), 0.014, Color("3a3d40"))
		if k % 2 == 0:
			_strut(p + Vector3(0, 0, 0.27), p + Vector3(cos(a) * 0.24, sin(a) * 0.24, 0.24), 0.008, Color("3a3d40"))
	for k in 3:
		_disc(p.x + cos(TAU * k / 3.0) * 0.11, p.y + sin(TAU * k / 3.0) * 0.11, p.z + 0.20, 0.09, Color("c8303a"), "plain", 10)


func _cafe_pot(p: Vector3, r: float, h: float, col: Color, leafy: float) -> void:
	_turned("trim", p, [[r * 0.6, 0.0], [r * 0.95, h * 0.7], [r, h], [r * 0.86, h], [r * 0.84, h * 0.9], [0.0, h * 0.9]], 14, col)
	_post_hit(p, r, h + leafy * 0.5)
	if leafy > 0.0:
		_bush(_xf * (p + Vector3(0, h * 0.75, 0)), leafy)


## Dây bóng đèn tròn võng dưới mái hiên.
func _string_lights(x0: float, x1: float, y: float, z: float, n: int, sag := 0.12) -> void:
	var at := func(t: float) -> Vector3: return Vector3(lerpf(x0, x1, t), y - sag * absf(sin(t * PI * 3.0)), z)
	for k in n * 2:
		_strut(at.call(k / (n * 2.0)), at.call((k + 1) / (n * 2.0)), 0.012, Color("1b1c1e"))
	for k in n:
		var p: Vector3 = at.call((k + 0.5) / n)
		_strut(p, p - Vector3(0, 0.07, 0), 0.03, Color("1b1c1e"))
		_turned("bulb", p - Vector3(0, 0.17, 0), [[0.0, 0.0], [0.04, 0.03], [0.045, 0.06], [0.02, 0.10]], 8, Color("ffd9a0"))


func _lantern(p: Vector3, r := 0.13) -> void:
	_strut(p, p + Vector3(0, 0.22, 0), 0.01, Color("d9b04a"))
	_turned("trim", p - Vector3(0, r * 1.5, 0), [[r * 0.45, 0.0], [r * 0.95, r * 0.5], [r, r * 0.85], [r * 0.9, r * 1.2], [r * 0.45, r * 1.6], [0.0, r * 1.62]], 12, Color("c9241c"))
	_strut(p - Vector3(0, r * 1.5, 0), p - Vector3(0, r * 1.5 + 0.18, 0), 0.03, Color("e0b23c"))


# ---------- Mixue, 128 Hà Sen ----------

const MF := 0.15

func _mixue() -> void:
	_cafe_at("mixue")
	var ivory := Color("ecd9a4")
	var orange := Color("d98a45")
	var white := Color("e9e8e4")
	_paving(-3.2, 3.2, 0.0, float(cafes.shops.mixue.front))
	_paving(3.2, 5.0, -11.6, float(cafes.shops.mixue.front), Color("b4afa5"), Color("b9b3a8")) # khe giữa hai nhà: bê tông, không để cỏ
	_shell(-3.2, 3.2, 11.6, MF, 4.0, 8.2, 10.8, [[-2.2, 2.45, MF, 3.0]], white, Color("f3f1ec"), "marble", Color("d9d6cf"))
	_steps(-2.35, 2.6, MF, 1, Color("6b6a68"))
	# cột trái có năm ô tròn đỏ; viền đỏ quanh cửa (ảnh 11/2024)
	for k in 5:
		_disc(-2.72, 2.75 - 0.50 * k, 0.012, 0.19, Color("f6f3ee"))
		_disc(-2.72, 2.75 - 0.50 * k, 0.016, 0.165, MIX_RED)
		_poly("trim", PackedVector2Array([Vector2(-0.05, -0.09), Vector2(0.05, -0.09), Vector2(0.075, 0.07), Vector2(-0.075, 0.07)]), Vector2(-2.72, 2.75 - 0.50 * k), 1.0, 0.020, Color("fbeee9"))
	for x: float in [-2.26, 2.51]:
		_box3("trim", Vector3(x - 0.06, 0.0, 0.0), Vector3(x + 0.06, 3.06, 0.06), MIX_RED)
	_box3("trim", Vector3(-2.32, 2.98, 0.0), Vector3(2.57, 3.08, 0.06), MIX_RED)
	# băng xanh trên cửa, poster đứng bên phải
	_face_q("trim", -2.2, 2.45, 2.5, 2.98, -0.02, Color("2f7fc4"))
	_say("KEM  ·  TRÀ CHANH  ·  TRÀ SỮA", 0.12, 2.74, 0.0, 0.24, 4.3, Color.WHITE, 45.0, 6)
	_top_q("trim", -2.2, 2.45, -0.10, 0.0, 2.5, Color("24609a"), -1.0)
	_box3("trim", Vector3(2.62, 0.55, 0.01), Vector3(3.12, 2.35, 0.05), MIX_RED)
	_poly("trim", PackedVector2Array([Vector2(-0.10, -0.32), Vector2(0.10, -0.32), Vector2(0.15, 0.24), Vector2(-0.15, 0.24)]), Vector2(2.87, 1.35), 1.0, 0.056, Color("f0c24a"))
	_say("TRÀ CHANH", 2.87, 2.12, 0.07, 0.10, 0.44, Color.WHITE, 22.0, 4)
	_say("KEM ỐC QUẾ", 2.87, 0.74, 0.07, 0.09, 0.44, Color.WHITE, 22.0, 4)
	for x: float in [-2.2, 1.32]: # bốn cánh kính viền nhôm, hai cánh giữa mở
		_leaf(Vector3(x, MF, -0.06), 0.0, 1.13, 2.34, Color("3a3d40"))
	for x: float in [-2.05, 1.17]:
		_leaf(Vector3(x, MF, -0.11), 0.0, 1.13, 2.34, Color("3a3d40"))
	# biển đỏ lớn chúi ra phía đường
	_on(Vector3(0.0, 3.14, 0.62), 0.0, func() -> void:
		_xf = _xf * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3.ZERO)
		_signbox(-3.18, 3.18, 0.0, 1.62, 0.0, 0.14, MIX_RED, Color("e9e7e2"))
		var c := Vector2(-2.25, 0.66) # ốc quế thay cho hình linh vật của hãng
		_poly("trim", PackedVector2Array([Vector2(0.0, -0.52), Vector2(0.24, 0.12), Vector2(-0.24, 0.12)]), c, 1.0, 0.15, Color("e0a45a"))
		_poly("trim", _smooth_ring([Vector2(-0.31, 0.12), Vector2(-0.26, 0.32), Vector2(-0.14, 0.50), Vector2(0.03, 0.74), Vector2(0.12, 0.52), Vector2(0.27, 0.32), Vector2(0.31, 0.12), Vector2(0.0, 0.05)], 4), c, 1.0, 0.153, Color("fbf7ef"))
		_say("MIXUE", 0.65, 0.92, 0.17, 0.80, 3.9, Color.WHITE, 190.0, 20)
		_say("SINCE 1997 · ICE CREAM & TEA", 0.65, 0.30, 0.17, 0.20, 3.9, Color.WHITE, 75.0, 5))
	for x: float in [-2.9, 0.0, 2.9]:
		_strut(Vector3(x, 4.6, 0.0), Vector3(x, 4.6, 0.72), 0.05, Color("7f8588"))
		_strut(Vector3(x, 3.2, 0.0), Vector3(x, 3.2, 0.62), 0.05, Color("7f8588"))
	_sign_lamps(-3.0, 3.0, 4.74, 0.75, 4)
	# hai tầng trên vàng kem, ban công con tiện cam
	for f in 2:
		var y := 4.0 + 3.4 * f
		_on(Vector3(0, y, 0), 0.0, func() -> void:
			_elev(-3.2, 3.2, 0.0, 1, 3.4, [[-1.7, 1.1, 2.2, 0.08], [1.1, 2.0, 1.5, 0.85]], {"wall": ivory, "frame": Color("6b4a35"), "ledge": orange.lightened(0.2), "cols": 2, "lit": 0.5})
			_solid(Vector3(-3.2, 0, 0), Vector3(3.2, 0, 0), Vector3(3.2, 3.4, 0), Vector3(-3.2, 3.4, 0)))
		_balcony(-3.2, 3.2, y + 0.06, 0.95 if f else 0.55, "baluster", ivory, orange)
	_box3("wall", Vector3(-3.35, 10.7, -0.2), Vector3(3.35, 10.95, 0.35), orange)
	_flat_top(-3.2, 3.2, 11.6, 10.8, ivory)
	# kem ốc quế cao trước cửa
	_turned("trim", Vector3(-1.75, _low(-1.75, 0.85), 0.85), [[0.17, 0.0], [0.17, 0.05], [0.06, 0.07], [0.09, 0.30], [0.20, 0.78], [0.23, 0.80], [0.23, 0.86], [0.0, 0.86]], 14, Color("dca35c"))
	_turned("trim", Vector3(-1.75, _low(-1.75, 0.85) + 0.84, 0.85), [[0.24, 0.0], [0.27, 0.08], [0.21, 0.16], [0.23, 0.22], [0.16, 0.31], [0.17, 0.36], [0.09, 0.46], [0.0, 0.60]], 14, Color("faf7f0"))
	_post_hit(Vector3(-1.75, 0, 0.85), 0.2, 1.4)
	_light(Vector3(-1.6, 3.0, 1.6), 8.0, Color("fff1e6"))
	_light(Vector3(1.6, 3.0, 1.6), 8.0, Color("fff1e6"))


func _mixue_in() -> void:
	_cafe_at("mixue")
	const R := -8.2
	_face_q("trim", -3.03, 3.03, MF, MF + 1.0, R + 0.01, Color("e2503c"))
	for s: float in [-1.0, 1.0]:
		_quad("trim", Vector3(s * 3.03, MF, R), Vector3(s * 3.03, MF, -0.2), Vector3(s * 3.03, MF + 0.95, -0.2), Vector3(s * 3.03, MF + 0.95, R), Vector3(-s, 0, 0), Color("e2503c"))
	# quầy đỏ góc phải trong cùng, máy kem, thực đơn sáng phía sau
	_cafe_counter(-0.4, 3.0, -6.1, -5.45, MF, 1.08, Color("f2efe9"), MIX_RED)
	_disc(1.3, MF + 0.55, -5.44, 0.30, MIX_RED)
	_poly("trim", PackedVector2Array([Vector2(0.0, -0.20), Vector2(0.10, 0.04), Vector2(-0.10, 0.04)]), Vector2(1.3, MF + 0.52), 1.0, -5.435, Color("e0a45a"))
	_disc(1.3, MF + 0.62, -5.434, 0.11, Color("fbf7ef"))
	for k in 3:
		_menu(-0.1 + 1.55 * k, MF + 2.45, -5.95, 1.42, 0.72, [Color("fdf3ea"), Color("d8241f"), Color("fdf3ea")][k], ["KEM", "TRÀ TRÁI CÂY", "TRÀ SỮA"][k], [MIX_RED, Color.WHITE, MIX_RED][k])
	_on(Vector3(2.4, MF, R + 0.55), 0.0, func() -> void: # máy làm kem
		_box3("steel", Vector3(-0.32, 0, -0.35), Vector3(0.32, 1.5, 0.3), Color("cdd2d4"), true)
		_box3("trim", Vector3(-0.28, 1.05, 0.3), Vector3(0.28, 1.42, 0.33), Color("23262a"))
		for x: float in [-0.14, 0.0, 0.14]:
			_strut(Vector3(x, 1.0, 0.36), Vector3(x, 0.86, 0.36), 0.05, Color("e8ebec")))
	_box3("steel", Vector3(-0.4, MF, R + 0.05), Vector3(1.9, MF + 0.85, R + 0.65), Color("c3c8ca"))
	_monitor(0.2, MF + 1.08, -5.8, 1.0)
	_cups_row(0.8, 1.9, MF + 1.08, -5.62, 6)
	for k in 4:
		_cafe_stack(Vector3(2.15 + 0.16 * k, MF + 1.08, -5.85), 0.35 + 0.05 * (k % 2))
	for k in 5:
		_turned("trim", Vector3(-0.2 + 0.4 * k, MF + 0.85, R + 0.35), [[0.09, 0.0], [0.10, 0.28], [0.05, 0.32], [0.0, 0.33]], 10, DRINKS[k])
	# bàn trắng, ghế cam
	for q: Array in [[-2.35, -1.6], [-2.35, -3.4], [-2.35, -5.3], [2.35, -1.7], [2.35, -3.4]]:
		var p := Vector3(q[0], MF, q[1])
		_cafe_table(p, 0.33, 0.74, Color("f4f3ef"), Color("9aa0a3"))
		_shell_chair(p + Vector3(0, 0, 0.62), PI, Color("e2673a"))
		_shell_chair(p + Vector3(0, 0, -0.62), 0.0, Color("e2673a"))
		_cup(p + Vector3(0.10, 0.74, 0.08), DRINKS[_rng.randi() % 7])
	for k in 3:
		_on(Vector3(-3.02, 0, -2.4 - 1.7 * k), PI * 0.5, func() -> void:
			_disc(0, MF + 1.75, 0.01, 0.36, MIX_RED)
			_say(["NGỌT", "MÁT", "VUI"][k], 0, MF + 1.75, 0.03, 0.20, 0.55, Color.WHITE, 16.0, 6))
	_tube_lamp(-1.0, 3.86, -2.4, 1.2, false, 8.0, Color("fff3ea"))
	_tube_lamp(0.8, 3.86, -6.6, 1.2, false, 7.0, Color("fff3ea"))
	_tube_lamp(1.0, 3.86, -2.4, 1.2)
	_box3("trim", Vector3(-3.03, 2.9, -6.6), Vector3(-2.78, 3.25, -5.6), Color("f1f3f3")) # điều hòa


# ---------- Trà sữa Kati Vân, 73 Hà Sen (và nhà 75 đóng cửa bên phải) ----------

const KF := 0.14

func _kati() -> void:
	_cafe_at("kati")
	var stone := Color("8f8b86")
	var pale := Color("d9d3c7")
	_paving(-5.4, 5.4, 0.0, float(cafes.shops.kati.front))
	_shell(-5.4, 0.0, 8.0, KF, 4.1, 6.6, 7.7, [[-4.35, -0.95, KF, 3.05]], pale, Color("f1f0ea"), "marble", Color("e6e3da"))
	_steps(-4.4, -0.9, KF, 1, Color("8c8880"))
	# hai trụ hồng cánh sen, ô thoáng sọc xanh trắng, cửa kính lùa mở (ảnh 03/2025)
	for x: float in [-4.62, -0.68]:
		_box3("trim", Vector3(x - 0.27, 0.0, 0.0), Vector3(x + 0.27, 2.75, 0.05), KATI_PINK)
	for k in 6:
		_face_q("trim", -4.35, -0.95, 2.45 + 0.10 * k, 2.55 + 0.10 * k, -0.03, Color("2f9a63") if k % 2 else Color("f2f5f1"))
	for x: float in [-4.35, -2.65, -0.95]:
		_box3("trim", Vector3(x - 0.03, 2.42, -0.05), Vector3(x + 0.03, 3.05, 0.01), Color("dfe3e3"))
	_top_q("trim", -4.35, -0.95, -0.08, 0.0, 2.43, Color("dfe3e3"), -1.0)
	for x: float in [-4.35, -1.80]:
		_leaf(Vector3(x, KF, -0.06), 0.0, 0.85, 2.27, Color("c9cdce"))
	for x: float in [-4.25, -1.90]:
		_leaf(Vector3(x, KF, -0.11), 0.0, 0.85, 2.27, Color("c9cdce"))
	for q: Array in [[-5.02, "73"], [0.35, "75"]]:
		_sign(q[0], 2.62, 0.0, 0.34, 0.20, q[1], Color("23408c"), Color.WHITE, 22.0)
	# biển mận chín
	_signbox(-5.3, -0.1, 2.95, 5.35, 0.42, 0.13, KATI_PLUM, Color("2c0a20"))
	var z := 0.57
	_say("Kati", -3.62, 4.88, z, 0.50, 1.3, Color("f7e21e"), 130.0, 10, true)
	_say("Vân", -1.95, 4.92, z, 0.72, 1.5, Color("f7e21e"), 130.0, 5, true)
	_box3("trim", Vector3(-4.35, 4.56, z - 0.01), Vector3(-2.75, 4.595, z), Color("f7f3f5"))
	_say("TRÀ TRÁI CÂY TƯƠI - TRÀ SỮA - TRÀ CÚC", -2.7, 4.22, z, 0.36, 4.9, Color.WHITE, 90.0, 8)
	_say("KEM Ý CÁC VỊ", -2.7, 3.72, z, 0.34, 3.4, Color.WHITE, 90.0, 10, true)
	_say("NHẬN ĐẶT TIỆC SINH NHẬT", -2.7, 3.25, z, 0.24, 3.4, Color("f7e21e"), 60.0, 6, true)
	for x: float in [-4.9, -2.7, -0.5]:
		_strut(Vector3(x, 5.2, 0.0), Vector3(x, 5.2, 0.44), 0.05, Color("55595c"))
		_strut(Vector3(x, 3.1, 0.0), Vector3(x, 3.1, 0.44), 0.05, Color("55595c"))
	# tầng trên: ban công cong viền xám, lan can sắt đen
	_on(Vector3(-2.7, 4.1, 0), 0.0, func() -> void:
		_elev(-2.7, 2.7, 0.0, 1, 3.6, [[-1.2, 1.2, 2.3, 0.1], [1.0, 1.4, 1.5, 0.9]], {"wall": pale, "frame": Color("3b2c26"), "cols": 2, "ledge": Color("c2bcae"), "lit": 0.5})
		_solid(Vector3(-2.7, 0, 0), Vector3(2.7, 0, 0), Vector3(2.7, 3.6, 0), Vector3(-2.7, 3.6, 0)))
	_balcony(-5.35, -0.05, 5.62, 1.15, "iron", stone, Color("26282b"))
	_flat_top(-5.4, 0.0, 8.0, 7.7, pale)
	# nhà 75: cửa sắt xếp đóng, dây đèn màu
	var grey := Color("cbc7bc")
	_holed("wall", 0.0, 5.4, -0.2, 3.7, 0.0, 1.0, [[0.7, 4.7, 0.0, 3.0]], grey)
	_box3("steel", Vector3(0.7, 0.0, -0.16), Vector3(4.7, 3.0, -0.10), Color("3b3f42"), true)
	for k in 33:
		_box3("bars", Vector3(0.72 + 0.12 * k, 0.05, -0.10), Vector3(0.75 + 0.12 * k, 2.95, -0.06), Color("6a6f72"))
	for k in 11:
		for m: float in [0.7, 1.5, 2.3]:
			_strut(Vector3(0.75 + 0.36 * k, m - 0.3, -0.07), Vector3(1.05 + 0.36 * k, m + 0.3, -0.07), 0.014, Color("585d60"))
	_quad("wall", Vector3(5.4, -0.9, -8), Vector3(5.4, -0.9, 0), Vector3(5.4, 7.2, 0), Vector3(5.4, 7.2, -8), Vector3.RIGHT, grey.darkened(0.05))
	_solid(Vector3(5.4, -0.9, -8), Vector3(5.4, -0.9, 0), Vector3(5.4, 7.2, 0), Vector3(5.4, 7.2, -8))
	_face_q("wall", 0.0, 5.4, -0.9, 7.2, -8.0, grey.darkened(0.08), -1.0)
	_solid(Vector3(0, -0.9, -8), Vector3(5.4, -0.9, -8), Vector3(5.4, 7.2, -8), Vector3(0, 7.2, -8))
	_on(Vector3(2.7, 3.7, 0), 0.0, func() -> void:
		_elev(-2.7, 2.7, 0.0, 1, 3.5, [[-1.1, 1.2, 2.2, 0.1], [1.1, 1.3, 1.4, 0.9]], {"wall": grey, "frame": Color("33434f"), "cols": 2, "lit": 0.4})
		_solid(Vector3(-2.7, 0, 0), Vector3(2.7, 0, 0), Vector3(2.7, 3.5, 0), Vector3(-2.7, 3.5, 0)))
	_balcony(0.06, 5.35, 3.74, 0.9, "iron", grey.darkened(0.12), Color("26282b"))
	_flat_top(0.0, 5.4, 8.0, 7.2, grey, false)
	_string_lights(0.2, 5.2, 3.35, 0.14, 12, 0.18)
	# bảng tuyên truyền đỏ gắn trên rào bên trái
	_box3("steel", Vector3(-6.95, _low(-6.9, 0.2) - 0.2, 0.14), Vector3(-6.88, 2.5, 0.2), Color("8f969a"))
	_box3("steel", Vector3(-5.72, _low(-5.7, 0.2) - 0.2, 0.14), Vector3(-5.65, 2.5, 0.2), Color("8f969a"))
	_box3("trim", Vector3(-7.0, 0.75, 0.2), Vector3(-5.6, 2.5, 0.25), Color("b3201a"))
	for i in 4:
		_say(["NHÂN DÂN HÀ SEN", "NGHIÊM CHỈNH CHẤP HÀNH", "QUY ĐỊNH VỀ QUẢN LÝ,", "SỬ DỤNG PHÁO"][i], -6.3, 2.22 - 0.36 * i, 0.27, 0.15 if i else 0.2, 1.28, Color("f6d84a"), 30.0, 5)
	_hit3(Vector3(-7.0, -0.3, 0.12), Vector3(-5.6, 2.5, 0.26))
	_light(Vector3(-2.7, 2.7, 1.5), 8.5, Color("fff0f4"))


func _kati_in() -> void:
	_cafe_at("kati")
	const R := -6.6
	var wood := Color("a8552f")
	for q: Array in [[-5.23, 1.0], [-0.17, -1.0]]: # chân tường ốp gỗ đỏ
		_quad("trim", Vector3(q[0], KF, R), Vector3(q[0], KF, -0.2), Vector3(q[0], KF + 0.95, -0.2), Vector3(q[0], KF + 0.95, R), Vector3(q[1], 0, 0), wood)
	# quầy hồng mặt trắng bên trái, sát cửa
	_cafe_counter(-5.2, -3.35, -2.5, -1.75, KF, 1.02, KATI_PINK, Color("f3f1ee"))
	_poly("trim", PackedVector2Array([Vector2(-0.7, -0.32), Vector2(0.25, -0.32), Vector2(-0.2, 0.30), Vector2(-0.7, 0.30)]), Vector2(-4.2, KF + 0.5), 1.0, -1.745, Color("f7f5f3"))
	_monitor(-4.75, KF + 1.02, -2.2, -1.0)
	_cups_row(-4.4, -3.5, KF + 1.02, -1.95, 5)
	# bình hoa trên quầy
	_turned("trim", Vector3(-3.6, KF + 1.02, -2.3), [[0.07, 0.0], [0.10, 0.16], [0.06, 0.26]], 10, Color("e8e2da"))
	for k in 26:
		var a := _rng.randf() * TAU
		var e := _rng.randf_range(0.05, 0.27)
		var p := Vector3(-3.6 + cos(a) * e, KF + 1.38 + _rng.randf_range(0.0, 0.34), -2.3 + sin(a) * e)
		_turned("trim", p, [[0.0, 0.0], [0.05, 0.03], [0.035, 0.06], [0.0, 0.06]], 6, [Color("d8396f"), Color("f3c3d3"), Color("a34bb0"), Color("f2efe6"), Color("5f8f4a")][k % 5])
	# kệ, bồn rửa, xô inox phía trong
	_box3("steel", Vector3(-5.2, KF, R + 0.1), Vector3(-2.9, KF + 0.85, R + 0.7), Color("c8cdcf"), true)
	for t in 2:
		_box3("trim", Vector3(-5.2, KF + 1.45 + 0.42 * t, R + 0.05), Vector3(-2.9, KF + 1.49 + 0.42 * t, R + 0.4), Color("e9e6df"))
		for k in 9:
			_turned("trim", Vector3(-5.05 + 0.25 * k, KF + 1.49 + 0.42 * t, R + 0.22), [[0.06, 0.0], [0.065, 0.2], [0.04, 0.24], [0.0, 0.25]], 8, DRINKS[(k + 3 * t) % 7])
	for k in 5:
		_cafe_stack(Vector3(-5.0 + 0.2 * k, KF + 0.85, R + 0.3), 0.3)
	_drum(Vector3(-3.1, KF, -2.95), 0.22, 0.5, Color("c3c8ca"))
	_fridge(Vector3(-1.9, KF, R + 0.7), 0.0, Color("b52b5c"), "TRÀ TRÁI CÂY")
	# cầu thang gỗ vàng chéo lên phía trong bên phải
	for k in 12:
		_box3("wood", Vector3(-1.15, KF + 0.24 * k + 0.18, -2.9 - 0.28 * k), Vector3(-0.2, KF + 0.24 * k + 0.24, -2.6 - 0.28 * k), Color("c78f45"))
	_strut(Vector3(-1.15, KF + 0.9, -2.7), Vector3(-1.15, KF + 3.6, -5.9), 0.06, Color("c78f45"))
	_hit3(Vector3(-1.15, KF, -6.2), Vector3(-0.2, KF + 2.6, -2.8))
	_menu(-4.05, KF + 2.65, R + 0.02, 2.1, 0.75, Color("fbe9f2"), "TRÀ SỮA - TRÀ CÚC - KEM Ý", KATI_PINK, 6, 1)
	_on(Vector3(-0.17, 0, -1.6), -PI * 0.5, func() -> void: _wall_fan(Vector3(0, KF + 2.3, 0.0), Color("d9dcdc")))
	var p := Vector3(-2.35, KF, -4.3)
	_cafe_table(p, 0.32, 0.72, Color("f2f1ee"), Color("8d9396"))
	_stool(p + Vector3(0, 0, 0.62), PI, Color("d85a98"))
	_stool(p + Vector3(0, 0, -0.62), 0.0, Color("d85a98"))
	_cup(p + Vector3(0.08, 0.72, 0.05), DRINKS[0], 1.15)
	_cup(p + Vector3(-0.12, 0.72, -0.06), DRINKS[4], 1.15)
	_tube_lamp(-2.6, 3.96, -2.0, 1.2, false, 7.5, Color("f6f8ff"))
	_tube_lamp(-2.6, 3.96, -5.0, 1.2, false, 6.0, Color("f6f8ff"))


# ---------- Ăn Vặt Cát Bà, 156 Hà Sen ----------

const AF := 0.12

func _anvat() -> void:
	_cafe_at("anvat")
	var white := Color("eeeae2")
	_paving(-3.2, 3.2, 0.0, float(cafes.shops.anvat.front))
	_shell(-3.2, 3.2, 8.5, AF, 3.5, 7.4, 4.1, [[-1.5, 1.1, AF, 2.6]], white, Color("f6f4ee"), "marble", Color("dfe3dc"))
	_steps(-1.55, 1.15, AF, 1, Color("9c968a"))
	_quad("sheet", Vector3(-3.4, 3.7, -0.1), Vector3(3.4, 3.7, -0.1), Vector3(3.4, 4.15, -8.7), Vector3(-3.4, 4.15, -8.7), Vector3(0, 1, 0.05).normalized(), Color("9a4b3c"))
	_leaf(Vector3(-1.5, AF, -0.07), 0.0, 0.9, 2.42, Color("e9eceb"))
	_leaf(Vector3(1.1, AF, -0.07), PI * 0.55, 0.85, 2.42, Color("e9eceb"))
	# biển trắng khung vàng, chữ nổi vàng, dựng trên mái hiên
	_signbox(-3.1, 3.1, 3.35, 5.15, 0.0, 0.16, Color("f4f4f1"), Color("d9dad6"))
	for q: Array in [[-2.9, 2.9, 3.62, 3.70], [-2.9, 2.9, 4.95, 5.03], [-2.9, -2.82, 3.62, 5.03], [2.82, 2.9, 3.62, 5.03]]:
		_box3("trim", Vector3(q[0], q[2], 0.16), Vector3(q[1], q[3], 0.20), SUN_YELLOW)
	_disc(-2.25, 4.33, 0.172, 0.50, SUN_YELLOW, "trim", 24)
	_disc(-2.25, 4.33, 0.176, 0.43, Color("fff7dc"), "trim", 24)
	_say("Ăn vặt", -2.25, 4.47, 0.19, 0.16, 0.62, Color("c9241c"), 40.0, 5, true)
	_say("CÁT BÀ", -2.25, 4.24, 0.19, 0.20, 0.74, Color("c9241c"), 40.0, 7)
	_say("ĂN VẶT CÁT BÀ", 0.52, 4.36, 0.20, 0.80, 4.3, Color("8a640c"), 160.0, 14)
	_say("ĂN VẶT CÁT BÀ", 0.50, 4.38, 0.24, 0.80, 4.3, SUN_YELLOW, 170.0, 12)
	_say("ĐC: 156 HÀ SEN, CÁT BÀ", -1.7, 3.50, 0.19, 0.13, 2.4, Color("2b4a7f"), 35.0, 4)
	_sign_lamps(-3.0, 3.0, 5.12, 0.14, 4)
	# mái hiên tôn sóng, dây bóng đèn, đèn lồng (ảnh 02/2024)
	for f: float in [1.0, -1.0]:
		_quad("sheet", Vector3(-3.25, 3.28 + 0.012 * f, 0.0), Vector3(3.25, 3.28 + 0.012 * f, 0.0), Vector3(3.25, 2.86 + 0.012 * f, 1.9), Vector3(-3.25, 2.86 + 0.012 * f, 1.9), Vector3(0, 0.976 * f, 0.216 * f), Color("a89c8b"))
	for x: float in [-3.1, 0.0, 3.1]:
		_strut(Vector3(x, 3.22, 0.0), Vector3(x, 2.80, 1.86), 0.05, Color("83888b"))
		_strut(Vector3(x, 2.4, 0.0), Vector3(x, 2.9, 1.3), 0.04, Color("83888b"))
	_strut(Vector3(-3.2, 2.80, 1.86), Vector3(3.2, 2.80, 1.86), 0.05, Color("83888b"))
	_string_lights(-3.1, 3.1, 2.78, 1.84, 13)
	for x: float in [-0.9, -0.2, 0.5, 1.2]:
		_lantern(Vector3(x, 2.72, 0.9), 0.12)
	# tủ kính xe đẩy mui đỏ bên trái
	_on(Vector3(-2.3, _low(-2.3, 1.15), 1.15), 0.0, func() -> void:
		_box3("steel", Vector3(-0.8, 0.16, -0.35), Vector3(0.8, 0.86, 0.35), Color("c5cacc"))
		_face_q("trim", -0.78, 0.78, 0.2, 0.82, 0.354, Color("c9241c"))
		_say("ĂN VẶT", 0, 0.52, 0.37, 0.26, 1.3, Color("f6d84a"), 40.0, 6, true)
		for x: float in [-0.78, 0.78]:
			for z: float in [-0.33, 0.33]:
				_strut(Vector3(x, 0.86, z), Vector3(x, 1.86, z), 0.035, Color("dfe2e3"))
		for t in 2:
			_box3("steel", Vector3(-0.77, 0.88 + 0.42 * t, -0.32), Vector3(0.77, 0.90 + 0.42 * t, 0.32), Color("d5d9da"))
			for k in 6:
				var c := Vector3(-0.62 + 0.25 * k, 0.90 + 0.42 * t, 0.0)
				_box3("trim", c + Vector3(-0.10, 0, -0.24), c + Vector3(0.10, 0.02, 0.24), Color("eceeec"))
				for m in 4:
					_box3("trim", c + Vector3(-0.08, 0.02, -0.2 + 0.11 * m), c + Vector3(0.08, 0.08 + 0.03 * (m % 2), -0.12 + 0.11 * m), [Color("c98a3a"), Color("a8562a"), Color("dcb05a"), Color("b8452c"), Color("e3c98a"), Color("7d8f3f")][(k + 2 * t) % 6])
		_face_q("clear", -0.78, 0.78, 0.88, 1.84, 0.34, Color.WHITE)
		_box3("trim", Vector3(-0.86, 1.86, -0.42), Vector3(0.86, 2.24, 0.42), Color("c9241c"))
		_say("Ăn Vặt Cát Bà", 0, 2.05, 0.44, 0.26, 1.55, Color("f9e04a"), 60.0, 6, true)
		_box3("bulb", Vector3(-0.7, 1.82, -0.05), Vector3(0.7, 1.855, 0.05), Color("fff0d2"))
		for x: float in [-0.6, 0.6]:
			_wheel(Vector3(x, 0.10, 0.25), 0.10, 0.05)
		_hit3(Vector3(-0.8, 0, -0.35), Vector3(0.8, 2.2, 0.35)))
	# bàn lạnh inox bên phải, bảng món, biển trà tắc
	_on(Vector3(2.3, _low(2.3, 1.25), 1.25), 0.0, func() -> void:
		_box3("steel", Vector3(-0.75, 0.05, -0.38), Vector3(0.75, 0.82, 0.38), Color("c9cdcf"), true)
		for k in 5:
			for m in 3:
				_box3("trim", Vector3(-0.68 + 0.28 * k, 0.82, -0.32 + 0.21 * m), Vector3(-0.44 + 0.28 * k, 0.88, -0.14 + 0.21 * m), [Color("b8452c"), Color("e3c98a"), Color("7d8f3f"), Color("d98a5a"), Color("c9543a")][(k + 2 * m) % 5])
		_face_q("clear", -0.75, 0.75, 0.82, 1.12, 0.38, Color.WHITE))
	_box3("trim", Vector3(1.5, 0.85, 0.01), Vector3(3.0, 2.65, 0.05), Color("b3201a"))
	for i in 3:
		for j in 3:
			var c := Vector2(1.76 + 0.49 * i, 2.18 - 0.48 * j)
			_disc(c.x, c.y, 0.054, 0.21, Color("f2ede2"), "trim", 12)
			_disc(c.x, c.y, 0.058, 0.165, [Color("d98a3a"), Color("b8452c"), Color("e3c25a"), Color("8a9a45"), Color("cf6a3f")][(i * 2 + j) % 5], "trim", 12)
	_say("MÓN NGON MỖI NGÀY", 2.25, 2.52, 0.07, 0.13, 1.4, Color("f9e04a"), 35.0, 5)
	_on(Vector3(1.32, _low(1.32, 0.62), 0.62), 0.0, func() -> void:
		_box3("trim", Vector3(-0.22, 0.05, -0.02), Vector3(0.22, 1.5, 0.02), Color("d8a21c"))
		for i in 5:
			_face_q("trim", -0.19, 0.19, 1.18 - 0.24 * i, 1.38 - 0.24 * i, 0.024, Color("c9241c") if i % 2 == 0 else Color("fff3d0"))
			_say(["TRÀ TẮC", "NƯỚC CAM", "TRÀ SỮA", "SỮA CHUA", "TRÀ ĐÀO"][i], 0, 1.28 - 0.24 * i, 0.035, 0.09, 0.34, Color("fff3d0") if i % 2 == 0 else Color("c9241c"), 25.0, 4)
		_hit3(Vector3(-0.22, 0, -0.04), Vector3(0.22, 1.5, 0.04)))
	_light(Vector3(-1.6, 2.4, 1.4), 7.0, Color("ffd9a0"))
	_light(Vector3(1.6, 2.4, 1.4), 7.0, Color("ffd9a0"))


func _anvat_in() -> void:
	_cafe_at("anvat")
	const R := -7.4
	for i in 11: # gạch bông xám xanh
		for j in 13:
			if (i + j) % 2 == 0:
				_disc_flat(Vector3(-2.75 + 0.55 * i, AF + 0.004, -0.6 - 0.52 * j), 0.17, Color("9fb0a6"))
	for q: Array in [[-2.2, -1.6], [-2.2, -3.6], [2.1, -2.0], [2.1, -4.0]]:
		var p := Vector3(q[0], AF, q[1])
		_cafe_table(p, 0.36, 0.73, Color("f5f4f0"), Color("9aa0a3"))
		for s: float in [-1.0, 1.0]:
			_shell_chair(p + Vector3(0, 0, 0.66 * s), PI if s > 0 else 0.0, SUN_YELLOW)
		_cup(p + Vector3(0.12, 0.73, 0.06), DRINKS[_rng.randi() % 7])
		_cup(p + Vector3(-0.12, 0.73, -0.1), DRINKS[_rng.randi() % 7])
	# giá treo gói quà vặt cạnh cửa
	_on(Vector3(2.85, AF, -0.75), -PI * 0.5, func() -> void:
		_box3("steel", Vector3(-0.42, 0, -0.18), Vector3(0.42, 0.04, 0.12), Color("5c6265"))
		for t in 4:
			for k in 6:
				_box3("trim", Vector3(-0.40 + 0.135 * k, 0.25 + 0.38 * t, -0.02), Vector3(-0.29 + 0.135 * k, 0.55 + 0.38 * t, 0.05), [Color("d8241f"), Color("e9b52c"), Color("3a8f4b"), Color("7a3f9a"), Color("e8763a")][(k * 2 + t) % 5])
		_hit3(Vector3(-0.42, 0, -0.18), Vector3(0.42, 1.8, 0.1)))
	_cafe_counter(-1.6, 1.9, -6.0, -5.4, AF, 1.02, Color("f1efe8"), SUN_YELLOW)
	_say("Ăn Vặt Cát Bà", 0.15, AF + 0.52, -5.38, 0.28, 2.6, Color("c9241c"), 25.0, 6, true)
	_monitor(-1.1, AF + 1.02, -5.7, -1.0)
	_cups_row(-0.5, 0.9, AF + 1.02, -5.6, 7)
	for k in 3:
		_cafe_stack(Vector3(1.2 + 0.2 * k, AF + 1.02, -5.7), 0.35)
	_menu(-0.95, AF + 2.45, R + 0.02, 1.9, 0.8, Color("fff3d0"), "ĐỒ UỐNG", Color("c9241c"), 5, 1)
	_menu(1.15, AF + 2.45, R + 0.02, 1.9, 0.8, Color("c9241c"), "TRÀ SỮA - TRÀ TẮC", Color("fff3d0"), 5, 1)
	_fridge(Vector3(-2.55, AF, R + 0.7), 0.0, Color("c0392b"), "NƯỚC MÁT")
	_tube_lamp(0.0, 3.36, -2.4, 1.2, false, 8.0, Color("fff3e0"))
	_tube_lamp(0.0, 3.36, -6.4, 1.2, false, 6.0, Color("fff3e0"))
	_on(Vector3(3.03, 0, -3.0), -PI * 0.5, func() -> void: _wall_fan(Vector3(0, AF + 2.45, 0.0)))


func _disc_flat(c: Vector3, r: float, col: Color) -> void:
	for k in 4:
		_tri("trim", c, c + Vector3(cos(TAU * k / 4.0), 0, sin(TAU * k / 4.0)) * r, c + Vector3(cos(TAU * (k + 1) / 4.0), 0, sin(TAU * (k + 1) / 4.0)) * r, Vector3.UP, col)


# ---------- Long Coffee, 196 Hà Sen ----------

const LF := 0.42

func _long() -> void:
	_cafe_at("long")
	var cream := Color("e8dfc0")
	var black := Color("26241f")
	var front: float = cafes.shops.long.front
	_paving(-3.3, 3.3, 0.0, front, Color("b06a56"), Color("c2bdb2"))
	_shell(-3.3, 3.3, 8.0, LF, 4.1, 7.0, 10.9, [[-1.9, 2.5, LF, 3.1]], cream, Color("f0e9d2"), "marble", Color("d8cdb4"))
	_steps(-1.95, 2.55, LF, 3, Color("7d2f2a")) # bậc đá đỏ sẫm (ảnh)
	for x: float in [-2.6, 2.9]: # trụ ốp đá đen hai bên cửa
		_box3("granite", Vector3(x - 0.38, 0.0, 0.0), Vector3(x + 0.38, 3.3, 0.07), black)
	_leaf(Vector3(-1.9, LF, -0.07), 0.0, 1.1, 2.62, Color("4a4d50"))
	_leaf(Vector3(1.4, LF, -0.07), 0.0, 1.1, 2.62, Color("4a4d50"))
	_leaf(Vector3(-1.75, LF, -0.12), 0.0, 1.1, 2.62, Color("4a4d50"))
	# biển trắng trên cửa
	_on(Vector3(0, 3.18, 0.5), 0.0, func() -> void:
		_xf = _xf * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3.ZERO)
		_signbox(-3.2, 3.2, 0.0, 1.15, 0.0, 0.12, Color("f3f2ee"), Color("c9c8c2"))
		_say("Long", -1.55, 0.62, 0.15, 0.74, 1.9, Color("2a2523"), 130.0, 5, true)
		_say("Coffee", 1.45, 0.60, 0.15, 0.62, 2.3, Color("2a2523"), 130.0, 5, true)
		_poly("trim", PackedVector2Array([Vector2(-0.22, 0.10), Vector2(-0.16, -0.16), Vector2(0.10, -0.16), Vector2(0.20, 0.10)]), Vector2(0.0, 0.48), 1.0, 0.13, Color("c9241c"))
		_poly("trim", _smooth_ring([Vector2(-0.06, 0.16), Vector2(-0.12, 0.34), Vector2(0.02, 0.56), Vector2(0.0, 0.40), Vector2(0.08, 0.26), Vector2(0.02, 0.15)], 4), Vector2(0.0, 0.48), 1.0, 0.13, Color("c9241c"))
		_say("196 HÀ SEN - CÁT BÀ", 1.6, 0.17, 0.15, 0.13, 2.0, Color("c9241c"), 40.0, 4))
	_sign_lamps(-3.0, 3.0, 4.36, 0.62, 3)
	# hộp đèn treo ngang đầu hè bên trái: hai mặt nhìn dọc phố
	_strut(Vector3(-2.95, 3.05, 0.0), Vector3(-2.95, 3.05, 1.9), 0.06, Color("33373a"))
	_strut(Vector3(-2.95, 3.9, 0.0), Vector3(-2.95, 3.05, 1.7), 0.04, Color("33373a"))
	_on(Vector3(-2.95, 1.62, 1.25), PI * 0.5, func() -> void:
		_box3("trim", Vector3(-0.55, 0.0, -0.09), Vector3(0.55, 1.40, 0.09), Color("dfe3e4"))
		for side in 2:
			_on(Vector3.ZERO, PI * side, func() -> void:
				_face_q("trim", -0.52, 0.52, 0.03, 1.37, 0.094, Color("2f8aa8"))
				_face_q("trim", -0.52, 0.52, 0.03, 0.62, 0.096, Color("dcecf0"))
				_say("LONG", -0.12, 1.22, 0.11, 0.20, 0.7, Color("f3f7f7"), 60.0, 6)
				_say("Café", 0.02, 0.88, 0.11, 0.46, 0.96, Color("b3201a"), 80.0, 9, true)
				_say("SINH TỐ", 0.08, 0.45, 0.11, 0.20, 0.8, Color("1f4f9a"), 60.0, 6, true)
				_say("FOOD", -0.10, 0.18, 0.11, 0.20, 0.6, Color("2f8f4c"), 60.0, 6)))
	# bảng đứng chữ A: thực đơn tiếng Anh như ảnh 12/2025
	_on(Vector3(2.35, _low(2.35, 2.35), 2.35), 0.25, func() -> void:
		for s: float in [1.0, -1.0]:
			_on(Vector3.ZERO, 0.0 if s > 0 else PI, func() -> void:
				_xf = _xf * Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(0, 0, 0.22))
				_box3("trim", Vector3(-0.42, 0.05, -0.02), Vector3(0.42, 1.55, 0.02), Color("c5c9ca"))
				_face_q("trim", -0.39, 0.39, 0.09, 1.52, 0.024, Color("eef0c8"))
				_face_q("trim", -0.39, 0.39, 0.09, 0.8, 0.026, Color("d9e59a"))
				_say("Long Coffee", 0.03, 1.40, 0.035, 0.13, 0.7, Color("2a1512"), 35.0, 5, true)
				_box3("trim", Vector3(-0.38, 1.29, 0.024), Vector3(0.38, 1.31, 0.028), Color("7d2f2a"))
				for i in 7:
					_say(["Coffee", "Smoothie", "Tea", "Pizza", "Fried Rice", "Bread", "Noodle Soup"][i], -0.14, 1.19 - 0.155 * i, 0.035, 0.105, 0.46, Color("b3201a"), 28.0, 4, true)
				for i in 4:
					_disc(0.24, 1.10 - 0.28 * i, 0.03, 0.10, Color("f6f3ea"), "trim", 12)
					_disc(0.24, 1.10 - 0.28 * i, 0.034, 0.075, [Color("5a3320"), Color("d9573f"), Color("d98a3a"), Color("7d8f3f")][i], "trim", 12))
		_hit3(Vector3(-0.42, 0, -0.25), Vector3(0.42, 1.5, 0.25)))
	# rào hoa sắt vòng tròn, trụ kem quả cầu, chậu cây lớn bên trái
	var y0 := _low(-3.0, 1.5)
	for z: float in [0.55, 2.55]:
		_box3("wall", Vector3(-3.28, y0 - 0.3, z - 0.15), Vector3(-2.98, 1.35, z + 0.15), Color("d8cc9c"))
		_turned("trim", Vector3(-3.13, 1.35, z), [[0.10, 0.0], [0.15, 0.10], [0.16, 0.18], [0.10, 0.29], [0.0, 0.33]], 12, Color("d9d6cc"))
	_box3("wall", Vector3(-3.22, y0 - 0.3, 0.55), Vector3(-3.04, y0 + 0.45, 2.55), Color("d8cc9c"))
	for yy: float in [0.52, 0.80, 1.18]:
		_strut(Vector3(-3.13, yy, 0.6), Vector3(-3.13, yy, 2.5), 0.03, Color("26282b"))
	for k in 13:
		_strut(Vector3(-3.13, 0.4, 0.72 + 0.14 * k), Vector3(-3.13, 1.28, 0.72 + 0.14 * k), 0.018, Color("26282b"))
	_hit3(Vector3(-3.25, y0, 0.45), Vector3(-3.0, 1.35, 2.7))
	_turned("trim", Vector3(-2.35, _low(-2.35, 1.1), 1.1), [[0.33, 0.0], [0.36, 0.05], [0.28, 0.18], [0.30, 0.22]], 14, Color("9a3a2a"))
	_cafe_pot(Vector3(-2.35, _low(-2.35, 1.1) + 0.2, 1.1), 0.46, 0.42, Color("dcd8cd"), 0.95)
	_cafe_pot(Vector3(2.95, _low(2.95, 0.5), 0.5), 0.22, 0.32, Color("8f3527"), 0.55)
	_cafe_pot(Vector3(2.9, _low(2.9, 1.1), 1.1), 0.20, 0.28, Color("8f3527"), 0.45)
	# bàn thấp, ghế nhựa vàng dọc hè (ảnh nhìn từ bên kia đường)
	for q: Array in [[-1.05, 2.45], [0.55, 2.45]]:
		var p := Vector3(q[0], _low(q[0], q[1]), q[1])
		_cafe_table(p, 0.27, 0.55, Color("dfe3e0"), Color("6f7578"), true)
		_cup(p + Vector3(0.07, 0.55, 0.02), Color("5a3320"))
		_cup(p + Vector3(-0.09, 0.55, -0.05), DRINKS[0])
		for s: float in [-1.0, 1.0]:
			_stool(p + Vector3(0.56 * s, 0, 0), -PI * 0.5 * s, SUN_YELLOW)
	# ba tầng trên kem, ban công sắt
	for f in 2:
		var y := 4.1 + 3.4 * f
		_on(Vector3(0, y, 0), 0.0, func() -> void:
			_elev(-3.3, 3.3, 0.0, 1, 3.4, [[-1.6, 1.2, 2.2, 0.1], [1.4, 1.9, 1.5, 0.85]], {"wall": cream, "frame": Color("5a3a28"), "ledge": Color("f3efe2"), "cols": 2, "lit": 0.5})
			_solid(Vector3(-3.3, 0, 0), Vector3(3.3, 0, 0), Vector3(3.3, 3.4, 0), Vector3(-3.3, 3.4, 0)))
		_balcony(-3.25, 3.25, y + 0.45 if f == 0 else y + 0.06, 0.8, "iron", Color("d8cfae"), Color("26282b"))
	_flat_top(-3.3, 3.3, 8.0, 10.9, cream)
	_light(Vector3(0.0, 2.9, 1.6), 9.0, Color("ffe2b4"))


func _long_in() -> void:
	_cafe_at("long")
	const R := -7.0
	_face_q("wall", -3.13, 3.13, LF, 3.97, R + 0.012, Color("e5c51f")) # tường vàng treo tranh cà phê
	_quad("wall", Vector3(-3.12, LF, R), Vector3(-3.12, LF, -0.2), Vector3(-3.12, 3.97, -0.2), Vector3(-3.12, 3.97, R), Vector3.RIGHT, Color("e5c51f"))
	for k in 5:
		_on(Vector3(-3.11, 0, -1.2 - 1.15 * k), PI * 0.5, func() -> void:
			var w := 0.8 if k % 2 == 0 else 0.55
			var y := LF + (1.85 if k % 2 == 0 else 2.1)
			_box3("trim", Vector3(-w * 0.5, y - 0.28, 0.0), Vector3(w * 0.5, y + 0.28, 0.03), Color("3a241a"))
			_disc(-0.04, y - 0.03, 0.034, 0.16, Color("efe7da"), "trim", 14)
			_disc(-0.04, y - 0.03, 0.038, 0.12, Color("7a4a2a"), "trim", 14)
			for m in 5:
				_disc(w * 0.30 - 0.05 * (m % 2), y - 0.2 + 0.08 * m, 0.036, 0.025, Color("8a5a36"), "trim", 6))
	for q: Array in [[-2.2, -1.6], [-2.2, -3.7], [0.9, -2.2], [2.3, -4.0]]:
		var p := Vector3(q[0], LF, q[1])
		_cafe_table(p, 0.40, 0.74, Color("b7c9c4"), Color("3a3d40"), true, "glass")
		for s: float in [-1.0, 1.0]:
			_slat_chair(p + Vector3(0, 0, 0.68 * s), PI if s > 0 else 0.0)
		_cup(p + Vector3(0.12, 0.74, 0.04), Color("5a3320"))
		_cup(p + Vector3(-0.14, 0.74, -0.08), Color("ead9bd"))
	_cafe_counter(-0.9, 2.6, -5.95, -5.35, LF, 1.08, Color("5b3a26"), Color("2b2623"))
	for k in 12:
		_box3("wood", Vector3(-0.88 + 0.29 * k, LF + 0.05, -5.35), Vector3(-0.62 + 0.29 * k, LF + 1.0, -5.33), Color("7a4d30").darkened(0.08 * (k % 2)))
	_on(Vector3(0.0, LF + 1.08, -5.7), 0.0, func() -> void: # máy pha, phin
		_box3("steel", Vector3(-0.35, 0, -0.2), Vector3(0.35, 0.42, 0.2), Color("b9bec1"))
		_box3("trim", Vector3(-0.32, 0.12, 0.2), Vector3(0.32, 0.30, 0.22), Color("23262a"))
		for x: float in [-0.16, 0.16]:
			_strut(Vector3(x, 0.14, 0.24), Vector3(x, 0.14, 0.38), 0.03, Color("2b2623")))
	_cups_row(0.7, 1.6, LF + 1.08, -5.55, 5)
	for k in 4:
		_turned("trim", Vector3(1.8 + 0.18 * k, LF + 1.08, -5.7), [[0.07, 0.0], [0.07, 0.18], [0.05, 0.2], [0.0, 0.22]], 9, [Color("5a3320"), Color("3b2217"), Color("c9a05a"), Color("7d8f3f")][k])
	for t in 3:
		_box3("wood", Vector3(-0.7, LF + 1.35 + 0.42 * t, R + 0.03), Vector3(2.4, LF + 1.39 + 0.42 * t, R + 0.3), Color("4a2f20"))
		for k in 12:
			_turned("trim", Vector3(-0.55 + 0.26 * k, LF + 1.39 + 0.42 * t, R + 0.17), [[0.045, 0.0], [0.045, 0.16], [0.018, 0.22], [0.018, 0.28], [0.0, 0.28]], 8, [Color("7d2f2a"), Color("c98d2a"), Color("2f5a3a"), Color("e9e4d2"), Color("3b2217")][(k + t) % 5])
	_fridge(Vector3(-2.0, LF, R + 0.7), 0.0, Color("2b63b8"), "NƯỚC GIẢI KHÁT")
	_poster(-1.0, LF + 2.2, R + 0.02, 0.5, 0.75, Color("2b2623"), "MENU", Color("f3efe2"), 7)
	_tube_lamp(-0.6, 3.96, -2.6, 1.2, false, 8.0, Color("ffe8c4"))
	_tube_lamp(0.8, 3.96, -6.2, 1.2, false, 6.0, Color("ffe8c4"))
	_fan(0.0, 3.97, -3.2, 0.4)


# ---------- hai quán vỉa hè (trang trí) ----------

## Ô dù lớn: cột tại p.
func _parasol(p: Vector3, r: float, h: float, a: Color, b: Color) -> void:
	_tube(p, p + Vector3(0, h + 0.35, 0), 0.025, 0.02, Color("dfe2e3"), "steel", 7)
	_turned("concrete", p, [[0.24, 0.0], [0.22, 0.12], [0.05, 0.16]], 10, Color("9a968c"))
	for k in 8:
		var u := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * r + p + Vector3(0, h - 0.12, 0)
		var v := Vector3(cos(TAU * (k + 1) / 8.0), 0, sin(TAU * (k + 1) / 8.0)) * r + p + Vector3(0, h - 0.12, 0)
		var t := p + Vector3(0, h + 0.33, 0)
		var col := a if k % 2 == 0 else b
		var n := ((u + v) * 0.5 - p - Vector3(0, h - 0.12, 0)).normalized() * 0.4 + Vector3.UP
		_tri("plain", t, u, v, n.normalized(), col)
		_quad("plain", u, v, v - Vector3(0, 0.16, 0), u - Vector3(0, 0.16, 0), (n - Vector3.UP).normalized(), col)
		_strut(p + Vector3(0, h - 0.25, 0), (t + u) * 0.5, 0.012, Color("b9bec1"))
	_post_hit(p, 0.06, h)


## Lọ thủy tinh kẹo lạc, kẹo dồi.
func _jar(p: Vector3, col: Color) -> void:
	_turned("trim", p, [[0.075, 0.0], [0.08, 0.17], [0.055, 0.2]], 9, col)
	_turned("trim", p + Vector3(0, 0.2, 0), [[0.065, 0.0], [0.065, 0.035], [0.0, 0.035]], 9, Color("c9241c"))


func _tra_da() -> void:
	_cafe_at("tra-da")
	var g := func(x: float, z: float) -> Vector3: return Vector3(x, _low(x, z) - 0.02, z)
	_paving(-2.6, 2.6, 0.0, 2.6)
	# bàn bán hàng thấp: ấm ủ, phích, lọ kẹo, cốc thủy tinh, chanh
	var t: Vector3 = g.call(0.2, 0.75)
	_box3("wood", t + Vector3(-0.75, 0.56, -0.32), t + Vector3(0.75, 0.61, 0.32), Color("8a5f3a"))
	for a: float in [-0.68, 0.68]:
		for b: float in [-0.26, 0.26]:
			_strut(t + Vector3(a, 0, b), t + Vector3(a, 0.56, b), 0.05, Color("6f4a2c"))
	_box3("trim", t + Vector3(-0.72, 0.14, 0.27), t + Vector3(0.72, 0.52, 0.30), Color("2b63b8"))
	_say("TRÀ ĐÁ - NHÂN TRẦN", t.x, t.y + 0.33, t.z + 0.315, 0.16, 1.34, Color.WHITE, 45.0, 5)
	_hit3(t + Vector3(-0.75, 0, -0.32), t + Vector3(0.75, 0.62, 0.32))
	for k in 4:
		_jar(t + Vector3(-0.6 + 0.2 * k, 0.61, -0.15), [Color("d9a55a"), Color("e8d6a8"), Color("c98a3a"), Color("8fb84a")][k])
	_turned("trim", t + Vector3(0.35, 0.61, -0.12), [[0.10, 0.0], [0.11, 0.12], [0.07, 0.22], [0.0, 0.25]], 11, Color("e6dfd0"))
	_strut(t + Vector3(0.45, 0.70, -0.12), t + Vector3(0.56, 0.80, -0.12), 0.025, Color("e6dfd0"))
	_turned("trim", t + Vector3(0.62, 0.61, -0.1), [[0.07, 0.0], [0.07, 0.30], [0.045, 0.36], [0.045, 0.40], [0.0, 0.40]], 10, Color("b83a4a"))
	for k in 8:
		_turned("glass", t + Vector3(-0.55 + 0.11 * k, 0.61, 0.14), [[0.028, 0.0], [0.036, 0.11]], 8, Color("b98a45") if k % 3 else Color("c9d6d2"))
	# thùng đá xốp xanh, bếp than, bàn ghế nhựa
	var ice: Vector3 = g.call(1.55, 0.65)
	_box3("trim", ice + Vector3(-0.32, 0, -0.22), ice + Vector3(0.32, 0.42, 0.22), Color("2f74c4"), true)
	_box3("trim", ice + Vector3(-0.34, 0.42, -0.24), ice + Vector3(0.34, 0.50, 0.24), Color("eef1f2"))
	for q: Array in [[-1.75, 1.65, "2f62b8"], [-0.45, 2.0, "c8283a"], [1.05, 1.95, "2f62b8"]]:
		var p: Vector3 = g.call(q[0], q[1])
		_low_table(p, Color(q[2]))
		_turned("glass", p + Vector3(0.08, 0.45, 0.03), [[0.028, 0.0], [0.036, 0.11]], 8, Color("b98a45"))
		_turned("glass", p + Vector3(-0.1, 0.45, -0.05), [[0.028, 0.0], [0.036, 0.11]], 8, Color("b98a45"))
		for k in 3:
			var a := TAU * k / 3.0 + float(q[0])
			_low_stool(g.call(p.x + cos(a) * 0.5, p.z + sin(a) * 0.42), Color("c8283a") if k % 2 else Color("2f8f57"))
	_low_stool(g.call(0.2, 0.2), Color("c8283a"))
	_parasol(g.call(-0.75, 0.75), 1.5, 2.25, Color("c8283a"), Color("f2efe6"))
	_parasol(g.call(1.35, 1.35), 1.2, 2.2, Color("2f62b8"), Color("f2efe6"))
	_light(Vector3(0.2, 2.0, 1.0), 6.0, Color("ffdca6"))


func _nuoc_mia() -> void:
	_cafe_at("nuoc-mia")
	var g := func(x: float, z: float) -> Vector3: return Vector3(x, _low(x, z) - 0.02, z)
	_paving(-2.4, 2.4, 0.0, 2.4)
	_on(g.call(-0.75, 0.8), 0.0, func() -> void: # xe nước mía: thân inox, tủ kính, trục ép, biển vàng xanh
		_box3("steel", Vector3(-0.75, 0.22, -0.34), Vector3(0.75, 0.92, 0.34), Color("cdd2d4"))
		_face_q("trim", -0.72, 0.72, 0.28, 0.88, 0.344, Color("3a8f4b"))
		_say("NƯỚC MÍA", 0, 0.64, 0.36, 0.26, 1.3, Color("f9e04a"), 60.0, 7)
		_say("SIÊU SẠCH - 10.000Đ", 0, 0.40, 0.36, 0.12, 1.2, Color.WHITE, 35.0, 4)
		for x: float in [-0.72, 0.72]:
			for z: float in [-0.31, 0.31]:
				_strut(Vector3(x, 0.92, z), Vector3(x, 1.78, z), 0.035, Color("dfe2e3"))
		_box3("trim", Vector3(-0.82, 1.78, -0.42), Vector3(0.82, 2.12, 0.42), SUN_YELLOW)
		_say("MÍA ĐÁ - NƯỚC CAM - TRÀ CHANH", 0, 1.95, 0.44, 0.18, 1.55, Color("1f6a3a"), 55.0, 6)
		_box3("steel", Vector3(-0.32, 0.92, -0.2), Vector3(0.22, 1.42, 0.1), Color("b9bec1"))
		for y: float in [1.08, 1.24]:
			_tube(Vector3(-0.24, y, 0.10), Vector3(0.14, y, 0.10), 0.07, 0.07, Color("8f969a"), "steel", 10)
		_tube(Vector3(0.22, 1.16, -0.05), Vector3(0.30, 1.16, -0.05), 0.2, 0.2, Color("c9241c"), "trim", 14)
		_face_q("clear", -0.72, 0.72, 0.93, 1.76, 0.33, Color.WHITE)
		_turned("trim", Vector3(-0.52, 0.92, 0.0), [[0.10, 0.0], [0.12, 0.22], [0.0, 0.22]], 10, Color("b9c24a"))
		for k in 4:
			_cup(Vector3(0.38 + 0.09 * k, 0.92, 0.1), Color("c4cc58"))
		for x: float in [-0.5, 0.5]:
			_wheel(Vector3(x, 0.2, 0.36), 0.2, 0.05)
		_hit3(Vector3(-0.75, 0, -0.36), Vector3(0.75, 2.0, 0.4)))
	for k in 9: # bó mía dựng
		var p: Vector3 = g.call(-1.85 + 0.045 * k, 0.45 + 0.05 * (k % 3))
		_tube(p, p + Vector3(0.10 + 0.02 * k, 1.9, -0.22), 0.019, 0.017, Color("6f7a3a") if k % 2 else Color("8a5a5f"), "trim", 6)
	for q: Array in [[0.85, 1.0, "e2673a"], [1.75, 1.7, "2f8f57"], [0.55, 1.95, "e2673a"]]:
		var p: Vector3 = g.call(q[0], q[1])
		_low_table(p, Color(q[2]))
		_cup(p + Vector3(0.08, 0.45, 0.03), Color("c4cc58"))
		_cup(p + Vector3(-0.1, 0.45, -0.05), DRINKS[0])
		for k in 2:
			var a := PI * k + 0.4 + float(q[0])
			_low_stool(g.call(p.x + cos(a) * 0.5, clampf(p.z + sin(a) * 0.42, 0.15, 2.3)), Color("c8283a") if k % 2 else Color("2f62b8"))
	_parasol(g.call(1.25, 1.35), 1.35, 2.25, Color("3a8f4b"), Color("f6e27a"))
	_light(Vector3(-0.2, 1.9, 1.3), 6.0, Color("ffe2b4"))


# ---------- xe, người, lối thử ----------

func _facing_t(k: String, x: float, z: float, yaw: float) -> Transform3D:
	var o := _on_ground(k, x, z)
	var f := _w(k, x + sin(yaw), 0, z + cos(yaw)) - _w(k, x, 0, z)
	return Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), o)


func _vehicles() -> void:
	var bikes := []
	for q: Array in [["mixue", -0.75, 1.75, 2.6], ["mixue", 2.6, 1.5, 2.9], ["kati", -4.6, 2.6, 2.75], ["kati", -3.7, 2.8, 2.9], ["kati", 2.2, 2.2, 0.2], ["kati", 3.1, 2.1, 0.1], ["long", -1.0, 1.55, 1.5]]:
		bikes.append(_facing_t(q[0], q[1], q[2], q[3]))
	_bikes_fine(bikes, car_mat, "CafeBikes")


func _folk() -> void:
	var stand := func(k: String, kind: String, x: float, y: float, z: float, a: float, shirt: Color, talk := false) -> void:
		var s: Dictionary = cafes.shops[k]
		var p := _w(k, x, y, z) if y > 0.0 else _on_ground(k, x, z)
		Crowd.add(kind, PackedVector3Array([p]), atan2(float(s.z[0]), -float(s.z[1])) + PI + a, talk, shirt)
	var white := Color("f2f2ee")
	# a = 0: nhìn ra đường, PI: nhìn vào quán
	stand.call("mixue", "nu_tre", 1.0, MF, -6.6, 0.0, MIX_RED)
	stand.call("mixue", "hs_nu", 0.7, MF, -4.7, PI, white)
	stand.call("mixue", "hs_nam", 1.5, MF, -4.6, PI - 0.3, white, true)
	stand.call("mixue", "nu_vay", 1.4, 0.0, 1.5, PI * 0.8, Color("d59ab0"))
	stand.call("kati", "nam_tre", -4.3, KF, -3.0, 0.0, Color("4a4c50"))
	stand.call("kati", "hs_nu", -3.9, KF, -1.1, PI, white)
	stand.call("kati", "hs_nu", -2.0, 0.0, 1.7, -PI * 0.4, white, true)
	stand.call("kati", "hs_nam", -2.8, 0.0, 1.8, PI * 0.4, white, true)
	stand.call("anvat", "co_cho", -2.3, 0.0, 0.45, 0.0, Color("b23a3a"))
	stand.call("anvat", "be_nam", -3.0, 0.0, 2.3, PI * 0.8, Color("35689f"))
	stand.call("anvat", "be_nu", -1.35, 0.0, 2.2, -PI * 0.75, Color("d59ab0"))
	stand.call("anvat", "nu_tre", 0.6, AF, -6.5, 0.0, SUN_YELLOW)
	stand.call("long", "nam_tre", 1.2, LF, -6.4, 0.0, Color("4a4c50"))
	stand.call("long", "nam_so_mi", -1.05, 0.0, 3.0, PI, Color("a9c0d2"), true)
	stand.call("tra-da", "co_cho", 0.45, 0.0, 0.15, 0.0, Color("7c5a86"))
	stand.call("tra-da", "nam_tre", -2.2, 0.0, 2.35, PI * 0.8, Color("35689f"), true)
	stand.call("nuoc-mia", "nu_tre", -0.75, 0.0, 0.2, 0.0, Color("5c8f6c"))
	stand.call("nuoc-mia", "hs_nam", -1.75, 0.0, 1.35, PI * 0.75, white)
	stand.call("nuoc-mia", "hs_nu", -1.95, 0.0, 2.05, PI * 0.8, white, true)


## Chỗ lấy đồ ở quầy: điểm trên mép quầy, khách đứng cách 1 m phía trước.
func _serve() -> void:
	for q: Array in [["mixue", 0.2, MF, -5.6, "Mixue", ["sua", "nuoc_suoi", "cam"]], ["kati", -3.75, KF, -1.9, "Trà sữa Kati Vân", ["sua", "nuoc_suoi", "cam"]],
			["anvat", 0.0, AF, -5.55, "Ăn Vặt Cát Bà", ["banh_mi_cay", "khoai_lang", "nuoc_suoi", "sua"]], ["long", 0.2, LF, -5.5, "Long Coffee", ["nuoc_suoi", "sua", "banh_mi_cay"]],
			["tra-da", 0.31, 0.0, 0.9, "quán trà đá", ["nuoc_suoi", "chuoi"]], ["nuoc-mia", -0.75, 0.0, 1.0, "xe nước mía", ["nuoc_suoi", "cam", "dua"]]]:
		var s: Dictionary = cafes.shops[q[0]]
		var at := _w(q[0], q[1], q[2], q[3]) if q[2] > 0.0 else _on_ground(q[0], q[1], q[3])
		counters.append({"id": "quan-" + str(q[0]), "name": q[4], "sign": "", "at": at, "turn": rad_to_deg(atan2(float(s.z[0]), -float(s.z[1]))), "items": q[5]})


## Lối đi thử (tests/check_catco.gd -- --part=cafe).
func _routes() -> void:
	var path := func(k: String, name_: String, pts: Array) -> void:
		var out := PackedVector3Array()
		for q: Array in pts:
			out.append(_w(k, q[0], q[2], q[1]) if q.size() > 2 else _on_ground(k, q[0], q[1]))
		walk_paths.append([name_, out])
	path.call("mixue", "Mixue: phố -> cửa -> quầy", [[0.3, 4.4], [0.3, 1.0], [0.2, -0.3, MF], [0.2, -4.3, MF], [-1.3, -5.0, MF], [-1.3, -7.4, MF]])
	path.call("kati", "Kati Vân: phố -> cửa -> quầy", [[-2.6, 7.0], [-2.6, 1.0], [-2.6, -0.3, KF], [-2.5, -2.4, KF], [-3.2, -3.4, KF]])
	path.call("kati", "Kati Vân: dọc vỉa hè", [[-6.4, 4.0], [5.6, 4.0]])
	path.call("anvat", "Ăn Vặt: phố -> cửa -> quầy", [[-0.4, 4.0], [-0.4, 1.0], [-0.1, -0.4, AF], [-0.1, -4.8, AF]])
	path.call("long", "Long Coffee: phố -> bậc -> quầy", [[-0.25, 5.0], [-0.25, 2.2], [0.2, 1.05], [0.2, -0.3, LF], [-0.6, -3.0, LF], [-0.6, -4.9, LF]])
	path.call("tra-da", "quán trà đá: vỉa hè trước quán", [[-3.4, 3.2], [3.4, 3.2]])
	path.call("nuoc-mia", "quán nước mía: mép đường trước quán", [[-3.0, 3.1], [3.0, 3.1]])
