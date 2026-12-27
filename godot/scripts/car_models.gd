class_name CarModels
extends RefCounted
## Ô tô, xe máy dựng kỹ cho bến phà: vỏ xe cong mượt nối từ các mặt cắt ngang, kính, trụ cửa, khe cửa, đèn, lưới tản nhiệt, mâm năm chấu.
## Trục +Z là đầu xe. Kiểu dáng chung (sedan, SUV, hatchback, bán tải, xe 16 chỗ), không phải mẫu xe thật, không có nhãn hiệu, biển số để trắng.
## Màu: COLOR.a = 1 là phần sơn (màu lấy từ INSTANCE_CUSTOM), 0 giữ COLOR.rgb (shaders/car.gdshader).

const GLASS := Color(0.12, 0.16, 0.22, 0)
const TYRE := Color(0.06, 0.06, 0.06, 0)
const TRIM := Color(0.09, 0.09, 0.10, 0)
const RIM := Color(0.62, 0.63, 0.65, 0)
const CHROME := Color(0.78, 0.79, 0.80, 0)
const LAMP := Color(0.93, 0.94, 0.90, 0)
const TAIL := Color(0.80, 0.07, 0.05, 0)
const PAINT := Color(1, 1, 1, 1)
const PLATE := Color(0.88, 0.88, 0.86, 0)

