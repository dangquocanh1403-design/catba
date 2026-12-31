class_name StylePrice
## Giá quần áo, phụ kiện, làm tóc, xăm hình (đồng) và tủ đồ đã mua. Giá do game tự đặt, không phải giá thật của cửa hàng nào.
## Tủ đồ nằm cùng tệp với nhân vật (CharStore, mục "closet"): món nào, màu nào đã mua thì lần sau mặc lại không mất tiền.

const WEAR := {
	"ao": 180_000, "quan": 320_000, "dam": 420_000, "giay": 380_000,
	"mu": 120_000, "kinh": 150_000, "tai": 90_000, "khau_trang": 15_000, "day_co": 160_000, "mat_day": 120_000, "dong_ho": 650_000, "vong_tay": 110_000, "nhan": 130_000, "tui": 290_000, "khan": 90_000,
}
## Món lệch nhiều so với giá chung của ô. Khóa "ô/mã" khi hai ô có món trùng mã.
const ITEM := {
	"ao_phong": 150_000, "ao/ba_lo": 90_000, "polo": 220_000, "so_mi": 280_000, "so_mi_ngan": 250_000, "hoodie": 350_000, "ao_len": 380_000, "bomber": 520_000, "ao_gio": 420_000, "ao_khoac": 480_000, "vest": 1_200_000,
	"croptop": 130_000, "hai_day": 110_000, "ao_kieu": 260_000,
	"jean": 390_000, "jean_ong_rong": 420_000, "quan_tay": 380_000, "short_the_thao": 140_000, "short_jean": 220_000, "short_kaki": 210_000, "legging": 160_000, "vay_but_chi": 260_000, "vay_xoe": 250_000, "vay_xep": 280_000,
	"dam_da_hoi": 1_500_000, "ao_dai": 950_000, "dam_tang": 520_000, "dam_suong": 350_000,
	"sneaker": 550_000, "giay/the_thao": 650_000, "da_nau": 780_000, "giay_tay": 850_000, "leo_nui": 890_000, "bot_da": 920_000, "bot_nu": 720_000, "dep_le": 80_000, "dep_tong": 50_000, "sandal": 180_000,
	"non_la": 60_000, "phot": 220_000, "tai_nghe": 490_000, "kinh/the_thao": 220_000, "ram_phi_cong": 220_000, "vong_ngoc": 350_000, "dh_thep": 1_200_000, "dh_thong_minh": 1_900_000, "tui_da": 550_000, "tui/ba_lo": 420_000, "kt_y_te": 5_000, "nhan_da_quy": 450_000,
}
const CUT := 120_000 # kiểu tóc mới
const CUT_BIG := 180_000 # uốn, tết, búi
const BIG := ["curly", "mai_han", "xoan_dai", "xoan_ngan", "tet_bim", "bui_cao", "bui_nam", "dai_layer"]
const DYE := 300_000
const TIP := 200_000
const BEARD := 50_000
const BEARD_DYE := 80_000
const INK_MIN := 200_000 # hình xăm nhỏ nhất
const INK_CM2 := 6_000 # mỗi cm² khung hình
const INK_RING := {"vong_den": 500_000, "vong_thoi": 700_000, "day_gai": 700_000, "vong_dao": 1_200_000, "kin_dao": 4_500_000} # vòng quanh tay, chân
const INK_COLOURED := ["hoa_hong", "sen_mau", "song", "canh_tim"] # hình có màu: thêm 30 %
const INK_TOUCH := 150_000 # dặm lại: dời, xoay, chỉnh cỡ hình đã có


static func of(slot: String, id: String) -> int:
	return int(ITEM.get(slot + "/" + id, ITEM.get(id, WEAR.get(slot, 200_000))))


static func cut(id: String) -> int:
	return CUT_BIG if id in BIG else CUT


## Giá xăm một hình theo mẫu và cỡ (1 = cỡ mẫu), làm tròn 50.000.
static func ink(id: String, size := 1.0) -> int:
	var it := CharLook.item("hinh_xam", id)
	var n: float = float(INK_RING.get(id, 0)) * (0.5 + 0.5 * size)
	if n == 0.0:
		var w := float(it.get("rong", 0.1)) * 100.0 * size
		n = w * w * float(it.get("ti_le", 1.0)) * INK_CM2
	return maxi(INK_MIN, roundi(n * (1.3 if id in INK_COLOURED else 1.0) / 50_000.0) * 50_000)


