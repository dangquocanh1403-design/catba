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
const TOPPLE := 13.0 # m/s: rơi chừng 8,5 m trở lên mới ngã lăn, thấp hơn thì khuỵu gối rồi đi tiếp
const HEAVY := 7.7 # m/s: tiếp đất mạnh hơn mức này (rơi chừng 3 m) thì khuỵu gối, khựng lại
const CLIMB := Vector2(0.5, 2.05) # m: bậc, tường thấp trong khoảng này thì bám lên được (Space)
const WALL := 7.0 # m/s: chạy hết tốc lực đâm thẳng vào tường thì khựng một nhịp, không ngã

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
var _captured := false # con trỏ đang ẩn, chuột xoay camera; main.gd (_rule_mouse) quyết định
var free_mouse := false # người chơi tự bật con trỏ (Z)
var dragging := false # con trỏ đang hiện mà giữ chuột phải: xoay tạm
var _anim: AnimationPlayer
var _lift := 0.0 # phần chiều cao bậc thềm hình người còn chưa bước hết
var _sink := 0.0
var _air := 0.0 # giây đã rời mặt đất
var _jumping := false
var swimming := false
var busy := false # đang mở bảng (cài đặt, balo, bản đồ): không nhận phím đi, chạy, nhảy, không xoay camera
var vitals: Vitals # máu, thể lực, độ no, độ khát (scripts/vitals.gd); null thì chạy nhảy không giới hạn
var riding: Node3D # thuyền (scripts/boat.gd) hoặc xe (scripts/vehicle.gd) đang lái: thuyền, xe đặt vị trí người, ở đây chỉ còn lo camera
var ragdoll: Ragdoll # thân buông theo vật lý lúc bị văng, ngã (scripts/ragdoll.gd)
var _col: CollisionShape3D
var _reel := 0.0 # giây còn khựng sau cú tiếp đất nặng, đâm tường
var _tumble := 0.0 # giây đang trôi xuống sườn dốc đứng
var _blow := 0.0 # cú va mạnh nhất vừa rồi khi đang ngã
var _blow_wait := 0.0
var _eye := 1.55 # độ cao camera nhìn vào
var _trauma := 0.0 # rung camera 0..1
var _rise := {} # đang bám leo: from, to, t, time, edge
var _grip: RidePose # tay bám mép tường
var look_age := 99.0 # giây từ lần cuối xoay camera bằng chuột


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.75
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.875
	add_child(col)
	_col = col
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
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	_grip = RidePose.new()
	sk.add_child(_grip)
	ragdoll = Ragdoll.new()
	sk.add_child(ragdoll) # nằm sau cùng nên đè lên mọi tư thế khác
	return root


# ---------- ngã, văng, rung ----------

## Người buông theo vật lý với vận tốc `vel`. `from`: xe vừa văng ra (chưa va lại ngay).
var fight: Fight # đánh nhau (scripts/fight.gd), main.gd gắn vào
var padded := 1.0 # phần đau của các cú lăn sau đó; bị xe hất thì nhỏ, vì máu đã trừ theo lực đâm rồi


func fall_down(vel: Vector3, from: CollisionObject3D, spin := Vector3.INF) -> void:
	if riding != null or swimming:
		return
	_stop_climb()
	ragdoll.skip = [get_rid()]
	if spin == Vector3.INF: # tự lộn theo hướng bay
		var flat := Vector3(vel.x, 0, vel.z)
		spin = Vector3.UP.cross(flat.normalized()) * clampf(flat.length() * 0.35, 0.5, 6.0) + Vector3(randf_range(-0.8, 0.8), randf_range(-1.2, 1.2), randf_range(-0.8, 0.8))
	ragdoll.start(vel, spin, from)
	_col.set_deferred("disabled", true)
	velocity = vel
	_jumping = false
	_blow = 0.0
	_blow_wait = 0.0
	_reel = 0.0
	padded = 1.0


func fallen() -> bool:
	return ragdoll != null and ragdoll.falling


## Đứng dậy ngay (dịch chuyển, tỉnh lại ở bệnh viện).
func stand_now() -> void:
	if ragdoll:
		ragdoll.stop()
	_stop_climb()
	_reel = 0.0
	_col.set_deferred("disabled", false)


func shake(power: float) -> void:
	_trauma = clampf(_trauma + power, 0.0, 1.0)


