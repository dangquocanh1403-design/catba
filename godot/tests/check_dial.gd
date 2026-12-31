extends SceneTree
## Kiểm tra đồng hồ tốc độ khi lái xe, không dựng hình 3D nên máy không có card đồ họa vẫn chạy được.
## Chạy: xvfb-run godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/check_dial.gd -- --new-bag --no-animals [--out=thư_mục_ảnh]
var _m: Node
var _p: Player
var _out := ""
var _bad := 0


class Fake extends SpeedDial: # xem thang đo của mọi kiểu xe mà không cần lái
	func _init(top: float, kmh_: float, back := false) -> void:
		super()
		scale_for(top)
		kmh = kmh_
		_back = back


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	root.disable_3d = true
	RenderingServer.render_loop_enabled = false # chỉ vẽ lúc chụp cho nhanh; cần --fixed-fps, bỏ đi nếu game dùng GPU particles
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)
	_run()


func _ok(what: String, good: bool, more := "") -> void:
	_bad += 0 if good else 1
	print("%s  %s  %s" % ["ĐẠT" if good else "LỖI", what, more])


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _shot(title: String) -> void:
	if _out == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	await _wait(0.5)
	_p = _m.player
	var dial: SpeedDial = _m.hud.speed
	for kind: String in Vehicle.KINDS:
		var top := float(Vehicle.KINDS[kind].top)
		dial.scale_for(top)
		_ok("Thang %s" % kind, dial.full > top and dial.full - top <= 30.0, "tối đa %d, thang %d" % [top, dial.full])
	_m.teleport("xanh-square")
	await _wait(1.5)
	_ok("Đi bộ thì không có đồng hồ", not dial.visible)
	var v: Vehicle = null
	for c: Vehicle in _m.fleet.cars:
		if c.kind == "oto_gam_cao" and (v == null or c.global_position.distance_to(_p.global_position) < v.global_position.distance_to(_p.global_position)):
			v = c
	_p.global_position = v.to_global(Vector3(-2.4, 0.5, 0))
	await _wait(0.5)
	v.board(_p)
	for i in 900:
		if v.state == Vehicle.DRIVING:
			break
		await physics_frame
	_p.gear.finish()
	await _wait(0.3)
	_ok("Lên xe thì hiện, đứng yên chỉ 0", dial.visible and dial.kmh == 0.0 and dial.full == 160.0)
	var area := root.get_visible_rect()
	_ok("Nằm góc phải dưới", area.encloses(dial.get_global_rect()) and area.end.x - dial.get_global_rect().end.x < 30.0 and area.end.y - dial.get_global_rect().end.y < 30.0, str(dial.get_global_rect()))
	await _shot("dung-yen")
	Input.action_press("move_forward")
	var far := 0.0
	for i in 150:
		await physics_frame
		far = maxf(far, absf(dial.kmh - absf(v.speed) * 3.6))
	_ok("Kim theo sát tốc độ xe", far < 5.0 and dial.kmh > 10.0, "lệch nhiều nhất %.1f, đang %.0f km/h" % [far, dial.kmh])
	_m._update_hud()
	await _shot("dang-chay")
	Input.action_release("move_forward")
	Input.action_press("move_back")
	for i in 900:
		await physics_frame
		if v.speed < -1.5:
			break
	await _wait(0.4)
	_ok("Lùi thì ghi LÙI", dial._back and dial.kmh > 3.0, "%.0f km/h" % dial.kmh)
	await _shot("lui")
	Input.action_release("move_back")
	_m.phone.toggle()
	await _wait(0.6)
	_m._update_hud()
	await process_frame
	await process_frame
	var line: Rect2 = _m.hud.prompt.get_global_rect()
	_ok("Dòng nhắc phím không đè lên thứ khác", [dial, _m.phone, _m.hud.map, _m.hud.fuel].all(func(c: Control) -> bool: return not c.get_global_rect().intersects(line)), str(line))
	_ok("Mở điện thoại thì đồng hồ tránh sang trái", _m.phone.up and not dial.get_global_rect().intersects(_m.phone.get_global_rect()) and dial.visible, str(dial.get_global_rect()))
	await _shot("dien-thoai")
	_m.phone.toggle()
	await _wait(0.6)
	_ok("Cất điện thoại thì về góc", area.end.x - dial.get_global_rect().end.x < 30.0)
	v.release()
	await _wait(0.1)
	_ok("Xuống xe thì ẩn", not dial.visible)
	if _out != "":
		var sheet := CanvasLayer.new()
		sheet.layer = 90
		root.add_child(sheet)
		var back := ColorRect.new()
		back.size = area.size
		back.color = Color("7d8f86")
		sheet.add_child(back)
		var n := 0
		for q: Array in [[140.0, 0.0], [140.0, 128.0], [140.0, 140.0], [90.0, 47.0], [105.0, 88.0], [120.0, 101.0], [30.0, 27.0], [140.0, 14.0, true]]:
			var f := Fake.new(q[0], q[1], q.size() > 2)
			f.position = Vector2(30 + (n % 4) * 390, 40 + (n / 4) * 420)
			sheet.add_child(f)
			f.resize_to(2.0)
			n += 1
		await _shot("cac-thang")
	print("Xong, %d lỗi" % _bad)
	quit(1 if _bad else 0)
