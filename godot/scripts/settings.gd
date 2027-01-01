class_name Settings
## Cài đặt của người chơi: âm lượng, chuột, đồ họa, giao diện và phím. Lưu ở user://settings.cfg, đọc lại mỗi lần mở game.
## Mức đồ họa vẫn nằm ở user://quality.cfg (scripts/quality.gd).

const FILE := "user://settings.cfg"
## Giá trị mặc định. Âm lượng, độ nhạy, độ sáng, cỡ giao diện: phần trăm.
const DEFAULTS := {
	"tong": 80, "moi_truong": 80, "hanh_dong": 80, "dong_co": 70, "giao_dien": 70, "tat_tieng": false, "tat_khi_roi": true,
	"do_nhay": 100, "dao_doc": false, "goc_nhin": 68,
	"toan_man_hinh": false, "vsync": true, "gioi_han_fps": 0, "do_sang": 100,
	"co_giao_dien": 100, "hien_minimap": true, "hien_thanh": true, "hien_fps": false,
	"bat_noi": true, "giong_noi": 100, "noi_tu_dong": false, "do_to_micro": 100, "micro": "Default",
}
const TABS := { # để nút "Về mặc định" chỉ đụng tới thẻ đang mở
	"am_thanh": ["tong", "moi_truong", "hanh_dong", "dong_co", "giao_dien", "tat_tieng", "tat_khi_roi"],
	"chuot": ["do_nhay", "dao_doc", "goc_nhin"],
	"do_hoa": ["toan_man_hinh", "vsync", "gioi_han_fps", "do_sang"],
	"man_hinh": ["co_giao_dien", "hien_minimap", "hien_thanh", "hien_fps"],
	"giong_noi": ["bat_noi", "giong_noi", "noi_tu_dong", "do_to_micro", "micro"],
}
const LOOK := 0.0025 # rad mỗi điểm chuột ở độ nhạy 100 %
## [khóa âm lượng, tên kênh âm thanh]
const BUSES := [["tong", "Master"], ["moi_truong", "MoiTruong"], ["hanh_dong", "HanhDong"], ["dong_co", "DongCo"], ["giao_dien", "GiaoDien"], ["giong_noi", "GiongNoi"]]

static var values: Dictionary = DEFAULTS.duplicate()


static func setup() -> void:
	values = DEFAULTS.duplicate()
	var keys := {}
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		for k: String in DEFAULTS:
			var v: Variant = cfg.get_value("chung", k, DEFAULTS[k])
			if typeof(v) == typeof(DEFAULTS[k]): # tệp bị sửa hỏng thì lấy mặc định
				values[k] = v
		if cfg.has_section("keys"):
			for a in cfg.get_section_keys("keys"):
				keys[a] = cfg.get_value("keys", a)
	Keys.setup(keys)
	for b: Array in BUSES:
		if AudioServer.get_bus_index(b[1]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b[1])
	apply_sound()


static func save() -> void:
	var cfg := ConfigFile.new()
	for k: String in values:
		cfg.set_value("chung", k, values[k])
	var keys := Keys.changes()
	for a: String in keys:
		cfg.set_value("keys", a, keys[a])
	var err := cfg.save(FILE)
	if err != OK:
		push_warning("Không lưu được cài đặt: " + error_string(err))


static func number(key: String) -> float:
	return float(values[key])


static func on(key: String) -> bool:
	return bool(values[key])


static func apply_sound(away := false) -> void:
	for b: Array in BUSES:
		var i := AudioServer.get_bus_index(b[1])
		var v := clampf(number(b[0]) / 100.0, 0.0, 1.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001))) # bình phương: tai nghe thấy đều tay hơn
		AudioServer.set_bus_mute(i, v <= 0.0 or (b[0] == "tong" and (on("tat_tieng") or (away and on("tat_khi_roi")))))


## Cửa sổ, đồng bộ hình, giới hạn khung hình. Chạy nhúng trong trình soạn Godot thì không đổi được cửa sổ.
static func apply_window() -> void:
	Engine.max_fps = int(values.gioi_han_fps)
	if DisplayServer.get_name() == "headless":
		return
	var sync := DisplayServer.VSYNC_ENABLED if on("vsync") else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != sync: # đặt lại là tạo lại khung cửa sổ, chỉ làm khi thật sự đổi
		DisplayServer.window_set_vsync_mode(sync)
	if Engine.is_embedded_in_editor():
		return
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != on("toan_man_hinh"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on("toan_man_hinh") else DisplayServer.WINDOW_MODE_WINDOWED)


## Góc xoay (rad) ứng với quãng chuột vừa đi.
static func look(relative: Vector2) -> Vector2:
	var k := LOOK * number("do_nhay") / 100.0
	return Vector2(relative.x * k, relative.y * k * (-1.0 if on("dao_doc") else 1.0))
