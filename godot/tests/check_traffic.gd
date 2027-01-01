extends SceneTree
## Thử xe NPC trên map thật.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_traffic.gd -- --new-bag --no-animals --part=chay|nguoi|dam|nho [--giay=40]
##   chay: ở từng khu, xe NPC chạy đều, không chồng lên nhau, không lọt vào nhà, bánh sát mặt đường.
##   nguoi: người chơi đứng chắn thì xe dừng, bấm còi; xe đậu giữa làn thì lách qua; đi xa thì xe được cất và cho ra chỗ mới.
##   dam: tông xe NPC: ô tô về lại làn, xe máy văng người rồi người quay lại; lấy xe NPC bỏ lại.
##   nho: đi nhờ ghế sau xe NPC có người lái: lên, đi cùng, xin xuống (scripts/back_seat.gd).

const PLACES := {"trung-tam": Vector2(196, -300), "pho-cu": Vector2(215, -690), "cho": Vector2(60, -30), "nui-ngoc": Vector2(430, -300), "ben-beo": Vector2(1000, 440), "tung-thu": Vector2(-700, 300), "ha-sen": Vector2(-560, 60)}

const RAMP := Vector3(1087, 5.4, -494) # đỉnh dốc gắt xuống Bến Bèo: bánh xe NPC cắt ngang mép dốc một chút

var _m: Node
var _p: Player
var _t: Traffic
var _bad := 0
var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			_args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)
	_run()


