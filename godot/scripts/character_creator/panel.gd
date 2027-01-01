class_name CreatorPanel
extends Control
## Giao diện của màn hình tạo nhân vật: danh mục trái, lựa chọn phải, nút dưới. Chỉ vẽ và gọi CharCreator; dữ liệu nằm ở creator.look.
## Ảnh nhỏ của từng món chụp từ chính mô hình 3D trong game (tools/nhan_vat/chup_anh_nho.gd).

const THUMB := "res://characters/thumbs/%s/%s.webp"
const FACE_TABS := ["Mẫu mặt", "Hình dạng", "Trán", "Gò má", "Xương hàm, cằm", "Mắt", "Lông mày", "Mũi", "Miệng", "Tai"]
const PK_VIEW := {"mu": "toc", "kinh": "mat", "tai": "tai", "khau_trang": "mat", "day_co": "tren", "mat_day": "tren", "dong_ho": "co_tay", "vong_tay": "co_tay_phai", "nhan": "co_tay", "tui": "tui", "khan": "tren"}
const QA_VIEW := {"ao": "tren", "quan": "duoi", "dam": "than", "giay": "chan"}
const RIGHT := 430.0
const LEFT := 226.0

var creator: CharCreator
var _tab := {} # bước -> thẻ con đang mở
var _unit := 1.0
var _side: VBoxContainer
var _body: VBoxContainer
var _tabs: HFlowContainer
var _title: Label
var _scroll: ScrollContainer
var _next: Button
var _undo: Button
var _clips := {}
var _ask: Control
var _steps: Array[Button] = []
var _ink := -1 # hình xăm đang chỉnh (thứ tự trong look.tattoos)
var _held := false
var _bill: VBoxContainer # hóa đơn, chỉ có khi ở cửa hàng


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	rebuild()


func _u(x: float) -> float:
	return roundf(x * _unit)


