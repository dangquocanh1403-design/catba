class_name Player
extends CharacterBody3D
## Nhân vật đi bộ góc nhìn thứ ba. Phím mặc định (đổi được, scripts/keys.gd): WASD chạy bước nhỏ theo hướng camera, giữ Ctrl đi bộ, Shift chạy nhanh, Space nhảy, C ngồi, chuột xoay camera,
## lăn chuột kéo gần/xa. Va chạm với mặt đất, nhà, quảng trường. Xuống nước sâu thì bơi trên mặt nước.

const WALK := 4.2
const STEP_UP := 0.32 # m: gờ, bó vỉa thấp hơn mức này thì tự bước qua, không bị khựng
const RUN := 8.5
const STROLL := 1.6 # giữ Ctrl: đi bộ thong thả
const SNEAK := 1.7 # đang ngồi mà đi: khom người bước
const ACCEL := 22.0 # m/s²: nhấc bước đầu tiên, và lúc đánh nhau, bơi
# Chạy có đà (kiểu GTA V): mấy bước đầu nhanh rồi lên tốc độ từ từ, dừng thì trượt thêm một đoạn, rẽ thì đi vòng cung chứ không đổi hướng tức thì.
const PICKUP := 13.0 # m/s²: lấy đà tới tốc độ chạy bước nhỏ
const SPRINT_UP := 6.0 # m/s²: từ chạy bước nhỏ lên chạy nhanh
const BRAKE := 17.0 # m/s²: buông phím thì dừng
const PLANT := 27.0 # m/s²: quay ngược lại lúc chạy nhanh, chống chân hãm
const VEER := Vector2(10.0, 4.8) # rad/s: rẽ nhanh nhất lúc chạy bước nhỏ, lúc chạy nhanh
const ABOUT := 2.1 # rad: đổi hướng gắt hơn mức này là quay ngược
const DRIFT := 4.5 # m/s²: ở trên không chỉ chỉnh hướng được chút ít
## Tốc độ (m/s) mà bàn chân vừa khớp mặt đất khi phát động tác ở tốc độ gốc.
const STRIDE := {"di": 1.35, "chay_cham": 4.2, "chay": 8.5, "ngoi_di": 1.7}
const JUMP := 5.4
const HOP := 12.5 # m/s²: sức hút trong cú nhảy, gọn hơn rơi tự do; bật cao vẫn khoảng 1,17 m
const LOAD := Vector2(0.07, 0.04) # giây nhún lấy đà trước khi bật: đứng yên, đang chạy
const AGAIN := 0.22 # giây chân chạm đất trước khi nhảy tiếp được
const ROLL := 0.80 # giây lộn người khi rơi cao lúc đang chạy
const LOW := 1.18 # m: cao người lúc ngồi
const SWIM := 2.4
const SWIM_FAST := 4.4 # giữ Shift: bơi nhanh, tốn thể lực như chạy nhanh
const GRAVITY := 9.8
const TOPPLE := 13.0 # m/s: rơi chừng 8,5 m trở lên mới ngã lăn, thấp hơn thì khuỵu gối rồi đi tiếp
const HEAVY := 7.7 # m/s: tiếp đất mạnh hơn mức này (rơi chừng 3 m) thì khuỵu gối, khựng lại
const SKIN := 0.004 # m: khe hở giữ với tường, đất. Mức gốc 0,001 m nhỏ hơn sai số tọa độ ở xa thị trấn (Cái Viềng x = -14000), chạm tường là dính
const WEDGED := 0.2 # giây kẹt giữa hai vách dốc, không rơi được nữa thì coi như có chỗ đứng: nhảy ra được
const GIRTH := 0.32 # m: nửa bề ngang người
const TALL := 1.735 # m: đúng bằng người (1,73 m), để lọt cửa thấp như cửa kho đạn pháo đài
const SLIM := 0.15 # m: nghiêng người lách qua khe hẹp giữa hai nhà, hai vách đá
const RESCUE := 2.5 # giây nghiêng người mà vẫn không nhích được thì trở về chỗ đứng thoáng gần nhất
const CLIMB := Vector2(0.5, 2.05) # m: bậc, tường thấp trong khoảng này thì bám lên được (Space)
const HAUL := 5.4 # m tính từ chân lúc ở dưới nước (chân thấp hơn mặt nước 0,9 m): kè kênh cao nhất 4,3 m trên mặt nước vẫn trèo lên được, không bị kẹt dưới kênh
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
var _wedge := 0.0 # giây đang rơi mà không xuống được nữa
var _held := 0 # số khung hình liền nhau đi không được nửa quãng đáng ra phải đi
var _ahead := 0.0 # m đã được đẩy tới trước khi bước lên bậc, trừ dần vào các khung hình sau để không chạy nhanh hơn mức thật
var _slim := false # đang nghiêng người lách khe
var _slim_time := 0.0
var _slim_at := Vector3.ZERO
var _open: Array[Vector3] = [] # vài chỗ đứng thoáng vừa đi qua, mới nhất ở cuối
var _lodged := 0.0 # giây bấm đi mà không nhích được
var _lodged_at := Vector3.ZERO
var _reel := 0.0 # giây còn khựng sau cú tiếp đất nặng, đâm tường
var _tumble := 0.0 # giây đang trôi xuống sườn dốc đứng
var _blow := 0.0 # cú va mạnh nhất vừa rồi khi đang ngã
var _blow_wait := 0.0
var crouching := false # đang ngồi (C)
var feel: MoveFeel # thân ngả theo đà, chùng gối (scripts/move_feel.gd)
var _load := -1.0 # giây còn nhún trước khi bật
var _ground_time := 1.0 # giây đã đứng trên đất
var _roll := 0.0 # giây còn lộn
var _roll_way := Vector3.ZERO
var _skid := 0.0 # giây còn chống chân hãm
var _leap := "" # động tác của cú nhảy này
var _wide := 0.0 # độ góc nhìn mở thêm lúc chạy nhanh
var _dip := 0.0 # camera chùng xuống khi tiếp đất
var _eye := 1.55 # độ cao camera nhìn vào
var _trauma := 0.0 # rung camera 0..1
var _rise := {} # đang bám leo: from, to, t, time, edge
var _shore := Vector3.INF # đang bơi sát chỗ trèo lên được: chỗ sẽ đứng
var _shore_wait := 0.0
var _soaked := false # đang bơi, hoặc đứng dưới nước từ bắp chân trở lên (đáy kênh sát kè nông)
var _grip: RidePose # tay bám mép tường
var gear: SafetyGear # mũ bảo hiểm, dây an toàn (scripts/safety.gd), có từ lần lên xe đầu tiên
var look_age := 99.0 # giây từ lần cuối xoay camera bằng chuột


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = GIRTH
	shape.height = TALL
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = TALL * 0.5
	add_child(col)
	_col = col
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.6
	safe_margin = SKIN

	_body = _make_figure()
	add_child(_body)
	wear(CharStore.load_look()) # phải ở trong cây: hình xăm in bằng khung vẽ riêng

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


