extends SceneTree
## Thử Cài đặt với game thật: mở/đóng bằng Esc, đổi phím và đổi chéo, lưu rồi đọc lại, âm lượng, chuột, tiếng theo chỗ đứng, bước chân, thuyền.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_settings.gd   (tệp cài đặt cũ được trả lại như trước)

var _main: Node
var _bad := 0
var _old := PackedByteArray()
var _had := false


func _initialize() -> void:
	_had = FileAccess.file_exists("user://settings.cfg")
	if _had:
		_old = FileAccess.get_file_as_bytes("user://settings.cfg")
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))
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


func _speed() -> float:
	var v: Vector3 = _main.player.velocity
	return Vector2(v.x, v.z).length()


func _run() -> void:
	await _wait(0.3)
	var p: Player = _main.player
	var hud: GameHud = _main.hud
	var panel: SettingsPanel = _main.settings_panel
	var s: Sounds = _main.sounds
	_main.day_night.override_hours = 10.0
	_main.day_night.apply()
	_main.teleport("xanh-square")
	await _wait(3.0)

	# phím mặc định
	var clash := []
	for r: Array in Keys.LIST:
		if Keys.clash(r[0], Keys.code(r[0])) != "":
			clash.append(r[0])
	_ok("Phím mặc định không trùng nhau", clash.is_empty(), str(clash))
	_key(KEY_W, true)
	await _wait(1.0)
	_ok("W đi tới", absf(_speed() - Player.WALK) < 0.3, "%.1f m/s" % _speed())
	_key(KEY_SHIFT, true)
	await _wait(1.0)
	_ok("Shift chạy nhanh", _speed() > 7.5, "%.1f m/s" % _speed())
	_key(KEY_SHIFT, false)
	_key(KEY_CTRL, true)
	await _wait(1.0)
	_ok("Ctrl đi thong thả", _speed() < 2.0 and _speed() > 1.0, "%.1f m/s" % _speed())
	_key(KEY_CTRL, false)
	_key(KEY_W, false)
	await _wait(0.5)

	# mở, đóng: game vẫn chạy, phím điều khiển bị khóa
	await _tap(KEY_ESCAPE)
	_ok("Esc mở cài đặt, game không dừng", panel.visible and hud.modal == panel and not paused)
	var was: Vector3 = p.global_position
	_key(KEY_W, true)
	await _wait(0.5)
	await _tap(KEY_SPACE)
	await _tap(KEY_V)
	await _tap(KEY_F)
	_key(KEY_W, false)
	_ok("Đang mở cài đặt thì bấm W, Space, V, F nhân vật vẫn đứng yên", p.global_position.distance_to(was) < 0.05 and p.riding == null and panel.visible, "%.3f m" % p.global_position.distance_to(was))
	p.global_position.y += 3.0
	await _wait(1.5)
	_ok("Đang mở cài đặt thế giới vẫn chạy: thả từ trên cao thì rơi xuống đất", absf(p.global_position.y - was.y) < 0.1)
	for page: Array in SettingsPanel.PAGES:
		panel._show_page(page[0])
		await process_frame
	_ok("Bảng phím liệt kê đủ", _count_keys(panel) == Keys.LIST.size(), "%d hành động" % Keys.LIST.size())
	panel._show_page("phim")

	# đổi phím: Nhảy sang J (đang là bến Bèo) thì hai bên đổi cho nhau
	panel._catch("nhay")
	await _tap(KEY_J)
	_ok("Nhảy sang J, bến Bèo nhận Space", Keys.code("nhay") == KEY_J and Keys.code("den_ben_beo") == KEY_SPACE, panel._note.text)
	panel._catch("an")
	await _tap(KEY_ESCAPE)
	_ok("Esc khi chờ phím: giữ phím cũ, bảng vẫn mở", Keys.code("an") == KEY_E and panel.visible)
	panel._catch("thuyen")
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_MIDDLE
	m.pressed = true
	Input.parse_input_event(m)
	Input.flush_buffered_events()
	await _wait(0.1)
	_ok("Gán được nút chuột giữa", Keys.text("thuyen") == "Chuột giữa")
	panel._catch("chay_nhanh")
	await _tap(KEY_ALT)
	Settings.values.do_nhay = 200
	Settings.values.dao_doc = true
	panel._set_value("goc_nhin", 80)
	_ok("Góc nhìn đổi ngay", is_equal_approx(p.camera.fov, 80.0))
	panel._set_value("do_sang", 120)
	_ok("Độ sáng đổi ngay", is_equal_approx(_main.environment.adjustment_brightness, 1.2))
	panel._set_value("hien_minimap", false)
	_ok("Ẩn được minimap", not hud.map.visible)
	panel._set_value("tong", 50)
	var db := AudioServer.get_bus_volume_db(0)
	_ok("Âm lượng chung 50 %", absf(db - linear_to_db(0.25)) < 0.1, "%.1f dB" % db)
	panel._set_value("moi_truong", 0)
	_ok("Âm lượng 0 là tắt hẳn kênh", AudioServer.is_bus_mute(AudioServer.get_bus_index("MoiTruong")))
	panel._set_value("tat_tieng", true)
	_ok("Tắt hết tiếng", AudioServer.is_bus_mute(0))
	panel._set_value("tat_tieng", false)
	await _tap(KEY_ESCAPE)
	_ok("Esc đóng cài đặt, điều khiển lại được", not panel.visible and hud.modal == null and not paused)

	await _tap(KEY_SPACE)
	await _wait(1.0)
	_ok("Space giờ đưa tới bến Bèo", p.global_position.x > 800.0, str(p.global_position.round()))
	_main.teleport("xanh-square")
	await _wait(3.0)
	_key(KEY_J, true)
	await _wait(0.1)
	_key(KEY_J, false)
	_ok("J giờ là nhảy", p.velocity.y > 1.0 or not p.is_on_floor())
	await _wait(1.5)
	_key(KEY_W, true)
	_key(KEY_ALT, true)
	await _wait(1.0)
	_ok("Alt giờ là chạy nhanh", _speed() > 7.5, "%.1f m/s" % _speed())
	_key(KEY_ALT, false)
	_key(KEY_W, false)
	var turn := Settings.look(Vector2(10, 10))
	_ok("Độ nhạy 200 % và đảo chiều", turn.is_equal_approx(Vector2(0.05, -0.05)))

	# lưu rồi đọc lại như mở game lần sau
	Settings.setup()
	_ok("Mở lại game vẫn giữ phím và mức chỉnh", Keys.code("nhay") == KEY_J and Keys.text("thuyen") == "Chuột giữa" and Settings.number("tong") == 50.0 and Settings.on("dao_doc"))
	var f := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
	f.store_string("[chung]\ntong=\"hong\"\n[keys]\nkhong_co=5\n")
	f.close()
	Settings.setup()
	_ok("Tệp cài đặt hỏng thì lấy mặc định", Settings.number("tong") == 80.0 and Keys.code("nhay") == KEY_SPACE)
	Settings.values = Settings.DEFAULTS.duplicate()
	Keys.setup({})
	Settings.apply_sound()
	hud.refresh()

	# tiếng theo chỗ đứng, theo giờ
	_ok("Đủ tệp âm thanh", _missing(s).is_empty(), str(_missing(s)))
	for spot: Array in [["tung-thu", 10.0], ["xanh-square", 10.0], ["vuon-quoc-gia", 10.0], ["vuon-quoc-gia", 21.0], ["phao-dai-than-cong", 10.0], ["cho-cat-ba", 10.0], ["ben-gia-luan", 10.0]]:
		_main.day_night.override_hours = spot[1]
		_main.day_night.apply()
		_main.teleport(spot[0])
		await _wait(3.5)
		print("      %s %d giờ: %s, mặt đất %s" % [spot[0], spot[1], str(["bien", "chim", "de", "gio"].map(func(n: String) -> String: return "%s %.2f" % [n, s._goal[n]])), s.ground()])
		if spot[0] == "tung-thu":
			_ok("Bãi Tùng Thu nghe sóng, giẫm cát", s._goal.bien > 0.2 and s.ground() == "cat")
			var far: float = s._goal.bien
			var best := Vector3.INF # ra mép nước gần nhất
			for k in 720:
				var q: Vector3 = p.global_position + Vector3(cos(k * 0.0873), 0, sin(k * 0.0873)) * (5.0 + k * 0.2)
				if absf(_main.terrain.height_at(q.x, q.z) - p.sea_level - 0.3) < 0.15:
					best = q
					break
			p.global_position = Vector3(best.x, _main.terrain.height_at(best.x, best.z) + 0.3, best.z)
			await _wait(2.0)
			_ok("Ra mép nước sóng to hơn", s._goal.bien > maxf(far * 1.3, 0.6), "%.2f so với %.2f" % [s._goal.bien, far])
			_ok("Tiếng sóng đang phát", s._loops.bien.playing)
		elif spot[0] == "xanh-square":
			_ok("Quảng trường Xanh: giẫm đá lát", s.ground() == "da")
		elif spot[0] == "vuon-quoc-gia" and spot[1] < 12.0:
			_ok("Vườn quốc gia ban ngày: có chim, không có sóng", s._goal.chim > 0.5 and s._goal.bien < 0.1 and s._goal.de < 0.05)
		elif spot[0] == "vuon-quoc-gia":
			_ok("Vườn quốc gia ban đêm: có dế, chim im", s._goal.de > 0.5 and s._goal.chim < 0.05)

	# bước chân: đếm số tiếng khi chạy bước nhỏ 5 giây
	_main.teleport("xanh-square")
	await _wait(3.0)
	var steps := 0
	var last := s._turn
	_key(KEY_W, true)
	for i in 300:
		p.yaw += 0.015
		await physics_frame
		if s._turn != last:
			steps += posmod(s._turn - last, s._voices.size())
			last = s._turn
	_key(KEY_W, false)
	_ok("Bước chân đều khi chạy bước nhỏ", steps >= 11 and steps <= 17, "%d bước trong 5 giây" % steps)

	# thuyền: máy nổ, phím vẫn lái được, mở bảng thì buông ga
	_main.teleport("cai-beo")
	await _wait(2.0)
	var b: Boat = _main.ben_beo.boats[0]
	b.board(p)
	await _wait(0.5)
	_key(KEY_W, true)
	await _wait(2.0)
	var key := "may_ca_no" if b.key == "ca_no" else "may_thuyen"
	_ok("Thuyền chạy có tiếng máy", b.speed > 1.0 and s._loops[key].playing and s._goal[key] > 0.4, "%.1f m/s, cao độ máy %.2f" % [b.speed, s._loops[key].pitch_scale])
	_main.open_settings()
	var v := b.speed
	await _wait(1.5)
	_ok("Đang mở cài đặt thì thuyền không nhận ga", b.speed < v, "%.1f m/s" % b.speed)
	hud.close_modal()
	_key(KEY_W, false)
	b.release()

	# ô tô: đang chạy mà mở cài đặt thì buông ga, xe vẫn trôi; đóng bảng thì chạy tiếp
	_main.teleport("xanh-square")
	await _wait(3.0)
	var car := Vehicle.new()
	car.terrain = _main.terrain
	_main.add_child(car)
	car.launch("oto_bon_cua", Color.WHITE, Transform3D(Basis.IDENTITY, p.global_position + Vector3(2.6, 0.1, 0)))
	await _wait(0.3)
	car.board(p)
	for i in 540:
		if car.state == Vehicle.DRIVING:
			break
		await physics_frame
	p.gear.press()
	await _wait(3.0)
	_key(KEY_W, true)
	await _wait(1.5)
	v = car.speed
	_main.open_settings()
	var from := car.global_position
	await _wait(0.6)
	_ok("Đang lái ô tô mà mở cài đặt: xe buông ga, vẫn trôi, không dừng game", v > 2.0 and car.speed < v and car.global_position.distance_to(from) > 0.5, "%.1f rồi %.1f m/s" % [v, car.speed])
	hud.close_modal()
	v = car.speed
	await _wait(0.6)
	_ok("Đóng cài đặt thì lái tiếp được", car.speed > v, "%.1f m/s" % car.speed)
	_key(KEY_W, false)

	if _had:
		var back := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		back.store_buffer(_old)
		back.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))
	print("KẾT QUẢ: %d hỏng" % _bad)
	quit(1 if _bad else 0)


func _count_keys(panel: SettingsPanel) -> int:
	panel._show_page("phim")
	return panel._key_buttons.size()


func _missing(s: Sounds) -> Array:
	var need := ["an", "uong", "ga_1", "ga_2", "nuoc_1", "nuoc_2", "nuoc_3", "may_mau", "ui_re", "ui_bam", "ui_mo", "ui_dong", "ui_xong"] + Sounds.LOOPS.keys()
	for g in ["da", "co", "cat", "go"]:
		for i in 5:
			need.append("chan_%s_%d" % [g, i + 1])
	return need.filter(func(n: String) -> bool: return s._load(n) == null)
