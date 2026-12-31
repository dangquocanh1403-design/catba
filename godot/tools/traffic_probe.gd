extends SceneTree
## Đo mạng đường trên map thật cho xe NPC (tools/traffic.py gọi, xem hướng dẫn ở đầu tệp đó).
##   --no-fleet                      coi như không có xe đậu (tìm làn trước, rồi dời xe đậu lấn làn: tests/find_parking.gd --clear-lanes)
##   --dump=tệp.json                 ghi mọi dải đường (như minimap) và chỗ người đứng, đi bộ
##   --probe=vào.f32 --out=ra.f32    mỗi điểm vào: x, z, hướng dx, dz, nửa bề rộng. Mỗi điểm ra: 33 cột ngang (cách 0,5 m, từ -8 m tới 8 m bên phải),
##                                   mỗi cột: cao độ mặt đất, vật cản (0 trống, 1 vướng xe con, 2 chỉ vướng xe cao)
##   --follow                        đi cùng --probe: các điểm nối nhau thành tuyến, dò theo cao độ điểm trước (qua cầu), dùng cho tools/bus.py
##   --who=x,bắc;x,bắc              tên các vật có va chạm quanh từng chỗ
##   --verify-bus=ra.f32             cho thân xe buýt đứng ở từng điểm của data/bus.f32: vướng ở giữa, khi dịch trái 0,5 m, khi dịch phải 0,5 m
##   --verify=ra.f32                 cho thân xe máy, ô tô, xe khách đứng ở từng điểm của data/traffic.f32: mặt đường dưới bánh xe máy, xe máy có vướng, như thế với ô tô, xe khách có vướng
const COLS := 33


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	_run(m, args)


func _run(m: Node, args: Dictionary) -> void:
	await physics_frame
	await physics_frame
	if args.has("dump"):
		var out := []
		for l: Array in m.hud.map.lines:
			var pts := []
			for p: Vector2 in l[0]:
				pts.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(m.terrain.surface_at(p.x, p.y), 0.01)])
			out.append([pts, l[1], l[2], l[3]])
		var folk := []
		for p: Dictionary in m.find_child("Crowd", false, false)._people:
			folk.append(Array(p.path).map(func(v: Vector3) -> Array: return [snappedf(v.x, 0.01), snappedf(v.z, 0.01), snappedf(v.y, 0.01)]))
		_write(args.dump, JSON.stringify({"lines": out, "people": folk}).to_utf8_buffer())
	if args.has("who"): # vật có va chạm quanh các chỗ x,bắc;x,bắc (bán kính 3 m)
		for one: String in str(args.who).split(";"):
			var c := one.split(",")
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = CylinderShape3D.new()
			q.shape.radius = 3.0
			q.shape.height = 2.0
			q.transform.origin = Vector3(float(c[0]), m.terrain.surface_at(float(c[0]), -float(c[1])) + 1.3, -float(c[1]))
			print("VẬT ", one, " ", q.transform.origin.y - 1.3)
			for h: Dictionary in m.get_world_3d().direct_space_state.intersect_shape(q, 12):
				print("  VẬT ", (h.collider as Node).get_path(), " ", (h.collider as Node3D).global_position.snappedf(0.1))
	if args.has("probe"):
		_probe(m, FileAccess.get_file_as_bytes(args.probe).to_float32_array(), args.out)
	if args.has("verify-bus"):
		await _verify_bus(m, args["verify-bus"])
	if args.has("verify"):
		await _verify(m, args.verify)
	quit()


