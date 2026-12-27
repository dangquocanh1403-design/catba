class_name ParkKit
extends CaiVieng
## Phần chung của Vườn quốc gia Cát Bà: vật liệu, khung nhà, bậc, lan can, biển, cây trồng. Các phần dựng: park_centre.gd (khu cổng),
## park_houses.gd (nhà), park_trail.gd (đường mòn, tháp, đỉnh), park_forest.gd (cây, đá), park_cave.gd (động Trung Trang).

const YELLOW := Color("ead9a0") # tường vàng nhạt nhà chính
const WHITE_TRIM := Color("f3f1e8")
const SLATE := Color("5a5d60")
const TEAL := Color("6f9488")
const RUST_ROOF := Color("7c4636")
const RAIL_RED := Color("b2472c") # lan can sơn đỏ cam
const SIGN_GREEN := Color("1f6a3a")
const BARK_BROWN := Color("5a4330")

var ground: ParkGround
var leaf_mat: Material
var noise: Texture2D
var bushes: Array = [] # Transform3D: bụi cây trồng, gom chung một MultiMesh
var hedge_boxes: Array = []


func ready_kit(from: ParkGround, leaves: Material, noise_tex: Texture2D) -> void:
	ground = from
	site = from.info
	leaf_mat = leaves
	noise = noise_tex
	_rng.seed = 1986
	_mats = kit_materials(noise_tex)
	night_mats = [_mats.bulb]
	_o = Vector2.ZERO
	_u = Vector2.RIGHT
	_n = Vector2(0, 1)


static func kit_materials(noise_tex: Texture2D) -> Dictionary:
	var m := materials(noise_tex)
	m.court = Pbr.surface(6.0, 1.5, 0.9, 0.86) # gạch tự chèn
	m.fan = Pbr.surface(7.0, 1.9, 0.85, 0.85)
	m.granite = Pbr.surface(7.0, 2.0, 0.8, 0.45)
	m.brick = Pbr.surface(15.0, 1.1, 0.8, 0.88)
	m.roof = Pbr.surface(Pbr.L_ROOF, 2.6, 0.9, 0.82, true)
	m.soil = Pbr.surface(4.0, 2.4, 1.0, 0.95)
	m.leafy = Pbr.surface(Pbr.L_FOLIAGE, 1.1, 1.0, 0.85)
	m.thatch = Pbr.surface(Pbr.L_FOLIAGE, 0.8, 0.8, 0.95, true)
	var rock := ShaderMaterial.new()
	rock.shader = Pbr.shader("limestone")
	rock.set_shader_parameter("noise_tex", noise_tex)
	m.rock = rock
	return m


## Dựng một nhóm; `reach` là tầm nhìn xa nhất, `fine` là tầm của chi tiết nhỏ (gờ, song, chữ).
func _group(prefix: String, make: Callable, reach: float, fine := 260.0) -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	make.call()
	_xf = Transform3D.IDENTITY
	_finish(_mats, prefix, reach, ["asphalt", "slab", "tile", "paint", "bulb", "glass", "court", "fan", "soil"])
	for c in get_children():
		if c is MeshInstance3D and str(c.name).begins_with(prefix + "_"):
			var k := str(c.name).trim_prefix(prefix + "_")
			if k in ["trim", "steel", "glass", "bulb"]:
				c.visibility_range_end = fine


func _h(p: Vector2) -> float:
	return ground.height(p.x, p.y)


## Khung nhà: gốc giữa chân mặt tiền, x sang phải khi đứng trước nhìn vào, z hướng ra phía người xem.
func _at_house(id: String) -> Dictionary:
	var h: Dictionary = site.houses[id]
	_xf = _stand(_g(h.c), Vector2(h.u[0], -float(h.u[1])), float(h.y))
	return h


## Khung đứng tại điểm Godot p, mặt quay về hướng `face` (Godot x, z).
func _facing(p: Vector2, face: Vector2, y := NAN) -> void:
	var z := Vector3(face.x, 0, face.y).normalized()
	_xf = Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, _h(p) if is_nan(y) else y, p.y))


