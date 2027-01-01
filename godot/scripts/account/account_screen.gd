class_name AccountScreen
extends CanvasLayer
## Màn hình đầu game: đăng nhập, đăng ký, rồi trang tài khoản với nút VÀO CHƠI. Chưa có nhân vật thì VÀO CHƠI mở màn hình tạo nhân vật trước.
## Xong thì phát play; scripts/intro.gd nghe rồi mới dựng map (map đọc dữ liệu của đúng tài khoản này).

signal play

const TEAL := Color("7feadf")
const INK := Color("eef1f7")
const DIM := Color("a9b2c6")
const RED := Color("ff9a8a")
const GOLD := Color("ffbe5c")
const FIELD := Color(0.10, 0.125, 0.18, 0.92)
const NAME_HINT := "4 đến 20 ký tự: chữ không dấu, số, dấu _"
const PASS_HINT := "Ít nhất 8 ký tự, có cả chữ và số"

var page := "dang_nhap" # dang_nhap, dang_ky, tai_khoan
var _unit := 1.0
var _root: Control
var _card: VBoxContainer
var _name: LineEdit
var _word: LineEdit
var _again: LineEdit
var _keep: CheckBox
var _go: Button
var _note: Label
var _hints := {} # ô -> [Label, lời nhắc]
var _busy := false
var _wait_until := 0 # ms: đang bị khóa tạm
var _typed := ["", "", ""] # giữ chữ đang gõ khi đổi cỡ cửa sổ
var _remember := true
var _face: CharPortrait
var _look := {}


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().size_changed.connect(_build)
	if AccountStore.empty():
		page = "dang_ky"
	_build()
	if Account.on():
		_home()
	elif Account.remembered():
		_lock(true)
		_say("Đang đăng nhập lại...", DIM)
		var got := await Account.resume()
		_lock(false)
		if got.ok:
			_home()
		else:
			_say(got.error, GOLD)


func _u(x: float) -> float:
	return roundf(x * _unit)


# ---------- dựng trang ----------

func _build() -> void:
	var area := get_viewport().get_visible_rect().size
	_unit = clampf(minf(area.y / 900.0, area.x / 1100.0), 0.5, 3.0)
	if _name != null and is_instance_valid(_name):
		_typed = [_name.text, _word.text, _again.text if is_instance_valid(_again) else ""]
		_remember = _keep.button_pressed
	if _root != null:
		remove_child(_root) # có thể đang ở giữa tín hiệu của một nút trong đó
		_root.queue_free()
	_hints.clear()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _style()
	add_child(_root)
	var bay := TextureRect.new()
	bay.texture = load("res://textures/intro/vinh.webp") # vịnh Lan Hạ chụp trong chính game này
	bay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bay)
	var fade := Gradient.new()
	fade.set_color(0, Color(0.03, 0.055, 0.085, 0.95))
	fade.set_color(1, Color(0.03, 0.055, 0.085, 0.0))
	fade.add_point(0.42, Color(0.03, 0.055, 0.085, 0.86))
	fade.add_point(0.72, Color(0.03, 0.055, 0.085, 0.34))
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.width = 256
	tex.height = 4
	var shade := TextureRect.new()
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.size = Vector2(minf(_u(1200), area.x), area.y)
	_root.add_child(shade)
	var wide := minf(_u(420), area.x - _u(48))
	var scroll := ScrollContainer.new() # cửa sổ quá thấp thì cuộn được
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.position = Vector2(minf(_u(72), (area.x - wide) * 0.5), 0)
	scroll.size = Vector2(wide + _u(20), area.y)
	_root.add_child(scroll)
	var hold := MarginContainer.new()
	hold.custom_minimum_size = Vector2(wide + _u(8), area.y)
	for side in ["margin_top", "margin_bottom"]:
		hold.add_theme_constant_override(side, int(_u(24)))
	hold.add_theme_constant_override("margin_left", int(_u(4)))
	hold.add_theme_constant_override("margin_right", int(_u(4)))
	scroll.add_child(hold)
	_card = _column(0)
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	hold.add_child(_card)
	_card.add_child(_label("Cát Bà Life RP", 40, INK))
	if page == "tai_khoan":
		_home_page()
	else:
		_form_page()


