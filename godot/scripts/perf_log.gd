class_name PerfLog
extends Node
## Nhật ký tốc độ: mỗi giây ghi một dòng (FPS, thời gian card đồ họa, độ phân giải, số tam giác, chỗ đứng) vào do-fps/fps.txt trong thư mục game,
## để tìm chỗ nặng bằng số đo thật trên máy người chơi mà không phải nhờ chụp màn hình. Không ghi tên máy, tên người, không gửi đi đâu cả.
## Bản xuất ra (.exe) không ghi được vào thư mục game thì ghi vào user://do-fps/.
## Lần đầu mở mỗi bản mới, `survey()` chạy sau logo vài giây: tắt thử từng thứ để biết thứ nào tốn bao nhiêu trên card này.

const VERSION := "v91"
const KEEP := 1500000 # byte: tệp dài hơn thì đổi thành fps-cu.txt rồi ghi tệp mới
const HITCH := 60.0 # ms: khung hình lâu hơn mức này là một cú khựng, ghi riêng một dòng K

var main: Node
var _file: FileAccess
var _dir := ""
var _t := 0.0
var _frames := 0
var _worst := 0.0
var _slow := 0
var _last := 0
var _flush := 0
var _pipes := 0
var _hitches := 0


func _init(of: Node) -> void:
	main = of
	name = "PerfLog"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_dir = "res://do-fps" if OS.has_feature("editor") else "user://do-fps"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	if _dir.begins_with("res:"):
		var g := FileAccess.open(_dir + "/.gdignore", FileAccess.WRITE) # Godot khỏi quét thư mục này
		if g == null:
			_dir = "user://do-fps"
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var path := _dir + "/fps.txt"
	if FileAccess.file_exists(path):
		_file = FileAccess.open(path, FileAccess.READ_WRITE)
		if _file != null and _file.get_length() > KEEP:
			_file = null
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(_dir + "/fps-cu.txt"))
	if _file == null:
		_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		set_process(false)
		return
	_file.seek_end()
	var info := Engine.get_version_info()
	_file.store_line("")
	_file.store_line("# %s  %s  Godot %s  %s  %s  %s  CPU %s x%d  RAM %d MB  man %s %.0f Hz" % [VERSION, Time.get_datetime_string_from_system(), info.string,
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		OS.get_processor_name(), OS.get_processor_count(), int(OS.get_memory_info().get("physical", 0) / 1048576), DisplayServer.screen_get_size(), DisplayServer.screen_get_refresh_rate()])
	_file.store_line("# giay fps cham_nhat_ms khung_cham gpu_ms cpu_dung_ms xu_ly_ms vat_ly_ms dung_% muc rut tam_giac lenh_ve bong x y z huong gio cach cua_so")
	_file.flush()
	_last = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_t += ms / 1000.0
	_frames += 1
	_worst = maxf(_worst, ms)
	if ms > 25.0:
		_slow += 1
	if ms > HITCH and main.built and _hitches < 400:
		_hitches += 1
		var made := _pipe_count()
		_file.store_line("K %.1f %.0f ms  shader_moi %d  tai (%d, %d)  dung %d%%" % [now / 1e6, ms, made - _pipes, _who().x, _who().z, roundi(get_viewport().scaling_3d_scale * 100.0)])
		_pipes = made
	if _t < 1.0:
		return
	_pipes = _pipe_count()
	if main.built:
		_line(now)
	_t = 0.0
	_frames = 0
	_worst = 0.0
	_slow = 0


func _line(now: int) -> void:
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	var at := _who()
	var cam := vp.get_camera_3d()
	var how := "lai" if main.walking and main.fleet != null and main.fleet.riding() != null else ("bo" if main.walking else "bay")
	if get_tree().paused or main.hud != null and main.hud.modal != null:
		how = "bang"
	_file.store_line("%.0f %.0f %.0f %d %.1f %.1f %.1f %.1f %d %d %d %d %d %d %d %d %d %d %s %s %dx%d" % [now / 1e6, _frames / _t, _worst, _slow, main._gpu_ms, main._cpu_ms,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		roundi(vp.scaling_3d_scale * 100.0), main.quality_level, Quality.relief,
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		at.x, at.y, at.z, roundi(rad_to_deg(cam.global_rotation.y)) if cam != null else 0, main.day_night.local_time_text().replace(" ", "_"), how, vp.size.x, vp.size.y])
	_flush += 1
	if _flush >= 5:
		_flush = 0
		_file.flush()


