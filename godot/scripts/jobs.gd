class_name Jobs
extends Node3D
## Nghề nghiệp: bằng nghề, ca làm, cuốc xe và đơn hàng, xe riêng, xe thuê. Mọi con số là luật chơi tự đặt, trừ phí thuê xe 300.000 đ và xe máy từ 400.000 đ (chủ dự án chọn).
## Đánh cá, ruộng lúa, cột điện: scripts/job_sites.gd. Ứng dụng "Việc làm" trên điện thoại: scripts/job_app.gd. Câu hỏi thi: scripts/job_quiz.gd.
##
## Cuốc xe, đơn hàng là một Dictionary chỉ có số và chữ, gửi qua mạng được:
##   {id, job, source: "npc" | "player", who, from: [x, z], to: [x, z], from_name, to_name, metres, fee, state}
##   state: "moi" (chờ nhận) -> "don" (đang tới đón, lấy hàng) -> "cho" (đang chở) -> "xong" | "huy"
## Lên server: người chơi khác đặt xe thì server gọi post(order) với source = "player" ở máy các tài xế đang trong ca; cuốc của người chơi được đưa lên trước cuốc NPC.
## Tín hiệu `order_changed` là chỗ gửi trạng thái ngược lại. Tiền, bằng nghề, xe riêng phải do server tự tính lại, không tin máy người chơi.

signal order_changed(order: Dictionary)


const RENT := 300_000 # phí thuê xe điện, taxi điện mỗi ca
const SHIFT := 2880.0 # giây chơi: một ca thuê bằng một ngày trong game (48 phút)
const OFFER_TIME := 30.0 # giây chờ nhận một cuốc
const STOP_NEAR := 13.0 # m: dừng xe trong tầm này thì khách lên, xuống
const HAND := 4.5 # m: với tới quầy lấy đồ, cửa nhà khách
const JUMP := 120.0 # m trong một khung hình: dịch chuyển, hủy cuốc đang làm
## exam: bài thi phải đậu; rent: kiểu xe phải thuê; own: phải có một trong các xe này của riêng mình; open, km: giá mở cửa và mỗi km; near, far: quãng đường chở, m
const JOBS := {
	"danh_ca": {"name": "Đánh cá ở Bến Bèo", "sub": "Câu trên cầu tàu hoặc ra vịnh thả lưới"},
	"trong_lua": {"name": "Trồng lúa ở các xã", "sub": "Cày, cấy, bón phân, gặt rồi bán lúa"},
	"sua_dien": {"name": "Sửa cột điện", "sub": "Cần bằng thợ điện", "exam": "sua_dien", "open": 90000, "km": 25000},
	"xe_dien": {"name": "Lái xe điện du lịch", "sub": "Cần bằng lái, thuê xe", "exam": "xe_dien", "rent": "xe_dien", "open": 22000, "km": 28000, "near": 350.0, "far": 1600.0},
	"taxi_dien": {"name": "Lái taxi điện", "sub": "Cần bằng lái, thuê xe", "exam": "taxi", "rent": "oto_taxi", "open": 25000, "km": 18000, "near": 600.0, "far": 4200.0},
	"xe_om": {"name": "Chạy xe ôm", "sub": "Cần bằng lái, có xe máy riêng", "exam": "xe_om", "own": ["xe_so", "xe_tay_ga", "xe_ga_co", "xe_cao_cao", "xe_con_tay", "xe_ga_lon"], "open": 15000, "km": 13000, "near": 500.0, "far": 3500.0},
	"taxi_xang": {"name": "Lái taxi xe xăng", "sub": "Cần bằng lái, có ô tô riêng", "exam": "taxi", "own": ["oto_nho", "oto_bon_cua", "oto_gam_cao", "oto_ban_tai", "xe_16_cho"], "open": 28000, "km": 20000, "near": 600.0, "far": 4200.0},
	"giao_do_an": {"name": "Giao đồ ăn", "sub": "Lấy món ở quán, giao tận nhà dân", "open": 14000, "km": 11000, "near": 250.0, "far": 2200.0},
}
const RIDES := ["xe_dien", "taxi_dien", "xe_om", "taxi_xang"]
## Giá xe: kiểu -> [giá, màu]. Người mới có 5,5 triệu và nhận 500.000 đ mỗi ngày: mua ngay được xe máy, ô tô thì phải đi làm vài buổi.
const SHOP := {
	"xe_so": [400_000, "#b3161b"], "xe_tay_ga": [650_000, "#e8e8e4"], "xe_ga_co": [900_000, "#7fb8c9"], "xe_cao_cao": [1_500_000, "#2f6fb0"], "xe_con_tay": [2_000_000, "#1d1f22"], "xe_ga_lon": [3_500_000, "#9aa0a5"],
	"oto_nho": [6_000_000, "#b3161b"], "oto_bon_cua": [9_000_000, "#e8e8e4"], "oto_ban_tai": [12_000_000, "#2f6fb0"], "oto_gam_cao": [14_000_000, "#1d1f22"], "xe_16_cho": [18_000_000, "#e8e8e4"],
}
const MOST_OWNED := 8
const GUESTS := {"nam_tre": ["Anh Tuấn", "Anh Minh", "Anh Đức", "Anh Hải"], "nu_tre": ["Chị Lan", "Chị Thảo", "Chị Ngọc", "Chị Hương"], "nam_so_mi": ["Anh Nam", "Chú Hùng", "Anh Long"], "nu_vay": ["Chị Mai", "Chị Vân", "Chị Linh"], "co_cho": ["Cô Bảy", "Bác Hoa", "Cô Liên"]}
const DISHES := ["bún tôm", "bánh đa cua", "cơm rang", "phở bò", "nem cua bể", "bún cá", "mực chiên", "cơm sườn", "bánh mì cay", "lẩu hải sản"]

