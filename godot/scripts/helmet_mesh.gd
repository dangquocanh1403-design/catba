class_name HelmetMesh
extends RefCounted
## Mũ bảo hiểm nửa đầu kiểu phổ biến ở Việt Nam: vỏ nhựa bóng có hai gân dọc, lưỡi trai đen ôm từ thái dương, nút tròn hai bên,
## lỗ thông gió, lót lưới, má da hai nhánh viền chỉ, quai cài dưới cằm với khóa bấm nhanh nút đỏ. Gốc ở tâm mũ, mặt nhìn về +Z, đơn vị mét.
## Kích thước: SafetyGear.ROUND. Nguồn ảnh tham khảo: vehicles/NGUON.md.

const COLS := 64
const ROWS := 18
const LEATHER := Color(0.36, 0.23, 0.13)
const STITCH := Color(0.62, 0.36, 0.16)
const BLACK := Color(0.045, 0.045, 0.05)
const METAL := Color(0.62, 0.57, 0.42)

static var _trim: StandardMaterial3D


static func trim() -> StandardMaterial3D:
	if _trim == null:
		_trim = StandardMaterial3D.new()
		_trim.vertex_color_use_as_albedo = true
		_trim.vertex_color_is_srgb = true
		_trim.roughness = 0.62
		_trim.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _trim


## Mép vỏ: trước trán cao, sau thái dương lượn xuống che tai, sau gáy thấp nhất. `a`: góc từ trước mặt (rad).
static func _rim(a: float) -> float:
	var b := absf(wrapf(a, -PI, PI))
	return lerpf(0.010, -0.056, smoothstep(0.90, 1.38, b)) - 0.018 * smoothstep(1.7, 2.7, b)


## Điểm trên vỏ ở góc `a`, cao `y` so với tâm; `grow`: phồng thêm (m).
static func _skin(a: float, y: float, grow := 0.0) -> Vector3:
	var r := SafetyGear.ROUND + Vector3.ONE * grow
	var k := clampf(y / r.y, -1.0, 1.0)
	var c := sqrt(1.0 - k * k) if k > 0.0 else 1.0 - 0.32 * k * k # dưới đường ngang tai vỏ gần như thẳng đứng
	return Vector3(sin(a) * c * r.x, k * r.y, cos(a) * c * r.z)


static func _shell(i: int, j: int, grow: float) -> Vector3:
	var a := TAU * j / COLS
	var low := asin(_rim(a) / SafetyGear.ROUND.y)
	var e := lerpf(low, PI * 0.5, float(i) / ROWS)
	var p := _skin(a, sin(e) * SafetyGear.ROUND.y, 0.0)
	var n := (p / (SafetyGear.ROUND * SafetyGear.ROUND)).normalized()
	if grow >= 0.0: # hai gân nổi chạy từ trán ra sau
		var d := absf(p.x) - (0.040 - 0.012 * p.z / SafetyGear.ROUND.z)
		p += n * 0.0032 * exp(-d * d / 0.00007) * smoothstep(0.03, 0.075, p.y)
	return p + n * grow


static func build(c: Color) -> ArrayMesh:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = c
	paint.roughness = 0.24
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.7
	paint.clearcoat_roughness = 0.07
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var out := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_dome(st, 0.0, Color.WHITE, 1.0)
	st.set_material(paint)
	st.commit(out)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_dome(st, -0.013, Color(0.20, 0.13, 0.08), -1.0) # lót lưới
	for j in COLS: # bề dày vỏ và xốp ở miệng mũ, nẹp cao su
		var p := [_shell(0, j, 0.001), _shell(0, j + 1, 0.001), _shell(0, j + 1, -0.013), _shell(0, j, -0.013)]
		_quad(st, p, [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], BLACK)
	var ring := []
	for j in COLS + 1:
		ring.append(_shell(0, j, 0.0))
	_tube(st, ring, 0.0036, BLACK, true)
	_peak(st)
	for s: float in [-1.0, 1.0]:
		_button(st, s * 1.42, -0.012, 0.0135, 0.0065, true)
		_button(st, s * 0.46, 0.055, 0.0075, 0.0012, false)
		_button(st, s * 2.62, 0.030, 0.0065, 0.0012, false)
		_button(st, s * 2.10, -0.046, 0.0045, 0.0020, false)
		_strap(st, s)
	st.set_material(trim())
	st.commit(out)
	return out


