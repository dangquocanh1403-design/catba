extends SceneTree
## Thử chỉ đường: mạng đường có liền không, tìm đường giữa mọi địa danh, ra đảo bằng thuyền, và cho nhân vật đi thật theo vệt đường.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_guide.gd [-- --part=duong|chay|bang --pics=thư_mục] (bỏ --part thì thử hết; có --pics thì bỏ --headless, thêm --resolution 1600x900)

var _main: Node
var _bad := 0
var _dir := ""
var _part := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pics="):
			_dir = a.get_slice("=", 1)
		elif a.begins_with("--part="):
			_part = a.get_slice("=", 1)
	root.disable_3d = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _ok(what: String, pass_: bool, note := "") -> void:
	print("%s  %s  %s" % ["ĐẠT " if pass_ else "HỎNG", what, note])
	if not pass_:
		_bad += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _place(id: String) -> Vector2:
	for l: Dictionary in _main.locations:
		if l.get("id", "") == id:
			return Vector2(l.game[0], -float(l.game[1]))
	return Vector2.INF


func _shot(file: String) -> void:
	if _dir == "":
		return
	RenderingServer.render_loop_enabled = true # chỉ dựng hình lúc chụp; phải chạy với --fixed-fps
	await _frames(5)
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, file])
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	await _frames(5)
	RenderingServer.render_loop_enabled = false
	var g: Guide = _main.guide
	var sizes := g.nav.groups().values()
	sizes.sort()
	sizes.reverse()
	print("Mảng đường lớn nhất: ", sizes.slice(0, 12))
	var boats: Array = _main._free_boats()
	var p: Player = _main.player
	if _part in ["", "duong"]:
		_routes(g, p, boats)
	if _part in ["", "chay"]:
		await _walk(g, p, boats)
	if _part in ["", "bang"]:
		await _panels(g, p, boats)
	print("KẾT QUẢ: %d hỏng" % _bad)
	quit(1 if _bad else 0)


func _routes(g: Guide, _p: Player, boats: Array) -> void:
	var nav := g.nav
	var town := _place("cho-cat-ba")
	var worst := 0
	for l: Dictionary in _main.locations:
		var to := nav.foot(Vector2(l.game[0], -float(l.game[1])))
		var t := Time.get_ticks_usec()
		var w := nav.route(town, to, false, boats)
		var ms := (Time.get_ticks_usec() - t) / 1000
		worst = maxi(worst, ms)
		var straight := town.distance_to(to)
		var total: float = 0.0 if w.is_empty() else w.land_m + w.sea_m
		_ok("Chợ -> %s" % l.name, not w.is_empty() and total < straight * 4.0 + 600.0, "" if w.is_empty() else "%.0f m bộ, %.0f m thuyền, chim bay %.0f m, %d ngã rẽ, %d ms" % [w.land_m, w.sea_m, straight, w.turns.size(), ms])
	print("Lâu nhất %d ms" % worst)


func _walk(g: Guide, p: Player, _boats: Array) -> void:
	# Đi thật theo đường: nhân vật chạy theo vệt hồng từ chợ tới bệnh viện.
	_main.teleport("cho-cat-ba")
	await _frames(120)
	for id: String in ["benh-vien-cat-ba", "xanh-square"]:
		var said := {}
		_main.hud.big.marked.emit(_place(id), "Bệnh viện Đa khoa Cát Bà" if id == "benh-vien-cat-ba" else "Quảng trường Xanh Island")
		var plan: float = g.left
		var time := 0.0
		var ran := 0.0
		var before := p.global_position
		var got := [false]
		var done := func(_t: String) -> void: got[0] = true
		g.arrived.connect(done)
		Input.action_press("move_forward")
		while not got[0] and time < plan / 4.2 * 2.0 + 20.0:
			await physics_frame
			time += 1.0 / 60.0
			ran += before.distance_to(p.global_position)
			before = p.global_position
			said[g.tip.get_slice(" sau", 0)] = true
			if g.way.is_empty() or g.goal == Vector2.INF:
				continue
			var here := Vector2(p.global_position.x, p.global_position.z)
			var aim := g.goal
			var pts: PackedVector2Array = g.way.points
			for i in range(g._at + 1, pts.size()):
				if g._dist[i] > g._done + 3.0:
					aim = pts[i]
					break
			p.yaw = atan2(-(aim - here).x, -(aim - here).y)
			if int(time * 60.0) == 900 and id == "benh-vien-cat-ba":
				Input.action_release("move_forward")
				await _shot("dan-duong")
				Input.action_press("move_forward")
		Input.action_release("move_forward")
		g.arrived.disconnect(done)
		if not got[0]:
			for c: TrafficCar in _main.traffic.cars:
				if c.global_position.distance_to(p.global_position) < 9.0:
					print("   đang bị chắn bởi ", c.name, " ", c.kind)
		_ok("Chạy theo vệt hồng tới %s" % id, got[0], "%.0f m, chạy thật %.0f m, %.0f giây, lời dẫn %s, dừng ở %s, còn cách %.0f m" % [plan, ran, time, said.keys(), p.global_position, Vector2(p.global_position.x, p.global_position.z).distance_to(_place(id))])
		g.clear()


