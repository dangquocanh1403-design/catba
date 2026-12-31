class_name BeoShore
extends BenBeo
## Quanh bến Bèo: khách sạn, dãy nhà hàng mái đỏ chân núi, khu nghỉ sát nước phía bắc, bãi cát Cái Bèo, ao và bể nuôi hải sản phía nam, đá ven bờ.
## Mặt bằng, màu mái, bể, ô bàn ghế: đo trên ảnh Esri z18. ESTIMATED: số tầng, mặt tiền, chiều cao. Biển chỉ ghi loại hàng quán, không ghi tên thật.

const LINER := Color("d9dcd6")


func raise_part(leaf_mat: Material, noise: Texture2D, car_mat: Material) -> void:
	if not _setup(leaf_mat, noise, car_mat):
		return
	_rng.seed = 77
	_part("Hotel", _hotel)
	_part("Eat", _eateries)
	_part("EatFit", _eatery_things, 380.0)
	_part("Villa", _villas)
	_part("Beach", _beach)
	_part("Farm", _farm)
	_greenery()
	_folk()


# ---------- khách sạn sáu tầng ----------

## Cửa vòm: khung trắng, kính tối, nan chia.
func _arch_window(c: Vector2, d: Vector2, n: Vector2, y: float, w: float, h: float, rim := WHITE) -> void:
	var r := w * 0.5
	var spring := y + h - r
	_panel("trim", c + n * 0.05 - d * (r + 0.12), c + n * 0.05 + d * (r + 0.12), y - 0.1, spring, n, rim)
	_panel("glass", c + n * 0.07 - d * r, c + n * 0.07 + d * r, y, spring, n, Color("31424a"))
	var o := _d3(n)
	var m := _v(c, spring)
	var x := _d3(d)
	for k in 8:
		var a0 := PI * k / 8.0
		var a1 := PI * (k + 1) / 8.0
		var u0 := x * cos(a0) + Vector3.UP * sin(a0)
		var u1 := x * cos(a1) + Vector3.UP * sin(a1)
		_tri("trim", m + o * 0.05, m + o * 0.05 + u0 * (r + 0.12), m + o * 0.05 + u1 * (r + 0.12), o, rim)
		_tri("glass", m + o * 0.07, m + o * 0.07 + u0 * r, m + o * 0.07 + u1 * r, o, Color("31424a"))
	_panel("trim", c + n * 0.09 - d * 0.03, c + n * 0.09 + d * 0.03, y, y + h, n, rim)
	_panel("trim", c + n * 0.09 - d * r, c + n * 0.09 + d * r, spring - 0.03, spring + 0.03, n, rim)


func _balusters(a: Vector2, b: Vector2, y: float, col: Color) -> void:
	var n := maxi(2, roundi(a.distance_to(b) / 0.22))
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		_tube(_v(p, y), _v(p, y + 0.72), 0.055, 0.04, col, "trim", 5, false)
	_block("wall", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b), 0.18, y + 0.72, y + 0.86, col)


