class_name BackSeat
extends Node3D
## Một người ngồi hàng ghế sau (v104): người chơi hoặc NPC. Đi tới cửa sau, mở cửa, ngồi vào, đóng cửa; xuống thì làm ngược lại.
## Là nút con của chiếc xe, nằm trong `Vehicle.guests`. Với người chơi thì `player.riding` là nút này.
## Gọi từ ngoài qua Vehicle: take_guest (người chơi), seat_npc / let_off / unseat_npc (NPC).

enum {COMING, ENTERING, SEATED, LEAVING}
const CAR_TIME := 1.75 # giây lên, xuống
const BIKE_TIME := 1.35
const LOST := 15.0 # m: xe chạy mất khi khách còn đang đi tới

## Ô tô, hệ xe. rows: [z của hông, các x của chỗ ngồi]; gate: z chỗ đứng trước cửa sau; slide: cửa lùa bên phải. Cao hông và sàn lấy theo ghế lái.
const CARS := {
	"oto_gam_cao": {"gate": 0.90, "rows": [[1.02, [0.38, -0.38]]]},
	"oto_bon_cua": {"gate": 0.92, "rows": [[1.04, [0.38, -0.38]]]},
	"oto_nho": {"gate": 0.88, "rows": [[0.95, [0.34, -0.34]]]},
	"oto_taxi": {"gate": 0.90, "rows": [[1.05, [0.38, -0.38]]]},
	"oto_ban_tai": {"gate": 0.64, "rows": [[0.70, [0.40, -0.40]]]},
	"xe_16_cho": {"gate": 0.10, "slide": true, "rows": [[-0.06, [0.06, -0.56]], [0.77, [0.06, -0.56]], [1.60, [0.06, -0.56]], [2.43, [0.42, -0.10, -0.62]]]},
	"xe_dien": {"rows": [[-0.29, [0.40, -0.40]], [0.53, [0.40, -0.40]], [1.36, [0.40, -0.40]]]},
}

var car: Vehicle
var seat := 0
var body: Node3D
var player: Player # null: NPC
var phase := COMING
var speed := 0.0 # cho bản đồ nhỏ, tiếng bánh lăn
var _hips := Vector3.ZERO
var _side := -1.0 # cửa bên nào: -1 trái, 1 phải
var _stand := Transform3D.IDENTITY # hệ xe
var _path: Array = []
var _u := 0.0
var _wants_out := false
var _pose: RidePose
var _anim: AnimationPlayer
var _old_cam := 6.0
var _yaw_was := INF
var _said := ""
var _said_until := 0.0
var _clock := 0.0
var _ticking := false # NPC tự tính vật lý trước khi lên xe
var _hat: Node3D


## Hông của từng chỗ ngồi phía sau, hệ xe. Rỗng: xe không có hàng ghế sau dùng được.
static func places(kind: String) -> Array:
	var spec: Dictionary = Vehicle.KINDS[kind]
	var h: Vector3 = spec.hips
	if spec.bike:
		return [] if spec.has("bb") else [Vector3(0, h.y + 0.05, h.z + 0.40)]
	var out := []
	for r: Array in CARS.get(kind, {"rows": []}).rows:
		for x: float in r[1]:
			out.append(Vector3(x, h.y + (0.02 if kind == "xe_dien" else 0.0), r[0]))
	return out


## Chỗ đứng (hệ xe) để bước vào ghế `i` từ bên `side`.
static func gate(kind: String, i: int, side: float) -> Vector3:
	var spec: Dictionary = Vehicle.KINDS[kind]
	var h: Vector3 = places(kind)[i]
	if spec.bike:
		return Vector3(side * 0.66, 0, h.z)
	return Vector3(side * (float(spec.half.x) + 0.48), 0, float(CARS[kind].get("gate", h.z - 0.22)))


## Bên có cửa của ghế, bên gần ghế đứng trước.
static func sides(kind: String, i: int) -> Array:
	if Vehicle.KINDS[kind].bike:
		return [-1.0, 1.0]
	if CARS[kind].has("slide"):
		return [1.0]
	var s := signf((places(kind)[i] as Vector3).x)
	return [s, -s]


