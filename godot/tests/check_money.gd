extends SceneTree
## Thử tiền: ví, ATM, chuyển khoản trong điện thoại, mua đồ, vé xe buýt, tiền xăng, lưu và đọc lại.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_money.gd -- --new-bag   (có màn hình thì thêm --pics=thư_mục, --only=tên để chỉ chụp một cây ATM)

var _main: Node
var _bad := 0
var _pics := ""
var _only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pics="):
			_pics = a.trim_prefix("--pics=")
			RenderingServer.render_loop_enabled = false
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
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


func _tap(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _wait(0.05)


func _shot(name_: String) -> void:
	if _pics == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_pics, name_])
	RenderingServer.render_loop_enabled = false


func _press(on: Node, text: String) -> bool:
	for b: Button in on.find_children("*", "Button", true, false):
		if b.is_queued_for_deletion() or b.get_parent().is_queued_for_deletion() or not b.is_visible_in_tree():
			continue
		var words := b.text
		for l in b.get_children():
			if l is Label:
				words += "|" + l.text
		if words.begins_with(text) or words.contains("|" + text):
			b.pressed.emit()
			return true
	return false


## Đưa nhân vật tới trước máy thứ i.
func _to_machine(q: Dictionary) -> void:
	var p: Player = _main.player
	if _main.terrain.bay != null and _main.terrain.bay.material != null:
		_main.terrain.bay.follow(q.at, 0.0)
	_main.vitals.placed()
	p.global_position = q.at + Vector3.UP * 0.2
	p.velocity = Vector3.ZERO
	await _wait(0.7)


func _run() -> void:
	await _wait(0.2)
	root.size = Vector2i(1600, 900)
	var w: Wallet = _main.wallet
	var p: Player = _main.player
	var hud: GameHud = _main.hud
	var atm: Atm = _main.atm
	_main.day_night.override_hours = 10.0
	_main.day_night.apply()
	_main.teleport("xanh-square")
	await _wait(1.5)
	if _pics == "":
		await _rules(w)
	# Từng cây ATM: đứng được trước máy, nền không hụt, bấm G mở máy
	for q: Dictionary in atm.points:
		if _only != "" and q.id != _only:
			continue
		await _to_machine(q)
		var stood := p.global_position.distance_to(q.at) < 0.45 and p.is_on_floor()
		if _pics != "":
			var out: Vector3 = (q.at - q.look) * Vector3(1, 0, 1)
			out = out.normalized()
			var eye := Camera3D.new()
			_main.add_child(eye)
			eye.fov = 60.0
			p.global_position += out.cross(Vector3.UP) * 1.6 + out * 0.8
			eye.global_position = q.at + out * 5.5 + out.cross(Vector3.UP) * 2.2 + Vector3.UP * 1.8
			eye.look_at(q.at + Vector3.UP * 1.2)
			eye.current = true
			await _wait(0.3)
			await _shot("atm-%s%s" % [q.id, "-cdm" if q.cdm else ""])
			p.camera.current = true
			eye.queue_free()
			await _to_machine(q)
		await _tap(KEY_G)
		_ok("ATM %s%s: đứng được, G mở máy" % [q.name, " (CDM)" if q.cdm else ""], stood and hud.modal == atm.panel, "lệch %.2f" % p.global_position.distance_to(q.at))
		if q == atm.points[0]:
			await _shot("man-hinh-atm")
			var bank := w.bank
			var cash := w.cash
			_ok("Mở trang rút tiền", _press(atm.panel, "Rút tiền"))
			await _wait(0.1)
			await _shot("rut-tien")
			_press(atm.panel, "500.000 đ")
			await _wait(2.0)
			_ok("Rút 500.000 đ", w.bank == bank - 500000 and w.cash == cash + 500000, "%d %d" % [w.cash, w.bank])
			await _shot("rut-xong")
			atm.panel._go("rut_khac")
			for k in [KEY_7, KEY_5, KEY_0, KEY_0, KEY_0, KEY_ENTER]:
				await _tap(k)
			_ok("75.000 đ không phải bội số 50.000: từ chối", w.bank == bank - 500000 and atm.panel._note != "" and hud.modal == atm.panel, atm.panel._note)
			atm.panel._go("nop")
			for k in [KEY_3, KEY_0, KEY_0, KEY_0, KEY_0, KEY_0]:
				await _tap(k)
			await _shot("nop-tien")
			await _tap(KEY_ENTER)
			await _wait(2.0)
			_ok("Nộp 300.000 đ bằng phím số", w.bank == bank - 200000 and w.cash == cash + 200000, "%d %d" % [w.cash, w.bank])
			atm.panel._go("rut")
			_press(atm.panel, "200.000 đ")
			await _wait(0.3)
			await _tap(KEY_ESCAPE)
			await _wait(1.8)
			_ok("Bỏ đi khi máy đang đếm: chưa trừ tiền", hud.modal == null and w.bank == bank - 200000)
			await _tap(KEY_G)
			atm.panel._go("so")
			await _wait(0.1)
			await _shot("giao-dich-atm")
		await _tap(KEY_ESCAPE)
	if _pics == "": # đi bộ từ ngoài vỉa hè vào buồng Agribank
		var q: Dictionary = atm.points[1]
		var out: Vector3 = ((q.at - q.look) * Vector3(1, 0, 1)).normalized()
		p.global_position = q.at + out * 4.2 + Vector3.UP * 0.4
		p.yaw = atan2(out.x, out.z)
		p._smooth_yaw = p.yaw
		await _wait(0.6)
		Input.action_press("move_forward")
		for i in 240:
			await physics_frame
			if not atm.near().is_empty():
				break
		Input.action_release("move_forward")
		_ok("Đi bộ vào được buồng Agribank", atm.near().get("id", "") == "agribank_cang", "còn %.2f m" % p.global_position.distance_to(q.at))
	if _only != "":
		quit(_bad)
		return
	await _phone(w)
	if _pics == "":
		await _shops(w)
	print("KẾT QUẢ: %d hỏng" % _bad)
	quit(1 if _bad else 0)


