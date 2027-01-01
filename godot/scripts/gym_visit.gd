class_name GymVisit
extends StaticBody3D
## Người chơi tập ở Quốc Fitness: đứng cạnh máy bấm phím nhặt đồ (G) để vào máy, giữ Space hoặc chuột trái để tập, A/D đổi mức tạ, G hoặc F để thôi.
## Mỗi lần đủ một nhịp thì nhóm cơ của máy đó to thêm (look.gym, scripts/character_creator/muscle.gd); người đổi dáng khi nghỉ tay hoặc rời máy. Lưu cùng nhân vật.
## Lúc tập, Player.riding trỏ vào đây nên đi lại, đánh nhau, điện thoại tự khóa. Vé ngày theo ngày trong game.

const REACH := 1.6 # m
const TICKET := 30_000
const GAIN := 0.007 # phần cơ thêm mỗi nhịp, tạ vừa sức, còn sung
const FRESH := 40.0 # số nhịp mỗi nhóm cơ một ngày game trước khi mỏi, tập thêm lên chậm hẳn
const STEP := 0.035 # cơ thêm chừng này thì dựng lại thân người

var main: Node
var _path := Account.path("gym.json")
var player: Player
var stations: Array = []
var on := {} # máy đang tập
var kg := {} # loại máy -> mức tạ đang chọn
var reps := 0
var phase := 0.0 # 0..1 trong một nhịp
var straining := false
var speed := 0.0
var _pose: GymPose
var _gym := {}
var _shown := {} # cơ lúc dựng thân gần nhất
var _day := -1
var _done := {} # nhóm cơ -> số nhịp trong ngày
var _paid := -1 # ngày đã mua vé
var _keep := true
var _old_cam := 6.0
var _belt := 0.0
var _leaving := false
var panel: GymPanel
var skip: Array[RID] = [] # khung máy không chắn camera lúc đang tập


