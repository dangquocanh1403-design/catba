class_name Items
## Danh mục đồ trong balo. Hình và mô hình: items/<id>.webp, items/<id>.glb (tools/make-items.py). Các con số là luật chơi tự đặt.
## price: giá mua ở quầy, đồng (ESTIMATED theo mặt bằng giá khu du lịch, sửa ở đây). kind: an (phím ăn), uong (phím uống), thuoc, cam_tay (cầm trên tay), doi (đội đầu), mo (mở ra xem)

const LIST := {
	"banh_mi_cay": {"name": "Bánh mì cay", "price": 5000, "kind": "an", "stack": 10, "food": 35.0, "note": "Bánh mì que Hải Phòng, nhân pa tê, chí chương cay."},
	"chuoi": {"name": "Nải chuối", "price": 25000, "kind": "an", "stack": 10, "food": 22.0, "stamina": 20.0, "note": "Chuối chín, ăn vào lại sức nhanh."},
	"cam": {"name": "Cam giấy Gia Luận", "price": 10000, "kind": "an", "stack": 10, "food": 12.0, "drink": 16.0, "note": "Đặc sản làng Gia Luận: quả nhỏ, vỏ mỏng, mọng nước."},
	"khoai_lang": {"name": "Khoai lang", "price": 15000, "kind": "an", "stack": 10, "food": 28.0, "note": "Khoai lang nướng, chắc bụng."},
	"ca_hop": {"name": "Cá hộp", "price": 20000, "kind": "an", "stack": 10, "food": 40.0, "note": "Cá trích đóng hộp, để được lâu."},
	"nuoc_suoi": {"name": "Nước suối", "price": 10000, "kind": "uong", "stack": 10, "drink": 35.0, "note": "Chai 500 ml."},
	"dua": {"name": "Dừa xiêm", "price": 25000, "kind": "uong", "stack": 5, "drink": 42.0, "stamina": 25.0, "note": "Dừa gọt sẵn, cắm ống hút."},
	"sua": {"name": "Sữa tươi", "price": 38000, "kind": "uong", "stack": 5, "drink": 24.0, "food": 14.0, "note": "Hộp 1 lít, vừa no vừa đỡ khát."},
	"mat_ong": {"name": "Mật ong rừng Cát Bà", "price": 150000, "kind": "uong", "stack": 5, "stamina": 100.0, "food": 10.0, "health": 10.0, "note": "Mật ong hoa rừng, đặc sản đảo. Uống vào đầy lại thể lực."},
	"hop_y_te": {"name": "Hộp cứu thương", "price": 120000, "kind": "thuoc", "stack": 3, "health": 70.0, "note": "Bông băng, thuốc sát trùng. Hồi nhiều máu."},
	"bang_gac": {"name": "Băng gạc", "price": 10000, "kind": "thuoc", "stack": 10, "health": 25.0, "note": "Cuộn băng y tế. Hồi một ít máu."},
	"den_pin": {"name": "Đèn pin", "price": 80000, "kind": "cam_tay", "stack": 1, "note": "Cầm trên tay, soi sáng đường tối và hang động."},
	"ong_nhom": {"name": "Ống nhòm", "price": 350000, "kind": "mo", "stack": 1, "verb": "Nhìn xa", "note": "Ngắm vịnh, tìm đường từ xa. Lăn chuột để phóng to."},
	"ban_do": {"name": "Bản đồ Cát Bà", "price": 20000, "kind": "mo", "stack": 1, "verb": "Mở bản đồ", "note": "Bản đồ giấy cả đảo, đánh dấu được điểm muốn đến."},
	"non_la": {"name": "Nón lá", "price": 50000, "kind": "doi", "stack": 1, "note": "Đội đầu che nắng, che mưa."},
	"mu_vai": {"name": "Mũ vải", "price": 60000, "kind": "doi", "stack": 1, "note": "Mũ rộng vành đi rừng, đi biển."},
}
const VERB := {"an": "Ăn", "uong": "Uống", "thuoc": "Dùng", "cam_tay": "Cầm", "doi": "Đội", "mo": "Mở"}
const EFFECTS := [["health", "Máu"], ["stamina", "Thể lực"], ["food", "Độ no"], ["drink", "Nước"]]
const START := [["banh_mi_cay", 2], ["nuoc_suoi", 2], ["chuoi", 1], ["cam", 2], ["bang_gac", 1], ["den_pin", 1], ["ong_nhom", 1], ["ban_do", 1], ["non_la", 1]]

static var _models := {}
static var _icons := {}


static func title(id: String) -> String:
	return LIST[id].name


static func icon(id: String) -> Texture2D:
	if not _icons.has(id): # giữ lại, thả ra là ô vẽ thành màu trắng
		_icons[id] = load("res://items/%s.webp" % id)
	return _icons[id]


static func verb(id: String) -> String:
	return LIST[id].get("verb", VERB[LIST[id].kind])


static func model(id: String) -> Node3D:
	if not _models.has(id):
		_models[id] = load("res://items/%s.glb" % id)
	var n: Node3D = (_models[id] as PackedScene).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = 70.0
	return n
