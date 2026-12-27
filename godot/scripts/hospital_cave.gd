class_name HospitalCave
extends ParkKit
## Hang Quân Y (Trân Châu), phía ngoài hang: sân đỗ xe bê tông, mái che, biển, lối bậc có gờ, cầu thang bê tông trên cột thép xanh dọc vách đá, tường chắn và miệng hang.
## Mặt bằng: OSM + ảnh Esri (tools/island_road.py). Hình dáng: ảnh khách chụp (chỉ xem). ESTIMATED: cao độ, số bậc, bề rộng, vách đá, lòng miệng hang.
## Trong hang (dãy phòng bệnh viện) chưa dựng: lối vào dừng ở cửa sắt đóng. Người, xe, dù, bàn ghế: trang trí.

const RISE := 0.17 # m: cao một bậc
const PIPE := Color("7d8d97") # ống lan can xanh xám
const COLUMN := Color("2f5a4a") # cột thép xanh
const OLD := Color("a9a69b")

var car_mat: Material
var _in := Vector3.ZERO # hướng vào hang
var _lat := Vector3.ZERO # sang phải khi nhìn vào hang
var _mouth := Vector3.ZERO # tâm miệng hang trên nền


func raise_cave(info: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	site = info
	leaf_mat = leaves
	noise = noise_tex
	car_mat = cars
	_rng.seed = 1963
	_mats = kit_materials(noise_tex)
	var rock := ShaderMaterial.new() # vách ngoài trời: cùng đá vôi với vách hai bên đường
	rock.shader = Pbr.shader("coast_rock")
	rock.set_shader_parameter("noise_tex", noise_tex)
	_mats["rock"] = rock
	night_mats = [_mats.bulb]
	_mouth = Vector3(info.mouth[0], info.mouth[2], -float(info.mouth[1]))
	_in = Vector3(info.inward[0], 0, -float(info.inward[1])).normalized()
	_lat = _in.cross(Vector3.UP).normalized()
	_group("HLot", _lot, 900.0)
	_group("HBoards", _boards, 500.0, 200.0)
	_group("HSteps", _steps, 420.0)
	_group("HStair", _stair, 700.0, 300.0)
	_group("HFront", _front, 700.0, 200.0)
	_group("HCliff", _cliff, 2200.0)
	_vehicles()
	_people()
	_finish_bushes("HBush")
	_walks()


func _h(p: Vector2) -> float:
	return terrain.height_at(p.x, p.y)


static func _points(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for q: Array in list:
		out.append(Vector3(q[0], q[2], -float(q[1])))
	return out


# ---------- sân đỗ xe ----------

func _lot() -> void:
	var t: Array = site.lot
	for i in range(0, t.size() - 8, 9):
		var p := []
		for q in 3:
			p.append(Vector3(t[i + q * 3], float(t[i + q * 3 + 2]) + 0.01, -float(t[i + q * 3 + 1])))
		_tri("slab", p[0], p[1], p[2], Vector3.UP, Color("b4afa1"))
		_hit.append_array(p)
	var r: Array = site.rim
	for i in r.size() - 1:
		var a := Vector3(r[i][0], float(r[i][2]) + 0.01, -float(r[i][1]))
		var b := Vector3(r[i + 1][0], float(r[i + 1][2]) + 0.01, -float(r[i + 1][1]))
		for s: float in [1.0, -1.0]:
			_quad("slab", a + Vector3.DOWN * 0.7, b + Vector3.DOWN * 0.7, b, a, (b - a).cross(Vector3.UP).normalized() * s, OLD)
	# Mái che xe: cột thép, tôn xám sẫm dốc một phía (ảnh vệ tinh: mái sẫm 10 x 4,5 m).
	var c := []
	for q: Array in site.shed:
		c.append(Vector3(q[0], q[2], -float(q[1])))
	var up := [3.1, 3.1, 2.6, 2.6]
	var top := []
	for i in 4:
		top.append(c[i] + Vector3.UP * float(up[i]))
	for i in 4:
		var j := (i + 1) % 4
		_tube(c[i] - Vector3.UP * 0.1, top[i], 0.05, 0.05, Color("6e7a80"), "steel", 8, false)
		_rod3("steel", top[i], top[j], 0.09, Color("6e7a80"))
		_post_hit(c[i], 0.08, 2.4)
	for s: float in [0.33, 0.67]:
		for e: Array in [[0, 1], [3, 2]]:
			var g: Vector3 = (c[e[0]] as Vector3).lerp(c[e[1]], s)
			var h: Vector3 = (top[e[0]] as Vector3).lerp(top[e[1]], s)
			_tube(g - Vector3.UP * 0.1, h, 0.05, 0.05, Color("6e7a80"), "steel", 8, false)
		_rod3("steel", (top[0] as Vector3).lerp(top[1], s), (top[3] as Vector3).lerp(top[2], s), 0.08, Color("6e7a80"))
	var mid: Vector3 = (top[0] + top[1] + top[2] + top[3]) * 0.25
	var o := []
	for i in 4:
		o.append(top[i] + (top[i] - mid) * Vector3(0.09, 0, 0.09) + Vector3.UP * 0.07)
	_quad("sheet", o[0], o[1], o[2], o[3], Vector3.UP, Color("4c5257"))
	_quad("sheet", o[0] - Vector3.UP * 0.03, o[1] - Vector3.UP * 0.03, o[2] - Vector3.UP * 0.03, o[3] - Vector3.UP * 0.03, Vector3.DOWN, Color("61676b"))
	# Quầy vé dưới mái, bàn ghế nhựa, dù vàng.
	var u: Vector3 = (c[1] - c[0]).normalized()
	var w: Vector3 = (c[3] - c[0]).normalized()
	var b: Vector3 = c[1] - u * 1.6 + w * 1.4
	_xf = Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), Vector3(b.x, b.y, b.z))
	_box3("wood", Vector3(-1.1, 0, -0.35), Vector3(1.1, 0.95, 0.35), Color("8a5a3b"), true)
	_box3("trim", Vector3(-1.2, 0.95, -0.45), Vector3(1.2, 1.0, 0.45), Color("c9b08a"))
	_box3("trim", Vector3(-0.75, 1.75, 0.3), Vector3(0.75, 2.15, 0.34), Color("1f6a3a"))
	_label("BÁN VÉ · TICKET", Vector3(0, 1.95, 0.35), Vector3.BACK, 0.17, 1.4, Color.WHITE, 60.0)
	for x: float in [-0.7, 0.7]:
		_box3("trim", Vector3(x - 0.02, 0.95, 0.3), Vector3(x + 0.02, 1.8, 0.33), Color("6e7a80"))
	_xf = Transform3D.IDENTITY
	_parasol(_on_lot(-2874.0, 4648.6))
	_light(((top[0] + top[2]) * 0.5 as Vector3) - Vector3.UP * 0.3)


