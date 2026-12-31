class_name CaiVieng
extends Landmarks
## Bến phà Cái Viềng, phía tây bắc đảo Cát Bà: dốc phà, sân xe, nhà chờ mái tôn xanh, bến tàu cao tốc, dãy quán, đường vào bến,
## cổng chào Cát Bà, trụ cáp treo, đầm nước và rừng ngập mặn.
## Vị trí, đường bao: Esri World Imagery z18 (01/2026), OSM, Overture (tools/cai_vieng.py -> data/cai_vieng.json). Hình dáng, màu, chữ: theo khoảng
## 190 ảnh chụp công khai 2024–12/2026 (chỉ để xem). Phà ở scripts/ferry.gd.
## ESTIMATED: mọi cao độ, chiều cao nhà, khung mái, bên trong nhà chờ, bố trí nan cổng chào. TRANG TRÍ: xe, người, hàng quán, biển nhỏ, cờ, phao.

const GREEN_SHEET := Color("1f6b4f")
const STEEL_BLUE := Color("4a5c74")
const CREAM := Color("e8dcb8")
const SHEET_RED := Color("a8483a")
const SHEET_BLUE := Color("2c5fae")
const BANNER := Color("1b57a6")
const KERB := Color("c9c5ba")
const PILE := Color("a8a498")

var site := {}
var _xf := Transform3D.IDENTITY # khung của vật đang dựng (xe, xuồng, phà): các hàm khối nhận tọa độ riêng của vật
var _y := 3.0
var _rng := RandomNumberGenerator.new()


static func load_site() -> Dictionary:
	if not FileAccess.file_exists("res://data/cai_vieng.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/cai_vieng.json"))


# ---------- dựng theo khung riêng ----------

func _tri(mat: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	super(mat, _xf * a, _xf * b, _xf * c, _xf.basis * n, col)


func _solid(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	super(_xf * a, _xf * b, _xf * c, _xf * d)


func _label(text: String, pos: Vector3, out: Vector3, height: float, max_width: float, col: Color, vis: float, bold := 0) -> void:
	super(text, _xf * pos, _xf.basis * out, height, max_width, col, vis, bold)


## Khung vật: gốc tại điểm game, trục x theo hướng d (game).
func _stand(p: Vector2, d: Vector2, y: float) -> Transform3D:
	var x := Vector3(d.x, 0, d.y).normalized()
	return Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(p.x, y, p.y))


static func _g(p: Array) -> Vector2:
	return Vector2(p[0], -float(p[1]))


## Khối kéo dài theo z từ mặt cắt cạnh bên (x, y); `top_in`: phần trên thu vào bao nhiêu mỗi bên (thành xe, mui phà nghiêng).
func _extrude(mat: String, prof: PackedVector2Array, half: float, col: Color, top_in := 0.0, side_mat := "", side_col := Color.TRANSPARENT) -> void:
	var lo := INF
	var hi := -INF
	var mid := Vector2.ZERO
	for p in prof:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		mid += p / prof.size()
	var z := func(p: Vector2) -> float: return half - top_in * smoothstep(0.35, 1.0, (p.y - lo) / maxf(hi - lo, 0.01))
	var n := prof.size()
	for i in n:
		var a := prof[i]
		var b := prof[(i + 1) % n]
		var o := (b - a).orthogonal().normalized()
		if o.dot((a + b) * 0.5 - mid) < 0.0:
			o = -o
		var za: float = z.call(a)
		var zb: float = z.call(b)
		_quad(mat, Vector3(a.x, a.y, -za), Vector3(b.x, b.y, -zb), Vector3(b.x, b.y, zb), Vector3(a.x, a.y, za), Vector3(o.x, o.y, 0), col)
	var idx := Geometry2D.triangulate_polygon(prof)
	for t in range(0, idx.size(), 3):
		for s: float in [-1.0, 1.0]:
			var v: Array[Vector3] = []
			for q in 3:
				var p := prof[idx[t + q]]
				v.append(Vector3(p.x, p.y, s * float(z.call(p))))
			_tri(side_mat if side_mat != "" else mat, v[0], v[1], v[2], Vector3(0, 0.1, s).normalized(), side_col if side_col.a > 0.0 else col)


## Bánh xe: trụ nằm ngang theo z.
func _wheel(c: Vector3, r: float, w: float) -> void:
	const K := 12
	for k in K:
		var a := Vector3(cos(TAU * k / K), sin(TAU * k / K), 0)
		var b := Vector3(cos(TAU * (k + 1) / K), sin(TAU * (k + 1) / K), 0)
		var h := Vector3(0, 0, w * 0.5)
		_quad("trim", c + a * r - h, c + b * r - h, c + b * r + h, c + a * r + h, (a + b).normalized(), Color("1b1b1c"))
		for s: float in [-1.0, 1.0]:
			_tri("trim", c + h * s, c + a * r + h * s, c + b * r + h * s, Vector3(0, 0, s), Color("1f1f20"))
			_tri("trim", c + h * s * 1.06, c + a * r * 0.55 + h * s * 1.06, c + b * r * 0.55 + h * s * 1.06, Vector3(0, 0, s), Color("9a9c9e"))


## Vỏ tàu qua các mặt cắt [x, nửa rộng mặt boong, nửa rộng đáy, cao boong, cao đáy]; `belt`: cao độ đổi màu sơn.
func _hull(st: Array, upper: Color, lower: Color, belt: float, mat := "trim") -> void:
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		for s: float in [-1.0, 1.0]:
			var p := func(q: Array, y: float) -> Vector3:
				var t := clampf((y - float(q[4])) / maxf(float(q[3]) - float(q[4]), 0.01), 0.0, 1.0)
				return Vector3(q[0], y, s * lerpf(q[2], q[1], sqrt(t)))
			for part: Array in [[a[4], minf(maxf(belt, a[4]), a[3]), b[4], minf(maxf(belt, b[4]), b[3]), lower], [minf(maxf(belt, a[4]), a[3]), a[3], minf(maxf(belt, b[4]), b[3]), b[3], upper]]:
				var v0: Vector3 = p.call(a, part[0])
				var v1: Vector3 = p.call(b, part[2])
				var v2: Vector3 = p.call(b, part[3])
				var v3: Vector3 = p.call(a, part[1])
				var n := (v1 - v0).cross(v3 - v0)
				if n.length() < 0.0001:
					n = (v2 - v1).cross(v3 - v1)
				if n.z * s < 0.0:
					n = -n
				_quad(mat, v0, v1, v2, v3, n.normalized(), part[4])
	for e in [0, st.size() - 1]: # hai đầu
		var q: Array = st[e]
		var x := Vector3(-1 if e == 0 else 1, 0, 0)
		_quad(mat, Vector3(q[0], q[4], -q[2]), Vector3(q[0], q[4], q[2]), Vector3(q[0], q[3], q[1]), Vector3(q[0], q[3], -q[1]), x, upper)


# ---------- dựng ----------

func raise_port(leaf_mat: Material, noise: Texture2D, car_mat: Material) -> void:
	site = load_site()
	if site.is_empty():
		return
	_rng.seed = 356
	_y = float(site.pave)
	_mats = materials(noise)
	night_mats = [_mats.bulb]
	_part("Ramp", _ramp, 2600.0)
	_part("Yard", _yard, 2600.0)
	_part("Road", _road, 2200.0)
	_part("Shed", _waiting_hall, 2600.0)
	_part("Station", _station, 2200.0)
	_part("Shops", _shops, 2200.0)
	_part("Pier", _pier, 2200.0)
	_part("Trucks", _trucks, 1500.0)
	_part("Arch", _arch_all, 4000.0)
	_part("Cable", _cable_car, 16000.0)
	_lamps()
	_copies_all(leaf_mat, car_mat)
	_heavies(car_mat)
	_people()
	_walk_list()


static func materials(noise: Texture2D) -> Dictionary:
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/bulb.gdshader")
	var sheet := ShaderMaterial.new()
	sheet.shader = load("res://shaders/sheet_metal.gdshader")
	sheet.set_shader_parameter("noise_tex", noise)
	var old := ShaderMaterial.new()
	old.shader = Pbr.shader("old_concrete")
	old.set_shader_parameter("noise_tex", noise)
	old.set_shader_parameter("grime", 0.45)
	return {
		"asphalt": Pbr.surface(5.0, 4.0, 0.9, 0.92),
		"slab": Pbr.surface(12.0, 3.4, 0.9, 0.88),
		"ramp": old,
		"tile": Pbr.surface(6.0, 1.6, 0.9, 0.85),
		"paint": Pbr.surface(5.0, 2.2, 0.55, 0.8),
		"stonework": Pbr.surface(11.0, 2.3, 1.0, 0.92),
		"wall": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.45, 0.85),
		"plain": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.3, 0.75, true),
		"trim": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.2, 0.5),
		"wood": Pbr.surface(Pbr.L_BARK, 0.9, 0.6, 0.85),
		"steel": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.4, true),
		"glass": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.05, 0.12),
		"bulb": glow,
		"sheet": sheet,
	}


func _part(prefix: String, make: Callable, reach: float) -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	make.call()
	_xf = Transform3D.IDENTITY
	_finish(_mats, prefix, reach, ["asphalt", "slab", "tile", "paint", "bulb", "glass"])
	for c in get_children():
		if c is MeshInstance3D and str(c.name).begins_with(prefix + "_"):
			var k := str(c.name).trim_prefix(prefix + "_")
			if k == "bulb":
				c.visibility_range_end = 700.0
			elif k in ["trim", "steel", "wood"] and reach < 2500.0:
				c.visibility_range_end = 900.0


## Mặt lát theo đa giác game, có mép bên và va chạm.
func _pave(mat: String, rings: Array, y: float, col: Color, skirt := 0.5) -> void:
	for r: Array in rings:
		var ring := PackedVector2Array()
		for p in r:
			ring.append(_g(p))
		if Geometry2D.triangulate_polygon(ring).is_empty():
			push_error("Cái Viềng: mặt lát không chia được tam giác (%d điểm)" % ring.size())
		_flat(mat, ring, y, col)
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			if a.distance_to(b) > 0.05:
				_panel(mat, a, b, y - skirt, y, _outward(ring, a, b), col.darkened(0.15))


## Vạch sơn phẳng, không va chạm. dash > 0: nét đứt [dài, hở].
func _mark(line: PackedVector2Array, w: float, col: Color, dash := Vector2.ZERO, lift := 0.02) -> void:
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var len := a.distance_to(b)
		var d := (b - a) / maxf(len, 0.01)
		var o := d.orthogonal() * w * 0.5
		var t := 0.0
		while t < len:
			var e := minf(len, t + (dash.x if dash.x > 0.0 else 6.0))
			_quad("paint", _v(a + d * t - o, _y + lift), _v(a + d * e - o, _y + lift), _v(a + d * e + o, _y + lift), _v(a + d * t + o, _y + lift), Vector3.UP, col.darkened(_rng.randf() * 0.08))
			t = e + dash.y


# ---------- dốc phà ----------

func _ramp_frame() -> void:
	_o = _g(site.ramp.a)
	_u = Vector2(site.ramp.v[0], -float(site.ramp.v[1]))
	_n = Vector2(site.ramp.w[0], -float(site.ramp.w[1]))


func _ramp_y(t: float) -> float:
	return _y - (_y - float(site.ramp.edge)) / float(site.ramp.len) * t


func _ramp() -> void:
	_ramp_frame()
	var w: float = site.ramp.width
	var far: float = float(site.ramp.len) + float(site.ramp.under)
	var up := (_d3(_n) * (_y - _ramp_y(1.0)) + Vector3.UP).normalized()
	# Tấm bê tông 4 m x 4,4 m, mỗi tấm một sắc; phần sát nước sẫm rêu.
	var cols := 10
	var rows := int(ceil(far / 4.0))
	for i in cols:
		for j in rows:
			var s0 := w * i / cols
			var s1 := w * (i + 1) / cols
			var t0 := far * j / rows
			var t1 := far * (j + 1) / rows
			var c := Color("a39f94").lerp(Color("5d5f50"), smoothstep(16.0, 27.0, t0)).darkened(0.10 * fposmod(i * 0.37 + j * 0.61, 1.0))
			_quad("ramp", _q(s0, t0, _ramp_y(t0)), _q(s1, t0, _ramp_y(t0)), _q(s1, t1, _ramp_y(t1)), _q(s0, t1, _ramp_y(t1)), up, c)
	_solid(_q(0, 0, _y), _q(w, 0, _y), _q(w, far, _ramp_y(far)), _q(0, far, _ramp_y(far)))
	# Gân chống trượt ngang dốc.
	var t := 2.0
	while t < 25.0:
		_quad("paint", _q(0.7, t, _ramp_y(t) + 0.02), _q(w - 0.7, t, _ramp_y(t) + 0.02), _q(w - 0.7, t + 0.10, _ramp_y(t + 0.10) + 0.02), _q(0.7, t + 0.10, _ramp_y(t + 0.10) + 0.02), up, Color("6f6c63"))
		t += 0.62
	# Gờ chắn hai bên, tường hông xuống bùn.
	for side: float in [0.0, w]:
		var s := 0.3 if side == 0.0 else w - 0.3
		var o := -1.0 if side == 0.0 else 1.0
		for j in 9:
			var a := far * j / 9.0
			var b := far * (j + 1) / 9.0
			var col := Color("b9b5a8").darkened(0.3 * float(j) / 9.0)
			_quad("ramp", _q(s - 0.3, a, _ramp_y(a) + 0.35), _q(s + 0.3, a, _ramp_y(a) + 0.35), _q(s + 0.3, b, _ramp_y(b) + 0.35), _q(s - 0.3, b, _ramp_y(b) + 0.35), Vector3.UP, col)
			for e: float in [-0.3, 0.3]:
				_quad("ramp", _q(s + e, a, _ramp_y(a) - (1.6 if e * o > 0.0 else 0.0)), _q(s + e, b, _ramp_y(b) - (1.6 if e * o > 0.0 else 0.0)), _q(s + e, b, _ramp_y(b) + 0.35), _q(s + e, a, _ramp_y(a) + 0.35), _d3(_u) * signf(e), col.darkened(0.1))
		_wall_hit(_q(side, 0, _y - 0.2), _q(side, far, _ramp_y(far) - 0.2), 0.62)
		_quad("ramp", _q(s - 0.3, 0, _y - 0.1), _q(s + 0.3, 0, _y - 0.1), _q(s + 0.3, 0, _y + 0.35), _q(s - 0.3, 0, _y + 0.35), -_d3(_n), Color("b9b5a8"))
	# Cột neo phà.
	for q: Vector2 in [Vector2(1.6, 12), Vector2(1.6, 21), Vector2(w - 1.6, 12), Vector2(w - 1.6, 21)]:
		var c := _p(q.x, q.y)
		var y := _ramp_y(q.y)
		_tube(_v(c, y - 0.2), _v(c, y + 0.55), 0.17, 0.17, Color("3b3d3c"), "trim", 8)
		_tube(_v(c, y + 0.55), _v(c, y + 0.68), 0.27, 0.24, Color("3b3d3c"), "trim", 8)
	# Kè sóng dọc bờ nam: tường lượn, chân đá hộc.
	var edge := PackedVector2Array([Vector2(-14084.5, -9841.6), Vector2(-14060.0, -9830.0), Vector2(-14040.0, -9820.6), Vector2(-14019.5, -9810.8)])
	for q: Array in _walk(edge, 0.9):
		var p: Vector2 = q[0]
		var d: Vector2 = q[1]
		var h := func(m: float) -> float: return 0.55 + 0.42 * absf(sin(m * PI / 5.4))
		var a := _v(p, _y)
		var b := _v(p + d * 0.9, _y)
		var o := _d3(d.orthogonal()) * 0.16
		var ha: float = h.call(q[2])
		var hb: float = h.call(q[2] + 0.9)
		for e: float in [-1.0, 1.0]:
			_quad("ramp", a + o * e - Vector3.UP * 1.0, b + o * e - Vector3.UP * 1.0, b + o * e + Vector3.UP * hb, a + o * e + Vector3.UP * ha, o * e / 0.16, Color("c2beb1"))
		_quad("ramp", a - o + Vector3.UP * ha, a + o + Vector3.UP * ha, b + o + Vector3.UP * hb, b - o + Vector3.UP * hb, Vector3.UP, Color("cfcbbe"))
	for i in edge.size() - 1:
		_wall_hit(_v(edge[i], _y - 0.5), _v(edge[i + 1], _y - 0.5), 1.4)


