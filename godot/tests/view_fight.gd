extends SceneTree
## Xếp các mốc của từng đòn thành hàng để xem dáng. Chạy (cần xvfb-run): godot --path . -s res://tests/view_fight.gd -- --out=hình.jpg [--turn=90] [--only=da,da_vong]
const SHOW := {"da": [0.0, 0.12, 0.25, 0.38, 0.58, 0.76], "da_vong": [0.12, 0.26, 0.32, 0.38, 0.47, 0.64], "da_thap": [0.10, 0.19, 0.24, 0.28, 0.35, 0.52], "len_goi": [0.0, 0.12, 0.2, 0.3, 0.36, 0.58],
	"moc_trai": [0.0, 0.11, 0.17, 0.22, 0.29, 0.44], "moc_len": [0.0, 0.15, 0.21, 0.27, 0.35, 0.52], "dau_bung": [0.0, 0.08, 0.16, 0.24, 0.48, 0.6]}


func _initialize() -> void:
	var o := {"out": "/tmp/don.jpg", "turn": "90", "only": ""}
	for a in OS.get_cmdline_user_args():
		o[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	var stage := Node3D.new()
	root.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("c8d0d4")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	stage.add_child(sun)
	var row := 0
	for n: String in SHOW:
		if o.only != "" and not n in o.only.split(","):
			continue
		for i in SHOW[n].size():
			var m: Node3D = load("res://characters/player.glb").instantiate()
			stage.add_child(m)
			m.position = Vector3(i * 1.9, -row * 2.1, 0)
			m.rotation_degrees.y = float(o.turn)
			var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
			ap.add_animation_library("danh", load("res://characters/fight.res"))
			ap.play("danh/" + n)
			ap.seek(SHOW[n][i], true)
			ap.pause()
		row += 1
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(row * 2.1 + 0.1, 6.6)
	cam.position = Vector3(4.75, 2.0 - row * 1.05, 20)
	stage.add_child(cam)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(o.out, 0.9)
	print("ảnh ", o.out)
	quit()
