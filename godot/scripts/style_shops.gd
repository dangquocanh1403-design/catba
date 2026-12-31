class_name StyleShops
extends SchoolCafes
## Cửa hàng quần áo Souvenirs Cát Bà (164b đường 1/4) và tiệm tóc Minh Thu (119 đường 1/4), tools/style_shops.py -> data/style_shops.json.
## Người chơi tới quầy, gương hay ghế cắt để đổi quần áo, tóc, có trả tiền: scripts/style_visit.gd.
## Mặt tiền cửa hàng quần áo, cách treo hàng, đồ đạc tiệm tóc: ảnh khách chụp trên Google Maps và haiphongreview.com (chỉ xem, không đưa ảnh vào game; số điện thoại trên biển để trống).
## ESTIMATED: mọi kích thước, mặt tiền tiệm tóc. TRANG TRÍ: quầy, phòng thử, ma nơ canh, người, giá tiền.
## Khung như SchoolCafes: gốc giữa chân mặt tiền, x sang phải khi đứng ngoài đường nhìn vào, z ra đường.

const CF := 0.15 # sàn cửa hàng quần áo
const SF := 0.20 # sàn tiệm tóc
const CLOTH := "cua-hang-quan-ao"
const HAIR := "tiem-toc"
const HUES := [Color("20242b"), Color("2b3a55"), Color("4a4d52"), Color("e9e6de"), Color("6b7a5a"), Color("1b1c1f"), Color("8a8f96"), Color("b9a583"), Color("7a2f35"), Color("35506e")]
const GOLD := Color("d9b36a")

var desks: Array = [] # chỗ phục vụ: {shop, at, name}


static func load_shops() -> Dictionary:
	if not FileAccess.file_exists("res://data/style_shops.json"):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/style_shops.json"))


func raise_shops(d: Dictionary, leaves: Material, noise_tex: Texture2D, cars: Material) -> void:
	cafes = d
	setup(leaves, noise_tex, cars, 164119)
	_slanted = FontVariation.new()
	_slanted.base_font = load("res://fonts/Lobster-Regular.ttf")
	for q: Array in [["QuanAo", _boutique, _boutique_in], ["Toc", _salon, _salon_in]]:
		_mass("Shop" + q[0], q[1], 900.0, 210.0)
		_mass("Shop" + q[0] + "In", q[2], 75.0, 60.0)
	_finish_bushes("ShopBush")
	_dummies()
	_pole_light()
	var bikes := []
	for q: Array in [[CLOTH, -1.5, 1.75, 1.45], [HAIR, -2.4, 1.7, 0.25], [HAIR, -1.65, 1.75, 0.15]]:
		bikes.append(_facing_t(q[0], q[1], q[2], q[3]))
	_bikes_fine(bikes, car_mat, "ShopBikes")
	_people()
	_ways()
	for q: Array in [[CLOTH, 0.4, CF, -2.2, "giá treo quần áo"], [CLOTH, -1.2, CF, -5.7, "quầy cửa hàng quần áo"], [CLOTH, 1.6, CF, -6.2, "gương thử đồ"], [HAIR, 1.7, SF, -1.9, "quầy tiệm tóc"], [HAIR, -1.7, SF, -1.9, "ghế cắt tóc"], [HAIR, -1.7, SF, -5.7, "ghế cắt tóc"]]:
		desks.append({"shop": q[0], "at": _w(q[0], q[1], q[2], q[3]), "name": q[4]})


# ---------- cửa hàng quần áo ----------

func _boutique() -> void:
	_cafe_at(CLOTH)
	var white := Color("f0f0ee")
	const W := 2.18
	_paving(-W, W, 0.0, float(cafes.shops[CLOTH].front), Color("b5a79a"), Color("c2beb4"))
	_shell(-W, W, 12.6, CF, 4.5, 9.0, 13.2, [[-1.86, 1.86, CF, 3.0]], white, Color("2c2d30"), "marble", Color("d9d6cd"))
	_steps(-1.9, 1.9, CF, 1, Color("9a968d"))
	# cửa cuốn kéo lên, ray hai bên
	_tube(Vector3(-1.86, 2.88, -0.20), Vector3(1.86, 2.88, -0.20), 0.15, 0.15, Color("8d9396"), "steel", 12)
	for x: float in [-1.86, 1.80]:
		_box3("steel", Vector3(x, CF, -0.14), Vector3(x + 0.06, 2.9, -0.04), Color("a9afb2"))
	# biển xám: tên trắng viền đỏ, dòng chữ viết tay hồng, dải địa chỉ đen
	_signbox(-2.1, 2.1, 3.02, 4.55, 0.10, 0.16, Color("8b9298"), Color("4a4e52"))
	_face_q("trim", -2.07, 2.07, 3.05, 3.30, 0.268, Color("17181b"))
	for q: Array in [[0.016, -0.014, 0.27, Color("b3202e")], [0.0, 0.0, 0.29, Color("ffffff")]]:
		_say("Souvenirs Cát Bà", q[0], 4.18 + float(q[1]), q[2], 0.50, 3.9, q[3], 150.0, 9)
	_say("Cửa Hàng Quần Áo", 0.0, 3.62, 0.28, 0.44, 3.5, Color("f7c9cf"), 120.0, 5, true)
	_say("164 TDP 17 T.T CÁT BÀ", -0.55, 3.175, 0.29, 0.14, 2.6, Color.WHITE, 45.0, 4)
	_sign_lamps(-1.9, 1.9, 4.5, 0.1, 3)
	# tầng hai: mảng kính sẫm, hai cánh sổ trắng mở hất hai bên
	_on(Vector3(0, 4.5, 0), 0.0, func() -> void:
		_elev(-W, W, 0.0, 1, 2.35, [[0.0, 3.5, 1.65, 0.35]], {"wall": white, "frame": Color("1f2226"), "cols": 3, "transom": 1.0, "lit": 0.35})
		for x: float in [-1.42, 1.42]:
			_quad("trim", Vector3(x - 0.30, 1.95, 0.02), Vector3(x + 0.30, 1.95, 0.02), Vector3(x + 0.30, 1.15, 0.42), Vector3(x - 0.30, 1.15, 0.42), Vector3(0, 0.44, 0.9), Color("e9ecec"))
			_quad("glass", Vector3(x - 0.24, 1.90, 0.05), Vector3(x + 0.24, 1.90, 0.05), Vector3(x + 0.24, 1.22, 0.395), Vector3(x - 0.24, 1.22, 0.395), Vector3(0, 0.44, 0.9), Color("b9c9cc"))
			_quad("trim", Vector3(x - 0.30, 1.95, 0.0), Vector3(x + 0.30, 1.95, 0.0), Vector3(x + 0.30, 1.15, 0.40), Vector3(x - 0.30, 1.15, 0.40), Vector3(0, -0.44, -0.9), Color("dfe3e3")))
	# tầng ba: ban công lan can trắng, mái hiên bạt sọc xanh; tầng bốn: cửa sổ lớn
	_on(Vector3(0, 6.85, 0), 0.0, func() -> void:
		_elev(-W, W, 0.0, 1, 3.1, [[-0.75, 1.35, 1.5, 0.85], [1.05, 0.95, 2.3, 0.08]], {"wall": white, "frame": Color("f4f4f2"), "glass": Color("9fb4bd"), "cols": 2, "lit": 0.4, "ledge": Color("e3e2dd")}))
	_balcony(-2.12, 2.12, 6.92, 0.75, "iron", Color("e6e5e0"), Color("f1f2f1"))
	for k in 14:
		var a := -1.5 + 0.21 * k
		_quad("plain", Vector3(a, 9.72, 0.02), Vector3(a + 0.21, 9.72, 0.02), Vector3(a + 0.21, 9.40, 0.72), Vector3(a, 9.40, 0.72), Vector3(0, 0.9, 0.43), Color("2f8f6b") if k % 2 else Color("eef0ea"))
		_quad("plain", Vector3(a, 9.40, 0.72), Vector3(a + 0.21, 9.40, 0.72), Vector3(a + 0.21, 9.24, 0.73), Vector3(a, 9.24, 0.73), Vector3.BACK, Color("2f8f6b") if k % 2 else Color("eef0ea"))
	_box3("wall", Vector3(-W, 9.95, 0.0), Vector3(W, 10.10, 0.14), Color("e3e2dd"))
	_on(Vector3(0, 10.0, 0), 0.0, func() -> void:
		_elev(-W, W, 0.0, 1, 3.2, [[0.0, 1.9, 1.7, 0.85]], {"wall": white, "frame": Color("f4f4f2"), "cols": 3, "lit": 0.4, "ledge": Color("e3e2dd")}))
	_solid(Vector3(-W, 4.5, 0), Vector3(W, 4.5, 0), Vector3(W, 13.2, 0), Vector3(-W, 13.2, 0))
	_flat_top(-W, W, 12.6, 13.2, white)
	# dây bóng đèn trước cửa, chậu cây hai bên
	_string_lights(-1.8, 1.8, 2.98, 0.32, 11, 0.06)
	_cafe_pot(Vector3(2.0, _low(2.0, 1.75), 1.75), 0.24, 0.36, Color("55585a"), 0.8)
	_cafe_pot(Vector3(-2.0, _low(-2.0, 0.42), 0.42), 0.17, 0.30, Color("8f3527"), 0.5)
	_light(Vector3(0.0, 2.7, 1.2), 7.0, Color("fff2dc"))


