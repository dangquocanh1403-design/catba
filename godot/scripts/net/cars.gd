class_name NetCars
extends Node
## Xe trong thế giới chung, phía máy khách. Máy chủ giữ xe nào ai đang lái, đậu ở đâu; máy của người lái tính vật lý rồi gửi lên, máy khác chỉ vẽ theo.
## Mã xe: 0 trở lên là thứ tự trong data/vehicles.json; OWN + slot là xe khác mà người đó đang lái (xe mua, xe thuê, xe NPC), mỗi người một chiếc.

var main: Node
var net: NetNode
var me := 0
var _by := {} # mã -> slot người lái, 0 là đang đậu
var _ghost := {} # mã -> xe riêng của người khác
var _dead := {} # mã -> xe hỏng
var _at := {} # mã -> chỗ máy chủ biết (để nhận ra xe bị mình xô đi)
var _mine := -1 # mã xe mình đang lái
var _own: Vehicle # xe riêng đã báo với máy chủ
var _tell := 0.0
var _hum := {} # mã -> AudioStreamPlayer3D
var _seats := {} # người -> BackSeat


func _init(root: Node, n: NetNode) -> void:
	main = root
	net = n
	name = "Cars"
	process_priority = -6


func fixed() -> int:
	return NetProto.fixed()


func car(id: int) -> Vehicle:
	if id >= 0 and id < fixed():
		return main.fleet.cars[id]
	if id == NetProto.OWN + me:
		return _own if is_instance_valid(_own) else null
	if id >= NetProto.NPC and id != NetProto.NONE:
		var c := (net.client.scene as NetScene).car(id - NetProto.NPC)
		return c if c != null and c in main.traffic.cars else null
	var g: Variant = _ghost.get(id)
	return g if is_instance_valid(g) else null


func id_of(v: Vehicle) -> int:
	var i: int = main.fleet.cars.find(v)
	if i >= 0 and i < fixed():
		return i
	if v == _own:
		return NetProto.OWN + me
	for k: int in _ghost:
		if is_instance_valid(_ghost[k]) and _ghost[k] == v:
			return k
	if v is TrafficCar:
		var n := (net.client.scene as NetScene).id_of(v)
		return NetProto.NPC + n if n >= 0 else -1
	return -1


## Vừa vào thế giới chung: xe nào máy chủ không nhắc tới thì đang ở chỗ cũ của nó.
func begin(slot: int, list: Array) -> void:
	end()
	me = slot
	main.fleet.shared = self
	var told := {}
	for c: Dictionary in list:
		told[c.id] = true
	net.client.boats.begin(slot, told)
	for i in fixed():
		var v := car(i)
		if not told.has(i) and v.rider == null and (v.ruined() or v.sunk or _off(v.global_transform, v.home) > 0.5):
			v.go_home()
		_at[i] = v.global_transform
	for c: Dictionary in list:
		on_car(c)


func end() -> void:
	for p: NetPerson in net.client.people.values():
		off(p)
	for k: int in _by.keys():
		_empty(k)
	for k: int in _ghost.keys():
		_remove(k)
	for id: int in _dead:
		if car(id):
			car(id).remove_meta("hong")
	_by.clear()
	_dead.clear()
	_at.clear()
	_mine = -1
	_own = null
	main.fleet.shared = null


static func _off(a: Transform3D, b: Transform3D) -> float:
	return Vector2(a.origin.x - b.origin.x, a.origin.z - b.origin.z).length() + (1.0 if a.basis.z.dot(b.basis.z) < 0.97 else 0.0)


func ghosts() -> Array:
	return _ghost.values().filter(func(g: Variant) -> bool: return is_instance_valid(g) and g.visible)


## Xe bạn đang dừng sát bên, còn ghế sau: bấm phím xe là ngồi sau.
func lift(p: Player) -> Vehicle:
	var all := ghosts()
	for i: int in _by:
		if i < fixed() and _by[i] != 0:
			all.append(car(i))
	for v: Vehicle in all:
		if v.visible and absf(v.speed) < 0.6 and not v.fallen and v.global_position.distance_squared_to(p.global_position) < 60.0 and v.gap(p.global_position) < 1.8 and v.free_seat() >= 0:
			return v
	return null


# ---------- mình lái ----------

