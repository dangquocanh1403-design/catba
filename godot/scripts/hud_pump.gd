class_name PumpPanel
extends Control
## Mặt số trụ bơm góc phải dưới, hiện khi đang cầm vòi hoặc đứng cạnh vòi đang cắm: số tiền, số lít, đơn giá, bình đầy tới đâu (scripts/refuel.gd).

const WIDE := Vector2(268, 172)
const INK := Color("f2f4e4")
const DIM := Color("a9b1b8")
const GLOW := Color("9ff0c8")
const HUES := {"xang": Color("ef7d31"), "dau": Color("16a39a"), "dien": Color("3f8fe0")}

var refuel: Refuel
var _unit := 1.0
var _last := []


func resize_to(unit: float) -> void:
	_unit = unit
	size = (WIDE * unit).round()
	queue_redraw()


func follow() -> void:
	var g := refuel.shown() if refuel else null
	visible = g != null
	if g == null:
		return
	var car: Vehicle = g.car if g.car else refuel._near
	if car and Refuel.CAPS[car.kind].fuel != g.fuel:
		car = null
	var state := [g.grade, g.fuel, g.money(), snappedf(g.litres, 0.01), car.title() if car else "", snappedf(car.fuel, 0.2) if car else -1.0, g.done]
	if state != _last:
		_last = state
		queue_redraw()


func _draw() -> void:
	if _last.is_empty():
		return
	var f := get_theme_default_font()
	var u := _unit
	var hue: Color = HUES[_last[1]]
	var power: bool = _last[1] == "dien"
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.055, 0.09, 0.80)
	box.set_corner_radius_all(int(9 * u))
	box.border_color = Color(hue, 0.8)
	box.set_border_width_all(int(maxf(1.5 * u, 1.0)))
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var head := StyleBoxFlat.new()
	head.bg_color = hue.darkened(0.12)
	head.corner_radius_top_left = int(8 * u)
	head.corner_radius_top_right = int(8 * u)
	draw_style_box(head, Rect2(Vector2.ONE * 2.0 * u, Vector2(size.x - 4.0 * u, 26.0 * u)))
	var px := func(n: float) -> int: return maxi(roundi(n * u), 6)
	draw_string(f, Vector2(0, 20.5 * u), _last[0] if power else ("DẦU " if _last[1] == "dau" else "XĂNG ") + str(_last[0]), HORIZONTAL_ALIGNMENT_CENTER, size.x, px.call(15), Color.WHITE)
	var rows := [["Số tiền (đ)", Refuel.digits(_last[2])], ["Số kWh" if power else "Số lít", ("%.2f" % _last[3]).replace(".", ",")]]
	for k in 2:
		var y := (33.0 + 35.0 * k) * u
		var slot := StyleBoxFlat.new()
		slot.bg_color = Color("10211c")
		slot.set_corner_radius_all(int(4 * u))
		draw_style_box(slot, Rect2(Vector2(104 * u, y), Vector2(154 * u, 30 * u)))
		draw_string(f, Vector2(12 * u, y + 20.5 * u), rows[k][0], HORIZONTAL_ALIGNMENT_LEFT, 92 * u, px.call(14), INK)
		draw_string(f, Vector2(104 * u, y + 23.5 * u), rows[k][1], HORIZONTAL_ALIGNMENT_RIGHT, 146 * u, px.call(23), GLOW)
	draw_string(f, Vector2(12 * u, 119.0 * u), "Đơn giá", HORIZONTAL_ALIGNMENT_LEFT, -1, px.call(13), DIM)
	draw_string(f, Vector2(104 * u, 119.0 * u), "%s đ/%s" % [Refuel.digits(Refuel.PRICE.get(_last[0], 0)), "kWh" if power else "lít"], HORIZONTAL_ALIGNMENT_RIGHT, 146 * u, px.call(13), DIM)
	var full: float = _last[5]
	var name_: String = _last[4]
	var note := "Chưa có xe trong tầm dây" if full < 0.0 else name_.left(1).to_upper() + name_.substr(1)
	draw_string(f, Vector2(12 * u, 142.0 * u), note, HORIZONTAL_ALIGNMENT_LEFT, 180 * u, px.call(14), INK)
	if full < 0.0:
		return
	draw_string(f, Vector2(150 * u, 142.0 * u), "ĐẦY" if full >= 99.5 else "%d%%" % int(full), HORIZONTAL_ALIGNMENT_RIGHT, 106 * u, px.call(14), GLOW if full >= 99.5 else INK)
	var bar := Rect2(Vector2(12, 151) * u, Vector2(244, 9) * u)
	draw_rect(bar, Color(1, 1, 1, 0.14))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(full / 100.0, 0.0, 1.0), bar.size.y)), hue.lightened(0.12))
