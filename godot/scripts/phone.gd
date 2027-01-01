class_name Phone
extends Control
## Điện thoại của nhân vật: bấm phím "dien_thoai" (Mũi tên lên) thì trượt lên ở góc dưới bên phải, nhân vật cầm máy trên tay. Vẫn đi lại, lái xe được trong lúc mở.
## Bấm bằng chuột, hoặc phím mũi tên + Enter; Backspace quay lại, Esc cất máy. Danh bạ và lời thoại là luật chơi tự đặt; 112, 113, 114, 115 là số khẩn cấp thật ở Việt Nam.
## Thêm ứng dụng: một dòng trong APPS và một hàm _app_<tên>().

const BOX := Vector2(272, 556) # cỡ máy ở tỉ lệ 1
const RIM := 9.0
const STEP := 0.72 # m mỗi bước chân
const INK := Color("101623")
const SOFT := Color(1, 1, 1, 0.62)
const TEAL := Color("7feadf")
const GREEN := Color("35c46a")
const RED := Color("f0525f")
## [tên, chữ dưới biểu tượng, màu nền, nét vẽ trong khung 24]
const APPS := [
	["goi", "Điện thoại", "#35c46a", '<path d="M8.300 5.200 10.200 9 8.500 10.700c1 2 2.800 3.800 4.800 4.800l1.700-1.700 3.800 1.900v2.600c0 .7-.5 1.200-1.200 1.200C11 19.500 4.500 13 4.500 6.400c0-.7.500-1.200 1.200-1.200z"/>'],
	["ban_do", "Bản đồ", "#3b8df0", '<path d="M12 21c-4.500-5.500-7-8.300-7-11.500a7 7 0 0 1 14 0C19 12.700 16.500 15.500 12 21zm0-14a2.600 2.600 0 1 0 0 5.200A2.600 2.600 0 0 0 12 7z" fill-rule="evenodd"/>'],
	["goi_xe", "Gọi xe", "#f0a33a", '<path d="M4 12.200 6 7.500q.4-1 1.500-1h9q1.100 0 1.500 1l2 4.700V18h-3v-1.700H7V18H4zm2.600-.700h10.800l-1.200-3H7.800z" fill-rule="evenodd"/>'],
	["camera", "Máy ảnh", "#5b6478", '<path d="M8.500 5.500h7L17 8h3v11H4V8h3zM12 9.300a4 4 0 1 0 0 8 4 4 0 0 0 0-8z" fill-rule="evenodd"/>'],
	["anh", "Ảnh", "#c05bd8", '<path d="M4 5h16v14H4zm2 11.500h12l-4-5.500-3 3.700-2-2.200zM8.300 7.300a1.600 1.600 0 1 0 0 3.200 1.600 1.600 0 0 0 0-3.200z" fill-rule="evenodd"/>'],
	["suc_khoe", "Sức khỏe", "#f0525f", '<path d="M12 20C6.500 15.500 4 12.800 4 9.500A4.300 4.300 0 0 1 12 7.300a4.300 4.300 0 0 1 8 2.200c0 3.300-2.500 6-8 10.500z"/>'],
	["den_pin", "Đèn pin", "#2f3a52", '<path d="M7 4h10v3.500L14.500 11v9h-5v-9L7 7.500z"/>'],
	["cai_dat", "Cài đặt", "#7d879b", '<path d="M4 6.500h9v2H4zM17 6.500h3v2h-3zM13.500 5h3v5h-3zM4 15.500h3v2H4zM11 15.500h9v2h-9zM7.500 14h3v5h-3z"/>'],
	["ngan_hang", "Ngân hàng", "#0f7a5a", '<path d="M12 4 20.500 8.500V10.500H3.500V8.500zM5 12h2.500v5H5zM10.750 12h2.500v5h-2.500zM16.500 12H19v5h-2.500zM3.500 18.500h17v2h-17z"/>'],
	["viec_lam", "Việc làm", "#d0632b", '<path d="M9 7V5.500q0-1 1-1h4q1 0 1 1V7h4.500v12h-15V7zm1.800 0h2.400V6.300h-2.400zM4.500 12v1.500H10v1h4v-1h5.500V12z" fill-rule="evenodd"/>'],
]
## [tên, dòng phụ, lời đáp, việc làm khi bấm nút, chữ trên nút]
const CONTACTS := {
	"115": ["Cấp cứu", "115", "Cấp cứu 115 nghe. Bạn ở yên đó, xe đưa bạn về Bệnh viện Đa khoa Cát Bà.", "cap_cuu", "Đưa tôi tới bệnh viện"],
	"113": ["Công an", "113", "Công an nghe. Cần trình báo thì mời bạn tới trụ sở, để tôi gửi đường đi.", "den:cong-an-cat-hai", "Chỉ đường tới trụ sở"],
	"114": ["Cứu hỏa", "114", "Cứu hỏa 114 nghe. Xe cháy thì tránh ra xa ngay, xe sắp nổ đấy.", "", ""],
	"112": ["Tìm kiếm cứu nạn", "112", "Cứu nạn 112 nghe. Nếu kẹt trên biển hay trong núi, chúng tôi đưa bạn về Bến Bèo.", "cuu_nan", "Đưa tôi về Bến Bèo"],
	"tho": ["Thợ sửa xe", "Sửa tại chỗ", "Alo, xe hỏng hay hết xăng à? Đứng cạnh xe, tôi sửa cho luôn, có đem theo can xăng.", "sua_xe", "Sửa xe gần tôi"],
	"xe": ["Tổng đài gọi xe", "Xe tới tận nơi", "Tổng đài xin nghe. Bạn chọn loại xe nhé.", "app:goi_xe", "Chọn xe"],
	"vuon": ["Vườn quốc gia Cát Bà", "Kiểm lâm trực", "Vườn quốc gia nghe. Đi rừng nhớ mang nước và đèn pin nhé.", "den:vuon-quoc-gia", "Chỉ đường tới vườn"],
}
const WALLS := [["Ban ngày", "#6fc3ee", "#e8f6fb", "#3f8f7a", "#2b6f68", "#2e9fae"], ["Hoàng hôn", "#5b4a8f", "#ffb27a", "#4a3a5e", "#33294a", "#b8688a"], ["Ban đêm", "#0b1230", "#2b3f73", "#16233f", "#0d1730", "#1c3a63"]]

