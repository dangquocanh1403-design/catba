class_name BenBeo
extends PortDetails
## Bến Bèo (bến tàu khách du lịch Cái Bèo) và Phố Cái Bèo, nơi du khách lên thuyền ra vịnh Lan Hạ.
## Vị trí, bờ kè, mái nhà, xe, thuyền neo: đo trên ảnh Esri World Imagery z18 (0,3 m, sai số khoảng ±1–2 m) bằng tools/ben_beo.py -> data/ben_beo.json;
## tên bến, cổng, nhà vệ sinh, bãi xe máy, phao: OpenStreetMap 26/12/2026. Kiểu nhà chờ, cổng chào, cầu dẫn, biển: 98 ảnh khách chụp trên Google Maps
## (chỉ để nhìn, không đưa ảnh vào game). ESTIMATED: mọi cao độ, chiều cao nhà, bên trong nhà chờ, chỗ đứng của biển, đèn, ghế.
## TRANG TRÍ: người, xe, hàng quán, chữ trên bảng nhỏ. Tên quán, tên thuyền thật không ghi vì chưa có nguồn chắc (UNKNOWN).
## Nhà trong phố: scripts/neighbourhood.gd; bờ, khách sạn, bãi cát: beo_shore.gd; bè nổi, thuyền neo: beo_bay.gd; thuyền lái được: boat.gd.

const F := 2.86 # m: nền nhà chờ
const ROOF_BLUE := Color("5571a8")
const DEEP_BLUE := Color("2f56b4")
const WHITE := Color("f1f1ed")
const TEAL := Color("1f8f95")
const HALF := 5.0 # nửa mặt nhựa Phố Cái Bèo
const WALK := 8.0 # mép ngoài vỉa hè
const LAWN := [[1151.0, 489.5], [1161.2, 511.0], [1165.4, 507.4], [1165.0, 497.8], [1162.6, 486.7], [1159.2, 481.6]]
const TIER_TREES := [[1169.6, 511.6], [1168.4, 505.0], [1167.2, 498.4], [1165.8, 491.6], [1164.2, 485.0], [1162.0, 478.2], [1160.0, 472.4]]

var spec := {}
var boats: Array = [] # thuyền người chơi lái được (scripts/boat.gd)
var palm: Array = [] # [lưới gần, lưới xa] của Palms
var _fr: Array = []
var _leaf_mat: Material
var _car_mat: Material
var _noise: Texture2D
var _tiers: Array = [] # cây bàng Đài Loan: [vị trí, cỡ]
var _shade: Array = [] # cây bóng mát
var _shrub: Array = []


## Chỗ đã có mô hình riêng: cây, dừa, đèn, xe của các lớp chung tránh ra.
static func footprints(d: Dictionary) -> Array:
	var out := []
	if d.is_empty():
		return out
	var k := 0
	for ring: Array in [[[1119, 505], [1135, 533], [1161, 519], [1146, 491]], [[1162, 514], [1161, 528], [1172, 529], [1174, 515]], [[1075, 546], [1088, 537], [1106, 545], [1100, 556], [1084, 559]],
			[[1119, 550], [1160, 550], [1163, 585], [1151, 586], [1139, 577], [1119, 569]], [[1170, 645], [1195, 645], [1205, 699], [1177, 699]]] + d.town.houses.map(func(h: Dictionary) -> Array: return h.ring):
		out.append({"id": "ben-beo/m%d" % k, "ring": ring})
		k += 1
	return out


func raise_harbour(leaf_mat: Material, noise: Texture2D, car_mat: Material) -> void:
	if not _setup(leaf_mat, noise, car_mat):
		return
	for k in 4: # đường chia đoạn để phần khuất không phải vẽ
		_part("Road%d" % k, _road_side.bind(lerpf(28.0, 748.0, k / 4.0), lerpf(28.0, 748.0, (k + 1) / 4.0)))
	_part("Poles", _poles, 1200.0)
	_part("Fore", _forecourt)
	_part("Quay", _quays)
	_part("Hall", _terminal)
	_part("Fit", _hall_things, 420.0)
	_part("Sheds", _pavilion)
	_part("Gate", _welcome_gate)
	_part("Pier", _gangway)
	_part("Lawn", _lawn)
	_part("Yard", _yard_things)
	_part("YardFit", _yard_small, 420.0)
	_lamp_posts()
	_marks_all()
	_greens()
	_traffic()
	_visitors()
	_routes()
	for kid: BenBeo in [BeoShore.new(), BeoBay.new()]:
		kid.name = "Shore" if kid is BeoShore else "Bay"
		kid.terrain = terrain
		kid.palm = palm
		kid.raise_part(leaf_mat, noise, car_mat)
		lamps.append_array(kid.lamps)
		night_mats.append_array(kid.night_mats)
		walk_paths.append_array(kid.walk_paths)
		if kid is BeoBay:
			boats = (kid as BeoBay).fleet
		add_child(kid)


func raise_part(_leaf: Material, _n2: Texture2D, _car: Material) -> void:
	pass


func _setup(leaf_mat: Material, noise: Texture2D, car_mat: Material) -> bool:
	spec = terrain.beo
	if spec.is_empty():
		return false
	_fr = spec.frames
	_leaf_mat = leaf_mat
	_car_mat = car_mat
	_noise = noise
	_rng.seed = 2612
	_y = 2.45
	_mats = materials(noise)
	var grass := ShaderMaterial.new()
	grass.shader = Pbr.shader("lawn")
	grass.set_shader_parameter("noise_tex", noise)
	grass.set_shader_parameter("grass", Color("8d9150"))
	var clear := StandardMaterial3D.new() # tấm lợp lấy sáng: nắng rọi qua, nhìn từ dưới vẫn sáng
	clear.vertex_color_use_as_albedo = true
	clear.vertex_color_is_srgb = true
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	clear.roughness = 0.45
	clear.backlight_enabled = true
	clear.backlight = Color(0.42, 0.50, 0.52)
	_mats.merge({
		"brick": Pbr.surface(15.0, 1.1, 0.7, 0.85),
		"soil": Pbr.surface(Pbr.L_FOLIAGE, 1.3, 1.0, 0.95),
		"granite": Pbr.surface(7.0, 2.0, 0.8, 0.45),
		"clay": Pbr.surface(Pbr.L_ROOF, 3.0, 0.8, 0.8, true),
		"grass": grass,
		"clear": clear,
	})
	night_mats = [_mats.bulb]
	return true


# ---------- tiện ích ----------

func _part(prefix: String, make: Callable, reach := 2200.0) -> void:
	super._part("Beo" + prefix, make, reach)


func _gh(p: Vector2) -> float:
	return terrain.surface_at(p.x, p.y)


## Điểm ở mét `s` dọc Phố Cái Bèo (0 = ngã ba thị trấn), lệch `o` mét khỏi tim (+ về phía biển), cao hơn mặt đường `up`.
func _at_road(s: float, o: float, up := 0.0) -> Vector3:
	var k := clampf(s / 2.0, 0.0, _fr.size() - 1.001)
	var i := int(k)
	var t := k - i
	var a: Array = _fr[i]
	var b: Array = _fr[i + 1]
	return Vector3(lerpf(float(a[0]) + float(a[3]) * o, float(b[0]) + float(b[3]) * o, t), lerpf(a[2], b[2], t) + up, -lerpf(float(a[1]) + float(a[4]) * o, float(b[1]) + float(b[4]) * o, t))


func _road_p(s: float, o: float) -> Vector2:
	var v := _at_road(s, o)
	return Vector2(v.x, v.z)


func _road_dir(s: float) -> Vector2:
	return (_road_p(s + 1.0, 0.0) - _road_p(s - 1.0, 0.0)).normalized()


## Kéo một mặt cắt dọc đường: prof = [[lệch, cao], …] liệt kê theo chiều mặt ngoài ở bên trái; faces = [vật liệu, màu, có va chạm] mỗi cạnh.
func _sweep(s0: float, s1: float, step: float, prof: Array, faces: Array) -> void:
	var n := maxi(1, roundi((s1 - s0) / step))
	for i in n:
		var a := lerpf(s0, s1, float(i) / n)
		var b := lerpf(s0, s1, float(i + 1) / n)
		for k in faces.size():
			var f: Array = faces[k]
			var p: Array = prof[k]
			var q: Array = prof[k + 1]
			var v := [_at_road(a, p[0], p[1]), _at_road(b, p[0], p[1]), _at_road(b, q[0], q[1]), _at_road(a, q[0], q[1])]
			var out := _at_road(a, 1.0) - _at_road(a, 0.0)
			out.y = 0.0
			var d := Vector2(float(q[0]) - float(p[0]), float(q[1]) - float(p[1])).normalized()
			_quad(f[0], v[0], v[1], v[2], v[3], (out * -d.y + Vector3.UP * d.x).normalized(), f[1])
			if f[2]:
				_solid(v[0], v[1], v[2], v[3])


## Các đoạn của [s0, s1] nằm ngoài mọi khoảng `gaps`.
static func _spans(s0: float, s1: float, gaps: Array) -> Array:
	var parts := [[s0, s1]]
	for g: Array in gaps:
		var next := []
		for q: Array in parts:
			if float(g[1]) <= q[0] or float(g[0]) >= q[1]:
				next.append(q)
				continue
			if float(g[0]) > q[0]:
				next.append([q[0], float(g[0])])
			if float(g[1]) < q[1]:
				next.append([float(g[1]), q[1]])
		parts = next
	return parts.filter(func(q: Array) -> bool: return float(q[1]) - float(q[0]) > 1.0)


## Khoảng không có vỉa hè: ngã rẽ, khoảnh đỗ xe, cửa khách sạn và dãy nhà hàng. side: -1 phía núi, +1 phía biển.
func _gaps(side: float) -> Array:
	var m: Dictionary = spec.marks
	if side < 0.0:
		return [[m.lot0, m.lot1], [m.hotel0, m.hotel1], [float(m.resto0) - 1.0, 800.0]]
	return [[float(m.side) - 5.0, float(m.side) + 5.0], [float(m.apron0) - 2.0, m.apron1], [float(m.track) - 4.0, float(m.track) + 4.0], [float(m.ramp) - 8.0, float(m.ramp) + 8.0], [float(m.forecourt) - 12.0, 800.0]]


func _aim(o: Array, u: Vector2, front: Vector2) -> void:
	_o = _g(o)
	_u = u.normalized()
	_n = _u.orthogonal()
	if _n.dot(front) < 0.0:
		_n = -_n


## Hướng tính theo (đông, bắc).
static func _dir(e: float, n: float) -> Vector2:
	return Vector2(e, -n).normalized()


func _night(p: Vector3, reach: float, col := Color("ffdca6")) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = reach
	l.omni_attenuation = 0.85
	_register(l)


## Lan can ống thép: cọc cách 1,5 m, hai thanh ngang.
func _pipe_rail(a: Vector3, b: Vector3, col := Color("c9cdd0"), h := 1.02) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.5))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_tube(p, p + Vector3.UP * h, 0.028, 0.028, col, "trim", 6, false)
	for q: float in [h * 0.5, h]:
		_tube(a + Vector3.UP * q, b + Vector3.UP * q, 0.03, 0.03, col, "trim", 6, false)
	_wall_hit(a, b, h + 0.05)


## Rào trang trí trắng (ảnh trong nhà chờ): khung, nan dọc và vòng tròn.
func _orn_fence(a: Vector2, b: Vector2, y: float, h := 1.0) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.3))
	for k in n + 1:
		_tube(_v(a.lerp(b, float(k) / n), y), _v(a.lerp(b, float(k) / n), y + h), 0.03, 0.03, WHITE, "trim", 6)
	for q: float in [0.12, h - 0.32, h - 0.04]:
		_strut(_v(a, y + q), _v(b, y + q), 0.035, WHITE)
	var d := (b - a) / n
	for k in n:
		var o := a + d * k
		for j in range(1, 6):
			_strut(_v(o + d * (j / 6.0), y + 0.12), _v(o + d * (j / 6.0), y + h - 0.32), 0.018, WHITE)
		for j in 4:
			var c := o + d * ((j + 0.5) / 4.0)
			for m in 6:
				var e0 := TAU * m / 6.0
				var e1 := TAU * (m + 1) / 6.0
				_strut(_v(c + d.normalized() * 0.12 * cos(e0), y + h - 0.18 + 0.12 * sin(e0)), _v(c + d.normalized() * 0.12 * cos(e1), y + h - 0.18 + 0.12 * sin(e1)), 0.016, WHITE)
	_wall_hit(_v(a, y), _v(b, y), h)


## Dây cờ đuôi nheo nhiều màu.
func _garland(a: Vector3, b: Vector3, sag := 0.5) -> void:
	const HUES := ["d2382c", "f0c53a", "2f6fc0", "3a9a57", "e8e6df"]
	var n := maxi(3, roundi(a.distance_to(b) / 0.42))
	var side := (b - a).cross(Vector3.UP).normalized()
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3.UP * 4.0 * t * (1.0 - t) * sag
		_strut(prev, p, 0.008, Color("d8d8d2"))
		_tri("plain", prev.lerp(p, 0.12), prev.lerp(p, 0.82), prev.lerp(p, 0.47) - Vector3.UP * 0.3, side, Color(HUES[k % 5]))
		prev = p


## Biển hai cọc hoặc gắn tường: nền, viền, các dòng [chữ, cỡ, màu]. `post` 0: không cọc.
func _panel_sign(c: Vector2, out: Vector2, y: float, w: float, h: float, lines: Array, bg: Color, post := 0.0, both := false, rim := Color("e9e9e4")) -> void:
	var d := out.orthogonal()
	if post > 0.0:
		for s: float in [-1.0, 1.0]:
			_tube(_v(c + d * s * w * 0.42, y - post), _v(c + d * s * w * 0.42, y + h), 0.04, 0.04, Color("9aa0a4"), "trim", 7)
			_wall_hit(_v(c + d * s * w * 0.42 - d * 0.05, y - post), _v(c + d * s * w * 0.42 + d * 0.05, y - post), post + h)
	_block("trim", c, d, w, 0.06, y, y + h, rim)
	var total := 0.0
	for q: Array in lines:
		total += float(q[1]) * 1.42
	for side: float in ([1.0, -1.0] if both else [1.0]):
		_panel("trim", c + out * 0.034 * side - d * (w * 0.5 - 0.04), c + out * 0.034 * side + d * (w * 0.5 - 0.04), y + 0.04, y + h - 0.04, out * side, bg)
		var at := y + h * 0.5 + total * 0.5
		for q: Array in lines:
			at -= float(q[1]) * 0.71
			_label(q[0], _v(c + out * 0.05 * side, at), _d3(out * side), q[1], w * 0.92, q[2] if q.size() > 2 else OFF, 40.0 + 300.0 * float(q[1]), 4)
			at -= float(q[1]) * 0.71


