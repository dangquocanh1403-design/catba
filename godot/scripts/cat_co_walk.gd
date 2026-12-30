class_name CatCoWalk
extends MeshKit
## Đường đi bộ ven biển Cát Cò 1 – Cát Cò 3, bậc thang, sân quay xe, bệ bê tông, hồ bơi và Cầu Mây (data/cat_co_walk.json,
## tools/cat_co.py). DỮ LIỆU: tuyến OSM / ảnh vệ tinh Esri, số bậc OSM. ESTIMATED: cao độ, bề rộng.
## KIỂU DÁNG theo ảnh chụp công khai: lan can bê tông giả gỗ hai thanh ngang phía biển, mặt bê tông, kè đá xếp dưới sân hồ bơi,
## lan can trắng con tiện, cầu trên cao có dầm thép giữa các tòa Flamingo. TRANG TRÍ: chòi lá, cây bụi, ống trượt (dáng gần đúng).

const CONCRETE := Color("c3b8a4") # mặt đường men vách: bê tông ngả màu cát (video)
const BRICK := Color("a5654d") # đoạn gạch đỏ xuống Cát Cò 3 (video)
const WET := Color("75726c") # chân tường biển sẫm vì sóng
const SETT := Color("b59a86")
const STONE := Color("96938c")
const CAP := Color("d6d1c4")
const LOG := Color("7d6b58")
const WHITE := Color("eeece4")
const STEP_COL := Color("bdb4a3")
const RAIL_GAP := 2.0 # m giữa hai cọc lan can

var data := {}
var walk_paths: Array = [] # [tên, PackedVector3Array] cho tests/check_walk.gd
var _posts: Array[Transform3D] = []
var _rails: Array[Transform3D] = []
var _lanes: Array = [] # [tim (x, z), nửa bề rộng, điểm gốc]
var _lane := -1
var _posts_red: Array[Transform3D] = []
var _rails_red: Array[Transform3D] = []
var _balusters: Array[Transform3D] = []
# Chỗ chừa lối trên lan can: [điểm, bán kính]. Sàn lên cầu trượt nối vào cầu thang 86 bậc.
const RAIL_OPEN := [[Vector3(490.0, 11.6, 1162.7), 1.5]]


static func load_data() -> Dictionary:
	if not FileAccess.file_exists("res://data/cat_co_walk.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/cat_co_walk.json"))


func build(roads: Array, pool_mat: Material, leaf_mat: Material) -> void:
	data = load_data()
	if data.is_empty() or terrain.fine.is_empty():
		return
	var mats := {
		"concrete": Pbr.surface(12.0, 2.6, 0.9, 0.9),
		"sett": Pbr.surface(6.0, 1.9, 1.0, 0.85),
		"brick": Pbr.surface(6.0, 0.85, 0.8, 0.85),
		"stone": Pbr.surface(11.0, 2.4, 1.0, 0.92),
		"plain": Pbr.surface(Pbr.L_PLASTER, 2.5, 0.5, 0.75, true),
		"steel": Pbr.surface(Pbr.L_PLASTER, 3.0, 0.2, 0.5),
		"pool": pool_mat,
	}
	_begin(mats.keys())
	for s in data.segments: # tim và bề rộng mọi lối đi, để lan can không chắn ngang lối khác
		var line := PackedVector2Array()
		for p in s.pts:
			line.append(Vector2(p[0], -float(p[1])))
		_lanes.append([line, float(s.width) * 0.5, s.pts])
	for k in data.segments.size():
		_lane = k
		_segment(data.segments[k])
	_platform(data.bay, "concrete", Color("77777a"), 0.9, [Vector2(508, -1036), Vector2(520, -1060)])
	_platform(data.terrace, "concrete", CONCRETE.darkened(0.12), 0.0, [])
	_lookout()
	_revetment()
	_sea_wall()
	_pool()
	_sky_bridge(roads)
	_marks()
	_finish(mats, "Walk", 2600.0)
	var wood := Pbr.surface(Pbr.L_BARK, 0.8, 0.9, 0.95)
	_instances("RailPosts", _cylinder(0.095, 0.085, 1.2, 7, Vector3(0, 0.45, 0), Basis()), _posts, wood, LOG, 420.0)
	_instances("RailLogs", _cylinder(0.062, 0.055, 1.0, 6, Vector3.ZERO, Basis(Vector3.FORWARD, PI * 0.5)), _rails, wood, LOG.lightened(0.06), 420.0)
	_instances("RailPostsRed", _cylinder(0.095, 0.085, 1.2, 7, Vector3(0, 0.45, 0), Basis()), _posts_red, wood, BRICK, 420.0)
	_instances("RailLogsRed", _cylinder(0.062, 0.055, 1.0, 6, Vector3.ZERO, Basis(Vector3.FORWARD, PI * 0.5)), _rails_red, wood, BRICK.lightened(0.06), 420.0)
	_instances("Balusters", _cylinder(0.05, 0.075, 0.62, 6, Vector3(0, 0.36, 0), Basis()), _balusters, mats.plain, WHITE, 260.0)
	_shrubs(leaf_mat)


# ---------- dựng khối ----------

