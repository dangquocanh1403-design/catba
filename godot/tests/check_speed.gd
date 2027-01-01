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
		x += 17.0
		await physics_frame
		v.settle()
		v.state = Vehicle.DRIVING
		var top := float(v.spec.top)
		var rush := v.pedalled() # xe đạp phải đạp nước rút mới tới tốc độ tối đa
		var t := 0.0
		var to60 := 0.0
		var first := 0.0 # km/h sau 1 giây giữ ga
		while v.speed * 3.6 < top - 0.5 and t < 70.0:
			v.drive(DT, 1.0, 0.0, rush)
			t += DT
			if to60 == 0.0 and v.speed * 3.6 >= minf(60.0, top * 0.9):
				to60 = t
			if absf(t - 1.0) < DT * 0.6:
				first = v.speed * 3.6
		var fastest := v.speed * 3.6
		var ran := -v.global_position.z
		# Qua dốc và gờ ở tốc độ tối đa: không được khựng.
		v.global_position = Vector3(v.global_position.x, 0, -2100)
		v._now = v.global_transform
		var low := INF
		var high := 0.0
		while v.global_position.z > -2700.0 and v.speed > 1.0:
			v.drive(DT, 1.0, 0.0, rush)
			low = minf(low, v.speed * 3.6)
			high = maxf(high, v.global_position.y)
		# Rẽ hết lái ở tốc độ tối đa rồi phanh.
		v.global_position = Vector3(0, 0, 0)
		var from := v.global_basis.z
		for i in 60:
			v.drive(DT, 1.0, 1.0, rush)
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
			v.drive(DT, 1.0, 0.0, rush)
		var wall := v.global_position.z - (v.spec.half as Vector3).z
		_ok(k, absf(fastest - top) < 1.0 and first < 16.0 and (to60 > 5.0 or top < 60.0) and top <= 140.0 and low > top * (0.7 if not rush else 0.45) and wall > -2900.2 and high < 14.0,
			"tối đa %.0f km/h sau %.1f s (%.0f m), 1 s đầu được %.0f km/h, 0-60 trong %.1f s, qua dốc chậm nhất %.0f, bay cao %.1f m, 1 s rẽ được %.0f độ, phanh %.0f m, dừng trước tường %.2f m" % [fastest, t, ran, first, to60, low, high, turned, stop, wall + 2899.0])
		v.free()
	await _smooth()
	await _brakes()
	print("%d lỗi" % _bad)
	quit(_bad)


## Độ mượt: thân xe không được giật khi đánh lái, vào ga, dừng lại; nhấp phím ở tốc độ cao chỉ lách nhẹ.
func _smooth() -> void:
	for k: String in ["oto_bon_cua", "xe_khach", "xe_tay_ga"]:
		var v := Vehicle.new()
		root.add_child(v)
		v.launch(k, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(150, 0, 0)))
		await physics_frame
		v.settle()
		v.state = Vehicle.DRIVING
		var was := 0.0
		var rate := 0.0
		var jerk := 0.0
		var pull := 0.0
		for i in 40: # vào ga
			v.drive(DT, 1.0, 0.0)
			var a := (v.speed - was) / DT
			jerk = maxf(jerk, absf(a - pull))
			pull = a
			was = v.speed
		v.speed = 60.0 / 3.6
		var spin := v._spin
		var full := 0.0
		var curve := []
		for i in 90: # giữ phím rẽ ở 60 km/h
			v.drive(DT, 0.2, 1.0)
			rate = maxf(rate, absf(v._spin - spin) / DT)
			spin = v._spin
			full = absf(spin)
			curve.append(full)
			v.speed = 60.0 / 3.6
		var late := 0.0 # giây tới lúc xe xoay được 63 % mức cua
		while curve[int(late * 60.0)] < full * 0.63:
			late += DT
		# Đánh trái, đánh phải liên tục ở 60 km/h: gia tốc xoay không được nhảy bậc.
		var snap := 0.0
		var bend := 0.0
		spin = v._spin
		for i in 180:
			v.drive(DT, 0.2, -1.0 if (i / 45) % 2 == 0 else 1.0)
			v.speed = 60.0 / 3.6
			var now := (v._spin - spin) / DT
			snap = maxf(snap, absf(now - bend) / DT if i > 0 else 0.0)
			bend = now
			spin = v._spin
		for i in 90:
			v.drive(DT, 0.2, 0.0)
		v.global_transform = Transform3D(Basis.IDENTITY, Vector3(150, 0, 0))
		v.speed = 100.0 / 3.6
		for i in 60: # nhấp phím rẽ 0,15 giây ở 100 km/h
			v.drive(DT, 0.5, 1.0 if i < 9 else 0.0)
		var tap := rad_to_deg(Vector3.FORWARD.angle_to(v.forward()))
		_ok("Êm tay " + k, rate < 2.6 and late < (0.46 if k == "xe_khach" else 0.42) and jerk < 0.4 and snap < 24.0 and tap < 3.0 and tap > 0.15 and full > 0.25, "xoay thân tăng tối đa %.1f rad/s², cua ổn định %.2f rad/s, ga giật %.1f m/s² mỗi nhịp, nhấp phím lệch %.1f độ, bắt lái sau %.2f s, đảo lái gắt nhất %.0f rad/s³" % [rate, full, jerk, tap, late, snap])
		v.free()


