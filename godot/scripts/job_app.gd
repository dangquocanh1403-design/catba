class_name JobApp
extends RefCounted
## Ứng dụng "Việc làm" trên điện thoại: xem nghề, thi lấy bằng, thuê và mua xe, vào ca, nhận hoặc bỏ cuốc.

var jobs: Jobs
var phone: Phone
var _quiz: Array = []
var _exam := ""
var _job := ""
var _at := 0
var _right := 0
var _missed: Array = []
var _told := "" # kết quả câu vừa trả lời


## Dựng trang đầu; phone.gd gọi khi mở ứng dụng.
func home() -> void:
	if not jobs.order.is_empty():
		phone._say(jobs.describe(jobs.order), 13, Phone.TEAL)
		phone._row("Chỉ đường lại", "", func() -> void:
			jobs._lead()
			_open(), Color("2f6fc4"))
		phone._row("Bỏ cuốc này", "", func() -> void:
			jobs.cancel("Bạn đã bỏ cuốc")
			_open(), Phone.RED)
	elif jobs.duty != "":
		phone._say("Đang trong ca: %s" % Jobs.JOBS[jobs.duty].name, 13, Phone.TEAL)
		for i in jobs.offers.size():
			_wide(("Người chơi: " if jobs.offers[i].get("source") == "player" else "") + jobs.describe(jobs.offers[i]), _take.bind(jobs.offers[i]), Phone.GREEN)
		if jobs.offers.is_empty():
			phone._say("Chưa có khách. Có khách là điện thoại reo, bấm %s để nhận." % Keys.text("nhan_viec"))
	if jobs.duty != "":
		phone._row("Nghỉ ca", "", func() -> void:
			jobs.stop()
			_open(), Color("7d879b"))
	if jobs.centre.near():
		phone._say("%s: chọn nghề để đăng ký, thi lấy bằng" % JobCentre.NAME, 13, Phone.TEAL)
	elif jobs.joined.is_empty():
		phone._say("Muốn làm nghề nào thì tới %s đăng ký trước." % JobCentre.NAME, 13, Phone.TEAL)
		_way("Chỉ đường tới trung tâm", "trung-tam-nghe", "Đối diện cổng Sun Cát Bà")
	for j: String in Jobs.JOBS:
		phone._row(Jobs.JOBS[j].name, "Đã đăng ký" if jobs.joined.has(j) and not Jobs.JOBS[j].has("exam") else Jobs.JOBS[j].sub, _detail.bind(j))
	phone._row("Mua xe", "Xe máy từ %s" % Wallet.vnd(400_000), _shop, Color("0f7a5a"))
	if not jobs.owned.is_empty() or not jobs.rents.is_empty():
		phone._row("Xe của tôi", "%d xe riêng, %d xe thuê" % [jobs.owned.size(), jobs.rents.size()], _garage, Color("0f7a5a"))


func _open() -> void:
	phone._show("viec_lam")


func _take(o: Dictionary) -> void:
	var i := jobs.offers.find(o)
	if i < 0 or not jobs.accept(i):
		jobs.main.hud.say("Khách đã đi xe khác", 2.0)
	_open()


func _page(back: Callable) -> void:
	_open()
	for n in phone._list.get_children():
		n.queue_free()
	phone._items.resize(1)
	phone._back = back


## Nút có chữ dài, tự xuống dòng.
func _wide(text: String, act: Callable, fill := Color(1, 1, 1, 0.09)) -> Button:
	var b := phone._button(phone._list, fill, 12, act)
	var l := phone._label(b, text, 13, Color.WHITE, Vector2(12, 8))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size.x = 212.0 * phone._u
	var px := roundi(13.0 * phone._u)
	b.custom_minimum_size.y = l.get_theme_font("font").get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, px).y + 18.0 * phone._u
	return b


