extends SceneTree
## Xem ba mẫu xe buýt từ nhiều phía và trong khoang (không dựng bản đồ).
## Chạy: godot --path . --resolution 1600x900 -s res://tests/view_bus.gd -- --out=thư_mục [--only=xe_buyt_kem]
const PAINTS := {"xe_buyt_hong": "cf3f86", "xe_buyt_kem": "efe7cd", "xe_buyt_xanh": "79b93a"}


func _initialize() -> void:
	_run()


func _run() -> void:
	var out := "."
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	await process_frame
	load("res://tests/view_vehicles.gd").yard(root)
	var cam := Camera3D.new()
	cam.fov = 42
	root.add_child(cam)
	cam.current = true
	var crowd := Crowd.new()
	crowd._info = JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://vehicles/xe_buyt.json"))
	for kind: String in PAINTS:
		if only != "" and only != kind:
			continue
		var v := VehicleModels.make(kind, Color(PAINTS[kind]))
		root.add_child(v)
		var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/riders.json")).rows
		if rows.has("nam_tre/%s/khach" % kind):
			var d := Rider.new()
			d.setup(crowd, "nam_so_mi", kind, "lai", Color("dfe6ee"), null)
			d.look(5.0)
			v.add_child(d)
			var seats: Array = info[kind].seats
			for i in range(0, seats.size(), 2):
				var r := Rider.new()
				r.setup(crowd, Rider.PEOPLE[i % 3], kind, "khach", Crowd.SHIRTS[i % Crowd.SHIRTS.size()], null)
				r.position = Vector3(seats[i][0], seats[i][1], seats[i][2])
				r.look(5.0)
				v.add_child(r)
		var h: Vector3 = Vehicle.KINDS[kind].half
		var f: float = info[kind].floor
		var views := {"truoc_trai": [Vector3(-6.0, 2.2, -h.z - 5.0), Vector3(0, 1.3, -0.6), 0], "truoc_phai": [Vector3(6.2, 2.0, -h.z - 4.6), Vector3(0, 1.3, -0.8), 1], "sau": [Vector3(5.5, 3.6, h.z + 5.0), Vector3(0, 1.2, 0.5), 0],
			"trong": [Vector3(float(info[kind].aisle), f + 1.65, h.z - 0.9), Vector3(0, f + 1.0, -h.z), 1], "trong_sau": [Vector3(0.1, f + 1.6, -h.z + 1.5), Vector3(0.1, f + 0.9, h.z), 0], "ngang": [Vector3(10.5, 1.5, 0), Vector3(0, 1.5, 0), 0], "mat": [Vector3(0, 1.6, -h.z - 6.0), Vector3(0, 1.5, 0), 0]}
		for n: String in views:
			for c: Node3D in v.find_children("canh_*", "", true, false):
				c.rotation.y = 0.0 if views[n][2] == 0 else (-1.45 if str(c.name).ends_with("truoc") else 1.45)
			cam.fov = 75.0 if n.begins_with("trong") else 42.0
			cam.look_at_from_position(views[n][0], views[n][1])
			for k in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, kind, n], 0.9)
		v.free()
	quit()