static func _dome(st: SurfaceTool, grow: float, c: Color, side: float) -> void:
	var pts := []
	for i in ROWS + 1:
		var row := []
		for j in COLS + 1:
			row.append(_shell(i, j % COLS, grow))
		pts.append(row)
	for i in ROWS:
		for j in COLS:
			var p := []
			var n := []
			for e: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i + 1, j)]:
				p.append(pts[e.x][e.y])
				var du: Vector3 = pts[e.x][(e.y + 1) % COLS] - pts[e.x][(e.y - 1 + COLS) % COLS]
				var dv: Vector3 = pts[mini(e.x + 1, ROWS)][e.y] - pts[maxi(e.x - 1, 0)][e.y]
				var q := du.cross(dv)
				n.append((q.normalized() if e.x < ROWS and q.length() > 1e-9 else Vector3.UP) * side)
			_quad(st, p, n, c)


## Lưỡi trai đen: ôm sát vỏ ở hai thái dương, nhô dần ra trước trán.
static func _peak(st: SurfaceTool) -> void:
	const SPAN := 1.30
	const STEPS := 34
	var rows := []
	for j in STEPS + 1:
		var a := lerpf(-SPAN, SPAN, float(j) / STEPS)
		var full := pow(cos(a / SPAN * PI * 0.5), 1.15) # 1 ở giữa, 0 ở hai đầu
		var y := _rim(a) + 0.002
		var tall := 0.024 * lerpf(0.55, 1.0, full)
		var out := Vector3(sin(a), 0, cos(a) * 1.05).normalized()
		var row := []
		for e: Array in [[0.0008, tall, 0.0], [0.0030, tall - 0.002, 0.0], [0.0034, 0.006, 0.0], [0.004, 0.001, 0.40], [0.004, -0.007, 1.0], [0.004, -0.0095, 1.0], [0.0025, -0.003, 0.35], [-0.001, -0.001, 0.0]]:
			row.append(_skin(a, y + float(e[1]) if e[1] > 0.0 else y, e[0]) + out * SafetyGear.PEAK * float(e[2]) * full + (Vector3.UP * float(e[1]) * full if e[1] <= 0.0 else Vector3.ZERO))
		rows.append(row)
	for j in STEPS:
		for k in 7:
			var p := [rows[j][k], rows[j][k + 1], rows[j + 1][k + 1], rows[j + 1][k]]
			var n: Vector3 = ((p[1] - p[0]) as Vector3).cross(p[3] - p[0]).normalized()
			if n.length() < 0.5:
				n = ((p[2] - p[0]) as Vector3).cross(p[3] - p[0]).normalized()
			var smooth := []
			for m: int in [j, j, j + 1, j + 1]:
				var u: Vector3 = rows[mini(m + 1, STEPS)][k] - rows[maxi(m - 1, 0)][k]
				var q := ((rows[m][k + 1] - rows[m][k]) as Vector3).cross(u).normalized()
				smooth.append(q if q.length() > 0.5 else n)
			_quad(st, p, smooth, BLACK)


## Nút tròn trên vỏ: đinh, lỗ thông gió, nút bắt lưỡi trai có rãnh chữ thập.
static func _button(st: SurfaceTool, a: float, y: float, r: float, high: float, cross: bool) -> void:
	var o := _skin(a, y, 0.002)
	var n := (o / (SafetyGear.ROUND * SafetyGear.ROUND)).normalized()
	var u := Vector3.UP.cross(n).normalized()
	var v := n.cross(u)
	const SIDES := 20
	for k in SIDES:
		var d0 := u * cos(TAU * k / SIDES) + v * sin(TAU * k / SIDES)
		var d1 := u * cos(TAU * (k + 1) / SIDES) + v * sin(TAU * (k + 1) / SIDES)
		_quad(st, [o + d0 * r - n * 0.003, o + d1 * r - n * 0.003, o + d1 * r * 0.92 + n * high, o + d0 * r * 0.92 + n * high], [d0, d1, d1, d0], BLACK)
		_quad(st, [o + n * high, o + n * high, o + d1 * r * 0.92 + n * high, o + d0 * r * 0.92 + n * high], [n, n, n, n], BLACK.lightened(0.06))
	if cross:
		for w: Vector3 in [u, v]:
			SafetyGear._box(st, o + n * high, Basis(w, n.cross(w), n), Vector3(r * 0.72, r * 0.13, 0.0006), Color(0.16, 0.16, 0.17))