var main: Node
var _path := Account.path("dien_thoai.json")
var _photos_dir := Account.path("anh")
var up := false # đang cầm điện thoại
var shooting := false # đang ngắm máy ảnh
var selfie := false
var light_on := false
var wall := 0
var silent := false
var metres := 0.0 # quãng đường đã đi bộ
var keep := true # false: không đọc, không ghi tệp (bài kiểm)
var _u := 1.0
var _slide := 0.0
var _app := "" # rỗng: màn hình chính
var _back := Callable()
var _screen: Control # chỗ chứa nội dung
var _list: VBoxContainer
var _items: Array[Button] = []
var _pick := -1 # nút đang chọn bằng phím
var _clock: Label
var _live: Label # dòng chữ cập nhật liên tục của ứng dụng đang mở
var _pay := {} # lần chuyển khoản đang làm: to, amount
var _typing := Callable() # trang đang chờ gõ số: gọi với "0".."9", "000", "<", "ok"
var _tick := 0.0
var _turn := 0 # đổi màn hình thì các hẹn giờ cũ bỏ đi
var _last := Vector3.INF
var _paper: Texture2D
var _icons := {}
var _pose: ArmPose
var _sk: Skeleton3D
var _model: Node3D
var _palm: Array[BoneAttachment3D] = [] # cổ tay, gốc ngón giữa
var _glow: StandardMaterial3D
var _lamp: SpotLight3D
var _cam: Camera3D
var _finder: Control
var _tilt := Vector2.ZERO # xoay máy khi tự chụp


func setup(root: Node, keep_: bool) -> void:
	main = root
	keep = keep_
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	if keep and FileAccess.file_exists(_path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path))
		if d is Dictionary:
			wall = clampi(int(d.get("wall", 0)), 0, WALLS.size() - 1)
			silent = bool(d.get("silent", false))
			metres = float(d.get("metres", 0.0))
	_make_hand()
	main.player.fight.struck.connect(put_away)
	main.hud.add_child(self)
	fit(get_viewport_rect().size)


func _exit_tree() -> void:
	_save()


func _save() -> void:
	if not keep:
		return
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"wall": wall, "silent": silent, "metres": metres}))