## Áo treo: vai xuôi, tay ngắn hoặc dài, dày 4 cm. Gốc ở móc treo, mặt trước +z.
func _garment(p: Vector3, yaw: float, col: Color, long_ := false, l := 0.68) -> void:
	_on(p, yaw, func() -> void:
		var s := 0.46 if long_ else 0.20
		var body := PackedVector2Array([Vector2(-0.07, -0.07), Vector2(0.07, -0.07), Vector2(0.21, -0.12), Vector2(0.23, -l), Vector2(-0.23, -l), Vector2(-0.21, -0.12)])
		for f in 2:
			_on(Vector3.ZERO, PI * f, func() -> void:
				_poly("plain", body, Vector2.ZERO, 1.0, 0.022, col)
				for e: float in [-1.0, 1.0]:
					var arm := PackedVector2Array([Vector2(e * 0.19, -0.11), Vector2(e * 0.235, -0.15), Vector2(e * (0.29 if long_ else 0.33), -0.15 - s), Vector2(e * 0.205, -0.17 - s)])
					_poly("plain", arm, Vector2.ZERO, 1.0, 0.016, col.darkened(0.08))
				_poly("plain", PackedVector2Array([Vector2(-0.07, -0.068), Vector2(0.07, -0.068), Vector2(0.0, -0.13)]), Vector2.ZERO, 1.0, 0.0235, col.darkened(0.45)))
		_strut(Vector3(0, -0.07, 0), Vector3(0, 0.0, 0), 0.008, Color("c9ccca")))


## Hàng áo treo sát nhau trên sào, nhìn thấy cạnh: sào từ z0 tới z1 tại x, mặt áo vuông góc với sào.
func _rail(x: float, z0: float, z1: float, y: float, l: float, set_: int) -> void:
	_tube(Vector3(x, y, z0), Vector3(x, y, z1), 0.014, 0.014, Color("cfd3d5"), "steel", 8)
	var n := int(absf(z1 - z0) / 0.085)
	for k in n:
		var c: Color = HUES[(k / 3 + set_ * 3) % HUES.size()]
		_garment(Vector3(x, y, lerpf(z0, z1, (k + 0.5) / n)), _rng.randf_range(-0.10, 0.10), c.lightened(_rng.randf() * 0.06), (k / 6 + set_) % 2 == 0, l * _rng.randf_range(0.94, 1.04))


## Ba lô treo tường, mặt +z.
func _pack(p: Vector3, col: Color, h := 0.42) -> void:
	var w := h * 0.66
	_box3("plain", p + Vector3(-w * 0.5, -h, 0.0), p + Vector3(w * 0.5, -h * 0.12, 0.14), col)
	_box3("plain", p + Vector3(-w * 0.38, -h * 0.12, 0.0), p + Vector3(w * 0.38, 0.0, 0.11), col)
	_box3("plain", p + Vector3(-w * 0.40, -h * 0.92, 0.14), p + Vector3(w * 0.40, -h * 0.50, 0.19), col.darkened(0.18))
	_box3("trim", p + Vector3(-w * 0.36, -h * 0.51, 0.186), p + Vector3(w * 0.36, -h * 0.485, 0.196), Color("1a1b1d"))
	_box3("trim", p + Vector3(-0.03, -h * 0.30, 0.14), p + Vector3(0.03, -h * 0.22, 0.146), Color("f0efe9"))
	_strut(p + Vector3(-0.04, 0.0, 0.05), p + Vector3(0.04, 0.05, 0.05), 0.016, col.darkened(0.3))