func _segment(s: Dictionary) -> void:
	var line := PackedVector3Array()
	for p in s.pts:
		line.append(Vector3(p[0], p[2], -float(p[1])))
	walk_paths.append([str(s.id), line])
	var half: Variant = float(s.width) * 0.5
	if s.has("w"): # bề rộng đổi dọc đường (chiếu nghỉ hình quạt, đoạn mở rộng)
		half = PackedFloat32Array()
		for w in s.w:
			half.append(float(w) * 0.5)
	var steps: bool = s.kind == "steps"
	var e := _edges(line, half)
	var left: PackedVector3Array = e[0]
	var right: PackedVector3Array = e[1]
	var mat := "sett" if s.has("sett") else "concrete"
	var col := SETT if s.has("sett") else CONCRETE
	var brick := float(s.get("brick", INF)) # từ mét này trở đi lát gạch đỏ
	var run := 0.0
	var sea := float(s.sea)
	for i in range(1, line.size()):
		run += line[i - 1].distance_to(line[i])
		_solid(left[i - 1], right[i - 1], right[i], left[i])
		if not steps:
			_quad("brick" if run > brick else mat, left[i - 1], right[i - 1], right[i], left[i], Vector3.UP, BRICK if run > brick else col)
	if steps:
		_steps(line, s.edges, float(s.width) * 0.5, BRICK if s.has("brick") else STEP_COL)
	# Hai mép: gờ bê tông 12 cm rồi kè đá xuống tới đất; mỏm đá đầu bãi có tường choãi chân phía biển.
	for side in [1.0, -1.0]:
		var edge: PackedVector3Array = left if side > 0.0 else right
		var batter := float(s.get("batter", 0.0)) if side == sea else 0.0
		run = 0.0
		for i in range(1, line.size()):
			run += line[i - 1].distance_to(line[i])
			var a := edge[i - 1]
			var b := edge[i]
			var out := (a - line[i - 1]).normalized()
			var out_b := (b - line[i]).normalized()
			var ga := minf(_ground(a + out * 0.35), _ground(a)) - 0.35
			var gb := minf(_ground(b + out_b * 0.35), _ground(b)) - 0.35
			if batter > 0.0:
				ga = minf(ga, _ground(a + out * 2.0) - 0.4)
				gb = minf(gb, _ground(b + out_b * 2.0) - 0.4)
			var ya := a.y + (0.17 if steps else 0.0)
			var yb := b.y + (0.17 if steps else 0.0)
			var n := Vector3(out.x, 0, out.z).normalized()
			var ka := minf(ya - 0.14, a.y - 0.14)
			var kb := minf(yb - 0.14, b.y - 0.14)
			var edge_col := BRICK.darkened(0.15) if run > brick else (col if not s.has("sett") else CAP)
			_quad("concrete", Vector3(a.x, ya, a.z), Vector3(b.x, yb, b.z), Vector3(b.x, kb, b.z), Vector3(a.x, ka, a.z), n, edge_col)
			if ga < ka or gb < kb:
				var fa := Vector3(a.x, minf(ga, ka), a.z) + out * batter * maxf(ka - ga, 0.0)
				var fb := Vector3(b.x, minf(gb, kb), b.z) + out_b * batter * maxf(kb - gb, 0.0)
				_quad("stone", Vector3(a.x, ka, a.z), Vector3(b.x, kb, b.z), fb, fa, (n + Vector3.UP * batter).normalized(), STONE)
	match str(s.rail):
		"log":
			if not steps:
				_kerb(left if sea > 0.0 else right, line)
			_log_rail(line, _inset(half, 0.12), sea, brick)
		"log2":
			_log_rail(line, _inset(half, 0.08), 1.0, brick)
			_log_rail(line, _inset(half, 0.08), -1.0, brick)
		"white":
			_white_rail(line, _inset(half, 0.14), sea, s.get("gate", []))


## Đoạn lan can a-b có chắn ngang một lối đi khác cùng cao độ không.
func _blocks(a: Vector3, b: Vector3) -> bool:
	for o: Array in RAIL_OPEN:
		if Geometry3D.get_closest_point_to_segment(o[0], a, b).distance_to(o[0]) < float(o[1]):
			return true
	for k in _lanes.size():
		if k == _lane:
			continue
		var line: PackedVector2Array = _lanes[k][0]
		for t in [0.0, 0.33, 0.67, 1.0]:
			var p := a.lerp(b, t)
			var q := Vector2(p.x, p.z)
			for i in line.size():
				if q.distance_squared_to(line[i]) < pow(float(_lanes[k][1]) - 0.05, 2.0) and absf(float(_lanes[k][2][i][2]) - p.y) < 1.6:
					return true
	return false


func _inset(half: Variant, d: float) -> Variant:
	if half is float:
		return half - d
	var r := PackedFloat32Array()
	for v in half:
		r.append(v - d)
	return r


## Bậc thật: mỗi bậc một mặt ngang và một mặt đứng; tọa độ mép bậc theo số bậc OSM.
func _steps(line: PackedVector3Array, edges: Array, half: float, col: Color) -> void:
	var s := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		s.append(s[i - 1] + Vector2(line[i].x - line[i - 1].x, line[i].z - line[i - 1].z).length())
	var at := func(t: float) -> Vector3:
		var i := clampi(s.bsearch(t), 1, s.size() - 1)
		return line[i - 1].lerp(line[i], clampf((t - s[i - 1]) / maxf(s[i] - s[i - 1], 0.0001), 0.0, 1.0))
	var up := line[line.size() - 1].y > line[0].y
	for k in range(1, edges.size()):
		var piece := PackedVector3Array([at.call(edges[k - 1])])
		for i in s.size():
			if s[i] > float(edges[k - 1]) + 0.02 and s[i] < float(edges[k]) - 0.02:
				piece.append(line[i])
		piece.append(at.call(edges[k]))
		var y0 := piece[0].y
		var y1 := piece[piece.size() - 1].y
		var y := maxf(y0, y1)
		var e := _edges(piece, half)
		var l: PackedVector3Array = e[0]
		var r: PackedVector3Array = e[1]
		var shade := col.darkened(0.06 * (k % 2))
		for i in range(1, piece.size()):
			_quad("concrete", _y(l[i - 1], y), _y(r[i - 1], y), _y(r[i], y), _y(l[i], y), Vector3.UP, shade)
		var f := 0 if up else piece.size() - 1
		var d := piece[1] - piece[0] if up else piece[piece.size() - 2] - piece[piece.size() - 1]
		d.y = 0
		_quad("concrete", _y(l[f], y), _y(r[f], y), _y(r[f], minf(y0, y1)), _y(l[f], minf(y0, y1)), -d.normalized(), shade.darkened(0.28))


func _y(p: Vector3, y: float) -> Vector3:
	return Vector3(p.x, y, p.z)


# ---------- lan can ----------

## Điểm cách tim `off` về phía side, chia đều theo khoảng RAIL_GAP.
func _along(line: PackedVector3Array, off: Variant, side: float, gap: float) -> PackedVector3Array:
	var raw: PackedVector3Array = _edges(line, off)[0 if side > 0.0 else 1]
	var e := PackedVector3Array()
	for i in raw.size(): # góc trong của chỗ rẽ gấp: bỏ các điểm bị gập ngược vào giữa lối đi
		var need: float = (off if off is float else off[i]) * 0.93
		var ok := true
		for c in line:
			if Vector2(c.x - raw[i].x, c.z - raw[i].z).length() < need:
				ok = false
				break
		if ok:
			e.append(raw[i])
	if e.size() < 2:
		return e
	var s := 0.0
	for i in range(1, e.size()):
		s += e[i - 1].distance_to(e[i])
	var n := maxi(1, roundi(s / gap))
	var out := PackedVector3Array([e[0]])
	var want := s / n
	var run := 0.0
	for i in range(1, e.size()):
		var len := e[i - 1].distance_to(e[i])
		while run + len >= want * out.size() - 0.001 and out.size() < n:
			out.append(e[i - 1].lerp(e[i], (want * out.size() - run) / maxf(len, 0.0001)))
		run += len
	out.append(e[e.size() - 1])
	return out


