extends SceneTree
## Bước 2 của tools/solids.py: với từng khối, tìm mặt sàn bên dưới và đo xem chỗ đó đã có va chạm chưa.
## Vào: cand.f64, mỗi khối 11 số [lưới, x, z, trục x, trục z, nửa dài, nửa rộng, đáy, đỉnh, độ đặc, số tam giác].
## Ra: keep.f32, mỗi khối 2 số [cao độ sàn, phần chu vi đã có va chạm sát bên (0..1), -1 = ngoài tầm người đi].

var _main: Node
var _frames := 0
var _dir := ""
var _space: PhysicsDirectSpaceState3D
var _ball := PhysicsShapeQueryParameters3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			_dir = a.substr(6)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _physics_process(_delta: float) -> bool:
	_frames += 1
	if _frames < 4 or not _main.built:
		return false
	_space = root.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.3
	_ball.shape = shape
	_ball.collision_mask = 1
	var a := FileAccess.get_file_as_bytes(_dir + "/cand.f64").to_float64_array()
	var out := PackedFloat32Array()
	for k in range(0, a.size(), 11):
		out.append_array(_measure(Vector2(a[k + 1], a[k + 2]), Vector2(a[k + 3], a[k + 4]), a[k + 5], a[k + 6], a[k + 7], a[k + 8]))
	FileAccess.open(_dir + "/keep.f32", FileAccess.WRITE).store_buffer(out.to_byte_array())
	quit()
	return true


func _measure(c: Vector2, u: Vector2, ha: float, hb: float, lo: float, hi: float) -> Array:
	var w := u.orthogonal()
	var floor_ := -INF
	for s: Vector2 in [Vector2.ZERO, w * (hb + 0.35), -w * (hb + 0.35)]:
		var q := c + s
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, lo + 0.45, q.y), Vector3(q.x, lo - 2.0, q.y), 1))
		if not hit.is_empty() and hit.normal.y > 0.5:
			floor_ = maxf(floor_, hit.position.y)
	if floor_ == -INF:
		return [-999.0, -1.0]
	var land: float = _main.terrain.surface_at(c.x, c.y)
	var upstairs: bool = land > -0.2 and floor_ > land + 1.5 # tầng trên, mái nhà
	if upstairs or lo > floor_ + 1.2 or hi < floor_ + 0.85 or hi - maxf(lo, floor_) < 0.5:
		return [floor_, -1.0]
	var pts: Array[Vector2] = []
	if hb > 0.3: # khối dày: đi quanh mép
		var na := ceili(ha * 2.0 / 0.6)
		var nb := ceili(hb * 2.0 / 0.6)
		for e: float in [-1.0, 1.0]:
			for j in na:
				pts.append(c + u * ((j + 0.5) / na * 2.0 - 1.0) * ha + w * e * hb)
			for j in nb:
				pts.append(c + w * ((j + 0.5) / nb * 2.0 - 1.0) * hb + u * e * ha)
	else:
		var m := maxi(1, ceili(ha * 2.0 / 0.5))
		for j in m:
			pts.append(c + u * ((j + 0.5) / m * 2.0 - 1.0) * ha)
	var y := clampf(floor_ + 0.95, lo, hi)
	var got := 0
	for q in pts:
		for e: float in [0.0, 0.13, -0.13]: # cầu nằm đúng trên mặt lưới thì không báo chạm
			_ball.transform.origin = Vector3(q.x + w.x * e, y, q.y + w.y * e)
			if not _space.intersect_shape(_ball, 1).is_empty():
				got += 1
				break
	return [floor_, float(got) / pts.size()]
