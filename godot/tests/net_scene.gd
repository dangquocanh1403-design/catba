extends SceneTree
## Hai máy khách thật: người đi đường, xe NPC, xe buýt, thuyền giống nhau ở hai máy. Chạy bằng: SCENE=1 (người, xe NPC, xe buýt) hoặc SCENE=2 (thuyền, người dẫn thoát) bash godot/tests/check_net.sh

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
	await process_frame
	net = root.get_node("Net")
	net.chat_got.connect(func(_w: int, _n: String, t: String) -> void: said.append(t))
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	ok("vào được", await until(func() -> bool: return net.live, 90.0))
	ok("đủ hai người", await until(func() -> bool: return net.client.people.size() == 1 and net.client.people.values()[0].dressed, 60.0))
	if bad > 0:
		quit(1)
		return
	await wait(3.0)
	var sc: NetScene = net.client.scene
	say("dan %d" % sc.lead)
	await until(func() -> bool: return said.filter(func(t: String) -> bool: return t.begins_with("dan ")).size() == 2, 20.0)
	ok("hai máy cùng một người dẫn", word("dan ")[1] == str(sc.lead), str(sc.lead))
	if OS.get_environment("SCENE") == "2":
		await (_watch2 if sc.led() else _lead2).call(sc)
	else:
		await (_watch if sc.led() else _lead).call(sc)
	net.leave()
	await wait(0.3)
	print("[%s] %d hỏng" % [role, bad])
	quit(mini(bad, 1))


func go(at: Vector3) -> void:
	net.travel.rpc_id(1, at)
	net.client._was = at
	net.client._stand(at)
	await wait(1.0)


func num(t: String) -> Array:
	return Array(word(t)).slice(1).map(func(x: String) -> float: return float(x))


func _lead(sc: NetScene) -> void:
	var t: Traffic = m.traffic
	await wait(4.0)
	ok("có xe NPC", t.cars.size() > 3, str(t.cars.size()))
	var walk := []
	for i: int in m.crowd._near:
		var p: Dictionary = m.crowd._people[i]
		if p.walking and not p.has("solo") and walk.size() < 5:
			walk.append("%d:%.2f:%.2f" % [i, p.pos.x, p.pos.z])
	say("nguoi " + " ".join(walk))
	var cars := []
	for c in t.cars:
		if cars.size() < 6:
			cars.append("%d:%.1f:%.1f" % [sc.id_of(c), c.global_position.x, c.global_position.z])
	say("xe %d " % t.cars.size() + " ".join(cars))
	var near: int = m.crowd._near[0] # tách một người ra cạnh bạn
	for i: int in m.crowd._near:
		if not m.crowd._info.people[m.crowd._people[i].kind].pupil and m.crowd._people[i].pos.distance_to(m.player.global_position) < m.crowd._people[near].pos.distance_to(m.player.global_position):
			near = i
	var b: Brawler = m.crowd._solo(m.crowd._people[near])
	b.mood = Brawler.DOWN # cho nằm yên tới khi bị đánh
	b._nap = 15.0
	say("tach %d %.1f %.1f %.1f" % [near, b.global_position.x, b.global_position.y, b.global_position.z])
	ok("bạn đánh người máy này giữ", await until(func() -> bool: return is_instance_valid(b) and b.health < 100.0 and b.player is NetPerson, 15.0))
	await heard("huc")
	var c := sc.car(int(num("huc")[0]))
	ok("bạn húc xe máy này chạy", await until(func() -> bool: return c.mode != TrafficCar.RAIL, 3.0))
	await heard("cho buyt")
	var at := num("cho buyt")
	await go(Vector3(at[1], at[2], at[3]))
	say("toi roi")
	await until(func() -> bool: return said.any(func(x: String) -> bool: return x.begins_with("ngoi roi") or x == "sao"), 90.0)
	if said.has("sao"):
		buses()
		quit(1)
		return
	await heard("ngoi roi", 5.0)
	var o: NetPerson = net.client.people.values()[0]
	ok("thấy bạn ngồi trên xe buýt", await until(func() -> bool: return sc._poses.has(o) and o._body.visible, 5.0))
	var bus := sc.car(int(num("ngoi roi")[1]))
	ok("xe buýt của máy này, bạn ngồi đúng trong xe", bus is Bus and not bus.puppet and bus.to_local(o._body.global_position).length() < 7.0)
	await heard("xong het", 60.0)
	if said.has("dung yen"):
		buses()


