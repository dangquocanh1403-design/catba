class_name MoneyTag
extends Control
## Góc phải trên, dưới nút bánh răng: tiền mặt (xanh lá) và tiền trong tài khoản (xanh dương). Vừa thu chi thì hiện thêm dòng cộng, trừ vài giây.

const CASH := Color("8df0a4")
const BANK := Color("9fd2ff")
const LESS := Color("ff9c94")
const HOLD := 3.5 # giây hiện dòng cộng trừ

var wallet: Wallet
var _u := 1.0
var _left := 0.0
var _delta := [0, 0] # tiền mặt, tài khoản: cộng dồn trong lúc còn hiện


func setup(w: Wallet) -> void:
	wallet = w
	w.changed.connect(_moved)
	queue_redraw()


func resize_to(unit: float) -> void:
	_u = unit
	size = (Vector2(330, 60) * unit).round()
	queue_redraw()


func _moved(tx: Dictionary) -> void:
	if _left <= 0.0:
		_delta = [0, 0]
	_delta[0] += int(tx.cash)
	_delta[1] += int(tx.bank)
	_left = HOLD
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		set_process(false)
		queue_redraw()


func _draw() -> void:
	if wallet == null:
		return
	var f := get_theme_default_font()
	for k in 2:
		var px := maxi(roundi([23.0, 16.0][k] * _u), 8)
		var y: float = [22.0, 45.0][k] * _u
		var text := "Vô hạn" if wallet.endless else Wallet.vnd([wallet.cash, wallet.bank][k])
		var right := size.x
		_write(f, text, right, y, px, [CASH, BANK][k])
		right -= f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 10.0 * _u
		if k == 1:
			_write(f, "Tài khoản", right, y, maxi(roundi(12.0 * _u), 7), Color(1, 1, 1, 0.7))
			right -= 66.0 * _u
		if _left > 0.0 and _delta[k] != 0:
			_write(f, ("+" if _delta[k] > 0 else "") + Wallet.vnd(_delta[k]), right, y, maxi(roundi(15.0 * _u), 8), CASH if _delta[k] > 0 else LESS)


func _write(f: Font, text: String, right: float, y: float, px: int, col: Color) -> void:
	var at := Vector2(right - f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, y).round()
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(roundi(5.0 * _u), 2), Color(0, 0, 0, 0.75))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
