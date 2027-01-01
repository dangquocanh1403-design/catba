class_name TrafficCar
extends Vehicle
## Một xe NPC (scripts/traffic.gd). Bình thường chạy trên làn đã đo sẵn: không dò bánh, không tính lốp nên rất nhẹ. Bị đâm thì rời làn và
## trở thành xe thường với đủ vật lý hỏng, lật, cháy của Vehicle; tài xế còn đi được thì lái về làn chạy tiếp, xe máy thì văng người rồi quay lại dựng xe.

enum {RAIL, HURT, STEER, LEFT, STOWED}
const EASE := 1.5 # m/s²: tăng tốc
const SLOW := 2.0 # m/s²: phanh bình thường
const HARD := 8.0 # m/s²: phanh gấp
const KEEP := 2.2 # m: chừa khoảng khi dừng sau xe khác, trước người
const HEAD := 1.1 # giây: khoảng cách với xe trước khi chạy
const LEAN := 0.32 # rad: xe máy nghiêng nhiều nhất khi cua

var traffic: Traffic
var mode := STOWED
var puppet := false # máy người dẫn đang chạy xe này, máy này chỉ vẽ (scripts/net/scene.gd)
var pose := Transform3D.IDENTITY
var route := PackedInt32Array()
var s := 0.0 # m: trục trước cách đầu route[0]
var shift := 0.0 # m: đang lách sang trái
var stuck := 0.0 # giây đứng yên vì bị chặn
var lost := 0.0 # giây không có tài xế, hoặc không về làn được
var blocker: Object
var cast: Array = [] # người trên xe: [Rider, dòng người cho Brawler, mũ]; phần tử đầu là tài xế
var _goal := 0.0 # lách tới đâu
var _odo := 0.0
var _hold_shift := 0.0 # tới quãng này mới trả lại làn
var _top := 10.0
var _cap := INF # xe buýt: trần tốc độ khi vào trạm
var _gap := INF
var _gap_v := 0.0
var _think := 0
var _yaw_was := 0.0
var _turn_v := 0.0
var _angle := 0.0
var _acc := 0.0
var _slide := Vector3.ZERO # lệch so với làn lúc vừa vào lại, giảm dần
var _slew := 0.0
var _horn := 0.0
var _calm_t := 0.0
var _back_t := 0.0
var _jam := 0.0
var _far := 0.0
var _down := 0.0
var _pass := false # đã giữ ngã tư trước mặt
var _wait_x := 0.0
var _manner := 1.0 # mỗi người chạy nhanh chậm khác nhau
var _by_id := 0
var _shove_at := 0.0
var _ghost: TrafficCar
var _ghost_until := 0.0
var _seats: Node3D # người trên xe, để riêng khỏi vỏ xe vì vỏ xe có lúc đổi vật liệu (cháy, sửa)


func need() -> int:
	return Traffic.BIG if kind == "xe_khach" else (Traffic.BIKE if spec.bike else Traffic.CAR)


func span() -> float:
	return float(spec.half.z) * 2.0


func running() -> bool:
	return mode in [RAIL, STEER] or mode == HURT and _aboard()


func _aboard() -> bool:
	return not cast.is_empty() and (cast[0][0] as Rider).visible


## Người chơi lên được khi trên xe không còn ai.
func open() -> bool:
	return mode in [HURT, LEFT] and not _aboard()


## Ghế sau đã có khách đi cùng bác tài.
func _seat_taken(at: Vector3) -> bool:
	for c: Array in cast:
		var r: Rider = c[0]
		if r.visible and r != cast[0][0]:
			if spec.bike or absf(r.position.x - at.x) < 0.42 and absf(Rider._bone(r.row, 0).origin.z - at.z) < 0.4:
				return true
	return false


# ---------- người trên xe ----------

func crew(crowd: Crowd, i: int) -> void:
	_by_id = i
	_manner = 0.86 + 0.07 * (i % 5)
	_seat(crowd, Rider.PEOPLE[[0, 1, 2, 0, 1][i % 5]], "lai", i, Vector3.ZERO)
	if spec.bike and i % 3 == 0:
		_seat(crowd, Rider.PEOPLE[(i / 3 + 2) % 3], "sau", i + 4, Vector3.ZERO)
	elif kind == "xe_dien":
		for k in 5:
			_seat(crowd, Rider.PEOPLE[(k + i) % 3], "khach_%d" % [0, 0, 1, 2, 2][k], i + k * 2 + 1, Vector3([-0.40, 0.36, 0.05, -0.36, 0.40][k], 0, 0))


