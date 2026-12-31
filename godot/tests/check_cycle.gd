extends SceneTree
## Thử xe đạp và bốc đầu xe máy trên sân trống, không nạp bản đồ (khoảng 10 giây).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_cycle.gd
## Chụp ảnh: xvfb-run godot --path . --resolution 960x640 --fixed-fps 60 -s res://tests/check_cycle.gd -- --out=/tmp/dap [--only=dap|boc]
var _bad := 0
var _only := ""
var _out := ""
var _cam: Camera3D
var _p: Player
var walking := true
var player: Player
var fleet := Garage.new()


class Garage extends RefCounted:
	var cars: Array[Vehicle] = []
	var extra: Array[Vehicle] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
		elif a.begins_with("--out="):
			_out = a.substr(6)
	Keys.setup({})
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
		RenderingServer.render_loop_enabled = false
		load("res://tests/view_vehicles.gd").yard(root)
		_cam = Camera3D.new()
		_cam.fov = 38.0
		root.add_child(_cam)
	_run()


func _ok(what: String, good: bool, note := "") -> void:
	if not good:
		_bad += 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await physics_frame


func _shot(name_: String, v: Vehicle, from: Vector3, at := Vector3(0, 0.85, 0)) -> void:
	if _out == "":
		return
	var yaw := Transform3D(Basis(Vector3.UP, v._yaw()), v.global_position)
	_cam.make_current()
	_cam.look_at_from_position(yaw * from, yaw * at)
	RenderingServer.render_loop_enabled = true
	await process_frame
	_cam.make_current()
	_cam.look_at_from_position(yaw * from, yaw * at)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.92)
	RenderingServer.render_loop_enabled = false


func _free_keys() -> void:
	for a: String in ["move_forward", "move_back", "move_left", "move_right", "nhay", "chay_nhanh", "boc_dau"]:
		Input.action_release(a)


func _board(kind: String, x: float, colour: Color) -> Vehicle:
	var v := Vehicle.new()
	root.add_child(v)
	fleet.cars.append(v)
	v.launch(kind, colour, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
	await physics_frame
	v.settle()
	await _shot(kind + "_dau", v, Vector3(-2.4, 1.1, -0.9), Vector3(0, 0.5, 0))
	_p.global_position = Vector3(x - 1.6, 0.02, 0.8)
	await physics_frame
	v.board(_p)
	var mid := false
	for i in 400:
		await physics_frame
		if v._u > 0.45 and not mid and v.state == Vehicle.ENTERING:
			mid = true
			await _shot(kind + "_len", v, Vector3(-2.9, 1.5, -2.2))
		if v.state == Vehicle.DRIVING:
			break
	return v


func _run() -> void:
	var floor_ := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(400, 1, 4000)
	col.position.y = -0.5
	floor_.add_child(col)
	root.add_child(floor_)
	root.add_child(Smash.new(self))
	_p = Player.new()
	_p.sea_level = -50.0
	_p.vitals = Vitals.new()
	root.add_child(_p.vitals)
	root.add_child(_p)
	player = _p
	await physics_frame
	if _only != "boc":
		await _cycles()
	if _only != "dap":
		await _wheelies()
	print("%d lỗi" % _bad)
	quit(_bad)


var _gap := 0.0


## Đo lúc khung xương vừa tính xong tư thế ngồi xe.
func _measure(v: Vehicle) -> void:
	_gap = maxf(_gap, _sole_gap(v))


## Bàn chân có đè đúng bàn đạp không: khoảng cách từ xương ngón chân tới bàn đạp, xa nhất trong một vòng.
func _sole_gap(v: Vehicle) -> float:
	var sk := v._pose.get_skeleton()
	var worst := 0.0
	for k in 2:
		var toe := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(["ball_r", "ball_l"][k])).origin
		worst = maxf(worst, toe.distance_to(v._shell.global_transform * v._pedal_at(k)))
	return worst


