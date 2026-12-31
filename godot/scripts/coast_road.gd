class_name CoastRoad
extends Landmarks
## Đường ven biển Cát Bà (ĐT.356), khoảng 20 km từ Phố Hà Sen tới ngã ba bến phà Cái Viềng.
##
## Số liệu: tools/coast_road.py -> data/coast_road.json, coast_items.f32, coast_trees.f32, coast_buildings.json; mặt đất dọc đường do terrain.gd dựng.
## Tim đường, chòi, đảo tròn, trạm xe buýt: OSM + ảnh Esri. Cao độ, taluy, kích thước chòi: ESTIMATED.
## Rào, bồn hoa, cột, cọc, cây, xe, khách: trang trí theo kiểu thấy trong ảnh báo chí 2022-2026, không phải kiểm kê.

const CHUNK := 60 # mặt cắt, 4 m mỗi bước
const PAVE := 3.0 # m: bề rộng hè trong khu dân cư
const FLOWERS := [Color("c21f7c"), Color("ea7fb4"), Color("f3ece4"), Color("ef7b2d"), Color("cf2338")]
const GREY := Color("b9b5aa")
const STONE := Color("b8b4aa")
const LIM := Color("5a3322") # gỗ lim
const TILE := Color("a5402b")

var road := {}
var half_w := 6.0 # m: nửa mặt nhựa; đường xuyên đảo (island_road.gd) đặt lại
var items_path := "res://data/coast_items.f32"
var young_palm: ArrayMesh
var _pt := PackedVector3Array()
var _left := PackedVector3Array()
var _fwd := PackedVector3Array()
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


static func load_road() -> Dictionary:
	if not FileAccess.file_exists("res://data/coast_road.json"):
		return {}
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/coast_road.json"))
	if FileAccess.file_exists("res://data/amatina.json"): # đường nhánh vào khu đô thị Cái Giá: chỉ giữ phần ngoài khu (tools/amatina.py)
		var cut: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/amatina.json")).sides
		var side := []
		for r: Dictionary in d.side:
			for p: Array in cut.get(r.id, [r.p]):
				var q := r.duplicate()
				q.p = p
				side.append(q)
		d.side = side
	return d


## Nhà ven đường (footprint OSM/Overture) và cây rừng sát đường, để main.gd đưa vào lớp nhà và lớp cây chung.
static func houses() -> Array:
	if not FileAccess.file_exists("res://data/coast_buildings.json"):
		return []
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/coast_buildings.json")).buildings


## Đoạn đầu tuyến nằm trong mảnh 5 m, để lớp cây chung tránh lòng đường.
static func stub() -> Array:
	var d := load_road()
	if d.is_empty():
		return []
	var pts := []
	for k in 22:
		pts.append([d.main[k * 3], d.main[k * 3 + 1]])
	return [{"points": pts, "width": 12.0}]


static func trees() -> PackedFloat32Array:
	if not FileAccess.file_exists("res://data/coast_trees.f32"):
		return PackedFloat32Array()
	return FileAccess.get_file_as_bytes("res://data/coast_trees.f32").to_float32_array()


func raise_coast(base: Landmarks, leaf_mat: Material, car_mat: Material, noise: Texture2D, lamp_head: Material) -> void:
	road = load_road()
	if road.is_empty():
		return
	_rng.seed = 356
	_noise.seed = 356
	_noise.frequency = 0.16
	_noise.fractal_octaves = 3
	_mats = base._mats.duplicate()
	var asphalt := ShaderMaterial.new()
	asphalt.shader = Pbr.shader("coast_road")
	asphalt.set_shader_parameter("noise_tex", noise)
	var rock := ShaderMaterial.new()
	rock.shader = Pbr.shader("coast_rock")
	rock.set_shader_parameter("noise_tex", noise)
	_mats["road"] = asphalt
	_mats["rock"] = rock
	_mats["grass"] = Pbr.surface(2.0, 2.2, 1.0, 0.95)
	_mats["stone"] = Pbr.surface(11.0, 1.7, 0.6, 0.85)
	var m: Array = road.main
	var n := m.size() / 3
	for k in n:
		_pt.append(Vector3(m[k * 3], float(m[k * 3 + 2]) + (0.05 if int(road.focus[k]) == 1 else 0.0), -float(m[k * 3 + 1])))
	for k in n:
		var d := _pt[mini(k + 1, n - 1)] - _pt[maxi(k - 1, 0)]
		d.y = 0.0
		d = d.normalized()
		_fwd.append(d)
		_left.append(Vector3(d.z, 0, -d.x))
	for a in range(0, n - 1, CHUNK):
		_part("Coast%d" % (a / CHUNK), _segment_all.bind(a, mini(a + CHUNK, n - 1)), ["road", "concrete", "paver", "rock", "wall", "soil"], {"road": 12000.0, "rock": 2600.0, "concrete": 1300.0, "paver": 1500.0, "wall": 1200.0})
	_bridge(road.bridges[0])
	_side_roads()
	for k in road.junctions.size():
		_part("CoastJunction%d" % k, _junction.bind(road.junctions[k]), ["road", "concrete", "grass", "trim"], {"road": 9000.0, "": 1500.0})
	_things(leaf_mat, lamp_head)
	_signs()
	for p: Dictionary in road.pavilions:
		_part("CoastPavilion_" + str(p.id), _pavilion.bind(p), ["tile", "wood", "stone", "concrete", "paver", "trim", "soil", "road", "wall", "bulb"], {"": 1800.0, "trim": 420.0, "soil": 500.0, "tile": 3500.0, "wood": 1800.0, "bulb": 400.0})
		_pavilion_things(p, leaf_mat, car_mat)
	_paths()


## Một nhóm lưới + va chạm; `ranges`: tầm nhìn theo vật liệu, khóa "" cho phần còn lại.
func _part(prefix: String, make: Callable, names: Array, ranges: Dictionary) -> void:
	_hit = PackedVector3Array()
	_begin(names)
	make.call()
	var mats := {}
	for k in names:
		mats[k] = _mats[k]
	_finish(mats, prefix, float(ranges.get("", 1200.0)), ["road", "concrete", "paver", "trim", "soil", "grass", "bulb"])
	for k in names:
		var mi := get_node_or_null(prefix + "_" + str(k))
		if mi and ranges.has(k):
			mi.visibility_range_end = ranges[k]


# ---------- mặt đường ----------

func _road_tri(p: Array, uv: Array, kind: float, c: Array) -> void:
	var st: SurfaceTool = _st["road"]
	var e1: Vector3 = p[1] - p[0]
	var e2: Vector3 = p[2] - p[0]
	var flip := e1.cross(e2).y > 0.0
	for i: int in ([0, 2, 1] if flip else [0, 1, 2]):
		st.set_normal(Vector3.UP)
		st.set_uv(uv[i])
		st.set_uv2(Vector2(kind, 0))
		st.set_color(c[i])
		st.add_vertex(p[i])


func _road_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, kind: float, c0 := Color(0, 0, 0, 0), c1 := Color(0, 0, 0, 0)) -> void:
	_road_tri([a, b, c], [ua, ub, uc], kind, [c0, c0, c1])
	_road_tri([a, c, d], [ua, uc, ud], kind, [c0, c1, c1])


## Điểm ở mặt cắt k, lệch `off` m sang bên `sg` (+1 trái), cao `up` so với mặt đường.
func _e(k: int, sg: float, off: float, up := 0.0) -> Vector3:
	return _pt[k] + _left[k] * sg * (off + (float(road.wide[k]) if off >= half_w else 0.0)) + Vector3.UP * up


func _lane_color(k: int) -> Color:
	var kl := int(road.kindL[k])
	var bend := 0.0 # vạch liền kéo dài trước và sau khúc cua để không đứt vụn
	for i in range(maxi(k - 7, 0), mini(k + 8, road.curve.size())):
		if absf(road.curve[i]) > 1.0 / 260.0:
			bend = 1.0
	return Color(bend, 0.0 if int(road.mouthL[k]) == 1 or kl == 6 else 1.0, 0.0 if int(road.mouthR[k]) == 1 or kl == 6 else 1.0, 0.0 if kl == 6 and _pt[k].x > -13000.0 else 1.0)


func _segment_all(a: int, b: int) -> void:
	for k in range(a, b):
		var s0 := k * 4.0
		var c0 := _lane_color(k)
		var c1 := _lane_color(k + 1)
		if float(road.wide[k]) > 0.02 or float(road.wide[k + 1]) > 0.02:
			_dual(k, s0, c0, c1)
		else:
			_road_quad(_e(k, 1, half_w), _e(k, -1, half_w), _e(k + 1, -1, half_w), _e(k + 1, 1, half_w), Vector2(half_w, s0), Vector2(-half_w, s0), Vector2(-half_w, s0 + 4.0), Vector2(half_w, s0 + 4.0), 0.0, c0, c1)
		_solid(_e(k, 1, half_w), _e(k, -1, half_w), _e(k + 1, -1, half_w), _e(k + 1, 1, half_w))
		if int(road.focus[k + 1]) == 1:
			continue
		for sg: float in [1.0, -1.0]:
			_shoulder(k, sg)
	for sg: float in [1.0, -1.0]:
		_cliffs(a, b, sg)


