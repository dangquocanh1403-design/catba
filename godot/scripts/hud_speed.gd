class_name SpeedDial
extends Control
## Đồng hồ tốc độ: mặt tròn góc phải dưới, chỉ hiện khi đang lái xe. Kim và số to chỉ km/h, thang đo theo tốc độ tối đa của từng kiểu xe.

const WIDE := 176.0
const FROM := deg_to_rad(140.0) # góc kim ở số 0 (0 độ là bên phải, quay theo chiều kim đồng hồ)
const SWEEP := deg_to_rad(260.0)
const TEAL := Color("4fd0c0")
const SAND := Color("f0cf7c")
const HOT := Color("ff6257")
const INK := Color("f2f4e4")

var ride := Callable() # trả về xe đang lái (Vehicle) hoặc null
var kmh := 0.0 # số đang hiện trên mặt đồng hồ
var full := 160.0 # số lớn nhất trên thang
var _step := 20.0
var _top := 140.0
var _car: Vehicle
var _unit := 1.0
var _back := false
var _last := []
var _hand: Control # kim và số: vẽ lại khi tốc độ đổi, mặt đồng hồ thì giữ nguyên


func _init() -> void:
	_hand = Control.new()
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.draw.connect(_draw_hand)
	add_child(_hand)


func resize_to(unit: float) -> void:
	_unit = unit
	size = Vector2.ONE * roundf(WIDE * unit)
	_hand.size = size
	queue_redraw()
	_hand.queue_redraw()


## Thang đo: vạch số cách nhau 20 km/h (xe chậm thì 10), số cuối cao hơn tốc độ tối đa ít nhất nửa vạch.
func scale_for(top: float) -> void:
	_top = top
	_step = 20.0 if top > 40.0 else 10.0
	full = ceilf((top + _step * 0.5) / _step) * _step
	queue_redraw()


func follow(delta: float) -> void:
	var was := _car
	_car = ride.call() if ride.is_valid() else null
	visible = _car != null
	if _car == null:
		return
	var now := absf(_car.speed) * 3.6
	if _car != was:
		kmh = now
		scale_for(float(_car.spec.top))
	else:
		kmh = lerpf(kmh, now, 1.0 - exp(-delta * 14.0))
	if kmh < 0.3 and now < 0.3:
		kmh = 0.0
	_back = _car.speed < -0.3
	var state := [snappedf(kmh, 0.1), _back, full]
	if state != _last: # không đổi thì không vẽ lại
		_last = state
		_hand.queue_redraw()


func _angle(v: float) -> float:
	return FROM + SWEEP * clampf(v / full, 0.0, 1.0)


func _words(on: Control, text: String, at: Vector2, px: float, col: Color) -> void:
	var font := get_theme_default_font()
	var s := maxi(1, roundi(px * _unit))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	on.draw_string(font, (at + Vector2(-w * 0.5, (font.get_ascent(s) - font.get_descent(s)) * 0.5)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)


func _draw() -> void:
	var mid := size * 0.5
	var u := _unit
	draw_circle(mid, mid.x, Color(0.05, 0.055, 0.09, 0.66), true, -1.0, true)
	draw_arc(mid, mid.x - 1.5 * u, 0.0, TAU, 96, Color(SAND, 0.55), 1.5 * u, true)
	var r := mid.x - 9.0 * u
	draw_arc(mid, r, FROM, FROM + SWEEP, 80, Color(TEAL.darkened(0.65), 0.8), 5.0 * u, true)
	draw_arc(mid, r, _angle(_top), FROM + SWEEP, 16, Color(HOT, 0.85), 5.0 * u, true)
	var small := _step / 4.0 if _step > 10.0 else _step / 2.0
	for i in int(roundf(full / small)) + 1:
		var v := i * small
		var big := is_zero_approx(fmod(v, _step))
		var d := Vector2.from_angle(_angle(v))
		var col := HOT if v > _top else INK
		draw_line(mid + d * (r - 5.0 * u), mid + d * (r - (13.0 if big else 9.0) * u), Color(col, 0.95 if big else 0.5), (2.2 if big else 1.2) * u, true)
		if big:
			_words(self, str(int(v)), mid + d * (r - 23.0 * u), 11.5, Color(col, 0.95))


func _draw_hand() -> void:
	var mid := size * 0.5
	var u := _unit
	var r := mid.x - 9.0 * u
	var a := _angle(kmh)
	if kmh > 0.5:
		_hand.draw_arc(mid, r, FROM, a, maxi(3, int(80.0 * kmh / full)), TEAL, 5.0 * u, true)
	var d := Vector2.from_angle(a)
	var side := d.orthogonal()
	_hand.draw_colored_polygon(PackedVector2Array([mid + d * (r - 33.0 * u), mid + side * 3.5 * u - d * 10.0 * u, mid - side * 3.5 * u - d * 10.0 * u]), SAND)
	_hand.draw_line(mid - d * 9.0 * u, mid + d * (r - 34.0 * u), SAND, 1.5 * u, true) # làm mượt mép kim
	_hand.draw_circle(mid, 6.5 * u, Color("1b2030"), true, -1.0, true)
	_hand.draw_circle(mid, 3.0 * u, SAND, true, -1.0, true)
	_words(_hand, str(roundi(kmh)), mid + Vector2(0, 36.0) * u, 30.0, INK)
	_words(_hand, "LÙI" if _back else "km/h", mid + Vector2(0, 60.0) * u, 12.0, SAND if _back else Color(INK, 0.75))
