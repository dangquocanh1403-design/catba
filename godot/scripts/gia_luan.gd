class_name GiaLuan
extends PortDetails
## Bến phà Gia Luận, phía bắc đảo Cát Bà: cầu tàu dài 250 m, đường xuống dốc phà, nhà chờ mái vòm xanh, dãy nhà vàng, cổng chào,
## quầy vé, bãi xe khách, phà Tuần Châu - Gia Luận, tàu thuyền.
## Vị trí, đường bao: Esri World Imagery z18 (01/2026) + OSM (tools/gia_luan_road.py -> data/gia_luan.json). Hình dáng, màu, chữ: theo khoảng 230 ảnh khách
## chụp công khai (chỉ để xem). ESTIMATED: mọi cao độ, chiều cao nhà, cổng, khung mái, kích thước phà, chỗ đặt quầy vé, biển, cột đèn, cột phát sóng.
## TRANG TRÍ: xe, người, quán, cờ, hàng hóa, chỗ đậu của phà và thuyền nhỏ.

const YELLOW := Color("e3b95a")
const TILE_RED := Color("b2532f")
const TEAL := Color("3f8f94")
const PLINTH_RED := Color("8d3b2c")
const ROOF_GREEN := Color("1f7a5a")
const LIP := Color("e8e5da")
const HALL_C := Vector2(-6932.7, -14428.8) # tâm nhà chờ (Esri)
const HALL_D := Vector2(0.655, 0.755)
const HALL_L := 34.0
const HALL_W := 12.0

var palm: Array = []
var _w := PackedVector2Array() # tim cầu tàu
var _a: Array = [] # tim đường xuống phà: [x, z bắc, nửa rộng, cao]


static func load_port() -> Dictionary:
	if not FileAccess.file_exists("res://data/gia_luan.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/gia_luan.json"))


func raise_terminal(leaf_mat: Material, noise: Texture2D, car_mat: Material, water_mat: Material) -> void:
	site = load_port()
	if site.is_empty():
		return
	_rng.seed = 1549
	_y = float(site.deck)
	_mats = materials(noise)
	_mats["tile_red"] = Pbr.surface(Pbr.L_ROOF, 1.6, 1.0, 0.8)
	night_mats = [_mats.bulb]
	_w = _line(site.wharf)
	_a = site.app
	_part("Wharf", _wharf, 3500.0)
	_part("Slip", _slip, 2600.0)
	_part("Lot", _lot, 2200.0)
	_part("Hall", _hall, 2600.0)
	_part("Office", _office, 2200.0)
	_part("Arch", _welcome, 2600.0)
	_part("Booths", _booths, 1300.0)
	_part("Huts", _huts, 2000.0)
	_part("Mast", _mast_tower, 5000.0)
	var q := _touch()
	_part("RoroDock", _roro.bind(q[0], q[1], "QN 3559", Color("1f7a4c"), float(q[2])), 5000.0)
	_part("RoroSail", _roro.bind(Vector2(-7185.0, -14742.0), Vector2(-0.80, -0.60), "QN 3558", Color("1f5fae"), INF), 5000.0)
	_poles()
	_boats()
	_green(leaf_mat)
	_vehicles(car_mat)
	_folk()
	_pond(water_mat)
	_routes()


func _line_at(line: PackedVector2Array, z: float) -> Vector2: # điểm trên tim cầu tàu ở toạ độ bắc z
	for i in range(1, line.size()):
		if -line[i].y >= z:
			return line[i - 1].lerp(line[i], clampf((z + line[i - 1].y) / (line[i - 1].y - line[i].y), 0.0, 1.0))
	return line[-1]


func _wh(z: float, off: float) -> Vector2: # + là phía đông
	return _line_at(_w, z) + Vector2(off, 0)


func _half_w(z: float) -> float:
	return lerpf(3.35, 3.5, clampf((z - 14236.0) / 40.0, 0.0, 1.0)) + 0.25 * smoothstep(14488.0, 14491.0, z)


# ---------- cầu tàu ----------

func _wharf() -> void:
	var z := 14236.0
	var tip := -_w[-1].y
	while z < tip - 0.01:
		var e := minf(z + 4.0, tip)
		var h0 := _half_w(z + 0.01)
		var h1 := _half_w(e - 0.01)
		var old := z >= 14488.0 # đoạn cuối: bản bê tông trên cọc, xám sáng hơn (ảnh vệ tinh)
		var col := Color("a9a598").darkened(0.06 * (int(z / 4.0) % 2)) if old else Color("55534f").darkened(0.05 * fposmod(z * 0.37, 1.0))
		var a := [_v(_wh(z, -h0), _y), _v(_wh(z, h0), _y), _v(_wh(e, h1), _y), _v(_wh(e, -h1), _y)]
		_quad("slab" if old else "asphalt", a[0], a[1], a[2], a[3], Vector3.UP, col)
		_solid(a[0], a[1], a[2], a[3])
		for s in 2:
			var p: Vector3 = a[0] if s == 0 else a[1]
			var q: Vector3 = a[3] if s == 0 else a[2]
			var n := Vector3(-1 if s == 0 else 1, 0, 0)
			var deep := Vector3.UP * (0.85 if old else 5.4)
			_quad("ramp", p - deep, q - deep, q, p, n, Color("8f8b7e"))
			var k := int(z / 4.0)
			var west := s == 0
			var open: bool = west and (z < 14320.0 or (z > 14390.0 and z < 14396.0)) # miệng bãi xe, đường xuống phà, bậc xuống sân
			if west and z > 14416.0 and z < 14452.0:
				open = true # sát dãy nhà vàng
			if open:
				continue
			var i3 := -n * 0.16
			if not west and z < 14400.0: # khối đỏ trắng phía biển (ảnh), nối tiếp đường ven biển
				_stripe_block(Vector2(p.x, p.z).lerp(Vector2(q.x, q.z), 0.25) - Vector2(n.x, 0) * 0.32, Vector2(0, -1), k)
				_stripe_block(Vector2(p.x, p.z).lerp(Vector2(q.x, q.z), 0.75) - Vector2(n.x, 0) * 0.32, Vector2(0, -1), k + 1)
			else: # gờ trắng
				if z > 14528.0 and k % 2 == 1:
					continue # chỗ xuống tàu
				_bar("wall", p + i3, q + i3, 0.28, 0.26, LIP if k % 2 else LIP.darkened(0.08))
				_wall_hit(p + i3, q + i3, 0.3)
		if old and int(z) % 8 < 4:
			_bar("ramp", a[0] + Vector3(0.1, -1.35, 0), a[1] + Vector3(-0.1, -1.35, 0), 0.6, 0.55, Color("8f8b7e"))
			for x: float in [-2.9, 0.0, 2.9]:
				var c := _wh(z, x)
				_tube(_v(c, -4.0), _v(c, _y - 1.3), 0.24, 0.24, PILE.darkened(0.15), "ramp", 9, false)
		z = e
	var end := -_w[-1].y
	_quad("ramp", _v(_wh(end, -3.75), _y - 0.85), _v(_wh(end, 3.75), _y - 0.85), _v(_wh(end, 3.75), _y), _v(_wh(end, -3.75), _y), Vector3(0, 0, -1), Color("8f8b7e"))
	_quad("ramp", _v(_wh(14488.0, -3.5), _y - 5.4), _v(_wh(14488.0, 3.5), _y - 5.4), _v(_wh(14488.0, 3.5), _y), _v(_wh(14488.0, -3.5), _y), Vector3(0, 0, -1), Color("858175"))
	# tim đường vàng đứt, mép trắng
	var mid := PackedVector2Array()
	for k in 63:
		mid.append(_line_at(_w, 14236.0 + 4.0 * k))
	_mark(mid, 0.14, Color("d9a92f"), Vector2(2.4, 1.6))
	# cọc neo, lốp chống va, thang xuống tàu
	for q: Array in [[14494.0, -1], [14508.0, -1], [14522.0, -1], [14536.0, -1], [14500.0, 1], [14516.0, 1], [14532.0, 1]]:
		var s := float(q[1])
		var c := _wh(q[0], s * 3.1)
		_tube(_v(c, _y), _v(c, _y + 0.42), 0.15, 0.15, Color("35383a"), "trim", 9)
		_tube(_v(c, _y + 0.42), _v(c, _y + 0.54), 0.25, 0.22, Color("35383a"), "trim", 9)
		for m in 3:
			_tire(_v(_wh(float(q[0]) + 1.6 + 1.7 * m, s * 3.78), _y - 0.5 - 0.35 * (m % 2)), Vector3(s, 0, 0), 0.40)
	for q: Array in [[14530.0, -1], [14526.0, 1], [14506.0, -1]]: # bậc bê tông xuống tàu
		var s := float(q[1])
		for m in 7:
			var c := _wh(float(q[0]) - 0.34 * m, s * 4.45)
			_block("ramp", c, Vector2(0, 1), 0.36, 1.35, -1.5, _y - 0.28 * (m + 1), Color("a19d90"), true)
		_hang(_v(_wh(q[0], s * 5.0), _y + 0.8), _v(_wh(float(q[0]) - 2.4, s * 5.0), 1.0), 0.0, 0.05, Color("c9ccce"), 2)


# ---------- đường xuống dốc phà ----------

func _ap(k: int, off: float, up := 0.0) -> Vector3:
	var p := _g(_a[k])
	var d := (_g(_a[mini(k + 1, _a.size() - 1)]) - _g(_a[maxi(k - 1, 0)])).normalized()
	var o := Vector2(d.y, -d.x) # bên trái hướng xuống bến
	return _v(p + o * off * float(_a[k][2]), float(_a[k][3]) + up)


