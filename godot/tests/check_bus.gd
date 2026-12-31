extends SceneTree
## Thử xe buýt trên map thật (scripts/bus_lines.gd).
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_bus.gd -- --new-bag --no-animals --part=di|tuyen|hong|do|vuot [--tuyen=14] [--tram=8]
##   di: đợi xe ở trạm, lên, ngồi, chọn trạm, tới luôn, xuống; đang đi mà bay, xe nổ.
##   tuyen: ngồi một tuyến, đi thật qua vài trạm rồi nhảy qua hết các trạm còn lại, xe phải dừng đúng chỗ.
##   do: xe đậu nào lấn vào đường xe buýt hoặc chắn cửa ở trạm.
##   vuot: ô tô đang vượt xe buýt ở trạm thì xe buýt không được chạy ra đâm vào hông nó.
##   hong: người chơi lấy ô tô tông xe buýt.

var _m: Node
var _p: Player
var _b: BusLines
var _bad := 0
var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			_args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	_m = load("res://scenes/main.tscn").instantiate()
	root.add_child(_m)
	_run()


func _ok(what: String, pass_: bool, note: Variant = "") -> void:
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


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = Keys.code(action) as Key
		e.keycode = e.physical_keycode
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
		await process_frame


func _place_of(id: String, i: int) -> Dictionary:
	for p in _b.places:
		for on: Array in p.lines:
			if _b.lines[on[0]].id == id and on[1] == i:
				return p
	return {}


func _stand(p: Dictionary, id: String) -> void:
	_m.set_walking(true)
	var on: Array = (p.lines as Array).filter(func(q: Array) -> bool: return _b.lines[q[0]].id == id)[0]
	var at := _b.beside(_b.lines[on[0]], on[1], 2.6)
	_b._turn = (p.lines as Array).find(on)
	if _m.terrain.bay != null and _m.terrain.bay.material != null:
		_m.terrain.bay.follow(at, 0.0)
	_p.teleport(at + Vector3.UP * 0.4) if _p.has_method("teleport") else _p.set("global_position", at + Vector3.UP * 0.4)
	_p.velocity = Vector3.ZERO
	await _wait(0.6)


func _run() -> void:
	while _m.get("built") != true:
		await process_frame
	_p = _m.player
	_b = _m.buses
	_m.day_night.override_hours = 10.0
	seed(7)
	_m.traffic._rng.seed = 7
	await _wait(0.5)
	print("trạm %d" % _b.places.size())
	match str(_args.get("part", "di")):
		"di":
			await _trip()
		"tuyen":
			await _whole(str(_args.get("tuyen", "14")), int(_args.get("tram", "3")))
		"do":
			_parked()
		"vuot":
			await _overtake()
		"hong":
			await _crash()
	print("HỎNG %d" % _bad)
	quit(1 if _bad else 0)


func _get_on(id: String, i: int) -> bool:
	await _stand(_place_of(id, i), id)
	_ok("bảng trạm hiện", not _b.board().is_empty(), _b.board().get("title", ""))
	await _press("xe")
	var came := await _until(func() -> bool: return _b.near_bus() != null or _p.riding != null, 50.0)
	_ok("xe tới trạm", came, _b.near_bus())
	if not came:
		print("   người ", _p.global_position, " trạm ", _place_of(id, i).at, " được lên ", _b._able(), " bơi ", _p.swimming, " ngã ", _p.fallen(), " máu ", _m.vitals.health)
		for c in _m.traffic.cars:
			if c is Bus:
				print("   ", c.name, " mode ", c.mode, " v ", c.speed, " còn ", c.to_stop(), " đỗ ", c.dwell, " kẹt ", c.stuck, " cách ", c.global_position.distance_to(_p.global_position))
		return false
	if _p.riding == null: # có xe đang đỗ sẵn thì lần bấm đầu đã lên
		await _press("xe")
	_ok("đang lên xe", _p.riding is BusRide)
	if not _p.riding is BusRide:
		return false
	var sat := await _until(func() -> bool: return _p.riding is BusRide and _p.riding.phase == BusRide.RIDE, 14.0)
	_ok("đã ngồi", sat, _p.riding.seat if sat else "")
	return sat