func _who() -> Vector3:
	if main.walking and main.player != null:
		return main.player.global_position
	return main.camera.global_position if main.camera != null else Vector3.ZERO


static func _pipe_count() -> int:
	var n := 0
	for p: int in [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += int(Performance.get_monitor(p))
	return n


## Đo một lần cho mỗi bản: mỗi thứ tắt thử chừng 20 khung hình. Gọi lúc logo còn che (scripts/intro.gd).
func survey() -> void:
	var mark := _dir + "/da-do.txt"
	var key := "%s %s" % [VERSION, RenderingServer.get_video_adapter_name()]
	if _file == null or FileAccess.get_file_as_string(mark).strip_edges() == key:
		return
	var vp := get_viewport()
	var env: Environment = main.environment
	var sun: DirectionalLight3D = main.sun_light
	var keep := [vp.scaling_3d_scale, vp.screen_space_aa, env.glow_enabled, sun.shadow_enabled, sun.directional_shadow_max_distance, vp.use_occlusion_culling, vp.mesh_lod_threshold]
	main._tune_wait = 1e9
	vp.scaling_3d_scale = 0.75
	_file.store_line("# DO %s cua so %s, dung 75%%" % [key, vp.size])
	await _try("nen", func() -> void: pass, func() -> void: pass)
	await _try("bong_tat", func() -> void: sun.shadow_enabled = false, func() -> void: sun.shadow_enabled = keep[3])
	await _try("bong_90m", func() -> void: sun.directional_shadow_max_distance = 90.0, func() -> void: sun.directional_shadow_max_distance = keep[4])
	await _try("glow_tat", func() -> void: env.glow_enabled = false, func() -> void: env.glow_enabled = keep[2])
	await _try("fxaa_tat", func() -> void: vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED, func() -> void: vp.screen_space_aa = keep[1])
	await _try("dung_50", func() -> void: vp.scaling_3d_scale = 0.5, func() -> void: vp.scaling_3d_scale = 0.75)
	await _try("dung_100", func() -> void: vp.scaling_3d_scale = 1.0, func() -> void: vp.scaling_3d_scale = 0.75)
	await _try("che_khuat_tat", func() -> void: vp.use_occlusion_culling = false, func() -> void: vp.use_occlusion_culling = keep[5])
	for n: String in ["Vegetation", "Terrain", "Buildings", "XanhFeatures", "Roads"]:
		var part: Node3D = main.get_node_or_null(n)
		if part != null and part.visible:
			await _try("an_" + n, func() -> void: part.visible = false, func() -> void: part.visible = true)
	await _try("nen_lan_2", func() -> void: pass, func() -> void: pass)
	vp.scaling_3d_scale = keep[0]
	main._tune_wait = 1.5
	main._gpu_ms = 0.0
	_file.flush()
	var f := FileAccess.open(mark, FileAccess.WRITE)
	if f != null:
		f.store_line(key)


func _try(what: String, on: Callable, off: Callable) -> void:
	var rid := get_viewport().get_viewport_rid()
	on.call()
	for i in 8:
		await get_tree().process_frame
	var gpu := []
	var cpu := 0.0
	var from := Time.get_ticks_usec()
	for i in 12:
		await get_tree().process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	var wall := (Time.get_ticks_usec() - from) / 12000.0
	gpu.sort()
	_file.store_line("DO %-14s gpu %.2f  cpu %.2f  khung %.1f  tam_giac %d" % [what, gpu[6], cpu / 12.0, wall, RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	off.call()
