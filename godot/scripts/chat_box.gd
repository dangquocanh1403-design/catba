class_name ChatBox
extends Control
## Khung chat góc trên bên phải, dưới dòng tiền. Bình thường ẩn hẳn. Có tin thì hiện STAY giây rồi mờ đi; bấm phím chat ("/") thì mở để nhắn.
## Enter gửi, Esc thôi. Gửi nhận qua ChatLink (scripts/chat_link.gd); cột tên người đang nói của voice chat cũng vẽ ở đây (lớp Talkers).

const STAY := 12.0
const FADE := 0.7
const KEEP := 60 # số tin nhớ trong lúc chơi
const WIDTH := 380.0
const TALLEST := 210.0
const TEAL := Color("7feadf")
const SAND := Color("f2cf86")
const DIM := Color("a3a9bd")
const INK := Color("eef1f7")

var hud: GameHud
var voice: Voice
var link := ChatLink.new()
var player: Player
var typing := false
var talkers: Talkers
var _u := 1.0
var _left := 0.0
var _lines: Array = [] # [tên, chữ, màu tên]
var _log: RichTextLabel
var _row: HBoxContainer
var _entry: LineEdit
var _rate := ChatLink.Rate.new()
var _held := false # phím chat còn đang giữ từ lúc mở
var _back := StyleBoxFlat.new()


func _init(h: GameHud, p: Player) -> void:
	hud = h
	player = p
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.mouse_filter = MOUSE_FILTER_IGNORE
	_log.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_log.add_theme_color_override("default_color", INK)
	add_child(_log)
	_entry = LineEdit.new()
	_entry.max_length = ChatLink.LONGEST
	_entry.context_menu_enabled = false
	_entry.text_submitted.connect(_submit)
	add_child(_entry)
	voice = Voice.new()
	voice.name = "Voice"
	voice.can_talk = func() -> bool: return hud.modal == null or hud.modal == hud.big
	add_child(voice)
	talkers = Talkers.new()
	talkers.box = self
	talkers.mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	hud.add_child.call_deferred(talkers) # nằm ngoài khung chat để vẫn hiện khi khung ẩn
	for c: Control in [self, talkers]: # nằm dưới Cài đặt, balo, bản đồ, điện thoại
		hud.move_child.call_deferred(c, hud.money.get_index() + 1)
	var net := get_node_or_null("/root/Net")
	use(ChatNet.new(net) if net != null else link)


## Nối sang máy chủ: truyền một lớp con của ChatLink. Mất kết nối thì truyền lại ChatLink.new().
func use(l: ChatLink) -> void:
	if link.text_in.is_connected(_heard):
		link.text_in.disconnect(_heard)
	link = l
	link.text_in.connect(_heard)
	voice.use(l)


## Tên hiển thị của người chơi, lấy từ hệ thống tài khoản và nhân vật (CharStore.display_name).
func my_name() -> String:
	var store: Script = CharStore as Script
	for m: Dictionary in store.get_script_method_list():
		if m.name == "display_name":
			return str(store.call("display_name", player.look))
	return "Bạn"


## GameHud gọi mỗi khi cửa sổ, cỡ giao diện đổi.
func fit(_area: Vector2) -> void:
	_u = hud._unit
	_back.bg_color = Color(0.055, 0.062, 0.10, 0.80)
	_back.set_corner_radius_all(roundi(10 * _u))
	var px := roundi(16.0 * _u)
	for f in ["normal_font_size", "bold_font_size"]:
		_log.add_theme_font_size_override(f, px)
	_log.add_theme_constant_override("outline_size", roundi(3.0 * _u))
	_entry.add_theme_font_size_override("font_size", px)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.13, 0.145, 0.205, 1.0)
	box.set_corner_radius_all(roundi(8 * _u))
	box.content_margin_left = 10 * _u
	box.content_margin_right = 10 * _u
	_entry.add_theme_stylebox_override("normal", box)
	var focus := box.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.set_border_width_all(maxi(roundi(1.5 * _u), 1))
	focus.border_color = TEAL
	_entry.add_theme_stylebox_override("focus", focus)
	_entry.add_theme_color_override("font_placeholder_color", DIM)
	_place()


func _place() -> void:
	var area := get_viewport().get_visible_rect().size
	var pad := roundf(10.0 * _u)
	var wide := minf(WIDTH * _u, area.x * 0.6)
	var line := roundf(36.0 * _u) if typing else 0.0
	_log.position = Vector2(pad, pad)
	_log.size.x = wide - pad * 2.0
	var tall := float(_log.get_content_height())
	if tall > TALLEST * _u: # dài quá thì hiện chẵn dòng, không cắt ngang chữ
		var one := tall / maxi(_log.get_line_count(), 1)
		tall = ceilf(one * floorf(TALLEST * _u / one))
	_log.size.y = tall
	_entry.visible = typing
	var y := pad + (tall + pad if tall > 0.0 else 0.0)
	if typing:
		_entry.position = Vector2(pad, y)
		_entry.size = Vector2(wide - pad * 2.0, line)
		y += line + pad
	size = Vector2(wide, y)
	var right := area.x - roundf(16.0 * _u)
	var top := hud.money.position.y + hud.money.size.y + roundf(8.0 * _u)
	position = Vector2(_clear(right, top + y) - wide, top).round()
	queue_redraw()


## Mép phải còn trống ở độ cao `low`: điện thoại đang mở mà chạm tới thì dạt sang trái.
func _clear(right: float, low: float) -> float:
	var p := hud.phone
	if p != null and p.visible and low > p.position.y:
		return lerpf(right, minf(right, p.position.x - 16.0 * _u), p.shown())
	return right


