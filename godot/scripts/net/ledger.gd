class_name NetLedger
extends RefCounted
## Sổ của máy chủ: ví tiền, balo, đồ dưới đất, máu, đánh nhau, sổ nghề. Máy khách chỉ xin; mọi con số lưu lại là của máy chủ.
## Tiền công: máy chủ không mô phỏng công việc, nhưng chặn bằng quãng đường đã đi thật, chỗ đứng, thời gian, số mạ đã mua.

const BOOKS := ["nghe.json", "gym.json", "tu_do"] # tệp riêng của người chơi, máy chủ chỉ cất hộ để đổi máy không mất
const BOOK_MOST := 40000
const LOG_KEEP := 30
const DROP_LIFE := 900.0 # giây đồ nằm dưới đất
const DROP_MOST := 300
const FISH_MINUTE := 200_000 # đồng mỗi phút đánh cá, mức cao nhất có thể
const HEAL := Vitals.HEAL * 1.3

var drops := {} # mã -> {id, n, at, turn, until}
var _next := 1
var _srv: Node


func _init(s: Node) -> void:
	_srv = s


static func number_of(account: String) -> String:
	return "1900" + account.get_slice("-", 1).lpad(8, "0")


## Mở sổ cho người vừa vào, từ dữ liệu đã lưu. Người mới được tiền và đồ khởi đầu.
func open(p: Dictionary, state: Dictionary) -> void:
	var w := Wallet.new()
	w.path = ""
	if not w.unpack(state.get("purse")):
		w.cash = Wallet.START_CASH
		w.bank = Wallet.START_BANK
		w.last_gift = Time.get_date_string_from_system()
	w.account = number_of(p.account)
	p.purse = w
	p.gift = 0
	if w.last_gift < Time.get_date_string_from_system():
		w.last_gift = Time.get_date_string_from_system()
		p.gift = Wallet.DAILY
		_row(p, {"kind": "nhan", "cash": 0, "bank": Wallet.DAILY, "what": "Tiền sinh hoạt hằng ngày"})
	var bag: Variant = state.get("bag")
	p.bag = {"slots": [], "worn": "", "held": ""}
	if bag is Dictionary and bag.get("slots") is Array:
		p.bag.slots = _slots(bag.slots)
		p.bag.worn = str(bag.get("worn", ""))
		p.bag.held = str(bag.get("held", ""))
	else:
		for s: Array in Items.START:
			p.bag.slots.append({"id": s[0], "n": s[1]})
	p.bag.slots.resize(Bag.SLOTS)
	p.body = [100.0, 100.0, 100.0]
	var b: Variant = state.get("body")
	if b is Array and b.size() == 3:
		for i in 3:
			p.body[i] = clampf(float(b[i]), 0.0, 100.0)
	if p.body[0] <= 0.0:
		p.body = [100.0, 60.0, 60.0]
	p.books = {}
	if state.get("books") is Dictionary:
		for k: String in BOOKS:
			if state.books.get(k) is String:
				p.books[k] = state.books[k]
	p.seeds = state.seeds.duplicate() if state.get("seeds") is Array else []
	p.body_at = Time.get_ticks_msec()
	p.credit = [0.0, 0.0, 0.0]
	p.seq = 0
	p.odo = 0.0
	p.paid = Time.get_ticks_msec()
	p.hit_at = 0
	p.dodge = 0


func state(p: Dictionary) -> Dictionary:
	var purse: Dictionary = p.purse.pack()
	purse.log = (purse.log as Array).slice(0, LOG_KEEP)
	return {"purse": purse, "bag": p.bag, "body": p.body, "books": p.books, "seeds": p.seeds}


func welcome(p: Dictionary) -> Dictionary:
	return {"purse": p.purse.pack(), "bag": p.bag, "body": p.body, "gift": p.gift, "drops": drops, "people": people()}


func close(p: Dictionary) -> void:
	if p.get("purse") != null:
		(p.purse as Wallet).free()
		p.purse = null


## Số tài khoản -> tên của những người đang chơi, để chuyển khoản.
func people() -> Dictionary:
	var out := {}
	for o: int in _srv.folk:
		if _srv.folk[o].get("purse") != null:
			out[_srv.folk[o].purse.account] = _srv.folk[o].name
	return out


func tell_people() -> void:
	var all := people()
	for o: int in _srv.folk:
		if _srv.folk[o].live:
			_srv.net.people_are.rpc_id(o, all)


# ---------- tiền ----------

func _row(p: Dictionary, tx: Dictionary) -> void:
	var w: Wallet = p.purse
	w._count += 1
	tx.id = "%s-%d" % [w.account, w._count]
	tx.time = int(_srv.net.world.clock)
	w._apply(tx)
	p.dirty = true
	p.soon = true


