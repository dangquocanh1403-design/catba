extends SceneTree
## Tìm chỗ đầu nhân vật chui qua trần, mái, gầm cầu thang (hình vẽ có mà va chạm không có) trên mọi lối đi khai báo (walk_paths).
## Chạy: godot --headless --path . -s res://tests/check_heads.gd   (khoảng 1 phút)

var _main: Node
var _f := 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _physics_process(_d: float) -> bool:
	_f += 1
	if _f < 5:
		return false
	var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	var runs := []
	var meshes := []
	for n: Node in [_main] + _main.find_children("*", "", true, false):
		if "walk_paths" in n:
			runs.append_array(n.walk_paths)
		var mi := n as MeshInstance3D
		if mi and mi.mesh and mi.is_visible_in_tree() and not (str(mi.name).begins_with("FineFar") or str(mi.name).begins_with("FineShade") or str(mi.name).begins_with("Coast") or str(mi.name).begins_with("Xa_")) and not str(mi.get_path()).contains("Player"): # lưới xa, lưới đổ bóng của đất không hiện khi đứng gần
			meshes.append([mi, mi.global_transform * mi.get_aabb(), null, mi.global_transform.affine_inverse()])
	var bad := 0
	var spots := 0
	var seen := {}
	for w: Array in runs:
		if seen.has(w[1]):
			continue
		seen[w[1]] = true
		var path: PackedVector3Array = Solids.dodge(w[1], 0.42) # vòng qua cột, thùng rác đứng trên lối, như tests/check_catco.gd
		if path.size() < 2:
			continue
		var box := AABB(path[0], Vector3.ZERO)
		for p in path:
			box = box.expand(p)
		box = box.grow(1.0)
		box.size.y += 2.0
		var near := meshes.filter(func(m: Array) -> bool: return (m[1] as AABB).intersects(box))
		var hits := {}
		for i in path.size() - 1:
			var steps := maxi(1, ceili(path[i].distance_to(path[i + 1]) / 0.25))
			for k in steps:
				var p := path[i].lerp(path[i + 1], float(k) / steps)
				var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p - Vector3.UP * 0.8))
				if g.is_empty():
					continue
				spots += 1
				var a := (g.position as Vector3) + Vector3.UP * 0.95
				var b := (g.position as Vector3) + Vector3.UP * 1.7
				for m: Array in near:
					if not (m[1] as AABB).intersects_segment(a, b):
						continue
					if m[2] == null:
						m[2] = (m[0] as MeshInstance3D).mesh.generate_triangle_mesh()
					if m[2] == null:
						continue
					var hit: Dictionary = (m[2] as TriangleMesh).intersect_segment(m[3] * a, m[3] * b)
					if not hit.is_empty():
						var key := str(m[0].get_path()).trim_prefix("/root/Main/")
						if not hits.has(key):
							hits[key] = [0, (m[0] as MeshInstance3D).global_transform * (hit.position as Vector3), g.position]
						hits[key][0] += 1
		for key: String in hits:
			bad += 1
			print("  LỖI đầu chui qua %s, lối %s: %d điểm, chỗ đầu tiên %.2v (sàn %.2f)" % [key, w[0], hits[key][0], hits[key][1], hits[key][2].y])
	print("CHECK đầu: %d lối, %d điểm, lỗi %d" % [seen.size(), spots, bad])
	quit()
	return true