## Xóa bằng laser: nửa giá xăm.
static func erase_ink(t: Dictionary) -> int:
	return maxi(INK_MIN, roundi(ink(t.id, t.size) * 0.5 / 50_000.0) * 50_000)


static func _ink_bill(was: Array, now: Array) -> Array:
	var out := []
	var left := was.duplicate()
	var fresh := []
	for t: Dictionary in now: # hình còn nguyên
		var at := left.find_custom(func(o: Dictionary) -> bool: return o.zone == t.zone and o.id == t.id and ["size", "x", "y", "turn"].all(func(k: String) -> bool: return absf(float(o[k]) - float(t[k])) < 0.002))
		if at < 0:
			fresh.append(t)
		else:
			left.remove_at(at)
	var name_ := func(t: Dictionary) -> String: return "%s, %s" % [CharLook.item("hinh_xam", t.id).ten, str(CharLook.item("vung_xam", t.zone).ten).to_lower()]
	for t: Dictionary in fresh:
		var at := left.find_custom(func(o: Dictionary) -> bool: return o.zone == t.zone and o.id == t.id)
		if at < 0:
			out.append(["Xăm " + name_.call(t), ink(t.id, t.size)])
		else:
			out.append(["Dặm lại " + name_.call(t), maxi(INK_TOUCH, ink(t.id, t.size) - ink(t.id, left[at].size))])
			left.remove_at(at)
	for t: Dictionary in left:
		out.append(["Xóa " + name_.call(t), erase_ink(t)])
	return out


static func key(slot: String, e: Dictionary) -> String:
	return "/".join([slot, str(e.get("id", "")), str(e.get("color", "")), str(e.get("pattern", "")), str(e.get("color2", ""))])


static func keys(look: Dictionary) -> Array:
	var out := []
	for store: String in ["clothing", "accessories"]:
		for slot: String in look.get(store, {}):
			out.append(key(slot, look[store][slot]))
	return out


## Bản đã mua gần nhất của một món: {id, color...}, rỗng nếu chưa có.
static func owned(closet: Array, slot: String, id: String) -> Dictionary:
	for i in range(closet.size() - 1, -1, -1):
		var p := str(closet[i]).split("/")
		if p.size() == 5 and p[0] == slot and p[1] == id:
			var e := {"id": id}
			for k: Array in [["color", p[2]], ["pattern", p[3]], ["color2", p[4]]]:
				if k[1] != "":
					e[k[0]] = k[1]
			return e
	return {}


## Hóa đơn khi đổi từ `was` sang `now`: [[tên, tiền], ...]. shop: "quan_ao", "toc" hoặc "xam"; closet: đồ đã có.
static func bill(shop: String, was: Dictionary, now: Dictionary, closet: Array) -> Array:
	var out := []
	if shop == "quan_ao":
		var have := closet + keys(was)
		for g: Array in [["clothing", "qa_%s_" + str(now.gender)], ["accessories", "pk_%s"]]:
			for slot: String in now[g[0]]:
				var e: Dictionary = now[g[0]][slot]
				if key(slot, e) not in have:
					out.append([str(CharLook.item(g[1] % slot, e.id).get("ten", slot)), of(slot, e.id)])
	elif shop == "toc":
		if now.hairstyle != was.hairstyle:
			out.append(["Cắt tóc: " + str(CharLook.item("toc_" + str(now.gender), now.hairstyle).get("ten", "")), cut(now.hairstyle)])
		if now.hair_color != was.hair_color:
			out.append(["Nhuộm tóc", DYE])
		if now.hair_tip != was.hair_tip and now.hair_tip != "":
			out.append(["Nhuộm ngọn", TIP])
		if now.beard != was.beard:
			out.append(["Cạo râu" if now.beard == "khong" else "Tỉa râu", BEARD])
		if now.beard_color != was.beard_color and now.beard != "khong" and now.beard_color != "":
			out.append(["Nhuộm râu", BEARD_DYE])
	elif shop == "xam":
		out = _ink_bill(was.tattoos, now.tattoos)
	return out


static func total(list: Array) -> int:
	var n := 0
	for l: Array in list:
		n += int(l[1])
	return n