## Điểm trên mặt sân tại tọa độ game.
func _on_lot(x: float, z: float) -> Vector3:
	var best := Vector3(x, float(site.lotY), -z)
	var t: Array = site.lot
	for i in range(0, t.size() - 8, 9):
		var a := Vector2(t[i], t[i + 1])
		var b := Vector2(t[i + 3], t[i + 4])
		var c := Vector2(t[i + 6], t[i + 7])
		if Geometry2D.point_is_inside_triangle(Vector2(x, z), a, b, c):
			best.y = (float(t[i + 2]) + float(t[i + 5]) + float(t[i + 8])) / 3.0 + 0.01
	return best


func _parasol(p: Vector3) -> void:
	_xf = Transform3D(Basis(Vector3.UP, 0.5), p)
	_tube(Vector3.ZERO, Vector3(0, 2.5, 0), 0.025, 0.02, Color("e8e6df"), "steel", 7, false)
	_turned("trim", Vector3.ZERO, [[0.26, 0.0], [0.26, 0.1], [0.05, 0.14]], 10, Color("8d8a80"))
	const N := 10
	for k in N: # dù tám cánh vàng, mép rủ
		var a := Vector3(cos(TAU * k / N), 0, sin(TAU * k / N))
		var b := Vector3(cos(TAU * (k + 1) / N), 0, sin(TAU * (k + 1) / N))
		var col := Color("e9b92a") if k % 2 == 0 else Color("f0cb55")
		_tri("plain", Vector3(0, 2.55, 0), a * 1.45 + Vector3.UP * 2.08, b * 1.45 + Vector3.UP * 2.08, ((a + b) * 0.5 + Vector3.UP * 2.4).normalized(), col)
		_quad("plain", a * 1.45 + Vector3.UP * 1.9, b * 1.45 + Vector3.UP * 1.9, b * 1.45 + Vector3.UP * 2.08, a * 1.45 + Vector3.UP * 2.08, (a + b).normalized(), col.darkened(0.08))
	_box3("trim", Vector3(-0.4, 0.62, 0.35), Vector3(0.4, 0.67, 1.05), Color("c23a31"))
	for x: float in [-0.33, 0.33]:
		for z: float in [0.42, 0.98]:
			_box3("trim", Vector3(x - 0.025, 0, z - 0.025), Vector3(x + 0.025, 0.62, z + 0.025), Color("a83029"))
	for q: Vector2 in [Vector2(-0.75, 0.7), Vector2(0.75, 0.6), Vector2(0.1, 1.5)]: # ghế nhựa thấp
		_turned("trim", Vector3(q.x, 0, q.y), [[0.19, 0.0], [0.15, 0.36], [0.17, 0.4], [0.0, 0.4]], 8, Color("2f6fb3"))
	_xf = Transform3D.IDENTITY


# ---------- biển ----------