func _balance(who: int, why := "", row := {}) -> void:
	var p: Dictionary = _srv.folk[who]
	_srv.net.purse_is.rpc_id(who, p.seq, p.purse.cash, p.purse.bank, why, row)


func on_pay(who: int, seq: int, ask: Dictionary) -> void:
	if not _srv._may(who, "goods") or not _srv.folk[who].live:
		if _srv.folk.has(who) and _srv.folk[who].live: # bị chặn vì quá dày: trả lại số đúng
			_srv.folk[who].seq = seq
			_balance(who, "Thao tác quá nhanh")
		return
	var p: Dictionary = _srv.folk[who]
	p.seq = seq
	if not (ask.get("cash") is int and ask.get("bank") is int and ask.get("what") is String and ask.get("kind") is String) or absi(ask.cash) > Wallet.MOST or absi(ask.bank) > Wallet.MOST:
		_srv._strike(who, 2.0, "giao dịch sai dạng")
		return
	var tx := {"kind": ask.kind, "cash": ask.cash, "bank": ask.bank, "what": NetProto.tidy(ask.what, 60)}
	var id := str(ask.get("item", ""))
	var why := ""
	var other := 0
	if ask.kind == "chuyen":
		for o: int in _srv.folk:
			if o != who and _srv.folk[o].get("purse") != null and _srv.folk[o].purse.account == str(ask.get("to", "")):
				other = o
	match str(ask.kind):
		"mua":
			if tx.cash > 0 or tx.bank > 0:
				why = "sai"
			elif id != "":
				if not Items.LIST.has(id) or -(tx.cash + tx.bank) < int(Items.LIST[id].price):
					why = "sai"
				elif total(p) >= Bag.CAPACITY:
					why = "Balo đầy rồi"
		"rut", "nop":
			if tx.cash + tx.bank != 0:
				why = "sai"
		"chuyen":
			tx.to = str(ask.get("to", "")).left(14)
			tx.note = NetProto.tidy(str(ask.get("note", "")), 80)
			if tx.cash != 0 or tx.bank > -1000 or tx.bank < -Wallet.ONCE:
				why = "sai"
			elif other == 0 and not Wallet.PAYEES.has(tx.to):
				why = "Người nhận vừa rời thế giới"
		"nhan":
			why = _wage(p, tx)
		_:
			why = "sai"
	if why == "" and not p.admin and not (p.purse as Wallet).check(tx):
		why = "Không đủ tiền"
	if why == "sai":
		_srv._strike(who, 3.0, "giao dịch gian: %s %d %s" % [tx.kind, tx.cash + tx.bank, tx.what])
		why = "Máy chủ không nhận giao dịch này"
	if why != "":
		_balance(who, why)
		if id != "":
			_bag(who)
		return
	if not p.admin: # admin tiền vô hạn: không đụng tới số thật
		_row(p, tx)
	if tx.what == "Mạ lúa":
		p.seeds.append(int(Time.get_unix_time_from_system()))
		if p.seeds.size() > 400:
			p.seeds.pop_front()
	if id != "":
		_put(p, id, 1)
	if other != 0:
		var q: Dictionary = _srv.folk[other]
		var row := {"kind": "nhan", "cash": 0, "bank": -int(tx.bank), "what": "%s chuyển khoản" % p.name, "note": tx.note}
		_row(q, row)
		_balance(other, "%s chuyển cho bạn %s" % [p.name, Wallet.vnd(-int(tx.bank))], row)
		_srv.note("CHUYỂN %s -> %s %d" % [p.char, q.char, -int(tx.bank)])
	_balance(who)


## Tiền công có hợp lý không, "" là được.
func _wage(p: Dictionary, tx: Dictionary) -> String:
	var sum: int = tx.cash + tx.bank
	var job := ""
	for j: String in Jobs.JOBS:
		if Jobs.JOBS[j].name == tx.what:
			job = j
	if job == "" or tx.cash < 0 or tx.bank < 0 or sum <= 0 or not p.pos.is_finite():
		return "sai"
	var now := Time.get_ticks_msec()
	var gone: float = (now - p.paid) / 1000.0
	var at: Vector3 = p.pos
	match job:
		"danh_ca":
			if at.distance_to(JobSites.BUYER) > 15.0 or sum > JobSites.BASKET * 95000.0 or sum > 100_000 + FISH_MINUTE * gone / 60.0:
				return "sai"
		"trong_lua":
			var near: bool = JobSites.FIELDS.any(func(f: Array) -> bool: return Vector2(f[1].x - at.x, f[1].z - at.z).length() < 60.0)
			if sum > JobSites.RICE + JobSites.RICH or not near or p.seeds.is_empty() or Time.get_unix_time_from_system() - float(p.seeds[0]) < JobSites.GROW - 15.0:
				return "sai"
			p.seeds.pop_front()
		_:
			var most: float = (float(Jobs.JOBS[job].open) + float(Jobs.JOBS[job].km) * (p.odo * 1.3 + 150.0) / 1000.0) * 1.25 + 2000.0
			if sum > most or gone < 15.0:
				return "sai"
	if job != "trong_lua":
		p.paid = now
		p.odo = 0.0
	return ""


