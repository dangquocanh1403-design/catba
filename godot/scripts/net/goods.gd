class_name NetGoods
extends Node
## Phía máy khách của sổ máy chủ (scripts/net/ledger.gd): ví, balo, đồ dưới đất, máu, đánh nhau. Làm ngay trên máy cho mượt rồi chờ máy chủ xác nhận; sai thì theo máy chủ.

var main: Node
var net: NetNode
var _seq := 0
var _bag_wait := -1.0
var _body_wait := 0.0
var _book_wait := 15.0
var _sent := {} # sổ đã gửi: tên -> nội dung
var _keys: Array = [] # mã máy chủ của từng món dưới đất, khớp thứ tự bag.drops
var _quiet := false
var _plugged := false


func _init(root: Node, n: NetNode) -> void:
	main = root
	net = n
	name = "Goods"


## Đóng cửa sổ hoặc đăng xuất: gửi sổ lần cuối.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		books()


func begin(info: Dictionary) -> void:
	var w: Wallet = main.wallet
	var b: Bag = main.bag_world.bag
	_quiet = true
	w.path = "" # máy chủ giữ, không ghi tệp nữa
	b.path = ""
	w.endless = false
	w.unpack(info.purse)
	if info.admin:
		w._own = [w.cash, w.bank]
		w.cash = Wallet.ENDLESS
		w.bank = Wallet.ENDLESS
		w.endless = true
	w.remote = _pay
	Wallet.folk = info.people
	w.changed.emit({"cash": 0, "bank": 0, "what": "", "kind": "", "time": 0})
	_clear_drops()
	for k: int in info.drops:
		on_drop(k, info.drops[k])
	main.bag_world.remote = self
	on_bag(info.bag)
	on_body(info.body)
	main.vitals.placed()
	if not _plugged:
		_plugged = true
		b.changed.connect(func() -> void:
			if not _quiet and net.live and _bag_wait < 0.0:
				_bag_wait = 0.0)
		main.vitals.fainted.connect(_send_body)
		main.player.fight.rivals = func() -> Array: return net.client.people.values()
	_quiet = false
	_sent = {}
	if int(info.gift) > 0:
		main.hud.say("Hôm nay bạn nhận %s tiền sinh hoạt vào tài khoản" % Wallet.vnd(info.gift), 8.0)


func _pay(tx: Dictionary) -> void:
	if not net.live:
		return
	_seq += 1
	net.pay.rpc_id(1, _seq, tx)


func _process(delta: float) -> void:
	if not net.live:
		return
	if _bag_wait >= 0.0: # cuối khung hình, sau gói tiền và gói bỏ đồ
		_bag_wait = -1.0
		var b: Bag = main.bag_world.bag
		net.bag_put.rpc_id(1, b.slots, b.worn, b.held)
	_body_wait -= delta
	if _body_wait <= 0.0:
		_body_wait = 0.5
		_send_body()
	_book_wait -= delta
	if _book_wait <= 0.0:
		_book_wait = 15.0
		books()


func _send_body() -> void:
	if net.live:
		var v: Vitals = main.vitals
		net.body.rpc_id(1, PackedByteArray([ceili(v.health * 2.55), roundi(v.food * 2.55), roundi(v.drink * 2.55)]))


## Cất hộ sổ nghề, phòng gym, tủ đồ: đổi máy vẫn còn.
func books() -> void:
	if not net.live or not Account.on():
		return
	if main.get("jobs") != null:
		main.jobs.save()
	for k: String in NetLedger.BOOKS:
		var text := JSON.stringify(CharStore.closet()) if k == "tu_do" else FileAccess.get_file_as_string(Account.path(k)) if FileAccess.file_exists(Account.path(k)) else ""
		if text != "" and text != "[]" and text.length() <= NetLedger.BOOK_MOST and _sent.get(k, "") != text:
			_sent[k] = text
			net.book.rpc_id(1, k, text)


# ---------- máy chủ báo ----------

func on_purse(seq: int, cash: int, bank: int, why: String, row: Dictionary) -> void:
	var w: Wallet = main.wallet
	if why != "":
		main.hud.say(why, 4.0)
	if not row.is_empty():
		w.log_.push_front(row)
	if w.endless or seq != _seq: # còn giao dịch sau đang chờ, số cuối cùng mới đúng
		return
	if w.cash != cash or w.bank != bank:
		var more := [cash - w.cash, bank - w.bank]
		w.cash = cash
		w.bank = bank
		w.changed.emit({"kind": "nhan", "cash": more[0], "bank": more[1], "what": row.get("what", ""), "time": row.get("time", 0)})


func on_bag(d: Dictionary) -> void:
	var b: Bag = main.bag_world.bag
	_quiet = true
	b.slots = NetLedger._slots(d.slots)
	b.slots.resize(Bag.SLOTS)
	b.worn = b._still(d.worn, "doi")
	b.held = b._still(d.held, "cam_tay")
	b.changed.emit()
	_quiet = false


func on_body(b: Array) -> void:
	var v: Vitals = main.vitals
	v.health = b[0]
	v.food = b[1]
	v.drink = b[2]


func _clear_drops() -> void:
	_keys.clear()
	main.bag_world.clear_drops()


func on_drop(key: int, d: Dictionary) -> void:
	if not Items.LIST.has(d.id):
		return
	_keys.append(key)
	main.bag_world.lay({"id": d.id, "n": d.n, "at": [d.at.x, d.at.y, d.at.z], "turn": d.turn})


func on_drop_gone(key: int) -> void:
	var i := _keys.find(key)
	if i >= 0:
		_keys.remove_at(i)
		main.bag_world.lift(i)


## BagWorld gọi khi bỏ đồ, nhặt đồ.
func drop(id: String, n: int, at: Vector3, turn: float) -> void:
	net.drop.rpc_id(1, id, n, at, turn)


func pick(i: int) -> void:
	net.pick.rpc_id(1, _keys[i])


func on_struck(slot: int, harm: float, hard: bool, move: String, blocked: bool) -> void:
	var o: NetPerson = net.client.people.get(slot)
	var from: Vector3 = o.global_position if o else main.player.global_position + main.player._body.global_basis.z
	main.player.fight.taken_online(harm, from, hard, move, blocked)
