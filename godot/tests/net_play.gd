extends SceneTree
## Một máy khách thật (cả map) cho bài thử mạng; tests/check_net.sh chạy hai bản cùng lúc với một máy chủ.
## -- --new-bag --role=xem|di [--pic=tệp.png]   xem: đứng nhìn; di: đi, nhảy, ngồi, chat, đổi áo rồi thoát.

var m: Node
var net: NetNode
var role := "xem"
var bad := 0
var said: Array = []
var heard := 0 # gói tiếng nói nhận được


func ok(what: String, good: bool, note := "") -> void:
	bad += 0 if good else 1
	print("[%s] %s %s %s" % [role, "ĐẠT " if good else "HỎNG", what, note])


func wait(s: float) -> void:
	await create_timer(s).timeout


func until(f: Callable, s: float) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call() and Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame
	return f.call()


func _initialize() -> void:
	var pic := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="): role = a.get_slice("=", 1)
		if a.begins_with("--pic="): pic = a.get_slice("=", 1)
	await process_frame
	net = root.get_node("Net")
	net.changed.connect(func(_s: int, t: String) -> void: print("[%s] TRẠNG THÁI %s" % [role, t]))
	net.chat_got.connect(func(w: int, n: String, t: String) -> void:
		said.append(t)
		print("[%s] CHAT %d %s: %s" % [role, w, n, t]))
	net.voice_got.connect(func(_w: int, d: PackedByteArray) -> void: heard += 1 if d.size() == VoiceCodec.PACKET else 0)
	m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	var p: Player = m.player
	ok("vào được thế giới", await until(func() -> bool: return net.live, 60.0), str(net.me.get("id", "")))
	if not net.live:
		quit(1)
		return
	if role == "ve": # vào lại sau khi máy chủ khởi động lại
		var want := OS.get_environment("CATBA_AT").split(" ")
		ok("đứng lại đúng chỗ cũ", Vector2(p.global_position.x - float(want[0]), p.global_position.z - float(want[1])).length() < 1.0, str(p.global_position))
		ok("quyền admin lấy từ Backend", net.me.admin)
		m.teleport("cho-cat-ba")
		await wait(1.5)
		ok("admin dịch chuyển được", p.global_position.distance_to(Vector3(float(want[0]), 0, float(want[1]))) > 100.0)
		ok("giữ tóc mới", p.look.hair_color == "aa2211")
	elif role == "xem":
		ok("thấy người kia", await until(func() -> bool: return net.client.people.size() == 1, 240.0))
		if net.client.people.is_empty():
			quit(1)
			return
		var o: NetPerson = net.client.people.values()[0]
		ok("tên đúng", o.who_name == "Bạn Đi", o.who_name)
		ok("mặc đồ xong", await until(func() -> bool: return o.dressed and o.visible, 40.0))
		if pic != "": # hai người cùng trong khung hình
			var to := o.global_position - p.global_position
			p.yaw = atan2(-to.x, -to.z) + 0.2
			p.snap_camera()
		var from := o.global_position
		var yaw := o._body.rotation.y
		var clips := {}
		var low := [false]
		var jump := [0.0]
		var far := [0.0]
		await until(func() -> bool:
			if not is_instance_valid(o):
				return true
			clips[o._anim.current_animation] = true
			low[0] = low[0] or o.crouching
			jump[0] = maxf(jump[0], o.global_position.distance_to(from + Vector3.UP * 0) - far[0])
			far[0] = maxf(far[0], o.global_position.distance_to(from))
			if pic != "" and far[0] > 3.0 and root.get_texture() != null:
				root.get_texture().get_image().save_png(pic)
				pic = ""
			return "xong" in said, 60.0)
		ok("thấy đi, chạy", far[0] > 6.0, "%.1f m" % far[0])
		ok("không giật cục", jump[0] < 2.5, "bước lớn nhất %.2f m" % jump[0])
		ok("động tác", clips.has("di") or clips.has("chay_cham") or clips.has("chay"), str(clips.keys()))
		ok("thấy ngồi", low[0])
		ok("hướng quay đổi", is_instance_valid(o) and absf(angle_difference(yaw, o._body.rotation.y)) > 0.3)
		ok("nghe người ở gần nói", heard >= 20, "%d/25 gói" % heard)
		ok("áo mới tới nơi", is_instance_valid(o) and o.who_look.hair_color == "aa2211")
		ok("người kia thoát thì biến mất", await until(func() -> bool: return net.client.people.is_empty(), 20.0))
		print("[xem] CHỜ MÁY CHỦ TẮT")
		ok("báo mất kết nối, bảo trì", await until(func() -> bool: return net.state > NetNode.LIVE, 40.0), str(net.state))
		ok("tự nối lại", await until(func() -> bool: return net.live, 90.0))
	else:
		ok("thấy người kia", await until(func() -> bool: return net.client.people.size() == 1, 60.0))
		await wait(6.0)
		for a: Array in [["move_forward", 2.5], ["move_right", 1.5]]:
			Input.action_press(a[0])
			await wait(a[1])
			Input.action_release(a[0])
		await wait(0.5)
		p.toggle_crouch()
		await wait(1.0)
		p.toggle_crouch()
		p.look.hair_color = "aa2211"
		await wait(2.5)
		var before := p.global_position # gian lận: nhích 25 m tại chỗ, không xin phép
		p.global_position += Vector3(25, 0, 0)
		await wait(1.2)
		ok("máy chủ kéo về khi gian lận", p.global_position.distance_to(before) < 4.0, "%.1f m" % p.global_position.distance_to(before))
		var cho: Array = m.locations.filter(func(l: Dictionary) -> bool: return l.get("id", "") == "cho-cat-ba")
		m.teleport("cho-cat-ba")
		await wait(1.2)
		ok("người thường không dịch chuyển được", not cho.is_empty() and p.global_position.distance_to(before) < 4.0, "%.1f m" % p.global_position.distance_to(before))
		for i in 25: # một giây nói
			var d := PackedByteArray()
			d.resize(VoiceCodec.PACKET)
			m.chat.link.send_voice(d)
			await wait(0.04)
		m.chat.link.send_text("xong")
		await wait(1.0)
		print("[di] CUỐI %.2f %.2f" % [p.global_position.x, p.global_position.z])
	net.leave()
	await wait(0.3)
	print("[%s] %d hỏng" % [role, bad])
	quit(mini(bad, 1))
