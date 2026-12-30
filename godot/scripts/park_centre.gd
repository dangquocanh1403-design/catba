extends ParkKit
## Khu cổng Vườn quốc gia Cát Bà: cổng vòm, quầy vé, bãi xe, đường vào, đài phun nước, cổng trong, hồ và dãy nhà sàn. Vị trí theo OSM và ảnh vệ tinh,
## hình dáng theo ảnh khách chụp; chiều cao ESTIMATED; xe, quán nước, người, thiên nga là TRANG TRÍ.

const GOLD := Color("f2b32c")
const GATE_IN := Vector2(-6054.9, -7251.9) # giữa vòm cổng, đo trên ảnh vệ tinh
const GATE_LINE := Vector2(0.358, 0.934) # dọc vòm, từ trái sang phải khi đứng ngoài nhìn vào

var park: NationalPark


func raise(from: NationalPark, leaves: Material, noise_tex: Texture2D) -> void:
	park = from
	ready_kit(from.ground, leaves, noise_tex)
	_group("PGate", _arch_gate, 700.0)
	_group("PBooth", _booth, 500.0)
	_group("PParking", _parking, 500.0)
	_group("PAvenue", _avenue, 420.0, 200.0)
	_group("PInner", _inner_gate, 420.0)
	_group("PLake", _lake, 620.0, 170.0)
	_water()
	_vehicles()
	_palms()
	_finish_bushes("PCentreBush")
	_people()
	walk_paths.append(["cong_vao", [_at3(-6066, 7247), _at3(-6054.6, 7252.2), _at3(-6040, 7259.3), _at3(-6022, 7266.8), _at3(-5990, 7277.4), _at3(-5930, 7300.6)]])
	walk_paths.append(["bai_xe", [_at3(-6066, 7256), _at3(-6078, 7270), _at3(-6090, 7288), _at3(-6096.5, 7300)]])
	walk_paths.append(["ra_ho", [_at3(-5622, 7418), _at3(-5624.6, 7462), _at3(-5622.6, 7503), _at3(-5618, 7532), _at3(-5627, 7549), _at3(-5635.6, 7556.5), _at3(-5634.85, 7563), _at3(-5632.85, 7576), _at3(-5630.8, 7590), _at3(-5628.7, 7600)]])


func _at3(x: float, z: float) -> Vector3:
	return Vector3(x, ground.height(x, -z), -z)


# ---------- cổng vòm ----------

func _arch_gate() -> void:
	_xf = Transform3D.IDENTITY
	_facing(GATE_IN, Vector2(-GATE_LINE.y, GATE_LINE.x))
	var pipe := Color("c9ccca")
	var low := func(t: float) -> Vector2: return Vector2(lerpf(-6.5, 6.5, t), 5.0 + 1.35 * sin(PI * t))
	var high := func(t: float) -> Vector2: return Vector2(lerpf(-6.5, 6.5, t), 5.15 + 3.15 * sin(PI * t))
	const N := 20
	for z: float in [-0.32, 0.32]:
		for k in N:
			for f: Callable in [low, high]:
				var a: Vector2 = f.call(float(k) / N)
				var b: Vector2 = f.call(float(k + 1) / N)
				_tube(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), 0.055, 0.055, pipe, "steel", 7, false)
			if k % 2 == 0:
				var a: Vector2 = low.call(float(k) / N)
				var b: Vector2 = high.call(float(k) / N)
				_tube(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), 0.028, 0.028, pipe, "steel", 5, false)
				var c: Vector2 = high.call(float(k + 1) / N)
				var d: Vector2 = low.call(float(k + 2) / N)
				_tube(Vector3(a.x, a.y, z), Vector3(c.x, c.y, z), 0.022, 0.022, pipe, "steel", 5, false)
				_tube(Vector3(c.x, c.y, z), Vector3(d.x, d.y, z), 0.022, 0.022, pipe, "steel", 5, false)
	for k in N + 1:
		for f: Callable in [low, high]:
			var a: Vector2 = f.call(float(k) / N)
			_tube(Vector3(a.x, a.y, -0.32), Vector3(a.x, a.y, 0.32), 0.022, 0.022, pipe, "steel", 5, false)
	_arc_text("VƯỜN QUỐC GIA CÁT BÀ", 0.66, 6.52, 2.15, 0.70, 0.46)
	_arc_text("CAT BA NATIONAL PARK", 0.30, 5.88, 1.62, 0.62, 0.46)
	# trụ phải: côn tròn ốp đá rối theo vòng xoắn trên bệ đá đen
	var spiral := func(a: float, y: float) -> Color:
		var s := fposmod(y * 0.42 + a, 1.0)
		if s < 0.07 or (s > 0.50 and s < 0.57):
			return Color("ece7db")
		return Color("b98a7e") if s < 0.5 else Color("62615f")
	var prof := []
	for k in 25:
		var t := k / 24.0
		prof.append([lerpf(1.28, 0.78, pow(t, 0.8)), 0.95 + 7.0 * t])
	prof.append([0.92, 7.98])
	prof.append([0.92, 8.14])
	prof.append([0.0, 8.30])
	_turned("stonework", Vector3(7.6, 0, 0), prof, 30, Color.WHITE, spiral)
	_turned("stonework", Vector3(7.6, 0, 0), [[2.25, -0.4], [2.25, 0.12], [1.72, 0.14]], 24, Color("e9e4d8"))
	_turned("brick", Vector3(7.6, 0, 0), [[1.72, 0.1], [1.72, 0.86], [1.60, 0.95], [1.2, 0.97]], 24, SLATE)
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		_solid(Vector3(7.6 + cos(a) * 1.7, -0.3, sin(a) * 1.7), Vector3(7.6 + cos(b) * 1.7, -0.3, sin(b) * 1.7), Vector3(7.6 + cos(b) * 1.3, 6.0, sin(b) * 1.3), Vector3(7.6 + cos(a) * 1.3, 6.0, sin(a) * 1.3))
	# trụ trái phủ dây leo, bậc và bồn đá
	for x: float in [-7.1, -9.0]:
		_box3("slab", Vector3(x - 0.42, -0.4, -0.42), Vector3(x + 0.42, 5.7, 0.42), Color("8f8c80"), true)
		_box3("trim", Vector3(x - 0.55, 5.7, -0.55), Vector3(x + 0.55, 5.86, 0.55), Color("a5a194"))
		for k in 26:
			var y := 0.2 + 5.6 * k / 26.0
			var a := k * 2.4
			_bush(_xf * Vector3(x + cos(a) * 0.42, y, sin(a) * 0.42), 0.46)
	_box3("wall", Vector3(-9.0, 4.6, -0.2), Vector3(-7.1, 5.5, 0.2), Color("8f8c80"))
	_planter3(-10.6, -6.2, 0.75, 1.85, 0.55, SLATE)
	for k in 3:
		_box3("slab", Vector3(-12.6, -0.35, 0.7 - 0.34 * k), Vector3(-10.7, 0.16 + 0.15 * k, 1.05 - 0.34 * k + 0.4), Color("b7b2a4"), true)
	# cổng xếp inox kéo gọn về bên trái
	for k in 9:
		var x := -6.3 + 0.36 * k
		for z: float in [-0.75, -0.45]:
			_box3("steel", Vector3(x - 0.02, 0.06, z - 0.02), Vector3(x + 0.02, 1.45, z + 0.02), Color("cfd3d4"))
			if k < 8:
				_rod3("steel", Vector3(x, 0.15, z), Vector3(x + 0.36, 1.35, z), 0.022, Color("cfd3d4"))
				_rod3("steel", Vector3(x, 1.35, z), Vector3(x + 0.36, 0.15, z), 0.022, Color("cfd3d4"))
		_box3("steel", Vector3(x - 0.03, 1.45, -0.78), Vector3(x + 0.03, 1.49, -0.42), Color("e0e3e3"))
	_solid(Vector3(-6.3, 0, -0.6), Vector3(-3.4, 0, -0.6), Vector3(-3.4, 1.5, -0.6), Vector3(-6.3, 1.5, -0.6))
	_box3("paint", Vector3(-6.3, -0.03, -0.64), Vector3(5.7, 0.012, -0.56), Color("8e9294"))
	var base := _xf
	_xf = base * Transform3D(Basis(Vector3.UP, 0.25), Vector3(5.1, 0, 1.5))
	_board2(1.15, 0.75, 0.95, Color("1d5b39"), Color("c9ccca"), [["GIỜ MỞ CỬA", 0.15, Color("f4e07a")], ["OPEN DAILY", 0.10, Color.WHITE], ["7h00 – 17h00", 0.19, Color.WHITE]])
	# tường tranh cổ động bên trái, mái ngói cong nâu đỏ phía sau
	_xf = base * Transform3D(Basis(Vector3.UP, -0.12), Vector3(-15.6, 0, -0.6))
	_box3("wall", Vector3(-3.8, -0.4, -0.14), Vector3(3.8, 2.7, 0.14), WHITE_TRIM, true)
	_box3("roof", Vector3(-4.0, 2.7, -0.4), Vector3(4.0, 2.82, 0.4), RUST_ROOF)
	_mural()
	for q: Array in [[4.6, 1.3], [5.6, 0.9], [-8.2, 1.2], [-9.4, 1.3], [-10.3, 1.2], [-7.2, 1.3]]:
		_bush(base * Vector3(q[0], 0.35, q[1]), 0.75)