## Đôi giày mũi +z.
func _shoes(p: Vector3, col: Color, sole := Color("eeece6")) -> void:
	for x: float in [-0.055, 0.055]:
		_box3("trim", p + Vector3(x - 0.042, 0.0, -0.13), p + Vector3(x + 0.042, 0.025, 0.13), sole)
		_box3("plain", p + Vector3(x - 0.038, 0.025, -0.125), p + Vector3(x + 0.038, 0.10, -0.01), col)
		_quad("plain", p + Vector3(x - 0.038, 0.10, -0.01), p + Vector3(x + 0.038, 0.10, -0.01), p + Vector3(x + 0.036, 0.03, 0.125), p + Vector3(x - 0.036, 0.03, 0.125), Vector3(0, 0.88, 0.46), col.darkened(0.06))
		for e: float in [-1.0, 1.0]:
			_tri("plain", p + Vector3(x + e * 0.037, 0.10, -0.01), p + Vector3(x + e * 0.037, 0.025, -0.01), p + Vector3(x + e * 0.036, 0.028, 0.125), Vector3(e, 0, 0), col.darkened(0.12))


## Chồng áo gấp.
func _folded(p: Vector3, n: int, set_: int) -> void:
	for k in n:
		var c: Color = HUES[(k * 2 + set_) % HUES.size()]
		_box3("plain", p + Vector3(-0.15, 0.035 * k, -0.13), p + Vector3(0.15, 0.035 * k + 0.031, 0.13), c.lightened(0.05 * (k % 2)))


func _boutique_in() -> void:
	_cafe_at(CLOTH)
	const R := -9.0
	const X := 2.02
	_face_q("wall", -X, X, CF, 4.38, R + 0.012, Color("3a3b3f"))
	# vách trái: khung lưới cam treo ba lô, rồi áo phông treo hai tầng (ảnh khách chụp trong tiệm)
	_on(Vector3(-X, 0, 0), PI * 0.5, func() -> void: # khung con: x = -z của nhà, z ra giữa phòng
		_face_q("trim", 0.35, 5.6, CF + 0.3, 3.2, 0.012, Color("c8622b"))
		for k in 13:
			_box3("bars", Vector3(0.4 + 0.43 * k, CF + 0.3, 0.012), Vector3(0.42 + 0.43 * k, 3.2, 0.03), Color("9a9da0"))
		var hues := [Color("2f8f8a"), Color("8a8f4a"), Color("6a6f73"), Color("26303f"), Color("e0b02a"), Color("23262b"), Color("d9d9d4"), Color("4a5a3a"), Color("35506e"), Color("5a5d62"), Color("1c1d20"), Color("7a4a8c")]
		for r in 3:
			for k in 6:
				_pack(Vector3(0.62 + 0.42 * k, 3.05 - 0.66 * r, 0.03), hues[(k * 5 + r * 4) % hues.size()], 0.50)
		for r in 2:
			for k in 5:
				_garment(Vector3(3.3 + 0.5 * k, 3.1 - 1.1 * r, 0.09), 0.0, [Color("b9d0e3"), Color("eab9a8"), Color("1d2b52"), Color("f2f1ed"), Color("e9dcc2"), Color("2b2d31"), Color("6f9bc4"), Color("d9d6cc")][(k * 3 + r) % 8], r == 1, 0.72))
	_hit3(Vector3(-X, CF, -3.1), Vector3(-1.72, 3.2, -0.3))
	# vách phải: áo khoác treo dày hai tầng trên sào
	_rail(1.74, -0.55, -5.2, 3.0, 0.80, 0)
	_rail(1.74, -0.55, -5.2, 1.85, 0.80, 1)
	for z: float in [-0.5, -2.85, -5.25]:
		_strut(Vector3(X, 3.0, z), Vector3(1.70, 3.0, z), 0.03, Color("cfd3d5"))
		_strut(Vector3(X, 1.85, z), Vector3(1.70, 1.85, z), 0.03, Color("cfd3d5"))
	_hit3(Vector3(1.50, CF, -5.2), Vector3(X, 3.0, -0.5))
	# bàn giữa: giá kính râm quay, dép, khăn, vòng; túi vải treo trước bàn
	_box3("wood", Vector3(-0.95, CF + 0.70, -3.6), Vector3(-0.15, CF + 0.75, -1.3), Color("b98d5a"))
	for x: float in [-0.9, -0.2]:
		for z: float in [-3.54, -1.36]:
			_strut(Vector3(x, CF, z), Vector3(x, CF + 0.70, z), 0.05, Color("7a5a3a"))
	_hit3(Vector3(-0.95, CF, -3.6), Vector3(-0.15, CF + 0.76, -1.3))
	for k in 2: # túi vải in chữ
		var x := -0.75 + 0.40 * k
		_box3("plain", Vector3(x - 0.17, CF + 0.18, -1.29), Vector3(x + 0.17, CF + 0.58, -1.25), Color("efe8d8"))
		_strut(Vector3(x - 0.08, CF + 0.58, -1.27), Vector3(x, CF + 0.72, -1.27), 0.014, Color("e0d6c0"))
		_strut(Vector3(x + 0.08, CF + 0.58, -1.27), Vector3(x, CF + 0.72, -1.27), 0.014, Color("e0d6c0"))
		_say("Cát Bà", x, CF + 0.42, -1.235, 0.10, 0.28, [Color("2f6f73"), Color("b3261e")][k], 14.0, 3, true)
	for k in 2:
		_glasses_stand(Vector3(-0.36 - 0.36 * k, CF + 0.75, -1.55))
	for k in 4:
		_folded(Vector3(-0.36 - 0.38 * (k % 2), CF + 0.75, -2.15 - 0.36 * (k / 2)), 5 - k % 3, k * 3)
	for k in 6:
		_shoes(Vector3(-0.80 + 0.26 * (k % 3), CF + 0.75, -3.0 - 0.32 * (k / 3)), [Color("2b63b8"), Color("e2673a"), Color("1c1d20"), Color("6b4a2f"), Color("d17a9a"), Color("2f8f57")][k])
	# quầy trong cùng bên trái, kệ giày sau quầy
	_cafe_counter(-1.98, -0.45, -6.75, -6.15, CF, 1.0, Color("5a4030"), Color("d9d4c8"))
	_say("THANH TOÁN", -1.2, CF + 0.55, -6.13, 0.14, 1.3, GOLD, 20.0, 5)
	_monitor(-1.65, CF + 1.0, -6.45, 1.0)
	_folded(Vector3(-0.8, CF + 1.0, -6.45), 3, 4)
	_box3("trim", Vector3(-1.12, CF + 1.0, -6.30), Vector3(-0.98, CF + 1.20, -6.28), Color("f4f6f6")) # bảng mã chuyển khoản
	_face_q("trim", -1.10, -1.0, CF + 1.05, CF + 1.15, -6.275, Color("23408c"))
	for t in 5:
		_box3("wood", Vector3(-1.98, CF + 0.42 + 0.42 * t, R + 0.02), Vector3(0.15, CF + 0.45 + 0.42 * t, R + 0.32), Color("a9825a"))
		for k in 7:
			_shoes(Vector3(-1.80 + 0.29 * k, CF + 0.45 + 0.42 * t, R + 0.18), [Color("f0efeb"), Color("1c1d20"), Color("6b4a2f"), Color("b3261e"), Color("35506e"), Color("a88f68"), Color("6d7076")][(k * 2 + t * 3) % 7], Color("e9e6de") if (k + t) % 3 else Color("2b2623"))
	_hit3(Vector3(-1.98, CF, R), Vector3(0.15, CF + 2.3, R + 0.34))
	# phòng thử đồ góc phải: vách, sào, rèm kéo dở; gương đứng ngay cạnh
	_box3("wall", Vector3(0.45, CF, R), Vector3(0.52, CF + 2.35, -7.45), Color("e9e2d2"))
	_hit3(Vector3(0.45, CF, R), Vector3(0.52, CF + 2.35, -7.45))
	_tube(Vector3(0.45, CF + 2.28, -7.45), Vector3(X, CF + 2.28, -7.45), 0.016, 0.016, Color("c9ccca"), "steel", 8)
	for k in 14:
		var a := 1.22 + 0.057 * k
		var off := 0.045 * (1.0 if k % 2 else -1.0)
		for f: float in [1.0, -1.0]:
			_quad("plain", Vector3(a, CF + 0.12, -7.45 + off), Vector3(a + 0.057, CF + 0.12, -7.45 - off), Vector3(a + 0.057, CF + 2.26, -7.45 - off), Vector3(a, CF + 2.26, -7.45 + off), Vector3(0.0, 0, f), Color("a5483c").darkened(0.12 * (k % 2)))
	_hit3(Vector3(1.2, CF, -7.5), Vector3(X, CF + 2.2, -7.4))
	_box3("wood", Vector3(1.35, CF, R + 0.1), Vector3(1.85, CF + 0.45, R + 0.5), Color("8a5f3a"))
	_sign(1.24, CF + 2.55, -7.44, 1.3, 0.24, "PHÒNG THỬ ĐỒ", Color("2c2d30"), GOLD, 25.0)
	_on(Vector3(X, 0, -6.35), -PI * 0.5, func() -> void: # gương lớn viền vàng, đèn hai bên
		_box3("trim", Vector3(-0.50, CF + 0.20, 0.0), Vector3(0.50, CF + 2.20, 0.04), GOLD)
		_face_q("glass", -0.44, 0.44, CF + 0.26, CF + 2.14, 0.045, Color("b7c6cb"))
		for e: float in [-1.0, 1.0]:
			_box3("bulb", Vector3(e * 0.56 - 0.02, CF + 0.4, 0.0), Vector3(e * 0.56 + 0.02, CF + 2.0, 0.03), Color("fff3dc")))
	# mũ, nón trên cao vách trong; quạt, đèn rọi
	for k in 5:
		_turned("plain", Vector3(-1.7 + 0.42 * k, CF + 2.62, R + 0.20), [[0.17, 0.0], [0.16, 0.012], [0.09, 0.02], [0.085, 0.10], [0.0, 0.12]], 12, [Color("e8dcc0"), Color("1d2b52"), Color("b9a583"), Color("2f6b45"), Color("e8dcc0")][k])
	_box3("wood", Vector3(-1.95, CF + 2.58, R + 0.02), Vector3(0.2, CF + 2.61, R + 0.36), Color("a9825a"))
	for z: float in [-1.4, -3.0, -4.6, -6.2, -7.9]:
		for x: float in [-1.0, 1.0]:
			_strut(Vector3(x, 4.38, z), Vector3(x, 4.18, z), 0.05, Color("1c1d20"))
			_turned("bulb", Vector3(x, 4.08, z), [[0.0, 0.0], [0.05, 0.03], [0.06, 0.08], [0.03, 0.12]], 8, Color("fff0d2"))
	_light(Vector3(0.3, 3.4, -2.4), 7.0, Color("fff1da"))
	_light(Vector3(0.0, 3.4, -6.4), 7.0, Color("fff1da"))
	_fan(0.2, 4.36, -4.2, 0.6)


