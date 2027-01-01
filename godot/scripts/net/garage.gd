class_name NetGarage
extends RefCounted
## Sổ xe của máy chủ: xe nào ai lái, đậu ở đâu. Chỉ ghi những xe đã rời chỗ gốc hoặc đang có người lái.

const NEAR := 14.0 # m: đứng xa hơn thì không lên xe được
const PUSH := 95.0 # m: ở trong khoảng này mới báo được xe bị xô đi
const ALONE := 150.0 # m: không ai ở gần thì xe bỏ không được trả về chỗ cũ
const IDLE := 120.0 # giây

var cars := {} # mã -> {id, by, at, fuel, dead, kind, paint, idle}
var _srv: Node


func _init(s: Node) -> void:
	_srv = s


func list() -> Array:
	return cars.values().map(_card)


func _card(c: Dictionary) -> Dictionary:
	var d := {"id": c.id, "by": c.by, "at": c.at, "fuel": c.fuel, "dead": c.dead}
	if c.id >= NetProto.OWN and c.id < NetProto.BOAT:
		d.kind = c.kind
		d.paint = c.paint
	return d


func _all(c: Dictionary, more := {}) -> void:
	var d := _card(c)
	d.merge(more)
	for o: int in _srv.folk:
		if _srv.folk[o].live:
			_srv.net.car_is.rpc_id(o, d)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _where(id: int) -> Vector2:
	return _flat(cars[id].at.origin) if cars.has(id) else NetProto.homes()[id]


func _sound(at: Transform3D) -> bool:
	return at.is_finite() and _srv._inside(at.origin) and absf(at.basis.determinant()) > 0.5 and absf(at.basis.determinant()) < 2.0


func on_take(who: int, id: int, kind: String, paint: String, at: Transform3D) -> void:
	if not _srv._may(who, "car") or not _srv.folk[who].live:
		return
	var p: Dictionary = _srv.folk[who]
	var own: bool = id == NetProto.OWN + p.slot
	var boat := id >= NetProto.BOAT and id < NetProto.BOAT + NetProto.BOATS
	if not p.pos.is_finite() or not _sound(at) or not own and not boat and (id < 0 or id >= NetProto.fixed()) or own and (not kind.is_valid_identifier() or kind.length() > 30 or paint.length() > 20):
		_srv._strike(who, 1.0, "xin lái xe sai dạng")
		return
	var c: Dictionary = cars.get(id, {"id": id, "by": 0, "at": at, "fuel": 100.0, "dead": false, "kind": kind, "paint": paint, "idle": 0.0})
	var why := ""
	if c.by != 0 and c.by != p.slot:
		why = "Xe này đang có người lái"
	elif c.dead and not own:
		why = "Xe này hỏng rồi"
	elif _flat(p.pos).distance_to(_flat(at.origin) if own or boat and not cars.has(id) else _where(id)) > NEAR:
		why = "Xe không còn ở đây"
	if why != "":
		_srv.net.car_no.rpc_id(who, id, why)
		if cars.has(id):
			_srv.net.car_is.rpc_id(who, _card(c))
		return
	for k: int in cars: # mỗi người một xe
		if cars[k].by == p.slot and k != id:
			cars[k].by = 0
			_all(cars[k])
	if boat:
		c.home = c.get("home", at)
		p.shore = p.pos # chỗ đứng trước khi lên thuyền
	c.by = p.slot
	c.at = at.orthonormalized()
	if own:
		c.kind = kind
		c.paint = paint
		c.dead = false
	c.idle = 0.0
	cars[id] = c
	_all(c)


