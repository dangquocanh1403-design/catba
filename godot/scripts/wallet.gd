class_name Wallet
extends Node
## Tiền của người chơi, tính bằng đồng Việt Nam, luôn là số nguyên: `cash` tiền mặt trong ví, `bank` tiền trong tài khoản ngân hàng.
##
## Nơi khác trả tiền:   if Wallet.me.pay(150000, "Cắt tóc"): ...   (đủ tiền mặt thì trả tiền mặt, không thì quẹt thẻ; thiếu thì tự báo và trả về false)
## Hỏi trước:           Wallet.me.can_pay(150000)        Chữ giá tiền: Wallet.vnd(150000) -> "150.000 đ"
## Chỉ nhận tiền mặt:   Wallet.me.pay(13000, "Vé xe buýt", Wallet.CASH)
## Cho tiền:            Wallet.me.earn(200000, "Tiền công")   hoặc earn(..., Wallet.BANK) để vào tài khoản
##
## Lên server nhiều người chơi: mọi thay đổi số dư chỉ đi qua _apply() bằng một giao dịch {id, kind, cash, bank, what, to, time}.
## Server giữ sổ, tự chạy check() + _apply(); máy người chơi chỉ gửi giao dịch và nhận lại pack(). Đừng gán thẳng cash, bank ở nơi khác.

signal changed(tx: Dictionary) # vừa có giao dịch
signal refused(text: String) # không đủ tiền: main.gd hiện lời báo

const CASH := "tien_mat"
const BANK := "tai_khoan"
const MOST := 999_999_999_999 # trần mỗi loại
const KEEP := 60 # số giao dịch giữ lại để xem
const START_CASH := 500_000
const START_BANK := 5_000_000
const DAILY := 500_000 # mỗi ngày thật được chuyển một lần, để không bao giờ kẹt vì hết tiền
const ENDLESS := 99_999_999_999 # tài khoản quản trị: tiêu bao nhiêu cũng đầy lại
const ONCE := 50_000_000 # mức chuyển khoản tối đa một lần

## Người nhận có sẵn trong game (số tài khoản tự đặt, không phải số thật): số tài khoản -> [tên, lời đáp]. Có server thì thay bằng danh sách người chơi.
const PAYEES := {
	"190010000001": ["Tiệm tạp hóa chợ Cát Bà", "Cô nhận được rồi, cảm ơn cháu nhé!"],
	"190010000002": ["Thợ sửa xe", "Anh nhận được rồi nhé, xe hỏng cứ gọi."],
	"190010000003": ["Quán nước mía Hà Sen", "Quán nhận được rồi, cảm ơn bạn!"],
	"190010000004": ["Thuyền Bến Bèo", "Nhà thuyền nhận được tiền rồi, hẹn gặp ở bến."],
	"190010000005": ["Quỹ dọn rác vịnh Lan Hạ", "Cảm ơn bạn đã góp tiền giữ vịnh sạch!"],
}

static var folk := {} # số tài khoản -> tên những người chơi đang trực tuyến
static var me: Wallet # ví của người đang chơi ở máy này

var cash := 0
var bank := 0
var account := "" # số tài khoản
var log_: Array = [] # mới nhất đứng đầu
var last_gift := "" # ngày đã nhận tiền sinh hoạt
var path := Account.path("vi_tien.json")
var endless := false # tiền vô hạn; số dư thật vẫn giữ trong tệp
var remote := Callable() # máy chủ giữ ví (scripts/net/goods.gd): mỗi giao dịch gửi lên xin duyệt
var _own := [0, 0]
var _count := 0 # số thứ tự giao dịch
var _dirty := false


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if _dirty:
		save()
	if me == self:
		me = null


## keep = false: ví mới, không đọc không ghi tệp (bài kiểm).
func start(keep: bool) -> void:
	if not keep:
		path = ""
	if not restore():
		cash = START_CASH
		bank = START_BANK
		account = "1900%08d" % randi_range(20_000_000, 99_999_999)
		last_gift = Time.get_date_string_from_system()
		_later()
	if Account.on() and Account.power():
		endless = true
		_own = [cash, bank]
		cash = ENDLESS
		bank = ENDLESS


## Tiền sinh hoạt mỗi ngày thật một lần. Trả về số tiền vừa nhận.
func daily() -> int:
	var today := Time.get_date_string_from_system()
	if path == "" or endless or Account.remote.is_valid() or today <= last_gift:
		return 0
	last_gift = today
	earn(DAILY, "Tiền sinh hoạt hằng ngày", BANK)
	return DAILY