func _fall(delta: float) -> void:
	var dead := vitals != null and vitals.health <= 0.0
	ragdoll.limp = dead
	if not ragdoll.step(delta, get_world_3d().direct_space_state):
		_col.disabled = false
		velocity = Vector3.ZERO
		return
	if ragdoll.rising:
		velocity = Vector3.ZERO
		return
	var at := ragdoll.centre()
	velocity = ragdoll.velocity()
	# Va đập: gom cú mạnh nhất trong một phần tư giây thành một lần đau.
	if ragdoll.struck > Ragdoll.HARD:
		if _blow <= 0.0:
			_blow_wait = 0.22
			Sounds.play("nga", "HanhDong", clampf(ragdoll.struck / 14.0, 0.3, 1.0), randf_range(0.9, 1.1))
			shake(clampf(ragdoll.struck * 0.02, 0.0, 0.5))
		_blow = maxf(_blow, ragdoll.struck * (1.15 if ragdoll.struck_head else 1.0))
	ragdoll.struck = 0.0
	_blow_wait -= delta
	if _blow > 0.0 and _blow_wait <= 0.0:
		if vitals and vitals._grace <= 0.0:
			var ache := pow(_blow - Ragdoll.HARD, 1.35) * 2.0 * padded
			if vitals.in_crash(): # văng khỏi xe, bị xe tông rồi lăn: tính chung với cú đâm
				vitals.knock(ache)
			else:
				vitals.hurt(ache)
		_blow = 0.0
		_blow_wait = 0.4
	if terrain and at.y < terrain.height_at(at.x, at.z) - 8.0 and not is_finite(_floor_under(at, 60.0)): # lọt khỏi bản đồ
		at.y = terrain.surface_at(at.x, at.z) + 1.0
		global_position = at
		stand_now()
		return
	var water := maxf(sea_level, terrain.lake_level_at(at.x, at.z)) if terrain else sea_level
	if at.y < water - 0.45 and terrain and terrain.height_at(at.x, at.z) < water - 0.9: # rơi xuống nước: thành bơi
		global_position = Vector3(at.x, water - 0.9, at.z)
		stand_now()
		velocity = velocity * 0.25
		swimming = true
		return
	var g := _floor_under(at, 1.2)
	global_position = Vector3(at.x, g if is_finite(g) else at.y - 0.12, at.z)
	if ragdoll.resting() and not dead:
		_get_up(at)


func _get_up(at: Vector3) -> void:
	var g := _floor_under(at, 2.5)
	var spot := Vector3(at.x, g if is_finite(g) else at.y - 0.1, at.z)
	_col.disabled = false
	for d: Vector2 in [Vector2.ZERO, Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4), Vector2(0.8, 0.8), Vector2(-0.8, 0.8), Vector2(0.8, -0.8), Vector2(-0.8, -0.8), Vector2(1.4, 0), Vector2(-1.4, 0), Vector2(0, 1.4), Vector2(0, -1.4)]:
		var w := spot + Vector3(d.x, 0, d.y)
		var h := _floor_under(w + Vector3.UP * 0.3, 2.0)
		if is_finite(h) and not test_move(Transform3D(Basis.IDENTITY, Vector3(w.x, h + 0.06, w.z)), Vector3.ZERO):
			spot = Vector3(w.x, h + 0.02, w.z)
			break
	global_position = spot
	_body.global_rotation = Vector3(0, ragdoll.lying_yaw(), 0)
	_body.position = Vector3.ZERO
	ragdoll.rise()
	_anim.stop()
	_play("tiep_dat", 0.0, 0.75)


func _floor_under(at: Vector3, down: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.35, at - Vector3.UP * down, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return -INF if hit.is_empty() else (hit.position as Vector3).y


# ---------- bám leo tường thấp ----------

## Tìm mép bám được ngay trước mặt. Trả về chỗ đứng trên mép, INF nếu không có.
func _ledge(ahead: Vector3) -> Vector3:
	if ahead.length() < 0.1:
		return Vector3.INF
	var dir := ahead.normalized()
	if not test_move(global_transform.translated(Vector3.UP * 0.25), dir * 0.45):
		return Vector3.INF
	var space := get_world_3d().direct_space_state
	for far: float in [0.55, 0.75, 0.95]:
		var top := global_position + dir * far
		var q := PhysicsRayQueryParameters3D.create(top + Vector3.UP * (CLIMB.y + 0.25), top + Vector3.UP * CLIMB.x, 1, [get_rid()])
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.75:
			continue
		var rise := (hit.position as Vector3).y - global_position.y
		if rise < CLIMB.x or rise > CLIMB.y:
			continue
		if test_move(global_transform, Vector3.UP * (rise + 0.08)):
			return Vector3.INF
		var spot := Vector3(top.x, global_position.y + rise + 0.03, top.z)
		if not test_move(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.05), Vector3.ZERO):
			return spot
	return Vector3.INF