## Ống tròn từ a tới b.
func _tube(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, mat := "trim", sides := 10, cap := true) -> void:
	var up := (b - a).normalized()
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(up)
	for k in sides:
		var u := x * cos(TAU * k / sides) + z * sin(TAU * k / sides)
		var v := x * cos(TAU * (k + 1) / sides) + z * sin(TAU * (k + 1) / sides)
		_quad(mat, a + u * ra, a + v * ra, b + v * rb, b + u * rb, (u + v).normalized(), col)
		if cap:
			_tri(mat, b, b + u * rb, b + v * rb, up, col)


# ---------- sân xe ----------

const LANE0 := Vector2(-13945.0, -9792.0)
const LANE1 := Vector2(-14070.0, -9862.0)


## Điểm trên sân: d mét dọc hướng ra dốc phà, o mét về phía bắc.
func _lane(d: float, o: float) -> Vector2:
	var a := (LANE1 - LANE0).normalized()
	return LANE0 + a * d + Vector2(-a.y, a.x) * o


func _lane_line(o: float, d0: float, d1: float) -> PackedVector2Array:
	return PackedVector2Array([_lane(d0, o), _lane(d1, o)])


func _yard() -> void:
	_pave("asphalt", site.yard, _y, Color("5b5a56"))
	_pave("tile", site.walks, _y + 0.12, Color("b9b2a2"), 0.6)
	for r: Array in site.walks: # bó vỉa
		for i in r.size():
			var a := _g(r[i])
			var b := _g(r[(i + 1) % r.size()])
			if a.distance_to(b) > 0.3:
				_bar("slab", _v(a, _y - 0.05), _v(b, _y - 0.05), 0.22, 0.19, KERB)
	# Nền đất nện, bê tông quanh nhà.
	_pave("slab", [[[-14064.5, 9882.2], [-14060.0, 9889.6], [-14051.0, 9894.0], [-14034.4, 9882.0], [-14022.0, 9877.2], [-14006.0, 9883.4], [-13998.0, 9885.4], [-13989.6, 9880.6], [-13983.6, 9868.4], [-13974.4, 9850.4], [-13960.0, 9841.0], [-13959.0, 9826.0], [-13976.0, 9829.4], [-13997.4, 9839.6], [-14006.0, 9846.0], [-14016.0, 9860.0], [-14020.0, 9857.5], [-14027.4, 9852.4], [-14060.2, 9877.2]]], _y + 0.03, Color("a7a295"), 0.8)
	_pave("slab", [[[-14007.4, 9810.0], [-13992.0, 9804.0], [-13972.0, 9796.0], [-13953.0, 9792.6], [-13937.0, 9781.8], [-13927.2, 9773.2], [-13935.0, 9764.0], [-13948.0, 9762.0], [-13960.0, 9774.0], [-13970.0, 9788.0], [-13990.0, 9796.0], [-14010.0, 9803.0]]], _y + 0.03, Color("9c978a"), 0.8)
	# Làn chờ (ảnh vệ tinh: các hàng vạch trắng đứt chạy dọc sân).
	var white := Color("d8d6cc")
	for o: float in [1.2, 4.8, 8.4]:
		_mark(_lane_line(o, 26.0, 118.0), 0.15, white, Vector2(1.6, 1.8))
	_mark(_lane_line(-2.6, 20.0, 122.0), 0.18, white)
	_mark(_lane_line(-7.4, 34.0, 122.0), 0.15, white, Vector2(1.6, 1.8))
	for o in [1.2, 4.8, 8.4, 12.0]:
		_mark(PackedVector2Array([_lane(119.5, o - 3.4), _lane(119.5, o - 0.2)]), 0.4, white)
	for k in 3: # mũi tên hướng ra phà
		_arrow(_lane(62.0, [-0.7, 3.0, 6.6][k]), (LANE1 - LANE0).normalized())
		_arrow(_lane(100.0, [-0.7, 3.0, 6.6][k]), (LANE1 - LANE0).normalized())
	for d in [50.0, 92.0]:
		_arrow(_lane(d, -5.0), (LANE0 - LANE1).normalized())
	# Vạch người đi bộ từ vỉa hè nam sang nhà chờ.
	for k in 12:
		var c := _lane(82.0, -9.0 + k * 1.5)
		var a := (LANE1 - LANE0).normalized()
		_mark(PackedVector2Array([c - a * 1.5, c + a * 1.5]), 0.5, white, Vector2.ZERO, 0.025)
	# Dải phân cách nhựa xanh trắng, khối bê tông sọc đỏ trắng.
	for k in 20:
		_plastic_barrier(_lane(30.0 + 1.75 * k, 1.2), (LANE1 - LANE0).normalized(), k)
	for k in 12:
		_stripe_block(_lane(98.0 + 1.55 * k, -2.6), (LANE1 - LANE0).normalized(), k)
	for k in 9:
		_cone(_lane(24.0 + 3.0 * k, -7.4))
	for k in 5:
		_cone(_lane(120.5, -7.0 + 1.6 * k))
	_gates()
	_ticket()
	_billboard()
	_station_sign()
	for q: Array in [[-13990.5, 9836.4], [-13972.0, 9825.6], [-13940.0, 9806.6], [-13968.0, 9797.8]]:
		_bin(_g(q))


func _arrow(c: Vector2, d: Vector2) -> void:
	var o := d.orthogonal()
	var y := _y + 0.022
	_quad("paint", _v(c - d * 1.8 - o * 0.09, y), _v(c - d * 1.8 + o * 0.09, y), _v(c + d * 0.5 + o * 0.09, y), _v(c + d * 0.5 - o * 0.09, y), Vector3.UP, Color("d8d6cc"))
	_tri("paint", _v(c + d * 0.5 - o * 0.42, y), _v(c + d * 0.5 + o * 0.42, y), _v(c + d * 1.9, y), Vector3.UP, Color("d8d6cc"))


func _plastic_barrier(c: Vector2, d: Vector2, k: int) -> void:
	_xf = _stand(c, d, _y)
	var col := Color("2d6fc0") if k % 2 else Color("ecebe6")
	_extrude("trim", PackedVector2Array([Vector2(-0.82, 0), Vector2(0.82, 0), Vector2(0.80, 0.30), Vector2(0.74, 0.95), Vector2(-0.74, 0.95), Vector2(-0.80, 0.30)]), 0.24, col, 0.13)
	_xf = Transform3D.IDENTITY
	_block("trim", c, d, 1.0, 0.30, _y + 0.52, _y + 0.62, Color("ecebe6") if k % 2 else Color("2d6fc0"))
	_block("plain", c, d, 0.01, 0.01, _y, _y + 0.01, col, false)
	_wall_hit(_v(c - d * 0.85, _y), _v(c + d * 0.85, _y), 1.0)


func _stripe_block(c: Vector2, d: Vector2, k: int) -> void:
	for i in 5:
		_xf = _stand(c + d * (-0.6 + 0.3 * i), d, _y)
		_extrude("wall", PackedVector2Array([Vector2(-0.15, 0), Vector2(0.15, 0), Vector2(0.15, 0.22), Vector2(0.15, 0.80), Vector2(-0.15, 0.80), Vector2(-0.15, 0.22)]), 0.27, Color("c23a30") if (i + k) % 2 else Color("e7e4da"), 0.16)
	_xf = Transform3D.IDENTITY
	_wall_hit(_v(c - d * 0.75, _y), _v(c + d * 0.75, _y), 0.9)


## Tấm rào sắt di động đỏ trắng dài 2 m, đặt trong khung _xf, dọc trục x.
func _fence_local(k: int) -> void:
	var red := Color("bf2f28")
	var off := Color("ecebe4")
	for q in 4: # thanh ngang chia khúc đỏ trắng
		for h: float in [0.18, 1.08]:
			_tube(Vector3(-0.98 + 0.49 * q, h, 0), Vector3(-0.49 + 0.49 * q, h, 0), 0.026, 0.026, red if (q + k) % 2 else off, "trim", 6, false)
	for q in 9:
		var x := -0.98 + 0.245 * q
		var leg := q == 0 or q == 8
		_tube(Vector3(x, 0.02 if leg else 0.18, 0), Vector3(x, 1.08, 0), 0.026 if leg else 0.014, 0.026 if leg else 0.014, red if q % 2 else off, "trim", 5, false)
	for x: float in [-0.8, 0.8]:
		_strut(Vector3(x, 0.03, -0.3), Vector3(x, 0.03, 0.3), 0.05, red)
	_wall_hit(Vector3(-1, 0, 0), Vector3(1, 0, 0), 1.1)


func _cone(c: Vector2) -> void:
	_block("trim", c, Vector2.RIGHT, 0.36, 0.36, _y + 0.01, _y + 0.05, Color("2a2a2a"))
	for q: Array in [[0.05, 0.30, 0.15, 0.105, "e2602a"], [0.30, 0.45, 0.105, 0.075, "eeece4"], [0.45, 0.70, 0.075, 0.025, "e2602a"]]:
		_tube(_v(c, _y + q[0]), _v(c, _y + q[1]), q[2], q[3], Color(q[4]), "trim", 9)


func _bin(c: Vector2) -> void:
	var y := _y + 0.12
	_xf = _stand(c, Vector2(1, 0.4), y)
	_extrude("trim", PackedVector2Array([Vector2(-0.28, 0.12), Vector2(0.26, 0.12), Vector2(0.34, 1.0), Vector2(-0.34, 1.0)]), 0.3, Color("2f7d4a"))
	_extrude("trim", PackedVector2Array([Vector2(-0.38, 1.0), Vector2(0.37, 1.0), Vector2(0.30, 1.10), Vector2(-0.36, 1.13)]), 0.34, Color("276a3e"))
	_wheel(Vector3(-0.3, 0.12, 0.25), 0.12, 0.06)
	_wheel(Vector3(-0.3, 0.12, -0.25), 0.12, 0.06)
	_xf = Transform3D.IDENTITY


## Ba cần chắn đỏ trắng ở đầu sân, chòi soát vé.
func _gates() -> void:
	var a := (LANE1 - LANE0).normalized()
	var n := Vector2(-a.y, a.x)
	for k in 3:
		var o: float = [-0.6, 3.2, -6.6][k]
		var base := _lane(22.0, o)
		_block("trim", base, a, 0.36, 0.3, _y, _y + 1.05, Color("d9a92f"))
		_block("trim", base, a, 0.40, 0.34, _y + 1.05, _y + 1.10, Color("3a3a3a"))
		_wall_hit(_v(base - a * 0.2, _y), _v(base + a * 0.2, _y), 1.2)
		var open := k != 0 # làn giữa và làn ra đang mở
		var dir := (Vector3.UP * 0.97 + _d3(n) * 0.24) if open else _d3(n)
		for i in 6:
			var p := _v(base, _y + 0.95) + dir * (0.1 + 0.52 * i)
			_tube(p, p + dir * 0.52, 0.045, 0.045, Color("cf3a2e") if i % 2 == 0 else Color("f0eee8"), "trim", 6)
	# Chòi soát vé kính.
	var c := _lane(20.5, 1.4)
	_xf = _stand(c, a, _y)
	_box3("wall", Vector3(-1.1, 0, -0.75), Vector3(1.1, 0.16, 0.75), Color("bdb9ad"))
	_box3("trim", Vector3(-0.95, 0.16, -0.62), Vector3(0.95, 1.05, 0.62), Color("2a5f9e"), true)
	_box3("glass", Vector3(-0.92, 1.05, -0.59), Vector3(0.92, 2.15, 0.59), Color("33434a"), true)
	for q: Vector2 in [Vector2(-0.93, -0.6), Vector2(0.93, -0.6), Vector2(-0.93, 0.6), Vector2(0.93, 0.6), Vector2(0, -0.6), Vector2(0, 0.6)]:
		_box3("trim", Vector3(q.x - 0.04, 1.05, q.y - 0.04), Vector3(q.x + 0.04, 2.15, q.y + 0.04), Color("e9e8e3"))
	_box3("trim", Vector3(-1.25, 2.15, -0.92), Vector3(1.25, 2.38, 0.92), Color("e9e8e3"))
	_label("SOÁT VÉ", Vector3(-1.27, 2.27, 0), Vector3.LEFT, 0.17, 1.5, Color("1b57a6"), 120.0, 4)
	_label("SOÁT VÉ", Vector3(1.27, 2.27, 0), Vector3.RIGHT, 0.17, 1.5, Color("1b57a6"), 120.0, 4)
	_xf = Transform3D.IDENTITY


## Hộp trục thẳng trong khung vật.
func _box3(mat: String, lo: Vector3, hi: Vector3, col: Color, solid := false) -> void:
	_quad(mat, Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3.UP, col)
	_quad(mat, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3.DOWN, col.darkened(0.1))
	for s in 2:
		var x := hi.x if s else lo.x
		var z := hi.z if s else lo.z
		var g := 1.0 if s else -1.0
		_quad(mat, Vector3(x, lo.y, lo.z), Vector3(x, lo.y, hi.z), Vector3(x, hi.y, hi.z), Vector3(x, hi.y, lo.z), Vector3(g, 0, 0), col)
		_quad(mat, Vector3(lo.x, lo.y, z), Vector3(hi.x, lo.y, z), Vector3(hi.x, hi.y, z), Vector3(lo.x, hi.y, z), Vector3(0, 0, g), col)
		if solid:
			_solid(Vector3(x, lo.y, lo.z), Vector3(x, lo.y, hi.z), Vector3(x, hi.y, hi.z), Vector3(x, hi.y, lo.z))
			_solid(Vector3(lo.x, lo.y, z), Vector3(hi.x, lo.y, z), Vector3(hi.x, hi.y, z), Vector3(lo.x, hi.y, z))
	if solid:
		_solid(Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z))


## Quầy vé (OSM node, ảnh 10/2024): hộp xám đậm, mái bốn dốc xanh, biển song ngữ.
func _ticket() -> void:
	var c := Vector2(-13958.2, -9816.4)
	var d := Vector2(0.862, 0.506)
	_xf = _stand(c, d, _y + 0.12)
	var f := -1.35 # mặt quay ra sân: -z hay +z tùy hướng khung
	if (_xf.basis * Vector3(0, 0, 1)).dot(_v(_lane(20.0, 0.0), 0) - _v(c, 0)) > 0.0:
		f = 1.35
	var g := signf(f)
	_box3("wall", Vector3(-1.9, 0, -1.35), Vector3(1.9, 2.6, 1.35), Color("4a4d52"), true)
	_box3("wall", Vector3(-2.0, 0, -1.45), Vector3(2.0, 0.18, 1.45), Color("8d8a80"))
	for x: float in [-0.95, 0.95]:
		_box3("glass", Vector3(x - 0.72, 1.0, f - 0.03), Vector3(x + 0.72, 1.95, f + 0.03), Color("2b3a40"))
		_box3("trim", Vector3(x - 0.80, 0.92, f - 0.14), Vector3(x + 0.80, 1.0, f + 0.14), Color("d9d6cc"))
		_box3("trim", Vector3(x - 0.26, 1.0, f - 0.04), Vector3(x + 0.26, 1.24, f + 0.04), Color("e9e7de"))
	_box3("trim", Vector3(-1.85, 2.02, f - 0.06), Vector3(1.85, 2.56, f + 0.06), Color("1b57a6"))
	_label("ĐIỂM BÁN VÉ QUA PHÀ", Vector3(0, 2.38, f + 0.08 * g), Vector3(0, 0, g), 0.21, 3.4, Color("f4f2ea"), 160.0, 5)
	_label("FERRY TICKETING POINT", Vector3(0, 2.14, f + 0.08 * g), Vector3(0, 0, g), 0.14, 3.2, Color("f3d34a"), 110.0, 3)
	_hip("sheet", Vector2.ZERO, Vector2.RIGHT, 4.7, 3.6, 2.62, 1.0, SHEET_BLUE)
	_xf = Transform3D.IDENTITY