## Tranh tường: núi, rừng, biển, voọc (mảng màu phẳng xếp lớp).
func _mural() -> void:
	var z := 0.15
	var put := func(pts: Array, col: Color) -> void:
		z += 0.004
		for k in range(1, pts.size() - 1):
			_tri("plain", Vector3(pts[0][0], pts[0][1], z), Vector3(pts[k][0], pts[k][1], z), Vector3(pts[k + 1][0], pts[k + 1][1], z), Vector3.BACK, col)
	put.call([[-3.6, 0.25], [3.6, 0.25], [3.6, 2.5], [-3.6, 2.5]], Color("a9d3e2"))
	for q: Array in [[-3.0, 1.2, 1.6], [-1.5, 1.6, 2.0], [0.4, 1.3, 1.5], [2.0, 1.7, 2.1]]:
		put.call([[q[0] - q[1] * 0.6, 0.9], [q[0] - q[1] * 0.35, 0.9 + q[2] * 0.55], [q[0], 0.9 + q[2] * 0.68], [q[0] + q[1] * 0.4, 0.9 + q[2] * 0.45], [minf(q[0] + q[1] * 0.7, 3.6), 0.9]], Color("4f8a56").lightened(0.08 * absf(sin(q[0]))))
	put.call([[-3.6, 0.25], [3.6, 0.25], [3.6, 0.95], [-3.6, 0.95]], Color("2f8f9c"))
	put.call([[-3.6, 0.25], [-0.6, 0.25], [-1.4, 0.7], [-3.6, 0.85]], Color("3b6b35"))
	put.call([[1.4, 0.45], [2.7, 0.45], [2.9, 0.62], [1.2, 0.62]], Color("7a4a2d"))
	put.call([[2.0, 0.62], [2.05, 1.5], [2.8, 0.75]], Color("d9743a"))
	for q: Array in [[-2.3, 0.95, 0.24, "2a2623"], [-2.3, 1.28, 0.14, "e3b04b"]]:
		var ring := []
		for k in 10:
			ring.append([q[0] + cos(TAU * k / 10.0) * q[2], q[1] + sin(TAU * k / 10.0) * q[2] * 1.25])
		put.call(ring, Color(q[3]))
	_label("HÃY BẢO VỆ RỪNG", Vector3(0.4, 2.22, z + 0.02), Vector3.BACK, 0.30, 5.0, Color("b32520"), 90.0, 4)


## Chữ nổi mạ vàng chạy theo cung vòm cổng. y0 chân vòm, rise độ vồng, span nửa nhịp dùng (0..1).
func _arc_text(text: String, h: float, y0: float, rise: float, span: float, z: float) -> void:
	var font := ThemeDB.fallback_font
	var total := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	var x := 0.0
	var wide := 13.0 * span
	for i in text.length():
		var ch := text[i]
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		var t := 0.5 + ((x + w * 0.5) / total - 0.5) * span
		x += w
		if ch == " ":
			continue
		var ang := atan2(rise * PI * cos(PI * t), 13.0)
		var at := Transform3D(Basis(Vector3.BACK, ang), Vector3((t - 0.5) * 13.0, y0 + rise * (sin(PI * t) - 0.5) , z))
		_solid_text(ch, at, minf(h, wide / total * 64.0 * 1.15), 0.09, GOLD)


## Chữ khối (TextMesh) nhập vào lưới chung nên không tốn thêm lệnh vẽ.
func _solid_text(text: String, at: Transform3D, h: float, depth: float, col: Color, mat := "steel") -> void:
	var tm := TextMesh.new()
	tm.text = text
	tm.font = ThemeDB.fallback_font
	tm.font_size = 64
	tm.pixel_size = h / 46.0
	tm.curve_step = 4.0
	tm.depth = depth
	var arr := tm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	for k in range(0, ids.size(), 3):
		var nn := n[ids[k]]
		if nn.z < -0.5:
			continue
		_tri(mat, at * v[ids[k]], at * v[ids[k + 1]], at * v[ids[k + 2]], at.basis * nn, col if nn.z > 0.5 else col.darkened(0.25))


## Bồn cây xây: x0..x1, z0..z1 trong khung hiện tại.
func _planter3(x0: float, x1: float, z0: float, z1: float, h: float, col: Color, plant := true) -> void:
	_box3("brick", Vector3(x0, -0.3, z0), Vector3(x1, h, z1), col, true)
	_box3("trim", Vector3(x0 - 0.05, h, z0 - 0.05), Vector3(x1 + 0.05, h + 0.06, z1 + 0.05), Color("d2cdbf"))
	_box3("soil", Vector3(x0 + 0.14, h + 0.02, z0 + 0.14), Vector3(x1 - 0.14, h + 0.08, z1 - 0.14), Color("5d4634"))
	if plant:
		var n := int((x1 - x0) / 0.7)
		for k in n:
			_bush(_xf * Vector3(lerpf(x0 + 0.35, x1 - 0.35, (k + 0.5) / n), h + 0.02, (z0 + z1) * 0.5), 0.55)


# ---------- quầy vé, nhà bảo vệ ----------

func _booth() -> void:
	var h := _at_house("ve")
	var w: float = h.w * 0.5
	var d: float = h.d
	_box3("brick", Vector3(-w, -0.4, -d), Vector3(w, 0.95, 0), SLATE, true)
	_box3("brick", Vector3(-w, 2.15, -d), Vector3(w, 2.95, 0), SLATE)
	for x: float in [-w, w]:
		for z: float in [-d, 0.0]:
			_box3("brick", Vector3(x - 0.16 if x > 0 else x, 0.95, z - 0.16 if z > -1 else z), Vector3(x if x > 0 else x + 0.16, 2.15, z if z > -1 else z + 0.16), SLATE)
	_box3("glass", Vector3(-w + 0.1, 0.95, -d + 0.1), Vector3(w - 0.1, 2.15, -0.1), Color("2d3a40"))
	_solid(Vector3(-w, 0.9, 0), Vector3(w, 0.9, 0), Vector3(w, 2.9, 0), Vector3(-w, 2.9, 0))
	_solid(Vector3(-w, 0.9, -d), Vector3(w, 0.9, -d), Vector3(w, 2.9, -d), Vector3(-w, 2.9, -d))
	_solid(Vector3(-w, 0.9, 0), Vector3(-w, 0.9, -d), Vector3(-w, 2.9, -d), Vector3(-w, 2.9, 0))
	_solid(Vector3(w, 0.9, 0), Vector3(w, 0.9, -d), Vector3(w, 2.9, -d), Vector3(w, 2.9, 0))
	_box3("granite", Vector3(-w - 0.1, 0.95, 0), Vector3(w + 0.1, 1.02, 0.34), Color("8c8a86"))
	for x: float in [-0.8, 0.8]:
		_box3("trim", Vector3(x - 0.62, 1.02, -0.07), Vector3(x + 0.62, 1.07, -0.02), Color("cfd3d4"))
		_box3("trim", Vector3(x - 0.02, 1.02, -0.07), Vector3(x + 0.02, 2.15, -0.02), Color("cfd3d4"))
	_hip_roof("roof", -w - 0.35, w + 0.35, -d - 0.35, 0.8, 2.95, 1.0, RUST_ROOF)
	_box3("plain", Vector3(-1.45, 2.28, 0.0), Vector3(1.45, 2.82, 0.05), Color("1d5b39"))
	_label("QUẦY VÉ  –  TICKET", Vector3(0, 2.55, 0.07), Vector3.BACK, 0.26, 2.7, Color("f7ead0"), 60.0, 4)
	_label("Vé tham quan: 80.000 đ/người", Vector3(0, 0.62, 0.02), Vector3.BACK, 0.11, 2.8, Color("f7ead0"), 25.0)
	_light(Vector3(0, 2.7, 0.8))
	_parasol(Vector3(1.0, 0, 2.6), 1.35, Color("d9c79c"))
	# nhà bảo vệ tường xanh nhạt
	h = _at_house("gac")
	w = h.w * 0.5
	d = h.d
	var wall := Color("b9cfae")
	_box3("wall", Vector3(-w, -0.4, -d), Vector3(w, 3.1, 0), wall, true)
	_box3("brick", Vector3(-w - 0.03, -0.4, -d - 0.03), Vector3(w + 0.03, 0.45, 0.03), SLATE)
	_door3(-w + 1.0, 0.05, 0.95, 2.15, 0.0, Color("6b4a35"))
	_pane(0.6, 0.95, 1.9, 1.25, 0.0, 1.0, 3)
	_pane(0.0, 0.95, 1.9, 1.25, -d, -1.0, 3)
	_hip_roof("roof", -w - 0.35, w + 0.35, -d - 0.35, 0.6, 3.1, 1.4, RUST_ROOF)
	_light(Vector3(0, 2.8, 0.5))


## Cửa đi pa nô: x giữa, y chân.
func _door3(x: float, y: float, w: float, h: float, z: float, col: Color, s := 1.0) -> void:
	_box3("trim", Vector3(x - w * 0.5 - 0.07, y, z - 0.04), Vector3(x + w * 0.5 + 0.07, y + h + 0.07, z + 0.04), col.lightened(0.25))
	var leaves := 2 if w > 1.3 else 1
	for k in leaves:
		var a := x - w * 0.5 + w / leaves * k + 0.03
		var b := a + w / leaves - 0.06
		_box3("wood", Vector3(a, y + 0.02, z - 0.06), Vector3(b, y + h, z + 0.06), col)
		_quad("glass", Vector3(a + 0.12, y + h * 0.55, z + 0.065 * s), Vector3(b - 0.12, y + h * 0.55, z + 0.065 * s), Vector3(b - 0.12, y + h * 0.92, z + 0.065 * s), Vector3(a + 0.12, y + h * 0.92, z + 0.065 * s), Vector3(0, 0, s), Color("33434a"))
		_box3("steel", Vector3(b - 0.1 if k == 0 else a + 0.06, y + 1.0, z - 0.1), Vector3(b - 0.06 if k == 0 else a + 0.1, y + 1.16, z + 0.1), Color("d0b25a"))


## Dù che nắng tám cạnh.
func _parasol(c: Vector3, r: float, col: Color) -> void:
	_tube(c, c + Vector3.UP * 2.5, 0.025, 0.025, Color("8d9091"), "steel", 6)
	_turned("trim", c, [[0.28, 0.0], [0.28, 0.1], [0.05, 0.14]], 10, Color("6d6f70"))
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var p := c + Vector3(cos(a) * r, 2.12, sin(a) * r)
		var q := c + Vector3(cos(b) * r, 2.12, sin(b) * r)
		var t := c + Vector3.UP * 2.62
		var n := ((p + q) * 0.5 - c - Vector3.UP * 1.0).normalized()
		_tri("plain", p, q, t, n, col.darkened(0.12 * (k % 2)))
		_tri("plain", p - Vector3.UP * 0.02, q - Vector3.UP * 0.02, t - Vector3.UP * 0.03, -n, col.darkened(0.35))
		_quad("plain", p - Vector3.UP * 0.16, q - Vector3.UP * 0.16, q, p, Vector3(n.x, 0, n.z).normalized(), col.darkened(0.08))


# ---------- bãi xe ----------

