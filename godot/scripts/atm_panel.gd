class_name AtmPanel
extends Control
## Màn hình máy ATM: rút tiền, nộp tiền, xem số dư, giao dịch gần đây. Bấm chuột, hoặc phím số, Enter, Backspace; Esc trả thẻ.

const BOX := Vector2(700, 520)
const STEP := 50_000 # máy chỉ có tờ 50.000 đ trở lên
const MOST := 5_000_000 # mỗi lần rút
const MOST_IN := 50_000_000
const PRESETS := [200_000, 500_000, 1_000_000, 2_000_000, 3_000_000, 5_000_000]
const INK := Color("f3f8ff")
const SOFT := Color(0.82, 0.90, 1.0, 0.75)
const GOOD := Color("8df0b0")
const BAD := Color("ffb3a8")

var atm: Atm
var point := {}
var _u := 1.0
var _page := "menu"
var _typed := 0
var _note := ""
var _note_col := SOFT
var _busy := false
var _turn := 0
var _screen: Control
var _amount: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func fit(_area: Vector2) -> void:
	if visible:
		_show(_page)


func opened() -> void:
	_note = ""
	_busy = false
	Sounds.play("ui_mo", "GiaoDien", 0.8)
	_show("menu")


func closed() -> void:
	_turn += 1
	_busy = false
	Sounds.play("ui_dong", "GiaoDien", 0.8)


func _show(page: String) -> void:
	_page = page
	_turn += 1
	size = get_viewport().get_visible_rect().size
	_u = clampf(minf(size.y / 900.0, size.x / 1200.0), 0.6, 3.0)
	if _screen:
		_screen.queue_free()
	_screen = Control.new()
	_screen.mouse_filter = MOUSE_FILTER_IGNORE
	_screen.size = BOX * _u
	_screen.position = ((size - BOX * _u) * 0.5).round()
	add_child(_screen)
	_amount = null
	_text(point.bank, Vector2(34, 26), 24, INK)
	_text("Máy nộp, rút tiền tự động" if point.cdm else "Máy rút tiền tự động", Vector2(34, 58), 14, SOFT)
	_text("Tài khoản %s" % Wallet.me.account, Vector2(34, 28), 15, SOFT, BOX.x - 68, HORIZONTAL_ALIGNMENT_RIGHT)
	call("_page_" + page)
	if _note != "":
		_text(_note, Vector2(34, 432), 16, _note_col, BOX.x - 68, HORIZONTAL_ALIGNMENT_CENTER)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.30))
	var at := ((size - BOX * _u) * 0.5).round()
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("2b2f35")
	rim.border_color = Color("565d66")
	rim.set_border_width_all(ceili(2.0 * _u))
	rim.set_corner_radius_all(roundi(18.0 * _u))
	draw_style_box(rim, Rect2(at, BOX * _u).grow(18.0 * _u))
	var glass := StyleBoxFlat.new()
	var hue: Color = point.get("hue", Color("1d4f91"))
	glass.bg_color = hue.darkened(0.45)
	glass.set_corner_radius_all(roundi(6.0 * _u))
	draw_style_box(glass, Rect2(at, BOX * _u))
	draw_rect(Rect2(at + Vector2(0, 88) * _u, Vector2(BOX.x, 2) * _u), Color(1, 1, 1, 0.22))


