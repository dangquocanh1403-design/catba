extends SceneTree
## Thử vật lý va chạm trên sân trống, không nạp bản đồ (khoảng nửa phút):
## xe đâm tường, xe đâm xe, xe máy văng người, nhảy khỏi xe, bay dốc, lật, trượt đuôi, chìm, cháy nổ; người ngã cao, đâm tường, trèo tường, lăn dốc.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_physics.gd [-- --only=tên]
var _bad := 0
var _only := ""
var _p: Player
var walking := true
var player: Player
var fleet := Garage.new()
var _stage: Node3D


class Garage extends RefCounted:
	var cars: Array[Vehicle] = []
	var extra: Array[Vehicle] = [] # như Fleet.extra


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only = a.substr(7)
	_run()


func _slab(size: Vector3, at: Vector3, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	b.position = at
	b.rotation = rot
	_stage.add_child(b)
	return b


func _ok(what: String, good: bool, note := "") -> void:
	if not good:
		_bad += 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _fresh() -> void:
	if _stage:
		_p.stand_now()
		_stage.free()
	_stage = Node3D.new()
	fleet.cars.clear()
	root.add_child(_stage)
	_slab(Vector3(900, 1, 3000), Vector3(0, -0.5, 0))
	var s := Smash.new(self)
	_stage.add_child(s)
	_p = Player.new()
	_p.sea_level = -50.0
	_p.vitals = Vitals.new()
	_stage.add_child(_p.vitals)
	_stage.add_child(_p)
	player = _p
	_p.vitals._grace = 0.0
	await physics_frame


func _car(kind: String, at := Vector3.ZERO, yaw := 0.0, drive := true) -> Vehicle:
	var v := Vehicle.new()
	_stage.add_child(v)
	fleet.cars.append(v)
	v.launch(kind, "vang" if kind == "xe_dien" else Color.WHITE, Transform3D(Basis(Vector3.UP, yaw), at))
	await physics_frame
	v.settle()
	if drive:
		_p.global_position = at + Vector3(-1.5, 0.1, 0)
		v.board(_p)
		v.state = Vehicle.ENTERING
		v._u = 0.98
		_p.gear.finish()
		await _wait(0.2)
	return v


## Đẩy xe tới tốc độ (km/h) rồi thả cho lao đi.
func _ram(v: Vehicle, kmh: float, seconds := 1.2) -> void:
	v.speed = kmh / 3.6
	await _wait(seconds)


func _run() -> void:
	Keys.setup({})
	seed(5)
	for t: String in ["tuong", "ben", "goc", "xe_xe", "do_vat", "xe_may", "nhay", "doc", "lat", "truot", "chim", "no", "sua", "xang", "dam_nhieu", "nguoi_nga", "nguoi_tuong", "nguoi_treo", "nguoi_doc"]:
		if _only == "" or _only == t:
			await call("_t_" + t)
	print("%d lỗi" % _bad)
	quit(_bad)


func _t_tuong() -> void:
	for kmh: float in [20.0, 60.0, 100.0, 170.0]:
		await _fresh()
		_slab(Vector3(40, 6, 1), Vector3(0, 3, -12.5))
		var v := await _car("oto_bon_cua")
		await _ram(v, kmh, 1.5)
		var d := v.damage
		var deep := 0.0
		await _wait(0.3)
		if d and not d._skins[0].base.is_empty():
			var a: PackedVector3Array = d._skins[0].base[0][Mesh.ARRAY_VERTEX]
			var b: PackedVector3Array = d._skins[0].now[0][Mesh.ARRAY_VERTEX]
			for i in a.size():
				deep = maxf(deep, a[i].distance_to(b[i]))
		var want: Vector2 = {20.0: Vector2(985, 1000), 60.0: Vector2(900, 975), 100.0: Vector2(720, 880), 170.0: Vector2(280, 600)}[kmh]
		var blood: Vector2 = {20.0: Vector2(100, 100), 60.0: Vector2(94, 99.9), 100.0: Vector2(82, 95), 170.0: Vector2(56, 80)}[kmh]
		_ok("Ô tô đâm tường %d km/h" % kmh, d.engine >= want.x and d.engine <= want.y and v.global_position.z > -11.0 and (deep > 0.02 or kmh < 30.0) and d.lost.is_empty() and d.power() > 0.0 and _p.vitals.health >= blood.x and _p.vitals.health <= blood.y,
			"máy %.0f, thân %.0f, móp %.2f m, kính %d, máu %.0f, rụng %s, %s" % [d.engine, d.body, deep, d.glass, _p.vitals.health, d.lost.keys(), d.words()])


## Đâm đi đâm lại 100 km/h: bao nhiêu cú thì rụng bánh, chết máy.
func _t_ben() -> void:
	await _fresh()
	var v := await _car("oto_bon_cua")
	var wheel := 0
	var dead := 0
	v._hurt_kit()
	for i in range(1, 30):
		v.damage.hit(28.0, v.to_global(Vector3(-0.6, 0.5, -1.9)), Vector3(0, 0, 1))
		if wheel == 0 and not v.damage.lost.is_empty():
			wheel = i
		if dead == 0 and v.damage.engine <= VehicleDamage.DEAD:
			dead = i
		if v.damage.burning:
			break
	_ok("Đâm 100 km/h liên tiếp mới rụng bánh, chết máy", wheel >= 4 and dead >= 4, "rụng ở cú %d, chết máy ở cú %d" % [wheel, dead])


func _t_goc() -> void:
	await _fresh()
	_slab(Vector3(6, 6, 1), Vector3(3.4, 3, -14.5))
	var v := await _car("oto_nho")
	await _ram(v, 70.0, 0.6)
	var most := absf(v.twist)
	await _wait(1.2)
	var turned := rad_to_deg(v._yaw())
	_ok("Đâm lệch một góc thì xe xoay", absf(turned) > 15.0, "xoay %.0f độ, còn %.1f m/s, xoáy %.1f" % [turned, v.planar().length(), most])


func _t_xe_xe() -> void:
	await _fresh()
	var other := await _car("oto_nho", Vector3(0.2, 0, -14), PI * 0.5, false)
	var v := await _car("xe_tai")
	var from := other.global_position
	await _ram(v, 60.0, 2.5)
	_ok("Xe tải húc xe con: xe con văng, xe tải còn đà", other.global_position.distance_to(from) > 3.0 and other.damage != null and v.global_position.z < -14.0, "xe con trôi %.1f m, máy xe con %.0f, máy xe tải %.0f, xe tải ở z %.1f" % [other.global_position.distance_to(from), other.damage.engine if other.damage else -1.0, v.damage.engine if v.damage else -1.0, v.global_position.z])
	await _wait(5.0)
	_ok("Xe con dừng hẳn, ngủ lại", not other.is_physics_processing(), "%.2f m/s, xoáy %.2f, lỏng %s" % [other.planar().length(), other.twist, other.loose])


func _t_do_vat() -> void:
	await _fresh()
	var lamps := StreetLights.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = 1
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var stick := CylinderShape3D.new()
	stick.radius = 0.11
	stick.height = 7.0
	shape.shape = stick
	shape.position = Vector3(0.3, 3.5, -12)
	body.add_child(shape)
	_stage.add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(0.18, 7, 0.18)
	Smash.breakable(shape, {"tough": 6.0, "mass": 90.0, "carry": 0.35, "box": box, "center": Vector3(0, 3.5, 0), "at": Transform3D(Basis.IDENTITY, Vector3(0.3, 0, -12)), "pics": [[mm, 0]]})
	lamps.free()
	var v := await _car("oto_gam_cao")
	await _ram(v, 70.0, 1.0)
	_ok("Tông gãy cột đèn, xe đi tiếp", shape.disabled and v.planar().length() > 10.0 and Smash._one._loose.size() == 1, "còn %.0f km/h, máy %.0f" % [v.planar().length() * 3.6, v.damage.engine if v.damage else 1000.0])


func _t_xe_may() -> void:
	for kmh: float in [15.0, 45.0, 80.0, 120.0]:
		await _fresh()
		_slab(Vector3(40, 1.0, 1), Vector3(0, 0.5, -10.5)) # tường thấp: người phải bay qua
		var v := await _car("xe_so")
		await _ram(v, kmh, 0.3 + 34.0 / kmh)
		var flew := _p.riding == null
		var far := 0.0
		var top := 0.0
		var t := 0.0
		while t < 9.0 and (_p.fallen() or t < 0.2):
			await physics_frame
			t += 1.0 / 60.0
			top = maxf(top, _p.global_position.y)
			far = minf(far, _p.global_position.z)
		await _wait(2.0)
		if kmh < 20.0:
			_ok("Xe máy chạm tường %d km/h: vẫn ngồi trên xe" % kmh, not flew)
		else:
			_ok("Xe máy đâm tường %d km/h: văng người" % kmh, flew and _p.vitals.health < 99.0 and _p.vitals.health > 54.0 and v.fallen and (not _p.fallen() or _p.vitals.health <= 0.0) and v.loose == null and _p.global_position.y < 1.2 and _p.global_position.y > -0.2,
				"bay tới z %.1f, máu còn %.0f, %.1f giây thì đứng dậy, xe %s" % [far, _p.vitals.health, t, "nằm" if v.fallen else "đứng"])
		if kmh == 45.0:
			await _wait(0.4)
			_p.global_position = v.global_position + Vector3(-1.2, 0.1, 0)
			v.board(_p)
			var on := false
			for i in 400:
				await physics_frame
				on = on or v.state == Vehicle.DRIVING and _p.gear.ready_to_go() # văng ra vẫn đội mũ nên khỏi đội lại
			_ok("Dựng xe máy đổ dậy và lái tiếp", on and not v.fallen and v.global_basis.y.y > 0.95)


func _t_nhay() -> void:
	await _fresh()
	var v := await _car("oto_nho")
	v.speed = 15.0
	await physics_frame
	v.leave()
	v.leave()
	await _wait(0.3)
	var out := _p.fallen()
	for i in 300:
		await physics_frame
		if _only != "" and i % 15 == 0:
			print("   ", _p.ragdoll.time, " ", _p.ragdoll.speed, " chạm ", _p.ragdoll.grounded, " yên ", _p.ragdoll._still, " ", _p.ragdoll.centre())
	_ok("Bấm hai lần: nhảy khỏi xe đang chạy", out and _p.riding == null and not _p.fallen() and _p.vitals.health > 40.0 and v.planar().length() < 0.1, "ngã %s, đang nằm %s, xe còn %.1f m/s, máu %.0f, cách xe %.0f m" % [out, _p.fallen(), v.planar().length(), _p.vitals.health, _p.global_position.distance_to(v.global_position)])


func _t_doc() -> void:
	await _fresh()
	_slab(Vector3(20, 1, 14), Vector3(0, 0.95, -40), Vector3(atan(0.25), 0, 0))
	var v := await _car("oto_gam_cao")
	v.speed = 32.0
	var high := 0.0
	var air := 0
	for i in 260:
		await physics_frame
		high = maxf(high, v.global_position.y)
		if _only != "" and i % 10 == 0:
			print("   ", i, " ", v.global_position.snappedf(0.1), " v ", v.planar().length(), " chúi ", snappedf(v.global_basis.z.y, 0.01), " up ", snappedf(v.global_basis.y.y, 0.01), " đất ", v.grounded, " lỏng ", v.loose != null)
		air += 0 if v.grounded and v.loose == null else 1
	_ok("Bay qua dốc rồi đáp trên bánh", high > 2.8 and air > 40 and v.grounded and v.loose == null and v.global_basis.y.y > 0.9, "cao %.1f m, trên không %.1f giây, còn %.0f km/h, máy %.0f" % [high, air / 60.0, v.planar().length() * 3.6, v.damage.engine if v.damage else 1000.0])


func _t_lat() -> void:
	await _fresh()
	_slab(Vector3(8, 1, 300), Vector3(-5.4, 1.9, -100), Vector3(0, 0, -0.75)) # bờ dốc 43 độ chạy dọc bên trái
	var v := await _car("oto_gam_cao")
	v.speed = 24.0
	v.slip = -9.0
	var over := 1.0
	for i in 420:
		await physics_frame
		over = minf(over, v.global_basis.y.y)
		if _only != "" and i % 20 == 0:
			print("   ", i, " ", v.global_position.snappedf(0.1), " v ", v.planar().length(), " up ", snappedf(v.global_basis.y.y, 0.01), " roll ", v._roll, " lỏng ", v.loose != null)
	_ok("Một bên bánh trèo bờ dốc thì xe lật", over < 0.5, "nghiêng nhất up.y %.2f, giờ %.2f" % [over, v.global_basis.y.y])
	# Lật ngửa hẳn: lắc A/D để lật lại.
	await _fresh()
	v = await _car("oto_nho")
	v.let_go(Vector3.UP * 0.5, Vector3.ZERO)
	v.loose.global_transform = Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 1.9, 0))
	await _wait(2.0)
	var down := v.global_basis.y.y
	Input.action_press("move_right")
	var back := false
	for i in 600:
		await physics_frame
		if v.loose == null:
			back = true
			break
	Input.action_release("move_right")
	_ok("Xe ngửa bụng: giữ D thì lật lại được", down < -0.5 and back and v.global_basis.y.y > 0.9, "up.y %.2f -> %.2f" % [down, v.global_basis.y.y])


