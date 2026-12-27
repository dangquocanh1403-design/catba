extends SceneTree
## Cho động vật sống nhanh vài phút rồi kiểm tra: đứng đúng mặt đất, không xuống nước, không chui vào tường, không giẫm lòng đường.
## godot --path . -s res://tests/check_animals.gd -- --scene=bay|main --spots=x,z;x,z (tọa độ game) [--secs=60] [--shots=ds.txt] [--time=9:30] [--quality=1]
## --shots: chụp sau khi chạy, mỗi dòng: tệp.png x z cao nhìn_x nhìn_z nhìn_cao [góc mở]; cao có thể ghi "+1.6" = so với mặt đất;
## --near: thử thêm phản ứng khi người chơi bước tới sát từng con.
## hoặc: tệp.png @loài số_thứ_tự khoảng_cách góc cao_hơn [góc mở] để chụp sát một con.
var _m: Node3D
var _cam: Camera3D
var _args := {}
var _spots := []
var _list := []
var _k := 0
var _f := 0
var _n := -1
var _bad := 0
var _checked := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	RenderingServer.render_loop_enabled = false
	if _args.get("scene", "bay") == "main":
		_m = load("res://scenes/main.tscn").instantiate()
	else:
		_m = load("res://tests/%s_scene.gd" % _args.get("scene", "bay")).new()
		_m._args = _args
	if _m == null:
		quit(1)
		return
	root.add_child(_m)
	for s in str(_args.get("spots", "3204,232")).split(";"):
		_spots.append(Vector2(float(s.split(",")[0]), -float(s.split(",")[1])))
	if _args.has("shots"):
		for l in FileAccess.get_file_as_string(_args.shots).split("\n", false):
			_list.append(l.split(" ", false))


func _physics_process(_d: float) -> bool:
	_f += 1
	if _f < 3 or _n >= 0:
		return false
	if _cam == null:
		_cam = Camera3D.new()
		_cam.near = 0.1
		_cam.far = 30000.0
		root.add_child(_cam)
		_cam.current = true
		_m.set_process(false)
		for c in _m.get_children(): # giấu bảng chữ khi chụp
			if c is CanvasLayer:
				c.visible = false
		if _m.player != null:
			_m.set_walking(false)
			_cam.current = true
		_m.animals.view = _cam
		_m.animals.set_physics_process(false)
		if _args.has("night"):
			_m.animals.night = true
	if _k >= _spots.size():
		print("ĐỘNG VẬT: %d lượt kiểm tra, lỗi %d. Tổng %d con" % [_checked, _bad, _m.animals.count()])
		_n = 0
		return false
	var s: Vector2 = _spots[_k]
	if (_f - 3) % 4 == 0:
		_cam.global_position = Vector3(s.x, _m.terrain.surface_at(s.x, s.y) + 3.0, s.y)
		if _m.terrain.bay != null and _m.terrain.bay.material != null:
			_m.terrain.bay.follow(_cam.global_position, 0.0)
	elif (_f - 3) % 4 == 3:
		_run(s)
		_k += 1
	return false


func _run(s: Vector2) -> void:
	var an: Animals = _m.animals
	var steps := int(float(_args.get("secs", "60")) * 20.0)
	var t0 := Time.get_ticks_usec()
	var moved := {}
	var first := {}
	var acts := {}
	for i in steps:
		an.step(0.05)
		if i % 20 == 19:
			for j: int in an._near:
				var b: Animals.Beast = an._beasts[j]
				if b.state != 1 or not b.sky.is_empty() or not b.air.is_empty():
					continue
				if not first.has(j):
					first[j] = b.pos
				moved[j] = maxf(moved.get(j, 0.0), b.pos.distance_to(first[j]))
				acts[b.act] = int(acts.get(b.act, 0)) + 1
				_checked += 1
				var hit := an._ray(b.pos + Vector3.UP * 0.6, b.pos - Vector3.UP * 1.0)
				var why := ""
				if hit.is_empty():
					why = "không có đất"
				elif absf(hit.position.y - b.pos.y) > (0.16 if b.path.is_empty() else maxf(0.16, float(Animals.KINDS[b.kind].step))): # đang nhảy bậc thì được lệch một bậc
					why = "lệch đất %.2f" % (hit.position.y - b.pos.y)
				elif b.pos.y < -0.45:
					why = "dưới nước"
				elif not an._off_road(b.pos.x, b.pos.z, 1.3):
					why = "giữa lòng đường hoặc trong nhà"
				if why != "":
					_bad += 1
					if _bad < 25:
						print("  LỖI %s (%.1f, %.1f, %.2f) %s: %s" % [b.kind, b.pos.x, -b.pos.z, b.pos.y, b.act, why])
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / steps
	var by := {}
	var dead := {}
	for j: int in an._near:
		var b: Animals.Beast = an._beasts[j]
		by[b.kind] = int(by.get(b.kind, 0)) + 1
		if b.state == 2:
			dead[b.kind] = int(dead.get(b.kind, 0)) + 1
	var walked := moved.values().filter(func(v: float) -> bool: return v > 1.0).size()
	print("Chỗ (%.0f, %.0f): %s, không có chỗ đứng %s, %d/%d con đã đi hơn 1 m, %.2f ms/bước, việc %s" % [s.x, -s.y, by, dead, walked, moved.size(), ms, acts])

	if _args.has("near"):
		_come_near(an)


