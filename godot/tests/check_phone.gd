extends SceneTree
## Thử điện thoại trên map thật: mở, chọn bằng phím và chuột, đi lại khi đang mở, chỉ đường, gọi xe, gọi thợ, cấp cứu, máy ảnh.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_phone.gd -- --new-bag   (có màn hình thì thêm --pics=thư_mục)

var _main: Node
var _bad := 0
var _pics := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pics="):
			_pics = a.trim_prefix("--pics=")
			RenderingServer.render_loop_enabled = false
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _ok(what: String, pass_: bool, note := "") -> void:
	print("%s  %s  %s" % ["ĐẠT " if pass_ else "HỎNG", what, note])
	if not pass_:
		_bad += 1


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _wait(0.05)


func _click(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m)
	await _wait(0.05)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		root.push_input(e)
	await _wait(0.05)


func _shot(name_: String) -> void:
	if _pics == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_pics, name_])
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	await _wait(0.2)
	root.size = Vector2i(1600, 900)
	var ph: Phone = _main.phone
	var p: Player = _main.player
	_main.day_night.override_hours = 10.0
	_main.day_night.apply()
	_main.teleport("xanh-square")
	await _wait(3.0)
	await _tap(KEY_UP)
	await _wait(0.5)
	var view := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	_ok("Mũi tên lên mở điện thoại, nằm trọn ở góc dưới phải", ph.up and ph.visible and view.encloses(ph.get_rect()) and ph.position.x > view.size.x * 0.7, str(ph.get_rect()))
	p.yaw = 2.4
	p.pitch = -0.12
	p.cam_distance = 2.2
	await _wait(0.6)
	p.yaw = p._body.rotation.y + PI - 0.5
	await _wait(0.5)
	_ok("Tay phải cầm máy", ph._pose.weight > 0.95 and ph._model.visible)
	await _shot("man-hinh-chinh")
	var at := p.global_position
	Input.action_press("move_forward")
	await _wait(0.8)
	Input.action_release("move_forward")
	_ok("Đang mở máy vẫn đi được, đếm bước", p.global_position.distance_to(at) > 1.0 and ph.metres > 1.0, "%.1f m" % ph.metres)
	for app: Array in Phone.APPS:
		if app[0] in ["den_pin", "camera"]:
			continue
		ph._show(app[0])
		await _wait(0.1)
		var wide := ph._items.all(func(b: Button) -> bool: return b.get_global_rect().end.x <= ph.get_rect().end.x)
		_ok("Mở được: " + app[1], ph._app == app[0] and wide, "%d nút" % ph._items.size())
		if app[0] in ["goi", "ban_do", "goi_xe", "suc_khoe"]:
			await _shot(app[0])
	if OS.get_cmdline_user_args().has("--part=hinh"): # chỉ xem hình: màn hình máy, tay cầm, tự chụp
		ph._call("115")
		await _wait(2.6)
		await _shot("dang-goi")
		ph._start_camera()
		ph.selfie = true
		await _wait(0.8)
		await _shot("tu-chup")
		quit(_bad)
		return
	ph.home()
	await _tap(KEY_DOWN)
	await _tap(KEY_RIGHT)
	await _tap(KEY_ENTER)
	_ok("Mũi tên và Enter mở Bản đồ", ph._app == "ban_do", ph._app)
	await _tap(KEY_BACKSPACE)
	_ok("Backspace về màn hình chính", ph.up and ph._app == "")
	await _click(ph._items[0].get_global_rect().get_center())
	_ok("Bấm chuột mở Điện thoại", ph._app == "goi")
	ph._call("113")
	await _wait(2.6)
	await _shot("dang-goi")
	ph._items[-1].pressed.emit()
	_ok("113 gửi đường tới trụ sở", _main.guide.goal != Vector2.INF and ph._app == "ban_do", _main.guide.title)
	_main.guide.clear()
	ph.home()
	ph._items[6].pressed.emit()
	await _wait(0.1)
	_ok("Bật đèn pin", ph._lamp.visible)
	ph._open("den_pin")
	_ok("Đang cầm máy thì không đấm", not p.fight._able() and p.fight._busy <= 0.0)
	p.fight.taken(1.0, p.global_position + Vector3.FORWARD, false)
	_ok("Bị đánh thì cất máy", not ph.up and p.fight._able())
	_main.vitals.health = 100.0
	await _wait(1.0)
	for place: String in ["xanh-square", "cho-cat-ba", "ben-gia-luan"]:
		_main.teleport(place)
		await _wait(2.0)
		for kind: String in ["xe_tay_ga", "oto_bon_cua"]:
			if not ph.up:
				ph.toggle()
			var v := ph._bring(kind)
			var far := v.global_position.distance_to(p.global_position) if v else -1.0
			var y := v.global_position.y if v else 0.0
			await _wait(1.0)
			_ok("Gọi %s tới %s" % [kind, place], v != null and far < 145.0 and absf(v.global_position.y - y) < 0.3, "cách %.0f m" % far)
			if v and place == "xanh-square" and kind == "xe_tay_ga":
				p.global_position = v.global_transform * Vector3(-1.0, 0.3, 0.0)
				await _wait(0.5)
				await _tap(KEY_F)
				await _wait(4.0)
				_ok("Lên được xe vừa gọi", p.riding == v)
				await _tap(KEY_UP)
				await _wait(0.3)
				_ok("Đang lái vẫn mở được máy", ph.up)
				v.crash(8.0, v.global_position + v.forward(), -v.forward())
				if p.riding == v:
					ph._do("sua_xe")
					_ok("Thợ sửa xe", v.damage == null or v.damage.engine >= 999.0)
				await _tap(KEY_ESCAPE)
				_ok("Esc cất máy, không mở Cài đặt", not ph.up and _main.hud.modal == null)
				if p.riding == v:
					v.release()
				await _wait(5.0)
				p.stand_now()
	_main.teleport("xanh-square")
	await _wait(2.0)
	if not ph.up:
		ph.toggle()
	ph._start_camera()
	await _wait(0.3)
	_ok("Máy ảnh: ẩn giao diện", ph.shooting and ph._cam.current and not _main.hud.visible)
	await _tap(KEY_COMMA)
	_ok("Phím đến nhanh khóa khi đang ngắm", p.global_position.distance_to(at) < 60.0)
	await _shot("may-anh")
	await _tap(KEY_UP)
	await _wait(0.8)
	_ok("Đổi sang tự chụp", ph.selfie)
	await _shot("tu-chup")
	if _pics != "":
		RenderingServer.render_loop_enabled = true
		var path: String = await ph.snap()
		RenderingServer.render_loop_enabled = false
		_ok("Lưu ảnh", FileAccess.file_exists(path) and ph._photos().has(path))
		DirAccess.remove_absolute(path)
	await _tap(KEY_ESCAPE)
	_ok("Esc thoát máy ảnh, giao diện trở lại", not ph.shooting and _main.hud.visible and p.camera.current and ph.up)
	await _tap(KEY_TAB)
	await _wait(0.5)
	_ok("Mở balo thì cất máy", not ph.up and _main.hud.modal != null)
	await _tap(KEY_TAB)
	_main.vitals.health = 40.0
	await _tap(KEY_UP)
	ph._do("cap_cuu")
	await _wait(5.0)
	var hos: Dictionary = _main.locations.filter(func(l: Dictionary) -> bool: return l.get("id", "") == "benh-vien-cat-ba")[0]
	_ok("115 đưa về bệnh viện, hồi máu", _main.vitals.health > 95.0 and Vector2(p.global_position.x - hos.game[0], p.global_position.z + hos.game[1]).length() < 40.0)
	print("HỎNG: %d" % _bad)
	quit(_bad)