## Hộp nhà nhỏ có cửa, cửa sổ, mái tôn; mặt trước theo _n. Trả về cao độ mái.
func _hut(c: Array, axis: Vector2, front: Vector2, l: float, w: float, y: float, h: float, wall: Color, roof: Color, rise := 0.9, shop := false) -> float:
	_aim(c, axis, front)
	_o -= _u * l * 0.5 + _n * w * 0.5
	_box("slab", -0.25, l + 0.25, -0.25, w + 0.6, y - 0.7, y + 0.12, Color("b1ada1"), true)
	_house(0, l, 0, w, y + 0.12, h, wall)
	var top := y + 0.12 + h
	if rise > 0.0:
		_ridge_roof("sheet", -0.5, l + 0.5, -0.5, w + 0.9, top, rise, roof, false, false, wall)
	else:
		_box("wall", -0.15, l + 0.15, -0.15, w + 0.15, top - 0.1, top + 0.35, wall.darkened(0.08), true)
	if shop: # mặt trước mở, mái hiên
		_panel("glass", _p(0.5, w + 0.03), _p(l - 0.5, w + 0.03), y + 1.0, y + 2.3, _n, Color("3a4a50"))
		_box("trim", 0.3, l - 0.3, w, w + 0.5, y + 0.9, y + 1.0, Color("d9d7cf"))
	else:
		_door(_p(l * 0.28, w), _u, _n, y + 0.12, 1.1, 2.15)
		for k in maxi(1, int(l / 3.2)):
			_window(_p(l * 0.28 + 1.9 + 2.4 * k, w), _u, _n, y + 1.0, 1.4, 1.2, 2)
	for e: Array in [[0.0, -1.0], [l, 1.0]]:
		_window(_p(e[0], w * 0.5), _n, _u * float(e[1]), y + 1.05, 1.3, 1.1, 2)
	return top


# ---------- Phố Cái Bèo ----------

func _road_side(s0: float, s1: float) -> void:
	var kerb := Color("c4c0b5")
	var tile := Color("b3a99a")
	for side: float in [-1.0, 1.0]:
		for r: Array in _spans(s0, s1, _gaps(side)):
			var prof := [[HALF, 0.0], [HALF, 0.16], [HALF + 0.24, 0.16], [WALK, 0.16], [WALK, -0.7]]
			var faces := [["slab", kerb, true], ["slab", kerb, true], ["tile", tile, true], ["slab", kerb.darkened(0.12), true]]
			if side < 0.0:
				prof = prof.map(func(q: Array) -> Array: return [-float(q[0]), q[1]])
				prof.reverse()
				faces.reverse()
			_sweep(r[0], r[1], 4.0, prof, faces)
			for e: float in [r[0], r[1]]: # đầu vỉa hè, đoạn vuốt xuống lòng đường
				var g := -1.0 if e == float(r[0]) else 1.0
				var a := _at_road(e, HALF * side, 0.16)
				var b := _at_road(e, WALK * side, 0.16)
				var c := _at_road(e + 1.1 * g, WALK * side, -0.02)
				var d := _at_road(e + 1.1 * g, HALF * side, -0.02)
				_quad("slab", a, b, c, d, Vector3.UP, kerb)
				_solid(a, b, c, d)
				for q: Array in [[a, d], [b, c]]:
					_tri("slab", q[0], q[1], q[0] - Vector3.UP * 0.3, _d3(_road_dir(e).orthogonal()), kerb.darkened(0.1))
			for q: float in range(ceili(float(r[0]) / 9.0) * 9, floori(float(r[1])), 9): # hố trồng cây
				if q < float(r[0]) + 3.0 or q > float(r[1]) - 3.0:
					continue
				var tree := side > 0.0 and q > 420.0 or side < 0.0 and (q < 270.0 and int(q / 9.0) % 2 == 0 or q > 600.0)
				if tree and _roomy(q, 6.0 * side):
					var p := _road_p(q, 6.1 * side)
					var y := _at_road(q, 6.1 * side, 0.16).y
					_block("soil", p, _road_dir(q), 1.0, 1.0, y - 0.05, y + 0.015, Color("6b5a44"))
					for m in 4:
						var o := _road_dir(q).rotated(PI * 0.5 * m)
						_block("slab", p + o * 0.55, o.orthogonal(), 1.2, 0.1, y - 0.02, y + 0.06, kerb)
					_shade.append([_v(p, y - 0.05), _rng.randf_range(0.42, 0.62)])
	_guard(s0, s1)
	_gutters(s0, s1)
	# Bồn cây giữa đường và khoảnh đỗ xe
	for strip: Array in spec.strips:
		var mid := _g(strip[1])
		var s := _s_of(mid)
		if s >= s0 and s < s1:
			_long_bed(strip)


## Rãnh thoát nước nắp bê tông phẳng mặt đường ở mép nhựa cạnh khoảnh đỗ xe (chỗ không có vỉa hè), kèm vạch mép trắng.
func _gutters(s0: float, s1: float) -> void:
	var m: Dictionary = spec.marks
	var lid := Color("aca89c")
	for e: Array in [[float(m.apron0) - 3.0, float(m.apron1) + 1.0, 1.0], [float(m.lot0) - 1.5, float(m.lot1) + 1.5, -1.0], [float(m.hotel0) - 1.5, float(m.hotel1) + 1.5, -1.0]]:
		var a := maxf(s0, e[0])
		var b := minf(s1, e[1])
		if b - a < 0.5:
			continue
		var side: float = e[2]
		var band := func(p: float, q: float, up: float, mat: String, col: Color, from: float, to: float) -> void:
			_sweep(from, to, 2.0, [[p, up], [q, up]] if side > 0.0 else [[-q, up], [-p, up]], [[mat, col, false]])
		band.call(HALF - 0.05, HALF + 1.35, 0.044, "slab", lid, a, b)
		band.call(HALF - 0.37, HALF - 0.25, 0.046, "trim", Color("d2d1c8"), a, b)
		for o: float in [HALF + 0.42, HALF + 0.98]:
			band.call(o, o + 0.025, 0.047, "slab", Color("5f5c54"), a, b)
		for k in range(ceili(a), floori(b)):
			var p := _road_p(k, side * (HALF + 0.7))
			var y := _at_road(k, side * (HALF + 0.7), 0.0475).y
			var d := _d3(_road_dir(k)) * 0.012
			var n := _d3(_road_dir(k).orthogonal()) * 0.27
			_quad("slab", _v(p, y) - d - n, _v(p, y) + d - n, _v(p, y) + d + n, _v(p, y) - d + n, Vector3.UP, Color("5f5c54"))
		for c: Array in [[float(e[0]), float(e[0]) + 4.5], [float(e[1]) - 5.5, float(e[1])]]: # đoạn hạ hè ở hai đầu khoảnh đỗ xe
			var from := maxf(a, c[0])
			var to := minf(b, c[1])
			if side > 0.0 and to - from > 0.3:
				band.call(HALF + 1.3, WALK + 0.05, 0.042, "slab", lid.lightened(0.06), from, to)


## Mét dọc đường của điểm gần nhất.
func _s_of(p: Vector2) -> float:
	var best := INF
	var at := 0.0
	for i in _fr.size():
		var d := Vector2(_fr[i][0], -float(_fr[i][1])).distance_squared_to(p)
		if d < best:
			best = d
			at = i * 2.0
	return at


func _roomy(s: float, o: float) -> bool:
	var p := _road_p(s, o)
	for h: Dictionary in spec.town.houses:
		if _g(h.ring[0]).distance_to(p) < 40.0:
			for i in 4:
				if Geometry2D.get_closest_point_to_segment(p, _g(h.ring[i]), _g(h.ring[(i + 1) % 4])).distance_to(p) < 3.2:
					return false
	return true


## Lan can tôn sóng ở chỗ mép vỉa hè hụt xuống sườn núi (vị trí theo địa hình, ESTIMATED).
func _guard(s0: float, s1: float) -> void:
	var steel := Color("c3c8ca")
	var gaps := _gaps(1.0)
	for i in range(int(s0 / 4.0), int(s1 / 4.0)):
		var a := i * 4.0
		if a < 30.0 or _spans(a, a + 4.0, gaps).size() != 1 or float(_spans(a, a + 4.0, gaps)[0][1]) - float(_spans(a, a + 4.0, gaps)[0][0]) < 3.9:
			continue
		var p := _road_p(a + 2.0, 11.5)
		if _at_road(a + 2.0, 0.0).y - _gh(p) < 1.0:
			continue
		const O := 7.75
		var prof := [[O, 0.55], [O - 0.08, 0.62], [O, 0.70], [O - 0.08, 0.78], [O, 0.86]]
		_sweep(a, a + 4.0, 4.0, prof, [["trim", steel, false], ["trim", steel.lightened(0.1), false], ["trim", steel, false], ["trim", steel.lightened(0.1), false]])
		prof.reverse()
		_sweep(a, a + 4.0, 4.0, prof.map(func(q: Array) -> Array: return [float(q[0]) + 0.012, q[1]]), [["trim", steel.darkened(0.2), false], ["trim", steel.darkened(0.2), false], ["trim", steel.darkened(0.2), false], ["trim", steel.darkened(0.2), false]])
		var q := _at_road(a, O + 0.1, 0.1)
		_tube(q, q + Vector3.UP * 0.82, 0.055, 0.055, steel.darkened(0.12), "trim", 7)
		_box3_at(q + Vector3.UP * 0.84, Vector3(0.07, 0.05, 0.07), Color("e8c23a") if i % 2 else Color("c93a2c"))
		_wall_hit(_at_road(a, O, 0.1), _at_road(a + 4.0, O, 0.1), 0.95)


func _box3_at(c: Vector3, half: Vector3, col: Color, mat := "trim") -> void:
	_box3(mat, c - half, c + half, col)


## Bồn dài: bó vỉa, đất, cỏ và hàng cây; `ring` [đông, bắc].
func _long_bed(ring: Array) -> void:
	var r := PackedVector2Array()
	for p in ring:
		r.append(_g(p))
	for i in r.size():
		var a := r[i]
		var b := r[(i + 1) % r.size()]
		var n := maxi(1, roundi(a.distance_to(b) / 5.0))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			var q := a.lerp(b, float(k + 1) / n)
			var yp := _gh(p)
			var yq := _gh(q)
			_bar("slab", _v(p, yp - 0.3), _v(q, yq - 0.3), 0.24, 0.52, Color("c9c5ba"))
			_wall_hit(_v(p, yp), _v(q, yq), 0.22)
	var idx := Geometry2D.triangulate_polygon(r)
	for t in range(0, idx.size(), 3):
		_tri("grass", _v(r[idx[t]], _gh(r[idx[t]]) + 0.17), _v(r[idx[t + 1]], _gh(r[idx[t + 1]]) + 0.17), _v(r[idx[t + 2]], _gh(r[idx[t + 2]]) + 0.17), Vector3.UP, Color.WHITE)
	var a := (r[0] + r[-1]) * 0.5
	var b := (r[1] + r[2]) * 0.5 if r.size() == 4 else (r[2] + r[3]) * 0.5
	for k in 5:
		var p := a.lerp(b, 0.1 + 0.2 * k)
		if Geometry2D.is_point_in_polygon(p, r):
			_shade.append([_v(p, _gh(p) + 0.1), _rng.randf_range(0.5, 0.7)])
			for m in 5:
				_shrub.append([_v(p + Vector2.from_angle(m * 1.3) * _rng.randf_range(0.8, 2.2), _gh(p) + 0.1), _rng.randf_range(0.35, 0.6)])


## Cột điện bê tông phía núi, dây ba pha và cáp; biển chỉ đường; tường rào thấp mép khoảnh đỗ xe.
func _poles() -> void:
	var conc := Color("a8a59b")
	var last := Vector3.INF
	var last_o := Vector2.ZERO
	for q: float in range(40, 700, 36):
		var s := q
		for shift: float in [0.0, 6.0, -6.0, 12.0]:
			if _roomy(q + shift, -7.4) and _spans(q + shift - 1.0, q + shift + 1.0, _gaps(-1.0)).size() == 1:
				s = q + shift
				break
		var base := _at_road(s, -7.5, 0.1)
		var o := _road_dir(s).orthogonal()
		var p := Vector2(base.x, base.z)
		_tube(base - Vector3.UP * 0.3, base + Vector3.UP * 8.6, 0.17, 0.10, conc, "wall", 10)
		_wall_hit(base - _d3(o) * 0.15, base + _d3(o) * 0.15, 3.5)
		_strut(base + _d3(o) * 0.8 + Vector3.UP * 8.1, base - _d3(o) * 0.8 + Vector3.UP * 8.1, 0.09, Color("7e858a"))
		for e: float in [-0.7, 0.0, 0.7]:
			_tube(_v(p + o * e, base.y + 8.14), _v(p + o * e, base.y + 8.34), 0.05, 0.035, Color("7a3f2c"), "trim", 6)
			if last != Vector3.INF:
				_hang(last + _d3(last_o) * e + Vector3.UP * 8.34, _v(p + o * e, base.y + 8.34), 0.65, 0.022, Color("26282a"), 8)
		if last != Vector3.INF:
			_hang(last + Vector3.UP * 6.6, base + Vector3.UP * 6.6, 0.85, 0.05, Color("1f2022"), 8)
		if int(q) % 72 == 40:
			_box3_at(base + Vector3.UP * 2.4 , Vector3(0.22, 0.28, 0.2), Color("c9cdcc"))
		last = base
		last_o = o
	# biển chỉ đường ra bến, đầu phố và trước bến
	for e: Array in [[33.0, 6.7, "BẾN TÀU DU LỊCH CÁI BÈO", "CAI BEO TOURIST PIER   750 m"], [646.0, 6.7, "BẾN TÀU KHÁCH DU LỊCH", "VỊNH LAN HẠ – LAN HA BAY"]]:
		var p := _road_p(e[0], e[1])
		_panel_sign(p, -_road_dir(e[0]), _at_road(e[0], e[1]).y + 2.5, 2.9, 1.1, [[e[2], 0.28], [e[3], 0.17]], BANNER, 2.4)
	var stop := _road_p(733.0, 7.0) # ảnh: biển xanh cấm đỗ trước bến
	_panel_sign(stop, -_road_dir(733.0), _at_road(733.0, 7.0).y + 1.7, 1.7, 1.3, [["KHU VỰC", 0.2], ["CẤM ĐỖ XE", 0.26], ["Ô TÔ, MÔ TÔ – XE MÁY", 0.13]], BANNER, 1.7)
	for e: Array in [[208.0, 1.0], [392.0, -1.0], [470.0, 1.0], [560.0, -1.0]]: # gương cầu, biển cua: tam giác vàng
		var c := _at_road(e[0], 7.4 * float(e[1]), 0.16)
		_tube(c, c + Vector3.UP * 2.9, 0.04, 0.04, Color("c8cccf"), "trim", 7)
		var f := -_road_dir(e[0]) * float(e[1])
		var x := _d3(f.orthogonal())
		var t := c + Vector3.UP * 2.95 + _d3(f) * 0.05
		_tri("trim", t + Vector3.UP * 0.42, t - x * 0.42 - Vector3.UP * 0.3, t + x * 0.42 - Vector3.UP * 0.3, _d3(f), Color("c93226"))
		_tri("trim", t + Vector3.UP * 0.30 + _d3(f) * 0.01, t - x * 0.31 - Vector3.UP * 0.235 + _d3(f) * 0.01, t + x * 0.31 - Vector3.UP * 0.235 + _d3(f) * 0.01, _d3(f), Color("f0c22c"))
		_strut(t - Vector3.UP * 0.16 + _d3(f) * 0.02, t + Vector3.UP * 0.02 + x * 0.06 + _d3(f) * 0.02, 0.04, Color("1b1b1b"))
	# mép ngoài hai khoảnh đỗ xe trên lưng dốc: tường thấp, ống sơn trắng đỏ
	for line: Array in [spec.apronS, spec.apronN]:
		var r := PackedVector2Array()
		for p in line:
			r.append(_g(p))
		for q: Array in _walk(r, 2.0, 1.0):
			var p: Vector2 = q[0]
			var d: Vector2 = q[1]
			var road_off := p.distance_to(_road_p(_s_of(p), 0.0))
			if road_off < 9.0:
				continue
			var y0 := _gh(p - d)
			var y1 := _gh(p + d)
			var y := maxf(minf(y0, y1), _at_road(_s_of(p), 0.0).y - 0.35)
			_block("ramp", p, d, 2.04, 0.24, y - 0.8, y + 0.42, Color("cfcabd"), true)
			_strut(_v(p - d, y + 0.78), _v(p + d, y + 0.78), 0.07, Color("c8392e") if int(float(q[2]) / 2.0) % 2 else OFF)
			_block("ramp", p - d, d, 0.18, 0.18, y + 0.4, y + 0.86, Color("dcd8cc"))
			_wall_hit(_v(p - d, y), _v(p + d, y), 0.95)


