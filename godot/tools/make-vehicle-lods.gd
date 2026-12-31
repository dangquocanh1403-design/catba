extends SceneTree
## Dựng bản xe nhẹ để vẽ khi ở xa (vehicles/xa/<kiểu>_1.res, _2.res) từ vehicles/*.glb: gộp mọi bộ phận vào một lưới, gom các đỉnh trong
## cùng một ô nhỏ thành một, bỏ tam giác trùng. Chạy lại mỗi khi sửa hay thêm mẫu xe:
##   godot --headless --path . -s res://tools/make-vehicle-lods.gd
## Dùng ở scripts/vehicle_models.gd (add_far).

const CELLS := [[0.13, 0.21], [0.065, 0.13]] # m: [ô tô, xe máy] x [bản vừa, bản xa]
const SKIP := ["volang", "chan_chong"]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://vehicles/xa"))
	for kind: String in Vehicle.KINDS:
		var root_: Node3D = (load("res://vehicles/%s.glb" % kind) as PackedScene).instantiate()
		var parts := {} # tên bề mặt -> [đỉnh, pháp tuyến, uv, chỉ số]
		var full := 0
		for mi: MeshInstance3D in root_.find_children("*", "MeshInstance3D", true, false):
			if str(mi.name) in SKIP:
				continue
			var at := mi.transform
			var up := mi.get_parent() as Node3D
			while up != null and up != root_:
				at = up.transform * at
				up = up.get_parent() as Node3D
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var name_ := mi.mesh.surface_get_material(s).resource_name
				if not parts.has(name_):
					parts[name_] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
				var p: Array = parts[name_]
				var base: int = p[0].size()
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
				for i in v.size():
					p[0].append(at * v[i])
					p[1].append(at.basis * n[i])
					p[2].append(uv[i] if uv != null else Vector2.ZERO)
				for i: int in arr[Mesh.ARRAY_INDEX]:
					p[3].append(base + i)
				full += arr[Mesh.ARRAY_INDEX].size() / 3
		var line := "%-12s %6d" % [kind, full]
		for lod in 2:
			var m := _cluster(parts, CELLS[1 if Vehicle.KINDS[kind].bike else 0][lod] * sqrt(maxf(1.0, (Vehicle.KINDS[kind].half as Vector3).z / 2.2)))
			var tris := 0
			for s in m.get_surface_count():
				tris += m.surface_get_array_index_len(s) / 3
			ResourceSaver.save(m, "res://vehicles/xa/%s_%d.res" % [kind, lod + 1], ResourceSaver.FLAG_COMPRESS)
			line += " -> %5d" % tris
		print(line)
		root_.free()
	quit()


func _cluster(parts: Dictionary, cell: float) -> ArrayMesh:
	# Điểm đại diện của mỗi ô: đỉnh thật gần trung bình nhất, chung cho mọi bề mặt nên vỏ không hở.
	var sum := {}
	for k: String in parts:
		for v: Vector3 in parts[k][0]:
			var c := Vector3i((v / cell).round())
			var e: Array = sum.get(c, [Vector3.ZERO, 0])
			sum[c] = [e[0] + v, e[1] + 1]
	var rep := {}
	for k: String in parts:
		for v: Vector3 in parts[k][0]:
			var c := Vector3i((v / cell).round())
			var d := v.distance_squared_to(sum[c][0] / sum[c][1])
			if not rep.has(c) or d < rep[c][1]:
				rep[c] = [v, d]
	var out := ArrayMesh.new()
	for k: String in parts:
		var p: Array = parts[k]
		var id := {}
		var v2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var uv2 := PackedVector2Array()
		var ix := PackedInt32Array()
		var seen := {}
		var idx: PackedInt32Array = p[3]
		for t in range(0, idx.size(), 3):
			var c := [Vector3i((p[0][idx[t]] / cell).round()), Vector3i((p[0][idx[t + 1]] / cell).round()), Vector3i((p[0][idx[t + 2]] / cell).round())]
			if c[0] == c[1] or c[1] == c[2] or c[0] == c[2]:
				continue
			var key := c.duplicate()
			key.sort()
			if seen.has(key):
				continue
			seen[key] = true
			for q in 3:
				var i := idx[t + q]
				var n: Vector3 = p[1][i]
				var a := n.abs()
				var side := (0 if a.x > a.y and a.x > a.z else (1 if a.y > a.z else 2)) * 2 + (1 if n[a.max_axis_index()] > 0.0 else 0)
				var uv: Vector2 = p[2][i]
				var tone := Vector2i((uv * 8.0).floor()) # bảng màu 8 x 8: mỗi màu một đỉnh riêng
				var vk := [c[q], side, tone]
				if not id.has(vk):
					id[vk] = v2.size()
					v2.append(rep[c[q]][0])
					n2.append(Vector3.ZERO)
					uv2.append((Vector2(tone) + Vector2(0.5, 0.5)) / 8.0 if k == "chung" else uv)
				n2[id[vk]] += n
				ix.append(id[vk])
		if ix.is_empty():
			continue
		for i in n2.size():
			n2[i] = n2[i].normalized() if n2[i].length() > 0.01 else Vector3.UP
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v2
		arr[Mesh.ARRAY_NORMAL] = n2
		arr[Mesh.ARRAY_TEX_UV] = uv2
		arr[Mesh.ARRAY_INDEX] = ix
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := StandardMaterial3D.new()
		mat.resource_name = "kinh_xa" if k == "kinh" else k
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out