func on_park(who: int, id: int, at: Transform3D, fuel: float, dead: bool) -> void:
	if not _srv._may(who, "car") or not _srv.folk[who].live or not _sound(at) or not is_finite(fuel):
		return
	var p: Dictionary = _srv.folk[who]
	if not p.pos.is_finite() or _flat(at.origin).distance_to(_flat(p.pos)) > PUSH:
		return
	if id < 0 or id >= NetProto.fixed() and not cars.has(id) or id >= NetProto.OWN and id != NetProto.OWN + p.slot and id < NetProto.BOAT:
		return
	if id >= NetProto.BOAT and cars[id].by != p.slot:
		return
	var c: Dictionary = cars.get(id, {"id": id, "by": 0, "at": at, "fuel": fuel, "dead": false, "kind": "", "paint": "", "idle": 0.0})
	if c.by != 0 and c.by != p.slot or c.by == 0 and id < NetProto.OWN and _where(id).distance_to(_flat(at.origin)) > PUSH:
		return
	c.by = 0
	c.at = at.orthonormalized()
	c.fuel = clampf(fuel, 0.0, 100.0)
	c.dead = dead
	c.idle = 0.0
	cars[id] = c
	_all(c)


func on_drop(who: int) -> void:
	if _srv._may(who, "car"):
		_remove(NetProto.OWN + int(_srv.folk[who].slot))


func _remove(id: int) -> void:
	if cars.erase(id):
		for o: int in _srv.folk:
			if _srv.folk[o].live:
				_srv.net.car_gone.rpc_id(o, id)


## Gói vị trí khi đang trên xe: phải đúng xe mình lái, ghế chưa ai ngồi, ngồi đúng chỗ xe đang ở.
func allows(who: int, data: PackedByteArray, at: Vector3) -> bool:
	var p: Dictionary = _srv.folk[who]
	var id := data.decode_u16(18)
	if data[0] == NetProto.RIDE:
		return id == NetProto.NONE or cars.has(id) and cars[id].by == p.slot
	if id < NetProto.NPC and not cars.has(id) and (id >= NetProto.fixed() or _where(id).distance_to(_flat(at)) > 15.0) or cars.has(id) and cars[id].by != p.slot and _where(id).distance_to(_flat(at)) > 25.0:
		return false
	for o: int in _srv.folk:
		var q: Dictionary = _srv.folk[o]
		if o != who and q.get("live", false) and q.rec.size() == data.size() and q.rec[0] == NetProto.SEAT and q.rec.decode_u16(18) == id and q.rec[20] == data[20]:
			_srv.net.car_no.rpc_id(who, id, "Ghế này có người rồi")
			return false
	return true


func moved(p: Dictionary, data: PackedByteArray, at: Vector3) -> void:
	if data[0] == NetProto.RIDE and cars.has(data.decode_u16(18)):
		cars[data.decode_u16(18)].at = Transform3D(Basis(Vector3.UP, p.yaw), at)


## Người này thoát: xe đậu lại chỗ đang chạy tới, xe riêng thì cất đi, người đứng cạnh xe để lần sau không kẹt trong xe.
func left(p: Dictionary) -> void:
	for id: int in cars.keys():
		if cars[id].by == p.slot:
			cars[id].by = 0
			p.pos = cars[id].at * Vector3(-2.2, 0.3, 0.0) if id < NetProto.BOAT else p.shore
			if id < NetProto.OWN or id >= NetProto.BOAT:
				_all(cars[id])
	_remove(NetProto.OWN + int(p.slot))


## Mỗi 4 giây: xe bỏ không quá lâu mà không ai ở gần thì về chỗ gốc, xe hỏng thành xe mới.
func tidy() -> void:
	for id: int in cars.keys():
		var c: Dictionary = cars[id]
		if c.by != 0 or id >= NetProto.OWN and id < NetProto.BOAT:
			continue
		var spots := [_flat(c.at.origin), _flat(c.home.origin) if c.has("home") else NetProto.homes()[id]]
		var near := false
		for o: int in _srv.folk:
			var q: Dictionary = _srv.folk[o]
			if q.get("live", false) and q.pos.is_finite() and spots.any(func(s: Vector2) -> bool: return s.distance_to(_flat(q.pos)) < ALONE):
				near = true
		c.idle = 0.0 if near else c.idle + 4.0
		if c.idle >= IDLE:
			c.at.origin = Vector3(spots[1].x, c.at.origin.y, spots[1].y)
			c.fuel = 80.0
			c.dead = false
			cars.erase(id)
			_all(c, {"home": true})