func _boards() -> void:
	# Hai biển lớn "HANG QUÂN Y / HOSPITAL CAVE" quay về hai chiều xe (ảnh khách chụp: chữ đỏ, chữ xanh, dải ảnh nhỏ).
	_big_board(Vector2(-2864.0, -4628.3), Vector2(0.62, 0.78)) # vệ đường phía sân, cách mép nhựa 2,9 m
	_big_board(Vector2(-2925.4, -4691.6), Vector2(-0.50, -0.86))
	# Biển xanh chỉ lối vào, cột sơn đỏ trắng.
	for e: Array in [[Vector2(-2855.0, -4659.6), Vector2(-0.75, 0.66), "→"], [Vector2(-2921.6, -4690.8), Vector2(-0.62, 0.78), "←"]]:
		_facing(e[0], e[1])
		for x: float in [-0.62, 0.62]:
			for k in 6:
				_box3("trim", Vector3(x - 0.035, -0.15 + k * 0.4, -0.035), Vector3(x + 0.035, 0.25 + k * 0.4, 0.035), Color("b8322a") if k % 2 == 0 else Color("eceae3"))
		_box3("trim", Vector3(-0.8, 1.25, 0.03), Vector3(0.8, 2.25, 0.07), Color("1c7a45"))
		_label("HANG QUÂN Y", Vector3(0, 1.98, 0.08), Vector3.BACK, 0.25, 1.4, Color.WHITE, 90.0, 6)
		_label("HOSPITAL CAVE", Vector3(0, 1.7, 0.08), Vector3.BACK, 0.15, 1.3, Color.WHITE, 70.0)
		_label(str(e[2]), Vector3(0, 1.43, 0.08), Vector3.BACK, 0.3, 1.2, Color.WHITE, 70.0, 6)
	_xf = Transform3D.IDENTITY


func _big_board(p: Vector2, face: Vector2) -> void:
	_facing(p, face)
	const W := 4.4
	for x: float in [-1.7, 1.7]:
		_box3("steel", Vector3(x - 0.06, -0.5, -0.06), Vector3(x + 0.06, 4.15, 0.06), Color("7b858a"))
		_post_hit(Vector3(x, 0, 0), 0.08, 2.0)
	_box3("trim", Vector3(-W * 0.5, 1.5, 0.06), Vector3(W * 0.5, 4.1, 0.13), Color("8d9296"))
	_quad("plain", Vector3(-2.13, 1.56, 0.135), Vector3(2.13, 1.56, 0.135), Vector3(2.13, 4.04, 0.135), Vector3(-2.13, 4.04, 0.135), Vector3.BACK, Color("eef0ec"))
	_label("HANG QUÂN Y", Vector3(0, 3.62, 0.15), Vector3.BACK, 0.56, 4.0, Color("c5261f"), 260.0, 10)
	_label("HOSPITAL CAVE", Vector3(0, 3.02, 0.15), Vector3.BACK, 0.38, 3.8, Color("1f4f9e"), 200.0, 6)
	# Dải phim: bốn ô ảnh vẽ khái quát (cầu thang, miệng hang, phòng bệnh, rừng), không dùng ảnh chụp.
	_quad("plain", Vector3(-2.05, 1.62, 0.14), Vector3(2.05, 1.62, 0.14), Vector3(2.05, 2.72, 0.14), Vector3(-2.05, 2.72, 0.14), Vector3.BACK, Color("20242a"))
	for k in 20:
		for y: float in [1.655, 2.635]:
			_quad("plain", Vector3(-2.0 + k * 0.205, y, 0.145), Vector3(-1.9 + k * 0.205, y, 0.145), Vector3(-1.9 + k * 0.205, y + 0.05, 0.145), Vector3(-2.0 + k * 0.205, y + 0.05, 0.145), Vector3.BACK, Color("e8e8e4"))
	for k in 4:
		var x := -1.98 + k * 1.0
		var tone: Array = [[Color("6d8f4e"), Color("c9c4b4")], [Color("8c8a80"), Color("1d1c1b")], [Color("b59a66"), Color("5d4a2c")], [Color("7fa7c4"), Color("3f6b34")]][k]
		_quad("plain", Vector3(x, 1.74, 0.145), Vector3(x + 0.93, 1.74, 0.145), Vector3(x + 0.93, 2.6, 0.145), Vector3(x, 2.6, 0.145), Vector3.BACK, tone[0])
		var q := [Vector3(x + 0.1, 1.74, 0.148), Vector3(x + 0.83, 1.74, 0.148), Vector3(x + (0.9 if k == 0 else 0.7), 2.4 if k != 3 else 2.1, 0.148), Vector3(x + (0.72 if k == 0 else 0.22), 2.4 if k != 3 else 2.2, 0.148)]
		_quad("plain", q[0], q[1], q[2], q[3], Vector3.BACK, tone[1])
	_xf = Transform3D.IDENTITY


# ---------- lối bậc ----------

