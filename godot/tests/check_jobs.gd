extends SceneTree
## Thử nghề nghiệp trên map thật: thi lấy bằng, mua và thuê xe, cuốc xe với khách NPC, giao đồ ăn, câu cá, trồng lúa, sửa cột điện, lưu và đọc lại.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_jobs.gd -- --new-bag [--part=nha|xe|tay|don] [--job=xe_om]   (có màn hình thì thêm --pics=thư_mục)

var _main: Node
var _bad := 0
var _pics := ""
var _part := ""
var _job := "" # chỉ thử một nghề lái xe
var _jobs: Jobs
var _p: Player


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pics="):
			_pics = a.trim_prefix("--pics=")
			RenderingServer.render_loop_enabled = false
		if a.begins_with("--part="):
			_part = a.trim_prefix("--part=")
		if a.begins_with("--job="):
			_job = a.trim_prefix("--job=")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _ok(what: String, pass_: bool, note := "") -> void:
	print("%s  %s  %s" % ["ĐẠT " if pass_ else "HỎNG", what, note])
	if not pass_:
		_bad += 1


func _wait(seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		await physics_frame


func _until(f: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		await physics_frame
		if f.call():
			return true
	return false


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _wait(0.05)


func _shot(name_: String, from := Vector3.INF, at := Vector3.ZERO) -> void:
	if _pics == "":
		return
	var eye: Camera3D = null
	if from != Vector3.INF:
		eye = Camera3D.new()
		_main.add_child(eye)
		eye.look_at_from_position(from, at)
		eye.current = true
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_pics, name_], 0.9)
	RenderingServer.render_loop_enabled = false
	if eye:
		_p.camera.current = true
		eye.queue_free()


func _press(text: String) -> bool:
	for b: Button in _main.phone._items:
		for l in b.get_children():
			if is_instance_valid(b) and l is Label and l.text.begins_with(text):
				b.pressed.emit()
				return true
	return false


func _go(to: Vector3) -> void:
	_jobs._was = Vector3.INF
	if _main.terrain.bay != null and _main.terrain.bay.material != null:
		_main.terrain.bay.follow(to, 0.0)
	_main.vitals.placed()
	_p.global_position = to + Vector3.UP * 0.3
	_p.velocity = Vector3.ZERO
	await physics_frame
	_jobs._was = Vector3.INF
	await _wait(0.8)


func _run() -> void:
	await _wait(0.2)
	root.size = Vector2i(1600, 900)
	_jobs = _main.jobs
	_p = _main.player
	_main.day_night.override_hours = 10.0
	_main.day_night.apply()
	_main.teleport("xanh-square")
	await _wait(1.5)
	_ok("chưa đăng ký thì chưa làm được", _jobs.missing("danh_ca") != "" and _jobs.missing("giao_do_an") != "")
	if _part in ["", "nha"]:
		await _centre()
	else:
		for j: String in Jobs.JOBS:
			_jobs.join(j)
	Wallet.me.earn(40_000_000, "Thử", Wallet.BANK)
	if _part in ["", "xe"]:
		await _phone_and_cars()
	if _part in ["", "don"]:
		await _food()
	if _part == "ban":
		await _go(JobSites.BUYER + Vector3(-1.2, 0, 0.9))
		_ok("điểm thu mua đứng được", _jobs.sites.prompt() != "" and absf(_p.global_position.y - JobSites.BUYER.y) < 0.2, str(_p.global_position))
		await _shot("thu-mua", JobSites.BUYER + Vector3(-4.5, 1.9, 2.5), JobSites.BUYER + Vector3.UP * 1.1)
	if _part in ["", "tay"]:
		await _by_hand()
	_ok("lưu rồi đọc lại", _round_trip())
	print("== %d lỗi" % _bad)
	quit(1 if _bad else 0)


