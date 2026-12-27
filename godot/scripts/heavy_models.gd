class_name HeavyModels
extends CarModels
## Xe khách, xe tải của bến phà theo các loại xe thấy trong ảnh người dùng Google Maps: xe khách ghế ngồi, tải thùng lửng chở hàng có khung,
## tải thùng kín, tải bạt xanh kiểu quân đội, xe bồn. Kiểu dáng chung, không nhãn hiệu, biển số để trắng. +Z là đầu xe.
## Màu sơn từng xe lấy từ INSTANCE_CUSTOM (COLOR.a = 1), xem shaders/car.gdshader.

const FRAME := Color(0.11, 0.115, 0.12, 0)
const SILVER := Color(0.70, 0.71, 0.72, 0)
const WHITE := Color(0.90, 0.90, 0.88, 0)
const AMBER := Color(0.93, 0.55, 0.12, 0)
enum {COACH, CARGO, BOX, TARP, TANKER}
const BULK := [Vector3(2.5, 3.2, 10.7), Vector3(2.3, 2.6, 7.7), Vector3(2.3, 3.1, 7.7), Vector3(2.35, 3.0, 7.7), Vector3(2.4, 3.1, 8.3)]


static func heavy(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == COACH:
		_coach(st)
	else:
		_lorry(st, kind)
	st.index()
	return st.commit()


## Vỏ xe từ các mặt cắt [z, nửa rộng, y dưới, y trên, độ ngả kính]. `hs` = cao độ các bậc (chân kính, đỉnh kính), kính nằm giữa hai bậc.
static func _shell(st: SurfaceTool, rows: Array, belt: float, head: float, skirt: Color, side_glass: Callable, front_glass: bool, back_glass: bool) -> void:
	var grid := []
	for r: Array in rows:
		var w: float = r[1]
		var half := [Vector2(w * 0.96, r[2]), Vector2(w, float(r[2]) + 0.22), Vector2(w, belt - 0.03), Vector2(w * 0.99, belt), Vector2(w * 0.955, head), Vector2(w * 0.90, float(r[3]) - 0.10), Vector2(w * 0.72, r[3]), Vector2(w * 0.3, float(r[3]) + 0.025)]
		var ring := []
		for q: Vector2 in half:
			ring.append(Vector3(q.x, q.y, float(r[0]) - float(r[4]) * maxf(0.0, q.y - belt)))
		for k in range(half.size() - 1, -1, -1):
			ring.append(Vector3(-ring[k].x, ring[k].y, ring[k].z))
		grid.append(ring)
	var nr := grid.size()
	var nc: int = grid[0].size()
	var nrm := []
	for i in nr:
		var row := []
		for k in nc:
			var dz: Vector3 = grid[mini(i + 1, nr - 1)][k] - grid[maxi(i - 1, 0)][k]
			var dk: Vector3 = grid[i][mini(k + 1, nc - 1)] - grid[i][maxi(k - 1, 0)]
			var n := dk.cross(dz).normalized()
			if n.dot(grid[i][k] - Vector3(0, 1.5, grid[i][k].z)) < 0.0:
				n = -n
			row.append(n)
		nrm.append(row)
	for i in nr - 1:
		for k in nc - 1:
			var side := mini(k, nc - 2 - k)
			var col := skirt if side == 0 else PAINT
			if side == 3 and side_glass.call(float(rows[i][0]), float(rows[i + 1][0])):
				col = GLASS
			_cell(st, [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]], [nrm[i][k], nrm[i][k + 1], nrm[i + 1][k + 1], nrm[i + 1][k]], Vector3(0, 1.5, (grid[i][k].z + grid[i + 1][k].z) * 0.5), col, col == GLASS)
	for e: Array in [[0, -1.0, back_glass], [nr - 1, 1.0, front_glass]]:
		var ring: Array = grid[e[0]]
		for k in nc / 2 - 1:
			_face(st, [ring[k], ring[k + 1], ring[nc - 2 - k], ring[nc - 1 - k]], Vector3(0, 1.4, ring[0].z - 2.0 * float(e[1])), GLASS if k == 3 and e[2] else (skirt if k == 0 else PAINT))


