extends SceneTree
## Thử xe tông người đi đường trên sân trống, không nạp bản đồ (khoảng 15 giây).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_run_over.gd
## Trên map thật (khoảng 1 phút): thêm -- --map --new-bag --no-animals
## Chụp ảnh: xvfb-run godot --path . --resolution 960x540 --fixed-fps 60 -s res://tests/check_run_over.gd -- --out=/tmp/tong
var walking := true
var player: Player
var fleet := Garage.new()
var _c: Crowd
var _stage: Node3D
var _cam: Camera3D
var _bad := 0
var _out := ""
var _on_map := false
var _keep: Script = load("res://scripts/park_cave.gd") # trên map thật tệp này luôn nằm sẵn trong bộ nhớ


class Garage extends RefCounted:
	var cars: Array[Vehicle] = []
	var extra: Array[Vehicle] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--map":
			_on_map = true
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
			RenderingServer.render_loop_enabled = false
	_run()


func _ok(what: String, good: bool, note := "") -> void:
	_bad += 0 if good else 1
	print("%s  %s  %s" % ["ĐẠT " if good else "HỎNG", what, note])


func _wait(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame


func _shot(n: String, at: Vector3, from := Vector3(5.5, 2.0, -3.5)) -> void:
	if _out == "":
		return
	_cam.look_at_from_position(at + from, at + Vector3(0, 0.7, 0))
	_cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, n], 0.92)


