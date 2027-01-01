class_name AccountStore
## Sổ tài khoản. Hiện nằm trên máy này (user://tai-khoan/so.json); khi có máy chủ thì phần này chạy ở máy chủ, game chỉ gọi qua Account.
## Không lưu mật khẩu, chỉ lưu PBKDF2-HMAC-SHA256 với muối riêng từng tài khoản. Phiên đăng nhập là mã ngẫu nhiên 32 byte, sổ chỉ giữ SHA-256 của mã.
## Mọi hàm trả về Dictionary: {"ok": true, ...} hoặc {"ok": false, "error": lời báo, "field": ô bị lỗi ("ten", "mat_khau", "nhap_lai", "")}.
## Các hàm chạy trên luồng phụ (Account._ask): không đụng tới node, giao diện.

const FOLDER := "user://tai-khoan"
const ITERATIONS := 600_000 # mức OWASP khuyên cho PBKDF2-SHA256; đo được khoảng 0,7 giây. Tăng số này thì tài khoản cũ tự nâng ở lần đăng nhập sau.
const NAME_MIN := 4
const NAME_MAX := 20
const PASS_MIN := 8
const PASS_MAX := 64
const TRIES := 5 # sai quá số lần này thì khóa tạm
const LOCK := 30 # giây khóa lần đầu, mỗi lần sai tiếp thì gấp đôi
const LOCK_MAX := 900
const SESSION_DAYS := 30
const RESERVED := ["admin", "administrator", "quantri", "quantrivien", "system", "server", "local", "support"]
const COMMON := ["password1", "password123", "matkhau1", "matkhau123", "12345678a", "a12345678", "123456789a", "a123456789", "abcd1234", "abc12345", "abc123456", "qwerty123", "qwerty12", "1q2w3e4r", "iloveyou1", "anhyeuem1", "anhyeuem123", "catba123", "catba2027"]
const ADMIN := "admin"
const PLAYER := "player"
const WRONG := "Sai tên tài khoản hoặc mật khẩu."

static var file := FOLDER + "/so.json" # thử nghiệm đổi sang tệp khác
static var rounds := ITERATIONS # thử nghiệm giảm cho nhanh
static var clock := 0.0 # thử nghiệm: cộng thêm giây


# ---------- quy định ----------

## Lời báo lỗi của tên tài khoản, "" là hợp lệ.
static func name_error(name: String) -> String:
	if name == "":
		return "Bạn chưa nhập tên tài khoản."
	if name.length() < NAME_MIN or name.length() > NAME_MAX:
		return "Tên tài khoản phải dài từ %d đến %d ký tự." % [NAME_MIN, NAME_MAX]
	for c in name:
		if not _plain(c):
			return "Tên chỉ dùng chữ không dấu, số và dấu gạch dưới (_)."
	if not _letter(name[0]):
		return "Tên tài khoản phải bắt đầu bằng chữ cái."
	if name.to_lower() in RESERVED:
		return "Tên này dành riêng cho hệ thống, hãy chọn tên khác."
	return ""


static func password_error(word: String, name := "") -> String:
	if word == "":
		return "Bạn chưa nhập mật khẩu."
	var letters := 0
	var digits := 0
	for c in word:
		var u := c.unicode_at(0)
		if u > 126:
			return "Mật khẩu không dùng chữ có dấu. Hãy tắt bộ gõ tiếng Việt."
		if u < 33:
			return "Mật khẩu không được có dấu cách."
		letters += int(_letter(c))
		digits += int(u >= 48 and u <= 57)
	if word.length() < PASS_MIN or word.length() > PASS_MAX:
		return "Mật khẩu phải dài từ %d đến %d ký tự." % [PASS_MIN, PASS_MAX]
	if letters == 0 or digits == 0:
		return "Mật khẩu phải có cả chữ cái và chữ số."
	if name.length() >= NAME_MIN and word.to_lower().contains(name.to_lower()):
		return "Mật khẩu không được chứa tên tài khoản."
	if word.to_lower() in COMMON:
		return "Mật khẩu này quá dễ đoán, hãy chọn mật khẩu khác."
	return ""


static func _letter(c: String) -> bool:
	var u := c.to_lower().unicode_at(0)
	return u >= 97 and u <= 122