# ---------- cầm trên tay ----------
func _make_hand() -> void:
	_sk = main.player.find_children("*", "Skeleton3D", true, false)[0]
	_pose = ArmPose.new()
	_sk.add_child(_pose)
	for n: String in ["hand_r", "middle_01_r"]:
		var b := BoneAttachment3D.new()
		_sk.add_child(b)
		b.bone_name = n
		_palm.append(b)
	_model = Node3D.new()
	_model.top_level = true
	_model.visible = false
	for p: Array in [[Vector3(0.074, 0.152, 0.008), 0.0, Color("15181f")], [Vector3(0.068, 0.144, 0.001), 0.0042, Color.BLACK]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[0]
		mi.mesh = b
		mi.position.z = p[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = p[2]
		m.roughness = 0.25
		mi.material_override = m
		mi.visibility_range_end = 40.0
		_model.add_child(mi)
		_glow = m
	_glow.emission_enabled = true
	_glow.emission = Color("8fd8ff")
	_glow.emission_energy_multiplier = 0.9
	main.player.add_child(_model)
	_lamp = SpotLight3D.new()
	_lamp.top_level = true
	_lamp.spot_range = 24.0
	_lamp.spot_angle = 34.0
	_lamp.light_energy = 5.0
	_lamp.light_color = Color(0.93, 0.96, 1.0)
	_lamp.visible = false
	main.player.add_child(_lamp)


func _hold(delta: float) -> void:
	var p: Player = main.player
	var bag: BagWorld = main.bag_world
	var can: bool = up and main.walking and p.riding == null and not p.swimming and not p.fallen() and bag._bite == null and not (shooting and not selfie)
	bag.phone_up = can
	_pose.target = Vector3(-0.38, 1.30, 0.55) if selfie and shooting else Vector3(-0.13, 1.20, 0.31)
	_pose.weight = 0.0 if p.fallen() else move_toward(_pose.weight, 1.0 if can else 0.0, delta * 4.5)
	_model.visible = _pose.weight > 0.35 and p._body.visible and not shooting
	if _model.visible:
		var palm := _sk.global_transform.affine_inverse() * ((_palm[0].global_position + _palm[1].global_position) * 0.5)
		var out := Vector3(0.12, 0.62, -0.78).normalized() # mặt màn hình hướng lên mặt người
		var right := Vector3.UP.cross(out).normalized()
		_model.global_transform = _sk.global_transform * Transform3D(Basis(right, out.cross(right), out), palm + Vector3(0.015, 0.055, 0.02))
	_lamp.visible = light_on and main.walking and not p.swimming
	if _lamp.visible:
		var b := Basis(Vector3.UP, p._body.global_rotation.y)
		_lamp.global_transform = Transform3D(b * Basis(Vector3.RIGHT, -0.12), p.global_position + Vector3.UP * 1.25 + b * Vector3(0.15, 0, -0.4))


# ---------- mở, cất ----------
func can_open() -> bool:
	var p: Player = main.player
	return main.walking and main.hud.visible and main.hud.modal == null and not main.bag_world.looking and not p.swimming and not p.fallen() and main.vitals.health > 0.0


func toggle() -> void:
	if up:
		put_away()
	elif can_open():
		up = true
		var p: Player = main.player
		p.fight.on_phone = true
		p.free_mouse = false # con trỏ tự hiện để bấm lên màn hình (main.gd _rule_mouse)
		visible = true
		_beep("ui_mo")
		home()
	elif main.player.swimming:
		main.hud.say("Đang bơi, không lấy điện thoại ra được.", 2.0)


func put_away() -> void:
	if not up:
		return
	if shooting:
		_stop_camera()
	up = false
	main.player.fight.on_phone = false
	_turn += 1
	_beep("ui_dong")
	_save()


func fit(area: Vector2) -> void:
	_u = clampf(minf(area.y / 900.0, area.x / 1200.0), 0.6, 3.0)
	size = (BOX * _u).round()
	_paper = null
	_icons.clear()
	_place()
	if up:
		_show(_app)


func _place() -> void:
	var area := get_viewport().get_visible_rect().size
	var ease_ := 1.0 - pow(1.0 - _slide, 3.0)
	position = Vector2(area.x - size.x - 22.0 * _u, area.y - (size.y + 20.0 * _u) * ease_).round()


## Máy đã trượt lên tới đâu, 0 là cất hẳn, 1 là lên hết.
func shown() -> float:
	return 1.0 - pow(1.0 - _slide, 3.0)


func _process(delta: float) -> void:
	var p: Player = main.player
	if up and (not main.walking or main.hud.modal != null or p.swimming or p.fallen() or main.vitals.health <= 0.0):
		put_away()
	_hold(delta)
	var goal := 1.0 if up and not shooting else 0.0
	if _slide != goal:
		_slide = move_toward(_slide, goal, delta * 4.0)
		_place()
	visible = _slide > 0.0
	# Đếm bước chân
	var at := p.global_position
	if main.walking and p.riding == null and p.is_on_floor() and _last != Vector3.INF and at.distance_to(_last) < 1.5:
		metres += Vector2(at.x - _last.x, at.z - _last.z).length()
	_last = at
	if shooting:
		_follow_camera()
	_tick -= delta
	if up and _tick <= 0.0:
		_tick = 0.25
		if _clock and is_instance_valid(_clock):
			_clock.text = main.day_night.local_time_text().left(5)
		if _live and is_instance_valid(_live):
			_live.text = _status()


# ---------- dựng màn hình ----------
func _beep(clip: String, pitch := 1.0) -> void:
	if not silent:
		Sounds.play(clip, "GiaoDien", 0.8, pitch)


func _art(body: String, wide: float, high: float, pixels: float) -> ImageTexture:
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">%s</svg>' % [wide, high, wide, high, body], pixels / wide)
	return ImageTexture.create_from_image(img)


## Hình nền vẽ vịnh Lan Hạ: trời, núi đá vôi, mặt nước, thuyền.
func _wallpaper() -> Texture2D:
	if _paper == null:
		var c: Array = WALLS[wall]
		_paper = _art('<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient><clipPath id="k"><rect width="254" height="538" rx="29"/></clipPath></defs><g clip-path="url(#k)"><rect width="254" height="538" fill="url(#g)"/><circle cx="188" cy="250" r="20" fill="#fff6dc" fill-opacity="0.900"/><path d="M0 400V318q14-34 30-30 12-40 34-34 18 4 26 44 14-14 26 6 8 20 12 96z" fill="%s" fill-opacity="0.700"/><path d="M118 400q6-60 24-66 10-46 34-42 22 4 28 46 24-18 50 4v58z" fill="%s"/><rect y="398" width="254" height="140" fill="%s"/><path d="M0 398h254v5H0z" fill="#ffffff" fill-opacity="0.250"/><path d="M52 432h44l-9 13H61zM72 396v33H54zM76 402l17 27H76z" fill="#ffffff" fill-opacity="0.920"/><path d="M40 452h70M130 478h80M20 500h60" stroke="#ffffff" stroke-opacity="0.250" stroke-width="2"/></g>' % [c[1], c[2], c[3], c[4], c[5]], 254, 538, 254.0 * _u)
	return _paper


func _icon(app: Array) -> Texture2D:
	if not _icons.has(app[0]):
		_icons[app[0]] = _art('<rect width="48" height="48" rx="12" fill="%s"/><g transform="translate(9 9) scale(1.25)" fill="#ffffff">%s</g>' % [app[2], app[3]], 48, 48, 52.0 * _u)
	return _icons[app[0]]


static func _flat(fill: Color, radius: float) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = fill
	st.set_corner_radius_all(roundi(radius))
	return st


func _draw() -> void:
	var body := _flat(Color("0a0c12"), 38.0 * _u)
	body.border_color = Color("4a5264")
	body.set_border_width_all(ceili(2.0 * _u))
	body.shadow_color = Color(0, 0, 0, 0.35)
	body.shadow_size = roundi(10.0 * _u)
	draw_style_box(body, Rect2(Vector2.ZERO, size))
	var glass := Rect2(Vector2.ONE * RIM * _u, size - Vector2.ONE * RIM * 2.0 * _u)
	if _app == "":
		draw_texture_rect(_wallpaper(), glass, false)
	else:
		draw_style_box(_flat(INK, 29.0 * _u), glass)
	draw_style_box(_flat(Color("0a0c12"), 9.0 * _u), Rect2((size.x - 70.0 * _u) * 0.5, 15.0 * _u, 70.0 * _u, 18.0 * _u)) # camera trước


func _label(on: Control, text: String, px: float, color := Color.WHITE, at := Vector2.ZERO, wide := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", roundi(px * _u))
	l.add_theme_color_override("font_color", color)
	on.add_child(l)
	if wide > 0.0:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size.x = wide * _u
	l.position = at * _u
	return l


func _button(on: Control, fill: Color, radius: float, act: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE # phím cách, Tab vẫn thuộc về nhân vật; chọn bằng phím do _step lo
	b.add_theme_stylebox_override("normal", _flat(fill, radius * _u))
	b.add_theme_stylebox_override("hover", _flat(fill.lerp(Color(1, 1, 1, maxf(fill.a, 0.2)), 0.16), radius * _u))
	b.add_theme_stylebox_override("pressed", _flat(fill.lerp(Color(1, 1, 1, maxf(fill.a, 0.2)), 0.3), radius * _u))
	b.pressed.connect(func() -> void: _beep("ui_bam"))
	b.pressed.connect(act)
	on.add_child(b)
	_items.append(b)
	return b


func _show(app: String) -> void:
	_app = app
	_turn += 1
	_items.clear()
	_pick = -1
	_live = null
	_typing = Callable()
	_back = home
	if _screen:
		_screen.queue_free()
	_screen = Control.new()
	_screen.mouse_filter = MOUSE_FILTER_IGNORE
	_screen.size = size
	add_child(_screen)
	_clock = _label(_screen, main.day_night.local_time_text().left(5), 13, Color.WHITE, Vector2(28, 14))
	_label(_screen, "4G", 12, Color.WHITE, Vector2(206, 15), 40.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if app == "":
		_home()
	else:
		var row: Array = APPS.filter(func(a: Array) -> bool: return a[0] == app)[0]
		_page(row[1])
		call("_app_" + app)
	var bar := _button(_screen, Color(1, 1, 1, 0.75), 2.5, func() -> void: home() if _app != "" else put_away())
	bar.position = Vector2(BOX.x * 0.5 - 45.0, BOX.y - 21.0) * _u
	bar.size = Vector2(90, 5) * _u
	_items.erase(bar)
	queue_redraw()


func home() -> void:
	_show("")


func _home() -> void:
	_back = put_away
	_label(_screen, main.day_night.local_time_text().left(5), 46, Color.WHITE, Vector2(0, 46), BOX.x, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_screen, main.day_night.local_time_text().substr(6), 13, Color.WHITE, Vector2(0, 106), BOX.x, HORIZONTAL_ALIGNMENT_CENTER)
	for i in APPS.size():
		var a: Array = APPS[i]
		var on: bool = a[0] == "den_pin" and light_on
		var b := _button(_screen, TEAL if on else Color(0, 0, 0, 0), 13, _open.bind(a[0]))
		b.position = Vector2(19.0 + (i % 4) * 60.0, 150.0 + (i / 4) * 84.0) * _u
		b.size = Vector2(54, 54) * _u
		var pic := TextureRect.new()
		pic.texture = _icon(a)
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.position = Vector2.ONE * 2.0 * _u
		pic.size = Vector2.ONE * 50.0 * _u
		b.add_child(pic)
		var l := _label(_screen, a[1], 10.5, Color.WHITE, Vector2(14.0 + (i % 4) * 60.0, 205.0 + (i / 4) * 84.0), 64.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_constant_override("outline_size", roundi(3.0 * _u))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))


func _open(app: String) -> void:
	match app:
		"den_pin":
			light_on = not light_on
			_show("")
		"camera":
			_start_camera()
		_:
			_show(app)


## Trang ứng dụng: tiêu đề, nút quay lại và một danh sách cuộn được.
func _page(title: String) -> void:
	var b := _button(_screen, Color(1, 1, 1, 0.10), 14, func() -> void: _back.call())
	b.position = Vector2(20, 44) * _u
	b.size = Vector2(28, 28) * _u
	b.text = "‹"
	b.add_theme_font_size_override("font_size", roundi(18.0 * _u))
	_label(_screen, title, 19, Color.WHITE, Vector2(58, 44), 190.0)
	var s := ScrollContainer.new()
	s.position = Vector2(18, 84) * _u
	s.size = Vector2(BOX.x - 36.0, BOX.y - 116.0) * _u
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_screen.add_child(s)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", roundi(6.0 * _u))
	s.add_child(_list)


func _row(title: String, sub: String, act: Callable, fill := Color(1, 1, 1, 0.075)) -> Button:
	var b := _button(_list, fill, 12, act)
	b.custom_minimum_size.y = (50.0 if sub != "" else 40.0) * _u
	_label(b, title, 14, Color.WHITE, Vector2(12, 6 if sub != "" else 10), 212.0)
	if sub != "":
		_label(b, sub, 11.5, SOFT, Vector2(12, 26), 212.0)
	return b


func _say(text: String, px := 13.0, color := SOFT) -> Label:
	var l := _label(_list, text, px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ---------- ứng dụng ----------
func _app_goi() -> void:
	for id: String in CONTACTS:
		_row(CONTACTS[id][0], CONTACTS[id][1], _call.bind(id))


func _app_viec_lam() -> void:
	main.jobs.app.home()


# ---------- ngân hàng ----------
## Dọn danh sách để dựng trang con; quay lại thì về `back`.
func _sub_page(back: Callable) -> void:
	_show("ngan_hang")
	for n in _list.get_children():
		n.queue_free()
	_items.resize(1)
	_back = back


func _app_ngan_hang() -> void:
	var w := Wallet.me
	_say("Số dư tài khoản", 12.5)
	_say(Wallet.vnd(w.bank), 25, Color.WHITE)
	_say("Số tài khoản %s\nTiền mặt trong ví: %s" % [w.account, Wallet.vnd(w.cash)], 12.5)
	_row("Chuyển khoản", "", _bank_payees, Color("0f7a5a"))
	_row("Lịch sử giao dịch", "", _bank_log)
	if main.atm != null:
		var q: Dictionary = main.atm.nearest_to(main.player.global_position)
		_row("Chỉ đường tới ATM gần nhất", "%s, cách %s" % [q.name, Guide.metres((q.at as Vector3).distance_to(main.player.global_position))], func() -> void:
			_guide({"game": [q.at.x, -q.at.z], "name": q.name}))


func _bank_payees() -> void:
	_sub_page(_show.bind("ngan_hang"))
	_say("Chuyển tới ai?", 15, Color.WHITE)
	_row("Nhập số tài khoản", "", _bank_number)
	for number: String in Wallet.PAYEES:
		_row(Wallet.PAYEES[number][0], number, _bank_amount.bind(number))
	for number: String in Wallet.folk: # người chơi đang trực tuyến
		if number != Wallet.me.account:
			_row(Wallet.folk[number], number, _bank_amount.bind(number))


## Bàn phím số 3 cột; `act` nhận từng phím.
func _pad(act: Callable) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", roundi(6.0 * _u))
	g.add_theme_constant_override("v_separation", roundi(6.0 * _u))
	_list.add_child(g)
	for t: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "000", "0", "<"]:
		var b := _button(g, Color(1, 1, 1, 0.09), 10, act.bind(t))
		b.text = "Xóa" if t == "<" else t
		b.custom_minimum_size = Vector2(74.6, 38) * _u
		b.add_theme_font_size_override("font_size", roundi(16.0 * _u))
	_typing = act


func _bank_number() -> void:
	_sub_page(_bank_payees)
	_pay = {"typed": ""}
	_say("Nhập số tài khoản người nhận")
	var line := _say(" ", 22, Color.WHITE)
	var who := _say(" ", 13, TEAL)
	var next := func() -> void:
		var name_ := Wallet.me.owner_of(_pay.typed)
		if name_ == "":
			who.text = "Đây là tài khoản của bạn" if _pay.typed == Wallet.me.account else "Không tìm thấy tài khoản này"
			_beep("ui_loi")
		else:
			_bank_amount(_pay.typed)
	_pad(func(t: String) -> void:
		if t == "ok":
			next.call()
			return
		_pay.typed = (_pay.typed as String).left(-1) if t == "<" else (_pay.typed + t).left(14)
		line.text = _pay.typed if _pay.typed != "" else " "
		who.text = Wallet.me.owner_of(_pay.typed) if Wallet.me.owner_of(_pay.typed) != "" else " ")
	_row("Tiếp tục", "", next, Color("0f7a5a"))


func _bank_amount(number: String) -> void:
	_sub_page(_bank_payees)
	_pay = {"typed": "", "to": number}
	_say("Chuyển tới", 12.5)
	_say(Wallet.me.owner_of(number), 16, Color.WHITE)
	var line := _say("0 đ", 25, Color.WHITE)
	var hint := _say("Tài khoản còn %s" % Wallet.vnd(Wallet.me.bank), 12.5)
	var next := func() -> void:
		var n := int(_pay.typed)
		if n < 1000 or n > Wallet.me.bank or n > Wallet.ONCE:
			hint.text = "Chuyển ít nhất %s" % Wallet.vnd(1000) if n < 1000 else ("Tài khoản không đủ tiền" if n > Wallet.me.bank else "Mỗi lần tối đa %s" % Wallet.vnd(Wallet.ONCE))
			hint.add_theme_color_override("font_color", Color("ff9c94"))
			_beep("ui_loi")
		else:
			_bank_confirm(number, n)
	_pad(func(t: String) -> void:
		if t == "ok":
			next.call()
			return
		_pay.typed = (_pay.typed as String).left(-1) if t == "<" else (_pay.typed + t).left(10).lstrip("0")
		line.text = Wallet.vnd(int(_pay.typed)))
	_row("Tiếp tục", "", next, Color("0f7a5a"))


func _bank_confirm(number: String, n: int) -> void:
	_sub_page(_bank_amount.bind(number))
	_say("Kiểm tra trước khi chuyển", 15, Color.WHITE)
	_say(Wallet.vnd(n), 25, TEAL)
	_say("Tới: %s\nSố tài khoản: %s\nPhí: 0 đ\nCòn lại: %s" % [Wallet.me.owner_of(number), number, Wallet.vnd(Wallet.me.bank - n)], 13)
	_row("Chuyển tiền", "", _bank_send.bind(number, n), GREEN)
	_row("Hủy", "", _show.bind("ngan_hang"), RED)


func _bank_send(number: String, n: int) -> void:
	var why := Wallet.me.transfer(number, n)
	_sub_page(_show.bind("ngan_hang"))
	_say("Chuyển tiền thành công" if why == "" else "Chưa chuyển được", 18, Color("8df0a4") if why == "" else Color("ff9c94"))
	_beep("ui_xong" if why == "" else "ui_loi")
	if why == "":
		var t: Dictionary = Wallet.me.log_[0]
		_say(Wallet.vnd(n), 25, Color.WHITE)
		_say("Tới: %s\nSố tài khoản: %s\nLúc: %s\nMã: %s" % [Wallet.me.owner_of(number), number, AtmPanel.when(t.time), t.id], 13)
		if Wallet.PAYEES.has(number):
			_say("“%s”" % Wallet.PAYEES[number][1], 13, TEAL)
	else:
		_say(why)
	_row("Xong", "", _show.bind("ngan_hang"), Color("0f7a5a"))


func _bank_log() -> void:
	_sub_page(_show.bind("ngan_hang"))
	_say("Giao dịch gần đây", 15, Color.WHITE)
	if Wallet.me.log_.is_empty():
		_say("Chưa có giao dịch nào.")
	for t: Dictionary in Wallet.me.log_.slice(0, 25):
		var sum := int(t.cash) + int(t.bank) if t.kind in ["mua", "nhan", "chuyen"] else absi(int(t.cash))
		var from := "tiền mặt" if int(t.bank) == 0 else "tài khoản"
		_row(t.what, "%s   %s%s" % [AtmPanel.when(t.time), "+" if t.kind == "nhan" else "", Wallet.vnd(sum) + ("" if t.kind in ["rut", "nop"] else ", " + from)], func() -> void: pass)


## Tài khoản người chơi không được đưa đi tức thì: 115 và 112 chỉ đường thay vì chở tới nơi.
const GUIDED := {
	"115": ["Cấp cứu", "115", "Cấp cứu 115 nghe. Bệnh viện Đa khoa Cát Bà luôn mở cửa, để tôi gửi đường đi.", "den:benh-vien-cat-ba", "Chỉ đường tới bệnh viện"],
	"112": ["Tìm kiếm cứu nạn", "112", "Cứu nạn 112 nghe. Bạn bơi hoặc đi về phía Bến Bèo, tôi gửi đường cho.", "den:cai-beo", "Chỉ đường về Bến Bèo"],
}


static func contact(id: String) -> Array:
	return GUIDED[id] if GUIDED.has(id) and not Account.power() else CONTACTS[id]


func _call(id: String) -> void:
	var c := contact(id)
	_show("goi")
	for n in _list.get_children():
		n.queue_free()
	_items.resize(1)
	_back = _show.bind("goi")
	var turn := _turn
	var name_ := _say(c[0], 21, Color.WHITE)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := _say("Đang gọi…", 14)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var end := _row("Cúp máy", "", _show.bind("goi"), RED)
	for i in 2:
		_beep("ui_re", 0.7)
		await get_tree().create_timer(0.9).timeout
		if turn != _turn or not up:
			return
	line.text = "“%s”" % c[2]
	line.add_theme_color_override("font_color", Color.WHITE)
	if c[3] != "":
		_row(c[4], "", _do.bind(c[3]), GREEN)
		_list.move_child(end, -1)


func _do(what: String) -> void:
	var h: GameHud = main.hud
	if what.begins_with("app:"):
		_show(what.trim_prefix("app:"))
	elif what.begins_with("den:"):
		for loc: Dictionary in main.locations:
			if loc.get("id", "") == what.trim_prefix("den:"):
				_guide(loc)
				return
	elif what == "cap_cuu":
		_travel("benh-vien-cat-ba", "Xe cấp cứu đang đưa bạn đi…", main.vitals.revive)
	elif what == "cuu_nan":
		_travel("cai-beo", "Đội cứu nạn đang đưa bạn về…")
	elif what == "sua_xe":
		var v: Vehicle = main.fleet.riding()
		if v == null:
			for c: Vehicle in main.fleet.cars:
				var near: float = c.global_position.distance_to(main.player.global_position)
				if near < 12.0 and not c.ruined() and not c.sunk and c.loose == null and (v == null or near < v.global_position.distance_to(main.player.global_position)):
					v = c
		if v == null:
			h.say("Đứng cạnh xe rồi gọi lại nhé. Xe cháy rụi hoặc chìm thì không sửa được.", 4.0)
		elif v.damage != null and v.damage.burning or v.ruined() or v.sunk:
			h.say("Xe này hỏng hẳn rồi, không sửa được.", 3.0)
		else:
			v.repair()
			v.fuel = maxf(v.fuel, 30.0) # thợ đem theo can xăng
			Sounds.play("cua_xe_dong", "DongCo", 0.8)
			h.say("Đã sửa %s như mới, bình còn %d%%" % [v.title(), int(v.fuel)], 3.0)
		_show("goi")


func _travel(id: String, words: String, also := Callable()) -> void:
	put_away()
	main.hud.black_out(func() -> void:
		if also.is_valid():
			also.call()
		main.teleport(id), words)


func _guide(loc: Dictionary) -> void:
	var at := Vector2(loc.game[0], -float(loc.game[1]))
	main.guide.set_goal(main.guide.nav.foot(at), loc.name, main._stand_point(), main._on_boat(), main._free_boats())
	main.hud.say("Đang chỉ đường tới %s" % loc.name, 3.0)
	_show("ban_do")


func _app_ban_do() -> void:
	if main.guide.goal != Vector2.INF:
		_live = _say(_status(), 13, TEAL)
		_row("Bỏ chỉ đường", "", func() -> void:
			main.guide.clear()
			_show("ban_do"), RED)
	_row("Mở bản đồ lớn", "", func() -> void: main.toggle_map(), Color("2f6fc4"))
	var here: Vector2 = main._stand_point()
	var far := func(l: Dictionary) -> float: return here.distance_to(Vector2(l.game[0], -float(l.game[1])))
	var all: Array = main.locations.duplicate()
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return far.call(a) < far.call(b))
	for loc: Dictionary in all:
		_row(loc.name, "Cách %s đường chim bay" % Guide.metres(far.call(loc)), _spot.bind(loc))


func _spot(loc: Dictionary) -> void:
	_show("ban_do")
	for n in _list.get_children():
		n.queue_free()
	_items.resize(1)
	_live = null
	_back = _show.bind("ban_do")
	_say(loc.name, 18, Color.WHITE)
	_row("Chỉ đường", "Vệt hồng trên bản đồ nhỏ", _guide.bind(loc), Color("2f6fc4"))
	if loc.get("id", "") != "":
		if Account.power():
			_row("Đi taxi tới đây", "Tới nơi luôn", _travel.bind(loc.id, "Taxi đang chạy…"), Color("c07f22"))


func _app_goi_xe() -> void:
	_say("Chọn xe, xe tới chỗ mặt đường gần bạn nhất.")
	for kind: String in Vehicle.KINDS:
		var n: int = main.fleet.cars.filter(func(c: Vehicle) -> bool: return c.kind == kind and _idle(c)).size()
		if n > 0:
			var s: Dictionary = Vehicle.KINDS[kind]
			var name_: String = s.name
			_row(name_.left(1).to_upper() + name_.substr(1), "Tối đa %d km/h, còn %d xe" % [s.top, n], _bring.bind(kind))


func _idle(c: Vehicle) -> bool:
	return c.rider == null and c.loose == null and not c.sunk and not c.ruined() and not (c.damage != null and c.damage.burning)


## Đưa một xe đang đậu tới mặt đường gần người chơi. Trả về xe, null nếu không có chỗ.
func _bring(kind: String) -> Vehicle:
	var here: Vector3 = main.player.global_position
	var best: Vehicle = null
	for c: Vehicle in main.fleet.cars:
		if c.kind == kind and _idle(c) and (best == null or c.global_position.distance_to(here) < best.global_position.distance_to(here)):
			best = c
	if best == null:
		return null
	var at := _kerb(best, here)
	if at == Transform3D.IDENTITY:
		main.hud.say("Quanh đây không có đường cho xe vào. Ra gần đường rồi gọi lại nhé.", 4.0)
		return null
	var home_ := best.home
	best.home = at
	best.go_home() # đặt lại mọi trạng thái, sửa luôn nếu móp
	best.home = home_
	best.settle()
	Sounds.play(best.spec.horn, "DongCo", 0.7)
	main.hud.say("%s đã tới, cách bạn %d m" % [best.title().left(1).to_upper() + best.title().substr(1), roundi(best.global_position.distance_to(here))], 4.0)
	put_away()
	return best


## Chỗ trống trên đường xe chạy, gần `here` nhất, xe quay dọc theo đường.
func _kerb(v: Vehicle, here: Vector3) -> Transform3D:
	var nav: Navigator = main.guide.nav
	var flat := Vector2(here.x, here.z)
	var lanes := {}
	for id in nav._lanes:
		lanes[id] = true
	var near := []
	for id in nav.astar.get_point_ids():
		var d := nav.astar.get_point_position(id).distance_to(flat)
		if d < 140.0 and d > v.spec.half.z + 1.5 and not lanes.has(id) and not nav.astar.get_point_connections(id).is_empty():
			near.append([d, id])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(v.spec.half.x * 2.0 + 0.3, 1.0, v.spec.half.z * 2.0 + 0.4)
	for n: Array in near.slice(0, 60):
		var p := nav.astar.get_point_position(n[1])
		var along := (nav.astar.get_point_position(nav.astar.get_point_connections(n[1])[0]) - p).normalized()
		if along == Vector2.ZERO:
			continue
		for side: float in [1.2, 0.0]:
			var q := p + Vector2(-along.y, along.x) * side
			var y: float = main.terrain.surface_at(q.x, q.y)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 2.5, q.y), Vector3(q.x, y - 2.0, q.y), 1))
			if hit.is_empty() or hit.normal.y < 0.94 or hit.position.y < main.player.sea_level + 0.2:
				continue
			var t := Transform3D(Basis(Vector3.UP, atan2(-along.x, -along.y)), hit.position)
			var ask := PhysicsShapeQueryParameters3D.new()
			ask.shape = box
			ask.transform = t.translated(Vector3.UP * 1.05)
			ask.exclude = [v.get_rid()]
			if space.intersect_shape(ask, 1).is_empty():
				return t
	return Transform3D.IDENTITY