func _slip() -> void:
	for k in _a.size() - 1:
		var wet := smoothstep(0.7, -0.1, float(_a[k][3]))
		var road := k < 24
		for i in 6:
			var u0 := 1.0 - i / 3.0
			var u1 := 1.0 - (i + 1) / 3.0
			var col := Color("a5a093") if not road else Color("8c887d")
			col = col.lerp(Color("5a5d4c"), wet).darkened(0.12 * fposmod((k / 2) * 0.61 + i * 0.37, 1.0))
			_quad("ramp", _ap(k, u0, -0.012), _ap(k, u1, -0.012), _ap(k + 1, u1, -0.012), _ap(k + 1, u0, -0.012), Vector3.UP, col)
		_solid(_ap(k, 1.0, -0.012), _ap(k, -1.0, -0.012), _ap(k + 1, -1.0, -0.012), _ap(k + 1, 1.0, -0.012))
		for s: float in [1.0, -1.0]: # mép tấm
			var n := (_ap(k, s) - _ap(k, 0.0)).normalized()
			_quad("ramp", _ap(k, s, -0.9), _ap(k + 1, s, -0.9), _ap(k + 1, s, -0.012), _ap(k, s, -0.012), n, Color("7f7b6e").lerp(Color("4e5142"), wet))
		if float(_a[k][3]) < 1.7 and float(_a[k][3]) > -0.9: # gân chống trượt
			for m in 4:
				var t := m / 4.0
				var l := _ap(k, 0.94, 0.012).lerp(_ap(k + 1, 0.94, 0.012), t)
				var r := _ap(k, -0.94, 0.012).lerp(_ap(k + 1, -0.94, 0.012), t)
				var e := (_ap(k + 1, 0.0) - _ap(k, 0.0)).normalized() * 0.09
				_quad("ramp", l, r, r + e, l + e, Vector3.UP, Color("6d6a5d").lerp(Color("484b3d"), wet))
	# rào inox thấp giữa đường xuống và dải cây, cột neo ở dốc
	for q: Array in [[86, 1.0], [86, -1.0], [79, 1.0], [79, -1.0]]:
		var c := _ap(q[0], float(q[1]) * 0.9)
		_tube(c - Vector3.UP * 0.2, c + Vector3.UP * 0.55, 0.17, 0.17, Color("3b3d3c"), "trim", 9)
		_tube(c + Vector3.UP * 0.55, c + Vector3.UP * 0.68, 0.27, 0.24, Color("3b3d3c"), "trim", 9)
	_beacon(_ap(77, -1.22))


## Đèn dẫn hướng tròn sơn xanh trắng, lồng đỏ, chóp tam giác xanh (ảnh, cạnh mép dốc).
func _beacon(at: Vector3) -> void:
	_tube(at - Vector3.UP * 1.0, at + Vector3.UP * 0.5, 1.25, 1.1, Color("9d998c"), "ramp", 14)
	for k in 5:
		_tube(at + Vector3.UP * (0.5 + 0.8 * k), at + Vector3.UP * (1.3 + 0.8 * k), 0.62 - 0.03 * k, 0.59 - 0.03 * k, Color("2a8a55") if k % 2 == 0 else Color("f0efe9"), "trim", 14, false)
	var t := at + Vector3.UP * 4.5
	_tube(t, t + Vector3.UP * 0.12, 0.95, 0.95, Color("e9e7e0"), "trim", 14)
	for k in 10:
		var u := Vector3(cos(TAU * k / 10.0), 0, sin(TAU * k / 10.0)) * 0.88
		var v := Vector3(cos(TAU * (k + 1) / 10.0), 0, sin(TAU * (k + 1) / 10.0)) * 0.88
		_strut(t + u, t + u + Vector3.UP * 0.95, 0.04, Color("c23a30"))
		for h: float in [0.5, 0.95]:
			_strut(t + u + Vector3.UP * h, t + v + Vector3.UP * h, 0.04, Color("c23a30"))
	_tube(t, t + Vector3.UP * 1.7, 0.06, 0.05, Color("d9dadb"), "trim", 7)
	for f: float in [0.0, PI / 2.0]:
		var x := Vector3(cos(f), 0, sin(f)) * 0.55
		for s: float in [1.0, -1.0]:
			_tri("trim", t - x + Vector3.UP * 1.4, t + x + Vector3.UP * 1.4, t + Vector3.UP * 2.4, x.cross(Vector3.UP).normalized() * s, Color("2a8a55"))
	_tube(t + Vector3.UP * 2.4, t + Vector3.UP * 2.62, 0.09, 0.07, Color("9dffb0"), "bulb", 8)
	_hit_ring(Vector2(at.x, at.z), 0.7, at.y - 1.0, at.y + 3.0)


# ---------- bãi xe khách ----------

func _lot() -> void:
	var ring := []
	for p: Array in site.lot:
		ring.append([minf(float(p[0]), _line_at(_w, float(p[1])).x - 3.3), p[1]])
	_pave("slab", [ring], _y - 0.035, Color("8f8a7c"), 0.7)
	# nhà mái xanh lá cạnh bãi (footprint OSM way 1189108643), quán lợp tôn đỏ sát chân núi
	_shop_house(Vector2(-6929.6, -14289.0), Vector2(1, 0), 10.0, 7.0, 3.3, Color("dcd7c6"), ROOF_GREEN, "CĂNG TIN BẾN PHÀ")
	_shop_house(Vector2(-6950.0, -14266.6), Vector2(0, 1), 7.0, 5.0, 2.9, Color("c9bfa8"), SHEET_RED, "NƯỚC MÍA - TRÀ ĐÁ")
	_board(Vector2(-6919.2, -14300.5), Vector2(1, 0), 2.6, 1.5, "NỘI QUY BẾN", 6)
	for q: Vector2 in [Vector2(-6934.4, -14297.0), Vector2(-6941.8, -14292.4)]:
		_bin(q)
	for k in 8: # rào trắng giữa bãi và bờ nước
		var a := Vector2(-6936.0 - 2.4 * k, -14301.6)
		var b := a - Vector2(2.3, 0)
		_white_fence(a, b, _y)


func _white_fence(a: Vector2, b: Vector2, y: float) -> void:
	for h: float in [0.35, 0.95]:
		_strut(_v(a, y + h), _v(b, y + h), 0.06, LIP)
	var n := maxi(2, int(a.distance_to(b) / 0.3))
	for k in n + 1:
		_strut(_v(a.lerp(b, float(k) / n), y), _v(a.lerp(b, float(k) / n), y + 1.05), 0.035 if k % n else 0.09, LIP)
	_wall_hit(_v(a, y), _v(b, y), 1.1)


## Nhà một tầng mái tôn hai dốc, mặt tiền quay về phía +v của trục d (bên phải theo hướng d trong mặt bằng Godot).
func _shop_house(c: Vector2, d: Vector2, L: float, W: float, h: float, wall: Color, roof: Color, title: String, y0 := INF) -> void:
	var y := _y - 0.03 if y0 == INF else y0
	_o = c - d * L * 0.5 - d.orthogonal() * W * 0.5
	_u = d
	_n = d.orthogonal()
	_box("wall", 0, L, 0, W, y - 1.0, y + h, wall, true)
	_box("trim", -0.03, L + 0.03, -0.03, W + 0.03, y - 1.0, y + 0.35, wall.darkened(0.4))
	_ridge_roof("sheet", -0.5, L + 0.5, -1.2, W + 0.5, y + h, 1.1, roof, false, false, wall)
	var m := maxi(2, int(L / 3.0))
	for k in m:
		var s := L * (k + 0.5) / m
		if k % 2 == 0:
			_door(_p(s, 0.0), _u, -_n, y, 1.7, 2.3, Color("4d6b7a"))
		else:
			_window(_p(s, 0.0), _u, -_n, y + 0.95, 1.7, 1.25, 3, Color("4d6b7a"))
	_box("trim", L * 0.12, L * 0.88, -0.1, -0.04, y + h - 0.72, y + h - 0.14, BANNER)
	_label(title, _q(L * 0.5, -0.12, y + h - 0.43), -_d3(_n), 0.34, L * 0.7, Color("f6f5ef"), 160.0, 6)
	for s: float in [0.2, L - 0.2]:
		_tube(_q(s, -1.05, y), _q(s, -1.05, y + h + 0.05), 0.045, 0.045, Color("8d9498"), "trim", 7, false)


# ---------- nhà chờ mái vòm ----------