## Bậc bê tông dọc tuyến: mặt bậc bằng, cao đúng một bậc mỗi lần; đi bộ trên mặt dốc va chạm trơn. `deck`: cầu thang nổi (có bản và dầm bên).
func _flight(run: PackedVector3Array, half: float, deck: bool, tone: Color) -> void:
	var n := run.size()
	var side := PackedVector3Array()
	for i in n:
		var d := run[mini(i + 1, n - 1)] - run[maxi(i - 1, 0)]
		d.y = 0.0
		side.append(d.normalized().cross(Vector3.UP))
	var y0 := run[0].y
	var level := func(y: float) -> float: return y0 + roundf((y - y0) / RISE) * RISE
	var last: float = level.call(run[0].y)
	for i in n - 1:
		# chia đoạn 0,5 m tại chỗ đổi bậc
		var a := run[i]
		var b := run[i + 1]
		var cuts := [0.0]
		var la: float = level.call(a.y)
		var lb: float = level.call(b.y)
		var steps := int(roundf(absf(lb - la) / RISE))
		for s in steps:
			var edge := la + signf(lb - la) * RISE * (s + 0.5)
			cuts.append(clampf((edge - a.y) / (b.y - a.y), 0.0, 1.0))
		cuts.append(1.0)
		for s in cuts.size() - 1:
			var t0: float = cuts[s]
			var t1: float = cuts[s + 1]
			var lv := la + signf(lb - la) * RISE * s
			var p := a.lerp(b, t0)
			var q := a.lerp(b, t1)
			var o0 := side[i].lerp(side[i + 1], t0) * half
			var o1 := side[i].lerp(side[i + 1], t1) * half
			p.y = lv
			q.y = lv
			if absf(lv - last) > 0.01: # mặt đứng của bậc
				var low := Vector3(p.x, minf(lv, last), p.z)
				var high := Vector3(p.x, maxf(lv, last), p.z)
				_quad("ramp", low - o0, low + o0, high + o0, high - o0, (b - a).normalized() * (-1.0 if lv > last else 1.0) * Vector3(1, 0, 1), tone.darkened(0.22))
				last = lv
			if t1 > t0:
				_quad("ramp", p - o0, p + o0, q + o1, q - o1, Vector3.UP, tone)
		for e: float in [-1.0, 1.0]: # gờ hai bên
			var g0 := a + side[i] * e * half
			var g1 := b + side[i + 1] * e * half
			var k0 := a + side[i] * e * (half + 0.17)
			var k1 := b + side[i + 1] * e * (half + 0.17)
			var up := Vector3.UP * (0.2 if deck else 0.16)
			var down := Vector3.DOWN * (0.38 if deck else 0.7)
			_quad("ramp", g0 + up, g1 + up, k1 + up, k0 + up, Vector3.UP, tone.lightened(0.06))
			_quad("ramp", g0 - Vector3.UP * 0.12, g1 - Vector3.UP * 0.12, g1 + up, g0 + up, -side[i] * e, tone)
			_quad("ramp", k0 + down, k1 + down, k1 + up, k0 + up, side[i] * e, tone.darkened(0.05))
		if deck:
			var w0 := side[i] * (half + 0.17)
			var w1 := side[i + 1] * (half + 0.17)
			_quad("ramp", a - w0 + Vector3.DOWN * 0.38, a + w0 + Vector3.DOWN * 0.38, b + w1 + Vector3.DOWN * 0.38, b - w1 + Vector3.DOWN * 0.38, Vector3.DOWN, tone.darkened(0.2))
	for i in range(0, n - 1, 2): # va chạm: mặt dốc trơn
		var j := mini(i + 2, n - 1)
		var u := Vector3.UP * 0.05
		_solid(run[i] - side[i] * (half + 0.17) + u, run[i] + side[i] * (half + 0.17) + u, run[j] + side[j] * (half + 0.17) + u, run[j] - side[j] * (half + 0.17) + u)


func _steps() -> void:
	_flight(_points(site.wayIn), 0.85, false, Color("a19d91"))
	_flight(_points(site.wayOut), 0.8, false, Color("9b988c"))
	# Lan can ống ở đoạn dốc của lối vào, phía thấp.
	var run := _points(site.wayIn)
	var line := PackedVector3Array()
	var low := 0.0 # tổng chênh cao đất hai bên: cả tuyến chỉ đặt lan can một bên, không nhảy qua lối đi
	var outs := []
	for i in range(46, run.size() - 8, 3):
		var o := ((run[i + 2] - run[i - 2]) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP)
		low += _h(Vector2(run[i].x - o.x * 3.0, run[i].z - o.z * 3.0)) - _h(Vector2(run[i].x + o.x * 3.0, run[i].z + o.z * 3.0))
		outs.append([run[i], o])
	for q: Array in outs:
		line.append(q[0] + q[1] * 0.94 * (1.0 if low > 0.0 else -1.0))
	_rail(line, 1)


## Lan can ống thép: cột 0,95 m và thanh ngang; `every`: cứ mấy điểm một cột.
func _rail(line: PackedVector3Array, every: int, bars := 2) -> void:
	for i in line.size():
		if i % every == 0:
			_tube(line[i] + Vector3.UP * 0.1, line[i] + Vector3.UP * 1.05, 0.028, 0.028, PIPE, "steel", 6, false)
		if i + 1 < line.size():
			for b in bars:
				var h := 1.05 - b * 0.36
				_tube(line[i] + Vector3.UP * h, line[i + 1] + Vector3.UP * h, 0.026, 0.026, PIPE.lightened(0.05), "steel", 6, false)
			_solid(line[i], line[i + 1], line[i + 1] + Vector3.UP * 1.1, line[i] + Vector3.UP * 1.1)