func _parking() -> void:
	_xf = Transform3D.IDENTITY
	for k: String in site.kerbs:
		for run: Array in site.kerbs[k]:
			_kerb3(run.filter(func(q: Array) -> bool: return k != "tile" or not (q[0] > -6099.0 and q[0] < -6086.0 and q[1] < 7262.0))) # chừa lối xe vào bãi
	# bảng bản đồ lớn ở mép bãi xe
	_facing(_g([-6066.4, 7259.6]), Vector2(-0.82, 0.57))
	_map_board()
	_facing(_g([-6083.6, 7282.6]), Vector2(-0.82, 0.57))
	_board2(3.4, 1.1, 2.1, Color("23603c"), Color("9a9d9c"), [["NỘI QUY THAM QUAN", 0.24, Color("f4e07a")], ["VISITOR RULES", 0.15, Color.WHITE], ["Không xả rác · Không đốt lửa", 0.14, Color.WHITE], ["Không bẻ cành · Không săn bắt", 0.14, Color.WHITE], ["Đi đúng tuyến đường mòn", 0.14, Color.WHITE]])
	_facing(_g([-6120.8, 7291.4]), Vector2(-0.70, 0.71))
	_board2(4.2, 1.5, 2.4, Color("1b57a6"), Color("9a9d9c"), [["KHU DỰ TRỮ SINH QUYỂN THẾ GIỚI", 0.22, Color.WHITE], ["QUẦN ĐẢO CÁT BÀ", 0.36, Color("ffe27a")], ["CAT BA ARCHIPELAGO BIOSPHERE RESERVE", 0.15, Color.WHITE]])
	# màn hình điện tử tối trên hai cột thép
	_facing(_g([-6112.6, 7325.6]), Vector2(0.45, 0.89))
	for x: float in [-1.7, 1.7]:
		_box3("steel", Vector3(x - 0.09, -0.3, -0.09), Vector3(x + 0.09, 4.4, 0.09), Color("5c6063"), true)
	_box3("steel", Vector3(-2.3, 2.1, 0.09), Vector3(2.3, 4.5, 0.32), Color("303336"))
	_quad("bulb", Vector3(-2.18, 2.22, 0.33), Vector3(2.18, 2.22, 0.33), Vector3(2.18, 4.38, 0.33), Vector3(-2.18, 4.38, 0.33), Vector3.BACK, Color("14202b"))
	_label("CHÀO MỪNG QUÝ KHÁCH\nĐẾN VỚI VƯỜN QUỐC GIA CÁT BÀ", Vector3(0, 3.3, 0.35), Vector3.BACK, 0.62, 4.0, Color("ff5a3a"), 90.0, 2)
	# quán nước: tủ kính, dù, bàn ghế nhựa đỏ
	var red := Color("c8392e")
	for q: Array in [[-6090.0, 7294.4, 0], [-6097.0, 7304.2, 1], [-6104.0, 7313.8, 2]]:
		_facing(_g([q[0], q[1]]), Vector2(-0.82, 0.57))
		_stall(int(q[2]))
		for k in 2:
			_plastic_set(Vector3(-1.6 + 3.2 * k, 0, 2.6), [red, Color("2f6fb8"), red][int(q[2])])
		_parasol(Vector3(-1.6, 0, 2.6), 1.45, [Color("2f8a5a"), red, Color("e6e2d4")][int(q[2])])
	# gốc cây cưa làm ghế, dưới tán ven đường
	for q: Array in [[-6116.0, 7286.0], [-6114.2, 7284.6], [-6115.0, 7288.2], [-6112.4, 7288.0], [-6093.6, 7257.4], [-6091.6, 7258.4]]:
		var p := _g(q)
		var c := _v(p, _h(p))
		_turned("wood", c, [[0.30, -0.1], [0.26, 0.42], [0.26, 0.44]], 11, Color("6d5844"))
		_turned("wood", c, [[0.26, 0.44], [0.0, 0.445]], 11, Color("b99c74"))
		_solid(c + Vector3(-0.25, 0, 0), c + Vector3(0.25, 0, 0), c + Vector3(0.25, 0.44, 0), c + Vector3(-0.25, 0.44, 0))
	# mái bạt trắng (thấy rõ trên ảnh vệ tinh)
	_facing(_g([-6114.0, 7294.6]), Vector2(-0.80, 0.60))
	for x: float in [-3.9, 0.0, 3.9]:
		for z: float in [-1.2, 1.2]:
			_tube(Vector3(x, -0.2, z), Vector3(x, 2.5, z), 0.035, 0.035, Color("d0d3d2"), "steel", 6)
			_post_hit(Vector3(x, 0, z), 0.05, 2.2)
	for s: float in [-1.0, 1.0]:
		_quad("sheet", Vector3(-4.2, 2.45, s * 1.5), Vector3(4.2, 2.45, s * 1.5), Vector3(4.2, 3.05, 0), Vector3(-4.2, 3.05, 0), Vector3(0, 1.5, s * 0.6).normalized(), Color("eef0ee"))
		_quad("plain", Vector3(-4.2, 2.43, s * 1.5), Vector3(4.2, 2.43, s * 1.5), Vector3(4.2, 3.03, 0), Vector3(-4.2, 3.03, 0), Vector3(0, -1.5, -s * 0.6).normalized(), Color("cfd3cf"))
	_box3("trim", Vector3(-3.6, 0.0, -0.9), Vector3(1.2, 0.86, -0.3), Color("4f7fae"), true)
	_box3("wood", Vector3(-3.7, 0.86, -1.0), Vector3(1.3, 0.92, -0.2), Color("b08a5c"))
	for k in 12:
		_turned("trim", Vector3(-3.4 + 0.38 * k, 0.92, -0.6 + 0.12 * (k % 3)), [[0.05, 0.0], [0.05, 0.17], [0.018, 0.23], [0.018, 0.27], [0.0, 0.27]], 7, [Color("d9552a"), Color("3c8f4a"), Color("d8c33a"), Color("6fb4d6")][k % 4])
	# cột đèn
	for q: Array in [[-6067.4, 7262.6], [-6086.0, 7288.0], [-6106.4, 7317.0], [-6124.0, 7299.0], [-6104.6, 7273.0]]:
		_pole_lamp(_g(q), 5.4)


## Bó vỉa bám đất dọc một đường gấp [x, z, y].
func _kerb3(run: Array) -> void:
	for i in run.size() - 1:
		var a := Vector3(run[i][0], run[i][2], -run[i][1])
		var b := Vector3(run[i + 1][0], run[i + 1][2], -run[i + 1][1])
		if a.distance_to(b) > 4.0:
			continue
		var n := (b - a).cross(Vector3.UP).normalized() * 0.09
		var h := Vector3.UP * 0.17
		var dn := Vector3.UP * -0.2
		_quad("slab", a - n + h, b - n + h, b + n + h, a + n + h, Vector3.UP, KERB)
		_quad("slab", a - n + dn, b - n + dn, b - n + h, a - n + h, -n.normalized(), KERB.darkened(0.08))
		_quad("slab", a + n + dn, b + n + dn, b + n + h, a + n + h, n.normalized(), KERB.darkened(0.08))
		_solid(a - n + h, b - n + h, b + n + h, a + n + h)
		_solid(a - n, b - n, b - n + h, a - n + h)
		_solid(a + n, b + n, b + n + h, a + n + h)


## Bảng "Vườn quốc gia Cát Bà": đầu bảng xanh, bản đồ đảo, sáu ô ảnh.
func _map_board() -> void:
	for x: float in [-2.6, 2.6]:
		_tube(Vector3(x, -0.3, 0), Vector3(x, 4.5, 0), 0.07, 0.07, Color("b9bdbc"), "steel", 9)
		_post_hit(Vector3(x, 0, 0), 0.08, 2.5)
	_box3("steel", Vector3(-3.1, 1.05, 0.05), Vector3(3.1, 4.35, 0.14), Color("e4e4dc"))
	_solid(Vector3(-3.1, 1.0, 0.1), Vector3(3.1, 1.0, 0.1), Vector3(3.1, 4.3, 0.1), Vector3(-3.1, 4.3, 0.1))
	var z := 0.145
	var pane := func(x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
		z += 0.0015
		_quad("plain", Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), Vector3.BACK, col)
	pane.call(-3.05, 3.05, 3.62, 4.3, Color("1d6b3a"))
	pane.call(-3.0, 0.9, 1.1, 3.56, Color("9fd0e0"))
	var mid := Vector2(-1.05, 2.33)
	var isle := PackedVector2Array()
	for q: Array in site.isle:
		isle.append(mid + Vector2(q[0], q[1]) * 3.3)
	var ids := Geometry2D.triangulate_polygon(isle)
	z += 0.002
	for k in range(0, ids.size(), 3):
		var t := [isle[ids[k]], isle[ids[k + 1]], isle[ids[k + 2]]]
		_tri("plain", Vector3(t[0].x, t[0].y, z), Vector3(t[1].x, t[1].y, z), Vector3(t[2].x, t[2].y, z), Vector3.BACK, Color("5d9a4c"))
	for k in isle.size():
		var a := isle[k]
		var b := isle[(k + 1) % isle.size()]
		_rod3("plain", Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), 0.022, Color("2f6a37"))
	var here := mid + Vector2(site.isle_here[0], site.isle_here[1]) * 3.3
	var town := mid + Vector2(site.isle_town[0], site.isle_town[1]) * 3.3
	var ferry := mid + Vector2(site.isle_ferry[0], site.isle_ferry[1]) * 3.3
	z += 0.002
	for q: Array in [[ferry, here], [here, town]]:
		_rod3("plain", Vector3(q[0].x, q[0].y, z), Vector3(q[1].x, q[1].y, z), 0.03, Color("e0b62f"))
	for q: Vector2 in [ferry, here, town]:
		pane.call(q.x - 0.05, q.x + 0.05, q.y - 0.05, q.y + 0.05, Color("d8462f"))
	for r in 3:
		for c in 2:
			pane.call(0.98 + 1.03 * c, 1.95 + 1.03 * c, 1.12 + 0.83 * r, 1.88 + 0.83 * r, [Color("3f7b45"), Color("7fb7c9"), Color("b98f56"), Color("4c8a78"), Color("6a9c4a"), Color("86a7b8")][r * 2 + c])
			pane.call(0.98 + 1.03 * c, 1.95 + 1.03 * c, 1.12 + 0.83 * r, 1.42 + 0.83 * r, [Color("2c5c33"), Color("3a7f8d"), Color("6f5231"), Color("355f3a"), Color("41692f"), Color("4d6b4b")][r * 2 + c])
	_label("VƯỜN QUỐC GIA CÁT BÀ", Vector3(0, 4.06, z + 0.02), Vector3.BACK, 0.34, 5.6, Color("ffe27a"), 130.0, 6)
	_label("CAT BA NATIONAL PARK", Vector3(0, 3.76, z + 0.02), Vector3.BACK, 0.19, 5.0, Color.WHITE, 90.0, 3)
	_label("Bạn đang ở đây · You are here", Vector3(here.x, here.y + 0.17, z + 0.02), Vector3.BACK, 0.10, 2.2, Color("8a1f16"), 25.0)


