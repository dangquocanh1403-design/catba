class_name CharLook
## Dữ liệu ngoại hình của một nhân vật: một Dictionary chỉ gồm chữ, số, mảng, nên ghi thẳng ra JSON,
## gửi qua mạng hay cất theo tài khoản đều được. Khóa tiếng Anh, mã món theo characters/catalog.json.

const VERSION := 1
const CATALOG := "res://characters/catalog.json"

## Thanh kéo của khuôn mặt: [nhóm, [[mã nét, tên, một chiều?], ...]]
const FACE := [
	["Hình dạng", [["mat_tron", "Tròn", 1], ["mat_trai_xoan", "Trái xoan", 1], ["mat_vuong", "Vuông", 1], ["mat_dai", "Dài", 1], ["mat_trai_tim", "Trái tim", 1], ["mat_kim_cuong", "Kim cương", 1], ["dau_rong", "Bề ngang đầu"], ["dau_cao", "Chiều dài đầu"], ["mat_beo", "Độ đầy đặn"], ["tuoi", "Tuổi", 1], ["goc_au", "Nét Âu", 1], ["goc_phi", "Nét Phi", 1]]],
	["Trán", [["tran_cao", "Chiều cao trán"], ["tran_nho", "Độ dô trán"], ["thai_duong", "Bề rộng thái dương"]]],
	["Gò má", [["go_ma", "Độ nổi gò má"], ["ma_cao", "Vị trí gò má"], ["ma_day", "Độ đầy má"]]],
	["Xương hàm, cằm", [["ham_rong", "Bề rộng hàm"], ["ham_ha", "Độ dài hàm"], ["cam_rong", "Bề rộng cằm"], ["cam_dai", "Độ dài cằm"], ["cam_nho", "Độ nhô cằm"], ["cam_nhon", "Cằm nhọn", 1], ["cam_che", "Cằm chẻ", 1]]],
	["Mắt", [["mat_to", "Độ to"], ["mat_mo", "Độ mở"], ["mat_cach", "Khoảng cách hai mắt"], ["mat_cao", "Vị trí mắt"], ["mat_xech", "Độ xếch"], ["mi_lot", "Nếp mí"], ["bong_mat", "Bọng mắt"]]],
	["Lông mày", [["may_cao", "Vị trí lông mày"], ["may_xech", "Độ xếch lông mày"], ["may_nho", "Độ nhô chân mày"]]],
	["Mũi", [["mui_rong", "Bề rộng mũi"], ["mui_dai", "Độ dài mũi"], ["mui_cao", "Độ cao sống mũi"], ["mui_gu", "Gù hoặc võng"], ["mui_chop", "Hếch hoặc khoằm"], ["dau_mui", "Đầu mũi"], ["canh_mui", "Cánh mũi"]]],
	["Miệng", [["mieng_rong", "Bề rộng miệng"], ["moi_tren", "Môi trên"], ["moi_duoi", "Môi dưới"], ["mieng_cao", "Vị trí miệng"], ["khoe_mieng", "Khóe miệng"]]],
	["Tai", [["tai_to", "Độ to tai"], ["tai_venh", "Độ vểnh"], ["dai_tai", "Dái tai"]]],
]
const BODY := [
	["Vóc dáng", [["chieu_cao", "Chiều cao"], ["can_nang", "Cân nặng"], ["co_bap", "Cơ bắp"]]],
	["Thân trên", [["vai", "Bề rộng vai"], ["nguc", "Độ dày ngực"], ["vong_mot", "Vòng ngực", 0, "nu"], ["eo", "Vòng eo"], ["bung", "Bụng"], ["co_to", "Cổ"], ["bap_tay", "Bắp tay"]]],
	["Thân dưới", [["hong", "Bề rộng hông"], ["mong", "Mông"], ["bap_chan", "Bắp chân"], ["chan_dai", "Chiều dài chân"]]],
]
static var FACE_KEYS := _keys(FACE)
static var BODY_KEYS := _keys(BODY)
static var _catalog := {}


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	return _catalog


static func items(key: String) -> Array:
	return catalog().get(key, [])


static func item(key: String, id: String) -> Dictionary:
	for i: Dictionary in items(key):
		if i.id == id:
			return i
	return {}


static func fresh(gender := "nam") -> Dictionary:
	return {
		"version": VERSION, "gender": gender, "name": "", # name: tên hiển thị, hỏi qua CharStore.display_name()
		"face_preset": "", "face": {}, "body": {}, "gym": {}, # gym: cơ tập được ở Quốc Fitness (CharMuscle)
		"skin_color": "d8a883", "eye_color": "4a2a16",
		"brow": "may_01" if gender == "nam" else "may_06", "brow_color": "",
		"hairstyle": "side_part" if gender == "nam" else "buoc_cao", "hair_color": "17120f", "hair_tip": "",
		"beard": "khong", "beard_color": "",
		"lips": "",
		"tattoos": [], "accessories": {}, "clothing": {
			"ao": {"id": "ao_phong"}, "quan": {"id": "jean"},
			"giay": {"id": "sneaker" if gender == "nam" else "bup_be"},
		},
	}


