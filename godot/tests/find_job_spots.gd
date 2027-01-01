extends SceneTree
## Dò chỗ cho hệ thống nghề: ruộng lúa phẳng, trống ở các xã; chỗ câu cá, điểm thu mua ở Bến Bèo; chỗ đặt cột điện hỏng. In ra để chép vào data/jobs.json.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/find_job_spots.gd -- --new-bag [--part=ruong|ca|cot|toa]

const HALF := Vector2(14.0, 9.0) # nửa thửa ruộng
var _main: Node
var _part := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			_part = a.trim_prefix("--part=")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _at(p: Vector3) -> void:
	if _main.terrain.bay != null and _main.terrain.bay.material != null:
		_main.terrain.bay.follow(p, 0.0)
	_main.player.global_position = p + Vector3.UP * 30.0
	_main.solids.follow(_main.player.global_position)
	for i in 3:
		await physics_frame


func _ray(p: Vector2, top: float, bottom: float) -> Dictionary:
	return _main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.y), Vector3(p.x, bottom, p.y)))


func _trees(p: Vector2, r: float) -> int:
	var n := 0
	for x in range(floori((p.x - r) / 48.0), floori((p.x + r) / 48.0) + 1):
		for z in range(floori((p.y - r) / 48.0), floori((p.y + r) / 48.0) + 1):
			var w: PackedFloat32Array = Solids._wood.get(Vector2i(x, z), PackedFloat32Array())
			for i in range(0, w.size(), 5):
				if Vector2(w[i], w[i + 2]).distance_to(p) < r:
					n += 1
	return n


func _run() -> void:
	for i in 5:
		await physics_frame
	var nav: Navigator = _main.guide.nav
	if _part == "":
		for l: Dictionary in _main.locations:
			print("ĐỊA DANH %s | %s | %s" % [l.get("id", ""), l.name, l.game])
	if _part in ["", "ruong"]:
		for f: Array in JobSites.FIELDS.slice(0, 5):
			await _field(f[0], {"id": f[0], "game": [f[1].x, -f[1].z]}, nav)
	if _part in ["", "toa"]:
		await _lot(nav)
	if _part in ["", "ca"]:
		await _shore()
	if _part in ["", "cot"]:
		await _poles(nav)
	quit()


func _field(title: String, loc: Dictionary, nav: Navigator) -> void:
	var c := Vector2(loc.game[0], -float(loc.game[1]))
	var found := []
	var seen := {}
	for id in nav.astar.get_point_ids():
		var q := nav.astar.get_point_position(id)
		if q.distance_to(c) > 900.0 or nav.astar.get_point_connections(id).is_empty():
			continue
		var other := nav.astar.get_point_position(nav.astar.get_point_connections(id)[0])
		var along := (other - q).normalized()
		for side: float in [-1.0, 1.0]:
			for off: float in [16.0, 24.0, 34.0, 46.0, 60.0, 76.0]:
				var p := q + Vector2(-along.y, along.x) * side * off
				var key := Vector2i(p / 8.0)
				if seen.has(key):
					continue
				seen[key] = true
				var lo := INF
				var hi := -INF
				for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					for z: float in [-1.0, 0.0, 1.0]:
						var w: Vector2 = p + along * x * HALF.x + Vector2(-along.y, along.x) * z * HALF.y
						var y: float = _main.terrain.surface_at(w.x, w.y)
						lo = minf(lo, y)
						hi = maxf(hi, y)
				if lo < 1.2 or hi - lo > 1.6 or _main._road_dist(p) == INF:
					continue
				found.append([hi - lo + p.distance_to(c) * 0.0006, p, rad_to_deg(atan2(along.x, along.y)) + 90.0, hi - lo])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	print("== ruộng %s quanh %s (%s): %d chỗ phẳng" % [title, loc.id, c, found.size()])
	var shown: Array[Vector2] = []
	for g: Array in JobSites.FIELDS:
		shown.append(Vector2(g[1].x, g[1].z))
	var base := shown.size()
	var tried := 0
	for f: Array in found:
		var p: Vector2 = f[1]
		if shown.size() >= base + 5 or tried > 90:
			break
		if shown.any(func(s: Vector2) -> bool: return s.distance_to(p) < 33.5):
			continue
		tried += 1
		await _at(Vector3(p.x, _main.terrain.surface_at(p.x, p.y), p.y))
		var b := Basis(Vector3.UP, deg_to_rad(f[2]))
		var lo := INF
		var hi := -INF
		for x in range(-3, 4):
			for z in range(-2, 3):
				var w := b * Vector3(x * HALF.x / 3.0, 0, z * HALF.y / 2.0)
				var hit := _ray(p + Vector2(w.x, w.z), _main.terrain.surface_at(p.x, p.y) + 8.0, -3.0)
				lo = minf(lo, hit.position.y if not hit.is_empty() else -99.0)
				hi = maxf(hi, hit.position.y if not hit.is_empty() else -99.0)
		if hi - lo > 1.7:
			continue
		var s := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(HALF.x * 2.0 + 1.0, 2.0, HALF.y * 2.0 + 1.0)
		s.shape = box
		s.transform = Transform3D(b, Vector3(p.x, hi + 1.2, p.y))
		var hits: int = _main.get_world_3d().direct_space_state.intersect_shape(s, 4).size()
		if hits > 0:
			continue
		shown.append(p)
		print("   RUONG %s at [%.1f, %.2f, %.1f] turn %.1f cao %.2f..%.2f cây %d cách đường %.0f" % [title, p.x, hi, p.y, f[2], lo, hi, _trees(p, 13.0), _main._road_dist(p)])


