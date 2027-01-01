class_name BusRide
extends Node3D
## Người chơi đi xe buýt: bước lên cửa bên phải, đi dọc xe tới ghế, ngồi; tới trạm thì đứng dậy đi xuống. Trong lúc đó `player.riding` là nút này.

enum {IN, SIT, RIDE, STAND, OUT}
const PACE := 1.55 # m/s đi trong xe
const SITTING := 0.8 # giây ngồi xuống

var lines: BusLines
var bus: Bus
var player: Player
var phase := IN
var seat := 0
var speed := 0.0 # cho bản đồ nhỏ
var goal := -1 # trạm muốn xuống (đã bấm chuông), -1: chưa
var pick := 0 # trạm đang chọn trên bảng: 0 là trạm sắp tới
var inside := false
var _path := PackedVector3Array()
var _walked := 0.0
var _u := 0.0
var _pose: RidePose
var _old_cam := 6.0
var _yaw_was := INF
var _said := ""
var _said_until := 0.0
var _clock := 0.0


func forward() -> Vector3:
	return bus.forward()


func board(p: Player, on: Bus, by: BusLines) -> void:
	lines = by
	bus = on
	player = p
	process_priority = -4 # sau xe, trước camera
	p.riding = self
	p.velocity = Vector3.ZERO
	p.add_collision_exception_with(bus)
	bus.add_collision_exception_with(p)
	bus.guest = self
	bus.hold = true
	_old_cam = p.cam_distance
	var door := _door_near(p.global_position)
	seat = _best_seat(door)
	bus.seat_free(seat)
	var at: Array = bus.info.seats[seat]
	var z: float = bus.info.doors[door][0]
	var aisle := Vector3(float(bus.info.aisle), float(bus.info.floor), 0)
	_path = PackedVector3Array([bus.to_local(p.global_position), bus.door_out(door), Vector3(float(bus.info.door_x) - 0.22, float(bus.info.step), z), Vector3(aisle.x, aisle.y, z), Vector3(aisle.x, aisle.y, float(at[2]) - 0.25)])
	_path[1].y = _path[0].y
	var sk: Skeleton3D = p._body.find_children("*", "Skeleton3D", true, false)[0]
	_pose = RidePose.new()
	sk.add_child(_pose)
	sk.move_child(_pose, 0)
	_pose.spread = 0.10
	_pose.lean = -0.06


func _door_near(at: Vector3) -> int:
	var best := 0
	for i in (bus.info.doors as Array).size():
		if bus.to_global(bus.door_out(i)).distance_to(at) < bus.to_global(bus.door_out(best)).distance_to(at):
			best = i
	return best


## Ghế cạnh lối đi hoặc cạnh cửa sổ gần cửa, ưu tiên ghế trống.
func _best_seat(door: int) -> int:
	var taken := {}
	for c: Array in bus.cast:
		var r: Rider = c[0]
		if r.has_meta("ghe") and r.visible:
			taken[int(r.get_meta("ghe"))] = true
	if lines.traffic.shared != null:
		for k: int in lines.traffic.shared.seats_taken(bus):
			taken[k] = true
	var best := 0
	var score := INF
	for k in (bus.info.seats as Array).size():
		var s: Array = bus.info.seats[k]
		var far := absf(float(s[2]) - float(bus.info.doors[door][0]) - 1.6) + (6.0 if taken.has(k) else 0.0) + (0.0 if absf(float(s[0])) > 0.6 else 1.5)
		if far < score:
			score = far
			best = k
	return best


func say(text: String, seconds := 3.5) -> void:
	_said = text
	_said_until = _clock + seconds


func seated() -> bool:
	return phase == RIDE


func status() -> String:
	if phase == IN or phase == SIT:
		return "Đang lên xe buýt"
	if phase == STAND or phase == OUT:
		return "Đang xuống xe"
	var text := "%s: %s%s   %s / %s: chọn trạm   %s: nhìn %s" % [Keys.text("xe"), "xuống xe" if bus.boarding() else ("thôi, chưa xuống" if goal >= 0 else "bấm chuông xuống trạm đang chọn"),
		"   %s: tới luôn trạm đang chọn" % Keys.text("buyt_toi") if Keys.allowed("buyt_toi") else "", Keys.text("move_forward"), Keys.text("move_back"), Keys.text("buyt_nhin"), "ngoài xe" if inside else "trong xe"]
	return text + ("\n" + _said if _clock < _said_until else "")


## Các trạm phía trước theo thứ tự: chỉ số trong line.stops.
func ahead(n: int) -> int:
	return (bus.next + n) % (bus.line.stops as Array).size()


