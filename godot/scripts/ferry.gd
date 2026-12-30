class_name Ferry
extends CaiVieng
## Phà hai đầu kiểu "Bay View Cát Bà" (58 x 15 m, ba tầng, báo VTC News và ảnh chụp 2025–2026): boong xe thông suốt, vòm trắng hai bên,
## cửa kính lục giác, khoang khách tầng hai (phà đang đỗ vào được: ghế nhựa xanh, sàn gỗ, quầy ăn nhẹ), buồng lái mái xanh da trời, bốn cột treo dây cầu dẫn.
## Sàn thanh ngang mòn vệt bánh, giàn dầm trắng, hành lang cột xiên, rào đỏ trắng: ảnh trên phà 2024–2026.
## Vị trí và hướng phà: ảnh Esri 01/2026. ESTIMATED: cao độ các tầng, bề dày kết cấu. TRANG TRÍ: xe và người trên phà.

const DECK := 1.55 # m trên mặt nước
const UPPER := 6.2
const TOP3 := 9.1
const WHITE := Color("eef0ef")
const RUST := Color("8a7f76")
const INK := Color("1f5fae")


func raise_fleet(noise: Texture2D, car_mat: Material) -> void:
	site = load_site()
	if site.is_empty():
		return
	_rng.seed = 6139
	_mats = materials(noise)
	_mats.erase("tile")
	_mats["tile"] = Pbr.surface(5.0, 3.0, 0.35, 0.7) # sơn boong chống trượt
	var pane := StandardMaterial3D.new() # kính khoang khách nhìn xuyên được
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(0.10, 0.17, 0.20, 0.30)
	pane.roughness = 0.06
	_mats["clear"] = pane
	night_mats = [_mats.bulb]
	_ramp_frame()
	var axis := Vector2(-0.819, -0.573).normalized()
	var land_at := _p(37.2, 25.6)
	var y0 := _ramp_y(25.6) + 0.10
	var docked := land_at + axis * (25.0 + 7.6)
	_part("FerryDock", _build.bind(docked, axis, "03", y0, true), 5000.0)
	_part("FerrySail", _build.bind(Vector2(-14395.0, -9732.0), Vector2(-0.93, 0.37), "01", INF, false), 5000.0)
	for k in site.moored.size(): # hai phà đỗ cạnh nhau trên sông, ảnh 01/2026
		var m: Array = site.moored[k]
		_part("FerryMoor%d" % k, _build.bind(_g(m), Vector2(m[2], -float(m[3])), "0%d" % (2 + 3 * k), INF, false), 5000.0)
	_part("FerryCabin", _cabin_inside.bind(docked, axis), 160.0)
	for c in get_children():
		if str(c.name).ends_with("_clear"):
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seats(docked, axis)
	_loads(docked, axis, car_mat)
	var t := _stand(docked, axis, -0.25)
	var up := UPPER + 0.2
	walk_paths.append(["Cái Viềng: boong xe lên khoang khách", PackedVector3Array([t * Vector3(-21.0, DECK, -3.6), t * Vector3(-21.1, DECK, -6.0), t * Vector3(-20.5, DECK, -6.45), t * Vector3(-14.9, up, -6.45), t * Vector3(-13.0, up, -6.3), t * Vector3(-12.4, up, 0.0), t * Vector3(-9.0, up, 0.0), t * Vector3(7.0, up, 0.0), t * Vector3(12.6, up, 0.0), t * Vector3(12.6, up, 6.6), t * Vector3(-12.0, up, 6.6)])])
	walk_paths.append(["Cái Viềng: từ dốc lên phà", PackedVector3Array([_q(37.2, 14.0, _ramp_y(14.0)), t * Vector3(-31.0, 0.9, 0.6), t * Vector3(-24.0, DECK, 0.6), t * Vector3(-14.0, DECK, 0.6), t * Vector3(18.0, DECK, 0.6)])])


func _build(p: Vector2, d: Vector2, number: String, ramp_to: float, walkable: bool) -> void:
	_xf = _stand(p, d, -0.25)
	# vỏ: mạn trên trắng, dải dưới xám ố gỉ
	_hull([[-25.0, 5.6, 4.6, DECK, 0.45], [-23.0, 6.9, 5.8, DECK, -0.5], [-20.0, 7.5, 6.9, DECK, -0.9], [20.0, 7.5, 6.9, DECK, -0.9], [23.0, 6.9, 5.8, DECK, -0.5], [25.0, 5.6, 4.6, DECK, 0.45]], WHITE, RUST, 0.62, "trim")
	for s: float in [-1.0, 1.0]: # con chạch và lốp chống va
		_box3("trim", Vector3(-20.0, 1.18, minf(s * 7.42, s * 7.66)), Vector3(20.0, 1.42, maxf(s * 7.42, s * 7.66)), Color("34373a"))
		for k in 12:
			_tire(Vector3(-19.0 + 3.45 * k, 0.78, s * 7.36), Vector3(0, 0, s), 0.48)
	# boong xe
	var plan := [[-25.0, 5.6], [-23.0, 6.9], [-20.0, 7.5], [20.0, 7.5], [23.0, 6.9], [25.0, 5.6]]
	for i in plan.size() - 1:
		var a: Array = plan[i]
		var b: Array = plan[i + 1]
		_quad("tile", Vector3(a[0], DECK, -a[1]), Vector3(b[0], DECK, -b[1]), Vector3(b[0], DECK, b[1]), Vector3(a[0], DECK, a[1]), Vector3.UP, Color("5d7266"))
	_solid(Vector3(-25.0, DECK, -7.0), Vector3(25.0, DECK, -7.0), Vector3(25.0, DECK, 7.0), Vector3(-25.0, DECK, 7.0))
	# thanh sắt ngang chống trượt, mòn sáng ở hai vệt bánh mỗi làn
	for k in 108:
		var x := -24.3 + 0.454 * k
		var w := 5.42 if absf(x) < 13.2 else lerpf(7.3, 5.5, clampf((absf(x) - 20.0) / 4.8, 0.0, 1.0))
		var cuts := [-w, -5.0, -4.2, -2.9, -2.1, -0.4, 0.4, 2.1, 2.9, 4.2, 5.0, w]
		for q in cuts.size() - 1:
			var worn := q in [1, 3, 5, 7, 9]
			var col := Color("8f948e") if worn else Color("6b7c72")
			var z0: float = cuts[q]
			var z1: float = cuts[q + 1]
			_quad("steel" if worn else "tile", Vector3(x - 0.035, DECK + 0.018, z0), Vector3(x + 0.035, DECK + 0.018, z0), Vector3(x + 0.035, DECK + 0.018, z1), Vector3(x - 0.035, DECK + 0.018, z1), Vector3.UP, col.darkened(0.06 * ((k * 7 + q) % 3)))
			for g: float in [-1.0, 1.0]:
				_quad("tile", Vector3(x + g * 0.035, DECK, z0), Vector3(x + g * 0.035, DECK, z1), Vector3(x + g * 0.035, DECK + 0.018, z1), Vector3(x + g * 0.035, DECK + 0.018, z0), Vector3(g, 0, 0), Color("4c5a52"))
	for z: float in [-1.75, 1.75]:
		for k in 14:
			_box3("paint", Vector3(-22.5 + 3.3 * k, DECK, z - 0.06), Vector3(-20.7 + 3.3 * k, DECK + 0.022, z + 0.06), Color("e3e0d2"))
	for x: float in [-24.4, 24.4]:
		for k in 11:
			_box3("paint", Vector3(x - 0.35, DECK, -5.2 + 1.0 * k), Vector3(x + 0.35, DECK + 0.024, -4.75 + 1.0 * k), Color("e0b62e"))
	for s: float in [-1.0, 1.0]:
		_side(s, number)
		_gallery(s)
	_superstructure(number, walkable)
	_fittings(walkable)
	for e: float in [-1.0, 1.0]:
		_ramp_gate(e, ramp_to if e < 0.0 else INF)
	_xf = Transform3D.IDENTITY