func _shore() -> void:
	var c := Vector2(1126.9, -501.8)
	await _at(Vector3(c.x, 4.0, c.y))
	var shown: Array[Vector2] = []
	for r in range(2, 140, 2):
		for k in int(TAU * r / 3.0):
			var a := TAU * k / float(int(TAU * r / 3.0))
			var p := c + Vector2(cos(a), sin(a)) * r
			var hit := _ray(p, 7.0, -3.0)
			if hit.is_empty() or hit.normal.y < 0.98 or hit.position.y < 0.6 or hit.position.y > 4.5:
				continue
			for t in 8:
				var out := Vector2.from_angle(TAU * t / 8.0)
				if range(2, 12, 2).all(func(d: int) -> bool:
					var h := _ray(p + out * d, 5.0, -6.0)
					return h.is_empty() or h.position.y < -0.8) and _free(p, hit.position.y):
					if shown.all(func(s: Vector2) -> bool: return s.distance_to(p) > 9.0) and shown.size() < 24:
						shown.append(p)
						print("   CAU at [%.2f, %.2f, %.2f] nhìn %.0f độ, cách %d" % [p.x, hit.position.y, p.y, rad_to_deg(atan2(-out.x, -out.y)), r])
					break
	for b: Node3D in _main.ben_beo.boats:
		print("   THUYEN ", b.global_position)


func _free(p: Vector2, y: float, r := 0.35) -> bool:
	var s := PhysicsShapeQueryParameters3D.new()
	var box := CylinderShape3D.new()
	box.radius = r
	box.height = 1.6
	s.shape = box
	s.transform.origin = Vector3(p.x, y + 1.0, p.y)
	return _main.get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty()