## people: [[kiểu, vị trí]]; `kind` rỗng thì không có xe. Xe đặt ở gốc, đầu xe về -Z.
func _fresh(people: Array, kind: String, drive := true) -> Vehicle:
	if _stage:
		_stage.free()
	_stage = Node3D.new()
	root.add_child(_stage)
	load("res://tests/view_vehicles.gd").yard(_stage)
	fleet.cars.clear()
	_stage.add_child(Smash.new(self))
	player = Player.new()
	player.sea_level = -50.0
	player.vitals = Vitals.new()
	_stage.add_child(player.vitals)
	_stage.add_child(player)
	player.vitals._grace = 0.0
	for e: Array in people:
		Crowd.add(e[0], PackedVector3Array([e[1]]), PI, false, Color("35689f"))
	_c = Crowd.new()
	_c.player = player
	_stage.add_child(_c)
	_c.build()
	_c.fleet = fleet
	_c.prepare()
	for p in _c._people:
		p.phase = 0.0 # ai cũng để ý muộn, cho kết quả ổn định
	_cam = Camera3D.new()
	_cam.fov = 45
	_stage.add_child(_cam)
	_cam.global_position = Vector3(6, 3, -10)
	_cam.make_current()
	player.global_position = Vector3(-1.5, 0.1, 0)
	var v := Vehicle.new()
	_stage.add_child(v)
	fleet.cars.append(v)
	v.launch(kind, Color.WHITE, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	await physics_frame
	v.settle()
	if drive:
		v.board(player)
		v.state = Vehicle.ENTERING
		v._u = 0.98
		player.gear.finish()
	await _wait(0.3)
	return v


## Lao tới với tốc độ kmh cho tới khi có người bị tông. Trả về người đó, null nếu không ai.
func _hit(v: Vehicle, kmh: float) -> Brawler:
	v.speed = kmh / 3.6
	for i in 180:
		await physics_frame
		for b in _c.brawlers:
			if b.mood == Brawler.DOWN:
				return b
	return null


func _run() -> void:
	Keys.setup({})
	seed(4)
	await process_frame
	if _on_map:
		await _map()
		print("%d lỗi" % _bad)
		quit(_bad)
		return
	var last := 0.0
	for kmh: float in [30.0, 60.0, 110.0]:
		var v := await _fresh([["nam_tre", Vector3(0.2, 0, -9)]], "oto_bon_cua")
		var b := await _hit(v, kmh)
		if b == null:
			_ok("Ô tô %d km/h tông trúng người" % kmh, false)
			continue
		var from := b.global_position
		var after := v.planar().length() * 3.6
		await _wait(0.12)
		await _shot("oto_%d_a" % kmh, b._doll.centre())
		await _wait(0.35)
		await _shot("oto_%d_b" % kmh, b._doll.centre())
		await _wait(2.6)
		await _shot("oto_%d_c" % kmh, b._doll.centre())
		var far := b.global_position.distance_to(from)
		_ok("Ô tô %d km/h tông: văng, ngã, chạm đất" % kmh, far > last and far < 45.0 and absf(b.global_position.y) < 0.3, "văng %.1f m, máu còn %.0f, xe còn %.0f km/h" % [far, b.health, after])
		_ok("  xe không hỏng, người lái không mất máu", (v.damage == null or minf(v.damage.body, v.damage.engine) > 999.0) and player.vitals.health > 99.0)
		last = far
		if kmh == 30.0:
			var up := false
			for i in 480:
				await physics_frame
				if not is_instance_valid(b) or b.standing():
					up = true
					break
			_ok("  tông nhẹ thì tự đứng dậy", up and (not is_instance_valid(b) or b.health > 0.0))
		elif kmh == 60.0:
			_ok("  tông mạnh thì ngất", b.health <= 0.0 and b._doll.limp)
			await _wait(4.0)
			_ok("  nằm yên rồi thì thôi tính vật lý", b._doll.settled())
			await _wait(12.0)
			_ok("  một lúc sau tỉnh dậy", not is_instance_valid(b) or b.mood != Brawler.DOWN)
	# xe máy, xe đạp
	for e: Array in [["xe_so", 45.0], ["xe_so", 100.0], ["xe_dap", 25.0]]:
		var v := await _fresh([["nu_tre", Vector3(0.0, 0, -9)]], e[0])
		var b := await _hit(v, e[1])
		await _wait(0.2)
		if b:
			await _shot("%s_%d" % [e[0], e[1]], b._doll.centre())
		await _wait(0.8)
		_ok("%s %d km/h tông ngã người" % e, b != null, "người lái %s, xe còn %.0f km/h" % ["ngã" if player.fallen() else "vẫn ngồi", v.planar().length() * 3.6])
	# chậm thì tránh kịp
	var w := await _fresh([["nam_tre", Vector3(0.2, 0, -7)]], "oto_bon_cua")
	for i in 300:
		w.speed = 3.0
		await physics_frame
	_ok("Xe chạy 11 km/h: người lớn bước tránh kịp", w.global_position.z < -11.0 and _c.brawlers.is_empty())
	# trẻ em, học sinh không bao giờ bị tông
	for kmh: float in [40.0, 90.0, 150.0]:
		w = await _fresh([["be_nam", Vector3(0.0, 0, -25)], ["hs_nu", Vector3(0.6, 0, -31)], ["hs_nam", Vector3(-0.5, 0, -36)], ["be_nu", Vector3(0.3, 0, -40)]], "oto_bon_cua")
		var b := await _hit(w, kmh)
		_ok("Trẻ em, học sinh né được xe %d km/h" % kmh, b == null, "xe đi %.0f m" % -w.global_position.z)
	# đám đông: người bị tông, người quanh đó bỏ chạy
	var many := []
	for i in 24:
		many.append([["nam_tre", "nu_tre", "nam_so_mi", "nu_vay", "co_cho", "hs_nam"][i % 6], Vector3((i % 4 - 1.5) * 1.1, 0, -12 - (i / 4) * 1.6)])
	w = await _fresh(many, "oto_gam_cao")
	w.speed = 22.0
	var most := 0
	var worst := 0
	for i in 150:
		var t := Time.get_ticks_usec()
		_c._physics_process(0.0)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		await physics_frame
		most = maxi(most, _c.brawlers.size())
		if i == 50:
			await _shot("dam_dong", w.global_position + Vector3(0, 0, -3), Vector3(8, 4.5, -7))
	var down := _c.brawlers.filter(func(b: Brawler) -> bool: return b.mood == Brawler.DOWN)
	_ok("Lao vào đám đông", down.size() >= 3 and most <= Crowd.HIT_MOST and not down.any(func(b: Brawler) -> bool: return b.child), "%d người ngã, tách %d, nhịp nặng nhất %.1f ms" % [down.size(), most, worst / 1000.0])
	# xe không người lái trôi trúng người
	w = await _fresh([["nam_so_mi", Vector3(0.1, 0, -6)]], "oto_nho", false)
	player.global_position = Vector3(8, 0.1, 0)
	w._asleep(false)
	var b2 := await _hit(w, 40.0)
	_ok("Xe trôi không người lái cũng tông ngã", b2 != null)
	# tông tiếp người đang nằm
	if b2:
		await _wait(1.8)
		w.global_position = b2.global_position + Vector3(0, 0, 6)
		w.speed = 10.0
		var again := false
		for i in 60:
			await physics_frame
			again = again or b2._hit_t < 0.1
		_ok("Cán qua người đang nằm: bị đẩy đi, không kẹt trong xe", again)
	print("%d lỗi" % _bad)
	quit(_bad)


## Trên map thật: tông người đi dạo ở nhiều nơi, người ngã phải nằm trên mặt đất, không lọt xuống dưới hay kẹt trên cao.
func _map() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	while m.get("built") != true:
		await process_frame
	_c = m.get_node("Crowd")
	player = m.player
	var car: Vehicle = m.fleet.cars.filter(func(v: Vehicle) -> bool: return v.kind == "oto_bon_cua" or v.kind == "oto_nho")[0]
	_ok("Crowd biết các xe trên map", _c.fleet == m.fleet)
	var got := 0
	var tried := 0
	for i in range(0, _c.count(), 23):
		var p := _c._people[i]
		if bool(_c._info.people[p.kind].pupil) or not p.walking or tried >= 8:
			continue
		var at: Vector3 = p.pos
		var dir := Vector3(sin(p.yaw), 0, cos(p.yaw))
		player.global_position = at + Vector3(0, 1.0, 14)
		await _wait(0.5)
		at = p.pos
		var from := at - dir * 5.0
		if absf(_c.floor_at(from) - at.y) > 0.6: # cầu, nhà nhiều tầng: bỏ qua
			continue
		tried += 1
		p.phase = 0.0
		if not car.settled:
			car.settle()
		car._asleep(false)
		car.global_transform = Transform3D(Basis.looking_at(dir), Vector3(from.x, at.y + 0.1, from.z))
		car.speed = 14.0
		var b: Brawler
		for k in 60:
			await physics_frame
			if p.has("solo"):
				b = _c.brawlers.filter(func(x: Brawler) -> bool: return x.who == p)[0]
				break
		if b == null:
			print("  không trúng: %s" % at)
			continue
		await _wait(3.0)
		if not is_instance_valid(b):
			continue
		got += 1
		var space := b.get_world_3d().direct_space_state
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(b._doll.centre() + Vector3.UP, b._doll.centre() - Vector3.UP * 3.0, 1, [car.get_rid()])) # xe có thể dừng ngay trên người
		var off := b._doll.centre().y - (hit.position as Vector3).y if not hit.is_empty() else -99.0
		_ok("Tông %s ở (%.0f, %.0f)" % [p.kind, at.x, -at.z], off > -0.2 and off < 1.2, "hông cách mặt đất %.2f m, văng %.1f m%s" % [off, b.global_position.distance_to(at), ", xe dừng phía trên" if car.gap(b._doll.centre()) <= 0.0 else ""])
	_ok("Tông trúng trên map thật", got >= 4, "%d trên %d lần" % [got, tried])
	# xe NPC chạy bình thường 30 giây ở trung tâm: không tông ai
	player.global_position = Vector3(196, 6, 300)
	await _wait(1.0)
	for b in _c.brawlers.duplicate():
		if not b.who.has("car"):
			_c.rejoin(b)
	var downs := 0
	for k in 1800:
		await physics_frame
		downs = maxi(downs, _c.brawlers.filter(func(b: Brawler) -> bool: return b._hit_t < 5.0).size())
	_ok("Xe NPC chạy đúng làn không tông ai", downs == 0)