## Cầu thang nổi: năm nhịp xen chiếu nghỉ, dầm bê tông, cột vuông thép xanh cặp đôi, lan can ba thanh hai bên (ảnh khách chụp).
func _stair() -> void:
	var run := _points(site.wayUp)
	const HALF := 0.85
	_flight(run, HALF, true, Color("b3aea1"))
	var n := run.size()
	var rails := [PackedVector3Array(), PackedVector3Array()]
	for i in n:
		var d := (run[mini(i + 1, n - 1)] - run[maxi(i - 1, 0)]) * Vector3(1, 0, 1)
		var o := d.normalized().cross(Vector3.UP)
		if i % 3 == 0 or i == n - 1:
			for s in 2:
				rails[s].append(run[i] + o * (HALF + 0.09) * (1.0 if s == 0 else -1.0) + Vector3.UP * 0.15)
		if i % 7 == 4 and i > 4 and i < n - 10:
			var tops := []
			for s: float in [1.0, -1.0]:
				var t := run[i] + o * s * (HALF - 0.05) + Vector3.DOWN * 0.55
				var g := _h(Vector2(t.x, t.z))
				if t.y - g < 0.3:
					continue
				_rod3("steel", Vector3(t.x, g - 0.4, t.z), t, 0.17, COLUMN.darkened(0.08 * float(i % 2)))
				_box3("ramp", Vector3(t.x - 0.25, g - 0.4, t.z - 0.25), Vector3(t.x + 0.25, g + 0.12, t.z + 0.25), OLD)
				_post_hit(Vector3(t.x, g, t.z), 0.1, 2.2)
				tops.append([t, g])
			_rod3("steel", run[i] + o * (HALF + 0.1) + Vector3.DOWN * 0.47, run[i] - o * (HALF + 0.1) + Vector3.DOWN * 0.47, 0.17, COLUMN)
			if tops.size() == 2 and tops[0][0].y - tops[0][1] > 3.2: # giằng ngang ở cột cao
				var y: float = tops[0][1] + (tops[0][0].y - tops[0][1]) * 0.5
				_rod3("steel", Vector3(tops[0][0].x, y, tops[0][0].z), Vector3(tops[1][0].x, y, tops[1][0].z), 0.1, COLUMN)
	for s in 2:
		_rail(rails[s], 1, 3)


# ---------- miệng hang ----------

func _w(t: float, l: float, y: float) -> Vector3: # t: mét vào trong hang, l: mét sang phải, y: cao trên nền hang
	return _mouth + _in * t + _lat * l + Vector3.UP * y