var main: Node
var player: Player
var sites: JobSites
var app: JobApp
var keep := true
var path := _save_path()
var joined := {} # nghề đã đăng ký ở Trung tâm nghề nghiệp -> true
var centre: JobCentre
var licences := {} # bài thi đã đậu -> true
var owned: Array = [] # {kind, colour, at: [x, y, z, góc], fuel, node: Vehicle}
var rents := {} # nghề -> {left: giây còn lại, node: Vehicle}
var done := {} # nghề -> [số lần làm xong, tiền đã kiếm]
var duty := "" # nghề đang trong ca nhận cuốc
var offers: Array[Dictionary] = []
var order := {} # cuốc đang làm
var _gap := 6.0 # giây tới lúc có khách mới
var _count := 0
var _person: Brawler # khách đang đứng chờ hoặc vừa xuống xe
var _seated := false
var _car: Vehicle # xe khách đang ngồi
var _off := false # đang cho khách xuống
var _bumps := 0
var _hits := 0
var _time := 0.0
var _was := Vector3.INF
var _save_in := 20.0
var _roads := PackedVector2Array()
var _houses: Array = []
var _leaving: Array = [] # khách đã xuống xe: [người, giây còn lại]


func setup(root: Node, keep_: bool) -> void:
	main = root
	player = root.player
	keep = keep_
	sites = JobSites.new()
	sites.name = "JobSites"
	sites.jobs = self
	add_child(sites)
	sites.setup(root)
	centre = JobCentre.new()
	centre.name = "TrungTamNghe"
	centre.jobs = self
	add_child(centre)
	centre.setup(sites)
	app = JobApp.new()
	app.jobs = self
	app.phone = root.phone
	if keep and FileAccess.file_exists(path):
		unpack(JSON.parse_string(FileAccess.get_file_as_string(path)))


func _exit_tree() -> void:
	save()


# ---------- lưu ----------
func pack() -> Dictionary:
	var cars := []
	for c: Dictionary in owned:
		cars.append(_row_of(c))
	var hired := {}
	for j: String in rents:
		hired[j] = _row_of(rents[j])
		hired[j]["left"] = rents[j].left
	return {"v": 1, "joined": joined.keys(), "licences": licences.keys(), "owned": cars, "rents": hired, "done": done, "sites": sites.pack()}


func _row_of(c: Dictionary) -> Dictionary:
	var v: Vehicle = c.node
	var p := v.global_position
	return {"kind": v.kind, "colour": c.colour, "at": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(v.global_rotation.y, 0.001)], "fuel": snappedf(v.fuel, 0.1)}


