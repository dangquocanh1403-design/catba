class_name StyleVisit
extends Node
## Đổi quần áo, phụ kiện, tóc, râu, hình xăm tại cửa hàng: đứng cạnh giá treo, quầy, gương, ghế cắt tóc hay ghế xăm rồi bấm phím nhặt đồ (G).
## Màn hình chọn là CharCreator ở chế độ cửa hàng; giá ở StylePrice, tiền trừ qua Wallet.

const REACH := 1.7 # m

const MODE := {StyleShops.CLOTH: "quan_ao", StyleShops.HAIR: "toc", StyleShops.TATTOO: "xam"}
const ASK := {"quan_ao": "THỬ VÀ MUA QUẦN ÁO, PHỤ KIỆN", "toc": "CẮT TÓC, NHUỘM TÓC, TỈA RÂU", "xam": "XĂM HÌNH, SỬA HOẶC XÓA HÌNH XĂM"}
const THANKS := {"quan_ao": "Đồ cũ cất trong tủ, lần sau tới mặc lại không mất tiền", "toc": "Kiểu tóc mới hợp với bạn lắm", "xam": "Hình xăm đẹp lắm, mặc đồ hở chỗ xăm là thấy"}

var main: Node
var desks: Array = []


func setup(of: Node, list: Array) -> void:
	main = of
	desks = list


## Chỗ phục vụ gần nhất trong tầm với, rỗng nếu không có.
func near() -> Dictionary:
	var p: Player = main.player
	if p == null or p.riding != null or main.hud.modal != null:
		return {}
	var best := {}
	var far := REACH
	for d: Dictionary in desks:
		var off: Vector3 = p.global_position - (d.at as Vector3)
		if absf(off.y) < 1.2 and Vector2(off.x, off.z).length() < far:
			far = Vector2(off.x, off.z).length()
			best = d
	return best


func prompt() -> String:
	var d := near()
	if d.is_empty():
		return ""
	return Keys.text("nhat_do") + ": " + ASK[MODE[d.shop]]


func take(event: InputEvent) -> bool:
	if not event.is_action_pressed("nhat_do"):
		return false
	var d := near()
	if d.is_empty():
		return false
	open(MODE[d.shop])
	return true


func open(shop: String) -> CharCreator:
	var c: CharCreator = main.edit_person(false, shop)
	if c == null:
		return null
	c.done.connect(func(look: Dictionary) -> void:
		if look.is_empty():
			return
		var text := "Đã trả %s. " % Wallet.vnd(c.paid) if c.paid > 0 else ""
		main.hud.say(text + THANKS[shop], 4.0))
	return c
