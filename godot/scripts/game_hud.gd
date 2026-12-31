class_name GameHud
extends CanvasLayer
## Giao diện trong game: bốn thanh trạng thái góc trên trái, minimap góc dưới trái, lời nhắc phím, bảng phím và thông số (F1), màn tối khi ngất.

const MARGIN := 20.0
const INTRO := 12.0 # giây hiện dòng nhắc phím lúc mới vào
const GEAR := '<circle cx="12" cy="12" r="11.200" fill="#12141f" fill-opacity="0.62"/><g fill="#eef1f7"><path fill-rule="evenodd" d="M12 7.200a4.800 4.800 0 1 0 0 9.600 4.800 4.800 0 0 0 0-9.600zm0 2.900a1.900 1.900 0 1 1 0 3.800 1.900 1.900 0 0 1 0-3.800z"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(0 12 12)"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(45 12 12)"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(90 12 12)"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(135 12 12)"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(180 12 12)"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(225 12 12)"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(270 12 12)"/><rect x="10.700" y="5" width="2.600" height="3.200" rx="0.600" transform="rotate(315 12 12)"/></g>'

var vitals: Vitals
var map: MiniMap
var bars: StatusBars
var fuel: FuelRing # đồng hồ xăng tròn trên minimap, chỉ hiện khi lái xe (scripts/hud_fuel.gd)
var safety: SafetyLamp # đèn báo mũ bảo hiểm, dây an toàn cạnh đồng hồ xăng (scripts/hud_safety.gd)
var speed: SpeedDial # đồng hồ tốc độ góc phải dưới, chỉ hiện khi lái xe (scripts/hud_speed.gd)
var pump: PumpPanel # mặt số trụ bơm, hiện khi đổ xăng (scripts/hud_pump.gd)
var bus: BusPanel # bảng trạm xe buýt, trạm kế khi ngồi xe (scripts/hud_bus.gd)
var money: MoneyTag # tiền mặt, tiền trong tài khoản góc phải trên (scripts/hud_money.gd)
var big: BigMap # bản đồ lớn (scripts/big_map.gd)
var nav: NavTip # lời dẫn đường trên minimap (scripts/hud_nav.gd)
var on_big_map := Callable() # main.gd gán: mở bản đồ lớn ở đúng chỗ người chơi
var help: Label # bảng phím, tọa độ, FPS: main.gd ghi chữ vào đây
var prompt: Label
var _toast := ""
var _toast_left := 0.0
var _curtain: ColorRect
var _faint: Label
var _unit := 0.0
var phone: Phone # main.gd gán
var modal: Control # bảng đang mở (cài đặt, balo, bản đồ); mỗi lúc chỉ một bảng
var gear: Button # nút bánh răng góc trên phải
var _fps: Label


