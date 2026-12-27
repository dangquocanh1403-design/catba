class_name Navigator
extends RefCounted
## Tìm đường tới điểm đánh dấu: đường bộ theo mạng đường, ngõ, lối đi của map (đúng các đường vẽ trên minimap); ra đảo thì đi thuyền theo lưới biển data/sea_lanes.json.
## Mọi điểm là Vector2 trên mặt bằng Godot (X, Z).

const STEP := 25.0 # m: điểm nút thưa nhất trên một đoạn thẳng
const SNAP := 14.0 # đầu đường cách đường khác chừng này thì coi là nối nhau
const BRIDGE := 45.0 # hai mảng đường rời nhau gần hơn mức này thì cho đi tắt qua
const SEA := -0.3

var astar := AStar2D.new()
var landings: Array = [] # [Vector2 chỗ ghé thuyền, Vector2 chỗ đặt chân lên bờ]
var terrain: IslandTerrain
var _grid := {} # ô 2 m -> [nút]
var _lanes := PackedInt32Array() # nút chỉ nằm trên lối nhỏ (vỉa hè, lối dạo, ngõ hẹp)
var _wheels := false
var _group := PackedInt32Array() # nút -> gốc của mảng đường liền nhau
var _sea: AStarGrid2D
var _sea_at := Vector2.ZERO
var _sea_step := 30.0


## `lines`: [[PackedVector2Array, bề rộng, là lối nhỏ], ...]
func build(lines: Array, land: IslandTerrain) -> void:
	terrain = land
	var t0 := Time.get_ticks_msec()
	var segs := [] # [nút a, nút b, số thứ tự đường]
	var ends := []
	for k in lines.size():
		var last := -1
		var weight := 1.25 if lines[k][2] else 1.0
		for p: Vector2 in _dense(lines[k][0]):
			var id := _node(p, weight)
			if last >= 0 and id != last:
				_link(last, id)
				segs.append([last, id, k])
			elif last < 0:
				ends.append([id, k, float(lines[k][1])])
			last = id
		if last >= 0:
			ends.append([last, k, float(lines[k][1])])
	var cells := {}
	for i in segs.size():
		var a := astar.get_point_position(segs[i][0])
		var b := astar.get_point_position(segs[i][1])
		var lo := (a.min(b) / STEP).floor()
		var hi := (a.max(b) / STEP).floor()
		for x in range(int(lo.x), int(hi.x) + 1):
			for y in range(int(lo.y), int(hi.y) + 1):
				var key := Vector2i(x, y)
				if not cells.has(key):
					cells[key] = PackedInt32Array()
				cells[key].append(i)
	# Hai đường cắt nhau.
	var done := {}
	for key: Vector2i in cells:
		var list: PackedInt32Array = cells[key]
		for i in list.size():
			for j in range(i + 1, list.size()):
				var s: Array = segs[list[i]]
				var r: Array = segs[list[j]]
				if s[2] == r[2] or s[0] == r[0] or s[0] == r[1] or s[1] == r[0] or s[1] == r[1]:
					continue
				var pair := Vector2i(list[i], list[j])
				if done.has(pair):
					continue
				done[pair] = true
				var x: Variant = Geometry2D.segment_intersects_segment(astar.get_point_position(s[0]), astar.get_point_position(s[1]), astar.get_point_position(r[0]), astar.get_point_position(r[1]))
				if x != null:
					var id := _node(x, 1.0)
					for e: int in [s[0], s[1], r[0], r[1]]:
						_link(id, e)
	# Đầu đường dừng ở mép một đường khác (tim đường không chạm nhau).
	for e: Array in ends:
		var p := astar.get_point_position(e[0])
		var best := SNAP
		var hit := []
		var c := (p / STEP).floor()
		for x in range(int(c.x) - 1, int(c.x) + 2):
			for y in range(int(c.y) - 1, int(c.y) + 2):
				for i: int in cells.get(Vector2i(x, y), PackedInt32Array()):
					var s: Array = segs[i]
					if s[2] == e[1]:
						continue
					var q := Geometry2D.get_closest_point_to_segment(p, astar.get_point_position(s[0]), astar.get_point_position(s[1]))
					if q.distance_to(p) < best:
						best = q.distance_to(p)
						hit = [q, s]
		if hit.is_empty() or best < 0.01:
			continue
		var id := _node(hit[0], 1.0)
		_link(id, e[0])
		_link(id, hit[1][0])
		_link(id, hit[1][1])
	_join_groups()
	for id in astar.get_point_count():
		if astar.get_point_weight_scale(id) > 1.1:
			_lanes.append(id)
	print("Mạng đường: %d nút, %d mảng rời, %d ms" % [astar.get_point_count(), groups().size(), Time.get_ticks_msec() - t0])


