extends RefCounted
## Dịch sẵn shader lúc logo còn che. Card đồ họa chỉ dịch một kiểu vẽ khi lần đầu gặp nó, mỗi kiểu mất 0,1 - 0,3 giây trên card tích hợp:
## không làm trước thì vào map, quay người, nhảy sang địa danh khác là game khựng một đến bốn giây (đo trên Intel UHD, 31/12/2026).
## Mỗi kiểu (shader + dạng lưới) lấy một vật trong map, đặt một bản tí hon trước camera rồi vẽ thử. Từ lần mở sau Godot đã nhớ nên rất nhanh.
## Không đặt class_name: intro.gd nạp thẳng tệp này, khỏi chờ Godot quét lại danh sách class.

const PAUSE_MS := 40 # lượt vẽ chỉ chậm hơn lượt nhanh nhất chừng này trở xuống thì gộp thêm nhiều kiểu vào một lượt
const LIMIT := 60.0 # giây: máy quá chậm thì thôi, vào game rồi dịch nốt


static func _kind(m: Material) -> String:
	if m == null:
		return "-"
	var next := _kind(m.next_pass) if m.next_pass != null else ""
	if m is ShaderMaterial:
		return "s%d%s" % [m.shader.get_instance_id() if m.shader != null else 0, next]
	if not m is BaseMaterial3D:
		return "k%d%s" % [m.get_instance_id(), next]
	var b := m as BaseMaterial3D
	var bits := 0
	for i in BaseMaterial3D.FEATURE_MAX:
		bits |= int(b.get_feature(i)) << i
	var flags := 0
	for i in BaseMaterial3D.FLAG_MAX:
		flags |= int(b.get_flag(i)) << i
	return "b%d,%d,%s%s" % [bits, flags, [b.transparency, b.cull_mode, b.shading_mode, b.diffuse_mode, b.specular_mode, b.blend_mode, b.depth_draw_mode, b.billboard_mode, b.texture_filter, b.grow, b.proximity_fade_enabled, b.distance_fade_mode, b.detail_blend_mode], next]


## Mỗi kiểu vẽ một vật đại diện: [vật, lưới].
static func _samples(top: Node) -> Array:
	var out := []
	var seen := {}
	var stack: Array[Node] = [top]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is SubViewport:
			continue
		stack.append_array(n.get_children())
		if not n is GeometryInstance3D:
			continue
		var g := n as GeometryInstance3D
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh if g is MultiMeshInstance3D else null
		var mesh: Mesh = mm.mesh if mm != null else ((g as MeshInstance3D).mesh if g is MeshInstance3D else null)
		if mesh == null or g is MeshInstance3D and (g as MeshInstance3D).skin != null:
			continue
		var fresh := false
		for i in mesh.get_surface_count():
			var m := g.material_override
			if m == null and g is MeshInstance3D:
				m = (g as MeshInstance3D).get_surface_override_material(i)
			if m == null:
				m = mesh.surface_get_material(i)
			var format := (mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else -1
			var key := "%s|%d|%s|%s" % [_kind(m), format, "" if mm == null else "%s%s" % [mm.use_colors, mm.use_custom_data], g.cast_shadow]
			if not seen.has(key):
				seen[key] = true
				fresh = true
		if fresh:
			out.append([g, mesh])
	return out


## `beat`: hàm nhận phần đã xong (0..1) để vẽ vạch tiến độ.
static func run(game: Node, eye: Camera3D, beat: Callable) -> int:
	var tree := game.get_tree()
	var all := _samples(game)
	var stand := Node3D.new()
	stand.name = "DichSan"
	game.add_child(stand)
	var from := Time.get_ticks_msec()
	var batch := 1
	var best := 100000
	var i := 0
	while i < all.size() and Time.get_ticks_msec() - from < LIMIT * 1000.0:
		var t := Time.get_ticks_msec()
		for k in mini(batch, all.size() - i):
			var g: GeometryInstance3D = all[i][0]
			var mesh: Mesh = all[i][1]
			i += 1
			if not is_instance_valid(g):
				continue
			var box := mesh.get_aabb()
			var size := 0.3 / maxf(box.get_longest_axis_size(), 0.01)
			var at := eye.global_position - eye.global_basis.z * 6.0 + eye.global_basis.x * ((i % 16) - 8) * 0.25 + eye.global_basis.y * (i / 16 % 8 - 4) * 0.25
			var c: GeometryInstance3D
			if g is MultiMeshInstance3D:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = (g as MultiMeshInstance3D).multimesh.use_colors
				mm.use_custom_data = (g as MultiMeshInstance3D).multimesh.use_custom_data
				mm.mesh = mesh
				mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D.IDENTITY)
				c = MultiMeshInstance3D.new()
				(c as MultiMeshInstance3D).multimesh = mm
			else:
				c = MeshInstance3D.new()
				(c as MeshInstance3D).mesh = mesh
				for s in mesh.get_surface_count():
					(c as MeshInstance3D).set_surface_override_material(s, (g as MeshInstance3D).get_surface_override_material(s))
			c.material_override = g.material_override
			c.material_overlay = g.material_overlay
			c.cast_shadow = g.cast_shadow
			c.ignore_occlusion_culling = true
			stand.add_child(c)
			c.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size), at - box.get_center() * size)
		beat.call(float(i) / all.size())
		await tree.process_frame
		await tree.process_frame
		var took := Time.get_ticks_msec() - t
		best = mini(best, took)
		batch = mini(batch * 2, 64) if took < best + PAUSE_MS else maxi(batch / 2, 1)
		for c in stand.get_children():
			c.queue_free()
	stand.queue_free()
	return all.size()
