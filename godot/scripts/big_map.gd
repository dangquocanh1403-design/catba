class_name BigMap
extends Control
## Bản đồ lớn (phím M): kéo để di chuyển, lăn chuột để thu phóng, bấm vào chỗ muốn đến để đánh dấu, bấm phải để bỏ dấu.
## Dùng chung nhà, đường, nền với minimap (scripts/hud_map.gd); đường đi do main.gd tính bằng scripts/navigator.gd.

signal marked(at: Vector2, title: String)
signal cleared
signal closing

const NEAREST := 0.22 # m mỗi điểm ảnh
const FARTHEST := 26.0
const PANEL := 344.0
const SEA := Color8(27, 40, 69) # màu biển của shaders/minimap_ground.gdshader, cho phần ngoài tờ nền
const INK := Color(0.055, 0.06, 0.1, 0.93)

var map: MiniMap
var places: Array = [] # [tên, Vector2]
var self_at := Vector2.ZERO
var self_yaw := 0.0
var boats: Array = []
var cars: Array = [] # chỗ xe đậu lái được
var stops: Array = [] # trạm xe buýt
var atms: Array = [] # cây ATM
var buses: Array = [] # xe buýt đang chạy: [chỗ, màu tuyến]
var _view: SubViewport
var _pic: TextureRect
var _over: Control
var _list: VBoxContainer
var _side: PanelContainer
var _card: Label
var _hint: Label
var _drop: Button
var _mid := Vector2.ZERO
var _mpp := 2.0
var _unit := 1.0
var _press := Vector2.INF
var _dragged := false
var _icons := {}
var _font: Font


func _init(source: MiniMap) -> void:
	map = source
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	var sea := ColorRect.new()
	sea.color = SEA
	sea.mouse_filter = MOUSE_FILTER_IGNORE
	sea.set_anchors_preset(PRESET_FULL_RECT)
	add_child(sea)
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.msaa_2d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	map.share(_view)
	_pic = TextureRect.new()
	_pic.texture = _view.get_texture()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_pic)
	_over = Control.new()
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_marks)
	add_child(_over)
	_side = PanelContainer.new()
	_side.minimum_size_changed.connect(_fit_side, CONNECT_DEFERRED)
	add_child(_side)
	var box := VBoxContainer.new()
	_side.add_child(box)
	var head := Label.new()
	head.text = "Địa danh"
	head.name = "Head"
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_card = Label.new()
	_card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_card)
	_drop = Button.new()
	_drop.text = "Bỏ đánh dấu"
	_drop.focus_mode = FOCUS_NONE
	_drop.pressed.connect(func() -> void: cleared.emit())
	box.add_child(_drop)
	_hint = Label.new()
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hint)
	_font = ThemeDB.fallback_font
	set_route_text("", "")


func set_places(list: Array) -> void:
	places.clear()
	for c in _list.get_children():
		c.queue_free()
	for loc: Dictionary in list:
		var at := Vector2(loc.game[0], -float(loc.game[1]))
		if places.any(func(p: Array) -> bool: return p[0] == str(loc.name) and (p[1] as Vector2).distance_to(at) < 800.0):
			continue # một nơi có hai mốc cùng tên
		places.append([str(loc.name), at])
	var order := places.duplicate()
	order.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as String).naturalnocasecmp_to(b[0]) < 0)
	for p: Array in order:
		var b := Button.new()
		b.text = p[0]
		b.flat = true
		b.focus_mode = FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.tooltip_text = p[0]
		b.pressed.connect(func() -> void:
			_mid = p[1]
			_mpp = minf(_mpp, 3.0)
			marked.emit(p[1], p[0])
			_refresh())
		_list.add_child(b)


func resize_to(area: Vector2, unit: float) -> void:
	_unit = unit
	size = area
	_view.size = Vector2i(area)
	_pic.size = area
	_over.size = area
	var flat := StyleBoxFlat.new()
	flat.bg_color = INK
	flat.set_corner_radius_all(roundi(12 * unit))
	flat.set_content_margin_all(12 * unit)
	flat.border_color = Color(0.74, 0.74, 0.84, 0.35)
	flat.set_border_width_all(maxi(1, roundi(unit)))
	_side.add_theme_stylebox_override("panel", flat)
	_side.position = Vector2(20, 20) * unit
	_fit_side()
	(_side.get_child(0).get_child(0) as Label).add_theme_font_size_override("font_size", roundi(20 * unit))
	for b in _list.get_children():
		(b as Button).add_theme_font_size_override("font_size", roundi(14 * unit))
	_card.add_theme_font_size_override("font_size", roundi(15 * unit))
	_card.custom_minimum_size = Vector2(PANEL * unit - 26.0 * unit, 0)
	_drop.add_theme_font_size_override("font_size", roundi(14 * unit))
	_hint.add_theme_font_size_override("font_size", roundi(14 * unit))
	var pill := StyleBoxFlat.new()
	pill.bg_color = INK
	pill.set_corner_radius_all(roundi(8 * unit))
	pill.set_content_margin_all(7 * unit)
	pill.content_margin_left = 14 * unit
	pill.content_margin_right = 14 * unit
	_hint.add_theme_stylebox_override("normal", pill)
	_icons = {
		"me": HudKit.svg('<path d="M12 2.500 20 20.500 12 16.400 4 20.500z" fill="#ffffff" stroke="#14172a" stroke-width="1.800" stroke-linejoin="round"/>', 24.0, 30.0 * unit),
		"dot": HudKit.svg('<circle cx="12" cy="12" r="8" fill="#ff86bb" stroke="#1a1626" stroke-width="2.600"/>', 24.0, 24.0 * unit),
		"boat": HudKit.svg('<circle cx="12" cy="12" r="10.500" fill="#171a2b" fill-opacity="0.850"/><path d="M4.500 13.500h15l-2.400 4.500H6.900zM11.300 4.500v7.700H6.200zM12.700 6.300l4.700 5.900h-4.700z" fill="#ffffff"/>', 24.0, 24.0 * unit),
		"car": MiniMap.car_icon(24.0 * unit),
		"stop": MiniMap.stop_icon(24.0 * unit),
		"atm": MiniMap.atm_icon(24.0 * unit),
		"goal": MiniMap.goal_pin(36.0 * unit),
	}


