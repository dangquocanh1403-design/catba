class_name Player
extends CharacterBody3D
## Nhân vật đi bộ góc nhìn thứ ba. Phím mặc định (đổi được, scripts/keys.gd): WASD chạy bước nhỏ theo hướng camera, giữ Ctrl đi bộ, Shift chạy nhanh, Space nhảy, chuột xoay camera,
## lăn chuột kéo gần/xa. Va chạm với mặt đất, nhà, quảng trường. Xuống nước sâu thì bơi trên mặt nước.

const WALK := 4.2
const STEP_UP := 0.32 # m: gờ, bó vỉa thấp hơn mức này thì tự bước qua, không bị khựng
const RUN := 8.5
const STROLL := 1.6 # giữ Ctrl: đi bộ thong thả
const ACCEL := 22.0 # m/s²: lấy đà và dừng mềm, không bật tắt tức thì
## Tốc độ (m/s) mà bàn chân vừa khớp mặt đất khi phát động tác ở tốc độ gốc.
const STRIDE := {"di": 1.35, "chay_cham": 4.3, "chay": 9.0}
const JUMP := 4.8
const SWIM := 2.4
const GRAVITY := 9.8

var sea_level := -0.25
var terrain: IslandTerrain # để biết mực nước hồ (lake_level_at)
var yaw := 0.0
var pitch := -0.25
var cam_distance := 6.0
var camera: Camera3D
var _arm: Node3D # điểm quay camera, bám theo vai nhân vật có làm mượt
var _probe := SphereShape3D.new()
var _want := 6.0 # khoảng cách cho phép sau khi dò vật cản
var _dist := 6.0
var _smooth_yaw := 0.0
var _smooth_pitch := -0.25
var _body: Node3D
var _captured := false
var _anim: AnimationPlayer
var _lift := 0.0 # phần chiều cao bậc thềm hình người còn chưa bước hết
var _sink := 0.0
var _air := 0.0 # giây đã rời mặt đất
var _jumping := false
var swimming := false
var busy := false # đang mở bảng (cài đặt, balo, bản đồ): không nhận phím đi, chạy, nhảy, không xoay camera
var vitals: Vitals # máu, thể lực, độ no, độ khát (scripts/vitals.gd); null thì chạy nhảy không giới hạn
var riding: Node3D # thuyền (scripts/boat.gd) hoặc xe (scripts/vehicle.gd) đang lái: thuyền, xe đặt vị trí người, ở đây chỉ còn lo camera
var look_age := 99.0 # giây từ lần cuối xoay camera bằng chuột


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.75
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.875
	add_child(col)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.6

	_body = _make_figure()
	add_child(_body)

	_arm = Node3D.new()
	_arm.top_level = true
	add_child(_arm)
	_probe.radius = 0.28
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 30000.0
	camera.fov = 68.0
	_arm.add_child(camera)
	snap_camera()


## Người thật tỉ lệ 1:1 (cao 1,73 m, có xương và 9 động tác), dựng bằng tools/make-player.py. Nguồn: characters/NGUON.md.
func _make_figure() -> Node3D:
	var root := Node3D.new()
	var model: Node3D = (load("res://characters/player.glb") as PackedScene).instantiate()
	model.rotation.y = PI # mô hình nhìn về +Z, nhân vật đi về -Z
	root.add_child(model)
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ["dung", "di", "chay_cham", "chay", "roi", "boi", "boi_dung"]:
		_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.extra_cull_margin = 0.6 # tay chân vung ra ngoài khung hộp lúc đứng
		var m := mi.get_active_material(0) as BaseMaterial3D
		match String(mi.name):
			"toc":
				m.roughness = 0.62
				m.metallic_specular = 0.35
			"da":
				m.metallic_specular = 0.4
				m.rim_enabled = true # viền sáng nhẹ, da bớt cảm giác nhựa
				m.rim = 0.08
				m.rim_tint = 0.7
			"long_may", "long_mi":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anim.play("dung")
	return root