## Đang lái xe: tránh lối dạo, bậc thang; vẫn đi được nếu không còn đường nào khác.
func drive(on: bool) -> void:
	if on == _wheels:
		return
	_wheels = on
	for id in _lanes:
		astar.set_point_weight_scale(id, 8.0 if on else 1.25)


func _dense(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size():
		if i > 0:
			var n := ceili(pts[i].distance_to(pts[i - 1]) / STEP)
			for k in range(1, n):
				out.append(pts[i - 1].lerp(pts[i], float(k) / n))
		out.append(pts[i])
	return out


func _node(p: Vector2, weight: float) -> int:
	var c := Vector2i((p / 2.0).floor())
	for x in range(c.x - 1, c.x + 2):
		for y in range(c.y - 1, c.y + 2):
			for id: int in _grid.get(Vector2i(x, y), []):
				if astar.get_point_position(id).distance_to(p) < 1.2:
					if weight < astar.get_point_weight_scale(id):
						astar.set_point_weight_scale(id, weight)
					return id
	var id := astar.get_point_count()
	astar.add_point(id, p, weight)
	_group.append(id)
	if not _grid.has(c):
		_grid[c] = []
	_grid[c].append(id)
	return id


func _link(a: int, b: int) -> void:
	if a != b:
		astar.connect_points(a, b)
		_group[_root(a)] = _root(b)


func _root(i: int) -> int:
	while _group[i] != i:
		_group[i] = _group[_group[i]]
		i = _group[i]
	return i


## Mảng đường liền nhau: gốc -> số nút.
func groups() -> Dictionary:
	var out := {}
	for i in _group.size():
		var g := _root(i)
		out[g] = int(out.get(g, 0)) + 1
	return out


## Nối các mảng rời ở chỗ gần nhau nhất nếu giữa chúng là đất đi được.
func _join_groups() -> void:
	var main_root := -1
	var most := 0
	var all := groups()
	for g: int in all:
		if all[g] > most:
			most = all[g]
			main_root = g
	var cells := {}
	for i in _group.size():
		var key := Vector2i((astar.get_point_position(i) / BRIDGE).floor())
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(i)
	var pairs := []
	for i in _group.size():
		if _root(i) == main_root:
			continue
		var p := astar.get_point_position(i)
		var c := Vector2i((p / BRIDGE).floor())
		var near := {} # mảng khác -> [cách, nút]
		for x in range(c.x - 1, c.x + 2):
			for y in range(c.y - 1, c.y + 2):
				for j: int in cells.get(Vector2i(x, y), PackedInt32Array()):
					var g := _root(j)
					var d := p.distance_to(astar.get_point_position(j))
					if g != _root(i) and d < BRIDGE and d < float(near.get(g, [INF])[0]):
						near[g] = [d, j]
		for g: int in near:
			pairs.append([near[g][0], i, near[g][1]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q: Array in pairs:
		if _root(q[1]) == _root(q[2]):
			continue
		var a := astar.get_point_position(q[1])
		var b := astar.get_point_position(q[2])
		if dry(a, b) and absf(_h(a) - _h(b)) < 2.0 + 0.6 * float(q[0]):
			_link(q[1], q[2])


func _h(p: Vector2) -> float:
	return terrain.height_at(p.x, p.y)


func wet(p: Vector2) -> bool:
	return _h(p) < SEA


## Chỗ khô để đứng gần `p` nhất về phía con đường gần đó; `p` đã khô hoặc ở giữa vịnh thì giữ nguyên.
func foot(p: Vector2) -> Vector2:
	if not wet(p) or astar.get_point_count() == 0:
		return p
	var road := astar.get_point_position(astar.get_closest_point(p))
	var gap := road.distance_to(p)
	if gap > 450.0 or wet(road):
		return p
	var at := p
	while wet(at) and at.distance_to(road) > 4.0:
		at = at.move_toward(road, 4.0)
	return at.move_toward(road, 6.0)


## Đi thẳng từ a tới b mà không phải bơi quá một quãng ngắn (cầu tàu, mép nước).
func dry(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 6.0))
	var swim := 0
	for i in n + 1:
		swim = swim + 1 if wet(a.lerp(b, float(i) / n)) else 0
		if swim > 4:
			return false
	return true


# ---- Đường bộ ----

## Đường bộ từ a tới b: {"points", "turns": [[m từ đầu, 1 phải / -1 trái], ...]}, rỗng nếu không đi bộ tới được.
func by_land(a: Vector2, b: Vector2) -> Dictionary:
	var gap := a.distance_to(b)
	if gap < 40.0 and dry(a, b):
		return {"points": PackedVector2Array([a, b]), "turns": []}
	if astar.get_point_count() == 0:
		return {}
	var i := astar.get_closest_point(a)
	var j := astar.get_closest_point(b)
	var pi := astar.get_point_position(i)
	var pj := astar.get_point_position(j)
	if _root(i) != _root(j) or not dry(a, pi) or not dry(pj, b):
		return {"points": PackedVector2Array([a, b]), "turns": []} if gap < 700.0 and dry(a, b) else {}
	if gap < a.distance_to(pi) + pj.distance_to(b) and dry(a, b): # cả hai cùng nằm giữa bãi, giữa rừng
		return {"points": PackedVector2Array([a, b]), "turns": []}
	var ids := astar.get_id_path(i, j)
	var pts := PackedVector2Array()
	for id in ids:
		pts.append(astar.get_point_position(id))
	# Bắt đầu và kết thúc ở chỗ gần nhất trên đoạn đường, không vòng lại nút đã qua.
	var cut_a := 0
	var cut_b := 0
	if pts.size() > 1:
		var q := Geometry2D.get_closest_point_to_segment(a, pts[0], pts[1])
		if q.distance_to(pts[0]) > 0.5:
			pts[0] = q
			cut_a = 1
		var n := pts.size()
		q = Geometry2D.get_closest_point_to_segment(b, pts[n - 2], pts[n - 1])
		if q.distance_to(pts[n - 1]) > 0.5:
			pts[n - 1] = q
			cut_b = 1
	var turns := []
	var far := a.distance_to(pts[0])
	for k in pts.size():
		if k > 0:
			far += pts[k].distance_to(pts[k - 1])
		if k < maxi(1, cut_a) or k > pts.size() - 1 - maxi(1, cut_b) or astar.get_point_connections(ids[k]).size() < 3:
			continue
		var into := pts[k] - _along(pts, k, -14.0)
		var out := _along(pts, k, 14.0) - pts[k]
		var bend := into.angle_to(out)
		if absf(bend) > deg_to_rad(36.0):
			if not turns.is_empty() and far - float(turns[-1][0]) < 10.0:
				continue
			turns.append([far, 1 if bend > 0.0 else -1])
	pts.insert(0, a)
	pts.append(b)
	return {"points": pts, "turns": turns}


func _along(pts: PackedVector2Array, k: int, want: float) -> Vector2:
	var dir := 1 if want > 0.0 else -1
	var left := absf(want)
	var p := pts[k]
	var i := k + dir
	while i >= 0 and i < pts.size():
		var d := p.distance_to(pts[i])
		if d >= left:
			return p.move_toward(pts[i], left)
		left -= d
		p = pts[i]
		i += dir
	return p


# ---- Đường thuyền ----

func _open_sea() -> bool:
	if _sea != null:
		return true
	if not FileAccess.file_exists("res://data/sea_lanes.json"):
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea_lanes.json"))
	_sea = AStarGrid2D.new()
	_sea.region = Rect2i(0, 0, int(d.nx), int(d.nz))
	_sea.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_sea.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_sea.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_sea.update()
	var runs: Array = d.runs
	for i in range(0, runs.size(), 3):
		_sea.fill_solid_region(Rect2i(int(runs[i]), int(runs[i + 1]), int(runs[i + 2]), 1))
	for i in range(0, d.slow.size(), 2):
		_sea.set_point_weight_scale(Vector2i(int(d.slow[i]), int(d.slow[i + 1])), 6.0)
	_sea_at = Vector2(d.west, -float(d.north))
	_sea_step = float(d.step)
	return true


func _open_cell(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - _sea_at) / _sea_step).floor())
	for ring in 14:
		var best := Vector2i(-1, -1)
		var far := INF
		for x in range(c.x - ring, c.x + ring + 1):
			for y in range(c.y - ring, c.y + ring + 1):
				var q := Vector2i(x, y)
				if maxi(absi(x - c.x), absi(y - c.y)) == ring and _sea.is_in_boundsv(q) and not _sea.is_point_solid(q) and _mid(q).distance_to(p) < far:
					far = _mid(q).distance_to(p)
					best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func _mid(c: Vector2i) -> Vector2:
	return _sea_at + (Vector2(c) + Vector2(0.5, 0.5)) * _sea_step


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / (_sea_step * 0.4)))
	for i in n + 1:
		var c := Vector2i(((a.lerp(b, float(i) / n) - _sea_at) / _sea_step).floor())
		if not _sea.is_in_boundsv(c) or _sea.is_point_solid(c) or _sea.get_point_weight_scale(c) > 1.0:
			return false
	return true