## Quán nước nhỏ: quầy, tủ kính, chai lọ, dừa xanh.
func _stall(k: int) -> void:
	_box3("trim", Vector3(-1.5, 0, -0.5), Vector3(1.0, 0.82, 0.2), [Color("c8392e"), Color("2f8a5a"), Color("2f6fb8")][k], true)
	_box3("steel", Vector3(-1.55, 0.82, -0.55), Vector3(1.05, 0.87, 0.25), Color("d9dcdb"))
	_box3("glass", Vector3(-1.4, 0.87, -0.4), Vector3(-0.3, 1.45, 0.1), Color("9fb4b6"))
	_box3("trim", Vector3(1.2, 0, -0.6), Vector3(1.95, 1.85, 0.1), Color("d42a2a") if k != 1 else Color("e9ebea"), true)
	_quad("glass", Vector3(1.27, 0.2, 0.11), Vector3(1.88, 0.2, 0.11), Vector3(1.88, 1.6, 0.11), Vector3(1.27, 1.6, 0.11), Vector3.BACK, Color("5d7b84"))
	for n in 10:
		_turned("trim", Vector3(-0.1 + 0.11 * n, 0.87, -0.25 + 0.18 * (n % 2)), [[0.035, 0.0], [0.035, 0.15], [0.013, 0.2], [0.0, 0.22]], 6, [Color("e0612c"), Color("3c8f4a"), Color("e6d35a"), Color("8fc4de"), Color("43302a")][n % 5])
	for n in 7:
		_turned("leafy", Vector3(-2.0 + 0.22 * (n % 4), 0.02 + 0.2 * (n / 4), 0.1 + 0.2 * (n % 2)), [[0.0, 0.0], [0.09, 0.03], [0.12, 0.12], [0.08, 0.21], [0.0, 0.24]], 8, Color("5f9a3a"))
	for x: float in [-1.6, 2.0]:
		_tube(Vector3(x, 0, -0.7), Vector3(x, 2.55, -0.7), 0.03, 0.03, Color("8d9091"), "steel", 6)
		_tube(Vector3(x, 0, 0.9), Vector3(x, 2.25, 0.9), 0.03, 0.03, Color("8d9091"), "steel", 6)
	_quad("sheet", Vector3(-1.9, 2.22, 1.2), Vector3(2.3, 2.22, 1.2), Vector3(2.3, 2.64, -1.0), Vector3(-1.9, 2.64, -1.0), Vector3(0, 1, 0.2).normalized(), GREEN_SHEET)
	_quad("plain", Vector3(-1.9, 2.2, 1.2), Vector3(2.3, 2.2, 1.2), Vector3(2.3, 2.62, -1.0), Vector3(-1.9, 2.62, -1.0), Vector3.DOWN, Color("a9ada6"))
	_box3("plain", Vector3(-1.9, 1.95, 1.18), Vector3(2.3, 2.24, 1.22), Color("f2efe2"))
	_label(["NƯỚC MÍA · DỪA TƯƠI", "GIẢI KHÁT · CÀ PHÊ", "ĐỒ LƯU NIỆM"][k], Vector3(0.2, 2.1, 1.24), Vector3.BACK, 0.19, 3.8, Color("b32520"), 45.0, 3)
	_light(Vector3(0, 2.1, 0.4), 7.0)


func _plastic_set(c: Vector3, col: Color) -> void:
	_box3("trim", c + Vector3(-0.42, 0.50, -0.42), c + Vector3(0.42, 0.54, 0.42), Color("2f6fb8") if col.r > 0.5 else Color("c8392e"))
	for s: float in [-0.35, 0.35]:
		for t: float in [-0.35, 0.35]:
			_box3("trim", c + Vector3(s - 0.025, 0, t - 0.025), c + Vector3(s + 0.025, 0.5, t + 0.025), Color("d8d9d5"))
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var p := c + Vector3(cos(a), 0, sin(a)) * 0.86
		_turned("trim", p, [[0.17, 0.0], [0.13, 0.38], [0.16, 0.42], [0.0, 0.42]], 8, col)
		var back := Vector3(cos(a), 0, sin(a))
		var sd := back.cross(Vector3.UP) * 0.17
		_quad("trim", p + back * 0.14 - sd + Vector3.UP * 0.4, p + back * 0.14 + sd + Vector3.UP * 0.4, p + back * 0.2 + sd * 0.8 + Vector3.UP * 0.8, p + back * 0.2 - sd * 0.8 + Vector3.UP * 0.8, back, col)
		_quad("trim", p + back * 0.12 - sd + Vector3.UP * 0.4, p + back * 0.12 + sd + Vector3.UP * 0.4, p + back * 0.18 + sd * 0.8 + Vector3.UP * 0.8, p + back * 0.18 - sd * 0.8 + Vector3.UP * 0.8, -back, col.darkened(0.08))


func _pole_lamp(p: Vector2, h: float) -> void:
	_xf = Transform3D.IDENTITY
	var c := _v(p, _h(p))
	_tube(c - Vector3.UP * 0.2, c + Vector3.UP * h, 0.075, 0.045, Color("9aa09f"), "steel", 8)
	_box3("steel", c + Vector3(-0.32, h, -0.14), c + Vector3(0.32, h + 0.1, 0.14), Color("6c7274"))
	_quad("bulb", c + Vector3(-0.28, h - 0.01, -0.11), c + Vector3(0.28, h - 0.01, -0.11), c + Vector3(0.28, h - 0.01, 0.11), c + Vector3(-0.28, h - 0.01, 0.11), Vector3.DOWN, Color("fff1d0"))
	_post_hit(c, 0.08, 3.0)
	_light(c + Vector3.UP * (h - 0.3), 14.0, Color("fff0d6"))


# ---------- đường vào, sân ----------

func _line3(list: Array, from := 0.0, to := 1e9) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := 0.0
	for i in list.size():
		if i > 0:
			s += _g(list[i]).distance_to(_g(list[i - 1]))
		if s >= from and s <= to:
			out.append(_g(list[i]))
	return out


## Điểm cách tim đường `off` m (dương: bên phải theo chiều đi), sau `s` m.
func _beside(line: PackedVector2Array, s: float, off: float) -> Array:
	var left := s
	for i in line.size() - 1:
		var L := line[i].distance_to(line[i + 1])
		if left <= L or i == line.size() - 2:
			var d := (line[i + 1] - line[i]).normalized()
			return [line[i] + d * left + Vector2(-d.y, d.x) * off, d]
		left -= L
	return [line[0], Vector2.RIGHT]


## Hàng rào cây xén vuông vức, bám đất.
func _hedge(line: PackedVector2Array, off: float, from: float, to: float, w := 0.7, h := 0.75) -> void:
	_xf = Transform3D.IDENTITY
	var prev := []
	var s := from
	while s <= to + 0.01:
		var q := _beside(line, s, off)
		var p: Vector2 = q[0]
		var o := Vector2(-q[1].y, q[1].x)
		var y := _h(p)
		var row := []
		for e: Array in [[-0.5, -0.1], [-0.52, 0.8], [-0.36, 1.0], [0.36, 1.0], [0.52, 0.8], [0.5, -0.1]]:
			row.append(_v(p + o * (w * float(e[0]) + 0.03 * sin(s * 5.0 + float(e[1]) * 9.0)), y + h * float(e[1]) * (1.0 + 0.04 * sin(s * 3.1))))
		if not prev.is_empty():
			var col := Color("456b2a").lightened(0.10 * absf(sin(s * 1.7)))
			for k in 5:
				var n := ((row[k + 1] - row[k]) as Vector3).cross(prev[k] - row[k]).normalized()
				var mid := (row[k] + row[k + 1]) * 0.5 - _v(p, y + h * 0.5) as Vector3
				_quad("leafy", prev[k], prev[k + 1], row[k + 1], row[k], n if n.dot(mid) > 0 else -n, col.darkened(0.14 if k in [0, 4] else 0.0))
			_solid(prev[0], row[0], row[2], prev[2])
			_solid(prev[5], row[5], row[3], prev[3])
			_solid(prev[2], row[2], row[3], prev[3])
		else:
			_end_cap(row, -q[1])
		prev = row
		if s < to and s + 1.4 > to:
			s = to
		else:
			s += 1.4
	if not prev.is_empty():
		_end_cap(prev, _beside(line, to, off)[1])


func _end_cap(row: Array, d: Vector2) -> void:
	for k in range(1, 5):
		_tri("leafy", row[0], row[k], row[k + 1], Vector3(d.x, 0, d.y), Color("3d6025"))


