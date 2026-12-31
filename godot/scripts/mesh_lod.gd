class_name MeshLod
extends RefCounted
## Mức chi tiết cho lưới mặt đất dựng lúc chạy: Godot tự đổi sang bản ít tam giác hơn khi sai số nhỏ hơn mesh_lod_threshold điểm ảnh.
## Mép lưới được giữ nguyên (Godot khóa viền khi rút gọn) nên hai khối cạnh nhau ở hai mức khác nhau vẫn khít.


static func of(arrays: Array) -> Dictionary:
	var out := {}
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	if not (idx is PackedInt32Array) or idx.size() < 600:
		return out
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(60.0, 60.0, [])
	for k in im.get_surface_lod_count(0):
		out[im.get_surface_lod_size(0, k)] = im.get_surface_lod_indices(0, k)
	return out
