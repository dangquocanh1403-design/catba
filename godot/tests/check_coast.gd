extends SceneTree
## Quét trọn đường ven biển và hai nhánh đường xuyên đảo, đường ra bến Gia Luận: đất có trồi lên mặt nhựa không, và có vật cản nào đứng trong lòng đường không.
## Chạy: godot --headless --path . -s res://tests/check_coast.gd [-- --road=coast|island|gialuan]
## Mỗi 4 m dọc tim, 11 điểm ngang trong lòng đường: bắn tia vào va chạm mặt đất và so với cao độ mặt nhựa.

var _main: Node
var _frames := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 4:
		return false
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--road="):
			only = a.get_slice("=", 1)
	var roads: Array = [] if only in ["island", "gialuan"] else [_main.coast]
	if only != "coast":
		roads.append_array(_main.island_roads.filter(func(r: Node) -> bool: return only == "" or (r.name == &"GiaLuanRoad") == (only == "gialuan")))
	for road: CoastRoad in roads:
		_sweep(road)
	quit()
	return true


func _sweep(coast: CoastRoad) -> void:
	var space := (_main as Node3D).get_world_3d().direct_space_state
	var own := []
	for c in coast.find_children("*", "CollisionObject3D", true, false):
		own.append(c.get_rid())
	var n := 0
	var bad := 0
	var ground := 0 # số tia gặp đất ngay dưới mặt nhựa: phải gần bằng số điểm, nếu không là phép thử hỏng
	var blocked := 0
	var worst := 0.0
	var seen := {}
	for k in coast._pt.size():
		var wide := float(coast.road.wide[k])
		for i in range(-5, 6):
			var off := (coast.half_w - 0.4 + wide) * float(i) / 5.0
			var p: Vector3 = coast._pt[k] + coast._left[k] * off
			n += 1
			# Tia từ trên xuống, bỏ qua mặt đường của chính tuyến: gặp gì cao hơn mặt nhựa là đất trồi hoặc vật cản.
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 0.5)
			q.exclude = own
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			ground += 1
			var up: float = hit.position.y - p.y
			if up > 0.01:
				var tag := str((hit.collider as Node).get_path()).get_slice("/", 3)
				if up < 1.0:
					bad += 1
				else:
					blocked += 1
				worst = maxf(worst, up)
				var key := "%s s=%d" % [tag, k * 4 / 20 * 20]
				if not seen.has(key):
					seen[key] = [off, up]
	# Hộp dài 4,2 m trùm hết bề ngang lòng đường, từ 0,35 tới 2,35 m trên mặt nhựa: bắt cả cột mảnh lọt giữa các tia.
	var box := PhysicsShapeQueryParameters3D.new()
	var crate := BoxShape3D.new()
	box.shape = crate
	for k in coast._pt.size() - 1:
		var side: Vector3 = coast._left[k].normalized()
		var ahead: Vector3 = (coast._pt[k + 1] - coast._pt[k]).normalized()
		crate.size = Vector3(2.0 * (coast.half_w - 0.4 + float(coast.road.wide[k])), 2.0, 4.2)
		box.transform = Transform3D(Basis(side, ahead.cross(side).normalized() * signf(ahead.cross(side).y), ahead).orthonormalized(), (coast._pt[k] + coast._pt[k + 1]) * 0.5 + Vector3.UP * 1.35)
		for hit: Dictionary in space.intersect_shape(box, 4):
			blocked += 1
			seen["%s s=%d (hộp)" % [str((hit.collider as Node).get_path()).get_slice("/root/", 1), k * 4]] = [0.0, 0.35]
	for key in seen:
		print("  %s  lệch tim %.1f m, cao hơn mặt nhựa %.2f m" % [key, seen[key][0], seen[key][1]])
	print("CHECK %s: %d điểm (%d có đất ngay dưới), đất trồi: %d, vật cản: %d, cao nhất %.2f m" % [coast.name, n, ground, bad, blocked, worst])