## Giá kính râm đứng trên bàn, bốn mặt.
func _glasses_stand(p: Vector3) -> void:
	_box3("trim", p + Vector3(-0.13, 0, -0.13), p + Vector3(0.13, 0.02, 0.13), Color("1c1d20"))
	_tube(p, p + Vector3(0, 0.62, 0), 0.02, 0.02, Color("cfd3d5"), "steel", 8)
	for f in 4:
		_on(p, PI * 0.5 * f, func() -> void:
			_face_q("trim", -0.11, 0.11, 0.06, 0.60, 0.085, Color("eceeee"))
			for r in 5:
				var c: Color = [Color("16171a"), Color("4a2a1a"), Color("1d2b52"), Color("5a2a35"), Color("2a3a2a")][(r + f) % 5]
				for e: float in [-1.0, 1.0]:
					_box3("glass", Vector3(e * 0.045 - 0.033, 0.10 + 0.10 * r, 0.09), Vector3(e * 0.045 + 0.033, 0.145 + 0.10 * r, 0.10), c)
				_box3("trim", Vector3(-0.015, 0.128 + 0.10 * r, 0.09), Vector3(0.015, 0.138 + 0.10 * r, 0.10), GOLD))


# ---------- tiệm tóc ----------

func _salon() -> void:
	_cafe_at(HAIR)
	const W := 3.2
	var cream := Color("efe9dd")
	var dark := Color("24252a")
	_paving(-W, W, 0.0, float(cafes.shops[HAIR].front), Color("a89a8e"), Color("bdb9af"))
	_shell(-W, W, 11.0, SF, 3.9, 9.2, 10.5, [[-2.75, 2.75, SF, 2.85]], cream, Color("f3f2ee"), "tile", Color("b98a5a"))
	_steps(-1.2, 1.2, SF, 1, Color("8f8a80"))
	# mặt kính khung đen: hai vách cố định, cửa hai cánh giữa mở một nửa
	for q: Array in [[-2.75, -1.1], [1.1, 2.75]]:
		_face_q("clear", q[0], q[1], SF + 0.35, 2.85, -0.07, Color.WHITE)
		_box3("trim", Vector3(q[0], SF, -0.10), Vector3(q[1], SF + 0.35, -0.03), dark)
		_hit3(Vector3(q[0], SF, -0.10), Vector3(q[1], 2.85, -0.03))
	for x: float in [-2.75, -1.14, 1.10, 2.71]:
		_box3("trim", Vector3(x, SF, -0.11), Vector3(x + 0.04, 2.85, -0.02), dark)
	_box3("trim", Vector3(-2.75, 2.42, -0.11), Vector3(2.75, 2.48, -0.02), dark)
	_box3("trim", Vector3(-2.75, 2.79, -0.11), Vector3(2.75, 2.85, -0.02), dark)
	_face_q("clear", -1.1, 1.1, 2.48, 2.79, -0.07, Color.WHITE)
	_leaf(Vector3(-1.10, SF, -0.07), PI * 0.5, 1.02, 2.24, dark)
	_leaf(Vector3(1.10, SF, -0.07), PI * 0.5, 1.02, 2.24, dark)
	for q: Array in [["CẮT - UỐN - NHUỘM", -1.92], ["NAM - NỮ", 1.92]]: # chữ dán kính
		_say(q[0], q[1], 1.75, -0.055, 0.17, 1.4, Color("f6e7c4"), 40.0, 5)
	_scissors(Vector3(-1.92, 1.32, -0.05), 0.42, Color("f6e7c4"))
	_scissors(Vector3(1.92, 1.32, -0.05), 0.42, Color("f6e7c4"))
	# biển đen viền vàng
	_signbox(-3.05, 3.05, 3.02, 4.42, 0.08, 0.14, Color("1b1c20"), GOLD)
	_say("Minh Thu", -1.55, 3.86, 0.25, 0.66, 2.6, GOLD, 150.0, 6, true)
	_say("SALON HAIR", 1.35, 4.02, 0.25, 0.36, 2.7, Color("f7f3ea"), 130.0, 8)
	_say("& BARBER SHOP", 1.35, 3.62, 0.25, 0.28, 2.7, Color("f7f3ea"), 110.0, 6)
	_say("119 ĐƯỜNG 1/4 - CÁT BÀ", 0.0, 3.20, 0.25, 0.15, 3.4, GOLD, 50.0, 4)
	_sign_lamps(-2.8, 2.8, 4.38, 0.08, 4)
	# cột xoay ba màu bên phải cửa: hộp đen, chụp kim loại (thân xoay dựng ở _pole_light)
	_box3("trim", Vector3(2.86, 1.45, 0.0), Vector3(3.10, 2.65, 0.05), dark)
	for y: float in [1.50, 2.50]:
		_turned("steel", Vector3(2.98, y, 0.18), [[0.0, 0.0], [0.105, 0.02], [0.105, 0.08], [0.0, 0.10]], 14, Color("cfd3d5"))
		_strut(Vector3(2.98, y + 0.05, 0.0), Vector3(2.98, y + 0.05, 0.14), 0.04, Color("8d9396"))
	# hai tầng trên
	for f in 2:
		_on(Vector3(0, 4.45 + 3.0 * f, 0), 0.0, func() -> void:
			_elev(-W, W, 0.0, 1, 3.0, [[-1.6, 1.5, 1.55, 0.85], [0.35, 0.95, 2.2, 0.1], [1.95, 1.2, 1.55, 0.85]], {"wall": cream, "frame": Color("4a3a30"), "cols": 2, "ledge": Color("d9d1c0"), "lit": 0.5}))
		_balcony(-3.1, 3.1, 4.50 + 3.0 * f, 0.72, "iron", Color("ddd6c8"), Color("2b2d31"))
	_holed("wall", -W, W, 3.9, 4.45, 0.0, 1.0, [], cream)
	_solid(Vector3(-W, 4.45, 0), Vector3(W, 4.45, 0), Vector3(W, 10.5, 0), Vector3(-W, 10.5, 0))
	_flat_top(-W, W, 11.0, 10.45, cream)
	_cafe_pot(Vector3(2.75, _low(2.75, 0.5), 0.5), 0.22, 0.42, Color("3a3b3f"), 0.75)
	_cafe_pot(Vector3(-2.85, _low(-2.85, 0.45), 0.45), 0.19, 0.36, Color("3a3b3f"), 0.6)
	_on(Vector3(1.85, _low(1.85, 1.35), 1.35), -0.15, func() -> void: # bảng chữ A
		_box3("trim", Vector3(-0.30, 0.02, -0.03), Vector3(0.30, 1.05, 0.02), Color("7a4a2a"))
		_face_q("trim", -0.26, 0.26, 0.08, 1.0, 0.024, Color("1f2a26"))
		for i in 5:
			_say(["BẢNG GIÁ", "Cắt tóc  120.000", "Cạo râu  50.000", "Nhuộm  300.000", "Nhuộm ngọn  200.000"][i], 0, 0.90 - 0.18 * i, 0.034, 0.10 if i else 0.13, 0.48, GOLD if i == 0 else Color("f3f1ea"), 22.0, 3)
		_strut(Vector3(-0.27, 0.95, -0.03), Vector3(-0.27, 0.02, -0.34), 0.035, Color("7a4a2a"))
		_strut(Vector3(0.27, 0.95, -0.03), Vector3(0.27, 0.02, -0.34), 0.035, Color("7a4a2a"))
		_hit3(Vector3(-0.30, 0, -0.34), Vector3(0.30, 1.05, 0.03)))
	_light(Vector3(0.0, 2.6, 1.4), 8.0, Color("fff0d8"))