## Tường có ô trống: [x0, x1, y0, y1] từng ô. Mặt phẳng z, từ xa tới xb, cao ya..yb; pháp tuyến theo dấu `s`.
func _holed(mat: String, xa: float, xb: float, ya: float, yb: float, z: float, s: float, gaps: Array, col: Color, solid := true) -> void:
	var xs := [xa, xb]
	var ys := [ya, yb]
	for g: Array in gaps:
		for v: float in [g[0], g[1]]:
			if v > xa and v < xb and not xs.has(v):
				xs.append(v)
		for v: float in [g[2], g[3]]:
			if v > ya and v < yb and not ys.has(v):
				ys.append(v)
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		var run := -1
		for j in ys.size():
			var open := true
			if j < ys.size() - 1:
				open = false
				var m := Vector2((xs[i] + xs[i + 1]) * 0.5, (ys[j] + ys[j + 1]) * 0.5)
				for g: Array in gaps:
					if m.x > g[0] and m.x < g[1] and m.y > g[2] and m.y < g[3]:
						open = true
			if open and run >= 0:
				var a := Vector3(xs[i], ys[run], z)
				var b := Vector3(xs[i + 1], ys[j], z)
				_quad(mat, a, Vector3(b.x, a.y, z), b, Vector3(a.x, b.y, z), Vector3(0, 0, s), col)
				if solid:
					_solid(a, Vector3(b.x, a.y, z), b, Vector3(a.x, b.y, z))
				run = -1
			elif not open and run < 0:
				run = j


## Cửa sổ trong khung nhà: tấm lùi vào tường, khung, thanh chia, bệ.
func _pane(x: float, y: float, w: float, h: float, z: float, s: float, cols := 2, frame := Color("6b4a35"), glass := Color("33434a"), sill := true) -> void:
	_box3("trim", Vector3(x - w * 0.5, y, z - 0.05), Vector3(x + w * 0.5, y + h, z + 0.05), frame)
	var pw := w / cols
	for k in cols:
		var a := x - w * 0.5 + pw * k + 0.06
		var b := a + pw - 0.12
		var zz := z + 0.056 * s
		_quad("glass", Vector3(a, y + 0.07, zz), Vector3(b, y + 0.07, zz), Vector3(b, y + h * 0.68, zz), Vector3(a, y + h * 0.68, zz), Vector3(0, 0, s), glass)
		_quad("glass", Vector3(a, y + h * 0.73, zz), Vector3(b, y + h * 0.73, zz), Vector3(b, y + h - 0.07, zz), Vector3(a, y + h - 0.07, zz), Vector3(0, 0, s), glass)
	if sill:
		_box3("trim", Vector3(x - w * 0.5 - 0.1, y - 0.1, z - 0.02 if s > 0 else z - 0.16), Vector3(x + w * 0.5 + 0.1, y, z + 0.16 if s > 0 else z + 0.02), WHITE_TRIM)