func _kerb(edge: PackedVector3Array, line: PackedVector3Array) -> void:
	for i in range(1, edge.size()):
		var a := edge[i - 1].lerp(line[i - 1], 0.1)
		var b := edge[i].lerp(line[i], 0.1)
		var ao := edge[i - 1]
		var bo := edge[i]
		var up := Vector3.UP * 0.13
		_quad("concrete", ao + up, bo + up, b + up, a + up, Vector3.UP, CAP.darkened(0.12))
		var n := (a - ao).normalized()
		_quad("concrete", a, b, b + up, a + up, n, CAP.darkened(0.2))
		_quad("concrete", ao, bo, bo + up, ao + up, -n, CAP.darkened(0.2))


## Lan can bê tông giả gỗ; từ mét `brick` trở đi sơn đỏ gạch (video, phía Cát Cò 3).
func _log_rail(line: PackedVector3Array, off: Variant, side: float, brick := INF) -> void:
	var p := _along(line, off, side, RAIL_GAP)
	for i in p.size():
		var turn := fposmod(p[i].x * 3.7 + p[i].z * 1.9, TAU)
		var red := i * RAIL_GAP > brick
		var open_before := i > 0 and _blocks(p[i - 1], p[i])
		var open_after := i < p.size() - 1 and _blocks(p[i], p[i + 1])
		if not ((open_before or i == 0) and (open_after or i == p.size() - 1)) or p.size() == 1:
			(_posts_red if red else _posts).append(Transform3D(Basis(Vector3.UP, turn), p[i]))
		if i > 0 and not open_before:
			for h in [0.52, 0.93]:
				_beam(p[i - 1] + Vector3.UP * h, p[i] + Vector3.UP * (h + 0.012 * sin(turn * 5.0)), _rails_red if red else _rails)
			_wall_hit(p[i - 1], p[i], 1.1)


func _beam(a: Vector3, b: Vector3, list: Array[Transform3D]) -> void:
	var d := b - a
	var x := d.normalized()
	var z := x.cross(Vector3.UP).normalized()
	list.append(Transform3D(Basis(x * (d.length() + 0.16), z.cross(x), z), (a + b) * 0.5))


## Lan can trắng con tiện trên kè đá quanh sân hồ bơi.
func _white_rail(line: PackedVector3Array, off: Variant, side: float, gate: Array) -> void:
	var p := _along(line, off, side, 2.4)
	var open: Array[bool] = [] # open[i]: đoạn từ trụ i - 1 tới trụ i để trống
	for i in p.size():
		open.append(i == 0 or (gate.size() == 2 and Vector2(gate[0], -float(gate[1])).distance_to(Vector2(p[i].x + p[i - 1].x, p[i].z + p[i - 1].z) * 0.5) < 2.4) or _blocks(p[i - 1], p[i]))
	for i in p.size():
		if open[i] and (i == p.size() - 1 or open[i + 1]): # trụ không đỡ đoạn nào: đứng trơ giữa lối xuống bãi
			continue
		_bar("plain", p[i] + Vector3(-0.14, 0, 0), p[i] + Vector3(0.14, 0, 0), 0.28, 0.95, WHITE)
		if open[i]:
			continue
		_bar("plain", p[i - 1], p[i], 0.2, 0.08, WHITE)
		_bar("plain", p[i - 1] + Vector3.UP * 0.72, p[i] + Vector3.UP * 0.72, 0.2, 0.1, WHITE)
		_wall_hit(p[i - 1], p[i], 1.1)
		for k in range(1, 9):
			_balusters.append(Transform3D(Basis(), p[i - 1].lerp(p[i], k / 9.0)))


# ---------- sân, bệ, chòi ngắm cảnh ----------

func _ring(o: Dictionary) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p in o.ring:
		r.append(Vector2(p[0], -float(p[1])))
	return r


## Sân phẳng có tường kè; cạnh nào đất thấp hơn hẳn thì xây lan can đá cao `wall`, chừa lối ở các điểm `gates`.
func _platform(o: Dictionary, mat: String, col: Color, wall: float, gates: Array) -> void:
	var ring := _ring(o)
	var y := float(o.y)
	_flat(mat, ring, y + 0.02, col)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := _outward(ring, a, b)
		var m := maxi(1, roundi(a.distance_to(b) / 1.5))
		for k in m:
			var p := a.lerp(b, float(k) / m)
			var q := a.lerp(b, float(k + 1) / m)
			var gp := terrain.height_at(p.x + n.x * 0.5, p.y + n.y * 0.5) - 0.4
			var gq := terrain.height_at(q.x + n.x * 0.5, q.y + n.y * 0.5) - 0.4
			if minf(gp, gq) > y - 0.1:
				continue
			_quad("stone", Vector3(p.x, y + 0.02, p.y), Vector3(q.x, y + 0.02, q.y), Vector3(q.x, minf(gq, y), q.y), Vector3(p.x, minf(gp, y), p.y), Vector3(n.x, 0, n.y), STONE)
			var mid := (p + q) * 0.5
			var drop := y - terrain.height_at(mid.x + n.x * 2.5, mid.y + n.y * 2.5)
			var open := false
			for g: Vector2 in gates:
				open = open or mid.distance_to(Vector2(g.x, -g.y)) < 3.4
			if wall > 0.0 and drop > 1.2 and not open:
				var u := Vector3(p.x - n.x * 0.16, y, p.y - n.y * 0.16)
				var w := Vector3(q.x - n.x * 0.16, y, q.y - n.y * 0.16)
				_bar("stone", u, w, 0.3, wall, STONE)
				_bar("concrete", u + Vector3.UP * wall, w + Vector3.UP * wall, 0.4, 0.09, CAP)
				_wall_hit(u, w, 1.1)


## Bệ ngắm cảnh cạnh đường ven vách (thấy trên ảnh Esri): sàn bê tông, lan can giả gỗ phía không giáp lối đi.
func _lookout() -> void:
	var ring := _ring(data.lookout)
	var y := float(data.lookout.y)
	_flat("concrete", ring, y + 0.012, CONCRETE.lightened(0.12))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := _outward(ring, a, b)
		var ga := terrain.height_at(a.x + n.x * 0.5, a.y + n.y * 0.5) - 0.4
		var gb := terrain.height_at(b.x + n.x * 0.5, b.y + n.y * 0.5) - 0.4
		_quad("stone", Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, minf(gb, y), b.y), Vector3(a.x, minf(ga, y), a.y), Vector3(n.x, 0, n.y), STONE)
		var m := maxi(1, roundi(a.distance_to(b) / RAIL_GAP))
		for k in m:
			var p := a.lerp(b, float(k) / m) - n * 0.15
			var q := a.lerp(b, float(k + 1) / m) - n * 0.15
			if _path_gap((p + q) * 0.5) < 2.6:
				continue
			_posts.append(Transform3D(Basis(), Vector3(p.x, y, p.y)))
			_posts.append(Transform3D(Basis(), Vector3(q.x, y, q.y)))
			for h in [0.52, 0.93]:
				_beam(Vector3(p.x, y + h, p.y), Vector3(q.x, y + h, q.y), _rails)
			_wall_hit(Vector3(p.x, y, p.y), Vector3(q.x, y, q.y), 1.1)