## Biển lớn "Di sản thiên nhiên thế giới" trên dãy quán (ảnh 12/2026): tranh vịnh vẽ bằng mảng màu, không dùng ảnh chụp.
func _billboard() -> void:
	var c := Vector2(-13985.0, -9799.0)
	var d := Vector2(0.951, 0.309)
	_xf = _stand(c, d, _y)
	var g := 1.0 if (_xf.basis * Vector3(0, 0, 1)).dot(_v(_lane(50.0, 5.0), 0) - _v(c, 0)) > 0.0 else -1.0
	for x: float in [-6.0, -2.0, 2.0, 6.0]:
		_tube(Vector3(x, 0, -0.5 * g), Vector3(x, 10.2, -0.5 * g), 0.13, 0.13, Color("7d8286"), "trim", 8)
		_strut(Vector3(x, 4.8, -0.5 * g), Vector3(x, 9.8, -1.6 * g), 0.09, Color("7d8286"))
	var z := 0.0
	var at := func(x: float, y: float, k: int) -> Vector3: return Vector3(x, y, (z + 0.012 * k) * g)
	var N3 := Vector3(0, 0, g)
	_box3("trim", Vector3(-7.75, 5.25, minf(-0.35 * g, -0.02 * g)), Vector3(7.75, 10.45, maxf(-0.35 * g, -0.02 * g)), Color("e6e6e2"))
	var sky := [Color("d9eef2"), Color("9fdbe4"), Color("58bccb")]
	for k in 2:
		_quad("trim", at.call(-7.6, 8.0 + 1.15 * k, 0), at.call(7.6, 8.0 + 1.15 * k, 0), at.call(7.6, 9.15 + 1.15 * k, 0), at.call(-7.6, 9.15 + 1.15 * k, 0), N3, sky[k])
	_quad("trim", at.call(-7.6, 5.4, 0), at.call(7.6, 5.4, 0), at.call(7.6, 8.0, 0), at.call(-7.6, 8.0, 0), N3, Color("23a3ae"))
	_quad("trim", at.call(-7.6, 5.4, 1), at.call(7.6, 5.4, 1), at.call(7.6, 6.2, 1), at.call(-7.6, 6.2, 1), N3, Color("178793"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1994
	for layer in 3: # các hòn núi đá xa dần
		var x := -7.4
		while x < 6.8:
			var w := rng.randf_range(0.9, 1.9)
			var h: float = rng.randf_range(0.5, 1.1) * [1.0, 0.85, 0.7][layer]
			var base: float = [8.0, 7.65, 7.2][layer]
			var col: Color = [Color("7fb6bf"), Color("4c8f86"), Color("2f6d57")][layer]
			var prev := Vector2(x, base)
			for q: Vector2 in [Vector2(0.10, 0.55), Vector2(0.30, 0.95), Vector2(0.52, 1.0), Vector2(0.74, 0.82), Vector2(0.92, 0.40), Vector2(1.0, 0.0)]:
				var nx := Vector2(minf(x + w * q.x, 7.6), base + h * q.y)
				_quad("trim", at.call(prev.x, base, layer + 2), at.call(nx.x, base, layer + 2), at.call(nx.x, nx.y, layer + 2), at.call(prev.x, prev.y, layer + 2), N3, col.darkened(rng.randf() * 0.08))
				prev = nx
			x += w * rng.randf_range(0.9, 2.2)
	_label("DI SẢN THIÊN NHIÊN THẾ GIỚI", Vector3(0, 10.02, 0.09 * g), N3, 0.40, 13.0, Color("c4291f"), 420.0, 10)
	_label("VỊNH HẠ LONG - QUẦN ĐẢO CÁT BÀ", Vector3(0, 9.42, 0.09 * g), N3, 0.44, 13.6, Color("1d4f9c"), 420.0, 10)
	_label("THE WORLD NATURAL HERITAGE OF HA LONG BAY - CAT BA ARCHIPELAGO", Vector3(0, 5.8, 0.09 * g), N3, 0.27, 14.2, Color("f6f4ea"), 260.0, 5)
	_xf = Transform3D.IDENTITY


# ---------- nhà chờ ----------

func _waiting_hall() -> void:
	var L := _frame_line([-14060.3, 9877.1], [-14027.3, 9852.2], [0.6023, 0.7983])
	var W := 11.0
	var f := _y + 0.15
	var N3 := -_face() # phía sân xe (t < 0)
	_box("tile", -0.7, L + 0.7, -0.45, W + 0.5, _y - 0.4, f, Color("b8afa0"), true)
	var bays := 7
	var bw := L / bays
	for i in bays + 1:
		var s := clampf(bw * i, 0.15, L - 0.15)
		for t: float in [0.0, W]:
			_box("trim", s - 0.13, s + 0.13, t - 0.13, t + 0.13, f, f + 4.1, STEEL_BLUE)
			_box("wall", s - 0.24, s + 0.24, t - 0.24, t + 0.24, f, f + 0.35, Color("a9a598"))
		_hit_box(s - 0.2, s + 0.2, -0.2, 0.2, f, f + 3.0)
		# vì kèo thép
		var top := 5.75
		for e: Array in [[-1.7, 3.72, W * 0.5, top], [W + 1.4, 3.72, W * 0.5, top], [-0.1, 4.05, W + 0.1, 4.05]]:
			_strut(_q(s, e[0], f + e[1]), _q(s, e[2], f + e[3] - 0.12), 0.12, STEEL_BLUE)
		for k in range(1, 6):
			var t := W * k / 6.0
			var yt := 4.05 + (1.0 - absf(t / W * 2.0 - 1.0)) * 1.45
			_strut(_q(s, t, f + 4.05), _q(s, t, f + yt), 0.06, STEEL_BLUE)
			_strut(_q(s, t, f + 4.05), _q(s, t + W / 6.0 * (1.0 if k < 3 else -1.0), f + 4.05 + (1.0 - absf((t + W / 6.0 * (1.0 if k < 3 else -1.0)) / W * 2.0 - 1.0)) * 1.45), 0.05, STEEL_BLUE)
	for t: float in [1.4, 3.6, 7.4, 9.6]: # xà gồ
		var yt := 3.95 + (1.0 - absf(t / W * 2.0 - 1.0)) * 1.8
		_strut(_q(-1.0, t, f + yt - 0.1), _q(L + 1.0, t, f + yt - 0.1), 0.07, Color("66788f"))
	# mái tôn xanh lá đậm, diềm tôn cao trước mặt
	_ridge_roof("sheet", -1.3, L + 1.3, -1.9, W + 1.5, f + 3.75, 2.05, GREEN_SHEET, false, false, CREAM)
	_box("sheet", -1.3, L + 1.3, -2.02, -1.92, f + 3.05, f + 3.85, GREEN_SHEET.darkened(0.08), false, true)
	for e: float in [-1.36, L + 1.30]:
		_box("sheet", e, e + 0.06, -2.0, W + 1.5, f + 3.35, f + 3.85, GREEN_SHEET.darkened(0.08))
	# dãy bảng xanh chữ trắng dưới diềm (ảnh 05/2026)
	var words := ["KÍNH CHÀO QUÝ KHÁCH", "MUA VÉ TRƯỚC KHI LÊN PHÀ", "BẾN PHÀ CÁI VIỀNG", "KHÁCH ĐI BỘ LÊN PHÀ TRƯỚC", "MẶC ÁO PHAO KHI ĐI TÀU", "GIỮ GÌN BIỂN ĐẢO XANH", "WELCOME TO CAT BA"]
	for i in bays:
		var big := i == 2
		var c := bw * (i + 0.5)
		_box("trim", c - bw * 0.46, c + bw * 0.46, -2.12, -2.03, f + 3.10, f + 3.80, Color("b5271f") if big else BANNER)
		_label(words[i], _q(c, -2.15, f + 3.45), N3, 0.40 if big else 0.27, bw * 0.84, Color("ffe9a0") if big else Color("f6f5ef"), 420.0 if big else 200.0, 7 if big else 5)
	# tường lửng phía sân, chừa hai lối vào
	for i in bays:
		if i in [1, 5]:
			continue
		_box("wall", bw * i + 0.1, bw * (i + 1) - 0.1, -0.09, 0.09, f, f + 1.05, CREAM, true)
		_box("trim", bw * i + 0.1, bw * (i + 1) - 0.1, -0.15, 0.15, f + 1.05, f + 1.13, Color("b8b2a0"))
		_box("trim", bw * i + 0.1, bw * (i + 1) - 0.1, -0.10, -0.095, f, f + 0.22, Color("7d6a50"))
	# tường sau và hai đầu hồi
	_box("wall", 0, L, W - 0.1, W + 0.1, f - 0.3, f + 3.9, CREAM, true)
	for e: float in [0.0, L]:
		_box("wall", e - 0.09, e + 0.09, 0.1, W, f - 0.3, f + 3.95, CREAM, true)
	for i in bays:
		_window(_p(bw * (i + 0.5), W - 0.1), _u, -_n, f + 1.2, 2.2, 1.35, 4, Color("5a6a78"))
		_window(_p(bw * (i + 0.5), W + 0.1), _u, _n, f + 1.2, 2.2, 1.35, 4, Color("5a6a78"))
	for e: Array in [[0.0, -1.0], [L, 1.0]]:
		for t: float in [3.0, 8.0]:
			_window(_p(float(e[0]) + 0.09 * float(e[1]), t), _n, _u * float(e[1]), f + 1.2, 2.0, 1.35, 4, Color("5a6a78"))
	_label("BẾN PHÀ CÁI VIỀNG", _q(-0.12, W * 0.5, f + 3.15), -_d3(_u), 0.62, W * 0.8, Color("1b57a6"), 420.0, 10)
	# bên trong: phòng vé, vách ngăn, ghế chờ, quạt, đèn, bảng giờ
	_box("wall", L - 6.4, L - 6.25, 4.2, W, f, f + 2.9, Color("d9e2e6"), true)
	_box("wall", L - 6.4, L, 4.2, 4.35, f, f + 1.05, Color("d9e2e6"), true)
	_box("glass", L - 6.2, L - 0.2, 4.24, 4.31, f + 1.05, f + 2.35, Color("3a4c53"))
	_box("trim", L - 6.4, L, 4.1, 4.45, f + 2.35, f + 2.9, BANNER)
	_label("PHÒNG VÉ", _q(L - 3.2, 4.06, f + 2.62), N3, 0.32, 4.0, Color("f6f5ef"), 120.0, 6)
	_box("wood", L - 6.3, L - 0.2, 3.85, 4.25, f + 1.0, f + 1.06, Color("9a6b45"))
	for row in 4:
		var t := 3.2 + 1.9 * row
		for k in 4:
			_bench_steel(_p(3.4 + 7.4 * k, t))
	for i in bays:
		var c := bw * (i + 0.5)
		_box("bulb", c - 0.65, c + 0.65, 3.6, 3.75, f + 3.85, f + 3.92, Color("fff2d2"), false, true)
		_box("bulb", c - 0.65, c + 0.65, 7.6, 7.75, f + 3.85, f + 3.92, Color("fff2d2"), false, true)
		_strut(_q(c, 5.5, f + 5.4), _q(c, 5.5, f + 3.5), 0.05, Color("dcdcd8"))
		for q in 3:
			var d := Vector2.from_angle(TAU * q / 3.0 + i)
			_block("steel", _p(c, 5.5) + d * 0.42, d, 0.78, 0.13, f + 3.44, f + 3.47, Color("e6e6e2"))
	_box("trim", 0.10, 0.16, 4.0, 7.4, f + 1.5, f + 3.1, Color("f1efe7"))
	_label("GIỜ PHÀ CHẠY", _q(0.2, 5.7, f + 2.85), _d3(_u), 0.24, 3.0, Color("b5271f"), 60.0, 5)
	for k in 4:
		_box("trim", 0.16, 0.17, 4.3, 7.1, f + 1.68 + 0.26 * k, f + 1.71 + 0.26 * k, Color("8fa2b5"))
	for k in 3: # đèn chiếu dưới mép mái
		var l := OmniLight3D.new()
		l.position = _q(L * (k + 0.5) / 3.0, 2.0, f + 3.3)
		l.light_color = Color("ffe2b0")
		l.omni_range = 13.0
		_register(l)
	# khối nhà mái bằng trắng phía sau (vệ sinh, kho; ảnh vệ tinh)
	_box("wall", 0.8, 17.6, W + 0.9, W + 6.4, _y - 1.4, _y + 3.3, Color("eceae2"), true)
	_box("wall", 0.6, 17.8, W + 0.7, W + 6.6, _y + 3.3, _y + 3.42, Color("dedbd0"), false, true)
	for k in 6:
		_window(_p(2.4 + 2.75 * k, W + 6.4), _u, _n, _y + 1.6, 1.2, 0.8, 2, Color("8a949c"))
	_door(_p(17.6, W + 2.4), _n, _u, _y + 0.03, 0.95, 2.1, Color("54708a"))
	_door(_p(17.6, W + 4.6), _n, _u, _y + 0.03, 0.95, 2.1, Color("54708a"))
	_tank(_p(4.0, W + 3.6), _y + 3.4, 0.62, 1.4)


func _register(l: OmniLight3D) -> void:
	l.light_energy = 0.0
	l.visible = false
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 85.0
	l.distance_fade_length = 25.0
	add_child(l)
	lamps.append(l)


## Băng ghế thép bốn chỗ, đặt dọc trục u, quay ra sân.
func _bench_steel(c: Vector2) -> void:
	var y := _y + 0.15
	_block("steel", c, _u, 2.3, 0.06, y + 0.36, y + 0.42, Color("6c7074"))
	for k in 4:
		var p := c + _u * (-0.84 + 0.56 * k)
		_block("steel", p - _n * 0.05, _u, 0.5, 0.44, y + 0.42, y + 0.45, Color("aeb4b8"))
		_quad("steel", _v(p + _n * 0.17 - _u * 0.25, y + 0.45), _v(p + _n * 0.17 + _u * 0.25, y + 0.45), _v(p + _n * 0.27 + _u * 0.25, y + 0.88), _v(p + _n * 0.27 - _u * 0.25, y + 0.88), -_d3(_n), Color("b8bec2"))
	for s: float in [-0.8, 0.8]:
		_block("steel", c + _u * s, _n, 0.5, 0.05, y, y + 0.36, Color("6c7074"))
	_wall_hit(_v(c - _u * 1.15, y), _v(c + _u * 1.15, y), 0.8)


# ---------- bến tàu cao tốc, nhà hàng, chòi ----------

## Biển trên lối ra cầu tàu, cạnh nhà chờ.
func _station_sign() -> void:
	var a := Vector2(-14024.6, -9850.4)
	var b := Vector2(-14019.6, -9847.0)
	for p in [a, b]:
		_tube(_v(p, _y), _v(p, _y + 4.3), 0.08, 0.08, Color("dfe2e4"), "trim", 8)
	var d := (b - a).normalized()
	var o := Vector2(-d.y, d.x)
	if o.dot(_lane(60, 0) - a) < 0.0:
		o = -o
	_block("trim", (a + b) * 0.5, d, 6.9, 0.14, _y + 3.0, _y + 4.35, Color("f2f3f1"))
	_block("trim", (a + b) * 0.5, d, 6.95, 0.15, _y + 3.0, _y + 3.16, BANNER)
	for s: float in [-1.0, 1.0]:
		var at := _v((a + b) * 0.5 + o * 0.09 * s, 0)
		_label("BẾN TÀU CAO TỐC", at + Vector3.UP * (_y + 4.05), _d3(o * s), 0.40, 6.2, BANNER, 260.0, 8)
		_label("CÁI VIỀNG", at + Vector3.UP * (_y + 3.5), _d3(o * s), 0.50, 6.2, Color("c4291f"), 260.0, 9)


func _house(s0: float, s1: float, t0: float, t1: float, y: float, h: float, wall: Color) -> void:
	_box("wall", s0, s1, t0, t1, y - 1.2, y + h, wall, true)
	_box("trim", s0 - 0.03, s1 + 0.03, t0 - 0.03, t1 + 0.03, y - 1.2, y + 0.4, wall.darkened(0.45))


func _station() -> void:
	_frame_line([-14060.3, 9877.1], [-14027.3, 9852.2], [0.6023, 0.7983])
	var y := _y + 0.05
	# nhà ga tàu cao tốc: tường vàng, mái đỏ bốn dốc (ảnh vệ tinh, ảnh 2024–2026)
	var wall := Color("e3c062")
	_house(28.6, 42.4, 13.2, 21.0, y, 3.5, wall)
	_hip("sheet", _p(35.5, 17.1), _u, 15.6, 9.6, y + 3.55, 2.1, SHEET_RED)
	for k in 4:
		_window(_p(30.6 + 2.9 * k, 21.0), _u, _n, y + 1.0, 1.5, 1.5, 2, Color("f2efe6"))
	_door(_p(42.4, 15.6), _n, _u, y, 1.8, 2.5, Color("f2efe6"))
	_window(_p(42.4, 18.8), _n, _u, y + 1.0, 1.5, 1.4, 2, Color("f2efe6"))
	_window(_p(28.6, 17.1), _n, -_u, y + 1.0, 1.8, 1.4, 3, Color("f2efe6"))
	_label("PHÒNG CHỜ TÀU CAO TỐC", _q(42.47, 16.8, y + 3.05), _d3(_u), 0.30, 6.0, Color("b5271f"), 140.0, 6)
	# mái che lam trên lối đi
	_quad("sheet", _q(43.2, 8.0, y + 3.1), _q(47.2, 8.0, y + 2.8), _q(47.2, 21.0, y + 2.8), _q(43.2, 21.0, y + 3.1), Vector3(0.05, 1, 0.05).normalized(), Color("3a62b8"))
	for t: float in [8.2, 14.4, 20.8]:
		for s: float in [43.3, 47.1]:
			_tube(_q(s, t, y), _q(s, t, y + 2.95), 0.05, 0.05, Color("d5d8da"), "trim", 6)
	# kiosk vàng nhỏ mái đỏ sát sân
	_house(48.6, 52.4, 3.8, 7.0, y, 2.6, Color("e8c869"))
	_hip("sheet", _p(50.5, 5.4), _u, 5.0, 4.4, y + 2.6, 1.3, Color("b54b38"))
	_box("glass", 49.0, 52.0, 3.72, 3.79, y + 1.05, y + 2.05, Color("33434a"))
	_box("trim", 48.8, 52.2, 3.35, 3.8, y + 0.96, y + 1.05, Color("dcd8cc"))
	_label("VÉ TÀU CAO TỐC", _q(50.5, 3.72, y + 2.32), -_face(), 0.22, 3.4, Color("b5271f"), 120.0, 5)
	# nhà hàng mái nâu đỏ (OSM way 1274544303, 24 x 13 m): mặt trước để thoáng, bàn ghế
	var L := _frame_line([-14003.6, 9851.6], [-13984.0, 9838.2], [0.565, 0.825])
	var hall := Color("d8b67a")
	_box("tile", 0.0, L, 0.6, 13.0, _y - 0.6, _y + 0.12, Color("a8775e"), true)
	_box("wall", 0.2, L - 0.2, 12.6, 12.8, _y, _y + 3.4, hall, true)
	for e: float in [0.2, L - 0.4]:
		_box("wall", e, e + 0.2, 5.0, 12.8, _y, _y + 3.4, hall, true)
	_box("wall", 0.4, L - 0.4, 8.2, 8.35, _y, _y + 3.3, hall.lightened(0.15), true)
	_door(_p(L * 0.5, 8.2), _u, -_n, _y + 0.12, 1.6, 2.3)
	for k in 6:
		var s := 0.4 + (L - 0.8) * k / 5.0
		_box("trim", s - 0.14, s + 0.14, 0.9, 1.18, _y, _y + 3.4, Color("8a4a38"))
		_hit_box(s - 0.14, s + 0.14, 0.9, 1.18, _y, _y + 2.4)
	_hip("sheet", _p(L * 0.5, 6.7), _u, L + 1.6, 14.0, _y + 3.4, 2.5, Color("7b4034"))
	_box("trim", 3.0, L - 3.0, -0.10, 0.02, _y + 2.75, _y + 3.35, Color("7a1f1a"))
	_label("NHÀ HÀNG HẢI SẢN", _q(L * 0.5, -0.12, _y + 3.05), -_face(), 0.42, L * 0.7, Color("ffe08a"), 220.0, 8)
	for k in 4:
		for r in 2:
			_table(_p(3.4 + (L - 6.8) * k / 3.0, 3.0 + 2.9 * r), _y + 0.12)
	# nhà nhỏ mái đỏ sau nhà hàng
	_frame_line([-13999.4, 9877.6], [-13991.6, 9870.0], [0.70, 0.71])
	_house(0, 10.4, -1.6, 2.2, _y, 2.8, Color("dfd3b4"))
	_ridge_roof("sheet", -0.5, 10.9, -2.3, 2.9, _y + 2.8, 1.0, Color("b8382c"), false, false, Color("dfd3b4"))
	_door(_p(3.0, -1.6), _u, -_n, _y + 0.03, 1.0, 2.1)
	_window(_p(7.0, -1.6), _u, -_n, _y + 1.0, 1.4, 1.1, 2)
	# chòi tròn mái ngói đỏ
	var c := Vector2(-13969.0, -9833.4)
	for k in 8:
		var a := Vector2.from_angle(TAU * k / 8.0 + 0.39)
		var b := Vector2.from_angle(TAU * (k + 1) / 8.0 + 0.39)
		_tri("tile", _v(c, _y + 0.2), _v(c + a * 4.3, _y + 0.2), _v(c + b * 4.3, _y + 0.2), Vector3.UP, Color("b08a70"))
		_panel("wall", c + a * 4.3, c + b * 4.3, _y - 0.3, _y + 0.2, (a + b).normalized(), Color("c8c2b2"))
		_solid(_v(c, _y + 0.2), _v(c + a * 4.3, _y + 0.2), _v(c + b * 4.3, _y + 0.2), _v(c, _y + 0.2))
		_tube(_v(c + a * 3.7, _y + 0.2), _v(c + a * 3.7, _y + 3.0), 0.12, 0.10, Color("8a4a38"), "trim", 8)
		var up := (_d3(a + b).normalized() * 0.55 + Vector3.UP).normalized()
		_tri("sheet", _v(c + a * 5.0, _y + 2.75), _v(c + b * 5.0, _y + 2.75), _v(c, _y + 5.4), up, Color("9c4a3c"))
		_panel("trim", c + a * 5.0, c + b * 5.0, _y + 2.6, _y + 2.77, (a + b).normalized(), Color("6d3328"))
	_table(c, _y + 0.2)
	_tube(_v(c, _y + 5.3), _v(c, _y + 5.9), 0.16, 0.03, Color("c9a14a"), "trim", 8)


# ---------- dãy quán phía nam ----------

## Mỗi hàng: đầu, cuối, các quán [từ m, tới m, màu mái, sâu, tên].
const SHOP_ROWS := [
	[[-14005.6, 9808.8], [-13952.6, 9791.6], [[0.4, 9.0, SHEET_RED, 8.0, "NƯỚC MÍA - TRÀ ĐÁ"], [9.6, 18.0, SHEET_RED, 8.0, "BÚN HẢI SẢN"], [18.6, 24.4, Color("7ea6b8"), 9.0, "TẠP HÓA"], [25.0, 33.0, SHEET_BLUE, 8.6, "CƠM - PHỞ"], [33.6, 41.6, SHEET_BLUE, 8.6, "HẢI SẢN CÁT BÀ"], [42.2, 47.4, SHEET_BLUE, 8.6, "CÀ PHÊ"]]],
	[[-13950.2, 9790.6], [-13926.6, 9773.0], [[0.6, 14.0, Color("b34a36"), 10.0, "NHÀ HÀNG BIỂN XANH"], [14.8, 28.6, SHEET_BLUE, 11.0, "ĐẶC SẢN - QUÀ CÁT BÀ"]]],
]


func _shops() -> void:
	var walls := [Color("e9ddc0"), Color("d7e3df"), Color("ead2a6"), Color("dfe3e8"), Color("efe7d4")]
	var i := 0
	for r: Array in SHOP_ROWS:
		var d := (Vector2(r[1][0], r[1][1]) - Vector2(r[0][0], r[0][1])).normalized()
		_frame_line(r[0], r[1], [d.y, -d.x]) # n quay ra phía bãi bùn
		for q: Array in r[2]:
			_shop(q[0], q[1], q[3], q[2], walls[i % walls.size()], q[4], i)
			i += 1
	# nhà mái xanh phía đông đường (OSM/Overture), dịch 3,4 m cho khỏi chạm mép đường
	var L := _frame_line([-13894.8, 9768.6], [-13877.4, 9779.8], [0.541, -0.841])
	_house(0, L, 0, 10.0, _y, 3.4, Color("e6dcc2"))
	_ridge_roof("sheet", -0.8, L + 0.8, -1.4, 11.0, _y + 3.4, 1.9, SHEET_BLUE, false, false, Color("e6dcc2"))
	for k in 5:
		_window(_p(2.4 + (L - 4.8) * k / 4.0, 10.0), _u, _n, _y + 1.0, 1.7, 1.4, 3)
	for k in 3:
		_window(_p(3.0 + (L - 6.0) * k / 2.0, 0.0), _u, -_n, _y + 1.0, 1.7, 1.4, 3)
	_door(_p(0.0, 5.0), _n, -_u, _y, 2.2, 2.5)
	_window(_p(0.0, 1.8), _n, -_u, _y + 1.0, 1.4, 1.4, 2)
	_window(_p(0.0, 8.2), _n, -_u, _y + 1.0, 1.4, 1.4, 2)


## Một quán: cửa cuốn mở, mái tôn dốc ra sau, mái hiên bạt, quầy, kệ hàng; phần sau đứng trên cọc xuống bãi bùn.
func _shop(s0: float, s1: float, depth: float, roof: Color, wall: Color, title: String, k: int) -> void:
	var y := _y + 0.12
	var h := 3.2 + 0.25 * float(k % 3)
	var w := s1 - s0
	_box("tile", s0, s1, 0.0, depth, _y - 0.3, y, Color("a89c88"), true, true)
	for e: float in [s0, s1 - 0.16]:
		_box("wall", e, e + 0.16, 0.0, depth, y, y + h, wall, true)
	_box("wall", s0, s1, depth - 0.16, depth, y, y + h - 0.4, wall, true)
	_window(_p((s0 + s1) * 0.5, depth), _u, _n, y + 1.0, minf(w * 0.4, 2.4), 1.2, 3)
	_box("wall", s0, s1, 0.0, 0.16, y + 2.6, y + h, wall, false, true)
	for q in int(w / 2.6) + 1: # cọc dưới sàn sau
		for t: float in [depth - 0.3, depth - 3.2]:
			_tube(_q(s0 + 0.2 + (w - 0.4) * q / maxf(int(w / 2.6), 1), t, -0.6), _q(s0 + 0.2 + (w - 0.4) * q / maxf(int(w / 2.6), 1), t, _y - 0.28), 0.13, 0.13, PILE, "ramp", 6, false)
	var up := (_d3(_n) * 0.22 + Vector3.UP).normalized()
	_quad("sheet", _q(s0 - 0.2, -0.7, y + h + 0.75), _q(s1 + 0.2, -0.7, y + h + 0.75), _q(s1 + 0.2, depth + 0.6, y + h - 0.45), _q(s0 - 0.2, depth + 0.6, y + h - 0.45), up, roof)
	_box("trim", s0 - 0.2, s1 + 0.2, -0.76, -0.66, y + h + 0.52, y + h + 0.8, roof.darkened(0.25))
	for e: Array in [[s0, -1.0], [s1, 1.0]]: # tam giác hông mái
		_quad("wall", _q(e[0], 0.0, y + h), _q(e[0], depth, y + h - 0.4), _q(e[0], depth, y + h - 0.42), _q(e[0], 0.0, y + h + 0.62), _d3(_u) * float(e[1]), wall)
	_box("wall", s0, s1, 0.0, 0.12, y + h, y + h + 0.6, wall)
	# mái hiên bạt sọc
	var stripes := maxi(4, int(w / 0.8))
	for q in stripes:
		var a := s0 + w * q / stripes
		var b := s0 + w * (q + 1) / stripes
		var col: Color = Color("f0eee6") if q % 2 else [Color("2e8a5a"), Color("c23b30"), Color("2f6fb8")][k % 3]
		_quad("plain", _q(a, 0.0, y + 2.75), _q(b, 0.0, y + 2.75), _q(b, -2.3, y + 2.25), _q(a, -2.3, y + 2.25), (_d3(-_n) * 0.2 + Vector3.UP).normalized(), col)
		_quad("plain", _q(a, -2.3, y + 2.25), _q(b, -2.3, y + 2.25), _q(b, -2.3, y + 2.02), _q(a, -2.3, y + 2.02), -_d3(_n), col)
	for e: float in [s0 + 0.1, s1 - 0.1]:
		_tube(_q(e, -2.2, y), _q(e, -2.2, y + 2.27), 0.03, 0.03, Color("c8cbcc"), "trim", 6)
	# biển hiệu
	var board: Color = [Color("b3271f"), Color("1d5aa8"), Color("e0b032"), Color("23764a")][k % 4]
	_box("trim", s0 + 0.25, s1 - 0.25, -0.12, 0.0, y + 2.85, y + 3.5, board)
	_label(title, _q((s0 + s1) * 0.5, -0.14, y + 3.18), -_face(), 0.42, w * 0.82, Color("2a2320") if k % 4 == 2 else Color("fdf6e2"), 200.0, 7)
	# quầy, kệ, tủ mát
	_box("wood", s0 + 0.7, s1 - 1.8, 1.2, 1.8, y, y + 0.95, Color("8b5e3c"), true)
	_box("trim", s0 + 0.65, s1 - 1.75, 1.12, 1.88, y + 0.95, y + 1.0, Color("d8d4c8"))
	_box("trim", s1 - 1.35, s1 - 0.45, 0.6, 1.25, y, y + 1.9, Color("c8322a") if k % 2 else Color("2b6cc0"), true)
	_box("glass", s1 - 1.27, s1 - 0.53, 0.55, 0.59, y + 0.35, y + 1.65, Color("8fb3bd"))
	for shelf in 3:
		_box("wood", s0 + 0.5, s1 - 0.5, 3.6, 4.0, y + 0.6 + 0.6 * shelf, y + 0.64 + 0.6 * shelf, Color("9a7450"))
		var x := s0 + 0.6
		while x < s1 - 0.8:
			var ww := _rng.randf_range(0.12, 0.3)
			_box("trim", x, x + ww, 3.62, 3.86, y + 0.64 + 0.6 * shelf, y + 0.64 + 0.6 * shelf + _rng.randf_range(0.16, 0.36), Color.from_hsv(_rng.randf(), _rng.randf_range(0.3, 0.75), _rng.randf_range(0.5, 0.9)))
			x += ww + 0.05
	_box("wall", s0 + 0.16, s1 - 0.16, 4.1, 4.2, y, y + h - 0.2, wall.darkened(0.12))
	_box("bulb", (s0 + s1) * 0.5 - 0.6, (s0 + s1) * 0.5 + 0.6, 0.8, 0.92, y + 2.7, y + 2.77, Color("fff0cc"), false, true)


# ---------- cầu tàu cao tốc ----------

func _pier() -> void:
	var line := PackedVector2Array([Vector2(-13997.6, -9884.6), Vector2(-14000.6, -9892.0), Vector2(-14003.4, -9899.4)])
	var deck := _y - 0.05
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var d := (b - a).normalized()
		var o := d.orthogonal()
		_block("ramp", (a + b) * 0.5, d, a.distance_to(b) + 0.3, 2.4, deck - 0.28, deck, Color("aaa69a"), true)
		for s: float in [-1.0, 1.0]:
			_red_rail(_v(a + o * s * 1.12, deck), _v(b + o * s * 1.12, deck))
		for q in 2:
			for s: float in [-0.85, 0.85]:
				var p := a.lerp(b, 0.3 + 0.55 * q) + o * s
				_tube(_v(p, -3.0), _v(p, deck - 0.26), 0.17, 0.17, PILE.darkened(0.1), "ramp", 8, false)
	# cầu dẫn thép dốc xuống phao
	var end := line[2]
	var float_c := Vector2(-14010.6, -9913.0)
	var fd := Vector2(-0.45, -0.893).normalized()
	var tip := float_c - fd * 5.4
	var dg := (tip - end).normalized()
	var og := dg.orthogonal()
	var fy := 0.42
	var a3 := _v(end, deck)
	var b3 := _v(tip, fy + 0.04)
	var w3 := _d3(og) * 0.75
	_quad("wood", a3 - w3, a3 + w3, b3 + w3, b3 - w3, Vector3.UP, Color("8a7057"))
	_quad("steel", a3 - w3 - Vector3.UP * 0.12, a3 + w3 - Vector3.UP * 0.12, b3 + w3 - Vector3.UP * 0.12, b3 - w3 - Vector3.UP * 0.12, Vector3.DOWN, Color("7a8088"))
	_solid(a3 - w3, a3 + w3, b3 + w3, b3 - w3)
	for s: float in [-1.0, 1.0]:
		_red_rail(a3 + w3 * s, b3 + w3 * s)
	# phao gỗ trên phuy
	_block("wood", float_c, fd, 13.0, 4.4, fy - 0.18, fy, Color("8d7358"), true)
	for k in 26:
		_block("wood", float_c + fd * (-6.25 + 0.5 * k), fd.orthogonal(), 4.4, 0.03, fy, fy + 0.006, Color("5d4a38"))
	for k in 6:
		for s: float in [-1.0, 1.0]:
			var p := float_c + fd * (-5.4 + 2.15 * k) + fd.orthogonal() * s * 1.5
			_tube(_v(p - fd * 0.45, -0.18), _v(p + fd * 0.45, -0.18), 0.3, 0.3, Color("2f62a8"), "trim", 9)
			_tube(_v(p - fd * 0.45, -0.18), _v(p - fd * 0.46, -0.18), 0.3, 0.3, Color("2f62a8"), "trim", 9)
	for s: float in [-1.0, 1.0]: # lốp chống va
		for k in 5:
			_tire(_v(float_c + fd * (-5.2 + 2.6 * k) + fd.orthogonal() * s * 2.28, 0.18), _d3(fd.orthogonal()) * s, 0.34)
	for q: Vector2 in [Vector2(-5.8, 1.9), Vector2(5.8, 1.9), Vector2(5.8, -1.9)]:
		var p := float_c + fd * q.x + fd.orthogonal() * q.y
		_tube(_v(p, -3.0), _v(p, 3.1), 0.14, 0.14, Color("5b6066"), "trim", 8)
		_tube(_v(p, 3.1), _v(p, 3.4), 0.16, 0.16, Color("c8392e"), "trim", 8)
	# tàu cao tốc: vị trí và hướng trên ảnh vệ tinh 01/2026
	var blue := Color("2a62a8")
	for q: Array in [[-14015.6, 9908.6, -0.45, 0.893, 14.5, blue], [-14005.0, 9915.4, -0.45, 0.893, 14.5, Color("c93a30")], [-14001.2, 9918.8, -0.45, 0.893, 13.0, blue], [-13992.6, 9896.6, -0.2, 0.98, 15.0, Color("1f8a8a")],
			[-14027.5, 9898.6, 0.985, -0.17, 18.0, Color("c93a30")], [-14026.8, 9894.0, 0.985, -0.17, 19.0, blue], [-14028.0, 9889.6, 0.985, -0.17, 12.0, Color("d9a92f")]]:
		_speedboat(_g(q), Vector2(q[2], -float(q[3])), q[4], q[5])
	for q: Array in [[-14041.0, 9891.0, 0.9, 0.4], [-14043.6, 9888.6, 0.7, 0.7], [-13977.0, 9902.0, 0.5, 0.86]]:
		_sampan(_g(q), Vector2(q[2], -float(q[3])))


func _red_rail(a: Vector3, b: Vector3) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.5))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		_tube(p, p + Vector3.UP * 1.02, 0.035, 0.035, Color("e9e7e0"), "trim", 6)
	for h: float in [0.52, 1.0]:
		var m := maxi(1, roundi(a.distance_to(b) / 0.5))
		for k in m:
			_tube(a.lerp(b, float(k) / m) + Vector3.UP * h, a.lerp(b, float(k + 1) / m) + Vector3.UP * h, 0.035, 0.035, Color("cc3a2e") if k % 2 else Color("f0eee6"), "trim", 6, false)
	_wall_hit(a, b, 1.1)


