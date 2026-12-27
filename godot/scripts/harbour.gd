class_name Harbour
extends Node3D
## Cầu tàu + tàu thuyền đo trên ảnh vệ tinh Esri (data/harbour.json). Vị trí/hướng/chiều dài theo ảnh;
## cao độ mặt cầu, cọc, cột neo, lốp chắn và hình dáng tàu là ESTIMATED/trang trí.

const SEA := -0.25
var count_piers := 0
var count_boats := 0


func build(concrete: Material, metal: Material) -> void:
	var path := "res://data/harbour.json"
	if not FileAccess.file_exists(path):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	deck.set_smooth_group(0xFFFFFFFF)
	var piles: Array[Transform3D] = []
	var bollards: Array[Transform3D] = []
	var tyres: Array[Transform3D] = []
	for p in data.piers:
		var a := Vector2(p.line[0][0], -float(p.line[0][1]))
		var b := Vector2(p.line[1][0], -float(p.line[1][1]))
		var w := float(p.width)
		var top := float(p.deck)
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var len := a.distance_to(b)
		# Mặt cầu bê tông dày 0,8 m + gờ chắn 0,25 m hai mép.
		_box(deck, a, b, w * 0.5, top - 0.8, top, Color("8e8b84"))
		for s in [-1.0, 1.0]:
			var off: Vector2 = n * s * (w * 0.5 - 0.15)
			_box(deck, a + off, b + off, 0.15, top, top + 0.25, Color("a9a59c"))
		# Cọc 0,6 m mỗi 6 m hai bên; cột neo mỗi 15 m; lốp chắn mỗi 4 m mạn ngoài.
		var t := 2.0
		while t < len - 1.0:
			for s in [-1.0, 1.0]:
				var c: Vector2 = a + d * t + n * s * (w * 0.5 - 0.6)
				piles.append(Transform3D(Basis(), Vector3(c.x, top - 0.8, c.y)))
			t += 6.0
		t = 4.0
		while t < len - 2.0:
			for s in [-1.0, 1.0]:
				var c: Vector2 = a + d * t + n * s * (w * 0.5 - 0.45)
				bollards.append(Transform3D(Basis(), Vector3(c.x, top, c.y)))
			t += 15.0
		t = 3.0
		while t < len - 1.0:
			for s in [-1.0, 1.0]:
				var c: Vector2 = a + d * t + n * s * (w * 0.5 + 0.12)
				var basis := Basis(Vector3.UP, atan2(n.x * s, n.y * s)) * Basis(Vector3.RIGHT, PI * 0.5)
				tyres.append(Transform3D(basis, Vector3(c.x, top - 0.55, c.y)))
			t += 4.0
		count_piers += 1
	deck.index()
	var mesh := deck.commit()
	mesh.surface_set_material(0, concrete)
	var mi := MeshInstance3D.new()
	mi.name = "PierDecks"
	mi.mesh = mesh
	add_child(mi)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	mi.add_child(body)

	var pile := CylinderMesh.new()
	pile.top_radius = 0.3
	pile.bottom_radius = 0.3
	pile.height = 8.0
	pile.radial_segments = 8
	_multi("Piles", pile, piles, concrete, Vector3(0, -4.0, 0))
	var bol := CylinderMesh.new()
	bol.top_radius = 0.22
	bol.bottom_radius = 0.16
	bol.height = 0.5
	bol.radial_segments = 10
	var bol_mat := StandardMaterial3D.new()
	bol_mat.albedo_color = Color("2b2d30")
	bol_mat.roughness = 0.6
	_multi("Bollards", bol, bollards, bol_mat, Vector3(0, 0.25, 0))
	var tyre := TorusMesh.new()
	tyre.inner_radius = 0.22
	tyre.outer_radius = 0.42
	tyre.rings = 12
	tyre.ring_segments = 6
	var tyre_mat := StandardMaterial3D.new()
	tyre_mat.albedo_color = Color("161616")
	tyre_mat.roughness = 0.9
	_multi("Fenders", tyre, tyres, tyre_mat, Vector3.ZERO)

	for bt in data.boats:
		_boat(bt, metal)
		count_boats += 1


func _multi(nm: String, mesh: Mesh, xf: Array[Transform3D], mat: Material, offset: Vector3) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i].translated_local(offset) if offset != Vector3.ZERO else xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_end = 900.0
	add_child(mmi)


