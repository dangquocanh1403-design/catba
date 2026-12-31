class_name Stadium
extends Landmarks
## Khu thể thao Cát Bà: Trung tâm Văn hóa - Thông tin và Thể thao (nhà thi đấu, vào được bên trong), sân bóng mini, sân cầu lông,
## sân có mái, Sân vận động Cát Bà (bãi cỏ), sân tennis, ba sân pickleball.
## Mặt bằng: tools/stadium.py -> data/stadium.json (Esri, ảnh flycam 2025). Mặt đứng và bên trong theo ảnh người dân chụp 2019-2025;
## cao 19,8 m, khán đài 800 ghế theo báo An ninh Hải Phòng 14/05/2019. Bề dày, cao độ, sân khấu, khung thành bãi cỏ: ESTIMATED.
## Người, xe, cờ, dù: TRANG TRÍ. Không dùng nhãn hàng, bảng tài trợ có trong ảnh.

const TOP := 19.8 # m: đỉnh mái so với sân
const EAVE := 14.6 # m: mép mái (ESTIMATED theo ảnh)
const HALF := 24.15 # nửa bề ngang mái
const BODY := 20.5 # nửa bề ngang thân nhà
const F := -0.6 # t của mặt tường trước
const B := -52.0 # t của tường sau
const UP1 := 1.65 # sàn nhà cao hơn sân: 11 bậc x 15 cm
const WALL := 13.3
const WHITE := Color("f3f4f2")
const PALE := Color("e4eaed") # mảng tường ngoài, xám rất nhạt so với mảng trắng giữa
const BLUE := Color("1f4d80") # khung thép xanh dưới mái
const MULLION := Color("4b6f7d")
const GLASS := Color("1d3a42")
const WOOD_IN := Color("c79a63")
const YELLOW := Color("e6d08c")

var spec := {}
var small_palm: ArrayMesh # cây cọ nhỏ trong bồn trước thềm (lưới của palms.gd)
var _y := 0.0
var _r := 0.0


static func load_spec() -> Dictionary:
	if not FileAccess.file_exists("res://data/stadium.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/stadium.json"))


func raise_stadium(base: Landmarks, leaf_mat: Material, car_mat: Material) -> void:
	spec = load_spec()
	if spec.is_empty():
		return
	data = {"big_trees": spec.big_trees}
	_mats = base._mats.duplicate()
	_cloth = base._cloth
	_mats["turf"] = Pbr.surface(2.0, 1.6, 0.9, 0.95)
	_mats["grass"] = Pbr.surface(2.0, 2.2, 1.0, 0.95)
	_mats["stone"] = Pbr.surface(11.0, 1.7, 0.9, 0.85)
	_mats["court"] = Pbr.surface(Pbr.L_PLASTER, 4.0, 0.12, 0.55)
	var mesh: StandardMaterial3D = base._mats.net.duplicate()
	mesh.albedo_color = Color(0.02, 0.24, 0.15, 0.86)
	_mats["green"] = mesh
	_y = float(spec.level)
	_r = (HALF * HALF + (TOP - EAVE) * (TOP - EAVE)) / (2.0 * (TOP - EAVE))
	_group("SvdHall", _hall_outside, {"trim": 520.0, "thin": 420.0, "steel": 700.0, "glass": 1400.0})
	_group("SvdInside", _hall_inside, {"": 150.0})
	_group("SvdYard", _yard_all, {"trim": 420.0, "thin": 260.0, "steel": 420.0, "net": 240.0, "bulb": 320.0})
	_group("SvdCourts", _courts_all, {"trim": 420.0, "thin": 260.0, "steel": 420.0, "net": 240.0, "bulb": 320.0})
	_group("SvdField", _field_all, {"trim": 500.0, "thin": 260.0, "steel": 420.0, "net": 240.0})
	_things(leaf_mat, car_mat)
	_big_trees(leaf_mat)


## `ranges`: tầm nhìn theo vật liệu; khóa "" = cho mọi vật liệu còn lại (mặc định 2200 m).
func _group(prefix: String, make: Callable, ranges: Dictionary) -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	make.call()
	_finish(_mats, prefix, float(ranges.get("", 2200.0)), ["trim", "thin", "glass", "pane", "bulb", "pool", "net", "green", "granite", "paver", "soil", "turf", "grass", "court"])
	for c in get_children():
		if c is MeshInstance3D and str(c.name).begins_with(prefix + "_"):
			var k := str(c.name).trim_prefix(prefix + "_")
			if ranges.has(k):
				c.visibility_range_end = ranges[k]


func _roof_y(s: float) -> float:
	return TOP - _r + sqrt(_r * _r - s * s)


## Tấm phẳng dựng đứng song song mặt trước: đa giác (s, cao) kéo dày từ t0 tới t1, mặt trước ở t1.
func _slab(mat: String, pts: PackedVector2Array, t0: float, t1: float, y: float, col: Color, back := false, edges := true) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	var out := _d3(_n) * signf(t1 - t0)
	for i in range(0, idx.size(), 3):
		var a := pts[idx[i]]
		var b := pts[idx[i + 1]]
		var c := pts[idx[i + 2]]
		_tri(mat, _q(a.x, t1, y + a.y), _q(b.x, t1, y + b.y), _q(c.x, t1, y + c.y), out, col)
		if back:
			_tri(mat, _q(a.x, t0, y + a.y), _q(b.x, t0, y + b.y), _q(c.x, t0, y + c.y), -out, col)
	if not edges:
		return
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(pts) else 1.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var e := (b - a).normalized()
		var n2 := Vector2(e.y, -e.x) * turn
		_quad(mat, _q(a.x, t0, y + a.y), _q(b.x, t0, y + b.y), _q(b.x, t1, y + b.y), _q(a.x, t1, y + a.y), (_d3(_u) * n2.x + Vector3.UP * n2.y).normalized(), col)


## Kính có đố: nan đứng cách `w`, nan ngang cách `h`, chỉ vẽ trong khoảng [lo(s), hi(s)].
func _curtain(s0: float, s1: float, t: float, y: float, lo: Callable, hi: Callable, w: float, h: float, axis_t := false) -> void:
	var at := func(a: float, off: float, yy: float) -> Vector3:
		return _q(t + off, a, y + yy) if axis_t else _q(a, t + off, y + yy)
	var out := (_d3(_u) if axis_t else _d3(_n)) * (1.0 if (t > -1.0) else -1.0)
	if not axis_t:
		out = _d3(_n) * (1.0 if t > -20.0 else -1.0)
	var o: float = 0.05 * (1.0 if ((t > -1.0) if axis_t else (t > -20.0)) else -1.0)
	var n := maxi(1, roundi((s1 - s0) / w))
	for k in n:
		var a := lerpf(s0, s1, float(k) / n)
		var b := lerpf(s0, s1, float(k + 1) / n)
		var la: float = lo.call(a)
		var lb: float = lo.call(b)
		var ha: float = maxf(hi.call(a), la)
		var hb: float = maxf(hi.call(b), lb)
		if ha - la < 0.02 and hb - lb < 0.02:
			continue
		_quad("glass", at.call(a, 0.0, la), at.call(b, 0.0, lb), at.call(b, 0.0, hb), at.call(a, 0.0, ha), out, GLASS.lightened(0.05 * float((k * 7) % 3)))
		if ha - la > 0.1:
			_quad("trim", at.call(a - 0.035, o, la), at.call(a + 0.035, o, la), at.call(a + 0.035, o, ha), at.call(a - 0.035, o, ha), out, MULLION)
		var yy := ceilf(minf(la, lb) / h) * h
		while yy < maxf(ha, hb):
			if yy > maxf(la, lb) and yy < minf(ha, hb):
				_quad("trim", at.call(a, o, yy - 0.03), at.call(b, o, yy - 0.03), at.call(b, o, yy + 0.03), at.call(a, o, yy + 0.03), out, MULLION)
			yy += h


# ---------- nhà thi đấu, bên ngoài ----------

func _hall_outside() -> void:
	_frame(spec.c)
	var N3 := _face()
	var y := _y
	# Mái tôn trắng cong theo chiều ngang, mặt dưới sáng (tấm lấy sáng), diềm quanh.
	const K := 28
	const T0 := -54.5
	const T1 := 3.0
	for k in K:
		var a := lerpf(-HALF, HALF, float(k) / K)
		var b := lerpf(-HALF, HALF, float(k + 1) / K)
		var ya := y + _roof_y(a)
		var yb := y + _roof_y(b)
		var m := (a + b) * 0.5
		var n := (_d3(_u) * m / _r + Vector3.UP * sqrt(1.0 - m * m / _r / _r)).normalized()
		for j in 5:
			var ta := lerpf(T0, T1, j / 5.0)
			var tb := lerpf(T0, T1, (j + 1) / 5.0)
			_quad("plain", _q(a, ta, ya), _q(b, ta, yb), _q(b, tb, yb), _q(a, tb, ya), n, Color("eceeee").darkened(0.02 * (j % 2)))
		_quad("wall", _q(a, T0, ya - 0.14), _q(b, T0, yb - 0.14), _q(b, T1, yb - 0.14), _q(a, T1, ya - 0.14), -n, Color("b9c4c8"))
		_quad("plain", _q(a, T1, ya - 0.3), _q(b, T1, yb - 0.3), _q(b, T1, yb), _q(a, T1, ya), N3, Color("dfe5e8"))
		_quad("plain", _q(a, T0, ya - 0.3), _q(b, T0, yb - 0.3), _q(b, T0, yb), _q(a, T0, ya), -N3, Color("dfe5e8"))
	for s: float in [-HALF, HALF]:
		_quad("plain", _q(s, T0, y + EAVE - 0.34), _q(s, T1, y + EAVE - 0.34), _q(s, T1, y + EAVE), _q(s, T0, y + EAVE), _d3(_u) * signf(s), Color("dfe5e8"))
	# Giàn không gian xanh lộ ra ở mái trước, mái sau và hai bên.
	_space_frame([2.75, 0.45], 1.6, 30, 0.10)
	_space_frame([-54.3, -52.5], -53.4, 16, 0.09)
	for sg: float in [-1.0, 1.0]:
		var hi := y + _roof_y(23.5) - 0.3
		var lo := hi - 1.35
		for k in 14:
			var ta := lerpf(-52.0, 1.6, k / 14.0)
			var tb := lerpf(-52.0, 1.6, (k + 1) / 14.0)
			_strut(_q(23.4 * sg, ta, hi), _q(23.4 * sg, tb, hi), 0.09, BLUE)
			_strut(_q(21.9 * sg, ta, lo), _q(21.9 * sg, tb, lo), 0.09, BLUE)
			_strut(_q(23.4 * sg, ta, hi), _q(21.9 * sg, (ta + tb) * 0.5, lo), 0.07, BLUE)
			_strut(_q(21.9 * sg, (ta + tb) * 0.5, lo), _q(23.4 * sg, tb, hi), 0.07, BLUE)
			_strut(_q(21.9 * sg, ta, lo), _q(BODY * sg, ta, lo + 0.5), 0.07, BLUE)
	# Chân đế ốp đá xám, thềm trước.
	_box("stone", -BODY - 0.35, BODY + 0.35, B - 0.35, F + 0.05, y - 3.5, y + UP1, Color("8d9291"), true)
	_facade(y, N3)
	_porch(y, N3)
	_sides(y)
	_rear(y)