func _ok(what: String, pass_: bool, note := "") -> void:
	if not pass_:
		_bad += 1
	print("%s  %s  %s" % ["ĐẠT " if pass_ else "HỎNG", what, note])


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _until(cond: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _run() -> void:
	while _m.get("built") != true:
		await process_frame
	_p = _m.player
	_t = _m.traffic
	_m.day_night.override_hours = 10.0
	seed(7)
	_t._rng.seed = int(_args.get("hat", "7"))
	await _wait(0.5)
	match str(_args.get("part", "chay")):
		"chay":
			for k: String in PLACES:
				if str(_args.get("only", k)) == k:
					await _drive_about(k, float(_args.get("giay", "40")))
		"nang":
			await _weigh()
		"nguoi":
			await _people()
		"dam":
			await _crashes()
		"nho":
			await _hitch()
	print("HỎNG %d" % _bad)
	quit(1 if _bad else 0)


func _go(k: String) -> void:
	var g: Vector2 = PLACES[k]
	var i := 0
	for n in _t.pts.size():
		if Vector2(_t.pts[n].x, -_t.pts[n].z).distance_squared_to(g) < Vector2(_t.pts[i].x, -_t.pts[i].z).distance_squared_to(g):
			i = n
	_p.global_position = _t.pts[i] + _t.side[i] * 7.0 + Vector3.UP * 0.6
	_p.velocity = Vector3.ZERO
	_p._smooth_yaw = _p.yaw
	await _wait(1.0)


static func _over(a: Vehicle, b: Vehicle) -> bool:
	for q: Array in [[a, b], [b, a]]:
		var h: Vector3 = q[0].spec.half
		var g: Vector3 = q[1].spec.half
		for x: float in [-0.85, 0.0, 0.85]:
			for z: float in [-0.92, -0.5, 0.0, 0.5, 0.92]:
				var v: Vector3 = (q[1] as Node3D).to_local((q[0] as Node3D).to_global(Vector3(x * h.x, 0.6, z * h.z)))
				if absf(v.x) < g.x * 0.85 and absf(v.z) < g.z * 0.95 and absf(v.y) < 2.5:
					return true
	return false


func _drive_about(k: String, seconds: float) -> void:
	await _go(k)
	var n := 0
	var gone := 0.0
	var clash := {}
	var walls := {}
	var off := {}
	var worst := 0.0
	var steep := 0.0
	var space := (_m as Node3D).get_world_3d().direct_space_state
	var usec := 0
	var busiest := 0
	for f in int(seconds * 60.0):
		await physics_frame
		busiest = maxi(busiest, _t.cars.size())
		for c in _t.cars:
			gone += c.speed / 60.0
			if c.mode == TrafficCar.HURT and not off.has(c.name):
				off[c.name] = "%s bị đâm giây %d ở %s, vì %s" % [c.kind, f / 60, _at(c), c.blocker.name if c.blocker is Node else "-"]
			n += 1
			worst = maxf(worst, c.stuck)
			if c.stuck > 12.0 and not c.has_meta("ke"):
				c.set_meta("ke", true)
				print("  %d giây, đứng lâu: %s ở %s, chờ ngã tư %.0f, vướng %s cách %.1f, xe đó: %s" % [f / 60, c.name, _at(c), c._wait_x, c.blocker.name if c.blocker is Node else "-", c._gap, _why(c.blocker)])
		if f % 20 != 0:
			continue
		for i in _t.cars.size():
			var c := _t.cars[i]
			if c.mode != TrafficCar.RAIL:
				off[c.name] = "%s mode %d %s" % [c.kind, c.mode, _at(c)]
				continue
			for j in range(i + 1, _t.cars.size()):
				if _over(c, _t.cars[j]):
					var o := _t.cars[j]
					if not clash.has("%s-%s" % [c.name, o.name]):
						clash["%s-%s" % [c.name, o.name]] = "%s giây %d, lách %.1f / %.1f, tốc độ %.1f / %.1f, chờ %.0f / %.0f, đỗ trạm %.1f" % [_at(c), f / 60, c.shift, o.shift, c.speed, o.speed, c.stuck, o.stuck, (o as Bus).dwell if o is Bus else ((c as Bus).dwell if c is Bus else -1.0)]
			for v: Vehicle in _m.fleet.cars:
				if v.global_position.distance_squared_to(c.global_position) < 80.0 and _over(c, v):
					clash["%s-%s" % [c.name, v.name]] = _at(c)
			if c.global_position.distance_to(_p.global_position) > 230.0:
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = c._hull_col.shape
			q.transform = c.global_transform.translated_local(Vector3(0, 0.12, 0))
			q.exclude = [c.get_rid(), _p.get_rid()]
			for h in space.intersect_shape(q, 6):
				if not h.collider is Vehicle:
					walls["%s %s" % [_at(c), (h.collider as Node).name]] = "%s lách %.1f, mũi %.1f" % [c.kind, c.shift, c.s]
			for z: float in c.spec.axle:
				var w := c.to_global(Vector3(0, 0, z))
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(w + Vector3.UP * 1.2, w - Vector3.UP * 1.5, 1, [c.get_rid()]))
				if not hit.is_empty():
					var e: float = absf((hit.position as Vector3).y - w.y)
					if e > (0.3 if c.global_position.distance_to(RAMP) < 12.0 else 0.17):
						steep = maxf(steep, e)
						off["dat " + _at(c)] = "%s lệch đất %.2f" % [c.kind, e]
	var mean := gone / maxf(n / 60.0, 1.0) * 3.6
	_ok("%s: có xe chạy" % k, busiest > 3, "%d xe, trung bình %.0f km/h, đứng lâu nhất %.0f giây" % [busiest, mean, worst])
	_ok("%s: xe không kẹt" % k, mean > 11.0 and worst < 25.0)
	_ok("%s: không chồng lên nhau" % k, clash.is_empty(), str(clash))
	_ok("%s: không chạm nhà, cột" % k, walls.is_empty(), str(walls).left(900))
	_ok("%s: bánh sát đường, không rời làn" % k, off.is_empty(), str(off).left(900))


