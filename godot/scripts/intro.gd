extends CanvasLayer
## Intro lúc mở game: màn hình Godot (khoảng 2 giây, project.godot boot_splash) -> logo -> mờ dần vào game.
## Logo hiện ít nhất SHOW giây. Map được dựng ngay phía sau logo, từng phần một (main.gd _breath); máy dựng chưa xong
## thì logo đứng chờ với vạch tiến độ ở đáy, xong là mờ đi.
## Chạy kèm tham số dòng lệnh (chụp ảnh, thử nghiệm) thì vào thẳng map; thêm --intro để vẫn xem intro.

const MAIN := "res://scenes/main.tscn"
const LOGO := "res://textures/intro/logo.webp"
const APPEAR := 0.25 # giây logo hiện lên từ màn hình Godot
const SHOW := 1.5 # giây logo ở trên màn hình trước khi mờ, tính cả APPEAR
const FADE := 0.8 # giây logo mờ dần vào game
const SMOOTH := 0.12 # khung hình ngắn hơn mức này (giây) là game đã chạy đều
const SETTLE := 3.0 # chờ game chạy đều tối đa chừng này giây

var _page: Control
var _logo: TextureRect
var _bar: ColorRect
var _shown := 0 # lúc logo bắt đầu hiện (ms)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not args.has("--intro"):
		get_tree().change_scene_to_file.call_deferred(MAIN)
		return
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.setup()
	Settings.apply_window() # vào toàn màn hình ngay từ intro nếu người chơi đã chọn
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_make_page()
	_play()


func _make_page() -> void:
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	var back := ColorRect.new()
	back.color = ProjectSettings.get_setting("application/boot_splash/bg_color") # cùng màu nền màn hình Godot
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.add_child(back)
	_logo = TextureRect.new()
	_logo.texture = load(LOGO)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo.modulate.a = 0.0
	_page.add_child(_logo)
	_bar = ColorRect.new()
	_bar.color = Color(1, 1, 1, 0.85)
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_top = -5.0
	_logo.add_child(_bar)


func _play() -> void:
	var tree := get_tree()
	await tree.process_frame
	_shown = Time.get_ticks_msec()
	await _blend(_logo, 1.0, APPEAR)
	await tree.process_frame # logo rõ hẳn trên màn hình rồi mới bắt đầu việc nặng

	tree.paused = true # map dựng dở dang chưa được chạy
	tree.root.disable_3d = true # và chưa cần vẽ
	var game: Node = load(MAIN).instantiate()
	game.staged = true
	game.progress.connect(func(part: float) -> void: _bar.anchor_right = part)
	tree.root.add_child(game)
	tree.current_scene = game
	if not game.built:
		await game.finished
	tree.root.disable_3d = false
	tree.root.set_disable_input(true) # logo còn che: chưa nhận phím, chuột
	tree.paused = false
	await _settle()
	if game.perf != null:
		await game.perf.survey() # vài giây, chỉ lần đầu mở mỗi bản mới
	var left := SHOW - (Time.get_ticks_msec() - _shown) / 1000.0
	if left > 0.0:
		await tree.create_timer(left).timeout
	_bar.hide()
	if not CharStore.has() and game.has_method("edit_person"): # lần đầu chơi: tạo nhân vật rồi mới vào map
		game.edit_person(true)
		for i in 3:
			await tree.process_frame
	tree.root.set_disable_input(false)
	await _blend(_page, 0.0, FADE)
	queue_free()


## Những khung hình đầu rất nặng (dịch shader, nạp ảnh lên card đồ họa): để chúng chạy hết sau logo.
func _settle() -> void:
	var from := Time.get_ticks_msec()
	var last := from
	var good := 0
	while good < 4 and last - from < SETTLE * 1000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		good = good + 1 if now - last < SMOOTH * 1000.0 else 0
		last = now


## Đổi độ rõ của `what` tới `goal`. Khung hình bị khựng không làm hiệu ứng nhảy cóc.
func _blend(what: CanvasItem, goal: float, seconds: float) -> void:
	var from := what.modulate.a
	var k := 0.0
	while k < 1.0:
		await get_tree().process_frame
		k = minf(k + minf(get_process_delta_time(), 0.1) / seconds, 1.0)
		what.modulate.a = lerpf(from, goal, smoothstep(0.0, 1.0, k))