# ---------- balo ----------

static func _slots(raw: Array) -> Array:
	var out := []
	for s: Variant in raw.slice(0, Bag.SLOTS):
		out.append({"id": s.id, "n": clampi(int(s.n), 1, Items.LIST[s.id].stack)} if Bag._valid(s) else null)
	return out


static func _sums(slots: Array) -> Dictionary:
	var out := {}
	for s: Variant in slots:
		if s != null:
			out[s.id] = int(out.get(s.id, 0)) + int(s.n)
	return out


func total(p: Dictionary) -> int:
	return _sums(p.bag.slots).values().reduce(func(a: int, b: int) -> int: return a + b, 0)


func _put(p: Dictionary, id: String, n: int) -> void:
	for s: Variant in p.bag.slots:
		if s != null and s.id == id and n > 0:
			var k := mini(n, int(Items.LIST[id].stack) - int(s.n))
			s.n += k
			n -= k
	for i in Bag.SLOTS:
		if n > 0 and p.bag.slots[i] == null:
			var k := mini(n, int(Items.LIST[id].stack))
			p.bag.slots[i] = {"id": id, "n": k}
			n -= k
	p.dirty = true
	p.soon = true


func _bag(who: int) -> void:
	_srv.net.bag_is.rpc_id(who, _srv.folk[who].bag)


## Máy khách gửi cả balo sau khi xếp lại hoặc dùng bớt: chỉ được ít đi, không được nhiều lên. Đồ ăn, thuốc vừa bớt thì được cộng sức.
func on_bag(who: int, raw: Array, worn: String, held: String) -> void:
	if not _srv._may(who, "goods") or not _srv.folk[who].live or raw.size() > Bag.SLOTS:
		return
	var p: Dictionary = _srv.folk[who]
	var slots := _slots(raw)
	slots.resize(Bag.SLOTS)
	var old := _sums(p.bag.slots)
	var now := _sums(slots)
	for id: String in now:
		if now[id] > int(old.get(id, 0)):
			_srv._strike(who, 0.5, "balo thừa " + id)
			_bag(who)
			return
	for id: String in old:
		var less: int = old[id] - int(now.get(id, 0))
		if less > 0:
			var it: Dictionary = Items.LIST[id]
			for i in 3:
				p.credit[i] += float(it.get(["health", "food", "drink"][i], 0.0)) * less
	p.bag = {"slots": slots, "worn": worn if now.has(worn) else "", "held": held if now.has(held) else ""}
	p.dirty = true


func on_drop(who: int, id: String, n: int, at: Vector3, turn: float) -> void:
	if not _srv._may(who, "goods") or not _srv.folk[who].live or not at.is_finite() or not is_finite(turn):
		return
	var p: Dictionary = _srv.folk[who]
	if n < 1 or int(_sums(p.bag.slots).get(id, 0)) < n or not p.pos.is_finite() or at.distance_to(p.pos) > 5.0:
		_bag(who)
		return
	var left := n
	for i in Bag.SLOTS:
		var s: Variant = p.bag.slots[i]
		if left > 0 and s != null and s.id == id:
			var k := mini(left, int(s.n))
			s.n -= k
			left -= k
			if s.n <= 0:
				p.bag.slots[i] = null
	p.dirty = true
	p.soon = true
	if drops.size() >= DROP_MOST:
		_gone(drops.keys()[0])
	drops[_next] = {"id": id, "n": n, "at": at, "turn": turn, "until": _srv.net.world.uptime + DROP_LIFE}
	for o: int in _srv.folk:
		if _srv.folk[o].live:
			_srv.net.drop_is.rpc_id(o, _next, drops[_next])
	_next += 1


func on_pick(who: int, key: int) -> void:
	if not _srv._may(who, "goods") or not _srv.folk[who].live:
		return
	var p: Dictionary = _srv.folk[who]
	if not drops.has(key) or not p.pos.is_finite() or drops[key].at.distance_to(p.pos) > 5.0:
		return
	var d: Dictionary = drops[key]
	if total(p) + int(d.n) > Bag.CAPACITY:
		_srv.net.purse_is.rpc_id(who, p.seq, p.purse.cash, p.purse.bank, "Balo không đủ chỗ", {})
		return
	_gone(key)
	_put(p, d.id, d.n)
	_bag(who)