## Độ nặng của phần tính toán xe NPC, đo thẳng từng việc (không tính hình).
func _weigh() -> void:
	for k: String in ["trung-tam", "nui-ngoc"]:
		await _go(k)
		await _wait(8.0)
		var cars := _t.cars.duplicate()
		var sum := 0.0
		for job: Array in [["bước chạy", 1.0, func(c: TrafficCar) -> void: c._physics_process(0.0)], ["vẽ", 1.0, func(c: TrafficCar) -> void: c._process(0.016)]]:
			var from := Time.get_ticks_usec()
			for i in 30:
				for c: TrafficCar in cars:
					job[2].call(c)
			var ms := (Time.get_ticks_usec() - from) / 30000.0
			sum += ms
			print("  %s, %s: %.2f ms mỗi khung cho %d xe" % [k, job[0], ms, cars.size()])
		var from := Time.get_ticks_usec()
		for i in 30:
			_t._look_round()
		sum += (Time.get_ticks_usec() - from) / 30000.0 / 6.0
		_ok("%s: xe NPC tốn dưới 2 ms mỗi khung" % k, sum < 2.0, "%.2f ms" % sum)


func _why(o: Object) -> String:
	var b := o as TrafficCar
	return "-" if b == null else "%s mode %d, đứng %.0f giây, vướng %s, chờ ngã tư %.0f, lách %.1f/%.1f" % [_at(b), b.mode, b.stuck, b.blocker.name if b.blocker is Node else "-", b._wait_x, b.shift, b._goal]


func _at(v: Node3D) -> String:
	return "(%.0f, %.0f)" % [v.global_position.x, -v.global_position.z]


## Một xe NPC loại này đang chạy, đặt lên làn gần `k`, đường trống.
func _pick(bike: bool, k: String) -> TrafficCar:
	await _go(k)
	for c: TrafficCar in _t.cars.duplicate():
		_t._stow(c)
	_t.set_meta("dung", true)
	_t._wait = 1e9 # không cho thêm xe
	var c: TrafficCar
	for o in _t.fleet:
		if o.spec.bike == bike and o.kind in ["xe_tay_ga", "oto_nho"]:
			c = o
			break
	var best := []
	for seg in _t.segs.size():
		var s: Dictionary = _t.segs[seg]
		if s.w > 0.0 and float(s.len) > 90.0 and int(s.ok) & 2:
			var d := _t.pts[s.at].distance_to(_p.global_position)
			if best.is_empty() or d < best[0]:
				best = [d, seg]
	_t.cars.append(c)
	_m.fleet.extra.append(c)
	c.start(best[1], 6.0)
	_p.global_position = c._point(c.s + 30.0, 0.0) + _t.side[_t.index(best[1], 36.0)] * 6.0 + Vector3.UP * 0.6
	return c


func _ahead(c: TrafficCar, d: float) -> Vector3:
	return c._point(c.s + d, 0.0)