func unpack(d: Variant) -> void:
	if not d is Dictionary:
		return
	for id: Variant in d.get("joined", []) if d.get("joined") is Array else []:
		if JOBS.has(id):
			joined[id] = true
	for id: Variant in d.get("licences", []) if d.get("licences") is Array else []:
		if JobQuiz.SETS.has(id):
			licences[id] = true
	for c: Variant in d.get("owned", []) if d.get("owned") is Array else []:
		if owned.size() < MOST_OWNED and _good(c) and SHOP.has(c.kind):
			owned.append(_respawn(c))
	var hired: Variant = d.get("rents")
	if hired is Dictionary:
		for j: Variant in hired:
			if JOBS.has(j) and JOBS[j].has("rent") and _good(hired[j]) and hired[j].kind == JOBS[j].rent and float(hired[j].get("left", 0.0)) > 0.0:
				rents[j] = _respawn(hired[j])
				rents[j]["left"] = minf(float(hired[j].left), SHIFT)
	var sums: Variant = d.get("done")
	if sums is Dictionary:
		for j: Variant in sums:
			if JOBS.has(j) and sums[j] is Array and sums[j].size() == 2:
				done[j] = [int(sums[j][0]), int(sums[j][1])]
	sites.unpack(d.get("sites"))


static func _good(c: Variant) -> bool:
	return c is Dictionary and Vehicle.KINDS.has(c.get("kind")) and c.get("at") is Array and c.at.size() == 4 and c.at.all(func(n: Variant) -> bool: return Wallet._num(n))


func _respawn(c: Dictionary) -> Dictionary:
	var at := Transform3D(Basis(Vector3.UP, float(c.at[3])), Vector3(c.at[0], float(c.at[1]) + 0.2, c.at[2]))
	var v: Vehicle = main.fleet.put(c.kind, _hue(c.get("colour", "")), at)
	v.fuel = clampf(float(c.get("fuel", 80.0)), 0.0, 100.0)
	return {"kind": c.kind, "colour": str(c.get("colour", "")), "node": v}


static func _hue(text: String) -> Variant:
	return Color(text) if text.begins_with("#") else text


func save() -> void:
	_save_in = 20.0
	if not keep:
		return
	var f := FileAccess.open(path + ".moi", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(pack()))
		f.close()
		DirAccess.rename_absolute(path + ".moi", path)


# ---------- bằng nghề, xe ----------
## "" nếu làm được nghề này ngay, không thì là điều còn thiếu.
func missing(job: String) -> String:
	var j: Dictionary = JOBS[job]
	if not joined.has(job):
		return "Chưa đăng ký ở " + JobCentre.NAME
	if j.has("exam") and not licences.has(j.exam):
		return "Chưa có bằng, hãy thi 10 câu hỏi"
	if j.has("rent") and not rents.has(job):
		return "Chưa thuê xe (%s mỗi ca)" % Wallet.vnd(RENT)
	if j.has("own") and not owned.any(func(c: Dictionary) -> bool: return c.kind in j.own):
		return "Chưa có %s riêng" % ("xe máy" if job == "xe_om" else "ô tô")
	return ""


## Tệp lưu riêng từng tài khoản khi có scripts/account/account.gd (PR 39); chưa có thì lưu chung như cũ.
static func _save_path() -> String:
	var account := "res://scripts/account/account.gd"
	return load(account).path("nghe.json") if ResourceLoader.exists(account) else "user://nghe.json"


func join(job: String) -> void:
	joined[job] = true
	save()


func pass_exam(id: String) -> void:
	licences[id] = true
	save()


func buy(kind: String) -> bool:
	if owned.size() >= MOST_OWNED:
		main.hud.say("Bạn đã có %d xe, không mua thêm được" % MOST_OWNED, 3.0)
		return false
	var at := _free_kerb(kind)
	if at == Transform3D.IDENTITY or not Wallet.me.pay(SHOP[kind][0], "Mua " + str(Vehicle.KINDS[kind].name)):
		return false
	owned.append({"kind": kind, "colour": SHOP[kind][1], "node": _fresh(kind, SHOP[kind][1], at)})
	save()
	return true


func rent(job: String) -> bool:
	if rents.has(job):
		return false
	var kind: String = JOBS[job].rent
	var at := _free_kerb(kind)
	if at == Transform3D.IDENTITY or not Wallet.me.pay(RENT, "Thuê " + str(Vehicle.KINDS[kind].name)):
		return false
	var colour := "xanh" if kind == "xe_dien" else "#1fa9a0"
	rents[job] = {"kind": kind, "colour": colour, "node": _fresh(kind, colour, at), "left": SHIFT}
	save()
	return true


func _sample(kind: String) -> Vehicle:
	for c: Vehicle in main.fleet.cars:
		if c.kind == kind:
			return c
	return main.fleet.cars[0]