## Mỗi hàng: [z, nửa rộng thân, cao vai, cao mui, nửa rộng mui]. Mui bằng vai: nắp ca-pô hoặc cốp.
const BODY := [
	[[-2.22, 0.76, 0.80, 0.81, 0.62], [-2.18, 0.83, 0.96, 0.98, 0.66], [-2.05, 0.87, 1.02, 1.04, 0.68], [-1.72, 0.885, 1.03, 1.06, 0.66], [-0.98, 0.90, 1.00, 1.40, 0.56], [-0.55, 0.90, 0.98, 1.455, 0.575], [-0.05, 0.90, 0.965, 1.47, 0.585], [0.38, 0.90, 0.95, 1.425, 0.57], [1.18, 0.89, 0.92, 0.95, 0.68], [1.62, 0.88, 0.86, 0.90, 0.68], [2.02, 0.85, 0.77, 0.80, 0.64], [2.20, 0.77, 0.66, 0.68, 0.56], [2.25, 0.70, 0.56, 0.57, 0.5]],
	[[-2.30, 0.80, 0.92, 0.94, 0.66], [-2.26, 0.88, 1.08, 1.12, 0.70], [-2.18, 0.91, 1.13, 1.18, 0.68], [-1.80, 0.93, 1.13, 1.66, 0.62], [-1.30, 0.94, 1.12, 1.725, 0.635], [-0.40, 0.94, 1.10, 1.745, 0.64], [0.15, 0.94, 1.085, 1.71, 0.63], [0.52, 0.94, 1.075, 1.64, 0.61], [1.16, 0.93, 1.05, 1.09, 0.74], [1.70, 0.92, 1.00, 1.05, 0.74], [2.10, 0.89, 0.92, 0.96, 0.70], [2.28, 0.82, 0.80, 0.83, 0.62], [2.33, 0.76, 0.68, 0.69, 0.56]],
	[[-1.80, 0.72, 0.84, 0.86, 0.58], [-1.76, 0.79, 0.98, 1.02, 0.62], [-1.68, 0.81, 1.02, 1.08, 0.60], [-1.30, 0.83, 1.02, 1.45, 0.545], [-0.90, 0.84, 1.00, 1.505, 0.555], [-0.20, 0.84, 0.98, 1.525, 0.56], [0.20, 0.84, 0.965, 1.49, 0.55], [0.42, 0.84, 0.955, 1.44, 0.54], [1.02, 0.83, 0.93, 0.97, 0.64], [1.38, 0.82, 0.88, 0.92, 0.64], [1.64, 0.79, 0.79, 0.82, 0.60], [1.78, 0.72, 0.68, 0.70, 0.52], [1.82, 0.66, 0.58, 0.59, 0.46]],
	[[-2.62, 0.86, 1.06, 1.07, 0.80], [-2.58, 0.92, 1.12, 1.13, 0.84], [-2.40, 0.93, 1.12, 1.13, 0.84], [-1.02, 0.93, 1.12, 1.13, 0.84], [-0.92, 0.94, 1.12, 1.70, 0.62], [-0.50, 0.94, 1.11, 1.775, 0.635], [0.10, 0.94, 1.10, 1.79, 0.64], [0.72, 0.94, 1.09, 1.72, 0.62], [1.38, 0.93, 1.08, 1.12, 0.76], [1.95, 0.92, 1.04, 1.09, 0.76], [2.40, 0.90, 0.97, 1.00, 0.72], [2.58, 0.84, 0.84, 0.86, 0.66], [2.62, 0.78, 0.70, 0.71, 0.60]],
	[[-2.92, 0.92, 1.18, 2.30, 0.74], [-2.88, 0.97, 1.22, 2.42, 0.78], [-2.60, 0.99, 1.24, 2.47, 0.80], [-1.60, 1.00, 1.24, 2.49, 0.81], [-0.55, 1.00, 1.24, 2.49, 0.81], [0.50, 1.00, 1.24, 2.49, 0.81], [1.10, 1.00, 1.24, 2.44, 0.79], [1.40, 1.00, 1.23, 2.34, 0.77], [2.12, 0.99, 1.20, 1.28, 0.80], [2.52, 0.97, 1.10, 1.16, 0.78], [2.80, 0.92, 0.96, 1.00, 0.72], [2.90, 0.86, 0.80, 0.82, 0.66], [2.93, 0.80, 0.66, 0.67, 0.60]],
]
## [bán kính bánh, z trục trước, z trục sau, chỉ số hàng chân kính lái, hàng đầu kính lái, hàng đầu kính hậu, hàng chân kính hậu, các trụ cửa z]
const SPEC := [
	[0.325, 1.36, -1.36, 8, 7, 4, 3, [-0.10], 0.22],
	[0.375, 1.42, -1.40, 8, 7, 3, 2, [0.05, -1.20], 0.30],
	[0.300, 1.18, -1.16, 8, 7, 3, 2, [-0.02], 0.22],
	[0.385, 1.60, -1.58, 8, 7, 4, 3, [0.18], 0.34],
	[0.345, 1.86, -1.78, 8, 7, 1, 0, [1.02, -0.02, -1.08, -2.05], 0.28],
]
const SIZE := [Vector3(1.8, 1.45, 4.5), Vector3(1.88, 1.75, 4.66), Vector3(1.68, 1.5, 3.64), Vector3(1.88, 1.78, 5.24), Vector3(2.0, 2.48, 5.86)]


