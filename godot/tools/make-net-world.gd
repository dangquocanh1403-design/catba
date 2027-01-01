extends SceneTree
## Chép số liệu xe mà máy chủ cần ra data/net_world.json, để máy chủ không phải nạp mô hình, shader.
## Chạy lại sau khi đổi Vehicle.KINDS, BackSeat hoặc Traffic.ROSTER: godot --headless --path . -s res://tools/make-net-world.gd
## tests/check_net.gd báo hỏng nếu quên.

static func collect() -> Dictionary:
	var kinds := {}
	for k: String in Vehicle.KINDS:
		var s: Dictionary = Vehicle.KINDS[k]
		kinds[k] = {"top": s.top, "half": [s.half.x, s.half.y, s.half.z], "bike": s.bike, "seats": BackSeat.places(k).size()}
	var roster := []
	for r: Array in Traffic.ROSTER:
		roster.append([r[0], Traffic.BIG if r[0] == "xe_khach" else (Traffic.BIKE if kinds[r[0]].bike else Traffic.CAR)])
	return {"kinds": kinds, "roster": roster}


func _initialize() -> void:
	FileAccess.open("res://data/net_world.json", FileAccess.WRITE).store_string(JSON.stringify(collect(), "", false))
	quit()