func _trip() -> void:
	if not await _get_on("14", 2):
		return
	var r: BusRide = _p.riding
	var bus := r.bus
	var hips := _p._body.global_position.distance_to(bus.to_global(Vector3(bus.info.seats[r.seat][0], bus.info.floor, bus.info.seats[r.seat][2])))
	_ok("người ở đúng ghế", hips < 0.15, hips)
	print("   ", r.status().replace("\n", " | "))
	var began := bus.global_position
	var from := bus.next
	_ok("xe chạy tới trạm kế", await _until(func() -> bool: return bus.dwell > 0.0 and bus.next != from and bus.speed < 0.05, 240.0), "%s, đi %.0f m" % [bus.line.stops[bus.next].name, began.distance_to(bus.global_position)])
	_ok("người đi theo xe", _p.global_position.distance_to(bus.global_position) < 7.0)
	await _press("move_back")
	await _press("move_back")
	_ok("chọn trạm", r.pick == 2, r.pick)
	await _press("buyt_nhin")
	await _wait(0.3)
	_ok("nhìn trong xe", _p._dist < 0.85, _p._dist)
	await _press("buyt_nhin")
	var want := r.ahead(r.pick)
	await _press("buyt_toi")
	_ok("tới trạm đã chọn", await _until(func() -> bool: return bus.next == want and bus.boarding(), 60.0), bus.line.stops[bus.next].name)
	await _press("xe")
	_ok("xuống xe", await _until(func() -> bool: return _p.riding == null, 12.0), "ghế %d" % r.seat if is_instance_valid(r) else "")
	await _wait(1.0)
	_ok("đứng trên đất cạnh xe", _p.is_on_floor() and _p.global_position.distance_to(bus.global_position) < 9.0, _p.global_position)
	_ok("máy quay trả lại", _p.cam_distance < 8.0, _p.cam_distance)
	_ok("xe đi tiếp", await _until(func() -> bool: return bus.speed > 2.0, 30.0), bus.speed)
	# Chuông: bấm rồi để xe tự đưa tới.
	if await _get_on("BIEN", 4):
		r = _p.riding
		await _wait(8.0)
		await _press("xe")
		var goal := r.goal
		var name_: String = r.bus.line.stops[maxi(goal, 0)].name
		_ok("chuông xuống trạm", goal >= 0 and await _until(func() -> bool: return _p.riding == null, 150.0), name_)
	# Đang ngồi mà chuyển sang bay.
	if await _get_on("VQG", 3):
		_m.set_walking(false)
		await _wait(0.3)
		_ok("bay: rời xe", _p.riding == null and _b.ride == null)
		_m.set_walking(true)
		await _wait(0.5)
		if await _get_on("14", 5):
			bus = (_p.riding as BusRide).bus
			await _wait(4.0)
			if bus.damage == null:
				bus._hurt_kit()
			bus.damage.blow()
			await _wait(0.5)
			_ok("xe nổ: văng ra", _p.riding == null and _p._body.visible, _p.global_position.distance_to(bus.global_position))


