class_name Neighbourhood
extends Landmarks
## Tổ dân phố 3 (Cát Bà): 354 nhà trong các ngõ sau Phố Hà Sen, có nhà nằm trên dốc.
## Mặt bằng, hướng, kiểu và màu mái: đo trên ảnh vệ tinh Esri z18 (tools/tdp3.py -> data/tdp3_ground.json).
## ESTIMATED: số tầng, chiều cao, cao độ nền. TRANG TRÍ: mặt tiền, màu tường, cửa, ban công, rào, cột điện, xe, chậu cây.
## Không ghi số nhà, tên chủ hộ hay biển hiệu vì không có nguồn (UNKNOWN).

const F0 := 3.5 # m: tầng trệt
const FH2 := 3.2 # m: các tầng trên
const CELL := 85.0
const PAINT := ["f4f1ea", "f1ede1", "f6f4ef", "efe3c4", "ecd9a0", "e9cf8e", "d5e0cf", "cfdce2", "ecd6c8", "c4c2bb", "f3efe4", "e6e2d8", "dfd3bd", "bfcdc4"]
const ACCENT := ["8a6a4f", "6d7174", "f7f5f0", "5d7f9a", "6f8f7c", "a2553f", "b9a37e", "474b4e", "c9b48c"]
const CEMENT := Color("a8a398")
const FRAMES := ["2f3236", "e9e7e1", "5a3a2a", "6e747a", "3d4f45"]
const RANGES := {"trim": 300.0, "glass": 420.0, "pane": 420.0, "steel": 240.0, "plain": 420.0, "fine": 95.0, "bulb": 320.0, "wood": 300.0, "thin": 240.0, "net": 160.0, "joint": 38.0}

var town := {}
var _w := 0.0
var _dep := 0.0
var _y := 0.0
static var keep_out: Array[PackedVector2Array] = [] # vùng (Godot x, z) không trồng cây, không đỗ xe máy: mặt tiền quán nước ở Hà Sen (main.gd đặt)
var _shrubs: Array[Transform3D] = []
var _bikes: Array = []
var _tops: Array = []


static func load_town() -> Dictionary:
	if not FileAccess.file_exists("res://data/tdp3_ground.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/tdp3_ground.json"))


## `base`: Landmarks đã dựng, dùng chung vật liệu. `data`: khu khác có cùng dạng dữ liệu (khu đầu Phố Tùng Thu, tools/tung_thu.py).
func raise_town(base: Landmarks, leaf_mat: Material, bike_mat: Material, data := {}) -> void:
	town = load_town() if data.is_empty() else data
	if town.is_empty():
		return
	_mats = base._mats.duplicate()
	_mats["fine"] = _mats["trim"]
	_mats["joint"] = _mats["trim"]
	var cells := {}
	for h in town.houses:
		var key := Vector2i(floori(float(h.ring[0][0]) / CELL), floori(float(h.ring[0][1]) / CELL))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(h)
	for key: Vector2i in cells:
		_cell("Town_%d_%d" % [key.x, key.y], func() -> void:
			for h in cells[key]:
				_house(h))
	_cell("TownWalls", _edge_walls)
	_joints()
	_poles()
	_plants(leaf_mat)
	_mopeds(bike_mat)
	_walks()


func _cell(prefix: String, make: Callable) -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	make.call()
	_finish(_mats, prefix, 2200.0, ["trim", "thin", "glass", "pane", "bulb", "net", "fine", "joint", "granite", "paver", "soil", "steel"])
	for c in get_children():
		if c is MeshInstance3D and str(c.name).begins_with(prefix + "_"):
			var k := str(c.name).trim_prefix(prefix + "_")
			if RANGES.has(k):
				c.visibility_range_end = RANGES[k]


# ---------- hình cơ bản ----------

func _quad_c(mat: String, p: Array, n: Vector3, c: Array) -> void:
	var st: SurfaceTool = _st[mat]
	var flip := (Vector3(p[1]) - Vector3(p[0])).cross(Vector3(p[2]) - Vector3(p[0])).dot(n) > 0.0
	for i: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
		st.set_color(c[i])
		st.set_normal(n)
		st.add_vertex(p[i])


## Tường quét vôi: chân ố sẫm, lên cao sáng dần.
func _wall(a: Vector2, b: Vector2, y0: float, y1: float, n: Vector2, col: Color, mat := "wall") -> void:
	var ym := minf(y0 + 1.1, y1)
	var dirt := col.darkened(0.2).lerp(Color("8a8270"), 0.12)
	_quad_c(mat, [_v(a, y0), _v(b, y0), _v(b, ym), _v(a, ym)], _d3(n), [dirt, dirt, col, col])
	if y1 > ym + 0.01:
		var top := col.darkened(0.05)
		_quad_c(mat, [_v(a, ym), _v(b, ym), _v(b, y1), _v(a, y1)], _d3(n), [col, col, top, top])


func _gy(s: float, t: float) -> float:
	var p := _p(s, t)
	return terrain.surface_at(p.x, p.y)


## Cạnh k: 0 mặt tiền, 1 đầu s = rộng, 2 lưng, 3 đầu s = 0. Trả về [đầu, cuối, pháp tuyến].
func _side(k: int) -> Array:
	match k:
		0: return [_p(0, 0), _p(_w, 0), _n]
		1: return [_p(_w, 0), _p(_w, -_dep), _u]
		2: return [_p(_w, -_dep), _p(0, -_dep), -_n]
	return [_p(0, -_dep), _p(0, 0), -_u]


func _glazed(c: Vector2, d: Vector2, n: Vector2, y: float, w: float, h: float, cols: int, frame: Color, lit: bool, bars := false, tall := false) -> void:
	_panel("trim", c + n * 0.03 - d * w * 0.5, c + n * 0.03 + d * w * 0.5, y, y + h, n, frame)
	var pw := (w - 0.08) / cols
	for k in cols:
		var a := c + n * 0.045 + d * (-w * 0.5 + 0.04 + pw * k + 0.045)
		if tall: # cửa kính ban công: ô kính dài, chân pa nô
			_panel("pane" if lit else "glass", a, a + d * (pw - 0.09), y + 0.42, y + h - 0.08, n, Color("ffc98a") if lit else Color("31424a"))
		else:
			_panel("pane" if lit else "glass", a, a + d * (pw - 0.09), y + 0.07, y + h - 0.07, n, Color("ffc98a") if lit else Color("31424a"))
	if not tall:
		_box_at("fine", c, d, n, w + 0.16, 0.0, 0.1, y - 0.08, y, frame.lightened(0.35))
	if bars: # hoa sắt chống trộm
		var m := maxi(3, roundi(w / 0.16))
		for k in m + 1:
			var q := c + n * 0.13 + d * (-w * 0.5 + w * k / m)
			_panel("fine", q - d * 0.009, q + d * 0.009, y - 0.02, y + h + 0.02, n, Color("d9d9d4") if frame.v < 0.5 else Color("55595d"))
		for yy: float in [0.0, h * 0.5, h]:
			_panel("fine", c + n * 0.13 - d * w * 0.5, c + n * 0.13 + d * w * 0.5, y + yy - 0.012, y + yy + 0.012, n, Color("d9d9d4") if frame.v < 0.5 else Color("55595d"))


## Hộp tựa vào tường: tâm c trên tường, dọc d, nhô từ o0 tới o1.
func _box_at(mat: String, c: Vector2, d: Vector2, n: Vector2, l: float, o0: float, o1: float, y0: float, y1: float, col: Color) -> void:
	_block(mat, c + n * (o0 + o1) * 0.5, d, l, o1 - o0, y0, y1, col)


# ---------- một căn nhà ----------

