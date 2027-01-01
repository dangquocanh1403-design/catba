class_name Bus
extends TrafficCar
## Một xe buýt đang ở gần người chơi (scripts/bus_lines.gd). Chạy trên tuyến đo sẵn như xe NPC, thêm: dừng đúng trạm, mở cửa, khách lên xuống.

const STAY := 9.0 # giây đỗ ở trạm
const BRAKE := 1.15 # m/s²: phanh êm vào trạm
const DOOR := 1.1 # giây mở hết cửa
const SWING := 1.45 # rad

var lines: BusLines
var line: Dictionary
var unit := {} # chiếc xe tương ứng trong bảng giờ chạy
var info: Dictionary # ghế, cửa, sàn: vehicles/xe_buyt.json
var next := 0 # trạm sắp tới (thứ tự trong line.stops)
var dwell := 0.0 # giây còn đỗ
var wide := 0.0 # cửa mở tới đâu 0..1
var guest: BusRide # người chơi đang ngồi trên xe
var afar := 0.0 # giây còn coi như có người chơi ở máy khác đang ngồi
var afar_hold := 0.0 # người đó đang bước lên, xuống
var way := 0.0 # vẽ theo máy khác: quãng trên tuyến
var hold := false # người chơi đang bước lên, xuống: chưa đóng cửa
var _leaves: Array = [] # [cánh cửa, chiều quay]
var _cabin: OmniLight3D
var _full := 0.6
var _away := 99.0 # giây từ lúc rời trạm
var _nudge := 0.0 # tới lúc này còn nhích qua người đứng chắn ở trạm
var _patience := 0.0 # giây còn chịu nhường xe vượt


func need() -> int:
	return line.bit


func crew(crowd: Crowd, i: int) -> void:
	_by_id = 100 + i
	_manner = 1.0
	_seat(crowd, "nam_so_mi", "lai", i, Vector3.ZERO)
	(cast[0][0] as Rider).visibility_range_end = 130.0
	var seats: Array = info.seats
	var step := maxi(seats.size() / 9, 2)
	for k in range(i % step, seats.size(), step):
		_seat(crowd, Rider.PEOPLE[(k + i) % 3], "khach", i * 3 + k, Vector3(seats[k][0], seats[k][1], seats[k][2]))
		(cast[-1][0] as Rider).set_meta("ghe", k)
	for n: Node3D in _shell.find_children("canh_*", "Node3D", true, false):
		_leaves.append([n, -1.0 if str(n.name).ends_with("truoc") else 1.0])


## Người ngồi lên ghế `k` thì khách đang ngồi đó nhường.
func seat_free(k: int) -> void:
	for c: Array in cast:
		var r: Rider = c[0]
		if r.has_meta("ghe") and int(r.get_meta("ghe")) == k:
			r.visible = false


## Ở mỗi trạm có người lên, người xuống.
func _change_people() -> void:
	_full = clampf(_full + randf_range(-0.35, 0.35), 0.25, 0.9)
	for c: Array in cast:
		var r: Rider = c[0]
		if r.has_meta("ghe") and randf() < 0.5:
			r.visible = randf() < _full and not (guest and guest.seat == int(r.get_meta("ghe")))


# ---------- chỗ trên tuyến ----------

## Quãng của giữa xe tính từ đầu tuyến.
func along() -> float:
	if puppet:
		return way
	return fposmod(float(line.begin[route[0] - int(line.base)]) + s + float(spec.axle[0]), line.len)


## Còn bao xa tới chỗ đỗ của trạm sắp tới.
func to_stop() -> float:
	var d := fposmod(float(line.stops[next].s) - along(), line.len)
	return 0.0 if d > float(line.len) - 6.0 else d


func resync() -> void:
	next = lines.after(line, along() - 0.5)
	dwell = 0.0


func _on_rail(k: int, d: float) -> void:
	super(k, d)
	if d < 12.0: # trục sau còn ở đoạn trước
		var before: int = int(line.base) + posmod(k - int(line.base) - 1, (line.begin as PackedFloat32Array).size())
		route.insert(0, before)
		s = d + float(traffic.segs[before].len)
		_far_enough()
	resync()


func start(k: int, d: float) -> void:
	wide = 0.0
	super(k, d)
	_change_people()
	_swing()


func stow() -> void:
	super()
	wide = 0.0


func halted() -> bool:
	return mode == RAIL and dwell > 0.0 and speed < 0.05


func boarding() -> bool:
	return halted() and wide > 0.6


## Ở trạm, người đứng đợi sát mép không chặn xe; đứng lấn ra lòng đường thì xe chờ 4 giây rồi nhích lên, gạt người ấy sang bên.
func squeeze(margin: float) -> float:
	var left := fposmod(along() + 5.0 - float(line.stops[posmod(next - 1, (line.stops as Array).size())].s), line.len) # +5: có lúc mở cửa hơi sớm hơn điểm đỗ
	if to_stop() > 20.0 and left > 20.0:
		return margin
	if stuck > 4.0:
		_nudge = _clock + 5.0
	return -0.55 - float(spec.half.x) * 0.5 if _clock < _nudge else -0.2