func rebuild() -> void:
	var area := get_viewport_rect().size
	size = area
	_unit = clampf(minf(area.y / 900.0, area.x / 1500.0), 0.55, 3.0)
	theme = _style()
	_ask = null
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var m := _u(22)
	# bên trái
	var left := _card()
	left.position = Vector2(m, m)
	left.size = Vector2(_u(LEFT), 0)
	add_child(left)
	_side = _column(6)
	left.add_child(_side)
	var shop: Array = CharCreator.SHOPS.get(creator.mode, ["Sửa nhân vật" if creator.mode == "nguoi" else "Tạo nhân vật", "Cát Bà Life RP"])
	_side.add_child(_label(shop[0], 25 if String(shop[0]).length() < 14 else 21, CharCreator.INK))
	_side.add_child(_label(shop[1], 13, CharCreator.TEAL))
	_side.add_child(_gap(8))
	_steps.clear()
	for i in creator.steps.size():
		var b := _button("%d   %s" % [i + 1, creator.steps[i][1]])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.custom_minimum_size.y = _u(42)
		b.pressed.connect(func() -> void:
			Sounds.play("ui_bam", "GiaoDien")
			creator.go(i))
		_side.add_child(b)
		_steps.append(b)
	_side.add_child(_gap(8))
	var help := _label("Kéo chuột để xoay, lăn chuột để phóng to. Ctrl+Z để hoàn tác.", 13, CharCreator.DIM)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(help)
	if creator.mode == "nguoi":
		var tip := _label("Muốn đổi tóc, quần áo, phụ kiện, hình xăm thì tới Quốc Barber, Quốc Store, Quốc Tattoo trên Phố Cát Bà.", 13, CharCreator.TEAL)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_side.add_child(tip)
	_bill = null
	if creator.is_shop():
		_side.add_child(_gap(6))
		_bill = _column(4)
		_side.add_child(_bill)
	# bên phải
	var right := _card()
	right.size = Vector2(_u(RIGHT), area.y - m * 2 - _u(76))
	right.position = Vector2(area.x - right.size.x - m, m)
	add_child(right)
	var col := _column(10)
	right.add_child(col)
	_title = _label("", 21, CharCreator.INK)
	col.add_child(_title)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", int(_u(6)))
	_tabs.add_theme_constant_override("v_separation", int(_u(6)))
	col.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", int(_u(14)))
	_scroll.add_child(pad)
	_body = _column(8)
	pad.add_child(_body)
	# bên dưới
	var bar := _card()
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(_u(8)))
	bar.add_child(row)
	for e: Array in [["⟲", "Xoay trái (A)", -1.0], ["⟳", "Xoay phải (D)", 1.0]]:
		var b := _button("Xoay trái" if e[2] < 0 else "Xoay phải")
		b.tooltip_text = e[1]
		b.button_down.connect(creator.turn.bind(e[2]))
		b.button_up.connect(creator.turn.bind(0.0))
		row.add_child(b)
	for e: Array in [["Mặt", "mat"], ["Nửa người", "tren"], ["Cả người", "than"], ["Sau lưng", "lung"]]:
		var b := _button(e[0])
		b.pressed.connect(func() -> void:
			creator.aim(e[1])
			if e[1] == "lung":
				creator._aim = [0.455, 5.3])
		row.add_child(b)
	var moves := OptionButton.new()
	moves.custom_minimum_size.y = _u(34)
	moves.tooltip_text = "Xem quần áo, tóc lúc cử động"
	var ids: Array[String] = []
	for c: Array in CharCreator.CLIPS:
		if creator._anim.has_animation(c[0]):
			moves.add_item(c[1])
			ids.append(c[0])
			if c[0] == creator.clip:
				moves.select(ids.size() - 1)
	moves.item_selected.connect(func(i: int) -> void: creator.play(ids[i]))
	row.add_child(moves)
	row.add_child(_line())
	_undo = _button("Hoàn tác")
	_undo.pressed.connect(creator.undo)
	row.add_child(_undo)
	var again := _button("Đặt lại")
	again.tooltip_text = "Đưa mục đang mở về mặc định"
	again.pressed.connect(creator.reset)
	row.add_child(again)
	var dice := _button("Ngẫu nhiên")
	dice.pressed.connect(creator.shuffle)
	row.add_child(dice)
	row.add_child(_line())
	var back := _button("Ra khỏi tiệm" if creator.is_shop() else "Quay lại")
	back.pressed.connect(func() -> void:
		if creator.step > 0 and not creator.is_shop():
			creator.go(creator.step - 1)
		elif creator._can_quit:
			creator.cancel())
	row.add_child(back)
	_next = _button("Tiếp theo")
	_bright(_next)
	_next.pressed.connect(func() -> void:
		if creator.step < creator.steps.size() - 1:
			creator.go(creator.step + 1)
		else:
			ask())
	row.add_child(_next)
	var fin := _button("Thanh toán" if creator.is_shop() else "Hoàn tất")
	if creator.is_shop():
		_bright(fin)
	fin.pressed.connect(ask)
	row.add_child(fin)
	bar.reset_size()
	var free_x := area.x - m
	bar.position = Vector2(maxf(free_x - bar.get_combined_minimum_size().x, m), area.y - bar.get_combined_minimum_size().y - m)
	if creator.is_node_ready() or creator.panel == self:
		show_step()


func show_step() -> void:
	if _body == null:
		return
	for i in _steps.size():
		_steps[i].set_pressed_no_signal(i == creator.step)
	if creator.is_shop():
		_next.visible = false
	var last := creator.step == creator.steps.size() - 1
	_next.text = "Vào game" if last else "Tiếp theo"
	_title.text = creator.steps[creator.step][1]
	_ink = -1
	refresh(true)


## Vẽ lại các lựa chọn cho khớp creator.look. `top`: cuộn về đầu.
func refresh(top := false) -> void:
	var at := _scroll.scroll_vertical
	for box: Container in [_body, _tabs]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_undo.disabled = creator._undo.is_empty()
	_show_bill()
	match creator.steps[creator.step][0]:
		"gioi": _gender_page()
		"mat": _face_page()
		"toc": _hair_page()
		"dang": _body_page()
		"xam": _ink_page()
		"phu_kien": _wear_page("nhom_phu_kien", "pk_%s", "accessories", PK_VIEW)
		"quan_ao": _wear_page("nhom_quan_ao", "qa_%s_" + String(creator.look.gender), "clothing", QA_VIEW)
	if top:
		_scroll.scroll_vertical = 0
	else:
		await get_tree().process_frame
		if is_instance_valid(_scroll):
			_scroll.scroll_vertical = at


## Dãy thẻ con; trả về mã thẻ đang mở. `list`: [[mã, tên], ...]
func _tab_row(list: Array, on_pick := Callable()) -> String:
	var key: String = creator.steps[creator.step][0]
	var now: String = _tab.get(key, list[0][0])
	if not list.any(func(e: Array) -> bool: return e[0] == now):
		now = list[0][0]
	for e: Array in list:
		var b := _button(e[1])
		b.toggle_mode = true
		b.set_pressed_no_signal(e[0] == now)
		b.add_theme_font_size_override("font_size", int(_u(14)))
		b.pressed.connect(func() -> void:
			_tab[key] = e[0]
			Sounds.play("ui_bam", "GiaoDien")
			if on_pick.is_valid():
				on_pick.call(e[0])
			refresh(true))
		_tabs.add_child(b)
	return now