## Bộ xương và 9 động tác lấy từ characters/player.glb (tools/make-player.py); thân, tóc, quần áo theo nhân vật người chơi tạo (scripts/character_creator). Nguồn: characters/NGUON.md.
func _make_figure() -> Node3D:
	var root := Node3D.new()
	var model: Node3D = (load("res://characters/player.glb") as PackedScene).instantiate()
	model.rotation.y = PI # mô hình nhìn về +Z, nhân vật đi về -Z
	root.add_child(model)
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	# Chạy, nhảy lúc chạy, lộn, phanh, ngồi: characters/move.res (tools/make-move-anims.gd); "chay", "chay_cham" thay bản cũ cùng tên.
	var moves: AnimationLibrary = load("res://characters/move.res")
	var lib: AnimationLibrary = _anim.get_animation_library("").duplicate()
	for n in moves.get_animation_list():
		if lib.has_animation(n):
			lib.remove_animation(n)
		lib.add_animation(n, moves.get_animation(n))
	_anim.remove_animation_library("")
	_anim.add_animation_library("", lib)
	for n in ["dung", "di", "roi", "boi", "boi_dung"]:
		_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_anim.play("dung")
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	_model = model
	_bones = sk
	feel = MoveFeel.new()
	sk.add_child(feel)
	_grip = RidePose.new()
	sk.add_child(_grip)
	ragdoll = Ragdoll.new()
	sk.add_child(ragdoll) # nằm sau cùng nên đè lên mọi tư thế khác
	return root


var look := {} # ngoại hình đang mang (CharLook)
var _model: Node3D
var _bones: Skeleton3D


## Mặc ngoại hình lên người đang chơi: lúc vào game và mỗi khi sửa xong nhân vật. Bộ xương, động tác giữ nguyên.
func wear(to: Dictionary) -> void:
	look = to
	CharBody.wear(_bones, to)
	_model.position.y = float(_bones.get_meta("nang", 0.0)) # đế giày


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
	_drop_moves()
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
	_drop_moves()
	_reel = 0.0
	_col.set_deferred("disabled", false)


## Bỏ dở cú nhún, lộn, hãm, ngồi: thân người sắp do việc khác giữ (ngã, leo, lên xe, dịch chuyển).
func _drop_moves() -> void:
	_load = -1.0
	_roll = 0.0
	_skid = 0.0
	_set_low(false)
	if feel:
		feel.calm()