func _house(h: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(h.id)
	var ring := _game_ring(h.ring)
	var k0 := int(h.front)
	_o = ring[k0]
	_u = (ring[(k0 + 1) % 4] - _o).normalized()
	_w = ring[k0].distance_to(ring[(k0 + 1) % 4])
	_dep = ring[(k0 + 1) % 4].distance_to(ring[(k0 + 2) % 4])
	_n = _u.orthogonal()
	if (ring[(k0 + 2) % 4] - _o).dot(_n) > 0.0:
		_n = -_n
	_y = float(h.y)
	var floors := int(h.floors)
	var kind := str(h.roof)
	var area := _w * _dep
	var open := []
	var gap := []
	for k in 4:
		open.append(float(h.open[(k0 + k) % 4]))
		gap.append(float(h.gap[(k0 + k) % 4]))
	var lane: bool = h.has("lane")
	var setback := float(h.get("setback", h.get("free", 1.0)))

	# Mặt đất quanh chân tường: móng ăn xuống dưới chỗ thấp nhất.
	var low := _y
	var ground := [] # theo cạnh: mặt đất cao nhất sát tường
	for k in 4:
		var e := _side(k)
		var hi := -INF
		for i in 9:
			var p: Vector2 = Vector2(e[0]).lerp(e[1], i / 8.0) + Vector2(e[2]) * 0.3
			var g := terrain.surface_at(p.x, p.y)
			low = minf(low, g)
			hi = maxf(hi, g)
		ground.append(hi)

	var paint := Color(str(PAINT[rng.randi() % PAINT.size()]))
	if h.has("paint"): # màu đặt riêng (tools/tdp3_fill.py)
		paint = Color(str(h.paint))
	var accent := Color(str(ACCENT[rng.randi() % ACCENT.size()]))
	var frame := Color(str(FRAMES[rng.randi() % FRAMES.size()]))
	var side_col := CEMENT.lightened(rng.randf_range(-0.05, 0.12)) if rng.randf() < 0.34 and floors > 1 else paint.darkened(0.04)
	# Hông nhà ống thường để thô: 1 = trát xi măng, 2 = gạch lộ trong khung bê tông, 0 = sơn cùng màu mặt tiền.
	var raw := 0 if side_col.is_equal_approx(paint.darkened(0.04)) else (2 if floors > 1 and rng.randf() < 0.3 else 1)
	var hut := area < 16.0 and floors == 1
	if hut and rng.randf() < 0.5:
		paint = CEMENT.lightened(0.08)
		side_col = paint
	var first := 3.0 if floors == 1 else F0
	var top := _y + first + (floors - 1) * FH2
	var open_top := kind == "s" and floors >= 2 and area > 30.0 and rng.randf() < 0.45 # sân thượng che mái tôn trên khung thép
	var body := top - FH2 if open_top else top

	# Móng, thân nhà.
	for k in 4:
		var e := _side(k)
		_quad("concrete", _v(e[0], low - 0.5), _v(e[1], low - 0.5), _v(e[1], _y), _v(e[0], _y), _d3(e[2]), Color("948e82"))
		var brick := raw == 2 and k > 0
		_wall(e[0], e[1], _y, body, e[2], paint if k == 0 else (Color("a8654c") if brick else side_col), "brick" if brick else "wall")
		if k > 0 and floors > 1 and float(gap[k]) > 0.12:
			_side_frame(e, body, first, raw, side_col, rng)
	if low < _y - 0.9: # giằng móng lộ ra ở phía thấp
		for k in 4:
			var e := _side(k)
			if float(ground[k]) < _y - 0.2:
				_box_at("concrete", (Vector2(e[0]) + Vector2(e[1])) * 0.5, (Vector2(e[1]) - Vector2(e[0])).normalized(), e[2], Vector2(e[0]).distance_to(e[1]), 0.0, minf(0.06, float(gap[k]) * 0.5), _y - 0.26, _y - 0.02, Color("a9a396"))
	_hit_box(0, _w, -_dep, 0, low - 0.4, body)

	var lit := func() -> bool: return rng.randf() < 0.3
	_ground_floor(h, rng, first, lane, setback, paint, accent, frame, hut, floors, lit)
	_upper_floors(h, rng, first, floors - (1 if open_top else 0), paint, accent, frame, lit)
	_side_openings(rng, first, floors - (1 if open_top else 0), open, gap, frame, lit)

	# Mái.
	var col := Color(str(h.color)) if h.color != null else Color("8d9094")
	var eave := []
	for k in 4:
		eave.append(clampf(float(gap[k]) - 0.08, 0.0, 0.32))
	if lane:
		eave[0] = minf(float(eave[0]) + 0.25, 0.55) if float(gap[0]) > 0.7 else eave[0]
	_flat("concrete", _rect(0, _w, -_dep, 0), body, Color("a7a196"), false)
	match kind:
		"f": _terrace(rng, body, floors, paint, accent, col)
		"t": _pitched("tile", top, eave, col, side_col, 0.5, rng.randf() < 0.45 and minf(_w, _dep) > 4.5, false)
		_:
			if open_top:
				_open_top(rng, body, top, paint, accent)
			_pitched("sheet", top, eave, col, side_col, rng.randf_range(0.16, 0.26), false, open_top)
	if float(h.get("yard", 0.0)) > 1.2:
		_yard(h, rng, paint, accent)
	if lane and floors > 1 and float(h.get("balcony", 0.0)) >= 0.5 and rng.randf() < 0.2: # cờ treo trước hiên như ngày lễ
		var side := 0.25 if rng.randf() < 0.5 else _w - 0.25
		_flag(_p(side, 0.12), _y + 2.5, 2.1, (_n + _u * 0.35).normalized(), 1.0, Color("c8202b"), true)


func _ground_floor(h: Dictionary, rng: RandomNumberGenerator, first: float, lane: bool, setback: float, paint: Color, accent: Color, frame: Color, hut: bool, floors: int, lit: Callable) -> void:
	var y := _y
	var door := clampf(float(h.get("door", 0.5)) * _w, 0.0, _w)
	var dw := 1.0
	var style := 0 # 0 cửa gỗ/nhôm + cửa sổ, 1 cửa cuốn, 2 cửa xếp sắt, 3 kính khung nhôm rộng
	if hut:
		dw = minf(0.95, _w - 0.9)
	elif lane and _w >= 3.3 and rng.randf() < 0.62:
		style = [1, 1, 2, 3][rng.randi() % 4]
		dw = clampf(_w - 1.0, 2.2, 3.7)
	else:
		dw = 1.5 if _w > 3.2 else 1.0
	door = clampf(door, 0.35 + dw * 0.5, maxf(_w - 0.35 - dw * 0.5, 0.35 + dw * 0.5))
	var hd := 2.3 if style == 0 else 2.65
	var c := _p(door, 0)
	match style:
		0:
			var wood := Color("6a4028") if rng.randf() < 0.45 else frame
			_glazed(c, _u, _n, y, dw, hd, 2 if dw > 1.2 else 1, wood, lit.call(), false, true)
		1:
			var steel: Color = [Color("a9b0b4"), Color("c5c8c6"), Color("7d93a3"), Color("8fa391"), Color("b7a98f")][rng.randi() % 5]
			_box_at("trim", c, _u, _n, dw, 0.0, 0.05, y, y + hd, steel)
			for i in 12:
				_panel("fine", c + _n * 0.056 - _u * dw * 0.49, c + _n * 0.056 + _u * dw * 0.49, y + 0.1 + 0.21 * i, y + 0.13 + 0.21 * i, _n, steel.darkened(0.28))
			_box_at("trim", c, _u, _n, dw + 0.2, 0.0, 0.28, y + hd, y + hd + 0.3, steel.darkened(0.12))
			for e: float in [-1.0, 1.0]:
				_box_at("trim", c + _u * e * (dw * 0.5 + 0.05), _u, _n, 0.1, 0.0, 0.09, y, y + hd, steel.darkened(0.3))
		2:
			var steel: Color = [Color("4f86a8"), Color("7a8f86"), Color("9aa0a2"), Color("5c6f64")][rng.randi() % 4]
			_panel("trim", c + _n * 0.02 - _u * dw * 0.5, c + _n * 0.02 + _u * dw * 0.5, y, y + hd, _n, steel.darkened(0.55))
			var m := roundi(dw / 0.22)
			for i in m + 1:
				var q := c + _u * (-dw * 0.5 + dw * i / m)
				_box_at("trim", q, _u, _n, 0.07, 0.02, 0.09, y, y + hd, steel.darkened(0.1 * (i % 2)))
			for yy: float in [0.35, 1.25, 2.2]:
				_panel("fine", c + _n * 0.095 - _u * dw * 0.5, c + _n * 0.095 + _u * dw * 0.5, y + yy, y + yy + 0.05, _n, steel.darkened(0.2))
		3:
			_glazed(c, _u, _n, y, dw, hd, 4, frame, lit.call(), false, true)
			_panel("trim", c + _n * 0.05 - _u * dw * 0.5, c + _n * 0.05 + _u * dw * 0.5, y + 2.0, y + 2.08, _n, frame)
	# Cửa sổ hai bên cửa đi.
	for e: Array in [[0.0, door - dw * 0.5], [door + dw * 0.5, _w]]:
		var room: float = float(e[1]) - float(e[0])
		if room > 1.5:
			var ww := minf(room - 0.7, 1.7)
			var m := (float(e[0]) + float(e[1])) * 0.5
			var sill := 0.95
			if _gy(m, 0.35) < y + sill - 0.1:
				_glazed(_p(m, 0), _u, _n, y + sill, ww, 1.3, 2 if ww < 1.4 else 3, frame, lit.call(), rng.randf() < 0.7)
	# Bậc thềm: đủ bậc từ mặt ngõ/sân lên sàn, không lấn lòng ngõ.
	var g := minf(_gy(door, 0.45), minf(_gy(door - dw * 0.45, 0.45), _gy(door + dw * 0.45, 0.45)))
	var rise := y - g
	var room_out := maxf(setback - 0.08, 0.0) if lane else minf(setback * 0.45, 1.8)
	if rise > 0.05 and room_out > 0.14:
		var steps := clampi(ceili(rise / 0.18), 1, 9)
		var tread := minf(0.29, room_out / steps)
		var stone := Color("aaa496") if rng.randf() < 0.6 else Color("8f4b3c")
		for i in steps:
			var yy := y - rise * i / steps - 0.01
			_box("concrete", door - dw * 0.5 - 0.12, door + dw * 0.5 + 0.12, 0.0, tread * (i + 1), g - 0.4, yy, stone.darkened(0.05 * (i % 2)))
			_hit_box(door - dw * 0.5 - 0.12, door + dw * 0.5 + 0.12, 0.0, tread * (i + 1), g - 0.4, yy)
	# Mái hiên tôn/tấm lấy sáng trên cửa khi không có ban công che.
	var has_balcony: bool = floors > 1 and float(h.get("balcony", 0.0)) >= 0.5
	if not has_balcony and rng.randf() < 0.7 and float(h.get("balcony", 0.0)) >= 0.5:
		var d := minf(float(h.balcony), 1.0)
		var s0 := maxf(door - dw * 0.5 - 0.4, 0.05)
		var s1 := minf(door + dw * 0.5 + 0.4, _w - 0.05)
		var yy := y + minf(first - 0.18, 2.95)
		var tin: Color = [Color("3f6fa8"), Color("a5493a"), Color("4f7f63"), Color("b9bdbe")][rng.randi() % 4]
		_quad("sheet", _q(s0, 0.0, yy), _q(s1, 0.0, yy), _q(s1, d, yy - 0.28), _q(s0, d, yy - 0.28), (_d3(_n) * 0.28 + Vector3.UP * d).normalized(), tin)
		_box("steel", s0, s1, d - 0.04, d, yy - 0.33, yy - 0.28, Color("8d9296"))
		for s: float in [s0 + 0.06, s1 - 0.06]:
			_strut(_q(s, 0.02, yy - 0.75), _q(s, d - 0.05, yy - 0.3), 0.035, Color("8d9296"))
	elif has_balcony and rng.randf() < 0.35: # đèn hiên
		_box("bulb", door - 0.12, door + 0.12, 0.35, 0.59, y + first - 0.24, y + first - 0.17, Color("ffe3b0"), false, true)
	# Dải chân tường mặt tiền, công tơ điện, chậu cây, xe máy.
	if not hut and rng.randf() < 0.5:
		var tile := accent.lerp(Color("8f8a80"), 0.35)
		for e: Array in [[0.03, door - dw * 0.5 - 0.06], [door + dw * 0.5 + 0.06, _w - 0.03]]:
			if float(e[1]) - float(e[0]) > 0.15:
				_panel("trim", _p(e[0], 0.012), _p(e[1], 0.012), y, y + 0.62, _n, tile)
	if rng.randf() < 0.5 and not hut:
		var s := 0.3 if door > _w * 0.5 else _w - 0.3
		_box("fine", s - 0.14, s + 0.14, 0.0, 0.16, y + 1.75, y + 2.15, Color("d4d6d2"))
		_box("fine", s - 0.015, s + 0.015, 0.0, 0.03, y + 2.15, y + first, Color("3a3c3e"))
	var space := float(h.get("yard", 0.0))
	if space <= 1.2 and lane and setback > 0.75 and not hut:
		for i in rng.randi_range(0, 3):
			var s := rng.randf_range(0.3, _w - 0.3)
			if absf(s - door) > dw * 0.5 + 0.35:
				_pot_small(_p(s, 0.28), _gy(s, 0.28), rng)
		if setback > 1.0 and _w - dw > 2.0 and rng.randf() < 0.4:
			var s := door + dw * 0.5 + 1.1 if door < _w * 0.5 else door - dw * 0.5 - 1.1
			_bike(s, 0.55, 0.0)


func _upper_floors(h: Dictionary, rng: RandomNumberGenerator, first: float, floors: int, paint: Color, accent: Color, frame: Color, lit: Callable) -> void:
	if floors < 2:
		return
	var bd := float(h.get("balcony", 0.0))
	var style := rng.randi() % 4 # 0 song sắt, 1 tường đặc, 2 kính, 3 con tiện
	var bays := maxi(1, roundi(_w / 2.7))
	var fins := _w > 3.4 and rng.randf() < 0.55
	var total := first + (floors - 1) * FH2
	if fins: # trụ ốp hai mép mặt tiền
		for s: float in [0.13, _w - 0.13]:
			_box("wall", s - 0.13, s + 0.13, 0.0, 0.1, _y + first, _y + total, accent.lerp(paint, 0.35))
	for f in range(1, floors):
		var y := _y + first + (f - 1) * FH2
		_box("wall", 0.0, _w, 0.0, 0.07, y - 0.2, y, accent.lerp(paint, 0.55))
		var with_balcony: bool = bd >= 0.5 and (f == 1 or rng.randf() < 0.75)
		if with_balcony:
			var b0 := 0.16
			var b1 := _w - 0.16
			if _w > 6.5 and rng.randf() < 0.5:
				b1 = _w * 0.62
			_box("wall", b0, b1, 0.0, bd, y - 0.13, y, paint.darkened(0.03), false, true)
			_balcony(b0, b1, bd, y, style, accent, paint, rng)
		for k in bays:
			var s := _w * (k + 0.5) / bays
			if with_balcony and k == 0:
				_glazed(_p(s, 0), _u, _n, y + 0.03, minf(_w / bays - 0.7, 1.9), 2.35, 2 if _w / bays < 2.6 else 3, frame, lit.call(), false, true)
			else:
				var ww := clampf(_w / bays - 0.9, 0.7, 1.7)
				_glazed(_p(s, 0), _u, _n, y + 0.9, ww, 1.4, 1 if ww < 0.9 else 2, frame, lit.call(), rng.randf() < 0.4)
		if rng.randf() < 0.45: # cục nóng điều hòa
			_ac(_p(_w - 0.6, 0), _u, _n, y + (2.45 if not with_balcony else 0.05), 0.12)


func _balcony(s0: float, s1: float, d: float, y: float, style: int, accent: Color, paint: Color, rng: RandomNumberGenerator) -> void:
	var sides := [[_p(s0, d - 0.05), _p(s1, d - 0.05), _n], [_p(s0 + 0.05, 0.02), _p(s0 + 0.05, d - 0.05), -_u], [_p(s1 - 0.05, 0.02), _p(s1 - 0.05, d - 0.05), _u]]
	for e: Array in sides:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var l := a.distance_to(b)
		var dir := (b - a) / l
		var m := (a + b) * 0.5
		match style:
			0:
				var steel := accent.darkened(0.25) if accent.v < 0.75 else Color("4a4e52")
				_block("trim", m, dir, l, 0.06, y + 0.92, y + 0.98, steel)
				_block("trim", m, dir, l, 0.04, y + 0.1, y + 0.14, steel)
				for i in range(1, roundi(l / 0.13)):
					var q := a + dir * 0.13 * i
					_panel("fine", q - dir * 0.01, q + dir * 0.01, y + 0.12, y + 0.93, e[2], steel)
			1:
				_block("wall", m, dir, l, 0.1, y, y + 0.9, paint)
				_block("trim", m, dir, l, 0.16, y + 0.9, y + 0.97, accent)
			2:
				_block("trim", m, dir, l, 0.05, y + 0.95, y + 1.0, Color("c9ccce"))
				_panel("glass", a + Vector2(e[2]) * 0.01, b + Vector2(e[2]) * 0.01, y + 0.06, y + 0.92, e[2], Color("6f8b90"))
				_panel("glass", a - Vector2(e[2]) * 0.01, b - Vector2(e[2]) * 0.01, y + 0.06, y + 0.92, -Vector2(e[2]), Color("6f8b90"))
			3:
				_block("wall", m, dir, l, 0.14, y + 0.84, y + 0.95, paint.lightened(0.05))
				_block("wall", m, dir, l, 0.12, y, y + 0.12, paint)
				for i in maxi(2, roundi(l / 0.24)):
					var q := a + dir * (0.12 + 0.24 * i)
					if q.distance_to(a) < l:
						_block("trim", q, dir, 0.09, 0.09, y + 0.12, y + 0.84, paint.lightened(0.06))
	if rng.randf() < 0.5: # chậu cây trên ban công
		for i in rng.randi_range(1, 3):
			var p := _p(rng.randf_range(s0 + 0.3, s1 - 0.3), d - 0.28)
			_shrubs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.35, 0.6)), _v(p, y + 0.25)))
			_post(p, y, y + 0.28, 0.26, Color("9c5a3c"), "fine")
	elif rng.randf() < 0.45: # dây phơi quần áo
		var yy := y + 1.95
		_block("fine", _p((s0 + s1) * 0.5, d * 0.55), _u, s1 - s0 - 0.3, 0.02, yy, yy + 0.02, Color("8a8d90"))
		var s := s0 + 0.35
		while s < s1 - 0.6:
			var cw := rng.randf_range(0.35, 0.6)
			var c: Color = [Color("d9dde0"), Color("4a6fa0"), Color("b84a45"), Color("e4c65e"), Color("5b6b5a"), Color("30343a"), Color("cf8fa0")][rng.randi() % 7]
			_panel("fine", _p(s, d * 0.55 + 0.012), _p(s + cw, d * 0.55 + 0.012), yy - rng.randf_range(0.5, 0.85), yy, _n, c)
			_panel("fine", _p(s, d * 0.55 - 0.012), _p(s + cw, d * 0.55 - 0.012), yy - 0.6, yy, -_n, c)
			s += cw + rng.randf_range(0.08, 0.4)