func _tire(c: Vector3, n: Vector3, r: float) -> void:
	const K := 10
	var x := n.cross(Vector3.UP).normalized()
	for k in K:
		var u := x * cos(TAU * k / K) + Vector3.UP * sin(TAU * k / K)
		var v := x * cos(TAU * (k + 1) / K) + Vector3.UP * sin(TAU * (k + 1) / K)
		_quad("trim", c + u * r, c + v * r, c + v * r * 0.92 + n * 0.16, c + u * r * 0.92 + n * 0.16, (u + v + n * 0.4).normalized(), Color("1c1c1d"))
		_quad("trim", c + u * r * 0.92 + n * 0.16, c + v * r * 0.92 + n * 0.16, c + v * r * 0.5 + n * 0.12, c + u * r * 0.5 + n * 0.12, n, Color("262627"))


## Tàu cao tốc vỏ composite trắng, cabin kín kính đen, mui trắng.
func _speedboat(p: Vector2, d: Vector2, L: float, stripe: Color) -> void:
	_xf = _stand(p, d, -0.25)
	var h := L * 0.5
	var B := clampf(L * 0.105, 1.35, 1.75)
	_hull([[-h, B * 0.92, B * 0.78, 1.05, -0.35], [-h * 0.3, B, B * 0.8, 1.05, -0.45], [h * 0.25, B, B * 0.72, 1.12, -0.42], [h * 0.62, B * 0.82, B * 0.42, 1.28, -0.25], [h * 0.86, B * 0.45, B * 0.12, 1.45, 0.15], [h, 0.06, 0.02, 1.62, 0.9]], Color("eeefec"), stripe, 0.32)
	_hull([[-h + 0.02, B * 0.935, B * 0.93, 0.62, 0.50], [h * 0.25, B * 1.012, B * 0.99, 0.66, 0.54], [h * 0.62, B * 0.80, B * 0.75, 0.80, 0.68], [h * 0.86, B * 0.44, B * 0.40, 1.02, 0.90]], stripe, stripe, 0.0)
	# boong
	var deck := [[-h, B * 0.92, 1.05], [-h * 0.3, B, 1.05], [h * 0.25, B, 1.12], [h * 0.62, B * 0.82, 1.28], [h * 0.86, B * 0.45, 1.45], [h, 0.06, 1.62]]
	for i in deck.size() - 1:
		var a: Array = deck[i]
		var b: Array = deck[i + 1]
		_quad("trim", Vector3(a[0], a[2], -a[1]), Vector3(b[0], b[2], -b[1]), Vector3(b[0], b[2], b[1]), Vector3(a[0], a[2], a[1]), Vector3.UP, Color("dcdcd6"))
	_box3("trim", Vector3(-h, 0.0, -B * 0.9), Vector3(h * 0.6, 0.9, B * 0.9), Color("e8e8e4"), false)
	_solid(Vector3(-h, 1.1, -B), Vector3(h * 0.6, 1.1, -B), Vector3(h * 0.6, 1.1, B), Vector3(-h, 1.1, B))
	# cabin
	var c0 := -h * 0.72
	var c1 := h * 0.42
	_extrude("glass", PackedVector2Array([Vector2(c0, 1.05), Vector2(c1 + 0.9, 1.05), Vector2(c1 - 0.15, 2.12), Vector2(c0 + 0.1, 2.12)]), B * 0.88, Color("1f2c33"), 0.16)
	_extrude("trim", PackedVector2Array([Vector2(c0 - 0.25, 2.10), Vector2(c1 + 0.05, 2.10), Vector2(c1 - 0.5, 2.32), Vector2(c0 + 0.3, 2.34)]), B * 0.84, Color("f1f1ee"), 0.18)
	_extrude("trim", PackedVector2Array([Vector2(c0 - 0.03, 1.04), Vector2(c1 + 0.95, 1.04), Vector2(c1 + 0.62, 1.36), Vector2(c0 - 0.03, 1.36)]), B * 0.90, Color("eeefec"), 0.03)
	var n := maxi(3, int((c1 - c0) / 1.5))
	for k in n + 1:
		var x := lerpf(c0 + 0.05, c1 - 0.1, float(k) / n)
		for s: float in [-1.0, 1.0]:
			_strut(Vector3(x, 1.3, s * B * 0.885), Vector3(x, 2.12, s * (B * 0.885 - 0.16)), 0.09, Color("eeefec"))
	_solid(Vector3(c0, 1.05, -B * 0.85), Vector3(c1, 1.05, -B * 0.85), Vector3(c1, 2.3, -B * 0.85), Vector3(c0, 2.3, -B * 0.85))
	_solid(Vector3(c0, 1.05, B * 0.85), Vector3(c1, 1.05, B * 0.85), Vector3(c1, 2.3, B * 0.85), Vector3(c0, 2.3, B * 0.85))
	# động cơ ngoài, lan can mũi, cờ, phao
	for z: float in [-0.6, 0.6]:
		_extrude("trim", PackedVector2Array([Vector2(-h - 0.55, 0.3), Vector2(-h - 0.05, 0.3), Vector2(-h - 0.05, 1.35), Vector2(-h - 0.42, 1.42), Vector2(-h - 0.58, 1.1)]), 0.2, Color("26292c"))
	for s: float in [-1.0, 1.0]:
		var a := Vector3(h * 0.55, 1.95, s * B * 0.8)
		var b := Vector3(h * 0.84, 2.1, s * B * 0.42)
		_tube(a, b, 0.025, 0.025, Color("cfd2d4"), "trim", 5, false)
		_tube(b, Vector3(h * 0.98, 2.2, 0), 0.025, 0.025, Color("cfd2d4"), "trim", 5, false)
		_tube(a, Vector3(h * 0.55, 1.2, s * B * 0.84), 0.025, 0.025, Color("cfd2d4"), "trim", 5, false)
		_tube(b, Vector3(h * 0.84, 1.42, s * B * 0.44), 0.025, 0.025, Color("cfd2d4"), "trim", 5, false)
	_tube(Vector3(c0 + 0.6, 2.3, 0), Vector3(c0 + 0.6, 3.5, 0), 0.03, 0.02, Color("dddddd"), "trim", 5)
	_quad("plain", Vector3(c0 + 0.58, 3.45, 0), Vector3(c0 - 0.15, 3.40, 0.06), Vector3(c0 - 0.15, 2.95, 0.06), Vector3(c0 + 0.58, 3.0, 0), Vector3(0, 0, 1), Color("cf2a22"))
	_xf = Transform3D.IDENTITY


