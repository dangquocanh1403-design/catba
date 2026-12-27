class_name ParkForest
extends ParkKit
## Rừng của vườn quốc gia: cây rừng khép tán, rừng Kim Giao (thân thẳng, tán gọn), ráy lá to, bụi, cỏ thấp, đá tai mèo.
## Vị trí do tools/national_park.py rải theo ảnh vệ tinh (rừng, bãi cỏ, sân) và theo lối đi: ESTIMATED, không phải kiểm kê cây thật.

const CELL := 60.0
const TREE_ENDS := [64.0, 185.0, 380.0] # m: hết bản gần, vừa, xa; sau đó chỉ vẽ một nửa số cây, mỗi cây to hơn


func plant(from: ParkGround, leaves: Material, noise_tex: Texture2D) -> void:
	ready_kit(from, leaves, noise_tex)
	var raw := FileAccess.get_file_as_bytes("res://data/national_park_plants.f32").to_float32_array()
	var kinds := []
	for k in 9:
		kinds.append([])
	for i in range(0, raw.size(), 6):
		var k := int(raw[i + 5])
		var s := raw[i + 3]
		var b := Basis(Vector3.UP, raw[i + 4])
		if k <= 2:
			b = b.scaled(Vector3(s, s * (0.88 + 0.36 * fposmod(raw[i + 4] * 7.3, 1.0)), s))
		elif k >= 5 and k <= 6:
			b = b * Basis(Vector3.RIGHT, 0.5 * sin(raw[i + 4] * 5.0))
			b = b.scaled(Vector3(s, s * (0.75 + 0.6 * fposmod(raw[i + 4] * 3.7, 1.0)), s))
		else:
			b = b.scaled(Vector3.ONE * s)
		kinds[k].append(Transform3D(b, Vector3(raw[i], raw[i + 1], raw[i + 2])))
	var bark := Pbr.bark(false, Color("75604c"))
	var pale := Pbr.surface(Pbr.L_BARK, 1.1, 0.7, 0.9)
	for form in 2:
		for lod in 2:
			_multi("PTree%d_%d" % [form, lod], Vegetation._tree_mesh(lod, bark, leaf_mat, form), kinds[form], CELL, [0.0, TREE_ENDS[0]][lod], TREE_ENDS[lod], false)
	for lod in 2:
		_multi("KimGiao%d" % lod, _kim_giao(lod, pale), kinds[2], CELL, [0.0, TREE_ENDS[0]][lod], TREE_ENDS[lod], lod == 1)
	for lod in 2:
		_multi("PShade%d" % lod, Vegetation._tree_mesh(lod + 1, bark, leaf_mat, 0), kinds[0] + kinds[1], CELL * 1.5, [0.0, TREE_ENDS[0]][lod], TREE_ENDS[lod])
	_multi("PShadeKim", _kim_giao(1, pale), kinds[2], CELL, 0.0, TREE_ENDS[0])
	for c in get_children(): # bóng cây dựng bằng bản lưới nhẹ hơn một bậc: nhìn như nhau, bớt nhiều tam giác
		if str(c.name).begins_with("PShade"):
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var all: Array = kinds[0] + kinds[1] + kinds[2]
	_multi("PTreeFar", Vegetation._tree_mesh(2, bark, leaf_mat, 0), all, CELL * 2.0, TREE_ENDS[1] - 40.0, TREE_ENDS[2], false)
	var half := []
	for i in range(0, all.size(), 2):
		var t: Transform3D = all[i]
		half.append(Transform3D(t.basis * 1.32, t.origin))
	_multi("PTreeThin", Vegetation._tree_mesh(3, bark, leaf_mat, 0), half, CELL * 2.0, TREE_ENDS[2], 9000.0, false)
	_multi("PShrub", _shrub_mesh(), kinds[3], CELL, 0.0, 105.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)
	_multi("PAlocasia", _alocasia(), kinds[4], CELL, 0.0, 85.0, false, PackedColorArray(), PackedColorArray(), Pbr.surface(Pbr.L_FOLIAGE, 0.9, 0.35, 0.55, true))
	_multi("PGrass", _tuft(), kinds[7], CELL * 0.5, 0.0, 38.0, false, PackedColorArray(), PackedColorArray(), leaf_mat)
	var blades := ShaderMaterial.new()
	blades.shader = Pbr.shader("grass")
	blades.set_shader_parameter("tint", Vector3(0.50, 0.58, 0.55))
	_multi("PGrassLawn", _blades(), kinds[8], 30.0, 0.0, 36.0, false, PackedColorArray(), PackedColorArray(), blades)
	for c in get_children():
		if str(c.name).begins_with("PGrass"):
			c.add_to_group("grass")
	for v in 3:
		var mesh := _crag(41 + v, false)
		var small := []
		var big := []
		for i in kinds[5].size():
			if i % 3 == v:
				small.append(kinds[5][i])
		for i in kinds[6].size():
			if i % 3 == v:
				big.append(kinds[6][i])
		_multi("PRock%d" % v, mesh, small, CELL, 0.0, 130.0, true, PackedColorArray(), PackedColorArray(), _mats.rock)
		var tall := _crag(51 + v, true)
		_multi("PCrag%d" % v, tall, big, CELL, 0.0, 700.0, true, PackedColorArray(), PackedColorArray(), _mats.rock)
		_rock_hits(mesh, small.filter(func(t: Transform3D) -> bool: return t.basis.y.length() > 0.7))
		_rock_hits(tall, big)
	_trunk_hits(all)