static func mesh(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = BODY[kind]
	var sp: Array = SPEC[kind]
	var low: float = sp[8]
	# vỏ: mỗi mặt cắt 2 x 8 điểm, pháp tuyến mượt theo lưới
	var grid := []
	for r: Array in rows:
		var w: float = r[1]
		var b: float = r[2]
		var t: float = r[3]
		var rw: float = r[4]
		var end := absf(r[0]) > absf(float(rows[0][0])) - 0.12 or absf(r[0]) > absf(float(rows[-1][0])) - 0.12
		var y0 := low + (0.10 if end else 0.0)
		var half := [Vector2(w * 0.90, y0), Vector2(w * 0.985, y0 + 0.13), Vector2(w, lerpf(y0, b, 0.55)), Vector2(w * 0.985, b - 0.075), Vector2(w * 0.94, b), Vector2(rw + 0.045, t - 0.075 if t - b > 0.2 else lerpf(b, t, 0.5)), Vector2(rw * 0.84, t - 0.012), Vector2(rw * 0.42, t + 0.012)]
		var ring := []
		for q: Vector2 in half:
			ring.append(Vector3(q.x, q.y, r[0]))
		for k in range(half.size() - 1, -1, -1):
			ring.append(Vector3(-half[k].x, half[k].y, r[0]))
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
			if n.dot(grid[i][k] - Vector3(0, 0.6, grid[i][k].z)) < 0.0:
				n = -n
			row.append(n)
		nrm.append(row)
	for i in nr - 1:
		for k in nc - 1:
			var col := PAINT
			var side := mini(k, nc - 2 - k)
			var cabin: bool = i >= int(sp[6]) and i < int(sp[3])
			if side == 0:
				col = TRIM
			elif side == 4 and cabin and float(rows[i][3]) + float(rows[i + 1][3]) - float(rows[i][2]) - float(rows[i + 1][2]) > 0.3 and (i > int(sp[6]) or kind == 1):
				col = GLASS
			elif side >= 5 and (i == int(sp[4]) or (i == int(sp[6]) and kind != 3)):
				col = GLASS
			var flat := col == GLASS
			_cell(st, [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]], [nrm[i][k], nrm[i][k + 1], nrm[i + 1][k + 1], nrm[i + 1][k]], Vector3(0, 0.75, (grid[i][k].z + grid[i + 1][k].z) * 0.5), col, flat)
	for e: Array in [[0, -1.0], [nr - 1, 1.0]]: # hai đầu
		var ring: Array = grid[e[0]]
		for k in nc / 2 - 1:
			_face(st, [ring[k], ring[k + 1], ring[nc - 2 - k], ring[nc - 1 - k]], Vector3(0, 0.6, ring[0].z - float(e[1])), TRIM if k == 0 else (GLASS if kind == 4 and k in [4, 5] and e[1] < 0.0 else PAINT))
	# trụ kính, khe cửa, tay nắm
	for s: float in [-1.0, 1.0]:
		var at := func(i: int, k: int) -> Vector3:
			var v: Vector3 = grid[i][k]
			return Vector3(v.x * s, v.y, v.z)
		_rod(st, at.call(int(sp[4]), 5), at.call(int(sp[3]), 5), 0.035, PAINT) # trụ A
		if kind != 4:
			_rod(st, at.call(int(sp[5]), 5), at.call(int(sp[6]), 4), 0.045, PAINT)
		var doors: Array = [float(rows[int(sp[3])][0]) - 0.12] + sp[7]
		doors.append({0: -1.02, 1: -1.02, 2: -0.92, 3: -0.90, 4: -2.05}[kind])
		for q in doors.size():
			var z: float = doors[q]
			var i := 0
			while i < nr - 2 and float(rows[i + 1][0]) < z:
				i += 1
			var f := clampf((z - float(rows[i][0])) / (float(rows[i + 1][0]) - float(rows[i][0])), 0.0, 1.0)
			var p := []
			for k in 6:
				var a: Vector3 = at.call(i, k)
				var b: Vector3 = at.call(i + 1, k)
				p.append(a.lerp(b, f) + Vector3(0.004 * s, 0, 0))
			for k in range(1, 4):
				_rod(st, p[k], p[k + 1], 0.009, TRIM)
			if q > 0 and q < doors.size() - 1:
				_rod(st, p[4], p[5], 0.05, TRIM if kind != 4 else PAINT) # trụ B, C
			if q > 0:
				var h: Vector3 = p[3].lerp(p[2], 0.35)
				_slab(st, h + Vector3(0.012 * s, 0, 0.13), Vector3(0.03, 0.03, 0.17), CHROME if kind % 2 else PAINT)
		_rod(st, at.call(int(sp[6]) + (1 if kind != 1 else 0), 4) + Vector3(0.006 * s, 0, 0), at.call(int(sp[3]), 4) + Vector3(0.006 * s, 0, 0), 0.016, CHROME if kind in [0, 1] else TRIM) # nẹp chân kính
		# gương
		var m: Vector3 = at.call(int(sp[3]), 4)
		_slab(st, m + Vector3(0.10 * s, 0.10, -0.22), Vector3(0.20, 0.13, 0.09), PAINT)
		_slab(st, m + Vector3(0.10 * s, 0.10, -0.268), Vector3(0.17, 0.10, 0.006), GLASS)
		_slab(st, m + Vector3(0.02 * s, 0.03, -0.22), Vector3(0.10, 0.03, 0.05), TRIM)
		# đèn trước, đèn sương mù, đèn hậu
		var fr: Array = rows[nr - 3]
		var b2: float = fr[2]
		_lens(st, [Vector3(s * float(fr[1]) * 0.985, b2 - 0.05, float(fr[0]) - 0.02), Vector3(s * float(rows[nr - 2][1]) * 0.98, b2 - 0.10, float(rows[nr - 2][0]) + 0.01), Vector3(s * float(rows[nr - 2][1]) * 0.55, b2 - 0.13, float(rows[nr - 2][0]) + 0.045), Vector3(s * float(rows[nr - 2][1]) * 0.55, b2 - 0.23, float(rows[nr - 1][0]) + 0.012), Vector3(s * float(rows[nr - 2][1]) * 0.98, b2 - 0.22, float(rows[nr - 2][0]) + 0.03), Vector3(s * float(fr[1]) * 1.0, b2 - 0.17, float(fr[0]) - 0.02)], Vector3(0, 0.6, float(fr[0]) - 0.6), LAMP)
		_slab(st, Vector3(s * float(rows[-1][1]) * 0.80, low + 0.20, float(rows[-1][0]) + 0.005), Vector3(0.16, 0.07, 0.03), LAMP)
		var rr: Array = rows[1]
		var tb: float = rr[2]
		if kind == 4 or kind == 3:
			_slab(st, Vector3(s * float(rr[1]) * 0.93, tb - 0.16, float(rows[0][0]) + 0.02), Vector3(0.14, 0.34 if kind == 3 else 0.42, 0.10), TAIL)
		else:
			_slab(st, Vector3(s * float(rr[1]) * 0.76, tb - 0.13, float(rows[0][0]) + 0.015), Vector3(0.36, 0.13, 0.08), TAIL)
			_slab(st, Vector3(s * float(rr[1]) * 0.985, tb - 0.13, float(rows[0][0]) + 0.14), Vector3(0.04, 0.12, 0.20), TAIL)
		for z: float in [sp[1], sp[2]]:
			_wheel(st, Vector3(s * (float(rows[6][1]) - 0.09), sp[0], z), s, sp[0])
		if kind == 1: # giá nóc
			_rod(st, Vector3(s * 0.58, 1.79, -1.55), Vector3(s * 0.58, 1.80, 0.25), 0.028, CHROME)
			for z: float in [-1.5, -0.6, 0.2]:
				_slab(st, Vector3(s * 0.58, 1.75, z), Vector3(0.03, 0.09, 0.06), TRIM)
	# lưới tản nhiệt, cản, biển số
	var fz: float = rows[-1][0]
	var fw: float = rows[-1][1]
	for k in 3:
		_slab(st, Vector3(0, float(rows[-1][2]) - 0.05 - 0.055 * k, fz + 0.012), Vector3(fw * 0.95, 0.03, 0.03), TRIM if k % 2 else CHROME)
	_slab(st, Vector3(0, low + 0.17, fz + 0.012), Vector3(fw * 1.2, 0.12, 0.03), TRIM)
	_slab(st, Vector3(0, low + 0.20, fz + 0.035), Vector3(0.46, 0.11, 0.012), PLATE)
	var bz: float = rows[0][0]
	_slab(st, Vector3(0, low + 0.17, bz + 0.02), Vector3(fw * 1.9, 0.14, 0.08), TRIM)
	_slab(st, Vector3(0, float(rows[1][2]) - 0.24, bz - 0.012), Vector3(0.38, 0.17, 0.012), PLATE)
	_slab(st, Vector3(0, float(rows[1][2]) - 0.12, bz - 0.01), Vector3(0.56, 0.025, 0.02), CHROME)
	if kind == 3: # thùng bán tải
		_slab(st, Vector3(0, 1.135, -1.72), Vector3(1.52, 0.012, 1.36), TRIM)
		for s: float in [-1.0, 1.0]:
			_rod(st, Vector3(s * 0.72, 1.12, -1.35), Vector3(s * 0.56, 1.66, -0.98), 0.05, TRIM)
			_slab(st, Vector3(s * 0.95, 0.36, 0.05), Vector3(0.10, 0.05, 1.5), TRIM)
		_rod(st, Vector3(-0.56, 1.66, -0.98), Vector3(0.56, 1.66, -0.98), 0.05, TRIM)
	else:
		_rod(st, Vector3(0, float(rows[int(sp[5])][3]) + 0.01, float(rows[int(sp[5])][0]) + 0.12), Vector3(0, float(rows[int(sp[5])][3]) + 0.10, float(rows[int(sp[5])][0]) - 0.10), 0.03, TRIM) # ăng ten
	st.index()
	return st.commit()


