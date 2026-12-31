class_name Landmarks
extends MeshKit
## Chợ Cát Bà và ba trường ở Hà Sen (THPT Cát Bà, THCS thị trấn Cát Bà, Tiểu học Nguyễn Văn Trỗi).
## Mặt bằng: OSM + đo trên ảnh Esri (tools/landmarks.py -> data/landmarks.json). Chiều cao tầng, chi tiết mặt nhà, cổng: ESTIMATED
## theo ảnh chụp. Hàng hóa, người, xe, ghế, cây: TRANG TRÍ. Không dùng biển hiệu hay nhãn hàng thật.

const FH := 3.9 # m: chiều cao một tầng lớp học (ESTIMATED, đo trên hai ảnh chụp từ trên cao: 3,9–4,2)
const DARK := Color("3a2723") # gỗ cửa sẫm
const RED := Color("b3392f")
const SHEET := Color("864d46") # tôn đỏ mái chợ
const PLINTH := 0.3
const SCHOOL := {
	"pt": {"wall": "f1d99f", "inner": "f3d384", "col": "f0d9a0", "cap": "8c5a47", "band": "b4523f", "brick": "9a4236", "roof": "a62f24", "g": 2.4, "bay": 3.9, "pave": "c79d8c"},
	"cs": {"wall": "e6bd5e", "inner": "eacb7c", "col": "edc565", "cap": "8a3a26", "band": "8a3a26", "brick": "9c3a26", "roof": "e9e6dc", "g": 2.4, "bay": 2.06, "pave": "aaa59a"},
	"nv": {"wall": "f0e6c9", "inner": "eedfb4", "col": "f5efdc", "cap": "e4d8b8", "band": "e9dfc4", "brick": "f0e8d2", "roof": "8c3c4a", "g": 2.4, "bay": 3.75, "pave": "a39f98"},
}

## Bồn hàng rào cây chân hai cánh trường tiểu học: [s đầu, s cuối, t đầu, t cuối], chừa lối ra hành lang.
const NV_HEDGES := [[10.55, 11.5, 14.0, 24.5], [10.55, 11.5, 27.0, 38.0], [10.55, 11.5, 41.0, 57.4], [44.9, 45.85, 14.0, 24.5], [44.9, 45.85, 27.0, 38.0], [44.9, 45.85, 41.0, 57.4]]

## Dải hoa trước dãy B và dãy C trường THCS (dọc trục từng dãy), chừa lối vào các gian để trống.
const CS_STRIPS := [[[4.4, 9.9], [12.6, 18.0], [20.8, 26.2], [29.0, 34.4]], [[0.6, 5.8], [9.5, 14.0], [17.7, 22.3], [25.9, 30.5]]]

var data := {}
var walk_paths: Array = [] # [tên, PackedVector3Array] để tests/check_catco.gd đi thử
var night_mats: Array = []
var lamps: Array[OmniLight3D] = [] # đèn trong chợ, StreetLights bật/tắt theo giờ
var _o := Vector2.ZERO
var _u := Vector2.RIGHT
var _n := Vector2.UP
var _mats := {}
var _cloth: Material


static func load_data() -> Dictionary:
	if not FileAccess.file_exists("res://data/landmarks.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))


func build(pool_mat: Material, leaf_mat: Material, noise: Texture2D, bike_mat: Material) -> void:
	data = load_data()
	if data.is_empty():
		return
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/bulb.gdshader")
	var pane := ShaderMaterial.new()
	pane.shader = load("res://shaders/pane.gdshader")
	night_mats = [glow, pane]
	var sheet := ShaderMaterial.new()
	sheet.shader = load("res://shaders/sheet_metal.gdshader")
	sheet.set_shader_parameter("noise_tex", noise)
	var net := StandardMaterial3D.new()
	net.albedo_color = Color(0.085, 0.10, 0.10, 0.66) # lưới đen (ảnh 2022)
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.roughness = 0.95
	var water: ShaderMaterial = pool_mat.duplicate()
	water.set_shader_parameter("tint", Vector3(0.05, 0.42, 0.52))
	_cloth = Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.85, true)
	_mats = {
		"wall": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.35, 0.8),
		"plain": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.3, 0.75, true),
		"trim": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.2, 0.6), # cửa, lan can: chi tiết chỉ vẽ khi gần
		"thin": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.2, 0.6, true),
		"brick": Pbr.surface(15.0, 1.1, 0.7, 0.85),
		"tile": Pbr.surface(Pbr.L_ROOF, 3.0, 0.8, 0.8, true),
		"paver": Pbr.surface(6.0, 2.4, 0.75, 0.9),
		"concrete": Pbr.surface(12.0, 3.2, 0.6, 0.9),
		"granite": Pbr.surface(7.0, 2.0, 0.8, 0.45),
		"soil": Pbr.surface(Pbr.L_FOLIAGE, 1.3, 1.0, 0.95),
		"wood": Pbr.surface(Pbr.L_BARK, 1.1, 0.6, 0.85),
		"steel": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.15, 0.4, true),
		"glass": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.05, 0.14),
		"pane": pane,
		"bulb": glow,
		"sheet": sheet,
		"net": net,
		"pool": water,
	}
	_site("Market", _market)
	_site("SchoolPT", _school_pt)
	_site("SchoolCS", _school_cs)
	_site("SchoolNV", _school_nv)
	_copies(leaf_mat, bike_mat)


## Mỗi khu một nhóm lưới riêng để khuất tầm nhìn là bỏ cả khu.
func _site(prefix: String, make: Callable) -> void:
	_hit = PackedVector3Array()
	_begin(_mats.keys())
	make.call()
	_finish(_mats, prefix, 2200.0, ["trim", "thin", "glass", "pane", "bulb", "pool", "net", "granite", "paver", "soil"])
	for c in get_children():
		if c is MeshInstance3D and str(c.name).begins_with(prefix + "_"):
			var k := str(c.name).trim_prefix(prefix + "_")
			if k in ["trim", "thin", "bulb", "pane"]:
				c.visibility_range_end = 420.0
			elif k in ["glass", "soil", "net", "steel"]:
				c.visibility_range_end = 900.0


# ---------- hệ trục riêng của từng khối ----------

func _frame(d: Dictionary) -> void:
	_o = Vector2(d.o[0], -float(d.o[1]))
	_u = Vector2(d.u[0], -float(d.u[1]))
	_n = Vector2(d.n[0], -float(d.n[1]))


func _frame_line(a: Array, b: Array, n: Array) -> float:
	_o = Vector2(a[0], -float(a[1]))
	var e := Vector2(b[0], -float(b[1]))
	_u = (e - _o).normalized()
	_n = Vector2(n[0], -float(n[1]))
	return _o.distance_to(e)


func _p(s: float, t: float) -> Vector2:
	return _o + _u * s + _n * t


func _q(s: float, t: float, y: float) -> Vector3:
	var p := _p(s, t)
	return Vector3(p.x, y, p.y)


## Hướng vuông góc với trục u về phía n: chữ dài phải song song với tường, trục n đo từ bản đồ có thể lệch vài phần nghìn.
func _face() -> Vector3:
	var o := _u.orthogonal()
	return _d3(o if o.dot(_n) > 0.0 else -o)


func _d3(v: Vector2) -> Vector3:
	return Vector3(v.x, 0, v.y)


func _rect(s0: float, s1: float, t0: float, t1: float) -> PackedVector2Array:
	return PackedVector2Array([_p(s0, t0), _p(s1, t0), _p(s1, t1), _p(s0, t1)])


## Hộp theo trục riêng; `under`: vẽ cả mặt đáy (sàn hành lang, dầm nhìn từ dưới lên).
func _box(mat: String, s0: float, s1: float, t0: float, t1: float, y0: float, y1: float, col: Color, solid := false, under := false) -> void:
	_block(mat, _p((s0 + s1) * 0.5, (t0 + t1) * 0.5), _u, s1 - s0, t1 - t0, y0, y1, col, solid)
	if under:
		_quad(mat, _q(s0, t0, y0), _q(s1, t0, y0), _q(s1, t1, y0), _q(s0, t1, y0), Vector3.DOWN, col.darkened(0.12))


## Mảng phẳng đứng từ a tới b.
func _panel(mat: String, a: Vector2, b: Vector2, y0: float, y1: float, n: Vector2, col: Color) -> void:
	_quad(mat, _v(a, y0), _v(b, y0), _v(b, y1), _v(a, y1), _d3(n), col)


func _hit_box(s0: float, s1: float, t0: float, t1: float, y0: float, y1: float) -> void:
	var r := _rect(s0, s1, t0, t1)
	for i in 4:
		_solid(_v(r[i], y0), _v(r[(i + 1) % 4], y0), _v(r[(i + 1) % 4], y1), _v(r[i], y1))
	_solid(_v(r[0], y1), _v(r[1], y1), _v(r[2], y1), _v(r[3], y1))


## Chữ đọc đúng chiều từ phía `out` (cùng quy tắc với XanhFeatures._label).
func _label(text: String, pos: Vector3, out: Vector3, height: float, max_width: float, col: Color, vis: float, bold := 0) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 96
	lb.outline_size = bold
	lb.outline_modulate = col
	lb.modulate = col
	lb.double_sided = false
	lb.shaded = false
	lb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var width := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	lb.pixel_size = minf(height / 70.0, max_width / maxf(width, 1.0))
	var z := out.normalized()
	var x := Vector3.UP.cross(z).normalized()
	lb.transform = Transform3D(Basis(x, z.cross(x), z), pos)
	lb.visibility_range_end = vis
	add_child(lb)


## Cờ vải lượn nhẹ trên cán; `star`: sao vàng năm cánh hai mặt.
func _flag(p: Vector2, y0: float, h: float, d: Vector2, w: float, col: Color, star := false) -> void:
	_post(p, y0, y0 + h, 0.06, Color("d9dad6"), "steel")
	var fh := w * 0.66
	var side := d.orthogonal()
	var at := func(k: float, v: float) -> Vector3:
		var q := p + d * (0.04 + w * k) + side * 0.09 * w * sin(k * 5.0)
		return Vector3(q.x, y0 + h - 0.08 - fh * v - 0.10 * w * k * k, q.y)
	for i in 6:
		var a: Vector3 = at.call(i / 6.0, 0.0)
		var b: Vector3 = at.call((i + 1) / 6.0, 0.0)
		var c: Vector3 = at.call((i + 1) / 6.0, 1.0)
		var e: Vector3 = at.call(i / 6.0, 1.0)
		_quad("plain", a, b, c, e, _d3(side), col.darkened(0.10 * (i % 2)))
	if star:
		var m: Vector3 = at.call(0.5, 0.5)
		for s: float in [-1.0, 1.0]:
			var off := _d3(side) * 0.05 * s
			for k in 5:
				var a0 := TAU * k / 5.0
				var tip := m + off + _d3(d) * sin(a0) * fh * 0.3 + Vector3.UP * cos(a0) * fh * 0.3
				var l := m + off + _d3(d) * sin(a0 - 0.628) * fh * 0.115 + Vector3.UP * cos(a0 - 0.628) * fh * 0.115
				var r := m + off + _d3(d) * sin(a0 + 0.628) * fh * 0.115 + Vector3.UP * cos(a0 + 0.628) * fh * 0.115
				_tri("plain", m + off, l, tip, _d3(side) * s, Color("ffd23c"))
				_tri("plain", m + off, tip, r, _d3(side) * s, Color("ffd23c"))


## Mái tôn hai dốc, sống mái dọc trục u. `hip0`, `hip1`: đầu hồi vát (mái bốn phía); không vát thì xây tường tam giác.
func _ridge_roof(mat: String, s0: float, s1: float, t0: float, t1: float, y: float, rise: float, col: Color, hip0 := false, hip1 := false, gable := Color("e8dcc0")) -> void:
	var tm := (t0 + t1) * 0.5
	var half := (t1 - t0) * 0.5
	var r0 := s0 + (half if hip0 else 0.0)
	var r1 := s1 - (half if hip1 else 0.0)
	var up := func(v: Vector2) -> Vector3: return (_d3(v) * rise + Vector3.UP * half).normalized()
	_quad(mat, _q(s0, t1, y), _q(s1, t1, y), _q(r1, tm, y + rise), _q(r0, tm, y + rise), up.call(_n), col)
	_quad(mat, _q(s0, t0, y), _q(s1, t0, y), _q(r1, tm, y + rise), _q(r0, tm, y + rise), up.call(-_n), col)
	for e: Array in [[s0, r0, hip0, -1.0], [s1, r1, hip1, 1.0]]:
		if e[2]:
			_tri(mat, _q(e[0], t0, y), _q(e[0], t1, y), _q(e[1], tm, y + rise), up.call(_u * float(e[3])), col)
		else:
			var inset: float = float(e[0]) - 0.3 * float(e[3])
			_tri("plain", _q(inset, t0, y), _q(inset, t1, y), _q(inset, tm, y + rise), _d3(_u * float(e[3])), gable)
	for t: float in [t0, t1]: # diềm mái
		_box("trim", s0, s1, t - 0.06, t + 0.06, y - 0.16, y + 0.03, col.darkened(0.2))
	_box("plain", r0, r1, tm - 0.14, tm + 0.14, y + rise - 0.02, y + rise + 0.07, col.darkened(0.12)) # úp nóc


## Cửa sổ: khung tối và các ô kính. c = tâm trên tường, d = hướng ngang, n = pháp tuyến ra ngoài.
func _window(c: Vector2, d: Vector2, n: Vector2, y0: float, w: float, h: float, cols: int, frame := DARK) -> void:
	_panel("trim", c + n * 0.03 - d * w * 0.5, c + n * 0.03 + d * w * 0.5, y0, y0 + h, n, frame)
	var pw := (w - 0.1) / cols
	for k in cols:
		var a := c + n * 0.045 + d * (-w * 0.5 + 0.05 + pw * k + 0.05)
		for row in 2:
			var ya := y0 + 0.09 + (h * 0.64) * row
			_panel("glass", a, a + d * (pw - 0.1), ya, ya + (h * 0.62 - 0.14 if row == 0 else h * 0.36 - 0.16), n, Color("33434a"))


func _door(c: Vector2, d: Vector2, n: Vector2, y0: float, w: float, h: float, frame := DARK) -> void:
	_panel("trim", c + n * 0.03 - d * w * 0.5, c + n * 0.03 + d * w * 0.5, y0, y0 + h, n, frame)
	for s: float in [-1.0, 1.0]:
		var a := c + n * 0.045 + d * (s * w * 0.25 - w * 0.17)
		_panel("glass", a, a + d * w * 0.34, y0 + h * 0.45, y0 + h * 0.93, n, Color("33434a"))
		_panel("trim", a, a + d * w * 0.34, y0 + h * 0.08, y0 + h * 0.38, n, frame.lightened(0.09))


func _planter(p: Vector2, r: float, y: float, col: Color, soil := true) -> void:
	const K := 14
	for k in K:
		var u := Vector2.from_angle(TAU * k / K)
		var v := Vector2.from_angle(TAU * (k + 1) / K)
		_panel("brick", p + u * r, p + v * r, y - 0.2, y + 0.42, (u + v).normalized(), col)
		_quad("wall", _v(p + u * r, y + 0.42), _v(p + v * r, y + 0.42), _v(p + v * (r - 0.18), y + 0.42), _v(p + u * (r - 0.18), y + 0.42), Vector3.UP, Color("d8cdb6"))
		_wall_hit(_v(p + u * r, y - 0.2), _v(p + v * r, y - 0.2), 0.62)
		if soil:
			_tri("soil", _v(p, y + 0.36), _v(p + u * (r - 0.16), y + 0.36), _v(p + v * (r - 0.16), y + 0.36), Vector3.UP, Color("5d7a35"))


## Tường rào: chân xây, song sắt sơn, trụ mỗi 3 m. `gaps`: các khoảng [m đầu, m cuối] để trống cho cổng.
func _fence(line: PackedVector2Array, y: float, wall: Color, rail: Color, high := 1.9, closed := false, gaps: Array = [], cap := Color.TRANSPARENT) -> void:
	var pts := line.duplicate()
	if closed:
		pts.append(line[0])
	var run := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var len := a.distance_to(b)
		var d := (b - a) / maxf(len, 0.01)
		var parts: Array = [[0.0, len]]
		for g: Array in gaps:
			var next: Array = []
			for q: Array in parts:
				var g0: float = float(g[0]) - run
				var g1: float = float(g[1]) - run
				if g1 <= q[0] or g0 >= q[1]:
					next.append(q)
					continue
				if g0 > q[0]:
					next.append([q[0], g0])
				if g1 < q[1]:
					next.append([g1, q[1]])
			parts = next
		for q: Array in parts:
			_fence_run(a + d * float(q[0]), a + d * float(q[1]), y, wall, rail, high, cap)
		run += len


func _fence_run(a: Vector2, b: Vector2, y: float, wall: Color, rail: Color, high: float, cap := Color.TRANSPARENT) -> void:
	var len := a.distance_to(b)
	if len < 0.2:
		return
	var d := (b - a) / len
	var o := d.orthogonal()
	_block("wall", (a + b) * 0.5, d, len, 0.22, y - 1.6, y + 0.55, wall)
	var n := maxi(1, roundi(len / 3.0))
	for k in n + 1:
		var c := a.lerp(b, float(k) / n)
		_block("wall", c, d, 0.36, 0.36, y - 1.0, y + high, wall)
		_block("wall", c, d, 0.46, 0.46, y + high, y + high + 0.1, cap if cap.a > 0.0 else wall.darkened(0.12))
	for h: float in [0.75, high - 0.15]:
		_block("trim", (a + b) * 0.5, d, len, 0.05, y + h, y + h + 0.05, rail)
	var bars := floori(len / 0.2)
	for k in range(1, bars):
		var c := a + d * 0.2 * k
		_panel("steel", c - d * 0.016, c + d * 0.016, y + 0.55, y + high, o, rail)
	_wall_hit(_v(a, y - 0.5), _v(b, y - 0.5), high + 0.5)


## Cổng trường: hai trụ, dầm mang bảng tên, cánh cổng sắt mở. c = tâm, d = dọc hàng rào, out = phía ngoài đường.
func _gate(c: Vector2, d: Vector2, out: Vector2, y: float, w: float, title: String, sub: String, pillar: Color, board: Color, ink: Color, roof: Color, mat := "granite", over := 3.2, eave := 3.0, drop := 0.0) -> void:
	for s: float in [-1.0, 1.0]:
		var p := c + d * s * (w * 0.5 + 0.4)
		_block(mat, p, d, 0.8, 0.8, y - 0.6, y + 4.4, pillar, true)
		_block("wall", p, d, 0.96, 0.96, y + 3.2, y + 3.32, pillar.lightened(0.25))
		# cánh cổng mở vào trong
		var h := c + d * s * w * 0.5
		var inn := (-out + d * s * 0.25).normalized()
		for k in 9:
			_block("steel", h + inn * (0.12 + 0.3 * k), inn, 0.04, 0.04, y + 0.12, y + 2.2, Color("3f6f9c"))
		for yy: float in [0.12, 1.1, 2.16]:
			_block("steel", h + inn * 1.3, inn, 2.5, 0.05, y + yy, y + yy + 0.06, Color("3f6f9c"))
	_block("wall", c, d, w + 1.8, 0.5, y + 4.4, y + 4.62, pillar)
	_block("wall", c, d, w, 0.24, y + 3.35 - drop, y + 4.4 - drop, board, false)
	for s: float in [-1.0, 1.0]:
		var o3 := _d3(out) * s
		var at := _v(c, (y + 3.98 if sub != "" else y + 3.88) - drop) + o3 * 0.14
		_label(title, at, o3, 0.36, w * 0.93, ink, 260.0, 6)
		if sub != "":
			_label(sub, at - Vector3.UP * 0.4, o3, 0.15, w * 0.9, ink.lightened(0.3), 90.0)
	_hip("tile", c, d, w + over, eave, y + 4.62, 0.38 * eave, roof)


# ---------- dãy lớp học ----------

func _school_block(b: Dictionary, level: float) -> void:
	var st: Dictionary = SCHOOL[b.style]
	var length := _frame_line(b.a, b.b, b.n)
	var dep := float(b.depth)
	var floors := int(b.floors)
	var g := float(st.g)
	var wall := Color(str(st.wall))
	var inner := Color(str(st.inner))
	var col := Color(str(st.col))
	var cap := Color(str(st.cap))
	var roof := Color(str(b.get("roof", st.roof)).trim_prefix("#"))
	var y0 := level + PLINTH
	var top := y0 + floors * FH
	var open: Array = b.get("open", [0.0, length]) # dãy sau: hai đầu bị hai cánh che, xây kín
	var s0 := float(open[0])
	var s1 := float(open[1])
	var cuts: Array = b.get("cols", []) # vị trí cột hành lang; không cho sẵn thì chia đều
	if cuts.is_empty():
		var n := maxi(2, roundi((s1 - s0) / float(st.bay)))
		for k in n + 1:
			cuts.append(lerpf(s0, s1, float(k) / n))
	var bays := cuts.size() - 1
	var N3 := _d3(_n)
	# Nền, thân nhà (lớp học, không vào trong được) và sàn từng tầng.
	_box("concrete", 0, length, -dep, 0.12, level - 3.0, y0, Color("b7ab98"), true)
	_panel("wall", _p(0, -dep), _p(length, -dep), y0, top, -_n, wall)
	_panel("wall", _p(0, -dep), _p(0, -g), y0, top, -_u, wall)
	_panel("wall", _p(length, -dep), _p(length, -g), y0, top, _u, wall)
	_panel("wall", _p(s0, -g), _p(s1, -g), y0, top, _n, inner)
	_hit_box(0, length, -dep, -g, y0, y0 + 3.2)
	for e: Array in [[0.0, s0], [s1, length]]:
		if float(e[1]) - float(e[0]) > 0.5:
			_box("wall", e[0], e[1], -g - 0.1, 0.0, y0, top, wall, true)
	_quad("granite", _q(s0, -g, y0 + 0.012), _q(s1, -g, y0 + 0.012), _q(s1, 0.1, y0 + 0.012), _q(s0, 0.1, y0 + 0.012), Vector3.UP, Color("a99a88"))
	for f in range(1, floors + 1):
		var y := y0 + f * FH
		_box("wall", s0, s1, -g, 0.0, y - 0.32, y, col, false, true)
		if f < floors:
			if b.has("link"):
				pass
			elif b.style == "pt": # diềm mái ngói đỏ chạy dọc giữa hai tầng (ảnh)
				var out := (N3 * 0.45 + Vector3.UP).normalized()
				_quad("tile", _q(s0, 0.0, y + 0.10), _q(s1, 0.0, y + 0.10), _q(s1, 0.85, y - 0.30), _q(s0, 0.85, y - 0.30), out, Color(str(st.band)))
				_box("trim", s0, s1, 0.80, 0.86, y - 0.38, y - 0.28, Color(str(st.band)).darkened(0.25))
			else:
				_box("wall", s0, s1, -0.05, 0.16, y - 0.36, y + 0.04, Color(str(st.band)))
	# Cột hành lang.
	for k in bays + 1:
		var s := clampf(float(cuts[k]), s0 + 0.22, s1 - 0.22)
		_box("wall", s - 0.21, s + 0.21, -0.46, -0.04, y0, top, col)
		_hit_box(s - 0.21, s + 0.21, -0.46, -0.04, y0, y0 + 3.0)
		for f in floors:
			_box("trim", s - 0.27, s + 0.27, -0.52, 0.02, y0 + (f + 1) * FH - 0.62, y0 + (f + 1) * FH - 0.40, cap)
	# Từng gian: cửa đi, cửa sổ phía hành lang; cửa sổ có ô văng ở mặt sau; lan can.
	var arch := int(b.get("arch", -1))
	if not b.has("open") and not b.has("link") and b.style != "cs": # lan can đầu hồi hành lang
		_parapet_end(b, length, g, y0, floors, st)
	for f in floors:
		var y := y0 + f * FH
		for k in bays:
			var a := float(cuts[k])
			var bw := float(cuts[k + 1]) - a
			var flip := k % 2 == 1
			var ds := a + bw * (0.76 if flip else 0.24)
			var ws := a + bw * (0.33 if flip else 0.67)
			_door(_p(ds, -g), _u, _n, y + 0.02, 1.25, 2.55)
			_window(_p(ws, -g), _u, _n, y + 0.95, 1.65, 1.6, 3)
			if f > 0 or (b.style == "nv" and k % 3 != 1): # trường tiểu học: tầng trệt cũng có con tiện, chừa lối ra sân
				_parapet(b, a + 0.21, a + bw - 0.21, y, st)
				if f == 0:
					_hit_box(a + 0.21, a + bw - 0.21, -0.36, -0.14, y, y + 1.0)
			if f == arch:
				_arches(a + 0.18, a + bw - 0.18, -0.25, y + 2.0, y + FH - 0.32, col)
		var back := maxi(2, roundi(length / 4.4))
		for k in back:
			var c := _p(length * (k + 0.5) / back, -dep)
			_window(c, _u, -_n, y + 0.95, 2.3, 1.6, 4)
			_block("trim", c - _n * 0.25, _u, 2.7, 0.5, y + 2.72, y + 2.80, wall.lightened(0.15))
	# Mái.
	if b.has("flat"):
		_flat("concrete", _rect(0, length, -dep, 0), top + 0.02, Color(str(b.flat).trim_prefix("#")), false)
		for e: Array in [[0.0, length, -0.24, 0.0], [0.0, length, -dep, -dep + 0.24], [0.0, 0.24, -dep, 0.0], [length - 0.24, length, -dep, 0.0]]:
			_box("wall", e[0], e[1], e[2], e[3], top - 0.35, top + 0.85, col)
	elif b.style == "pt":
		# Ảnh từ trên cao: sàn mái bằng chìa ra quanh nhà, gờ kem; mái tôn bốn phía lùi về sau, chừa dải bê tông phía sân.
		var main: bool = b.has("mid")
		var e0 := -0.6 if main else -0.05
		var tf := (0.55 if not main else 0.45)
		var slab := Color("f1e8d2")
		_box("wall", e0, length + 0.6, -dep - 0.6, tf, top, top + 0.34, slab, false, true)
		_flat("concrete", _rect(e0 + 0.1, length + 0.5, -dep - 0.5, tf - 0.1), top + 0.38, Color("857f73") if b.mark == "C" else Color("c4beb2"), false)
		for e: Array in [[e0, length + 0.6, tf - 0.14, tf], [e0, length + 0.6, -dep - 0.6, -dep - 0.46], [length + 0.46, length + 0.6, -dep - 0.6, tf]]:
			_box("wall", e[0], e[1], e[2], e[3], top + 0.3, top + 0.5, slab.darkened(0.04))
		if main:
			_ridge_roof("sheet", -0.15, length + 0.15, -dep - 0.3, -1.25, top + 0.38, 2.35, roof, true, true, wall)
		else:
			_ridge_roof("sheet", 0.0, length + 0.3, -dep - 0.25, -dep + dep * 0.68, top + 0.38, 1.75, roof, false, true, wall)
	elif b.style == "nv":
		# Diềm mái kem cao, mép trên sẫm; mái tôn thấp bốn phía (ảnh 2022).
		_box("wall", -0.4, length + 0.6, -dep - 0.6, 0.6, top - 0.1, top + 0.38, col, false, true)
		_box("trim", -0.45, length + 0.65, -dep - 0.65, 0.65, top + 0.38, top + 0.44, Color("8a7a62"))
		var wing: bool = not b.has("open") and not b.has("low")
		_ridge_roof("sheet", -5.4 if wing else -0.35, length + 0.4, -dep - 0.4, 0.4, top + 0.42, 1.75, roof, not wing, true, wall)
	else:
		_box("wall", 0.0, length, -dep, 0.3, top, top + 0.3, col, false, true)
		_ridge_roof("sheet", -0.4, length + 0.4, -dep - 0.5, 0.6, top + 0.3, 1.7, roof, false, false, wall)
	if b.has("mark"):
		var ms := float(cuts[bays - 1 if b.mark != "C" else 1])
		_label(str(b.mark), _q(ms, 0.0, y0 + FH * 1.62), N3, 0.42, 0.4, Color("b8322a"), 160.0, 10)