# ---------- ngồi ----------

func _set_low(on: bool) -> void:
	if crouching == on:
		return
	crouching = on
	(_col.shape as CapsuleShape3D).height = LOW if on else TALL
	_col.position.y = (LOW if on else TALL) * 0.5


## Phía trên có đủ chỗ để đứng thẳng không (gầm bàn, gầm cầu thang thì không).
func _headroom() -> bool:
	var body := CapsuleShape3D.new()
	body.radius = SLIM if _slim else GIRTH - 0.02
	body.height = TALL - 0.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (TALL * 0.5 + 0.06))
	q.exclude = [get_rid()]
	q.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Bấm C: ngồi xuống, bấm lần nữa (hoặc nhảy, chạy nhanh) thì đứng lên.
func toggle_crouch() -> void:
	if crouching:
		stand_up()
	elif riding == null and not swimming and not fallen() and _rise.is_empty() and is_on_floor() and _roll <= 0.0 and _load < 0.0:
		_set_low(true)


func stand_up() -> bool:
	if crouching and _headroom():
		_set_low(false)
	return not crouching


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
		_blow = maxf(_blow, ragdoll.struck * ((0.75 if gear and gear.helmeted() else 1.15) if ragdoll.struck_head else 1.0))
	ragdoll.struck = 0.0
	_blow_wait -= delta
	if _blow > 0.0 and _blow_wait <= 0.0:
		if vitals and vitals._grace <= 0.0:
			var ache := pow(maxf(_blow - Ragdoll.HARD, 0.0), 1.35) * 2.0 * padded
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
	var fars: Array[float] = [0.55, 0.75, 0.95]
	var tops: Array[float] = [CLIMB.y]
	if _soaked:
		fars.append_array([1.2, 1.45])
		tops.append_array([3.1, HAUL]) # dò từ thấp lên để mái che phía trên không chắn mất mép bến
	for high: float in tops:
		for far: float in fars:
			var top := global_position + dir * far
			var q := PhysicsRayQueryParameters3D.create(top + Vector3.UP * (high + 0.25), top + Vector3.UP * CLIMB.x, 1, [get_rid()])
			var hit := space.intersect_ray(q)
			if hit.is_empty() or (hit.normal as Vector3).y < 0.75:
				continue
			var rise := (hit.position as Vector3).y - global_position.y
			if rise < CLIMB.x or rise > high:
				continue
			if test_move(global_transform, Vector3.UP * (rise + 0.08)):
				return Vector3.INF
			var spot := Vector3(top.x, global_position.y + rise + 0.03, top.z)
			if not test_move(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.05), Vector3.ZERO):
				return spot
	return Vector3.INF


## Bơi sát kè, bến, tảng đá: Space thì trèo lên (main.gd hiện dòng nhắc này).
func prompt() -> String:
	return Keys.text("nhay") + ": TRÈO LÊN BỜ" if _soaked and _shore != Vector3.INF and _rise.is_empty() else ""


## Lan can, gờ chắn ngay trên mép: phải nhấc người qua. Trả về độ cao thêm so với chỗ đứng.
func _rail(to: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var over := 0.0
	for h: float in [0.3, 0.6, 0.95]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(global_position.x, to.y + h, global_position.z), to + Vector3.UP * h, 1, [get_rid()])
		q.hit_back_faces = true
		if not space.intersect_ray(q).is_empty():
			over = h + 0.12
	return over