func _hotel() -> void:
	_aim([1088.0, 537.5], _dir(0.55, 0.83), _dir(0.83, -0.55))
	const W := 14.4
	const D := 15.0
	const G := 4.98
	const FL := 3.25
	const N := 6
	var wall := Color("f3f1ea")
	var line := Color("e3dcc8")
	var clay := Color("c4643f")
	var top := G + 4.1 + FL * (N - 1)
	_box("wall", 0.0, W, -D, 0.0, G - 2.0, top, wall, true)
	for f in N:
		var y := G + (0.0 if f == 0 else 4.1 + FL * (f - 1))
		if f > 0:
			for r: Array in [[-0.12, W + 0.12, 0.0, 0.14], [-0.12, W + 0.12, -D - 0.14, -D], [-0.14, 0.0, -D, 0.0], [W, W + 0.14, -D, 0.0]]:
				_box("wall", r[0], r[1], r[2], r[3], y - 0.14, y + 0.1, line)
			for k in 4: # mặt phố: ban công cong, cửa vòm
				var s := W * (k + 0.5) / 4.0
				_arch_window(_p(s, 0.0), _u, _n, y + 0.1, 1.7, 2.45)
				_box("wall", s - 1.35, s + 1.35, 0.0, 1.1, y - 0.12, y + 0.04, wall, true, true)
				_balusters(_p(s - 1.3, 1.05), _p(s + 1.3, 1.05), y + 0.04, WHITE)
				for e: float in [-1.3, 1.3]:
					_balusters(_p(s + e, 0.1), _p(s + e, 1.05), y + 0.04, WHITE)
			for k in 5:
				var t := -D * (k + 0.5) / 5.0
				_arch_window(_p(0.0, t), _n, -_u, y + 0.75, 1.15, 1.75)
				_arch_window(_p(W, t), _n, _u, y + 0.75, 1.15, 1.75)
			for k in 4:
				_window(_p(W * (k + 0.5) / 4.0, -D), _u, -_n, y + 0.9, 1.4, 1.3, 2, Color("6d7174"))
			if f % 2:
				for k in 3:
					_ac(_p(W * (k + 0.9) / 4.0, -D), -_n, y + 0.4)
	for e: float in [0.0, W]: # trụ góc
		for t: float in [0.0, -D]:
			_box("wall", e - 0.28, e + 0.28, t - 0.28, t + 0.28, G - 1.5, top + 0.2, line)
	# tầng trệt: sảnh kính, mái đón, biển
	for k in 3:
		_arch_window(_p(W * (k + 0.5) / 3.0, 0.0), _u, _n, G + 0.05, 3.2, 3.5, Color("7a5a3c"))
	_box("wall", 1.0, W - 1.0, 0.0, 5.2, G + 3.75, G + 4.15, wall, true, true)
	_box("clay", 0.8, W - 0.8, 4.9, 5.5, G + 4.0, G + 4.35, clay)
	for s: float in [1.4, 5.2, W - 5.2, W - 1.4]:
		var y0 := _gh(_p(s, 4.7)) - 0.2
		_tube(_q(s, 4.7, y0), _q(s, 4.7, G + 3.75), 0.24, 0.2, WHITE, "wall", 14, false)
		_tube(_q(s, 4.7, y0), _q(s, 4.7, y0 + 0.5), 0.34, 0.3, line, "wall", 14)
		_hit_box(s - 0.24, s + 0.24, 4.46, 4.94, y0, y0 + 3.0)
	_box("tile", 0.2, W - 0.2, 0.0, 5.0, G - 2.0, G + 0.06, Color("b7a58d"), true)
	for k in 5:
		_box("slab", 0.6, W - 0.6, 5.0 + 0.34 * k, 5.34 + 0.34 * k, G - 2.2, G - 0.11 - 0.17 * k, Color("c6bfae"), true)
	_panel_sign(_p(W * 0.5, 5.58), _n, G + 4.4, 6.4, 0.95, [["KHÁCH SẠN – HOTEL", 0.5]], Color("7a2f22"))
	_night(_q(W * 0.5, 3.4, G + 3.2), 12.0)
	for s: float in [3.0, W * 0.5, W - 3.0]:
		_box("bulb", s - 0.3, s + 0.3, 2.4, 2.9, G + 3.7, G + 3.745, Color("ffe7bd"), false, true)
	# mái ngói quanh giếng trời (Esri: vòng ngói cam, giữa hở)
	_box("wall", -0.2, W + 0.2, -D - 0.2, 0.2, top, top + 0.35, line, false, true)
	var ring_o := _rect(-0.75, W + 0.75, -D - 0.75, 0.75)
	var ring_i := _rect(3.2, W - 3.2, -D + 3.2, -3.2)
	var ridge := _rect(1.4, W - 1.4, -D + 1.4, -1.4)
	for i in 4:
		var j := (i + 1) % 4
		var out := _d3(_outward(ring_o, ring_o[i], ring_o[j]))
		_quad("clay", _v(ring_o[i], top + 0.32), _v(ring_o[j], top + 0.32), _v(ridge[j], top + 1.75), _v(ridge[i], top + 1.75), (out * 0.6 + Vector3.UP).normalized(), clay)
		_quad("clay", _v(ring_i[i], top + 0.9), _v(ring_i[j], top + 0.9), _v(ridge[j], top + 1.75), _v(ridge[i], top + 1.75), (-out * 0.5 + Vector3.UP).normalized(), clay.darkened(0.08))
		_quad("wall", _v(ring_i[i], top), _v(ring_i[j], top), _v(ring_i[j], top + 0.9), _v(ring_i[i], top + 0.9), -out, wall)
	_flat("slab", ring_i, top + 0.02, Color("8f8c84"))
	_tube(_q(5.2, -6.0, top), _q(5.2, -6.0, top + 1.5), 0.62, 0.62, Color("c9ced0"), "steel", 14)
	_tube(_q(6.8, -6.0, top), _q(6.8, -6.0, top + 1.5), 0.62, 0.62, Color("c9ced0"), "steel", 14)
	# nhà phụ mái xanh, sân mái phía trước
	_aim([1101.4, 548.6], _dir(0.55, 0.83), _dir(0.83, -0.55))
	_box("wall", -6.6, 6.0, -4.6, 0.0, G - 1.6, G + 3.4, Color("d8e2e6"), true)
	_ridge_roof("sheet", -7.0, 6.4, -5.0, 0.8, G + 3.4, 0.9, Color("4d6fb0"))
	for k in 3:
		_window(_p(-4.6 + 4.2 * k, 0.0), _u, _n, G + 1.0, 1.8, 1.3, 3)
	_aim([1080.0, 535.4], _dir(0.83, 0.55), _dir(0.55, -0.83)) # sân có mái bạt nhạt phía tây nam
	var y := _gh(_p(0.0, 0.0)) + 0.1
	_box("tile", -6.4, 6.4, -4.4, 4.0, y - 1.6, y, Color("b9ae9c"), true)
	for s: float in [-6.0, 0.0, 6.0]:
		for t: float in [-4.0, 3.6]:
			_tube(_q(s, t, y), _q(s, t, y + 2.9), 0.06, 0.06, WHITE, "trim", 8, false)
			_hit_box(s - 0.08, s + 0.08, t - 0.08, t + 0.08, y, y + 2.6)
	_ridge_roof("clear", -6.8, 6.8, -4.8, 4.4, y + 2.9, 0.7, Color("c3d2cf"), true, true)
	for k in 4:
		_table(_p(-4.6 + 3.1 * k, -0.4 + 1.6 * (k % 2)), y)


# ---------- dãy nhà hàng chân núi ----------

const EAT := [ # [x đầu, x cuối, z trước, z sau, màu mái, màu tường, chữ]
	[1120.2, 1127.4, 551.0, 565.0, "4a5ca6", "e6dfca", "HẢI SẢN TƯƠI SỐNG"],
	[1127.5, 1133.9, 551.6, 568.6, "d99a86", "efe6d6", "CƠM – PHỞ – LẨU"],
	[1134.0, 1142.4, 550.6, 569.6, "c8583f", "f0ead9", "NHÀ HÀNG HẢI SẢN"],
	[1142.5, 1158.6, 556.6, 575.2, "9c3a30", "efe4cf", "NHÀ HÀNG BẾN BÈO – SEAFOOD"],
]


