class_name NetBoats
extends Node
## Thuyền người chơi lái ở bến Bèo trong thế giới chung. Máy chủ giữ ai đang lái chiếc nào như với xe (scripts/net/garage.gd); máy người lái tính, máy khác vẽ theo.
## Mã thuyền = NetProto.BOAT + thứ tự trong ben_beo.boats.

var main: Node
var net: NetNode
var me := 0
var _by := {}
var _mine := -1


func _init(root: Node, n: NetNode) -> void:
	main = root
	net = n
	name = "Boats"


func all() -> Array:
	return main.ben_beo.boats if main.ben_beo != null else []


func boat(id: int) -> Boat:
	var i := id - NetProto.BOAT
	return all()[i] if i >= 0 and i < all().size() else null


func begin(slot: int, told: Dictionary) -> void:
	me = slot
	_mine = -1
	for i in all().size():
		var b: Boat = all()[i]
		if b.rider == null and not told.has(NetProto.BOAT + i):
			_put(b, b.home)


func end() -> void:
	for id: int in _by:
		_free(boat(id))
	_by.clear()
	_mine = -1


func _put(b: Boat, at: Transform3D) -> void:
	b.global_transform = at
	b.speed = 0.0
	b._drift = Vector3.ZERO
	b._track.clear()


func _process(_delta: float) -> void:
	if not net.live:
		return
	var b := main.player.riding as Boat
	var i := all().find(b) if b != null else -1
	var id := NetProto.BOAT + i if i >= 0 else -1
	if id == _mine:
		return
	if _mine >= 0:
		_by[_mine] = 0
		net.car_park.rpc_id(1, _mine, boat(_mine).global_transform, 100.0, false)
	_mine = id
	if id >= 0:
		_by[id] = me
		net.car_take.rpc_id(1, id, "", "", b.global_transform)


func record(b: Boat) -> Array:
	var x := PackedByteArray()
	x.resize(NetProto.EXTRA[NetProto.RIDE])
	x.encode_u16(0, _mine if _mine >= 0 else NetProto.NONE)
	x.encode_s8(6, roundi(clampf(b._rudder, -1.0, 1.0) * 127.0))
	x.encode_s8(7, roundi(clampf(b.speed * 2.5, -127.0, 127.0)))
	return [NetProto.RIDE, x, b.global_position, b.global_rotation.y]


func on_boat(c: Dictionary) -> void:
	var b := boat(c.id)
	if b == null or c.by == me and c.id == _mine:
		return
	if _by.get(c.id, 0) != c.by:
		_free(b)
	_by[c.id] = c.by
	if c.by == 0 and b.rider == null:
		_put(b, b.home if c.get("home", false) else c.at)


func refused(id: int) -> void:
	if id == _mine:
		_mine = -1
	if main.player.riding is Boat:
		(main.player.riding as Boat).leave(true)


func drive(p: NetPerson, slot: int, a: Dictionary, b: Dictionary, k: float) -> bool:
	var v := boat(b.car)
	if v == null or _by.get(b.car, 0) != slot:
		return false
	if v.rider != p:
		if v.rider == main.player:
			v.release()
		v.remote = true
		v.rider = p
		p._col.disabled = true
		p.on_car = b.car
	if a.mode != NetProto.RIDE or a.car != b.car:
		a = b
	v.global_transform = Transform3D(Basis(Vector3.UP, lerp_angle(a.yaw, b.yaw, k)), p.global_position)
	v.speed = lerpf(a.speed, b.speed, k)
	v._rudder = lerpf(a.helm, b.helm, k)
	v._seat()
	p._body.visible = p.dressed
	return true


## Người này không lái nữa: thuyền nằm lại chỗ đó.
func off(p: NetPerson) -> void:
	_free(boat(p.on_car))


func _free(b: Boat) -> void:
	if b == null or not b.remote:
		return
	b.remote = false
	b.speed = 0.0
	var p := b.rider as NetPerson
	b.rider = null
	if is_instance_valid(p):
		p.on_car = -1
		p._body.transform = Transform3D(Basis(Vector3.UP, p._body.global_rotation.y), Vector3.ZERO)
