extends SceneTree
## Thử tự tay đổ xăng, sạc pin ở hai cây xăng: nhấc vòi, kéo tới xe, cắm, giữ phím bơm, tự ngắt khi đầy, rút, treo; lấy nhầm vòi, hết tầm dây, xe bị đẩy, phím bị chặn.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_refuel.gd            (cảnh rút gọn, chừng nửa phút)
##       ... -- --full      trên map đầy đủ (main.tscn)
##       xvfb-run godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tests/check_refuel.gd -- --out=/tmp/xang [--kinds [--only=xe_so,xe_tai]]   chụp hình; --kinds: vòi cắm vào từng kiểu xe

var _m: Node
var _p: Player
var _r: Refuel
var _bad := 0
var _out := ""
var _args := OS.get_cmdline_user_args()
var _cam: Camera3D


func _initialize() -> void:
	for a in _args:
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	RenderingServer.render_loop_enabled = false
	Keys.setup({})
	if _args.has("--full"):
		_m = load("res://scenes/main.tscn").instantiate()
		root.add_child(_m)
	else:
		_m = load("res://tests/petrol_scene.gd").new()
		_m._args = {"quality": "1", "time": "9:30"}
		root.add_child(_m)
	_run()


## Cảnh rút gọn chưa có người, xe, HUD: thêm vào như main.gd.
func _furnish() -> void:
	_m.vitals = Vitals.new()
	_m.add_child(_m.vitals)
	_m.player = Player.new()
	_m.player.terrain = _m.terrain
	_m.player.vitals = _m.vitals
	_m.add_child(_m.player)
	var fight := Fight.new(_m.player)
	_m.add_child(fight)
	_m.walking = true
	_m.hud = GameHud.new(_m.vitals)
	_m.add_child(_m.hud)
	_m.fleet = Fleet.new()
	_m.add_child(_m.fleet)
	_m.fleet.build(_m, [])
	_m.fleet.set_process(false)
	_m.bag_world = BagWorld.new()
	_m.add_child(_m.bag_world)
	_m.bag_world.setup(_m.player, _m.vitals, _m.terrain, _m.hud)
	_m.bag_world.start(false)
	_m.refuel = Refuel.new()
	_m.add_child(_m.refuel)
	_m.refuel.setup(_m, _m.petrol.holsters, _m.petrol)
	_m.hud.pump.refuel = _m.refuel
	_m.player.camera.make_current()


func _ok(what: String, good: bool, note := "") -> void:
	if not good:
		_bad += 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame
		if not _args.has("--full"):
			_m.hud.set_prompt(_r.prompt(), true)


func _key(down: bool, action := "nhat_do") -> void:
	var e := InputEventKey.new()
	e.physical_keycode = Keys.code(action) as Key
	e.keycode = e.physical_keycode
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(action := "nhat_do") -> void:
	_key(true, action)
	await _wait(0.08)
	_key(false, action)
	await _wait(0.1)


func _shot(name_: String, from: Vector3, at: Vector3, fov := 45.0) -> void:
	if _out == "":
		return
	if _cam == null:
		_cam = Camera3D.new()
		_cam.near = 0.05
		root.add_child(_cam)
	_cam.fov = fov
	_cam.look_at_from_position(from, at)
	_cam.make_current()
	await _paint(name_)
	_p.camera.make_current()


func _paint(name_: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name_], 0.9)
	RenderingServer.render_loop_enabled = false


func _place(at: Vector3) -> void:
	_p.global_position = Vector3(at.x, at.y + 0.1, at.z)
	_p.velocity = Vector3.ZERO


func _car(kind: String, at: Vector3, yaw: float, fuel := 40.0) -> Vehicle:
	var v := Vehicle.new()
	v.terrain = _m.terrain
	_m.fleet.add_child(v)
	_m.fleet.cars.append(v)
	v.launch(kind, "vang" if kind == "xe_dien" else Color("b03a30"), Transform3D(Basis(Vector3.UP, yaw), at))
	await physics_frame
	v.settle()
	v.fuel = fuel
	await physics_frame
	return v


func _drop_car(v: Vehicle) -> void:
	_m.fleet.cars.erase(v)
	v.queue_free()