## Mái bốn dốc quanh tâm (x, z), có mép chìa, diềm và mặt dưới.
func _hip_roof(mat: String, x0: float, x1: float, z0: float, z1: float, y: float, rise: float, col: Color, under := Color("d8d2c2")) -> void:
	var w := x1 - x0
	var d := z1 - z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var r := Vector3(maxf(w - d, 0.0) * 0.5, 0, maxf(d - w, 0.0) * 0.5)
	var t0 := Vector3(cx, y + rise, cz) - r
	var t1 := Vector3(cx, y + rise, cz) + r
	var half := minf(w, d) * 0.5
	var c := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var up := func(n: Vector3) -> Vector3: return (n * rise + Vector3.UP * half).normalized()
	if w >= d:
		_quad(mat, c[3], c[2], t1, t0, up.call(Vector3.BACK), col)
		_quad(mat, c[1], c[0], t0, t1, up.call(Vector3.FORWARD), col.darkened(0.04))
		_tri(mat, c[2], c[1], t1, up.call(Vector3.RIGHT), col.darkened(0.02))
		_tri(mat, c[0], c[3], t0, up.call(Vector3.LEFT), col.darkened(0.02))
	else:
		_quad(mat, c[2], c[1], t0, t1, up.call(Vector3.RIGHT), col)
		_quad(mat, c[0], c[3], t1, t0, up.call(Vector3.LEFT), col.darkened(0.04))
		_tri(mat, c[3], c[2], t1, up.call(Vector3.BACK), col.darkened(0.02))
		_tri(mat, c[1], c[0], t0, up.call(Vector3.FORWARD), col.darkened(0.02))
	for q: Array in [[t0, t1], [c[0], t0], [c[1], t1 if w >= d else t0], [c[2], t1], [c[3], t0 if w >= d else t1]]:
		if (q[0] as Vector3).distance_to(q[1]) > 0.05:
			_rod3("trim", q[0], q[1], 0.16, col.darkened(0.18))
	for i in 4:
		var a: Vector3 = c[i]
		var b: Vector3 = c[(i + 1) % 4]
		var n := ((a + b) * 0.5 - Vector3(cx, y, cz)).normalized()
		_quad("plain", a - Vector3.UP * 0.2, b - Vector3.UP * 0.2, b, a, n, col.darkened(0.3))
	_quad("plain", c[0] - Vector3.UP * 0.2, c[1] - Vector3.UP * 0.2, c[2] - Vector3.UP * 0.2, c[3] - Vector3.UP * 0.2, Vector3.DOWN, under)


## Mái hai dốc, sống mái dọc trục x; đầu hồi xây kín bằng `gable`.
func _gable_roof(mat: String, x0: float, x1: float, z0: float, z1: float, y: float, rise: float, col: Color, gable: Color, inset := 0.45) -> void:
	var cz := (z0 + z1) * 0.5
	var half := (z1 - z0) * 0.5
	for s: float in [-1.0, 1.0]:
		var e := z1 if s > 0 else z0
		_quad(mat, Vector3(x0, y, e), Vector3(x1, y, e), Vector3(x1, y + rise, cz), Vector3(x0, y + rise, cz), Vector3(0, half, s * rise).normalized(), col)
		_quad("plain", Vector3(x0, y - 0.1, e), Vector3(x1, y - 0.1, e), Vector3(x1, y + rise - 0.1, cz), Vector3(x0, y + rise - 0.1, cz), Vector3(0, -half, -s * rise).normalized(), Color("b9ad98"))
		_box3("trim", Vector3(x0, y - 0.16, e - 0.03), Vector3(x1, y + 0.02, e + 0.03), col.darkened(0.3))
	for s: float in [-1.0, 1.0]:
		var x := x1 - inset if s > 0 else x0 + inset
		_tri("wall", Vector3(x, y - 0.05, z0 + 0.2), Vector3(x, y - 0.05, z1 - 0.2), Vector3(x, y + rise - 0.12, cz), Vector3(s, 0, 0), gable)
	_rod3("trim", Vector3(x0, y + rise, cz), Vector3(x1, y + rise, cz), 0.2, col.darkened(0.15))


