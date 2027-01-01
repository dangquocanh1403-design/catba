extends SceneTree
## Hai máy khách thật thử xe: "lai" lái, "nhin" nhìn theo, tranh xe, ngồi ghế sau, rồi vào lại xem xe còn đúng chỗ.
## Chạy bằng: CARS=1 bash godot/tests/check_net.sh [ảnh.png]. Hai bên hẹn nhau bằng chat.

const KINDS := ["oto_bon_cua", "xe_so"]
var m: Node
var net: NetNode
var role := ""
var pic := ""
var bad := 0
var said := []


func ok(what: String, good: bool, note := "") -> void:
	bad += 0 if good else 1
	print("[%s] %s %s %s" % [role, "ĐẠT " if good else "HỎNG", what, note])


func until(f: Callable, s: float) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call() and Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame
	return f.call()


func wait(s: float) -> void:
	await create_timer(s).timeout


func say(t: String) -> void:
	net.send_chat(t)


func heard(t: String, s := 45.0) -> bool:
	var got: bool = await until(func() -> bool: return said.any(func(x: String) -> bool: return x.begins_with(t)), s)
	if not got:
		ok("nghe được: " + t, false)
		quit(1)
	return got


func word(t: String) -> PackedStringArray:
	for x: String in said:
		if x.begins_with(t):
			return x.split(" ")
	return []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="): role = a.get_slice("=", 1)
		if a.begins_with("--pic="): pic = a.get_slice("=", 1)
	await process_frame
	net = root.get_node("Net")
	net.chat_got.connect(func(_w: int, _n: String, t: String) -> void: said.append(t))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	ok("vào được", await until(func() -> bool: return net.live, 90.0))
	if not net.live:
		quit(1)
		return
	ok("đủ hai người", await until(func() -> bool: return net.client.people.size() == 1, 60.0))
	await wait(1.5)
	if bad > 0:
		quit(1)
		return
	for kind: String in KINDS:
		var i := 0
		while m.fleet.cars[i].kind != kind:
			i += 1
		await (_drive if role == "lai" else _watch).call(kind, i, m.fleet.cars[i])
		if bad > 0:
			break
	if role == "nhin" and bad == 0:
		await heard("lai xong")
		await wait(1.5)
		var at := {}
		for i: int in net.client.cars._at:
			at[i] = net.client.cars._at[i].origin
		net.leave()
		await wait(1.0)
		net.client._go()
		await until(func() -> bool: return net.live, 20.0)
		await wait(1.0)
		var far := 0.0
		for i: int in at:
			if i < NetProto.fixed():
				far = maxf(far, Vector2(at[i].x - m.fleet.cars[i].global_position.x, at[i].z - m.fleet.cars[i].global_position.z).length())
		ok("vào lại, xe vẫn ở chỗ mới", far < 0.3, "lệch %.2f m" % far)
	net.leave()
	await wait(0.3)
	print("[%s] %d hỏng" % [role, bad])
	quit(mini(bad, 1))


func _stand(v: Vehicle, side: float) -> void:
	var p: Player = m.player
	p.global_position = v.to_global(Vector3(side * (float(v.spec.half.x) + 0.7), 0.2, 0.9))
	p.snap_camera()
	net.travel.rpc_id(1, p.global_position) # cả hai là admin; gần dưới 40 m thì game không tự xin
	net.client._was = p.global_position


func _go(s: float) -> void:
	Input.action_press("move_forward")
	await wait(s)
	Input.action_release("move_forward")
	Input.action_press("nhay")
	await until(func() -> bool: return absf(m.player.riding.speed) < 0.1 if m.player.riding else true, 8.0)
	Input.action_release("nhay")
	await wait(0.6)