static func _plain(c: String) -> bool:
	var u := c.unicode_at(0)
	return u < 128 and (_letter(c) or c == "_" or u >= 48 and u <= 57)


# ---------- việc ----------

static func register(name: String, word: String, again: String, device: String) -> Dictionary:
	var e := name_error(name)
	if e != "":
		return _no(e, "ten")
	e = password_error(word, name)
	if e != "":
		return _no(e, "mat_khau")
	if word != again:
		return _no("Hai mật khẩu không giống nhau.", "nhap_lai")
	var book := _read()
	var key := name.to_lower()
	if book.accounts.has(key):
		return _no("Tên tài khoản này đã có người dùng.", "ten")
	var who := {"id": _new_id(book), "name": name, "made": int(_now())}
	_set_password(who, word)
	book.accounts[key] = who
	return _open_session(book, who, device)


static func login(name: String, word: String, device: String) -> Dictionary:
	var key := name.to_lower()
	if name == "":
		return _no("Bạn chưa nhập tên tài khoản.", "ten")
	if word == "":
		return _no("Bạn chưa nhập mật khẩu.", "mat_khau")
	if name.length() > NAME_MAX or word.length() > PASS_MAX:
		return _no(WRONG)
	var book := _read()
	var wait := _locked(book, key)
	if wait > 0:
		return _wait(wait)
	var who: Dictionary = book.accounts.get(key, {})
	# tên không có vẫn tính đủ một lượt băm: không để lộ tên nào có thật qua thời gian trả lời
	var salt: PackedByteArray = str(who.get("salt", "00")).hex_decode()
	var got := pbkdf2(word.to_utf8_buffer(), salt, int(who.get("iter", rounds)))
	var right := not who.is_empty() and Crypto.new().constant_time_compare(str(who.hash).hex_decode(), got)
	if not right:
		wait = _miss(book, key)
		_write(book)
		return _wait(wait) if wait > 0 else _no(WRONG)
	book.locks.erase(key)
	if int(who.iter) < rounds:
		_set_password(who, word)
	return _open_session(book, who, device)


## Vào lại bằng phiên đã ghi nhớ. Mỗi lần dùng thì đổi mã mới, mã cũ hết hiệu lực.
static func resume(id: String, token: String, device: String) -> Dictionary:
	var book := _read()
	var who := _by_id(book, id)
	if not _right_session(who, token, device):
		return _no("Phiên đăng nhập đã hết hạn. Mời bạn đăng nhập lại.")
	return _open_session(book, who, device)


static func logout(id: String, token: String, device: String) -> Dictionary:
	var book := _read()
	var who := _by_id(book, id)
	if _right_session(who, token, device):
		who.erase("session")
		_write(book)
	return {"ok": true}


## Dữ liệu chơi từ trước khi có tài khoản thuộc về tài khoản đầu tiên của máy.
static func owns_old_save(id: String) -> bool:
	var book := _read()
	return str(book.get("claimed", "")) == "" and book.accounts.size() == 1 and not _by_id(book, id).is_empty()


static func claim(id: String) -> void:
	var book := _read()
	book.claimed = id
	_write(book)


static func empty() -> bool:
	return _read().accounts.is_empty()


# ---------- bên trong ----------

static func _no(error: String, field := "") -> Dictionary:
	return {"ok": false, "error": error, "field": field}


static func _wait(seconds: int) -> Dictionary:
	return {"ok": false, "error": "Nhập sai quá nhiều lần.", "field": "", "wait": seconds}


static func _now() -> float:
	return Time.get_unix_time_from_system() + clock


static func _open_session(book: Dictionary, who: Dictionary, device: String) -> Dictionary:
	var token := Crypto.new().generate_random_bytes(32).hex_encode()
	if not who.has("role"): # tài khoản đầu tiên của máy là quản trị, mọi tài khoản sau là người chơi
		who["role"] = ADMIN if book.accounts.size() == 1 or str(book.get("claimed", "")) == who.id else PLAYER
	who["last"] = int(_now())
	who["session"] = {"hash": token.sha256_text(), "until": int(_now()) + SESSION_DAYS * 86400, "device": device}
	if _write(book) != OK:
		return _no("Không ghi được dữ liệu tài khoản. Kiểm tra dung lượng ổ đĩa rồi thử lại.")
	return {"ok": true, "id": who.id, "name": who.name, "role": who.role, "token": token}


