class_name CharCreator
extends CanvasLayer
## Màn hình tạo nhân vật: phòng chụp riêng (thế giới 3D, camera, đèn riêng, không đụng tới map), danh mục bên trái, lựa chọn bên phải, nút điều khiển ở dưới.
## Mở bằng CharCreator.open(cha, ngoại hình); xong thì phát done(look), hủy thì phát done({}).
## `mode`: "" tạo mới, đủ mọi mục; "nguoi" sửa trong Cài đặt (tóc, quần áo, hình xăm phải ra tiệm); "quan_ao", "toc", "xam": đang ở cửa hàng, có hóa đơn (prices.gd) và trả tiền qua Wallet.

signal done(look: Dictionary)

const STEPS := [["gioi", "Tên, giới tính"], ["mat", "Khuôn mặt"], ["toc", "Tóc và râu"], ["dang", "Dáng người"], ["xam", "Hình xăm"], ["phu_kien", "Phụ kiện"], ["quan_ao", "Quần áo"]]
const CLIPS := [["dung", "Đứng"], ["di", "Đi"], ["chay_cham", "Chạy"], ["chay", "Chạy nhanh"], ["nhay", "Nhảy"], ["xoay", "Xoay người"], ["ngoi_ghe", "Ngồi"], ["ngoi", "Ngồi xổm"]]
const TEAL := Color("7feadf")
const INK := Color("eef1f7")
const DIM := Color("a3a9bd")
const PANEL := Color(0.045, 0.05, 0.075, 0.80)
const RAISED := Color(0.14, 0.155, 0.21, 0.85)
# khung nhìn: [độ cao theo chiều cao người, khoảng cách m, góc xoay]
const VIEWS := {
	"than": [0.455, 5.3, 0.0], "mat": [0.915, 1.35, 0.0], "toc": [0.92, 1.6, 30.0], "tren": [0.74, 2.3, 0.0], "duoi": [0.30, 2.9, 0.0], "chan": [0.07, 1.5, 35.0],
	"tay_trai": [0.62, 1.9, 75.0], "tay_phai": [0.62, 1.9, -75.0], "vai_trai": [0.79, 1.5, 65.0], "vai_phai": [0.79, 1.5, -65.0], "nguc": [0.75, 1.6, 0.0], "bung": [0.62, 1.6, 0.0],
	"lung": [0.72, 2.0, 180.0], "co": [0.85, 1.0, 40.0], "chan_trai": [0.28, 2.3, 60.0], "chan_phai": [0.28, 2.3, -60.0], "co_tay": [0.50, 1.1, 70.0], "co_tay_phai": [0.50, 1.1, -70.0], "tai": [0.93, 0.85, 80.0], "tui": [0.66, 2.6, 150.0],
}

const MODES := {"nguoi": ["gioi", "mat", "dang"], "quan_ao": ["quan_ao", "phu_kien"], "toc": ["toc"], "xam": ["xam"]}
const SHOPS := {"quan_ao": ["Cửa hàng quần áo", "Quốc Store"], "toc": ["Tiệm tóc", "Quốc Barber"], "xam": ["Tiệm xăm", "Quốc Tattoo"]}
const PAY_FOR := {"quan_ao": "Mua quần áo ở Quốc Store", "toc": "Làm tóc ở Quốc Barber", "xam": "Xăm hình ở Quốc Tattoo"}
const SHOP_KEYS := ["hairstyle", "hair_color", "hair_tip", "beard", "beard_color", "clothing", "accessories", "tattoos"] # những gì chỉ đổi ở tiệm

var look := {}
var mode := ""
var steps: Array = STEPS
var closet: Array = [] # đồ đã mua
var paid := 0 # số tiền vừa trả
var figure: CharFigure
var panel: CreatorPanel
var camera: Camera3D
var step := 0
var clip := "dung"
var _from := {} # lúc mở, để Hủy và Đặt lại
var _can_quit := true
var _view: SubViewport
var _hold: SubViewportContainer
var _anim: AnimationPlayer
var _undo: Array[Dictionary] = []
var _aim := [0.455, 5.3] # đích: độ cao, khoảng cách
var _now := [0.455, 5.3]
var _yaw := 0.0
var _yaw_to := 0.0
var _spin := 0.0
var _grab := false
var _blink := 2.0
var _dirty := false
var _was_paused := false
var _mouse := Input.MOUSE_MODE_VISIBLE
var _no3d := false


