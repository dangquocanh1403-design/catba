class_name SettingsPanel
extends Control
## Bảng Cài đặt (Esc): đổi phím, âm lượng, chuột, đồ họa, giao diện. Chỉnh tới đâu có hiệu lực và lưu tới đó.
## Danh sách phím lấy từ Keys.LIST, giá trị nằm ở Settings; ở đây chỉ vẽ và gọi.

signal changed(key: String) # vừa đổi một mục, để main.gd áp dụng (góc nhìn, độ sáng, HUD...)
signal quality_picked(level: int)
signal quit_asked
signal person_asked # sửa nhân vật
signal leave_asked # đăng xuất tài khoản

const PAGES := [["phim", "Phím"], ["am_thanh", "Âm thanh"], ["chuot", "Chuột và góc nhìn"], ["giong_noi", "Voice chat"], ["do_hoa", "Đồ họa"], ["man_hinh", "Màn hình chơi"]]
const TEAL := Color("7feadf")
const INK := Color("eef1f7")
const DIM := Color("a3a9bd")
const WARN := Color("ffbe5c")
const PANEL := Color(0.055, 0.062, 0.10, 0.94)
const RAISED := Color(0.13, 0.145, 0.205, 1.0)

var quality := 1
var voice: Voice # main.gd gán, để nghe thử micro
var places: Array = [] # main.locations, để ghi tên thật cho "Địa danh số n"
var _page := "phim"
var _unit := 1.0
var _box: PanelContainer
var _body: VBoxContainer
var _note: Label
var _scroll: ScrollContainer
var _tabs := {}
var _key_buttons := {}
var _dragging := false
var _catching := "" # hành động đang chờ phím mới


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


## GameHud gọi mỗi khi cửa sổ đổi cỡ và trước khi mở.
func fit(area: Vector2) -> void:
	size = area
	_unit = clampf(minf(area.y / 900.0, area.x / 1200.0), 0.6, 3.0)
	if visible:
		_build()


func opened() -> void:
	_catching = ""
	_build()
	show()
	(_tabs[_page] as Button).grab_focus()
	Sounds.play("ui_mo", "GiaoDien")


## GameHud.close_modal() gọi khi bảng đóng.
func closed() -> void:
	_dragging = false
	_catching = ""
	Settings.save()
	Sounds.play("ui_dong", "GiaoDien")


func _u(x: float) -> float:
	return roundf(x * _unit)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.05, 0.55))


# ---------- dựng bảng ----------