func _round_trip() -> bool:
	var a: Dictionary = JSON.parse_string(JSON.stringify(_jobs.pack()))
	var n := _jobs.owned.size()
	for c: Dictionary in _jobs.owned:
		_main.fleet.cars.erase(c.node)
		c.node.free()
	for j: String in _jobs.rents:
		_main.fleet.cars.erase(_jobs.rents[j].node)
		_jobs.rents[j].node.free()
	_jobs.owned.clear()
	_jobs.rents.clear()
	_jobs.licences.clear()
	_jobs.joined.clear()
	_jobs.done.clear()
	_jobs.sites.basket.clear()
	_jobs.unpack(a)
	_jobs.unpack({"owned": [{"kind": "xe_so"}, 5], "rents": 3, "sites": [1], "done": {"xe_om": 1}}) # rác: bỏ qua
	var b: Dictionary = JSON.parse_string(JSON.stringify(_jobs.pack()))
	for d: Dictionary in [a, b]:
		for c: Dictionary in d.owned + d.rents.values():
			c.erase("at") # xe đọc lại đặt cao hơn một chút rồi tự hạ xuống
	return _jobs.owned.size() == n and JSON.stringify(a) == JSON.stringify(b)


func _centre() -> void:
	var c := _jobs.centre
	var w := func(v: Vector3) -> Vector3: return c.to_global(v)
	await _go(w.call(Vector3(0, 0, JobCentre.D * 0.5 + 3.0)))
	_ok("trước cửa đứng được", absf(c.to_local(_p.global_position).y) < 0.6, str(c.to_local(_p.global_position)))
	await _shot("nha-truoc", w.call(Vector3(3.0, 4.5, JobCentre.D * 0.5 + 17.0)), w.call(Vector3(0, 5.2, 0)))
	# đi bộ thật qua cửa tới quầy
	_p.yaw = c.global_rotation.y
	Input.action_press("move_forward")
	var got := await _until(func() -> bool: return c.near(), 8.0)
	Input.action_release("move_forward")
	_ok("đi bộ qua cửa tới quầy", got, str(c.to_local(_p.global_position)))
	await _wait(0.5)
	await _shot("nha-trong", w.call(Vector3(2.6, 2.3, 5.0)), w.call(Vector3(-0.8, 1.2, -3.0)))
	await _tap(KEY_G)
	_ok("G mở bàn đăng ký", _main.phone.up and _main.phone._app == "viec_lam")
	await _wait(0.5)
	await _shot("dang-ky")
	for j: String in Jobs.JOBS:
		_main.phone._show("viec_lam")
		_press(Jobs.JOBS[j].name)
		_press("Đăng ký nghề này")
	_ok("đăng ký đủ các nghề", _jobs.joined.size() == Jobs.JOBS.size())
	_main.phone.put_away()


func _exam(row: String, right: int) -> void:
	_main.phone._show("viec_lam")
	_press(row)
	_press("Thi lấy bằng")
	if right == 10:
		await _wait(0.3)
		await _shot("thi-" + row.left(6))
	for i in 10:
		var q: Dictionary = _jobs.app._quiz[i]
		var k: int = q.right if i < right else (q.right + 1) % 3
		_press(["A", "B", "C"][k] + ".")
		await process_frame