func _one_lamp(p: Vector2, y: float, d: Vector2, h: float, light := true) -> void:
	var steel := Color("a8adb0")
	_block("wall", p, d, 0.42, 0.42, y - 0.4, y + 0.22, Color("a9a598"))
	_tube(_v(p, y + 0.2), _v(p, y + h - 1.2), 0.10, 0.065, steel, "trim", 8, false)
	var prev := _v(p, y + h - 1.2)
	for k in range(1, 6):
		var a := PI * 0.5 * k / 5.0
		var nx := _v(p + d * (1.0 - cos(a)) * 1.8, y + h - 1.2 + sin(a) * 1.2)
		_tube(prev, nx, 0.055, 0.045, steel, "trim", 6, false)
		prev = nx
	_xf = Transform3D(Basis(_d3(d), Vector3.UP, _d3(d).cross(Vector3.UP)), prev)
	_box3("trim", Vector3(-0.1, -0.02, -0.15), Vector3(0.7, 0.10, 0.15), Color("d3d6d8"))
	_box3("bulb", Vector3(0.0, -0.06, -0.11), Vector3(0.62, -0.02, 0.11), Color("ffe7bd"))
	_xf = Transform3D.IDENTITY
	_wall_hit(_v(p - d * 0.12, y), _v(p + d * 0.12, y), 3.0)
	if light:
		_night(prev + _d3(d) * 0.4 - Vector3.UP * (h - 6.5), 22.0)


func _lamp_posts() -> void:
	_part("Lamps", func() -> void:
		for q: float in range(50, 740, 33): # phố: phía biển, cạnh khoảnh đỗ xe thì sang phía núi
			var side := 1.0 if _spans(q - 1.0, q + 1.0, _gaps(1.0)).size() == 1 and float(_spans(q - 1.0, q + 1.0, _gaps(1.0))[0][1]) - float(_spans(q - 1.0, q + 1.0, _gaps(1.0))[0][0]) > 1.9 else -1.0
			var p := _road_p(q, 7.55 * side)
			_one_lamp(p, _at_road(q, 7.55 * side, 0.1).y, _road_dir(q).orthogonal() * signf(_road_dir(q).orthogonal().dot(_road_p(q, 0.0) - p)), 8.5)
		for e: Array in [[1172.6, 505.0], [1167.0, 480.0], [1156.6, 437.0], [1147.6, 408.0], [1139.0, 379.0], [1118.0, 357.4], [1088.0, 346.0]]: # dọc bờ kè
			var p := _g(e)
			_one_lamp(p, 2.3, _dir(-0.95, 0.3) if float(e[0]) > 1137.0 else _dir(-0.4, 0.9), 7.0)
		for e: Array in [[1106.0, 466.0, 1.0, -0.2], [1098.0, 425.0, 1.0, 0.0], [1130.0, 536.5, 0.3, -1.0], [1175.0, 541.0, 0.2, -1.0]]:
			_one_lamp(_g(e), _gh(_g(e)) - 0.05, _dir(e[2], e[3]), 9.0), 1200.0)


# ---------- cuối phố: vạch sơn, chỗ đỗ trước nhà chờ ----------

func _forecourt() -> void:
	var white := Color("e6e4dc")
	var put := func(s: float, o: float, l: float, w: float, turn := 0.0, col := white) -> void:
		var c := _road_p(s, o)
		var d := _road_dir(s).rotated(turn)
		var n := d.orthogonal() * w * 0.5
		var a := c - d * l * 0.5
		var b := c + d * l * 0.5
		var y := _at_road(s, 0.0).y + 0.045
		var dy := (_at_road(s + 1.0, 0.0).y - _at_road(s - 1.0, 0.0).y) * 0.5 * l * 0.5 * cos(turn)
		_quad("paint", _v(a - n, y - dy), _v(b - n, y + dy), _v(b + n, y + dy), _v(a + n, y - dy), Vector3.UP, col)
	for s0: float in [96.0, 436.0, 634.0, 738.0]: # lối đi bộ sang đường, hình thoi báo trước (ảnh 26)
		for k in 9:
			put.call(s0, -4.4 + 1.1 * k, 3.0, 0.55)
		for e: Array in [[-26.0, 2.5], [-14.0, 2.5], [26.0, -2.5], [14.0, -2.5]]:
			var s := s0 + float(e[0])
			if s > 770.0:
				continue
			var c := _road_p(s, e[1])
			var d := _road_dir(s)
			var y := _at_road(s, 0.0).y
			var slope := (_at_road(s + 1.0, 0.0).y - _at_road(s - 1.0, 0.0).y) * 0.5
			var pt := [c + d * 1.3, c + d.orthogonal() * 0.55, c - d * 1.3, c - d.orthogonal() * 0.55]
			var h := [y + slope * 1.3 + 0.045, y + 0.045, y - slope * 1.3 + 0.045, y + 0.045]
			for k in 4:
				var a := _v(pt[k], h[k])
				var b := _v(pt[(k + 1) % 4], h[(k + 1) % 4])
				var m := _v(c, y + 0.045)
				_quad("paint", a, b, m.lerp(b, 0.72), m.lerp(a, 0.72), Vector3.UP, white)
	for s0: float in [120.0, 460.0, 700.0]: # gờ giảm tốc sơn vàng
		for k in 5:
			put.call(s0 + 0.5 * k, 0.0, 0.16, 9.0, 0.0, Color("d8b23a"))
	# ô đỗ xe trước nhà chờ
	for k in 5:
		var a := _g([1141.2 + 3.0 * k, 537.2 - 0.55 * k])
		var d := _dir(0.10, 1.0)
		var y := _gh(a) + 0.03
		_quad("paint", _v(a - d * 2.4 - d.orthogonal() * 0.06, y), _v(a + d * 2.4 - d.orthogonal() * 0.06, y), _v(a + d * 2.4 + d.orthogonal() * 0.06, y), _v(a - d * 2.4 + d.orthogonal() * 0.06, y), Vector3.UP, white)
	# bó vỉa trước nhà chờ và dải cây nhỏ
	for k in 3:
		var p := _g([1136.5 + 3.4 * k, 530.6 - 1.4 * k])
		_pot_round(p, _gh(p), 0.55)
	var post := _g([1160.6, 542.2]) # biển P, cây cột cảnh báo
	_tube(_v(post, 2.4), _v(post, 4.9), 0.04, 0.04, Color("c8cccf"), "trim", 7)
	_block("trim", post, _dir(0.2, 1.0), 0.62, 0.03, 4.2, 4.86, BANNER)
	_label("P", _v(post - _dir(1.0, -0.2) * 0.03, 4.53), -_d3(_dir(1.0, -0.2)), 0.5, 0.5, OFF, 120.0, 8)


func _pot_round(p: Vector2, y: float, r: float) -> void:
	_tube(_v(p, y - 0.05), _v(p, y + 0.62), r * 0.82, r, Color("9b9d9c"), "wall", 14, false)
	_tube(_v(p, y + 0.62), _v(p, y + 0.70), r * 1.08, r * 1.08, Color("aeb0ae"), "wall", 14, false)
	_disc_flat("soil", p, r * 0.95, y + 0.64, Color("5a4a38"))
	for k in 5:
		var a := Vector2.from_angle(TAU * k / 5.0) * r
		var b := Vector2.from_angle(TAU * (k + 1) / 5.0) * r
		_wall_hit(_v(p + a, y), _v(p + b, y), 0.7)
	_shrub.append([_v(p, y + 0.62), r * 0.9])


func _disc_flat(mat: String, c: Vector2, r: float, y: float, col: Color) -> void:
	for k in 14:
		_tri(mat, _v(c, y), _v(c + Vector2.from_angle(TAU * k / 14.0) * r, y), _v(c + Vector2.from_angle(TAU * (k + 1) / 14.0) * r, y), Vector3.UP, col)


# ---------- kè, bến ----------

## Tường kè dọc `line` ([đông, bắc]): mặt đứng nhiều lớp màu (khô, ngấn nước, chìm), gờ mép trên. `sea`: một điểm ngoài khơi.
func _quay_wall(line: Array, y: float, sea: Array, tyre_gap: float, coping := 0.0) -> void:
	var run := 0.0
	for i in line.size() - 1:
		var a := _g(line[i])
		var b := _g(line[i + 1])
		var d := (b - a).normalized()
		var n := d.orthogonal()
		if n.dot(_g(sea) - (a + b) * 0.5) < 0.0:
			n = -n
		for band: Array in [[-3.8, -0.35, "3b4038"], [-0.35, 0.45, "5b5a4c"], [0.45, y, "a5a195"]]:
			_panel("ramp", a, b, band[0], band[1], n, Color(band[2]))
		_solid(_v(a, -6.0), _v(b, -6.0), _v(b, y), _v(a, y))
		if coping > 0.0:
			_block("slab", (a + b) * 0.5 - n * 0.2, d, a.distance_to(b) + 0.1, 0.4, y - 0.02, y + coping, Color("c6c2b6"), true)
		var len := a.distance_to(b)
		while run < len:
			var p := a + d * run
			_tire(_v(p, 1.35), _d3(n), 0.42)
			for s: float in [-0.25, 0.25]:
				_strut(_v(p + d * s + n * 0.04, 1.7), _v(p + d * s * 0.6 + n * 0.03, y), 0.02, Color("4b4a44"))
			run += tyre_gap
		run -= len


func _strip_ring(line: Array, w: float, inland: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var back := PackedVector2Array()
	for i in line.size():
		var p := _g(line[i])
		var d := (_g(line[mini(i + 1, line.size() - 1)]) - _g(line[maxi(i - 1, 0)])).normalized()
		var n := d.orthogonal()
		if n.dot(_g(inland) - p) < 0.0:
			n = -n
		out.append(p)
		back.append(p + n * w)
	back.reverse()
	out.append_array(back)
	return out


func _quays() -> void:
	var slab := Color("b9b4a6")
	# dải đi bộ sát bờ kè, phía nam bến
	var ring := PackedVector2Array()
	for p in spec.quay:
		ring.append(_g(p))
	var inner: Array = spec.quayIn.duplicate()
	inner.reverse()
	for p in inner:
		ring.append(_g(p))
	_flat("slab", ring, 2.3, slab)
	_quay_wall(spec.quay, 2.3, [1250.0, 250.0], 7.5, 0.16)
	for i in range(inner.size() - 1): # gờ phía sân
		var a := _g(inner[i])
		var b := _g(inner[i + 1])
		if a.distance_to(_g([1170.6, 339.6])) > 0.0 and i > 0:
			_block("slab", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b), 0.22, 2.1, 2.52, Color("c2beb2"), false)
	# sân sát nước đầu bến
	var apron := [[1167.8, 544.4], [1188.9, 536.7], [1183.9, 519.4], [1173.9, 520.0], [1175.5, 527.0], [1164.8, 531.0], [1162.0, 534.0], [1162.4, 541.0], [1164.6, 546.0]]
	_pave("ramp", [apron], 2.36, Color("a9a69c"), 0.3)
	_quay_wall([[1167.8, 544.4], [1188.9, 536.7]], 2.36, [1200.0, 600.0], 2.6, 0.14)
	_quay_wall([[1188.9, 536.7], [1183.9, 519.4]], 2.36, [1250.0, 520.0], 2.6, 0.14)
	# bờ kè phía bắc
	var north: Array = spec.quayN
	_flat("slab", _strip_ring(north, 4.2, [1120.0, 640.0]), 2.44, slab.darkened(0.04))
	_quay_wall(north, 2.44, [1300.0, 620.0], 9.0, 0.16)
	# khe nối tấm bê tông
	for q: Array in _walk(_line(spec.quay), 5.0, 2.0):
		var n: Vector2 = (q[1] as Vector2).orthogonal()
		if n.dot(_g([1080.0, 470.0]) - q[0]) < 0.0:
			n = -n
		_quad("slab", _v(q[0] + n * 0.4 - q[1] * 0.02, 2.305), _v(q[0] + n * 0.4 + q[1] * 0.02, 2.305), _v(q[0] + n * 5.6 + q[1] * 0.02, 2.305), _v(q[0] + n * 5.6 - q[1] * 0.02, 2.305), Vector3.UP, Color("7d7a70"))
	# cọc bích
	for e: Array in [[1185.6, 536.6], [1181.4, 538.2], [1176.6, 540.0], [1186.6, 531.4], [1185.0, 525.6], [1180.8, 508.0], [1176.0, 490.6], [1165.6, 458.4], [1157.6, 434.0], [1148.6, 405.0], [1140.6, 375.0], [1122.0, 354.6], [1101.0, 346.6]]:
		var p := _g(e)
		_tube(_v(p, 2.3), _v(p, 2.72), 0.15, 0.12, Color("3a3d3f"), "trim", 10)
		_tube(_v(p, 2.72), _v(p, 2.82), 0.2, 0.17, Color("3a3d3f"), "trim", 10)
		_wall_hit(_v(p - Vector2(0.12, 0), 2.3), _v(p + Vector2(0.12, 0), 2.3), 0.5)
	# bậc xuống nước áp vào mặt đông của sân (ảnh 17, 22)
	var a := _g([1187.95, 533.4])
	var d := (_g([1183.9, 519.4]) - _g([1188.9, 536.7])).normalized()
	var n := _dir(0.961, -0.278)
	const STEPS := 13
	for k in STEPS:
		var y := 2.36 - 0.17 * (k + 1)
		_block("ramp", a + d * (0.4 + 0.42 * k + 0.21) + n * 1.1, d, 0.42, 2.2, y - (0.5 if k < STEPS - 1 else 2.5), y, Color("a19d90") if y > 0.5 else Color("6d6c5c"), true)
	_block("ramp", a + d * (0.4 + 0.42 * STEPS + 1.5) + n * 1.1, d, 3.0, 2.2, -3.0, 0.15, Color("76745f"), true)
	for k in 4: # trụ đỡ bậc
		_block("ramp", a + d * (1.2 + 1.5 * k) + n * 1.9, d, 0.4, 0.4, -3.5, 1.7 - 0.6 * k, Color("6d6c5c"))
	_pipe_rail(_v(a + d * 0.4 + n * 2.1, 2.3), _v(a + d * 5.9 + n * 2.1, 0.12))
	# bậc thang nhỏ từ bờ kè xuống nước, chỗ bè phía nam
	for e: Array in [[1149.0, 404.0], [1110.0, 348.8]]:
		var c := _g(e)
		var out := _dir(0.96, -0.27) if float(e[0]) > 1140.0 else _dir(0.35, -0.94)
		for k in 9:
			for s: float in [-0.3, 0.3]:
				if k == 0:
					_tube(_v(c + out * 0.12 + out.orthogonal() * s, -0.9), _v(c + out * 0.12 + out.orthogonal() * s, 3.1), 0.03, 0.03, Color("8d9396"), "trim", 6)
			_strut(_v(c + out * 0.12 - out.orthogonal() * 0.3, -0.7 + 0.35 * k), _v(c + out * 0.12 + out.orthogonal() * 0.3, -0.7 + 0.35 * k), 0.03, Color("8d9396"))
	# phao cứu sinh trên cọc
	for e: Array in [[1176.6, 498.0, 1.0, -0.3], [1159.0, 444.0, 0.95, -0.3], [1142.6, 388.0, 0.95, -0.3], [1181.6, 522.4, 1.0, -0.3]]:
		var p := _g(e)
		_tube(_v(p, 2.3), _v(p, 3.75), 0.045, 0.045, Color("d8dadb"), "trim", 7)
		_panel_sign(p + _dir(e[2], e[3]) * 0.02, _dir(-float(e[2]), -float(e[3])), 3.0, 0.86, 0.86, [], Color("2f6fb8"))
		_buoy(_v(p - _dir(e[2], e[3]) * 0.08, 3.43), -_d3(_dir(e[2], e[3])))