func _t_truot() -> void:
	await _fresh()
	var v := await _car("oto_bon_cua")
	v.speed = 24.0
	Input.action_press("nhay")
	Input.action_press("move_right")
	var most := 0.0
	for i in 70:
		await physics_frame
		most = maxf(most, absf(v.slip))
	Input.action_release("nhay")
	Input.action_release("move_right")
	var yaw := rad_to_deg(v._yaw())
	await _wait(2.0)
	_ok("Phanh tay trượt đuôi, rồi bám lại", most > 4.0 and absf(v.slip) < 0.5 and absf(yaw) > 40.0, "trượt ngang %.1f m/s, quay %.0f độ, còn %.0f km/h" % [most, yaw, v.speed * 3.6])
	# Rẽ thường không được trượt.
	await _fresh()
	v = await _car("oto_bon_cua")
	v.speed = 24.0
	Input.action_press("move_right")
	Input.action_press("move_forward")
	most = 0.0
	for i in 90:
		await physics_frame
		most = maxf(most, absf(v.slip))
	Input.action_release("move_right")
	Input.action_release("move_forward")
	_ok("Rẽ bình thường thì bám đường", most < 0.6 and v.speed > 22.0, "trượt %.2f m/s, %.0f km/h" % [most, v.speed * 3.6])