## Thanh vuông giữa hai điểm bất kỳ.
func _rod3(mat: String, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var d := (b - a).normalized()
	var n := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized() * w * 0.5
	var u := d.cross(n).normalized() * w * 0.5
	for k in 4:
		var p: Vector3 = [n + u, u - n, -n - u, n - u][k]
		var q: Vector3 = [u - n, -n - u, n - u, n + u][k]
		_quad(mat, a + p, a + q, b + q, b + p, (p + q).normalized(), col)


## Khối trụ tròn xoay theo trục đứng: `prof` = [[bán kính, cao], ...]; `paint`: hàm màu (góc 0..1, cao) hoặc null.
func _turned(mat: String, c: Vector3, prof: Array, sides: int, col: Color, paint: Variant = null) -> void:
	for i in prof.size() - 1:
		var r0: float = prof[i][0]
		var y0: float = prof[i][1]
		var r1: float = prof[i + 1][0]
		var y1: float = prof[i + 1][1]
		for k in sides:
			var a := TAU * k / sides
			var b := TAU * (k + 1) / sides
			var u := Vector3(cos(a), 0, sin(a))
			var v := Vector3(cos(b), 0, sin(b))
			var n := ((u + v) * 0.5 * (y1 - y0) + Vector3.UP * (r0 - r1)).normalized()
			if y1 == y0:
				n = Vector3.UP if r0 > r1 else Vector3.DOWN
			var cc: Color = col if paint == null else (paint as Callable).call((k + 0.5) / sides, (y0 + y1) * 0.5)
			if r1 < 0.001:
				_tri(mat, c + u * r0 + Vector3.UP * y0, c + v * r0 + Vector3.UP * y0, c + Vector3.UP * y1, n, cc)
			elif r0 < 0.001:
				_tri(mat, c + Vector3.UP * y0, c + v * r1 + Vector3.UP * y1, c + u * r1 + Vector3.UP * y1, n, cc)
			else:
				_quad(mat, c + u * r0 + Vector3.UP * y0, c + v * r0 + Vector3.UP * y0, c + v * r1 + Vector3.UP * y1, c + u * r1 + Vector3.UP * y1, n, cc)


func _post_hit(c: Vector3, r: float, h: float) -> void:
	_solid(c + Vector3(-r, 0, 0), c + Vector3(r, 0, 0), c + Vector3(r, h, 0), c + Vector3(-r, h, 0))
	_solid(c + Vector3(0, 0, -r), c + Vector3(0, 0, r), c + Vector3(0, h, r), c + Vector3(0, h, -r))


func _bush(p: Vector3, k: float) -> void:
	bushes.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(k, k * _rng.randf_range(0.85, 1.15), k)), p))


func _finish_bushes(name_: String) -> void:
	if not bushes.is_empty():
		_multi(name_, _shrub_mesh(), bushes, 60.0, 0.0, 170.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)