## Chọn động tác theo tốc độ thật, nhịp chân khớp quãng đường để bàn chân không trượt trên mặt đất.
func _animate(delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	var grounded := is_on_floor()
	_air = 0.0 if grounded or swimming else _air + delta
	var sink := 0.0
	if swimming:
		if flat > 0.4:
			_play("boi", 0.35, clampf(flat / SWIM, 0.6, 1.3))
		else:
			_play("boi_dung", 0.4)
			sink = -0.5 # đứng nước: nước ngang vai
	elif _air > 0.0 and (_jumping or _air > 0.18):
		if not (_jumping and _anim.current_animation == "nhay"):
			_play("roi", 0.25)
	elif grounded or _air < 0.18:
		if _jumping and grounded:
			_jumping = false
			if flat < 0.5:
				_play("tiep_dat", 0.08, 1.6)
		if flat > 0.3:
			var gait := "chay" if flat > 6.2 else ("chay_cham" if flat > 2.6 else "di")
			_play(gait, 0.22, clampf(flat / STRIDE[gait], 0.5, 1.6))
		elif _anim.current_animation != "tiep_dat":
			_play("dung", 0.25)
	_sink = lerpf(_sink, sink, minf(1.0, delta * 4.0))
	_lift = lerpf(_lift, 0.0, minf(1.0, delta * 12.0))
	_body.position.y = _sink + _lift
	_body.visible = _dist > 0.85 # camera sát lưng thì ẩn người, khỏi nhìn xuyên trong đầu


func _play(clip: String, blend: float, speed := 1.0) -> void:
	_anim.speed_scale = speed
	if _anim.current_animation == clip:
		return
	# Đổi giữa đi / chạy chậm / chạy nhanh: giữ đúng pha bước chân.
	var phase := -1.0
	if STRIDE.has(clip) and STRIDE.has(_anim.current_animation):
		phase = _anim.current_animation_position / _anim.current_animation_length
	_anim.play(clip, blend)
	if phase >= 0.0:
		_anim.seek(phase * _anim.current_animation_length)


func set_active(on: bool) -> void:
	camera.current = on
	set_physics_process(on)
	set_process_unhandled_input(on)
	if not on:
		_set_captured(false)


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_set_captured(mb.pressed)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_distance = maxf(cam_distance - 0.7, 1.8)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_distance = minf(cam_distance + 0.7, 18.0)
	elif event.is_action_pressed("xoay_chuot"):
		_set_captured(not _captured)
	elif event is InputEventMouseMotion and _captured:
		var mm := event as InputEventMouseMotion
		var turn := Settings.look(mm.relative)
		yaw -= turn.x
		look_age = 0.0
		pitch = clampf(pitch - turn.y, -1.3, 0.6)


func _set_captured(on: bool) -> void:
	_captured = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## Đặt camera ngay vào vị trí đích (khi vừa đổi chỗ), bỏ qua làm mượt.
func snap_camera() -> void:
	if not _arm or not is_inside_tree():
		return
	_smooth_yaw = yaw
	_smooth_pitch = pitch
	_dist = cam_distance
	_want = cam_distance
	_arm.global_position = global_position + Vector3(0, 1.55, 0)
	_arm.rotation = Vector3(pitch, yaw, 0)
	camera.position = Vector3(0, 0, _dist)


func _process(delta: float) -> void:
	if not camera or not camera.current:
		return
	look_age += delta
	var target := global_position + Vector3(0, 1.55, 0)
	if _arm.global_position.distance_to(target) > 12.0:
		snap_camera()
	var k := 1.0 - exp(-delta * 16.0)
	_arm.global_position = _arm.global_position.lerp(target, k)
	var turn := 1.0 - exp(-delta * 24.0)
	_smooth_yaw = lerp_angle(_smooth_yaw, yaw, turn)
	_smooth_pitch = lerpf(_smooth_pitch, pitch, turn)
	_arm.rotation = Vector3(_smooth_pitch, _smooth_yaw, 0)
	# Có vật cản thì thu camera vào ngay; hết vật cản thì lùi ra từ từ.
	_dist = _want if _want < _dist else lerpf(_dist, _want, 1.0 - exp(-delta * 5.0))
	camera.position = Vector3(0, 0, _dist)


## Quét một quả cầu nhỏ từ vai ra phía sau để camera không xuyên nhà, đất.
func _probe_camera() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), _arm.global_position)
	q.motion = _arm.global_basis.z * cam_distance
	q.exclude = [get_rid(), (riding as CollisionObject3D).get_rid()] if riding else [get_rid()]
	var hit := get_world_3d().direct_space_state.cast_motion(q)
	_want = maxf(cam_distance * hit[0], 0.6) if hit.size() > 0 else cam_distance