static func _right_session(who: Dictionary, token: String, device: String) -> bool:
	var s: Variant = who.get("session")
	return s is Dictionary and token != "" and str(s.get("device")) == device and float(s.get("until", 0)) > _now() and Crypto.new().constant_time_compare(str(s.get("hash")).to_utf8_buffer(), token.sha256_text().to_utf8_buffer())


static func _by_id(book: Dictionary, id: String) -> Dictionary:
	for who: Dictionary in book.accounts.values():
		if who.id == id:
			return who
	return {}


static func _new_id(book: Dictionary) -> String:
	var c := Crypto.new()
	while true:
		var id := "CB-%08d" % (10_000_000 + c.generate_random_bytes(8).decode_u32(0) % 90_000_000)
		if _by_id(book, id).is_empty() and not DirAccess.dir_exists_absolute(FOLDER + "/" + id):
			return id
	return ""


static func _set_password(who: Dictionary, word: String) -> void:
	var salt := Crypto.new().generate_random_bytes(16)
	who["iter"] = rounds
	who["salt"] = salt.hex_encode()
	who["hash"] = pbkdf2(word.to_utf8_buffer(), salt, rounds).hex_encode()


## PBKDF2-HMAC-SHA256, lấy 32 byte (một khối). Có bài thử đối chiếu với kết quả chuẩn.
static func pbkdf2(word: PackedByteArray, salt: PackedByteArray, times: int) -> PackedByteArray:
	var c := Crypto.new()
	var u := c.hmac_digest(HashingContext.HASH_SHA256, word, salt + PackedByteArray([0, 0, 0, 1]))
	var p := [u.decode_s64(0), u.decode_s64(8), u.decode_s64(16), u.decode_s64(24)]
	var p0: int = p[0]
	var p1: int = p[1]
	var p2: int = p[2]
	var p3: int = p[3]
	for i in times - 1:
		u = c.hmac_digest(HashingContext.HASH_SHA256, word, u)
		p0 ^= u.decode_s64(0)
		p1 ^= u.decode_s64(8)
		p2 ^= u.decode_s64(16)
		p3 ^= u.decode_s64(24)
	var out := PackedByteArray()
	out.resize(32)
	out.encode_s64(0, p0)
	out.encode_s64(8, p1)
	out.encode_s64(16, p2)
	out.encode_s64(24, p3)
	return out


## Còn khóa bao nhiêu giây.
static func _locked(book: Dictionary, key: String) -> int:
	var l: Variant = book.locks.get(key)
	return clampi(ceili(float(l.until) - _now()), 0, LOCK_MAX) if l is Dictionary else 0


## Ghi một lần sai. Trả về số giây bị khóa, 0 nếu chưa tới mức. Tên không có thật cũng bị khóa y như vậy.
static func _miss(book: Dictionary, key: String) -> int:
	for k: String in book.locks.keys(): # dọn những tên lạ gõ sai từ hôm trước
		if float(book.locks[k].until) + 86400.0 < _now() and not book.accounts.has(k):
			book.locks.erase(k)
	var l: Dictionary = book.locks.get(key, {"n": 0, "until": 0})
	l.n = int(l.n) + 1
	var wait := 0
	if l.n >= TRIES:
		wait = mini(LOCK << mini(int(l.n) - TRIES, 5), LOCK_MAX)
	l.until = int(_now()) + wait
	book.locks[key] = l
	return wait


static func _read() -> Dictionary:
	var broken := false
	for path: String in [file, file + ".cu"]:
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary and json.data.get("accounts") is Dictionary and json.data.get("locks") is Dictionary:
			return json.data
		broken = true
	if broken: # cả bản dự phòng cũng hỏng: cất tệp hỏng sang một bên, không ghi đè
		DirAccess.rename_absolute(file, file + ".hong-%d" % int(_now()))
	return {"version": 1, "claimed": "", "accounts": {}, "locks": {}}


static func _write(book: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var f := FileAccess.open(file + ".moi", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var done := f.store_string(JSON.stringify(book, "\t"))
	f.close()
	if not done:
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(file):
		DirAccess.rename_absolute(file, file + ".cu")
	return DirAccess.rename_absolute(file + ".moi", file)
