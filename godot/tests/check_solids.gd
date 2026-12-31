extends SceneTree
## Nhà, cây, cột, biển báo phải chặn được người và xe (scripts/solids.gd), mà không bịt lối đi, xe đỗ, điểm đứng.
## Chạy: godot --headless --path . -s res://tests/check_solids.gd   (khoảng 1 phút)
## Sai "đi xuyên": đẩy thân nhân vật qua vật mà không bị chặn. Sai "vướng": vật chắn lên tuyến người đi bộ, xe đỗ, địa danh, tim đường.

var _main: Node
var _frames := 0
var _bad := 0
var _space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _physics_process(_delta: float) -> bool:
	_frames += 1
	if _frames < 5 or not _main.built:
		return false
	for key: Vector2i in Solids._wood:
		if key.x % 2 == 0 or absi(key.x) < 26 and absi(key.y) < 30: # quanh thị trấn thì đủ, nơi khác nửa số ô
			if not Solids._live.has(key):
				_main.solids.grow(key)
	_space = root.get_world_3d().direct_space_state
	_through()
	_bodies()
	_clear()
	if not _main.solids.stale.is_empty():
		_bad += 1
		print("  LỖI solids.json cũ so với map: %d lưới, chạy lại tools/solids.py" % _main.solids.stale.size())
	print("CHECK vật đặc: %d thân cây, %d khối, lỗi %d" % [_main.solids.trunk_count, _main.solids.part_count, _bad])
	quit()
	return true


func _shapes() -> Array: # [thân tĩnh, biến đổi, hình]
	var out := []
	for body: StaticBody3D in _main.solids.get_children():
		for id in body.get_shape_owners():
			out.append([body, body.shape_owner_get_transform(id), body.shape_owner_get_shape(id, 0)])
	return out


## Đẩy thân nhân vật ngang qua từng vật từ bốn phía.
func _through() -> void:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.5
	var tested := 0
	var open := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 82
	for s: Array in _shapes():
		if s[2] is ConcavePolygonShape3D or (s[2] is CylinderShape3D and rng.randf() > 0.04):
			continue
		var at: Transform3D = s[1]
		var half: Vector3 = (s[2] as BoxShape3D).size * 0.5 if s[2] is BoxShape3D else Vector3(s[2].radius, s[2].height * 0.5, s[2].radius)
		for k in 2:
			var d := at.basis.x if k == 0 else at.basis.z
			var far: float = (half.x if k == 0 else half.z) + 0.6
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.collision_mask = 1
			q.transform.origin = at.origin - d * far + Vector3.UP * (0.9 - half.y + 0.3)
			if not _space.intersect_shape(q, 1).is_empty():
				continue # phía này đã có tường, dốc
			q.motion = d * far * 2.0
			tested += 1
			if _space.cast_motion(q)[0] > 0.99:
				open += 1
				if open < 6:
					print("  LỖI đi xuyên được: %s (%.1f, %.1f)" % [s[0].name, at.origin.x, at.origin.z])
	_bad += open
	print("  đẩy thử %d lượt, lọt %d" % [tested, open])


## Thân thật của nhân vật và một ô tô, với lớp va chạm thật của chúng, lao vào gốc cây.
func _bodies() -> void:
	var car: Vehicle = null
	for v: Vehicle in _main.fleet.cars:
		if v.kind == "oto_bon_cua":
			car = v
	var n := [0, 0]
	var open := [0, 0]
	for s: Array in _shapes():
		if not s[2] is CylinderShape3D or hash(s[1].origin) % 60:
			continue
		for k in 2:
			var who: PhysicsBody3D = [_main.player, car][k]
			var far: float = [1.2, 4.2][k]
			var from := Transform3D(Basis.IDENTITY, s[1].origin + Vector3(0, -s[2].height * 0.5 + 0.5, far))
			if who.test_move(from, Vector3.ZERO):
				continue
			n[k] += 1
			var step := Vector3(0, 0, -[0.12, 0.6][k]) # quãng một khung hình: chạy nhanh 7 m/s, xe 130 km/h
			var stopped := false
			for i in ceili(far * 2.0 / -step.z):
				if who.test_move(from.translated(step * i), step):
					stopped = true
					break
			if not stopped:
				open[k] += 1
				if open[k] < 5:
					print("  LỖI lọt: %s gốc cây %s, bán kính %.2f, cao %.1f" % [who.name, s[1].origin, s[2].radius, s[2].height])
	_bad += open[0] + open[1]
	print("  lao vào gốc cây: nhân vật %d lượt lọt %d, ô tô %d lượt lọt %d" % [n[0], open[0], n[1], open[1]])


