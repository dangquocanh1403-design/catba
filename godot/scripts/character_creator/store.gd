class_name CharStore
## Lưu và đọc nhân vật. Tệp user://characters.json: {"version", "active", "people": {tài khoản: ngoại hình}, "closet": {tài khoản: đồ đã mua}}.
## Chơi một mình thì chỉ có tài khoản "local"; sau này có server thì mỗi tài khoản một mục, hoặc gửi thẳng pack() qua mạng.
## Dữ liệu từ ngoài vào (tệp, mạng) luôn đi qua clean(): bỏ khóa lạ, mã món không có, chặn số ngoài giới hạn.

const FILE := "user://characters.json"
const LOCAL := "local"
const MAX_INK := 24
const MAX_CLOSET := 400
const NAME_MIN := 2
const NAME_MAX := 20

static var file := FILE # thử nghiệm đổi sang tệp khác


static func _read() -> Dictionary:
	for path in [file, file + ".cu"]: # tệp chính hỏng (mất điện lúc ghi) thì dùng bản trước đó
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary and json.data.get("people") is Dictionary:
			return json.data
	return {"version": CharLook.VERSION, "active": LOCAL, "people": {}}


static func has(who := LOCAL) -> bool:
	return _read().people.has(who)


## Ngoại hình đã lưu, hoặc người mặc định nếu chưa tạo.
static func load_look(who := LOCAL) -> Dictionary:
	var all := _read()
	return clean(all.people[who]) if all.people.get(who) is Dictionary else CharLook.fresh()


static func save_look(look: Dictionary, who := LOCAL) -> Error:
	var all := _read()
	all.version = CharLook.VERSION
	all.active = who
	all.people[who] = clean(look)
	return _write(all)


static func _write(all: Dictionary) -> Error:
	var f := FileAccess.open(file + ".moi", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(all, "\t"))
	f.close()
	var d := DirAccess.open(file.get_base_dir())
	if FileAccess.file_exists(file):
		d.rename(file, file + ".cu")
	return d.rename(file + ".moi", file)


## Tủ đồ: khóa các món đã mua (StylePrice.key), món mới mua đứng cuối.
static func closet(who := LOCAL) -> Array:
	var all: Variant = _read().get("closet")
	var mine: Variant = all.get(who) if all is Dictionary else null
	return (mine as Array).filter(func(k: Variant) -> bool: return k is String) if mine is Array else []


static func add_closet(keys: Array, who := LOCAL) -> Error:
	var all := _read()
	var mine := closet(who).filter(func(k: String) -> bool: return k not in keys)
	for k: String in keys:
		if k not in mine:
			mine.append(k)
	if not all.get("closet") is Dictionary:
		all.closet = {}
	all.closet[who] = mine.slice(-MAX_CLOSET)
	return _write(all)


## Gói gọn để gửi qua mạng: chuỗi JSON nén, thường dưới 1 KB.
static func pack(look: Dictionary) -> PackedByteArray:
	return JSON.stringify(clean(look)).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)


static func unpack(data: PackedByteArray) -> Dictionary:
	var raw := data.decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE)
	var v: Variant = JSON.parse_string(raw.get_string_from_utf8()) if not raw.is_empty() else null
	return clean(v if v is Dictionary else {})