# ---------- các mục ----------

func _gender_page() -> void:
	_heading("Tên hiển thị")
	var edit := LineEdit.new()
	edit.text = creator.look.name
	edit.placeholder_text = CharStore.display_name({})
	edit.max_length = CharStore.NAME_MAX
	edit.custom_minimum_size.y = _u(38)
	edit.focus_entered.connect(creator.remember)
	_body.add_child(edit)
	var bad := _label("", 14, Color("ff9a8a"))
	bad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(bad)
	var tell := func() -> void:
		bad.text = CharStore.name_error(edit.text)
		bad.visible = bad.text != ""
	tell.call()
	edit.text_changed.connect(func(t: String) -> void:
		creator.look["name"] = t
		tell.call())
	edit.text_submitted.connect(func(_t: String) -> void: edit.release_focus())
	_heading("Giới tính")
	_note("Chọn giới tính trước. Mẫu mặt, tóc và quần áo sẽ theo lựa chọn này.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(_u(12)))
	_body.add_child(row)
	for g: Array in [["nam", "NAM"], ["nu", "NỮ"]]:
		var b := _tile("gioi_tinh", g[0], g[1], creator.look.gender == g[0], Vector2(178, 420))
		b.pressed.connect(func() -> void:
			Sounds.play("ui_bam", "GiaoDien")
			creator.set_gender(g[0])
			refresh())
		row.add_child(b)
	var all := _button("Ngẫu nhiên cả người")
	all.pressed.connect(creator.shuffle)
	_body.add_child(all)


func _face_page() -> void:
	var list: Array = FACE_TABS.map(func(n: String) -> Array: return [n, n])
	list.append(["da", "Màu da"])
	var now := _tab_row(list, func(id: String) -> void: creator.aim("tai" if id == "Tai" else "mat"))
	var look := creator.look
	match now:
		"Mẫu mặt":
			_note("Chọn một khuôn mặt gần ý rồi chỉnh tiếp từng nét ở các thẻ trên.")
			_grid("mat_" + String(look.gender), look.face_preset, func(it: Dictionary) -> void:
				look.face_preset = it.id
				look.face = (it.net as Dictionary).duplicate()
				look.skin_color = it.da
				look.eye_color = it.mat
				look.brow = it.may)
		"da":
			_colours("Màu da", CharLook.SKINS, look.skin_color, func(c: String) -> void: look.skin_color = c)
		_:
			if now == "Lông mày":
				_grid("may", look.brow, func(it: Dictionary) -> void: look.brow = it.id)
				_colours("Màu lông mày", CharLook.HAIRS, look.brow_color, func(c: String) -> void: look.brow_color = c, "Theo màu tóc")
			if now == "Mắt":
				_colours("Màu mắt", CharLook.EYES, look.eye_color, func(c: String) -> void: look.eye_color = c)
			for g: Array in CharLook.FACE:
				if g[0] == now:
					for k: Array in g[1]:
						_shape(k, "face")


func _hair_page() -> void:
	var look := creator.look
	var list := [["toc", "Kiểu tóc"], ["mau", "Màu tóc"]]
	if look.gender == "nam":
		list.append(["rau", "Râu"])
	match _tab_row(list, func(id: String) -> void: creator.aim("mat" if id == "rau" else "toc")):
		"toc":
			_grid("toc_" + String(look.gender), look.hairstyle, func(it: Dictionary) -> void: look.hairstyle = it.id)
		"mau":
			_colours("Màu tóc" + _cost(StylePrice.DYE), CharLook.HAIRS, look.hair_color, func(c: String) -> void: look.hair_color = c)
			_colours("Nhuộm ngọn" + _cost(StylePrice.TIP), CharLook.HAIRS, look.hair_tip, func(c: String) -> void: look.hair_tip = c, "Không nhuộm")
		"rau":
			_grid("rau", look.beard, func(it: Dictionary) -> void: look.beard = it.id)
			_colours("Màu râu" + _cost(StylePrice.BEARD_DYE), CharLook.HAIRS, look.beard_color, func(c: String) -> void: look.beard_color = c, "Theo màu tóc")


func _body_page() -> void:
	for g: Array in CharLook.BODY:
		_heading(g[0])
		for k: Array in g[1]:
			if k.size() < 4 or k[3] == creator.look.gender:
				_shape(k, "body")


func _ink_page() -> void:
	var look := creator.look
	var zones: Array = CharLook.items("vung_xam").map(func(z: Dictionary) -> Array:
		var n: int = look.tattoos.filter(func(t: Dictionary) -> bool: return t.zone == z.id).size()
		return [z.id, z.ten if n == 0 else "%s (%d)" % [z.ten, n]])
	var bare := func(id: String) -> void:
		_ink = -1
		creator.aim(id)
	var zone := _tab_row(zones, bare)
	var mine: Array[int] = []
	for i in look.tattoos.size():
		if look.tattoos[i].zone == zone:
			mine.append(i)
	if not mine.is_empty():
		_heading("Đang xăm ở đây")
		for i in mine:
			var t: Dictionary = look.tattoos[i]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", int(_u(8)))
			var b := _button(CharLook.item("hinh_xam", t.id).ten)
			b.toggle_mode = true
			b.set_pressed_no_signal(i == _ink)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				_ink = -1 if _ink == i else i
				refresh())
			row.add_child(b)
			var off := _button("Xóa")
			off.pressed.connect(func() -> void:
				creator.remember()
				look.tattoos.remove_at(i)
				_ink = -1
				creator.touched()
				refresh())
			row.add_child(off)
			_body.add_child(row)
			if i == _ink:
				for e: Array in [["Cỡ", "size", 0.5, 2.0], ["Dời ngang", "x", -0.25, 0.25], ["Dời dọc", "y", -0.2, 0.2], ["Xoay", "turn", -180.0, 180.0]]:
					_slide(e[0], float(t.get(e[1], 1.0 if e[1] == "size" else 0.0)), e[2], e[3], func(v: float) -> void: t[e[1]] = v)
	if creator.is_shop():
		_note("Hình càng to càng đắt, hình màu thêm tiền. Dời, xoay hoặc phóng to hình đã xăm tính tiền dặm lại; xóa hình cũ tính tiền bắn laser.")
	_heading("Thêm hoặc bỏ hình")
	var grid := _cells(3 if creator.is_shop() else 4) # ở tiệm có nhãn giá nên ô to hơn
	for h: Dictionary in CharLook.designs(zone):
		var on := mine.filter(func(i: int) -> bool: return look.tattoos[i].id == h.id)
		var b := _tile("", "", h.ten, not on.is_empty(), Vector2(118, 134) if creator.is_shop() else Vector2(86, 104), load("res://characters/" + String(h.anh)), _ink_tag(zone, h.id))
		b.pressed.connect(func() -> void:
			if on.is_empty() and look.tattoos.size() >= CharStore.MAX_INK:
				return
			Sounds.play("ui_bam", "GiaoDien")
			creator.remember()
			if on.is_empty():
				look.tattoos.append({"zone": zone, "id": h.id, "size": 1.0, "x": 0.0, "y": 0.0, "turn": 0.0})
				_ink = look.tattoos.size() - 1
			else:
				look.tattoos.remove_at(on[0])
				_ink = -1
			creator.touched()
			refresh())
		grid.add_child(b)