func _detail(j: String) -> void:
	_page(_open)
	var d: Dictionary = Jobs.JOBS[j]
	phone._say(d.name, 18, Color.WHITE)
	var sum: Array = jobs.done.get(j, [0, 0])
	if sum[0] > 0:
		phone._say("Đã làm %d lần, kiếm được %s" % [sum[0], Wallet.vnd(sum[1])], 12.5, Phone.TEAL)
	if not jobs.joined.has(j):
		if jobs.centre.near():
			phone._row("Đăng ký nghề này", "Miễn phí", func() -> void:
				jobs.join(j)
				phone._beep("ui_xong")
				_detail(j), Phone.GREEN)
		else:
			phone._say("Chưa đăng ký. Tới %s gặp nhân viên ở quầy để đăng ký." % JobCentre.NAME, 13, Color("ffcf7a"))
			_way("Chỉ đường tới trung tâm", "trung-tam-nghe", "Đối diện cổng Sun Cát Bà")
	match j:
		"danh_ca":
			phone._say("Trên cầu tàu: đứng ở mép cầu, bấm %s quăng câu, cá cắn thì bấm %s ngay.\nNgoài vịnh: lái thuyền ra xa bến, dừng lại, thả lưới, đợi 1 phút rồi kéo.\nĐem giỏ cá tới điểm thu mua để bán." % [Keys.text("nhat_do"), Keys.text("nhat_do")])
			phone._say("Giỏ cá: %.1f kg, %s" % [jobs.sites.weight(), Wallet.vnd(jobs.sites.worth())], 13, Color.WHITE)
			_way("Chỗ câu cá", "ben-cau-ca")
			_way("Điểm thu mua", "thu-mua-ca")
			return
		"trong_lua":
			phone._say("Mỗi ruộng có 6 thửa. Đứng trong thửa bấm %s: cày, cấy, bón phân; %d phút sau lúa chín thì gặt, thương lái mua ngay tại ruộng." % [Keys.text("nhat_do"), int(JobSites.GROW / 60.0)])
			for i in 5:
				var n := [0, 0, 0]
				for k in JobSites.FIELDS.size():
					if JobSites.FIELDS[k][0] == JobSites.FIELDS[i][0]:
						n[0] += 1
						for s: Array in jobs.sites.plots[k]:
							n[1 if s[1] >= JobSites.GROW else 2] += 1 if s[0] >= 2 else 0
				_way("Xã %s, %d ruộng" % [JobSites.FIELDS[i][0], n[0]], "ruong-%d" % i, "%d thửa chín, %d thửa đang lớn" % [n[1], n[2]])
			return
	if d.has("exam"):
		if jobs.licences.has(d.exam):
			phone._say("Đã có bằng %s" % str(JobQuiz.SETS[d.exam][0]).to_lower(), 13, Color("8df0a4"))
		elif not jobs.centre.near():
			phone._say("Thi lấy bằng 10 câu hỏi tại %s." % JobCentre.NAME)
		elif jobs.joined.has(j):
			phone._row("Thi lấy bằng", "10 câu, đúng %d câu là đậu, miễn phí" % JobQuiz.PASS, _start_exam.bind(j), Color("c07f22"))
	if d.has("rent"):
		if jobs.rents.has(j):
			phone._say("Xe thuê còn %d phút" % ceili(jobs.rents[j].left / 60.0), 13, Color("8df0a4"))
			phone._row("Gọi xe thuê tới đây", "", jobs.bring.bind(jobs.rents[j]))
		else:
			phone._row("Thuê xe", "%s mỗi ca %d phút, pin đầy" % [Wallet.vnd(Jobs.RENT), int(Jobs.SHIFT / 60.0)], func() -> void:
				if d.has("exam") and not jobs.licences.has(d.exam):
					jobs.main.hud.say("Thi đậu lấy bằng rồi mới được thuê xe", 3.0)
				elif jobs.rent(j):
					jobs.main.hud.say("Đã thuê %s, xe ở ngay lề đường gần bạn" % Vehicle.KINDS[d.rent].name, 4.0)
				_detail(j), Color("0f7a5a"))
	if d.has("own"):
		if jobs.owned.any(func(c: Dictionary) -> bool: return c.kind in d.own):
			phone._say("Đã có xe riêng hợp nghề này", 13, Color("8df0a4"))
			phone._row("Xe của tôi", "", _garage)
		else:
			phone._row("Mua xe", "Cần có xe riêng mới được chạy", _shop, Color("0f7a5a"))
	phone._say("Giá mở cửa %s, thêm %s mỗi km." % [Wallet.vnd(d.open), Wallet.vnd(d.km)] if j in Jobs.RIDES else "Công %s cộng %s mỗi km." % [Wallet.vnd(d.open), Wallet.vnd(d.km)])
	if jobs.duty != j:
		phone._row("Vào ca, nhận việc", jobs.missing(j), func() -> void:
			if jobs.start(j):
				_open(), Phone.GREEN if jobs.missing(j) == "" else Color(1, 1, 1, 0.05))


