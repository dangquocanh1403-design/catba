extends SceneTree
## Cả vòng thật: intro -> đăng ký -> tạo nhân vật -> map đọc đúng dữ liệu tài khoản -> đăng xuất trong game -> tài khoản thứ hai (người chơi thường) -> map dựng lần hai. Kiểm cả quyền quản trị. Khoảng 1,5 phút.
## Chạy: godot --headless --path . -s res://tests/check_account_game.gd -- --account --no-traffic --no-animals --time=10:00
var _bad := 0


func _ok(what: String, good: bool) -> void:
	print("ĐẠT   " if good else "HỎNG  ", what, "   [%d giây]" % (Time.get_ticks_msec() / 1000))
	_bad += 0 if good else 1


func _initialize() -> void:
	AccountStore.file = "user://thu-tk2/so.json"
	AccountStore.rounds = 1000
	Account.session_file = "user://thu-tk2/phien.dat"
	Account.old_base = "user://thu-tk2/cu/"
	_wipe("user://thu-tk2")
	_run.call_deferred()


func _wipe(dir: String) -> void:
	if DirAccess.dir_exists_absolute(dir):
		for d in DirAccess.get_directories_at(dir):
			_wipe(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
		DirAccess.remove_absolute(dir)


func _until(what: Callable) -> Variant:
	for i in 200000:
		var v: Variant = what.call()
		if v:
			return v
		await process_frame
	return null


func _screen() -> Variant:
	var l := root.find_children("*", "AccountScreen", true, false)
	return null if l.is_empty() or l[0]._busy else l[0]


func _game() -> Variant:
	return current_scene if current_scene != null and current_scene.get("hud") != null and not paused and root.find_children("Intro*", "CanvasLayer", false, false).is_empty() else null


## Bấm phím thật; trả về [có bay không, có bị dời xa không] rồi trở lại đi bộ.
func _press(m: Node, _what: String, key: Key) -> Array:
	var at: Vector3 = m.player.global_position
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame
	var out := [not m.walking, m.player.global_position.distance_to(at) > 50.0]
	if not m.walking:
		m.set_walking(true)
	return out


func _run() -> void:
	var first: Node = load("res://scenes/intro.tscn").instantiate()
	root.add_child(first)
	current_scene = first
	var s: AccountScreen = await _until(_screen)
	_ok("Chưa dựng map khi chưa đăng nhập", root.find_children("*", "IslandTerrain", true, false).is_empty())
	s._name.text = "nguoi_thu"
	s._word.text = "Thuyen!2027"
	s._again.text = "Thuyen!2027"
	s._send()
	await _until(func() -> bool: return s.page == "tai_khoan")
	var home := Account.path("")
	s._enter()
	var c: CharCreator = await _until(func() -> Variant:
		var l := s.find_children("*", "CharCreator", true, false)
		return null if l.is_empty() else l[0])
	c.set_gender("nu")
	c.look["name"] = "Thử Nghiệm"
	c.confirm()
	var m: Node = await _until(_game)
	_ok("Vào game sau khi tạo nhân vật, chuột ẩn, 3D bật", m != null and not root.disable_3d)
	_ok("Đúng người vừa tạo", m.player.look.gender == "nu" and CharStore.display_name(m.player.look) == "Thử Nghiệm")
	_ok("Tài khoản đầu tiên là quản trị, tiền vô hạn", Account.power() and Wallet.me.endless and Wallet.me.pay(50_000_000_000, "Thử") and Wallet.me.can_pay(50_000_000_000))
	m.bag_world.bag.add(Items.LIST.keys()[0], 1)
	_ok("Quản trị: F2 bay, phím đến nhanh dịch chuyển", await _press(m, "bay", KEY_F2) == [true, false] and await _press(m, "den_tung_thu", KEY_T) == [false, true])
	for i in 5:
		await process_frame
	_ok("Ví, balo ghi vào thư mục tài khoản", int(JSON.parse_string(FileAccess.get_file_as_string(home + "vi_tien.json")).bank) == Wallet.START_BANK and FileAccess.file_exists(home + "balo.json"))
	m.settings_panel.leave_asked.emit()
	await process_frame
	s = await _until(_screen)
	_ok("Đăng xuất trong game về màn hình đăng nhập, map đã gỡ", s.page == "dang_nhap" and not Account.on() and not is_instance_valid(m) and not paused and Wallet.me == null and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	_ok("Điện thoại lưu lúc thoát, vẫn trong thư mục tài khoản", FileAccess.file_exists(home + "dien_thoai.json"))
	s._turn("dang_ky")
	s._name.text = "nguoi_thuong"
	s._word.text = "Thuyen!2027"
	s._again.text = "Thuyen!2027"
	s._send()
	await _until(func() -> bool: return s.page == "tai_khoan")
	var home2 := Account.path("")
	_ok("Tài khoản thứ hai là người chơi", not Account.power() and s._look.is_empty())
	CharStore.save_look(CharLook.fresh("nam"))
	s._look = CharStore.load_look()
	s._enter()
	m = await _until(_game)
	var had := Wallet.me.cash
	_ok("Người chơi: tiền có hạn, trả là trừ", not Wallet.me.endless and not Wallet.me.can_pay(50_000_000_000) and Wallet.me.pay(20000, "Thử") and Wallet.me.cash == had - 20000)
	_ok("Người chơi: F2 và phím đến nhanh không có tác dụng", await _press(m, "bay", KEY_F2) == [false, false] and await _press(m, "den_tung_thu", KEY_T) == [false, false])
	var stuck := []
	for r: Array in Keys.LIST:
		if r[2] == "Đến nhanh" or r[0] in Keys.ADMIN:
			if not InputMap.action_get_events(r[0]).is_empty():
				stuck.append(r[0])
		elif r[3] != 0 and InputMap.action_get_events(r[0]).is_empty():
			stuck.append(r[0])
	_ok("Chỉ phím quản trị bị gỡ, phím khác còn đủ %s" % [stuck], stuck.is_empty())
	m.open_settings()
	m._update_hud()
	var words := " ".join(m.settings_panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	_ok("Cài đặt, bảng phím không nhắc tới bay, đến nhanh", not words.contains("Đến nhanh") and not words.contains("bay") and words.contains("Đi tới") and not m.hud.help.text.contains("bay") and not m.hud.help.text.contains("ĐẾN NHANH"))
	m.hud.close_modal()
	var ride := BusRide.new()
	ride.phase = BusRide.RIDE
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.keycode = KEY_SPACE
	space.pressed = true
	_ok("Xe buýt: không nhảy thẳng tới trạm", not space.is_action_pressed("buyt_toi") and not ride.take(space))
	ride.free()
	m.phone._spot(m.locations[0])
	var rows := " ".join(m.phone.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) + m.phone.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text))
	_ok("Điện thoại: không có taxi tới nơi luôn, 115 và 112 chỉ đường", rows.contains("Chỉ đường") and not rows.contains("taxi") and str(Phone.contact("115")[3]).begins_with("den:") and str(Phone.contact("112")[3]).begins_with("den:"))
	await Account.logout()
	m.free()
	_wipe(home.trim_suffix("/"))
	_wipe(home2.trim_suffix("/"))
	_wipe("user://thu-tk2")
	print("XONG: %d hỏng" % _bad)
	quit(1 if _bad else 0)