func _phone_and_cars() -> void:
	await _go(_jobs.centre.to_global(JobCentre.DESK + Vector3(0, 0, 1.0)))
	for id: String in JobQuiz.SETS:
		var list: Array = JobQuiz.SETS[id][1]
		_ok("đề %s đủ 10 câu, 3 đáp án khác nhau" % id, list.size() == 10 and list.all(func(q: Array) -> bool: return q.size() == 4 and q[1] != q[2] and q[1] != q[3] and q[2] != q[3]))
	_main.phone.toggle()
	_press("Việc làm")
	_main.phone._show("viec_lam")
	await _wait(0.6)
	await _shot("dien-thoai-viec-lam")
	await _exam("Chạy xe ôm", 7)
	_ok("đúng 7 câu: trượt", not _jobs.licences.has("xe_om"))
	await _exam("Chạy xe ôm", 10)
	_ok("đúng 10 câu: đậu", _jobs.licences.has("xe_om"))
	await _shot("thi-dau")
	_main.teleport("xanh-square")
	await _wait(1.0)
	_ok("chưa có xe thì chưa vào ca được", not _jobs.start("xe_om"))
	var was := Wallet.me.cash + Wallet.me.bank
	_ok("mua xe số 400.000 đ", _jobs.buy("xe_so") and was - Wallet.me.cash - Wallet.me.bank == 400_000)
	_ok("chưa có bằng taxi thì chưa chạy được", _jobs.missing("taxi_dien") != "")
	_main.phone._show("viec_lam")
	_press("Lái taxi điện")
	_ok("ở xa trung tâm không thi được", not _press("Thi lấy bằng"))
	_jobs.pass_exam("taxi")
	_jobs.pass_exam("xe_dien")
	was = Wallet.me.cash + Wallet.me.bank
	_ok("thuê taxi điện 300.000 đ", _jobs.rent("taxi_dien") and was - Wallet.me.cash - Wallet.me.bank == 300_000)
	_ok("thuê xe điện", _jobs.rent("xe_dien"))
	_ok("mua ô tô", _jobs.buy("oto_nho"))
	_main.phone._show("viec_lam")
	_press("Xe của tôi")
	await _shot("xe-cua-toi")
	_main.phone.put_away()
	for q: Array in [["xe_om", _jobs.owned[0].node], ["taxi_dien", _jobs.rents.taxi_dien.node], ["xe_dien", _jobs.rents.xe_dien.node], ["taxi_xang", _jobs.owned[1].node]]:
		if _job in ["", q[0]]:
			await _ride(q[0], q[1])
	for j: String in ["xe_om", "taxi_xang", "giao_do_an"]: # tìm khách không được làm khựng hình
		var worst := 0
		for i in 12:
			var t := Time.get_ticks_usec()
			_jobs.invent(j)
			worst = maxi(worst, Time.get_ticks_usec() - t) if i > 0 else 0
		print("   tạo cuốc %s: chậm nhất %.1f ms" % [j, worst / 1000.0])
	# khách đặt từ người chơi khác được lên đầu
	_jobs.start("xe_om")
	_jobs.post(_jobs.invent("xe_om"))
	var mine := _jobs.invent("xe_om")
	mine.source = "player"
	_jobs.post(mine)
	_ok("cuốc người chơi xếp trước", _jobs.offers[0].source == "player" and _jobs.offers.size() == 2)
	_jobs.stop()
	_jobs.rents.xe_dien.left = 0.01
	await _wait(0.3)
	_ok("hết ca thuê thì trả xe", not _jobs.rents.has("xe_dien"))


func _place(v: Vehicle, at: Vector2, near: float) -> void:
	# đặt xe trên đường cạnh chỗ khách
	var nav: Navigator = _main.guide.nav
	_go_far(at)
	await physics_frame
	await physics_frame
	var r := nav.astar.get_point_position(nav.astar.get_closest_point(at))
	_jobs._was = Vector3.INF
	v.global_position = Vector3(r.x, _main.terrain.surface_at(r.x, r.y) + 0.3, r.y)
	v.speed = 0.0
	v.settled = false
	v.settle()
	await physics_frame
	_jobs._was = Vector3.INF
	_ok("   xe cách chỗ dừng %.1f m" % r.distance_to(at), r.distance_to(at) < near)


func _go_far(at: Vector2) -> void:
	_jobs._was = Vector3.INF
	if _main.terrain.bay != null and _main.terrain.bay.material != null:
		_main.terrain.bay.follow(Vector3(at.x, 0, at.y), 0.0)