## Cây kéo dẹt, mặt +z.
func _scissors(c: Vector3, s: float, col: Color) -> void:
	for e: float in [-1.0, 1.0]:
		var tip := c + Vector3(e * 0.16, 0.5, 0) * s
		var low := c + Vector3(-e * 0.13, -0.24, 0) * s
		var o := Vector3(0.035, 0.012 * e, 0) * s
		_quad("trim", low - o, low + o, tip + o * 0.3, tip - o * 0.3, Vector3.BACK, col)
		for k in 12:
			var a := TAU * k / 12.0
			var b := TAU * (k + 1) / 12.0
			var m := c + Vector3(-e * 0.17, -0.36, 0) * s
			var u := Vector3(cos(a), sin(a), 0) * s
			var v := Vector3(cos(b), sin(b), 0) * s
			_quad("trim", m + u * 0.085, m + v * 0.085, m + v * 0.13, m + u * 0.13, Vector3.BACK, col)


## Ghế cắt tóc bọc da đen, chân đế inox; người ngồi quay về +z.
func _chair(p: Vector3, yaw: float, col := Color("1d1e21")) -> void:
	_on(p, yaw, func() -> void:
		_turned("steel", Vector3.ZERO, [[0.0, 0.0], [0.31, 0.0], [0.30, 0.035], [0.07, 0.06], [0.05, 0.10], [0.05, 0.38], [0.12, 0.42]], 18, Color("c6cbce"))
		_box3("plain", Vector3(-0.27, 0.42, -0.25), Vector3(0.27, 0.56, 0.27), col)
		_box3("steel", Vector3(-0.28, 0.40, -0.26), Vector3(0.28, 0.43, 0.28), Color("b9bec1"))
		var back := PackedVector2Array([Vector2(-0.26, 0.0), Vector2(0.26, 0.0), Vector2(0.27, 0.40), Vector2(0.21, 0.54), Vector2(-0.21, 0.54), Vector2(-0.27, 0.40)])
		for f: float in [0.0, PI]:
			_on(Vector3(0, 0.54, -0.27), f, func() -> void: _poly("plain", back, Vector2.ZERO, 1.0, 0.055, col.lightened(0.03)))
		for i in back.size():
			var a := back[i]
			var b := back[(i + 1) % back.size()]
			var o := -(b - a).orthogonal().normalized()
			_quad("plain", Vector3(a.x, 0.54 + a.y, -0.325), Vector3(b.x, 0.54 + b.y, -0.325), Vector3(b.x, 0.54 + b.y, -0.215), Vector3(a.x, 0.54 + a.y, -0.215), Vector3(o.x, o.y, 0) * signf(o.dot((a + b) * 0.5 - Vector2(0, 0.27))), col.darkened(0.1))
		for e: float in [-1.0, 1.0]:
			_box3("plain", Vector3(e * 0.31 - 0.04, 0.72, -0.24), Vector3(e * 0.31 + 0.04, 0.78, 0.20), col)
			_strut(Vector3(e * 0.31, 0.44, -0.10), Vector3(e * 0.31, 0.73, -0.10), 0.035, Color("b9bec1"))
			_strut(Vector3(e * 0.31, 0.44, 0.12), Vector3(e * 0.31, 0.73, 0.12), 0.035, Color("b9bec1"))
		_box3("steel", Vector3(-0.20, 0.16, 0.34), Vector3(0.20, 0.19, 0.46), Color("b9bec1"))
		_strut(Vector3(0, 0.36, 0.20), Vector3(0, 0.18, 0.38), 0.05, Color("b9bec1"))
		_hit3(Vector3(-0.30, 0, -0.32), Vector3(0.30, 1.05, 0.30)))