func _app_suc_khoe() -> void:
	_live = _say(_status(), 16, Color.WHITE)
	_row("Gọi cấp cứu", "115", _call.bind("115"), RED)


## Chữ cập nhật liên tục của trang đang mở.
func _status() -> String:
	if _app == "ban_do":
		return "Tới %s\n%s, còn %s" % [main.guide.title, main.guide.tip, Guide.metres(main.guide.left)] if main.guide.goal != Vector2.INF else "Đã tới nơi"
	var v: Vitals = main.vitals
	return "Máu  %d %%\nThể lực  %d %%\nĐộ no  %d %%\nNước  %d %%\n\nBước chân  %d\nĐã đi bộ  %s\n" % [roundi(v.health), roundi(v.stamina), roundi(v.food), roundi(v.drink), int(metres / STEP), ("%.2f km" % (metres / 1000.0)).replace(".", ",")]


func _app_cai_dat() -> void:
	_row("Âm thanh máy", "Đang tắt" if silent else "Đang bật", func() -> void:
		silent = not silent
		_show("cai_dat"))
	for i in WALLS.size():
		_row("Hình nền: " + WALLS[i][0], "Đang dùng" if i == wall else "", func() -> void:
			wall = i
			_paper = null
			_show("cai_dat"))
	_row("Cài đặt game", "Phím, âm lượng, đồ họa", func() -> void: main.open_settings())