## Từ vẽ theo thành tự chạy tiếp.
func resume() -> void:
	var at := global_transform
	var v := speed
	var was := [next, dwell, wide]
	var front := fposmod(way + absf(float(spec.axle[0])), line.len)
	var j := (line.begin as PackedFloat32Array).bsearch(front, false) - 1
	_on_rail(int(line.base) + j, front - float(line.begin[j]))
	next = was[0]
	dwell = was[1]
	wide = was[2]
	_settle_on(at, v)


func _rail(delta: float) -> void:
	afar -= delta
	afar_hold -= delta
	if dwell > 0.0:
		_cap = 0.0
		if speed < 0.05:
			if hold or afar_hold > 0.0:
				dwell = maxf(dwell, 2.6)
			dwell -= delta
			if dwell < 2.2 and _patience > 0.0 and _overtaken(): # xe khác đang vượt ngang hông: chờ nó qua rồi mới đóng cửa chạy
				dwell = 2.2
				_patience -= delta
			if dwell <= 0.0:
				dwell = 0.0
				next = (next + 1) % (line.stops as Array).size()
	else:
		var left := to_stop()
		if left <= 0.08 or left < 4.0 and stuck > 1.5 and blocker != null and not blocker is Vehicle: # người đợi đứng chắn sát trạm: mở cửa luôn ở đó
			speed = 0.0
			_patience = 20.0
			dwell = STAY if guest == null and afar <= 0.0 else 6.5
			_cap = 0.0
			_change_people()
			lines.arrived(self)
		else:
			_cap = maxf(sqrt(2.0 * BRAKE * maxf(left - 0.5, 0.0)), 0.5)
	_away += delta
	if dwell > 0.0:
		_away = 0.0
	elif _away < 7.0 and _patience > 0.0 and _overtaken(): # vừa lăn bánh mà có xe vượt tới: hãm lại cho nó nhập làn
		_cap = 0.0
		_patience -= delta
	var open_now := dwell > 1.8 and speed < 0.05
	var was := wide
	wide = move_toward(wide, 1.0 if open_now else 0.0, delta / DOOR)
	if _far < 25.0 and (was == 0.0 and wide > 0.0 or was == 1.0 and wide < 1.0):
		Sounds.play("cua_xe_mo" if open_now else "cua_xe_dong", "DongCo", 0.6 * clampf(1.2 - _far / 25.0, 0.0, 1.0), 0.8)
	if wide > 0.0:
		_cap = 0.0
	super(delta)
	if dwell > 0.0:
		stuck = 0.0


## Đang tới trạm ở trước ngã tư thì chưa xin qua ngã tư, để khỏi giữ đường trong lúc đỗ.
func _cross(nose: float) -> void:
	var reach := to_stop() if dwell <= 0.0 else 0.0
	var d := -nose
	for k in route:
		if d > 0.0 and (traffic.segs[k].hit as PackedInt32Array).size() > 0 and not self in traffic.held.get(k, []):
			if d > reach + 0.5:
				return
			break
		d += float(traffic.segs[k].len)
	super(nose)


## Có xe đang lách ra để vượt, còn ở ngang hông hoặc chưa kịp nhập lại làn trước mũi.
func _overtaken() -> bool:
	for c: TrafficCar in traffic.cars:
		if c == self or c.mode != RAIL or maxf(c.shift, c._goal) < 0.4 or c.global_position.distance_squared_to(global_position) > 1600.0 or c.forward().dot(forward()) < 0.5:
			continue
		var at := to_local(c.global_position)
		var long := float(spec.half.z) + float(c.spec.half.z)
		if absf(at.x) < 6.0 and at.z < long + 4.0 + maxf(c.speed - speed, 0.0) * 2.5 and at.z > -long - 9.0:
			return true
	return false


## Sắp tới trạm của mình thì xếp hàng sau xe buýt đang đỗ, không vượt.
func passes(o: TrafficCar) -> bool:
	return to_stop() > 45.0 + o.global_position.distance_to(global_position)


# ---------- cửa ----------

## Chỗ đứng ngoài cửa `i`, hệ xe.
func door_out(i: int) -> Vector3:
	return Vector3(float(info.door_x) + 0.75, 0.0, float(info.doors[i][0]))


func _swing() -> void:
	var a := smoothstep(0.0, 1.0, wide) * SWING
	for l: Array in _leaves:
		(l[0] as Node3D).rotation.y = a * float(l[1])


func _draw(t: float) -> void:
	super(t)
	if _far < 90.0:
		_swing()
	var lit := guest != null and traffic.night
	if lit and _cabin == null:
		_cabin = OmniLight3D.new()
		_cabin.light_color = Color("fff0d8")
		_cabin.light_energy = 0.7
		_cabin.omni_range = 5.5
		_cabin.position = Vector3(0, float(info.roof) - 0.25, 0)
		_seats.add_child(_cabin)
	if _cabin:
		_cabin.visible = lit


func explode() -> void:
	super()
	for c: Array in cast:
		(c[0] as Rider).visible = false