## Lan can bịt đầu hành lang ở đầu hồi (ảnh cả hai trường).
func _parapet_end(b: Dictionary, length: float, g: float, y0: float, floors: int, st: Dictionary) -> void:
	var o := _o
	var u := _u
	var n := _n
	var c := _p(length, -g)
	_o = c # trục mới: s chạy từ tường lớp ra mép hành lang, mặt ngoài là đầu hồi
	_u = n
	_n = u
	for f in floors:
		if f > 0 or b.style == "nv":
			_parapet(b, 0.05, g - 0.46, y0 + f * FH, st)
			if f == 0:
				_hit_box(0.05, g - 0.4, -0.36, -0.14, y0, y0 + 1.0)
	_o = o
	_u = u
	_n = n


func _parapet(b: Dictionary, a: float, e: float, y: float, st: Dictionary) -> void:
	if b.style == "nv": # con tiện trắng
		var c := Color(str(st.col))
		_box("wall", a, e, -0.36, -0.14, y, y + 0.14, c)
		_box("wall", a, e, -0.38, -0.12, y + 0.84, y + 0.97, c)
		var n := maxi(3, roundi((e - a) / 0.3))
		for k in n:
			var s := a + (e - a) * (k + 0.5) / n
			for q: Array in [[0.14, 0.34, 0.11], [0.34, 0.6, 0.07], [0.6, 0.84, 0.1]]:
				_panel("thin", _p(s - float(q[2]), -0.25), _p(s + float(q[2]), -0.25), y + float(q[0]), y + float(q[1]), _n, c)
		return
	var h := 0.62
	_box("brick", a, e, -0.32, -0.16, y, y + h, Color(str(st.brick)))
	var cream := Color(str(st.col))
	if b.id == "pt/A" or b.id == "pt/C": # mép kem lượn võng giữa gian (ảnh dãy C)
		var prev := Vector2(a, 0.30)
		for k in range(1, 11):
			var t := k / 10.0
			var cur := Vector2(lerpf(a, e, t), 0.30 * (1.0 - smoothstep(0.12, 0.38, minf(t, 1.0 - t) * 1.0)))
			for face: float in [-0.13, -0.35]:
				_quad("thin", _q(prev.x, face, y + h - 0.12), _q(cur.x, face, y + h - 0.12), _q(cur.x, face, y + h + 0.06 + cur.y), _q(prev.x, face, y + h + 0.06 + prev.y), _d3(_n) * signf(face + 0.24), cream)
			_quad("wall", _q(prev.x, -0.13, y + h + 0.06 + prev.y), _q(cur.x, -0.13, y + h + 0.06 + cur.y), _q(cur.x, -0.35, y + h + 0.06 + cur.y), _q(prev.x, -0.35, y + h + 0.06 + prev.y), Vector3.UP, cream)
			prev = cur
	else:
		_box("wall", a, e, -0.36, -0.12, y + h, y + h + 0.12, cream)
	_box("trim", a, e, -0.27, -0.21, y + 1.0, y + 1.06, Color("d9d6cc"))


## Vòm cuốn giữa hai cột: từ chân vòm `lo` tới đáy dầm `hi`.
func _arches(a: float, e: float, t: float, lo: float, hi: float, col: Color) -> void:
	var r := (e - a) * 0.5
	var rise := minf(r, hi - lo - 0.12)
	const K := 10
	for k in K:
		var p := PI - PI * k / K
		var q := PI - PI * (k + 1) / K
		var x0 := a + r + cos(p) * r
		var x1 := a + r + cos(q) * r
		var y0 := lo + sin(p) * rise
		var y1 := lo + sin(q) * rise
		for f: float in [-0.14, 0.14]:
			_quad("plain", _q(x0, t + f, y0), _q(x1, t + f, y1), _q(x1, t + f, hi), _q(x0, t + f, hi), _d3(_n) * signf(f), col)
		_quad("plain", _q(x0, t - 0.14, y0), _q(x1, t - 0.14, y1), _q(x1, t + 0.14, y1), _q(x0, t + 0.14, y0), Vector3.DOWN, col.darkened(0.08))


func _bench(p: Vector2, d: Vector2, y: float) -> void:
	_block("granite", p, d, 1.5, 0.42, y + 0.38, y + 0.46, Color("c9c1b2"), true)
	for s: float in [-0.5, 0.5]:
		_block("wall", p + d * s, d, 0.16, 0.36, y, y + 0.38, Color("b9b0a0"))
	_block("granite", p + d.orthogonal() * 0.2, d, 1.5, 0.08, y + 0.46, y + 0.82, Color("c9c1b2"))


# ---------- Trường THPT Cát Bà ----------

func _school_pt() -> void:
	var d: Dictionary = data.pt
	var y := float(d.level)
	var ring := _line(d.yard)
	_flat("paver", ring, y + 0.05, Color(str(SCHOOL.pt.pave)))
	for b in d.blocks:
		_school_block(b, y)
	# Dãy B (ảnh từ trên cao): gian giữa nhô ba khoang, diềm mang tên trường, đầu hồi thấp có huy hiệu; hai băng chữ trên mái.
	var bb: Dictionary = d.blocks[0]
	_frame_line(bb.a, bb.b, bb.n)
	var m := float(bb.mid)
	var y0 := y + PLINTH
	var top := y0 + 3 * FH
	var N3 := _d3(_n)
	const W := 6.0
	var cream := Color(str(SCHOOL.pt.col))
	var brick := Color(str(SCHOOL.pt.brick))
	_box("concrete", m - W, m + W, 0.0, 1.5, y - 0.6, y0, Color("b7ab98"), true)
	var pil := [m - 5.6, m - 2.4, m + 2.4, m + 5.6]
	for s: float in pil:
		_box("wall", s - 0.28, s + 0.28, 0.85, 1.35, y0, top, cream, false)
		_hit_box(s - 0.28, s + 0.28, 0.85, 1.35, y0, y0 + 3.0)
	for f in range(1, 4):
		_box("wall", m - W - 0.3, m + W + 0.3, -0.05, 1.55, y0 + f * FH - 0.42, y0 + f * FH, cream if f != 2 else Color("e9b56a"), false, true)
		if f < 3:
			for k in 3:
				_box("brick", float(pil[k]) + 0.28, float(pil[k + 1]) - 0.28, 1.0, 1.16, y0 + f * FH, y0 + f * FH + 0.78, brick)
				_box("wall", float(pil[k]) + 0.28, float(pil[k + 1]) - 0.28, 0.94, 1.22, y0 + f * FH + 0.78, y0 + f * FH + 0.92, cream)
	_box("wall", m - W - 0.3, m + W + 0.3, 0.3, 1.6, top, top + 1.0, cream)
	var foot := top + 1.0
	const G := 4.3 # nửa bề ngang đầu hồi
	var ap := foot + 1.75
	_tri("wall", _q(m - G, 1.6, foot), _q(m + G, 1.6, foot), _q(m, 1.6, ap), N3, cream)
	for s: float in [-1.0, 1.0]: # gờ dốc đầu hồi và mái ngang nối vào mái chính
		var e := m + s * (G + 0.25)
		var nn := (_d3(_u * s) * (ap - foot) + Vector3.UP * G).normalized()
		_quad("wall", _q(e, 1.75, foot), _q(m, 1.75, ap + 0.14), _q(m, 1.45, ap + 0.14), _q(e, 1.45, foot), nn, Color("efe2c4"))
		_quad("wall", _q(e, 1.75, foot - 0.02), _q(m, 1.75, ap - 0.08), _q(m, 1.75, ap + 0.14), _q(e, 1.75, foot + 0.02), N3, Color("efe2c4"))
		_quad("sheet", _q(e, 1.45, foot), _q(m, 1.45, ap + 0.1), _q(m, -7.4, ap + 0.1), _q(e, -7.4, foot), nn, Color(str(bb.roof).trim_prefix("#")))
	_label("TRƯỜNG TRUNG HỌC PHỔ THÔNG CÁT BÀ", _q(m, 1.63, top + 0.5), N3, 0.6, W * 1.9, Color("b02a25"), 420.0, 8)
	_medal(_q(m, 1.63, foot + 0.66), 0.55, N3, Color("2f56a3"), Color("f6f5f0"), Color("c93b30"))
	_flag(_p(m, -2.0), ap - 0.3, 4.4, _u, 2.1, Color("d3221d"), true)
	var words := ["VÌ LỢI ÍCH MƯỜI NĂM THÌ PHẢI TRỒNG CÂY", "VÌ LỢI ÍCH TRĂM NĂM THÌ PHẢI TRỒNG NGƯỜI"]
	for k in 2:
		var c := m + (-1.0 if k == 0 else 1.0) * 13.4 * (1.0 if _reads_right(N3) else -1.0)
		_box("plain", c - 4.8, c + 4.8, -0.95, -0.8, top + 0.42, top + 1.45, Color("a3202c"))
		_label(words[k], _q(c, -0.77, top + 0.93), N3, 0.5, 9.2, Color("ffb52e"), 300.0, 4)
	# Bồn nước nhựa xanh trên mái (ảnh).
	_tank(_p(4.6, -0.45), top + 0.36, 0.55, 1.35)
	# Sân khấu trước dãy B: nền gạch đỏ, mái tôn kẻ trắng xanh, hai trụ và diềm đỏ (ảnh).
	const S0 := -6.5
	const S1 := 6.5
	_box("brick", m + S0, m + S1, 5.6, 12.6, y - 0.2, y + 0.72, Color("8f3d33"), true)
	_flat("granite", _rect(m + S0 - 0.05, m + S1 + 0.05, 5.5, 12.65), y + 0.735, Color("b86a62"), true)
	_box("granite", m + S0 - 0.1, m + S1 + 0.1, 12.45, 12.72, y + 0.62, y + 0.76, Color("e3d9c6"))
	for k in 2: # hai bậc suốt mặt trước
		_box("granite", m + S0, m + S1, 12.6, 12.6 + 0.36 * (2 - k), y - 0.1, y + 0.25 * (k + 1), Color("cfc2ae"), true)
	var hi := y + 5.3
	var low := y + 4.35
	var stripes := 26
	for k in stripes:
		var a := m + S0 - 0.5 + (S1 - S0 + 1.0) * k / stripes
		var b2 := m + S0 - 0.5 + (S1 - S0 + 1.0) * (k + 1) / stripes
		_quad("plain", _q(a, 6.6, hi), _q(b2, 6.6, hi), _q(b2, 12.3, low), _q(a, 12.3, low), (N3 * 0.17 + Vector3.UP).normalized(), Color("eef0ef") if k % 2 else Color("7f97b8"))
	for s: float in [m + S0 - 0.2, m + S1 + 0.2]:
		for t: float in [6.9, 12.0]:
			_box("steel", s - 0.06, s + 0.06, t - 0.06, t + 0.06, y, y + (5.2 if t < 8.0 else 4.36), Color("8d9296"))
			_hit_box(s - 0.1, s + 0.1, t - 0.1, t + 0.1, y, y + 2.4)
		_box("plain", s - 0.32, s + 0.32, 11.72, 11.9, y + 0.7, low - 0.05, Color("b3222c")) # băng đỏ hai trụ trước
	_box("plain", m + S0 - 0.4, m + S1 + 0.4, 12.12, 12.2, low - 0.78, low - 0.04, Color("b3222c"))
	for k in 16: # diềm vải uốn cong
		var a := m + S0 - 0.3 + 0.85 * k
		_tri("plain", _q(a, 12.17, low - 0.76), _q(a + 0.85, 12.17, low - 0.76), _q(a + 0.42, 12.17, low - 1.12), N3, Color("d9a52a") if k % 2 else Color("b3222c"))
	_label("DẠY TỐT - HỌC TỐT", _q(m, 12.22, low - 0.42), N3, 0.42, 9.0, Color("ffd34d"), 200.0, 5)
	# Bồn cỏ viền xanh có bảng trắng trước dãy B (ảnh).
	var gd: Array = d.garden
	var g0 := float(gd[2]) + 1.5
	var g1 := float(gd[3]) + 1.5
	_box("wall", gd[0], gd[1], g0, g1, y - 0.2, y + 0.3, Color("6f9a52"), true)
	_flat("soil", _rect(float(gd[0]) + 0.14, float(gd[1]) - 0.14, g0 + 0.14, g1 - 0.14), y + 0.31, Color("4f7a2f"), false)
	_box("plain", float(gd[0]) + 0.9, float(gd[1]) - 1.2, g0 + 1.2, g0 + 1.3, y + 0.75, y + 1.75, Color("f2f3ef"))
	for s: float in [float(gd[0]) + 1.2, float(gd[1]) - 1.5]:
		_box("steel", s - 0.04, s + 0.04, g0 + 1.21, g0 + 1.29, y + 0.3, y + 0.8, Color("9aa0a4"))
	for k in 2: # bồn nước cuối hai cánh
		var wing: Dictionary = d.blocks[k + 1]
		var len := _frame_line(wing.a, wing.b, wing.n)
		_tank(_p(len - 2.2, -1.6), top + 0.36, 0.62, 1.5)
	# Cổng và tường rào phía Hà Sen.
	var f: Dictionary = d.front
	_frame(f)
	var gate := float(f.gate)
	var a := _p(float(f.s[0]), 0)
	var e := _p(float(f.s[1]), 0)
	var street := float(f.low)
	_picket_wall(a, _p(gate - 4.35, 0.2), _n, street, y)
	_picket_wall(_p(gate + 4.35, 0.2), e, _n, street, y)
	var cb: Dictionary = d.blocks[2]
	var ab: Dictionary = d.blocks[1]
	_picket_wall(_line([cb.ring[1]])[0], a, -_u, street - 0.6, y)
	_picket_wall(e, _line([ab.ring[1]])[0], _u, street, y)
	_gate_pt(f, y)
	# Khoảng sân bê tông trước cổng (ảnh từ trên cao), phần còn lại lát gạch hồng.
	for q: Array in f.apron:
		_flat("concrete", _rect(q[0], q[1], q[2], q[3]), y + 0.062, Color("c4bbaa"))
	# Nhà xe mái tôn đỏ dưới tán cây (ảnh).
	_box("concrete", 22.8, 29.8, -9.4, -4.6, y - 0.3, y + 0.09, Color("b9ae9d"), true)
	_shed(22.8, 29.8, -9.4, -4.6, y, Color("a53a32"), 3)
	for p in d.planters:
		_planter(Vector2(p[0], -float(p[1])), p[2], y, Color("a86552"))
	_trunk_hits_near(Vector2(-325.0, -716.0), 34.0, y)
	var gp := _p(gate, 3.4)
	var up := _p(gate, -float(f.ramp[1]) - 0.8)
	var sill := _p(gate, 0.0)
	_frame_line(bb.a, bb.b, bb.n)
	walk_paths.append(["THPT Cát Bà: đường Hà Sen, cổng, sân, hành lang dãy B", PackedVector3Array([_v(gp, street + 0.05), _v(sill, street + 0.05), _v(up, y + 0.05), _v(Vector2(-343.0, -704.0), y + 0.05), _q(m + 12.4, 22.0, y + 0.05), _q(m + 9.2, 11.0, y + 0.05), _q(m + 7.4, 2.4, y + 0.05), _q(m + 7.4, -1.3, y0), _q(m - 10.4, -1.3, y0), _q(m - 10.4, 4.0, y + 0.05), _q(m - 7.6, 14.5, y + 0.05), _q(m - 2.0, 14.5, y + 0.05), _q(m - 2.0, 10.0, y + 0.74)])])


## Rào trường THPT (ảnh cổng): chân đá chắn đất từ vỉa hè lên mặt sân, tường kem kẻ ô, song gỗ kem đầu nhọn. `low`: mặt đường.
func _picket_wall(a: Vector2, b: Vector2, out: Vector2, low: float, y: float) -> void:
	var len := a.distance_to(b)
	if len < 0.4:
		return
	var d := (b - a) / len
	var mid := (a + b) * 0.5
	var cream := Color("ddd0a4")
	var n := maxi(1, roundi(len / 3.4))
	_block("concrete", mid, d, len, 0.34, low - 1.0, y + 0.06, Color("85827a"))
	for k in int(len / 0.9): # đá hộc xếp lớp, chỉ ở mặt ngoài
		for r in maxi(1, int((y - low) / 0.42)):
			var h := absf(sin(k * 12.9898 + r * 78.233) * 43758.5453)
			h -= floorf(h)
			var p := a + d * (0.45 + 0.9 * k + 0.22 * (r % 2)) + out * 0.17
			_block("concrete", p, d, 0.62 + 0.2 * h, 0.05 + 0.05 * h, low + 0.03 + 0.42 * r, low + 0.40 + 0.42 * r, Color("8f8b80").lerp(Color("6f6d66"), h))
	_block("wall", mid, d, len, 0.24, y + 0.06, y + 0.82, cream)
	_block("wall", mid, d, len, 0.34, y + 0.82, y + 0.9, Color("eee8d6"))
	for k in n:
		var c := a.lerp(b, (k + 0.5) / n) + out * 0.125
		var w := len / n - 0.9
		for e: Array in [[0.24, 0.28], [0.62, 0.66]]:
			_block("trim", c, d, w, 0.02, y + float(e[0]), y + float(e[1]), cream.darkened(0.18))
		for q: float in [-1.0, 1.0]:
			_block("trim", c + d * q * w * 0.5, d, 0.04, 0.02, y + 0.24, y + 0.66, cream.darkened(0.18))
	for k in range(1, n):
		_block("wall", a.lerp(b, float(k) / n), d, 0.34, 0.34, y + 0.06, y + 1.66, cream)
		_block("wall", a.lerp(b, float(k) / n), d, 0.42, 0.42, y + 1.66, y + 1.74, Color("eee8d6"))
	for h: float in [1.04, 1.44]:
		_block("trim", mid, d, len, 0.05, y + h, y + h + 0.07, cream)
	for k in range(1, int(len / 0.17)):
		var p := a + d * 0.17 * k
		_block("steel", p, d, 0.075, 0.03, y + 0.92, y + 1.6, cream)
		_tri("steel", _v(p - d * 0.037, y + 1.6), _v(p + d * 0.037, y + 1.6), _v(p, y + 1.66), _d3(out), cream)
	_wall_hit(_v(a, low - 0.5), _v(b, low - 0.5), y + 1.7 - low)


## Mái bê tông phẳng viền loe ra (cổng THPT): đáy ở `y0`, mép trên rộng hơn `f`.
func _flared(s0: float, s1: float, t0: float, t1: float, y0: float, y1: float, f: float, col: Color, under: Color) -> void:
	var lo := [_q(s0, t0, y0), _q(s1, t0, y0), _q(s1, t1, y0), _q(s0, t1, y0)]
	var hi := [_q(s0 - f, t0 - f, y1), _q(s1 + f, t0 - f, y1), _q(s1 + f, t1 + f, y1), _q(s0 - f, t1 + f, y1)]
	var nn := [-_n, _u, _n, -_u]
	for k in 4:
		_quad("plain", lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k], (_d3(nn[k]) - Vector3.UP * f / (y1 - y0)).normalized(), col)
	_quad("plain", lo[0], lo[1], lo[2], lo[3], Vector3.DOWN, under)
	_quad("concrete", hi[0], hi[1], hi[2], hi[3], Vector3.UP, Color("a9a496"))


## Cánh cổng song kem: từ bản lề `h` theo hướng `d`, rộng `w`, cao `t`.
func _slat_leaf(h: Vector2, d: Vector2, w: float, y: float, t: float, col: Color, pitch := 0.15, solid := true) -> void:
	for k: float in [0.04, w - 0.04]:
		_block("steel", h + d * k, d, 0.08, 0.06, y + 0.06, y + t, col)
	for f: float in [0.06, 0.30, 0.76, 1.0]:
		_block("steel", h + d * w * 0.5, d, w, 0.05, y + (t - 0.08) * f, y + (t - 0.08) * f + 0.08, col)
	for k in range(1, int(w / pitch)):
		_block("steel", h + d * pitch * k, d, 0.065, 0.025, y + 0.14, y + t - 0.12 - 0.06 * (k % 2), col)
	if solid:
		_wall_hit(_v(h, y), _v(h + d * w, y), t)


## Cổng THPT theo ảnh người dùng gửi: trụ ốp đá nâu đỏ, cổ trụ vàng, mái bê tông phẳng viền vàng loe, bảng tên đỏ, bảng chữ
## điện tử, băng dọc hai trụ, hai lối phụ có mái thấp; đường bê tông dốc lên sân. Trục `front`: s dọc phố, t ra đường.
func _gate_pt(f: Dictionary, y: float) -> void:
	_frame(f)
	var m := float(f.gate)
	var g := float(f.low) + 0.05
	var N3 := _face()
	var right := 1.0 if _reads_right(N3) else -1.0
	var stone := Color("562a26")
	var yellow := Color("d8b566")
	var white := Color("d9d8d2")
	var cream := Color("dccb8e")
	var red := Color("b3262c")
	var gold := Color("f3c64a")
	# Dốc bê tông từ cổng lên sân, tường thấp vàng hai bên.
	var w := float(f.ramp[0])
	var deep := float(f.ramp[1])
	var grey := Color("b4ada0")
	_box("concrete", m - 4.7, m + 4.7, -0.5, 3.0, g - 1.2, g, grey, true)
	_quad("concrete", _q(m - w, -0.5, g), _q(m + w, -0.5, g), _q(m + w, -deep, y + 0.055), _q(m - w, -deep, y + 0.055), Vector3.UP, grey)
	_solid(_q(m - w, -0.5, g), _q(m + w, -0.5, g), _q(m + w, -deep, y + 0.055), _q(m - w, -deep, y + 0.055))
	for k in range(1, 9): # khe co giãn
		var t := -0.5 - (deep - 0.5) * k / 9.0
		var yy := lerpf(g, y + 0.055, k / 9.0) + 0.004
		_quad("trim", _q(m - w, t, yy), _q(m + w, t, yy), _q(m + w, t - 0.025, yy + 0.003), _q(m - w, t - 0.025, yy + 0.003), Vector3.UP, Color("7f7a70"))
	for q: float in [-1.0, 1.0]:
		var a := minf(m + q * w, m + q * (w + 0.22))
		_box("wall", a, a + 0.22, -deep, -0.4, g - 0.4, y + 0.42, yellow, true)
		_box("wall", a - 0.03, a + 0.25, -deep, -0.4, y + 0.42, y + 0.49, Color("e9e2cc"))
	var words := [["TẬN", "TÂM", "VÌ", "CHẤT", "LƯỢNG", "-", "SÁNG", "TẠO", "VÌ", "PHÁT", "TRIỂN", "-", "HỢP", "TÁC", "VÌ", "HIỆU", "QUẢ"],
			["DÙ", "KHÓ", "KHĂN", "ĐẾN", "ĐÂU", "CŨNG", "PHẢI", "THI", "ĐUA", "DẠY", "TỐT", "-", "HỌC", "TỐT"]]
	for q: float in [-1.0, 1.0]:
		var c := m + q * 2.3
		_box("granite", c - 0.33, c + 0.33, -0.33, 0.33, g - 0.4, g + 4.3, stone, false)
		_hit_box(c - 0.33, c + 0.33, -0.33, 0.33, g - 0.4, g + 4.3)
		_box("granite", c - 0.38, c + 0.38, -0.38, 0.38, g + 4.22, g + 4.32, stone.lightened(0.06))
		_box("wall", c - 0.31, c + 0.31, -0.31, 0.31, g + 4.32, g + 5.0, yellow)
		_box("granite", c - 0.08, c + 0.08, 0.31, 0.6, g + 4.78, g + 5.0, stone)
		_box("granite", c - 0.08, c + 0.08, 0.31, 0.46, g + 4.62, g + 4.78, stone)
		_box("plain", c - 0.28, c + 0.28, 0.33, 0.37, g + 1.12, g + 3.72, Color("c02b2c"))
		_box("trim", c - 0.285, c + 0.285, 0.33, 0.374, g + 3.6, g + 3.74, Color("23306b"))
		_box("trim", c - 0.285, c + 0.285, 0.33, 0.376, g + 3.575, g + 3.605, gold)
		_box("trim", c - 0.285, c + 0.285, 0.33, 0.376, g + 1.12, g + 1.16, gold)
		var side := 1 if q * right > 0.0 else 0
		_stack(words[side], _q(c, 0.385, g + 3.45), N3, 0.088 if side == 0 else 0.107, 0.42, gold, 90.0)
		# Trụ phụ, mái thấp, cánh cửa phụ khép.
		var p := m + q * 4.0
		_box("granite", p - 0.36, p + 0.36, -0.1, 0.62, g - 0.4, g + 3.0, stone, false)
		_hit_box(p - 0.36, p + 0.36, -0.1, 0.62, g - 0.4, g + 3.0)
		_box("granite", p - 0.41, p + 0.41, -0.15, 0.67, g + 2.92, g + 3.02, stone.lightened(0.06))
		_box("wall", p - 0.33, p + 0.33, -0.07, 0.59, g + 3.02, g + 3.38, yellow)
		_flared(minf(m + q * 2.68, m + q * 4.95), maxf(m + q * 2.68, m + q * 4.95), -0.75, 1.05, g + 3.38, g + 4.0, 0.0 if q == 0.0 else 0.16, yellow, white)
		_slat_leaf(_p(m + q * 2.63, 0.12), _u * q, 1.02, g, 2.3, cream)
		# Cánh chính mở vào trong.
		_slat_leaf(_p(m + q * 1.96, -0.2), (-_n + _u * -q * 0.22).normalized(), 1.88, g, 2.55, cream)
	_flared(m - 3.05, m + 3.05, -1.1, 1.35, g + 5.0, g + 5.72, 0.3, yellow, white)
	# Bảng tên, bảng chữ điện tử.
	_box("plain", m - 1.95, m + 1.95, 0.14, 0.24, g + 3.98, g + 4.74, red, false, true)
	_label("SỞ GIÁO DỤC VÀ ĐÀO TẠO HẢI PHÒNG", _q(m + right * 0.3, 0.255, g + 4.64), N3, 0.1, 2.5, Color("d9b45a"), 90.0, 1)
	_label("TRƯỜNG TRUNG HỌC PHỔ THÔNG CÁT BÀ", _q(m + right * 0.32, 0.258, g + 4.37), N3, 0.29, 3.05, gold, 320.0, 7)
	_label("ĐỊA CHỈ: SỐ 79 ĐƯỜNG HÀ SEN - THỊ TRẤN CÁT BÀ - H. CÁT HẢI - TP. HẢI PHÒNG", _q(m + right * 0.3, 0.255, g + 4.08), N3, 0.055, 2.9, Color("d9b45a"), 60.0)
	_medal(_q(m - right * 1.6, 0.245, g + 4.37), 0.27, N3, Color("a8323a"), Color("f4f4f0"), Color("d0402f"))
	_box("trim", m - 1.97, m + 1.97, 0.0, 0.3, g + 3.2, g + 3.92, Color("15161a"), false, true)
	_label("NHIỆT LIỆT", _q(m + right * 0.86, 0.315, g + 3.56), N3, 0.42, 1.95, Color("ff4a2a"), 220.0, 3)
	# Hai cụm đèn, biển thông tin trắng cạnh dốc (ảnh, chữ không đọc được nên để trống).
	_box("steel", m + right * (w + 0.5) - 0.03, m + right * (w + 0.5) + 0.03, -6.03, -5.97, y, y + 2.6, Color("9aa0a4"))
	_box("steel", m + right * (w + 0.5) - 0.03, m + right * (w + 0.5) + 0.03, -7.33, -7.27, y, y + 2.6, Color("9aa0a4"))
	_box("trim", m + right * (w + 0.5) - 0.04, m + right * (w + 0.5) + 0.04, -7.4, -5.9, y + 1.3, y + 2.6, Color("b9c4c4"))


