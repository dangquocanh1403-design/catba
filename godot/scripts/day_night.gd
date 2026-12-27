class_name DayNight
extends Node
## Chu kỳ ngày đêm theo giờ thật tại Cát Bà (công thức thiên văn rút gọn, sai số < 1°, giống DayNight.ts bản web).
## Chỉ ảnh hưởng ánh sáng/bầu trời, không đổi dữ liệu bản đồ.

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var environment: Environment
var sky_material: ShaderMaterial
var water_material: ShaderMaterial
var night_materials: Array = [] # vật liệu có tham số "night" (cửa sổ sáng đèn)
var street_lights: StreetLights

var lon := 107.049
var lat := 20.724
## Giờ Việt Nam đang hiển thị (0..24). -1 = theo đồng hồ thật.
var override_hours := -1.0
var time_scale := 0.0 # giờ game trôi thêm mỗi giây thật (phím [ ])
var _offset_hours := 0.0
var sun_dir := Vector3.UP # hướng tới mặt trời, hệ Godot
var day := 1.0
var night := 0.0


var _since := 0.0
var live_sky := true # false: mây đứng yên, trời cập nhật mỗi 20 giây
var _cloud := Vector2.ZERO


func _process(delta: float) -> void:
	_offset_hours += time_scale * delta
	_since += delta
	if live_sky:
		_cloud += Vector2(0.0016, 0.0006) * delta
	# Ánh sáng/trời đổi chậm: cập nhật 2 lần mỗi giây (mỗi khung hình nếu đang tua giờ) để đỡ tốn GPU.
	# Mỗi lần đổi trời là phải tính lại ảnh phản chiếu: chỉ mức Cao mới cho mây trôi liên tục.
	if _since >= (0.5 if live_sky else 20.0) or time_scale != 0.0:
		_since = 0.0
		apply()


func unix_now() -> float:
	var now := Time.get_unix_time_from_system()
	if override_hours >= 0.0:
		var day_start := floorf((now + Geo.UTC_OFFSET_HOURS * 3600.0) / 86400.0) * 86400.0 - Geo.UTC_OFFSET_HOURS * 3600.0
		now = day_start + override_hours * 3600.0
	return now + _offset_hours * 3600.0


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
