class_name Lakes
extends Node3D
## Tấm mặt nước cho hồ/ao trong mảnh 5 m (data/lakes.json, tools/bake-lakes.mjs).
## Hình dạng hồ: polygon OSM natural=water (VERIFIED). Mực nước: ESTIMATED (xem lakes.json).
## Tấm nước nới rộng 4 m ra ngoài polygon để nằm khuất dưới bờ (đáy chỉ hạ bên trong polygon),
## tránh hở khe giữa bờ đất và mặt nước do lưới 5 m.

const GROW := 4.0

var count := 0


## Kè đá quanh hồ/kênh: mặt kè rộng IslandTerrain.QUAY m là phần lưới đất cắt ra (IslandTerrain.quay_tris) nên khít với
## đất xung quanh, không có bậc; tường đứng ở mép nước đi theo cao độ mặt kè (ESTIMATED).
func build_quays(terrain: IslandTerrain, top_mat: Material, wall_mat: Material) -> void:
	var top_st := SurfaceTool.new()
	top_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	top_st.set_normal(Vector3.UP)
	for p in terrain.quay_tris:
		top_st.set_uv(Vector2(p.x + p.z, p.y))
		top_st.add_vertex(p)
	var wall_st := SurfaceTool.new()
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_seg := 0
	for lake in terrain.lakes:
		var ring: PackedVector2Array = lake.ring # (x, z game)
		var ccw := _signed_area(ring) > 0.0
		var foot: float = lake.level - 1.6
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var on := _out_normal(a, b, ccw)
			var to_water := Vector3(-on.x, 0, on.y)
			var n := maxi(1, ceili(a.distance_to(b)))
			for k in n:
				var p := a.lerp(b, float(k) / n)
				var q := a.lerp(b, float(k + 1) / n)
				var P := Vector3(p.x, terrain.surface_at(p.x, -p.y), -p.y)
				var R := Vector3(q.x, terrain.surface_at(q.x, -q.y), -q.y)
				P.y = minf(P.y, XanhAxis.quay_cap(Vector2(P.x, P.z)))
				R.y = minf(R.y, XanhAxis.quay_cap(Vector2(R.x, R.z)))
				_quad(wall_st, Vector3(P.x, foot, P.z), Vector3(R.x, foot, R.z), R, P, to_water, 0.0)
				n_seg += 1
	if n_seg == 0:
		return
	for item in [[top_st, top_mat, "QuayTop"], [wall_st, wall_mat, "QuayWall"]]:
		var st: SurfaceTool = item[0]
		var mi := MeshInstance3D.new()
		mi.name = item[2]
		st.index()
		mi.mesh = st.commit()
		mi.material_override = item[1]
		mi.visibility_range_end = 2500.0
		add_child(mi)
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = mi.mesh.create_trimesh_shape()
		body.add_child(col)
		mi.add_child(body)
	print("Kè đá hồ/kênh: %d đoạn" % n_seg)


static func _signed_area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return a * 0.5


## Pháp tuyến hướng ra ngoài hồ của cạnh a->b (tọa độ game x, z).
static func _out_normal(a: Vector2, b: Vector2, ccw: bool) -> Vector2:
	var d := (b - a).normalized()
	var n := Vector2(d.y, -d.x) # bên phải
	return n if ccw else -n


## Tứ giác p0 p1 p2 p3; mặt trước quay theo `face` (Godot: mặt trước theo chiều kim đồng hồ).
static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, face: Vector3, _len: float) -> void:
	var n := (p1 - p0).cross(p2 - p0)
	var tris := [[p0, p1, p2], [p0, p2, p3]]
	if n.dot(face) > 0.0:
		tris = [[p0, p2, p1], [p0, p3, p2]]
	st.set_normal(face.normalized())
	for t in tris:
		for p in t:
			st.set_uv(Vector2(p.x + p.z, p.y))
			st.add_vertex(p)


func build(terrain: IslandTerrain, material: ShaderMaterial) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var any := false
	for lake in terrain.lakes:
		# Kênh/hồ bằng mực biển: tấm riêng cao hơn mặt biển 5 cm (tránh nhấp nháy), dùng màu nước hồ, ít bọt.
		var level: float = lake.level + (0.05 if lake.sea else 0.0)
		for poly in Geometry2D.offset_polygon(lake.ring, GROW, Geometry2D.JOIN_ROUND):
			var idx := Geometry2D.triangulate_polygon(poly)
			for t in range(0, idx.size(), 3):
				var a: Vector2 = poly[idx[t]]
				var b: Vector2 = poly[idx[t + 1]]
				var c: Vector2 = poly[idx[t + 2]]
				var pa := Vector3(a.x, level, -a.y)
				var pb := Vector3(b.x, level, -b.y)
				var pc := Vector3(c.x, level, -c.y)
				# Mặt nước phải quay lên trên (Godot: mặt trước theo chiều kim đồng hồ khi nhìn từ trên).
				if (pb - pa).cross(pc - pa).y > 0.0:
					var tmp := pb
					pb = pc
					pc = tmp
				st.add_vertex(pa)
				st.add_vertex(pb)
				st.add_vertex(pc)
				any = true
		count += 1
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.name = "LakeWater"
	st.index()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 3000.0
	add_child(mi)