## Đứng cạnh nắp bình, phía ngoài.
func _by_cap(v: Vehicle) -> Vector3:
	var c: Dictionary = Refuel.CAPS[v.kind]
	var p := _r._cap_point(v)
	var out: Vector3 = v.global_basis * (Vector3(-1, 0, 0) if v.spec.bike else c.out as Vector3)
	p += out.normalized() * (0.75 if v.spec.bike else 0.62)
	p.y = v.global_position.y
	return p


func _gun(fuel: String, station: String) -> Refuel.Gun:
	var o: Vector3 = _m.petrol._w(station, 0, 0, 0)
	for g in _r.guns:
		if g.fuel == fuel and g.home.origin.distance_to(o) < 70.0:
			return g
	return null


func _before(g: Refuel.Gun) -> Vector3: # chỗ đứng trước vòi
	var out := g.home.basis.y * -1.0
	out.y = 0.0
	return Vector3(g.home.origin.x, _m.terrain.surface_at(g.home.origin.x, g.home.origin.z) + 0.2, g.home.origin.z) + out.normalized() * 0.75


func _run() -> void:
	if _args.has("--full"):
		if not _m.built:
			await _m.finished
	else:
		await process_frame
		_furnish()
	await process_frame
	_p = _m.player
	_r = _m.refuel
	for n: String in ["hand_r", "middle_01_r"]:
		var b := BoneAttachment3D.new()
		_r._pose.get_skeleton().add_child(b)
		b.bone_name = n
		_palm.append(b)
	var pet: PetrolStations = _m.petrol
	_ok("Có đủ vòi và súng sạc", _r.guns.size() == 19, "%d" % _r.guns.size())
	if _args.has("--kinds"):
		await _each_kind(pet)
	else:
		await _story(pet)
	print("XONG: %d hỏng" % _bad)
	quit(1 if _bad else 0)