func _lead2(_sc: NetScene) -> void:
	var start: Vector3 = m.player.global_position
	await heard("thuyen")
	var bo := num("thuyen")
	await go(Vector3(bo[0], bo[1], bo[2]))
	var v: Boat = m.ben_beo.boats[0]
	await until(func() -> bool: return net.client.people.size() == 1 and net.client.people.values()[0].dressed, 10.0)
	var o: NetPerson = net.client.people.values()[0]
	say("toi ben")
	ok("thấy bạn lái thuyền", await until(func() -> bool: return v.rider == o and v.remote and absf(v.speed) > 0.5, 30.0), "%s %s %.1f %s" % [v.rider, v.remote, v.speed, net.client.boats._by])
	await heard("do thuyen")
	await wait(1.0)
	var w := num("do thuyen")
	ok("thuyền đậu đúng chỗ bạn bỏ lại", v.rider == null and Vector2(v.global_position.x - w[1], v.global_position.z - w[2]).length() < 0.5)
	await go(start)
	say("ve pho %.1f %.1f %.1f" % [m.player.global_position.x, m.player.global_position.y, m.player.global_position.z])
	await heard("du xe", 60.0)


func _watch(sc: NetScene) -> void:
	var t: Traffic = m.traffic
	await heard("nguoi ")
	var far := 0.0
	var n := 0
	for s: String in word("nguoi ").slice(1):
		var x := s.split(":")
		var p: Dictionary = m.crowd._people[int(x[0])]
		far = maxf(far, Vector2(p.pos.x - float(x[1]), p.pos.z - float(x[2])).length())
		n += 1
	ok("người đi đường cùng chỗ ở hai máy", n > 0 and far < 0.8, "%d người, lệch nhất %.2f m" % [n, far])
	await heard("xe ")
	var w := word("xe ")
	far = 0.0
	for s: String in w.slice(2):
		var x := s.split(":")
		var c := sc.car(int(x[0]))
		far = maxf(far, Vector2(c.global_position.x - float(x[1]), c.global_position.z - float(x[2])).length())
	ok("xe NPC cùng chỗ ở hai máy", absi(t.cars.size() - int(w[1])) < 2 and t.cars.all(func(c: TrafficCar) -> bool: return c.puppet) and far < 6.0, "%d/%s xe, lệch nhất %.1f m" % [t.cars.size(), w[1], far])
	if absi(t.cars.size() - int(w[1])) > 1:
		for c in t.cars:
			print("[%s]   %s puppet %s, nhắc %d ms trước" % [role, c.name, c.puppet, Time.get_ticks_msec() - int(sc._seen.get(sc.id_of(c), {"ms": 0}).ms)])
	await heard("tach")
	var q := num("tach")
	await go(Vector3(q[1] + 1.0, q[2] + 0.1, q[3]))
	var who: Dictionary = m.crowd._people[int(q[0])]
	var b: Brawler
	for o: Brawler in m.crowd.brawlers:
		if is_same(o.who, who):
			b = o
	ok("thấy người máy kia giữ, đang nằm", b != null and b.puppet and not b.standing())
	if b != null:
		b.struck(20.0, m.player.global_position, false, "dam_trai")
	await wait(2.0)
	ok("bị đánh xong vẫn do máy kia giữ", is_instance_valid(b) and b.puppet)
	var c: TrafficCar
	for o in t.cars:
		if o.mode == TrafficCar.RAIL and not o is Bus and not o.spec.bike:
			c = o
	await go(c.global_position + c.global_basis.x * 3.0)
	c.shove(c.global_basis.x * 2.0, c.global_position)
	say("huc %d" % sc.id_of(c))
	await wait(1.0)
	var place: Dictionary = m.buses.places[0]
	for p: Dictionary in m.buses.places:
		if p.at.distance_to(m.player.global_position) < place.at.distance_to(m.player.global_position):
			place = p
	await go(place.at)
	say("cho buyt %.1f %.1f %.1f" % [place.at.x, place.at.y, place.at.z])
	await heard("toi roi")
	await wait(3.0)
	ok("vẫn xem chung", sc.led())
	m.buses.call_bus(place)
	var came: bool = await until(func() -> bool: return m.buses.near_bus() != null, 60.0)
	ok("gọi xe buýt, máy kia đưa xe tới", came, str(place.name))
	if not came:
		say("sao")
		buses()
		await wait(1.0)
		quit(1)
		return
	m.buses.toggle()
	ok("lên được, ngồi được", await until(func() -> bool: return m.buses.ride != null and m.buses.ride.seated(), 25.0))
	if m.buses.ride == null:
		quit(1)
		return
	say("ngoi roi %d" % sc.id_of(m.buses.ride.bus))
	var from: Vector3 = m.player.global_position
	var gone: bool = await until(func() -> bool: return m.player.global_position.distance_to(from) > 30.0, 40.0)
	ok("xe buýt chở đi", gone)
	if not gone:
		say("dung yen")
		buses()
	await wait(2.0)
	say("xong het")
	await wait(1.0)


