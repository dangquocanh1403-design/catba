class_name SafetyLamp
extends Control
## Đèn báo mũ bảo hiểm (xe máy) hoặc dây an toàn (ô tô), nằm cạnh đồng hồ xăng khi đang lái: đỏ nhấp nháy là chưa đội, chưa thắt; xanh nhạt là xong.

## Hình người đeo dây chéo như đèn báo trên bảng đồng hồ ô tô.
const BELT := '<circle cx="12" cy="6.300" r="2.700" fill="#fff"/><path fill="#fff" d="M6.700 18.800v-4.900c0-2.300 1.600-3.900 3.800-3.900h3c2.200 0 3.800 1.600 3.800 3.900v4.900z"/><path stroke="#0d0e17" stroke-width="2" d="M16.200 9.600 7.400 19" fill="none"/>'
const HELMET := '<path fill="#fff" d="M4.600 13.900C4.600 8.900 8 5.400 12.300 5.400c3.900 0 6.700 2.800 7.100 6.500l2 1.100c.5.300.3 1-.2 1h-7.300l-1.700 2.200H7.200c-1.600 0-2.600-.9-2.600-2.300z"/><path stroke="#fff" stroke-width="1.300" fill="none" d="M8.600 16.200c.4 1.900 2.300 3 5 2.900"/>'
const DONE := Color("7fd6c4")
const MISSING := Color("ff6257")

var ride := Callable()
var _car: Vehicle
var _unit := 1.0
var _pics := {}
var _clock := 0.0
var _last := []


func resize_to(unit: float) -> void:
	_unit = unit
	size = Vector2.ONE * roundf(FuelRing.WIDE * unit)
	_pics = {true: HudKit.svg(HELMET, 24.0, roundf(27.0 * unit)), false: HudKit.svg(BELT, 24.0, roundf(27.0 * unit))}
	queue_redraw()


func follow(delta: float) -> void:
	_car = ride.call() if ride.is_valid() else null
	visible = _car != null and _car.state == Vehicle.DRIVING and _car.rider.gear != null and not _car.pedalled()
	if not visible:
		return
	_clock += delta
	var done := _car.rider.gear.ready_to_go()
	var state := [done, bool(_car.spec.bike), 0.0 if done else snappedf(0.5 + 0.5 * sin(_clock * 6.5), 0.05)]
	if state != _last:
		_last = state
		queue_redraw()


func _draw() -> void:
	if _last.is_empty():
		return
	var mid := size * 0.5
	var col := DONE if _last[0] else MISSING.lerp(Color.WHITE, float(_last[2]) * 0.35)
	draw_circle(mid, size.x * 0.5, Color(0.05, 0.055, 0.09, 0.62) if _last[0] else Color(0.30, 0.03, 0.04, 0.55 + 0.25 * float(_last[2])), true, -1.0, true)
	draw_arc(mid, size.x * 0.5 - 1.5 * _unit, 0.0, TAU, 48, Color(col, 0.45 if _last[0] else 0.95), 1.6 * _unit, true)
	var pic: ImageTexture = _pics[_last[1]]
	draw_texture(pic, (mid - pic.get_size() * 0.5).round(), col)