## Xe ga: bánh tròn, chắn bùn, yếm cong, yên hai người, đèn, gương, ống xả, cốp.
static func scooter() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEAT := Color(0.10, 0.09, 0.08, 0)
	for z: float in [-0.62, 0.64]:
		_ring(st, Vector3(0, 0.25, z), 0.25, 0.155, 0.05, TYRE)
		_ring(st, Vector3(0, 0.25, z), 0.155, 0.125, 0.035, RIM)
		for k in 5:
			var a := TAU * k / 5.0
			_rod(st, Vector3(0, 0.25, z), Vector3(0, 0.25 + sin(a) * 0.14, z + cos(a) * 0.14), 0.026, RIM)
		for k in 5: # chắn bùn
			var a := PI * (0.18 + 0.16 * k)
			var b := PI * (0.18 + 0.16 * (k + 1))
			_beam(st, Vector3(0, 0.25 + sin(a) * 0.285, z + cos(a) * 0.285), Vector3(0, 0.25 + sin(b) * 0.285, z + cos(b) * 0.285), 0.13, 0.02, PAINT)
	# thân sau, sàn, yếm, đầu xe
	var tail := [[-0.86, 0.10, 0.60, 0.74], [-0.60, 0.15, 0.44, 0.76], [-0.25, 0.17, 0.36, 0.74], [0.05, 0.15, 0.30, 0.64], [0.12, 0.13, 0.27, 0.36], [0.40, 0.14, 0.26, 0.35]]
	_loft(st, tail, PAINT)
	var front := [[0.36, 0.17, 0.30, 0.42], [0.43, 0.20, 0.34, 0.76], [0.52, 0.17, 0.44, 0.93], [0.62, 0.10, 0.62, 0.98]]
	_loft(st, front, PAINT)
	_rod(st, Vector3(0, 0.75, 0.52), Vector3(0, 0.25, 0.64), 0.05, TRIM)
	_loft(st, [[0.44, 0.10, 0.96, 1.10], [0.54, 0.15, 0.94, 1.10], [0.64, 0.10, 0.96, 1.04]], PAINT)
	_slab(st, Vector3(0, 1.00, 0.645), Vector3(0.17, 0.08, 0.03), LAMP)
	_slab(st, Vector3(0, 0.70, 0.615), Vector3(0.20, 0.05, 0.05), LAMP)
	_loft(st, [[-0.80, 0.09, 0.76, 0.84], [-0.62, 0.14, 0.75, 0.86], [-0.25, 0.15, 0.74, 0.83], [0.0, 0.11, 0.72, 0.79], [0.06, 0.06, 0.70, 0.76]], SEAT)
	_slab(st, Vector3(0, 0.66, -0.88), Vector3(0.20, 0.07, 0.04), TAIL)
	_slab(st, Vector3(0, 0.50, -0.90), Vector3(0.19, 0.14, 0.012), PLATE)
	_slab(st, Vector3(0, 0.80, -0.92), Vector3(0.22, 0.03, 0.16), TRIM)
	for s: float in [-1.0, 1.0]:
		_rod(st, Vector3(0, 1.06, 0.50), Vector3(s * 0.33, 1.07, 0.40), 0.035, TRIM)
		_rod(st, Vector3(s * 0.20, 1.08, 0.46), Vector3(s * 0.27, 1.28, 0.44), 0.014, TRIM)
		_slab(st, Vector3(s * 0.30, 1.32, 0.43), Vector3(0.14, 0.08, 0.02), TRIM)
		_slab(st, Vector3(s * 0.22, 0.45, -0.28), Vector3(0.05, 0.03, 0.10), RIM)
	_rod(st, Vector3(-0.15, 0.24, -0.30), Vector3(-0.17, 0.34, -0.84), 0.08, RIM) # ống xả
	_rod(st, Vector3(0.10, 0.28, -0.05), Vector3(0.24, 0.01, -0.12), 0.022, TRIM) # chân chống
	st.index()
	return st.commit()