## Phụ kiện và quần áo: mỗi ô một thẻ, chọn món, màu, hoa văn.
func _wear_page(groups: String, key: String, store: String, views: Dictionary) -> void:
	var look := creator.look
	var worn: Dictionary = look[store]
	var list: Array = CharLook.items(groups).map(func(g: Dictionary) -> Array: return [g.id, g.ten])
	if store == "clothing" and look.gender == "nam":
		list = list.map(func(e: Array) -> Array: return [e[0], {"quan": "Quần", "dam": "Bộ liền"}.get(e[0], e[1])])
	var slot := _tab_row(list, func(id: String) -> void: creator.aim(views.get(id, "than")))
	var on: Dictionary = worn.get(slot, {})
	if store == "clothing" and worn.has("dam") and slot in ["ao", "quan"]:
		_note("Đang mặc đầm hoặc bộ liền. Chọn một món ở đây thì bộ liền được cởi ra.")
	_grid(key % slot, on.get("id", ""), func(it: Dictionary) -> void:
		if it.is_empty():
			worn.erase(slot)
			return
		var mine := StylePrice.owned(creator.closet, slot, it.id) if creator.is_shop() else {}
		worn[slot] = {"id": it.id} if mine.is_empty() else mine # đã mua thì lấy đúng màu đã mua
		if slot == "mat_day" and not worn.has("day_co"): # mặt dây phải có dây để đeo
			worn.day_co = {"id": "day_manh", "color": it.get("mau", "d9b25a")}
		if store == "clothing":
			if slot == "dam":
				worn.erase("ao")
				worn.erase("quan")
			elif slot in ["ao", "quan"] and worn.has("dam"):
				worn.erase("dam")
				var other := "quan" if slot == "ao" else "ao"
				if not worn.has(other):
					worn[other] = CharLook.fresh(look.gender).clothing[other]
		, "Không mặc" if store == "clothing" else "Không đeo")
	if on.is_empty():
		return
	var it := CharLook.item(key % slot, on.id)
	if it.has("hoa"):
		_heading("Hoa văn")
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", int(_u(6)))
		flow.add_theme_constant_override("v_separation", int(_u(6)))
		for p: Dictionary in CharLook.items("hoa_van"):
			var b := _button(p.ten)
			b.toggle_mode = true
			b.set_pressed_no_signal(on.get("pattern", "") == p.id)
			b.pressed.connect(_change.bind(func() -> void:
				if p.id == "":
					on.erase("pattern")
				else:
					on.pattern = p.id))
			flow.add_child(b)
		_body.add_child(flow)
	_colours("Màu", CharLook.DYES if store == "clothing" or slot in ["mu", "tui", "khan", "khau_trang"] else ["d9b25a", "c9ccd1", "b87355", "17181a", "f2f1ed", "6b4a2f", "7a1f2a", "2f5f9e"], on.get("color", ""), func(c: String) -> void:
		if c == "":
			on.erase("color")
		else:
			on.color = c, "Màu gốc")
	if on.get("pattern", "") != "":
		_colours("Màu hoa văn", CharLook.DYES, on.get("color2", ""), func(c: String) -> void:
			if c == "":
				on.erase("color2")
			else:
				on.color2 = c, "Màu gốc")


