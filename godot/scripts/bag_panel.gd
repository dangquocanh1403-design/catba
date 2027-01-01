class_name BagPanel
extends Control
## Bảng balo: 20 ô bên trái, chi tiết món đang chọn bên phải. Đứng ở quầy phát đồ thì có thêm dãy đồ của quầy phía trên.
## Kéo thả để xếp lại ô, kéo ra ngoài bảng để bỏ xuống đất, bấm đúp để dùng, phím mũi tên và Enter cũng được.

const COLS := 5
const CELL := 82.0
const GAP := 8.0
const PAD := 22.0
const SIDE := 292.0
const HEAD := 62.0
const BACK := Color(0.055, 0.075, 0.11, 0.94)
const SLOT := Color(1, 1, 1, 0.065)
const EDGE := Color(1, 1, 1, 0.10)
const TEAL := Color("7feadf")
const TEXT := Color("eef4f7")
const SOFT := Color(0.80, 0.87, 0.92, 0.72)
const BARS := {"health": Color("ff6b7d"), "stamina": Color("7feadf"), "food": Color("ffbe5c"), "drink": Color("6cbcff")}

var world: BagWorld
var stand := {} # quầy đang mở, rỗng nếu chỉ mở balo
var chosen := 0
var hover := -99 # -99: chuột không ở ô nào
var _u := 1.0
var _cells: Array[Cell] = []
var _shelf: Array[Cell] = []
var _use: Button
var _drop_one: Button
var _drop_all: Button
var _note: Label
var _font: Font


