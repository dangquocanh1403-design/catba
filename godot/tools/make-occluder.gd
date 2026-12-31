extends SceneTree
## Dựng tấm che khuất của núi, đồi (data/che_khuat.res) cho occlusion culling: thứ nằm khuất sau núi thì card đồ họa không phải vẽ.
## Lưới STEP m, mỗi đỉnh lấy chỗ THẤP nhất quanh nó rồi hạ thêm DROP m, nên tấm che luôn nằm trong lòng núi, không che nhầm thứ nhìn thấy được.
## Chạy lại sau khi đổi mặt đất (sau mọi lần bake): godot --headless --path godot -s res://tools/make-occluder.gd  (khoảng 2 phút)

const STEP := 30.0
const FINE := 10.0 # m, bước lấy mẫu; STEP là bội số
const DROP := 1.5
const LOWEST := 5.0 # m: đất thấp hơn mức này gần như phẳng, không che được gì
const CAVE_ROOM := 80.0 # m quanh hang, hầm: để hở, vì đứng bên trong là đứng dưới mặt đất

var m: Node


func _initialize() -> void:
	root.disable_3d = true
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run()


func _run() -> void:
	while not m.built:
		await process_frame
	var t: IslandTerrain = m.terrain
	var caves: Array[Vector2] = []
	for tun: Dictionary in t.bay.tunnels:
		for k in 5:
			caves.append(tun.a.lerp(tun.b, k / 4.0))
	for n: String in ["Fort", "HospitalCave"]:
		_centres(m.find_child(n, true, false), caves)
	for n: Node in m.find_children("*Cave*", "Node3D", true, false):
		_centres(n, caves)
	print("%d điểm hang, hầm để hở" % caves.size())
	var x0: float = t.west
	var z0: float = -t.north
	var k := int(STEP / FINE)
	var cols := int(t.width * t.resolution / STEP) + 1
	var rows := int(t.height * t.resolution / STEP) + 1
	var w := (cols - 1) * k + 1
	var h := (rows - 1) * k + 1
	var raw := PackedFloat32Array()
	raw.resize(w * h)
	for j in h:
		for i in w:
			raw[j * w + i] = t.height_at(x0 + i * FINE, z0 + j * FINE)
	# Nhỏ nhất theo từng chiều, trong tầm một ô (cả hai phía).
	var a := PackedFloat32Array()
	a.resize(cols * h)
	for j in h:
		for c in cols:
			var lo := INF
			for i in range(maxi(c * k - k, 0), mini(c * k + k, w - 1) + 1):
				lo = minf(lo, raw[j * w + i])
			a[j * cols + c] = lo
	var verts := PackedVector3Array()
	for r in rows:
		for c in cols:
			var lo := INF
			for j in range(maxi(r * k - k, 0), mini(r * k + k, h - 1) + 1):
				lo = minf(lo, a[j * cols + c])
			verts.append(Vector3(x0 + c * STEP, lo - DROP, z0 + r * STEP))
	var used := {}
	var out := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in rows - 1:
		for c in cols - 1:
			var o := r * cols + c
			var q := [o, o + 1, o + cols, o + cols + 1]
			if maxf(maxf(verts[q[0]].y, verts[q[1]].y), maxf(verts[q[2]].y, verts[q[3]].y)) < LOWEST:
				continue
			var mid := Vector2(verts[o].x + STEP * 0.5, verts[o].z + STEP * 0.5)
			if caves.any(func(p: Vector2) -> bool: return p.distance_to(mid) < CAVE_ROOM):
				continue
			for v: int in [q[0], q[1], q[2], q[1], q[3], q[2]]:
				if not used.has(v):
					used[v] = out.size()
					out.append(verts[v])
				idx.append(used[v])
	var occ := ArrayOccluder3D.new()
	occ.set_arrays(out, idx)
	var err := ResourceSaver.save(occ, "res://data/che_khuat.res", ResourceSaver.FLAG_COMPRESS)
	print("che_khuat.res: %d đỉnh, %d tam giác, lỗi %d" % [out.size(), idx.size() / 3, err])
	quit(err)


func _centres(n: Node, into: Array[Vector2]) -> void:
	if n == null:
		return
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false) + ([n] if n is GeometryInstance3D else []):
		var c := (g.global_transform * g.get_aabb()).get_center()
		var p := Vector2(c.x, c.z)
		if not into.any(func(q: Vector2) -> bool: return q.distance_to(p) < 15.0):
			into.append(p)