## Chai dầu gội, sáp trên kệ.
func _bottles(x0: float, x1: float, y: float, z: float, n: int, set_: int) -> void:
	for k in n:
		var c: Color = [Color("b8862f"), Color("6a3a24"), Color("e9e4d6"), Color("23262b"), Color("2f8f9a"), Color("c9a05a"), Color("8a2f3a")][(k + set_) % 7]
		var h := 0.15 + 0.05 * ((k + set_) % 3)
		_turned("trim", Vector3(lerpf(x0, x1, (k + 0.5) / n), y, z), [[0.032, 0.0], [0.032, h * 0.8], [0.014, h * 0.9], [0.014, h], [0.0, h]], 8, c)


func _salon_in() -> void:
	_cafe_at(HAIR)
	const R := -9.2
	const X := 3.04
	# gạch hoa nâu vàng như ảnh nền tiệm
	for i in 11:
		for j in 16:
			var c := Vector3(-2.75 + 0.55 * i, SF + 0.004, -0.45 - 0.55 * j)
			_disc_flat(c, 0.20, Color("a4703f"))
			_disc_flat(c + Vector3(0, 0.002, 0), 0.10, Color("d9b98a"))
	# vách trái: ba gương đầu tròn viền gỗ, tủ gỗ dưới gương, giữa là kệ dầu gội cao
	_on(Vector3(-X, 0, 0), PI * 0.5, func() -> void:
		for q in 3:
			var x := 1.9 + 1.9 * q
			var ring := PackedVector2Array([Vector2(-0.38, 0.0), Vector2(0.38, 0.0)])
			for k in 13:
				ring.append(Vector2(cos(PI * k / 12.0) * 0.38, 1.05 + sin(PI * k / 12.0) * 0.24))
			_poly("trim", ring, Vector2(x, SF + 0.92), 1.0, 0.015, GOLD)
			for k in ring.size():
				ring[k] = ring[k] * Vector2(0.93, 0.965) + Vector2(0, 0.025)
			_poly("glass", ring, Vector2(x, SF + 0.92), 1.0, 0.022, Color("b7c6cb"))
			for k in 12: # dải đèn quanh vòm gương
				var a := PI * k / 12.0
				var b := PI * (k + 1) / 12.0
				_strut(Vector3(x + cos(a) * 0.42, SF + 1.97 + sin(a) * 0.28, 0.03), Vector3(x + cos(b) * 0.42, SF + 1.97 + sin(b) * 0.28, 0.03), 0.02, Color("fff0d2"))
			_box3("wood", Vector3(x - 0.52, SF + 0.62, 0.0), Vector3(x + 0.52, SF + 0.84, 0.34), Color("b48a5c"))
			_box3("trim", Vector3(x - 0.54, SF + 0.84, 0.0), Vector3(x + 0.54, SF + 0.87, 0.36), Color("f1efe9"))
			_box3("trim", Vector3(x - 0.06, SF + 0.72, 0.34), Vector3(x + 0.06, SF + 0.74, 0.355), Color("2b2d31"))
			_bottles(x - 0.48, x - 0.22, SF + 0.87, 0.12, 3, q * 2)
			_turned("trim", Vector3(x + 0.40, SF + 0.87, 0.14), [[0.045, 0.0], [0.05, 0.11], [0.0, 0.11]], 10, Color("dfe3e3")) # ống lược, kéo
			for k in 4:
				_strut(Vector3(x + 0.38 + 0.013 * k, SF + 0.95, 0.14), Vector3(x + 0.36 + 0.028 * k, SF + 1.10, 0.13 + 0.01 * k), 0.012, [Color("1c1d20"), Color("c9ccca"), Color("b3261e"), Color("1c1d20")][k])
			_strut(Vector3(x + 0.18, SF + 0.90, 0.16), Vector3(x + 0.18, SF + 0.90, 0.30), 0.07, Color("23262b")) # máy sấy
			_strut(Vector3(x + 0.18, SF + 0.90, 0.18), Vector3(x + 0.27, SF + 0.885, 0.18), 0.035, Color("23262b"))
			_hit3(Vector3(x - 0.52, SF, 0.0), Vector3(x + 0.52, SF + 0.88, 0.34))
		for q in 2:
			var x := 2.85 + 1.9 * q
			for e: float in [-0.29, 0.27]:
				_box3("wood", Vector3(x + e, SF, 0.0), Vector3(x + e + 0.02, SF + 2.0, 0.22), Color("b48a5c"))
			for t in 6:
				_box3("wood", Vector3(x - 0.28, SF + 0.06 + 0.385 * t, 0.0), Vector3(x + 0.28, SF + 0.08 + 0.385 * t, 0.22), Color("c39a6c"))
				if t < 5:
					_bottles(x - 0.25, x + 0.25, SF + 0.08 + 0.385 * t, 0.11, 5, t * 3 + q)
			_box3("trim", Vector3(x - 0.26, SF + 2.02, 0.02), Vector3(x + 0.26, SF + 2.62, 0.05), Color("f4f4f2")) # bảng mẫu màu nhuộm
			for i in 6:
				for j in 6:
					_disc(x - 0.20 + 0.08 * i, SF + 2.54 - 0.088 * j, 0.054, 0.030, Color(CharLook.HAIRS[(i + j * 3) % CharLook.HAIRS.size()]), "trim", 8)
			_hit3(Vector3(x - 0.29, SF, 0.0), Vector3(x + 0.29, SF + 2.0, 0.22)))
	for q in 3:
		_chair(Vector3(-1.95, SF, -1.9 - 1.9 * q), -PI * 0.5)
	# bên phải: quầy cạnh cửa, ghế băng chờ, tranh tóc, đồng hồ, quạt
	_cafe_counter(2.05, 2.98, -2.4, -1.05, SF, 1.02, Color("2c2d31"), Color("e6e1d6"))
	_on(Vector3(2.05, 0, -1.72), -PI * 0.5, func() -> void: _say("Minh Thu", 0, SF + 0.58, 0.02, 0.26, 1.1, GOLD, 22.0, 4, true))
	_on(Vector3(2.6, SF + 1.02, -1.45), PI * 0.5, func() -> void: _monitor(0, 0, 0, 1.0))
	_bottles(2.2, 2.8, SF + 1.02, -2.2, 5, 2)
	_box3("plain", Vector3(2.45, SF + 0.40, -4.75), Vector3(2.98, SF + 0.50, -3.05), Color("1f2024"))
	for z: float in [-4.6, -3.2]:
		for x: float in [2.52, 2.92]:
			_strut(Vector3(x, SF, z), Vector3(x, SF + 0.40, z), 0.035, Color("2b2d31"))
	_hit3(Vector3(2.45, SF, -4.75), Vector3(2.98, SF + 0.50, -3.05))
	_on(Vector3(X, 0, 0), -PI * 0.5, func() -> void: # khung con: x = z của nhà
		for k in 3: # tranh mẫu tóc: hình đầu người nhìn nghiêng, vẽ bằng khối
			var x := -3.3 - 0.95 * k
			_box3("trim", Vector3(x - 0.38, SF + 1.35, 0.0), Vector3(x + 0.38, SF + 2.35, 0.03), Color("1c1d20"))
			_face_q("trim", x - 0.35, x + 0.35, SF + 1.38, SF + 2.32, 0.034, [Color("cfd6d6"), Color("e6d3c4"), Color("b9c4cf")][k])
			_poly("trim", PackedVector2Array([Vector2(-0.24, -0.42), Vector2(0.20, -0.42), Vector2(0.09, -0.24), Vector2(-0.12, -0.24)]), Vector2(x, SF + 1.82), 1.0, 0.038, [Color("23262b"), Color("8a3a44"), Color("e9e6de")][k])
			_disc(x - 0.01, SF + 1.80, 0.040, 0.15, Color("d8a883"), "trim", 18)
			_disc(x - 0.03, SF + 1.88, 0.044, 0.17, Color(CharLook.HAIRS[[1, 9, 7][k]]), "trim", 18)
			_disc(x + 0.03, SF + 1.78, 0.047, 0.115, Color("d8a883"), "trim", 18)
			if k > 0:
				_poly("trim", PackedVector2Array([Vector2(-0.20, 0.06), Vector2(-0.23, -0.30), Vector2(-0.10, -0.33), Vector2(-0.09, 0.0)]), Vector2(x, SF + 1.82), 1.0, 0.046, Color(CharLook.HAIRS[[1, 9, 7][k]]))
		_disc(-6.2, SF + 2.35, 0.02, 0.19, Color("23262b"), "trim", 24)
		_disc(-6.2, SF + 2.35, 0.024, 0.165, Color("f6f5f1"), "trim", 24)
		_strut(Vector3(-6.2, SF + 2.35, 0.03), Vector3(-6.12, SF + 2.41, 0.03), 0.012, Color("23262b"))
		_strut(Vector3(-6.2, SF + 2.35, 0.03), Vector3(-6.2, SF + 2.49, 0.03), 0.009, Color("23262b"))
		_wall_fan(Vector3(-5.55, SF + 2.45, 0.0), Color("d9dcdc")))
	# trong cùng: hai giường gội, kệ khăn, vách kính mờ
	for x: float in [-1.75, 0.15]:
		_box3("plain", Vector3(x - 0.32, SF + 0.30, -8.2), Vector3(x + 0.32, SF + 0.48, -6.95), Color("1f2024"))
		_quad("plain", Vector3(x - 0.32, SF + 0.48, -7.95), Vector3(x + 0.32, SF + 0.48, -7.95), Vector3(x + 0.32, SF + 0.78, -8.45), Vector3(x - 0.32, SF + 0.78, -8.45), Vector3(0, 0.86, 0.5), Color("26272b"))
		_box3("steel", Vector3(x - 0.28, SF, -8.1), Vector3(x + 0.28, SF + 0.30, -7.1), Color("9aa0a3"))
		_box3("trim", Vector3(x - 0.34, SF, -9.1), Vector3(x + 0.34, SF + 0.72, -8.46), Color("eef0f0"))
		_turned("trim", Vector3(x, SF + 0.72, -8.78), [[0.27, 0.0], [0.30, 0.16], [0.25, 0.16], [0.20, 0.04], [0.0, 0.03]], 18, Color("f6f7f7"))
		_strut(Vector3(x, SF + 0.8, -9.08), Vector3(x, SF + 1.10, -9.02), 0.03, Color("c9ccca"))
		_strut(Vector3(x, SF + 1.10, -9.02), Vector3(x, SF + 1.02, -8.86), 0.03, Color("c9ccca"))
		_hit3(Vector3(x - 0.34, SF, -9.1), Vector3(x + 0.34, SF + 0.85, -6.95))
	for t in 4:
		_box3("wood", Vector3(1.3, SF + 0.5 + 0.45 * t, R + 0.02), Vector3(2.9, SF + 0.53 + 0.45 * t, R + 0.36), Color("b48a5c"))
		for k in 5: # khăn cuộn
			var x := 1.45 + 0.31 * k
			_tube(Vector3(x, SF + 0.60 + 0.45 * t, R + 0.05), Vector3(x, SF + 0.60 + 0.45 * t, R + 0.33), 0.07, 0.07, [Color("f3f2ee"), Color("7f5a4a"), Color("d9d4c8")][(k + t) % 3], "plain", 10)
	_hit3(Vector3(1.3, SF, R), Vector3(2.9, SF + 2.0, R + 0.38))
	_say("GỘI ĐẦU DƯỠNG SINH", -0.8, SF + 2.35, R + 0.03, 0.22, 3.2, Color("8a6a3a"), 25.0, 5)
	_box3("trim", Vector3(-1.0, SF, -0.95), Vector3(1.0, SF + 0.012, -0.25), Color("8a2a2a")) # thảm chân
	_say("WELCOME", 0, SF + 2.95, R + 0.03, 0.16, 1.2, GOLD, 20.0, 4)
	for z: float in [-1.9, -4.6, -7.4]:
		_tube_lamp(-0.4, 3.76, z, 1.3, false, 7.5 if z < -7.0 or z > -2.0 else 0.0, Color("fff4e2"))
		_tube_lamp(1.8, 3.76, z, 1.3)