func _ride(job: String, v: Vehicle) -> void:
	_go_far(Vector2(v.global_position.x, v.global_position.z))
	await _go(v.to_global(v.spec.stand))
	v.board(_p)
	var ok := await _until(func() -> bool: return v.state == Vehicle.DRIVING, 12.0)
	_ok("%s: lên được xe" % job, ok)
	_ok("%s: vào ca" % job, _jobs.start(job))
	var t := Time.get_ticks_msec()
	var some := await _until(func() -> bool: return not _jobs.offers.is_empty(), 30.0)
	_ok("%s: có khách NPC gọi" % job, some, "%d ms  " % (Time.get_ticks_msec() - t) + _jobs.describe(_jobs.offers[0]) if some else "")
	if not some:
		return
	if job == "xe_om":
		await _wait(0.3)
		await _shot("khach-goi")
	await _tap(KEY_ENTER)
	_ok("%s: Enter nhận cuốc, có chỉ đường" % job, _jobs.order.get("state", "") == "don" and _main.guide.goal != Vector2.INF)
	var fee: int = _jobs.order.fee
	await _place(v, Vector2(_jobs.order.from[0], _jobs.order.from[1]), 13.0)
	await _wait(0.5)
	if job == "taxi_dien":
		await _shot("don-khach")
	_ok("%s: khách lên xe" % job, await _until(func() -> bool: return _jobs.order.get("state", "") == "cho", 20.0))
	await _wait(0.5)
	if job in ["xe_om", "xe_dien"]:
		await _shot("cho-khach-" + job)
	if _jobs.order.is_empty():
		return
	await _place(v, Vector2(_jobs.order.to[0], _jobs.order.to[1]), 13.0)
	var was := Wallet.me.cash
	_ok("%s: tới nơi, khách trả tiền" % job, await _until(func() -> bool: return _jobs.order.is_empty(), 20.0) and Wallet.me.cash - was >= fee * 0.5, "%s / %s" % [Wallet.me.cash - was, fee])
	_jobs.stop()
	v.leave()
	await _until(func() -> bool: return _p.riding == null, 8.0)


func _food() -> void:
	_ok("nhiều quán ăn", _jobs.kitchens().size() >= 8, str(_jobs.kitchens().map(func(k: Array) -> String: return k[0])))
	_ok("vào ca giao đồ ăn", _jobs.start("giao_do_an"))
	for i in 3:
		await _go(Vector3(62, 3, 520))
		var some := await _until(func() -> bool: return not _jobs.offers.is_empty(), 40.0)
		_ok("có đơn %d" % i, some, _jobs.describe(_jobs.offers[0]) if some else "")
		if not some:
			continue
		_jobs.accept()
		for leg: String in ["from", "to"]:
			var at := Vector2(_jobs.order[leg][0], _jobs.order[leg][1])
			var spot := _jobs.ground(at)
			if leg == "from":
				for k: Array in _jobs.kitchens():
					if k[0] == _jobs.order.from_name:
						spot = k[1]
			else:
				await _go(spot) # nạp va chạm quanh nhà trước
				spot = _jobs.ground(at)
			await _go(spot + (Vector3(1.6, 0, 0) if leg == "from" else Vector3.ZERO))
			_ok("   %s: đứng được, có lời nhắc" % leg, _jobs._handover() != "", _jobs.prompt().replace("\n", " / "))
			if leg == "to" and i == 0:
				await _shot("giao-do-an")
			await _tap(KEY_G)
		_ok("giao xong đơn %d" % i, _jobs.order.is_empty())
	_jobs.start("giao_do_an")
	var got := await _until(func() -> bool: return not _jobs.offers.is_empty(), 40.0)
	_jobs.accept()
	_p.global_position += Vector3(400, 30, 0)
	await _wait(0.1)
	_ok("dịch chuyển thì hủy đơn", got and _jobs.order.is_empty())
	_jobs.stop()


