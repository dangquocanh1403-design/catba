class_name NetAccount
## Màn hình đăng nhập hỏi máy chủ thay vì sổ trên máy: net.gd gán Account.remote = NetAccount.new(net).ask khi có địa chỉ Backend.
## Nhân vật trên máy chủ là bản chính, mỗi lần đăng nhập chép về máy; chưa có thì NetClient gửi bản vừa tạo lên.

const FIELDS := {"taken": "ten", "bad_name": "ten", "bad_password": "mat_khau"}

var net: NetNode


func _init(n: NetNode) -> void:
	net = n


func ask(what: String, args: Array) -> Dictionary:
	match what:
		"register":
			if args[1] != args[2]:
				return {"ok": false, "error": "Hai mật khẩu không giống nhau.", "field": "nhap_lai"}
			return _in(await net.api.send("POST", "/v1/register", {"username": args[0], "password": args[1]}))
		"login":
			return _in(await net.api.send("POST", "/v1/login", {"username": args[0], "password": args[1]}))
		"resume":
			return _in(await net.api.send("POST", "/v1/resume", {}, args[1]))
	net.leave() # logout
	net.token = ""
	net.character = false
	await net.api.send("POST", "/v1/logout", {}, args[1])
	return {"ok": true}


func _in(r: Dictionary) -> Dictionary:
	if not r.ok:
		var out := {"ok": false, "error": str(r.message), "field": FIELDS.get(r.error, ""), "keep": r.error != "session"}
		if r.has("wait"):
			out.wait = int(r.wait)
		return out
	net.token = str(r.token)
	net.character = r.get("character") is Dictionary
	var id := str(r.account.id)
	if not id.is_valid_filename():
		return {"ok": false, "error": "Máy chủ trả lời sai định dạng.", "field": ""}
	if net.character:
		var look: Dictionary = r.character.look
		look.name = str(r.character.name) if str(r.character.name) != str(r.account.name) else str(look.get("name", ""))
		DirAccess.make_dir_recursive_absolute("%s/%s" % [AccountStore.FOLDER, id])
		var was := CharStore.file
		CharStore.file = "%s/%s/characters.json" % [AccountStore.FOLDER, id]
		CharStore.save_look(look)
		var books: Variant = r.character.state.get("books") # sổ nghề, phòng gym, tủ đồ máy chủ cất hộ
		if books is Dictionary:
			for k: String in NetLedger.BOOKS:
				if not books.get(k) is String:
					continue
				if k == "tu_do":
					var mine: Variant = JSON.parse_string(books[k])
					if mine is Array:
						CharStore.add_closet(mine.filter(func(x: Variant) -> bool: return x is String))
				else:
					var f := FileAccess.open("%s/%s/%s" % [AccountStore.FOLDER, id, k], FileAccess.WRITE)
					if f:
						f.store_string(books[k])
		CharStore.file = was
	return {"ok": true, "id": id, "name": str(r.account.name), "token": net.token, "role": AccountStore.ADMIN if r.account.get("admin") == true else AccountStore.PLAYER}