func _app_anh(first := 0) -> void:
	var files: Array = _photos()
	if files.is_empty():
		_say("Chưa có ảnh nào. Mở Máy ảnh để chụp.")
		return
	for f: String in files.slice(first, first + 8): # mỗi trang 8 ảnh, đỡ tốn bộ nhớ
		var img := Image.load_from_file(f)
		if img == null or img.is_empty():
			continue
		var wide := roundi(232.0 * _u)
		img.resize(wide, maxi(1, roundi(float(wide) * img.get_height() / img.get_width())), Image.INTERPOLATE_BILINEAR)
		var b := _button(_list, Color.TRANSPARENT, 4, func() -> void: OS.shell_open(ProjectSettings.globalize_path(f)))
		b.icon = ImageTexture.create_from_image(img)
		b.custom_minimum_size.y = img.get_height()
	if files.size() > first + 8:
		_row("Ảnh cũ hơn", "", func() -> void:
			_show("anh")
			for n in _list.get_children():
				n.queue_free()
			_items.resize(1)
			_app_anh(first + 8))


func _photos() -> Array:
	var out := []
	if DirAccess.dir_exists_absolute(_photos_dir):
		for f in DirAccess.get_files_at(_photos_dir):
			if f.ends_with(".jpg"):
				out.append(_photos_dir + "/" + f)
	out.sort()
	out.reverse()
	return out


