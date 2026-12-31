class_name PetrolKit
extends CivicKit
## Bộ phận dùng chung của các cây xăng Petrolimex (scripts/petrol.gd): mái che có dải sóng xanh cam, cột, trụ bơm, vòi, biểu tượng, tem cấm lửa, bình chữa cháy.
## Kích thước suy từ ảnh khách chụp 2025-2026 so với người và xe máy (chỉ xem): ESTIMATED.

const BLUE := Color("1d47a6")
const ORANGE := Color("ee7a2b")
const PANEL := Color("eceeef")
const BLACK := Color("1c1e21")
const AQUA := Color("16a39a")
const SIGNAL := Color("cf2a22")
const APRON := Color("928c81")


## Đa giác phẳng ở mặt z, quay ra +z.
func _poly(mat: String, pts: PackedVector2Array, c: Vector2, k: float, z: float, col: Color) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		var v: Array[Vector3] = []
		for q in 3:
			var p := pts[idx[i + q]] * k + c
			v.append(Vector3(p.x, p.y, z))
		_tri(mat, v[0], v[1], v[2], Vector3.BACK, col)


static func _smooth_ring(ctrl: Array, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var m := ctrl.size()
	for i in m:
		var p0: Vector2 = ctrl[(i + m - 1) % m]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[(i + 1) % m]
		var p3: Vector2 = ctrl[(i + 2) % m]
		for k in n:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(k) / n))
	return out


## Biểu tượng chữ P trên ô xanh bo góc; tâm (x, y), cạnh `s`. `deep` > 0: hộp đèn nổi.
func _logo(x: float, y: float, z: float, s: float, deep := 0.0, mat := "trim") -> void:
	var c := Vector2(x, y)
	var ring := PackedVector2Array()
	for q: Array in [[0.36, 0.36, 0.0, 0.14], [-0.30, 0.30, 0.25, 0.20], [-0.42, -0.42, 0.5, 0.08], [0.20, -0.20, 0.75, 0.30]]:
		for k in 6:
			var a := TAU * (float(q[2]) + 0.25 * k / 5.0)
			ring.append(Vector2(float(q[0]), float(q[1])) + Vector2(cos(a), sin(a)) * float(q[3]))
	if deep > 0.0:
		for i in ring.size():
			var a := ring[i] * s + c
			var b := ring[(i + 1) % ring.size()] * s + c
			var o := (b - a).orthogonal().normalized() * -1.0
			if o.dot((a + b) * 0.5 - c) < 0.0:
				o = -o
			_quad("trim", Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, b.y, z + deep), Vector3(a.x, a.y, z + deep), Vector3(o.x, o.y, 0), BLUE.darkened(0.2))
	var f := z + deep
	_poly(mat, ring, c, s, f + 0.004, BLUE)
	var flame := _smooth_ring([Vector2(-0.17, -0.36), Vector2(-0.20, -0.08), Vector2(-0.27, 0.10), Vector2(-0.21, 0.31), Vector2(0.0, 0.40), Vector2(0.22, 0.31), Vector2(0.31, 0.10), Vector2(0.22, -0.10), Vector2(0.04, -0.17), Vector2(0.0, -0.36)], 4)
	_poly(mat, flame, c, s, f + 0.008, ORANGE)
	var glow := _smooth_ring([Vector2(-0.17, 0.12), Vector2(-0.10, 0.28), Vector2(0.06, 0.32), Vector2(-0.02, 0.20), Vector2(-0.05, 0.05), Vector2(-0.12, -0.06)], 4)
	_poly(mat, glow, c, s, f + 0.012, Color("f8c56a"))
	var drop := _smooth_ring([Vector2(0.03, 0.18), Vector2(0.13, 0.17), Vector2(0.15, 0.06), Vector2(0.07, -0.01), Vector2(0.0, 0.06)], 4)
	_poly(mat, drop, c, s, f + 0.012, BLUE)