# ---------- nhà chờ ----------

func _hall_frame() -> void:
	_o = _g([1119.6, 505.3])
	_u = _dir(0.49, 0.872)
	_n = _dir(0.872, -0.49)


func _terminal() -> void:
	_hall_frame()
	const L := 31.0
	var cream := Color("ece7da")
	_box("tile", -0.6, L + 0.6, -0.3, 29.7, 2.0, F, Color("b9b2a4"), true)
	for r: Array in [[-1.1, L + 1.1, 29.7, 30.2], [-1.1, -0.6, 6.0, 29.7], [L + 0.6, L + 1.1, 6.0, 29.7]]: # bậc thềm
		_box("slab", r[0], r[1], r[2], r[3], 2.0, 2.62, Color("a9a496"), true)
	# khối phía trong: quầy vé, phòng điều hành, nhà vệ sinh
	var top := F + 4.7
	_box("wall", 0.0, L, 0.0, 0.2, 2.0, top, cream, true)
	for e: float in [0.0, L - 0.2]:
		_box("wall", e, e + 0.2, 0.0, 6.0, F, top, cream, true)
	_box("wall", 0.0, L, 5.8, 6.0, F, top, cream, true)
	_box("wall", 0.0, L, 6.0, 6.03, F, F + 1.0, Color("7f9aa8"))
	for k in 7:
		_window(_p(2.4 + 4.3 * k, 0.0), _u, -_n, F + 1.3, 1.8, 1.3, 3)
	for e: Array in [[0.0, -1.0], [L, 1.0]]:
		_window(_p(e[0], 3.0), _n, _u * float(e[1]), F + 1.0, 2.2, 1.4, 3)
	# mái tôn hai dốc
	_ridge_roof("sheet", -0.7, L + 0.7, -0.7, 15.3, top, 2.1, ROOF_BLUE, false, false, Color("dfe3e6"))
	for k in 7: # vì kèo cong (ảnh trong nhà chờ)
		var s := 0.1 + (L - 0.2) * k / 6.0
		if k > 0 and k < 6:
			_box("trim", s - 0.09, s + 0.09, 14.9, 15.1, F, top + 0.05, WHITE)
			_hit_box(s - 0.12, s + 0.12, 14.85, 15.15, F, F + 3.0)
		var prev := _q(s, 0.2, top - 0.1)
		for i in range(1, 11):
			var t := 0.2 + 14.8 * i / 10.0
			var p := _q(s, t, top - 0.1 + 1.55 * sin(PI * i / 10.0))
			_strut(prev, p, 0.10, WHITE)
			if i < 10:
				_strut(p, _q(s, t, top + 2.0 - 0.27 * absf(t - 7.5)), 0.05, WHITE)
			prev = p
	for t: float in [2.0, 5.0, 10.0, 13.0]: # xà gồ
		_strut(_q(-0.5, t, top + 2.0 - 0.28 * absf(t - 7.3)), _q(L + 0.5, t, top + 2.0 - 0.28 * absf(t - 7.3)), 0.07, Color("cfd4d6"))
	# mái lấy sáng hình sóng: sáu nhịp vòm
	var base := F + 4.25
	var span := (L + 1.0) / 6.0
	for k in 7:
		var s := -0.5 + span * k
		_box("trim", s - 0.11, s + 0.11, 15.1, 26.6, base - 0.16, base + 0.04, Color("d7dcde"))
		for t: float in [20.6, 26.2]:
			_tube(_q(s, t, F), _q(s, t, base - 0.1), 0.10, 0.10, WHITE, "trim", 10, false)
			_tube(_q(s, t, F), _q(s, t, F + 0.14), 0.2, 0.2, Color("8f9699"), "trim", 10)
			_hit_box(s - 0.1, s + 0.1, t - 0.1, t + 0.1, F, F + 3.0)
	for k in 6:
		var s0 := -0.5 + span * k
		for i in 10:
			var a := PI * i / 10.0
			var b := PI * (i + 1) / 10.0
			var sa := s0 + span * (0.5 - 0.5 * cos(a))
			var sb := s0 + span * (0.5 - 0.5 * cos(b))
			var ya := base + 0.95 * sin(a)
			var yb := base + 0.95 * sin(b)
			var up := (_d3(_u) * -(yb - ya) + Vector3.UP * (sb - sa)).normalized()
			_quad("clear", _q(sa, 15.0, ya), _q(sb, 15.0, yb), _q(sb, 26.8, yb), _q(sa, 26.8, ya), up, Color("c9dde0") if (i + k) % 2 else Color("bdd6db"))
			for t: float in [15.2, 19.1, 23.0, 26.7]:
				_strut(_q(sa, t, ya - 0.05), _q(sb, t, yb - 0.05), 0.06, WHITE)
	# cánh mái ngoài cùng: tôn xanh, mép trắng vểnh, cột chữ V (ảnh 9, 48, 67, 78)
	_quad("sheet", _q(-0.8, 26.5, base + 0.12), _q(L + 0.8, 26.5, base + 0.12), _q(L + 0.8, 29.9, base + 0.95), _q(-0.8, 29.9, base + 0.95), (_d3(_n) * -0.24 + Vector3.UP).normalized(), DEEP_BLUE)
	_quad("trim", _q(-0.8, 26.5, base + 0.04), _q(L + 0.8, 26.5, base + 0.04), _q(L + 0.8, 29.9, base + 0.74), _q(-0.8, 29.9, base + 0.74), (_d3(_n) * 0.2 - Vector3.UP).normalized(), WHITE)
	_quad("trim", _q(-0.8, 29.9, base + 0.70), _q(L + 0.8, 29.9, base + 0.70), _q(L + 0.8, 30.15, base + 1.12), _q(-0.8, 30.15, base + 1.12), (_d3(_n) - Vector3.UP * 0.5).normalized(), WHITE)
	_quad("trim", _q(-0.8, 29.9, base + 0.96), _q(L + 0.8, 29.9, base + 0.96), _q(L + 0.8, 30.15, base + 1.12), _q(-0.8, 30.15, base + 1.12), Vector3.UP, WHITE)
	for e: Array in [[-0.8, -1.0], [L + 0.8, 1.0]]:
		_quad("trim", _q(e[0], 26.5, base + 0.04), _q(e[0], 29.9, base + 0.72), _q(e[0], 30.15, base + 1.12), _q(e[0], 26.5, base + 0.14), _d3(_u) * float(e[1]), WHITE)
	for k in 6:
		var s := -0.5 + span * (k + 0.5)
		for e: float in [-1.0, 1.0]:
			_tube(_q(s, 28.2, F - 0.1), _q(s + 1.45 * e, 28.7, base + 0.5), 0.13, 0.07, WHITE, "trim", 10)
		var m := _q(s, 28.42, F + 1.55)
		var x := _d3(_u)
		for q in 18:
			var a := TAU * q / 18.0
			var b := TAU * (q + 1) / 18.0
			for side: float in [-1.0, 1.0]:
				var c := m + _d3(_n) * 0.05 * side
				_tri("trim", c, c + (x * cos(a) + Vector3.UP * sin(a)) * 0.40, c + (x * cos(b) + Vector3.UP * sin(b)) * 0.40, _d3(_n) * side, TEAL)
				_tri("trim", c + _d3(_n) * 0.006 * side, c + _d3(_n) * 0.006 * side + (x * cos(a) + Vector3.UP * sin(a)) * 0.29, c + _d3(_n) * 0.006 * side + (x * cos(b) + Vector3.UP * sin(b)) * 0.29, _d3(_n) * side, WHITE if q > 8 else Color("8fd0cf"))
		_hit_box(s - 0.25, s + 0.25, 28.0, 28.5, F, F + 2.6)
	# bảng tên trên khung thép (ảnh 49): chữ đỏ, khung trắng, quay ra chỗ xe đỗ và ra sân sau
	for e: Array in [[L + 0.95, 1.0], [-0.95, -1.0]]:
		var out := _u * float(e[1])
		for t: float in [8.6, 14.0, 19.4, 24.8]:
			_strut(_q(e[0], t, base - 0.2), _q(e[0], t, base + 3.0), 0.09, WHITE)
			_strut(_q(e[0], t, base + 2.6), _q(float(e[0]) - 1.7 * float(e[1]), t, base + 0.5), 0.06, WHITE)
		_block("trim", _p(e[0], 16.7), _n, 17.2, 0.08, base + 1.05, base + 2.95, Color("e3e6e6"))
		for q: float in [1.05, 2.9]:
			_block("trim", _p(e[0], 16.7), _n, 17.4, 0.16, base + q, base + q + 0.09, WHITE)
		_label("NHÀ CHỜ BẾN TÀU KHÁCH DU LỊCH CÁI BÈO", _v(_p(e[0], 16.7) + out * 0.06, base + 2.28), _d3(out), 0.92, 16.4, Color("c4231c"), 520.0, 10)
		_label("CAI BEO CRUISE TERMINAL FOR TOURISTS", _v(_p(e[0], 16.7) + out * 0.06, base + 1.45), _d3(out), 0.5, 14.0, Color("c4231c"), 300.0, 6)


## Đồ trong nhà chờ: quầy vé, ghế, tủ mát, biển, rào trắng, dây cờ, đèn.
func _hall_things() -> void:
	_hall_frame()
	const L := 31.0
	for k in 4: # quầy
		var s := 3.2 + 4.6 * k
		_box("trim", s - 1.7, s + 1.7, 6.0, 6.75, F, F + 1.02, Color("2f6f94") if k % 2 else Color("28607f"), true)
		_box("trim", s - 1.75, s + 1.75, 5.98, 6.85, F + 1.02, F + 1.08, Color("dcdad2"))
		_panel("glass", _p(s - 1.6, 6.05), _p(s + 1.6, 6.05), F + 1.1, F + 2.3, _n, Color("2b3a40"))
		for m in 3:
			_box("trim", s - 1.6 + 1.6 * m - 0.03, s - 1.6 + 1.6 * m + 0.03, 6.04, 6.1, F + 1.1, F + 2.3, WHITE)
		_panel_sign(_p(s, 6.12), _n, F + 2.42, 3.0, 0.52, [[["QUẦY VÉ 1 – TICKETS", "QUẦY VÉ 2 – TICKETS", "ĐĂNG KÝ TÀU – CHECK-IN", "HƯỚNG DẪN – INFORMATION"][k], 0.24]], BANNER)
	_panel_sign(_p(11.0, 6.1), _n, F + 3.15, 13.0, 0.85, [["BÁN VÉ THAM QUAN VỊNH LAN HẠ – CÁT BÀ", 0.36], ["LAN HA BAY SIGHTSEEING TICKETS", 0.19]], Color("b5281f"))
	for e: Array in [[26.4, "NAM – MEN"], [29.0, "NỮ – WOMEN"]]:
		_door(_p(e[0], 6.0), _u, _n, F, 0.95, 2.1, Color("5a6a70"))
		_panel_sign(_p(e[0], 6.1), _n, F + 2.25, 1.2, 0.3, [[e[1], 0.15]], TEAL)
	_panel_sign(_p(27.7, 6.1), _n, F + 2.75, 3.2, 0.5, [["NHÀ VỆ SINH – WC", 0.26]], BANNER)
	for k in 4: # tủ mát nước uống
		var s := 20.2 + 1.05 * k
		_box("trim", s, s + 0.95, 6.1, 6.8, F, F + 2.0, [Color("c5362b"), Color("2a6fc4"), Color("e7e7e2"), Color("1f7a4b")][k], true)
		_panel("glass", _p(s + 0.08, 6.82), _p(s + 0.87, 6.82), F + 0.35, F + 1.72, _n, Color("7fa3ad"))
		for r in 4:
			for q in 5:
				var c := _p(s + 0.17 + 0.15 * q, 6.86)
				_box3("trim", _v(c, F + 0.42 + 0.33 * r) - Vector3(0.03, 0, 0.012), _v(c, F + 0.60 + 0.33 * r) + Vector3(0.03, 0, 0.012), Color.from_hsv(fposmod(0.13 * (q + r * 2 + k), 1.0), 0.55, 0.8))
	var keep := _y
	_y = F - 0.15
	for t: float in [9.4, 11.4, 16.8, 18.8, 22.4, 24.4]: # băng ghế thép quay ra vịnh
		for k in 7:
			var s := 3.6 + 3.9 * k
			if t < 13.0 or k % 3 != 1:
				_n = -_n
				_bench_steel(_p(s, -t))
				_n = -_n
	_y = keep
	for k in 6: # rào trắng giữa các cột chữ V, chừa hai lối ra
		var span := (L + 1.0) / 6.0
		if k == 1 or k == 4:
			continue
		_orn_fence(_p(-0.5 + span * k + 0.05, 29.45), _p(-0.5 + span * (k + 1) - 0.05, 29.45), F)
	for k in 6: # dây cờ dưới mái sóng (ảnh 74)
		var s := 2.2 + 5.3 * k
		_garland(_q(s, 15.4, F + 3.75), _q(s + 0.6, 26.0, F + 3.85), 0.55)
	for k in 3:
		_garland(_q(1.0 + 10.0 * k, 21.0, F + 3.9), _q(11.0 + 10.0 * k - 0.4, 21.0, F + 3.9), 0.6)
	for s: float in [4.0, 11.5, 19.0, 26.5]: # đèn ống, quạt trần
		for t: float in [10.5, 18.0, 23.5]:
			_box("bulb", s - 0.6, s + 0.6, t - 0.05, t + 0.05, F + 3.62, F + 3.69, Color("fff3d6"), false, true)
			_strut(_q(s, t, F + 3.69), _q(s, t, F + 4.5), 0.02, Color("8d9396"))
		_night(_q(s, 14.0, F + 3.2), 13.0, Color("fff0d2"))
		var c := _q(s + 3.0, 10.5, F + 3.4)
		_tube(c, c + Vector3.UP * 1.4, 0.02, 0.02, Color("e9e9e4"), "trim", 5)
		for m in 3:
			var a := TAU * m / 3.0 + s
			_xf = Transform3D(Basis(Vector3.UP, a), c)
			_box3("trim", Vector3(0.1, -0.02, -0.07), Vector3(0.75, 0.0, 0.07), Color("e4e2da"))
			_xf = Transform3D.IDENTITY
	# bản đồ vịnh, bảng giờ tàu, thùng rác, chậu cây, bình nước
	_bay_picture(_p(-0.35, 10.4), _n, _u, F + 0.9, 4.2, 1.9, 3)
	_strut(_q(-0.35, 8.4, F), _q(-0.35, 8.4, F + 2.8), 0.07, Color("8d9396"))
	_strut(_q(-0.35, 12.4, F), _q(-0.35, 12.4, F + 2.8), 0.07, Color("8d9396"))
	_label("SƠ ĐỒ TUYẾN THAM QUAN VỊNH LAN HẠ", _q(-0.28, 10.4, F + 2.66), _d3(_u), 0.16, 4.0, Color("20303a"), 60.0, 4)
	for e: Array in [[1.2, 14.0], [30.0, 14.2], [1.4, 27.4], [30.2, 27.2], [16.0, 14.6]]:
		_plant(_p(e[0], e[1]), F, int(e[0]))
	for e: Array in [[8.0, 14.6], [23.4, 26.2]]:
		_y = F - 0.12
		_bin(_p(e[0], e[1]))
	_y = 2.45