## Bồn nước nhựa: thân trụ tám cạnh, vai thu nhỏ, nắp.
func _tank(p: Vector2, y: float, r: float, h: float, col := Color("2f55b5")) -> void:
	const K := 10
	for k in K:
		var a := Vector2.from_angle(TAU * k / K)
		var b := Vector2.from_angle(TAU * (k + 1) / K)
		var n := (a + b).normalized()
		_panel("plain", p + a * r, p + b * r, y, y + h * 0.78, n, col.darkened(0.06 * (k % 2)))
		_quad("plain", _v(p + a * r, y + h * 0.78), _v(p + b * r, y + h * 0.78), _v(p + b * r * 0.42, y + h * 0.94), _v(p + a * r * 0.42, y + h * 0.94), (_d3(n) * 0.5 + Vector3.UP).normalized(), col.lightened(0.08))
		_panel("plain", p + a * r * 0.42, p + b * r * 0.42, y + h * 0.94, y + h, n, col.darkened(0.15))
		_tri("plain", _v(p, y + h), _v(p + a * r * 0.42, y + h), _v(p + b * r * 0.42, y + h), Vector3.UP, col.darkened(0.1))


## +1 khi trục u chạy từ trái sang phải đối với người đứng nhìn mặt có pháp tuyến n.
func _reads_right(n3: Vector3) -> bool:
	return Vector3.UP.cross(n3).dot(_d3(_u)) > 0.0


## Huy hiệu tròn: vành, nền, ngọn đuốc cách điệu (không chép nguyên huy hiệu thật).
func _medal(c: Vector3, r: float, n: Vector3, rim: Color, face: Color, fire: Color) -> void:
	var x := Vector3.UP.cross(n).normalized()
	var disc := func(rad: float, off: float, col: Color) -> void:
		for k in 24:
			var a := TAU * k / 24.0
			var b := TAU * (k + 1) / 24.0
			_tri("wall", c + n * off, c + n * off + (x * cos(a) + Vector3.UP * sin(a)) * rad, c + n * off + (x * cos(b) + Vector3.UP * sin(b)) * rad, n, col)
	disc.call(r, 0.02, rim)
	disc.call(r * 0.82, 0.035, face)
	var o := c + n * 0.05
	_tri("wall", o + x * -0.16 * r + Vector3.UP * 0.05 * r, o + x * 0.16 * r + Vector3.UP * 0.05 * r, o + Vector3.UP * 0.62 * r, n, fire)
	_quad("wall", o + x * -0.06 * r - Vector3.UP * 0.5 * r, o + x * 0.06 * r - Vector3.UP * 0.5 * r, o + x * 0.12 * r + Vector3.UP * 0.02 * r, o + x * -0.12 * r + Vector3.UP * 0.02 * r, n, rim)
	for s: float in [-1.0, 1.0]:
		_quad("wall", o + x * 0.08 * r * s - Vector3.UP * 0.42 * r, o + x * 0.62 * r * s - Vector3.UP * 0.2 * r, o + x * 0.62 * r * s + Vector3.UP * 0.02 * r, o + x * 0.08 * r * s - Vector3.UP * 0.16 * r, n, rim.lightened(0.1))


## Nhà xe: mái tôn một dốc trên hàng cột thép, xe đạp do _copies đặt.
func _shed(s0: float, s1: float, t0: float, t1: float, y: float, col: Color, posts: int, two := false) -> void:
	var tm := (t0 + t1) * 0.5
	if two:
		_ridge_roof("sheet", s0 - 0.3, s1 + 0.3, t0 - 0.3, t1 + 0.3, y + 2.6, 0.75, col, false, false, col)
	else:
		var nn := (_d3(_n) * -0.12 + Vector3.UP).normalized()
		_quad("sheet", _q(s0 - 0.3, t0 - 0.3, y + 2.6), _q(s1 + 0.3, t0 - 0.3, y + 2.6), _q(s1 + 0.3, t1 + 0.3, y + 3.2), _q(s0 - 0.3, t1 + 0.3, y + 3.2), nn, col)
	for k in posts + 1:
		var s := lerpf(s0 + 0.2, s1 - 0.2, float(k) / posts)
		for t: float in [t0 + 0.15, t1 - 0.15]:
			_box("steel", s - 0.05, s + 0.05, t - 0.05, t + 0.05, y, y + (2.65 if two or t < tm else 3.18), Color("8d9296"))
			_hit_box(s - 0.08, s + 0.08, t - 0.08, t + 0.08, y, y + 2.4)
		_box("steel", s - 0.04, s + 0.04, t0, t1, y + 2.52, y + 2.6, Color("8d9296"))


# ---------- Trường THCS thị trấn Cát Bà ----------

func _school_cs() -> void:
	var d: Dictionary = data.cs
	var y := float(d.level)
	_flat("concrete", _line(d.yard), y + 0.05, Color(str(SCHOOL.cs.pave)))
	for b in d.blocks:
		if b.get("gym", false):
			_cs_gym(b, y)
			_cs_back(b, y)
		else:
			_cs_block(b, y)
	_cs_link(d.blocks[2], d.link, y)
	_cs_yard(d, y)
	# Mái che tôn xanh nhạt sau dãy B (Esri).
	var bb: Dictionary = d.blocks[1]
	_frame_line(bb.a, bb.b, bb.n)
	var back := -float(bb.depth)
	_quad("sheet", _q(13.6, back + 0.05, y + 3.3), _q(26.8, back + 0.05, y + 3.3), _q(26.8, back - 4.0, y + 2.75), _q(13.6, back - 4.0, y + 2.75), Vector3.UP, Color("9ecbb0"))
	for k in 5:
		_box("steel", 13.8 + 3.2 * k, 13.88 + 3.2 * k, back - 3.95, back - 3.87, y, y + 2.76, Color("8d9296"))
		_hit_box(13.76 + 3.2 * k, 13.92 + 3.2 * k, back - 4.0, back - 3.84, y, y + 2.3)
	# Nhà xe mái xanh dọc rào phía đông.
	_frame(d.shed)
	_box("concrete", 0, float(d.shed.size[0]), 0, float(d.shed.size[1]), y - 0.3, y + 0.10, Color("b0a793"), true)
	_shed(0.0, d.shed.size[0], 0.0, d.shed.size[1], y, Color("86b79a"), 7, true)
	# Bồn hoa, bồn cỏ.
	for q in d.beds:
		var p0 := Vector2(q[0][0], -float(q[0][1]))
		var p1 := Vector2(q[1][0], -float(q[1][1]))
		var u := (p1 - p0).normalized()
		_block("brick", (p0 + p1) * 0.5, u, p0.distance_to(p1), float(q[2]), y - 0.2, y + 0.32, Color("a4705c"), true)
		_block("soil", (p0 + p1) * 0.5, u, p0.distance_to(p1) - 0.3, float(q[2]) - 0.3, y + 0.2, y + 0.38, Color("55742f"))
	for t in data.trees:
		var p := Vector2(t[0], -float(t[1]))
		if Geometry2D.is_point_in_polygon(p, _line(d.yard)) and float(t[2]) > 0.55:
			_planter(p, 0.9 + float(t[2]) * 0.8, y, Color("b08a72"))
	# Tường rào quanh trường, chừa cổng chính ra Phố Hà Sen và cổng phụ góc đông nam (cổng phụ ESTIMATED).
	_frame(d)
	var ring := _line(d.yard)
	var g: Dictionary = d.main_gate
	var gates := [_p((float(g.walk[0]) + 0.6 + float(g.walk[1])) * 0.5, g.t), Vector2(d.side_gate.c[0], -float(d.side_gate.c[1]))]
	var gaps: Array = []
	var run := 0.0
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var long := p.distance_to(q)
		if Geometry2D.get_closest_point_to_segment(gates[0], p, q).distance_to(gates[0]) < 0.4:
			gaps.append([run, run + long])
		elif Geometry2D.get_closest_point_to_segment(gates[1], p, q).distance_to(gates[1]) < 1.5:
			var gd := (q - p).normalized()
			var gc := (p + q) * 0.5
			gaps.append([run + long * 0.5 - 2.6, run + long * 0.5 + 2.6])
			for k: float in [-1.0, 1.0]:
				_block("wall", gc + gd * k * 2.35, gd, 0.5, 0.5, y - 0.6, y + 2.3, Color("d9a748"), true)
				_block("wall", gc + gd * k * 2.35, gd, 0.64, 0.64, y + 2.3, y + 2.42, Color("ead9a6"))
			var out := gd.orthogonal()
			_block("concrete", gc, gd, 5.2, 3.0, y - 1.6, y + 0.055, Color("b5ab9a"), true)
			gates.append(out if out.dot(Vector2(d.side_gate.to[0], -float(d.side_gate.to[1])) - gc) > 0.0 else -out)
			gates[1] = gc
		run += long
	_fence(ring, y, Color("e0c489"), Color("5b6f8f"), 1.9, true, gaps)
	_cs_gate(d, y)
	# Đường đi thử: từ Phố Hà Sen lên bậc, qua cổng, sân khấu, hành lang; cổng phụ, sân sau, vào nhà thể chất.
	_frame(d)
	var low := y - 1.27
	var pts := PackedVector3Array([_q(30.2, 82.0, low), _q(30.2, 68.4, low), _q(30.2, 65.0, y - 0.45), _q(30.4, 62.0, y + 0.05), _q(30.4, 50.0, y + 0.05)])
	for e: Array in [[30.0, 33.0, 0.07], [30.0, 11.0, 0.07], [32.4, 8.6, 0.5], [32.4, 4.6, 0.5], [32.2, 1.8, 0.07], [30.7, 0.9, 0.07], [29.9, -1.2, PLINTH], [56.6, -1.2, PLINTH], [56.6, 3.0, 0.07], [50.4, 6.0, 0.07], [49.6, 16.4, 0.07], [55.0, 17.2, 0.07], [57.2, 17.0, PLINTH], [57.2, 23.0, PLINTH]]:
		pts.append(_q(e[0], e[1], y + float(e[2])))
	walk_paths.append(["THCS Cát Bà: Phố Hà Sen, bậc, cổng, sân chính, sân khấu, hành lang dãy A, dãy B", pts])
	var gym: Dictionary = d.blocks[3]
	var long := _frame_line(gym.a, gym.b, gym.n)
	var door := long / 8.0 * 2.5
	var way := PackedVector3Array([_v(gates[1] + (gates[2] as Vector2) * 1.2, y + 0.05), _v(gates[1] - (gates[2] as Vector2) * 5.0, y + 0.05)])
	for e: Array in [[27.8, 20.0, 0.06], [28.4, 8.4, 0.05], [door, 6.0, 0.05], [door, 0.5, 0.17], [door, -2.0, PLINTH], [6.0, -3.0, PLINTH], [6.0, -14.3, PLINTH], [long - 6.0, -14.3, PLINTH], [long / 8.0 * 5.5, -2.0, PLINTH], [long / 8.0 * 5.5, 3.0, 0.05]]:
		way.append(_q(e[0], e[1], y + float(e[2])))
	walk_paths.append(["THCS Cát Bà: cổng phụ, sân sau, trong nhà thể chất", way])
	_frame(d)
	walk_paths.append(["THCS Cát Bà: từ sân vào hành lang dãy C", PackedVector3Array([_q(26.0, 16.0, y + 0.07), _q(16.0, 18.2, y + 0.07), _q(9.6, 18.2, y + 0.07), _q(9.4, 14.2, y + 0.07), _q(3.0, 14.1, y + PLINTH), _q(2.3, 14.1, y + PLINTH), _q(2.3, 20.0, y + PLINTH)])])


## Vạch sơn chữ nhật [s0, s1, t0, t1] trên sân (không va chạm).
func _marks(list: Array, y: float, col: Color) -> void:
	for e: Array in list:
		_flat("trim", _rect(e[0], e[1], e[2], e[3]), y, col, false)


## Sân chữ nhật kẻ vạch, dọc trục s; `inner`: các vạch ngang sân (khoảng cách từ giữa sân).
func _court(s0: float, s1: float, t0: float, t1: float, y: float, col: Color, inner: Array) -> void:
	const W := 0.05
	var m := (s0 + s1) * 0.5
	var list := [[s0, s1, t0, t0 + W], [s0, s1, t1 - W, t1], [s0, s0 + W, t0, t1], [s1 - W, s1, t0, t1]]
	for d: float in inner:
		list.append([m + d - W * 0.5, m + d + W * 0.5, t0, t1])
	_marks(list, y, col)


## Lưới bóng chuyền căng giữa hai cột.
func _volley_net(s: float, t0: float, t1: float, y: float) -> void:
	for t: float in [t0 - 0.7, t1 + 0.7]:
		_box("steel", s - 0.05, s + 0.05, t - 0.05, t + 0.05, y, y + 2.55, Color("3f6f9c"))
		_box("concrete", s - 0.3, s + 0.3, t - 0.3, t + 0.3, y - 0.1, y + 0.12, Color("a9a69d"))
		_hit_box(s - 0.12, s + 0.12, t - 0.12, t + 0.12, y, y + 2.4)
	_quad("net", _q(s, t0 - 0.65, y + 1.45), _q(s, t1 + 0.65, y + 1.45), _q(s, t1 + 0.65, y + 2.38), _q(s, t0 - 0.65, y + 2.38), _d3(_u), Color.WHITE)
	_box("thin", s - 0.015, s + 0.015, t0 - 0.65, t1 + 0.65, y + 2.36, y + 2.43, Color("f1efe6"))


## Trụ bóng rổ; `d`: hướng (theo s) từ cột về phía sân.
func _hoop(s: float, t: float, d: float, y: float) -> void:
	var blue := Color("2f5f9e")
	_box("concrete", s - 0.45, s + 0.45, t - 0.5, t + 0.5, y - 0.1, y + 0.16, Color("9c9a92"), true)
	_box("steel", s - 0.08, s + 0.08, t - 0.08, t + 0.08, y + 0.1, y + 3.1, blue)
	_hit_box(s - 0.14, s + 0.14, t - 0.14, t + 0.14, y, y + 2.6)
	_strut(_q(s, t, y + 2.4), _q(s + d * 1.1, t, y + 3.35), 0.08, blue)
	_strut(_q(s, t, y + 3.05), _q(s + d * 1.1, t, y + 3.6), 0.08, blue)
	var b := s + d * 1.15
	_box("trim", b - 0.03, b + 0.03, t - 0.9, t + 0.9, y + 2.9, y + 3.95, Color("eef0ee"))
	var f := b + d * 0.036
	for e: Array in [[-0.9, 0.9, 2.9, 2.96], [-0.9, 0.9, 3.89, 3.95], [-0.9, -0.84, 2.9, 3.95], [0.84, 0.9, 2.9, 3.95], [-0.3, 0.3, 3.5, 3.55], [-0.3, -0.25, 3.08, 3.55], [0.25, 0.3, 3.08, 3.55]]:
		_panel("trim", _p(f, t + float(e[0])), _p(f, t + float(e[1])), y + float(e[2]), y + float(e[3]), _u * d, Color("c8442f"))
	for k in 10:
		var a := TAU * k / 10.0
		var e := TAU * (k + 1) / 10.0
		var c := b + d * 0.38
		_strut(_q(c + cos(a) * 0.23, t + sin(a) * 0.23, y + 3.05), _q(c + cos(e) * 0.23, t + sin(e) * 0.23, y + 3.05), 0.025, Color("d8622a"))
		_quad("net", _q(c + cos(a) * 0.22, t + sin(a) * 0.22, y + 3.04), _q(c + cos(e) * 0.22, t + sin(e) * 0.22, y + 3.04), _q(c + cos(e) * 0.13, t + sin(e) * 0.13, y + 2.65), _q(c + cos(a) * 0.13, t + sin(a) * 0.13, y + 2.65), (_d3(_u) * cos(a) + _d3(_n) * sin(a)).normalized(), Color.WHITE)


## Nhà thể chất: khối mái tôn đỏ phía nam (mặt bằng, màu mái đo trên Esri; chiều cao theo bóng đổ). Chưa có ảnh nên mặt đứng
## và bên trong là ESTIMATED, lấy màu tường, chỉ đỏ nâu của ba dãy kia. Vào được bên trong qua hai cửa phía sân sau.
func _cs_gym(b: Dictionary, level: float) -> void:
	var length := _frame_line(b.a, b.b, b.n)
	var dep := float(b.depth)
	var wall := Color(str(SCHOOL.cs.wall))
	var col := Color(str(SCHOOL.cs.col))
	var line := Color(str(SCHOOL.cs.cap))
	var brick := Color(str(SCHOOL.cs.brick))
	var frame := Color("7d3322")
	var red := Color(str(b.roof).trim_prefix("#"))
	const H := 7.4
	const W := 0.3
	const BAYS := 8
	const DOOR := 3.0
	var y0 := level + PLINTH
	var top := y0 + H
	var bay := length / BAYS
	var N3 := _face()
	var doors := [bay * 2.5, bay * 5.5]
	_box("concrete", 0, length, -dep, 0.12, level - 3.0, y0, Color("b7ab98"), true)
	# Tường bốn mặt, chừa hai cửa rộng.
	var cuts := [0.0]
	for c: float in doors:
		cuts.append_array([c - DOOR * 0.5, c + DOOR * 0.5])
		_box("wall", c - DOOR * 0.5, c + DOOR * 0.5, -W, 0.0, y0 + 2.9, top, wall, false, true)
	cuts.append(length)
	for k in range(0, cuts.size(), 2):
		_box("wall", cuts[k], cuts[k + 1], -W, 0.0, y0, top, wall)
		_hit_box(cuts[k], cuts[k + 1], -W, 0.0, y0 - 0.3, y0 + 3.6)
		_box("brick", cuts[k], cuts[k + 1], 0.0, 0.05, y0, y0 + 0.95, brick)
		_box("wall", float(cuts[k]) + (W if k == 0 else 0.0), float(cuts[k + 1]) - (W if k == cuts.size() - 2 else 0.0), -W - 0.04, -W, y0, y0 + 1.5, Color("5f86a8"))
	_box("wall", 0, length, -dep, -dep + W, y0, top, wall)
	_hit_box(0, length, -dep, -dep + W, y0 - 0.3, y0 + 3.6)
	_box("wall", W, length - W, -dep + W, -dep + W + 0.04, y0, y0 + 1.5, Color("5f86a8"))
	_box("brick", 0, length, -dep - 0.05, -dep, y0, y0 + 0.95, brick)
	for s: float in [0.0, length - W]:
		_box("wall", s, s + W, -dep + W, -W, y0, top, wall)
		_hit_box(s, s + W, -dep, 0.0, y0 - 0.3, y0 + 3.6)
	# Trụ ngoài, dầm, chỉ đỏ nâu, cửa sổ dải cao hai mặt.
	for k in BAYS + 1:
		var s := clampf(bay * k, 0.24, length - 0.24)
		for t: float in [0.0, -dep - 0.2]:
			_box("wall", s - 0.24, s + 0.24, t, t + 0.2, y0, top - 0.2, col)
			_box("trim", s - 0.29, s + 0.29, t - 0.04, t + 0.25, top - 0.62, top - 0.5, line)
	for e: Array in [[0.0, 0.24], [-dep - 0.24, -dep]]:
		_box("wall", -0.05, length + 0.05, e[0], e[1], top - 0.45, top + 0.1, col, false, true)
		_box("wall", -0.05, length + 0.05, float(e[0]) - 0.04, float(e[1]) + 0.04, top - 0.06, top + 0.02, line)
	for k in BAYS:
		var s := bay * (k + 0.5)
		for e: Array in [[0.0, _n], [-W, -_n], [-dep, -_n], [-dep + W, _n]]:
			_window(_p(s, e[0]), _u, e[1], y0 + 4.5, 3.3, 1.9, 5, frame)
			if absf(float(e[0])) < 0.01 or absf(float(e[0]) + dep) < 0.01:
				_block("trim", _p(s, e[0]) + (e[1] as Vector2) * 0.28, _u, 3.7, 0.56, y0 + 6.45, y0 + 6.53, wall.lightened(0.15))
		if k != 2 and k != 5:
			_window(_p(s, 0.0), _u, _n, y0 + 1.25, 2.2, 1.5, 4, frame)
			_window(_p(s, -W), _u, -_n, y0 + 1.6, 2.2, 1.15, 4, frame)
	for e: Array in [[0.0, -_u], [length, _u]]: # đầu hồi: hai cửa sổ cao, ô thoáng
		for t: float in [-dep * 0.3, -dep * 0.7]:
			_window(_p(e[0], t), _n, e[1], y0 + 4.5, 3.0, 1.9, 5, frame)
		_box("wall", float(e[0]) - 0.05, float(e[0]) + 0.05, -dep, 0.0, top - 0.06, top + 0.02, line)
	# Cửa: mái hắt, bậc, hai cánh mở áp tường.
	for c: float in doors:
		_box("concrete", c - 2.2, c + 2.2, 0.12, 1.0, level - 0.3, level + 0.17, Color("a5806c"), true)
		_box("wall", c - 2.1, c + 2.1, 0.0, 1.5, y0 + 3.1, y0 + 3.24, col, false, true)
		_box("wall", c - 2.14, c + 2.14, 1.46, 1.54, y0 + 3.04, y0 + 3.3, line)
		for q: float in [-1.0, 1.0]:
			var m := c + q * (DOOR * 0.5 + 0.74)
			_box("trim", m - 0.7, m + 0.7, 0.06, 0.12, y0 + 0.04, y0 + 2.8, frame)
			for r: float in [0.25, 1.6]:
				_box("trim", m - 0.52, m + 0.52, 0.12, 0.14, y0 + r, y0 + r + 1.0, frame.lightened(0.1))
	_box("plain", bay * 3 + 0.3, bay * 5 - 0.3, 0.2, 0.27, y0 + 3.25, y0 + 4.1, Color("a8262a"))
	_label("NHÀ GIÁO DỤC THỂ CHẤT", _q(bay * 4, 0.3, y0 + 3.67), N3, 0.5, bay * 2 - 1.2, Color("ffe08a"), 320.0, 6)
	# Mái tôn đỏ hai dốc trên bảy vì kèo thép.
	_ridge_roof("sheet", -0.36, length + 0.36, -dep - 0.9, 0.9, top + 0.02, 2.1, red, false, false, wall)
	var steel := Color("7c8a94")
	var mid := -dep * 0.5
	for k in range(1, BAYS):
		var s := bay * k
		_box("steel", s - 0.05, s + 0.05, -dep + W, -W, top - 0.28, top - 0.18, steel, false, true)
		for q: float in [-1.0, 1.0]:
			var foot := mid + q * (dep * 0.5 - W)
			_strut(_q(s, foot, top + 0.02), _q(s, mid, top + 1.92), 0.1, steel)
			for i in 3:
				var f := (i + 1) / 4.0
				var t := lerpf(foot, mid, f)
				_strut(_q(s, t, top - 0.2), _q(s, t, top + 1.9 * f), 0.06, steel)
				_strut(_q(s, lerpf(foot, mid, f - 0.25), top - 0.2), _q(s, t, top + 1.9 * f), 0.05, steel)
		if k % 2 == 1:
			for t: float in [-dep * 0.28, -dep * 0.72]: # đèn máng
				_box("bulb", s - 0.6, s + 0.6, t - 0.08, t + 0.08, top - 0.42, top - 0.34, Color("fff2d8"), false, true)
	for s: float in [length * 0.2, length * 0.5, length * 0.8]:
		var l := OmniLight3D.new()
		l.position = _q(s, mid, top - 0.9)
		l.light_color = Color("fff2df")
		l.omni_range = 14.0
		l.omni_attenuation = 0.8
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 80.0
		l.distance_fade_length = 25.0
		l.visible = false
		add_child(l)
		lamps.append(l)
	# Sàn tập: thảm xanh giữa viền nâu, sân bóng chuyền, hai trụ bóng rổ, ghế dài, xà gỗ sát tường.
	_flat("plain", _rect(W, length - W, -dep + W, -W), y0 + 0.012, Color("a06a4c"), false)
	_flat("plain", _rect(length * 0.5 - 12.0, length * 0.5 + 12.0, mid - 6.2, mid + 6.2), y0 + 0.02, Color("3c7a63"), false)
	_court(length * 0.5 - 9.0, length * 0.5 + 9.0, mid - 4.5, mid + 4.5, y0 + 0.028, Color("eef0ea"), [-3.0, 0.0, 3.0])
	_volley_net(length * 0.5, mid - 4.5, mid + 4.5, y0 + 0.01)
	_hoop(2.4, mid, 1.0, y0)
	_hoop(length - 2.4, mid, -1.0, y0)
	for k in 6:
		_bench(_p(length * 0.5 - 9.0 + 3.6 * k, -dep + 1.0), _u, y0)


