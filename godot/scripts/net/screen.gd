class_name NetScreen
extends CanvasLayer
## Dòng trạng thái kết nối ở giữa phía trên: đang kết nối, xác thực, tải thế giới, thành công, mất kết nối, bảo trì, đầy người.

var net: NetNode
var client: NetClient
var _text: Label
var _box: PanelContainer
var _left := 0.0
var _words := ""


func _init(n: NetNode, c: NetClient) -> void:
	net = n
	client = c
	layer = 60


func _ready() -> void:
	_box = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.08, 0.11, 0.86)
	st.set_corner_radius_all(10)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 11
	st.content_margin_bottom = 11
	_box.add_theme_stylebox_override("panel", st)
	_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.offset_top = 90
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 20)
	_box.add_child(_text)
	add_child(_box)
	net.changed.connect(_show)
	_show(net.state, str(NetNode.WORDS[net.state]))


func _show(state: int, text: String) -> void:
	_words = text
	_box.visible = state != NetNode.OFF
	_left = 4.0 if state == NetNode.LIVE else INF
	if state == NetNode.LIVE:
		_words += "\n%s, %d/%d người trực tuyến" % [net.me.name, net.me.online, net.me.most]
	_text.add_theme_color_override("font_color", Color("9fe3b0") if state == NetNode.LIVE else (Color.WHITE if state < NetNode.LIVE else Color("ffb49a")))


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_box.visible = false
	if not _box.visible:
		return
	var more := ""
	if net.state > NetNode.LIVE:
		more = "\nTự nối lại sau %d giây   Enter: nối ngay" % ceili(client.retry_in()) if client.retry_in() > 0.0 else "\nEnter: thử lại"
	_text.text = _words + more


func _unhandled_key_input(event: InputEvent) -> void:
	if net.state > NetNode.LIVE and event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]:
		client.again()
		get_viewport().set_input_as_handled()
