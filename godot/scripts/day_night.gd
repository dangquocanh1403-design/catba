class_name DayNight
extends Node
## Đồng hồ và lịch riêng của game (v100), không theo đồng hồ máy. Mặt trời tính đúng vị trí Cát Bà theo giờ game (sai số < 1°).
## Đồng hồ chỉ chạy khi đang chơi; thoát ra vào lại thì chạy tiếp từ giờ cũ. Chỗ nào cần giờ game thì hỏi unix_now() hoặc DayNight.stamp().

const DAY_MINUTES := 48.0 # một ngày đêm trong game dài bấy nhiêu phút thật
const START := "2027-06-01T07:00:00" # giờ Việt Nam lúc mở game lần đầu
const FILE := "user://gio-game.cfg"
const SAVE_EVERY := 30.0 # giây thật, để tắt ngang cũng chỉ mất nửa phút

static var me: DayNight

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var environment: Environment
var sky_material: ShaderMaterial
var water_material: ShaderMaterial
var night_materials: Array = [] # vật liệu có tham số "night" (cửa sổ sáng đèn)
var street_lights: StreetLights

var lon := 107.049
var lat := 20.724
## Giờ game, tính bằng giây unix. Máy chủ sau này chỉ cần gán số này cho mọi người chơi.
var clock := first_clock()
var keep := false # main.gd bật khi chơi thật: đọc, ghi giờ vào FILE
## Đứng yên ở giờ này (0..24), dùng cho bài kiểm và --time. -1 = đồng hồ game chạy.
var override_hours := -1.0
var time_scale := 0.0 # giờ game trôi thêm (hoặc lùi) mỗi giây thật (phím [ ])
var _offset_hours := 0.0
var sun_dir := Vector3.UP # hướng tới mặt trời, hệ Godot
var day := 1.0
var night := 0.0


var _since := 0.0
var live_sky := true # false: mây đứng yên, trời cập nhật mỗi 5 giây
var _cloud := Vector2.ZERO


var _unsaved := 0.0


static func first_clock() -> float:
	return Time.get_unix_time_from_datetime_string(START) - Geo.UTC_OFFSET_HOURS * 3600.0


## Giờ game để ghi vào giao dịch, tin nhắn. Chưa vào map thì lấy giờ bắt đầu.
static func stamp() -> int:
	return int(me.unix_now() if me != null else first_clock())


func _enter_tree() -> void:
	me = self
	if keep:
		var cfg := ConfigFile.new()
		if cfg.load(FILE) == OK:
			var v: Variant = cfg.get_value("gio", "clock", clock)
			if (v is float or v is int) and is_finite(float(v)) and float(v) > 0.0: # tệp hỏng thì bắt đầu lại
				clock = float(v)


func _exit_tree() -> void:
	save()
	if me == self:
		me = null


func save() -> void:
	_unsaved = 0.0
	if not keep:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("gio", "clock", clock)
	var err := cfg.save(FILE)
	if err != OK:
		push_warning("Không lưu được giờ game: " + error_string(err))


func _process(delta: float) -> void:
	if override_hours >= 0.0:
		_offset_hours += time_scale * delta
	else:
		clock += delta * (1440.0 / DAY_MINUTES + time_scale * 3600.0)
	_unsaved += delta
	if _unsaved >= SAVE_EVERY:
		save()
	_since += delta
	if live_sky:
		_cloud += Vector2(0.0016, 0.0006) * delta
	# Ánh sáng/trời đổi chậm: cập nhật 2 lần mỗi giây (mỗi khung hình nếu đang tua giờ) để đỡ tốn GPU.
	# Mức khác 5 giây một lần: mặt trời nhích khoảng 0,6° mỗi lần.
	# Mỗi lần đổi trời là phải tính lại ảnh phản chiếu: chỉ mức Cao mới cho mây trôi liên tục.
	if _since >= (0.5 if live_sky else 5.0) or time_scale != 0.0:
		_since = 0.0
		apply()


func unix_now() -> float:
	if override_hours < 0.0:
		return clock
	var day_start := floorf((clock + Geo.UTC_OFFSET_HOURS * 3600.0) / 86400.0) * 86400.0 - Geo.UTC_OFFSET_HOURS * 3600.0
	return day_start + (override_hours + _offset_hours) * 3600.0


