extends SceneTree
## Đi bộ thử bằng nhân vật thật (va chạm thật): thả nhân vật ở nhiều điểm rồi bấm đi thẳng, báo chỗ bị kẹt, bị nảy.
## Chạy: godot --headless --fixed-fps 60 --path . -s res://tests/check_walk.gd
## Mỗi lượt: [tên, x0, z0, x1, z1] tọa độ game; đạt khi tới đích đúng thời gian đi bộ (4,2 m/s) và chân không bật lên.

var _main: Node
var _runs: Array = []
var _i := -1
var _t := 0
var _frames := 0
var _start := Vector2.ZERO
var _goal := Vector2.ZERO
var _last_y := 0.0
var _jolt := 0.0
var _stall := 0
var _last := Vector2.ZERO
var _where := Vector2.ZERO
var _bad := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _build() -> void:
	var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/xanh_features.json"))
	var h: Array = f.marks.hatch
	for k in range(4, h.size() - 4, 9): # cắt ngang dải ô chéo, hai chiều
		var c := Vector2(h[k][0], h[k][1])
		var n := Vector2(h[k][3], h[k][4])
		_runs.append(["ngang vạch xe buýt", c + n * 1.0, c + n * 11.0])
		_runs.append(["ngang vạch xe buýt (từ sân ra)", c + n * 11.0, c + n * 1.0])
	for side in [4.0, 5.0, 6.0]: # đi dọc dải
		for k in range(4, h.size() - 20, 15):
			if not _shelter(_at(h[k], side), _at(h[k + 14], side)):
				_runs.append(["dọc vạch xe buýt", _at(h[k], side), _at(h[k + 14], side)])
	for z in f.marks.zebras:
		var c := Vector2(z.c[0], z.c[1])
		var d := Vector2(z.dir[0], z.dir[1])
		_runs.append(["vạch qua đường", c - d * 5.0, c + d * 5.0])
	# Lối đi dọc kênh.
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/road_profiles.json"))
	for id in ["way/160415584:0", "way/1205253535:0", "way/85704817:0", "way/1204947343:0", "way/85706720:0", "way/1570361615:0", "way/1487179618:0", "way/1570361605:0"]:
		if not profiles.has(id):
			continue
		var p: Array = profiles[id]
		for k in range(0, p.size() - 7, 6):
			_runs.append(["lối đi " + id, Vector2(p[k][0], p[k][1]), Vector2(p[k + 5][0], p[k + 5][1])])

	# Đi thẳng theo tim OSM cũ, chạm bồn cây dưới cột trắng của cổng vòm: phải trượt vòng qua được, cả hai chiều.
	_runs.append(["sát bồn cây cổng vòm", Vector2(195.1, -367.0), Vector2(187.7, -357.0)])
	_runs.append(["sát bồn cây cổng vòm (ngược)", Vector2(187.7, -357.0), Vector2(195.1, -367.0)])


func _at(h: Array, side: float) -> Vector2:
	return Vector2(h[0], h[1]) + Vector2(h[3], h[4]) * side



## Đường thẳng này đâm vào nhà chờ xe buýt (vật đặc có chủ ý, đi vòng được) thì không thử.
func _shelter(a: Vector2, b: Vector2) -> bool:
	for r: Dictionary in BusLines.read().get("routes", []):
		for st: Dictionary in r.stops:
			for k: String in ["shed", "pole"]:
				if st.has(k):
					var c := Vector2(st[k][0], -float(st[k][2]))
					if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < (2.3 if k == "shed" else 0.5):
						return true
	return false


func _physics_process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1: # xe đang chạy đâm vào người thử thì kết quả thành ngẫu nhiên; trạm xe buýt vẫn có
		for n: Node in [_main.traffic, _main.buses]:
			if n:
				n.set_physics_process(false)
	if _frames < 5:
		return false
	if _i < 0:
		_build()
		_main._set_walking(true) if _main.has_method("_set_walking") else _main.set_walking(true)
		_next()
		return false
	var pl: Player = _main.player
	_t += 1
	var g := Vector2(pl.global_position.x, -pl.global_position.z)
	if _t == 40:
		Input.action_press("move_forward")
		_last_y = pl.global_position.y
		_last = g
	if _t > 40:
		var step := g.distance_to(_last)
		var dy := absf(pl.global_position.y - _last_y)
		if dy > _jolt:
			_jolt = dy
			_where = g
		if _t > 44 and step < 0.035: # bình thường 0,07 m mỗi khung
			_stall += 1
		_last = g
		_last_y = pl.global_position.y
	var need := _start.distance_to(_goal) / 4.2 * 60.0
	var there := (g - _start).dot((_goal - _start).normalized()) >= _start.distance_to(_goal) - 0.2
	if there or _t > 40 + need * 1.3 + 20:
		var ok: bool = there and _stall < (30 if str(_runs[_i][0]).begins_with("sát") else 4) and _jolt < 0.12 # lượt "sát": trượt quanh vật cản nên có chậm lại
		if not ok:
			_bad += 1
			print("  LỖI %s (%.1f, %.1f)->(%.1f, %.1f): %s, dừng ở (%.1f, %.1f), khung chậm %d, bật %.2f m tại (%.1f, %.1f)" % [_runs[_i][0], _start.x, _start.y, _goal.x, _goal.y, "tới" if there else "KẸT", g.x, g.y, _stall, _jolt, _where.x, _where.y])
		Input.action_release("move_forward")
		if _i + 1 >= _runs.size():
			print("CHECK đi bộ: %d lượt, lỗi %d" % [_runs.size(), _bad])
			quit()
			return true
		_next()
	return false


func _next() -> void:
	_i += 1
	_t = 0
	_stall = 0
	_jolt = 0.0
	_start = _runs[_i][1]
	_goal = _runs[_i][2]
	var pl: Player = _main.player
	var terrain: IslandTerrain = _main.terrain
	pl.velocity = Vector3.ZERO
	pl.global_position = Vector3(_start.x, terrain.surface_at(_start.x, -_start.y) + 0.3, -_start.y)
	var d := _goal - _start
	pl.yaw = atan2(-d.x, d.y) # -Z Godot = +z game