static func clean(raw: Dictionary) -> Dictionary:
	var g := "nu" if str(raw.get("gender", "nam")) == "nu" else "nam"
	var out := CharLook.fresh(g)
	for k in ["face", "body"]:
		var d: Dictionary = raw.get(k) if raw.get(k) is Dictionary else {}
		for n: String in (CharLook.FACE_KEYS if k == "face" else CharLook.BODY_KEYS):
			var v := _num(d.get(n), 0.0, -1.0, 1.0)
			if v != 0.0:
				out[k][n] = v
	out.name = tidy_name(str(raw.get("name", "")))
	out.gym = CharMuscle.clean(raw.get("gym"))
	for k in ["skin_color", "eye_color", "hair_color", "hair_tip", "brow_color", "beard_color", "lips"]:
		out[k] = _colour(raw.get(k), out[k], k in ["hair_tip", "brow_color", "beard_color", "lips"])
	out.face_preset = str(raw.get("face_preset", "")) if not CharLook.item("mat_" + g, str(raw.get("face_preset", ""))).is_empty() else ""
	for e: Array in [["hairstyle", "toc_" + g], ["beard", "rau"], ["brow", "may"]]:
		var id := str(raw.get(e[0], ""))
		if not CharLook.item(e[1], id).is_empty():
			out[e[0]] = id
	if raw.get("clothing") is Dictionary:
		out.clothing = _worn(raw.clothing, "nhom_quan_ao", "qa_%s_" + g)
	if raw.get("accessories") is Dictionary:
		out.accessories = _worn(raw.accessories, "nhom_phu_kien", "pk_%s")
	if raw.get("tattoos") is Array:
		for t: Variant in raw.tattoos:
			if t is Dictionary and out.tattoos.size() < MAX_INK and not CharLook.item("hinh_xam", str(t.get("id", ""))).is_empty() and not CharLook.item("vung_xam", str(t.get("zone", ""))).is_empty():
				out.tattoos.append({"zone": str(t.zone), "id": str(t.id), "size": _num(t.get("size"), 1.0, 0.5, 2.0), "x": _num(t.get("x"), 0.0, -0.6, 0.6), "y": _num(t.get("y"), 0.0, -0.3, 0.3), "turn": _num(t.get("turn"), 0.0, -180.0, 180.0)})
	return out


## Tên mọi người nhìn thấy (chat, danh bạ...). Chưa đặt thì dùng tên tài khoản.
static func display_name(look: Dictionary) -> String:
	var own := tidy_name(str(look.get("name", "")))
	return own if own != "" else Account.name if Account.on() else "Người chơi"


## Lỗi của tên hiển thị, "" là dùng được. Để trống cũng được.
static func name_error(text: String) -> String:
	var t := _one_space(text)
	if t == "":
		return ""
	if t.length() < NAME_MIN or t.length() > NAME_MAX:
		return "Tên hiển thị dài từ %d đến %d ký tự." % [NAME_MIN, NAME_MAX]
	for c in t:
		if not _name_char(c):
			return "Tên hiển thị chỉ dùng chữ, số, dấu cách và _ - ."
	return ""


static func tidy_name(text: String) -> String:
	return _one_space(text) if name_error(text) == "" else ""


static func _one_space(text: String) -> String:
	return " ".join(text.strip_edges().split(" ", false))


static func _name_char(c: String) -> bool:
	var u := c.unicode_at(0)
	return c in " _-." or u >= 48 and u <= 57 or c.to_lower() != c.to_upper() or u >= 0x300 and u <= 0x36f # dấu tiếng Việt gõ rời


static func _worn(d: Dictionary, groups: String, key: String) -> Dictionary:
	var out := {}
	for g: Dictionary in CharLook.items(groups):
		var on: Variant = d.get(g.id)
		if not on is Dictionary or CharLook.item(key % g.id, str(on.get("id", ""))).is_empty():
			continue
		var e := {"id": str(on.id)}
		for c in ["color", "color2"]:
			var v := _colour(on.get(c), "", true)
			if v != "":
				e[c] = v
		if str(on.get("pattern", "")) != "" and not CharLook.item("hoa_van", str(on.pattern)).is_empty():
			e.pattern = str(on.pattern)
		out[g.id] = e
	return out


static func _num(v: Variant, other: float, low: float, high: float) -> float:
	return snappedf(clampf(float(v), low, high), 0.001) if (v is float or v is int) and is_finite(float(v)) else other


static func _colour(v: Variant, other: String, empty_ok := false) -> String:
	if v is String and (v as String).length() == 6 and (v as String).is_valid_hex_number():
		return (v as String).to_lower()
	return "" if empty_ok and v is String and v == "" else other
