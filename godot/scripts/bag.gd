class_name Bag
extends Node
## Đồ trong balo: đựng được 20 món tính tổng cộng (Quoc Anh, 27/12/2026), cùng loại dồn vào một ô. Tự lưu vào balo.json của tài khoản, lần sau mở game vẫn còn.

signal changed

const SLOTS := 20 # số ô
const CAPACITY := 20 # số món tối đa, cộng hết mọi ô, kể cả đồ đang cầm, đang đội

var slots: Array = [] # mỗi ô: null hoặc {"id": String, "n": int}
var worn := "" # mũ, nón đang đội (vẫn nằm trong balo)
var held := "" # đồ đang cầm trên tay
var drops: Array = [] # đồ đã bỏ xuống đất: {"id", "n", "at": [x, y, z], "turn"}
var path := Account.path("balo.json")
var _dirty := false


func _init() -> void:
	slots.resize(SLOTS)


func fill_start() -> void:
	for s: Array in Items.START:
		add(s[0], s[1])


## Cất đồ vào balo, trả về số còn dư vì hết chỗ.
func add(id: String, n: int) -> int:
	var most: int = Items.LIST[id].stack
	var extra := maxi(n - (CAPACITY - total()), 0)
	n -= extra
	for s: Variant in slots:
		if n > 0 and s != null and s.id == id:
			var k := mini(n, most - int(s.n))
			s.n += k
			n -= k
	for i in SLOTS:
		if n <= 0:
			break
		if slots[i] == null:
			var k := mini(n, most)
			slots[i] = {"id": id, "n": k}
			n -= k
	_touch()
	return n + extra


func remove(slot: int, n: int) -> void:
	var s: Variant = slots[slot]
	if s == null:
		return
	s.n -= n
	if s.n <= 0:
		slots[slot] = null
	if count(s.id) == 0:
		if worn == s.id:
			worn = ""
		if held == s.id:
			held = ""
	_touch()


func count(id: String) -> int:
	var n := 0
	for s: Variant in slots:
		if s != null and s.id == id:
			n += int(s.n)
	return n


func used() -> int:
	return SLOTS - slots.count(null)


## Tổng số món đang có trong balo.
func total() -> int:
	var n := 0
	for s: Variant in slots:
		if s != null:
			n += int(s.n)
	return n


## Ô đầu tiên có đồ thuộc loại này, -1 nếu không có.
func find(kind: String) -> int:
	for i in SLOTS:
		if slots[i] != null and Items.LIST[slots[i].id].kind == kind:
			return i
	return -1


## Kéo đồ từ ô này sang ô kia: cùng loại thì dồn lại, khác loại thì đổi chỗ.
func move(from: int, to: int) -> void:
	if from == to or slots[from] == null:
		return
	var a: Dictionary = slots[from]
	var b: Variant = slots[to]
	if b != null and b.id == a.id:
		var k := mini(int(a.n), int(Items.LIST[a.id].stack) - int(b.n))
		b.n += k
		a.n -= k
		if a.n <= 0:
			slots[from] = null
	else:
		slots[to] = a
		slots[from] = b
	_touch()


func _touch() -> void:
	changed.emit()
	if not _dirty:
		_dirty = true
		save.call_deferred()


func save() -> void:
	_dirty = false
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"slots": slots, "worn": worn, "held": held, "drops": drops}))


## Đọc balo đã lưu. Bỏ qua món lạ hoặc số hỏng, không để tệp hỏng làm game dừng.
func restore() -> bool:
	if path == "" or not FileAccess.file_exists(path):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary and d.get("slots") is Array):
		return false
	for i in mini(SLOTS, d.slots.size()):
		var s: Variant = d.slots[i]
		if _valid(s):
			var n := mini(clampi(int(s.n), 1, Items.LIST[s.id].stack), CAPACITY - total())
			if n > 0:
				slots[i] = {"id": s.id, "n": n}
	if d.get("drops") is Array:
		for s: Variant in d.drops:
			if _valid(s) and s.get("at") is Array and s.at.size() == 3:
				drops.append({"id": s.id, "n": clampi(int(s.n), 1, 99), "at": [float(s.at[0]), float(s.at[1]), float(s.at[2])], "turn": float(s.get("turn", 0.0))})
	worn = _still(d.get("worn"), "doi")
	held = _still(d.get("held"), "cam_tay")
	return true


func _still(id: Variant, kind: String) -> String:
	return id if id is String and count(id) > 0 and Items.LIST[id].kind == kind else ""


static func _valid(s: Variant) -> bool:
	return s is Dictionary and s.get("id") is String and Items.LIST.has(s.id) and (s.get("n") is float or s.get("n") is int) and int(s.n) > 0