func _sampan(p: Vector2, d: Vector2) -> void:
	_xf = _stand(p, d, -0.25)
	_hull([[-2.6, 0.62, 0.45, 0.55, -0.1], [0.0, 0.8, 0.55, 0.45, -0.2], [1.8, 0.6, 0.35, 0.55, -0.1], [2.9, 0.12, 0.05, 0.85, 0.25]], Color("4f7f9a"), Color("7a4a34"), 0.05, "wood")
	_box3("wood", Vector3(-2.4, 0.1, -0.55), Vector3(1.9, 0.18, 0.55), Color("7d654d"))
	_box3("wood", Vector3(-0.2, 0.32, -0.66), Vector3(0.1, 0.38, 0.66), Color("8d7358"))
	_xf = Transform3D.IDENTITY


# ---------- xe tải, xe khách ----------

func _trucks() -> void:
	for q: Array in [[-13903.0, 9838.0, 5.2, 2.2, "b7a37c"], [-13896.0, 9828.0, 4.0, 1.7, "b7a37c"], [-13913.0, 9845.0, 3.6, 1.5, "8f8c84"], [-13968.0, 9882.0, 3.0, 1.2, "8f8c84"]]:
		_heap(_g(q), q[2], q[3], Color(q[4]))


## Đống cát, đá xây dựng trên bãi đất đông bắc (ảnh vệ tinh: bãi san lấp có vài đống vật liệu).
func _heap(c: Vector2, r: float, h: float, col: Color) -> void:
	const K := 18
	var prev := []
	for ring: Array in [[1.0, 0.0], [0.72, 0.42], [0.42, 0.76], [0.16, 0.96]]:
		var row := []
		for k in K:
			var a := TAU * k / K
			var w := r * float(ring[0]) * (1.0 + 0.10 * sin(a * 3.0 + r) + 0.06 * sin(a * 7.0 + h))
			row.append(_v(c + Vector2(cos(a) * w, sin(a) * w * 0.82), _y - 0.15 + h * float(ring[1])))
		if not prev.is_empty():
			for k in K:
				var k2 := (k + 1) % K
				var n: Vector3 = ((row[k] + row[k2]) * 0.5 - _v(c, _y + h * 0.2)).normalized() * 0.8 + Vector3.UP * 0.7
				_quad("ramp", prev[k], prev[k2], row[k2], row[k], n.normalized(), col.darkened(0.05 * (k % 3)))
				_solid(prev[k], prev[k2], row[k2], row[k])
		prev = row
	for k in K:
		_tri("ramp", _v(c, _y - 0.15 + h), prev[k], prev[(k + 1) % K], Vector3.UP, col)


## Xe khách, xe tải chờ phà và đỗ quanh sân (HeavyModels). Mỗi xe: [chỗ đỗ, hướng, loại, màu].
func _heavies(mat: Material) -> void:
	if not StreetDetails.MODELS:
		return
	var out := (LANE1 - LANE0).normalized()
	var list := [
		[_lane(72.0, 6.7), out, HeavyModels.COACH, Color("e9e8e2")],
		[_lane(59.0, 6.6), out, HeavyModels.COACH, Color("2b8f8d")],
		[_lane(100.0, 3.0), out, HeavyModels.CARGO, Color("2f6fb5")],
		[_lane(89.0, 3.0), out, HeavyModels.BOX, Color("d8d6ce")],
		[_lane(76.5, 3.0), out, HeavyModels.TARP, Color("4a5a3a")],
		[Vector2(-14036.6, -9825.6), Vector2(0.42, -0.907), HeavyModels.COACH, Color("c9402f")],
		[Vector2(-14015.4, -9818.0), Vector2(-0.5, 0.866), HeavyModels.TANKER, Color("2c5fa8")],
		[Vector2(-13938.0, -9840.0), Vector2(0.75, 0.66), HeavyModels.CARGO, Color("d9a92f")],
		[Vector2(-13931.0, -9846.0), Vector2(0.75, 0.66), HeavyModels.CARGO, Color("3f7a4f")],
	]
	var body := StaticBody3D.new()
	body.name = "HeavyBody"
	add_child(body)
	for kind in 5:
		var at := []
		var paint := PackedColorArray()
		for q: Array in list:
			if q[2] != kind:
				continue
			var t := _stand(q[0], q[1], _y + 0.02) * Transform3D(Basis(Vector3.UP, PI * 0.5))
			at.append(t)
			paint.append(q[3])
			var box := BoxShape3D.new()
			box.size = HeavyModels.BULK[kind]
			var shape := CollisionShape3D.new()
			shape.shape = box
			shape.transform = t.translated_local(Vector3(0, box.size.y * 0.5, 0))
			body.add_child(shape)
		var mesh := HeavyModels.heavy(kind)
		mesh.surface_set_material(0, mat)
		_multi("Heavy%d" % kind, mesh, at, 60.0, 0.0, 900.0, true, PackedColorArray(), paint)


# ---------- đường vào bến ----------

func _road() -> void:
	_pave("asphalt", site.way, _y, Color("7a7872"))
	_pave("slab", site.verge, _y, Color("b4afa2"), 0.8)
	var line := _line(site.road)
	var yellow := Color("d8a92e")
	var white := Color("d8d6cc")
	_mark(line, 0.15, yellow, Vector2(3.0, 5.0))
	for s: float in [-1.0, 1.0]:
		var side := PackedVector2Array()
		for i in line.size():
			var a := (line[i] - line[maxi(i - 1, 0)]).normalized()
			var b := (line[mini(i + 1, line.size() - 1)] - line[i]).normalized()
			var d := (a + b).normalized()
			side.append(line[i] + Vector2(-d.y, d.x) * 4.1 * s / maxf(d.dot(b if i < line.size() - 1 else a), 0.6))
		_mark(side, 0.15, white)
	# cọc tiêu trắng đỏ dọc hai mép nền đắp
	for q: Array in _walk(line, 9.0, 24.0):
		var p: Vector2 = q[0]
		if p.distance_to(_g(site.arch.c)) < 18.0:
			continue
		var n: Vector2 = (q[1] as Vector2).orthogonal()
		for s: float in [-1.0, 1.0]:
			var c := p + n * s * 7.9
			_block("trim", c, n, 0.15, 0.15, _y - 0.3, _y + 0.62, Color("e9e7df"))
			_block("trim", c, n, 0.16, 0.16, _y + 0.62, _y + 0.82, Color("c8362b"))
	# biển báo: tới bến phà, hướng Cát Bà
	_road_sign(line, 40.0, 1.0, true)
	_road_sign(line, 150.0, -1.0, false)


func _road_sign(line: PackedVector2Array, at: float, side: float, to_town: bool) -> void:
	var q: Array = _walk(line, 1000.0, at)[0]
	var d: Vector2 = q[1]
	var n := Vector2(-d.y, d.x) # bên phải khi đi từ bến vào đảo
	var c: Vector2 = q[0] + n * side * 8.6
	var face := -d if to_town else d
	for s: float in [-1.3, 1.3]:
		_tube(_v(c + n * s, _y - 0.4), _v(c + n * s, _y + 4.2), 0.06, 0.06, Color("aab0b3"), "trim", 8)
	_block("trim", c, n, 3.6, 0.08, _y + 2.3, _y + 4.3, Color("1f63b0"))
	_block("trim", c, n, 3.4, 0.09, _y + 2.4, _y + 4.2, Color("f0efe9"))
	_block("trim", c, n, 3.34, 0.10, _y + 2.43, _y + 4.17, Color("1f63b0"))
	_block("trim", c - face * 0.05, n, 3.6, 0.05, _y + 2.3, _y + 4.3, Color("a4abaf")) # mặt sau tôn xám
	var f := _v(c + face * 0.07, 0)
	if to_town:
		_label("THỊ TRẤN CÁT BÀ", f + Vector3.UP * (_y + 3.72), _d3(face), 0.34, 3.0, Color("f6f5ef"), 160.0, 5)
		_label("CAT BA TOWN", f + Vector3.UP * (_y + 3.2), _d3(face), 0.24, 3.0, Color("f6f5ef"), 160.0, 3)
		_label("ĐT.356", f + Vector3.UP * (_y + 2.72), _d3(face), 0.28, 3.0, Color("ffe27a"), 160.0, 4)
	else:
		_label("BẾN PHÀ CÁI VIỀNG", f + Vector3.UP * (_y + 3.6), _d3(face), 0.34, 3.1, Color("f6f5ef"), 160.0, 5)
		_label("CAI VIENG FERRY", f + Vector3.UP * (_y + 3.02), _d3(face), 0.24, 3.0, Color("f6f5ef"), 160.0, 3)