## Một mạn: be chắn sóng, khoang khách boong chính, vòm trắng, cửa kính lục giác, lan can.
func _side(s: float, number: String) -> void:
	var z := func(v: float) -> float: return v * s
	var bx := func(mat: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, col: Color, solid := false) -> void:
		_box3(mat, Vector3(x0, y0, minf(z0 * s, z1 * s)), Vector3(x1, y1, maxf(z0 * s, z1 * s)), col, solid)
	# be chắn sóng, thấp dần về hai đầu
	for e: float in [-1.0, 1.0]:
		var xs := [13.0, 17.0, 20.0, 23.0, 24.6]
		var zs := [7.42, 7.42, 7.42, 6.85, 5.9]
		var hs := [1.35, 1.25, 1.15, 1.05, 0.95]
		for i in 4:
			var a := Vector3(e * xs[i], DECK, s * zs[i])
			var b := Vector3(e * xs[i + 1], DECK, s * zs[i + 1])
			var n := Vector3(-(b - a).z, 0, (b - a).x).normalized()
			if n.z * s < 0.0:
				n = -n
			for f: float in [0.0, -0.14]:
				_quad("trim", a + n * f, b + n * f, b + n * f + Vector3.UP * hs[i + 1], a + n * f + Vector3.UP * hs[i], n if f == 0.0 else -n, WHITE)
			_quad("trim", a + Vector3.UP * hs[i], b + Vector3.UP * hs[i + 1], b - n * 0.14 + Vector3.UP * hs[i + 1], a - n * 0.14 + Vector3.UP * hs[i], Vector3.UP, INK)
			_wall_hit(a, b, 1.3)
	# khoang mạn từ -13 đến 13: vách ngoài, vách trong, ghế
	bx.call("trim", -13.0, 13.0, 7.30, 7.44, DECK, DECK + 1.1, WHITE)
	bx.call("trim", -13.0, 13.0, 5.55, 5.68, DECK, DECK + 1.0, WHITE)
	_wall_hit(Vector3(-13.0, DECK, s * 7.35), Vector3(13.0, DECK, s * 7.35), 3.0)
	_wall_hit(Vector3(-10.5, DECK, s * 5.6), Vector3(10.5, DECK, s * 5.6), 3.0)
	bx.call("trim", -13.0, 13.0, 5.50, 5.72, DECK + 3.25, UPPER, WHITE)
	for k in 9: # cột
		var x := -13.0 + 3.25 * k
		bx.call("trim", x - 0.09, x + 0.09, 5.52, 5.70, DECK, UPPER, WHITE)
	for k in 14:
		var x := -10.4 + 1.6 * k
		if absf(x) < 3.0:
			continue
		bx.call("trim", x - 0.5, x + 0.5, 6.75, 7.2, DECK + 0.42, DECK + 0.48, INK)
		bx.call("trim", x - 0.5, x + 0.5, 7.14, 7.24, DECK + 0.48, DECK + 0.95, INK)
	# vách kính lục giác lớn giữa mạn, viền trắng dày
	var hexa := func(rx: float, ry: float, off: float) -> Array:
		var c := Vector3(0, DECK + 2.62, s * (7.44 + off))
		return [c + Vector3(-rx, 0, 0), c + Vector3(-rx * 0.62, ry, 0), c + Vector3(rx * 0.62, ry, 0), c + Vector3(rx, 0, 0), c + Vector3(rx * 0.62, -ry, 0), c + Vector3(-rx * 0.62, -ry, 0)]
	bx.call("trim", -6.4, 6.4, 7.30, 7.44, DECK + 1.0, UPPER, WHITE)
	for q: Array in [[5.6, 1.66, 0.03, Color("d5dadd"), "trim"], [5.2, 1.42, 0.05, Color("16222a"), "glass"]]:
		var h: Array = hexa.call(q[0], q[1], q[2])
		_quad(q[4], h[0], h[1], h[2], h[3], Vector3(0, 0, s), q[3])
		_quad(q[4], h[0], h[3], h[4], h[5], Vector3(0, 0, s), q[3])
	for x: float in [-2.9, 0.0, 2.9]:
		_strut(Vector3(x, DECK + 1.25, s * 7.5), Vector3(x, DECK + 4.0, s * 7.5), 0.09, WHITE)
	# vòm trắng quét từ mũi lên tầng hai
	for e: float in [-1.0, 1.0]:
		var prev := Vector2(e * 21.8, DECK + 1.0)
		for k in range(1, 13):
			var t := k / 12.0
			var a := PI * 0.5 * t
			var cur := Vector2(e * (21.8 - 9.6 * sin(a) * 1.0), DECK + 1.0 + (UPPER + 0.25 - DECK - 1.0) * (1.0 - cos(a)) * 1.0)
			var th := lerpf(0.55, 1.15, t)
			var o := (cur - prev).orthogonal().normalized() * th * 0.5
			if o.y < 0.0:
				o = -o
			for zz: float in [7.46, 7.16]:
				_quad("trim", Vector3(prev.x - o.x, prev.y - o.y, zz * s), Vector3(cur.x - o.x, cur.y - o.y, zz * s), Vector3(cur.x + o.x, cur.y + o.y, zz * s), Vector3(prev.x + o.x, prev.y + o.y, zz * s), Vector3(0, 0, s if zz > 7.3 else -s), WHITE)
			for f: float in [-1.0, 1.0]:
				_quad("trim", Vector3(prev.x + o.x * f, prev.y + o.y * f, 7.46 * s), Vector3(cur.x + o.x * f, cur.y + o.y * f, 7.46 * s), Vector3(cur.x + o.x * f, cur.y + o.y * f, 7.16 * s), Vector3(prev.x + o.x * f, prev.y + o.y * f, 7.16 * s), Vector3(o.x * f, o.y * f, 0).normalized(), WHITE.darkened(0.05))
			prev = cur
		# cửa sổ mạn hai bên lục giác
		for k in 2:
			var x := e * (8.1 + 2.9 * k)
			bx.call("trim", x - 1.3, x + 1.3, 7.30, 7.44, DECK + 3.3, UPPER, WHITE)
	# chữ tên phà
	_label("BAY VIEW CAT BA %s" % number, Vector3(0, DECK + 0.55, s * 7.47), Vector3(0, 0, s), 0.72, 11.0, INK, 700.0, 10)
	# bè cứu sinh, phao tròn, lan can tầng hai
	for x: float in [-11.6, -9.8, 9.8, 11.6]:
		_tube(Vector3(x - 0.55, UPPER + 0.75, s * 7.0), Vector3(x + 0.55, UPPER + 0.75, s * 7.0), 0.33, 0.33, Color("f0efec"), "trim", 10)
		_box3("trim", Vector3(x - 0.6, UPPER + 0.38, s * 7.0 - 0.35), Vector3(x + 0.6, UPPER + 0.48, s * 7.0 + 0.35), Color("7d8488"))
	for x: float in [-12.4, -5.2, 5.2, 12.4]:
		_lifebuoy(Vector3(x, UPPER + 0.62, s * 7.42), Vector3(0, 0, s))
	_rail(Vector3(-14.5, UPPER + 0.2, s * 7.36), Vector3(14.5, UPPER + 0.2, s * 7.36))