## Phanh êm: lực hãm không nhảy bậc lúc đạp, lúc nhả, lúc dừng hẳn; vẫn đủ ngắn để dùng trong phố.
func _brakes() -> void:
	for k: String in Vehicle.KINDS:
		var v := Vehicle.new()
		root.add_child(v)
		v.launch(k, "vang" if k == "xe_dien" else Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(150, 0, 0)))
		await physics_frame
		v.settle()
		v.state = Vehicle.DRIVING
		var from := minf(60.0, float(v.spec.top))
		var note := "từ %.0f km/h" % from
		var good := true
		for way: String in ["S", "Space"]:
			v.global_transform = Transform3D(Basis.IDENTITY, Vector3(150, 0, 0))
			v.speed = from / 3.6
			v.hand = way == "Space"
			for i in 30: # thả trôi cho phanh nhả hẳn
				v.drive(DT, 0.0, 0.0)
			v.speed = from / 3.6
			var at := v.global_position
			var was := v.speed
			var pull := 0.0
			var most := 0.0
			var jump := 0.0
			var last := 0.0
			var t := 0.0
			while v.speed > 0.0 and t < 20.0:
				v.drive(DT, -1.0 if way == "S" else 0.0, 0.0, false, way == "Space")
				var a := (was - v.speed) / DT
				if v.speed > 0.0:
					jump = maxf(jump, absf(a - pull)) if t > 0.0 else 0.0
					last = a
				pull = a
				most = maxf(most, a)
				was = v.speed
				t += DT
			var far := v.global_position.distance_to(at)
			# Đang phanh thì nhả ra ở 40 % tốc độ.
			v.speed = from / 3.6
			for i in 30:
				v.drive(DT, 0.0, 0.0)
			v.speed = from / 3.6
			while v.speed > from / 3.6 * 0.6:
				v.drive(DT, -1.0 if way == "S" else 0.0, 0.0, false, way == "Space")
			var let := 0.0
			was = v.speed
			v.drive(DT, -1.0 if way == "S" else 0.0, 0.0, false, way == "Space")
			pull = (was - v.speed) / DT
			for i in 20:
				was = v.speed
				v.drive(DT, 0.0, 0.0)
				let = maxf(let, absf((was - v.speed) / DT - pull))
				pull = (was - v.speed) / DT
			good = good and jump < 1.1 and let < 1.1 and last < 1.6 and t < 6.0 and far < 42.0
			note += "; %s: %.1f m, %.1f s, hãm mạnh nhất %.1f m/s², nhảy bậc %.2f, lúc nhả %.2f, lúc dừng %.1f" % [way, far, t, most, jump, let, last]
		v.free()
		_ok("Phanh êm " + k, good, note)