func _gone(key: int) -> void:
	drops.erase(key)
	for o: int in _srv.folk:
		if _srv.folk[o].live:
			_srv.net.drop_gone.rpc_id(o, key)


func tidy() -> void:
	for k: int in drops.keys():
		if drops[k].until < _srv.net.world.uptime:
			_gone(k)


# ---------- máu ----------

## Máy khách báo máu, no, khát (ngã, đâm xe, đói do máy khách tính). Giảm thì nhận; tăng chỉ tới mức hồi tự nhiên cộng đồ đã dùng.
func on_body(who: int, data: PackedByteArray) -> void:
	if not _srv._may(who, "body") or not _srv.folk[who].live or data.size() != 3:
		return
	var p: Dictionary = _srv.folk[who]
	var now := Time.get_ticks_msec()
	var gone: float = minf((now - p.body_at) / 1000.0, 5.0)
	p.body_at = now
	var wrong := false
	for i in 3:
		var said := data[i] / 2.55
		var old: float = p.body[i]
		var most: float = minf(old + p.credit[i] + (HEAL * gone if i == 0 and old > 0.0 else 0.0) + 0.5, 100.0)
		if p.body[0] <= 0.0 and i == 0:
			most = 0.0
		p.credit[i] = maxf(p.credit[i] - maxf(said - old, 0.0), 0.0)
		p.body[i] = minf(said, most)
		wrong = wrong or said > most + 3.0
	if wrong:
		_srv.net.body_is.rpc_id(who, p.body)
	p.dirty = true


## Tỉnh lại ở bệnh viện.
func wake(who: int) -> void:
	var p: Dictionary = _srv.folk[who]
	p.body = [100.0, maxf(p.body[1], 60.0), maxf(p.body[2], 60.0)]
	p.body_at = Time.get_ticks_msec()
	_srv.net.body_is.rpc_id(who, p.body)


# ---------- đánh nhau ----------

## Máy khách xin đánh trúng người ở `slot`. Máy chủ xét khoảng cách, hướng, nhịp đánh, người kia có đỡ hay né không, rồi tự trừ máu.
func on_hit(who: int, slot: int, move: String, power: float, hard: bool) -> void:
	if not _srv._may(who, "hit") or not _srv.folk[who].live or not Fight.MOVES.has(move) or not is_finite(power):
		return
	var p: Dictionary = _srv.folk[who]
	var to: int = _srv._slots.get(slot, 0)
	if to == 0 or to == who or not _srv.folk[to].live:
		return
	var q: Dictionary = _srv.folk[to]
	var m: Array = Fight.MOVES[move]
	var now := Time.get_ticks_msec()
	if p.rec.size() == 0 or q.rec.size() == 0 or p.rec[0] != NetProto.WALK or q.rec[0] != NetProto.WALK or p.body[0] <= 0.0 or q.body[0] <= 0.0 or now - p.hit_at < 200:
		return
	var way: Vector3 = q.pos - p.pos
	if absf(way.y) > 1.6 or Vector2(way.x, way.z).length() > float(m[4]) + 1.3: # 1,3 m: hai người đang đi và mạng trễ
		return
	if Vector2(way.x, way.z).length() > 0.6 and absf(angle_difference(p.yaw, atan2(-way.x, -way.z))) > 1.5:
		return
	p.hit_at = now
	if q.rec[3] & NetProto.F_DODGE and now - q.dodge < 500:
		return
	var harm := float(m[3]) * clampf(power, 0.5, 2.0) * randf_range(0.9, 1.1)
	var front := absf(angle_difference(q.yaw, atan2(way.x, way.z))) < 1.3
	var blocked: bool = q.rec[3] & NetProto.F_GUARD and front
	if blocked:
		harm *= Fight.GUARD
	q.body[0] = maxf(q.body[0] - harm, 0.0)
	q.body_at = now
	q.dirty = true
	_srv.net.struck.rpc_id(to, p.slot, harm, hard, move, blocked)
	if q.body[0] <= 0.0:
		_srv._tell("%s đã hạ gục %s" % [p.name, q.name])


## Ghi lúc bắt đầu né: mỗi lần né chỉ được tính nửa giây, rồi phải nghỉ.
func watch(p: Dictionary, data: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	if data[3] & NetProto.F_DODGE and now - int(p.dodge) > 900:
		p.dodge = now


func on_book(who: int, what: String, text: String) -> void:
	if not _srv._may(who, "book") or not _srv.folk[who].live or not what in BOOKS or text.length() > BOOK_MOST:
		return
	_srv.folk[who].books[what] = text
	_srv.folk[who].dirty = true