## Chữ xuống dòng làm bảng cao vọt lên lúc đầu, nên đặt lại cỡ mỗi khi cỡ tối thiểu đổi.
func _fit_side() -> void:
	_side.size = Vector2(PANEL * _unit, size.y - 40.0 * _unit)


func set_hint(key: String) -> void:
	_hint.text = "Bấm trái: đánh dấu điểm đến    Bấm phải: bỏ dấu    Kéo: di chuyển    Lăn: thu phóng    Cách: về chỗ đang đứng    %s: đóng" % key


func set_route_text(title: String, text: String) -> void:
	_card.text = "Bấm lên bản đồ hoặc chọn một địa danh để được chỉ đường." if title == "" else "Đến: %s\n%s" % [title, text]
	_drop.visible = title != ""
	_refresh()


func open(at: Vector2, yaw: float, fleet: Array) -> void:
	self_at = at
	self_yaw = yaw
	boats = fleet
	_mid = at
	_mpp = 1.7
	if map.goal != Vector2.INF: # đang có điểm đến: thu vừa cả đường đi
		_mid = (at + map.goal) * 0.5
		var gap := (map.goal - at).abs()
		_mpp = clampf(maxf(gap.x / maxf(size.x - 420.0 * _unit, 200.0), gap.y / maxf(size.y - 200.0 * _unit, 200.0)) * 1.25, 0.8, FARTHEST)
		_mid.x -= PANEL * 0.5 * _unit * _mpp
	visible = true
	_refresh()


## GameHud.close_modal() gọi khi bảng này đóng.
func closed() -> void:
	visible = false
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_press = Vector2.INF
	map.refresh()
	closing.emit()


func to_screen(p: Vector2) -> Vector2:
	return (p - _mid) / _mpp + size * 0.5


func to_ground(s: Vector2) -> Vector2:
	return (s - size * 0.5) * _mpp + _mid