func _avenue() -> void:
	var road := _line3(site.service)
	# hàng rào cây hai bên đường bê tông, chừa chỗ rẽ
	for e: Array in [[2.9, 9.0, 27.0], [2.9, 34.0, 48.0], [-2.9, 9.0, 27.0], [-2.9, 34.5, 53.0], [2.9, 82.0, 128.0], [-2.9, 80.0, 126.0], [2.9, 132.0, 176.0], [-2.9, 130.0, 178.0]]:
		_hedge(road, -float(e[0]), e[1], e[2])
	var west: PackedVector2Array = _line3(site.walks[0])
	_hedge(west, 1.9, 4.0, 20.0, 0.6, 0.6)
	_hedge(west, -1.9, 4.0, 36.0, 0.6, 0.6)
	# sơ đồ tuyến, biển mũi tên, ghế gỗ, đèn cầu
	var q := _beside(road, 24.0, -4.3)
	_facing(q[0], -(q[1] as Vector2) * 0.8 + Vector2(-q[1].y, q[1].x) * 0.75)
	_route_board()
	for e: Array in [[56.0, 4.2, "TUYẾN GIÁO DỤC MÔI TRƯỜNG"], [63.0, -4.4, "TUYẾN KIM GIAO – NGỰ LÂM 1.5Km"], [262.0, 3.6, "NGỰ LÂM  ·  KIM GIAO"], [452.0, -3.6, "HỒ  ·  NHÀ SÀN"]]:
		q = _beside(road, e[0], e[1])
		_facing(q[0], -(q[1] as Vector2))
		_arrow_post(e[2], 1.0)
	for e: Array in [[12.0, -4.6], [40.0, 4.5], [46.0, 4.5], [90.0, -4.4], [118.0, 4.4], [150.0, -4.4], [205.0, 3.6], [300.0, -3.6], [380.0, 3.6], [500.0, 3.4]]:
		q = _beside(road, e[0], e[1])
		_facing(q[0], Vector2(-q[1].y, q[1].x) * -signf(e[1]))
		_slat_bench(0.0)
	var s := 6.0
	var k := 0
	while s < 560.0:
		q = _beside(road, s, 3.55 if k % 2 else -3.55)
		_globe(q[0])
		s += 17.0 if s < 100.0 else 28.0
		k += 1
	for e: Array in [[10.0, 2.4], [25.0, -2.4]]:
		q = _beside(west, e[0], e[1])
		_globe(q[0])
	_fountain(_g(site.fountain))
	# thùng rác hình nấm, bồn hoa trước sân
	for e: Array in [[30.0, 4.4], [96.0, -4.0], [240.0, 3.6]]:
		q = _beside(road, e[0], e[1])
		_xf = Transform3D(Basis.IDENTITY, _v(q[0], _h(q[0])))
		_turned("trim", Vector3.ZERO, [[0.22, 0.0], [0.27, 0.62], [0.27, 0.66]], 10, Color("2f7d46"))
		_turned("trim", Vector3.ZERO, [[0.40, 0.72], [0.36, 0.84], [0.0, 1.02]], 10, Color("d8582c"))
		_post_hit(Vector3.ZERO, 0.24, 0.9)
	_xf = Transform3D.IDENTITY
	# bồn hoa tròn giữa ngã tư sân trong
	var c := _g([-5990.6, 7272.6])
	_xf = Transform3D(Basis.IDENTITY, _v(c, _h(c)))
	_turned("brick", Vector3.ZERO, [[2.3, -0.2], [2.3, 0.42], [2.36, 0.42], [2.36, 0.5], [2.05, 0.5], [2.05, 0.4]], 22, Color("a66a52"))
	_turned("soil", Vector3.ZERO, [[2.05, 0.4], [0.0, 0.62]], 22, Color("5d4634"))
	for n in 14:
		_solid(Vector3(cos(TAU * n / 14.0) * 2.3, 0, sin(TAU * n / 14.0) * 2.3), Vector3(cos(TAU * (n + 1) / 14.0) * 2.3, 0, sin(TAU * (n + 1) / 14.0) * 2.3), Vector3(cos(TAU * (n + 1) / 14.0) * 2.3, 0.5, sin(TAU * (n + 1) / 14.0) * 2.3), Vector3(cos(TAU * n / 14.0) * 2.3, 0.5, sin(TAU * n / 14.0) * 2.3))
	for n in 15:
		var a := n * 2.4
		_bush(_xf * Vector3(cos(a) * 0.45 * sqrt(n), 0.5, sin(a) * 0.45 * sqrt(n)), 0.6)


func _route_board() -> void:
	for x: float in [-2.3, 2.3]:
		_box3("wood", Vector3(x - 0.09, -0.3, -0.09), Vector3(x + 0.09, 3.35, 0.09), Color("6b4a2f"))
		_post_hit(Vector3(x, 0, 0), 0.1, 2.5)
	_box3("wood", Vector3(-2.45, 0.95, 0.09), Vector3(2.45, 2.95, 0.15), Color("5d3f28"))
	_solid(Vector3(-2.4, 0.9, 0.1), Vector3(2.4, 0.9, 0.1), Vector3(2.4, 3.0, 0.1), Vector3(-2.4, 3.0, 0.1))
	_quad("plain", Vector3(-2.36, 1.03, 0.156), Vector3(2.36, 1.03, 0.156), Vector3(2.36, 2.87, 0.156), Vector3(-2.36, 2.87, 0.156), Vector3.BACK, Color("dfe9cf"))
	_quad("plain", Vector3(-2.36, 2.42, 0.16), Vector3(2.36, 2.42, 0.16), Vector3(2.36, 2.87, 0.16), Vector3(-2.36, 2.87, 0.16), Vector3.BACK, Color("1d6b3a"))
	var prev := Vector2.INF
	for k in 24: # tuyến đỏ vẽ theo đường thật thu nhỏ
		var t := k / 23.0
		var p := Vector2(-2.0 + 4.0 * t, 1.25 + 0.9 * pow(t, 2.2) + 0.10 * sin(t * 17.0) * t)
		if prev != Vector2.INF:
			_rod3("plain", Vector3(prev.x, prev.y, 0.165), Vector3(p.x, p.y, 0.165), 0.035, Color("d8462f"))
		prev = p
	for m: Array in [[-1.6, 1.9, "Trung tâm vườn"], [-0.2, 1.75, "Vườn thực vật"], [0.9, 2.05, "Rừng Kim Giao"], [1.75, 1.45, "Đỉnh Ngự Lâm"]]:
		_label(m[2], Vector3(m[0], m[1], 0.175), Vector3.BACK, 0.09, 1.1, Color("23402a"), 20.0)
	_label("SƠ ĐỒ TUYẾN DU LỊCH RỪNG KIM GIAO – ĐỈNH NGỰ LÂM (1.5Km)", Vector3(0, 2.73, 0.17), Vector3.BACK, 0.15, 4.5, Color("ffe27a"), 60.0, 2)
	_label("ROUTE SKETCH OF KIM GIAO FOREST – NGU LAM PEAK", Vector3(0, 2.53, 0.17), Vector3.BACK, 0.11, 4.4, Color.WHITE, 40.0, 0)
	for s: float in [-1.0, 1.0]:
		_quad("sheet", Vector3(-2.7, 3.2, s * 0.55), Vector3(2.7, 3.2, s * 0.55), Vector3(2.7, 3.6, 0), Vector3(-2.7, 3.6, 0), Vector3(0, 0.8, s * 0.55).normalized(), GREEN_SHEET)
		_quad("plain", Vector3(-2.7, 3.18, s * 0.55), Vector3(2.7, 3.18, s * 0.55), Vector3(2.7, 3.58, 0), Vector3(-2.7, 3.58, 0), Vector3(0, -0.8, -s * 0.55).normalized(), Color("7b6a52"))


## Biển gỗ hình mũi tên trên cột gỗ; dir 1: chỉ sang phải.
func _arrow_post(text: String, dir: float) -> void:
	_box3("wood", Vector3(-0.07, -0.3, -0.07), Vector3(0.07, 2.3, 0.07), Color("5d3f28"))
	_post_hit(Vector3.ZERO, 0.08, 2.2)
	var a := -0.75 * dir
	var b := 0.85 * dir
	var col := Color("8a5a34")
	_box3("wood", Vector3(minf(a, b), 1.72, 0.07), Vector3(maxf(a, b), 2.08, 0.12), col)
	for z: Array in [[0.12, 1.0], [0.07, -1.0]]:
		_tri("wood", Vector3(b, 1.62, z[0]), Vector3(b, 2.18, z[0]), Vector3(b + 0.3 * dir, 1.9, z[0]), Vector3(0, 0, z[1]), col)
	_quad("wood", Vector3(b, 2.18, 0.07), Vector3(b, 2.18, 0.12), Vector3(b + 0.3 * dir, 1.9, 0.12), Vector3(b + 0.3 * dir, 1.9, 0.07), Vector3(dir, 1, 0).normalized(), col.darkened(0.1))
	_quad("wood", Vector3(b, 1.62, 0.07), Vector3(b, 1.62, 0.12), Vector3(b + 0.3 * dir, 1.9, 0.12), Vector3(b + 0.3 * dir, 1.9, 0.07), Vector3(dir, -1, 0).normalized(), col.darkened(0.2))
	_label(text, Vector3(0.1 * dir, 1.9, 0.135), Vector3.BACK, 0.13, 1.55, Color("f6e7c1"), 40.0, 2)


func _slat_bench(y: float) -> void:
	for x: float in [-0.62, 0.62]:
		_box3("slab", Vector3(x - 0.07, y - 0.25, -0.22), Vector3(x + 0.07, y + 0.40, 0.22), Color("a9a598"))
		_box3("slab", Vector3(x - 0.06, y + 0.40, -0.26), Vector3(x + 0.06, y + 0.84, -0.18), Color("a9a598"))
	for k in 4:
		_box3("wood", Vector3(-0.85, y + 0.40, -0.21 + 0.11 * k), Vector3(0.85, y + 0.44, -0.12 + 0.11 * k), Color("8a5f3a"))
	for k in 3:
		_box3("wood", Vector3(-0.85, y + 0.52 + 0.12 * k, -0.18), Vector3(0.85, y + 0.61 + 0.12 * k, -0.15), Color("8a5f3a"))
	_solid(Vector3(-0.85, y, 0.22), Vector3(0.85, y, 0.22), Vector3(0.85, y + 0.44, 0.22), Vector3(-0.85, y + 0.44, 0.22))
	_solid(Vector3(-0.85, y, -0.2), Vector3(0.85, y, -0.2), Vector3(0.85, y + 0.88, -0.2), Vector3(-0.85, y + 0.88, -0.2))
	_solid(Vector3(-0.85, y + 0.44, 0.22), Vector3(0.85, y + 0.44, 0.22), Vector3(0.85, y + 0.44, -0.2), Vector3(-0.85, y + 0.44, -0.2))