func _process(delta: float) -> void:
	if not net.live:
		return
	var p: Player = main.player
	var v := p.riding as Vehicle
	var id := -1
	if v != null and v.rider == p:
		id = id_of(v)
		if id < 0 or id >= NetProto.OWN and id != NetProto.OWN + me: # xe mua, thuê, lấy của NPC
			_own = v
			id = NetProto.OWN + me
	if id != _mine or v != null and v == _own and not v.has_meta("da_bao"):
		if _mine >= 0 and car(_mine) != null:
			_park(_mine)
		_mine = id
		if id >= 0:
			_by[id] = me
			if v == _own:
				v.set_meta("da_bao", true)
			net.car_take.rpc_id(1, id, v.kind if id >= NetProto.OWN else "", _paint(v) if id >= NetProto.OWN else "", v.global_transform)
	_tell -= delta
	if _tell > 0.0:
		return
	_tell = 0.5
	for i: int in _at.keys(): # xe đậu mà mình vừa xô đi, vừa gọi tới, vừa làm cháy
		var c := car(i)
		if c == null:
			if i == NetProto.OWN + me:
				_at.erase(i)
				net.car_drop.rpc_id(1)
			continue
		if _by.get(i, 0) == 0 and c.rider == null and not c.is_physics_processing() and c.settled and (_off(c.global_transform, _at[i]) > 0.4 or wreck(c) and not _dead.get(i, false)):
			if c.global_position.distance_to(p.global_position) < 90.0:
				_park(i)


func _park(id: int) -> void:
	var c := car(id)
	_by[id] = 0
	_at[id] = c.global_transform
	_dead[id] = wreck(c)
	if c.has_meta("da_bao"):
		c.remove_meta("da_bao")
	net.car_park.rpc_id(1, id, c.global_transform, c.fuel, _dead[id])


static func wreck(c: Vehicle) -> bool:
	return c.ruined() or c.sunk or c.damage != null and c.damage.engine <= VehicleDamage.DEAD


static func _paint(v: Vehicle) -> String:
	return "#" + (v.paint as Color).to_html(false) if v.paint is Color else str(v.paint)


## Ghi phần xe vào gói vị trí của mình. Trả về mode và mười byte thêm.
func record() -> Array:
	var p: Player = main.player
	var extra := PackedByteArray()
	if p.riding is BackSeat:
		var g := p.riding as BackSeat
		var k := id_of(g.car)
		if g.phase != BackSeat.SEATED:
			return [NetProto.WALK, extra, p.global_position, p._body.global_rotation.y]
		if k >= 0:
			extra.resize(3)
			extra.encode_u16(0, k)
			extra[2] = g.seat
			return [NetProto.SEAT, extra, p.global_position, p._body.global_rotation.y]
	if p.riding is Boat:
		return net.client.boats.record(p.riding)
	if p.riding is BusRide:
		var b := p.riding as BusRide
		if b.phase != BusRide.RIDE:
			return [NetProto.WALK, extra, p.global_position, p._body.global_rotation.y]
		extra.resize(3)
		extra.encode_u16(0, NetProto.NPC + (net.client.scene as NetScene).id_of(b.bus))
		extra[2] = b.seat
		return [NetProto.SEAT, extra, p.global_position, p._body.global_rotation.y]
	var v := p.riding as Vehicle
	if v == null or _mine < 0:
		extra.resize(NetProto.EXTRA[NetProto.RIDE])
		extra.encode_u16(0, NetProto.NONE)
		return [NetProto.RIDE, extra, p.global_position, p._body.global_rotation.y]
	if v.state != Vehicle.DRIVING:
		return [NetProto.WALK, extra, p.global_position, p._body.global_rotation.y]
	extra.resize(NetProto.EXTRA[NetProto.RIDE])
	var turn := v._shell.global_basis.orthonormalized().get_euler()
	extra.encode_u16(0, _mine)
	extra.encode_s16(2, roundi(turn.x / PI * 32767.0))
	extra.encode_s16(4, roundi(turn.z / PI * 32767.0))
	extra.encode_s8(6, roundi(clampf(v._helm, -1.0, 1.0) * 127.0))
	extra.encode_s8(7, roundi(clampf(v.speed * 2.5, -127.0, 127.0)))
	extra[8] = (1 if v.lights_on else 0) | (2 if v.braking else 0) | (4 if v.loose or v.fallen or v.sunk else 0) | (v.horns % 4) << 4
	extra[9] = roundi(clampf(v.lift / PI, 0.0, 1.0) * 255.0)
	return [NetProto.RIDE, extra, v._shell.global_position, turn.y]


# ---------- máy chủ báo ----------