func _hall() -> void:
	_u = HALL_D
	_n = Vector2(HALL_D.y, -HALL_D.x) # phía cầu tàu
	_o = HALL_C - _u * HALL_L * 0.5 - _n * HALL_W * 0.5
	var L := HALL_L
	var W := HALL_W
	var f := 2.28
	_box("slab", -1.3, L + 1.3, -1.5, W + 1.2, 0.6, f - 0.12, Color("a19d90"), true)
	_box("slab", -0.5, L + 0.5, -0.6, W + 0.5, f - 0.3, f, Color("bdb8ab"), true)
	for i in 17: # mạch sàn
		_box("paint", L * i / 16.0 - 0.012, L * i / 16.0 + 0.012, -0.55, W + 0.45, f, f + 0.004, Color("8f8b80"))
	var bays := 6
	var bw := L / bays
	var rise := func(t: float) -> float: # vòm tròn thấp: cao 2,1 m ở giữa
		return f + 4.0 + 2.1 * (1.0 - pow(absf(t - W * 0.5) / (W * 0.5 + 1.1), 2.0))
	var steel := Color("dfe3e4")
	for i in bays + 1:
		var s := clampf(bw * i, 0.2, L - 0.2)
		for t: float in [0.0, W]:
			var c := _p(s, t)
			_tube(_v(c, f), _v(c, f + 0.45), 0.27, 0.27, Color("7fa9b8"), "trim", 14, false)
			_tube(_v(c, f + 0.45), _v(c, f + 4.35), 0.19, 0.19, Color("f0efe9"), "trim", 14, false)
			_tube(_v(c, f + 4.25), _v(c, f + 4.4), 0.26, 0.26, Color("f0efe9"), "trim", 14)
			_hit_ring(c, 0.22, f, f + 3.0)
		var prev := -1.0
		for k in range(1, 13): # giàn cong: thanh trên, thanh dưới, thanh xiên
			var t := lerpf(-1.0, W + 1.0, k / 12.0)
			_strut(_q(s, prev, rise.call(prev) - 0.06), _q(s, t, rise.call(t) - 0.06), 0.08, steel)
			var lo0 := maxf(f + 4.2, float(rise.call(prev)) - 0.62)
			var lo1 := maxf(f + 4.2, float(rise.call(t)) - 0.62)
			_strut(_q(s, prev, lo0), _q(s, t, lo1), 0.07, steel)
			_strut(_q(s, prev, lo0), _q(s, t, float(rise.call(t)) - 0.06), 0.045, steel)
			prev = t
		_strut(_q(s, 0.0, f + 4.3), _q(s, W, f + 4.3), 0.05, steel)
	for k in 9: # xà gồ
		var t := lerpf(-0.8, W + 0.8, k / 8.0)
		_strut(_q(-0.9, t, float(rise.call(t)) - 0.04), _q(L + 0.9, t, float(rise.call(t)) - 0.04), 0.06, steel.darkened(0.1))
	# tôn: ngoài xanh lá, một dải sáng trên nóc như ảnh vệ tinh, trong xám
	var last := -1.15
	for k in range(1, 19):
		var t := lerpf(-1.15, W + 1.15, k / 18.0)
		var ya: float = rise.call(last)
		var yb: float = rise.call(t)
		var n := (_d3(_n) * (ya - yb) + Vector3.UP * (t - last)).normalized()
		_quad("sheet", _q(-1.2, last, ya + 0.05), _q(L + 1.2, last, ya + 0.05), _q(L + 1.2, t, yb + 0.05), _q(-1.2, t, yb + 0.05), n, ROOF_GREEN.lightened(0.35) if k == 8 else ROOF_GREEN)
		_quad("sheet", _q(-1.2, last, ya), _q(L + 1.2, last, ya), _q(L + 1.2, t, yb), _q(-1.2, t, yb), -n, Color("aab0b2"))
		for e: Array in [[-1.2, -1.0], [L + 1.2, 1.0]]:
			_quad("sheet", _q(e[0], last, ya - 0.3), _q(e[0], t, yb - 0.3), _q(e[0], t, yb + 0.05), _q(e[0], last, ya + 0.05), _d3(_u) * float(e[1]), ROOF_GREEN.darkened(0.1))
			_quad("sheet", _q(e[0], last, ya - 0.3), _q(e[0], t, yb - 0.3), _q(e[0], t, yb + 0.05), _q(e[0], last, ya + 0.05), _d3(_u) * -float(e[1]), Color("aab0b2"))
		last = t
	# băng rôn: mặt quay ra đường xuống phà và hai đầu hồi
	for e: Array in [[-1.27, -1.0], [L + 1.27, 1.0]]:
		var s := float(e[0])
		var mid := s - 0.03 * float(e[1]) # dựng theo cạnh dài: hộp mỏng dựng theo cạnh 5 cm bị lệch hướng do làm tròn số
		_bar("trim", _q(mid, 0.6, f + 3.35), _q(mid, W - 0.6, f + 3.35), 0.05, 1.1, BANNER)
		_label("PHÀ TUẦN CHÂU - CÁT BÀ", _q(s + 0.03 * float(e[1]), W * 0.5, f + 4.14), _d3(_u) * float(e[1]), 0.42, 9.6, Color("ffe9a0"), 420.0, 9)
		_label("KÍNH CHÀO QUÝ KHÁCH", _q(s + 0.03 * float(e[1]), W * 0.5, f + 3.62), _d3(_u) * float(e[1]), 0.36, 9.6, Color("f6f5ef"), 420.0, 8)
	var words := ["XẾP HÀNG MUA VÉ", "BẾN PHÀ GIA LUẬN", "KHÁCH ĐI BỘ LÊN PHÀ TRƯỚC", "GIỮ GÌN VỆ SINH CHUNG", "MẶC ÁO PHAO KHI ĐI TÀU", "WELCOME TO CAT BA"]
	for i in bays:
		_box("trim", bw * i + 0.5, bw * (i + 1) - 0.5, -0.34, -0.28, f + 3.55, f + 4.15, BANNER if i % 2 else Color("b5271f"))
		_label(words[i], _q(bw * (i + 0.5), -0.37, f + 3.85), -_d3(_n), 0.27, bw * 0.72, Color("f6f5ef"), 200.0, 5)
	# lan can trắng phía sân, chừa ba lối; quầy hàng phía cầu tàu
	for i in bays:
		if i in [0, 2, 5]:
			continue
		_white_rail(_p(bw * i + 0.3, 0.0), _p(bw * (i + 1) - 0.3, 0.0), f)
	_white_rail(_p(0.0, 0.4), _p(0.0, W * 0.32), f)
	_white_rail(_p(0.0, W * 0.68), _p(0.0, W - 0.4), f)
	for i in 5:
		_counter_shop(bw * i + 0.35, bw * (i + 1) - 0.35, W - 2.7, W - 0.35, f, i)
	# ghế thép sơn trắng bốn chỗ, sáu hàng
	for r in 2:
		for k in 8:
			_slat_seat(_p(4.4 + 3.4 * k, 2.4 + 2.9 * r), f)
	# đèn ống, quạt, loa
	for i in bays:
		for t: float in [3.0, 9.0]:
			_box("bulb", bw * (i + 0.5) - 0.6, bw * (i + 0.5) + 0.6, t - 0.06, t + 0.06, f + 4.16, f + 4.22, Color("fff2d2"))
	for i in [1, 3, 5]:
		var l := OmniLight3D.new()
		l.position = _q(bw * i, W * 0.45, f + 3.4)
		l.light_color = Color("ffe9c4")
		l.omni_range = 13.0
		l.omni_attenuation = 0.9
		_register(l)
	# nối sang cầu tàu: dốc bê tông 0,3 m
	var a := _wh(14390.6, -3.5)
	for s in 2:
		_quad("slab", _v(a + Vector2(0, 0), _y), _v(a + Vector2(0, -4.8), _y), _v(a + Vector2(-2.6, -4.8), 2.13), _v(a + Vector2(-2.6, 0), 2.13), Vector3.UP, Color("a9a598"))
	_solid(_v(a, _y), _v(a + Vector2(0, -4.8), _y), _v(a + Vector2(-2.6, -4.8), 2.13), _v(a + Vector2(-2.6, 0), 2.13))
	_pave("slab", [[[-6920.9, 14372.0], [-6912.7, 14372.0], [-6912.4, 14416.0], [-6917.6, 14421.0], [-6922.6, 14405.6], [-6921.0, 14392.0]]], 2.12, Color("a19c8f"), 0.9)


func _white_rail(a: Vector2, b: Vector2, y: float) -> void:
	for h: float in [0.35, 0.65, 0.98]:
		_strut(_v(a, y + h), _v(b, y + h), 0.045, Color("eeeee9"))
	var n := maxi(1, roundi(a.distance_to(b) / 1.3))
	for k in n + 1:
		_tube(_v(a.lerp(b, float(k) / n), y), _v(a.lerp(b, float(k) / n), y + 1.0), 0.03, 0.03, Color("eeeee9"), "trim", 6, false)
	_wall_hit(_v(a, y), _v(b, y), 1.0)


func _slat_seat(c: Vector2, y: float) -> void:
	var white := Color("eceeed")
	_block("steel", c, _u, 2.5, 0.06, y + 0.34, y + 0.40, Color("8b9194"))
	for m in 4:
		var p := c + _u * (-0.93 + 0.62 * m)
		for q in 4:
			_block("steel", p - _n * (0.2 - 0.12 * q), _u, 0.54, 0.08, y + 0.41, y + 0.435, white)
		for q in 4:
			_block("steel", p + _n * (0.24 + 0.02 * q), _u, 0.54, 0.03, y + 0.52 + 0.11 * q, y + 0.60 + 0.11 * q, white)
	for s: float in [-1.0, 1.0]:
		_block("steel", c + _u * s, _n, 0.5, 0.05, y, y + 0.36, Color("8b9194"))
	_wall_hit(_v(c - _u * 1.2, y), _v(c + _u * 1.2, y), 0.85)


## Quầy trong nhà chờ: vách tôn, cửa cuốn xanh, biển vàng, tủ kính, kệ hàng.
func _counter_shop(s0: float, s1: float, t0: float, t1: float, f: float, k: int) -> void:
	var shut := [Color("3f8f6a"), Color("3f74b5")][k % 2] as Color
	_box("wall", s0, s1, t0 + 0.9, t1, f, f + 2.7, Color("e6e3d8"), true)
	_box("trim", s0 + 0.15, s1 - 0.15, t0 + 0.85, t0 + 0.9, f + (0.9 if k != 3 else 0.0), f + 2.15, Color("4b3f33") if k != 3 else shut)
	if k == 3:
		for m in 9:
			_box("trim", s0 + 0.15, s1 - 0.15, t0 + 0.82, t0 + 0.85, f + 0.22 * m, f + 0.22 * m + 0.03, shut.darkened(0.2))
	_box("trim", s0, s1, t0 + 0.78, t0 + 0.9, f + 2.15, f + 2.7, Color("e8c22e"))
	_label(["TẠP HÓA - NƯỚC GIẢI KHÁT", "ĐẶC SẢN CÁT BÀ", "PHỞ - BÚN - MÌ TÔM", "GỬI HÀNG THEO PHÀ", "CÀ PHÊ - TRÀ ĐÁ"][k], _q((s0 + s1) * 0.5, t0 + 0.74, f + 2.42), -_d3(_n), 0.26, (s1 - s0) * 0.9, Color("b5271f"), 90.0, 6)
	if k == 3:
		return
	_box("trim", s0 + 0.2, s1 - 0.2, t0 + 0.25, t0 + 0.8, f, f + 0.85, shut, true)
	_box("trim", s0 + 0.15, s1 - 0.15, t0 + 0.2, t0 + 0.85, f + 0.85, f + 0.9, Color("d9d7cf"))
	for r in 3:
		for m in 12:
			var at := _q(s0 + 0.45 + (s1 - s0 - 0.9) * m / 11.0, t0 + 0.84, f + 1.0 + 0.36 * r)
			_box3("plain", at + Vector3(-0.1, 0, -0.04), at + Vector3(0.1, 0.26, 0.04), [Color("d94a3a"), Color("e8c23c"), Color("4a9a5a"), Color("e88a3a"), Color("dfe6ea"), Color("3f74b5")][(m * 5 + r * 3 + k) % 6])
	for m in 3:
		_stool(_q(s0 + 1.0 + 1.5 * m, t0 - 0.35, f), [RED, Color("2f6fb8"), RED][m])


# ---------- dãy nhà vàng, cổng chào ----------