func _way(title: String, id: String, sub := "") -> void:
	for l: Dictionary in jobs.main.locations:
		if l.get("id", "") == id:
			phone._row(title, sub if sub != "" else "Chỉ đường", phone._spot.bind(l))


func _shop() -> void:
	_page(_open)
	phone._say("Xe mua là của bạn mãi, giao tới lề đường gần chỗ bạn đứng. Ví: %s, tài khoản: %s" % [Wallet.vnd(Wallet.me.cash), Wallet.vnd(Wallet.me.bank)])
	for k: String in Jobs.SHOP:
		var n := str(Vehicle.KINDS[k].name)
		phone._row(n.left(1).to_upper() + n.substr(1), "%s, tối đa %d km/h" % [Wallet.vnd(Jobs.SHOP[k][0]), Vehicle.KINDS[k].top], _confirm.bind(k))


func _confirm(k: String) -> void:
	_page(_shop)
	phone._say("Mua %s?" % Vehicle.KINDS[k].name, 17, Color.WHITE)
	phone._say(Wallet.vnd(Jobs.SHOP[k][0]), 25, Phone.TEAL)
	phone._row("Mua xe", "", func() -> void:
		if jobs.buy(k):
			jobs.main.hud.say("Chúc mừng, %s đã là của bạn. Xe ở ngay lề đường gần đây" % Vehicle.KINDS[k].name, 5.0)
			_garage()
		else:
			_shop(), Phone.GREEN)
	phone._row("Thôi", "", _shop, Phone.RED)


func _garage() -> void:
	_page(_open)
	phone._say("Bấm vào xe để gọi xe tới đây.")
	for c: Dictionary in jobs.owned + jobs.rents.values():
		var v: Vehicle = c.node
		var n := str(v.spec.name)
		phone._row(n.left(1).to_upper() + n.substr(1) + (" (thuê)" if c.has("left") else ""), "Cách %s, %s %d %%" % [Guide.metres(v.global_position.distance_to(jobs.player.global_position)), "pin" if v.electric() else "xăng", int(v.fuel)], jobs.bring.bind(c))


# ---------- thi ----------
func _start_exam(j: String) -> void:
	_job = j
	_exam = Jobs.JOBS[j].exam
	_quiz = JobQuiz.make(_exam)
	_at = 0
	_right = 0
	_missed.clear()
	_told = ""
	_ask()


func _ask() -> void:
	_page(_detail.bind(_job))
	var q: Dictionary = _quiz[_at]
	phone._say("Câu %d/%d, đúng %d" % [_at + 1, _quiz.size(), _right], 12.5, Phone.TEAL)
	if _told != "":
		phone._say(_told, 12, Color("8df0a4") if _told.begins_with("Đúng") else Color("ff9c94"))
	phone._say(q.ask, 15, Color.WHITE)
	for i in q.picks.size():
		_wide("%s. %s" % [["A", "B", "C"][i], q.picks[i]], _answer.bind(i))


func _answer(i: int) -> void:
	var q: Dictionary = _quiz[_at]
	if i == q.right:
		_right += 1
		_told = "Đúng rồi!"
	else:
		_told = "Sai. Đáp án: %s" % q.picks[q.right]
		_missed.append(q)
	phone._beep("ui_xong" if i == q.right else "ui_loi")
	_at += 1
	if _at < _quiz.size():
		_ask()
		return
	_page(_detail.bind(_job))
	var ok := _right >= JobQuiz.PASS
	phone._say("Đậu rồi!" if ok else "Chưa đậu", 22, Color("8df0a4") if ok else Color("ff9c94"))
	phone._say("Đúng %d/%d câu, cần %d câu." % [_right, _quiz.size(), JobQuiz.PASS])
	if ok:
		jobs.pass_exam(_exam)
		phone._say("Bạn đã có bằng %s." % str(JobQuiz.SETS[_exam][0]).to_lower(), 14, Color.WHITE)
		phone._row("Tiếp tục", "", _detail.bind(_job), Phone.GREEN)
	else:
		for m: Dictionary in _missed:
			phone._say("%s\n→ %s" % [m.ask, m.picks[m.right]], 12)
		phone._row("Thi lại", "", _start_exam.bind(_job), Color("c07f22"))