func _people() -> void:
	var c: TrafficCar = await _pick(false, "pho-cu")
	await _wait(1.0)
	_p.global_position = _ahead(c, 26.0) + Vector3.UP * 0.3
	_p.velocity = Vector3.ZERO
	var close := INF
	var still := false
	for i in 660:
		await physics_frame
		still = still or c.speed < 0.05
		close = minf(close, c.gap(_p.global_position))
	_ok("Ô tô dừng trước người chơi", still and close > 0.8 and close < 4.5 and not _p.fallen(), "còn cách %.1f m" % close)
	_ok("Bị chắn thì bấm còi", _t._horns.any(func(h: AudioStreamPlayer3D) -> bool: return h.stream != null))
	_p.global_position += _t.side[_t.index(c.route[0], c.s)] * 9.0 + Vector3.UP
	await _wait(3.0)
	_ok("Người tránh ra thì chạy tiếp", c.speed > 2.0, "%.1f m/s" % c.speed)
	# xe đậu giữa làn
	var v: Vehicle = _m.fleet.cars[0]
	for o: Vehicle in _m.fleet.cars:
		if o.kind == "oto_nho":
			v = o
	c = await _pick(false, "pho-cu")
	var seg := c.route[0]
	var i := _t.index(seg, c.s + 45.0)
	var room := _t.room[i]
	var dir := (_t.pts[i + 1] - _t.pts[i]).normalized()
	v.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), _t.pts[i] + _t.side[i] * 0.6 + Vector3.UP * 0.05)
	v.settled = false
	v.settle()
	var hit := false
	var passed := await _until(func() -> bool:
		hit = hit or _over(c, v)
		return c.where(seg) > 58.0 or not seg in c.route, 25.0)
	_ok("Lách qua xe đậu giữa làn", passed and not hit, "chỗ trống bên trái %.1f m, chạm: %s" % [room, hit])
	v.go_home()
	# đi xa, xe theo sang khu mới
	_t._wait = 0.0
	await _go("ben-beo")
	await _wait(2.0)
	var near := _t.cars.filter(func(x: TrafficCar) -> bool: return x.global_position.distance_to(_p.global_position) < 310.0)
	_ok("Dịch chuyển đi xa: xe cũ cất, xe mới quanh đây", near.size() == _t.cars.size() and near.size() >= 2, "%d xe" % near.size())


func _crashes() -> void:
	# ô tô bị húc nhẹ
	var c: TrafficCar = await _pick(false, "pho-cu")
	await _wait(1.5)
	c.shove(c.global_basis.x * 3.0, c.global_position + Vector3.UP * 0.5)
	_ok("Bị húc thì rời làn", c.mode == TrafficCar.HURT)
	var back := await _until(func() -> bool: return c.mode == TrafficCar.RAIL, 22.0)
	_ok("Ô tô bị húc rồi chạy tiếp", back and c._aboard(), "mode %d" % c.mode)
	await _wait(4.0)
	_ok("Chạy lại đều", c.speed > 2.0 and c._slide.length() < 0.2, "%.1f m/s" % c.speed)
	# xe máy bị tông
	c = await _pick(true, "pho-cu")
	await _wait(2.0)
	c.shove(c.forward() * 7.0 + c.global_basis.x * 2.0, c.global_position + Vector3.UP * 0.5)
	_ok("Xe máy bị tông: người văng khỏi xe", not c._aboard() and c._m_people().size() >= 1 and c.loose != null)
	var home := await _until(func() -> bool:
		if _args.has("ke") and Engine.get_physics_frames() % 180 == 0:
			for b: Brawler in c._m_people():
				print("  người: mood %d, đi về còn %.1f m, cách người chơi %.0f m, nằm %s | xe loose %s đổ %s" % [b.mood, (b.who.pos as Vector3).distance_to(b.global_position), b.global_position.distance_to(_p.global_position), b._doll.falling, c.loose != null, c.fallen])
		return c._aboard(), 35.0)
	_ok("Người lái đứng dậy, dựng xe lên", home, "mode %d" % c.mode)
	back = await _until(func() -> bool: return c.mode == TrafficCar.RAIL, 20.0)
	_ok("Xe máy chạy tiếp", back, "mode %d, %s" % [c.mode, _at(c)])
	# tông thật bằng xe người chơi
	c = await _pick(false, "pho-cu")
	c._limit(0.0)
	var v: Vehicle = _m.fleet.cars.filter(func(x: Vehicle) -> bool: return x.kind == "oto_gam_cao")[0]
	await _wait(1.0)
	var a := _ahead(c, -16.0)
	var way := c.forward()
	v.global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), a + Vector3.UP * 0.1)
	v.settled = false
	v.settle()
	v._asleep(false)
	v.speed = 20.0
	v.state = Vehicle.PARKED
	var struck := await _until(func() -> bool:
		if v.speed > 1.0 and c.mode == TrafficCar.RAIL:
			v.speed = 20.0
		return c.mode != TrafficCar.RAIL, 4.0)
	_ok("Xe khác tông từ sau: xe NPC bị hất", struck and c.damage != null, "%s" % (c.damage.body if c.damage else -1))
	v.go_home()
	# lấy xe máy bỏ lại
	c = await _pick(true, "pho-cu")
	await _wait(1.5)
	_ok("Xe đang có người lái: không lên được", _reach(c) == null)
	c.shove(c.forward() * 6.0, c.global_position + Vector3.UP * 0.5)
	await _until(func() -> bool: return c.loose == null, 12.0)
	_ok("Xe đổ, không người: lên được", _reach(c) == c)
	c.board(_p)
	var up := await _until(func() -> bool: return c.state == Vehicle.DRIVING, 9.0)
	_p.gear.finish()
	_ok("Người chơi lái được xe đó", up and c.rider == _p)
	await _wait(1.0)
	c.leave()
	await _wait(3.0)
	await _go("ben-beo")
	_t._wait = 0.0
	await _wait(1.0)
	_ok("Bỏ lại thì được dọn", c.mode == TrafficCar.STOWED or c.global_position.distance_to(_p.global_position) < 310.0, "mode %d" % c.mode)
	# nổ
	c = await _pick(false, "pho-cu")
	await _wait(1.0)
	c._hurt_kit()
	c.damage.ignite()
	var out := await _until(func() -> bool: return c.ruined(), 14.0)
	_ok("Xe NPC cháy: người ra, xe nổ", out and not c._aboard())