func _seat(crowd: Crowd, person: String, what: String, i: int, at: Vector3) -> void:
	var r := Rider.new()
	var shirt: Color = Crowd.SHIRTS[(i * 4 + 1) % Crowd.SHIRTS.size()]
	var hat: Variant = Rider.HELMETS[(i * 3) % Rider.HELMETS.size()] if spec.bike else null
	r.setup(crowd, person, kind, what, shirt, hat)
	r.position = at
	r.visibility_range_end = 180.0 if spec.bike or kind == "xe_dien" else 70.0
	if not spec.bike and kind != "xe_dien": # ngồi trong xe kín, bóng xe đã che
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _seats == null:
		_seats = Node3D.new()
		_seats.top_level = true
		add_child(_seats)
	_seats.add_child(r)
	cast.append([r, {"kind": person, "color": shirt, "scale": 1.0, "yaw": 0.0, "pos": Vector3.ZERO, "phase": 0.0, "pace": 1.0}, hat])


## Người trên xe rời xe: văng ra theo `vel`, hoặc tự bước xuống khi `vel` là số không.
func _spill(vel: Vector3) -> void:
	var crowd := traffic.crowd
	for c: Array in cast:
		var r: Rider = c[0]
		if not r.visible or (kind == "xe_dien" or self is Bus) and r != cast[0][0]:
			continue
		r.visible = false
		var who: Dictionary = c[1]
		var b := Brawler.new()
		who["solo"] = true
		who["car"] = self
		who.yaw = _yaw()
		crowd.add_child(b)
		b.setup(crowd, who, traffic.player)
		crowd.brawlers.append(b)
		if c[2] != null:
			b.wear(c[2])
		if vel == Vector3.ZERO:
			var spot := exit_spot()
			b.global_position = spot if spot != Vector3.INF else global_position + Vector3.UP * (float(spec.half.y) + 0.2)
			who.pos = b.global_position
			b.mood = Brawler.FLEE if damage and damage.burning else Brawler.HOME
			continue
		b.global_position = _shell.global_transform * Vector3((spec.hips as Vector3).x, 0.1, (spec.hips as Vector3).z + (0.45 if r != cast[0][0] else 0.0))
		b.mood = Brawler.DOWN
		b._nap = randf_range(1.0, 3.5)
		b._doll.skip = [b.get_rid(), get_rid(), traffic.player.get_rid()]
		b._doll.start(vel * randf_range(0.8, 1.0) + Vector3.UP * randf_range(0.0, 0.8), Vector3.UP.cross(vel.normalized()) * 3.0, self)
	lost = 0.0


## Tài xế đi bộ về tới xe: dựng xe, lên chạy tiếp. Trả về false nếu xe không đi được nữa (Brawler hỏi trước khi biến mất).
func takes_back() -> bool:
	return mode == HURT and rider == null and loose == null and not sunk and not ruined() and not (damage and (damage.burning or damage.power() <= 0.0))


func back(b: Brawler) -> void:
	b.who.erase("car")
	if not takes_back() or b.global_position.distance_to(global_position) > 2.5:
		return
	for c: Array in cast:
		if c[1] == b.who:
			(c[0] as Rider).visible = true
	if fallen:
		stand_up()
	_calm_t = 0.0


func _all_back() -> bool:
	return cast.all(func(c: Array) -> bool: return (c[0] as Rider).visible or not (c[1] as Dictionary).has("car"))


# ---------- ra đường, cất đi ----------

func start(k: int, d: float) -> void:
	if damage and (damage.body < 999.0 or damage.engine < 999.0 or damage.burnt):
		repair()
	for c: Array in cast:
		(c[0] as Rider).visible = true
	fallen = false
	sunk = false
	settled = true
	state = PARKED
	mode = RAIL
	visible = true
	_shell.visible = true
	_hull_col.disabled = false
	_slide = Vector3.ZERO
	_slew = 0.0
	_on_rail(k, d)
	speed = _limit(0.0) * 0.8
	_pose_rail(0.0)
	_was = _now
	_asleep(false)
	_far = global_position.distance_to(traffic.eye())
	_plan()
	speed = minf(speed, _top)
	_draw(1.0)