## Đoạn hai chiều: hai mặt nhựa 8,5 m, dải phân cách giữa bó vỉa thấp, đất và bụi hoa.
func _dual(k: int, s0: float, c0: Color, c1: Color) -> void:
	var m := [0.0, 0.0] # nửa bề rộng dải giữa
	var o := [0.0, 0.0]
	for i in 2:
		var t := float(road.wide[k + i]) / 4.25
		m[i] = 1.75 * clampf((t - 0.25) / 0.75, 0.0, 1.0)
		o[i] = half_w + float(road.wide[k + i])
	var full: bool = m[0] > 1.7 and m[1] > 1.7
	for sg: float in [1.0, -1.0]:
		var p := []
		for q: Array in [[0, m[0]], [0, o[0]], [1, o[1]], [1, m[1]]]:
			p.append(_pt[k + int(q[0])] + _left[k + int(q[0])] * sg * float(q[1]))
		var w := 4.25
		var a := Color(0, 1, 1, 0.5)
		_road_quad(p[0], p[1], p[2], p[3], Vector2(-w * sg, s0), Vector2(w * sg, s0), Vector2(w * sg, s0 + 4.0), Vector2(-w * sg, s0 + 4.0), 0.0 if full else 1.0, a, a)
		if m[0] + m[1] > 0.05:
			var up := Vector3.UP * 0.22
			var side := _left[k] * sg
			var kerb := Color("c9c4b7")
			_quad("concrete", p[0], p[3], p[3] + up, p[0] + up, side, kerb)
			var i0: Vector3 = p[0] - side * minf(0.2, m[0]) + up
			var i1: Vector3 = p[3] - side * minf(0.2, m[1]) + up
			_quad("concrete", p[0] + up, p[3] + up, i1, i0, Vector3.UP, kerb)
			_quad("soil", i0, i1, _pt[k + 1] + up, _pt[k] + up, Vector3.UP, Color("8a7350"))
			_solid(p[0], p[3], p[3] + up, p[0] + up)
	if m[0] + m[1] > 0.05:
		_solid(_e(k, 1.0, m[0], 0.22), _e(k, -1.0, m[0], 0.22), _e(k + 1, -1.0, m[1], 0.22), _e(k + 1, 1.0, m[1], 0.22))


func _style(k: int, sg: float) -> int: # 0 lề đường trường, 1 hè phố, 2 miệng đường nhánh, 3 nút giao
	if int((road.mouthL if sg > 0 else road.mouthR)[k]) == 1:
		return 2
	var kind := int((road.kindL if sg > 0 else road.kindR)[k])
	return 3 if kind == 6 else (1 if kind == 4 else 0)


func _shoulder(k: int, sg: float) -> void:
	var st := _style(k, sg)
	var side := _left[k] * sg
	var u := half_w * sg
	if st == 1:
		var out := half_w + PAVE
		var kerb := Color("a9a59b")
		_quad("concrete", _e(k, sg, half_w, -0.05), _e(k + 1, sg, half_w, -0.05), _e(k + 1, sg, half_w, 0.15), _e(k, sg, half_w, 0.15), -side, kerb)
		_quad("concrete", _e(k, sg, half_w, 0.15), _e(k + 1, sg, half_w, 0.15), _e(k + 1, sg, half_w + 0.2, 0.15), _e(k, sg, half_w + 0.2, 0.15), Vector3.UP, kerb)
		_quad("paver", _e(k, sg, half_w + 0.2, 0.15), _e(k + 1, sg, half_w + 0.2, 0.15), _e(k + 1, sg, out, 0.15), _e(k, sg, out, 0.15), Vector3.UP, Color("a8877a") if (k / 90) % 2 else Color("9d9a92"))
		_quad("concrete", _e(k, sg, out, 0.15), _e(k + 1, sg, out, 0.15), _e(k + 1, sg, out, -0.5), _e(k, sg, out, -0.5), side, kerb)
		_solid(_e(k, sg, half_w, 0.15), _e(k + 1, sg, half_w, 0.15), _e(k + 1, sg, out, 0.15), _e(k, sg, out, 0.15))
		_solid(_e(k, sg, half_w, -0.05), _e(k + 1, sg, half_w, -0.05), _e(k + 1, sg, half_w, 0.15), _e(k, sg, half_w, 0.15))
		for e: int in [k, k + 1]: # bịt đầu hè ở miệng nhánh
			var other := k - 1 if e == k else k + 1
			if other < 0 or other >= _pt.size() or _style(other, sg) != 1:
				_quad("concrete", _e(e, sg, half_w, -0.2), _e(e, sg, out, -0.2), _e(e, sg, out, 0.15), _e(e, sg, half_w, 0.15), _fwd[k] * (-1.0 if e == k else 1.0), kerb)
		return
	if st == 3:
		return
	# Lề đường trường: nhựa rải rộng thêm 1,5 m tới chân rào rồi vát xuống đất; miệng nhánh rải nhựa tới hết nền.
	var w := half_w + (3.6 if st == 2 else 1.5)
	var drop := -0.03
	_road_quad(_e(k, sg, half_w), _e(k + 1, sg, half_w), _e(k + 1, sg, w, drop), _e(k, sg, w, drop), Vector2(u, k * 4.0), Vector2(u, k * 4.0 + 4.0), Vector2(w * sg, k * 4.0 + 4.0), Vector2(w * sg, k * 4.0), 1.0 if st == 2 else 0.0)
	_solid(_e(k, sg, half_w), _e(k + 1, sg, half_w), _e(k + 1, sg, w, drop), _e(k, sg, w, drop))
	_quad("concrete", _e(k, sg, w, drop), _e(k + 1, sg, w, drop), _e(k + 1, sg, w + 0.35, -0.45), _e(k, sg, w + 0.35, -0.45), (side + Vector3.UP).normalized(), Color("8d897d"))


# ---------- vách đá bạt ----------

func _cliffs(a: int, b: int, sg: float) -> void:
	var face: Array = road.faceL if sg > 0 else road.faceR
	const ROWS := 6
	var last: Array = []
	for i in range(a * 2, b * 2 + 1): # mỗi 2 m một cột
		var t := i * 0.5
		var k := mini(int(t), _pt.size() - 2)
		var f := t - k
		var h := lerpf(face[k], face[k + 1], f)
		if h < 0.35:
			last = []
			continue
		var p := _pt[k].lerp(_pt[k + 1], f)
		var side := (_left[k].lerp(_left[k + 1], f)).normalized() * sg
		var col: Array = []
		for r in ROWS + 1:
			var v := float(r) / ROWS
			var y := h * v
			var q := p + side * (half_w + 2.45 + lerpf(road.wide[k], road.wide[k + 1], f) + 0.30 * y) + Vector3.UP * (y - 0.35 * (1.0 - v))
			# Khối đá lồi lõm: nhiễu lớn cộng bậc nứt ngang; chân vách không lấn vào bồn hoa.
			var amp := minf(h / 5.0, 1.0)
			var bump := _noise.get_noise_3d(q.x, q.y * 1.4, q.z) * 1.15 + absf(_noise.get_noise_3d(q.x * 3.1, q.y * 2.6, q.z * 3.1)) * 0.55
			q += side * clampf(-bump * amp, -0.45, 0.85)
			col.append(q)
		var top: Vector3 = col[ROWS] + side * 4.2
		top.y = maxf(_ground(top) - 0.15, col[ROWS].y - 1.6)
		col.append(top)
		if not last.is_empty():
			for r in ROWS + 1:
				var c := Color(float(r) / ROWS, 0, 0)
				var c2 := Color(minf(float(r + 1) / ROWS, 1.0), 0, 0)
				var rise: Vector3 = last[r + 1] - last[r]
				var run: Vector3 = col[r] - last[r]
				var n := -rise.cross(run)
				if n.dot(Vector3.UP * 0.6 - side) < 0.0:
					n = -n
				_rock_quad(last[r], col[r], col[r + 1], last[r + 1], n.normalized(), c, c2)
			_solid(last[0], col[0], col[3], last[3])
			_solid(last[3], col[3], col[ROWS], last[ROWS])
		last = col


