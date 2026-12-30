extends SceneTree
## Người tắm biển (scripts/bathers.gd) trên một bãi giả dốc đều, không dựng bản đồ:
## godot --headless --path . -s res://tests/check_bathers.gd
var _bad := 0


func _ok(good: bool, what: String) -> void:
	print("%s  %s" % ["ĐẠT " if good else "HỎNG", what])
	_bad += 0 if good else 1


func _initialize() -> void:
	# Bờ dọc trục x, biển về +z; đất cao 1,6 m ở z = -20, dốc 8 % xuống biển.
	var ground := func(p: Vector2) -> float: return clampf(-0.08 * p.y, -4.0, 1.6)
	var shore := []
	for x in 130:
		shore.append([Vector2(x, 0.0), Vector2(0, 1)])
	var beds := [Transform3D(Basis(), Vector3(30, 1.6, -21)), Transform3D(Basis(), Vector3(36, 1.6, -21))]
	var pier: Array[Vector2] = []
	for z in range(0, 30):
		pier.append(Vector2(65, z))
	Bathers.fill("thu", shore, ground, 150, beds, func(_p: Vector2) -> bool: return true, 36.0, true, pier)
	var b := Bathers.new()
	root.add_child(b)
	b.build()
	_ok(b.count() >= 150 and b.count() < 160, "đủ người: %d" % b.count())
	var clips := {}
	var drown := 0
	var dry_swim := 0
	var missing := 0
	var on_pier := 0
	for p in b._people:
		clips[p.clip] = int(clips.get(p.clip, 0)) + 1
		var tall: float = b._info.people[p.kind].height * p.scale
		if not b._info.people[p.kind].clips.has(p.clip):
			missing += 1
		for q: Vector3 in p.path:
			var g: float = ground.call(Vector2(q.x, q.z))
			if p.floats and (absf(q.y - Bathers.SEA) > 0.01 or Bathers.SEA - g < 0.6):
				dry_swim += 1
			if not p.floats and p.clip != "ghe" and Bathers.SEA - g > tall * 0.88:
				drown += 1
			if absf(q.x - 65.0) < 0.6 and q.z > 0.0 and q.z < 29.5:
				on_pier += 1
				print("  sát cầu: %s %s %s" % [p.kind, p.clip, q])
	print(clips)
	_ok(missing == 0, "kiểu người nào cũng có động tác được giao")
	_ok(drown == 0, "không ai đứng ngập quá cằm (%d)" % drown)
	_ok(dry_swim == 0, "người bơi, phao nằm đúng mặt nước (%d)" % dry_swim)
	_ok(on_pier == 0, "không ai đứng xuyên cầu gỗ (%d)" % on_pier)
	_ok(clips.size() >= 13, "đủ các hoạt động: %d" % clips.size())
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(20, 4, -12), Vector3(65, 0, 8))
	cam.current = true
	await process_frame
	var t0 := Time.get_ticks_usec()
	for k in 200:
		b._process(1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - t0) / 200000.0
	_ok(ms < 4.0, "mỗi khung hình tốn %.2f ms cho %d người gần" % [ms, b._near.size()])
	var walker: Dictionary = b._people.filter(func(p: Dictionary) -> bool: return p.clip == "boi")[0]
	var from: Vector3 = walker.pos
	for k in 120:
		b._process(1.0 / 60.0)
	_ok(from.distance_to(walker.pos) > 0.5, "người bơi có di chuyển")
	print("KẾT QUẢ: %d hỏng" % _bad)
	quit(_bad)