func _build() -> void:
	theme = _style()
	if _box:
		_box.free()
	_tabs.clear()
	_box = PanelContainer.new()
	var frame := _flat(PANEL, 16, 1, Color(1, 1, 1, 0.12))
	frame.set_content_margin_all(_u(24))
	_box.add_theme_stylebox_override("panel", frame)
	_box.size = Vector2(minf(_u(980), size.x - _u(24)), minf(_u(680), size.y - _u(24)))
	_box.position = ((size - _box.size) * 0.5).round()
	add_child(_box)
	var all := _column(18)
	_box.add_child(all)
	var top := HBoxContainer.new()
	all.add_child(top)
	var title := _label("Cài đặt", 26, INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_label("Esc: quay lại game", 14, DIM))
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", int(_u(24)))
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(split)
	var side := _column(6)
	side.custom_minimum_size.x = _u(200)
	side.size_flags_horizontal = Control.SIZE_FILL
	split.add_child(side)
	for p: Array in PAGES:
		var b := _button(p[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.pressed.connect(_show_page.bind(p[0]))
		side.add_child(b)
		_tabs[p[0]] = b
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(gap)
	var person := _button("Sửa nhân vật")
	person.alignment = HORIZONTAL_ALIGNMENT_LEFT
	person.pressed.connect(func() -> void: person_asked.emit())
	side.add_child(person)
	if Account.on():
		var out := _button("Đăng xuất")
		out.alignment = HORIZONTAL_ALIGNMENT_LEFT
		out.pressed.connect(func() -> void:
			if out.text == "Đăng xuất":
				out.text = "Bấm lần nữa để ra"
				return
			out.disabled = true
			Settings.save()
			leave_asked.emit())
		side.add_child(out)
	var leave := _button("Thoát game")
	leave.alignment = HORIZONTAL_ALIGNMENT_LEFT
	leave.pressed.connect(_ask_quit.bind(leave))
	side.add_child(leave)
	var right := _column(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	right.add_child(_scroll)
	var pad := MarginContainer.new() # chừa chỗ thanh cuộn
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", int(_u(18)))
	_scroll.add_child(pad)
	_body = _column(4)
	pad.add_child(_body)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(_u(12)))
	right.add_child(foot)
	_note = _label("", 14, WARN)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = _u(40)
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(_note)
	var reset := _button("Về mặc định")
	reset.pressed.connect(_reset)
	foot.add_child(reset)
	var back := _button("Chơi tiếp")
	back.add_theme_stylebox_override("normal", _flat(TEAL, 8))
	back.add_theme_stylebox_override("hover", _flat(TEAL.lightened(0.25), 8))
	back.add_theme_stylebox_override("pressed", _flat(TEAL.darkened(0.15), 8))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		back.add_theme_color_override(c, Color("0d1a1c"))
	back.pressed.connect(func() -> void: get_parent().close_modal())
	foot.add_child(back)
	_show_page(_page, true)


func _show_page(id: String, quiet := false) -> void:
	_page = id
	_catching = ""
	_note.text = ""
	_scroll.scroll_vertical = 0
	for k: String in _tabs:
		(_tabs[k] as Button).set_pressed_no_signal(k == id)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_key_buttons.clear()
	match id:
		"phim": _keys_page()
		"am_thanh": _sound_page()
		"chuot": _mouse_page()
		"giong_noi": _voice_page()
		"do_hoa": _graphics_page()
		"man_hinh": _hud_page()
	if not quiet:
		Sounds.play("ui_bam", "GiaoDien")


func _keys_page() -> void:
	_note.text = "Bấm vào ô phím rồi bấm phím mới muốn dùng."
	var group := ""
	for r: Array in Keys.LIST:
		if not Keys.allowed(r[0]):
			continue
		if r[2] != group:
			group = r[2]
			_heading(group)
		var b := _button("")
		b.custom_minimum_size.x = _u(190)
		b.pressed.connect(_catch.bind(r[0]))
		_key_buttons[r[0]] = b
		_row(_key_name(r), b)
	_refresh_keys()


func _key_name(r: Array) -> String:
	var a: String = r[0]
	if a.trim_prefix("den_").is_valid_int():
		var i := a.trim_prefix("den_").to_int() - 1
		if i < places.size():
			return str(places[i].name)
	return r[1]


func _refresh_keys() -> void:
	for a: String in _key_buttons:
		var b: Button = _key_buttons[a]
		b.text = "Bấm phím mới..." if a == _catching else Keys.text(a)
		var bad := Keys.code(a) == 0 or Keys.clash(a, Keys.code(a)) != ""
		var tint := TEAL if a == _catching else (WARN if bad else INK)
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(c, tint)


func _sound_page() -> void:
	_slider("Âm lượng chung", "tong", 0, 100, 5)
	_slider("Sóng biển, chim, dế, gió", "moi_truong", 0, 100, 5)
	_slider("Bước chân, ăn uống", "hanh_dong", 0, 100, 5)
	_slider("Máy thuyền", "dong_co", 0, 100, 5)
	_slider("Tiếng nút bấm", "giao_dien", 0, 100, 5)
	_switch("Tắt hết tiếng", "tat_tieng")
	_switch("Tắt tiếng khi chuyển sang cửa sổ khác", "tat_khi_roi")


func _mouse_page() -> void:
	_slider("Độ nhạy chuột", "do_nhay", 20, 300, 5)
	_switch("Đảo chiều lên xuống", "dao_doc")
	_slider("Góc nhìn rộng hẹp", "goc_nhin", 50, 95, 1, "°")


func _voice_page() -> void:
	_switch("Bật voice chat", "bat_noi")
	_slider("Tiếng người khác nói", "giong_noi", 0, 100, 5)
	_slider("Độ to micro của bạn", "do_to_micro", 20, 300, 10)
	var list := AudioServer.get_input_device_list()
	var pick := _button("")
	pick.custom_minimum_size.x = _u(330)
	pick.clip_text = true
	var show_name := func() -> void: pick.text = "Theo Windows" if Settings.values.micro == "Default" or not Settings.values.micro in list else str(Settings.values.micro)
	show_name.call()
	pick.pressed.connect(func() -> void: # bấm là sang micro kế tiếp
		if not list.is_empty():
			_set_value("micro", list[(list.find(Settings.values.micro) + 1) % list.size()])
			show_name.call())
	_row("Micro (bấm để đổi)", pick)
	var try := _button("Nghe thử giọng mình")
	try.disabled = voice == null or voice.testing()
	try.pressed.connect(func() -> void:
		voice.test()
		try.disabled = true
		_note.text = "Đang thu 3 giây, bạn nói gì đó đi..."
		var ok: bool = await voice.tested
		if is_instance_valid(try):
			try.disabled = false
			_note.text = "Đang phát lại: người khác sẽ nghe bạn như thế này." if ok else "Micro không có tiếng. Kiểm tra dây cắm, và trong Windows: Cài đặt > Quyền riêng tư > Micro > cho phép ứng dụng máy tính.")
	_row("Thử micro", try)
	_note.text = "Bấm phím %s để bật micro, bấm lần nữa để tắt. Người đứng trong khoảng %d m nghe thấy, càng xa càng nhỏ." % [Keys.text("noi"), int(ChatLink.HEAR)]


func _graphics_page() -> void:
	_choice("Mức đồ họa", Quality.NAMES, quality, func(i: int) -> void:
		quality = i
		quality_picked.emit(i))
	_slider("Độ sáng", "do_sang", 70, 140, 5)
	var full := _switch("Toàn màn hình", "toan_man_hinh")
	if Engine.is_embedded_in_editor():
		full.disabled = true
		_note.text = "Muốn chơi toàn màn hình: trong Godot, mở thẻ Game và bỏ chọn nhúng game vào trình soạn, rồi chạy lại."
	_switch("Đồng bộ hình (đỡ xé hình)", "vsync")
	var caps := [0, 30, 60, 120]
	_choice("Giới hạn khung hình", ["Không", "30", "60", "120"], maxi(caps.find(int(Settings.values.gioi_han_fps)), 0), func(i: int) -> void: _set_value("gioi_han_fps", caps[i]))


func _hud_page() -> void:
	_slider("Cỡ minimap và thanh trạng thái", "co_giao_dien", 70, 140, 5)
	_switch("Hiện minimap", "hien_minimap")
	_switch("Hiện máu, thể lực, độ no, độ khát", "hien_thanh")
	_switch("Hiện số khung hình mỗi giây (FPS)", "hien_fps")


# ---------- từng loại dòng ----------

func _heading(text: String) -> void:
	var l := _label(text, 15, TEAL)
	l.custom_minimum_size.y = _u(38)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_body.add_child(l)


func _row(text: String, control: Control) -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = _u(42)
	h.add_theme_constant_override("separation", int(_u(16)))
	var l := _label(text, 16, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(control)
	_body.add_child(h)


func _slider(text: String, key: String, low: float, high: float, step: float, mark := " %") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(_u(14)))
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.custom_minimum_size = Vector2(_u(250), _u(28))
	s.set_value_no_signal(Settings.number(key))
	var n := _label("", 16, INK)
	n.custom_minimum_size.x = _u(62)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.text = "%d%s" % [int(s.value), mark]
	s.drag_started.connect(func() -> void: _dragging = true)
	s.drag_ended.connect(func(_moved: bool) -> void:
		_dragging = false
		Settings.save())
	s.value_changed.connect(func(v: float) -> void:
		n.text = "%d%s" % [int(v), mark]
		_set_value(key, int(v))
		_sample(key))
	h.add_child(s)
	h.add_child(n)
	_row(text, h)


## Nghe thử ngay khi kéo thanh âm lượng.
func _sample(key: String) -> void:
	match key:
		"tong", "giao_dien": Sounds.play("ui_re", "GiaoDien")
		"hanh_dong": Sounds.play("chan_da_1", "HanhDong")
		"dong_co": Sounds.play("may_mau", "DongCo", 0.8)


func _switch(text: String, key: String) -> Button:
	var b := _button("")
	b.toggle_mode = true
	b.custom_minimum_size.x = _u(90)
	b.set_pressed_no_signal(Settings.on(key))
	b.text = "Bật" if b.button_pressed else "Tắt"
	b.toggled.connect(func(yes: bool) -> void:
		b.text = "Bật" if yes else "Tắt"
		_set_value(key, yes)
		Sounds.play("ui_bam", "GiaoDien"))
	_row(text, b)
	return b


func _choice(text: String, names: Array, now: int, then: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(_u(6)))
	var group := ButtonGroup.new()
	for i in names.size():
		var b := _button(names[i])
		b.toggle_mode = true
		b.button_group = group
		b.set_pressed_no_signal(i == now)
		b.pressed.connect(func() -> void:
			then.call(i)
			Sounds.play("ui_bam", "GiaoDien"))
		h.add_child(b)
	_row(text, h)


func _set_value(key: String, value: Variant) -> void:
	Settings.values[key] = value
	if key in Settings.TABS.am_thanh or key == "giong_noi":
		Settings.apply_sound()
	elif key in ["toan_man_hinh", "vsync", "gioi_han_fps"]:
		Settings.apply_window()
	if not _dragging: # đang kéo thanh trượt thì chờ thả tay mới ghi ra đĩa
		Settings.save()
	changed.emit(key)


func _reset() -> void:
	if _page == "phim":
		Keys.setup({})
		Settings.save()
		changed.emit("phim")
	else:
		for k: String in Settings.TABS[_page]:
			_set_value(k, Settings.DEFAULTS[k])
		if _page == "do_hoa":
			quality = 1
			quality_picked.emit(1)
	_show_page(_page, true)
	_note.text = "Đã đưa thẻ này về mặc định."
	Sounds.play("ui_xong", "GiaoDien")


func _ask_quit(b: Button) -> void:
	if b.text == "Thoát game":
		b.text = "Bấm lần nữa để thoát"
		return
	Settings.save()
	quit_asked.emit()


# ---------- bắt phím mới ----------

func _catch(action: String) -> void:
	_catching = action
	_note.text = "Bấm phím mới cho “%s”. Esc: thôi, giữ phím cũ." % _key_name(Keys.row(action))
	_refresh_keys()
	_scroll.ensure_control_visible(_key_buttons[action])


func _input(event: InputEvent) -> void:
	if not visible or (event is InputEventMouseMotion):
		return
	if _catching == "":
		if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			get_parent().close_modal()
		return
	if event is InputEventMouseButton and not event.pressed:
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	if event is InputEventKey and (not event.pressed or event.echo):
		get_viewport().set_input_as_handled()
		return
	var c := Keys.code_of(event)
	if c == 0:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		_catching = "" # Esc hoặc bấm chuột ra ngoài: thôi đổi
		_note.text = "Giữ nguyên phím cũ."
		_refresh_keys()
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var action := _catching
	_catching = ""
	var moved := Keys.bind(action, c)
	Settings.save()
	_note.text = "Đã đổi “%s” sang phím %s." % [_key_name(Keys.row(action)), Keys.code_text(c)]
	for m: String in moved:
		_note.text += " “%s” chuyển sang phím %s." % [_key_name(Keys.row(m)), Keys.text(m)]
	_refresh_keys()
	changed.emit("phim")
	Sounds.play("ui_xong", "GiaoDien")


# ---------- kiểu dáng ----------

func _label(text: String, px: float, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(_u(px)))
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = _u(34)
	return b


func _column(gap: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(_u(gap)))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


func _flat(color: Color, radius: float, border := 0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(int(_u(radius)))
	s.set_border_width_all(int(maxf(_u(border), border)))
	s.border_color = edge
	s.content_margin_left = _u(14)
	s.content_margin_right = _u(14)
	s.content_margin_top = _u(5)
	s.content_margin_bottom = _u(5)
	return s


func _style() -> Theme:
	var t := Theme.new()
	t.default_font_size = int(_u(16))
	var focus := _flat(Color.TRANSPARENT, 8, 2, TEAL)
	focus.draw_center = false
	for e: Array in [["normal", RAISED], ["hover", RAISED.lightened(0.10)], ["pressed", Color("2b5f66")], ["hover_pressed", Color("33707a")], ["disabled", RAISED.darkened(0.3)]]:
		t.set_stylebox(e[0], "Button", _flat(e[1], 8))
	t.set_stylebox("focus", "Button", focus)
	for e: Array in [["font_color", INK], ["font_hover_color", Color.WHITE], ["font_focus_color", INK], ["font_pressed_color", Color.WHITE], ["font_hover_pressed_color", Color.WHITE], ["font_disabled_color", Color(DIM, 0.6)]]:
		t.set_color(e[0], "Button", e[1])
	var groove := _flat(RAISED.lightened(0.08), 4)
	groove.content_margin_top = _u(3)
	groove.content_margin_bottom = _u(3)
	var filled := groove.duplicate() as StyleBoxFlat
	filled.bg_color = TEAL
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var knob := HudKit.svg('<circle cx="12" cy="12" r="10" fill="#eef1f7"/>', 24.0, _u(20))
	var knob_on := HudKit.svg('<circle cx="12" cy="12" r="11" fill="#ffffff" stroke="#7feadf" stroke-width="2"/>', 24.0, _u(22))
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", knob_on)
	t.set_icon("grabber_disabled", "HSlider", knob)
	var rail := _flat(Color(1, 1, 1, 0.05), 4)
	rail.set_content_margin_all(_u(4))
	t.set_stylebox("scroll", "VScrollBar", rail)
	for e: Array in [["grabber", 0.22], ["grabber_highlight", 0.36], ["grabber_pressed", 0.45]]:
		var g := _flat(Color(1, 1, 1, e[1]), 4)
		g.set_content_margin_all(_u(4))
		t.set_stylebox(e[0], "VScrollBar", g)
	return t