func _path_gap(p: Vector2) -> float:
	var best := INF
	for w in walk_paths:
		for v: Vector3 in w[1]:
			best = minf(best, Vector2(v.x, v.z).distance_to(p))
	return best


# ---------- kè, tường biển, bệ thấp đầu bãi Cát Cò 1 (vị trí: Esri; hình dáng: hai video; cao độ ESTIMATED) ----------

## Kè bê tông nghiêng dưới lối đi: vai kè nối liền mép lối đi, mặt dốc một màu có khe co giãn, bờ thấp dưới chân rồi tường đứng
## xuống nước/cát; hai đầu là tường cánh che mép đất.
func _revetment() -> void:
	var o: Dictionary = data.revet
	var y := float(o.y)
	var rows := [[], [], []] # mép trên, chân kè, mép ngoài bờ thấp
	for i in o.top.size():
		rows[0].append(Vector3(o.top[i][0], o.top[i][2], -float(o.top[i][1])))
		rows[1].append(Vector3(o.toe[i][0], y, -float(o.toe[i][1])))
		rows[2].append(Vector3(o.ledge[i][0], y, -float(o.ledge[i][1])))
	var at := func(row: Array, t: float) -> Vector3:
		var f := clampf(t, 0.0, 1.0) * (row.size() - 1)
		var i := mini(int(f), row.size() - 2)
		return row[i].lerp(row[i + 1], f - i)
	# Mép phía biển của lối đi, để vai kè bám đúng theo đường cong của nó.
	var brim := PackedVector3Array()
	for s in data.segments:
		if str(s.id).begins_with("way/627332737"):
			var path := PackedVector3Array()
			for p in s.pts:
				path.append(Vector3(p[0], p[2], -float(p[1])))
			brim = _edges(path, float(s.width) * 0.5)[0 if float(s.sea) > 0.0 else 1]
	var side_of := func(p: Vector3) -> Vector3: # điểm gần nhất trên mép lối đi
		var best := brim[0]
		for i in range(1, brim.size()):
			var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, brim[i].y, p.z), brim[i - 1], brim[i])
			if Vector2(q.x - p.x, q.z - p.z).length() < Vector2(best.x - p.x, best.z - p.z).length():
				best = q
		return best
	var n := 28
	var dry := CONCRETE.darkened(0.10)
	var damp := CONCRETE.darkened(0.30)
	var cols: Array = []
	for k in n + 1:
		var t := float(k) / n
		var a: Vector3 = at.call(rows[0], t)
		var e: Vector3 = side_of.call(a)
		a.y = e.y - 0.02
		cols.append([e + Vector3.DOWN * 0.02, a, at.call(rows[1], t), at.call(rows[2], t)])
	for k in n:
		var p: Array = cols[k]
		var q: Array = cols[k + 1]
		var nrm: Vector3 = (Vector3(q[1]) - Vector3(p[1])).cross(Vector3(p[2]) - Vector3(p[1])).normalized()
		nrm = nrm if nrm.y > 0.0 else -nrm
		_quad("concrete", p[0], q[0], q[1], p[1], Vector3.UP, CONCRETE.darkened(0.05))
		_solid(p[0], q[0], q[1], p[1])
		for r in 6: # khô ở trên, ẩm dần xuống chân: chuyển màu đều, không thành ô
			var f0 := r / 6.0
			var f1 := (r + 1) / 6.0
			var c0 := dry.lerp(damp, f0 * f0)
			var c1 := dry.lerp(damp, f1 * f1)
			_quad4("concrete", [Vector3(p[1]).lerp(p[2], f0), Vector3(q[1]).lerp(q[2], f0), Vector3(q[1]).lerp(q[2], f1), Vector3(p[1]).lerp(p[2], f1)], [nrm, nrm, nrm, nrm], [c0, c0, c1, c1])
		_quad("concrete", p[2], q[2], q[3], p[3], Vector3.UP, damp)
		var o2: Vector3 = (Vector3(p[3]) - Vector3(p[2])).normalized()
		_quad("stone", p[3], q[3], _y(q[3], -1.6), _y(p[3], -1.6), Vector3(o2.x, 0, o2.z), WET)
		_solid(p[1], q[1], q[2], p[2])
		_solid(p[2], q[2], q[3], p[3])
		_solid(p[3], q[3], _y(q[3], -1.6), _y(p[3], -1.6))
		if k % 4 == 0 and k > 0: # khe co giãn giữa các tấm đổ bê tông
			var u: Vector3 = (Vector3(q[1]) - Vector3(p[1])).normalized() * 0.02
			var lift := nrm * 0.012
			_quad("concrete", Vector3(p[1]) - u + lift, Vector3(p[1]) + u + lift, Vector3(p[2]) + u + lift, Vector3(p[2]) - u + lift, nrm, damp.darkened(0.35))
	# Tường cánh hai đầu: mặt trên rộng 1,3 m theo dốc kè, cao hơn mặt kè một gờ, chân cắm xuống dưới đất.
	for s in [0, n]:
		var c: Array = cols[s]
		var away: Vector3 = Vector3(c[1]) - Vector3(cols[1 if s == 0 else n - 1][1])
		away = Vector3(away.x, 0, away.z).normalized() * 1.3
		var up := Vector3.UP * 0.16
		for i in 3:
			var a: Vector3 = Vector3(c[i]) + up
			var b: Vector3 = Vector3(c[i + 1]) + up
			_quad("concrete", a, b, b + away, a + away, Vector3.UP, CAP.darkened(0.1))
			_quad("concrete", a, b, b - up * 1.5, a - up * 1.5, -away.normalized(), CAP.darkened(0.2))
			_quad("stone", a + away, b + away, _y(b + away, -1.6), _y(a + away, -1.6), away.normalized(), STONE)
			_solid(a, b, b + away, a + away)
			_solid(a + away, b + away, _y(b + away, -1.6), _y(a + away, -1.6))
		var tip: Vector3 = Vector3(c[3]) + up
		var front: Vector3 = (Vector3(c[3]) - Vector3(c[2])).normalized()
		_quad("stone", tip, tip + away, _y(tip + away, -1.6), _y(tip, -1.6), front, WET)
		_solid(tip, tip + away, _y(tip + away, -1.6), _y(tip, -1.6))