func _t_chim() -> void:
	await _fresh()
	_stage.get_child(0).position = Vector3(0, -8.5, 0)
	_slab(Vector3(20, 1, 40), Vector3(0, -0.5, 10))
	var v := await _car("oto_nho", Vector3(0, 0, 5))
	v.sea_level = -1.0
	_p.sea_level = -1.0
	v.speed = 18.0
	for i in 150:
		await physics_frame
		if _only != "" and i % 15 == 0:
			print("   ", v.global_position, v.planar(), v.loose, v.grounded, v._fall, v.sunk)
	var wet := v.sunk and _p.riding == v
	await _wait(9.0)
	_ok("Lao xuống nước: chìm, người bơi ra", wet and _p.riding == null and _p.swimming and v.global_position.y < -3.0 and not v.damage.burning, "lúc 2,5 giây đang chìm %s, xe ở độ sâu %.1f m, người %.1f, bơi %s" % [wet, -1.0 - v.global_position.y, _p.global_position.y, _p.swimming])


func _t_no() -> void:
	await _fresh()
	var near := await _car("oto_bon_cua", Vector3(3.2, 0, 0), 0.0, false)
	var v := await _car("oto_nho")
	v.damage.engine = 20.0
	v.damage.hit(20.0, v.to_global(Vector3(0, 0.5, -1.8)), Vector3(0, 0, 1))
	_ok("Đâm tiếp khi máy đã nát thì cháy", v.damage.burning, v.status().replace("\n", " | "))
	v.leave()
	await _wait(3.0)
	var out := _p.riding == null
	_p.global_position = Vector3(-5.5, 0.1, 0)
	await _wait(9.0)
	_ok("Chín giây sau thì nổ, hất xe kế bên và người đứng gần", out and v.ruined() and near.damage != null and near.damage.body < 970.0 and _p.vitals.health < 90.0, "máu %.0f, xe bên cạnh thân %.0f, dịch %.1f m" % [_p.vitals.health, near.damage.body if near.damage else 1000.0, near.global_position.distance_to(Vector3(3.2, 0, 0))])
	await _wait(8.0)
	_ok("Xác xe nằm yên", v.loose == null and not v.is_physics_processing(), "lỏng %s" % v.loose)
	v.go_home()
	_ok("Về chỗ đậu thì như mới", not v.ruined() and v.damage.engine == 1000.0 and v.global_position.distance_to(Vector3.ZERO) < 0.2 and not v.fallen)