## Sân sau giữa dãy B, nhà thể chất và nhà xe: sân bê tông (Esri) kẻ sân bóng chuyền, sân bóng rổ nhỏ (vạch, trụ: ESTIMATED).
func _cs_back(b: Dictionary, y: float) -> void:
	_frame_line(b.a, b.b, b.n)
	var white := Color("d9d8ce")
	_flat("concrete", _rect(5.2, 27.0, 9.4, 32.0), y + 0.065, Color("9d9a90"))
	_court(7.0, 25.0, 10.6, 19.6, y + 0.08, white, [-3.0, 0.0, 3.0])
	_volley_net(16.0, 10.6, 19.6, y + 0.06)
	_court(6.6, 25.4, 22.2, 31.4, y + 0.08, Color("d9b45a"), [0.0])
	for e: Array in [[7.0, 1.0], [25.0, -1.0]]:
		var s := float(e[0])
		var d := float(e[1])
		_marks([[minf(s, s + d * 4.2), maxf(s, s + d * 4.2), 25.0, 25.05], [minf(s, s + d * 4.2), maxf(s, s + d * 4.2), 28.55, 28.6], [s + d * 4.2 - 0.025, s + d * 4.2 + 0.025, 25.0, 28.6]], y + 0.081, Color("d9b45a"))
		_hoop(s - d * 1.1, 26.8, d, y + 0.05)
	for s: float in [3.0, 15.0, 20.0, 31.5]:
		_bench(_p(s, 1.5 if s > 14.0 and s < 21.0 else 2.2), _u, y + 0.05)


## Cổng chính theo ảnh người dùng gửi: hai trụ vàng chân ốp gạch nâu mang băng đỏ, bảng tên đỏ chữ vàng, mái ngói một nóc
## quay đầu hồi ra đường, hai lối phụ có mái ngói thấp, tám bậc gạch đỏ chia hai đợt.
func _cs_gate(d: Dictionary, level: float) -> void:
	_frame(d)
	var g: Dictionary = d.main_gate
	var m := float(g.s)
	var t := float(g.t)
	var y := level + 0.06
	var s0 := float(g.walk[0])
	var s1 := float(g.walk[1])
	var N3 := _face()
	var yellow := Color("d9a748")
	var cream := Color("ead9a6")
	var red := Color("b01c2a")
	var gold := Color("ffd84a")
	var tile := Color("8a4634")
	var dark := Color("5a2b26")
	var step := Color("9c5545")
	const RISE := 0.165
	# Nền cổng và bậc.
	_box("granite", s0 + 0.6, s1, 55.0, t + 0.45, y - 1.7, y, step, true)
	_box("granite", s0, s1, t - 0.4, t + 0.45, y - 1.7, y, step, true)
	var edges := [t + 0.75, t + 1.05, t + 3.1, t + 3.42, t + 3.74, t + 4.06, t + 4.38]
	var from := t + 0.45
	for k in edges.size():
		var top := y - RISE * (k + 1)
		_box("granite", s0, s1, from, edges[k], y - 2.0, top, step, true)
		_box("granite", s0, s1, float(edges[k]) - 0.05, float(edges[k]) + 0.02, top - 0.035, top + 0.004, step.darkened(0.25))
		from = edges[k]
	var low := y - RISE * 8.0
	var end := float(g.walk[3])
	_flat("granite", _rect(s0, s1, t + 4.38, end), low, step.darkened(0.06))
	# Hai trụ.
	var words := [["GIỮ", "VỮNG", "KỶ", "CƯƠNG", "THẦY", "CÔ", "MẪU", "MỰC"], ["TRAU", "DỒI", "TRÍ", "TUỆ", "TRÒ", "GIỎI", "CHĂM", "NGOAN"]]
	var right := -1.0 if not _reads_right(N3) else 1.0 # phía s nằm bên phải người đứng ngoài đường nhìn vào
	for q: float in [-1.0, 1.0]:
		var c := m + q * 2.0
		_box("wall", c - 0.29, c + 0.29, t - 0.26, t + 0.26, y - 0.3, y + 3.0, yellow)
		_hit_box(c - 0.3, c + 0.3, t - 0.28, t + 0.28, y - 0.3, y + 3.0)
		_box("brick", c - 0.31, c + 0.31, t - 0.28, t + 0.28, y - 0.2, y + 0.74, dark)
		_box("trim", c - 0.33, c + 0.33, t - 0.30, t + 0.30, y + 0.74, y + 0.80, yellow.lightened(0.15))
		for k in 3: # đầu trụ ba gờ
			var w := 0.33 + 0.05 * k
			_box("trim", c - w, c + w, t - w + 0.03, t + w - 0.03, y + 2.72 + 0.09 * k, y + 2.81 + 0.09 * k, cream)
		_box("plain", c - 0.23, c + 0.23, t + 0.26, t + 0.30, y + 0.86, y + 2.68, red)
		_stack(words[1 if q * right > 0.0 else 0], _q(c, t + 0.315, y + 2.56), N3, 0.142, 0.4, gold, 110.0)
	# Dầm, bảng tên, dải tên cơ quan, băng năm học.
	_box("wall", m - 2.75, m + 2.75, t - 0.45, t + 0.45, y + 2.98, y + 3.68, yellow, false, true)
	_box("plain", m - 2.78, m + 2.78, t + 0.45, t + 0.50, y + 3.06, y + 3.50, red)
	_box("plain", m - 2.74, m + 2.74, t + 0.45, t + 0.49, y + 3.50, y + 3.68, Color("d2506e"))
	_label("ỦY BAN NHÂN DÂN ĐẶC KHU CÁT HẢI", _q(m, t + 0.51, y + 3.59), N3, 0.12, 2.9, Color("f6cfd6"), 90.0, 1)
	_label("TRƯỜNG TRUNG HỌC CƠ SỞ CÁT BÀ", _q(m - right * 0.08, t + 0.52, y + 3.28), N3, 0.27, 3.6, gold, 320.0, 8)
	_medal(_q(m - right * 2.3, t + 0.5, y + 3.29), 0.19, N3, Color("f4f4ee"), Color("e9efe6"), Color("4f8a4a"))
	var px := m + right * 2.32
	for e: Array in [[-0.36, 0.36, 3.44, 3.455], [-0.36, 0.36, 3.12, 3.135], [-0.36, -0.345, 3.12, 3.455], [0.345, 0.36, 3.12, 3.455]]:
		_box("trim", px + float(e[0]), px + float(e[1]), t + 0.5, t + 0.507, y + float(e[2]), y + float(e[3]), gold)
	_label("101", _q(px, t + 0.515, y + 3.375), N3, 0.09, 0.5, gold, 60.0, 2)
	_label("TỔ DÂN PHỐ HÀ SEN", _q(px, t + 0.515, y + 3.28), N3, 0.06, 0.62, gold, 60.0)
	_label("ĐẶC KHU CÁT HẢI", _q(px, t + 0.515, y + 3.195), N3, 0.06, 0.62, gold, 60.0)
	_box("plain", m - 1.7, m + 1.7, t + 0.12, t + 0.15, y + 2.46, y + 2.92, Color("9c2338"))
	_label("NHIỆT LIỆT CHÀO MỪNG NĂM HỌC MỚI 2026 - 2027", _q(m, t + 0.165, y + 2.69), N3, 0.19, 3.2, Color("e9c04c"), 110.0, 3)
	# Mái ngói: nóc chạy theo chiều ra vào, đầu hồi vàng quay ra đường.
	var ridge := y + 4.42
	var eave := y + 3.72
	for q: float in [-1.0, 1.0]:
		var e := m + q * 3.15
		var up := (_d3(_u) * q * (ridge - eave) + Vector3.UP * 3.15).normalized()
		_quad("tile", _q(e, t - 0.9, eave), _q(e, t + 0.9, eave), _q(m, t + 0.9, ridge), _q(m, t - 0.9, ridge), up, tile)
		_quad("plain", _q(e, t - 0.88, eave - 0.1), _q(e, t + 0.88, eave - 0.1), _q(m, t + 0.88, ridge - 0.1), _q(m, t - 0.88, ridge - 0.1), -up, yellow.lightened(0.1))
		for f: float in [-1.0, 1.0]:
			_quad("plain", _q(e, t + 0.89 * f, eave - 0.11), _q(m, t + 0.89 * f, ridge - 0.11), _q(m, t + 0.89 * f, ridge + 0.01), _q(e, t + 0.89 * f, eave + 0.01), N3 * f, cream)
			_tri("plain", _q(m, t + 0.45 * f, y + 3.6), _q(m + q * 2.75, t + 0.45 * f, y + 3.6), _q(m, t + 0.45 * f, ridge - 0.1), N3 * f, yellow)
			_quad("plain", _q(m + q * 2.75, t + 0.45 * f, y + 3.6), _q(m + q * 2.75, t + 0.45 * f, eave - 0.02), _q(m, t + 0.45 * f, ridge - 0.1), _q(m, t + 0.45 * f, y + 3.6), N3 * f, yellow)
		_box("plain", e - 0.03, e + 0.03, t - 0.9, t + 0.9, eave - 0.11, eave + 0.02, cream)
	_box("plain", m - 0.12, m + 0.12, t - 0.9, t + 0.9, ridge - 0.02, ridge + 0.07, tile.darkened(0.12))
	# Hai lối phụ: trụ con, dầm, mái ngói thấp, cánh song sắt trắng đóng.
	var white := Color("e6e4d8")
	for q: float in [-1.0, 1.0]:
		var c := m + q * 3.3
		_box("wall", c - 0.18, c + 0.18, t - 0.18, t + 0.18, y - 0.3, y + 2.1, yellow)
		_box("brick", c - 0.20, c + 0.20, t - 0.20, t + 0.20, y - 0.2, y + 0.66, dark)
		_hit_box(c - 0.2, c + 0.2, t - 0.2, t + 0.2, y - 0.3, y + 2.1)
		var a := minf(m + q * 2.29, m + q * 3.5)
		var e := maxf(m + q * 2.29, m + q * 3.5)
		_box("wall", a, e, t - 0.3, t + 0.3, y + 2.08, y + 2.34, yellow, false, true)
		_ridge_roof("tile", a - 0.02, e + (0.02 if q > 0.0 else 0.02), t - 0.62, t + 0.62, y + 2.34, 0.34, tile, false, false, yellow)
		for k in 6:
			var s := m + q * (2.36 + 0.13 * k)
			_box("steel", s - 0.012, s + 0.012, t - 0.012, t + 0.012, y + 0.08, y + 1.95, white)
		for yy: float in [0.08, 0.95, 1.9]:
			_box("steel", minf(m + q * 2.3, m + q * 3.12), maxf(m + q * 2.3, m + q * 3.12), t - 0.02, t + 0.02, y + yy, y + yy + 0.05, white)
		_hit_box(minf(m + q * 2.3, m + q * 3.12), maxf(m + q * 2.3, m + q * 3.12), t - 0.05, t + 0.05, y, y + 2.0)
		# Cánh cổng chính mở vào trong, ô trên có hoa văn.
		var h := _p(m + q * 1.7, t - 0.1)
		var inn := (-_n + _u * -q * (0.42 if q * right < 0.0 else 0.06)).normalized()
		for k in 12:
			_block("steel", h + inn * (0.05 + 0.14 * k), inn, 0.028, 0.028, y + 0.1, y + 1.62, white)
		for yy: float in [0.1, 0.85, 1.62, 2.12]:
			_block("steel", h + inn * 0.82, inn, 1.6, 0.045, y + yy, y + yy + 0.05, white)
		for k in 5:
			var a3 := _v(h + inn * (0.05 + 0.31 * k), y + 1.66)
			_strut(a3, a3 + _d3(inn) * 0.31 + Vector3.UP * 0.46, 0.025, white)
			_strut(a3 + Vector3.UP * 0.46, a3 + _d3(inn) * 0.31, 0.025, white)
		for k: float in [0.03, 1.6]:
			_block("steel", h + inn * k, inn, 0.06, 0.06, y + 0.05, y + 2.17, white)
		_wall_hit(_v(h, y), _v(h + inn * 1.62, y), 2.1)
	# Tường thấp vàng và mái ngói đen bên phải lối vào, gờ chân tường nhà vàng bên trái.
	_box("wall", s0 - 0.28, s0, t + 0.45, t + 10.5, low - 0.6, y + 0.16, yellow.darkened(0.08), true)
	_box("wall", s0 - 0.32, s0 + 0.04, t + 0.45, t + 10.5, y + 0.16, y + 0.22, cream.darkened(0.12))
	_quad("tile", _q(s0 - 0.1, t + 0.3, y + 0.24), _q(s0 - 0.1, t + 11.5, y + 0.24), _q(s0 - 2.15, t + 11.5, y + 0.85), _q(s0 - 2.15, t + 0.3, y + 0.85), (_d3(_u) * 0.28 + Vector3.UP).normalized(), Color("3b3633"))
	_box("wall", s0 - 2.1, s0 - 0.3, t + 11.2, t + 11.4, low - 0.4, y + 0.3, Color("a29c90"), true)
	# Cờ đuôi nheo giăng dọc hai bên.
	var flags := [Color("d9453a"), Color("e8c33c"), Color("5a9a57"), Color("e88aa0"), Color("efe9dc")]
	for e: Array in [[s1 - 0.07, t + 0.9, t + 5.6, 0.55], [s0 + 0.12, t + 1.6, t + 8.0, 0.42]]:
		var n := 14
		for k in n:
			var f := (k + 0.5) / n
			var tt := lerpf(e[1], e[2], f)
			var yy: float = y + float(e[3]) - 0.22 * sin(PI * f)
			_tri("thin", _q(e[0], tt - 0.11, yy), _q(e[0], tt + 0.11, yy), _q(e[0], tt, yy - 0.24), _d3(_u), flags[k % flags.size()])
		_strut(_q(e[0], e[1], y + float(e[3])), _q(e[0], lerpf(e[1], e[2], 0.5), y + float(e[3]) - 0.21), 0.012, Color("c8c4b8"))
		_strut(_q(e[0], lerpf(e[1], e[2], 0.5), y + float(e[3]) - 0.21), _q(e[0], e[2], y + float(e[3])), 0.012, Color("c8c4b8"))
	# Biển nhắc luật giao thông bên trái (chữ theo ảnh, hình vẽ lại đơn giản), biển xanh sẫm bên phải không đọc được chữ.
	var o := _o
	var u := _u
	var n0 := _n
	_o = _p(s1 - 0.42, t + 5.3)
	_u = (u * 0.22 + n0).normalized() # biển xoay nhẹ ra đường
	_n = -(u - _u * u.dot(_u)).normalized()
	var B3 := _face()
	_box("steel", -0.02, 1.32, -0.05, -0.01, low + 0.12, low + 2.22, Color("9aa0a4"))
	_box("plain", 0.0, 1.3, -0.01, 0.0, low + 1.22, low + 2.2, Color("b9202a"))
	_box("plain", 0.0, 1.3, -0.01, 0.0, low + 0.2, low + 1.22, Color("e9ecef"))
	_hit_box(0.0, 1.3, -0.1, 0.05, low, low + 2.0)
	_stack(["KHÔNG CHỞ", "QUÁ SỐ NGƯỜI", "THEO QUY ĐỊNH", "CỦA LUẬT", "GIAO THÔNG", "ĐƯỜNG BỘ"], _q(0.65, 0.012, low + 2.08), B3, 0.095, 1.1, Color("fbeedd"), 60.0)
	for c: float in [0.42, 0.88]: # xe máy chở ba người
		for k in 12:
			var a := TAU * k / 12.0
			var e := TAU * (k + 1) / 12.0
			_quad("trim", _q(c + cos(a) * 0.11, 0.004, low + 0.42 + sin(a) * 0.11), _q(c + cos(e) * 0.11, 0.004, low + 0.42 + sin(e) * 0.11), _q(c + cos(e) * 0.15, 0.004, low + 0.42 + sin(e) * 0.15), _q(c + cos(a) * 0.15, 0.004, low + 0.42 + sin(a) * 0.15), B3, Color("26282b"))
	_box("trim", 0.42, 0.9, 0.0, 0.005, low + 0.46, low + 0.6, Color("b8323a"))
	for k in 3:
		var c := 0.46 + 0.14 * k
		_box("trim", c - 0.05, c + 0.05, 0.0, 0.006 + 0.001 * k, low + 0.6, low + 0.84, [Color("3b6ea5"), Color("d8a13a"), Color("4b8a57")][k])
		_box("trim", c - 0.04, c + 0.04, 0.0, 0.007 + 0.001 * k, low + 0.84, low + 0.95, [Color("2b2d30"), Color("2b2d30"), Color("c8463c")][k])
	_o = o
	_u = u
	_n = n0
	var bx := s0 + 0.55
	_box("plain", bx - 0.32, bx + 0.32, t + 1.62, t + 1.66, y - 0.36, y + 1.42, Color("1c2748"))
	for k in 5:
		_box("trim", bx - 0.24 + 0.02 * (k % 2), bx + 0.24 - 0.03 * (k % 3), t + 1.66, t + 1.665, y + 1.02 - 0.2 * k, y + 1.12 - 0.2 * k, [Color("e8edf2"), Color("d9536a"), Color("e8c33c"), Color("e8edf2"), Color("d9536a")][k])
	_hit_box(bx - 0.32, bx + 0.32, t + 1.58, t + 1.7, y - 0.4, y + 1.4)
	for q in d.neighbours:
		_neighbour(q, low, y, yellow, cream)
	# Phòng bảo vệ một tầng cạnh cổng: mái nhỏ xanh nhạt thấy trên Esri; hình dáng ESTIMATED.
	var h: Array = d.guard
	_box("wall", h[0], h[1], h[2], h[3], level - 0.4, level + 2.9, yellow, true)
	_box("wall", float(h[0]) - 0.3, float(h[1]) + 0.3, float(h[2]) - 0.5, float(h[3]) + 0.1, level + 2.9, level + 3.02, cream, false, true)
	_ridge_roof("sheet", float(h[0]) - 0.25, float(h[1]) + 0.25, float(h[2]) - 0.45, float(h[3]) + 0.05, level + 3.03, 0.5, Color("a9cbb8"), false, false, yellow)
	_window(_p(lerpf(h[0], h[1], 0.32), h[2]), _u, -_n, level + 1.0, 1.5, 1.2, 3, Color("7d3322"))
	_door(_p(lerpf(h[0], h[1], 0.76), h[2]), _u, -_n, level + 0.06, 0.9, 2.2, Color("7d3322"))
	_window(_p(h[0], lerpf(h[2], h[3], 0.5)), _n, -_u, level + 1.0, 1.3, 1.2, 2, Color("7d3322"))


## Hai nhà kẹp lối vào cổng THCS. Mặt nhìn thấy trong ảnh (phía lối vào) làm theo ảnh; mặt phố và số tầng ESTIMATED.
func _neighbour(d: Dictionary, low: float, y: float, yellow: Color, cream: Color) -> void:
	var s0 := float(d.s[0])
	var s1 := float(d.s[1])
	var t0 := float(d.t[0])
	var t1 := float(d.t[1])
	var base := low - 0.12
	var alu := Color("2f3236")
	if d.id == "cs/nha-vang":
		const F := 3.5
		var floors := int(d.floors)
		var top := base + floors * F
		_box("wall", s0, s1, t0, t1, base - 1.2, top, yellow)
		_hit_box(s0, s1, t0, t1, base - 0.6, base + 3.6)
		_box("wall", s0 - 0.12, s0, t0 + 0.9, t1, base, y - 0.02, yellow.darkened(0.05))
		_box("wall", s0 - 0.16, s0, t0 + 0.9, t1, y - 0.02, y + 0.09, cream)
		for f in floors: # dãy cửa sổ khung nhôm sẫm nhìn xuống lối vào (ảnh)
			for t: float in [t0 + 2.1, t0 + 5.2, t0 + 9.4, t0 + 13.2]:
				_window(_p(s0, t), _n, -_u, base + 2.35 + F * f if f == 0 else base + F * f + 1.0, 1.15 if t < t0 + 3.0 else 1.5, 1.05 if f == 0 else 1.5, 2, alu)
		_box("trim", s0 - 0.36, s0, t0 + 0.75, t0 + 1.6, y + 3.0, y + 3.62, Color("d9d9d3")) # cục nóng điều hòa
		_panel("trim", _p(s0 - 0.365, t0 + 0.85), _p(s0 - 0.365, t0 + 1.35), y + 3.06, y + 3.56, -_u, Color("55595c"))
		_box("steel", s0 - 0.05, s0, t0 + 1.7, t0 + 1.76, y + 0.1, y + 3.2, Color("cfcfc8"))
		for f in range(1, floors + 1): # gờ sàn bốn phía
			for e: Array in [[s0 - 0.05, s1 + 0.05, t1, t1 + 0.08], [s0 - 0.05, s1 + 0.05, t0 - 0.05, t0]]:
				_box("wall", e[0], e[1], e[2], e[3], base + F * f - 0.22, base + F * f, cream)
		_box("wall", s0 - 0.05, s1 + 0.05, t0 - 0.05, t1 + 0.05, top, top + 0.12, cream, false, true)
		for e: Array in [[s0, s1, t0, t0 + 0.14], [s0, s1, t1 - 0.14, t1], [s0, s0 + 0.14, t0, t1], [s1 - 0.14, s1, t0, t1]]:
			_box("wall", e[0], e[1], e[2], e[3], top + 0.12, top + 0.95, yellow.lightened(0.1))
		_box("concrete", s0 + 0.14, s1 - 0.14, t0 + 0.14, t1 - 0.14, top + 0.1, top + 0.16, Color("b9b2a0"))
		_box("wall", s1 - 3.4, s1 - 0.4, t0 + 3.0, t0 + 7.0, top + 0.16, top + 2.7, Color("d8d2c2"))
		_box("concrete", s1 - 3.6, s1 - 0.2, t0 + 2.8, t0 + 7.2, top + 2.7, top + 2.84, Color("a8a295"), false, true)
		_tank(_p(s0 + 2.0, t0 + 4.0), top + 0.2, 0.55, 1.3)
		var w := (s1 - s0) * 0.5
		for k in 2: # mặt phố
			var a := s0 + w * k
			_box("steel", a + 0.3, a + w * 0.62, t1, t1 + 0.05, base + 0.1, base + 2.85, Color("9aa3a8"))
			for r in 9:
				_box("steel", a + 0.3, a + w * 0.62, t1 + 0.05, t1 + 0.062, base + 0.3 + 0.28 * r, base + 0.33 + 0.28 * r, Color("7f888d"))
			_door(_p(a + w * 0.8, t1), _u, _n, base + 0.1, 1.1, 2.5, alu)
			_box("wall", a + 0.1, a + w - 0.1, t1, t1 + 1.1, base + 3.05, base + 3.17, cream, false, true)
			for f in range(1, floors):
				var yy := base + F * f
				_box("wall", a + 0.35, a + w - 0.35, t1, t1 + 1.0, yy - 0.12, yy, cream, false, true)
				_railing(_p(a + 0.4, t1 + 0.92), _p(a + w - 0.4, t1 + 0.92), yy, Color("3a3d40"), "steel")
				_door(_p(a + w * 0.34, t1), _u, _n, yy + 0.02, 1.2, 2.4, alu)
				_window(_p(a + w * 0.7, t1), _u, _n, yy + 0.9, 1.3, 1.5, 2, alu)
		for f in range(1, floors): # mặt sau nhìn vào sân trường
			for k in 2:
				_window(_p(s0 + w * (k + 0.5), t0), _u, -_n, base + F * f + 0.95, 1.5, 1.4, 2, alu)
		return
	# Nhà cũ: tường trát xám ố, tầng trên quây tôn xanh.
	var grey := Color("a39c8e")
	var blue := Color("3a5c92")
	var mid := y + 1.95
	var top := y + 5.0
	_box("concrete", s0, s1, t0, t1, base - 1.2, mid, grey)
	_hit_box(s0, s1, t0, t1, base - 0.6, base + 3.4)
	_box("concrete", s0 - 0.3, s1 + 0.3, t0 - 0.2, t1 + 0.3, mid - 0.14, mid, grey.darkened(0.15), false, true)
	_window(_p(s1, t0 + 4.6), _n, _u, y + 0.62, 0.95, 0.95, 2, Color("e4e4de"))
	_window(_p(s1, t0 + 1.4), _n, _u, y + 0.7, 0.8, 0.85, 2, Color("e4e4de"))
	_panel("sheet", _p(s1 + 0.28, t0 - 0.18), _p(s1 + 0.28, t1 + 0.28), mid - 0.02, top, _u, blue)
	_panel("sheet", _p(s0 - 0.28, t0 - 0.18), _p(s0 - 0.28, t1 + 0.28), mid - 0.02, top, -_u, blue)
	_panel("sheet", _p(s0 - 0.28, t0 - 0.18), _p(s1 + 0.28, t0 - 0.18), mid - 0.02, top, -_n, blue)
	_panel("sheet", _p(s0 - 0.28, t1 + 0.28), _p(s1 + 0.28, t1 + 0.28), mid - 0.02, top, _n, blue)
	_panel("sheet", _p(s1 + 0.31, t0 + 3.0), _p(s1 + 0.31, t0 + 5.2), mid + 0.95, mid + 2.1, _u, blue.lightened(0.12))
	for t: float in [t0 + 3.6, t1 - 2.6]:
		_window(_p(lerpf(s0, s1, 0.5), t1 + 0.28), _u, _n, mid + 0.8, 2.2, 1.3, 3, alu)
	# Mái dốc về phía sau, theo khung _frame: nóc dọc t nên vẽ bằng bốn mặt.
	for q: float in [-1.0, 1.0]:
		var c := (s0 + s1) * 0.5
		var e := c + q * ((s1 - s0) * 0.5 + 0.6)
		_quad("sheet", _q(e, t0 - 0.5, top - 0.08), _q(e, t1 + 0.6, top - 0.08), _q(c, t1 + 0.6, top + 0.75), _q(c, t0 - 0.5, top + 0.75), (_d3(_u) * q * 0.25 + Vector3.UP).normalized(), blue.darkened(0.08))
		for f: Array in [[t0 - 0.18, -1.0], [t1 + 0.28, 1.0]]:
			_tri("sheet", _q(c, f[0], top - 0.1), _q(c + q * ((s1 - s0) * 0.5 + 0.28), f[0], top - 0.1), _q(c, f[0], top + 0.72), _d3(_n) * float(f[1]), blue)
	_box("steel", s0 + 0.4, s1 - 1.7, t1, t1 + 0.05, base + 0.1, base + 2.7, Color("8f979b"))
	for r in 9:
		_box("steel", s0 + 0.4, s1 - 1.7, t1 + 0.05, t1 + 0.062, base + 0.3 + 0.27 * r, base + 0.33 + 0.27 * r, Color("767e82"))
	_door(_p(s1 - 0.85, t1), _u, _n, base + 0.1, 1.0, 2.3, Color("5a4634"))
	_quad("sheet", _q(s0 + 0.1, t1 + 0.02, base + 3.1), _q(s1 - 0.1, t1 + 0.02, base + 3.1), _q(s1 - 0.1, t1 + 1.5, base + 2.75), _q(s0 + 0.1, t1 + 1.5, base + 2.75), Vector3.UP, blue.lightened(0.1))


