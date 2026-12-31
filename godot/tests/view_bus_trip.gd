extends SceneTree
## Chụp xe buýt, trạm chờ, lúc ngồi trên xe trên map thật, có giao diện (scripts/bus_lines.gd).
## Chạy: xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/view_bus_trip.gd -- --new-bag --no-animals --out=/tmp/buyt [--only=tên,tên]

var _m: Node
var _p: Player
var _b: BusLines
var _out := "/tmp/buyt"
var _only := ""
## [tên, tuyến, trạm, việc: cho | len | ngoi | trong | tinh, xoay camera so với hướng xe (độ), ngửa, xa]
const SCENES := [
	["tram-cai-vieng", "14", 0, "cho", 150.0, -0.16, 9.0],
	["tram-cat-co", "14", 23, "cho", 40.0, -0.12, 7.0],
	["len-xe", "14", 18, "len", 120.0, -0.12, 7.0],
	["ngoi-ngoai", "14", 23, "ngoi", 20.0, -0.2, 11.0],
	["trong-xe", "14", 23, "trong", 0.0, -0.05, 0.0],
	["vuon-quoc-gia", "VQG", 13, "cho", 145.0, -0.14, 9.0],
	["ven-bien", "BIEN", 9, "cho", 150.0, -0.14, 9.0],
	["trong-xe-xanh", "BIEN", 9, "trong", -35.0, -0.08, 0.0],
	["tram-trong", "14", 20, "tinh", 60.0, -0.1, 6.0],
	["ban-do", "14", 20, "ban-do", 0.0, -0.1, 6.0],
]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--only="):
			_only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)
	_run()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _run() -> void:
	while _m.get("built") != true:
		await process_frame
	_p = _m.player
	_b = _m.buses
	_m.day_night.override_hours = 9.5
	for s: Array in SCENES:
		if _only != "" and not s[0] in _only.split(","):
			continue
		if _p.riding:
			_p.riding.release()
		var l: Dictionary = _b.lines.filter(func(q: Dictionary) -> bool: return q.id == s[1])[0]
		var i := int(s[2]) % (l.stops as Array).size()
		var at := _b.beside(l, i, 3.2)
		if _m.terrain.bay != null and _m.terrain.bay.material != null:
			_m.terrain.bay.follow(at, 0.0)
		_p.global_position = at + Vector3.UP * 0.4
		_p.velocity = Vector3.ZERO
		_p.cam_distance = 6.0
		await _wait(1.2)
		var bus: Bus = null
		if not s[3] in ["tinh", "ban-do"]:
			var soon: Dictionary = (l.units as Array).filter(func(u: Dictionary) -> bool: return u.bus == null)[0]
			bus = _b._bring(l, soon, i)
			await _until(func() -> bool: return bus.boarding(), 40.0)
		if s[3] in ["len", "ngoi", "trong"]:
			_b.toggle()
			if s[3] == "len":
				await _wait(3.2)
			else:
				await _until(func() -> bool: return _p.riding is BusRide and _p.riding.phase == BusRide.RIDE, 14.0)
				if s[3] == "trong":
					_p.riding.look_inside(true)
				await _wait(9.0)
		var dir := BusLines.heading(l, int(l.stops[i].i)) if bus == null else bus.forward()
		_p.yaw = atan2(-dir.x, -dir.z) + deg_to_rad(s[4])
		_p.pitch = s[5]
		_p.cam_distance = s[6]
		_p.look_age = 0.0
		if s[3] == "ban-do":
			_m.toggle_map()
			await _wait(0.6)
		_p.snap_camera()
		_p._probe_camera()
		_p.snap_camera()
		for k in 3:
			await physics_frame
		_m._update_hud()
		RenderingServer.render_loop_enabled = true
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, s[0]], 0.92)
		print("ảnh ", s[0], " ", l.stops[i].name, " ", Time.get_ticks_msec())
		if s[3] == "ban-do":
			_m.toggle_map()
	quit()