func _on_rail(k: int, d: float) -> void:
	route = PackedInt32Array([k])
	s = d
	shift = 0.0
	_goal = 0.0
	_gap = INF
	_acc = 0.0
	stuck = 0.0
	lost = 0.0
	_pass = false
	_wait_x = 0.0
	_jam = 0.0
	slip = 0.0
	twist = 0.0
	_fall = 0.0
	_pitch = 0.0
	_roll = 0.0
	_jolt = Vector2.ZERO
	grounded = true
	_far_enough()
	_yaw_was = INF


## Bắt đầu vẽ theo máy khác.
func be_puppet() -> void:
	if damage and (damage.body < 999.0 or damage.engine < 999.0 or damage.burnt):
		repair()
	puppet = true
	sunk = false
	settled = true
	state = PARKED
	visible = true
	_shell.visible = true
	_hull_col.disabled = false
	blocker = null
	stuck = 0.0
	_asleep(false)
	set_physics_process(false)


func follow(at: Transform3D, delta: float) -> void:
	pose = at
	global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin) if not fallen else at
	_was = global_transform
	_now = global_transform
	_bank = 0.0
	_helm = clampf(_angle * 1.6, -1.0, 1.0)
	_turned = fposmod(_turned + speed * delta / float(spec.r), TAU * 20.0)
	_down = move_toward(_down, 1.0 if speed < 0.6 else 0.0, delta * 3.5)


## Từ vẽ theo thành tự chạy. false nếu không có làn nào sát bên.
func rejoin_lane() -> bool:
	if fallen or not _aboard():
		return false
	var on := traffic.snap(global_position, forward(), need(), 4.5, 0.6)
	if on.is_empty():
		return false
	var at := global_transform
	var v := speed
	_on_rail(on[0], minf(float(on[1]) + absf(float(spec.axle[0])), float(traffic.segs[on[0]].len)))
	_settle_on(at, v)
	return true


func _settle_on(at: Transform3D, v: float) -> void:
	mode = RAIL
	_slide = Vector3.ZERO
	_slew = 0.0
	_pose_rail(0.0)
	_slide = at.origin - global_position
	_slew = angle_difference(_yaw(), atan2(at.basis.z.x, at.basis.z.z))
	_pose_rail(0.0)
	_was = _now
	_yaw_was = _yaw()
	speed = maxf(v, 0.0)


func stow() -> void:
	puppet = false
	drop_guests()
	traffic.release(self)
	if loose:
		_drop_loose()
	for c: Array in cast:
		(c[1] as Dictionary).erase("car")
	mode = STOWED
	speed = 0.0
	slip = 0.0
	twist = 0.0
	blocker = null
	glow(false, false)
	_hull_col.disabled = true
	global_position = Vector3(_by_id * 12.0, -500, 0)
	_shell.visible = false
	visible = false
	_asleep(true)


# ---------- chạy theo làn ----------

## Quãng của trục trước tính từ đầu đoạn `k` (âm khi chưa tới).
func where(k: int) -> float:
	var d := s
	for n in route:
		if n == k:
			return d
		d -= float(traffic.segs[n].len)
	return -INF


func _far_enough() -> void:
	var d := -s
	for k in route:
		d += float(traffic.segs[k].len)
	while d < 60.0:
		var n := traffic.choose(route[-1], need())
		if n < 0:
			return
		route.append(n)
		d += float(traffic.segs[n].len)


## Điểm trên đường đi, cách đầu route[0] một quãng `d`, lách trái `off`.
func _point(d: float, off: float) -> Vector3:
	var t := traffic
	var k := route[0]
	for i in route.size():
		k = route[i]
		var ln: float = t.segs[k].len
		if d <= ln or i == route.size() - 1:
			break
		d -= ln
	var a := t.index(k, d)
	var u := clampf((d - t.run[a]) / maxf(t.run[a + 1] - t.run[a], 0.01), -4.0, 1.0)
	var p := t.pts[a] + (t.pts[a + 1] - t.pts[a]) * u
	u = maxf(u, 0.0)
	var over := -off + (lerpf(t.lat[a], t.lat[a + 1], u) if spec.bike else 0.0)
	if spec.bike:
		p.y += lerpf(t.dip[a], t.dip[a + 1], u) * clampf(1.0 - off, 0.0, 1.0)
	return p + t.side[a].lerp(t.side[a + 1], u) * over


