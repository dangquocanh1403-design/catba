extends SceneTree
## Bước 1 của tools/solids.py: xuất mọi tam giác nhìn thấy (trừ đất, đường, nước, lá) để tách khối ở python.
const SKIP := ["leaves", "fronds", "lawn", "grass", "water", "road", "road_mark", "terrain", "karst", "pool", "sky", "crowd", "ground_decal", "laser", "bulb", "boat_paint", "park_paving", "paving", "coast_road", "island_road", "building_roof"]
const LEAVE := ["Buildings", "Roads", "Traffic", "Fleet", "Fight", "Phone", "BagWorld", "Smash", "Solids"]

var _main: Node
var _frames := 0
var _dir := ""
var _bin: FileAccess
var _index := []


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
	_bin = FileAccess.open(_dir + "/tris.bin", FileAccess.WRITE)
	_walk(_main)
	_bin.close()
	FileAccess.open(_dir + "/tris.json", FileAccess.WRITE).store_string(JSON.stringify(_index))
	var paths := [] # lối đi đã khai báo: vật lớn cắt ngang lối thì không làm đặc
	for c in _main.find_children("*", "Node3D", true, false):
		if "walk_paths" in c:
			for w: Array in c.walk_paths:
				paths.append(Array(w[1]).map(func(p: Vector3) -> Array: return [p.x, p.y, p.z]))
	FileAccess.open(_dir + "/paths.json", FileAccess.WRITE).store_string(JSON.stringify(paths))
	print("Đã xuất %d mặt lưới" % _index.size())
	quit()
	return true


func _walk(n: Node) -> void:
	if n is Player or n is Crowd or n is Animals or n is IslandTerrain or n is CanvasLayer or n is Vegetation or String(n.name) in LEAVE:
		return
	if n is Node3D and not n.visible:
		return
	if n is MeshInstance3D and n.mesh != null and n.visibility_range_begin <= 0.0:
		var b: AABB = n.global_transform * n.mesh.get_aabb()
		for s in n.mesh.get_surface_count():
			var mat: Material = n.material_override if n.material_override else n.mesh.surface_get_material(s)
			var shader := "-"
			if mat is ShaderMaterial and mat.shader:
				shader = mat.shader.resource_path.get_file().get_basename()
			if shader in SKIP or not n.mesh is ArrayMesh or n.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var a: Array = n.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = n.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var ix := PackedInt32Array()
			if a[Mesh.ARRAY_INDEX] != null:
				ix = a[Mesh.ARRAY_INDEX]
			if ix.is_empty():
				ix = PackedInt32Array(range(v.size()))
			_index.append([str(_main.get_path_to(n)), s, shader, _bin.get_position(), v.size(), ix.size(), [b.position.x, b.position.y, b.position.z, b.end.x, b.end.y, b.end.z]])
			_bin.store_buffer(v.to_byte_array())
			_bin.store_buffer(ix.to_byte_array())
	for c in n.get_children():
		_walk(c)
