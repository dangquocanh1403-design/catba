extends SceneTree
## Thử máu, thể lực, độ no, độ khát với nhân vật thật trên map: chạy hết sức, nhảy, ngã, ăn uống, đói, ngất rồi về bệnh viện, lên thuyền, bay.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_vitals.gd

var _main: Node
var _bad := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _ok(what: String, pass_: bool, note := "") -> void:
	print("%s  %s  %s" % ["ĐẠT " if pass_ else "HỎNG", what, note])
	if not pass_:
		_bad += 1


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(0.05)
	_key(code, false)
	await _wait(0.05)


func _run() -> void:
	await _wait(0.2)
	var v: Vitals = _main.vitals
	var p: Player = _main.player
	_main.teleport("xanh-square")
	await _wait(4.0)
	_ok("Hiện ra ở quảng trường không mất máu", v.health == 100.0)
	var speeds := []
	_key(KEY_SHIFT, true)
	var t := 0.0
	while not v.winded and t < Vitals.SPRINT_TIME + 15.0:
		Input.action_press("move_forward")
		p.yaw += 0.02 # chạy vòng tròn trên sân
		await physics_frame
		t += 1.0 / 60.0
		speeds.append(Vector2(p.velocity.x, p.velocity.z).length())
	_ok("Chạy nhanh thì cạn thể lực", absf(t - Vitals.SPRINT_TIME) < 1.5, "%.1f giây, nhanh nhất %.1f m/s" % [t, speeds.max()])
	for i in 60:
		p.yaw += 0.02
		await physics_frame
	var slow := Vector2(p.velocity.x, p.velocity.z).length()
	_ok("Cạn thể lực thì chỉ chạy chậm", slow <= Player.WALK + 0.1, "%.1f m/s" % slow)
	_key(KEY_SHIFT, false)
	Input.action_release("move_forward")
	await _wait(Vitals.REST_TIME + 2.0)
	_ok("Nghỉ thì thể lực đầy lại", v.stamina > 99.0 and not v.winded)
	_ok("Đói, khát giảm dần", v.food < 100.0 and v.drink < v.food, "no %.2f, nước %.2f" % [v.food, v.drink])
	var before := v.stamina
	await _tap(KEY_SPACE)
	_ok("Nhảy tốn thể lực", v.stamina < before)
	await _wait(1.5)
	_ok("Nhảy tại chỗ không đau", v.health == 100.0)
	v.food = 40.0
	v.drink = 40.0
	await _tap(KEY_E)
	_ok("E: ăn", v.food > 74.0, "no %.1f" % v.food)
	await _tap(KEY_Q)
	_ok("Uống ngay sau khi ăn phải chờ", v.drink < 41.0)
	await _wait(2.6)
	await _tap(KEY_Q)
	_ok("Q: uống", v.drink > 74.0, "nước %.1f" % v.drink)
	var home := p.global_position
	for q: Array in [[4.0, 0.0, 0.0], [9.0, 20.0, 60.0]]:
		v.health = 100.0
		p.global_position = home + Vector3.UP * float(q[0])
		p.velocity = Vector3.ZERO
		await _wait(2.5)
		var lost := 100.0 - v.health
		_ok("Rơi %d m" % q[0], lost >= q[1] and lost <= q[2], "mất %.0f máu" % lost)
	v.food = 0.0
	v.health = 100.0
	var h := v.health
	await _wait(3.0)
	_ok("Đói lả thì mất máu", absf(h - v.health - Vitals.STARVE * 3.0) < 0.1, "mất %.2f trong 3 giây" % (h - v.health))
	v.health = 0.4
	await _wait(4.5)
	var ward := Vector2.ZERO
	for loc: Dictionary in _main.locations:
		if loc.get("id", "") == "benh-vien-cat-ba":
			ward = Vector2(loc.game[0], -float(loc.game[1]))
	var gap := Vector2(p.global_position.x, p.global_position.z).distance_to(ward)
	_ok("Ngất thì tỉnh lại ở bệnh viện", v.health == 100.0 and gap < 5.0 and v.food >= 59.0, "cách cổng %.1f m, máu %.0f, no %.0f" % [gap, v.health, v.food])
	await _wait(2.0)
	_ok("Màn tối tắt đi", not _main.hud._curtain.visible)
	for id: String in ["ben-gia-luan", "phao-dai-than-cong", "cai-beo", "vuon-quoc-gia"]:
		_main.teleport(id)
		await _wait(3.5)
		_ok("Nhảy tới %s không mất máu" % id, v.health == 100.0)
	await _tap(KEY_F2)
	var f := v.food
	await _wait(1.0)
	_ok("Bay xem map thì không đói thêm", not _main.walking and v.food == f)
	await _tap(KEY_F2)
	await _wait(5.0)
	_ok("Thôi bay không mất máu", _main.walking and v.health == 100.0)
	var b: Boat = _main.ben_beo.boats[0]
	b.board(p)
	f = v.food
	await _wait(1.0)
	_main._update_hud()
	_ok("Lên thuyền: vẫn tính đói khát, có dòng lái thuyền", v.food < f and _main.hud.prompt.text.contains("THUYỀN"))
	b.release()
	await _tap(KEY_F1)
	_ok("F1 mở bảng phím", _main.hud.help.visible and _main.hud.help.text.contains("ĐẾN NHANH"))
	print("KẾT QUẢ: %d hỏng" % _bad)
	quit(1 if _bad else 0)