func _rules(w: Wallet) -> void:
	_ok("Ví mới", w.cash == Wallet.START_CASH and w.bank == Wallet.START_BANK and w.account.length() == 12, w.account)
	_ok("Chữ tiền", Wallet.vnd(1234567) == "1.234.567 đ" and Wallet.vnd(-5000) == "-5.000 đ" and Wallet.vnd(0) == "0 đ")
	var t := Wallet.new()
	t.path = ""
	t.account = "1"
	t.cash = 100000
	t.bank = 200000
	_ok("Đủ tiền mặt thì trả tiền mặt", t.pay(60000, "a") and t.cash == 40000 and t.bank == 200000)
	_ok("Thiếu tiền mặt thì trả tài khoản", t.pay(60000, "a") and t.cash == 40000 and t.bank == 140000)
	_ok("Chỉ nhận tiền mặt mà thiếu thì từ chối", not t.pay(60000, "a", Wallet.CASH) and t.cash == 40000 and t.bank == 140000)
	_ok("Số âm bị từ chối", not t.pay(-5, "a") and not t.earn(-5, "a") and not t.withdraw(-5) and not t.deposit(-5) and t.transfer("190010000002", -5000) != "" and t.cash == 40000)
	_ok("Quá số dư bị từ chối", not t.withdraw(150000) and not t.deposit(50000) and t.transfer("190010000002", 150000) != "" and t.transfer("999", 5000) != "")
	_ok("Trả sau, thiếu thì góp cả hai", t.settle(170000, "x") == 170000 and t.cash == 10000 and t.bank == 0, "%d %d" % [t.cash, t.bank])
	var copy := Wallet.new()
	copy.path = ""
	_ok("Đóng gói rồi mở lại y nguyên", copy.unpack(JSON.parse_string(JSON.stringify(t.pack()))) and copy.cash == t.cash and copy.bank == t.bank and copy.log_.size() == t.log_.size() and JSON.stringify(copy.pack()) == JSON.stringify(t.pack()))
	_ok("Gói hỏng bị từ chối", not copy.unpack({"account": "1", "cash": -5, "bank": 3}) and not copy.unpack(null) and not copy.unpack({"account": "1", "cash": "x", "bank": 3}) and copy.cash == t.cash)
	t.path = "user://thu_vi.json"
	t.save()
	copy.path = t.path
	copy.cash = 0
	_ok("Ghi tệp, đọc lại", copy.restore() and copy.cash == t.cash)
	copy.last_gift = "2020-01-01"
	_ok("Tiền sinh hoạt mỗi ngày một lần", copy.daily() == Wallet.DAILY and copy.daily() == 0 and copy.bank == t.bank + Wallet.DAILY)
	await _wait(0.1)
	DirAccess.remove_absolute(t.path)
	t.free()
	copy.free()