func _refresh() -> void:
	if not visible:
		return
	_mid = _mid.clamp(Vector2(-14700, -16700), Vector2(13500, 5300))
	_view.canvas_transform = Transform2D(0.0, Vector2.ONE / _mpp, 0.0, size * 0.5 - _mid / _mpp)
	map.set_zoom(_mpp)
	map.load_cells(_mid, size * 0.5 * _mpp)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_hint.reset_size()
	_hint.position = Vector2(maxf((PANEL + 40.0) * _unit, (size.x + PANEL * _unit - _hint.size.x) * 0.5), size.y - 24.0 * _unit - _hint.size.y)
	_over.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var keep := to_ground(mb.position)
			_mpp = clampf(_mpp * (0.8 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25), NEAREST, FARTHEST)
			_mid += keep - to_ground(mb.position) # điểm dưới con trỏ đứng yên khi thu phóng
			_refresh()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press = mb.position
				_dragged = false
			elif _press != Vector2.INF:
				_press = Vector2.INF
				if not _dragged:
					_mark(mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			cleared.emit()
		accept_event()
	elif event is InputEventMouseMotion and _press != Vector2.INF:
		var mm := event as InputEventMouseMotion
		if _dragged or mm.position.distance_to(_press) > 5.0 * _unit:
			_dragged = true
			_mid -= mm.relative * _mpp
			_refresh()


func recentre() -> void:
	_mid = self_at
	_refresh()


func _mark(at: Vector2) -> void:
	for p: Array in places: # bấm trúng chấm địa danh thì lấy đúng chỗ đó
		if to_screen(p[1]).distance_to(at) < 11.0 * _unit:
			marked.emit(p[1], p[0])
			return
	marked.emit(to_ground(at), "điểm đánh dấu")


func _stamp(key: String, at: Vector2, side: float, turn := 0.0) -> void:
	_over.draw_set_transform(at, turn)
	_over.draw_texture_rect(_icons[key], Rect2(-Vector2(side, side) * 0.5, Vector2(side, side)), false)
	_over.draw_set_transform(Vector2.ZERO)


func _write(text: String, at: Vector2, px: int, col: Color) -> void:
	_over.draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(4 * _unit), Color(0.05, 0.06, 0.1, 0.9))
	_over.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw_marks() -> void:
	if _icons.is_empty() or map == null:
		return
	var area := Rect2(Vector2.ZERO, size)
	var taken: Array[Rect2] = [Rect2(_side.position, _side.size), Rect2(_hint.position, _hint.size)]
	for p: Array in places:
		var s := to_screen(p[1])
		if area.grow(20).has_point(s):
			_stamp("dot", s, 15.0 * _unit)
			taken.append(Rect2(s - Vector2(7, 7) * _unit, Vector2(14, 14) * _unit))
	for b: Vector2 in boats:
		_stamp("boat", to_screen(b), 20.0 * _unit)
	if _mpp < 9.0: # thu nhỏ quá thì trạm chồng lên nhau
		for q: Vector2 in stops:
			if area.has_point(to_screen(q)):
				_stamp("stop", to_screen(q), 15.0 * _unit)
	for q: Vector2 in atms:
		if area.has_point(to_screen(q)):
			_stamp("atm", to_screen(q), 16.0 * _unit)
	for b: Array in buses:
		if area.has_point(to_screen(b[0])):
			MiniMap.bus_mark(_over, to_screen(b[0]), b[1], _unit)
	for g: Array in MiniMap.huddle(cars, 19.0 * _unit * _mpp):
		var c: Vector2 = g[0]
		if area.has_point(to_screen(c)):
			_stamp("car", to_screen(c), 17.0 * _unit)
			MiniMap.count_tag(_over, to_screen(c), g[1], _unit)
	# Tên địa danh: chỗ nào chật thì thử bốn phía, vẫn chật thì bỏ (thu gần sẽ hiện).
	var px := roundi(14 * _unit)
	for p: Array in places:
		var s := to_screen(p[1])
		if not area.has_point(s):
			continue
		var w := _font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		for o: Vector2 in [Vector2(11 * _unit, -w.y * 0.5), Vector2(-11 * _unit - w.x, -w.y * 0.5), Vector2(-w.x * 0.5, -w.y - 9 * _unit), Vector2(-w.x * 0.5, 9 * _unit)]:
			var box := Rect2(s + o, w)
			if taken.any(func(t: Rect2) -> bool: return t.intersects(box)):
				continue
			taken.append(box)
			_write(p[0], box.position + Vector2(0, _font.get_ascent(px)), px, Color(1.0, 0.9, 0.95))
			break
	if _mpp < 2.2:
		_street_names(taken)
	if map.goal != Vector2.INF:
		_stamp("goal", to_screen(map.goal) - Vector2(0, 15 * _unit), 36.0 * _unit)
	_stamp("me", to_screen(self_at), 26.0 * _unit, -self_yaw)
	# Thước tỉ lệ góc dưới phải.
	var want := 160.0 * _unit * _mpp
	var bar := 1.0
	for b: float in [20.0, 50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0]:
		if b <= want:
			bar = b
	var e := size - Vector2(24, 28) * _unit
	var a := e - Vector2(bar / _mpp, 0)
	_over.draw_line(a, e, Color.WHITE, 2.0 * _unit)
	for q: Vector2 in [a, e]:
		_over.draw_line(q - Vector2(0, 5 * _unit), q + Vector2(0, 5 * _unit), Color.WHITE, 2.0 * _unit)
	_write("%d m" % bar if bar < 1000.0 else "%d km" % (bar / 1000.0), a - Vector2(0, 9 * _unit), px, Color.WHITE)


## Tên phố nằm dọc theo đường, mỗi phố một lần trong khung nhìn.
func _street_names(taken: Array[Rect2]) -> void:
	var px := roundi(13 * _unit)
	var done := {}
	var room := Rect2(Vector2.ZERO, size).grow(-30.0 * _unit)
	for l: Array in map.lines:
		if l[3] == "" or done.has(l[3]):
			continue
		var pts: PackedVector2Array = l[0]
		var w := _font.get_string_size(l[3], HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		for i in range(1, pts.size()):
			var a := to_screen(pts[i - 1])
			var b := to_screen(pts[i])
			var m := (a + b) * 0.5
			if a.distance_to(b) < 6.0 or not room.has_point(m):
				continue
			var turn := (b - a).angle()
			if absf(turn) > PI * 0.5:
				turn += PI
			var hull := Rect2(m, Vector2.ZERO)
			for q: Vector2 in [Vector2(-w.x, -w.y), Vector2(w.x, -w.y), w, Vector2(-w.x, w.y)]:
				hull = hull.expand(m + (q * 0.5).rotated(turn))
			if taken.any(func(t: Rect2) -> bool: return t.intersects(hull)):
				continue
			taken.append(hull)
			done[l[3]] = true
			_over.draw_set_transform(m, turn)
			_write(l[3], Vector2(-w.x * 0.5, _font.get_ascent(px) - w.y * 0.5), px, Color(0.93, 0.93, 0.98))
			_over.draw_set_transform(Vector2.ZERO)
			break