## Đèn cầu trắng trên cột xanh lá.
func _globe(p: Vector2, h := 2.9) -> void:
	_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
	_turned("trim", Vector3.ZERO, [[0.13, -0.15], [0.13, 0.3], [0.05, 0.42], [0.04, h - 0.1], [0.12, h - 0.05], [0.12, h]], 9, Color("2c6b45"))
	_turned("bulb", Vector3.UP * h, [[0.08, 0.0], [0.19, 0.09], [0.21, 0.2], [0.15, 0.34], [0.0, 0.42]], 10, Color("fff4dc"))
	_post_hit(Vector3.ZERO, 0.1, 2.4)
	_light(Vector3(0, h + 0.2, 0), 9.5)


## Đài phun nước ba tầng sẫm màu trong bể tròn.
func _fountain(p: Vector2) -> void:
	_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
	var rim := Color("b7b0a2")
	var dark := Color("4b4d4c")
	_turned("tile", Vector3.ZERO, [[3.3, -0.3], [3.3, 0.55], [3.42, 0.55], [3.42, 0.66], [2.95, 0.66], [2.95, 0.05]], 28, rim)
	_turned("tile", Vector3.ZERO, [[2.95, 0.05], [0.0, 0.06]], 28, Color("4a8f97"))
	for n in 16:
		var a := Vector3(cos(TAU * n / 16.0), 0, sin(TAU * n / 16.0)) * 3.35
		var b := Vector3(cos(TAU * (n + 1) / 16.0), 0, sin(TAU * (n + 1) / 16.0)) * 3.35
		_solid(a, b, b + Vector3.UP * 0.66, a + Vector3.UP * 0.66)
	_turned("granite", Vector3.ZERO, [[0.55, 0.05], [0.42, 0.35], [0.22, 0.5], [0.24, 1.15], [0.5, 1.22], [1.25, 1.42], [1.34, 1.56], [1.22, 1.55], [0.3, 1.38], [0.17, 1.45], [0.18, 2.05], [0.4, 2.12], [0.84, 2.28], [0.9, 2.4], [0.8, 2.38], [0.2, 2.25], [0.12, 2.32], [0.13, 2.82], [0.46, 2.98], [0.5, 3.07], [0.42, 3.05], [0.08, 2.98], [0.09, 3.2], [0.0, 3.42]], 20, dark)
	var pool := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 2.96
	disk.bottom_radius = 2.96
	disk.height = 0.02
	disk.radial_segments = 28
	pool.mesh = disk
	pool.material_override = park.water_mat
	pool.position = _xf.origin + Vector3.UP * 0.50
	pool.visibility_range_end = 260.0
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	for e: Array in [[1.36, 1.5, 0.5, 16], [0.92, 2.36, 1.55, 12], [0.52, 3.04, 2.38, 8]]:
		for k in int(e[3]): # tia nước rơi giữa các tầng
			var a := TAU * k / float(e[3])
			var d := Vector3(cos(a), 0, sin(a))
			var side := d.cross(Vector3.UP) * 0.035
			for m in 3:
				var t0 := m / 3.0
				var t1 := (m + 1) / 3.0
				var p0 := d * (float(e[0]) + 0.18 * t0) + Vector3.UP * lerpf(e[1], e[2], t0 * t0)
				var p1 := d * (float(e[0]) + 0.18 * t1) + Vector3.UP * lerpf(e[1], e[2], t1 * t1)
				_quad("glass", p0 - side, p0 + side, p1 + side, p1 - side, d, Color("d9eef2"))


# ---------- cổng trong ----------

func _inner_gate() -> void:
	var road := _line3(site.service)
	var at := 0.0
	var best := 1e9
	var c := _g(site.inner_gate)
	for k in 400:
		var d: float = (_beside(road, k, 0.0)[0] as Vector2).distance_to(c)
		if d < best:
			best = d
			at = k
	var q := _beside(road, at, 0.0)
	_facing(q[0], -q[1])
	var old := Color("b3ab98")
	for s: float in [-1.0, 1.0]:
		var x := s * 2.75
		_box3("ramp", Vector3(x - 0.5, -0.5, -0.5), Vector3(x + 0.5, 3.0, 0.5), old, true)
		_box3("ramp", Vector3(x - 0.6, 2.62, -0.6), Vector3(x + 0.6, 2.8, 0.6), old.lightened(0.08))
		_box3("ramp", Vector3(x - 0.6, -0.5, -0.6), Vector3(x + 0.6, 0.32, 0.6), old.darkened(0.15))
		var prof := []
		for k in 7:
			prof.append([0.52 * cos(PI * 0.5 * k / 6.0), 3.0 + 0.55 * sin(PI * 0.5 * k / 6.0)])
		_turned("ramp", Vector3(x, 0, 0), prof, 12, old)
		for e: float in [-1.0, 1.0]: # hốc vòm trên thân trụ
			var z := e * 0.505
			var n := Vector3(0, 0, e)
			_quad("plain", Vector3(x - 0.26, 0.75, z), Vector3(x + 0.26, 0.75, z), Vector3(x + 0.26, 1.85, z), Vector3(x - 0.26, 1.85, z), n, Color("5a5549"))
			for k in 8:
				var a := PI * k / 8.0
				var b := PI * (k + 1) / 8.0
				_tri("plain", Vector3(x, 1.85, z), Vector3(x + cos(a) * 0.26, 1.85 + sin(a) * 0.26, z), Vector3(x + cos(b) * 0.26, 1.85 + sin(b) * 0.26, z), n, Color("5a5549"))
		# cánh cổng sắt mở vào trong
		var hinge := Vector3(s * 2.2, 0, -0.1)
		for k in 9:
			var p := hinge + Vector3(-s * 0.05, 0, -0.24 * k)
			_box3("steel", p + Vector3(-0.015, 0.12, -0.015), p + Vector3(0.015, 1.75 + 0.18 * sin(PI * k / 8.0), 0.015), Color("4a4f4c"))
		for y: float in [0.15, 0.9, 1.7]:
			_box3("steel", hinge + Vector3(-s * 0.05 - 0.02, y, -1.95), hinge + Vector3(-s * 0.05 + 0.02, y + 0.04, 0.0), Color("4a4f4c"))
		_solid(hinge, hinge + Vector3(0, 0, -1.95), hinge + Vector3(0, 1.75, -1.95), hinge + Vector3(0, 1.75, 0))
	# băng rôn vòm xanh
	for k in 12:
		var t0 := k / 12.0
		var t1 := (k + 1) / 12.0
		var a := Vector3(lerpf(-2.7, 2.7, t0), 3.35 + 0.85 * sin(PI * t0), 0)
		var b := Vector3(lerpf(-2.7, 2.7, t1), 3.35 + 0.85 * sin(PI * t1), 0)
		for e: float in [-1.0, 1.0]:
			_quad("plain", a + Vector3(0, 0, e * 0.03), b + Vector3(0, 0, e * 0.03), b + Vector3(0, 0.62, e * 0.03), a + Vector3(0, 0.62, e * 0.03), Vector3(0, 0, e), Color("1f7a42"))
		_rod3("steel", a, b, 0.05, Color("d7dad8"))
		_rod3("steel", a + Vector3.UP * 0.62, b + Vector3.UP * 0.62, 0.05, Color("d7dad8"))
	_label("RỪNG LÀ LÁ PHỔI XANH", Vector3(0, 4.48, 0.05), Vector3.BACK, 0.30, 4.2, Color("fff3b0"), 90.0, 4)
	_label("TUYẾN KIM GIAO – NGỰ LÂM", Vector3(0, 4.12, 0.05), Vector3.BACK, 0.17, 3.4, Color.WHITE, 60.0, 2)
	# rào nứa đan mắt cáo hai bên
	for s: float in [-1.0, 1.0]:
		for k in 34:
			var x := s * (3.3 + 0.32 * k)
			var g0 := _drop(Vector3(x, 0, 0))
			var g1 := _drop(Vector3(x + s * 0.32, 0, 0))
			var tan := Color("a98f5f").darkened(0.12 * (k % 3))
			_rod3("wood", Vector3(x, g0 + 0.05, 0), Vector3(x + s * 0.32, g1 + 1.25, 0.02), 0.028, tan)
			_rod3("wood", Vector3(x, g0 + 1.25, 0), Vector3(x + s * 0.32, g1 + 0.05, -0.02), 0.028, tan)
			if k % 6 == 0:
				_tube(Vector3(x, g0 - 0.2, 0), Vector3(x, g0 + 1.42, 0), 0.045, 0.045, Color("8d7447"), "wood", 7)
			_rod3("wood", Vector3(x, g0 + 1.27, 0), Vector3(x + s * 0.32, g1 + 1.27, 0), 0.05, tan)
			_solid(Vector3(x, g0, 0), Vector3(x + s * 0.32, g1, 0), Vector3(x + s * 0.32, g1 + 1.3, 0), Vector3(x, g0 + 1.3, 0))
	for e: Array in [[-3.6, 1.2, "KHÔNG HÚT THUỐC TRONG RỪNG"], [3.7, 1.2, "ĐƯỜNG VÀO ĐỘNG VẬT BÁN HOANG DÃ"]]:
		var keep := _xf
		_xf = keep * Transform3D(Basis.IDENTITY, Vector3(e[0], 0, e[1]))
		_board2(1.3, 0.9, 0.6, SIGN_GREEN, Color("6b4a2f"), [[e[2], 0.12, Color.WHITE]])
		_xf = keep


## Cao độ mặt đất tại một điểm của khung hiện tại, tính trong khung đó.
func _drop(p: Vector3) -> float:
	var w := _xf * p
	return ground.height(w.x, w.z) - _xf.origin.y


# ---------- hồ và nhà sàn ----------

