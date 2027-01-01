extends SceneTree
## Thử hàng ghế sau (scripts/back_seat.gd) trên sân trống, không nạp bản đồ: người chơi và NPC lên, ngồi, xuống từng kiểu xe; giữ phím xe; tai nạn.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_back_seat.gd [-- --only=oto_taxi]
## Chụp ảnh: xvfb-run godot --path . --resolution 960x600 --fixed-fps 60 -s res://tests/check_back_seat.gd -- --out=/tmp/ghe
var _out := ""
var _only := ""
var _bad := 0
var _cam: Camera3D
var _crowd: Crowd
var _p: Player
var _left: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
	Keys.setup({})
	load("res://tests/view_vehicles.gd").yard(root)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
		RenderingServer.render_loop_enabled = false
		_cam = Camera3D.new()
		_cam.fov = 38.0
		root.add_child(_cam)
	_run()


func _ok(what: String, good: bool, note := "") -> void:
	if not good:
		_bad += 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _shot(name_: String, v: Vehicle, from: Vector3, at: Vector3) -> void:
	if _out == "":
		return
	_cam.make_current()
	_cam.look_at_from_position(v.to_global(from), v.to_global(at))
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.9)
	RenderingServer.render_loop_enabled = false


func _until(f: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		await physics_frame
		if f.call():
			return true
	return false


func _npc(kind: String, at: Vector3, i: int) -> Brawler:
	var b := Brawler.new()
	_crowd.add_child(b)
	b.setup(_crowd, {"kind": kind, "color": Crowd.SHIRTS[i % 9], "scale": 1.0, "yaw": 0.0, "pos": at, "phase": 0.0, "pace": 1.0, "solo": true}, _p)
	b.set_physics_process(false)
	b.global_position = at
	return b


func _run() -> void:
	await process_frame
	_crowd = Crowd.new()
	_crowd._info = JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))
	_crowd.set_process(false)
	_crowd.set_physics_process(false)
	root.add_child(_crowd)
	_p = Player.new()
	root.add_child(_p)
	await process_frame
	var x := -150.0
	for k: String in Vehicle.KINDS:
		if BackSeat.places(k).is_empty() or _only != "" and k != _only:
			continue
		x += 14.0
		var v := Vehicle.new()
		root.add_child(v)
		v.launch(k, "vang" if k == "xe_dien" else Color("35689f"), Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		v.guest_left.connect(func(b: Node3D) -> void: _left.append(b))
		var bike: bool = v.spec.bike
		var side := Vector3(-3.3, 1.5, -1.8) if bike else Vector3(5.0, 1.9, -2.4)
		var eye := Vector3(0, 0.8, 0.3) if bike else Vector3(0.3, 0.9, 0.5)
		# NPC
		var n := _npc(["nam_tre", "nu_tre", "nam_so_mi"][int((x + 150.0) / 14.0) % 3], v.to_global(Vector3(2.4, 0, 2.6)), int((x + 150.0) / 14.0))
		await physics_frame
		await physics_frame
		_ok(k + ": NPC lên", v.seat_npc(n))
		await _until(func() -> bool: return v.guests[0].phase == BackSeat.ENTERING and v.guests[0]._u > 0.42, 8.0)
		await _shot(k + "_1", v, side, eye)
		_ok(k + ": NPC ngồi yên", await _until(func() -> bool: return v.npc_seated(n), 4.0), "còn %d ghế" % v.free_seats())
		# người chơi giữ ghế lái hoặc ghế sau còn lại
		_p.global_position = v.to_global(Vector3(-2.4, 0.02, 1.0))
		await physics_frame
		v.board(_p)
		await _until(func() -> bool: return v.state == Vehicle.DRIVING, 6.0)
		_p.gear.finish()
		await _shot(k + "_2", v, Vector3(2.7, 1.45, 0.35) if bike else Vector3(3.3, 1.35, -0.1), eye + Vector3(0, 0.25, 0))
		Input.action_press("move_forward")
		await _until(func() -> bool: return v.speed > 6.0, 8.0)
		Input.action_release("move_forward")
		var local := v._shell.global_transform.affine_inverse() * n.global_position
		_ok(k + ": NPC đi theo xe", Vector2(local.x - v.guests[0]._hips.x, local.z - v.guests[0]._hips.z).length() < 0.05, "%.1f m/s" % v.speed)
		v.let_off(n)
		v.leave()
		_ok(k + ": NPC xuống", await _until(func() -> bool: return n in _left, 9.0) and v.gap(n.global_position) > 0.1 and absf(n.global_position.y) < 0.2, "cách thân xe %.2f m" % v.gap(n.global_position))
		await _until(func() -> bool: return _p.riding == null, 6.0)
		# người chơi ngồi sau
		_p.global_position = v.to_global(Vector3(-2.4, 0.02, 1.4))
		await physics_frame
		var g := v.take_guest(_p)
		await _until(func() -> bool: return g._u > 0.42, 8.0)
		await _shot(k + "_3", v, side * Vector3(1 if bike else -1, 1, 1), eye)
		_ok(k + ": người chơi ngồi sau", await _until(func() -> bool: return g.seated(), 6.0) and _p.riding == g and _p.gear != null == bike or not bike)
		for i in 30:
			await physics_frame
		await _shot(k + "_4", v, Vector3(-2.7, 1.45, 0.35) if bike else Vector3(-3.3, 1.35, -0.1), eye + Vector3(-0.3, 0.25, 0))
		g.leave()
		_ok(k + ": người chơi xuống", await _until(func() -> bool: return _p.riding == null, 6.0) and v.gap(_p.global_position) > 0.1 and v.guests.is_empty() and not _p.fallen())
		_p.cam_distance = 6.0
		n.queue_free()
	if _only == "" or _only == "khac":
		await _extra(x + 30.0)
	print("%d lỗi" % _bad)
	quit(1 if _bad > 0 else 0)


func _extra(x: float) -> void:
	# Giữ phím xe thì vào ghế sau, bấm nhanh thì vào ghế lái.
	var f := Fleet.new()
	f.player = _p
	root.add_child(f)
	f.set_process(false)
	for held: bool in [true, false]:
		x += 10.0
		var v := Vehicle.new()
		root.add_child(v)
		v.launch("oto_taxi", Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		f.cars = [v]
		_p.global_position = Vector3(x - 1.6, 0.02, 1.0)
		await physics_frame
		await physics_frame
		_ok("lời nhắc", f.prompt().contains("NGỒI GHẾ SAU"), f.prompt())
		Input.action_press("xe")
		f.toggle()
		for i in 40:
			await physics_frame
			f._hold(1.0 / 60.0)
			if not held and i == 5:
				Input.action_release("xe")
		Input.action_release("xe")
		_ok("giữ phím: ghế sau" if held else "bấm nhanh: ghế lái", _p.riding is BackSeat == held and (_p.riding is Vehicle) != held)
		_p.riding.release()
	# Hết ghế, gỡ ngay, xe máy đâm thì khách văng.
	var m := Vehicle.new()
	root.add_child(m)
	m.launch("xe_so", Color.RED, Transform3D(Basis.IDENTITY, Vector3(x + 12.0, 0, 0)))
	var a := _npc("nam_tre", Vector3(x + 13.0, 0, 0), 1)
	var b := _npc("nu_tre", Vector3(x + 14.0, 0, 0), 2)
	await physics_frame
	_ok("xe máy chở một khách", m.seat_npc(a, false) and not m.seat_npc(b) and m.npc_seated(a))
	await physics_frame
	await process_frame
	var spot := m.unseat_npc(a)
	_ok("gỡ ngay", m.guests.is_empty() and m.gap(spot) > 0.05 and spot.distance_to(a.global_position) < 0.01, "%s %.2f %s" % [spot, m.gap(spot), m.global_position])
	m.seat_npc(a, false)
	await process_frame
	m.crash(14.0, m.global_position + Vector3(0, 0.6, -0.9), Vector3.BACK)
	_ok("đâm mạnh: khách văng", m.guests.is_empty() and a.mood == Brawler.DOWN)
	m.seat_npc(b, false)
	b.free() # bên gọi xóa khách mà quên gỡ
	await process_frame
	await process_frame
	_ok("khách bị xóa thì ghế trống lại", m.guests.is_empty() and m.free_seats() == 1)
