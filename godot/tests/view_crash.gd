extends SceneTree
## Chụp các cú va chạm trên map thật, có giao diện và camera của người chơi (cột đèn, xe đậu, tường nhà, xe máy văng người).
## Chạy: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/view_crash.gd -- --new-bag --no-animals --time=10:00 --out=/tmp/va_map [--only=tên]
var _m: Node
var _p: Player
var _out := "/tmp/va_map"
var _only := ""
## [tên ảnh, địa danh, kiểu xe, đích: LampColliders | xe | nha, tốc độ m/s, [giây sau va chạm chụp], xoay camera (độ)]
const SCENES := [
	["cot-den", "town", "oto_bon_cua", "LampColliders", 21.0, [0.35, 2.0], 125.0],
	["xe-dau", "town", "oto_gam_cao", "xe", 24.0, [0.3, 2.2], 120.0],
	["xe-may", "town", "xe_so", "xe", 18.0, [0.25, 0.7, 2.6], 100.0],
	["tuong", "town", "oto_bon_cua", "nha", 33.0, [0.15, 2.5], 130.0],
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


func _hit(a: Vector3, b: Vector3, skip: Array[RID]) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = skip
	return _m.get_world_3d().direct_space_state.intersect_ray(q)


## Chỗ xuất phát cách đích 14-20 m, đường trống, đất gần phẳng: [vị trí, hướng].
func _runway(kind: String, skip: Array[RID]) -> Array:
	var goals := []
	var here := _p.global_position
	if kind == "nha":
		for k in 40:
			goals.append(here + Vector3(cos(k * 1.7), 0, sin(k * 1.7)) * (4.0 + k))
	else:
		var body: Node = _m.find_child("LampColliders", true, false) if kind == "LampColliders" else null
		for s: Node3D in body.get_children() if body else _m.street.find_children("*", "CollisionShape3D", true, false):
			if s.has_meta("smash") and s.global_position.distance_to(here) < 400.0:
				goals.append(s.global_position)
		goals.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(here) < b.distance_to(here))
	for g: Vector3 in goals:
		for k in 24:
			var d := Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0))
			var start := g - d * 17.0
			var y: float = _m.terrain.height_at(start.x, start.z)
			start.y = y
			var y2: float = _m.terrain.height_at(g.x, g.z)
			if absf(y - y2) > 0.5 or y < _p.sea_level + 0.5 or _m._road_dist(Vector2(start.x, start.z)) > -1.0:
				continue
			var ok := true
			var first := {}
			for side in [-0.85, 0.0, 0.85]:
				var o: Vector3 = start + d.cross(Vector3.UP) * side + Vector3.UP * 0.8
				if not _hit(o + Vector3.UP * 9.0, o, skip).is_empty():
					ok = false
				var h := _hit(o - d * 3.0, o + d * (34.0 if kind == "nha" else 17.6), skip)
				if side == 0.0:
					first = h
				elif not h.is_empty() and h.position.distance_to(o) < 13.0:
					ok = false
			if not ok or first.is_empty() or first.position.distance_to(start) < 13.0:
				continue
			var shape: Object = first.collider.shape_owner_get_owner(first.collider.shape_find_owner(first.shape))
			if (kind == "nha") == shape.has_meta("smash") or absf(first.normal.dot(d)) < 0.8:
				continue
			if kind == "nha" and _m.terrain.is_ancestor_of(first.collider):
				continue
			return [start, d]
	return []


func _run() -> void:
	await _wait(0.2)
	_p = _m.player
	for s: Array in SCENES:
		if _only != "" and s[0] != _only:
			continue
		_m.teleport(s[1])
		await _wait(1.5)
		var v: Vehicle = null
		for c: Vehicle in _m.fleet.cars:
			if c.kind == s[2] and (v == null or c.global_position.distance_to(_p.global_position) < v.global_position.distance_to(_p.global_position)):
				v = c
		var way := _runway(s[3], [v.get_rid(), _p.get_rid()])
		if way.is_empty():
			print("ảnh ", s[0], ": không tìm được đường chạy")
			continue
		v.global_transform = Transform3D(Basis.looking_at(way[1], Vector3.UP), way[0] + Vector3.UP * 0.3)
		v.settled = false
		_p.global_position = v.to_global(Vector3(-v.spec.half.x - 0.6, 0.4, 0.3))
		_p.velocity = Vector3.ZERO
		await _wait(0.6)
		v.board(_p)
		var n := 0
		while v.state != Vehicle.DRIVING and n < 600:
			n += 1
			await physics_frame
		_p.gear.finish()
		var was := v.damage.body
		v.speed = s[4]
		Input.action_press("move_forward")
		n = 0
		while v.damage.body >= was and _p.riding == v and n < 240:
			n += 1
			await physics_frame
		Input.action_release("move_forward")
		print("ảnh ", s[0], " va sau ", n, " khung ở ", v.global_position, " thân xe ", int(v.damage.body), " máy ", int(v.damage.engine), " máu ", int(_p.vitals.health))
		var past := 0.0
		for t: float in s[5]:
			await _wait(t - past)
			past = t
			_p.cam_distance = maxf(6.0, float(v.spec.cam))
			_p.yaw = atan2(-way[1].x, -way[1].z) + deg_to_rad(s[6])
			_p.pitch = -0.2
			_p.look_age = 0.0
			_p.snap_camera()
			_p._probe_camera()
			_p.snap_camera()
			await physics_frame
			_m._update_hud()
			RenderingServer.render_loop_enabled = true
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [_out, s[0], int(t * 100.0)], 0.92)
		if _p.riding:
			_p.riding.release()
		_p.stand_now()
	quit()