func _write(path: String, raw: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(raw)
	f.close()


func _probe(m: Node, at: PackedFloat32Array, path: String) -> void:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var skip: Array[RID] = [m.player.get_rid()]
	for c: Vehicle in m.fleet.cars:
		skip.append(c.get_rid())
	var low := BoxShape3D.new()
	low.size = Vector3(0.5, 1.15, 2.0)
	var high := BoxShape3D.new()
	high.size = Vector3(0.5, 1.7, 2.0)
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.exclude = skip
	var box := PhysicsShapeQueryParameters3D.new()
	box.collision_mask = 1
	box.exclude = skip if "--no-fleet" in OS.get_cmdline_user_args() else [m.player.get_rid()]
	var out := PackedFloat32Array()
	out.resize(at.size() / 5 * COLS * 2)
	var o := 0
	var follow := "--follow" in OS.get_cmdline_user_args()
	var level := 0.0
	for i in range(0, at.size(), 5):
		var dir := Vector3(at[i + 2], 0, at[i + 3])
		var right := Vector3(-dir.z, 0, dir.x)
		var mid := Vector3(at[i], 0, at[i + 1])
		var around := Basis(right, Vector3.UP, -dir)
		var last: float = m.terrain.surface_at(mid.x, mid.z)
		if follow and i > 0 and Vector2(at[i] - at[i - 5], at[i + 1] - at[i - 4]).length() < 3.0: # trên cầu: mặt cầu cao hơn mặt đất
			last = level
		ray.from = Vector3(mid.x, last + 2.2, mid.z)
		ray.to = Vector3(mid.x, last - 4.0, mid.z)
		var hit := space.intersect_ray(ray)
		level = last if hit.is_empty() else (hit.position as Vector3).y
		for k in COLS:
			var off := (k - 16) * 0.5
			var y := NAN
			var bad := 1.0
			if absf(off) <= at[i + 4] + 0.6:
				var p := mid + right * off
				ray.from = Vector3(p.x, level + 1.0, p.z)
				ray.to = Vector3(p.x, level - 1.5, p.z)
				hit = space.intersect_ray(ray)
				if not hit.is_empty() and (hit.normal as Vector3).y > 0.75:
					y = (hit.position as Vector3).y
					box.shape = low
					box.transform = Transform3D(around, Vector3(p.x, y + 0.45 + 0.575, p.z))
					bad = 1.0 if not space.intersect_shape(box, 1).is_empty() else 0.0
					if bad == 0.0 and at[i + 4] >= 3.2:
						box.shape = high
						box.transform.origin.y = y + 1.7 + 0.85
						bad = 2.0 if not space.intersect_shape(box, 1).is_empty() else 0.0
			out[o] = y
			out[o + 1] = bad
			o += 2
	_write(path, out.to_byte_array())
	print("Đo %d điểm" % (at.size() / 5))


func _verify(m: Node, path: String) -> void:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var t := Traffic.new()
	t._read()
	var hulls := []
	for kind: String in ["xe_tay_ga", "xe_16_cho", "xe_khach"]:
		var v := Vehicle.new()
		v.spec = Vehicle.KINDS[kind]
		hulls.append(v._hull().shape)
		v.free()
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.exclude = [m.player.get_rid()]
	for c: Vehicle in m.fleet.cars:
		ray.exclude = ray.exclude + [c.get_rid()]
	await _plant(m, t.pts)
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	q.exclude = [m.player.get_rid()]
	var out := PackedFloat32Array()
	for s: Dictionary in t.segs:
		var a: int = s.at
		var n: int = s.n
		for i in range(a, a + n):
			var way := (t.pts[mini(i + 1, a + n - 1)] - t.pts[maxi(i - 1, a)]).normalized()
			var right := way.cross(Vector3.UP).normalized()
			for k in 3:
				var p := t.pts[i] + t.side[i] * (t.lat[i] if k == 0 else 0.0)
				if k > 0: # ô tô nằm trên dây cung nối hai trục bánh, ở khúc cua thì thân lấn vào phía trong
					var half := 1.6 if k == 1 else 2.95
					var j := i
					while j < a + n - 1 and t.run[j] - t.run[i] < half:
						j += 1
					var g := i
					while g > a and t.run[i] - t.run[g] < half:
						g -= 1
					if g < i and j > i:
						var u := inverse_lerp(t.run[g], t.run[j], t.run[i])
						var w := t.pts[g].lerp(t.pts[j], u)
						p = Vector3(w.x, p.y, w.z)
						way = (t.pts[j] - t.pts[g]).normalized()
						right = way.cross(Vector3.UP).normalized()
				if k < 2:
					ray.from = p + Vector3.UP * 1.3
					ray.to = p - Vector3.UP * 1.6
					var hit := space.intersect_ray(ray)
					if not hit.is_empty():
						p.y = (hit.position as Vector3).y
					out.append(p.y if not hit.is_empty() else NAN)
				q.shape = hulls[k]
				q.transform = Transform3D(Basis(right, right.cross(way), -way), p + Vector3.UP * 0.10)
				out.append(0.0 if space.intersect_shape(q, 1).is_empty() else 1.0)
	_write(path, out.to_byte_array())
	print("Soát %d điểm" % (out.size() / 5))

## Thân cây chỉ có va chạm quanh người chơi (scripts/solids.gd): dựng tạm cây dọc các điểm `pts`.
func _plant(m: Node, pts: PackedVector3Array) -> void:
	if ResourceLoader.exists("res://scripts/solids.gd"):
		var solids: GDScript = load("res://scripts/solids.gd")
		var by := {}
		for p in pts:
			by[Vector2i(floori(p.x / 6.0), floori(p.z / 6.0))] = true
		var body := StaticBody3D.new()
		m.add_child(body)
		var trees := 0
		for list: PackedFloat32Array in (solids.get("_wood") as Dictionary).values():
			for i in range(0, list.size(), 5):
				var c := Vector2i(floori(list[i] / 6.0), floori(list[i + 2] / 6.0))
				if by.has(c) or by.has(c + Vector2i(1, 0)) or by.has(c - Vector2i(1, 0)) or by.has(c + Vector2i(0, 1)) or by.has(c - Vector2i(0, 1)):
					solids.add_trunk(body, Vector3(list[i], list[i + 1], list[i + 2]), list[i + 3], list[i + 4])
					trees += 1
		await physics_frame
		await physics_frame
		print("Dựng %d thân cây ven làn" % trees)


func _verify_bus(m: Node, path: String) -> void:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bus.json"))
	var raw := FileAccess.get_file_as_bytes("res://data/bus.f32").to_float32_array()
	var pts := PackedVector3Array()
	for i in range(0, raw.size(), 4):
		pts.append(Vector3(raw[i], raw[i + 1], raw[i + 2]))
	await _plant(m, pts)
	var out := PackedFloat32Array()
	for r: Dictionary in info.routes:
		var spec: Dictionary = Vehicle.KINDS[BusLines.KIND[r.id]]
		var v := Vehicle.new()
		v.spec = spec
		var q := PhysicsShapeQueryParameters3D.new()
		q.collision_mask = 1
		q.exclude = [m.player.get_rid()]
		q.shape = v._hull().shape
		v.free()
		var a := int(r.at)
		var n := int(r.n)
		var half := roundi(float(spec.axle[1]))
		for i in range(a, a + n):
			var f := pts[mini(i + half, a + n - 1)]
			var g := pts[maxi(i - half, a)]
			var way := (f - g).normalized()
			var right := way.cross(Vector3.UP).normalized()
			var p := (f + g) * 0.5 if i - half >= a and i + half < a + n else pts[i]
			for side: float in [0.0, -0.5, 0.5]:
				q.transform = Transform3D(Basis(right, right.cross(way), -way), p + right * side + Vector3.UP * 0.10)
				var hits := space.intersect_shape(q, 1)
				out.append(0.0 if hits.is_empty() else 1.0)
				if side == 0.0 and not hits.is_empty() and "--names" in OS.get_cmdline_user_args():
					print("  ", r.id, " ", p.snappedf(0.1), " ", (hits[0].collider as Node).get_path())
	_write(path, out.to_byte_array())
	print("Soát %d điểm" % (out.size() / 3))