## Dải sóng trên diềm: từ đầu `from` (mép có mảng xanh) chạy tới `to`, đáy y0, cao h.
func _wave(from: float, to: float, y0: float, h: float, z: float, mat := "trim") -> void:
	var w := absf(to - from)
	var n := maxi(12, roundi(w / 0.3))
	var blue := func(u: float) -> float: return 0.70 * (1.0 - smoothstep(0.05, 0.40, u)) * (0.75 + 0.25 * cos(u * 9.0))
	var amber := func(u: float) -> float: return maxf(0.13, 0.13 + 0.62 * exp(-pow((u - 0.21) / 0.13, 2.0)) + (0.52 * (1.0 - smoothstep(0.0, 0.16, u))))
	for k in n:
		var a := float(k) / n
		var b := float(k + 1) / n
		var xa := lerpf(from, to, a)
		var xb := lerpf(from, to, b)
		var ba: float = blue.call(a) * h
		var bb: float = blue.call(b) * h
		var ta := maxf(float(amber.call(a)) * h, ba)
		var tb := maxf(float(amber.call(b)) * h, bb)
		if ba > 0.004 or bb > 0.004:
			_quad(mat, Vector3(xa, y0, z), Vector3(xb, y0, z), Vector3(xb, y0 + bb, z), Vector3(xa, y0 + ba, z), Vector3.BACK, BLUE)
		_quad(mat, Vector3(xa, y0 + ba, z), Vector3(xb, y0 + bb, z), Vector3(xb, y0 + tb, z), Vector3(xa, y0 + ta, z), Vector3.BACK, ORANGE)


## Mái che phẳng: trần tấm trắng có đường nối và đèn âm trần, diềm bốn phía, mái tôn xanh lòng máng. (x0..x1, z0..z1), trần y, diềm cao h.
func _canopy(x0: float, x1: float, z0: float, z1: float, y: float, h: float, lamps_x: int, lamps_z: int, panel := 1.1) -> void:
	_top_q("trim", x0, x1, z0, z1, y, Color("e6e8e9"), -1.0)
	var n := roundi((z1 - z0) / 0.32)
	for k in range(1, n):
		var z := lerpf(z0, z1, float(k) / n)
		_top_q("bars", x0, x1, z - 0.006, z + 0.006, y - 0.004, Color("b7babb"), -1.0)
	for k in range(1, int((x1 - x0) / (panel * 4.0)) + 1):
		var x := x0 + panel * 4.0 * k
		if x < x1 - 0.5:
			_top_q("trim", x - 0.02, x + 0.02, z0, z1, y - 0.006, Color("cdd0d1"), -1.0)
	for i in lamps_x:
		for j in lamps_z:
			var p := Vector3(lerpf(x0, x1, (i + 0.5) / lamps_x), y, lerpf(z0, z1, (j + 0.5) / lamps_z))
			for q: Array in [[0.17, 0.035, "steel", Color("3d4246")], [0.125, 0.045, "bulb", Color("fff8ea")]]:
				var ring := []
				for k in 14:
					ring.append(p + Vector3(cos(TAU * k / 14.0) * float(q[0]), -float(q[1]), sin(TAU * k / 14.0) * float(q[0])))
				for k in 14:
					_tri(q[2], p - Vector3(0, float(q[1]), 0), ring[k], ring[(k + 1) % 14], Vector3.DOWN, q[3])
					if q[2] == "steel":
						_quad("steel", ring[k], ring[(k + 1) % 14], ring[(k + 1) % 14] + Vector3(0, float(q[1]), 0), ring[k] + Vector3(0, float(q[1]), 0), (ring[k] - p).normalized(), q[3])
	const T := 0.10
	for s: float in [-1.0, 1.0]:
		var zz := z1 if s > 0 else z0
		_box3("wall", Vector3(x0, y - 0.02, minf(zz, zz - s * T)), Vector3(x1, y + h, maxf(zz, zz - s * T)), PANEL)
		var xx := x1 if s > 0 else x0
		_box3("wall", Vector3(minf(xx, xx - s * T), y - 0.02, z0 + T), Vector3(maxf(xx, xx - s * T), y + h, z1 - T), PANEL)
	for k in range(1, int((x1 - x0) / 2.4) + 1): # khe giữa các tấm ốp
		for s: float in [-1.0, 1.0]:
			_box3("bars", Vector3(x0 + 2.4 * k - 0.008, y, (z1 if s > 0 else z0 - 0.004)), Vector3(x0 + 2.4 * k + 0.008, y + h, (z1 + 0.004 if s > 0 else z0)), Color("c4c8ca"))
	_quad("sheet", Vector3(x0 + T, y + h - 0.30, z0 + T), Vector3(x1 - T, y + h - 0.30, z0 + T), Vector3(x1 - T, y + h - 0.55, z1 - T), Vector3(x0 + T, y + h - 0.55, z1 - T), Vector3(0, 1, -0.05).normalized(), Color("3f63b4"))
	_hit3(Vector3(x0, y, z0), Vector3(x1, y + h, z1))