func take(event: InputEvent) -> bool:
	if event.is_action_pressed("xe"):
		if phase == IN:
			return true
		if phase == RIDE:
			if bus.boarding():
				get_off()
			elif goal >= 0:
				goal = -1
				say("Đã thôi xuống")
			else:
				goal = ahead(pick)
				Sounds.play("ui_re", "HanhDong", 0.8, 1.25)
				say("Đã bấm chuông: xuống ở %s" % bus.line.stops[goal].name)
		return true
	if phase != RIDE:
		return event.is_action_pressed("buyt_toi") or event.is_action_pressed("buyt_nhin")
	if event.is_action_pressed("move_forward"):
		pick = maxi(pick - 1, 0)
		return true
	if event.is_action_pressed("move_back"):
		pick = mini(pick + 1, (bus.line.stops as Array).size() - 1)
		return true
	if event.is_action_pressed("buyt_toi"):
		lines.jump(self, ahead(pick))
		return true
	if event.is_action_pressed("buyt_nhin"):
		look_inside(not inside)
		return true
	return false


func look_inside(on: bool) -> void:
	inside = on
	player.cam_distance = 0.0 if on else float(bus.spec.cam)
	player.pitch = -0.05 if on else -0.24
	player.yaw = bus._yaw()
	player.snap_camera()


## Xe vừa dừng ở trạm `i`.
func arrived(i: int) -> void:
	pick = maxi(pick - 1, 0) if pick > 0 else 0
	if goal == i and phase == RIDE:
		get_off()
	else:
		say("Trạm %s" % bus.line.stops[i].name, 5.0)


func get_off() -> void:
	goal = -1
	phase = STAND
	_u = 1.0
	bus.hold = true
	bus.dwell = maxf(bus.dwell, 4.0)
	if inside:
		look_inside(false)


func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(bus) or player == null:
		return
	speed = bus.speed
	if bus.mode in [TrafficCar.LEFT, TrafficCar.STOWED] or bus.loose or bus.fallen or bus.sunk or bus.ruined() or bus.damage and bus.damage.burning:
		thrown_out()
		return
	var yaw := bus._yaw()
	if is_finite(_yaw_was) and phase in [SIT, RIDE, STAND]:
		var turn := angle_difference(_yaw_was, yaw)
		player.yaw += turn
		player._smooth_yaw += turn
	_yaw_was = yaw
	match phase:
		IN:
			_walk(delta, _path)
			if _walked >= _length(_path):
				phase = SIT
				_u = 0.0
				player.cam_distance = float(bus.spec.cam)
		SIT:
			_u = minf(_u + delta / SITTING, 1.0)
			_sit()
			if _u >= 1.0:
				phase = RIDE
				bus.hold = false
				say("Đã ngồi lên xe. Xe tới từng trạm, đã trả vé %s đ" % bus.line.fare, 6.0)
		RIDE:
			_sit()
		STAND:
			if bus.boarding() or bus.halted():
				_u = maxf(_u - delta / SITTING, 0.0)
			_sit()
			if _u <= 0.0 and bus.boarding():
				phase = OUT
				_walked = 0.0
				_path = _way_out()
		OUT:
			_walk(delta, _path)
			if _walked >= _length(_path):
				var at := bus.to_global(_path[-1])
				at.y = _floor(at)
				release()
				player.global_position = at + Vector3.UP * 0.05
				player.snap_camera()


static func _length(p: PackedVector3Array) -> float:
	var d := 0.0
	for i in p.size() - 1:
		d += p[i].distance_to(p[i + 1])
	return d


func _walk(delta: float, path: PackedVector3Array) -> void:
	_walked += PACE * delta * (clampf((bus.wide - 0.3) * 2.0, 0.0, 1.0) if _walked > path[0].distance_to(path[1]) - 0.1 and phase == IN else 1.0)
	var d := _walked
	var p := path[-1]
	var way := path[-1] - path[-2]
	for i in path.size() - 1:
		var ln := path[i].distance_to(path[i + 1])
		if d <= ln:
			way = path[i + 1] - path[i]
			p = path[i].lerp(path[i + 1], d / maxf(ln, 0.001))
			break
		d -= ln
	way.y = 0.0
	var body := player._body
	var have := (bus._shell.global_basis.inverse() * body.global_basis).get_euler().y
	var yaw := lerp_angle(have, atan2(-way.x, -way.z), 1.0 - exp(-delta * 10.0)) if way.length() > 0.02 else have
	_place(Transform3D(Basis(Vector3.UP, yaw), p))
	player._play("di", 0.2, 1.0)
	_pose.w_hips = 0.0
	_pose.w_feet = [0.0, 0.0]
	_pose.w_hands = [0.0, 0.0]


func _place(at: Transform3D) -> void:
	var shell := bus._shell.global_transform
	var body := shell * at
	player.global_position = body.origin + (Vector3.DOWN * 0.35 if phase in [SIT, RIDE, STAND] else Vector3.ZERO)
	player._body.global_transform = body
	player._body.visible = player._dist > 0.85