## Hai hàng thanh trên (theo t) và một hàng thanh dưới, nối bằng các thanh xiên.
func _space_frame(rows: Array, low_t: float, n: int, w: float) -> void:
	const DROP := 1.7
	for k in n:
		var a := lerpf(-HALF + 0.25, HALF - 0.25, float(k) / n)
		var b := lerpf(-HALF + 0.25, HALF - 0.25, float(k + 1) / n)
		var m := (a + b) * 0.5
		var da := DROP * smoothstep(0.0, 0.16, float(k) / n) * smoothstep(0.0, 0.16, 1.0 - float(k) / n) + 0.35
		var db := DROP * smoothstep(0.0, 0.16, float(k + 1) / n) * smoothstep(0.0, 0.16, 1.0 - float(k + 1) / n) + 0.35
		var la := _q(a, low_t, _y + _roof_y(a) - da)
		var lb := _q(b, low_t, _y + _roof_y(b) - db)
		_strut(la, lb, w, BLUE)
		for t: float in rows:
			var ua := _q(a, t, _y + _roof_y(a) - 0.25)
			var ub := _q(b, t, _y + _roof_y(b) - 0.25)
			_strut(ua, ub, w, BLUE)
			_strut(la, _q(m, t, _y + _roof_y(m) - 0.25), w * 0.7, BLUE)
			_strut(_q(m, t, _y + _roof_y(m) - 0.25), lb, w * 0.7, BLUE)
		_strut(_q(a, rows[0], _y + _roof_y(a) - 0.25), _q(a, rows[1], _y + _roof_y(a) - 0.25), w * 0.7, BLUE)