static func _keys(groups: Array) -> Array[String]:
	var out: Array[String] = []
	for g: Array in groups:
		for k: Array in g[1]:
			out.append(k[0])
	return out


const SKINS := ["f1d3bd", "e8c3a4", "dcb08c", "d8a883", "c9966e", "b8835b", "a06d48", "855538", "6b4129", "50301f", "38211a"]
const EYES := ["2a1710", "3a2010", "4a2a16", "6b4423", "8a6a3a", "5f7040", "4f7a5a", "4a6f8f", "7fa3bf", "8d969c"]
const HAIRS := ["0d0b0a", "17120f", "2a1c14", "432a1a", "5f3c22", "7d5230", "a5733f", "c99a5b", "e0c48c", "7a2d1a", "a03a1c", "8f9296", "d9d9d6", "5a1f2e", "24406e", "3c6b4f", "7a4a8c", "d17a9a"]
const DYES := ["f2f1ed", "d9d6cc", "a9abb0", "6d7076", "3c3f45", "1b1c1f", "3a2a1e", "6b4a2f", "a88f68", "d8c39a", "7a1f2a", "b3261e", "d8603a", "e0a030", "f0d45a", "7f8f4a", "2f6b45", "1f4d3a", "2f6f73", "4aa0b8", "7fb0d8", "2f5f9e", "1d2b52", "5a4a8c", "a06ab0", "e0a0b8", "c04a78"]


## Người ngẫu nhiên. `only`: mục đang đứng (mat, toc, dang, xam, phu_kien, quan_ao), rỗng là tất cả.
static func shuffle(from: Dictionary, only := "") -> Dictionary:
	var look := from.duplicate(true)
	var g: String = look.gender
	if only in ["", "mat"]:
		var p: Dictionary = items("mat_" + g).pick_random()
		look.face_preset = p.id
		look.face = (p.net as Dictionary).duplicate()
		for k in FACE_KEYS:
			if k in ["tuoi", "goc_au", "goc_phi"] or k.begins_with("mat_t") or k in ["mat_vuong", "mat_dai", "mat_kim_cuong", "cam_che", "cam_nhon"]:
				continue
			look.face[k] = clampf(float(look.face.get(k, 0.0)) + randfn(0.0, 0.22), -0.8, 0.8)
		look.skin_color = p.da if randf() < 0.6 else SKINS[randi_range(1, 6)]
		look.eye_color = p.mat if randf() < 0.8 else EYES.pick_random()
		look.brow = p.may
	if only in ["", "toc"]:
		look.hairstyle = items("toc_" + g).pick_random().id
		look.hair_color = HAIRS[randi_range(0, 3)] if randf() < 0.7 else HAIRS.pick_random()
		look.hair_tip = ""
		look.beard = items("rau").pick_random().id if g == "nam" and randf() < 0.45 else "khong"
	if only in ["", "dang"]:
		look.body = {}
		for k in BODY_KEYS:
			look.body[k] = clampf(randfn(0.0, 0.3), -0.85, 0.85)
	if only in ["", "xam"]:
		look.tattoos = []
		for i in (0 if only == "" and randf() < 0.5 else randi_range(1, 4)):
			var z: String = items("vung_xam").pick_random().id
			look.tattoos.append({"zone": z, "id": designs(z).pick_random().id, "size": randf_range(0.8, 1.3), "x": 0.0, "y": 0.0, "turn": 0.0})
	if only in ["", "phu_kien"]:
		look.accessories = {}
		for s: Dictionary in items("nhom_phu_kien"):
			var chance: float = {"mu": 0.25, "kinh": 0.3, "tai": 0.35, "khau_trang": 0.05, "day_co": 0.35, "mat_day": 0.25, "dong_ho": 0.5, "vong_tay": 0.3, "nhan": 0.3, "tui": 0.2, "khan": 0.05}.get(s.id, 0.2)
			if randf() < chance:
				look.accessories[s.id] = {"id": items("pk_" + s.id).pick_random().id}
	if only in ["", "quan_ao"]:
		look.clothing = {}
		var dress := g == "nu" and randf() < 0.3 or g == "nam" and randf() < 0.05
		for s: String in (["dam", "giay"] if dress else ["ao", "quan", "giay"]):
			var it: Dictionary = items("qa_%s_%s" % [s, g]).pick_random()
			look.clothing[s] = {"id": it.id}
			if randf() < 0.6:
				look.clothing[s].color = DYES.pick_random()
			if it.has("hoa") and randf() < 0.25:
				look.clothing[s].pattern = it.get("hoa_san", items("hoa_van")[randi_range(1, 7)].id)
				look.clothing[s].color2 = DYES.pick_random()
	return look


## Mẫu xăm dùng được cho vị trí `zone`.
static func designs(zone: String) -> Array:
	var part := zone.get_slice("_", 0)
	return items("hinh_xam").filter(func(h: Dictionary) -> bool: return part in h.noi)