func _limit(ahead: float) -> float:
	var d := s + ahead
	for k in route:
		var ln: float = traffic.segs[k].len
		if d <= ln:
			return traffic.limit[traffic.index(k, d)]
		d -= ln
	return 8.0


func _rail(delta: float) -> void:
	if not is_instance_valid(blocker): # vật vừa bị xóa so với null vẫn có thể bằng nhau
		blocker = null
	_think -= 1
	if _think <= 0:
		_think = 6 if _far < 120.0 else 9
		_plan()
	var want := minf(_top, _cap)
	var a := EASE * (1.0 - pow(speed / maxf(want, 0.5), 4.0)) if speed < want else -clampf((speed - want) * 1.5, 0.0, HARD * 0.6)
	if is_finite(_gap):
		_gap -= (speed - _gap_v) * delta
		var room := maxf(_gap - KEEP * 0.6, 0.05)
		var star := KEEP * 0.4 + speed * HEAD + speed * (speed - _gap_v) / (2.0 * sqrt(EASE * SLOW))
		a = minf(a, EASE * (1.0 - pow(maxf(star, 0.0) / room, 2.0)))
		if _gap < KEEP * 0.75 and speed < 1.0:
			a = -HARD
	a = clampf(a, -HARD, EASE)
	_acc = lerpf(_acc, a, 1.0 - exp(-delta * 9.0))
	speed = maxf(speed + (a if a < -3.0 else _acc) * delta, 0.0)
	braking = a < -0.7 or speed < 0.15
	stuck = stuck + delta if speed < 0.25 else 0.0
	var step := speed * delta
	s += step
	_odo += step
	if _goal > 0.0 and _odo > _hold_shift:
		_goal = 0.0
	shift = move_toward(shift, _goal, step * _slope())
	_slide *= exp(-step / 3.5)
	_slew *= exp(-step / 3.5)
	var tail := s - float(spec.axle[1]) + float(spec.axle[0]) - 1.5 - float(spec.half.z)
	while route.size() > 1 and tail > float(traffic.segs[route[0]].len):
		var ln: float = traffic.segs[route[0]].len
		traffic.release(self, route[0])
		route.remove_at(0)
		s -= ln
		tail -= ln
	_far_enough()
	_pose_rail(delta)
	_honk_at(delta)
	if stuck > 7.0 and blocker is Vehicle:
		_clear_way(blocker)
		_untie()


func _slope() -> float:
	return 0.75 if speed < 3.0 else 0.28


func _pose_rail(delta: float) -> void:
	var base: float = spec.axle[1] - spec.axle[0]
	var f := _point(s, shift)
	var r := _point(s - base, shift)
	var way := (f - r).normalized()
	var right := way.cross(Vector3.UP).normalized()
	var b := Basis(right, right.cross(way), -way)
	if _slew != 0.0:
		b = Basis(Vector3.UP, _slew) * b
	global_transform = Transform3D(b, r.lerp(f, float(spec.axle[1]) / base) + _slide)
	_now = global_transform
	var yaw := _yaw()
	if not is_finite(_yaw_was) or delta <= 0.0:
		_yaw_was = yaw
		_turn_v = 0.0
	var w := angle_difference(_yaw_was, yaw) / maxf(delta, 0.001)
	_yaw_was = yaw
	_turn_v = lerpf(_turn_v, clampf(w, -2.0, 2.0), 1.0 - exp(-delta * 9.0))
	_spin = _turn_v
	if speed > 0.4:
		_angle = lerpf(_angle, clampf(-atan(_turn_v * base / speed), -0.55, 0.55), 1.0 - exp(-delta * 8.0))
	if spec.bike:
		_bank = lerpf(_bank, clampf(atan(speed * _turn_v / 9.8), -LEAN, LEAN), 1.0 - exp(-delta * 6.0))
	else:
		_bank = lerpf(_bank, clampf(-speed * _turn_v * 0.0075, -0.05, 0.05), 1.0 - exp(-delta * 5.0))
		_dive = lerpf(_dive, clampf(_acc * 0.0055, -0.035, 0.02), 1.0 - exp(-delta * 6.0))
	_helm = clampf(_angle * 1.6, -1.0, 1.0)
	_prop = 0.0
	_turned = fposmod(_turned + speed * delta / float(spec.r), TAU * 20.0)
	_down = move_toward(_down, 1.0 if speed < 0.6 else 0.0, delta * 3.5)