## Khối bầu dục nối dọc theo z: [z, nửa rộng, y dưới, y trên].
static func _loft(st: SurfaceTool, rows: Array, col: Color) -> void:
	const K := 8
	var grid := []
	for r: Array in rows:
		var ring := []
		for k in K:
			var a := TAU * (k + 0.5) / K
			ring.append(Vector3(r[1] * signf(cos(a)) * pow(absf(cos(a)), 0.7), lerpf(r[2], r[3], 0.5) + (r[3] - r[2]) * 0.5 * signf(sin(a)) * pow(absf(sin(a)), 0.7), r[0]))
		grid.append(ring)
	for i in rows.size() - 1:
		for k in K:
			var v := [grid[i][k], grid[i][(k + 1) % K], grid[i + 1][(k + 1) % K], grid[i + 1][k]]
			var c0 := Vector3(0, lerpf(rows[i][2], rows[i][3], 0.5), rows[i][0])
			var c1 := Vector3(0, lerpf(rows[i + 1][2], rows[i + 1][3], 0.5), rows[i + 1][0])
			_cell(st, v, [(v[0] - c0).normalized(), (v[1] - c0).normalized(), (v[2] - c1).normalized(), (v[3] - c1).normalized()], (c0 + c1) * 0.5, col, false)
	for e in [0, rows.size() - 1]:
		var ring: Array = grid[e]
		var c := Vector3(0, lerpf(rows[e][2], rows[e][3], 0.5), rows[e][0])
		for k in range(0, K, 2):
			_face(st, [c, ring[k], ring[(k + 1) % K], ring[(k + 2) % K]], c + Vector3(0, 0, 1.0 if e == 0 else -1.0), col)