func _office() -> void:
	# x -6917..-6912,6, z 14421,5..14449: nhà một tầng dài, mặt quay ra cầu tàu (đông)
	_u = Vector2(0, -1)
	_n = Vector2(1, 0)
	_o = Vector2(-6917.2, -14421.6)
	var L := 27.6
	var W := 3.9
	var y := _y + 0.1
	_box("ramp", -0.2, L + 0.2, -0.2, W + 0.75, -1.5, y, Color("9c988b"), true)
	_box("wall", 0, L, 0, W, y, y + 3.1, YELLOW, true)
	_box("wall", -0.05, L + 0.05, -0.05, W + 0.05, y, y + 0.55, PLINTH_RED)
	_box("trim", -0.06, L + 0.06, -0.06, W + 0.06, y + 2.92, y + 3.1, Color("f1ead2"))
	_ridge_roof("tile_red", -0.4, L + 0.4, -0.5, W + 0.55, y + 3.1, 1.35, TILE_RED, false, false, YELLOW)
	for k in 10: # trụ nổi
		_box("trim", L * k / 9.0 - 0.13, L * k / 9.0 + 0.13, W, W + 0.08, y + 0.55, y + 2.92, Color("f1ead2"))
	for k in 9:
		var s := L * (k + 0.5) / 9.0
		if k in [1, 4, 7]:
			_door(_p(s, W), _u, _n, y, 1.3, 2.3, Color("3f6f8a"))
		else:
			_window(_p(s, W), _u, _n, y + 0.95, 1.5, 1.35, 2, Color("3f6f8a"))
		_window(_p(s, 0.0), _u, -_n, y + 1.1, 1.2, 1.1, 2, Color("3f6f8a"))
	# diềm tam giác xanh giữa dãy với tên bến
	var c := L * 0.5
	_box("trim", c - 3.4, c + 3.4, W + 0.35, W + 0.62, y + 2.75, y + 3.5, TEAL)
	_tri("trim", _q(c - 3.6, W + 0.62, y + 3.5), _q(c + 3.6, W + 0.62, y + 3.5), _q(c, W + 0.62, y + 4.75), _d3(_n), TEAL)
	_tri("trim", _q(c - 3.6, W + 0.35, y + 3.5), _q(c + 3.6, W + 0.35, y + 3.5), _q(c, W + 0.35, y + 4.75), -_d3(_n), TEAL.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		_strut(_q(c + s * 3.6, W + 0.5, y + 3.52), _q(c, W + 0.5, y + 4.8), 0.16, Color("f1ead2"))
	_label("BẾN TÀU GIA LUẬN", _q(c, W + 0.65, y + 3.13), _d3(_n), 0.44, 6.2, Color("f8f3e2"), 260.0, 9)
	_label("TRẠM BIÊN PHÒNG", _q(L * 0.13, W + 0.12, y + 2.62), _d3(_n), 0.24, 3.4, Color("b5271f"), 90.0, 5)
	_label("PHÒNG BÁN VÉ TÀU", _q(L * 0.83, W + 0.12, y + 2.62), _d3(_n), 0.24, 3.4, Color("1b57a6"), 90.0, 5)
	for s: float in [2.0, 9.4, 18.4, 25.8]:
		_flag(_p(s, W + 0.5), y, 4.4, Vector2(0.35, 0.94), 1.1, Color("d0241c"), true)
	for s: float in [6.6, 12.0, 15.6, 21.4]: # chậu cây
		_plant(_p(s, W + 0.42), y, int(s))


## Cổng chào bắc qua cầu tàu: cột giàn thép trắng, bảng trắng chữ đỏ, băng đỏ, mỏ mái cong, cờ.
func _welcome() -> void:
	const Z := 14455.0
	var white := Color("eef0ef")
	var c := _line_at(_w, Z)
	_xf = _stand(c, Vector2(1, 0), _y)
	for s: float in [-1.0, 1.0]:
		var x0 := s * 3.72
		for q: Vector2 in [Vector2(-0.24, -0.24), Vector2(0.24, -0.24), Vector2(-0.24, 0.24), Vector2(0.24, 0.24)]:
			_strut(Vector3(x0 + q.x, -0.1, q.y), Vector3(x0 + q.x, 6.7, q.y), 0.07, white)
		for k in 11:
			var y := 0.6 * k
			var g := 1.0 if k % 2 else -1.0
			for e: float in [-0.24, 0.24]:
				_strut(Vector3(x0 - 0.24 * g, y, e), Vector3(x0 + 0.24 * g, y + 0.6, e), 0.035, white)
				_strut(Vector3(x0 + e, y, -0.24 * g), Vector3(x0 + e, y + 0.6, 0.24 * g), 0.035, white)
		_box3("wall", Vector3(x0 - 0.42, -0.6, -0.42), Vector3(x0 + 0.42, 0.3, 0.42), Color("b9b5a8"))
		_hit_ring(Vector2((_xf * Vector3(x0, 0, 0)).x, (_xf * Vector3(x0, 0, 0)).z), 0.34, 0.0, 3.5) if false else _wall_hit(Vector3(x0 - 0.3, 0, 0), Vector3(x0 + 0.3, 0, 0), 3.0)
	_box3("trim", Vector3(-4.3, 5.0, -0.16), Vector3(4.3, 6.75, 0.16), Color("f3f3ef"))
	_box3("trim", Vector3(-4.35, 4.92, -0.18), Vector3(4.35, 5.02, 0.18), Color("b5271f"))
	_box3("trim", Vector3(-4.35, 6.73, -0.18), Vector3(4.35, 6.83, 0.18), Color("b5271f"))
	_box3("plain", Vector3(-3.4, 4.25, -0.03), Vector3(3.4, 4.88, 0.03), Color("c4291f"))
	for g: float in [1.0, -1.0]:
		var n := Vector3(0, 0, g)
		_label("BẾN TÀU GIA LUẬN", Vector3(0, 6.38, 0.19 * g), n, 0.44, 8.0, Color("c4291f"), 420.0, 10)
		_label("KÍNH CHÀO QUÝ KHÁCH", Vector3(0, 5.86, 0.19 * g), n, 0.40, 8.0, Color("c4291f"), 420.0, 9)
		_label("WELCOME TO GIA LUAN WHARF", Vector3(0, 5.32, 0.19 * g), n, 0.32, 8.0, Color("1b57a6"), 300.0, 7)
		_label("CHẤP HÀNH NỘI QUY BẾN - MẶC ÁO PHAO KHI ĐI TÀU", Vector3(0, 4.56, 0.05 * g), n, 0.24, 6.4, Color("ffe9a0"), 160.0, 4)
	for s: float in [-1.0, 1.0]: # đầu mái cong đỏ
		var prev := Vector2(s * 3.4, 6.83)
		for k in range(1, 7):
			var t := k / 6.0
			var nx := Vector2(s * (3.4 + 1.9 * t), 6.83 + 0.95 * t * t)
			for z: float in [-0.22, 0.22]:
				_quad("trim", Vector3(prev.x, prev.y, z), Vector3(nx.x, nx.y, z), Vector3(nx.x, nx.y + 0.22 * (1.1 - t), z), Vector3(prev.x, prev.y + 0.24, z), Vector3(0, 0, signf(z)), Color("b5271f"))
			_quad("trim", Vector3(prev.x, prev.y + 0.24, -0.22), Vector3(nx.x, nx.y + 0.22 * (1.1 - t), -0.22), Vector3(nx.x, nx.y + 0.22 * (1.1 - t), 0.22), Vector3(prev.x, prev.y + 0.24, 0.22), Vector3.UP, Color("c4392f"))
			prev = nx
	_xf = Transform3D.IDENTITY
	var hues := [Color("2f6fb8"), Color("e8c23c"), Color("d0241c"), Color("2f8a5a"), Color("d8568a"), Color("e88a3a")]
	for k in 6:
		var p := c + Vector2(-3.6 + 1.44 * k, 0)
		if k == 2:
			_flag(p, _y + 6.8, 2.6, Vector2(0.9, 0.43), 1.5, Color("d0241c"), true)
		else:
			_flag(p, _y + 6.8, 1.9, Vector2(0.9, 0.43), 1.0, hues[k])


# ---------- quầy vé, biển, quán ----------

func _booths() -> void:
	# Quầy vé vuông 2,6 m: chân ốp vân gỗ, diềm tím xanh
	_xf = _stand(Vector2(-6917.6, -14398.6), Vector2(0, 1), 2.12)
	_box3("wood", Vector3(-1.3, 0, -1.3), Vector3(1.3, 1.05, 1.3), Color("a9764a"), true)
	_box3("glass", Vector3(-1.26, 1.05, -1.26), Vector3(1.26, 2.1, 1.26), Color("33444c"), true)
	for q: Vector2 in [Vector2(-1.27, -1.27), Vector2(1.27, -1.27), Vector2(-1.27, 1.27), Vector2(1.27, 1.27), Vector2(0, -1.27), Vector2(0, 1.27), Vector2(-1.27, 0), Vector2(1.27, 0)]:
		_box3("trim", Vector3(q.x - 0.05, 1.05, q.y - 0.05), Vector3(q.x + 0.05, 2.1, q.y + 0.05), Color("e9e8e3"))
	_box3("trim", Vector3(-1.55, 2.1, -1.55), Vector3(1.55, 2.75, 1.55), Color("5a3f98"))
	_box3("trim", Vector3(-1.58, 2.62, -1.58), Vector3(1.58, 2.8, 1.58), Color("2f7fc4"))
	for n: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		_label("QUẦY BÁN VÉ", n * 1.58 + Vector3.UP * 2.47, n, 0.25, 2.8, Color("ffe36a"), 160.0, 6)
		_label("TICKET COUNTER", n * 1.58 + Vector3.UP * 2.22, n, 0.15, 2.6, Color("f6f5ef"), 110.0, 3)
	_xf = Transform3D.IDENTITY
	for k in 3: # rào inox xếp hàng
		_white_rail(Vector2(-6920.6, -14395.6 + 1.3 * k), Vector2(-6917.0, -14395.6 + 1.3 * k), 2.12)
	# chòi mái xanh nước biển (Esri: -6918, 14378)
	_shop_house(Vector2(-6917.2, -14378.6), Vector2(0, 1), 4.4, 3.8, 2.6, Color("e3e1d6"), SHEET_BLUE, "ĐIỀU HÀNH PHÀ", 2.12)
	var keep := _y
	_y = 2.02
	_board(Vector2(-6919.8, -14388.4), Vector2(-1, 0), 2.4, 1.6, "GIÁ VÉ QUA PHÀ", 7)
	_board(Vector2(-6919.9, -14369.6), Vector2(-1, 0), 2.0, 1.4, "GIỜ PHÀ CHẠY", 6)
	_stall(Vector2(-6914.6, -14408.6), Vector2(0, 1), Vector2(-1, 0), Color("2f74bd"), 1)
	_stall(Vector2(-6914.4, -14384.6), Vector2(0, 1), Vector2(-1, 0), Color("cf4433"), 4)
	_y = keep
	# biển P, biển lục giác, hộp cứu hỏa
	var p := Vector2(-6917.8, -14309.6)
	_sign_post(p, 3.0)
	_box3("trim", _v(p, _y + 2.2) + Vector3(-0.36, 0, 0.03), _v(p, _y + 2.95) + Vector3(0.36, 0, 0.08), Color("1f5fae"))
	_label("P", _v(p, _y + 2.6) + Vector3(0, 0, 0.1), Vector3.BACK, 0.6, 0.6, OFF, 160.0, 12)
	for q: Array in [[_wh(14250.0, 3.0), "BẾN PHÀ GIA LUẬN", "500 m"], [_wh(14322.0, -3.05), "PHÀ TUẦN CHÂU", "RẼ TRÁI"]]:
		var c: Vector2 = q[0]
		_sign_post(c, 3.2)
		_box3("trim", _v(c, _y + 2.3) + Vector3(-0.85, 0, 0.03), _v(c, _y + 3.2) + Vector3(0.85, 0, 0.08), Color("1f5fae"))
		_label(q[1], _v(c, _y + 2.95) + Vector3(0, 0, 0.1), Vector3.BACK, 0.24, 1.6, OFF, 110.0, 6)
		_label(q[2] if q[2] != "500 m" else "GIA LUAN FERRY", _v(c, _y + 2.55) + Vector3(0, 0, 0.1), Vector3.BACK, 0.2, 1.6, Color("ffe36a"), 110.0, 5)


# ---------- nhà sàn đỏ trên bãi lầy, hai nhà ven biển ----------

func _huts() -> void:
	# (-6993..-6984, 14335..14357): nhà nổi mái tôn đỏ gỉ cạnh đảo cây ngập mặn
	_xf = _stand(Vector2(-6988.6, -14346.0), Vector2(0.16, -0.987), 0.0)
	for i in 6:
		for z: float in [-3.4, 0.0, 3.4]:
			_tube(Vector3(-10.0 + 4.0 * i, -2.2, z), Vector3(-10.0 + 4.0 * i, 1.05, z), 0.13, 0.13, Color("6b5a48"), "wood", 7, false)
	_box3("wood", Vector3(-10.8, 1.0, -4.0), Vector3(10.8, 1.16, 4.0), Color("8a7057"), true)
	_box3("wood", Vector3(-7.4, 1.16, -2.4), Vector3(6.2, 3.35, 2.4), Color("9b7a57"), true)
	for k in 5:
		_box3("glass", Vector3(-6.4 + 2.6 * k, 1.95, -2.44), Vector3(-5.0 + 2.6 * k, 2.95, 2.44), Color("3a4a50"))
	for s: float in [-1.0, 1.0]:
		var m := Vector3(0, 2.6, s * 1.1).normalized()
		_quad("sheet", Vector3(-10.2, 3.25, s * 3.9), Vector3(9.4, 3.25, s * 3.9), Vector3(9.4, 4.75, 0), Vector3(-10.2, 4.75, 0), m, SHEET_RED if s > 0.0 else Color("b8693f"))
		_quad("sheet", Vector3(-10.2, 3.22, s * 3.9), Vector3(9.4, 3.22, s * 3.9), Vector3(9.4, 4.72, 0), Vector3(-10.2, 4.72, 0), -m, Color("8b8a84"))
		for k in 6:
			_strut(Vector3(-10.0 + 3.8 * k, 1.16, s * 3.7), Vector3(-10.0 + 3.8 * k, 3.3, s * 3.7), 0.1, Color("7a6248"))
		_tri("wood", Vector3(-7.4 if s < 0.0 else 6.2, 3.35, -2.4), Vector3(-7.4 if s < 0.0 else 6.2, 3.35, 2.4), Vector3(-7.4 if s < 0.0 else 6.2, 4.4, 0), Vector3(s, 0, 0), Color("9b7a57"))
	for k in 6:
		_buoy(Vector3(-8.6 + 3.2 * k, 1.75, 3.78), Vector3.BACK) if k % 2 == 0 else null
	_xf = Transform3D.IDENTITY


## Cột phát sóng trên núi phía tây nam bến (ảnh). Vị trí trên núi ESTIMATED.
func _mast_tower() -> void:
	var p := Vector2(-6985.0, -14150.0)
	var y := terrain.height_at(p.x, p.y) - 1.0
	var at := func(k: int, h: float) -> Vector3:
		var r := lerpf(1.5, 0.35, h / 34.0)
		return Vector3(p.x + r * cos(TAU * k / 3.0), y + h, p.y + r * sin(TAU * k / 3.0))
	for i in 17:
		for k in 3:
			var col := Color("c23a30") if (i / 3) % 2 == 0 else Color("eceae4")
			_strut(at.call(k, 2.0 * i), at.call(k, 2.0 * (i + 1)), 0.13, col)
			_strut(at.call(k, 2.0 * i), at.call(k + 1, 2.0 * (i + 1)), 0.06, col)
			_strut(at.call(k, 2.0 * (i + 1)), at.call(k + 1, 2.0 * (i + 1)), 0.06, col)
	for k in 3:
		var u := Vector3(cos(TAU * k / 3.0 + 0.5), 0, sin(TAU * k / 3.0 + 0.5))
		for h: float in [29.0, 32.0]:
			_tube(Vector3(p.x, y + h, p.y) + u * 0.8, Vector3(p.x, y + h + 1.9, p.y) + u * 0.8, 0.16, 0.16, Color("eeefec"), "trim", 6)
	_tube(Vector3(p.x, y + 34.0, p.y), Vector3(p.x, y + 38.0, p.y), 0.04, 0.02, Color("d9dadb"), "trim", 5)
	_tube(Vector3(p.x, y + 34.0, p.y), Vector3(p.x, y + 34.35, p.y), 0.16, 0.16, Color("ff5a3a"), "bulb", 8)


# ---------- phà hai đầu ----------

## Chỗ phà cập: điểm trên dốc có cao độ -0,12 m, trả về [tâm phà, hướng ra biển, cao độ chạm].
func _touch() -> Array:
	for k in range(20, _a.size()):
		if float(_a[k][3]) < -0.12:
			var d := (_g(_a[mini(k + 4, _a.size() - 1)]) - _g(_a[k - 4])).normalized()
			return [_g(_a[k]) + d * (23.0 + 7.3), d, -0.12]
	return []


## Phà hai đầu Tuần Châu - Gia Luận: vỏ trắng viền màu, boong xe thông suốt, hành lang khách tầng trên hai mạn, buồng lái trên cầu ngang, khung chữ A hai đầu
## treo cầu dẫn. Kiểu theo ảnh khách chụp (QN 3559, QN 3558). Dài 46 m, rộng 11 m: ESTIMATED.
func _roro(p: Vector2, d: Vector2, number: String, hue: Color, touch: float) -> void:
	_xf = _stand(p, d, -0.25)
	const D := 1.45
	const T := 5.1
	var white := Color("eef0ee")
	var rust := Color("7f5a48")
	_hull([[-23.0, 4.4, 3.8, D, 0.45], [-21.0, 5.2, 4.4, D, -0.35], [-17.5, 5.5, 5.0, D, -0.8], [17.5, 5.5, 5.0, D, -0.8], [21.0, 5.2, 4.4, D, -0.35], [23.0, 4.4, 3.8, D, 0.45]], white, rust, 0.42, "trim")
	var plan := [[-23.0, 4.4], [-21.0, 5.2], [-17.5, 5.5], [17.5, 5.5], [21.0, 5.2], [23.0, 4.4]]
	for i in plan.size() - 1:
		var a: Array = plan[i]
		var b: Array = plan[i + 1]
		_quad("tile", Vector3(a[0], D, -a[1]), Vector3(b[0], D, -b[1]), Vector3(b[0], D, b[1]), Vector3(a[0], D, a[1]), Vector3.UP, Color("6f5147"))
		for s: float in [-1.0, 1.0]: # dải sơn mạn, con chạch
			var u := Vector3(a[0], 0, s * (float(a[1]) + 0.03))
			var v := Vector3(b[0], 0, s * (float(b[1]) + 0.03))
			_quad("trim", u + Vector3.UP * (D - 0.42), v + Vector3.UP * (D - 0.42), v + Vector3.UP * (D - 0.12), u + Vector3.UP * (D - 0.12), Vector3(0, 0, s), hue)
			if i in [0, 1, 3, 4]: # be chắn sóng
				var h := Vector3.UP * (D + 0.95)
				var g := Vector3.UP * D
				_quad("trim", u + g, v + g, v + h, u + h, Vector3(0, 0, s), white)
				_quad("trim", u + g, v + g, v + h, u + h, Vector3(0, 0, -s), white.darkened(0.06))
				_strut(u + h, v + h, 0.09, hue)
				_wall_hit(u + g, v + g, 1.1)
	_solid(Vector3(-23.0, D, -4.6), Vector3(23.0, D, -4.6), Vector3(23.0, D, 4.6), Vector3(-23.0, D, 4.6))
	for k in 62: # gân chống trượt
		var x := -22.4 + 0.735 * k
		_quad("tile", Vector3(x - 0.04, D + 0.015, -3.9), Vector3(x + 0.04, D + 0.015, -3.9), Vector3(x + 0.04, D + 0.015, 3.9), Vector3(x - 0.04, D + 0.015, 3.9), Vector3.UP, Color("8a6a5c"))
	for k in 11:
		_box3("paint", Vector3(-20.5 + 3.8 * k, D, -0.06), Vector3(-18.6 + 3.8 * k, D + 0.02, 0.06), Color("e0b62e"))
	for s: float in [-1.0, 1.0]:
		var bx := func(m: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, col: Color, hard := false) -> void:
			_box3(m, Vector3(x0, y0, minf(z0 * s, z1 * s)), Vector3(x1, y1, maxf(z0 * s, z1 * s)), col, hard)
		# khoang mạn boong chính: vách trắng, cửa, cửa sổ tròn, ghế
		bx.call("trim", -13.0, 13.0, 3.95, 5.5, D, T, white, true)
		for k in 7:
			var x := -11.4 + 3.8 * k
			bx.call("glass", x - 0.55, x + 0.55, 5.49, 5.53, D + 1.55, D + 2.45, Color("26343b"))
			bx.call("trim", x - 0.42, x + 0.42, 3.92, 3.96, D + 0.05, D + 2.0, hue if k % 2 else Color("c9cdcb"))
		bx.call("trim", -13.05, 13.05, 3.9, 5.55, T - 0.5, T - 0.25, hue)
		# tầng trên: hành lang khách có mái, ghế, lan can
		bx.call("trim", -14.5, 14.5, 3.6, 5.6, T, T + 0.12, Color("c9cdcb"), true)
		bx.call("trim", -13.2, 13.2, 3.5, 5.7, T + 2.35, T + 2.45, white)
		bx.call("trim", -13.3, 13.3, 5.62, 5.72, T + 2.2, T + 2.5, hue)
		for k in 9:
			_strut(Vector3(-13.0 + 3.25 * k, T + 0.1, s * 5.5), Vector3(-13.0 + 3.25 * k, T + 2.4, s * 5.5), 0.08, white)
			_strut(Vector3(-13.0 + 3.25 * k, T + 0.1, s * 3.7), Vector3(-13.0 + 3.25 * k, T + 2.4, s * 3.7), 0.08, white)
		_white_rail3(Vector3(-14.4, T + 0.12, s * 5.55), Vector3(14.4, T + 0.12, s * 5.55), hue)
		_white_rail3(Vector3(-14.4, T + 0.12, s * 3.66), Vector3(-3.0, T + 0.12, s * 3.66), hue)
		_white_rail3(Vector3(3.0, T + 0.12, s * 3.66), Vector3(14.4, T + 0.12, s * 3.66), hue)
		for k in 9:
			var x := -11.9 + 2.95 * k
			bx.call("trim", x - 1.0, x + 1.0, 4.95, 5.35, T + 0.5, T + 0.56, Color("2f6fb8"))
			bx.call("trim", x - 1.0, x + 1.0, 5.3, 5.38, T + 0.56, T + 1.0, Color("2f6fb8"))
		# cầu thang từ boong xe lên tầng trên
		var a := Vector3(s * 18.6, D, s * 4.55)
		var b := Vector3(s * 14.5, T + 0.12, s * 4.55)
		for k in 16:
			var c := a.lerp(b, (k + 0.5) / 16.0)
			_box3("trim", c + Vector3(-0.15, -0.03, -0.42), c + Vector3(0.15, 0.02, 0.42), Color("aeb5b6"))
		for z: float in [-0.44, 0.44]:
			_strut(a + Vector3(0, 0, z), b + Vector3(0, 0, z), 0.11, white)
			_strut(a + Vector3(0, 0.95, z), b + Vector3(0, 0.95, z), 0.05, white)
		_solid(a + Vector3(0, 0, -0.44), a + Vector3(0, 0, 0.44), b + Vector3(0, 0, 0.44), b + Vector3(0, 0, -0.44))
		for x: float in [-9.0, -3.0, 3.0, 9.0]:
			_buoy(Vector3(x, T + 0.72, s * 5.62), Vector3(0, 0, s))
		_label("TUẦN CHÂU - GIA LUẬN", Vector3(0, T - 1.0, s * 5.53), Vector3(0, 0, s), 0.62, 11.0, hue, 600.0, 10)
		_label(number, Vector3(-18.6, D - 0.62, s * 5.5), Vector3(0, 0, s), 0.5, 3.0, Color("22282c"), 400.0, 8)
		for k in 8:
			_tire(Vector3(-15.0 + 4.3 * k, 0.75, s * 5.46), Vector3(0, 0, s), 0.42)
	# cầu ngang và buồng lái
	_box3("trim", Vector3(-3.0, T, -3.7), Vector3(3.0, T + 0.14, 3.7), Color("c9cdcb"), true)
	_box3("trim", Vector3(-3.0, T - 0.3, -3.95), Vector3(3.0, T, 3.95), white)
	_box3("trim", Vector3(-2.3, T + 0.14, -2.6), Vector3(2.3, T + 2.6, 2.6), white, true)
	_box3("trim", Vector3(-3.1, T + 2.6, -3.4), Vector3(3.1, T + 2.76, 3.4), Color("c9cdcb"))
	_box3("trim", Vector3(-1.9, T + 2.76, -2.2), Vector3(1.9, T + 3.7, 2.2), white)
	_box3("glass", Vector3(-1.95, T + 3.7, -2.25), Vector3(1.95, T + 4.65, 2.25), Color("1f2c33"))
	for x: float in [-1.95, 0.0, 1.95]:
		for z: float in [-2.25, -0.75, 0.75, 2.25]:
			_box3("trim", Vector3(x - 0.05, T + 3.7, z - 0.05), Vector3(x + 0.05, T + 4.65, z + 0.05), white)
	_box3("trim", Vector3(-2.4, T + 4.65, -2.7), Vector3(2.4, T + 4.85, 2.7), hue)
	for e: float in [-1.0, 1.0]:
		_label(number, Vector3(e * 2.34, T + 1.9, 0), Vector3(e, 0, 0), 0.72, 4.4, Color("22282c"), 500.0, 11)
		_label("GIA LUẬN", Vector3(e * 3.03, T - 0.15, 0), Vector3(e, 0, 0), 0.26, 3.0, hue, 200.0, 5)
	_tube(Vector3(0, T + 4.8, 0), Vector3(0, T + 8.0, 0), 0.08, 0.04, white, "trim", 8)
	_strut(Vector3(0, T + 6.4, -0.9), Vector3(0, T + 6.4, 0.9), 0.06, white)
	_box3("trim", Vector3(-0.1, T + 5.7, -0.7), Vector3(0.1, T + 5.85, 0.7), Color("d9dcdc"))
	_quad("plain", Vector3(-0.05, T + 7.9, 0), Vector3(-1.45, T + 7.82, 0.15), Vector3(-1.45, T + 6.95, 0.15), Vector3(-0.05, T + 7.0, 0), Vector3(0, 0, 1), Color("d0241c"))
	for z: float in [-3.2, 3.2]:
		_tube(Vector3(-2.4, T + 2.4, z), Vector3(-2.5, T + 4.3, z), 0.22, 0.20, Color("2c3033"), "trim", 10)
	for k in 4:
		for z: float in [-1.9, 1.9]:
			_box3("bulb", Vector3(-2.4 + 1.5 * k, T - 0.36, z - 0.08), Vector3(-1.6 + 1.5 * k, T - 0.3, z + 0.08), Color("fff2d2"))
	# khung chữ A và cầu dẫn hai đầu
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			_strut(Vector3(e * 20.9, D, s * 4.7), Vector3(e * 19.8, D + 5.6, s * 4.1), 0.30, white)
			_strut(Vector3(e * 17.9, D, s * 4.9), Vector3(e * 19.8, D + 5.6, s * 4.1), 0.22, white)
			_wall_hit(Vector3(e * 20.7, D, s * 4.9), Vector3(e * 20.7, D, s * 4.45), 2.5)
		_strut(Vector3(e * 19.8, D + 5.6, -4.3), Vector3(e * 19.8, D + 5.6, 4.3), 0.30, white)
		_strut(Vector3(e * 20.0, D + 4.7, -4.2), Vector3(e * 20.0, D + 4.7, 4.2), 0.16, white)
		_box3("trim", Vector3(e * 20.05 - 0.05, D + 4.8, -1.7), Vector3(e * 20.05 + 0.05, D + 5.45, 1.7), hue)
		_label(number, Vector3(e * 20.13, D + 5.12, 0), Vector3(e, 0, 0), 0.46, 3.0, Color("f6f5ef"), 400.0, 9)
		var hinge := Vector3(e * 23.0, D, 0)
		var down := e < 0.0 and touch < INF
		const G := 7.6
		var lift := (touch + 0.25 + 0.06 - D) if down else G * sin(deg_to_rad(52.0))
		var tip := hinge + Vector3(e * sqrt(G * G - lift * lift), lift, 0)
		var along := (tip - hinge).normalized()
		var up := Vector3(-along.y * e, absf(along.x), 0).normalized()
		for m in 2:
			var o := up * (-0.24 * m)
			_quad("tile" if m == 0 else "trim", hinge + o + Vector3(0, 0, -3.6), tip + o * 0.3 + Vector3(0, 0, -3.6), tip + o * 0.3 + Vector3(0, 0, 3.6), hinge + o + Vector3(0, 0, 3.6), up if m == 0 else -up, Color("8a5f48") if m == 0 else Color("6d4a3a"))
		for z: float in [-3.6, 3.6]:
			_strut(hinge + up * 0.1 + Vector3(0, 0, z), tip + up * 0.08 + Vector3(0, 0, z), 0.16, Color("7a4f3c"))
			_strut(Vector3(e * 19.8, D + 5.5, z * 1.12), hinge.lerp(tip, 0.85) + Vector3(0, 0.1, z), 0.05, Color("2b2d2f"))
		for k in 14:
			var c := hinge.lerp(tip, (k + 0.6) / 14.4) + up * 0.02
			_strut(c + Vector3(0, 0, -3.4), c + Vector3(0, 0, 3.4), 0.05, Color("a77d66"))
		_solid(hinge + Vector3(0, 0, -3.6), tip + Vector3(0, 0, -3.6), tip + Vector3(0, 0, 3.6), hinge + Vector3(0, 0, 3.6))
		if not down:
			_wall_hit(hinge + Vector3(0, 0, -4.4), hinge + Vector3(0, 0, 4.4), 2.0)
	_xf = Transform3D.IDENTITY


func _white_rail3(a: Vector3, b: Vector3, hue: Color) -> void:
	for h: float in [0.35, 0.68]:
		_strut(a + Vector3.UP * h, b + Vector3.UP * h, 0.04, Color("eef0ee"))
	_strut(a + Vector3.UP, b + Vector3.UP, 0.06, hue)
	var n := maxi(1, roundi(a.distance_to(b) / 1.6))
	for k in n + 1:
		_strut(a.lerp(b, float(k) / n), a.lerp(b, float(k) / n) + Vector3.UP, 0.045, Color("eef0ee"))
	_wall_hit(a, b, 1.0)


# ---------- cột đèn, dây ----------

func _poles() -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	var spots := []
	for z: float in [14246.0, 14280.0, 14328.0, 14362.0, 14406.0]:
		spots.append([_wh(z, 3.2 if z < 14300.0 else -3.25), 1.0 if z > 14300.0 else -1.0])
	for z: float in [14464.0, 14496.0, 14524.0]:
		spots.append([_wh(z, -3.2), 1.0])
	for q: Array in spots:
		var p: Vector2 = q[0]
		var s: float = q[1]
		_tube(_v(p, _y - 0.3), _v(p, _y + 7.6), 0.15, 0.09, Color("aaa79d"), "wall", 10, false)
		_strut(_v(p, _y + 7.2), _v(p + Vector2(s * 1.5, 0), _y + 7.9), 0.07, Color("9aa0a4"))
		var c := _v(p + Vector2(s * 1.8, 0), _y + 7.92)
		_box3("trim", c + Vector3(-0.4, -0.02, -0.14), c + Vector3(0.4, 0.09, 0.14), Color("d3d6d8"))
		_box3("bulb", c + Vector3(-0.33, -0.06, -0.10), c + Vector3(0.33, -0.02, 0.10), Color("ffe7bd"))
		_wall_hit(_v(p - Vector2(0.12, 0), _y), _v(p + Vector2(0.12, 0), _y), 3.0)
		var l := OmniLight3D.new()
		l.position = c - Vector3.UP * 0.9
		l.light_color = Color("ffdca6")
		l.omni_range = 21.0
		l.omni_attenuation = 0.85
		_register(l)
	for i in range(1, spots.size()):
		for e: float in [0.0, 0.35]:
			var a := _v(spots[i - 1][0], _y + 7.5 - e)
			var b := _v(spots[i][0], _y + 7.5 - e)
			_hang(a, b, a.distance_to(b) * 0.02, 0.03, Color("232527"))
	for k: int in [26, 40, 54, 68]: # đèn dọc đường xuống phà
		var at := _ap(k, 1.12 if k < 60 else -1.12)
		var y := maxf(terrain.height_at(at.x, at.z), at.y - 0.4)
		var foot := Vector3(at.x, y, at.z)
		var into := (_ap(k, 0.0) - at) * Vector3(1, 0, 1)
		into = into.normalized()
		_tube(foot - Vector3.UP * 0.4, foot + Vector3.UP * 6.2, 0.07, 0.05, Color("9aa0a4"), "trim", 8, false)
		_strut(foot + Vector3.UP * 6.2, foot + Vector3.UP * 6.5 + into * 0.9, 0.05, Color("9aa0a4"))
		_box3("bulb", foot + Vector3.UP * 6.46 + into * 1.05 - Vector3(0.18, 0.03, 0.18), foot + Vector3.UP * 6.5 + into * 1.05 + Vector3(0.18, 0.03, 0.18), Color("eaf2ff"))
		_quad("glass", foot + Vector3(-0.4, 6.75, -0.3), foot + Vector3(0.4, 6.75, -0.3), foot + Vector3(0.4, 6.95, 0.3), foot + Vector3(-0.4, 6.95, 0.3), Vector3(0, 1, -0.3).normalized(), Color("1c2f52")) # tấm pin mặt trời
		var l := OmniLight3D.new()
		l.position = foot + Vector3.UP * 5.8 + into * 1.4
		l.light_color = Color("e8efff")
		l.omni_range = 17.0
		l.omni_attenuation = 0.9
		_register(l)
	_finish(_mats, "Poles", 1100.0, ["bulb"])


# ---------- thuyền ----------

func _boats() -> void:
	var yard := BoatModels.new()
	yard.setup()
	# [mẫu, x, z bắc, hướng mũi (đông, bắc)]: vị trí tàu trên ảnh vệ tinh 01/2026, kiểu tàu theo ảnh khách chụp
	for q: Array in [["mui_trang", -6921.6, 14548.4, -0.72, 0.69], ["mui_trang", -6903.0, 14550.6, 0.32, 0.95], ["ca_no", -6917.0, 14538.4, -0.45, 0.89], ["mui_xanh", -6896.4, 14527.4, 1.0, 0.03], ["mui_la", -6917.2, 14506.0, 0.0, 1.0], ["ca_no_do", -6916.8, 14491.6, 0.05, 1.0],
			["mui_la", -7120.0, 14502.0, 0.45, -0.89], ["thuyen_nan", -7112.0, 14473.0, 0.6, -0.8], ["thuyen_nan", -7140.0, 14486.0, 0.9, 0.3], ["mui_xanh", -7158.0, 14482.0, 1.0, 0.0], ["thuyen_nan", -7034.0, 14334.0, 0.1, 1.0],
			["thuyen_nan", -6966.0, 14470.5, 0.5, 0.86], ["thuyen_nan", -6937.0, 14466.0, 0.7, -0.7], ["ca_no", -6952.0, 14466.0, 0.9, 0.42], ["trang_la", -6858.0, 14585.0, -0.5, -0.86], ["go_nau", -7300.0, 14640.0, 0.9, 0.3]]:
		var n := yard.boat(q[0])
		n.transform = yard.berth(_g([q[1], q[2]]), Vector2(q[3], -float(q[4])))
		add_child(n)
	night_mats.append_array(yard.night_mats)
	yard.clear()
	yard.free()


# ---------- cây ----------

## Phi lao: thân mảnh, tán nhọn nhiều cụm lá kim rủ. lod 0 gần, 1 xa.
func _casuarina(lod: int, bark: Material, leaf: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_begin(["_"])
	_limb(Vector3(0, -0.3, 0), Vector3(0.12, 5.0, 0.05), 0.17, 0.11, Color("6b5a48"))
	_limb(Vector3(0.12, 5.0, 0.05), Vector3(0, 9.6, 0), 0.11, 0.03, Color("6b5a48"))
	_st["_"].index()
	mesh = _st["_"].commit()
	_st.erase("_")
	mesh.surface_set_material(0, bark)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lumps := [[Vector3(0.1, 3.6, 0), Vector3(1.55, 1.1, 1.5)], [Vector3(-0.3, 5.1, 0.2), Vector3(1.45, 1.25, 1.4)], [Vector3(0.25, 6.7, -0.1), Vector3(1.15, 1.25, 1.1)], [Vector3(0, 8.3, 0), Vector3(0.75, 1.2, 0.75)], [Vector3(0, 9.7, 0), Vector3(0.35, 0.9, 0.35)]]
	if lod == 1:
		lumps = [[Vector3(0, 4.6, 0), Vector3(1.7, 2.2, 1.7)], [Vector3(0, 8.0, 0), Vector3(1.0, 2.3, 1.0)]]
	for i in lumps.size():
		var b: Array = lumps[i]
		Vegetation.crown(st, b[0], (b[1] as Vector3) * 0.6, 3, 6 if lod == 0 else 5, 1.0, 11.0, 1.0)
		Vegetation.cards(st, b[0], b[1], 17 if lod == 0 else 5, 1.25 if lod == 0 else 2.4, 1.0, 11.0, 90 + i, 1.0)
	st.index()
	mesh = st.commit(mesh)
	mesh.surface_set_material(1, leaf)
	return mesh


func _green(leaf_mat: Material) -> void:
	var bark := Pbr.bark(false, Color("75604c"))
	var needle: ShaderMaterial = leaf_mat.duplicate()
	needle.set_shader_parameter("tint", Vector3(0.78, 0.86, 0.74))
	var tall := []
	var low := []
	var walls := PackedVector3Array()
	var plant := func(x: float, z: float, k: float) -> void:
		var p := Vector2(x, -z)
		var y := terrain.height_at(p.x, p.y)
		if y > 0.35:
			tall.append(_spin(p, y - 0.1, k))
	# dải cây giữa đường xuống phà và cầu tàu, hàng cây trên đảo, quanh bãi xe (tán thấy trên ảnh vệ tinh)
	for k in 13:
		plant.call(-6916.2 + 1.6 * (k % 2) + _rng.randf_range(-0.6, 0.6), 14320.0 + 3.9 * k, _rng.randf_range(0.75, 1.1))
	for q: Array in [[-6975, 14419], [-6968, 14412], [-6981, 14408], [-6960, 14404], [-6972, 14398], [-6955, 14392], [-6950, 14376], [-6961, 14380], [-6948, 14356], [-6966, 14366], [-6957, 14346], [-6971, 14342], [-6946, 14338], [-6984, 14398], [-6962, 14334],
			[-6944, 14450.5], [-6934, 14452.0], [-6926, 14449], [-6923.4, 14441], [-6956, 14296], [-6946, 14296.5], [-6958, 14282], [-6940, 14299], [-6924, 14305]]:
		plant.call(float(q[0]), float(q[1]), _rng.randf_range(0.7, 1.15))
	_multi("Casuarina", _casuarina(0, bark, needle), tall, 60.0, 0.0, 110.0)
	_multi("CasuarinaFar", _casuarina(1, bark, needle), tall, 60.0, 110.0, 2600.0)
	for t: Transform3D in tall:
		walls.append(t.origin)
	# cây ngập mặn trên đảo cạnh bến, trong đầm và dọc chân đường (khoanh trên Esri)
	var mang_leaf: ShaderMaterial = leaf_mat.duplicate()
	mang_leaf.set_shader_parameter("tint", Vector3(0.80, 0.92, 0.72))
	var trees := []
	for q: Array in site.mangroves:
		var p := _g(q)
		trees.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * float(q[2])), _v(p, maxf(terrain.height_at(p.x, p.y), -0.7))))
	Solids.trunks(trees, 0.1, 2.5)
	for lod in 3:
		_multi("GiaLuanMangrove%d" % lod, _mangrove(lod, bark, mang_leaf), trees, 60.0, [0.0, 55.0, 190.0][lod], [55.0, 190.0, 3500.0][lod], lod < 2)
	if palm.size() == 2:
		var near_ := []
		for q: Array in [[-6919.4, 14330.0], [-6919.2, 14350.0], [-6919.6, 14364.0], [-6949.4, 14452.4], [-6934.6, 14286.0], [-6952.0, 14259.0]]:
			var p := Vector2(q[0], -float(q[1]))
			near_.append(_spin(p, terrain.height_at(p.x, p.y) - 0.15, _rng.randf_range(0.8, 1.05)))
			walls.append(near_[-1].origin)
		for lod in 2:
			_multi("GiaLuanPalm%d" % lod, palm[lod], near_, 80.0, [0.0, 130.0][lod], [130.0, 1600.0][lod])
	var body := StaticBody3D.new()
	body.name = "TrunkBody"
	add_child(body)
	for o in walls:
		var s := CollisionShape3D.new()
		var c := CylinderShape3D.new()
		c.radius = 0.2
		c.height = 3.0
		s.shape = c
		s.position = o + Vector3.UP * 1.4
		body.add_child(s)
	# bụi thấp: dải cây, đảo, chân núi
	for k in 150:
		var p := Vector2(_rng.randf_range(-6919.6, -6913.6), -_rng.randf_range(14314.0, 14369.0)) if k < 60 else Vector2(_rng.randf_range(-6988.0, -6944.0), -_rng.randf_range(14330.0, 14424.0))
		var y := terrain.height_at(p.x, p.y)
		if y > 0.45 and _off_slip(p, 1.6):
			low.append(_spin(p, y - 0.05, _rng.randf_range(0.5, 1.15)))
	_multi("GiaLuanShrub", _shrub_mesh(), low, 60.0, 0.0, 260.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)
	# đá hộc, vỏ hàu ở mép nước hai bên dốc, chân cầu tàu
	var rocks := []
	for k in 230:
		var i := _rng.randi_range(48, _a.size() - 6)
		var s := 1.0 if k % 2 else -1.0
		var at := _ap(i, s * (1.0 + _rng.randf_range(0.7, 5.5) / float(_a[i][2])))
		rocks.append(_spin(Vector2(at.x, at.z), terrain.height_at(at.x, at.z) + 0.03, _rng.randf_range(0.35, 1.25)))
	for k in 120:
		var p := _wh(_rng.randf_range(14318.0, 14486.0), _rng.randf_range(4.0, 7.0) * (1.0 if k % 3 else -1.0))
		if _off_slip(p, 1.0) and Geometry2D.get_closest_point_to_segment(p, HALL_C - HALL_D * 18.0, HALL_C + HALL_D * 18.0).distance_to(p) > 9.0 and not (p.x < -6912.0 and p.y < -14370.0):
			rocks.append(_spin(p, maxf(terrain.height_at(p.x, p.y), -1.3), _rng.randf_range(0.6, 1.7)))
	var stone := Pbr.surface(Pbr.L_ROCK, 1.6, 0.9, 0.92)
	for k in 2:
		_multi("GiaLuanRock%d" % k, _rock_mesh(60 + k), rocks.filter(func(t: Transform3D) -> bool: return (int(t.origin.x * 10.0) & 1) == k), 60.0, 0.0, 380.0, false, PackedColorArray(), PackedColorArray(), stone)