func _lifebuoy(c: Vector3, n: Vector3) -> void:
	var x := n.cross(Vector3.UP).normalized()
	for k in 12:
		var u := x * cos(TAU * k / 12.0) + Vector3.UP * sin(TAU * k / 12.0)
		var v := x * cos(TAU * (k + 1) / 12.0) + Vector3.UP * sin(TAU * (k + 1) / 12.0)
		_quad("trim", c + u * 0.36 + n * 0.02, c + v * 0.36 + n * 0.02, c + v * 0.2 + n * 0.06, c + u * 0.2 + n * 0.06, n, Color("f0efea") if k % 3 == 0 else Color("e2602a"))


func _rail(a: Vector3, b: Vector3) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.6))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_tube(p, p + Vector3.UP * 1.05, 0.028, 0.028, WHITE, "trim", 5, false)
	for h: float in [0.38, 0.72, 1.05]:
		_strut(a + Vector3.UP * h, b + Vector3.UP * h, 0.05, WHITE)
	_wall_hit(a, b, 1.1)


func _superstructure(number: String, walkable: bool) -> void:
	# sàn tầng hai và dầm ngang
	_box3("trim", Vector3(-15.0, UPPER, -7.44), Vector3(15.0, UPPER + 0.2, 7.44), Color("dfe2e1"), true)
	for k in 9:
		_box3("trim", Vector3(-13.1 + 3.25 * k, UPPER - 0.32, -5.6), Vector3(-12.9 + 3.25 * k, UPPER, 5.6), Color("c9cdcc"))
	for k in 4:
		for z: float in [-2.8, 2.8]:
			_box3("bulb", Vector3(-11.6 + 7.2 * k, UPPER - 0.1, z - 0.1), Vector3(-10.4 + 7.2 * k, UPPER - 0.03, z + 0.1), Color("fff2d2"))
	# khoang khách tầng hai: kính tối chạy vòng, bo góc
	var f := UPPER + 0.2
	if walkable:
		_cabin_shell(f)
	else:
		_box3("trim", Vector3(-10.6, f, -5.9), Vector3(10.6, f + 0.95, 5.9), WHITE, true)
		_box3("glass", Vector3(-10.45, f + 0.95, -5.78), Vector3(10.45, f + 2.15, 5.78), Color("1b2930"), true)
		for e: float in [-1.0, 1.0]:
			_box3("trim", Vector3(minf(e * 10.6, e * 10.63), f, -0.75), Vector3(maxf(e * 10.6, e * 10.63), f + 2.1, 0.75), Color("c4cacb"))
	if walkable:
		for e: float in [-1.0, 1.0]:
			_box3("trim", Vector3(-10.6, f + 2.15, minf(e * 5.74, e * 5.9)), Vector3(10.6, TOP3, maxf(e * 5.74, e * 5.9)), WHITE)
			_box3("trim", Vector3(minf(e * 10.44, e * 10.6), f + 2.15, -5.9), Vector3(maxf(e * 10.44, e * 10.6), TOP3, 5.9), WHITE)
	else:
		_box3("trim", Vector3(-10.6, f + 2.15, -5.9), Vector3(10.6, TOP3, 5.9), WHITE)
	for k in 13:
		var x := -10.5 + 1.75 * k
		for s: float in [-1.0, 1.0]:
			_box3("trim", Vector3(x - 0.07, f + 0.95, s * 5.84 - 0.07), Vector3(x + 0.07, f + 2.15, s * 5.84 + 0.07), WHITE)
	for k in 7:
		var z := -5.8 + 1.933 * k
		if k == 3:
			continue
		for s: float in [-1.0, 1.0]:
			_box3("trim", Vector3(s * 10.52 - 0.07, f + 0.95, z - 0.07), Vector3(s * 10.52 + 0.07, f + 2.15, z + 0.07), WHITE)
	_box3("trim", Vector3(-11.6, TOP3, -6.6), Vector3(11.6, TOP3 + 0.16, 6.6), Color("dfe2e1"), true)
	_box3("trim", Vector3(-11.65, TOP3 + 0.0, -6.65), Vector3(11.65, TOP3 + 0.08, 6.65), INK)
	for e: float in [-1.0, 1.0]:
		_box3("trim", Vector3(minf(e * 15.0, e * 15.1), UPPER - 0.1, -4.9), Vector3(maxf(e * 15.0, e * 15.1), f + 0.78, 4.9), WHITE)
		_label("BAY VIEW CAT BA %s" % number, Vector3(e * 15.12, f + 0.30, 0), Vector3(e, 0, 0), 0.6, 9.2, INK, 600.0, 9)
		_rail(Vector3(e * 14.6, f, -7.3 * e), Vector3(e * 14.6, f, 5.92 * e)) # chừa lối cầu thang
		_rail(Vector3(e * 11.4, TOP3 + 0.16, -6.4), Vector3(e * 11.4, TOP3 + 0.16, 6.4))
		_rail(Vector3(-11.4, TOP3 + 0.16, e * 6.4), Vector3(11.4, TOP3 + 0.16, e * 6.4))
		# cầu thang từ boong xe lên tầng hai, sát mạn
		var a := Vector3(e * 20.6, DECK, e * 6.45)
		var b := Vector3(e * 15.0, UPPER + 0.2, e * 6.45)
		for k in 24:
			var c := a.lerp(b, (k + 0.5) / 24.0)
			_box3("trim", c + Vector3(-0.14, -0.03, -0.45), c + Vector3(0.14, 0.02, 0.45), Color("aeb5b6"))
		for z: float in [-0.48, 0.48]:
			_strut(a + Vector3(0, 0.05, z), b + Vector3(0, -0.05, z), 0.14, WHITE)
			_strut(a + Vector3(0, 1.0, z), b + Vector3(0, 1.0, z), 0.05, WHITE)
			for k in 7:
				var c := a.lerp(b, k / 6.0) + Vector3(0, 0, z)
				_tube(c, c + Vector3.UP * 1.0, 0.022, 0.022, WHITE, "trim", 5, false)
		_solid(a + Vector3(0, 0, -0.48), a + Vector3(0, 0, 0.48), b + Vector3(0, 0, 0.48), b + Vector3(0, 0, -0.48))
	# buồng lái: kính nghiêng, mái xanh da trời sọc trắng
	var w := TOP3 + 0.16
	_box3("trim", Vector3(-3.4, w, -3.3), Vector3(3.4, w + 1.0, 3.3), WHITE, true)
	_extrude("glass", PackedVector2Array([Vector2(-3.3, w + 1.0), Vector2(3.3, w + 1.0), Vector2(3.75, w + 2.15), Vector2(-3.75, w + 2.15)]), 3.35, Color("18252c"))
	for x: float in [-3.5, -1.2, 1.2, 3.5]:
		for s: float in [-1.0, 1.0]:
			_strut(Vector3(x * 0.95, w + 1.0, s * 3.36), Vector3(x * 1.06, w + 2.15, s * 3.38), 0.1, WHITE)
	var roof := PackedVector2Array([Vector2(-4.7, w + 2.15), Vector2(4.7, w + 2.15), Vector2(4.4, w + 2.42), Vector2(1.6, w + 2.95), Vector2(-1.6, w + 2.95), Vector2(-4.4, w + 2.42)])
	_extrude("trim", roof, 4.1, Color("5bb2de"), 0.7)
	for e: float in [-1.0, 1.0]:
		for z: float in [-2.2, -0.7, 0.7, 2.2]:
			_strut(Vector3(e * 4.35, w + 2.46, z), Vector3(e * 1.65, w + 2.98, z), 0.22, Color("f2f5f6"))
	# cột radar, cờ, còi
	_tube(Vector3(0, w + 2.9, 0), Vector3(0, w + 7.2, 0), 0.11, 0.05, WHITE, "trim", 8)
	_strut(Vector3(0, w + 5.0, -1.3), Vector3(0, w + 5.0, 1.3), 0.07, WHITE)
	_box3("trim", Vector3(-0.12, w + 4.1, -0.9), Vector3(0.12, w + 4.28, 0.9), Color("d9dcdc"))
	_quad("plain", Vector3(-0.05, w + 7.0, 0), Vector3(-1.75, w + 6.92, 0.2), Vector3(-1.75, w + 5.86, 0.2), Vector3(-0.05, w + 5.94, 0), Vector3(0, 0, 1), Color("d0241c"))
	for s: float in [-1.0, 1.0]:
		var m := Vector3(-0.9, w + 6.43, 0.1 + 0.05 * s)
		for k in 5:
			var a0 := TAU * k / 5.0
			var tip := m + Vector3(sin(a0), cos(a0), 0) * 0.32
			_tri("plain", m, m + Vector3(sin(a0 - 0.628), cos(a0 - 0.628), 0) * 0.13, tip, Vector3(0, 0, s), Color("ffd23c"))
			_tri("plain", m, tip, m + Vector3(sin(a0 + 0.628), cos(a0 + 0.628), 0) * 0.13, Vector3(0, 0, s), Color("ffd23c"))
	for z: float in [-4.6, 4.6]:
		_tube(Vector3(-7.4, w, z), Vector3(-7.6, w + 2.2, z), 0.34, 0.30, Color("e9ecec"), "trim", 10)
		_tube(Vector3(-7.6, w + 2.2, z), Vector3(-7.65, w + 2.7, z), 0.31, 0.28, Color("2c3033"), "trim", 10)
	for k in 6:
		_box3("trim", Vector3(5.0 + 0.95 * k, w, -1.6), Vector3(5.7 + 0.95 * k, w + 0.75, 1.6), Color("d3d8d8"))