func _cycles() -> void:
	var x := 0.0
	for kind: String in ["xe_dap", "xe_dap_dia_hinh"]:
		_p.vitals.revive()
		var v := await _board(kind, x, Color("7fb8c9") if kind == "xe_dap" else Color("c81f1a"))
		x += 6.0
		_ok("%s: lên xe là đạp được, không cần mũ" % kind, v.state == Vehicle.DRIVING and _p.gear.ready_to_go() and not _p.gear.helmeted())
		await _wait(0.6)
		await _shot(kind + "_dung", v, Vector3(-3.0, 1.2, -1.6))
		Input.action_press("move_forward")
		var from := v._crank
		var turned := 0.0
		var gap := 0.0
		for i in 360:
			await physics_frame
			turned += absf(angle_difference(from, v._crank))
			from = v._crank
			if i == 200:
				_gap = 0.0
				v._pose.get_skeleton().skeleton_updated.connect(_measure.bind(v))
		v._pose.get_skeleton().skeleton_updated.disconnect(_measure.bind(v))
		gap = _gap
		_ok("%s: chân guồng theo vòng, đè trên bàn đạp" % kind, turned > TAU * 4.0 and gap < 0.13, "%.1f vòng trong 6 s, lệch nhiều nhất %.0f cm" % [turned / TAU, gap * 100.0])
		_ok("%s: đạp thường giữ đúng tốc độ" % kind, absf(v.speed * 3.6 - float(v.spec.cruise)) < 2.5, "%.1f km/h" % (v.speed * 3.6))
		for k in 4:
			while absf(angle_difference(v._crank, -PI + k * PI * 0.5 + 0.3)) > 0.12:
				await physics_frame
			await _shot("%s_dap_%d" % [kind, k], v, Vector3(3.3, 1.0, -0.35) if k % 2 == 0 else Vector3(-3.0, 1.3, -1.9))
		var full := _p.vitals.stamina
		Input.action_press("chay_nhanh")
		await _wait(7.0)
		_ok("%s: đạp nước rút nhanh hơn, tốn thể lực" % kind, v.speed * 3.6 > float(v.spec.top) - 2.0 and _p.vitals.stamina < full - 4.0, "%.1f km/h, thể lực %.0f" % [v.speed * 3.6, _p.vitals.stamina])
		await _shot(kind + "_rut", v, Vector3(2.9, 1.3, -1.9))
		Input.action_press("move_right")
		await _wait(0.7)
		await _shot(kind + "_cua", v, Vector3(-1.6, 1.3, -3.2))
		_p.vitals.stamina = 0.0
		_p.vitals.winded = true
		Input.action_release("move_right")
		var fast := v.speed
		await _wait(0.5)
		_ok("%s: kiệt sức thì chỉ còn đạp thường" % kind, not v.straining and v.speed < fast, "%.1f km/h" % (v.speed * 3.6))
		_free_keys()
		await _wait(0.8)
		var still := v._crank
		await _wait(0.5)
		_ok("%s: thôi đạp thì chân đứng yên, xe vẫn trôi" % kind, still == v._crank and v.speed > 2.0, "%.1f km/h" % (v.speed * 3.6))
		_ok("%s: không tốn xăng, không bốc đầu" % kind, v.fuel == 100.0 and v.lift == 0.0 and v.can_run())
		v.leave()
		await _wait(7.0)
		_ok("%s: xuống xe" % kind, _p.riding == null and v.state == Vehicle.PARKED and not v.fallen and _p._body.position.length() < 0.3)
		# Đâm tường nhanh thì ngã, xe không cháy.
		v.damage.hit(30.0, v.global_position + Vector3.FORWARD, Vector3.BACK)
		v.damage.hit(40.0, v.global_position + Vector3.FORWARD, Vector3.BACK)
		v.damage.hit(40.0, v.global_position + Vector3.FORWARD, Vector3.BACK)
		_ok("%s: đâm mấy cũng không cháy nổ" % kind, not v.damage.burning and v.can_run())


func _wheelies() -> void:
	var x := 30.0
	for kind: String in Vehicle.KINDS:
		if not Vehicle.KINDS[kind].bike or Vehicle.KINDS[kind].has("bb"):
			continue
		if _out != "" and kind not in ["xe_so", "xe_con_tay"]:
			continue
		_p.vitals.revive()
		var v := await _board(kind, x, Color("1c56b8") if kind == "xe_con_tay" else Color("b3161b"))
		x += 6.0
		_p.gear.finish()
		Input.action_press("move_forward")
		Input.action_press("boc_dau")
		await _wait(0.3)
		var early := v.lift
		await _wait(3.0)
		var low := INF
		var high := 0.0
		for i in 360:
			await physics_frame
			low = minf(low, v.lift)
			high = maxf(high, v.lift)
		await _shot(kind + "_boc_1", v, Vector3(3.9, 1.1, -0.6), Vector3(0, 1.0, 0))
		await _shot(kind + "_boc_2", v, Vector3(-2.6, 1.0, -3.2), Vector3(0, 1.0, 0))
		var hub := v._shell.global_transform * Vector3(0, v.spec.r, v.spec.axle[1])
		_ok("%s: giữ phím thì bốc đầu và giữ được lâu" % kind, early < 0.05 and low > 0.5 and high < Vehicle.LIFT_WARN and _p.riding == v, "góc %.0f tới %.0f độ, %.0f km/h, %.0f m" % [rad_to_deg(low), rad_to_deg(high), v.speed * 3.6, v._lift_m])
		_ok("%s: bánh sau vẫn chạm đường" % kind, absf(hub.y - v.global_position.y - float(v.spec.r)) < 0.03, "trục sau cao %.3f m" % (hub.y - v.global_position.y))
		var z := v.global_position.x
		Input.action_press("move_right")
		await _wait(0.8)
		Input.action_release("move_right")
		_ok("%s: đang bốc đầu vẫn lái được" % kind, v.global_position.x - z > 0.2 and v.lift > 0.4, "sang phải %.1f m" % (v.global_position.x - z))
		Input.action_release("boc_dau")
		await _wait(1.6)
		_ok("%s: nhả phím thì hạ xuống, xe chạy tiếp" % kind, v.lift == 0.0 and _p.riding == v and v.speed > 5.0 and v.said.begins_with("Bốc đầu"), v.said)
		Input.action_press("boc_dau")
		await _wait(2.0)
		Input.action_press("chay_nhanh")
		var t := 0.0
		var warned := false
		while _p.riding != null and t < 6.0:
			await physics_frame
			t += 1.0 / 60.0
			warned = warned or v.said.begins_with("Sắp lật")
		await _wait(0.25)
		await _shot(kind + "_lat", v, Vector3(5.0, 1.6, -1.5), Vector3(0, 0.8, 0.8))
		_free_keys()
		_ok("%s: ham ga quá thì lật ngửa, có báo trước" % kind, _p.riding == null and warned and t > 1.0, "sau %.1f s" % t)
		for i in 900:
			await physics_frame
			if not _p.fallen() and v.loose == null:
				break
		_ok("%s: người dậy được, xe nằm đó" % kind, not _p.fallen() and v.lift == 0.0 and _p.vitals.health > 50.0 and _p.global_position.y > -0.2, "máu %.0f" % _p.vitals.health)
		await _wait(0.5)
