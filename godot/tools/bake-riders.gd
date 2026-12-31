extends SceneTree
## Nướng tư thế ngồi xe của người đi đường (tài xế, người ngồi sau, khách xe điện) -> data/riders.json, riders.f32.
## Dùng đúng lưới người của đám đông (data/crowd.u8), xương của nhân vật chính và RidePose; mỗi tư thế là 22 ma trận 3x4 như data/crowd.u8, tính theo hệ xe.
## Chạy lại khi đổi kích thước xe trong scripts/vehicle.gd hoặc dựng lại đám đông:
##   godot --headless --path . -s res://tools/bake-riders.gd

const PEOPLE := ["nam_tre", "nam_so_mi", "nu_tre"]
const BENCHES := [Vector2(-0.29, 0.94), Vector2(0.53, 0.94), Vector2(1.36, 0.94)] # ghế khách xe điện: z, cao hông

var _rows := {}
var _data := PackedFloat32Array()
var _heads := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var crowd := Crowd.new()
	root.add_child(crowd)
	crowd._info = JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))
	for who: String in PEOPLE:
		var b := Brawler.new()
		b.crowd = crowd
		b.who = {"kind": who, "scale": 1.0, "color": Color.WHITE, "yaw": 0.0}
		b._body = Node3D.new()
		b.add_child(b._body)
		b._figure()
		b.set_physics_process(false)
		root.add_child(b)
		var sk: Skeleton3D = b.find_children("*", "Skeleton3D", true, false)[0]
		var pose := RidePose.new()
		sk.add_child(pose)
		_heads[who] = _head(crowd, who)
		for kind: String in Vehicle.KINDS:
			var spec: Dictionary = Vehicle.KINDS[kind]
			_bake(b, sk, pose, who, kind, spec, "lai")
			if spec.bike:
				_bake(b, sk, pose, who, kind, spec, "dung")
				_bake(b, sk, pose, who, kind, spec, "sau")
		for kind: String in ["xe_buyt_hong", "xe_buyt_kem", "xe_buyt_xanh"]: # ghế xe buýt: gốc ở mặt ghế
			_bake(b, sk, pose, who, kind, Vehicle.KINDS[kind], "khach")
		for i in BENCHES.size():
			_bake(b, sk, pose, who, "xe_dien", Vehicle.KINDS.xe_dien, "khach_%d" % i)
		b.queue_free()
	var f := FileAccess.open("res://data/riders.f32", FileAccess.WRITE)
	f.store_buffer(_data.to_byte_array())
	f.close()
	f = FileAccess.open("res://data/riders.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"note": "tools/bake-riders.gd: mỗi hàng 22 xương x 12 số, hệ xe (đầu xe -Z)", "rows": _rows, "heads": _heads}, "", false))
	f.close()
	print("%d tư thế, %d KB" % [_rows.size(), _data.size() * 4 / 1024])
	quit()


func _bake(b: Brawler, sk: Skeleton3D, pose: RidePose, who: String, kind: String, spec: Dictionary, what: String) -> void:
	sk.reset_bone_poses() # tư thế trước không được dồn sang tư thế sau
	b._anim.stop()
	b._anim.play("dung")
	b._anim.advance(0.01)
	var hips: Vector3 = spec.hips
	var lean := float(spec.lean)
	var feet: Array = [spec.feet[0], spec.feet[1]]
	var hands := []
	var reach := []
	var press := []
	pose.spread = 0.30 if spec.bike else 0.14
	if spec.bike:
		lean += 0.05
		var model := VehicleModels.make(kind, "vang" if kind == "xe_dien" else Color.WHITE)
		var bar := (model.find_child("co_lai", true, false) as Node3D).transform
		model.free()
		bar.basis = Basis.IDENTITY
		var g: Vector3 = spec.grips
		for s: float in [1.0, -1.0]:
			hands.append(bar * Vector3(s * g.x, g.y, g.z))
			reach.append(Vector3(-s * 0.25, -0.12, -1.0))
			press.append(Vector3(0, -1.0, 0.15))
	else:
		var model := VehicleModels.make(kind, "vang" if kind == "xe_dien" else Color.WHITE)
		var hub := (model.find_child("volang", true, false) as Node3D).transform.origin
		model.free()
		var tilt := Basis(Vector3.RIGHT, spec.get("tilt", -0.40))
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			var a := 0.35 if k == 0 else PI - 0.35
			hands.append(hub + tilt * Vector3(cos(a), sin(a), 0) * float(spec.wheel))
			reach.append(tilt * Vector3(-s * 0.35, 0.55, -0.75))
			press.append(tilt * Vector3(-s, 0.0, -0.45))
	if what == "dung":
		feet[1] = Vector3(-0.30, 0.075, 0.02)
	elif what == "sau" or what.begins_with("khach"):
		if what == "sau":
			hips = Vector3(0, hips.y + 0.05, hips.z + 0.40)
			feet = [Vector3(0.20, 0.36, hips.z - 0.10), Vector3(-0.20, 0.36, hips.z - 0.10)]
			lean = 0.10
			pose.spread = 0.42
		else:
			var at: Vector2 = Vector2(0.03, 0.09) if what == "khach" else BENCHES[int(what.right(1))]
			hips = Vector3(0, at.y, at.x)
			feet = [Vector3(0.10, at.y - 0.44, at.x - 0.44), Vector3(-0.10, at.y - 0.44, at.x - 0.44)]
			lean = -0.06
			pose.spread = 0.10
		for k in 2: # tay đặt lên đùi
			var s := 1.0 if k == 0 else -1.0
			hands[k] = Vector3(s * (0.17 if what == "sau" else 0.12), hips.y + 0.10, hips.z - 0.32)
			reach[k] = Vector3(-s * 0.35, -0.15, -1.0)
			press[k] = Vector3(0, -1.0, 0.0)
	b.global_transform = Transform3D(Basis.IDENTITY, Vector3(hips.x, 0, hips.z))
	pose.frame = sk.global_transform.affine_inverse()
	pose.hips = hips
	pose.lean = lean
	pose.turn = 0.0
	pose.feet = feet
	pose.hands = hands
	pose.reach = reach
	pose.press = press
	pose.w_hips = 1.0
	pose.w_feet = [1.0, 1.0]
	pose.w_hands = [1.0, 1.0]
	pose._process_modification()
	var rests: Dictionary = Brawler._shapes[who].rests
	var flip := Transform3D(Basis.from_scale(Vector3(-1, 1, -1)), Vector3.ZERO)
	_rows["%s/%s/%s" % [who, kind, what]] = _rows.size()
	for n: String in b.crowd._info.bones:
		var m := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)) * (rests[n] as Transform3D).affine_inverse() * flip
		for r in 3:
			_data.append_array([m.basis.x[r], m.basis.y[r], m.basis.z[r], m.origin[r]])