static func _arc(c: Vector2, rx: float, ry: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var r := PackedVector2Array()
	for k in n + 1:
		var a := lerpf(a0, a1, float(k) / n)
		r.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return r


func _facade(y: float, N3: Vector3) -> void:
	var glass_t := F - 0.5
	# Kính: hai tam giác hai bên và dải kính cao dưới mái vòm.
	for sg: float in [-1.0, 1.0]:
		var edge := func(s: float) -> float: # mép dưới-trong của ô kính chạy xiên theo mảng tường
			return maxf(UP1, WALL - 2.0 - (absf(s) - 8.9) * 0.0 - 99.0)
		var cap := func(s: float) -> float:
			var q := absf(s)
			return minf(WALL - 2.0, UP1 + (q - 9.0) * 9.65 / 7.0) if q > 9.0 else UP1
		if sg < 0.0:
			_curtain(-BODY, -9.0, glass_t, y, edge, cap, 0.96, 1.2)
		else:
			_curtain(9.0, BODY, glass_t, y, edge, cap, 0.96, 1.2)
	_curtain(-BODY, BODY, F - 0.35, y, func(_s: float) -> float: return WALL, func(s: float) -> float: return _roof_y(s) - 0.2, 1.465, 1.25)
	for k in 8: # trụ kính xanh sáng chia bảy khoang
		var s := -BODY + 5.857 * k
		_box("trim", s - 0.32, s + 0.32, F - 0.35, F - 0.24, y + WALL, y + _roof_y(s) - 0.4, Color("6fa8bb"))
	# Mảng tường xanh xám: dải trên và hai chân xiên, chừa lối vào.
	var pale := PackedVector2Array([Vector2(-BODY, WALL), Vector2(BODY, WALL), Vector2(BODY, WALL - 2.0), Vector2(16.0, WALL - 2.0), Vector2(9.0, UP1), Vector2(3.3, UP1), Vector2(3.3, 4.9), Vector2(-3.3, 4.9), Vector2(-3.3, UP1), Vector2(-9.0, UP1), Vector2(-16.0, WALL - 2.0), Vector2(-BODY, WALL - 2.0)])
	_slab("wall", pale, F - 0.5, F, y, PALE)
	# Mảng trắng hình quạt nhô ra: cạnh trên cong vượt lên dải kính, cạnh dưới bằng mái sảnh.
	var fan := PackedVector2Array([Vector2(7.4, 5.9), Vector2(-7.4, 5.9), Vector2(-13.0, WALL + 0.02)])
	for k in range(1, 20):
		var s := lerpf(-13.0, 13.0, k / 20.0)
		fan.append(Vector2(s, WALL + 0.02 + 1.85 * (1.0 - pow(s / 13.0, 2.0))))
	fan.append(Vector2(13.0, WALL + 0.02))
	_slab("wall", fan, F - 0.3, F + 0.35, y, WHITE, true)
	# Hai mảng trắng một phần tư e-líp ở góc, đứng tách trước lớp kính.
	for sg: float in [-1.0, 1.0]:
		var q := PackedVector2Array([Vector2(BODY * sg, UP1)])
		q.append_array(_arc(Vector2(BODY * sg, UP1), -7.1 * sg, 7.0, 0.0, PI * 0.5, 14))
		_slab("wall", q, F - 0.18, F + 0.12, y, WHITE, true)
	_rings(y)
	_label("TRUNG TÂM VĂN HÓA - THÔNG TIN VÀ THỂ THAO", _q(0, F + 0.41, y + 9.45), N3, 1.0, 14.6, Color("1d4f9c"), 700.0, 14)
	_label("ĐẶC KHU CÁT HẢI", _q(0, F + 0.41, y + 8.2), N3, 1.0, 5.8, Color("1d4f9c"), 700.0, 14)


## Năm vòng tròn như trên tường thật.
func _rings(y: float) -> void:
	var out := _d3(_n)
	var list := [[-2.2, 12.85, "1f63b0"], [0.0, 12.85, "1c1d20"], [2.2, 12.85, "d02f3a"], [-1.1, 11.95, "d6a21e"], [1.1, 11.95, "1f8f4d"]]
	for i in list.size():
		var e: Array = list[i]
		var t := F + 0.42 + 0.012 * i
		for k in 36:
			var a := TAU * k / 36.0
			var b := TAU * (k + 1) / 36.0
			var p := func(r: float, g: float) -> Vector3: return _q(float(e[0]) + cos(g) * r, t, y + float(e[1]) + sin(g) * r)
			_quad("plain", p.call(0.79, a), p.call(0.79, b), p.call(0.98, b), p.call(0.98, a), out, Color(str(e[2])))


## Sảnh vào: 11 bậc đá đen, má bậc trắng, mái sảnh hai cột, đường dốc hai bên có lan can.
func _porch(y: float, N3: Vector3) -> void:
	var f := y + UP1
	const T := 3.4
	_box("granite", -7.4, 7.4, F, T, y - 0.5, f, Color("4b4c4f"), true)
	for k in 11:
		var h := y + 0.15 * (10 - k)
		_box("granite", -5.9, 5.9, T + 0.32 * k, T + 0.32 * (k + 1), y - 0.4, h, Color("35363a"), false)
		if k < 10:
			_solid(_q(-5.9, T + 0.32 * k, h), _q(5.9, T + 0.32 * k, h), _q(5.9, T + 0.32 * (k + 1), h), _q(-5.9, T + 0.32 * (k + 1), h))
		_box("trim", -5.9, 5.9, T + 0.32 * (k + 1) - 0.03, T + 0.32 * (k + 1), h - 0.02, h + 0.004, Color("77797c"))
	for sg: float in [-1.0, 1.0]:
		var a := 5.9 * sg
		var b := 6.3 * sg
		var tp := PackedVector2Array([Vector2(T, 0), Vector2(T + 3.6, 0), Vector2(T + 3.6, 0.35), Vector2(T, UP1 + 0.4)])
		for q: float in [a, b]:
			_quad("wall", _q(q, tp[0].x, y - 0.3), _q(q, tp[1].x, y - 0.3), _q(q, tp[2].x, y + tp[2].y), _q(q, tp[3].x, y + tp[3].y), _d3(_u) * (sg if q == b else -sg), WHITE)
			_solid(_q(q, tp[0].x, y - 0.3), _q(q, tp[1].x, y - 0.3), _q(q, tp[2].x, y + tp[2].y), _q(q, tp[3].x, y + tp[3].y))
		_quad("wall", _q(a, tp[2].x, y + tp[2].y), _q(b, tp[2].x, y + tp[2].y), _q(b, tp[3].x, y + tp[3].y), _q(a, tp[3].x, y + tp[3].y), Vector3.UP, WHITE)
		_quad("wall", _q(a, tp[1].x, y - 0.3), _q(b, tp[1].x, y - 0.3), _q(b, tp[1].x, y + 0.35), _q(a, tp[1].x, y + 0.35), N3, WHITE)
		_strut(_q((a + b) * 0.5, T + 0.1, f + 1.15), _q((a + b) * 0.5, T + 3.4, y + 1.2), 0.05, Color("cfd3d5"))
		for k in 4:
			var tt := T + 0.1 + 1.1 * k
			var top := lerpf(f + 1.15, y + 1.2, k / 3.0)
			_strut(_q((a + b) * 0.5, tt, top - 0.8), _q((a + b) * 0.5, tt, top), 0.04, Color("cfd3d5"))
		# cột sảnh, cánh cửa mở
		_box("wall", 6.0 * sg - 0.45, 6.0 * sg + 0.45, 2.2, 2.9, f, y + 5.2, WHITE, true)
		_box("wall", 6.0 * sg - 0.55, 6.0 * sg + 0.55, 2.1, 3.0, f, f + 0.35, PALE)
		_box("granite", 3.3 * sg - 0.12, 3.3 * sg + 0.12, F - 0.5, F + 0.1, f, y + 4.95, Color("2f3033"), true)
		_box("glass", 2.4 * sg - 0.8, 2.4 * sg + 0.8, F - 0.62, F - 0.56, f + 0.05, f + 2.9, Color("26343a"))
		_hit_box(2.4 * sg - 0.8, 2.4 * sg + 0.8, F - 0.64, F - 0.54, f, f + 2.9)
		# đường dốc dọc chân tường: từ góc nhà lên thềm sảnh
		var far := 21.4 * sg
		var near := 7.4 * sg
		var t0 := F + 0.05
		var t1 := F + 2.0
		_quad("concrete", _q(far, t0, y + 0.06), _q(near, t0, f), _q(near, t1, f), _q(far, t1, y + 0.06), Vector3.UP, Color("a9a9a4"))
		_solid(_q(far, t0, y + 0.06), _q(near, t0, f), _q(near, t1, f), _q(far, t1, y + 0.06))
		_quad("stone", _q(far, t1, y - 0.3), _q(near, t1, y - 0.3), _q(near, t1, f + 0.12), _q(far, t1, y + 0.18), N3, Color("8d9291"))
		_solid(_q(far, t1, y - 0.3), _q(near, t1, y - 0.3), _q(near, t1, f + 1.0), _q(far, t1, y + 1.05))
		for k in 10:
			var g := k / 9.0
			var s := lerpf(far, near, g)
			var h := lerpf(y + 0.1, f + 0.05, g)
			_strut(_q(s, t1 - 0.08, h), _q(s, t1 - 0.08, h + 0.95), 0.045, Color("cfd3d5"))
		for h: float in [0.5, 0.95]:
			_strut(_q(far, t1 - 0.08, y + 0.1 + h), _q(near, t1 - 0.08, f + 0.05 + h), 0.05, Color("cfd3d5"))
	# Mái sảnh, dải đèn, cờ.
	_box("wall", -7.5, 7.5, F, 3.6, y + 5.15, y + 5.72, WHITE, false, true)
	_box("wall", -7.6, 7.6, F, 3.7, y + 5.72, y + 5.86, PALE)
	_box("bulb", -5.0, 5.0, 1.2, 1.5, y + 5.08, y + 5.14, Color("e8f2ff"), false, true)
	_flag(_p(-7.0, 3.2), y + 5.8, 1.9, (-_u + _n * 0.3).normalized(), 1.5, Color("cf2027"), true) # ảnh lễ chào cờ 2025
	for sg: float in [-1.0, 1.0]: # cờ đỏ trên cột dọc thềm
		for k in 3:
			_flag(_p((9.4 + 4.6 * k) * sg, F + 2.35), y, 3.6, (_u + _n * 0.2).normalized(), 1.1, Color("cf2027"), k == 1)


func _sides(y: float) -> void:
	var f := y + UP1
	for sg: float in [-1.0, 1.0]:
		var s := BODY * sg
		var out := _d3(_u) * sg
		# Tường bên trắng; hai góc trước sau là kính tam giác (ảnh sân bóng).
		var pts := PackedVector2Array([Vector2(F - 1.4, WALL), Vector2(F, WALL), Vector2(F, WALL - 2.0), Vector2(F - 1.6, WALL - 2.0), Vector2(F - 7.4, UP1), Vector2(B + 7.4, UP1), Vector2(B + 1.6, WALL - 2.0), Vector2(B, WALL - 2.0), Vector2(B, WALL)])
		var idx := Geometry2D.triangulate_polygon(pts)
		for i in range(0, idx.size(), 3):
			_tri("wall", _q(s, pts[idx[i]].x, y + pts[idx[i]].y), _q(s, pts[idx[i + 1]].x, y + pts[idx[i + 1]].y), _q(s, pts[idx[i + 2]].x, y + pts[idx[i + 2]].y), out, Color("e9eef0"))
		for e: Array in [[F - 7.4, F, 1.0], [B, B + 7.4, -1.0]]:
			var cap := func(t: float) -> float:
				var q: float = (F - t) if e[2] > 0.0 else (t - B)
				return clampf(UP1 + (7.4 - q) * 9.65 / 5.8, UP1, WALL - 2.0)
			_curtain(e[0], e[1], s - 0.25 * sg, y, func(_t: float) -> float: return UP1, cap, 1.05, 1.2, true)
		# Dải kính thấp sát mái.
		var ceil_y := _roof_y(BODY) - 0.3
		_quad("glass", _q(s, B, y + WALL), _q(s, F, y + WALL), _q(s, F, y + ceil_y), _q(s, B, y + ceil_y), out, GLASS)
		for k in 26:
			var t := lerpf(B, F, k / 25.0)
			_box("trim", s - 0.05, s + 0.05, t - 0.05, t + 0.05, y + WALL, y + ceil_y, MULLION)
		# Khung cửa sổ lớn năm khoang trên khán đài.
		_box("wall", s - 0.05, s + 0.28 * sg if sg > 0 else s + 0.05, -36.9, -16.1, y + 6.9, y + 11.6, WHITE) if sg > 0 else _box("wall", s - 0.28, s + 0.05, -36.9, -16.1, y + 6.9, y + 11.6, WHITE)
		for k in 5:
			var c := -34.6 + 4.05 * k
			_window(_p(s + 0.29 * sg, c), _n, _u * sg, y + 7.3, 3.5, 3.9, 5, MULLION)
		for t: float in [-10.5, -42.0]: # ống thoát nước xanh, cửa phụ
			_box("trim", s, s + 0.16 * sg, t - 0.08, t + 0.08, y + 0.2, y + WALL, Color("2f6fb5")) if sg > 0 else _box("trim", s - 0.16, s, t - 0.08, t + 0.08, y + 0.2, y + WALL, Color("2f6fb5"))
		_window(_p(s + 0.02 * sg, -13.4), _n, _u * sg, f + 0.9, 2.4, 1.7, 4, MULLION)
		_window(_p(s + 0.02 * sg, -39.6), _n, _u * sg, f + 0.9, 2.4, 1.7, 4, MULLION)
		_solid(_q(s, B, y - 0.2), _q(s, F, y - 0.2), _q(s, F, y + WALL), _q(s, B, y + WALL))
	for e: Array in [[-BODY, -3.3], [3.3, BODY]]:
		_solid(_q(e[0], F, y), _q(e[1], F, y), _q(e[1], F, y + WALL), _q(e[0], F, y + WALL))


## Mặt sau: không có ảnh, làm tường phẳng cùng ngôn ngữ (ESTIMATED).
func _rear(y: float) -> void:
	var out := -_d3(_n)
	_quad("wall", _q(-BODY, B, y + UP1), _q(BODY, B, y + UP1), _q(BODY, B, y + WALL), _q(-BODY, B, y + WALL), out, Color("e9eef0"))
	_solid(_q(-BODY, B, y), _q(BODY, B, y), _q(BODY, B, y + WALL), _q(-BODY, B, y + WALL))
	_curtain(-BODY, BODY, B + 0.1, y, func(_s: float) -> float: return WALL, func(s: float) -> float: return _roof_y(s) - 0.2, 1.465, 1.25)
	for k in 6:
		_window(_p(-16.0 + 6.4 * k, B - 0.02), _u, -_n, y + 3.0, 2.6, 1.8, 4, MULLION)
		_window(_p(-16.0 + 6.4 * k, B - 0.02), _u, -_n, y + 7.6, 2.6, 1.8, 4, MULLION)
	_box("trim", -BODY, BODY, B - 0.08, B, y + 6.4, y + 6.6, PALE)


# ---------- bên trong ----------

const HALL0 := -44.0 # mép sân khấu
const HALL1 := -9.0 # tường sảnh
const STAND := 12.2 # mép trước khán đài (từ trục)
const ROWS_N := 9
const STEP_D := 0.85
const STEP_H := 0.38
const LOW := 1.7 # khán đài bắt đầu cao hơn sàn bấy nhiêu
const AISLES := [-34.6, -18.4] # hai lối lên mỗi bên
const MID := -26.5


func _hall_inside() -> void:
	_frame(spec.c)
	var N3 := _face()
	var f := _y + UP1
	var top := _y + WALL
	var teal := Color("2f9c94")
	# Sàn sảnh gạch sáng, sàn thi đấu xanh ngọc, sân bóng chuyền cam 18 x 9 m dọc theo nhà.
	_flat("granite", _rect(-20.3, 20.3, HALL1, F - 0.1), f + 0.012, Color("b9b2a4"), false)
	_flat("court", _rect(-20.3, 20.3, HALL0, HALL1), f + 0.012, teal, false)
	_flat("court", _rect(-4.5, 4.5, MID - 9.0, MID + 9.0), f + 0.02, Color("ee8763"), false)
	var u := _u
	var n := _n
	var o := _o
	_o = _p(0.0, MID)
	_u = n
	_n = u
	_court(-9.0, 9.0, -4.5, 4.5, f + 0.028, Color("f6f6f2"), [-3.0, 0.0, 3.0])
	_volley_net(0.0, -4.5, 4.5, f + 0.01)
	_u = u
	_n = n
	_o = o
	# Tường trong ốp gỗ, chân tường xanh, cột.
	for sg: float in [-1.0, 1.0]:
		var s := 19.95 * sg
		var inn := -_d3(_u) * sg
		_quad("plain", _q(s, B + 0.4, f), _q(s, F - 0.6, f), _q(s, F - 0.6, top), _q(s, B + 0.4, top), inn, WOOD_IN)
		for k in 17: # mạch ván
			var t := lerpf(HALL0, HALL1, k / 16.0)
			_box("trim", s - 0.02 * sg - 0.01, s - 0.02 * sg + 0.01, t - 0.012, t + 0.012, f, top, WOOD_IN.darkened(0.25))
		for k in 5: # rèm cửa sổ và máy lạnh cây
			var c := -34.6 + 4.05 * k
			_box("plain", s - 0.09 if sg > 0 else s, s if sg > 0 else s + 0.09, c - 1.8, c + 1.8, _y + 7.3, _y + 11.2, Color("b4bbbf"))
			for j in range(1, 3):
				_box("trim", s - 0.11 if sg > 0 else s, s if sg > 0 else s + 0.11, c - 1.8 + 1.2 * j - 0.01, c - 1.8 + 1.2 * j + 0.01, _y + 7.3, _y + 11.2, Color("8d9498"))
		var slog := ["CÁT BÀ", "ĐOÀN KẾT", "TRUNG THỰC", "CAO THƯỢNG"]
		for k in 4: # phướn xanh giữa các cửa sổ
			var c := -32.6 + 4.05 * k
			_box("plain", s - 0.16 if sg > 0 else s + 0.1, s - 0.1 if sg > 0 else s + 0.16, c - 0.5, c + 0.5, _y + 6.9, _y + 12.6, Color("1d57a5"))
			var words: PackedStringArray = str(slog[k]).split(" ")
			for j in words.size():
				_label(words[j], _q(s - 0.18 * sg, c, _y + 11.2 - 0.62 * j), inn, 0.34, 0.86, Color("ffd84a"), 60.0, 3)
		_label("A" if sg > 0 else "B", _q(s - 0.05 * sg, MID, _y + 12.6), inn, 0.75, 1.2, Color("c2262d"), 80.0, 8)
		_stand(sg, f)
	_clerestory(top)
	_lobby(f, top, N3)
	_stage(f, top, N3)
	_ceiling(f)


## Khán đài một bên: chín hàng ghế xanh trên bậc bê tông sơn lục, hai lối lên, lan can inox.
func _stand(sg: float, f: float) -> void:
	var green := Color("2d6a4d")
	var rail := Color("c4c9cb")
	var t0 := HALL0 + 0.6
	var t1 := HALL1 - 0.4
	var inn := -_d3(_u) * sg
	var box := func(mat: String, a: float, b: float, ta: float, tb: float, y0: float, y1: float, col: Color, solid := false) -> void:
		_box(mat, minf(a * sg, b * sg), maxf(a * sg, b * sg), ta, tb, y0, y1, col, solid)
	for r in ROWS_N:
		box.call("concrete", STAND + STEP_D * r, 19.94, t0, t1, f + LOW + STEP_H * r - (LOW if r == 0 else 0.45), f + LOW + STEP_H * r, green.lightened(0.03 * (r % 2)), true)
	# Tường chắn trước khán đài: chân kem, dải xanh mang khẩu hiệu.
	box.call("wall", STAND - 0.08, STAND, t0, t1, f, f + 0.95, Color("e6dcc2"))
	box.call("plain", STAND - 0.1, STAND, t0, t1, f + 0.95, f + LOW + 0.02, Color("1d57a5"))
	# Khối cửa hầm màu kem ở giữa khán đài (ảnh giải bóng chuyền), băng khẩu hiệu hai bên.
	box.call("wall", STAND - 0.35, STAND + 0.7, MID - 2.0, MID + 2.0, f, f + LOW + 1.0, Color("eee4c8"), true)
	box.call("glass", STAND - 0.4, STAND - 0.34, MID - 0.95, MID + 0.95, f, f + 2.2, Color("24405a"))
	for k in 2:
		_label(["RÈN LUYỆN THÂN THỂ", "BẢO VỆ TỔ QUỐC"][k if sg > 0 else 1 - k], _q((STAND - 0.13) * sg, MID + (5.1 if k == (0 if sg > 0 else 1) else -5.1) * 1.0, f + 1.33), inn, 0.46, 5.4, Color("ffe36b"), 70.0, 4)
	# Lan can trước, chừa hai lối lên.
	var parts := [[t0, AISLES[0] - 0.75], [AISLES[0] + 0.75, AISLES[1] - 0.75], [AISLES[1] + 0.75, t1]]
	for e: Array in parts:
		for h: float in [0.4, 0.7, 1.0]:
			_strut(_q((STAND + 0.06) * sg, e[0], f + LOW + h), _q((STAND + 0.06) * sg, e[1], f + LOW + h), 0.045, rail)
		var m := maxi(1, roundi((float(e[1]) - float(e[0])) / 1.6))
		for k in m + 1:
			var t := lerpf(e[0], e[1], float(k) / m)
			_strut(_q((STAND + 0.06) * sg, t, f + LOW), _q((STAND + 0.06) * sg, t, f + LOW + 1.0), 0.045, rail)
		_solid(_q((STAND + 0.06) * sg, e[0], f + LOW), _q((STAND + 0.06) * sg, e[1], f + LOW), _q((STAND + 0.06) * sg, e[1], f + LOW + 1.05), _q((STAND + 0.06) * sg, e[0], f + LOW + 1.05))
	for a: float in AISLES:
		for k in 10: # bậc từ sàn thi đấu lên hàng đầu
			var h := LOW * (k + 1) / 10.0
			box.call("concrete", STAND - 0.29 * (10 - k), STAND, a - 0.7, a + 0.7, f + (h - 0.17), f + h, green.darkened(0.1), true)
		for q: float in [-0.72, 0.72]:
			_strut(_q((STAND - 2.8) * sg, a + q, f + 1.05), _q(STAND * sg, a + q, f + LOW + 1.0), 0.045, rail)
			_strut(_q((STAND - 2.8) * sg, a + q, f), _q((STAND - 2.8) * sg, a + q, f + 1.05), 0.045, rail)
			_strut(_q((STAND - 1.4) * sg, a + q, f + 0.8), _q((STAND - 1.4) * sg, a + q, f + 1.9), 0.045, rail)
		for r in range(1, ROWS_N): # nửa bậc trong lối đi
			box.call("concrete", STAND + STEP_D * r - 0.42, STAND + STEP_D * r, a - 0.6, a + 0.6, f + LOW + STEP_H * (r - 1), f + LOW + STEP_H * (r - 0.5), green.darkened(0.12), true)


## Mặt trong của dải kính sát mái: kính mờ sáng quanh nhà, nẹp tối.
func _clerestory(top: float) -> void:
	const N := 28
	for e: Array in [[F - 0.5, -1.0], [B + 0.3, 1.0]]:
		var t: float = e[0]
		var d := _d3(_n) * float(e[1])
		for k in N:
			var a := lerpf(-19.95, 19.95, float(k) / N)
			var b := lerpf(-19.95, 19.95, float(k + 1) / N)
			_quad("plain", _q(a, t, top), _q(b, t, top), _q(b, t, _y + _roof_y(b) - 0.16), _q(a, t, _y + _roof_y(a) - 0.16), d, Color("8fb1bd").lightened(0.06 * (k % 2)))
			_strut(_q(a, t + 0.05 * float(e[1]), top), _q(a, t + 0.05 * float(e[1]), _y + _roof_y(a) - 0.2), 0.06, MULLION)
	for sg: float in [-1.0, 1.0]:
		_quad("plain", _q(19.96 * sg, B + 0.4, top), _q(19.96 * sg, F - 0.6, top), _q(19.96 * sg, F - 0.6, _y + _roof_y(19.96) - 0.16), _q(19.96 * sg, B + 0.4, _y + _roof_y(19.96) - 0.16), -_d3(_u) * sg, Color("a9c6d0"))


## Sảnh trước: hai khối phòng hai bên, lối giữa vào sân, ban công tầng trên nhìn xuống sân.
func _lobby(f: float, top: float, N3: Vector3) -> void:
	const G := 4.2 # sàn tầng trên so với sàn nhà
	const W := 4.6 # nửa bề rộng lối giữa
	for sg: float in [-1.0, 1.0]:
		var a := minf(W * sg, 20.0 * sg)
		var b := maxf(W * sg, 20.0 * sg)
		_box("wall", a, b, HALL1 - 0.3, HALL1, f, f + G, WOOD_IN, true)
		_box("wall", W * sg - 0.1, W * sg + 0.1, HALL1, F - 0.9, f, f + G, Color("ece4d2"), true)
		_door(_p(W * sg - 0.1 * sg, -5.0), _n, -_u * sg, f, 1.6, 2.4)
		_door(_p((W + 5.0) * sg, HALL1 - 0.3), _u, -_n, f, 1.8, 2.4)
		_box("plain", (W + 9.5) * sg - 2.2, (W + 9.5) * sg + 2.2, HALL1 - 0.36, HALL1 - 0.3, f + 0.8, f + 3.4, Color("3f8f86")) # pa nô ảnh biển Cát Bà (vẽ khối màu)
		_box("plain", (W + 9.5) * sg - 2.2, (W + 9.5) * sg + 2.2, HALL1 - 0.38, HALL1 - 0.36, f + 0.8, f + 1.9, Color("2a6b78"))
	_box("wall", -20.0, 20.0, HALL1 - 0.6, F - 0.9, f + G - 0.3, f + G, Color("e9e1cf"), true, true)
	_box("bulb", -2.0, 2.0, -6.2, -5.8, f + G - 0.36, f + G - 0.31, Color("fff4dc"), false, true)
	for h: float in [0.35, 0.7, 1.05]:
		_strut(_q(-19.9, HALL1 - 0.5, f + G + h), _q(19.9, HALL1 - 0.5, f + G + h), 0.045, Color("c4c9cb"))
	for k in 25:
		_strut(_q(-19.9 + 1.658 * k, HALL1 - 0.5, f + G), _q(-19.9 + 1.658 * k, HALL1 - 0.5, f + G + 1.05), 0.045, Color("c4c9cb"))
	_box("wall", -20.0, 20.0, -6.4, -6.2, f + G, top, WOOD_IN)
	for k in 6:
		_window(_p(-16.5 + 6.6 * k, -6.42), _u, -_n, f + G + 0.9, 2.6, 1.7, 4, Color("8a6a48"))
	_box("wall", -W, W, HALL1 - 0.3, HALL1, f + 3.2, f + G, WOOD_IN, false, true)
	_label("CHÀO MỪNG QUÝ KHÁCH", _q(0, HALL1 + 0.04, f + 3.62), N3, 0.42, 6.5, Color("fff0c0"), 60.0, 3)


## Sân khấu phía bắc: phông xanh, rèm đỏ, hai pa nô, dãy phòng phía trên (ảnh giải lân sư rồng 2023; hướng ESTIMATED).
func _stage(f: float, top: float, N3: Vector3) -> void:
	const S := 7.6
	const H := 6.2
	for sg: float in [-1.0, 1.0]:
		var a := minf(S * sg, 20.0 * sg)
		var b := maxf(S * sg, 20.0 * sg)
		_box("wall", a, b, HALL0 - 0.3, HALL0, f, top, WOOD_IN, true)
		_box("plain", 10.6 * sg - 2.2, 10.6 * sg + 2.2, HALL0, HALL0 + 0.06, f + 1.7, f + 4.6, Color("2f8a7c"))
		_box("plain", 10.6 * sg - 2.2, 10.6 * sg + 2.2, HALL0 + 0.06, HALL0 + 0.08, f + 1.7, f + 2.9, Color("1f5f73"))
		for k in 5: # rèm đỏ xếp nếp
			var s := (S - 0.25 - 0.36 * k) * sg
			_box("plain", s - 0.17, s + 0.17, HALL0 - 0.75 - 0.12 * (k % 2), HALL0 - 0.6 - 0.12 * (k % 2), f + 1.1, f + H, Color("9e1c26").darkened(0.12 * (k % 2)))
	_box("wall", -S, S, HALL0 - 0.3, HALL0, f + H, top, WOOD_IN, false, true)
	_box("plain", -S, S, HALL0 - 0.55, HALL0 - 0.4, f + H - 0.8, f + H, Color("9e1c26"))
	_box("wood", -S, S, B + 0.5, HALL0 + 1.4, f, f + 1.1, Color("7a4f32"), true)
	for k in 6: # bậc lên sân khấu
		_box("wood", S - 2.0, S - 0.4, HALL0 + 1.4 + 0.3 * (5 - k), HALL0 + 1.4 + 0.3 * (6 - k), f, f + 1.1 * (k + 1) / 7.0, Color("6a432a"), true)
	_quad("plain", _q(-19.9, B + 0.45, f), _q(19.9, B + 0.45, f), _q(19.9, B + 0.45, top), _q(-19.9, B + 0.45, top), N3, Color("5a4636")) # hậu trường
	_box("plain", -S, S, B + 1.0, B + 1.1, f + 1.1, f + H, Color("1d57a5"))
	_label("TRUNG TÂM VĂN HÓA - THÔNG TIN VÀ THỂ THAO", _q(0, B + 1.15, f + 4.4), N3, 0.6, 12.0, Color("ffe36b"), 80.0, 5)
	_label("ĐẶC KHU CÁT HẢI", _q(0, B + 1.15, f + 3.5), N3, 0.6, 7.0, Color.WHITE, 80.0, 5)
	for k in 7:
		_window(_p(-15.6 + 5.2 * k, HALL0 + 0.02), _u, _n, f + 7.6, 2.4, 1.6, 3, Color("8a6a48"))
	for h: float in [0.4, 0.8]:
		_strut(_q(-19.8, HALL0 + 0.5, f + 7.0 + h), _q(19.8, HALL0 + 0.5, f + 7.0 + h), 0.045, Color("c4c9cb"))
	_box("wall", -19.9, 19.9, HALL0, HALL0 + 0.6, f + 6.75, f + 7.0, WOOD_IN.lightened(0.1), false, true)


## Giàn thép xanh dưới mái và đèn treo.
func _ceiling(f: float) -> void:
	const N := 11
	for j in 10:
		var t := lerpf(HALL0 + 0.6, HALL1 - 1.0, j / 9.0)
		for k in N:
			var a := lerpf(-19.9, 19.9, float(k) / N)
			var b := lerpf(-19.9, 19.9, float(k + 1) / N)
			var m := (a + b) * 0.5
			var hi := func(s: float) -> Vector3: return _q(s, t, _y + _roof_y(s) - 0.3)
			var lo := func(s: float, tt: float) -> Vector3: return _q(s, tt, _y + _roof_y(s) - 1.9)
			_strut(hi.call(a), hi.call(b), 0.08, BLUE)
			if k < N - 1:
				_strut(lo.call(m, t), lo.call(m + 39.8 / N, t), 0.08, BLUE)
			_strut(hi.call(a), lo.call(m, t), 0.06, BLUE)
			_strut(lo.call(m, t), hi.call(b), 0.06, BLUE)
			if j < 9:
				_strut(lo.call(m, t), lo.call(m, t + 3.71), 0.06, BLUE)
	for j in 5:
		for k in 5:
			var s := -14.0 + 7.0 * k
			var t := lerpf(HALL0 + 4.0, HALL1 - 4.0, j / 4.0)
			var h := _y + 12.2 + (0.7 if k in [1, 2, 3] else 0.0)
			_strut(_q(s, t, h + 0.2), _q(s, t, _y + _roof_y(s) - 1.9), 0.03, Color("4a4f55"))
			_box("bulb", s - 0.32, s + 0.32, t - 0.32, t + 0.32, h - 0.02, h + 0.05, Color("fffaf0"), false, true)
			_box("steel", s - 0.36, s + 0.36, t - 0.36, t + 0.36, h + 0.05, h + 0.3, Color("3c4148"))
	for e: Array in [[-7.5, -36.0], [7.5, -36.0], [0.0, MID], [-7.5, -17.0], [7.5, -17.0], [0.0, -4.5]]:
		var l := OmniLight3D.new()
		l.position = _q(e[0], e[1], _y + (10.8 if float(e[1]) < -9.0 else 4.9))
		l.light_color = Color("fff6e6")
		l.omni_range = 19.0 if float(e[1]) < -9.0 else 9.0
		l.omni_attenuation = 0.7
		l.light_energy = 1.6
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 25.0
		l.visible = false
		add_child(l)
		lamps.append(l)


# ---------- sân trước, sân bóng mini, cổng ----------

const PITCH := [24.4, 43.9, 6.5, 46.6] # s0, s1, t0, t1 (ảnh flycam)

func _yard_all() -> void:
	_frame(spec.c)
	var N3 := _face()
	var y := _y
	var ring := _line(spec.yard)
	_flat("concrete", ring, y + 0.05, Color("b9b1a1"))
	# Khe co giãn sân bê tông.
	for t: float in [16.0, 22.6, 31.0, 39.8]:
		_flat("trim", _rect(-26.0, 23.6, t - 0.02, t + 0.02), y + 0.058, Color("8f897c"), false)
	for s: float in [-6.6, 5.6]:
		_flat("trim", _rect(s - 0.02, s + 0.02, 7.2, 40.0), y + 0.058, Color("8f897c"), false)
	# Ô gạch lỗ trồng cỏ và viền trắng.
	for e: Array in [[7.6, 21.0, 5.4, 15.7], [-22.2, -8.9, 5.4, 15.1], [6.3, 20.6, 23.0, 39.3], [-22.8, -7.4, 22.3, 39.1]]:
		_flat("grass", _rect(e[0], e[1], e[2], e[3]), y + 0.068, Color("a0a06c"), false)
		_marks([[e[0], e[1], e[2], float(e[2]) + 0.1], [e[0], e[1], float(e[3]) - 0.1, e[3]], [e[0], float(e[0]) + 0.1, e[2], e[3]], [float(e[1]) - 0.1, e[1], e[2], e[3]]], y + 0.074, Color("d8d5ca"))
	for k in 6: # vạch ô đỗ xe
		_marks([[6.3 + 2.8 * k, 6.4 + 2.8 * k, 34.2, 39.2], [-22.6 + 2.8 * k, -22.5 + 2.8 * k, 34.0, 39.0]], y + 0.08, Color("ecebe4"))
	# Bồn cau cảnh trước thềm.
	for s: float in [-19.5, -15.0, -10.2, 10.2, 15.0, 19.5]:
		_box("brick", s - 1.1, s + 1.1, 3.4, 4.8, y - 0.1, y + 0.28, Color("a4694f"), true)
		_box("soil", s - 0.96, s + 0.96, 3.54, 4.66, y + 0.2, y + 0.33, Color("55742f"))
	_mini_pitch(y)
	_badminton(y)
	_covered(y)
	_gate_front(y, N3)
	# Tường rào vàng phía đông và phía tây, cao độ sân.
	for e: Array in [[46.0, -27.4, 50.0]]:
		_wall_run(_p(e[0], e[1]), _p(e[0], e[2]), y, 2.3)
	# Tường tây: chừa cổng phụ 3 m chỗ lối đi bộ OSM (way/494169385) đi qua sân.
	var w0 := _p(-26.5, 14.0)
	var w1 := _p(-26.5, 52.2)
	var door: Variant = Geometry2D.segment_intersects_segment(w0, w1, Vector2(-12.91, -536.23), Vector2(60.85, -544.76))
	if door == null:
		_wall_run(w0, w1, y, 2.0)
	else:
		var along := (w1 - w0).normalized() * 1.5
		_wall_run(w0, Vector2(door) - along, y, 2.0)
		_wall_run(Vector2(door) + along, w1, y, 2.0)
	_wall_run(_p(21.2, -27.4), _p(46.0, -27.4), y, 2.3)
	for e: Array in [[-25.6, 20.6], [-25.6, 38.0], [22.4, 22.6], [22.4, 39.6]]: # đèn sân
		_lamp_pole(_p(e[0], e[1]), y, 8.0, _u * (1.0 if float(e[0]) < 0.0 else -1.0))


func _wall_run(a: Vector2, b: Vector2, y: float, h: float) -> void:
	var len := a.distance_to(b)
	var d := (b - a) / len
	_block("wall", (a + b) * 0.5, d, len, 0.2, y - 1.0, y + h, YELLOW)
	_block("wall", (a + b) * 0.5, d, len, 0.32, y + h, y + h + 0.1, YELLOW.lightened(0.25))
	var n := maxi(1, roundi(len / 3.6))
	for k in n + 1:
		var c := a.lerp(b, float(k) / n)
		_block("wall", c, d, 0.42, 0.42, y - 0.6, y + h + 0.18, YELLOW.lightened(0.08))
		_block("wall", c, d, 0.54, 0.54, y + h + 0.18, y + h + 0.28, YELLOW.lightened(0.3))
	_wall_hit(_v(a, y - 0.5), _v(b, y - 0.5), h + 1.0)


func _lamp_pole(p: Vector2, y: float, h: float, d: Vector2, heads := 1) -> void:
	_strut(_v(p, y), _v(p, y + h), 0.13, Color("8c9296"))
	_block("concrete", p, d, 0.5, 0.5, y - 0.1, y + 0.18, Color("a9a69d"))
	for k in heads:
		var e := d.rotated((k - (heads - 1) * 0.5) * 0.9)
		_strut(_v(p, y + h), _v(p + e * 1.3, y + h + 0.25), 0.07, Color("8c9296"))
		_block("steel", p + e * 1.5, e, 0.6, 0.26, y + h + 0.2, y + h + 0.32, Color("d5d8d9"))
		_block("bulb", p + e * 1.5, e, 0.5, 0.2, y + h + 0.17, y + h + 0.2, Color("fff3d6"))
	for k in 4:
		var u := Vector2.from_angle(TAU * k / 4.0) * 0.12
		var v := Vector2.from_angle(TAU * (k + 1) / 4.0) * 0.12
		_wall_hit(_v(p + u, y), _v(p + v, y), 2.5)


## Vạch cong trên sân: tâm (s, t), từ góc a0 tới a1.
func _line_arc(c: Vector2, r: float, a0: float, a1: float, w: float, y: float, col: Color, mat := "trim") -> void:
	var n := maxi(6, int(absf(a1 - a0) * r / 0.5))
	for k in n:
		var a := lerpf(a0, a1, float(k) / n)
		var b := lerpf(a0, a1, float(k + 1) / n)
		var p := func(g: float, q: float) -> Vector3: return _q(c.x + cos(g) * q, c.y + sin(g) * q, y)
		_quad(mat, p.call(a, r - w * 0.5), p.call(b, r - w * 0.5), p.call(b, r + w * 0.5), p.call(a, r + w * 0.5), Vector3.UP, col)


## Khung thành: miệng rộng w, cao h tại (s, t), lưới lùi về phía `back` (dấu theo t).
func _goal(s: float, t: float, w: float, h: float, back: float, y: float) -> void:
	var white := Color("eef0ef")
	var d := h * 0.55
	for q: float in [-0.5, 0.5]:
		var x := s + w * q
		_strut(_q(x, t, y), _q(x, t, y + h), 0.1, white)
		_strut(_q(x, t, y + h), _q(x, t + back * d * 0.45, y + h), 0.06, white)
		_strut(_q(x, t + back * d * 0.45, y + h), _q(x, t + back * d, y), 0.06, white)
		_strut(_q(x, t, y + 0.03), _q(x, t + back * d, y + 0.03), 0.06, white)
		_quad("net", _q(x, t, y), _q(x, t + back * d, y), _q(x, t + back * d * 0.45, y + h), _q(x, t, y + h), _d3(_u), Color.WHITE)
		_solid(_q(x, t, y), _q(x, t + back * d, y), _q(x, t + back * d * 0.45, y + h), _q(x, t, y + h))
	_strut(_q(s - w * 0.5, t, y + h), _q(s + w * 0.5, t, y + h), 0.1, white)
	_strut(_q(s - w * 0.5, t + back * d, y + 0.03), _q(s + w * 0.5, t + back * d, y + 0.03), 0.06, white)
	_quad("net", _q(s - w * 0.5, t + back * d, y), _q(s + w * 0.5, t + back * d, y), _q(s + w * 0.5, t + back * d * 0.45, y + h), _q(s - w * 0.5, t + back * d * 0.45, y + h), _d3(_n), Color.WHITE)
	_solid(_q(s - w * 0.5, t + back * d, y), _q(s + w * 0.5, t + back * d, y), _q(s + w * 0.5, t + back * d * 0.45, y + h), _q(s - w * 0.5, t + back * d * 0.45, y + h))


## Sân cỏ nhân tạo 40 x 19,5 m: 18 sọc hai màu, vòng cung khung thành, lưới chắn quanh sân.
func _mini_pitch(y: float) -> void:
	var s0: float = PITCH[0]
	var s1: float = PITCH[1]
	var t0: float = PITCH[2]
	var t1: float = PITCH[3]
	var g := y + 0.075
	var w := Color("f4f5f0")
	_flat("turf", _rect(s0 - 0.6, s1 + 0.6, t0 - 0.8, t1 + 0.8), g, Color("3f7a34"), false)
	for k in 18:
		_flat("turf", _rect(s0, s1, lerpf(t0, t1, k / 18.0), lerpf(t0, t1, (k + 1) / 18.0)), g + 0.008, Color("6fa53a") if k % 2 else Color("37752f"), false)
	var ym := g + 0.016
	var m := (s0 + s1) * 0.5
	var c := (t0 + t1) * 0.5
	const W := 0.09
	_marks([[s0, s1, t0, t0 + W], [s0, s1, t1 - W, t1], [s0, s0 + W, t0, t1], [s1 - W, s1, t0, t1], [s0, s1, c - W * 0.5, c + W * 0.5]], ym, w)
	_line_arc(Vector2(m, c), 2.7, 0.0, TAU, W, ym, w)
	_line_arc(Vector2(m, t0), 5.6, 0.0, PI, W, ym, w)
	_line_arc(Vector2(m, t1), 5.6, PI, TAU, W, ym, w)
	_line_arc(Vector2(m, c), 0.08, 0.0, TAU, 0.16, ym, w)
	_goal(m, t0 + 0.05, 3.0, 2.0, -1.0, g)
	_goal(m, t1 - 0.05, 3.0, 2.0, 1.0, g)
	# Cột đèn cao và lưới chắn bóng; phía sân chừa hai lối vào.
	for s: float in [s0 - 0.5, s1 + 0.7]:
		for t: float in [t0 - 0.6, c, t1 + 0.6]:
			_lamp_pole(_p(s, t), y, 8.5, _u * (1.0 if s < m else -1.0), 2)
	for e: Array in [[s0 - 0.5, t0 - 0.6, s0 - 0.5, 12.0], [s0 - 0.5, 14.5, s0 - 0.5, 38.0], [s0 - 0.5, 40.5, s0 - 0.5, t1 + 0.6], [s0 - 0.5, t1 + 0.9, s1 + 0.7, t1 + 0.9], [s0 - 0.5, t0 - 0.9, s1 + 0.7, t0 - 0.9]]:
		_net_run(_p(e[0], e[1]), _p(e[2], e[3]), y, 5.0, "net", 3.4)
	_box("wall", s0 - 1.6, s0 - 0.9, 41.6, 42.5, y, y + 1.5, Color("d9d9d2"), true) # tủ điện cạnh sân (ảnh)


func _net_run(a: Vector2, b: Vector2, y: float, h: float, mat: String, gap: float, alpha_low := 0.0) -> void:
	var d := (b - a).normalized()
	_quad(mat, _v(a, y + alpha_low), _v(b, y + alpha_low), _v(b, y + h), _v(a, y + h), _d3(d.orthogonal()), Color.WHITE)
	var n := maxi(1, roundi(a.distance_to(b) / gap))
	for k in n + 1:
		var c := a.lerp(b, float(k) / n)
		_strut(_v(c, y), _v(c, y + h + 0.05), 0.07, Color("7d8388"))
	_strut(_v(a, y + h), _v(b, y + h), 0.05, Color("7d8388"))
	_wall_hit(_v(a, y), _v(b, y), minf(h, 4.0))


## Sân cầu lông ngoài trời nền xanh, viền đỏ, dọc theo s.
func _badminton(y: float) -> void:
	_flat("court", _rect(28.8, 43.8, -4.6, 3.6), y + 0.07, Color("a8453d"), false)
	_flat("court", _rect(29.7, 43.1, -3.6, 2.5), y + 0.078, Color("3fa08a"), false)
	_court(29.7, 43.1, -3.6, 2.5, y + 0.086, Color("f2f3ee"), [-1.98, 1.98, -5.94, 5.94])
	_marks([[29.7, 43.1, -3.14, -3.10], [29.7, 43.1, 2.0, 2.04], [29.7, 34.42, -0.57, -0.53], [38.38, 43.1, -0.57, -0.53]], y + 0.086, Color("f2f3ee"))
	_small_net(36.4, -3.65, 2.55, y + 0.08, 1.0, 1.55, true)


## Lưới thấp (cầu lông, pickleball, tennis): giữa hai cột tại s; `along`: lưới căng dọc t.
func _small_net(s: float, t0: float, t1: float, y: float, lo: float, hi: float, along: bool) -> void:
	for t: float in [t0, t1]:
		var p := _q(s, t, y) if along else _q(t, s, y)
		_strut(p, p + Vector3.UP * (hi + 0.03), 0.08, Color("26282b"))
	var a := _q(s, t0, y) if along else _q(t0, s, y)
	var b := _q(s, t1, y) if along else _q(t1, s, y)
	_quad("net", a + Vector3.UP * lo, b + Vector3.UP * lo, b + Vector3.UP * hi, a + Vector3.UP * hi, (b - a).cross(Vector3.UP).normalized(), Color.WHITE)
	_bar("thin", a + Vector3.UP * (hi - 0.05), b + Vector3.UP * (hi - 0.05), 0.03, 0.06, Color("f3f3ee"))
	_solid(a, b, b + Vector3.UP * hi, a + Vector3.UP * hi)


## Sân có mái: bốn tấm tôn xám chia chữ thập, cột thép, lưới đen quanh (ảnh flycam và ảnh lễ chào cờ).
func _covered(y: float) -> void:
	const S0 := 28.0
	const S1 := 45.2
	const T0 := -26.4
	const T1 := -6.4
	_flat("court", _rect(S0, S1, T0, T1), y + 0.08, Color("2f7a5a"), false)
	for t: float in [-21.3, -11.5]:
		_flat("court", _rect(29.9, 43.3, t - 3.05, t + 3.05), y + 0.088, Color("3c9170"), false)
		_court(29.9, 43.3, t - 3.05, t + 3.05, y + 0.096, Color("f2f3ee"), [-1.98, 1.98, -5.94, 5.94])
		_small_net(36.6, t - 3.1, t + 3.1, y + 0.09, 1.0, 1.55, true)
	const H := 6.2
	for i in 2:
		for j in 2:
			var a := S0 - 0.4 + (S1 - S0 + 0.8) * 0.5 * i + 0.35 * i
			var b := a + (S1 - S0 + 0.8) * 0.5 - 0.35
			var c := T0 - 0.4 + (T1 - T0 + 0.8) * 0.5 * j + 0.35 * j
			var e := c + (T1 - T0 + 0.8) * 0.5 - 0.35
			var ya := y + H + (0.0 if i == 0 else 0.8)
			var yb := y + H + (0.8 if i == 0 else 0.0)
			_quad("sheet", _q(a, c, ya), _q(b, c, yb), _q(b, e, yb), _q(a, e, ya), (Vector3.UP * 10.0 - _d3(_u) * (yb - ya)).normalized(), Color("8b959c"))
	for s: float in [S0, (S0 + S1) * 0.5, S1]:
		var h := H + (0.75 if s > S0 + 1.0 and s < S1 - 1.0 else 0.0)
		for k in 5:
			var t := lerpf(T0, T1, k / 4.0)
			if h < H + 0.5 or k in [0, 2, 4]:
				_strut(_q(s, t, y), _q(s, t, y + h), 0.13, Color("3f7f63"))
				_hit_box(s - 0.1, s + 0.1, t - 0.1, t + 0.1, y, y + 2.5)
		_strut(_q(s, T0, y + h - 0.1), _q(s, T1, y + h - 0.1), 0.12, Color("3f7f63"))
	for k in 5:
		var t := lerpf(T0, T1, k / 4.0)
		_strut(_q(S0, t, y + H - 0.1), _q((S0 + S1) * 0.5, t, y + H + 0.65), 0.1, Color("3f7f63"))
		_strut(_q((S0 + S1) * 0.5, t, y + H + 0.65), _q(S1, t, y + H - 0.1), 0.1, Color("3f7f63"))
	for e: Array in [[S0, T0, S1, T0], [S1, T0, S1, T1], [S0, T0, S0, T1], [S0, T1, 34.8, T1], [38.4, T1, S1, T1]]:
		_net_run(_p(e[0], e[1]), _p(e[2], e[3]), y, 4.4, "net", 5.0)


## Cổng phố: thềm ngang vỉa hè, tám bậc xuống sân, hai trụ đá xếp, khung thép ngang, tường hai bên, hai bồn đất dốc.
func _gate_front(y: float, N3: Vector3) -> void:
	const G0 := -6.0
	const G1 := 5.2
	const FRONT := 52.2
	var gm := (G0 + G1) * 0.5
	var street := func(s: float) -> float:
		var p := _p(s, 56.6)
		return terrain.surface_at(p.x, p.y) + 0.05
	var hi: float = maxf(street.call(gm), y + 0.3)
	var n := maxi(2, ceili((hi - y - 0.05) / 0.16))
	var rise := (hi - y - 0.05) / n
	var t0 := 46.4
	_box("paver", G0, G1, t0, FRONT + 0.2, y - 0.4, hi, Color("b98f86"), true)
	for k in n - 1:
		var h := hi - rise * (k + 1)
		_box("brick", G0, G1, t0 - 0.34 * (k + 1), t0 - 0.34 * k, y - 0.2, h, Color("9c5f50"), true)
		_box("trim", G0, G1, t0 - 0.34 * (k + 1), t0 - 0.34 * (k + 1) + 0.03, h - 0.02, h + 0.004, Color("d2b3a4"))
	var foot := t0 - 0.34 * (n - 1) - 0.4
	for s: float in [G0 - 0.25, G1 + 0.25]: # tay vịn xây dốc theo bậc
		var a := s - 0.18
		var b := s + 0.18
		for e: Array in [[foot, t0, y + 0.55, hi + 0.7], [t0, FRONT, hi + 0.7, hi + 0.7]]:
			for q: float in [a, b]:
				_quad("wall", _q(q, e[0], y - 0.2), _q(q, e[1], y - 0.2), _q(q, e[1], e[3]), _q(q, e[0], e[2]), _d3(_u) * (1.0 if q == b else -1.0), YELLOW)
			_quad("wall", _q(a, e[0], e[2]), _q(b, e[0], e[2]), _q(b, e[1], e[3]), _q(a, e[1], e[3]), Vector3.UP, YELLOW.lightened(0.2))
			_solid(_q(s, e[0], y - 0.2), _q(s, e[1], y - 0.2), _q(s, e[1], e[3]), _q(s, e[0], e[2]))
		_quad("wall", _q(a, foot, y - 0.2), _q(b, foot, y - 0.2), _q(b, foot, y + 0.55), _q(a, foot, y + 0.55), -N3, YELLOW)
	# Hai bồn đất hai bên, thoải dần lên chân tường phố.
	for e: Array in [[8.3, 23.4], [-26.2, -6.5]]:
		var a := float(e[0])
		var b := float(e[1])
		_quad("soil", _q(a, 40.8, y + 0.16), _q(b, 40.8, y + 0.16), _q(b, 52.1, hi - 0.1), _q(a, 52.1, hi - 0.1), Vector3.UP, Color("6d7b3c"))
		_solid(_q(a, 40.8, y + 0.16), _q(b, 40.8, y + 0.16), _q(b, 52.1, hi - 0.1), _q(a, 52.1, hi - 0.1))
		_box("concrete", a, b, 40.6, 40.85, y - 0.1, y + 0.24, Color("bdb7a8"))
	_quad("soil", _q(G1 + 0.4, 40.8, y + 0.07), _q(8.4, 40.8, y + 0.07), _q(8.4, 52.1, hi - 0.1), _q(G1 + 0.4, 52.1, hi - 0.1), Vector3.UP, Color("6d7b3c"))
	# Vỉa hè lát gạch đỏ xám trước cổng.
	_sidewalk(-27.0, 34.0, FRONT + 0.2, 56.9)
	# Trụ đá, khung thép ngang phía trên lối vào, hai mảng tường đá.
	var grey := Color("8b8377")
	for sg: float in [-1.0, 1.0]:
		var c := gm + sg * 6.4
		_box("stone", c - 0.75, c + 0.75, FRONT - 0.5, FRONT + 0.5, y - 0.6, hi + 3.5, grey, true)
		_box("wall", c - 0.85, c + 0.85, FRONT - 0.6, FRONT + 0.6, hi + 3.5, hi + 3.62, Color("d6d2c6"))
		var w0 := c + sg * 0.75
		var w1 := c + sg * 6.6
		_box("stone", minf(w0, w1), maxf(w0, w1), FRONT - 0.12, FRONT + 0.12, y - 0.6, hi + 2.5, grey.lightened(0.06), true)
		_box("stone", w1 - 0.4, w1 + 0.4, FRONT - 0.35, FRONT + 0.35, y - 0.6, hi + 2.9, grey, true)
	# Băng chào năm mới trên khung cổng (ảnh 2025; bỏ số năm).
	_box("plain", gm - 5.7, gm + 5.7, FRONT - 0.06, FRONT + 0.08, hi + 2.95, hi + 4.0, Color("f3a52c"))
	for sg: float in [-1.0, 1.0]:
		var e := gm + sg * 4.95
		_box("plain", e - 0.78, e + 0.78, FRONT - 0.07, FRONT + 0.1, hi + 2.95, hi + 4.0, Color("cf2027"))
	_label("CHÚC MỪNG NĂM MỚI", _q(gm, FRONT + 0.12, hi + 3.47), N3, 0.62, 7.6, Color("c81e24"), 260.0, 5)
	_label("★", _q(gm + 4.95, FRONT + 0.13, hi + 3.47), N3, 0.8, 1.0, Color("ffd92e"), 260.0, 0)
	var c0 := gm - 5.7
	var c1 := gm + 5.7
	for h: float in [3.0, 3.9]:
		_strut(_q(c0, FRONT, hi + h), _q(c1, FRONT, hi + h), 0.09, Color("a9adb0"))
	for k in 9:
		var s := lerpf(c0, c1, k / 8.0)
		_strut(_q(s, FRONT, hi + 3.0), _q(s, FRONT, hi + 3.9), 0.05, Color("a9adb0"))
	# Bảng tin: nền xanh, chữ trắng (nội dung tuyên truyền trên bảng thật thay đổi theo năm nên chỉ ghi tên khu).
	var bs := gm + 10.0
	_box("plain", bs - 2.6, bs + 2.6, FRONT + 0.16, FRONT + 0.24, hi + 0.75, hi + 3.3, Color("eef3f8"))
	_box("plain", bs - 2.6, bs + 2.6, FRONT + 0.24, FRONT + 0.26, hi + 2.75, hi + 3.3, Color("1d57a5"))
	_label("KHU THỂ THAO CÁT BÀ", _q(bs, FRONT + 0.29, hi + 3.02), N3, 0.34, 4.8, Color.WHITE, 160.0, 4)
	for i in 4:
		var words: String = ["NHÀ THI ĐẤU", "SÂN BÓNG MINI", "TENNIS - PICKLEBALL", "SÂN VẬN ĐỘNG"][i]
		var ps := bs + (-1.3 if i % 2 == 0 else 1.3)
		var ph := hi + (2.15 if i < 2 else 1.3)
		_box("plain", ps - 1.15, ps + 1.15, FRONT + 0.24, FRONT + 0.27, ph - 0.25, ph + 0.25, Color(["2f8f6b", "c94f8a", "d87b2c", "3b78c4"][i]))
		_label(words, _q(ps, FRONT + 0.3, ph), N3, 0.24, 2.1, Color.WHITE, 90.0, 2)
	# Tường rào hai đầu: thấp phía tây; phía sân bóng cao có ô thoáng xanh.
	var west := _p(gm - 13.0, FRONT)
	_wall_run(_p(-26.5, FRONT), west, hi, 1.1)
	_wall_run(_p(gm + 13.4, FRONT), _p(24.0, FRONT), hi, 1.5)
	_wall_run(_p(24.0, FRONT), _p(46.0, 50.0), hi - 0.1, 1.5)


## Vỉa hè gạch đỏ, xám xen kẽ bám mặt phố; một tấm bê tông kín bên dưới.
func _sidewalk(s0: float, s1: float, t0: float, t1: float) -> void:
	const A := 1.0
	var h := func(s: float, t: float) -> Vector3:
		var p := _p(s, t)
		var q := _p(s, 56.6)
		return Vector3(p.x, maxf(terrain.surface_at(p.x, p.y), terrain.surface_at(q.x, q.y)) + 0.05, p.y)
	var n := int((s1 - s0) / A)
	var m := 5
	for i in n:
		for j in m:
			var a := s0 + A * i
			var ta := lerpf(t0, t1, float(j) / m)
			var tb := lerpf(t0, t1, float(j + 1) / m)
			var col := Color("9c6257") if (i + j * 2) % 3 == 0 else Color("85878a")
			var p: Array = [h.call(a, ta), h.call(a + A, ta), h.call(a + A, tb), h.call(a, tb)]
			_quad("paver", p[0], p[1], p[2], p[3], Vector3.UP, col.darkened(0.04 * ((i * 5 + j * 3) % 3)))
			_solid(p[0], p[1], p[2], p[3])


# ---------- sân tennis, pickleball, nhà câu lạc bộ ----------

func _courts_all() -> void:
	_frame(spec.t)
	var y := float(spec.court_level)
	var ring := _line(spec.courts)
	_flat("concrete", ring, y + 0.05, Color("a9a9a6"))
	# Ba sân pickleball nằm ngang: nền xám, hai ô xanh, khoảng cấm sát lưới để xám (ảnh sân).
	_flat("court", _rect(-0.2, 36.6, 1.6, 20.0), y + 0.06, Color("a7a6a1"), false)
	var white := Color("f3f4f0")
	for m: float in [8.2, 19.6, 32.0]:
		var c := 10.3 if m < 30.0 else 10.0
		var w := 3.05
		var g := y + 0.07
		for sg: float in [-1.0, 1.0]:
			_flat("court", _rect(m - w, m + w, minf(c + 2.13 * sg, c + 6.7 * sg), maxf(c + 2.13 * sg, c + 6.7 * sg)), g, Color("3f6ea8"), false)
			_marks([[m - w, m + w, c + 2.13 * sg - 0.025, c + 2.13 * sg + 0.025], [m - w, m + w, c + 6.7 * sg - 0.025, c + 6.7 * sg + 0.025], [m - 0.025, m + 0.025, minf(c + 2.13 * sg, c + 6.7 * sg), maxf(c + 2.13 * sg, c + 6.7 * sg)]], g + 0.008, white)
		_marks([[m - w - 0.025, m - w + 0.025, c - 6.7, c + 6.7], [m + w - 0.025, m + w + 0.025, c - 6.7, c + 6.7]], g + 0.008, white)
		_small_net(c, m - w - 0.25, m + w + 0.25, g, 0.05, 0.9, false)
	# Sân tennis 23,77 x 10,97 m: ô trong xanh dương, ngoài xanh lá.
	_flat("court", _rect(37.4, 72.4, 1.4, 18.2), y + 0.06, Color("3c7a4e"), false)
	var s0 := 55.4 - 11.885
	var s1 := 55.4 + 11.885
	var c := 9.9
	var g := y + 0.07
	_flat("court", _rect(s0, s1, c - 5.485, c + 5.485), g, Color("4470a0"), false)
	_court(s0, s1, c - 5.485, c + 5.485, g + 0.008, white, [])
	_marks([[s0, s1, c - 4.14, c - 4.09], [s0, s1, c + 4.09, c + 4.14], [55.4 - 6.4, 55.4 + 6.4, c - 0.025, c + 0.025], [55.4 - 6.425, 55.4 - 6.375, c - 4.115, c + 4.115], [55.4 + 6.375, 55.4 + 6.425, c - 4.115, c + 4.115]], g + 0.008, white)
	_small_net(55.4, c - 6.4, c + 6.4, g, 0.05, 1.0, true)
	# Rào lưới xanh lá cao 3,4 m, chừa cửa ra lối xe ở giữa hai khu và cửa sang nhà câu lạc bộ.
	for e: Array in [[-0.5, 0.9, 33.6, 0.9], [38.8, 0.9, 72.8, 0.9], [72.8, 0.9, 72.8, 18.5], [72.8, 18.5, 35.0, 20.4], [35.0, 20.4, 20.0, 20.4], [16.0, 20.4, -0.5, 20.4], [-0.5, 20.4, -0.5, 0.9]]:
		_net_run(_p(e[0], e[1]), _p(e[2], e[3]), y, 3.4, "green", 3.6)
	_net_run(_p(37.0, 6.0), _p(37.0, 19.4), y, 3.0, "green", 3.4)
	for e: Array in [[1.0, 1.6, 0.6], [1.0, 19.6, -0.6], [25.8, 1.4, 0.0], [25.8, 19.8, 0.0], [43.0, 1.6, 0.0], [43.0, 18.6, 0.0], [68.0, 1.6, 0.0], [68.0, 17.8, 0.0]]:
		_lamp_pole(_p(e[0], e[1]), y, 7.0, _n * (1.0 if float(e[1]) < 9.0 else -1.0), 2)
	# Lối nối từ cửa rào ra đường xe.
	for k in 4:
		var a := _p(33.6, 0.9 - 0.8 * k)
		var b := _p(38.8, 0.9 - 0.8 * k)
		var a2 := _p(33.6, 0.1 - 0.8 * k)
		var b2 := _p(38.8, 0.1 - 0.8 * k)
		var hy := func(p: Vector2, f: float) -> float: return lerpf(y + 0.05, maxf(terrain.surface_at(p.x, p.y) + 0.04, y - 1.5), f)
		_quad("concrete", _v(a, hy.call(a, k / 4.0)), _v(b, hy.call(b, k / 4.0)), _v(b2, hy.call(b2, (k + 1) / 4.0)), _v(a2, hy.call(a2, (k + 1) / 4.0)), Vector3.UP, Color("a9a59b"))
		_solid(_v(a, hy.call(a, k / 4.0)), _v(b, hy.call(b, k / 4.0)), _v(b2, hy.call(b2, (k + 1) / 4.0)), _v(a2, hy.call(a2, (k + 1) / 4.0)))
	_club(y)


## Nhà mái ngói cam cạnh sân (Esri): một tầng, công dụng và mặt đứng ESTIMATED.
func _club(_level: float) -> void:
	_frame(spec.club)
	var l := float(spec.club.size[0])
	var w := float(spec.club.size[1])
	var y := -INF
	var low := INF
	for e: Array in [[0.0, 0.0], [l, 0.0], [l, w], [0.0, w], [l * 0.5, 0.0], [l * 0.5, w]]:
		var p := _p(e[0], e[1])
		y = maxf(y, terrain.surface_at(p.x, p.y))
		low = minf(low, terrain.surface_at(p.x, p.y))
	y = minf(y, low + 1.2) + 0.15
	_box("concrete", 0, l, 0, w, low - 1.0, y, Color("a49c8c"), true)
	_box("wall", 0.3, l - 0.3, 1.8, w - 0.5, y, y + 3.6, Color("efe0b4"), true)
	for k in 7:
		var s := 2.2 + (l - 4.4) * k / 6.0
		if k % 3 == 1:
			_door(_p(s, 1.8), _u, -_n, y, 1.5, 2.4)
		else:
			_window(_p(s, 1.8), _u, -_n, y + 0.9, 1.7, 1.5, 3)
	for k in 8:
		_box("wall", 0.4 + (l - 1.0) * k / 7.0, 0.6 + (l - 1.0) * k / 7.0 + 0.1, 0.25, 0.55, y, y + 3.4, Color("f5ead0"))
	_ridge_roof("tile", -0.5, l + 0.5, -0.4, w + 0.4, y + 3.5, 2.6, Color("cf6a3c"), false, false, Color("efe0b4"))


# ---------- Sân vận động Cát Bà: bãi cỏ ----------

func _field_all() -> void:
	var y := float(spec.field_level)
	_frame({"o": [55.0, 644.0], "u": [0.9998, 0.006], "n": [0.006, -0.9998]})
	var ring := _line(spec.field)
	_flat("grass", ring, y + 0.05, Color("6c8a3f"))
	# Mảng cỏ mòn, cỏ vàng trước khung thành và giữa sân (Esri).
	for e: Array in [[-36.0, 0.0, 6.0, 5.2, "8d8a55"], [36.5, 0.5, 6.0, 5.0, "8d8a55"], [12.0, -4.0, 7.5, 5.0, "7f8c4a"], [-10.0, 4.5, 8.0, 4.0, "78884a"], [4.0, 9.0, 6.0, 3.4, "7f8c4a"], [23.0, 8.0, 5.5, 3.6, "78884a"]]:
		for q in 2:
			var blob := PackedVector2Array()
			for k in 18:
				var a := TAU * k / 18.0
				var r := (1.0 + 0.16 * sin(a * 3.0 + float(e[0])) + 0.1 * sin(a * 5.0)) * (1.0 - 0.35 * q)
				blob.append(_p(float(e[0]) + cos(a) * float(e[2]) * r, float(e[1]) + sin(a) * float(e[3]) * r))
			_flat("grass", blob, y + 0.056 + 0.006 * q, Color("6c8a3f").lerp(Color(str(e[4])), 0.5 + 0.5 * q), false)
	var w := Color("d9dccb")
	const A := 40.0
	const H := 18.0
	const W := 0.1
	var ym := y + 0.076
	_marks([[-A, A, -H, -H + W], [-A, A, H - W, H], [-A, -A + W, -H, H], [A - W, A, -H, H], [-W * 0.5, W * 0.5, -H, H]], ym, w)
	_line_arc(Vector2.ZERO, 6.0, 0.0, TAU, W, ym, w)
	for sg: float in [-1.0, 1.0]:
		var a := A * sg
		var b := (A - 11.0) * sg
		_marks([[minf(a, b), maxf(a, b), -11.0, -11.0 + W], [minf(a, b), maxf(a, b), 11.0 - W, 11.0], [b - W * 0.5, b + W * 0.5, -11.0, 11.0]], ym, w)
	# Khung thành quay theo trục dài: đổi trục tạm thời.
	var u := _u
	_u = _n
	_n = u
	_goal(0.0, A - 0.05, 5.0, 2.1, 1.0, y + 0.05)
	_goal(0.0, -A + 0.05, 5.0, 2.1, -1.0, y + 0.05)
	_n = _u
	_u = u
	# Bờ xi măng thấp quanh sân làm chỗ ngồi, mở lối ở hai góc phía lối xe.
	for e: Array in [[-38.0, 40.0, -19.2], [-36.0, 40.0, 19.3]]:
		_box("concrete", e[0], e[1], float(e[2]) - 0.2, float(e[2]) + 0.2, y - 0.4, y + 0.42, Color("b4aea0"), true)
	for s: float in [-20.0, 0.0, 20.0]:
		_bench(_p(s, 17.0 + 1.3), _u, y + 0.05)


# ---------- ghế, xe, cây cảnh, người ----------

func _seat() -> void:
	var c := Color.WHITE
	_bar("_", Vector3(-0.21, 0.4, 0.02), Vector3(0.21, 0.4, 0.02), 0.4, 0.05, c)
	_bar("_", Vector3(-0.21, 0.42, 0.22), Vector3(0.21, 0.42, 0.22), 0.05, 0.34, c.darkened(0.08))
	_bar("_", Vector3(-0.12, 0.0, 0.05), Vector3(0.12, 0.0, 0.05), 0.12, 0.4, Color(0.35, 0.35, 0.35))


func _tent() -> void: # rạp xanh cạnh sân bóng (ảnh giải bóng đá)
	for x: float in [-1.45, 1.45]:
		for z: float in [-1.45, 1.45]:
			_bar("_", Vector3(x - 0.03, 0, z), Vector3(x + 0.03, 0, z), 0.06, 2.3, Color("d8dadb"))
	var top := Vector3(0, 3.3, 0)
	var p := [Vector3(-1.55, 2.25, -1.55), Vector3(1.55, 2.25, -1.55), Vector3(1.55, 2.25, 1.55), Vector3(-1.55, 2.25, 1.55)]
	for k in 4:
		var a: Vector3 = p[k]
		var b: Vector3 = p[(k + 1) % 4]
		var m := (a + b) * 0.5
		_tri("_", a, b, top, Vector3(m.x, 1.6, m.z).normalized(), Color("2f5fb4").darkened(0.08 * (k % 2)))
		_quad("_", a - Vector3.UP * 0.3, b - Vector3.UP * 0.3, b, a, Vector3(m.x, 0, m.z).normalized(), Color("274f98"))


func _things(leaf_mat: Material, car_mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1334
	_frame(spec.c)
	var face := atan2(_n.x, _n.y) # yaw để trục z+ của vật nhìn theo n
	var f := _y + UP1
	# 800 ghế xanh: 9 hàng, mỗi hàng 44-45 ghế mỗi bên, tránh hai lối đi.
	var seats: Array[Transform3D] = []
	var fans := 0
	for sg: float in [-1.0, 1.0]:
		var yaw := atan2(_u.x * sg, _u.y * sg)
		for r in ROWS_N:
			for e: Array in [[HALL0 + 1.2, AISLES[0] - 0.85], [AISLES[0] + 0.85, AISLES[1] - 0.85], [AISLES[1] + 0.85, HALL1 - 0.9]]:
				var n := floori((float(e[1]) - float(e[0])) / 0.69) + 1
				for k in n:
					var t := lerpf(float(e[0]) + 0.1, float(e[1]) - 0.1, (k + 0.5) / n)
					var at := _q((STAND + STEP_D * r + 0.5) * sg, t, f + LOW + STEP_H * r)
					seats.append(Transform3D(Basis(Vector3.UP, yaw), at))
	_instances("SvdSeats", _proto(_seat), seats, Pbr.surface(Pbr.L_PLASTER, 2.0, 0.1, 0.45), Color("2360c0"), 75.0)
	print("Nhà thi đấu: %d ghế khán đài" % seats.size())
	# Người: đội bóng chuyền, người xem đứng, bóng đá mini, người dạo sân.
	var kinds := ["nam_tre", "nam_so_mi", "nu_tre"]
	var put := func(s: float, t: float, y: float, kind: String, yaw: float, col: Color, talk := false) -> void:
		Crowd.add(kind, PackedVector3Array([_q(s, t, y)]), yaw, talk, col)
	var toward := func(s: float, t: float, gs: float, gt: float) -> float:
		var d := _p(gs, gt) - _p(s, t)
		return atan2(-d.x, -d.y)
	for e: Array in [[-2.6, MID - 2.0], [0.2, MID - 1.6], [2.7, MID - 2.2], [-2.9, MID - 6.2], [0.0, MID - 6.9], [2.8, MID - 6.0]]:
		put.call(e[0], e[1], f + 0.02, "nu_tre", toward.call(e[0], e[1], 0.0, MID), Color("2d3b8f"))
		put.call(-float(e[0]), 2.0 * MID - float(e[1]), f + 0.02, "nu_tre", toward.call(-float(e[0]), 2.0 * MID - float(e[1]), 0.0, MID), Color("c23a32"))
	put.call(-6.3, MID, f + 0.02, "nam_so_mi", toward.call(-6.3, MID, 0.0, MID), Color("f2f2ee"))
	for k in 34:
		var sg := 1.0 if k % 2 else -1.0
		var r := rng.randi() % ROWS_N
		var t: float = AISLES[k % 2] + (0.0 if k % 5 == 0 else rng.randf_range(1.2, 6.0) * (1.0 if rng.randf() < 0.6 else -1.0))
		put.call((STAND + STEP_D * r + 0.2) * sg, clampf(t, HALL0 + 1.4, HALL1 - 1.2), f + LOW + STEP_H * r, kinds[rng.randi() % 3], toward.call(sg * 16.0, t, 0.0, MID), Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()], rng.randf() < 0.3)
	Crowd.add_group(_q(-2.4, -5.2, f + 0.02), 3, rng)
	Crowd.add_group(_q(2.0, 1.2, f + 0.01), 2, rng)
	var py := _y + 0.085
	var pm := (float(PITCH[0]) + float(PITCH[1])) * 0.5
	var pc := (float(PITCH[2]) + float(PITCH[3])) * 0.5
	for k in 10:
		var team := k % 2
		var s := pm + rng.randf_range(-7.5, 7.5)
		var t := pc + (-1.0 if team else 1.0) * rng.randf_range(-6.0, 14.0)
		var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 8.0)
		Crowd.add("nam_tre", PackedVector3Array([_q(s, t, py), _q(clampf(s + d.x, float(PITCH[0]) + 1.0, float(PITCH[1]) - 1.0), clampf(t + d.y, float(PITCH[2]) + 1.5, float(PITCH[3]) - 1.5), py)]), 0.0, false, Color("e8c22f") if team else Color("c9302c"))
	for k in 16: # người xem đứng dọc sân bóng
		var t := 8.5 + 2.2 * k + rng.randf_range(-0.5, 0.5)
		put.call(23.0 + rng.randf_range(-0.3, 0.2), t, _y + 0.055, kinds[rng.randi() % 3], toward.call(23.0, t, pm, t), Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()], rng.randf() < 0.4)
	Crowd.add("nu_tre", PackedVector3Array([_q(-1.0, 38.0, _y + 0.055), _q(-0.5, 9.0, _y + 0.055)]), 0.0, false, Color("d59ab0"))
	Crowd.add("nam_so_mi", PackedVector3Array([_q(1.6, 12.0, _y + 0.055), _q(2.0, 36.0, _y + 0.055)]), 0.0, false, Color("a9c0d2"))
	Crowd.add_group(_q(-14.0, 18.6, _y + 0.055), 3, rng)
	Crowd.add_group(_q(9.0, 19.0, _y + 0.055), 2, rng)
	# Rạp, dù, ô tô, xe máy.
	var tents: Array[Transform3D] = [_at(21.2, 24.4, _y + 0.05, face), _at(21.2, 27.5, _y + 0.05, face)]
	_instances("SvdTents", _proto(_tent), tents, _cloth, Color.WHITE, 260.0)
	var maker := StreetDetails.new()
	maker.name = "SvdCars"
	var cars: Array = []
	for k in 9:
		var left := k < 5
		var s := (-21.2 + 2.8 * k) if left else (7.7 + 2.8 * (k - 5))
		cars.append([_at(s, 36.7 if left else 36.9, _y + 0.07, face + (PI if k % 3 == 0 else 0.0)), maker._car_color(rng), [0, 1, 0, 2, 1][k % 5]])
	cars.append([_at(-19.6, 9.2, _y + 0.07, face), maker._car_color(rng), 1])
	cars.append([_at(-16.2, 9.4, _y + 0.07, face), maker._car_color(rng), 0])
	add_child(maker)
	maker._build_cars(cars, car_mat)
	var bikes: Array = []
	for row in 3:
		for k in 12:
			if rng.randf() < 0.85:
				bikes.append(_at(8.6 + 0.78 * k, 7.2 + 2.6 * row, _y + 0.07, face + rng.randf_range(-0.14, 0.14)))
	_frame(spec.t)
	var cy := float(spec.court_level)
	for k in 7:
		var p := _p(34.0 + 0.75 * k, 2.4)
		bikes.append(Transform3D(Basis(Vector3.UP, atan2(_n.x, _n.y) + rng.randf_range(-0.1, 0.1)), _v(p, cy + 0.06)))
	_scooters(bikes, car_mat, rng)
	var shades: Array[Transform3D] = [_at(14.0, 18.6, cy + 0.05), _at(25.8, 18.4, cy + 0.05, 0.6), _at(37.9, 3.6, cy + 0.05, 1.1)]
	_instances("SvdParasols", _proto(_canvas_umbrella), shades, _cloth, Color("efe7d2"), 200.0)
	for m: float in [8.2, 19.6, 32.0]:
		for e: Array in [[m - 1.4, 5.2], [m + 1.5, 4.6], [m + 1.3, 15.6], [m - 1.6, 15.0]]:
			var d := _p(m, 10.2) - _p(e[0], e[1])
			Crowd.add(kinds[rng.randi() % 3], PackedVector3Array([_q(e[0], e[1], cy + 0.07)]), atan2(-d.x, -d.y), false, Color("2f8f6b") if rng.randf() < 0.4 else Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()])
	Crowd.add_group(_q(14.0, 17.4, cy + 0.06), 3, rng)
	Crowd.add_group(_q(26.0, 17.0, cy + 0.06), 3, rng)
	var fy := float(spec.field_level) + 0.055
	for k in 8:
		var a := Vector3(rng.randf_range(24.0, 88.0), fy, -rng.randf_range(630.0, 658.0))
		var b := a + Vector3(rng.randf_range(-12.0, 12.0), 0, rng.randf_range(-6.0, 6.0))
		b.z = clampf(b.z, -660.0, -628.0)
		b.x = clampf(b.x, 18.0, 94.0)
		Crowd.add(["nam_tre", "be_nam"][k % 2], PackedVector3Array([a, b]), 0.0, false, Crowd.SHIRTS[k % Crowd.SHIRTS.size()])
	Crowd.add_group(Vector3(48.0, fy, -626.8), 3, rng)
	# Cau cảnh trong bồn trước thềm: bụi lá xòe.
	_frame(spec.c)
	var bushes: Array[Transform3D] = []
	var palms: Array[Transform3D] = []
	for s: float in [-19.5, -15.0, -10.2, 10.2, 15.0, 19.5]:
		for k in 3:
			palms.append(_at(s - 0.6 + 0.6 * k, 4.1 + 0.25 * (k % 2), _y + 0.25, rng.randf() * TAU, [0.36, 0.46, 0.4][k]))
			bushes.append(_at(s - 0.6 + 0.6 * k, 4.3, _y + 0.2, rng.randf() * TAU, 0.6))
	for e: Array in [[8.6, 23.0], [-26.0, -6.8]]:
		for k in 26:
			var t := rng.randf_range(42.0, 51.4)
			bushes.append(_at(rng.randf_range(e[0], e[1]), t, _y + lerpf(0.05, 0.9, (t - 40.8) / 11.3), rng.randf() * TAU, rng.randf_range(0.6, 1.3)))
	_instances("SvdShrubs", _shrub_mesh(), bushes, leaf_mat, Color.WHITE, 170.0)
	if small_palm != null:
		Solids.trunks(palms, 0.22, 8.0)
		_instances("SvdPalms", small_palm, palms, null, Color.WHITE, 260.0)
	_walk_list()


