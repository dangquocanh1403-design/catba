class_name FuelRing
extends Control
## Đồng hồ xăng: vòng tròn nhỏ góc trái dưới, ngay trên minimap, chỉ hiện khi đang lái xe. Vòng ngắn dần theo xăng, sắp hết thì đỏ và nhấp nháy.

const PUMP := '<path fill="#f2f4e4" d="M6.500 18.600V6.600c0-.7.5-1.200 1.200-1.200h4.900c.7 0 1.200.5 1.200 1.200v5.200h.6c.9 0 1.500.6 1.500 1.500v2.600c0 .9 1.100.9 1.100 0v-5l-1.700-1.900 1-.9 2 2.200c.2.200.3.500.3.800v4.900c0 2.700-4.100 2.700-4.100 0v-2.500h-.7v5.100zM8.100 7v3.200h4.100V7z" fill-rule="evenodd"/>'
const BOLT := '<path fill="#f2f4e4" d="M13.600 4.600 6.600 13.200h4.300l-1.100 6.200 7.200-8.900h-4.400z"/>'
const FULL := Color("d8e06a")
const EMPTY := Color("ff6257")
const WIDE := 46.0

var ride := Callable() # trả về xe đang lái (Vehicle) hoặc null
var _car: Vehicle
var _unit := 1.0
var _pump: ImageTexture
var _bolt: ImageTexture
var _shown := 100.0
var _clock := 0.0
var _last := []


func resize_to(unit: float) -> void:
	_unit = unit
	size = Vector2.ONE * roundf(WIDE * unit)
	_pump = HudKit.svg(PUMP, 24.0, roundf(24.0 * unit))
	_bolt = HudKit.svg(BOLT, 24.0, roundf(24.0 * unit))
	queue_redraw()


func follow(delta: float) -> void:
	var was := _car
	_car = ride.call() if ride.is_valid() else null
	visible = _car != null and not _car.pedalled()
	if not visible:
		return
	_clock += delta
	_shown = _car.fuel if _car != was else lerpf(_shown, _car.fuel, 1.0 - exp(-delta * 9.0))
	var pulse := 0.5 + 0.5 * sin(_clock * 5.0) if _car.fuel <= Vehicle.FUEL_LOW else 0.0
	var state := [snappedf(_shown, 0.2), snappedf(pulse, 0.05), _car.electric()]
	if state != _last: # không đổi thì không vẽ lại
		_last = state
		queue_redraw()


func _draw() -> void:
	if _last.is_empty():
		return
	var mid := size * 0.5
	var r := size.x * 0.5 - 3.5 * _unit
	var low: bool = _car != null and _car.fuel <= Vehicle.FUEL_LOW
	var col := EMPTY.lerp(Color.WHITE, float(_last[1]) * 0.45) if low else FULL
	draw_circle(mid, size.x * 0.5, Color(0.05, 0.055, 0.09, 0.62), true, -1.0, true)
	draw_arc(mid, r, 0.0, TAU, 64, Color(col.darkened(0.7), 0.75), 4.0 * _unit, true)
	var full := clampf(_shown / 100.0, 0.0, 1.0)
	if full > 0.004:
		draw_arc(mid, r, -PI * 0.5, -PI * 0.5 + TAU * full, maxi(3, int(64 * full)), col, 4.0 * _unit, true)
	var pic := _bolt if _last[2] else _pump
	draw_texture(pic, (mid - pic.get_size() * 0.5).round(), EMPTY.lightened(0.3) if low else Color.WHITE)