func _eat_frame(e: Array) -> void:
	_o = _g([e[0], e[2]])
	_u = Vector2.RIGHT
	_n = Vector2(0, 1) # ra phố (nam)


func _eateries() -> void:
	for k in EAT.size():
		var e: Array = EAT[k]
		_eat_frame(e)
		var w := float(e[1]) - float(e[0])
		var d := float(e[3]) - float(e[2])
		var y := 3.06
		var h := 3.5
		var wall := Color(e[5])
		var roof := Color(e[4])
		_box("tile", 0.0, w, -d, 0.4, 2.0, y, Color("b1846c") if k % 2 else Color("b5ab99"), true)
		for r: Array in [[0.0, 0.2, -d, 0.0], [w - 0.2, w, -d, 0.0], [0.0, w, -d, -d + 0.2], [0.2, w - 0.2, -d + 4.0, -d + 4.2]]: # tường bên, tường sau, vách bếp
			_box("wall", r[0], r[1], r[2], r[3], y, y + h * 2.0, wall, true)
		_box("wall", 0.0, w, -d + 0.2, 0.0, y + h - 0.25, y + h, Color("e9e4d8"), true, true) # sàn tầng hai
		var bays := maxi(2, roundi(w / 3.4))
		for i in bays + 1:
			var s := lerpf(0.18, w - 0.18, float(i) / bays)
			_box("wall", s - 0.17, s + 0.17, -0.34, 0.0, y, y + h * 2.0, wall.darkened(0.04), true)
		_box("wall", 0.0, w, -0.3, 0.02, y + h - 0.45, y + h + 0.05, wall.darkened(0.06))
		_balusters(_p(0.3, -0.1), _p(w - 0.3, -0.1), y + h, WHITE)
		_wall_hit(_q(0.0, -0.1, y + h), _q(w, -0.1, y + h), 0.9)
		if k != 3: # mái dốc hai bên, sống mái chạy vào núi
			_o = _p(0.0, 0.0)
			_u = Vector2(0, -1)
			_n = Vector2.RIGHT
			_ridge_roof("sheet", -1.0, d + 0.4, -0.25, w + 0.25, y + h * 2.0, 1.15, roof, false, false, wall)
		else:
			_ridge_roof("sheet", -0.4, w + 0.4, -d - 0.4, 1.2, y + h * 2.0, 2.0, roof, false, false, wall)
		_eat_frame(e)
		_panel_sign(_p(w * 0.5, 0.06), _n, y + h * 2.0 - 0.95, w * 0.86, 0.85, [[e[6], 0.42]], Color("1f7a4b") if k % 2 == 0 else Color("b5281f"))
		_night(_q(w * 0.5, -3.0, y + 2.7), 11.0, Color("ffe0b0"))
	# hiên trước quán lớn: mái đỏ nhạt, sàn lát
	_eat_frame(EAT[3])
	_box("tile", 0.2, 16.0, 0.4, 8.4, 2.0, 3.0, Color("b9ae9c"), true)
	_box("slab", 0.2, 16.0, 8.4, 8.86, 2.0, 2.79, Color("b7b2a6"), true) # bậc thềm
	for s: float in [0.6, 5.6, 10.6, 15.6]:
		for t: float in [4.2, 8.0]:
			_tube(_q(s, t, 3.0), _q(s, t, 5.85), 0.07, 0.07, Color("7a5a3c"), "trim", 8, false)
			_hit_box(s - 0.08, s + 0.08, t - 0.08, t + 0.08, 3.0, 5.4)
	_quad("sheet", _q(-0.2, 0.0, 6.55), _q(16.4, 0.0, 6.55), _q(16.4, 8.6, 5.8), _q(-0.2, 8.6, 5.8), (_d3(_n) * 0.09 + Vector3.UP).normalized(), Color("b9674f"))
	_box("trim", -0.2, 16.4, 8.54, 8.66, 5.62, 5.84, Color("8a3a2c"))
	# nhà sau mái xanh
	_hut([1156.6, 580.0], Vector2.RIGHT, Vector2(1, 0.1), 11.0, 8.8, _gh(_g([1156.6, 580.0])), 3.2, Color("dfe6ea"), Color("3f5cae"), 1.1)


func _eatery_things() -> void:
	const HUES := ["c23a2c", "2f6fb8", "d9a92f", "2f8a5a"]
	for k in EAT.size():
		var e: Array = EAT[k]
		_eat_frame(e)
		var w := float(e[1]) - float(e[0])
		var d := float(e[3]) - float(e[2])
		var y := 3.06
		for i in maxi(1, int(w / 3.2)): # bàn trong nhà
			for t: float in [-2.6, -6.0]:
				_round_table(_p(1.7 + 3.2 * i, t), y, Color("c23a2c") if k % 2 else Color("e9e6dd"))
		_box("wood", 0.6, w - 0.6, -d + 4.9, -d + 5.6, y, y + 1.05, Color("7a5136"), true) # quầy
		_window(_p(w * 0.5, -d + 4.2), _u, _n, y + 1.3, minf(3.0, w * 0.4), 1.2, 3)
		for m in 3: # bể kính hải sản trước quán, viền nhôm, máy sục
			if k == 3:
				break
			var s := 0.8 + m * 1.55
			_box("trim", s, s + 1.4, -1.5, -0.85, y, y + 0.42, Color("9aa3a6"), true)
			_box("glass", s + 0.03, s + 1.37, -1.47, -0.88, y + 0.42, y + 1.05, Color("5fa3a8"), false)
			for q: float in [s, s + 1.36]:
				for r: float in [-1.5, -0.89]:
					_box("trim", q, q + 0.04, r, r + 0.04, y + 0.42, y + 1.08, Color("c9cdd0"))
			_box("trim", s, s + 1.4, -1.5, -0.85, y + 1.05, y + 1.09, Color("c9cdd0"))
		for i in 2: # lồng đèn đỏ
			var c := _q(w * (0.3 + 0.4 * i), 0.5, y + 2.75)
			_strut(c, c + Vector3.UP * 0.6, 0.012, Color("3a2a20"))
			_tube(c - Vector3.UP * 0.36, c - Vector3.UP * 0.18, 0.10, 0.22, Color("cf2c22"), "plain", 9, false)
			_tube(c - Vector3.UP * 0.18, c, 0.22, 0.10, Color("d8392c"), "plain", 9)
	_eat_frame(EAT[3])
	for i in 4:
		for t: float in [2.4, 6.2]:
			_round_table(_p(2.4 + 3.8 * i, t), 3.0, Color(HUES[(i + int(t)) % 4]))
	_garland(_q(0.4, 8.6, 5.7), _q(16.0, 8.6, 5.7), 0.5)
	for i in 5:
		_box("bulb", 1.6 + 3.3 * i, 2.2 + 3.3 * i, 4.2, 4.28, 5.5, 5.56, Color("ffe7bd"), false, true)