## c: id, by, at (Transform3D), fuel, dead, và kind, paint với xe riêng.
func on_car(c: Dictionary) -> void:
	var id: int = c.id
	if id >= NetProto.BOAT:
		net.client.boats.on_boat(c)
		return
	var was: int = _by.get(id, 0)
	_by[id] = c.by
	if c.by == me and id == _mine: # máy chủ đồng ý
		return
	if id >= NetProto.OWN and id != NetProto.OWN + me:
		var g := car(id)
		if g != null and (g.kind != c.kind or _paint(g) != c.paint):
			_remove(id)
			g = null
		if g == null:
			if not Vehicle.KINDS.has(c.kind):
				return
			g = Vehicle.new()
			g.name = "XeCua_%d" % (id - NetProto.OWN)
			g.terrain = main.terrain
			g.road_dist = main._road_dist
			g.sea_level = main.player.sea_level
			g.launch(c.kind, Color(c.paint) if str(c.paint).begins_with("#") else c.paint, c.at)
			main.fleet.add_child(g, true)
			if g.spec.bike and not g.pedalled():
				g.keep_hat(Rider.HELMETS[id % Rider.HELMETS.size()])
			_ghost[id] = g
	var v := car(id)
	if v == null:
		return
	if was != c.by:
		_empty(id)
	_dead[id] = c.dead
	_at[id] = c.at
	if c.by == 0:
		if v.rider == main.player:
			return
		v.fuel = c.fuel
		_show(v, true)
		if c.get("home", false):
			v.go_home()
			_at[id] = v.global_transform
		else:
			if v.fallen or v.loose:
				v.stand_up()
			v.global_transform = c.at
			v.speed = 0.0
			v._now = c.at
			v._was = c.at
			v.settled = false
			v.settle()
			_at[id] = v.global_transform
			v._draw(1.0)
		if c.dead:
			v.set_meta("hong", true)
		elif v.has_meta("hong"):
			v.remove_meta("hong")
	elif c.by != me and not net.client.people.has(c.by): # người lái ở xa: xe không còn ở chỗ cũ
		_show(v, false)


func on_gone(id: int) -> void:
	_empty(id)
	_by.erase(id)
	_at.erase(id)
	_dead.erase(id)
	_remove(id)


## Không được lái (người khác nhanh hơn) hay không được ngồi ghế này.
func on_no(id: int, why: String) -> void:
	if id == _mine:
		_mine = -1
	if id >= NetProto.BOAT and id < NetProto.NPC:
		net.client.boats.refused(id)
	var p: Player = main.player
	if p.riding is Vehicle or p.riding is BackSeat:
		p.riding.release()
	main.hud.say(why, 3.0)


func _remove(id: int) -> void:
	var g: Variant = _ghost.get(id)
	_ghost.erase(id)
	if is_instance_valid(g):
		if main.player.riding is BackSeat and main.player.riding.car == g:
			main.player.riding._scramble()
		(g as Vehicle).drop_guests()
		g.queue_free()


func _show(v: Vehicle, on: bool) -> void:
	v.visible = on
	v._shell.visible = on
	v._hull_col.disabled = not on
	if v._spare and not on:
		v._spare.visible = false


# ---------- người khác lái ----------

## Vẽ xe và người lái theo hai gói a, b. Trả về false nếu máy này không biết xe đó.
func drive(p: NetPerson, slot: int, a: Dictionary, b: Dictionary, k: float, delta: float) -> bool:
	var id: int = b.car
	if id >= NetProto.BOAT:
		if p.on_car >= 0 and p.on_car != id:
			off(p)
		var yes: bool = id < NetProto.NPC and net.client.boats.drive(p, slot, a, b, k)
		if not yes:
			off(p)
		return yes
	var v := car(id)
	if v == null or _by.get(id, 0) != slot:
		off(p)
		return false
	if v.rider != p:
		_mount(p, v, id)
	if a.mode != NetProto.RIDE or a.car != id:
		a = b
	var turn := Quaternion.from_euler(Vector3(a.pitch, a.yaw, a.roll)).slerp(Quaternion.from_euler(Vector3(b.pitch, b.yaw, b.roll)), k)
	var at := Transform3D(Basis(turn), (a.at as Vector3).lerp(b.at, k))
	if (a.at as Vector3).distance_to(b.at) > 30.0:
		at.origin = b.at
	v.speed = lerpf(a.speed, b.speed, k)
	v._helm = lerpf(a.helm, b.helm, k)
	v.lift = lerpf(a.lift, b.lift, k)
	v.braking = b.bits & 2
	v.fallen = b.bits & 4
	v._turned = wrapf(v._turned + v.speed * delta / float(v.spec.r), 0.0, TAU)
	v._crank = wrapf(v._crank + minf(absf(v.speed) * 0.9, Vehicle.CADENCE) * delta, 0.0, TAU)
	v._foot_down = move_toward(v._foot_down, 1.0 if absf(v.speed) < 0.5 else 0.0, delta * 5.0)
	v._prop = move_toward(v._prop, 0.0, delta * 4.0)
	v._bank = 0.0
	var flat := Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin)
	v.global_transform = flat
	v._was = flat
	v._now = flat
	v._draw(1.0)
	v._shell.global_transform = at
	v.set_lights(b.bits & 1)
	var horn: int = b.bits >> 4
	if horn != p.horn and p.horn >= 0 and v.global_position.distance_to(main.player.global_position) < 70.0:
		Sounds.play(v.spec.horn, "DongCo", 0.5)
	p.horn = horn
	v._figure(delta)
	p._body.visible = p.dressed
	_sing(id, v)
	return true


