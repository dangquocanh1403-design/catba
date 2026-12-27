class_name Quality
extends RefCounted
## Ba mức đồ họa, đổi bằng phím F3 trong game (lưu vào user://quality.cfg).
## Thấp: dựng 50–80 %, bóng 130 m, không glow, không cỏ. Cân bằng (mặc định): dựng 55–100 % tự chỉnh theo máy để giữ
## 60 FPS, bóng 220 m. Cao: độ phân giải gốc, MSAA 2x, SSAO + SSIL, bóng 1500 m, ảnh lọc dị hướng (cần card rời).

const NAMES := ["Thấp", "Cân bằng", "Cao"]

static func load_level() -> int:
	var cfg := ConfigFile.new()
	if cfg.load("user://quality.cfg") == OK:
		# Từ v22 (người dùng: "nâng mức độ đồ họa lên, không cần cho thấp quá"): lần đầu mở bản mới chuyển lên Cân bằng
		# một lần; sau đó F3 vẫn đổi và lưu như cũ (Thấp vẫn còn để dự phòng).
		if int(cfg.get_value("graphics", "rev", 0)) < 2:
			cfg.set_value("graphics", "rev", 2)
			cfg.set_value("graphics", "level", 1)
			cfg.save("user://quality.cfg")
			return 1
		return clampi(int(cfg.get_value("graphics", "level", 1)), 0, 2)
	return 1


static func save_level(level: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "level", level)
	cfg.set_value("graphics", "rev", 2)
	cfg.save("user://quality.cfg")


## Tỉ lệ dựng ảnh 3D: [thấp nhất, lúc đầu, cao nhất]. scripts/main.gd tự chỉnh trong khoảng này theo thời gian GPU đo được.
const SCALES := [[0.5, 0.6, 0.8], [0.55, 0.7, 1.0], [1.0, 1.0, 1.0]]


static func apply(level: int, viewport: Viewport, env: Environment, sun: DirectionalLight3D, moon: DirectionalLight3D, veg: Node) -> void:
	var low := level == 0
	var high := level == 2
	Pbr.set_sharp(high)
	# Độ phân giải dựng 3D và khử răng cưa. FSR 2 đẹp hơn nhưng riêng nó đã ngốn vài ms trên card tích hợp.
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if high else Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = SCALES[level][1]
	viewport.fsr_sharpness = 0.3
	viewport.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if high else Viewport.SCREEN_SPACE_AA_FXAA
	viewport.use_taa = false
	# Bóng đổ mặt trời và trăng.
	RenderingServer.directional_shadow_atlas_set_size(8192 if high else (1536 if low else 2048), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if high else (RenderingServer.SHADOW_QUALITY_HARD if low else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW))
	for light: DirectionalLight3D in [sun, moon]:
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		light.directional_shadow_max_distance = 1500.0 if high else (130.0 if low else 220.0)
		light.directional_shadow_split_1 = 0.03 if high else 0.2
		light.directional_shadow_split_2 = 0.12
		light.directional_shadow_split_3 = 0.4
		light.directional_shadow_blend_splits = high
		# Góc đĩa mặt trời > 0 bật bóng nửa tối (PCSS): tốn GPU và lấm tấm hạt khi ít mẫu, chỉ dùng ở mức Cao.
		light.light_angular_distance = 0.5 if high else 0.0
		light.directional_shadow_fade_start = 0.8
	# Hiệu ứng màn hình.
	env.ssao_enabled = high
	env.ssil_enabled = high
	env.sdfgi_enabled = false
	env.glow_enabled = not low
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50, 300)
	# Cây: tầm nhìn bản chi tiết và bóng cây.
	if veg and veg.has_method("set_quality"):
		veg.set_quality(level)
		# Bụi cỏ: tắt ở mức Thấp, xa hơn ở mức Cao.
		for g in veg.get_tree().get_nodes_in_group("far_shadow"): # cây ở xa: bóng chỉ thấy rõ ở mức Cao
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if high else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for g in veg.get_tree().get_nodes_in_group("tree_shadow"):
			g.visible = not low
		for g in veg.get_tree().get_nodes_in_group("grass"):
			g.visible = not low
			g.visibility_range_end = 110.0 if high else 35.0


## Chỉnh tỉ lệ dựng ảnh để khung hình GPU về gần `TARGET_MS`; trả về tỉ lệ mới (không đổi nếu đang ổn).
const TARGET_MS := 14.5

static func tune(level: int, scale: float, gpu_ms: float) -> float:
	if gpu_ms <= 0.0 or (gpu_ms > TARGET_MS * 0.78 and gpu_ms < TARGET_MS * 1.08):
		return scale
	var want := scale * clampf(sqrt(TARGET_MS * 0.93 / gpu_ms), 0.8, 1.1)
	return clampf(snappedf(want, 0.01), SCALES[level][0], SCALES[level][2])
