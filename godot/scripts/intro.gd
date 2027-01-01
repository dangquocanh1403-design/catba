extends CanvasLayer
## Intro lúc mở game: màn hình Godot (khoảng 2 giây, project.godot boot_splash) -> logo -> mờ dần vào game.
## Logo hiện ít nhất SHOW giây. Map được dựng ngay phía sau logo, từng phần một (main.gd _breath); máy dựng chưa xong
## thì logo đứng chờ với vạch tiến độ ở đáy, xong là mờ đi.
## Chạy kèm tham số dòng lệnh (chụp ảnh, thử nghiệm) thì vào thẳng map; thêm --intro để vẫn xem intro.

## Chơi thật thì sau logo là màn hình tài khoản (scripts/account/account_screen.gd); bấm VÀO CHƠI xong mới dựng map, vì map đọc dữ liệu của tài khoản.
## Chạy kèm tham số thì không hỏi tài khoản, trừ khi có --account.

const MAIN := "res://scenes/main.tscn"
const WarmUp := preload("res://scripts/warm_up.gd")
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
	if not args.is_empty() and not args.has("--intro") and not args.has("--account"):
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
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args.has("--account"):
		await _sign_in()
	else:
		await _blend(_logo, 1.0, APPEAR)
	await tree.process_frame # logo rõ hẳn trên màn hình rồi mới bắt đầu việc nặng

	tree.paused = true # map dựng dở dang chưa được chạy
	# Phần 3D vẫn bật nhưng camera chưa nhìn thấy gì (cull_mask 0): nhờ vậy Godot dịch shader trên các nhân CPU rảnh ngay khi từng phần map
	# được thêm vào. Tắt hẳn 3D tới lúc dựng xong thì mấy trăm shader dồn vào một khung hình, cửa sổ đứng im 20 - 30 giây.
	var blind := Camera3D.new()
	blind.cull_mask = 0
	add_child(blind)
	blind.make_current()
	var game: Node = load(MAIN).instantiate()
	game.staged = true
	game.progress.connect(func(part: float) -> void:
		_bar.anchor_right = part
		_shut_eye())
	tree.root.add_child(game)
	tree.current_scene = game
	if not game.built:
		await game.finished
	_shut_eye()
	blind.queue_free()
	tree.root.set_disable_input(true) # logo còn che: chưa nhận phím, chuột
	await _warm(game)
	tree.paused = false
	await _settle()
	if game.perf != null:
		await game.perf.survey() # chỉ khi mở game kèm --do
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


## Logo (bỏ qua nếu vừa đăng xuất từ trong game) -> đăng nhập, trang tài khoản, tạo nhân vật -> trở lại logo để dựng map.
func _sign_in() -> void:
	var tree := get_tree()
	tree.paused = false
	if not Account.back:
		await _blend(_logo, 1.0, APPEAR)
		await tree.create_timer(SHOW - APPEAR).timeout
	var screen := AccountScreen.new()
	var go := [false] # nghe ngay từ đầu: bấm Enter lúc logo còn đang mờ cũng không lỡ
	screen.play.connect(func() -> void: go[0] = true)
	add_child(screen)
	for i in 2:
		await tree.process_frame
	await _blend(_page, 0.0, 0.0001 if Account.back else FADE)
	Account.back = false
	_page.hide()
	while not go[0]:
		await tree.process_frame
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_logo.modulate.a = 1.0
	_page.show()
	await _blend(_page, 1.0, APPEAR)
	screen.queue_free()
	_shown = Time.get_ticks_msec()


var _eyes := {} # camera của game đang bị bịt -> cull_mask cũ


func _shut_eye() -> void:
	var cam := get_tree().root.get_camera_3d()
	if cam != null and cam.cull_mask != 0 and not _eyes.has(cam):
		_eyes[cam] = cam.cull_mask
		cam.cull_mask = 0


func _open_eyes() -> void:
	for cam: Camera3D in _eyes:
		if is_instance_valid(cam):
			cam.cull_mask = _eyes[cam]
	_eyes.clear()


## Khung hình đầu tiên phải dịch hàng trăm shader và nạp hết ảnh lên card: làm một lần thì cửa sổ đứng im cả chục giây (đo 27 giây trên
## Intel UHD). Dịch sẵn từng kiểu vẽ một (scripts/warm_up.gd), rồi hiện map từng phần, rồi nhìn quanh một vòng; vạch tiến độ vẫn chạy.
func _warm(game: Node) -> void:
	var tree := get_tree()
	var eye := tree.root.get_camera_3d()
	if eye == null:
		_open_eyes()
		return
	var parts: Array[Node3D] = []
	for c in game.get_children():
		if not c is Node3D or c is Light3D or c is Camera3D or c.is_ancestor_of(eye) or not c.visible:
			continue
		var kids := c.get_children().filter(func(k: Node) -> bool: return k is VisualInstance3D and k.visible)
		if kids.size() > 1 and not c is VisualInstance3D:
			parts.append_array(kids)
		else:
			parts.append(c)
	for p in parts:
		p.visible = false
	_open_eyes()
	await tree.process_frame
	var kinds: int = await WarmUp.run(game, eye, func(part: float) -> void: _bar.anchor_right = part * 0.8)
	if game.perf != null:
		game.perf.note("dich san %d kieu ve" % kinds)
	var i := 0
	var least := maxi(parts.size() / 40, 1) # nhiều nhất chừng 40 lượt
	var batch := least
	var best := 100000
	while i < parts.size():
		var t := Time.get_ticks_msec()
		for k in range(i, mini(i + batch, parts.size())):
			if is_instance_valid(parts[k]):
				parts[k].visible = true
		i += batch
		_bar.anchor_right = 0.8 + 0.15 * mini(i, parts.size()) / parts.size()
		await tree.process_frame
		await tree.process_frame
		var took := Time.get_ticks_msec() - t
		best = mini(best, took)
		batch = mini(batch * 2, 256) if took < best + 60 else maxi(batch / 2, least)
	var look := eye.global_transform
	eye.top_level = true
	for k in 6: # những thứ sau lưng cũng nạp luôn
		eye.global_transform = Transform3D(Basis(Vector3.UP, TAU * (k + 1) / 6.0) * look.basis, look.origin)
		_bar.anchor_right = 0.95 + 0.05 * (k + 1) / 6.0
		await tree.process_frame
	eye.top_level = false
	eye.global_transform = look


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