# ---------- máy ảnh ----------
func _start_camera() -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.near = 0.05
		_cam.far = 30000.0
		main.add_child(_cam)
		_finder = Control.new()
		_finder.set_anchors_preset(PRESET_FULL_RECT)
		_finder.mouse_filter = MOUSE_FILTER_IGNORE
		_finder.draw.connect(_draw_finder)
		var layer := CanvasLayer.new()
		layer.layer = 2
		layer.add_child(_finder)
		main.add_child(layer)
	shooting = true
	selfie = false
	_cam.fov = 60.0
	_cam.current = true
	_finder.show()
	_finder.queue_redraw()
	main.hud.hide()
	_follow_camera()


func _stop_camera() -> void:
	shooting = false
	selfie = false
	_finder.hide()
	main.hud.show()
	if main.walking:
		main.player.camera.current = true
	home()


func _follow_camera() -> void:
	var p: Player = main.player
	var turn := Basis(Vector3.UP, p._body.global_rotation.y)
	if selfie: # máy ở tay phải, nhìn ngược lại mặt người
		var face := p.global_position + Vector3.UP * 1.5
		var eye := face + turn * Basis(Vector3.UP, _tilt.x) * Vector3(0.24, 0.14 + _tilt.y, -0.78)
		_cam.look_at_from_position(eye, face)
	elif p.riding != null:
		_cam.global_transform = Transform3D(Basis.from_euler(Vector3(p.pitch, p.yaw, 0)), p.global_position + Vector3.UP * 1.9)
	else:
		var b := Basis.from_euler(Vector3(p.pitch, p.yaw, 0))
		_cam.global_transform = Transform3D(b, p.global_position + Vector3.UP * 1.6 + Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -0.26))