func _round_table(p: Vector2, y: float, seat: Color) -> void:
	_tube(_v(p, y), _v(p, y + 0.72), 0.05, 0.05, Color("6d7174"), "trim", 6, false)
	_tube(_v(p, y), _v(p, y + 0.04), 0.3, 0.26, Color("5a5e60"), "trim", 10)
	_tube(_v(p, y + 0.72), _v(p, y + 0.76), 0.62, 0.62, Color("e2dfd6"), "trim", 14)
	for k in 5:
		var a := Vector2.from_angle(TAU * k / 5.0 + p.x)
		_stool(_v(p + a * 0.95, y), seat)
	_tube(_v(p, y + 0.76), _v(p, y + 0.90), 0.05, 0.04, Color("c8dfe2"), "trim", 6)


# ---------- khu nghỉ sát nước phía bắc ----------

func _villas() -> void:
	const Y := 2.62
	# nhà lớn mái trắng nhìn ra vịnh
	_aim([1190.8, 692.2], _dir(1.0, 0.06), _dir(0.06, -1.0))
	_o -= _u * 13.0 + _n * 5.6
	_box("tile", -0.4, 26.4, -0.4, 13.4, 1.6, Y + 0.12, Color("b9a98f"), true)
	for r: Array in [[0.0, 26.0, 0.0, 0.2], [0.0, 0.2, 0.0, 11.2], [0.0, 26.0, 4.0, 4.2]]:
		_box("wall", r[0], r[1], r[2], r[3], Y + 0.12, Y + 3.7, Color("f1ece0"), true)
	for k in 8:
		var s := 0.3 + 25.4 * k / 7.0
		_tube(_q(s, 11.0, Y), _q(s, 11.0, Y + 3.7), 0.14, 0.12, Color("e9e2d2"), "wall", 10, false)
		_hit_box(s - 0.14, s + 0.14, 10.86, 11.14, Y, Y + 3.0)
		if k < 7:
			_arch_window(_p(s + 1.8, 4.2), _u, _n, Y + 0.3, 1.9, 2.6)
	_ridge_roof("sheet", -0.9, 26.9, -0.9, 12.4, Y + 3.7, 2.2, Color("eef0ee"), true, true)
	for k in 6:
		_round_table(_p(2.6 + 4.2 * k, 7.8), Y + 0.12, Color("a5774e"))
	_night(_q(13.0, 7.0, Y + 3.2), 14.0, Color("ffe0b0"))
	# bảy căn mái xanh xếp dọc chân núi
	for k in 7:
		_aim([1177.0 - 0.9 * (6 - k) * 0.4, 662.6 + 4.15 * k], _dir(0.08, 1.0), _dir(1.0, -0.08))
		_o -= _u * 1.9 + _n * 4.6
		_box("wall", 0.0, 3.8, 0.0, 8.6, Y - 0.8, Y + 3.0, Color("f0ede4"), true)
		_box("tile", 0.0, 3.8, 8.6, 10.3, Y - 0.8, Y + 0.14, Color("b18a6c"), true)
		var keep := [_o, _u, _n]
		_u = keep[2]
		_n = keep[1]
		_ridge_roof("sheet", -0.3, 10.6, -0.15, 3.95, Y + 3.0, 1.25, Color("4b69b4"), false, false, Color("f0ede4"))
		_u = keep[1]
		_n = keep[2]
		_door(_p(1.0, 8.6), _u, _n, Y + 0.14, 0.95, 2.1, Color("6b4a33"))
		_window(_p(2.6, 8.6), _u, _n, Y + 1.0, 1.3, 1.2, 2, Color("6b4a33"))
		for s: float in [0.15, 3.65]:
			_box("wood", s - 0.06, s + 0.06, 10.05, 10.17, Y + 0.14, Y + 3.0, Color("7a5a3c"))
	# nhà mái tím nhạt và dãy mái xanh phía nam
	_hut([1173.6, 655.6], _dir(0.0, 1.0), _dir(1.0, 0.0), 9.0, 6.2, Y - 0.1, 3.0, Color("ebe6da"), Color("a9abd6"), 1.0)
	_hut([1183.4, 649.4], _dir(1.0, 0.08), _dir(-0.08, 1.0), 24.0, 7.0, Y - 0.1, 3.2, Color("efe9dc"), Color("3f63b2"), 1.3)
	# sân cát: lối lát giữa, bàn gỗ, ghế dài, đèn thấp
	_flat("tile", PackedVector2Array([_g([1188.0, 654.6]), _g([1190.4, 654.6]), _g([1192.4, 684.6]), _g([1190.0, 684.6])]), Y - 0.02, Color("c7a48a"), false)
	for r in 5:
		for c in 3:
			var p := _g([1184.2 + 0.4 * r + (0.0 if c == 0 else 6.2 + 3.4 * c), 659.0 + 5.4 * r])
			if float(p.x) > 1200.5:
				continue
			_block("wood", p, _dir(1.0, 0.1), 1.9, 0.8, Y + 0.66, Y + 0.72, Color("8d6a4a"))
			for s: float in [-0.75, 0.75]:
				_block("wood", p + _dir(1.0, 0.1) * s, _dir(-0.1, 1.0), 0.6, 0.08, Y - 0.05, Y + 0.66, Color("6b4a33"))
			for t: float in [-0.75, 0.75]:
				_block("wood", p + _dir(-0.1, 1.0) * t, _dir(1.0, 0.1), 1.8, 0.3, Y + 0.38, Y + 0.44, Color("8d6a4a"))
				_block("wood", p + _dir(-0.1, 1.0) * t, _dir(1.0, 0.1), 1.4, 0.06, Y - 0.05, Y + 0.38, Color("6b4a33"))
			_wall_hit(_v(p - _dir(1.0, 0.1) * 0.9, Y - 0.1), _v(p + _dir(1.0, 0.1) * 0.9, Y - 0.1), 0.8)
	for e: Array in [[1181.8, 657.0], [1186.6, 670.0], [1194.0, 664.0], [1196.4, 678.0]]:
		var p := _g(e)
		_tube(_v(p, Y - 0.1), _v(p, Y + 2.4), 0.05, 0.05, Color("3a3d3f"), "trim", 7)
		_tube(_v(p, Y + 2.4), _v(p, Y + 2.72), 0.16, 0.16, Color("ffe7bd"), "bulb", 9)
		_night(_v(p, Y + 2.3), 9.0)
	_balusters(_g([1196.0, 648.0]), _g([1200.6, 663.0]), Y - 0.1, WHITE)
	_balusters(_g([1200.6, 663.0]), _g([1204.6, 681.0]), Y - 0.1, WHITE)
	_wall_hit(_v(_g([1196.0, 648.0]), Y - 0.1), _v(_g([1200.6, 663.0]), Y - 0.1), 0.9)
	_wall_hit(_v(_g([1200.6, 663.0]), Y - 0.1), _v(_g([1204.6, 681.0]), Y - 0.1), 0.9)
	# đập nhỏ chắn bãi cát phía bắc, cầu gỗ nổi
	var a := _g([1209.3, 699.0])
	var b := _g([1213.0, 712.4])
	_block("ramp", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b), 1.7, -3.0, 1.9, Color("a5a195"), true)
	_block("wood", _g([1219.6, 699.4]), _dir(1.0, -0.04), 20.6, 1.6, 0.18, 0.36, Color("8d7358"), true)
	for k in 9:
		var p := _g([1210.6 + 2.3 * k, 699.7 - 0.09 * k])
		for s: float in [-0.55, 0.55]:
			_tube(_v(p + Vector2(-0.45, s), -0.12), _v(p + Vector2(0.45, s), -0.12), 0.29, 0.29, Color("2f62a8"), "trim", 9)
	for k in 5: # bậc từ kè xuống cầu gỗ
		_block("ramp", _g([1210.4 + 0.36 * k, 699.6]), _dir(1.0, 0.0), 0.36, 1.6, -1.0, 2.02 - 0.36 * (k + 1), Color("9c988b"), true)