func setup(of: Node, gym: QuocGym, keep := true) -> void:
	main = of
	player = of.player
	stations = gym.stations
	process_priority = 5
	_keep = keep
	for c in gym.get_children():
		if c is StaticBody3D and str(c.name).begins_with("GymMay"):
			skip.append((c as StaticBody3D).get_rid())
	_pose = GymPose.new()
	player._bones.add_child(_pose)
	player._bones.skeleton_updated.connect(func() -> void:
		if not on.is_empty():
			_pose.carry())
	panel = GymPanel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visit = self
	panel.visible = false
	of.hud.add_child(panel)
	if keep and FileAccess.file_exists(_path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
		if d is Dictionary:
			_day = int(d.get("day", -1))
			_paid = int(d.get("paid", -1))
			_done = d.get("done") if d.get("done") is Dictionary else {}
			kg = d.get("kg") if d.get("kg") is Dictionary else {}


func today() -> int:
	return int(floorf((main.day_night.unix_now() + Geo.UTC_OFFSET_HOURS * 3600.0) / 86400.0))


func near() -> Dictionary:
	if player.riding != null or player.swimming or player.fallen() or not main.walking or main.hud.modal != null:
		return {}
	var best := {}
	var far := REACH
	for s: Dictionary in stations:
		var off: Vector3 = player.global_position - (s.xf as Transform3D).origin
		if absf(off.y) > 1.2:
			continue
		var gap := minf(Vector2(off.x, off.z).length(), player.global_position.distance_to(s.out) + 0.25)
		if gap < far:
			far = gap
			best = s
	return best


func prompt() -> String:
	var s := near()
	if s.is_empty():
		return ""
	var k: Dictionary = QuocGym.KINDS[s.kind]
	var fee := "" if _paid == today() else "   (vé ngày %s)" % Wallet.vnd(TICKET)
	return "%s: %s, tập %s%s" % [Keys.text("nhat_do"), k.do, muscles(s.kind), fee]


static func muscles(kind: String) -> String:
	var names := []
	var work: Dictionary = QuocGym.KINDS[kind].work
	for g: String in work:
		if float(work[g]) >= 0.35:
			names.append(CharMuscle.NAMES[g].to_lower())
	return ", ".join(names)


## Dòng nhắc khi đang tập (main._update_hud gọi như với xe, thuyền).
func status() -> String:
	return "Giữ %s hoặc chuột trái: tập   %s / %s: %s   %s: thôi tập" % [Keys.text("nhay"), Keys.text("move_left"), Keys.text("move_right"), "đổi tốc độ" if on.get("kind", "") == "chay_bo" else "đổi mức tạ", Keys.text("nhat_do")]


func forward() -> Vector3:
	return (on.xf as Transform3D).basis.z if not on.is_empty() else Vector3.FORWARD


func take(event: InputEvent) -> bool:
	if on.is_empty():
		if not event.is_action_pressed("nhat_do"):
			return false
		var s := near()
		if s.is_empty():
			return false
		if _paid != today():
			if not Wallet.me.pay(TICKET, "Vé ngày Quốc Fitness"):
				return true
			_paid = today()
			main.hud.say("Đã mua vé ngày Quốc Fitness %s, tập thoải mái tới hết hôm nay" % Wallet.vnd(TICKET), 4.0)
		start(s)
		return true
	if event.is_action_pressed("nhat_do") or event.is_action_pressed("xe"):
		leave()
		return true
	for q: Array in [["move_left", -1], ["move_right", 1]]:
		if event.is_action_pressed(q[0]):
			change(q[1])
			return true
	for a: String in ["nhay", "danh", "do_don", "move_forward", "move_back", "ngoi", "thuyen", "dien_thoai", "balo"]:
		if event.is_action_pressed(a):
			return true
	return false


func load_now() -> int:
	return int(kg.get(on.kind, 0)) if not on.is_empty() else 0


## Mức tạ vừa sức: cơ chính của máy càng to thì càng nặng.
func fit(kind: String) -> float:
	var k: Array = QuocGym.KINDS[kind].kg
	return lerpf(float(k[0]) + (float(k[1]) - float(k[0])) * 0.22, float(k[1]), float(_gym.get(_main_of(kind), 0.0)))


func _main_of(kind: String) -> String:
	return (QuocGym.KINDS[kind].work as Dictionary).keys()[0]


func change(way: int) -> void:
	var k: Array = QuocGym.KINDS[on.kind].kg
	var most := snappedf(fit(on.kind) * 1.15, float(k[2]))
	var want: float = load_now() + way * float(k[2])
	if want > minf(most, k[1]) and want <= float(k[1]):
		main.hud.say("Chưa đủ sức lên %d %s, tập thêm %s đã" % [int(want), unit(), CharMuscle.NAMES[_main_of(on.kind)].to_lower()], 2.5)
		return
	kg[on.kind] = int(clampf(want, k[0], k[1]))


func unit() -> String:
	return "km/h" if on.get("kind", "") == "chay_bo" else "kg"


func start(s: Dictionary) -> void:
	on = s
	_leaving = false
	reps = 0
	phase = 0.0
	_belt = 0.0
	_gym = CharMuscle.clean(player.look.get("gym", {}))
	_shown = _gym.duplicate()
	if _day != today():
		_day = today()
		_done = {}
	var k: Array = QuocGym.KINDS[s.kind].kg
	if not kg.has(s.kind):
		kg[s.kind] = int(maxf(snappedf(fit(s.kind) * 0.95, k[2]), k[0]))
	kg[s.kind] = int(clampf(float(kg[s.kind]), k[0], k[1]))
	player._drop_moves()
	player.riding = self
	player.velocity = Vector3.ZERO
	player._col.set_deferred("disabled", true)
	player._body.position = Vector3.ZERO
	var x: Transform3D = s.xf
	player.global_position = x.origin + (Vector3.UP * 0.145 if s.kind == "chay_bo" else Vector3.ZERO)
	player._body.global_rotation = Vector3(0, atan2(x.basis.z.x, x.basis.z.z) + PI, 0)
	_old_cam = player.cam_distance
	player.cam_distance = 3.4
	# nhìn từ phía lối đi, chéo trước hoặc sau người tập
	var hall := Vector3(x.origin.x, 0, x.origin.z)
	for o: Dictionary in stations:
		if o.kind == "xa_don":
			hall = (o.xf as Transform3D).origin
	var door: Vector3 = stations[0].xf.origin.lerp(stations[1].xf.origin, 0.5)
	var axis := (hall - door).normalized()
	var on_axis := hall + axis * (x.origin - hall).dot(axis)
	var from := (on_axis - x.origin) * Vector3(1, 0, 1)
	from = (from.normalized() if from.length() > 1.0 else -x.basis.z) - axis * (1.6 if s.kind in ["dap_dui", "day_nguc", "gap_bung"] else 0.55)
	if s.kind == "xa_don": # sát vách cuối phòng: nhìn từ phía trước
		from = x.basis.z + x.basis.x * 0.5
	player.yaw = atan2(from.x, from.z)
	player.pitch = -0.3 if s.kind == "dap_dui" else -0.16
	player._play("dung", 0.2)
	_pose.st = s
	_pose.t = 0.0
	_pose.hold = 0.0
	panel.follow()


func leave() -> void:
	if on.is_empty():
		return
	var spot: Vector3 = on.out
	release()
	player.global_position = spot + Vector3.UP * 0.03
	player.velocity = Vector3.ZERO
	player._ground_time = -0.4 # Space đang giữ để tập thì đừng nhảy ngay


## Buông máy (dịch chuyển, bay, hết giờ): máy về chỗ cũ, cơ thể đổi dáng, lưu.
func release() -> void:
	if on.is_empty():
		return
	GymPose.settle(on)
	on = {}
	_pose.st = {}
	_pose.hold = 0.0
	straining = false
	player.riding = null
	player._col.set_deferred("disabled", false)
	player.cam_distance = _old_cam
	player._play("dung", 0.2)
	_rebuild(0.0005)
	_save()
	panel.follow()


func _process(delta: float) -> void:
	if on.is_empty():
		return
	if player.riding != self:
		release()
		return
	if main.vitals.health <= 0.0:
		leave()
		return
	_pose.hold = move_toward(_pose.hold, 1.0, delta * 2.6)
	player._body.visible = player._dist > 0.85
	var k: Dictionary = QuocGym.KINDS[on.kind]
	var v: Vitals = main.vitals
	var go: bool = not main.hud.modal and _pose.hold >= 1.0 and (Input.is_action_pressed("nhay") or Input.is_action_pressed("danh"))
	if v.winded or (phase == 0.0 and v.stamina < 9.0):
		go = false
	var hard := clampf(load_now() / maxf(fit(on.kind), 1.0), 0.25, 1.2)
	if on.kind == "chay_bo":
		var kmh := float(load_now())
		straining = go
		if go:
			player._play("chay" if kmh >= 11.0 else "chay_cham", 0.25, clampf(kmh / 3.6 / (Player.STRIDE.chay * 0.6 if kmh >= 11.0 else 3.4), 0.6, 1.5))
			_belt += delta * kmh / 3.6
			_spend(delta / float(k.time) * (2.0 + 4.0 * hard))
			phase += delta / float(k.time)
			if phase >= 1.0:
				phase -= 1.0
				_count(hard)
		else:
			phase = 0.0
			player._play("dung", 0.25)
		_pose.t = _belt
		_pose.carry()
	else:
		straining = go
		if go or phase > 0.0: # buông phím giữa chừng thì làm nốt nhịp đang dở
			phase += delta / float(k.time) * (1.12 - 0.25 * hard)
			_spend(delta / float(k.time) * (3.5 + 6.0 * hard))
			if phase >= 1.0:
				phase = 0.0
				_count(hard)
		# gắng nhanh, thả chậm
		var u := phase / 0.42 if phase < 0.42 else 1.0 - (phase - 0.42) / 0.58
		_pose.t = smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0))
	if not go and phase == 0.0:
		_rebuild(STEP)
	panel.follow()