## Người chơi bước tới sát từng con: chim phải bay lên, chó quay nhìn, các con khác chạy ra xa.
func _come_near(an: Animals) -> void:
	var was := an.player
	var who := Node3D.new()
	_m.add_child(who)
	an.player = who
	var ok := {}
	var no := {}
	for j: int in an._near.duplicate():
		var b: Animals.Beast = an._beasts[j]
		if b.state != 1 or not b.sky.is_empty() or not b.air.is_empty() or b.fixed or int(ok.get(b.kind, 0)) + int(no.get(b.kind, 0)) >= 5:
			continue
		who.global_position = b.pos + Vector3(1.1, 0, 0.3)
		var flew := false
		var far := 0.0
		for i in 50:
			an.step(0.05)
			flew = flew or not b.air.is_empty()
			far = maxf(far, b.pos.distance_to(who.global_position))
		var good := flew if Animals.KINDS[b.kind].has("fly") else far > 1.9
		if b.kind == "cho":
			var to := who.global_position - b.pos
			good = b.act in ["nam", "ngoi"] or absf(angle_difference(b.yaw, atan2(-to.x, -to.z))) < 0.4
		var into := ok if good else no
		into[b.kind] = int(into.get(b.kind, 0)) + 1
	print("  động vật khi người tới sát: phản ứng đúng %s, không kịp tránh %s" % [ok, no])
	an.player = was
	who.queue_free()

func _process(_d: float) -> bool:
	if _n < 0:
		return false
	if _list.is_empty() or _n > _list.size():
		quit()
		return true
	if _k == _spots.size():
		_k += 1
		_f = 0
		_aim(_n)
		return false
	_f += 1
	if _f % 5 == 0:
		root.get_texture().get_image().save_png(_list[_n][0])
		print("%s: %d tam giác, %d lệnh vẽ, %.0f MB" % [_list[_n][0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
		_n += 1
		if _n >= _list.size():
			quit()
			return true
		_aim(_n)
	return false


func _aim(i: int) -> void:
	RenderingServer.render_loop_enabled = true
	var l: PackedStringArray = _list[i]
	var an: Animals = _m.animals
	if l[1].begins_with("@"):
		var c := Vector3.ZERO
		var yaw := 0.0
		var left := int(l[2])
		var size := 0.3
		var best := []
		for b: Animals.Beast in an._beasts: # gần chỗ kiểm tra cuối cùng nhất
			if b.kind == l[1].trim_prefix("@") and b.state == 1:
				best.append([b.pos.distance_to(Vector3(_spots[-1].x, b.pos.y, _spots[-1].y)), b])
		best.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		if best.size() > left:
			c = best[left][1].pos
			yaw = best[left][1].yaw
		c.y += size
		var a := yaw + deg_to_rad(float(l[4]))
		_cam.look_at_from_position(c + Vector3(-sin(a), 0, -cos(a)) * float(l[3]) + Vector3.UP * float(l[5]), c)
		_cam.fov = float(l[6]) if l.size() > 6 else 40.0
	else:
		var y := func(s: String, x: float, z: float) -> float: return _m.terrain.surface_at(x, z) + float(s) if s.begins_with("+") else float(s)
		var from := Vector3(float(l[1]), y.call(l[3], float(l[1]), -float(l[2])), -float(l[2]))
		_cam.look_at_from_position(from, Vector3(float(l[4]), y.call(l[6], float(l[4]), -float(l[5])), -float(l[5])))
		_cam.fov = float(l[7]) if l.size() > 7 else 60.0
	_m.sea.position = Vector3(snappedf(_cam.position.x, 8.0), -0.25, snappedf(_cam.position.z, 8.0))
	if _m.terrain.bay != null and _m.terrain.bay.material != null:
		_m.terrain.bay.follow(_cam.position, 0.0)
	for k in 13:
		an.step(0.02)
	_m.day_night.apply()