# ---------- bãi cát Cái Bèo ----------

func _beach() -> void:
	# sân quán ở đầu bắc bãi: sàn gỗ nhiều bậc, bàn, ghế (Esri: các dãy sáng tối xen nhau)
	for r in 3:
		_aim([1010.0 + 4.4 * r, 268.0 + 6.0 * r], _dir(0.94, -0.34), _dir(0.34, 0.94))
		var top := -INF
		for s: float in [-5.4, 0.0, 5.4]:
			for t: float in [-2.6, 2.6]:
				top = maxf(top, _gh(_p(s, t)))
		var y := top + 0.16
		_box("wood", -5.6, 5.6, -2.8, 2.8, y - 0.16, y, Color("9a7350"), true)
		for s: float in [-5.2, -1.8, 1.8, 5.2]:
			for t: float in [-2.5, 2.5]:
				_tube(_q(s, t, _gh(_p(s, t)) - 0.4), _q(s, t, y - 0.1), 0.1, 0.1, Color("6b4a33"), "wood", 6, false)
		for k in 4:
			_round_table(_p(-4.2 + 2.8 * k, 1.2), y, Color("c23a2c") if r % 2 else Color("2f6fb8"))
		for k in 3:
			var u := _p(-3.6 + 3.6 * k, -1.4)
			_tube(_v(u, y), _v(u, y + 2.5), 0.03, 0.03, Color("d8dadb"), "trim", 6)
			for m in 8:
				var p0 := Vector2.from_angle(TAU * m / 8.0) * 1.35
				var p1 := Vector2.from_angle(TAU * (m + 1) / 8.0) * 1.35
				_tri("plain", _v(u, y + 2.6), _v(u + p0, y + 2.1), _v(u + p1, y + 2.1), (_d3(p0 + p1) * 0.2 + Vector3.UP).normalized(), Color("b0452f") if (r + k) % 2 else Color("e9e4d6"))
		_garland(_q(-5.4, -2.6, y + 2.7), _q(5.4, -2.6, y + 2.7), 0.5)
		for s: float in [-5.4, 5.4]:
			_tube(_q(s, -2.6, y), _q(s, -2.6, y + 2.75), 0.05, 0.05, Color("7a5a3c"), "wood", 6)
	# khung lưới kéo lên cát, lán nhỏ
	for e: Array in [[974.0, 179.4], [988.0, 176.0]]:
		_block("wood", _g(e), _dir(0.2, 1.0), 6.0, 0.14, _gh(_g(e)) + 0.1, _gh(_g(e)) + 0.24, Color("6b5a48"))
	_block("wood", _g([981.0, 180.4]), _dir(0.97, -0.22), 14.4, 0.14, _gh(_g([981.0, 180.4])) + 0.12, _gh(_g([981.0, 180.4])) + 0.26, Color("6b5a48"))
	# thuyền kéo lên bãi, phao, thùng, đống lưới
	for e: Array in [[963.0, 122.0, 0.3, 1.0], [970.0, 148.0, 0.6, 0.8], [1001.0, 212.0, 0.8, 0.6], [1019.0, 246.0, 0.5, 0.86], [955.0, 100.0, 0.1, 1.0]]:
		var p := _g(e)
		var d := _dir(e[2], e[3])
		var y := _gh(p) + 0.12
		_xf = _stand(p, d, y + 0.02) * Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3.ZERO)
		_hull([[-2.6, 0.62, 0.45, 0.62, 0.0], [0.0, 0.8, 0.55, 0.52, -0.08], [1.8, 0.6, 0.35, 0.62, 0.0], [2.9, 0.12, 0.05, 0.92, 0.3]], [Color("3f7fa8"), Color("4f8f6e"), Color("b0452f")][int(p.x) % 3], Color("6b4a34"), 0.12, "wood")
		_box3("wood", Vector3(-2.4, 0.12, -0.5), Vector3(1.9, 0.2, 0.5), Color("7d654d"))
		_box3("wood", Vector3(-0.2, 0.36, -0.62), Vector3(0.1, 0.42, 0.62), Color("8d7358"))
		_wall_hit(Vector3(-2.4, 0, 0), Vector3(2.4, 0, 0), 0.6)
		_xf = Transform3D.IDENTITY
	for k in 16:
		var e := [_rng.randf_range(946.0, 968.0), 0.0]
		e[1] = 80.0 + (float(e[0]) - 946.0) * 3.4 + _rng.randf_range(-4.0, 4.0)
		var p := _g(e)
		if _gh(p) < 0.7:
			continue
		if k % 2:
			_tube(_v(p, _gh(p) + 0.26) - Vector3(0.4, 0, 0.1), _v(p, _gh(p) + 0.26) + Vector3(0.4, 0, 0.1), 0.28, 0.28, Color("2f62a8"), "trim", 10)
		else:
			_block("wall", p, Vector2.from_angle(k * 0.7), 0.8, 0.5, _gh(p), _gh(p) + 0.42, Color("ecece6"))