## Tường biển thấp trước bãi nhỏ và bệ phía nam, có bậc xuống biển; gờ đá chạy giữa chân tường sân hồ bơi.
func _sea_wall() -> void:
	var o: Dictionary = data.outer
	var y := float(o.y)
	var line := PackedVector3Array()
	for p in o.line:
		line.append(Vector3(p[0], y, -float(p[1])))
	var gate := Vector2(o.stairs[0], -float(o.stairs[1]))
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var d := (b - a).normalized()
		var out := Vector3(-d.z, 0, d.x) # phía biển (đường vẽ từ bắc xuống nam, biển ở phía đông)
		if out.x < 0.0:
			out = -out
		var foot := -1.7
		# Cắt đúng hai mép bậc xuống biển để tường không hở, không trùm lên bậc.
		var g0 := Vector3(gate.x, y, gate.y)
		var len := a.distance_to(b)
		var at_gate := (g0 - a).dot(d)
		var marks := PackedFloat32Array([0.0, len])
		if at_gate > 0.0 and at_gate < len and (a + d * at_gate).distance_to(g0) < 2.0:
			marks = PackedFloat32Array([0.0, at_gate - 2.6, at_gate + 2.6, len])
		for c in range(0, marks.size(), 2):
			var p := a + d * marks[c]
			var q := a + d * marks[c + 1]
			var w := out * 0.55
			_quad("stone", p + w + out * 0.45 + Vector3.DOWN * (y - foot), q + w + out * 0.45 + Vector3.DOWN * (y - foot), q + w, p + w, (out + Vector3.UP * 0.12).normalized(), WET)
			_quad("stone", p - w, q - w, _y(q - w, 0.6), _y(p - w, 0.6), -out, STONE.darkened(0.1))
			_quad("concrete", p - w, q - w, q + w, p + w, Vector3.UP, CONCRETE.darkened(0.22))
			for e in [[p, -d], [q, d]]: # bịt hai đầu đoạn tường
				var o0: Vector3 = e[0]
				_quad("stone", o0 - w, o0 + w, _y(o0 + w + out * 0.45, foot), _y(o0 - w, foot), e[1], WET)
			_solid(p - w, q - w, q + w, p + w)
			_solid(p + w, q + w, _y(q + w, foot), _y(p + w, foot))
			_solid(p - w, q - w, _y(q - w, 0.6), _y(p - w, 0.6))
	# Bậc xuống biển ở giữa tường: 9 bậc, rộng 5 m.
	var g := Vector3(gate.x, 0, gate.y)
	var dir := (line[2] - line[1]).normalized()
	var sea := Vector3(-dir.z, 0, dir.x)
	sea = sea if sea.x > 0.0 else -sea
	for k in 9:
		var top := y - 0.2 * k
		var c := g + sea * (-0.8 + 0.34 * k)
		var e := g + sea * (-0.8 + 0.34 * (k + 1))
		var h := dir * 2.6
		_quad("concrete", _y(c - h, top), _y(c + h, top), _y(e + h, top), _y(e - h, top), Vector3.UP, STEP_COL.darkened(0.15 + 0.05 * (k % 2)))
		_quad("concrete", _y(e - h, top), _y(e + h, top), _y(e + h, top - 0.2 if k < 8 else -1.7), _y(e - h, top - 0.2 if k < 8 else -1.7), sea, STEP_COL.darkened(0.4))
		for s in [1.0, -1.0]:
			_quad("stone", _y(c + h * s, top), _y(e + h * s, top), _y(e + h * s, -1.7), _y(c + h * s, -1.7), dir * s, WET)
	var hi := _y(g - sea * 0.8, y)
	var lo := _y(g + sea * 2.26, y - 1.8)
	_solid(hi - dir * 2.6, hi + dir * 2.6, lo + dir * 2.6, lo - dir * 2.6)
	# Gờ đá ngang lưng tường sân hồ bơi, phía bãi nhỏ (video: người đứng dọc gờ này).
	for s in data.segments:
		if not s.has("gate"):
			continue
		var path := PackedVector3Array()
		for p in s.pts:
			if float(p[1]) > -1111.0:
				path.append(Vector3(p[0], 2.45, -float(p[1])))
		var e: PackedVector3Array = _edges(path, float(s.width) * 0.5 + 0.55)[0 if float(s.sea) > 0.0 else 1]
		for i in range(1, e.size()):
			var mid := (e[i - 1] + e[i]) * 0.5
			if Vector2(mid.x, mid.z).distance_to(Vector2(s.gate[0], -float(s.gate[1]))) < 3.4:
				continue
			_bar("stone", _y(e[i - 1], 1.2), _y(e[i], 1.2), 1.1, 1.25, STONE.darkened(0.08))
			var n := (e[i] - e[i - 1]).normalized()
			n = Vector3(-n.z, 0, n.x) * 0.55
			_solid(e[i - 1] - n, e[i] - n, e[i] + n, e[i - 1] + n)


## Mốc nhỏ thấy trong video: biển vàng đỏ ở mũi đá, cột trắng nhiều tầng cạnh sân quay xe (vị trí gần đúng).
func _marks() -> void:
	var tip := Vector3(583.0, 0, 1431.0)
	tip.y = _ground(tip)
	_bar("steel", tip + Vector3(-0.06, 0, 0), tip + Vector3(0.06, 0, 0), 0.12, 1.5, Color("8d8f92"))
	_bar("steel", tip + Vector3(-0.35, 1.4, 0), tip + Vector3(0.35, 1.4, 0), 0.5, 0.5, Color("e3b71f"))
	_bar("steel", tip + Vector3(-0.35, 1.9, 0), tip + Vector3(0.35, 1.9, 0), 0.5, 0.28, Color("c8402f"))
	var c := Vector3(533.2, float(data.bay.y), 1043.0)
	for k in 6:
		var r := 0.75 - 0.08 * k
		var y := c.y + 1.25 * k
		var o := Vector3(0.18 * (1.0 if k % 2 else -1.0), 0, 0)
		_bar("plain", c + o + Vector3(-r, y - c.y + 0.1, 0), c + o + Vector3(r, y - c.y + 0.1, 0), 0.5, 0.95, WHITE)
	_bar("plain", c + Vector3(-0.15, 0, 0), c + Vector3(0.15, 0, 0), 0.3, 7.6, WHITE.darkened(0.1))
	_solid(c + Vector3(-0.7, 0, 0), c + Vector3(0.7, 0, 0), c + Vector3(0.7, 3, 0), c + Vector3(-0.7, 3, 0))