func _panels(g: Guide, p: Player, boats: Array) -> void:
	# Lạc đường thì tính lại.
	g.set_goal(_place("cai-beo"), "Bến Bèo", _main._stand_point(), false, boats)
	_main.teleport("san-van-dong")
	await _frames(200)
	_ok("Sang chỗ khác thì tính lại đường", not g.way.is_empty() and (g.way.points[0] as Vector2).distance_to(_place("san-van-dong")) < 40.0)
	# Bản đồ lớn: phím, chuột.
	await _click_test(g)
	# Lên thuyền ra Đảo Khỉ.
	_main.hud.close_modal()
	g.set_goal(Vector2(3203, -226), "Đảo Khỉ", _main._stand_point(), false, boats)
	_ok("Ra Đảo Khỉ: đi bộ rồi đi thuyền", not g.way.is_empty() and g.way.sea_m > 500.0 and g.way.land_m > 100.0, g.summary())
	_main.ben_beo.boats[0].board(p)
	await _frames(200)
	_ok("Lên thuyền thì dẫn đường thuyền", g.icon == "ahead" and g.tip.begins_with("Lái thuyền"), g.tip)
	await _shot("dan-thuyen")
	_main.toggle_map()
	await _shot("ban-do-thuyen")
	_main.hud.close_modal()
	_main.ben_beo.boats[0].release()


func _mouse(at: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = button
	e.pressed = down
	root.push_input(e, true)


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(2)


func _click_test(g: Guide) -> void:
	g.clear()
	await _tap(KEY_M)
	var big: BigMap = _main.hud.big
	_ok("M mở bản đồ lớn", big.visible and _main.hud.modal == big)
	await _frames(2)
	_ok("Mở bản đồ thì nhân vật không nhận phím", _main.player.busy)
	await _shot("ban-do-lon")
	var spot := big.size * Vector2(0.62, 0.4)
	print("Khung %s, cửa sổ %s, dưới con trỏ %s" % [big.size, root.size, root.gui_get_hovered_control()])
	var ground := big.to_ground(spot)
	_mouse(spot, MOUSE_BUTTON_LEFT, true)
	_mouse(spot, MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	_ok("Bấm trái đánh dấu đúng chỗ", g.goal.distance_to(ground) < 12.0 * big._mpp, "%s" % g.summary())
	await _shot("ban-do-danh-dau")
	_mouse(spot, MOUSE_BUTTON_WHEEL_UP, true)
	_ok("Lăn chuột: chỗ dưới con trỏ đứng yên", big.to_ground(spot).distance_to(ground) < 0.1)
	for i in 14:
		_mouse(spot, MOUSE_BUTTON_WHEEL_DOWN, true)
	await _shot("ban-do-ca-dao")
	_mouse(spot, MOUSE_BUTTON_RIGHT, true)
	_ok("Bấm phải bỏ dấu", g.goal == Vector2.INF)
	await _tap(KEY_ESCAPE)
	_ok("Esc đóng bản đồ", not big.visible and _main.hud.modal == null)
	await _frames(2)
	_ok("Đóng bản đồ thì đi lại được", not _main.player.busy)
	await _tap(KEY_M)
	big._mid += Vector2(500, 300)
	await _tap(KEY_SPACE)
	_ok("Phím cách đưa bản đồ về chỗ đang đứng", big._mid.distance_to(big.self_at) < 1.0)
	await _tap(KEY_M)
	_ok("Bấm M lần nữa thì đóng", not big.visible and _main.hud.modal == null)
	for id: String in ["khu-khe-sau", "to-dan-pho-3"]:
		await _tap(KEY_Y)
		await _frames(3)
		var here: Vector2 = _main._stand_point()
		_ok("Phím Y tới %s" % id, here.distance_to(_place(id)) < 150.0, "%.0f m" % here.distance_to(_place(id)))