# ---------- ao, bể nuôi hải sản phía nam ----------

## Bể xây chữ nhật: thành bê tông, lòng bể. [x đầu, x cuối, z đầu, z cuối, màu lòng bể, mức]
func _pond(e: Array) -> void:
	var y := 3.0
	var c := _g([(float(e[0]) + float(e[1])) * 0.5, (float(e[2]) + float(e[3])) * 0.5])
	var w := float(e[1]) - float(e[0])
	var l := float(e[3]) - float(e[2])
	var conc := Color("a9a598")
	for s: float in [-1.0, 1.0]:
		_block("ramp", c + Vector2(0, s * l * 0.5), Vector2.RIGHT, w + 0.22, 0.22, y - 1.0, y + 0.95, conc, true)
		_block("ramp", c + Vector2(s * w * 0.5, 0), Vector2(0, 1), l, 0.22, y - 1.0, y + 0.95, conc, true)
	var ring := PackedVector2Array([c + Vector2(-w, -l) * 0.5, c + Vector2(w, -l) * 0.5, c + Vector2(w, l) * 0.5, c + Vector2(-w, l) * 0.5])
	_flat("trim" if e[5] > 0.3 else "ramp", ring, y + float(e[5]), Color(e[4]))
	_tube(_v(c + Vector2(w * 0.5, l * 0.3), y + 1.02), _v(c + Vector2(w * 0.1, l * 0.3), y + 1.02), 0.05, 0.05, Color("3f6fb0"), "trim", 6)
	_tube(_v(c + Vector2(w * 0.1, l * 0.3), y + 1.02), _v(c + Vector2(w * 0.1, l * 0.3), y + float(e[5])), 0.05, 0.05, Color("3f6fb0"), "trim", 6)