func _ac(c: Vector2, d: Vector2, n: Vector2, y: float, off: float) -> void:
	_box_at("trim", c, d, n, 0.8, off, off + 0.3, y, y + 0.55, Color("d6d8d4"))
	_panel("fine", c + n * (off + 0.305) - d * 0.3, c + n * (off + 0.305) + d * 0.12, y + 0.06, y + 0.49, n, Color("4e5356"))


## Nhà trong tổ ở gần nhà đang dựng: [vòng nhà, cao độ đỉnh] để biết chỗ tường nào bị che.
func _near_rings() -> Array:
	if _tops.is_empty():
		for h in town.houses:
			var r := PackedVector2Array(_game_ring(h.ring))
			_tops.append([r, float(h.y) + 3.0 + (int(h.floors) - 1) * FH2 + 0.9, (r[0] + r[2]) * 0.5])
	var c := _p(_w * 0.5, -_dep * 0.5)
	return _tops.filter(func(q: Array) -> bool: return c.distance_squared_to(q[2]) < 700.0 and c.distance_squared_to(q[2]) > 0.01)


## Ô cửa rộng ww tâm c trên tường hông có bị nhà bên che không (nhà bên thấp hơn bậu cửa thì không che).
func _hidden(near: Array, c: Vector2, d: Vector2, n: Vector2, ww: float, sill: float) -> bool:
	for q: Array in near:
		if float(q[1]) < sill:
			continue
		for s: float in [-0.5, 0.0, 0.5]:
			for out: float in [0.25, 0.9]:
				if Geometry2D.is_point_in_polygon(c + d * ww * s + n * out, q[0]):
					return true
	return false