func _poles(nav: Navigator) -> void:
	for id: String in ["xanh-square", "cho-cat-ba", "to-dan-pho-3", "truong-thpt-cat-ba", "benh-vien-cat-ba", "cong-an-cat-hai", "khu-khe-sau", "tung-thu", "cai-gia", "ben-beo", "cay-xang-69", "xuan-dam", "lang-gia-luan", "tru-so-vuon-quoc-gia", "cai-vieng"]:
		for l: Dictionary in _main.locations:
			if l.get("id", "") != id:
				continue
			var c := Vector2(l.game[0], -float(l.game[1]))
			await _at(Vector3(c.x, _main.terrain.surface_at(c.x, c.y), c.y))
			var ids := Array(nav.astar.get_point_ids()).filter(func(i: int) -> bool: return nav.astar.get_point_position(i).distance_to(c) < 160.0 and not nav.astar.get_point_connections(i).is_empty())
			ids.sort_custom(func(a: int, b: int) -> bool: return nav.astar.get_point_position(a).distance_to(c) < nav.astar.get_point_position(b).distance_to(c))
			var n := 0
			for i: int in ids:
				var q := nav.astar.get_point_position(i)
				var along := (nav.astar.get_point_position(nav.astar.get_point_connections(i)[0]) - q).normalized()
				for off: float in [4.5, 5.5, 7.0, -4.5, -5.5, -7.0]:
					var p := q + Vector2(-along.y, along.x) * off
					var d: float = _main._road_dist(p)
					if n >= 1 or d == INF or d < 0.6:
						continue
					var y: float = _main.terrain.surface_at(p.x, p.y)
					var hit := _ray(p, y + 9.0, y - 2.0)
					if hit.is_empty() or absf(hit.position.y - y) > 0.5 or hit.normal.y < 0.97 or _trees(p, 2.0) > 0 or not _free(p, hit.position.y, 1.0):
						continue
					n += 1
					print("   COT %s at [%.2f, %.2f, %.2f] turn %.0f" % [id, p.x, hit.position.y, p.y, rad_to_deg(atan2(along.x, along.y))])


## Lô đất trống 17 x 13 m ở trung tâm, mặt tiền quay ra đường.
func _lot(nav: Navigator) -> void:
	for c: Vector2 in [Vector2(46, 512), Vector2(212, 351), Vector2(-100, 30), Vector2(120, 430), Vector2(-60, 800)]:
		var n := 0
		await _at(Vector3(c.x, 3.0, c.y))
		for r in range(0, 180, 4):
			for k in maxi(1, int(TAU * r / 5.0)):
				if n >= 4:
					break
				var p := c + Vector2.from_angle(TAU * k / maxf(1.0, int(TAU * r / 5.0))) * r
				if _main._road_dist(p) == INF or _main._road_dist(p) < 6.5 or _main._road_dist(p) > 30.0:
					continue
				var road := nav.astar.get_point_position(nav.astar.get_closest_point(p))
				var out := (road - p).normalized()
				var b := Basis(Vector3.UP, atan2(out.x, out.y))
				var lo := INF
				var hi := -INF
				var y: float = _main.terrain.surface_at(p.x, p.y)
				var ok := true
				for x: float in [-8.5, -4.0, 0.0, 4.0, 8.5]:
					for z: float in [-6.5, 0.0, 6.5, 9.0]:
						var w := b * Vector3(x, 0, z)
						var q := p + Vector2(w.x, w.z)
						if _main._road_dist(q) == INF or _main._road_dist(q) < 0.3:
							ok = false
							break
						var hit := _ray(q, y + 12.0, y - 4.0)
						if hit.is_empty():
							ok = false
							break
						lo = minf(lo, hit.position.y)
						hi = maxf(hi, hit.position.y)
				if not ok or hi - lo > 0.5:
					continue
				var s := PhysicsShapeQueryParameters3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(17.4, 6.0, 13.4)
				s.shape = box
				s.transform = Transform3D(b, Vector3(p.x, hi + 3.2, p.y))
				if not _main.get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty() or _trees(p, 9.0) > 0:
					continue
				var walkers := 0
				for w: Dictionary in _main.traffic.crowd._people:
					for v: Vector3 in w.path:
						if Vector2(v.x, v.z).distance_to(p) < 10.0:
							walkers += 1
				n += 1
				print("   TOA at [%.2f, %.2f..%.2f, %.2f] turn %.1f cách đường %.1f, người đi qua %d" % [p.x, lo, hi, p.y, rad_to_deg(b.get_euler().y), _main._road_dist(p), walkers])