func _rock_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, c0: Color, c1: Color) -> void:
	var st: SurfaceTool = _st["rock"]
	var tri := [[a, c0], [b, c0], [c, c1], [a, c0], [c, c1], [d, c1]]
	if (b - a).cross(c - a).dot(n) > 0.0:
		tri = [[a, c0], [c, c1], [b, c0], [a, c0], [d, c1], [c, c1]]
	for v: Array in tri:
		st.set_color(v[1])
		st.set_normal(n)
		st.add_vertex(v[0])


# ---------- đường nhánh, nút giao ----------

func _side_roads() -> void:
	var cells := {}
	for r: Dictionary in road.side:
		var p: Array = r.p
		var pts := PackedVector3Array()
		for i in range(0, p.size(), 3):
			pts.append(Vector3(p[i], float(p[i + 2]) - 0.015, -float(p[i + 1])))
		for i in range(1, pts.size()):
			var m := (pts[i - 1] + pts[i]) * 0.5
			if terrain.coast_cell_at(m.x, m.z) < 0: # ngoài hành lang mặt đất mịn: không vẽ để đường không nổi trên lưới 30 m
				continue
			var key := Vector2i(floori(m.x / 240.0), floori(m.z / 240.0))
			if not cells.has(key):
				cells[key] = []
			cells[key].append([pts, i, float(r.w) * 0.5, bool(r.asphalt), bool(r.branch)])
	for key: Vector2i in cells:
		_part("CoastSide_%d_%d" % [key.x, key.y], _side_part.bind(cells[key]), ["road"], {"road": 4000.0})


func _side_part(list: Array) -> void:
	for e: Array in list:
		var pts: PackedVector3Array = e[0]
		var i: int = e[1]
		var nrm: Array = []
		for k: int in [i - 1, i]:
			var d := pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
			d.y = 0.0
			d = d.normalized()
			nrm.append(Vector3(d.z, 0, -d.x) * float(e[2]))
		var kind := 1.0 if e[3] else 2.0
		var s := i * 4.0
		if e[4]: # đường mới lên cầu Phú Long: có vạch như tuyến chính
			kind = 0.0
		var c := Color(0, 1, 1, 1)
		var hw: float = e[2]
		_road_quad(pts[i - 1] + nrm[0], pts[i - 1] - nrm[0], pts[i] - nrm[1], pts[i] + nrm[1], Vector2(hw, s - 4.0), Vector2(-hw, s - 4.0), Vector2(-hw, s), Vector2(hw, s), kind, c, c)
		_solid(pts[i - 1] + nrm[0], pts[i - 1] - nrm[0], pts[i] - nrm[1], pts[i] + nrm[1])
		for sg: float in [1.0, -1.0]: # mép vát xuống đất
			var a: Vector3 = pts[i - 1] + nrm[0] * sg
			var b: Vector3 = pts[i] + nrm[1] * sg
			_road_quad(a, b, b + nrm[1] * sg * (0.4 / hw) + Vector3.DOWN * 0.4, a + nrm[0] * sg * (0.4 / hw) + Vector3.DOWN * 0.4, Vector2(hw, s), Vector2(hw, s), Vector2(hw, s), Vector2(hw, s), 2.0)


func _junction(j: Dictionary) -> void:
	for part in 2:
		var t: Array = j.tri if part == 0 else j.mark
		for i in range(0, t.size() - 8, 9):
			var p := []
			for q in 3:
				p.append(Vector3(t[i + q * 3], float(t[i + q * 3 + 2]) + (-0.012 if part == 0 else 0.018), -float(t[i + q * 3 + 1])))
			_road_tri(p, [Vector2(5, 0), Vector2(5, 0), Vector2(5, 0)], 1.0 if part == 0 else 3.0, [Color(), Color(), Color()])
			if part == 0:
				_hit.append_array(p)
	for ring: Array in j.islands:
		var r := _line(ring)
		var y := PackedFloat32Array()
		for p in r:
			y.append(_road_y(p))
		var idx := Geometry2D.triangulate_polygon(r)
		for i in range(0, idx.size(), 3):
			var v: Array[Vector3] = []
			for q in 3:
				v.append(_v(r[idx[i + q]], y[idx[i + q]] + 0.2))
			_tri("grass", v[0], v[1], v[2], Vector3.UP, Color("5f8a35"))
			_hit.append_array(v)
		for i in r.size():
			var b := (i + 1) % r.size()
			var o := _outward(r, r[i], r[b])
			var white := (i / 2) % 2 == 0
			var col := Color("e9e6dd") if white else Color("bdb8ac")
			_quad("concrete", _v(r[i], y[i] - 0.2), _v(r[b], y[b] - 0.2), _v(r[b], y[b] + 0.24), _v(r[i], y[i] + 0.24), _d3(o), col)
			_quad("concrete", _v(r[i], y[i] + 0.24), _v(r[b], y[b] + 0.24), _v(r[b] - o * 0.3, y[b] + 0.24), _v(r[i] - o * 0.3, y[i] + 0.24), Vector3.UP, col)


## Cao độ mặt đường gần nhất (tuyến chính).
func _road_y(p: Vector2) -> float:
	var best := INF
	var y := 0.0
	for q in _pt:
		var d := (q.x - p.x) * (q.x - p.x) + (q.z - p.y) * (q.z - p.y)
		if d < best:
			best = d
			y = q.y
	return y


# ---------- đồ dọc đường ----------

const KINDS := ["barrier", "planter", "bush", "small", "marker", "lamp", "power", "wall", "reed", "mangrove", "curve", "scrub"]


func _things(leaf_mat: Material, lamp_head: Material) -> void:
	var raw := FileAccess.get_file_as_bytes(items_path).to_float32_array()
	var lists := {}
	for k in KINDS:
		lists[k] = []
	for i in range(0, raw.size(), 7):
		var s := raw[i + 5]
		if terrain.estate != null and terrain.estate.kind(raw[i + 1], -raw[i + 3]) > 0: # đồ ven đường rơi vào khu đô thị Cái Giá
			continue
		lists[KINDS[int(raw[i])]].append([Transform3D(Basis(Vector3.UP, raw[i + 4]).scaled(Vector3(s, s, s)), Vector3(raw[i + 1], raw[i + 2], -raw[i + 3])), raw[i + 6]])
	_put("CoastBarrier", _proto(_barrier), lists.barrier, _mats.concrete, 0.0, 900.0)
	_put("CoastPlanter", _proto(_planter_box), lists.planter, _mats.wall, 0.0, 700.0)
	_put("CoastMarker", _proto(_marker), lists.marker, _mats.wall, 0.0, 350.0)
	_put("CoastWall", _proto(_parapet_block), lists.wall, _mats.concrete, 0.0, 1100.0)
	_put("CoastPower", _proto(_power_pole), lists.power, _mats.concrete, 0.0, 900.0, true)
	_put("CoastCurve", _proto(_curve_sign), lists.curve, _mats.steel, 0.0, 260.0)
	_put("CoastLamp", _proto(_lamp_post), lists.lamp, _mats.steel, 0.0, 800.0)
	_put("CoastLampHead", _proto(func() -> void: _bar("_", Vector3(1.15, 8.22, 0), Vector3(2.0, 8.32, 0), 0.26, 0.09, Color("e8e4d8"))), lists.lamp, lamp_head, 0.0, 1400.0)
	var bloom := ShaderMaterial.new()
	bloom.shader = Pbr.shader("bloom")
	_mats["bloom"] = bloom
	var big := _bloom_mesh(0.95, 0.75, 22, 0.62)
	var far := _bloom_mesh(0.95, 0.75, 5, 1.25)
	for k in range(0, _pt.size() - 1):
		if float(road.wide[k]) > 4.2:
			for z: float in [0.0, 1.3, 2.6]:
				var s := _rng.randf_range(0.5, 0.95)
				lists.bush.append([Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), _pt[k] + _fwd[k] * z + _left[k] * _rng.randf_range(-0.7, 0.7) + Vector3.UP * 0.2), _rng.randi_range(0, 4)])
	_put("CoastBush", big, lists.bush, bloom, 0.0, 95.0)
	_put("CoastBushFar", far, lists.bush, bloom, 95.0, 650.0)
	var little := _bloom_mesh(0.42, 0.36, 11, 0.42)
	_put("CoastSmall", little, lists.small, bloom, 0.0, 150.0)
	_put("CoastReed", _reed_mesh(), lists.reed, _plain_mat(), 0.0, 150.0)
	var mangrove := _leafy([[0, 1.35, 0, 1.25, 0.85], [0.8, 1.05, 0.5, 0.95, 0.65], [-0.7, 1.1, -0.5, 1.0, 0.7]], 9, 1.0, 1.0)
	_put("CoastMangrove", mangrove, lists.mangrove, leaf_mat, 0.0, 700.0)
	if not lists.scrub.is_empty(): # đường xuyên đảo: cây bụi dày sát lề
		_put("CoastScrub", _shrub_mesh(), lists.scrub, leaf_mat, 0.0, 190.0)
	_wires(lists.power)
	_barrier_hits([lists.barrier, lists.planter, lists.wall])
	for e: Array in lists.lamp:
		var light := OmniLight3D.new()
		light.position = e[0] * Vector3(1.9, 7.9, 0)
		light.light_color = Color("ffc47a")
		light.omni_range = 17.0
		light.omni_attenuation = 1.2
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 85.0
		light.distance_fade_length = 25.0
		light.visible = false
		add_child(light)
		lamps.append(light)