## Cầu dẫn ở một đầu phà: hạ xuống dốc (`to` = cao độ thế giới của mép ngoài) hoặc dựng lên khi chạy; hai cột trắng chỏm đen treo dây.
func _ramp_gate(e: float, to: float) -> void:
	var hinge := Vector3(e * 25.0, DECK, 0)
	var L := 7.6
	var rise := sin(deg_to_rad(38.0)) * L
	if to < INF:
		rise = to + 0.25 - DECK
	var out := sqrt(L * L - rise * rise)
	var tip := hinge + Vector3(e * out, rise, 0)
	var along := (tip - hinge).normalized()
	var up := Vector3(-along.y * e, absf(along.x), 0).normalized()
	const HALF := 4.4
	for f in 2: # mặt trên có gân, mặt dưới dầm
		var o := up * (0.0 if f == 0 else -0.28)
		_quad("tile" if f == 0 else "trim", hinge + o + Vector3(0, 0, -HALF), tip + o * 0.4 + Vector3(0, 0, -HALF), tip + o * 0.4 + Vector3(0, 0, HALF), hinge + o + Vector3(0, 0, HALF), up if f == 0 else -up, Color("6d6f6c") if f == 0 else Color("7f7a72"))
	for z: float in [-HALF, HALF]:
		_quad("trim", hinge + Vector3(0, 0, z), tip + Vector3(0, 0, z), tip - up * 0.11 + Vector3(0, 0, z), hinge - up * 0.28 + Vector3(0, 0, z), Vector3(0, 0, signf(z)), Color("d9b13a"))
		_strut(hinge + up * 0.12 + Vector3(0, 0, z * 0.97), tip + up * 0.08 + Vector3(0, 0, z * 0.97), 0.16, Color("e0b62e"))
	_quad("trim", tip + Vector3(0, 0, -HALF), tip + Vector3(0, 0, HALF), tip - up * 0.11 + Vector3(0, 0, HALF), tip - up * 0.11 + Vector3(0, 0, -HALF), Vector3(e, 0, 0), Color("4c4a46"))
	for k in 17:
		var c := hinge.lerp(tip, (k + 0.7) / 17.6) + up * 0.02
		_strut(c + Vector3(0, 0, -HALF * 0.94), c + Vector3(0, 0, HALF * 0.94), 0.05, Color("8b8c86"))
	_solid(hinge + Vector3(0, 0, -HALF), tip + Vector3(0, 0, -HALF), tip + Vector3(0, 0, HALF), hinge + Vector3(0, 0, HALF))
	if to == INF: # dựng lên: chặn lối ra
		_wall_hit(hinge + Vector3(0, 0, -5.6), hinge + Vector3(0, 0, 5.6), 2.0)
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(e * 22.6, DECK, s * 6.35)
		_box3("trim", foot + Vector3(-0.35, 0, -0.35), foot + Vector3(0.35, 6.7, 0.35), WHITE, true)
		_box3("trim", foot + Vector3(-0.40, 6.7, -0.40), foot + Vector3(0.40, 7.9, 0.40), Color("222527"))
		_box3("trim", foot + Vector3(-0.44, 5.9, -0.44), foot + Vector3(0.44, 6.1, 0.44), INK)
		_strut(foot + Vector3(e * 0.4, 7.4, 0), hinge.lerp(tip, 0.86) + Vector3(0, 0.1, s * HALF * 0.97), 0.055, Color("2b2d2f"))
		_strut(foot + Vector3(-e * 0.4, 7.3, 0), Vector3(e * 14.8, UPPER + 0.3, s * 6.9), 0.055, Color("2b2d2f"))
		for q: float in [0.30, 0.58]: # dây chằng phụ tới cầu dẫn
			_strut(foot + Vector3(e * 0.4, 7.2 - q, 0), hinge.lerp(tip, q) + Vector3(0, 0.1, s * HALF * 0.97), 0.035, Color("2b2d2f"))
		for k in 5: # chỏm đen vuốt tròn trên cột
			_tube(foot + Vector3(0, 7.9 + 0.09 * k, 0), foot + Vector3(0, 7.99 + 0.09 * k, 0), 0.40 * cos(k * 0.30), 0.40 * cos((k + 1) * 0.30), Color("222527"), "trim", 12, k == 4)
		for k in 12: # bậc trèo trên cột
			_strut(foot + Vector3(-e * 0.42, 0.6 + 0.42 * k, -0.16), foot + Vector3(-e * 0.42, 0.6 + 0.42 * k, 0.16), 0.03, Color("9aa1a4"))
		_box3("steel", foot + Vector3(-e * 0.75 - 0.25, 0, -0.3), foot + Vector3(-e * 0.75 + 0.25, 0.55, 0.3), Color("3f5f55")) # tời
		_tube(foot + Vector3(-e * 0.75, 0.75, -0.34), foot + Vector3(-e * 0.75, 0.75, 0.34), 0.20, 0.20, Color("6d7174"), "steel", 12)
		_box3("bulb", foot + Vector3(e * 0.42 - 0.08, 6.25, -0.22), foot + Vector3(e * 0.42 + 0.08, 6.55, 0.22), Color("fff0cc"))


