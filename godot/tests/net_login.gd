extends SceneTree
## Vòng thật qua máy chủ: intro -> đăng ký ở Backend -> tạo nhân vật -> vào thế giới chung -> chat -> đăng xuất -> máy mới đăng nhập lại, nhân vật tải từ máy chủ.
## Chạy bằng: LOGIN=1 bash godot/tests/check_net.sh

var bad := 0
var net: NetNode


func ok(what: String, good: bool, note := "") -> void:
	bad += 0 if good else 1
	print("[vao] %s %s %s" % ["ĐẠT " if good else "HỎNG", what, note])


func until(f: Callable, s := 120.0) -> Variant:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		var v: Variant = f.call()
		if v:
			return v
		await process_frame
	return null


func _screen() -> Variant:
	var l := root.find_children("*", "AccountScreen", true, false)
	return null if l.is_empty() or l[0]._busy else l[0]


func _game() -> Variant:
	return current_scene if current_scene != null and current_scene.get("hud") != null and root.find_children("Intro*", "CanvasLayer", false, false).is_empty() else null


func _initialize() -> void:
	_run.call_deferred()


func _fill(s: AccountScreen, page: String, word: String) -> void:
	if s.page != page:
		s._turn(page)
	s._name.text = "nguoi_moi"
	s._word.text = word
	if page == "dang_ky":
		s._again.text = word
	s._send()


func _run() -> void:
	net = root.get_node("Net")
	var first: Node = load("res://scenes/intro.tscn").instantiate()
	root.add_child(first)
	current_scene = first
	var s: AccountScreen = await until(_screen)
	_fill(s, "dang_ky", "Thuyen!2027")
	ok("đăng ký qua máy chủ", await until(func() -> bool: return s.page == "tai_khoan", 20.0) == true, Account.id)
	ok("sổ trên máy không có tài khoản này", not FileAccess.file_exists(AccountStore.file))
	if bad > 0:
		quit(1)
		return
	ok("tài khoản mới là người thường", not Account.power())
	s._enter()
	var c: CharCreator = await until(func() -> Variant:
		var l := s.find_children("*", "CharCreator", true, false)
		return null if l.is_empty() else l[0])
	c.set_gender("nu")
	c.look["name"] = "Thử Nghiệm"
	c.confirm()
	var m: Node = await until(_game, 200.0)
	ok("vào thế giới chung", await until(func() -> bool: return net.live, 60.0) == true, str(net.me.get("name", "")))
	ok("máy chủ biết đúng tên, đúng người", net.me.get("name", "") == "Thử Nghiệm" and net.me.account == Account.id and m.player.look.gender == "nu")
	var heard := []
	m.chat.link.text_in.connect(func(_i: int, n: String, t: String) -> void: heard.append([n, t]))
	m.chat.link.send_text("xin chào")
	ok("chat trong game đi qua máy chủ", m.chat.link.online() and await until(func() -> bool: return ["Thử Nghiệm", "xin chào"] in heard, 5.0) == true)
	m.player.look.hair_color = "aa2211"
	await create_timer(2.5).timeout
	var home := Account.path("")
	m.settings_panel.leave_asked.emit()
	await process_frame
	s = await until(_screen)
	ok("đăng xuất thì rời máy chủ", not net.live and net.token == "" and not Account.on())
	for f in DirAccess.get_files_at(home): # như một máy tính khác
		DirAccess.remove_absolute(home + f)
	_fill(s, "dang_nhap", "sai!mat_khau1")
	await create_timer(1.5).timeout
	ok("sai mật khẩu thì báo", s.page == "dang_nhap" and s._note.text != "", s._note.text)
	await create_timer(1.0).timeout # máy chủ lưu xong
	_fill(s, "dang_nhap", "Thuyen!2027")
	await until(func() -> bool: return s.page == "tai_khoan", 20.0)
	ok("nhân vật tải từ máy chủ", s._look.get("name", "") == "Thử Nghiệm" and s._look.get("hair_color", "") == "aa2211", str(s._look.get("hair_color")))
	net.api.url = "http://127.0.0.1:1"
	var r := await Account.resume()
	ok("mất mạng thì báo, không vào được", not r.ok)
	print("[vao] %d hỏng" % bad)
	quit(mini(bad, 1))