## Tranh vịnh Lan Hạ vẽ bằng mảng màu (trời, nước, các hòn đảo). c: tâm mép dưới, d dọc tranh, n mặt nhìn.
## Băng ghế chờ bốn chỗ: dầm thép, chân chữ T, mặt ngồi và lưng cong đột lỗ, tay vịn. Khách ngồi quay về -_n.
func _bench_steel(c: Vector2) -> void:
	var y := _y + 0.15
	var dark := Color("55595c")
	var shell := Color("b4babd")
	_block("steel", c + _n * 0.06, _u, 2.36, 0.07, y + 0.30, y + 0.37, dark)
	for s: float in [-0.82, 0.82]:
		_block("steel", c + _u * s + _n * 0.06, _u, 0.06, 0.06, y + 0.03, y + 0.31, dark)
		_block("steel", c + _u * s + _n * 0.02, _n, 0.62, 0.07, y, y + 0.04, dark)
	# mặt cắt ghế theo chiều sâu: mép trước cuộn xuống, mặt ngồi võng, lưng ngả (d dọc _n, cao)
	const PROF := [Vector2(-0.27, 0.37), Vector2(-0.25, 0.425), Vector2(-0.12, 0.425), Vector2(0.06, 0.40), Vector2(0.17, 0.42), Vector2(0.22, 0.52), Vector2(0.27, 0.72), Vector2(0.31, 0.90), Vector2(0.34, 0.905)]
	for k in 4:
		var p := c + _u * (-0.84 + 0.56 * k)
		for i in PROF.size() - 1:
			var a: Vector2 = PROF[i]
			var b: Vector2 = PROF[i + 1]
			var t := (b - a).normalized()
			var up := (_d3(_n) * -t.y + Vector3.UP * t.x).normalized()
			var q := []
			for e: Array in [[a, -0.25], [b, -0.25], [b, 0.25], [a, 0.25]]:
				q.append(_v(p + _n * (e[0] as Vector2).x + _u * float(e[1]), y + (e[0] as Vector2).y))
			_quad("steel", q[0], q[1], q[2], q[3], up, shell)
			_quad("steel", q[0] - up * 0.014, q[1] - up * 0.014, q[2] - up * 0.014, q[3] - up * 0.014, -up, shell.darkened(0.25))
			if i in [2, 6]: # hàng lỗ đột
				for h in 4:
					var m: Vector3 = (q[0] + q[1]) * 0.5 + _d3(_u) * (0.1 + 0.1 * h) + up * 0.003
					var r: Vector3 = (q[1] - q[0]) * 0.32
					_quad("steel", m - r - _d3(_u) * 0.025, m + r - _d3(_u) * 0.025, m + r + _d3(_u) * 0.025, m - r + _d3(_u) * 0.025, up, Color("6f767a"))
	for k in 5: # tay vịn
		var p := c + _u * (-1.12 + 0.56 * k)
		_block("steel", p - _n * 0.02, _n, 0.38, 0.045, y + 0.60, y + 0.635, dark)
		_block("steel", p - _n * 0.18, _n, 0.03, 0.03, y + 0.36, y + 0.61, dark)
		_block("steel", p + _n * 0.14, _n, 0.03, 0.03, y + 0.36, y + 0.61, dark)
	_wall_hit(_v(c - _u * 1.15, y), _v(c + _u * 1.15, y), 0.8)


func _bay_picture(c: Vector2, d: Vector2, n: Vector2, y: float, w: float, h: float, k: int) -> void:
	_block("trim", c, d, w + 0.12, 0.05, y - 0.06, y + h + 0.06, Color("e9e9e4"))
	var at := func(a: float, b: float, lift: float) -> Vector3: return _v(c + d * (a - 0.5) * w + n * (0.028 + lift), y + b * h)
	var o := _d3(n)
	for i in 5:
		var tone := Color("8fc4e0").lerp(Color("e6eef0"), i / 4.0)
		_quad("trim", at.call(0.0, 1.0 - 0.13 * i, 0.0), at.call(1.0, 1.0 - 0.13 * i, 0.0), at.call(1.0, 0.87 - 0.13 * i, 0.0), at.call(0.0, 0.87 - 0.13 * i, 0.0), o, tone)
	_quad("trim", at.call(0.0, 0.36, 0.001), at.call(1.0, 0.36, 0.001), at.call(1.0, 0.0, 0.001), at.call(0.0, 0.0, 0.001), o, Color("2f8f8c"))
	for i in 7:
		var x := fposmod(0.13 + 0.271 * i + 0.17 * k, 0.86) + 0.05
		var hh := 0.16 + 0.22 * fposmod(0.37 * i + 0.21 * k, 1.0)
		var ww := 0.05 + 0.05 * fposmod(0.53 * i, 1.0)
		var far := i < 3
		var col := Color("7f9c93") if far else Color("3f6b41").lightened(0.06 * (i % 3))
		var b := 0.36 if far else 0.30 - 0.03 * (i % 3)
		var l := 0.002 + 0.001 * i
		_quad("trim", at.call(maxf(x - ww, 0.0), b, l), at.call(minf(x + ww, 1.0), b, l), at.call(minf(x + ww * 0.62, 1.0), b + hh * 0.75, l), at.call(maxf(x - ww * 0.7, 0.0), b + hh * 0.66, l), o, col)
		_tri("trim", at.call(maxf(x - ww * 0.7, 0.0), b + hh * 0.66, l), at.call(minf(x + ww * 0.62, 1.0), b + hh * 0.75, l), at.call(x, b + hh, l), o, col.lightened(0.05))
		if not far:
			_quad("trim", at.call(maxf(x - ww, 0.0), b, l + 0.0005), at.call(minf(x + ww, 1.0), b, l + 0.0005), at.call(minf(x + ww * 0.94, 1.0), b + 0.03, l + 0.0005), at.call(maxf(x - ww * 0.94, 0.0), b + 0.03, l + 0.0005), o, Color("d6cfbd"))
	for i in 3:
		var x := 0.2 + 0.27 * i
		_quad("trim", at.call(x, 0.12 + 0.05 * i, 0.012), at.call(x + 0.07, 0.12 + 0.05 * i, 0.012), at.call(x + 0.06, 0.09 + 0.05 * i, 0.012), at.call(x + 0.01, 0.09 + 0.05 * i, 0.012), o, Color("8c4a32"))


# ---------- mái xanh cạnh sân bến, lối đi có mái, ki-ốt ----------

func _pavilion() -> void:
	# lối đi có mái xanh nhạt nối nhà chờ với cổng
	var a := _g([1158.7, 519.6])
	var b := _g([1162.3, 533.4])
	var d := (b - a).normalized()
	var o := d.orthogonal()
	var L := a.distance_to(b)
	for i in 5:
		for s: float in [-1.4, 1.4]:
			var p := a + d * (0.4 + (L - 0.8) * i / 4.0) + o * s
			_tube(_v(p, 2.3), _v(p, 5.05), 0.05, 0.05, WHITE, "trim", 8, false)
			_wall_hit(_v(p - d * 0.05, 2.3), _v(p + d * 0.05, 2.3), 2.4)
		var m := a + d * (0.4 + (L - 0.8) * i / 4.0)
		_strut(_v(m - o * 1.6, 5.05), _v(m + o * 1.6, 5.05), 0.07, WHITE)
	for i in 6:
		var t0 := PI * i / 6.0
		var t1 := PI * (i + 1) / 6.0
		var e0 := -1.65 * cos(t0)
		var e1 := -1.65 * cos(t1)
		var y0 := 5.1 + 0.42 * sin(t0)
		var y1 := 5.1 + 0.42 * sin(t1)
		_quad("clear", _v(a + o * e0, y0), _v(b + o * e0, y0), _v(b + o * e1, y1), _v(a + o * e1, y1), (_d3(o) * (y0 - y1) + Vector3.UP * (e1 - e0)).normalized(), Color("9cc6d8"))
	# mái tôn xanh đậm: bãi xe máy, tranh vịnh (ảnh 10, 30, 89)
	_aim([1167.5, 521.0], _dir(0.2, 1.0), _dir(1.0, -0.2))
	_o -= _u * 6.2 + _n * 5.0
	_box("tile", 0.0, 12.4, 0.0, 10.0, 2.0, 2.5, Color("aaa598"), true)
	for i in 4:
		for t: float in [0.35, 9.65]:
			var s := 0.4 + 3.87 * i
			_tube(_q(s, t, 2.4), _q(s, t, 5.3), 0.09, 0.09, WHITE, "trim", 9, false)
			_hit_box(s - 0.1, s + 0.1, t - 0.1, t + 0.1, 2.5, 5.0)
		_strut(_q(0.4 + 3.87 * i, 0.3, 5.3), _q(0.4 + 3.87 * i, 9.7, 5.3), 0.12, WHITE)
	_ridge_roof("sheet", -0.7, 13.1, -0.8, 10.8, 5.36, 1.6, DEEP_BLUE, true, true)
	for k in 3:
		_bay_picture(_p(2.35 + 3.87 * k, 0.4), _u, _n, 3.2, 3.2, 1.55, k)
	_bay_picture(_p(6.2, 0.3), _u, -_n, 3.2, 9.6, 1.55, 5)
	_label("VỊNH LAN HẠ – QUẦN ĐẢO CÁT BÀ", _q(6.2, 0.24, 4.95), -_face(), 0.3, 9.0, OFF, 160.0, 5)
	for s: float in [3.2, 9.2]:
		_box("bulb", s - 0.6, s + 0.6, 4.95, 5.05, 5.0, 5.06, Color("fff3d6"), false, true)
	_night(_q(6.2, 5.0, 4.6), 11.0, Color("fff0d2"))
	_panel_sign(_p(12.7, 5.0), _u, 4.55, 4.2, 0.55, [["BÃI ĐỂ XE MÁY – MOTORBIKE PARKING", 0.2]], BANNER)
	# ki-ốt trắng
	_aim([1167.0, 511.6], _dir(0.12, 1.0), _dir(1.0, -0.1))
	_o -= _u * 3.2 + _n * 1.8
	_house(0, 6.4, 0, 3.6, 2.45, 2.9, WHITE)
	_box("wall", -0.3, 6.7, -0.3, 4.6, 5.35, 5.6, Color("f4f4f0"), true, true)
	for k in 3:
		_window(_p(1.2 + 2.0 * k, 3.6), _u, _n, 3.35, 1.6, 1.2, 2, Color("e9e9e4"))
	_box("trim", 0.2, 6.2, 3.6, 4.05, 3.24, 3.32, Color("dcdad2"))
	_panel_sign(_p(3.2, 4.66), _n, 5.0, 5.4, 0.55, [["HỖ TRỢ DU KHÁCH – TOURIST SUPPORT", 0.22]], TEAL)
	_door(_p(0.0, 1.8), _n, -_u, 2.45, 0.95, 2.1)


# ---------- cổng chào ----------