func board(v: Vehicle, who: Node3D, at: int, walk_in: bool) -> void:
	car = v
	body = who
	player = who as Player
	seat = at
	_hips = places(v.kind)[at]
	process_priority = -4 # sau xe, trước camera
	_side = sides(v.kind, at)[0]
	for s: float in sides(v.kind, at): # bên này vướng tường thì vào cửa bên kia
		if v.free_spot(gate(v.kind, at, s), _rids()) != Vector3.INF:
			_side = s
			break
	var model: Node3D = player._body if player else who
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	_pose = RidePose.new()
	sk.add_child(_pose)
	sk.move_child(_pose, 0)
	if player:
		player.riding = self
		player.velocity = Vector3.ZERO
		player.swimming = false
		_old_cam = player.cam_distance
		player.add_collision_exception_with(v)
		v.add_collision_exception_with(player)
	else:
		_ticking = who.is_physics_processing()
		who.set_physics_process(false)
		if who is Brawler:
			(who as Brawler)._body.rotation = Vector3.ZERO
	if v is TrafficCar: # bác tài đứng chờ khách
		(v as TrafficCar)._cap = 0.0
	if walk_in and who.global_position.distance_to(v.global_position) < LOST:
		_path = v._way_round(who.global_position, gate(v.kind, seat, _side), _rids())
		for i in _path.size():
			_path[i] = v.to_local(_path[i])
	else:
		_settle()


func _rids() -> Array[RID]:
	var out: Array[RID] = [car.get_rid()]
	if body is CollisionObject3D:
		out.append((body as CollisionObject3D).get_rid())
	return out


func forward() -> Vector3:
	return car.forward()


func seated() -> bool:
	return phase == SEATED


## Đang bước lên, bước xuống: xe phải đứng yên.
func moving() -> bool:
	return phase == ENTERING or phase == LEAVING


func say(text: String, seconds := 3.0) -> void:
	_said = text
	_said_until = _clock + seconds


func status() -> String:
	if phase == COMING or phase == ENTERING:
		return "Đang lên ghế sau %s" % car.title()
	if phase == LEAVING:
		return "Đang xuống xe"
	var text := "GHẾ SAU %s   %s: xuống xe" % [car.title().to_upper(), Keys.text("xe")]
	return text + ("\n" + _said if _clock < _said_until else "")


## Muốn xuống. Xe đang chạy thì đợi dừng; người chơi bấm lần nữa lúc xe còn nhanh là nhảy ra.
func leave() -> void:
	if phase == COMING:
		release()
	elif phase == SEATED:
		if car.sunk or car.loose:
			_scramble()
		elif _wants_out and player and car.planar().length() > Vehicle.BAIL:
			thrown(car.planar() * 0.85 + car.global_basis.x * _side * 3.2 + Vector3.UP * 1.6)
		else:
			_wants_out = true
			if car is TrafficCar and car.rider == null:
				(car as TrafficCar)._cap = 0.0
			if absf(car.speed) > 0.5:
				say("Đang dừng xe để xuống" + ("" if absf(car.speed) < Vehicle.BAIL else ". Bấm %s lần nữa để nhảy ra" % Keys.text("xe")))


func _settle() -> void:
	phase = SEATED
	_u = 1.0
	_door(0.0)
	if player:
		player.cam_distance = car.spec.cam
		say("Ngồi sau xe, %s" % ("bác tài chạy theo đường của mình" if car is TrafficCar and (car as TrafficCar)._aboard() else "chờ người lái"), 4.0)
	if car is TrafficCar:
		(car as TrafficCar)._cap = INF
	if car.spec.bike:
		_helmet(true)
	car.guest_seated.emit(body)


func _helmet(on: bool) -> void:
	if player:
		if on:
			SafetyGear.of(player).lend(car.hat_colour)
		else:
			player.gear.give_back()
	elif body is Brawler:
		if on:
			Rider.know_head((body as Brawler).crowd, (body as Brawler).who.kind)
			_hat = (body as Brawler).wear(Rider.HELMETS[int(body.get_instance_id() / 7) % Rider.HELMETS.size()])
		elif is_instance_valid(_hat):
			_hat.queue_free()


