class_name NetScene
extends Node
## Người đi đường, xe NPC, xe buýt giống nhau trên mọi máy. Máy chủ không dựng map nên không tự chạy được xe NPC; nó chọn trong nhóm người đứng gần nhau
## một người "dẫn": máy đó chạy xe NPC, xe buýt như khi chơi một mình và gửi 10 lần mỗi giây, máy của người khác chỉ vẽ theo (puppet).
## Người đi bộ: mọi máy tự tính theo giờ chung nên không tốn mạng (scripts/crowd.gd). Ai làm một người tách khỏi đám đông (đánh, tông) thì máy đó gửi người ấy.
## Gói: loại (0 xe, 1 người), giờ gửi, rồi từng dòng. Việc nhờ máy khác làm (đánh, húc, giữ cửa xe buýt): npc_do.

const RATE := 0.1
const GONE := 1200 # ms không còn được nhắc tới thì cất
const DRIVER := 60000 # mã người vừa rời xe NPC = DRIVER + mã xe * 8 + thứ tự trên xe
const CAR := 18 # byte
const BUS := 24
const MAN := 17

var main: Node
var net: NetNode
var me := 0
var lead := 0
var guests := 0
var _wait := 0.0
var _bus_say := 0.0
var _carry := false
var _seen := {} # mã xe -> {from, to, t, ms}
var _men := {} # mã người -> {b, from, yaw, d, ms, by}
var _lent := {} # xe người khác đã lấy lái


func _init(root: Node, n: NetNode) -> void:
	main = root
	net = n
	name = "Scene"
	process_priority = -7


func led() -> bool:
	return net.live and lead != me


func now() -> float:
	return net.world.uptime + (Time.get_ticks_msec() - net.world.fresh) * 0.001


func begin(slot: int) -> void:
	me = slot
	lead = slot
	guests = 0
	_carry = false
	main.crowd.shared = self
	if main.traffic != null:
		main.traffic.shared = self


func end() -> void:
	if main.crowd.shared != self:
		return
	for k: int in _men.keys():
		_drop_man(k)
	if main.traffic != null:
		_adopt()
		main.traffic.shared = null
	main.crowd.shared = null
	lead = me


func others() -> Array:
	return net.client.people.values().filter(func(p: NetPerson) -> bool: return p.visible)


func lent(c: TrafficCar) -> bool:
	return Time.get_ticks_msec() - int(_lent.get(c, -600000)) < 600000


# ---------- mã xe ----------

func car(id: int) -> TrafficCar:
	var t: Traffic = main.traffic
	if t == null or id < 0:
		return null
	if id < t.fleet.size():
		return t.fleet[id]
	id -= t.fleet.size()
	for l: Dictionary in main.buses.lines if main.buses != null else []:
		if id < (l.pool as Array).size():
			return l.pool[id]
		id -= (l.pool as Array).size()
	return null


func id_of(c: TrafficCar) -> int:
	var t: Traffic = main.traffic
	var i := t.fleet.find(c)
	if i >= 0 or not c is Bus:
		return i
	i = t.fleet.size()
	for l: Dictionary in main.buses.lines:
		if (l.pool as Array).has(c):
			return i + (l.pool as Array).find(c)
		i += (l.pool as Array).size()
	return -1


# ---------- đổi người dẫn ----------

func on_lead(slot: int, n: int) -> void:
	guests = n
	if slot == lead or main.traffic == null:
		return
	var was := led()
	lead = slot
	if led() and not was:
		_yield()
	elif not led():
		_adopt()
	else:
		for id: int in _seen: # đổi sang người dẫn khác: chờ gói của người đó
			_seen[id].ms = Time.get_ticks_msec()


## Thành người xem: cất xe NPC của mình, trừ xe mình đang dùng.
func _yield() -> void:
	var t: Traffic = main.traffic
	for c: TrafficCar in t.cars.duplicate():
		if c.rider != null or c == net.client.cars._own or c.mode == TrafficCar.LEFT and c.global_position.distance_to(main.player.global_position) < 60.0:
			continue
		if c is Bus:
			if (c as Bus).guest == null:
				main.buses.retire((c as Bus).unit)
		else:
			t._stow(c)


