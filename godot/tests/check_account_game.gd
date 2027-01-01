extends SceneTree
## Cả vòng thật: intro -> đăng ký -> tạo nhân vật -> map đọc đúng dữ liệu tài khoản -> đăng xuất trong game -> đăng nhập lại -> map dựng lần hai. Khoảng 1,5 phút.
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
	Wallet.me.pay(20000, "Thử")
	m.bag_world.bag.add("nuoc_suoi" if Items.LIST.has("nuoc_suoi") else Items.LIST.keys()[0], 1)
	var cash: int = Wallet.me.cash + Wallet.me.bank
	for i in 5:
		await process_frame
	_ok("Ví, balo ghi vào thư mục tài khoản", FileAccess.file_exists(home + "vi_tien.json") and FileAccess.file_exists(home + "balo.json"))
	m.settings_panel.leave_asked.emit()
	await process_frame
	s = await _until(_screen)
	_ok("Đăng xuất trong game về màn hình đăng nhập, map đã gỡ", s.page == "dang_nhap" and not Account.on() and not is_instance_valid(m) and not paused and Wallet.me == null and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	_ok("Điện thoại lưu lúc thoát, vẫn trong thư mục tài khoản", FileAccess.file_exists(home + "dien_thoai.json"))
	s._name.text = "nguoi_thu"
	s._word.text = "Thuyen!2027"
	s._send()
	await _until(func() -> bool: return s.page == "tai_khoan")
	_ok("Đăng nhập lại: nhân vật còn", not s._look.is_empty())
	s._enter()
	m = await _until(_game)
	_ok("Vào lại game: tiền và người như cũ", Wallet.me.cash + Wallet.me.bank == cash and m.player.look.gender == "nu")
	await Account.logout()
	m.free()
	_wipe(home.trim_suffix("/"))
	_wipe("user://thu-tk2")
	print("XONG: %d hỏng" % _bad)
	quit(1 if _bad else 0)