## Cột vuông ốp tấm: chân xanh, thân trắng, đầu xanh, sọc cam ở cạnh phải mỗi mặt.
func _column(x: float, z: float, w: float, y1: float, low: float, top: float, stripe := true) -> void:
	var r := w * 0.5
	_box3("wall", Vector3(x - r, 0, z - r), Vector3(x + r, low, z + r), BLUE)
	_box3("wall", Vector3(x - r, low, z - r), Vector3(x + r, y1 - top, z + r), PANEL)
	if top > 0.0:
		_box3("wall", Vector3(x - r, y1 - top, z - r), Vector3(x + r, y1, z + r), BLUE)
	if stripe:
		for k in 4:
			_on(Vector3(x, 0, z), PI * 0.5 * k, func() -> void: _face_q("trim", r - 0.12, r - 0.05, 0.02, y1 - 0.02, r + 0.004, ORANGE))
	_hit3(Vector3(x - r, 0, z - r), Vector3(x + r, y1, z + r))


## Tem nhắc trên cột: 0 cấm lửa, 1 cấm điện thoại, 2 tắt máy.
func _tag(x: float, y: float, z: float, s: float, kind: int) -> void:
	_face_q("trim", x - s * 0.5, x + s * 0.5, y - s * 0.62, y + s * 0.62, z, Color("f6f6f3"))
	var c := Vector3(x, y + s * 0.16, z)
	for k in 20:
		var a := TAU * k / 20.0
		var b := TAU * (k + 1) / 20.0
		var u := Vector3(cos(a), sin(a), 0) * s
		var v := Vector3(cos(b), sin(b), 0) * s
		_quad("trim", c + u * 0.30 + Vector3(0, 0, 0.004), c + v * 0.30 + Vector3(0, 0, 0.004), c + v * 0.36 + Vector3(0, 0, 0.004), c + u * 0.36 + Vector3(0, 0, 0.004), Vector3.BACK, SIGNAL)
	var d := Vector3(0.7071, -0.7071, 0) * s
	var o := Vector3(0.7071, 0.7071, 0) * s * 0.028
	match kind:
		0:
			_poly("trim", _smooth_ring([Vector2(-0.12, -0.18), Vector2(-0.14, 0.02), Vector2(-0.03, 0.10), Vector2(0.0, 0.24), Vector2(0.12, 0.08), Vector2(0.12, -0.16)], 3), Vector2(c.x, c.y), s, z + 0.003, Color("2b2b2b"))
		1:
			_box3("trim", c + Vector3(-0.07, -0.19, 0.001) * s, c + Vector3(0.07, 0.19, 0.003) * s + Vector3(0, 0, 0.002), Color("2b2b2b"))
		2:
			for q: Array in [[-0.13, -0.08, 0.075], [0.13, -0.08, 0.075]]:
				for k in 10:
					var u := Vector3(cos(TAU * k / 10.0), sin(TAU * k / 10.0), 0) * float(q[2]) * s
					var v := Vector3(cos(TAU * (k + 1) / 10.0), sin(TAU * (k + 1) / 10.0), 0) * float(q[2]) * s
					var m := c + Vector3(q[0], q[1], 0) * s + Vector3(0, 0, 0.003)
					_tri("trim", m, m + u, m + v, Vector3.BACK, Color("2b2b2b"))
			_poly("trim", PackedVector2Array([Vector2(-0.15, -0.04), Vector2(0.10, -0.04), Vector2(0.14, 0.14), Vector2(0.07, 0.14), Vector2(0.05, 0.04), Vector2(-0.15, 0.08)]), Vector2(c.x, c.y), s, z + 0.003, Color("2b2b2b"))
	_quad("trim", c - d * 0.32 - o + Vector3(0, 0, 0.006), c + d * 0.32 - o + Vector3(0, 0, 0.006), c + d * 0.32 + o + Vector3(0, 0, 0.006), c - d * 0.32 + o + Vector3(0, 0, 0.006), Vector3.BACK, SIGNAL)
	var words: Array = [["CẤM LỬA", "NO FIRE"], ["CẤM SỬ DỤNG ĐTDĐ", "NO PHONE"], ["TẮT MÁY PHƯƠNG TIỆN", "ENGINE STOP"]][kind]
	for i in 2:
		_label(words[i], Vector3(x, y - s * (0.34 + 0.16 * i), z + 0.01), Vector3.BACK, s * 0.12, s * 0.92, SIGNAL, 14.0, 4)