func _start_climb(to: Vector3) -> void:
	var way := to - global_position
	var flat := Vector3(way.x, 0, way.z).normalized()
	_rise = {"from": global_position, "to": to, "t": 0.0, "time": 0.42 + way.y * 0.34, "dir": flat}
	_col.disabled = true
	velocity = Vector3.ZERO
	_body.rotation.y = atan2(-flat.x, -flat.z)
	_play("nhay", 0.1, 0.7)
	if vitals:
		vitals.jumped()


func _climb_on(delta: float) -> void:
	_rise.t += delta / float(_rise.time)
	var t: float = _rise.t
	var a: Vector3 = _rise.from
	var b: Vector3 = _rise.to
	var up := smoothstep(0.0, 0.78, t)
	var on := smoothstep(0.55, 1.0, t)
	global_position = Vector3(lerpf(a.x, b.x, on), lerpf(a.y, b.y, up), lerpf(a.z, b.z, on))
	# Tay đặt lên mép cho tới khi người qua khỏi mép.
	var sk := _grip.get_skeleton()
	_grip.frame = sk.global_transform.affine_inverse() * Transform3D(Basis.looking_at(_rise.dir), Vector3(a.x, b.y, a.z) + (_rise.dir as Vector3) * 0.42)
	_grip.hands = [Vector3(0.24, 0.0, 0.0), Vector3(-0.24, 0.0, 0.0)]
	var w := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.72, 0.92, t))
	_grip.w_hands = [w, w]
	_grip.w_feet = [0.005, 0.005]
	if t > 0.6:
		_play("tiep_dat", 0.18, 1.3)
	if t >= 1.0:
		global_position = b
		_stop_climb()
		_play("dung", 0.2)


func _stop_climb() -> void:
	if _rise.is_empty():
		return
	_rise = {}
	_grip.w_hands = [0.0, 0.0]
	_grip.w_feet = [0.0, 0.0]
	_col.disabled = false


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
	elif fight and fight.acting(flat):
		pass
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
			dragging = mb.pressed and (dragging or not _captured)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_distance = maxf(cam_distance - 0.7, 1.8)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_distance = minf(cam_distance + 0.7, 18.0)
	elif event.is_action_pressed("xoay_chuot"):
		free_mouse = not free_mouse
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
	_eye = 1.55
	_arm.global_position = global_position + Vector3(0, 1.55, 0)
	_arm.rotation = Vector3(pitch, yaw, 0)
	camera.position = Vector3(0, 0, _dist)


func _process(delta: float) -> void:
	if not camera or not camera.current:
		return
	look_age += delta
	_eye = lerpf(_eye, 0.75 if fallen() and not ragdoll.rising else 1.55, 1.0 - exp(-delta * 4.0))
	var target := global_position + Vector3(0, _eye, 0)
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
	if _trauma > 0.0 or camera.h_offset != 0.0:
		_trauma = maxf(_trauma - delta * 1.5, 0.0)
		var s := _trauma * _trauma
		var c := Time.get_ticks_msec() * 0.001
		camera.h_offset = s * 0.32 * sin(c * 47.0) * cos(c * 31.0)
		camera.v_offset = s * 0.28 * sin(c * 53.0 + 1.3)
		camera.rotation.z = s * 0.045 * sin(c * 41.0 + 0.7)


## Quét một quả cầu nhỏ từ vai ra phía sau để camera không xuyên nhà, đất.
func _probe_camera() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), _arm.global_position)
	q.motion = _arm.global_basis.z * cam_distance
	q.exclude = ([get_rid(), (riding as CollisionObject3D).get_rid()] if riding else [get_rid()]) + Solids.near(_arm.global_position)
	var hit := get_world_3d().direct_space_state.cast_motion(q)
	_want = maxf(cam_distance * hit[0], 0.6) if hit.size() > 0 else cam_distance


