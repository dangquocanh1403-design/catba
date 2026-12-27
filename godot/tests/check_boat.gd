extends SceneTree
## Thử lái thuyền ở bến Bèo và ra các bến trong vịnh Lan Hạ, không vẽ hình:
##   godot --headless --fixed-fps 60 --path . -s res://tests/check_boat.gd [-- --only=chữ] [--small: cảnh rút gọn, không có vịnh]
## Người chơi lên thuyền ở phao, lái theo các điểm, ghé bè, nhà hàng nổi, bãi cát, đâm thẳng vào bờ và đảo; báo LỖI nếu kẹt, xuyên vật, mắc cạn.
var _m: Node3D
var _p: Player
var _jobs: Array = []
var _i := -1
var _t := 0.0
var _leg := 0
var _b: Boat
var _f := 0
var _bad := 0
var _best := 0.0
var _slow := 0.0
var _only := ""

## [tên, thuyền, điểm đi (x, bắc), việc cuối: "xa" (tới nơi), "len" (rời thuyền lên chỗ đứng), "dam" (đâm vào vật, phải dừng ngoài vật)]
const RUNS := [
	["ra đầu tuyến Lan Hạ", 0, [[1181.0, 440.0], [1206.0, 425.0], [1228.0, 400.0], [1230.0, 300.0], [1290.0, 180.0], [1330.0, 100.0], [1330.0, -300.0]], "xa"],
	["ca nô ra đầu tuyến Lan Hạ", 1, [[1199.0, 486.0], [1240.0, 480.0], [1232.0, 400.0], [1232.0, 300.0], [1290.0, 180.0], [1330.0, 100.0], [1330.0, -300.0]], "xa"],
	["ca nô lên làng chài, qua khe hai đảo", 1, [[1199.0, 488.0], [1250.0, 540.0], [1300.0, 700.0], [1336.0, 860.0], [1345.0, 990.0], [1352.0, 1140.0], [1420.0, 1192.0], [1560.0, 1150.0]], "xa"],
	["vòng về phao rồi lên phao", 0, [[1181.0, 440.0], [1212.0, 428.0], [1240.0, 470.0], [1205.0, 492.0], [1196.4, 480.0]], "len"],
	["ghé bè cá", 0, [[1181.0, 440.0], [1230.0, 425.0], [1262.0, 520.0], [1300.0, 700.0], [1312.0, 800.0], [1312.4, 846.0]], "len"],
	["ghé nhà hàng nổi mái xanh", 0, [[1181.0, 440.0], [1206.0, 418.0], [1200.0, 383.0]], "len"],
	["ghé bãi cát", 0, [[1181.0, 440.0], [1214.0, 420.0], [1214.0, 300.0], [1130.0, 262.0], [1060.0, 232.0], [1034.0, 226.0]], "len"],
	["ca nô đâm bờ kè", 1, [[1199.0, 486.0], [1230.0, 520.0], [1160.0, 520.0]], "dam"],
	["ca nô đâm đảo", 1, [[1199.0, 488.0], [1300.0, 560.0], [1440.0, 725.0]], "dam"],
	["ca nô đâm tàu gỗ", 1, [[1199.0, 486.0], [1240.0, 490.0], [1203.0, 455.0]], "dam"],
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	if "--small" in OS.get_cmdline_user_args():
		_m = load("res://tests/beo_scene.gd").new()
		_m._args["clash"] = "" # in thêm tàu, bè chạm nhau
	else:
		_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)


func _physics_process(delta: float) -> bool:
	_f += 1
	if _f == 3:
		_p = _m.player
		if _p == null:
			_p = Player.new()
			_p.terrain = _m.terrain
			root.add_child(_p)
			_p.set_active(true)
		for r: Array in RUNS + (_bay_runs() if _m.get("lan_ha") != null else []):
			if _only == "" or str(r[0]).contains(_only):
				_jobs.append(r)
		_start()
	elif _f > 3 and _i < _jobs.size():
		_step(delta)
	return _f > 3 and _i >= _jobs.size()


## Từ phao theo luồng tàu (data/lan_ha.json) tới từng phao cập bến; luồng nào không tới bến đó thì chạy tiếp từ bến trước.
func _bay_runs() -> Array:
	var bay: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lan_ha.json"))
	var out := []
	for l: Dictionary in bay.landings:
		for r: Dictionary in bay.routes:
			if r.id == l.id:
				var lane: Array = r.points
				if float(lane[0][1]) > 1000.0: # luồng hang Sáng Tối bắt đầu từ Ba Trái Đào
					lane = bay.routes.filter(func(q: Dictionary) -> bool: return q.id == "ba-trai-dao")[0].points + lane
				var pts: Array = [[1199.0, 486.0], [1240.0, 480.0], [1232.0, 400.0], [1232.0, 300.0], [1290.0, 180.0]] + lane
				out.append(["vịnh Lan Hạ, ca nô tới " + str(l.name), 1, pts + [l.game], "len"])
	return out