# ---------- hồ bơi khu nghỉ dưỡng cạnh Cát Cò 1 (vẽ từ ảnh Esri) ----------

func _pool() -> void:
	var deck := _ring(data.deck)
	var water := _ring(data.pool)
	# Bo tròn mép hồ (Chaikin) rồi khoét khỏi sân.
	for pass_i in 2:
		var r := PackedVector2Array()
		for i in water.size():
			var a := water[i]
			var b := water[(i + 1) % water.size()]
			r.append(a.lerp(b, 0.25))
			r.append(a.lerp(b, 0.75))
		water = r
	var y := float(data.deck.y)
	# Sân = từng dải 4 m trừ hồ (tránh đa giác có lỗ).
	var lo := deck[0]
	var hi := deck[0]
	for p in deck:
		lo = lo.min(p)
		hi = hi.max(p)
	var x := lo.x
	while x < hi.x:
		var z := lo.y
		while z < hi.y:
			var cell := PackedVector2Array([Vector2(x, z), Vector2(x + 6.0, z), Vector2(x + 6.0, z + 6.0), Vector2(x, z + 6.0)])
			for piece in Geometry2D.intersect_polygons(cell, deck):
				for rest in Geometry2D.clip_polygons(piece, water):
					if rest.size() >= 3:
						_flat("sett", rest, y + 0.015, Color("a98a72"))
			z += 6.0
		x += 6.0
	_flat("pool", water, y - 0.12, Color.WHITE)
	_flat("plain", water, y - 1.3, Color("7fc4cf"))
	for i in water.size():
		var a := water[i]
		var b := water[(i + 1) % water.size()]
		var n := _outward(water, a, b)
		_quad("plain", Vector3(a.x, y + 0.02, a.y), Vector3(b.x, y + 0.02, b.y), Vector3(b.x, y - 1.3, b.y), Vector3(a.x, y - 1.3, a.y), Vector3(-n.x, 0, -n.y), Color("9fd3da"))
		_bar("plain", Vector3(a.x + n.x * 0.2, y, a.y + n.y * 0.2), Vector3(b.x + n.x * 0.2, y, b.y + n.y * 0.2), 0.42, 0.09, CAP)
	# Đảo cây giữa hồ.
	var isle := PackedVector2Array()
	var c := Vector2(data.pool.isle[0], -float(data.pool.isle[1]))
	for k in 16:
		isle.append(c + Vector2.from_angle(TAU * k / 16.0) * (float(data.pool.isle[2]) + 0.5 * sin(k * 1.7)))
	_flat("stone", isle, y + 0.3, Color("6f8a4a"))
	for i in isle.size():
		var a := isle[i]
		var b := isle[(i + 1) % isle.size()]
		var n := _outward(isle, a, b)
		_quad("stone", Vector3(a.x, y + 0.3, a.y), Vector3(b.x, y + 0.3, b.y), Vector3(b.x, y - 1.3, b.y), Vector3(a.x, y - 1.3, a.y), Vector3(n.x, 0, n.y), STONE)
	_water_slide(y)
	# Chòi lá quanh hồ (trang trí theo ảnh).
	for p in [Vector2(451, -1097), Vector2(486, -1112), Vector2(487, -1127), Vector2(446, -1139.5), Vector2(492, -1089)]:
		_hut(Vector3(p.x, y, -p.y))