func _sit() -> void:
	var k := smoothstep(0.0, 1.0, _u)
	var have := (bus._shell.global_basis.inverse() * player._body.global_basis).get_euler().y
	_place(Transform3D(Basis(Vector3.UP, lerp_angle(have, 0.0, 0.25)), seat_spot(bus, seat, k).origin))
	player._play("dung", 0.2)
	seated_at(player, _pose, bus, seat, k)


## Chỗ của người trong xe khi đã ngồi xuống được `k`.
static func seat_spot(bus: Bus, seat: int, k: float) -> Transform3D:
	var at: Array = bus.info.seats[seat]
	return Transform3D(Basis.IDENTITY, Vector3(float(bus.info.aisle), float(bus.info.floor), float(at[2]) - 0.25).lerp(Vector3(at[0], float(bus.info.floor), float(at[2]) + 0.03), k))


static func seated_at(_who: Player, _pose: RidePose, bus: Bus, seat: int, k: float) -> void:
	var at: Array = bus.info.seats[seat]
	var top := Vector3(at[0], at[1], at[2])
	var sk := _pose.get_skeleton()
	_pose.frame = sk.global_transform.affine_inverse() * bus._shell.global_transform
	_pose.hips = top + Vector3(0, 0.09, 0.03)
	_pose.feet = [top + Vector3(0.10, -0.35, -0.41), top + Vector3(-0.10, -0.35, -0.41)]
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		_pose.hands[i] = _pose.hips + Vector3(s * 0.12, 0.10, -0.32)
		_pose.reach[i] = Vector3(-s * 0.35, -0.15, -1.0)
		_pose.press[i] = Vector3(0, -1.0, 0.0)
	_pose.w_hips = k
	_pose.w_feet = [k, k]
	_pose.w_hands = [k, k]


## Đường đi xuống: ra lối đi, tới cửa còn chỗ đứng bên ngoài.
func _way_out() -> PackedVector3Array:
	var at: Array = bus.info.seats[seat]
	var aisle := Vector3(float(bus.info.aisle), float(bus.info.floor), 0)
	var best := []
	for i in (bus.info.doors as Array).size():
		var z: float = bus.info.doors[i][0]
		for out: float in [0.9, 0.6, 1.4]:
			var spot := Vector3(float(bus.info.door_x) + out, 0, z)
			var w := bus.to_global(spot)
			w.y = _floor(w)
			var cost := absf(z - float(at[2])) + (0.0 if _clear(w) else 50.0) + out * 0.1
			if best.is_empty() or cost < float(best[0]):
				spot.y = bus.to_local(w).y
				best = [cost, z, spot]
	return PackedVector3Array([Vector3(aisle.x, aisle.y, float(at[2]) - 0.25), Vector3(aisle.x, aisle.y, best[1]), Vector3(float(bus.info.door_x) - 0.22, float(bus.info.step), best[1]), best[2]])


func _floor(w: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(w.x, bus.global_position.y + 1.0, w.z), Vector3(w.x, bus.global_position.y - 2.0, w.z), 1, [bus.get_rid(), player.get_rid()])
	var hit := bus.get_world_3d().direct_space_state.intersect_ray(q)
	return bus.global_position.y if hit.is_empty() else (hit.position as Vector3).y


func _clear(w: Vector3) -> bool:
	var o := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.3
	c.height = 1.6
	o.shape = c
	o.transform.origin = w + Vector3.UP * 0.95
	o.exclude = [bus.get_rid(), player.get_rid()]
	return bus.get_world_3d().direct_space_state.intersect_shape(o, 1).is_empty()


## Xe hỏng nặng, cháy, lật: xuống ngay cạnh xe.
func thrown_out() -> void:
	var at := bus.exit_spot()
	if at == Vector3.INF:
		at = bus.global_position + Vector3.UP * 0.3
	var p := player
	release()
	p.global_position = at + Vector3.UP * 0.05
	p.snap_camera()
	lines.main.hud.say("Xe buýt gặp sự cố, bạn đã xuống xe", 4.0)


## Thả người ra tại chỗ (bay, dịch chuyển, ngất).
func release() -> void:
	var p := player
	if p == null or p.riding != self:
		return
	p.riding = null
	p.cam_distance = _old_cam
	p.velocity = Vector3.ZERO
	p.remove_collision_exception_with(bus)
	bus.remove_collision_exception_with(p)
	bus.guest = null
	bus.hold = false
	p._body.transform = Transform3D(Basis(Vector3.UP, p._body.global_rotation.y), Vector3.ZERO)
	p._body.visible = true
	_pose.queue_free()
	p._play("dung", 0.2)
	lines.ride = null
	queue_free()