func _form_page() -> void:
	var joining := page == "dang_ky"
	_card.add_child(_gap(22))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", int(_u(8)))
	_card.add_child(tabs)
	for t: Array in [["dang_nhap", "Đăng nhập"], ["dang_ky", "Đăng ký"]]:
		var b := _button(t[1], 40)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_pressed_no_signal(page == t[0])
		b.pressed.connect(_turn.bind(t[0]))
		tabs.add_child(b)
	_card.add_child(_gap(16))
	_name = _field("ten", "Tên tài khoản", NAME_HINT if joining else "", AccountStore.NAME_MAX, false)
	_name.text = _typed[0]
	_word = _field("mat_khau", "Mật khẩu", PASS_HINT if joining else "", AccountStore.PASS_MAX, true)
	_word.text = _typed[1]
	_again = null
	if joining:
		_again = _field("nhap_lai", "Nhập lại mật khẩu", "", AccountStore.PASS_MAX, true)
		_again.text = _typed[2]
		_name.focus_exited.connect(func() -> void: _check("ten"))
		_word.focus_exited.connect(func() -> void: _check("mat_khau"))
		_again.focus_exited.connect(func() -> void: _check("nhap_lai"))
	var order: Array[LineEdit] = [_name, _word]
	if joining:
		order.append(_again)
	for i in order.size(): # Enter: sang ô kế, ở ô cuối thì gửi
		order[i].text_submitted.connect(func(_t: String) -> void:
			if i + 1 < order.size():
				order[i + 1].grab_focus()
			else:
				_send())
	_keep = CheckBox.new()
	_keep.text = "Ghi nhớ đăng nhập trên máy này"
	_keep.button_pressed = _remember
	_card.add_child(_keep)
	_card.add_child(_gap(6))
	_note = _label("", 15, RED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = _u(26)
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.add_child(_note)
	_card.add_child(_gap(6))
	_go = _button("Tạo tài khoản" if joining else "Đăng nhập", 50)
	_bright(_go, 18)
	_go.pressed.connect(_send)
	_card.add_child(_go)
	if joining:
		_card.add_child(_gap(10))
		var warn := _label("Game không dùng email, quên mật khẩu thì không lấy lại được. Hãy nhớ kỹ mật khẩu.", 14, DIM)
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_card.add_child(warn)
	_card.add_child(_gap(18))
	_card.add_child(_quit_button())
	for e: LineEdit in order:
		e.caret_column = e.text.length()
	(_name if _name.text == "" else _word).grab_focus()
	_lock(_busy)


func _home_page() -> void:
	_name = null
	var ready := not _look.is_empty()
	_card.add_child(_gap(24))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(_u(20)))
	_card.add_child(row)
	var frame := PanelContainer.new()
	var edge := _flat(Color("274a5c"), 14, 2, Color(1, 1, 1, 0.35))
	edge.set_content_margin_all(_u(2))
	frame.add_theme_stylebox_override("panel", edge)
	frame.custom_minimum_size = Vector2(_u(164), _u(164))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	row.add_child(frame)
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if ready and is_instance_valid(_face):
		pic.texture = _face.get_texture()
		pic.stretch_mode = TextureRect.STRETCH_SCALE
	else: # chưa có nhân vật: hình người trống
		pic.texture = HudKit.svg('<circle cx="12" cy="9" r="4.2" fill="#7f9fb0"/><path d="M3.500 22c0-5 3.800-7.600 8.500-7.600s8.500 2.600 8.500 7.600z" fill="#7f9fb0"/>', 24.0, _u(160))
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(pic)
	var facts := _column(4)
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(facts)
	facts.add_child(_label("Tài khoản quản trị" if Account.power() else "Tài khoản", 14, GOLD if Account.power() else DIM))
	var who := _label(Account.name, 25 if Account.name.length() < 14 else 19, INK)
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	facts.add_child(who)
	facts.add_child(_gap(6))
	facts.add_child(_label("Account ID", 14, DIM))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", int(_u(10)))
	facts.add_child(line)
	line.add_child(_label(Account.id, 18, INK))
	var copy := _button("Chép", 28)
	copy.add_theme_font_size_override("font_size", int(_u(13)))
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Account.id)
		copy.text = "Đã chép")
	line.add_child(copy)
	_card.add_child(_gap(18))
	var state := PanelContainer.new()
	var back := _flat(FIELD, 10)
	back.content_margin_top = _u(12)
	back.content_margin_bottom = _u(12)
	state.add_theme_stylebox_override("panel", back)
	_card.add_child(state)
	var words := _column(3)
	state.add_child(words)
	words.add_child(_label("Nhân vật đã sẵn sàng" if ready else "Chưa khởi tạo nhân vật", 17, TEAL if ready else GOLD))
	var more := _label("%s, %s" % [CharStore.display_name(_look), "nữ" if _look.gender == "nu" else "nam"] if ready else "Bấm VÀO CHƠI để tạo nhân vật của bạn.", 15, DIM)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(more)
	_note = _label("", 15, RED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = _u(30)
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card.add_child(_note)
	_go = _button("VÀO CHƠI", 66)
	_bright(_go, 25)
	_go.pressed.connect(_enter)
	_card.add_child(_go)
	_card.add_child(_gap(14))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(_u(8)))
	_card.add_child(foot)
	var out := _button("Đăng xuất", 40)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.pressed.connect(_leave)
	foot.add_child(out)
	var stop := _quit_button()
	stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(stop)
	_go.grab_focus()
	_lock(_busy)


