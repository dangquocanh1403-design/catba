extends SceneTree
## Xem động tác lên xe, ngồi lái, xuống xe trên sân trống (không nạp bản đồ).
## Chạy: xvfb-run godot --path . --resolution 960x600 --fixed-fps 60 -s res://tests/view_ride.gd -- --out=/tmp/ngoi [--only=xe_so] [--side=phai]
var _out := "/tmp/ngoi"
var _kinds := Vehicle.KINDS.keys()
var _cam: Camera3D


func _initialize() -> void:
	var side := 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_kinds = [a.substr(7)]
		elif a == "--side=phai":
			side = -1.0
	DirAccess.make_dir_recursive_absolute(_out)
	Keys.setup({})
	RenderingServer.render_loop_enabled = false
	load("res://tests/view_vehicles.gd").yard(root)
	var floor_ := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(200, 1, 200)
	col.position.y = -0.5
	floor_.add_child(col)
	root.add_child(floor_)
	_cam = Camera3D.new()
	_cam.fov = 38.0
	root.add_child(_cam)
	_run(side)


func _shot(name_: String, v: Vehicle, from: Vector3, at: Vector3) -> void:
	_cam.make_current()
	_cam.look_at_from_position(v.to_global(from), v.to_global(at))
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.9)
	RenderingServer.render_loop_enabled = false


func _run(side: float) -> void:
	var p := Player.new()
	root.add_child(p)
	await process_frame
	var x := 0.0
	for k: String in _kinds:
		var v := Vehicle.new()
		root.add_child(v)
		v.launch(k, "vang" if k == "xe_dien" else Color("2f6fb0") if k == "xe_so" else Color("e8e8e4"), Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		x += 12.0
		var bike: bool = v.spec.bike
		p.global_position = v.to_global(Vector3(-2.6 * side, 0.02, 1.2))
		await physics_frame
		await physics_frame
		v.board(p)
		var far := Vector3(-3.4, 1.7, -2.6) if bike else Vector3(-5.2, 2.0, -3.6)
		var eye := Vector3(0, 0.75, 0) if bike else Vector3(-0.4, 0.8, -0.2 if k != "xe_dien" else -1.0)
		var marks := [0.12, 0.3, 0.45, 0.6, 0.8]
		var n := 0
		while v.state != Vehicle.DRIVING:
			await physics_frame
			if v.state == Vehicle.ENTERING and n < marks.size() and v._u >= marks[n]:
				await _shot("%s_%d" % [k, n], v, far, eye)
				n += 1
		p.gear.finish()
		for i in 30:
			await physics_frame
		await _shot(k + "_5", v, Vector3(-3.6, 1.2, 0.1) if bike else Vector3(-3.2, 1.4, -1.6 if k != "xe_dien" else -2.6), eye + Vector3(0, 0.25, 0))
		Input.action_press("move_forward")
		Input.action_press("move_right")
		for i in 100:
			await physics_frame
		await _shot(k + "_6", v, Vector3(2.4, 1.3, -3.4) if bike else Vector3(-1.4, 1.5, -5.4), eye + Vector3(0, 0.15, 0))
		await _shot(k + "_7", v, Vector3(0.8, 2.2, 3.4) if bike else Vector3(-3.5, 2.6, 4.6), eye)
		Input.action_release("move_forward")
		Input.action_release("move_right")
		print("%s: %.1f m/s, dấu %s" % [k, v.speed, v.global_position])
		v.leave()
		var t := 0
		while p.riding and t < 900:
			await physics_frame
			t += 1
			if v.state == Vehicle.LEAVING and v._u > 0.45 and n < 9:
				n = 9
				await _shot(k + "_8", v, far, eye)
		print("  xuống sau %.1f giây, người ở %s" % [t / 60.0, v.to_local(p.global_position)])
	quit()