func _start_climb(to: Vector3) -> void:
	var way := to - global_position
	var flat := Vector3(way.x, 0, way.z).normalized()
	_rise = {"from": global_position, "to": to, "t": 0.0, "time": 0.42 + way.y * 0.34, "dir": flat, "over": _rail(to) if _soaked else 0.0}
	_shore = Vector3.INF
	_col.disabled = true
	_drop_moves()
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
	global_position = Vector3(lerpf(a.x, b.x, on), lerpf(a.y, b.y + float(_rise.over), up) - float(_rise.over) * smoothstep(0.86, 1.0, t), lerpf(a.z, b.z, on))
	# Tay đặt lên mép cho tới khi người qua khỏi mép.
	var sk := _grip.get_skeleton()
	_grip.frame = sk.global_transform.affine_inverse() * Transform3D(Basis.looking_at(_rise.dir), Vector3(a.x, minf(b.y, global_position.y + 1.85), a.z) + (_rise.dir as Vector3) * 0.42)
	# Kè cao quá tầm với: hai tay thay nhau bám lên mặt tường cho tới khi nắm được mép.
	var pull := sin(global_position.y * 4.5) * 0.2 * smoothstep(1.85, 2.15, b.y - global_position.y)
	_grip.hands = [Vector3(0.24, pull, 0.0), Vector3(-0.24, -pull, 0.0)]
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
	var grounded := is_on_floor() or _wedge > WEDGED
	_air = 0.0 if grounded or swimming else _air + delta
	var sink := 0.0
	if swimming:
		if flat > 0.4:
			_play("boi", 0.35, clampf(flat / SWIM, 0.6, 1.75))
		else:
			_play("boi_dung", 0.4)
			sink = -0.5 # đứng nước: nước ngang vai
	elif _roll > 0.0:
		_play("lan", 0.08, _anim.get_animation("lan").length / ROLL)
	elif _air > 0.0 and (_jumping or _air > 0.18):
		if velocity.y < -7.5 and _air > 0.55: # rơi cao: tay quạt, chân đạp
			_play("roi_cao", 0.3, 1.15)
		elif not (_jumping and _anim.current_animation == _leap):
			_play("roi", 0.25)
	elif fight and fight.acting(flat):
		pass
	elif _load >= 0.0:
		pass
	elif _skid > 0.0 and flat > 0.6:
		_play("phanh", 0.09, 1.0)
	elif grounded or _air < 0.18:
		if _jumping and grounded:
			_jumping = false
			if flat < 0.5 and not crouching:
				_play("tiep_dat", 0.08, 2.2)
		if crouching:
			if flat > 0.25:
				_play("ngoi_di", 0.22, clampf(flat / STRIDE["ngoi_di"], 0.5, 1.6))
			else:
				_play("ngoi", 0.25)
		elif flat > 0.3:
			# Đi, chạy bước nhỏ, chạy nhanh: ngưỡng lên cao hơn ngưỡng xuống để không đổi qua đổi lại.
			var now := _anim.current_animation
			var gait := "chay" if flat > (5.6 if now == "chay" else 6.2) else ("chay_cham" if flat > (2.2 if now in ["chay_cham", "chay"] else 2.6) else "di")
			_play(gait, 0.25 if now != "lan" else 0.16, clampf(flat / STRIDE[gait], 0.5, 1.6))
		elif _anim.current_animation == "phanh" or _anim.current_animation == "tiep_dat":
			pass # để người đứng thẳng lại cho hết động tác
		else:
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
	if STRIDE.has(clip) and STRIDE.has(_anim.current_animation) and _anim.current_animation_length > 0.0:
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
	elif event.is_action_pressed("ngoi") and not event.is_echo():
		if riding == null and (vitals == null or vitals.health > 0.0):
			toggle_crouch()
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
	var low := 0.75 if fallen() and not ragdoll.rising else (1.05 if crouching or _roll > 0.15 else 1.55)
	_eye = lerpf(_eye, low, 1.0 - exp(-delta * (4.0 if low < 1.0 else 7.0)))
	if riding == null: # chạy nhanh thì góc nhìn mở ra một chút (lái xe tự lo góc nhìn riêng: vehicle.gd)
		var rush := Vector2(velocity.x, velocity.z).length() if not fallen() else 0.0
		var wide := 6.0 * smoothstep(WALK + 0.6, RUN, rush)
		if absf(wide - _wide) > 0.01 or _wide > 0.0:
			_wide = lerpf(_wide, wide, 1.0 - exp(-delta * 3.5))
			if _wide < 0.02 and wide == 0.0:
				_wide = 0.0
			camera.fov = Settings.number("goc_nhin") + _wide
	else:
		_wide = 0.0
	_dip = lerpf(_dip, 0.0, 1.0 - exp(-delta * 7.0))
	var target := global_position + Vector3(0, _eye - _dip, 0)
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
	q.exclude = ([get_rid(), ((riding as BusRide).bus if riding is BusRide else ((riding as BackSeat).car if riding is BackSeat else riding as CollisionObject3D)).get_rid()] if riding else [get_rid()]) + Solids.near(_arm.global_position) + ((riding as GymVisit).skip if riding is GymVisit else [])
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
		if falling > HEAVY and rush.length() > 3.4 and not crouching: # đang có đà: lộn một vòng rồi chạy tiếp
			_roll = ROLL
			_roll_way = Vector3(rush.x, 0, rush.y).normalized()
			_jumping = false
			_body.rotation.y = atan2(-_roll_way.x, -_roll_way.z)
			_anim.stop(true)
			_play("lan", 0.06, _anim.get_animation("lan").length / ROLL)
			Sounds.play("nga", "HanhDong", 0.45, 1.15)
			_puff(0.8)
			_dip = 0.12
			shake(0.2)
			return false
		if falling > HEAVY:
			_reel = remap(falling, HEAVY, TOPPLE, 0.2, 0.7)
			velocity.x *= 0.3
			velocity.z *= 0.3
			_anim.stop()
			_play("tiep_dat", 0.05, 1.2)
			_puff(1.0)
			_dip = 0.2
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