# ---------- cổng chào ----------

## Nửa sườn cổng theo ảnh chụp chính diện: chân thẳng đứng, vai cong đều vào mấu treo mái [z, y].
const RIB := [Vector2(11.75, 1.0), Vector2(11.75, 3.2), Vector2(11.35, 5.3), Vector2(10.5, 7.4), Vector2(9.3, 9.1), Vector2(7.8, 10.4), Vector2(6.2, 11.2)]


## Cổng chào Cát Bà (ảnh 2025–2026): chín sườn trắng mỗi bên, mái trại lõm vuốt lên chóp nhọn, trần lưới võng, hai cặp cánh xanh có nan ở mỗi đầu.
func _arch_all() -> void:
	var c := _g(site.arch.c)
	var d := Vector2(site.arch.d[0], -float(site.arch.d[1])) # hướng vào đảo
	_xf = _stand(c, d, _y) # x dọc đường, z ngang đường
	var white := Color("eceeee")
	var navy := Color("27497f")
	const RIBS := 9
	const LASTZ := 6.2
	const NODE := 11.2
	var half: float = float(site.arch.long) * 0.5 - 2.2
	var top: float = site.arch.high
	var xs := []
	for i in RIBS:
		xs.append(lerpf(-half, half, float(i) / (RIBS - 1)))
	# vành võng nối hai mấu của một sườn: thấp dần ở giữa đường
	var sag := func(x: float, z: float) -> Vector3:
		var k := 1.0 - (z / LASTZ) * (z / LASTZ)
		return Vector3(x, NODE - (1.55 + 0.35 * cos(x / half * PI * 0.5)) * k, z)
	for i in RIBS:
		var x: float = xs[i]
		var edge := i == 0 or i == RIBS - 1
		var th := 0.27 if edge else 0.20
		for s: float in [-1.0, 1.0]:
			var pts := []
			for k in RIB.size() - 1: # chia nhỏ cho cong mượt
				for q in 2:
					pts.append(_curve(RIB, k + q * 0.5))
			pts.append(RIB[-1])
			for k in pts.size() - 1:
				var a := Vector3(x, pts[k].y, pts[k].x * s)
				var b := Vector3(x, pts[k + 1].y, pts[k + 1].x * s)
				_beam(a, b, Vector3(0, 0, s), th * 2.0, th * 1.35, white)
				if edge: # hàng bu lông dọc sườn ngoài
					for q in 3:
						var m := a.lerp(b, (q + 0.5) / 3.0) + Vector3(signf(x) * th * 0.68, 0, 0)
						_box3("trim", m - Vector3(0.02, 0.05, 0.05), m + Vector3(0.02, 0.05, 0.05), Color("a9b0b4"))
			_arch_foot(x, s, navy)
		for k in 12: # vành võng
			var z0 := lerpf(-LASTZ, LASTZ, k / 12.0)
			var z1 := lerpf(-LASTZ, LASTZ, (k + 1) / 12.0)
			_beam(sag.call(x, z0), sag.call(x, z1), Vector3.UP, 0.34 if edge else 0.24, 0.24 if edge else 0.16, white)
	for i in RIBS - 1:
		for s: float in [-1.0, 1.0]:
			for k in range(2, 13): # nan ngang giữa các sườn
				var q := _curve(RIB, k * 0.5)
				_strut(Vector3(xs[i], q.y, q.x * s), Vector3(xs[i + 1], q.y, q.x * s), 0.10 if k % 4 else 0.16, white if k % 4 else navy)
			_beam(Vector3(xs[i], NODE, LASTZ * s), Vector3(xs[i + 1], NODE, LASTZ * s), Vector3.UP, 0.3, 0.22, white)
		for k in 11: # nan dọc của trần võng
			var z := lerpf(-LASTZ, LASTZ, (k + 1) / 12.0)
			_strut(sag.call(xs[i], z), sag.call(xs[i + 1], z), 0.08, white)
	# mái trại: các ống từ chóp xòe xuống bốn mép, xen ống xanh; mép ngoài là dầm trắng to
	var apex := Vector3(0, top - 0.9, 0)
	var rim := []
	for k in 13:
		rim.append([sag.call(-half, lerpf(-LASTZ, LASTZ, k / 12.0)), k == 0 or k == 12, k % 2 == 0])
		rim.append([sag.call(half, lerpf(-LASTZ, LASTZ, k / 12.0)), k == 0 or k == 12, k % 2 == 0])
	for i in range(1, RIBS - 1):
		for s: float in [-1.0, 1.0]:
			rim.append([Vector3(xs[i], NODE, LASTZ * s), false, i % 2 == 0])
			rim.append([Vector3((xs[i] + xs[i - 1]) * 0.5, NODE, LASTZ * s), false, false])
	for q: Array in rim:
		var foot: Vector3 = q[0]
		var prev := foot
		for k in range(1, 9):
			var t := k / 8.0
			var p := foot.lerp(apex, t)
			p.y = foot.y + (apex.y - foot.y) * pow(t, 1.45)
			if q[1]:
				_beam(prev, p, Vector3.UP, lerpf(0.62, 0.3, t), 0.34, white)
			else:
				_tube(prev, p, 0.075, 0.075, white if q[2] else navy, "trim", 5, false)
			prev = p
	for level: Array in [[0.30, navy], [0.52, white], [0.72, navy]]: # vòng giằng quanh mái
		var t: float = level[0]
		var ring := []
		for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(1, -1), Vector2(0, -1)]:
			var foot := Vector3(half * q.x, NODE - (1.5 if q.y == 0.0 else 0.0), LASTZ * q.y)
			var p := foot.lerp(apex, t)
			p.y = foot.y + (apex.y - foot.y) * pow(t, 1.45)
			ring.append(p)
		for k in 8:
			_tube(ring[k], ring[(k + 1) % 8], 0.06, 0.06, level[1], "trim", 5, false)
	_tube(apex - Vector3.UP * 0.5, apex + Vector3.UP * 0.35, 0.42, 0.30, white, "trim", 12)
	_tube(apex + Vector3.UP * 0.35, apex + Vector3.UP * 0.95, 0.16, 0.12, white, "trim", 10)
	_tube(apex + Vector3.UP * 0.95, apex + Vector3.UP * 2.6, 0.12, 0.03, Color("c8ced2"), "trim", 8)
	# cánh xanh: mỗi đầu mỗi bên hai lưỡi cong vút, nan nối về sườn trắng, đầu lưỡi có móc
	for e: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var outer := [Vector2(12.7, 1.0), Vector2(13.15, 4.0), Vector2(13.1, 7.0), Vector2(12.4, 9.8), Vector2(11.2, 12.2)]
			var inner := [Vector2(12.2, 1.0), Vector2(12.45, 4.0), Vector2(12.0, 7.2), Vector2(10.6, 10.2), Vector2(8.3, 12.6), Vector2(6.9, 13.5)]
			var x0 := e * (half + 0.25)
			var x1 := e * (half - 3.4)
			for blade: Array in [[outer, x0, x1, 0.52], [inner, x1, x1, 0.46], [outer, e * (half - 6.6), e * (half - 6.6), 0.36]]:
				var pts: Array = blade[0]
				var n := (pts.size() - 1) * 3
				var prev := Vector3(blade[1], pts[0].y, pts[0].x * s)
				for k in range(1, n + 1):
					var q := _curve(pts, k / 3.0)
					var p := Vector3(blade[1], q.y, q.x * s)
					_beam(prev, p, Vector3(0, 0, s), blade[3] * lerpf(1.0, 0.7, float(k) / n), 0.26, navy)
					prev = p
				var tip := prev # móc cong ở đầu
				_beam(tip, tip + Vector3(0, 0.42, s * 0.12), Vector3(0, 0, s), 0.40, 0.26, navy)
				_beam(tip + Vector3(0, 0.42, s * 0.12), tip + Vector3(0, 0.50, s * 0.50), Vector3.UP, 0.22, 0.26, navy)
			for k in 18: # nan nối lưỡi ngoài với lưỡi trong
				var t := k / 17.0
				var a := _curve(outer, t * (outer.size() - 1))
				var b := _curve(inner, t * (inner.size() - 1))
				_strut(Vector3(x0, a.y, a.x * s), Vector3(x1, b.y, b.x * s), 0.08, navy.lightened(0.08))
			for k in 14: # nan nối lưỡi trong với sườn trắng và vai mái
				var t := k / 13.0
				var a := _curve(inner, t * (inner.size() - 1))
				var b := _curve(RIB, minf(t * 7.2, 6.0))
				_strut(Vector3(x1, a.y, a.x * s), Vector3(e * half, b.y, b.x * s), 0.08, Color("dfe3e6") if k % 2 else navy.lightened(0.08))
	# vỉa hè, bồn cây hai bên
	for s: float in [-1.0, 1.0]:
		_box3("tile", Vector3(-half - 4.0, -0.6, minf(s * 7.5, s * 14.6)), Vector3(half + 4.0, 0.14, maxf(s * 7.5, s * 14.6)), Color("b9b2a2"), true)
		_box3("slab", Vector3(-half - 4.0, -0.3, s * 7.5 - 0.12), Vector3(half + 4.0, 0.19, s * 7.5 + 0.12), KERB)
		for k in 4:
			var x := -9.0 + 6.0 * k
			_box3("wall", Vector3(x - 2.0, 0.1, s * 9.4 - 0.7), Vector3(x + 2.0, 0.40, s * 9.4 + 0.7), Color("cfcabd"), true)
			_box3("wall", Vector3(x - 1.85, 0.36, s * 9.4 - 0.55), Vector3(x + 1.85, 0.42, s * 9.4 + 0.55), Color("5b4a38"))
	# chữ đỏ đứng trên vành võng, xoay theo độ cong. Vào đảo đọc "Kính chào", ra phà đọc "Hẹn gặp lại"
	var red := Color("b3241c")
	for e: Array in [[-1.0, ["CÁT BÀ", "KÍNH CHÀO", "QUÝ KHÁCH"], "Welcome to Cat Ba"], [1.0, ["CÁT BÀ", "HẸN GẶP LẠI", "QUÝ KHÁCH"], "See You Again"]]:
		var o := Vector3(e[0], 0, 0)
		var right := Vector3.UP.cross(o).normalized() # bên phải người đọc
		var centers := [-3.3, -0.35, 3.05]
		for k in 3:
			var z: float = right.z * centers[k]
			var p: Vector3 = sag.call(float(e[0]) * half, z)
			var slope := (sag.call(0.0, z + 0.2) as Vector3).y - (sag.call(0.0, z - 0.2) as Vector3).y
			_label(e[1][k], p + o * 0.34 + Vector3.UP * 0.95, o, 0.62, [2.0, 3.0, 3.0][k], red, 900.0, 12)
			(get_child(get_child_count() - 1) as Label3D).rotate_object_local(Vector3.BACK, atan2(slope * right.z, 0.4))
		var m: Vector3 = sag.call(float(e[0]) * half, 0.0)
		_label(e[2], m + o * 0.34 + Vector3.UP * 0.34, o, 0.42, 5.4, red, 700.0, 8)
	for k in 5: # đèn hắt trong vòm
		var x := lerpf(-half * 0.8, half * 0.8, k / 4.0)
		for s: float in [-1.0, 1.0]:
			_box3("bulb", Vector3(x - 0.25, 0.14, s * 10.5 - 0.08), Vector3(x + 0.25, 0.28, s * 10.5 + 0.08), Color("ffe6b8"))
	for k in 2:
		var l := OmniLight3D.new()
		l.position = _xf * Vector3(-6.0 + 12.0 * k, 6.5, 0)
		l.light_color = Color("ffe6b8")
		l.omni_range = 17.0
		_register(l)
	_xf = Transform3D.IDENTITY


## Điểm trên đường cong trơn (Catmull-Rom) qua dãy điểm, t tính theo số đoạn.
static func _curve(pts: Array, t: float) -> Vector2:
	var n := pts.size()
	var i := clampi(int(t), 0, n - 2)
	return (pts[i] as Vector2).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, n - 1)], clampf(t - i, 0.0, 1.0))


## Dầm hộp từ a tới b: bề cao `h` theo phía `side`, bề dày `w`.
func _beam(a: Vector3, b: Vector3, side: Vector3, h: float, w: float, col: Color, mat := "trim") -> void:
	var d := (b - a).normalized()
	var z := d.cross(side).normalized() * w * 0.5
	var y := z.cross(d).normalized() * h * 0.5
	for k in 4:
		var p: Vector3 = [y + z, y - z, -y - z, z - y][k]
		var q: Vector3 = [y - z, -y - z, z - y, y + z][k]
		_quad(mat, a + p, b + p, b + q, a + q, (p + q).normalized(), col)
	_quad(mat, b + y + z, b + y - z, b - y - z, b - y + z, d, col)


## Bệ bê tông xám xanh, mặt trong loe cong, hai sọc trắng xanh (ảnh).
func _arch_foot(x: float, s: float, navy: Color) -> void:
	var prof := [Vector2(-1.05, -0.8), Vector2(-1.0, 0.14), Vector2(-0.72, 0.7), Vector2(-0.52, 1.3), Vector2(-0.45, 1.75), Vector2(0.62, 1.75), Vector2(0.75, -0.8)]
	for k in prof.size():
		var a: Vector2 = prof[k]
		var b: Vector2 = prof[(k + 1) % prof.size()]
		var n := Vector3(0, -(b - a).x, (b - a).y) * -1.0
		n.z *= s
		n = n.normalized()
		if k == prof.size() - 1:
			continue
		var bands := [[-0.62, -0.34, Color("8792a0")], [-0.34, -0.12, Color("e6e8e8")], [-0.12, 0.12, navy.lightened(0.18)], [0.12, 0.34, Color("e6e8e8")], [0.34, 0.62, Color("8792a0")]] if k < 4 else [[-0.62, 0.62, Color("8792a0")]]
		for q: Array in bands:
			_quad("wall", Vector3(x + q[0], a.y, (12.0 + a.x) * s), Vector3(x + q[1], a.y, (12.0 + a.x) * s), Vector3(x + q[1], b.y, (12.0 + b.x) * s), Vector3(x + q[0], b.y, (12.0 + b.x) * s), n if n.dot(Vector3(0, 0.2, (a.x + b.x) * s)) > 0.0 else -n, q[2])
	for e: float in [-1.0, 1.0]:
		for k in range(1, 5):
			var a: Vector2 = prof[k - 1]
			var b: Vector2 = prof[k]
			_quad("wall", Vector3(x + e * 0.62, a.y, (12.0 + a.x) * s), Vector3(x + e * 0.62, b.y, (12.0 + b.x) * s), Vector3(x + e * 0.62, b.y, 12.65 * s), Vector3(x + e * 0.62, a.y, 12.72 * s), Vector3(e, 0, 0), Color("7d8896"))
		_solid(Vector3(x + e * 0.62, -0.5, 11.0 * s), Vector3(x + e * 0.62, 1.75, 11.4 * s), Vector3(x + e * 0.62, 1.75, 12.65 * s), Vector3(x + e * 0.62, -0.5, 12.75 * s))
	_solid(Vector3(x - 0.62, -0.5, 11.0 * s), Vector3(x + 0.62, -0.5, 11.0 * s), Vector3(x + 0.62, 1.75, 11.5 * s), Vector3(x - 0.62, 1.75, 11.5 * s))


# ---------- cáp treo Cát Hải – Phù Long ----------