## Xe và khách trên phà đang đỗ.
func _loads(p: Vector2, d: Vector2, car_mat: Material) -> void:
	var t := _stand(p, d, -0.25)
	var maker := StreetDetails.new()
	var cars := []
	for q: Array in [[4.0, -3.5, 0], [10.4, -3.5, 1], [16.4, -3.4, 2], [5.0, 3.6, 1], [11.4, 3.5, 0], [-2.6, 3.6, 2]]:
		cars.append([t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(q[0], DECK + 0.01, q[1])), maker._car_color(_rng), q[2]])
	_cars_fine(cars, car_mat, true)
	maker.free()
	var bikes: Array = []
	for k in 7:
		bikes.append(t * Transform3D(Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.1, 0.1)), Vector3(-9.0 + 0.95 * k, DECK, -4.5 + 0.5 * (k % 2))))
	_bikes_fine(bikes, car_mat, "FerryBikes", true)
	Crowd.add_group(t * Vector3(12.6, UPPER + 0.2, 6.3), 3, _rng)
	Crowd.add_group(t * Vector3(-13.6, UPPER + 0.2, -3.4), 2, _rng)
	Crowd.add("nam_so_mi", PackedVector3Array([t * Vector3(9.6, UPPER + 0.2, -3.4)]), 0.6, false, Color("2b5fa8")) # người bán quầy
	Crowd.add("nam_so_mi", PackedVector3Array([t * Vector3(-21.0, DECK, 4.6)]), 1.2, false, Color("e2702a"))