## Bộ tem dán một mặt cột (mặt ngoài +z của khung): quy trình chữa cháy, ba tem cấm, bảng đỏ nghiêm cấm.
func _tags(x: float, z: float, w: float, y: float) -> void:
	var s := w * 0.74
	_face_q("trim", x - s * 0.5, x + s * 0.5, y + s * 0.75, y + s * 2.35, z, Color("f7f7f4"))
	_label("QUY TRÌNH XỬ LÝ SỰ CỐ CHÁY", Vector3(x, y + s * 2.22, z + 0.01), Vector3.BACK, 0.05, s * 0.9, SIGNAL, 12.0, 3)
	for k in 4:
		var yy := y + s * (1.92 - 0.32 * k)
		_face_q("trim", x - s * 0.42, x - s * 0.08, yy - s * 0.12, yy + s * 0.12, z + 0.003, [Color("d9b04a"), Color("7fa6c9"), Color("c77b54"), Color("8fb27a")][k])
		for q in 3:
			_face_q("trim", x, x + s * (0.42 - 0.08 * (q % 2)), yy + s * (0.07 - 0.08 * q), yy + s * (0.095 - 0.08 * q), z + 0.003, Color("8c9298"))
	for k in 3:
		_tag(x, y - s * 1.32 * k, z, s, k)
	var yr := y - s * 3.85
	_face_q("trim", x - s * 0.46, x + s * 0.46, yr - s * 0.55, yr + s * 0.45, z, SIGNAL)
	for i in 3:
		_label(["NGHIÊM CẤM VIỆC", "XIN CHO, MUA BÁN", "HÓA ĐƠN XĂNG DẦU"][i], Vector3(x, yr + s * (0.32 - 0.17 * i), z + 0.01), Vector3.BACK, s * 0.10, s * 0.82, Color.WHITE, 12.0, 3)
	for e: float in [-1.0, 1.0]:
		_quad("trim", Vector3(x - 0.05 * e - 0.01, yr - s * 0.42, z + 0.004), Vector3(x - 0.05 * e + 0.01, yr - s * 0.42, z + 0.004), Vector3(x + 0.05 * e + 0.01, yr - s * 0.24, z + 0.004), Vector3(x + 0.05 * e - 0.01, yr - s * 0.24, z + 0.004), Vector3.BACK, Color.WHITE)


## Ống mềm đen qua các điểm (đường cong trơn).
func _hose(ctrl: Array, r := 0.017, col := Color("191a1c")) -> void:
	var pts := []
	for i in ctrl.size() - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, ctrl.size() - 1)]
		for k in 5:
			pts.append(p1.cubic_interpolate(p2, p0, p3, k / 5.0))
	pts.append(ctrl[-1])
	for i in pts.size() - 1:
		_tube(pts[i], pts[i + 1], r, r, col, "steel", 6, false)


var holsters: Array = [] # vòi, súng sạc nhấc ra được: scripts/refuel.gd dựng vòi, dây và cho người chơi dùng
var _digits: Array = [] # số tiền, số lít của ô vừa vẽ


## Hốc cắm vòi, gốc `p`, hướng ra ngoài +z của khung. Vòi và dây (`line`: từ đuôi vòi tới chỗ dây ra khỏi trụ) là vật riêng để nhấc ra được.
func _nozzle(p: Vector3, hue: Color, grade: String, show: Array, line: Array) -> void:
	_box3("trim", p + Vector3(-0.075, -0.17, 0.0), p + Vector3(0.075, 0.17, 0.012), Color("0f1012"))
	_box3("trim", p + Vector3(-0.09, -0.20, 0.0), p + Vector3(0.09, -0.17, 0.09), Color("5d6368"))
	var z := Vector3(0, -0.94, 0.34).normalized() # đầu vòi chúc lên vào hốc, cò quay ra ngoài
	var y := Vector3(0, -0.34, -0.94).normalized()
	var at := Transform3D(Basis(y.cross(z), y, z), p + Vector3(0, 0.15, 0.035))
	_holster("dau" if grade.begins_with("DO") else "xang", grade, hue, at, Vector3(0, -0.03, 0.43), show, line)


func _holster(fuel: String, grade: String, hue: Color, at: Transform3D, tail: Vector3, show: Array, line: Array) -> void:
	var pts := [_xf * (at * tail)]
	for q: Vector3 in line:
		pts.append(_xf * q)
	holsters.append({"fuel": fuel, "grade": grade, "hue": hue, "at": _xf * at, "show": show, "hose": pts})


## Trụ bơm khung đen mặt trắng, mặt trước +z. grades: [tên xăng, màu nhãn, số vòi] từng ô; `holster` = "front" (vòi mặt trước) hoặc "side" (vòi hai hông).
func _pump(w: float, d: float, h: float, grades: Array, holster: String, both := true) -> void:
	var r := w * 0.5
	_box3("trim", Vector3(-r, 0, -d * 0.5), Vector3(r, 0.10, d * 0.5), Color("34383c"))
	_box3("trim", Vector3(-r, 0.10, -d * 0.5), Vector3(r, h, d * 0.5), BLACK)
	_box3("trim", Vector3(-r - 0.03, h - 0.14, -d * 0.5 - 0.03), Vector3(r + 0.03, h, d * 0.5 + 0.03), BLACK.lightened(0.05))
	_hit3(Vector3(-r, 0, -d * 0.5), Vector3(r, h, d * 0.5))
	for side in (2 if both else 1):
		_on(Vector3.ZERO, PI * side, _pump_face.bind(w - 0.10, d * 0.5, h, grades, holster))
	if not both:
		_on(Vector3.ZERO, PI, func() -> void: _face_q("trim", -r + 0.06, r - 0.06, 0.16, h - 0.2, d * 0.5 + 0.004, Color("d5d8d9")))