## Va chạm của nhân vật với địa hình. Trả về true nếu vừa ngã.
func _knocks(delta: float, rush: Vector2, falling: float) -> bool:
	if is_on_floor():
		_tumble = 0.0
		if falling > TOPPLE and (vitals == null or vitals._grace <= 0.0): # ngã cao: lăn theo đà
			fall_down(Vector3(rush.x, 1.2, rush.y), null)
			Sounds.play("nga", "HanhDong", 0.9)
			shake(0.45)
			return true
		if falling > HEAVY:
			_reel = remap(falling, HEAVY, TOPPLE, 0.2, 0.7)
			velocity.x *= 0.3
			velocity.z *= 0.3
			_anim.stop()
			_play("tiep_dat", 0.05, 1.2)
			shake(0.18)
			return false
	elif is_on_wall_only() and falling > 5.0 and get_wall_normal().y > 0.15: # trôi xuống sườn dốc đứng: không giữ được chân thì lăn
		_tumble += delta
		if _tumble > 0.8 and falling > 9.0:
			_tumble = 0.0
			fall_down(get_real_velocity() + get_wall_normal() * 1.0, null)
			return true
	if is_on_wall() and rush.length() > WALL and _reel <= 0.0:
		var n := get_wall_normal()
		var into := -(rush.x * n.x + rush.y * n.z)
		if n.y < 0.3 and into > WALL:
			var soft := get_last_slide_collision() != null and get_last_slide_collision().get_collider() is RigidBody3D
			if not soft: # chống tay đứng khựng một nhịp: không ngã, không mất máu
				shake(0.12)
				Sounds.play("nga", "HanhDong", 0.3, 1.3)
				_reel = 0.18
	return false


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
	if fallen():
		_fall(delta)
		_body.visible = _dist > 0.85
		if vitals:
			vitals.tick(delta, false, false)
		_probe_camera()
		return
	if not _rise.is_empty():
		_climb_on(delta)
		if vitals:
			vitals.tick(delta, false, false)
		_probe_camera()
		return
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
	_reel = maxf(_reel - delta, 0.0)
	if _reel > 0.0:
		dir = Vector3.ZERO
	var running := Input.is_action_pressed("chay_nhanh") and (vitals == null or vitals.can_sprint())
	# Bơi khi hông nằm dưới mặt nước.
	var water := sea_level
	if terrain:
		water = maxf(water, terrain.lake_level_at(global_position.x, global_position.z))
	swimming = global_position.y < water - 0.9
	var way := fight.steer(dir, delta) if fight else {"dir": dir, "top": 99.0, "free": true}
	dir = way.dir
	var speed := SWIM if swimming else (RUN if running else (STROLL if Input.is_action_pressed("di_bo") else WALK))
	speed = minf(speed, way.top)
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(dir.x, dir.z) * speed, (ACCEL if is_on_floor() or swimming else ACCEL * 0.4) * delta)
	velocity.x = flat.x
	velocity.z = flat.y
	if swimming:
		velocity.y = (water - 0.9 - global_position.y) * 3.0
	elif is_on_floor():
		velocity.y = -0.5
		if not busy and way.free and Input.is_action_pressed("nhay") and (vitals == null or (vitals.can_jump() and vitals.health > 0.0)):
			var hold := _ledge(dir if dir.length() > 0.1 else -_body.global_basis.z)
			if hold != Vector3.INF:
				_start_climb(hold)
				return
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
	var rush := Vector2(velocity.x, velocity.z)
	var push := fight.slide() if fight else Vector3.ZERO
	velocity += push
	move_and_slide()
	velocity -= push
	if vitals:
		if is_on_floor() and not swimming:
			vitals.landed(falling)
		vitals.tick(delta, running and not swimming and dir.length() > 0.05, swimming and dir.length() > 0.05)
	_probe_camera()
	if not swimming and _knocks(delta, rush, falling):
		return
	# Mặt quay theo hướng đi.
	var aim := fight.facing() if fight else Vector3.ZERO
	if aim != Vector3.ZERO:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-aim.x, -aim.z), minf(1.0, delta * 18.0))
	elif dir.length() > 0.05:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 10.0))
	_animate(delta)