func _farm() -> void:
	for e: Array in [[916.4, 926.0, 77.4, 84.4, "c9d3d2", 0.55], [927.0, 937.0, 77.0, 83.4, "b7cdd2", 0.6], [917.0, 927.8, 85.6, 97.0, "d9dcd6", 0.2], [929.0, 937.0, 85.4, 95.4, "4f6b2f", 0.6], [919.0, 928.4, 98.6, 107.4, "dadcd4", 0.25], [930.0, 938.4, 97.4, 106.6, "efe6da", 0.12],
			[920.6, 927.6, 109.4, 120.6, "3c4436", 0.5], [929.0, 933.6, 109.8, 119.6, "c9c7bb", 0.15], [921.0, 928.0, 122.0, 130.6, "4a4c44", 0.5], [929.6, 934.4, 121.0, 132.0, "8d8f84", 0.3], [923.6, 929.0, 132.0, 141.4, "c4c3b8", 0.2],
			[930.6, 938.4, 42.0, 52.4, "77827c", 0.5], [917.0, 926.0, 30.4, 37.2, "93b0a4", 0.55], [927.0, 936.0, 31.0, 37.0, "4d6a52", 0.55], [930.6, 938.6, 9.4, 29.0, "7d7a6c", 0.3], [940.4, 945.0, 24.0, 38.0, "a5a190", 0.35], [940.0, 946.0, 10.0, 22.4, "5d6356", 0.5], [913.6, 929.0, 7.6, 15.4, "5c5a4e", 0.45], [930.0, 940.0, 1.4, 7.0, "c9c7bb", 0.15]]:
		_pond(e)
	for e: Array in [[916.5, -11.6], [934.5, -8.8]]: # hai bể tròn chia bốn
		var c := _g(e)
		const R := 7.6
		for k in 32:
			var a := Vector2.from_angle(TAU * k / 32.0)
			var b := Vector2.from_angle(TAU * (k + 1) / 32.0)
			for q: Array in [[R + 0.12, 1.0], [R - 0.12, -1.0]]:
				_panel("ramp", c + a * q[0], c + b * q[0], 2.0, 4.0, (a + b).normalized() * q[1], Color("b4b0a4"))
			_quad("ramp", _v(c + a * (R - 0.12), 4.0), _v(c + b * (R - 0.12), 4.0), _v(c + b * (R + 0.12), 4.0), _v(c + a * (R + 0.12), 4.0), Vector3.UP, Color("bdb9ad"))
			_solid(_v(c + a * R, 2.0), _v(c + b * R, 2.0), _v(c + b * R, 4.0), _v(c + a * R, 4.0))
			_tri("ramp", _v(c, 3.3), _v(c + a * R, 3.3), _v(c + b * R, 3.3), Vector3.UP, Color("cfc8b4") if k % 8 < 4 else Color("c2bba7"))
		for m in 2:
			_block("ramp", c, Vector2.from_angle(PI * 0.5 * m + 0.1), R * 2.0, 0.24, 3.0, 4.0, Color("aaa698"), true)
	_hut([937.0, 59.4], Vector2.RIGHT, Vector2(0, 1), 7.4, 7.0, 2.9, 2.8, Color("dfe3e0"), Color("8fb6c4"), 0.8)
	for e: Array in [[911.0, 54.0], [913.6, 61.0], [945.0, 46.0], [944.0, 57.0], [920.0, 71.0]]: # bồn nước, máy bơm, bao thức ăn
		var p := _g(e)
		_tube(_v(p, 2.8), _v(p, 4.3), 0.7, 0.7, Color("2f55b5"), "trim", 14)
		_tube(_v(p, 4.3), _v(p, 4.5), 0.7, 0.2, Color("2a4da6"), "trim", 14)
		_wall_hit(_v(p - Vector2(0.6, 0), 2.8), _v(p + Vector2(0.6, 0), 2.8), 1.6)


# ---------- cây, đá, người ----------

func _greenery() -> void:
	var shade := []
	var shrub := []
	for e: Array in [[1113.6, 553.0, 0.8], [1066.0, 552.0, 1.0], [1070.0, 562.0, 1.1], [1125.0, 541.0, 0.0], [1106.0, 527.6, 0.75], [1108.6, 531.8, 0.7], [1100.8, 521.6, 0.6], [1118.0, 516.6, 0.6],
			[1079.6, 432.4, 0.9], [1083.0, 426.0, 0.7], [1088.4, 416.0, 0.7], [1089.0, 398.0, 0.65], [1092.0, 380.0, 0.6], [1147.4, 450.2, 0.55], [1146.0, 436.4, 0.5], [1162.0, 461.6, 0.5],
			[1163.4, 556.0, 0.5], [1167.0, 563.0, 0.55], [1169.4, 572.0, 0.5], [1172.6, 583.0, 0.5], [1190.6, 641.0, 0.7], [1196.6, 645.6, 0.6], [1201.4, 666.6, 0.45], [1205.4, 676.0, 0.45],
			[1007.0, 245.6, 0.9], [994.0, 288.0, 1.0], [990.0, 282.0, 1.05], [997.0, 296.0, 0.9], [986.0, 270.0, 0.95], [980.0, 262.0, 0.8], [966.0, 232.0, 0.9], [960.0, 238.0, 0.9], [985.0, 232.0, 0.7], [978.0, 222.0, 0.7], [957.0, 206.0, 0.7], [965.0, 212.0, 0.65], [943.0, 160.0, 0.7], [936.0, 150.0, 0.7], [946.0, 148.0, 0.6],
			[909.0, 34.0, 0.7], [905.0, 6.0, 0.8], [926.0, -24.0, 0.9], [940.0, -22.0, 0.8], [965.0, -28.0, 0.5]]:
		if float(e[2]) > 0.0:
			var p := _g(e)
			shade.append([_v(p, _gh(p) - 0.1), e[2]])
	for k in 60: # dải cây bụi giữa ngõ ven biển và mặt kè (Esri)
		var t := _rng.randf()
		var p := _g([lerpf(1164.6, 1175.6, t) + _rng.randf_range(-0.8, 0.9), lerpf(550.0, 588.0, t)])
		shrub.append([_v(p, _gh(p) + 0.0), _rng.randf_range(0.6, 1.25)])
	for k in 260: # cỏ, bụi quanh sân, sau bãi cát, quanh bể
		var e: Array = [[_rng.randf_range(1070.0, 1100.0), _rng.randf_range(365.0, 432.0)], [_rng.randf_range(948.0, 1002.0), _rng.randf_range(176.0, 262.0)], [_rng.randf_range(900.0, 944.0), _rng.randf_range(62.0, 160.0)], [_rng.randf_range(1078.0, 1112.0), _rng.randf_range(405.0, 455.0)]][k % 4]
		var p := _g(e)
		if terrain.fine_mask(p.x, p.y, 2) > 0 and k % 4 != 0 and k % 4 != 3 or _near_solid(p) or _gh(p) < 1.6:
			continue
		if k % 4 == 0 or k % 4 == 3:
			if absf(float(e[0]) - 1079.6) < 8.0 and absf(float(e[1]) - 403.0) < 14.0:
				continue
		shrub.append([_v(p, _gh(p) - 0.05), _rng.randf_range(0.35, 0.95)])
	_grow("BeoShore", shade, shrub)
	var spots := []
	for e: Array in [[1183.6, 657.4], [1183.0, 668.0], [1186.0, 679.0], [1198.6, 670.0], [1201.0, 683.0], [1022.0, 262.0], [1028.0, 272.0], [1004.0, 238.0], [986.0, 206.0], [972.0, 186.0], [946.0, 118.0], [943.6, 88.0], [1100.0, 372.0], [1086.0, 372.0]]:
		var p := _g(e)
		if _gh(p) > 0.8:
			var s := _rng.randf_range(0.72, 1.05)
			spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), _v(p, _gh(p) - 0.2)))
	if palm.size() == 2:
		Solids.trunks(spots, 0.22, 8.0)
		for lod in 2:
			_multi("BeoPalms%d" % lod, palm[lod], spots, 120.0, [0.0, 95.0][lod], [95.0, 1200.0][lod])
	# đá tảng dọc bờ đá
	var rocks := []
	for line: Array in [spec.get("rockN", []), spec.get("rockM", []), spec.get("rockS", [])]:
		for q: Array in _walk(_line(line), 1.15, 0.4):
			for m in 2:
				var p: Vector2 = q[0] + (q[1] as Vector2).orthogonal() * _rng.randf_range(-2.6, 2.6)
				var s := _rng.randf_range(0.5, 1.3) * (1.9 if _rng.randf() < 0.14 else 1.0)
				rocks.append(_spin(p, _gh(p) + 0.05 * s, s))
	for k in 26: # đá rời trên cát
		var p := _g([_rng.randf_range(950.0, 1036.0), 0.0])
		var t := (p.x - 950.0) / 86.0
		p.y = -(80.0 + 190.0 * pow(t, 0.9)) + _rng.randf_range(-3.0, 3.0)
		if _gh(p) > -0.6 and _gh(p) < 2.0:
			rocks.append(_spin(p, _gh(p), _rng.randf_range(0.2, 0.55)))
	var stone := Pbr.surface(Pbr.L_ROCK, 1.6, 0.9, 0.92)
	for k in 2:
		_multi("BeoRocks%d" % k, _rock_mesh(70 + k), rocks.filter(func(t: Transform3D) -> bool: return (int(absf(t.origin.x) * 10.0) & 1) == k), 90.0, 0.0, 420.0, false, PackedColorArray(), PackedColorArray(), stone)