func _draw_finder() -> void:
	var s := _finder.size
	var r := Rect2(s * 0.04, s * 0.92)
	for q: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var to := (s * 0.5 - q).sign() * 46.0 * _u
		_finder.draw_line(q, q + Vector2(to.x, 0), Color.WHITE, 3.0 * _u)
		_finder.draw_line(q, q + Vector2(0, to.y), Color.WHITE, 3.0 * _u)
	for k: float in [1.0 / 3.0, 2.0 / 3.0]:
		_finder.draw_line(Vector2(s.x * k, r.position.y), Vector2(s.x * k, r.end.y), Color(1, 1, 1, 0.22))
		_finder.draw_line(Vector2(r.position.x, s.y * k), Vector2(r.end.x, s.y * k), Color(1, 1, 1, 0.22))
	var text := "Chuột trái hoặc Enter: chụp    Lăn chuột: phóng to    %s: đổi camera trước/sau    Backspace, Esc: thoát" % Keys.text("dien_thoai")
	var px := roundi(16.0 * _u)
	var font := get_theme_default_font()
	var at := Vector2((s.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) * 0.5, r.end.y - 14.0 * _u)
	_finder.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(5.0 * _u), Color(0, 0, 0, 0.8))
	_finder.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)


## Chụp cảnh đang ngắm, không dính khung và chữ. Trả về đường dẫn ảnh.
func snap() -> String:
	_finder.hide()
	await RenderingServer.frame_post_draw
	var img := main.get_viewport().get_texture().get_image()
	if shooting:
		_finder.show()
	DirAccess.make_dir_recursive_absolute(_photos_dir)
	var path := "%s/%s-%03d.jpg" % [_photos_dir, Time.get_datetime_string_from_system().replace(":", "").replace("T", "-"), Time.get_ticks_msec() % 1000]
	img.save_jpg(path, 0.9)
	_beep("ui_xong")
	main.hud.say("Đã lưu vào mục Ảnh trong điện thoại", 3.0)
	return path


