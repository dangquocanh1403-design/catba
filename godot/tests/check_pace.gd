extends SceneTree
## Đo tốc độ chạy bộ (4,2 m/s, thêm --sprint: 8,5 m/s) ở nhiều nơi trên bản đồ thật, tìm chỗ nhân vật tự nhanh hơn bình thường.
## Chạy: godot --headless --fixed-fps 60 --path . -s res://tests/check_pace.gd -- [--spots=to-dan-pho-3] [--rounds=1] [--seed=1] [--sprint]
## Lỗi: đang chạm đất mà quãng đường ngang trong nửa giây dài hơn mức đúng quá 8 %.

const BOTS := 48
const RUN_TIME := 900 # khung hình chạy nhảy tự do mỗi vòng
const TURN := 45 # đổi hướng

var _main: Node
var _frames := 0
var _round := -1
var _t := 0
var _bots: Array[Player] = []
var _state: Array = []
var _opts := {}
var _spots: Array = []
var _rng := RandomNumberGenerator.new()
var _bad := 0
var _fast := 0.0
var _sum := 0.0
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
			p.yaw = _rng.randf() * TAU
	Input.action_press("move_forward")
	if _opts.has("sprint"):
		Input.action_press("chay_nhanh")
	var top := Player.RUN if _opts.has("sprint") else Player.WALK
	for k in BOTS:
		var p := _bots[k]
		var s: Dictionary = _state[k]
		if s.off:
			continue
		var at := p.global_position
		s.path += Vector2(at.x - s.last.x, at.z - s.last.z).length()
		s.last = at
		if not p.is_on_floor() or p.swimming or p.fallen():
			s.air += 1
		if _t % 30 == 0:
			if s.air == 0:
				_seen += 1
				var v: float = s.path * 2.0
				_sum += v
				_fast = maxf(_fast, v)
				if v > top * 1.08:
					_bad += 1
					if _bad <= 25:
						print("  NHANH [%s] %.1f m/s tại %.1v" % [s.id, v, at])
			s.path = 0.0
			s.air = 0
	if _t >= RUN_TIME:
		return _next()
	return false


func _next() -> bool:
	_round += 1
	_t = 0
	if _round >= _spots.size() * int(_opts.get("rounds", "1")):
		print("CHECK tốc độ: %d đoạn nửa giây, quá nhanh %d, nhanh nhất %.1f m/s, trung bình %.2f m/s" % [_seen, _bad, _fast, _sum / maxi(_seen, 1)])
		quit()
		return true
	var spot: Dictionary = _spots[_round % _spots.size()]
	_main.player.global_position = Vector3(spot.at.x, _main.terrain.surface_at(spot.at.x, spot.at.y), spot.at.y) # thân cây, cột chỉ có va chạm quanh người chơi (scripts/solids.gd)
	_state.clear()
	for p in _bots:
		var ok := _place(p, spot)
		_state.append({"id": spot.id, "off": not ok, "last": p.global_position, "path": 0.0, "air": 0})
	return false
