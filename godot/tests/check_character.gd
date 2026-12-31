extends SceneTree
## Thử phần nhân vật, không cần map: danh mục đủ tệp, lưu và nạp lại đúng, dữ liệu xấu bị chặn, bản nhẹ trong game, đổi người giữ nguyên bộ xương.
##   godot [--headless] --script tests/check_character.gd        (có màn hình thì đo thêm số tam giác bản nhẹ)
var bad := 0


func _initialize() -> void:
	go.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	if not good:
		bad += 1
	print("%s  %s %s" % ["đạt " if good else "HỎNG", what, more])


func go() -> void:
	var c := CharLook.catalog()
	var n := 0
	var lost := []
	for key: String in c:
		for it: Dictionary in c[key]:
			for k in ["tep", "anh", "nep", "bong", "che"]:
				if it.get(k) is String:
					for sex in (["male", "female"] if String(it[k]).contains("%s") else [""]):
						n += 1
						var p := "res://characters/" + String(it[k]).replace("%s", sex)
						if not ResourceLoader.exists(p):
							lost.append(p)
			if key.begins_with("qa_") or key.begins_with("pk_") or key.begins_with("toc_") or key in ["rau", "may", "mat_nam", "mat_nu"]:
				if not ResourceLoader.exists("res://characters/thumbs/%s/%s.webp" % [key, it.id]):
					lost.append("ảnh nhỏ %s/%s" % [key, it.id])
	ok("mọi món trong danh mục đều có mô hình, ảnh thật (%d tệp)" % n, lost.is_empty(), str(lost.slice(0, 6)) if not lost.is_empty() else "")

	CharStore.file = "user://thu_nhan_vat.json"
	for f in [CharStore.file, CharStore.file + ".cu"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	ok("chưa tạo thì chưa có nhân vật", not CharStore.has())
	seed(7)
	var same := 0
	var big := 0
	for i in 60:
		var L := CharStore.clean(CharLook.shuffle(CharLook.fresh("nam" if i % 2 else "nu")))
		CharStore.save_look(L)
		var pack := CharStore.pack(L)
		big = maxi(big, pack.size())
		if JSON.stringify(CharStore.load_look()) == JSON.stringify(L) and JSON.stringify(CharStore.unpack(pack)) == JSON.stringify(L):
			same += 1
	ok("lưu rồi nạp lại, gửi qua mạng rồi nhận đều giống hệt", same == 60, "%d/60, gói lớn nhất %d byte" % [same, big])
	CharStore.save_look(CharLook.fresh("nu"), "tai_khoan_2")
	ok("nhiều tài khoản không đè nhau", CharStore.load_look("tai_khoan_2").gender == "nu" and CharStore.has())
	var w := FileAccess.open(CharStore.file, FileAccess.WRITE)
	w.store_string("{hỏng")
	w.close()
	ok("tệp lưu hỏng thì đọc bản trước", CharStore.has())
	var junk := CharStore.clean({"gender": 5, "face": {"mat_to": 99, "la": 1}, "body": [], "skin_color": "zz", "hairstyle": "../../x", "tattoos": [3, {"id": "rong", "zone": "nguc", "size": 1e9}], "clothing": {"ao": {"id": "khong_co"}, "x": 1}, "accessories": null})
	ok("dữ liệu xấu bị chặn", junk.face == {"mat_to": 1.0} and junk.skin_color.length() == 6 and junk.hairstyle != "../../x" and junk.tattoos.size() == 1 and junk.tattoos[0].size <= 2.0 and junk.clothing.is_empty())
	for f in [CharStore.file, CharStore.file + ".cu", CharStore.file + ".moi"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)

	# lên bộ xương trong game
	var body: Node3D = (load("res://characters/player.glb") as PackedScene).instantiate()
	root.add_child(body)
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	for g in ["nam", "nu"]:
		for who in [CharBody.OWN, CharBody.OTHERS]:
			var t := Time.get_ticks_msec()
			await CharBody.wear(sk, CharLook.fresh(g), who)
			t = Time.get_ticks_msec() - t
			var near := 0
			var faces := {}
			for mi: MeshInstance3D in sk.get_meta("nguoi"):
				var k := 0
				for s in mi.mesh.get_surface_count():
					k += mi.mesh.surface_get_array_index_len(s) / 3
				faces[String(mi.name)] = [k, mi.mesh.get_surface_count()]
			await process_frame
			ok("bản trong game %s, %s" % [g, "mình" if who == CharBody.OWN else "người khác"], sk.get_meta("nguoi").size() >= 4, "%s, dựng %d ms" % [faces, t])
	ok("một bộ xương, không còn lưới thừa", body.find_children("*", "Skeleton3D", true, false).filter(func(s: Node) -> bool: return not s.is_queued_for_deletion()).size() == 1)
	print("XONG: ", "đạt hết" if bad == 0 else "%d lỗi" % bad)
	quit(1 if bad else 0)