func by_sea(a: Vector2, b: Vector2) -> PackedVector2Array:
	if not _open_sea():
		return PackedVector2Array([a, b])
	var i := _open_cell(a)
	var j := _open_cell(b)
	if i.x < 0 or j.x < 0:
		return PackedVector2Array()
	var raw := _sea.get_id_path(i, j)
	if raw.is_empty():
		return PackedVector2Array()
	# Kéo thẳng: bỏ các điểm giữa khi nhìn thông nhau.
	var out := PackedVector2Array([a])
	var k := 0
	if raw.size() > 0 and not _clear(a, _mid(raw[0])):
		out.append(_mid(raw[0]))
	while k < raw.size() - 1:
		var next := k + 1
		var hop := 64
		while hop > 0:
			while next + hop < raw.size() and _clear(_mid(raw[k]), _mid(raw[next + hop])):
				next += hop
			hop /= 2
		out.append(_mid(raw[next]))
		k = next
	out.append(b)
	return out


# ---- Ghép ----

## Đường đi đầy đủ: {"points", "turns", "sea": [m bắt đầu, m kết thúc] hoặc [], "land_m", "sea_m"}; rỗng nếu không tìm được.
## `boats`: chỗ các thuyền trống; `riding`: đang ngồi trên thuyền.
func route(from: Vector2, to: Vector2, riding: bool, boats: Array) -> Dictionary:
	if not riding:
		var walk := by_land(from, to)
		if not walk.is_empty():
			return _pack([walk], -1)
		var dock := Vector2.INF
		for b: Vector2 in boats:
			if b.distance_to(from) < dock.distance_to(from):
				dock = b
		if dock == Vector2.INF:
			return {}
		var down := _to_dock(from, dock)
		if down.is_empty():
			return {}
		var rest := route(dock, to, true, boats)
		if rest.is_empty():
			return {}
		return _join(down, rest)
	if wet(to) and _open_sea():
		var way := by_sea(from, to)
		return {} if way.is_empty() else _pack([{"points": way, "turns": []}], 0)
	# Chọn bến: tổng quãng thuyền và quãng đi bộ ngắn nhất (đi bộ chậm hơn nên tính nặng hơn).
	var tries := []
	for l: Array in landings:
		tries.append([(l[0] as Vector2).distance_to(from) + 2.5 * (l[1] as Vector2).distance_to(to), l])
	tries.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for t: Array in tries:
		var foot := by_land(t[1][1], to)
		if foot.is_empty():
			continue
		var way := by_sea(from, t[1][0])
		if not way.is_empty():
			return _pack([{"points": way, "turns": []}, foot], 0)
	# Không có bến nào: ghé bờ gần điểm đến nhất.
	if _open_sea():
		var c := _open_cell(to)
		if c.x >= 0:
			var way := by_sea(from, _mid(c))
			if not way.is_empty():
				return _pack([{"points": way, "turns": []}, {"points": PackedVector2Array([_mid(c), to]), "turns": []}], 0)
	return {}