func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(body):
		_let_go()
		return
	speed = car.speed
	if phase != COMING:
		if car.ruined() or car.sunk and phase == SEATED and car.global_position.y < car.sea_level - 1.5:
			_scramble()
			return
		if car.spec.bike and (car.loose or car.fallen):
			thrown(car.planar() + Vector3.UP * 1.5)
			return
	match phase:
		COMING:
			_come(delta)
		ENTERING:
			_u = minf(_u + delta / _time(), 1.0)
			_figure()
			if _u >= 1.0:
				_settle()
		SEATED:
			_figure()
			if _wants_out and absf(car.speed) < 0.4 and not car.loose:
				_step_out()
		LEAVING:
			_u = maxf(_u - delta / _time(), 0.0)
			_figure()
			if _u <= 0.0:
				var at := car.to_global(_stand.origin)
				release()
				_put_at(at)
				return
	if player and phase == SEATED:
		_camera(delta)


func _time() -> float:
	return BIKE_TIME if car.spec.bike else CAR_TIME


func _come(delta: float) -> void:
	var to := car.to_global(_path[0])
	var way := to - body.global_position
	var flat := Vector2(way.x, way.z).length()
	if flat > LOST:
		release()
		return
	var pace := 3.4 if player else 1.9
	var turn: Node3D = player._body if player else body
	if flat < pace * delta + 0.02:
		body.global_position = to
		_path.pop_front()
		if _path.is_empty():
			if absf(car.speed) > 0.5 or car.loose: # xe chưa dừng hẳn: đi theo tới cửa
				_path = [gate(car.kind, seat, _side)]
				return
			_stand = car._shell.global_transform.affine_inverse() * Transform3D(turn.global_basis.orthonormalized(), body.global_position)
			phase = ENTERING
			_u = 0.0
			if not car.spec.bike and car.kind != "xe_dien":
				_sound("cua_xe_mo")
		return
	body.global_position += way * minf(pace * delta / flat, 1.0)
	turn.global_rotation = Vector3(0, lerp_angle(turn.global_rotation.y, atan2(-way.x, -way.z), minf(1.0, delta * 12.0)), 0)
	var clip := "chay_cham" if player else "di"
	_play(clip, pace / float(Player.STRIDE[clip] if player else Brawler.STRIDE[clip]))


func _sound(clip: String) -> void:
	var at := get_viewport().get_camera_3d()
	if player or at and at.global_position.distance_to(car.global_position) < 25.0:
		Sounds.play(clip, "DongCo", 0.8 if player else 0.5)


func _play(clip: String, pace := 1.0) -> void:
	if player:
		player._play(clip, 0.2, pace)
		return
	_anim.speed_scale = pace
	if _anim.current_animation != clip and _anim.has_animation(clip):
		_anim.play(clip, 0.2)


func _step_out() -> void:
	var spot := Vector3.INF
	for s: float in sides(car.kind, seat):
		spot = car.free_spot(gate(car.kind, seat, s), _rids())
		if spot != Vector3.INF:
			_side = s
			break
	_wants_out = false
	if spot == Vector3.INF:
		if player == null or car is TrafficCar: # NPC, hay xe không phải của mình: không nhích xe được thì ra chỗ trống gần nhất
			_scramble()
		else:
			say("Chỗ này chật quá, không mở được cửa")
		return
	_stand = car._shell.global_transform.affine_inverse() * Transform3D(Basis(Vector3.UP, car._yaw() - _side * PI * 0.5), spot)
	phase = LEAVING
	_u = 1.0
	if car.spec.bike:
		_helmet(false)
	elif car.kind != "xe_dien":
		_sound("cua_xe_mo")


## Ra khỏi xe ngay, không diễn động tác: xe lật, chìm, cháy.
func _scramble() -> void:
	var at := car.exit_spot()
	if at == Vector3.INF:
		at = car.global_position + Vector3.UP * (float(car.spec.half.y) + 0.3)
	release()
	_put_at(at)


func _put_at(at: Vector3) -> void:
	body.global_position = at + Vector3.UP * 0.03
	if player:
		player.snap_camera()