## Hành lang mạn: cột xiên chữ Y, trần có dầm, đèn, tủ cứu hỏa, tủ áo phao, ống nước, biển nhỏ (ảnh trên boong).
func _gallery(s: float) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z * s)
	for k in 9:
		var x := -13.0 + 3.25 * k
		for g: float in [-1.0, 1.0]:
			if absf(x + g * 0.8) < 13.2:
				_strut(at.call(x, DECK + 3.0, 5.6), at.call(x + g * 0.75, UPPER - 0.05, 5.6), 0.11, WHITE)
		_strut(at.call(x, DECK + 3.3, 5.68), at.call(x, UPPER - 0.05, 6.5), 0.10, WHITE)
		_strut(at.call(x, UPPER - 0.09, 5.6), at.call(x, UPPER - 0.09, 7.4), 0.14, Color("d3d7d6"))
	for z: float in [5.9, 6.25]:
		_tube(at.call(-12.8, UPPER - 0.22, z), at.call(12.8, UPPER - 0.22, z), 0.045, 0.045, Color("b8342a") if z < 6.0 else Color("d6dad9"), "trim", 6, false)
	for k in 6:
		var c: Vector3 = at.call(-10.0 + 4.0 * k, UPPER - 0.13, 6.6)
		_box3("bulb", c + Vector3(-0.45, -0.05, -0.06), c + Vector3(0.45, 0, 0.06), Color("fff2d2"))
	for x: float in [-9.75, 3.25]: # tủ cứu hỏa đỏ, bình
		var c: Vector3 = at.call(x + 0.55, DECK + 0.55, 5.48)
		_box3("trim", c + Vector3(-0.32, 0, -0.10), c + Vector3(0.32, 0.80, 0.10), Color("b8342a"))
		_box3("trim", c + Vector3(-0.22, 0.2, -s * 0.10 - 0.012), c + Vector3(0.22, 0.6, -s * 0.10 + 0.012), Color("e9e9e4"))
		_tube(c + Vector3(0.55, -0.52, 0), c + Vector3(0.55, 0.0, 0), 0.08, 0.075, Color("b8342a"), "trim", 10)
	for x: float in [-4.6, 9.2]: # tủ áo phao cam
		var c: Vector3 = at.call(x, DECK, 7.0)
		_box3("trim", c + Vector3(-0.7, 0, -0.22), c + Vector3(0.7, 1.15, 0.22), Color("e8762e"))
		for q in 2:
			_box3("trim", c + Vector3(-0.64 + 0.66 * q, 0.08, -s * 0.22 - 0.012), c + Vector3(-0.02 + 0.66 * q, 1.07, -s * 0.22 + 0.012), Color("f08a3c"))
		_label("ÁO PHAO", c + Vector3(0, 0.62, -s * 0.245), Vector3(0, 0, -s), 0.20, 1.2, WHITE, 40.0, 3)
	for q: Array in [[-6.9, "CẤM HÚT THUỐC", "b8342a"], [6.2, "TẮT MÁY, KÉO PHANH TAY", "1f5fae"], [-0.2, "LỐI LÊN KHOANG KHÁCH", "2f7a4a"]]:
		var c: Vector3 = at.call(q[0], DECK + 2.62, 5.50)
		_box3("trim", c + Vector3(-0.95, -0.17, -0.02), c + Vector3(0.95, 0.17, 0.02), Color(q[2]))
		_label(q[1], c + Vector3(0, 0, -s * 0.03), Vector3(0, 0, -s), 0.19, 1.75, WHITE, 45.0, 3)
	# mạn ngoài: lỗ lấy sáng, ống thoát nước, vệt gỉ, thước mớn nước, thanh đứng con chạch
	for k in 15:
		var x := -18.2 + 2.6 * k
		_box3("trim", Vector3(x - 0.05, 0.75, minf(s * 7.40, s * 7.60)), Vector3(x + 0.05, 1.42, maxf(s * 7.40, s * 7.60)), Color("2d3032"))
		if k % 3 == 1:
			var c := Vector3(x + 1.3, 1.02, s * 7.452)
			_tube(c - Vector3(0, 0, s * 0.02), c + Vector3(0, 0, s * 0.05), 0.09, 0.09, Color("6a625a"), "trim", 10)
			_quad("trim", c + Vector3(-0.07, -0.08, 0.0), c + Vector3(0.07, -0.08, 0.0), c + Vector3(0.03, -0.42, -s * 0.012), c + Vector3(-0.03, -0.42, -s * 0.012), Vector3(0, 0, s), Color("7a5136"))
	for e: float in [-1.0, 1.0]:
		for k in 5:
			_box3("trim", Vector3(e * 19.4 - 0.12, 0.70 + 0.13 * k, minf(s * 7.38, s * 7.50)), Vector3(e * 19.4 + (0.12 if k % 2 else 0.0), 0.74 + 0.13 * k, maxf(s * 7.38, s * 7.50)), WHITE)


## Đồ trên boong: giàn dầm trắng dưới sàn tầng hai, ống, cọc bích, xích, rào đỏ trắng, chèn bánh, thùng rác, bảng nội quy.
func _fittings(walkable: bool) -> void:
	for z: float in [-4.6, -2.3, 0.0, 2.3, 4.6]:
		_box3("trim", Vector3(-14.6, UPPER - 0.24, z - 0.05), Vector3(14.6, UPPER, z + 0.05), Color("d6dad9"))
		_box3("trim", Vector3(-14.6, UPPER - 0.26, z - 0.12), Vector3(14.6, UPPER - 0.23, z + 0.12), Color("e2e5e4"))
	for k in 17:
		if k % 2:
			_box3("trim", Vector3(-13.04 + 1.625 * k, UPPER - 0.16, -5.6), Vector3(-12.96 + 1.625 * k, UPPER, 5.6), Color("cfd3d2"))
	for z: float in [-3.5, -3.3, 3.4]:
		_tube(Vector3(-14.2, UPPER - 0.36, z), Vector3(14.2, UPPER - 0.36, z), 0.04, 0.04, [Color("b8342a"), Color("3a7a4a"), Color("d6dad9")][int(z > 0.0) * 2 + int(z == -3.3)], "trim", 6, false)
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var c := Vector3(e * 21.5, DECK, s * 6.75) # cọc bích đôi
			for q: float in [-0.28, 0.28]:
				_tube(c + Vector3(q, 0, 0), c + Vector3(q, 0.48, 0), 0.10, 0.10, Color("2b2e30"), "steel", 10, false)
				_tube(c + Vector3(q, 0.48, 0), c + Vector3(q, 0.56, 0), 0.14, 0.14, Color("d9b13a"), "steel", 10)
			for r in 4: # vòng chão quấn số 8
				_strut(c + Vector3(-0.36, 0.14 + 0.06 * r, 0.10), c + Vector3(0.36, 0.17 + 0.06 * r, -0.10), 0.05, Color("c2b48a"))
				_strut(c + Vector3(-0.36, 0.17 + 0.06 * r, -0.10), c + Vector3(0.36, 0.14 + 0.06 * r, 0.10), 0.05, Color("b5a67c"))
			_box3("wood", Vector3(e * 18.0 - 0.18, DECK, s * 5.2 - 0.12), Vector3(e * 18.0 + 0.18, DECK + 0.16, s * 5.2 + 0.12), Color("a5793f")) # chèn bánh
	# rào đỏ trắng hai đầu boong: đầu vào bờ mở hé, đầu ngoài khép kín (ảnh)
	var base := _xf
	for q: Array in [[23.6, -3.2, PI * 0.5], [23.6, -1.1, PI * 0.5], [23.6, 1.1, PI * 0.5], [23.6, 3.2, PI * 0.5]] + ([[-21.6, 5.3, 0.0]] if walkable else [[-23.6, -3.2, PI * 0.5], [-23.6, -1.1, PI * 0.5], [-23.6, 1.1, PI * 0.5], [-23.6, 3.2, PI * 0.5]]):
		_xf = base * Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], DECK, q[1]))
		_fence_local(int(absf(q[1])))
	_xf = base
	for x: float in [-13.6, 13.6]:
		_box3("trim", Vector3(x - 0.25, DECK, 5.75), Vector3(x + 0.25, DECK + 0.8, 6.2), Color("2f8a4a"))
	# nóc: chảo, đèn pha, cục nóng, phao bè, đèn hiệu đỏ xanh
	var w := TOP3 + 0.16
	for s: float in [-1.0, 1.0]:
		_box3("bulb", Vector3(-3.5, w + 1.9, s * 3.55 - 0.08), Vector3(-3.3, w + 2.05, s * 3.55 + 0.08), Color("c8372c") if s > 0.0 else Color("2f9a4f"))
		_tube(Vector3(-4.3, w + 2.75, s * 1.4), Vector3(-4.62, w + 2.78, s * 1.4), 0.13, 0.17, Color("d9dcdc"), "trim", 10)
		for k in 3:
			var c := Vector3(-9.8 + 1.3 * k, w, s * 3.0)
			_box3("trim", c + Vector3(-0.42, 0.06, -0.17), c + Vector3(0.42, 0.68, 0.17), Color("e6e8e5"))
			_tube(c + Vector3(-0.08, 0.37, s * 0.165), c + Vector3(-0.08, 0.37, s * 0.18), 0.24, 0.24, Color("3a3e41"), "trim", 12)
	for x: float in [-10.6, 10.6]:
		_lifebuoy(Vector3(x, w + 0.62, 6.46), Vector3(0, 0, 1))
		_lifebuoy(Vector3(x, w + 0.62, -6.46), Vector3(0, 0, -1))
	_strut(Vector3(0.6, w + 2.9, 1.2), Vector3(0.6, w + 5.4, 1.2), 0.025, Color("d9dcdc"))
	_strut(Vector3(0.6, w + 2.9, -1.2), Vector3(0.6, w + 6.0, -1.2), 0.025, Color("d9dcdc"))