static func _cell(st: SurfaceTool, v: Array, n: Array, inside: Vector3, col: Color, flat: bool) -> void:
	var f: Vector3 = (v[2] - v[0]).cross(v[3] - v[1])
	if f.length() < 1e-7:
		return
	f = f.normalized()
	var mid: Vector3 = (v[0] + v[1] + v[2] + v[3]) * 0.25
	var order := [0, 2, 1, 0, 3, 2]
	if f.dot(mid - inside) < 0.0:
		f = -f
		order = [0, 1, 2, 0, 2, 3]
	for i: int in order:
		st.set_color(col)
		st.set_normal(f if flat or (n[i] as Vector3).dot(f) < 0.55 else n[i])
		st.add_vertex(v[i])


static func _face(st: SurfaceTool, v: Array, inside: Vector3, col: Color) -> void:
	_cell(st, v, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], inside, col, true)


static func _lens(st: SurfaceTool, v: Array, inside: Vector3, col: Color) -> void:
	for k in v.size():
		v[k] = inside + (v[k] - inside) * 1.012
	_face(st, [v[0], v[1], v[4], v[5]], inside, col)
	_face(st, [v[1], v[2], v[3], v[4]], inside, col)


static func _slab(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	for ax in 3:
		for g: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = g
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var w := Vector3.ZERO
			w[(ax + 2) % 3] = h[(ax + 2) % 3]
			_face(st, [c + n * h - u - w, c + n * h + u - w, c + n * h + u + w, c + n * h - u + w], c, col)


static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, w: float, h: float, col: Color) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK).normalized()
	var y := x.cross(d) * h * 0.5
	x *= w * 0.5
	var c := (a + b) * 0.5
	for q: Array in [[x + y, x - y], [x - y, -x - y], [-x - y, -x + y], [-x + y, x + y]]:
		_face(st, [a + q[0], a + q[1], b + q[1], b + q[0]], c, col)


