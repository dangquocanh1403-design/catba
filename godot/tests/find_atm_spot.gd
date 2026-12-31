extends SceneTree
## Tìm chỗ trống, bằng phẳng để đặt cây ATM gần các điểm cho trước: không đè nhà, cây, cột, lòng đường, lối người đi, trạm xe buýt.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/find_atm_spot.gd -- --new-bag

## [tên, x, z Godot, bán kính tìm, nửa ngang, nửa sâu]
var _want := []
var _main: Node
var _up := 5.0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _run() -> void:
	for i in 5:
		await physics_frame
	var ll := func(lat: float, lon: float) -> Vector2:
		var g: PackedFloat64Array = Geo_.utm_to_game(Geo_.lonlat_to_utm(PackedFloat64Array([lon, lat])))
		return Vector2(g[0], -g[1])
	# [tên, chỗ, bán kính, nửa ngang, nửa sâu, chỉ nhận chỗ có vật cứng sau lưng, cao độ nền nếu biết (để không leo lên mái)]
	_want = [["agribank_cang", ll.call(20.7250616, 107.0484045), 14.0, 1.9, 1.3], ["agribank_cai_beo", ll.call(20.7311552, 107.0510765), 30.0, 0.65, 0.6],
		["saigonbank", ll.call(20.7214742, 107.0514354), 30.0, 0.65, 0.6]]
	for s: Dictionary in BagWorld.STANDS:
		if s.id in ["cho_cong", "xang69", "benh_vien", "ben_beo", "cai_vieng", "vuon", "cat_co_3", "gia_luan"]:
			_want.append([s.id, Vector2(s.at.x, s.at.z), 30.0, 0.65, 0.6, s.id != "ben_beo", s.at.y])
	_want.append(["xanh", Vector2(46.5, 511.7), 60.0, 0.65, 0.6, true, 2.1])
	for a in OS.get_cmdline_user_args(): # --only=cho_cong,vuon
		if a.begins_with("--only="):
			_want = _want.filter(func(q: Array) -> bool: return q[0] in a.trim_prefix("--only=").split(","))
	var lines := []
	for w: Dictionary in _main.traffic.crowd._people:
		lines.append(w.path)
	print("tuyến người đi: ", lines.size())
	var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	for q: Array in _want:
		var c: Vector2 = q[1]
		var y0: float = q[6] if q.size() > 6 else _main.terrain.height_at(c.x, c.y)
		_up = 1.8 if q.size() > 6 else 5.0
		if _main.terrain.bay != null and _main.terrain.bay.material != null:
			_main.terrain.bay.follow(Vector3(c.x, y0, c.y), 0.0)
		_main.player.global_position = Vector3(c.x, y0 + 30.0, c.y)
		_main.solids.follow(_main.player.global_position)
		await physics_frame
		await physics_frame
		var ways := lines.filter(func(l: PackedVector3Array) -> bool: return Array(l).any(func(v: Vector3) -> bool: return Vector2(v.x, v.z).distance_to(c) < 90.0))
		var found := []
		var r := 0.0
		while r <= float(q[2]) and found.size() < 80:
			for k in maxi(1, int(TAU * r / 1.0)):
				var a := TAU * k / maxf(1.0, int(TAU * r / 1.0))
				var p := c + Vector2(cos(a), sin(a)) * r
				if _main._road_dist(p) < maxf(q[3], q[4]) + 0.4 or _main._road_dist(p) == INF:
					continue
				for t in 16:
					var yaw := TAU * t / 16.0
					var got := _try(space, p, yaw, q[3], q[4], y0)
					if not is_nan(got):
						var near_path := INF
						var into := p + Vector2(sin(yaw), cos(yaw)) * 0.5
						for l: PackedVector3Array in ways:
							for i in l.size():
								var m := l[i]
								var n := l[mini(i + 1, l.size() - 1)]
								near_path = minf(near_path, Geometry2D.get_closest_point_to_segment(into, Vector2(m.x, m.z), Vector2(n.x, n.z)).distance_to(into))
						if near_path < maxf(q[3], q[4]) + 0.7:
							continue
						# điểm: gần chỗ muốn, lưng tựa vật cứng, mặt quay ra đường
						var back := Vector3(sin(yaw), 0, cos(yaw))
						var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, got + 1.2, p.y), Vector3(p.x, got + 1.2, p.y) - back * (float(q[4]) + 1.0)))
						if q.size() > 5 and q[5] and wall.is_empty():
							continue
						var front: float = _main._road_dist(p + Vector2(back.x, back.z) * 2.0)
						found.append([r + (0.0 if not wall.is_empty() else 5.0) + (front - _main._road_dist(p)) * 1.5, p, got, rad_to_deg(yaw), not wall.is_empty(), _main._road_dist(p)])
			r += 1.0
		found.sort_custom(func(m: Array, n: Array) -> bool: return m[0] < n[0])
		print("== %s quanh %s: %d chỗ" % [q[0], c, found.size()])
		var shown := []
		for f: Array in found:
			if shown.size() < 4 and shown.all(func(s: Vector2) -> bool: return s.distance_to(f[1]) > 2.0):
				shown.append(f[1])
				print("   at Vector3(%.2f, %.3f, %.2f) turn %.1f  tựa %s  cách đường %.1f" % [f[1].x, f[2], f[1].y, f[3], f[4], f[5]])
	quit()


var Geo_: Node:
	get: return root.get_node("Geo")


## Mặt nền nếu đặt được, NAN nếu không. Mặt máy quay về +z của khung.
func _try(space: PhysicsDirectSpaceState3D, p: Vector2, yaw: float, hw: float, hd: float, y0: float) -> float:
	var b := Basis(Vector3.UP, yaw)
	var lo := INF
	var hi := -INF
	for o: Vector3 in [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(-hw, 0, hd), Vector3(hw, 0, hd), Vector3(0, 0, 0), Vector3(-hw * 0.5, 0, hd + 1.0), Vector3(hw * 0.5, 0, hd + 1.0)]:
		var w := Vector3(p.x, y0, p.y) + b * o
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(w + Vector3.UP * _up, w + Vector3.DOWN * 5.0))
		if hit.is_empty() or hit.normal.y < 0.985:
			return NAN
		lo = minf(lo, hit.position.y)
		hi = maxf(hi, hit.position.y)
		if hi - lo > 0.09:
			return NAN
	var o := PhysicsShapeQueryParameters3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(hw * 2.0 + 0.1, 2.6, hd * 2.0 + 1.6)
	o.shape = s
	o.transform = Transform3D(b, Vector3(p.x, hi + 1.45, p.y) + b * Vector3(0, 0, 0.8))
	return hi if space.intersect_shape(o, 1).is_empty() else NAN