## 6 tới 10 lần mỗi giây: tốc độ nên chạy, vật cản đầu tiên trên đường đi, ngã tư.
func _plan() -> void:
	var t := traffic
	var nose := s + float(spec.half.z) + float(spec.axle[0]) # mũi xe
	var look := clampf(speed * speed / (2.0 * SLOW) + speed * HEAD + 9.0, 12.0, 58.0)
	_top = minf(float(spec.top) / 3.6 * 0.92, 15.5) * _manner
	var d := 0.0
	while d < look:
		_top = minf(_top, sqrt(pow(_limit(d) * _manner, 2.0) + 2.0 * SLOW * 0.8 * d))
		d += 4.0
	# Đường đi phía trước, mỗi điểm cách nhau 1,3 m.
	var line := PackedVector3Array()
	var steps := ceili(look / 1.3)
	var slope := _slope()
	for i in steps + 1:
		var off := move_toward(shift, _goal, i * 1.3 * slope)
		if _goal > 0.0 and _odo + i * 1.3 > _hold_shift:
			off = maxf(off - (_odo + i * 1.3 - _hold_shift) * slope, 0.0)
		line.append(_point(nose + i * 1.3, off))
	_gap = INF
	_gap_v = 0.0
	blocker = null
	var fore := forward()
	var wide := float(spec.half.x)
	var hit: Array = []
	for o: Array in t.things:
		if not is_instance_valid(o[4]) or o[4] == self or o[4] == _ghost and _clock < _ghost_until:
			continue
		var rel: Vector3 = (o[5] as Vector3) - global_position
		if rel.length_squared() > pow(look + float(o[2]) + 4.0, 2.0) or absf(rel.y) > 3.5 + absf(rel.dot(fore)) * 0.2 or rel.dot(fore) < -1.0:
			continue
		var inv: Transform3D = o[0]
		var car := o[4] as TrafficCar
		if car and car.mode == STOWED: # vừa được cất, danh sách chưa kịp làm mới
			continue
		var margin := 0.32 if car == null else 0.22
		if car and car.blocker == self and speed < 0.3 and car.speed < 0.3 and _by_id < car._by_id: # hai xe chờ nhau: một chiếc nhích đi trước
			margin = 0.02
		if self is Bus and car == null and o[4] is Vehicle and (o[4] as Vehicle).rider == null: # đường xe buýt đã dò sát từng xe đậu
			margin = 0.04
		if self is Bus and o[4] is CharacterBody3D and not o[4] is Vehicle and ((self as Bus).to_stop() < 20.0 or (self as Bus)._away < 12.0): # khách đứng đợi sát mép trạm không chặn xe
			margin = -0.2
		var hx := float(o[1]) + wide + margin
		var hz := float(o[2]) + 0.15
		for i in line.size():
			if i * 1.3 >= _gap:
				break
			var q := inv * line[i]
			if absf(q.x) < hx and absf(q.z) < hz + (wide if absf((inv.basis * fore).z) < 0.7 else 0.0) and absf(q.y) < 2.5:
				_gap = maxf(i * 1.3 - 0.65, 0.0)
				_gap_v = clampf((o[3] as Vector3).dot(fore), 0.0, 30.0)
				blocker = o[4]
				hit = o
				break
	_dodge(hit, nose)
	_cross(nose)


## Vật đứng yên giữa làn (xe đậu, xe hỏng, người): lách sang trái nếu đường còn chỗ và không có xe ngược chiều.
func _dodge(o: Array, nose: float) -> void:
	if o.is_empty() or (o[3] as Vector3).length() > 0.4 or _gap > 26.0 or _goal > 0.0 and _odo < _hold_shift - 6.0 and stuck < 3.0:
		return
	var car := o[4] as TrafficCar
	if car and (car.mode == RAIL or car.mode == STEER) and not (car is Bus and (car as Bus).halted() and passes(car)): # xe buýt đang đỗ trạm thì được vượt
		return
	if car == null and not (o[4] is Vehicle and (o[4] as Vehicle).rider == null) and stuck < 5.0: # người, xe người chơi: chờ một lúc đã
		return
	if _gap < 1.6: # sát quá, không đủ chỗ đánh lái
		return
	var at := nose + _gap + float(o[2])
	var p := _point(at, 0.0)
	var q := _point(at + 1.0, 0.0)
	var left := Vector3(q.z - p.z, 0, -(q.x - p.x)).normalized()
	var inv: Transform3D = o[0]
	var most := -INF
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			most = maxf(most, (inv.affine_inverse() * Vector3(x * float(o[1]), 0, z * float(o[2])) - p).dot(left))
	var need_ := most + float(spec.half.x) + 0.45
	var room := INF
	for i in 4:
		room = minf(room, _room(at - 4.0 + i * 2.5))
	if need_ <= 0.0 or need_ > room + (0.6 if spec.bike else 0.0):
		return
	var fore := forward()
	for v: Array in traffic.things:
		if not is_instance_valid(v[4]) or v[4] == self or v[4] == o[4]:
			continue
		var rel: Vector3 = (v[5] as Vector3) - global_position
		var along := rel.dot(fore)
		if along > 0.0 and along < 48.0 and (v[3] as Vector3).dot(fore) < -0.5 and absf(rel.dot(left)) < 5.5:
			return
	_goal = need_
	_hold_shift = _odo + _gap + float(o[2]) * 2.0 + span() + 1.0