# ---------- phím, chuột ----------
func _gui_input(_event: InputEvent) -> void:
	accept_event() # bấm lên máy thì không xoay camera, không đấm


func _input(event: InputEvent) -> void:
	if not up or main.hud.modal != null:
		return
	if shooting:
		_aim(event)
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
	var way: Vector2 = {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}.get(code, Vector2.ZERO)
	var digit: int = code - KEY_0 if code >= KEY_0 and code <= KEY_9 else (code - KEY_KP_0 if code >= KEY_KP_0 and code <= KEY_KP_9 else -1)
	if _typing.is_valid() and digit >= 0: # gõ số tiền: không để phím số đưa đi địa danh
		_typing.call(str(digit))
	elif _typing.is_valid() and code == KEY_BACKSPACE and not (_pay.get("typed", "") == ""):
		_typing.call("<")
	elif _typing.is_valid() and _pick < 0 and code in [KEY_ENTER, KEY_KP_ENTER] and not k.is_echo():
		_typing.call("ok")
	elif way != Vector2.ZERO:
		_step(way)
	elif k.is_echo():
		return
	elif code in [KEY_ENTER, KEY_KP_ENTER]:
		if _pick >= 0 and _pick < _items.size():
			_items[_pick].pressed.emit()
	elif code == KEY_BACKSPACE:
		_back.call()
	elif code == KEY_ESCAPE or event.is_action_pressed("dien_thoai"):
		put_away()
	else:
		return
	get_viewport().set_input_as_handled()


## Chuyển ô chọn sang nút gần nhất theo hướng mũi tên.
func _step(way: Vector2) -> void:
	var best := -1
	if _pick < 0 or _pick >= _items.size():
		best = 0 if _app == "" or _items.size() < 2 else 1
	else:
		var from := _items[_pick].get_global_rect().get_center()
		var low := INF
		for i in _items.size():
			var d := _items[i].get_global_rect().get_center() - from
			var ahead := d.dot(way)
			if ahead > 4.0 and ahead + absf(d.dot(way.orthogonal())) * 2.5 < low:
				low = ahead + absf(d.dot(way.orthogonal())) * 2.5
				best = i
	if best < 0:
		return
	if _pick >= 0 and _pick < _items.size():
		for c in _items[_pick].get_children():
			if c is Panel:
				c.queue_free()
	_pick = best
	var ring := Panel.new()
	var st := _flat(Color.TRANSPARENT, 13.0 * _u)
	st.border_color = TEAL
	st.set_border_width_all(ceili(2.0 * _u))
	ring.add_theme_stylebox_override("panel", st)
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	ring.set_anchors_preset(PRESET_FULL_RECT)
	_items[best].add_child(ring)
	if _list and is_instance_valid(_list) and _list.is_ancestor_of(_items[best]):
		(_list.get_parent() as ScrollContainer).ensure_control_visible(_items[best])


func _aim(event: InputEvent) -> void:
	var p: Player = main.player
	if event is InputEventMouseMotion:
		var turn := Settings.look((event as InputEventMouseMotion).relative) * _cam.fov / 68.0
		if selfie:
			_tilt = Vector2(clampf(_tilt.x - turn.x, -0.7, 0.7), clampf(_tilt.y + turn.y, -0.35, 0.35))
		else:
			p.yaw -= turn.x
			p.pitch = clampf(p.pitch - turn.y, -1.3, 0.9)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			match mb.button_index:
				MOUSE_BUTTON_LEFT: snap()
				MOUSE_BUTTON_WHEEL_UP: _cam.fov = maxf(_cam.fov * 0.9, 12.0)
				MOUSE_BUTTON_WHEEL_DOWN: _cam.fov = minf(_cam.fov / 0.9, 75.0)
	elif event is InputEventKey:
		if not event.pressed or event.is_echo():
			return
		var code := (event as InputEventKey).keycode
		if code in [KEY_ENTER, KEY_KP_ENTER]:
			snap()
		elif event.is_action_pressed("dien_thoai"):
			selfie = not selfie and p.riding == null
			_tilt = Vector2.ZERO
			if selfie:
				_cam.fov = 60.0
		elif code in [KEY_BACKSPACE, KEY_ESCAPE]:
			_stop_camera()
		elif not ["move_forward", "move_back", "move_left", "move_right"].any(func(a: String) -> bool: return event.is_action(a)):
			pass # các phím khác (đến nhanh, balo...) tạm khóa khi đang ngắm
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()