## Khung bê tông lộ trên tường hông: dầm từng tầng, cột chia nhịp; tường sơn chỉ có gờ mảnh và vệt nước mưa.
func _side_frame(e: Array, body: float, first: float, raw: int, col: Color, rng: RandomNumberGenerator) -> void:
	var a: Vector2 = e[0]
	var b: Vector2 = e[1]
	var l := a.distance_to(b)
	if l < 2.0:
		return
	var d := (b - a) / l
	var beam := Color("a29d92") if raw == 2 else col.darkened(0.1)
	var y := _y + first
	while y < body + 0.1:
		_box_at("trim", (a + b) * 0.5, d, e[2], l, 0.0, 0.025, y - (0.3 if raw > 0 else 0.1), y, beam)
		y += FH2
	if raw > 0:
		var bays := maxi(1, roundi(l / 3.8))
		for i in bays + 1:
			_box_at("trim", a + d * lerpf(0.12, l - 0.12, float(i) / bays), d, e[2], 0.24, 0.0, 0.02, _y, body, beam)
	for i in int(l / 1.1): # vệt nước mưa từ mép mái xuống
		if rng.randf() < 0.5:
			continue
		var c := a + d * rng.randf_range(0.4, l - 0.4) + Vector2(e[2]) * 0.012
		var w := d * rng.randf_range(0.04, 0.11)
		var h := rng.randf_range(0.8, 2.4)
		var stain := Color("a8654c").darkened(0.35) if raw == 2 else col.darkened(0.15)
		var base := Color("a8654c") if raw == 2 else col.darkened(0.05)
		_quad_c("fine", [_v(c - w * 0.5, body - h), _v(c + w * 0.5, body - h), _v(c + w, body - 0.02), _v(c - w, body - 0.02)], _d3(e[2]), [base, base, stain, stain])


## Hông nhà và lưng nhà: cửa sổ nhỏ ở chỗ thật sự trống và không bị đất vùi.
func _side_openings(rng: RandomNumberGenerator, first: float, floors: int, open: Array, gap: Array, frame: Color, lit: Callable) -> void:
	var near := _near_rings()
	for k in [1, 2, 3]:
		if float(gap[k]) < 0.05:
			continue
		var e := _side(k)
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var l := a.distance_to(b)
		var d := (b - a) / l
		var count := clampi(roundi(l / 4.2), 1, 4)
		for f in floors:
			var y := _y if f == 0 else _y + first + (f - 1) * FH2
			for i in count:
				if rng.randf() < (0.35 if f == 0 else 0.22):
					continue
				var c := a + d * l * (i + 0.5) / count
				var small := rng.randf() < 0.35
				var ww := 0.55 if small else rng.randf_range(0.9, 1.3)
				var hh := 0.55 if small else 1.2
				var sill := 1.75 if small else 0.95
				if ww > l - 0.6 or terrain.surface_at(c.x + Vector2(e[2]).x * 0.5, c.y + Vector2(e[2]).y * 0.5) > y + sill - 0.15:
					continue
				if _hidden(near, c, d, e[2], ww + 0.3, y + sill):
					continue
				_glazed(c, d, e[2], y + sill, ww, hh, 1 if ww < 1.0 else 2, frame, lit.call(), f == 0 and not small)
				if not small and rng.randf() < 0.35 and float(gap[k]) > 0.5:
					_box_at("trim", c, d, e[2], ww + 0.4, 0.0, 0.38, y + sill + hh + 0.12, y + sill + hh + 0.19, Color("c9c5ba"))
			if f > 0 and rng.randf() < 0.25 and float(gap[k]) > 0.7:
				_ac(a + d * l * 0.85, d, e[2], y + 1.9, 0.1)
		if float(gap[k]) > 0.2 and rng.randf() < 0.55: # ống thoát nước
			var q := a + d * 0.22 + Vector2(e[2]) * 0.05
			_block("trim", q, d, 0.09, 0.09, terrain.surface_at(q.x, q.y) - 0.1, _y + first + (floors - 1) * FH2, Color("b9bcb8"))


