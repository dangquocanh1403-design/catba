extends SceneTree
## Chạy và nhảy loạn xạ ở nhiều nơi trên bản đồ thật để tìm chỗ nhân vật nhảy lên rồi bị dính vào địa hình.
## Nhiều nhân vật thử cùng lúc (cùng phím, mỗi người một hướng nhìn), không va vào nhau.
## Chạy: godot --headless --fixed-fps 60 --path . -s res://tests/check_jump.gd -- [--spots=cat-co-1,cat-co-3] [--rounds=3] [--seed=1]
## "Dính": sau khi thử đủ 8 hướng, vừa chạy vừa nhảy, vẫn không ra khỏi vòng tròn bán kính 1 m.

const BOTS := 48
const RUN_TIME := 900 # khung hình chạy nhảy tự do mỗi vòng
const TURN := 45 # đổi hướng
const STUCK := 1.0

var _main: Node
var _frames := 0
var _round := -1
var _t := 0
var _bots: Array[Player] = []
var _state: Array = [] # {spot, mark, since, far, bad, air}
var _opts := {}
var _spots: Array = []
var _rng := RandomNumberGenerator.new()
var _bad := 0
var _air_bad := 0
var _seen := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_opts[kv[0]] = kv[1] if kv.size() > 1 else ""
	_rng.seed = int(_opts.get("seed", "1"))
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _build() -> void:
	var want: PackedStringArray = str(_opts.get("spots", "")).split(",", false)
	for l: Dictionary in _main.locations:
		if l.has("id") and l.has("game") and (want.is_empty() or want.has(str(l.id))):
			_spots.append({"id": l.id, "at": Vector2(float(l.game[0]), -float(l.game[1]))})
	_main.player.set_physics_process(false)
	for k in BOTS:
		var p := Player.new()
		p.terrain = _main.terrain
		p.sea_level = _main.player.sea_level
		p.collision_layer = 0
		_main.add_child(p)
		p.set_process(false)
		p.set_process_unhandled_input(false)
		_bots.append(p)
	print("Địa danh thử: ", _spots.map(func(s: Dictionary) -> String: return s.id))


func _place(p: Player, spot: Dictionary) -> bool:
	for tries in 60:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * float(_opts.get("radius", "70"))
		var g: Vector2 = spot.at + Vector2(cos(a), sin(a)) * r
		var y: float = _main.terrain.surface_at(g.x, g.y)
		if y < 0.2:
			continue
		var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(g.x, y + 2.6, g.y), Vector3(g.x, y - 3.0, g.y)))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.65:
			continue
		var at := Vector3(g.x, (hit.position as Vector3).y + 0.05, g.y)
		if p.test_move(Transform3D(Basis.IDENTITY, at), Vector3.ZERO):
			continue
		p.stand_now()
		p.global_position = at
		p.velocity = Vector3.ZERO
		return true
	return false


func _physics_process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5:
		return false
	if _round < 0:
		_build()
		return _next()
	_t += 1
	if _t % TURN == 1:
		for p in _bots:
			p.yaw = _rng.randf() * TAU if _t < RUN_TIME else TAU * float((_t - RUN_TIME) / TURN) / 8.0
	Input.action_press("move_forward")
	Input.action_press("chay_nhanh")
	if _t % 30 < 12:
		Input.action_press("nhay")
	else:
		Input.action_release("nhay")
	if _t == RUN_TIME:
		for k in BOTS:
			_state[k].mark = _bots[k].global_position
			_state[k].far = 0.0
	for k in BOTS:
		var p := _bots[k]
		var s: Dictionary = _state[k]
		if s.off:
			continue
		# Lơ lửng: không chạm sàn mà cũng không rơi, quá nửa giây.
		var still: bool = p.global_position.distance_to(s.last) < 0.01 and not p.is_on_floor() and not p.swimming and not p.fallen()
		s.hang = s.hang + 1 if still else 0
		if s.hang == 30:
			_air_bad += 1
			_tell("LƠ LỬNG", p, s)
		s.last = p.global_position
		if _t >= RUN_TIME:
			s.far = maxf(s.far, p.global_position.distance_to(s.mark))
	if _t >= RUN_TIME + TURN * 9:
		for k in BOTS:
			if not _state[k].off:
				_seen += 1
				if _state[k].far < STUCK:
					_bad += 1
					_tell("DÍNH", _bots[k], _state[k])
		return _next()
	return false


func _tell(what: String, p: Player, s: Dictionary) -> void:
	var hits := []
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		var o := c.get_collider() as Node
		hits.append("%s n=%.2v" % [o.get_path().get_concatenated_names().right(60) if o else "?", c.get_normal()])
	print("  %s [%s] tại %.2v (đất %.2f) v=%.1v sàn=%s tường=%s lọt=%s: %s" % [what, s.id, p.global_position, _main.terrain.surface_at(p.global_position.x, p.global_position.z), p.velocity, p.is_on_floor(), p.is_on_wall(), p.test_move(p.global_transform, Vector3.ZERO), hits])


func _next() -> bool:
	_round += 1
	_t = 0
	if _round >= _spots.size() * int(_opts.get("rounds", "1")):
		print("CHECK nhảy: %d lượt thử, dính %d, lơ lửng %d" % [_seen, _bad, _air_bad])
		quit()
		return true
	var spot: Dictionary = _spots[_round % _spots.size()]
	_main.player.global_position = Vector3(spot.at.x, _main.terrain.surface_at(spot.at.x, spot.at.y), spot.at.y) # thân cây, cột chỉ có va chạm quanh người chơi (scripts/solids.gd)
	_state.clear()
	for p in _bots:
		var ok := _place(p, spot)
		_state.append({"id": spot.id, "off": not ok, "mark": p.global_position, "last": p.global_position, "far": 0.0, "hang": 0})
	return false