func _pump_face(w: float, z: float, h: float, grades: Array, holster: String) -> void:
	var r := w * 0.5
	var f := z + 0.004
	var n := grades.size()
	_digits.clear()
	# bảng quy trình bán hàng
	_face_q("trim", -r, r, h * 0.735, h * 0.925, f, Color("f2f3f1"))
	_face_q("trim", -r + 0.02 + (w * 0.13 if n > 2 else 0.0), r - 0.02, h * 0.745, h * 0.895, f + 0.003, BLUE)
	_label("QUY TRÌNH BÁN HÀNG", Vector3(0, h * 0.908, f + 0.012), Vector3.BACK, 0.045, w * 0.8, SIGNAL, 12.0, 3)
	for k in 6:
		var y := h * (0.880 - 0.0215 * k)
		var x0 := -r + 0.06 + (w * 0.13 if n > 2 else 0.0)
		_face_q("trim", x0, x0 + (r - 0.06 - x0) * (0.95 if k % 2 == 0 else 0.55), y - 0.007, y + 0.007, f + 0.006, Color("dfe6f2"))
	# mặt đồng hồ
	_face_q("trim", -r, r, h * 0.545, h * 0.725, f, Color("e3e1d6") if n < 3 else Color("23262a"))
	for k in n:
		var x := -r + w * (k + 0.5) / n
		var cw := w / n
		_face_q("glass", x - cw * 0.40, x + cw * 0.12, h * 0.655, h * 0.708, f + 0.004, Color("6f7f74"))
		_face_q("glass", x - cw * 0.40, x + cw * 0.12, h * 0.595, h * 0.642, f + 0.004, Color("6f7f74"))
		_label(["158.300", "240.150", "96.420"][k], Vector3(x - cw * 0.14, h * 0.682, f + 0.012), Vector3.BACK, 0.05, cw * 0.46, Color("15191a"), 9.0)
		_digits.append(get_child(-1))
		_label(["7,85", "11,92", "4,63"][k], Vector3(x - cw * 0.14, h * 0.618, f + 0.012), Vector3.BACK, 0.05, cw * 0.46, Color("15191a"), 9.0)
		_digits.append(get_child(-1))
		for q in 2:
			_face_q("trim", x + cw * 0.17, x + cw * 0.40, h * (0.665 - 0.06 * q), h * (0.698 - 0.06 * q), f + 0.004, Color("f2f3f1"))
		var yy := h - 0.07 if n > 2 else h * 0.565
		_face_q("trim", x - 0.075, x + 0.075, yy - 0.05, yy + 0.05, z + (0.036 if n > 2 else 0.007), Color("eef0ef"))
		_label(str(grades[k][2]), Vector3(x, yy, z + (0.045 if n > 2 else 0.018)), Vector3.BACK, 0.075, 0.13, BLUE, 22.0, 5)
	# thân trắng: nhãn xăng, thẻ, mã QR, biểu tượng
	_face_q("trim", -r, r, 0.14, h * 0.535, f, Color("eff0ee"))
	for k in n:
		var x := -r + w * (k + 0.5) / n
		var cw := w / n * 0.92
		var y := h * (0.505 if n > 2 else 0.415)
		_face_q("trim", x - cw * 0.5, x + cw * 0.5, y - 0.055, y + 0.055, f + 0.004, grades[k][1])
		_label(grades[k][0], Vector3(x, y + 0.012, f + 0.012), Vector3.BACK, 0.05, cw * 0.92, Color.WHITE, 16.0, 4)
	if n < 3:
		for q: Array in [[-0.30, "VISA", Color("1f3f94")], [-0.02, "napas", Color("2a6fb0")], [0.24, "QR", Color("333333")]]:
			_label(q[1], Vector3(w * float(q[0]), h * 0.475, f + 0.012), Vector3.BACK, 0.05, w * 0.24, q[2], 10.0, 4)
	else:
		_face_q("trim", w * 0.10, w * 0.22, h * 0.30, h * 0.46, f + 0.004, Color("ffffff"))
		_label("VISA", Vector3(w * 0.16, h * 0.44, f + 0.012), Vector3.BACK, 0.045, w * 0.10, Color("1f3f94"), 10.0, 4)
		_label("napas", Vector3(w * 0.16, h * 0.405, f + 0.012), Vector3.BACK, 0.035, w * 0.10, Color("2a6fb0"), 10.0, 3)
		_qr(w * 0.16, h * 0.345, f + 0.008, w * 0.075)
	_logo(0.0 if n < 3 else -w * 0.02, h * (0.225 if n < 3 else 0.175), f, minf(w * 0.62, h * 0.29))
	if holster == "front":
		for k in n:
			var x := -r + w * (k + 0.5) / n + (-0.02 if k != 1 else 0.0) * w
			var hue: Color = grades[k][3]
			_face_q("trim", x - 0.17, x - 0.10, h * 0.275, h * 0.475, f + 0.005, grades[k][1])
			var zz := f + 0.07
			_nozzle(Vector3(x, h * 0.40, f + 0.004), hue, str(grades[k][0]).trim_prefix("XĂNG "), _digits.slice(k * 2, k * 2 + 2), [Vector3(x + 0.03, 0.42, zz + 0.10), Vector3(x + 0.12, 0.20, zz + 0.16), Vector3(x + 0.18, 0.40, zz + 0.09), Vector3(x + 0.15, h * 0.62, z + 0.05), Vector3(x + 0.13, h - 0.03, z + 0.03)])
	else:
		_on(Vector3(w * 0.5 + 0.05, 0, 0), PI * 0.5, func() -> void:
			_box3("trim", Vector3(-0.13, h * 0.36, 0.0), Vector3(0.13, h * 0.56, 0.02), Color("2b2f33"))
			_face_q("trim", -0.12, 0.12, h * 0.60, h * 0.68, 0.006, Color("3b4045"))
			for a in 3:
				for b in 4:
					_face_q("trim", -0.02 + 0.045 * a, 0.015 + 0.045 * a, h * (0.61 + 0.017 * b), h * (0.622 + 0.017 * b), 0.01, Color("e3e6e8"))
			_nozzle(Vector3(0, h * 0.46, 0.018), grades[n - 1][3], str(grades[n - 1][0]).trim_prefix("XĂNG "), _digits.slice(n * 2 - 2, n * 2), [Vector3(0.02, 0.46, 0.22), Vector3(0.05, 0.10, 0.34), Vector3(0.12, 0.16, 0.30), Vector3(0.16, 0.75, 0.13), Vector3(0.15, h * 0.75, 0.06), Vector3(0.13, h - 0.06, 0.03)]))


