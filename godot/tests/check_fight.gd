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
	await _knees()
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
	await _wait(0.62)
	Input.action_release("danh")
	await _shot("da")
	await _wait(0.1)
	_ok("Giữ chuột trái: đá, hất ngã", _c.brawlers.size() == 1 and _c.brawlers[0]._doll.falling)
	# đi ngang, lùi, đứng sát: mỗi kiểu một đòn, đòn nào cũng trúng ở đúng tầm
	var want := {"moc_trai": [Vector3.RIGHT, 0.8, false], "moc_len": [Vector3.BACK, 0.8, false], "da_vong": [Vector3.RIGHT, 1.3, true], "da_thap": [Vector3.BACK, 1.3, true], "len_goi": [Vector3.ZERO, 0.75, true], "da": [Vector3.FORWARD, 1.6, true]}
	for n: String in want:
		await _fresh([["co_cho", Vector3(0, 0, -float(want[n][1]))]])
		_p.fight._want = want[n][0]
		if want[n][2]:
			_p.fight.kick()
		else:
			_p.fight.punch()
		var got := _p.fight._move
		await _wait(float(Fight.MOVES[n][1]) + 0.04)
		await _shot("don_" + n)
		await _wait(0.08)
		_ok("Đòn " + n, got == n and _c.brawlers.size() == 1 and _c.brawlers[0].health < 90.0 and _c.brawlers[0]._doll.falling == (n in ["da", "da_vong"]), "%s, máu %.0f" % [got, _c.brawlers[0].health if _c.brawlers.size() else -1.0])
	# công an ở gần chạy tới can thiệp, bác sĩ thì bỏ chạy
	await _fresh([["co_cho", Vector3(0, 0, -1.0)], ["ca_nam", Vector3(4, 0, -14)], ["bs_nu", Vector3(-4, 0, -4)]])
	_p.fight.punch()
	await _wait(0.5)
	var cop: Brawler = null
	var doc: Brawler = null
	for b in _c.brawlers:
		if b.who.kind == "ca_nam":
			cop = b
		elif b.who.kind == "bs_nu":
			doc = b
	_ok("Công an thấy đánh nhau thì can thiệp, bác sĩ tránh xa", cop != null and cop.mood == Brawler.FIGHT and doc != null and doc.mood == Brawler.FLEE)
	await _wait(3.0)
	await _shot("cong_an_can_thiep")
	_ok("Công an chạy tới sát nơi", cop != null and is_instance_valid(cop) and cop.global_position.distance_to(_p.global_position) < 3.0)
	# vừa đấm vừa đi: tới, lùi, ngang; chân phải bước, tay vẫn đấm
	for e: Array in [["move_forward", Vector3.FORWARD], ["move_back", Vector3.BACK], ["move_right", Vector3.RIGHT]]:
		var side: bool = e[0] == "move_right" # đi ngang thì thử lúc thủ thế, mặt vẫn nhìn đối thủ
		await _fresh([["co_cho", Vector3(0, 0, -2.4 if side else -30.0)]])
		if side:
			_c.wake(Vector3(0, 0, -2.4), 1.0)
			_c.brawlers[0].mood = Brawler.FIGHT
			_c.brawlers[0]._wait = 99.0
			_p.fight.heat = 5.0
			Input.action_press("do_don")
		Input.action_press(e[0])
		await _wait(0.1)
		var from := _p.global_position
		var sk: Skeleton3D = _p.ragdoll.get_parent()
		var seen_feet := [9.0, 9.0, -9.0] # thấp nhất, hẹp nhất, rộng nhất
		_p.fight._steps.modification_processed.connect(func() -> void:
			var l := sk.get_bone_global_pose(sk.find_bone("foot_l")).origin
			var r := sk.get_bone_global_pose(sk.find_bone("foot_r")).origin
			seen_feet[0] = minf(seen_feet[0], minf(l.y, r.y))
			seen_feet[1] = minf(seen_feet[1], (l - r).length())
			seen_feet[2] = maxf(seen_feet[2], (l - r).length()))
		for i in 72:
			if i % 12 == 0 and not side:
				_p.fight.punch()
			await physics_frame
			await process_frame
			if i in [20, 32, 44]:
				await _shot("%s_%d" % [e[0], i])
		Input.action_release(e[0])
		var kept := _p.fight.guarding if side else _p.fight._striking
		Input.action_release("do_don")
		var gone := (_p.global_position - from).dot(e[1])
		_ok("Vừa đấm vừa đi " + e[0], gone > 1.4 and kept and seen_feet[2] - seen_feet[1] > 0.25 and seen_feet[0] > 0.0, "đi %.1f m, bước %.2f-%.2f, cổ chân thấp nhất %.2f" % [gone, seen_feet[1], seen_feet[2], seen_feet[0]])
	# bấm liên tiếp: các lượt không lặp lại liên hoàn vừa ra
	await _fresh([])
	var same := 0
	var seen := {}
	for i in 12:
		var was := _p.fight._combo
		_p.fight._chain = 0.0
		_p.fight._busy = 0.0
		_p.fight.punch()
		same += 1 if _p.fight._combo == was else 0
		seen[_p.fight._combo] = true
	_ok("Liên hoàn thay đổi", same == 0 and seen.size() >= 4, "%d kiểu" % seen.size())
	await _wait(1.0)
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


## Mọi khung hình của mọi động tác: gối phải gập ra sau và đùi không bị vặn quá mức so với hông.
func _knees() -> void:
	var m: Node3D = load("res://characters/player.glb").instantiate()
	root.add_child(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	var lib: AnimationLibrary = load("res://characters/fight.res")
	ap.add_animation_library("danh", lib)
	var spot := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(b)).origin
	var turn := func(b: String) -> Quaternion:
		var i := sk.find_bone(b)
		return sk.get_bone_global_pose(i).basis.get_rotation_quaternion() * sk.get_bone_global_rest(i).basis.get_rotation_quaternion().inverse()
	var ahead := Vector3(0, 0, signf(sk.get_bone_global_rest(sk.find_bone("ball_l")).origin.z - sk.get_bone_global_rest(sk.find_bone("foot_l")).origin.z))
	var bad := []
	for n: String in lib.get_animation_list():
		var bend := 0.0
		var twist := 0.0
		ap.play("danh/" + n)
		for i in int(lib.get_animation(n).length * 60.0) + 1:
			ap.seek(i / 60.0, true)
			for s: String in ["l", "r"]:
				var thigh: Vector3 = (spot.call("calf_" + s) - spot.call("thigh_" + s)).normalized()
				var shin: Vector3 = (spot.call("foot_" + s) - spot.call("calf_" + s)).normalized()
				var hips: Quaternion = turn.call("pelvis")
				var front := Quaternion(hips * Vector3.DOWN, thigh) * (hips * ahead) # mặt trước của đùi nếu không vặn
				bend = maxf(bend, rad_to_deg(asin(clampf(shin.dot(front), -1.0, 1.0))))
				var real: Vector3 = (turn.call("thigh_" + s) as Quaternion) * ahead
				twist = maxf(twist, rad_to_deg((real - thigh * real.dot(thigh)).angle_to(front)))
		if bend > 12.0 or twist > 80.0:
			bad.append(n)
		print("  gối ", n, ": gập ngược %.0f°, vặn đùi %.0f°" % [maxf(bend, 0.0), twist])
	_ok("Không đòn nào gập gối ngược", bad.is_empty(), str(bad))
	m.free()