func _off_slip(p: Vector2, pad: float) -> bool:
	for q: Array in _a:
		if _g(q).distance_to(p) < float(q[2]) + pad:
			return false
	return true


# ---------- xe ----------

func _vehicles(car_mat: Material) -> void:
	var keep := _y
	_y = float(site.deck) - 0.03
	var body := StaticBody3D.new()
	body.name = "CoachBody"
	add_child(body)
	var at := []
	var paint := PackedColorArray()
	for q: Array in [[-6926.4, 14274.4, 1.0, "e9e8e2"], [-6939.4, 14271.8, 1.0, "f1efe8"], [-6926.0, 14270.4, 1.0, "e9e8e2"], [-6939.2, 14267.8, 1.0, "dfe6ea"], [-6925.8, 14266.4, 1.0, "f1efe8"]]:
		var t := _stand(Vector2(q[0], -float(q[1])), Vector2(q[2], 0.06), _y + 0.02) * Transform3D(Basis(Vector3.UP, PI * 0.5))
		at.append(t)
		paint.append(Color(q[3]))
		var box := BoxShape3D.new()
		box.size = HeavyModels.BULK[HeavyModels.COACH]
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = t.translated_local(Vector3(0, box.size.y * 0.5, 0))
		if StreetDetails.MODELS:
			body.add_child(shape)
		else:
			shape.free()
	if StreetDetails.MODELS:
		var coach := HeavyModels.heavy(HeavyModels.COACH)
		coach.surface_set_material(0, car_mat)
		_multi("GiaLuanCoach", coach, at, 60.0, 0.0, 1100.0, true, PackedColorArray(), paint)
	_y = keep
	var maker := StreetDetails.new()
	var cars := []
	var along := PI # quay về hướng bắc
	for q: Array in [[14350.0, 2.05], [14356.4, 2.05], [14362.6, 2.05], [14369.0, 2.05], [14242.5, -2.0]]: # ô tô đỗ sát mép đông (Esri)
		cars.append([Transform3D(Basis(Vector3.UP, along), _v(_wh(q[0], q[1]), _y + 0.01)), maker._car_color(_rng), [0, 1, 1, 2][_rng.randi() % 4]])
	for k in 4: # chờ xuống phà
		var i := 44 + 4 * k
		var d := (_ap(i + 1, 0.0) - _ap(i, 0.0)).normalized()
		var side := (_ap(i, 1.0) - _ap(i, 0.0)).normalized()
		var p := _ap(i, 0.32, 0.01)
		cars.append([Transform3D(Basis(side.cross(Vector3.UP).cross(side).normalized() if false else Vector3.UP.cross(d).normalized(), d.cross(Vector3.UP.cross(d)).normalized(), d), p), maker._car_color(_rng), [1, 0, 2, 1][k]])
	var t2 := _touch()
	var f := _stand(t2[0], t2[1], -0.25)
	_cars_fine(cars, car_mat)
	cars = []
	for q: Array in [[-6.0, -1.9, 1], [0.5, -1.9, 0], [7.2, -1.9, 2], [1.5, 1.9, 1]]: # xe trên phà
		cars.append([f * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(q[0], 1.47, q[1])), maker._car_color(_rng), q[2]])
	_cars_fine(cars, car_mat, true)
	maker.free()
	var bikes: Array = []
	for k in 15: # xe máy dựng trước dãy nhà vàng
		bikes.append(Transform3D(Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.12, 0.12)), _v(_wh(14423.0 + 1.75 * k + 0.2 * (k % 2), -2.15), _y)))
	for k in 8:
		bikes.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.15, 0.15)), _v(Vector2(-6919.8 + 0.85 * k, -14373.6), 2.12)))
	_bikes_fine(bikes, car_mat, "GiaLuanBikes")


