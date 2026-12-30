extends SceneTree
## Quét hàng rào, lan can, tường, đồ vật chặn ngang lối đi trên cả đảo: mọi đường, ngõ, lối dạo vẽ trên bản đồ và mọi tuyến đi thử (walk_paths).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_fences.gd [-- --share=k/n] [--wide] [--out=tệp.json]
## Ở mỗi mét, chia bề ngang thành các làn 0,4 m và bắn tia ngang ở độ cao 0,5 và 1,0 m. "CHẶN": không còn làn nào đi lọt. --wide: báo thêm chỗ bị lấn quá nửa.

const LANE := 0.4
const BODY := 0.34
const HIGH := [0.5, 1.0]

var _main: Node
var _f := 0
var _space: PhysicsDirectSpaceState3D
var _found := []


func _initialize() -> void:
	root.disable_3d = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _physics_process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		RenderingServer.render_loop_enabled = false
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if _f == 3 and args.has("visual"):
		_solid_pictures(_main)
	if _f < 6:
		return false
	_space = _main.get_world_3d().direct_space_state
	var jobs := [] # [tên, điểm, bề rộng, đã có cao độ]
	var lines: Array = _main.hud.map.lines
	for k in lines.size():
		var pts := PackedVector3Array()
		for p: Vector2 in lines[k][0]:
			pts.append(Vector3(p.x, 0, p.y))
		jobs.append(["đường %d" % k, pts, float(lines[k][1]), false])
	for r: Array in _paths(_main, {}):
		jobs.append([r[0], r[1], 0.9, true])
	var kn := str(args.get("share", "0/1")).split("/")
	var t0 := Time.get_ticks_msec()
	var metres := 0.0
	for k in jobs.size():
		if k % int(kn[1]) == int(kn[0]):
			metres += _scan(jobs[k], args.has("wide"))
	print("CHECK hàng rào: %d tuyến, %.1f km, %d chỗ, %d ms" % [jobs.size(), metres / 1000.0, _found.size(), Time.get_ticks_msec() - t0])
	if args.has("out"):
		var f := FileAccess.open(str(args.out), FileAccess.WRITE)
		f.store_string(JSON.stringify(_found))
	quit(1 if _found.any(func(x: Dictionary) -> bool: return x.kind == "CHẶN") else 0)
	return true


## --visual: biến mọi khối nhìn thấy (trừ đất, đường, nhà, cây, người, vật nuôi) thành vật cản, để bắt cả hàng rào chỉ có hình mà không có va chạm.
func _solid_pictures(n: Node) -> void:
	if str(n.name) in ["Terrain", "Roads", "Buildings", "Vegetation", "Palms", "Crowd", "Animals", "Player", "Lights", "Water", "Harbour"] or n is CharacterBody3D or n is CanvasLayer:
		return
	if n is MeshInstance3D and n.mesh != null and n.is_visible_in_tree():
		_shape_of(n, n.mesh.get_faces(), [Transform3D()])
	elif n is MultiMeshInstance3D and n.multimesh != null and n.is_visible_in_tree():
		var what := str(n.name).to_lower()
		if not ["shrub", "tree", "leaf", "grass", "palm", "bush", "flower", "crowd", "bather", "plant", "rock"].any(func(w: String) -> bool: return what.contains(w)):
			var f: PackedVector3Array = n.multimesh.mesh.get_faces()
			if f.size() < 1500:
				var at := []
				for i in n.multimesh.instance_count:
					at.append(n.multimesh.get_instance_transform(i))
				_shape_of(n, f, at)
	for c in n.get_children():
		_solid_pictures(c)


func _shape_of(n: Node3D, faces: PackedVector3Array, at: Array) -> void:
	if faces.is_empty():
		return
	var all := PackedVector3Array()
	for t: Transform3D in at:
		all.append_array(t * faces)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(all)
	var body := StaticBody3D.new()
	body.name = "HINH"
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	n.add_child(body)


func _paths(n: Node, seen: Dictionary) -> Array:
	var out := []
	if "walk_paths" in n:
		for w: Array in n.walk_paths:
			var key := str(w[0]) + str(w[1][0])
			if not seen.has(key):
				seen[key] = true
				out.append([n.name + "/" + str(w[0]), w[1]])
	for c in n.get_children():
		out.append_array(_paths(c, seen))
	return out


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.hit_back_faces = true
	return _space.intersect_ray(q)