## Va chạm cho đá: dùng chung một vỏ lồi.
func _rock_hits(mesh: ArrayMesh, list: Array) -> void:
	var shape := mesh.create_convex_shape(true, true)
	var body := StaticBody3D.new()
	for t: Transform3D in list:
		var c := CollisionShape3D.new()
		var pts := (shape as ConvexPolygonShape3D).points
		var moved := PackedVector3Array()
		for p in pts:
			moved.append(t.basis * p)
		var own := ConvexPolygonShape3D.new()
		own.points = moved
		c.shape = own
		c.position = t.origin
		body.add_child(c)
	add_child(body)


## Thân cây sát lối đi (dưới 9 m) có va chạm; sâu trong rừng thì bỏ cho nhẹ.
func _trunk_hits(all: Array) -> void:
	var near := {}
	for k: String in site.trails:
		for q: Array in site.trails[k]:
			var c := Vector2i(floori(float(q[0]) / 6.0), floori(-float(q[1]) / 6.0))
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					near[c + Vector2i(dx, dz)] = true
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 5.0
	var body := StaticBody3D.new()
	for t: Transform3D in all:
		if near.has(Vector2i(floori(t.origin.x / 6.0), floori(t.origin.z / 6.0))):
			var c := CollisionShape3D.new()
			c.shape = shape
			c.position = t.origin + Vector3.UP * 2.3
			body.add_child(c)
	add_child(body)


## Kim giao (Nageia fleuryi): thân thẳng tròn, vỏ nâu xám nhạt, cành ngang ngắn ở nửa trên, tán hẹp.
func _kim_giao(lod: int, bark: Material) -> ArrayMesh:
	_begin(["_"])
	var col := Color("9b8a74")
	_limb(Vector3(0, -0.2, 0), Vector3(0.05, 6.0, 0.02), 0.19, 0.135, col)
	_limb(Vector3(0.05, 6.0, 0.02), Vector3(0.0, 11.6, 0.05), 0.135, 0.05, col)
	if lod == 0:
		for k in 9:
			var a := k * 2.4
			var y := 5.6 + k * 0.62
			_limb(Vector3(0.03, y, 0.03), Vector3(cos(a) * (1.5 - k * 0.09), y + 0.55, sin(a) * (1.5 - k * 0.09)), 0.045, 0.02, col)
	_st["_"].index()
	var mesh: ArrayMesh = _st["_"].commit()
	_st.erase("_")
	mesh.surface_set_material(0, bark)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lumps := [[Vector3(0.0, 11.4, 0.0), Vector3(1.05, 1.3, 1.05)], [Vector3(0.75, 9.9, 0.4), Vector3(1.25, 0.95, 1.2)], [Vector3(-0.8, 9.2, -0.4), Vector3(1.3, 0.95, 1.25)], [Vector3(0.1, 8.0, 0.95), Vector3(1.35, 0.8, 1.2)], [Vector3(0.2, 7.2, -1.0), Vector3(1.3, 0.7, 1.15)]]
	if lod == 1:
		lumps = [[Vector3(0, 10.8, 0), Vector3(1.3, 1.9, 1.3)], [Vector3(0, 8.3, 0), Vector3(1.75, 1.4, 1.7)]]
	for i in lumps.size():
		Vegetation.crown(st, lumps[i][0], lumps[i][1], [4, 3][lod], [6, 5][lod], 5.5, 12.5, 1.0)
		Vegetation.cards(st, lumps[i][0], lumps[i][1], [10, 6][lod], [1.25, 2.3][lod], 5.5, 12.5, 300 + i, 1.0)
	st.index()
	mesh = st.commit(mesh)
	mesh.surface_set_material(1, leaf_mat)
	return mesh


