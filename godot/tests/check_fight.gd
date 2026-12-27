extends SceneTree
## Thử đánh nhau trên sân trống, không nạp bản đồ. Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_fight.gd [-- --out=thư mục (chụp hình, cần xvfb-run)]
var _p: Player
var _c: Crowd
var _stage: Node3D
var _cam: Camera3D
var _bad := 0
var _out := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			RenderingServer.render_loop_enabled = false
	_run()


func _ok(what: String, good: bool, note := "") -> void:
	_bad += 0 if good else 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _wait(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame


func _shot(n: String, from := Vector3(3.0, 1.5, -0.6)) -> void:
	if _out == "":
		return
	_cam.look_at_from_position(_p.global_position + from, _p.global_position + Vector3(0, 0.95, -0.5))
	_cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, n], 0.92)


## people: [[kiểu, vị trí]]
func _fresh(people: Array) -> void:
	if _stage:
		_stage.free()
	_stage = Node3D.new()
	root.add_child(_stage)
	load("res://tests/view_vehicles.gd").yard(_stage)
	_p = Player.new()
	_p.sea_level = -50.0
	_p.vitals = Vitals.new()
	_stage.add_child(_p.vitals)
	_stage.add_child(_p)
	_p.vitals._grace = 0.0
	for e: Array in people:
		Crowd.add(e[0], PackedVector3Array([e[1]]), PI, false, Color("b23a3a"))
	_c = Crowd.new()
	_c.player = _p
	_stage.add_child(_c)
	_c.build()
	var f := Fight.new(_p)
	f.crowd = _c
	_stage.add_child(f)
	_cam = Camera3D.new()
	_cam.fov = 40
	_stage.add_child(_cam)
	_p.global_position = Vector3(0, 0.05, 0)
	await _wait(0.5)


func _run() -> void:
	Keys.setup({})
	seed(4)
	await process_frame
	# liên hoàn vào một người tới lúc ngất
	await _fresh([["nam_tre", Vector3(0, 0, -1.6)], ["hs_nam", Vector3(3, 0, -4)], ["nu_vay", Vector3(-3, 0, -3)]])
	_p.fight.punch()
	await _wait(0.17)
	await _shot("dam_trai")
	_ok("Người bị nhắm tách khỏi đám đông", _c.brawlers.size() >= 1)
	var foe := _c.brawlers[0]
	foe.set_meta("ai", 1)
	await _wait(0.1)
	_ok("Cú đấm trúng, đối thủ đau", foe.health < 100.0 and foe.health > 80.0, "máu %.0f" % foe.health)
	await _wait(0.2)
	var kids := _c.brawlers.filter(func(b: Brawler) -> bool: return b.child)
	_ok("Người chung quanh bỏ chạy", _c.brawlers.size() == 3 and kids.size() == 1 and kids[0].mood == Brawler.FLEE)
	var hits := 0
	while foe.health > 0.0 and hits < 40:
		if foe.standing():
			_p.global_position = foe.global_position + Vector3(0, 0, 1.0)
			_p._body.rotation.y = 0.0
			_p.fight.punch()
			hits += 1
		await _wait(0.2)
		if hits == 3:
			await _shot("lien_hoan")
	await _wait(1.6)
	await _shot("nga")
	_ok("Đánh đủ thì ngất, nằm dưới đất", foe.mood == Brawler.DOWN and foe._doll.limp and foe.global_position.y > -0.2 and foe.global_position.y < 0.3, "%d lần bấm" % hits)
	_ok("Trẻ em, học sinh không bị đánh", kids.is_empty() or not is_instance_valid(kids[0]) or kids[0].health == 100.0)
	_p.global_position = Vector3(0, 0.05, 40)
	await _wait(18.0)
	_ok("Ngất xong thì tỉnh dậy, về đám đông", not is_instance_valid(foe) or foe.mood != Brawler.DOWN)
	# đối thủ đánh trả
	await _fresh([["nam_so_mi", Vector3(0, 0, -1.5)]])
	_c.wake(Vector3(0, 0, -1.5), 1.0)
	foe = _c.brawlers[0]
	foe.mood = Brawler.FIGHT
	var fell := false
	for i in 480:
		await physics_frame
		fell = fell or _p.fallen()
		if _out != "" and foe._strike > 0.0 and foe._strike < 0.03 and not has_meta("xong"):
			set_meta("xong", 1)
			await _shot("danh_tra", Vector3(-3.0, 1.5, -0.6))
	var lost := 100.0 - _p.vitals.health
	_ok("Người gan dạ đánh trả, mình mất máu nhưng không ngã", lost > 8.0 and lost < 60.0 and not fell, "mất %.0f máu trong 8 giây" % lost)
	# thủ thế
	_p.vitals.health = 100.0
	_p.fight.heat = 5.0
	Input.action_press("do_don")
	await _wait(0.4)
	await _shot("thu_the")
	await _wait(7.6)
	_ok("Giữ chuột phải thì đỡ được gần hết", _p.vitals.health > 100.0 - lost * 0.4 and _p.fight.guarding, "mất %.1f" % (100.0 - _p.vitals.health))
	Input.action_press("nhay")
	await _wait(0.1)
	Input.action_release("nhay")
	_ok("Space lúc thủ thế: né, không nhảy", _p.fight._dodge > 0.0 and _p.is_on_floor())
	await _wait(0.4)
	Input.action_release("do_don")
	_p.global_position = foe.global_position + Vector3(0, 0, 1.0)
	_p._body.rotation.y = 0.0
	var before := foe.health
	_p.fight.punch()
	await _wait(0.3)
	_ok("Né xong đấm là phản đòn mạnh", before - foe.health > 20.0, "mất %.0f" % (before - foe.health))
	# đá hất ngã
	await _fresh([["co_cho", Vector3(0, 0, -1.4)]])
	Input.action_press("danh")
	_p.fight._held = 0.0
	await _wait(0.56)
	Input.action_release("danh")
	await _shot("da")
	await _wait(0.1)
	_ok("Giữ chuột trái: đá, hất ngã", _c.brawlers.size() == 1 and _c.brawlers[0]._doll.falling)
	# không có ai: đấm gió rồi đi lại bình thường
	await _fresh([])
	_p.fight.punch()
	await _wait(1.0)
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_ok("Đấm gió xong vẫn đi được", _p.global_position.z < -2.0, "z %.1f" % _p.global_position.z)
	print("%d lỗi" % _bad)
	quit(_bad)