## Má da hai nhánh từ mép mũ chụm xuống dưới tai, rồi quai luồn dưới cằm. `s`: +1 bên trái người đội.
static func _strap(st: SurfaceTool, s: float) -> void:
	var m := SafetyGear.MID
	var join := Vector3(s * 0.0945, 1.556, 0.040) - m
	var ears := Vector3(s, 0, 0.1).normalized()
	for a: float in [1.36, 2.28]:
		var top := _shell(0, int(a / TAU * COLS), -0.006)
		top.x = absf(top.x) * s
		var mid := top.lerp(join, 0.5) + ears * 0.004
		SafetyGear._ribbon(st, SafetyGear._curve([[top + Vector3.UP * 0.012, ears], [mid, ears], [join, ears]]), 0.030, STITCH)
		SafetyGear._ribbon(st, SafetyGear._curve([[top + Vector3.UP * 0.012 + ears * 0.001, ears], [mid + ears * 0.001, ears], [join + ears * 0.001, ears]]), 0.024, LEATHER)
	var path := []
	for e: Array in [[0.0950, 1.562, 0.040, 0.0], [0.0890, 1.538, 0.053, -0.25], [0.0720, 1.512, 0.072, -0.8], [0.0480, 1.494, 0.086, -1.6], [0.0240, 1.486, 0.093, -4.0], [0.0, 1.484, 0.095, -20.0]]:
		path.append([Vector3(s * float(e[0]), e[1], e[2]) - m, Vector3(s, float(e[3]), 0).normalized()])
	SafetyGear._ribbon(st, SafetyGear._curve(path), 0.019, BLACK.lightened(0.05))
	SafetyGear._ribbon(st, SafetyGear._curve([path[3], path[4], [(path[5][0] as Vector3) + Vector3.DOWN * 0.001, Vector3.DOWN]]), 0.026, LEATHER) # đệm cằm
	if s > 0.0: # khóa bấm nhanh
		var at: Vector3 = path[2][0] + path[2][1] * 0.004
		var n: Vector3 = path[2][1]
		var way: Vector3 = (path[3][0] - path[1][0]).normalized()
		var b := Basis(way, n.cross(way).normalized(), n)
		SafetyGear._box(st, at, b, Vector3(0.017, 0.011, 0.0032), METAL)
		SafetyGear._box(st, at + n * 0.0036 - way * 0.006, b, Vector3(0.0075, 0.009, 0.0016), Color(0.78, 0.07, 0.06))
		SafetyGear._ribbon(st, [[at - way * 0.012 + n * 0.004, n], [at - way * 0.030 + n * 0.007 + Vector3.DOWN * 0.012, n]], 0.013, Color(0.74, 0.06, 0.06))


static func _tube(st: SurfaceTool, p: Array, r: float, c: Color, closed: bool) -> void:
	const SIDES := 6
	var rings := []
	var last := p.size() - 1
	for i in p.size():
		var way: Vector3 = p[(i + 1) % last if closed else mini(i + 1, last)] - p[(i - 1 + last) % last if closed else maxi(i - 1, 0)]
		var u := way.cross(Vector3.UP).normalized()
		var v := u.cross(way).normalized()
		var ring := []
		for k in SIDES + 1:
			ring.append(u * cos(TAU * k / SIDES) + v * sin(TAU * k / SIDES))
		rings.append(ring)
	for i in last:
		for k in SIDES:
			_quad(st, [p[i] + rings[i][k] * r, p[i + 1] + rings[i + 1][k] * r, p[i + 1] + rings[i + 1][k + 1] * r, p[i] + rings[i][k + 1] * r], [rings[i][k], rings[i + 1][k], rings[i + 1][k + 1], rings[i][k + 1]], c)


static func _quad(st: SurfaceTool, p: Array, n: Array, c: Color) -> void:
	var turn: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[3] - p[1])
	for k: int in ([0, 1, 2, 0, 2, 3] if turn.dot(n[0] + n[2]) < 0.0 else [0, 2, 1, 0, 3, 2]): # mặt trước theo chiều kim đồng hồ, khớp với pháp tuyến
		st.set_color(c)
		st.set_normal(n[k])
		st.add_vertex(p[k])