func _whole(id: String, real: int) -> void:
	if not await _get_on(id, 0):
		return
	var r: BusRide = _p.riding
	var bus := r.bus
	var stops: Array = bus.line.stops
	var from := int(_args.get("tu", "0")) # bắt đầu từ trạm thứ mấy
	if from > 0:
		_b.jump(r, from)
		await _until(func() -> bool: return bus.next == from and bus.halted(), 60.0)
	for n in range(from, stops.size()):
		var want := (bus.next + 1) % stops.size() if bus.dwell > 0.0 else bus.next
		var t := 0.0
		if n >= real:
			await _until(func() -> bool: return bus.next == want, 12.0)
			r.pick = 0
			_b.jump(r, want)
		while (bus.next != want or not bus.halted()) and t < 60.0 + 300.0 * float(n < real) and _p.riding == r:
			await physics_frame
			t += 1.0 / 60.0
		if _p.riding != r:
			_ok("còn trên xe", false, stops[want].name)
			return
		if bus.next != want or not bus.halted():
			print("   kẹt %.0f, còn %.1f, tốc độ %.1f, trần %.1f, đỗ %.1f, cách trước %s, chế độ %d" % [bus.stuck, bus.to_stop(), bus.speed, bus._top, bus.dwell, bus._gap, bus.mode])
			for c in _m.traffic.cars + _m.fleet.cars:
				if c != bus and c.global_position.distance_to(bus.global_position) < 30.0:
					print("     ", c.name, " ", c.kind, " ", c.global_position, " dọc ", bus.to_local(c.global_position))
			for c in _m.traffic.cars:
				if c is Bus:
					print("     ", c.name, " chắn ", c.blocker, " hở ", c._gap, " kẹt ", c.stuck, " trần ", c._top, " giữ ", _m.traffic.held.keys().filter(func(k: int) -> bool: return c in _m.traffic.held[k]), " đường ", c.route, " s ", c.s)
			for i in bus.route:
				if not (_m.traffic.segs[i].hit as PackedInt32Array).is_empty():
					print("     ngã tư ", i, " đang giữ ", _m.traffic.held.get(i, []), " chạm ", _m.traffic.segs[i].hit)
		var k := int(stops[want].i)
		var off := bus.global_position.distance_to(bus.line.pts[k])
		var land := r._floor(bus.to_global(bus.door_out(0)))
		var spot := r._way_out()[-1]
		var clear := r._clear(bus.to_global(spot))
		_ok(stops[want].name, bus.halted() and off < 1.5 and clear, "%.0f giây, lệch %.2f m, đất cửa %+.2f, cửa trống %s" % [t, off, land - bus.global_position.y, clear])
		if not clear:
			var ray := PhysicsPointQueryParameters3D.new()
			for h: float in [0.2, 0.5, 1.0, 1.6]:
				for a in 9:
					ray.position = bus.to_global(spot) + Vector3.UP * h + Vector3(cos(a), 0, sin(a)) * (0.28 if a else 0.0)
					for hit in bus.get_world_3d().direct_space_state.intersect_point(ray, 2):
						if a % 4 == 0:
							print("     vướng ", h, " ", hit.collider.get_path())


func _crash() -> void:
	await _stand(_place_of("14", 2), "14")
	await _press("xe")
	await _until(func() -> bool: return _b.near_bus() != null, 50.0)
	var bus := _b.near_bus()
	_ok("xe tới", bus != null)
	if bus == null:
		return
	var car: Vehicle = _m.fleet.cars.filter(func(v: Vehicle) -> bool: return v.kind == "oto_ban_tai")[0]
	var away := -bus.forward()
	car.global_transform = Transform3D(Basis.looking_at(bus.forward()), bus.global_position + away * 26.0 + Vector3.UP * 0.3)
	car.reset_physics_interpolation()
	car.velocity = bus.forward() * 18.0
	car.speed = 18.0
	car.board(_p)
	await _until(func() -> bool: return car.state == Vehicle.DRIVING, 12.0)
	_p.gear.finish()
	car.global_transform = Transform3D(Basis.looking_at(bus.forward()), bus.global_position + away * 24.0 + Vector3.UP * 0.2)
	car.speed = 18.0
	car.velocity = bus.forward() * 18.0
	Input.action_press("move_forward")
	await _wait(1.6)
	Input.action_release("move_forward")
	print("   chế độ %d, xe tông còn chạy %.1f m/s" % [bus.mode, car.speed])
	_ok("xe buýt bị xô khỏi làn", bus.mode != TrafficCar.RAIL)
	_ok("xe về lại tuyến", await _until(func() -> bool: return bus.mode == TrafficCar.RAIL and bus.speed > 1.0, 60.0), bus.mode)
	_ok("khách không văng ra", bus.cast.filter(func(c: Array) -> bool: return (c[0] as Node3D).visible).size() > 1)