func _story(pet: PetrolStations) -> void:
	# --- Cửa hàng 25: ô tô ---
	var yaw25 := atan2(-(pet._w("s25", 1, 0, 0) - pet._w("s25", 0, 0, 0)).x, -(pet._w("s25", 1, 0, 0) - pet._w("s25", 0, 0, 0)).z)
	var car := await _car("oto_bon_cua", pet._w("s25", 0.4, 0.05, 1.1), yaw25 + PI) # hông phải (nắp bình) quay vào trụ
	var g := _gun("xang", "s25")
	_place(_before(g))
	await _wait(0.6)
	_ok("Đứng cạnh trụ: có lời nhắc nhấc vòi", _r.prompt().contains("nhấc vòi xăng"), _r.prompt())
	await _shot("0-treo", g.home.origin + Vector3(0, 0.1, 0) - g.home.basis.y * 1.7 + g.home.basis.x * 0.5, g.home.origin + Vector3.DOWN * 0.25)
	await _tap()
	_p.yaw = _p._body.rotation.y + PI * 0.5
	_ok("Nhấc vòi", _r.holding() and g.state == Refuel.HELD)
	await _wait(1.0)
	await _shot("1-cam-voi", _p.global_position - _p._body.global_basis.z * 2.1 + _p._body.global_basis.x * 1.3 + Vector3.UP * 1.5, _p.global_position + Vector3.UP * 1.0)
	_ok("Tay tới vòi", _grip_gap(g) < 0.10, "%.3f m" % _grip_gap(g))
	await _tap("xe")
	_ok("Đang cầm vòi thì không lên xe", _p.riding == null and car.rider == null)
	_place(_by_cap(car))
	await _wait(1.0)
	_ok("Tới nắp bình: có lời nhắc cắm", _r.prompt().contains("cắm vòi vào"), _r.prompt())
	await _shot("2-nap-binh", _r._cap_point(car) + car.global_basis * Vector3(1.6, 0.7, 0.9), _r._cap_point(car))
	var had := car.fuel
	_key(true)
	await _wait(1.5)
	_ok("Giữ phím: xăng chảy", car.fuel > had + 8.0 and g.state == Refuel.PLUGGED, "%.1f -> %.1f %%, %.2f lít, %d đ" % [had, car.fuel, g.litres, g.money()])
	_ok("Số lít, số tiền khớp giá", absf(g.litres - (car.fuel - had) / 100.0 * 47.0) < 0.01 and g.money() == roundi(g.litres * 18630 / 10.0) * 10)
	_ok("Mặt trụ hiện đúng số", (g.show[0] as Label3D).text == Refuel.digits(g.money()), (g.show[0] as Label3D).text)
	_ok("Tay nắm vòi lúc bơm", _grip_gap(g) < 0.10, "%.3f m" % _grip_gap(g))
	await _shot("3-dang-bom", _r._cap_point(car) + car.global_basis * Vector3(1.7, 0.7, 1.9), _r._cap_point(car) + Vector3.UP * 0.1)
	if _out != "":
		_p.yaw = _p._body.rotation.y + 0.7
		_p.cam_distance = 3.6
		_p.snap_camera()
		await _wait(0.2)
		await _paint("4-goc-nguoi-choi")
	_key(false)
	await _wait(0.3)
	var stop := car.fuel
	await _wait(0.5)
	_ok("Nhả phím thì ngừng chảy, vòi còn cắm", car.fuel == stop and g.state == Refuel.PLUGGED)
	_ok("Lời nhắc giữ để bơm", _r.prompt().contains("Giữ"), _r.prompt())
	await _tap("xe")
	_ok("Vòi còn cắm thì không lên xe", car.rider == null and _p.riding == null)
	_key(true)
	await _wait(6.0)
	_key(false)
	await _wait(0.2)
	_ok("Đầy thì tự ngắt", car.fuel == 100.0 and g.done, "%.2f lít" % g.litres)
	await _tap()
	_ok("Rút vòi", _r.holding() and _r._held == g)
	_place(_before(g))
	await _wait(0.6)
	_ok("Về trụ: nhắc treo", _r.prompt().contains("treo vòi"), _r.prompt())
	await _tap()
	await _wait(2.0)
	_ok("Treo lại đúng chỗ", g.state == Refuel.HUNG and g.still and g.node.global_transform.origin.distance_to(g.home.origin) < 0.001 and not _r.holding() and not _p.fight.on_phone)
	# --- lấy nhầm dầu ---
	car.fuel = 30.0
	var d := _gun("dau", "s25")
	_place(_before(d))
	await _wait(0.4)
	await _tap()
	_place(_by_cap(car))
	await _wait(0.6)
	await _tap()
	_ok("Vòi dầu không cắm được vào xe xăng", d.state == Refuel.HELD and car.fuel == 30.0, _r.refuse(d, car))
	# --- bấm nhanh để rút, xe bị đẩy, hết tầm dây ---
	_place(_before(g) + Vector3(0, 0, 0))
	await _wait(0.3)
	_place(_before(d))
	await _wait(0.3)
	await _tap()
	_place(_before(g))
	await _wait(0.8)
	await _tap()
	_place(_by_cap(car))
	await _wait(0.6)
	await _tap()
	await _wait(0.2)
	_ok("Bấm một cái: cắm vào mà chưa rút ra", g.state == Refuel.PLUGGED)
	await _tap()
	_ok("Bấm nhanh lần nữa: rút ra", g.state == Refuel.HELD)
	await _tap()
	car.global_position += car.global_basis.z * 0.8
	await _wait(1.0)
	_ok("Xe bị đẩy đi: vòi tuột, về trụ", g.state == Refuel.HUNG and not _r.holding())
	_place(_before(g))
	await _wait(2.5)
	await _tap()
	_place(pet._w("s25", 0, 0.1, 9.0))
	await _wait(0.4)
	_ok("Đi quá tầm dây: vòi tự về", g.state == Refuel.HUNG and not _r.holding())
	_drop_car(car)
	# --- lên xe rồi dừng ở cây xăng: chỉ nhắc ---
	# --- Cửa hàng 69: xe máy, bán tải, xe điện ---
	var yaw69 := atan2(-(pet._w("s69", 1, 0, 0) - pet._w("s69", 0, 0, 0)).x, -(pet._w("s69", 1, 0, 0) - pet._w("s69", 0, 0, 0)).z)
	for q: Array in [["xe_tay_ga", "xang", pet._w("s69", -3.4, 0.03, -1.2), yaw69, "5-xe-may"], ["oto_ban_tai", "dau", pet._w("s69", 2.4, 0.03, -0.7), yaw69 + PI, "6-ban-tai"], ["oto_taxi", "dien", Vector3.INF, 0.0, "7-sac-dien"]]:
		var gun := _gun(q[1], "s69")
		if q[0] == "oto_ban_tai":
			pass
		if q[1] == "dien": # lùi vào ô sạc
			var out := -gun.home.basis.y
			out.y = 0.0
			out = out.normalized()
			q[2] = Vector3(gun.home.origin.x, pet._w("s69", 0, 0.03, 0).y, gun.home.origin.z) + out * 3.6
			q[3] = atan2(-out.x, -out.z)
		var v := await _car(q[0], q[2], q[3], 55.0)
		_place(_before(gun))
		_p.global_position.y = pet._w("s69", 0, 0.3, 0).y
		await _wait(0.6)
		await _tap()
		_ok("%s: lấy được vòi" % q[0], gun.state == Refuel.HELD, _r.prompt())
		_place(_by_cap(v))
		await _wait(1.0)
		_ok("%s: trong tầm dây" % q[0], gun.state == Refuel.HELD and _r._target() == v, "cách %.1f m" % gun.top.distance_to(_r._cap_point(v)))
		_key(true)
		await _wait(1.6)
		await _shot(q[4], _p.global_position + (gun.top - _p.global_position).cross(Vector3.UP).normalized() * 3.4 + Vector3.UP * 1.9 - (gun.top - _p.global_position).normalized() * 0.8, (_p.global_position + gun.top) * 0.5 + Vector3.DOWN * 0.2, 55.0)
		await _shot(q[4] + "-gan", _r._cap_point(v) + (_p.global_position - v.global_position).normalized().cross(Vector3.UP) * 1.5 + (_p.global_position - v.global_position).normalized() * 0.9 + Vector3.UP * 0.6, _r._cap_point(v))
		await _wait(8.0)
		_key(false)
		await _wait(0.2)
		_ok("%s: đầy" % q[0], v.fuel == 100.0 and gun.done, "%.2f, %d đ" % [gun.litres, gun.money()])
		await _tap()
		_place(_before(gun))
		_p.global_position.y = pet._w("s69", 0, 0.3, 0).y
		await _wait(0.5)
		await _tap()
		await _wait(0.8)
		_ok("%s: treo lại" % q[0], gun.state == Refuel.HUNG and not _r.holding())
		if q[1] == "dien":
			v.fuel = 80.0
			await _tap()
			_place(_by_cap(v))
			await _wait(0.5)
			await _tap()
			_place(_p.global_position + (gun.home.origin - _p.global_position).normalized() * -9.0)
			await _wait(4.5)
			_ok("Sạc điện vẫn chạy khi người đi chỗ khác", v.fuel == 100.0 and gun.state == Refuel.PLUGGED)
		_drop_car(v)
		await _wait(0.7)
	var t0 := Time.get_ticks_usec()
	_place(_before(g))
	await _wait(0.5)
	await _tap()
	await _wait(0.5)
	t0 = Time.get_ticks_usec()
	for i in 200:
		_r._process(1.0 / 60.0)
	print("Mỗi khung lúc cầm vòi: %.2f ms (CPU máy thử)" % ((Time.get_ticks_usec() - t0) / 200000.0))