## Một ô nhập: tên ô, khung gõ (mật khẩu thì có nút mắt), dòng nhắc bên dưới để báo lỗi.
func _field(key: String, title: String, hint: String, most: int, secret: bool) -> LineEdit:
	_card.add_child(_label(title, 15, INK))
	_card.add_child(_gap(4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(_u(6)))
	_card.add_child(row)
	var edit := LineEdit.new()
	edit.max_length = most
	edit.secret = secret
	edit.custom_minimum_size.y = _u(44)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_changed.connect(func(_t: String) -> void: _tell(key, ""))
	row.add_child(edit)
	if secret:
		edit.context_menu_enabled = false
		var eye := _button("", 44)
		eye.custom_minimum_size.x = _u(50)
		eye.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eye.icon = _eye_icon(false)
		eye.tooltip_text = "Hiện mật khẩu"
		eye.focus_mode = Control.FOCUS_NONE
		eye.pressed.connect(func() -> void:
			edit.secret = not edit.secret
			eye.icon = _eye_icon(not edit.secret)
			eye.tooltip_text = "Hiện mật khẩu" if edit.secret else "Ẩn mật khẩu")
		row.add_child(eye)
	var l := _label(hint, 14, DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.y = _u(28)
	_card.add_child(l)
	_hints[key] = [l, hint]
	return edit


func _eye_icon(open: bool) -> Texture2D:
	return HudKit.svg('<g fill="none" stroke="#eef1f7" stroke-width="1.800" stroke-linecap="round"><path d="M2.500 12C5 7.800 8.300 5.800 12 5.800s7 2 9.500 6.200c-2.500 4.200-5.800 6.200-9.500 6.200S5 16.200 2.500 12z"/><circle cx="12" cy="12" r="3"/>%s</g>' % ("" if open else '<path d="M4 20 20 4"/>'), 24.0, _u(24))


func _quit_button() -> Button:
	var b := _button("Thoát game", 40)
	b.pressed.connect(func() -> void: get_tree().quit())
	return b


# ---------- báo lỗi ----------

## Ghi lỗi dưới ô `key`; lỗi rỗng thì trả lại lời nhắc thường.
func _tell(key: String, error: String) -> void:
	if _hints.has(key):
		var l: Label = _hints[key][0]
		l.text = error if error != "" else _hints[key][1]
		l.add_theme_color_override("font_color", RED if error != "" else DIM)


func _say(text: String, color := RED) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", color)


## Rời ô thì kiểm tra ngay, chỉ khi đã gõ gì đó.
func _check(key: String) -> void:
	if page != "dang_ky" or _busy or not is_instance_valid(_again):
		return
	match key:
		"ten":
			if _name.text != "":
				_tell(key, AccountStore.name_error(_name.text))
		"mat_khau":
			if _word.text != "":
				_tell(key, AccountStore.password_error(_word.text, _name.text))
		"nhap_lai":
			if _again.text != "":
				_tell(key, "" if _again.text == _word.text else "Hai mật khẩu không giống nhau.")


func _lock(yes: bool) -> void:
	_busy = yes
	for b: Node in _card.find_children("*", "Button", true, false):
		(b as Button).disabled = yes
	for e: Node in _card.find_children("*", "LineEdit", true, false):
		(e as LineEdit).editable = not yes


func _process(_delta: float) -> void:
	if _wait_until == 0 or _busy or page == "tai_khoan":
		return
	var left := ceili((_wait_until - Time.get_ticks_msec()) / 1000.0)
	if left <= 0:
		_wait_until = 0
		_say("")
	elif page == "dang_nhap":
		var text := "Nhập sai quá nhiều lần. Thử lại sau %d giây." % left
		if _note.text != text:
			_say(text)


# ---------- việc ----------

func _turn(to: String) -> void:
	_typed = [_name.text, "", ""]
	_remember = _keep.button_pressed
	_name = null
	page = to
	_build()


func _send() -> void:
	if _busy:
		return
	for k: String in _hints:
		_tell(k, "")
	var joining := page == "dang_ky"
	if joining: # báo hết các ô sai một lượt
		var bad := {"ten": AccountStore.name_error(_name.text), "mat_khau": AccountStore.password_error(_word.text, _name.text), "nhap_lai": "" if _again.text == _word.text else "Hai mật khẩu không giống nhau."}
		var first: LineEdit = null
		for k: String in bad:
			if bad[k] != "":
				_tell(k, bad[k])
				if first == null:
					first = {"ten": _name, "mat_khau": _word, "nhap_lai": _again}[k]
		if first != null:
			_say("")
			first.grab_focus()
			return
	_lock(true)
	_say("Đang tạo tài khoản..." if joining else "Đang đăng nhập...", DIM)
	var got: Dictionary
	if joining:
		got = await Account.register(_name.text, _word.text, _again.text, _keep.button_pressed)
	else:
		got = await Account.login(_name.text, _word.text, _keep.button_pressed)
	_lock(false)
	if got.ok:
		_home()
		return
	_say("")
	if _hints.has(got.field):
		_tell(got.field, got.error)
	else:
		_say(got.error)
	_wait_until = Time.get_ticks_msec() + int(got.get("wait", 0)) * 1000 if got.has("wait") else 0
	if not joining:
		_word.text = ""
	(_name if got.field == "ten" else _word).grab_focus()


## Sang trang tài khoản. Ảnh đại diện dựng sau một khung hình để trang hiện ngay.
func _home() -> void:
	_name = null
	_typed = ["", "", ""]
	page = "tai_khoan"
	_look = CharStore.load_look() if CharStore.has() else {}
	_build()
	if _look.is_empty():
		return
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(_face) or page != "tai_khoan":
		return
	_face = CharPortrait.make(_look, 384)
	add_child(_face)
	_build()


func _drop_face() -> void:
	if is_instance_valid(_face):
		_face.queue_free()
	_face = null


func _leave() -> void:
	if _busy:
		return
	_lock(true)
	_typed = [Account.name, "", ""]
	await Account.logout()
	_busy = false
	_drop_face()
	_look = {}
	page = "dang_nhap"
	_build()
	_say("Đã đăng xuất.", DIM)


func _enter() -> void:
	if _busy:
		return
	_lock(true)
	if not _look.is_empty():
		play.emit()
		return
	_say("Đang mở phòng tạo nhân vật...", DIM)
	for i in 2:
		await get_tree().process_frame
	var c := CharCreator.open(self, CharLook.fresh(), true)
	c.done.connect(_made)


func _made(look: Dictionary) -> void:
	_lock(false)
	_say("")
	if look.is_empty():
		return
	if CharStore.save_look(look) != OK:
		_say("Không lưu được nhân vật. Kiểm tra dung lượng ổ đĩa rồi thử lại.")
		return
	_look = look
	_lock(true)
	play.emit()


# ---------- kiểu dáng ----------

func _label(text: String, px: float, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(_u(px)))
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, high: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = _u(high)
	return b


func _bright(b: Button, px: float) -> void:
	b.add_theme_font_size_override("font_size", int(_u(px)))
	b.add_theme_stylebox_override("normal", _flat(TEAL, 10))
	b.add_theme_stylebox_override("hover", _flat(TEAL.lightened(0.3), 10))
	b.add_theme_stylebox_override("pressed", _flat(TEAL.darkened(0.15), 10))
	b.add_theme_stylebox_override("disabled", _flat(Color(TEAL, 0.45), 10))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, Color("0d1a1c"))


func _column(gap: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(_u(gap)))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = _u(h)
	return c


func _flat(color: Color, radius: float, border := 0.0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(int(_u(radius)))
	s.set_border_width_all(ceili(_u(border)))
	s.border_color = edge
	s.content_margin_left = _u(14)
	s.content_margin_right = _u(14)
	s.content_margin_top = _u(4)
	s.content_margin_bottom = _u(4)
	return s


func _style() -> Theme:
	var t := Theme.new()
	t.default_font_size = int(_u(16))
	var focus := _flat(Color.TRANSPARENT, 8, 2, TEAL)
	focus.draw_center = false
	for e: Array in [["normal", Color(1, 1, 1, 0.10)], ["hover", Color(1, 1, 1, 0.20)], ["pressed", Color("2b5f66")], ["hover_pressed", Color("33707a")], ["disabled", Color(1, 1, 1, 0.05)]]:
		t.set_stylebox(e[0], "Button", _flat(e[1], 8))
	t.set_stylebox("focus", "Button", focus)
	t.set_stylebox("normal", "LineEdit", _flat(FIELD, 8, 1, Color(1, 1, 1, 0.28)))
	t.set_stylebox("read_only", "LineEdit", _flat(Color(FIELD, 0.5), 8, 1, Color(1, 1, 1, 0.12)))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", TEAL)
	t.set_font_size("font_size", "LineEdit", int(_u(17)))
	var none := StyleBoxEmpty.new()
	none.content_margin_top = _u(6)
	none.content_margin_bottom = _u(6)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(s, "CheckBox", none)
	t.set_stylebox("focus", "CheckBox", focus)
	t.set_constant("h_separation", "CheckBox", int(_u(10)))
	t.set_icon("unchecked", "CheckBox", HudKit.svg('<rect x="2.500" y="2.500" width="19" height="19" rx="4" fill="#1a202e" stroke="#a9b2c6" stroke-width="1.600"/>', 24.0, _u(22)))
	t.set_icon("checked", "CheckBox", HudKit.svg('<rect x="2.500" y="2.500" width="19" height="19" rx="4" fill="#7feadf"/><path d="m6.800 12.300 3.700 3.700 6.700-7.600" fill="none" stroke="#0d1a1c" stroke-width="2.400" stroke-linecap="round"/>', 24.0, _u(22)))
	for kind in ["Button", "CheckBox"]:
		for e: Array in [["font_color", INK], ["font_hover_color", Color.WHITE], ["font_focus_color", INK], ["font_pressed_color", Color.WHITE], ["font_hover_pressed_color", Color.WHITE], ["font_disabled_color", Color(DIM, 0.6)]]:
			t.set_color(e[0], kind, e[1])
	return t