## Bánh xe nặng: lốp gai, vành lõm, moay-ơ tám ốc.
static func _big_wheel(st: SurfaceTool, c: Vector3, s: float, r: float, w: float, twin := false) -> void:
	const N := 18
	var x := Vector3(s, 0, 0)
	for t in (2 if twin else 1):
		var o := c - x * (w * 1.12 * t)
		for k in N:
			var e0 := Vector3(0, sin(TAU * k / N), cos(TAU * k / N))
			var e1 := Vector3(0, sin(TAU * (k + 1) / N), cos(TAU * (k + 1) / N))
			_cell(st, [o + e0 * r - x * w * 0.5, o + e1 * r - x * w * 0.5, o + e1 * r + x * w * 0.5, o + e0 * r + x * w * 0.5], [e0, e1, e1, e0], o, TYRE if k % 2 else Color(0.075, 0.075, 0.075, 0), false)
			if t == 0:
				var f := o + x * w * 0.5
				_face(st, [f + e0 * r, f + e1 * r, f + e1 * r * 0.62 + x * 0.012, f + e0 * r * 0.62 + x * 0.012], o, TYRE)
				_face(st, [f + e0 * r * 0.62 + x * 0.012, f + e1 * r * 0.62 + x * 0.012, f + e1 * r * 0.50 - x * 0.07, f + e0 * r * 0.50 - x * 0.07], o, SILVER)
				_face(st, [f + e0 * r * 0.50 - x * 0.07, f + e1 * r * 0.50 - x * 0.07, f + e1 * 0.01 - x * 0.05, f + e0 * 0.01 - x * 0.05], o - x, SILVER if k % 3 else Color(0.38, 0.39, 0.40, 0))
	var hub := c + x * (w * 0.5 - 0.02)
	_slab(st, hub, Vector3(0.10, r * 0.30, r * 0.30), FRAME)
	for k in 8:
		var a := TAU * k / 8.0
		_slab(st, hub + Vector3(-s * 0.025, sin(a) * r * 0.33, cos(a) * r * 0.33), Vector3(0.05, 0.035, 0.035), CHROME)


## Vòm bánh tối và viền trên thân xe tại z.
static func _arch(st: SurfaceTool, x: float, r: float, z: float) -> void:
	const N := 10
	for k in N:
		var a := PI * k / N
		var b := PI * (k + 1) / N
		var p := Vector3(x, r + sin(a) * (r + 0.10), z + cos(a) * (r + 0.12))
		var q := Vector3(x, r + sin(b) * (r + 0.10), z + cos(b) * (r + 0.12))
		_face(st, [p, q, Vector3(x, r * 0.9, q.z), Vector3(x, r * 0.9, p.z)], Vector3(0, 1, z), Color(0.05, 0.05, 0.055, 0))
		_rod(st, p, q, 0.035, FRAME)