func _qr(x: float, y: float, z: float, s: float) -> void:
	_face_q("trim", x - s * 0.5, x + s * 0.5, y - s * 0.5, y + s * 0.5, z, Color.WHITE)
	var u := s / 9.0
	for i in 9:
		for j in 9:
			var corner := (i < 3 and j < 3) or (i < 3 and j > 5) or (i > 5 and j > 5)
			if (corner and not (i % 6 == 1 and j % 6 == 1)) or (not corner and (i * 7 + j * 5 + i * j) % 3 == 0):
				_face_q("bars", x - s * 0.5 + u * i, x - s * 0.5 + u * (i + 1), y - s * 0.5 + u * j, y - s * 0.5 + u * (j + 1), z + 0.002, Color("15171a"))


## Đảo trụ bơm bo tròn hai đầu, bó vỉa.
func _island(x0: float, x1: float, z0: float, z1: float, h: float, edge := Color("b39a72")) -> void:
	var r := (z1 - z0) * 0.5
	var zc := (z0 + z1) * 0.5
	var ring := []
	for k in 9:
		var a := PI * 0.5 - PI * k / 8.0
		ring.append(Vector3(x1 - r + cos(a) * r, 0, zc + sin(a) * r))
	for k in 9:
		var a := -PI * 0.5 - PI * k / 8.0
		ring.append(Vector3(x0 + r + cos(a) * r, 0, zc + sin(a) * r))
	var c := Vector3((x0 + x1) * 0.5, h, zc)
	var up := Vector3.UP * h
	for k in ring.size():
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % ring.size()]
		var n := (a + b) * 0.5 - Vector3(clampf(a.x, x0 + r, x1 - r), 0, zc)
		_quad("concrete", a - Vector3(0, 0.1, 0), b - Vector3(0, 0.1, 0), b + up, a + up, Vector3(n.x, 0, n.z).normalized(), edge)
		_tri("concrete", c, a + up, b + up, Vector3.UP, Color("a39d92"))
		_solid(a, b, b + up, a + up)
		_solid(c, a + up, b + up, c)


