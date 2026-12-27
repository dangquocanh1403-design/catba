class_name Vitals
extends Node
## Máu, thể lực, độ no, độ khát của người chơi (0–100, thanh đầy là tốt). Chỉ chạy khi đang ở trong thân nhân vật, không chạy lúc bay xem map.
## Các con số tốc độ là luật chơi tự đặt, chỉnh ở các hằng bên dưới.

signal fainted # hết máu
signal changed(key: String) # vừa ăn, uống, bị đau: HUD nháy thanh tương ứng

const FOOD_TIME := 60.0 * 60.0 # giây để thanh no từ đầy về 0 khi đi lại bình thường
const DRINK_TIME := 40.0 * 60.0
const EFFORT := 2.0 # chạy nhanh hoặc bơi: đói, khát nhanh gấp chừng này
const SPRINT_TIME := 70.0 # giây chạy nhanh liên tục thì cạn thể lực
const REST_TIME := 9.0 # giây nghỉ để thể lực đầy lại
const REST_DELAY := 0.9
const WINDED := 25.0 # cạn thể lực thì phải hồi tới mức này mới chạy nhanh lại được
const JUMP_COST := 3.0
const STARVE := 100.0 / 300.0 # máu mất mỗi giây khi thanh no (hoặc khát) đã về 0
const HEAL := 0.6 # máu hồi mỗi giây khi còn no và không khát
const SAFE_FALL := 9.5 # m/s lúc chạm đất: rơi khoảng 4,6 m trở xuống không đau
const DEADLY_FALL := 19.0 # rơi khoảng 18 m
const CRASH_MOST := 45.0 # một vụ đâm xe (đâm, văng, lăn) mất nhiều nhất chừng này máu
const CRASH_TIME := 6.0 # giây: các cú va cách nhau ngắn hơn mức này tính chung một vụ
const BITE_WAIT := 2.5 # giây giữa hai lần ăn, uống

var health := 100.0
var stamina := 100.0
var food := 100.0
var drink := 100.0
var winded := false
var _rest := 0.0 # giây từ lần gắng sức cuối
var _hurt := 99.0 # giây từ lần đau cuối
var _bite := 0.0
var _crash := 0.0 # tổng lực va của vụ đâm đang tính
var _crash_left := 0.0
var _grace := 3.0 # vừa hiện ra ở chỗ mới: chưa tính ngã


## Người chơi vừa được đặt xuống chỗ khác (nhảy địa danh, thôi bay).
func placed() -> void:
	_grace = 3.0


func can_sprint() -> bool:
	return not winded and stamina > 0.0


func can_jump() -> bool:
	return stamina >= JUMP_COST


func jumped() -> void:
	stamina = maxf(stamina - JUMP_COST, 0.0)
	_rest = 0.0


func landed(speed: float) -> void:
	if speed > SAFE_FALL and _grace <= 0.0:
		hurt((speed - SAFE_FALL) / (DEADLY_FALL - SAFE_FALL) * 100.0)


func hurt(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	_hurt = 0.0
	changed.emit("health")
	if health <= 0.0:
		fainted.emit()


## Đau vì đâm xe, bị xe tông: đâm mạnh mất nhiều hơn, nhưng cả vụ không quá CRASH_MOST.
func knock(amount: float) -> void:
	if _crash_left <= 0.0:
		_crash = 0.0
	var before := CRASH_MOST * (1.0 - exp(-_crash / CRASH_MOST))
	_crash += amount
	_crash_left = CRASH_TIME
	hurt(CRASH_MOST * (1.0 - exp(-_crash / CRASH_MOST)) - before)


func in_crash() -> bool:
	return _crash_left > 0.0


## Ăn, uống, dùng thuốc: `item` là một dòng trong Items.LIST. Trả về lý do nếu chưa dùng được, rỗng là đã dùng.
func take(item: Dictionary) -> String:
	if health <= 0.0:
		return "Bạn đang ngất."
	if _bite > 0.0:
		return "Từ từ đã, chưa nuốt xong."
	var keys: Array = ["health", "stamina", "food", "drink"].filter(func(k: String) -> bool: return item.has(k))
	if keys.all(func(k: String) -> bool: return float(get(k)) > 99.0):
		return "Chưa cần dùng, để dành đi."
	for k: String in keys:
		set(k, minf(float(get(k)) + float(item[k]), 100.0))
		changed.emit(k)
	if stamina >= WINDED:
		winded = false
	_bite = BITE_WAIT
	return ""


## Tỉnh lại sau khi ngất.
func revive() -> void:
	health = 100.0
	stamina = 100.0
	food = maxf(food, 60.0)
	drink = maxf(drink, 60.0)
	winded = false
	placed()


## Mỗi nhịp vật lý, player.gd gọi. `sprinting`: đang chạy nhanh thật; `swimming`: đang bơi tới.
func tick(delta: float, sprinting: bool, swimming: bool) -> void:
	_grace -= delta
	_bite -= delta
	_crash_left -= delta
	_hurt += delta
	if health <= 0.0:
		return
	var effort := EFFORT if sprinting or swimming else 1.0
	food = maxf(food - 100.0 / FOOD_TIME * effort * delta, 0.0)
	drink = maxf(drink - 100.0 / DRINK_TIME * effort * delta, 0.0)
	if sprinting:
		_rest = 0.0
		stamina = maxf(stamina - 100.0 / SPRINT_TIME * delta, 0.0)
		if stamina <= 0.0:
			winded = true
	else:
		_rest += delta
		if _rest > REST_DELAY:
			var tired := 0.5 if food < 15.0 or drink < 15.0 else 1.0
			stamina = minf(stamina + 100.0 / REST_TIME * tired * delta, 100.0)
		if stamina >= WINDED:
			winded = false
	var empty := (1.0 if food <= 0.0 else 0.0) + (1.0 if drink <= 0.0 else 0.0)
	if empty > 0.0:
		health = maxf(health - STARVE * empty * delta, 0.0)
		if health <= 0.0:
			fainted.emit()
	elif _hurt > 6.0 and food > 30.0 and drink > 30.0:
		health = minf(health + HEAL * delta, 100.0)