static func open(parent: Node, from: Dictionary, can_quit := true, in_mode := "") -> CharCreator:
	var c := CharCreator.new()
	c.mode = in_mode
	if MODES.has(in_mode):
		c.steps = MODES[in_mode].map(func(id: String) -> Array: return STEPS.filter(func(e: Array) -> bool: return e[0] == id)[0])
	if c.is_shop():
		c.closet = CharStore.closet()
	c._from = CharStore.clean(from)
	c.look = c._from.duplicate(true)
	c._can_quit = can_quit
	parent.add_child(c)
	return c


func is_shop() -> bool:
	return SHOPS.has(mode)


func bill() -> Array:
	return StylePrice.bill(mode, _from, look, closet)


## Sửa trong Cài đặt: tóc, quần áo, phụ kiện, hình xăm giữ nguyên, muốn đổi thì ra tiệm.
func _hold_shop_things(was: Dictionary) -> void:
	if mode == "nguoi" and was.gender == look.gender:
		for k: String in SHOP_KEYS:
			look[k] = _copy(was[k])


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Dictionary or v is Array else v


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	_mouse = Input.mouse_mode
	_no3d = get_tree().root.disable_3d
	get_tree().paused = true
	get_tree().root.disable_3d = true # map đứng yên phía sau, khỏi tốn sức vẽ
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold = SubViewportContainer.new()
	_hold.stretch = true
	_hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hold.gui_input.connect(_on_stage_input)
	add_child(_hold)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.handle_input_locally = false
	_hold.add_child(_view)
	_make_studio()
	figure = CharFigure.new()
	_view.add_child(figure)
	figure.apply(look)
	_animate()
	panel = CreatorPanel.new()
	panel.creator = self
	add_child(panel)
	get_viewport().size_changed.connect(panel.rebuild)
	go(0)
	if mode == "xam":
		aim("tay_trai")
	_now = _aim.duplicate()


func _exit_tree() -> void:
	get_tree().paused = _was_paused
	get_tree().root.disable_3d = _no3d
	Input.mouse_mode = _mouse


# ---------- phòng chụp ----------

func _make_studio() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.055, 0.062, 0.078)
	var sky := Sky.new() # chỉ để da, kim loại, mắt có thứ mà phản chiếu
	var soft := ProceduralSkyMaterial.new()
	soft.sky_top_color = Color(0.75, 0.82, 0.95)
	soft.sky_horizon_color = Color(0.42, 0.44, 0.50)
	soft.ground_horizon_color = Color(0.30, 0.30, 0.32)
	soft.ground_bottom_color = Color(0.10, 0.10, 0.11)
	soft.sun_angle_max = 0.0
	sky.sky_material = soft
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.36
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 1.6
	e.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	e.ssao_radius = 0.25
	e.ssao_intensity = 1.6
	env.environment = e
	_view.add_child(env)
	# đèn chính bên trái phía trước, đèn phụ dịu bên phải, hai đèn ven phía sau tách người khỏi nền
	for l: Array in [[Vector3(-1.9, 2.9, 2.7), 3.1, Color(1.0, 0.95, 0.88), true, 38.0], [Vector3(2.6, 1.7, 2.2), 1.0, Color(0.80, 0.88, 1.0), false, 45.0],
			[Vector3(1.9, 2.7, -2.3), 4.2, Color(0.72, 0.86, 1.0), false, 42.0], [Vector3(-2.1, 2.3, -2.2), 2.4, Color(1.0, 0.86, 0.72), false, 42.0]]:
		var s := SpotLight3D.new()
		s.light_energy = l[1]
		s.light_color = l[2]
		s.shadow_enabled = l[3]
		s.shadow_blur = 1.6
		s.light_size = 0.12 if l[3] else 0.0
		s.spot_range = 9.0
		s.spot_angle = l[4]
		s.spot_attenuation = 0.8
		_view.add_child(s)
		s.look_at_from_position(l[0], Vector3(0, 0.95, 0))
	# sàn cong liền phông
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof: Array[Vector2] = [Vector2(0, 0), Vector2(1.0, 0), Vector2(2.2, 0), Vector2(4.2, 0)]
	for i in 9:
		var a := PI / 2.0 * i / 8.0
		prof.append(Vector2(6.4 + 2.2 * sin(a), 2.2 - 2.2 * cos(a)))
	prof.append(Vector2(8.6, 7.0))
	var n := 48
	for i in prof.size():
		for j in n + 1:
			var a := TAU * j / n
			var p := prof[i]
			var d := prof[mini(i + 1, prof.size() - 1)] - prof[maxi(i - 1, 0)]
			st.set_normal(Vector3(-sin(a) * d.y, d.x, -cos(a) * d.y).normalized())
			var dark := clampf(1.0 - p.x / 7.5, 0.12, 1.0) * clampf(1.0 - p.y / 7.0, 0.2, 1.0)
			st.set_color(Color(dark, dark, dark))
			st.add_vertex(Vector3(sin(a) * p.x, p.y, cos(a) * p.x))
	for i in prof.size() - 1:
		for j in n:
			var q := i * (n + 1) + j
			for k in [q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1]:
				st.add_index(k)
	var room := MeshInstance3D.new()
	room.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.30, 0.325, 0.37)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.62
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	room.material_override = m
	_view.add_child(room)
	camera = Camera3D.new()
	camera.fov = 26.0
	camera.near = 0.05
	camera.far = 30.0
	_view.add_child(camera)