## Vận tốc ngang của nhịp này. `want`: vận tốc muốn đạt.
func _drive(v: Vector2, want: Vector2, delta: float, ground: bool) -> Vector2:
	var s := v.length()
	var t := want.length()
	if not ground:
		if t < 0.1: # buông phím giữa không trung: vẫn bay tới theo đà
			return v
		return v.move_toward(want.normalized() * (maxf(t, s) if v.dot(want) > 0.0 else t), DRIFT * delta)
	if t < 0.05:
		if s > 6.0 and _skid <= 0.0:
			_brake(0.36)
		return v.move_toward(Vector2.ZERO, BRAKE * delta)
	if s < 1.2:
		return v.move_toward(want, ACCEL * delta)
	var turn := v.angle_to(want)
	if absf(turn) > ABOUT:
		if s > 5.0 and _skid <= 0.0:
			_brake(0.34)
		return v.move_toward(want, PLANT * delta)
	# Rẽ: chạy càng nhanh vòng càng rộng, rẽ gắt thì chậm lại.
	var most := lerpf(VEER.x, VEER.y, smoothstep(WALK, RUN, s)) * delta
	var goal := t * (1.0 - 0.3 * clampf((absf(turn) - 0.35) / 1.4, 0.0, 1.0))
	s = move_toward(s, goal, (PICKUP if s < WALK else SPRINT_UP) * delta if goal > s else BRAKE * 0.6 * delta)
	return want.normalized().rotated(-turn + clampf(turn, -most, most)) * s


## Chống chân hãm lúc đang chạy nhanh.
func _brake(time: float) -> void:
	_skid = time
	if _anim.current_animation == "phanh":
		_anim.stop(true)
	_puff(0.45)


## Bụi dưới chân: cát, đất thì có, đường nhựa và sân lát thì gần như không.
func _puff(power: float) -> void:
	var kind := Sounds.under()
	if kind == "cat":
		Smash.dust(global_position + Vector3.UP * 0.08, power * 0.5, Color(0.80, 0.72, 0.56, 0.4))
	elif kind == "co":
		Smash.dust(global_position + Vector3.UP * 0.08, power * 0.35, Color(0.50, 0.44, 0.33, 0.28))
	elif power > 0.7:
		Smash.dust(global_position + Vector3.UP * 0.08, power * 0.2, Color(0.62, 0.60, 0.57, 0.16))


func _launch(rush: float) -> void:
	_load = -1.0
	velocity.y = JUMP
	_jumping = true
	_leap = "nhay"
	if rush > 2.6: # bật bằng chân đang ở sau, chân kia co lên trước
		var phase := _anim.current_animation_position / _anim.current_animation_length if STRIDE.has(_anim.current_animation) else 0.0
		_leap = "nhay_chay_p" if phase < 0.42 or phase > 0.92 else "nhay_chay_t"
		_anim.speed_scale = 1.15
		_anim.play(_leap, 0.1)
		_anim.seek(0.0)
	else:
		_anim.speed_scale = 1.0
		_anim.play("nhay", 0.08)
		_anim.seek(0.25) # đoạn nhún đã diễn ra trong lúc chờ bật


## Bước qua gờ thấp phía trước (bó vỉa, mép sân): phía trước vướng nhưng cao thêm STEP_UP thì trống và có chỗ đứng.
func _step_up(motion: Vector3) -> void:
	if motion.length() < 0.001:
		return
	if _ahead > 0.25: # đã đi trước nhiều quá (sườn dốc sát mức leo được), trả bớt rồi mới bước tiếp
		return
	var dir := motion.normalized()
	var from := global_transform
	var bump := KinematicCollision3D.new()
	if not test_move(from, dir * maxf(motion.length(), 0.12), bump, 0.001, false, 6):
		return
	var steep := false
	for i in bump.get_collision_count():
		steep = steep or bump.get_normal(i).y < cos(floor_max_angle)
	if not steep and _held < 1: # dốc đi lên được mà không bị khựng, move_and_slide tự lo; bước ở đây thì mỗi khung hình được đẩy thêm 12 cm, chạy nhanh gấp đôi
		return
	for lift: float in [STEP_UP, STEP_UP * 0.8, STEP_UP * 0.65]: # cửa thấp mà có bậc: nhấc cao quá thì cộc đầu, thử nhấc thấp hơn
		if _step_onto(dir, motion.length(), lift):
			return


