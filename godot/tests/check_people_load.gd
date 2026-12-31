extends SceneTree
## Đo sức nặng của nhân vật trong game: số tam giác, số lệnh vẽ, thời gian khung hình với N người ở các khoảng cách, so với nhân vật cũ (characters/player.glb).
##   xvfb-run godot --script tests/check_people_load.gd -- [--n=12] [--out=/tmp/nguoi.png]
var a := {}


func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		var p := s.trim_prefix("--").split("=", true, 1)
		a[p[0]] = p[1] if p.size() > 1 else "1"
	go.call_deferred()


func person(at: Vector3) -> Skeleton3D:
	var m: Node3D = (load("res://characters/player.glb") as PackedScene).instantiate()
	root.add_child(m)
	m.position = at
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play("di")
	ap.seek(randf(), true)
	return m.find_children("*", "Skeleton3D", true, false)[0]


func go() -> void:
	root.size = Vector2i(1280, 720)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.52, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.4
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 60
	root.add_child(cam)
	var n := int(a.get("n", "12"))
	seed(3)
	for kind in ["cũ", "người khác", "mình"]:
		var list: Array[Skeleton3D] = []
		for i in n:
			list.append(person(Vector3((i % 6 - 2.5) * 0.9, 0, -(i / 6) * 1.2)))
		var t := Time.get_ticks_msec()
		if kind != "cũ":
			for i in n:
				await CharBody.wear(list[i], CharLook.shuffle(CharLook.fresh("nam" if i % 2 else "nu")), CharBody.OTHERS if kind == "người khác" else CharBody.OWN)
		t = Time.get_ticks_msec() - t
		for d in [4.0, 12.0, 25.0, 45.0]:
			cam.position = Vector3(0, 1.6, d)
			cam.look_at(Vector3(0, 0.95, 0))
			for i in 4:
				await process_frame
			var from := Time.get_ticks_usec()
			for i in 6:
				await process_frame
			var ms := (Time.get_ticks_usec() - from) / 6000.0
			print("%-11s %2d người, cách %2d m: %7d tam giác, %4d lệnh vẽ, %6.1f ms (vẽ bằng CPU)" % [kind, n, d, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ms])
			if a.has("out") and kind == "người khác":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(String(a.out).replace(".png", "_%d.png" % d))
		if kind != "cũ":
			print("   dựng %d ms mỗi người, bộ nhớ lưới và ảnh %.0f MB" % [t / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1e6])
		for s in list:
			s.owner.queue_free() if s.owner else s.get_parent().get_parent().queue_free()
		await process_frame
	quit()
