class_name XanhSquare
extends Node3D
## Quảng trường trung tâm Xanh Island (data/focus_layers.json -> xanhSquare, từ scripts/build-xanh-square.mjs).
## - Mặt sân: polygon ESTIMATED (giữa tim 2 đường OSM, đầu sân theo ảnh Esri).
## - Đài phun nước: tâm + bán kính OSM way/1460535517, lòng chảo trũng 1,5 m, 10 bậc (step_count OSM).
## - Vườn tròn: vòng lối đi OSM way/1570361607 / 1570361617 (VERIFIED); bồn hoa giữa ESTIMATED.
## - Bồn cỏ bầu dục: ảnh Esri (ESTIMATED). Tượng: vị trí OSM node, hình dáng theo video (ESTIMATED).

var terrain: IslandTerrain
var bowl := Vector4.ZERO # tâm game x, tâm game z, bán kính khoét, 1 = bật


func build(d: Dictionary, paving: ShaderMaterial, pool: ShaderMaterial, hedge: Material, white: Material, grass: Material) -> void:
	var f: Dictionary = d.fountain
	var c := Vector2(f.center[0], f.center[1])
	var step_count := 1
	for s in f.steps:
		if s.stepCount != null:
			step_count = maxi(step_count, int(s.stepCount))
	var r_top: float = f.outerWalkRadius - 1.5
	var r_bottom: float = f.innerWalkRadius + 1.5
	var r_pool: float = f.innerWalkRadius - 1.5
	var r_rim: float = f.outerWalkRadius + 1.5
	var depth: float = f.sunkenDepth
	var ground := maxf(terrain.surface_at(c.x, -c.y), 0.0) + 0.02 # dưới mặt đường 1 cm: đường chạy qua sân có mép gọn
	bowl = Vector4(c.x, c.y, r_rim, 1.0)
	var plaza_mat: ShaderMaterial = paving.duplicate()
	plaza_mat.set_shader_parameter("bowl", bowl)
	plaza_mat.set_shader_parameter("waves", 1.0)

	# Mặt sân (khoét lòng chảo trong shader).
	add_child(_flat_polygon("Plaza", d.plaza.polygon, ground, plaza_mat))

	# Lòng chảo: vành, các bậc, sân dưới, hồ.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_annulus(st, c, r_top, r_rim, ground)
	var w := (r_top - r_bottom) / step_count
	for k in step_count:
		var r_out := r_top - k * w
		var r_in := r_out - w
		var y_top := ground - depth * k / step_count
		var y_low := ground - depth * (k + 1) / step_count
		_wall(st, c, r_out, y_top, y_low) # cổ bậc
		_annulus(st, c, r_in, r_out, y_low)
	_annulus(st, c, r_pool, r_bottom, ground - depth)
	_wall(st, c, r_pool, ground - depth + 0.45, ground - depth - 0.6, true) # thành hồ
	_annulus(st, c, r_pool - 0.4, r_pool, ground - depth + 0.45)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "FountainBowl"
	mi.mesh = st.commit()
	mi.material_override = paving
	_add_collision(mi)
	add_child(mi)
	# Đáy hồ và mặt nước.
	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_disc(floor_st, c, r_pool, ground - depth - 0.6)
	floor_st.generate_normals()
	var pool_floor := MeshInstance3D.new()
	pool_floor.mesh = floor_st.commit()
	pool_floor.material_override = paving
	add_child(pool_floor)
	var water_st := SurfaceTool.new()
	water_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_disc(water_st, c, r_pool - 0.4, ground - depth + 0.3)
	water_st.generate_normals()
	var water := MeshInstance3D.new()
	water.name = "FountainWater"
	water.mesh = water_st.commit()
	water.material_override = pool
	add_child(water)

	# Vườn tròn: hai vòng lối đi (OSM), bồn hoa giữa, hàng cây bụi giữa hai vòng.
	var g: Dictionary = d.garden
	var gc := Vector2(g.center[0], g.center[1])
	var gy := maxf(terrain.height_at(gc.x, -gc.y), 0.0) + 0.1
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	_annulus(gst, gc, g.pathRadius - 1.4, g.pathRadius + 1.4, gy)
	_annulus(gst, gc, g.outerPathRadius - 1.6, g.outerPathRadius + 1.6, gy)
	gst.generate_normals()
	var paths := MeshInstance3D.new()
	paths.name = "GardenPaths"
	paths.mesh = gst.commit()
	paths.material_override = paving
	add_child(paths)
	var bed := SurfaceTool.new()
	bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	_disc(bed, gc, g.centerDiscRadius, gy + 0.25)
	_wall(bed, gc, g.centerDiscRadius, gy + 0.25, gy - 0.1)
	bed.generate_normals()
	var bed_mi := MeshInstance3D.new()
	bed_mi.mesh = bed.commit()
	bed_mi.material_override = grass
	add_child(bed_mi)
	# Bờ cây bụi thấp chạy vòng giữa hai lối đi (hình khối trang trí).
	var hedge_st := SurfaceTool.new()
	hedge_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rh: float = (g.pathRadius + g.outerPathRadius) * 0.5
	_annulus(hedge_st, gc, rh - 1.0, rh + 1.0, gy + 0.9)
	_wall(hedge_st, gc, rh + 1.0, gy + 0.9, gy)
	_wall(hedge_st, gc, rh - 1.0, gy + 0.9, gy, true)
	hedge_st.generate_normals()
	var hedge_mi := MeshInstance3D.new()
	hedge_mi.name = "GardenHedge"
	hedge_mi.mesh = hedge_st.commit()
	hedge_mi.material_override = hedge
	add_child(hedge_mi)

	# Bồn cỏ bầu dục (ảnh Esri, ESTIMATED) theo trục quảng trường.
	var o: Dictionary = d.oval
	var oc := Vector2(o.center[0], o.center[1])
	var axis: float = d.axisRadians
	var oval := PackedVector2Array()
	for k in 48:
		var t := TAU * k / 48.0
		var local := Vector2(cos(t) * o.length * 0.5, sin(t) * o.width * 0.5).rotated(axis)
		oval.append(Vector2(oc.x + local.x, -(oc.y + local.y)))
	var ost := SurfaceTool.new()
	ost.begin(Mesh.PRIMITIVE_TRIANGLES)
	var oy := maxf(terrain.height_at(oc.x, -oc.y), 0.0) + 0.3
	var tri := Geometry2D.triangulate_polygon(oval)
	for k in range(0, tri.size(), 3):
		for idx in [tri[k], tri[k + 1], tri[k + 2]]:
			ost.add_vertex(Vector3(oval[idx].x, oy, oval[idx].y))
	ost.generate_normals()
	var oval_mi := MeshInstance3D.new()
	oval_mi.name = "OvalLawn"
	oval_mi.mesh = ost.commit()
	oval_mi.material_override = grass
	add_child(oval_mi)

	# Tượng đĩa trắng: vị trí OSM node, hình dáng theo video (ESTIMATED).
	for a in d.artworks:
		var p := Vector2(a.position[0], a.position[1])
		var y := maxf(terrain.height_at(p.x, -p.y), 0.0)
		var ring := TorusMesh.new()
		ring.inner_radius = 1.6
		ring.outer_radius = 2.2
		ring.rings = 48
		ring.ring_segments = 16
		var art := MeshInstance3D.new()
		art.name = "Artwork_" + str(a.osm).replace("/", "_")
		art.mesh = ring
		art.material_override = white
		art.position = Vector3(p.x, y + 2.6, -p.y)
		art.rotation = Vector3(PI * 0.5, -axis, 0.0)
		add_child(art)
		var base := CylinderMesh.new()
		base.top_radius = 0.9
		base.bottom_radius = 1.0
		base.height = 0.5
		var base_mi := MeshInstance3D.new()
		base_mi.mesh = base
		base_mi.material_override = paving
		base_mi.position = Vector3(p.x, y + 0.25, -p.y)
		add_child(base_mi)