# ---------- khối dựng sẵn ----------

func _change(what: Callable) -> void:
	Sounds.play("ui_bam", "GiaoDien")
	creator.remember()
	what.call()
	creator.touched()
	refresh()


func _cells(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", int(_u(8)))
	g.add_theme_constant_override("v_separation", int(_u(8)))
	_body.add_child(g)
	return g


## Lưới các món của mục `key` trong catalog. `none`: thêm ô bỏ trống, gọi pick với {}.
func _grid(key: String, now: String, pick: Callable, none := "") -> void:
	var g := _cells(3)
	if none != "":
		var b := _tile("", "", none, now == "", Vector2(118, 134))
		b.pressed.connect(_change.bind(pick.bind({})))
		g.add_child(b)
	for it: Dictionary in CharLook.items(key):
		var b := _tile(key, it.id, it.ten, it.id == now, Vector2(118, 134), null, _tag(key, it.id))
		b.pressed.connect(_change.bind(pick.bind(it)))
		g.add_child(b)


func _tile(key: String, id: String, text: String, on: bool, cell: Vector2, tex: Texture2D = null, tag := "") -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.custom_minimum_size = Vector2(_u(cell.x), _u(cell.y))
	b.tooltip_text = text
	b.clip_contents = true
	var path := THUMB % [key, id]
	if tex == null and key != "" and ResourceLoader.exists(path):
		tex = load(path)
	var high := _u(24)
	if tex:
		var t := TextureRect.new()
		t.texture = tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.set_anchors_preset(PRESET_FULL_RECT)
		t.offset_left = _u(4)
		t.offset_top = _u(4)
		t.offset_right = -_u(4)
		t.offset_bottom = -high
		t.mouse_filter = MOUSE_FILTER_IGNORE
		if key == "": # hình xăm: mực sẫm nên đặt trên nền màu da
			var paper := Panel.new()
			paper.add_theme_stylebox_override("panel", _flat(Color("d9bfa6"), 5))
			paper.set_anchors_preset(PRESET_FULL_RECT)
			paper.offset_left = _u(5)
			paper.offset_top = _u(5)
			paper.offset_right = -_u(5)
			paper.offset_bottom = -high
			paper.mouse_filter = MOUSE_FILTER_IGNORE
			b.add_child(paper)
		b.add_child(t)
	if tag != "": # giá ở góc trên
		var p := _label(tag, 11.5, Color("0d1a1c"))
		p.add_theme_stylebox_override("normal", _flat(CharCreator.TEAL if tag == "Đã có" else Color("ffd98a"), 5))
		p.position = Vector2(_u(4), _u(4))
		p.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(p)
	var l := _label(text, 12.5 if cell.y < 200 else 18.0, CharCreator.INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.set_anchors_preset(PRESET_BOTTOM_WIDE if tex else PRESET_FULL_RECT)
	l.offset_top = -high if tex else 0.0
	l.offset_left = _u(4)
	l.offset_right = -_u(4)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(l)
	return b


## Nhãn giá của một món trong lưới; không ở cửa hàng thì rỗng.
func _tag(key: String, id: String) -> String:
	if not creator.is_shop():
		return ""
	var from := creator._from
	if key.begins_with("toc_"):
		return "Đang để" if id == from.hairstyle else Wallet.vnd(StylePrice.cut(id))
	if key == "rau":
		return "Đang để" if id == from.beard else Wallet.vnd(StylePrice.BEARD)
	var slot := key.trim_prefix("qa_").trim_prefix("pk_").trim_suffix("_" + String(from.gender))
	var worn: Dictionary = (from.clothing as Dictionary).merged(from.accessories)
	if worn.get(slot, {}).get("id", "") == id or not StylePrice.owned(creator.closet, slot, id).is_empty():
		return "Đã có"
	return Wallet.vnd(StylePrice.of(slot, id))


func _ink_tag(zone: String, id: String) -> String:
	if not creator.is_shop():
		return ""
	if creator._from.tattoos.any(func(t: Dictionary) -> bool: return t.zone == zone and t.id == id):
		return "Đã có"
	return Wallet.vnd(StylePrice.ink(id))


func _cost(n: int) -> String:
	return "  (%s)" % Wallet.vnd(n) if creator.is_shop() else ""


func _bill_rows(into: VBoxContainer, wide: float) -> int:
	var list := creator.bill()
	for l: Array in list:
		var row := HBoxContainer.new()
		var name_ := _label(l[0], 13.5, CharCreator.INK)
		name_.size_flags_horizontal = SIZE_EXPAND_FILL
		name_.clip_text = true
		name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_.custom_minimum_size.x = _u(wide)
		row.add_child(name_)
		row.add_child(_label(Wallet.vnd(l[1]), 13.5, CharCreator.INK))
		into.add_child(row)
	return StylePrice.total(list)


func _show_bill() -> void:
	if _bill == null:
		return
	for c in _bill.get_children():
		_bill.remove_child(c)
		c.queue_free()
	_bill.add_child(_label("Hóa đơn", 15, CharCreator.TEAL))
	var sum := _bill_rows(_bill, 60)
	_bill.add_child(_label("Tổng: " + Wallet.vnd(sum), 18, Color("ffd98a")))
	if Wallet.me != null:
		_bill.add_child(_label("Tiền mặt: " + Wallet.vnd(Wallet.me.cash), 13, CharCreator.DIM))
		_bill.add_child(_label("Tài khoản: " + Wallet.vnd(Wallet.me.bank), 13, CharCreator.DIM))


## Thanh kéo của một nét mặt hay dáng: k = [mã, tên, một chiều?]
func _shape(k: Array, store: String) -> void:
	var d: Dictionary = creator.look[store]
	var one: bool = k.size() > 2 and int(k[2]) == 1
	var tail := func() -> String: return "%d cm" % roundi(creator.figure.tall * 100.0) if k[0] == "chieu_cao" else ""
	_slide(k[1], float(d.get(k[0], 0.0)), 0.0 if one else -1.0, 1.0, func(v: float) -> void:
		if absf(v) < 0.005:
			d.erase(k[0])
		else:
			d[k[0]] = v, tail)


func _slide(text: String, value: float, low: float, high: float, put: Callable, tail := Callable()) -> void:
	var box := _column(0)
	var row := HBoxContainer.new()
	var l := _label(text, 14.5, CharCreator.INK)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(l)
	var n := _label("", 13, CharCreator.DIM)
	row.add_child(n)
	box.add_child(row)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = (high - low) / 200.0
	s.custom_minimum_size.y = _u(24)
	s.scrollable = false # lăn chuột là cuộn bảng, không đổi giá trị
	s.set_value_no_signal(value)
	var write := func() -> void:
		if not is_instance_valid(n):
			return
		var t: String = tail.call() if tail.is_valid() else ""
		n.text = t if t != "" else "%d" % roundi(s.value / maxf(absf(low), absf(high)) * 100.0)
	write.call()
	s.drag_started.connect(func() -> void:
		_held = true
		creator.remember()
		_undo.disabled = false)
	s.drag_ended.connect(func(_m: bool) -> void: _held = false)
	s.value_changed.connect(func(v: float) -> void:
		if not _held:
			creator.remember()
			_undo.disabled = false
		if absf(v) < (high - low) * 0.02 and low < 0.0: # dính nhẹ ở giữa
			v = 0.0
		put.call(v)
		creator.touched()
		_show_bill()
		write.call()
		if tail.is_valid(): # chiều cao đổi sau khi dựng lại dáng
			await get_tree().process_frame
			await get_tree().process_frame
			write.call())
	box.add_child(s)
	_body.add_child(box)


func _colours(text: String, list: Array, now: String, put: Callable, none := "") -> void:
	_heading(text)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", int(_u(7)))
	flow.add_theme_constant_override("v_separation", int(_u(7)))
	_body.add_child(flow)
	if none != "":
		var b := _button(none)
		b.toggle_mode = true
		b.set_pressed_no_signal(now == "")
		b.pressed.connect(_change.bind(put.bind("")))
		flow.add_child(b)
	for c: String in list:
		var b := Button.new()
		b.custom_minimum_size = Vector2(_u(34), _u(34))
		var on := c == now
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, _flat(Color(c), 17, 3 if on or st == "hover" else 1, CharCreator.TEAL if on else Color(1, 1, 1, 0.75 if st == "hover" else 0.18)))
		b.pressed.connect(_change.bind(put.bind(c)))
		flow.add_child(b)
	var pick := ColorPickerButton.new()
	pick.text = "Màu khác"
	pick.custom_minimum_size = Vector2(_u(96), _u(34))
	pick.color = Color(now if now != "" else String(list[0]))
	pick.edit_alpha = false
	pick.get_picker().presets_visible = false
	pick.get_picker().sampler_visible = false
	pick.pressed.connect(func() -> void: creator.remember())
	pick.color_changed.connect(func(c: Color) -> void:
		put.call(c.to_html(false))
		creator.touched())
	pick.popup_closed.connect(func() -> void: refresh())
	flow.add_child(pick)


# ---------- hỏi lại trước khi xong ----------

func ask() -> void:
	unask()
	if not creator.is_shop() and CharStore.name_error(creator.look.name) != "": # tên hiển thị sai thì về chỗ gõ tên
		creator.go(0)
		return
	_ask = ColorRect.new()
	(_ask as ColorRect).color = Color(0.01, 0.012, 0.02, 0.55)
	_ask.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_ask)
	var box := _card()
	_ask.add_child(box)
	var col := _column(16)
	box.add_child(col)
	var short := false
	var same := creator.is_shop() and CharStore.clean(creator.look).hash() == creator._from.hash()
	if creator.is_shop():
		col.add_child(_label("Bạn chưa đổi gì" if same else "Thanh toán", 24, CharCreator.INK))
		var rows := _column(4)
		col.add_child(rows)
		var sum := _bill_rows(rows, 260)
		short = sum > 0 and Wallet.me != null and not Wallet.me.can_pay(sum)
		if not same:
			col.add_child(_label("Tổng: " + Wallet.vnd(sum), 20, Color("ffd98a")))
			col.add_child(_label("Không đủ tiền. Bỏ bớt món hoặc rút, chuyển thêm tiền." if short else "Toàn đồ bạn đã có, không mất tiền." if sum == 0 else "Trả bằng tiền mặt." if Wallet.me == null or Wallet.me.can_pay(sum, Wallet.CASH) else "Không đủ tiền mặt nên trừ vào tài khoản.", 14, Color("ff9a8a") if short else CharCreator.DIM))
	else:
		col.add_child(_label("Dùng nhân vật này?", 24, CharCreator.INK))
		col.add_child(_label("Nhân vật được lưu lại. Đổi tóc, quần áo, hình xăm ở các tiệm trên Phố Cát Bà; nét mặt, dáng người trong Cài đặt.", 15, CharCreator.DIM))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", int(_u(10)))
	col.add_child(row)
	var no := _button("Chỉnh tiếp")
	no.pressed.connect(unask)
	row.add_child(no)
	if creator._can_quit:
		var drop := _button("Ra khỏi tiệm" if creator.is_shop() else "Bỏ thay đổi")
		drop.pressed.connect(creator.cancel)
		row.add_child(drop)
	var yes := _button("Trả tiền" if creator.is_shop() and not creator.bill().is_empty() else "Xác nhận")
	_bright(yes)
	yes.visible = not short and not same
	yes.pressed.connect(creator.confirm)
	row.add_child(yes)
	box.reset_size()
	box.position = ((size - box.get_combined_minimum_size()) * 0.5).round()
	if yes.visible:
		yes.grab_focus()