## Hộp dọc đoạn a→b, nửa bề rộng hw, từ y0 tới y1 (Godot xz).
func _box(st: SurfaceTool, a: Vector2, b: Vector2, hw: float, y0: float, y1: float, c: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * hw
	var q := [a + n, b + n, b - n, a - n]
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	for p in q:
		lo.append(Vector3(p.x, y0, p.y))
		hi.append(Vector3(p.x, y1, p.y))
	var ctr := (lo[0] + lo[2] + hi[0] + hi[2]) * 0.25
	_quad(st, hi[0], hi[1], hi[2], hi[3], c, Vector3.UP)
	_quad(st, lo[3], lo[2], lo[1], lo[0], c.darkened(0.3), Vector3.DOWN)
	for i in 4:
		var j := (i + 1) % 4
		var mid := (lo[i] + lo[j] + hi[i] + hi[j]) * 0.25
		_quad(st, lo[i], lo[j], hi[j], hi[i], c.darkened(0.12), (mid - ctr).normalized())


## Tứ giác phẳng p0..p3 (thứ tự vòng), mặt quay về phía `outward`. Godot: mặt trước quấn theo chiều kim đồng hồ.
func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c: Color, outward: Vector3) -> void:
	var order := [p0, p1, p2, p0, p2, p3]
	if (p1 - p0).cross(p2 - p0).dot(outward) > 0.0:
		order = [p0, p2, p1, p0, p3, p2]
	for v in order:
		st.set_color(c)
		st.set_normal(outward)
		st.add_vertex(v)


func _boat(bt: Dictionary, metal: Material) -> void:
	var L := float(bt.length)
	var W := float(bt.width)
	var dir := Vector2(bt.dir[0], -float(bt.dir[1])).normalized()
	var ctr := Vector2(bt.center[0], -float(bt.center[1]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0xFFFFFFFF)
	var kind := str(bt.type)
	var hull := Color("7a3b2a") if kind.begins_with("barge") else (Color("2f5d8a") if kind == "tug" else Color("e8e4da"))
	var free := 1.4 if kind != "small" else 0.6 # mạn khô trên mặt nước
	var draft := 1.2 if kind != "small" else 0.4
	var y0 := SEA - draft
	var y1 := SEA + free
	var bow := L * (0.08 if kind.begins_with("barge") else 0.22)
	# Thân: lục giác (mũi nhọn ở phía +dir), boong.
	var pts := [Vector2(-L * 0.5, -W * 0.5), Vector2(L * 0.5 - bow, -W * 0.5), Vector2(L * 0.5, 0.0),
		Vector2(L * 0.5 - bow, W * 0.5), Vector2(-L * 0.5, W * 0.5)]
	var world: Array[Vector2] = []
	var nrm := Vector2(-dir.y, dir.x)
	for p in pts:
		world.append(ctr + dir * p.x + nrm * p.y)
	for i in world.size():
		var a := world[i]
		var b := world[(i + 1) % world.size()]
		var mid := (a + b) * 0.5 - ctr
		_quad(st, Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), hull, Vector3(mid.x, 0, mid.y).normalized())
	var deck_c := Color("4a4640") if kind.begins_with("barge") else Color("d9d4c8")
	for k in range(1, world.size() - 1):
		var tri := [Vector3(world[0].x, y1, world[0].y), Vector3(world[k].x, y1, world[k].y), Vector3(world[k + 1].x, y1, world[k + 1].y)]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]).y > 0.0:
			tri = [tri[0], tri[2], tri[1]]
		for v in tri:
			st.set_color(deck_c)
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	# Ca bin ở đuôi (tàu kéo, sà lan có người lái); sà lan phẳng thì không.
	if kind != "barge_flat":
		var cl := L * (0.18 if kind.begins_with("barge") else 0.35)
		var cw := W * 0.6
		var ch := 3.2 if kind != "small" else 1.2
		var c0 := ctr + dir * (-L * 0.5 + cl * 0.5 + 1.0)
		_box(st, c0 - dir * cl * 0.5, c0 + dir * cl * 0.5, cw * 0.5, y1, y1 + ch, Color("e6e2d8"))
		_box(st, c0 - dir * cl * 0.4, c0 + dir * cl * 0.4, cw * 0.52, y1 + ch * 0.55, y1 + ch * 0.85, Color("27323a"))
	st.index()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.7
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Boat_%s" % kind
	mi.mesh = mesh
	mi.visibility_range_end = 1500.0
	add_child(mi)
