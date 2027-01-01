extends SceneTree
## Thử bơi vào bờ rồi trèo lên (v112) trên map thật: bến gạch, kè đá quanh kênh, kè cảng, bến tàu, bãi.
## Chạy: godot --headless --fixed-fps 60 --path . -s res://tests/check_shore.gd
## Chụp hình (xvfb-run, bỏ --headless): thêm -- --out=thư_mục
var _m: Node3D
var _p: Player
var _out := ""
var _bad := 0
var _f := 0
var _busy := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)


func _physics_process(_d: float) -> bool:
	_f += 1
	if _f > 4 and _m.built and not _busy:
		_busy = true
		_run()
	return false


func _keys(on: Array) -> void:
	for k in ["move_forward", "nhay"]:
		if k in on:
			Input.action_press(k)
		else:
			Input.action_release(k)


## Bơi từ `a` về phía `b` (x, z Godot), gặp bờ thì Space. Trả về [kết quả, ghi chú].
func _swim(a: Vector2, b: Vector2, shots := "") -> Array:
	_keys([])
	_p._stop_climb()
	_p.velocity = Vector3.ZERO
	var d := (b - a).normalized()
	_p.yaw = atan2(-d.x, -d.y)
	_p.global_position = Vector3(a.x, -1.15, a.y)
	for i in 5:
		await physics_frame
	if not _p.swimming:
		return ["bỏ qua", "điểm xuất phát không phải nước"]
	if XanhAxis.quay_cap(a) != INF or not root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_p.global_position + Vector3.UP * 1.8, _p.global_position + Vector3.UP * 9.0, 1)).is_empty():
		return ["bỏ qua", "dưới gầm cầu, gầm bến"]
	_keys(["move_forward"])
	var seen := false
	for i in 360:
		await physics_frame
		if _p.prompt() != "":
			seen = true
			break
		if _p.global_position.y > 0.3:
			return ["lội lên", ""]
	if shots != "":
		await _shot(shots + "_1")
	if not seen:
		return ["không lên được", "dừng ở %s" % _p.global_position.snappedf(0.1)]
	_keys(["move_forward", "nhay"])
	await physics_frame
	await physics_frame
	_keys([])
	var n := 0
	while not _p._rise.is_empty() and n < 200:
		n += 1
		await physics_frame
		if shots != "" and n in [30, 55, 75]:
			await _shot("%s_%d" % [shots, n])
	for i in 50:
		await physics_frame
	if shots != "":
		await _shot(shots + "_9")
	var ok := _p.is_on_floor() and _p.global_position.y > 0.3
	return ["trèo lên" if ok else "HỎNG", "đứng ở %s" % _p.global_position.snappedf(0.1)]


## Độ cao (so với mặt nước) của thứ trên cùng ở vài khoảng cách trước mặt, kèm tên vật.
func _why(d: Vector2) -> String:
	var t := PackedStringArray()
	for far: float in [0.55, 0.95, 1.45]:
		var at := _p.global_position + Vector3(d.x, 0, d.y) * far
		var hit := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 9.0, at, 1, [_p.get_rid()]))
		t.append("-" if hit.is_empty() else "%.2f m %s (n %.2f)" % [hit.position.y + 0.25, hit.collider.get_parent().name, hit.normal.y])
	return ", ".join(t)


func _shot(n: String) -> void:
	if _out == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, n], 0.9)
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	_p = _m.player
	_m.set_walking(true)
	RenderingServer.render_loop_enabled = false
	for n: String in ["Axis_concrete", "Axis_slate"]:
		var mi: MeshInstance3D = _m.find_child(n, true, false)
		var box := mi.mesh.get_aabb()
		print("LƯỚI ", n, " ", mi.mesh.surface_get_array_len(0), " ", box.position, " ", box.end)
	print("Lưới lệch solids.json: ", _m.find_children("*", "Solids", true, false).map(func(s: Node) -> Variant: return s.stale))
	if _out != "":
		if _out.ends_with("2"):
			await _swim(Vector2(176, 379.5), Vector2(170, 378), "ke")
			var cam := Camera3D.new()
			root.add_child(cam)
			cam.look_at_from_position(Vector3(178, 11, 378), Vector3(162, 1.5, 381))
			cam.make_current()
			_p.set_physics_process(false)
			_p.set_process(false)
			await _shot("bon_1")
			cam.look_at_from_position(Vector3(190, 12, 428), Vector3(190, 1.5, 412))
			await _shot("bon_2")
			quit()
			return
		await _swim(Vector2(184, 394.5), Vector2(177, 399), "mui")
		await _swim(Vector2(186, 399), Vector2(183.2, 403.8), "ben")
		quit()
		return
	# Bơi thường rồi giữ Shift, cùng một đoạn kênh: đo tốc độ, thể lực.
	for fast: bool in [false, true]:
		_keys([])
		_p.velocity = Vector3.ZERO
		_p.yaw = atan2(0.0, 1.0) + (Vector2(184, 394.5) - Vector2(204, 372)).angle_to(Vector2(0, -1)) + PI
		_p.global_position = Vector3(184, -1.15, 394.5)
		_p.vitals.stamina = 100.0
		if fast:
			Input.action_press("chay_nhanh")
		await physics_frame
		_keys(["move_forward"])
		var top := 0.0
		for i in 90:
			await physics_frame
			top = maxf(top, Vector2(_p.get_real_velocity().x, _p.get_real_velocity().z).length() if _p.swimming else 0.0)
		Input.action_release("chay_nhanh")
		var good := absf(top - (Player.SWIM_FAST if fast else Player.SWIM)) < 0.15 and (_p.vitals.stamina < 99.0) == fast
		print("Bơi nhanh: " if fast else "Bơi thường: ", "%.2f m/s, thể lực còn %.1f, %s" % [top, _p.vitals.stamina, "đạt" if good else "HỎNG"])
		_bad += 0 if good else 1
	var spots := [
		["mũi tròn có lan can", Vector2(184, 394.5), Vector2(177, 399)],
		["bến gạch phía nam", Vector2(186, 399), Vector2(183.2, 403.8)],
		["bến gạch phía bắc", Vector2(182, 390.5), Vector2(172, 391)],
	]
	for s: Array in spots:
		var r: Array = await _swim(s[1], s[2])
		print(s[0], ": ", r)
		_bad += 0 if r[0] == "trèo lên" else 1
	var tally := {}
	for lake: Dictionary in _m.terrain.lakes:
		if not lake.sea:
			continue
		var ring: PackedVector2Array = lake.ring
		var left := 0.0
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			left -= a.distance_to(b)
			if left > 0.0 or a.distance_to(b) < 1.0:
				continue
			left = 25.0
			var m := (a + b) * 0.5
			var nrm := (b - a).normalized().orthogonal()
			if not Geometry2D.is_point_in_polygon(m + nrm * 2.5, ring):
				nrm = -nrm
			if not Geometry2D.is_point_in_polygon(m + nrm * 2.5, ring):
				continue
			var st := m + nrm * 2.5
			var r: Array = await _swim(Vector2(st.x, -st.y), Vector2(m.x, -m.y))
			tally[r[0]] = int(tally.get(r[0], 0)) + 1
			if r[0] in ["HỎNG", "không lên được"]:
				print("  kè (%.1f, %.1f) %s; trước mặt: %s" % [m.x, -m.y, r, _why(Vector2(m.x - st.x, st.y - m.y).normalized())])
	print("Kè quanh kênh: ", tally)
	_bad += int(tally.get("HỎNG", 0)) + int(tally.get("không lên được", 0))
	print("%d lỗi" % _bad)
	quit(_bad)