func local_time_text() -> String:
	var t := unix_now() + Geo.UTC_OFFSET_HOURS * 3600.0
	var d := Time.get_datetime_dict_from_unix_time(int(t))
	return "%02d:%02d %02d/%02d/%d" % [d.hour, d.minute, d.day, d.month, d.year]


## Hướng tới mặt trời trong hệ game (x Đông, y lên, z Bắc), rồi đổi sang Godot (z = -Bắc).
func sun_direction(unix: float) -> Vector3:
	var n := unix / 86400.0 + 2440587.5 - 2451545.0
	var L := fmod(280.46 + 0.9856474 * n, 360.0)
	var g := deg_to_rad(fmod(357.528 + 0.9856003 * n, 360.0))
	var lambda := deg_to_rad(L + 1.915 * sin(g) + 0.02 * sin(2.0 * g))
	var epsilon := deg_to_rad(23.439 - 0.0000004 * n)
	var ra := atan2(cos(epsilon) * sin(lambda), cos(lambda))
	var dec := asin(sin(epsilon) * sin(lambda))
	var gmst := fmod(280.46061837 + 360.98564736629 * n, 360.0)
	var hour_angle := deg_to_rad(gmst + lon) - ra
	var phi := deg_to_rad(lat)
	var elevation := asin(sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(hour_angle))
	var azimuth := atan2(-sin(hour_angle), tan(dec) * cos(phi) - sin(phi) * cos(hour_angle))
	return Vector3(sin(azimuth) * cos(elevation), sin(elevation), -cos(azimuth) * cos(elevation))


func apply() -> void:
	sun_dir = sun_direction(unix_now())
	var s := sun_dir.y
	day = smoothstep(-0.14, 0.14, s)
	night = 1.0 - smoothstep(-0.12, 0.02, s)
	var low := 1.0 - smoothstep(0.02, 0.35, s)

	# Mặt trời: không để thấp hơn ~4° để bóng không dài vô tận.
	var light_dir := Vector3(sun_dir.x, maxf(sun_dir.y, 0.07), sun_dir.z).normalized()
	_aim(sun, light_dir)
	sun.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.66, 0.40), low)
	sun.light_energy = 2.3 * smoothstep(-0.06, 0.12, s)
	sun.visible = sun.light_energy > 0.01
	sun.shadow_enabled = sun.visible

	# Trăng: ánh sáng xanh nhạt cố định (không tính quỹ đạo trăng).
	_aim(moon, Vector3(0.35, 0.8, -0.45).normalized())
	moon.light_energy = 0.32 * night
	moon.visible = night > 0.01
	moon.shadow_enabled = moon.visible

	if environment:
		environment.ambient_light_energy = 0.6 + 0.4 * day
		environment.background_energy_multiplier = 0.8 + 0.2 * day
		var haze := Color(0.06, 0.09, 0.15).lerp(Color(0.72, 0.80, 0.86), day)
		haze = haze.lerp(Color(0.95, 0.70, 0.55), low * day * 0.6) # hoàng hôn ánh vàng cam
		environment.fog_light_color = haze
		environment.tonemap_exposure = 1.05 + 0.30 * low * day + 0.15 * night
	if sky_material:
		var dusk := low * smoothstep(-0.12, 0.05, s)
		var horizon := Color(0.10, 0.12, 0.24).lerp(Color(0.62, 0.82, 0.96), day).lerp(Color(1.0, 0.66, 0.42), dusk * 0.8)
		sky_material.set_shader_parameter("sky_top", Color(0.035, 0.055, 0.15).lerp(Color(0.08, 0.34, 0.86), day).lerp(Color(0.30, 0.36, 0.62), dusk * 0.7))
		sky_material.set_shader_parameter("sky_horizon", horizon)
		sky_material.set_shader_parameter("ground_color", horizon.darkened(0.5))
		sky_material.set_shader_parameter("energy", 0.35 + 0.75 * day)
		sky_material.set_shader_parameter("night", night)
		sky_material.set_shader_parameter("cloud_offset", _cloud)
	if water_material:
		water_material.set_shader_parameter("night", night)
	for m in night_materials:
		m.set_shader_parameter("night", night)
	if street_lights:
		street_lights.set_night(night)


func _aim(light: DirectionalLight3D, toward: Vector3) -> void:
	# Đèn chiếu theo -Z cục bộ: hướng -Z về phía ngược mặt trời.
	var up := Vector3.UP if absf(toward.y) < 0.99 else Vector3.FORWARD
	light.global_transform = Transform3D(Basis.looking_at(-toward, up), Vector3.ZERO)