## Một ô đồ. index >= 0: ô của balo; index < 0: món của quầy (-1 - thứ tự).
class Cell extends Control:
	var panel: BagPanel
	var index := 0

	func _init(p: BagPanel, i: int) -> void:
		panel = p
		index = i
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_entered.connect(func() -> void: panel._hover(index))
		mouse_exited.connect(func() -> void: panel._hover(-99))

	func item() -> Dictionary:
		if index < 0:
			var goods: Array = panel.stand.get("items", [])
			return {"id": goods[-1 - index], "n": 0} if -1 - index < goods.size() else {}
		var s: Variant = panel.world.bag.slots[index]
		return s if s != null else {}

	func _draw() -> void:
		var u := panel._u
		var r := Rect2(Vector2.ZERO, size)
		var s := item()
		var on := index == panel.chosen and index >= 0
		var hot := index == panel.hover
		panel._round(self, r, 9.0 * u, Color(SLOT, 0.15) if hot else SLOT, TEAL if on else EDGE, (2.0 if on else 1.0) * u)
		if s.is_empty():
			return
		var pad := 7.0 * u
		draw_texture_rect(Items.icon(s.id), r.grow(-pad), false)
		if index < 0: # giá bán
			var f := panel._font
			var px := roundi(12.0 * u)
			var cost := Wallet.vnd(int(Items.LIST[s.id].price))
			panel._round(self, Rect2(3.0 * u, size.y - 20.0 * u, size.x - 6.0 * u, 17.0 * u), 5.0 * u, Color(0.03, 0.05, 0.08, 0.85), Color.TRANSPARENT, 0.0)
			draw_string(f, Vector2(0, size.y - 7.0 * u), cost, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, Color("8df0b0"))
		if s.n > 1:
			var f := panel._font
			var px := roundi(15.0 * u)
			var w := f.get_string_size(str(int(s.n)), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var tag := Rect2(size.x - w - 12.0 * u, size.y - 22.0 * u, w + 9.0 * u, 19.0 * u)
			panel._round(self, tag, 6.0 * u, Color(0.03, 0.05, 0.08, 0.85), Color.TRANSPARENT, 0.0)
			draw_string(f, tag.position + Vector2(4.5 * u, 15.0 * u), str(int(s.n)), HORIZONTAL_ALIGNMENT_LEFT, -1, px, TEXT)
		if index >= 0 and (panel.world.bag.worn == s.id or panel.world.bag.held == s.id):
			draw_circle(Vector2(12.0, 12.0) * u, 5.0 * u, TEAL)

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if index < 0:
			panel._get_one(index)
		else:
			panel._choose(index)
			if mb.double_click:
				panel._on_use()

	func _get_drag_data(_at: Vector2) -> Variant:
		var s := item()
		if s.is_empty():
			return null
		var pic := TextureRect.new()
		pic.texture = Items.icon(s.id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.size = size
		pic.position = -size * 0.5
		var c := Control.new()
		c.add_child(pic)
		set_drag_preview(c)
		return {"slot": index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("slot") and index >= 0

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if data.slot < 0:
			panel._get_one(data.slot)
		else:
			panel.world.bag.move(data.slot, index)
			panel._choose(index)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = get_theme_default_font()
	for i in Bag.SLOTS:
		var c := Cell.new(self, i)
		_cells.append(c)
		add_child(c)
	_use = _button(_on_use)
	_drop_one = _button(func() -> void: _on_drop(1))
	_drop_all = _button(func() -> void: _on_drop(9999))
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.add_theme_color_override("font_color", SOFT)
	add_child(_note)
	world.bag.changed.connect(refresh)


func _button(action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	add_child(b)
	return b


## Khung bảng, canh giữa màn hình nhưng né minimap và bốn thanh ở lề trái.
func frame() -> Rect2:
	var w := PAD * 3.0 + COLS * CELL + (COLS - 1) * GAP + SIDE
	var rows := Bag.SLOTS / COLS
	var h := HEAD + rows * CELL + (rows - 1) * GAP + PAD + 34.0
	if not stand.is_empty():
		h += CELL + 58.0
	var area := size
	var left := maxf((area.x - w * _u) * 0.5, minf(world.hud.map.position.x + world.hud.map.size.x + 18.0 * _u, area.x - w * _u - 8.0))
	return Rect2(Vector2(left, maxf((area.y - h * _u) * 0.5, 6.0)).round(), Vector2(w, h) * _u)


func fit(_area: Vector2) -> void:
	refresh()


func opened() -> void:
	hover = -99
	refresh()


## Khi mở quầy, dãy đồ của quầy chiếm trọn hàng trên nên phần chi tiết lùi xuống.
func _lower() -> float:
	return 0.0 if stand.is_empty() else CELL + 58.0


func refresh() -> void:
	if not is_visible_in_tree():
		return
	size = get_viewport().get_visible_rect().size
	_u = clampf(minf(size.y / 900.0, size.x / 1200.0), 0.6, 3.0)
	for c in _shelf:
		c.queue_free()
	_shelf.clear()
	var f := frame()
	var at := f.position + Vector2(PAD, HEAD) * _u
	if not stand.is_empty():
		for i in stand.items.size():
			var c := Cell.new(self, -1 - i)
			c.position = at + Vector2(i * (CELL + GAP), 0) * _u
			c.size = Vector2.ONE * CELL * _u
			add_child(c)
			_shelf.append(c)
		at.y += (CELL + 58.0) * _u
	for i in _cells.size():
		_cells[i].position = at + Vector2(i % COLS, i / COLS) * (CELL + GAP) * _u
		_cells[i].size = Vector2.ONE * CELL * _u
		_cells[i].queue_redraw()
	_details(f)
	queue_redraw()


func _shown() -> Dictionary:
	return _shelf[-1 - hover].item() if hover < 0 and hover > -99 and -1 - hover < _shelf.size() else _cells[chosen].item()


func _details(f: Rect2) -> void:
	var s := _shown()
	var mine := not s.is_empty() and not (hover < 0 and hover > -99)
	var x := f.end.x - (SIDE + PAD) * _u
	var w := SIDE * _u
	_note.visible = not s.is_empty()
	for b: Button in [_use, _drop_one, _drop_all]:
		b.visible = mine
	if s.is_empty():
		return
	_note.text = Items.LIST[s.id].note
	_note.add_theme_font_size_override("font_size", roundi(15.0 * _u))
	_note.position = Vector2(x, f.position.y + (HEAD + _lower() + 180.0) * _u)
	_note.size = Vector2(w, 46.0 * _u)
	if not mine:
		return
	var y := f.end.y - 20.0 * _u
	var on: bool = world.bag.worn == s.id or world.bag.held == s.id
	_use.text = "Cất vào balo" if on else Items.verb(s.id)
	_drop_one.text = "Bỏ xuống" if s.n == 1 else "Bỏ 1"
	_drop_all.text = "Bỏ cả %d" % int(s.n)
	_drop_all.visible = s.n > 1
	_place(_use, Rect2(x, y - 88.0 * _u, w, 44.0 * _u), TEAL, Color("0b1a1e"))
	var half := (w - GAP * _u) * 0.5
	_place(_drop_one, Rect2(x, y - 34.0 * _u, half if s.n > 1 else w, 36.0 * _u), Color(1, 1, 1, 0.10), TEXT)
	_place(_drop_all, Rect2(x + half + GAP * _u, y - 34.0 * _u, half, 36.0 * _u), Color(1, 1, 1, 0.10), TEXT)


func _place(b: Button, r: Rect2, fill: Color, ink: Color) -> void:
	b.position = r.position
	b.size = r.size
	b.add_theme_font_size_override("font_size", roundi(17.0 * _u))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ink)
	for q: Array in [["normal", 0.0], ["hover", 0.18], ["pressed", -0.12]]:
		var st := StyleBoxFlat.new()
		st.bg_color = fill.lightened(q[1]) if fill.a == 1.0 and q[1] >= 0.0 else (fill.darkened(-q[1]) if fill.a == 1.0 else Color(fill, fill.a + float(q[1]) * 0.6))
		st.set_corner_radius_all(roundi(8.0 * _u))
		b.add_theme_stylebox_override(q[0], st)


func _round(on: CanvasItem, r: Rect2, radius: float, fill: Color, edge: Color, width: float) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.set_corner_radius_all(roundi(radius))
	st.set_border_width_all(ceili(width))
	st.border_color = edge
	on.draw_style_box(st, r)


func _draw() -> void:
	var f := frame()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))
	_round(self, f, 16.0 * _u, BACK, EDGE, 1.0)
	var y := f.position.y + 40.0 * _u
	var x := f.position.x + PAD * _u
	draw_texture_rect(Items.icon("balo"), Rect2(x - 4.0 * _u, y - 29.0 * _u, 40.0 * _u, 40.0 * _u), false)
	var title := "BALO" if stand.is_empty() else str(stand.name).to_upper()
	_say(Vector2(x + 44.0 * _u, y), title, 22.0, TEXT)
	var used := "%d / %d món" % [world.bag.total(), Bag.CAPACITY]
	var close := "%s hoặc Esc: đóng" % world.key_open()
	if stand.is_empty():
		_say(Vector2(x + 122.0 * _u, y), used, 15.0, SOFT)
	else:
		var y2 := y + (CELL + 58.0) * _u
		_say(Vector2(x, y2 - 4.0 * _u), "BALO CỦA BẠN   " + used, 16.0, TEXT)
	var cw := _font.get_string_size(close, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(14.0 * _u)).x
	_say(Vector2(f.end.x - PAD * _u - cw, y), close, 14.0, SOFT)
	var tip := ("Bấm vào món của quầy để mua.  Tiền mặt %s, tài khoản %s" % [Wallet.vnd(Wallet.me.cash), Wallet.vnd(Wallet.me.bank)] if Wallet.me else "Bấm vào món của quầy để mua.") if not stand.is_empty() else "Bấm đúp: dùng.  Kéo thả: xếp lại, kéo ra ngoài bảng: bỏ xuống đất."
	_say(Vector2(x, f.end.y - 18.0 * _u), tip, 14.0, SOFT)
	var s := _shown()
	var sx := f.end.x - (SIDE + PAD) * _u
	var top := f.position.y + (HEAD + _lower()) * _u
	if s.is_empty():
		_say(Vector2(sx, top + 30.0 * _u), "Ô trống", 17.0, SOFT)
		return
	var it: Dictionary = Items.LIST[s.id]
	_round(self, Rect2(sx, top, SIDE * _u, 142.0 * _u), 12.0 * _u, Color(1, 1, 1, 0.045), Color.TRANSPARENT, 0.0)
	draw_texture_rect(Items.icon(s.id), Rect2(sx + (SIDE - 130.0) * 0.5 * _u, top + 6.0 * _u, 130.0 * _u, 130.0 * _u), false)
	_say(Vector2(sx, top + 171.0 * _u), it.name, 20.0, TEXT)
	var ey := top + 246.0 * _u
	for e: Array in Items.EFFECTS:
		if it.has(e[0]):
			_say(Vector2(sx, ey), e[1], 15.0, SOFT)
			var bar := Rect2(sx + 78.0 * _u, ey - 9.0 * _u, 150.0 * _u, 7.0 * _u)
			_round(self, bar, 3.5 * _u, Color(1, 1, 1, 0.10), Color.TRANSPARENT, 0.0)
			_round(self, Rect2(bar.position, Vector2(maxf(bar.size.x * float(it[e[0]]) / 100.0, 7.0 * _u), bar.size.y)), 3.5 * _u, BARS[e[0]], Color.TRANSPARENT, 0.0)
			_say(Vector2(sx + 238.0 * _u, ey), "+%d" % it[e[0]], 15.0, TEXT)
			ey += 23.0 * _u


func _say(at: Vector2, text: String, px: float, color: Color) -> void:
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px * _u), color)