## Vòm thấp hình cung giữa hai cột: chân `lo`, cao thêm `rise`, đầy tới `hi`.
func _segment(a: float, e: float, t0: float, t1: float, lo: float, rise: float, hi: float, col: Color) -> void:
	const K := 8
	for k in K:
		var x0 := lerpf(a, e, float(k) / K)
		var x1 := lerpf(a, e, float(k + 1) / K)
		var y0 := lo + rise * sin(PI * k / K) ** 0.7
		var y1 := lo + rise * sin(PI * (k + 1) / K) ** 0.7
		_quad("plain", _q(x0, t1, y0), _q(x1, t1, y1), _q(x1, t1, hi), _q(x0, t1, hi), _d3(_n), col)
		_quad("plain", _q(x0, t0, y0), _q(x1, t0, y1), _q(x1, t0, hi), _q(x0, t0, hi), -_d3(_n), col.darkened(0.1))
		_quad("plain", _q(x0, t0, y0), _q(x1, t0, y1), _q(x1, t1, y1), _q(x0, t1, y0), Vector3.DOWN, col.darkened(0.12))


## Lan can THCS: tường đặc có ba lỗ vuông, gờ đỏ nâu; tầng trệt nâu đỏ, các tầng trên trắng (ảnh).
func _cs_parapet(a: float, e: float, y: float, ground: bool) -> void:
	var c := Color(str(SCHOOL.cs.brick)) if ground else Color("ebe7da")
	_box("wall", a, e, -0.32, -0.16, y, y + 0.84, c)
	_box("wall", a, e, -0.36, -0.12, y + 0.84, y + 0.92, Color("e6d9b4") if ground else Color(str(SCHOOL.cs.cap)))
	var n := maxi(3, roundi((e - a) / 0.62))
	for k in n:
		var s := lerpf(a, e, (k + 0.5) / n)
		_panel("trim", _p(s - 0.08, -0.155), _p(s + 0.08, -0.155), y + 0.38, y + 0.54, _n, Color("e9d9a4") if ground else Color("5b3226"))
	if ground:
		_hit_box(a, e, -0.36, -0.12, y - 0.3, y + 0.95)


## Dãy A, B, C trường THCS theo ảnh sân chính: tường vàng, hành lang vòm thấp, lan can trắng, diềm mái cao kẻ chỉ đỏ nâu.
func _cs_block(b: Dictionary, level: float) -> void:
	var length := _frame_line(b.a, b.b, b.n)
	var dep := float(b.depth)
	var floors := int(b.floors)
	var main := b.has("mid")
	var wall := Color(str(SCHOOL.cs.wall))
	var inner := Color(str(SCHOOL.cs.inner))
	var col := Color(str(SCHOOL.cs.col))
	var line := Color(str(SCHOOL.cs.cap))
	var frame := Color("7d3322")
	var orange := Color("c4602f")
	const G := 2.4
	var y0 := level + PLINTH
	var top := y0 + floors * FH
	var N3 := _d3(_n)
	var cuts: Array = b.get("cols", [])
	if cuts.is_empty():
		var n := roundi((length - 0.5) / float(SCHOOL.cs.bay))
		for k in n + 1:
			cuts.append(lerpf(0.25, length - 0.25, float(k) / n))
	var bays := cuts.size() - 1
	_box("concrete", 0, length, -dep, 0.12, level - 3.0, y0, Color("b7ab98"), true)
	_panel("wall", _p(0, -dep), _p(length, -dep), y0, top, -_n, wall)
	_panel("wall", _p(0, -dep), _p(0, -G), y0, top, -_u, wall)
	_panel("wall", _p(length, -dep), _p(length, -G), y0, top, _u, wall)
	_panel("wall", _p(0, -G), _p(length, -G), y0, top, _n, inner)
	_box("brick", 0.0, length, -G, -G + 0.03, y0, y0 + 0.95, Color(str(SCHOOL.cs.brick))) # chân tường nâu đỏ
	_hit_box(0, length, -dep, -G, y0, y0 + 3.2)
	_quad("granite", _q(0, -G, y0 + 0.012), _q(length, -G, y0 + 0.012), _q(length, 0.1, y0 + 0.012), _q(0, 0.1, y0 + 0.012), Vector3.UP, Color("a99a88"))
	for f in range(1, floors + 1):
		var y := y0 + f * FH
		_box("wall", 0, length, -G, -0.42, y - 0.24, y, col, false, true)
		_box("wall", 0, length, -0.42, 0.10, y - 0.10, y + 0.03, line) # chỉ đỏ nâu chân lan can
	# Cột. Dãy A: tầng trệt vòm đôi nên cột trệt cách một; cột tầng trên chạy suốt hai tầng.
	var ground: Array = cuts
	if main:
		ground = []
		for k in cuts.size():
			var from_mid := k - bays / 2 if k > bays / 2 else bays / 2 + 1 - k # 1, 2, 3… tính từ gian giữa ra
			if from_mid % 2 == 0 or from_mid == 1:
				ground.append(cuts[k])
	var hw := 0.26 if main else 0.2
	for c: float in ground:
		var s := clampf(c, hw, length - hw)
		_box("wall", s - hw, s + hw, -0.5, 0.0, y0, y0 + FH - 0.1, col)
		_box("wall", s - hw - 0.04, s + hw + 0.04, -0.54, 0.04, y0, y0 + 0.95, Color(str(SCHOOL.cs.brick)))
		_box("trim", s - hw - 0.06, s + hw + 0.06, -0.56, 0.06, y0 + 2.36, y0 + 2.46, line)
		_hit_box(s - hw, s + hw, -0.54, 0.04, y0, y0 + 3.0)
	for i in cuts.size():
		var s := clampf(float(cuts[i]), hw, length - hw)
		_box("wall", s - hw, s + hw, -0.5, 0.06, y0 + FH + 0.03, top - 0.2, col)
		for f in range(1, floors):
			if f == floors - 1:
				_box("trim", s - hw - 0.05, s + hw + 0.05, -0.55, 0.11, y0 + f * FH + 2.62, y0 + f * FH + 2.72, line)
				_panel("trim", _p(s - 0.07, 0.065), _p(s + 0.07, 0.065), y0 + f * FH + 2.36, y0 + f * FH + 2.5, _n, line)
		if main and (i == bays / 2 - 4 or i == bays / 2 + 5): # hai trụ sơn cam mang băng chữ ở tầng hai
			_box("wall", s - hw - 0.02, s + hw + 0.02, 0.05, 0.08, y0 + FH + 0.05, y0 + 2 * FH - 0.02, orange)
			_stack(["THI", "ĐUA", "HỌC", "TỐT"] if i < bays / 2 else ["THI", "ĐUA", "DẠY", "TỐT"], _q(s, 0.1, y0 + FH + 2.9), N3, 0.3, 0.44, Color("ffe9a8"), 130.0)
	# Vòm và lan can từng gian.
	for f in floors:
		var y := y0 + f * FH
		var row: Array = ground if f == 0 else cuts
		for k in row.size() - 1:
			var a := float(row[k]) + hw
			var e := float(row[k + 1]) - hw
			var c := (a + e) * 0.5
			var centre := main and absf(c - float(b.mid)) < 1.0
			if main and f == 1: # tầng hai: ô thẳng, dải cam dưới lan can tầng ba
				_box("wall", a, e, -0.4, -0.06, y + 3.2, y + FH, orange if not centre else col, false, true)
			else:
				var wide := e - a > 4.0
				_segment(a, e, -0.42, -0.06, y + (2.46 if f == 0 else 2.72), 0.62 if wide else 0.46, y + FH - 0.05, col)
			if f > 0:
				_cs_parapet(a, e, y + 0.03, false)
			elif not _cs_open(b, k, row.size() - 1, centre):
				_cs_parapet(a, e, y, true)
	for f in floors: # cửa phía hành lang, cửa sổ mặt sau
		var y := y0 + f * FH
		for k in bays:
			var a := float(cuts[k])
			var bw := float(cuts[k + 1]) - a
			var c := _p(a + bw * 0.5, -G)
			if main and absf(a + bw * 0.5 - float(b.mid)) < 1.0:
				if f == 0: # sảnh giữa: lối vào tối
					_panel("trim", c + _n * 0.04 - _u * 1.75, c + _n * 0.04 + _u * 1.75, y0, y0 + 2.75, _n, Color("241d1b"))
				else:
					_panel("trim", c + _n * 0.04 - _u * 1.6, c + _n * 0.04 + _u * 1.6, y + 0.9, y + 2.9, _n, Color("54402f"))
			elif k % 2 == 0:
				_window(c, _u, _n, y + 0.95, 1.3 if main else 1.0, 1.5, 2, frame)
				if main: # hai cánh chớp mở
					for q: float in [-1.0, 1.0]:
						_panel("trim", c + _n * 0.05 + _u * q * 0.66, c + _n * 0.3 + _u * q * 1.08, y + 0.97, y + 2.43, _n, frame.lightened(0.08))
			else:
				_door(c, _u, _n, y + 0.02, 1.2 if main else 1.05, 2.5, frame)
		var back := maxi(2, roundi(length / 4.4))
		for k in back:
			var c := _p(length * (k + 0.5) / back, -dep)
			_window(c, _u, -_n, y + 0.95, 2.3, 1.6, 4, frame)
			_block("trim", c - _n * 0.25, _u, 2.7, 0.5, y + 2.72, y + 2.80, wall.lightened(0.15))
	# Lan can hai đầu hành lang.
	var o := _o
	var u := _u
	var n := _n
	for q: float in [0.0, 1.0]:
		_o = o + u * (length * q) - n * G
		_n = u * (1.0 if q > 0.5 else -1.0)
		_u = n
		for f in range(1, floors):
			_cs_parapet(0.02, G - 0.5, y0 + f * FH + 0.03, false)
		if not main:
			for f in floors:
				_segment(0.0, G - 0.5, -0.36, -0.06, y0 + f * FH + 2.6, 0.45, y0 + (f + 1) * FH - 0.05, col)
		else:
			_box("wall", 0.0, G - 0.5, -0.36, -0.06, top - 0.7, top, col)
	_o = o
	_u = u
	_n = n
	# Diềm mái: ô văng, tường chắn mái cao một mét kẻ ba chỉ, mái tôn hai dốc thấp phía trong.
	_box("wall", -0.6, length + 0.6, -dep - 0.5, 0.7, top - 0.02, top + 0.14, col.lightened(0.1), false, true)
	for e: Array in [[-0.6, length + 0.6, 0.44, 0.7], [-0.6, length + 0.6, -dep - 0.5, -dep - 0.3], [-0.6, -0.36, -dep - 0.5, 0.7], [length + 0.36, length + 0.6, -dep - 0.5, 0.7]]:
		_box("wall", e[0], e[1], e[2], e[3], top + 0.14, top + 0.92, wall)
	for h: Array in [[0.10, 0.17, 0.74], [0.44, 0.50, 0.75], [0.92, 1.00, 0.78]]:
		_box("wall", -0.6 - float(h[2]) + 0.7, length + 0.6 + float(h[2]) - 0.7, 0.4, h[2], top + float(h[0]), top + float(h[1]), line)
		for e: Array in [[-0.62 - float(h[2]) + 0.7, -0.5], [length + 0.5, length + 0.62 + float(h[2]) - 0.7]]:
			_box("wall", e[0], e[1], -dep - 0.5, 0.42, top + float(h[0]), top + float(h[1]), line)
	_ridge_roof("sheet", -0.3, length + 0.3, -dep - 0.25, 0.4, top + 0.3, 1.7 if main else 1.35, Color(str(b.roof).trim_prefix("#")), false, false, wall)
	if main:
		_cs_crest(float(b.mid), top, N3, wall, line)
		for k in 5: # kim thu sét
			_post(_p(length * (0.12 + 0.19 * k), -dep * 0.5), top + 1.9, top + 3.5, 0.035, Color("6b6f73"), "steel")
	_label(str(b.mark), _q(float(cuts[1]), 0.12, y0 + FH + 3.35), N3, 0.42, 0.4, Color("8a3a26"), 160.0, 10)


## Gian tầng trệt chừa lối ra sân (không xây lan can).
func _cs_open(b: Dictionary, k: int, count: int, centre: bool) -> bool:
	if b.id == "cs/A":
		return centre or k == 0 or k == count - 1 or absi(k * 2 - count + 1) == 2
	return k % 4 == (1 if b.id == "cs/B" else 3)


## Đầu hồi giữa dãy A: tường giật cấp, ô phù điêu cong, chữ DẠY TỐT - HỌC TỐT (ảnh).
func _cs_crest(m: float, top: float, N3: Vector3, wall: Color, line: Color) -> void:
	_box("wall", m - 5.6, m + 5.6, 0.36, 0.72, top + 0.9, top + 1.85, wall)
	_box("wall", m - 5.7, m + 5.7, 0.3, 0.8, top + 1.85, top + 1.95, line)
	for s: float in [-1.0, 1.0]:
		_box("wall", m + s * 4.15 - 1.2, m + s * 4.15 + 1.2, 0.7, 0.75, top + 1.18, top + 1.68, Color("e9dcc0"))
	const K := 10
	for k in K:
		var x0 := m - 2.6 + 5.2 * k / K
		var x1 := m - 2.6 + 5.2 * (k + 1) / K
		var h0 := top + 2.35 + 0.45 * sin(PI * k / K)
		var h1 := top + 2.35 + 0.45 * sin(PI * (k + 1) / K)
		for t: float in [0.36, 0.74]:
			_quad("plain", _q(x0, t, top + 1.9), _q(x1, t, top + 1.9), _q(x1, t, h1), _q(x0, t, h0), N3 * signf(t - 0.5), wall)
		_quad("plain", _q(x0, 0.3, h0 + 0.09), _q(x1, 0.3, h1 + 0.09), _q(x1, 0.84, h1 + 0.09), _q(x0, 0.84, h0 + 0.09), Vector3.UP, line)
		_quad("plain", _q(x0, 0.84, h0), _q(x1, 0.84, h1), _q(x1, 0.84, h1 + 0.09), _q(x0, 0.84, h0 + 0.09), N3, line)
		if k > 0 and k < K - 1: # ô phù điêu màu kem
			_quad("plain", _q(x0, 0.76, top + 1.5), _q(x1, 0.76, top + 1.5), _q(x1, 0.76, h1 - 0.16), _q(x0, 0.76, h0 - 0.16), N3, Color("e9dcc0"))
	for k in 7: # hoa văn nổi trên phù điêu
		var s := m - 1.5 + 0.5 * k
		_box("trim", s - 0.16, s + 0.16, 0.76, 0.79, top + 1.72 + 0.16 * (k % 2), top + 1.92 + 0.16 * (k % 2), Color("cbb58c"))
	_label("DẠY TỐT - HỌC TỐT", _q(m, 0.79, top + 0.70), N3, 0.62, 10.6, Color("a32a22"), 420.0, 10)
	# Băng chữ cam dưới lan can tầng ba.
	var y := top - FH - 0.62
	_box("plain", m - 5.3, m + 5.3, 0.1, 0.16, y, y + 0.66, Color("cf5a2a"))
	_label("CÁN BỘ, GIÁO VIÊN, NHÂN VIÊN VÀ HỌC SINH TRƯỜNG THCS THỊ TRẤN CÁT BÀ", _q(m, 0.18, y + 0.47), N3, 0.2, 10.2, Color("ffe9a8"), 130.0, 2)
	_label("QUYẾT TÂM HOÀN THÀNH TỐT NHIỆM VỤ NĂM HỌC", _q(m, 0.18, y + 0.18), N3, 0.2, 8.4, Color("ffe9a8"), 130.0, 2)


## Cầu nối hai tầng giữa dãy C và dãy A: hành lang hở hai phía, mái thấp hơn (ảnh: nhìn xuyên qua vòm thấy trời).
func _cs_link(b: Dictionary, k: Array, level: float) -> void:
	_frame_line(b.a, b.b, b.n)
	var s0 := float(k[0])
	var s1 := float(k[1])
	var g := float(k[2])
	var y0 := level + PLINTH
	var col := Color(str(SCHOOL.cs.col))
	var line := Color(str(SCHOOL.cs.cap))
	_box("concrete", s0, s1, -g, 0.12, level - 1.2, y0, Color("b7ab98"), true)
	for f in range(1, 3):
		_box("wall", s0, s1, -g, 0.0, y0 + f * FH - 0.24, y0 + f * FH, col, false, true)
		_box("wall", s0, s1, -0.2, 0.1, y0 + f * FH - 0.10, y0 + f * FH + 0.03, line)
	_box("wall", s0 + 0.1, s1 - 0.65, -g - 0.35, 0.4, y0 + 2 * FH, y0 + 2 * FH + 0.3, col, false, true)
	_box("wall", s0 + 0.1, s1 - 0.65, 0.36, 0.46, y0 + 2 * FH + 0.22, y0 + 2 * FH + 0.32, line)
	for i in 4:
		var s := lerpf(s0 + 0.35, s1 - 0.25, i / 3.0)
		for t: float in [-0.5, -g]:
			_box("wall", s - 0.2, s + 0.2, t, t + 0.45, y0, y0 + 2 * FH, col)
			_hit_box(s - 0.2, s + 0.2, t, t + 0.45, y0, y0 + 3.0)
		if i < 3:
			var e := lerpf(s0 + 0.35, s1 - 0.25, (i + 1) / 3.0) - 0.2
			for f in 2:
				var y := y0 + f * FH
				_segment(s + 0.2, e, -0.42, -0.06, y + 2.5, 0.45, y + FH - 0.05, col)
				_segment(s + 0.2, e, -g + 0.02, -g + 0.36, y + 2.5, 0.45, y + FH - 0.05, col)
				if f == 1:
					_cs_parapet(s + 0.2, e, y + 0.03, false)
					_box("wall", s + 0.2, e, -g + 0.1, -g + 0.26, y, y + 0.9, Color("ebe7da"))


## Sân chính: gạch xám, lối hồng từ sân khấu, khoảng nhựa kẻ vạch xếp hàng, sân khấu mái tôn, cột cờ, các bồn cây (ảnh).
func _cs_yard(d: Dictionary, y: float) -> void:
	_frame(d)
	var m := float(d.blocks[0].mid)
	var N3 := _d3(_n)
	_flat("concrete", _rect(9.0, 50.4, 25.3, 36.0), y + 0.07, Color("5f625c"))
	_flat("paver", _rect(9.0, 50.4, 4.6, 25.3), y + 0.07, Color("aeaaa0"))
	_flat("paver", _rect(0.8, 55.0, 0.2, 4.6), y + 0.068, Color("aeaaa0"))
	_flat("paver", _rect(m - 2.0, m + 2.0, 9.6, 25.3), y + 0.085, Color("b98b7a"))
	_flat("concrete", _rect(m - 2.0, m + 2.0, 36.0, 44.0), y + 0.07, Color("b08c7e"))
	for r in 9: # vạch xếp hàng: thấy ba hàng đầu trên ảnh, các hàng sau kẻ tiếp theo cùng bước
		for k in 34:
			var s := 11.0 + 1.14 * k + 0.31 * (r % 3)
			_flat("trim", _rect(s, s + 0.62, 25.8 + 0.74 * r, 25.87 + 0.74 * r), y + 0.085, Color("dcdcd2"), false)
	# Sân khấu.
	var g: Array = d.stage
	var s0 := float(g[0])
	var s1 := float(g[1])
	var t0 := float(g[2])
	var t1 := float(g[3])
	_box("brick", s0, s1, t0, t1, y - 0.2, y + 0.48, Color("a8493a"), true)
	_box("brick", s0, s1, t1, t1 + 0.4, y - 0.2, y + 0.26, Color("b0574a"), true)
	_box("brick", s0 + 3.0, s1 - 3.0, t0 - 0.4, t0, y - 0.2, y + 0.26, Color("b0574a"), true)
	_flat("granite", _rect(s0, s1, t0, t1), y + 0.49, Color("b96358"), true)
	var eave := y + 3.4
	var ridge := y + 4.15
	var mid := (s0 + s1) * 0.5
	var blue := Color("7f95ad")
	for s: float in [-1.0, 1.0]:
		var e := mid + s * (mid - s0 + 0.3)
		_quad("sheet", _q(e, t0 - 0.4, eave), _q(e, t1 + 0.35, eave), _q(mid, t1 + 0.35, ridge), _q(mid, t0 - 0.4, ridge), (_d3(_u) * s * 0.13 + Vector3.UP).normalized(), blue)
		var pole := mid + s * (mid - s0 - 0.12)
		for t: float in [t0 + 0.15, (t0 + t1) * 0.5, t1 - 0.15]:
			_box("steel", pole - 0.05, pole + 0.05, t - 0.05, t + 0.05, y + 0.4, eave + 0.02, Color("8d9296"))
			_hit_box(pole - 0.08, pole + 0.08, t - 0.08, t + 0.08, y, y + 2.6)
		var c := mid + s * (mid - s0 - 0.45)
		_box("plain", c - 0.5, c + 0.5, t1 - 0.06, t1 - 0.02, y + 0.5, eave - 0.02, Color("c0202a"))
		_stack(["DẠY", "THẬT", "TỐT"] if s * (1.0 if _reads_right(N3) else -1.0) < 0.0 else ["HỌC", "THẬT", "TỐT"], _q(c, t1, y + 2.85), N3, 0.42, 0.86, Color("f2c14a"), 150.0)
	_tri("sheet", _q(s0 - 0.3, t1 + 0.35, eave), _q(s1 + 0.3, t1 + 0.35, eave), _q(mid, t1 + 0.35, ridge), N3, blue)
	_box("steel", s0 - 0.3, s1 + 0.3, t1 + 0.3, t1 + 0.38, eave - 0.1, eave + 0.02, Color("8d9296"))
	_flag(_p(d.mast[0], d.mast[1]), y, 9.7, _u, 1.7, Color("d3221d"), true)
	_post(_p(d.mast[0], d.mast[1]), y + 9.6, y + 11.3, 0.05, Color("d9dad6"), "steel")
	_block("granite", _p(d.mast[0], d.mast[1]), _u, 1.0, 1.0, y - 0.1, y + 0.5, Color("b9b2a4"), true)
	# Bồn cây: thành bê tông thấp ở góc sân, bồn trước dãy A, dải hoa viền gạch lượn sóng dọc dãy B, C.
	var grass := Color("567a2e")
	for ring: Array in d.corner_beds:
		_kerb_bed(ring, y, 0.36, Color("a9a69d"), grass)
	for e: Array in d.front_beds:
		_kerb_bed([[e[0], e[2]], [e[1], e[2]], [e[1], e[3]], [e[0], e[3]]], y, 0.3, Color("b3aea2"), grass)
	for i in [1, 2]:
		var b: Dictionary = d.blocks[i]
		_frame_line(b.a, b.b, b.n)
		for e: Array in CS_STRIPS[i - 1]:
			_kerb_bed([[e[0], 0.55], [e[1], 0.55], [e[1], 4.3], [e[0], 4.3]], y, 0.2, Color("c3bba8"), grass)
			var n := int((float(e[1]) - float(e[0])) / 0.42)
			for k in n:
				var s := lerpf(e[0], e[1], (k + 0.5) / n)
				_panel("thin", _p(s - 0.2, 4.24), _p(s + 0.2, 4.24), y + 0.2, y + 0.42 + 0.05 * (k % 2), _n, Color("e8e6dd"))
	_frame(d)
	for q: Array in d.pits: # hố cây vuông
		_box("concrete", float(q[0]) - 0.75, float(q[0]) + 0.75, float(q[1]) - 0.95, float(q[1]) + 0.95, y - 0.1, y + 0.2, Color("c2bba9"), true)
		_flat("soil", _rect(float(q[0]) - 0.6, float(q[0]) + 0.6, float(q[1]) - 0.8, float(q[1]) + 0.8), y + 0.21, Color("5b5a33"), false)
	_pot(_p(d.pot[0], d.pot[1]), y + 0.07)
	for q: Array in d.topiary:
		_post(_p(q[0], q[1]), y + 0.2, y + 2.2, 0.11, Color("5b4532"))
	for s: float in [20.6, 40.6]: # ghế gạch đỏ trước bồn
		_block("brick", _p(s, 5.2), _u, 1.5, 0.45, y, y + 0.45, Color("a5432f"), true)
	_trunk_hits_near(_p(m, 16.0), 34.0, y)


## Bồn cây thành bê tông theo vòng [s, t].
func _kerb_bed(ring: Array, y: float, h: float, col: Color, soil: Color) -> void:
	var out := PackedVector2Array()
	for q in ring:
		out.append(_p(q[0], q[1]))
	var inner: PackedVector2Array = Geometry2D.offset_polygon(out, -0.17)[0]
	for i in out.size():
		var a := out[i]
		var b := out[(i + 1) % out.size()]
		var n := _outward(out, a, b)
		_panel("concrete", a, b, y - 0.2, y + h, n, col)
		_block("concrete", (a + b) * 0.5 - n * 0.085, (b - a).normalized(), a.distance_to(b), 0.17, y + h - 0.05, y + h, col.lightened(0.08))
		_wall_hit(_v(a, y - 0.2), _v(b, y - 0.2), 0.2 + maxf(h, 0.45))
	_flat("soil", inner, y + h - 0.06, soil, false)


## Chậu sành lớn trồng hoa giấy.
func _pot(p: Vector2, y: float) -> void:
	const K := 14
	var prof := [[0.36, 0.0], [0.5, 0.26], [0.58, 0.5], [0.62, 0.52], [0.62, 0.6]]
	for k in K:
		var u := Vector2.from_angle(TAU * k / K)
		var v := Vector2.from_angle(TAU * (k + 1) / K)
		for i in prof.size() - 1:
			var r0: float = prof[i][0]
			var r1: float = prof[i + 1][0]
			_quad("granite", _v(p + u * r0, y + float(prof[i][1])), _v(p + v * r0, y + float(prof[i][1])), _v(p + v * r1, y + float(prof[i + 1][1])), _v(p + u * r1, y + float(prof[i + 1][1])), _d3((u + v).normalized()), Color("5a4a40"))
		_tri("soil", _v(p, y + 0.55), _v(p + u * 0.6, y + 0.55), _v(p + v * 0.6, y + 0.55), Vector3.UP, Color("4a3b2a"))
		_wall_hit(_v(p + u * 0.6, y), _v(p + v * 0.6, y), 0.7)
	_post(p, y + 0.5, y + 1.9, 0.06, Color("5b4532"))


