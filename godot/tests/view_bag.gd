extends SceneTree
## Xem nhanh balo trên người, nón, đèn pin, ăn uống, quầy phát đồ, bảng balo trên một sân trống (không dựng bản đồ).
## Chạy: godot --path . --resolution 1600x900 --fixed-fps 60 -s res://tests/view_bag.gd -- --out=thư_mục

var _p: Player
var _w: BagWorld
var _h: GameHud
var _cam: Camera3D
var _out := "."


func _initialize() -> void:
	Keys.setup({})
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	RenderingServer.render_loop_enabled = false # chỉ vẽ lúc chụp; cần --fixed-fps, bỏ nếu game dùng GPUParticles
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.66, 0.74)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.9)
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_ := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	var col := CollisionShape3D.new()
	col.shape = box
	col.position.y = -0.5
	floor_.add_child(col)
	var mi := MeshInstance3D.new()
	mi.mesh = PlaneMesh.new()
	mi.mesh.size = Vector2(60, 60)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.43, 0.40)
	mi.material_override = m
	floor_.add_child(mi)
	root.add_child(floor_)
	var v := Vitals.new()
	root.add_child(v)
	_p = Player.new()
	_p.sea_level = -50.0
	_p.vitals = v
	root.add_child(_p)
	_h = GameHud.new(v)
	root.add_child(_h)
	_w = BagWorld.new()
	root.add_child(_w)
	_w.setup(_p, v, null, _h)
	_cam = Camera3D.new()
	_cam.fov = 40
	root.add_child(_cam)
	_run()


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func _shot(name_: String, from: Vector3, to: Vector3) -> void:
	_cam.current = true
	_cam.look_at_from_position(from, to)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name_])
	RenderingServer.render_loop_enabled = false
	print("%s: %d ms" % [name_, Time.get_ticks_msec()])


func _run() -> void:
	await process_frame
	_w.start(false)
	await _wait(30)
	_h.visible = false
	var eye := Vector3(0, 1.1, 0)
	await _shot("lung", Vector3(1.6, 1.7, 2.6), eye)
	_w.bag.worn = "non_la"
	_w.bag._touch()
	await _wait(5)
	await _shot("truoc", Vector3(-1.4, 1.6, -2.6), eye)
	_w.bag.add("mu_vai", 1)
	_w.bag.worn = "mu_vai"
	_w.bag.held = "den_pin"
	_w.bag._touch()
	await _wait(40)
	await _shot("den_pin", Vector3(-1.9, 1.7, -1.8), eye)
	await _shot("den_pin_ngang", Vector3(2.8, 1.4, 0.2), eye)
	_p.vitals.food = 20.0
	_p.vitals.drink = 20.0
	_w.quick("an")
	await _wait(45)
	await _shot("an", Vector3(-1.3, 1.7, -1.7), Vector3(0, 1.35, 0))
	await _wait(150)
	_w.quick("uong")
	await _wait(45)
	await _shot("uong", Vector3(1.4, 1.7, -1.7), Vector3(0, 1.35, 0))
	Input.action_press("move_forward")
	await _wait(60)
	await _shot("chay", _p.global_position + Vector3(2.4, 1.5, 1.6), _p.global_position + eye)
	Input.action_release("move_forward")
	var s := BagStand.make({"id": "thu", "at": Vector3(10, 0, 0), "turn": 0.0, "sign": "ĐỒ ĐI ĐƯỜNG", "items": ["nuoc_suoi", "banh_mi_cay", "chuoi", "cam", "mat_ong"]})
	root.add_child(s)
	var s2 := BagStand.make({"id": "thu2", "at": Vector3(13, 0, 0), "turn": 0.0, "sign": "TRẠM CỨU THƯƠNG", "items": ["hop_y_te", "non_la", "ong_nhom", "ban_do", "den_pin"]})
	root.add_child(s2)
	await _shot("quay", Vector3(11.5, 1.7, 4.4), Vector3(11.5, 0.75, 0))
	_h.visible = true
	_w.open()
	await _wait(3)
	await _shot("balo", Vector3(10, 1.7, 3.4), Vector3(10, 0.75, 0))
	_w.panel.stand = {"id": "x", "name": "Quầy chợ Cát Bà", "items": ["banh_mi_cay", "chuoi", "cam", "khoai_lang", "nuoc_suoi", "mat_ong", "non_la"]}
	_w.panel.refresh()
	await _shot("balo_quay", Vector3(10, 1.7, 3.4), Vector3(10, 0.75, 0))
	quit()