## Ráy: lá hình tim dài gần 1 m trên cuống mập, mọc ven lối lên đỉnh (ảnh).
func _alocasia() -> ArrayMesh:
	return _proto(func() -> void:
		for k in 6:
			var a := TAU * k / 6.0 + 0.4 * (k % 2)
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x)
			var base := d * (0.28 + 0.08 * (k % 3)) + Vector3.UP * (0.62 + 0.13 * (k % 3))
			var tip := base + d * 0.72 - Vector3.UP * (0.30 + 0.06 * (k % 2))
			var stem := Color("6f8f45")
			_rod_("_", Vector3(d.x * 0.04, 0, d.z * 0.04), base, 0.035, stem)
			var g := Color("4f7f33").lerp(Color("76a04a"), 0.5 * (k % 3) / 2.0)
			var mid := base.lerp(tip, 0.42)
			var back := base - d * 0.16 + Vector3.UP * 0.03
			for side: float in [-1.0, 1.0]:
				var w0 := back + s * side * 0.15
				var w1 := mid + s * side * 0.30 + Vector3.UP * 0.07
				var w2 := base.lerp(tip, 0.78) + s * side * 0.17 + Vector3.UP * 0.03
				var n := (Vector3.UP + d * 0.35 - s * side * 0.25).normalized()
				_tri("_", base, w0, w1, n, g)
				_tri("_", base, w1, mid, n, g.lightened(0.06))
				_tri("_", mid, w1, w2, n, g)
				_tri("_", mid, w2, tip, n, g.darkened(0.05)))


func _rod_(mat: String, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	_rod3(mat, a, b, w, col)


## Túm cỏ, dương xỉ thấp sát lối đi.
func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var a := TAU * k / 4.0
		var u := Vector3(cos(a), 0, sin(a))
		var up := (Vector3.UP * 0.75 + u * 0.8).normalized()
		var side := u.cross(Vector3.UP)
		for v: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_color(Color(0.62, 0.62, 0.62) if v.y < 0.5 else Color(0.95, 0.95, 0.95))
			st.set_normal((u * 0.4 + Vector3.UP).normalized())
			st.set_uv(Vector2(v.x * 0.5 + 0.5, 1.0 - v.y))
			st.set_uv2(Vector2(1.0, [2.0, 3.0, 1.0, 2.0][k]))
			st.add_vertex(u * 0.05 + side * v.x * 0.24 + up * v.y * 0.46)
	st.index()
	return st.commit()


## Bụi cỏ bãi: ba thẻ chéo nhau, ảnh cỏ của shaders/grass.gdshader.
func _blades() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6: # sáu túm nhỏ rải trong nửa mét, ngả ra ngoài để nhìn từ trên xuống vẫn thành đám
		var a := k * 2.4 + rng.randf() * 0.6
		var out := Vector3(cos(a), 0, sin(a))
		var at := out * rng.randf_range(0.05, 0.50)
		var u := Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) * rng.randf_range(0.16, 0.25)
		var top := Vector3.UP * rng.randf_range(0.09, 0.15) + out * rng.randf_range(0.05, 0.13)
		for v: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x * 0.5 + 0.5, 1.0 - v.y))
			st.add_vertex(at + u * v.x + top * v.y)
	st.index()
	return st.commit()


## Đá tai mèo: khối nhiều cạnh, mặt trên nhọn và có rãnh. `tall`: cột đá nhọn trên sườn.
func _crag(seed_value: int, tall: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return _proto(func() -> void:
		const R := 6
		const S := 9
		var pts := []
		for i in R:
			var row := []
			var t := float(i) / (R - 1)
			for k in S:
				var a := TAU * k / S + 0.25 * i
				var r := (1.0 - pow(t, 1.7 if tall else 2.4)) * rng.randf_range(0.52, 0.78) + 0.05
				var y := lerpf(-0.45, 1.15 if tall else 0.62, t) + rng.randf_range(-0.06, 0.14) * (1.0 if i > 0 else 0.0)
				row.append(Vector3(cos(a) * r, y, sin(a) * r * 0.86))
			pts.append(row)
		for i in R - 1:
			for k in S:
				var q := [pts[i][k], pts[i][(k + 1) % S], pts[i + 1][(k + 1) % S], pts[i + 1][k]]
				for t: Array in [[0, 1, 2], [0, 2, 3]]:
					var n: Vector3 = ((q[t[1]] - q[t[0]]) as Vector3).cross(q[t[2]] - q[t[0]]).normalized()
					var mid: Vector3 = (q[t[0]] + q[t[1]] + q[t[2]]) / 3.0
					if n.dot(Vector3(mid.x, 0.1, mid.z)) < 0.0:
						n = -n
					_tri("_", q[t[0]], q[t[1]], q[t[2]], n, Color(0.75 + 0.25 * float(i) / R, 1, 1)))