## Sân hang, tường chắn hai bên, bậc dốc lên sân, lan can ống, tường bê tông có cửa sắt phía trong, cờ.
func _front() -> void:
	var hub := Vector3(site.hub[0], site.hub[2], -float(site.hub[1]))
	var drop := _mouth.y - hub.y
	var start := -(_mouth - hub).slide(Vector3.UP).length() # t của chỗ gặp nhau
	const T0 := -1.3 # mặt ngoài tường chắn
	const WIDE := 0.8 # nửa bề rộng bậc
	var foot := T0 - drop / 0.68
	var tone := Color("aca89b")
	# Chiếu dưới: từ chỗ gặp nhau tới chân bậc.
	_quad("slab", _w(start - 1.0, -1.5, -drop), _w(start - 1.0, 1.5, -drop), _w(foot, 1.9, -drop), _w(foot, -1.9, -drop), Vector3.UP, tone)
	_solid(_w(start - 1.0, -1.5, -drop + 0.02), _w(start - 1.0, 1.5, -drop + 0.02), _w(foot, 1.9, -drop + 0.02), _w(foot, -1.9, -drop + 0.02))
	for s: float in [-1.0, 1.0]:
		_quad("slab", _w(start - 1.0, 1.5 * s, -drop - 0.7), _w(foot, 1.9 * s, -drop - 0.7), _w(foot, 1.9 * s, -drop), _w(start - 1.0, 1.5 * s, -drop), _lat * s, tone.darkened(0.1))
	_quad("slab", _w(start - 1.0, -1.5, -drop - 0.7), _w(start - 1.0, 1.5, -drop - 0.7), _w(start - 1.0, 1.5, -drop), _w(start - 1.0, -1.5, -drop), -_in, tone.darkened(0.1))
	# Bậc dốc: bản bậc hở kiểu thang như ảnh, hai má bê tông.
	var count := int(roundf(drop / 0.2))
	for k in count:
		var y := -drop + drop * (k + 1) / count
		var t := lerpf(foot, T0, float(k) / count)
		var t1 := lerpf(foot, T0, float(k + 1) / count)
		_quad("ramp", _w(t, -WIDE, y), _w(t, WIDE, y), _w(t1 + 0.04, WIDE, y), _w(t1 + 0.04, -WIDE, y), Vector3.UP, Color("8f8b7e"))
		_quad("ramp", _w(t, -WIDE, y - drop / count), _w(t, WIDE, y - drop / count), _w(t, WIDE, y), _w(t, -WIDE, y), -_in, Color("4f4c45"))
	_solid(_w(foot, -WIDE, -drop + 0.02), _w(foot, WIDE, -drop + 0.02), _w(T0, WIDE, 0.03), _w(T0, -WIDE, 0.03))
	for s: float in [-1.0, 1.0]:
		var a := _w(foot - 0.1, s * (WIDE + 0.12), -drop)
		var b := _w(T0, s * (WIDE + 0.12), 0.0)
		for e: float in [-0.12, 0.12]:
			_quad("ramp", a + _lat * e - Vector3.UP * 0.4, b + _lat * e - Vector3.UP * (drop + 0.4), b + _lat * e + Vector3.UP * 0.18, a + _lat * e + Vector3.UP * 0.18, _lat * signf(e), tone.darkened(0.08))
		_quad("ramp", a - _lat * 0.12 + Vector3.UP * 0.18, a + _lat * 0.12 + Vector3.UP * 0.18, b + _lat * 0.12 + Vector3.UP * 0.18, b - _lat * 0.12 + Vector3.UP * 0.18, Vector3.UP, tone)
		_rail(PackedVector3Array([a + Vector3.UP * 0.1, a.lerp(b, 0.34) + Vector3.UP * 0.1, a.lerp(b, 0.67) + Vector3.UP * 0.1, b + Vector3.UP * 0.1]), 1)
		# Tường chắn bê tông thô, cao tới ngang ngực trên sân hang.
		var l0 := s * (WIDE + 0.24)
		var l1 := s * 7.2
		for face: Array in [[T0, -_in, -drop - 7.0], [T0 + 0.32, _in, -0.1]]:
			_quad("ramp", _w(face[0], l0, face[2]), _w(face[0], l1, face[2]), _w(face[0], l1, 0.95), _w(face[0], l0, 0.95), face[1], Color("b5b1a4"))
		_quad("ramp", _w(T0, l0, 0.95), _w(T0, l1, 0.95), _w(T0 + 0.32, l1, 0.95), _w(T0 + 0.32, l0, 0.95), Vector3.UP, Color("c3bfb2"))
		_quad("ramp", _w(T0, l0, -drop - 7.0), _w(T0 + 0.32, l0, -drop - 7.0), _w(T0 + 0.32, l0, 0.95), _w(T0, l0, 0.95), -_lat * s, Color("b5b1a4"))
		_solid(_w(T0, l0, -drop - 0.8), _w(T0, l1, -drop - 0.8), _w(T0, l1, 1.0), _w(T0, l0, 1.0))
		_solid(_w(T0 + 0.32, l0, -0.1), _w(T0 + 0.32, l1, -0.1), _w(T0 + 0.32, l1, 1.0), _w(T0 + 0.32, l0, 1.0))
	# Nền sân hang.
	_quad("slab", _w(T0, -7.2, 0.0), _w(T0, 7.2, 0.0), _w(12.0, 7.2, 0.0), _w(12.0, -7.2, 0.0), Vector3.UP, Color("8e877a"))
	_solid(_w(T0, -7.2, 0.0), _w(T0, 7.2, 0.0), _w(12.0, 7.2, 0.0), _w(12.0, -7.2, 0.0))
	# Tường bê tông của khu bệnh viện trong hang, cửa sắt nâu đóng kín.
	_xf = Transform3D(Basis(_lat, Vector3.UP, -_in), _w(8.2, 0, 0))
	_box3("ramp", Vector3(-5.0, -0.2, -0.4), Vector3(5.0, 3.9, 0.0), Color("a59b82"), true)
	_box3("trim", Vector3(-0.78, 0.0, 0.0), Vector3(0.78, 2.25, 0.05), Color("6f675a"))
	_box3("steel", Vector3(-0.66, 0.02, 0.03), Vector3(-0.02, 2.12, 0.1), Color("5d3b28"))
	_box3("steel", Vector3(0.02, 0.02, 0.03), Vector3(0.66, 2.12, 0.1), Color("5d3b28"))
	for x: float in [-0.6, -0.08, 0.08, 0.6]:
		_box3("steel", Vector3(x - 0.02, 0.06, 0.1), Vector3(x + 0.02, 2.08, 0.12), Color("45291b"))
	for y: float in [0.7, 1.45]:
		_box3("steel", Vector3(-0.64, y, 0.1), Vector3(0.64, y + 0.05, 0.12), Color("45291b"))
	_box3("trim", Vector3(1.3, 1.2, 0.0), Vector3(2.9, 2.2, 0.04), Color("6d2a22"))
	_label("HANG QUÂN Y", Vector3(2.1, 1.88, 0.05), Vector3.BACK, 0.2, 1.4, Color("f3d9a0"), 45.0, 4)
	_label("HOSPITAL CAVE", Vector3(2.1, 1.55, 0.05), Vector3.BACK, 0.13, 1.4, Color("f3d9a0"), 45.0)
	_xf = Transform3D.IDENTITY
	_light(_w(5.6, -2.2, 2.7), 12.0, Color("ffd08a"))
	_light(_w(0.4, 2.6, 2.6), 12.0, Color("ffe2b4"))
	for q: Array in [[5.6, -2.2, 2.7], [0.4, 2.6, 2.6]]:
		var c := _w(q[0], q[1], q[2])
		_turned("bulb", c, [[0.0, -0.09], [0.08, -0.04], [0.08, 0.04], [0.0, 0.09]], 8, Color("fff1cf"))
		_rod3("steel", c + Vector3.UP * 0.08, c + Vector3.UP * 1.4, 0.015, Color("2a2a2a"))
	var f := _w(T0 + 0.15, -3.0, 0.95)
	_flag(Vector2(f.x, f.z), f.y, 2.4, Vector2(-_in.x, -_in.z).rotated(0.5).normalized(), 0.95, Color("d3202a"), true)