func _flat_polygon(node_name: String, ring: Array, y: float, mat: Material) -> MeshInstance3D:
	var pts := PackedVector2Array()
	for p in ring:
		pts.append(Vector2(p[0], -float(p[1])))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(pts)
	for k in range(0, tri.size(), 3):
		for idx in [tri[k], tri[k + 1], tri[k + 2]]:
			st.set_uv(pts[idx])
			st.add_vertex(Vector3(pts[idx].x, y, pts[idx].y))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	_add_collision(mi)
	return mi


func _add_collision(mi: MeshInstance3D) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = mi.mesh.create_trimesh_shape()
	body.add_child(col)
	mi.add_child(body)


const SEG := 96


func _pt(c: Vector2, r: float, k: int, y: float) -> Vector3:
	var t := TAU * k / SEG
	return Vector3(c.x + cos(t) * r, y, -(c.y + sin(t) * r))


## Vành khuyên nằm ngang. Mặt quay lên trên.
func _annulus(st: SurfaceTool, c: Vector2, r_in: float, r_out: float, y: float) -> void:
	for k in SEG:
		var a := _pt(c, r_in, k, y)
		var b := _pt(c, r_out, k, y)
		var a2 := _pt(c, r_in, k + 1, y)
		var b2 := _pt(c, r_out, k + 1, y)
		for v in [a, b, b2, a, b2, a2]:
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v)


func _disc(st: SurfaceTool, c: Vector2, r: float, y: float) -> void:
	for k in SEG:
		var a := _pt(c, r, k, y)
		var b := _pt(c, r, k + 1, y)
		var m := Vector3(c.x, y, -c.y)
		for v in [m, a, b]:
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v)


## Mặt đứng hình trụ. inward = mặt quay vào tâm.
func _wall(st: SurfaceTool, c: Vector2, r: float, y_top: float, y_low: float, outward: bool = false) -> void:
	for k in SEG:
		var a := _pt(c, r, k, y_top)
		var b := _pt(c, r, k + 1, y_top)
		var a2 := _pt(c, r, k, y_low)
		var b2 := _pt(c, r, k + 1, y_low)
		var order := [a, b, b2, a, b2, a2] if not outward else [a, b2, b, a, a2, b2]
		for v in order:
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