func _start() -> void:
	_i += 1
	if _i >= _jobs.size():
		print("THUYỀN: %d chuyến, %d lỗi" % [_jobs.size(), _bad])
		return
	for b: Boat in _m.ben_beo.boats:
		b.release()
		b.transform = b.home
		b.speed = 0.0
		b._drift = Vector3.ZERO
		b.bumps = 0
	var at := BenBeo._g([1187.0, 461.0]) if int(_jobs[_i][1]) == 0 else BenBeo._g([1191.0, 469.6])
	_p.global_position = Vector3(at.x, 0.85, at.y)
	_b = null
	_t = 0.0
	_leg = 0
	_best = INF
	_slow = 0.0


func _fail(why: String) -> void:
	_bad += 1
	var q := _b.global_position if _b else _p.global_position
	if _b:
		var hit := KinematicCollision3D.new()
		var stuck := _b.test_move(_b.global_transform, Vector3.ZERO, hit)
		print("     đáy %.1f, mắc cạn %s, chồng vật %s %s" % [_m.terrain.height_at(q.x, q.z), _b._aground(), stuck, (hit.get_collider() as Node).get_path() if stuck else ""])
	print("LỖI  %s: %s ở (%.1f, %.1f), đang tới điểm %d; va chạm %d lần" % [_jobs[_i][0], why, q.x, -q.z, _leg + 1, _b.bumps if _b else 0])
	_start()


func _step(delta: float) -> void:
	_t += delta
	if _t < 0.4:
		return
	if _b == null:
		Boat.toggle(_p, _m.ben_beo.boats)
		_b = _p.riding
		if _b == null or _b != _m.ben_beo.boats[int(_jobs[_i][1])]:
			_fail("không lên được đúng thuyền từ phao")
		else:
			_b.set_physics_process(false) # bài thử tự gọi drive()
		return
	var pts: Array = _jobs[_i][2]
	var to := BenBeo._g(pts[_leg])
	var d := to - Vector2(_b.global_position.x, _b.global_position.z)
	var last := _leg == pts.size() - 1
	var what: String = _jobs[_i][3]
	var f := Vector2(_b.forward().x, _b.forward().z)
	var turn := f.angle_to(d.normalized())
	var gas := clampf(1.2 - absf(turn) * 1.1, 0.18, 1.0)
	if last and what == "len":
		gas = minf(gas, clampf(d.length() / 16.0, 0.12, 1.0))
	_b.drive(delta, gas, clampf(turn * 2.2, -1.0, 1.0), what == "dam" and last)
	if d.length() < _best - 0.2:
		_best = d.length()
		_slow = 0.0
	else:
		_slow += delta
	if what == "dam" and last:
		if _b.bumps > 0 or (_b.said.begins_with("Mắc cạn") and _slow > 0.5):
			if _slow > 1.5:
				_judge_hit()
			return
	elif what == "len" and last and (d.length() < 4.0 or _slow > 2.0) and absf(_b.speed) < 2.0 and _b.landing_spot() != Vector3.INF:
		var spot := _b.landing_spot()
		_b.leave()
		_b.set_physics_process(true)
		if _p.riding:
			_fail("không rời được thuyền")
		else:
			print("ĐẠT  %s: lên bờ ở (%.1f, %.1f) cao %.2f m, %.0f giây, va chạm %d lần" % [_jobs[_i][0], spot.x, -spot.z, spot.y, _t, _b.bumps])
			_start()
		return
	elif d.length() < (6.0 if not last else 5.0) and not (last and what == "len"):
		_leg += 1
		_best = INF
		_slow = 0.0
		if _leg >= pts.size():
			if _b.bumps > 0:
				_fail("tới nơi nhưng va chạm")
			else:
				print("ĐẠT  %s: %.0f giây, tốc độ cuối %.0f km/h" % [_jobs[_i][0], _t, _b.speed * 3.6])
				_b.set_physics_process(true)
				_start()
			return
	if _slow > 9.0:
		_fail("kẹt")


func _judge_hit() -> void:
	# mũi không được lọt vào vật: tia thẳng từ giữa thuyền tới mũi phải trống
	var q := PhysicsRayQueryParameters3D.create(_b.to_global(Vector3(0, 0.4, 0)), _b.to_global(Vector3(_b._half.x * 0.9, 0.4, 0)), 1, [_b.get_rid(), _p.get_rid()])
	var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_fail("mũi thuyền lọt vào vật %.2f m" % (_b._half.x * 0.9 - _b.to_global(Vector3(0, 0.4, 0)).distance_to(hit.position)))
	else:
		print("ĐẠT  %s: dừng lại ở (%.1f, %.1f), va chạm %d lần" % [_jobs[_i][0], _b.global_position.x, -_b.global_position.z, _b.bumps])
		_b.set_physics_process(true)
		_start()