# ---------- vật dựng riêng ----------

func _dummies() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.8
	mat.metallic_specular = 0.3
	var body := StaticBody3D.new()
	add_child(body)
	for q: Array in [["nam_1", -1.62, 0.55, 0.25], ["nu_1", 1.66, 0.62, -0.2], ["nam_2", -0.62, -4.45, 0.15], ["nu_2", 0.25, -8.15, 0.0]]:
		var mesh: Mesh = load("res://characters/ma_no_canh/%s.res" % q[0])
		var n := MeshInstance3D.new()
		n.name = "MaNoCanh_" + str(q[0])
		n.mesh = mesh
		n.material_override = mat
		n.visibility_range_end = 55.0
		var inside: bool = q[2] < 0.0
		var at := _facing_t(CLOTH, q[1], q[2], q[3]) # mặt nhìn ra đường
		if inside:
			at.origin = _w(CLOTH, q[1], CF, q[2])
		at.origin.y += 0.05
		n.transform = at.orthonormalized()
		n.transform.origin.y -= float(mesh.get_meta("chan", 0.0))
		add_child(n)
		var foot := CylinderShape3D.new()
		foot.radius = 0.20
		foot.height = 1.7
		var c := CollisionShape3D.new()
		c.shape = foot
		c.position = at.origin + Vector3(0, 0.85, 0)
		body.add_child(c)
		var plate := CylinderMesh.new()
		plate.top_radius = 0.21
		plate.bottom_radius = 0.23
		plate.height = 0.05
		plate.radial_segments = 20
		plate.rings = 1
		var p := MeshInstance3D.new()
		p.mesh = plate
		p.material_override = _mats.steel
		p.position = at.origin - Vector3(0, 0.025, 0)
		p.visibility_range_end = 40.0
		add_child(p)


