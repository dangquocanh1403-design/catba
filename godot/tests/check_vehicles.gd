extends SceneTree
## Thử xe lái được trên map thật.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_vehicles.gd -- --new-bag --part=xe|lai|nhanh|khac [--from=0 --to=25]
##   xe: từng xe đang đậu: bấm phím lên, chạy, xuống, đứng lại được trên đất (cả hai bên cửa).
##   lai: lái theo đường chỉ dẫn từ Phố Cát Bà đi các nơi xa, không kẹt, không lọt đất.
##   nhanh: như lai nhưng chạy hết tốc độ mà khúc cua cho phép, bằng các kiểu xe v61.
##   khac: tông tường, xuống nước, xuống xe khi đang chạy, dịch chuyển khi đang lái, còi, đèn, chỉ đường, balo.

var _m: Node
var _p: Player
var _bad := 0
var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			_args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)
	_run()


func _ok(what: String, pass_: bool, note := "") -> void:
	if not pass_:
		_bad += 1
	print("%s  %s  %s" % ["ĐẠT " if pass_ else "HỎNG", what, note])


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _tap(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = Keys.code(action) as Key
		e.keycode = e.physical_keycode
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _wait(0.05)


func _hold(gas: float, helm: float) -> void:
	for q: Array in [["move_forward", gas > 0.0], ["move_back", gas < 0.0], ["move_right", helm > 0.0], ["move_left", helm < 0.0]]:
		if q[1]:
			Input.action_press(q[0], absf(gas if q[0] in ["move_forward", "move_back"] else helm))
		else:
			Input.action_release(q[0])


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if cond.call():
			return true
		await physics_frame
	return cond.call()


## Đặt người cạnh xe rồi bấm phím lên xe.
func _get_in(v: Vehicle, side := -1.0) -> bool:
	_p.global_position = v.to_global(Vector3(side * (v.spec.half.x + 0.6), 0.3, 0.3))
	_p.velocity = Vector3.ZERO
	await _wait(0.6)
	await _tap("xe")
	if not await _until(func() -> bool: return v.state == Vehicle.DRIVING, 9.0) or _p.riding != v:
		return false
	await _tap("an_toan") # đội mũ, thắt dây rồi xe mới chạy
	return await _until(func() -> bool: return _p.gear.ready_to_go(), 4.0)


func _get_out(v: Vehicle) -> bool:
	_hold(0, 0)
	await _tap("xe")
	return await _until(func() -> bool: return _p.riding == null, 12.0) and v.state == Vehicle.PARKED


func _run() -> void:
	await _wait(0.3)
	_p = _m.player
	var part: String = _args.get("part", "xe")
	if part == "xe":
		await _each()
	elif part in ["lai", "nhanh"]:
		await _trips()
	else:
		await _others()
	print("KẾT QUẢ %s: %d hỏng" % [part, _bad])
	quit(1 if _bad else 0)


func _each() -> void:
	var cars: Array = _m.fleet.cars
	for i in range(int(_args.get("from", "0")), mini(int(_args.get("to", "999")), cars.size())):
		var v: Vehicle = cars[i]
		var name_ := "%02d %s" % [i, v.kind]
		_p.global_position = v.global_position + Vector3(0, 3.0, 0)
		_p.velocity = Vector3.ZERO
		_m.terrain.bay.follow(_p.global_position, 0.0)
		await _wait(0.8)
		var side := 1.0 if i % 3 == 2 else -1.0
		if not v.settled:
			_ok(name_ + " chạm đất", false)
			continue
		if not await _get_in(v, side):
			_ok(name_ + " lên xe", false, "trạng thái %d, cách %.1f, người %s xe %s, gần nhất %s" % [v.state, v.gap(_p.global_position), _p.global_position, v.global_position, _p.riding])
			v.release()
			continue
		var from := v.global_position
		_hold(1.0, 0.0)
		await _wait(1.4)
		_hold(0.0, 0.0)
		var ran := v.global_position.distance_to(from)
		var out := await _get_out(v)
		await _wait(0.5)
		var spot := _p.global_position
		var stuck := _p.test_move(_p.global_transform, Vector3.ZERO)
		var g := v.gap(spot)
		_ok(name_, ran > 1.0 and out and not stuck and _p.is_on_floor() and g < 3.0 and absf(spot.y - v.global_position.y) < 1.5, "chạy %.1f m, đứng cách xe %.1f m, chênh cao %.2f, va %d" % [ran, g, spot.y - v.global_position.y, v.bumps])
		v.go_home() # trả chỗ, khỏi chắn xe đậu kế bên


func _of(kind: String, near: Vector3) -> Vehicle:
	var best: Vehicle = null
	for v: Vehicle in _m.fleet.cars:
		if v.kind == kind and (best == null or v.global_position.distance_to(near) < best.global_position.distance_to(near)):
			best = v
	return best


func _blocker(v: Vehicle) -> String:
	var hit := v.move_and_collide(v.forward() * 0.6, true, 0.02)
	if hit == null:
		return "bậc cao, dốc hoặc nước"
	return "%s, pháp tuyến %s" % [_m.get_path_to(hit.get_collider()), hit.get_normal().snappedf(0.01)]


## Lái tự động theo tuyến chỉ đường của game.
func _trips() -> void:
	var goals := {"cat-co-2": "xe_dien", "cai-beo": "xe_tay_ga", "khu-khe-sau": "oto_gam_cao", "duong-ven-bien": "oto_bon_cua", "vuon-quoc-gia": "xe_so"}
	var fast: bool = _args.get("part", "") == "nhanh"
	if fast:
		goals = {"cai-vieng": "oto_ban_tai", "ben-gia-luan": "xe_ga_lon", "khu-khe-sau": "xe_tai", "duong-ven-bien": "xe_khach", "vuon-quoc-gia": "xe_con_tay", "cai-beo": "oto_taxi"}
	var only: String = _args.get("only", "")
	for id: String in goals:
		if only != "" and only != id:
			continue
		var to := Vector2.INF
		for loc: Dictionary in _m.locations:
			if loc.get("id", "") == id:
				to = _m.guide.nav.foot(Vector2(loc.game[0], -float(loc.game[1])))
		if id == "cat-co-2": # đường xe hết ở đầu bậc thang xuống bãi
			to = Vector2(790.0, 746.0)
		var bus: bool = fast and goals[id] == "xe_khach" # xe khách dài: chạy từ bến Cái Viềng, không luồn phố hẹp
		_m.teleport("town" if not bus else "cai-vieng")
		await _wait(1.0)
		var v := _of(goals[id], _p.global_position)
		if bus:
			_p.global_position = v.global_position + v.global_basis.x * -2.5 + Vector3.UP * 0.5
		else:
			_leave_from_lane(v)
		await _wait(0.8)
		if not await _get_in(v):
			_ok("lên %s đi %s" % [goals[id], id], false)
			continue
		_m.guide.nav.drive(true)
		var way: PackedVector2Array = _m.guide.nav.route(Vector2(v.global_position.x, v.global_position.z), to, false, []).points
		var k := 0
		var t := 0.0
		var still := 0.0
		var unstuck := 0
		var length := 0.0
		for i in way.size() - 1:
			length += way[i].distance_to(way[i + 1])
		var deep := 0
		var top := 0.0
		var reverse := 0.0
		var side := 1.0
		var mark := v.global_position
		while k < way.size() - 1 and t < float(_args.get("limit", "420")):
			var at := Vector2(v.global_position.x, v.global_position.z)
			for j in range(k + 1, mini(k + 12, way.size())): # đã vượt qua điểm cũ thì nhắm điểm gần nhất phía trước
				if at.distance_to(way[j]) < at.distance_to(way[k]):
					k = j
			while k < way.size() - 1 and at.distance_to(way[k]) < 3.5 + absf(v.speed) * 0.5:
				k += 1
			var q := v.to_local(Vector3(way[k].x, v.global_position.y, way[k].y))
			var turn := atan2(q.x, -q.z)
			var ahead := way[mini(k + 3, way.size() - 1)]
			var bend := absf(angle_difference((way[k] - at).angle(), (ahead - way[k]).angle())) if ahead != way[k] else 0.0
			var want := clampf(13.0 - 9.0 * maxf(bend, absf(turn)), 3.0, 13.0)
			if fast:
				want = minf(_pace(way, k, at, v), 60.0 if absf(turn) < 0.12 else want)
			if reverse > 0.0:
				reverse -= 1.0 / 60.0
				_hold(-1.0, side)
			else:
				_hold(1.0 if v.speed < want else (-1.0 if v.speed > want + 2.0 else 0.0), clampf(turn * (2.2 if not fast else maxf(2.2, v.speed * 0.35)), -1.0, 1.0))
				still = still + 1.0 / 60.0 if v.global_position.distance_to(mark) < 0.8 else 0.0
				if still == 0.0:
					mark = v.global_position
				if still > 1.5:
					still = 0.0
					reverse = 1.6
					side = -side
					unstuck += 1
					if unstuck < 6 or unstuck % 10 == 0:
						print("   kẹt ở %.1f, %.1f cao %.1f, va %d, vướng %s" % [at.x, -at.y, v.global_position.y, v.bumps, _blocker(v)])
			top = maxf(top, v.speed)
			if v.global_position.y < _m.terrain.surface_at(at.x, at.y) - 1.2:
				deep += 1
			if _args.has("trace") and int(t * 60.0) % 40 == 0:
				print("   %.1f s  (%.1f, %.1f, %.1f) %.1f m/s  nhắm %d (%.1f, %.1f) góc %.2f lái %.2f va %d %s" % [t, at.x, -at.y, v.global_position.y, v.speed, k, way[k].x, -way[k].y, turn, v._helm, v.bumps, v.said])
			await physics_frame
			t += 1.0 / 60.0
		_hold(0, 0)
		_ok("%s từ %s đi %s" % [goals[id], "Phố Cát Bà" if not bus else "Cái Viềng", id], k >= way.size() - 1 and unstuck <= (3 if not bus else 8) and deep < 30, "%.0f m, %.0f giây, nhanh nhất %.1f m/s, kẹt %d lần, va %d, lọt đất %d khung, tới điểm %d/%d" % [length, t, top, unstuck, v.bumps, deep, k, way.size()])
		await _get_out(v)


## Xuất phát từ lòng đường ở Phố Cát Bà, mỗi chuyến một kiểu xe.
func _leave_from_lane(v: Vehicle) -> void:
	var first := _of("oto_bon_cua", _p.global_position)
	v.global_transform = first.home
	first.position.y -= 50.0 if v.kind != "oto_bon_cua" else 0.0
	v.settled = false
	_p.global_position = v.global_position + Vector3(0, 2.5, 0)


## Tốc độ lớn nhất còn kịp phanh trước các khúc cua phía trước.
func _pace(way: PackedVector2Array, k: int, at: Vector2, v: Vehicle) -> float:
	var out := float(v.spec.top) / 3.6 + 5.0
	var far := at.distance_to(way[k])
	for j in range(k, way.size() - 1):
		var a := maxi(j - 1, 0)
		while a > 0 and way[a].distance_to(way[j]) < 8.0:
			a -= 1
		var b := j + 1
		while b < way.size() - 1 and way[b].distance_to(way[j]) < 8.0:
			b += 1
		var bend := absf(angle_difference((way[j] - way[a]).angle(), (way[b] - way[j]).angle()))
		var r := (way[a].distance_to(way[j]) + way[b].distance_to(way[j])) * 0.5 / maxf(bend, 0.001)
		out = minf(out, sqrt(float(v.spec.grip) * 0.32 * r + 2.0 * float(v.spec.brake) * 0.45 * maxf(far - 4.0, 0.0)))
		far += way[j].distance_to(way[j + 1])
		if far > 220.0:
			break
	return maxf(out, 3.0)


func _others() -> void:
	_m.teleport("xanh-square")
	await _wait(2.0)
	var v := _of("oto_gam_cao", _p.global_position)
	_p.global_position = v.to_global(Vector3(-2.4, 0.5, 0))
	await _wait(0.6)
	_m._update_hud()
	_ok("Đứng cạnh xe có dòng nhắc", _m.hud.prompt.text.contains("LÊN Ô TÔ"), _m.hud.prompt.text)
	_ok("Bấm phím không có xe quanh đó thì không sao", _m.fleet.nearest() == v)
	var fov: float = _p.camera.fov
	var cam: float = _p.cam_distance
	_ok("Lên từ bên trái", await _get_in(v))
	_m._update_hud()
	_ok("Có dòng lái xe", _m.hud.prompt.text.contains("xuống xe"), _m.hud.prompt.text.get_slice("\n", 0))
	_ok("Đồng hồ tốc độ hiện đúng số", _m.hud.speed.visible and absf(_m.hud.speed.kmh - absf(v.speed) * 3.6) < 6.0, "kim %.1f, xe %.1f km/h" % [_m.hud.speed.kmh, absf(v.speed) * 3.6])
	await _tap("coi")
	_ok("Phím còi không nhặt đồ", _m.hud.modal == null and v._played.has("horn"))
	_ok("Đèn tự theo trời tối", v.lights_on == (_m.day_night.night > 0.35), "đêm %.2f" % _m.day_night.night)
	for i in 2:
		var lit := v.lights_on
		await _tap("den_xe")
		await _wait(0.1)
		_ok("Bấm phím đèn", v.lights_on != lit and (not v.lights_on or v._lamps[0].visible), "đang %s" % ("bật" if v.lights_on else "tắt"))
	await _tap("balo")
	_ok("Mở balo trong xe", _m.hud.modal != null)
	_hold(1, 0)
	await _wait(0.5)
	_ok("Đang mở balo thì xe đứng yên", absf(v.speed) < 0.05)
	_hold(0, 0)
	await _tap("balo")
	await _wait(0.2)
	_hold(1, 0)
	Input.action_press("chay_nhanh")
	await _wait(2.5)
	_ok("Tăng tốc", v.speed > 5.0, "%.1f m/s" % v.speed)
	Input.action_release("chay_nhanh")
	var hits := v.bumps
	await _wait(9.0) # cứ ga thẳng: thế nào cũng gặp nhà, tường, kênh nước
	_ok("Ga thẳng mãi không chui vào nhà, không rơi", v.global_position.y > -1.0 and not v.test_move(v.global_transform.translated(Vector3.UP * 0.05), Vector3.ZERO), "va %d, cao %.1f, tốc độ %.1f" % [v.bumps - hits, v.global_position.y, v.speed])
	_hold(-1, 0.6)
	await _until(func() -> bool: return v.speed < -1.0, 9.0) # xe còn đang lao nhanh thì phải phanh hết đà trước
	_ok("Lùi ra được", v.speed < -1.0, "%.1f m/s" % v.speed)
	_ok("Đang chạy bấm xuống: tự dừng rồi xuống", await _get_out(v))
	_ok("Trả lại camera", absf(_p.cam_distance - cam) < 0.01 and absf(_p.camera.fov - fov) < 0.1)
	await _wait(0.5)
	var home := _p.global_position
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_ok("Xuống xe đi lại bình thường", _p.global_position.distance_to(home) > 1.5, "%.1f m" % _p.global_position.distance_to(home))
	# Dịch chuyển khi đang lái, đang mở cửa.
	v = _of("xe_so", _p.global_position)
	_p.global_position = v.global_position + Vector3.UP * 2.0
	await _wait(0.6)
	_ok("Lên xe số", await _get_in(v, 1.0))
	_m.teleport("cai-beo")
	await _wait(1.0)
	_ok("Dịch chuyển nhanh thì rời xe", _p.riding == null and v.state == Vehicle.PARKED and _p._body.position.length() < 0.6)
	var b := _of("xe_tay_ga", _p.global_position)
	_p.global_position = b.to_global(Vector3(-1.4, 0.4, 0.2))
	await _wait(0.6)
	await _tap("xe")
	await _wait(0.9)
	_m.teleport("cho-cat-ba")
	await _wait(1.0)
	_ok("Dịch chuyển giữa lúc đang lên xe", _p.riding == null and b.state == Vehicle.PARKED and b._pose.w_hips == 0.0)
	# Nước: đẩy xe xuống bãi tắm.
	_m.teleport("tung-thu")
	await _wait(1.5)
	v = _of("xe_so", _p.global_position)
	_ok("Lên xe ở Tùng Thu", await _get_in(v))
	var low := INF
	for i in 24:
		var d := Vector2.from_angle(TAU * i / 24.0)
		if _m.terrain.surface_at(v.global_position.x + d.x * 60.0, v.global_position.z + d.y * 60.0) < low:
			low = _m.terrain.surface_at(v.global_position.x + d.x * 60.0, v.global_position.z + d.y * 60.0)
			v.global_basis = Basis(Vector3.UP, atan2(-d.x, -d.y))
	_hold(1, 0)
	var deepest := INF
	for i in 1200:
		await physics_frame
		deepest = minf(deepest, v.global_position.y)
	_hold(0, 0)
	_ok("Lao ra biển thì xe chết máy, chìm; người bơi ra", v.sunk and _p.riding == null and _p.swimming, "thấp nhất %.2f m" % deepest)
	if _p.riding:
		v.release()
	_m.teleport("xanh-square")
	await _wait(1.0)
	for i in int(Fleet.LOST_TIME / 0.4) + 5:
		_m.fleet._wait = 0.0
		await process_frame
	_ok("Xe bỏ xa tự về chỗ đậu", v.global_position.distance_to(v.home.origin) < 1.0 or v.home.origin.distance_to(_p.global_position) < Fleet.LOST)
	# Phím bay đổi sang F2; lái thuyền vẫn như cũ.
	await _tap("bay")
	_ok("F2 là bay", not _m.walking)
	await _tap("bay")
	await _wait(1.0)
	var boat: Boat = _m.ben_beo.boats[0]
	boat.board(_p)
	await _tap("xe")
	_ok("Đang lái thuyền bấm phím xe không sao", _p.riding == boat)
	_m._update_hud()
	_ok("Dòng lái thuyền", _m.hud.prompt.text.contains("THUYỀN"))
	boat.release()