## Cau vua: thân xám trơn phình nhẹ, bẹ xanh, tán lá lông chim cong. Cao chừng 11 m ở cỡ 1. `fine`: bản gần.
func _royal_palm(fine: bool) -> Mesh:
	var grey := Color("a9a59a")
	_xf = Transform3D.IDENTITY
	return _proto(func() -> void:
		_turned("_", Vector3.ZERO, [[0.34, 0.0], [0.29, 0.5], [0.24, 2.2], [0.255, 4.6], [0.235, 6.6], [0.19, 8.2]], 12 if fine else 7, grey, func(_a: float, y: float) -> Color: return Color("e6e3da") if y < 1.0 else grey.darkened(0.10 * absf(sin(y * 2.3))))
		_turned("_", Vector3.ZERO, [[0.21, 8.15], [0.23, 8.4], [0.17, 9.2], [0.10, 9.7]], 10 if fine else 6, Color("6f9a4c"))
		for k in 6: # bẹ khô rủ
			var o := Vector3(cos(k * 1.05), 0, sin(k * 1.05))
			_quad("_", o * 0.24 + Vector3(0, 8.2, 0), o * 0.24 + Vector3(0, 8.2, 0) + o.cross(Vector3.UP) * 0.12, o * 0.5 + Vector3(0, 7.5, 0) + o.cross(Vector3.UP) * 0.06, o * 0.46 + Vector3(0, 7.5, 0), (o + Vector3.UP * 0.3).normalized(), Color("9a8a55"))
		var n := 15 if fine else 11
		var seg := 9 if fine else 5
		for k in n:
			var a := TAU * k / n + 0.3 * (k % 3)
			var o := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-o.z, 0, o.x)
			var rise := [1.25, 0.72, 0.25][k % 3] as float
			var at := func(t: float) -> Vector3: return Vector3(0, 9.5, 0) + o * 3.5 * t * (1.0 - 0.10 * rise * t) + Vector3.UP * (rise * 2.1 * t - (1.5 + 0.9 * (1.25 - rise)) * t * t * 1.35)
			for m in seg:
				var t0 := float(m) / seg
				var t1 := float(m + 1) / seg
				var p: Vector3 = at.call(t0)
				var q: Vector3 = at.call(t1)
				var w0 := 0.62 * sin(PI * clampf(t0 * 0.92 + 0.08, 0.0, 1.0)) + 0.05
				var w1 := 0.62 * sin(PI * clampf(t1 * 0.92 + 0.08, 0.0, 1.0)) + 0.02
				var col := Color("4f7a35").lerp(Color("6f9440"), 0.5 * float(k % 2) + 0.2 * t0)
				for s: float in [-1.0, 1.0]:
					var drop := Vector3.DOWN * 0.42
					if fine: # lá chét xẻ khe
						for h in 3:
							var f0 := h / 3.0
							var f1 := f0 + 0.24
							var b0 := p.lerp(q, f0)
							var b1 := p.lerp(q, f1)
							var ww := lerpf(w0, w1, f0)
							var tip := b1 + side * s * ww + drop * ww + (q - p).normalized() * 0.22
							for g: float in [-1.0, 1.0]:
								_tri("_", b0, b1, tip, (Vector3.UP * g + side * s * 0.5).normalized(), col.darkened(0.12 * (h % 2) + (0.16 if g < 0.0 else 0.0)))
					else:
						for g: float in [-1.0, 1.0]:
							_quad("_", p, q, q + side * s * w1 + drop * w1, p + side * s * w0 + drop * w0, (Vector3.UP * g + side * s * 0.5).normalized(), col.darkened(0.16 if g < 0.0 else 0.0)))


## Đèn điểm ấm dưới mái hoặc trên cột, bật theo giờ cùng đèn đường.
func _light(p: Vector3, reach := 11.0, col := Color("ffdca6")) -> void:
	var l := OmniLight3D.new()
	l.position = _xf * p
	l.light_color = col
	l.omni_range = reach
	l.omni_attenuation = 0.9
	_register(l)


## Biển hai chân: khung, nền, chữ từng dòng [chữ, cao, màu]. Đứng trong khung hiện tại, giữa chân là gốc.
func _board2(w: float, y0: float, h: float, face: Color, post: Color, lines: Array, z := 0.0, back := Color.TRANSPARENT) -> void:
	for s: float in [-1.0, 1.0]:
		_box3("trim", Vector3(s * (w * 0.5 - 0.06) - 0.045, -0.15, z - 0.045), Vector3(s * (w * 0.5 - 0.06) + 0.045, y0 + h + 0.06, z + 0.045), post)
	_box3("trim", Vector3(-w * 0.5, y0, z + 0.05), Vector3(w * 0.5, y0 + h, z + 0.09), post.darkened(0.1) if back.a == 0.0 else back)
	_quad("plain", Vector3(-w * 0.5 + 0.05, y0 + 0.05, z + 0.095), Vector3(w * 0.5 - 0.05, y0 + 0.05, z + 0.095), Vector3(w * 0.5 - 0.05, y0 + h - 0.05, z + 0.095), Vector3(-w * 0.5 + 0.05, y0 + h - 0.05, z + 0.095), Vector3.BACK, face)
	_solid(Vector3(-w * 0.5, 0, z), Vector3(w * 0.5, 0, z), Vector3(w * 0.5, y0 + h, z), Vector3(-w * 0.5, y0 + h, z))
	var total := 0.0
	for l: Array in lines:
		total += float(l[1]) * 1.45
	var y := y0 + h * 0.5 + total * 0.5
	for l: Array in lines:
		y -= float(l[1]) * 0.725
		if str(l[0]) != "":
			_label(str(l[0]), Vector3(0, y, z + 0.11), Vector3.BACK, float(l[1]), w - 0.22, l[2], 45.0 if float(l[1]) < 0.2 else 110.0, 6 if float(l[1]) > 0.16 else 0)
		y -= float(l[1]) * 0.725