func _welcome_gate() -> void:
	var y := 2.36
	_aim([1165.9, 537.4], _dir(0.25, 0.968), _dir(-0.968, 0.25)) # _n: phía khách từ phố đi vào
	var stone := Color("7a4f3c")
	for q: Array in [[-5.7, 3.5, 0.62], [-2.95, 5.4, 0.8], [2.95, 5.4, 0.8], [5.7, 3.5, 0.62]]:
		_box("granite", float(q[0]) - q[2] * 0.72, float(q[0]) + q[2] * 0.72, -q[2] * 0.72, q[2] * 0.72, y - 0.5, y + 0.4, stone.darkened(0.2), true)
		_box("granite", float(q[0]) - q[2] * 0.5, float(q[0]) + q[2] * 0.5, -q[2] * 0.5, q[2] * 0.5, y + 0.4, y + float(q[1]), stone, true)
		_box("granite", float(q[0]) - q[2] * 0.66, float(q[0]) + q[2] * 0.66, -q[2] * 0.66, q[2] * 0.66, y + float(q[1]), y + float(q[1]) + 0.2, stone.lightened(0.1))
	# bảng hình con thuyền xanh trắng, cuộn mây hai đầu
	var hull := PackedVector2Array([Vector2(-4.6, 6.75), Vector2(-3.5, 5.72), Vector2(3.5, 5.72), Vector2(4.6, 6.75), Vector2(3.4, 6.95), Vector2(-3.4, 6.95)])
	var draw := func(ring: PackedVector2Array, t: float, col: Color) -> void:
		var idx := Geometry2D.triangulate_polygon(ring)
		for i in range(0, idx.size(), 3):
			for s: float in [-1.0, 1.0]:
				_tri("trim", _q(ring[idx[i]].x, t * s, y + ring[idx[i]].y), _q(ring[idx[i + 1]].x, t * s, y + ring[idx[i + 1]].y), _q(ring[idx[i + 2]].x, t * s, y + ring[idx[i + 2]].y), _face() * s, col)
	draw.call(hull, 0.22, Color("1f63ad"))
	for i in hull.size():
		var p := hull[i]
		var q := hull[(i + 1) % hull.size()]
		var nn := (q - p).orthogonal().normalized()
		if nn.dot((p + q) * 0.5 - Vector2(0, 6.3)) < 0.0:
			nn = -nn
		_quad("trim", _q(p.x, -0.22, y + p.y), _q(q.x, -0.22, y + q.y), _q(q.x, 0.22, y + q.y), _q(p.x, 0.22, y + p.y), (_d3(_u) * nn.x + Vector3.UP * nn.y).normalized(), Color("e9eef2"))
	draw.call(PackedVector2Array([Vector2(-4.4, 6.72), Vector2(-3.42, 5.86), Vector2(-3.42, 5.76), Vector2(3.42, 5.76), Vector2(3.42, 5.86), Vector2(4.4, 6.72), Vector2(3.4, 5.98), Vector2(-3.4, 5.98)]), 0.232, WHITE)
	for s: float in [-1.0, 1.0]:
		for c: Array in [[4.35, 6.95, 0.42], [3.75, 7.15, 0.34], [4.85, 6.6, 0.26], [3.2, 7.12, 0.24]]: # cuộn mây
			for m in 14:
				var a0 := TAU * m / 14.0
				var a1 := TAU * (m + 1) / 14.0
				var r: float = c[2]
				var p0 := Vector2(float(c[0]) * s + cos(a0) * r, float(c[1]) + sin(a0) * r)
				var p1 := Vector2(float(c[0]) * s + cos(a1) * r, float(c[1]) + sin(a1) * r)
				for g: float in [-1.0, 1.0]:
					_tri("trim", _q(float(c[0]) * s, 0.16 * g, y + float(c[1])), _q(p0.x, 0.16 * g, y + p0.y), _q(p1.x, 0.16 * g, y + p1.y), _face() * g, WHITE)
				_quad("trim", _q(p0.x, -0.16, y + p0.y), _q(p1.x, -0.16, y + p1.y), _q(p1.x, 0.16, y + p1.y), _q(p0.x, 0.16, y + p0.y), (_d3(_u) * cos(a0) + Vector3.UP * sin(a0)).normalized(), Color("dfe6ea"))
	for g: float in [1.0, -1.0]:
		_label("CÁT BÀ KÍNH CHÀO QUÝ KHÁCH", _q(0.0, 0.25 * g, y + 6.56), _face() * g, 0.46, 6.6, OFF, 420.0, 8)
		_label("WELCOME TO CAT BA", _q(0.0, 0.25 * g, y + 6.13), _face() * g, 0.24, 4.6, OFF, 220.0, 5)
		_quad("plain", _q(-2.5, 0.3 * g, y + 5.2), _q(2.5, 0.3 * g, y + 5.2), _q(2.5, 0.3 * g, y + 4.55), _q(-2.5, 0.3 * g, y + 4.55), _face() * g, Color("c2241c"))
		_label("BẾN TÀU DU LỊCH CÁI BÈO", _q(0.0, 0.34 * g, y + 4.88), _face() * g, 0.32, 4.6, Color("ffd84a"), 260.0, 6)
	for k in 5: # năm lá cờ, quốc kỳ ở giữa
		var p := _p(-1.9 + 0.95 * k, 0.0)
		_flag(p, y + 6.9, 2.0 if k != 2 else 2.7, _dir(0.8, -0.6), 0.95 if k != 2 else 1.35, [Color("e8c22e"), Color("2f6fc0"), Color("d0241c"), Color("3a9a57"), Color("e87f2e")][k], k == 2)
	# bảng nội quy hai bên
	for e: Array in [[-4.35, "NỘI QUY BẾN TÀU"], [4.35, "QUY ĐỊNH AN TOÀN"]]:
		var c := _p(e[0], 0.35)
		_y = y - 0.12
		_board(c, _n, 1.75, 1.65, e[1], 8)
	_y = 2.45


# ---------- cầu dẫn và phao nổi ----------

func _gangway() -> void:
	var a := _g([1168.6, 470.9])
	var b := _g([1186.9, 466.0])
	var d := (b - a).normalized()
	var o := d.orthogonal()
	var y0 := 2.34
	const DECK := 0.8
	var conc := Color("a9a598")
	var pa := _v(a, y0)
	var pb := _v(b, DECK + 0.02)
	var w := _d3(o) * 1.65
	var dn := Vector3.UP * 0.34
	_quad("ramp", pa - w, pa + w, pb + w, pb - w, Vector3.UP, conc)
	_quad("ramp", pa - w - dn, pa + w - dn, pb + w - dn, pb - w - dn, Vector3.DOWN, conc.darkened(0.3))
	_solid(pa - w, pa + w, pb + w, pb - w)
	for s: float in [-1.0, 1.0]:
		_quad("ramp", pa + w * s, pb + w * s, pb + w * s - dn, pa + w * s - dn, _d3(o) * s, conc.darkened(0.15))
		_solid(pa + w * s, pb + w * s, pb + w * s - dn, pa + w * s - dn)
		_pipe_rail(pa + w * 0.95 * s, pb + w * 0.95 * s - _d3(d) * 1.2 + Vector3.UP * 0.1, Color("d5d9db"))
	for k in 30: # gờ chống trượt
		var p := pa.lerp(pb, (k + 0.5) / 30.0) + Vector3.UP * 0.006
		_quad("ramp", p - w * 0.9 - _d3(d) * 0.04, p + w * 0.9 - _d3(d) * 0.04, p + w * 0.9 + _d3(d) * 0.04, p - w * 0.9 + _d3(d) * 0.04, Vector3.UP, conc.darkened(0.25))
	for k in 3:
		for s: float in [-1.25, 1.25]:
			var p := a.lerp(b, 0.22 + 0.27 * k) + o * s
			_tube(_v(p, -4.0), _v(p, lerpf(y0, DECK, 0.22 + 0.27 * k) - 0.3), 0.2, 0.2, Color("8d8a7e"), "ramp", 9, false)
	# phao bê tông hình chữ nhật xiên (Esri), cọc thép giữ bốn góc
	var ring := PackedVector2Array([_g([1187.8, 472.4]), _g([1193.3, 472.2]), _g([1188.9, 455.0]), _g([1183.9, 455.0])])
	_flat("ramp", ring, DECK, Color("b4b0a3"))
	for i in 4:
		var p := ring[i]
		var q := ring[(i + 1) % 4]
		var n := _outward(ring, p, q)
		_panel("ramp", p, q, 0.12, DECK, n, Color("9c988b"))
		_panel("ramp", p, q, -1.1, 0.12, n, Color("4a4b40"))
		_solid(_v(p, -1.4), _v(q, -1.4), _v(q, DECK), _v(p, DECK))
		_block("slab", (p + q) * 0.5 - n * 0.12, (q - p).normalized(), p.distance_to(q), 0.24, DECK, DECK + 0.13, Color("e0c23a") if i % 2 else Color("c8c4b8"))
		for e: Array in _walk(PackedVector2Array([p, q]), 1.9, 0.9):
			_tire(_v(e[0], 0.42), _d3(n), 0.36)
		var c := p + (p - (ring[0] + ring[2]) * 0.5).normalized() * 0.55
		_tube(_v(c, -5.0), _v(c, 3.6), 0.23, 0.23, Color("6b6f70"), "trim", 12)
		_tube(_v(c, 3.6), _v(c, 3.95), 0.27, 0.05, Color("e6e6e0"), "trim", 12)
		_tube(_v(c, DECK - 0.1), _v(c, DECK + 0.15), 0.36, 0.36, Color("3c4042"), "trim", 12)
		_wall_hit(_v(c - Vector2(0.2, 0), -1.0), _v(c + Vector2(0.2, 0), -1.0), 4.6)
	for e: Array in [[1187.8, 470.2], [1192.1, 469.6], [1190.6, 463.6], [1189.3, 458.4], [1184.9, 457.2]]: # cọc bích sừng bò sát mép phao
		var p := _g(e)
		var along := _dir(0.24, 0.97)
		_block("trim", p, along, 0.34, 0.15, DECK, DECK + 0.018, Color("7d8285"))
		for s: float in [-0.08, 0.08]:
			_tube(_v(p + along * s, DECK), _v(p + along * s, DECK + 0.11), 0.028, 0.024, Color("6d7275"), "trim", 8)
		_tube(_v(p - along * 0.21, DECK + 0.145), _v(p, DECK + 0.12), 0.018, 0.03, Color("6d7275"), "trim", 8)
		_tube(_v(p + along * 0.21, DECK + 0.145), _v(p, DECK + 0.12), 0.018, 0.03, Color("6d7275"), "trim", 8)
	for e: Array in [[1190.0, 471.4, 0.1, 1.0], [1186.3, 455.7, 0.0, -1.0]]:
		var p := _g(e)
		_tube(_v(p, DECK), _v(p, DECK + 1.5), 0.04, 0.04, Color("d8dadb"), "trim", 7)
		_buoy(_v(p, DECK + 1.15) + _d3(_dir(e[2], e[3])) * -0.08, -_d3(_dir(e[2], e[3])))
	# cổng ở đầu cầu dẫn (ảnh 15, 42): hai trụ tròn, trụ cao có dây văng và một phần tư mặt trời đỏ, vòng tròn mảnh
	var g := a + d * 0.7
	var y := y0 - 0.04
	var cream := Color("d9ccb2")
	for e: Array in [[2.5, 4.3, 0.32], [-2.5, 9.6, 0.36]]:
		var p := g + o * float(e[0])
		_block("slab", p, d, 1.1, 1.1, y - 0.5, y + 0.28, Color("b8b3a5"), true)
		_tube(_v(p, y + 0.2), _v(p, y + float(e[1])), e[2], float(e[2]) * 0.86, cream, "wall", 16)
		_tube(_v(p, y + float(e[1])), _v(p, y + float(e[1]) + 0.12), float(e[2]) * 1.05, float(e[2]) * 0.9, WHITE, "trim", 16)
		_wall_hit(_v(p - d * 0.3, y), _v(p + d * 0.3, y), 4.0)
	var high := _v(g - o * 2.5, y + 9.2)
	for k in 9: # chùm dây
		_strut(high, _v(g + o * lerpf(-1.9, 2.5, k / 8.0), y + 4.65), 0.022, Color("e9e9e4"))
	var hub := _v(g - o * 2.2, y + 5.0)
	for k in 8: # một phần tư mặt trời
		var a0 := PI * 0.5 * k / 8.0
		var a1 := PI * 0.5 * (k + 1) / 8.0
		for s: float in [-1.0, 1.0]:
			_tri("trim", hub + _d3(d) * 0.05 * s, hub + _d3(d) * 0.05 * s + (_d3(o) * cos(a0) + Vector3.UP * sin(a0)) * 1.7, hub + _d3(d) * 0.05 * s + (_d3(o) * cos(a1) + Vector3.UP * sin(a1)) * 1.7, _d3(d) * s, Color("cf3226"))
	_block("trim", g, o, 5.4, 0.16, y + 3.05, y + 4.6, Color("1f5fa8"))
	for q: float in [3.0, 4.58]:
		_block("trim", g, o, 5.6, 0.24, y + q, y + q + 0.08, WHITE)
	for s: float in [-1.0, 1.0]:
		_label("VỊNH LAN HẠ", _v(g + d * 0.09 * s, y + 4.24), _d3(d) * s, 0.46, 4.6, OFF, 380.0, 8)
		_label("MỘT TRONG NHỮNG VỊNH ĐẸP NHẤT THẾ GIỚI", _v(g + d * 0.09 * s, y + 3.76), _d3(d) * s, 0.24, 5.0, Color("ffe27a"), 200.0, 5)
		_label("LAN HA BAY – ONE OF THE MOST BEAUTIFUL BAYS IN THE WORLD", _v(g + d * 0.09 * s, y + 3.36), _d3(d) * s, 0.16, 5.0, OFF, 120.0, 3)
	var mid := _v(g + d * 0.5, y + 2.9)
	for k in 36: # vòng tròn mảnh ôm lối đi
		var a0 := TAU * k / 36.0
		var a1 := TAU * (k + 1) / 36.0
		var p0 := mid + (_d3(o) * cos(a0) + Vector3.UP * sin(a0)) * 3.35
		var p1 := mid + (_d3(o) * cos(a1) + Vector3.UP * sin(a1)) * 3.35
		if minf(p0.y, p1.y) > y - 0.15:
			_strut(p0, p1, 0.07, WHITE)


# ---------- bãi cỏ trước nhà chờ ----------

func _lawn() -> void:
	var ring := PackedVector2Array()
	for p in LAWN:
		ring.append(_g(p))
	_flat("grass", ring, 2.66, Color.WHITE)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		_block("slab", (a + b) * 0.5, (b - a).normalized(), a.distance_to(b) + 0.2, 0.26, 2.0, 2.72, Color("c9c5ba"), true)
	for i: int in [2, 3, 4]: # rào thấp trắng phía bờ kè (ảnh 63)
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var d := (b - a).normalized()
		for q: Array in _walk(PackedVector2Array([a, b]), 0.24, 0.2):
			_block("trim", q[0], d, 0.07, 0.03, 2.72, 3.22, WHITE)
		for h: float in [2.86, 3.06]:
			_strut(_v(a, h), _v(b, h), 0.035, WHITE)
	for e: Array in TIER_TREES:
		var p := _g(e)
		var y := 2.3 if float(e[0]) > 1167.9 or float(e[1]) < 487.0 else 2.42
		_pot_round(p, y, 0.95)
		_shrub.pop_back()
		_tiers.append([_v(p, y + 0.55), _rng.randf_range(0.85, 1.12)])
	for e: Array in [[1154.0, 492.6], [1158.6, 498.6], [1161.6, 503.6], [1159.6, 488.4]]:
		var p := _g(e)
		for m in 6:
			_shrub.append([_v(p + Vector2.from_angle(m * 1.05) * _rng.randf_range(0.2, 0.9), 2.62), _rng.randf_range(0.3, 0.55)])
	# bản đồ số du lịch, bảng nội quy, biển "quầy" (ảnh 63, 69, 81)
	_y = 2.55
	_board(_g([1163.6, 494.6]), _dir(1.0, -0.2), 2.6, 1.8, "BẢN ĐỒ SỐ HÓA DU LỊCH CÁT BÀ", 9)
	_board(_g([1164.8, 502.0]), _dir(1.0, -0.1), 2.2, 1.7, "NỘI QUY THAM QUAN VỊNH", 9)
	_board(_g([1161.0, 484.0]), _dir(0.8, -0.6), 1.8, 1.4, "HƯỚNG DẪN AN TOÀN", 7)
	_y = 2.45
	# rào xếp hàng ra cầu tàu
	var a := _g([1146.4, 488.6])
	var b := _g([1161.6, 479.8])
	var o := (b - a).normalized().orthogonal()
	_pipe_rail(_v(a, 2.5), _v(b, 2.4), Color("d9dcdd"))
	_pipe_rail(_v(a + o * 2.3, 2.5), _v(b + o * 2.3 - (b - a).normalized() * 1.6, 2.4), Color("d9dcdd"))