func _free_kerb(kind: String) -> Transform3D:
	var at: Transform3D = main.phone._kerb(_sample(kind), player.global_position)
	if at == Transform3D.IDENTITY:
		main.hud.say("Quanh đây không có chỗ giao xe. Ra gần đường rồi thử lại nhé.", 4.0)
	return at


func _fresh(kind: String, colour: String, at: Transform3D) -> Vehicle:
	var v: Vehicle = main.fleet.put(kind, _hue(colour), at)
	v.fuel = 100.0
	v.settle()
	return v


## Gọi xe riêng, xe thuê tới mặt đường gần chỗ đứng.
func bring(c: Dictionary) -> void:
	var v: Vehicle = c.node
	if v.rider != null:
		return
	var at: Transform3D = main.phone._kerb(v, player.global_position)
	if at == Transform3D.IDENTITY:
		main.hud.say("Quanh đây không có đường cho xe vào. Ra gần đường rồi gọi lại nhé.", 4.0)
		return
	v.home = at
	v.go_home()
	v.settle()
	main.hud.say("Xe của bạn đã tới, cách %d m" % roundi(v.global_position.distance_to(player.global_position)), 4.0)
	main.phone.put_away()


## Xe đang lái có đúng xe của nghề này không; "" là đúng.
func wrong_car(job: String) -> String:
	var v: Vehicle = main.fleet.riding()
	var j: Dictionary = JOBS[job]
	if j.has("rent"):
		return "" if v != null and rents.has(job) and rents[job].node == v else "Hãy lái chiếc xe bạn đã thuê"
	return "" if v != null and v.kind in j.own and owned.any(func(c: Dictionary) -> bool: return c.node == v) else "Hãy lái xe riêng của bạn"


# ---------- ca làm, cuốc ----------
func start(job: String) -> bool:
	var why := missing(job)
	if why != "":
		main.hud.say(why, 3.0)
		return false
	stop()
	duty = job
	_gap = 3.0
	main.hud.say("Bắt đầu ca: %s. Đợi khách gọi nhé" % JOBS[job].name, 4.0)
	return true


func stop() -> void:
	if not order.is_empty():
		cancel("Bạn đã nghỉ ca, khách tìm người khác")
	duty = ""
	offers.clear()


## Nhận một yêu cầu vào danh sách chờ. Cuốc của người chơi thật được xếp trước.
func post(o: Dictionary) -> void:
	o["state"] = "moi"
	o["left"] = OFFER_TIME
	if o.get("source", "npc") == "player":
		offers.push_front(o)
	else:
		offers.append(o)
	Sounds.play("ui_re", "GiaoDien", 0.8)
	order_changed.emit(o)


func describe(o: Dictionary) -> String:
	match str(o.job):
		"sua_dien":
			return "Cột điện hỏng %s, công %s" % [o.to_name, Wallet.vnd(o.fee)]
		"giao_do_an":
			return "%s đặt %s ở %s, giao %s, công %s" % [o.who, o.dish, o.from_name, Guide.metres(o.metres), Wallet.vnd(o.fee)]
	return "%s đặt xe %s, tới %s (%s), %s" % [o.who, o.from_name, o.to_name, Guide.metres(o.metres), Wallet.vnd(o.fee)]


func accept(i := 0) -> bool:
	if not order.is_empty() or i >= offers.size():
		return false
	order = offers[i]
	offers.clear()
	order.state = "cho" if order.job == "sua_dien" else "don"
	_time = 0.0
	_hits = 0
	_seated = false
	_off = false
	_lead()
	if order.job == "sua_dien":
		sites.break_pole(order.pole)
	Sounds.play("ui_xong", "GiaoDien", 0.8)
	order_changed.emit(order)
	return true


func _lead() -> void:
	var to: Array = order.from if order.state == "don" else order.to
	var what: String = order.from_name if order.state == "don" else order.to_name
	if order.state == "don" and order.job != "giao_do_an":
		what = "chỗ đón " + str(order.who)
	elif order.job == "giao_do_an" and order.state == "cho":
		what = "nhà " + str(order.who)
	main.guide.set_goal(Vector2(to[0], to[1]), what, main._stand_point(), main._on_boat(), main._free_boats())


func cancel(why: String) -> void:
	if order.is_empty():
		return
	var o := order
	o.state = "huy"
	_drop_person()
	if o.job == "sua_dien":
		sites.break_pole(-1)
	order = {}
	_gap = 8.0
	main.guide.clear()
	main.hud.say(why, 4.0)
	order_changed.emit(o)


