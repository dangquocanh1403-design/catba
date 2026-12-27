class_name BagStand
## Quầy phát đồ: bàn gỗ gấp, thùng gỗ, biển gỗ, đồ thật bày trên bàn. Dựng bằng khối, không dùng tệp ngoài.

const W := 1.5
const D := 0.6
const H := 0.74


static func make(s: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Quay_" + str(s.id)
	root.position = s.at
	root.rotation.y = deg_to_rad(s.turn)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("9a7148")
	wood.roughness = 0.8
	wood.albedo_texture = _grain()
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3(0.8, 9.0, 9.0) # vân gỗ kéo dọc thanh
	var dark := wood.duplicate() as StandardMaterial3D
	dark.albedo_color = Color("6a4a30")
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("2f7d8c")
	cloth.roughness = 0.95
	for k in 5: # mặt bàn ghép năm thanh
		_box(root, Vector3(W, 0.028, D / 5.0 - 0.008), Vector3(0, H - 0.014, (k - 2) * D / 5.0), wood)
	for x: float in [-1, 1]:
		_box(root, Vector3(0.045, H - 0.03, 0.045), Vector3(x * (W * 0.5 - 0.09), (H - 0.03) * 0.5, D * 0.5 - 0.07), dark)
		_box(root, Vector3(0.045, H - 0.03, 0.045), Vector3(x * (W * 0.5 - 0.09), (H - 0.03) * 0.5, -D * 0.5 + 0.07), dark)
		_box(root, Vector3(0.03, 0.05, D - 0.14), Vector3(x * (W * 0.5 - 0.09), 0.18, 0), dark)
		_box(root, Vector3(0.035, 1.25, 0.035), Vector3(x * (W * 0.5 - 0.04), H + 0.35, -D * 0.5 + 0.03), dark)
	_box(root, Vector3(W + 0.02, 0.006, 0.30), Vector3(0, H + 0.003, 0), cloth) # khăn trải
	_box(root, Vector3(W + 0.012, 0.0, 0.0) + Vector3(0, 0.16, 0.008), Vector3(0, H - 0.075, D * 0.5 + 0.004), cloth)
	_box(root, Vector3(W, 0.26, 0.022), Vector3(0, H + 0.84, -D * 0.5 + 0.03), dark) # biển
	var sign_ := Label3D.new()
	sign_.text = str(s.sign)
	sign_.font_size = 96
	sign_.pixel_size = 0.0011
	sign_.outline_size = 10
	sign_.outline_modulate = Color("3a2413")
	sign_.modulate = Color("fff3d6")
	sign_.position = Vector3(0, H + 0.84, -D * 0.5 + 0.043)
	sign_.shaded = true
	sign_.visibility_range_end = 60.0
	root.add_child(sign_)
	# Đồ bày trên bàn, mỗi loại một chỗ.
	var items: Array = s.items
	for i in items.size():
		var x := (i + 0.5) / items.size() * (W - 0.12) - (W - 0.12) * 0.5
		var m := Items.model(items[i])
		var size: float = {"non_la": 0.62, "mu_vai": 0.7, "hop_y_te": 0.6, "ban_do": 0.62, "den_pin": 0.95}.get(items[i], 1.0)
		m.scale = Vector3.ONE * size
		var low: float = {"den_pin": 0.028, "ong_nhom": 0.055, "bang_gac": 0.013, "khoai_lang": 0.053, "chuoi": 0.05, "mu_vai": 0.036, "non_la": 0.004}.get(items[i], 0.0)
		m.position = Vector3(x, H + 0.007 + low * size, 0.06 if i % 2 == 0 else -0.05)
		m.rotation.y = [0.2, -0.3, 0.1, 0.4, -0.15, 0.3][i % 6]
		root.add_child(m)
		if Items.LIST[items[i]].stack >= 5: # đồ ăn, nước: bày thêm một món phía sau cho đầy bàn
			var m2 := Items.model(items[i])
			m2.scale = m.scale
			m2.position = m.position + Vector3(0.05, 0, -0.17 if i % 2 == 0 else 0.16)
			m2.rotation.y = m.rotation.y + 0.9
			root.add_child(m2)
	# Thùng gỗ dưới bàn.
	for x: float in [-0.36, 0.22]:
		for k in 3:
			_box(root, Vector3(0.42, 0.075, 0.018), Vector3(x, 0.05 + k * 0.09, 0.17), wood)
			_box(root, Vector3(0.42, 0.075, 0.018), Vector3(x, 0.05 + k * 0.09, -0.17), wood)
			_box(root, Vector3(0.018, 0.075, 0.34), Vector3(x - 0.2, 0.05 + k * 0.09, 0), wood)
			_box(root, Vector3(0.018, 0.075, 0.34), Vector3(x + 0.2, 0.05 + k * 0.09, 0), wood)
		_box(root, Vector3(0.40, 0.02, 0.33), Vector3(x, 0.2, 0), cloth)
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(W, 1.0, D)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.5
	body.add_child(col)
	root.add_child(body)
	return _merge(root)


static func _box(root: Node3D, size: Vector3, at: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	mi.set_meta("khoi", true)
	root.add_child(mi)


## Gom các khối gỗ cùng vật liệu thành một lưới, để cả bàn chỉ tốn ba lệnh vẽ.
static func _merge(root: Node3D) -> Node3D:
	var by := {}
	for n in root.get_children():
		if n.has_meta("khoi"):
			var mi := n as MeshInstance3D
			if not by.has(mi.material_override):
				by[mi.material_override] = SurfaceTool.new()
				by[mi.material_override].begin(Mesh.PRIMITIVE_TRIANGLES)
			by[mi.material_override].append_from(mi.mesh, 0, mi.transform)
			root.remove_child(mi)
			mi.free()
	for m: Material in by:
		var mi := MeshInstance3D.new()
		mi.mesh = by[m].commit()
		mi.material_override = m
		mi.visibility_range_end = 160.0
		root.add_child(mi)
	return root


static var _wood: NoiseTexture2D


static func _grain() -> Texture2D:
	if _wood == null:
		var n := FastNoiseLite.new()
		n.frequency = 0.02
		n.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.80, 0.80, 0.80))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		_wood = NoiseTexture2D.new()
		_wood.width = 256
		_wood.height = 256
		_wood.seamless = true
		_wood.noise = n
		_wood.color_ramp = ramp
	return _wood