## Vách đá vôi dọc cầu thang; quanh miệng hang mặt vách lõm sâu vào thành lòng hang.
func _cliff() -> void:
	var wob := FastNoiseLite.new()
	wob.seed = 1963
	wob.frequency = 0.11
	wob.fractal_octaves = 4
	var line := PackedVector2Array()
	for q: Array in site.cliff:
		line.append(_g(q))
	var pts := _walk(line, 0.55)
	var centre := Vector2(_mouth.x, _mouth.z)
	var at := 0
	for i in pts.size():
		if (pts[i][0] as Vector2).distance_to(centre) < (pts[at][0] as Vector2).distance_to(centre):
			at = i
	const ROWS := 30
	var grid := []
	for i in pts.size():
		var p: Vector2 = pts[i][0]
		var a: Vector2 = pts[maxi(i - 1, 0)][0]
		var b: Vector2 = pts[mini(i + 1, pts.size() - 1)][0]
		var out := (b - a).orthogonal().normalized() # ra phía cầu thang
		if out.dot(Vector2(_in.x, _in.z)) > 0.0:
			out = -out
		var ends := minf(i, pts.size() - 1 - i) * 0.55
		var side := float(i - at) * 0.55
		var near_mouth := clampf(1.0 - (absf(side) - 6.0) / 4.0, 0.0, 1.0)
		var foot := minf(_h(p + out * 1.2), _h(p)) - 0.8
		foot = lerpf(foot, minf(foot, _mouth.y - 3.4), near_mouth)
		var top := maxf(_mouth.y + 8.0 + wob.get_noise_2d(p.x * 0.9, p.y * 0.9) * 8.0 * (1.0 - 0.6 * near_mouth), _h(p) + 1.0)
		top = lerpf(_h(p) + 0.6, top, clampf(ends / 9.0, 0.0, 1.0))
		var col := PackedVector3Array()
		for r in ROWS + 1:
			var y := lerpf(foot, top, float(r) / ROWS)
			var q := Vector3(p.x, y, p.y)
			var big := wob.get_noise_3d(q.x, q.y * 0.8, q.z)
			var small := wob.get_noise_3d(q.x * 4.0, q.y * 2.2, q.z * 4.0)
			var push := big * 1.9 + absf(small) * 1.0 - (y - foot) * 0.05
			var rise := y - _mouth.y
			var u := Vector2(side / 5.6, (rise - 1.2) / 3.3).length() # bầu dục miệng hang
			var deep := 0.0
			if rise > -0.25:
				deep = 11.5 * (1.0 - smoothstep(0.52, 1.0, u + small * 0.10))
				push = push * (1.0 - clampf(deep / 3.0, 0.0, 0.7)) + (1.5 * exp(-pow((u - 1.18) / 0.22, 2.0)) if rise > 2.6 else 0.0) # mái đá chìa trên miệng
			elif near_mouth > 0.0:
				push = lerpf(push, minf(push, -0.3), near_mouth) # dưới sân hang: lùi sau tường chắn
			q += Vector3(out.x, 0, out.y) * push * clampf(ends / 3.0, 0.0, 1.0) + _in * deep
			col.append(q)
		var back := Vector3(-out.x, 0, -out.y)
		for e: Array in [[4.0, 1.3], [9.0, 2.2], [17.0, 1.6]]: # nóc: phủ kín lòng hang rồi chìm vào sườn núi
			var q := Vector3(p.x, top, p.y) + back * float(e[0])
			q.y = top + float(e[1]) * clampf(ends / 9.0, 0.0, 1.0) + wob.get_noise_2d(q.x * 2.0, q.z * 2.0) * 1.2
			if float(e[0]) > 16.0:
				q.y = _h(Vector2(q.x, q.z)) - 1.2
			col.append(q)
		grid.append(col)
	for i in grid.size() - 1:
		var a: PackedVector3Array = grid[i]
		var b: PackedVector3Array = grid[i + 1]
		for r in a.size() - 1:
			var n := (b[r] - a[r]).cross(a[r + 1] - a[r])
			if n.length() < 0.0001:
				continue
			n = n.normalized()
			var facing := (-_in + Vector3.UP * 0.4) if r >= ROWS else -_in
			if absf(n.dot(facing)) > 0.2 and n.dot(facing) < 0.0:
				n = -n
			elif absf(n.dot(facing)) <= 0.2: # thành và trần lòng hang: quay vào giữa hang
				var c := _w(3.0, 0, 1.4)
				if n.dot(c - a[r]) < 0.0:
					n = -n
			_quad("rock", a[r], b[r], b[r + 1], a[r + 1], n, Color(clampf(float(r) / ROWS, 0.0, 1.0), 0, 0))
	for i in range(0, grid.size() - 4, 4): # va chạm thô ngoài miệng hang
		if absf(i + 2 - at) * 0.55 < 7.0:
			continue
		var a: PackedVector3Array = grid[i]
		var b: PackedVector3Array = grid[i + 4]
		_solid(a[0], b[0], b[14], a[14])
	for s: float in [-1.0, 1.0]:
		_solid(_w(-1.0, 6.4 * s, -0.2), _w(8.4, 3.6 * s, -0.2), _w(8.4, 3.6 * s, 3.5), _w(-1.0, 6.4 * s, 3.5))
	# Bụi, dây leo trên nóc và chân vách.
	for i in range(3, grid.size() - 3):
		var a: PackedVector3Array = grid[i]
		for k in 3:
			var r := ROWS + _rng.randi_range(0, 2)
			var q := a[r].lerp(a[r + 1], _rng.randf()) if r < ROWS + 2 else a[ROWS + 1].lerp(a[ROWS + 2], _rng.randf())
			_bush(q - Vector3.UP * 0.25, _rng.randf_range(1.0, 2.1))
		if absf(i - at) * 0.55 > 7.5 and _rng.randf() < 0.45:
			var q := a[0] - Vector3(_in.x, 0, _in.z) * _rng.randf_range(0.5, 1.6)
			_bush(Vector3(q.x, _h(Vector2(q.x, q.z)) - 0.05, q.z), _rng.randf_range(0.6, 1.2))
		if _rng.randf() < 0.55 and absf(i - at) * 0.55 > 2.0: # rêu, dây rủ mép vách
			_bush(a[ROWS - _rng.randi_range(0, 3)] - Vector3(_in.x, 0, _in.z) * 0.1, _rng.randf_range(0.5, 1.0))