func _finish() -> void:
	var o := order
	var tip := 0
	var fee: int = o.fee
	var note := ""
	if o.job == "giao_do_an":
		if _time <= float(o.limit):
			tip = roundi(fee * 0.2 / 1000.0) * 1000
			note = ", giao nhanh được thưởng %s" % Wallet.vnd(tip) if tip > 0 else ""
		else:
			note = ", giao trễ nên không có thưởng"
	elif o.job in RIDES:
		if _hits == 0:
			tip = roundi(fee * randf_range(0.0, 0.25) / 1000.0) * 1000
			note = ", khách thưởng thêm %s" % Wallet.vnd(tip) if tip > 0 else ""
		else:
			fee = roundi(fee * maxf(1.0 - 0.1 * _hits, 0.5) / 1000.0) * 1000
			note = ", bị trừ vì va quẹt %d lần" % _hits
	o.state = "xong"
	o["paid"] = fee + tip
	pay(o.job, fee + tip)
	order = {}
	_gap = randf_range(5.0, 12.0)
	main.guide.clear()
	main.hud.say("Xong việc: nhận %s%s" % [Wallet.vnd(fee + tip), note], 6.0)
	order_changed.emit(o)


## Trả công và ghi sổ nghề.
func pay(job: String, sum: int) -> void:
	Wallet.me.earn(sum, JOBS[job].name)
	var d: Array = done.get(job, [0, 0])
	done[job] = [d[0] + 1, d[1] + sum]
	Sounds.play("may_dem_tien", "HanhDong", 0.5)
	save()


# ---------- khách NPC ----------
func _flat() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z)


func _make_roads() -> void:
	var nav: Navigator = main.guide.nav
	var lanes := {}
	for id in nav._lanes:
		lanes[id] = true
	for id in nav.astar.get_point_ids():
		if not lanes.has(id) and not nav.astar.get_point_connections(id).is_empty():
			_roads.append(nav.astar.get_point_position(id))


func _make_houses() -> void:
	var seen := {}
	for list: Array in main._house_cells.values():
		for poly: PackedVector2Array in list:
			if not seen.has(poly[0]):
				seen[poly[0]] = true
				_houses.append(poly)


func _far_ok(a: Vector2, b: Vector2, near: float, far: float) -> float:
	var d := a.distance_to(b)
	if d < near * 0.7 or d > far:
		return 0.0
	var way: Dictionary = main.guide.nav.by_land(a, b)
	if way.is_empty():
		return 0.0
	var pts: PackedVector2Array = way.points
	var sum := 0.0
	for i in pts.size() - 1:
		sum += pts[i].distance_to(pts[i + 1])
	return sum if sum >= near and sum <= far * 1.8 else 0.0


## Lề đường gần điểm p của mạng đường: chỗ khách đứng.
func _kerb(p: Vector2) -> Vector2:
	for off: float in [3.0, 4.0, 5.0]:
		for k in 8:
			var q := p + Vector2.from_angle(TAU * k / 8.0) * off
			var d: float = main._road_dist(q)
			if d > 0.3 and d < 90.0:
				return q
	return p + Vector2(3.2, 0)


func name_of(p: Vector2) -> String:
	var best := ""
	var far := INF
	for l: Dictionary in main.locations:
		var d := p.distance_to(Vector2(l.game[0], -float(l.game[1])))
		if d < far:
			far = d
			best = l.name
	return ("gần " if far < 400.0 else "phía ") + best.get_slice(" (", 0)


