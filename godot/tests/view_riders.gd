extends SceneTree
## Xem người ngồi trên xe NPC (scripts/rider.gd), không dựng bản đồ.
## Chạy: godot --path . --resolution 1600x900 -s res://tests/view_riders.gd -- --out=thư_mục
var _out := "."


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	_run()


func _run() -> void:
	await process_frame
	load("res://tests/view_vehicles.gd").yard(root)
	var cam := Camera3D.new()
	cam.fov = 38
	root.add_child(cam)
	cam.current = true
	var crowd := Crowd.new()
	crowd._info = JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))
	var rows := [["xe_tay_ga", "xe_so", "xe_con_tay", "xe_cao_cao", "xe_ga_co", "xe_ga_lon"], ["xe_dien", "oto_nho", "oto_ban_tai", "xe_tai", "oto_taxi"], ["xe_16_cho", "xe_khach", "oto_gam_cao", "oto_bon_cua"]]
	for r in rows.size():
		var hold := Node3D.new()
		root.add_child(hold)
		var x := 0.0
		for i in rows[r].size():
			var kind: String = rows[r][i]
			var spec: Dictionary = Vehicle.KINDS[kind]
			var v := VehicleModels.make(kind, "vang" if kind == "xe_dien" else Color("35689f"))
			v.position.x = x
			hold.add_child(v)
			x += 1.8 if spec.bike else spec.half.x * 2.0 + 1.1
			var seats := [["lai", i % 3]]
			if spec.bike and i % 2 == 1:
				seats.append(["sau", (i + 1) % 3])
			if kind == "xe_dien":
				seats += [["khach_0", 2], ["khach_1", 0], ["khach_2", 1]]
			for s: Array in seats:
				var p := Rider.new()
				p.setup(crowd, Rider.PEOPLE[s[1]], kind, s[0], Crowd.SHIRTS[(i + s[1]) % 9], Rider.HELMETS[(i * 2 + s[1]) % 8] if spec.bike else null)
				p.look(5.0)
				if s[0] == "khach_1":
					p.position.x = -0.35
				v.add_child(p)
				if i >= 4 and s[0] == "lai":
					p.foot_down(1.0)
		for side in 2:
			cam.look_at_from_position(Vector3(x * 0.5 + (-4.5 if side == 0 else 5.0), 1.9, -6.8 if r == 0 else -9.0) if side == 0 else Vector3(-6.0 if r == 0 else -8.0, 2.0, 5.0), Vector3(x * 0.42, 0.9, 0))
			for k in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_jpg("%s/nguoi_%d_%d.jpg" % [_out, r, side], 0.9)
		if r == 0:
			cam.look_at_from_position(Vector3(-1.3, 1.7, -1.7), Vector3(0, 1.25, 0.1))
			for k in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_jpg("%s/nguoi_can.jpg" % _out, 0.9)
		hold.free()
	quit()