## Vỏ khoang khách vào được: vách chân, cột kính, kính trong suốt, cửa giữa hai đầu khoang.
func _cabin_shell(f: float) -> void:
	for s: float in [-1.0, 1.0]:
		_box3("trim", Vector3(-10.6, f, minf(s * 5.74, s * 5.9)), Vector3(10.6, f + 0.95, maxf(s * 5.74, s * 5.9)), WHITE)
		_quad("clear", Vector3(-10.5, f + 0.95, s * 5.84), Vector3(10.5, f + 0.95, s * 5.84), Vector3(10.5, f + 2.15, s * 5.84), Vector3(-10.5, f + 2.15, s * 5.84), Vector3(0, 0, s), Color.WHITE)
		_wall_hit(Vector3(-10.6, f, s * 5.84), Vector3(10.6, f, s * 5.84), 2.6)
		for e: float in [-1.0, 1.0]:
			var x0 := minf(e * 10.44, e * 10.6)
			var x1 := maxf(e * 10.44, e * 10.6)
			_box3("trim", Vector3(x0, f, minf(s * 0.8, s * 5.9)), Vector3(x1, f + 0.95, maxf(s * 0.8, s * 5.9)), WHITE)
			_quad("clear", Vector3(e * 10.52, f + 0.95, s * 0.8), Vector3(e * 10.52, f + 0.95, s * 5.8), Vector3(e * 10.52, f + 2.15, s * 5.8), Vector3(e * 10.52, f + 2.15, s * 0.8), Vector3(e, 0, 0), Color.WHITE)
			_box3("trim", Vector3(x0, f, minf(s * 0.72, s * 0.86)), Vector3(x1, f + 2.15, maxf(s * 0.72, s * 0.86)), INK)
			_wall_hit(Vector3(e * 10.52, f, s * 0.8), Vector3(e * 10.52, f, s * 5.84), 2.6)
			# cánh cửa kính mở ép vào vách
			_box3("trim", Vector3(minf(e * 10.62, e * 10.66), f + 0.04, minf(s * 0.9, s * 1.62)), Vector3(maxf(e * 10.62, e * 10.66), f + 2.1, maxf(s * 0.9, s * 1.62)), Color("c4cacb"))
	for e: float in [-1.0, 1.0]:
		_label("KHOANG HÀNH KHÁCH", Vector3(e * 10.615, f + 2.40, 0), Vector3(e, 0, 0), 0.24, 3.2, INK, 90.0, 5)