## Văng khỏi xe với vận tốc `vel`.
func thrown(vel: Vector3) -> void:
	var v := car
	var who := body
	var p := player
	var at := v._shell.global_transform * Vector3(_hips.x, 0.1, _hips.z)
	release(true)
	who.global_position = at
	if p:
		p.fall_down(vel, v)
	elif who is Brawler and (who as Brawler).player != null:
		var b := who as Brawler
		b.set_physics_process(true)
		b.mood = Brawler.DOWN
		b._nap = randf_range(1.0, 3.5)
		b._doll.skip = [b.get_rid(), v.get_rid()]
		b._doll.start(vel, Vector3.UP.cross(vel.normalized()) * 3.0, v)


## Xe đâm: người chơi ngồi sau cũng xóc, đau; ngồi xe máy thì văng.
func jolt(dv: float, n: Vector3) -> void:
	if phase != SEATED:
		return
	if player:
		player.shake(clampf(dv * 0.035, 0.05, 1.0))
	if car.spec.bike:
		if dv > Vehicle.THROW_BIKE:
			var p := player
			thrown((car.planar() + n * dv * -0.6).limit_length(24.0) + Vector3.UP * 2.0)
			if p and p.vitals:
				p.vitals.knock(pow(maxf(dv - 4.0, 0.0), 2.0) * Vehicle.HURT_BIKE * SafetyGear.SPARE_HELMET)
	elif player and player.vitals and dv > Vehicle.CABIN:
		player.vitals.knock(pow(dv - Vehicle.CABIN, 2.0) * Vehicle.HURT_CAR * SafetyGear.SPARE_BELT)


## Thả người ra tại chỗ (bay, dịch chuyển, ngất, gỡ ngay).
func release(flung := false) -> void:
	if not is_instance_valid(body):
		_let_go()
		return
	_door(0.0)
	if car.spec.bike and phase == SEATED and not flung: # văng thì mũ còn trên đầu một lúc
		_helmet(false)
	elif flung and player:
		player.gear.give_back(true)
	if player:
		player.riding = null
		player.cam_distance = _old_cam
		player.velocity = Vector3.ZERO
		player.remove_collision_exception_with(car)
		car.remove_collision_exception_with(player)
		player._body.transform = Transform3D(Basis(Vector3.UP, player._body.global_rotation.y), Vector3.ZERO)
		player._body.visible = true
	else:
		var yaw := body.global_rotation.y
		body.global_transform = Transform3D(Basis.IDENTITY, body.global_position)
		if body is Brawler:
			(body as Brawler)._body.rotation.y = yaw
		else:
			body.rotation.y = yaw
		body.set_physics_process(_ticking)
	_play("dung")
	_let_go()
	car.guest_left.emit(body)


func _let_go() -> void:
	car.guests.erase(self)
	if car is TrafficCar and not car is Bus:
		(car as TrafficCar)._cap = INF
	if is_instance_valid(_pose):
		_pose.w_hips = 0.0
		_pose.w_feet = [0.0, 0.0]
		_pose.w_hands = [0.0, 0.0]
		_pose.queue_free()
	set_process(false)
	queue_free()


# ---------- hình ----------

## Cửa sau mở `k` (0..1): cửa bản lề, hoặc cửa lùa của xe 16 chỗ.
func _door(k: float) -> void:
	var n := "cua_sau_p" if _side > 0.0 else "cua_sau_t"
	if not car._parts.has(n) or car.damage and car.damage.lost.has(n):
		return
	var rest: Vector3 = (car._rest[n] as Transform3D).origin
	if CARS[car.kind].has("slide"): # bật ra khỏi hông xe rồi lùa về sau
		(car._parts[n] as Node3D).transform = Transform3D(Basis.IDENTITY, rest + Vector3(0.07 * smoothstep(0.0, 0.2, k), 0, 1.02 * smoothstep(0.12, 1.0, k)))
	else:
		(car._parts[n] as Node3D).transform = Transform3D(Basis(Vector3.UP, _side * 1.12 * k), rest)


