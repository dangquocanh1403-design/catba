extends SceneTree
## Xem nhanh riêng bến Cái Viềng (không dựng thị trấn): godot --path . -s res://tests/view_port.gd -- --shots=ds.txt [--time=9:30] [--quality=1]
## --scene=park: Vườn quốc gia Cát Bà (tests/park_scene.gd).
## Mỗi dòng danh sách như --shots của main.gd.
var _m: Node3D
var _cam: Camera3D
var _list := []
var _n := -1
var _f := 0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false # chỉ vẽ vài khung trước mỗi ảnh; cần --fixed-fps, bỏ nếu game dùng GPUParticles
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_m = load("res://tests/%s_scene.gd" % str(args.get("scene", "port"))).new() # --scene=park: Vườn quốc gia
	_m._args = args
	root.add_child(_m)
	for l in FileAccess.get_file_as_string(str(_m._args.shots)).split("\n", false):
		_list.append(l.split(" ", false))


func _process(_d: float) -> bool:
	_f += 1
	if _f == 2:
		_cam = Camera3D.new()
		_cam.near = 0.25
		_cam.far = 30000.0
		root.add_child(_cam)
		_cam.current = true
		_n = 0
		_aim()
	elif _f > 2 and (_f - 2) % 6 == 0:
		root.get_texture().get_image().save_png(_list[_n][0])
		print("%s: %d tam giác, %d lệnh vẽ, %.0f MB" % [_list[_n][0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
		_n += 1
		if _n >= _list.size():
			quit()
			return true
		_aim()
	return false


func _aim() -> void:
	RenderingServer.render_loop_enabled = true
	var l: PackedStringArray = _list[_n]
	_cam.global_position = Vector3(float(l[1]), float(l[3]), -float(l[2]))
	_cam.look_at(Vector3(float(l[4]), float(l[6]), -float(l[5])))
	_cam.fov = float(l[7]) if l.size() > 7 else 60.0
	_m.sea.position = Vector3(snappedf(_cam.position.x, 8.0), -0.25, snappedf(_cam.position.z, 8.0))
	if _m.terrain.bay != null and _m.terrain.bay.material != null:
		_m.terrain.bay.follow(_cam.position, 0.0)
	_m.day_night.apply()
