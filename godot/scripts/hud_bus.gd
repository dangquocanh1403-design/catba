class_name BusPanel
extends Control
## Bảng xe buýt góc phải dưới: đứng ở trạm thì hiện các tuyến ghé trạm và còn bao lâu xe tới; ngồi trên xe thì hiện các trạm phía trước (scripts/bus_lines.gd).

const WIDE := 340.0
const ROW := 23.0
const INK := Color("f2f4e4")
const DIM := Color("a9b1b8")

var lines: BusLines
var _unit := 1.0
var _now := {}


func follow(unit: float, area: Vector2, edge: float) -> void:
	var b := lines.board() if lines else {}
	visible = not b.is_empty()
	if b.is_empty():
		return
	var tall := (58.0 + ROW * (b.rows as Array).size()) * unit
	var box := Vector2(WIDE * unit, tall).round()
	position = (area - box - Vector2.ONE * edge).round()
	if b == _now and unit == _unit and size == box:
		return
	_now = b
	_unit = unit
	size = box
	queue_redraw()


func _draw() -> void:
	if _now.is_empty():
		return
	var f := get_theme_default_font()
	var u := _unit
	var hue: Color = _now.hue
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.055, 0.09, 0.82)
	back.set_corner_radius_all(int(9 * u))
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	var head := StyleBoxFlat.new()
	head.bg_color = hue.darkened(0.1)
	head.corner_radius_top_left = int(9 * u)
	head.corner_radius_top_right = int(9 * u)
	draw_style_box(head, Rect2(Vector2.ZERO, Vector2(size.x, 46.0 * u)))
	draw_string(f, Vector2(13, 20) * u, _now.title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 26 * u, _fit(f, _now.title, 16, size.x - 26 * u), Color.WHITE)
	draw_string(f, Vector2(13, 38) * u, _now.sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 26 * u, maxi(roundi(13 * u), 6), Color(1, 1, 1, 0.85))
	var y := 52.0 * u
	for r: Array in _now.rows:
		if r[2]:
			var on := StyleBoxFlat.new()
			on.bg_color = Color(1, 1, 1, 0.14)
			on.set_corner_radius_all(int(5 * u))
			draw_style_box(on, Rect2(Vector2(6 * u, y), Vector2(size.x - 12 * u, ROW * u)))
		var at := Vector2(18 * u, y + ROW * 0.5 * u)
		draw_circle(at, 4.6 * u, hue.lightened(0.25))
		if not r[3]:
			draw_circle(at, 2.4 * u, Color(0.05, 0.055, 0.09))
		draw_string(f, Vector2(31 * u, y + 16.5 * u), r[0], HORIZONTAL_ALIGNMENT_LEFT, 222 * u, _fit(f, r[0], 14, 222 * u), INK if r[2] or r[3] else INK.darkened(0.12))
		draw_string(f, Vector2(252 * u, y + 16.5 * u), "XUỐNG" if r[3] else r[1], HORIZONTAL_ALIGNMENT_RIGHT, 76 * u, maxi(roundi(13 * u), 6), hue.lightened(0.45) if r[3] else DIM)
		y += ROW * u


func _fit(f: Font, text: String, want: float, room: float) -> int:
	var px := maxi(roundi(want * _unit), 6)
	while px > 7 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	return px
