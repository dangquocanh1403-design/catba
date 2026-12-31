class_name Quality
extends RefCounted
## Ba mức đồ họa, đổi bằng phím F3 hoặc bảng Cài đặt (lưu vào user://quality.cfg). Đổi mức giữa lúc chơi không được làm khựng:
## - `prepare()` chạy một lần khi mở game, chọn theo card đồ họa những thứ mà hễ đổi là Godot xóa và dịch lại mọi shader
##   (kiểu lọc bóng đổ, MSAA, mã shader bản nét). `apply()` tuyệt đối không đụng tới chúng.
## - `apply()` chỉ đổi thứ rẻ: độ phân giải, cỡ và tầm bóng, tầm cây, glow, khử răng cưa màn hình.
## Máy có card rời: mức Cao thêm SSAO, SSIL, bóng nửa tối, bóng 1500 m. Card tích hợp: mức Cao là bản nhẹ hơn, tự chỉnh độ
## phân giải, và tự rút bớt tầm bóng, tầm cây (`relief`) khi card vẫn không kham nổi.

const NAMES := ["Thấp", "Cân bằng", "Cao"]

static var strong := false # có card đồ họa rời
static var relief := 0 # số nấc đã rút bớt ở mức Cân bằng, Cao trên card tích hợp (0..RELIEF_MAX)
const RELIEF_MAX := 2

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


## Gọi một lần, trước khi dựng map. `card`: "strong" hoặc "weak" để ép (thử nghiệm: --card=strong), để trống là tự nhận.
static func prepare(viewport: Viewport, card := "") -> void:
	strong = card == "strong" or (card == "" and RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU)
	Pbr.set_sharp(strong)
	# Đổi kiểu lọc này là Godot xóa hết pipeline của mọi vật liệu (set_default_specialization): game đứng hình cho tới khi dịch xong.
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if strong else RenderingServer.SHADOW_QUALITY_SOFT_LOW) # VERY_LOW làm viền bóng lấm tấm hạt
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50, 300)
	viewport.msaa_3d = Viewport.MSAA_DISABLED # đổi số mẫu cũng dịch lại hết; răng cưa để FXAA, SMAA lo
	viewport.use_taa = false


## Card tích hợp: cây ở gần đổ bóng bằng bản gọn `mesh` (bóng nhìn gần như nhau, bớt hẳn số tam giác phải vẽ hai lần). Gọi sau khi đã đặt tầm nhìn cho `near`.
static func lean_shadow(near: MultiMeshInstance3D, mesh: Mesh) -> void:
	if strong:
		return
	var mm := near.multimesh.duplicate() as MultiMesh
	mm.mesh = mesh
	var s := MultiMeshInstance3D.new()
	s.name = near.name + "_bong"
	s.multimesh = mm
	s.custom_aabb = near.custom_aabb
	s.visibility_range_begin = near.visibility_range_begin
	s.visibility_range_end = near.visibility_range_end
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	near.get_parent().add_child(s)


## Tỉ lệ dựng ảnh 3D: [thấp nhất, lúc đầu, cao nhất]. scripts/main.gd tự chỉnh trong khoảng này theo thời gian GPU đo được.
const SCALES := [[0.55, 0.7, 0.9], [0.7, 0.75, 1.0], [0.75, 0.9, 1.0]]
## Đường cùng: đã rút hết tầm bóng, tầm cây mà vẫn chậm thì mới được xuống tới đây (dưới 70 % là thấy nhòe).
const LAST := [0.5, 0.6, 0.65]


static func floor_of(level: int) -> float:
	return LAST[level] if relief >= RELIEF_MAX or level == 0 else SCALES[level][0]