func _near_roads(at: Vector2, lo: float, hi: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in _roads:
		var d := p.distance_squared_to(at)
		if d >= lo * lo and d <= hi * hi:
			out.append(p)
	return out


func _guest() -> Array:
	var kind: String = GUESTS.keys().pick_random()
	return [kind, (GUESTS[kind] as Array).pick_random()]


func _new(job: String, metres: float) -> Dictionary:
	_count += 1
	var g := _guest()
	return {"id": "npc-%d" % _count, "job": job, "source": "npc", "who": g[1], "look": g[0], "metres": roundf(metres), "fee": roundi((JOBS[job].open + JOBS[job].km * metres / 1000.0) / 1000.0) * 1000}


## Tạo một cuốc NPC cho nghề đang làm; {} nếu chưa tìm được đường hợp.
func invent(job: String) -> Dictionary:
	if _roads.is_empty():
		_make_roads()
	var me := _flat()
	var j: Dictionary = JOBS[job]
	if job == "sua_dien":
		var i := sites.pick_pole(me)
		var at: Vector3 = JobSites.POLES[i][0]
		var o := _new(job, minf(me.distance_to(Vector2(at.x, at.z)), 8000.0))
		o.merge({"pole": i, "from": [at.x, at.z], "to": [at.x, at.z], "from_name": "", "to_name": name_of(Vector2(at.x, at.z))})
		return o
	if job == "giao_do_an":
		return _food(me)
	var starts := _near_roads(me, 40.0, 500.0)
	if starts.is_empty():
		starts = _near_roads(me, 0.0, 1500.0)
	if starts.is_empty():
		return {}
	for i in 5:
		var a := starts[randi() % starts.size()]
		var ends := _near_roads(a, float(j.near) * 0.7, j.far)
		if ends.is_empty():
			continue
		var b := ends[randi() % ends.size()]
		var metres := _far_ok(a, b, j.near, j.far)
		if metres > 0.0:
			a = _kerb(a)
			b = _kerb(b)
			var o := _new(job, metres)
			o.merge({"from": [a.x, a.y], "to": [b.x, b.y], "from_name": name_of(a), "to_name": name_of(b)})
			return o
	return {}


## Các quán bán món giao tận nhà: quầy, quán đã có trên bản đồ.
func kitchens() -> Array:
	var out := []
	for s: Dictionary in BagWorld.STANDS + main.bag_world.counters:
		if (s.items as Array).any(func(i: String) -> bool: return i in ["banh_mi_cay", "khoai_lang", "dua", "sua", "cam"]) and not s.id in ["xang25", "xang69", "benh_vien", "dao_khi"]:
			out.append([s.name, s.at])
	for l: Dictionary in main.locations:
		if l.get("id", "") == "small-man-bar":
			out.append([str(l.name).get_slice(" (", 0), Vector3(l.game[0], main.terrain.surface_at(l.game[0], -float(l.game[1])), -float(l.game[1]))])
	return out


func _food(me: Vector2) -> Dictionary:
	if _houses.is_empty():
		_make_houses()
	var shops := kitchens()
	shops.sort_custom(func(a: Array, b: Array) -> bool: return Vector2(a[1].x, a[1].z).distance_to(me) < Vector2(b[1].x, b[1].z).distance_to(me))
	var shop: Array = shops.slice(0, 6).pick_random() # một trong sáu quán gần nhất
	var from := Vector2(shop[1].x, shop[1].z)
	var nav: Navigator = main.guide.nav
	for i in 60:
		var poly: PackedVector2Array = _houses[randi() % _houses.size()]
		if poly[0].distance_to(from) > float(JOBS.giao_do_an.far) or poly[0].distance_to(from) < 150.0:
			continue
		var door := _door(poly, nav)
		if door == Vector2.INF:
			continue
		var metres := _far_ok(from, door, JOBS.giao_do_an.near, JOBS.giao_do_an.far)
		if metres > 0.0:
			var o := _new("giao_do_an", metres)
			o.merge({"from": [from.x, from.y], "to": [door.x, door.y], "from_name": shop[0], "to_name": name_of(door), "dish": DISHES.pick_random(), "limit": 100.0 + (metres + me.distance_to(from) * 1.3) / 5.5})
			return o
	return {}


## Chỗ đứng trước cửa: điểm trên tường gần đường nhất, lùi ra 1,3 m. INF nếu nhà ở xa đường hoặc đất dốc.
func _door(poly: PackedVector2Array, nav: Navigator) -> Vector2:
	var area := 0.0
	var mid := Vector2.ZERO
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()]) * 0.5
		mid += poly[i] / poly.size()
	if absf(area) < 28.0 or absf(area) > 420.0:
		return Vector2.INF
	var road := nav.astar.get_point_position(nav.astar.get_closest_point(mid))
	var wall := Vector2.INF
	for i in poly.size():
		var q := Geometry2D.get_closest_point_to_segment(road, poly[i], poly[(i + 1) % poly.size()])
		if q.distance_to(road) < wall.distance_to(road):
			wall = q
	var gap := wall.distance_to(road)
	if gap > 22.0 or gap < 3.0:
		return Vector2.INF
	var at := wall.move_toward(road, 1.3)
	var t: IslandTerrain = main.terrain
	if main._road_dist(at) == INF or absf(t.surface_at(at.x, at.y) - t.surface_at(road.x, road.y)) > 1.5 or t.surface_at(at.x, at.y) < 0.6:
		return Vector2.INF
	return at