func _drive(kind: String, i: int, v: Vehicle) -> void:
	var p: Player = m.player
	_stand(v, -1.0)
	await wait(1.5)
	v.settle()
	var from := v.global_position
	v.board(p)
	ok(kind + ": lên được xe", await until(func() -> bool: return v.state == Vehicle.DRIVING, 12.0))
	p.gear.finish()
	say("len %s" % kind)
	await heard("san sang %s" % kind)
	await _go(3.0)
	ok(kind + ": vẫn được lái", p.riding == v, "đi %.1f m" % from.distance_to(v.global_position))
	say("dung %s %.2f %.2f %.3f" % [kind, v.global_position.x, v.global_position.z, v._yaw()])
	await heard("ngoi %s" % kind)
	await wait(0.6)
	ok(kind + ": thấy khách ngồi ghế sau xe mình", v.guests.size() == 1 and v.guests[0].player is NetPerson and v.guests[0].seated())
	await _go(2.0)
	say("dung2 %s %.2f %.2f" % [kind, v.global_position.x, v.global_position.z])
	await heard("xuong %s" % kind)
	ok(kind + ": khách xuống thì ghế trống", await until(func() -> bool: return v.guests.is_empty(), 4.0))
	v.release()
	_stand(v, -1.0)
	await wait(1.0)
	say("dau %s %.2f %.2f" % [kind, v.global_position.x, v.global_position.z])
	await heard("het %s" % kind)
	if kind == KINDS[-1]:
		say("lai xong")
		await wait(0.5)


func _watch(kind: String, i: int, v: Vehicle) -> void:
	var p: Player = m.player
	_stand(v, 4.0)
	await heard("len %s" % kind)
	ok(kind + ": thấy người kia ngồi lái", await until(func() -> bool: return v.rider is NetPerson and v.rider.dressed, 30.0))
	net.car_take.rpc_id(1, i, "", "", v.global_transform) # khách gian: xin lái xe đang có người
	await wait(0.6)
	ok(kind + ": không cướp được xe đang có người lái", net.client.cars._by[i] != net.me.slot)
	var from := v.global_position
	var top := [0.0, 0.0, v.global_position]
	say("san sang %s" % kind)
	await until(func() -> bool:
		top[0] = maxf(top[0], v.speed)
		top[1] = maxf(top[1], v.global_position.distance_to(top[2]))
		top[2] = v.global_position
		p.yaw = atan2(-(v.global_position - p.global_position).x, -(v.global_position - p.global_position).z)
		if pic != "" and v.speed > 3.0 and root.get_texture():
			p.snap_camera()
			root.get_texture().get_image().save_png(pic.replace(".png", "-%s.png" % kind))
		return not word("dung " + kind).is_empty(), 40.0)
	await wait(0.5)
	var w := word("dung " + kind)
	ok(kind + ": thấy xe chạy", top[0] > 3.0 and from.distance_to(v.global_position) > 5.0, "%.0f km/h, bước lớn nhất %.2f m" % [top[0] * 3.6, top[1]])
	ok(kind + ": xe dừng đúng chỗ", Vector2(v.global_position.x - float(w[2]), v.global_position.z - float(w[3])).length() < 0.4 and absf(angle_difference(v._yaw(), float(w[4]))) < 0.05)
	_stand(v, 1.0)
	await wait(0.8)
	ok(kind + ": bấm F lên được ghế sau xe bạn", m.fleet.toggle() and p.riding is BackSeat)
	ok(kind + ": ngồi yên", await until(func() -> bool: return p.riding is BackSeat and p.riding.seated(), 10.0))
	await wait(0.5)
	say("ngoi %s" % kind)
	await heard("dung2 %s" % kind)
	if pic != "" and root.get_texture():
		root.get_texture().get_image().save_png(pic.replace(".png", "-%s-sau.png" % kind))
	await wait(0.4)
	w = word("dung2 " + kind)
	ok(kind + ": xe chở mình đi cùng", p.riding is BackSeat and Vector2(p.global_position.x - float(w[2]), p.global_position.z - float(w[3])).length() < 3.0)
	p.riding.leave()
	ok(kind + ": xuống xe", await until(func() -> bool: return p.riding == null, 8.0))
	say("xuong %s" % kind)
	await heard("dau %s" % kind)
	await wait(0.6)
	w = word("dau " + kind)
	ok(kind + ": xe đậu lại, không còn người lái", v.rider == null and not v.remote and Vector2(v.global_position.x - float(w[2]), v.global_position.z - float(w[3])).length() < 0.4)
	_stand(v, -1.0)
	await wait(0.8)
	v.board(p)
	ok(kind + ": tới lượt mình lái được", await until(func() -> bool: return v.state == Vehicle.DRIVING, 12.0) and net.client.cars._by[i] == net.me.slot)
	v.release()
	_stand(v, 2.0)
	await wait(0.8)
	say("het %s" % kind)
