extends SceneTree
## Đo tốc độ tối đa, thời gian lên tốc độ, quãng phanh, độ êm khi chạy nhanh của từng kiểu xe trên đường băng phẳng có dốc và gờ (không nạp bản đồ, dưới 1 phút).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_speed.gd
const DT := 1.0 / 60.0
var _bad := 0


func _initialize() -> void:
	_run()


func _slab(size: Vector3, at: Vector3, tilt := 0.0) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	b.position = at
	b.rotation.x = tilt
	root.add_child(b)


func _ok(what: String, good: bool, note: String) -> void:
	if not good:
		_bad += 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _run() -> void:
	Keys.setup({})
	_slab(Vector3(400, 1, 6000), Vector3(0, -0.5, 0))
	# Dốc lên 12 % rồi xuống, cách vạch xuất phát 2,2 km, và gờ cao 12 cm sau đó 300 m.
	_slab(Vector3(400, 1, 60), Vector3(0, 2.9, -2200), atan(0.12))
	_slab(Vector3(400, 1, 60), Vector3(0, 2.9, -2259), -atan(0.12))
	_slab(Vector3(400, 0.24, 4), Vector3(0, 0, -2560))
	_slab(Vector3(400, 8, 2), Vector3(0, 4, -2900))
	await physics_frame
	var x := -180.0
	for k: String in Vehicle.KINDS:
		var v := Vehicle.new()
		root.add_child(v)
		v.launch(k, "vang" if k == "xe_dien" else Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		x += 24.0
		await physics_frame
		v.settle()
		v.state = Vehicle.DRIVING
		var top := float(v.spec.top)
		var t := 0.0
		var to60 := 0.0
		while v.speed * 3.6 < top - 0.5 and t < 60.0:
			v.drive(DT, 1.0, 0.0)
			t += DT
			if to60 == 0.0 and v.speed * 3.6 >= minf(60.0, top * 0.9):
				to60 = t
		var fastest := v.speed * 3.6
		var ran := -v.global_position.z
		# Qua dốc và gờ ở tốc độ tối đa: không được khựng.
		v.global_position = Vector3(v.global_position.x, 0, -2100)
		v._now = v.global_transform
		var low := INF
		var high := 0.0
		while v.global_position.z > -2700.0 and v.speed > 1.0:
			v.drive(DT, 1.0, 0.0)
			low = minf(low, v.speed * 3.6)
			high = maxf(high, v.global_position.y)
		# Rẽ hết lái ở tốc độ tối đa rồi phanh.
		v.global_position = Vector3(0, 0, 0)
		var from := v.global_basis.z
		for i in 60:
			v.drive(DT, 1.0, 1.0)
		var turned := rad_to_deg(from.angle_to(v.global_basis.z))
		var at := v.global_position
		var v0 := v.speed
		while v.speed > 0.0:
			v.drive(DT, 0.0, 0.0, false, true)
		var stop := v.global_position.distance_to(at)
		# Tông tường 8 m ở tốc độ tối đa: không được xuyên qua.
		v.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, -2700))
		v.speed = v0
		for i in 600:
			v.drive(DT, 1.0, 0.0)
		var wall := v.global_position.z - (v.spec.half as Vector3).z
		_ok(k, absf(fastest - top) < 1.0 and low > top * 0.7 and wall > -2900.2 and high < 14.0,
			"tối đa %.0f km/h sau %.1f s (%.0f m), 0-60 trong %.1f s, qua dốc chậm nhất %.0f, bay cao %.1f m, 1 s rẽ được %.0f độ, phanh %.0f m, dừng trước tường %.2f m" % [fastest, t, ran, to60, low, high, turned, stop, wall + 2899.0])
		v.free()
	print("%d lỗi" % _bad)
	quit(_bad)
