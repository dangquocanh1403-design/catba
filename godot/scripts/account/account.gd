class_name Account
## Tài khoản đang chơi trên máy này. Giao diện và game chỉ dùng lớp này; AccountStore là chỗ giữ sổ.
## Lên máy chủ: gán Account.remote = hàm(việc: String, tham số: Array) -> Dictionary (được phép await). Giao diện không phải sửa. Các việc:
##     "register" [tên, mật khẩu, nhập lại, mã máy]   "login" [tên, mật khẩu, mã máy]   "resume" [id, mã phiên, mã máy]   "logout" [id, mã phiên, mã máy]
##     Trả về {"ok": true, "id", "name", "token", "role": "admin" | "player"} hoặc {"ok": false, "error": lời báo tiếng Việt, "field": "ten" | "mat_khau" | "nhap_lai" | "", "wait": số giây bị khóa (nếu có)}.
##     resume phải trả mã phiên mới, mã cũ hết hiệu lực. Mạng hỏng lúc resume thì thêm "keep": true để máy còn giữ phiên.
##
## Tệp lưu riêng của người chơi PHẢI lấy đường dẫn bằng Account.path("ten_tep.json"), đừng viết thẳng "user://...":
##     var path := Account.path("balo.json")
## Chưa đăng nhập (chạy kèm tham số dòng lệnh, bài kiểm) thì ra "user://balo.json" như trước.
## Thêm tệp mới mà người chơi cũ đã có từ trước khi có tài khoản thì ghi thêm vào OLD_FILES.

const SESSION := "user://tai-khoan/phien.dat"
const OLD_FILES := ["characters.json", "balo.json", "vi_tien.json", "gym.json", "dien_thoai.json", "nghe.json"]
const OLD_PHOTOS := "anh"

static var id := "" # Account ID, "" là chưa đăng nhập
static var name := ""
static var role := "" # AccountStore.ADMIN hoặc PLAYER
static var back := false # vừa đăng xuất từ trong game: intro bỏ qua logo
static var old_base := "user://" # thử nghiệm đổi chỗ dữ liệu cũ
static var session_file := SESSION
static var remote := Callable() # máy chủ tài khoản; để trống là dùng sổ trên máy này
static var ruled := "" # quyền máy chủ game báo lúc vào thế giới chung, thắng mọi quyền khác
static var _token := ""


static func on() -> bool:
	return id != ""


## Quyền quản trị: bay, đến nhanh, tua giờ, đi taxi tới nơi luôn, tiền vô hạn. Chưa đăng nhập (bài kiểm, chụp ảnh) thì có đủ trừ tiền vô hạn.
static func power() -> bool:
	return ruled == AccountStore.ADMIN if ruled != "" else id == "" or role == AccountStore.ADMIN


static func path(what: String) -> String:
	return "user://" + what if id == "" else "%s/%s/%s" % [AccountStore.FOLDER, id, what]


static func register(user: String, word: String, again: String, remember: bool) -> Dictionary:
	return _enter(await _ask("register", [user, word, again, _device()]), remember)


static func login(user: String, word: String, remember: bool) -> Dictionary:
	return _enter(await _ask("login", [user, word, _device()]), remember)


static func remembered() -> bool:
	return FileAccess.file_exists(session_file)


## Vào lại bằng phiên đã ghi nhớ trên máy.
static func resume() -> Dictionary:
	var f := FileAccess.open_encrypted_with_pass(session_file, FileAccess.READ, _device())
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	if not (d is Dictionary and d.get("id") is String and d.get("token") is String):
		_forget()
		return {"ok": false, "error": "", "field": ""}
	var got := await _ask("resume", [d.id, d.token, _device()])
	if not got.ok and not got.get("keep", false):
		_forget()
	return _enter(got, true)


static func logout() -> void:
	var was := [id, _token]
	id = ""
	role = ""
	ruled = ""
	_token = ""
	CharStore.file = CharStore.FILE
	_forget()
	if was[0] != "":
		await _ask("logout", [was[0], was[1], _device()])


## Chạy việc nặng (băm mật khẩu) trên luồng phụ để màn hình không khựng.
static func _ask(what: String, args: Array) -> Dictionary:
	if remote.is_valid():
		return await remote.call(what, args)
	var run: Callable = {"register": AccountStore.register, "login": AccountStore.login, "resume": AccountStore.resume, "logout": AccountStore.logout}[what]
	var got := [{}]
	var job := WorkerThreadPool.add_task(func() -> void: got[0] = run.callv(args), true)
	var tree := Engine.get_main_loop() as SceneTree
	while not WorkerThreadPool.is_task_completed(job):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	return got[0]


static func _enter(got: Dictionary, remember: bool) -> Dictionary:
	if not got.ok:
		return got
	id = got.id
	name = got.name
	role = str(got.get("role", AccountStore.PLAYER))
	_token = got.token
	got.erase("token")
	DirAccess.make_dir_recursive_absolute(path("").trim_suffix("/"))
	if AccountStore.owns_old_save(id) and _adopt():
		AccountStore.claim(id)
	CharStore.file = path("characters.json")
	_forget()
	if remember:
		var f := FileAccess.open_encrypted_with_pass(session_file, FileAccess.WRITE, _device())
		if f != null:
			f.store_string(JSON.stringify({"id": id, "token": _token}))
			f.close()
	return got


static func _forget() -> void:
	if FileAccess.file_exists(session_file):
		DirAccess.remove_absolute(session_file)


## Mã của máy này: phiên chép sang máy khác không dùng được.
static func _device() -> String:
	return ("catba|" + OS.get_unique_id()).sha256_text()


## Chép nhân vật, balo, ví, phòng gym, điện thoại, ảnh đã có từ trước khi có tài khoản. Bản gốc để nguyên.
static func _adopt() -> bool:
	var fine := true
	for f: String in OLD_FILES:
		if FileAccess.file_exists(old_base + f) and not FileAccess.file_exists(path(f)):
			fine = DirAccess.copy_absolute(old_base + f, path(f)) == OK and fine
	if DirAccess.dir_exists_absolute(old_base + OLD_PHOTOS):
		DirAccess.make_dir_recursive_absolute(path(OLD_PHOTOS))
		for f in DirAccess.get_files_at(old_base + OLD_PHOTOS):
			var to := path(OLD_PHOTOS + "/" + f)
			if not FileAccess.file_exists(to):
				fine = DirAccess.copy_absolute(old_base + OLD_PHOTOS + "/" + f, to) == OK and fine
	return fine