# ---------- Trường Tiểu học Nguyễn Văn Trỗi ----------

func _school_nv() -> void:
	var d: Dictionary = data.nv
	var y := float(d.level)
	var lo := float(d.low)
	for b in d.blocks:
		b = b.duplicate()
		b.arch = {"nv/C": 0, "nv/A": 1}.get(b.id, -1)
		b.erase("mark")
		_school_block(b, lo if b.get("low", false) else y)
	_frame(d)
	# Sân trên lát xám; sân dưới gạch đỏ có vạch sân chơi (ảnh flycam 11/2022 người dùng gửi).
	var grey := Color(str(SCHOOL.nv.pave))
	var st: Array = d.stairs
	var edge := float(d.yard[3])
	var mid := (float(st[0]) + float(st[1])) * 0.5
	_box("concrete", 0.0, 55.95, float(d.yard[2]), edge, lo - 0.6, y + 0.05, Color("cfc3a6"), true)
	_flat("paver", _rect(10.3, mid - 2.4, 10.2, edge), y + 0.055, grey)
	_flat("paver", _rect(mid + 2.4, 46.1, 10.2, edge), y + 0.055, grey)
	_flat("paver", _rect(mid - 2.4, mid + 2.4, 10.2, edge), y + 0.055, Color("aea19a"))
	_flat("brick", _rect(24.4, 56.4, edge, 82.6), lo + 0.05, Color("b7694c"))
	_flat("brick", _rect(49.4, 68.8, 74.6, 82.6), lo + 0.052, Color("b7694c"))
	for e: Array in [[33.0, 46.0, 66.4, 66.46], [33.0, 46.0, 72.4, 72.46], [33.0, 33.06, 66.4, 72.46], [45.94, 46.0, 66.4, 72.46], [39.47, 39.53, 66.4, 72.46]]:
		_flat("trim", _rect(e[0], e[1], e[2], e[3]), lo + 0.06, Color("e8e4da"), false)
	# Tường chắn: gờ kem, băng đỏ, bảng ảnh, ba bậc ngồi; bậc giữa hai nhánh kẹp đường dốc.
	var rise := y - lo
	var N3 := _face()
	for e: Array in [[0.0, float(st[0])], [float(st[1]), 55.95]]:
		_box("wall", e[0], e[1], edge, edge + 0.3, lo - 0.6, y + 0.32, Color("efe4c4"), true)
		_box("wall", e[0], e[1], edge - 0.05, edge + 0.4, y + 0.32, y + 0.44, Color("f7f1df"))
		_box("plain", float(e[0]) + 0.4, float(e[1]) - 0.4, edge + 0.3, edge + 0.36, y - 0.36, y + 0.26, Color("b3222c"))
		if float(e[0]) > 1.0:
			for k in 3:
				_box("concrete", float(e[0]) + 0.5, 50.0, edge + 0.3, edge + 0.3 + 0.42 * (3 - k), lo - 0.2, lo + 0.3 * (k + 1), Color("cdc2a8"), true)
	for s: float in [float(st[0]) - 0.24, float(st[1]) + 0.24]: # trụ đầu tường có chóp
		_box("wall", s - 0.26, s + 0.26, edge - 0.1, edge + 0.46, lo, y + 0.86, Color("f1e6c6"), true)
		_hip("wall", _p(s, edge + 0.18), _u, 0.74, 0.74, y + 0.86, 0.26, Color("d8b778"))
	var c1 := (float(st[1]) + 50.0) * 0.5
	_label("QUYẾT TÂM THỰC HIỆN THẮNG LỢI NHIỆM VỤ NĂM HỌC", _q(c1, edge + 0.38, y - 0.05), N3, 0.42, 17.0, Color("ffd34d"), 160.0, 5)
	_label("CHÀO MỪNG NGÀY NHÀ GIÁO VIỆT NAM 20/11", _q(12.0, edge + 0.38, y - 0.05), N3, 0.42, 17.0, Color("ffd34d"), 160.0, 5)
	_box("plain", float(st[1]) + 0.9, 49.6, edge + 0.3, edge + 0.34, lo + 0.95, y - 0.36, Color("a9d3e3"))
	_label("TRUYỀN THỐNG TRƯỜNG TIỂU HỌC NGUYỄN VĂN TRỖI", _q(c1, edge + 0.36, y - 0.5), N3, 0.2, 15.0, Color("b3222c"), 80.0, 2)
	for k in 8: # khung ảnh truyền thống: mảng màu, không có ảnh thật
		var s := c1 - 7.9 + 2.0 * k
		_box("trim", s + 0.08, s + 1.72, edge + 0.34, edge + 0.365, lo + 1.0, y - 0.66, Color(["cfe3ef", "f1dfb4", "c7dfb9", "f0c9bd"][k % 4]))
		_box("trim", s + 0.2, s + 1.6, edge + 0.365, edge + 0.37, lo + 1.06, lo + 1.3, Color(["7a8f5a", "b3483c", "5b7fa3", "8a6a4a"][k % 4]))
	const STEPS := 16
	const RUN := 0.36
	for k in STEPS:
		var t1 := edge + (STEPS - k) * RUN
		var yy := lo + rise * (k + 1) / STEPS + 0.05
		var wide := 0.9 * float(STEPS - k) / STEPS # hai mép ngoài loe dần xuống dưới
		_box("concrete", float(st[0]) - wide, mid - 0.6, edge - 0.05, t1, lo - 0.3, yy, Color("a3968d").lightened(0.07 * (k % 2)), true)
		_box("concrete", mid + 0.6, float(st[1]) + wide, edge - 0.05, t1, lo - 0.3, yy, Color("a3968d").lightened(0.07 * (k % 2)), true)
	var foot := edge + STEPS * RUN + 0.1
	_quad("concrete", _q(mid - 0.62, edge - 0.02, y + 0.07), _q(mid + 0.62, edge - 0.02, y + 0.07), _q(mid + 0.62, foot, lo + 0.06), _q(mid - 0.62, foot, lo + 0.06), Vector3.UP, Color("b5aea4"))
	_solid(_q(mid - 0.62, edge - 0.02, y + 0.07), _q(mid + 0.62, edge - 0.02, y + 0.07), _q(mid + 0.62, foot, lo + 0.06), _q(mid - 0.62, foot, lo + 0.06))
	for q: float in [-1.0, 1.0]: # tường lan can xoải theo bậc
		var a := mid + q * (float(st[1]) - mid + 0.12)
		var b := a + q * 0.9
		for off: float in [0.0, 0.22]:
			_quad("plain", _q(a + q * off, edge, y + 0.4), _q(b + q * off, foot, lo + 0.5), _q(b + q * off, foot, lo - 0.2), _q(a + q * off, edge, lo - 0.2), _d3(_u) * (1.0 if off > 0.1 else -1.0) * q, Color("c9a79a"))
		_quad("plain", _q(a, edge, y + 0.4), _q(a + q * 0.22, edge, y + 0.4), _q(b + q * 0.22, foot, lo + 0.5), _q(b, foot, lo + 0.5), Vector3.UP, Color("d6b7aa"))
		_quad("plain", _q(b, foot, lo - 0.2), _q(b + q * 0.22, foot, lo - 0.2), _q(b + q * 0.22, foot, lo + 0.5), _q(b, foot, lo + 0.5), N3, Color("c9a79a"))
		_wall_hit(_q(a, edge, lo), _q(b, foot, lo), 1.2)
	# Mái vòm xanh trên bệ sân khấu trước dãy sau; diềm đỏ cong theo mái, hai trụ quấn băng đỏ (ảnh).
	var cv: Array = d.canopy
	for k in 3:
		_box("granite", float(cv[0]) + 0.6 - 0.35 * (2 - k), float(cv[1]) - 0.6 + 0.35 * (2 - k), 10.2, float(cv[3]) - 1.0 + 0.36 * (2 - k), y - 0.2, y + 0.05 + 0.15 * (k + 1), Color("aaa59d").lightened(0.06 * k), true)
	_arched_canopy(float(cv[0]), float(cv[1]), float(cv[2]), float(cv[3]), y, Color("3f74b8"))
	var ct := float(cv[3]) + 0.03
	for k in 12:
		var at := func(j: int) -> Vector3:
			var x := j / 12.0
			return _q(lerpf(cv[0], cv[1], x), ct, y + 3.66 + 1.25 * sin(PI * x))
		var a: Vector3 = at.call(k)
		var b: Vector3 = at.call(k + 1)
		_quad("plain", a, b, b - Vector3.UP * (0.62 + 0.28 * sin(PI * (k + 1) / 12.0)), a - Vector3.UP * (0.62 + 0.28 * sin(PI * k / 12.0)), N3, Color("b3222c"))
	_label("MỖI NGÀY ĐẾN TRƯỜNG LÀ MỘT NGÀY VUI", _q((float(cv[0]) + float(cv[1])) * 0.5, ct + 0.04, y + 4.42), N3, 0.44, 8.6, Color("ffd34d"), 200.0, 5)
	for s: float in [float(cv[0]) + 0.15, float(cv[1]) - 0.15]:
		_box("plain", s - 0.36, s + 0.36, ct - 0.02, ct + 0.05, y + 0.05, y + 3.2, Color("c3262c"))
		_stack(["HỌC", "TẬP", "TỐT"] if s < mid else ["DẠY", "THẬT", "TỐT"], _q(s, ct + 0.08, y + 2.6), N3, 0.26, 0.56, Color("ffd34d"), 90.0)
	# Hai bồn cây gạch đỏ dưới cây cổ thụ, bồn tròn dọc hai cánh, hàng rào cây chân nhà.
	for b in d.beds:
		_bed(b, y + 0.05, Color("9a4a38"))
	for k in d.planters.size():
		_planter(_p(d.planters[k][0], d.planters[k][1]), 1.15, y + 0.05, Color("9a4a38"))
	for e: Array in NV_HEDGES:
		_bed([[e[0], e[2]], [e[1], e[2]], [e[1], e[3]], [e[0], e[3]]], y + 0.05, Color("9a4a38"))
	_trunk_hits_near(_p(28.0, 40.0), 30.0, y)
	for k in 7: # ghế đá dọc hai cánh
		for s: float in [12.3, 44.1]:
			if s < 20.0 or k < 6:
				_bench(_p(s, 15.0 + 6.4 * k), _n, y + 0.05)
	for q: Array in d.parasols:
		_mushroom(_p(q[0], q[1]), y + 0.055, Color(str(q[2])))
	for k in 8: # cờ phướn nhỏ dọc gờ tường chắn
		var s := [3.0, 9.0, 15.0, 21.5, 34.5, 38.0, 42.5, 47.0][k] as float
		_flag(_p(s, edge + 0.1), y + 0.4, 1.7, _u, 0.42, Color("cc2f24"))
	for s: float in [18.5, 38.2]: # cột đèn sân
		_post(_p(s, 57.6), y, y + 6.0, 0.12, Color("a9b0b5"), "steel")
		_box("steel", s - 0.45, s + 0.45, 57.45, 57.75, y + 5.95, y + 6.07, Color("a9b0b5"))
	# Chậu cây tạo hình cạnh chân bậc.
	for q: Array in [[float(st[1]) + 1.9, edge + 4.6], [float(st[0]) - 1.9, edge + 5.2]]:
		_block("brick", _p(q[0], q[1]), _u, 0.95, 0.95, lo, lo + 0.62, Color("7d4a3a"), true)
	_pool(d, lo)
	_front_nv(d, lo)
	var gate: Array = d.gate
	var up := y + 0.06
	walk_paths.append(["TH Nguyễn Văn Trỗi: cổng, sân dưới, bậc giữa, sân trên, sân khấu, hành lang", PackedVector3Array([_q(gate[0], 85.0, lo + 0.05), _q(gate[0], 78.0, lo + 0.05), _q(mid + 1.6, foot + 0.8, lo + 0.05), _q(mid + 1.6, edge + STEPS * RUN, lo + 0.05), _q(mid + 1.6, edge - 0.2, up), _q(mid, 40.0, up), _q(38.0, 21.0, up), _q(_open_bay(d.blocks[0], 36.5), 12.0, up), _q(_open_bay(d.blocks[0], 36.5), 8.8, y + PLINTH), _q(_open_bay(d.blocks[0], 15.5), 8.8, y + PLINTH), _q(_open_bay(d.blocks[0], 15.5), 14.0, up)])])
	walk_paths.append(["TH Nguyễn Văn Trỗi: đường dốc giữa hai nhánh bậc", PackedVector3Array([_q(mid, foot + 1.5, lo + 0.05), _q(mid, foot, lo + 0.06), _q(mid, edge, y + 0.07), _q(mid, edge - 4.0, up)])])


## Tâm khoang hành lang (dãy sau) không có con tiện, gần vị trí s nhất.
func _open_bay(b: Dictionary, s: float) -> float:
	var s0 := float(b.open[0])
	var s1 := float(b.open[1])
	var n := maxi(2, roundi((s1 - s0) / float(SCHOOL.nv.bay)))
	var best := s0
	for k in range(1, n, 3):
		var c := lerpf(s0, s1, (k + 0.5) / n)
		if absf(c - s) < absf(best - s):
			best = c
	return best


## Bồn cây gạch đỏ theo vòng [s, t]: thành 0,42 m, đất phủ cỏ lạc.
func _bed(ring: Array, y: float, col: Color) -> void:
	var out := PackedVector2Array()
	for q in ring:
		out.append(_p(q[0], q[1]))
	var inner: PackedVector2Array = Geometry2D.offset_polygon(out, -0.16)[0]
	var c := Vector2.ZERO
	for p in out:
		c += p / out.size()
	for i in out.size():
		var a := out[i]
		var b := out[(i + 1) % out.size()]
		var n := _outward(out, a, b)
		_panel("brick", a, b, y - 0.2, y + 0.4, n, col)
		_block("wall", (a + b) * 0.5 - n * 0.08, (b - a).normalized(), a.distance_to(b), 0.17, y + 0.36, y + 0.42, Color("b0604a"))
		_wall_hit(_v(a, y - 0.2), _v(b, y - 0.2), 0.62)
	_flat("soil", inner, y + 0.37, Color("4c6f2c"), false)


## Bàn tròn có dù bê tông hình nấm và ba ghế (ảnh).
func _mushroom(p: Vector2, y: float, col: Color) -> void:
	const K := 16
	_post(p, y, y + 2.45, 0.14, Color("5a3a34"), "steel")
	for k in K:
		var u := Vector2.from_angle(TAU * k / K)
		var v := Vector2.from_angle(TAU * (k + 1) / K)
		var n := (_d3((u + v).normalized()) * -0.18 + Vector3.UP).normalized() # tán nấm hơi lõm
		_quad("plain", _v(p + u * 0.1, y + 2.4), _v(p + v * 0.1, y + 2.4), _v(p + v * 1.0, y + 2.62), _v(p + u * 1.0, y + 2.62), n, col)
		_panel("plain", p + u * 1.0, p + v * 1.0, y + 2.52, y + 2.62, (u + v).normalized(), col.lightened(0.25))
		_quad("granite", _v(p, y + 0.76), _v(p + u * 0.55, y + 0.76), _v(p + v * 0.55, y + 0.76), _v(p, y + 0.76), Vector3.UP, Color("b9b4aa"))
		_panel("granite", p + u * 0.55, p + v * 0.55, y + 0.68, y + 0.76, (u + v).normalized(), Color("a8a399"))
	_block("granite", p, Vector2.RIGHT, 0.3, 0.3, y, y + 0.7, Color("a8a399"), true)
	for k in 3:
		var u := Vector2.from_angle(TAU * k / 3.0 + 0.4)
		_block("granite", p + u * 0.85, u.orthogonal(), 0.8, 0.3, y + 0.38, y + 0.46, Color("b9b4aa"), true)
		_block("granite", p + u * 1.04, u.orthogonal(), 0.8, 0.07, y + 0.46, y + 0.82, Color("b9b4aa"))
		_block("granite", p + u * 0.85, u.orthogonal(), 0.55, 0.2, y, y + 0.38, Color("a09b92"))


## Chữ xếp dọc từng từ, từ trên xuống.
func _stack(words: Array, top: Vector3, out: Vector3, height: float, width: float, col: Color, vis: float) -> void:
	for k in words.size():
		_label(words[k], top - Vector3.UP * height * 1.55 * k, out, height, width, col, vis, 3)


func _arched_canopy(s0: float, s1: float, t0: float, t1: float, y: float, col: Color) -> void:
	const K := 10
	var at := func(k: float) -> Array:
		var x := k / K
		return [lerpf(s0, s1, x), y + 3.7 + 1.25 * sin(PI * x)]
	for k in K:
		var a: Array = at.call(float(k))
		var b: Array = at.call(float(k + 1))
		var nn := (_d3(_u) * (float(a[1]) - float(b[1])) + Vector3.UP * (float(b[0]) - float(a[0]))).normalized()
		_quad("sheet", _q(a[0], t0, a[1]), _q(b[0], t0, b[1]), _q(b[0], t1, b[1]), _q(a[0], t1, a[1]), nn, col)
		for t: float in [t0 + 0.2, t1 - 0.2]:
			_strut(_q(a[0], t, float(a[1]) - 0.08), _q(b[0], t, float(b[1]) - 0.08), 0.08, Color("7f98a8"))
			_strut(_q(a[0], t, y + 3.62), _q(b[0], t, y + 3.62), 0.06, Color("7f98a8"))
	for s: float in [s0 + 0.15, s1 - 0.15]:
		for t: float in [t0 + 0.2, t1 - 0.2]:
			_box("steel", s - 0.07, s + 0.07, t - 0.07, t + 0.07, y, y + 3.75, Color("7f98a8"))
			_hit_box(s - 0.1, s + 0.1, t - 0.1, t + 0.1, y, y + 2.4)


## Bể bơi có lưới che nắng xanh (Esri; ảnh 2022: nước xanh, vạch làn, sàn xám, nhà kỹ thuật thấp cạnh bể).
func _pool(d: Dictionary, lo: float) -> void:
	var p: Array = d.pool
	var k: Array = d.deck
	const RIM := 0.45
	for e: Array in [[k[0], p[0], k[2], k[3]], [p[1], k[1], k[2], k[3]], [p[0], p[1], k[2], p[2]], [p[0], p[1], p[3], k[3]]]:
		_box("granite", e[0], e[1], e[2], e[3], lo - 1.6, lo + RIM, Color("b9b5ac"), true)
	_flat("pool", _rect(p[0], p[1], p[2], p[3]), lo + RIM - 0.16, Color.WHITE, false)
	_hit_box(p[0], p[1], p[2], p[3], lo - 1.0, lo + RIM - 0.5)
	for i in range(1, 6):
		var s := lerpf(p[0], p[1], i / 6.0)
		_box("trim", s - 0.09, s + 0.09, float(p[2]) + 0.8, float(p[3]) - 0.8, lo + RIM - 0.17, lo + RIM - 0.145, Color("1f5fae"))
	var h := lo + RIM + 3.1
	const M := 6
	for i in M: # lưới võng nhẹ giữa các cọc
		for j in M:
			var at := func(a: int, b: int) -> Vector3:
				var x := float(a) / M
				var z := float(b) / M
				return _q(lerpf(float(p[0]) - 0.6, float(p[1]) + 0.6, x), lerpf(float(p[2]) - 0.6, float(p[3]) + 0.6, z), h - 0.55 * sin(PI * x) * sin(PI * z))
			_quad("net", at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1), Vector3.UP, Color.WHITE)
	for s: float in [float(p[0]) - 0.7, float(p[1]) + 0.7]:
		for t: float in [float(p[2]) - 0.7, float(p[3]) + 0.7]:
			_box("steel", s - 0.05, s + 0.05, t - 0.05, t + 0.05, lo + RIM, h + 0.05, Color("9aa0a4"))
	_fence(PackedVector2Array([_p(k[1], k[2]), _p(k[1], k[3])]), lo, Color("efe4c4"), Color("3a3d40"), 1.7)
	# Nhà phụ mái bằng cạnh bể, tường phía bể sơn tranh xanh, bồn inox trên mái (ảnh).
	var x: Array = d.annex
	_box("wall", x[0], x[1], x[2], x[3], lo - 0.6, lo + 3.0, Color("ece6d4"), true)
	_box("concrete", float(x[0]) - 0.1, float(x[1]) + 0.55, float(x[2]) - 0.1, float(x[3]) + 0.1, lo + 3.0, lo + 3.18, Color("d6d4cd"), false, true)
	_box("plain", x[1], float(x[1]) + 0.03, float(x[2]) + 1.0, float(x[3]) - 4.4, lo + 0.9, lo + 2.5, Color("7fc0cf"))
	for q in 4:
		var t := float(x[2]) + 2.6 + 3.4 * q
		_box("trim", float(x[1]) + 0.03, float(x[1]) + 0.05, t - 1.1, t + 1.1, lo + 1.15, lo + 2.25, Color(["dff0f2", "4d97b5", "e9e2b8", "5aa7a0"][q]))
	_door(_p(x[1], float(x[3]) - 2.4), _n, _u, lo + RIM, 1.0, 2.1)
	_tank(_p(2.4, 65.0), lo + 3.18, 0.55, 1.5, Color("b9bec2"))


func _front_nv(d: Dictionary, lo: float) -> void:
	var gate: Array = d.gate
	var gs := float(gate[0])
	var gt := float(gate[1])
	var red := Color("8e2f2b")
	_gate(_p(gs, gt), _u, _n, lo, 4.4, "TRƯỜNG TIỂU HỌC NGUYỄN VĂN TRỖI", "ĐỊA CHỈ: TỔ DÂN PHỐ 3 - THỊ TRẤN CÁT BÀ", red, Color("1f5fb4"), Color("ffd34d"), Color("b4553c"), "granite", 3.0, 2.2, 0.12)
	_box("concrete", gs - 2.2, gs + 2.2, gt - 0.6, gt + 0.3, lo - 1.4, lo + 0.045, Color("b2a797"), true)
	var road := _ground(_q(gs, gt + 2.6, lo)) + 0.03 # dốc ngắn từ cổng xuống mép đường
	_quad("concrete", _q(gs - 2.2, gt + 0.3, lo + 0.045), _q(gs + 2.2, gt + 0.3, lo + 0.045), _q(gs + 2.2, gt + 2.2, road), _q(gs - 2.2, gt + 2.2, road), Vector3.UP, Color("b2a797"))
	_solid(_q(gs - 2.2, gt + 0.3, lo + 0.045), _q(gs + 2.2, gt + 0.3, lo + 0.045), _q(gs + 2.2, gt + 2.2, road), _q(gs - 2.2, gt + 2.2, road))
	for s: float in [-2.2, 2.2]:
		_tri("concrete", _q(gs + s, gt + 0.3, lo + 0.045), _q(gs + s, gt + 0.3, road), _q(gs + s, gt + 2.2, road), _d3(_u) * signf(s), Color("a49a8b"))
	for s: float in [-1.0, 1.0]: # băng đỏ dọc hai trụ, chữ xếp từng từ (đọc được trên ảnh)
		var c := gs + s * 2.6
		_box("plain", c - 0.31, c + 0.31, gt + 0.41, gt + 0.45, lo + 0.55, lo + 3.1, Color("c3262c"))
		_stack(["MỖI", "NGÀY", "ĐẾN", "TRƯỜNG", "LÀ MỘT", "NGÀY", "VUI"], _q(c, gt + 0.47, lo + 2.8), _d3(_n), 0.2, 0.52, Color("ffd34d"), 80.0)
	var blue := Color("3f7fae")
	for s: float in [-1.0, 1.0]:
		_box("granite", gs + s * 2.6 - 0.75, gs + s * 2.6 + 0.75, gt - 0.16, gt + 0.16, lo + 3.55, lo + 3.95, red) # dầm ló ra hai bên trụ
		var h := _p(gs + s * 2.16, gt - 0.3)
		var inn := (-_n + _u * -s * 0.2).normalized()
		_block("trim", h + inn * 1.05, inn, 2.1, 0.05, lo + 0.08, lo + 0.86, blue) # ô tôn dưới, song trên
		for yy: float in [0.86, 1.5, 2.36]:
			_block("steel", h + inn * 1.05, inn, 2.1, 0.06, lo + yy, lo + yy + 0.07, blue)
		for k in 15:
			_block("steel", h + inn * (0.03 + 0.146 * k), inn, 0.035, 0.035, lo + 0.86, lo + 2.5, blue)
		_wall_hit(_v(h, lo), _v(h + inn * 2.1, lo), 2.4)
	# Dải cây thấp trước rào, bậc xuống đường ở cổng phụ (ảnh).
	_box("concrete", gs + 5.1, gs + 11.0, 82.75, 83.95, lo - 1.2, lo - 0.18, Color("9d978a"), true)
	_flat("soil", _rect(gs + 5.2, gs + 10.9, 82.85, 83.85), lo - 0.17, Color("4f7a35"), false)
	for k in 2:
		_box("concrete", gs + 2.95, gs + 4.9, gt + 0.3, gt + 1.0 + 0.36 * k, lo - 1.2, lo - 0.02 - 0.17 * k, Color("aaa496"), true)
	for k in 5: # cờ màu trên cổng phụ và cạnh trụ
		_flag(_p(gs + [4.5, 3.3, -3.6, -5.0, -6.4][k], gt - 0.1), lo + (2.95 if k < 2 else 1.6), 1.5, _u, 0.42, Color(["cc2f24", "e9c62f", "4fa3c9", "d77fae", "cc2f24"][k]))
	# Cổng phụ một cánh cạnh cổng chính.
	_box("granite", gs + 4.2, gs + 4.8, gt - 0.3, gt + 0.3, lo - 0.6, lo + 2.7, red, true)
	_box("wall", gs + 2.9, gs + 5.0, gt - 0.32, gt + 0.32, lo + 2.7, lo + 2.95, red)
	for k in 7:
		_box("steel", gs + 3.1 + 0.16 * k, gs + 3.14 + 0.16 * k, gt - 0.02, gt + 0.02, lo + 0.1, lo + 2.5, Color("7f9db5"))
	_wall_hit(_q(gs + 3.0, gt, lo), _q(gs + 4.3, gt, lo), 2.4)
	_fence(PackedVector2Array([_p(4.6, 81.0), _p(24.4, 82.6), _p(gs - 2.9, 82.6)]), lo, Color("f1ead4"), Color("33363a"), 1.9, false, [], Color("8a4a3a"))
	_fence(PackedVector2Array([_p(gs + 4.8, 82.6), _p(68.8, 82.6), _p(68.8, 75.4)]), lo, Color("f1ead4"), Color("33363a"), 1.9, false, [], Color("8a4a3a"))
	# Nhà bảo vệ mái chóp đỏ.
	var g: Array = d.guard
	var c := _p(g[0], g[1])
	_block("wall", c, _u, 3.4, 3.4, lo - 0.4, lo + 2.9, Color("f0e4c2"), true)
	_hip("sheet", c, _u, 4.6, 4.6, lo + 2.9, 1.5, Color("9c4450"))
	_window(c + _n * 1.7, _u, _n, lo + 1.0, 1.6, 1.3, 2)
	_door(c - _u * 1.7, _n, -_u, lo + 0.05, 1.0, 2.2)
	_window(c - _n * 1.7, _u, -_n, lo + 1.0, 1.6, 1.3, 2)


