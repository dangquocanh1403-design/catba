extends SceneTree
## Nhân vật tự tạo trong game thật: mở game lần đầu qua intro (phải tạo nhân vật trước), vào map, sửa từ Cài đặt, đổi giới tính.
## Chạy: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/view_person.gd -- --intro --new-bag --no-animals --no-traffic --time=10:00 --out=/tmp/nv
## Không đụng nhân vật đã lưu: dùng tệp lưu thử riêng. Tắt vẽ giữa các ảnh nên cần --fixed-fps.
var _out := "/tmp/nv"
var _bad := 0
var _m: Node
var _p: Player


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	CharStore.file = "user://nhan-vat-thu.json"
	for tail in ["", ".cu", ".moi"]: # lần chạy trước dở dang để lại bản dự phòng
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CharStore.file + tail))
	RenderingServer.render_loop_enabled = false
	_run.call_deferred()


func _ok(what: String, good: bool) -> void:
	print("ĐẠT   " if good else "HỎNG  ", what)
	_bad += 0 if good else 1


func _shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, n], 0.92)
	print("ảnh %s: %d tam giác, %d lệnh vẽ, %d giây" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Time.get_ticks_msec() / 1000])
	RenderingServer.render_loop_enabled = false


func _creator() -> CharCreator:
	for i in 2000:
		var c := root.find_children("*", "CharCreator", true, false)
		if not c.is_empty():
			for k in 10:
				await process_frame
			return c[0]
		await process_frame
	return null


func _view(turn: float, far := 3.4) -> void:
	_p.cam_distance = far
	_p.yaw = _p._body.global_rotation.y + deg_to_rad(turn)
	_p.pitch = -0.1
	for i in 3:
		await physics_frame
	_p.look_age = 0.0
	_p.snap_camera()


func _run() -> void:
	if "--tiem" in OS.get_cmdline_user_args(): # chỉ thử các cửa hàng, không qua intro (bỏ --intro)
		_m = load("res://scenes/main.tscn").instantiate()
		root.add_child(_m)
		while _m.player == null or _m.style_visit == null or _m.hud == null:
			await process_frame
		_p = _m.player
		await _shops()
		_end()
		return
	root.add_child(load("res://scenes/intro.tscn").instantiate())
	var c := await _creator()
	_ok("Mở game lần đầu: màn hình tạo nhân vật hiện ra", c != null)
	if c == null:
		quit(1)
		return
	_m = c.get_parent()
	_p = _m.player
	_ok("Game đứng yên trong lúc tạo", paused)
	for i in 120:
		await process_frame
	await _shot("1-lan-dau")
	c.look = CharStore.clean(CharLook.shuffle(CharLook.fresh("nu")))
	c.confirm()
	for i in 90:
		await process_frame
	_ok("Tạo xong thì vào game, đã lưu", not paused and not root.disable_3d and CharStore.has() and _p.look.gender == "nu")
	_m.teleport("xanh-square")
	for i in 120:
		await physics_frame
	await _view(150.0)
	await _shot("2-nu")
	await _view(0.0, 5.0)
	Input.action_press("move_forward")
	for i in 70:
		await physics_frame
	await _shot("3-nu-chay")
	Input.action_release("move_forward")
	_m.open_settings()
	_m.settings_panel.person_asked.emit()
	c = await _creator()
	_ok("Sửa từ Cài đặt, mang đúng ngoại hình đang có", c != null and c.look.gender == "nu" and c.look.hash() == _p.look.hash())
	c.look = CharStore.clean(CharLook.shuffle(CharLook.fresh("nam")))
	c.confirm()
	for i in 60:
		await physics_frame
	_ok("Đổi sang nam ngay trong game", _p.look.gender == "nam" and not paused)
	await _view(150.0)
	await _shot("4-nam")
	await _shops()
	_p.hide()
	await _shot("5-khong-nguoi")
	_end()


func _end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CharStore.file))
	print("XONG: %d hỏng" % _bad)
	quit(1 if _bad else 0)


func _shops() -> void:
	var c: CharCreator
	# ba cửa hàng: đứng trước gương, ghế cắt tóc, ghế xăm bấm G, chọn, trả tiền
	for shop: Array in [["quan_ao", "gương thử đồ", StyleShops.CLOTH], ["toc", "ghế cắt tóc", StyleShops.HAIR], ["xam", "ghế xăm", StyleShops.TATTOO]]:
		var desk: Dictionary = _m.style_shops.desks.filter(func(d: Dictionary) -> bool: return d.shop == shop[2] and d.name == shop[1])[0]
		_p.global_position = desk.at + Vector3.UP * 0.1
		_p.velocity = Vector3.ZERO
		for i in 60:
			await physics_frame
		_ok("%s: có lời mời bấm phím" % shop[1], _m.style_visit.prompt() != "")
		var press := InputEventKey.new()
		press.physical_keycode = KEY_G
		press.keycode = KEY_G
		press.pressed = true
		Input.parse_input_event(press)
		c = await _creator()
		_ok("%s: mở đúng màn hình" % shop[1], c != null and c.mode == shop[0])
		if shop[0] == "quan_ao":
			c.look.clothing.ao = {"id": "hoodie", "color": "2f6f73"}
		elif shop[0] == "xam":
			c.look.tattoos.append({"zone": "tay_trai", "id": "rong", "size": 1.2, "x": 0.0, "y": 0.0, "turn": 0.0})
		else:
			c.look.hairstyle = "curly" if c.look.hairstyle != "curly" else "undercut"
		var due := StylePrice.total(c.bill())
		var want: String = JSON.stringify(CharStore.clean(c.look))
		var had: int = Wallet.me.cash + Wallet.me.bank
		c.confirm()
		for i in 60:
			await physics_frame
		_ok("%s: trả %s, mặc ngay" % [shop[1], Wallet.vnd(due)], due > 0 and had - Wallet.me.cash - Wallet.me.bank == due and JSON.stringify(_p.look) == want and not paused)
		await _view(150.0, 2.2)
		await _shot("6-" + shop[0])
