extends SceneTree
## Chụp từng xe đang đậu trên bản đồ thật để soát vị trí (đồ trang trí không có khối va chạm thì phép thử không thấy).
## Chạy: xvfb-run godot --path . --resolution 800x450 --fixed-fps 60 -s res://tests/view_fleet.gd -- --new-bag --no-hud --no-animals --out=/tmp/bai [--from=0 --to=12 | --only=4,8] [--hour=10]
## Tắt vẽ giữa các ảnh (render_loop_enabled) cần chạy cùng --fixed-fps.
var _out := "/tmp/bai"
var _a := 0
var _b := 999
var _only := PackedStringArray()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7).split(",")
		elif a.begins_with("--from="):
			_a = int(a.substr(7))
		elif a.begins_with("--to="):
			_b = int(a.substr(5))
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run(m)


func _run(m: Node) -> void:
	print("dựng xong ", Time.get_ticks_msec())
	for i in 5:
		await physics_frame
	print("chạy ", Time.get_ticks_msec())
	m.quality_level = 0
	m._apply_quality()
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 1500.0
	root.add_child(cam)
	var list: Array = Fleet.read()
	for i in range(_a, mini(_b, list.size())):
		if not _only.is_empty() and not str(i) in _only:
			continue
		var v: Vehicle = m.fleet.cars[i]
		var p: Player = m.player
		p.global_position = v.to_global(Vector3(-4.5, 1.0, 4.0))
		p.velocity = Vector3.ZERO
		for k in 45:
			await physics_frame
		print("tới xe %d " % i, Time.get_ticks_msec())
		p.visible = false
		var l: float = v.spec.half.z
		cam.look_at_from_position(v.to_global(Vector3(-4.0 - l, 3.4, -3.0 - l * 1.2)), v.to_global(Vector3(0, 0.6, 0)))
		cam.make_current()
		await process_frame
		RenderingServer.render_loop_enabled = true
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		root.get_texture().get_image().save_jpg("%s/%02d_%s_%s.jpg" % [_out, i, list[i][5], list[i][0]], 0.85)
		print("xong %d " % i, Time.get_ticks_msec())
		p.camera.make_current()
	quit()