## Mặt sàn dưới điểm p. Đường trên bản đồ: tính từ mặt nền; tuyến đi thử: từ cao độ có sẵn.
func _floor(p: Vector3, known: bool) -> float:
	var y: float = p.y if known else maxf(_main.terrain.surface_at(p.x, p.z), -0.25)
	var h := _ray(Vector3(p.x, y + (0.9 if known else 1.4), p.z), Vector3(p.x, y - 3.0, p.z))
	return h.position.y if not h.is_empty() and h.normal.y > 0.5 else y


func _side_hit(a: Vector3, b: Vector3) -> Dictionary:
	for h: float in HIGH:
		var r := _ray(a + Vector3.UP * h, b + Vector3.UP * h)
		if not r.is_empty() and absf(r.normal.y) < 0.6 and not r.collider is CharacterBody3D:
			return r
	return {}


func _scan(job: Array, wide: bool) -> float:
	var pts := PackedVector3Array()
	var src: PackedVector3Array = job[1]
	for i in src.size():
		if i > 0:
			var n := ceili(Vector2(src[i].x - src[i - 1].x, src[i].z - src[i - 1].z).length())
			for k in range(1, n):
				pts.append(src[i - 1].lerp(src[i], float(k) / n))
		pts.append(src[i])
	if pts.size() < 2:
		return 0.0
	var half := maxf(float(job[2]) * 0.5 - BODY, 0.0)
	var m := int(half / LANE)
	var count := 2 * m + 1
	var open := PackedByteArray()
	open.resize(count)
	open.fill(1)
	var y0 := _floor(pts[0], job[3])
	for i in range(1, pts.size()):
		var d := pts[i] - pts[i - 1]
		d.y = 0.0
		if d.length() < 0.05:
			continue
		var side := Vector3(-d.z, 0, d.x).normalized()
		var y1 := _floor(pts[i], job[3])
		if y0 < -0.6 and y1 < -0.6: # trên nước
			y0 = y1
			open.fill(1)
			continue
		var next := PackedByteArray()
		next.resize(count)
		var hits := {}
		var shut := 0
		for k in count:
			var o := side * (k - m) * LANE
			var a := Vector3(pts[i - 1].x, y0, pts[i - 1].z) + o
			var b := Vector3(pts[i].x, y1, pts[i].z) + o
			var r := _side_hit(a, b)
			if r.is_empty():
				next[k] = open[k]
			else:
				shut += 1
				var c: Node = r.collider
				hits[str(_main.get_path_to(c))] = [snappedf(r.position.x, 0.1), snappedf(-r.position.z, 0.1), snappedf(r.position.y - y1, 0.1)]
		# lách sang ngang giữa các làn
		for pass_: Array in [range(1, count), range(count - 2, -1, -1)]:
			for k: int in pass_:
				var j: int = k - 1 if pass_[0] == 1 else k + 1
				if next[k] == 0 and next[j] == 1 and count > 1:
					var a := Vector3(pts[i].x, y1, pts[i].z) + side * (j - m) * LANE
					var b := a + side * (k - j) * LANE
					if _side_hit(a, b).is_empty():
						next[k] = 1
		if not next.has(1):
			if not hits.is_empty() or open.has(1):
				_found.append({"kind": "CHẶN", "name": job[0], "w": job[2], "at": [snappedf(pts[i].x, 0.1), snappedf(-pts[i].z, 0.1), snappedf(y1, 0.1)], "hit": hits})
				print("  CHẶN %s (rộng %.1f) tại (%.1f, %.1f) cao %.1f: %s" % [job[0], job[2], pts[i].x, -pts[i].z, y1, hits])
			next.fill(1)
		elif wide and shut * 2 > count and count > 2:
			_found.append({"kind": "LẤN", "name": job[0], "w": job[2], "at": [snappedf(pts[i].x, 0.1), snappedf(-pts[i].z, 0.1), snappedf(y1, 0.1)], "hit": hits})
			print("  LẤN %s tại (%.1f, %.1f): %s" % [job[0], pts[i].x, -pts[i].z, hits])
		open = next
		y0 = y1
	return pts.size()