func _near_solid(p: Vector2) -> bool:
	for h: Dictionary in spec.town.houses:
		if _g(h.ring[0]).distance_to(p) < 30.0:
			var r := PackedVector2Array()
			for q in h.ring:
				r.append(_g(q))
			for big in Geometry2D.offset_polygon(r, 1.6):
				if Geometry2D.is_point_in_polygon(p, big):
					return true
	for l: Dictionary in [spec.track, spec.side, spec.ramp]:
		var line := _line(l.p)
		for i in line.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p) < float(l.w) * 0.5 + 0.6:
				return true
	return false


func _folk() -> void:
	for e: Array in [[1000.0, 214.0], [985.0, 192.0], [1016.0, 240.0], [962.0, 128.0], [1026.0, 268.0]]:
		var p := _g(e)
		Crowd.add_group(_v(p, _gh(p)), 2 + _rng.randi() % 2, _rng)
	for e: Array in [[1124.0, 548.2, 2.9], [1138.0, 547.6, 2.9], [1150.0, 552.0, 3.0], [1190.0, 672.0, 2.6], [1186.0, 682.0, 2.6]]:
		Crowd.add_group(_v(_g(e), maxf(float(e[2]), _gh(_g(e)))), 2, _rng)
	var path := PackedVector3Array()
	for i in 9:
		var p := _g([957.0 + 7.0 * i, 112.0 + 14.0 * i])
		path.append(_v(p, _gh(p)))
	Crowd.add("nu_vay", path, 0.0, false, Color("d59ab0"))
	Crowd.add("nam_tre", PackedVector3Array([_v(_g([922.0, 40.0]), 2.9), _v(_g([938.0, 39.0]), 2.9)]), 0.0, false, Color("4a4c50"))
	_walk_on("Bến Bèo: lên ngõ ven biển phía bắc", [[1156.0, 541.0], [1161.4, 544.0], [1164.4, 566.0], [1167.4, 580.0], [1172.0, 591.0], [1178.0, 597.8], [1184.6, 601.2, 2.44], [1187.9, 606.0, 2.44], [1190.8, 620.0, 2.44], [1193.8, 626.4, 2.44], [1194.1, 630.0, 2.44], [1194.6, 634.6, 2.44]])
	_walk_on("Bến Bèo: vào sân quán mái đỏ", [[1150.0, 543.0], [1150.6, 550.0, 3.0], [1150.6, 555.6, 3.0], [1149.8, 560.4, 3.06]])
	_walk_on("Cái Bèo: đường đất xuống bãi cát", [[965.6, 372.0], [964.0, 362.0], [961.0, 344.0], [960.0, 319.0], [965.0, 304.0], [970.9, 294.0], [962.0, 268.0], [949.6, 248.0], [943.6, 221.0], [937.6, 192.0]])
	_walk_on("Cái Bèo: dọc bãi cát", [[956.0, 100.0], [962.0, 124.0], [972.0, 148.0], [986.0, 176.0], [998.0, 198.0], [1012.0, 222.0]])
