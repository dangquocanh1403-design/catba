extends SceneTree
## Kiểm tra hệ tọa độ: chạy
##   godot --headless --path . --script res://tests/test_geo.gd
## - Phép chiếu GDScript khớp scripts/lib/geo.mjs của bản web (< 1e-9 độ).
## - Khứ hồi UTM -> kinh vĩ độ -> UTM và UTM -> game -> Godot -> game -> UTM sai số < 1 mm.

func _init() -> void:
	var geo: Node = load("res://scripts/geo.gd").new()
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/geo_reference.json"))
	var failures := 0
	var worst_deg := 0.0
	var worst_m := 0.0
	for p in ref.points:
		var utm := PackedFloat64Array(p.utm)
		var ll: PackedFloat64Array = geo.utm_to_lonlat(utm)
		var d_deg: float = max(abs(ll[0] - p.lonlat[0]), abs(ll[1] - p.lonlat[1]))
		var back: PackedFloat64Array = geo.lonlat_to_utm(ll)
		var d_round: float = Vector2(back[0] - utm[0], back[1] - utm[1]).length()
		var game: PackedFloat64Array = geo.utm_to_game(utm)
		var godot_pos: Vector3 = geo.game_to_godot(Vector2(game[0], game[1]))
		var g2: Vector2 = geo.godot_to_game(godot_pos)
		var utm2: PackedFloat64Array = geo.game_to_utm(PackedFloat64Array([g2.x, g2.y]))
		var d_game: float = sqrt(pow(utm2[0] - utm[0], 2) + pow(utm2[1] - utm[1], 2))
		worst_deg = max(worst_deg, d_deg)
		worst_m = max(worst_m, max(d_round, d_game))
		if d_deg > 1e-9 or d_round > 0.001 or d_game > 0.001:
			failures += 1
			printerr("LỖI %s: lệch %.12f độ, khứ hồi %.4f m, qua Godot %.4f m" % [p.id, d_deg, d_round, d_game])
	print("Geo: %d điểm, lệch so với web tối đa %.12f độ, khứ hồi tối đa %.5f m" % [ref.points.size(), worst_deg, worst_m])
	geo.free()
	quit(1 if failures > 0 else 0)