func _t_sua() -> void:
	await _fresh()
	_slab(Vector3(40, 6, 1), Vector3(0, 3, -12.5))
	var v := await _car("oto_gam_cao")
	await _ram(v, 90.0, 1.5)
	await _wait(0.4)
	var hurt := v.damage.engine
	v.repair()
	var s: Dictionary = v.damage._skins[0]
	_ok("Sửa xe: vỏ, máy trở lại như mới", hurt < 900.0 and v.damage.power() == 1.0 and (s.now[0][Mesh.ARRAY_VERTEX] as PackedVector3Array) == (s.base[0][Mesh.ARRAY_VERTEX] as PackedVector3Array))


## Xăng: hao theo quãng đường, cạn thì tắt máy trôi rồi dừng, đỗ ở cây xăng thì được nhắc xuống đổ.
func _t_xang() -> void:
	await _fresh()
	var v := await _car("oto_bon_cua")
	Input.action_press("move_forward")
	await _wait(8.0)
	var km := absf(v.global_position.z) / 1000.0
	var used := 100.0 - v.fuel
	_ok("Xăng hao theo quãng đường", km > 0.05 and absf(used - km * Vehicle.FUEL_KM) < 0.05, "%.2f km hết %.2f %%, đầy bình đi được chừng %.0f km" % [km, used, 100.0 / used * km])
	v.fuel = 0.001
	await _wait(25.0)
	_ok("Hết xăng: xe trôi chậm dần rồi dừng dù vẫn giữ W", v.fuel == 0.0 and absf(v.speed) < 0.5 and v.status().contains("Hết xăng"), "%.1f m/s" % v.speed)
	Input.action_release("move_forward")
	var f := Fleet.new()
	f.garages = [v.global_position + Vector3(5, 0, 0)]
	for i in 300:
		f._service(v, 1.0 / 60.0)
	_ok("Đỗ ở cây xăng: không tự đầy bình, chỉ nhắc xuống xe đổ xăng", v.fuel == 0.0 and v.said.contains("nhấc vòi"), v.said)
	v.fuel = 60.0 # đổ bằng tay: tests/check_refuel.gd
	f.free()
	var had := v.speed
	Input.action_press("move_forward")
	await _wait(1.0)
	Input.action_release("move_forward")
	_ok("Có xăng thì chạy lại", v.speed > had + 2.0)


