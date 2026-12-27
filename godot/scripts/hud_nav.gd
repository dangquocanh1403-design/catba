class_name NavTip
extends Control
## Lời dẫn đường ngay trên minimap: mũi tên rẽ, câu dẫn, điểm đến và quãng còn lại.

const SHAPES := {
	"left": '<path d="M9 4 3 10l6 6v-4h5.500a2 2 0 0 1 2 2v6h4v-6a6 6 0 0 0-6-6H9z"/>',
	"right": '<path d="M15 4l6 6-6 6v-4H9.500a2 2 0 0 0-2 2v6h-4v-6a6 6 0 0 1 6-6H15z"/>',
	"ahead": '<path d="M12 2.500 4.500 10H10v11h4V10h5.500z"/>',
	"boat": '<path d="M3 14h18l-3 6H6zM11 3v9.500H4.500zM13 5.500l5.500 7H13z"/>',
	"none": '<path d="M12 21.500C7.500 16 5 13 5 9.500a7 7 0 0 1 14 0c0 3.500-2.500 6.500-7 12z"/>',
}

var _unit := 1.0
var _icons := {}
var _icon := ""
var _tip := ""
var _where := ""


func resize_to(unit: float, wide: float) -> void:
	_unit = unit
	size = Vector2(wide, 52.0 * unit).round()
	_icons.clear()
	for k: String in SHAPES:
		_icons[k] = HudKit.svg('<g fill="#ffffff">%s</g>' % SHAPES[k], 24.0, 28.0 * unit)
	queue_redraw()


func tell(icon: String, tip: String, where: String) -> void:
	visible = icon != ""
	if icon == _icon and tip == _tip and where == _where:
		return
	_icon = icon
	_tip = tip
	_where = where
	queue_redraw()


func _draw() -> void:
	if not _icons.has(_icon):
		return
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.055, 0.06, 0.1, 0.8)
	back.corner_detail = 1 # góc vát cùng kiểu khung minimap
	back.set_corner_radius_all(roundi(MiniMap.NICK * _unit))
	back.corner_radius_top_left = roundi(14 * _unit)
	back.corner_radius_bottom_right = roundi(14 * _unit)
	draw_style_box(back, Rect2(Vector2.ZERO, size))
	var chip := StyleBoxFlat.new()
	chip.bg_color = MiniMap.ROUTE
	chip.corner_detail = 1
	chip.set_corner_radius_all(roundi(4 * _unit))
	chip.corner_radius_top_left = roundi(10 * _unit)
	chip.corner_radius_bottom_right = roundi(10 * _unit)
	var m := 6.0 * _unit
	draw_style_box(chip, Rect2(m, m, size.y - m * 2, size.y - m * 2))
	draw_texture_rect(_icons[_icon], Rect2(Vector2.ONE * m * 2.0, Vector2.ONE * (size.y - m * 4)), false)
	var font := get_theme_default_font()
	var x := size.y + 3.0 * _unit
	var room := size.x - x - 8.0 * _unit
	for l: Array in [[_tip, 15.0, 21.0, Color.WHITE], [_where, 12.5, 40.0, Color(1.0, 0.78, 0.88)]]:
		var px := roundi(float(l[1]) * _unit)
		while px > 8 and font.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room and px > roundi(11.0 * _unit): # câu dài thì chữ nhỏ lại một chút
			px -= 1
		var line := TextLine.new()
		line.add_string(l[0], font, px)
		line.width = room
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.draw(get_canvas_item(), Vector2(x, float(l[2]) * _unit - line.get_line_ascent()), l[3])