func _spend(n: float) -> void:
	var v: Vitals = main.vitals
	v._rest = 0.0
	v.stamina = maxf(v.stamina - n, 0.0)
	v.drink = maxf(v.drink - n * 0.012, 0.0)
	v.food = maxf(v.food - n * 0.006, 0.0)
	if v.stamina <= 0.0:
		v.winded = true
		main.hud.say("Hết hơi rồi, nghỉ tay một chút cho lại sức", 2.5)


## Đủ một nhịp: cộng cơ. Tạ nhẹ thì lên ít, cơ càng to càng khó lên, một ngày tập quá nhiều một nhóm thì lên chậm.
func _count(hard: float) -> void:
	reps += 1
	var work: Dictionary = QuocGym.KINDS[on.kind].work
	for g: String in work:
		var w := float(work[g])
		var had := float(_gym.get(g, 0.0))
		var tired := clampf(1.0 - (float(_done.get(g, 0.0)) - FRESH) / FRESH, 0.15, 1.0)
		_gym[g] = clampf(had + GAIN * w * hard * tired * pow(1.0 - had, 0.7), 0.0, 1.0)
		_done[g] = float(_done.get(g, 0.0)) + w
	if _keep and reps % 10 == 0:
		_save()


## Dựng lại thân người khi có nhóm cơ đã to thêm quá `most` so với lần dựng trước.
func _rebuild(most: float) -> void:
	var grown := ""
	var top := most
	for g: String in _gym:
		var d := float(_gym[g]) - float(_shown.get(g, 0.0))
		if d > top:
			top = d
			grown = g
	if grown == "":
		return
	_shown = _gym.duplicate()
	var look: Dictionary = player.look.duplicate(true)
	look["gym"] = CharMuscle.clean(_gym)
	player.wear(look)
	if _keep:
		CharStore.save_look(look)
	main.hud.say("%s: %d%%" % [CharMuscle.NAMES[grown] + (" khỏe lên, bụng thon lại" if grown == "tim" else " to lên"), roundi(float(_gym[grown]) * 100.0)], 3.0)