# ---------- sân sau: xe khách, sân bóng, ki-ốt ----------

func _yard_things() -> void:
	var g := func(x: float, n: float) -> float: return _gh(_g([x, n]))
	# sân thể thao nhỏ (Esri: nền xanh lá, lòng xanh dương, giữa hồng)
	_aim([1079.6, 403.0], _dir(0.0, 1.0), _dir(1.0, 0.0))
	var y: float = 2.8
	_box("slab", -12.3, 12.3, -5.8, 5.8, 2.0, y, Color("4f8f6e"), true)
	_box("paint", -10.0, 10.0, -4.0, 4.0, y, y + 0.012, Color("3f5f9e"))
	_box("paint", -2.6, 2.6, -3.0, 3.0, y + 0.005, y + 0.02, Color("d98a92"))
	for q: Array in [[-10.0, 10.0, -4.0], [-10.0, 10.0, 4.0]]:
		_box("paint", q[0], q[1], float(q[2]) - 0.04, float(q[2]) + 0.04, y + 0.01, y + 0.026, OFF)
	for s: float in [-10.0, -2.6, 2.6, 10.0]:
		_box("paint", s - 0.04, s + 0.04, -4.0, 4.0, y + 0.01, y + 0.026, OFF)
	for t: float in [-4.5, 4.5]:
		_tube(_q(0.0, t, y), _q(0.0, t, y + 1.5), 0.04, 0.04, Color("30363a"), "trim", 7)
	for k in 19:
		_strut(_q(0.0, -4.5 + 0.5 * k, y + 0.75), _q(0.0, -4.5 + 0.5 * k, y + 1.45), 0.012, Color("2d3337"))
	for h: float in [0.75, 1.0, 1.22, 1.45]:
		_strut(_q(0.0, -4.5, y + h), _q(0.0, 4.5, y + h), 0.014 if h < 1.4 else 0.04, Color("2d3337") if h < 1.4 else OFF)
	_wall_hit(_q(0.0, -4.5, y), _q(0.0, 4.5, y), 1.4)
	# khung thép trắng chưa lợp cạnh bờ kè
	_aim([1141.4, 417.6], _dir(0.93, -0.36), _dir(0.36, 0.93))
	y = g.call(1141.0, 417.0)
	_box("slab", -5.0, 5.0, -4.0, 4.0, y - 0.4, y + 0.12, Color("cfc4a8"), true)
	for s: float in [-4.7, 0.0, 4.7]:
		for t: float in [-3.7, 3.7]:
			_box("trim", s - 0.07, s + 0.07, t - 0.07, t + 0.07, y + 0.1, y + 3.1, WHITE)
			_hit_box(s - 0.08, s + 0.08, t - 0.08, t + 0.08, y + 0.1, y + 3.0)
		_strut(_q(s, -3.8, y + 3.1), _q(s, 3.8, y + 3.1), 0.12, WHITE)
	for t: float in [-3.7, 0.0, 3.7]:
		_strut(_q(-4.8, t, y + 3.14), _q(4.8, t, y + 3.14), 0.10, WHITE)
	_orn_fence(_p(-4.7, -3.7), _p(4.7, -3.7), y + 0.12, 0.8)
	# các ki-ốt, nhà nhỏ theo mái trên ảnh vệ tinh
	_hut([1128.0, 372.8], _dir(0.3, 0.95), _dir(0.95, -0.3), 10.4, 6.6, g.call(1128.0, 373.0), 2.9, Color("e8e4d8"), Color("4b6fb0"), 1.0, true)
	_panel_sign(_p(5.2, 7.6), _n, 5.6, 5.2, 0.6, [["CÀ PHÊ – GIẢI KHÁT", 0.3]], Color("6b3a22"))
	_hut([1077.9, 353.6], _dir(0.93, -0.36), _dir(0.36, 0.93), 13.2, 9.4, g.call(1078.0, 356.0), 3.2, Color("dfe6ea"), Color("6f8fc4"), 1.4)
	_hut([1109.0, 454.0], _dir(0.95, -0.3), _dir(0.3, 0.95), 8.0, 4.8, g.call(1109.0, 454.0), 2.6, Color("e2ddcf"), Color("5a75ac"), 0.7)
	_aim([1147.4, 429.6], _dir(0.9, -0.42), _dir(0.42, 0.9)) # mái bạt xanh sát bờ kè
	y = g.call(1147.0, 430.0)
	for s: float in [-3.4, 3.4]:
		for t: float in [-1.8, 1.8]:
			_tube(_q(s, t, y - 0.1), _q(s, t, y + 2.7), 0.04, 0.04, Color("d8dadb"), "trim", 7)
	_ridge_roof("sheet", -3.8, 3.8, -2.2, 2.2, y + 2.7, 0.7, Color("7fb0d8"), true, true)
	# đống cát, đá san lấp (Esri: vệt sáng ở góc tây nam)
	_y = 2.6
	_heap(_g([1112.0, 357.6]), 4.8, 1.5, Color("d6c9a6"))
	_heap(_g([1105.6, 361.0]), 3.2, 1.0, Color("cdbf9d"))
	_y = 2.45
	# rào lưới thép quanh góc nam
	for e: Array in [[1070.4, 341.6], [1068.6, 350.0]]:
		_block("wall", _g(e), _dir(0.0, 1.0), 0.3, 0.3, 2.0, 4.0, Color("b9b4a6"))
	_strut(_v(_g([1070.4, 341.6]), 3.8), _v(_g([1068.6, 350.0]), 3.8), 0.05, Color("8d9396"))


func _yard_small() -> void:
	# quầy nước, hải sản khô dọc bờ kè, trước lối xuống cầu tàu
	var a := _dir(0.25, 0.97)
	for e: Array in [[1161.0, 466.0, 0], [1159.2, 460.0, 1], [1157.0, 453.6, 2], [1145.4, 413.0, 4], [1135.2, 380.0, 6], [1176.6, 531.0, 3]]:
		_y = _gh(_g(e)) - 0.02 if float(e[0]) < 1170.0 else 2.34
		_stall(_g(e), a, _dir(-0.97, 0.25) if float(e[0]) < 1170.0 else _dir(0.3, 1.0), [Color("2f74bd"), Color("cf4433"), Color("2f8a5a"), Color("e0b53a")][int(e[2]) % 4], int(e[2]))
	_y = 2.45
	# rào sắt di động đỏ trắng ở lối vào sân bến (ảnh 62)
	for e: Array in [[1160.2, 527.6, 0.2, 1.0], [1160.8, 529.8, 0.25, 1.0], [1141.0, 531.6, 1.0, -0.45], [1143.2, 530.6, 1.0, -0.45], [1130.0, 495.0, 0.5, 0.86], [1128.8, 492.8, 0.5, 0.86]]:
		_fence_panel(_g(e), _dir(e[2], e[3]), int(e[0]))
	for e: Array in [[1137.4, 532.8], [1147.4, 529.0], [1152.6, 478.8], [1110.0, 480.0], [1168.0, 474.6], [1168.6, 467.0]]:
		_cone(_g(e))
	for e: Array in [[1171.6, 482.0], [1154.4, 426.8], [1163.8, 542.6], [1136.0, 392.0]]:
		_bin(_g(e))
	# ghế đá nhìn ra vịnh
	for e: Array in [[1173.4, 494.0], [1170.6, 484.6], [1159.4, 447.6], [1154.4, 430.6], [1149.0, 412.0], [1144.0, 394.6], [1125.0, 357.4], [1096.0, 346.6]]:
		var c := _g(e)
		var d := _dir(0.27, 0.96) if float(e[0]) > 1137.0 else _dir(0.92, 0.38)
		_block("granite", c, d, 1.5, 0.42, 2.72, 2.8, Color("a8a49a"))
		for s: float in [-0.55, 0.55]:
			_block("granite", c + d * s, d, 0.14, 0.36, 2.3, 2.72, Color("97938a"))
		_wall_hit(_v(c - d * 0.75, 2.3), _v(c + d * 0.75, 2.3), 0.5)
	# thùng, lưới, phao xốp chất cạnh bờ kè phía nam
	for k in 9:
		var p := _g([1138.0 + _rng.randf_range(-2.2, 2.2) - 0.9 * k * 0.4, 386.0 - 2.3 * k * 0.6 + _rng.randf_range(-0.6, 0.6)])
		if k % 3 == 0:
			_tube(_v(p, 2.35), _v(p, 3.2), 0.29, 0.29, Color("2f62a8"), "trim", 11)
		elif k % 3 == 1:
			_beer(_v(p, 2.4), Color("2f6fb8"))
			_beer(_v(p, 2.67), Color("c8392e"))
		else:
			_block("wall", p, _dir(0.8, 0.5), 0.9, 0.55, 2.35, 2.8, Color("ecece6"))
	# dây cờ từ nhà chờ ra cổng
	_garland(_v(_g([1160.6, 512.0]), 6.2), _v(_g([1164.0, 515.4]), 5.2), 0.2)
	for e: Array in [[1162.9, 531.2, 1160.0, 519.4], [1186.4, 535.4, 1183.6, 521.0]]:
		_garland(_v(_g([e[0], e[1]]), 5.4), _v(_g([e[2], e[3]]), 5.4), 0.5)
	for e: Array in [[1186.4, 535.4], [1183.6, 521.0]]:
		_tube(_v(_g(e), 2.3), _v(_g(e), 5.5), 0.04, 0.035, Color("d8dadb"), "trim", 7)


# ---------- vết trên mặt sân, mặt đường ----------

func _marks_all() -> void:
	_dec = SurfaceTool.new()
	_dec.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yard := PackedVector2Array()
	for p in spec.yard:
		yard.append(_g(p))
	var apron := PackedVector2Array([_g([1166.5, 543.6]), _g([1187.6, 536.0]), _g([1183.2, 520.6]), _g([1174.6, 520.6]), _g([1176.0, 527.6]), _g([1166.0, 532.0])])
	var put := func(area: PackedVector2Array, p: Vector2, l: float, w: float, turn: float, kind: int, tone: float, k: float, y: float) -> void:
		var u := Vector2.from_angle(turn)
		var v := u.orthogonal()
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var q := p + u * e.x * l * 0.95 + v * e.y * w * 0.95
			if not Geometry2D.is_point_in_polygon(q, area) or (y < 0.0 and absf(_gh(q) - _gh(p)) > 0.03):
				return
		var h := y if y > 0.0 else _gh(p) + 0.02 + 0.004 * kind
		_decal(_v(p, h), _d3(u) * l, _d3(v) * w, kind, tone, k)
	var box := Rect2(_g([1070.0, 520.0]), Vector2(100.0, 180.0))
	for k in 260:
		var p := Vector2(_rng.randf_range(box.position.x, box.end.x), _rng.randf_range(box.position.y, box.end.y))
		match k % 5:
			0: put.call(yard, p, _rng.randf_range(2.0, 7.0), _rng.randf_range(0.5, 1.4), _rng.randf() * PI, 2, 0.12, 0.7, -1.0)
			1: put.call(yard, p, _rng.randf_range(0.8, 3.0), _rng.randf_range(0.6, 2.0), _rng.randf() * PI, 0, 0.16, 0.4, -1.0)
			2: put.call(yard, p, _rng.randf_range(0.8, 3.6), _rng.randf_range(0.7, 2.4), _rng.randf() * PI, 0, 0.58, 0.35, -1.0)
			3: put.call(yard, p, _rng.randf_range(6.0, 12.0), 0.17, -1.12 + _rng.randf_range(-0.4, 0.4), 1, 0.12, 0.3, -1.0)
			4: put.call(yard, p, _rng.randf_range(1.2, 3.6), _rng.randf_range(0.8, 2.0), 0.4, 3, _rng.randf_range(0.3, 0.5), 0.3, -1.0)
	for k in 60:
		var p := _g([_rng.randf_range(1165.0, 1188.0), _rng.randf_range(520.0, 544.0)])
		put.call(apron, p, _rng.randf_range(0.8, 3.5), _rng.randf_range(0.5, 1.4), _rng.randf() * PI, [0, 2, 0, 4][k % 4], [0.14, 0.12, 0.5, 0.34][k % 4], 0.55, 2.372 + 0.002 * (k % 4))
	for k in 170: # mặt đường: nứt, vá, vệt bánh xe theo dốc
		var s := _rng.randf_range(34.0, 770.0)
		var o := _rng.randf_range(-4.2, 4.2)
		var kind := [1, 2, 0, 3, 1][k % 5] as int
		if kind == 1:
			o = [-3.2, -1.7, 1.7, 3.2][_rng.randi() % 4]
		var l := [1.5, 5.0, 2.2, 1.8][kind] * _rng.randf_range(0.6, 1.3) as float
		var c := _at_road(s, o, 0.034 + 0.002 * kind)
		var u := (_at_road(s + l, o) - _at_road(s - l, o)) * 0.5
		var v := (_at_road(s, o + 1.0) - _at_road(s, o)) * ([0.9, 0.16, 0.7, 1.1][kind] as float)
		if _road_dir(s - l).dot(_road_dir(s + l)) > 0.995:
			_decal(c, u, v, kind, [0.13, 0.09, 0.10, 0.2][kind], [0.4, 0.32, 0.75, 0.45][kind])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground_decal.gdshader")
	mat.set_shader_parameter("noise_tex", _noise)
	_dec.index()
	var mi := MeshInstance3D.new()
	mi.name = "GroundMarks"
	mi.mesh = _dec.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 420.0
	add_child(mi)


# ---------- cây ----------

## Bàng Đài Loan trong bồn tròn: thân thẳng, tán xếp từng tầng ngang (ảnh 45).
func _tier_tree(lod: int, bark: Material) -> ArrayMesh:
	var lumps := []
	var tiers := [[2.3, 1.75], [3.15, 1.6], [3.95, 1.3], [4.65, 0.95], [5.25, 0.55]]
	for i in tiers.size():
		var n: int = [5, 5, 4, 3, 1][i]
		for k in n:
			var a := TAU * k / n + i * 0.7
			var r: float = float(tiers[i][1]) * (0.58 if n > 1 else 0.0)
			lumps.append([cos(a) * r, tiers[i][0], sin(a) * r, float(tiers[i][1]) * 0.62, 0.20])
	var crown := _leafy(lumps, 14 if lod == 0 else 4, 0.36 if lod == 0 else 0.7, 2.0)
	crown.surface_set_material(0, _leaf_mat)
	var wood := _proto(func() -> void:
		_tube(Vector3.ZERO, Vector3(0, 5.3, 0), 0.09, 0.02, Color("8b7a66"), "_", 7 if lod == 0 else 4, false)
		if lod == 0:
			for i in tiers.size() - 1:
				for k in 5:
					var a := TAU * k / 5.0 + i * 0.7
					_tube(Vector3(0, float(tiers[i][0]) - 0.3, 0), Vector3(cos(a), 0, sin(a)) * float(tiers[i][1]) * 0.8 + Vector3.UP * (float(tiers[i][0]) - 0.05), 0.03, 0.01, Color("8b7a66"), "_", 4, false))
	var arr := wood.surface_get_arrays(0)
	crown.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	crown.surface_set_material(1, bark)
	return crown