## Đi bộ ra chỗ thuyền đậu: thuyền nằm dưới nước nên đi tới bến có đường gần đó rồi bước xuống.
func _to_dock(from: Vector2, dock: Vector2) -> Dictionary:
	var shore := dock
	for l: Array in landings:
		if (l[0] as Vector2).distance_to(dock) < 90.0 or (l[1] as Vector2).distance_to(dock) < 90.0:
			shore = l[1]
			break
	var walk := by_land(from, shore)
	if walk.is_empty() and from.distance_to(dock) < 150.0:
		return {"points": PackedVector2Array([from, dock]), "turns": []}
	if not walk.is_empty() and shore != dock:
		walk.points.append(dock)
	return walk


func _pack(parts: Array, sea_part: int) -> Dictionary:
	var out := {"points": PackedVector2Array(), "turns": [], "sea": [], "land_m": 0.0, "sea_m": 0.0}
	var at := 0.0
	for k in parts.size():
		var pts: PackedVector2Array = parts[k].points
		for t: Array in parts[k].turns:
			out.turns.append([at + float(t[0]), t[1]])
		var len_ := 0.0
		for i in range(1, pts.size()):
			len_ += pts[i].distance_to(pts[i - 1])
		out.points.append_array(pts)
		if k == sea_part:
			out.sea = [at, at + len_]
			out.sea_m += len_
		else:
			out.land_m += len_
		at += len_
	return out


func _join(walk: Dictionary, rest: Dictionary) -> Dictionary:
	var out := _pack([walk], -1)
	var at: float = out.land_m
	out.points.append_array(rest.points)
	for t: Array in rest.turns:
		out.turns.append([at + float(t[0]), t[1]])
	if not rest.sea.is_empty():
		out.sea = [at + float(rest.sea[0]), at + float(rest.sea[1])]
	out.land_m += rest.land_m
	out.sea_m = rest.sea_m
	return out