## Khối bầu dục trơn (thân thú, đá cuội): tâm và bán kính trong khung `at`.
func _blob(mat: String, at: Transform3D, r: Vector3, col: Color, sides := 9, rings := 6, under := Color.TRANSPARENT) -> void:
	var pt := func(i: int, k: int) -> Vector3:
		var phi := PI * i / rings
		var a := TAU * k / sides
		return Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
	for i in rings:
		for k in sides:
			var a: Vector3 = pt.call(i, k)
			var b: Vector3 = pt.call(i, k + 1)
			var c: Vector3 = pt.call(i + 1, k + 1)
			var d: Vector3 = pt.call(i + 1, k)
			var m := (a + b + c + d) * 0.25
			var n := (at.basis * (m / r)).normalized()
			var cc := under if under.a > 0.0 and m.y < -0.35 else col
			if i == 0:
				_tri(mat, at * (a * r), at * (c * r), at * (d * r), n, cc)
			elif i == rings - 1:
				_tri(mat, at * (a * r), at * (b * r), at * (c * r), n, cc)
			else:
				_quad(mat, at * (a * r), at * (b * r), at * (c * r), at * (d * r), n, cc)


## Hươu: nhìn về +z, đứng tại gốc khung `at`. `bow`: cúi ăn cỏ.
func _deer(at: Transform3D, stag: bool, bow := false, coat := Color("a8703d")) -> void:
	var keep := _xf
	_xf = keep * at
	var belly := coat.lightened(0.45)
	_blob("plain", Transform3D(Basis.IDENTITY, Vector3(0, 0.80, 0)), Vector3(0.19, 0.22, 0.46), coat, 10, 7, belly)
	_blob("plain", Transform3D(Basis.IDENTITY, Vector3(0, 0.84, -0.30)), Vector3(0.18, 0.21, 0.22), coat)
	_blob("plain", Transform3D(Basis.IDENTITY, Vector3(0, 0.80, 0.30)), Vector3(0.16, 0.22, 0.20), coat, 9, 6, belly)
	var head := Vector3(0, 0.34, 0.86) if bow else Vector3(0, 1.36, 0.66)
	_tube(Vector3(0, 0.86, 0.36), head + Vector3(0, 0.02, -0.08), 0.12, 0.065, coat, "plain", 8, false)
	_blob("plain", Transform3D(Basis(Vector3.RIGHT, 0.9 if bow else 0.25), head), Vector3(0.068, 0.075, 0.12), coat)
	_tube(head + Vector3(0, -0.02, 0.06), head + (Vector3(0, -0.15, 0.10) if bow else Vector3(0, -0.07, 0.19)), 0.052, 0.034, coat.darkened(0.15), "plain", 7)
	for s: float in [-1.0, 1.0]:
		_tri("plain", head + Vector3(s * 0.04, 0.05, -0.03), head + Vector3(s * 0.06, 0.02, 0.0), head + Vector3(s * 0.19, 0.12, -0.05), Vector3(0, 0, 1), belly.darkened(0.1))
		_tri("plain", head + Vector3(s * 0.04, 0.05, -0.03), head + Vector3(s * 0.06, 0.02, 0.0), head + Vector3(s * 0.19, 0.12, -0.05), Vector3(0, 0, -1), coat)
		for z: float in [-0.34, 0.30]:
			var hip := Vector3(s * 0.10, 0.74, z)
			var knee := Vector3(s * 0.10, 0.40, z + (0.05 if z > 0 else -0.05))
			_tube(hip, knee, 0.062, 0.036, coat, "plain", 6, false)
			_tube(knee, Vector3(s * 0.10, 0.05, z), 0.034, 0.024, coat.darkened(0.12), "plain", 6, false)
			_tube(Vector3(s * 0.10, 0.06, z), Vector3(s * 0.10, 0.0, z + 0.015), 0.03, 0.034, Color("2a2320"), "plain", 6, false)
		if stag:
			var b := head + Vector3(s * 0.035, 0.07, -0.02)
			var m := b + (Vector3(s * 0.16, 0.10, -0.26) if bow else Vector3(s * 0.15, 0.28, -0.10))
			var t := m + (Vector3(s * 0.02, 0.16, -0.12) if bow else Vector3(s * 0.02, 0.24, 0.08))
			for q: Array in [[b, m], [m, t], [b.lerp(m, 0.35), b.lerp(m, 0.35) + Vector3(s * 0.02, 0.12, 0.12)], [m, m + Vector3(s * 0.12, 0.13, 0.02)]]:
				_rod3("plain", q[0], q[1], 0.026, Color("6d5338"))
	for k in 16: # đốm trắng trên lưng hươu sao
		var a := k * 2.4
		var z := -0.36 + 0.045 * k
		var x := 0.12 * sin(a)
		var y := 0.80 + 0.22 * sqrt(maxf(1.0 - pow(x / 0.19, 2.0) - pow(z / 0.46, 2.0), 0.0))
		_blob("plain", Transform3D(Basis.IDENTITY, Vector3(x, y, z)), Vector3(0.018, 0.012, 0.022), Color("e6d9bd"), 5, 3)
	_blob("plain", Transform3D(Basis.IDENTITY, Vector3(0, 0.90, -0.50)), Vector3(0.03, 0.08, 0.035), belly)
	_solid(Vector3(0, 0, -0.5), Vector3(0, 0, 0.6), Vector3(0, 1.2, 0.6), Vector3(0, 1.2, -0.5))
	_xf = keep