func _room(d: float) -> float:
	for k in route:
		var ln: float = traffic.segs[k].len
		if d <= ln:
			return traffic.room[traffic.index(k, d)]
		d -= ln
	return 0.0


## Xe này có được vượt chiếc xe buýt đang đỗ trạm không.
func passes(_o: TrafficCar) -> bool:
	return true


## Ngã tư: xin giữ lối rẽ trước khi vào, chưa được thì dừng ở vạch.
func _cross(nose: float) -> void:
	var d := -nose
	for i in route.size():
		var k := route[i]
		if d > 0.0 and (traffic.segs[k].hit as PackedInt32Array).size() > 0:
			if d > speed * speed / (2.0 * SLOW) + 7.0:
				return
			_far_enough()
			if self in traffic.held.get(k, []):
				d += float(traffic.segs[k].len)
				continue
			_wait_x = _wait_x + 0.1 if speed < 0.3 else 0.0
			if i + 1 < route.size() and traffic.reserve(self, k, route[i + 1], _wait_x > 7.0):
				_wait_x = 0.0
				return
			if d < _gap:
				_gap = maxf(d + KEEP * 0.5, 0.0)
				_gap_v = 0.0
				blocker = null
			return
		d += float(traffic.segs[k].len)


## Mấy xe NPC chờ nhau thành vòng: chiếc số nhỏ nhất đi trước, coi như chiếc đang chắn đã nhường.
func _untie() -> void:
	if _clock < _ghost_until:
		return
	var c := blocker as TrafficCar if is_instance_valid(blocker) else null
	for i in 8:
		if c == null or c.mode != RAIL or c.stuck < 3.0 or c._by_id < _by_id:
			return
		if c == self:
			_ghost = blocker as TrafficCar
			_ghost_until = _clock + 4.0
			return
		c = c.blocker as TrafficCar if is_instance_valid(c.blocker) else null


## Xe máy không người lái đổ hay bị đẩy ra giữa làn, lách không được: đẩy dạt sang mép phải cho cả hàng xe đi tiếp.
func _clear_way(v: Vehicle) -> void:
	if v.rider or not v.spec.bike or v.loose or v is TrafficCar and (v as TrafficCar).mode != LEFT or _odo + _clock < _shove_at:
		return
	_shove_at = _odo + _clock + 3.0
	v.shove(global_basis.x * 3.4 + Vector3.UP * 0.4, v.global_position + Vector3.UP * 0.3)


## Người chơi chắn đường thì bấm còi, chờ lâu thì bấm nữa.
func _honk_at(delta: float) -> void:
	var by_player := is_instance_valid(blocker) and (blocker == traffic.player or blocker is Vehicle and (blocker as Vehicle).rider != null)
	if not by_player or speed > 1.5:
		_horn = minf(_horn, 1.6) if _horn > 0.0 else 1.6
		return
	_horn -= delta
	if _horn <= 0.0:
		_horn = randf_range(3.0, 7.0)
		if _far < 90.0:
			traffic.honk(self)


# ---------- va chạm ----------

func _off_rail() -> void:
	if mode != RAIL:
		return
	traffic.release(self)
	mode = HURT
	_calm_t = 0.0
	_ride = global_position.y
	_ride_v = 0.0
	_pitch = asin(clampf(forward().y, -1.0, 1.0))
	_roll = 0.0