## Một vụ đâm, dù va bao nhiêu cú, không lấy quá 45 máu.
func _t_dam_nhieu() -> void:
	var v := Vitals.new()
	v._grace = 0.0
	v.knock(6.0)
	var light := 100.0 - v.health
	for i in 6:
		v.knock(300.0)
	_ok("Đâm nặng cỡ nào cũng mất dưới nửa thanh máu", light > 4.0 and light < 6.1 and v.health >= 54.9, "đâm nhẹ mất %.0f, đâm nặng nhất mất %.0f" % [light, 100.0 - v.health])
	v.free()


func _drop(h: float, vel := Vector3.ZERO) -> Array:
	await _fresh()
	_slab(Vector3(6, 0.4, 6), Vector3(0, h - 0.2, 0))
	_p.global_position = Vector3(0, h, 4.0)
	_p.velocity = vel
	var fell := false
	var t := 0.0
	for i in 720:
		await physics_frame
		fell = fell or _p.fallen()
		if fell and _p.fallen():
			t += 1.0 / 60.0
	return [fell, _p.vitals.health, t]


func _t_nguoi_nga() -> void:
	for h: float in [1.5, 3.0, 7.0, 11.0, 25.0]:
		var r := await _drop(h)
		var good: bool = {1.5: not r[0] and r[1] > 99.0, 3.0: not r[0] and r[1] > 99.0, 7.0: not r[0] and r[1] > 50.0 and r[1] < 95.0, 11.0: r[0] and r[1] > 5.0 and r[1] < 70.0 and not _p.fallen(), 25.0: r[1] <= 0.0 and _p.fallen()}[h]
		_ok("Rơi từ %.1f m" % h, good, "%s, máu %.0f, nằm %.1f giây, đứng ở cao %.2f" % ["ngã lăn" if r[0] else "đứng vững", r[1], r[2], _p.global_position.y])