# ---------- người, xe, lối đi thử ----------

func _vehicles() -> void:
	var parked := StreetDetails.new()
	parked.name = "HParked"
	parked.terrain = terrain
	var bikes := []
	var c0 := Vector3(site.shed[0][0], site.shed[0][2], -float(site.shed[0][1]))
	var u := (Vector3(site.shed[1][0], site.shed[1][2], -float(site.shed[1][1])) - c0)
	var w := (Vector3(site.shed[3][0], site.shed[3][2], -float(site.shed[3][1])) - c0)
	var yaw := atan2(w.x, w.z)
	for i in 9:
		if i in [3, 7]:
			continue
		var p := c0 + u * ((i + 0.7) / 12.5) + w * 0.55
		var on := _on_lot(p.x, -p.z)
		bikes.append([Transform3D(Basis(Vector3.UP, yaw + _rng.randf_range(-0.08, 0.08)), on), parked._bike_color(_rng)])
	for i in 5:
		var on := _on_lot(-2868.4 + i * 0.95, 4643.6 + i * 0.68)
		bikes.append([Transform3D(Basis(Vector3.UP, yaw + 0.15), on), parked._bike_color(_rng)])
	parked._build_cars([[Transform3D(Basis(Vector3.UP, 2.35), _on_lot(-2871.7, 4637.3)), Color("eceae6"), 0]], car_mat)
	parked._build_bikes(bikes, car_mat)
	add_child(parked)


func _people() -> void:
	Crowd.add_group(_on_lot(-2878.6, 4646.0), 3, _rng)
	Crowd.add_group(_w(2.4, 1.6, 0.0), 2, _rng)
	var way := _points(site.wayIn)
	Crowd.add("nam_tre", PackedVector3Array([way[24] + Vector3.UP * 0.02, way[4] + Vector3.UP * 0.02]), 0.0, false, Color("c8d2da"))


func _walks() -> void:
	var into := PackedVector3Array([_on_lot(-2885.0, 4649.0), _on_lot(-2868.0, 4651.8)])
	var way := _points(site.wayIn)
	for i in range(2, way.size(), 3):
		into.append(way[i])
	into.append_array([_w(-5.2, 0, float(site.hub[2]) - _mouth.y), _w(-1.2, 0, 0.0), _w(1.5, 0, 0.0), _w(6.6, 0, 0.0)])
	walk_paths.append(["Hang Quân Y: sân xe lên tới cửa sắt trong hang", into])
	var down := PackedVector3Array()
	for list: Array in [site.wayUp, site.wayOut]:
		var run := _points(list)
		for i in range(1, run.size(), 3):
			down.append(run[i])
	walk_paths.append(["Hang Quân Y: cầu thang nổi xuống đường", down])
	var back := down.duplicate()
	back.reverse()
	walk_paths.append(["Hang Quân Y: từ đường lên cầu thang nổi", back])