## Trong khoang: sàn gỗ nâu, trần trắng đèn tròn, máy lạnh, quầy ăn nhẹ mặt đá đen lam gỗ, ti vi, tủ áo phao, bảng hướng dẫn.
func _cabin_inside(p: Vector2, d: Vector2) -> void:
	_xf = _stand(p, d, -0.25)
	var f := UPPER + 0.2
	_quad("wood", Vector3(-10.4, f + 0.006, -5.7), Vector3(10.4, f + 0.006, -5.7), Vector3(10.4, f + 0.006, 5.7), Vector3(-10.4, f + 0.006, 5.7), Vector3.UP, Color("2e2018"))
	for k in 38: # ván sàn dọc
		var z := -5.7 + 0.30 * k
		_quad("wood", Vector3(-10.4, f + 0.012, z), Vector3(10.4, f + 0.012, z), Vector3(10.4, f + 0.012, z + 0.292), Vector3(-10.4, f + 0.012, z + 0.292), Vector3.UP, Color("8a5f3f").lightened(0.05 * ((k * 5) % 4)))
	var top := f + 2.66
	_quad("trim", Vector3(-10.4, top, -5.74), Vector3(10.4, top, -5.74), Vector3(10.4, top, 5.74), Vector3(-10.4, top, 5.74), Vector3.DOWN, Color("f3f3ef"))
	for z: float in [-3.9, 0.0, 3.9]:
		for k in 9:
			_tube(Vector3(-9.2 + 2.3 * k, top - 0.002, z), Vector3(-9.2 + 2.3 * k, top - 0.025, z), 0.12, 0.12, Color("fff4da"), "bulb", 10)
	for z: float in [-1.95, 1.95]:
		_box3("trim", Vector3(-10.3, top - 0.05, z - 0.03), Vector3(10.3, top, z + 0.03), Color("cfd4d4"))
		for x: float in [-6.4, 3.2]: # máy lạnh âm trần
			_box3("trim", Vector3(x - 0.45, top - 0.05, z - 0.45), Vector3(x + 0.45, top, z + 0.45), Color("fafaf7"))
			for g: float in [-0.32, 0.32]:
				_box3("trim", Vector3(x - 0.3, top - 0.06, z + g - 0.03), Vector3(x + 0.3, top - 0.05, z + g + 0.03), Color("7a8084"))
				_box3("trim", Vector3(x + g - 0.03, top - 0.06, z - 0.3), Vector3(x + g + 0.03, top - 0.05, z + 0.3), Color("7a8084"))
	for s: float in [-1.0, 1.0]: # ốp chân tường gỗ, bậu cửa
		_box3("wood", Vector3(-10.4, f, minf(s * 5.70, s * 5.74)), Vector3(10.4, f + 0.88, maxf(s * 5.70, s * 5.74)), Color("a9764b"))
		_box3("trim", Vector3(-10.4, f + 0.88, minf(s * 5.62, s * 5.74)), Vector3(10.4, f + 0.95, maxf(s * 5.62, s * 5.74)), Color("e8e8e3"))
	# quầy ăn nhẹ góc đông bắc
	_box3("wood", Vector3(7.9, f, -5.0), Vector3(8.35, f + 1.0, -1.6), Color("4a3a30"), true)
	for k in 22:
		_box3("wood", Vector3(7.85, f + 0.06, -4.96 + 0.155 * k), Vector3(7.9, f + 0.94, -4.88 + 0.155 * k), Color("b98252"))
	_box3("steel", Vector3(7.78, f + 1.0, -5.05), Vector3(8.45, f + 1.05, -1.55), Color("1d1f22"))
	_box3("clear", Vector3(7.95, f + 1.05, -4.7), Vector3(8.35, f + 1.42, -3.3), Color.WHITE)
	var snack := [Color("d94a3a"), Color("e8c23c"), Color("4a9a5a"), Color("e88a3a"), Color("3f7fc0")]
	for k in 8:
		_box3("trim", Vector3(8.05, f + 1.05, -4.62 + 0.16 * k), Vector3(8.27, f + 1.17 + 0.05 * (k % 3), -4.50 + 0.16 * k), snack[k % 5])
	_box3("trim", Vector3(8.0, f + 1.05, -2.5), Vector3(8.3, f + 1.36, -2.15), Color("2b2e31")) # máy tính tiền
	_box3("glass", Vector3(7.98, f + 1.14, -2.47), Vector3(8.0, f + 1.33, -2.18), Color("8fc0d0"))
	for r in 4:
		_box3("wood", Vector3(10.05, f + 0.9 + 0.4 * r, -5.0), Vector3(10.4, f + 0.93 + 0.4 * r, -1.6), Color("b98252"))
		for k in 20:
			if (k * 3 + r) % 7:
				_box3("trim", Vector3(10.12, f + 0.93 + 0.4 * r, -4.94 + 0.166 * k), Vector3(10.34, f + 1.08 + 0.4 * r + 0.04 * ((k + r) % 4), -4.82 + 0.166 * k), snack[(k * 2 + r) % 5])
	_box3("trim", Vector3(9.7, f, -5.68), Vector3(10.4, f + 1.85, -5.08), Color("c23a2c"), true) # tủ mát
	_box3("glass", Vector3(9.68, f + 0.35, -5.6), Vector3(9.70, f + 1.6, -5.16), Color("9dbcc5"))
	_box3("trim", Vector3(7.84, f + 2.2, -5.0), Vector3(7.92, f + 2.55, -1.6), INK)
	_label("NƯỚC - MÌ - CÀ PHÊ", Vector3(7.82, f + 2.37, -3.3), Vector3.LEFT, 0.24, 3.2, WHITE, 60.0, 4)
	# ti vi, đồng hồ, bảng hướng dẫn mặc áo phao, tủ áo phao, thùng rác, bình chữa cháy
	for s: float in [-1.0, 1.0]:
		_box3("trim", Vector3(-10.40, f + 1.62, s * 3.4 - 0.62), Vector3(-10.32, f + 2.34, s * 3.4 + 0.62), Color("17191c"))
		_box3("glass", Vector3(-10.32, f + 1.67, s * 3.4 - 0.57), Vector3(-10.31, f + 2.29, s * 3.4 + 0.57), Color("5f9fc4"))
	_box3("trim", Vector3(10.30, f, 1.3), Vector3(10.42, f + 2.0, 3.3), Color("e8762e"))
	for k in 3:
		_box3("trim", Vector3(10.27, f + 0.08 + 0.64 * k, 1.38), Vector3(10.30, f + 0.66 + 0.64 * k, 3.22), Color("f08a3c"))
	_label("ÁO PHAO CỨU SINH", Vector3(10.255, f + 1.62, 2.3), Vector3.LEFT, 0.20, 1.7, WHITE, 50.0, 4)
	_box3("trim", Vector3(10.38, f + 0.98, 3.7), Vector3(10.42, f + 2.1, 5.2), Color("f1f1ec"))
	for k in 6:
		_box3("trim", Vector3(10.365, f + 1.18 + 0.38 * (k / 3), 3.80 + 0.46 * (k % 3)), Vector3(10.38, f + 1.46 + 0.38 * (k / 3), 4.18 + 0.46 * (k % 3)), Color("3f7fc0") if k % 2 else Color("e8762e"))
	_box3("trim", Vector3(-10.35, f, 1.0), Vector3(-9.95, f + 0.7, 1.4), Color("2f8a4a"))
	_tube(Vector3(-10.2, f + 0.02, -1.15), Vector3(-10.2, f + 0.5, -1.15), 0.08, 0.075, Color("b8342a"), "trim", 10)
	# va chạm theo khối ghế
	for q: Array in [[0.95, 3.05], [3.85, 5.45]]:
		for s: float in [-1.0, 1.0]:
			for x: float in [-8.25, 6.4 if s < 0.0 else 8.3]:
				_wall_hit(Vector3(x, f, s * float(q[0])), Vector3(x, f, s * float(q[1])), 0.9)
			for z: float in q:
				_wall_hit(Vector3(-8.25, f, s * z), Vector3(6.4 if s < 0.0 else 8.3, f, s * z), 0.9)


## Ghế nhựa đúc xanh, xám trên khung sắt, từng hàng quay về mũi bờ.
func _seats(p: Vector2, d: Vector2) -> void:
	var t := _stand(p, d, -0.25)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shell := [Vector2(0.24, 0.40), Vector2(0.20, 0.44), Vector2(-0.14, 0.41), Vector2(-0.21, 0.48), Vector2(-0.27, 0.86), Vector2(-0.30, 0.90)] # mặt cắt lòng ghế
	for k in shell.size() - 1:
		var a: Vector2 = shell[k]
		var b: Vector2 = shell[k + 1]
		var n := (b - a).orthogonal()
		if n.y < 0.0:
			n = -n
		var n3 := Vector3(0, n.y, n.x).normalized()
		var v := [Vector3(-0.23, a.y, a.x), Vector3(0.23, a.y, a.x), Vector3(0.23, b.y, b.x), Vector3(-0.23, b.y, b.x)]
		for f in 2: # hai mặt
			for i: int in ([0, 1, 2, 0, 2, 3] if f == 0 else [0, 2, 1, 0, 3, 2]):
				st.set_color(Color.WHITE)
				st.set_normal(n3 if f == 0 else -n3)
				st.add_vertex(v[i] - n3 * 0.015 * f)
	for x: float in [-0.18, 0.18]:
		CarModels._rod(st, Vector3(x, 0, 0.12), Vector3(x, 0.42, 0.05), 0.03, Color(0.25, 0.26, 0.27))
		CarModels._rod(st, Vector3(x, 0, -0.18), Vector3(x, 0.42, -0.10), 0.03, Color(0.25, 0.26, 0.27))
	st.index()
	var list := []
	var tint := PackedColorArray()
	for r in 17:
		for z: float in [1.2, 1.7, 2.2, 2.7, 4.1, 4.6, 5.1]:
			for s: float in [-1.0, 1.0]:
				var x := -7.9 + 0.98 * r
				if s < 0.0 and x > 6.2:
					continue
				list.append(t * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, UPPER + 0.21, s * z)))
				tint.append(Color("2f6fc0") if r % 4 else Color("9fa6ab"))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.45
	_multi("FerrySeats", st.commit(), list, 60.0, 0.0, 130.0, false, tint, PackedColorArray(), mat)
