class_name StatusBars
extends Control
## Các thanh góc trên bên trái: máu, thể lực, độ no, độ khát, thêm thanh xăng khi đang lái xe. Vòng tròn biểu tượng và thanh mảnh như ảnh mẫu của người dùng (27/12/2026).

const ROWS := [
	["health", Color("ff6b7d"), '<path d="M12 18.2C7.2 14.6 5.4 12.3 5.4 9.8 5.4 7.8 6.9 6.4 8.7 6.4c1.4 0 2.6.8 3.3 2 .7-1.2 1.9-2 3.3-2 1.8 0 3.3 1.4 3.3 3.4 0 2.5-1.8 4.8-6.6 8.4z"/>'],
	["stamina", Color("7feadf"), '<path d="M13.6 4.6 6.6 13.2h4.3l-1.1 6.2 7.2-8.9h-4.4z"/>'],
	["food", Color("ffbe5c"), '<path d="M7 5h1.2v4h.9V5h1.2v4h.9V5h1.2v4.6c0 1.2-.7 2-1.7 2.3V19H8.7v-7.1C7.7 11.600 7 10.800 7 9.600zM16.800 5v14h-1.900v-5.200h-1.400C13.500 9 14.500 5.800 16.800 5z"/>'],
	["drink", Color("6cbcff"), '<path d="M12 4.600c2.800 3.700 4.700 6.200 4.700 8.900a4.700 4.700 0 0 1-9.400 0c0-2.700 1.900-5.200 4.700-8.900z"/>'],
	["fuel", Color("d8e06a"), '<path d="M6.500 18.600V6.600c0-.7.5-1.200 1.200-1.200h4.900c.7 0 1.200.5 1.200 1.200v5.200h.6c.9 0 1.500.6 1.500 1.500v2.600c0 .9 1.100.9 1.100 0v-5l-1.700-1.900 1-.9 2 2.200c.2.200.3.500.3.800v4.900c0 2.700-4.100 2.700-4.100 0v-2.500h-.7v5.100zM8.100 7v3.200h4.100V7z" fill-rule="evenodd"/>'],
]
const LOW := 25.0

var vitals: Vitals
var ride := Callable() # xe đang lái (Vehicle) hoặc null
var _car: Vehicle
var unit := 1.0
var _icons: Array[ImageTexture] = []
var _shown := [100.0, 100.0, 100.0, 100.0, 100.0] # giá trị đang vẽ, trượt dần tới giá trị thật
var _flash := [0.0, 0.0, 0.0, 0.0, 0.0]
var _clock := 0.0
var _last := []


func resize_to(scale_: float) -> void:
	unit = scale_
	_icons.clear()
	for r: Array in ROWS:
		var c: String = "#" + (r[1] as Color).to_html(false)
		_icons.append(HudKit.svg('<circle cx="12" cy="12" r="10.800" fill="#12141f" fill-opacity="0.62" stroke="%s" stroke-width="1.500"/><g fill="%s">%s</g>' % [c, c, r[2]], 24.0, 24.0 * unit))
	size = Vector2(196, 139) * unit
	queue_redraw()


func flash(key: String) -> void:
	for i in 4:
		if ROWS[i][0] == key:
			_flash[i] = 1.0


func _process(delta: float) -> void:
	_clock += delta
	var state := []
	var was := _car
	_car = ride.call() if ride.is_valid() else null
	if _car != null and _car != was:
		_shown[4] = _car.fuel
	for i in 5 if _car else 4:
		var now: float = vitals.get(ROWS[i][0]) if i < 4 else _car.fuel
		_shown[i] = lerpf(_shown[i], now, 1.0 - exp(-delta * 9.0))
		if absf(_shown[i] - now) < 0.05:
			_shown[i] = now
		_flash[i] = maxf(_flash[i] - delta * 1.6, 0.0)
		var pulse := (0.5 + 0.5 * sin(_clock * 5.0)) if now < LOW else 0.0
		state.append_array([snappedf(_shown[i], 0.2), snappedf(maxf(_flash[i], pulse * 0.55), 0.05)])
	if vitals.winded:
		state.append(true)
	if state != _last: # đứng yên thì không vẽ lại
		_last = state
		queue_redraw()


func _draw() -> void:
	for i in 5 if _car else 4:
		if _last.is_empty() or _icons.is_empty():
			return
		var col: Color = ROWS[i][1]
		var glow: float = _last[i * 2 + 1]
		var y := 27.0 * i * unit
		draw_texture_rect(_icons[i], Rect2(Vector2(0, y).round(), Vector2(24, 24) * unit), false, Color.WHITE.lerp(Color(1.5, 1.5, 1.5), glow))
		var bar := Rect2(Vector2(29.0 * unit, y + 6.5 * unit).round(), (Vector2(156, 11) * unit).round())
		draw_rect(bar.grow(roundf(1.0 * unit)), Color(0.05, 0.055, 0.09, 0.62))
		draw_rect(bar, col.darkened(0.72) * Color(1, 1, 1, 0.62))
		var fill := bar
		fill.size.x = bar.size.x * clampf(_shown[i] / 100.0, 0.0, 1.0)
		var tint := col.lerp(Color.WHITE, glow * 0.7)
		if i == 1 and vitals.winded:
			tint = col.darkened(0.35)
		draw_rect(fill, tint)
		# Vạch mốc: dưới mốc này là lúc cần để ý.
		draw_rect(Rect2(bar.position + Vector2(roundf(bar.size.x * LOW / 100.0), 0), Vector2(maxf(1.0, roundf(1.5 * unit)), bar.size.y)), Color(0.05, 0.06, 0.1, 0.8))