func _walk_list() -> void:
	_frame(spec.c)
	var f := _y + UP1
	var g := _p(-0.4, 57.5)
	var gate := Vector3(g.x, terrain.surface_at(g.x, g.y), g.y)
	var hp := _p(-0.4, 50.0)
	var top := maxf(terrain.surface_at(_p(-0.4, 56.6).x, _p(-0.4, 56.6).y) + 0.05, _y + 0.3)
	walk_paths.append(["Khu thể thao: phố, cổng, sân, vào nhà thi đấu", PackedVector3Array([gate, Vector3(hp.x, top, hp.y), _q(-0.4, 46.6, top), _q(-0.4, 43.0, _y + 0.05), _q(0, 7.4, _y + 0.05), _q(0, 3.0, f), _q(0, -5.0, f), _q(0, -12.0, f), _q(7.4, -14.0, f), _q(7.4, -30.0, f), _q(0, -40.0, f)])])
	walk_paths.append(["Nhà thi đấu: lên khán đài", PackedVector3Array([_q(6.0, -18.4, f), _q(9.3, -18.4, f), _q(STAND - 0.1, -18.4, f + LOW), _q(STAND + 0.3, -18.4, f + LOW), _q(STAND + STEP_D * 8 + 0.3, -18.4, f + LOW + STEP_H * 8)])])
	walk_paths.append(["Khu thể thao: sân bóng mini, sân cầu lông", PackedVector3Array([_q(8.0, 19.3, _y + 0.05), _q(22.0, 13.2, _y + 0.05), _q(26.0, 13.2, _y + 0.08), _q(30.0, 26.0, _y + 0.08), _q(26.0, 39.2, _y + 0.08), _q(22.0, 39.2, _y + 0.05)])])
	var fy := float(spec.field_level) + 0.05
	walk_paths.append(["Sân vận động: vòng quanh bãi cỏ", PackedVector3Array([Vector3(18, fy, -646), Vector3(50, fy, -660), Vector3(90, fy, -650), Vector3(80, fy, -632), Vector3(30, fy, -630)])])
	_frame(spec.t)
	var cy := float(spec.court_level) + 0.06
	walk_paths.append(["Sân pickleball, sân tennis", PackedVector3Array([_q(36.0, 2.0, cy), _q(26.0, 2.6, cy), _q(14.0, 2.6, cy), _q(26.0, 2.6, cy), _q(36.0, 2.0, cy), _q(38.4, 3.0, cy), _q(41.0, 2.6, cy), _q(70.0, 2.6, cy)])])