## Cột đèn ba màu quay trước tiệm tóc.
func _pole_light() -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial;
render_mode specular_schlick_ggx;
void fragment() {
	float k = fract(UV.x * 2.0 + UV.y * 3.0 - TIME * 0.35);
	vec3 c = k < 0.25 ? vec3(0.62, 0.02, 0.03) : (k < 0.5 || k >= 0.75) ? vec3(0.85) : vec3(0.02, 0.07, 0.42);
	ALBEDO = c;
	EMISSION = c * 0.35;
	ROUGHNESS = 0.15;
}"
	var m := ShaderMaterial.new()
	m.shader = sh
	var tube := CylinderMesh.new()
	tube.top_radius = 0.085
	tube.bottom_radius = 0.085
	tube.height = 0.94
	tube.radial_segments = 20
	tube.rings = 1
	var n := MeshInstance3D.new()
	n.name = "CotToc"
	n.mesh = tube
	n.material_override = m
	n.position = _w(HAIR, 2.98, 2.06, 0.18)
	n.visibility_range_end = 120.0
	add_child(n)


func _people() -> void:
	var stand := func(k: String, kind: String, x: float, y: float, z: float, a: float, shirt: Color, talk := false) -> void:
		var s: Dictionary = cafes.shops[k]
		var p := _w(k, x, y, z) if y > 0.0 else _on_ground(k, x, z)
		Crowd.add(kind, PackedVector3Array([p]), atan2(float(s.z[0]), -float(s.z[1])) + PI + a, talk, shirt)
	stand.call(CLOTH, "nu_tre", -1.2, CF, -7.2, 0.0, Color("5c8f6c"))
	stand.call(CLOTH, "nu_vay", 0.95, CF, -3.4, -PI * 0.5, Color("d8b04a"))
	stand.call(HAIR, "nu_tre", 2.62, SF, -2.75, PI * 0.5, Color("2b2d31"))
	stand.call(HAIR, "nam_tre", -1.15, SF, -3.95, PI * 0.5, Color("2b2d31"))
	stand.call(HAIR, "nam_so_mi", 2.0, SF, -5.4, PI * 0.6, Color("a9c0d2"), true)


## Lối đi thử (tests/check_catco.gd -- --part=style).
func _ways() -> void:
	var path := func(k: String, name_: String, pts: Array) -> void:
		var out := PackedVector3Array()
		for q: Array in pts:
			out.append(_w(k, q[0], q[2], q[1]) if q.size() > 2 else _on_ground(k, q[0], q[1]))
		walk_paths.append([name_, out])
	path.call(CLOTH, "Cửa hàng quần áo: phố -> cửa -> quầy", [[0.4, 3.4], [0.4, 0.9], [0.5, -0.4, CF], [0.5, -4.6, CF], [-0.9, -5.6, CF]])
	path.call(CLOTH, "Cửa hàng quần áo: tới gương thử đồ", [[0.5, -4.6, CF], [0.8, -6.3, CF], [0.86, -7.9, CF]])
	path.call(HAIR, "tiệm tóc: phố -> cửa -> quầy", [[0.0, 3.6], [0.0, 0.8], [0.0, -0.5, SF], [1.5, -1.8, SF]])
	path.call(HAIR, "tiệm tóc: dọc các ghế tới giường gội", [[0.0, -0.5, SF], [-0.6, -2.4, SF], [-0.3, -6.2, SF]])