func _tap_jump(down: bool) -> void:
	if down:
		Input.action_press("nhay")
	else:
		Input.action_release("nhay")


func _t_nguoi_tuong() -> void:
	await _fresh()
	_slab(Vector3(20, 6, 1), Vector3(0, 3, -12))
	Input.action_press("move_forward")
	Input.action_press("chay_nhanh")
	var fell := false
	for i in 400: # nửa sau vừa chạy vừa nhảy vào tường
		await physics_frame
		if i > 150 and i % 40 == 0:
			_tap_jump(i % 80 == 0)
		fell = fell or _p.fallen()
	Input.action_release("nhay")
	_ok("Chạy hết tốc lực và nhảy vào tường: không ngã, không mất máu", not fell and _p.vitals.health > 99.5, "máu %.0f" % _p.vitals.health)
	Input.action_release("move_forward")
	Input.action_release("chay_nhanh")


func _t_nguoi_treo() -> void:
	for h: float in [0.9, 1.8, 2.6]:
		await _fresh()
		_slab(Vector3(10, h, 6), Vector3(0, h * 0.5, -5))
		_p.yaw = 0.0
		_p.global_position = Vector3(0, 0.05, -1.6)
		await _wait(0.3)
		Input.action_press("move_forward")
		await _wait(0.3)
		Input.action_press("nhay")
		await _wait(0.1)
		Input.action_release("nhay")
		await _wait(1.5)
		Input.action_release("move_forward")
		await _wait(0.4)
		var on := _p.global_position.y > h - 0.1
		_ok("Tường cao %.1f m: %s" % [h, "leo lên được" if h < 2.1 else "không leo nổi"], on == (h < 2.1) and not _p._col.disabled, "đứng ở cao %.2f" % _p.global_position.y)


func _t_nguoi_doc() -> void:
	await _fresh()
	_slab(Vector3(30, 1, 60), Vector3(0, 15, -20), Vector3(deg_to_rad(62.0), 0, 0))
	_p.global_position = Vector3(0, 36.0, -30.0)
	var fell := false
	for i in 900:
		await physics_frame
		fell = fell or _p.fallen()
	_ok("Sườn dốc 62 độ: trượt, lăn xuống tới chân dốc", fell and _p.global_position.y < 3.0 and _p.global_position.y > -0.3, "cao %.1f, máu %.0f" % [_p.global_position.y, _p.vitals.health])