## Thử nhấc chân cao `lift` rồi đặt xuống phía trước. false: vướng, nên thử mức thấp hơn.
func _step_onto(dir: Vector3, length: float, lift: float) -> bool:
	var from := global_transform
	var up := Vector3.UP * lift
	if test_move(from, up):
		return false
	# Thử đặt chân xa dần: bước chéo vào góc bậc thì 12 cm chưa đủ để tới mặt bậc phẳng (từng kẹt ở hành lang trường).
	for far: float in [0.12, 0.24, 0.36]:
		var ahead := dir * maxf(length, far)
		if test_move(from.translated(up), ahead):
			return false
		var hit := KinematicCollision3D.new()
		if not test_move(from.translated(up + ahead), -up, hit) or hit.get_normal().y < cos(floor_max_angle):
			continue
		var rise := lift - hit.get_travel().length()
		# Phía sau chỗ đặt chân phải còn lối đi tiếp; không thì đừng đẩy tới, kẻo nhân vật leo lên bệ cột rồi đứng chôn chân (cổng vòm).
		var clear := not test_move(from.translated(up + ahead + Vector3.UP * rise), dir * (0.3 if far < 0.2 else 0.6))
		if far > 0.12 and not clear:
			return true
		if rise > 0.005:
			global_position += Vector3.UP * (rise + 0.005) + (dir * 0.12 if clear else Vector3.ZERO)
			if clear:
				_ahead += 0.12
			_lift = maxf(_lift - rise, -STEP_UP) # người nhìn thấy nhấc lên dần, không giật
			return true
	return true


## Di chuyển có gỡ dính. Bộ va chạm của Godot thỉnh thoảng khóa cứng một vật nằm sát rạt mặt đất, tường: mọi hướng đều báo vướng,
## kể cả hướng rời khỏi mặt đang chạm, nên nhân vật nhảy lên là treo giữa không trung. Gặp cảnh đó thì tách người ra vài milimét rồi đi lại ngay trong khung hình này.
func _move(delta: float) -> void:
	var want := velocity
	var from := global_position
	move_and_slide()
	if want.length() < 0.3 or global_position.distance_to(from) > want.length() * delta * 0.1:
		return
	var away: Array[Vector3] = []
	var sum := Vector3.ZERO
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if not away.any(func(a: Vector3) -> bool: return a.dot(n) > 0.99):
			away.append(n)
			sum += n
	if away.size() > 1 and sum.length() > 0.1:
		away.push_front(sum.normalized())
	if away.is_empty():
		away.append(Vector3.UP)
	# Các mặt đang chạm không mặt nào chắn hướng đi (đứng trên sàn phẳng mà bị khóa): đi thẳng nếu phía trước trống.
	var flat := Vector3(want.x, 0, want.z)
	if flat.length() > 0.3 and not away.any(func(n: Vector3) -> bool: return flat.normalized().dot(n) < -0.1):
		if not test_move(global_transform, flat * delta):
			global_position += flat * delta
			velocity = want
			return
	for n in away:
		if _free(global_transform, n): # rời được mặt đang chạm: chỉ là tường thật chặn trước mặt, không phải dính
			return
	for off: float in [0.005, 0.01, 0.02, 0.04]:
		for n in away:
			if _free(global_transform.translated(n * off), n):
				global_position += n * off
				velocity = want
				move_and_slide()
				return
	_squeeze(true) # kẹp thật giữa hai mặt


func _squeeze(on: bool) -> void:
	if on == _slim:
		return
	_slim = on
	_slim_time = 0.0
	_slim_at = global_position
	(_col.shape as CapsuleShape3D).radius = SLIM if on else GIRTH


## Rơi vào khe hẹp hơn thân người: nghiêng người lách ra, hết khe thì đứng thẳng lại. Khe kín hai đầu thì về chỗ thoáng vừa đi qua.
func _narrow(delta: float, trying: bool) -> void:
	_unwall(delta, trying)
	if not _slim:
		if _wedge > WEDGED:
			_squeeze(true)
		elif is_on_floor() and (_open.is_empty() or _open[-1].distance_to(global_position) > 1.5):
			_open.append(global_position)
			if _open.size() > 4:
				_open.pop_front()
		return
	var body := CapsuleShape3D.new()
	body.radius = GIRTH
	body.height = LOW if crouching else TALL
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (body.height * 0.5 + 0.12))
	q.exclude = [get_rid()]
	q.collision_mask = collision_mask
	if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		_squeeze(false)
		return
	if global_position.distance_to(_slim_at) > 0.4:
		_slim_at = global_position
		_slim_time = 0.0
	elif trying:
		_slim_time += delta
	if _slim_time > RESCUE:
		_slim_time = 0.0
		while not _open.is_empty():
			var spot: Vector3 = _open.pop_back()
			var gap := spot.distance_to(global_position)
			if gap > 1.0 and gap < 40.0:
				global_position = spot + Vector3.UP * 0.05
				velocity = Vector3.ZERO
				_squeeze(false)
				return


