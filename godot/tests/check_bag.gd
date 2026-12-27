extends SceneTree
## Thử balo với nhân vật thật trên map: thêm, dồn ô, dùng, bỏ xuống, nhặt lên, quầy phát đồ, ống nhòm, lưu và đọc lại, phím bị khóa khi mở bảng.
## Chạy: godot --headless --path . --fixed-fps 60 -s res://tests/check_bag.gd -- --new-bag

var _main: Node
var _bad := 0


func _initialize() -> void:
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


func _click(at: Vector2, twice := false) -> void:
	var m := InputEventMouseMotion.new() # nút bấm chỉ nhận khi chuột đã đưa vào
	m.position = at
	m.global_position = at
	root.push_input(m)
	await _wait(0.05)
	for k in 2 if twice else 1:
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = at
			e.global_position = at
			e.pressed = down
			e.double_click = k == 1
			root.push_input(e)
	await _wait(0.05)


func _run() -> void:
	await _wait(0.2)
	root.size = Vector2i(1600, 900) # chạy --headless thì cửa sổ chỉ có 64 px, bấm chuột sẽ trượt
	var w: BagWorld = _main.bag_world
	var b: Bag = w.bag
	var v: Vitals = _main.vitals
	var p: Player = _main.player
	var hud: GameHud = _main.hud
	_main.teleport("xanh-square")
	await _wait(3.0)
	_ok("Balo mới có đồ ban đầu", b.used() == Items.START.size())
	for id: String in Items.LIST:
		var it: Dictionary = Items.LIST[id]
		_ok("Món %s đủ hình, mô hình" % id, Items.icon(id) != null and Items.model(id).find_children("*", "MeshInstance3D", true, false).size() > 0 and Items.VERB.has(it.kind))
	# Dồn ô, đầy balo
	var first := b.total()
	_ok("Dồn cùng loại vào một ô", b.add("nuoc_suoi", 3) == 0 and b.count("nuoc_suoi") == 5 and b.used() == Items.START.size())
	_ok("Tối đa 20 món tính tổng, dư thì trả lại", b.add("bang_gac", 30) == 30 - (20 - first - 3) and b.total() == 20 and b.add("cam", 1) == 1)
	b.remove(b.find("thuoc"), b.count("bang_gac") - 1)
	b.move(0, 15)
	_ok("Đổi ô", b.slots[0] == null and b.slots[15].id == "banh_mi_cay")
	b.move(15, 0)
	# Bảng
	await _tap(KEY_TAB)
	_ok("Tab mở balo", hud.modal == w.panel and w.panel.visible)
	var at := p.global_position
	Input.action_press("move_forward")
	await _wait(0.6)
	Input.action_release("move_forward")
	_ok("Đang mở balo thì không đi", p.global_position.distance_to(at) < 0.1)
	v.food = 40.0
	await _click(w.panel._cells[0].global_position + Vector2(20, 20), true)
	_ok("Bấm đúp bánh mì: ăn", v.food > 74.0 and b.count("banh_mi_cay") == 1, "no %.1f, còn %d" % [v.food, b.count("banh_mi_cay")])
	var n := b.used()
	for i in Bag.SLOTS:
		if b.slots[i] != null and b.slots[i].id == "non_la":
			await _click(w.panel._cells[i].global_position + Vector2(20, 20))
			await _click(w.panel._use.global_position + w.panel._use.size * 0.5)
	_ok("Nút Đội: nón lá lên đầu, vẫn còn trong balo", b.worn == "non_la" and w._hat != null and b.used() == n)
	await _tap(KEY_TAB)
	_ok("Tab đóng balo", hud.modal == null)
	await _tap(KEY_TAB)
	_ok("Tab mở lại", hud.modal == w.panel)
	await _tap(KEY_ESCAPE)
	_ok("Esc đóng balo", hud.modal == null and not w.panel.visible)
	# Bỏ xuống, nhặt lên
	var slot := b.find("uong")
	var had := b.count("nuoc_suoi")
	_ok("Bỏ 3 chai nước xuống đất", w.drop(slot, 3) and b.count("nuoc_suoi") == had - 3 and b.drops.size() == 1)
	var gap := absf(w._drops[0].global_position.y - p.global_position.y)
	_ok("Đồ nằm trên mặt đất cạnh chân", gap < 0.5 and w._drops[0].global_position.distance_to(p.global_position) < 1.5, "lệch cao %.2f m" % gap)
	await _wait(0.4)
	_ok("Có lời nhắc nhặt", hud.prompt.text.contains("nhặt nước suối ×3"), hud.prompt.text)
	await _tap(KEY_G)
	_ok("G nhặt lại đủ", b.count("nuoc_suoi") == had and b.drops.is_empty())
	b.add("cam", 20)
	for i in 14:
		w.drop(b.find("uong") if i % 2 else b.find("an"), 1)
	var close := false
	for i in w._drops.size():
		for j in i:
			close = close or w._drops[i].global_position.distance_to(w._drops[j].global_position) < 0.3
	_ok("Bỏ nhiều món không chồng lên nhau", not close and w._drops.size() == b.drops.size(), "%d món" % w._drops.size())
	# Lưu, đọc lại
	b.path = "user://balo-thu.json"
	b.save()
	var c := Bag.new()
	c.path = b.path
	_ok("Lưu rồi đọc lại giống hệt", c.restore() and JSON.stringify(c.slots) == JSON.stringify(b.slots) and c.worn == "non_la" and c.drops.size() == b.drops.size())
	var f := FileAccess.open(b.path, FileAccess.WRITE)
	f.store_string('{"slots":[{"id":"mon_la","n":3},{"id":"dua","n":-2},{"id":"dua","n":999},null,7],"drops":[{"id":"dua"}],"worn":"dua"}')
	f.close()
	var d := Bag.new()
	d.path = b.path
	_ok("Tệp lưu hỏng vẫn mở được", d.restore() and d.used() == 1 and d.count("dua") == Items.LIST.dua.stack and d.worn == "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(b.path))
	b.path = ""
	c.free()
	d.free()
	while not b.drops.is_empty():
		await _tap(KEY_G)
	# Đèn pin, thuốc, ống nhòm
	for i in Bag.SLOTS:
		if b.slots[i] != null and b.slots[i].id == "den_pin":
			w.use(i)
	await _wait(0.6)
	_ok("Cầm đèn pin, tay giơ lên", w._light != null and w._arm.weight > 0.95)
	v.health = 50.0
	await _wait(2.6)
	w.use(b.find("thuoc"))
	_ok("Băng gạc hồi máu", v.health >= 74.0, "máu %.0f" % v.health)
	w.look(true)
	await _wait(0.3)
	_ok("Ống nhòm: đổi camera, đứng yên", root.get_camera_3d() == w._scope and p.busy)
	await _tap(KEY_TAB)
	await _wait(0.1)
	_ok("Cất ống nhòm: về camera cũ", root.get_camera_3d() == p.camera and not p.busy)
	# Bản đồ trong balo mở bản đồ lớn; phím bản đồ khi đang nhìn ống nhòm chỉ cất ống nhòm
	for i in Bag.SLOTS:
		if b.slots[i] != null and b.slots[i].id == "ban_do":
			w.toggle()
			w.use(i)
			break
	_ok("Món bản đồ mở bản đồ lớn", hud.modal == hud.big)
	await _tap(KEY_TAB)
	_ok("Tab không chen vào bản đồ lớn", hud.modal == hud.big)
	await _tap(KEY_M)
	_ok("M đóng bản đồ lớn", hud.modal == null)
	w.look(true)
	await _wait(0.1)
	await _tap(KEY_M)
	_ok("Đang nhìn ống nhòm, M chỉ cất ống nhòm", not w.looking and hud.modal == null)
	# Hết đồ ăn
	for i in Bag.SLOTS:
		if b.slots[i] != null and Items.LIST[b.slots[i].id].kind == "an":
			b.remove(i, 99)
	v.food = 50.0
	await _tap(KEY_E)
	_ok("Hết đồ ăn thì E báo", v.food <= 50.0 and hud._toast.contains("hết đồ ăn"))
	# Từng quầy: đứng được trước quầy, với tới quầy, lấy được đồ
	for s: Dictionary in BagWorld.STANDS + w.counters:
		var front: Vector3 = s.at + Basis(Vector3.UP, deg_to_rad(s.turn)) * Vector3(0, 0, 1.0)
		if _main.terrain.bay != null and _main.terrain.bay.material != null:
			_main.terrain.bay.follow(front, 0.0)
		v.placed()
		p.global_position = front + Vector3.UP * 0.25
		p.velocity = Vector3.ZERO
		await _wait(0.8)
		var stood := absf(p.global_position.y - s.at.y) < 0.2 and Vector2(p.global_position.x - front.x, p.global_position.z - front.z).length() < 0.3
		var k := 0
		await _tap(KEY_G)
		var opened: bool = hud.modal == w.panel and w.panel.stand.get("id", "") == s.id
		var id: String = s.items[0]
		b.remove(b.find(Items.LIST[id].kind), 1)
		k = b.count(id)
		if opened:
			await _click(w.panel._shelf[0].global_position + Vector2(20, 20))
		_ok("Quầy %s" % s.name, stood and opened and b.count(id) == k + 1, "đứng %s, mở %s" % [stood, opened])
		await _tap(KEY_ESCAPE)
	print("KẾT QUẢ: %d hỏng" % _bad)
	quit(1 if _bad else 0)