# ---------- người khách ----------
func _spawn_person(at: Vector2) -> void:
	if _person != null or main.traffic == null or main.traffic.crowd == null:
		return
	var b := Brawler.new()
	b.setup(main.traffic.crowd, {"kind": order.look, "scale": 1.0, "color": Crowd.SHIRTS.pick_random(), "yaw": 0.0}, player)
	add_child(b)
	b.set_physics_process(false) # chỉ mượn hình người, không đánh nhau
	b.global_position = ground(at)
	_person = b


func ground(at: Vector2) -> Vector3:
	var y: float = main.terrain.surface_at(at.x, at.y)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 2.2, at.y), Vector3(at.x, y - 2.0, at.y)))
	return hit.position if not hit.is_empty() else Vector3(at.x, y, at.y)


func _drop_person() -> void:
	if is_instance_valid(_person):
		if _seated and is_instance_valid(_car):
			_seated = false
			_car.unseat_npc(_person)
		_leaving.append([_person, 6.0, Vector2(_person.global_position.x, _person.global_position.z)])
	_person = null
	_seated = false


func _look_at(b: Node3D, to: Vector3) -> void:
	var d := to - b.global_position
	if Vector2(d.x, d.z).length() > 0.3:
		(b as Brawler)._body.global_rotation.y = lerp_angle((b as Brawler)._body.global_rotation.y, atan2(-d.x, -d.z), 0.2)


func _ride_step(delta: float) -> void:
	var v: Vehicle = main.fleet.riding()
	var to: Array = order.from if order.state == "don" else order.to
	var goal := Vector2(to[0], to[1])
	var far := _flat().distance_to(goal)
	if order.state == "don":
		if _person == null and far < 140.0:
			_spawn_person(goal)
		if _seated: # đang bước lên xe
			if _car.npc_seated(_person):
				order.state = "cho"
				_bumps = _car.bumps
				_hits = 0
				main.hud.say("%s đã lên xe. Chở tới %s" % [order.who, order.to_name], 4.0)
				_lead()
				order_changed.emit(order)
			return
		if _person == null:
			return
		_look_at(_person, player.global_position)
		if v == null or v.state != Vehicle.DRIVING or wrong_car(order.job) != "" or absf(v.speed) > 0.6 or far > STOP_NEAR:
			return
		if v.free_seats() > 0 and v.seat_npc(_person):
			_seated = true
			_car = v
			if not v.guest_left.is_connected(_guest_left):
				v.guest_left.connect(_guest_left)
		return
	# đang chở
	if _car.ruined() or _car.sunk:
		cancel("Xe hỏng rồi, khách đi xe khác")
		return
	if v != _car:
		_time += delta
		if _time > 90.0:
			cancel("%s chờ lâu quá nên đi xe khác" % order.who)
		return
	_time = 0.0
	if _off:
		return
	if v.bumps > _bumps:
		_hits += 1
	_bumps = v.bumps
	if far < STOP_NEAR and absf(v.speed) < 0.6 and v.state == Vehicle.DRIVING:
		_off = true
		v.let_off(_person)


## Khách vừa rời ghế: tới nơi thì trả tiền, không thì là văng khỏi xe.
func _guest_left(body: Node3D) -> void:
	if body != _person or order.is_empty() or not _seated:
		return
	_seated = false
	if _off:
		_leaving.append([_person, 9.0, Vector2(order.to[0], order.to[1])])
		_person = null
		_finish()
	else:
		cancel("Khách không ngồi trên xe nữa, cuốc bị hủy")