func _by_hand() -> void:
	var s := _jobs.sites
	# cá
	for r: Vector3 in JobSites.RODS:
		await _go(r)
		_ok("chỗ câu đứng được", s._rod_spot() != Vector3.INF and _p.is_on_floor(), str(_p.global_position))
	await _tap(KEY_G)
	_ok("quăng câu", s._line == "cho")
	await _wait(1.0)
	await _shot("cau-ca")
	await _until(func() -> bool: return s._line == "can", 30.0)
	await _tap(KEY_G)
	_ok("câu được cá", s.basket.size() == 1, str(s.basket))
	var b: Boat = _main.ben_beo.boats[0]
	b.board(_p)
	await _wait(0.5)
	_ok("sát bến không thả lưới", s._net_ok() != "")
	b.global_position += Vector3(260, 0, 40)
	await _wait(0.5)
	_jobs._was = Vector3.INF
	await _tap(KEY_G)
	_ok("thả lưới ngoài vịnh", s._line == "luoi", s.prompt())
	await _wait(60.5)
	await _tap(KEY_G)
	_ok("kéo lưới", s.basket.size() >= 3, str(s.basket.size()))
	b.release()
	await _go(JobSites.BUYER + Vector3(-1.2, 0, 0.9))
	var was := Wallet.me.cash
	var sum := s.worth()
	await _shot("thu-mua", JobSites.BUYER + Vector3(-4.5, 1.9, 2.5), JobSites.BUYER + Vector3.UP * 1.1)
	await _tap(KEY_G)
	_ok("bán cá", Wallet.me.cash - was == sum and s.basket.is_empty(), Wallet.vnd(sum) + "  " + str(_p.global_position))
	# lúa
	for i in JobSites.FIELDS.size():
		var turn := Basis(Vector3.UP, deg_to_rad(JobSites.FIELDS[i][2]))
		var o: Vector3 = JobSites.FIELDS[i][1]
		await _go(o + turn * JobSites.plot_at(4))
		_ok("ruộng %s đứng được" % JobSites.FIELDS[i][0], s._plot() == [i, 4] and absf(_p.global_position.y - o.y) < 0.4, str(_p.global_position.y - o.y))
		if i == 1:
			was = Wallet.me.cash
			for state in [1, 2, 3]:
				await _tap(KEY_G)
				await _wait(4.3)
				_ok("   việc %d" % state, s.plots[1][4][0] == state)
			s.plots[1][4][1] = JobSites.GROW
			await _tap(KEY_G)
			await _wait(4.3)
			_ok("   gặt, bán lúa", s.plots[1][4][0] == 0 and Wallet.me.cash - was == JobSites.RICE + JobSites.RICH - JobSites.SEED, str(Wallet.me.cash - was))
		if _pics != "" and i in [5, 8]:
			for k in 6:
				s.plots[i][k] = [[0, 0.0], [1, 0.0], [2, 20.0], [2, 250.0], [3, 420.0], [3, 600.0]][k]
			s._dress_field(i)
			await _shot("ruong-%d" % i, o + turn * Vector3(-17, 7, 15), o)
	# cột điện
	_ok("chưa có bằng thì chưa sửa", not _jobs.start("sua_dien"))
	_jobs.pass_exam("sua_dien")
	_jobs.start("sua_dien")
	for i in JobSites.POLES.size():
		var at: Vector3 = JobSites.POLES[i][0]
		var o := _jobs.invent("sua_dien")
		o.merge({"pole": i, "from": [at.x, at.z], "to": [at.x, at.z]}, true)
		_jobs.offers.clear()
		_jobs.post(o)
		_jobs.accept()
		var turn := Basis(Vector3.UP, deg_to_rad(JobSites.POLES[i][1]))
		await _go(at + turn * Vector3(0, 0, 1.3))
		_ok("cột %d tới được" % i, s._at_pole() and absf(_p.global_position.y - at.y) < 0.8, "%.2f" % (_p.global_position.y - at.y))
		if i in [0, 3]:
			await _wait(0.5)
			await _shot("cot-%d" % i, at + turn * Vector3(4.5, 3.0, 9.0), at + Vector3.UP * 4.4)
		if i == 0:
			was = Wallet.me.cash
			for f: Array in JobSites.FIX:
				await _tap(KEY_G)
				await _wait(f[2] + 0.3)
			_ok("sửa xong cột, nhận công", _jobs.order.is_empty() and Wallet.me.cash - was == o.fee, str(o.fee))
		else:
			_jobs.cancel("thử")
	_jobs.stop()