## Động tác lấy của nhân vật trong game, để xem quần áo, tóc lúc cử động.
static func library() -> AnimationLibrary:
	var src: Node = (load("res://characters/player.glb") as PackedScene).instantiate()
	var lib: AnimationLibrary = (src.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library("").duplicate()
	src.free()
	for f in ["res://characters/move.res", "res://characters/animations/them.res"]:
		if not ResourceLoader.exists(f):
			continue
		var more: AnimationLibrary = load(f)
		for n in more.get_animation_list():
			if lib.has_animation(n):
				lib.remove_animation(n)
			lib.add_animation(n, more.get_animation(n))
	return lib


func _animate() -> void:
	_anim = AnimationPlayer.new()
	figure.model.add_child(_anim)
	_anim.add_animation_library("", library())
	for c: Array in CLIPS:
		if _anim.has_animation(c[0]):
			var a := _anim.get_animation(c[0]).duplicate() as Animation
			a.loop_mode = Animation.LOOP_LINEAR if a.length > 0.1 else Animation.LOOP_NONE
			_anim.get_animation_library("").remove_animation(c[0])
			_anim.get_animation_library("").add_animation(c[0], a)
	play(clip)


## Ở mục Hình xăm thì cởi bớt quần áo (còn đồ lót) để thấy chỗ xăm; dữ liệu không đổi.
func _shown() -> Dictionary:
	if steps[step][0] != "xam":
		return look
	var bare := look.duplicate()
	bare.clothing = {}
	bare.accessories = {}
	return bare


func play(id: String) -> void:
	clip = id
	if _anim.has_animation(id):
		_anim.play(id, 0.25)


func _process(delta: float) -> void:
	if _dirty:
		_dirty = false
		var had := figure.model
		figure.apply(_shown())
		if figure.model != had:
			_animate()
	_blink -= delta # chớp mắt
	if _blink < 0.24:
		figure.live["chop_mat"] = clampf(1.0 - absf(_blink - 0.12) / 0.10, 0.0, 1.0)
		figure.live_face()
		if _blink < 0.0:
			_blink = randf_range(2.0, 5.5)
	var k := 1.0 - exp(-delta * 7.0)
	if _spin != 0.0:
		_yaw_to += _spin * delta * 130.0
	_yaw = lerpf(_yaw, _yaw_to, k)
	_now[0] = lerpf(_now[0], _aim[0], k)
	_now[1] = lerpf(_now[1], _aim[1], k)
	figure.rotation.y = deg_to_rad(-_yaw)
	var area := Vector2(_view.size)
	var narrow := clampf(1.55 / maxf(area.x / maxf(area.y, 1.0), 0.5), 1.0, 2.0) # cửa sổ hẹp: lùi ra để bảng không che người
	var y: float = _now[0] * figure.tall + figure.lift
	var d: float = _now[1] * narrow
	camera.position = Vector3(0, y + 0.02 * d, d)
	camera.look_at(Vector3(0, y, 0))
	# người đứng giữa phần còn trống giữa hai bảng
	camera.h_offset = (CreatorPanel.RIGHT - CreatorPanel.LEFT) * 0.5 * panel._unit / maxf(get_viewport().get_visible_rect().size.y, 1.0) * 2.0 * d * tan(deg_to_rad(camera.fov * 0.5))


# ---------- nhìn ----------

func aim(view: String) -> void:
	var v: Array = VIEWS.get(view, VIEWS.than)
	_aim = [v[0], v[1]]
	var turn: float = v[2]
	_yaw_to = turn + roundf((_yaw_to - turn) / 360.0) * 360.0


func turn(way: float) -> void:
	_spin = way


func _on_stage_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		if b.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_grab = b.pressed
		elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom(0.88 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.88)
	elif ev is InputEventMouseMotion and _grab:
		var m := ev as InputEventMouseMotion
		_yaw_to -= m.relative.x * 0.45
		_aim[0] = clampf(_aim[0] + m.relative.y * 0.0004 * _aim[1], 0.04, 0.97)


func zoom(by: float) -> void:
	_aim[1] = clampf(_aim[1] * by, 0.6, 5.6)
	if _aim[1] > 4.2: # lùi hết cỡ thì thấy cả người
		_aim[0] = lerpf(_aim[0], 0.455, 0.5)


func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k.keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		_spin = 0.0 if not k.pressed else (-1.0 if k.keycode in [KEY_A, KEY_LEFT] else 1.0)
	elif k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		if panel.asking():
			panel.unask()
		elif step > 0:
			go(step - 1)
		elif _can_quit:
			cancel()
	elif k.pressed and k.keycode == KEY_Z and k.ctrl_pressed:
		undo()
	get_viewport().set_input_as_handled() # phím không lọt xuống game phía sau


# ---------- thay đổi ----------

## Gọi trước khi sửa `look`: nhớ lại để Hoàn tác.
func remember() -> void:
	if _undo.is_empty() or _undo[-1].hash() != look.hash():
		_undo.append(look.duplicate(true))
		if _undo.size() > 60:
			_undo.pop_front()


func touched() -> void:
	_dirty = true


func undo() -> void:
	while not _undo.is_empty():
		var last: Dictionary = _undo.pop_back()
		if last.hash() != look.hash():
			look = last
			touched()
			panel.refresh()
			return


func go(to: int) -> void:
	step = clampi(to, 0, steps.size() - 1)
	aim({"mat": "mat", "toc": "toc"}.get(steps[step][0], "than"))
	touched()
	panel.show_step()


func set_gender(g: String) -> void:
	if g == look.gender:
		return
	remember()
	var fresh := CharLook.fresh(g)
	for k: String in ["name", "skin_color", "eye_color", "hair_color", "body"] + (["tattoos"] if mode == "nguoi" else []): # giữ lại những gì hợp với cả hai
		fresh[k] = look[k]
	look = CharStore.clean(fresh)
	touched()


func shuffle() -> void:
	remember()
	var was := look
	look = CharLook.shuffle(look, "" if steps[step][0] == "gioi" else steps[step][0])
	if mode == "xam": # hình đã xăm giữ nguyên, chỉ gợi ý thêm hình mới
		look.tattoos = (_copy(_from.tattoos) + look.tattoos).slice(0, CharStore.MAX_INK)
	_hold_shop_things(was)
	touched()
	panel.refresh()


## Đặt lại mục đang đứng về mặc định; ở mục Giới tính thì đặt lại cả người.
func reset() -> void:
	remember()
	var was := look.duplicate(true)
	var fresh := CharLook.fresh(look.gender)
	var keys: Array = {"mat": ["face", "face_preset", "skin_color", "eye_color", "brow", "brow_color"], "toc": ["hairstyle", "hair_color", "hair_tip", "beard", "beard_color"],
		"dang": ["body"], "xam": ["tattoos"], "phu_kien": ["accessories"], "quan_ao": ["clothing"]}.get(steps[step][0], fresh.keys())
	for k: String in keys:
		look[k] = _copy(_from[k]) if is_shop() else fresh[k]
	look["name"] = was.name
	_hold_shop_things(was)
	touched()
	panel.refresh()


func confirm() -> void:
	if mode in ["", "nguoi"] and CharStore.tidy_name(look.name) == "":
		look["name"] = CharStore.display_name(look)
	look = CharStore.clean(look)
	if is_shop():
		var cost := StylePrice.total(bill())
		if cost > 0 and Wallet.me != null:
			if not Wallet.me.pay(cost, PAY_FOR[mode]):
				panel.ask() # hiện lại hóa đơn, có dòng báo thiếu tiền
				return
			paid = cost
		if mode == "quan_ao":
			CharStore.add_closet(StylePrice.keys(_from) + StylePrice.keys(look))
	done.emit(look)
	queue_free()


func cancel() -> void:
	done.emit({})
	queue_free()