func _lake() -> void:
	var y: float = site.shore
	var straw := Color("8f7a4f")
	var bamboo := Color("b0905a")
	for k in site.bungalows.size():
		var p := _g(site.bungalows[k])
		_facing(p, Vector2(0.988, 0.15), y)
		# sàn trên cọc, vách nứa, cửa trắng, mái lá hai dốc quay đầu hồi ra hồ
		_box3("wood", Vector3(-1.55, 0.35, -2.3), Vector3(1.55, 0.47, 3.3), Color("7a5b3c"), true)
		for x: float in [-1.4, 0.0, 1.4]:
			for z: float in [-2.1, 0.4, 2.9]:
				_tube(Vector3(x, -1.2 if z > 2 else -0.4, z), Vector3(x, 0.36, z), 0.09, 0.09, Color("8d897c"), "slab", 7)
		_holed("wood", -1.4, 1.4, 0.45, 2.45, 1.2, 1.0, [[-0.5, 0.5, 0.45, 2.3]], bamboo)
		_quad("wood", Vector3(-1.4, 0.45, -2.1), Vector3(1.4, 0.45, -2.1), Vector3(1.4, 2.45, -2.1), Vector3(-1.4, 2.45, -2.1), Vector3.FORWARD, bamboo)
		for s: float in [-1.0, 1.0]:
			_quad("wood", Vector3(s * 1.4, 0.45, -2.1), Vector3(s * 1.4, 0.45, 1.2), Vector3(s * 1.4, 2.45, 1.2), Vector3(s * 1.4, 2.45, -2.1), Vector3(s, 0, 0), bamboo.darkened(0.06))
			_solid(Vector3(s * 1.4, 0.45, -2.1), Vector3(s * 1.4, 0.45, 1.2), Vector3(s * 1.4, 2.45, 1.2), Vector3(s * 1.4, 2.45, -2.1))
			_box3("trim", Vector3(s * 1.4 - 0.05, 0.45, 1.16), Vector3(s * 1.4 + 0.05, 2.5, 1.26), Color("5d4327"))
			for z: float in [2.0, 3.2]:
				_tube(Vector3(s * 1.45, 0.45, z), Vector3(s * 1.45, 1.35, z), 0.04, 0.04, Color("6d4e31"), "wood", 6)
			for h: float in [0.9, 1.32]:
				_tube(Vector3(s * 1.45, h, 1.25), Vector3(s * 1.45, h, 3.2), 0.03, 0.03, Color("6d4e31"), "wood", 6)
			_solid(Vector3(s * 1.45, 0.45, 1.25), Vector3(s * 1.45, 0.45, 3.2), Vector3(s * 1.45, 1.35, 3.2), Vector3(s * 1.45, 1.35, 1.25))
		for h: float in [0.9, 1.32]:
			_tube(Vector3(-1.45, h, 3.2), Vector3(1.45, h, 3.2), 0.03, 0.03, Color("6d4e31"), "wood", 6)
		_solid(Vector3(-1.45, 0.45, 3.2), Vector3(1.45, 0.45, 3.2), Vector3(1.45, 1.35, 3.2), Vector3(-1.45, 1.35, 3.2))
		_solid(Vector3(-1.4, 0.45, -2.1), Vector3(1.4, 0.45, -2.1), Vector3(1.4, 2.45, -2.1), Vector3(-1.4, 2.45, -2.1))
		_box3("trim", Vector3(-0.5, 0.45, 1.13), Vector3(0.5, 2.3, 1.19), Color("ecebe4"), true)
		_box3("trim", Vector3(-0.36, 1.35, 1.19), Vector3(0.36, 2.1, 1.21), Color("cfd6d6"))
		_thatch(-1.95, 1.95, -2.6, 2.3, 2.35, 1.75, straw)
		_box3("bulb", Vector3(-0.09, 2.05, 1.3), Vector3(0.09, 2.25, 1.46), Color("ffe3ad"))
		if k % 3 == 1:
			_light(Vector3(0, 2.1, 1.9), 7.0)
		for h in 5: # thang xuống nước
			_rod3("wood", Vector3(-0.3, 0.3 - 0.3 * h, 3.42), Vector3(0.3, 0.3 - 0.3 * h, 3.42), 0.05, Color("6d4e31"))
		for s: float in [-0.3, 0.3]:
			_rod3("wood", Vector3(s, 0.5, 3.36), Vector3(s, -1.2, 3.46), 0.05, Color("6d4e31"))
	_xf = Transform3D.IDENTITY
	# lan can gỗ dọc lối đi sau dãy nhà, đèn nấm
	var walk := [[-5636.6, 7556.0], [-5634.9, 7568.0], [-5633.0, 7580.0], [-5631.0, 7594.0], [-5629.0, 7604.6]]
	for i in walk.size() - 1:
		_timber_rail(_g(walk[i]), _g(walk[i + 1]))
	for q: Array in [[-5624.8, 7551.0], [-5616.0, 7546.8], [-5608.0, 7543.6], [-5607.8, 7533.0], [-5612.2, 7528.4], [-5622.0, 7528.6]]:
		_bollard_light(_g(q))
	# bể hoa và ghế trên sân lát đá, bàn uống nước
	var c := _g([-5617.6, 7537.6])
	_xf = Transform3D(Basis(Vector3.UP, 0.2), _v(c, _h(c)))
	_planter3(-2.2, 2.2, -0.6, 0.6, 0.45, Color("8c8577"))
	for q: Array in [[-5611.6, 7534.0, "e6e2d4"], [-5613.6, 7543.0, "2f8a5a"], [-5621.6, 7544.6, "e6e2d4"]]:
		var p := _g([q[0], q[1]])
		_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
		_plastic_set(Vector3.ZERO, Color("e9e8e2"))
		_parasol(Vector3(0.0, 0, 0.0), 1.45, Color(q[2]))
	# sàn gỗ phía bắc: lan can ba phía
	var ring := [[-5627.4, 7603.7], [-5614.8, 7602.7], [-5614.6, 7594.7], [-5620.6, 7594.9]]
	for i in ring.size() - 1:
		_timber_rail(_g(ring[i]), _g(ring[i + 1]))
	# bè nổi giữa hồ, cầu gỗ nối bờ nam
	var raft := _g([-5588.0, 7562.0])
	_xf = Transform3D(Basis(Vector3.UP, 0.35), _v(raft, float(site.water)))
	for x: float in [-1.6, 0.0, 1.6]:
		_tube(Vector3(x, 0.0, -2.4), Vector3(x, 0.0, 2.4), 0.3, 0.3, Color("2f6fb8"), "trim", 9)
	for k in 9:
		_box3("wood", Vector3(-2.2, 0.28, -2.5 + 0.56 * k), Vector3(2.2, 0.36, -2.02 + 0.56 * k), Color("9a7b54"))
	_xf = Transform3D.IDENTITY
	_swans()
	# bụi hoa bên hồ
	var lake := []
	for q: Array in site.lake:
		lake.append(_g(q))
	var mid := Vector2.ZERO
	for p: Vector2 in lake:
		mid += p / lake.size()
	for i in range(4, 11):
		for k in 6:
			var p: Vector2 = (lake[i] as Vector2).lerp(lake[(i + 1) % lake.size()], k / 6.0)
			p += (p - mid).normalized() * _rng.randf_range(1.6, 3.4)
			_bush(_v(p, _h(p)), _rng.randf_range(0.6, 1.2))


## Mái lá dày hai dốc, sống mái dọc trục z, hai đầu có diềm.
func _thatch(x0: float, x1: float, z0: float, z1: float, y: float, rise: float, col: Color) -> void:
	var xm := (x0 + x1) * 0.5
	for s: float in [-1.0, 1.0]:
		var e := x1 if s > 0 else x0
		var n := Vector3(s * rise, (x1 - x0) * 0.5, 0).normalized()
		const M := 5
		for k in M: # từng lớp tranh so le
			var a := k / float(M)
			var b := (k + 1) / float(M) + 0.05
			var p0 := Vector3(lerpf(e, xm, a), y + rise * a + 0.07, 0)
			var p1 := Vector3(lerpf(e, xm, minf(b, 1.0)), y + rise * minf(b, 1.0), 0)
			_quad("thatch", Vector3(p0.x, p0.y, z0), Vector3(p0.x, p0.y, z1), Vector3(p1.x, p1.y, z1), Vector3(p1.x, p1.y, z0), n, col.lightened(0.05 * (k % 2)))
			_quad("thatch", Vector3(p0.x, p0.y - 0.12, z0), Vector3(p0.x, p0.y - 0.12, z1), Vector3(p0.x, p0.y, z1), Vector3(p0.x, p0.y, z0), Vector3(s, 0, 0), col.darkened(0.3))
		_quad("thatch", Vector3(e, y - 0.06, z0), Vector3(e, y - 0.06, z1), Vector3(xm, y + rise - 0.1, z1), Vector3(xm, y + rise - 0.1, z0), -n, col.darkened(0.45))
	for z: float in [z0 + 0.35, z1 - 0.35]:
		var out := Vector3(0, 0, 1.0 if z > (z0 + z1) * 0.5 else -1.0)
		_tri("wood", Vector3(x0 + 0.35, y, z), Vector3(x1 - 0.35, y, z), Vector3(xm, y + rise - 0.2, z), out, Color("9c7d4e"))
	_tube(Vector3(xm, y + rise + 0.02, z0 - 0.05), Vector3(xm, y + rise + 0.02, z1 + 0.05), 0.13, 0.13, col.darkened(0.2), "thatch", 7)


func _timber_rail(a: Vector2, b: Vector2) -> void:
	_xf = Transform3D.IDENTITY
	var n := maxi(1, int(a.distance_to(b) / 1.9))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		var c := _v(p, _h(p))
		_tube(c - Vector3.UP * 0.2, c + Vector3.UP * 0.98, 0.05, 0.05, Color("7a5837"), "wood", 7)
		if k < n:
			var q := a.lerp(b, float(k + 1) / n)
			var d := _v(q, _h(q))
			for h: float in [0.45, 0.9]:
				_tube(c + Vector3.UP * h, d + Vector3.UP * h, 0.035, 0.035, Color("8a6540"), "wood", 6, false)
			_solid(c, d, d + Vector3.UP * 0.95, c + Vector3.UP * 0.95)


func _bollard_light(p: Vector2) -> void:
	_xf = Transform3D(Basis.IDENTITY, _v(p, _h(p)))
	_turned("trim", Vector3.ZERO, [[0.09, 0.0], [0.09, 0.62]], 9, Color("3b3f3d"))
	_turned("bulb", Vector3.ZERO, [[0.075, 0.62], [0.075, 0.78]], 9, Color("ffe9c0"))
	_turned("trim", Vector3.ZERO, [[0.14, 0.78], [0.12, 0.84], [0.0, 0.88]], 9, Color("3b3f3d"))
	_light(Vector3(0, 0.9, 0), 6.0)