## Sân thượng: tường bao, tum cầu thang, bồn nước, dây phơi.
func _terrace(rng: RandomNumberGenerator, y: float, floors: int, paint: Color, accent: Color, col: Color) -> void:
	_quad("concrete", _q(0.1, -0.1, y + 0.05), _q(_w - 0.1, -0.1, y + 0.05), _q(_w - 0.1, -_dep + 0.1, y + 0.05), _q(0.1, -_dep + 0.1, y + 0.05), Vector3.UP, col)
	var ph := 0.8 if floors > 1 else 0.35
	for e: Array in [[0.0, _w, -0.13, 0.0], [0.0, _w, -_dep, -_dep + 0.13], [0.0, 0.13, -_dep + 0.13, -0.13], [_w - 0.13, _w, -_dep + 0.13, -0.13]]:
		_box("wall", e[0], e[1], e[2], e[3], y, y + ph, paint if e[3] == 0.0 else paint.darkened(0.05))
	_box("trim", -0.02, _w + 0.02, -0.17, 0.05, y + ph, y + ph + 0.07, accent.lerp(paint, 0.4))
	_box("wall", 0.0, _w, 0.0, 0.09, y - 0.28, y + 0.02, accent.lerp(paint, 0.5))
	var tum := floors > 1 and minf(_w, _dep) > 3.6 and _w * _dep > 30.0
	var spot := Vector2(_w * 0.5, -_dep * 0.5)
	if tum:
		var tw := minf(2.5, _w - 1.2)
		var td := minf(3.4, _dep * 0.42)
		var left := rng.randf() < 0.5
		var s0 := 0.14 if left else _w - tw - 0.14
		var t0 := -_dep + 0.14 if rng.randf() < 0.6 else -_dep * 0.5 - td * 0.5
		for k in 4:
			var r := _rect(s0, s0 + tw, t0, t0 + td)
			var a := r[k]
			var b := r[(k + 1) % 4]
			_wall(a, b, y + 0.05, y + 2.45, _outward(r, a, b), paint.darkened(0.03))
		_box("concrete", s0 - 0.15, s0 + tw + 0.15, t0 - 0.0, t0 + td + 0.25, y + 2.45, y + 2.57, Color("aaa598"), false, true)
		_panel("trim", _p(s0 + tw * 0.5 - 0.4, t0 + td + 0.02), _p(s0 + tw * 0.5 + 0.4, t0 + td + 0.02), y + 0.08, y + 2.05, _n, Color("5b6a72"))
		_tank_on(_p(s0 + tw * 0.5, t0 + td * 0.4), y + 2.57, rng)
		spot = Vector2(s0 + tw + 1.2 if left else s0 - 1.2, -_dep * 0.35)
	elif floors > 1 or rng.randf() < 0.5:
		_tank_on(_p(clampf(_w * 0.72, 0.7, _w - 0.7), -_dep + 0.9), y + 0.05, rng)
	if floors > 1 and _w > 4.0 and rng.randf() < 0.55: # giàn phơi, chậu cây sân thượng
		var s := clampf(spot.x, 0.8, _w - 0.8)
		for i in 2:
			_post(_p(s, spot.y + 1.1 * (1 if i else -1)), y + 0.05, y + 1.75, 0.04, Color("9aa0a4"), "fine")
		_block("fine", _p(s, spot.y), _n, 2.2, 0.03, y + 1.72, y + 1.75, Color("9aa0a4"))
		for i in 4:
			var c: Color = [Color("e6e8ea"), Color("6f8fb8"), Color("c46a5c"), Color("d9c27a")][rng.randi() % 4]
			var q := _p(s, spot.y - 0.85 + 0.45 * i)
			_panel("fine", q - _n * 0.17 + _u * 0.01, q + _n * 0.17 + _u * 0.01, y + 1.0, y + 1.72, _u, c)
			_panel("fine", q - _n * 0.17 - _u * 0.01, q + _n * 0.17 - _u * 0.01, y + 1.0, y + 1.72, -_u, c)
	if floors > 1 and rng.randf() < 0.5:
		for i in rng.randi_range(2, 5):
			var p := _p(rng.randf_range(0.4, _w - 0.4), -0.45)
			_post(p, y + 0.05, y + 0.38, 0.32, Color("8f5a40"), "fine")
			_shrubs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 0.95)), _v(p, y + 0.32)))


