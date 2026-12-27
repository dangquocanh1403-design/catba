extends SceneTree
## Xem riêng từng mẫu thuyền trên nền phẳng: godot --path . -s res://tests/view_boats.gd -- --out=/tmp/thuyen
var _keys := BoatModels.STYLES.keys()
var _cam: Camera3D
var _yard: BoatModels
var _now: Node3D
var _f := 0
var _k := 0
var _out := "/tmp/thuyen"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_keys = Array(a.trim_prefix("--only=").split(","))
	Pbr.setup()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("a9c4d2")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c4d4e0")
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	root.add_child(sun)
	var pl := MeshInstance3D.new()
	pl.mesh = PlaneMesh.new()
	pl.mesh.size = Vector2(400, 400)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("2d5f58")
	m.roughness = 0.2
	pl.material_override = m
	root.add_child(pl)
	_yard = BoatModels.new()
	_yard.setup()
	_cam = Camera3D.new()
	root.add_child(_cam)
	_cam.current = true


func _process(_d: float) -> bool:
	_f += 1
	if _f == 2:
		_put()
	elif _f > 2 and (_f - 2) % 4 == 0:
		root.get_texture().get_image().save_png("%s_%s.png" % [_out, _keys[_k]])
		_k += 1
		if _k >= _keys.size():
			quit()
			return true
		_put()
	return false


func _put() -> void:
	if _now:
		_now.free()
	_now = _yard.boat(_keys[_k])
	root.add_child(_now)
	var n := 0
	for c in _now.get_children():
		if c is MeshInstance3D:
			n += c.mesh.surface_get_array_index_len(0) / 3
	print("%s: %d tam giác, %d lưới" % [_keys[_k], n, _now.get_child_count()])
	var l := float(BoatModels.STYLES[_keys[_k]].get("L", 5.0))
	_cam.position = Vector3(l * 0.55, l * 0.32 + 1.5, l * 0.72)
	_cam.look_at(Vector3(0, l * 0.06, 0))
	_cam.fov = 55