## Thiên nga và ngỗng bơi gần bờ tây.
func _swans() -> void:
	for q: Array in [[-5618.0, 7566.0, 0.4, 1.0], [-5615.6, 7568.4, 0.9, 1.0], [-5610.0, 7556.6, 2.4, 1.0], [-5606.4, 7575.0, -1.2, 0.72], [-5605.0, 7576.2, -1.0, 0.72], [-5607.6, 7576.6, -1.5, 0.72], [-5598.6, 7552.4, 3.0, 0.72]]:
		var k: float = q[3]
		_xf = Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * k), _v(_g([q[0], q[1]]), float(site.water)))
		var white := Color("f2f1ec") if k > 0.9 else Color("cfc9bc")
		var rows := [[-0.55, 0.02, 0.20], [-0.38, 0.16, 0.16], [-0.1, 0.24, 0.13], [0.18, 0.21, 0.12], [0.36, 0.10, 0.14], [0.42, 0.03, 0.18]]
		for i in rows.size() - 1:
			for m in 8:
				var a := TAU * m / 8.0
				var b := TAU * (m + 1) / 8.0
				var pt := func(r: Array, t: float) -> Vector3: return Vector3(cos(t) * r[1], r[2] + sin(t) * r[1] * 0.8, r[0])
				var v0: Vector3 = pt.call(rows[i], a)
				var v2: Vector3 = pt.call(rows[i + 1], b)
				_quad("plain", v0, pt.call(rows[i], b), v2, pt.call(rows[i + 1], a), Vector3(cos((a + b) * 0.5), sin((a + b) * 0.5), 0), white)
		var neck := [Vector3(0, 0.24, 0.34), Vector3(0, 0.44, 0.44), Vector3(0, 0.66, 0.38), Vector3(0, 0.82, 0.36), Vector3(0, 0.86, 0.48)]
		for i in 4:
			_tube(neck[i], neck[i + 1], 0.055 - 0.006 * i, 0.049 - 0.006 * i, white, "plain", 7)
		_tube(neck[4], neck[4] + Vector3(0, -0.04, 0.12), 0.045, 0.012, Color("e08a2c"), "plain", 6)
	_xf = Transform3D.IDENTITY


func _water() -> void:
	var ring := PackedVector2Array()
	for q: Array in site.lake:
		ring.append(_g(q))
	var grown := Geometry2D.offset_polygon(ring, 0.9)[0]
	var ids := Geometry2D.triangulate_polygon(grown)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, ids.size(), 3):
		var a := grown[ids[t]]
		var b := grown[ids[t + 1]]
		var c := grown[ids[t + 2]]
		if (b - a).cross(c - a) < 0.0:
			var s := b
			b = c
			c = s
		for p: Vector2 in [a, b, c]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, float(site.water), p.y))
	var mi := MeshInstance3D.new()
	mi.name = "ParkLake"
	mi.mesh = st.commit()
	mi.material_override = park.water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 1500.0
	add_child(mi)


# ---------- xe, cây cọ, người ----------

func _vehicles() -> void:
	var maker := StreetDetails.new()
	var cars := []
	var lot := Vector2(-0.819, -0.574) # hướng cạnh dài bãi xe theo Godot (x, z)
	var put := func(q: Array, d: Vector2, kind: int, col := Color.TRANSPARENT) -> void:
		var p := _g([q[0], q[1]])
		cars.append([Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), _v(p, _h(p) + 0.01)), maker._car_color(_rng) if col.a == 0.0 else col, kind])
	for k in 7:
		if k != 3:
			put.call([-6109.2 + 6.6 * 0.58 * k, 7274.0 - 6.6 * 0.815 * k * 0.55 + 5.0], Vector2(0.80, 0.60), [0, 1, 1, 2, 0, 3, 4][k])
	for q: Array in [[-6108.0, 7300.0, 1], [-6105.0, 7296.0, 4], [-6102.0, 7291.6, 0]]:
		put.call(q, lot, int(q[2]))
	for q: Array in [[-6036.4, 7291.4, 1]]:
		put.call(q, Vector2(0.313, -0.95), int(q[2]), Color("e9e8e2"))
	put.call([-6014.0, 7213.0, 1], Vector2(0.9, 0.42), 1)
	_cars_fine(cars, park.car_mat)
	# xe khách đoàn đỗ mép bãi
	var body := StaticBody3D.new()
	body.name = "CoachBody"
	add_child(body)
	var at := []
	var paint := PackedColorArray()
	for q: Array in [[-6111.0, 7311.6, "e9e8e2"], [-6106.4, 7307.6, "2b8f8d"]]:
		var p := _g(q)
		var t := _stand(p, Vector2(0.57, -0.82), _h(p) + 0.02) * Transform3D(Basis(Vector3.UP, PI * 0.5))
		at.append(t)
		paint.append(Color(q[2]))
		var box := BoxShape3D.new()
		box.size = HeavyModels.BULK[HeavyModels.COACH]
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = t.translated_local(Vector3(0, box.size.y * 0.5, 0))
		if StreetDetails.MODELS:
			body.add_child(shape)
		else:
			shape.free()
	if StreetDetails.MODELS:
		var coach := HeavyModels.heavy(HeavyModels.COACH)
		coach.surface_set_material(0, park.car_mat)
		_multi("PCoach", coach, at, 60.0, 0.0, 700.0, true, PackedColorArray(), paint)
	# xe máy dưới mái che và trước quán
	var bikes := []
	var h: Dictionary = site.houses.xe_may
	var frame := _stand(_g(h.c), Vector2(h.u[0], -float(h.u[1])), float(h.y))
	for k in 34:
		if k % 9 == 7:
			continue
		var p := frame * Vector3(-14.4 + 0.85 * k, 0.05, -2.2)
		bikes.append(Transform3D(frame.basis * Basis(Vector3.UP, _rng.randf_range(-0.1, 0.1)), p))
	for q: Array in [[-6074.0, 7224.0, 1.0], [-6075.4, 7223.4, 1.1], [-6076.6, 7223.0, 0.9], [-6120.0, 7262.4, 2.2], [-6119.2, 7261.4, 2.3], [-5521.0, 7462.0, 0.4], [-5519.6, 7462.4, 0.5]]:
		var p := _g(q)
		bikes.append(Transform3D(Basis(Vector3.UP, q[2]), _v(p, _h(p) + 0.02)))
	_bikes_fine(bikes, park.car_mat, "ParkBikes")
	maker.free()


func _palms() -> void:
	var at := []
	var f := _g(site.fountain)
	for k in 8: # cau vua quanh đài phun nước, gốc quét vôi trắng
		var a := TAU * k / 8.0 + 0.3
		at.append(f + Vector2(cos(a), sin(a)) * 5.2)
	for q: Array in [[-6042.6, 7297.4], [-6040.6, 7290.8], [-6002.4, 7306.0], [-6004.4, 7299.6], [-6049.0, 7289.0], [-6060.0, 7292.4], [-6071.0, 7288.0], [-6030.6, 7330.6], [-6014.0, 7335.0], [-6046.6, 7326.6], [-6014.8, 7303.0]]: # cây cuối: cây lớn trước góc phải nhà chính (ảnh)
		at.append(_g(q))
	var list := []
	for p: Vector2 in at:
		var y := _h(p)
		list.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.82, 1.05)), _v(p, y - 0.1)))
	for q: Array in [[-6011.6, 7306.4, 0.52], [-6010.4, 7305.2, 0.62], [-6010.8, 7307.8, 0.48], [-6008.8, 7306.8, 0.58], [-6007.6, 7308.6, 0.5], [-6009.0, 7309.4, 0.42]]: # khóm cau bụi bên phải nhà chính (ảnh)
		var p := _g(q)
		list.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * float(q[2])), _v(p, _h(p) - 0.1)))
	_multi("ParkPalm", _royal_palm(true), list, 80.0, 0.0, 70.0, true, PackedColorArray(), PackedColorArray(), _mats.plain)
	_multi("ParkPalmFar", _royal_palm(false), list, 80.0, 70.0, 620.0, true, PackedColorArray(), PackedColorArray(), _mats.plain)
	var body := StaticBody3D.new()
	body.name = "ParkPalmBody"
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 5.0
	for t: Transform3D in list.slice(0, at.size()):
		var c := CollisionShape3D.new()
		c.shape = shape
		c.position = t.origin + Vector3.UP * 2.5
		body.add_child(c)
	add_child(body)


func _people() -> void:
	var road := _line3(site.service)
	var stroll := func(s0: float, s1: float, off: float, kind: String) -> void:
		var path := PackedVector3Array()
		var n := maxi(1, int(absf(s1 - s0) / 7.0))
		for k in n + 1:
			var p: Vector2 = _beside(road, lerpf(s0, s1, float(k) / n), off)[0]
			path.append(_v(p, _h(p) + 0.01))
		Crowd.add(kind, path, 0.0, false, Crowd.SHIRTS[_rng.randi() % Crowd.SHIRTS.size()])
	for e: Array in [[4.0, 80.0, 0.9, "nam_tre"], [10.0, 90.0, 1.4, "nu_tre"], [130.0, 60.0, -0.9, "nu_vay"], [150.0, 260.0, 0.8, "nam_so_mi"], [420.0, 300.0, -0.8, "nam_tre"], [430.0, 312.0, -1.3, "nu_tre"], [470.0, 560.0, 0.7, "nam_tre"]]:
		stroll.call(e[0], e[1], e[2], e[3])
	for q: Array in [[-6071.0, 7257.6, 3], [-6051.4, 7248.8, 2], [-6063.0, 7249.0, 2], [-6093.4, 7290.6, 3], [-6100.0, 7300.4, 2], [-6026.0, 7291.0, 3], [-6036.0, 7265.0, 2], [-5993.0, 7276.6, 2], [-5814.0, 7340.6, 2], [-5616.4, 7539.4, 2], [-5611.0, 7531.0, 2], [-5620.0, 7599.0, 2]]:
		var p := _g(q)
		Crowd.add_group(_v(p, _h(p) + 0.01), int(q[2]), _rng)
	for q: Array in [[-6048.0, 7245.6, 2.2, "nam_so_mi"], [-6057.0, 7247.8, 1.2, "nam_so_mi"], [-6090.4, 7294.9, 4.2, "co_cho"], [-6097.4, 7304.7, 4.2, "co_cho"], [-6104.4, 7314.3, 4.2, "co_cho"]]:
		var p := _g(q)
		Crowd.add(q[3], PackedVector3Array([_v(p, _h(p) + 0.01)]), q[2], false, Color("4d7a55") if q[3] == "nam_so_mi" else Color("d8b04a"))