## Trụ ngoài biển cao 214,8 m (báo chí); vị trí chân trụ theo ảnh Esri. ESTIMATED: chiều cao hai trụ kia, độ võng cáp, hình nhà ga.
func _cable_car() -> void:
	var white := Color("d9dad6")
	var masts := [[Vector2(-15780.0, -9188.0), 150.0, true], [Vector2(-14235.0, -9184.0), 214.8, true], [Vector2(-13490.0, -9158.0), 130.0, false]]
	var heads: Array[Vector3] = []
	for q: Array in masts:
		var p: Vector2 = q[0]
		var h: float = q[1]
		var y := maxf(terrain.height_at(p.x, p.y), 0.0) if not q[2] else 0.0
		if q[2]: # đảo đá nhân tạo quanh chân trụ
			var prev := []
			for ring: Array in [[37.0, -3.0], [33.0, 0.6], [29.5, 2.6], [27.0, 3.4]]:
				var row := []
				for k in 26:
					var a := TAU * k / 26.0
					var w := 1.0 + 0.05 * sin(a * 5.0 + ring[0]) + 0.04 * sin(a * 11.0 + ring[0] * 2.0)
					row.append(Vector3(p.x + cos(a) * ring[0] * w, ring[1] + 0.35 * sin(a * 9.0 + ring[0]), p.y + sin(a) * ring[0] * w * 0.88))
				if not prev.is_empty():
					for k in 26:
						var k2 := (k + 1) % 26
						var n: Vector3 = (row[k] - _v(p, 0)).normalized() + Vector3.UP * 0.7
						_quad("stonework", prev[k], prev[k2], row[k2], row[k], n.normalized(), Color("8f8674").darkened(0.12 * (k % 3)))
				prev = row
			for k in 26:
				_tri("slab", _v(p, 3.6), prev[k], prev[(k + 1) % 26], Vector3.UP, Color("a49d8c"))
			y = 3.4
		var base := _v(p, y - 1.0)
		var r := [[0.0, 9.6], [0.04, 8.4], [0.12, 6.6], [0.25, 5.1], [0.45, 4.0], [0.70, 3.3], [1.0, 2.9]]
		for k in r.size() - 1:
			_tube(base + Vector3.UP * h * r[k][0], base + Vector3.UP * h * r[k + 1][0], float(r[k][1]) * h / 214.8, float(r[k + 1][1]) * h / 214.8, white.darkened(0.02 * k), "slab", 16, k == r.size() - 2)
		_hit_ring(p, 9.6 * h / 214.8, y, y + 12.0)
		# xà thép trên đỉnh
		var top := base + Vector3.UP * h
		for z: float in [-1.0, 1.0]:
			_tube(top + Vector3(0, -7, 0), top + Vector3(0, 2.5, z * 8.6), 0.55, 0.4, Color("4b525a"), "trim", 6)
			for x: float in [-1.0, 1.0]:
				_strut(top + Vector3(x * 1.4, 2.6, -10.5), top + Vector3(x * 1.4, 2.6, 10.5), 0.8, Color("4b525a"))
				_strut(top + Vector3(0, 3.0, z * 8.6), top + Vector3(x * 8.0, 1.6, z * 8.6), 0.7, Color("3f464d"))
		_tube(top, top + Vector3.UP * 6.0, 0.35, 0.12, Color("c8392e"), "trim", 6)
		_box3("bulb", top + Vector3(-0.4, 6.0, -0.4), top + Vector3(0.4, 6.8, 0.4), Color("ff5a48"))
		heads.append(top + Vector3.UP * 3.4)
	# nhà ga Phù Long: khối mái sẫm 58 x 36 m trên ảnh vệ tinh
	var st := Vector2(-12950.0, -9150.0)
	var sy := maxf(terrain.height_at(st.x, st.y), 1.0) + 0.6
	_block("wall", st, Vector2.RIGHT, 56.0, 34.0, sy - 4.0, sy + 11.0, Color("ddd8cc"), true)
	for k in 9:
		for s: float in [-1.0, 1.0]:
			_block("glass", st + Vector2(-24.0 + 6.0 * k, s * 17.05), Vector2.RIGHT, 4.2, 0.2, sy + 1.2, sy + 9.0, Color("31434b"))
	for k in 5:
		_block("glass", st + Vector2(-28.05, -12.0 + 6.0 * k), Vector2.DOWN, 4.2, 0.2, sy + 1.2, sy + 7.0, Color("31434b"))
	_hip("sheet", st, Vector2.RIGHT, 63.0, 41.0, sy + 11.0, 7.0, Color("574c46"))
	heads.append(_v(st, sy + 9.0) + Vector3(-28.5, 0, 0))
	# cáp và cabin
	for i in heads.size() - 1:
		var a := heads[i]
		var b := heads[i + 1]
		var span := a.distance_to(b)
		var sag := span * 0.045
		for z: float in [-8.6, 8.6]:
			for w: float in [-0.7, 0.7]:
				var prev := a + Vector3(0, 0, z + w)
				for k in range(1, 25):
					var t := k / 24.0
					var p := a.lerp(b, t) + Vector3(0, -4.0 * sag * t * (1.0 - t), z + w)
					_strut(prev, p, 0.16, Color("2f3336"))
					prev = p
			var gap := 175.0
			var m := gap * (0.35 if z < 0.0 else 0.7)
			while m < span - 40.0:
				var t := m / span
				_cabin(a.lerp(b, t) + Vector3(0, -4.0 * sag * t * (1.0 - t), z))
				m += gap


func _hit_ring(p: Vector2, r: float, y0: float, y1: float) -> void:
	for k in 12:
		_solid(_v(p + Vector2.from_angle(TAU * k / 12.0) * r, y0), _v(p + Vector2.from_angle(TAU * (k + 1) / 12.0) * r, y0), _v(p + Vector2.from_angle(TAU * (k + 1) / 12.0) * r, y1), _v(p + Vector2.from_angle(TAU * k / 12.0) * r, y1))


func _cabin(p: Vector3) -> void:
	_strut(p, p + Vector3(0, -4.2, 0), 0.3, Color("5b6166"))
	_box3("trim", p + Vector3(-1.1, -0.35, -0.9), p + Vector3(1.1, 0.25, 0.9), Color("3b4146"))
	_box3("trim", p + Vector3(-2.3, -4.75, -1.55), p + Vector3(2.3, -4.2, 1.55), Color("8d9396"))
	_box3("glass", p + Vector3(-2.35, -6.1, -1.6), p + Vector3(2.35, -4.75, 1.6), Color("27343a"))
	_box3("trim", p + Vector3(-2.25, -7.0, -1.5), p + Vector3(2.25, -6.1, 1.5), Color("9da3a6"))


# ---------- đèn đường ----------

func _lamps() -> void:
	var spots := []
	var line := _line(site.road)
	for q: Array in _walk(line, 33.0, 12.0):
		var n: Vector2 = (q[1] as Vector2).orthogonal()
		if q[0].distance_to(_g(site.arch.c)) > 16.0:
			spots.append([q[0] + n * 8.3 * (1.0 if n.x > 0.0 else -1.0), -n * (1.0 if n.x > 0.0 else -1.0), 9.0])
	for d: float in [30.0, 58.0, 84.0]:
		var edge: float = [13.7, 17.2, 19.2][int((d - 30.0) / 27.0)]
		spots.append([_lane(d, edge), (_lane(d, 0.0) - _lane(d, 1.0)), 10.0])
	for d: float in [36.0, 66.0, 96.0]:
		var p := PackedVector2Array([Vector2(-14084.5, -9841.6), Vector2(-14040.0, -9820.6), Vector2(-14006.0, -9815.6), Vector2(-13951.0, -9797.0)])
		var at: Vector2 = _walk(p, 1000.0, d + 4.0)[0][0]
		spots.append([at, (_lane(60.0, 1.0) - _lane(60.0, 0.0)), 10.0])
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	var steel := Color("a8adb0")
	for q: Array in spots:
		var p: Vector2 = q[0]
		var d: Vector2 = (q[1] as Vector2).normalized()
		var h: float = q[2]
		_block("wall", p, d, 0.5, 0.5, _y - 0.4, _y + 0.3, Color("a9a598"))
		_tube(_v(p, _y + 0.2), _v(p, _y + h - 1.4), 0.11, 0.07, steel, "trim", 8, false)
		var prev := _v(p, _y + h - 1.4)
		for k in range(1, 7): # cần cong
			var a := PI * 0.5 * k / 6.0
			var nx := _v(p + d * (1.0 - cos(a)) * 2.0, _y + h - 1.4 + sin(a) * 1.4)
			_tube(prev, nx, 0.06, 0.05, steel, "trim", 6, false)
			prev = nx
		_xf = Transform3D(Basis(_d3(d), Vector3.UP, _d3(d).cross(Vector3.UP)), prev)
		_box3("trim", Vector3(-0.1, -0.02, -0.15), Vector3(0.7, 0.10, 0.15), Color("d3d6d8"))
		_box3("bulb", Vector3(0.0, -0.06, -0.11), Vector3(0.62, -0.02, 0.11), Color("ffe7bd"))
		_xf = Transform3D.IDENTITY
		_wall_hit(_v(p - d * 0.15, _y), _v(p + d * 0.15, _y), 3.0)
		var l := OmniLight3D.new()
		l.position = prev + _d3(d) * 0.4 - Vector3.UP * (h - 7.0)
		l.light_color = Color("ffdca6")
		l.omni_range = 24.0
		l.omni_attenuation = 0.8
		_register(l)
	_finish(_mats, "Lamps", 1100.0, ["bulb"])


# ---------- vật rải nhiều bản: cây, dù, ghế, đá, xe con, xe máy ----------

func _multi(name_: String, mesh: Mesh, list: Array, cell: float, r0: float, r1: float, shadow := true, colors := PackedColorArray(), custom := PackedColorArray(), mat: Material = null) -> void:
	var cells := {}
	for i in list.size():
		var o: Vector3 = (list[i] as Transform3D).origin
		var key := Vector2i(floori(o.x / cell), floori(o.z / cell))
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(i)
	for key: Vector2i in cells:
		var ids: PackedInt32Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = not colors.is_empty()
		mm.use_custom_data = not custom.is_empty()
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for k in ids.size():
			mm.set_instance_transform(k, list[ids[k]])
			if not colors.is_empty():
				mm.set_instance_color(k, colors[ids[k]])
			if not custom.is_empty():
				mm.set_instance_custom_data(k, custom[ids[k]])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [name_, key.x, key.y]
		mmi.multimesh = mm
		if mat != null:
			mmi.material_override = mat
		mmi.visibility_range_begin = r0
		mmi.visibility_range_end = r1
		if not shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _spin(p: Vector2, y: float, k := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(k, k * _rng.randf_range(0.9, 1.1), k)), _v(p, y))


