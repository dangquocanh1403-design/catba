extends SceneTree
## Đổi mức đồ họa giữa lúc chơi không được dịch lại shader (nguyên nhân game đứng hình trước v76), và phần tự chỉnh độ phân giải phải đúng.
## Chạy (cần cửa sổ, không dùng --headless): godot --path . --resolution 160x90 -s res://tests/check_quality.gd -- --quality=1 --new-bag [--card=weak|strong]
## Mức đồ họa đang lưu được trả lại như trước.

const PIPES := [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
var _main: Node
var _bad := 0


func _initialize() -> void:
	root.disable_3d = true
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_run()


func _ok(what: String, pass_: bool, note := "") -> void:
	print("%s  %s  %s" % ["ĐẠT " if pass_ else "HỎNG", what, note])
	if not pass_:
		_bad += 1


func _pipes() -> int:
	var n := 0
	for p in PIPES:
		n += int(Performance.get_monitor(p))
	return n


func _tuning() -> void:
	for level in 3:
		var scale: float = Quality.SCALES[level][1]
		var steps := 0
		# Card giả: thời gian tỉ lệ với số điểm ảnh, ở tỉ lệ 1.0 mất 40 ms.
		for i in 20:
			var s := Quality.tune(level, scale, 40.0 * scale * scale)
			if not is_equal_approx(s, scale):
				steps += 1
			scale = s
		var ms := 40.0 * scale * scale
		_ok("Tự chỉnh mức " + Quality.NAMES[level], steps <= 4 and ms < Quality.TARGET_MS[level] * 1.08, "dựng %d%%, %.1f ms, %d lần đổi" % [roundi(scale * 100.0), ms, steps])


func _run() -> void:
	while not _main.built:
		await process_frame
	var saved := Quality.load_level()
	_main.day_night.override_hours = 10.0
	_main.day_night.apply()
	if not Quality.strong:
		_tuning()
		_main.quality_level = 2
		_main._apply_quality()
		var far: float = _main.sun_light.directional_shadow_max_distance
		var eased: int = 0
		while Quality.ease_off(2, 60.0, _main.sun_light, _main.moon_light, _main.vegetation):
			eased += 1
		_ok("Mức Cao tự rút tầm bóng khi card chậm", eased == Quality.RELIEF_MAX and _main.sun_light.directional_shadow_max_distance < far, "%.0f m còn %.0f m" % [far, _main.sun_light.directional_shadow_max_distance])
		_main.quality_level = 1
		_main._apply_quality()
	root.disable_3d = false
	for i in 2:
		await process_frame
	var order := [0, 2, 1]
	if Quality.strong: # lần đầu lên mức Cao có card rời phải dịch thêm lớp pháp tuyến cho SSAO; từ lần sau thì không
		_main.set_quality(2)
		await process_frame
		await process_frame
		order = [1, 2, 0]
	for level: int in order:
		var was := _pipes()
		var t := Time.get_ticks_msec()
		_main.set_quality(level)
		await process_frame
		await process_frame
		_ok("Đổi sang " + Quality.NAMES[level], _pipes() == was, "dịch lại %d shader, 2 khung hình hết %d ms" % [_pipes() - was, Time.get_ticks_msec() - t])
	Quality.save_level(saved)
	print("%d lỗi" % _bad)
	quit(_bad)
