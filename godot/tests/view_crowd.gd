extends SceneTree
## Xem từng kiểu người đi đường, không dựng bản đồ:
## xvfb-run godot --path . --fixed-fps 30 -s res://tests/view_crowd.gd -- --out=/tmp/a.png [--kind=ca_nam,bs_nu] [--clip=dung] [--turn=200] [--far=6] [--y=0.9] [--fov=22]
## Mỗi kiểu một cột. --turn: độ xoay người (180 = nhìn thẳng máy).
var _f := 0
var _out := ""


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_out = args.out
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))
	var kinds: Array = info.people.keys() if not args.has("kind") else Array(str(args.kind).split(","))
	for x in kinds.size():
		Crowd.add(kinds[x], PackedVector3Array([Vector3(x * 0.95, 0, 0)]), deg_to_rad(float(args.get("turn", "180"))), str(args.get("clip", "dung")) == "noi")
	var c := Crowd.new()
	root.add_child(c)
	c.build()
	if args.get("clip", "") == "di": # đi tại chỗ
		for p in c._people:
			p.rest = "di"
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	floor_.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("8f9290")
	floor_.material_override = m
	root.add_child(floor_)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fa7b5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfdbe6")
	env.ambient_light_energy = 0.6
	we.environment = env
	root.add_child(we)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = float(args.get("fov", "22"))
	var at := Vector3((kinds.size() - 1) * 0.475, float(args.get("y", "0.9")), 0)
	cam.look_at_from_position(at + Vector3(0, 0.15, float(args.get("far", "6"))), at)
	cam.current = true


func _process(_d: float) -> bool:
	_f += 1
	if _f == 24:
		root.get_texture().get_image().save_png(_out)
		quit()
		return true
	return false