# ---------- Chợ Cát Bà ----------

func _market() -> void:
	var d: Dictionary = data.cho
	_frame(d)
	var y := float(d.level)
	var f := y + 0.15 # nền chợ cao hơn đường một bậc thấp
	var h: Array = d.hall
	var w: Array = d.west
	var p: Array = d.porch
	var nn: Array = d.north
	var U3 := _d3(_u)
	var N3 := _d3(_n)
	var tile := Color("a65a43")
	for r: Array in [h, w, [p[0], w[0], p[2], p[3]], nn]:
		_box("brick", r[0], r[1], r[2], r[3], y - 1.6, f, tile, true)
	_flat("concrete", _rect(-22.3, w[0], -15.0, 47.0), y + 0.03, Color("aaa294")) # vỉa trước chợ
	_flat("concrete", _rect(12.6, 21.4, -27.5, 22.4), y + 0.02, Color("a39b8d"))
	# Mái: nhà chính cao có lồng thoáng trên nóc, dãy tây thấp một dốc, mái cổng, mái nối phía bắc (Esri).
	_turn()
	_ridge_roof("sheet", h[2], h[3], -float(h[1]) - 0.7, -float(h[0]) + 0.5, f + 4.9, 3.1, SHEET, true, false, SHEET.darkened(0.15))
	var rs := -(float(h[0]) + float(h[1])) * 0.5
	_box("steel", -10.0, 17.0, rs - 2.6, rs + 2.6, f + 7.2, f + 8.15, Color("6d3a33"))
	_ridge_roof("sheet", -10.8, 17.8, rs - 3.4, rs + 3.4, f + 8.15, 0.85, SHEET.lightened(0.03), false, false, SHEET.darkened(0.15))
	_turn(true)
	var slope := (-U3 * 0.14 + Vector3.UP).normalized()
	_quad("sheet", _q(float(w[0]) - 0.8, w[2], f + 3.25), _q(float(w[0]) - 0.8, w[3], f + 3.25), _q(w[1], w[3], f + 4.5), _q(w[1], w[2], f + 4.5), slope, SHEET.lightened(0.04))
	_quad("sheet", _q(nn[0], nn[2], f + 4.6), _q(nn[1], nn[2], f + 4.6), _q(nn[1], float(nn[3]) + 0.3, f + 4.0), _q(nn[0], float(nn[3]) + 0.3, f + 4.0), (N3 * 0.12 + Vector3.UP).normalized(), SHEET)
	_ridge_roof("sheet", float(p[0]) - 0.15, p[1], float(p[2]) - 0.5, float(p[3]) + 0.5, f + 3.95, 1.75, SHEET.lightened(0.06), false, false, RED)
	_market_gate(p, f)
	_market_walls(h, w, nn, f)
	_market_frame(h, w, p, f)
	_market_house(d.house, y)
	_market_stalls(f)
	_market_street(y)
	_frame(d)
	walk_paths.append(["Chợ Cát Bà: đường vào, cổng, lối chính, quầy hải sản, cửa đông", PackedVector3Array([_q(-26.5, 7.6, y + 0.02), _q(-22.3, 7.6, y + 0.03), _q(-19.0, 7.6, f), _q(5.4, 7.6, f), _q(5.4, -15.9, f), _q(16.8, -15.9, f), _q(5.4, -15.9, f), _q(5.4, 7.6, f), _q(17.5, 7.6, f)])])


## Đổi trục: sống mái chạy dọc n thay vì u.
func _turn(back := false) -> void:
	var u := _u
	if back:
		_u = -_n
		_n = u
	else:
		_u = _n
		_n = -u


func _market_gate(p: Array, f: float) -> void:
	var s := float(p[0])
	var tm := (float(p[2]) + float(p[3])) * 0.5
	var half := (float(p[3]) - float(p[2])) * 0.5
	var out := -_d3(_u)
	var dark := Color("7a2b26")
	for e: float in [-1.0, 1.0]:
		var t := tm + e * (half - 0.45)
		_box("granite", s, s + 0.9, t - 0.45, t + 0.45, f - 0.2, f + 3.05, dark, true)
	# Băng "Kính chào quý khách!" và bảng tam giác đỏ.
	var red := Color("cf1f1f")
	_box("plain", s - 0.16, s + 0.1, tm - half - 0.05, tm + half + 0.05, f + 3.02, f + 3.92, red)
	_box("plain", s - 0.24, s - 0.1, tm - half - 0.75, tm + half + 0.75, f + 3.92, f + 4.32, red.lightened(0.04))
	_tri("plain", _q(s - 0.24, tm - half - 0.75, f + 4.32), _q(s - 0.24, tm + half + 0.75, f + 4.32), _q(s - 0.24, tm, f + 6.1), out, red.lightened(0.04))
	_tri("plain", _q(s - 0.05, tm - half - 0.75, f + 4.32), _q(s - 0.05, tm + half + 0.75, f + 4.32), _q(s - 0.05, tm, f + 6.1), -out, red.darkened(0.3))
	for e: float in [-1.0, 1.0]:
		var nn := (_d3(_n) * e * 1.78 + Vector3.UP * (half + 0.75)).normalized()
		_quad("plain", _q(s - 0.3, tm + e * (half + 0.8), f + 4.30), _q(s - 0.3, tm, f + 6.14), _q(s + 0.02, tm, f + 6.14), _q(s + 0.02, tm + e * (half + 0.8), f + 4.30), nn, red.darkened(0.12))
	_label("CHỢ CÁT BÀ", _q(s - 0.27, tm, f + 4.62), out, 0.72, 5.0, Color("fffdf6"), 500.0, 16)
	_label("KÍNH CHÀO QUÝ KHÁCH!", _q(s - 0.18, tm, f + 3.47), out, 0.42, 6.0, Color("fffdf6"), 350.0, 10)
	_flag(_p(s + 0.1, tm), f + 5.9, 2.5, _n * (-1.0 if _reads_right(out) else 1.0), 1.25, Color("d3221d"), true)


func _market_walls(h: Array, w: Array, nn: Array, f: float) -> void:
	var dirty := Color("cfc6b2")
	var blue := Color("2f6fb8")
	# Nam, đông: tường gạch quét vôi, chừa khoảng thoáng dưới mái; cửa đông cuối lối chính.
	_box("wall", h[0], h[1], h[2], float(h[2]) + 0.22, f - 1.6, f + 3.4, dirty, true)
	for e: Array in [[h[2], 6.0], [9.4, h[3]]]:
		_box("wall", float(h[1]) - 0.22, h[1], e[0], e[1], f - 1.6, f + 3.0, dirty, true)
	_box("wall", 12.6, h[1], float(h[3]) - 0.22, h[3], f - 1.6, f + 3.4, dirty, true)
	_box("wall", w[0], w[1], w[2], float(w[2]) + 0.22, f - 1.6, f + 3.2, dirty, true)
	_box("wall", float(w[1]) - 0.22, w[1], h[2], w[2], f - 1.6, f + 3.4, dirty, true)
	_box("wall", w[0], 12.6, float(nn[3]) - 0.22, nn[3], f - 1.6, f + 3.6, dirty, true)
	_box("wall", 12.38, 12.6, nn[2], nn[3], f - 1.6, f + 3.6, dirty, true)
	# Lam thoáng dưới mái.
	for k in 24:
		var t := float(h[2]) + 1.0 + 2.0 * k
		if t < float(h[3]):
			_box("steel", float(h[1]) - 0.14, float(h[1]) - 0.08, t - 0.04, t + 0.04, f + 3.0, f + 4.95, Color("5c4a42"))
	# Mái hiên tôn xanh dọc mặt đông và bên phải cổng, tôn đỏ bên trái cổng (ảnh cổng chợ, Esri).
	var out := (_d3(_u) * 0.42 + Vector3.UP).normalized()
	for k in 6:
		var t := -24.0 + 7.6 * k
		_quad("sheet", _q(h[1], t, f + 3.0), _q(h[1], t + 7.2, f + 3.0), _q(float(h[1]) + 1.7, t + 7.2, f + 2.35), _q(float(h[1]) + 1.7, t, f + 2.35), out, blue if k % 3 else Color("7aa6c9"))
	var inn := (-_d3(_u) * 0.42 + Vector3.UP).normalized()
	for e: Array in [[-14.6, -5.2, blue], [-5.0, 3.6, blue.lightened(0.08)], [11.5, 18.8, Color("a8403a")], [19.0, 26.8, Color("8d3b38")]]:
		_quad("sheet", _q(w[0], e[0], f + 3.05), _q(w[0], e[1], f + 3.05), _q(float(w[0]) - 1.9, e[1], f + 2.35), _q(float(w[0]) - 1.9, e[0], f + 2.35), inn, e[2])
	# Mặt trước hai bên cổng: bên trái cửa cuốn và bảng thông tin, bên phải quầy mở dưới mái xanh.
	for k in 4:
		var t := 11.3 + 3.9 * k
		_box("wall", w[0], float(w[0]) + 0.3, t, t + 0.35, f - 0.4, f + 3.2, Color("d9c79a"))
		_box("steel", float(w[0]) + 0.1, float(w[0]) + 0.18, t + 0.35, t + 3.9, f, f + 2.7, Color("9fa6a8") if k != 1 else Color("a8403a"))
		_box("wall", w[0], float(w[0]) + 0.25, t + 0.35, t + 3.9, f + 2.7, f + 3.2, Color("d9c79a"))
	_wall_hit(_q(w[0], 11.0, f - 0.4), _q(w[0], 27.0, f - 0.4), 3.2)
	for k in 6:
		var t := -14.8 + 3.6 * k
		_box("wall", w[0], float(w[0]) + 0.3, t, t + 0.35, f - 0.4, f + 3.2, Color("d9c79a"), true)
		if k < 5:
			_counter(float(w[0]) + 0.1, float(w[0]) + 1.3, t + 0.5, t + 3.5, f)


func _market_frame(h: Array, w: Array, p: Array, f: float) -> void:
	var grey := Color("5d6266")
	var col := func(s: float, t: float, y1: float) -> void:
		_box("steel", s - 0.09, s + 0.09, t - 0.09, t + 0.09, f, y1, grey)
		_hit_box(s - 0.12, s + 0.12, t - 0.12, t + 0.12, f, f + 2.4)
	var ridge := (float(h[0]) + float(h[1])) * 0.5
	var half := (float(h[1]) - float(h[0])) * 0.5
	var eave := f + 4.9
	for k in 9: # vì kèo mỗi 6 m; đầu nam mái vát nên bốn hàng đầu chỉ có cột thấp
		var t := float(h[2]) + 0.4 + 5.95 * k
		if t > float(h[3]):
			break
		if t < float(h[2]) + half + 0.4:
			var lim := eave + 2.9 * (t - float(h[2])) / half
			for s: float in [float(h[0]) + 0.1, -1.4, 4.0, 6.8, 12.2]:
				col.call(s, t, minf(lim, eave + 2.9 * (1.0 - absf(s - ridge) / half)))
			_strut(_q(h[0], t, eave), _q(h[1], t, eave), 0.12, grey)
			continue
		for s: float in [float(h[0]) + 0.1, -1.4, 4.0, 6.8, 12.2]:
			col.call(s, t, eave + 3.0 * (1.0 - absf(s - ridge) / half))
		_strut(_q(h[0], t, eave), _q(h[1], t, eave), 0.12, grey)
		for e: float in [h[0], h[1]]:
			_strut(_q(e, t, eave), _q(ridge, t, eave + 2.95), 0.12, grey)
			_strut(_q(lerpf(e, ridge, 0.5), t, eave), _q(lerpf(e, ridge, 0.5), t, eave + 1.5), 0.08, grey)
	for t: float in [-14.4, -8.4, -2.6, 3.4, 11.8, 17.6, 23.4]:
		col.call(float(w[0]) + 0.5, t, f + 3.4)
	for s: float in [-12.0, -8.4]:
		for t: float in [float(p[2]) + 0.1, float(p[3]) - 0.1]:
			col.call(s, t, f + 3.95)
	# Đèn treo dọc các lối đi: chụp tôn, bóng vàng.
	for e: Array in [[-17.0, 7.6], [-10.0, 7.6], [-3.0, 7.6], [2.0, 7.6], [9.5, 7.6], [15.0, 7.6], [5.4, 1.0], [5.4, -6.0], [5.4, -12.0], [5.4, -18.0], [5.4, 14.0], [5.4, 19.0], [-2.0, -4.0], [-2.0, -12.0], [12.0, -4.0], [12.0, -12.0], [12.0, -20.0], [-2.0, 14.0], [12.0, 14.0]]:
		_box("steel", float(e[0]) - 0.012, float(e[0]) + 0.012, float(e[1]) - 0.012, float(e[1]) + 0.012, f + 2.95, f + 4.6, Color("2b2b2b"))
		_box("bulb", float(e[0]) - 0.09, float(e[0]) + 0.09, float(e[1]) - 0.09, float(e[1]) + 0.09, f + 2.78, f + 2.95, Color("ffe2a6"))
	for e: Array in [[-13.0, 7.6], [0.0, 7.6], [11.0, 4.0], [4.0, -13.0], [6.0, 17.0]]:
		var l := OmniLight3D.new()
		l.position = _q(e[0], e[1], f + 3.6)
		l.light_color = Color("fff0da")
		l.omni_range = 13.0
		l.omni_attenuation = 0.9
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		l.visible = false
		add_child(l)
		lamps.append(l)


## Quầy ốp gạch men trắng, mặt bàn sáng.
func _counter(s0: float, s1: float, t0: float, t1: float, f: float, h := 0.78, col := Color("dcdcd4")) -> void:
	_box("granite", s0, s1, t0, t1, f, f + h, col, true)
	_box("trim", s0 - 0.04, s1 + 0.04, t0 - 0.04, t1 + 0.04, f + h, f + h + 0.05, Color("c4c9c6"))


const ROWS := [-22.6, -18.4, -13.4, -9.2, -4.8, -0.6, 3.6, 12.0, 16.2, 20.0]


func _market_stalls(f: float) -> void:
	for i in ROWS.size():
		var t: float = ROWS[i]
		for e: Array in [[-6.4, 3.2], [7.6, 16.4]]:
			var sea: bool = float(e[0]) > 0.0 and i in [1, 2, 3, 4]
			_counter(e[0], e[1], t - 0.85, t + 0.85, f, 0.42 if sea else 0.78, Color("b9c3c4") if sea else Color("dcdcd4"))
			if i >= 7: # hàng khô: kệ cao ở giữa quầy
				_box("thin", e[0], e[1], t - 0.05, t + 0.05, f + 0.83, f + 2.05, Color("7c6a55"))
				for yy: float in [1.25, 1.65, 2.05]:
					_box("trim", e[0], e[1], t - 0.32, t + 0.32, f + yy - 0.03, f + yy, Color("a98c68"), false, true)
	for k in 5: # dãy tây: quầy rau hai bên lối vào
		_counter(-12.6, -11.0, -13.6 + 3.3 * k, -11.2 + 3.3 * k, f)
	for k in 4:
		_counter(-12.6, -11.0, 13.0 + 3.3 * k, 15.4 + 3.3 * k, f)


## Hai dãy hàng quán dọc đường vào chợ: mái hiên tôn, biển vàng, kệ hàng (ảnh cổng chợ). Chữ là tên mặt hàng, không phải biển hiệu thật.
func _market_street(y: float) -> void:
	var words := [["ĐẶC SẢN CÁT BÀ", "NƯỚC MẮM CÁT HẢI", "HẢI SẢN KHÔ"], ["NƯỚC MẮM CÁT HẢI", "HẢI SẢN TƯƠI SỐNG", "TẠP HÓA"]]
	var sides := [[Vector2(-87.4, -12.6), Vector2(-114.08, 1.81)], [Vector2(-83.3, -5.64), Vector2(-110.88, 8.83)]]
	for i in 2:
		_o = sides[i][0]
		_u = ((sides[i][1] as Vector2) - _o).normalized()
		_n = _u.orthogonal()
		var other: Vector2 = sides[1 - i][0]
		if _n.dot(other - _o) < 0.0:
			_n = -_n
		var up := (_d3(_n) * 0.35 + Vector3.UP).normalized()
		for k in 3:
			var s := 0.8 + 7.3 * k
			_quad("sheet", _q(s, 0.05, y + 3.25), _q(s + 6.7, 0.05, y + 3.25), _q(s + 6.7, 1.7, y + 2.72), _q(s, 1.7, y + 2.72), up, [Color("6b4a3d"), Color("2f62a0"), Color("6b4a3d")][(k + i) % 3])
			var yellow := Color("e3a820") if (k + i) % 3 < 2 else Color("2e7d4a")
			_box("plain", s + 0.1, s + 6.6, 0.32, 0.44, y + 3.32, y + 4.32, yellow)
			_label(words[i][k], _q(s + 3.35, 0.46, y + 3.82), _d3(_n), 0.5, 5.9, Color("a5181d") if (k + i) % 3 < 2 else Color("fdf6df"), 220.0, 8)
			for e: float in [s + 0.05, s + 6.65]:
				_box("steel", e - 0.04, e + 0.04, 1.6, 1.68, y, y + 2.74, Color("8d9296"))
			for j in 2: # kệ hàng ba tầng
				var a := s + 0.5 + 3.4 * j
				for h: float in [0.15, 0.6, 1.05]:
					_box("trim", a, a + 2.3, 0.45, 1.0, y + h, y + h + 0.04, Color("b8b2a4"))
				_hit_box(a, a + 2.3, 0.4, 1.0, y, y + 1.3)


## Nhà hai tầng mái ngói chữ L phía bắc chợ (hình đo trên Esri; số tầng theo bóng đổ, ESTIMATED; công năng chưa rõ nên không đề tên).
func _market_house(rects: Array, y: float) -> void:
	var wall := Color("eee5cb")
	const H := 7.2
	for i in rects.size():
		var r: Array = rects[i]
		_box("wall", r[0], r[1], r[2], r[3], y - 1.6, y + H, wall, true)
		_box("wall", float(r[0]) - 0.35, float(r[1]) + 0.35, float(r[2]) - 0.35, float(r[3]) + (0.35 if i == 1 else 0.0), y + H, y + H + 0.28, Color("f6f1e2"), false, true)
	var a: Array = rects[0]
	var b: Array = rects[1]
	_ridge_roof("tile", float(a[0]) - 0.3, float(a[1]) + 0.3, float(a[2]) - 0.3, float(a[3]) + 0.3, y + H + 0.28, 2.2, Color("98493b"), true, true)
	_turn()
	_ridge_roof("tile", float(a[3]) - 5.4, float(b[3]) + 0.3, -float(b[1]) - 0.3, -float(b[0]) + 0.3, y + H + 0.28, 2.05, Color("98493b"), false, true)
	_turn(true)
	# Cửa: mặt nam nhìn ra chợ, mặt tây ra đường, sân trong phía bắc.
	for fl in 2:
		var yy := y + 0.15 + 3.6 * fl
		for k in 8:
			var s := float(a[0]) + 2.2 + 4.1 * k
			if s < float(a[1]) - 1.0:
				_window(_p(s, a[2]), _u, -_n, yy + 1.0, 1.7, 1.5, 3, Color("4a5a52"))
				if s > float(b[1]) + 1.0:
					if fl == 0 and k % 2:
						_door(_p(s, a[3]), _u, _n, yy, 1.4, 2.5, Color("4a5a52"))
					else:
						_window(_p(s, a[3]), _u, _n, yy + 1.0, 1.7, 1.5, 3, Color("4a5a52"))
		for k in 4:
			var t := float(a[2]) + 2.4 + 4.6 * k
			if fl == 0 and k == 1:
				_door(_p(a[0], t), _n, -_u, yy, 1.8, 2.6, Color("4a5a52"))
			else:
				_window(_p(a[0], t), _n, -_u, yy + 1.0, 1.7, 1.5, 3, Color("4a5a52"))
			_box("trim", float(a[0]) - 0.45, a[0], t - 1.1, t + 1.1, yy + 2.7, yy + 2.78, Color("f6f1e2"))


# ---------- bản sao: hàng hóa, dù, xe, người ----------

## Sọt nhựa đầy hàng, màu hàng theo từng bản. `near`: từng quả tròn; xa: một ụ thấp.
func _crate(near: bool) -> void:
	var side := Color(0.42, 0.42, 0.42)
	for s: float in [-1.0, 1.0]:
		_bar("_", Vector3(-0.3, 0, 0.2 * s), Vector3(0.3, 0, 0.2 * s), 0.03, 0.17, side)
		_bar("_", Vector3(0.3 * s, 0, -0.2), Vector3(0.3 * s, 0, 0.2), 0.03, 0.17, side)
	if not near:
		var top := Vector3(0, 0.25, 0)
		var c := [Vector3(-0.28, 0.13, -0.18), Vector3(0.28, 0.13, -0.18), Vector3(0.28, 0.13, 0.18), Vector3(-0.28, 0.13, 0.18)]
		for k in 4:
			_tri("_", c[k], c[(k + 1) % 4], top, ((c[k] + c[(k + 1) % 4]) * Vector3(1, 0, 1) + Vector3.UP * 0.7).normalized(), Color.WHITE.darkened(0.12))
		return
	for i in 11:
		var p := Vector3(-0.2 + 0.133 * (i % 4), 0.14, -0.1 + 0.1 * (i / 4)) if i < 8 else Vector3(-0.13 + 0.13 * (i - 8), 0.21, -0.05)
		if i >= 4 and i < 8:
			p.z = 0.09
		var r := 0.078 + 0.008 * ((i * 5) % 3)
		var tone := Color.WHITE.darkened(0.07 * ((i * 7) % 4))
		for k in 6:
			var u := Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0))
			var v := Vector3(cos(TAU * (k + 1) / 6.0), 0, sin(TAU * (k + 1) / 6.0))
			var m := (u + v).normalized()
			_quad("_", p + u * r, p + v * r, p + v * r * 0.72 + Vector3.UP * r * 0.68, p + u * r * 0.72 + Vector3.UP * r * 0.68, (m + Vector3.UP * 0.5).normalized(), tone)
			_tri("_", p + u * r * 0.72 + Vector3.UP * r * 0.68, p + v * r * 0.72 + Vector3.UP * r * 0.68, p + Vector3.UP * r * 0.98, (m * 0.35 + Vector3.UP).normalized(), tone)


func _basin() -> void: # chậu nhựa đựng hải sản, mặt nước
	const K := 12
	for k in K:
		var u := Vector3(cos(TAU * k / K), 0, sin(TAU * k / K))
		var v := Vector3(cos(TAU * (k + 1) / K), 0, sin(TAU * (k + 1) / K))
		_quad("_", u * 0.3, v * 0.3, v * 0.4 + Vector3.UP * 0.2, u * 0.4 + Vector3.UP * 0.2, (u + v).normalized(), Color.WHITE)
		_quad("_", u * 0.4 + Vector3.UP * 0.2, v * 0.4 + Vector3.UP * 0.2, v * 0.36 + Vector3.UP * 0.2, u * 0.36 + Vector3.UP * 0.2, Vector3.UP, Color.WHITE)
		_tri("_", Vector3.UP * 0.15, u * 0.38 + Vector3.UP * 0.15, v * 0.38 + Vector3.UP * 0.15, Vector3.UP, Color(0.32, 0.36, 0.38))
	for k in 5:
		var a := k * 2.4
		var c := Vector3(cos(a), 0, sin(a)) * 0.055 * k + Vector3.UP * 0.155
		_bar("_", c - Vector3(cos(a * 1.7), 0, sin(a * 1.7)) * 0.1, c + Vector3(cos(a * 1.7), 0, sin(a * 1.7)) * 0.1, 0.05, 0.03, Color(0.75, 0.72, 0.68))


func _packets() -> void: # hàng khô trên kệ: một hộp có nhãn sáng, hai chai
	_bar("_", Vector3(-0.27, 0, 0), Vector3(-0.09, 0, 0), 0.15, 0.24, Color.WHITE.darkened(0.08))
	for s: float in [-1.0, 1.0]:
		_quad("_", Vector3(-0.25, 0.07, 0.078 * s), Vector3(-0.11, 0.07, 0.078 * s), Vector3(-0.11, 0.17, 0.078 * s), Vector3(-0.25, 0.17, 0.078 * s), Vector3(0, 0, s), Color(1.6, 1.5, 1.3))
	for x: float in [0.03, 0.18]:
		_limb(Vector3(x, 0, 0), Vector3(x, 0.19, 0), 0.055, 0.055, Color.WHITE.darkened(0.25))
		_limb(Vector3(x, 0.19, 0), Vector3(x, 0.27, 0), 0.05, 0.02, Color.WHITE.darkened(0.25))
		_limb(Vector3(x, 0.06, 0), Vector3(x, 0.14, 0), 0.0575, 0.0575, Color(1.5, 1.45, 1.3))


func _striped_umbrella() -> void:
	_bar("_", Vector3(-0.03, 0, 0), Vector3(0.03, 0, 0), 0.06, 2.6, Color("c9c4b8"))
	var hues := [Color("d8344a"), Color("f3eadb"), Color("4c8f5a"), Color("f0c64a")]
	for k in 8:
		var a := TAU * k / 8.0
		var b := TAU * (k + 1) / 8.0
		var u := Vector3(cos(a) * 1.5, 2.1, sin(a) * 1.5)
		var v := Vector3(cos(b) * 1.5, 2.1, sin(b) * 1.5)
		var m := (u + v) * 0.5
		_tri("_", u, v, Vector3(0, 2.66, 0), Vector3(m.x, 3.4, m.z).normalized(), hues[k % 4])
		_quad("_", u, v, v - Vector3.UP * 0.16, u - Vector3.UP * 0.16, Vector3(m.x, 0, m.z).normalized(), hues[k % 4].darkened(0.1))