# ---------- mỗi khung hình ----------
func _process(delta: float) -> void:
	_save_in -= delta
	if _save_in < 0.0:
		save()
	for l: Array in _leaving.duplicate(): # khách xuống xe đi vào lề rồi biến mất
		l[1] -= delta
		var b: Brawler = l[0]
		b.set_physics_process(false)
		var d: float = Vector2(b.global_position.x, b.global_position.z).distance_to(l[2])
		b._play("di" if d > 0.6 else "dung")
		if d > 0.6:
			var p := b.global_position.move_toward(Vector3(l[2].x, b.global_position.y, l[2].y), delta * 1.5)
			_look_at(b, Vector3(l[2].x, 0, l[2].y))
			p.y = ground(Vector2(p.x, p.z)).y
			b.global_position = p
		if l[1] < 0.0:
			b.queue_free()
			_leaving.erase(l)
	for j: String in rents.keys():
		rents[j].left -= delta
		if rents[j].left <= 0.0 and order.is_empty() and (rents[j].node as Vehicle).rider == null:
			var v: Vehicle = rents[j].node
			main.fleet.cars.erase(v)
			v.queue_free()
			rents.erase(j)
			if duty == j:
				stop()
			main.hud.say("Hết ca thuê xe, xe đã được trả. Thuê lại trong ứng dụng Việc làm", 6.0)
			save()
	var at := player.global_position
	var jumped := _was != Vector3.INF and at.distance_to(_was) > JUMP
	_was = at
	if duty == "" or not main.walking:
		return
	if jumped and not order.is_empty():
		cancel("Bạn đi tắt tới chỗ khác nên cuốc bị hủy")
		return
	if order.is_empty():
		for i in range(offers.size() - 1, -1, -1):
			offers[i].left -= delta
			if offers[i].left <= 0.0:
				offers.remove_at(i)
				_gap = randf_range(4.0, 9.0)
		if offers.is_empty():
			_gap -= delta
			if _gap <= 0.0:
				_gap = 2.0
				var o := invent(duty)
				if not o.is_empty():
					post(o)
		return
	if order.job in RIDES:
		_ride_step(delta)
	elif order.job == "giao_do_an":
		_time += delta
		if order.state == "cho":
			var goal := Vector2(order.to[0], order.to[1])
			if _person == null and _flat().distance_to(goal) < 80.0:
				_spawn_person(goal)
			elif _person != null:
				_look_at(_person, at)


# ---------- phím, lời nhắc ----------
func _on_foot() -> bool:
	return main.walking and player.riding == null and not player.swimming and not player.fallen()


## Việc làm được ngay bằng phím nhặt đồ trong đơn giao đồ ăn.
func _handover() -> String:
	if order.is_empty() or order.job != "giao_do_an" or not _on_foot():
		return ""
	var to: Array = order.from if order.state == "don" else order.to
	if _flat().distance_to(Vector2(to[0], to[1])) > HAND:
		return ""
	return "lấy %s ở %s" % [order.dish, order.from_name] if order.state == "don" else "đưa %s cho %s" % [order.dish, order.who]


func prompt() -> String:
	var out := ""
	var hand := _handover()
	if hand != "":
		out = "%s: %s" % [Keys.text("nhat_do"), hand]
	elif centre.prompt() != "":
		out = centre.prompt()
	else:
		out = sites.prompt()
	var head := line()
	return head if out == "" else out if head == "" else head + "\n" + out


## Dòng trạng thái của ca làm.
func line() -> String:
	if duty == "":
		return ""
	if order.is_empty():
		return "" if offers.is_empty() else "%s\n%s: nhận (còn %d giây)" % [describe(offers[0]), Keys.text("nhan_viec"), ceili(offers[0].left)]
	if order.job in RIDES:
		if main.fleet.riding() == null or wrong_car(order.job) != "":
			return wrong_car(order.job)
		return "Tới đón %s, dừng xe cạnh khách" % order.who if order.state == "don" else "Chở %s tới %s" % [order.who, order.to_name]
	if order.job == "giao_do_an":
		var left := float(order.limit) - _time
		return ("Tới %s lấy món" % order.from_name if order.state == "don" else "Giao %s tới nhà %s" % [order.dish, order.who]) + (", còn %d:%02d" % [int(left) / 60, int(left) % 60] if left > 0.0 else ", đã trễ giờ")
	return "Tới sửa cột điện %s" % order.to_name


func take(event: InputEvent) -> bool:
	if not main.walking:
		return false
	if event.is_action_pressed("nhan_viec") and not offers.is_empty() and order.is_empty():
		return accept()
	if not event.is_action_pressed("nhat_do"):
		return false
	if _handover() != "":
		if order.state == "don":
			order.state = "cho"
			Sounds.play("ui_xong", "GiaoDien", 0.7)
			_lead()
			order_changed.emit(order)
		else:
			if _person != null:
				_leaving.append([_person, 3.0, Vector2(_person.global_position.x, _person.global_position.z)])
				_person = null
			_finish()
		return true
	return centre.take() or sites.take()
