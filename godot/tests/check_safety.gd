extends SceneTree
## Bài thử mũ bảo hiểm, dây an toàn trên sân trống, không nạp bản đồ (vài giây).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_safety.gd
var _bad := 0
var _p: Player
var _x := -170.0


func _initialize() -> void:
	Keys.setup({})
	load("res://tests/view_vehicles.gd").yard(root)
	_run()


func _ok(what: String, good: bool, more := "") -> void:
	if not good:
		_bad += 1
	print(("  đạt  " if good else "  HỎNG ") + what + ("" if more == "" else "   (" + more + ")"))


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _car(kind: String) -> Vehicle:
	var v := Vehicle.new()
	root.add_child(v)
	_x += 14.0
	v.launch(kind, "vang" if kind == "xe_dien" else Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(_x, 0, 0)))
	if v.spec.bike:
		v.keep_hat(Color.WHITE)
	_p.global_position = v.to_global(Vector3(-1.6 - float(v.spec.half.x), 0.02, 0.4))
	await _wait(0.1)
	return v


func _get_in(v: Vehicle) -> bool:
	v.board(_p)
	return await _until(func() -> bool: return v.state == Vehicle.DRIVING, 9.0)


func _run() -> void:
	_p = Player.new()
	_p.vitals = Vitals.new()
	_p.add_child(_p.vitals)
	root.add_child(_p)
	await _wait(0.2)
	_ok("Phím không trùng", Keys.clash("an_toan", Keys.code("an_toan")) == "" and Keys.clash("den_truong_thcs", Keys.code("den_truong_thcs")) == "")
	for kind: String in Vehicle.KINDS:
		if Vehicle.KINDS[kind].has("bb"): # xe đạp không cần mũ (tests/check_cycle.gd)
			continue
		var v := await _car(kind)
		var bike: bool = v.spec.bike
		var fuel := v.fuel
		var good := await _get_in(v)
		var from := v.global_position
		Input.action_press("move_forward")
		await _wait(1.5)
		_ok(kind + ": chưa %s thì không chạy" % ("đội mũ" if bike else "thắt dây"), good and v.global_position.distance_to(from) < 0.05 and v.fuel == fuel and v.status().contains("rồi mới chạy được"), v.status().replace("\n", " | "))
		_p.gear.press()
		var t := 0.0
		while not _p.gear.ready_to_go() and t < 5.0:
			await physics_frame
			t += 1.0 / 60.0
		await _wait(1.5)
		var hung := v._spare.visible if bike else false
		_ok(kind + ": xong thì chạy", v.speed > 2.0 and t < 2.6 and not hung and (_p.gear.helmeted() if bike else _p.gear.belted()), "mất %.1f giây, %.0f km/h" % [t, v.speed * 3.6])
		_p.gear.press()
		_ok(kind + ": bấm thêm lần nữa vẫn giữ nguyên", _p.gear.ready_to_go())
		Input.action_release("move_forward")
		v.leave()
		var down := await _until(func() -> bool: return _p.riding == null, 14.0)
		await _wait(0.1)
		_ok(kind + ": xuống xe thì tháo ra", down and not _p.gear.helmeted() and not _p.gear._hat.visible and not _p.gear._belt.visible and (not bike or v._spare.visible))
	# Bấm phím xe hai lần khi vừa ngồi, chưa đội mũ: xuống được ngay.
	var v := await _car("xe_so")
	await _get_in(v)
	v.leave()
	_ok("Chưa đội mũ vẫn xuống xe được", await _until(func() -> bool: return _p.riding == null, 4.0))
	# Văng khỏi xe máy: mũ vẫn trên đầu, lên lại chạy luôn; để lâu thì cất.
	await _get_in(v)
	_p.gear.press()
	await _until(func() -> bool: return _p.gear.ready_to_go(), 4.0)
	v.speed = 12.0
	v.throw_rider(Vector3(0, 3, -6))
	await _wait(0.5)
	_ok("Văng khỏi xe: mũ còn trên đầu", _p.gear.worn and _p.gear._hat.visible and not v._spare.visible)
	await _until(func() -> bool: return not _p.fallen(), 12.0)
	await _wait(0.5)
	await _until(func() -> bool: return v.planar().length() < 0.05, 6.0)
	_p.global_position = v.to_global(Vector3(-1.2, 0.1, 0.2))
	await _wait(0.1)
	_ok("Đội sẵn mũ thì lên xe chạy luôn", await _get_in(v) and _p.gear.ready_to_go())
	v.release()
	_ok("Rời xe đột ngột: còn đội", _p.gear.worn)
	var car := await _car("oto_nho")
	await _get_in(car)
	_ok("Sang ô tô: mũ về lại xe máy, phải thắt dây", not _p.gear.helmeted() and v._spare.visible and not _p.gear.ready_to_go())
	_p.gear.press()
	await _until(func() -> bool: return _p.gear.ready_to_go(), 4.0)
	_p.vitals.health = 100.0
	_p.vitals._grace = 0.0
	for i in 20: # trước đây 3 trên 10 cú đâm hơn 130 km/h là văng qua kính
		v._hard = -9.0
		car._hard = -9.0
		car.speed = 38.0
		car.crash(38.0, car.global_position + car.forward() * 1.8, -car.forward())
	_ok("Thắt dây thì không văng qua kính lái", _p.riding == car, "máu còn %.0f" % _p.vitals.health)
	car.release()
	# giá của việc dựng dây mỗi khung hình
	car = await _car("oto_bon_cua")
	await _get_in(car)
	_p.gear.finish()
	await _wait(0.2)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		_p.gear._weave(car._pose.frame)
	print("  dựng dây: %.2f ms mỗi khung" % ((Time.get_ticks_usec() - t0) / 200000.0))
	print("%d lỗi" % _bad)
	quit(1 if _bad else 0)
