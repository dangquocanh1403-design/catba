extends SceneTree
## Xếp các mốc của từng động tác chạy, nhảy, ngồi thành hàng để xem dáng.
## Chạy (cần xvfb-run): godot --path . --resolution 1200x1500 -s res://tests/view_move.gd -- --out=hình.jpg [--turn=90] [--only=chay,lan] [--cols=8]


func _initialize() -> void:
	var o := {"out": "/tmp/dong_tac.jpg", "turn": "90", "only": "", "cols": "8"}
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
	var lib: AnimationLibrary = load("res://characters/move.res")
	var row := 0
	var cols := int(o.cols)
	for n: String in lib.get_animation_list():
		if o.only != "" and not n in o.only.split(","):
			continue
		var line := MeshInstance3D.new()
		line.mesh = BoxMesh.new()
		(line.mesh as BoxMesh).size = Vector3(cols * 1.6 + 2.0, 0.01, 0.01)
		line.position = Vector3(cols * 0.8 - 0.8, -row * 2.05 - 0.005, 1.0)
		stage.add_child(line)
		for i in cols:
			var m: Node3D = load("res://characters/player.glb").instantiate()
			stage.add_child(m)
			m.position = Vector3(i * 1.6, -row * 2.05, 0)
			m.rotation_degrees.y = float(o.turn)
			var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
			ap.add_animation_library("m", lib)
			ap.play("m/" + n)
			ap.seek(lib.get_animation(n).length * i / (cols if lib.get_animation(n).loop_mode else cols - 1), true)
			ap.pause()
		print(row, " ", n)
		row += 1
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = row * 2.05 + 0.2
	cam.position = Vector3(cols * 0.8 - 0.8, 2.0 - row * 1.025, 20)
	stage.add_child(cam)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(o.out, 0.9)
	quit()