static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	_beam(st, a, b, w, w, col)


## Vành tròn quanh trục x: bán kính ngoài, trong, nửa bề dày.
static func _ring(st: SurfaceTool, c: Vector3, ro: float, ri: float, hw: float, col: Color) -> void:
	const N := 16
	for k in N:
		var e0 := Vector3(0, sin(TAU * k / N), cos(TAU * k / N))
		var e1 := Vector3(0, sin(TAU * (k + 1) / N), cos(TAU * (k + 1) / N))
		var x := Vector3(hw, 0, 0)
		var core := c + (e0 + e1) * 0.25 * (ro + ri)
		_cell(st, [c + e0 * ro - x * 0.7, c + e1 * ro - x * 0.7, c + e1 * ro + x * 0.7, c + e0 * ro + x * 0.7], [e0, e1, e1, e0], core, col, false)
		for s: float in [-1.0, 1.0]:
			_face(st, [c + e0 * ro + x * s * 0.7, c + e1 * ro + x * s * 0.7, c + e1 * ri + x * s, c + e0 * ri + x * s], core, col)


## Bánh ô tô: lốp, vành, năm chấu kép, nắp trục, hốc bánh tối.
static func _wheel(st: SurfaceTool, c: Vector3, s: float, r: float) -> void:
	const N := 18
	var x := Vector3(s, 0, 0)
	var o := c + x * 0.115
	for k in N:
		var e0 := Vector3(0, sin(TAU * k / N), cos(TAU * k / N))
		var e1 := Vector3(0, sin(TAU * (k + 1) / N), cos(TAU * (k + 1) / N))
		_cell(st, [c + e0 * r - x * 0.11, c + e1 * r - x * 0.11, o + e1 * r * 0.985, o + e0 * r * 0.985], [e0, e1, e1, e0], c, TYRE, false)
		_face(st, [o + e0 * r * 0.985, o + e1 * r * 0.985, o + e1 * r * 0.70 + x * 0.008, o + e0 * r * 0.70 + x * 0.008], c, TYRE)
		_face(st, [o + e0 * r * 0.70 + x * 0.008, o + e1 * r * 0.70 + x * 0.008, o + e1 * r * 0.63, o + e0 * r * 0.63], c, RIM)
		_face(st, [o + e0 * r * 0.63 - x * 0.05, o + e1 * r * 0.63 - x * 0.05, o + e1 * 0.02 - x * 0.05, o + e0 * 0.02 - x * 0.05], c - x, TRIM)
		if e0.y + e1.y > -0.35:
			_face(st, [c + e0 * r * 0.98 + x * 0.095, c + e1 * r * 0.98 + x * 0.095, c + e1 * (r + 0.065) + x * 0.095, c + e0 * (r + 0.065) + x * 0.095], c, TRIM)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		for g: float in [-0.13, 0.13]:
			var e := Vector3(0, sin(a + g), cos(a + g))
			_beam(st, o + Vector3(0, sin(a), cos(a)) * r * 0.12 - x * 0.012, o + e * r * 0.66 - x * 0.006, 0.032, 0.03, RIM)
	_slab(st, o - x * 0.006, Vector3(0.02, r * 0.26, r * 0.26), RIM)