func _plain_mat() -> Material:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	return m


## MultiMesh chia ô 160 m. list: [Transform3D, số màu]; màu hoa vào INSTANCE_CUSTOM.
func _put(node_name: String, mesh: Mesh, list: Array, mat: Material, begin: float, end: float, shadow := false) -> void:
	var cells := {}
	for e: Array in list:
		var o: Vector3 = e[0].origin
		var key := Vector2i(floori(o.x / 160.0), floori(o.z / 160.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(e)
	for key: Vector2i in cells:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = cells[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, cells[key][i][0])
			mm.set_instance_custom_data(i, FLOWERS[clampi(int(cells[key][i][1]), 0, 4)])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [node_name, key.x, key.y]
		mmi.multimesh = mm
		mmi.material_override = mat
		# Tầm đo từ tâm ô: cộng nửa ô để đồ ở mép ô không biến mất sớm.
		mmi.visibility_range_begin = begin
		mmi.visibility_range_end = end + (0.0 if begin == 0.0 and end < 100.0 else 60.0)
		if not shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## Gờ bê tông sơn sọc đỏ trắng xiên, dài 2 m (ảnh: rào phía biển).
func _barrier() -> void:
	const W0 := 0.17
	const W1 := 0.11
	const H := 0.62
	for sg: float in [1.0, -1.0]:
		for i in 5:
			var z0 := -1.0 + i * 0.4
			var z1 := z0 + 0.4
			var lean := 0.16
			var col := Color("b32a26") if i % 2 == 0 else Color("e8e6df")
			var a := Vector3(W0 * sg, -0.12, clampf(z0 - lean, -1, 1) if i > 0 else -1.0)
			var b := Vector3(W0 * sg, -0.12, clampf(z1 - lean, -1, 1) if i < 4 else 1.0)
			var c := Vector3(W1 * sg, H, clampf(z1 + lean, -1, 1) if i < 4 else 1.0)
			var d := Vector3(W1 * sg, H, clampf(z0 + lean, -1, 1) if i > 0 else -1.0)
			_quad("_", a, b, c, d, Vector3(sg, 0.08, 0).normalized(), col)
			if sg > 0:
				_quad("_", d, c, c * Vector3(-1, 1, 1), d * Vector3(-1, 1, 1), Vector3.UP, col)
	for z: float in [-1.0, 1.0]:
		_quad("_", Vector3(-W0, -0.12, z), Vector3(W0, -0.12, z), Vector3(W1, H, z), Vector3(-W1, H, z), Vector3(0, 0, z), Color("d5d2c9"))


## Bồn hoa hộp bê tông trắng 2,3 m (ảnh: phía chân vách đá).
func _planter_box() -> void:
	var w := Color("e4e1d8")
	for sg: float in [1.0, -1.0]:
		_quad("_", Vector3(0.28 * sg, -0.1, -1.15), Vector3(0.28 * sg, -0.1, 1.15), Vector3(0.31 * sg, 0.5, 1.18), Vector3(0.31 * sg, 0.5, -1.18), Vector3(sg, 0, 0), w)
		_quad("_", Vector3(-0.28, -0.1, 1.15 * sg), Vector3(0.28, -0.1, 1.15 * sg), Vector3(0.31, 0.5, 1.18 * sg), Vector3(-0.31, 0.5, 1.18 * sg), Vector3(0, 0, sg), w.darkened(0.05))
		_quad("_", Vector3(0.31 * sg, 0.5, -1.18), Vector3(0.31 * sg, 0.5, 1.18), Vector3(0.23 * sg, 0.5, 1.1), Vector3(0.23 * sg, 0.5, -1.1), Vector3.UP, w)
	_quad("_", Vector3(-0.24, 0.43, -1.1), Vector3(0.24, 0.43, -1.1), Vector3(0.24, 0.43, 1.1), Vector3(-0.24, 0.43, 1.1), Vector3.UP, Color("4f3d2c"))


func _marker() -> void:
	_bar("_", Vector3(-0.07, -0.1, 0), Vector3(0.07, -0.1, 0), 0.14, 0.72, Color("e9e7e0"))
	_bar("_", Vector3(-0.075, 0.62, 0), Vector3(0.075, 0.62, 0), 0.15, 0.2, Color("b32a26"))


## Tường chắn bê tông thấp cạnh đầm nước (đường đắp Phù Long).
func _parapet_block() -> void:
	_bar("_", Vector3(0, -0.15, -1), Vector3(0, -0.15, 1), 0.26, 0.75, Color("d9d6cc"))
	_bar("_", Vector3(0, 0.6, -1), Vector3(0, 0.6, 1), 0.34, 0.1, Color("e4e1d8"))


## Cột điện bê tông 8,5 m, một xà ba sứ.
func _power_pole() -> void:
	var c := Color("aaa79d")
	_limb(Vector3(0, -0.4, 0), Vector3(0, 8.6, 0), 0.19, 0.11, c)
	_bar("_", Vector3(-0.85, 7.9, 0), Vector3(0.85, 7.9, 0), 0.09, 0.1, Color("6f7276"))
	for x: float in [-0.75, 0.0, 0.75]:
		_bar("_", Vector3(x - 0.04, 8.0 if x != 0.0 else 8.6, 0), Vector3(x + 0.04, 8.0 if x != 0.0 else 8.6, 0), 0.08, 0.2, Color("5b3a2c"))


func _lamp_post() -> void:
	var c := Color("8f979d")
	_bar("_", Vector3(-0.16, -0.05, 0), Vector3(0.16, -0.05, 0), 0.32, 0.25, Color("a9a59b"))
	_limb(Vector3(0, 0, 0), Vector3(0, 7.6, 0), 0.095, 0.055, c)
	_limb(Vector3(0, 7.55, 0), Vector3(0.45, 8.12, 0), 0.05, 0.045, c)
	_limb(Vector3(0.45, 8.12, 0), Vector3(1.25, 8.3, 0), 0.045, 0.04, c)


## Biển báo tam giác "nhiều chỗ ngoặt" nền vàng viền đỏ, mặt quay về +Z.
func _curve_sign() -> void:
	for k in 6:
		_bar("_", Vector3(-0.035, k * 0.42 - 0.1, 0), Vector3(0.035, k * 0.42 - 0.1, 0), 0.07, 0.42, Color("b32a26") if k % 2 == 0 else Color("e9e7e0"))
	var y := 2.45
	var tri := func(r: float, z: float, col: Color, n: Vector3) -> void:
		_tri("_", Vector3(-r * 0.866, y + 0.35 - r * 0.5, z), Vector3(r * 0.866, y + 0.35 - r * 0.5, z), Vector3(0, y + 0.35 + r, z), n, col)
	tri.call(0.52, 0.045, Color("b8231f"), Vector3.BACK)
	tri.call(0.36, 0.052, Color("f0c02c"), Vector3.BACK)
	tri.call(0.52, 0.04, Color("8b9094"), Vector3.FORWARD)
	var pts := [Vector2(-0.05, -0.14), Vector2(-0.05, -0.02), Vector2(0.05, 0.05), Vector2(0.05, 0.14), Vector2(-0.02, 0.24)]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var o := (b - a).normalized().orthogonal() * 0.028
		_quad("_", Vector3(a.x - o.x, y + 0.33 + a.y - o.y, 0.058), Vector3(a.x + o.x, y + 0.33 + a.y + o.y, 0.058), Vector3(b.x + o.x, y + 0.33 + b.y + o.y, 0.058), Vector3(b.x - o.x, y + 0.33 + b.y - o.y, 0.058), Vector3.BACK, Color("17171a"))


## Bụi hoa giấy: lõi lá sẫm, thẻ lá xanh phía dưới, thẻ hoa phủ ngoài.
static func _bloom_mesh(r: float, h: float, n: int, size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(0, h * 0.62, 0)
	var rad := Vector3(r, h * 0.8, r)
	Vegetation.crown(st, c, rad * 0.95, 3, 6, 0.0, h * 1.5, 0.0)
	Vegetation.cards(st, c, rad * 0.95, maxi(3, n / 2), size, 0.0, h * 1.4, 11, 0.0)
	Vegetation.cards(st, c + Vector3.UP * h * 0.08, rad * 1.08, n, size * 0.85, 0.0, h * 1.4, 23, 1.0)
	st.index()
	return st.commit()


## Lau sậy khô ven đường: lá mảnh xòe, vài bông xám.
func _reed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 34:
		var a := rng.randf() * TAU
		var root := Vector3(cos(a * 3.1), 0, sin(a * 3.1)) * rng.randf() * 0.4
		var h := rng.randf_range(0.8, 1.9)
		var tip := root + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.2, 0.8) + Vector3.UP * h
		var mid := root.lerp(tip, 0.55) + Vector3.UP * 0.16
		var side := Vector3(-sin(a), 0, cos(a)) * 0.024
		var col := Color("8b8a4e").lerp(Color("b9a771"), rng.randf())
		for v: Vector3 in [root - side, root + side, mid + side, root - side, mid + side, mid - side, mid - side, mid + side, tip]:
			st.set_color(col.darkened(0.45 * (1.0 - v.y / 1.9)))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		if i % 4 == 0: # bông lau
			for q: Vector3 in [Vector3(0.05, 0, 0), Vector3(0, 0, 0.05)]:
				for v: Vector3 in [tip - q + Vector3.DOWN * 0.1, tip + q + Vector3.DOWN * 0.1, tip + Vector3.UP * 0.34]:
					st.set_color(Color("cbbda0"))
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
	st.index()
	return st.commit()


## Ba dây điện võng giữa các cột liền nhau, chia nhóm theo 8 nhịp.
func _wires(poles: Array) -> void:
	for a in range(0, poles.size() - 1, 8):
		_part("CoastWires%d" % a, func() -> void:
			for i in range(a, mini(a + 8, poles.size() - 1)):
				var p: Transform3D = poles[i][0]
				var q: Transform3D = poles[i + 1][0]
				if p.origin.distance_to(q.origin) > 110.0:
					continue
				for x: float in [-0.75, 0.0, 0.75]:
					var u := p * Vector3(x, 8.2 if x != 0.0 else 8.8, 0)
					var v := q * Vector3(x, 8.2 if x != 0.0 else 8.8, 0)
					var last := u
					for s in range(1, 8):
						var t := s / 7.0
						var w := u.lerp(v, t) + Vector3.DOWN * 4.0 * t * (1.0 - t) * 0.75
						_quad("trim", last, w, w + Vector3.UP * 0.035, last + Vector3.UP * 0.035, (w - last).cross(Vector3.UP).normalized(), Color("1d1e20"))
						_quad("trim", last, w, w + Vector3.UP * 0.035, last + Vector3.UP * 0.035, -(w - last).cross(Vector3.UP).normalized(), Color("1d1e20"))
						last = w, ["trim"], {"trim": 300.0})


## Rào, bồn, tường: tường va chạm thấp dọc từng món, gom theo ô 240 m.
func _barrier_hits(lists: Array) -> void:
	var cells := {}
	for list: Array in lists:
		for e: Array in list:
			var t: Transform3D = e[0]
			var key := Vector2i(floori(t.origin.x / 240.0), floori(t.origin.z / 240.0))
			if not cells.has(key):
				cells[key] = PackedVector3Array()
			var a := t * Vector3(0, -0.1, -1.1)
			var b := t * Vector3(0, -0.1, 1.1)
			var up := Vector3.UP * 0.85
			cells[key].append_array([a, b, b + up, a, b + up, a + up])
	for key: Vector2i in cells:
		var body := StaticBody3D.new()
		body.name = "CoastRailBody_%d_%d" % [key.x, key.y]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(cells[key])
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		add_child(body)


# ---------- cột cây số, trạm xe buýt, tên cầu ----------

func _spot(s: float, off: float) -> Transform3D: # +Z dọc đường, +X về bên trái
	var k := clampi(int(s / 4.0), 0, _pt.size() - 2)
	var f := s / 4.0 - k
	var p := _pt[k].lerp(_pt[k + 1], f) + _left[k] * (off + signf(off) * float(road.wide[k]))
	return Transform3D(Basis(_left[k], Vector3.UP, _fwd[k]), p)


func _signs() -> void:
	for e: Dictionary in road.km:
		var side := float(e.side)
		var t := _spot(e.s, side * 8.0)
		t.origin.y = maxf(_ground(t.origin), t.origin.y - 0.5)
		_part("CoastKm%d" % int(e.town), _km_stone.bind(t), ["trim"], {"trim": 160.0})
		for sg: float in [-1.0, 1.0]:
			# Khoảng cách tính theo tim đường tới ngã ba Cái Viềng / Phố Hà Sen, không phải lý trình chính thức.
			var km := roundi((float(road.length) - float(e.s)) / 1000.0) if sg < 0 else roundi(float(e.s) / 1000.0)
			var out := t.basis.z * sg
			_label("ĐT.356", t.origin + out * 0.128 + Vector3.UP * 0.83, out, 0.13, 0.4, Color("f4f4f0"), 40.0)
			_label("CÁI VIỀNG" if sg < 0 else "CÁT BÀ", t.origin + out * 0.128 + Vector3.UP * 0.55, out, 0.085, 0.4, Color("20242a"), 40.0)
			_label("%d km" % km, t.origin + out * 0.128 + Vector3.UP * 0.34, out, 0.15, 0.4, Color("20242a"), 40.0)
	var i := 0
	for e: Dictionary in road.stops:
		i += 1
		var side := float(e.side)
		var t := _spot(e.s, side * 6.75)
		if int(road.focus[clampi(int(float(e.s) / 4.0), 0, _pt.size() - 1)]) == 1:
			continue
		_part("CoastStop%d" % i, _bus_stop.bind(t), ["trim"], {"trim": 220.0})
		for sg: float in [-1.0, 1.0]:
			var out := t.basis.z * sg
			_label("XE BUÝT", t.origin + out * 0.05 + Vector3.UP * 2.62, out, 0.15, 0.56, Color.WHITE, 70.0)
			_label(str(e.name), t.origin + out * 0.05 + Vector3.UP * 2.05, out, 0.1, 0.56, Color("1d3f86"), 45.0)
	for sg: float in [-1.0, 1.0]: # biển tên cầu ở hai đầu cầu
		var b: Array = road.bridges[0]
		var t := _spot(float(b[0]) - 6.0 if sg < 0 else float(b[1]) + 6.0, sg * 7.6)
		_part("CoastBridgeSign%d" % int(sg + 1), _name_board.bind(t), ["trim"], {"trim": 300.0})
		_label("CẦU PHÙ LONG", t.origin + t.basis.z * sg * 0.06 + Vector3.UP * 2.1, t.basis.z * sg, 0.24, 1.6, Color.WHITE, 120.0)


func _km_stone(t: Transform3D) -> void:
	var p := t.origin
	var x := t.basis.x
	_bar("trim", p - x * 0.22 + Vector3.DOWN * 0.3, p + x * 0.22 + Vector3.DOWN * 0.3, 0.25, 1.0, Color("eceae3"))
	_bar("trim", p - x * 0.22 + Vector3.UP * 0.7, p + x * 0.22 + Vector3.UP * 0.7, 0.25, 0.24, Color("2b62a8"))
	_bar("trim", p - x * 0.14 + Vector3.UP * 0.94, p + x * 0.14 + Vector3.UP * 0.94, 0.25, 0.08, Color("2b62a8"))


func _bus_stop(t: Transform3D) -> void:
	var p := t.origin
	var x := t.basis.x
	_bar("trim", p - x * 0.035, p + x * 0.035, 0.07, 2.9, Color("9aa0a4"))
	_bar("trim", p - x * 0.32 + Vector3.UP * 2.3, p + x * 0.32 + Vector3.UP * 2.3, 0.05, 0.6, Color("1f57a6"))
	_bar("trim", p - x * 0.32 + Vector3.UP * 1.8, p + x * 0.32 + Vector3.UP * 1.8, 0.05, 0.5, Color("f2f2ee"))


## Cầu Phù Long: bản mặt cầu, dầm, trụ dưới nước, lan can bê tông và thanh thép.
func _bridge(b: Array) -> void:
	_part("CoastBridge", func() -> void:
		var c := Color("b7b2a5")
		var k0 := int(float(b[0]) / 4.0)
		var k1 := ceili(float(b[1]) / 4.0)
		for k in range(k0, k1):
			var w := half_w + PAVE + 0.35
			for sg: float in [1.0, -1.0]:
				var side := _left[k] * sg
				_quad("concrete", _e(k, sg, w, -1.0), _e(k + 1, sg, w, -1.0), _e(k + 1, sg, w, 0.24), _e(k, sg, w, 0.24), side, c)
				_quad("concrete", _e(k, sg, w - 0.36, 0.24), _e(k + 1, sg, w - 0.36, 0.24), _e(k + 1, sg, w, 0.24), _e(k, sg, w, 0.24), Vector3.UP, c)
				_quad("concrete", _e(k, sg, w - 0.36, 0.1), _e(k + 1, sg, w - 0.36, 0.1), _e(k + 1, sg, w - 0.36, 0.24), _e(k, sg, w - 0.36, 0.24), -side, c)
				for z: float in [0.0, 0.5]:
					var p := _e(k, sg, w - 0.18, 0.24).lerp(_e(k + 1, sg, w - 0.18, 0.24), z)
					_bar("concrete", p - _fwd[k] * 0.09, p + _fwd[k] * 0.09, 0.2, 0.92, Color("d8d4c8"))
				for h: float in [0.42, 0.72]:
					_bar("trim", _e(k, sg, w - 0.18, 0.24 + h), _e(k + 1, sg, w - 0.18, 0.24 + h), 0.08, 0.08, Color("9aa3a8"))
				_solid(_e(k, sg, w - 0.18), _e(k + 1, sg, w - 0.18), _e(k + 1, sg, w - 0.18, 1.2), _e(k, sg, w - 0.18, 1.2))
			_quad("concrete", _e(k, 1.0, w, -1.0), _e(k, -1.0, w, -1.0), _e(k + 1, -1.0, w, -1.0), _e(k + 1, 1.0, w, -1.0), Vector3.DOWN, c.darkened(0.15))
		for f: float in [0.3, 0.55, 0.8]: # ba hàng trụ
			var k := int(lerpf(k0, k1, f))
			var bed := _pt[k] + Vector3.DOWN * (_pt[k].y + 3.2)
			_bar("concrete", _e(k, 1.0, 8.6, -1.75), _e(k, -1.0, 8.6, -1.75), 1.1, 0.75, c)
			for x: float in [-6.4, -2.2, 2.2, 6.4]:
				_drum(Vector2(bed.x, bed.z) + Vector2(_left[k].x, _left[k].z) * x, bed.y, _pt[k].y - 1.7, 0.45, c.darkened(0.05), "concrete"), ["concrete", "trim"], {"concrete": 1500.0, "trim": 350.0})


func _name_board(t: Transform3D) -> void:
	var p := t.origin
	var x := t.basis.x
	for s: float in [-0.7, 0.7]:
		_bar("trim", p + x * (s - 0.04) + Vector3.DOWN * 0.4, p + x * (s + 0.04) + Vector3.DOWN * 0.4, 0.08, 2.2, Color("9aa0a4"))
	_bar("trim", p - x * 0.95 + Vector3.UP * 1.8, p + x * 0.95 + Vector3.UP * 1.8, 0.05, 0.65, Color("1f57a6"))


# ---------- chòi vọng cảnh ----------

func _oct(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 8:
		out.append(c + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
	return out


## Mái bát giác hai tầng, ngói đỏ cong nhẹ, đầu đao hếch, bờ nóc trắng. prof: [bán kính, cao, độ hếch góc].
func _oct_roof(c: Vector2, prof: Array) -> void:
	for i in prof.size() - 1:
		for k in 8:
			var a0 := TAU * (k + 0.5) / 8.0
			for h in 2: # mỗi mặt chia đôi để giữa mặt võng hơn góc
				var q: Array[Vector3] = []
				for e: Array in [[i, h * 0.5], [i, h * 0.5 + 0.5], [i + 1, h * 0.5 + 0.5], [i + 1, h * 0.5]]:
					var r: float = prof[e[0]][0]
					var u := Vector2.from_angle(a0) * r
					var v := Vector2.from_angle(a0 + TAU / 8.0) * r
					var m := c + u.lerp(v, e[1])
					q.append(_v(m, prof[e[0]][1] + (float(prof[e[0]][2]) if e[1] != 0.5 else 0.0)))
				var d := Vector2.from_angle(a0 + TAU / 16.0)
				var rise := (float(prof[i + 1][1]) - float(prof[i][1])) / maxf(float(prof[i][0]) - float(prof[i + 1][0]), 0.1)
				_quad("tile", q[0], q[1], q[2], q[3], Vector3(d.x * rise, 1.0, d.y * rise).normalized(), TILE.darkened(0.06 * (k % 2)))
			var e0 := c + Vector2.from_angle(a0) * float(prof[i][0])
			var e1 := c + Vector2.from_angle(a0) * float(prof[i + 1][0])
			_ridge(_v(e0, float(prof[i][1]) + float(prof[i][2])), _v(e1, float(prof[i + 1][1]) + float(prof[i + 1][2])))
	# Diềm mái và mặt dưới bằng gỗ.
	var r0: float = prof[0][0]
	var y0: float = prof[0][1]
	for k in 8:
		var a := Vector2.from_angle(TAU * (k + 0.5) / 8.0)
		var b := Vector2.from_angle(TAU * (k + 1.5) / 8.0)
		var lift := Vector3.UP * float(prof[0][2])
		var mid := _v(c + (a + b) * 0.5 * r0, y0)
		var out := _d3((a + b).normalized())
		for part: Array in [[_v(c + a * r0, y0) + lift, mid], [mid, _v(c + b * r0, y0) + lift]]:
			_quad("wood", part[0] + Vector3.DOWN * 0.22, part[1] + Vector3.DOWN * 0.22, part[1], part[0], out, Color("7a4530"))
		_tri("wood", _v(c + a * r0 * 0.46, y0 + 0.5), _v(c + b * r0 * 0.46, y0 + 0.5), _v(c, y0 + 0.62), Vector3.DOWN, Color("5f3823"))
		_quad("wood", _v(c + a * r0, y0 - 0.2) + lift, _v(c + b * r0, y0 - 0.2) + lift, _v(c + b * r0 * 0.45, y0 + 0.5), _v(c + a * r0 * 0.45, y0 + 0.5), Vector3.DOWN, Color("6b4029"))


func _ridge(a: Vector3, b: Vector3) -> void:
	var d := (b - a).normalized()
	var n := d.cross(Vector3.UP).normalized() * 0.11
	var u := n.cross(d).normalized() * 0.2
	var w := Color("ded9cc")
	_quad("concrete", a - n + u, a + n + u, b + n + u, b - n + u, u.normalized(), w)
	_quad("concrete", a + n - u * 0.4, b + n - u * 0.4, b + n + u, a + n + u, n.normalized(), w)
	_quad("concrete", a - n - u * 0.4, b - n - u * 0.4, b - n + u, a - n + u, -n.normalized(), w)
	_quad("concrete", a - n - u, a + n - u, a + n + u, a - n + u, -d, w)


func _pavilion(p: Dictionary) -> void:
	var c := Vector2(p.c[0], -float(p.c[1]))
	var y := float(p.y)
	var plaza := Vector2(p.plaza[0], -float(p.plaza[1]))
	# Sân lát đá: tròn (chòi 1, 2) hoặc vuông (chòi 3), viền sẫm.
	if p.has("square"):
		var hw := float(p.square[2]) * 0.5
		_flat("paver", PackedVector2Array([plaza + Vector2(-hw, -hw), plaza + Vector2(hw, -hw), plaza + Vector2(hw, hw), plaza + Vector2(-hw, hw)]), y, Color("c9c2b2"))
	else:
		var r := float(p.plaza[2])
		for ring: Array in [[r, y, Color("8f8a80")], [r - 0.7, y + 0.012, Color("c9c2b2")]]:
			var poly := PackedVector2Array()
			for i in 48:
				poly.append(plaza + Vector2.from_angle(TAU * i / 48.0) * float(ring[0]))
			_flat("paver", poly, ring[1], ring[2])
	# Lối từ đường vào sân.
	var k := clampi(int(float(p.s) / 4.0), 0, _pt.size() - 1)
	var foot := Vector2(_pt[k].x, _pt[k].z)
	var dir := (plaza - foot).normalized()
	var a := foot + dir * (half_w + 1.3)
	var b := plaza - dir * (float(p.plaza[2]) - 0.5 if not p.has("square") else 9.0)
	var o := dir.orthogonal() * 2.6
	var steps := maxi(1, ceili(a.distance_to(b) / 2.0))
	for i in steps:
		var q0 := a.lerp(b, float(i) / steps)
		var q1 := a.lerp(b, float(i + 1) / steps)
		var y0 := lerpf(_pt[k].y - 0.02, y, float(i) / steps)
		var y1 := lerpf(_pt[k].y - 0.02, y, float(i + 1) / steps)
		_quad("paver", _v(q0 - o, y0), _v(q0 + o, y0), _v(q1 + o, y1), _v(q1 - o, y1), Vector3.UP, Color("bdb6a6"))
		_solid(_v(q0 - o, y0), _v(q0 + o, y0), _v(q1 + o, y1), _v(q1 - o, y1))
	# Bệ hai cấp, bậc lên ở bốn mặt.
	var f := y + 0.75
	for tier: Array in [[7.7, y - 0.1, y + 0.45, 7.7], [7.3, y + 0.4, f, 7.3]]:
		var ring := _oct(c, tier[0])
		_flat("stone", ring, tier[2], Color("b3ada0"))
		for i in 8:
			var n := _outward(ring, ring[i], ring[(i + 1) % 8])
			_quad("stone", _v(ring[i], tier[1]), _v(ring[(i + 1) % 8], tier[1]), _v(ring[(i + 1) % 8], tier[2]), _v(ring[i], tier[2]), _d3(n), Color("8f897d"))
			_solid(_v(ring[i], tier[1]), _v(ring[(i + 1) % 8], tier[1]), _v(ring[(i + 1) % 8], tier[2]), _v(ring[i], tier[2]))
	_flat("paver", _oct(c, 7.0), f + 0.012, Color("b58a72"))
	var cols := _oct(c, 6.5)
	for i in 8:
		var c0 := cols[i]
		var c1 := cols[(i + 1) % 8]
		var mid := (c0 + c1) * 0.5
		var n := (mid - c).normalized()
		_round_post(c0, f, f + 4.0, 0.19, 0.34)
		_round_post(c + (c0 - c) * 0.56, f, f + 5.6, 0.22, 0.38)
		_bar("wood", _v(c0, f + 3.55), _v(c1, f + 3.55), 0.16, 0.34, LIM)
		_bar("wood", _v(c0, f + 3.12), _v(c1, f + 3.12), 0.08, 0.1, LIM.lightened(0.06))
		_bar("wood", _v(c0, f + 3.62), _v(c + (c0 - c) * 0.56, f + 3.75), 0.14, 0.26, LIM)
		for s in range(1, 8): # chấn song trang trí dưới xà
			var q := c0.lerp(c1, s / 8.0)
			_bar("wood", _v(q - Vector2(0.03, 0), f + 3.2), _v(q + Vector2(0.03, 0), f + 3.2), 0.05, 0.36, LIM.lightened(0.06))
		if i % 2 == 0: # bốn mặt có bậc
			for s in 4:
				var w := 3.3
				var u := (c1 - c0).normalized() * w * 0.5
				var e := c + n * (7.0 * cos(PI / 8.0) + 0.34 * (4 - s) + 0.05)
				var top := y + 0.15 * (s + 1)
				_block("stone", e, (c1 - c0).normalized(), w, 0.72, y - 0.1, top, Color("a59f92"))
				_solid(_v(e - u - n * 0.36, top), _v(e + u - n * 0.36, top), _v(e + u + n * 0.36, top), _v(e - u + n * 0.36, top))
		else: # bốn mặt có lan can gỗ kèm ghế dài
			_railing(c0, c1, f, LIM.lightened(0.05))
			var u := (c1 - c0).normalized()
			_block("wood", mid - n * 0.42, u, c0.distance_to(c1) - 0.9, 0.42, f + 0.4, f + 0.47, Color("7c4a30"))
			for s: float in [-1.4, 0.0, 1.4]:
				_block("wood", mid - n * 0.42 + u * s, u, 0.1, 0.36, f, f + 0.4, LIM)
	# Bàn đá tròn và ghế giữa chòi.
	_drum(c, f, f + 0.72, 0.28, Color("8f897d"))
	_drum(c, f + 0.72, f + 0.8, 0.85, Color("a7a196"))
	for i in 6:
		_drum(c + Vector2.from_angle(TAU * i / 6.0) * 1.45, f, f + 0.45, 0.2, Color("9a9488"))
	# Cổ diêm giữa hai tầng mái.
	var neck := _oct(c, 4.1)
	for i in 8:
		var q0 := neck[i]
		var q1 := neck[(i + 1) % 8]
		var n := _d3(((q0 + q1) * 0.5 - c).normalized())
		_quad("wood", _v(q0, f + 5.0), _v(q1, f + 5.0), _v(q1, f + 6.5), _v(q0, f + 6.5), n, Color("6d3f29"))
		for s in range(0, 7):
			var m := q0.lerp(q1, s / 7.0) + Vector2(n.x, n.z) * 0.03
			_bar("wood", _v(m - Vector2(0.03, 0), f + 5.3), _v(m + Vector2(0.03, 0), f + 5.3), 0.06, 0.9, Color("8d5637"))
	_oct_roof(c, [[8.9, f + 3.75, 0.42], [7.2, f + 4.25, 0.16], [5.6, f + 4.95, 0.04], [4.0, f + 5.75, 0.0]])
	_oct_roof(c, [[5.6, f + 6.25, 0.36], [4.0, f + 6.95, 0.12], [2.2, f + 8.05, 0.0], [0.28, f + 9.55, 0.0]])
	_drum(c, f + 9.4, f + 9.75, 0.42, Color("ded9cc"))
	_drum(c, f + 9.75, f + 10.35, 0.2, Color("ded9cc"))
	# Bồn hoa tròn, bồn nhỏ, bãi đỗ xe.
	for r: Array in p.rings + p.beds:
		_flower_bed(Vector2(r[0], -float(r[1])), float(r[2]))
	for r: Array in p.pads:
		_parking(r)
	if p.wc != null:
		_toilet(Vector2(p.wc[0], -float(p.wc[1])), foot)
	_balustrade(p)


func _round_post(p: Vector2, y0: float, y1: float, r: float, base: float) -> void:
	_drum(p, y0, y1, r, LIM.lightened(0.04), "wood")
	_drum(p, y0, y0 + 0.24, base, Color("a7a196"))
	for i in 4:
		var a := p + Vector2.from_angle(TAU * i / 4.0) * r
		var b := p + Vector2.from_angle(TAU * (i + 1) / 4.0) * r
		_wall_hit(_v(a, y0), _v(b, y0), 2.4)


func _drum(p: Vector2, y0: float, y1: float, r: float, col: Color, mat := "stone") -> void:
	const N := 14
	var top := PackedVector2Array()
	for i in N:
		var a := Vector2.from_angle(TAU * i / N)
		var b := Vector2.from_angle(TAU * (i + 1) / N)
		top.append(p + a * r)
		_quad(mat, _v(p + a * r, y0), _v(p + b * r, y0), _v(p + b * r, y1), _v(p + a * r, y1), _d3((a + b).normalized()), col)
	_flat(mat, top, y1, col, false)


func _flower_bed(p: Vector2, r: float) -> void:
	var y := _ground(_v(p, 0)) + 0.1
	const N := 28
	var inner := PackedVector2Array()
	for i in N:
		var a := Vector2.from_angle(TAU * i / N)
		var b := Vector2.from_angle(TAU * (i + 1) / N)
		inner.append(p + a * (r - 0.25))
		_quad("concrete", _v(p + a * r, y - 0.4), _v(p + b * r, y - 0.4), _v(p + b * r, y + 0.35), _v(p + a * r, y + 0.35), _d3((a + b).normalized()), Color("d9d5ca"))
		_quad("concrete", _v(p + a * r, y + 0.35), _v(p + b * r, y + 0.35), _v(p + b * (r - 0.25), y + 0.35), _v(p + a * (r - 0.25), y + 0.35), Vector3.UP, Color("d9d5ca"))
		_wall_hit(_v(p + a * r, y - 0.4), _v(p + b * r, y - 0.4), 0.75)
	_flat("soil", inner, y + 0.28, Color("4c4a2c"))


func _parking(r: Array) -> void:
	var c := Vector2(r[0], -float(r[1]))
	var ax := Vector2.from_angle(-float(r[4]))
	var ay := ax.orthogonal()
	var n := maxi(2, ceili(float(r[2]) / 2.0))
	var m := maxi(2, ceili(float(r[3]) / 2.0))
	for i in n:
		for j in m:
			var q := []
			for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var g := c + ax * (e.x / n - 0.5) * float(r[2]) + ay * (e.y / m - 0.5) * float(r[3])
				q.append(_v(g, _ground(_v(g, 0)) + 0.09))
			_road_quad(q[0], q[1], q[2], q[3], Vector2(3, 0), Vector2(3, 0), Vector2(3, 0), Vector2(3, 0), 1.0)
			_solid(q[0], q[1], q[2], q[3])


func _toilet(c: Vector2, face: Vector2) -> void:
	var n := (face - c).normalized()
	var u := n.orthogonal()
	var y := _ground(_v(c, 0)) + 0.1
	_block("wall", c, u, 5.0, 3.4, y - 0.6, y + 2.9, Color("d8cfbd"), true)
	_block("concrete", c, u, 5.6, 4.0, y + 2.9, y + 3.1, Color("9a968c"))
	for s: float in [-1.2, 1.2]:
		_block("trim", c + u * s + n * 1.72, u, 0.95, 0.06, y, y + 2.1, Color("5a3322"))
		_label("NAM" if s < 0 else "NỮ", _v(c + u * s + n * 1.78, y + 2.35), _d3(n), 0.2, 0.8, Color("2a2a2a"), 60.0)


## Lan can đá mép vực: cột đầu tròn cách 2,4 m, tay vịn, con tiện; bám cao độ nền.
func _balustrade(p: Dictionary) -> void:
	var line := PackedVector2Array()
	for q: Array in p.rail:
		line.append(Vector2(q[0], -float(q[1])))
	for _i in 2:
		var r := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			r.append(line[i].lerp(line[i + 1], 0.25))
			r.append(line[i].lerp(line[i + 1], 0.75))
		r.append(line[-1])
		line = r
	var pts := _walk(line, 2.4)
	for i in pts.size():
		var a: Vector2 = pts[i][0]
		var ya := _ground(_v(a, 0)) + 0.05
		_block("stone", a, Vector2.RIGHT, 0.26, 0.26, ya - 0.5, ya + 1.12, STONE)
		_drum(a, ya + 1.12, ya + 1.2, 0.17, STONE)
		_drum(a, ya + 1.2, ya + 1.42, 0.12, STONE.lightened(0.05))
		if i + 1 == pts.size():
			break
		var b: Vector2 = pts[i + 1][0]
		var yb := _ground(_v(b, 0)) + 0.05
		_bar("stone", _v(a, ya - 0.3), _v(b, yb - 0.3), 0.2, 0.42, STONE.darkened(0.08))
		_bar("stone", _v(a, ya + 0.88), _v(b, yb + 0.88), 0.2, 0.14, STONE)
		for s in range(1, 8):
			var q := a.lerp(b, s / 8.0)
			var yy := lerpf(ya, yb, s / 8.0)
			_bar("trim", _v(q - Vector2(0.05, 0), yy + 0.12), _v(q + Vector2(0.05, 0), yy + 0.12), 0.1, 0.76, STONE.lightened(0.04))
		_solid(_v(a, ya - 0.3), _v(b, yb - 0.3), _v(b, yb + 1.1), _v(a, ya + 1.1))


func _pavilion_things(p: Dictionary, leaf_mat: Material, car_mat: Material) -> void:
	var c := Vector2(p.c[0], -float(p.c[1]))
	var bushes := []
	for r: Array in p.rings + p.beds:
		var q := Vector2(r[0], -float(r[1]))
		var rad := float(r[2])
		for ring in range(int(rad / 0.95), -1, -1):
			var rr := ring * 0.95
			if rr > rad - 0.55:
				continue
			var n := maxi(1, int(TAU * rr / 0.95))
			for i in n:
				var g := q + Vector2.from_angle(TAU * i / n + ring) * rr
				var s := _rng.randf_range(0.5, 0.72)
				bushes.append([Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), _v(g, _ground(_v(g, 0)) + 0.36)), [0, 3, 1, 4, 2][ring % 5]])
	_put("CoastBedBush_" + str(p.id), _bloom_mesh(0.95, 0.75, 16, 0.6), bushes, _mats.bloom, 0.0, 420.0)
	# Cọ non và cây cảnh quanh sân, tránh chòi và lối vào.
	var area := PackedVector2Array()
	for q: Array in p.area:
		area.append(Vector2(q[0], -float(q[1])))
	var k := clampi(int(float(p.s) / 4.0), 0, _pt.size() - 1)
	var foot := Vector2(_pt[k].x, _pt[k].z)
	var keep := 11.5 if p.has("square") else maxf(float(p.plaza[2]) + 1.0, 9.5)
	var palms: Array[Transform3D] = []
	for i in 160:
		var g := c + Vector2(_rng.randf_range(-45, 45), _rng.randf_range(-45, 45))
		if palms.size() >= 14 or not Geometry2D.is_point_in_polygon(g, area) or g.distance_to(c) < keep:
			continue
		var ok := Geometry2D.get_closest_point_to_segment(g, foot, c).distance_to(g) > 4.5 and _near_road(g) > 9.5
		for r: Array in p.pads:
			ok = ok and g.distance_to(Vector2(r[0], -float(r[1]))) > maxf(float(r[2]), float(r[3])) * 0.72 + 1.0
		for r: Array in p.rings + p.beds:
			ok = ok and g.distance_to(Vector2(r[0], -float(r[1]))) > float(r[2]) + 0.8
		if p.wc != null:
			ok = ok and g.distance_to(Vector2(p.wc[0], -float(p.wc[1]))) > 5.0
		for t in palms:
			ok = ok and Vector2(t.origin.x, t.origin.z).distance_to(g) > 4.5
		if ok:
			var s := _rng.randf_range(0.5, 0.7)
			palms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), _v(g, _ground(_v(g, 0)) - 0.05)))
	if young_palm and not palms.is_empty():
		Solids.trunks(palms, 0.22, 8.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = young_palm
		mm.instance_count = palms.size()
		for i in palms.size():
			mm.set_instance_transform(i, palms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "CoastPalms_" + str(p.id)
		mmi.multimesh = mm
		mmi.visibility_range_end = 900.0
		add_child(mmi)
	# Xe đỗ và khách ngắm cảnh (trang trí).
	var parked := StreetDetails.new()
	parked.name = "CoastParked_" + str(p.id)
	parked.terrain = terrain
	var cars := []
	var bikes := []
	for r: Array in p.pads:
		var o := Vector2(r[0], -float(r[1]))
		var ax := Vector2.from_angle(-float(r[4]))
		var ay := ax.orthogonal()
		var n := int(float(r[2]) / 2.9)
		for i in n:
			if _rng.randf() < 0.45:
				continue
			var g := o + ax * ((i + 0.5) / n - 0.5) * float(r[2]) + ay * (float(r[3]) * 0.5 - 2.6)
			var y := _ground(_v(g, 0)) + 0.09
			if i == n - 1 or float(r[3]) < 7.5:
				for j in 3:
					var h := g + ax * (j - 1) * 0.75
					bikes.append([Transform3D(Basis(Vector3.UP, atan2(ay.x, ay.y)), _v(h, y)), parked._bike_color(_rng)])
			else:
				cars.append([Transform3D(Basis(Vector3.UP, atan2(ay.x, ay.y)), _v(g, y)), parked._car_color(_rng), _rng.randi_range(0, 2)])
	parked._build_cars(cars, car_mat)
	parked._build_bikes(bikes, car_mat)
	add_child(parked)
	var y := float(p.y)
	Crowd.add_group(_v(c + Vector2(2.9, 2.2), y + 0.77), 2, _rng)
	Crowd.add_group(_v(c + Vector2(-3.1, -1.8), y + 0.77), 3, _rng)
	var n2 := (c - foot).normalized()
	var stand := c + n2.rotated(0.9) * (keep - 2.2)
	Crowd.add_group(_v(stand, _ground(_v(stand, 0)) + 0.11), 2, _rng)
	Crowd.add("nu_vay", PackedVector3Array([_v(c - n2 * (keep - 2.0) + n2.orthogonal() * 4.0, y + 0.01), _v(c - n2 * (keep - 2.0) - n2.orthogonal() * 4.0, y + 0.01)]), 0.0, false, Color("d59ab0"))


func _near_road(g: Vector2) -> float:
	var best := INF
	for q in _pt:
		best = minf(best, Vector2(q.x, q.z).distance_squared_to(g))
	return sqrt(best)


# ---------- lối đi thử của tests/check_catco.gd ----------

func _paths() -> void:
	for a in range(12, _pt.size() - 40, 340): # mỗi đoạn 120 m, rải đều cả tuyến
		var line := PackedVector3Array()
		for k in range(a, a + 30):
			line.append(_e(k, 1.0, 3.0))
		walk_paths.append(["đường ven biển s=%d m" % (a * 4), line])
	for p: Dictionary in road.pavilions:
		var c := Vector2(p.c[0], -float(p.c[1]))
		var k := clampi(int(float(p.s) / 4.0), 0, _pt.size() - 1)
		var foot := Vector2(_pt[k].x, _pt[k].z)
		var y := float(p.y)
		# Từ mép đường vào sân, vòng tới mặt có bậc gần nhất rồi lên chòi.
		var best := c + Vector2.from_angle(TAU / 8.0) * 9.0
		for i in range(0, 8, 2):
			var q := c + Vector2.from_angle(TAU * (i + 1) / 8.0) * 9.0
			if q.distance_to(foot) < best.distance_to(foot):
				best = q
		var n := (best - c).normalized()
		var d := (c - foot).normalized()
		walk_paths.append([str(p.name), PackedVector3Array([_v(foot + d * 4.0, _pt[k].y), _v(foot + d * 8.0, lerpf(_pt[k].y, y, 0.1)), _v(best, y), _v(c + n * 7.95, y + 0.15), _v(c + n * 6.6, y + 0.75), _v(c + n * 2.6, y + 0.77)])])