# ---------- người ----------

func _folk() -> void:
	var put := func(a: Vector3, yaw: float, talk := false) -> void:
		Crowd.add(Crowd.ADULTS[_rng.randi() % Crowd.ADULTS.size()], PackedVector3Array([a]), yaw, talk, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	var stroll := func(a: Vector3, b: Vector3) -> void:
		Crowd.add(Crowd.ADULTS[_rng.randi() % Crowd.ADULTS.size()], PackedVector3Array([a, b]), 0.0, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	_u = HALL_D
	_n = Vector2(HALL_D.y, -HALL_D.x)
	_o = HALL_C - _u * HALL_L * 0.5 - _n * HALL_W * 0.5
	const F := 2.28
	for q: Vector2 in [Vector2(3.0, 7.4), Vector2(9.4, 7.6), Vector2(14.8, 7.6), Vector2(26.0, 7.6)]:
		put.call(_q(q.x, q.y, F), _rng.randf() * TAU, true)
	stroll.call(_q(2.0, 1.1, F), _q(31.0, 1.1, F))
	stroll.call(_q(31.5, 4.0, F), _q(31.5, 8.0, F))
	Crowd.add_group(_q(1.6, 4.6, F), 3, _rng)
	stroll.call(_v(_wh(14330.0, 0.6), _y), _v(_wh(14412.0, 0.6), _y))
	stroll.call(_v(_wh(14466.0, 1.0), _y), _v(_wh(14522.0, 1.0), _y))
	stroll.call(_v(_wh(14400.0, -0.9), _y), _v(_wh(14480.0, 0.2), _y))
	Crowd.add_group(_v(_wh(14533.0, 0.4), _y), 3, _rng)
	Crowd.add_group(_v(_wh(14458.6, 1.4), _y), 2, _rng)
	Crowd.add_group(_v(Vector2(-6930.0, -14280.0), _y - 0.03), 3, _rng)
	put.call(_v(Vector2(-6919.6, -14399.2), 2.12), -PI * 0.5, false)
	put.call(_v(Vector2(-6920.4, -14397.8), 2.12), -PI * 0.5, false)
	stroll.call(_ap(40, 0.55), _ap(52, 0.6))
	put.call(_ap(78, 0.75), PI * 0.8, false)
	var t := _touch()
	var f := _stand(t[0], t[1], -0.25)
	put.call(f * Vector3(-21.2, 1.45, 3.2), PI * 0.3)
	put.call(f * Vector3(-15.4, 1.45, 2.4), 0.4, true)
	put.call(f * Vector3(-15.4, 1.45, 3.3), 2.6, true)


# ---------- ao cạnh đường qua đèo (Esri: -7020, 12950) ----------

func _pond(water_mat: Material) -> void:
	if water_mat == null or not site.has("pond"):
		return
	var ring := _line(site.pond.ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(ring)
	for i in range(0, idx.size(), 3):
		var t := [ring[idx[i]], ring[idx[i + 1]], ring[idx[i + 2]]]
		if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
			t = [t[0], t[2], t[1]]
		for p: Vector2 in t:
			st.set_normal(Vector3.UP)
			st.add_vertex(_v(p, float(site.pond.y)))
	var mi := MeshInstance3D.new()
	mi.name = "Pond"
	mi.mesh = st.commit()
	mi.material_override = water_mat
	mi.visibility_range_end = 900.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _routes() -> void:
	var a := PackedVector3Array()
	for z: float in [14238.0, 14290.0, 14340.0, 14400.0, 14420.0, 14450.0, 14500.0, 14536.0]:
		a.append(_v(_wh(z, 0.0), _y))
	walk_paths.append(["Gia Luận: cầu tàu từ đường vào tới đầu bến", a])
	a = PackedVector3Array()
	for k: int in [3, 16, 30, 40, 52, 64, 74, 82]:
		a.append(_ap(k, -0.3))
	walk_paths.append(["Gia Luận: đường xuống dốc phà", a])
	var t := _touch()
	var f := _stand(t[0], t[1], -0.25)
	walk_paths.append(["Gia Luận: từ dốc lên phà, dọc boong xe", PackedVector3Array([_ap(80, 0.0), f * Vector3(-29.4, 0.3, 0.2), f * Vector3(-22.0, 1.45, 0.2), f * Vector3(-10.0, 1.45, 0.2), f * Vector3(20.0, 1.45, 0.2)])])
	_u = HALL_D
	_n = Vector2(HALL_D.y, -HALL_D.x)
	_o = HALL_C - _u * HALL_L * 0.5 - _n * HALL_W * 0.5
	walk_paths.append(["Gia Luận: từ cầu tàu qua quầy vé vào nhà chờ", PackedVector3Array([_v(_wh(14392.9, 0.0), _y), _v(Vector2(-6915.2, -14392.9), 2.12), _v(Vector2(-6915.2, -14401.6), 2.12), _v(Vector2(-6918.6, -14403.6), 2.12), _q(HALL_L + 0.9, 4.6, 2.16), _q(HALL_L - 1.5, 4.8, 2.28), _q(16.0, 3.85, 2.28), _q(2.0, 3.85, 2.28), _q(2.2, -0.3, 2.28), _q(2.2, -1.2, 2.16)])])
	walk_paths.append(["Gia Luận: bãi xe khách", PackedVector3Array([_v(_wh(14281.0, 0.0), _y), _v(Vector2(-6922.0, -14280.6), _y - 0.03), _v(Vector2(-6944.0, -14281.0), _y - 0.03)])])