func _watch2(sc: NetScene) -> void:
	var t: Traffic = m.traffic
	var v: Boat = m.ben_beo.boats[0]
	var shore := v.to_global(Vector3(0, 1.0, v._half.y + 1.0))
	await go(shore)
	say("thuyen %.1f %.1f %.1f" % [shore.x, shore.y, shore.z])
	await heard("toi ben")
	await wait(1.0)
	Boat.toggle(m.player, m.ben_beo.boats)
	ok("lên thuyền", m.player.riding == v)
	Input.action_press("move_back")
	await wait(3.0)
	Input.action_release("move_back")
	Input.action_press("move_forward")
	await wait(4.0)
	Input.action_release("move_forward")
	v.leave(true)
	await wait(0.3)
	say("do thuyen %.2f %.2f" % [v.global_position.x, v.global_position.z])
	await heard("ve pho", 60.0)
	var a := num("ve pho")
	await go(Vector3(a[1], a[2], a[3]) + Vector3(1.5, 0.2, 0))
	ok("lại xem chung xe NPC", await until(func() -> bool: return sc.led() and t.cars.filter(func(x: TrafficCar) -> bool: return x.puppet).size() > 3, 25.0), str(t.cars.size()))
	var before := t.cars.filter(func(x: TrafficCar) -> bool: return x.puppet)
	say("du xe")
	ok("người dẫn thoát thì máy này chạy tiếp", await until(func() -> bool: return not sc.led(), 15.0))
	await wait(0.5)
	var keep := before.filter(func(x: TrafficCar) -> bool: return x in t.cars and not x.puppet).size()
	ok("xe NPC vẫn ở đó", keep * 2 > before.size(), "%d/%d" % [keep, before.size()])
	await wait(2.0)
	ok("và đang chạy", t.cars.any(func(x: TrafficCar) -> bool: return x.speed > 2.0))


## Khi hỏng: các xe buýt gần đây đang làm gì.
func buses() -> void:
	print("[%s]   tôi %s, làm được %s" % [role, m.player.global_position, m.buses._able()])
	for l: Dictionary in m.buses.lines:
		for b: Bus in l.pool:
			if not b.unit.is_empty():
				print("[%s]   %s puppet %s mode %d cách %.0f còn %.1f đỗ %.1f v %.1f kẹt %.0f vướng %s chờ %.1f cửa %.1f giữ %s/%.1f hở %.1f rời %.0f" % [role, b.name, b.puppet, b.mode, b.global_position.distance_to(m.player.global_position), b.to_stop(), b.dwell, b.speed, b.stuck, b.blocker, b._wait_x, b.wide, b.hold, b.afar_hold, b._gap, b._away])