## Cây ngập mặn (đước, vẹt): tán thấp, tròn, sát mặt bùn, rễ chống. lod 0 gần, 1 vừa, 2 xa.
func _mangrove(lod: int, trunk_mat: Material, leaf_mat: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if lod < 2:
		_begin(["_"])
		var bark := Color("6b5a48")
		_limb(Vector3(0, 0.5, 0), Vector3(0.1, 2.6, 0.05), 0.11, 0.05, bark)
		for k in (7 if lod == 0 else 4):
			var d := Vector3(cos(TAU * k / 7.0 + 0.3), 0, sin(TAU * k / 7.0 + 0.3)) * (0.7 + 0.25 * (k % 2))
			_limb(d * 1.05 + Vector3(0, -0.45, 0), d * 0.72 + Vector3(0, 0.35, 0), 0.028, 0.03, bark)
			if lod == 0:
				_limb(d * 0.72 + Vector3(0, 0.35, 0), Vector3(0, 0.95, 0), 0.03, 0.045, bark)
		_st["_"].index()
		mesh = _st["_"].commit()
		_st.erase("_")
		mesh.surface_set_material(0, trunk_mat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lumps := [[Vector3(0, 2.9, 0), Vector3(1.75, 1.15, 1.7)], [Vector3(1.0, 1.9, 0.6), Vector3(1.4, 1.0, 1.35)], [Vector3(-0.95, 2.0, -0.7), Vector3(1.45, 1.05, 1.4)], [Vector3(-0.3, 1.75, 1.1), Vector3(1.35, 0.95, 1.3)]]
	if lod == 2:
		lumps = [[Vector3(0, 2.15, 0), Vector3(2.3, 1.75, 2.3)]]
	for i in lumps.size():
		var b: Array = lumps[i]
		Vegetation.crown(st, b[0], b[1], [3, 3, 3][lod], [6, 5, 5][lod], 0.6, 4.1, 1.0)
		Vegetation.cards(st, b[0], b[1], [10, 4, 5][lod], [1.25, 2.1, 3.0][lod], 0.6, 4.1, 700 + i, 1.0)
	st.index()
	mesh = st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, leaf_mat)
	return mesh


func _rock_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return _proto(func() -> void:
		var pts := []
		for i in 4:
			var row := []
			for k in 7:
				var phi := PI * (i + 0.5) / 4.0
				var a := TAU * k / 7.0 + 0.3 * i
				row.append(Vector3(sin(phi) * cos(a), cos(phi) * 0.72, sin(phi) * sin(a)) * rng.randf_range(0.42, 0.62))
			pts.append(row)
		for i in 3:
			for k in 7:
				var q := [pts[i][k], pts[i][(k + 1) % 7], pts[i + 1][(k + 1) % 7], pts[i + 1][k]]
				var n: Vector3 = (q[2] - q[0]).cross(q[3] - q[1]).normalized()
				var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
				_quad("_", q[0], q[1], q[2], q[3], n if n.dot(mid) > 0.0 else -n, Color("9a9484").darkened(rng.randf() * 0.2))
		for k in 7:
			_tri("_", Vector3(0, 0.42, 0), pts[0][k], pts[0][(k + 1) % 7], Vector3.UP, Color("a39d8d")))


func _copies_all(leaf_mat: Material, car_mat: Material) -> void:
	var bark := Pbr.bark(false, Color("75604c"))
	# rừng ngập mặn: gốc cây theo vùng xanh đo trên ảnh vệ tinh
	var mang_leaf: ShaderMaterial = leaf_mat.duplicate()
	mang_leaf.set_shader_parameter("tint", Vector3(0.80, 0.92, 0.72))
	var trees := []
	for q: Array in site.mangroves:
		var p := _g(q)
		trees.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * float(q[2]) * 1.3), _v(p, maxf(terrain.height_at(p.x, p.y), -0.3))))
	Solids.trunks(trees, 0.1, 2.5)
	for lod in 3:
		_multi("Mangrove%d" % lod, _mangrove(lod, bark, mang_leaf), trees, 45.0, [0.0, 55.0, 190.0][lod], [55.0, 190.0, 3500.0][lod], lod < 2)
	# bụi trên bờ đê
	var shrub := _shrub_mesh()
	var bushes := []
	for q: Array in site.bushes:
		var p := _g(q)
		bushes.append(_spin(p, terrain.height_at(p.x, p.y) - 0.05, _rng.randf_range(0.9, 1.7)))
	_multi("DykeShrubs", shrub, bushes, 80.0, 0.0, 320.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)
	var beds := []
	_xf = _stand(_g(site.arch.c), Vector2(site.arch.d[0], -float(site.arch.d[1])), _y)
	for s: float in [-1.0, 1.0]:
		for k in 4:
			for m in 6:
				var at := _xf * Vector3(-9.0 + 6.0 * k - 1.6 + 0.64 * m, 0.5, s * 9.4 + 0.25 * (m % 2) - 0.12)
				beds.append(Transform3D(Basis(Vector3.UP, m * 1.3).scaled(Vector3.ONE * 0.62), at))
	_xf = Transform3D.IDENTITY
	_multi("ArchShrubs", shrub, beds, 60.0, 0.0, 200.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)
	# cây bóng mát: vị trí các tán trên ảnh vệ tinh
	var shade := []
	for q: Array in [[-14006.6, 9868.6, 0.9], [-14011.0, 9873.4, 0.8], [-13992.6, 9865.8, 0.7], [-13986.0, 9864.6, 0.95], [-13980.6, 9868.6, 0.8], [-13975.6, 9861.8, 0.85], [-13968.0, 9857.6, 0.8], [-13962.0, 9852.4, 0.75], [-13957.6, 9849.4, 0.7],
			[-13999.0, 9843.8, 0.6], [-13983.8, 9778.4, 0.95], [-13978.0, 9774.0, 0.9], [-13972.2, 9771.4, 0.7], [-13960.0, 9764.0, 0.85], [-13952.6, 9759.4, 0.7], [-13882.0, 9801.0, 0.8], [-13884.4, 9808.0, 0.85], [-13880.6, 9816.0, 0.9], [-13884.0, 9793.6, 0.8]]:
		var p := _g(q)
		shade.append(_spin(p, terrain.height_at(p.x, p.y) - 0.1, q[2]))
	Solids.trunks(shade, 0.26)
	for lod in 3:
		_multi("Shade%d" % lod, Vegetation._tree_mesh(lod, bark, leaf_mat, 0), shade, 60.0, [0.0, 70.0, 260.0][lod], [70.0, 260.0, 2600.0][lod])
	# đá hộc chân kè
	var rocks := []
	for q: Array in _walk(PackedVector2Array([Vector2(-14100, -9848), Vector2(-14084, -9839), Vector2(-14060, -9826), Vector2(-14040, -9816), Vector2(-14016, -9805), Vector2(-14000, -9796)]), 0.55):
		var p: Vector2 = q[0] + (q[1] as Vector2).orthogonal() * _rng.randf_range(-0.6, 5.0) * -1.0
		rocks.append(_spin(p, terrain.height_at(p.x, p.y) + 0.05, _rng.randf_range(0.5, 1.7)))
	for q: Array in _walk(_line(site.dyke), 0.9, 14.0):
		var o: Vector2 = (q[1] as Vector2).orthogonal()
		var p: Vector2 = q[0] + o * _rng.randf_range(2.6, 6.0) * (-1.0 if o.x > 0.0 else 1.0)
		if terrain.outpost_at(p.x, p.y) != null:
			rocks.append(_spin(p, terrain.height_at(p.x, p.y) + 0.05, _rng.randf_range(0.5, 1.5)))
	for q: Array in _walk(PackedVector2Array([Vector2(-14070, -9893), Vector2(-14060, -9896), Vector2(-14048, -9896), Vector2(-14034, -9886), Vector2(-14022, -9880)]), 0.5):
		var p: Vector2 = q[0] + Vector2(_rng.randf_range(-1.8, 1.8), _rng.randf_range(-1.8, 1.8))
		rocks.append(_spin(p, terrain.height_at(p.x, p.y) + 0.05, _rng.randf_range(0.5, 1.4)))
	var stone := Pbr.surface(Pbr.L_ROCK, 1.6, 0.9, 0.92)
	for k in 2:
		_multi("Rocks%d" % k, _rock_mesh(40 + k), rocks.filter(func(t: Transform3D) -> bool: return (int(t.origin.x * 10.0) & 1) == k), 60.0, 0.0, 380.0, false, PackedColorArray(), PackedColorArray(), stone)
	# dù, bàn ghế nhựa trước quán
	var umbrella := _proto(_canvas_umbrella)
	var plastic := Pbr.surface(Pbr.L_PLASTER, 3.0, 0.1, 0.55, true)
	var stool := _proto(func() -> void:
		for q: Vector2 in [Vector2(-0.13, -0.13), Vector2(0.13, -0.13), Vector2(-0.13, 0.13), Vector2(0.13, 0.13)]:
			_bar("_", Vector3(q.x * 1.25 - 0.02, 0, q.y * 1.25), Vector3(q.x * 1.25 + 0.02, 0, q.y * 1.25), 0.04, 0.4, Color.WHITE)
		_bar("_", Vector3(-0.17, 0.39, 0), Vector3(0.17, 0.39, 0), 0.34, 0.04, Color.WHITE))
	var tabletop := _proto(func() -> void:
		for q: Vector2 in [Vector2(-0.35, -0.25), Vector2(0.35, -0.25), Vector2(-0.35, 0.25), Vector2(0.35, 0.25)]:
			_bar("_", Vector3(q.x - 0.02, 0, q.y), Vector3(q.x + 0.02, 0, q.y), 0.04, 0.6, Color.WHITE)
		_bar("_", Vector3(-0.45, 0.6, 0), Vector3(0.45, 0.6, 0), 0.7, 0.04, Color.WHITE))
	var um := []
	var um_c := PackedColorArray()
	var stools := []
	var st_c := PackedColorArray()
	var tables := []
	var tb_c := PackedColorArray()
	for row: Array in [[[-14005.6, 9808.8], [-13957.0, 9793.0], 8], [[-13950.2, 9790.6], [-13926.6, 9773.0], 5]]:
		var L := _frame_line(row[0], row[1], [0.0, 1.0])
		var o := _u.orthogonal()
		if o.dot(_lane(50.0, 0.0) - _o) < 0.0:
			o = -o
		for k in int(row[2]):
			var c: Vector2 = _o + _u * (L * (k + 0.5) / float(row[2]) + _rng.randf_range(-0.7, 0.7)) + o * _rng.randf_range(3.0, 3.6)
			if k % 2 == 0:
				um.append(Transform3D(Basis(Vector3.UP, _rng.randf()), _v(c, _y + 0.12)))
				um_c.append([Color("2f8a5a"), Color("c8392e"), Color("2f6fb8"), Color("e6e2d4")][_rng.randi() % 4])
			tables.append(Transform3D(Basis(Vector3.UP, _u.angle() * -1.0), _v(c, _y + 0.12)))
			tb_c.append([Color("c8392e"), Color("2f6fb8")][k % 2])
			for m in 4:
				var a := TAU * m / 4.0 + 0.6
				stools.append(Transform3D(Basis(Vector3.UP, a), _v(c + Vector2.from_angle(a) * 0.85, _y + 0.12)))
				st_c.append([Color("c8392e"), Color("2f6fb8"), Color("d9b23a")][_rng.randi() % 3])
	_multi("Umbrellas", umbrella, um, 80.0, 0.0, 420.0, true, um_c, PackedColorArray(), plastic)
	_multi("Stools", stool, stools, 80.0, 0.0, 130.0, false, st_c, PackedColorArray(), plastic)
	_multi("PlasticTables", tabletop, tables, 80.0, 0.0, 180.0, false, tb_c, PackedColorArray(), plastic)
	# ô tô con: xếp hàng chờ phà, đỗ mép nam như ảnh vệ tinh
	var maker := StreetDetails.new()
	var cars := []
	var out := (LANE1 - LANE0).normalized()
	var put := func(p: Vector2, d: Vector2, col: Color, kind: int) -> void:
		cars.append([Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), _v(p, _y + 0.01)), col, kind])
	for k in 9:
		var at := 113.0 - 6.4 * k
		if k != 4:
			put.call(_lane(at, -0.7), out, Color("e8c22e") if k == 2 else maker._car_color(_rng), [0, 1, 1, 2, 0, 3, 4][_rng.randi() % 7])
	for k in 5:
		put.call(_lane(113.0 - 6.2 * k, 6.6), out, maker._car_color(_rng), [0, 1, 1, 2, 0, 3, 4][_rng.randi() % 7])
	put.call(_lane(66.0, 3.0), out, maker._car_color(_rng), 1)
	put.call(_lane(60.0, 3.0), out, Color("26b3b0"), 0)
	for q: Array in [[-14075.6, 9841.4], [-14071.4, 9839.4], [-14064.6, 9836.2], [-14060.2, 9834.0], [-14050.4, 9829.4], [-14047.2, 9827.8]]:
		put.call(_g(q), Vector2(0.42, -0.907), [Color("26b3b0"), Color("e8c22e"), Color("eeeeea")][cars.size() % 3] if cars.size() % 2 else maker._car_color(_rng), cars.size() % 3)
	put.call(Vector2(-13984.0, -9811.6), Vector2(0.94, 0.34), Color("eeeeea"), 1)
	put.call(Vector2(-13908.0, -9762.4), Vector2(-0.68, -0.73), Color("2a2a2c"), 1)
	var rd := _line(site.road)
	for q: Array in [[95.0, 2.1, 1.0], [180.0, -2.1, -1.0], [265.0, 2.1, 1.0]]:
		var w: Array = _walk(rd, 1000.0, q[0])[0]
		put.call(w[0] + Vector2(-w[1].y, w[1].x) * float(q[1]), w[1] * float(q[2]), maker._car_color(_rng), [0, 1, 1, 2, 0, 3, 4][_rng.randi() % 7])
	_cars_fine(cars, car_mat)
	maker.free()
	# xe máy: hàng riêng sát nhà chờ và trước quán
	var bikes: Array = []
	for r in 3:
		for k in 8:
			var p := _lane(118.0 - 2.3 * k, 10.0 + 1.0 * r)
			bikes.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.y) + _rng.randf_range(-0.12, 0.12)), _v(p, _y)))
	for k in 14:
		var p := Vector2(-14002.0, -9812.6).lerp(Vector2(-13975.0, -9802.6), k / 13.0)
		bikes.append(Transform3D(Basis(Vector3.UP, 0.35 + _rng.randf_range(-0.15, 0.15)), _v(p, _y + 0.12)))
	_bikes_fine(bikes, car_mat, "CaiViengBikes")
	_flags_all()


## Ô tô đỗ: bản kỹ của CarModels khi tới gần, bản gọn của thị trấn khi ở xa. Mỗi xe: [khung, màu, kiểu 0–4].
## `keep`: xe thuộc về công trình (xe trên phà, xe công an, xe cấp cứu), không phải xe mô hình đỗ ngoài đường.
func _cars_fine(cars: Array, mat: Material, keep := false) -> void:
	if not keep and not StreetDetails.MODELS:
		return
	var maker := StreetDetails.new()
	var body := StaticBody3D.new()
	body.name = "CarBody"
	add_child(body)
	for kind in 5:
		var at := []
		var paint := PackedColorArray()
		for c: Array in cars:
			if int(c[2]) != kind:
				continue
			at.append(c[0])
			paint.append(c[1])
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = CarModels.SIZE[kind]
			shape.shape = box
			shape.transform = (c[0] as Transform3D).translated_local(Vector3(0, box.size.y * 0.5, 0))
			body.add_child(shape)
		if at.is_empty():
			continue
		var fine := CarModels.mesh(kind)
		fine.surface_set_material(0, mat)
		_multi("Cars%d" % kind, fine, at, 60.0, 0.0, 400.0 if kind > 2 else 70.0, true, PackedColorArray(), paint)
		if kind < 3:
			var far := maker._car_mesh(kind, false)
			far.surface_set_material(0, mat)
			_multi("CarsFar%d" % kind, far, at, 90.0, 70.0, 700.0, false, PackedColorArray(), paint)
	maker.free()


func _bikes_fine(list: Array, mat: Material, name_: String, keep := false) -> void:
	var maker := StreetDetails.new()
	var paint := PackedColorArray()
	for i in list.size():
		paint.append(maker._bike_color(_rng))
	if not keep and not StreetDetails.MODELS:
		maker.free()
		return
	var fine := CarModels.scooter()
	fine.surface_set_material(0, mat)
	var far := maker._bike_mesh()
	far.surface_set_material(0, mat)
	_multi(name_, fine, list, 40.0, 0.0, 45.0, true, PackedColorArray(), paint)
	_multi(name_ + "Far", far, list, 60.0, 45.0, 200.0, false, PackedColorArray(), paint)
	maker.free()


## Cờ phướn đỏ dọc vỉa hè, cờ nước.
func _flags_all() -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	for q: Array in _walk(PackedVector2Array([Vector2(-13996.0, -9837.6), Vector2(-13957.0, -9814.6), Vector2(-13922.0, -9791.6)]), 9.0, 3.0):
		var p: Vector2 = q[0]
		_tube(_v(p, _y), _v(p, _y + 4.2), 0.035, 0.025, Color("d8dadb"), "trim", 6)
		var d: Vector2 = q[1]
		var prev := [_v(p, _y + 4.1), _v(p + d * 0.7, _y + 4.0)]
		for k in range(1, 6):
			var bend := _d3(d.orthogonal()) * 0.09 * sin(k * 1.3 + p.x)
			var nx := [_v(p, _y + 4.1 - 0.5 * k), _v(p + d * (0.7 - 0.08 * k), _y + 4.0 - 0.5 * k) + bend]
			_quad("plain", prev[0], prev[1], nx[1], nx[0], _d3(d.orthogonal()), Color("c9281f") if k % 2 else Color("d23227"))
			prev = nx
	_flag(Vector2(-14029.0, -9849.0), _y, 7.5, Vector2(0.8, 0.6), 1.8, Color("d0241c"), true)
	_flag(Vector2(-13999.4, -9842.6), _y, 7.5, Vector2(0.8, 0.6), 1.8, Color("d0241c"), true)
	_finish(_mats, "Flags", 700.0)


# ---------- người ----------

func _people() -> void:
	var adults := Crowd.ADULTS
	var put := func(p: Vector2, y: float, yaw: float, talk := false) -> void:
		Crowd.add(adults[_rng.randi() % adults.size()], PackedVector3Array([_v(p, y)]), yaw, talk, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	var stroll := func(a: Vector2, b: Vector2, y: float) -> void:
		Crowd.add(adults[_rng.randi() % adults.size()], PackedVector3Array([_v(a, y), _v(b, y)]), 0.0, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	_frame_line([-14060.3, 9877.1], [-14027.3, 9852.2], [0.6023, 0.7983])
	var f := _y + 0.15
	for q: Vector2 in [Vector2(8.6, 1.6), Vector2(31.5, 1.5), Vector2(36.0, 2.8), Vector2(38.0, 3.0), Vector2(14.0, 1.6)]:
		put.call(_p(q.x, q.y), f, _rng.randf() * TAU)
	stroll.call(_p(3.0, 1.5), _p(33.0, 1.5), f)
	stroll.call(_p(45.0, 4.0), _p(45.0, 22.0), _y + 0.03)
	Crowd.add_group(_v(_p(22.0, 1.4), f), 3, _rng)
	Crowd.add_group(_v(_lane(108.0, 12.6), _y), 2, _rng)
	Crowd.add_group(_v(Vector2(-13988.0, -9834.6), _y + 0.12), 3, _rng)
	Crowd.add_group(_v(Vector2(-13966.0, -9799.4), _y + 0.12), 2, _rng)
	Crowd.add_group(_v(Vector2(-14012.6, -9917.4), 0.42), 2, _rng)
	put.call(_lane(23.6, 0.9), _y, atan2(1.0, 0.5))
	put.call(Vector2(-13959.6, -9813.2), _y + 0.12, 3.0)
	put.call(Vector2(-13957.4, -9812.0), _y + 0.12, 3.0)
	stroll.call(Vector2(-13994.0, -9836.4), Vector2(-13930.0, -9796.6), _y + 0.12)
	stroll.call(Vector2(-13998.0, -9810.6), Vector2(-13960.0, -9797.6), _y + 0.12)
	stroll.call(Vector2(-13950.0, -9794.6), Vector2(-13930.0, -9780.0), _y + 0.12)
	stroll.call(_lane(82.0, -8.6), _lane(82.0, 7.2), _y)
	stroll.call(Vector2(-13999.0, -9888.4), Vector2(-14002.6, -9897.4), _y - 0.05)
	for k in 6:
		put.call(Vector2(-13998.0, -9808.2).lerp(Vector2(-13935.0, -9783.2), k / 5.0) + Vector2(0, -0.9), _y + 0.12, _rng.randf_range(2.4, 3.8), k % 2 == 0)


func _walk_list() -> void:
	var g := func(name_: String, pts: Array) -> void:
		var r := PackedVector3Array()
		for p: Vector2 in pts:
			r.append(_v(p, terrain.height_at(p.x, p.y)))
		walk_paths.append([name_, r])
	g.call("Cái Viềng: từ đường vào sân tới dốc phà", [Vector2(-13870.0, -9716.0), Vector2(-13911.0, -9769.0), Vector2(-13929.0, -9787.0), _lane(12.0, -3.6), _lane(34.0, -4.0), _lane(110.0, -5.0), _lane(132.0, -5.0)])
	_ramp_frame()
	g.call("Cái Viềng: dọc dốc phà", [_p(20.0, 0.5), _p(20.0, 24.0)])
	g.call("Cái Viềng: vỉa hè bắc", [Vector2(-13935.0, -9799.8), Vector2(-13952.0, -9810.6), Vector2(-13994.0, -9836.2)])
	g.call("Cái Viềng: vỉa hè nam", [Vector2(-14000.0, -9811.4), Vector2(-13972.0, -9800.4)])
	_frame_line([-14060.3, 9877.1], [-14027.3, 9852.2], [0.6023, 0.7983])
	g.call("Cái Viềng: vào nhà chờ", [_p(8.8, -4.0), _p(8.8, 1.4), _p(32.4, 1.6), _p(32.4, -4.0)])
	g.call("Cái Viềng: qua lối tàu cao tốc", [_p(45.2, 1.5), _p(45.2, 20.0)])
	walk_paths.append(["Cái Viềng: ra cầu tàu", PackedVector3Array([Vector3(-13997.2, _y, -9882.6), Vector3(-13998.0, _y, -9885.6), Vector3(-14000.6, _y - 0.05, -9892.0), Vector3(-14003.3, _y - 0.05, -9899.2), Vector3(-14008.0, 0.46, -9907.9), Vector3(-14011.0, 0.42, -9913.8)])])
	g.call("Cái Viềng: qua cổng chào", [_g(site.arch.c) + Vector2(-13.0, -22.0), _g(site.arch.c) + Vector2(11.0, 18.6)])