func _figure() -> void:
	var u := _u
	var bike: bool = car.spec.bike
	var shut: bool = not bike and car.kind != "xe_dien" # xe có cửa
	var going := smoothstep(0.22, 0.66, u) if shut else smoothstep(0.12, 0.72, u)
	var sit := smoothstep(0.24, 0.60, u) if shut else smoothstep(0.22, 0.74, u)
	if shut and moving():
		_door(smoothstep(0.02, 0.22, u) * (1.0 - smoothstep(0.66, 0.84, u)))
		if (phase == ENTERING and u > 0.80 or phase == LEAVING and u < 0.06) and not has_meta("dong"):
			set_meta("dong", true)
			_sound("cua_xe_dong")
	elif phase == SEATED:
		remove_meta("dong")
	# Quay mặt vào xe rồi mới xoay về phía trước.
	var face := 0.0 if bike or u >= 1.0 else _side * PI * 0.5
	var from := Transform3D(Basis(Vector3.UP, lerp_angle(_stand.basis.get_euler().y, face, smoothstep(0.0, 0.20, u))), _stand.origin)
	var at := from.interpolate_with(Transform3D(Basis.IDENTITY, Vector3(_hips.x, 0, _hips.z)), going)
	if car.spec.has("climb"):
		at.origin.y += sin(going * PI) * float(car.spec.climb)
	var shell := car._shell.global_transform
	if player:
		player.global_position = shell * (_stand.origin.lerp(Vector3(_hips.x * 0.4, 0, _hips.z * 0.6), going))
		player._body.global_transform = shell * at
		player._body.visible = player._dist > 0.85
	else:
		body.global_transform = shell * at
	_play("dung")
	var sk := _pose.get_skeleton()
	_pose.frame = sk.global_transform.affine_inverse() * shell
	_pose.hips = _hips
	_pose.lean = (0.10 if bike else -0.10) + (sin(sit * PI) * 0.75 if shut else 0.0)
	_pose.spread = 0.42 if bike else 0.12
	_pose.w_hips = sit
	var hands := smoothstep(0.66, 0.92, u)
	var low: float = 0.36 if bike else (_hips.y - 0.42 if car.kind == "xe_dien" else float(car.spec.feet[0].y))
	var ahead := 0.10 if bike else (0.44 if car.kind == "xe_dien" else 0.50)
	var feet := []
	var steps := [smoothstep(0.30, 0.62, u), smoothstep(0.44, 0.76, u)]
	if bike: # vắt chân phía xa qua yên trước, chân gần lên gác sau cùng
		steps = [smoothstep(0.14, 0.66, u), smoothstep(0.70, 0.95, u)]
	if _side > 0.0: # lên từ bên phải thì chân trái vào trước
		steps.reverse()
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var foot := Vector3(_hips.x + s * (0.20 if bike else 0.10), low, _hips.z - ahead)
		var near := bike and s == _side
		if near and steps[k] < 1.0: # chân trụ
			foot = Vector3(_side * 0.34, _stand.origin.y + 0.075, _hips.z - 0.02).lerp(foot, steps[k])
			steps[k] = smoothstep(0.45, 0.70, u)
		elif bike and steps[k] < 1.0:
			foot = (_stand * Vector3(s * 0.10, 0.07, 0)).lerp(foot, steps[k]) + Vector3(0, 0.80, 0.55) * sin(steps[k] * PI)
			steps[k] = 1.0 if u > 0.14 else 0.0
		else:
			foot.y += sin(steps[k] * PI) * 0.22
		feet.append(foot)
		_pose.hands[k] = _hips + Vector3(s * (0.17 if bike else 0.12), 0.10, -0.32)
		_pose.reach[k] = Vector3(-s * 0.35, -0.15, -1.0)
		_pose.press[k] = Vector3(0, -1.0, 0)
	_pose.feet = feet
	_pose.w_feet = steps
	_pose.w_hands = [hands, hands]


## Camera quay theo xe; thôi xoay chuột thì từ từ về sau lưng xe.
func _camera(delta: float) -> void:
	var yaw := car._yaw()
	if is_finite(_yaw_was):
		var turn := angle_difference(_yaw_was, yaw)
		player.yaw += turn
		player._smooth_yaw += turn
	_yaw_was = yaw
	if player.look_age > 2.5 and absf(speed) > 1.5:
		var k := 1.0 - exp(-delta * 1.2)
		player.yaw = lerp_angle(player.yaw, yaw, k)
		player.pitch = lerpf(player.pitch, -0.20, k * 0.6)
