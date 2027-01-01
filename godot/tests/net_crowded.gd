extends SceneTree
## Máy người chơi nặng thêm bao nhiêu khi có nhiều người chơi khác đứng gần: dựng N người như khi chơi mạng (không cần máy chủ), đo trên map thật.
## Thời gian CPU của game (không vẽ): godot --headless --path . -s res://tests/net_crowded.gd -- --new-bag --no-animals
## Số lệnh vẽ, tam giác: xvfb-run -a godot --rendering-method gl_compatibility --resolution 640x360 --path . -s res://tests/net_crowded.gd -- --new-bag --no-animals [--pic=ảnh.png]
const STEPS := [0, 8, 16, 32, 64]


func _initialize() -> void:
	var pic := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pic="): pic = a.get_slice("=", 1)
	await process_frame
	var net: NetNode = root.get_node("Net")
	var m: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	while m.traffic == null or net.client == null and m.find_children("*", "NetClient", true, false).is_empty() and Time.get_ticks_msec() < 60000:
		await process_frame
	var c: NetClient = net.client
	if c == null:
		c = NetClient.new()
		m.add_child(c)
		c.start(m)
	Engine.max_fps = 0
	await create_timer(4.0).timeout
	var p: Player = m.player
	var mid: Vector3 = p.global_position
	var ahead: Vector3 = -Basis(Vector3.UP, p.yaw).z
	var right := ahead.cross(Vector3.UP)
	var rows := []
	for n: int in STEPS:
		while c.people.size() < n:
			var i := c.people.size() + 1
			c.on_in(i, {"name": "Người %d" % i, "look": CharStore.pack(CharLook.shuffle(CharLook.fresh("nam" if i % 2 else "nu")))})
		while not c._queue.is_empty() or c._dressing:
			c._dress_next()
			await process_frame
		var frames := 0
		var sent := 0
		var worst := 0
		var cpu := _cpu()
		var from := Time.get_ticks_usec()
		var last := from
		while Time.get_ticks_usec() - from < 5_000_000:
			var t := (Time.get_ticks_usec() - from) * 1e-6
			if int(t * NetProto.TICK) >= sent:
				sent += 1
				for i: int in c.people:
					var a := i * 2.4 + t * 0.25
					var at: Vector3 = mid + ahead * (9.0 + sin(a) * 1.5 + (i % 8) * 1.4) + right * ((i / 8 - 3.5) * 1.5 + cos(a) * 1.5)
					at.y = m.terrain.height_at(at.x, at.z) + 0.05
					c.people[i].feed(NetProto.read(NetProto.person(NetProto.WALK, maxi(NetPerson.clips(p._anim).find("di"), 0), 1.0, 0, Time.get_ticks_msec(), at, a), 0))
			await process_frame
			frames += 1
			var now := Time.get_ticks_usec()
			worst = maxi(worst, now - last)
			last = now
		var ms := (_cpu() - cpu) * 10.0 / frames
		rows.append(ms)
		print("%2d người: %.2f ms CPU mỗi khung (thêm %.2f), khung chậm nhất %.1f ms, %d lệnh vẽ, %d nghìn tam giác, bộ nhớ hình %.0f MB" % [n, ms, ms - rows[0], worst / 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1e6])
		if pic != "" and n == 32:
			root.get_texture().get_image().save_png(pic)
	quit()


## Thời gian CPU cả tiến trình đã dùng, đơn vị 1/100 giây (chỉ Linux).
func _cpu() -> int:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ).get_buffer(4096).get_string_from_utf8().get_slice(") ", 1).split(" ")
	return int(f[11]) + int(f[12])