func _text(text: String, at: Vector2, px: float, col: Color, wide := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", roundi(px * _u))
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	_screen.add_child(l)
	if wide > 0.0:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size.x = wide * _u
	l.position = at * _u
	return l


func _button(text: String, r: Rect2, act: Callable, fill := Color(1, 1, 1, 0.13), px := 18.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.position = r.position * _u
	b.size = r.size * _u
	b.add_theme_font_size_override("font_size", roundi(px * _u))
	for k: Array in [["normal", 0.0], ["hover", 0.12], ["pressed", 0.24], ["disabled", 0.0]]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(fill.lerp(Color.WHITE, k[1]), minf(fill.a + float(k[1]), 1.0))
		st.set_corner_radius_all(roundi(8.0 * _u))
		b.add_theme_stylebox_override(k[0], st)
	b.pressed.connect(func() -> void:
		if not _busy:
			Sounds.play("ui_bam", "GiaoDien", 0.7)
			act.call())
	_screen.add_child(b)
	return b


func _go(page: String) -> void:
	_note = ""
	_typed = 0
	_show(page)


func _tell(text: String, good: bool) -> void:
	_note = text
	_note_col = GOOD if good else BAD
	if not good:
		Sounds.play("ui_loi", "GiaoDien", 0.7)
	_show(_page)


func _balances(y: float) -> void:
	for k in 2:
		var x := 34.0 + k * 322.0
		_text(["Trong tài khoản", "Tiền mặt trong ví"][k], Vector2(x, y), 14, SOFT)
		_text(Wallet.vnd([Wallet.me.bank, Wallet.me.cash][k]), Vector2(x, y + 20), 25, INK, 310)


# ---------- các trang ----------
func _page_menu() -> void:
	_balances(104)
	var rows := [["Rút tiền", _go.bind("rut")]]
	if point.cdm:
		rows.append(["Nộp tiền vào tài khoản", _go.bind("nop")])
	rows.append(["Giao dịch gần đây", _go.bind("so")])
	rows.append(["Trả thẻ", func() -> void: atm.main.hud.close_modal()])
	for i in rows.size():
		_button(rows[i][0], Rect2(34 + (i % 2) * 322, 190 + (i / 2) * 82, 310, 68), rows[i][1])
	if _note == "" and not point.cdm:
		_text("Máy này không nhận nộp tiền", Vector2(34, 432), 15, SOFT, BOX.x - 68, HORIZONTAL_ALIGNMENT_CENTER)
	_foot("Esc: trả thẻ")


func _page_rut() -> void:
	_text("Chọn số tiền muốn rút", Vector2(34, 104), 20, INK)
	_text("Còn " + Wallet.vnd(Wallet.me.bank), Vector2(34, 106), 16, SOFT, BOX.x - 68, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in PRESETS.size():
		_button(Wallet.vnd(PRESETS[i]), Rect2(34 + (i % 2) * 322, 148 + (i / 2) * 70, 310, 58), _draw_out.bind(PRESETS[i]))
	_button("Số khác", Rect2(34, 358, 310, 58), _go.bind("rut_khac"))
	_button("Quay lại", Rect2(356, 358, 310, 58), _go.bind("menu"), Color(0, 0, 0, 0.25))
	_foot("Mỗi lần rút tối đa %s" % Wallet.vnd(MOST))


func _page_rut_khac() -> void:
	_keypad("Nhập số tiền muốn rút", "Bội số của %s, tối đa %s" % [Wallet.vnd(STEP), Wallet.vnd(MOST)], func() -> void: _draw_out(_typed), "rut")


func _page_nop() -> void:
	_keypad("Nhập số tiền muốn nộp", "Trong ví có %s" % Wallet.vnd(Wallet.me.cash), _put_in, "menu", true)


func _page_so() -> void:
	_text("Giao dịch gần đây", Vector2(34, 104), 20, INK)
	var n := mini(Wallet.me.log_.size(), 8)
	for i in n:
		var t: Dictionary = Wallet.me.log_[i]
		var sum := int(t.cash) + int(t.bank) if t.kind in ["mua", "nhan", "chuyen"] else absi(int(t.cash))
		var y := 142.0 + i * 27.0
		_text(when(t.time), Vector2(34, y), 15, SOFT)
		_text(t.what, Vector2(150, y), 15, INK, 350)
		_text(("+" if sum > 0 and t.kind == "nhan" else "") + Wallet.vnd(sum), Vector2(500, y), 15, GOOD if t.kind == "nhan" else INK, 166, HORIZONTAL_ALIGNMENT_RIGHT)
	if n == 0:
		_text("Chưa có giao dịch nào", Vector2(34, 150), 16, SOFT)
	_button("Quay lại", Rect2(356, 372, 310, 48), _go.bind("menu"), Color(0, 0, 0, 0.25))
	_foot("Esc: trả thẻ")


static func when(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t + 7 * 3600) # giờ Việt Nam
	return "%02d/%02d %02d:%02d" % [d.day, d.month, d.hour, d.minute]


func _keypad(title: String, sub: String, done: Callable, back: String, all := false) -> void:
	_text(title, Vector2(34, 104), 20, INK)
	_text(sub, Vector2(34, 134), 14, SOFT, 300)
	_amount = _text("", Vector2(34, 180), 34, INK, 310, HORIZONTAL_ALIGNMENT_RIGHT)
	_refresh()
	if all:
		_button("Nộp hết", Rect2(34, 250, 310, 48), func() -> void:
			_typed = mini(Wallet.me.cash, MOST_IN)
			_typed -= _typed % 10_000
			_refresh())
	_button("Đồng ý", Rect2(34, 308, 310, 48), done, Color("2f9e5f"))
	_button("Quay lại", Rect2(34, 366, 310, 48), _go.bind(back), Color(0, 0, 0, 0.25))
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "000", "0", "Xóa"]
	for i in keys.size():
		_button(keys[i], Rect2(376 + (i % 3) * 98, 110 + (i / 3) * 78, 90, 68), _press.bind(keys[i]), Color(1, 1, 1, 0.13), 22.0)


func _press(k: String) -> void:
	if k == "Xóa":
		_typed /= 10
	else:
		var n := _typed * (1000 if k == "000" else 10) + int(k)
		if n <= 999_999_999:
			_typed = n
	_refresh()


func _refresh() -> void:
	if _amount:
		_amount.text = Wallet.vnd(_typed)


func _foot(text: String) -> void:
	_text(text, Vector2(34, 478), 14, SOFT, BOX.x - 68, HORIZONTAL_ALIGNMENT_CENTER)


# ---------- việc ----------
func _draw_out(n: int) -> void:
	if n <= 0 or n % STEP != 0:
		_tell("Máy chỉ nhả được bội số của %s" % Wallet.vnd(STEP), false)
	elif n > MOST:
		_tell("Mỗi lần rút tối đa %s" % Wallet.vnd(MOST), false)
	elif n > Wallet.me.bank:
		_tell("Tài khoản không đủ tiền", false)
	else:
		_work("Máy đang đếm tiền…", func() -> bool: return Wallet.me.withdraw(n), "Mời nhận %s" % Wallet.vnd(n))


func _put_in() -> void:
	var n := _typed
	if n <= 0 or n % 10_000 != 0:
		_tell("Máy nhận tờ từ 10.000 đ trở lên", false)
	elif n > MOST_IN:
		_tell("Mỗi lần nộp tối đa %s" % Wallet.vnd(MOST_IN), false)
	elif n > Wallet.me.cash:
		_tell("Trong ví không có đủ tiền mặt", false)
	else:
		_work("Máy đang kiểm tiền…", func() -> bool: return Wallet.me.deposit(n), "Đã nộp %s vào tài khoản" % Wallet.vnd(n))


## Chờ máy đếm rồi mới đổi số dư; rời máy giữa chừng thì coi như chưa làm.
func _work(wait: String, act: Callable, done: String) -> void:
	_note = wait
	_note_col = INK
	_show(_page)
	_busy = true
	var turn := _turn
	Sounds.play("may_dem_tien", "HanhDong", 0.8)
	await get_tree().create_timer(1.3).timeout
	if turn != _turn or not visible:
		return
	_busy = false
	var ok: bool = act.call()
	_note = done if ok else "Giao dịch không thành công"
	_note_col = GOOD if ok else BAD
	Sounds.play("ui_xong" if ok else "ui_loi", "GiaoDien", 0.8)
	_typed = 0
	_show("menu")


func _gui_input(_event: InputEvent) -> void:
	accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	var code := (event as InputEventKey).keycode
	if code == KEY_ESCAPE:
		return # main.gd đóng bảng
	get_viewport().set_input_as_handled()
	if _busy:
		return
	if event.is_action_pressed("nhat_do") and _page == "menu":
		atm.main.hud.close_modal()
	elif _amount == null:
		if code == KEY_BACKSPACE and _page != "menu":
			_go("menu")
	elif code >= KEY_0 and code <= KEY_9:
		_press(str(code - KEY_0))
	elif code >= KEY_KP_0 and code <= KEY_KP_9:
		_press(str(code - KEY_KP_0))
	elif code == KEY_BACKSPACE:
		_press("Xóa")
	elif code in [KEY_ENTER, KEY_KP_ENTER] and not event.is_echo():
		if _page == "nop":
			_put_in()
		else:
			_draw_out(_typed)