func _mount(p: NetPerson, v: Vehicle, id: int) -> void:
	off(p)
	if v.rider == main.player:
		v.release()
	if v.loose:
		v._drop_loose()
	v.remote = true
	v._asleep(true)
	v.slip = 0.0
	v.twist = 0.0
	v._jolt = Vector2.ZERO
	v.settled = true
	_show(v, true)
	if is_instance_valid(v._pose):
		v._pose.queue_free()
	v._pose = RidePose.new()
	var sk: Skeleton3D = p._body.find_children("*", "Skeleton3D", true, false)[0]
	sk.add_child(v._pose)
	sk.move_child(v._pose, 0)
	v.rider = p
	v.state = Vehicle.DRIVING
	v._stand = Transform3D(Basis.IDENTITY, v.global_position)
	p._col.disabled = true
	p.on_car = id
	SafetyGear.of(p).attach(v)
	p.gear.finish()


## Khách ngồi sau, trên xe của người khác hay xe mình đang lái.
func sit(p: NetPerson, d: Dictionary) -> bool:
	var v := car(d.car)
	if v is Bus:
		if p.on_car >= 0 or _seats.has(p):
			off(p)
		return net.client.scene.sit(p, d)
	if v == null or not v.visible or d.seat >= BackSeat.places(v.kind).size():
		off(p)
		return false
	var g: Variant = _seats.get(p)
	if is_instance_valid(g) and g.car == v and g.seat == d.seat and not g.is_queued_for_deletion():
		p._body.visible = p.dressed
		return true
	off(p)
	p._col.disabled = true
	var s := BackSeat.new()
	v.guests.append(s)
	v.add_child(s)
	s.board(v, p, d.seat, false)
	_seats[p] = s
	return true


## Người này không còn trên xe nữa. `away`: ra khỏi tầm nhìn, xe cũng khuất theo.
func off(p: NetPerson, away := false) -> void:
	var g: Variant = _seats.get(p)
	_seats.erase(p)
	net.client.scene.up(p)
	if p.on_car >= NetProto.BOAT:
		net.client.boats.off(p)
		return
	if is_instance_valid(g) and not g.is_queued_for_deletion():
		g.release()
	if p.on_car >= 0:
		var id := p.on_car
		_empty(id)
		if away and car(id) != null: # lái đi khỏi tầm nhìn
			_show(car(id), false)


func _empty(id: int) -> void:
	if _hum.has(id):
		if is_instance_valid(_hum[id]):
			_hum[id].queue_free()
		_hum.erase(id)
	var v := car(id)
	if v == null or not v.remote:
		return
	var p := v.rider as NetPerson
	v.remote = false
	v.rider = null
	v.state = Vehicle.PARKED
	v.braking = false
	v.fallen = false
	v.lift = 0.0
	v._prop = 1.0
	v._foot_down = 0.0
	v.set_lights(false)
	if is_instance_valid(v._pose):
		v._pose.queue_free()
	v._pose = null
	if is_instance_valid(p):
		p.on_car = -1
		p.horn = -1
		p.gear.detach()
		p._body.transform = Transform3D(Basis(Vector3.UP, p._body.global_rotation.y), Vector3.ZERO)
	v._draw(1.0)


func _sing(id: int, v: Vehicle) -> void:
	var s: AudioStreamPlayer3D = _hum.get(id)
	if s == null:
		s = AudioStreamPlayer3D.new()
		var tune := load("res://sounds/%s.ogg" % v.spec.sound) as AudioStreamOggVorbis
		tune.loop = true
		s.stream = tune
		s.bus = "DongCo"
		s.unit_size = 5.0
		s.max_distance = 90.0
		v.add_child(s)
		s.play()
		_hum[id] = s
	var push := clampf(absf(v.speed) * 3.6 / float(v.spec.top), 0.0, 1.0)
	s.pitch_scale = 0.75 + push * 0.9
	s.volume_db = -10.0 + push * 7.0