func _bicycle() -> void:
	var dark := Color("202326")
	for z: float in [-0.52, 0.52]:
		for k in 10:
			var a := TAU * k / 10.0
			var b := TAU * (k + 1) / 10.0
			_bar("_", Vector3(0, 0.33 + sin(a) * 0.3, z + cos(a) * 0.3), Vector3(0, 0.33 + sin(b) * 0.3, z + cos(b) * 0.3) + Vector3(0.001, 0, 0), 0.04, 0.04, dark)
	for e: Array in [[Vector3(0, 0.33, -0.52), Vector3(0, 0.78, -0.15)], [Vector3(0, 0.36, -0.05), Vector3(0, 0.8, 0.36)], [Vector3(0, 0.78, -0.15), Vector3(0, 0.8, 0.36)], [Vector3(0, 0.33, 0.52), Vector3(0, 0.95, 0.34)]]:
		_bar("_", e[0], Vector3(e[1]) + Vector3(0.001, 0, 0), 0.04, 0.05, Color.WHITE)
	_bar("_", Vector3(-0.27, 0.97, 0.32), Vector3(0.27, 0.97, 0.32), 0.04, 0.04, dark)
	_bar("_", Vector3(-0.07, 0.84, -0.16), Vector3(0.07, 0.84, -0.16), 0.22, 0.06, dark)


func _at(s: float, t: float, y: float, yaw := 0.0, k := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * k), _q(s, t, y))


func _copies(leaf_mat: Material, bike_mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2812
	var solid := Pbr.surface(Pbr.L_PLASTER, 2.0, 0.2, 0.7)
	_frame(data.cho)
	var turn := atan2(-_u.y, _u.x) # trục x của vật nằm dọc u
	var f := float(data.cho.level) + 0.15
	var greens := [Color("6f9a3a"), Color("d9542b"), Color("e8b23a"), Color("8fb553"), Color("c23a32"), Color("f0d9a0"), Color("7a4a86"), Color("e98b2f")]
	var lots := {} # màu -> vị trí sọt
	var add := func(key: Variant, tr: Transform3D) -> void:
		if not lots.has(key):
			lots[key] = []
		lots[key].append(tr)
	var crates: Array[Transform3D] = []
	var basins := {}
	var packs := {}
	for i in ROWS.size():
		var t: float = ROWS[i]
		for e: Array in [[-6.4, 3.2], [7.6, 16.4]]:
			var sea: bool = float(e[0]) > 0.0 and i in [1, 2, 3, 4]
			var s: float = float(e[0]) + 0.5
			while s < float(e[1]) - 0.3:
				for side: float in [-1.0, 1.0]:
					if sea:
						if rng.randf() < 0.9:
							var c := [Color("2f6fc0"), Color("3f9a57"), Color("c8463c"), Color("d9dcdc")][rng.randi() % 4] as Color
							if not basins.has(c):
								basins[c] = [] as Array[Transform3D]
							basins[c].append(_at(s, t + side * 0.42, f + 0.47, rng.randf() * TAU))
					elif i >= 7:
						for yy: float in [0.83, 1.25, 1.65]:
							var c := [Color("c8463c"), Color("e8b23a"), Color("4a7fb5"), Color("efe6d0"), Color("6c9a50"), Color("a86a3c")][rng.randi() % 6] as Color
							if not packs.has(c):
								packs[c] = [] as Array[Transform3D]
							packs[c].append(_at(s, t + side * 0.2, f + yy, turn))
					elif rng.randf() < 0.93:
						add.call(greens[(rng.randi() + i) % greens.size()], _at(s, t + side * 0.42, f + 0.83, turn + rng.randf_range(-0.08, 0.08)))
				s += 0.86 if sea else 0.7
	for k in 9: # quầy dãy tây và quầy mặt ngoài
		var t0 := (-13.6 + 3.3 * k) if k < 5 else (13.0 + 3.3 * (k - 5))
		for j in 4:
			for side: float in [-0.4, 0.4]:
				add.call(greens[rng.randi() % greens.size()], _at(-11.8 + side, t0 + 0.32 + 0.58 * j, f + 0.83, turn + PI * 0.5))
	for k in 5:
		for j in 5:
			add.call(greens[rng.randi() % greens.size()], _at(-15.7, -14.0 + 3.6 * k + 0.6 * j, f + 0.83, turn + PI * 0.5))
	for j in 14: # sọt, chậu xếp chồng cạnh trụ cổng
		add.call(greens[rng.randi() % 4], _at(-20.6 + rng.randf() * 0.5, 11.9 + 0.55 * (j % 5), f - 0.1 + 0.2 * (j / 5), turn + rng.randf_range(-0.2, 0.2)))
	var crate := _proto(_crate.bind(true))
	var heap := _proto(_crate.bind(false))
	for c: Color in lots:
		var list: Array[Transform3D] = []
		list.assign(lots[c])
		_instances("Goods%s" % c.to_html(false), crate, list, solid, c, 26.0)
		_instances("GoodsFar%s" % c.to_html(false), heap, list, solid, c, 95.0)
	var shelf := [Color("8a3b1f"), Color("c9a23a"), Color("b5482f"), Color("5d7f45")]
	for i in 2: # chai lọ, gói hàng khô trên kệ hai bên đường vào chợ
		var a := [Vector2(-87.4, -12.6), Vector2(-83.3, -5.64)][i] as Vector2
		var b := [Vector2(-114.08, 1.81), Vector2(-110.88, 8.83)][i] as Vector2
		var ax := (b - a).normalized()
		var o := ax.orthogonal()
		if o.dot(([Vector2(-83.3, -5.64), Vector2(-87.4, -12.6)][i] as Vector2) - a) < 0.0:
			o = -o
		for k in 3:
			for j in 2:
				for m in 4:
					for h: float in [0.19, 0.64, 1.09]:
						var c: Color = shelf[rng.randi() % 4]
						if not packs.has(c):
							packs[c] = [] as Array[Transform3D]
						var q := a + ax * (0.8 + 7.3 * k + 0.5 + 3.4 * j + 0.3 + 0.57 * m) + o * 0.72
						packs[c].append(Transform3D(Basis(Vector3.UP, atan2(-ax.y, ax.x)), _v(q, float(data.cho.level) + h)))
	var basin := _proto(_basin)
	for c: Color in basins:
		_instances("Basins%s" % c.to_html(false), basin, basins[c], solid, c, 95.0)
	var pack := _proto(_packets)
	for c: Color in packs:
		_instances("Packs%s" % c.to_html(false), pack, packs[c], solid, c, 70.0)
	var shades: Array[Transform3D] = [_at(-20.4, 1.7, f - 0.13, 0.3), _at(-20.2, 14.4, f - 0.13, 1.0), _at(-20.3, -12.8, f - 0.13, 0.7)]
	_instances("MarketUmbrellas", _proto(_striped_umbrella), shades, _cloth, Color.WHITE, 260.0)
	var bikes: Array = []
	for k in 9:
		bikes.append(_at(-19.5 + rng.randf_range(-0.2, 0.2), 17.2 + 0.78 * k, f - 0.13, turn + PI * 0.5 + rng.randf_range(-0.12, 0.12)))
	for k in 5:
		bikes.append(_at(-19.2 + rng.randf_range(-0.2, 0.2), -5.6 + 0.78 * k - 0.6, f - 0.13, turn + PI * 0.5 + rng.randf_range(-0.12, 0.12)))
	_scooters(bikes, bike_mat, rng)
	# Người: khách và người bán trong chợ; học sinh, giáo viên ở sân trường.
	var sellers := ["co_cho", "co_cho", "nu_tre", "nam_so_mi", "co_cho", "nam_tre"]
	for e: Array in [[-19.8, 5.9], [-17.0, 9.2], [-14.0, 6.4], [-9.5, 8.9], [-4.0, 6.6], [-0.5, 8.7], [5.0, 9.6], [9.0, 6.4], [13.4, 8.6], [5.8, 1.2], [4.9, -3.0], [6.0, -8.6], [5.2, -11.6], [8.8, -11.3], [12.4, -6.9], [-2.0, -11.2], [-4.2, -2.7], [1.0, 14.1], [9.6, 14.0], [5.6, 16.0], [-13.6, 1.0], [-13.4, -6.0], [-20.3, 1.0], [-19.6, 13.6], [-21.4, 4.6]]:
		var at := _at(e[0], e[1], f if float(e[0]) > -21.0 else f - 0.12).origin
		if rng.randf() < 0.3:
			Crowd.add_group(at, 2, rng, sellers)
		else:
			Crowd.add(sellers[rng.randi() % 6], PackedVector3Array([at]), rng.randf() * TAU, rng.randf() < 0.4, Crowd.SHIRTS[rng.randi() % Crowd.SHIRTS.size()])
	var kids: Array[Transform3D] = []
	var teens: Array[Transform3D] = []
	_frame(data.nv)
	var y := float(data.nv.level) + 0.055
	for e: Array in [[23, 30], [24.2, 30.6], [23.4, 31.6], [33, 36], [34, 35.4], [21, 42], [29, 46], [28.4, 47], [36, 26], [37, 27], [19, 27], [20, 26.4], [36.6, 51], [37, 52], [18, 53], [28, 39], [25.4, 54], [26.2, 54.6]]:
		kids.append(_at(e[0], e[1], y, rng.randf() * TAU, rng.randf_range(0.7, 0.8)))
	for e: Array in [[36, 68], [37, 69], [33, 72], [44, 66]]:
		kids.append(_at(e[0], e[1], float(data.nv.low) + 0.05, rng.randf() * TAU, 0.76))
	_frame_line(data.pt.blocks[0].a, data.pt.blocks[0].b, data.pt.blocks[0].n)
	y = float(data.pt.level) + 0.05
	for e: Array in [[24, 16], [25, 16.6], [33, 20], [34, 21], [33.4, 21.6], [38, 30], [22, 28], [23, 28.8], [30, 36], [31, 35], [26, 44], [38, 46], [39, 46.8], [20, 38]]:
		teens.append(_at(e[0], e[1], y, rng.randf() * TAU, rng.randf_range(0.9, 0.98)))
	y = float(data.cs.level) + 0.05
	_frame(data.cs)
	for e: Array in [[26, 19], [25.2, 19.6], [34, 14], [35, 14.4], [21, 28], [22, 28.4], [40, 31], [41, 31.6], [15.4, 12.0], [14.6, 12.4], [48, 10], [29, 24], [44.2, 29], [17.5, 17.6]]:
		teens.append(_at(e[0], e[1], y + 0.02, rng.randf() * TAU, rng.randf_range(0.86, 0.94)))
	for e: Array in [[-395, 745], [-394, 744], [-388, 738], [-402, 735], [-379, 758]]: # sân sau, lối nhà xe
		teens.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.86, 0.94)), Vector3(e[0], y, -float(e[1]))))
	var bags := [Color("2c5c9e"), Color("a8324a"), Color("3a3d44")]
	for list: Array in [["be_nam", "be_nu", kids], ["hs_nam", "hs_nu", teens]]:
		for k in list[2].size():
			var tr: Transform3D = list[2][k]
			# Quay mặt về bạn đứng gần nhất để thành nhóm trò chuyện.
			var yaw := tr.basis.get_euler().y
			var best := 2.2
			for m in list[2].size():
				var d: Vector3 = list[2][m].origin - tr.origin
				if m != k and d.length() < best:
					best = d.length()
					yaw = atan2(-d.x, -d.z)
			Crowd.add(list[rng.randi() % 2], PackedVector3Array([tr.origin]), yaw, best < 2.2, bags[rng.randi() % 3])
	# Xe đạp trong hai nhà xe.
	var racks: Array[Transform3D] = []
	_frame(data.cs.shed)
	turn = atan2(-_u.y, _u.x)
	for k in 42:
		racks.append(_at(0.8 + 0.64 * k, 1.5, float(data.cs.level) + 0.1, turn + rng.randf_range(-0.08, 0.08)))
	_frame(data.pt.front)
	turn = atan2(-_u.y, _u.x)
	for k in 20:
		racks.append(_at(23.3 + 0.31 * k, -5.8 - 2.2 * (k % 2), float(data.pt.level) + 0.09, turn + rng.randf_range(-0.08, 0.08)))
	for i in 3:
		var part: Array[Transform3D] = []
		for k in range(i, racks.size(), 3):
			part.append(racks[k])
		_instances("Bicycles%d" % i, _proto(_bicycle), part, solid, [Color("b8433b"), Color("3b6ea5"), Color("8b9095")][i], 90.0)
	# Bụi cây thấp quanh bồn, dọc chân dãy lớp.
	var bushes: Array[Transform3D] = []
	for q in data.cs.beds:
		var n := int(Vector2(q[0][0], q[0][1]).distance_to(Vector2(q[1][0], q[1][1])) / 0.8)
		for k in n:
			var c := Vector2(q[0][0], -float(q[0][1])).lerp(Vector2(q[1][0], -float(q[1][1])), (k + 0.5) / n)
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.0)), _v(c, float(data.cs.level) + 0.3)))
	for q in data.pt.planters:
		for k in 5:
			var c := Vector2(q[0], -float(q[1])) + Vector2.from_angle(TAU * k / 5.0) * (float(q[2]) - 0.6)
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 0.6), _v(c, float(data.pt.level) + 0.34)))
	_frame(data.nv)
	y = float(data.nv.level) + 0.4
	var hedge := func(ring: Array, gap: float) -> void: # bụi phủ kín bồn dài (vòng bốn đỉnh [s, t])
		var a := _p(ring[0][0], ring[0][1])
		var b := _p(ring[1][0], ring[1][1])
		var c := _p(ring[2][0], ring[2][1])
		var e := _p(ring[3][0], ring[3][1])
		var n := int(a.distance_to(b) / gap)
		var w := maxi(1, int(a.distance_to(e) / 0.95))
		for k in n:
			for j in w:
				var q := a.lerp(b, (k + 0.5) / n).lerp(e.lerp(c, (k + 0.5) / n), (j + 0.5) / w)
				bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.95, rng.randf_range(0.6, 0.95), 0.95)), _v(q, y - 0.1)))
	for q: Array in data.nv.beds:
		hedge.call(q, 0.95)
	for e: Array in NV_HEDGES:
		hedge.call([[e[0], e[2]], [e[0], e[3]], [e[1], e[3]], [e[1], e[2]]], 0.85)
	for q: Array in data.nv.planters:
		for k in 4:
			bushes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 0.55), _v(_p(q[0], q[1]) + Vector2.from_angle(TAU * k / 4.0) * 0.6, y)))
	var st: Array = data.nv.stairs
	for q: Array in [[float(st[1]) + 1.9, 63.2], [float(st[0]) - 1.9, 63.8]]: # chậu cây cạnh chân bậc
		bushes.append(Transform3D(Basis().scaled(Vector3(0.9, 1.5, 0.9)), _v(_p(q[0], q[1]), float(data.nv.low) + 0.55)))
	_frame_line(data.pt.blocks[0].a, data.pt.blocks[0].b, data.pt.blocks[0].n)
	var gd: Array = data.pt.garden
	for k in 9:
		for t: float in [float(gd[2]) + 1.95, float(gd[3]) + 1.05]:
			bushes.append(_at(lerpf(float(gd[0]) + 0.5, float(gd[1]) - 0.5, k / 8.0), t, float(data.pt.level) + 0.24, rng.randf() * TAU, 0.62))
	# Trường THCS: cây thấp viền bồn góc sân, bồn trước dãy A, dải hoa dọc dãy B và C; cây tạo hình, hoa giấy.
	y = float(data.cs.level)
	for i in [1, 2]:
		var b: Dictionary = data.cs.blocks[i]
		_frame_line(b.a, b.b, b.n)
		for e: Array in CS_STRIPS[i - 1]:
			var n := int((float(e[1]) - float(e[0])) / 0.95)
			for k in n:
				for t: float in [1.3, 2.5, 3.6]:
					if rng.randf() < 0.72:
						bushes.append(_at(lerpf(e[0], e[1], (k + 0.5) / n), t + rng.randf_range(-0.2, 0.2), y + 0.1, rng.randf() * TAU, rng.randf_range(0.5, 1.15) if t < 3.0 else 0.5))
	_frame(data.cs)
	for e: Array in data.cs.front_beds:
		var n := int((float(e[1]) - float(e[0])) / 0.9)
		for k in n:
			bushes.append(_at(lerpf(e[0], e[1], (k + 0.5) / n), 3.0 + 0.8 * (k % 2), y + 0.2, rng.randf() * TAU, rng.randf_range(0.55, 0.95)))
	for ring: Array in data.cs.corner_beds:
		var mid := Vector2.ZERO
		for q: Array in ring:
			mid += Vector2(q[0], q[1]) / ring.size()
		for i in ring.size():
			var a := Vector2(ring[i][0], ring[i][1])
			var e := Vector2(ring[(i + 1) % ring.size()][0], ring[(i + 1) % ring.size()][1])
			var n := maxi(1, int(a.distance_to(e) / 0.7))
			for k in n:
				var q := a.lerp(e, (k + 0.5) / n)
				q += (mid - q).normalized() * 0.6
				bushes.append(_at(q.x, q.y, y + 0.24, rng.randf() * TAU, 0.55))
	_instances("Shrubs", _shrub_mesh(), bushes, leaf_mat, Color.WHITE, 170.0)
	var clipped: Array[Transform3D] = []
	for q: Array in data.cs.topiary:
		clipped.append(_at(q[0], q[1], y + 0.2, float(q[0])))
	_instances("Topiary", _leafy([[0.0, 0.62, 0.0, 0.95, 0.5], [0.3, 1.3, 0.1, 0.62, 0.36], [-0.3, 1.62, -0.1, 0.5, 0.3], [0.0, 2.15, 0.0, 0.5, 0.42]], 26, 0.5, 1.0), clipped, leaf_mat, Color.WHITE, 220.0)
	var pink: ShaderMaterial = leaf_mat.duplicate()
	pink.set_shader_parameter("tint", Vector3(2.7, 0.26, 5.5))
	var flowers: Array[Transform3D] = [_at(data.cs.pot[0], data.cs.pot[1], y + 0.07, 0.4)]
	_instances("Bougainvillea", _leafy([[0.45, 1.75, 0.2, 0.42, 0.26], [-0.4, 1.95, -0.1, 0.4, 0.24], [0.1, 2.3, -0.3, 0.42, 0.24], [0.5, 2.2, -0.4, 0.3, 0.2]], 14, 0.42, 0.0), flowers, pink, Color.WHITE, 160.0)
	_big_trees(leaf_mat)
	for c in get_children():
		if str(c.name).begins_with("GoodsFar"):
			c.visibility_range_begin = 26.0


## Cây cắt tỉa, cây hoa: vài cụm lá [x, y, z, bán kính ngang, bán kính đứng].
func _leafy(lumps: Array, cards: int, size: float, tile: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in lumps.size():
		var e: Array = lumps[i]
		var r := Vector3(e[3], e[4], e[3])
		Vegetation.crown(st, Vector3(e[0], e[1], e[2]), r, 4, 7, 0.0, 2.6, tile)
		Vegetation.cards(st, Vector3(e[0], e[1], e[2]), r, cards, size, 0.0, 2.6, 60 + i, tile)
	st.index()
	return st.commit()


## Cây lớn sân trường (data.big_trees): thân chẻ nhánh, tán nhiều cụm lá; mỗi cây co giãn riêng bề ngang và chiều cao.
func _big_trees(leaf_mat: Material) -> void:
	const R := 7.5 # cỡ gốc của mẫu
	const H := 11.5
	var bark := Pbr.surface(Pbr.L_BARK, 1.4, 1.0, 0.95)
	var lumps := []
	for e: Array in [[0.0, 0.0, 9.6, 3.3, 1.9], [3.1, 0.35, 8.9, 2.8, 1.7], [3.0, 1.7, 8.6, 2.9, 1.7], [3.3, 2.9, 9.0, 2.7, 1.6], [3.0, 4.2, 8.5, 2.9, 1.7], [3.2, 5.4, 8.8, 2.8, 1.6],
			[5.1, 0.0, 6.9, 2.5, 1.6], [5.3, 0.95, 6.5, 2.4, 1.5], [5.0, 1.95, 7.1, 2.5, 1.6], [5.4, 2.8, 6.4, 2.3, 1.4], [5.1, 3.7, 7.0, 2.5, 1.6], [5.3, 4.6, 6.5, 2.4, 1.5], [5.0, 5.5, 6.9, 2.4, 1.5], [6.0, 1.45, 5.4, 1.5, 1.0], [5.9, 3.25, 5.2, 1.6, 1.0], [6.1, 5.05, 5.5, 1.5, 1.0]]:
		lumps.append([Vector3(cos(e[1]) * e[0], e[2], sin(e[1]) * e[0]), Vector3(e[3], e[4], e[3])])
	var wood := _proto(func() -> void:
		var ring := func(c: Vector3, r: float) -> Array:
			var out := []
			for k in 9:
				out.append(c + Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * r)
			return out
		var limb := func(path: Array, radii: Array) -> void:
			for i in path.size() - 1:
				var a: Array = ring.call(path[i], radii[i])
				var b: Array = ring.call(path[i + 1], radii[i + 1])
				for k in 8:
					var n := Vector3(cos(TAU * (k + 0.5) / 8.0), 0, sin(TAU * (k + 0.5) / 8.0))
					_quad("_", a[k], a[k + 1], b[k + 1], b[k], n, Color("6a5140"))
		limb.call([Vector3(0, -0.4, 0), Vector3(0, 0.35, 0), Vector3(0.1, 1.8, 0.05), Vector3(0.05, 3.5, 0)], [0.62, 0.42, 0.34, 0.3])
		for i in [1, 2, 4, 6, 8, 10, 12]:
			var tip: Vector3 = lumps[i][0]
			limb.call([Vector3(0.05, 3.2, 0), Vector3(tip.x * 0.42, lerpf(3.4, tip.y, 0.5), tip.z * 0.42), tip * Vector3(0.86, 1.0, 0.86) - Vector3.UP * 0.5], [0.24, 0.16, 0.07]))
	wood.surface_set_material(0, bark)
	for kind in 5: # 0 xanh ô liu, 1 xanh nõn, 2 vàng cam, 3 xanh vàng (ảnh THPT), 4 phượng (ảnh THCS)
		var tile: float = [1.0, 0.0, 3.0, 0.0, 3.0][kind]
		var list := []
		for t: Array in data.big_trees:
			if int(t[2]) == kind:
				var y := 0.0
				if t.size() > 6: # cây của lớp con (stadium.gd): cao độ ghi sẵn, null = theo mặt đất
					y = float(t[6]) if t[6] != null else terrain.surface_at(float(t[0]), -float(t[1]))
				else:
					y = data.pt.level if float(t[0]) > -390.0 else (data.nv.level if float(t[1]) < 700.0 else data.cs.level)
				if t.size() <= 6 and not Geometry2D.is_point_in_polygon(Vector2(t[0], -float(t[1])), _line(data.pt.yard if float(t[0]) > -390.0 else data.cs.yard)) and float(t[1]) > 700.0:
					y = terrain.surface_at(float(t[0]), -float(t[1])) # cây đứng trên vỉa hè ngoài rào
				list.append(Transform3D(Basis(Vector3.UP, float(t[5])).scaled(Vector3(float(t[3]) / R, float(t[4]) / H, float(t[3]) / R)), Vector3(t[0], y, -float(t[1]))))
		if list.is_empty():
			continue
		Solids.trunks(list, 0.36, 4.0)
		var leaf: ShaderMaterial = leaf_mat.duplicate()
		leaf.set_shader_parameter("tint", [Vector3(1.12, 1.06, 0.95), Vector3(1.42, 1.30, 0.80), Vector3(2.7, 1.12, 0.5), Vector3(1.22, 1.16, 0.85), Vector3(1.0, 1.05, 0.85)][kind])
		for lod in 2:
			var cr := SurfaceTool.new()
			cr.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in lumps.size():
				var r: Vector3 = lumps[i][1]
				if kind == 4: # phượng: tán thưa, từng tầng dẹt, nhìn xuyên qua được
					if i in [2, 4, 7, 9, 11]:
						continue
					r *= Vector3(1.0, 0.5, 1.0)
					Vegetation.crown(cr, lumps[i][0], r * 0.62, 3, 5, 4.4, H, tile)
					Vegetation.cards(cr, lumps[i][0], r, [26, 7][lod], [1.5, 2.6][lod], 4.4, H, 900 + i, tile)
					continue
				Vegetation.crown(cr, lumps[i][0], r, [4, 3][lod], [7, 5][lod], 4.4, H, tile)
				Vegetation.cards(cr, lumps[i][0], r, [46, 8][lod], [1.35, 3.1][lod], 4.4, H, 900 + i, tile)
				if lod == 0: # cành tơ thò ra ngoài khối tán, viền cây không tròn đều
					Vegetation.cards(cr, lumps[i][0], lumps[i][1] * 1.26, 12, 1.25, 4.4, H, 1300 + i, tile)
			cr.index()
			var mesh: ArrayMesh = cr.commit(wood.duplicate())
			mesh.surface_set_material(0, bark)
			mesh.surface_set_material(1, leaf)
			var cells := {}
			for t: Transform3D in list:
				var key := Vector2i(floori(t.origin.x / 80.0), floori(t.origin.z / 80.0))
				if not cells.has(key):
					cells[key] = []
				cells[key].append(t)
			for key in cells:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = cells[key].size()
				for i in mm.instance_count:
					mm.set_instance_transform(i, cells[key][i])
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "BigTrees%d_%d_%d_lod%d" % [kind, key.x, key.y, lod]
				mmi.multimesh = mm
				mmi.visibility_range_begin = 0.0 if lod == 0 else 95.0
				mmi.visibility_range_end = 95.0 if lod == 0 else 1100.0
				if lod == 1:
					mmi.add_to_group("far_shadow")
				add_child(mmi)


## Va chạm thân các cây lớn quanh tâm sân `mid` (Godot x, z) trong bán kính `far`.
func _trunk_hits_near(mid: Vector2, far: float, y: float) -> void:
	for t: Array in data.big_trees:
		var c := Vector2(t[0], -float(t[1]))
		if c.distance_to(mid) < far:
			var r := 0.34 * float(t[3]) / 7.5
			for k in 6:
				_wall_hit(_v(c + Vector2.from_angle(TAU * k / 6.0) * r, y), _v(c + Vector2.from_angle(TAU * (k + 1) / 6.0) * r, y), 3.0)


func _scooters(list: Array, mat: Material, rng: RandomNumberGenerator) -> void:
	var maker := StreetDetails.new()
	var mesh := maker._bike_mesh()
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
		mm.set_instance_custom_data(i, maker._bike_color(rng))
	maker.free()
	if not StreetDetails.MODELS:
		return
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MarketBikes"
	mmi.multimesh = mm
	mmi.visibility_range_end = 200.0
	add_child(mmi)