func _draw() -> void:
	draw_style_box(_back, Rect2(Vector2.ZERO, size))


func opened() -> void:
	typing = true
	modulate.a = 1.0
	_held = Input.is_action_pressed("chat")
	_log.mouse_filter = MOUSE_FILTER_STOP # lăn chuột xem tin cũ
	_entry.clear()
	_entry.placeholder_text = "Nhập tin nhắn, Enter để gửi" if link.online() else "Nhập tin nhắn (chưa nối máy chủ)"
	_place()
	_entry.grab_focus()
	_entry.edit()


func closed() -> void:
	typing = false
	_entry.release_focus()
	_log.mouse_filter = MOUSE_FILTER_IGNORE
	_log.scroll_to_line(maxi(_log.get_line_count() - 1, 0))
	_log.scroll_following = true
	visible = _left > 0.0


func _input(event: InputEvent) -> void:
	if not typing or not event is InputEventKey:
		return
	if event.is_action("chat") and _held: # phím "/" mở khung còn giữ: đừng gõ thêm dấu / vào ô
		_held = event.is_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_pressed() and (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_TAB]:
		get_viewport().set_input_as_handled()
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			hud.close_modal()


func _submit(text: String) -> void:
	text = ChatLink.clean(text)
	if text != "":
		if not _rate.take():
			_add("", "Bạn nhắn nhanh quá, chờ vài giây nhé.", DIM)
			_entry.edit.call_deferred()
			return
		if link.online(): # máy chủ lọc rồi gửi lại cho mọi người, kể cả mình: lúc đó mới hiện
			link.send_text(text)
		else:
			_add(my_name(), text, TEAL)
	hud.close_modal()


func _heard(id: int, who: String, text: String) -> void:
	text = ChatLink.clean(text)
	if text == "":
		return
	if id == 0:
		note(text)
		return
	if id == multiplayer.get_unique_id(): # tin của chính mình
		_add(ChatLink.clean(who, ChatLink.NAME_LONGEST), text, TEAL)
		return
	_add(ChatLink.clean(who, ChatLink.NAME_LONGEST), text, SAND)
	Sounds.play("ui_re", "GiaoDien", 0.6)


## Dòng thông báo không của ai (vào, ra máy chủ...).
func note(text: String) -> void:
	_add("", ChatLink.clean(text), DIM)


func _add(who: String, text: String, color: Color) -> void:
	_lines.append([who, text, color])
	if _lines.size() > KEEP:
		_lines.pop_front()
		_log.clear()
		for l: Array in _lines:
			_write(l)
	else:
		_write(_lines.back())
	_left = STAY
	modulate.a = 1.0
	show()
	_place()


## add_text chứ không dùng BBCode: người nhắn không chèn được định dạng, ảnh, liên kết.
func _write(l: Array) -> void:
	if _log.get_parsed_text() != "":
		_log.newline()
	if l[0] != "":
		_log.push_color(l[2])
		_log.add_text(l[0] + ": ")
		_log.pop()
		_log.add_text(l[1])
	else:
		_log.push_color(l[2])
		_log.add_text(l[1])
		_log.pop()


func _process(delta: float) -> void:
	if not visible:
		return
	_place()
	if typing:
		return
	_left -= delta
	modulate.a = clampf(_left / FADE, 0.0, 1.0)
	if _left <= 0.0:
		hide()


## Ai đang nói: mỗi người một dòng có hình micro, sát mép phải giữa màn hình.
class Talkers:
	extends Control
	const MIC := '<g fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round"><rect x="9" y="3" width="6" height="11" rx="3" fill="#ffffff"/><path d="M5.500 11.500a6.500 6.500 0 0 0 13 0M12 18v3"/></g>'
	const MOST := 5
	var box: ChatBox
	var _icon: Texture2D
	var _icon_px := 0.0
	var _rows: Array = [] # [chữ, màu, độ to]

	func _process(_delta: float) -> void:
		var rows := []
		var v := box.voice
		if v.mic_on and v.failed:
			rows.append(["Không mở được micro", Color("ff9c94"), 0.0])
		elif v.mic_on: # bật thì luôn hiện, để không quên tắt
			rows.append(["Micro đang bật" if box.link.online() else "Micro đang bật (chưa nối máy chủ)", TEAL, v.level if v.talking else 0.0])
		for who in v.speaking():
			if rows.size() < MOST:
				rows.append([who, SAND, 0.6])
		if rows != _rows:
			_rows = rows
			queue_redraw()
		visible = not rows.is_empty()

	func _draw() -> void:
		var u := box._u
		var f := get_theme_default_font()
		var px := maxi(roundi(16.0 * u), 8)
		var icon := roundf(20.0 * u)
		if _icon_px != icon:
			_icon_px = icon
			_icon = HudKit.svg(MIC, 24.0, icon)
		var area := get_viewport_rect().size
		var y := roundf(area.y * 0.47)
		var right := box._clear(area.x - roundf(16.0 * u), area.y)
		for r: Array in _rows:
			var wide := f.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var full := Rect2(right - wide - icon - 30.0 * u, y, wide + icon + 30.0 * u, 32.0 * u)
			draw_style_box(box._back, full)
			draw_circle(full.position + Vector2(8.0 * u + icon * 0.5, 16.0 * u), (10.0 + 5.0 * float(r[2])) * u, Color(r[1], 0.35))
			draw_texture(_icon, (full.position + Vector2(8.0 * u, 16.0 * u - icon * 0.5)).round())
			draw_string(f, full.position + Vector2(icon + 18.0 * u, 21.5 * u), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, r[1])
			y += 38.0 * u