## Người lọt hẳn vào trong tường (hiếm, 1 trong 2000 lượt thử): bấm đi mà không nhích được và thân đang chồng lên tường thì đưa ra chỗ trống gần nhất.
func _unwall(delta: float, trying: bool) -> void:
	if not trying or swimming or global_position.distance_to(_lodged_at) > 0.15:
		_lodged = 0.0
		_lodged_at = global_position
		return
	_lodged += delta
	if _lodged < 1.2:
		return
	_lodged = 0.0
	if not test_move(global_transform.translated(Vector3.UP * 0.02), Vector3.ZERO):
		return
	for far: float in [0.4, 0.8, 1.2, 1.8, 2.5]:
		for k in 8:
			var w := global_position + Vector3(far, 0, 0).rotated(Vector3.UP, TAU * k / 8.0)
			var h := _floor_under(w + Vector3.UP * 0.3, 1.5)
			if is_finite(h) and absf(h - global_position.y) < 1.2 and not test_move(Transform3D(Basis.IDENTITY, Vector3(w.x, h + 0.05, w.z)), Vector3.ZERO):
				global_position = Vector3(w.x, h + 0.03, w.z)
				velocity = Vector3.ZERO
				return


func _free(at: Transform3D, dir: Vector3) -> bool:
	var hit := KinematicCollision3D.new()
	return not test_move(at, dir * 0.06, hit, SKIN) or hit.get_travel().dot(dir) > 0.03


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
		if crouching or feel.drop != 0.0 or feel.side != 0.0 or feel.ahead != 0.0 or feel.twist != 0.0:
			_drop_moves()
		if vitals:
			vitals.tick(delta, riding.get("straining") == true, false) # đạp xe nước rút tốn sức như chạy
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
	if crouching and (running and dir.length() > 0.05 or swimming or fight and (fight.guarding or fight._busy > 0.0)): # chạy nhanh, bơi, đánh nhau thì đứng lên
		stand_up()
	if _roll > 0.0:
		_roll -= delta
		if not is_on_floor() and _roll < ROLL - 0.2 and velocity.y < -3.0: # lăn khỏi mép
			_roll = 0.0
		dir = _roll_way
	_skid = maxf(_skid - delta, 0.0)
	# Bơi khi hông nằm dưới mặt nước.
	var water := sea_level
	if terrain:
		water = maxf(water, terrain.lake_level_at(global_position.x, global_position.z))
	swimming = global_position.y < water - 0.9
	_soaked = global_position.y < water - 0.3
	var way := fight.steer(dir, delta) if fight else {"dir": dir, "top": 99.0, "free": true}
	dir = way.dir
	var speed := (SWIM_FAST if running else SWIM) if swimming else (RUN if running else (STROLL if Input.is_action_pressed("di_bo") else WALK))
	if crouching:
		speed = SNEAK
	elif _roll > 0.0:
		speed = 5.2
	speed = minf(speed, way.top)
	var flat := Vector2(velocity.x, velocity.z)
	if swimming or float(way.top) < 90.0 or not way.free: # bơi, đánh nhau: đổi hướng ngay như cũ
		flat = flat.move_toward(Vector2(dir.x, dir.z) * speed, ACCEL * delta)
	else:
		flat = _drive(flat, Vector2(dir.x, dir.z) * speed, delta, is_on_floor() or _wedge > WEDGED)
	velocity.x = flat.x
	velocity.z = flat.y
	if _soaked and (swimming or is_on_floor()):
		_shore_wait -= delta
		if _shore_wait <= 0.0: # dò chỗ trèo lên 10 lần mỗi giây
			_shore_wait = 0.1
			_shore = _ledge(dir if dir.length() > 0.1 else -_body.global_basis.z)
		if _shore != Vector3.INF and not busy and way.free and _roll <= 0.0 and Input.is_action_pressed("nhay") and (vitals == null or vitals.health > 0.0):
			_start_climb(_shore)
			return
	elif not _soaked:
		_shore = Vector3.INF
	if swimming:
		velocity.y = (water - 0.9 - global_position.y) * 3.0
		_load = -1.0
	elif is_on_floor() or _wedge > WEDGED:
		velocity.y = -0.5
		_ground_time += delta
		if _load >= 0.0:
			_load -= delta
			if _load < 0.0:
				_launch(flat.length())
		elif not busy and way.free and _roll <= 0.0 and Input.is_action_pressed("nhay") and (vitals == null or (vitals.can_jump() and vitals.health > 0.0)):
			if crouching: # đang ngồi thì Space là đứng lên
				if stand_up():
					_ground_time = -0.15
			else:
				var hold := _ledge(dir if dir.length() > 0.1 else -_body.global_basis.z)
				if hold != Vector3.INF:
					_start_climb(hold)
					return
				if _ground_time > AGAIN:
					if vitals:
						vitals.jumped()
					_load = LOAD.x if flat.length() < 2.0 else LOAD.y
					if flat.length() < 2.0:
						_play("nhay", 0.07, 1.6)
	else:
		if _load >= 0.0: # vừa nhún thì hụt chân khỏi mép: bật luôn
			_launch(flat.length())
		_ground_time = 0.0
		velocity.y -= (HOP if _jumping and velocity.y > -JUMP else GRAVITY) * delta
	if is_on_floor() and not swimming and velocity.y <= 0.0:
		_step_up(Vector3(velocity.x, 0, velocity.z) * delta)
	var falling := -velocity.y
	var rush := Vector2(velocity.x, velocity.z)
	var push := fight.slide() if fight else Vector3.ZERO
	velocity += push
	var height := global_position.y
	var pay := 0.0 # phần tốc độ ngang giữ lại để trả chỗ đã đi trước ở bậc
	if _ahead > 0.0:
		pay = minf(clampf(_ahead * 3.0, 0.25, 0.6), _ahead / maxf(rush.length() * delta, 0.001))
		_ahead = maxf(_ahead - pay * rush.length() * delta, 0.0) if rush.length() > 0.3 else 0.0
		velocity.x *= 1.0 - pay
		velocity.z *= 1.0 - pay
	var foot := global_position
	var flying := not is_on_floor()
	_move(delta)
	if flying and is_on_floor() and not swimming and falling > 2.0: # vừa tiếp đất
		feel.hit(falling * (0.15 if rush.length() < 0.5 else 1.0)) # đứng yên thì động tác tiếp đất đã khuỵu gối sẵn
		_dip = maxf(_dip, clampf((falling - 3.0) * 0.022, 0.0, 0.14))
		if falling > 5.0:
			_puff(clampf(falling * 0.08, 0.3, 0.7))
	_held = _held + 1 if Vector2(global_position.x - foot.x, global_position.z - foot.z).length() < rush.length() * (1.0 - pay) * delta * 0.5 else 0
	if pay > 0.0:
		velocity.x /= 1.0 - pay
		velocity.z /= 1.0 - pay
	velocity -= push
	# Kẹt giữa hai vách dốc: rơi mà không xuống được.
	_wedge = _wedge + delta if not is_on_floor() and not swimming and falling >= 0.5 and height - global_position.y < 0.002 else 0.0
	if _wedge > WEDGED:
		falling = 0.0
	_narrow(delta, dir.length() > 0.05 or Input.is_action_pressed("nhay"))
	if vitals:
		if is_on_floor() and not swimming:
			vitals.landed(falling)
		vitals.tick(delta, running and dir.length() > 0.05, swimming and dir.length() > 0.05)
	_probe_camera()
	if not swimming and _knocks(delta, rush, falling):
		return
	# Mặt quay theo hướng đi.
	var aim := fight.facing() if fight else Vector3.ZERO
	if aim != Vector3.ZERO:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-aim.x, -aim.z), minf(1.0, delta * 18.0))
	elif dir.length() > 0.05 and _roll <= 0.0:
		# Chạy có đà thì mặt theo hướng thật đang chạy, đầu và vai quay trước (feel); đứng hoặc đi chậm thì quay thẳng về hướng bấm.
		var go := Vector2(velocity.x, velocity.z)
		var face := atan2(-dir.x, -dir.z)
		if go.length() > 2.6 and absf(go.angle_to(Vector2(dir.x, dir.z))) < ABOUT:
			face = lerp_angle(atan2(-go.x, -go.y), face, 0.3)
		if _skid <= 0.0 and is_on_floor():
			_body.rotation.y = lerp_angle(_body.rotation.y, face, 1.0 - exp(-delta * 13.0))
		elif not is_on_floor(): # trên không chỉ xoay người chút ít
			_body.rotation.y = lerp_angle(_body.rotation.y, face, 1.0 - exp(-delta * 3.0))
	feel.tick(delta, Vector2(velocity.x, velocity.z), _body.rotation.y, dir if aim == Vector3.ZERO and _roll <= 0.0 else Vector3.ZERO, is_on_floor() and not swimming)
	_animate(delta)
