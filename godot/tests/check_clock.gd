extends SceneTree
## Đồng hồ riêng của game: tốc độ, lưu và đọc lại, đứng yên khi --time, ngày đêm đủ vòng.
## godot --headless --path . -s res://tests/check_clock.gd

var _bad := 0


func _ok(what: String, good: bool, note := "") -> void:
	print(("  được  " if good else "  HỎNG  ") + what + ("" if note == "" else "  (" + note + ")"))
	if not good:
		_bad += 1


func _make(keep: bool) -> DayNight:
	var d := DayNight.new()
	d.sun = DirectionalLight3D.new()
	d.moon = DirectionalLight3D.new()
	d.add_child(d.sun)
	d.add_child(d.moon)
	d.keep = keep
	root.add_child(d)
	d.set_process(false) # bài kiểm tự đẩy giờ
	return d


func _initialize() -> void:
	await process_frame
	var had := FileAccess.get_file_as_string(DayNight.FILE) if FileAccess.file_exists(DayNight.FILE) else ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DayNight.FILE))
	var d := _make(true)
	_ok("Mở lần đầu là 07:00 01/06/2027", d.local_time_text() == "07:00 01/06/2027", d.local_time_text())
	_ok("Khác giờ máy", absf(d.unix_now() - Time.get_unix_time_from_system()) > 3600.0)
	for i in 120:
		d._process(0.5)
	_ok("1 phút thật = 30 phút game", d.local_time_text() == "07:30 01/06/2027", d.local_time_text())
	_ok("Giao dịch lấy giờ game", DayNight.stamp() == int(d.unix_now()))
	var dark := 0
	var light := 0
	for i in 48 * 12:
		d._process(5.0)
		dark += int(d.night > 0.5)
		light += int(d.day > 0.5)
	_ok("48 phút thật = đúng một ngày", d.local_time_text() == "07:30 02/06/2027", d.local_time_text())
	_ok("Có cả ngày lẫn đêm", light > 280 and light < 350 and dark > 210 and dark < 290, "sáng %.1f phút, tối %.1f phút" % [light / 12.0, dark / 12.0])
	var was := d.unix_now()
	d.free()
	d = _make(true)
	_ok("Thoát ra vào lại chạy tiếp từ giờ cũ", absf(d.unix_now() - was) < 1.0, d.local_time_text())
	d.override_hours = 10.0
	d._process(5.0)
	_ok("Giờ cố định thì đứng yên", d.local_time_text().left(5) == "10:00", d.local_time_text())
	d.free()
	var f := FileAccess.open(DayNight.FILE, FileAccess.WRITE)
	f.store_string("[gio]\nclock=\"hong\"\n")
	f.close()
	d = _make(true)
	_ok("Tệp hỏng thì bắt đầu lại", d.local_time_text() == "07:00 01/06/2027")
	d.free()
	if had == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DayNight.FILE))
	else:
		f = FileAccess.open(DayNight.FILE, FileAccess.WRITE)
		f.store_string(had)
		f.close()
	print("Hỏng: %d" % _bad)
	quit(1 if _bad > 0 else 0)
