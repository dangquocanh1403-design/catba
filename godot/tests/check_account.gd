extends SceneTree
## Tài khoản: quy định tên, mật khẩu, đăng ký, đăng nhập, khóa tạm, phiên, chép dữ liệu cũ, tên hiển thị, giao diện. Không dựng map, không đụng tài khoản thật.
## Chạy: godot --headless --path . -s res://tests/check_account.gd      Có ảnh: xvfb-run -a godot --path . --resolution 1280x720 -s res://tests/check_account.gd -- --out=/tmp/tk
var _bad := 0
var _out := ""
var _dirs: Array[String] = []


func _ok(what: String, good: bool) -> void:
	print("ĐẠT   " if good else "HỎNG  ", what)
	_bad += 0 if good else 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	AccountStore.file = "user://thu-tk/so.json"
	AccountStore.rounds = 1000
	Account.session_file = "user://thu-tk/phien.dat"
	Account.old_base = "user://thu-tk/cu/"
	_wipe("user://thu-tk")
	_run.call_deferred()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d in DirAccess.get_directories_at(dir):
		_wipe(dir + "/" + d)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)


func _shot(n: String) -> void:
	for i in 14:
		await process_frame
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, n])


func _run() -> void:
	# mật khẩu: đối chiếu với hashlib.pbkdf2_hmac của Python
	_ok("PBKDF2 khớp chuẩn", AccountStore.pbkdf2("password".to_utf8_buffer(), "salt".to_utf8_buffer(), 20000).hex_encode() == "2a6a4f0832d046838f4a22cbadc94dff08a5bcc328467ee3cade8db8c5d93b87")
	for n in ["", "abc", "a".repeat(21), "1abcd", "quốc anh", "quoc anh", "quoc-anh", "Admin"]:
		_ok("Tên bị từ chối: “%s”" % n, AccountStore.name_error(n) != "")
	for n in ["quoc", "Quoc_Anh03", "a".repeat(20)]:
		_ok("Tên được nhận: %s" % n, AccountStore.name_error(n) == "")
	for w in ["", "abc123", "abcdefgh", "12345678", "mậtkhẩu123", "abc 12345", "xQuocAnh99", "Matkhau123", "a1".repeat(33)]:
		_ok("Mật khẩu bị từ chối: “%s”" % w.left(20), AccountStore.password_error(w, "quocanh") != "")
	_ok("Mật khẩu được nhận", AccountStore.password_error("Thuyen!2027", "quocanh") == "")

	# dữ liệu cũ
	DirAccess.make_dir_recursive_absolute("user://thu-tk/cu/anh")
	CharStore.file = "user://thu-tk/cu/characters.json"
	var old := CharLook.fresh("nu")
	old.gym = {"nguc": 0.4}
	CharStore.save_look(old)
	FileAccess.open("user://thu-tk/cu/vi_tien.json", FileAccess.WRITE).store_string(JSON.stringify({"account": "190012345678", "cash": 777000, "bank": 1}))
	FileAccess.open("user://thu-tk/cu/anh/a.jpg", FileAccess.WRITE).store_string("anh")

	_ok("Chưa đăng nhập: đường dẫn như cũ", Account.path("balo.json") == "user://balo.json")
	_ok("Mật khẩu nhập lại sai", (await Account.register("QuocAnh", "Thuyen!2027", "Thuyen!2028", true)).field == "nhap_lai")
	var a := await Account.register("QuocAnh", "Thuyen!2027", "Thuyen!2027", true)
	_dirs.append(Account.path(""))
	_ok("Đăng ký được, có Account ID", a.ok and Account.power() and a.role == "admin" and RegEx.create_from_string("^CB-\\d{8}$").search(a.id) != null and Account.on())
	var purse := Wallet.new()
	root.add_child(purse)
	purse.start(true)
	_ok("Tài khoản đầu tiên nhận nhân vật, ví, ảnh cũ", CharStore.has() and CharStore.load_look().gender == "nu" and CharStore.load_look().gym.nguc == 0.4 and purse._own[0] == 777000 and purse.endless and FileAccess.file_exists(Account.path("anh/a.jpg")))
	_ok("Bản cũ còn nguyên", FileAccess.file_exists("user://thu-tk/cu/vi_tien.json"))
	purse.free()
	var text := FileAccess.get_file_as_string(AccountStore.file)
	_ok("Sổ không chứa mật khẩu, mã phiên", not text.contains("Thuyen") and not text.contains(Account._token) and not FileAccess.get_file_as_bytes(Account.session_file).get_string_from_ascii().contains("CB-"))

	# phiên
	var first: String = a.id
	var used := FileAccess.get_file_as_bytes(Account.session_file)
	_forget_memory()
	_ok("Mở lại game: vào thẳng", (await Account.resume()).ok and Account.id == first)
	FileAccess.open(Account.session_file, FileAccess.WRITE).store_buffer(used)
	_forget_memory()
	_ok("Phiên đã dùng rồi không dùng lại được", not (await Account.resume()).ok and not Account.on() and not Account.remembered())
	_ok("Không phân biệt hoa thường khi đăng nhập", (await Account.login("quocanh", "Thuyen!2027", true)).ok and Account.name == "QuocAnh")
	_forget_memory()
	AccountStore.clock = 31.0 * 86400.0
	_ok("Phiên quá 30 ngày hết hạn", not (await Account.resume()).ok)
	AccountStore.clock = 0.0
	await Account.login("quocanh", "Thuyen!2027", true)
	await Account.logout()
	_ok("Đăng xuất: xóa phiên ở máy và trong sổ", not Account.remembered() and not FileAccess.get_file_as_string(AccountStore.file).contains("session"))
	await Account.login("quocanh", "Thuyen!2027", false)
	_ok("Không chọn ghi nhớ thì không lưu phiên", Account.on() and not Account.remembered())
	await Account.logout()

	# tên trùng, tài khoản thứ hai
	_ok("Tên trùng (khác hoa thường) bị từ chối", (await Account.register("QUOCANH", "Thuyen!2027", "Thuyen!2027", false)).field == "ten")
	var b := await Account.register("nguoi_hai", "Thuyen!2027", "Thuyen!2027", false)
	_dirs.append(Account.path(""))
	_ok("Tài khoản thứ hai: ID khác, chưa có nhân vật", b.ok and not Account.power() and b.id != first and not CharStore.has())
	await Account.logout()

	var book := AccountStore._read()
	for w: Dictionary in book.accounts.values():
		w.erase("role")
	AccountStore._write(book)
	await Account.login("quocanh", "Thuyen!2027", false)
	_ok("Sổ cũ chưa ghi quyền: tài khoản đầu vẫn là quản trị", Account.power())
	await Account.logout()
	await Account.login("nguoi_hai", "Thuyen!2027", false)
	_ok("Sổ cũ chưa ghi quyền: tài khoản sau là người chơi", not Account.power())
	await Account.logout()

	# sai mật khẩu
	var e1 := await Account.login("quocanh", "saibet123", false)
	var e2 := await Account.login("khong_co", "saibet123", false)
	_ok("Sai mật khẩu và tên không có báo giống nhau", not e1.ok and e1 == e2)
	for i in 3:
		await Account.login("quocanh", "saibet123", false)
	var l := await Account.login("quocanh", "saibet123", false)
	_ok("Sai 5 lần thì khóa 30 giây", l.get("wait", 0) == 30)
	_ok("Đang khóa thì đúng mật khẩu cũng chưa vào được", not (await Account.login("quocanh", "Thuyen!2027", false)).ok)
	AccountStore.clock = 31.0
	_ok("Sai tiếp thì khóa lâu gấp đôi", (await Account.login("quocanh", "saibet123", false)).get("wait", 0) == 60)
	AccountStore.clock = 95.0
	AccountStore.rounds = 1500
	_ok("Hết khóa, đúng mật khẩu thì vào", (await Account.login("quocanh", "Thuyen!2027", false)).ok)
	AccountStore.clock = 0.0
	_ok("Mật khẩu tự nâng mức băm, vẫn đăng nhập được", FileAccess.get_file_as_string(AccountStore.file).contains("1500"))
	await Account.logout()
	_ok("Đăng nhập lại sau khi nâng", (await Account.login("quocanh", "Thuyen!2027", false)).ok)
	await Account.logout()

	# sổ hỏng: dùng bản dự phòng
	FileAccess.open(AccountStore.file, FileAccess.WRITE).store_string("{hong")
	_ok("Sổ hỏng thì dùng bản dự phòng", (await Account.login("quocanh", "Thuyen!2027", false)).ok)
	await Account.logout()

	# tên hiển thị
	_ok("Tên hiển thị có dấu, gọn dấu cách", CharStore.clean({"name": "  Quốc   Anh "}).name == "Quốc Anh")
	_ok("Tên hiển thị lạ bị bỏ", CharStore.clean({"name": "[b]x[/b]"}).name == "" and CharStore.clean({"name": "x"}).name == "")
	_ok("Tên hiển thị đi qua mạng", CharStore.unpack(CharStore.pack({"name": "Quốc Anh"})).name == "Quốc Anh")

	await _screens()
	await Account.logout()
	for d in _dirs:
		_wipe(d.trim_suffix("/"))
	_wipe("user://thu-tk")
	print("XONG: %d hỏng" % _bad)
	quit(1 if _bad else 0)


