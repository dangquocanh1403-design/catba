extends SceneTree
## Xuất cao độ mặt đất đang dùng trong game (mọi mảnh chi tiết, vịnh Lan Hạ) để tools/minimap.py vẽ nền minimap.
## Chạy: godot --headless --path . -s res://tools/minimap_heights.gd   (rồi: python3 tools/minimap.py)

## [tên, tây, bắc, đông, nam, bước] theo mét tọa độ game
const SHEETS := [
	["dao", -14700.0, 16700.0, 13500.0, -5300.0, 10.0],
	["pho", -1100.0, 1500.0, 1500.0, -1500.0, 2.5],
]


func _process(_delta: float) -> bool:
	var land := IslandTerrain.new()
	land.load_dem(JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json")))
	land.load_focus()
	var out := {}
	for s: Array in SHEETS:
		var step: float = s[5]
		var nx := int((s[3] - s[1]) / step)
		var nz := int((s[2] - s[4]) / step)
		var rows := []
		rows.resize(nz)
		var row := func(j: int) -> void:
			var line := PackedFloat32Array()
			line.resize(nx)
			for i in nx:
				line[i] = land.height_at(s[1] + (i + 0.5) * step, -(s[2] - (j + 0.5) * step))
			rows[j] = line
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(row, nz))
		var f := FileAccess.open("user://minimap_%s.f32" % s[0], FileAccess.WRITE)
		for line: PackedFloat32Array in rows:
			f.store_buffer(line.to_byte_array())
		out[s[0]] = {"west": s[1], "north": s[2], "step": step, "nx": nx, "nz": nz}
	var m := FileAccess.open("user://minimap.json", FileAccess.WRITE)
	m.store_string(JSON.stringify(out))
	print("Đã xuất vào ", ProjectSettings.globalize_path("user://"))
	land.free()
	quit()
	return true
