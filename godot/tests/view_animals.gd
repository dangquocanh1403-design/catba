extends SceneTree
## Xem riêng từng loài: godot --path . -s res://tests/view_animals.gd -- --kind=cho --out=/tmp/x.png --poses=di:0:0,di:0.5:0 [--yaw=90] [--cols=4] [--cell=1.1] [--h=0.4]
## pose = động tác:pha:bộ lông[:bản lưới]
var _f := 0
var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.72, 0.82)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -0.7, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	root.add_child(sun)
	var kind: String = _args.kind
	var an := Animals.new()
	root.add_child(an)
	an.process_mode = Node.PROCESS_MODE_DISABLED
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/animals.json"))
	var poses := str(_args.poses).split(",")
	an._make_kind(kind, poses.size(), info.kinds[kind], FileAccess.get_file_as_bytes("res://data/animals.u8"))
	var cols := int(_args.get("cols", "4"))
	var cell := float(_args.get("cell", "1.1"))
	var used := [0, 0, 0]
	var rows := ceili(poses.size() / float(cols))
	for i in poses.size():
		var q := poses[i].split(":")
		var lv := int(q[3]) if q.size() > 3 else 0
		var c: Array = info.kinds[kind].clips[q[0]]
		var mm: MultiMesh = an._sets[kind][lv].multimesh
		var yaw := deg_to_rad(float(q[4]) if q.size() > 4 else float(_args.get("yaw", "90")))
		mm.set_instance_transform(used[lv], Transform3D(Basis(Vector3.UP, yaw), Vector3((i % cols - (cols - 1) * 0.5) * cell, 0, (i / cols - (rows - 1) * 0.5) * cell * 1.2)))
		mm.set_instance_color(used[lv], Color.WHITE)
		mm.set_instance_custom_data(used[lv], Color(float(c[0]) + float(q[1]) * float(c[1]), 0, 0, float(q[2])))
		used[lv] += 1
		mm.visible_instance_count = used[lv]
		an._sets[kind][lv].visible = true
		an._sets[kind][lv].cast_shadow = 1
	var g := MeshInstance3D.new()
	g.mesh = PlaneMesh.new()
	g.mesh.size = Vector2(60, 60)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.5, 0.48, 0.44)
	g.material_override = gm
	if not kind.ends_with("_bay"):
		root.add_child(g)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var pitch := float(_args.get("pitch", "0.35"))
	cam.size = maxf(rows * cell * (0.55 + pitch), cols * cell * 9.0 / 16.0)
	var mid := Vector3(0, float(_args.get("h", "0.35")), 0)
	cam.look_at_from_position(mid + Vector3(0, sin(pitch), cos(pitch)) * 10.0, mid)
	cam.current = true
	root.msaa_3d = Viewport.MSAA_4X


func _process(_d: float) -> bool:
	_f += 1
	if _f == 4:
		root.get_texture().get_image().save_png(_args.out)
		quit()
		return true
	return false
