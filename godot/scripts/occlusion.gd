class_name Occlusion
extends Node3D
## Tấm che khuất cho occlusion culling: thứ nằm sau núi hoặc sau dãy nhà thì không gửi cho card đồ họa vẽ.
## Núi: data/che_khuat.res (tools/make-occluder.gd, chạy lại khi đổi mặt đất). Nhà: lấy thẳng từ lưới nhà đang vẽ.


func cover(buildings: Node) -> void:
	if ResourceLoader.exists("res://data/che_khuat.res"):
		_add(load("res://data/che_khuat.res"))
	if buildings == null:
		return
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for mi in buildings.get_children():
		if not (mi is MeshInstance3D and str(mi.name).begins_with("Buildings_")):
			continue
		for k in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(k)
			var base := verts.size()
			verts.append_array(arrays[Mesh.ARRAY_VERTEX])
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				idx.append(i + base)
	if not idx.is_empty():
		var occ := ArrayOccluder3D.new()
		occ.set_arrays(verts, idx)
		_add(occ)


func _add(occ: Occluder3D) -> void:
	var o := OccluderInstance3D.new()
	o.occluder = occ
	add_child(o)