func _hit(at: Vector3, radius: float) -> String:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	q.transform.origin = at
	for h: Dictionary in _space.intersect_shape(q, 8):
		if h.collider is Node and h.collider.get_parent() == _main.solids:
			return str(h.collider.name)
	return ""


func _say(what: String, list: Array) -> void:
	_bad += list.size()
	print("  vướng %s: %d" % [what, list.size()])
	for l: String in list.slice(0, 14):
		print("    ", l)


func _clear() -> void:
	var list := []
	for c: Node in _main.get_children():
		if not c is Crowd or c.name == &"Bathers": # người tắm biển không có va chạm, nằm cạnh gốc dừa cũng được
			continue
		for p: Dictionary in c._people:
			var path: PackedVector3Array = p.path
			for i in path.size():
				var a := path[i]
				var b := path[mini(i + 1, path.size() - 1)]
				var n := maxi(1, ceili(a.distance_to(b) / 0.4))
				var name_ := ""
				for k in n:
					var at := a.lerp(b, float(k) / n)
					name_ = _hit(at + Vector3.UP * 0.95, 0.12)
					if name_ != "":
						list.append("%s (%.2f, %.2f)" % [name_, at.x, at.z])
						break
				if name_ != "":
					break
	_say("người đi bộ", list)
	list = []
	for v: Vehicle in _main.fleet.cars:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = v._hull_col.shape
		q.transform = v.global_transform
		q.collision_mask = 1
		q.exclude = [v.get_rid()]
		for h: Dictionary in _space.intersect_shape(q, 8):
			if h.collider is Node and h.collider.get_parent() == _main.solids:
				list.append("%s %s (%.1f, %.1f)" % [v.kind, h.collider.name, v.global_position.x, v.global_position.z])
	_say("xe đỗ", list)
	list = []
	for loc: Dictionary in _main.locations:
		var g := Vector3(loc.game[0], 0.0, -float(loc.game[1])) # tọa độ game: z bắc
		var name_ := _hit(Vector3(g.x, _main.terrain.surface_at(g.x, g.z) + 1.0, g.z), 0.35)
		if name_ != "":
			list.append("%s %s" % [loc.id, name_])
	_say("địa danh", list)
	list = []
	for s: Array in _shapes():
		if s[2] is ConcavePolygonShape3D:
			continue
		var p := Vector2(s[1].origin.x, s[1].origin.z)
		var d: float = _main._road_dist(p)
		var under := _space.intersect_ray(PhysicsRayQueryParameters3D.create(s[1].origin + Vector3.RIGHT * 0.9, s[1].origin + Vector3(0.9, -9.0, 0.0), 1))
		if d < -1.5 and not under.is_empty() and _main.get_node("Roads").is_ancestor_of(under.collider): # roads.png còn vết đường OSM cũ ở Phố Cái Bèo
			list.append("%s (%.1f, %.1f) %.1f m" % [s[0].name, p.x, p.y, d])
	_say("lòng đường (sâu quá 1,5 m)", list)
	list = []
	for r: Variant in [_main.coast] + _main.island_roads: # đường ngoài thị trấn: tim đường
		if r == null:
			continue
		var pts: PackedVector3Array = r._pt
		for i in range(0, pts.size(), 1):
			for e: float in [-1.6, 0.0, 1.6]:
				var side := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).cross(Vector3.UP).normalized()
				var name_ := _hit(pts[i] + side * e + Vector3.UP * 1.0, 0.7)
				if name_ != "":
					list.append("%s %s (%.1f, %.1f)" % [r.name, name_, pts[i].x, pts[i].z])
					break
	_say("đường ngoài thị trấn", list)