func _parked() -> void:
	for p in _b.places: # đứng ở trạm mà với tới xe đậu thì phím F lên xe đó, không đợi xe buýt được
		for on: Array in p.lines:
			var l := _b.lines[on[0]]
			for at: Vector3 in [p.at, _b.beside(l, on[1], 2.6)]:
				for v: Vehicle in _m.fleet.cars:
					if v.global_position.distance_to(at) < 8.0 and v.gap(at) < Vehicle.REACH + 0.3:
						_ok("xe đậu ngay chỗ chờ", false, "%s %s, trạm %s tuyến %s, cách %.1f" % [v.name, v.kind, p.name, l.id, v.gap(at)])
	for v: Vehicle in _m.fleet.cars:
		var inv := v.global_transform.affine_inverse()
		for l in _b.lines:
			var bus: Bus = l.pool[0]
			var hx := float(v.spec.half.x) + float(bus.spec.half.x) + 0.05
			var hz := float(v.spec.half.z) + 0.2
			var pts: PackedVector3Array = l.pts
			var worst := INF
			for i in pts.size():
				if pts[i].distance_squared_to(v.global_position) > 100.0:
					continue
				var q := inv * pts[i]
				var skew := absf((inv.basis * BusLines.heading(l, i)).z)
				if absf(q.z) < hz + (float(bus.spec.half.x) if skew < 0.7 else 0.0) and absf(q.x) < hx:
					worst = minf(worst, absf(q.x) - hx)
			if worst < INF:
				_ok("xe đậu lấn đường", false, "%s %s %s tuyến %s, sâu %.2f" % [v.name, v.kind, v.global_position, l.id, -worst])
			for i in (l.stops as Array).size():
				var k := int(l.stops[i].i)
				var frame := Transform3D(Basis.looking_at(BusLines.heading(l, k)), pts[k])
				for n in (bus.info.doors as Array).size():
					var w := inv * (frame * bus.door_out(n))
					if absf(w.x) < float(v.spec.half.x) + 0.35 and absf(w.z) < float(v.spec.half.z) + 0.35 and absf(w.y) < 2.0:
						_ok("xe đậu chắn cửa", false, "%s %s, trạm %s tuyến %s cửa %d, sang phải xe buýt %s" % [v.name, v.global_position, l.stops[i].name, l.id, n, frame.basis.x])


func _overtake() -> void:
	var t: Traffic = _m.traffic
	var done := 0
	for l in _b.lines:
		for i in (l.stops as Array).size():
			if done >= 8 or (l.pts as PackedVector3Array)[int(l.stops[i].i)].distance_to(Vector3(330, 0, -250)) > 700.0:
				continue
			var spot := _b.beside(l, i, 9.0)
			_p.global_position = spot + Vector3.UP * 0.5
			await _wait(0.3)
			var bus := _b._bring(l, (l.units as Array).filter(func(u: Dictionary) -> bool: return u.bus == null)[0], i)
			if bus == null or not await _until(func() -> bool: return bus.boarding(), 25.0):
				continue
			bus.dwell = 40.0
			for c: TrafficCar in t.cars.duplicate():
				if c != bus:
					if c is Bus:
						_b.retire((c as Bus).unit)
					else:
						t._stow(c)
			var car: TrafficCar = t.fleet.filter(func(c: TrafficCar) -> bool: return c.kind == "oto_bon_cua" or c.kind == "oto_nho")[0]
			var lane := t.snap(bus.global_position - bus.forward() * 24.0, bus.forward(), 2, 4.0)
			if lane.is_empty():
				_b.retire(bus.unit)
				continue
			t.cars.append(car)
			_m.fleet.extra.append(car)
			car.start(lane[0], lane[1])
			var beside := await _until(func() -> bool: return car.shift > 1.0 and bus.to_local(car.global_position).z < 5.0, 18.0)
			if beside:
				done += 1
				bus.dwell = 2.0
				if _args.has("cu"): # tắt phần nhường để so
					bus._patience = 0.0
				var hit := false
				for f in 600:
					await physics_frame
					var inv := bus.global_transform.affine_inverse() * car.global_transform
					var a: Vector3 = car.spec.half
					for x: float in [-1.0, 1.0]:
						for z: float in [-1.0, 0.0, 1.0]:
							var q := inv * Vector3(a.x * x, 0, a.z * z)
							hit = hit or absf(q.x) < float(bus.spec.half.x) and absf(q.z) < float(bus.spec.half.z)
				_ok("vượt ở trạm %s tuyến %s" % [l.stops[i].name, l.id], not hit and car.mode == TrafficCar.RAIL, "xe buýt chạy %.1f m/s" % bus.speed)
			if bus.unit:
				_b.retire(bus.unit)
			t._stow(car)
	_ok("có thử được", done > 0, done)