func asking() -> bool:
	return is_instance_valid(_ask)


func unask() -> void:
	if asking():
		_ask.queue_free()
	_ask = null


# ---------- kiểu dáng ----------

func _note(text: String) -> void:
	var l := _label(text, 14, CharCreator.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(l)


func _heading(text: String) -> void:
	var l := _label(text, 15, CharCreator.TEAL)
	l.custom_minimum_size.y = _u(32)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_body.add_child(l)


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


func _bright(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _flat(CharCreator.TEAL, 7))
	b.add_theme_stylebox_override("hover", _flat(CharCreator.TEAL.lightened(0.25), 7))
	b.add_theme_stylebox_override("pressed", _flat(CharCreator.TEAL.darkened(0.15), 7))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color("0d1a1c"))


func _column(gap: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(_u(gap)))
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	return v


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = _u(h)
	return c


func _line() -> Control:
	var c := ColorRect.new()
	c.color = Color(1, 1, 1, 0.12)
	c.custom_minimum_size.x = 1
	return c


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	var s := _flat(CharCreator.PANEL, 12, 1, Color(1, 1, 1, 0.08))
	s.set_content_margin_all(_u(16))
	p.add_theme_stylebox_override("panel", s)
	return p


func _flat(color: Color, radius: float, border := 0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(int(_u(radius)))
	s.set_border_width_all(int(maxf(_u(border), border)))
	s.border_color = edge
	s.content_margin_left = _u(11)
	s.content_margin_right = _u(11)
	s.content_margin_top = _u(4)
	s.content_margin_bottom = _u(4)
	return s


func _style() -> Theme:
	var t := Theme.new()
	t.default_font_size = int(_u(15))
	var focus := _flat(Color.TRANSPARENT, 7, 2, Color(CharCreator.TEAL, 0.6))
	focus.draw_center = false
	var on := _flat(Color("23484f"), 7, 2, CharCreator.TEAL)
	for kind in ["Button", "OptionButton", "ColorPickerButton"]:
		t.set_stylebox("normal", kind, _flat(CharCreator.RAISED, 7))
		t.set_stylebox("hover", kind, _flat(CharCreator.RAISED.lightened(0.12), 7))
		t.set_stylebox("pressed", kind, on)
		t.set_stylebox("hover_pressed", kind, on)
		t.set_stylebox("disabled", kind, _flat(Color(CharCreator.RAISED, 0.4), 7))
		t.set_stylebox("focus", kind, focus)
		for e: Array in [["font_color", CharCreator.INK], ["font_hover_color", Color.WHITE], ["font_focus_color", CharCreator.INK], ["font_pressed_color", Color.WHITE], ["font_hover_pressed_color", Color.WHITE], ["font_disabled_color", Color(CharCreator.DIM, 0.6)]]:
			t.set_color(e[0], kind, e[1])
	t.set_stylebox("normal", "LineEdit", _flat(CharCreator.RAISED, 7, 1, Color(1, 1, 1, 0.25)))
	t.set_stylebox("focus", "LineEdit", focus)
	t.set_color("font_color", "LineEdit", CharCreator.INK)
	t.set_color("font_placeholder_color", "LineEdit", CharCreator.DIM)
	t.set_color("caret_color", "LineEdit", CharCreator.TEAL)
	var groove := _flat(Color(1, 1, 1, 0.14), 3)
	groove.content_margin_top = _u(2.5)
	groove.content_margin_bottom = _u(2.5)
	var filled := groove.duplicate() as StyleBoxFlat
	filled.bg_color = CharCreator.TEAL
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", HudKit.svg('<circle cx="12" cy="12" r="10" fill="#eef1f7"/>', 24.0, _u(17)))
	t.set_icon("grabber_highlight", "HSlider", HudKit.svg('<circle cx="12" cy="12" r="11" fill="#ffffff" stroke="#7feadf" stroke-width="2"/>', 24.0, _u(19)))
	var bar := _flat(Color(1, 1, 1, 0.05), 3)
	bar.content_margin_left = _u(3)
	bar.content_margin_right = _u(3)
	t.set_stylebox("scroll", "VScrollBar", bar)
	for g in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(g, "VScrollBar", _flat(Color(1, 1, 1, 0.22), 3))
	return t