func shove(dv: Vector3, at: Vector3) -> void:
	if puppet:
		if dv.length() > 0.8:
			traffic.shared.push_car(self, dv, at)
		return
	if rider or mode in [LEFT, STOWED]:
		super(dv, at)
		return
	if dv.length() < 0.8:
		return
	_off_rail()
	_calm_t = 0.0
	if spec.bike and dv.length() > 3.0 and _aboard():
		_spill((planar() + dv * 0.8).limit_length(26.0) + Vector3.UP * clampf(dv.length() * 0.22, 1.2, 4.0))
	super(dv, at)


func blasted(way: Vector3, k: float) -> void:
	if puppet:
		return
	if not rider and mode in [RAIL, HURT, STEER]:
		_off_rail()
		if _aboard() and spec.bike:
			_spill(way * (4.0 + 9.0 * k) + Vector3.UP * 4.0 * k)
	super(way, k)


func explode() -> void:
	if not rider and _aboard():
		_off_rail()
		_spill(Vector3(randf_range(-3, 3), 6.0, randf_range(-3, 3)))
	super()


## Xe đang chạy trên làn không tự va chạm, nên tới sát xe khác mà chưa dừng kịp thì tính cú húc ở đây.
func _ram() -> void:
	if speed < 1.2 or not is_instance_valid(blocker) or not blocker is Vehicle or _gap > 0.5:
		return
	var o := blocker as Vehicle
	if gap(o.global_position) > float(o.spec.half.z) + 0.6 or o.gap(global_transform * Vector3(0, 0, -float(spec.half.z))) > 0.25:
		return
	var way := forward()
	var into := (planar() - o.planar()).dot(way)
	if into < 1.2:
		return
	if o is TrafficCar and (o as TrafficCar).mode == RAIL and into < 7.0: # hai xe NPC: kịp hãm, không húc nhau văng khỏi làn
		speed = 0.0
		return
	var mine: float = MASS[kind]
	var his: float = MASS[o.kind]
	var at := global_transform * Vector3(0, 0.6, -float(spec.half.z))
	o.shove(way * into * mine / (mine + his), at)
	shove(-way * into * his / (mine + his), at)


# ---------- mỗi nhịp ----------

func board(p: Player) -> void:
	if puppet:
		traffic.shared.take_car(self)
	mode = LEFT
	super(p)


func _physics_process(delta: float) -> void:
	if puppet:
		return
	if rider or mode == LEFT:
		lost = 0.0 if rider else lost + delta
		super(delta)
		if rider == null and not is_physics_processing(): # xe bỏ lại: vẫn đếm giờ để dọn
			set_physics_process(true)
		return
	_clock += delta
	_was = _now
	match mode:
		RAIL:
			_rail(delta)
			_ram()
		HURT:
			_settle_down(delta)
		STEER:
			_steer_back(delta)


func _settle_down(delta: float) -> void:
	drive(delta, 0.0, 0.0, false, true)
	if _aboard():
		_prop = 0.0
	_now = global_transform
	for c: Array in cast: # người bị văng tìm về cạnh xe
		if (c[1] as Dictionary).has("car"):
			(c[1] as Dictionary).pos = global_position - global_basis.x.slide(Vector3.UP).normalized() * (0.75 if spec.bike else float(spec.half.x) + 0.6)
	var dead := sunk or ruined() or damage and (damage.burning or damage.power() <= 0.0)
	if loose or planar().length() > 0.25:
		_calm_t = 0.0
		return
	_calm_t += delta
	if _aboard():
		if dead or fallen:
			if _calm_t > 0.8 or damage and damage.burning:
				_spill(Vector3.ZERO)
		elif _calm_t > 2.2 and (_all_back() or _calm_t > 14.0):
			lost = 0.0
			_jam = 0.0
			_back_t = 0.0
			mode = STEER
	else:
		lost += delta


