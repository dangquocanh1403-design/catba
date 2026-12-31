extends SceneTree
## Xem từng kiểu người tắm và mọi động tác, không dựng bản đồ:
## xvfb-run godot --path . --fixed-fps 30 -s res://tests/view_bathers.gd -- --out=/tmp/bathers.png [--kind=nam] [--clip=ngoi,nam] [--size=1.0] [--side]
var _f := 0
var _out := ""


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_out = args.out
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bathers.json"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var kinds: Array = info.people.keys() if not args.has("kind") else str(args.kind).split(",")
	var wide := 0
	for z in kinds.size():
		var clips: Array = info.people[kinds[z]].clips.keys()
		if args.has("clip"):
			clips = clips.filter(func(k: String) -> bool: return k in str(args.clip).split(","))
		wide = maxi(wide, clips.size())
		for x in clips.size():
			var y := 0.0
			if clips[x] in ["boi", "dap_nuoc", "phao", "nam_phao"]:
				y = 1.3
			Bathers._add(rng, kinds[z], clips[x], PackedVector3Array([Vector3(x * 1.7, y, z * 2.6)]), PI + 0.5, Color.TRANSPARENT, -1, 0.72 if clips[x] == "phao" else (1.12 if clips[x] == "nam_phao" else 0.0))
	var b := Bathers.new()
	root.add_child(b)
	b.build()
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	floor_.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("cbb891")
	floor_.material_override = m
	root.add_child(floor_)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("bcd3e2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfdbe6")
	env.ambient_light_energy = 0.6
	we.environment = env
	root.add_child(we)
	var cam := Camera3D.new()
	root.add_child(cam)
	var c := Vector3((wide - 1) * 0.85, 0.9, (kinds.size() - 1) * 1.3)
	var far := 1.25 * maxf(wide * 1.7, kinds.size() * 3.4) * float(args.get("size", "1.0"))
	cam.fov = 22.0
	cam.position = c + Vector3(0, 0.45, 0.9).normalized() * far * 1.05
	if args.has("side"): # nhìn ngang sát đất: soi chân, mông có chạm đất không
		cam.position = c + Vector3(0.0, 0.0, far)
	cam.look_at_from_position(cam.position, c)
	cam.current = true


func _process(_d: float) -> bool:
	_f += 1
	if _f == 24:
		root.get_texture().get_image().save_png(_out)
		quit()
		return true
	return false