## Voọc Cát Bà ngồi: thân sẫm, đầu vai vàng, đuôi dài thả xuống. Cao chừng 0,5 m.
func _langur(at: Transform3D, coat := Color("3a322d"), gold := Color("d9ab55")) -> void:
	var keep := _xf
	_xf = keep * at
	_blob("plain", Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, 0.22, 0)), Vector3(0.11, 0.21, 0.11), coat)
	_blob("plain", Transform3D(Basis.IDENTITY, Vector3(0, 0.40, 0.02)), Vector3(0.095, 0.08, 0.085), gold)
	_blob("plain", Transform3D(Basis.IDENTITY, Vector3(0, 0.53, 0.04)), Vector3(0.075, 0.085, 0.075), gold.lightened(0.12))
	_blob("plain", Transform3D(Basis.IDENTITY, Vector3(0, 0.515, 0.095)), Vector3(0.042, 0.05, 0.03), Color("2b2421"))
	_tube(Vector3(0, 0.58, 0.03), Vector3(0, 0.67, 0.01), 0.04, 0.006, gold.lightened(0.12), "plain", 6)
	for s: float in [-1.0, 1.0]:
		_tube(Vector3(s * 0.09, 0.38, 0.03), Vector3(s * 0.13, 0.20, 0.14), 0.03, 0.022, coat, "plain", 6)
		_tube(Vector3(s * 0.13, 0.20, 0.14), Vector3(s * 0.07, 0.10, 0.20), 0.022, 0.018, coat, "plain", 6)
		_tube(Vector3(s * 0.07, 0.08, 0.02), Vector3(s * 0.14, 0.20, 0.13), 0.045, 0.032, coat, "plain", 6)
		_tube(Vector3(s * 0.14, 0.20, 0.13), Vector3(s * 0.12, 0.01, 0.16), 0.03, 0.02, coat, "plain", 6)
	_tube(Vector3(0, 0.06, -0.09), Vector3(0.02, -0.18, -0.16), 0.022, 0.018, coat, "plain", 6)
	_tube(Vector3(0.02, -0.18, -0.16), Vector3(0.0, -0.55, -0.14), 0.018, 0.014, coat.lightened(0.1), "plain", 6)
	_xf = keep
