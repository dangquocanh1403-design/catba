extends SceneTree
## Xem động tác đội mũ bảo hiểm, thắt dây an toàn trên sân trống (không nạp bản đồ).
## Chạy: xvfb-run godot --path . --resolution 960x720 --fixed-fps 60 -s res://tests/view_safety.gd -- --out=/tmp/antoan [--only=xe_so,oto_bon_cua] [--marks=0.1,0.3,0.5]
var _out := "/tmp/antoan"
var _kinds: Array = ["xe_so", "oto_bon_cua", "xe_dien"]
var _marks: Array = [0.0, 0.15, 0.32, 0.48, 0.64, 0.84, 1.0]
var _cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_kinds = Array(a.substr(7).split(","))
		elif a.begins_with("--marks="):
			_marks = Array(a.substr(8).split(",")).map(func(t: String) -> float: return float(t))
	DirAccess.make_dir_recursive_absolute(_out)
	Keys.setup({})
	RenderingServer.render_loop_enabled = false
	load("res://tests/view_vehicles.gd").yard(root)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.near = 0.02
	root.add_child(_cam)
	_run()


func _shot(name_: String, v: Vehicle, from: Vector3, at: Vector3) -> void:
	_cam.make_current()
	_cam.look_at_from_position(v._shell.to_global(from), v._shell.to_global(at))
	RenderingServer.render_loop_enabled = true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.92)
	RenderingServer.render_loop_enabled = false


func _run() -> void:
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
		if bike:
			v.keep_hat(Rider.HELMETS[2])
		p.global_position = v.to_global(Vector3(-2.2, 0.02, 1.0))
		await physics_frame
		await physics_frame
		if bike:
			await _shot(k + "_dau", v, Vector3(1.6, 1.7, -2.0), Vector3(0.1, 1.05, -0.3))
		v.board(p)
		while v.state != Vehicle.DRIVING:
			await physics_frame
		p.cam_distance = 6.0
		var h: Vector3 = v.spec.hips
		if not bike: # bỏ kính, cửa, nóc cho dễ nhìn dây
			for mi: MeshInstance3D in v._shell.find_children("*", "MeshInstance3D", true, false):
				for i in mi.mesh.get_surface_count():
					if mi.mesh.surface_get_material(i).resource_name == "kinh":
						mi.set_surface_override_material(i, VehicleModels.char_coal(true))
		var at := h + (Vector3(0, 0.50, -0.1) if bike else Vector3(0, 0.33, 0))
		for i in 20:
			await physics_frame
		for m: float in _marks:
			if m > 0.0:
				p.gear.start(true)
			for t in 400:
				if p.gear._u >= m:
					break
				await physics_frame
			if m >= 1.0:
				for t in 20:
					await physics_frame
			await _shot("%s_%03d" % [k, int(m * 100)], v, h + (Vector3(1.0, 0.95, -2.3) if bike else Vector3(0.75, 0.75, -1.35)), at)
		await _shot(k + "_sau", v, h + (Vector3(-1.1, 1.0, 1.6) if bike else Vector3(-1.5, 0.75, -0.5)), at)
		await _shot(k + "_tren", v, h + Vector3(0.1, 1.05, -0.75), h + Vector3(0, 0.15, -0.05))
		if bike:
			await _shot(k + "_mat", v, h + Vector3(0.35, 0.80, -1.35), h + Vector3(0, 0.72, -0.1))
			await _shot(k + "_ngang", v, h + Vector3(-1.15, 0.70, -0.35), h + Vector3(0, 0.70, -0.1))
		v.release()
		await physics_frame
	quit()