## Bồn nước inox nằm ngang hoặc bồn nhựa xanh đứng, trên giá thép.
func _tank_on(p: Vector2, y: float, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.45:
		_tank(p, y + 0.02, 0.5, 1.25)
		return
	var steel := Color("c3c9cc")
	for s: float in [-0.5, 0.5]:
		_block("steel", p + _u * s, _n, 0.9, 0.06, y, y + 0.35, Color("7d8387"))
	const K := 10
	for k in K:
		var a := TAU * k / K
		var b := TAU * (k + 1) / K
		var pa := _d3(_n) * cos(a) * 0.45 + Vector3.UP * (sin(a) * 0.45 + 0.8)
		var pb := _d3(_n) * cos(b) * 0.45 + Vector3.UP * (sin(b) * 0.45 + 0.8)
		var c := _v(p, y)
		var n := ((pa + pb) * 0.5 - Vector3.UP * 0.8).normalized()
		_quad("plain", c + pa - _d3(_u) * 0.75, c + pa + _d3(_u) * 0.75, c + pb + _d3(_u) * 0.75, c + pb - _d3(_u) * 0.75, n, steel.darkened(0.12 * (k % 2)))
		for s: float in [-0.75, 0.75]:
			_tri("plain", c + Vector3.UP * 0.8 + _d3(_u) * s * 1.12, c + pa + _d3(_u) * s, c + pb + _d3(_u) * s, _d3(_u) * signf(s), steel.darkened(0.08))


## Sân thượng có mái tôn trên khung thép, tường lửng.
func _open_top(rng: RandomNumberGenerator, y: float, top: float, paint: Color, accent: Color) -> void:
	_quad("concrete", _q(0.0, 0.0, y + 0.03), _q(_w, 0.0, y + 0.03), _q(_w, -_dep, y + 0.03), _q(0.0, -_dep, y + 0.03), Vector3.UP, Color("9d978b"))
	for e: Array in [[0.0, _w, -0.12, 0.0], [0.0, _w, -_dep, -_dep + 0.12], [0.0, 0.12, -_dep + 0.12, -0.12], [_w - 0.12, _w, -_dep + 0.12, -0.12]]:
		_box("wall", e[0], e[1], e[2], e[3], y, y + 0.95, paint if e[3] == 0.0 else paint.darkened(0.05))
	_box("wall", 0.0, _w, 0.0, 0.08, y - 0.22, y + 0.02, accent.lerp(paint, 0.5))
	var ns := maxi(1, roundi(_w / 3.6))
	var nt := maxi(1, roundi(_dep / 3.6))
	var steel := Color("8c9398")
	for i in ns + 1:
		for j in nt + 1:
			if i in [0, ns] or j in [0, nt]:
				var s := lerpf(0.08, _w - 0.08, float(i) / ns)
				var t := lerpf(-_dep + 0.08, -0.08, float(j) / nt)
				_box("trim", s - 0.045, s + 0.045, t - 0.045, t + 0.045, y + 0.9, top, steel)
	for e: Array in [[0.0, _w, -0.12, -0.04], [0.0, _w, -_dep + 0.04, -_dep + 0.12], [0.04, 0.12, -_dep, 0.0], [_w - 0.12, _w - 0.04, -_dep, 0.0]]:
		_box("trim", e[0], e[1], e[2], e[3], top - 0.1, top - 0.02, steel, false, true)
	if _w * _dep > 34.0: # buồng cầu thang phía sau
		var tw := minf(2.4, _w * 0.5)
		_box("wall", 0.13, tw, -_dep + 0.13, -_dep + 3.0, y, top - 0.12, paint.darkened(0.04))
	_tank_on(_p(_w - 1.0, -_dep + 1.0), y + 0.05, rng)
	if _w > 3.5:
		var s := _w * 0.3
		for i in 5:
			var c: Color = [Color("dfe3e6"), Color("5779a8"), Color("b95a50"), Color("4d5a52"), Color("dcc88a")][rng.randi() % 5]
			var a := _p(s + 0.45 * i, -1.2)
			if s + 0.45 * i < _w - 0.6:
				_panel("fine", a, a + _u * 0.36, y + 1.2, y + 1.95, _n, c)
				_panel("fine", a - _n * 0.02, a - _n * 0.02 + _u * 0.36, y + 1.2, y + 1.95, -_n, c)
		_box("fine", s - 0.1, minf(s + 2.4, _w - 0.3), -1.22, -1.2, y + 1.95, y + 1.97, steel)


## Mái dốc: hai mái theo cạnh dài, bốn mái (`hip`) hoặc một mái khi nhà hẹp. `open`: không xây kín đầu hồi.
func _pitched(mat: String, y: float, eave: Array, col: Color, wall: Color, pitch: float, hip: bool, open: bool) -> void:
	var o := _o
	var u := _u
	var n := _n
	var w := _w
	var dep := _dep
	var e := eave.duplicate()
	# Hệ trục mái: x dọc sống mái, z ngang. Nhà sâu hơn rộng thì sống mái chạy từ trước ra sau.
	var x0 := 0.0
	var x1 := _w
	var z0 := -_dep
	var z1 := 0.0
	if _dep > _w * 1.05:
		_o = _p(0, -_dep)
		var t := _u
		_u = _n
		_n = t
		x1 = dep
		z0 = 0.0
		z1 = w
		e = [eave[1], eave[0], eave[3], eave[2]] # +z, +x, -z, -x
	var a0 := x0 - float(e[3])
	var a1 := x1 + float(e[1])
	var b0 := z0 - float(e[2])
	var b1 := z1 + float(e[0])
	var half := (b1 - b0) * 0.5
	var bm := (b0 + b1) * 0.5
	var rise := maxf(half * pitch, 0.18)
	var yy := y + 0.02
	if hip:
		_ridge_roof(mat, a0, a1, b0, b1, yy, rise, col, true, true, wall)
	else:
		for s: float in [-1.0, 1.0]:
			var edge := b1 if s > 0.0 else b0
			_quad(mat, _q(a0, edge, yy), _q(a1, edge, yy), _q(a1, bm, yy + rise), _q(a0, bm, yy + rise), (_d3(_n * s) * rise + Vector3.UP * half).normalized(), col)
			_box("trim", a0, a1, edge - 0.04, edge + 0.04, yy - 0.12, yy + 0.02, col.darkened(0.25))
		_box("trim", a0, a1, bm - 0.12, bm + 0.12, yy + rise - 0.03, yy + rise + 0.05, col.darkened(0.12))
		for k: Array in [[x0, -1.0], [x1, 1.0]]:
			var nx := _d3(_u * float(k[1]))
			if not open: # tường đầu hồi liền mặt với tường nhà
				var h0 := (z0 - b0) / half * rise
				var h1 := (b1 - z1) / half * rise
				_quad("wall", _q(k[0], z0, yy - 0.03), _q(k[0], z1, yy - 0.03), _q(k[0], z1, yy + h1), _q(k[0], z0, yy + h0), nx, wall)
				_tri("wall", _q(k[0], z0, yy + h0), _q(k[0], z1, yy + h1), _q(k[0], bm, yy + rise), nx, wall)
			else:
				_strut(_q(k[0], z0, yy - 0.03), _q(k[0], bm, yy + rise - 0.05), 0.08, Color("8c9398"))
				_strut(_q(k[0], z1, yy - 0.03), _q(k[0], bm, yy + rise - 0.05), 0.08, Color("8c9398"))
			var rake := a0 if float(k[1]) < 0.0 else a1
			for edge: float in [b0, b1]: # viền mép tôn đầu hồi
				_quad("trim", _q(rake, edge, yy - 0.1), _q(rake, bm, yy + rise - 0.1), _q(rake, bm, yy + rise + 0.02), _q(rake, edge, yy + 0.02), nx, col.darkened(0.25))
	_o = o
	_u = u
	_n = n


## Sân trước có tường rào thấp, cổng sắt mở ngay trước cửa; chân rào đi theo mặt dốc.
func _yard(h: Dictionary, rng: RandomNumberGenerator, paint: Color, accent: Color) -> void:
	var t := float(h.yard)
	var door := clampf(float(h.get("door", 0.5)) * _w, 1.5, maxf(_w - 1.5, 1.5))
	var gate := minf(2.4, _w - 0.8)
	door = clampf(door, gate * 0.5 + 0.2, _w - gate * 0.5 - 0.2)
	var rail := Color("3f4a52") if rng.randf() < 0.6 else Color("d8dad6")
	var parts := [[_p(0.0, 0.05), _p(0.0, t), -_u], [_p(_w, 0.05), _p(_w, t), _u], [_p(0.0, t), _p(door - gate * 0.5, t), _n], [_p(door + gate * 0.5, t), _p(_w, t), _n]]
	for q: Array in parts:
		_low_fence(q[0], q[1], q[2], paint, accent, rail)
	for s: float in [-1.0, 1.0]:
		var p := _p(door + s * gate * 0.5, t)
		var g := terrain.surface_at(p.x, p.y)
		_block("wall", p, _u, 0.32, 0.32, g - 0.5, g + 1.95, paint.darkened(0.03), true)
		_block("trim", p, _u, 0.42, 0.42, g + 1.95, g + 2.05, accent)
		# cánh cổng mở nép vào trong
		var leaf := (-_n + _u * s * 0.12).normalized()
		var l := gate * 0.48
		for k in 7:
			_block("fine", p + leaf * (0.2 + l * k / 6.0), leaf, 0.03, 0.03, g + 0.12, g + 1.7, rail)
		for yy: float in [0.15, 0.9, 1.68]:
			_block("trim", p + leaf * (0.2 + l * 0.5), leaf, l, 0.04, g + yy, g + yy + 0.05, rail)
	if t > 2.4 and rng.randf() < 0.65:
		var s := door + gate * 0.5 + 0.7 if door < _w * 0.5 else door - gate * 0.5 - 0.7
		if s > 0.6 and s < _w - 0.6:
			_bike(s, t * 0.5, PI * 0.5)
	for i in rng.randi_range(2, 5):
		var s := 0.4 if i % 2 else _w - 0.4
		var q := rng.randf_range(0.4, t - 0.4)
		_pot_small(_p(s, q), _gy(s, q), rng)


func _low_fence(a: Vector2, b: Vector2, n: Vector2, wall: Color, cap: Color, rail: Color) -> void:
	var len := a.distance_to(b)
	if len < 0.3:
		return
	var m := maxi(1, ceili(len / 1.4))
	var d := (b - a) / len
	for i in m:
		var p := a.lerp(b, float(i) / m)
		var q := a.lerp(b, float(i + 1) / m)
		var gp := terrain.surface_at(p.x, p.y)
		var gq := terrain.surface_at(q.x, q.y)
		_bar("wall", _v(p, gp - 0.7), _v(q, gq - 0.7), 0.16, 1.45, wall)
		_bar("trim", _v(p, gp + 0.75), _v(q, gq + 0.75), 0.22, 0.06, cap)
		_bar("trim", _v(p, gp + 1.35), _v(q, gq + 1.35), 0.04, 0.05, rail)
		var k := roundi(p.distance_to(q) / 0.14)
		for j in k:
			var c := p.lerp(q, (j + 0.5) / k)
			var g := lerpf(gp, gq, (j + 0.5) / k)
			_panel("fine", c - d * 0.011, c + d * 0.011, g + 0.8, g + 1.36, n, rail)
		_solid(_v(p, gp - 0.5), _v(q, gq - 0.5), _v(q, gq + 1.4), _v(p, gp + 1.4))


func _pot_small(p: Vector2, y: float, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.3, 0.46)
	_post(p, y - 0.1, y + r, r, [Color("9c5a3c"), Color("d8d5cc"), Color("5f6a6e")][rng.randi() % 3], "trim")
	_shrubs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.9, 1.5), 1) * rng.randf_range(0.55, 1.0)), _v(p, y + r * 0.8)))


## Xe máy dựng chân chống: `turn` = 0 dọc theo mặt nhà.
func _bike(s: float, t: float, turn: float) -> void:
	var p := _p(s, t)
	var f := _u.rotated(turn)
	var y := terrain.surface_at(p.x, p.y)
	var ahead := terrain.surface_at(p.x + f.x * 0.6, p.y + f.y * 0.6)
	var back := terrain.surface_at(p.x - f.x * 0.6, p.y - f.y * 0.6)
	if absf(ahead - back) > 0.45:
		return
	for q: Array in _near_rings(): # không để xe chọc vào nhà bên
		for e: float in [-0.95, 0.0, 0.95]:
			if Geometry2D.is_point_in_polygon(p + f * e, q[0]):
				return
	var z := Vector3(f.x * 1.2, ahead - back, f.y * 1.2).normalized() # trục dọc xe theo độ dốc
	var x := Vector3.UP.cross(z).normalized()
	_bikes.append(Transform3D(Basis(x, z.cross(x), z), Vector3(p.x, y, p.y)))