func _save() -> void:
	if not _keep:
		return
	if player.look.get("gym", {}).hash() != CharMuscle.clean(_gym).hash():
		player.look["gym"] = CharMuscle.clean(_gym)
		CharStore.save_look(player.look)
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"day": _day, "paid": _paid, "done": _done, "kg": kg}))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not on.is_empty():
		_save()


func share(g: String) -> float:
	return float(_gym.get(g, 0.0))


## Bảng góc phải: bài tập, mức tạ, số nhịp, các nhóm cơ (nhóm đang tập tô sáng).
class GymPanel:
	extends Control
	var visit: GymVisit
	var _last := []

	func follow() -> void:
		visible = not visit.on.is_empty()
		if not visible:
			return
		var u: float = visit.main.hud._unit
		var area := get_viewport_rect().size
		size = (Vector2(270, 312) * u).round()
		position = (area - size - Vector2(18, 18) * u).round()
		var now := [visit.on.kind, visit.load_now(), visit.reps, int(visit.phase * 40.0), u]
		if now != _last:
			_last = now
			queue_redraw()

	func _draw() -> void:
		var f := get_theme_default_font()
		var u: float = visit.main.hud._unit
		var k: Dictionary = QuocGym.KINDS[visit.on.kind]
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.05, 0.055, 0.075, 0.82)
		box.set_corner_radius_all(int(9 * u))
		box.border_color = Color(QuocGym.HOT, 0.85)
		box.set_border_width_all(int(maxf(1.5 * u, 1.0)))
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var px := func(n: float) -> int: return maxi(roundi(n * u), 7)
		var wide := size.x - 24.0 * u
		draw_string(f, Vector2(12, 25) * u, k.do, HORIZONTAL_ALIGNMENT_LEFT, wide, px.call(17), Color.WHITE)
		var cardio: bool = visit.on.kind == "chay_bo"
		var body: bool = visit.load_now() == 0
		draw_string(f, Vector2(12, 52) * u, "Tay không" if body else "%d %s" % [visit.load_now(), visit.unit()], HORIZONTAL_ALIGNMENT_LEFT, wide, px.call(21), Color("ffcf5a"))
		draw_string(f, Vector2(12, 52) * u, "%d %s" % [visit.reps * 2 if cardio else visit.reps, "giây" if cardio else "lần"], HORIZONTAL_ALIGNMENT_RIGHT, wide, px.call(21), Color.WHITE)
		draw_rect(Rect2(Vector2(12, 60) * u, Vector2(246, 4) * u), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(Vector2(12, 60) * u, Vector2(246 * visit.phase, 4) * u), Color("ffcf5a"))
		var y := 84.0
		for g: String in CharMuscle.NAMES:
			var w := float(k.work.get(g, 0.0))
			var ink := Color.WHITE if w >= 0.35 else Color("d9b9a0") if w > 0.0 else Color("8d939b")
			draw_string(f, Vector2(12, y) * u, CharMuscle.NAMES[g], HORIZONTAL_ALIGNMENT_LEFT, 86 * u, px.call(13), ink)
			draw_rect(Rect2(Vector2(100, y - 9.0) * u, Vector2(116, 8) * u), Color(1, 1, 1, 0.12))
			draw_rect(Rect2(Vector2(100, y - 9.0) * u, Vector2(116.0 * visit.share(g), 8) * u), QuocGym.HOT if w >= 0.35 else Color("a8654f") if w > 0.0 else Color("666c75"))
			draw_string(f, Vector2(220, y) * u, "%d%%" % roundi(visit.share(g) * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 38 * u, px.call(13), ink)
			y += 22.5
