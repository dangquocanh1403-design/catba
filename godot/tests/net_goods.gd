extends SceneTree
## Hai máy khách thật, hai tài khoản thường: tiền, balo, đồ dưới đất, máu, đánh nhau do máy chủ giữ. Chạy bằng: GOODS=1 bash godot/tests/check_net.sh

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
	await wait(1.0)
	await (_one if role == "lai" else _two).call()
	net.leave()
	await wait(0.3)
	print("[%s] %d hỏng" % [role, bad])
	quit(mini(bad, 1))


func _near(to: Vector3, gap: float) -> void: # đi bộ tới, không nhảy
	var p: Player = m.player
	for i in 900:
		var way := to - p.global_position
		way.y = 0.0
		if way.length() < gap:
			break
		p.global_position += way.normalized() * minf(0.08, way.length())
		p._body.rotation.y = atan2(-way.x, -way.z)
		await physics_frame
	await wait(0.4)


func _one() -> void:
	var w: Wallet = m.wallet
	var bag: Bag = m.bag_world.bag
	ok("người mới có vốn và đồ khởi đầu", w.cash == Wallet.START_CASH and w.bank == Wallet.START_BANK and bag.count("nuoc_suoi") == 2)
	w.pay(38000, "Sữa tươi", "", "sua")
	bag.add("sua", 1)
	await wait(1.0)
	ok("mua đồ", w.cash == 462000 and bag.count("sua") == 1)
	w.earn(5_000_000, "Lái taxi điện")
	await wait(1.0)
	ok("tự cộng tiền thì bị trả lại", w.cash == 462000, str(w.cash))
	w.pay(1000, "Hộp cứu thương", "", "hop_y_te")
	bag.add("hop_y_te", 1)
	await wait(1.0)
	ok("mua rẻ hơn giá thì không được", w.cash == 462000 and bag.count("hop_y_te") == 0)
	bag.add("mat_ong", 3)
	await wait(1.0)
	ok("tự thêm đồ vào balo thì bị lấy lại", bag.count("mat_ong") == 0)
	var o: NetPerson = net.client.people.values()[0]
	var number := ""
	for k: String in Wallet.folk:
		if k != w.account:
			number = k
	ok("chuyển khoản cho bạn", w.transfer(number, 200_000) == "")
	await wait(0.5)
	await _near(o.global_position, 1.3)
	ok("bỏ đồ xuống đất", m.bag_world.drop(bag.find("uong"), 1))
	await until(func() -> bool: return m.bag_world.bag.drops.size() == 1, 3.0)
	say("nhat di")
	ok("bạn nhặt thì biến mất", await heard("nhat xong") and bag.drops.is_empty())
	await heard("danh di")
	for i in 30: # đánh tới khi gục
		if said.any(func(t: String) -> bool: return t.contains("hạ gục")):
			break
		await _near(o.global_position, 0.95)
		var way: Vector3 = o.global_position - m.player.global_position
		m.player._body.rotation.y = atan2(-way.x, -way.z)
		await wait(0.15)
		m.player.fight._go("dam_trai", 1.0, 0.0)
		await wait(0.6)
	ok("hạ gục bạn", said.any(func(t: String) -> bool: return t.contains("hạ gục")))
	await heard("xong het", 60.0)


func _two() -> void:
	var w: Wallet = m.wallet
	var bag: Bag = m.bag_world.bag
	ok("nhận chuyển khoản", await until(func() -> bool: return w.bank == Wallet.START_BANK + 200_000, 40.0))
	await heard("nhat di")
	ok("thấy đồ bạn bỏ", bag.drops.size() == 1)
	var at: Array = bag.drops[0].at
	await _near(Vector3(at[0], at[1], at[2]), 0.5)
	m.bag_world.pick_up()
	ok("nhặt được", await until(func() -> bool: return bag.count("nuoc_suoi") == 3 and bag.drops.is_empty(), 4.0))
	say("nhat xong")
	m.vitals.hurt(60.0)
	await wait(0.7)
	m.vitals.health = 100.0 # gian: tự đầy máu
	await wait(1.2)
	ok("tự tăng máu thì bị sửa lại", m.vitals.health < 50.0, "%.0f" % m.vitals.health)
	bag.remove(bag.find("thuoc"), 1)
	m.vitals.health = minf(m.vitals.health + 25.0, 100.0)
	await wait(1.2)
	ok("dùng băng gạc thì máu lên thật", m.vitals.health > 60.0, "%.0f" % m.vitals.health)
	var before: float = m.vitals.health
	say("danh di")
	ok("bị đánh thì mất máu", await until(func() -> bool: return m.vitals.health < before - 5.0, 20.0), "%.0f" % m.vitals.health)
	ok("gục thì tỉnh lại ở bệnh viện", await until(func() -> bool: return m.vitals.health > 90.0 and Vector2(m.player.global_position.x, m.player.global_position.z).distance_to(NetServer.HOSPITAL) < 40.0, 40.0))
	await wait(1.5)
	ok("máy chủ cho ở lại bệnh viện", Vector2(m.player.global_position.x, m.player.global_position.z).distance_to(NetServer.HOSPITAL) < 40.0 and m.vitals.health > 90.0)
	say("xong het")
	await wait(0.5)
	net.leave()
	await wait(1.5)
	net.client._go()
	await until(func() -> bool: return net.live, 20.0)
	await wait(0.5)
	ok("vào lại còn đủ tiền, đồ", w.bank == Wallet.START_BANK + 200_000 and bag.count("nuoc_suoi") == 3 and bag.count("bang_gac") == 0)