var _palm: Array[BoneAttachment3D] = []


## Từ lòng bàn tay (sau khi tư thế cầm vòi đã áp vào xương) tới chỗ nắm trên vòi.
func _grip_gap(g: Refuel.Gun) -> float:
	var p := (_palm[0].global_position + _palm[1].global_position) * 0.5
	return p.distance_to(g.node.global_transform * Refuel.GRIP)


func _each_kind(pet: PetrolStations) -> void:
	var only := ""
	for a in _args:
		if a.begins_with("--only="):
			only = a.substr(7)
	for k: String in Refuel.CAPS:
		if only != "" and not k in only.split(","):
			continue
		var v := await _car(k, pet._w("s69", 6.0, 0.03, -18.0), 0.6)
		var g := _gun(Refuel.CAPS[k].fuel, "s69")
		g.top = v.global_transform * Vector3(4.0, 2.0, 2.0)
		_place(_by_cap(v))
		_r._lift(g)
		await _wait(0.8)
		_key(true)
		await _wait(1.0)
		_ok("%s: cắm được, tay tới vòi" % k, g.state == Refuel.PLUGGED and _grip_gap(g) < 0.12, "%.3f" % _grip_gap(g))
		await _shot(k, _r._cap_point(v) + v.global_basis * (Vector3(-1.1, 0.75, 1.2) if v.spec.bike else Vector3(1.2, 0.55, 1.3)), _r._cap_point(v) + Vector3.UP * 0.05, 55.0)
		_key(false)
		await _wait(0.1)
		_r._hang(g)
		await _wait(0.4)
		_drop_car(v)
		await _wait(0.1)