## Khối đầu (không kể tóc) của lưới đứng thẳng: tâm và nửa kích thước, để đội mũ bảo hiểm vừa đầu.
func _head(crowd: Crowd, who: String) -> Array:
	var raw := FileAccess.get_file_as_bytes("res://data/crowd.u8")
	var lod: Dictionary = crowd._info.people[who].lods[0]
	var v := Crowd._cut(raw, lod.v).to_float32_array()
	var bi := Crowd._cut(raw, lod.bi)
	var bw := Crowd._cut(raw, lod.bw)
	var c := Crowd._cut(raw, lod.c)
	var id: int = (crowd._info.bones as Array).find("head")
	var skin := AABB()
	var hair := AABB()
	for i in int(lod.n):
		var w := 0
		for k in 4:
			if bi[i * 4 + k] == id:
				w += bw[i * 4 + k]
		if w < 200:
			continue
		var p := Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2])
		if c[i * 4 + 1] > 127:
			hair = AABB(p, Vector3.ZERO) if hair.size == Vector3.ZERO and hair.position == Vector3.ZERO else hair.expand(p)
		else:
			skin = AABB(p, Vector3.ZERO) if skin.size == Vector3.ZERO and skin.position == Vector3.ZERO else skin.expand(p)
	print(who, " đầu ", skin, " tóc ", hair)
	return [skin.position.x, skin.position.y, skin.position.z, skin.size.x, skin.size.y, skin.size.z, hair.end.y]