func _forget_memory() -> void:
	Account.id = ""
	Account._token = ""


func _press(s: AccountScreen, text: String) -> void:
	for b: Button in s._card.find_children("*", "Button", true, false):
		if b.text == text:
			b.pressed.emit()
			return
	_ok("Có nút " + text, false)


func _idle(s: AccountScreen) -> void:
	await process_frame
	while s._busy:
		await process_frame


func _has(s: AccountScreen, text: String) -> bool:
	return s._card.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains(text))


func _screens() -> void:
	AccountStore.rounds = 1000
	var s := AccountScreen.new()
	root.add_child(s)
	var played := [0]
	s.play.connect(func() -> void: played[0] += 1)
	await _shot("1-dang-nhap")
	_press(s, "Đăng ký")
	s._name.text = "quocanh"
	s._word.text = "abc"
	s._again.text = "abd"
	s._send()
	_ok("Đăng ký sai: báo ở từng ô", _has(s, "dài từ 8") and _has(s, "không giống nhau"))
	_ok("Mật khẩu đang ẩn", s._word.secret and s._again.secret)
	(s._word.get_parent().get_child(1) as Button).pressed.emit()
	_ok("Nút mắt hiện mật khẩu", not s._word.secret and s._again.secret)
	await _shot("2-dang-ky-loi")
	s._word.text = "Thuyen!2027"
	s._again.text = "Thuyen!2027"
	s._send()
	await _idle(s)
	_ok("Tên trùng báo ngay dưới ô tên", _has(s, "đã có người dùng"))
	s._name.text = "nguoi_ba"
	s._send()
	await _idle(s)
	_dirs.append(Account.path(""))
	_ok("Trang tài khoản: tên, ID, chưa có nhân vật", s.page == "tai_khoan" and _has(s, "nguoi_ba") and _has(s, Account.id) and _has(s, "Chưa khởi tạo nhân vật"))
	await _shot("3-chua-co-nhan-vat")
	_press(s, "VÀO CHƠI")
	for i in 20:
		await process_frame
	var c: CharCreator = s.find_children("*", "CharCreator", true, false)[0]
	_ok("VÀO CHƠI mở màn hình tạo nhân vật", played[0] == 0)
	var edit: LineEdit = c.panel.find_children("*", "LineEdit", true, false)[0]
	_ok("Ô tên hiển thị gợi ý tên tài khoản", edit.placeholder_text == "nguoi_ba")
	edit.text = "Quốc@"
	edit.text_changed.emit(edit.text)
	c.panel.ask()
	_ok("Tên hiển thị sai thì chưa cho xong", not c.panel.asking())
	await _shot("4-ten-hien-thi")
	edit = c.panel.find_children("*", "LineEdit", true, false)[0]
	edit.text = "Quốc Anh"
	edit.text_changed.emit(edit.text)
	c.set_gender("nu")
	c.reset()
	c.shuffle()
	_ok("Đổi giới tính, đặt lại, ngẫu nhiên không mất tên", c.look.name == "Quốc Anh")
	c.cancel()
	for i in 4:
		await process_frame
	_ok("Bỏ giữa chừng thì về trang tài khoản", not s._busy and played[0] == 0 and not CharStore.has() and not paused)
	_press(s, "VÀO CHƠI")
	for i in 20:
		await process_frame
	c = s.find_children("*", "CharCreator", true, false)[0]
	c.look["name"] = "Quốc Anh"
	c.confirm()
	await process_frame
	_ok("Tạo xong: lưu vào tài khoản rồi vào game", played[0] == 1 and CharStore.load_look().name == "Quốc Anh")
	Settings.setup() # nút Đăng xuất ghi cài đặt: phải nạp trước kẻo ghi đè phím đã đổi
	var set_ := SettingsPanel.new()
	root.add_child(set_)
	set_.fit(root.get_visible_rect().size)
	set_.opened()
	s.hide()
	var outs := [0]
	set_.leave_asked.connect(func() -> void: outs[0] += 1)
	await _shot("7-cai-dat")
	for b: Button in set_.find_children("*", "Button", true, false):
		if b.text == "Đăng xuất":
			b.pressed.emit()
			b.pressed.emit()
	_ok("Cài đặt có nút Đăng xuất, hỏi lại một lần", outs[0] == 1)
	set_.free()
	s.queue_free()
	for i in 4:
		await process_frame
	s = AccountScreen.new()
	root.add_child(s)
	s.play.connect(func() -> void: played[0] += 1)
	for i in 20:
		await process_frame
	_ok("Có nhân vật: hiện tên, ảnh đại diện", _has(s, "đã sẵn sàng") and _has(s, "Quốc Anh") and is_instance_valid(s._face))
	await _shot("5-da-co-nhan-vat")
	_press(s, "VÀO CHƠI")
	_ok("Có nhân vật thì vào thẳng game", played[0] == 2)
	s._busy = false
	_press(s, "Đăng xuất")
	await _idle(s)
	_ok("Đăng xuất về trang đăng nhập, sẵn tên", s.page == "dang_nhap" and not Account.on() and s._name.text == "nguoi_ba")
	for i in 5:
		s._word.text = "saibet123"
		s._send()
		await _idle(s)
	await process_frame
	_ok("Sai nhiều lần: đếm ngược", _has(s, "Thử lại sau"))
	await _shot("6-khoa-tam")
	s.queue_free()