func _phone(w: Wallet) -> void:
	var ph: Phone = _main.phone
	_main.teleport("xanh-square")
	await _wait(1.5)
	await _tap(KEY_UP)
	await _wait(0.4)
	await _shot("dien-thoai")
	ph._open("ngan_hang")
	await _wait(0.2)
	await _shot("ngan-hang")
	_press(ph, "Chuyển khoản")
	await _wait(0.1)
	await _shot("nguoi-nhan")
	_press(ph, "Thợ sửa xe")
	await _wait(0.1)
	var at: Vector3 = _main.player.global_position
	for k in [KEY_1, KEY_5, KEY_0, KEY_0, KEY_0, KEY_0]:
		await _tap(k)
	await _shot("nhap-tien")
	_ok("Phím số gõ tiền, không đưa đi địa danh", ph._pay.typed == "150000" and _main.player.global_position.distance_to(at) < 5.0, str(ph._pay))
	var bank := w.bank
	await _tap(KEY_ENTER)
	await _shot("kiem-tra")
	_ok("Chưa xác nhận thì chưa trừ", w.bank == bank)
	_press(ph, "Chuyển tiền")
	await _wait(0.1)
	await _shot("chuyen-xong")
	_ok("Chuyển 150.000 đ cho thợ sửa xe", w.bank == bank - 150000 and w.log_[0].to == "190010000002", str(w.log_[0]))
	ph._bank_amount("190010000002")
	ph._typing.call("9")
	for i in 3:
		ph._typing.call("000")
	ph._typing.call("ok")
	_ok("Quá số dư: không sang trang xác nhận", not _press(ph, "Chuyển tiền") and w.bank == bank - 150000)
	ph._bank_number()
	for c in "190010000005":
		ph._typing.call(c)
	ph._typing.call("ok")
	_ok("Nhập đúng số tài khoản thì tới trang nhập tiền", ph._pay.get("to", "") == "190010000005")
	ph._bank_log()
	await _wait(0.1)
	await _shot("lich-su")
	_ok("Có lịch sử giao dịch", ph._items.size() > 2)
	ph._show("ngan_hang")
	_ok("Chỉ đường tới ATM", _press(ph, "Chỉ đường tới ATM") and _main.guide.goal != Vector2.INF, _main.guide.title)
	_main.guide.clear()
	await _tap(KEY_ESCAPE)


func _shops(w: Wallet) -> void:
	var p: Player = _main.player
	var bag: BagWorld = _main.bag_world
	bag.panel.stand = BagWorld.STANDS[0]
	for i in Bag.SLOTS:
		bag.bag.slots[i] = null
	var cash := w.cash
	bag.panel._get_one(-1)
	_ok("Mua bánh mì cay trừ 5.000 đ", w.cash == cash - 5000 and bag.bag.count("banh_mi_cay") == 1)
	w.cash = 1000
	var bank := w.bank
	w.bank = 2000
	bag.panel._get_one(-1)
	_ok("Hết tiền không mua được", bag.bag.count("banh_mi_cay") == 1 and w.cash == 1000 and w.bank == 2000 and _main.hud._toast.contains("Không đủ tiền"), _main.hud._toast)
	bag.panel.stand = {}
	w.bank = bank
	w.cash = 500000
	for i in Bag.SLOTS:
		bag.bag.slots[i] = null
	bag.bag.add("nuoc_suoi", 10)
	bag.bag.add("cam", 10)
	bag.panel.stand = BagWorld.STANDS[0]
	bag.panel._get_one(-1)
	_ok("Balo đầy thì không trừ tiền", w.cash == 500000 and bag.bag.total() == 20)
	bag.panel.stand = {}
	# Xe buýt
	_ok("Giá vé đọc đúng", _main.buses.lines.all(func(l: Dictionary) -> bool: return BusLines.fare(l) >= 10000))
	# Xăng: bơm gần hết tiền thì tự ngắt, treo vòi thì trả
	var r: Refuel = _main.refuel
	var g: Refuel.Gun = r.guns.filter(func(x: Refuel.Gun) -> bool: return x.fuel == "xang")[0]
	var car: Vehicle = _main.fleet.cars.filter(func(v: Vehicle) -> bool: return v.kind == "oto_bon_cua")[0]
	car.fuel = 10.0
	w.cash = 60000
	w.bank = 0
	g.still = false
	g.state = Refuel.PLUGGED
	g.car = car
	g.car_at = car.global_position
	g.ease = 1.0
	g.litres = 0.0
	g.done = false
	g.litres = 3.2 # đã bơm gần 60.000 đ
	_ok("Sắp hết tiền thì báo", r._broke() == (g.money() + 300 > 60000), "%d đ" % g.money())
	var cost := g.money()
	r._hang(g)
	_ok("Treo vòi thì trả tiền xăng", w.cash == 60000 - cost and g.litres == 0.0 and w.log_[0].what == "Đổ xăng", "%d đ" % cost)
	r._hang(g)
	_ok("Treo lại không trả hai lần", w.cash == 60000 - cost)
	p.velocity = Vector3.ZERO
