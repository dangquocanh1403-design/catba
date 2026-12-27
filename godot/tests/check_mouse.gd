extends SceneTree
## Thử luật con trỏ chuột trên map thật: lúc chơi thì ẩn và rê chuột là xoay, mở bảng hay điện thoại thì hiện.
## Chạy (cần cửa sổ thật vì chế độ headless không giữ chuột): xvfb-run godot --path . --rendering-method gl_compatibility -s res://tests/check_mouse.gd -- --new-bag
var _main: Node
var _bad := 0


func _initialize() -> void:
	root.disable_3d = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _ok(what: String, good: bool, note := "") -> void:
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])
	_bad += 0 if good else 1


func _wait(n := 6) -> void:
	for i in n:
		await process_frame


func _hidden() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _wait(3)


func _right(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = down
	e.position = Vector2(700, 300)
	root.push_input(e)


## Rê chuột 100 điểm ảnh, trả về góc camera đã xoay.
func _sweep(who: Node) -> float:
	var had: float = who.yaw
	var e := InputEventMouseMotion.new()
	e.position = Vector2(640, 360)
	e.relative = Vector2(100, 0)
	root.push_input(e)
	return absf(who.yaw - had)


func _run() -> void:
	await _wait(10)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	var p: Player = _main.player
	await _wait()
	_ok("Vào game: ẩn con trỏ, rê chuột là xoay", _hidden() and _sweep(p) > 0.05)
	_right(true)
	await _wait()
	_right(false)
	await _wait()
	_ok("Bấm rồi thả chuột phải (đỡ đòn): vẫn xoay được", _hidden() and _sweep(p) > 0.05)
	for e: Array in [["cài đặt", KEY_ESCAPE, KEY_ESCAPE], ["balo", KEY_TAB, KEY_TAB], ["bản đồ lớn", KEY_M, KEY_M]]:
		await _tap(e[1])
		await _wait()
		var shown: bool = _main.hud.modal != null and not _hidden() and _sweep(p) == 0.0
		await _tap(e[2])
		await _wait()
		_ok("Mở %s thì hiện con trỏ, đóng thì ẩn" % e[0], shown and _main.hud.modal == null and _hidden())
	await _tap(KEY_M) # bấm trái trên bản đồ lớn để đánh dấu chỗ đến
	await _wait()
	var big: BigMap = _main.hud.big
	var spot := big.size * Vector2(0.62, 0.4)
	var ground := big.to_ground(spot)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = spot
		e.global_position = spot
		e.pressed = down
		root.push_input(e, true)
	await _wait()
	_ok("Bấm trên bản đồ lớn: đánh dấu đúng chỗ", _main.guide.goal.distance_to(ground) < 12.0 * big._mpp)
	_main.guide.clear()
	await _tap(KEY_M)
	await _wait()
	await _tap(KEY_UP)
	await _wait(12)
	var out: bool = _main.phone.up and not _hidden()
	_right(true)
	await _wait()
	var held := _hidden() and _sweep(p) > 0.05
	_right(false)
	await _wait()
	_ok("Điện thoại: hiện con trỏ, giữ chuột phải vẫn xoay", out and held and not _hidden())
	_main.phone._start_camera()
	await _wait()
	var aim := _hidden()
	_main.phone._stop_camera()
	await _wait()
	_ok("Máy ảnh điện thoại: ngắm thì ẩn, xong thì hiện lại", aim and not _hidden())
	_main.phone.put_away()
	await _wait()
	_ok("Cất điện thoại thì ẩn", _hidden())
	await _tap(KEY_Z)
	await _wait()
	var free := not _hidden()
	await _tap(KEY_Z)
	await _wait()
	_ok("Z hiện, Z lần nữa ẩn", free and _hidden())
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait()
	var away := not _hidden()
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait()
	_ok("Sang cửa sổ khác thì thả chuột, quay lại thì giữ", away and _hidden())
	await _tap(KEY_F2)
	await _wait()
	_ok("Bay xem map: ẩn con trỏ, rê chuột là xoay", not _main.walking and _hidden() and _sweep(_main.camera) > 0.05)
	print("KẾT QUẢ: %d hỏng" % _bad)
	quit(_bad)
