extends SceneTree
## Xem nhanh các mẫu xe trên sân trống, không dựng bản đồ.
## Chạy: godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/view_vehicles.gd -- --out=thư_mục [--only=xe_dien]
var _cam: Camera3D
var _out := "."
var _only := ""


static func yard(root_: Node) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = sky
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root_.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 150, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	root_.add_child(sun)
	var floor_ := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(400, 1, 400)
	col.position.y = -0.5
	floor_.add_child(col)
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	mi.mesh.size = Vector2(400, 400)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.36, 0.36)
	m.roughness = 0.9
	mi.material_override = m
	floor_.add_child(mi)
	root_.add_child(floor_)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	RenderingServer.render_loop_enabled = false
	yard(root)
	_cam = Camera3D.new()
	_cam.fov = 36
	root.add_child(_cam)
	_run()


func _shot(name_: String, from: Vector3, to: Vector3) -> void:
	_cam.look_at_from_position(from, to)
	_cam.current = true
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.9)
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	var looks := {"xe_dien": ["vang", 3.4], "oto_gam_cao": [Color("e8e8e4"), 3.0], "oto_bon_cua": [Color("c9ccd0"), 3.1], "xe_tay_ga": [Color("d9dde0"), 1.35], "xe_so": [Color("1f4fa3"), 1.35],
		"oto_nho": [Color("e3c21c"), 2.7], "oto_taxi": [Color("19b5b0"), 3.0], "oto_ban_tai": [Color("d06a1a"), 3.5], "xe_16_cho": [Color("dfe2e4"), 4.0], "xe_khach": [Color("d5201c"), 7.0], "xe_tai": [Color("e9eae8"), 3.9],
		"xe_con_tay": [Color("1c56b8"), 1.35], "xe_cao_cao": [Color("d02320"), 1.45], "xe_ga_co": [Color("8fc3b4"), 1.35], "xe_ga_lon": [Color("3b4046"), 1.5],
		"xe_dap": [Color("7fb8c9"), 1.3], "xe_dap_dia_hinh": [Color("c81f1a"), 1.3]}
	for k: String in looks:
		if _only != "" and k != _only:
			continue
		var n := VehicleModels.make(k, looks[k][0])
		root.add_child(n)
		var s: float = looks[k][1]
		var c := Vector3(0, 0.30 * s, 0)
		await _shot(k + "_1", Vector3(-1.15, 0.62, -1.75) * s, c)
		await _shot(k + "_2", Vector3(1.35, 0.72, 1.6) * s, c)
		await _shot(k + "_3", Vector3(-2.1, 0.35, 0.0) * s, c)
		await _shot(k + "_4", Vector3(0.05, 0.40, -2.1) * s, c)
		n.queue_free()
		await process_frame
	quit()