## Xe tay ga gần (dưới 48 m): phần sơn theo màu từng xe, phần còn lại màu cố định. Xa hơn dùng mẫu đơn giản của StreetDetails.
func _mopeds(bike_mat: Material) -> void:
	var paint := _proto(func() -> void:
		_lathe(Vector3(0, 0.98, 0.52), Vector3(0, 0.42, 0.40), [[0.0, 0.03], [0.12, 0.10], [0.5, 0.115], [1.0, 0.06]], Color.WHITE, 2.0, 10) # yếm
		_lathe(Vector3(0, 0.56, -0.80), Vector3(0, 0.44, 0.02), [[0.0, 0.04], [0.2, 0.13], [0.7, 0.16], [1.0, 0.09]], Color.WHITE, 0.95, 10) # thân sau
		_lathe(Vector3(0, 1.0, 0.36), Vector3(0, 0.96, 0.62), [[0.0, 0.05], [0.5, 0.10], [1.0, 0.05]], Color.WHITE, 1.5, 10) # đầu xe
		_lathe(Vector3(0, 0.50, 0.42), Vector3(0, 0.44, 0.92), [[0.0, 0.03], [0.4, 0.09], [1.0, 0.03]], Color.WHITE, 0.8, 8)) # chắn bùn
	var parts := _proto(func() -> void:
		var black := Color("1b1c1e")
		var grey := Color("8d9195")
		for z: float in [0.64, -0.60]:
			_lathe(Vector3(-0.055, 0.265, z), Vector3(0.055, 0.265, z), [[0.0, 0.19], [0.1, 0.25], [0.5, 0.265], [0.9, 0.25], [1.0, 0.19]], black, 1.0, 16)
			_lathe(Vector3(-0.045, 0.265, z), Vector3(0.045, 0.265, z), [[0.0, 0.02], [0.02, 0.185], [0.98, 0.185], [1.0, 0.02]], grey, 1.0, 12)
		_lathe(Vector3(0, 0.74, -0.72), Vector3(0, 0.72, 0.10), [[0.0, 0.03], [0.1, 0.075], [0.45, 0.085], [0.6, 0.065], [0.9, 0.06], [1.0, 0.02]], black, 1.9, 10) # yên
		_limb(Vector3(0, 0.40, 0.02), Vector3(0, 0.38, 0.40), 0.11, 0.11, Color("2b2d30")) # sàn để chân
		_limb(Vector3(0.05, 0.28, 0.64), Vector3(0.05, 0.62, 0.52), 0.022, 0.026, grey)
		_limb(Vector3(-0.05, 0.28, 0.64), Vector3(-0.05, 0.62, 0.52), 0.022, 0.026, grey)
		_limb(Vector3(-0.33, 1.04, 0.36), Vector3(0.33, 1.04, 0.36), 0.018, 0.018, black)
		for s: float in [-1.0, 1.0]:
			_limb(Vector3(0.22 * s, 1.04, 0.37), Vector3(0.30 * s, 1.24, 0.38), 0.007, 0.007, black)
			_lathe(Vector3(0.24 * s, 1.27, 0.385), Vector3(0.36 * s, 1.27, 0.375), [[0.0, 0.02], [0.3, 0.05], [0.7, 0.05], [1.0, 0.02]], black, 0.35, 8)
		_lathe(Vector3(0, 0.97, 0.60), Vector3(0, 0.965, 0.665), [[0.0, 0.07], [0.7, 0.06], [1.0, 0.01]], Color("e8ecee"), 1.4, 10) # đèn
		_lathe(Vector3(0, 0.60, -0.79), Vector3(0, 0.60, -0.86), [[0.0, 0.05], [0.7, 0.04], [1.0, 0.01]], Color("b52a22"), 1.8, 8)
		_lathe(Vector3(0.14, 0.30, -0.78), Vector3(0.14, 0.27, -0.18), [[0.0, 0.05], [0.7, 0.055], [1.0, 0.02]], Color("3a3c3f"), 1.0, 8) # ống xả
		_limb(Vector3(-0.08, 0.32, -0.12), Vector3(-0.17, 0.02, -0.05), 0.012, 0.012, grey)) # chân chống
	var enamel := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.05, 0.3)
	var cols := ["b3261e", "f2f2ee", "20242a", "3c6ea8", "8f959a", "c9b9a0", "5c7f6a", "7a2f3a"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	# Chia ô 24 m để tầm nhìn gần/xa tính theo chỗ đỗ, không theo tâm cả tổ.
	var cells := {}
	for k in _bikes.size():
		var o: Vector3 = _bikes[k].origin
		var key := Vector2i(floori(o.x / 24.0), floori(o.z / 24.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(k)
	for key: Vector2i in cells:
		var ids: Array = cells[key]
		_scooters(ids.map(func(k: int) -> Transform3D: return _bikes[k]), bike_mat, rng)
		var far: MultiMeshInstance3D = get_child(get_child_count() - 1)
		far.name = "TownBikes_%d_%d" % [key.x, key.y]
		far.visibility_range_begin = 45.0
		for i in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = [paint, parts][i]
			mm.instance_count = ids.size()
			for j in ids.size():
				var k: int = ids[j]
				mm.set_instance_transform(j, _bikes[k])
				mm.set_instance_color(j, Color(str(cols[(k * 5 + k / 8) % cols.size()])) if i == 0 else Color.WHITE)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "TownMopeds%d_%d_%d" % [i, key.x, key.y]
			mmi.multimesh = mm
			mmi.material_override = enamel
			mmi.visibility_range_end = 45.0
			add_child(mmi)


# ---------- mép ngõ, cột điện, cây ----------

## Chỗ mép ngõ hụt hơn 0,75 m: gờ bê tông và lan can; chỗ taluy cao: tường chắn đá.
func _edge_walls() -> void:
	for w in town.walls:
		var pts: Array = w.pts
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], -float(pts[i][1]))
			var b := Vector2(pts[i + 1][0], -float(pts[i + 1][1]))
			var ya := float(pts[i][2])
			var yb := float(pts[i + 1][2])
			if w.kind == "rail":
				_bar("concrete", _v(a, ya - 1.2), _v(b, yb - 1.2), 0.22, 1.65, Color("a8a295"))
				_bar("trim", _v(a, ya + 0.95), _v(b, yb + 0.95), 0.06, 0.06, Color("6d7479"))
				_post(a, ya + 0.4, ya + 0.98, 0.06, Color("6d7479"), "trim")
				_solid(_v(a, ya - 0.5), _v(b, yb - 0.5), _v(b, yb + 1.1), _v(a, ya + 1.1))
			else:
				var high := 6.5 if w.kind == "stone" else 2.6 # stone: tường chắn cuối ngõ (tools/tdp3_fill.py)
				var ha := clampf(float(pts[i][3]) - ya, 0.8, high)
				var hb := clampf(float(pts[i + 1][3]) - yb, 0.8, high)
				var h := maxf(ha, hb)
				_bar("brick", _v(a, ya - 0.5), _v(b, yb - 0.5), 0.35, h + 0.6, Color("8f8a7e"))
				_solid(_v(a, ya - 0.5), _v(b, yb - 0.5), _v(b, yb + h), _v(a, ya + h))


## Khe co giãn ngang ngõ bê tông, cách nhau 4 m như bê tông đổ tại chỗ (trang trí). Chỉ là vệt sơn, không va chạm.
func _joints() -> void:
	var i := 0
	for id in town.lanes:
		var lane: Dictionary = town.lanes[id]
		var line := _line(lane.p)
		var half := float(lane.w) * 0.5 - 0.12
		var groups := {}
		for q: Array in _walk(line, 4.0, 5.0):
			var key := Vector2i(floori(q[0].x / 60.0), floori(q[0].y / 60.0))
			if not groups.has(key):
				groups[key] = []
			groups[key].append(q)
		for key: Vector2i in groups:
			i += 1
			_cell("TownJoints%d" % i, func() -> void:
				for q: Array in groups[key]:
					var d: Vector2 = q[1]
					var side := d.orthogonal()
					var last := Vector3.INF
					for k in 7:
						var p: Vector2 = q[0] + side * lerpf(-half, half, k / 6.0)
						var v := _v(p, terrain.surface_at(p.x, p.y) + 0.037)
						if k > 0:
							_quad("joint", last - _d3(d) * 0.012, v - _d3(d) * 0.012, v + _d3(d) * 0.012, last + _d3(d) * 0.012, Vector3.UP, Color("5e5a52"))
						last = v)


func _poles() -> void:
	var list: Array = town.poles
	var rings := []
	for h in town.houses:
		rings.append([_game_ring(h.ring), float(h.y) + F0 + (int(h.floors) - 1) * FH2 + 1.6])
	var groups := {}
	for i in list.size():
		var p := Vector2(list[i].p[0], -float(list[i].p[1]))
		var key := Vector2i(floori(p.x / 130.0), floori(p.y / 130.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	const H := 8.4
	var wire := Color("1d1f21")
	for key: Vector2i in groups:
		_cell("TownPoles_%d_%d" % [key.x, key.y], func() -> void:
			for i: int in groups[key]:
				var q: Dictionary = list[i]
				var p := Vector2(q.p[0], -float(q.p[1]))
				var to := Vector2(q.to[0], -float(q.to[1])).normalized()
				var along := to.orthogonal()
				var y := terrain.surface_at(p.x, p.y)
				for k in 8: # cột bê tông ly tâm thon dần
					var a := Vector2.from_angle(TAU * k / 8.0)
					var b := Vector2.from_angle(TAU * (k + 1) / 8.0)
					_quad("concrete", _v(p + a * 0.16, y - 0.6), _v(p + b * 0.16, y - 0.6), _v(p + b * 0.095, y + H), _v(p + a * 0.095, y + H), _d3((a + b).normalized()), Color("b3aea3"))
				for k in 4:
					var a := Vector2.from_angle(TAU * k / 4.0) * 0.15
					var b := Vector2.from_angle(TAU * (k + 1) / 4.0) * 0.15
					_wall_hit(_v(p + a, y - 0.3), _v(p + b, y - 0.3), 3.0)
				_block("trim", p, to, 1.3, 0.09, y + H - 0.55, y + H - 0.46, Color("7d8387"))
				_block("trim", p + along * 0.14, along, 0.18, 0.34, y + 3.3, y + 3.85, Color("c9ccc8")) # hộp công tơ
				_strut(_v(p, y + 6.4), _v(p + to * 1.25, y + 6.9), 0.06, Color("8a9094"))
				_block("trim", p + to * 1.45, to, 0.55, 0.2, y + 6.86, y + 6.96, Color("6f757a"))
				_block("bulb", p + to * 1.47, to, 0.4, 0.15, y + 6.83, y + 6.86, Color("ffe2ae"))
				_quad("bulb", _v(p + to * 1.27 - along * 0.075, y + 6.83), _v(p + to * 1.67 - along * 0.075, y + 6.83), _v(p + to * 1.67 + along * 0.075, y + 6.83), _v(p + to * 1.27 + along * 0.075, y + 6.83), Vector3.DOWN, Color("ffe2ae"))
				if i % 2 == 0:
					var l := OmniLight3D.new()
					l.position = _v(p + to * 1.47, y + 6.6)
					l.light_color = Color("ffe0b0")
					l.omni_range = 13.0
					l.omni_attenuation = 0.9
					l.light_energy = 1.4
					l.shadow_enabled = false
					l.distance_fade_enabled = true
					l.distance_fade_begin = 80.0
					l.distance_fade_length = 25.0
					l.visible = false
					add_child(l)
					lamps.append(l)
				if i + 1 < list.size() and list[i + 1].lane == q.lane: # dây điện võng sang cột kế
					var r := Vector2(list[i + 1].p[0], -float(list[i + 1].p[1]))
					var yr := terrain.surface_at(r.x, r.y)
					if p.distance_to(r) < 48.0 and not _crosses(rings, p, r, minf(y, yr) + H - 1.6):
						for e: Array in [[-0.5, -0.45], [0.0, -0.45], [0.5, -0.45], [0.12, -1.35], [0.16, -1.5]]:
							_cable(_v(p + to * float(e[0]), y + H + float(e[1])), _v(r + to * float(e[0]), yr + H + float(e[1])), 0.55 + 0.5 * float(e[0]), wire, 0.022 if float(e[1]) > -1.0 else 0.05)
				# dây vào nhà gần nhất
				var done := 0
				for hh in town.houses:
					if done >= 3 or not hh.has("lane"):
						continue
					var ring := _game_ring(hh.ring)
					var c := (ring[int(hh.front)] + ring[(int(hh.front) + 1) % 4]) * 0.5
					var at := Vector3(c.x, float(hh.y) + 3.25, c.y)
					if c.distance_to(p) < 13.0 and c.distance_to(p) > 2.0 and not _crosses(rings, p, c.lerp(p, 0.06), at.y - 0.2):
						_cable(_v(p, y + H - 1.4), at, 0.35, wire, 0.024)
						done += 1)


func _crosses(rings: Array, a: Vector2, b: Vector2, y: float) -> bool:
	for r: Array in rings:
		if float(r[1]) > y:
			var ring: PackedVector2Array = r[0]
			for i in ring.size():
				if Geometry2D.segment_intersects_segment(a, b, ring[i], ring[(i + 1) % ring.size()]) != null:
					return true
	return false


func _cable(a: Vector3, b: Vector3, sag: float, col: Color, w: float) -> void:
	const K := 6
	var last := a
	for k in range(1, K + 1):
		var t := float(k) / K
		var p := a.lerp(b, t) - Vector3.UP * 4.0 * t * (1.0 - t) * sag
		_strut(last, p, w, col)
		last = p


static func kept_out(p: Vector2) -> bool:
	for ring in keep_out:
		if Geometry2D.is_point_in_polygon(p, ring):
			return true
	return false


## Cây trong vườn: chỗ ảnh vệ tinh thấy tán lá; loài và chiều cao là trang trí.
func _plants(leaf_mat: Material) -> void:
	var bark := Pbr.bark(false, Color("75604c"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3030
	var chunks := {}
	for t: Array in town.trees:
		var r := float(t[2])
		var p := Vector2(t[0], -float(t[1]))
		var y := terrain.surface_at(p.x, p.y)
		var form := 1 if rng.randf() < 0.3 else 0
		var k := r / (2.6 if form == 1 else 3.6)
		var tall := k * rng.randf_range(0.85, 1.25) if r > 1.8 else k * rng.randf_range(0.8, 1.1)
		var key := [Vector2i(floori(p.x / 70.0), floori(p.y / 70.0)), form]
		if not chunks.has(key):
			chunks[key] = []
		var tree := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(k, tall, k)), Vector3(p.x, y - 0.15, p.y))
		var free := not kept_out(p) # vẫn bốc đủ số ngẫu nhiên để các cây khác giữ nguyên dáng
		if free:
			chunks[key].append(tree)
		for i in 1 if r < 1.8 else 2:
			var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.3, r * 0.7)
			var shrub := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.5)), Vector3(q.x, terrain.surface_at(q.x, q.y) - 0.05, q.y))
			if free and not kept_out(q):
				_shrubs.append(shrub)
	var ends := [0.0, 70.0, 260.0, 1700.0]
	var meshes := []
	for form in 2:
		for lod in 3:
			meshes.append(Vegetation._tree_mesh(lod, bark, leaf_mat, form))
	for key: Array in chunks:
		var list: Array = chunks[key]
		if list.is_empty():
			continue
		Solids.trunks(list, 0.26)
		for lod in 4: # 3 = bóng đổ của cây gần, dùng mẫu nhẹ nhất
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[int(key[1]) * 3 + mini(lod, 2)]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "TownTrees_%d_%d_%d_%d" % [key[0].x, key[0].y, key[1], lod]
			mmi.multimesh = mm
			mmi.visibility_range_begin = ends[lod] if lod < 3 else 0.0
			mmi.visibility_range_end = ends[lod + 1] if lod < 3 else 220.0
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lod < 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if lod == 3:
				mmi.add_to_group("tree_shadow")
			add_child(mmi)
	_instances("Shrubs", _shrub_mesh(), _shrubs, leaf_mat, Color.WHITE, 110.0)


## Tuyến đi thử của tests/check_catco.gd: dọc tim mọi ngõ, cả hai chiều dốc.
func _walks() -> void:
	for id in town.lanes:
		var line := PackedVector3Array()
		for p: Array in town.lanes[id].p:
			line.append(Vector3(p[0], terrain.surface_at(p[0], -float(p[1])), -float(p[1])))
		walk_paths.append(["ngõ " + str(id), line])