static func apply(level: int, viewport: Viewport, env: Environment, sun: DirectionalLight3D, moon: DirectionalLight3D, veg: Node) -> void:
	relief = 0
	var low := level == 0
	var full := level == 2 and strong
	# Độ phân giải dựng 3D và khử răng cưa. FSR 2 đẹp hơn nhưng riêng nó đã ngốn vài ms trên card tích hợp.
	# FSR 1 chỉ có ở Forward+; game chạy kiểu Mobile (project.godot) vì nhẹ hơn hẳn trên card tích hợp mà hình gần như y hệt.
	var plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if plus and not full else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = 1.0 if full else SCALES[level][1]
	viewport.fsr_sharpness = 0.3
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if level == 2 else Viewport.SCREEN_SPACE_AA_FXAA
	# Bóng đổ mặt trời và trăng.
	RenderingServer.directional_shadow_atlas_set_size(8192 if full else [1536, 2048, 3072][level], true)
	for light: DirectionalLight3D in [sun, moon]:
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if full else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		light.directional_shadow_split_1 = 0.03 if full else 0.2
		light.directional_shadow_split_2 = 0.12
		light.directional_shadow_split_3 = 0.4
		light.directional_shadow_blend_splits = full
		# Góc đĩa mặt trời > 0 bật bóng nửa tối (PCSS): tốn GPU và lấm tấm hạt khi ít mẫu, chỉ dùng ở mức Cao có card rời.
		light.light_angular_distance = 0.5 if full else 0.0
		light.directional_shadow_fade_start = 0.8
	# Hiệu ứng màn hình.
	env.ssao_enabled = full and plus # SSAO, SSIL chỉ có ở Forward+ (mở game với --rendering-method forward_plus)
	env.ssil_enabled = full and plus
	env.sdfgi_enabled = false
	_reach(level, env, sun, moon, veg)
	# Cây: bóng cây, bụi cỏ (tắt ở mức Thấp, xa hơn ở mức Cao).
	if veg and veg.has_method("set_quality"):
		for g in veg.get_tree().get_nodes_in_group("far_shadow"): # cây ở xa: bóng chỉ thấy rõ ở mức Cao có card rời
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if full else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for g in veg.get_tree().get_nodes_in_group("tree_shadow"):
			g.visible = not low
		for g in veg.get_tree().get_nodes_in_group("grass"):
			g.visible = not low
			g.visibility_range_end = 110.0 if full else (60.0 if level == 2 else 35.0)


## Tầm bóng đổ, tầm cây chi tiết và quầng sáng, tính cả số nấc đã rút bớt.
static func _reach(level: int, env: Environment, sun: DirectionalLight3D, moon: DirectionalLight3D, veg: Node) -> void:
	var far: float = [130.0, [160.0, 120.0, 90.0][relief], [400.0, 300.0, 220.0][relief]][level]
	if level == 2 and strong:
		far = 1500.0
	for light: DirectionalLight3D in [sun, moon]:
		light.directional_shadow_max_distance = far
		if level > 0 and not (level == 2 and strong):
			light.directional_shadow_split_1 = 44.0 / far # lớp bóng gần luôn phủ 44 m, kéo xa tầm bóng không làm bóng dưới chân thô đi
	env.glow_enabled = level > 0 and not (level == 1 and relief == RELIEF_MAX)
	if veg and veg.has_method("set_quality"):
		veg.set_quality(level if level < 2 else (4 if strong else (2 if relief == 0 else (3 if relief == 1 else 1))))


## Thời gian GPU nhắm tới cho một khung hình (ms): Thấp, Cân bằng 60 FPS; Cao đổi chút tốc độ lấy hình nét (khoảng 45 FPS).
const TARGET_MS := [14.5, 14.5, 21.0]
const STEP := 0.05 # mỗi lần đổi độ phân giải là cấp lại mọi bộ đệm hình: đi từng nấc rõ, đừng nhích liên tục


## Card rời ở mức Cao: giữ độ phân giải gốc, không tự chỉnh.
static func tunes(level: int) -> bool:
	return level < 2 or not strong


## Chỉnh tỉ lệ dựng ảnh để khung hình GPU về gần mức nhắm tới; trả về tỉ lệ mới (không đổi nếu đang ổn).
static func tune(level: int, scale: float, gpu_ms: float) -> float:
	var goal: float = TARGET_MS[level]
	if gpu_ms <= 0.0 or (gpu_ms > goal * 0.75 and gpu_ms < goal * 1.08):
		return scale
	var want := scale * clampf(sqrt(goal * 0.93 / gpu_ms), 0.8, 1.1)
	# Làm tròn xuống khi tăng để không vọt quá rồi lại phải lùi.
	want = floorf(want / STEP + 0.001) * STEP
	return clampf(want, floor_of(level), SCALES[level][2])


## Đã ở độ phân giải thấp nhất mà card vẫn chậm: rút bớt một nấc tầm bóng và tầm cây ở mức Cân bằng, Cao. Trả về true nếu có rút.
static func ease_off(level: int, gpu_ms: float, env: Environment, sun: DirectionalLight3D, moon: DirectionalLight3D, veg: Node) -> bool:
	if level == 0 or strong or relief >= RELIEF_MAX or gpu_ms < TARGET_MS[level] * 1.08:
		return false
	relief += 1
	_reach(level, env, sun, moon, veg)
	return true


## Ra chỗ nhẹ, độ phân giải đã tăng lại cao hơn hẳn mức sàn: trả lại một nấc đã rút.
static func ease_back(level: int, scale: float, env: Environment, sun: DirectionalLight3D, moon: DirectionalLight3D, veg: Node) -> void:
	if relief > 0 and scale >= SCALES[level][0] + 0.2:
		relief -= 1
		_reach(level, env, sun, moon, veg)