## Rãnh thu nước có lưới thép ngang dọc trục x.
func _drain(x0: float, x1: float, z: float, w := 0.34) -> void:
	_top_q("concrete", x0 - 0.06, x1 + 0.06, z - w * 0.5 - 0.06, z + w * 0.5 + 0.06, 0.012, Color("7f7b73"))
	_top_q("steel", x0, x1, z - w * 0.5, z + w * 0.5, 0.016, Color("17181a"))
	var n := roundi((x1 - x0) / 0.09)
	for k in n:
		var x := x0 + (x1 - x0) * (k + 0.5) / n
		_top_q("bars", x - 0.016, x + 0.016, z - w * 0.5, z + w * 0.5, 0.024, Color("83888b"))
	for e: float in [-0.5, 0.0, 0.5]:
		_top_q("steel", x0, x1, z + e * w - 0.014, z + e * w + 0.014, 0.026, Color("6f7478"))


## Biển tên cửa hàng hai mặt treo giữa hai cột: dải trắng tên công ty, mảng xanh bo góc có tên cửa hàng, địa chỉ, biểu tượng bên trái.
func _name_board(w: float, h: float, name_: String, addr: String, phone := "") -> void:
	_box3("trim", Vector3(-w * 0.5, 0, -0.06), Vector3(w * 0.5, h, 0.06), Color("f3f4f4"))
	for side in 2:
		_on(Vector3.ZERO, PI * side, func() -> void:
			var x0 := -w * 0.5 + h * 0.86
			var ring := PackedVector2Array([Vector2(x0, 0.0), Vector2(w * 0.5, 0.0), Vector2(w * 0.5, h * 0.74)])
			for k in 6:
				var a := PI * 0.5 + PI * 0.5 * k / 5.0
				ring.append(Vector2(x0 + h * 0.3, h * 0.44) + Vector2(cos(a), sin(a)) * h * 0.3)
			_poly("trim", ring, Vector2.ZERO, 1.0, 0.064, BLUE)
			_logo(-w * 0.5 + h * 0.43, h * 0.42, 0.062, h * 0.66)
			var xc := (x0 + w * 0.5) * 0.5 + h * 0.06
			var ww := w * 0.5 - x0 - h * 0.30
			_label("CÔNG TY TNHH MTV PETROLIMEX HẢI PHÒNG", Vector3(xc - h * 0.05, h * 0.87, 0.08), Vector3.BACK, h * 0.15, ww * 0.86, Color("23376f"), 60.0, 6)
			_label(name_, Vector3(xc, h * 0.47, 0.08), Vector3.BACK, h * 0.31, ww * (0.80 if phone != "" else 1.0), Color.WHITE, 140.0, 10)
			_label(addr, Vector3(xc - (ww * 0.17 if phone != "" else 0.0), h * 0.12, 0.08), Vector3.BACK, h * 0.105, ww * (0.62 if phone != "" else 0.98), Color.WHITE, 40.0, 4)
			if phone != "":
				_label(phone, Vector3(xc + ww * 0.335, h * 0.12, 0.08), Vector3.BACK, h * 0.105, ww * 0.30, Color.WHITE, 40.0, 4))


func _extinguisher(p: Vector3, s := 1.0) -> void:
	_turned("trim", p, [[0.0, 0.0], [0.085 * s, 0.0], [0.085 * s, 0.42 * s], [0.05 * s, 0.50 * s], [0.025 * s, 0.52 * s], [0.0, 0.56 * s]], 10, SIGNAL)
	_strut(p + Vector3(-0.05, 0.56, 0) * s, p + Vector3(0.09, 0.60, 0) * s, 0.022 * s, Color("26282b"))
	_hose([p + Vector3(0.03, 0.53, 0) * s, p + Vector3(0.13, 0.42, 0.02) * s, p + Vector3(0.10, 0.16, 0.03) * s], 0.011 * s)


func _drum(p: Vector3, r: float, h: float, col: Color) -> void:
	_turned("trim", p, [[r * 0.92, 0.0], [r, 0.04], [r, h * 0.34], [r * 1.03, h * 0.36], [r, h * 0.38], [r, h * 0.66], [r * 1.03, h * 0.68], [r, h * 0.70], [r, h * 0.93], [r * 0.6, h], [0.0, h]], 12, col)
	_turned("trim", p + Vector3(r * 0.45, h * 0.99, 0), [[0.045, 0.0], [0.045, 0.05], [0.0, 0.05]], 7, col.lightened(0.25))