static func _wiper(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	_rod(st, a, b, 0.018, TRIM)
	var up := Vector3(0, 0.30, -0.06)
	_rod(st, b - up, b + up, 0.014, TRIM)


static func _coach(st: SurfaceTool) -> void:
	const L := 5.32
	var rows := [[-L, 1.06, 0.55, 3.02, 0.03], [-5.26, 1.18, 0.45, 3.10, 0.03], [-5.02, 1.235, 0.36, 3.14, 0.02], [-1.7, 1.25, 0.34, 3.15, 0.0], [1.7, 1.25, 0.34, 3.15, 0.0], [4.62, 1.25, 0.34, 3.14, 0.02], [5.02, 1.235, 0.34, 3.10, 0.10], [5.26, 1.16, 0.38, 3.02, 0.17], [L + 0.02, 1.02, 0.46, 2.94, 0.19]]
	_shell(st, rows, 1.42, 2.62, Color(0.20, 0.21, 0.22, 0), func(a: float, b: float) -> bool: return a > -5.1, true, true)
	for s: float in [-1.0, 1.0]:
		for z: float in [-4.1, -2.75, -1.4, -0.05, 1.3, 2.65]: # khe kính, thanh cửa lùa
			_rod(st, Vector3(s * 1.245, 1.42, z), Vector3(s * 1.20, 2.62, z), 0.045, TRIM)
			_rod(st, Vector3(s * 1.208, 2.34, z + 0.05), Vector3(s * 1.208, 2.34, z + 1.3), 0.018, FRAME)
		for z: float in [-4.72, -2.05, -0.95, 0.15, 1.25, 2.35]: # nắp khoang hành lý, tay nắm
			_rod(st, Vector3(s * 1.254, 0.56, z), Vector3(s * 1.254, 1.18, z), 0.010, FRAME)
			_slab(st, Vector3(s * 1.256, 1.08, z + 0.14), Vector3(0.02, 0.035, 0.14), CHROME)
		_rod(st, Vector3(s * 1.254, 1.19, -5.0), Vector3(s * 1.254, 1.19, 4.6), 0.016, CHROME)
		# mảng màu vát chéo hai bên thân
		for q: Array in [[-4.9, -1.9, 0.60, WHITE], [-3.9, -1.1, 0.85, Color(0.16, 0.24, 0.38, 0)]]:
			_face(st, [Vector3(s * 1.2525, 0.58, q[0]), Vector3(s * 1.2525, 0.58, float(q[0]) + float(q[2])), Vector3(s * 1.2525, 1.38, float(q[1]) + float(q[2])), Vector3(s * 1.2525, 1.38, q[1])], Vector3(0, 1, q[0]), q[3])
		for z: float in [-3.25, 3.35]:
			_arch(st, s * 1.256, 0.49, z)
			_big_wheel(st, Vector3(s * 1.09, 0.49, z), s, 0.49, 0.27, z < 0.0)
		# gương tai thỏ
		_beam(st, Vector3(s * 1.10, 2.86, 5.02), Vector3(s * 1.42, 2.72, 5.42), 0.05, 0.05, TRIM)
		_slab(st, Vector3(s * 1.42, 2.40, 5.44), Vector3(0.20, 0.52, 0.12), PAINT)
		_slab(st, Vector3(s * 1.42, 2.40, 5.375), Vector3(0.16, 0.46, 0.012), GLASS)
		# cụm đèn trước, xi nhan, đèn sương mù
		_slab(st, Vector3(s * 0.80, 0.98, 5.30), Vector3(0.44, 0.20, 0.10), LAMP)
		_slab(st, Vector3(s * 1.07, 0.98, 5.20), Vector3(0.16, 0.17, 0.12), AMBER)
		_slab(st, Vector3(s * 0.80, 0.62, 5.34), Vector3(0.20, 0.10, 0.05), LAMP)
		# đèn hậu dọc
		for k in 3:
			_slab(st, Vector3(s * 1.05, 1.00 + 0.24 * k, -5.29), Vector3(0.18, 0.20, 0.07), [TAIL, AMBER, TAIL][k])
		for z: float in [-4.6, -1.5, 1.5, 4.2]:
			_slab(st, Vector3(s * 1.18, 2.93, z), Vector3(0.05, 0.05, 0.10), AMBER)
		_wiper(st, Vector3(s * 0.12, 1.42, 5.38), Vector3(s * 0.55, 1.88, 5.29))
	# cửa khách gập, bên phải xe
	_slab(st, Vector3(-1.248, 1.62, 4.22), Vector3(0.02, 2.24, 0.92), TRIM)
	for z: float in [4.0, 4.44]:
		_slab(st, Vector3(-1.262, 1.62, z), Vector3(0.012, 2.08, 0.36), GLASS)
	_rod(st, Vector3(-1.275, 1.1, 4.22), Vector3(-1.275, 1.9, 4.22), 0.025, CHROME)
	_slab(st, Vector3(1.247, 2.0, 4.20), Vector3(0.02, 1.16, 0.9), GLASS) # cửa kính lái
	# mặt trước: bảng tuyến, lưới, cản, biển số; giữa kính lái có nẹp
	_slab(st, Vector3(0, 2.74, 5.08), Vector3(1.5, 0.20, 0.06), Color(0.10, 0.09, 0.07, 0))
	for k in 9:
		_slab(st, Vector3(-0.56 + 0.14 * k, 2.74, 5.115), Vector3(0.09, 0.09, 0.01), AMBER)
	_rod(st, Vector3(0, 1.42, 5.36), Vector3(0, 2.62, 5.14), 0.022, TRIM)
	for k in 3:
		_slab(st, Vector3(0, 0.90 + 0.09 * k, 5.35), Vector3(0.95, 0.045, 0.04), TRIM if k % 2 == 0 else CHROME)
	_slab(st, Vector3(0, 0.56, 5.33), Vector3(2.0, 0.24, 0.12), Color(0.20, 0.21, 0.22, 0))
	_slab(st, Vector3(0, 0.60, 5.40), Vector3(0.50, 0.12, 0.012), PLATE)
	# mặt sau: lưới khoang máy, biển, cản
	for k in 6:
		_slab(st, Vector3(0, 0.82 + 0.085 * k, -5.33), Vector3(1.3, 0.04, 0.03), FRAME)
	_slab(st, Vector3(0, 0.66, -5.345), Vector3(0.42, 0.18, 0.012), PLATE)
	_slab(st, Vector3(0, 0.48, -5.30), Vector3(2.1, 0.20, 0.14), Color(0.20, 0.21, 0.22, 0))
	# nóc: máy lạnh, cửa thoát hiểm, gờ dọc
	_loft(st, [[-2.6, 0.55, 3.12, 3.22], [-2.35, 0.80, 3.12, 3.36], [0.3, 0.80, 3.12, 3.36], [0.65, 0.55, 3.12, 3.22]], WHITE)
	for k in 7:
		_slab(st, Vector3(0, 3.365, -2.0 + 0.32 * k), Vector3(1.0, 0.012, 0.10), FRAME)
	for z: float in [-3.7, 2.5]:
		_slab(st, Vector3(0, 3.19, z), Vector3(0.75, 0.07, 0.75), SILVER)


static func _lorry(st: SurfaceTool, kind: int) -> void:
	# ca-bin đầu bằng
	var rows := [[1.78, 1.04, 0.62, 2.50, 0.0], [1.84, 1.07, 0.60, 2.56, 0.0], [3.22, 1.07, 0.58, 2.58, 0.02], [3.56, 1.06, 0.58, 2.54, 0.20], [3.74, 1.00, 0.60, 2.46, 0.30], [3.80, 0.92, 0.66, 2.38, 0.33]]
	_shell(st, rows, 1.46, 2.24, FRAME, func(a: float, b: float) -> bool: return a > 2.0 or b > 3.0, true, true)
	const X := 1.075
	for s: float in [-1.0, 1.0]:
		_slab(st, Vector3(s * 1.045, 1.86, 2.04), Vector3(0.05, 0.86, 0.36), PAINT) # trụ B
		for z: float in [2.24, 3.22]:
			_rod(st, Vector3(s * (X + 0.002), 0.84, z), Vector3(s * (X + 0.002), 1.45, z), 0.010, TRIM)
		_rod(st, Vector3(s * (X + 0.002), 0.84, 2.24), Vector3(s * (X + 0.002), 0.84, 3.22), 0.010, TRIM)
		_slab(st, Vector3(s * 1.09, 1.28, 2.40), Vector3(0.03, 0.04, 0.20), TRIM)
		_slab(st, Vector3(s * 1.0, 0.45, 2.62), Vector3(0.24, 0.05, 0.42), FRAME) # bậc lên xuống
		for h: float in [2.18, 1.62]:
			_rod(st, Vector3(s * 1.0, h, 3.42), Vector3(s * 1.26, h - 0.04, 3.52), 0.022, TRIM)
		_slab(st, Vector3(s * 1.27, 1.88, 3.53), Vector3(0.17, 0.50, 0.06), TRIM)
		_slab(st, Vector3(s * 1.27, 1.88, 3.495), Vector3(0.14, 0.45, 0.012), GLASS)
		_slab(st, Vector3(s * 0.74, 0.92, 3.80), Vector3(0.32, 0.20, 0.07), LAMP)
		_slab(st, Vector3(s * 0.97, 0.92, 3.74), Vector3(0.10, 0.18, 0.10), AMBER)
		_wiper(st, Vector3(s * 0.10, 1.46, 3.83), Vector3(s * 0.45, 1.82, 3.70))
		_arch(st, s * 1.078, 0.44, 2.72)
		_big_wheel(st, Vector3(s * 0.94, 0.44, 2.72), s, 0.44, 0.24)
		_big_wheel(st, Vector3(s * 0.98, 0.44, -2.45), s, 0.44, 0.24, true)
		_slab(st, Vector3(s * 0.88, 0.95, -2.45), Vector3(0.62, 0.03, 1.05), FRAME) # chắn bùn sau
		_slab(st, Vector3(s * 0.88, 0.55, -3.05), Vector3(0.56, 0.52, 0.02), TRIM)
		_slab(st, Vector3(s * 0.38, 0.74, -0.9), Vector3(0.08, 0.20, 5.8), FRAME) # khung sát-xi
		for z: float in [-1.55, 1.25]: # chắn hông
			_rod(st, Vector3(s * 1.0, 0.88, z), Vector3(s * 1.0, 0.42, z), 0.04, SILVER)
		for h: float in [0.46, 0.66]:
			_rod(st, Vector3(s * 1.0, h, -1.6), Vector3(s * 1.0, h, 1.3), 0.045, SILVER)
		_slab(st, Vector3(s * 0.82, 0.74, -3.88), Vector3(0.34, 0.13, 0.05), TAIL)
		_slab(st, Vector3(s * 0.58, 0.74, -3.88), Vector3(0.10, 0.12, 0.05), AMBER)
	for k in 4:
		_slab(st, Vector3(0, 0.92 + 0.10 * k, 3.815), Vector3(1.1, 0.05, 0.035), TRIM if k % 2 == 0 else SILVER)
	_slab(st, Vector3(0, 0.62, 3.82), Vector3(2.0, 0.22, 0.12), Color(0.30, 0.31, 0.32, 0))
	_slab(st, Vector3(0, 0.63, 3.885), Vector3(0.48, 0.12, 0.012), PLATE)
	_slab(st, Vector3(0, 0.52, -3.90), Vector3(0.40, 0.17, 0.012), PLATE)
	_slab(st, Vector3(0, 0.66, -3.86), Vector3(2.0, 0.10, 0.08), Color(0.75, 0.14, 0.10, 0))
	for k in 5:
		_slab(st, Vector3(-0.7 + 0.35 * k, 2.60, 3.24), Vector3(0.10, 0.05, 0.06), AMBER)
	# bình dầu, bình hơi, bánh dự phòng, ống xả
	_rod(st, Vector3(0.78, 0.62, 0.2), Vector3(0.78, 0.62, 1.1), 0.42, SILVER)
	_rod(st, Vector3(-0.74, 0.60, 0.5), Vector3(-0.74, 0.60, 1.1), 0.26, FRAME)
	_ring(st, Vector3(-0.70, 0.62, -0.7), 0.40, 0.22, 0.10, TYRE)
	_rod(st, Vector3(-0.5, 0.42, 1.2), Vector3(-0.5, 0.42, -0.4), 0.10, FRAME)
	match kind:
		CARGO:
			_cargo(st)
		BOX:
			_box_body(st)
		TARP:
			_tarp(st)
		TANKER:
			_tanker(st)


static func _cargo(st: SurfaceTool) -> void:
	_slab(st, Vector3(0, 0.94, -1.12), Vector3(2.2, 0.10, 5.44), FRAME)
	for s: float in [-1.0, 1.0]:
		for q in 3: # bửng ba tấm mỗi bên, bản lề, chốt
			var z := -2.95 + 1.82 * q
			_slab(st, Vector3(s * 1.11, 1.27, z), Vector3(0.05, 0.56, 1.74), PAINT)
			for h: float in [1.10, 1.44]:
				_slab(st, Vector3(s * 1.14, h, z), Vector3(0.02, 0.05, 1.66), PAINT)
			for e: float in [-0.6, 0.6]:
				_slab(st, Vector3(s * 1.15, 1.02, z + e), Vector3(0.03, 0.16, 0.07), FRAME)
		for q in 4: # khung cao phía trên
			var z := -3.80 + 1.785 * q
			_rod(st, Vector3(s * 1.09, 0.95, z), Vector3(s * 1.09, 2.50, z), 0.06, FRAME)
		for h: float in [1.80, 2.05, 2.30, 2.50]:
			_rod(st, Vector3(s * 1.09, h, -3.82), Vector3(s * 1.09, h, 1.56), 0.035, SILVER)
	for z: float in [-3.82, 1.56]:
		_slab(st, Vector3(0, 1.27, z), Vector3(2.2, 0.56, 0.05), PAINT)
		for h: float in [1.80, 2.05, 2.30, 2.50]:
			_rod(st, Vector3(-1.09, h, z), Vector3(1.09, h, z), 0.035, SILVER)
	# hàng: thùng giấy, két, bao tải chằng dây
	var tone := [Color(0.68, 0.53, 0.34, 0), Color(0.62, 0.47, 0.30, 0), Color(0.73, 0.60, 0.42, 0)]
	for i in 5:
		for j in 3:
			for h in 2 + (i * 5 + j * 3) % 2:
				var c := Vector3(-0.68 + 0.68 * j, 1.22 + 0.46 * h, -0.55 + 0.46 * i)
				_slab(st, c, Vector3(0.64, 0.44, 0.44), tone[(i + j * 2 + h) % 3])
				_slab(st, c + Vector3(0, 0.222, 0), Vector3(0.64, 0.004, 0.06), Color(0.82, 0.76, 0.60, 0))
	for i in 4:
		for h in 2:
			var z := -3.60 + 0.72 * i
			var y := 1.0 + 0.24 * h
			_loft(st, [[z, 0.16, y + 0.06, y + 0.18], [z + 0.12, 0.30, y, y + 0.24], [z + 0.58, 0.30, y, y + 0.25], [z + 0.68, 0.16, y + 0.06, y + 0.18]], Color(0.80, 0.78, 0.70, 0))
			for x: float in [-0.68, 0.68]:
				_slab(st, Vector3(x, y + 0.11, z + 0.36), Vector3(0.56, 0.20, 0.62), Color(0.78, 0.76, 0.68, 0) if (i + h) % 2 else Color(0.40, 0.55, 0.42, 0))
	for z: float in [-0.2, 0.7]:
		_rod(st, Vector3(-1.09, 1.55, z), Vector3(-0.9, 2.42, z), 0.018, AMBER)
		_rod(st, Vector3(-0.9, 2.42, z), Vector3(0.9, 2.42, z), 0.018, AMBER)
		_rod(st, Vector3(0.9, 2.42, z), Vector3(1.09, 1.55, z), 0.018, AMBER)


static func _box_body(st: SurfaceTool) -> void:
	const A := -3.84
	const B := 1.58
	_slab(st, Vector3(0, 1.98, (A + B) * 0.5), Vector3(2.18, 2.06, B - A), WHITE)
	for s: float in [-1.0, 1.0]:
		for k in 26: # sóng tôn dọc
			_slab(st, Vector3(s * 1.095, 1.98, A + 0.16 + 0.204 * k), Vector3(0.03, 1.86, 0.10), Color(0.86, 0.86, 0.85, 0))
		for h: float in [0.98, 2.98]:
			_slab(st, Vector3(s * 1.10, h, (A + B) * 0.5), Vector3(0.07, 0.10, B - A + 0.04), SILVER)
		for z: float in [A, B]:
			_slab(st, Vector3(s * 1.09, 1.98, z), Vector3(0.09, 2.10, 0.09), SILVER)
		for z: float in [-3.3, -0.9, 1.3]:
			_slab(st, Vector3(s * 1.142, 0.98, z), Vector3(0.012, 0.05, 0.16), Color(0.80, 0.10, 0.07, 0))
	for x: float in [-0.52, 0.52]: # hai cánh cửa sau
		_slab(st, Vector3(x, 1.98, A - 0.02), Vector3(1.0, 1.90, 0.04), Color(0.88, 0.88, 0.86, 0))
		for e: float in [-0.22, 0.22]:
			_rod(st, Vector3(x + e, 1.04, A - 0.06), Vector3(x + e, 2.92, A - 0.06), 0.032, SILVER)
			_slab(st, Vector3(x + e * 0.5, 1.52, A - 0.07), Vector3(0.22, 0.035, 0.03), CHROME)
		for h: float in [1.25, 1.95, 2.65]:
			_slab(st, Vector3(signf(x) * 1.03, h, A - 0.05), Vector3(0.14, 0.09, 0.03), FRAME)


static func _tarp(st: SurfaceTool) -> void:
	var canvas := Color(0.27, 0.32, 0.22, 0)
	_slab(st, Vector3(0, 0.94, -1.12), Vector3(2.2, 0.10, 5.44), FRAME)
	for s: float in [-1.0, 1.0]:
		_slab(st, Vector3(s * 1.11, 1.25, -1.12), Vector3(0.05, 0.52, 5.44), PAINT)
		for k in 7:
			_slab(st, Vector3(s * 1.145, 1.25, -3.72 + 0.865 * k), Vector3(0.03, 0.54, 0.07), PAINT)
			_rod(st, Vector3(s * 1.15, 1.62, -3.3 + 0.865 * k), Vector3(s * 1.17, 1.16, -3.3 + 0.865 * k), 0.014, Color(0.72, 0.66, 0.50, 0)) # dây chằng
	_slab(st, Vector3(0, 1.25, -3.84), Vector3(2.2, 0.52, 0.05), PAINT)
	# bạt phủ trên sáu khung vòm, võng giữa các khung
	var rows := []
	for k in 13:
		var sag := 0.0 if k % 2 == 0 else 0.055
		rows.append([-3.84 + 0.4525 * k, sag])
	var ring := func(r: Array) -> Array:
		var out := []
		for q: Vector2 in [Vector2(1.14, 1.42), Vector2(1.13, 2.20), Vector2(1.08, 2.52), Vector2(0.86, 2.78), Vector2(0.45, 2.90), Vector2(0, 2.93), Vector2(-0.45, 2.90), Vector2(-0.86, 2.78), Vector2(-1.08, 2.52), Vector2(-1.13, 2.20), Vector2(-1.14, 1.42)]:
			out.append(Vector3(q.x - signf(q.x) * float(r[1]) * 0.8, q.y - (float(r[1]) if q.y > 2.3 else 0.0), r[0]))
		return out
	for i in rows.size() - 1:
		var a: Array = ring.call(rows[i])
		var b: Array = ring.call(rows[i + 1])
		for k in a.size() - 1:
			_cell(st, [a[k], a[k + 1], b[k + 1], b[k]], [(a[k] - Vector3(0, 1.8, a[k].z)).normalized(), (a[k + 1] - Vector3(0, 1.8, a[k].z)).normalized(), (b[k + 1] - Vector3(0, 1.8, b[k].z)).normalized(), (b[k] - Vector3(0, 1.8, b[k].z)).normalized()], Vector3(0, 1.8, (a[k].z + b[k].z) * 0.5), canvas if (i + k) % 5 else canvas.darkened(0.12), false)
	for e: Array in [[0, 1.0], [rows.size() - 1, -1.0]]:
		var a: Array = ring.call(rows[e[0]])
		for k in range(1, a.size() - 2, 2):
			_face(st, [Vector3(0, 1.42, a[0].z), a[k - 1], a[k], a[k + 1]], Vector3(0, 1.8, a[0].z + float(e[1])), canvas.darkened(0.25))
			_face(st, [Vector3(0, 1.42, a[0].z), a[k + 1], a[k + 1], a[mini(k + 2, a.size() - 1)]], Vector3(0, 1.8, a[0].z + float(e[1])), canvas.darkened(0.25))


static func _tanker(st: SurfaceTool) -> void:
	# bồn trụ, đáy tròn, lối đi trên nóc, thang sau, ống xả liệu
	const K := 20
	const Y := 1.92
	var rows := [[-3.95, 0.30], [-3.86, 0.72], [-3.62, 0.98], [-3.3, 1.04], [1.05, 1.04], [1.32, 0.98], [1.52, 0.72], [1.60, 0.30]]
	for i in rows.size() - 1:
		for k in K:
			var e0 := Vector3(cos(TAU * k / K), sin(TAU * k / K) * 0.94, 0)
			var e1 := Vector3(cos(TAU * (k + 1) / K), sin(TAU * (k + 1) / K) * 0.94, 0)
			var a := Vector3(0, Y, rows[i][0])
			var b := Vector3(0, Y, rows[i + 1][0])
			var n := Vector3(0, 0, (float(rows[i][1]) - float(rows[i + 1][1])))
			_cell(st, [a + e0 * rows[i][1], a + e1 * rows[i][1], b + e1 * rows[i + 1][1], b + e0 * rows[i + 1][1]], [(e0 + n * 2.0).normalized(), (e1 + n * 2.0).normalized(), (e1 + n * 2.0).normalized(), (e0 + n * 2.0).normalized()], (a + b) * 0.5, SILVER, false)
	for k in range(0, K, 2):
		for e: Array in [[0, 1.0], [rows.size() - 1, -1.0]]:
			var a := Vector3(0, Y, rows[e[0]][0])
			var p := []
			for q in 3:
				p.append(a + Vector3(cos(TAU * (k + q) / K), sin(TAU * (k + q) / K) * 0.94, 0) * float(rows[e[0]][1]))
			_face(st, [a, p[0], p[1], p[2]], a + Vector3(0, 0, e[1]), SILVER)
	for z: float in [-3.1, -2.0, -0.9, 0.2, 1.0]: # đai
		for k in K:
			var a := TAU * k / K
			var b := TAU * (k + 1) / K
			_beam(st, Vector3(cos(a) * 1.05, Y + sin(a) * 0.99, z), Vector3(cos(b) * 1.05, Y + sin(b) * 0.99, z), 0.05, 0.03, Color(0.52, 0.53, 0.54, 0))
	for s: float in [-1.0, 1.0]:
		_face(st, [Vector3(s * 1.052, Y - 0.16, -3.2), Vector3(s * 1.052, Y - 0.16, 1.0), Vector3(s * 1.052, Y + 0.12, 1.0), Vector3(s * 1.052, Y + 0.12, -3.2)], Vector3(0, Y, -1), PAINT)
		for z: float in [-2.6, -0.8, 0.9]:
			_slab(st, Vector3(s * 0.55, 0.98, z), Vector3(0.24, 0.32, 0.30), FRAME)
		_rod(st, Vector3(s * 0.30, 2.95, -3.0), Vector3(s * 0.30, 2.95, 0.9), 0.03, SILVER)
		_rod(st, Vector3(s * 0.20, 0.9, -3.98), Vector3(s * 0.20, 2.95, -3.92), 0.035, SILVER)
	for k in 8:
		_rod(st, Vector3(-0.20, 1.0 + 0.24 * k, -3.98), Vector3(0.20, 1.0 + 0.24 * k, -3.98), 0.028, SILVER)
	_slab(st, Vector3(0, 2.91, -1.05), Vector3(0.52, 0.02, 3.9), FRAME)
	for z: float in [-2.2, -0.1]:
		_slab(st, Vector3(0, 2.97, z), Vector3(0.46, 0.12, 0.46), SILVER)
		_slab(st, Vector3(0, 3.05, z), Vector3(0.36, 0.04, 0.05), FRAME)
	_rod(st, Vector3(0.6, 0.72, -3.7), Vector3(0.6, 0.72, -1.7), 0.13, FRAME)
	_slab(st, Vector3(0.6, 0.72, -3.78), Vector3(0.20, 0.20, 0.10), TAIL)