## Lái thật bằng vật lý của xe về làn gần nhất, tới nơi thì chạy theo làn tiếp.
func _steer_back(delta: float) -> void:
	lost += delta
	_think -= 1
	if _think <= 0:
		_think = 12
		var on := traffic.snap(global_position, forward(), need(), 1.7 if not spec.bike else 3.6, 0.86)
		if not on.is_empty():
			var b := global_transform
			_on_rail(on[0], minf(float(on[1]) + absf(float(spec.axle[0])), float(traffic.segs[on[0]].len)))
			mode = RAIL
			_slide = Vector3.ZERO
			_slew = 0.0
			_pose_rail(0.0)
			_slide = b.origin - global_position
			_slew = angle_difference(_yaw(), atan2(b.basis.z.x, b.basis.z.z))
			_pose_rail(0.0)
			_yaw_was = _yaw()
			speed = maxf(speed, 0.0)
			return
	if lost > 18.0: # kẹt: nằm chờ tới khi khuất mắt thì được dọn
		drive(delta, 0.0, 0.0, false, true)
		_prop = 0.0
		return
	var goal := _lane_ahead()
	var q := to_local(goal)
	var a := atan2(q.x, -q.z)
	var gas := 0.0
	var helm := clampf(a * 1.8, -1.0, 1.0)
	_back_t -= delta
	if _back_t > 0.0 or absf(a) > 2.0 and spec.bike == false:
		helm = -signf(a)
		gas = -0.6 if speed > -2.2 else 0.0
	elif speed < 3.6:
		gas = 0.55
	var p := traffic.player
	var near := to_local(p.global_position)
	var stop := p.riding == null and absf(near.x) < float(spec.half.x) + 0.6 and near.z < 0.0 and near.z > -float(spec.half.z) - 4.0
	drive(delta, 0.0 if stop else gas, helm, false, stop)
	_prop = 0.0
	if mode != STEER or loose or fallen or sunk:
		if mode == STEER:
			mode = HURT
			_calm_t = 0.0
		return
	_jam = _jam + delta if absf(speed) < 0.3 and not stop else 0.0
	if _jam > 1.0:
		_jam = 0.0
		_back_t = 1.8 if _back_t <= 0.0 else 0.0


func _lane_ahead() -> Vector3:
	var on := traffic.snap(global_position, forward(), need(), 16.0, 0.3)
	if on.is_empty():
		on = traffic.snap(global_position, forward(), need(), 16.0, -1.0)
	if on.is_empty():
		return global_transform * Vector3(0, 0, -8)
	var k: int = on[0]
	var d := minf(float(on[1]) + 7.0, float(traffic.segs[k].len))
	return traffic.pts[traffic.index(k, d) + 1]


# ---------- hình ảnh ----------

func _process(delta: float) -> void:
	if rider or mode == LEFT:
		super(delta)
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		_far = cam.global_position.distance_to(_now.origin)
	if _far > 280.0:
		return
	for c: Array in cast:
		var r: Rider = c[0]
		if r.visible:
			r.look(_far)
	if spec.bike and _aboard():
		(cast[0][0] as Rider).foot_down(_down if mode == RAIL else (1.0 if absf(speed) < 0.6 else 0.0))
	_draw(Engine.get_physics_interpolation_fraction())
	if puppet:
		_shell.global_transform = pose
		if _seats:
			_seats.global_transform = pose


func _draw(t: float) -> void:
	if _far > 80.0 and mode == RAIL: # xa: chỉ dời cả xe, bánh và tay lái không cần quay
		_shell.global_transform = _was.interpolate_with(_now, t) * Transform3D(Basis(Vector3.BACK, _bank), Vector3.ZERO)
		_seats.global_transform = _shell.global_transform
		_tail(1 if lights_on else 0)
		return
	super(t)
	if _seats:
		_seats.global_transform = _shell.global_transform


func _steer_angle() -> float:
	if mode != RAIL:
		return super()
	return clampf(_angle, -0.24, 0.24) if spec.bike else _angle # tay người lái đứng yên nên ghi đông chỉ quay ít


func _tail(level: int) -> void:
	super(2 if braking and rider == null and mode == RAIL else level)


## Đèn đêm. `beam`: rọi sáng thật xuống đường.
func glow(on: bool, beam: bool) -> void:
	if rider:
		return
	if on != lights_on or on and beam and _lamps.is_empty():
		if on and beam:
			lights_on = false
			set_lights(true)
		else:
			lights_on = on
			if not ruined():
				for f: Array in _front_lights:
					(f[0] as MeshInstance3D).set_surface_override_material(f[1], VehicleModels.lamp(on))
	for k in _lamps.size():
		_lamps[k].visible = on and beam and not _dark_lamps.has(k)


## Những người vừa rời xe này, còn ở ngoài đường.
func _m_people() -> Array:
	return traffic.crowd.brawlers.filter(func(b: Brawler) -> bool: return b.who.get("car") == self)
