extends SceneTree
## Cửa hàng quần áo, tiệm tóc: hóa đơn, trả tiền, tủ đồ, màn hình chọn ở chế độ cửa hàng. Không dựng map.
## Chạy: godot --headless --path . -s res://tests/check_style.gd      Có ảnh: xvfb-run -a godot --path . --resolution 1280x720 -s res://tests/check_style.gd -- --out=/tmp/tiem
var _bad := 0
var _out := ""


func _ok(what: String, good: bool) -> void:
	print("ĐẠT   " if good else "HỎNG  ", what)
	_bad += 0 if good else 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	CharStore.file = "user://tiem-thu.json"
	for f in ["", ".cu", ".moi"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CharStore.file + f))
	_run.call_deferred()


func _shot(n: String) -> void:
	if _out == "":
		return
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, n], 0.92)


func _open(look: Dictionary, mode: String, got: Array) -> CharCreator:
	var c := CharCreator.open(root, look, true, mode)
	c.done.connect(func(l: Dictionary) -> void: got.append(l))
	for i in 3:
		await process_frame
	return c


func _texts(at: Node) -> String:
	return " | ".join(at.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) + at.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.visible).map(func(b: Button) -> String: return b.text))


func _run() -> void:
	var purse := Wallet.new()
	root.add_child(purse)
	purse.start(false)
	var cash := purse.cash
	var bank := purse.bank
	var me := CharStore.clean(CharLook.fresh("nam"))
	# mọi món trong danh mục đều có giá
	var odd := []
	for g in ["nam", "nu"]:
		for s: Dictionary in CharLook.items("nhom_quan_ao"):
			for it: Dictionary in CharLook.items("qa_%s_%s" % [s.id, g]):
				if not StylePrice.WEAR.has(s.id) or StylePrice.of(s.id, it.id) < 5000:
					odd.append(it.id)
	for s: Dictionary in CharLook.items("nhom_phu_kien"):
		for it: Dictionary in CharLook.items("pk_" + s.id):
			if not StylePrice.WEAR.has(s.id) or StylePrice.of(s.id, it.id) < 5000:
				odd.append(it.id)
	_ok("món nào cũng có giá %s" % str(odd), odd.is_empty())
	_ok("áo ba lỗ và ba lô khác giá", StylePrice.of("ao", "ba_lo") != StylePrice.of("tui", "ba_lo"))

	# mua quần áo
	var got := []
	var c := await _open(me, "quan_ao", got)
	_ok("cửa hàng chỉ có mục quần áo, phụ kiện", c.steps.size() == 2 and c.steps[0][0] == "quan_ao")
	_ok("chưa chọn gì thì hóa đơn trống", c.bill().is_empty())
	await _shot("quan-ao")
	c.panel.ask()
	_ok("chưa đổi gì thì không có nút trả tiền", not _texts(c.panel._ask).contains("Trả tiền") and _texts(c.panel._ask).contains("chưa đổi gì"))
	c.panel.unask()
	c.remember()
	c.look.clothing.ao = {"id": "hoodie", "color": "7a1f2a"}
	c.look.accessories.kinh = {"id": "ram_phi_cong"}
	c.touched()
	c.panel.refresh()
	var due := StylePrice.total(c.bill())
	_ok("hóa đơn hai món đúng tiền: %s" % Wallet.vnd(due), c.bill().size() == 2 and due == 350_000 + 220_000)
	_ok("có nhãn giá và nhãn Đã có", _texts(c.panel._body).contains("350.000") and _texts(c.panel._body).contains("Đã có"))
	await _shot("quan-ao-chon")
	c.panel.ask()
	await _shot("quan-ao-tra-tien")
	c.confirm()
	_ok("trừ đúng %s, chỉ một nguồn tiền" % Wallet.vnd(due), cash + bank - purse.cash - purse.bank == due and (purse.cash == cash or purse.bank == bank))
	_ok("nhận ngoại hình mới", got.size() == 1 and got[0].clothing.ao.id == "hoodie")
	CharStore.save_look(got[0])
	_ok("lưu nhân vật không làm mất tủ đồ", CharStore.closet().size() == 5)
	await process_frame

	# mặc lại đồ cũ không mất tiền, đúng màu đã mua
	var left := purse.cash + purse.bank
	var worn: Dictionary = CharStore.load_look()
	c = await _open(worn, "quan_ao", got)
	c.look.clothing.ao = {"id": "ao_phong"}
	c.look.accessories.erase("kinh")
	_ok("đồ cũ mặc lại miễn phí", c.bill().is_empty())
	_ok("nhớ màu đã mua", StylePrice.owned(c.closet, "ao", "hoodie").get("color", "") == "7a1f2a")
	c.look.clothing.ao = {"id": "ao_phong", "color": "b3261e"}
	_ok("màu khác là món mới", StylePrice.total(c.bill()) == 150_000)
	c.look.clothing.ao = {"id": "ao_phong"}
	c.confirm()
	_ok("trả 0 đồng", purse.cash + purse.bank == left and got.size() == 2)
	await process_frame

	# tiệm tóc
	c = await _open(worn, "toc", got)
	await _shot("toc")
	c.look.hairstyle = "curly"
	c.look.hair_color = "a03a1c"
	c.look.beard = "rau_ngan"
	c.touched()
	c.panel.refresh()
	_ok("cắt, nhuộm, tỉa râu: %s" % Wallet.vnd(StylePrice.total(c.bill())), StylePrice.total(c.bill()) == 180_000 + 300_000 + 50_000)
	await _shot("toc-chon")
	c.reset()
	_ok("Đặt lại đưa về kiểu lúc vào tiệm", c.look.hairstyle == worn.hairstyle and c.bill().is_empty())
	c.look.hairstyle = "undercut"
	purse.pay(purse.cash, "rút hết", Wallet.CASH)
	purse.pay(purse.bank, "rút hết", Wallet.BANK)
	c.panel.ask()
	_ok("hết tiền thì báo, không có nút trả", _texts(c.panel._ask).contains("Không đủ tiền") and not _texts(c.panel._ask).contains("Trả tiền"))
	await _shot("toc-thieu-tien")
	var n := got.size()
	c.confirm()
	_ok("hết tiền thì không được đổi tóc", got.size() == n and is_instance_valid(c) and not c.is_queued_for_deletion())
	c.cancel()
	_ok("ra khỏi tiệm không đổi gì", got[-1].is_empty())
	await process_frame

	# Cài đặt: không đổi được tóc, quần áo
	c = await _open(worn, "nguoi", got)
	_ok("Cài đặt không còn mục tóc, phụ kiện, quần áo", c.steps.map(func(s: Array) -> String: return s[0]) == ["gioi", "mat", "dang", "xam"])
	c.shuffle()
	c.look = CharStore.clean(c.look)
	_ok("Ngẫu nhiên cả người vẫn giữ tóc, quần áo", c.look.hairstyle == worn.hairstyle and c.look.clothing.hash() == worn.clothing.hash())
	c.reset()
	_ok("Đặt lại vẫn giữ tóc, quần áo", c.look.hairstyle == worn.hairstyle and c.look.clothing.hash() == worn.clothing.hash())
	await _shot("cai-dat")
	c.cancel()
	await process_frame
	c = await _open(worn, "", got)
	_ok("tạo mới vẫn đủ bảy mục", c.steps.size() == 7)
	c.cancel()
	print("%d lỗi" % _bad)
	quit(1 if _bad else 0)