## Ghế nhựa đỏ, xanh có tựa.
func _stool(p: Vector3, yaw: float, col: Color) -> void:
	_on(p, yaw, func() -> void:
		_box3("trim", Vector3(-0.21, 0.40, -0.20), Vector3(0.21, 0.44, 0.20), col)
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				_strut(Vector3(a * 0.20, 0.0, b * 0.20), Vector3(a * 0.17, 0.41, b * 0.16), 0.035, col.darkened(0.06))
			_strut(Vector3(a * 0.19, 0.42, -0.19), Vector3(a * 0.18, 0.82, -0.25), 0.03, col)
		for k in 4:
			_strut(Vector3(-0.18, 0.54 + 0.09 * k, -0.205 - 0.012 * k), Vector3(0.18, 0.54 + 0.09 * k, -0.205 - 0.012 * k), 0.035, col.lightened(0.04)))


## Kệ dầu nhờn: khung đỏ, các can nhiều màu; mặt +z.
func _oil_rack(x: float, z: float, w: float, h: float, tiers: int, col := SIGNAL) -> void:
	for s: float in [-1.0, 1.0]:
		for zz: float in [z - 0.18, z + 0.18]:
			_box3("trim", Vector3(x + s * w * 0.5 - 0.02, 0, zz - 0.02), Vector3(x + s * w * 0.5 + 0.02, h, zz + 0.02), col)
	var hues := [Color("e8e6de"), Color("2f62b0"), Color("d98324"), Color("2c2f33"), Color("b8302a"), Color("5b8f4a"), Color("d8b63c")]
	for t in tiers:
		var y := 0.12 + (h - 0.2) * t / tiers
		_box3("trim", Vector3(x - w * 0.5, y - 0.03, z - 0.2), Vector3(x + w * 0.5, y, z + 0.2), col.darkened(0.08))
		var tall := (h - 0.2) / tiers * 0.72
		var n := int(w / 0.17)
		for k in n:
			if _rng.randf() < 0.12:
				continue
			var hx := x - w * 0.5 + 0.09 + (w - 0.18) * k / maxf(n - 1, 1)
			var hue: Color = hues[(t * 3 + k / 3) % hues.size()]
			var hh := tall * _rng.randf_range(0.72, 1.0)
			_box3("trim", Vector3(hx - 0.06, y, z - 0.06), Vector3(hx + 0.06, y + hh * 0.86, z + 0.10), hue)
			_box3("bars", Vector3(hx - 0.045, y + hh * 0.2, z + 0.10), Vector3(hx + 0.045, y + hh * 0.6, z + 0.103), hue.lightened(0.45) if hue.v < 0.7 else BLUE)
			_box3("bars", Vector3(hx - 0.02, y + hh * 0.86, z), Vector3(hx + 0.02, y + hh, z + 0.04), Color("2b2d30"))
	_hit3(Vector3(x - w * 0.5, 0, z - 0.2), Vector3(x + w * 0.5, h, z + 0.2))


## Bình gas 12 kg xanh Petrolimex.
func _gas(p: Vector3, col := Color("2f63b5")) -> void:
	_turned("trim", p, [[0.13, 0.0], [0.15, 0.05], [0.155, 0.12], [0.155, 0.36], [0.12, 0.45], [0.04, 0.48], [0.0, 0.48]], 10, col)
	_turned("steel", p + Vector3(0, 0.44, 0), [[0.095, 0.0], [0.095, 0.13]], 10, col.darkened(0.15))


## Chùm đèn đường đơn cần cong (ảnh sân Cửa hàng 69).
func _yard_lamp(p: Vector3, yaw: float, h: float) -> void:
	_on(p, yaw, func() -> void:
		_tube(Vector3.ZERO, Vector3(0, h - 0.8, 0), 0.075, 0.05, Color("a9aeb0"), "steel", 8)
		var prev := Vector3(0, h - 0.8, 0)
		for k in range(1, 6):
			var a := PI * 0.5 * k / 5.0
			var q := Vector3((1.0 - cos(a)) * 1.5, h - 0.8 + sin(a) * 0.8, 0)
			_tube(prev, q, 0.04, 0.035, Color("a9aeb0"), "steel", 7)
			prev = q
		_box3("steel", prev + Vector3(-0.1, -0.03, -0.12), prev + Vector3(0.62, 0.07, 0.12), Color("c9cccd"))
		_box3("bulb", prev + Vector3(0.0, -0.045, -0.09), prev + Vector3(0.56, -0.03, 0.09), Color("fff2d6"))
		_box3("concrete", Vector3(-0.2, -0.05, -0.2), Vector3(0.2, 0.25, 0.2), Color("98948b"))
		_post_hit(Vector3.ZERO, 0.12, 3.0)
		_light(prev + Vector3(0.3, -0.5, 0), 15.0, Color("ffe9c4")))