## Máng trượt nước vàng ở góc nam hồ. ĐO TRÊN ẢNH ESRI z18: đầu trên sát sườn núi, vòng xoắn 1 tâm (478.4, -1146.8), vòng xoắn 2
## tâm (470.4, -1142.6), bán kính 4 m, miệng máng ở mép nam hồ. ESTIMATED: cao độ, cột đỡ, sàn xuất phát nối vào cầu thang 86 bậc.
func _water_slide(y: float) -> void:
	const R := 4.0
	const YELLOW := Color("f2bd1c")
	var c1 := Vector2(478.4, 1146.8)
	var c2 := Vector2(470.4, 1142.6)
	var ctrl := PackedVector2Array([Vector2(486.9, 1160.3), Vector2(485.7, 1157.9), Vector2(483.4, 1155.0), Vector2(480.2, 1152.4)])
	# Góc tính từ hướng bắc, đi theo chiều kim đồng hồ; hai vòng cùng chiều nối nhau bằng tiếp tuyến ngoài phía nam.
	var ring := func(c: Vector2, a: float) -> Vector2: return c + Vector2(sin(a), -cos(a)) * R
	var tangent := atan2(c2.x - c1.x, -(c2.y - c1.y)) - PI * 0.5
	var from := deg_to_rad(215.0)
	var to := tangent + TAU * 2.0
	while to - from > TAU:
		to -= TAU
	var loop1 := ctrl.size()
	for k in 41:
		ctrl.append(ring.call(c1, lerpf(from, to, k / 40.0)))
	var loop2 := ctrl.size()
	var last := atan2(0.35, 1.0) - PI * 0.5
	while last - tangent < TAU:
		last += TAU
	for k in 49:
		ctrl.append(ring.call(c2, lerpf(tangent, last, k / 48.0)))
	var done := ctrl.size()
	ctrl.append(Vector2(467.6, 1136.0))
	ctrl.append(Vector2(468.4, 1133.6))
	ctrl.append(Vector2(468.8, 1131.7))
	var run := PackedFloat32Array([0.0])
	for i in range(1, ctrl.size()):
		run.append(run[i - 1] + ctrl[i].distance_to(ctrl[i - 1]))
	var total := run[run.size() - 1]
	var top := 11.55
	# Chỗ máng đi trên chính nó phải cách nhau hơn 1,9 m để người lọt qua: hai vòng dốc 8–9 %, đoạn nối thoải.
	var knots := PackedVector2Array([Vector2(0, top), Vector2(15, top - 0.5), Vector2(38, top - 2.6), Vector2(52, top - 3.05), Vector2(83, y + 1.75), Vector2(total - 1.5, y + 0.52), Vector2(total, y + 0.42)])
	var on_knots := func(t: float) -> float:
		for i in range(1, knots.size()):
			if t <= knots[i].x:
				return lerpf(knots[i - 1].y, knots[i].y, inverse_lerp(knots[i - 1].x, knots[i].x, t))
		return knots[-1].y
	var height := func(t: float) -> float: # trung bình trượt 3 m để chỗ đổi dốc không gãy
		var w := minf(1.5, minf(t, total - t))
		var sum := 0.0
		for k in 7:
			sum += on_knots.call(t + w * (k - 3) / 3.0)
		return sum / 7.0
	var line := PackedVector3Array()
	var spot := PackedInt32Array() # điểm điều khiển -> chỉ số trong line
	for i in ctrl.size():
		spot.append(line.size())
		line.append(_v(ctrl[i], height.call(run[i])))
		if i < ctrl.size() - 1 and (i < loop1 or i >= done - 1 or i == loop2 - 1): # đoạn nối giữa các vòng: chia mịn, cong đều
			var n := ceili(ctrl[i].distance_to(ctrl[i + 1]) / 0.6)
			for k in range(1, n):
				var f := float(k) / n
				var q := ctrl[i].cubic_interpolate(ctrl[i + 1], ctrl[maxi(i - 1, 0)], ctrl[mini(i + 2, ctrl.size() - 1)], f) if i != loop2 - 1 else ctrl[i].lerp(ctrl[i + 1], f)
				line.append(_v(q, height.call(lerpf(run[i], run[i + 1], f))))
	_chute(line, 0.72, YELLOW)
	walk_paths.append(["cầu trượt hồ bơi", line.slice(2, line.size() - 1)])
	# Mỗi vòng xoắn một cột giữa, tay đỡ tỏa ra đáy máng.
	for w: Array in [[c1, loop1, loop2, height.call(run[loop1])], [c2, loop2, done, height.call(run[loop2])]]:
		var c: Vector2 = w[0]
		var foot := terrain.height_at(c.x, c.y) - 0.4
		_strut(_v(c, foot), _v(c, float(w[3]) + 0.3), 0.34, WHITE)
		_bar("concrete", _v(c - Vector2(0.55, 0), foot), _v(c + Vector2(0.55, 0), foot), 1.1, 0.65, CAP)
		for i in range(int(w[1]) + 3, int(w[2]), 8):
			var p := line[spot[i]] + Vector3.DOWN * 0.09
			var h := maxf(p.y - 0.75, foot + 0.6)
			_strut(_v(c, h), p, 0.13, WHITE)
	for i: int in [spot[2] + 3, spot[loop2 - 1] + 7]: # cột đứng dưới đoạn nối
		_strut(_y(line[i], _ground(line[i]) - 0.4), line[i] + Vector3.DOWN * 0.08, 0.16, WHITE)
	# Sàn xuất phát: từ cầu thang bước sang, ba phía có lan can.
	var deck := PackedVector2Array([Vector2(485.4, 1160.2), Vector2(488.3, 1160.2), Vector2(489.55, 1161.9), Vector2(490.55, 1163.4), Vector2(489.6, 1164.1), Vector2(485.4, 1164.1)])
	_flat("concrete", deck, top, CONCRETE)
	for i in deck.size():
		var a := deck[i]
		var b := deck[(i + 1) % deck.size()]
		var n := _outward(deck, a, b)
		var low := minf(terrain.height_at(a.x, a.y), terrain.height_at(b.x, b.y)) - 0.5
		_quad("stone", _v(a, top), _v(b, top), _v(b, minf(low, top - 0.3)), _v(a, minf(low, top - 0.3)), Vector3(n.x, 0, n.y), STONE)
	for e: Array in [[Vector2(485.5, 1160.3), Vector2(485.95, 1160.3)], [Vector2(487.85, 1160.3), Vector2(488.25, 1160.3)], [Vector2(488.25, 1160.3), Vector2(489.35, 1161.75)], [Vector2(485.5, 1160.3), Vector2(485.5, 1164.0)], [Vector2(485.5, 1164.0), Vector2(489.5, 1164.0)]]:
		_white_bars(e[0], e[1], top)


## Lan can ống thép trắng ngắn quanh sàn cầu trượt.
func _white_bars(a: Vector2, b: Vector2, y: float) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 1.3))
	for k in n + 1:
		_strut(_v(a.lerp(b, float(k) / n), y), _v(a.lerp(b, float(k) / n), y + 1.05), 0.06, WHITE)
	for h: float in [0.55, 1.02]:
		_strut(_v(a, y + h), _v(b, y + h), 0.055, WHITE)
	_wall_hit(_v(a, y), _v(b, y), 1.1)


func _hut(p: Vector3) -> void:
	_bar("plain", p + Vector3(-0.07, 0, 0), p + Vector3(0.07, 0, 0), 0.14, 2.3, LOG)
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		var u := p + Vector3(cos(a) * 1.9, 2.05, sin(a) * 1.9)
		var w := p + Vector3(cos(b) * 1.9, 2.05, sin(b) * 1.9)
		var t := p + Vector3(0, 3.2, 0)
		_tri("plain", u, w, t, Vector3(cos(a + 0.3), 0.9, sin(a + 0.3)).normalized(), Color("a08a63").darkened(0.08 * (k % 3)))