func _reach(c: Vehicle) -> Vehicle:
	_p.global_position = c.global_position - c.global_basis.x.slide(Vector3.UP).normalized() * (float(c.spec.half.x) + 0.6)
	return _m.fleet.nearest()


func _hitch() -> void:
	_go("trung-tam")
	await _wait(1.0)
	for bike: bool in [false, true]:
		var c: TrafficCar = null
		for i in 60:
			for o in _t.cars:
				if not o is Bus and o.spec.bike == bike and o.mode == TrafficCar.RAIL and o.speed > 2.0 and o.free_seat() >= 0 and o.global_position.distance_to(_p.global_position) < 150.0:
					c = o
			if c:
				break
			await _wait(1.0)
		if c == null:
			_ok("tìm được xe để đi nhờ", false)
			continue
		_p.global_position = c.global_transform * Vector3(0.2, 0.1, -float(c.spec.half.z) - 7.0) # đứng trước mũi vẫy xe
		_p.velocity = Vector3.ZERO
		_ok("%s dừng lại" % c.kind, await _until(func() -> bool: return c.speed < 0.3, 8.0))
		_p.global_position = c.global_transform * Vector3(float(c.spec.half.x) + 0.7, 0.1, 0.3)
		var got := await _until(func() -> bool: return (_m.fleet as Fleet).hitch() == c, 1.0)
		_ok("lời nhắc đi nhờ", got, (_m.fleet as Fleet).prompt())
		_ok("lên được", (_m.fleet as Fleet).toggle() and _p.riding is BackSeat)
		var g := _p.riding as BackSeat
		_ok("ngồi yên", await _until(func() -> bool: return g.seated(), 10.0))
		var from := c.global_position
		await _until(func() -> bool: return c.global_position.distance_to(from) > 60.0, 60.0)
		_ok("xe chở đi", c.global_position.distance_to(from) > 25.0 and _p.riding == g and _p.global_position.distance_to(c.global_position) < 2.5, "%.0f m, %s" % [c.global_position.distance_to(from), g.status().replace("\n", " ")])
		(_m.fleet as Fleet).toggle()
		_ok("xin xuống", await _until(func() -> bool: return _p.riding == null, 12.0) and not _p.fallen() and c.gap(_p.global_position) < 2.5)
		_ok("xe đi tiếp", await _until(func() -> bool: return c.speed > 2.0 or c.mode == TrafficCar.STOWED, 40.0))