func _greens() -> void:
	var bark := Pbr.surface(Pbr.L_BARK, 0.9, 0.6, 0.85)
	var tiers := _tiers.map(func(q: Array) -> Transform3D: return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * float(q[1])), q[0]))
	Solids.trunks(tiers, 0.09, 5.0)
	for lod in 2:
		_multi("TierTrees%d" % lod, _tier_tree(lod, bark), tiers, 90.0, [0.0, 70.0][lod], [70.0, 900.0][lod])
	_grow("Beo", _shade, _shrub)


## Cây bóng mát (ba mức chi tiết) và bụi thấp: danh sách [vị trí, cỡ].
func _grow(prefix: String, shade: Array, shrub: Array) -> void:
	var trunk := Pbr.bark(false, Color("75604c"))
	var trees := shade.map(func(q: Array) -> Transform3D:
		var k := float(q[1])
		return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(k, k * _rng.randf_range(0.9, 1.15), k)), q[0]))
	if not trees.is_empty():
		Solids.trunks(trees, 0.26)
		for lod in 3:
			_multi("%sShade%d" % [prefix, lod], Vegetation._tree_mesh(lod, trunk, _leaf_mat, 0), trees, 80.0, [0.0, 70.0, 260.0][lod], [70.0, 260.0, 1800.0][lod])
	if not shrub.is_empty():
		_multi(prefix + "Shrubs", _shrub_mesh(), shrub.map(func(q: Array) -> Transform3D: return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * float(q[1])), q[0])), 80.0, 0.0, 220.0, false, PackedColorArray(), PackedColorArray(), _leaf_mat)


# ---------- xe ----------

func _stand_car(p: Vector2, d: Vector2, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), _v(p, y))


func _traffic() -> void:
	var maker := StreetDetails.new()
	var cars := []
	var put := func(e: Array, d: Vector2, col: Color, kind: int) -> void:
		cars.append([_stand_car(_g(e), d, _gh(_g(e)) + 0.02), col, kind])
	# theo ảnh vệ tinh: ba xe tối màu trước nhà chờ, dãy xe và xe 16 chỗ ở sân
	for e: Array in [[1143.0, 534.4], [1146.1, 534.2], [1151.2, 533.0]]:
		put.call(e, _dir(0.10, 1.0), Color("26282b"), 1)
	for e: Array in [[1136.0, 485.0], [1140.0, 484.0], [1143.2, 482.6]]:
		put.call(e, _dir(0.55, 0.84), Color("eeeeea"), 4)
	for e: Array in [[1131.0, 488.2, 0], [1133.6, 486.8, 1], [1146.4, 481.0, 3], [1149.0, 479.4, 1], [1147.0, 462.8, 1], [1150.6, 461.0, 0], [1146.0, 458.4, 3], [1149.6, 456.6, 0]]:
		put.call(e, _dir(0.55, 0.84), Color("2b2d31") if int(e[2]) else Color("3a3d44"), e[2])
	put.call([1118.0, 473.0], _dir(0.86, -0.5), Color("eeeeea"), 3)
	put.call([1093.0, 411.6], _dir(1.0, -0.15), Color("5a4a3a"), 1)
	put.call([1095.0, 392.4], _dir(1.0, -0.3), Color("a8adb0"), 1)
	put.call([1080.0, 352.6], _dir(0.92, 0.38), Color("2b2d31"), 3)
	for e: Array in [[212.0, 14.0], [215.4, 15.6], [228.0, 17.0], [231.0, 16.8], [246.0, 16.0], [262.0, 13.4], [330.0, 11.6], [339.0, 12.6], [356.0, 13.8], [372.0, 13.6], [381.0, 12.6]]: # khoảnh đỗ xe trên lưng dốc
		var p := _road_p(e[0], e[1])
		if _spans(float(e[0]) - 1.0, float(e[0]) + 1.0, [[296.0, 316.0]]).size() == 1:
			cars.append([_stand_car(p, _road_dir(e[0]).orthogonal(), _gh(p) + 0.02), maker._car_color(_rng), [0, 1, 2, 3, 1][_rng.randi() % 5]])
	for e: Array in [[84.0, 2.4, -1.0], [178.0, -2.4, 1.0], [300.0, 2.5, -1.0], [455.0, -2.5, 1.0], [604.0, 2.5, -1.0]]: # xe trên phố, đứng yên (trang trí); đi bên phải
		var o := 2.4 * signf(float(e[1]))
		cars.append([Transform3D(_slope_basis(e[0], _road_dir(e[0]) * signf(o)), _at_road(e[0], o, 0.02)), maker._car_color(_rng), [0, 1, 2, 4, 1][_rng.randi() % 5]])
	_cars_fine(cars, _car_mat)
	maker.free()
	var bikes := []
	_aim([1167.5, 521.0], _dir(0.2, 1.0), _dir(1.0, -0.2)) # xe máy dưới mái xanh
	_o -= _u * 6.2 + _n * 5.0
	for t: float in [3.0, 7.0]:
		for k in 15:
			if _rng.randf() < 0.86:
				bikes.append(_stand_car(_p(0.9 + 0.76 * k, t), _n.rotated(_rng.randf_range(-0.12, 0.12)), 2.52))
	for k in 12: # trước dãy nhà hàng
		var p := _g([1124.0 + 1.0 * k + (6.0 if k > 5 else 0.0), 548.6])
		bikes.append(_stand_car(p, _dir(0.15, 1.0).rotated(_rng.randf_range(-0.15, 0.15)), _gh(p) + 0.02))
	for k in 8:
		var p := _g([1156.8 - 0.62 * k, 481.6 + 0.36 * k])
		bikes.append(_stand_car(p, _dir(-0.95, 0.3).rotated(_rng.randf_range(-0.15, 0.15)), _gh(p) + 0.02))
	for e: Array in [[140.0, 1.0], [352.0, -1.0], [520.0, 1.0], [664.0, -1.0]]:
		bikes.append(Transform3D(_slope_basis(e[0], _road_dir(e[0]) * float(e[1])), _at_road(e[0], 3.6 * float(e[1]), 0.02)))
	_bikes_fine(bikes, _car_mat, "BeoBikes")
	# xe khách đo trên ảnh vệ tinh
	_coaches([[_g([1151.4, 474.4]), _dir(0.35, 0.93), HeavyModels.COACH, Color("eceae4")], [_g([1116.0, 444.2]), _dir(0.42, 0.9), HeavyModels.COACH, Color("c93a2c")],
		[_g([1121.6, 442.4]), _dir(0.42, 0.9), HeavyModels.COACH, Color("3f74b8")], [_g([1126.4, 441.2]), _dir(0.42, 0.9), HeavyModels.COACH, Color("e6e8ea")],
		[_g([1105.6, 442.4]), _dir(0.9, -0.42), HeavyModels.BOX, Color("e4e4de")]])


func _slope_basis(s: float, d: Vector2) -> Basis:
	var g := (_at_road(s + 1.5, 0.0) - _at_road(s - 1.5, 0.0)).normalized()
	if g.dot(_d3(d)) < 0.0:
		g = -g
	var x := Vector3.UP.cross(g).normalized()
	return Basis(x, g.cross(x), g)


func _coaches(list: Array) -> void:
	if not StreetDetails.MODELS:
		return
	var body := StaticBody3D.new()
	body.name = "CoachBody"
	add_child(body)
	for kind in 5:
		var at := []
		var paint := PackedColorArray()
		for q: Array in list:
			if q[2] != kind:
				continue
			var t := _stand(q[0], q[1], _gh(q[0]) + 0.02) * Transform3D(Basis(Vector3.UP, PI * 0.5))
			at.append(t)
			paint.append(q[3])
			var box := BoxShape3D.new()
			box.size = HeavyModels.BULK[kind]
			var shape := CollisionShape3D.new()
			shape.shape = box
			shape.transform = t.translated_local(Vector3(0, box.size.y * 0.5, 0))
			body.add_child(shape)
		if at.is_empty():
			continue
		var mesh := HeavyModels.heavy(kind)
		mesh.surface_set_material(0, _car_mat)
		_multi("Coach%d" % kind, mesh, at, 60.0, 0.0, 900.0, true, PackedColorArray(), paint)


# ---------- người ----------

func _visitors() -> void:
	var adults := Crowd.ADULTS
	var put := func(p: Vector2, y: float, yaw: float, talk := false) -> void:
		Crowd.add(adults[_rng.randi() % adults.size()], PackedVector3Array([_v(p, y)]), yaw, talk, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	var stroll := func(pts: Array) -> void:
		Crowd.add(adults[_rng.randi() % adults.size()], PackedVector3Array(pts), 0.0, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	_hall_frame()
	for e: Array in [[4.0, 8.0], [9.2, 7.9], [13.4, 8.1], [24.0, 14.0], [15.0, 27.4], [6.0, 27.2]]:
		Crowd.add_group(_q(e[0], e[1], F), 2 + _rng.randi() % 2, _rng)
	for k in 5:
		put.call(_p(3.0 + 5.4 * k, 27.6), F, _rng.randf() * TAU, k % 2 == 0)
	stroll.call([_q(2.0, 13.6, F), _q(29.0, 13.6, F)])
	stroll.call([_q(4.6, 20.4, F), _q(28.0, 20.4, F)])
	# ra cầu tàu
	stroll.call([_v(_g([1166.0, 474.0]), 2.3), _v(_g([1177.4, 502.0]), 2.3)])
	stroll.call([_v(_g([1163.6, 461.0]), 2.3), _v(_g([1148.6, 410.0]), 2.3)])
	stroll.call([_v(_g([1146.6, 406.0]), 2.3), _v(_g([1138.2, 372.0]), 2.3)])
	stroll.call([_v(_g([1126.0, 356.6]), 2.3), _v(_g([1090.0, 343.0]), 2.3)])
	for e: Array in [[1189.6, 464.6, 0.8], [1190.6, 469.0, 0.8], [1175.0, 535.6, 2.36], [1181.0, 530.0, 2.36], [1171.0, 539.0, 2.36], [1164.6, 468.0, 2.3], [1155.4, 484.0, 0.0], [1127.6, 480.0, 0.0], [1139.0, 474.0, 0.0], [1111.0, 436.0, 0.0], [1144.0, 527.0, 0.0]]:
		var p := _g(e)
		Crowd.add_group(_v(p, float(e[2]) if float(e[2]) > 0.0 else _gh(p)), 2 + _rng.randi() % 2, _rng)
	put.call(_g([1174.0, 468.6]), 2.0, 1.4)
	put.call(_g([1160.0, 536.0]), 2.5, 1.2) # người soát vé ở cổng
	put.call(_g([1187.6, 467.6]), 0.8, 4.2)
	for e: Array in [[430.0, 500.0, 6.8], [600.0, 668.0, 6.8], [90.0, 140.0, 6.8], [690.0, 732.0, 6.8], [340.0, 430.0, -6.8], [560.0, 640.0, -6.8]]:
		var pts := []
		var n := ceili((float(e[1]) - float(e[0])) / 6.0)
		for i in n + 1:
			pts.append(_at_road(lerpf(e[0], e[1], float(i) / n), e[2], 0.17))
		stroll.call(pts)
	for e: Array in [[238.0, 13.0], [360.0, 10.6]]:
		var p := _road_p(e[0], e[1])
		Crowd.add_group(_v(p, _gh(p)), 3, _rng)


# ---------- đường đi thử (tests/check_catco.gd --part=beo) ----------

func _walk_on(name_: String, pts: Array) -> void:
	var r := PackedVector3Array()
	for p in pts:
		if p is Vector3:
			r.append(p)
		else:
			var q := _g(p)
			r.append(_v(q, float(p[2]) if p.size() > 2 else _gh(q)))
	walk_paths.append([name_, r])


func _routes() -> void:
	for e: Array in [["Phố Cái Bèo: từ ngã ba xuống khoảnh đỗ xe", 20.0, 210.0], ["Phố Cái Bèo: đoạn lưng dốc", 200.0, 420.0], ["Phố Cái Bèo: đoạn cua", 410.0, 600.0], ["Phố Cái Bèo: xuống bến", 590.0, 776.0]]:
		var pts := []
		var n := int((float(e[2]) - float(e[1])) / 10.0)
		for i in n + 1:
			pts.append(_at_road(lerpf(e[1], e[2], float(i) / n), 1.2))
		_walk_on(e[0], pts)
	var side := []
	for i in 14:
		side.append(_at_road(520.0 + 11.0 * i, 6.9, 0.16))
	_walk_on("Phố Cái Bèo: vỉa hè phía biển", side)
	_hall_frame()
	_walk_on("Bến Bèo: từ chỗ đỗ xe qua cổng chào ra sân bến", [[1150.0, 540.0], [1160.4, 538.6], [1165.9, 537.2, 2.36], [1172.0, 535.0, 2.36], [1182.0, 531.0, 2.36]])
	_walk_on("Bến Bèo: vào nhà chờ, ra bờ kè", [[1144.0, 529.6], _q(28.9, 20.0, F), _q(28.9, 13.6, F), _q(6.6, 13.6, F), _q(6.6, 26.8, F), _q(6.6, 30.6, 2.5)])
	_walk_on("Bến Bèo: dọc bờ kè phía nam", [[1179.0, 512.0, 2.3], [1173.0, 488.0, 2.3], [1165.4, 463.0, 2.3], [1160.0, 446.0, 2.3], [1148.4, 408.0, 2.3], [1137.0, 367.0, 2.3], [1124.0, 356.6, 2.3], [1114.0, 352.2, 2.3], [1100.0, 348.6, 2.3], [1095.0, 348.0, 2.3], [1078.0, 338.8, 2.3]])
	_walk_on("Bến Bèo: qua cầu dẫn xuống phao", [[1165.4, 471.6, 2.3], [1169.4, 470.7, 2.3], [1178.0, 468.4, 1.6], [1186.6, 466.1, 0.85], [1190.0, 468.0, 0.8], [1187.0, 457.6, 0.8]])
	var a := _g([1187.95, 533.4])
	var d := (_g([1183.9, 519.4]) - _g([1188.9, 536.7])).normalized()
	var n := _dir(0.961, -0.278)
	_walk_on("Bến Bèo: bậc xuống nước", [_v(a - n * 2.0 + d * 0.62, 2.36), _v(a + n * 1.1 + d * 0.62, 2.19), _v(a + n * 1.1 + d * 5.7, 0.15), _v(a + n * 1.1 + d * 7.0, 0.15)])
	_walk_on("Bến Bèo: từ phố xuống sân xe khách", [_at_road(680.0, 2.0), _at_road(680.0, 8.0), [1092.0, 491.0], [1106.0, 482.5], [1118.0, 478.0], [1140.0, 470.0], [1156.0, 466.0]])
	_walk_on("Bến Bèo: qua sân tới ki-ốt phía nam", [[1130.0, 470.0], [1132.0, 440.0], [1121.0, 410.0], [1122.0, 386.0], [1130.6, 386.6], [1142.4, 387.0, 2.3]])