# ---------- Cầu Mây: cầu đi bộ trên cao nối các tòa Flamingo ----------
## Tuyến OSM (way/1460512340–343). Hai video: cầu nối vào sàn tầng 11 của Flamingo 1 (dải trắng lớn), chân tòa Flamingo 2;
## mặt cầu nhạt hơi vồng, thành trắng dày, giàn thép đỏ cam bên dưới. Cao độ ESTIMATED theo tầng nhà (3,1 m/tầng).
func _sky_bridge(roads: Array) -> void:
	var h := {"way/1460512340:0": [36.6, 34.8], "way/1460512343:0": [36.6, 37.0], "way/1460512341:0": [36.8, 36.8], "way/1460512342:0": [36.8, 36.8]}
	var spans := {} # id -> [tim cầu, nửa bề rộng]: dựng tim trước để lan can chừa chỗ các nhánh gặp nhau
	for r in roads:
		if not h.has(r.id):
			continue
		var src := PackedVector3Array()
		var total := 0.0
		for p in r.points:
			var v := Vector3(p[0], 0, -float(p[1]))
			if not src.is_empty():
				total += src[src.size() - 1].distance_to(v)
			src.append(v)
		var line := PackedVector3Array()
		var run := 0.0
		for i in src.size():
			if i > 0:
				var len := src[i - 1].distance_to(src[i])
				var n := maxi(1, roundi(len / 4.0))
				for k in range(1, n):
					var q := src[i - 1].lerp(src[i], float(k) / n)
					q.y = lerpf(h[r.id][0], h[r.id][1], (run + len * k / n) / total)
					line.append(q)
				run += len
			var v := src[i]
			v.y = lerpf(h[r.id][0], h[r.id][1], run / total)
			line.append(v)
		if r.id == "way/1460512340:0":
			for i in line.size():
				line[i].y += 1.4 * sin(PI * i / (line.size() - 1.0))
		for i in line.size(): # sườn núi cao hơn dự kiến: cầu nằm sát trên mặt đất
			line[i].y = maxf(line[i].y, _ground(line[i]) + 0.6)
		spans[r.id] = [line, 1.3 if r.id in ["way/1460512341:0", "way/1460512342:0"] else 2.3]
	if spans.size() == 4: # đi thử qua các chỗ rẽ: vòng tròn -> nhánh nối -> cầu chính, cả hai phía
		var ring: PackedVector3Array = spans["way/1460512342:0"][0]
		var link: PackedVector3Array = spans["way/1460512341:0"][0]
		var trunk: PackedVector3Array = spans["way/1460512343:0"][0]
		var node := 0
		for i in trunk.size():
			if trunk[i].distance_to(link[-1]) < trunk[node].distance_to(link[-1]):
				node = i
		var back := trunk.slice(1, node + 1)
		back.reverse()
		walk_paths.append(["Cầu Mây: vòng tròn ra cầu phía đông", ring.slice(2, 10) + link + trunk.slice(node + 1, node + 6)])
		walk_paths.append(["Cầu Mây: vòng tròn ra cầu phía tây", ring.slice(2, 10) + link + back])
	for id: String in spans:
		var line: PackedVector3Array = spans[id][0]
		var half: float = spans[id][1]
		var e := _edges(line, half)
		var white := Color("e9e4da")
		var orange := Color("a94a2d")
		for i in range(1, line.size()):
			var l0: Vector3 = e[0][i - 1]
			var l1: Vector3 = e[0][i]
			var r0: Vector3 = e[1][i - 1]
			var r1: Vector3 = e[1][i]
			var dn := Vector3.DOWN * 0.7
			_quad("concrete", l0, r0, r1, l1, Vector3.UP, white.darkened(0.12))
			_quad("steel", l0 + dn, r0 + dn, r1 + dn, l1 + dn, Vector3.DOWN, orange)
			_solid(l0, r0, r1, l1)
			for s in 2:
				var a: Vector3 = e[s][i - 1]
				var b: Vector3 = e[s][i]
				var n := (a - line[i - 1]).normalized()
				_quad("steel", a, b, b + dn, a + dn, n, white)
				for q in 4: # từng mét một, bỏ đoạn cắt ngang mặt cầu của nhánh khác
					var u := a.lerp(b, q / 4.0)
					var v := a.lerp(b, (q + 1) / 4.0)
					if _on_span(spans, id, u) or _on_span(spans, id, v) or _on_span(spans, id, (u + v) * 0.5):
						continue
					_bar("steel", u + Vector3.UP * 1.05, v + Vector3.UP * 1.05, 0.08, 0.06, white)
					_bar("steel", u + Vector3.UP * 0.55, v + Vector3.UP * 0.55, 0.04, 0.04, white)
					if q == 0:
						_bar("steel", a - n * 0.03, a + n * 0.03, 0.06, 1.05, white)
					_wall_hit(u, v, 1.1)
				var c := line[i - 1] + Vector3.DOWN * 1.7
				var d := line[i] + Vector3.DOWN * 1.7
				if i % 2 == 0:
					_strut(a + dn, d, 0.12, orange)
				else:
					_strut(b + dn, c, 0.12, orange)
			_strut(line[i - 1] + Vector3.DOWN * 1.7, line[i] + Vector3.DOWN * 1.7, 0.16, orange)
			if i % 8 == 4 and id != "way/1460512340:0":
				var foot := _ground(line[i]) - 1.0
				if line[i].y - foot > 3.0 and line[i].y - foot < 60.0:
					var t := line[i] + Vector3.DOWN * 1.7
					for k in 4:
						var o := Vector3(1.6 if k < 2 else -1.6, 0, 1.6 if k % 2 == 0 else -1.6)
						_strut(t + o * 0.3, Vector3(t.x + o.x, foot, t.z + o.z), 0.22, Color("8d8f92"))


## Điểm p có nằm trên mặt cầu của nhánh khác (cùng cao độ) không.
func _on_span(spans: Dictionary, own: String, p: Vector3) -> bool:
	for id: String in spans:
		if id == own:
			continue
		var line: PackedVector3Array = spans[id][0]
		for i in range(1, line.size()):
			var q := Geometry3D.get_closest_point_to_segment(p, line[i - 1], line[i])
			if Vector2(q.x - p.x, q.z - p.z).length() < float(spans[id][1]) - 0.05 and absf(q.y - p.y) < 1.6:
				return true
	return false


# ---------- bản sao ----------

## Cây bụi hai bên lối đi và trên sườn đá (trang trí, theo ảnh: bụi xanh thấp giữa lan can và biển).
func _shrubs(leaf_mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Vegetation.crown(st, Vector3(0, 0.45, 0), Vector3(0.75, 0.55, 0.75), 3, 6, -0.2, 1.2)
	Vegetation.cards(st, Vector3(0, 0.5, 0), Vector3(0.95, 0.7, 0.95), 9, 1.1, -0.2, 1.3, 501)
	st.index()
	var mesh := st.commit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 173258534
	var list: Array[Transform3D] = []
	for w in walk_paths:
		var line: PackedVector3Array = w[1]
		if not str(w[0]).begins_with("way/173258534"):
			continue
		for i in line.size():
			for k in 5:
				var side := -1.0 if rng.randf() < 0.42 else 1.0
				var d := rng.randf_range(2.1, 4.5) if k < 2 else rng.randf_range(3.0, 15.0)
				var j := clampi(i, 1, line.size() - 1)
				var dir := (line[j] - line[j - 1]).normalized()
				var p := line[i] + Vector3(dir.z, 0, -dir.x) * side * d
				if terrain.fine_mask(p.x, p.z, 2) > 0 or _ground(p) < 3.0:
					continue
				if terrain.fine_mask(p.x, p.z, 0) > 120 and rng.randf() < 0.86:
					continue
				var s := rng.randf_range(0.7, 1.7)
				list.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s)), Vector3(p.x, _ground(p) - 0.15, p.z)))
	# Bồn cây trên mái đất giữa sân quay xe, mỏm đá và lối đi sau kè (video: bụi cây, dừa thấp).
	for k in 90:
		var g := Vector2(rng.randf_range(498.0, 556.0), rng.randf_range(-1076.0, -1032.0))
		var p := Vector3(g.x, 0, -g.y)
		p.y = _ground(p)
		if terrain.fine_mask(p.x, p.z, 2) > 0 or p.y < 4.6 or p.y > 14.2 or absf(_ground(p + Vector3(1.2, 0, 0)) - p.y) > 2.4:
			continue
		var s := rng.randf_range(0.8, 1.8)
		list.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p - Vector3(0, 0.15, 0)))
	_instances("Shrubs", mesh, list, leaf_mat, Color.WHITE, 260.0)