func _hover(i: int) -> void:
	hover = i
	for c: Cell in _cells + _shelf:
		c.queue_redraw()
	_details(frame())
	queue_redraw()


func _choose(i: int) -> void:
	chosen = i
	refresh()


func _get_one(index: int) -> void:
	var id: String = stand.items[-1 - index]
	if Items.LIST[id].stack == 1 and world.bag.count(id) > 0:
		world.hud.say("Bạn đã có %s rồi." % Items.title(id).to_lower(), 2.0)
	elif world.bag.total() >= Bag.CAPACITY:
		world.hud.say("Balo đầy rồi, chỉ đựng được %d món." % Bag.CAPACITY, 2.5)
	elif Wallet.me == null or Wallet.me.pay(int(Items.LIST[id].price), Items.title(id), "", id):
		world.bag.add(id, 1)
		world.hud.say("Đã mua 1 %s, %s" % [Items.title(id).to_lower(), Wallet.vnd(int(Items.LIST[id].price))], 1.5)


func _on_use() -> void:
	world.use(chosen)


func _on_drop(n: int) -> void:
	world.drop(chosen, n)


## Thả đồ ra ngoài khung bảng: bỏ cả ô xuống đất.
func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("slot") and data.slot >= 0 and not frame().has_point(at)


func _drop_data(_at: Vector2, data: Variant) -> void:
	world.drop(data.slot, 9999)


func _gui_input(event: InputEvent) -> void:
	accept_event() # chuột trên bảng không xoay camera phía sau


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	if event.is_action_pressed("balo") or event.is_action_pressed("nhat_do"):
		world.hud.close_modal()
		get_viewport().set_input_as_handled()
		return
	var step: int = {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -COLS, KEY_DOWN: COLS}.get((event as InputEventKey).keycode, 0)
	if step != 0:
		_choose(posmod(chosen + step, Bag.SLOTS))
	elif (event as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER] and not event.is_echo():
		_on_use()
	else:
		return
	get_viewport().set_input_as_handled()