## Bước qua gờ thấp phía trước (bó vỉa, mép sân): phía trước vướng nhưng cao thêm STEP_UP thì trống và có chỗ đứng.
func _step_up(motion: Vector3) -> void:
	if motion.length() < 0.001:
		return
	var dir := motion.normalized()
	var from := global_transform
	if not test_move(from, dir * maxf(motion.length(), 0.12)):
		return
	var up := Vector3.UP * STEP_UP
	if test_move(from, up):
		return
	# Thử đặt chân xa dần: bước chéo vào góc bậc thì 12 cm chưa đủ để tới mặt bậc phẳng (từng kẹt ở hành lang trường).
	for far: float in [0.12, 0.24, 0.36]:
		var ahead := dir * maxf(motion.length(), far)
		if test_move(from.translated(up), ahead):
			return
		var hit := KinematicCollision3D.new()
		if not test_move(from.translated(up + ahead), -up, hit) or hit.get_normal().y < 0.7:
			continue
		var rise := STEP_UP - hit.get_travel().length()
		# Phía sau chỗ đặt chân phải còn lối đi tiếp; không thì đừng đẩy tới, kẻo nhân vật leo lên bệ cột rồi đứng chôn chân (cổng vòm).
		var clear := not test_move(from.translated(up + ahead + Vector3.UP * rise), dir * (0.3 if far < 0.2 else 0.6))
		if far > 0.12 and not clear:
			return
		if rise > 0.005:
			global_position += Vector3.UP * (rise + 0.005) + (dir * 0.12 if clear else Vector3.ZERO)
			_lift = maxf(_lift - rise, -STEP_UP) # người nhìn thấy nhấc lên dần, không giật
			return


func _physics_process(delta: float) -> void:
	if riding:
		if vitals:
			vitals.tick(delta, false, false)
		_probe_camera()
		return
	var input := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_forward", "move_back"))
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	if dir.length() > 1.0:
		dir = dir.normalized()
	if busy or (vitals and vitals.health <= 0.0): # đang mở bảng, đang ngất
		dir = Vector3.ZERO
	var running := Input.is_action_pressed("chay_nhanh") and (vitals == null or vitals.can_sprint())
	# Bơi khi hông nằm dưới mặt nước.
	var water := sea_level
	if terrain:
		water = maxf(water, terrain.lake_level_at(global_position.x, global_position.z))
	swimming = global_position.y < water - 0.9
	var speed := SWIM if swimming else (RUN if running else (STROLL if Input.is_action_pressed("di_bo") else WALK))
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(dir.x, dir.z) * speed, (ACCEL if is_on_floor() or swimming else ACCEL * 0.4) * delta)
	velocity.x = flat.x
	velocity.z = flat.y
	if swimming:
		velocity.y = (water - 0.9 - global_position.y) * 3.0
	elif is_on_floor():
		velocity.y = -0.5
		if not busy and Input.is_action_pressed("nhay") and (vitals == null or (vitals.can_jump() and vitals.health > 0.0)):
			if vitals:
				vitals.jumped()
			velocity.y = JUMP
			_jumping = true
			_anim.speed_scale = 1.0
			_anim.play("nhay", 0.08)
			_anim.seek(0.25) # bỏ đoạn nhún lấy đà vì người bật lên ngay
	else:
		velocity.y -= GRAVITY * delta
	if is_on_floor() and not swimming and velocity.y <= 0.0:
		_step_up(Vector3(velocity.x, 0, velocity.z) * delta)
	var falling := -velocity.y
	move_and_slide()
	if vitals:
		if is_on_floor() and not swimming:
			vitals.landed(falling)
		vitals.tick(delta, running and not swimming and dir.length() > 0.05, swimming and dir.length() > 0.05)
	_probe_camera()
	# Mặt quay theo hướng đi.
	if dir.length() > 0.05:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 10.0))
	_animate(delta)