func _init(state: Vitals) -> void:
	vitals = state
	map = MiniMap.new()
	add_child(map)
	nav = NavTip.new()
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.visible = false
	add_child(nav)
	bars = StatusBars.new()
	bars.vitals = vitals
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bars)
	fuel = FuelRing.new()
	fuel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fuel.visible = false
	add_child(fuel)
	safety = SafetyLamp.new()
	safety.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safety.visible = false
	add_child(safety)
	speed = SpeedDial.new()
	speed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed.visible = false
	add_child(speed)
	pump = PumpPanel.new()
	pump.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pump.visible = false
	add_child(pump)
	bus = BusPanel.new()
	bus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bus.visible = false
	add_child(bus)
	money = MoneyTag.new()
	money.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(money)
	help = _text(HORIZONTAL_ALIGNMENT_LEFT)
	help.visible = false
	prompt = _text(HORIZONTAL_ALIGNMENT_CENTER)
	big = BigMap.new(map)
	add_child(big)
	_curtain = ColorRect.new()
	_curtain.color = Color(0.02, 0.02, 0.04, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.visible = false
	add_child(_curtain)
	_faint = _text(HORIZONTAL_ALIGNMENT_CENTER)
	_faint.text = "Bạn đã kiệt sức"
	_faint.modulate.a = 0.0
	_fps = _text(HORIZONTAL_ALIGNMENT_RIGHT)
	_fps.visible = false
	gear = Button.new()
	gear.flat = true
	gear.focus_mode = Control.FOCUS_NONE
	gear.tooltip_text = "Cài đặt (Esc)"
	gear.modulate.a = 0.75
	add_child(gear)
	vitals.changed.connect(bars.flash)
	say("Esc: cài đặt    %s: bản đồ, chỉ đường    %s: điện thoại    %s: bảng phím và thông số" % [Keys.text("ban_do"), Keys.text("dien_thoai"), Keys.text("bang_phim")], INTRO)


func _text(align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(l)
	return l


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var area := get_viewport().get_visible_rect().size
	var screen := clampf(minf(area.y / 900.0, area.x / 1200.0), 0.6, 3.0)
	_unit = screen * Settings.number("co_giao_dien") / 100.0
	var edge := roundf(MARGIN * _unit)
	bars.resize_to(_unit)
	bars.position = Vector2(edge, edge)
	map.resize_to(_unit)
	map.position = Vector2(edge, area.y - edge - map.size.y)
	nav.resize_to(_unit, map.size.x)
	nav.position = Vector2(edge, map.position.y - nav.size.y - roundf(13.0 * _unit)) # chừa chỗ chữ N trên viền
	fuel.resize_to(_unit)
	safety.resize_to(_unit)
	speed.resize_to(_unit)
	pump.resize_to(_unit)
	pump.position = (area - pump.size - Vector2.ONE * edge).round()
	big.resize_to(area, _unit)
	for l: Label in [help, prompt, _faint]:
		var big := 34.0 if l == _faint else (15.0 if l == help else 18.0)
		l.add_theme_font_size_override("font_size", roundi(big * _unit))
		l.add_theme_constant_override("outline_size", roundi(5.0 * _unit))
	help.position = Vector2(edge, edge + bars.size.y + 12.0 * _unit)
	_curtain.size = area
	gear.icon = HudKit.svg(GEAR, 24.0, roundf(30.0 * screen))
	gear.size = Vector2(38, 38) * screen
	gear.position = Vector2(area.x - gear.size.x - 14.0 * screen, 14.0 * screen).round()
	money.resize_to(_unit)
	money.position = Vector2(area.x - money.size.x - 16.0 * screen, gear.position.y + gear.size.y + 6.0 * screen).round()
	_fps.add_theme_font_size_override("font_size", roundi(16.0 * screen))
	_fps.add_theme_constant_override("outline_size", roundi(5.0 * screen))
	_fps.size = Vector2(110.0 * screen, 0)
	_fps.position = gear.position + Vector2(-116.0, 8.0) * screen
	for c in get_children():
		if c.has_method("fit"):
			c.fit(area)
	_faint.size = Vector2(area.x, 60.0 * _unit)
	_faint.position = Vector2(0, area.y * 0.5 - 30.0 * _unit)


func _place_fuel(delta: float) -> void:
	fuel.follow(delta)
	if fuel.visible: # nằm trên minimap; đang có lời dẫn đường thì nhích lên trên nó
		var under := get_viewport().get_visible_rect().size.y - roundf(MARGIN * _unit)
		if nav.visible:
			under = nav.position.y - roundf(8.0 * _unit)
		elif map.visible:
			under = map.position.y - roundf(13.0 * _unit)
		fuel.position = Vector2(map.position.x, under - fuel.size.y)
	safety.follow(delta)
	safety.position = fuel.position + Vector2(fuel.size.x + roundf(8.0 * _unit), 0)


func _place_speed(delta: float) -> void:
	speed.follow(delta)
	if speed.visible: # điện thoại trượt lên cùng góc thì đồng hồ dạt sang trái
		var area := get_viewport().get_visible_rect().size
		var edge := roundf(MARGIN * _unit)
		var right := area.x - edge
		if phone != null and phone.visible:
			right = lerpf(right, minf(right, phone.position.x - edge), phone.shown())
		speed.position = Vector2(right - speed.size.x, area.y - edge - speed.size.y).round()


## Thêm một bảng (cài đặt, balo, bản đồ) nằm trên HUD. Bảng có thể có: fit(area) khi đổi cỡ cửa sổ, opened(), closed().
func add_panel(panel: Control) -> void:
	add_child(panel)
	if is_node_ready() and panel.has_method("fit"):
		panel.fit(get_viewport().get_visible_rect().size)


## Mở một bảng, đóng bảng đang mở trước đó, thả chuột ra.
func open_modal(panel: Control) -> void:
	if modal != null:
		close_modal()
	modal = panel
	var who := get_parent()
	if who.get("player") != null:
		who.player._set_captured(false)
	if who.get("camera") != null:
		who.camera._set_captured(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if panel.has_method("fit"):
		panel.fit(get_viewport().get_visible_rect().size)
	panel.show()
	if panel.has_method("opened"):
		panel.opened()


func close_modal() -> void:
	if modal == null:
		return
	var was := modal
	modal = null
	was.hide()
	if was.has_method("closed"):
		was.closed()


## Đọc lại cài đặt giao diện.
func refresh() -> void:
	map.visible = Settings.on("hien_minimap")
	bars.visible = Settings.on("hien_thanh")
	_layout()


func set_fps(on: bool) -> void:
	_fps.visible = on
	if on:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()


func say(text: String, seconds: float) -> void:
	_toast = text
	_toast_left = seconds


## Lời nhắc giữa màn hình phía dưới: `now` là việc làm được ngay (lên thuyền, đang lái), không có thì tới lời báo ngắn, rồi tới đói khát.
func set_prompt(now: String, walking: bool) -> void:
	var text := now
	if text == "" and _toast_left > 0.0:
		text = _toast
	if text == "" and walking:
		var need := PackedStringArray()
		if vitals.food < StatusBars.LOW:
			need.append(Keys.text("an") + ": ăn")
		if vitals.drink < StatusBars.LOW:
			need.append(Keys.text("uong") + ": uống nước")
		text = "   ".join(need)
	if prompt.text == text:
		return
	prompt.text = text
	prompt.reset_size()
	_place_prompt()


## Giữa màn hình phía dưới, chừa chỗ minimap và đồng hồ tốc độ; không đủ chỗ giữa hai cái thì nằm phía trên đồng hồ.
func _place_prompt() -> void:
	var area := get_viewport().get_visible_rect().size
	var gap := 16.0 * _unit
	var left := maxf((area.x - prompt.size.x) * 0.5, map.position.x + map.size.x + gap)
	var low := area.y - 40.0 * _unit
	var corner: Control = bus if bus.visible else pump if pump.visible else speed
	if corner.visible and left + prompt.size.x > corner.position.x - gap:
		left = corner.position.x - gap - prompt.size.x
		if left < map.position.x + map.size.x + gap:
			left = maxf((area.x - prompt.size.x) * 0.5, gap)
			low = minf(corner.position.y, fuel.position.y if fuel.visible else corner.position.y) - gap
			if phone != null and phone.visible:
				left = maxf(minf(left, phone.position.x - gap - prompt.size.x), gap)
	prompt.position = Vector2(left, low - prompt.size.y).round()


func _process(delta: float) -> void:
	_place_fuel(delta)
	_place_speed(delta)
	pump.follow()
	bus.follow(_unit, get_viewport().get_visible_rect().size, roundf(MARGIN * _unit))
	_place_prompt()
	_toast_left -= delta


## Tối dần, làm `then`, rồi sáng lại.
func black_out(then: Callable, words := "Bạn đã kiệt sức") -> void:
	_faint.text = words
	_curtain.visible = true
	var t := create_tween()
	t.tween_property(_curtain, "color:a", 1.0, 1.1)
	t.parallel().tween_property(_faint, "modulate:a", 1.0, 1.1)
	t.tween_interval(1.2)
	t.tween_callback(then)
	t.tween_interval(0.5)
	t.tween_property(_curtain, "color:a", 0.0, 1.0)
	t.parallel().tween_property(_faint, "modulate:a", 0.0, 0.7)
	t.tween_callback(_curtain.hide)


## Mở, đóng bản đồ lớn; balo cũng gọi được hàm này.
func open_big_map() -> void:
	if on_big_map.is_valid():
		on_big_map.call()