# ---------- hỏi ----------
static func vnd(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out + " đ"


func can_pay(amount: int, how := "") -> bool:
	return amount >= 0 and (how != BANK and cash >= amount or how != CASH and bank >= amount)


## Số tiền lớn nhất trả được trong một lần.
func most(how := "") -> int:
	return cash if how == CASH else bank if how == BANK else maxi(cash, bank)


# ---------- giao dịch ----------
func pay(amount: int, what: String, how := "", item := "") -> bool:
	if not can_pay(amount, how):
		var short := "Không đủ tiền: %s giá %s" % [what.left(1).to_lower() + what.substr(1), vnd(amount)]
		if how == CASH and bank >= amount:
			short = "Ở đây chỉ nhận tiền mặt (%s). Ra cây ATM rút tiền nhé" % vnd(amount)
		refused.emit(short)
		return false
	if amount == 0:
		return true
	var by_cash := how == CASH or how == "" and cash >= amount
	var tx := {"kind": "mua", "cash": -amount if by_cash else 0, "bank": 0 if by_cash else -amount, "what": what}
	if item != "":
		tx.item = item
	return _commit(tx)


## Đã dùng rồi mới trả (đổ xăng, sạc điện): lấy hết mức có thể, tiền mặt trước nếu đủ, thiếu thì góp cả hai. Trả về số đã thu.
func settle(amount: int, what: String) -> int:
	if amount <= 0:
		return 0
	if can_pay(amount):
		pay(amount, what)
		return amount
	var a := mini(bank, amount)
	var b := mini(cash, amount - a)
	if a + b > 0:
		_commit({"kind": "mua", "cash": -b, "bank": -a, "what": what})
	return a + b


func earn(amount: int, what: String, to := CASH) -> bool:
	return amount > 0 and _commit({"kind": "nhan", "cash": amount if to == CASH else 0, "bank": amount if to == BANK else 0, "what": what})


func withdraw(amount: int, where := "Rút tiền ở ATM") -> bool:
	return amount > 0 and _commit({"kind": "rut", "cash": amount, "bank": -amount, "what": where})


func deposit(amount: int, where := "Nộp tiền ở ATM") -> bool:
	return amount > 0 and _commit({"kind": "nop", "cash": -amount, "bank": amount, "what": where})


## Tên chủ tài khoản, "" nếu không có tài khoản này.
func owner_of(number: String) -> String:
	return PAYEES[number][0] if PAYEES.has(number) else str(folk.get(number, ""))


## Chuyển khoản. Trả về "" nếu xong, không thì là lý do.
func transfer(to: String, amount: int, note := "") -> String:
	if to == account:
		return "Đây là tài khoản của bạn"
	var who := owner_of(to)
	if who == "":
		return "Không tìm thấy tài khoản này"
	if amount < 1000:
		return "Chuyển ít nhất %s" % vnd(1000)
	if amount > ONCE:
		return "Mỗi lần chuyển tối đa %s" % vnd(ONCE)
	if amount > bank:
		return "Tài khoản không đủ tiền"
	return "" if _commit({"kind": "chuyen", "cash": 0, "bank": -amount, "what": "Chuyển tới " + who, "to": to, "note": note.left(80)}) else "Chuyển không thành công"


## Giao dịch này có hợp lệ với số dư hiện tại không (server chạy lại đúng hàm này).
func check(tx: Dictionary) -> bool:
	var a := cash + int(tx.get("cash", 0))
	var b := bank + int(tx.get("bank", 0))
	return a >= 0 and b >= 0 and a <= MOST and b <= MOST


func _commit(tx: Dictionary) -> bool:
	if not check(tx):
		return false
	_count += 1
	tx["id"] = "%s-%d" % [account, _count]
	tx["time"] = DayNight.stamp() # giờ game, khớp đồng hồ điện thoại
	_apply(tx)
	if remote.is_valid():
		remote.call(tx)
	return true


func _apply(tx: Dictionary) -> void:
	cash += int(tx.cash)
	bank += int(tx.bank)
	if endless:
		cash = ENDLESS
		bank = ENDLESS
	log_.push_front(tx)
	if log_.size() > KEEP:
		log_.resize(KEEP)
	_later()
	changed.emit(tx)


# ---------- lưu ----------
func pack() -> Dictionary:
	return {"v": 1, "account": account, "cash": _own[0] if endless else cash, "bank": _own[1] if endless else bank, "count": _count, "gift": last_gift, "log": log_}


## Đọc dữ liệu từ tệp hoặc server; số hỏng thì từ chối cả gói.
func unpack(d: Variant) -> bool:
	if not (d is Dictionary and d.get("account") is String and _whole(d.get("cash")) and _whole(d.get("bank"))):
		return false
	account = d.account
	cash = int(d.cash)
	bank = int(d.bank)
	_count = int(d.count) if _whole(d.get("count")) else 0
	last_gift = str(d.get("gift", ""))
	log_.clear()
	if d.get("log") is Array:
		for t: Variant in (d.log as Array).slice(0, KEEP):
			if t is Dictionary and t.get("what") is String and _num(t.get("cash")) and _num(t.get("bank")) and _num(t.get("time")):
				var row := {"id": str(t.get("id", "")), "kind": str(t.get("kind", "")), "cash": int(t.cash), "bank": int(t.bank), "what": t.what, "time": int(t.time)}
				for k: String in ["to", "note"]:
					if t.has(k):
						row[k] = str(t[k])
				log_.append(row)
	return true


static func _num(n: Variant) -> bool:
	return n is int or n is float and is_finite(n)


static func _whole(n: Variant) -> bool:
	return _num(n) and n >= 0 and n <= MOST


func _later() -> void:
	if not _dirty:
		_dirty = true
		save.call_deferred()


func save() -> void:
	_dirty = false
	if path == "":
		return
	# Ghi tệp tạm rồi mới đổi tên: tắt máy giữa chừng không mất ví.
	var f := FileAccess.open(path + ".moi", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(pack()))
		f.close()
		DirAccess.rename_absolute(path + ".moi", path)


func restore() -> bool:
	return path != "" and FileAccess.file_exists(path) and unpack(JSON.parse_string(FileAccess.get_file_as_string(path)))