## Thành người dẫn: những xe đang vẽ theo thì chạy tiếp từ đúng chỗ đó.
func _adopt() -> void:
	var t: Traffic = main.traffic
	for id: int in _seen.keys():
		var c := car(id)
		_seen.erase(id)
		if not c.puppet:
			continue
		c.puppet = false
		c._asleep(false)
		if c is Bus:
			(c as Bus).resume()
		elif not c.rejoin_lane():
			t._stow(c)


func _forget(id: int) -> void:
	var c := car(id)
	_seen.erase(id)
	if c == null or not c.puppet:
		return
	c.puppet = false
	if c is Bus:
		if (c as Bus).guest:
			(c as Bus).guest.thrown_out()
		main.buses.retire((c as Bus).unit)
	else:
		main.traffic._stow(c)


# ---------- gửi ----------

func _process(delta: float) -> void:
	if not net.live:
		return
	_move(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = RATE
	var ride: Object = main.player.riding
	var on := ride is BusRide or ride is BackSeat and ride.car is TrafficCar
	if on != _carry: # đang ngồi nhờ xe thì không giao xe cho người khác dẫn
		_carry = on
		net.npc_keep.rpc_id(1, on)
	if ride is BusRide and ride.bus.puppet:
		_bus_say -= RATE
		if _bus_say <= 0.0 or ride.bus.hold:
			_bus_say = 0.5
			ask(lead, ["bus", id_of(ride.bus), ride.bus.hold])
	if not main.walking or net.client.people.is_empty():
		return
	_send_men()
	if guests > 0 and not led() and main.traffic != null:
		_send_cars()


func _head(kind: int) -> PackedByteArray:
	var b := PackedByteArray([kind, 0, 0])
	b.encode_u16(1, Time.get_ticks_msec() & 0xffff)
	return b


func _send_cars() -> void:
	var out := _head(0)
	for c: TrafficCar in main.traffic.cars:
		if c.puppet or c.rider != null or c == net.client.cars._own or c.mode == TrafficCar.STOWED:
			continue
		var bus := c as Bus
		var b := PackedByteArray()
		b.resize(BUS if bus else CAR)
		var turn := c._shell.global_basis.orthonormalized().get_euler()
		b[0] = id_of(c)
		b[1] = (1 if c._aboard() else 0) | (2 if c.braking else 0) | (4 if c.fallen or c.loose else 0) | (8 if c.mode == TrafficCar.RAIL else 0) | (16 if c.ruined() else 0)
		NetProto._place(b, 2, c._shell.global_position, turn.y)
		b.encode_s8(14, roundi(turn.x / PI * 127.0) if b[1] & 4 else roundi(clampf(turn.x / 0.6, -1.0, 1.0) * 127.0))
		b.encode_s8(15, roundi(turn.z / PI * 127.0) if b[1] & 4 else roundi(clampf(turn.z / 0.6, -1.0, 1.0) * 127.0))
		b.encode_s8(16, clampi(roundi(c.speed * 5.0), -127, 127))
		b.encode_s8(17, roundi(clampf(c._angle, -0.6, 0.6) / 0.6 * 127.0))
		if bus:
			b[18] = (bus.line.units as Array).find(bus.unit)
			b[19] = bus.next
			b[20] = clampi(ceili(bus.dwell * 10.0), 0, 255)
			b[21] = roundi(bus.wide * 255.0)
			b.encode_u16(22, roundi(bus.along() * 2.0))
		if out.size() + b.size() > 1100:
			net.npc.rpc_id(1, out)
			out = _head(0)
		out.append_array(b)
	net.npc.rpc_id(1, out)


func _send_men() -> void:
	var out := _head(1)
	for b: Brawler in main.crowd.brawlers:
		if b.puppet:
			continue
		var k := main.crowd._people.find(b.who) as int if not b.who.has("car") else -1
		if k < 0:
			var c := b.who.get("car") as TrafficCar
			if c == null or id_of(c) < 0:
				continue
			for i in c.cast.size():
				if is_same(c.cast[i][1], b.who):
					k = DRIVER + id_of(c) * 8 + i
			if k < 0:
				continue
		var m := PackedByteArray()
		m.resize(MAN)
		m.encode_u16(0, k)
		m[2] = 1 if not b.standing() else 0
		m[3] = maxi(_clips(b).find(b._anim.current_animation), 0)
		m[4] = clampi(roundi(b._anim.speed_scale * 50.0), 0, 255)
		NetProto._place(m, 5, b.global_position, b._body.global_rotation.y)
		out.append_array(m)
	if out.size() > 3:
		net.npc.rpc_id(1, out)


static var _list: PackedStringArray


static func _clips(b: Brawler) -> PackedStringArray:
	if _list.is_empty():
		_list = NetPerson.clips(b._anim)
	return _list


# ---------- nhận ----------

func on_npc(slot: int, d: PackedByteArray) -> void:
	if d.size() < 3:
		return
	if d[0] == 1:
		var i := 3
		while i + MAN <= d.size():
			_man(slot, d, i)
			i += MAN
		return
	if slot != lead or main.traffic == null or not led():
		return
	var i := 3
	while i + CAR <= d.size():
		var c := car(d[i])
		if c == null or i + (BUS if c is Bus else CAR) > d.size():
			return
		_car(c, d, i)
		i += BUS if c is Bus else CAR


func _spot(d: PackedByteArray, i: int) -> Vector3:
	return NetProto.at(d, i - 6)


func _car(c: TrafficCar, d: PackedByteArray, i: int) -> void:
	var id := d[i]
	var bits := d[i + 1]
	if c.rider != null or c == net.client.cars._own or not c.puppet and c in main.traffic.cars: # mình đang lái chiếc này
		return
	var wide := PI if bits & 4 else 0.6
	var to := Transform3D(Basis(Quaternion.from_euler(Vector3(d.decode_s8(i + 14) / 127.0 * wide, d.decode_u16(i + 12) / 65535.0 * TAU, d.decode_s8(i + 15) / 127.0 * wide))), _spot(d, i + 2))
	var bus := c as Bus
	if bus and d[i + 18] >= (bus.line.units as Array).size():
		return
	if not c.puppet:
		c.be_puppet()
		main.traffic.cars.append(c)
		(main.fleet as Fleet).extra.append(c)
		c.pose = to
		if bus:
			var u: Dictionary = bus.line.units[d[i + 18]]
			bus.unit = u
			u.bus = bus
	_seen[id] = {"from": c.pose if c.pose.origin.distance_to(to.origin) < 12.0 else to, "to": to, "t": 0.0, "ms": Time.get_ticks_msec()}
	c.fallen = bits & 4
	c.braking = bits & 2
	c.mode = TrafficCar.RAIL if bits & 8 else TrafficCar.HURT
	c.speed = d.decode_s8(i + 16) * 0.2
	c._angle = d.decode_s8(i + 17) / 127.0 * 0.6
	if c._aboard() != bool(bits & 1) and not bus:
		for m: Array in c.cast:
			(m[0] as Rider).visible = bits & 1
	elif bus:
		(c.cast[0][0] as Rider).visible = bits & 1
	if bus:
		var stood := bus.dwell
		bus.next = d[i + 19] % (bus.line.stops as Array).size()
		bus.dwell = d[i + 20] * 0.1
		bus.wide = d[i + 21] / 255.0
		bus.way = d.decode_u16(i + 22) * 0.5
		if stood <= 0.0 and bus.dwell > 0.0:
			main.buses.arrived(bus)


func _man(slot: int, d: PackedByteArray, i: int) -> void:
	var k := d.decode_u16(i)
	var crowd: Crowd = main.crowd
	var m: Variant = _men.get(k)
	if m != null and not is_instance_valid(m.b):
		_men.erase(k)
		m = null
	if m == null:
		var who: Dictionary
		if k >= DRIVER:
			var c := car((k - DRIVER) / 8)
			if c == null or (k - DRIVER) % 8 >= c.cast.size():
				return
			who = c.cast[(k - DRIVER) % 8][1]
		elif k < crowd._people.size():
			who = crowd._people[k]
		else:
			return
		var b: Brawler
		for o in crowd.brawlers:
			if is_same(o.who, who):
				b = o
		if b != null and slot > me: # hai máy cùng tách một người: số nhỏ hơn giữ
			return
		if b == null:
			b = crowd._solo(who)
		b.puppet = true
		m = {"b": b, "by": slot, "from": _spot(d, i + 5)}
		_men[k] = m
	elif m.by != slot:
		return
	var b: Brawler = m.b
	m.from = b.global_position if m.has("to") and b.global_position.distance_to(_spot(d, i + 5)) < 8.0 else _spot(d, i + 5)
	m.to = _spot(d, i + 5)
	m.yaw = d.decode_u16(i + 15) / 65535.0 * TAU
	m.t = 0.0
	m.ms = Time.get_ticks_msec()
	var down := bool(d[i + 2] & 1)
	b.mood = Brawler.DOWN if down else Brawler.HOME
	b._body.rotation.x = -PI * 0.5 if down else 0.0
	b._body.position.y = 0.2 if down else 0.0
	var list := _clips(b)
	if d[i + 3] < list.size():
		b._play(list[d[i + 3]], 0.15, d[i + 4] / 50.0)


func _drop_man(k: int) -> void:
	var b: Variant = _men[k].b
	_men.erase(k)
	if is_instance_valid(b):
		main.crowd.rejoin(b)


func _move(delta: float) -> void:
	var at := Time.get_ticks_msec()
	for id: int in _seen.keys():
		var s: Dictionary = _seen[id]
		var c := car(id)
		if not c.puppet:
			_seen.erase(id)
			continue
		if at - int(s.ms) > GONE:
			_forget(id)
			continue
		s.t += delta
		c.follow((s.from as Transform3D).interpolate_with(s.to, clampf(s.t / (RATE * 1.15), 0.0, 1.3)), delta)
	for k: int in _men.keys():
		var m: Dictionary = _men[k]
		if not is_instance_valid(m.b) or at - int(m.ms) > GONE:
			_drop_man(k)
			continue
		m.t += delta
		var b: Brawler = m.b
		b.global_position = (m.from as Vector3).lerp(m.to, clampf(m.t / (RATE * 1.15), 0.0, 1.0))
		b._body.rotation.y = lerp_angle(b._body.rotation.y, m.yaw, minf(1.0, delta * 12.0))


# ---------- nhờ máy khác ----------

func ask(slot: int, what: Array) -> void:
	if net.live and slot != me:
		net.npc_do.rpc_id(1, slot, what)


func owner_of(b: Brawler) -> Array: # [slot, mã]
	for k: int in _men:
		if is_same(_men[k].b, b):
			return [_men[k].by, k]
	return [me, -1]


func hit_man(b: Brawler, harm: float, from: Vector3, hard: bool, move: String) -> void:
	var o := owner_of(b)
	ask(o[0], ["hit", o[1], harm, from, hard, move])


func run_man(b: Brawler, v: Vector3) -> void:
	var o := owner_of(b)
	ask(o[0], ["run", o[1], v])


func push_car(c: TrafficCar, dv: Vector3, at: Vector3) -> void:
	ask(lead, ["push", id_of(c), dv, at])


func take_car(c: TrafficCar) -> void:
	_seen.erase(id_of(c))
	c.puppet = false
	c._asleep(false)
	ask(lead, ["take", id_of(c)])


func call_bus(line: int, stop: int) -> void:
	ask(lead, ["call", line, stop])


const SHAPE := {"hit": [TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3, TYPE_BOOL, TYPE_STRING], "run": [TYPE_INT, TYPE_VECTOR3], "push": [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
	"take": [TYPE_INT], "bus": [TYPE_INT, TYPE_BOOL], "call": [TYPE_INT, TYPE_INT], "blow": [TYPE_FLOAT, TYPE_VECTOR3, TYPE_BOOL, TYPE_BOOL]}


## Đúng việc, đúng kiểu, số hữu hạn. Máy chủ kiểm trước, máy nhận dùng thẳng.
static func sound(w: Array) -> bool:
	if w.is_empty() or not w[0] is String or not SHAPE.has(w[0]) or w.size() != SHAPE[w[0]].size() + 1:
		return false
	for i in w.size() - 1:
		var v: Variant = w[i + 1]
		if typeof(v) != SHAPE[w[0]][i] or v is float and not (is_finite(v) and v >= 0.0 and v <= 60.0) or v is Vector3 and not v.is_finite() or v is String and v.length() > 20 or v is int and (v < 0 or v > 65535):
			return false
	return true


func on_ask(slot: int, w: Array) -> void:
	var p: NetPerson = net.client.people.get(slot)
	if p == null:
		return
	match w[0]:
		"hit", "run":
			var b := _mine(w[1])
			if b == null or b.child or b.global_position.distance_to(p.global_position) > 12.0:
				return
			b.player = p
			if w[0] == "hit":
				b.struck(minf(w[2], 45.0), w[3], w[4], w[5])
			elif net.client.cars.car(p.on_car) != null and (w[2] as Vector3).length() > 1.0:
				b.run_over(net.client.cars.car(p.on_car), (w[2] as Vector3).limit_length(45.0))
		"push", "take":
			var c := car(w[1])
			if c == null or c.puppet or c.rider != null or not c in main.traffic.cars or c is Bus and w[0] == "take" or c.global_position.distance_to(p.global_position) > 15.0:
				return
			if w[0] == "push":
				c.shove((w[2] as Vector3).limit_length(30.0), w[3])
			elif c != net.client.cars._own:
				_lent[c] = Time.get_ticks_msec()
				main.traffic._stow(c)
		"bus":
			var b := car(w[1]) as Bus
			if b != null and not b.puppet:
				b.afar = 2.0
				if w[2]:
					b.afar_hold = 0.5
		"call":
			if main.buses != null and not led() and w[1] < main.buses.lines.size() and w[2] < (main.buses.lines[w[1]].stops as Array).size():
				main.buses.fetch(main.buses.lines[w[1]], w[2])
		"blow":
			main.player.fight.taken(minf(w[1], 9.0), w[2], w[3], w[4])


func _mine(k: int) -> Brawler:
	for b: Brawler in main.crowd.brawlers:
		if b.puppet:
			continue
		if k < DRIVER and k < main.crowd._people.size() and is_same(b.who, main.crowd._people[k]):
			return b
		if k >= DRIVER:
			var c := car((k - DRIVER) / 8)
			if c != null and (k - DRIVER) % 8 < c.cast.size() and is_same(b.who, c.cast[(k - DRIVER) % 8][1]):
				return b
	return null


# ---------- người chơi khác ngồi xe buýt ----------

var _poses := {} # người -> RidePose


func sit(p: NetPerson, d: Dictionary) -> bool:
	var bus := car(d.car - NetProto.NPC) as Bus
	if bus == null or not bus in main.traffic.cars or d.seat >= (bus.info.seats as Array).size():
		up(p)
		return false
	var pose: RidePose = _poses.get(p)
	if pose == null:
		pose = RidePose.new()
		var sk: Skeleton3D = p._body.find_children("*", "Skeleton3D", true, false)[0]
		sk.add_child(pose)
		sk.move_child(pose, 0)
		pose.spread = 0.10
		pose.lean = -0.06
		_poses[p] = pose
		p._col.disabled = true
	bus.seat_free(d.seat)
	BusRide.seated_at(p, pose, bus, d.seat, 1.0)
	p._body.global_transform = bus._shell.global_transform * BusRide.seat_spot(bus, d.seat, 1.0)
	p._body.visible = p.dressed
	p._play("dung", 0.2)
	return true


func up(p: NetPerson) -> void:
	if _poses.has(p):
		_poses[p].queue_free()
		_poses.erase(p)
		p._body.transform = Transform3D(Basis(Vector3.UP, p._body.global_rotation.y), Vector3.ZERO)


func seats_taken(bus: Bus) -> Array:
	var out := []
	for p: NetPerson in net.client.people.values():
		if not p._log.is_empty():
			var d: Dictionary = p._log[-1][1]
			if d.mode == NetProto.SEAT and d.car == NetProto.NPC + id_of(bus):
				out.append(d.seat)
	return out
